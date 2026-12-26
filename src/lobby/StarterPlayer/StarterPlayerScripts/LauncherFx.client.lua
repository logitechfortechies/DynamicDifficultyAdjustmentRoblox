-- LauncherFx (LocalScript, Dec 24 2026): what an 84mm shell looks and sounds like. The shell itself (the Shell part of the
-- launcher) flies with a thin grey trail, dust and a short orange flash kick out of the back of the tube, grit comes off the
-- road under it. The blast at the end is DestructionService's own.
local Players, RS, RunService, Debris, TweenService = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("Debris"), game:GetService("TweenService")
local HG = RS:WaitForChild("HorrorGame")
local remote = HG:WaitForChild("Remotes"):WaitForChild("LauncherFx", 60)
if not remote then return end
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local LAUNCH, WHOOSH = "rbxassetid://122942867574393", "rbxassetid://9116326720"
local TUBE = 2.6
local flying = {}
local function seq(...) -- time, value pairs
	local t, k = { ... }, {}
	for i = 1, #t, 2 do table.insert(k, NumberSequenceKeypoint.new(t[i], t[i + 1])) end
	return NumberSequence.new(k)
end
local function emitter(parent, props)
	local e = Instance.new("ParticleEmitter")
	for k, v in pairs(props) do e[k] = v end
	e.Parent = parent
	return e
end
local function anchor(cf)
	local p = Instance.new("Part")
	p.Name, p.Size, p.Transparency, p.Anchored = "LauncherFx", Vector3.one * 0.2, 1, true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.CFrame, p.Parent = cf, workspace
	Debris:AddItem(p, 7)
	return p
end
local function sound(parent, id, vol, speed, far)
	local s = Instance.new("Sound")
	s.SoundId, s.Volume, s.PlaybackSpeed, s.RollOffMode, s.RollOffMinDistance, s.RollOffMaxDistance = id, vol, speed, Enum.RollOffMode.InverseTapered, 14, far
	s.Parent = parent
	s:Play()
	return s
end
local DUST = ColorSequence.new(Color3.fromRGB(150, 140, 126), Color3.fromRGB(92, 87, 80))

local function launch(origin, dir)
	local cam = workspace.CurrentCamera
	if (cam.CFrame.Position - origin).Magnitude > 700 then return end
	-- the back of the tube: this is the side that kills
	local rear = anchor(CFrame.lookAt(origin - dir * TUBE, origin - dir * (TUBE + 5)))
	sound(rear, LAUNCH, 1.6, 0.82, 520)
	local flash = emitter(rear, { Texture = FIRE, Rate = 0, Speed = NumberRange.new(38, 74), Lifetime = NumberRange.new(0.06, 0.16), SpreadAngle = Vector2.new(11, 11), Rotation = NumberRange.new(0, 360),
		Size = seq(0, 1.1, 1, 3.4), Transparency = seq(0, 0.25, 1, 1), Color = ColorSequence.new(Color3.fromRGB(255, 196, 120), Color3.fromRGB(190, 84, 36)), LightEmission = 0.35, LightInfluence = 0.4, EmissionDirection = Enum.NormalId.Front })
	local dust = emitter(rear, { Texture = SMOKE, Rate = 0, Speed = NumberRange.new(16, 58), Drag = 3.4, Lifetime = NumberRange.new(1.4, 3.2), SpreadAngle = Vector2.new(17, 17), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-24, 24),
		Size = seq(0, 1.2, 0.3, 5, 1, 10), Transparency = seq(0, 0.35, 0.4, 0.62, 1, 1), Color = DUST, LightInfluence = 1, Acceleration = Vector3.new(0, 1.4, 0), EmissionDirection = Enum.NormalId.Front })
	flash:Emit(16)
	dust:Emit(46)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Parent = Color3.fromRGB(255, 176, 104), 20, 2.6, rear
	TweenService:Create(l, TweenInfo.new(0.16), { Brightness = 0 }):Play()
	-- the front: a puff, no fire
	local front = anchor(CFrame.lookAt(origin, origin + dir))
	emitter(front, { Texture = SMOKE, Rate = 0, Speed = NumberRange.new(6, 22), Drag = 4, Lifetime = NumberRange.new(0.5, 1.3), SpreadAngle = Vector2.new(24, 24), Rotation = NumberRange.new(0, 360),
		Size = seq(0, 0.7, 1, 3.6), Transparency = seq(0, 0.45, 1, 1), Color = DUST, LightInfluence = 1, EmissionDirection = Enum.NormalId.Front }):Emit(12)
	-- grit off the ground
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	local me = Players.LocalPlayer.Character
	rp.FilterDescendantsInstances = { me, rear, front }
	local g = workspace:Raycast(origin - dir * 5, Vector3.new(0, -9, 0), rp)
	if g then
		local p = anchor(CFrame.new(g.Position))
		emitter(p, { Texture = SMOKE, Rate = 0, Speed = NumberRange.new(8, 24), Drag = 3, Lifetime = NumberRange.new(0.9, 2), SpreadAngle = Vector2.new(80, 80), Rotation = NumberRange.new(0, 360),
			Size = seq(0, 1, 1, 5), Transparency = seq(0, 0.55, 1, 1), Color = DUST, LightInfluence = 1, EmissionDirection = Enum.NormalId.Top }):Emit(18)
	end
end

local function shell(id, origin, dir, speed, drop)
	local gun = HG:FindFirstChild("WeaponModel") and HG.WeaponModel:FindFirstChild("TLN_Gustaf")
	local src = gun and gun:FindFirstChild("Shell")
	if not src then return end
	local p = src:Clone()
	for _, c in ipairs(p:GetChildren()) do if not c:IsA("SurfaceAppearance") then c:Destroy() end end
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency = true, false, false, false, 0
	p.CFrame = CFrame.lookAt(origin, origin + dir)
	p.Parent = workspace
	local a = Instance.new("Attachment")
	a.Position, a.Parent = Vector3.new(0, 0, p.Size.Z / 2), p
	local trail = emitter(a, { Texture = SMOKE, Rate = 160, Speed = NumberRange.new(0.5, 2), Lifetime = NumberRange.new(0.7, 1.5), SpreadAngle = Vector2.new(20, 20), Rotation = NumberRange.new(0, 360),
		Size = seq(0, 0.35, 1, 1.7), Transparency = seq(0, 0.55, 1, 1), Color = ColorSequence.new(Color3.fromRGB(178, 174, 168)), LightInfluence = 1 })
	local s = sound(p, WHOOSH, 0.5, 1.7, 240)
	s.Looped = true
	flying[id] = { part = p, trail = trail, at = os.clock(), o = origin, d = dir, speed = speed, drop = drop }
end
RunService.RenderStepped:Connect(function()
	for id, f in pairs(flying) do
		local t = os.clock() - f.at
		local pos = f.o + f.d * f.speed * t - Vector3.new(0, 0.5 * f.drop * t * t, 0)
		local v = f.d * f.speed - Vector3.new(0, f.drop * t, 0)
		f.part.CFrame = CFrame.lookAt(pos, pos + v) * CFrame.Angles(0, 0, t * 9)
		if t > 5 then f.part:Destroy() flying[id] = nil end
	end
end)
remote.OnClientEvent:Connect(function(what, id, a, b, c, speed, drop)
	if what == "fire" then
		launch(b, c)
		shell(id, b, c, speed, drop)
	elseif what == "land" then
		local f = flying[id]
		if not f then return end
		flying[id] = nil
		f.trail.Enabled = false
		f.part.Transparency = 1
		for _, s in ipairs(f.part:GetChildren()) do if s:IsA("Sound") then s:Stop() end end
		if typeof(a) == "Vector3" then
			if Players.LocalPlayer:GetAttribute("InGame") ~= true then -- the range: chalk dust instead of a blast
				emitter(anchor(CFrame.new(a)), { Texture = SMOKE, Rate = 0, Speed = NumberRange.new(5, 18), Drag = 3, Lifetime = NumberRange.new(0.8, 2), SpreadAngle = Vector2.new(180, 180), Rotation = NumberRange.new(0, 360),
					Size = seq(0, 1.4, 1, 6), Transparency = seq(0, 0.4, 1, 1), Color = DUST, LightInfluence = 1 }):Emit(30)
			end
		end
		Debris:AddItem(f.part, 2)
	end
end)
