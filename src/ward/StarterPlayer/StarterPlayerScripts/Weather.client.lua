-- Weather (client): Advanced dynamic weather FX driven by ReplicatedStorage.Weather (WeatherService).
--  * Smoothly scales rain density, wind slant, and splash ripples by weather state.
--  * Automatically detects roofs & under-bridge shelters (disables rain particles & muffles storm audio!).
--  * Renders 3D forked sky lightning bolts + camera flash + distance-delayed rolling thunder SFX.
--  * Spawns floating crimson/dark Kegare mist spores during KegareMist in the Ward.
--  * Preserves Flicker street lamps, Siren beacons, and FireLight torches.

local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local TweenService      = game:GetService("TweenService")
local SoundService      = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local weatherFolder = ReplicatedStorage:WaitForChild("Weather", 15)
local strikeRemote = weatherFolder and weatherFolder:WaitForChild("LightningStrike", 10)

---------------------------------------------------------------------------
-- 1. Rain + Ground Splash + Kegare Spores Emitters
---------------------------------------------------------------------------
local rainPart = Instance.new("Part")
rainPart.Name = "RainEmitter"
rainPart.Anchored = true; rainPart.CanCollide = false; rainPart.CanQuery = false; rainPart.CanTouch = false
rainPart.Transparency = 1; rainPart.Size = Vector3.new(150, 1, 150)
rainPart.Parent = camera

local rain = Instance.new("ParticleEmitter")
rain.Name = "Rain"
rain.Texture = "rbxasset://textures/particles/sparkles_main.dds"
rain.Color = ColorSequence.new(Color3.fromRGB(196, 208, 226))
rain.LightEmission = 0.12; rain.LightInfluence = 0.68
rain.Size = NumberSequence.new(0.14); rain.Squash = NumberSequence.new(2.8)
rain.Transparency = NumberSequence.new(0.48)
rain.Orientation = Enum.ParticleOrientation.VelocityParallel
rain.EmissionDirection = Enum.NormalId.Bottom
rain.Lifetime = NumberRange.new(0.75, 0.95)
rain.Rate = 600
rain.Speed = NumberRange.new(95, 120)
rain.SpreadAngle = Vector2.new(4, 4)
rain.Acceleration = Vector3.new(8, -32, 4)
rain.Parent = rainPart

-- Ground splash mist around player feet when raining outdoors
local splashPart = Instance.new("Part")
splashPart.Name = "RainSplashEmitter"
splashPart.Anchored = true; splashPart.CanCollide = false; splashPart.CanQuery = false; splashPart.CanTouch = false
splashPart.Transparency = 1; splashPart.Size = Vector3.new(52, 0.5, 52)
splashPart.Parent = camera

local splash = Instance.new("ParticleEmitter")
splash.Name = "Splash"
splash.Texture = "rbxasset://textures/particles/smoke_main.dds"
splash.Color = ColorSequence.new(Color3.fromRGB(175, 190, 210))
splash.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1.3) })
splash.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.72), NumberSequenceKeypoint.new(1, 1) })
splash.Lifetime = NumberRange.new(0.25, 0.45)
splash.Rate = 45
splash.Speed = NumberRange.new(1.5, 3.5)
splash.EmissionDirection = Enum.NormalId.Top
splash.Enabled = false
splash.Parent = splashPart

-- Floating Kegare spores during KegareMist weather
local sporePart = Instance.new("Part")
sporePart.Name = "KegareSporeEmitter"
sporePart.Anchored = true; sporePart.CanCollide = false; sporePart.CanQuery = false; sporePart.CanTouch = false
sporePart.Transparency = 1; sporePart.Size = Vector3.new(80, 22, 80)
sporePart.Parent = camera

local spores = Instance.new("ParticleEmitter")
spores.Name = "KegareSpores"
spores.Texture = "rbxasset://textures/particles/sparkles_main.dds"
spores.Color = ColorSequence.new(Color3.fromRGB(220, 48, 86), Color3.fromRGB(115, 22, 65))
spores.LightEmission = 0.85
spores.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.16), NumberSequenceKeypoint.new(0.5, 0.28), NumberSequenceKeypoint.new(1, 0.05) })
spores.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.25), NumberSequenceKeypoint.new(1, 1) })
spores.Lifetime = NumberRange.new(3.5, 6.5)
spores.Rate = 40
spores.Speed = NumberRange.new(1.2, 3.2)
spores.SpreadAngle = Vector2.new(180, 180)
spores.Acceleration = Vector3.new(1.5, 1.2, -1.0)
spores.Enabled = false
spores.Parent = sporePart

---------------------------------------------------------------------------
-- 2. Dynamic Roof-Muffled Rain & Wind Audio
---------------------------------------------------------------------------
local rainSound = Instance.new("Sound")
rainSound.Name = "WeatherRainLoop"
rainSound.SoundId = "rbxassetid://9112854440" -- gentle rain ambience
rainSound.Looped = true; rainSound.Volume = 0
local muffleEq = Instance.new("EqualizerSoundEffect")
muffleEq.HighGain = 0; muffleEq.MidGain = 0; muffleEq.LowGain = 0
muffleEq.Parent = rainSound
rainSound.Parent = SoundService
pcall(function() rainSound:Play() end)

local weatherTint = Instance.new("ColorCorrectionEffect")
weatherTint.Name = "WeatherGrade"
weatherTint.Brightness = 0; weatherTint.Contrast = 0; weatherTint.Saturation = 0
weatherTint.TintColor = Color3.new(1, 1, 1)
weatherTint.Parent = camera

---------------------------------------------------------------------------
-- 3. Continuous Weather Interpolation + Overhead Roof / Bridge Detection
---------------------------------------------------------------------------
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local groundRay = RaycastParams.new()
groundRay.FilterType = Enum.RaycastFilterType.Exclude

local indoorCheck = 0
local isUnderRoof = false
local curRate, curWindX, curWindZ, curKegare = 400, 6, 3, 0

RunService.RenderStepped:Connect(function(dt)
	local p = camera.CFrame.Position
	rainPart.CFrame = CFrame.new(p.X, p.Y + 45, p.Z)
	sporePart.CFrame = CFrame.new(p.X, p.Y + 4, p.Z)

	local targetRate = weatherFolder and tonumber(weatherFolder:GetAttribute("RainRate")) or 600
	local targetWX   = weatherFolder and tonumber(weatherFolder:GetAttribute("WindX")) or 8
	local targetWZ   = weatherFolder and tonumber(weatherFolder:GetAttribute("WindZ")) or 4
	local targetKeg  = weatherFolder and tonumber(weatherFolder:GetAttribute("KegareTint")) or 0
	local rainOff    = _G.TLN_SETTINGS and _G.TLN_SETTINGS.Rain == false

	local a = math.clamp(dt * 0.65, 0, 1)
	curRate   += (targetRate - curRate) * a
	curWindX  += (targetWX - curWindX) * a
	curWindZ  += (targetWZ - curWindZ) * a
	curKegare += (targetKeg - curKegare) * a

	rain.Rate = math.clamp(curRate, 0, 2600)
	rain.Acceleration = Vector3.new(curWindX * 1.4, -32, curWindZ * 1.4)
	spores.Enabled = curKegare > 0.15 and not rainOff
	spores.Rate = math.floor(55 * curKegare)

	-- Subtle crimson-violet tint during KegareMist
	weatherTint.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(255, 212, 224), curKegare * 0.7)
	weatherTint.Contrast = curKegare * 0.08

	indoorCheck += dt
	if indoorCheck > 0.35 then
		indoorCheck = 0
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local origin = hrp and (hrp.Position + Vector3.new(0, 2, 0)) or p
		rayParams.FilterDescendantsInstances = { rainPart, splashPart, sporePart, char }
		local roof = workspace:Raycast(origin, Vector3.new(0, 75, 0), rayParams)
		isUnderRoof = roof ~= nil
		local rainActive = (not isUnderRoof) and (not rainOff) and curRate > 40
		rain.Enabled = rainActive
		splash.Enabled = rainActive and curRate > 500
		if splash.Enabled and hrp then
			groundRay.FilterDescendantsInstances = { rainPart, splashPart, sporePart, char }
			local gh = workspace:Raycast(hrp.Position + Vector3.new(0, 3, 0), Vector3.new(0, -18, 0), groundRay)
			if gh then splashPart.CFrame = CFrame.new(gh.Position + Vector3.new(0, 0.25, 0)) end
			splash.Rate = math.clamp(math.floor(curRate * 0.032), 15, 85)
		end

		-- Smoothly muffle rain sound when sheltered under a roof or footbridge!
		local baseVol = rainOff and 0 or math.clamp(curRate / 2200, 0, 1) * 0.32
		local targetVol = isUnderRoof and (baseVol * 0.32) or baseVol
		TweenService:Create(rainSound, TweenInfo.new(0.45), { Volume = targetVol }):Play()
		TweenService:Create(muffleEq, TweenInfo.new(0.45), { HighGain = isUnderRoof and -18 or 0, MidGain = isUnderRoof and -6 or 0 }):Play()
	end
end)

---------------------------------------------------------------------------
-- 4. 3D Forked Lightning Bolts + Synced Flash + Distance-Delayed Thunder
---------------------------------------------------------------------------
local flash = Instance.new("ColorCorrectionEffect")
flash.Name = "LightningFlash"
flash.Brightness = 0
flash.Parent = camera

local THUNDER_IDS = { "rbxassetid://9120386436", "rbxassetid://9114221895" }

local function spawnBolt(startPos, kegare)
	local boltModel = Instance.new("Folder")
	boltModel.Name = "LightningBolt"
	boltModel.Parent = workspace
	local cur = startPos
	local col = kegare and Color3.fromRGB(255, 130, 170) or Color3.fromRGB(215, 232, 255)
	for seg = 1, 8 do
		local nxt = cur + Vector3.new((math.random() - 0.5) * 28, -28 - math.random() * 14, (math.random() - 0.5) * 28)
		local mid = (cur + nxt) / 2
		local dist = (nxt - cur).Magnitude
		local p = Instance.new("Part")
		p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
		p.Material = Enum.Material.Neon; p.Color = col
		p.Size = Vector3.new(1.2 - seg * 0.08, 1.2 - seg * 0.08, dist)
		p.CFrame = CFrame.lookAt(mid, nxt)
		p.Parent = boltModel
		-- Side fork branch on segments 3 & 5
		if seg == 3 or seg == 5 then
			local branchEnd = cur + Vector3.new((math.random() - 0.5) * 55, -26, (math.random() - 0.5) * 55)
			local bp = Instance.new("Part")
			bp.Anchored = true; bp.CanCollide = false; bp.CanQuery = false; bp.CanTouch = false
			bp.Material = Enum.Material.Neon; bp.Color = col; bp.Transparency = 0.25
			bp.Size = Vector3.new(0.55, 0.55, (branchEnd - cur).Magnitude)
			bp.CFrame = CFrame.lookAt((cur + branchEnd) / 2, branchEnd)
			bp.Parent = boltModel
		end
		cur = nxt
	end
	task.delay(0.18, function()
		if boltModel.Parent then boltModel:Destroy() end
	end)
end

local function triggerLightning(data)
	local intensity = (type(data) == "table" and tonumber(data.intensity)) or 0.7
	local dist = (type(data) == "table" and tonumber(data.dist)) or 240
	local dir = (type(data) == "table" and typeof(data.dir) == "Vector3") and data.dir or Vector3.new(1, 0, 0)
	local kegare = type(data) == "table" and data.kegare == true

	local camPos = camera.CFrame.Position
	local skyStart = camPos + dir * dist + Vector3.new(0, 230, 0)
	spawnBolt(skyStart, kegare)

	local scale = isUnderRoof and 0.45 or 1.0
	flash.TintColor = kegare and Color3.fromRGB(255, 190, 210) or Color3.fromRGB(228, 240, 255)
	flash.Brightness = 0.48 * intensity * scale; task.wait(0.06)
	flash.Brightness = 0; task.wait(0.09)
	flash.Brightness = 0.28 * intensity * scale; task.wait(0.05)
	flash.Brightness = 0

	-- Realistic speed-of-sound thunder delay (0.4s to 2.2s based on strike distance!)
	local delaySec = math.clamp(dist / 220, 0.35, 2.2)
	task.delay(delaySec, function()
		local s = Instance.new("Sound")
		s.SoundId = THUNDER_IDS[math.random(1, #THUNDER_IDS)]
		s.Volume = math.clamp(intensity * (isUnderRoof and 0.35 or 0.65), 0.12, 0.75)
		s.PlaybackSpeed = 0.82 + math.random() * 0.26
		s.Parent = SoundService
		s:Play()
		s.Ended:Once(function() s:Destroy() end)
		task.delay(9, function() if s.Parent then s:Destroy() end end)
	end)
end

if strikeRemote then
	strikeRemote.OnClientEvent:Connect(function(data)
		task.spawn(triggerLightning, data)
	end)
end

---------------------------------------------------------------------------
-- 5. Flickering street lights, roadblock sirens & fire torches
---------------------------------------------------------------------------
local function flicker(light)
	task.spawn(function()
		local rng = Random.new()
		while light.Parent do
			task.wait(rng:NextNumber(0.4, 5))
			if not light.Parent then break end
			for _ = 1, rng:NextInteger(1, 4) do
				light.Enabled = false; task.wait(rng:NextNumber(0.03, 0.12))
				light.Enabled = true;  task.wait(rng:NextNumber(0.03, 0.2))
			end
			if rng:NextNumber() < 0.15 then
				light.Enabled = false; task.wait(rng:NextNumber(0.6, 2.5)); light.Enabled = true
			end
		end
	end)
end
for _, l in ipairs(CollectionService:GetTagged("Flicker")) do flicker(l) end
CollectionService:GetInstanceAddedSignal("Flicker"):Connect(flicker)

task.spawn(function()
	local phase = 1
	while true do
		task.wait(0.45)
		phase = 3 - phase
		for _, l in ipairs(CollectionService:GetTagged("Siren")) do
			l.Enabled = (l:GetAttribute("SirenPhase") == phase)
		end
	end
end)

local fireRng, fireAccum = Random.new(), 0
RunService.Heartbeat:Connect(function(dt)
	fireAccum += dt
	if fireAccum < 0.07 then return end
	fireAccum = 0
	for _, l in ipairs(CollectionService:GetTagged("FireLight")) do
		local base = l:GetAttribute("Base") or 2
		l.Brightness = base * fireRng:NextNumber(0.75, 1.15)
	end
end)
