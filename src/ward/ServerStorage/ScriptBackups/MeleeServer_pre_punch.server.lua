-- MeleeServer
--
-- Melee on top of the RE-style stagger -> kick flow:
--   [X] tap   light swing with your best melee weapon (Fire Axe > Crowbar)
--   [X] hold  heavy overhead blow (more damage, likely stagger)
--   [Z]       push: no damage, shoves zombies back and staggers them
-- A staggered zombie shows the existing kick prompt, so push/heavy -> kick is
-- the intended combo.
--
-- The client (MeleeController) only says WHAT it did. This script checks
-- ownership and cooldowns, waits until the blow lands, finds zombies in a cone
-- in front of the player, applies damage/stagger, wears the weapon down and
-- breaks it at zero durability.

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage     = game:GetService("ServerStorage")

local modules         = ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Modules")
local ItemRegistry    = require(modules:WaitForChild("ItemRegistry"))
local ServerInventory = require(modules:WaitForChild("ServerInventory"))
local EnemyBrain      = require(modules:WaitForChild("EnemyBrain"))

local remotes       = ReplicatedStorage.HorrorGame:WaitForChild("Remotes")
local meleeRequest  = remotes:WaitForChild("MeleeRequest")
local meleeFeedback = remotes:WaitForChild("MeleeFeedback")
local templates     = ServerStorage:WaitForChild("ItemTemplates")
local hooks         = ServerStorage:WaitForChild("GameHooks")

-- hitAt must match the animation clips (AnimAuthoring: LIGHT_A/B, HEAVY, PUSH)
local KINDS = {
	light = { hitAt = 0.18, duration = 0.50, range = 6.5, cone = 0.55, cooldown = 0.42 },
	heavy = { hitAt = 0.45, duration = 0.95, range = 7.5, cone = 0.50, cooldown = 0.90 },
	push  = { hitAt = 0.20, duration = 0.60, range = 6.0, cone = 0.45, cooldown = 1.10 },
}
local PUSH_TARGETS = 4
local PUSH_STAGGER = 1.0       -- normal zombies always stagger
local TANK_PUSH_STAGGER = 0.25 -- tanks mostly shrug it off

local busyUntil = {}   -- player -> os.clock() when they can act again
local durability = {}  -- player -> { [itemId] = hits left on the current one }

local function bestMelee(player)
	local best, bestRank = nil, -1
	for _, slot in pairs(ServerInventory.GetInventory(player)) do
		local data = slot and ItemRegistry.get(slot.id)
		if data and data.isMelee and (data.meleeRank or 0) > bestRank then
			best, bestRank = slot.id, data.meleeRank or 0
		end
	end
	return best
end

local function canAct(player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return player:GetAttribute("InGame") == true
		and hum ~= nil and hum.Health > 0
		and char:GetAttribute("Downed") ~= true
		and char:GetAttribute("IsGrabbed") ~= true
		and player:GetAttribute("IsGrabbed") ~= true
end

-- Show the weapon in the right hand for the length of the swing (replicates
-- to everyone, unlike a client-side model).
local function showWeapon(char, itemId, seconds)
	local arm = char:FindFirstChild("Right Arm")
	local template = templates:FindFirstChild(itemId)
	if not arm or not template then return end
	local old = char:FindFirstChild("MeleeWeapon")
	if old then old:Destroy() end
	local m = template:Clone()
	m.Name = "MeleeWeapon"
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = false; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false; d.Massless = true
		elseif d:IsA("ProximityPrompt") or d:IsA("ValueBase") then
			d:Destroy()
		end
	end
	local handle = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart")
	if not handle then m:Destroy() return end
	-- grip at the fist, shaft pointing forward from the hand
	m:PivotTo(arm.CFrame * CFrame.new(0, -1, -0.15))
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = arm
	weld.Part1 = handle
	weld.Parent = handle
	m.Parent = char
	task.delay(seconds, function() if m.Parent then m:Destroy() end end)
end

local function enemyType(model)
	local t = model:FindFirstChild("Type")
	return t and t.Value or ""
end

local function findTargets(char, spec, maxTargets)
	local root = char:FindFirstChild("HumanoidRootPart")
	if not root then return {} end
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit
	local found = {}
	local enemies = workspace:FindFirstChild("Enemies")
	for _, model in ipairs(enemies and enemies:GetChildren() or {}) do
		local hum = model:FindFirstChildOfClass("Humanoid")
		local eroot = model:FindFirstChild("HumanoidRootPart")
		if hum and eroot and hum.Health > 0 then
			local offset = eroot.Position - root.Position
			local flat = Vector3.new(offset.X, 0, offset.Z)
			local dist = flat.Magnitude
			if dist <= spec.range and math.abs(offset.Y) < 5 and (dist < 1.5 or look:Dot(flat.Unit) >= spec.cone) then
				table.insert(found, { model = model, hum = hum, root = eroot, dist = dist })
			end
		end
	end
	table.sort(found, function(a, b) return a.dist < b.dist end)
	while #found > maxTargets do table.remove(found) end
	return found
end

local function stagger(target)
	local brain = EnemyBrain.getByModel(target.model)
	if brain and brain.state ~= "Stagger" and brain.state ~= "Dead" then
		pcall(function() brain:enterStagger() end)
	end
end

local function wearDown(player, itemId)
	local data = ItemRegistry.get(itemId)
	local max = data and data.durability or 50
	durability[player] = durability[player] or {}
	local left = (durability[player][itemId] or max) - 1
	if left <= 0 then
		durability[player][itemId] = nil
		ServerInventory.RemoveById(player, itemId, 1)
		hooks.InventoryChanged:Fire(player)
		return 0, max, true
	end
	durability[player][itemId] = left
	return left, max, false
end

meleeRequest.OnServerEvent:Connect(function(player, kind)
	local spec = KINDS[kind]
	if not spec or not canAct(player) then return end
	local now = os.clock()
	if now < (busyUntil[player] or 0) then return end

	local itemId = nil
	if kind ~= "push" then
		itemId = bestMelee(player)
		if not itemId then return end
	end
	busyUntil[player] = now + spec.cooldown

	local char = player.Character
	if itemId then showWeapon(char, itemId, spec.duration) end

	task.delay(spec.hitAt, function()
		if not canAct(player) or player.Character ~= char then return end
		local data = itemId and ItemRegistry.get(itemId)
		local targets
		if kind == "push" then
			targets = findTargets(char, spec, PUSH_TARGETS)
			local root = char:FindFirstChild("HumanoidRootPart")
			for _, t in ipairs(targets) do
				local chance = enemyType(t.model) == "Tank" and TANK_PUSH_STAGGER or PUSH_STAGGER
				if math.random() < chance then
					-- shove them back a little (still inside kick range), then stagger
					if root then
						local away = Vector3.new(t.root.Position.X - root.Position.X, 0, t.root.Position.Z - root.Position.Z)
						if away.Magnitude > 0.1 then t.model:PivotTo(t.model:GetPivot() + away.Unit * 1.5) end
					end
					stagger(t)
				end
			end
		else
			local cleave = (kind == "heavy") and (data.meleeCleave or 1) or 1
			targets = findTargets(char, spec, cleave)
			local dmg = (kind == "heavy") and (data.meleeHeavy or 20) or (data.meleeLight or 10)
			local chance = (kind == "heavy") and (data.meleeStaggerHeavy or 0.5) or (data.meleeStaggerLight or 0.2)
			for _, t in ipairs(targets) do
				t.model:SetAttribute("LastHitBy", player.UserId) -- kill rewards (WardSecretsService)
				t.hum:TakeDamage(dmg)
				local c = enemyType(t.model) == "Tank" and chance * 0.4 or chance
				if t.hum.Health > 0 and math.random() < c then stagger(t) end
			end
		end

		local fb = { kind = kind, hits = #targets }
		if itemId and #targets > 0 then
			local left, max, broke = wearDown(player, itemId)
			fb.item, fb.left, fb.max, fb.broke = itemId, left, max, broke
			fb.name = data and data.name or itemId
		end
		meleeFeedback:FireClient(player, fb)
	end)
end)

Players.PlayerRemoving:Connect(function(p)
	busyUntil[p] = nil
	durability[p] = nil
end)

print("[MeleeServer] Active.")
