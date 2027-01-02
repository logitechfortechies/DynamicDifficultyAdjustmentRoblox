-- ZombieRoundDirector
-- (formerly Damage_Script -- repurposed; its original target, Workspace.Map,
-- no longer exists in this place after the City of Japan map was merged in.)
--
-- Drives round-based zombie waves: registers local zombie animation clips at
-- runtime (bypassing cross-account asset permission errors), spawns scaled
-- waves from ZombieSpawns.Spawner points using the existing EnemyBrain AI
-- framework, and reports wave status to EndlessZombiesGui via the existing
-- ZombieWaveSystemV1 remotes.

-- Match places only (PlaceConfig): the lobby has no ward to run this in.
if not require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("PlaceConfig")).isMatch() then return end

local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local modules = ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Modules")
local EnemyBrain   = require(modules:WaitForChild("EnemyBrain"))
local EnemyConfig  = require(modules:WaitForChild("EnemyConfig"))
-- AI Director (Nov 28 2026): reads how the survivors are doing and paces roamers and
-- pressure hordes in build-up / peak / relax phases. See ServerScriptService.AIDirector.
local Director     = require(script.Parent:WaitForChild("AIDirector"))

local zwsRoot   = ReplicatedStorage:WaitForChild("ZombieWaveSystemV1")
local zTemplates = zwsRoot:WaitForChild("Zombies")
local animSaves  = zwsRoot:WaitForChild("AnimSaves")
local events     = zwsRoot:WaitForChild("Events")
local endlessEvent  = events:WaitForChild("EndlessEvent")
local statusRequest = events:WaitForChild("StatusRequest")
local statusResponse = events:WaitForChild("StatusResponse")

local enemiesFolder = workspace:FindFirstChild("Enemies") or Instance.new("Folder")
enemiesFolder.Name = "Enemies"
enemiesFolder.Parent = workspace
Director.start(enemiesFolder)

local spawnsFolder = workspace:WaitForChild("ZombieSpawns", 10)

-- Kill credit: WeaponServer / MeleeServer tag LastHitBy. Session kills go on the
-- player ("Kills" attribute); kills during a horde feed the round report card.
local hordeKills = {} -- player -> kills during the current horde
local function creditKill(model)
	local uid = model:GetAttribute("LastHitBy")
	local p = type(uid) == "number" and Players:GetPlayerByUserId(uid)
	if not p then return end
	p:SetAttribute("Kills", (tonumber(p:GetAttribute("Kills")) or 0) + 1)
	if workspace:GetAttribute("HordeActive") == true then hordeKills[p] = (hordeKills[p] or 0) + 1 end
end

--------------------------------------------------------------------------
-- Runtime animation registration (RegisterAnimationClip pattern) --------
--------------------------------------------------------------------------
-- Local KeyframeSequences don't have a published rbxassetid and normally
-- can't be used as AnimationId. AnimationClipProvider:RegisterAnimationClip
-- takes a local KeyframeSequence and hands back a session-valid clip id
-- with no publishing step and no cross-account permission check.

local AnimationClipProvider = game:GetService("AnimationClipProvider")
local _registeredCache = {}

-- uploaded copies (HorrorGame.Modules.AnimIds "Zombie/<name>") are used first:
-- a live server can't register local clips
local okIds, AnimIds = pcall(require, ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("AnimIds", 5))
if not okIds or type(AnimIds) ~= "table" then AnimIds = {} end

local function registerClip(name)
	if _registeredCache[name] ~= nil then return _registeredCache[name] end
	local up = AnimIds["Zombie/" .. name]
	if type(up) == "table" then up = up.id end
	if type(up) == "string" and up:match("%d+") then
		_registeredCache[name] = up
		return up
	end
	local kfs = animSaves:FindFirstChild(name)
	local id = nil
	if kfs and kfs:IsA("KeyframeSequence") then
		local ok, result = pcall(function()
			return AnimationClipProvider:RegisterAnimationClip(kfs)
		end)
		if ok and result then id = result end
	end
	_registeredCache[name] = id or false
	return id
end

local function applyAnim(typeName, slot, clipName)
	local cfg = EnemyConfig.Types[typeName]
	if not cfg or not cfg.Animations then return end
	local id = registerClip(clipName)
	if id then
		cfg.Animations[slot] = id
	end
end

-- Combat clips authored by ServerStorage.AnimAuthoring (shared by all types).
-- Death has no clip on purpose: EnemyBrain ragdolls the body on death.
local function applyCombat(typeName)
	applyAnim(typeName, "attack",    "Zombie Attack")
	applyAnim(typeName, "hit1",      "Zombie Hit 1")
	applyAnim(typeName, "hit2",      "Zombie Hit 2")
	applyAnim(typeName, "hit3",      "Zombie Hit 3")
	applyAnim(typeName, "stagger",   "Zombie Stagger")
	applyAnim(typeName, "getUp",     "Zombie Get Up")
	applyAnim(typeName, "grabStart", "Zombie Grab Start")
	applyAnim(typeName, "grabLoop",  "Zombie Grab Loop")
end

local function applyClaws(typeName) -- three blows in turn (EnemyAnimator picks)
	applyAnim(typeName, "attack", "Claw Slash R")
	applyAnim(typeName, "attack2", "Claw Slash L")
	applyAnim(typeName, "attack3", "Claw Slam")
end
local function setupAnimations()
	-- Ganado (normal zombie) – movement
	applyAnim("Ganado", "idle", "Claw Idle") -- (blocks 1) clips for arms with claws: SwarmClips
	applyAnim("Ganado", "walkFwd", "Claw Walk")
	applyAnim("Ganado", "walkBack", "Claw Walk Back")
	applyAnim("Ganado", "strafeL", "Zombie Walk 3")
	applyAnim("Ganado", "strafeR", "Zombie Walk 4")
	applyAnim("Ganado", "run", "Swarm Run")
	applyCombat("Ganado")
	applyClaws("Ganado")

	-- GanadoSprint (runner zombie)
	applyAnim("GanadoSprint", "idle", "Runner Idle")
	applyAnim("GanadoSprint", "run", "Swarm Run")
	for _, n in ipairs({ "Ganado", "GanadoSprint", "Mukuro", "MukuroQuad" }) do if EnemyConfig.Types[n] then applyAnim(n, "climb", "Swarm Climb") applyAnim(n, "fall", "Swarm Fall") end end -- (SwarmMode)
	applyAnim("GanadoSprint", "walkFwd", "Claw Walk")
	applyAnim("GanadoSprint", "walkBack", "Claw Walk Back")
	applyAnim("GanadoSprint", "strafeL", "Zombie Walk 3")
	applyAnim("GanadoSprint", "strafeR", "Zombie Walk 4")
	applyCombat("GanadoSprint")
	applyClaws("GanadoSprint")
	if EnemyConfig.Types.Mukuro then
		for slot, clip in pairs({ idle = "Claw Idle", walkFwd = "Claw Walk", walkBack = "Claw Walk Back", strafeL = "Zombie Walk 3", strafeR = "Zombie Walk 4", run = "Swarm Run 2" }) do applyAnim("Mukuro", slot, clip) end
		applyCombat("Mukuro") applyClaws("Mukuro")
		for slot, clip in pairs({ idle = "Mukuro Crouch", walkFwd = "Mukuro Prowl", walkBack = "Mukuro Prowl", strafeL = "Mukuro Prowl", strafeR = "Mukuro Prowl", run = "Mukuro Gallop" }) do applyAnim("MukuroQuad", slot, clip) end
		applyCombat("MukuroQuad") applyAnim("MukuroQuad", "attack", "Mukuro Pounce")
	end

	-- Tank (heavy zombie)
	applyAnim("Tank", "idle", "Shambler Idle")
	applyAnim("Tank", "walkFwd", "Zombie Walk 2")
	applyAnim("Tank", "walkBack", "Zombie Walk 1")
	applyAnim("Tank", "strafeL", "Zombie Walk 3")
	applyAnim("Tank", "strafeR", "Zombie Walk 4")
	applyAnim("Tank", "run", "Zombie Walk 2")
	applyCombat("Tank")

	-- the special anomalies (extra clips built by ServerStorage.AnomalyClips)
	local function ganadoSet(typeName)
		applyAnim(typeName, "idle", "Claw Idle")
		applyAnim(typeName, "walkFwd", "Claw Walk")
		applyAnim(typeName, "walkBack", "Claw Walk Back")
		applyAnim(typeName, "strafeL", "Zombie Walk 3")
		applyAnim(typeName, "strafeR", "Zombie Walk 4")
		applyAnim(typeName, "run", "Swarm Run")
		applyCombat(typeName)
		applyClaws(typeName)
	end
	ganadoSet("Screamer")
	applyAnim("Screamer", "shriek", "Screamer Shriek")
	ganadoSet("Spitter")
	applyAnim("Spitter", "spit", "Gaki Spit")
	-- the crawler never stands up: every slot gets a prone clip
	for _, slot in ipairs({ "walkFwd", "walkBack", "strafeL", "strafeR", "run" }) do
		applyAnim("Crawler", slot, "Crawler Crawl")
	end
	applyAnim("Crawler", "idle", "Crawler Idle")
	applyAnim("Crawler", "attack", "Crawler Lunge")
	for _, slot in ipairs({ "hit1", "hit2", "hit3" }) do applyAnim("Crawler", slot, "Crawler Hit") end
	applyAnim("Crawler", "stagger", "Crawler Stagger")
	applyAnim("Crawler", "getUp", "Crawler Idle")
	applyAnim("Crawler", "grabStart", "Crawler Grab")
	applyAnim("Crawler", "grabLoop", "Crawler Grab")

	local okCount = 0
	local totalCount = 0
	for _, v in pairs(_registeredCache) do
		totalCount += 1
		if v then okCount += 1 end
	end
	print(("[ZombieRoundDirector] Registered %d/%d local animation clips"):format(okCount, totalCount))
end

--------------------------------------------------------------------------
-- Wave spawning -----------------------------------------------------------
--------------------------------------------------------------------------

-- Yomikawa's anomalies (bodies from ServerStorage.AnomalyKit; the template's
-- Type value picks the EnemyConfig). perRound adds weight as rounds go on,
-- minRound keeps a type out of the early rounds, heavy keeps it out of hordes.
-- The old kit zombies (NormalZombie1-4, RunnerZombie1, TankZombie1) are kept
-- in ServerStorage.ZombieBackup.
local ZOMBIE_WEIGHTS = {
	{ name = "Anom_Salaryman", weight = 3 },
	{ name = "Anom_Worker",    weight = 3 },
	{ name = "Anom_Clerk",     weight = 3 },
	{ name = "Anom_Police",    weight = 2 },
	{ name = "Anom_Nurse",     weight = 2 },
	{ name = "Anom_Elder",     weight = 2 },
	{ name = "Anom_Doctor",    weight = 2 },
	{ name = "Anom_Maid",      weight = 2 },
	{ name = "Anom_Soldier",   weight = 1, perRound = 1 / 4, minRound = 2 },
	{ name = "Anom_Runner",    weight = 2, perRound = 1 / 2 },
	{ name = "Anom_Brute",     weight = 1, perRound = 1 / 3, minRound = 2, heavy = true },
	-- specials: never in hordes (a horde re-types its zombies as sprinters)
	{ name = "Anom_Crawler",   weight = 2, perRound = 1 / 4, minRound = 1, heavy = true },
	{ name = "Anom_Screamer",  weight = 1, perRound = 1 / 4, minRound = 2, heavy = true },
	{ name = "Anom_Gaki",      weight = 1, perRound = 1 / 4, minRound = 3, heavy = true },
	-- Dec 21 2026 roster: more of the ward's residents, and five new specials
	{ name = "Anom_OfficeLady",  weight = 3 },
	{ name = "Anom_Tourist",     weight = 2 },
	{ name = "Anom_Chef",        weight = 2 },
	{ name = "Anom_Courier",     weight = 2, perRound = 1 / 3 },
	{ name = "Anom_Drowned",     weight = 1, perRound = 1 / 4, minRound = 1 },
	{ name = "Anom_Yakuza",      weight = 1, perRound = 1 / 4, minRound = 2 },
	{ name = "Anom_Riot",        weight = 1, perRound = 1 / 4, minRound = 2, heavy = true },
	{ name = "Anom_Hazmat",      weight = 1, perRound = 1 / 4, minRound = 3, heavy = true },
	{ name = "Anom_Firefighter", weight = 1, perRound = 1 / 5, minRound = 3, heavy = true },
	{ name = "Anom_Miko", weight = 2 },
	{ name = "Anom_Monk", weight = 2 },
	{ name = "Anom_Mukuro1", weight = 3, perRound = 1 / 3 },
	{ name = "Anom_Mukuro2", weight = 2, perRound = 1 / 3 },
	{ name = "Anom_Mukuro3", weight = 2, perRound = 1 / 3, minRound = 1 },
	{ name = "Anom_Mukuro4", weight = 1, perRound = 1 / 4, minRound = 2 },
	{ name = "Anom_Bride",       weight = 1, perRound = 1 / 5, minRound = 4, heavy = true },
}

local function pickWeighted(round)
	-- Runners and brutes become more common on later rounds.
	local pool = {}
	for _, entry in ipairs(ZOMBIE_WEIGHTS) do
		if zTemplates:FindFirstChild(entry.name) and round >= (entry.minRound or 0) then
			local w = entry.weight + math.floor(round * (entry.perRound or 0))
			table.insert(pool, { name = entry.name, weight = w })
		end
	end
	if #pool == 0 then
		local any = zTemplates:GetChildren()[1]
		return any and any.Name
	end
	local total = 0
	for _, e in ipairs(pool) do total += e.weight end
	local roll = math.random() * total
	local acc = 0
	for _, e in ipairs(pool) do
		acc += e.weight
		if roll <= acc then return e.name end
	end
	return pool[1].name
end

local activeBrains = {}   -- model -> EnemyBrain instance, for the update loop
local aliveThisWave = 0
local MAX_CONCURRENT = 50
local alive = { horde = 0, ambient = 0 }

-- opts.horde = true  -> WWZ-style swarm zombie (Horde config, always hunting,
--                       passes through other horde zombies)
-- opts.template      -> force a body model
-- Yomigaeri: a body that rose again (HarvestService) keeps its clothes but is
-- crowned with Kegare horns, its eyes burn red and a dark haze clings to it.
local function kegareBorn(model)
	model:SetAttribute("Yomigaeri", true)
	local vis = model:FindFirstChild("AnomalyVisual")
	if vis then
		for _, p in ipairs(vis:GetChildren()) do
			if p:IsA("BasePart") then
				-- (Dec 21 2026) no glow: the risen get bloodshot, blood-filled eyes instead of Neon
				if p.Name == "Head_Eye" then
					local sa = p:FindFirstChildOfClass("SurfaceAppearance")
					if sa then
						sa.Color = Color3.fromRGB(255, 120, 110)
					else
						p.Color = Color3.fromRGB(255, 70, 20) -- risen: hotter than the red of the others
						p.Material = Enum.Material.Neon
					end
				elseif p.Name:find("_Skin$") then
					p.Color = p.Color:Lerp(Color3.fromRGB(60, 48, 62), 0.45)
				elseif p.Name:find("_Glow") then
					p.Color = Color3.fromRGB(70, 10, 14)
					p.Material = Enum.Material.SmoothPlastic
				end
			end
		end
	end
	-- Darken native R6 catalog limbs as well when a Catalog anomaly rises as a Yomigaeri
	if model:GetAttribute("CatalogAnomaly") then
		for _, n in ipairs({ "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }) do
			local bp = model:FindFirstChild(n)
			if bp and bp:IsA("BasePart") then
				bp.Color = bp.Color:Lerp(Color3.fromRGB(58, 44, 62), 0.5)
			end
		end
	end
	local head = model:FindFirstChild("Head")
	local brute = zTemplates:FindFirstChild("Anom_Brute")
	local bvis = brute and brute:FindFirstChild("AnomalyVisual")
	local horns = bvis and bvis:FindFirstChild("Head_Growth")
	if head and horns and brute:FindFirstChild("Head") then
		local k = 1 / brute:GetScale()
		local rel = brute.Head.CFrame:ToObjectSpace(horns.CFrame)
		local h = horns:Clone()
		for _, w in ipairs(h:GetChildren()) do if w:IsA("WeldConstraint") then w:Destroy() end end
		h.Size = h.Size * k
		h.CFrame = head.CFrame * CFrame.new(rel.Position * k) * rel.Rotation
		local w = Instance.new("WeldConstraint")
		w.Part0 = head
		w.Part1 = h
		w.Parent = h
		h.Parent = vis or model
	end
	local torso = model:FindFirstChild("Torso")
	if torso then
		local a = Instance.new("Attachment")
		a.Name = "KegareAura"
		a.Parent = torso
		local p = Instance.new("ParticleEmitter")
		p.Texture = "rbxasset://textures/particles/smoke_main.dds"
		p.Color = ColorSequence.new(Color3.fromRGB(20, 12, 22))
		p.LightInfluence = 1
		p.Rate = 7
		p.Lifetime = NumberRange.new(1, 1.8)
		p.Speed = NumberRange.new(0.3, 0.8)
		p.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 2.8) })
		p.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 1) })
		p.Parent = a
	end
end

local function spawnZombieAtPosition(position, round, opts)
	opts = opts or {}
	local templateName = opts.template or pickWeighted(round)
	local template = zTemplates:FindFirstChild(templateName)
	if not template then return end

	local ok, model = pcall(function() return template:Clone() end)
	if not ok or not model then return end

	model:PivotTo(CFrame.new(position))
	model.Parent = enemiesFolder

	local typeValue = template:FindFirstChild("Type")
	local cfgName = (typeValue and typeValue.Value ~= "" and EnemyConfig.Types[typeValue.Value] and typeValue.Value)
		or (templateName == "RunnerZombie1" and "GanadoSprint")
		or (templateName == "TankZombie1" and "Tank") or "Ganado"
	if opts.horde and EnemyConfig.Types.Horde then
		cfgName = EnemyConfig.Types.HordeQuad and EnemyConfig.Types[typeValue and typeValue.Value or ""] == EnemyConfig.Types.MukuroQuad and "HordeQuad" or "Horde"
		local tv = model:FindFirstChild("Type") or Instance.new("StringValue")
		tv.Name = "Type"; tv.Value = cfgName; tv.Parent = model
		model:SetAttribute("Horde", true)
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") then d.CollisionGroup = "Horde" end
		end
	end
	if opts.type and EnemyConfig.Types[opts.type] then
		cfgName = opts.type
		local tv = model:FindFirstChild("Type") or Instance.new("StringValue")
		tv.Name = "Type"; tv.Value = opts.type; tv.Parent = model
	end
	if cfgName == "Yomigaeri" then kegareBorn(model) end
	local cfg = EnemyConfig.get(cfgName)
	local scaledHealth = math.floor(cfg.MaxHealth * (1 + math.min(round - 1, 12) * (opts.horde and 0.05 or 0.08)))
	model:SetAttribute("MaxHealth", scaledHealth)

	local brainOk, brain = pcall(EnemyBrain.new, model)
	if brainOk and brain then
		activeBrains[model] = brain
		aliveThisWave += 1
		local kind = opts.horde and "horde" or "ambient"
		alive[kind] += 1

		-- Count this zombie down exactly once, whether it dies normally, is
		-- destroyed (AI error, fell out of the map) or is removed some other way.
		-- Relying on Humanoid.Died alone could leave the wave waiting forever.
		local counted = true
		local function release()
			if not counted then return end
			counted = false
			aliveThisWave = math.max(0, aliveThisWave - 1)
			alive[kind] = math.max(0, alive[kind] - 1)
		end
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.Died:Connect(release)
			humanoid.Died:Once(function() creditKill(model) end)
		end
		model.AncestryChanged:Connect(function()
			if not model:IsDescendantOf(workspace) then release() end
		end)
		return model, brain
	else
		model:Destroy()
	end
end

local function spawnOneZombie(round)
	local spawners = spawnsFolder:GetChildren()
	if #spawners == 0 then return end
	-- the ward is big (old town, river, city, Hoshizora, Sakuragaoka): prefer spawners
	-- 60-260 studs from a deployed survivor so waves arrive where people are
	local near = {}
	for _, sp in ipairs(spawners) do
		if sp:IsA("BasePart") then
			for _, plr in ipairs(Players:GetPlayers()) do
				local char = plr:GetAttribute("InGame") == true and plr.Character
				local root = char and char:FindFirstChild("HumanoidRootPart")
				if root then
					local d = (root.Position - sp.Position).Magnitude
					if d > 60 and d < 260 then
						table.insert(near, sp)
						break
					end
				end
			end
		end
	end
	local pool = #near > 0 and near or spawners
	local spawnPoint = pool[math.random(1, #pool)]
	spawnZombieAtPosition(spawnPoint.Position, round)
end

local function waveZombieCount(round)
	return 4 + math.floor(round * 1.6)
end

local currentRound = 0
local inWave = false

local function broadcastWave(round)
	endlessEvent:FireAllClients("wave", round)
end

local function broadcastCountdown(seconds)
	endlessEvent:FireAllClients("countdown", seconds)
end

statusRequest.OnServerEvent:Connect(function(player)
	statusResponse:FireClient(player, { inWave = inWave, currentWave = currentRound })
end)

local function anyPlayersAlive()
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 then return true end
	end
	return false
end

-- A player counts as "in game" while they're deployed in Survival
-- (LobbyService sets the InGame attribute). Players in the lobby don't start
-- waves and aren't targeted.
local function playersInGame()
	local n = 0
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr:GetAttribute("InGame") == true then n += 1 end
	end
	return n
end

--------------------------------------------------------------------------
-- Threat director: Resident Evil roamers + World-War-Z style noise hordes
--------------------------------------------------------------------------
-- RE layer:  a scattered population of slow shamblers (plus the odd runner
--            and tank) is kept around wherever survivors are. They patrol,
--            see and hear, grab, stagger and get kicked as normal.
-- WWZ layer: noise (gunfire etc. through _G.ReportEnemyNoise) fills a ward-
--            wide threat meter. At 100 a horde of sprinters pours in from
--            2-3 directions, always hunting, flowing through each other.
--            Quiet players still get a smaller pressure horde every few
--            minutes; calling an extraction always brings one.
-- Each horde that ends counts as a round: loot refills (SurvivalRound).
-- Match servers are public and never "end", so how hard the ward hits does
-- NOT follow the round count (someone joining an hour-old server would walk
-- into its worst). It follows WARD PRESSURE instead: 1-8, from how long the
-- survivors deployed right now have lasted on average (+1 per 4 minutes).
-- Fresh arrivals pull it down, veterans push it up, a death starts you over.
-- Workspace attributes for clients: Threat (0-100), HordeActive, HordeAt,
-- WardPressure (1-8).

local AMBIENT_BASE, AMBIENT_PER_PLAYER, AMBIENT_MAX = 14, 5, 30
local AMBIENT_MIN_R, AMBIENT_MAX_R = 85, 175 -- keeps drop zone clear for newly deployed survivors
local AMBIENT_DRAWN   = 0.4    -- share of fresh roamers that drift toward the nearest survivor instead of patrolling
local THREAT_MAX      = 100
local THREAT_DECAY    = 2      -- per second, after 5s of quiet
local HORDE_COOLDOWN  = 50     -- min seconds between hordes
local FIRST_HORDE_AT  = 75     -- seconds after the ward goes live: the opening rush (Guts & Blackpowder never lets you settle)
local HORDE_TIMEOUT   = 90
local HORDE_BASE, HORDE_PER_PLAYER, HORDE_CAP = 14, 5, 40
-- A quiet squad still gets a pressure horde; the gap shrinks as the ward's pressure rises.
local function pressureHordeGap(p) return math.max(90, 170 - 12 * (p or 1)) end

-- Round payoff: every survivor standing when a horde breaks gets a bonus
-- (WardSecretsService.AddYen) and a report card for the HUD.
local ServerStorageSvc = game:GetService("ServerStorage")
local hooksFolder = ServerStorageSvc:FindFirstChild("GameHooks") or Instance.new("Folder")
hooksFolder.Name = "GameHooks"; hooksFolder.Parent = ServerStorageSvc
local addYenHook = hooksFolder:FindFirstChild("AddYen") or Instance.new("BindableEvent")
addYenHook.Name = "AddYen"; addYenHook.Parent = hooksFolder
local hordeReport = ReplicatedStorage.HorrorGame.Remotes:FindFirstChild("HordeReport") or Instance.new("RemoteEvent")
hordeReport.Name = "HordeReport"; hordeReport.Parent = ReplicatedStorage.HorrorGame.Remotes
local ROUND_BONUS_BASE, ROUND_BONUS_PRESSURE, ROUND_BONUS_KILL = 40, 12, 4
local hordeSize = 0

local threat, lastNoisePos, lastNoiseAt = 0, nil, 0
local hordeActive, hordeStarted, lastHordeEnd, hordeNumber, wardLiveAt = false, 0, 0, 0, 0
local INITIAL_GRACE = 55 -- minimum calm deploy window before any pressure horde can trigger

local function ensureHordeType()
	local base = EnemyConfig.Types.GanadoSprint
	if not base or EnemyConfig.Types.Horde then return end
	local h = table.clone(base)
	h.MaxHealth = 55; h.WalkSpeed = 15; h.RunSpeed = 20; h.CanRun = true
	h.SightRange = 160; h.SightFovDegrees = 360; h.HearingRange = 260; h.LoseSightTime = 60
	h.PatrolEnabled = false
	h.AttackDamage = 7; h.AttackCooldown = 1.3; h.AttackWindup = 0.28; h.AttackRecovery = 0.4
	h.RepathInterval = 1.0; h.DirectMoveDistance = 30
	h.GrabChance = 0; h.StaggerTime = 1.1
	EnemyConfig.Types.Horde = h
	if EnemyConfig.Types.MukuroQuad then local q = table.clone(h) q.Animations, q.RunSpeed, q.MaxHealth, q.AttackRange = EnemyConfig.Types.MukuroQuad.Animations, 23, 45, 5.8 EnemyConfig.Types.HordeQuad = q end
end

pcall(function()
	local PS = game:GetService("PhysicsService")
	if not PS:IsCollisionGroupRegistered("Horde") then PS:RegisterCollisionGroup("Horde") end
	PS:CollisionGroupSetCollidable("Horde", "Horde", false) -- the swarm flows through itself
end)

-- Every reported noise also feeds the threat meter.
do
	local baseReport = _G.ReportEnemyNoise
	_G.ReportEnemyNoise = function(position, radius)
		if baseReport then baseReport(position, radius) end
		if typeof(position) ~= "Vector3" or playersInGame() == 0 then return end
		threat = math.min(THREAT_MAX, threat + math.clamp((tonumber(radius) or 60) / 30, 1.5, 6))
		lastNoisePos, lastNoiseAt = position, os.clock()
	end
end

-- Lobby bounds come from the Sanctuary's own region part (+ margin), so they
-- follow the map if it's ever moved or rescaled.
-- Nov 27: the ward's old garden copy is gone (Minamimachi is built there), so no lobby rect by default
local LOBBY = { x0 = 0, x1 = 0, z0 = 0, z1 = 0 }
do
	local lobbyFolder = workspace:FindFirstChild("Lobby")
	local lr = lobbyFolder and lobbyFolder:FindFirstChild("LobbyRegion")
	if lr and lr:IsA("BasePart") then
		local p, s = lr.Position, lr.Size
		LOBBY = { x0 = p.X - s.X / 2 - 6, x1 = p.X + s.X / 2 + 6, z0 = p.Z - s.Z / 2 - 6, z1 = p.Z + s.Z / 2 + 6 }
	end
end
local groundParams = RaycastParams.new()
groundParams.RespectCanCollide = true
groundParams.FilterType = Enum.RaycastFilterType.Exclude

local function deployedRoots()
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local c = p.Character
		local r = c and c:FindFirstChild("HumanoidRootPart")
		local h = c and c:FindFirstChildOfClass("Humanoid")
		if r and h and h.Health > 0 and p:GetAttribute("InGame") == true then table.insert(list, r) end
	end
	return list
end

local deepFolder = workspace:FindFirstChild("DeepSpawns") -- (town 1)
-- Street-level ground with headroom (not a roof, not inside a building).
local function groundAt(x, z)
	if x > LOBBY.x0 and x < LOBBY.x1 and z > LOBBY.z0 and z < LOBBY.z1 then return nil end
	if deepFolder and (x < -244 or x > 256 or z < -200 or z > 184) then return nil end -- (town 1) not behind the walls
	groundParams.FilterDescendantsInstances = { enemiesFolder }
	local hit = workspace:Raycast(Vector3.new(x, 80, z), Vector3.new(0, -140, 0), groundParams)
	if not hit or hit.Position.Y < -6 or hit.Position.Y > 8 then return nil end
	if workspace:Raycast(hit.Position + Vector3.new(0, 0.5, 0), Vector3.new(0, 7, 0), groundParams) then return nil end
	return hit.Position
end

-- (town 1) under the ground and up at the castle they come from their own places (Workspace.DeepSpawns: Deep, High)
local deepFolder = workspace:FindFirstChild("DeepSpawns")
local function levelOf(p)
	if not deepFolder then return nil end
	if p.Y < -10 then return "Deep" elseif p.Y > 40 and p.Z < -205 then return "High" end
end
local function levelPoint(level, around, minR, maxR, roots)
	local ok = {}
	for _, s in ipairs(deepFolder:GetChildren()) do
		if s.Name == level then
			local d = (s.Position - around).Magnitude
			local free = d >= minR and d <= maxR
			for _, r in ipairs(roots or {}) do if free and (r.Position - s.Position).Magnitude < minR then free = false end end
			if free then table.insert(ok, s.Position) end
		end
	end
	return ok[math.random(1, math.max(1, #ok))]
end
-- A spot minR..maxR from `around` that no deployed player is standing near.
local function pointNear(around, minR, maxR, roots)
	local lv = levelOf(around)
	if lv then return levelPoint(lv, around, 24, 130, roots) end
	for _ = 1, 10 do
		local a = math.random() * math.pi * 2
		local r = minR + math.random() * (maxR - minR)
		local p = groundAt(around.X + math.cos(a) * r, around.Z + math.sin(a) * r)
		if p then
			local ok = true
			for _, root in ipairs(roots) do
				if (root.Position - p).Magnitude < minR * 0.8 then ok = false; break end
			end
			if ok then return p end
		end
	end
end

local PRESSURE_MAX, PRESSURE_MINUTES = 8, 4
local deployedSince = {} -- player -> os.clock() when this life in the ward began
local pressure = 1
local function wardPressure()
	local now, total, n = os.clock(), 0, 0
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr:GetAttribute("InGame") == true then
			deployedSince[plr] = deployedSince[plr] or now
			total += now - deployedSince[plr]
			n += 1
		else
			deployedSince[plr] = nil
		end
	end
	if n == 0 then return 1 end
	return math.clamp(1 + math.floor(total / n / (PRESSURE_MINUTES * 60)), 1, PRESSURE_MAX)
end
Players.PlayerRemoving:Connect(function(plr) deployedSince[plr] = nil end)

local function hordeTemplate()
	local names = {}
	for _, e in ipairs(ZOMBIE_WEIGHTS) do
		if not e.heavy and zTemplates:FindFirstChild(e.name) then table.insert(names, e.name) end
	end
	return names[math.random(#names)]
end

local function startHorde(origin, size, reason)
	local roots = deployedRoots()
	if #roots == 0 then return end
	origin = origin or roots[math.random(#roots)].Position
	-- Entry points: 2-3 directions, 100-160 studs out from the noise.
	local entries = {}
	local nEntries = math.random(2, 3)
	local baseA = math.random() * math.pi * 2
	for i = 1, nEntries do
		local a = baseA + (i - 1) * (math.pi * 2 / nEntries)
		for _ = 1, 10 do
			local p = groundAt(origin.X + math.cos(a) * (100 + math.random() * 60), origin.Z + math.sin(a) * (100 + math.random() * 60))
			if p then table.insert(entries, p); break end
			a += 0.35
		end
	end
	if levelOf(origin) then
		entries = {}
		for _ = 1, 3 do local p = levelPoint(levelOf(origin), origin, 22, 140, roots) or levelPoint(levelOf(origin), origin, 8, 260) if p then table.insert(entries, p) end end
	end
	if #entries == 0 then
		local p = pointNear(origin, 60, 140, roots)
		if p then table.insert(entries, p) end
	end
	if #entries == 0 then return end
	size = math.max(0, math.min(size, MAX_CONCURRENT - aliveThisWave))

	hordeNumber += 1
	hordeKills, hordeSize = {}, size
	hordeActive, hordeStarted, threat = true, os.clock(), THREAT_MAX
	-- where it's coming from, for the HUD: the first entry, and how many there are
	workspace:SetAttribute("HordeFrom", entries[1])
	workspace:SetAttribute("HordeDirections", #entries)
	workspace:SetAttribute("HordeActive", true)
	workspace:SetAttribute("HordeAt", workspace:GetServerTimeNow())
	workspace:SetAttribute("Threat", THREAT_MAX)
	print(("[ZombieDirector] HORDE #%d (%s): %d zombies from %d directions"):format(hordeNumber, reason, size, #entries))
	Director.onHorde(reason, size)
	task.spawn(function()
		for i = 1, size do
			if playersInGame() == 0 then break end
			local e = entries[(i - 1) % #entries + 1]
			local jitter = Vector3.new(math.random(-5, 5), 3, math.random(-5, 5))
			spawnZombieAtPosition(e + jitter, pressure, { horde = true, template = hordeTemplate() })
			task.wait(0.22)
		end
	end)
end
_G.TLN_StartHorde = startHorde -- for testing
-- (Jan 2 2027) THE LAST BOAT brings its own: SwarmMode says who, where and how many
_G.TLN_SpawnZombie = function(at, round, opts) ensureHordeType() return spawnZombieAtPosition(at, round, opts) end
_G.TLN_HordeTemplate = hordeTemplate

-- Admin/QA hook: spawn one specific anomaly template at a position
-- (the ;finalboss admin command raises brutes, spitters and screamers this way).
_G.TLN_SpawnAnomaly = function(templateName, position, round)
	if typeof(position) ~= "Vector3" then return nil end
	if not zTemplates:FindFirstChild(templateName) then return nil end
	local model = spawnZombieAtPosition(position, tonumber(round) or math.max(pressure, 4), { template = templateName })
	return model or nil
end

-- Spawn protection: zombies ignore a freshly spawned character for 6s
-- (checked in EnemyBrain's target selection) so a respawn can't be camped.
local SPAWN_SHIELD = 12
local function shieldCharacter(char)
	char:SetAttribute("SpawnShieldUntil", workspace:GetServerTimeNow() + SPAWN_SHIELD)
end
local function hookPlayer(plr)
	if plr.Character then shieldCharacter(plr.Character) end
	plr.CharacterAdded:Connect(shieldCharacter)
	plr.CharacterAdded:Connect(function() deployedSince[plr] = nil end) -- a new life starts the clock again
end
for _, plr in ipairs(Players:GetPlayers()) do hookPlayer(plr) end
Players.PlayerAdded:Connect(hookPlayer)

local function resetWard()
	for model in pairs(activeBrains) do activeBrains[model] = nil end
	for _, m in ipairs(enemiesFolder:GetChildren()) do m:Destroy() end
	aliveThisWave, alive.horde, alive.ambient = 0, 0, 0
	currentRound, threat, hordeActive, hordeNumber = 0, 0, false, 0
	hordeKills = {}
	pressure = 1
	workspace:SetAttribute("WardPressure", 1)
	workspace:SetAttribute("SurvivalRound", 0)
	workspace:SetAttribute("HordeActive", false)
	workspace:SetAttribute("Threat", 0)
	endlessEvent:FireAllClients("countdownStatus", "")
	print("[ZombieDirector] No survivors deployed - city cleared, waiting.")
end

local function runThreatDirector()
	ensureHordeType()
	local lastAmbient, lastRecycle, lastPublish = 0, 0, 0
	local active = false
	local isStudio = game:GetService("RunService"):IsStudio()
	while true do
		task.wait(0.5)
		-- Studio QA: workspace attribute QA_NoSpawns pauses ambient spawns and hordes
		if isStudio and workspace:GetAttribute("QA_NoSpawns") == true then continue end
		if workspace:GetAttribute("War_Kind") == "swarm" then pressure = 4 continue end
		local inGame = playersInGame()
		if inGame == 0 then
			if active then resetWard(); active = false end
			continue
		end
		local now = os.clock()
		if not active then
			active = true
			currentRound, threat = 1, 0
			wardLiveAt = now
			lastHordeEnd = now -- clean start so AIDirector CALM_LIMIT cannot fire a Frame-1 pressure horde
			workspace:SetAttribute("SurvivalRound", 1)
			print("[ZombieDirector] Survivors deployed - ward is live")
		end
		inWave = hordeActive
		pressure = workspace:GetAttribute("MatchMode") == "War" and 4 or wardPressure()

		-- Threat cools off once things go quiet.
		if not hordeActive and now - lastNoiseAt > 5 then
			threat = math.max(0, threat - THREAT_DECAY * 0.5)
		end

		-- Campaign: the chapter script (CampaignService) brings the hordes; the
		-- pressure clock stays off and the streets are a little thinner.
		local campaign = workspace:GetAttribute("MatchMode") == "Campaign"
		-- RE layer: keep shamblers around the survivors.
		local target = math.min(AMBIENT_MAX, AMBIENT_BASE + AMBIENT_PER_PLAYER * (inGame - 1))
		if campaign then target = math.floor(target * 0.7) end
		local war = workspace:GetAttribute("MatchMode") == "War"
		if war then target = 12 end
		target = Director.ambientTarget(target, AMBIENT_MAX) -- fewer in Relax, scaled by the squad's condition
		if alive.ambient < target and aliveThisWave < MAX_CONCURRENT and now - lastAmbient > 0.9 then
			lastAmbient = now
			local roots = deployedRoots()
			if #roots > 0 then
				local around = roots[math.random(#roots)]
				local p = pointNear(around.Position, AMBIENT_MIN_R, AMBIENT_MAX_R, roots)
				if p then
					local model, brain = spawnZombieAtPosition(p + Vector3.new(0, 3, 0), pressure)
					-- Some roamers have "heard something" where the survivor is: they
					-- wander in and get spotted, so the street is never empty for long.
					-- (not in a life's first 20s: a fresh arrival gets a look around first)
					local freshUntil = (around.Parent and around.Parent:GetAttribute("SpawnShieldUntil") or 0) + 14
					if brain and math.random() < Director.drawnShare(AMBIENT_DRAWN) and workspace:GetServerTimeNow() > freshUntil then
						pcall(function()
							brain.lastKnownPosition = around.Position
							brain.patrolDestination = nil
							brain:setState("Investigate")
						end)
					end
				end
			end
		end

		-- Recycle shamblers that nobody is anywhere near.
		if now - lastRecycle > 5 then
			lastRecycle = now
			local roots = deployedRoots()
			if #roots > 0 then
				for model in pairs(activeBrains) do
					local r = model.Parent and model:GetAttribute("Horde") ~= true and model.PrimaryPart
					if r then
						local near = false
						for _, root in ipairs(roots) do
							if (root.Position - r.Position).Magnitude < 300 then near = true; break end
						end
						if not near then model:Destroy() end
					end
				end
			end
		end

		-- WWZ layer: horde lifecycle.
		if hordeActive then
			if (alive.horde <= 2 and now - hordeStarted > 15) or now - hordeStarted > HORDE_TIMEOUT then
				hordeActive, lastHordeEnd, threat = false, now, 15
				-- The horde moves on: stragglers far from everyone leave, the rest
				-- stop homing and fall back to normal sight/hearing.
				local roots, moved, stayed = deployedRoots(), 0, 0
				for model in pairs(activeBrains) do
					if model.Parent and model:GetAttribute("Horde") == true then
						local r, near = model.PrimaryPart, false
						for _, root in ipairs(roots) do
							if r and (root.Position - r.Position).Magnitude < 90 then near = true; break end
						end
						if near then model:SetAttribute("Horde", false); stayed += 1 else model:Destroy(); moved += 1 end
					end
				end
				if moved + stayed > 0 then print(("[ZombieDirector] Horde leftovers: %d moved on, %d stay and roam"):format(moved, stayed)) end
				currentRound += 1
				workspace:SetAttribute("SurvivalRound", currentRound) -- loot refills
				workspace:SetAttribute("HordeActive", false)
				print(("[ZombieDirector] Horde #%d over - round %d"):format(hordeNumber, currentRound))
				-- Payoff: a bonus and a report card for everyone still standing.
				local squadKills = 0
				for _, k in pairs(hordeKills) do squadKills += k end
				for _, plr in ipairs(Players:GetPlayers()) do
					local c = plr.Character
					local h = c and c:FindFirstChildOfClass("Humanoid")
					if not war and plr:GetAttribute("InGame") == true and h and h.Health > 0 then
						local kills = hordeKills[plr] or 0
						local bonus = ROUND_BONUS_BASE + ROUND_BONUS_PRESSURE * pressure + ROUND_BONUS_KILL * kills
						addYenHook:Fire(plr, bonus)
						hordeReport:FireClient(plr, { round = currentRound, horde = hordeNumber, size = hordeSize,
							kills = kills, squadKills = squadKills, bonus = bonus, pressure = pressure })
					end
				end
				hordeKills = {}
			end
		elseif war then
			if now - lastHordeEnd > 120 and now - wardLiveAt > 60 then startHorde(nil, 12, "pressure") end
		elseif now - lastHordeEnd > (war and 100 or HORDE_COOLDOWN) and (threat >= THREAT_MAX or (not campaign and (now - wardLiveAt >= INITIAL_GRACE) and Director.pressureHordeReady(now - lastHordeEnd, pressureHordeGap(pressure)))) then
			local loud = threat >= THREAT_MAX
			local size = math.min(war and 16 or HORDE_CAP, HORDE_BASE + HORDE_PER_PLAYER * inGame + 2 * pressure)
			if not loud then size = math.floor(size * 0.7 * Director.hordeScale()) end
			startHorde(loud and lastNoisePos or nil, size, loud and "noise" or "pressure")
		end

		if now - lastPublish >= 0.5 then
			lastPublish = now
			workspace:SetAttribute("Threat", math.floor(threat + 0.5))
			if workspace:GetAttribute("WardPressure") ~= pressure then workspace:SetAttribute("WardPressure", pressure) end
		end
	end
end

--------------------------------------------------------------------------
-- Per-frame AI update loop -------------------------------------------------
--------------------------------------------------------------------------

local updateCounters = {}

-- Extraction calls a horde (ExtractionService -> GameHooks.SpawnHorde):
-- spawn `count` zombies in a ring 40-60 studs around `position`.
do
	local hooks = game:GetService("ServerStorage"):WaitForChild("GameHooks", 10)
	local spawnHorde = hooks and hooks:FindFirstChild("SpawnHorde")
	if spawnHorde then
		local rayParams = RaycastParams.new()
		rayParams.RespectCanCollide = true
		rayParams.FilterType = Enum.RaycastFilterType.Exclude
		-- Calling an extraction is the loudest thing you can do: it always
		-- brings a WWZ horde (ignores the cooldown), twice the requested size.
		spawnHorde.Event:Connect(function(position, count)
			if typeof(position) ~= "Vector3" then return end
			local size = math.min(HORDE_CAP, (tonumber(count) or 6) * 2 + 3 * playersInGame())
			startHorde(position, size, "extraction")
		end)
	end
	-- One specific anomaly at a spot (HarvestService: an undrained body rising
	-- again as a Yomigaeri). rise = play the get-up clip as it spawns.
	if hooks then
		local spawnAnomaly = hooks:FindFirstChild("SpawnAnomaly")
		if not spawnAnomaly then
			spawnAnomaly = Instance.new("BindableEvent")
			spawnAnomaly.Name = "SpawnAnomaly"
			spawnAnomaly.Parent = hooks
		end
		spawnAnomaly.Event:Connect(function(cf, templateName, typeName, rise)
			if typeof(cf) ~= "CFrame" or type(templateName) ~= "string" or not zTemplates:FindFirstChild(templateName) then return end
			local model, brain = spawnZombieAtPosition(cf.Position, pressure, { template = templateName, type = typeName })
			if model then
				local look = cf.LookVector * Vector3.new(1, 0, 1)
				if look.Magnitude > 0.1 then model:PivotTo(CFrame.lookAt(model:GetPivot().Position, model:GetPivot().Position + look)) end
				if rise and brain then
					if brain.rise then brain:rise() elseif brain.animator then brain.animator:playAction("getUp") end
				end
			end
		end)
	end
end

local FALL_LIMIT_Y = workspace.FallenPartsDestroyHeight + 10

RunService.Heartbeat:Connect(function(dt)
	for model, brain in pairs(activeBrains) do
		if not model.Parent or model:GetAttribute("AIState") == "Dead" then
			activeBrains[model] = nil
			updateCounters[model] = nil
		else
			local root = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
			if not root or root.Position.Y < FALL_LIMIT_Y then
				-- Fell out of the map (or lost its root): remove it so the wave can end.
				activeBrains[model] = nil
				updateCounters[model] = nil
				model:Destroy()
				continue
			end
			updateCounters[model] = (updateCounters[model] or 0) + 1
			if updateCounters[model] >= 3 then
				updateCounters[model] = 0
				if model:GetAttribute("Climb") then continue end -- on a wall: SwarmMode moves it
				local ok, err = pcall(function() brain:update(dt) end)
				if not ok then
					-- A zombie whose AI errors would otherwise stand frozen and still
					-- count as alive, blocking the wave. Remove it instead.
					warn(("[ZombieRoundDirector] AI error on %s, removing it: %s"):format(model.Name, tostring(err)))
					activeBrains[model] = nil
					updateCounters[model] = nil
					model:Destroy()
				end
			end
		end
	end
end)

--------------------------------------------------------------------------
-- Manual zombie spawn (button-triggered) ---------------------------------
--------------------------------------------------------------------------

local SPAWN_COOLDOWN = 3      -- seconds between button-triggered spawns
local lastManualSpawn = 0

local function spawnZombieNearPlayerSpawn(player)
	local now = os.clock()
	if now - lastManualSpawn < SPAWN_COOLDOWN then return end
	lastManualSpawn = now

	-- Find a position near the player spawn area (MainSpawn).
	local spawnPos = nil
	local mainSpawn = workspace:FindFirstChild("MainSpawn")
	if mainSpawn then
		local angle = math.random() * 2 * math.pi
		local dist = 15 + math.random() * 15
		spawnPos = mainSpawn.Position + Vector3.new(math.cos(angle) * dist, 0, math.sin(angle) * dist)
	else
		-- Fallback: spawn near the requesting player
		local char = player and player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hrp then
			local angle = math.random() * 2 * math.pi
			local dist = 20 + math.random() * 10
			spawnPos = hrp.Position + Vector3.new(math.cos(angle) * dist, 0, math.sin(angle) * dist)
		end
	end

	if spawnPos then
		local spawnRound = math.max(currentRound, 1)
		spawnZombieAtPosition(spawnPos, spawnRound)
		print("[ZombieRoundDirector] Manual zombie spawned near player spawn by " .. (player and player.Name or "unknown"))
	end
end

-- Handle the physical ProximityPrompt button in the map
local function setupPhysicalButton()
	local buttonModel = workspace:FindFirstChild("ZombieSpawnButton")
	if not buttonModel then return end
	local buttonTop = buttonModel:FindFirstChild("ButtonTop")
	if not buttonTop then return end
	local prompt = buttonTop:FindFirstChildOfClass("ProximityPrompt")
	if not prompt then return end

	prompt.Triggered:Connect(function(player)
		spawnZombieNearPlayerSpawn(player)
	end)
	print("[ZombieRoundDirector] Physical zombie spawn button connected.")
end

setupPhysicalButton()

setupAnimations()
task.spawn(runThreatDirector)

print("[ZombieRoundDirector] Active.")

-- (war 1) Dec 25 2026

-- (war steady) Dec 25 2026

-- (war report) Dec 25 2026

-- (blocks 1) Jan 2 2027

-- (swarm 1) Jan 2 2027
