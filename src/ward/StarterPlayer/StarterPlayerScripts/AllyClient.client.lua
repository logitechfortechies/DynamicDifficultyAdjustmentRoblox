-- AllyClient: draws JGSDF ally gunfire (Remotes.AllyShot from AllyService), Nov 17 2026.
-- from = muzzle position (nil for a reload sound), to = where the round went.

local RS = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local remote = RS:WaitForChild("HorrorGame"):WaitForChild("Remotes"):WaitForChild("AllyShot", 30)
if not remote then return end

local fx = Instance.new("Folder")
fx.Name = "AllyFX"
fx.Parent = workspace

local lastSound = {}

local function sound(id, pos, volume, speed)
	if not id then return end
	local a = Instance.new("Attachment")
	a.WorldPosition = pos
	a.Parent = workspace.Terrain
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume or 0.55
	s.PlaybackSpeed = speed or (0.95 + math.random() * 0.1)
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 12
	s.RollOffMaxDistance = 260
	s.Parent = a
	s:Play()
	Debris:AddItem(a, 3)
end

remote.OnClientEvent:Connect(function(from, to, soundId, hit, who)
	if not from then
		sound(soundId, to, 0.4, 1)
		return
	end
	-- shots from one soldier closer than 70 ms share one sound (bursts stay readable)
	local t = os.clock()
	if not who or not lastSound[who] or t - lastSound[who] > 0.07 then
		if who then lastSound[who] = t end
		sound(soundId, from, 0.5)
	end
	local dir = to - from
	local len = dir.Magnitude
	if len < 0.5 then return end
	local tr = Instance.new("Part")
	tr.Name = "Tracer"
	tr.Anchored = true
	tr.CanCollide = false
	tr.CanQuery = false
	tr.CanTouch = false
	tr.CastShadow = false
	tr.Material = Enum.Material.Neon
	tr.Color = Color3.fromRGB(255, 214, 140)
	tr.Size = Vector3.new(0.07, 0.07, math.min(len, 14))
	tr.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -math.min(len, 14) / 2)
	tr.Parent = fx
	TweenService:Create(tr, TweenInfo.new(math.min(len / 900, 0.12), Enum.EasingStyle.Linear), { CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -len + math.min(len, 14) / 2), Transparency = 0.6 }):Play()
	Debris:AddItem(tr, 0.14)
	local flash = Instance.new("Part")
	flash.Anchored = true
	flash.CanCollide = false
	flash.CanQuery = false
	flash.CanTouch = false
	flash.CastShadow = false
	flash.Material = Enum.Material.Neon
	flash.Color = Color3.fromRGB(255, 190, 90)
	flash.Shape = Enum.PartType.Ball
	flash.Size = Vector3.new(0.6, 0.6, 0.6)
	flash.CFrame = CFrame.new(from)
	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(255, 180, 90)
	pl.Range = 12
	pl.Brightness = 3
	pl.Parent = flash
	flash.Parent = fx
	Debris:AddItem(flash, 0.05)
	if hit then
		local puff = Instance.new("Part")
		puff.Anchored = true
		puff.CanCollide = false
		puff.CanQuery = false
		puff.CanTouch = false
		puff.CastShadow = false
		puff.Material = Enum.Material.SmoothPlastic
		puff.Color = Color3.fromRGB(14, 10, 16) -- Kegare ichor
		puff.Shape = Enum.PartType.Ball
		puff.Size = Vector3.new(0.5, 0.5, 0.5)
		puff.CFrame = CFrame.new(to)
		puff.Parent = fx
		TweenService:Create(puff, TweenInfo.new(0.25), { Size = Vector3.new(1.4, 1.4, 1.4), Transparency = 1 }):Play()
		Debris:AddItem(puff, 0.3)
	end
end)
