-- LootService
--
-- Looting in the ward (Survival):
--  * Containers in Workspace.LootContainers (placed by ServerStorage.LootPlacement)
--    have a LootTable attribute. Hold E to search: loot spills out around the
--    container as normal world pickups (Workspace.Items -> ItemPickupServer).
--  * Every new wave refills all containers and clears unclaimed old loot.
--  * Death bags: when a player dies in the ward, InventoryService fires
--    GameHooks.DropBag and a searchable bag with everything they carried
--    appears where they fell.
--  * Locked lockers: a container with a RequiresKey attribute (an item id such
--    as "ArmoryKey") must be unlocked first. Using the key spends it, swings
--    the Door part open and searches it straight away; the first search after
--    unlocking also gives the table's onUnlock items. Match servers are
--    public and keep running, so a locker locks itself again RELOCK_ROUNDS
--    rounds later (while nobody is near enough to watch), and again when the
--    ward empties; WardSecretsService then puts its key back in the ward.

-- Match places only (PlaceConfig): the lobby has no ward to run this in.
if not require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("PlaceConfig")).isMatch() then return end

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage     = game:GetService("ServerStorage")
local Debris            = game:GetService("Debris")

local ItemRegistry = require(ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("ItemRegistry"))
local ServerInventory = require(ReplicatedStorage.HorrorGame.Modules:WaitForChild("ServerInventory"))
local gameHint = ReplicatedStorage.HorrorGame:WaitForChild("Remotes"):WaitForChild("GameHint", 10)
local templates = ServerStorage:WaitForChild("ItemTemplates")
local hooks     = ServerStorage:WaitForChild("GameHooks")
local containers = workspace:WaitForChild("LootContainers")
local itemsFolder = workspace:WaitForChild("Items")

-- { itemId, weight, minQty, maxQty }
local TABLES = {
	Supply = { rolls = { 2, 3 }, label = "Supply Crate", entries = {
		{ "Ammo9mm", 30, 8, 14 }, { "AmmoShotgun", 15, 4, 8 }, { "AmmoRifle", 12, 10, 20 }, { "Ammo44", 6, 3, 6 },
		{ "Scrap", 15, 1, 3 }, { "GunPowder", 15, 1, 3 }, { "GreenHerb", 8, 1, 1 }, { "Crowbar", 4, 1, 1 },
		{ "Ammo308", 5, 2, 4 }, { "CombatKnife", 3, 1, 1 },
		{ "FlareGun", 2, 1, 1 }, { "FieldRadio", 2, 1, 1 }, -- extraction (ExtractionService)
		{ "Grenade", 7, 1, 2 }, -- DestructionService
	} },
	Medical = { rolls = { 1, 2 }, label = "Medical Cabinet", entries = {
		{ "GreenHerb", 50, 1, 1 }, { "HealthInjector", 25, 1, 1 }, { "GunPowder", 10, 1, 2 }, { "Scrap", 10, 1, 2 },
	} },
	Weapon = { rolls = { 1, 1 }, label = "Munitions Case", bonusAmmo = true, entries = {
		{ "Handgun", 18, 1, 1 }, { "USP", 14, 1, 1 }, { "Shotgun", 18, 1, 1 }, { "M4", 12, 1, 1 }, { "Type20", 9, 1, 1 }, { "AK12", 4, 1, 1 }, { "PP19", 5, 1, 1 }, { "SVD", 2, 1, 1 }, { "QBZ191", 4, 1, 1 }, { "STV215", 4, 1, 1 }, { "Shovel", 12, 1, 1 },
		{ "Magnum44", 8, 1, 1 }, { "FireAxe", 16, 1, 1 }, { "Crowbar", 10, 1, 1 },
		{ "SMG", 12, 1, 1 }, { "HuntingRifle", 7, 1, 1 }, { "Judge", 7, 1, 1 }, { "M95", 2, 1, 1 }, { "Kanabo", 5, 1, 1 }, { "CombatKnife", 8, 1, 1 },
		{ "FlareGun", 5, 1, 1 }, { "Grenade", 12, 2, 2 },
	} },
	-- locked (RequiresKey)
	Armory = { rolls = { 2, 3 }, label = "Armory Cabinet", bonusAmmo = true,
		onUnlock = { { id = "M4", q = 1 }, { id = "AmmoRifle", q = 30 } }, entries = {
		{ "M4", 12, 1, 1 }, { "Type20", 12, 1, 1 }, { "AK12", 6, 1, 1 }, { "PP19", 7, 1, 1 }, { "SVD", 4, 1, 1 }, { "M249", 2, 1, 1 }, { "PKP", 2, 1, 1 }, { "QBZ191", 6, 1, 1 }, { "STV215", 6, 1, 1 }, { "Shotgun", 16, 1, 1 }, { "AmmoRifle", 24, 20, 30 }, { "AmmoShotgun", 20, 6, 10 },
		{ "Ammo9mm", 16, 12, 20 }, { "GunPowder", 12, 2, 4 }, { "HuntingRifle", 8, 1, 1 }, { "Ammo308", 14, 4, 8 }, { "M95", 3, 1, 1 }, { "Gustaf", 2, 1, 1 }, { "RPG7", 2, 1, 1 }, { "RocketPG7", 4, 1, 2 }, { "Ammo50", 7, 3, 5 }, { "Round84", 5, 1, 2 },
		{ "Grenade", 16, 2, 3 },
	} },
	Evidence = { rolls = { 2, 3 }, label = "Evidence Locker", bonusAmmo = true,
		onUnlock = { { id = "Magnum44", q = 1 }, { id = "Ammo44", q = 6 } }, entries = {
		{ "Ammo44", 22, 3, 6 }, { "USP", 12, 1, 1 }, { "Ammo9mm", 26, 12, 20 }, { "HealthInjector", 20, 1, 1 },
		{ "GreenHerb", 20, 1, 1 },
	} },
}
local AMMO_FOR = { Handgun = { "Ammo9mm", 12 }, USP = { "Ammo9mm", 12 }, Shotgun = { "AmmoShotgun", 6 }, M4 = { "AmmoRifle", 20 }, Type20 = { "AmmoRifle", 20 }, AK12 = { "AmmoRifle", 20 }, M249 = { "AmmoRifle", 60 }, PKP = { "AmmoRifle", 60 }, SVD = { "Ammo308", 10 }, PP19 = { "Ammo9mm", 24 }, QBZ191 = { "AmmoRifle", 20 }, STV215 = { "AmmoRifle", 20 }, Magnum44 = { "Ammo44", 5 },
	SMG = { "Ammo9mm", 24 }, HuntingRifle = { "Ammo308", 5 }, M95 = { "Ammo50", 5 }, Gustaf = { "Round84", 2 }, RPG7 = { "RocketPG7", 2 }, Judge = { "AmmoShotgun", 5 }, ASVAL = { "Ammo9x39", 20 }, Minigun = { "AmmoBelt", 60 } }
local LOOT_LIFETIME = 180 -- unclaimed loot is cleared at the next wave after this long
local BAG_LIFETIME = 600

local rng = Random.new()
local rayParams = RaycastParams.new()
rayParams.RespectCanCollide = true
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function roll(tbl)
	local total = 0
	for _, e in ipairs(tbl.entries) do total += e[2] end
	local pick = rng:NextNumber(0, total)
	for _, e in ipairs(tbl.entries) do
		pick -= e[2]
		if pick <= 0 then return e[1], rng:NextInteger(e[3], e[4]) end
	end
	local e = tbl.entries[1]
	return e[1], e[3]
end

-- Spawn one world pickup (clone of ServerStorage.ItemTemplates[id]) near pos.
local function spawnPickup(id, qty, center, index, count)
	local template = templates:FindFirstChild(id)
	if not template or not ItemRegistry.get(id) then return end
	if workspace:GetAttribute("MatchMode") == "War" and (id == "Gustaf" or id == "Round84" or id == "RPG7" or id == "RocketPG7") then return end
	local m = template:Clone()
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false end
		if d:IsA("ProximityPrompt") then d:Destroy() end
	end
	local q = m:FindFirstChild("Quantity")
	if not q then q = Instance.new("IntValue"); q.Name = "Quantity"; q.Parent = m end
	q.Value = qty
	-- fan the items out in a ring so prompts don't overlap
	local a = (index / math.max(1, count)) * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
	local spot = center + Vector3.new(math.cos(a) * 2.6, 0, math.sin(a) * 2.6)
	rayParams.FilterDescendantsInstances = { containers, itemsFolder, workspace:FindFirstChild("Enemies") }
	local hit = workspace:Raycast(spot + Vector3.new(0, 4, 0), Vector3.new(0, -12, 0), rayParams)
	local ground = hit and hit.Position or spot
	local cf, size = m:GetBoundingBox()
	local pivotOffset = m:GetPivot().Position - cf.Position
	m:PivotTo(CFrame.new(ground + Vector3.new(0, size.Y / 2 + 0.05, 0) + pivotOffset) * m:GetPivot().Rotation)
	m:SetAttribute("LootDrop", true)
	m:SetAttribute("SpawnedAt", os.clock())
	m.Parent = itemsFolder
end

local function spill(list, center)
	for i, e in ipairs(list) do spawnPickup(e.id, e.q, center, i, #list) end
end

---------------------------------------------------------------------------
-- Containers
---------------------------------------------------------------------------
-- High-poly containers (ServerStorage.LootKit -> LootTemplates) have Door / Lid
-- models: PrimaryPart "Hinge" + Kind = "hinge", Axis, Angle. Searching swings them
-- open; the wave refill swings them shut again.
local RunService = game:GetService("RunService")
local swinging = {}
local OPEN_SOUND = "rbxassetid://142897445"
local function swing(model, open)
	for _, hm in ipairs(model:GetChildren()) do
		if hm:IsA("Model") and hm:GetAttribute("Kind") == "hinge" and hm.PrimaryPart then
			local closed = hm:GetAttribute("ClosedCF")
			if typeof(closed) ~= "CFrame" then
				closed = hm:GetPivot()
				hm:SetAttribute("ClosedCF", closed)
			end
			local axis = hm:GetAttribute("Axis") or Vector3.yAxis
			local ang = math.rad(hm:GetAttribute("Angle") or 100)
			local from = hm:GetAttribute("OpenAlpha") or 0
			local to = open and 1 or 0
			if from ~= to then
				local token = {}
				swinging[hm] = token
				if open then
					local snd = Instance.new("Sound")
					snd.SoundId = OPEN_SOUND
					snd.Volume = 0.5
					snd.PlaybackSpeed = 0.9 + rng:NextNumber() * 0.2
					snd.RollOffMaxDistance = 40
					snd.Parent = hm.PrimaryPart
					snd:Play()
					Debris:AddItem(snd, 3)
				end
				task.spawn(function()
					local t0, dur = os.clock(), open and 0.55 or 0.45
					while swinging[hm] == token and hm.Parent do
						local k = math.clamp((os.clock() - t0) / dur, 0, 1)
						local e = open and (1 - (1 - k) ^ 3) or k * k
						local a = from + (to - from) * e
						hm:PivotTo(closed * CFrame.fromAxisAngle(axis, ang * a))
						hm:SetAttribute("OpenAlpha", a)
						if k >= 1 then break end
						RunService.Heartbeat:Wait()
					end
					if swinging[hm] == token then swinging[hm] = nil end
				end)
			end
		end
	end
end

local function setSearched(model, searched)
	if model:FindFirstChildWhichIsA("Model") then swing(model, searched) end
	model:SetAttribute("Searched", searched)
	local body = model.PrimaryPart
	local prompt = body and body:FindFirstChild("SearchPrompt")
	if prompt then prompt.Enabled = not searched end
	local glint = body and body:FindFirstChild("Glint")
	if glint then glint.Enabled = not searched end
end

local function canSearch(player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return player:GetAttribute("InGame") == true and hum ~= nil and hum.Health > 0 and char:GetAttribute("Downed") ~= true
end

local function hint(player, text, kind)
	if gameHint then gameHint:FireClient(player, text, kind) end
end

-- swing a locker's Door part open around its left edge and drop the padlock
local function openDoor(model)
	local door = model:FindFirstChild("Door")
	if door and door:IsA("BasePart") and not model:GetAttribute("DoorOpen") then
		model:SetAttribute("DoorOpen", true)
		local hinge = door.CFrame * CFrame.new(-door.Size.X / 2, 0, 0)
		local goal = hinge * CFrame.Angles(0, math.rad(105), 0) * CFrame.new(door.Size.X / 2, 0, 0)
		game:GetService("TweenService"):Create(door, TweenInfo.new(0.6, Enum.EasingStyle.Quad), { CFrame = goal }):Play()
	end
	local lock = model:FindFirstChild("Padlock")
	if lock then lock:Destroy() end
end

local RELOCK_ROUNDS = 5   -- a locker stays open for this many rounds (about 20 minutes)
local RELOCK_CLEAR  = 70  -- ...and only locks again while no survivor is this close
local lockers = {}        -- model -> function that locks it again

local function setupContainer(model)
	local tbl = TABLES[model:GetAttribute("LootTable") or ""]
	local body = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
	if not tbl or not body or body:FindFirstChild("SearchPrompt") then return end
	local needKey = model:GetAttribute("RequiresKey")
	local function locked() return needKey ~= nil and model:GetAttribute("Unlocked") ~= true end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "SearchPrompt"
	prompt.ActionText = locked() and "Unlock" or "Search"
	prompt.ObjectText = tbl.label
	prompt.HoldDuration = locked() and 0.4 or 1.2
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OneGlobally
	prompt.Parent = body
	-- faint glow so unsearched containers can be found at night
	local glint = Instance.new("PointLight")
	glint.Name = "Glint"
	glint.Color = Color3.fromRGB(255, 214, 150)
	glint.Range = 7
	glint.Brightness = 0.8
	glint.Shadows = false
	glint.Parent = body
	setSearched(model, false)

	if needKey ~= nil then
		local door = model:FindFirstChild("Door")
		local closedCF = (door and door:IsA("BasePart")) and door.CFrame or nil
		local padlock = model:FindFirstChild("Padlock")
		local padlockCopy = padlock and padlock:Clone() or nil
		lockers[model] = function()
			if model:GetAttribute("Unlocked") ~= true then return end
			model:SetAttribute("Unlocked", nil)
			model:SetAttribute("UnlockedRound", nil)
			model:SetAttribute("DoorOpen", nil)
			if closedCF then door.CFrame = closedCF end
			if padlockCopy and not model:FindFirstChild("Padlock") then padlockCopy:Clone().Parent = model end
			prompt.ActionText = "Unlock"
			prompt.HoldDuration = 0.4
		end
	end

	prompt.Triggered:Connect(function(player)
		if model:GetAttribute("Searched") or not canSearch(player) then return end
		local list = {}
		if locked() then
			local keyData = ItemRegistry.get(needKey)
			local keyName = keyData and keyData.name or "key"
			if not ServerInventory.RemoveById(player, needKey, 1) then
				hint(player, ("It's locked. You need the %s."):format(keyName), "locked")
				return
			end
			hooks.InventoryChanged:Fire(player)
			model:SetAttribute("Unlocked", true)
			model:SetAttribute("UnlockedRound", workspace:GetAttribute("SurvivalRound") or 0)
			prompt.ActionText = "Search"
			prompt.HoldDuration = 1.2
			hint(player, ("You used the %s."):format(keyName), "unlock")
			openDoor(model)
			for _, e in ipairs(tbl.onUnlock or {}) do table.insert(list, { id = e.id, q = e.q }) end
		end
		setSearched(model, true)
		local cs = hooks:FindFirstChild("ContainerSearched") -- ProgressionService (XP, contracts)
		if cs then cs:Fire(player, model) end
		for _ = 1, rng:NextInteger(tbl.rolls[1], tbl.rolls[2]) do
			local id, qty = roll(tbl)
			table.insert(list, { id = id, q = qty })
			if tbl.bonusAmmo and AMMO_FOR[id] then
				table.insert(list, { id = AMMO_FOR[id][1], q = AMMO_FOR[id][2] })
			end
		end
		-- AdaptiveDifficulty (Hamlet-style supply): a struggling survivor may find a little more
		local dda = _G.TLN_DDA
		if dda then
			local ok, extra = pcall(dda.supplyFor, player)
			if ok then for _, e in ipairs(extra) do table.insert(list, e) end end
		end
		local ground = body.Position - Vector3.new(0, body.Size.Y / 2, 0)
		spill(list, ground)
	end)
end

for _, m in ipairs(containers:GetChildren()) do setupContainer(m) end
containers.ChildAdded:Connect(setupContainer)

local function refillAll()
	for _, m in ipairs(containers:GetChildren()) do
		if m:IsA("Model") then setSearched(m, false) end
	end
	local now = os.clock()
	for _, m in ipairs(itemsFolder:GetChildren()) do
		if m:GetAttribute("LootDrop") and now - (m:GetAttribute("SpawnedAt") or 0) > LOOT_LIFETIME then m:Destroy() end
	end
	print("[LootService] Containers refilled")
end

local function survivorNear(pos, range)
	for _, p in ipairs(game:GetService("Players"):GetPlayers()) do
		local r = p:GetAttribute("InGame") == true and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if r and (r.Position - pos).Magnitude < range then return true end
	end
	return false
end

-- round 0 = the ward emptied: every locker locks again
local function relock(round)
	for model, lock in pairs(lockers) do
		if not model.Parent then
			lockers[model] = nil
		elseif model:GetAttribute("Unlocked") == true then
			local since = round - (model:GetAttribute("UnlockedRound") or 0)
			if round == 0 or since < 0 or (since >= RELOCK_ROUNDS and not survivorNear(model:GetPivot().Position, RELOCK_CLEAR)) then
				lock()
				print(("[LootService] %s locked again"):format(model.Name))
			end
		end
	end
end

local lastRound = workspace:GetAttribute("SurvivalRound") or 0
workspace:GetAttributeChangedSignal("SurvivalRound"):Connect(function()
	local r = workspace:GetAttribute("SurvivalRound") or 0
	if r ~= lastRound then
		lastRound = r
		relock(r)
		refillAll()
	end
end)

---------------------------------------------------------------------------
-- Death bags
---------------------------------------------------------------------------
local bagsFolder = workspace:FindFirstChild("DroppedBags") or Instance.new("Folder")
bagsFolder.Name = "DroppedBags"
bagsFolder.Parent = workspace

hooks:WaitForChild("DropBag").Event:Connect(function(position, list, ownerName)
	if typeof(position) ~= "Vector3" or type(list) ~= "table" or #list == 0 then return end
	rayParams.FilterDescendantsInstances = { bagsFolder, itemsFolder, workspace:FindFirstChild("Enemies") }
	local hit = workspace:Raycast(position + Vector3.new(0, 4, 0), Vector3.new(0, -20, 0), rayParams)
	local ground = hit and hit.Position or (position - Vector3.new(0, 3, 0))

	local bag, body
	local lt = ServerStorage:FindFirstChild("LootTemplates")
	local duffel = lt and lt:FindFirstChild("Loot_Duffel")
	if duffel then
		bag = duffel:Clone()
		bag.Name = (ownerName or "Someone") .. "'s Bag"
		bag:PivotTo(CFrame.new(ground) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0))
		body = bag.PrimaryPart
		body.CanCollide = false
		body.CanTouch = false
	else
		bag = Instance.new("Model")
		bag.Name = (ownerName or "Someone") .. "'s Bag"
		body = Instance.new("Part")
		body.Name = "Body"; body.Size = Vector3.new(2.6, 1.1, 1.3)
		body.CFrame = CFrame.new(ground + Vector3.new(0, 0.55, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
		body.Color = Color3.fromRGB(34, 36, 34); body.Material = Enum.Material.Fabric
		body.Anchored = true; body.CanCollide = false; body.CanTouch = false
		body.Parent = bag
		bag.PrimaryPart = body
	end

	local tag = Instance.new("BillboardGui")
	tag.Size = UDim2.fromOffset(200, 24); tag.StudsOffset = Vector3.new(0, 2.2, 0); tag.AlwaysOnTop = false
	tag.MaxDistance = 60; tag.LightInfluence = 0.4; tag.Parent = body
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1); t.BackgroundTransparency = 1; t.TextScaled = true
	t.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
	t.TextColor3 = Color3.fromRGB(232, 224, 210); t.TextStrokeTransparency = 0.4
	t.Text = string.upper(bag.Name); t.Parent = tag

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Search"; prompt.ObjectText = bag.Name
	prompt.HoldDuration = 1.5; prompt.MaxActivationDistance = 8; prompt.RequiresLineOfSight = false
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OneGlobally
	prompt.Parent = body
	local contents = list
	prompt.Triggered:Connect(function(player)
		if not bag.Parent or not canSearch(player) then return end
		bag:Destroy()
		spill(contents, ground)
	end)

	bag.Parent = bagsFolder
	Debris:AddItem(bag, BAG_LIFETIME)
	print(("[LootService] Dropped %s with %d stacks"):format(bag.Name, #list))
end)

print("[LootService] Active - " .. #containers:GetChildren() .. " containers")

-- (real weapons) Dec 24 2026

-- (real weapons 5) Dec 24 2026

-- (store 1) Dec 24 2026: the bag is a backpack, no red lamp on it

-- (rifles 1) Dec 25 2026

-- (guns 2) Dec 25 2026

-- (war 1) Dec 26 2026

-- (guns 5) Jan 2 2027
