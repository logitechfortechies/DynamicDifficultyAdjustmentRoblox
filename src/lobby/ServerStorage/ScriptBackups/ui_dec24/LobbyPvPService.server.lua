-- LobbyPvPService (Sanctuary / Lobby only): 007-Style COMBAT SIMULATION Engine
-- Features:
--   * 280x280 multi-terrain Combat Simulation Complex (5 live-swappable terrains via CombatSimTerrains)
--   * Hostile Zombie / Anomaly Spawner (real EnemyBrain AI + RangeAnomalies templates)
--   * Hostile Human Squad Spawner (exact AllyService templates from ServerStorage.AllyTemplates +
--     real WeaponModel guns, LocalAnimations R6 clips, and AllyShot tracers/SFX!)
--   * Driveable SDF Humvees (cloned from ServerStorage.MapKit.Military.Humvee with smooth physics,
--     anti-flip stabilization, 4 seats, headlights, and tactical ramming against Simulation hostiles!)
--   * Free-For-All PvP, Co-op vs Hostiles toggle, 1v1 First-to-3 Honor Duels, and 4 Weapon Rule Presets
--   * Zero ammo loss, zero Kegare loss, zero inventory drop, non-lethal Simulation K.O.s

local RS            = game:GetService("ReplicatedStorage")
local Players       = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local Debris        = game:GetService("Debris")
local RunService    = game:GetService("RunService")

local HG          = RS:WaitForChild("HorrorGame")
local Modules     = HG:WaitForChild("Modules")
local Remotes     = HG:WaitForChild("Remotes")
local PlaceConfig = require(Modules:WaitForChild("PlaceConfig"))
if not PlaceConfig.isLobby() then return end

local Terrains        = require(Modules:WaitForChild("CombatSimTerrains"))
local EnemyBrain      = require(Modules:WaitForChild("EnemyBrain"))
local EnemyConfig     = require(Modules:WaitForChild("EnemyConfig"))
local Registry        = require(Modules:WaitForChild("ItemRegistryData"))
local LocalAnimations = require(Modules:WaitForChild("LocalAnimations"))
local LocoBlend       = require(Modules:WaitForChild("LocoBlend"))
local okIds, AnimIds  = pcall(require, Modules:WaitForChild("AnimIds", 5))
if not okIds or type(AnimIds) ~= "table" then AnimIds = {} end

local WeaponModels = HG:WaitForChild("WeaponModel")

local lobby = workspace:WaitForChild("Lobby", 30)
local arena = lobby and lobby:WaitForChild("PvPArena", 30)
if not arena then
	warn("[CombatSim] Workspace.Lobby.PvPArena not found — disabled")
	return
end

local zone            = arena:WaitForChild("ArenaZone")
local spawnsFolder    = arena:WaitForChild("Spawns")
local gongInteract    = arena:FindFirstChild("WarGongInteract")
local gongPrompt      = gongInteract and gongInteract:FindFirstChildOfClass("ProximityPrompt")
local gongSound       = gongInteract and gongInteract:FindFirstChildOfClass("Sound")
local fieldInteract   = arena:FindFirstChild("FieldGongInteract")
local fieldPrompt     = fieldInteract and fieldInteract:FindFirstChildOfClass("ProximityPrompt")
local entryPortal     = arena:FindFirstChild("EntryPortal")
local entryPrompt     = entryPortal and entryPortal:FindFirstChildOfClass("ProximityPrompt")
local exitPortal      = arena:FindFirstChild("SimExitPortal")
local exitPrompt      = exitPortal and exitPortal:FindFirstChildOfClass("ProximityPrompt")
local braziers        = arena:FindFirstChild("Braziers")
local glowStrips      = arena:FindFirstChild("BoundaryGlow")
local champBoard      = arena:FindFirstChild("ChampionBoard")
local ftSign          = lobby:FindFirstChild("PvPFastTravelSign")

local pvpRemote = Remotes:FindFirstChild("LobbyPvPEvent") or Instance.new("RemoteEvent")
pvpRemote.Name = "LobbyPvPEvent"
pvpRemote.Parent = Remotes

local shotRemote = Remotes:FindFirstChild("AllyShot") or Instance.new("RemoteEvent")
shotRemote.Name = "AllyShot"
shotRemote.Parent = Remotes

local gameHint = Remotes:FindFirstChild("GameHint")

local enemiesFolder = workspace:FindFirstChild("Enemies")
if not enemiesFolder then
	enemiesFolder = Instance.new("Folder")
	enemiesFolder.Name = "Enemies"
	enemiesFolder.Parent = workspace
end

local vehiclesFolder = arena:FindFirstChild("SimVehicles") or Instance.new("Folder")
vehiclesFolder.Name = "SimVehicles"
vehiclesFolder.Parent = arena

---------------------------------------------------------------------------
-- Constants & Simulation Config
---------------------------------------------------------------------------
local RULES = {
	ALL    = { label = "ALL OUT",        guns = true,  melee = true,  spells = true  },
	GUNS   = { label = "GUNSLINGER",     guns = true,  melee = false, spells = false },
	SPELLS = { label = "ONMYO SPELLS",   guns = false, melee = false, spells = true  },
	MELEE  = { label = "BLADES & FISTS", guns = false, melee = true,  spells = false },
}

local ZOMBIE_MODES = {
	MIXED    = { label = "MIXED HORDE",  types = { "SimShambler", "SimRunner", "SimShambler", "SimBrute" } },
	SHAMBLER = { label = "SHAMBLERS",    types = { "SimShambler" } },
	RUNNER   = { label = "RUNNERS",      types = { "SimRunner" } },
	BRUTE    = { label = "BRUTES",       types = { "SimBrute" } },
}

local HUMAN_MODES = {
	SDF  = { label = "SDF SQUAD",   kits = { "Soldier", "Soldier", "Officer", "Medic", "Marksman" } },
	KOBAN  = { label = "POLICE & FIRE", kits = { "Police", "Riot", "Officer", "Firefighter", "Police", "Paramedic" } },
	SHRINE = { label = "SANCTUARY CAST",kits = { "Keeper", "Doctor", "Worker", "Medic", "Cook", "Mechanic", "Hunter" } },
	ALL    = { label = "ALL ALLY CAST", kits = { "Soldier", "Officer", "Police", "Medic", "Firefighter", "Worker", "Doctor", "Keeper", "Riot", "Marksman", "Hunter", "Paramedic", "Cook", "Mechanic" } },
}

-- Fair, fun tactical balance (85-110 HP, 4-7 dmg/hit, exact player & AllyService weapons!)
local HUMAN_KIT_GEAR = {
	Soldier     = { weapon = "M4",       unit = "SIM HOSTILE · SDF",       hp = 95,  speed = 11.5, dmg = 4, mag = 10, burst = 2 },
	Officer     = { weapon = "USP",      unit = "SIM HOSTILE · CAPTAIN",     hp = 100, speed = 11.2, dmg = 5, mag = 7,  burst = 2 },
	Medic       = { weapon = "SMG",      unit = "SIM HOSTILE · MEDIC",       hp = 85,  speed = 11.8, dmg = 4, mag = 12, burst = 3 },
	Police      = { weapon = "Shotgun",  unit = "SIM HOSTILE · KOBAN",       hp = 95,  speed = 11.2, dmg = 7, mag = 5,  burst = 1 },
	Firefighter = { melee  = "FireAxe",  unit = "SIM HOSTILE · FIRE BRIGADE",hp = 110, speed = 12.0, dmg = 11 },
	Worker      = { weapon = "Handgun",  unit = "SIM HOSTILE · TUNNEL WORKS",hp = 85,  speed = 11.0, dmg = 5, mag = 7,  burst = 2 },
	Doctor      = { weapon = "Judge",    unit = "SIM HOSTILE · CLINIC",      hp = 85,  speed = 11.0, dmg = 6, mag = 5,  burst = 1 },
	Keeper      = { weapon = "Magnum44", unit = "SIM HOSTILE · SHRINE",      hp = 100, speed = 11.5, dmg = 7, mag = 6,  burst = 1, preferR15 = true },
	-- Dec 22 2026: the rest of the R15 cast (ServerStorage.AllyR15Kits)
	Riot        = { weapon = "Handgun",  unit = "SIM HOSTILE · RIOT SQUAD",  hp = 130, speed = 9.6,  dmg = 5, mag = 7,  burst = 2 },
	Marksman    = { weapon = "M4",       unit = "SIM HOSTILE · 3RD PLATOON", hp = 85,  speed = 10.8, dmg = 6, mag = 8,  burst = 1 },
	Hunter      = { weapon = "Shotgun",  unit = "SIM HOSTILE · KAMIYAMA",    hp = 100, speed = 11.0, dmg = 7, mag = 4,  burst = 1 },
	Paramedic   = { weapon = "SMG",      unit = "SIM HOSTILE · AMBULANCE 1", hp = 85,  speed = 12.0, dmg = 4, mag = 12, burst = 2 },
	Cook        = { melee  = "FireAxe",  unit = "SIM HOSTILE · FIELD KITCHEN", hp = 105, speed = 11.6, dmg = 10 },
	Mechanic    = { weapon = "Handgun",  unit = "SIM HOSTILE · MOTOR POOL",  hp = 95,  speed = 11.0, dmg = 5, mag = 7,  burst = 2 },
}

local DUEL_WIN_SCORE   = 3
local INVULN_SECONDS   = 2.2
local INVITE_LIFETIME  = 20
local SIM_KO_THRESHOLD = 22 -- strictly above max zombie hit (18) so zombies never cause lethal 0 HP!
local IDLE_CLEAR_TIME  = 75

local simCfg = {
	terrain     = arena:GetAttribute("ActiveTerrain") or "SHRINE",
	zombieCount = 0,
	zombieMode  = "MIXED",
	humanCount  = 0,
	humanMode   = "SDF",
	vehicleCount = 2,
	autoRespawn = true,
	pvpPlayers  = true, -- true = PvP FFA, false = Co-op vs Hostiles!
}

local stats          = {} -- [player] = { kos=0, deaths=0, streak=0, bestStreak=0, duelWins=0 }
local pendingInvites = {} -- [target] = { from, rule, expiresAt }
local activeDuels    = {} -- [duelId] = { id, a, b, scoreA, scoreB, rule, busy }
local playerDuel     = {} -- [player] = duelId
local duelCounter    = 0
local hookedHum      = {}
local lastActiveClock = os.clock()
local arenaLitCombat = false
local portalDebounce = {}

local simZombies = {} -- [model] = { brain, kind }
local simHumans  = {} -- [model] = { kit, hum, root, alive }
local simVehicles = {} -- array of vehicle records

---------------------------------------------------------------------------
-- Register Simulation EnemyBrain Zombie Types (safe damage <= 18, no grabs)
---------------------------------------------------------------------------
local clipCache = {}
local function zombieClip(name)
	if clipCache[name] ~= nil then return clipCache[name] end
	local e = AnimIds["Zombie/" .. name]
	if type(e) == "table" then e = e.id end
	clipCache[name] = (type(e) == "string" and e:match("%d+")) and e or false
	return clipCache[name] or nil
end

local Z_COMBAT_CLIPS = {
	attack = "Zombie Attack", hit1 = "Zombie Hit 1", hit2 = "Zombie Hit 2", hit3 = "Zombie Hit 3",
	stagger = "Zombie Stagger", getUp = "Zombie Get Up", grabStart = "Zombie Grab Start", grabLoop = "Zombie Grab Loop",
}
local function registerSimZombie(name, base, over, moves)
	local src = EnemyConfig.Types[base]
	if not src then return end
	local cfg = table.clone(src)
	cfg.Animations = table.clone(src.Animations or {})
	for k, v in pairs(over) do cfg[k] = v end
	for slot, c in pairs(moves) do local id = zombieClip(c); if id then cfg.Animations[slot] = id end end
	for slot, c in pairs(Z_COMBAT_CLIPS) do local id = zombieClip(c); if id then cfg.Animations[slot] = id end end
	EnemyConfig.Types[name] = cfg
end

local SIM_Z_BASE = { LootTable = false, --[[ (Dec 22) no free ammo out of the simulation ]] GrabChance = 0, PatrolEnabled = false, SightRange = 240, SightFovDegrees = 360, HearingRange = 260, LoseSightTime = 999 }
local function withBase(extra)
	local o = table.clone(SIM_Z_BASE)
	for k, v in pairs(extra) do o[k] = v end
	return o
end
registerSimZombie("SimShambler", "Ganado", withBase({ MaxHealth = 140, WalkSpeed = 8, RunSpeed = 12, CanRun = true, AttackDamage = 10, AttackCooldown = 1.6, AttackWindup = 0.50, AttackRange = 5.0 }),
	{ idle = "Zombie Idle 1", walkFwd = "Zombie Walk 1", walkBack = "Zombie Walk 2", strafeL = "Zombie Walk 3", strafeR = "Zombie Walk 4", run = "Zombie Walk 1" })
registerSimZombie("SimRunner", "GanadoSprint", withBase({ MaxHealth = 105, WalkSpeed = 10, RunSpeed = 17, CanRun = true, AttackDamage = 9, AttackCooldown = 1.25, AttackWindup = 0.40, AttackRange = 4.8 }),
	{ idle = "Runner Idle", run = "Runner Run", walkFwd = "Zombie Walk 1", walkBack = "Zombie Walk 2", strafeL = "Zombie Walk 3", strafeR = "Zombie Walk 4" })
registerSimZombie("SimBrute", "Tank", withBase({ MaxHealth = 420, WalkSpeed = 6, RunSpeed = 9.5, CanRun = true, AttackDamage = 16, AttackCooldown = 2.2, AttackWindup = 0.65, AttackRange = 6.2 }),
	{ idle = "Shambler Idle", walkFwd = "Zombie Walk 2", walkBack = "Zombie Walk 1", strafeL = "Zombie Walk 3", strafeR = "Zombie Walk 4", run = "Zombie Walk 2" })

local ZOMBIE_LOOKS = {
	SimShambler = { "Anom_Worker", "Anom_Doctor", "Anom_Maid", "Anom_Elder", "Anom_Soldier", "Anom_Gaki" },
	SimRunner   = { "Anom_Runner", "Anom_Screamer", "Anom_Crawler" },
	SimBrute    = { "Anom_Brute" },
}

---------------------------------------------------------------------------
-- Core Utility Helpers
---------------------------------------------------------------------------
local function getStats(p)
	local s = stats[p]
	if not s then
		s = { kos = 0, deaths = 0, streak = 0, bestStreak = 0, duelWins = 0 }
		stats[p] = s
	end
	return s
end

local function inZone(pos)
	local rel = zone.CFrame:PointToObjectSpace(pos)
	local h = zone.Size * 0.5
	return math.abs(rel.X) <= h.X and math.abs(rel.Y) <= h.Y and math.abs(rel.Z) <= h.Z
end

local function countMap(tbl)
	local n = 0
	for k in pairs(tbl) do if typeof(k) ~= "Instance" or k.Parent then n += 1 end end
	return n
end

local function playGong(pitch)
	if gongSound then
		gongSound.PlaybackSpeed = pitch or 0.62
		gongSound:Play()
	end
end

local function randomSimSpawnCF()
	local pads = {}
	for _, c in ipairs(spawnsFolder:GetChildren()) do
		if c.Name:match("^Pad_%d+$") then table.insert(pads, c) end
	end
	local pick = (#pads > 0) and pads[math.random(1, #pads)] or spawnsFolder:FindFirstChild("Pad_1")
	if pick then
		return pick.CFrame + Vector3.new(math.random(-6, 6), 3.4, math.random(-6, 6))
	end
	return CFrame.new(zone.Position.X, 14, zone.Position.Z - 110)
end

local function farthestArenaPad(avoidPos)
	local best, bestD = nil, -1
	for _, c in ipairs(spawnsFolder:GetChildren()) do
		if c.Name:match("^Pad_%d+$") then
			local d = avoidPos and (c.Position - avoidPos).Magnitude or math.random()
			if d > bestD then bestD = d; best = c end
		end
	end
	return best
end

local function teleportPlayerToCF(p, cf)
	local char = p.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum  = char and char:FindFirstChildOfClass("Humanoid")
	if not root then return end
	if hum and hum.SeatPart then
		hum.Sit = false
		task.wait(0.05)
	end
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	char:PivotTo(cf)
end

local function teleportPlayerToPad(p, padName)
	local pad = spawnsFolder:FindFirstChild(padName)
	if pad then teleportPlayerToCF(p, pad.CFrame + Vector3.new(0, 3.4, 0)) end
end

local function refillHealth(p)
	local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then hum.Health = hum.MaxHealth end
end

local function grantSpawnShield(p, duration)
	local char = p.Character
	if not char then return end
	local untilT = os.clock() + (duration or INVULN_SECONDS)
	p:SetAttribute("PvPInvuln", true)
	p:SetAttribute("_PvPInvulnUntil", untilT)
	local oldFF = char:FindFirstChild("PvPShield")
	if oldFF then oldFF:Destroy() end
	local ff = Instance.new("ForceField")
	ff.Name = "PvPShield"
	ff.Visible = true
	ff.Parent = char
	task.delay(duration or INVULN_SECONDS, function()
		if p.Parent and (p:GetAttribute("_PvPInvulnUntil") or 0) <= os.clock() + 0.05 then
			p:SetAttribute("PvPInvuln", nil)
			if p.Character then
				local cur = p.Character:FindFirstChild("PvPShield")
				if cur then cur:Destroy() end
			end
		end
	end)
end

local function spawnKOBurst(pos)
	if not pos then return end
	local p = Instance.new("Part")
	p.Name = "SimKOBurst"
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Transparency = 1
	p.Size = Vector3.new(1, 1, 1); p.CFrame = CFrame.new(pos); p.Parent = workspace
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pe.Color = ColorSequence.new(Color3.fromRGB(255, 224, 130), Color3.fromRGB(224, 58, 42))
	pe.LightEmission = 1
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 0) })
	pe.Lifetime = NumberRange.new(0.4, 0.85)
	pe.Speed = NumberRange.new(8, 22)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Drag = 3; pe.Rate = 0; pe.Parent = p
	pe:Emit(30)
	Debris:AddItem(p, 1.3)
end

local function setArenaAtmosphere(combatLive)
	if arenaLitCombat == combatLive then return end
	arenaLitCombat = combatLive
	local lightCol = combatLive and Color3.fromRGB(255, 62, 42) or Color3.fromRGB(255, 164, 72)
	local emberCol = combatLive and Color3.fromRGB(255, 48, 36) or Color3.fromRGB(255, 136, 42)
	local stripCol = combatLive and Color3.fromRGB(224, 56, 44) or Color3.fromRGB(224, 156, 62)
	if braziers then
		for _, d in ipairs(braziers:GetDescendants()) do
			if d:IsA("PointLight") then d.Color = lightCol; d.Brightness = combatLive and 3.0 or 2.2
			elseif d:IsA("BasePart") and d.Name == "Brazier_EmberCore" then d.Color = emberCol end
		end
	end
	if glowStrips then
		for _, p in ipairs(glowStrips:GetChildren()) do
			if p:IsA("BasePart") then p.Color = stripCol end
		end
	end
end

local function getLeaderboardRows()
	local rows = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local s = getStats(p)
		table.insert(rows, {
			userId = p.UserId,
			name = p.DisplayName ~= "" and p.DisplayName or p.Name,
			kos = s.kos, deaths = s.deaths, streak = s.streak,
			bestStreak = s.bestStreak, duelWins = s.duelWins,
			inPvP = p:GetAttribute("InPvP") == true,
		})
	end
	table.sort(rows, function(a, b)
		if a.duelWins ~= b.duelWins then return a.duelWins > b.duelWins end
		if a.kos ~= b.kos then return a.kos > b.kos end
		if a.bestStreak ~= b.bestStreak then return a.bestStreak > b.bestStreak end
		return a.name < b.name
	end)
	return rows
end

local function refreshChampionBoard()
	local livePlayers = 0
	for _, p in ipairs(Players:GetPlayers()) do
		if p:GetAttribute("InPvP") == true then livePlayers += 1 end
	end
	local zCount = countMap(simZombies)
	local hCount = countMap(simHumans)
	setArenaAtmosphere(livePlayers > 0)

	if not champBoard then return end
	local screen = champBoard:FindFirstChild("BoardScreen")
	local gui = screen and screen:FindFirstChild("LeaderboardGui")
	local root = gui and gui:FindFirstChild("Root")
	if not root then return end

	local statusLbl = root:FindFirstChild("Status")
	local rowsLbl   = root:FindFirstChild("Rows")
	local tMeta = Terrains.META[simCfg.terrain] or Terrains.META.SHRINE
	if statusLbl then
		statusLbl.Text = string.format("%s  •  %d PLR | %d ZOM | %d SQD", tMeta.name, livePlayers, zCount, hCount)
	end
	if rowsLbl then
		local rows = getLeaderboardRows()
		local anyScore = false
		for _, r in ipairs(rows) do if r.kos > 0 or r.duelWins > 0 then anyScore = true break end end
		if not anyScore then
			rowsLbl.Text = string.format("TERRAIN: %s\nHUMVEES: %d  •  MODE: %s\n\nWalk through the Torii Gate or use [E]\non the War Gong to configure Terrains,\nZombies, Hostile Squads & Humvees!",
				tMeta.name, #simVehicles, simCfg.pvpPlayers and "FFA PVP" or "CO-OP VS BOTS")
		else
			local lines = {
				string.format("%-13s %3s %4s %4s", "OPERATOR", "KO", "WIN", "STRK"),
				"-----------------------------",
			}
			for i = 1, math.min(6, #rows) do
				local r = rows[i]
				table.insert(lines, string.format("#%d %-11s %3d %4d %4d", i, string.sub(r.name, 1, 11), r.kos, r.duelWins, r.bestStreak))
			end
			rowsLbl.Text = table.concat(lines, "\n")
		end
	end
end

local function buildStatePayload(p)
	local s = getStats(p)
	local dId = playerDuel[p]
	local duel = dId and activeDuels[dId]
	local oppData = nil
	if duel then
		local opp = (duel.a == p) and duel.b or duel.a
		local oh = opp and opp.Character and opp.Character:FindFirstChildOfClass("Humanoid")
		oppData = {
			name = opp and (opp.DisplayName ~= "" and opp.DisplayName or opp.Name) or "Opponent",
			hp = oh and math.floor(oh.Health) or 0,
			maxHp = oh and math.floor(oh.MaxHealth) or 100,
			myScore = (duel.a == p) and duel.scoreA or duel.scoreB,
			oppScore = (duel.a == p) and duel.scoreB or duel.scoreA,
			targetScore = DUEL_WIN_SCORE,
			rule = duel.rule,
		}
	end
	return {
		kind = "state",
		inPvP = p:GetAttribute("InPvP") == true,
		rule = p:GetAttribute("PvPRule") or "ALL",
		stats = s,
		duel = oppData,
		cfg = simCfg,
		liveZombies = countMap(simZombies),
		liveHumans = countMap(simHumans),
		liveVehicles = #simVehicles,
		leaderboard = getLeaderboardRows(),
	}
end

local function pushStateTo(p)
	if p and p.Parent then pvpRemote:FireClient(p, buildStatePayload(p)) end
end

local function broadcastArenaState()
	refreshChampionBoard()
	for _, p in ipairs(Players:GetPlayers()) do pushStateTo(p) end
end

---------------------------------------------------------------------------
-- DRIVEABLE SDF HUMVEES (ServerStorage.MapKit.Military.Humvee)
---------------------------------------------------------------------------
local function clearVehicles()
	for _, v in ipairs(simVehicles) do
		if v.model and v.model.Parent then v.model:Destroy() end
	end
	table.clear(simVehicles)
	vehiclesFolder:ClearAllChildren()
end

local function spawnHumveeAt(cf, index)
	local mapKit = ServerStorage:FindFirstChild("MapKit")
	local mil = mapKit and mapKit:FindFirstChild("Military")
	local own = HG:FindFirstChild("Vehicles") and HG.Vehicles:FindFirstChild("TLN_HMV") -- (Dec 24 2026) the same truck as everywhere else
	local tpl = own or (mil and mil:FindFirstChild("Humvee"))
	if not tpl then return nil end

	local m = tpl:Clone()
	m.Name = "SimHumvee_" .. index
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BaseScript") or (own and (d:IsA("Constraint") or d:IsA("ProximityPrompt") or d:IsA("JointInstance") or d:IsA("WeldConstraint"))) then d:Destroy() end
	end

	-- Position model upright cleanly on the Arena floor first
	m:PivotTo(cf)
	local bCF, bSz = m:GetBoundingBox()
	local floorY = cf.Position.Y
	m:PivotTo(m:GetPivot() + Vector3.new(0, floorY - (bCF.Position.Y - bSz.Y * 0.5) + 0.15, 0))
	bCF, bSz = m:GetBoundingBox()

	local driveSeat = m:FindFirstChild("DriveSeat", true)
	if own and not driveSeat then -- the template has no seats of its own (VehicleKit builds them elsewhere)
		driveSeat = Instance.new("VehicleSeat")
		driveSeat.Name, driveSeat.Size, driveSeat.Transparency = "DriveSeat", Vector3.new(2, 0.4, 2), 1
		driveSeat.CFrame = m:GetPivot() * CFrame.new(1.92, 3.72, -0.40)
		driveSeat.Parent = m
	end
	if not driveSeat or not driveSeat:IsA("VehicleSeat") then m:Destroy() return nil end

	-- Invisible smooth physics chassis base aligned with forward (-Z) of the Humvee!
	local fwdFlat = Vector3.new(driveSeat.CFrame.LookVector.X, 0, driveSeat.CFrame.LookVector.Z)
	if fwdFlat.Magnitude < 0.05 then fwdFlat = Vector3.new(0, 0, -1) else fwdFlat = fwdFlat.Unit end
	local chassisCF = CFrame.lookAt(Vector3.new(bCF.Position.X, floorY + 1.35, bCF.Position.Z), Vector3.new(bCF.Position.X, floorY + 1.35, bCF.Position.Z) + fwdFlat)

	local chassis = Instance.new("Part")
	chassis.Name = "SimChassis"
	chassis.Size = own and Vector3.new(8.6, 2.8, 18.6) or Vector3.new(6.4, 2.4, 14.4)
	chassis.CFrame = chassisCF
	chassis.Transparency = 1
	chassis.Anchored = false
	chassis.CanCollide = true
	chassis.CustomPhysicalProperties = PhysicalProperties.new(3.5, 0.05, 0.0, 1.0, 0.0)
	chassis.Parent = m
	m.PrimaryPart = chassis

	-- Weld all visual parts & seats cleanly to SimChassis (Massless so handling is crisp!)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and d ~= chassis then
			d.Anchored = false
			d.Massless = true
			d.CanCollide = false
			local wc = Instance.new("WeldConstraint")
			wc.Part0 = chassis
			wc.Part1 = d
			wc.Parent = d
		end
	end
	driveSeat.HeadsUpDisplay = false
	driveSeat.MaxSpeed = 62
	driveSeat.Torque = 0
	driveSeat.TurnSpeed = 0

	-- ProximityPrompt so players can hop in immediately with [E]
	local enterPr = Instance.new("ProximityPrompt")
	enterPr.Name = "DrivePrompt"
	enterPr.ActionText = "Drive Humvee"
	enterPr.ObjectText = "SDF HUMVEE #" .. index
	enterPr.HoldDuration = 0
	enterPr.MaxActivationDistance = 12
	enterPr.RequiresLineOfSight = false
	enterPr.Parent = driveSeat
	driveSeat:GetPropertyChangedSignal("Occupant"):Connect(function() enterPr.Enabled = driveSeat.Occupant == nil end)
	enterPr.Triggered:Connect(function(p)
		if p:GetAttribute("InPvP") ~= true then return end
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 and not driveSeat.Occupant then
			driveSeat:Sit(hum)
		end
	end)

	-- Twin Warm Tactical Headlights on front bumper!
	for _, sx in ipairs({ -2.2, 2.2 }) do
		local hl = Instance.new("Part")
		hl.Name = "Headlight"
		hl.Size = Vector3.new(0.7, 0.5, 0.2)
		hl.CFrame = chassisCF * CFrame.new(own and sx * 1.45 or sx, own and 2.6 or 1.3, own and -10.4 or -7.25)
		hl.Transparency = own and 1 or 0
		hl.Material = Enum.Material.Glass
		hl.Color = Color3.fromRGB(255, 236, 188)
		hl.CanCollide = false; hl.Massless = true
		hl.Parent = m
		local wc = Instance.new("WeldConstraint"); wc.Part0 = chassis; wc.Part1 = hl; wc.Parent = hl
		local sl = Instance.new("SpotLight")
		sl.Face = Enum.NormalId.Front
		sl.Color = Color3.fromRGB(255, 234, 182)
		sl.Brightness = 3.2; sl.Range = 60; sl.Angle = 55
		sl.Parent = hl
	end

	-- Physics Movers (LinearVelocity in XZ plane + AngularVelocity yaw + upright AlignOrientation)
	local att = Instance.new("Attachment"); att.Name = "DriveAtt"; att.Parent = chassis

	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	lv.PrimaryTangentAxis = Vector3.new(1, 0, 0)
	lv.SecondaryTangentAxis = Vector3.new(0, 0, 1)
	lv.MaxForce = 160000
	lv.PlaneVelocity = Vector2.zero
	lv.Parent = chassis

	local av = Instance.new("AngularVelocity")
	av.Attachment0 = att
	av.MaxTorque = 140000
	av.AngularVelocity = Vector3.zero
	av.Parent = chassis

	-- Anti-flip stabilization (keeps pitch/roll level while letting yaw rotate freely via AngularVelocity)
	local upright = Instance.new("AlignOrientation")
	upright.Mode = Enum.OrientationAlignmentMode.OneAttachment
	upright.Attachment0 = att
	upright.AlignType = Enum.AlignType.PrimaryAxisParallel
	upright.PrimaryAxis = Vector3.new(0, 1, 0) -- aligns local +Y with world +Y!
	upright.MaxTorque = 180000
	upright.Responsiveness = 18
	upright.CFrame = CFrame.new()
	upright.Parent = chassis

	m.Parent = vehiclesFolder
	pcall(function() chassis:SetNetworkOwner(nil) end)

	local rec = {
		model = m, chassis = chassis, seat = driveSeat, lv = lv, av = av,
		speed = 0, ramCd = {},
	}
	table.insert(simVehicles, rec)
	return rec
end

local function spawnVehiclesForConfig()
	clearVehicles()
	local n = math.clamp(tonumber(simCfg.vehicleCount) or 0, 0, 4)
	if n <= 0 then return end
	local sx, sy, sz = zone.Position.X, 10.0, zone.Position.Z
	local spots = {
		CFrame.lookAt(Vector3.new(sx - 110, sy, sz - 72), Vector3.new(sx, sy, sz)),
		CFrame.lookAt(Vector3.new(sx + 110, sy, sz + 72), Vector3.new(sx, sy, sz)),
		CFrame.lookAt(Vector3.new(sx + 110, sy, sz - 72), Vector3.new(sx, sy, sz)),
		CFrame.lookAt(Vector3.new(sx - 110, sy, sz + 72), Vector3.new(sx, sy, sz)),
	}
	for i = 1, n do
		spawnHumveeAt(spots[i], i)
	end
end

-- Smooth Heartbeat Vehicle Drive & Tactical Ramming Loop
RunService.Heartbeat:Connect(function(dt)
	for i = #simVehicles, 1, -1 do
		local v = simVehicles[i]
		if not v.model or not v.model.Parent or not v.chassis or not v.chassis.Parent then
			table.remove(simVehicles, i)
			continue
		end
		local occ = v.seat.Occupant
		local driver = occ and Players:GetPlayerFromCharacter(occ.Parent)
		local throttle = driver and v.seat.ThrottleFloat or 0
		local steer    = driver and v.seat.SteerFloat or 0

		local maxFwd, maxRev = 58, 24
		local targetSpd = throttle >= 0 and (throttle * maxFwd) or (throttle * maxRev)
		local accel = (math.abs(targetSpd) > math.abs(v.speed)) and 38 or 48
		v.speed = v.speed + math.clamp(targetSpd - v.speed, -accel * dt, accel * dt)
		if math.abs(throttle) < 0.05 and math.abs(v.speed) < 0.8 then v.speed = 0 end

		local fwd = Vector3.new(v.chassis.CFrame.LookVector.X, 0, v.chassis.CFrame.LookVector.Z)
		fwd = fwd.Magnitude > 0.01 and fwd.Unit or Vector3.new(0, 0, -1)
		local velXZ = fwd * v.speed
		v.lv.PlaneVelocity = Vector2.new(velXZ.X, velXZ.Z)

		-- Steering proportional to movement speed (reverses naturally when backing up!)
		local steerScale = math.clamp(math.abs(v.speed) / 14, 0, 1) * (v.speed >= -0.1 and 1 or -1)
		v.av.AngularVelocity = Vector3.new(0, -steer * 2.15 * steerScale, 0)

		-- Keep Humvee strictly inside 280x280 Simulation bounds
		local rel = zone.CFrame:PointToObjectSpace(v.chassis.Position)
		local hz = zone.Size * 0.5
		if math.abs(rel.X) > hz.X - 6 or math.abs(rel.Z) > hz.Z - 6 or v.chassis.Position.Y < 4 then
			local clamped = zone.CFrame:PointToWorldSpace(Vector3.new(
				math.clamp(rel.X, -hz.X + 8, hz.X - 8),
				0,
				math.clamp(rel.Z, -hz.Z + 8, hz.Z - 8)
			))
			v.model:PivotTo(CFrame.new(clamped.X, 12.2, clamped.Z) * v.chassis.CFrame.Rotation)
			v.speed = 0
		end

		-- Tactical Humvee Ramming against Simulation Zombies, Hostile Squads & Rival Players!
		if driver and math.abs(v.speed) >= 20 then
			local now = os.clock()
			local bumperPos = v.chassis.Position + fwd * (v.speed >= 0 and 7.2 or -7.2)
			for _, enemy in ipairs(enemiesFolder:GetChildren()) do
				if enemy:GetAttribute("PvPBot") == true then
					local er = enemy:FindFirstChild("HumanoidRootPart")
					local eh = enemy:FindFirstChildOfClass("Humanoid")
					if er and eh and eh.Health > 0 and (er.Position - bumperPos).Magnitude < 6.4 then
						if (v.ramCd[enemy] or 0) < now then
							v.ramCd[enemy] = now + 0.65
							if _G.TLN_PvPDamage then
								_G.TLN_PvPDamage(driver, enemy, 85, "SDF Humvee", er.Position, true, "melee")
							end
						end
					end
				end
			end
			if simCfg.pvpPlayers then
				for _, pl in ipairs(Players:GetPlayers()) do
					if pl ~= driver and pl:GetAttribute("InPvP") == true and pl.Character then
						local ph = pl.Character:FindFirstChildOfClass("Humanoid")
						local pr = pl.Character:FindFirstChild("HumanoidRootPart")
						if pr and ph and ph.Health > 0 and not ph.SeatPart and (pr.Position - bumperPos).Magnitude < 5.6 then
							if (v.ramCd[pl] or 0) < now then
								v.ramCd[pl] = now + 0.9
								if _G.TLN_PvPDamage then
									_G.TLN_PvPDamage(driver, pl.Character, 62, "SDF Humvee", pr.Position, true, "melee")
								end
							end
						end
					end
				end
			end
		end
	end
end)

---------------------------------------------------------------------------
-- HOSTILE ZOMBIE SPAWNER (Real EnemyBrain AI + RangeAnomalies templates)
---------------------------------------------------------------------------
local function clearZombies()
	for m, rec in pairs(simZombies) do
		if rec.brain and rec.brain.destroy then pcall(rec.brain.destroy, rec.brain) end
		if m and m.Parent then m:Destroy() end
	end
	table.clear(simZombies)
end

local function spawnOneZombie()
	local modeDef = ZOMBIE_MODES[simCfg.zombieMode] or ZOMBIE_MODES.MIXED
	local kind = modeDef.types[math.random(1, #modeDef.types)]
	local looks = ZOMBIE_LOOKS[kind] or ZOMBIE_LOOKS.SimShambler
	local ra = ServerStorage:FindFirstChild("RangeAnomalies")
	if not ra then return nil end

	local tpl = nil
	for _ = 1, 6 do
		local c = ra:FindFirstChild(looks[math.random(1, #looks)])
		if c then tpl = c break end
	end
	if not tpl then tpl = ra:FindFirstChildWhichIsA("Model") end
	if not tpl then return nil end

	local m = tpl:Clone()
	m.Name = kind:gsub("^Sim", "Sim ") .. "_" .. math.random(10, 99)
	m:SetAttribute("PvPBot", true)
	m:SetAttribute("SimHostile", true)
	m:SetAttribute("SimFaction", "Zombie")

	local typeVal = m:FindFirstChild("Type") or Instance.new("StringValue")
	typeVal.Name = "Type"
	typeVal.Value = kind
	typeVal.Parent = m

	local cfg = EnemyConfig.Types[kind]
	m:SetAttribute("MaxHealth", cfg and cfg.MaxHealth or 140)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("Script") and d.Name == "ZombieAI" then d:Destroy() end
	end

	m:PivotTo(randomSimSpawnCF())
	m.Parent = enemiesFolder
	local root = m:FindFirstChild("HumanoidRootPart")
	if root then pcall(function() root:SetNetworkOwner(nil) end) end

	local ok, brain = pcall(EnemyBrain.new, m)
	if not ok or not brain then
		m:Destroy()
		return nil
	end

	local rec = { brain = brain, kind = kind }
	simZombies[m] = rec

	local hum = m:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Died:Once(function()
			simZombies[m] = nil
			task.delay(2.5, function()
				if m.Parent then m:Destroy() end
			end)
			broadcastArenaState()
		end)
	end
	return m
end

-- Update loop for EnemyBrain simulation zombies
task.spawn(function()
	while true do
		local dt = task.wait(0.08)
		for m, rec in pairs(simZombies) do
			if not m or not m.Parent or (rec.brain and rec.brain.isDead) then
				simZombies[m] = nil
			elseif rec.brain and rec.brain.update then
				pcall(rec.brain.update, rec.brain, dt)
				-- Clamp wandering zombies cleanly inside 280x280 Simulation bounds
				local r = m:FindFirstChild("HumanoidRootPart")
				if r and not inZone(r.Position) then
					m:PivotTo(randomSimSpawnCF())
				end
			end
		end
	end
end)

---------------------------------------------------------------------------
-- HOSTILE HUMAN SQUAD SPAWNER (EXACT AllyService Templates + WeaponModel + AllyShot!)
---------------------------------------------------------------------------
local function stripPart(p)
	p.Anchored = false; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true
end

local function clearHumans()
	for m in pairs(simHumans) do
		if m and m.Parent then m:Destroy() end
	end
	table.clear(simHumans)
end

local R6_GRIP = CFrame.new(0, -1, 0) * CFrame.Angles(math.rad(-90), 0, 0)
local function exactGripC0(spec, hand)
	local c0 = CFrame.new(tonumber(spec.gripPosX) or 0, tonumber(spec.gripPosY) or -1, tonumber(spec.gripPosZ) or 0.1)
		* CFrame.Angles(math.rad(tonumber(spec.gripRotX) or -81), math.rad(tonumber(spec.gripRotY) or -4), math.rad(tonumber(spec.gripRotZ) or 0))
	if hand and hand.Name == "RightHand" then
		local att = hand:FindFirstChild("RightGripAttachment")
		local base = att and att.CFrame or (CFrame.new(0, -0.15, 0) * CFrame.Angles(math.rad(-90), 0, 0))
		c0 = base * R6_GRIP:Inverse() * c0
	end
	return c0
end

local function loadAnimTrack(animator, hum, key, looped, prio)
	if not animator then return nil end
	local id = LocalAnimations.get(key, hum)
	if not id then return nil end
	local a = Instance.new("Animation")
	a.AnimationId = id
	local ok, tr = pcall(function() return animator:LoadAnimation(a) end)
	if not ok or not tr then return nil end
	tr.Looped = looped == true
	if prio then tr.Priority = prio end
	return tr
end

local function spawnOneHostileHuman()
	local modeDef = HUMAN_MODES[simCfg.humanMode] or HUMAN_MODES.SDF
	local kit = modeDef.kits[math.random(1, #modeDef.kits)]
	local gear = HUMAN_KIT_GEAR[kit] or HUMAN_KIT_GEAR.Soldier
	local atFolder = ServerStorage:FindFirstChild("AllyTemplates")
	if not atFolder then return nil end

	-- Use exact AllyService templates (supports both R15 Keeper_R15 and R6 Catalog_* / AK_* kits!)
	local tpl = nil
	if gear.preferR15 then
		tpl = atFolder:FindFirstChild("Keeper_R15")
	end
	-- Dec 22 2026: every human in the sim is R15 (R15_<Kit> or a random R15_<Kit>_<n>), playing the players' clips
	if not tpl then
		local pool = {}
		for _, c in ipairs(atFolder:GetChildren()) do
			if c.Name == "R15_" .. kit or c.Name:match("^R15_" .. kit .. "_%d+$") then table.insert(pool, c) end
		end
		tpl = #pool > 0 and pool[math.random(1, #pool)] or nil
	end
	if not tpl then
		tpl = atFolder:FindFirstChild("R15_Soldier_1")
			or atFolder:FindFirstChild("Catalog_" .. kit)
			or atFolder:FindFirstChild("Catalog_Soldier")
			or atFolder:FindFirstChild("AK_" .. kit)
	end
	if not tpl then return nil end

	local m = tpl:Clone()
	m.Name = "Hostile " .. kit
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BaseScript") or d:IsA("ProximityPrompt") or d:IsA("BillboardGui") or d:IsA("ValueBase") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = false
			if d:FindFirstAncestorOfClass("Accessory") then stripPart(d) end
		end
	end
	m:SetAttribute("Ally", nil)
	m:SetAttribute("PvPBot", true)
	m:SetAttribute("SimHostile", true)
	m:SetAttribute("SimFaction", "Human")
	m:SetAttribute("Kit", kit)

	local hum = m:FindFirstChildOfClass("Humanoid")
	local root = m:FindFirstChild("HumanoidRootPart")
	local head = m:FindFirstChild("Head")
	if not hum or not root or not head then m:Destroy() return nil end

	local isR15 = (hum.RigType == Enum.HumanoidRigType.R15)
	local hand = isR15 and (m:FindFirstChild("RightHand") or m:FindFirstChild("RightLowerArm")) or m:FindFirstChild("Right Arm")

	hum.MaxHealth = gear.hp
	hum.Health = gear.hp
	hum.WalkSpeed = gear.speed
	hum.BreakJointsOnDeath = false
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None

	-- the riot officer carries the duralumin shield (Blender GR_RiotShield) on the left forearm
	if kit == "Riot" then
		local kf = ServerStorage:FindFirstChild("KegareCorruption")
		local sm = kf and kf:FindFirstChild("GR_RiotShield")
		local body = sm and sm:FindFirstChild("Shield_Body")
		local larm = m:FindFirstChild("LeftLowerArm")
		if body and larm then
			local p = body:Clone()
			p.Name = "RiotShield"
			stripPart(p)
			local rel = CFrame.new(0, 0.45, 0) * CFrame.new(body.Position) * body.CFrame.Rotation
			p.CFrame = larm.CFrame * rel
			local w = Instance.new("Weld")
			w.Part0, w.Part1, w.C0 = larm, p, rel
			w.Parent = p
			p.Parent = m
		end
	end

	-- Equip the EXACT SAME player / AllyService weapon models & grip C0s (gun OR FireAxe melee)!
	local weaponId = gear.weapon
	local meleeId = gear.melee
	local spec = weaponId and Registry[weaponId] or nil
	if spec and not spec.isWeapon then spec = nil end
	local muzzle = hand or root
	local meleeGrip = nil

	if spec and hand then
		local src = WeaponModels:FindFirstChild(spec.modelName or "TLN_M4")
		if src then
			local gun = src:Clone()
			gun.Name = spec.modelName or "Gun"
			local handle = gun:FindFirstChild("Handle", true) or gun:FindFirstChildWhichIsA("BasePart", true)
			for _, d in ipairs(gun:GetDescendants()) do if d:IsA("BasePart") then stripPart(d) end end
			local c0 = exactGripC0(spec, hand)
			gun:PivotTo(hand.CFrame * c0 * handle.CFrame:ToObjectSpace(gun:GetPivot()))
			gun:SetAttribute("_TLNWeaponModel", true)
			gun:SetAttribute("WeaponId", weaponId)
			gun.Parent = m
			local motor = Instance.new("Motor6D")
			motor.Name = "WeaponGrip"
			motor.Part0 = hand
			motor.Part1 = handle
			motor.C0 = c0
			motor.Parent = hand
			muzzle = gun:FindFirstChild("End", true) or handle
		else
			spec = nil
		end
	elseif meleeId and hand then
		local itemTemplates = ServerStorage:FindFirstChild("ItemTemplates")
		local src = itemTemplates and itemTemplates:FindFirstChild(meleeId)
		if src then
			local w = src:Clone()
			w.Name = "MeleeWeapon"
			w:SetAttribute("ItemId", meleeId)
			for _, d in ipairs(w:GetDescendants()) do
				if d:IsA("BasePart") then stripPart(d)
				elseif d:IsA("ProximityPrompt") or d:IsA("ValueBase") or d:IsA("BaseScript") then d:Destroy() end
			end
			local handle = w.PrimaryPart or w:FindFirstChildWhichIsA("BasePart")
			if handle then
				local pivot = w:GetPivot()
				for _, d in ipairs(w:GetDescendants()) do
					if d:IsA("BasePart") and d ~= handle then
						local wc = Instance.new("WeldConstraint"); wc.Part0 = handle; wc.Part1 = d; wc.Parent = d
					end
				end
				w.Parent = m
				meleeGrip = Instance.new("Motor6D")
				meleeGrip.Name = "MeleeGrip"
				meleeGrip.Part0 = hand
				meleeGrip.Part1 = handle
				local carry = CFrame.new(0, -1, -0.15) * CFrame.Angles(math.rad(-90), 0, 0) * pivot:ToObjectSpace(handle.CFrame)
				local swing = CFrame.new(0, -1, -0.15) * pivot:ToObjectSpace(handle.CFrame)
				if isR15 then
					local att = hand:FindFirstChild("RightGripAttachment")
					local base = att and att.CFrame or (CFrame.new(0, -0.15, 0) * CFrame.Angles(math.rad(-90), 0, 0))
					carry = base * R6_GRIP:Inverse() * carry
					swing = base * R6_GRIP:Inverse() * swing
				end
				meleeGrip.C0 = carry
				meleeGrip:SetAttribute("CarryC0", carry)
				meleeGrip:SetAttribute("SwingC0", swing)
				meleeGrip.Parent = hand
			else
				w:Destroy()
			end
		end
	end

	-- Crisp Hostile Red Tactical Overhead Tag + Mini HP Bar
	local bb = Instance.new("BillboardGui")
	bb.Name = "HostileTag"
	bb.Size = UDim2.fromOffset(170, 42)
	bb.StudsOffset = Vector3.new(0, 2.8, 0)
	bb.MaxDistance = 85
	bb.AlwaysOnTop = false
	bb.Adornee = head
	local t1 = Instance.new("TextLabel")
	t1.Size = UDim2.new(1, 0, 0, 16); t1.BackgroundTransparency = 1; t1.Font = Enum.Font.GothamBlack
	t1.TextScaled = true; t1.TextColor3 = Color3.fromRGB(246, 98, 86); t1.TextStrokeTransparency = 0.25
	t1.Text = ("HOSTILE " .. kit):upper(); t1.Parent = bb
	local t2 = Instance.new("TextLabel")
	t2.Size = UDim2.new(1, 0, 0, 12); t2.Position = UDim2.fromOffset(0, 15); t2.BackgroundTransparency = 1; t2.Font = Enum.Font.GothamBold
	t2.TextScaled = true; t2.TextColor3 = Color3.fromRGB(224, 186, 118); t2.TextStrokeTransparency = 0.4
	t2.Text = gear.unit .. " · " .. (weaponId or meleeId or "UNARMED"); t2.Parent = bb
	local hpBg = Instance.new("Frame")
	hpBg.Size = UDim2.new(0.75, 0, 0, 5); hpBg.Position = UDim2.new(0.125, 0, 0, 30)
	hpBg.BackgroundColor3 = Color3.fromRGB(22, 16, 16); hpBg.BorderSizePixel = 0; hpBg.Parent = bb
	local hpFill = Instance.new("Frame")
	hpFill.Size = UDim2.fromScale(1, 1); hpFill.BackgroundColor3 = Color3.fromRGB(224, 58, 46); hpFill.BorderSizePixel = 0; hpFill.Parent = hpBg
	bb.Parent = head

	hum.HealthChanged:Connect(function(h)
		if hpFill.Parent then
			hpFill.Size = UDim2.fromScale(math.clamp(h / math.max(1, hum.MaxHealth), 0, 1), 1)
		end
	end)

	m.PrimaryPart = root
	m:PivotTo(randomSimSpawnCF())
	m.Parent = enemiesFolder
	pcall(function() root:SetNetworkOwner(nil) end)

	local rec = { model = m, kit = kit, hum = hum, root = root, alive = true }
	simHumans[m] = rec

	-- Full NEW R6 / R15 Animation Suite via LocalAnimations (AnimIds & AnimIdsR15) + LocoBlend!
	local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)
	local fam = spec and (tostring(spec.idleAnimId or ""):find("Pistol") and "Weapon/Pistol" or "Weapon/Rifle") or nil

	local trIdle   = loadAnimTrack(animator, hum, fam and (fam .. " Idle") or (meleeId and "Player/Melee 2H Ready" or "Player/Idle"), true, Enum.AnimationPriority.Idle)
	local trWalkF  = loadAnimTrack(animator, hum, fam and (fam .. " Walk Forward") or "Player/Walk Forward", true, Enum.AnimationPriority.Movement)
	local trWalkB  = loadAnimTrack(animator, hum, fam and (fam .. " Walk Back") or "Player/Walk Back", true, Enum.AnimationPriority.Movement)
	local trWalkL  = loadAnimTrack(animator, hum, fam and (fam .. " Walk Left") or "Player/Walk Left", true, Enum.AnimationPriority.Movement)
	local trWalkR  = loadAnimTrack(animator, hum, fam and (fam .. " Walk Right") or "Player/Walk Right", true, Enum.AnimationPriority.Movement)
	local trSprint = loadAnimTrack(animator, hum, fam and (fam .. " Sprint") or "Player/Sprint", true, Enum.AnimationPriority.Movement)
	local trAim    = fam and loadAnimTrack(animator, hum, fam .. " Aim", true, Enum.AnimationPriority.Action) or nil
	local trShoot  = fam and loadAnimTrack(animator, hum, fam .. " Shoot", false, Enum.AnimationPriority.Action2) or nil
	local trReload = fam and loadAnimTrack(animator, hum, fam .. " Reload", false, Enum.AnimationPriority.Action2) or nil
	local trEquip  = fam and loadAnimTrack(animator, hum, fam .. " Equip", false, Enum.AnimationPriority.Action2) or nil
	local trSwingA = meleeId and loadAnimTrack(animator, hum, "Player/Melee 2H Light A", false, Enum.AnimationPriority.Action2) or nil
	local trSwingB = meleeId and loadAnimTrack(animator, hum, "Player/Melee 2H Light B", false, Enum.AnimationPriority.Action2) or nil

	if trIdle then trIdle:Play(0.2) end
	if trEquip then trEquip:Play(0.08) end

	local curLeg = nil
	local function setLegTrack(want)
		if want == curLeg then return end
		local ph = curLeg and LocoBlend.phase(curLeg) or nil
		if curLeg and curLeg.IsPlaying then curLeg:Stop(0.18) end
		curLeg = want
		if want then LocoBlend.start(want, ph, 0.18) end
	end

	local function updateLoco()
		local vel = root.AssemblyLinearVelocity
		local flatVel = Vector3.new(vel.X, 0, vel.Z)
		local spd = flatVel.Magnitude
		if spd < 1.2 then
			setLegTrack(nil)
			return
		end
		local dir = flatVel.Unit
		local fwdDot = dir:Dot(Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit)
		local rightDot = dir:Dot(Vector3.new(root.CFrame.RightVector.X, 0, root.CFrame.RightVector.Z).Unit)
		if spd > 13.5 and fwdDot > 0.5 and trSprint then
			setLegTrack(trSprint)
		elseif math.abs(fwdDot) >= math.abs(rightDot) then
			setLegTrack(fwdDot >= 0 and trWalkF or (trWalkB or trWalkF))
		else
			setLegTrack(rightDot >= 0 and (trWalkR or trWalkF) or (trWalkL or trWalkF))
		end
	end

	local losParams = RaycastParams.new()
	losParams.FilterType = Enum.RaycastFilterType.Exclude
	local fireSound = spec and spec.fireSoundId or "rbxassetid://132504023010884"
	local isAuto = (weaponId == "M4" or weaponId == "SMG")
	local fireInterval = isAuto and 0.52 or 1.15
	local shotDmg = gear.dmg or 5
	local magSize = gear.mag or 8
	local ammo = magSize
	local reloadingUntil = 0
	local aimReadyAt = 0

	-- Fair, readable tactical AI with directional LocoBlend animations, Aim telegraph & real Reloads!
	task.spawn(function()
		local strafeSign = (math.random() < 0.5) and 1 or -1
		local nextStrafe = os.clock() + 1.8
		local nextAction = os.clock() + 1.2 + math.random() * 0.8
		local burstLeft = gear.burst or 2
		local swingToggle = false

		while m.Parent and hum.Health > 0 and rec.alive do
			local now = os.clock()
			updateLoco()

			-- Sight range capped at fair 85 studs (matches AllyService!)
			local tgtModel, tgtRoot, tgtPlayer, bestD = nil, nil, nil, 90
			for _, pl in ipairs(Players:GetPlayers()) do
				if pl:GetAttribute("InPvP") == true and pl:GetAttribute("PvPInvuln") ~= true and not playerDuel[pl] and pl.Character then
					local pr = pl.Character:FindFirstChild("HumanoidRootPart")
					local ph = pl.Character:FindFirstChildOfClass("Humanoid")
					if pr and ph and ph.Health > 0 then
						local d = (pr.Position - root.Position).Magnitude
						if d < bestD then bestD = d; tgtModel = pl.Character; tgtRoot = pr; tgtPlayer = pl end
					end
				end
			end
			if not tgtRoot then
				for zm in pairs(simZombies) do
					if zm and zm.Parent then
						local zr = zm:FindFirstChild("HumanoidRootPart")
						local zh = zm:FindFirstChildOfClass("Humanoid")
						if zr and zh and zh.Health > 0 then
							local d = (zr.Position - root.Position).Magnitude
							if d < bestD then bestD = d; tgtModel = zm; tgtRoot = zr; tgtPlayer = nil end
						end
					end
				end
			end

			if tgtRoot then
				lastActiveClock = now
				local flatDelta = Vector3.new(tgtRoot.Position.X - root.Position.X, 0, tgtRoot.Position.Z - root.Position.Z)
				local flatDir = flatDelta.Magnitude > 0.1 and flatDelta.Unit or Vector3.new(0, 0, -1)
				local side = Vector3.new(-flatDir.Z, 0, flatDir.X) * strafeSign
				if now >= nextStrafe then
					strafeSign = -strafeSign
					nextStrafe = now + 1.6 + math.random() * 1.6
				end

				-- Movement spacing: melee rushes close, shotguns/pistols 18-34 studs, rifles 28-52 studs
				local moveVec
				if meleeId then
					moveVec = (bestD > 5.5) and (flatDir * 12) or (side * 5)
				else
					local prefMin = isAuto and 28 or 18
					local prefMax = isAuto and 54 or 36
					if bestD > prefMax then moveVec = (flatDir * 0.85 + side * 0.35).Unit * 14
					elseif bestD < prefMin then moveVec = (-flatDir * 0.55 + side * 0.85).Unit * 10
					else moveVec = side * 10 end
				end

				local dest = root.Position + moveVec
				local rel = zone.CFrame:PointToObjectSpace(dest)
				local hz = zone.Size * 0.5
				local clamped = zone.CFrame:PointToWorldSpace(Vector3.new(
					math.clamp(rel.X, -hz.X + 8, hz.X - 8),
					0,
					math.clamp(rel.Z, -hz.Z + 8, hz.Z - 8)
				))
				hum:MoveTo(Vector3.new(clamped.X, root.Position.Y, clamped.Z))

				if meleeId then
					-- FireAxe melee engagement (telegraphed swing!)
					if bestD <= 6.2 and now >= nextAction then
						nextAction = now + 1.65
						root.CFrame = CFrame.lookAt(root.Position, Vector3.new(tgtRoot.Position.X, root.Position.Y, tgtRoot.Position.Z))
						swingToggle = not swingToggle
						local sw = swingToggle and trSwingA or trSwingB
						if meleeGrip then meleeGrip.C0 = meleeGrip:GetAttribute("SwingC0") or meleeGrip.C0 end
						if sw then sw:Play(0.08) end
						task.delay(0.32, function()
							if not m.Parent or hum.Health <= 0 then return end
							if tgtRoot and tgtRoot.Parent and (tgtRoot.Position - root.Position).Magnitude <= 6.8 then
								if tgtPlayer then
									_G.TLN_PvPBotHit(m, tgtPlayer, shotDmg, meleeId, tgtRoot.Position)
								else
									local zh = tgtModel and tgtModel:FindFirstChildOfClass("Humanoid")
									if zh and zh.Health > 0 then zh:TakeDamage(shotDmg * 1.5) end
								end
							end
							task.delay(0.28, function()
								if meleeGrip and meleeGrip.Parent then meleeGrip.C0 = meleeGrip:GetAttribute("CarryC0") or meleeGrip.C0 end
							end)
						end)
					end
				elseif spec and now >= reloadingUntil then
					-- Gunfire engagement: LOS check + visible Aim telegraph + fair accuracy + real Reloads!
					losParams.FilterDescendantsInstances = { m }
					local aimFrom = head.Position
					local aimTo   = tgtRoot.Position + Vector3.new(0, 0.4, 0)
					local ray = workspace:Raycast(aimFrom, aimTo - aimFrom, losParams)
					local hasLOS = (bestD <= 82) and ((not ray) or ray.Instance:IsDescendantOf(tgtModel))

					if hasLOS then
						if trAim and not trAim.IsPlaying then
							trAim:Play(0.14)
							aimReadyAt = math.max(aimReadyAt, now + 0.40) -- visible 0.4s aim telegraph!
						end
						if now >= nextAction and now >= aimReadyAt then
							if ammo <= 0 then
								ammo = magSize
								reloadingUntil = now + 2.3
								if trAim and trAim.IsPlaying then trAim:Stop(0.15) end
								if trReload then trReload:Play(0.1) end
							else
								ammo -= 1
								root.CFrame = CFrame.lookAt(root.Position, Vector3.new(tgtRoot.Position.X, root.Position.Y, tgtRoot.Position.Z))
								if trShoot then trShoot:Play(0.04) end

								-- Fair accuracy: evadable by sprinting, strafing, or driving a Humvee!
								local tgtSpd = tgtRoot.AssemblyLinearVelocity.Magnitude
								local baseAcc = (bestD < 32) and 0.28 or 0.16
								if tgtSpd > 14 then baseAcc *= 0.55 end
								local hitRoll = math.random() < baseAcc
								local spread = Vector3.new((math.random() - 0.5) * 6.5, (math.random() - 0.5) * 3.2, (math.random() - 0.5) * 6.5)
								local mPos = (muzzle and muzzle.Parent) and muzzle.Position or (root.Position + Vector3.new(0, 1.2, 0))
								local endPos = hitRoll and aimTo or (aimTo + spread)
								shotRemote:FireAllClients(mPos, endPos, fireSound, hitRoll, m)

								if hitRoll then
									if tgtPlayer then
										_G.TLN_PvPBotHit(m, tgtPlayer, shotDmg, weaponId, endPos)
									else
										local zh = tgtModel:FindFirstChildOfClass("Humanoid")
										if zh and zh.Health > 0 then zh:TakeDamage(shotDmg * 1.8) end
									end
								end
								burstLeft -= 1
								if burstLeft <= 0 then
									burstLeft = gear.burst or 2
									nextAction = now + 2.0 + math.random() * 0.85
								else
									nextAction = now + fireInterval
								end
							end
						end
					else
						if trAim and trAim.IsPlaying then trAim:Stop(0.18) end
					end
				end
			else
				if trAim and trAim.IsPlaying then trAim:Stop(0.2) end
				if now >= nextStrafe then
					nextStrafe = now + 3.5
					local rp = randomSimSpawnCF().Position
					hum:MoveTo(Vector3.new(rp.X, root.Position.Y, rp.Z))
				end
			end
			task.wait(0.18)
		end
		simHumans[m] = nil
	end)

	return m
end

---------------------------------------------------------------------------
-- Hostile Population Maintainer (spawns / auto-respawns Zombies & Human Squads!)
---------------------------------------------------------------------------
local function syncHostilesNow()
	local livePlayers = 0
	for _, p in ipairs(Players:GetPlayers()) do
		if p:GetAttribute("InPvP") == true then livePlayers += 1 end
	end
	-- Trim excess zombies
	local zList = {}
	for m in pairs(simZombies) do if m and m.Parent then table.insert(zList, m) else simZombies[m] = nil end end
	while #zList > simCfg.zombieCount do
		local m = table.remove(zList)
		local rec = simZombies[m]
		if rec and rec.brain and rec.brain.destroy then pcall(rec.brain.destroy, rec.brain) end
		simZombies[m] = nil
		if m and m.Parent then m:Destroy() end
	end
	-- Trim excess humans
	local hList = {}
	for m in pairs(simHumans) do if m and m.Parent then table.insert(hList, m) else simHumans[m] = nil end end
	while #hList > simCfg.humanCount do
		local m = table.remove(hList)
		if simHumans[m] then simHumans[m].alive = false end
		simHumans[m] = nil
		if m and m.Parent then m:Destroy() end
	end

	-- Spawn missing hostiles (if anyone is in the Sim OR user just explicitly bumped count!)
	while countMap(simZombies) < simCfg.zombieCount do
		if not spawnOneZombie() then break end
	end
	while countMap(simHumans) < simCfg.humanCount do
		if not spawnOneHostileHuman() then break end
	end
	broadcastArenaState()
end

-- Periodic auto-respawn & idle cleanup loop
task.spawn(function()
	while true do
		task.wait(3.0)
		local livePlayers = 0
		for _, p in ipairs(Players:GetPlayers()) do
			if p:GetAttribute("InPvP") == true then livePlayers += 1 end
		end
		if livePlayers > 0 then
			lastActiveClock = os.clock()
			if simCfg.autoRespawn then
				local changed = false
				if countMap(simZombies) < simCfg.zombieCount then
					spawnOneZombie(); changed = true
				end
				if countMap(simHumans) < simCfg.humanCount then
					spawnOneHostileHuman(); changed = true
				end
				if changed then broadcastArenaState() end
			end
		elseif (countMap(simZombies) > 0 or countMap(simHumans) > 0) and (os.clock() - lastActiveClock > IDLE_CLEAR_TIME) then
			clearZombies()
			clearHumans()
			broadcastArenaState()
		end
		if livePlayers == 0 and #simVehicles > 0 and os.clock() - lastActiveClock > 30 then clearVehicles() end
	end
end)

---------------------------------------------------------------------------
-- Live Terrain Swapper (007 Combat Simulator Instant Map Change!)
---------------------------------------------------------------------------
local function switchTerrain(presetId)
	local id, meta = Terrains.apply(arena, presetId)
	simCfg.terrain = id
	playGong(0.70)

	-- Safely lift & reposition any active players/hostiles/vehicles so nobody clips inside new buildings!
	for _, p in ipairs(Players:GetPlayers()) do
		if p:GetAttribute("InPvP") == true then
			teleportPlayerToCF(p, randomSimSpawnCF())
			grantSpawnShield(p, 1.8)
			pvpRemote:FireClient(p, { kind = "toast", text = "TERRAIN LOADED: " .. meta.name })
		end
	end
	for m in pairs(simZombies) do
		if m and m.Parent then m:PivotTo(randomSimSpawnCF()) end
	end
	for m in pairs(simHumans) do
		if m and m.Parent then m:PivotTo(randomSimSpawnCF()) end
	end
	spawnVehiclesForConfig()
	broadcastArenaState()
end

---------------------------------------------------------------------------
-- 1v1 Honor Duel Lifecycle
---------------------------------------------------------------------------
local function clearDuel(duel, winner, reason)
	if not duel or not activeDuels[duel.id] then return end
	activeDuels[duel.id] = nil
	local a, b = duel.a, duel.b
	for _, p in ipairs({ a, b }) do
		if p and p.Parent then
			playerDuel[p] = nil
			p:SetAttribute("PvPDuelId", nil)
			p:SetAttribute("PvPFreeze", nil)
			p:SetAttribute("PvPRule", "ALL")
			local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			if hum then
				if hum.WalkSpeed < 8 then hum.WalkSpeed = 16 end
				hum.Health = hum.MaxHealth
			end
		end
	end
	if winner and winner.Parent then
		local ws = getStats(winner)
		ws.duelWins += 1
		playGong(0.68)
		local wName = winner.DisplayName ~= "" and winner.DisplayName or winner.Name
		local loser = (winner == a) and b or a
		local lName = loser and (loser.DisplayName ~= "" and loser.DisplayName or loser.Name) or "Opponent"
		local msg = reason or string.format("%s defeated %s (%d - %d)!", wName, lName, math.max(duel.scoreA, duel.scoreB), math.min(duel.scoreA, duel.scoreB))
		pvpRemote:FireAllClients({ kind = "duelEnd", winnerId = winner.UserId, winnerName = wName, message = msg })
		if gameHint then gameHint:FireAllClients("COMBAT SIM CHAMPION: " .. msg, "info") end
	end
	broadcastArenaState()
end

local function startDuelRound(duel)
	if not duel or not activeDuels[duel.id] then return end
	local a, b = duel.a, duel.b
	if not a or not a.Parent or not b or not b.Parent then
		clearDuel(duel, (a and a.Parent) and a or b, "Opponent left.")
		return
	end
	duel.busy = true
	refillHealth(a); refillHealth(b)
	teleportPlayerToPad(a, "DuelPadA")
	teleportPlayerToPad(b, "DuelPadB")
	a:SetAttribute("InPvP", true); b:SetAttribute("InPvP", true)
	a:SetAttribute("PvPFreeze", true); b:SetAttribute("PvPFreeze", true)
	a:SetAttribute("PvPInvuln", true); b:SetAttribute("PvPInvuln", true)
	for _, p in ipairs({ a, b }) do
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			hum:SetAttribute("_PreFreezeWS", hum.WalkSpeed > 4 and hum.WalkSpeed or 16)
			hum.WalkSpeed = 0
		end
	end
	pushStateTo(a); pushStateTo(b)

	task.spawn(function()
		local rNum = duel.scoreA + duel.scoreB + 1
		for count = 3, 1, -1 do
			if not activeDuels[duel.id] then return end
			playGong(0.85 + (3 - count) * 0.08)
			for _, p in ipairs({ a, b }) do
				if p.Parent then pvpRemote:FireClient(p, { kind = "countdown", count = count, round = rNum }) end
			end
			task.wait(0.95)
		end
		if not activeDuels[duel.id] then return end
		playGong(0.64)
		duel.busy = false
		for _, p in ipairs({ a, b }) do
			if p.Parent then
				p:SetAttribute("PvPFreeze", nil); p:SetAttribute("PvPInvuln", nil)
				local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
				if hum then hum.WalkSpeed = hum:GetAttribute("_PreFreezeWS") or 16 end
				pvpRemote:FireClient(p, { kind = "countdown", count = 0, round = rNum })
			end
		end
		pushStateTo(a); pushStateTo(b)
	end)
end

local function startHonorDuel(challenger, target, ruleKey)
	if not challenger or not target or challenger == target then return end
	if playerDuel[challenger] or playerDuel[target] then return end
	if not RULES[ruleKey] then ruleKey = "ALL" end
	duelCounter += 1
	local dId = "Duel_" .. duelCounter
	local duel = { id = dId, a = challenger, b = target, scoreA = 0, scoreB = 0, rule = ruleKey, busy = true }
	activeDuels[dId] = duel
	playerDuel[challenger] = dId; playerDuel[target] = dId
	challenger:SetAttribute("PvPDuelId", dId); target:SetAttribute("PvPDuelId", dId)
	challenger:SetAttribute("PvPRule", ruleKey); target:SetAttribute("PvPRule", ruleKey)
	startDuelRound(duel)
	broadcastArenaState()
end

---------------------------------------------------------------------------
-- Core Global Combat Simulation Hooks (_G.TLN_PvPAllowKind / CanHit / Damage)
---------------------------------------------------------------------------
_G.TLN_PvPAllowKind = function(player, kind)
	if not player or player:GetAttribute("InPvP") ~= true then return false end
	if player:GetAttribute("PvPFreeze") == true then return false end
	local r = RULES[player:GetAttribute("PvPRule") or "ALL"] or RULES.ALL
	if kind == "gun" then return r.guns
	elseif kind == "melee" then return r.melee
	elseif kind == "spell" then return r.spells end
	return true
end

_G.TLN_PvPCanHit = function(attacker, victimModel, kind)
	if not attacker or not victimModel then return false end
	if not _G.TLN_PvPAllowKind(attacker, kind) then return false end
	local victimPlayer = Players:GetPlayerFromCharacter(victimModel)
	if victimPlayer then
		if victimPlayer == attacker then return false end
		if victimPlayer:GetAttribute("InPvP") ~= true then return false end
		if victimPlayer:GetAttribute("PvPInvuln") == true then return false end
		local dA = attacker:GetAttribute("PvPDuelId")
		local dV = victimPlayer:GetAttribute("PvPDuelId")
		if dA ~= nil or dV ~= nil then return dA == dV end
		return simCfg.pvpPlayers == true
	end
	if victimModel:GetAttribute("PvPBot") == true then
		if attacker:GetAttribute("PvPDuelId") ~= nil then return false end
		return true
	end
	return false
end

local function handleKO(attackerName, attackerPlayer, victimModel, weaponName, hitPos)
	local victimPlayer = Players:GetPlayerFromCharacter(victimModel)
	local victimName = victimPlayer and (victimPlayer.DisplayName ~= "" and victimPlayer.DisplayName or victimPlayer.Name) or victimModel.Name

	spawnKOBurst(hitPos or (victimModel:FindFirstChild("HumanoidRootPart") and victimModel.HumanoidRootPart.Position))

	local streak = 0
	if attackerPlayer then
		local as = getStats(attackerPlayer)
		as.kos += 1; as.streak += 1
		if as.streak > as.bestStreak then as.bestStreak = as.streak end
		streak = as.streak
	end

	pvpRemote:FireAllClients({
		kind = "killFeed",
		attacker = attackerName,
		victim = victimName,
		weapon = weaponName or "Strike",
		streak = streak,
	})

	if victimPlayer then
		local vs = getStats(victimPlayer)
		vs.deaths += 1; vs.streak = 0
		refillHealth(victimPlayer)

		local dId = playerDuel[victimPlayer]
		local duel = dId and activeDuels[dId]
		if duel and attackerPlayer and playerDuel[attackerPlayer] == dId then
			if duel.a == attackerPlayer then duel.scoreA += 1 else duel.scoreB += 1 end
			pvpRemote:FireClient(attackerPlayer, { kind = "koBanner", win = true, text = string.format("ROUND WON  (%d - %d)", duel.scoreA, duel.scoreB) })
			pvpRemote:FireClient(victimPlayer,   { kind = "koBanner", win = false, text = string.format("DEFEATED BY %s  (%d - %d)", attackerName, duel.scoreA, duel.scoreB) })
			if duel.scoreA >= DUEL_WIN_SCORE or duel.scoreB >= DUEL_WIN_SCORE then
				clearDuel(duel, attackerPlayer)
			else
				duel.busy = true
				task.delay(1.6, function() if activeDuels[dId] then startDuelRound(duel) end end)
			end
		else
			local attPos = attackerPlayer and attackerPlayer.Character and attackerPlayer.Character:FindFirstChild("HumanoidRootPart") and attackerPlayer.Character.HumanoidRootPart.Position
			local pad = farthestArenaPad(attPos)
			teleportPlayerToCF(victimPlayer, pad and (pad.CFrame + Vector3.new(0, 3.4, 0)) or randomSimSpawnCF())
			grantSpawnShield(victimPlayer, INVULN_SECONDS)
			if attackerPlayer then
				pvpRemote:FireClient(attackerPlayer, { kind = "koBanner", win = true, text = "ELIMINATED " .. victimName .. (streak >= 2 and ("  •  " .. streak .. "x") or "") })
			end
			pvpRemote:FireClient(victimPlayer, { kind = "koBanner", win = false, text = "K.O. BY " .. attackerName .. " — REDEPLOYED" })
		end
	elseif victimModel:GetAttribute("PvPBot") == true then
		if simHumans[victimModel] then
			simHumans[victimModel].alive = false
			simHumans[victimModel] = nil
			task.delay(0.4, function() if victimModel.Parent then victimModel:Destroy() end end)
		elseif simZombies[victimModel] then
			local rec = simZombies[victimModel]
			if rec.brain and rec.brain.destroy then pcall(rec.brain.destroy, rec.brain) end
			simZombies[victimModel] = nil
			task.delay(1.8, function() if victimModel.Parent then victimModel:Destroy() end end)
		end
		if attackerPlayer and streak >= 3 and streak % 3 == 0 then
			pvpRemote:FireClient(attackerPlayer, { kind = "koBanner", win = true, text = streak .. "x KILL STREAK!" })
		end
	end
	broadcastArenaState()
end

_G.TLN_PvPDamage = function(attacker, victimModel, rawDmg, weaponName, hitPos, isCrit, kind)
	if not _G.TLN_PvPCanHit(attacker, victimModel, kind or "gun") then return false, false, 0 end
	local hum = victimModel:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return false, false, 0 end

	local isPlayer = Players:GetPlayerFromCharacter(victimModel) ~= nil
	local dmg = tonumber(rawDmg) or 15
	if isPlayer then
		if kind == "gun" then dmg = math.clamp(math.floor(dmg * 0.55 + 0.5), 5, isCrit and 62 or 46)
		elseif kind == "spell" then dmg = math.clamp(math.floor(dmg * 0.42 + 0.5), 6, 44)
		elseif kind == "melee" then dmg = math.clamp(math.floor(dmg * 0.70 + 0.5), 6, 42) end
	else
		-- Full satisfying damage against Simulation Zombies & Hostile Squads!
		dmg = math.max(5, math.floor(dmg + 0.5))
	end

	local attName = attacker.DisplayName ~= "" and attacker.DisplayName or attacker.Name
	local koFloor = isPlayer and SIM_KO_THRESHOLD or 0
	if hum.Health - dmg <= koFloor then
		if isPlayer then
			hum.Health = hum.MaxHealth
		else
			hum.Health = 0
		end
		handleKO(attName, attacker, victimModel, weaponName, hitPos)
		return true, true, dmg
	else
		hum.Health = math.max(isPlayer and 1 or 0, hum.Health - dmg)
		local vp = Players:GetPlayerFromCharacter(victimModel)
		if vp then pushStateTo(vp) end
		pushStateTo(attacker)
		return true, false, dmg
	end
end

_G.TLN_PvPBotHit = function(botModel, victimPlayer, dmg, weaponName, hitPos)
	if not victimPlayer or victimPlayer:GetAttribute("InPvP") ~= true then return end
	if victimPlayer:GetAttribute("PvPInvuln") == true or playerDuel[victimPlayer] then return end
	local char = victimPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return end
	if hum.Health - dmg <= SIM_KO_THRESHOLD then
		hum.Health = hum.MaxHealth
		handleKO(botModel.Name, nil, char, weaponName, hitPos)
	else
		hum.Health = math.max(1, hum.Health - dmg)
		pushStateTo(victimPlayer)
	end
end

---------------------------------------------------------------------------
-- Zone Tracking, Portal Thresholds & Non-Lethal Safety Guard
---------------------------------------------------------------------------
local function enterSimulation(p)
	if not p or not p.Parent or p:GetAttribute("InGame") == true or p:GetAttribute("InRoulette") == true then return end
	if portalDebounce[p] and os.clock() - portalDebounce[p] < 1.2 then return end
	portalDebounce[p] = os.clock()
	teleportPlayerToCF(p, randomSimSpawnCF())
	grantSpawnShield(p, 2.0)
	playGong(0.76)
end

local function exitSimulation(p)
	if not p or not p.Parent then return end
	if portalDebounce[p] and os.clock() - portalDebounce[p] < 1.0 then return end
	portalDebounce[p] = os.clock()
	local dId = playerDuel[p]
	local duel = dId and activeDuels[dId]
	if duel then
		local other = (duel.a == p) and duel.b or duel.a
		clearDuel(duel, other, (p.DisplayName ~= "" and p.DisplayName or p.Name) .. " left the Simulation.")
	end
	teleportPlayerToPad(p, "ExitPad")
end

-- Walk-through portal touch listeners on both EntryPortal and SimExitPortal!
if entryPortal then
	entryPortal.Touched:Connect(function(hit)
		local p = Players:GetPlayerFromCharacter(hit and hit.Parent)
		if p and p:GetAttribute("InPvP") ~= true then enterSimulation(p) end
	end)
end
if exitPortal then
	exitPortal.Touched:Connect(function(hit)
		local p = Players:GetPlayerFromCharacter(hit and hit.Parent)
		if p and p:GetAttribute("InPvP") == true then exitSimulation(p) end
	end)
end

local function hookHealthGuard(p, hum)
	if hookedHum[hum] then return end
	hookedHum[hum] = true
	hum.HealthChanged:Connect(function(h)
		if p:GetAttribute("InPvP") ~= true or h <= 0 then return end
		if h <= SIM_KO_THRESHOLD then
			-- Catches Zombie EnemyBrain hits cleanly BEFORE 0 HP!
			hum.Health = hum.MaxHealth
			local pad = farthestArenaPad(p.Character and p.Character:FindFirstChild("HumanoidRootPart") and p.Character.HumanoidRootPart.Position)
			teleportPlayerToCF(p, pad and (pad.CFrame + Vector3.new(0, 3.4, 0)) or randomSimSpawnCF())
			grantSpawnShield(p, INVULN_SECONDS)
			local vs = getStats(p); vs.deaths += 1; vs.streak = 0
			pvpRemote:FireClient(p, { kind = "koBanner", win = false, text = "OVERWHELMED BY HOSTILES — REDEPLOYED!" })
			broadcastArenaState()
		end
	end)
	hum.Destroying:Connect(function() hookedHum[hum] = nil end)
end

task.spawn(function()
	while true do
		local changed = false
		for _, p in ipairs(Players:GetPlayers()) do
			local char = p.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			local hum  = char and char:FindFirstChildOfClass("Humanoid")
			local inside = root ~= nil and hum ~= nil and hum.Health > 0
				and p:GetAttribute("InGame") ~= true
				and p:GetAttribute("InRoulette") ~= true
				and inZone(root.Position)
			local wasInside = p:GetAttribute("InPvP") == true

			if inside then
				lastActiveClock = os.clock()
				hookHealthGuard(p, hum)
			end
			if inside ~= wasInside then
				changed = true
				if inside then
					p:SetAttribute("InPvP", true)
					if #simVehicles == 0 then task.spawn(spawnVehiclesForConfig) end -- the trucks are only there while somebody is
					if not p:GetAttribute("PvPRule") then p:SetAttribute("PvPRule", "ALL") end
				else
					local dId = playerDuel[p]
					local duel = dId and activeDuels[dId]
					if duel and not duel.busy then
						local other = (duel.a == p) and duel.b or duel.a
						clearDuel(duel, other, (p.DisplayName ~= "" and p.DisplayName or p.Name) .. " left the Simulation!")
					end
					p:SetAttribute("InPvP", nil)
					p:SetAttribute("PvPInvuln", nil)
					p:SetAttribute("PvPFreeze", nil)
					refillHealth(p)
					local sh = char and char:FindFirstChild("PvPShield")
					if sh then sh:Destroy() end
				end
				pushStateTo(p)
			end
		end
		if changed then refreshChampionBoard() end
		task.wait(0.25)
	end
end)

---------------------------------------------------------------------------
-- ProximityPrompts & Client Remote Actions
---------------------------------------------------------------------------
local function openConsoleFor(p)
	playGong(0.74)
	local payload = buildStatePayload(p)
	payload.kind = "openConsole"
	pvpRemote:FireClient(p, payload)
end

if gongPrompt  then gongPrompt.Triggered:Connect(openConsoleFor) end
if fieldPrompt then fieldPrompt.Triggered:Connect(openConsoleFor) end
if entryPrompt then entryPrompt.Triggered:Connect(enterSimulation) end
if exitPrompt  then exitPrompt.Triggered:Connect(exitSimulation) end

if ftSign then
	local ftPrompt = ftSign:FindFirstChild("PvPFastTravelPrompt", true)
	if ftPrompt and ftPrompt:IsA("ProximityPrompt") then
		ftPrompt.Triggered:Connect(function(p)
			if p:GetAttribute("InGame") == true or p:GetAttribute("InRoulette") == true then return end
			teleportPlayerToPad(p, "ExitPad")
			playGong(0.84)
		end)
	end
end

pvpRemote.OnServerEvent:Connect(function(p, req)
	if type(req) ~= "table" or type(req.action) ~= "string" then return end
	if p:GetAttribute("InGame") == true then return end
	local act = req.action

	if act == "openConsole" then
		openConsoleFor(p)
	elseif act == "enterArena" then
		enterSimulation(p)
	elseif act == "leaveArena" then
		exitSimulation(p)
	elseif act == "setTerrain" then
		local tid = tostring(req.terrain or "SHRINE")
		if Terrains.META[tid] and tid ~= simCfg.terrain then
			switchTerrain(tid)
		end
	elseif act == "configureSim" then
		if req.zombieCount ~= nil then simCfg.zombieCount = math.clamp(math.floor(tonumber(req.zombieCount) or 0), 0, 10) end
		if req.zombieMode and ZOMBIE_MODES[req.zombieMode] then simCfg.zombieMode = req.zombieMode end
		if req.humanCount ~= nil then simCfg.humanCount = math.clamp(math.floor(tonumber(req.humanCount) or 0), 0, 10) end
		if req.humanMode and HUMAN_MODES[req.humanMode] then simCfg.humanMode = req.humanMode end
		if req.vehicleCount ~= nil then
			local vc = math.clamp(math.floor(tonumber(req.vehicleCount) or 0), 0, 4)
			if vc ~= simCfg.vehicleCount then simCfg.vehicleCount = vc; spawnVehiclesForConfig() end
		end
		if req.autoRespawn ~= nil then simCfg.autoRespawn = (req.autoRespawn == true) end
		if req.pvpPlayers ~= nil then simCfg.pvpPlayers = (req.pvpPlayers == true) end
		lastActiveClock = os.clock()
		syncHostilesNow()
	elseif act == "clearHostiles" then
		simCfg.zombieCount = 0
		simCfg.humanCount = 0
		clearZombies()
		clearHumans()
		broadcastArenaState()
	elseif act == "respawnVehicles" then
		spawnVehiclesForConfig()
		broadcastArenaState()
	elseif act == "setRule" then
		if playerDuel[p] then return end
		local r = tostring(req.rule or "ALL")
		if RULES[r] then p:SetAttribute("PvPRule", r); pushStateTo(p) end
	elseif act == "challenge" then
		local targetId = tonumber(req.targetUserId)
		local ruleKey = RULES[req.rule] and req.rule or "ALL"
		local target = targetId and Players:GetPlayerByUserId(targetId)
		if not target or target == p or target:GetAttribute("InGame") == true or target:GetAttribute("InRoulette") == true then
			pvpRemote:FireClient(p, { kind = "toast", text = "Operator unavailable for a duel." })
			return
		end
		if playerDuel[p] or playerDuel[target] then
			pvpRemote:FireClient(p, { kind = "toast", text = "Already in an active 1v1 Duel." })
			return
		end
		pendingInvites[target] = { from = p, rule = ruleKey, expiresAt = os.clock() + INVITE_LIFETIME }
		local pName = p.DisplayName ~= "" and p.DisplayName or p.Name
		pvpRemote:FireClient(target, {
			kind = "invite", fromUserId = p.UserId, fromName = pName,
			rule = ruleKey, ruleLabel = RULES[ruleKey].label, timeout = INVITE_LIFETIME,
		})
		pvpRemote:FireClient(p, { kind = "toast", text = "1v1 Challenge sent to " .. (target.DisplayName ~= "" and target.DisplayName or target.Name) })
	elseif act == "respondInvite" then
		local inv = pendingInvites[p]
		if not inv or os.clock() > inv.expiresAt then pendingInvites[p] = nil; return end
		pendingInvites[p] = nil
		local from = inv.from
		if req.accept == true and from and from.Parent and not playerDuel[from] and not playerDuel[p] then
			startHonorDuel(from, p, inv.rule)
		elseif from and from.Parent then
			pvpRemote:FireClient(from, { kind = "toast", text = (p.DisplayName ~= "" and p.DisplayName or p.Name) .. " declined your challenge." })
		end
	end
end)

Players.PlayerRemoving:Connect(function(p)
	local dId = playerDuel[p]
	local duel = dId and activeDuels[dId]
	if duel then
		local other = (duel.a == p) and duel.b or duel.a
		clearDuel(duel, other, (p.DisplayName ~= "" and p.DisplayName or p.Name) .. " disconnected.")
	end
	stats[p] = nil; pendingInvites[p] = nil; portalDebounce[p] = nil
	task.defer(broadcastArenaState)
end)

Players.PlayerAdded:Connect(function(p)
	getStats(p)
	task.delay(1.5, function() if p.Parent then pushStateTo(p); refreshChampionBoard() end end)
end)

-- Boot default terrain (if missing) & initial 2 SDF Humvees inside the 280x280 Combat Simulation!
if not arena:FindFirstChild("TerrainActive") or #arena.TerrainActive:GetChildren() == 0 then
	Terrains.apply(arena, simCfg.terrain)
end
for _, p in ipairs(Players:GetPlayers()) do getStats(p) end
refreshChampionBoard()
print("[CombatSim] 280x280 Combat Simulation active (5 Terrains, Zombies, Ally-Model Hostile Squads, Driveable Humvees).")


-- (perf 1) Dec 24 2026
