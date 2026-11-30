--!nocheck
-- HorrorAudioDirector (Unified Adaptive OST & Horror Soundscape — Lobby & Shimokawa Ward)
-- Dynamic 6-state Japanese survival-horror music director:
--   1. SANCTUARY  (Lobby)     : Calm Kamiyama Shrine safe-room theme + soft night breeze
--   2. EXPLORE    (Ward)      : Eerie Shimokawa night patrol + wind (+ blackout/interior claustrophobia)
--   3. COMBAT     (Ward)      : Driving tactical horror pulse reactive to nearby enemies, DirectorPhase & HordeActive
--   4. BOSS       (Ward)      : Dedicated Kurogane no Oni theme (escalates dynamically on Boss Phase 2!)
--   5. EXTRACTION (Ward)      : Urgent Final Evac theme (fixed to trigger immediately on State == "Calling"!)
--   6. STINGERS   (Ward)      : Subtle one-shot cues for Blackout, Boss Spawn/Phase 2/Defeated, Extraction Called
--
-- Routes through SoundService.TLN_Master (respecting Settings Master Volume) and softly ducks
-- when Menus/Ops Hub or Signal 121.5 voice broadcasts are active.

local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local SoundService      = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local HG     = ReplicatedStorage:WaitForChild("HorrorGame", 10)

local isLobby = false
do
	local ok, cfg = pcall(function()
		return require(HG:WaitForChild("Modules", 8):WaitForChild("PlaceConfig", 8))
	end)
	if ok and type(cfg) == "table" and cfg.isLobby then
		isLobby = cfg.isLobby()
	end
end

-- ============================================================================
-- CUSTOM RETRO JAPANESE OST SLOTS (Lyria 3.5 — Tools/generate_ost.py)
-- Paste uploaded rbxassetid://... IDs here after previewing audio/ost/*.mp3.
-- Any empty slot automatically falls back to verified official Roblox audio.
-- ============================================================================
local CUSTOM_OST = {
	sanctuary  = "", -- 01_kamiyama_sanctuary.mp3   (Lobby Safe Room)
	explore    = "", -- 02_shimokawa_night_patrol.mp3 (Ward Explore / BuildUp)
	combat     = "", -- 03_alley_contact_horde.mp3  (Ward Combat / Peak / Horde)
	boss       = "", -- 04_kurogane_no_oni_boss.mp3 (Kurogane no Oni Boss)
	extraction = "", -- 05_final_evac_raijin.mp3    (Final Evac / Extraction)
	interior   = "", -- 06_ward_blackout_interior.mp3 (Ward Interiors & BLACKOUT)
}

local function hasCustom(key)
	local id = CUSTOM_OST[key]
	return type(id) == "string" and id ~= ""
end

local function pickId(customKey, fallbackId)
	return hasCustom(customKey) and CUSTOM_OST[customKey] or fallbackId
end

-- Verified official free Roblox Audio fallbacks + Custom OST overrides
local TRACK_DEFS = {
	wind = {
		id    = "rbxassetid://9114625552", -- Gods Wind Spooky Eerie 3 (ProSoundEffects)
		speed = 0.94,
		vol   = isLobby and 0.11 or 0.18,
	},
	sanctuary = {
		id    = pickId("sanctuary", "rbxassetid://1840784329"), -- Custom Kamiyama Sanctuary / fallback: Far East (A) (APMOfficial)
		speed = hasCustom("sanctuary") and 1.0 or 0.92,
		vol   = hasCustom("sanctuary") and 0.30 or 0.18,
	},
	explore = {
		id    = pickId("explore", "rbxassetid://9112775175"), -- Custom Night Patrol / fallback: Eerie Ambience 1 (ProSoundEffects)
		speed = hasCustom("explore") and 1.0 or 0.96,
		vol   = hasCustom("explore") and 0.28 or 0.17,
	},
	interior = {
		id    = pickId("interior", "rbxassetid://9114795437"), -- Custom Blackout/Interior / fallback: Hell Entrance 5 (ProSoundEffects)
		speed = hasCustom("interior") and 1.0 or 0.88,
		vol   = hasCustom("interior") and 0.26 or 0.23,
	},
	tension = {
		id    = "rbxassetid://1843867314", -- Tension Repeat Drones 29 (APMOfficial)
		speed = 1.0,
		vol   = hasCustom("combat") and 0.08 or 0.24,
	},
	combat = {
		id    = pickId("combat", "rbxassetid://107651138576223"), -- Custom Alley Contact / fallback: Night Fight 1 (APMOfficial)
		speed = 1.0,
		vol   = hasCustom("combat") and 0.34 or 0.23,
	},
	boss = {
		id    = pickId("boss", "rbxassetid://1841165092"), -- Custom Kurogane Boss / fallback: Prepare to Attack (a) (APMOfficial)
		speed = 1.0,
		vol   = hasCustom("boss") and 0.38 or 0.30,
	},
	extraction = {
		id    = pickId("extraction", "rbxassetid://1841165092"), -- Custom Final Evac / fallback: Prepare to Attack (a) (APMOfficial)
		speed = hasCustom("extraction") and 1.0 or 1.06,
		vol   = hasCustom("extraction") and 0.36 or 0.28,
	},
	drums = {
		id    = "rbxassetid://1846266639", -- Drama Drum (APMOfficial)
		speed = 1.0,
		vol   = (hasCustom("boss") and hasCustom("extraction")) and 0.08 or 0.22,
	},
}

local container = Instance.new("Folder")
container.Name = "TLN_HorrorAudio"
container.Parent = SoundService

local function getMasterGroup()
	local g = SoundService:FindFirstChild("TLN_Master")
	if g and g:IsA("SoundGroup") then return g end
	return nil
end

local tracks = {}
for key, def in pairs(TRACK_DEFS) do
	-- In Lobby we only need Sanctuary music + soft shrine wind
	if isLobby and key ~= "wind" and key ~= "sanctuary" then
		continue
	end
	if not isLobby and key == "sanctuary" then
		continue
	end
	local s = Instance.new("Sound")
	s.Name = "Track_" .. key
	s.SoundId = def.id
	s.Looped = true
	s.PlaybackSpeed = def.speed
	s.Volume = 0
	s.SoundGroup = getMasterGroup()
	s.Parent = container
	tracks[key] = { sound = s, base = def.vol, baseSpeed = def.speed, target = 0, targetSpeed = def.speed }
end

SoundService.ChildAdded:Connect(function(child)
	if child.Name == "TLN_Master" and child:IsA("SoundGroup") then
		for _, t in pairs(tracks) do
			t.sound.SoundGroup = child
		end
	end
end)

-- One-shot subtle event stinger helper
local function playStinger(soundId, vol, speed)
	if isLobby then return end
	local s = Instance.new("Sound")
	s.Name = "TLN_Stinger"
	s.SoundId = soundId
	s.Volume = vol or 0.28
	s.PlaybackSpeed = speed or 1.0
	s.SoundGroup = getMasterGroup()
	s.Parent = container
	pcall(function() s:Play() end)
	s.Ended:Once(function() s:Destroy() end)
	task.delay(6, function() if s.Parent then s:Destroy() end end)
end

-- Cache WardInteriors bounding boxes once (static geometry)
local interiorBoxes = {}
local function refreshInteriors()
	table.clear(interiorBoxes)
	local wi = workspace:FindFirstChild("WardInteriors")
	if not wi then return end
	for _, m in ipairs(wi:GetChildren()) do
		if m:IsA("Model") then
			local ok, cf, sz = pcall(function() return m:GetBoundingBox() end)
			if ok and cf and sz then
				table.insert(interiorBoxes, { cf = cf, half = sz * 0.5 + Vector3.new(2, 2, 2) })
			end
		end
	end
end
if not isLobby then
	task.defer(refreshInteriors)
end

local function isInsideInterior(pos)
	for _, box in ipairs(interiorBoxes) do
		local rel = box.cf:PointToObjectSpace(pos)
		if math.abs(rel.X) <= box.half.X and math.abs(rel.Y) <= box.half.Y and math.abs(rel.Z) <= box.half.Z then
			return true
		end
	end
	return false
end

local function isExtractionHot()
	local ep = workspace:FindFirstChild("ExtractionPoints")
	if not ep then return false end
	for _, c in ipairs(ep:GetChildren()) do
		local st = tostring(c:GetAttribute("State") or "")
		-- Fixed: ExtractionService uses "Calling" and "Boarding" (also keep "Called"/"Inbound" for compatibility)
		if st == "Calling" or st == "Called" or st == "Inbound" or st == "Boarding" then
			return true
		end
	end
	return false
end

local function countNearbyEnemies(pos)
	local enemies = workspace:FindFirstChild("Enemies")
	if not enemies then return 0, math.huge end
	local count, nearest = 0, math.huge
	for _, m in ipairs(enemies:GetChildren()) do
		if m:IsA("Model") and m:GetAttribute("AIState") ~= "Dead" then
			local hum = m:FindFirstChildOfClass("Humanoid")
			local hrp = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
			if hum and hum.Health > 0 and hrp then
				local d = (hrp.Position - pos).Magnitude
				if d < nearest then nearest = d end
				if d <= 72 then count += 1 end
			end
		end
	end
	return count, nearest
end

local function isOverseerSpeaking()
	local pg = player:FindFirstChild("PlayerGui")
	local ov = pg and pg:FindFirstChild("OverseerHudGui")
	local card = ov and ov:FindFirstChild("BroadcasterCard")
	return card ~= nil and card.Visible == true
end

local currentState = isLobby and "SANCTUARY" or "EXPLORE"
local bossPhase = 1
local combatHoldUntil = 0
local checkAccum = 0
local wasExtractionHot = false

-- Listen to BossEvent & WardEvent for dynamic phase escalation and stingers
if not isLobby and HG then
	local remotes = HG:FindFirstChild("Remotes")
	local bossRem = remotes and remotes:FindFirstChild("BossEvent")
	if bossRem and bossRem:IsA("RemoteEvent") then
		bossRem.OnClientEvent:Connect(function(action, data)
			if action == "Spawn" then
				bossPhase = 1
				playStinger("rbxassetid://1846266639", 0.34, 0.72)
			elseif action == "Phase" and data and data.phase == 2 then
				bossPhase = 2
				playStinger("rbxassetid://1846266639", 0.38, 0.90)
			elseif action == "Defeated" then
				bossPhase = 1
			end
		end)
	end

	workspace:GetAttributeChangedSignal("WardEvent"):Connect(function()
		local ev = tostring(workspace:GetAttribute("WardEvent") or ""):upper()
		if ev == "BLACKOUT" then
			playStinger("rbxassetid://9114795437", 0.26, 0.65)
		end
	end)
end

_G.GetHorrorMusicState = function()
	return currentState
end

-- Live hot-swap helper for previewing uploaded custom OST IDs during Studio playtests
_G.SetCustomOST = function(key, assetId, volume)
	local t = tracks[key]
	if not t then return false, "Unknown track key: " .. tostring(key) end
	t.sound:Stop()
	t.sound.SoundId = tostring(assetId)
	if type(volume) == "number" then t.base = volume end
	if t.target > 0.004 then pcall(function() t.sound:Play() end) end
	return true, "Updated " .. tostring(key)
end

local function zeroAll()
	for _, t in pairs(tracks) do
		t.target = 0
		t.targetSpeed = t.baseSpeed
	end
end

local function setTargets(state, insideInt, blackout, combatIntensity)
	currentState = state
	local menuDuck = (_G.MENU_OPEN == true or _G.HUB_OPEN == true) and 0.55 or 1.0
	local radioDuck = isOverseerSpeaking() and 0.72 or 1.0
	local duck = menuDuck * radioDuck

	if isLobby then
		if tracks.sanctuary then tracks.sanctuary.target = tracks.sanctuary.base * menuDuck end
		if tracks.wind then tracks.wind.target = tracks.wind.base * menuDuck end
		return
	end

	zeroAll()
	local claustro = insideInt or blackout

	if state == "BOSS" then
		tracks.wind.target       = tracks.wind.base * 0.20 * duck
		tracks.interior.target   = claustro and (tracks.interior.base * 0.25 * duck) or 0
		tracks.boss.target       = tracks.boss.base * duck
		tracks.boss.targetSpeed  = tracks.boss.baseSpeed * (bossPhase >= 2 and 1.045 or 1.0)
		tracks.drums.target      = hasCustom("boss") and (bossPhase >= 2 and tracks.drums.base * duck or 0) or (tracks.drums.base * duck)
	elseif state == "EXTRACTION" then
		tracks.wind.target       = tracks.wind.base * 0.25 * duck
		tracks.extraction.target = tracks.extraction.base * duck
		tracks.drums.target      = hasCustom("extraction") and 0 or (tracks.drums.base * 0.9 * duck)
	elseif state == "COMBAT" then
		local ci = math.clamp(combatIntensity, 0.40, 1.0)
		tracks.wind.target       = tracks.wind.base * 0.30 * duck
		tracks.explore.target    = hasCustom("combat") and 0 or (tracks.explore.base * 0.18 * duck)
		tracks.interior.target   = claustro and (tracks.interior.base * 0.45 * duck) or 0
		tracks.tension.target    = tracks.tension.base * ci * duck
		tracks.combat.target     = tracks.combat.base * ci * duck
	else -- EXPLORE
		tracks.wind.target       = tracks.wind.base * (insideInt and 0.32 or 1.0) * duck
		tracks.explore.target    = tracks.explore.base * (claustro and 0.55 or 1.0) * duck
		tracks.interior.target   = claustro and (tracks.interior.base * duck) or 0
	end
end

RunService.Heartbeat:Connect(function(dt)
	checkAccum += dt
	if checkAccum >= 0.35 then
		checkAccum = 0
		local state = isLobby and "SANCTUARY" or "EXPLORE"
		local insideInt = false
		local blackout = false
		local combatIntensity = 0

		if not isLobby then
			blackout = tostring(workspace:GetAttribute("WardEvent") or ""):upper() == "BLACKOUT"
			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local alive = hrp ~= nil and hum ~= nil and hum.Health > 0

			if alive then
				insideInt = isInsideInterior(hrp.Position)
				local bossHot = (_G.BOSS_ACTIVE == true) or (workspace:GetAttribute("WardBossActive") == true)
				local extractHot = isExtractionHot()
				if extractHot and not wasExtractionHot then
					playStinger("rbxassetid://1846266639", 0.30, 1.15)
				end
				wasExtractionHot = extractHot

				if bossHot then
					state = "BOSS"
				elseif extractHot then
					state = "EXTRACTION"
				else
					bossPhase = 1
					local nearCount, nearest = countNearbyEnemies(hrp.Position)
					local hordeOn = workspace:GetAttribute("HordeActive") == true
					local dirPeak = workspace:GetAttribute("DirectorPhase") == "Peak"
					local now = os.clock()
					if nearCount > 0 or hordeOn or dirPeak then
						combatHoldUntil = now + 6.5
						local baseI = nearCount > 0 and ((72 - nearest) / 45 + (nearCount - 1) * 0.16) or 0.55
						if hordeOn then baseI = math.max(baseI, 0.85) end
						if dirPeak then baseI = math.max(baseI, 0.72) end
						combatIntensity = math.clamp(baseI, 0.42, 1.0)
						state = "COMBAT"
					elseif now < combatHoldUntil then
						combatIntensity = 0.45
						state = "COMBAT"
					end
				end
			end
		end

		setTargets(state, insideInt, blackout, combatIntensity)
	end

	-- Smooth volume & playback-speed crossfade; pause silent tracks so idle layers cost zero CPU
	local lerpAlpha = math.clamp(dt * 1.8, 0, 1)
	for _, t in pairs(tracks) do
		local s = t.sound
		local cur = s.Volume
		local tgt = t.target
		if tgt > 0.004 and not s.IsPlaying then
			pcall(function() s:Play() end)
		end
		local nextVol = cur + (tgt - cur) * lerpAlpha
		if nextVol < 0.002 and tgt == 0 then
			nextVol = 0
			if s.IsPlaying then pcall(function() s:Pause() end) end
		end
		s.Volume = nextVol
		if math.abs(s.PlaybackSpeed - t.targetSpeed) > 0.002 then
			s.PlaybackSpeed = s.PlaybackSpeed + (t.targetSpeed - s.PlaybackSpeed) * lerpAlpha
		end
	end
end)
