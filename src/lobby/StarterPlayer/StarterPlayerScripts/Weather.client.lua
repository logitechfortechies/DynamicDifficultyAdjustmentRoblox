-- Weather (client only)
--  * Rain that follows the camera, switched off when there's a roof overhead.
--  * Occasional lightning flashes.
--  * Street lamps tagged "Flicker" buzz and cut out now and then.
--  * (Your shoulder flashlight is always on - FlashlightService; V is the shout wheel now.)

local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local UserInputService  = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

---------------------------------------------------------------------------
-- Rain
---------------------------------------------------------------------------
local rainPart = Instance.new("Part")
rainPart.Name = "RainEmitter"
rainPart.Anchored = true
rainPart.CanCollide = false
rainPart.CanQuery = false
rainPart.CanTouch = false
rainPart.Transparency = 1
rainPart.Size = Vector3.new(150, 1, 150)
rainPart.Parent = camera

local rain = Instance.new("ParticleEmitter")
rain.Name = "Rain"
rain.Texture = "rbxasset://textures/particles/sparkles_main.dds"
rain.Color = ColorSequence.new(Color3.fromRGB(196, 206, 222))
rain.LightEmission = 0.1
rain.LightInfluence = 0.7
rain.Size = NumberSequence.new(0.14)
rain.Squash = NumberSequence.new(2.6)
rain.Transparency = NumberSequence.new(0.5)
rain.Orientation = Enum.ParticleOrientation.VelocityParallel
rain.EmissionDirection = Enum.NormalId.Bottom
rain.Lifetime = NumberRange.new(0.8, 1.0)
rain.Rate = 1300
rain.Speed = NumberRange.new(95, 115)
rain.SpreadAngle = Vector2.new(4, 4)
rain.Acceleration = Vector3.new(6, -30, 2)
rain.Parent = rainPart

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local indoorCheck = 0
RunService.RenderStepped:Connect(function(dt)
	local p = camera.CFrame.Position
	rainPart.CFrame = CFrame.new(p.X, p.Y + 45, p.Z)
	indoorCheck += dt
	if indoorCheck > 0.4 then
		indoorCheck = 0
		rayParams.FilterDescendantsInstances = { rainPart, player.Character }
		local roof = workspace:Raycast(p, Vector3.new(0, 70, 0), rayParams)
		rain.Enabled = roof == nil and not (_G.TLN_SETTINGS and _G.TLN_SETTINGS.Rain == false)
	end
end)

---------------------------------------------------------------------------
-- Lightning
---------------------------------------------------------------------------
local flash = Instance.new("ColorCorrectionEffect")
flash.Name = "LightningFlash"
flash.Brightness = 0
flash.Parent = camera

task.spawn(function()
	local rng = Random.new()
	while true do
		task.wait(rng:NextNumber(18, 45))
		flash.Brightness = 0.42; task.wait(0.06)
		flash.Brightness = 0;    task.wait(rng:NextNumber(0.08, 0.16))
		flash.Brightness = 0.28; task.wait(0.05)
		flash.Brightness = 0.12; task.wait(0.05)
		flash.Brightness = 0
	end
end)

---------------------------------------------------------------------------
-- Flickering street lights
---------------------------------------------------------------------------
local function flicker(light)
	task.spawn(function()
		local rng = Random.new()
		while light.Parent do
			task.wait(rng:NextNumber(0.4, 5))
			if not light.Parent then break end
			local n = rng:NextInteger(1, 4)
			for _ = 1, n do
				light.Enabled = false
				task.wait(rng:NextNumber(0.03, 0.12))
				light.Enabled = true
				task.wait(rng:NextNumber(0.03, 0.2))
			end
			if rng:NextNumber() < 0.15 then -- occasionally die for a moment
				light.Enabled = false
				task.wait(rng:NextNumber(0.6, 2.5))
				light.Enabled = true
			end
		end
	end)
end
for _, l in ipairs(CollectionService:GetTagged("Flicker")) do flicker(l) end
CollectionService:GetInstanceAddedSignal("Flicker"):Connect(flicker)

---------------------------------------------------------------------------
-- Roadblock beacons ("Siren": red/blue alternate) and fire light ("FireLight")
---------------------------------------------------------------------------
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

local fireRng = Random.new()
local fireAccum = 0
RunService.Heartbeat:Connect(function(dt)
	fireAccum += dt
	if fireAccum < 0.07 then return end
	fireAccum = 0
	for _, l in ipairs(CollectionService:GetTagged("FireLight")) do
		local base = l:GetAttribute("Base") or 2
		l.Brightness = base * fireRng:NextNumber(0.75, 1.15)
	end
end)

-- (The V flashlight toggle was removed on Nov 27 2026: V is the shout / command wheel now.)
