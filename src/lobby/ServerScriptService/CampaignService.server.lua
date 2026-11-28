-- CampaignService (server) - Chapter 01: LAST LIGHT
--
-- Runs only when the server's mode is Campaign (Workspace MatchMode, set by
-- LobbyService from the squad's teleport data; in Studio set the Workspace
-- attribute PlaceMode = "Campaign"). The ward, its anomalies, loot and
-- extraction all work as in Survival; this script lays a chain of objectives
-- over them and opens evac at the end. Everything the HUD needs is published
-- as Workspace attributes (CampaignHud):
--   Campaign_Step (0 = waiting), Campaign_Title, Campaign_Sub,
--   Campaign_Target (Vector3 or nil), Campaign_TimerEnd (server time, 0 = none),
--   Campaign_Boss (name or ""), Campaign_BossHP (0-1), Campaign_Complete
--
-- The chapter:
--   1 Reach the JGSDF ward office and read the SITREP (ops map)
--   2 Start the relay generator (hold the prompt)
--   3 Hold the relay while the broadcast locks (90s, two hordes)
--   4 Fetch the quarantine key from Shimokawa Pharmacy
--   5 Open the hospital's quarantine wing
--   6 Kill THE WARDEN (a Kegare-oni, with its escort)
--   7 Evac is inbound: reach the EVAC LZ and call extraction
-- Everyone gone (ward reset) -> back to the start for the next squad.

local RS = game:GetService("ReplicatedStorage")
local PlaceConfig = require(RS:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("PlaceConfig"))
if not PlaceConfig.isMatch() then return end

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local hooks = ServerStorage:WaitForChild("GameHooks")
local gameHint = RS.HorrorGame:WaitForChild("Remotes"):WaitForChild("GameHint")
local WardInfo = require(RS.HorrorGame.Modules:WaitForChild("WardInfo"))

-- wait for the server's mode (LobbyService sets it at start-up)
do
	local t0 = os.clock()
	while workspace:GetAttribute(PlaceConfig.MODE_ATTRIBUTE) == nil and os.clock() - t0 < 10 do task.wait(0.1) end
end
if workspace:GetAttribute(PlaceConfig.MODE_ATTRIBUTE) ~= "Campaign" then
	workspace:SetAttribute("Campaign_Step", nil)
	return
end

local CHAPTER_BONUS = 1500
local HOLD_TIME = 90
local BOSS_HP_MULT = 4

-- landmarks (ward coordinates, post-rescale)
local opsMap = workspace:WaitForChild("Infill", 30):WaitForChild("WardOffice_HQ"):FindFirstChild("OpsMap", true)
local generator = workspace.Infill:WaitForChild("JGSDF_RadioRelay"):FindFirstChild("Generator", true)
local PHARMACY = Vector3.new(104, 20, -282)            -- the building (HUD target)
local PHARMACY_SHELF = Vector3.new(97.5, 5.905, -297.0) -- middle shelf behind the counter (top of the board)
local CHECKPOINT = Vector3.new(64, 8, -241)
local PLAZA = Vector3.new(90, 6, -241)
local points = workspace:WaitForChild("ExtractionPoints")

local props = Instance.new("Folder")
props.Name = "CampaignProps"
props.Parent = workspace

local step = 0
local boss, bossHum = nil, nil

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

-- ground under a point (so prompts and props sit on the floor, not in the
-- air). Cast from just above the spot: from high up it lands on roofs.
local function groundAt(pos)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { workspace.Enemies, props }
	params.RespectCanCollide = true
	local hit = workspace:Raycast(pos + Vector3.new(0, 4, 0), Vector3.new(0, -40, 0), params)
	return hit and hit.Position or pos
end

local function makePrompt(parent, action, object, hold, dist)
	local pr = Instance.new("ProximityPrompt")
	pr.Name = "CampaignPrompt"
	pr.ActionText = action
	pr.ObjectText = object
	pr.HoldDuration = hold or 1
	pr.MaxActivationDistance = dist or 10
	pr.RequiresLineOfSight = false
	pr.Style = Enum.ProximityPromptStyle.Default
	pr.Parent = parent
	return pr
end

-- a glowing marker part the player can find in the dark
local function marker(name, pos, color, size)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true; p.CanCollide = false; p.CanQuery = true
	p.Size = size or Vector3.new(1.4, 0.5, 2.2)
	p.Material = Enum.Material.Neon
	p.Color = color or Color3.fromRGB(255, 196, 70)
	p.CFrame = CFrame.new(pos + Vector3.new(0, (p.Size.Y / 2) + 0.05, 0))
	local light = Instance.new("PointLight")
	light.Color = p.Color; light.Range = 14; light.Brightness = 1.6; light.Parent = p
	p.Parent = props
	return p
end

local function clearProps()
	for _, c in ipairs(props:GetChildren()) do c:Destroy() end
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("ProximityPrompt") and d.Name == "CampaignPrompt" then d:Destroy() end
	end
end

local function horde(pos, count)
	hooks.SpawnHorde:Fire(pos, count)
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

-- one objective-step token so stale timers from a reset can't advance the new run
local run = 0

local function waitWhileStep(n, seconds, myRun)
	local t0 = os.clock()
	while step == n and run == myRun and os.clock() - t0 < seconds do task.wait(0.25) end
	return step == n and run == myRun
end

---------------------------------------------------------------------------
-- Steps
---------------------------------------------------------------------------
local function step7_evac(myRun)
	setStep(7)
	lockEvac(false)
	local lz = points:FindFirstChild("EvacLZ")
	local lzPos = lz and (lz.PrimaryPart or lz:FindFirstChildWhichIsA("BasePart")).Position
	publish("EVAC INBOUND", "The relay got through. Reach the EVAC LZ and call the helicopter.", lzPos, 0)
	hintAll("\"Shimokawa relay, this is Kestrel 2. We have your signal. LZ at the north plaza - light it when you're ready.\"", "info")
end

local function step6_boss(myRun)
	setStep(6)
	publish("KILL THE WARDEN", "It kept the wing sealed. Nothing inside is alive. Put it down.", PLAZA, 0)
	workspace:SetAttribute("Campaign_Boss", "THE WARDEN")
	workspace:SetAttribute("Campaign_BossHP", 1)

	local function spawnBoss()
		local spawnAnomaly = hooks:FindFirstChild("SpawnAnomaly")
		if not spawnAnomaly then return end
		local pos = groundAt(PLAZA) + Vector3.new(0, 3, 0)
		local added
		local conn = workspace.Enemies.ChildAdded:Connect(function(m) if m.Name == "Anom_Brute" then added = m end end)
		spawnAnomaly:Fire(CFrame.lookAt(pos, Vector3.new(CHECKPOINT.X, pos.Y, CHECKPOINT.Z) - (PLAZA - CHECKPOINT)), "Anom_Brute", "Tank", true)
		local t0 = os.clock()
		while not added and os.clock() - t0 < 3 do task.wait(0.1) end
		conn:Disconnect()
		if not added then return end
		local hum = added:FindFirstChildOfClass("Humanoid")
		if not hum then return end
		task.wait(0.2) -- let EnemyBrain apply its MaxHealth first
		local mh = (added:GetAttribute("MaxHealth") or hum.MaxHealth) * BOSS_HP_MULT
		added:SetAttribute("MaxHealth", mh)
		added:SetAttribute("Boss", "THE WARDEN")
		hum.MaxHealth = mh
		hum.Health = mh
		boss, bossHum = added, hum
		-- the escort: two infected troopers and a screamer
		for i, t in ipairs({ { "Anom_Soldier", "Soldier" }, { "Anom_Soldier", "Soldier" }, { "Anom_Screamer", "Screamer" } }) do
			local off = Vector3.new((i - 2) * 7, 0, 8)
			spawnAnomaly:Fire(CFrame.new(groundAt(PLAZA + off) + Vector3.new(0, 3, 0)), t[1], t[2], false)
		end
	end

	spawnBoss()
	local halfCalled = false
	while step == 6 and run == myRun do
		task.wait(0.3)
		if boss and boss.Parent and bossHum and bossHum.Parent then
			local frac = math.clamp(bossHum.Health / math.max(1, bossHum.MaxHealth), 0, 1)
			workspace:SetAttribute("Campaign_BossHP", frac)
			if bossHum.Health <= 0 then break end
			if frac < 0.5 and not halfCalled then
				halfCalled = true
				hintAll("The Warden is screaming for the ward.", "locked")
				horde(boss:GetPivot().Position, 3)
			end
		else
			-- despawned (recycled, fell out): bring it back where the squad is
			task.wait(4)
			if step == 6 and run == myRun then spawnBoss() end
		end
	end
	if step ~= 6 or run ~= myRun then return end
	workspace:SetAttribute("Campaign_BossHP", 0)
	workspace:SetAttribute("Campaign_Boss", "")
	boss, bossHum = nil, nil
	hintAll("The Warden is down. The relay is still broadcasting - someone answered.", "info")
	task.wait(3)
	if step == 6 and run == myRun then step7_evac(myRun) end
end

local function step5_wing(myRun)
	setStep(5)
	publish("OPEN THE QUARANTINE WING", "Use the key at the hospital checkpoint.", CHECKPOINT, 0)
	local m = marker("QuarantineDoor", groundAt(CHECKPOINT + Vector3.new(6, 0, 0)), Color3.fromRGB(230, 60, 50), Vector3.new(2, 0.4, 2))
	local pr = makePrompt(m, "Unlock", "Quarantine wing (key)", 3, 10)
	pr.Triggered:Once(function(p)
		if step ~= 5 or run ~= myRun then return end
		m:Destroy()
		hintAll(("%s unsealed the quarantine wing."):format(p.DisplayName), "info")
		horde(CHECKPOINT, 2)
		step6_boss(myRun)
	end)
end

local function step4_key(myRun)
	setStep(4)
	publish("FIND THE QUARANTINE KEY", "Shimokawa Pharmacy, beside the hospital. The pharmacist kept the wing's key behind the counter.", PHARMACY_SHELF, 0)
	local m = marker("QuarantineKey", PHARMACY_SHELF, Color3.fromRGB(255, 196, 70), Vector3.new(0.9, 0.3, 1.6))
	local pr = makePrompt(m, "Take", "Quarantine key", 1, 9)
	pr.Triggered:Once(function(p)
		if step ~= 4 or run ~= myRun then return end
		m:Destroy()
		workspace:SetAttribute("Campaign_KeyHolder", p.DisplayName)
		hintAll(("%s has the quarantine key."):format(p.DisplayName), "info")
		step5_wing(myRun)
	end)
end

local function step3_hold(myRun)
	setStep(3)
	local gpos = generator and generator.Position or Vector3.new(414, 6, -96)
	local endsAt = now() + HOLD_TIME
	publish("HOLD THE RELAY", "The generator is loud. Keep it running until the broadcast locks.", gpos, endsAt)
	horde(gpos, 4)
	task.delay(HOLD_TIME / 2, function()
		if step == 3 and run == myRun then horde(gpos, 3); hintAll("More of them, drawn by the noise.", "locked") end
	end)
	if not waitWhileStep(3, HOLD_TIME, myRun) then return end
	publish("THE BROADCAST", "Signal locked. Listen.", gpos, 0)
	hintAll("\"...Shimokawa General, quarantine wing. We sealed it. The key is at the pharmacy. Please - if anyone hears this...\"", "info")
	task.wait(7)
	if step == 3 and run == myRun then step4_key(myRun) end
end

local function step2_generator(myRun)
	setStep(2)
	local gpos = generator and generator.Position or Vector3.new(414, 6, -96)
	publish("RE-LIGHT THE RELAY", "Start the generator at the foot of the radio mast.", gpos, 0)
	local host = generator or marker("Generator", groundAt(gpos), Color3.fromRGB(255, 196, 70))
	local pr = makePrompt(host, "Start", "Relay generator", 6, 12)
	pr.Triggered:Once(function(p)
		if step ~= 2 or run ~= myRun then return end
		pr:Destroy()
		local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 120, 60); l.Range = 22; l.Brightness = 2; l.Parent = host
		local s = Instance.new("Sound"); s.SoundId = "rbxasset://sounds/electronicpingshort.wav"; s.Looped = true; s.Volume = 0.6; s.PlaybackSpeed = 0.5; s.RollOffMaxDistance = 90; s.Parent = host; s:Play()
		if host == generator then l.Name = "CampaignPrompt"; s.Name = "CampaignPrompt" end -- cleared with the props (clearProps removes by name)
		hintAll(("%s started the generator. Every anomaly in the block heard it."):format(p.DisplayName), "locked")
		step3_hold(myRun)
	end)
end

local function step1_hq(myRun)
	setStep(1)
	local pos = opsMap and opsMap.Position or Vector3.new(352, 7, -129)
	publish("REACH THE WARD OFFICE", "The JGSDF ran the ward from the office. Read their last SITREP at the ops map.", pos, 0)
	local host = opsMap or marker("OpsMap", groundAt(pos), Color3.fromRGB(255, 196, 70))
	local pr = makePrompt(host, "Read", "SITREP", 1.5, 10)
	pr.Triggered:Once(function(p)
		if step ~= 1 or run ~= myRun then return end
		pr:Destroy()
		hintAll("SITREP: 3rd Platoon went to re-light the relay mast. Contact lost 02:40. Generator is at the foot of the mast.", "info")
		task.wait(4)
		if step == 1 and run == myRun then step2_generator(myRun) end
	end)
end

---------------------------------------------------------------------------
-- Chapter lifecycle
---------------------------------------------------------------------------
local function resetChapter()
	run += 1
	clearProps()
	if boss and boss.Parent then boss:Destroy() end
	boss, bossHum = nil, nil
	setStep(0)
	publish("", "", nil, 0)
	workspace:SetAttribute("Campaign_Boss", "")
	workspace:SetAttribute("Campaign_BossHP", 0)
	workspace:SetAttribute("Campaign_KeyHolder", nil)
	workspace:SetAttribute("Campaign_Complete", false)
	lockEvac(true)
end

local function startChapter()
	run += 1
	local myRun = run
	workspace:SetAttribute("Campaign_Complete", false)
	lockEvac(true)
	publish("CHAPTER 01  -  LAST LIGHT", "Someone is still broadcasting from the relay tower.", nil, 0)
	setStep(0)
	task.wait(6) -- the arrival screen fades, the Humvee pulls away
	if run ~= myRun then return end
	step1_hq(myRun)
end

-- completion: the first survivor to extract finishes the chapter for the squad
hooks:WaitForChild("PlayerExtracted").Event:Connect(function(p)
	if step ~= 7 then return end
	if workspace:GetAttribute("Campaign_Complete") ~= true then
		workspace:SetAttribute("Campaign_Complete", true)
		publish("CHAPTER 01 COMPLETE", "Kestrel 2 is lifting. Everyone in the circle goes home.", nil, 0)
	end
	local addYen = hooks:FindFirstChild("AddYen")
	if addYen then addYen:Fire(p, CHAPTER_BONUS) end
	gameHint:FireClient(p, ("CHAPTER 01 COMPLETE  -  +%s %d"):format(WardInfo.Currency.symbol, CHAPTER_BONUS), "info")
end)

-- Studio QA: set the Workspace attribute QA_CampaignJump = 1..7 to skip
-- straight to that objective (the chapter must already be running).
if game:GetService("RunService"):IsStudio() then
	local STEPS = { step1_hq, step2_generator, step3_hold, step4_key, step5_wing, step6_boss, step7_evac }
	workspace:GetAttributeChangedSignal("QA_CampaignJump"):Connect(function()
		local n = tonumber(workspace:GetAttribute("QA_CampaignJump"))
		if not n or not STEPS[n] then return end
		run += 1
		clearProps()
		if boss and boss.Parent then boss:Destroy() end
		boss, bossHum = nil, nil
		workspace:SetAttribute("Campaign_Boss", "")
		lockEvac(true)
		print(("[CampaignService] QA jump to objective %d"):format(n))
		task.spawn(STEPS[n], run)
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

print("[CampaignService] Active - Chapter 01: Last Light")
