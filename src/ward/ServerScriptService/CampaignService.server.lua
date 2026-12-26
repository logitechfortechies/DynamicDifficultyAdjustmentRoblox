-- CampaignService (server): the story of the Ward. One mission since Dec 25 2026 (new map): the steps are in TownStory.
-- This script keeps the tools: objective card, radio talk, hordes, boss fight, helicopter in and out.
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

local survivalSpawn = workspace:FindFirstChild("SurvivalSpawn")
local LZ_SPAWN      = survivalSpawn and survivalSpawn.Position or Vector3.new(-198, 1, 3)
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
	local lzPos = lz and (lz.PrimaryPart or lz:FindFirstChildWhichIsA("BasePart")).Position or Vector3.new(116, 45, -306)
	publish("EVAC INBOUND", subLine, lzPos, 0)
	if radioLines then narratorExchange(radioLines) end
	task.delay(22, function()
		if step == stepNum and run == myRun then
			horde(lzPos, 3)
		end
	end)
end

---------------------------------------------------------------------------
-- The mission (TownStory)
---------------------------------------------------------------------------
-- the helicopter comes to the castle yard in the story, not to the hospital roof
local YARD = CFrame.new(120, 44.72, -306) * CFrame.Angles(0, math.rad(90), 0)
local function toCastle()
	local lz = points:FindFirstChild("EvacLZ")
	local ctr = lz and lz:FindFirstChild("Center")
	if not ctr then return end
	local d = YARD.Position + Vector3.new(0, 0.1, 0) - ctr.Position
	if d.Magnitude > 1 then
		for _, p in ipairs(lz:GetDescendants()) do if p:IsA("BasePart") then p.CFrame += d end end
		lz:SetAttribute("MapPos", ctr.Position)
		lz:SetAttribute("RequiresItem", nil) -- the story does not ask for a flare gun
	end
	workspace:SetAttribute("KestrelLanded", YARD)
	workspace:SetAttribute("KestrelRunH", 104)
	workspace:SetAttribute("KestrelOrbitH", 126)
end
local ch1Steps = require(script.Parent:WaitForChild("TownStory"))({
	props = props, setStep = setStep, publish = publish, horde = horde, hint = hintAll, exchange = narratorExchange, near = near, boss = runRaidBossFight, evac = openEvacStep, toCastle = toCastle,
	step = function() return step end, run = function() return run end, wait = waitWhileStep, target = function(p) workspace:SetAttribute("Campaign_Target", p) end,
})
local CHAPTER_STEPS = { ch1Steps }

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
	setWeather(chDef.weather or "rain", false)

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
		armed    = false,
		duration = 11.5,
	}
	currentHeliPayload = heliPayload
	heliDeployedAt = os.clock()
	campaignEvent:FireAllClients("heliDeploy", heliPayload)

	-- Synchronized Helicopter Insertion Radio Exchange
	task.delay(1.8, function()
		if run ~= myRun then return end
		narratorExchange({
			{ source = "air", callsign = "KESTREL 2", banner = "KESTREL 2", jp = "航空支援", mood = "air",
				text = "Kestrel Two on final, army gate, west end. Ropes in five." },
			{ narr = "oracle", banner = "88.8 · SHRINE", mood = "oracle", delay = 4.6,
				text = "Something in that town still has power. Light the screen at the arcade and someone may answer." },
			{ narr = "overseer", banner = "121.5 · LIVE", mood = "smug", delay = 5.2,
				text = "New faces on the main street! Smile. You are on air." },
		})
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

-- Studio QA hooks: QA_CampaignChapter and QA_CampaignJump (1..N)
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

print("[CampaignService] Active: one mission, " .. #ch1Steps .. " steps")
