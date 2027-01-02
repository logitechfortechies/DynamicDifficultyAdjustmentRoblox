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

-- (Jan 2 2027) the rocket of an RPG sits in front of the tube: it is gone when it has left, until the next one is pushed in (HandWork "rocket7")
local function empty(char)
	for _, m in ipairs(char and char:GetChildren() or {}) do
		local s = m:IsA("Model") and m:GetAttribute("GunKit") == "RPG7" and m:FindFirstChild("Shell")
		if s then
			s.Transparency = 1
			local player = Players:GetPlayerFromCharacter(char)
			if player then char:SetAttribute("RocketOut", true) continue end
			task.delay(6, function() if s.Parent and m:GetAttribute("Empty") ~= true then s.Transparency = 0 end end)
		end
	end
end
task.spawn(function()
	while true do
		task.wait(0.15)
		for _, p in ipairs(Players:GetPlayers()) do
			for _, m in ipairs(p.Character and p.Character:GetChildren() or {}) do
				local r = m:IsA("Model") and m:GetAttribute("GunKit") == "AK12M" and m:FindFirstChild("Round") -- a round in the tube as long as you have one
				if r then
					local out = (p:GetAttribute("Grenades") or 1) <= 0
					if (r.Transparency >= 1) ~= out then r.Transparency = out and 1 or 0 end
				end
				local s = m:IsA("Model") and m:GetAttribute("GunKit") == "RPG7" and m:FindFirstChild("Shell")
				if s then
					local out = p.Character:GetAttribute("RocketOut") == true
					if p == Players.LocalPlayer then
						for _, it in pairs(type(_G.INVENTORY) == "table" and _G.INVENTORY or {}) do
							if type(it) == "table" and it.id == "RPG7" and tonumber(it.currentAmmo) then out = it.currentAmmo <= 0 end
						end
					end
					if (s.Transparency >= 1) ~= out then s.Transparency = out and 1 or 0 end
				end
			end
		end
	end
end)
local function shell(id, origin, dir, speed, drop, char, name)
	local gun = HG:FindFirstChild("WeaponModel") and (HG.WeaponModel:FindFirstChild(name or "TLN_Gustaf") or HG.WeaponModel:FindFirstChild("TLN_Gustaf"))
	local rocket = name == "TLN_RPG7"
	if rocket then empty(char) end
	local src = gun and gun:FindFirstChild("Shell")
	if not src then return end
	local p = src:Clone()
	for _, c in ipairs(p:GetChildren()) do if not c:IsA("SurfaceAppearance") then c:Destroy() end end
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency = true, false, false, false, 0
	-- which way round the mesh lies in its part
	local h = gun:FindFirstChild("Handle")
	local turn = h and h.CFrame:ToObjectSpace(src.CFrame).Rotation or CFrame.identity
	p.CFrame = CFrame.lookAt(origin, origin + dir) * turn
	p.Parent = workspace
	local a = Instance.new("Attachment")
	a.Position, a.Parent = turn:Inverse() * Vector3.new(0, 0, p.Size.Z / 2), p
	local trail = emitter(a, { Texture = SMOKE, Rate = 160, Speed = NumberRange.new(0.5, 2), Lifetime = NumberRange.new(0.7, 1.5), SpreadAngle = Vector2.new(20, 20), Rotation = NumberRange.new(0, 360),
		Size = seq(0, 0.35, 1, 1.7), Transparency = seq(0, 0.55, 1, 1), Color = ColorSequence.new(Color3.fromRGB(178, 174, 168)), LightInfluence = 1 })
	if rocket then -- its motor burns all the way
		emitter(a, { Texture = FIRE, Rate = 90, Speed = NumberRange.new(1, 4), Lifetime = NumberRange.new(0.05, 0.14), SpreadAngle = Vector2.new(12, 12), Rotation = NumberRange.new(0, 360),
			Size = seq(0, 0.5, 1, 0.1), Transparency = seq(0, 0.2, 1, 1), Color = ColorSequence.new(Color3.fromRGB(255, 190, 110), Color3.fromRGB(196, 84, 34)), LightEmission = 0.35, LightInfluence = 0.4 })
	end
	local s = sound(p, WHOOSH, 0.5, 1.7, 240)
	s.Looped = true
	flying[id] = { part = p, trail = trail, at = os.clock(), o = origin, d = dir, speed = speed, drop = drop, turn = turn }
end
RunService.RenderStepped:Connect(function()
	for id, f in pairs(flying) do
		local t = os.clock() - f.at
		local pos = f.o + f.d * f.speed * t - Vector3.new(0, 0.5 * f.drop * t * t, 0)
		local v = f.d * f.speed - Vector3.new(0, f.drop * t, 0)
		f.part.CFrame = CFrame.lookAt(pos, pos + v) * CFrame.Angles(0, 0, t * 9) * f.turn
		if t > 5 then f.part:Destroy() flying[id] = nil end
	end
end)
remote.OnClientEvent:Connect(function(what, id, a, b, c, speed, drop, char, name)
	if what == "fire" then
		launch(b, c)
		shell(id, b, c, speed, drop, char, name)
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

-- (guns 5) Jan 2 2027

-- (guns 5b) Jan 2 2027

-- (ak12m 1) Jan 2 2027
