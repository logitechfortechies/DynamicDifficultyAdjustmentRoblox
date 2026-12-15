-- BoxingService (the Sanctuary only): the sparring ring, workspace.Lobby.Ring
-- (ServerStorage.RingBuilder). Practise melee on real anomalies:
--   * Standing in Ring.RingZone sets the player attribute InRing: MeleeServer /
--     MeleeController let you fight there and EnemyBrain hunts you there.
--   * Console buttons: SHAMBLER, TWO AT ONCE, RUNNER, BRUTE, CLEAR RING.
--     Single-partner modes rematch automatically after a K.O.
--   * Partners are EnemyBrain anomalies (sparring variants: no grabs, slow
--     telegraphed swings you can parry with [F]) in workspace.Enemies, kept in
--     by the ring's walls (collision group SparPartner vs RingWall).
--   * Nobody gets hurt: under a quarter health you're refilled ("breather")
--     and your partners stagger; leaving the ring refills you too.
--   * No yen, no Kegare: the reward / harvest services only act on deployed
--     (InGame) players or in match places.
-- RingEvent (to clients): { kind = "ko" | "breather" | "spawn" | "stats", ... }

local RS = game:GetService("ReplicatedStorage")
local PlaceConfig = require(RS:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("PlaceConfig"))
if not PlaceConfig.isLobby() then return end

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")

local ring = workspace:WaitForChild("Lobby"):WaitForChild("Ring", 30)
if not ring then warn("[BoxingService] no Lobby.Ring - run ServerStorage.RingBuilder") return end
local zone = ring:WaitForChild("RingZone")
local spawnPart = ring:WaitForChild("Spawn")
local buttons = ring:WaitForChild("Console"):WaitForChild("Buttons")

local modules = RS.HorrorGame.Modules
local EnemyBrain = require(modules:WaitForChild("EnemyBrain"))
local EnemyConfig = require(modules:WaitForChild("EnemyConfig"))
local okIds, AnimIds = pcall(require, modules:WaitForChild("AnimIds", 5))
if not okIds or type(AnimIds) ~= "table" then AnimIds = {} end

local remotes = RS.HorrorGame:WaitForChild("Remotes")
local ringEvent = remotes:FindFirstChild("RingEvent") or Instance.new("RemoteEvent")
ringEvent.Name = "RingEvent"
ringEvent.Parent = remotes
local enemies = workspace:FindFirstChild("Enemies")
if not enemies then
	enemies = Instance.new("Folder")
	enemies.Name = "Enemies"
	enemies.Parent = workspace
end

local MAX_PARTNERS = 3
local BREATHER = 0.25
local IDLE_CLEAR = 25 -- seconds with nobody in the ring before partners are cleared

---------------------------------------------------------------------------
-- Sparring variants of the ward's anomaly types (+ the ward's clips)
---------------------------------------------------------------------------
local animSaves = RS:FindFirstChild("ZombieWaveSystemV1") and RS.ZombieWaveSystemV1:FindFirstChild("AnimSaves")
local clipCache = {}
local function clip(name)
	if clipCache[name] ~= nil then return clipCache[name] end
	local e = AnimIds["Zombie/" .. name]
	if type(e) == "table" then e = e.id end
	if type(e) == "string" and e:match("%d+") then clipCache[name] = e return e end
	local kfs = animSaves and animSaves:FindFirstChild(name)
	local id
	if kfs and kfs:IsA("KeyframeSequence") then
		local ok, r = pcall(function() return game:GetService("AnimationClipProvider"):RegisterAnimationClip(kfs) end)
		if ok then id = r end
	end
	clipCache[name] = id or false
	return id
end

local COMBAT_CLIPS = { attack = "Zombie Attack", hit1 = "Zombie Hit 1", hit2 = "Zombie Hit 2", hit3 = "Zombie Hit 3",
	stagger = "Zombie Stagger", getUp = "Zombie Get Up", grabStart = "Zombie Grab Start", grabLoop = "Zombie Grab Loop" }
local function makeType(name, base, over, moves)
	local src = EnemyConfig.Types[base]
	if not src then return end
	local cfg = table.clone(src)
	cfg.Animations = table.clone(src.Animations or {})
	for k, v in pairs(over) do cfg[k] = v end
	for slot, c in pairs(moves) do local id = clip(c); if id then cfg.Animations[slot] = id end end
	for slot, c in pairs(COMBAT_CLIPS) do local id = clip(c); if id then cfg.Animations[slot] = id end end
	EnemyConfig.Types[name] = cfg
end
-- slow, readable swings (parry them with [F]), never a grab, always aware of you
local SPAR = { GrabChance = 0, PatrolEnabled = false, SightRange = 90, SightFovDegrees = 360, HearingRange = 90, LoseSightTime = 999 }
local function with(extra) local o = table.clone(SPAR) for k, v in pairs(extra) do o[k] = v end return o end
makeType("SparShambler", "Ganado", with({ MaxHealth = 150, WalkSpeed = 7, RunSpeed = 9, CanRun = true, AttackDamage = 7, AttackCooldown = 1.9, AttackWindup = 0.55, AttackRange = 4.8 }),
	{ idle = "Zombie Idle 1", walkFwd = "Zombie Walk 1", walkBack = "Zombie Walk 2", strafeL = "Zombie Walk 3", strafeR = "Zombie Walk 4", run = "Zombie Walk 1" })
makeType("SparRunner", "GanadoSprint", with({ MaxHealth = 110, WalkSpeed = 9, RunSpeed = 15, CanRun = true, AttackDamage = 6, AttackCooldown = 1.4, AttackWindup = 0.45, AttackRange = 4.6 }),
	{ idle = "Runner Idle", run = "Runner Run", walkFwd = "Zombie Walk 1", walkBack = "Zombie Walk 2", strafeL = "Zombie Walk 3", strafeR = "Zombie Walk 4" })
makeType("SparBrute", "Tank", with({ MaxHealth = 600, WalkSpeed = 5, RunSpeed = 7, AttackDamage = 14, AttackCooldown = 2.6, AttackWindup = 0.7, AttackRange = 6 }),
	{ idle = "Shambler Idle", walkFwd = "Zombie Walk 2", walkBack = "Zombie Walk 1", strafeL = "Zombie Walk 3", strafeR = "Zombie Walk 4", run = "Zombie Walk 2" })

---------------------------------------------------------------------------
-- Who's in the ring
---------------------------------------------------------------------------
local function inZone(pos)
	local rel = zone.CFrame:PointToObjectSpace(pos)
	local h = zone.Size / 2
	return math.abs(rel.X) <= h.X and math.abs(rel.Y) <= h.Y and math.abs(rel.Z) <= h.Z
end

local stats = {}    -- player -> { kos = n }
local hookedHum = {} -- humanoid -> true
local function refill(p)
	local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then hum.Health = hum.MaxHealth end
end

local partners = {}  -- model -> { brain, kind }
local lastOccupied = os.clock()

local function protect(p, hum)
	if hookedHum[hum] then return end
	hookedHum[hum] = true
	hum.HealthChanged:Connect(function(h)
		if p:GetAttribute("InRing") ~= true or h <= 0 then return end
		if h < hum.MaxHealth * BREATHER then
			hum.Health = hum.MaxHealth
			ringEvent:FireClient(p, { kind = "breather" })
			for _, rec in pairs(partners) do
				if rec.brain and not rec.brain.isDead then pcall(function() rec.brain:enterStagger() end) end
			end
		end
	end)
	hum.Destroying:Connect(function() hookedHum[hum] = nil end)
end

task.spawn(function()
	while true do
		local anyone = false
		for _, p in ipairs(Players:GetPlayers()) do
			local char = p.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local inside = root ~= nil and hum ~= nil and hum.Health > 0 and p:GetAttribute("InGame") ~= true and inZone(root.Position)
			if inside then anyone = true; protect(p, hum) end
			if (p:GetAttribute("InRing") == true) ~= inside then
				p:SetAttribute("InRing", inside or nil)
				if not inside then refill(p) end
				ringEvent:FireClient(p, { kind = "stats", inRing = inside, kos = (stats[p] and stats[p].kos) or 0 })
			end
		end
		if anyone then lastOccupied = os.clock() end
		task.wait(0.2)
	end
end)

---------------------------------------------------------------------------
-- Partners
---------------------------------------------------------------------------
local zombies = RS:FindFirstChild("ZombieWaveSystemV1") and RS.ZombieWaveSystemV1:FindFirstChild("Zombies")
local uniques = ServerStorage:FindFirstChild("RangeAnomalies")
local LOOKS = {
	-- Dec 14 2026: Neon's UGC catalog anomalies only (the old generic Anom_* were removed from the lobby)
	SparShambler = { "Anom_Worker", "Anom_Doctor", "Anom_Maid", "Anom_Elder", "Anom_Soldier" },
	SparRunner = { "Anom_Runner" },
	SparBrute = { "Anom_Brute" },
}
local function template(kind)
	local list = LOOKS[kind]
	for _ = 1, 6 do
		local n = list[math.random(#list)]
		local t = (uniques and uniques:FindFirstChild(n)) or (zombies and zombies:FindFirstChild(n))
		if t then return t end
	end
	return uniques and uniques:FindFirstChild("Anom_Worker")
end

local mode = nil -- the last console choice (for the automatic rematch)
local gauntletRound = 0
local gauntletCd = {}
local gameHint = remotes:FindFirstChild("GameHint")
local function count() local n = 0 for _ in pairs(partners) do n += 1 end return n end

local spawnPartner -- forward
local function onKO(model, rec)
	partners[model] = nil
	local uid = model:GetAttribute("LastHitBy")
	local p = type(uid) == "number" and Players:GetPlayerByUserId(uid)
	if p then
		stats[p] = stats[p] or { kos = 0 }
		stats[p].kos += 1
		ringEvent:FireClient(p, { kind = "ko", kos = stats[p].kos, partner = rec.kind })
	end
	task.delay(3, function() if model.Parent then model:Destroy() end end)
	if mode == "Gauntlet" and count() == 0 then
		gauntletRound += 1
		if gauntletRound == 2 then
			for _, pl in ipairs(Players:GetPlayers()) do if pl:GetAttribute("InRing") and gameHint then gameHint:FireClient(pl, "GAUNTLET ROUND 2 / 3 — Runner & Shambler!", "info") end end
			task.delay(2.0, function()
				if mode ~= "Gauntlet" then return end
				spawnPartner("SparRunner", Vector3.new(-3, 0, 0))
				spawnPartner("SparShambler", Vector3.new(3, 0, 0))
			end)
		elseif gauntletRound == 3 then
			for _, pl in ipairs(Players:GetPlayers()) do if pl:GetAttribute("InRing") and gameHint then gameHint:FireClient(pl, "GAUNTLET FINAL ROUND (3 / 3) — Kegare-oni Brute!", "locked") end end
			task.delay(2.2, function()
				if mode ~= "Gauntlet" then return end
				spawnPartner("SparBrute")
			end)
		elseif gauntletRound >= 4 then
			mode = nil; gauntletRound = 0
			local hooks = ServerStorage:FindFirstChild("GameHooks")
			for _, pl in ipairs(Players:GetPlayers()) do
				if pl:GetAttribute("InRing") or pl == p then
					local bonus = ""
					if os.clock() - (gauntletCd[pl] or 0) >= 180 then
						gauntletCd[pl] = os.clock()
						if hooks then
							local ay = hooks:FindFirstChild("AddYen"); if ay then ay:Fire(pl, 250) end
							local ax = hooks:FindFirstChild("AddXP"); if ax then ax:Fire(pl, 75, "SPARRING GAUNTLET") end
						end
						bonus = " (+250 ¥, +75 XP)"
					end
					if gameHint then gameHint:FireClient(pl, "GAUNTLET CLEARED! All 3 rounds defeated." .. bonus, "info") end
				end
			end
		end
		return
	end
	-- single-partner modes rematch
	if (mode == "Shambler" or mode == "Runner" or mode == "Brute") then
		task.delay(2.5, function()
			if mode and count() == 0 and os.clock() - lastOccupied < 3 then
				spawnPartner(rec.kind)
			end
		end)
	end
end

function spawnPartner(kind, offset)
	if count() >= MAX_PARTNERS then return end
	local t = template(kind)
	if not t then warn("[BoxingService] no template for " .. kind) return end
	local m = t:Clone()
	local typeVal = m:FindFirstChild("Type")
	if not typeVal then typeVal = Instance.new("StringValue"); typeVal.Name = "Type"; typeVal.Parent = m end
	typeVal.Value = kind
	m:SetAttribute("MaxHealth", EnemyConfig.Types[kind].MaxHealth)
	m:SetAttribute("Sparring", true)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then d.CollisionGroup = "SparPartner" end
		if d:IsA("Script") and d.Name == "ZombieAI" then d:Destroy() end
	end
	local pos = spawnPart.Position + (offset or Vector3.zero) + Vector3.new(0, 3, 0)
	m:PivotTo(CFrame.lookAt(pos, Vector3.new(zone.Position.X, pos.Y, zone.Position.Z - 30)))
	m.Parent = enemies
	local root = m:FindFirstChild("HumanoidRootPart")
	if root then pcall(function() root:SetNetworkOwner(nil) end) end
	local brain = EnemyBrain.new(m)
	if not brain then m:Destroy() return end
	local rec = { brain = brain, kind = kind }
	partners[m] = rec
	local hum = m:FindFirstChildOfClass("Humanoid")
	hum.Died:Once(function() onKO(m, rec) end)
	for _, p in ipairs(Players:GetPlayers()) do
		if p:GetAttribute("InRing") then ringEvent:FireClient(p, { kind = "spawn", partner = kind }) end
	end
end

local function clearRing()
	mode = nil
	for m in pairs(partners) do if m.Parent then m:Destroy() end end
	partners = {}
end

local pressed = {}
for _, b in ipairs(buttons:GetChildren()) do
	local pr = b:FindFirstChild("Prompt")
	local choice = b:GetAttribute("Choice")
	if pr and choice then
		pr.Triggered:Connect(function(p)
			if os.clock() - (pressed[p] or 0) < 0.8 then return end
			pressed[p] = os.clock()
			lastOccupied = os.clock() -- the console is outside the ring: give them time to step in
			if choice == "Clear" then clearRing() return end
			clearRing()
			mode = choice
			if choice == "Pair" then
				spawnPartner("SparShambler", Vector3.new(-4, 0, 0))
				spawnPartner("SparShambler", Vector3.new(4, 0, 0))
			elseif choice == "Gauntlet" then
				gauntletRound = 1
				if gameHint then gameHint:FireClient(p, "3-ROUND GAUNTLET — Round 1: Shambler! Step into the ring.", "info") end
				spawnPartner("SparShambler")
			else
				spawnPartner("Spar" .. choice)
			end
		end)
	end
end

-- brains think every 3rd frame (like the ward's director); partners that get
-- out of the ring are put back, an empty ring is cleared
local frame = 0
RunService.Heartbeat:Connect(function(dt)
	frame += 1
	if frame % 3 ~= 0 then return end
	for m, rec in pairs(partners) do
		if not m.Parent then
			partners[m] = nil
		elseif rec.brain and not rec.brain.isDead then
			local ok, err = pcall(function() rec.brain:update(dt * 3) end)
			if not ok and not rec.warned then rec.warned = true; warn("[BoxingService] brain: " .. tostring(err)) end
			local r = rec.brain.root
			if r and r.Parent and not inZone(r.Position) and rec.brain.state ~= "Held" then
				m:PivotTo(CFrame.new(spawnPart.Position + Vector3.new(0, 3, 0)))
			end
		end
	end
	if count() > 0 and os.clock() - lastOccupied > IDLE_CLEAR then clearRing() end
end)

Players.PlayerRemoving:Connect(function(p) stats[p] = nil; pressed[p] = nil end)
print("[BoxingService] Active - sparring ring ready")
