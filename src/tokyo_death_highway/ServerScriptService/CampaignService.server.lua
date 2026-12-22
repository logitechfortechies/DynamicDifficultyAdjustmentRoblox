if workspace:GetAttribute("MatchMode") == "Endless" or workspace:GetAttribute("PlaceMode") == "Endless" or game.PlaceId == 85800212472359 then return end
-- CampaignService (server) — Full 3-Chapter Episodic Story Campaign
--
-- Chapters:
--   CHAPTER 01 — LAST LIGHT               (8 steps · Boss: Kurogane no Oni · ¥12,000 + ¥8,000 first clear)
--   CHAPTER 02 — STORM OVER SAKURA PARK   (6 steps · Boss: Yomi no Daitengu · ¥18,000 + ¥12,000 first clear)
--   CHAPTER 03 — ECLIPSE OF SHIMOKAWA     (6 steps · Dual Boss Gauntlet · ¥30,000 + ¥20,000 first clear)
--
-- Every chapter opens with a Kestrel 2 Helicopter Insertion cinematic (HeliDeployClient),
-- dual-narrator story radio exchanges (Signal 121.5 vs Oracle Kagura + Kestrel 2),
-- dynamic chapter weather, custom 3D objective props, real R6 Raid Boss encounters (BossService),
-- and Kestrel 2 rooftop extraction at EvacLZ.

local RS = game:GetService("ReplicatedStorage")
local PlaceConfig = require(RS:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("PlaceConfig"))
if not PlaceConfig.isMatch() then return end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local hooks = ServerStorage:WaitForChild("GameHooks")
local Remotes = RS.HorrorGame:WaitForChild("Remotes")
local gameHint = Remotes:WaitForChild("GameHint")
local WardInfo = require(RS.HorrorGame.Modules:WaitForChild("WardInfo"))

local campaignEvent = Remotes:FindFirstChild("CampaignEvent") or Instance.new("RemoteEvent")
campaignEvent.Name = "CampaignEvent"
campaignEvent.Parent = Remotes

-- Wait for LobbyService to lock the server mode
do
	local t0 = os.clock()
	while workspace:GetAttribute(PlaceConfig.MODE_ATTRIBUTE) == nil and os.clock() - t0 < 10 do task.wait(0.1) end
end
if workspace:GetAttribute(PlaceConfig.MODE_ATTRIBUTE) ~= "Campaign" then
	workspace:SetAttribute("Campaign_Step", nil)
	return
end

-- Landmarks (verified walkable coordinates across Shimokawa Ward)
local districts = workspace:WaitForChild("WardDistricts", 30)
local hosh = districts and districts:FindFirstChild("Hoshizora")
local fieldPost = hosh and hosh:FindFirstChild("FieldPost")
local opsMap = fieldPost and fieldPost:FindFirstChild("OpsMap")
local generator = hosh and hosh:FindFirstChild("ArcadeGenerator", true)
local mori = districts and districts:FindFirstChild("MoriHouse", true)

local survivalSpawn = workspace:FindFirstChild("SurvivalSpawn") or workspace:FindFirstChild("MainSpawn")
local LZ_SPAWN      = survivalSpawn and survivalSpawn.Position or Vector3.new(-144, 3.1, -142)
local MORI_DOOR     = mori and (mori:GetPivot() * CFrame.new(4.5, 1, -5)).Position or Vector3.new(204.5, 4, 423)
local CHECKPOINT    = Vector3.new(64, 8, -241)
local BRIDGE        = Vector3.new(-340, 1, 279)
local CASTLE        = Vector3.new(-497, -27, 24)
local SAKURA_ALTAR  = Vector3.new(-183, 3.5, -50)
local KITAMACHI     = Vector3.new(95, 3.0, -45)
local MINAMIMACHI   = Vector3.new(60, 3.0, 145)
local SHRINE_WALK   = Vector3.new(-90, 3.5, 115)
local points        = workspace:WaitForChild("ExtractionPoints")

local props = Instance.new("Folder")
props.Name = "CampaignProps"
props.Parent = workspace

local currentChapter = 1
local totalSteps = 8
local step = 0
local run = 0
local activeBossModel, activeBossHum = nil, nil
local heliDeployedAt = 0
local currentHeliPayload = nil

local function now() return workspace:GetServerTimeNow() end

local function deployed()
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p:GetAttribute("InGame") == true then table.insert(list, p) end
	end
	return list
end

local function hintAll(text, kind)
	for _, p in ipairs(Players:GetPlayers()) do gameHint:FireClient(p, text, kind) end
end

local function narratorSpeak(opts)
	if type(_G.TLN_NarratorSpeak) == "function" then
		opts.force = true
		pcall(_G.TLN_NarratorSpeak, opts)
	else
		hintAll(tostring(opts.text or ""), opts.mood == "alert" and "locked" or "info")
	end
end

local function narratorExchange(lines)
	if type(_G.TLN_NarratorExchange) == "function" then
		for _, l in ipairs(lines) do l.force = true end
		pcall(_G.TLN_NarratorExchange, lines)
	elseif lines[1] then
		hintAll(tostring(lines[1].text or ""), "info")
	end
end

local function setWeather(cmd, bolt)
	if type(_G.TLN_AdminWeather) == "function" then
		pcall(_G.TLN_AdminWeather, cmd)
		if bolt then
			task.delay(1.2, function() pcall(_G.TLN_AdminWeather, "bolt") end)
		end
	end
end

local function publish(title, sub, target, timerEnd)
	workspace:SetAttribute("Campaign_Title", title or "")
	workspace:SetAttribute("Campaign_Sub", sub or "")
	workspace:SetAttribute("Campaign_Target", typeof(target) == "Vector3" and target or nil)
	workspace:SetAttribute("Campaign_TimerEnd", timerEnd or 0)
end

local function setStep(n)
	step = n
	workspace:SetAttribute("Campaign_Step", n)
end

local function groundAt(pos)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { workspace:FindFirstChild("Enemies") or props, props }
	params.RespectCanCollide = true
	local hit = workspace:Raycast(pos + Vector3.new(0, 8, 0), Vector3.new(0, -60, 0), params)
	return hit and hit.Position or pos
end

local function makePrompt(parent, action, object, hold, dist)
	local pr = Instance.new("ProximityPrompt")
	pr.Name = "CampaignPrompt"
	pr.ActionText = action
	pr.ObjectText = object
	pr.HoldDuration = hold or 1.5
	pr.MaxActivationDistance = dist or 11
	pr.RequiresLineOfSight = false
	pr.Style = Enum.ProximityPromptStyle.Default
	pr.Parent = parent
	return pr
end

local function marker(name, pos, color, size)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true; p.CanCollide = false; p.CanQuery = true
	p.Size = size or Vector3.new(1.5, 0.55, 2.2)
	p.Material = Enum.Material.Neon
	p.Color = color or Color3.fromRGB(255, 196, 70)
	p.CFrame = CFrame.new(pos + Vector3.new(0, (p.Size.Y / 2) + 0.06, 0))
	local light = Instance.new("PointLight")
	light.Color = p.Color; light.Range = 18; light.Brightness = 2.0; light.Parent = p
	p.Parent = props
	return p
end

-- Sculpted 3D Shrine Resonator Pedestal (Chapter 2)
local function buildResonatorProp(name, worldPos, color)
	local m = Instance.new("Model")
	m.Name = name
	local g = groundAt(worldPos)
	local base = Instance.new("Part")
	base.Name = "Base"
	base.Anchored = true; base.CanCollide = true
	base.Size = Vector3.new(3.2, 1.1, 3.2)
	base.Material = Enum.Material.Slate
	base.Color = Color3.fromRGB(48, 52, 58)
	base.CFrame = CFrame.new(g + Vector3.new(0, 0.55, 0))
	base.Parent = m

	local crystal = Instance.new("Part")
	crystal.Name = "Core"
	crystal.Anchored = true; crystal.CanCollide = false
	crystal.Size = Vector3.new(1.15, 2.6, 1.15)
	crystal.Material = Enum.Material.Neon
	crystal.Color = color or Color3.fromRGB(84, 232, 248)
	crystal.CFrame = CFrame.new(g + Vector3.new(0, 2.7, 0)) * CFrame.Angles(0, math.rad(45), 0)
	crystal.Parent = m

	local ring = Instance.new("Part")
	ring.Name = "Halo"
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true; ring.CanCollide = false
	ring.Size = Vector3.new(0.18, 4.2, 4.2)
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(238, 198, 108)
	ring.Transparency = 0.25
	ring.CFrame = CFrame.new(g + Vector3.new(0, 2.7, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = m

	local beam = Instance.new("Part")
	beam.Name = "SkyBeacon"
	beam.Shape = Enum.PartType.Cylinder
	beam.Anchored = true; beam.CanCollide = false; beam.CanQuery = false
	beam.Size = Vector3.new(75, 0.55, 0.55)
	beam.Material = Enum.Material.Neon
	beam.Color = crystal.Color
	beam.Transparency = 0.72
	beam.CFrame = CFrame.new(g + Vector3.new(0, 40, 0)) * CFrame.Angles(0, 0, math.rad(90))
	beam.Parent = m

	local pl = Instance.new("PointLight")
	pl.Color = crystal.Color; pl.Brightness = 3.2; pl.Range = 28; pl.Parent = crystal

	m.PrimaryPart = crystal
	m.Parent = props
	return m, crystal
end

-- Sculpted 3D Crimson Broadcast Hijack Relay Tower (Chapter 3)
local function buildRelayTower(name, worldPos)
	local m = Instance.new("Model")
	m.Name = name
	local g = groundAt(worldPos)

	local mast = Instance.new("Part")
	mast.Name = "Mast"
	mast.Anchored = true; mast.CanCollide = true
	mast.Size = Vector3.new(1.4, 14, 1.4)
	mast.Material = Enum.Material.CorrodedMetal
	mast.Color = Color3.fromRGB(40, 38, 44)
	mast.CFrame = CFrame.new(g + Vector3.new(0, 7, 0))
	mast.Parent = m

	local crt = Instance.new("Part")
	crt.Name = "RelayCore"
	crt.Anchored = true; crt.CanCollide = false
	crt.Size = Vector3.new(2.6, 2.2, 2.2)
	crt.Material = Enum.Material.Neon
	crt.Color = Color3.fromRGB(235, 36, 36)
	crt.CFrame = CFrame.new(g + Vector3.new(0, 3.2, 0))
	crt.Parent = m

	local dish = Instance.new("Part")
	dish.Name = "BeaconTop"
	dish.Shape = Enum.PartType.Ball
	dish.Anchored = true; dish.CanCollide = false
	dish.Size = Vector3.new(2.6, 2.6, 2.6)
	dish.Material = Enum.Material.Neon
	dish.Color = Color3.fromRGB(255, 52, 42)
	dish.CFrame = CFrame.new(g + Vector3.new(0, 14.8, 0))
	dish.Parent = m

	local beam = Instance.new("Part")
	beam.Name = "CrimsonBeam"
	beam.Shape = Enum.PartType.Cylinder
	beam.Anchored = true; beam.CanCollide = false; beam.CanQuery = false
	beam.Size = Vector3.new(95, 0.7, 0.7)
	beam.Material = Enum.Material.Neon
	beam.Color = Color3.fromRGB(255, 42, 38)
	beam.Transparency = 0.68
	beam.CFrame = CFrame.new(g + Vector3.new(0, 50, 0)) * CFrame.Angles(0, 0, math.rad(90))
	beam.Parent = m

	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(255, 48, 38); pl.Brightness = 3.8; pl.Range = 36; pl.Parent = crt

	m.PrimaryPart = crt
	m.Parent = props
	return m, crt
end

local function clearProps()
	for _, c in ipairs(props:GetChildren()) do c:Destroy() end
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("ProximityPrompt") and d.Name == "CampaignPrompt" then d:Destroy() end
		if d:IsA("PointLight") and d.Name == "CampaignPrompt" then d:Destroy() end
		if d:IsA("Sound") and d.Name == "CampaignPrompt" then d:Destroy() end
	end
end

local function horde(pos, count)
	if hooks:FindFirstChild("SpawnHorde") then
		hooks.SpawnHorde:Fire(pos, count)
	end
	if _G.ReportEnemyNoise then pcall(_G.ReportEnemyNoise, pos, 120) end
end

local function lockEvac(lock)
	for _, pt in ipairs(points:GetChildren()) do
		if lock then
			pt:SetAttribute("State", "Locked")
		elseif pt.Name == "EvacLZ" then
			pt:SetAttribute("State", "Ready")
		end
	end
end

local function waitWhileStep(n, seconds, myRun)
	local t0 = os.clock()
	while step == n and run == myRun and os.clock() - t0 < seconds do task.wait(0.25) end
	return step == n and run == myRun
end

local function near(pos, radius)
	for _, p in ipairs(deployed()) do
		local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if r and (r.Position - pos).Magnitude < radius then return p end
	end
end

local function genPos() return generator and generator.Position or Vector3.new(316, 6, -96) end

local function grantDropShield(p, dur)
	local ch = p.Character
	if not ch then return end
	local old = ch:FindFirstChild("HeliDropShield")
	if old then old:Destroy() end
	local ff = Instance.new("ForceField")
	ff.Name = "HeliDropShield"
	ff.Visible = false
	ff.Parent = ch
	task.delay(dur or 13, function()
		if ff and ff.Parent then ff:Destroy() end
	end)
end

-- Real Raid Boss Fight Runner (spawns Boss_KuroganeNoOni or Boss_YomiTengu via BossService!)
local function runRaidBossFight(myRun, stepNum, bossId, spawnPos, hpMult, bannerName)
	local dead = false
	local bModel, bHum = nil, nil

	local function doSpawn()
		if type(_G.TLN_SpawnCampaignBoss) == "function" then
			local ok, _name, bm, bh = _G.TLN_SpawnCampaignBoss(bossId, groundAt(spawnPos), { hpMult = hpMult or 1.0 })
			if ok and bm and bh then
				bModel, bHum = bm, bh
				activeBossModel, activeBossHum = bm, bh
				bh.Died:Once(function() dead = true end)
				return true
			end
		end
		-- Graceful fallback if BossService wasn't initialized yet
		local spawnAnomaly = hooks:FindFirstChild("SpawnAnomaly")
		if spawnAnomaly then
			local added
			local conn = workspace.Enemies.ChildAdded:Connect(function(m) added = m end)
			spawnAnomaly:Fire(CFrame.new(groundAt(spawnPos) + Vector3.new(0, 3, 0)), "Anom_Brute", "Tank", true)
			local t0 = os.clock()
			while not added and os.clock() - t0 < 3 do task.wait(0.1) end
			conn:Disconnect()
			if added then
				local h = added:FindFirstChildOfClass("Humanoid")
				if h then
					task.wait(0.2)
					h.MaxHealth = math.floor(h.MaxHealth * 4)
					h.Health = h.MaxHealth
					h.Died:Once(function() dead = true end)
					bModel, bHum = added, h
					activeBossModel, activeBossHum = added, h
					return true
				end
			end
		end
		return false
	end

	workspace:SetAttribute("Campaign_Boss", bannerName)
	workspace:SetAttribute("Campaign_BossHP", 1)
	doSpawn()

	while step == stepNum and run == myRun do
		task.wait(0.3)
		if dead then break end
		if bModel and bModel.Parent and bHum and bHum.Parent then
			local frac = math.clamp(bHum.Health / math.max(1, bHum.MaxHealth), 0, 1)
			workspace:SetAttribute("Campaign_BossHP", frac)
			if bHum.Health <= 0 then break end
		else
			task.wait(3)
			if step == stepNum and run == myRun and not dead then doSpawn() end
		end
	end

	workspace:SetAttribute("Campaign_BossHP", 0)
	workspace:SetAttribute("Campaign_Boss", "")
	activeBossModel, activeBossHum = nil, nil
	return step == stepNum and run == myRun
end

local function openEvacStep(myRun, stepNum, subLine, radioLines)
	setStep(stepNum)
	workspace:SetAttribute("WardScreenMode", nil)
	lockEvac(false)
	local lz = points:FindFirstChild("EvacLZ")
	local lzPos = lz and (lz.PrimaryPart or lz:FindFirstChildWhichIsA("BasePart")).Position or Vector3.new(33, 66.9, -255)
	publish("EVAC INBOUND", subLine, lzPos, 0)
	if radioLines then narratorExchange(radioLines) end
	task.delay(22, function()
		if step == stepNum and run == myRun then
			horde(lzPos + Vector3.new(-35, -60, 40), 3)
		end
	end)
end

---------------------------------------------------------------------------
-- CHAPTER 01 — LAST LIGHT (8 Steps · Kurogane no Oni)
---------------------------------------------------------------------------
local ch1Steps = {}

ch1Steps[8] = function(myRun)
	openEvacStep(myRun, 8,
		"Kestrel 2 is circling north-east. Reach the rooftop EVAC LZ and pop the extraction flare.",
		{
			{ source = "air", callsign = "KESTREL 2", banner = "KESTREL 2 · EVAC FLIGHT", jp = "航空支援", mood = "air",
				text = "Kestrel Two inbound to Shimokawa General helipad! Light the EVAC flare when your squad is clear!" },
			{ narr = "oracle", banner = "88.8 · ORACLE KAGURA", mood = "blessing", delay = 4.5,
				text = "The cursed Shogun rests once more. Make haste to the rooftop — the Sanctuary awaits." },
		})
end

ch1Steps[7] = function(myRun)
	setStep(7)
	publish("SHIMOKAWA CASTLE", "Kegare surges from the Cursed Well. Vanquish KUROGANE NO ONI.", CASTLE, 0)
	while step == 7 and run == myRun and not near(CASTLE, 82) do task.wait(0.4) end
	if step ~= 7 or run ~= myRun then return end
	narratorExchange({
		{ narr = "overseer", banner = "121.5 · MAIN EVENT", mood = "alert", showDrone = true,
			text = "Ladies and gentlemen, the star of Shimokawa-jo! Meet Kurogane no Oni — try pressing F before he cleaves you!" },
		{ narr = "oracle", banner = "88.8 · ORACLE KAGURA", mood = "oracle", delay = 4.6,
			text = "Hold firm! Parry his heavy odachi swing to stagger him, and stay outside the crimson slam ring!" },
	})
	if not runRaidBossFight(myRun, 7, "Shogun", CASTLE, 0.95, "KUROGANE NO ONI") then return end
	task.wait(2.8)
	if step == 7 and run == myRun then ch1Steps[8](myRun) end
end

ch1Steps[6] = function(myRun)
	setStep(6)
	publish("CROSS THE OLD BRIDGE", "Cross the west span into Old Town. Shimokawa Castle waits on the far bank.", BRIDGE, 0)
	while step == 6 and run == myRun and not near(BRIDGE, 48) do task.wait(0.4) end
	if step ~= 6 or run ~= myRun then return end
	narratorSpeak({ narr = "overseer", banner = "121.5 · BRIDGE AMBUSH", mood = "amused",
		text = "Oh look — both riverbanks came out to greet you! Sprint across or stay for dinner!" })
	horde(BRIDGE + Vector3.new(-85, 0, 0), 4)
	horde(BRIDGE + Vector3.new(85, 0, 0), 3)
	task.wait(3.5)
	if step == 6 and run == myRun then ch1Steps[7](myRun) end
end

ch1Steps[5] = function(myRun)
	setStep(5)
	publish("OPEN THE QUARANTINE WING", "Use Dr. Mori's key at Shimokawa General Hospital checkpoint.", CHECKPOINT, 0)
	local m = marker("QuarantineDoor", groundAt(CHECKPOINT + Vector3.new(6, 0, 0)), Color3.fromRGB(230, 60, 50), Vector3.new(2, 0.5, 2))
	local pr = makePrompt(m, "Unlock", "Quarantine Wing (Dr. Mori's Key)", 2.5, 11)
	pr.Triggered:Once(function(p)
		if step ~= 5 or run ~= myRun then return end
		m:Destroy()
		hintAll(("%s unsealed the quarantine wing."):format(p.DisplayName), "info")
		horde(CHECKPOINT, 2)
		narratorExchange({
			{ narr = "oracle", banner = "88.8 · DR. MORI'S NOTES", mood = "oracle",
				text = "Dr. Mori's journal confirms it — Patient Zero drank from the Shimokawa Castle well. The source flows downriver!" },
			{ narr = "overseer", banner = "121.5 · SPOILER ALERT", mood = "smug", delay = 4.8,
				text = "Heading to the castle? Splendid! I'll tell the old Shogun to polish his sword." },
		})
		task.wait(4.5)
		if step == 5 and run == myRun then ch1Steps[6](myRun) end
	end)
end

ch1Steps[4] = function(myRun)
	setStep(4)
	publish("SEARCH DR. MORI'S HOUSE", "Sakuragaoka Lane 2 — the house with the 森 nameplate. Recover the quarantine key.", MORI_DOOR, 0)
	local m = marker("MoriKey", groundAt(MORI_DOOR), Color3.fromRGB(255, 196, 70), Vector3.new(1.0, 0.35, 1.8))
	local pr = makePrompt(m, "Search", "Dr. Mori's House", 2.2, 10)
	task.delay(10, function() if step == 4 and run == myRun then horde(MORI_DOOR, 2) end end)
	pr.Triggered:Once(function(p)
		if step ~= 4 or run ~= myRun then return end
		m:Destroy()
		workspace:SetAttribute("Campaign_KeyHolder", p.DisplayName)
		narratorSpeak({ narr = "oracle", banner = "88.8 · KEY RECOVERED", mood = "blessing",
			text = ("%s recovered Dr. Mori's quarantine key! Head north to Shimokawa General Hospital."):format(p.DisplayName) })
		ch1Steps[5](myRun)
	end)
end

ch1Steps[3] = function(myRun)
	setStep(3)
	local gpos = genPos()
	local endsAt = now() + 90
	publish("HOLD THE ARCADE", "HOSHIZORA VISION is live! Defend the generator until the signal locks.", gpos, endsAt)
	horde(gpos, 4)
	narratorExchange({
		{ narr = "overseer", banner = "121.5 · BROADCAST HIJACKED", mood = "alert", showDrone = true,
			text = "Touching my billboard power grid? Bold! Let's see how you hold the street for ninety seconds!" },
		{ narr = "oracle", banner = "88.8 · ORACLE KAGURA", mood = "oracle", delay = 4.6,
			text = "Hold the arcade entrance! The broadcast signal is already breaking through his static!" },
	})
	task.delay(45, function()
		if step == 3 and run == myRun then
			horde(gpos, 4)
			narratorSpeak({ narr = "oracle", banner = "88.8 · HALFWAY", mood = "oracle",
				text = "Forty-five seconds remaining! Another wave approaches from the neon avenue!" })
		end
	end)
	if not waitWhileStep(3, 90, myRun) then return end
	publish("SIGNAL LOCKED", "Dr. Mori's emergency frequency is breaking through.", gpos, 0)
	hintAll("DR. MORI: \"...I can see Hoshizora Vision from the roof! My quarantine key is in Sakuragaoka Lane 2 — look for the 森 nameplate!\"", "info")
	task.wait(5.5)
	if step == 3 and run == myRun then ch1Steps[4](myRun) end
end

ch1Steps[2] = function(myRun)
	setStep(2)
	local gpos = genPos()
	publish("POWER HOSHIZORA VISION", "Start the Arcade Generator at GAME STATION HOSHIZORA to pierce the blackout.", gpos, 0)
	local host = generator or marker("Generator", groundAt(gpos), Color3.fromRGB(255, 196, 70))
	local pr = makePrompt(host, "Start", "Arcade Generator", 4.5, 12)
	pr.Triggered:Once(function(p)
		if step ~= 2 or run ~= myRun then return end
		pr:Destroy()
		local l = Instance.new("PointLight"); l.Name = "CampaignPrompt"; l.Color = Color3.fromRGB(255, 120, 60); l.Range = 24; l.Brightness = 2.2; l.Parent = host
		local s = Instance.new("Sound"); s.Name = "CampaignPrompt"; s.SoundId = "rbxasset://sounds/electronicpingshort.wav"; s.Looped = true; s.Volume = 0.5; s.PlaybackSpeed = 0.5; s.RollOffMaxDistance = 90; s.Parent = host; s:Play()
		workspace:SetAttribute("WardScreenMode", "alert")
		hintAll(("%s fired up the Arcade Generator — HOSHIZORA VISION is broadcasting!"):format(p.DisplayName), "locked")
		ch1Steps[3](myRun)
	end)
end

ch1Steps[1] = function(myRun)
	setStep(1)
	local pos = opsMap and opsMap.Position or Vector3.new(305, 7, -2)
	publish("REACH THE FIELD POST", "Inspect the JGSDF SITREP map at the Hoshizora Crossing Field Post.", pos, 0)
	local host = opsMap or marker("OpsMap", groundAt(pos), Color3.fromRGB(255, 196, 70))
	local pr = makePrompt(host, "Read", "JGSDF SITREP", 1.2, 11)
	pr.Triggered:Once(function()
		if step ~= 1 or run ~= myRun then return end
		pr:Destroy()
		narratorSpeak({ narr = "oracle", banner = "88.8 · SITREP RECOVERED", mood = "oracle",
			text = "02:40 SITREP confirmed — the ward grid died, but Game Station Hoshizora has an independent generator. Relight the billboard!" })
		task.wait(3.8)
		if step == 1 and run == myRun then ch1Steps[2](myRun) end
	end)
end

---------------------------------------------------------------------------
-- CHAPTER 02 — STORM OVER SAKURA PARK (6 Steps · Yomi no Daitengu)
---------------------------------------------------------------------------
local ch2Steps = {}

ch2Steps[6] = function(myRun)
	setWeather("rain", false)
	openEvacStep(myRun, 6,
		"The tempest breaks! Sprint north-east to the rooftop EVAC LZ for Kestrel 2 extraction.",
		{
			{ narr = "oracle", banner = "88.8 · STORM PURIFIED", mood = "blessing",
				text = "Yomi no Daitengu has fallen and the thunder yields! Kestrel Two has clear airspace to the EVAC LZ!" },
			{ source = "air", callsign = "KESTREL 2", banner = "KESTREL 2 · EVAC FLIGHT", jp = "航空支援", mood = "air", delay = 4.4,
				text = "Radar's clean over Shimokawa General! Light the flare at the rooftop LZ — we're coming down hot!" },
		})
end

ch2Steps[5] = function(myRun)
	setStep(5)
	setWeather("heavystorm", true)
	publish("VANQUISH THE STORM LORD", "YOMI NO DAITENGU descends upon Sakura Park! Dodge cyan lightning strikes and parry his lunges.", SAKURA_ALTAR, 0)
	narratorExchange({
		{ narr = "overseer", banner = "121.5 · SPECIAL GUEST", mood = "alert", showDrone = true,
			text = "You rang the Storm Bell?! Oh, brilliant! Everybody give a warm welcome to Yomi no Daitengu!" },
		{ narr = "oracle", banner = "88.8 · ORACLE KAGURA", mood = "oracle", delay = 4.5,
			text = "Watch the cyan ground rings before the thunder falls, and press F to deflect his wing-blade lunge!" },
	})
	if not runRaidBossFight(myRun, 5, "Tengu", SAKURA_ALTAR + Vector3.new(0, 0, -14), 1.0, "YOMI NO DAITENGU") then return end
	task.wait(2.8)
	if step == 5 and run == myRun then ch2Steps[6](myRun) end
end

ch2Steps[4] = function(myRun)
	setStep(4)
	publish("CHANNEL THE STORM SEAL", "Place both Resonators at Sakura Park Storm Altar and hold for 60 seconds.", SAKURA_ALTAR, 0)
	local m, core = buildResonatorProp("AltarSocket", SAKURA_ALTAR, Color3.fromRGB(238, 198, 108))
	local pr = makePrompt(core, "Place Resonators", "Sakura Park Storm Altar", 2.5, 12)
	pr.Triggered:Once(function(p)
		if step ~= 4 or run ~= myRun then return end
		pr:Destroy()
		core.Color = Color3.fromRGB(145, 252, 255)
		local endsAt = now() + 60
		publish("HOLD SAKURA PARK", "Oracle Kagura is channeling the seal! Survive 60 seconds against the storm swarm.", SAKURA_ALTAR, endsAt)
		setWeather("heavystorm", true)
		horde(SAKURA_ALTAR, 4)
		narratorExchange({
			{ narr = "oracle", banner = "88.8 · SEAL CHANNELING", mood = "blessing", showDrone = true,
				text = ("%s anchored the resonators! Hold the blossoms for sixty seconds — the thunder itself will try to stop us!"):format(p.DisplayName) },
			{ narr = "overseer", banner = "121.5 · STORM WARNING", mood = "amused", delay = 4.8,
				text = "Cute glowing rocks, Kagura. Too bad every Screamer in Kamikawa just saw that sky beam!" },
		})
		task.delay(30, function()
			if step == 4 and run == myRun then
				setWeather("heavystorm", true)
				horde(SAKURA_ALTAR + Vector3.new(24, 0, 12), 4)
			end
		end)
		if not waitWhileStep(4, 60, myRun) then return end
		if m.Parent then m:Destroy() end
		ch2Steps[5](myRun)
	end)
end

ch2Steps[3] = function(myRun)
	setStep(3)
	publish("RECOVER SOUTH RESONATOR", "Retrieve the second Storm Resonator from Minamimachi Plaza.", MINAMIMACHI, 0)
	local m, core = buildResonatorProp("ResonatorSouth", MINAMIMACHI, Color3.fromRGB(84, 232, 248))
	local pr = makePrompt(core, "Recover", "South Storm Resonator", 2.0, 11)
	task.delay(8, function() if step == 3 and run == myRun then horde(MINAMIMACHI, 3) end end)
	pr.Triggered:Once(function(p)
		if step ~= 3 or run ~= myRun then return end
		m:Destroy()
		setWeather("heavystorm", true)
		narratorSpeak({ narr = "oracle", banner = "88.8 · BOTH RESONATORS READY", mood = "blessing",
			text = ("%s secured the South Resonator! Return to Sakura Park's Storm Altar — the Tempest Lord grows restless!"):format(p.DisplayName) })
		task.wait(2.5)
		if step == 3 and run == myRun then ch2Steps[4](myRun) end
	end)
end

ch2Steps[2] = function(myRun)
	setStep(2)
	publish("RECOVER NORTH RESONATOR", "Locate the shattered Storm Resonator along Kitamachi Road.", KITAMACHI, 0)
	local m, core = buildResonatorProp("ResonatorNorth", KITAMACHI, Color3.fromRGB(84, 232, 248))
	local pr = makePrompt(core, "Recover", "North Storm Resonator", 2.0, 11)
	pr.Triggered:Once(function(p)
		if step ~= 2 or run ~= myRun then return end
		m:Destroy()
		horde(KITAMACHI, 3)
		narratorExchange({
			{ narr = "oracle", banner = "88.8 · RESONATOR 1 / 2", mood = "oracle",
				text = ("%s claimed the North Resonator! One more lies south-east in Minamimachi Plaza."):format(p.DisplayName) },
			{ narr = "overseer", banner = "121.5 · WEATHER DESK", mood = "smug", delay = 4.4,
				text = "Hope you enjoy jogging through a typhoon, squad. Minamimachi's neighborhood watch is wide awake!" },
		})
		task.wait(2.5)
		if step == 2 and run == myRun then ch2Steps[3](myRun) end
	end)
end

ch2Steps[1] = function(myRun)
	setStep(1)
	publish("INSPECT THE STORM ALTAR", "Push south from the LZ into Sakura Park and inspect the corrupted Storm Altar.", SAKURA_ALTAR, 0)
	local m = marker("StormAltarInspect", groundAt(SAKURA_ALTAR), Color3.fromRGB(84, 232, 248), Vector3.new(2.2, 0.5, 2.2))
	local pr = makePrompt(m, "Inspect", "Sakura Park Storm Altar", 1.5, 12)
	pr.Triggered:Once(function()
		if step ~= 1 or run ~= myRun then return end
		m:Destroy()
		setWeather("heavystorm", true)
		narratorSpeak({ narr = "oracle", banner = "88.8 · ORACLE KAGURA", mood = "oracle", showDrone = true,
			text = "The Storm Altar's two resonators were hurled across the ward! Recover the first along Kitamachi Road before the Daitengu breaks free!" })
		task.wait(3.2)
		if step == 1 and run == myRun then ch2Steps[2](myRun) end
	end)
end

---------------------------------------------------------------------------
-- CHAPTER 03 — ECLIPSE OF SHIMOKAWA (6 Steps · Dual Boss Gauntlet!)
---------------------------------------------------------------------------
local ch3Steps = {}

ch3Steps[6] = function(myRun)
	setWeather("rain", false)
	openEvacStep(myRun, 6,
		"The Blood Moon fractures! Sprint to the EVAC LZ before the ward collapses behind you!",
		{
			{ narr = "oracle", banner = "88.8 · ECLIPSE SHATTERED", mood = "blessing",
				text = "Both ancient lords vanquished beneath a single moon! Signal one-two-one is silenced — reach Kestrel Two at the EVAC LZ!" },
			{ narr = "overseer", banner = "121.5 · STATIC... SIGNING OFF", mood = "annoyed", delay = 4.6,
				text = "Static... fine! You broke my relays, broke my bosses, and ruined my season finale! Take your helicopter and get out!" },
		})
end

ch3Steps[5] = function(myRun)
	setStep(5)
	setWeather("kegaremist", true)
	publish("ECLIPSE GAUNTLET (1/2)", "Signal 121.5 unleashes YOMI NO DAITENGU in the Castle Courtyard!", CASTLE, 0)
	narratorExchange({
		{ narr = "overseer", banner = "121.5 · SEASON FINALE", mood = "alert", showDrone = true,
			text = "Welcome to the finale, Shimokawa! No commercial breaks — let's see you survive BOTH of my champions!" },
		{ narr = "oracle", banner = "88.8 · ORACLE KAGURA", mood = "oracle", delay = 4.6,
			text = "The Storm Lord strikes first! Focus your spells, parry his dives, and save your herbs for what rises next!" },
	})
	if not runRaidBossFight(myRun, 5, "Tengu", CASTLE + Vector3.new(10, 0, -8), 0.85, "YOMI NO DAITENGU") then return end
	if step ~= 5 or run ~= myRun then return end

	setWeather("kegaremist", true)
	publish("ECLIPSE GAUNTLET (2/2)", "The Cursed Well erupts — KUROGANE NO ONI rises for the final duel!", CASTLE, 0)
	narratorExchange({
		{ narr = "overseer", banner = "121.5 · ENCORE!!", mood = "alert", showDrone = true,
			text = "Not so fast! Rise from the well, Kurogane! Show these survivors why Shimokawa belongs to me!" },
		{ narr = "oracle", banner = "88.8 · FINAL STAND", mood = "blessing", delay = 4.4,
			text = "One final titan stands between Shimokawa and dawn! Strike true — the entire Sanctuary stands with you!" },
	})
	task.wait(2.5)
	if step ~= 5 or run ~= myRun then return end
	if not runRaidBossFight(myRun, 5, "Shogun", CASTLE, 0.95, "KUROGANE NO ONI") then return end
	task.wait(3.0)
	if step == 5 and run == myRun then ch3Steps[6](myRun) end
end

ch3Steps[4] = function(myRun)
	setStep(4)
	publish("MARCH TO SHIMOKAWA CASTLE", "Cross the Old Bridge into Old Town and enter the Castle Courtyard.", CASTLE, 0)
	local bridged = false
	while step == 4 and run == myRun do
		task.wait(0.4)
		if not bridged and near(BRIDGE, 50) then
			bridged = true
			horde(BRIDGE, 4)
			narratorSpeak({ narr = "overseer", banner = "121.5 · LAST WARNING", mood = "annoyed",
				text = "Turn back at the bridge, squad! What's waiting in my castle courtyard won't leave boots behind!" })
		end
		if near(CASTLE, 78) then break end
	end
	if step == 4 and run == myRun then ch3Steps[5](myRun) end
end

ch3Steps[3] = function(myRun)
	setStep(3)
	publish("BREAK THE ECLIPSE LOCK", "Hold Sakura Park's Shrine Core for 75 seconds while Oracle Kagura purifies the Blood Moon.", SAKURA_ALTAR, 0)
	local m, core = buildResonatorProp("EclipseCore", SAKURA_ALTAR, Color3.fromRGB(238, 198, 108))
	local pr = makePrompt(core, "Activate", "Shrine Purification Core", 2.0, 12)
	pr.Triggered:Once(function()
		if step ~= 3 or run ~= myRun then return end
		pr:Destroy()
		local endsAt = now() + 75
		publish("DEFEND THE SHRINE CORE", "Hold Sakura Park for 75 seconds against Blood Moon waves!", SAKURA_ALTAR, endsAt)
		horde(SAKURA_ALTAR, 5)
		narratorExchange({
			{ narr = "oracle", banner = "88.8 · PURIFYING ECLIPSE", mood = "blessing", showDrone = true,
				text = "The Shrine Core ignites! Hold this circle for seventy-five seconds and we will tear down his Blood Moon!" },
			{ narr = "overseer", banner = "121.5 · ALL UNITS CONVERGE", mood = "alert", delay = 4.6,
				text = "Every anomaly in Kamikawa — converge on Sakura Park! Do NOT let that shrine maiden finish her chant!" },
		})
		task.delay(38, function()
			if step == 3 and run == myRun then
				setWeather("kegaremist", true)
				horde(SAKURA_ALTAR + Vector3.new(-22, 0, 18), 5)
			end
		end)
		if not waitWhileStep(3, 75, myRun) then return end
		if m.Parent then m:Destroy() end
		workspace:SetAttribute("WardScreenMode", nil)
		narratorSpeak({ narr = "oracle", banner = "88.8 · LOCK BROKEN", mood = "blessing",
			text = "The Eclipse Lock shatters! Signal one-two-one is retreating toward Shimokawa Castle — pursue him across the Old Bridge!" })
		task.wait(3.2)
		if step == 3 and run == myRun then ch3Steps[4](myRun) end
	end)
end

ch3Steps[2] = function(myRun)
	setStep(2)
	publish("SHATTER RELAY BETA (2/3)", "Sabotage Signal 121.5's Hijack Relay Beta on Kitamachi Road.", KITAMACHI, 0)
	local mB, coreB = buildRelayTower("RelayBeta", KITAMACHI)
	local prB = makePrompt(coreB, "Sabotage", "Hijack Relay Beta", 2.5, 11)
	prB.Triggered:Once(function(p)
		if step ~= 2 or run ~= myRun then return end
		mB:Destroy()
		horde(KITAMACHI, 3)
		narratorSpeak({ narr = "overseer", banner = "121.5 · SIGNAL DEGRADING", mood = "annoyed",
			text = ("%s! Stop unplugging my broadcast towers — those vintage amplifiers are irreplaceable!"):format(p.DisplayName) })

		publish("SHATTER RELAY GAMMA (3/3)", "Destroy the final Hijack Relay on South Shrine Walk.", SHRINE_WALK, 0)
		local mG, coreG = buildRelayTower("RelayGamma", SHRINE_WALK)
		local prG = makePrompt(coreG, "Sabotage", "Hijack Relay Gamma", 2.5, 11)
		prG.Triggered:Once(function()
			if step ~= 2 or run ~= myRun then return end
			mG:Destroy()
			horde(SHRINE_WALK, 3)
			narratorSpeak({ narr = "oracle", banner = "88.8 · RELAYS DOWN", mood = "blessing",
				text = "All three Hijack Relays shattered! Converge on Sakura Park to break the Blood Moon lock!" })
			task.wait(2.5)
			if step == 2 and run == myRun then ch3Steps[3](myRun) end
		end)
	end)
end

ch3Steps[1] = function(myRun)
	setStep(1)
	workspace:SetAttribute("WardScreenMode", "alert")
	publish("SHATTER RELAY ALPHA (1/3)", "Breach Hospital Plaza and destroy Signal 121.5's first crimson Hijack Relay.", CHECKPOINT, 0)
	local m, core = buildRelayTower("RelayAlpha", CHECKPOINT + Vector3.new(6, 0, 0))
	local pr = makePrompt(core, "Sabotage", "Hijack Relay Alpha", 2.5, 11)
	pr.Triggered:Once(function(p)
		if step ~= 1 or run ~= myRun then return end
		m:Destroy()
		horde(CHECKPOINT, 3)
		narratorExchange({
			{ narr = "oracle", banner = "88.8 · RELAY ALPHA DESTROYED", mood = "oracle",
				text = ("%s brought down Relay Alpha! Two more towers remain — push south-east toward Kitamachi!"):format(p.DisplayName) },
			{ narr = "overseer", banner = "121.5 · BROADCAST OVERDRIVE", mood = "alert", delay = 4.4,
				text = "Oh, so we're breaking studio equipment now?! Fine — sending the whole block after you!" },
		})
		task.wait(2.5)
		if step == 1 and run == myRun then ch3Steps[2](myRun) end
	end)
end

local CHAPTER_STEPS = {
	[1] = ch1Steps,
	[2] = ch2Steps,
	[3] = ch3Steps,
}

---------------------------------------------------------------------------
-- Chapter Lifecycle & Helicopter Insertion
---------------------------------------------------------------------------
local function resetChapter()
	run += 1
	clearProps()
	if activeBossModel and activeBossModel.Parent then activeBossModel:Destroy() end
	activeBossModel, activeBossHum = nil, nil
	currentHeliPayload = nil
	setStep(0)
	publish("", "", nil, 0)
	workspace:SetAttribute("Campaign_Boss", "")
	workspace:SetAttribute("Campaign_BossHP", 0)
	workspace:SetAttribute("Campaign_KeyHolder", nil)
	workspace:SetAttribute("Campaign_Complete", false)
	workspace:SetAttribute("WardScreenMode", nil)
	lockEvac(true)
end

-- Dismiss ground drop-off Humvee in Campaign (squad deploys via Kestrel 2 helicopter!)
do
	local dc = workspace:FindFirstChild("DropConvoy")
	if dc then dc:Destroy() end
	workspace.ChildAdded:Connect(function(ch)
		if ch.Name == "DropConvoy" then task.defer(function() if ch.Parent then ch:Destroy() end end) end
	end)
end

local function startChapter(overrideChapter)
	run += 1
	local myRun = run
	local rawCh = overrideChapter or workspace:GetAttribute("Campaign_Chapter")
		or (RunService:IsStudio() and workspace:GetAttribute("QA_CampaignChapter")) or 1
	local chDef, chNum = PlaceConfig.getChapter(rawCh)
	currentChapter = chNum
	totalSteps = #(CHAPTER_STEPS[chNum] or ch1Steps)

	workspace:SetAttribute("Campaign_Chapter", chNum)
	workspace:SetAttribute("Campaign_ChapterTitle", chDef.title)
	workspace:SetAttribute("Campaign_TotalSteps", totalSteps)
	workspace:SetAttribute("Campaign_Complete", false)
	lockEvac(true)
	setStep(0)
	publish(chDef.tag .. "  -  " .. chDef.title, chDef.subtitle, nil, 0)

	-- Set chapter atmosphere immediately
	setWeather(chDef.weather or "rain", chNum >= 2)

	-- Grant drop protection and fire Cinematic Helicopter Deployment!
	for _, p in ipairs(deployed()) do grantDropShield(p, 13.5) end
	local heliPayload = {
		chapter  = chNum,
		tag      = chDef.tag,
		title    = chDef.title,
		jp       = chDef.jp,
		subtitle = chDef.subtitle,
		lzPos    = LZ_SPAWN,
		weather  = chDef.weather,
		armed    = (chNum == 3),
		duration = 11.5,
	}
	currentHeliPayload = heliPayload
	heliDeployedAt = os.clock()
	campaignEvent:FireAllClients("heliDeploy", heliPayload)

	-- Synchronized Helicopter Insertion Radio Exchange
	task.delay(1.8, function()
		if run ~= myRun then return end
		if chNum == 1 then
			narratorExchange({
				{ source = "air", callsign = "KESTREL 2", banner = "KESTREL 2 · INSERTION FLIGHT", jp = "航空支援", mood = "air",
					text = "Kestrel Two on final into Hoshizora LZ! Doors sliding open — fast-ropes away in five!" },
				{ narr = "oracle", banner = "88.8 MHz · ORACLE KAGURA", mood = "oracle", delay = 4.6,
					text = "Welcome to Shimokawa, squad. Reach the JGSDF Field Post first — the Sanctuary guides your path." },
				{ narr = "overseer", banner = "121.5 MHz · THE BROADCASTER", mood = "smug", delay = 5.2,
					text = "Ooh, arriving by helicopter! Fancy! Don't mind the welcoming committee on the boulevard." },
			})
		elseif chNum == 2 then
			narratorExchange({
				{ source = "air", callsign = "KESTREL 2", banner = "KESTREL 2 · STORM INSERTION", jp = "航空支援", mood = "air",
					text = "Heavy crosswinds and lightning over Sakura Park! Holding steady at twenty feet — get on the ropes!" },
				{ narr = "oracle", banner = "88.8 MHz · ORACLE KAGURA", mood = "oracle", delay = 4.6,
					text = "Yomi no Daitengu stirs above the blossoms. Inspect the Storm Altar immediately upon touchdown!" },
				{ narr = "overseer", banner = "121.5 MHz · STORM WATCH", mood = "amused", delay = 5.2,
					text = "Flying a helicopter straight into a supernatural thunderstorm? Now THIS is quality television!" },
			})
		else
			narratorExchange({
				{ source = "air", callsign = "KESTREL 2", banner = "KESTREL 2 · HOT DROP", jp = "航空支援", mood = "air",
					text = "Crimson sky and heavy interference across every band! Weapons free — dropping fast-ropes NOW!" },
				{ narr = "overseer", banner = "121.5 MHz · ECLIPSE PROTOCOL", mood = "alert", delay = 4.5,
					text = "Welcome to my Blood Moon finale, survivors! Let's see if you even make it past Relay Alpha!" },
				{ narr = "oracle", banner = "88.8 MHz · ORACLE KAGURA", mood = "blessing", delay = 5.0,
					text = "Do not falter! Shatter his three Hijack Relays and break Signal one-two-one's hold over Shimokawa forever!" },
			})
		end
	end)

	-- Wait for helicopter fast-rope touchdown, then launch Objective 1
	task.wait(10.8)
	if run ~= myRun then return end
	local stepsTbl = CHAPTER_STEPS[chNum] or ch1Steps
	stepsTbl[1](myRun)
end

-- Late-arriving squadmates within the first 8s also see the helicopter insertion!
Players.PlayerAdded:Connect(function(p)
	p:GetAttributeChangedSignal("InGame"):Connect(function()
		if p:GetAttribute("InGame") == true and currentHeliPayload and (os.clock() - heliDeployedAt) < 8 then
			grantDropShield(p, 12)
			campaignEvent:FireClient(p, "heliDeploy", currentHeliPayload)
		end
	end)
end)

-- Completion & Generous Endgame Rewards
hooks:WaitForChild("PlayerExtracted").Event:Connect(function(p)
	if step ~= totalSteps then return end
	local chDef = PlaceConfig.getChapter(currentChapter)
	if workspace:GetAttribute("Campaign_Complete") ~= true then
		workspace:SetAttribute("Campaign_Complete", true)
		publish(chDef.tag .. " COMPLETE", "Kestrel 2 is lifting. " .. chDef.title .. " cleared!", nil, 0)
	end
	local firstClear = p:GetAttribute(chDef.doneAttr) ~= true
	local pay = (chDef.rewardYen or 12000) + (firstClear and (chDef.firstClearBonus or 0) or 0)
	local addYen = hooks:FindFirstChild("AddYen")
	if addYen then addYen:Fire(p, pay) end
	local campDone = hooks:FindFirstChild("CampaignComplete")
	if campDone then campDone:Fire(p, currentChapter) end
	local tag = firstClear and " (FIRST CLEAR BONUS!)" or ""
	gameHint:FireClient(p, ("%s COMPLETE · +%s%d%s"):format(chDef.tag, WardInfo.Currency.symbol, pay, tag), "info")
end)

-- Studio QA Hooks: QA_CampaignChapter (1..3) and QA_CampaignJump (1..N)
if RunService:IsStudio() then
	workspace:GetAttributeChangedSignal("QA_CampaignChapter"):Connect(function()
		local ch = tonumber(workspace:GetAttribute("QA_CampaignChapter"))
		if not ch or not CHAPTER_STEPS[ch] then return end
		print(("[CampaignService] QA switching to Chapter %d"):format(ch))
		resetChapter()
		task.spawn(startChapter, ch)
	end)
	workspace:GetAttributeChangedSignal("QA_CampaignJump"):Connect(function()
		local n = tonumber(workspace:GetAttribute("QA_CampaignJump"))
		local stepsTbl = CHAPTER_STEPS[currentChapter] or ch1Steps
		if not n or not stepsTbl[n] then return end
		run += 1
		clearProps()
		if activeBossModel and activeBossModel.Parent then activeBossModel:Destroy() end
		activeBossModel, activeBossHum = nil, nil
		workspace:SetAttribute("Campaign_Boss", "")
		lockEvac(true)
		print(("[CampaignService] QA jump Ch%d -> Step %d"):format(currentChapter, n))
		task.spawn(stepsTbl[n], run)
	end)
end

resetChapter()
task.spawn(function()
	local active = false
	while true do
		task.wait(1)
		local n = #deployed()
		if n > 0 and not active then
			active = true
			task.spawn(startChapter)
		elseif n == 0 and active then
			active = false
			resetChapter()
		end
	end
end)

print("[CampaignService] Active — 3-Chapter Overhaul (Last Light / Storm Over Sakura Park / Eclipse of Shimokawa)")
