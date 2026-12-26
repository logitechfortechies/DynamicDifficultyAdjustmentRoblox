--!nocheck
-- HighwayDirector (ServerScriptService/HighwayDirector.server.lua)
-- Master pacing, Day/Dusk/Nightfall (Hyakki Yagyo) cycle, POI lurkers, Blood Moon moving chases,
-- Milestone Boss Roadblocks (20/40/60/80 km Barrier Zero Siege), and Signal 121.5 Dashboard Radio
-- for TOKOYO DEATH HIGHWAY (常世死道).
--
-- Fully compatible with Opus's Dec 21 R6 Hostiles & EnemyBrain AI via GameHooks.SpawnAnomaly!

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage     = game:GetService("ServerStorage")
local Lighting          = game:GetService("Lighting")
local TweenService      = game:GetService("TweenService")
local RunService        = game:GetService("RunService")

local HG      = ReplicatedStorage:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local PlaceConfig = require(Modules:WaitForChild("PlaceConfig"))
if PlaceConfig.matchMode() ~= "Endless" and workspace:GetAttribute("PlaceMode") ~= "Endless" then
	return
end

local Cfg     = require(Modules:WaitForChild("HighwayConfig"))
local LoopMod = require(Modules:WaitForChild("HighwayLoop"))
local LOOP = LoopMod.on()
local Remotes = HG:WaitForChild("Remotes")
local gameHint = Remotes:FindFirstChild("GameHint")
local overseerRem = Remotes:FindFirstChild("OverseerBroadcast")

local hooks = ServerStorage:WaitForChild("GameHooks")
local onChunkSpawned    = hooks:WaitForChild("HighwayChunkSpawned")
local onWaystationBuilt = hooks:WaitForChild("HighwayWaystationBuilt")
local onReorigin        = hooks:WaitForChild("HighwayReorigin")
local convoyApi         = hooks:WaitForChild("ConvoyServiceAPI")

local rng = Random.new(os.time() % 99999)

local function hintAll(text, kind)
	if not gameHint then return end
	for _, p in ipairs(Players:GetPlayers()) do
		gameHint:FireClient(p, text, kind or "info")
	end
end

local function radioSignal1215(line, tone)
	if overseerRem then
		overseerRem:FireAllClients({
			speaker = "SIGNAL 121.5 · DASHBOARD",
			text = line,
			tone = tone or "ominous",
			duration = 6.5,
		})
	else
		hintAll(line, tone == "urgent" and "locked" or "info")
	end
end

local function spawnBiomeHostile(pos, biome, isAggressive)
	local spawnHook = hooks:FindFirstChild("SpawnAnomaly")
	if not spawnHook then return end
	local chosen = Cfg.pickWeighted(rng, biome.hostiles)
	if not chosen then return end
	spawnHook:Fire(CFrame.new(pos + Vector3.new(0, 3, 0)), chosen.tpl, chosen.typ, isAggressive == true)
end

---------------------------------------------------------------------------
-- 1. POI Lurk Spawns (Biome-Weighted Dec 21 R6 Hostiles!)
---------------------------------------------------------------------------
task.spawn(function()
	local sh = hooks:WaitForChild("SpawnAnomaly", 20)
	if not sh then return end
	task.wait(0.8)
	local chunks = workspace:FindFirstChild("HighwayChunks")
	if not chunks then return end
	for _, ch in ipairs(chunks:GetChildren()) do
		local idx = tonumber(ch:GetAttribute("ChunkIndex")) or 0
		if idx > 0 and ch:GetAttribute("LurkersPopulated") ~= true then
			ch:SetAttribute("LurkersPopulated", true)
			local biome = Cfg.getBiome((idx * Cfg.CHUNK_LEN) / Cfg.STUDS_PER_KM)
			for _, d in ipairs(ch:GetDescendants()) do
				if d:IsA("BasePart") and d.Name == "ZombieSpawn" then
					local j = d:GetAttribute("Indoors") and 2.5 or 6
					local jitter = Vector3.new(rng:NextNumber(-j, j), 0, rng:NextNumber(-j, j))
					spawnBiomeHostile(d.Position + jitter, biome, false)
				end
			end
		end
	end
end)

onChunkSpawned.Event:Connect(function(chunk, idx, approxKm, biome, poiAnchors)
	if idx == 0 then return end
	if not hooks:FindFirstChild("SpawnAnomaly") then return end
	if chunk then chunk:SetAttribute("LurkersPopulated", true) end

	-- Scale POI lurkers cleanly across the 360 km route while respecting global cap
	local enemiesF = workspace:FindFirstChild("Enemies")
	local activeCount = enemiesF and #enemiesF:GetChildren() or 0
	local countPerAnchor = (approxKm >= 150) and 3 or ((approxKm >= 40) and 2 or 1)
	-- (Dec 24) they are only raised when somebody is close: 1200 studs away the director took them off the map again
	if poiAnchors and #poiAnchors > 0 then
		task.spawn(function()
			local z = -(idx * Cfg.CHUNK_LEN)
			local close = false
			while chunk and chunk.Parent and not close do
				for _, p in ipairs(Players:GetPlayers()) do
					local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
					if r and math.abs(r.Position.Z - z) < 260 then close = true end
				end
				task.wait(0.4)
			end
			if not (chunk and chunk.Parent) or (enemiesF and #enemiesF:GetChildren() > 38) then return end
			for _, anchor in ipairs(poiAnchors) do
				if anchor.Parent then
					for _ = 1, countPerAnchor do
						local j = anchor:GetAttribute("Indoors") and 2.5 or 7
						spawnBiomeHostile(anchor.Position + Vector3.new(rng:NextNumber(-j, j), 0, rng:NextNumber(-j, j)), biome, false)
					end
				end
			end
		end)
	end
	if false then
		for _, anchor in ipairs(poiAnchors) do
			for _ = 1, countPerAnchor do
				local j = anchor:GetAttribute("Indoors") and 2.5 or 7
				local jitter = Vector3.new(rng:NextNumber(-j, j), 0, rng:NextNumber(-j, j))
				spawnBiomeHostile(anchor.Position + jitter, biome, false)
			end
		end
	end

	-- Dynamic 360 km Highway Roadside Events (every 4th chunk starting at chunk 3!)
	if idx >= 3 and idx % 4 == 3 and not LOOP then
		local zMid = -(idx * Cfg.CHUNK_LEN) - Cfg.CHUNK_LEN * 0.5
		if idx % 8 == 3 then
			-- Event A: SDF Relief Supply Drop on expressway shoulder
			local spawnCargo = _G.TLN_SpawnHighwayCargo
			if spawnCargo then
				local side = (idx % 2 == 0) and 1 or -1
				local sx = side * (Cfg.ROAD_WIDTH * 0.5 + 8)
				spawnCargo("GasCan", Vector3.new(sx, Cfg.GROUND_Y, zMid))
				spawnCargo(approxKm >= 60 and "SpiritFuelCan" or "RepairKit", Vector3.new(sx, Cfg.GROUND_Y, zMid - 4))
				if approxKm >= 20 then
					spawnCargo("ShrineRelic", Vector3.new(sx, Cfg.GROUND_Y, zMid + 4))
				end
				radioSignal1215("The army dropped a crate up ahead, by the side of the road.", "info")
			end
		elseif activeCount < 28 then
			-- Event B: Highway Ambush Pack blocking the expressway lanes!
			local packSize = math.clamp(3 + math.floor(approxKm / 60), 3, 7)
			for k = 1, packSize do
				local ax = rng:NextNumber(-18, 18)
				local az = zMid + rng:NextNumber(-24, 24)
				spawnBiomeHostile(Vector3.new(ax, Cfg.GROUND_Y, az), biome, true)
			end
			radioSignal1215("They are on the road ahead. Use the roof gun, or drive through.", "urgent")
		end
	end
end)

---------------------------------------------------------------------------
-- 2. Milestone Boss Roadblocks (Every 20 km -> 360 km TOKOYO BAY BARRIER ZERO!)
---------------------------------------------------------------------------
local function runBarrierZeroSiege(centerPos, km)
	workspace:SetAttribute("Highway_BarrierZeroActive", true)
	workspace:SetAttribute("Highway_BossLock", true)
	radioSignal1215("The bridge is up. It needs two minutes. Hold it.", "urgent")
	hintAll("The Tokoyo bridge. Hold it for 2 minutes.", "locked")

	local biome = Cfg.getBiome(km)
	local spawnBoss = hooks:FindFirstChild("SpawnBoss")
	if spawnBoss then
		pcall(function() spawnBoss:Fire("Shogun", centerPos + Vector3.new(-14, 4, 82)) end)
		task.delay(45, function()
			if workspace:GetAttribute("Highway_BarrierZeroActive") == true then
				pcall(function() spawnBoss:Fire("Tengu", centerPos + Vector3.new(14, 6, 86)) end)
			end
		end)
	end

	-- Automatic dramatic RAIJIN 1-1 Close Air Support gunship run mid-siege!
	task.delay(62, function()
		if workspace:GetAttribute("Highway_BarrierZeroActive") == true and _G.TLN_CallGunship then
			radioSignal1215("The gunship is overhead. Stay off the bridge.", "info")
			pcall(_G.TLN_CallGunship, centerPos + Vector3.new(0, 0, 82), "Barrier Zero CAS", { highwayStrike = true, nearest = true })
		end
	end)

	local endsAt = workspace:GetServerTimeNow() + 120
	workspace:SetAttribute("Highway_SiegeEndsAt", endsAt)
	while workspace:GetServerTimeNow() < endsAt do
		for _ = 1, 3 do
			local off = Vector3.new(rng:NextNumber(-26, 26), 0, rng:NextNumber(72, 115))
			spawnBiomeHostile(centerPos + off, biome, true)
		end
		task.wait(10)
	end

	workspace:SetAttribute("Highway_BarrierZeroActive", false)
	workspace:SetAttribute("Highway_BossLock", false)

	-- Award 360 km expedition completion bonus!
	local addHook = hooks:FindFirstChild("AddYen")
	for _, p in ipairs(Players:GetPlayers()) do
		local prev = tonumber(p:GetAttribute("BestHighwayKm")) or 0
		if km > prev then p:SetAttribute("BestHighwayKm", km) end
		if addHook and addHook:IsA("BindableEvent") then pcall(function() addHook:Fire(p, 5000) end) end
	end

	radioSignal1215("You made it to Tokoyo. The road does not end here.", "info")
	hintAll("The bridge is yours. +¥5,000. Fly home, or keep driving.", "info")
end

onWaystationBuilt.Event:Connect(function(_wsModel, targetKm, centerPos)
	if targetKm == Cfg.BARRIER_ZERO_KM then
		task.spawn(runBarrierZeroSiege, centerPos, targetKm)
		return
	end

	-- Every 20 km milestone spawns a Roadblock Boss scaled to the biome (Shogun / Tengu / Dual Eclipse!)
	if targetKm >= 20 and targetKm % 20 == 0 then
		local biome = Cfg.getBiome(math.max(0, targetKm - 1))
		local bossSpec = biome and biome.bossAtEnd or ((targetKm % 40 == 0) and "Tengu" or "Shogun")
		local spawnBoss = hooks:FindFirstChild("SpawnBoss")
		workspace:SetAttribute("Highway_BossLock", true)

		if bossSpec == "DualEclipse" then
			radioSignal1215(("%d km. Two of them are standing on the road."):format(targetKm), "urgent")
			if spawnBoss then
				pcall(function() spawnBoss:Fire("Shogun", centerPos + Vector3.new(-14, 4, 82)) end)
				task.delay(10, function()
					if workspace:GetAttribute("Highway_BossLock") == true then
						pcall(function() spawnBoss:Fire("Tengu", centerPos + Vector3.new(14, 6, 86)) end)
					end
				end)
			end
		else
			local bossKey = (bossSpec == "Tengu") and "Tengu" or "Shogun"
			radioSignal1215(("%d km. %s is standing at the gate."):format(
				targetKm, bossKey == "Shogun" and "The Oni" or "The Tengu"), "urgent")
			if spawnBoss then
				pcall(function() spawnBoss:Fire(bossKey, centerPos + Vector3.new(0, 4, 80)) end)
			end
		end

		task.spawn(function()
			task.wait(4)
			local t0 = os.clock()
			while workspace:GetAttribute("Highway_BossLock") == true do
				local active = (workspace:GetAttribute("WardBossActive") == true) or (tostring(workspace:GetAttribute("ActiveBoss") or "") ~= "")
				if (not active) and os.clock() - t0 > 8 then
					break
				end
				task.wait(1.5)
			end
			workspace:SetAttribute("Highway_BossLock", false)
			hintAll(("The boss at %d km is dead. Open the gate."):format(targetKm), "info")
		end)
	else
		workspace:SetAttribute("Highway_BossLock", false)
	end
end)

onReorigin.Event:Connect(function(newKm, legIdx, biome)
	radioSignal1215(("Cleared %d km. Entering %s (%s). Keep the engine fed."):format(newKm, biome.name, biome.jp), "info")
end)

---------------------------------------------------------------------------
-- 3. Day / Dusk / Nightfall (Hyakki Yagyo) & Blood Moon Highway Cycle
---------------------------------------------------------------------------
local phase = "Day" -- "Day" | "Dusk" | "Night" | "BloodMoon"
local phaseTimer = Cfg.CYCLE.DayDurationSec
local chaseSpawnCooldown = 0

local function applyAtmosphere(targetPhase, biome)
	local clock, bright, amb, fogCol, fogEnd
	if targetPhase == "Day" then
		clock, bright = 16.4, 1.85
		amb = Color3.fromRGB(82, 86, 98)
		fogCol, fogEnd = biome.fogColor, biome.fogEnd
	elseif targetPhase == "Dusk" then
		clock, bright = 17.7, 1.75
		amb = Color3.fromRGB(128, 98, 88)
		fogCol, fogEnd = Color3.fromRGB(88, 52, 46), biome.fogEnd * 0.85
	elseif targetPhase == "BloodMoon" then
		clock, bright = 0.25, 1.05
		amb = Color3.fromRGB(112, 56, 54)
		fogCol, fogEnd = Color3.fromRGB(68, 18, 22), 210
	else -- Night (Hyakki Yagyo)
		clock, bright = 0.65, 1.6
		amb = Color3.fromRGB(74, 84, 108)
		fogCol, fogEnd = Color3.fromRGB(22, 28, 42), 260
	end

	TweenService:Create(Lighting, TweenInfo.new(8, Enum.EasingStyle.Sine), {
		ClockTime = clock,
		Brightness = bright,
		OutdoorAmbient = amb,
		FogColor = fogCol,
		FogEnd = fogEnd,
	}):Play()

	workspace:SetAttribute("Highway_TimePhase", targetPhase)
	workspace:SetAttribute("Highway_PursuitActive", targetPhase == "Night" or targetPhase == "BloodMoon")
end

workspace:SetAttribute("Highway_TimePhase", "Day")
workspace:SetAttribute("Highway_PursuitActive", false)
workspace:SetAttribute("Highway_BarrierZeroActive", false)

-- (the time loop) every loop has its own hour
local function loopHour()
	local lay = LoopMod.layout(LoopMod.current())
	phase = lay.phase
	phaseTimer = lay.cycle and ({ Day = Cfg.CYCLE.DayDurationSec, Dusk = Cfg.CYCLE.DuskWarningSec, Night = Cfg.CYCLE.NightDurationSec })[phase] or lay.next and lay.after or 1e6
	applyAtmosphere(phase, Cfg.getBiome(lay.km))
end
if LOOP then
	task.defer(loopHour)
	task.spawn(function() hooks:WaitForChild("HighwayLoopStart", 60).Event:Connect(loopHour) end)
end

RunService.Heartbeat:Connect(function(dt)
	local km = tonumber(workspace:GetAttribute("Highway_CurrentKm")) or 0
	local leg = math.floor(km / Cfg.WAYSTATION_KM)
	local biome = Cfg.getBiome(km)
	workspace:SetAttribute("Highway_BiomeName", biome.name)
	workspace:SetAttribute("Highway_BiomeJP", biome.jp)

	if workspace:GetAttribute("Truck_Need") == nil then phaseTimer -= dt end -- the day waits until the truck is together
	workspace:SetAttribute("Highway_PhaseTimeLeft", math.max(0, math.floor(phaseTimer)))

	if LOOP and phaseTimer <= 0 and not LoopMod.layout(LoopMod.current()).cycle then
		phase, phaseTimer = LoopMod.layout(LoopMod.current()).next or phase, 1e6
		applyAtmosphere(phase, biome)
		radioSignal1215("It is getting dark. They will hunt the truck now.", "urgent")
	elseif phaseTimer <= 0 then
		if phase == "Day" then
			phase = "Dusk"
			phaseTimer = Cfg.CYCLE.DuskWarningSec
			applyAtmosphere(phase, biome)
			radioSignal1215("It is getting dark. Load the roof gun or find a rest stop.", "info")
		elseif phase == "Dusk" then
			local isBlood = (leg > 0 and leg % Cfg.CYCLE.BloodMoonEveryLeg == 0) or (km >= 270)
			phase = isBlood and "BloodMoon" or "Night"
			phaseTimer = Cfg.CYCLE.NightDurationSec
			applyAtmosphere(phase, biome)
			if isBlood then
				radioSignal1215("The moon is red. Do not stop.", "urgent")
				hintAll("Blood moon. Keep driving, and get someone on the roof gun.", "locked")
			else
				radioSignal1215("Nightfall. The expressway belongs to them until dawn.", "urgent")
				hintAll("Night. They are hunting the truck now.", "locked")
			end
		else
			phase = "Day"
			phaseTimer = Cfg.CYCLE.DayDurationSec
			applyAtmosphere(phase, biome)
			hintAll("Sunrise. They are slowing down. A good time to search.", "info")
		end
	end

	-- Nightfall / Blood Moon Moving Convoy Pursuit Spawner (respects Waystation safe zone!)
	if (phase == "Night" or phase == "BloodMoon") and workspace:GetAttribute("Highway_InWaystation") ~= true and not (LOOP and ((tonumber(workspace:GetAttribute("Loop_Left")) or 1) < 0.35 or workspace:GetAttribute("Loop_Busy"))) then
		chaseSpawnCooldown -= dt
		if chaseSpawnCooldown <= 0 then
			chaseSpawnCooldown = ((phase == "BloodMoon") and 5.5 or 8.0) * (LOOP and string.find(workspace:GetAttribute("Loop_Helped") or "", "shrine") and 1.8 or 1)
			local enemies = workspace:FindFirstChild("Enemies")
			local activeCount = enemies and #enemies:GetChildren() or 0
			local cap = (phase == "BloodMoon") and 22 or 16
			if activeCount < cap then
				local hmv = convoyApi:Invoke("GetLead")
				local ch = hmv and (hmv:FindFirstChild("Chassis") or hmv.PrimaryPart)
				if ch then
					-- Spawn agile ambushers ahead & flanking both shoulders of the moving HMV!
					local side = rng:NextNumber() < 0.5 and -1 or 1
					local spawnPos = Vector3.new(side * rng:NextNumber(16, 28), Cfg.GROUND_Y, ch.Position.Z - rng:NextNumber(85, 135))
					spawnBiomeHostile(spawnPos, biome, true)
					if phase == "BloodMoon" then
						local flankPos = Vector3.new(-side * rng:NextNumber(16, 26), Cfg.GROUND_Y, ch.Position.Z - rng:NextNumber(70, 110))
						spawnBiomeHostile(flankPos, biome, true)
					end
				end
			end
		end
	end
end)

-- (loop 8) Dec 24 2026

-- (door 1) Dec 26 2026
