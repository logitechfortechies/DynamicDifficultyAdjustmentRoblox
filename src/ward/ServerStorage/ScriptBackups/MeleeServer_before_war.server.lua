-- MeleeServer
--
-- Melee on top of the RE-style stagger -> kick flow:
--   light / heavy  swings with your best melee weapon (Fire Axe > Crowbar)
--   jab / cross    fists, no weapon wear; the cross can stagger
--   push           no damage, shoves zombies back and staggers them
--   charge         shoulder charge: everything it runs through takes damage
--                  and is knocked off its feet (brutes only stagger)
--   stomp          ground attack on an anomaly that's been knocked off its feet
--   grab / throw   [G] lifts a staggered anomaly (not brutes); [G] / attack
--                  throws it - it bowls over anything it flies into and
--                  slams into walls
--   heat           Heat Actions (Yakuza): melee hits fill the Heat meter
--                  (player attribute Heat, 0-100); at 50+ [Q] spends 50 on a
--                  finisher: CURB_STOMP (downed), EXECUTION (staggered, with a
--                  melee weapon), FISTICUFFS (anything), WALL_SLAM / HEAT_THROW
--                  (while carrying one). The player can't be hurt or grabbed
--                  for the length of it (character attribute HeatInvuln).
-- A staggered zombie shows the existing kick prompt, so push / cross / heavy
-- -> kick is the intended combo.
--
-- With PlaceConfig.PVP on, deployed players (InGame) can hit each other too:
-- same damage, and the victim's client is told to flinch / get knocked back
-- (MeleeImpact). It is off by default: public match servers are co-op.
--
-- The client (MeleeController) only says WHAT it did, plus the model it
-- soft-locked onto. This script checks ownership, cooldowns and reach (the
-- locked target gets some slack for lag, but must be in line of sight), waits
-- until the blow lands, applies damage / stagger / knockdown, shows the hit
-- (HitEffect) and wears the weapon down.

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage     = game:GetService("ServerStorage")

local modules         = ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Modules")
local ItemRegistry    = require(modules:WaitForChild("ItemRegistry"))
local ServerInventory = require(modules:WaitForChild("ServerInventory"))
local EnemyBrain      = require(modules:WaitForChild("EnemyBrain"))
-- (Dec 19 2026) melee skins: the equipped skin model (HorrorGame.WeaponSkins) replaces the default template
local okCos, CosmeticCatalog = pcall(require, modules:WaitForChild("CosmeticCatalog"))

local remotes       = ReplicatedStorage.HorrorGame:WaitForChild("Remotes")
local meleeRequest  = remotes:WaitForChild("MeleeRequest")
local meleeFeedback = remotes:WaitForChild("MeleeFeedback")
local hitEffect     = remotes:WaitForChild("HitEffect", 10)
local MeleeFx       = require(ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("MeleeFx"))
local meleeImpact   = remotes:FindFirstChild("MeleeImpact") or Instance.new("RemoteEvent")
meleeImpact.Name    = "MeleeImpact"
meleeImpact.Parent  = remotes
-- the attacker's damage numbers, hit marker, hit flash and combo counter (CombatFeedback)
local hitConfirm    = remotes:FindFirstChild("HitConfirm") or Instance.new("RemoteEvent")
hitConfirm.Name     = "HitConfirm"
hitConfirm.Parent   = remotes
local Debris        = game:GetService("Debris")

-- Impact sounds (Creator Store SFX), played at whatever got hit so everyone hears it
local SFX = {
	punch = { "rbxassetid://132504023010884", "rbxassetid://126895218143022", "rbxassetid://121339611256342" },
	heavy = { "rbxassetid://82235785832022", "rbxassetid://106216110417159" },
	blunt = { "rbxassetid://126976659766267" },
	slice = { "rbxassetid://9116197520", "rbxassetid://9116197517", "rbxassetid://9116197790" }, -- Pro Sound Effects "Knife Stab"
	crack = "rbxassetid://137212568357148",
	slam  = "rbxassetid://79476956608476",
}
local function playAt(part, id, volume, speed)
	if not part then return end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume or 0.8
	s.PlaybackSpeed = speed or (0.92 + math.random() * 0.16)
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 6
	s.RollOffMaxDistance = 90
	s.Parent = part
	s:Play()
	Debris:AddItem(s, 3)
end

-- Combos: consecutive attacks within COMBO_RESET of each other build a
-- string (1-4). Each step hits 12% harder; the 4th - the uppercut, or a
-- weapon's heavy - is a finisher that knocks the target off its feet.
local COMBO_RESET = 1.1
local COMBO_BONUS = 0.12
local comboStep, comboAt = {}, {}
local templates     = ServerStorage:WaitForChild("ItemTemplates")
local hooks         = ServerStorage:WaitForChild("GameHooks")

local MELEE_PVP      = require(ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("PlaceConfig")).PVP == true -- deployed players can hit each other with melee
local LAG_SLACK      = 2.5   -- extra reach for the soft-locked target (studs)
local COOLDOWN_SLACK = 0.85  -- requests may arrive a little early (network jitter)

-- hitAt must match the animation clips (AnimAuthoring: LIGHT_A/B, HEAVY, PUSH,
-- JAB, CROSS, CHARGE_DASH). charge checks every 0.05s for `window` seconds.
local KINDS = {
	light  = { hitAt = 0.18, duration = 0.46, range = 6.5, cone = 0.55, cooldown = 0.36, weapon = true },
	heavy  = { hitAt = 0.45, duration = 0.95, range = 7.5, cone = 0.50, cooldown = 0.90, weapon = true },
	push   = { hitAt = 0.20, duration = 0.60, range = 6.0, cone = 0.45, cooldown = 1.10 },
	jab    = { hitAt = 0.12, duration = 0.36, range = 5.5, cone = 0.55, cooldown = 0.24, damage = 8,  stagger = 0.05 },
	cross  = { hitAt = 0.15, duration = 0.42, range = 6.0, cone = 0.55, cooldown = 0.30, damage = 12, stagger = 0.25 },
	hook   = { hitAt = 0.16, duration = 0.44, range = 5.8, cone = 0.50, cooldown = 0.32, damage = 14, stagger = 0.40 },
	uppercut = { hitAt = 0.22, duration = 0.58, range = 5.8, cone = 0.55, cooldown = 0.55, damage = 20, stagger = 1.0, finisher = true, force = 26 },
	charge = { hitAt = 0.04, duration = 0.55, range = 4.0, cone = 0.15, cooldown = 2.40, damage = 18, window = 0.55, maxTargets = 3, force = 34 },
	-- roundhouse: the string's kick finisher ([RMB]/[Z] after two hits), a wide
	-- arc that floors up to four; counter: the riposte right after a parry
	-- (only within needsParry seconds of a ParryServer success)
	roundhouse = { hitAt = 0.30, duration = 0.75, range = 6.8, cone = -0.2, cooldown = 0.70, damage = 18, stagger = 1.0, finisher = true, force = 30, maxTargets = 4 },
	counter  = { hitAt = 0.20, duration = 0.60, range = 6.0, cone = 0.45, cooldown = 0.50, damage = 26, stagger = 1.0, finisher = true, force = 22, needsParry = 1.4 },
	stomp  = { hitAt = 0.30, duration = 0.65, range = 6.5, cone = 0.20, cooldown = 0.70, damage = 22 },
	grab   = { range = 6.0, cone = 0.30 },
	throw  = { hitAt = 0.32 },
}
local HEAT_GAIN = { jab = 4, cross = 6, hook = 7, uppercut = 10, light = 6, heavy = 9, stomp = 10, charge = 8, throw = 8, collide = 6, wallslam = 10, kill = 8, roundhouse = 9, counter = 12 }
-- the weapon stays in the hand this long after a swing, for the ready stance
-- (MeleeController plays Melee 1H / 2H Ready meanwhile)
local WEAPON_LINGER = 2.4
local HELD = 1e6 -- (Dec 11 2026) drawn on the weapon wheel: stays in the hand like a gun until put away
local PUSH_TARGETS = 4
local PUSH_STAGGER = 1.0       -- normal zombies always stagger
local TANK_PUSH_STAGGER = 0.25 -- tanks mostly shrug it off

local busyUntil = {}   -- player -> os.clock() when they can act again
local durability = {}  -- player -> { [itemId] = hits left on the current one }

-- (Dec 11 2026) the weapon wheel (WeaponWheel -> MeleeController "draw"): the melee weapon picked
-- there is the one swung (choice), and while drawn it is held like a gun (drawn; player attribute
-- MeleeDrawn, "Fists" for bare hands). Without a choice the best weapon is used, as before.
local choice = {} -- player -> itemId | "Fists"
local drawn = {}  -- player -> itemId | "Fists"
local function bestMelee(player)
	local pick = choice[player]
	if pick == "Fists" then return nil end
	local best, bestRank = nil, -1
	for _, slot in pairs(ServerInventory.GetInventory(player)) do
		local data = slot and ItemRegistry.get(slot.id)
		if data and data.isMelee then
			if slot.id == pick then return pick end
			if (data.meleeRank or 0) > bestRank then best, bestRank = slot.id, data.meleeRank or 0 end
		end
	end
	return best
end
local function setDrawn(player, v)
	drawn[player] = v
	if player:GetAttribute("MeleeDrawn") ~= v then player:SetAttribute("MeleeDrawn", v) end
end

local function canAct(player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	-- deployed in a match, or sparring in the Sanctuary's ring (BoxingService)
	return (player:GetAttribute("InGame") == true or player:GetAttribute("InRing") == true)
		and hum ~= nil and hum.Health > 0
		and hum.SeatPart == nil -- (Dec 22) nobody fights with fists from a vehicle seat or the roof gun
		and char:GetAttribute("Downed") ~= true
		and char:GetAttribute("IsGrabbed") ~= true
		and player:GetAttribute("IsGrabbed") ~= true
end

-- how far the melee weapon is tipped toward the forearm's line (degrees about the hand's X axis)
local MELEE_TILT = { CombatKnife = -60, FireAxe = -25, Crowbar = -25 }

-- Show the weapon in the right hand for the length of the swing (replicates
-- to everyone, unlike a client-side model).
local function showWeapon(char, itemId, seconds)
	local arm = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
	local template = templates:FindFirstChild(itemId)
	if not arm or not template then return end
	-- the player's equipped melee skin, if any (same size, grip and axes as the default model)
	local plr = Players:GetPlayerFromCharacter(char)
	local skinSrc = nil
	if plr and okCos and CosmeticCatalog and CosmeticCatalog.resolveWeaponSource then
		local okS, res = pcall(CosmeticCatalog.resolveWeaponSource, plr, itemId, nil)
		if okS and typeof(res) == "Instance" and res:IsA("Model") then skinSrc = res end
	end
	local skinKey = skinSrc and skinSrc.Name or "Standard"
	local old = char:FindFirstChild("MeleeWeapon")
	local token = (old and old:GetAttribute("Token") or 0) + 1
	if old and old:GetAttribute("ItemId") == itemId and (old:GetAttribute("SkinKey") or "Standard") == skinKey then
		-- still in the hand from the last swing: just keep it there longer
		old:SetAttribute("Token", token)
		task.delay(seconds, function()
			if old.Parent and old:GetAttribute("Token") == token then old:Destroy() end
		end)
		return
	end
	if old then old:Destroy() end
	local m = (skinSrc or template):Clone()
	m.Name = "MeleeWeapon"
	m:SetAttribute("ItemId", itemId)
	m:SetAttribute("SkinKey", skinKey)
	m:SetAttribute("Token", token)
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
	local gripY = -1
	if arm.Name == "RightHand" then
		local att = arm:FindFirstChild("RightGripAttachment")
		gripY = (att and att.Position.Y or -0.14) - 0.05
	end
	-- (Dec 17 2026) the wrist is cocked so the blade / haft runs on along the forearm instead of standing
	-- square to it (a knife pointed at the sky in every stab, an axe swung with its head up): -60 deg for
	-- one-handed weapons, -25 for two-handed ones. R6 and R15 alike (hand space).
	local tilt = MELEE_TILT[itemId] or (ItemRegistry.get(itemId) or {}).meleeTilt or -45 -- (arms patch)
	m:PivotTo(arm.CFrame * CFrame.new(0, gripY, -0.15) * CFrame.Angles(math.rad(tilt), 0, 0))
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = arm
	weld.Part1 = handle
	weld.Parent = handle
	m.Parent = char
	task.delay(seconds, function()
		if m.Parent and m:GetAttribute("Token") == token then m:Destroy() end
	end)
end

local function enemyType(model)
	local t = model:FindFirstChild("Type")
	return t and t.Value or ""
end

---------------------------------------------------------------------------
-- Targets: anomalies in workspace.Enemies, plus deployed players (MELEE_PVP)
---------------------------------------------------------------------------
local function asTarget(model, attacker)
	if typeof(model) ~= "Instance" or not model:IsA("Model") then return nil end
	local hum = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not hum or not root or hum.Health <= 0 then return nil end
	local victim = Players:GetPlayerFromCharacter(model)
	if victim then
		if not MELEE_PVP or victim == attacker or victim:GetAttribute("InGame") ~= true then return nil end
		if model:GetAttribute("Downed") == true then return nil end
	else
		local enemies = workspace:FindFirstChild("Enemies")
		if not enemies or model.Parent ~= enemies then return nil end
	end
	return { model = model, hum = hum, root = root, player = victim }
end

local function victims(attacker)
	local list = {}
	local enemies = workspace:FindFirstChild("Enemies")
	for _, m in ipairs(enemies and enemies:GetChildren() or {}) do table.insert(list, m) end
	if MELEE_PVP then
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= attacker and p.Character then table.insert(list, p.Character) end
		end
	end
	return list
end

-- nothing solid between the attacker's head and the target (other bodies don't block)
local losParams = RaycastParams.new()
losParams.FilterType = Enum.RaycastFilterType.Exclude
local function clearLine(char, t)
	local head = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
	if not head then return false end
	local ignore = { char, t.model }
	local enemies = workspace:FindFirstChild("Enemies")
	if enemies then table.insert(ignore, enemies) end
	for _, p in ipairs(Players:GetPlayers()) do if p.Character then table.insert(ignore, p.Character) end end
	losParams.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(head.Position, t.root.Position - head.Position, losParams)
	return hit == nil or not hit.Instance.CanCollide or hit.Instance.Transparency >= 0.9
end

local function findTargets(attacker, char, spec, maxTargets, hint, exclude)
	local root = char:FindFirstChild("HumanoidRootPart")
	if not root then return {} end
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit
	local found, seen = {}, {}
	-- the soft-locked target: generous reach (lag) and no cone (the client
	-- turned to face it), but it must be close and not behind a wall
	local locked = hint and asTarget(hint, attacker)
	if locked and not (exclude and exclude[locked.model]) then
		local off = locked.root.Position - root.Position
		local d = Vector3.new(off.X, 0, off.Z).Magnitude
		if d <= spec.range + LAG_SLACK and math.abs(off.Y) < 6 and clearLine(char, locked) then
			locked.dist = d
			seen[locked.model] = true
		else
			locked = nil
		end
	else
		locked = nil
	end
	for _, model in ipairs(victims(attacker)) do
		if not seen[model] and not (exclude and exclude[model]) then
			local t = asTarget(model, attacker)
			if t then
				local offset = t.root.Position - root.Position
				local flat = Vector3.new(offset.X, 0, offset.Z)
				local dist = flat.Magnitude
				if dist <= spec.range and math.abs(offset.Y) < 5 and (dist < 1.5 or look:Dot(flat.Unit) >= spec.cone) then
					t.dist = dist
					table.insert(found, t)
				end
			end
		end
	end
	table.sort(found, function(a, b) return a.dist < b.dist end)
	if locked then table.insert(found, 1, locked) end
	while #found > maxTargets do table.remove(found) end
	return found
end

---------------------------------------------------------------------------
-- Effects of a hit
---------------------------------------------------------------------------
local function stagger(t)
	local brain = EnemyBrain.getByModel(t.model)
	if brain and brain.state ~= "Stagger" and brain.state ~= "Dead" then
		pcall(function() brain:enterStagger() end)
	end
end

-- a player who gets hit: their own client flinches / slides back (it owns the body)
local function impactPlayer(attackerRoot, t, speed, stun)
	local away = Vector3.new(t.root.Position.X - attackerRoot.Position.X, 0, t.root.Position.Z - attackerRoot.Position.Z)
	away = away.Magnitude > 0.1 and away.Unit or Vector3.new(attackerRoot.CFrame.LookVector.X, 0, attackerRoot.CFrame.LookVector.Z).Unit
	meleeImpact:FireClient(t.player, { dir = away, speed = speed, time = 0.2, stun = stun })
end

-- (Dec 23 2026) every blow lands somewhere and goes somewhere (MeleeFx): a hook turns the head, an uppercut lifts it,
-- a swing opens the side it comes from, and the target is moved by it. Everyone sees the same thing; the attacker's
-- own client has already played it on the contact frame (MeleeController predicts it).
local function showHit(attackerRoot, t, kind, side, itemId, power)
	local c = MeleeFx.contact(attackerRoot, t.model, kind, side, itemId)
	if not c then return end
	if power then c.power = power end
	if hitEffect then hitEffect:FireAllClients(c) end
	if c.move > 0 and not t.player then
		local tank = t.root.Size.Y > 2.6
		task.defer(MeleeFx.shove, t.root, c.fwd, c.move * (tank and 0.25 or 1), 0.16)
	end
end

local function damage(player, t, amount)
	t.model:SetAttribute("LastHitBy", player.UserId) -- kill rewards (WardSecretsService)
	-- squad role perks (RosterService): Martial Artist, Rally
	t.hum:TakeDamage(amount * (_G.TLN_RoleMult and _G.TLN_RoleMult(player, "melee") or 1))
end

-- tell the attacker what landed: damage number, marker, hit flash, combo count
local function confirm(player, t, amount, finisher, kind)
	local part = t.model:FindFirstChild("Head") or t.root
	hitConfirm:FireClient(player, {
		damage = math.floor(amount + 0.5), position = part.Position + Vector3.new(0, 0.8, 0),
		crit = finisher == true, kill = t.hum.Health <= 0, melee = true, model = t.model,
		finisher = finisher == true, kind = kind,
	})
end

local function impactSound(t, kind, itemId, finisher)
	local part = t.model:FindFirstChild("Head") or t.root
	if itemId and (ItemRegistry.get(itemId) or {}).bladed then
		playAt(part, SFX.slice[math.random(#SFX.slice)], finisher and 1 or 0.85)
	elseif itemId then
		playAt(part, SFX.blunt[1], finisher and 1 or 0.8, finisher and 0.85 or nil)
	elseif finisher or kind == "cross" or kind == "hook" then
		playAt(part, SFX.heavy[math.random(#SFX.heavy)], finisher and 1 or 0.85)
	else
		playAt(part, SFX.punch[math.random(#SFX.punch)], 0.75)
	end
	if finisher then playAt(part, SFX.crack, 0.7) end
end

local function wearDown(player, itemId)
	local data = ItemRegistry.get(itemId)
	local max = data and data.durability or 50
	if data and data.unbreakable then return max, max, false end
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
-- the hits a drawn weapon has left, for the ring HUD (WeaponHUDController)
local function publishDurability(player, itemId)
	local data = ItemRegistry.get(itemId)
	local max = data and data.durability or 50
	player:SetAttribute("MeleeDurability", (durability[player] and durability[player][itemId]) or max)
	player:SetAttribute("MeleeDurabilityMax", max)
end

---------------------------------------------------------------------------
-- Heat: melee hits fill it, it drains once you stop fighting. Published as
-- the player attribute Heat; a blue aura burns while a Heat Action is ready.
---------------------------------------------------------------------------
local HEAT_MAX, HEAT_COST = 100, 50
local HEAT_IDLE, HEAT_DRAIN = 6, 3 -- seconds without a hit before it drains; drain per second
local heat, heatAt = {}, {}

local function setAura(player, on)
	local char = player.Character
	local torso = char and (char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso"))
	if not torso then return end
	local aura = torso:FindFirstChild("HeatAura")
	on = false -- (Dec 23 2026) no more blue flames and lamp on the body: the meter says it. This only clears old ones.
	if on and not aura then
		aura = Instance.new("ParticleEmitter")
		aura.Name = "HeatAura"
		aura.Texture = "rbxasset://textures/particles/fire_main.dds"
		aura.Color = ColorSequence.new(Color3.fromRGB(90, 190, 255), Color3.fromRGB(30, 90, 255))
		aura.LightEmission = 1
		aura.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.3), NumberSequenceKeypoint.new(1, 0) })
		aura.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) })
		aura.Lifetime = NumberRange.new(0.35, 0.6)
		aura.Rate = 28
		aura.Speed = NumberRange.new(1.5, 3)
		aura.SpreadAngle = Vector2.new(180, 180)
		aura.Acceleration = Vector3.new(0, 6, 0)
		aura.Parent = torso
		local glow = Instance.new("PointLight")
		glow.Name = "HeatGlow"; glow.Color = Color3.fromRGB(80, 170, 255); glow.Range = 8; glow.Brightness = 1.1; glow.Shadows = false
		glow.Parent = torso
	elseif not on and aura then
		aura:Destroy()
		local g = torso:FindFirstChild("HeatGlow")
		if g then g:Destroy() end
	end
end

local function addHeat(player, n)
	if n > 0 and _G.TLN_RoleMult then n *= _G.TLN_RoleMult(player, "heat") end -- Martial Artist
	local v = math.clamp((heat[player] or 0) + n, 0, HEAT_MAX)
	heat[player] = v
	if n > 0 then heatAt[player] = os.clock() end
	local shown = math.floor(v + 0.5)
	if player:GetAttribute("Heat") ~= shown then player:SetAttribute("Heat", shown) end
	setAura(player, v >= HEAT_COST)
end
_G.TLN_AddHeat = addHeat -- RosterService: the Martial Artist's Focus

---------------------------------------------------------------------------
-- Attacks
---------------------------------------------------------------------------
local function strike(player, char, kind, spec, itemId, hint, step, finisher)
	local root = char:FindFirstChild("HumanoidRootPart")
	if not root then return {} end
	local targets
	if kind == "push" then
		targets = findTargets(player, char, spec, PUSH_TARGETS, hint)
		for _, t in ipairs(targets) do
			if t.player then
				impactPlayer(root, t, 18, 0.4)
			else
				local chance = enemyType(t.model) == "Tank" and TANK_PUSH_STAGGER or PUSH_STAGGER
				if math.random() < chance then stagger(t) end
				showHit(root, t, "push") -- it goes back on its heels (still inside kick range)
			end
		end
		return targets
	end
	if kind == "stomp" then
		-- only something already on the ground
		local down = nil
		for _, t in ipairs(findTargets(player, char, spec, 4, hint)) do
			local b = not t.player and EnemyBrain.getByModel(t.model)
			if b and b.state == "Ragdoll" then down = t break end
		end
		if not down then return {} end
		damage(player, down, spec.damage)
		showHit(root, down, "stomp")
		playAt(down.model:FindFirstChild("Torso") or down.root, SFX.slam, 0.9)
		confirm(player, down, spec.damage, false, "stomp")
		addHeat(player, HEAT_GAIN.stomp + (down.hum.Health <= 0 and HEAT_GAIN.kill or 0))
		return { down }
	end
	local data = itemId and ItemRegistry.get(itemId)
	local dmg, chance, maxTargets = spec.damage, spec.stagger, spec.maxTargets or 1
	if spec.weapon then
		dmg = (kind == "heavy") and (data.meleeHeavy or 20) or (data.meleeLight or 10)
		chance = (kind == "heavy") and (data.meleeStaggerHeavy or 0.5) or (data.meleeStaggerLight or 0.2)
		maxTargets = (kind == "heavy") and (data.meleeCleave or 1) or (data.meleeCleaveLight or 1)
		if data.meleeReach then -- a long blade reaches further
			spec = table.clone(spec)
			spec.range += data.meleeReach
		end
		if data.meleeCone and kind == "heavy" then -- a wide sweep (kanabo)
			spec = table.clone(spec)
			spec.cone = data.meleeCone
		end
	end
	local perk = data and data.perk or {} -- (real weapons) one perk per weapon: WeaponRealism
	-- each step of a string hits a little harder
	dmg = dmg * (1 + COMBO_BONUS * math.clamp((step or 1) - 1, 0, 3))
	targets = findTargets(player, char, spec, maxTargets, hint)
	for _, t in ipairs(targets) do
		local brain = not t.player and EnemyBrain.getByModel(t.model)
		local sturdy = t.player ~= nil or enemyType(t.model) == "Tank" or not brain or brain.config.CanBeKicked == false
		-- SILENT KILL (bayonet): it never saw you coming
		local base = dmg
		local dmg = dmg
		if perk.unseen and brain and not sturdy and (brain.state == "Idle" or brain.state == "Wander" or brain.state == "Patrol" or brain.state == "Investigate" or brain.state == "Routine") then dmg = base * perk.unseen end
		if (finisher or (perk.floorAll and kind == "heavy")) and not sturdy then -- ONI'S CLUB (kanabo)
			-- the finisher puts it on the floor (then [X]/LMB on it is a stomp)
			t.model:SetAttribute("LastHitBy", player.UserId)
			local ok = pcall(function() brain:knockDown(player, dmg, spec.force or 24) end)
			if not ok then damage(player, t, dmg) end
		else
			damage(player, t, dmg)
		end
		showHit(root, t, kind, (kind == "light" and (step or 1) % 2 == 0) and -1 or 1, itemId, finisher and 2.1 or nil)
		impactSound(t, kind, itemId, finisher)
		confirm(player, t, dmg, finisher, kind)
		addHeat(player, (HEAT_GAIN[kind] or 0) + (finisher and 4 or 0) + (t.hum.Health <= 0 and HEAT_GAIN.kill or 0))
		if t.player then
			impactPlayer(root, t, (finisher or kind == "heavy" or kind == "cross") and 14 or 7, (finisher or kind == "heavy") and 0.5 or 0.2)
		elseif finisher or (perk.floorAll and kind == "heavy" and not sturdy) then
			if sturdy and t.hum.Health > 0 then stagger(t) end -- brutes only stagger
		else
			local c = enemyType(t.model) == "Tank" and chance * 0.4 or chance
			if t.hum.Health > 0 and math.random() < c then stagger(t) end
			-- BELL RINGER (shovel): a heavy blow keeps them stunned
			if perk.stun and kind == "heavy" and t.hum.Health > 0 and brain then
				task.spawn(function()
					local stop = os.clock() + perk.stun * (enemyType(t.model) == "Tank" and 0.4 or 1)
					while os.clock() < stop and t.model.Parent and t.hum.Health > 0 do
						if brain.state ~= "Stagger" and brain.state ~= "Ragdoll" and brain.state ~= "GettingUp" and brain.state ~= "Dead" then stagger(t) end
						task.wait(0.25)
					end
				end)
			end
		end
	end
	-- BREAKER (axe): a heavy swing with nobody in front goes into the wall, the barricade, the door
	if #targets == 0 and perk.world and kind == "heavy" then
		local root = char:FindFirstChild("HumanoidRootPart")
		local gh = game:GetService("ServerStorage"):FindFirstChild("GameHooks")
		local ws = gh and gh:FindFirstChild("WorldShot")
		if root and ws then
			local rp = RaycastParams.new()
			rp.FilterType, rp.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { char }
			local r = workspace:Raycast(root.Position, root.CFrame.LookVector * 8, rp)
			if r then ws:Fire(player, r.Instance, r.Position, r.Normal, dmg * perk.world) end
		end
	end
	return targets
end

-- the shoulder charge keeps checking while the attacker drives forward; each
-- target is hit once, and every hit is reported straight away (hit-stop)
local function chargeRun(player, char, spec, hint)
	local root = char:FindFirstChild("HumanoidRootPart")
	if not root then return 0 end
	local hitSet, hits = {}, 0
	local t0 = os.clock()
	while os.clock() - t0 < spec.window and hits < spec.maxTargets do
		if not canAct(player) or player.Character ~= char then break end
		for _, t in ipairs(findTargets(player, char, spec, spec.maxTargets - hits, hint, hitSet)) do
			hitSet[t.model] = true
			hits += 1
			showHit(root, t, "charge")
			playAt(t.model:FindFirstChild("Torso") or t.root, SFX.heavy[1], 0.95, 0.8)
			confirm(player, t, spec.damage, true, "charge")
			addHeat(player, HEAT_GAIN.charge)
			if t.player then
				damage(player, t, spec.damage)
				impactPlayer(root, t, 34, 0.9)
			else
				local brain = EnemyBrain.getByModel(t.model)
				local sturdy = enemyType(t.model) == "Tank" or not brain or brain.config.CanBeKicked == false
				if sturdy then
					damage(player, t, math.floor(spec.damage * 0.5))
					if brain and t.hum.Health > 0 and math.random() < 0.35 then stagger(t) end
				else
					t.model:SetAttribute("LastHitBy", player.UserId)
					local ok = pcall(function() brain:knockDown(player, spec.damage, spec.force) end)
					if not ok then damage(player, t, spec.damage) end
				end
			end
			meleeFeedback:FireClient(player, { kind = "charge", hits = 1 })
		end
		task.wait(0.05)
	end
	return hits
end

---------------------------------------------------------------------------
-- Grab and throw
---------------------------------------------------------------------------
local held = {} -- player -> the anomaly brain they're carrying
local function holding(player)
	local b = held[player]
	if b and not b.isDead and b.state == "Held" and b._heldBy == player then return b end
	held[player] = nil
	return nil
end

local wallParams = RaycastParams.new()
wallParams.FilterType = Enum.RaycastFilterType.Exclude
local function bodiesToIgnore()
	local ig = {}
	for _, n in ipairs({ "Enemies", "Items", "DroppedBags" }) do
		local f = workspace:FindFirstChild(n)
		if f then table.insert(ig, f) end
	end
	for _, p in ipairs(Players:GetPlayers()) do if p.Character then table.insert(ig, p.Character) end end
	return ig
end
-- a solid, anchored surface (a wall) within dist along dir
local function solidAhead(origin, dir, dist)
	wallParams.FilterDescendantsInstances = bodiesToIgnore()
	local hit = workspace:Raycast(origin, dir * dist, wallParams)
	if hit and hit.Instance.Anchored and hit.Instance.CanCollide and hit.Instance.Transparency < 0.9 then return hit end
	return nil
end

local function doGrab(player, char, hint)
	if holding(player) then return end
	local why = "nothing"
	for _, t in ipairs(findTargets(player, char, KINDS.grab, 4, hint)) do
		if not t.player then
			local b = EnemyBrain.getByModel(t.model)
			if b then
				if b.config.CanBeKicked == false or enemyType(t.model) == "Tank" then
					why = "heavy"
				elseif b.state ~= "Stagger" and b.state ~= "GettingUp" then
					why = "stagger"
				elseif b:beginHeld(player) then
					held[player] = b
					meleeFeedback:FireClient(player, { kind = "grab", ok = true })
					return
				end
			end
		end
	end
	meleeFeedback:FireClient(player, { kind = "grab", ok = false, why = why })
end

-- the thrown body bowls over anything it flies into and hurts on a wall
local function trackFlight(player, brain, power)
	local hitSet = { [brain.model] = true }
	local t0 = os.clock()
	local slammed = false
	local enemies = workspace:FindFirstChild("Enemies")
	task.wait(0.05)
	while os.clock() - t0 < 1.3 and brain.model.Parent and not brain.isDead do
		local root = brain.root
		local vel = root.AssemblyLinearVelocity
		for _, m in ipairs(enemies and enemies:GetChildren() or {}) do
			if not hitSet[m] then
				local r = m:FindFirstChild("HumanoidRootPart")
				local hum = m:FindFirstChildOfClass("Humanoid")
				if r and hum and hum.Health > 0 and (r.Position - root.Position).Magnitude < 4.5 then
					hitSet[m] = true
					m:SetAttribute("LastHitBy", player.UserId)
					local other = EnemyBrain.getByModel(m)
					if other and other.config.CanBeKicked ~= false and enemyType(m) ~= "Tank" then
						pcall(function() other:knockDown(player, 12 * power, 12) end)
					else
						hum:TakeDamage(8 * power)
					end
					brain.model:SetAttribute("LastHitBy", player.UserId)
					brain.humanoid:TakeDamage(6 * power)
					addHeat(player, HEAT_GAIN.collide)
					meleeFeedback:FireClient(player, { kind = "collide", hits = 1 })
				end
			end
		end
		if not slammed and vel.Magnitude > 18 then
			local hit = solidAhead(root.Position, vel.Unit, 2.8)
			if hit then
				slammed = true
				brain.model:SetAttribute("LastHitBy", player.UserId)
				brain.humanoid:TakeDamage(14 * power)
				addHeat(player, HEAT_GAIN.wallslam)
				if hitEffect then hitEffect:FireAllClients({ position = hit.Position, normal = hit.Normal, isHumanoid = true, hitPart = root }) end
				meleeFeedback:FireClient(player, { kind = "wallslam", hits = 1 })
			end
		end
		task.wait(0.05)
	end
end

local function doThrow(player, power, dmg, force)
	local b = holding(player)
	if not b then return end
	held[player] = nil
	b.model:SetAttribute("LastHitBy", player.UserId)
	if b:throwFrom(player, dmg, force) then
		addHeat(player, HEAT_GAIN.throw)
		meleeFeedback:FireClient(player, { kind = "throw", hits = 1 })
		task.spawn(trackFlight, player, b, power)
	end
end

---------------------------------------------------------------------------
-- Heat Actions. The client picks one from what it sees (so the animation
-- starts at once); this checks the situation really matches.
---------------------------------------------------------------------------
local HEAT_ACTIONS = {
	CURB_STOMP = { duration = 1.15, need = "down" },
	EXECUTION  = { duration = 1.30, need = "staggered", weapon = true },
	FISTICUFFS = { duration = 1.45, need = "any" },
	WALL_SLAM  = { duration = 0.70, need = "holdingWall" },
	HEAT_THROW = { duration = 0.75, need = "holding" },
}
local function heatTarget(player, char, hint, need)
	for _, t in ipairs(findTargets(player, char, { range = 7, cone = 0.2 }, 4, hint)) do
		if not t.player then
			local b = EnemyBrain.getByModel(t.model)
			local st = b and b.state
			if b and st ~= "Dead" and st ~= "Held" then
				if need == "down" and st == "Ragdoll" then return t, b end
				if need == "staggered" and (st == "Stagger" or st == "GettingUp" or st == "Ragdoll") then return t, b end
				if need == "any" and st ~= "Ragdoll" then return t, b end
			end
		end
	end
	return nil
end

local function doHeat(player, char, action, hint)
	local a = HEAT_ACTIONS[action]
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local function deny() meleeFeedback:FireClient(player, { kind = "heatDenied", action = action }) end
	if not a or not root or (heat[player] or 0) < HEAT_COST then return deny() end
	local t, b, itemId
	if a.need == "holding" or a.need == "holdingWall" then
		b = holding(player)
		if not b then return deny() end
		if a.need == "holdingWall" then
			local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit
			if not solidAhead(root.Position, look, 7.5) then return deny() end
		end
	else
		if a.weapon then
			itemId = bestMelee(player)
			if not itemId then return deny() end
		end
		t, b = heatTarget(player, char, hint, a.need)
		if not t then return deny() end
	end
	addHeat(player, -HEAT_COST)
	busyUntil[player] = os.clock() + a.duration * COOLDOWN_SLACK
	char:SetAttribute("HeatInvuln", true)
	task.delay(a.duration + 0.15, function() if char.Parent then char:SetAttribute("HeatInvuln", nil) end end)
	local tank = t and enemyType(t.model) == "Tank"
	local mult = tank and 0.5 or 1
	local function hit(amount, kind, sound)
		if not t or t.hum.Health <= 0 or player.Character ~= char then return end
		damage(player, t, amount * mult)
		showHit(root, t, kind, 1, itemId)
		playAt(t.model:FindFirstChild("Head") or t.root, sound or SFX.heavy[math.random(#SFX.heavy)], 0.95)
		meleeFeedback:FireClient(player, { kind = "heat", action = action, hits = 1 })
	end
	if action == "CURB_STOMP" then
		task.delay(0.55, function() hit(90, "stomp", SFX.slam) end)
	elseif action == "EXECUTION" then
		showWeapon(char, itemId, a.duration)
		task.delay(0.6, function()
			hit(120, "execution", SFX.blunt[1])
			playAt(t.model:FindFirstChild("Head") or t.root, SFX.crack, 0.7)
			wearDown(player, itemId)
			if t.hum.Health > 0 and not tank then pcall(function() b:knockDown(player, 0, 14) end) end
		end)
	elseif action == "FISTICUFFS" then
		if not tank then stagger(t) end
		task.delay(0.12, function() hit(14, "jab", SFX.punch[math.random(#SFX.punch)]) end)
		task.delay(0.55, function() hit(18, "cross") end)
		task.delay(1.10, function()
			hit(30, "uppercut")
			if t.hum.Health > 0 and not tank then pcall(function() b:knockDown(player, 0, 14) end) end
		end)
	elseif action == "WALL_SLAM" then
		task.delay(0.22, function()
			local hb = holding(player)
			if not hb then return end
			held[player] = nil
			hb.model:SetAttribute("LastHitBy", player.UserId)
			if hitEffect then hitEffect:FireAllClients({ position = hb.root.Position, normal = Vector3.yAxis, isHumanoid = true, hitPart = hb.root }) end
			hb.humanoid:TakeDamage(55)
			if not hb.isDead then hb:throwFrom(player, 0, 4) end
			meleeFeedback:FireClient(player, { kind = "heat", action = action, hits = 1 })
		end)
	elseif action == "HEAT_THROW" then
		task.delay(0.32, function() doThrow(player, 2, 20, 20) end)
	end
end

---------------------------------------------------------------------------
-- FLASH DRAW (the katana's ability, WeaponAbilityServer): the owner's client drives the body forward; everything along
-- that line is cut on the way past, and all the cuts open together when the blade goes home.
---------------------------------------------------------------------------
_G.TLN_FlashDraw = function(player, itemId, dir, ab)
	if not canAct(player) or holding(player) then return false end
	local now = os.clock()
	if now < (busyUntil[player] or 0) then return false end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return false end
	dir = typeof(dir) == "Vector3" and Vector3.new(dir.X, 0, dir.Z) or Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	if dir.Magnitude < 0.05 then return false end
	dir = dir.Unit
	local from = root.Position
	local dist = ab.reach or 24
	local wall = solidAhead(from, dir, dist + 2)
	if wall then dist = math.max(2, (wall.Position - from).Magnitude - 2) end
	busyUntil[player] = now + 1.25
	showWeapon(char, itemId, (drawn[player] == itemId) and HELD or (1.4 + WEAPON_LINGER))
	char:SetAttribute("HeatInvuln", true)
	task.delay(1.4, function() if char.Parent then char:SetAttribute("HeatInvuln", nil) end end)
	local cut = {}
	for _, m in ipairs(victims(player)) do
		local t = asTarget(m, player)
		if t and #cut < 12 then
			local off = t.root.Position - from
			local along = Vector3.new(off.X, 0, off.Z):Dot(dir)
			local side = (Vector3.new(off.X, 0, off.Z) - dir * along).Magnitude
			if along > -1 and along < dist + 4 and side < 4.5 and math.abs(off.Y) < 6 then
				t.along = along
				table.insert(cut, t)
			end
		end
	end
	for _, t in ipairs(cut) do -- the blade passes: it stops where it stands
		task.delay(0.16 + 0.2 * math.clamp(t.along / math.max(dist, 1), 0, 1), function()
			if t.hum.Health <= 0 or not t.model.Parent then return end
			if not t.player then stagger(t) end
			playAt(t.model:FindFirstChild("Torso") or t.root, SFX.slice[math.random(#SFX.slice)], 0.5, 1.25)
		end)
	end
	task.delay(1.0, function()
		if player.Character ~= char then return end
		for i, t in ipairs(cut) do
			if t.hum.Health > 0 and t.model.Parent then
				local tank = enemyType(t.model) == "Tank"
				local amount = (ab.damage or 80) * (tank and 0.6 or 1)
				local brain = not t.player and EnemyBrain.getByModel(t.model)
				local sturdy = t.player ~= nil or tank or not brain or brain.config.CanBeKicked == false
				t.model:SetAttribute("LastHitBy", player.UserId)
				showHit(root, t, "heavy", i % 2 == 0 and -1 or 1, itemId, 2.1)
				impactSound(t, "heavy", itemId, true)
				confirm(player, t, amount, true, "heavy")
				if sturdy then
					damage(player, t, amount)
				elseif not pcall(function() brain:knockDown(player, amount, 12) end) then
					damage(player, t, amount)
				end
			end
		end
		meleeFeedback:FireClient(player, { kind = "flash", hits = #cut })
	end)
	return true
end

meleeRequest.OnServerEvent:Connect(function(player, kind, hint, action)
	if type(kind) ~= "string" then return end
	if typeof(hint) ~= "Instance" then hint = nil end
	if kind == "sheathe" then
		-- a gun came out (or a sprint started): put the melee weapon away
		local w = player.Character and player.Character:FindFirstChild("MeleeWeapon")
		if w and w:GetAttribute("ItemId") then w:Destroy() end
		setDrawn(player, nil)
		return
	end
	if kind == "draw" then
		-- the weapon wheel: hold this melee weapon like a gun (action = its item id), or bare fists
		local char = player.Character
		if not char or not canAct(player) then return end
		if action == "Fists" then
			choice[player] = "Fists"
			local w = char:FindFirstChild("MeleeWeapon")
			if w then w:Destroy() end
			setDrawn(player, "Fists")
		elseif type(action) == "string" and ServerInventory.GetTotalQuantity(player, action) > 0
			and (ItemRegistry.get(action) or {}).isMelee then
			choice[player] = action
			setDrawn(player, action)
			showWeapon(char, action, HELD)
			publishDurability(player, action)
		else
			return
		end
		local best = bestMelee(player)
		if player:GetAttribute("MeleeWeapon") ~= best then player:SetAttribute("MeleeWeapon", best) end
		return
	end
	if kind == "grab" or kind == "throw" or kind == "heat" then
		if not canAct(player) then return end
		local now = os.clock()
		if now < (busyUntil[player] or 0) then return end
		local char = player.Character
		if kind == "grab" then
			busyUntil[player] = now + 0.35
			doGrab(player, char, hint)
		elseif kind == "throw" then
			busyUntil[player] = now + 0.6
			task.delay(KINDS.throw.hitAt, function()
				if player.Character == char then doThrow(player, 1, 8, 13) end
			end)
		elseif type(action) == "string" then
			doHeat(player, char, action, hint)
		end
		return
	end
	if holding(player) then return end -- carrying someone: only throw / heat
	local spec = KINDS[kind]
	if not spec or not spec.cooldown or not canAct(player) then return end
	local now = os.clock()
	if now < (busyUntil[player] or 0) then return end
	if spec.needsParry then
		-- the counter only exists straight after a successful parry (ParryServer)
		local at = player:GetAttribute("ParriedAt")
		if type(at) ~= "number" or workspace:GetServerTimeNow() - at > spec.needsParry then return end
		player:SetAttribute("ParriedAt", nil)
	end

	local itemId = nil
	if spec.weapon then
		itemId = bestMelee(player)
		if not itemId then return end
	end
	busyUntil[player] = now + spec.cooldown * COOLDOWN_SLACK
	if typeof(hint) ~= "Instance" then hint = nil end

	-- combo string (server-side, so the bonus can't be faked)
	local step = 1
	if kind ~= "push" and kind ~= "charge" and kind ~= "stomp" then
		step = (now - (comboAt[player] or 0) < COMBO_RESET) and math.min((comboStep[player] or 0) + 1, 4) or 1
		comboStep[player], comboAt[player] = step, now
	end
	local finisher = spec.finisher == true or (kind == "heavy" and step >= 4)
	if finisher then comboStep[player] = 0 end

	local char = player.Character
	if itemId then showWeapon(char, itemId, (drawn[player] == itemId) and HELD or (spec.duration + WEAPON_LINGER)) end

	task.delay(spec.hitAt, function()
		if not canAct(player) or player.Character ~= char then return end
		if kind == "charge" then
			chargeRun(player, char, spec, hint)
			return
		end
		local targets = strike(player, char, kind, spec, itemId, hint, step, finisher)
		local fb = { kind = kind, hits = #targets, finisher = finisher, step = step }
		if itemId and #targets > 0 then
			local data = ItemRegistry.get(itemId)
			local left, max, broke = wearDown(player, itemId)
			fb.item, fb.left, fb.max, fb.broke = itemId, left, max, broke
			fb.name = data and data.name or itemId
			if drawn[player] == itemId then
				if broke then
					setDrawn(player, nil)
					local w = char:FindFirstChild("MeleeWeapon")
					if w then w:Destroy() end
				else
					publishDurability(player, itemId)
				end
			end
		end
		meleeFeedback:FireClient(player, fb)
	end)
end)

Players.PlayerRemoving:Connect(function(p)
	busyUntil[p] = nil
	comboStep[p], comboAt[p] = nil, nil
	choice[p], drawn[p] = nil, nil
	durability[p] = nil
	held[p] = nil
	heat[p] = nil
	heatAt[p] = nil
end)

-- Heat drains after HEAT_IDLE seconds without a hit, and resets on death or
-- leaving the match
local function watchCharacter(p)
	p.CharacterAdded:Connect(function()
		heat[p] = 0
		p:SetAttribute("Heat", 0)
		setDrawn(p, nil) -- a new body starts with empty hands
	end)
	-- QA (Studio only): setting the player attribute _SetHeat fills the meter
	if game:GetService("RunService"):IsStudio() then
		p:GetAttributeChangedSignal("_SetHeat"):Connect(function()
			local v = tonumber(p:GetAttribute("_SetHeat"))
			if v then addHeat(p, v - (heat[p] or 0)) end
		end)
		-- QA (Studio only): the player attribute _GiveMelee = "FireAxe" / "Crowbar" /
		-- "CombatKnife" puts that melee weapon in the inventory ("" takes them all)
		p:GetAttributeChangedSignal("_GiveMelee"):Connect(function()
			local id = p:GetAttribute("_GiveMelee")
			if id == "" then
				for _, m in ipairs({ "FireAxe", "Crowbar", "CombatKnife" }) do
					for _ = 1, 6 do
						if ServerInventory.GetTotalQuantity(p, m) <= 0 then break end
						ServerInventory.RemoveById(p, m, 1)
					end
				end
			elseif type(id) == "string" and ItemRegistry.get(id) and ItemRegistry.get(id).isMelee then
				ServerInventory.AddItem(p, id, 1)
			end
			hooks.InventoryChanged:Fire(p)
		end)
	end
end
for _, p in ipairs(Players:GetPlayers()) do watchCharacter(p) end
Players.PlayerAdded:Connect(watchCharacter)
task.spawn(function()
	while true do
		local now = os.clock()
		for p, v in pairs(heat) do
			if not p.Parent then
				heat[p] = nil
			elseif v > 0 then
				local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
				if (p:GetAttribute("InGame") ~= true and p:GetAttribute("InRing") ~= true) or not hum or hum.Health <= 0 then
					addHeat(p, -HEAT_MAX)
				elseif now - (heatAt[p] or 0) > HEAT_IDLE then
					addHeat(p, -HEAT_DRAIN * 0.25)
				end
			end
		end
		task.wait(0.25)
	end
end)

-- MeleeController reads the player attribute MeleeWeapon (best melee weapon id,
-- nil = fists) so the client swings the same thing the server will accept
local function publishWeapon(p)
	local id = bestMelee(p)
	if p:GetAttribute("MeleeWeapon") ~= id then p:SetAttribute("MeleeWeapon", id) end
	-- a drawn weapon that left the inventory (dropped, stashed, broken) leaves the hand too
	local d = drawn[p]
	if d and d ~= "Fists" and ServerInventory.GetTotalQuantity(p, d) <= 0 then
		setDrawn(p, nil)
		local w = p.Character and p.Character:FindFirstChild("MeleeWeapon")
		if w then w:Destroy() end
	end
end
if hooks:FindFirstChild("InventoryChanged") then
	hooks.InventoryChanged.Event:Connect(function(p)
		if typeof(p) == "Instance" and p:IsA("Player") then task.defer(publishWeapon, p) end
	end)
end
task.spawn(function()
	while true do
		for _, p in ipairs(Players:GetPlayers()) do pcall(publishWeapon, p) end
		task.wait(1)
	end
end)

print("[MeleeServer] Active.")

-- (real weapons 5) Dec 24 2026

-- (real weapons 8) Dec 24 2026
