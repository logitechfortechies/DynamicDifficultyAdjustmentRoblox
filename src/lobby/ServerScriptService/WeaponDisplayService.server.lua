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
local Attach = require(modules:WaitForChild("WeaponAttachments"))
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

local Kit = require(modules:WaitForChild("HolsterKit"))
local Feel = require(modules:WaitForChild("WeaponFeel")) -- the same times as HolsterClient
local function pace(what, kind, id) return Feel.pace(what, (what == "stow" and Kit.STOW or Kit.DRAW)[kind], id, ItemRegistry.get(id)) end
local carried = {} -- player -> { back = { id, model }, hip = { id, model } }: the guns that hang on them
local function kindOf(id)
	local s = id and ItemRegistry.get(id)
	if type(s) ~= "table" or s.isWeapon ~= true then return nil end
	return tostring(s.idleAnimId or ""):find("Pistol") and "hip" or "back"
end
local function unhang(player, kind)
	local w = carried[player] and carried[player][kind]
	if w then carried[player][kind] = nil w.model:Destroy() end
end
local function clear(player)
	local cur = current[player]
	current[player] = nil
	if cur then
		if cur.motor then cur.motor:Destroy() end
		if cur.model then cur.model:Destroy() end
	end
end

-- Grips are authored for R6, on the Right Arm relative to its grip point (1 stud down, turned -90 deg
-- about X). (Dec 17 2026) On R15 the same grip is taken relative to the hand's own RightGripAttachment
-- (its whole CFrame, as AllyService.r15Grip does), so the gun sits in the fist on any avatar; the R15
-- hold clips (Assets\Animations\holds) are solved for this. Keep in step with WeaponController.
local R6_GRIP = CFrame.new(0, -1, 0) * CFrame.Angles(math.rad(-90), 0, 0)
local function gripC0(spec, hand)
	local px = tonumber(spec.gripPosX) or 0
	local py = tonumber(spec.gripPosY) or 0
	local pz = tonumber(spec.gripPosZ) or 0
	local c0 = CFrame.new(px, py, pz)
		* CFrame.Angles(math.rad(tonumber(spec.gripRotX) or 0), math.rad(tonumber(spec.gripRotY) or 0), math.rad(tonumber(spec.gripRotZ) or 0))
	if hand and hand.Name == "RightHand" then
		local att = hand:FindFirstChild("RightGripAttachment")
		local base = att and att.CFrame or (CFrame.new(0, -0.15, 0) * CFrame.Angles(math.rad(-90), 0, 0))
		c0 = base * R6_GRIP:Inverse() * c0
	end
	return c0
end

local function build(player, id, seq, stow)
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
		Attach.apply(model, id, player) -- the parts this player fitted (real weapons)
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
	local c0 = gripC0(spec, hand)
	-- start it in the hand, so nobody sees it pop in at the template's position for a frame
	model:PivotTo(hand.CFrame * c0 * handle.CFrame:ToObjectSpace(model:GetPivot()))
	model:SetAttribute("_TLNWeaponModel", true)
	model:SetAttribute("_TLNServerWeapon", true)
	model:SetAttribute("_TLNHighPolySkin", skinId ~= "Standard")
	model:SetAttribute("WeaponId", id)
	model:SetAttribute("WeaponSkinId", skinId)
	model:SetAttribute("EquipSeq", seq)
	-- Living elemental aura on Mythic / Covert / Classified / signature weapon skins (server-built -> squad sees it!)
	local auraNodes = {}
	local wfx = okCos and CosmeticCatalog and CosmeticCatalog.getWeaponFx and CosmeticCatalog.getWeaponFx(skinId) or nil
	if wfx then
		local att = Instance.new("Attachment")
		att.Name = "MythicAura"
		att.Position = Vector3.new(0, 0.14, -0.45)
		att.Parent = handle
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "SkinParticles"
		pe.Texture = "rbxassetid://6101261905"
		pe.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, wfx.core or Color3.new(1, 1, 1)),
			ColorSequenceKeypoint.new(0.45, wfx.primary),
			ColorSequenceKeypoint.new(1, wfx.secondary or wfx.primary),
		})
		local isTop = (wfx.tier == "Mythic" or wfx.tier == "Covert")
		pe.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, isTop and 0.24 or 0.15),
			NumberSequenceKeypoint.new(0.55, isTop and 0.12 or 0.08),
			NumberSequenceKeypoint.new(1, 0),
		})
		pe.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.12),
			NumberSequenceKeypoint.new(0.7, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
		pe.Lifetime = NumberRange.new(0.42, 0.92)
		pe.Rate = wfx.auraRate or 14
		pe.Speed = NumberRange.new(0.4, isTop and 1.8 or 1.1)
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.Drag = 2.4
		pe.LightEmission = 1
		pe.LightInfluence = 0
		pe.ZOffset = 0.2
		pe.Parent = att
		table.insert(auraNodes, pe)
		if isTop then
			local halo = Instance.new("ParticleEmitter")
			halo.Name = "SkinHalo"
			halo.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			halo.Color = ColorSequence.new(wfx.core or Color3.new(1, 1, 1), wfx.primary)
			halo.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, wfx.tier == "Mythic" and 0.34 or 0.24),
				NumberSequenceKeypoint.new(1, 0),
			})
			halo.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
			halo.Lifetime = NumberRange.new(0.5, 1.05)
			halo.Rate = wfx.tier == "Mythic" and 14 or 8
			halo.Speed = NumberRange.new(0.2, 0.9)
			halo.SpreadAngle = Vector2.new(180, 180)
			halo.Acceleration = Vector3.new(0, 1.6, 0)
			halo.LightEmission = 1
			halo.LightInfluence = 0
			halo.Parent = att
			table.insert(auraNodes, halo)
			local pl = Instance.new("PointLight")
			pl.Name = "SkinLight"
			pl.Color = wfx.primary
			pl.Brightness = wfx.tier == "Mythic" and 1.35 or 0.85
			pl.Range = wfx.tier == "Mythic" and 8.5 or 5.5
			pl.Shadows = false
			pl.Parent = att
			table.insert(auraNodes, pl)
		end
	end
	if stow then
		for _, n in ipairs(auraNodes) do n:Destroy() end
		for _, n in ipairs({ "_TLNWeaponModel", "_TLNServerWeapon", "EquipSeq" }) do model:SetAttribute(n, nil) end
		model.Name = "Stowed_" .. id
		model:SetAttribute("Stowed", true)
		local part = char:FindFirstChild(stow == "back" and "UpperTorso" or "LowerTorso")
		if not part then model:Destroy() return nil end
		local spot = stow == "back" and Kit.backSpot(char, model, handle, model:FindFirstChild("End", true) or handle) or Kit.hipSpot(char)
		model:PivotTo(part.CFrame * spot * handle.CFrame:ToObjectSpace(model:GetPivot()))
		local mo = Instance.new("Motor6D")
		mo.Name, mo.Part0, mo.Part1, mo.C0 = "WeaponGripS", part, handle, spot
		for _, d in ipairs(model:GetDescendants()) do if d:IsA("BasePart") then d.CastShadow = false end end
		mo.Parent = handle
		model.Parent = char
		return { id = id, model = model }
	end
	model.Parent = char
	local motor = Instance.new("Motor6D")
	motor.Name = "WeaponGrip"
	motor.Part0 = hand
	motor.Part1 = handle
	motor.C0 = c0
	motor.C1 = CFrame.new()
	motor.Parent = hand
	return { id = id, seq = seq, skinId = skinId, model = model, motor = motor, hidden = false, auraNodes = auraNodes }
end

local function hang(player, id)
	local kind = kindOf(id)
	local char = player.Character
	if not kind or not char or not char:FindFirstChild("UpperTorso") or (current[player] and current[player].id == id) then return end
	local ok, w = pcall(build, player, id, 0, kind)
	if not ok then warn("[WeaponDisplay] on the back: " .. tostring(w)) return end
	if not w then return end
	unhang(player, kind)
	carried[player] = carried[player] or {}
	carried[player][kind] = w
end
local function bare(player)
	clear(player)
	unhang(player, "back")
	unhang(player, "hip")
end
local function apply(player)
	scheduled[player] = nil
	lastApply[player] = os.clock()
	local want = desired[player]
	local cur = current[player]
	local wantSkin = want and want.id and tostring(player:GetAttribute("WeaponSkin_" .. want.id) or "Standard") or "Standard"
	if cur and want and cur.seq == want.seq and cur.skinId == wantSkin and cur.model.Parent then return end
	-- the old gun stays in the hand until it is behind the shoulder (or at the hip), then it hangs there
	local wait = 0
	local char = player.Character
	local kind = cur and kindOf(cur.id)
	if cur and kind and cur.model.Parent == char and char:FindFirstChild("UpperTorso") and (not want or want.id ~= cur.id) then
		current[player] = nil
		cur.model:SetAttribute("_TLNServerWeapon", nil)
		wait = Kit.STOW[kind].swap / pace("stow", kind, cur.id)
		task.delay(wait, function()
			if cur.motor then cur.motor:Destroy() end
			cur.model:Destroy()
			if player.Parent and player.Character == char then hang(player, cur.id) end
		end)
		wait = Kit.STOW[kind].go / pace("stow", kind, cur.id)
	else
		clear(player)
	end
	if want and want.id then
		local ok, res = pcall(build, player, want.id, want.seq)
		if ok then
			current[player] = res
			local k2 = res and kindOf(want.id)
			if k2 and char and char:FindFirstChild("UpperTorso") then
				-- it shows in the hand when the hand has been to the back / the hip for it
				res.model:SetAttribute("Hidden", true)
				task.delay(wait + Kit.DRAW[k2].swap / pace("draw", k2, want.id), function()
					if res.model.Parent and not res.hidden then res.model:SetAttribute("Hidden", false) end
					local w = carried[player] and carried[player][k2]
					if w and w.id == want.id and current[player] == res then unhang(player, k2) end
				end)
			end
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
			if cur.auraNodes then
				for _, node in ipairs(cur.auraNodes) do
					if node and node.Parent then node.Enabled = not arg end
				end
			end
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
	bare(player)
	desired[player] = nil
	-- dying drops the gun before DeathSystemServer ragdolls the body (it turns every Motor6D into
	-- a ball socket, so the gun would dangle from the corpse's hand)
	local hum = char:WaitForChild("Humanoid", 10)
	if hum then
		hum.Died:Connect(function()
			local cur = current[player]
			if cur and cur.model.Parent == char then clear(player) end
			unhang(player, "back")
			unhang(player, "hip")
			desired[player] = nil
		end)
	end
end
local function watch(player)
	player.CharacterAdded:Connect(function(char) onCharacter(player, char) end)
	if player.Character then task.spawn(onCharacter, player, player.Character) end
	player.AttributeChanged:Connect(function(attr)
		if attr:sub(1, 4) == "Att_" then
			local cur = current[player]
			if cur and cur.id == attr:sub(5) then cur.skinId = nil apply(player) end
			return
		end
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
	bare(player)
	carried[player] = nil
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
		-- the first long gun and the first pistol in the bag that are not in the hands
		for _, player in ipairs(Players:GetPlayers()) do
			local char = player.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 and char:FindFirstChild("UpperTorso") and os.clock() - (lastApply[player] or 0) > 1 then
				local ok, err = pcall(function()
					local held = current[player] and current[player].id
					local inv = ServerInventory.GetInventory(player) or {}
					local c = carried[player] or {}
					carried[player] = c
					for _, kind in ipairs({ "back", "hip" }) do
						local w = c[kind]
						if w and (w.model.Parent ~= char or w.id == held or ServerInventory.GetTotalQuantity(player, w.id) < 1) then unhang(player, kind) end
						if not c[kind] then
							local best, at
							for slot, it in pairs(inv) do
								if type(it) == "table" and it.id ~= held and kindOf(it.id) == kind and (not at or (tonumber(slot) or 99) < at) then best, at = it.id, tonumber(slot) or 99 end
							end
							if best then hang(player, best) end
						end
					end
				end)
				if not ok then warn("[WeaponDisplay] carried: " .. tostring(err)) end
			end
		end
	end
end)

print("[WeaponDisplay] Active - server-built held guns, aim sync")

-- (holster 1) Dec 25 2026

-- (pace 1) Dec 25 2026

-- (feel 1) Dec 26 2026
