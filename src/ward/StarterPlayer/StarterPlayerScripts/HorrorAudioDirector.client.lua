--!nocheck
-- HorrorAudioDirector (Unified Adaptive Japanese Wagakki OST & Horror Soundscape — Lobby & Yomikawa Ward)
-- Pure Traditional Japanese Wagakki Orchestra (Edition B, 9 tracks):
--   1. SANCTUARY  (Lobby)     : Kamiyama Shrine Calm (Shakuhachi, Koto, Shō, Orin) + soft night breeze
--   2. GACHA      (Lobby)     : Onmyō Reliquary Shrine (Kagura-suzu, Koto, Ryūteki) on Hub CASES tab
--   3. EXPLORE    (Ward)      : Yomikawa Yōkai Night Patrol (Shakuhachi, Biwa, Hichiriki) + wind
--   4. INTERIOR   (Ward)      : Kaidan Blackout Dark Ambient (Shō clusters, Orin, Kokyū) for interiors/BLACKOUT
--   5. COMBAT     (Ward)      : Hyakki Yagyō Horde/Combat (Jo-Ha-Kyū slow-to-fast Tsugaru/Taiko ramp)
--   6. BOSS       (Ward)      : Dual Boss Themes — Kurogane Shōgun (Horagai/Ō-daiko) & Yomi no Daitengu (Ryūteki/Shime)
--   7. EXTRACTION (Ward)      : Raijin 60s Exact Extraction Sprint (starts 0:00 on Calling/Inbound/Boarding)
--   8. DOWNED     (Ward)      : Last Breath 20s Exact Bleed-Out Cue (starts 0:00 when character Downed == true)
--
-- Routes through SoundService.TLN_Master (respecting Settings Master Volume) and softly ducks
-- when Menus/Ops Hub (except Gacha CASES showcase) or Signal 121.5 voice broadcasts are active.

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
-- PURE TRADITIONAL JAPANESE WAGAKKI OST (Edition B — audio/ost_japanese/*.mp3)
-- Any empty slot automatically falls back to verified official Roblox audio.
-- ============================================================================
local CUSTOM_OST = {
	sanctuary  = "rbxassetid://93542026760987",  -- 01_jp_kamiyama_shrine_calm.mp3       (Lobby Calm Sanctuary)
	explore    = "rbxassetid://125545614325023", -- 02_jp_shimokawa_yokai_explore.mp3    (Ward Gameplay Explore)
	combat     = "rbxassetid://113651097168909", -- 03_jp_horde_hyakki_yagyo.mp3         (Ward Horde / Combat Jo-Ha-Kyu)
	gacha      = "rbxassetid://108963703169785", -- 04_jp_onmyo_shrine_gacha.mp3         (Lobby Onmyo Reliquary / CASES)
	boss       = "rbxassetid://132921131234017", -- 05_jp_kurogane_shogun_boss.mp3       (Boss 1: Kurogane Shogun)
	boss_tengu = "rbxassetid://128628819487897", -- 06_jp_daitengu_storm_boss.mp3        (Boss 2: Yomi no Daitengu)
	extraction = "rbxassetid://123305745766135", -- 07_jp_raijin_extraction_60s.mp3      (60s Exact Extraction Sprint)
	interior   = "rbxassetid://94709873493067",  -- 08_jp_kaidan_blackout_ambient.mp3    (Ward Interiors & BLACKOUT)
	downed     = "rbxassetid://93869850303733",  -- 09_jp_downed_last_breath_20s.mp3     (20s Exact Downed Bleed-Out)
}

local function hasCustom(key)
	local id = CUSTOM_OST[key]
	return type(id) == "string" and id ~= ""
end

local function pickId(customKey, fallbackId)
	return hasCustom(customKey) and CUSTOM_OST[customKey] or fallbackId
end

local TRACK_DEFS = {
	wind = {
		id     = "rbxassetid://9114625552", -- Gods Wind Spooky Eerie 3 (ProSoundEffects)
		speed  = 0.94,
		vol    = isLobby and 0.07 or 0.11,
		looped = true,
	},
	sanctuary = {
		id     = pickId("sanctuary", "rbxassetid://1840784329"),
		speed  = hasCustom("sanctuary") and 1.0 or 0.92,
		vol    = hasCustom("sanctuary") and 0.34 or 0.18,
		looped = true,
	},
	gacha = {
		id     = pickId("gacha", "rbxassetid://1840784329"),
		speed  = 1.0,
		vol    = hasCustom("gacha") and 0.36 or 0.22,
		looped = true,
	},
	explore = {
		id     = pickId("explore", "rbxassetid://9112775175"),
		speed  = hasCustom("explore") and 1.0 or 0.96,
		vol    = hasCustom("explore") and 0.32 or 0.17,
		looped = true,
	},
	interior = {
		id     = pickId("interior", "rbxassetid://9114795437"),
		speed  = hasCustom("interior") and 1.0 or 0.88,
		vol    = hasCustom("interior") and 0.32 or 0.23,
		looped = true,
	},
	tension = {
		id     = "rbxassetid://1843867314", -- Fallback drone only when no custom combat track
		speed  = 1.0,
		vol    = hasCustom("combat") and 0 or 0.24,
		looped = true,
	},
	combat = {
		id     = pickId("combat", "rbxassetid://107651138576223"),
		speed  = 1.0,
		vol    = hasCustom("combat") and 0.38 or 0.23,
		looped = true,
	},
	boss = {
		id       = pickId("boss", "rbxassetid://1841165092"),
		speed    = 1.0,
		vol      = hasCustom("boss") and 0.42 or 0.30,
		looped   = true,
		fastFade = true,
	},
	boss_tengu = {
		id       = pickId("boss_tengu", pickId("boss", "rbxassetid://1841165092")),
		speed    = 1.0,
		vol      = hasCustom("boss_tengu") and 0.42 or 0.30,
		looped   = true,
		fastFade = true,
	},
	extraction = {
		id       = pickId("extraction", "rbxassetid://1841165092"),
		speed    = hasCustom("extraction") and 1.0 or 1.06,
		vol      = hasCustom("extraction") and 0.42 or 0.28,
		looped   = not hasCustom("extraction"),
		fastFade = true,
	},
	downed = {
		id       = pickId("downed", "rbxassetid://9114795437"),
		speed    = 1.0,
		vol      = hasCustom("downed") and 0.44 or 0.24,
		looped   = not hasCustom("downed"),
		fastFade = true,
	},
	drums = {
		id     = "rbxassetid://1846266639", -- Fallback drums only when no custom boss/extraction tracks
		speed  = 1.0,
		vol    = (hasCustom("boss") and hasCustom("extraction")) and 0 or 0.22,
		looped = true,
	},
}

local container = Instance.new("Folder")
container.Name = "TLN_HorrorAudio"
container.Parent = SoundService

-- (Jan 2 2027) the music has a group of its own under the master: Settings > Music
local function getMasterGroup()
	local g = SoundService:FindFirstChild("TLN_Master")
	if not (g and g:IsA("SoundGroup")) then return nil end
	local m = g:FindFirstChild("TLN_Music")
	if not m then m = Instance.new("SoundGroup") m.Name = "TLN_Music" m.Parent = g end
	return m
end

local tracks = {}
for key, def in pairs(TRACK_DEFS) do
	if isLobby and key ~= "wind" and key ~= "sanctuary" and key ~= "gacha" then
		continue
	end
	if not isLobby and (key == "sanctuary" or key == "gacha") then
		continue
	end
	local s = Instance.new("Sound")
	s.Name = "Track_" .. key
	s.SoundId = def.id
	s.Looped = def.looped ~= false
	s.PlaybackSpeed = def.speed
	s.Volume = 0
	s.SoundGroup = getMasterGroup()
	s.Parent = container
	local entry = {
		sound       = s,
		base        = def.vol,
		baseSpeed   = def.speed,
		target      = 0,
		targetSpeed = def.speed,
		looped      = def.looped ~= false,
		fastFade    = def.fastFade == true,
		ended       = false,
	}
	if not entry.looped then
		s.Ended:Connect(function()
			entry.ended = true
		end)
	end
	tracks[key] = entry
end

-- (Jan 2 2027) playlists: jazz in the lobby, festival at the cases, the town, and every army its own music in the War
local Ost = require(HG:WaitForChild("Modules"):WaitForChild("Ost"))
local lists = {}
if isLobby then
	lists.lobby = Ost.player(container, getMasterGroup(), 0.34, "List_lobby")
	lists.gacha = Ost.player(container, getMasterGroup(), 0.36, "List_gacha")
	lists.lobby:set(Ost.LIST.lobby, true)
	lists.gacha:set(Ost.LIST.gacha, true)
else
	lists.ward = Ost.player(container, getMasterGroup(), 0.32, "List_ward")
	lists.ward:set(Ost.LIST.ward, true)
	lists.war = Ost.player(container, getMasterGroup(), 0.42, "List_war")
	lists.war.rate = 0.7
	workspace:GetAttributeChangedSignal("War_Battle"):Connect(function() lists.war:skip() end)
end
SoundService.ChildAdded:Connect(function(child)
	if child.Name == "TLN_Master" and child:IsA("SoundGroup") then
		for _, t in pairs(tracks) do
			t.sound.SoundGroup = getMasterGroup()
		end
		for _, p in pairs(lists) do p.sound.SoundGroup = getMasterGroup() end
	end
end)

local function restartTrack(key)
	local t = tracks[key]
	if not t then return end
	t.ended = false
	pcall(function()
		t.sound.TimePosition = 0
		if not t.sound.IsPlaying then
			t.sound:Play()
		end
	end)
end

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
local prevState = currentState
local bossPhase = 1
local activeBossId = "Shogun"
local combatHoldUntil = 0
local lastCombatAt = -999
local checkAccum = 0
local wasHordeOn = false
local downedCycleActive = false
local bossCycleActive = false
local extractionCycleActive = false

local function detectBossId()
	local attrId = workspace:GetAttribute("WardBossId")
	if type(attrId) == "string" and attrId ~= "" then
		return attrId
	end
	local enemies = workspace:FindFirstChild("Enemies")
	if enemies then
		for _, m in ipairs(enemies:GetChildren()) do
			if m:IsA("Model") and m:GetAttribute("AIState") ~= "Dead" then
				local bid = m:GetAttribute("BossId")
				if type(bid) == "string" and bid ~= "" then
					return bid
				end
				if m:GetAttribute("IsBoss") == true then
					local nm = string.lower(m.Name)
					if string.find(nm, "tengu", 1, true) then
						return "Tengu"
					end
					return "Shogun"
				end
			end
		end
	end
	return activeBossId
end

if not isLobby and HG then
	local remotes = HG:FindFirstChild("Remotes")
	local bossRem = remotes and remotes:FindFirstChild("BossEvent")
	if bossRem and bossRem:IsA("RemoteEvent") then
		bossRem.OnClientEvent:Connect(function(action, data)
			if action == "Spawn" then
				bossPhase = 1
				if data and type(data.bossId) == "string" and data.bossId ~= "" then
					activeBossId = data.bossId
				else
					activeBossId = "Shogun"
				end
				bossCycleActive = true
				restartTrack(activeBossId == "Tengu" and "boss_tengu" or "boss")
				if not hasCustom("boss") then
					playStinger("rbxassetid://1846266639", 0.34, 0.72)
				end
			elseif action == "Phase" then
				if data and type(data.bossId) == "string" and data.bossId ~= "" then
					activeBossId = data.bossId
				end
				if data and data.phase == 2 then
					bossPhase = 2
					if not hasCustom("boss") then
						playStinger("rbxassetid://1846266639", 0.38, 0.90)
					end
				end
			elseif action == "Defeated" then
				bossPhase = 1
				activeBossId = "Shogun"
				bossCycleActive = false
			end
		end)
	end

	workspace:GetAttributeChangedSignal("WardEvent"):Connect(function()
		local ev = tostring(workspace:GetAttribute("WardEvent") or ""):upper()
		if ev == "BLACKOUT" and not hasCustom("interior") then
			playStinger("rbxassetid://9114795437", 0.26, 0.65)
		end
	end)
end

_G.GetHorrorMusicState = function()
	return currentState
end

_G.SetCustomOST = function(key, assetId, volume)
	local t = tracks[key]
	if not t then return false, "Unknown track key: " .. tostring(key) end
	t.sound:Stop()
	t.sound.SoundId = tostring(assetId)
	t.ended = false
	if type(volume) == "number" then t.base = volume end
	if t.target > 0.004 then pcall(function() t.sound:Play() end) end
	return true, "Updated " .. tostring(key)
end

local function titleUp() -- the title screen keeps the shrine piece
	local g = player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("MainMenuGui")
	return g ~= nil and g.Enabled and _G.MENU_OPEN == true and _G.HUB_OPEN ~= true
end
local function warMusic(radioDuck) -- loud at the class screen, at the end of a battle and in its last minutes, soft while you fight
	local list = Ost.WAR[player:GetAttribute("WarArmy") or ""] or Ost.WAR.Sakura
	lists.war:set(list)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local left = (tonumber(workspace:GetAttribute("War_EndsAt")) or math.huge) - workspace:GetServerTimeNow()
	local want = 0.4
	if workspace:GetAttribute("War_Kind") == "swarm" then want = workspace:GetAttribute("War_SwarmPhase") == "go" and 0.35 or 0.85 left = math.huge end
	if workspace:GetAttribute("War_State") == "over" then want = 1
	elseif _G.OVERLAY_OPEN == true or not hum or not player:GetAttribute("WarSpawnedAt") then want = 0.9
	elseif left < (workspace:GetAttribute("War_Kind") == "assault" and 60 or 120) then want = 0.85 end
	lists.war.want = want * radioDuck
end
local function zeroAll()
	for _, p in pairs(lists) do p.want = 0 end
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
		zeroAll()
		if state == "GACHA" and tracks.gacha then
			lists.gacha.want = radioDuck
			if tracks.wind then tracks.wind.target = tracks.wind.base * 0.25 * radioDuck end
		else
			if titleUp() then tracks.sanctuary.target = tracks.sanctuary.base * radioDuck else lists.lobby.want = duck end
			if tracks.wind then tracks.wind.target = tracks.wind.base * duck end
		end
		return
	end

	zeroAll()
	if workspace:GetAttribute("MatchMode") == "War" and state ~= "DOWNED" then
		warMusic(radioDuck)
		tracks.wind.target = tracks.wind.base * 0.5 * duck
		return
	end
	local claustro = insideInt or blackout

	if state == "DOWNED" then
		local ended = tracks.downed and tracks.downed.ended
		if tracks.downed then
			tracks.downed.target = ended and 0 or (tracks.downed.base * duck)
		end
		tracks.interior.target = tracks.interior.base * (ended and 0.65 or 0.30) * duck
	elseif state == "BOSS" then
		local bossTrack = (activeBossId == "Tengu" and tracks.boss_tengu) or tracks.boss
		tracks.interior.target  = claustro and (tracks.interior.base * 0.20 * duck) or 0
		bossTrack.target        = bossTrack.base * (bossPhase >= 2 and 1.06 or 1.0) * duck
		bossTrack.targetSpeed   = bossTrack.baseSpeed * (bossPhase >= 2 and 1.035 or 1.0)
		tracks.drums.target     = hasCustom("boss") and 0 or (tracks.drums.base * duck)
	elseif state == "EXTRACTION" then
		local ended = tracks.extraction and tracks.extraction.ended
		tracks.extraction.target = ended and 0 or (tracks.extraction.base * duck)
		tracks.interior.target   = ended and (tracks.interior.base * 0.42 * duck) or 0
		tracks.drums.target      = hasCustom("extraction") and 0 or (tracks.drums.base * 0.9 * duck)
	elseif state == "COMBAT" then
		local ci = math.clamp(combatIntensity, 0.55, 1.0)
		tracks.wind.target       = tracks.wind.base * 0.25 * duck
		tracks.explore.target    = hasCustom("combat") and 0 or (tracks.explore.base * 0.18 * duck)
		tracks.interior.target   = claustro and (tracks.interior.base * 0.35 * duck) or 0
		tracks.tension.target    = tracks.tension.base * ci * duck
		tracks.combat.target     = tracks.combat.base * ci * duck
	else -- EXPLORE
		tracks.wind.target       = tracks.wind.base * (insideInt and 0.30 or 1.0) * duck
		lists.ward.want          = (claustro and 0.45 or 1.0) * duck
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

		if isLobby then
			if _G.HUB_OPEN == true and _G.HUB_TAB == "CASES" then
				state = "GACHA"
			else
				state = "SANCTUARY"
			end
		else
			blackout = tostring(workspace:GetAttribute("WardEvent") or ""):upper() == "BLACKOUT"
			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local alive = hrp ~= nil and hum ~= nil and hum.Health > 0
			local isDowned = alive and char:GetAttribute("Downed") == true
			local bossHot = alive and ((_G.BOSS_ACTIVE == true) or (workspace:GetAttribute("WardBossActive") == true))
			local extractHot = alive and isExtractionHot()
			local hordeOn = alive and (workspace:GetAttribute("HordeActive") == true)

			if not isDowned then downedCycleActive = false end
			if not bossHot then
				bossCycleActive = false
				bossPhase = 1
			end
			if not extractHot then extractionCycleActive = false end

			if alive then
				insideInt = isInsideInterior(hrp.Position)
				local now = os.clock()

				if isDowned then
					state = "DOWNED"
					if not downedCycleActive then
						downedCycleActive = true
						restartTrack("downed")
					end
				elseif bossHot then
					state = "BOSS"
					if not bossCycleActive then
						bossCycleActive = true
						activeBossId = detectBossId()
						restartTrack(activeBossId == "Tengu" and "boss_tengu" or "boss")
					end
				elseif extractHot then
					state = "EXTRACTION"
					if not extractionCycleActive then
						extractionCycleActive = true
						restartTrack("extraction")
						if not hasCustom("extraction") then
							playStinger("rbxassetid://1846266639", 0.30, 1.15)
						end
					end
				else
					local nearCount, nearest = countNearbyEnemies(hrp.Position)
					local dirPeak = workspace:GetAttribute("DirectorPhase") == "Peak"
					if nearCount > 0 or hordeOn or dirPeak then
						combatHoldUntil = now + 6.5
						local baseI = nearCount > 0 and ((72 - nearest) / 45 + (nearCount - 1) * 0.16) or 0.65
						if hordeOn then baseI = math.max(baseI, 0.90) end
						if dirPeak then baseI = math.max(baseI, 0.78) end
						combatIntensity = math.clamp(baseI, 0.55, 1.0)
						state = "COMBAT"
					elseif now < combatHoldUntil then
						combatIntensity = 0.55
						state = "COMBAT"
					end

					if state == "COMBAT" then
						if (hordeOn and not wasHordeOn) or (prevState ~= "COMBAT" and (now - lastCombatAt) > 12) then
							restartTrack("combat")
						end
						lastCombatAt = now
					end
				end
			end
			wasHordeOn = hordeOn
		end

		prevState = state
		setTargets(state, insideInt, blackout, combatIntensity)
	end

	for _, p in pairs(lists) do p:step(dt, p.want or 0) end
	local slowAlpha = math.clamp(dt * 1.8, 0, 1)
	local fastAlpha = math.clamp(dt * 4.2, 0, 1)
	for _, t in pairs(tracks) do
		local s = t.sound
		local cur = s.Volume
		local tgt = t.target
		if tgt > 0.004 and not s.IsPlaying and not t.ended then
			pcall(function() s:Play() end)
		end
		local alpha = (t.fastFade and tgt > cur) and fastAlpha or slowAlpha
		local nextVol = cur + (tgt - cur) * alpha
		if nextVol < 0.002 and tgt == 0 then
			nextVol = 0
			if s.IsPlaying then pcall(function() s:Pause() end) end
		end
		s.Volume = nextVol
		if math.abs(s.PlaybackSpeed - t.targetSpeed) > 0.002 then
			s.PlaybackSpeed = s.PlaybackSpeed + (t.targetSpeed - s.PlaybackSpeed) * slowAlpha
		end
	end
end)

-- (music 1) Jan 2 2027

-- (swarm 1) Jan 2 2027
