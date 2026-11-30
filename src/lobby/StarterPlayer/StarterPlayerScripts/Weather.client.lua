-- Weather (client): Advanced dynamic weather FX driven by ReplicatedStorage.Weather (WeatherService).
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
rain.Rate = 400
rain.Speed = NumberRange.new(95, 120)
rain.SpreadAngle = Vector2.new(4, 4)
rain.Acceleration = Vector3.new(6, -32, 3)
rain.Parent = rainPart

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
splash.Rate = 40
splash.Speed = NumberRange.new(1.5, 3.5)
splash.EmissionDirection = Enum.NormalId.Top
splash.Enabled = false
splash.Parent = splashPart

local rainSound = Instance.new("Sound")
rainSound.Name = "WeatherRainLoop"
rainSound.SoundId = "rbxassetid://9112854440"
rainSound.Looped = true; rainSound.Volume = 0
local muffleEq = Instance.new("EqualizerSoundEffect")
muffleEq.HighGain = 0; muffleEq.MidGain = 0; muffleEq.LowGain = 0
muffleEq.Parent = rainSound
rainSound.Parent = SoundService
pcall(function() rainSound:Play() end)

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local groundRay = RaycastParams.new()
groundRay.FilterType = Enum.RaycastFilterType.Exclude

local indoorCheck, isUnderRoof = 0, false
local curRate, curWindX, curWindZ = 220, 4, 2

RunService.RenderStepped:Connect(function(dt)
	local p = camera.CFrame.Position
	rainPart.CFrame = CFrame.new(p.X, p.Y + 45, p.Z)

	local targetRate = weatherFolder and tonumber(weatherFolder:GetAttribute("RainRate")) or 220
	local targetWX   = weatherFolder and tonumber(weatherFolder:GetAttribute("WindX")) or 4
	local targetWZ   = weatherFolder and tonumber(weatherFolder:GetAttribute("WindZ")) or 2
	local rainOff    = _G.TLN_SETTINGS and _G.TLN_SETTINGS.Rain == false

	local a = math.clamp(dt * 0.65, 0, 1)
	curRate  += (targetRate - curRate) * a
	curWindX += (targetWX - curWindX) * a
	curWindZ += (targetWZ - curWindZ) * a

	rain.Rate = math.clamp(curRate, 0, 2600)
	rain.Acceleration = Vector3.new(curWindX * 1.4, -32, curWindZ * 1.4)

	indoorCheck += dt
	if indoorCheck > 0.35 then
		indoorCheck = 0
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local origin = hrp and (hrp.Position + Vector3.new(0, 2, 0)) or p
		rayParams.FilterDescendantsInstances = { rainPart, splashPart, char }
		local roof = workspace:Raycast(origin, Vector3.new(0, 75, 0), rayParams)
		isUnderRoof = roof ~= nil
		local rainActive = (not isUnderRoof) and (not rainOff) and curRate > 40
		rain.Enabled = rainActive
		splash.Enabled = rainActive and curRate > 500
		if splash.Enabled and hrp then
			groundRay.FilterDescendantsInstances = { rainPart, splashPart, char }
			local gh = workspace:Raycast(hrp.Position + Vector3.new(0, 3, 0), Vector3.new(0, -18, 0), groundRay)
			if gh then splashPart.CFrame = CFrame.new(gh.Position + Vector3.new(0, 0.25, 0)) end
			splash.Rate = math.clamp(math.floor(curRate * 0.032), 15, 85)
		end
		local baseVol = rainOff and 0 or math.clamp(curRate / 2200, 0, 1) * 0.28
		local targetVol = isUnderRoof and (baseVol * 0.30) or baseVol
		TweenService:Create(rainSound, TweenInfo.new(0.45), { Volume = targetVol }):Play()
		TweenService:Create(muffleEq, TweenInfo.new(0.45), { HighGain = isUnderRoof and -18 or 0, MidGain = isUnderRoof and -6 or 0 }):Play()
	end
end)

local flash = Instance.new("ColorCorrectionEffect")
flash.Name = "LightningFlash"; flash.Brightness = 0; flash.Parent = camera
local THUNDER_IDS = { "rbxassetid://9120386436", "rbxassetid://9114221895" }

local function spawnBolt(startPos)
	local boltModel = Instance.new("Folder"); boltModel.Name = "LightningBolt"; boltModel.Parent = workspace
	local cur = startPos
	local col = Color3.fromRGB(215, 232, 255)
	for seg = 1, 8 do
		local nxt = cur + Vector3.new((math.random() - 0.5) * 28, -28 - math.random() * 14, (math.random() - 0.5) * 28)
		local p = Instance.new("Part")
		p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
		p.Material = Enum.Material.Neon; p.Color = col
		p.Size = Vector3.new(1.2 - seg * 0.08, 1.2 - seg * 0.08, (nxt - cur).Magnitude)
		p.CFrame = CFrame.lookAt((cur + nxt) / 2, nxt)
		p.Parent = boltModel
		cur = nxt
	end
	task.delay(0.18, function() if boltModel.Parent then boltModel:Destroy() end end)
end

if strikeRemote then
	strikeRemote.OnClientEvent:Connect(function(data)
		task.spawn(function()
			local intensity = (type(data) == "table" and tonumber(data.intensity)) or 0.65
			local dist = (type(data) == "table" and tonumber(data.dist)) or 260
			local dir = (type(data) == "table" and typeof(data.dir) == "Vector3") and data.dir or Vector3.new(1, 0, 0)
			spawnBolt(camera.CFrame.Position + dir * dist + Vector3.new(0, 230, 0))
			local scale = isUnderRoof and 0.45 or 1.0
			flash.Brightness = 0.42 * intensity * scale; task.wait(0.06)
			flash.Brightness = 0; task.wait(0.09)
			flash.Brightness = 0.25 * intensity * scale; task.wait(0.05)
			flash.Brightness = 0
			task.delay(math.clamp(dist / 220, 0.35, 2.2), function()
				local s = Instance.new("Sound")
				s.SoundId = THUNDER_IDS[math.random(1, #THUNDER_IDS)]
				s.Volume = math.clamp(intensity * (isUnderRoof and 0.30 or 0.55), 0.10, 0.65)
				s.PlaybackSpeed = 0.85 + math.random() * 0.22
				s.Parent = SoundService; s:Play()
				s.Ended:Once(function() s:Destroy() end)
				task.delay(9, function() if s.Parent then s:Destroy() end end)
			end)
		end)
	end)
end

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
