-- LightningStrike: reusable server-side lightning bolt effect for the Zeus command
-- strikeAt(position) builds a jagged neon bolt from the sky, plays thunder,
-- flashes the lighting, and breaks joints around the impact point.

local LightningStrike = {}

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local BOLT_HEIGHT = 160
local SEGMENTS = 10
local BOLT_COLOR = Color3.fromRGB(230, 240, 255)
local GLOW_COLOR = Color3.fromRGB(140, 180, 255)

local function thunderSoundId(): string
	local assets = ServerStorage:FindFirstChild("ZeusAssets")
	if assets then
		for _, child in assets:GetChildren() do
			if child:IsA("Sound") and child.SoundId ~= "" then
				return child.SoundId
			end
			end
	end
	return ""
end

function LightningStrike.strikeAt(position: Vector3, radius: number?)
	radius = radius or 14

	-- Jagged bolt from the sky down to the target
	local origin = position + Vector3.new((math.random() - 0.5) * 24, BOLT_HEIGHT, (math.random() - 0.5) * 24)
	local points = {origin}
	for i = 1, SEGMENTS - 1 do
		local t = i / SEGMENTS
		table.insert(points, origin:Lerp(position, t) + Vector3.new((math.random() - 0.5) * 16, 0, (math.random() - 0.5) * 16))
	end
	table.insert(points, position)

	local bolt = Instance.new("Folder")
	bolt.Name = "LightningBolt"
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local length = (b - a).Magnitude
		if length > 0.05 then
			local segment = Instance.new("Part")
			segment.Name = "Segment"
				segment.Anchored = true
				segment.CanCollide = false
				segment.CanQuery = false
				segment.CanTouch = false
				segment.CastShadow = false
				segment.Material = Enum.Material.Neon
				segment.Color = BOLT_COLOR
				segment.Transparency = 0.15
				segment.Size = Vector3.new(0.55, 0.55, length)
				segment.CFrame = CFrame.lookAt((a + b) / 2, b)
				segment.Parent = bolt
			end
	end

	-- Impact glow and light
	local glow = Instance.new("Part")
	glow.Name = "Impact"
	glow.Shape = Enum.PartType.Ball
	glow.Anchored = true
	glow.CanCollide = false
	glow.CanQuery = false
	glow.CanTouch = false
	glow.CastShadow = false
	glow.Material = Enum.Material.Neon
	glow.Color = GLOW_COLOR
	glow.Size = Vector3.new(6, 6, 6)
	glow.CFrame = CFrame.new(position)
	glow.Parent = bolt

	local light = Instance.new("PointLight")
	light.Name = "Flash"
	light.Brightness = 8
	light.Range = 40
	light.Color = GLOW_COLOR
	light.Parent = glow

	-- Thunder clap
	local soundId = thunderSoundId()
	if soundId ~= "" then
		local thunder = Instance.new("Sound")
		thunder.Name = "Thunder"
		thunder.SoundId = soundId
		thunder.Volume = 2
		thunder.RollOffMaxDistance = 10000
		thunder.Parent = glow
		thunder:Play()
	end

	bolt.Parent = Workspace

	-- Screen flash
	task.spawn(function()
		local original = Lighting.Brightness
		Lighting.Brightness = math.max(original, 6)
		task.wait(0.1)
		Lighting.Brightness = original
	end)

	-- Lethal blast (invisible so the bolt is the star of the show)
	local blast = Instance.new("Explosion")
	blast.Position = position
	blast.BlastRadius = radius
	blast.BlastPressure = 0
	blast.Visible = false
	blast.Parent = Workspace

	Debris:AddItem(bolt, 0.7)
	return bolt
end

return LightningStrike
