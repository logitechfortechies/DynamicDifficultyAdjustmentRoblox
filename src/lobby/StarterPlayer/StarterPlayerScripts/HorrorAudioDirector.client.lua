-- HorrorAudioDirector
-- Layered 3-state dynamic horror soundscape & adaptive music system:
--   State 1 (EXPLORE)  : Eerie Japanese wind + low atmospheric ambience (+ cavern drone inside WardInteriors)
--   State 2 (COMBAT)   : Pulsing tension drone + chase percussion when spotted / enemies are close
--   State 3 (CLIMAX)   : Intense percussion & combat motif during Boss fight or active Extraction
-- All tracks use verified official Roblox audio assets and route through SoundService.TLN_Master
-- so the user's Master Volume slider in Settings controls them seamlessly.

local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local SoundService      = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local isLobby = false
do
	local ok, cfg = pcall(function()
		return require(ReplicatedStorage:WaitForChild("HorrorGame", 8):WaitForChild("Modules", 8):WaitForChild("PlaceConfig", 8))
	end)
	if ok and type(cfg) == "table" and cfg.isLobby then
		isLobby = cfg.isLobby()
	end
end

-- Verified official free Roblox Audio assets
local TRACK_DEFS = {
	wind = {
		id     = "rbxassetid://9114625552", -- Gods Wind Spooky Eerie 3 (ProSoundEffects)
		speed  = 0.94,
		vol    = isLobby and 0.14 or 0.20,
	},
	ambience = {
		id     = "rbxassetid://9112775175", -- Eerie Ambience 1 (ProSoundEffects)
		speed  = 0.96,
		vol    = isLobby and 0.10 or 0.17,
	},
	interior = {
		id     = "rbxassetid://9114795437", -- Hell Entrance 5 claustrophobic drone (ProSoundEffects)
		speed  = 0.88,
		vol    = 0.24,
	},
	tension = {
		id     = "rbxassetid://1843867314", -- Tension Repeat Drones 29 (APMOfficial)
		speed  = 1.0,
		vol    = 0.26,
	},
	combat = {
		id     = "rbxassetid://107651138576223", -- Night Fight 1 (APMOfficial)
		speed  = 1.0,
		vol    = 0.22,
	},
	climax = {
		id     = "rbxassetid://1841165092", -- Prepare to Attack (a) (APMOfficial)
		speed  = 1.0,
		vol    = 0.30,
	},
	drums = {
		id     = "rbxassetid://1846266639", -- Drama Drum (APMOfficial)
		speed  = 1.0,
		vol    = 0.24,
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
	-- In Lobby we only need ambient exploration layers
	if isLobby and key ~= "wind" and key ~= "ambience" then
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
	tracks[key] = { sound = s, base = def.vol, target = 0 }
end

-- Attach SoundGroup if SettingsController creates TLN_Master slightly after us
SoundService.ChildAdded:Connect(function(child)
	if child.Name == "TLN_Master" and child:IsA("SoundGroup") then
		for _, t in pairs(tracks) do
			t.sound.SoundGroup = child
		end
	end
end)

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
		if st == "Called" or st == "Inbound" or st == "Boarding" then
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
		if m:IsA("Model") then
			local hum = m:FindFirstChildOfClass("Humanoid")
			local hrp = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
			if hum and hum.Health > 0 and hrp then
				local d = (hrp.Position - pos).Magnitude
				if d < nearest then nearest = d end
				if d <= 68 then count += 1 end
			end
		end
	end
	return count, nearest
end

local currentState = "EXPLORE"
local combatHoldUntil = 0
local checkAccum = 0

_G.GetHorrorMusicState = function()
	return currentState
end

local function setTargets(state, insideInt, combatIntensity)
	currentState = state
	local menuDuck = (_G.MENU_OPEN == true or _G.HUB_OPEN == true) and 0.55 or 1.0
	if isLobby then
		if tracks.wind then tracks.wind.target = tracks.wind.base * menuDuck end
		if tracks.ambience then tracks.ambience.target = tracks.ambience.base * menuDuck end
		return
	end

	if state == "CLIMAX" then
		tracks.wind.target     = tracks.wind.base * 0.25 * menuDuck
		tracks.ambience.target = 0
		tracks.interior.target = insideInt and (tracks.interior.base * 0.35 * menuDuck) or 0
		tracks.tension.target  = tracks.tension.base * 0.30 * menuDuck
		tracks.combat.target   = 0
		tracks.climax.target   = tracks.climax.base * menuDuck
		tracks.drums.target    = tracks.drums.base * menuDuck
	elseif state == "COMBAT" then
		tracks.wind.target     = tracks.wind.base * 0.35 * menuDuck
		tracks.ambience.target = tracks.ambience.base * 0.20 * menuDuck
		tracks.interior.target = insideInt and (tracks.interior.base * 0.55 * menuDuck) or 0
		tracks.tension.target  = tracks.tension.base * menuDuck
		tracks.combat.target   = tracks.combat.base * math.clamp(combatIntensity, 0.35, 1.0) * menuDuck
		tracks.climax.target   = 0
		tracks.drums.target    = 0
	else -- EXPLORE
		tracks.wind.target     = tracks.wind.base * (insideInt and 0.35 or 1.0) * menuDuck
		tracks.ambience.target = tracks.ambience.base * (insideInt and 0.65 or 1.0) * menuDuck
		tracks.interior.target = insideInt and (tracks.interior.base * menuDuck) or 0
		tracks.tension.target  = 0
		tracks.combat.target   = 0
		tracks.climax.target   = 0
		tracks.drums.target    = 0
	end
end

RunService.Heartbeat:Connect(function(dt)
	checkAccum += dt
	if checkAccum >= 0.35 then
		checkAccum = 0
		local state = "EXPLORE"
		local insideInt = false
		local combatIntensity = 0
		if not isLobby then
			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local alive = hrp ~= nil and hum ~= nil and hum.Health > 0
			if alive then
				insideInt = isInsideInterior(hrp.Position)
				local bossHot = (_G.BOSS_ACTIVE == true) or (workspace:GetAttribute("WardBossActive") == true)
				if bossHot or isExtractionHot() then
					state = "CLIMAX"
				else
					local nearCount, nearest = countNearbyEnemies(hrp.Position)
					local now = os.clock()
					if nearCount > 0 then
						combatHoldUntil = now + 6.0
						combatIntensity = math.clamp((70 - nearest) / 45 + (nearCount - 1) * 0.18, 0.4, 1.0)
						state = "COMBAT"
					elseif now < combatHoldUntil then
						combatIntensity = 0.45
						state = "COMBAT"
					end
				end
			end
		end
		setTargets(state, insideInt, combatIntensity)
	end

	-- Smooth volume crossfade & lazy start/pause so silent tracks consume zero mixer cost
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
	end
end)
