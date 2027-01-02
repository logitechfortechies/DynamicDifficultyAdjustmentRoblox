--!nocheck
-- RocketShot (Modules, client, Jan 2 2027): one rocket leaves the tubes of a standing truck (RocketKit): fire behind it, a tail of smoke, up and away, and
-- the truck shakes on its springs. ClassKit (the War) and SanctuaryWar (the lobby) use it.
--   require(Modules.RocketShot)(muzzle CFrame, truck or nil)
local RunService, Debris = game:GetService("RunService"), game:GetService("Debris")
local SMOKE, FIRE = "rbxasset://textures/particles/smoke_main.dds", "rbxasset://textures/particles/fire_main.dds"
local ROAR = "rbxassetid://122942867574393"
local GREY = ColorSequence.new(Color3.fromRGB(168, 160, 148), Color3.fromRGB(98, 94, 88))
local NR, FRONT = NumberRange.new, Enum.NormalId.Front
local function seq(...) local t, k = { ... }, {} for i = 1, #t, 2 do k[#k + 1] = NumberSequenceKeypoint.new(t[i], t[i + 1]) end return NumberSequence.new(k) end
local function emitter(parent, props, n)
	local e = Instance.new("ParticleEmitter")
	e.Rate, e.Rotation, e.EmissionDirection = 0, NR(0, 360), FRONT
	for k, v in pairs(props) do e[k] = v end
	e.Parent = parent
	if n then e:Emit(n) end
	return e
end
local function part(cf, size, life)
	local p = Instance.new("Part")
	p.Name, p.Size, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = "WarFx", size, true, false, false, false, false
	p.CFrame, p.Parent = cf, workspace
	Debris:AddItem(p, life)
	return p
end
local shaking = {}
return function(cf, truck)
	local cam = workspace.CurrentCamera.CFrame.Position
	local d = (cam - cf.Position).Magnitude
	if d > 1500 then return end
	local back = part(cf * CFrame.new(0, 0, 16) * CFrame.Angles(0, math.pi, 0), Vector3.one * 0.2, 9)
	back.Transparency = 1
	task.delay(math.min(0.6, d / 1100), function()
		local s = Instance.new("Sound")
		s.SoundId, s.Volume, s.PlaybackSpeed, s.RollOffMode, s.RollOffMinDistance, s.RollOffMaxDistance = ROAR, 1.5, 0.8, Enum.RollOffMode.InverseTapered, 46, 1300
		s.Parent = back s:Play()
	end)
	if d > 900 then return end
	emitter(back, { Texture = FIRE, Speed = NR(20, 52), Lifetime = NR(0.08, 0.2), SpreadAngle = Vector2.new(20, 20), Size = seq(0, 2.4, 1, 7), Transparency = seq(0, 0.2, 1, 1),
		Color = ColorSequence.new(Color3.fromRGB(255, 196, 124), Color3.fromRGB(186, 82, 36)), LightEmission = 0.3, LightInfluence = 0.2 }, 16)
	emitter(back, { Texture = SMOKE, Speed = NR(14, 40), Drag = 3, Lifetime = NR(2.4, 5), SpreadAngle = Vector2.new(34, 34), RotSpeed = NR(-14, 14), Size = seq(0, 3, 0.3, 9, 1, 20),
		Transparency = seq(0, 0.3, 0.4, 0.6, 1, 1), Color = GREY, LightInfluence = 1, Acceleration = Vector3.new(1, 1.2, 0.3) }, 26)
	local r = part(cf, Vector3.new(0.5, 0.5, 6), 6)
	r.Material, r.Color = Enum.Material.Metal, Color3.fromRGB(62, 64, 54)
	local a = Instance.new("Attachment")
	a.Position, a.Orientation, a.Parent = Vector3.new(0, 0, 3.1), Vector3.new(0, 180, 0), r
	local tail = {
		emitter(a, { Texture = FIRE, Color = ColorSequence.new(Color3.fromRGB(255, 208, 140)), LightEmission = 0.8, LightInfluence = 0.2, Size = seq(0, 1.2, 1, 3.4), Transparency = seq(0, 0.35, 1, 1), Lifetime = NR(0.07, 0.1), Rate = 120, Speed = NR(0, 2) }),
		emitter(a, { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(196, 194, 188)), LightEmission = 0, LightInfluence = 1, Size = seq(0, 1.8, 1, 7), Transparency = seq(0, 0.35, 1, 1), Lifetime = NR(1.5, 2.4), Rate = 70, Speed = NR(0, 2) }),
	}
	local p, v, t0, c = cf.Position, cf.LookVector * 90, os.clock(), nil
	c = RunService.Heartbeat:Connect(function(dt)
		v += cf.LookVector * 260 * dt - Vector3.new(0, 14, 0) * dt
		p += v * dt
		r.CFrame = CFrame.lookAt(p, p + v)
		if os.clock() - t0 > 2.6 or not r.Parent then c:Disconnect() r.Transparency = 1 for _, e in ipairs(tail) do e.Enabled = false end end
	end)
	if typeof(truck) ~= "Instance" or not truck.Parent or shaking[truck] then return end
	shaking[truck] = true
	local home, t1, k = truck:GetPivot(), os.clock(), nil
	k = RunService.Heartbeat:Connect(function()
		local t = os.clock() - t1
		if t > 0.5 or not truck.Parent then k:Disconnect() shaking[truck] = nil if truck.Parent then truck:PivotTo(home) end return end
		truck:PivotTo(home * CFrame.Angles(math.rad(-0.45 * math.sin(t * 22) * math.exp(-t * 7)), 0, 0))
	end)
end
