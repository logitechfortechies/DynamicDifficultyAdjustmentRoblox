--!nocheck
-- WeaponDisplayService (Script, ServerScriptService, Ward + Lobby: keep them in step) - Dec 11 2026
-- The gun in your hands is built by the SERVER, so every player sees it. It used to be cloned by
-- WeaponController on your own client only, and nobody else ever saw a weapon in your hands.
--   EquipWeapon (RemoteEvent, client -> server)
--       (weaponId | nil, seq)  build / drop the held gun. seq is the client's equip counter; the
--                              model carries it (EquipSeq) so the client can swap its instant local
--                              copy for this one the moment it replicates.
--       ("hide", bool)         spells / parry / grabs hide the gun (model attribute Hidden)
--   AimSync (UnreliableRemoteEvent, client -> server)
--       (pitch, armsUp)        -> character attributes AimPitch / AimArms. RemoteWeaponPose turns
--                              them into head / arm pitch on everyone else's screen.
--   (WeaponFx, the per-shot flash / sound / tracer, is fired by WeaponServer.)
-- Validation: the weapon must be an ItemRegistry weapon that is in the player's server inventory;
-- requests are coalesced (one rebuild per MIN_GAP at most), so key spam can't flood the server;
-- a watchdog drops the gun if it leaves the inventory (death drop, stash, trade).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HG = ReplicatedStorage:WaitForChild("HorrorGame")
local remotes = HG:WaitForChild("Remotes")
local modules = HG:WaitForChild("Modules")
local ItemRegistry = require(modules:WaitForChild("ItemRegistry"))
local ServerInventory = require(modules:WaitForChild("ServerInventory"))
local okCos, CosmeticCatalog = pcall(require, modules:WaitForChild("CosmeticCatalog", 5))

local function remote(name, class)
	local r = remotes:FindFirstChild(name)
	if r and not r:IsA(class) then r:Destroy() r = nil end
	if not r then
		r = Instance.new(class)
		r.Name = name
		r.Parent = remotes
	end
	return r
end
local equipRemote = remote("EquipWeapon", "RemoteEvent")
local aimRemote = remote("AimSync", "UnreliableRemoteEvent")

local MIN_GAP = 0.06      -- seconds between rebuilds for one player
local AIM_GAP = 0.045     -- AimSync is sent at ~12 Hz; anything faster is dropped

local desired = {}        -- player -> { id = string?, seq = number }
local current = {}        -- player -> { id, seq, model, motor, hidden }
local scheduled = {}
local lastApply = {}
local lastAim = {}

local function strip(p)
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false   -- other players' bullets and cameras go straight through a held gun
	p.CanTouch = false
	p.Massless = true
end

local function clear(player)
	local cur = current[player]
	current[player] = nil
	if cur then
		if cur.motor then cur.motor:Destroy() end
		if cur.model then cur.model:Destroy() end
	end
end

local function gripC0(spec)
	return CFrame.new(tonumber(spec.gripPosX) or 0, tonumber(spec.gripPosY) or 0, tonumber(spec.gripPosZ) or 0)
		* CFrame.Angles(math.rad(tonumber(spec.gripRotX) or 0), math.rad(tonumber(spec.gripRotY) or 0), math.rad(tonumber(spec.gripRotZ) or 0))
end

local function build(player, id, seq)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return nil end
	local spec = ItemRegistry.get(id)
	if type(spec) ~= "table" or spec.isWeapon ~= true then return nil end
	if ServerInventory.GetTotalQuantity(player, id) < 1 then return nil end
	local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
	if not hand then return nil end
	local folder = HG:FindFirstChild("WeaponModel") or HG:FindFirstChild("WeaponModels")
	local src = nil
	local skinId = tostring(player:GetAttribute("WeaponSkin_" .. id) or "Standard")
	if okCos and CosmeticCatalog and CosmeticCatalog.resolveWeaponSource then
		src = CosmeticCatalog.resolveWeaponSource(player, id, spec.modelName)
	end
	if not src then
		src = folder and spec.modelName and folder:FindFirstChild(spec.modelName)
	end
	local model, handle
	if src and src:IsA("Model") then
		model = src:Clone()
		handle = model:FindFirstChild("Handle", true) or model:FindFirstChildWhichIsA("BasePart", true)
	elseif src and src:IsA("BasePart") then
		model = Instance.new("Model")
		model.Name = spec.modelName
		handle = src:Clone()
		handle.Name = "Handle"
		handle.Parent = model
	end
	if not model or not handle then return nil end
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then strip(d) end
	end
	local c0 = gripC0(spec)
	-- start it in the hand, so nobody sees it pop in at the template's position for a frame
	model:PivotTo(hand.CFrame * c0 * handle.CFrame:ToObjectSpace(model:GetPivot()))
	model:SetAttribute("_TLNWeaponModel", true)
	model:SetAttribute("_TLNServerWeapon", true)
	model:SetAttribute("_TLNHighPolySkin", skinId ~= "Standard")
	model:SetAttribute("WeaponId", id)
	model:SetAttribute("WeaponSkinId", skinId)
	model:SetAttribute("EquipSeq", seq)
	model.Parent = char
	local motor = Instance.new("Motor6D")
	motor.Name = "WeaponGrip"
	motor.Part0 = hand
	motor.Part1 = handle
	motor.C0 = c0
	motor.C1 = CFrame.new()
	motor.Parent = hand
	return { id = id, seq = seq, skinId = skinId, model = model, motor = motor, hidden = false }
end

local function apply(player)
	scheduled[player] = nil
	lastApply[player] = os.clock()
	local want = desired[player]
	local cur = current[player]
	local wantSkin = want and want.id and tostring(player:GetAttribute("WeaponSkin_" .. want.id) or "Standard") or "Standard"
	if cur and want and cur.seq == want.seq and cur.skinId == wantSkin and cur.model.Parent then return end
	clear(player)
	if want and want.id then
		local ok, res = pcall(build, player, want.id, want.seq)
		if ok then
			current[player] = res
		else
			warn("[WeaponDisplay] build failed:", res)
		end
	end
end

equipRemote.OnServerEvent:Connect(function(player, id, arg)
	if id == "hide" then
		local cur = current[player]
		if cur and cur.model.Parent and type(arg) == "boolean" and cur.hidden ~= arg then
			cur.hidden = arg
			cur.model:SetAttribute("Hidden", arg)
		end
		return
	end
	if id ~= nil and (type(id) ~= "string" or #id > 48) then return end
	if type(arg) ~= "number" or arg ~= arg or arg < 0 or arg > 1e9 then return end
	desired[player] = { id = id, seq = math.floor(arg) }
	if scheduled[player] then return end
	scheduled[player] = true
	local wait = math.max(0, MIN_GAP - (os.clock() - (lastApply[player] or 0)))
	if wait <= 0 then
		apply(player)
	else
		task.delay(wait, function()
			if player.Parent then apply(player) end
		end)
	end
end)

aimRemote.OnServerEvent:Connect(function(player, pitch, arms)
	if type(pitch) ~= "number" or pitch ~= pitch then return end
	local now = os.clock()
	if now - (lastAim[player] or 0) < AIM_GAP then return end
	lastAim[player] = now
	local char = player.Character
	if not char then return end
	char:SetAttribute("AimPitch", math.clamp(math.floor(pitch * 100 + 0.5) / 100, -1.3, 1.3))
	char:SetAttribute("AimArms", arms == true)
end)

local function onCharacter(player, char)
	clear(player)
	desired[player] = nil
	-- dying drops the gun before DeathSystemServer ragdolls the body (it turns every Motor6D into
	-- a ball socket, so the gun would dangle from the corpse's hand)
	local hum = char:WaitForChild("Humanoid", 10)
	if hum then
		hum.Died:Connect(function()
			local cur = current[player]
			if cur and cur.model.Parent == char then clear(player) end
			desired[player] = nil
		end)
	end
end
local function watch(player)
	player.CharacterAdded:Connect(function(char) onCharacter(player, char) end)
	if player.Character then task.spawn(onCharacter, player, player.Character) end
	player.AttributeChanged:Connect(function(attr)
		if attr:sub(1, 11) == "WeaponSkin_" then
			local wId = attr:sub(12)
			local cur = current[player]
			if cur and cur.id == wId and desired[player] and desired[player].id == wId then
				apply(player)
			end
		end
	end)
end
Players.PlayerAdded:Connect(watch)
for _, p in ipairs(Players:GetPlayers()) do watch(p) end
Players.PlayerRemoving:Connect(function(player)
	clear(player)
	desired[player], scheduled[player], lastApply[player], lastAim[player] = nil, nil, nil, nil
end)

-- watchdog: the gun leaves your hands when it leaves your inventory (or your character changes)
task.spawn(function()
	while true do
		task.wait(1.5)
		for player, cur in pairs(current) do
			local gone = not player.Parent or not cur.model.Parent or cur.model.Parent ~= player.Character
			if not gone then
				local ok, n = pcall(ServerInventory.GetTotalQuantity, player, cur.id)
				gone = ok and (tonumber(n) or 0) < 1
			end
			if gone then clear(player) end
		end
	end
end)

print("[WeaponDisplay] Active - server-built held guns, aim sync")
