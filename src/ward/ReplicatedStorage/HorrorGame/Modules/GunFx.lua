--!nocheck
-- GunFx (ModuleScript, ReplicatedStorage.HorrorGame.Modules, all places: keep identical) - Dec 23 2026
-- What leaves a gun besides the round. Client only, everything pooled, used by WeaponJuice (your gun) and
-- RemoteWeaponPose (everyone else's):
--   GunFx.muzzle(gunModel, class, own, skinFx)   one ragged flash, gas and drifting smoke, a light ahead of the barrel
--   GunFx.tracer(from, to, skinFx, faint)        a short soft streak (a Beam, no Neon part)
--   GunFx.casing(kind, cf, vel, size)            real brass: flies, bounces, rolls to rest, clinks on hard ground
--   GunFx.drop(part, vel)                        the empty magazine: falls and stays a while
--   GunFx.propFor(kind)                          a loose round / shell to put in a hand (ReplicatedStorage.HorrorGame.GunProps)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local M = {}
local rnd = Random.new()
local function nk(t, v) return NumberSequenceKeypoint.new(t, v) end
local function ck(t, c) return ColorSequenceKeypoint.new(t, c) end
local rgb = Color3.fromRGB
local TEX = { flash = "rbxassetid://94862926377544", smoke = "rbxassetid://138041823087099", spark = "rbxassetid://131998586030108", streak = "rbxassetid://81620456263021" }
-- .45 cases on concrete; loose rounds on a hard floor stand in for a dropped magazine (Pro Sound Effects)
local CLINK = { 9113631210, 9113631437, 9113631209, 9113631067 }
local CLUNK = { 9113105140, 9113105443, 9113105344 }

M.CLASS = {
	pistol   = { flash = 0.85, smoke = 2, light = 1.3, wisp = 0.5 },
	revolver = { flash = 1.25, smoke = 4, light = 1.1, wisp = 1.0, sparks = 4 },
	launcher = { flash = 0, smoke = 3, light = 0, wisp = 1.6 }, -- its fire goes out of the back (LauncherFx)
	breakopen = { flash = 1.35, smoke = 6, light = 1.0, wisp = 1.3, sparks = 8 }, -- (real weapons) sawn-off double barrel
	smg      = { flash = 0.75, smoke = 1, light = 1.1, wisp = 0.6 },
	rifle    = { flash = 1.05, smoke = 2, light = 1.5, wisp = 0.8 },
	shotgun  = { flash = 1.35, smoke = 6, light = 1.1, wisp = 1.3, sparks = 8 },
	bolt     = { flash = 1.35, smoke = 5, light = 1.1, wisp = 1.2, sparks = 3 },
	silenced = { flash = 0, smoke = 1, light = 0, wisp = 0.35, quiet = true }, -- the gas stays in the can: no flash, no light
	minigun  = { flash = 1.05, smoke = 1, light = 1.5, wisp = 0.9 },
}
local CLASS_BY_ID = { Magnum44 = "revolver", Judge = "breakopen", Type20 = "rifle", M249 = "rifle", PKP = "rifle", SVD = "rifle", PP19 = "smg", AK12 = "rifle", QBZ191 = "rifle", STV215 = "rifle", M95 = "bolt", Gustaf = "launcher", RPG7 = "launcher", SIG552 = "rifle", M16 = "rifle", Shotgun = "shotgun", HuntingRifle = "bolt", SMG = "smg", M4 = "rifle", Handgun = "pistol", USP = "pistol", ASVAL = "silenced", VSS = "silenced", Minigun = "minigun" }
function M.classOf(id, model, item) -- (arms patch)
	if item and item.fxClass and M.CLASS[item.fxClass] then return item.fxClass end
	if id and CLASS_BY_ID[id] then return CLASS_BY_ID[id] end
	local n = (model and model.Name or ""):lower()
	if n:find("magnum") or n:find("revolver") then return "revolver" end
	if n:find("shotgun") then return "shotgun" end
	if n:find("hunting") or n:find("bolt") then return "bolt" end
	if n:find("smg") then return "smg" end
	if n:find("m4") or n:find("rifle") or n:find("carbine") then return "rifle" end
	if item and item.pumpAction then return "shotgun" end
	return "pistol"
end

local host
local function hostPart()
	if host and host.Parent then return host end
	host = Instance.new("Part")
	host.Name = "GunFxHost"
	host.Anchored, host.CanCollide, host.CanQuery, host.CanTouch, host.CastShadow = true, false, false, false, false
	host.Transparency, host.Size, host.CFrame = 1, Vector3.one * 0.1, CFrame.identity
	host.Parent = workspace
	return host
end
local function att(name)
	local a = Instance.new("Attachment")
	a.Name = name
	a.Parent = hostPart()
	return a
end

---------------------------------------------------------------------------- the flash
local function kit(model)
	local handle = model:FindFirstChild("Handle", true)
	local endPart = model:FindFirstChild("End", true)
	local on = (endPart and endPart:IsA("BasePart")) and endPart or handle
	if not on then return nil end
	local a = on:FindFirstChild("GunFxMuzzle")
	if a then return a end
	a = Instance.new("Attachment")
	a.Name = "GunFxMuzzle"
	a.Parent = on
	local look = (handle or on).CFrame
	local pos = on == endPart and endPart.Position or (look * CFrame.new(0, 0, -(on.Size.Z * 0.5) - 0.05)).Position
	a.WorldCFrame = look.Rotation + pos
	local function pe(name, props)
		local e = Instance.new("ParticleEmitter")
		e.Name = name
		e.Rate = 0
		e.EmissionDirection = Enum.NormalId.Front
		for k, v in pairs(props) do e[k] = v end
		e.Parent = a
		return e
	end
	pe("Flash", { Texture = TEX.flash, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2, FlipbookMode = Enum.ParticleFlipbookMode.Random, LightEmission = 1, LightInfluence = 0,
		Lifetime = NumberRange.new(0.035, 0.055), Speed = NumberRange.new(0), LockedToPart = true, Rotation = NumberRange.new(0, 360), ZOffset = 0.15, Transparency = NumberSequence.new({ nk(0, 0.05), nk(1, 0.55) }) })
	pe("Jet", { Texture = TEX.flash, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2, FlipbookMode = Enum.ParticleFlipbookMode.Random, LightEmission = 1, LightInfluence = 0,
		Lifetime = NumberRange.new(0.03, 0.05), Speed = NumberRange.new(14, 22), SpreadAngle = Vector2.new(5, 5), Rotation = NumberRange.new(0, 360), Transparency = NumberSequence.new({ nk(0, 0.2), nk(1, 1) }) })
	pe("Smoke", { Texture = TEX.smoke, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.OneShot, LightEmission = 0, LightInfluence = 1,
		Color = ColorSequence.new(rgb(168, 164, 156), rgb(128, 125, 120)), Size = NumberSequence.new({ nk(0, 0.18), nk(0.4, 0.75), nk(1, 1.3) }), Transparency = NumberSequence.new({ nk(0, 0.62), nk(0.3, 0.76), nk(1, 1) }),
		Lifetime = NumberRange.new(0.45, 0.95), Speed = NumberRange.new(4, 11), Drag = 7, SpreadAngle = Vector2.new(13, 13), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-35, 35), Acceleration = Vector3.new(0, 1.1, 0) })
	-- what still curls out of a hot barrel afterwards
	pe("Wisp", { Texture = TEX.smoke, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.OneShot, LightEmission = 0, LightInfluence = 1,
		Color = ColorSequence.new(rgb(176, 172, 165)), Size = NumberSequence.new({ nk(0, 0.06), nk(1, 0.5) }), Transparency = NumberSequence.new({ nk(0, 0.72), nk(0.5, 0.86), nk(1, 1) }),
		Lifetime = NumberRange.new(0.9, 1.6), Speed = NumberRange.new(0.1, 0.4), SpreadAngle = Vector2.new(20, 20), Rotation = NumberRange.new(0, 360), Acceleration = Vector3.new(0, 1.7, 0) })
	pe("Sparks", { Texture = TEX.spark, Orientation = Enum.ParticleOrientation.VelocityParallel, LightEmission = 0.9, LightInfluence = 0, Color = ColorSequence.new(rgb(255, 214, 150), rgb(214, 88, 28)),
		Size = NumberSequence.new({ nk(0, 0.13), nk(1, 0.02) }), Squash = NumberSequence.new(0.9), Lifetime = NumberRange.new(0.08, 0.2), Speed = NumberRange.new(16, 44), Drag = 4, SpreadAngle = Vector2.new(13, 13), Acceleration = Vector3.new(0, -30, 0) })
	return a
end

local lights, lightI = {}, 0
local function flashLight(pos, dir, bright, own, tint)
	lightI = lightI % 4 + 1
	local l = lights[lightI]
	if not l or not l.att.Parent then
		local a = att("GunLight")
		local pl = Instance.new("PointLight")
		pl.Range, pl.Enabled = 15, false
		pl.Parent = a
		l = { att = a, pl = pl, token = 0 }
		lights[lightI] = l
	end
	-- ahead of the barrel: a light at the gun itself bleached the shooter white
	l.att.WorldPosition = pos + dir * 2.6
	l.token += 1
	local my = l.token
	l.pl.Shadows = own == true
	l.pl.Color = tint and rgb(255, 208, 136):Lerp(tint, 0.35) or rgb(255, 208, 136)
	l.pl.Brightness = bright
	l.pl.Enabled = true
	task.spawn(function()
		for i = 1, 4 do
			task.wait(0.014)
			if l.token ~= my then return end
			l.pl.Brightness = bright * (1 - i / 4) ^ 1.5
		end
		l.pl.Enabled = false
	end)
end

local heat = {} -- gun model -> { shots lately, last }
function M.muzzle(model, class, own, fx)
	local a = kit(model)
	if not a then return end
	local c = M.CLASS[class] or M.CLASS.pistol
	if model:FindFirstChild("SUPR") or model:FindFirstChild("SUPP") then c = M.CLASS.silenced end -- a silencer on it: no flash, no light
	local s = c.flash * rnd:NextNumber(0.85, 1.15)
	a.Flash.Size = NumberSequence.new({ nk(0, s * 0.8), nk(1, s) })
	a.Jet.Size = NumberSequence.new({ nk(0, s * 0.55), nk(1, s * 0.2) })
	if fx and fx.primary then
		local col = ColorSequence.new(Color3.new(1, 1, 1):Lerp(fx.primary, 0.4))
		a.Flash.Color, a.Jet.Color = col, col
	end
	if not c.quiet then
		a.Flash:Emit(1)
		a.Jet:Emit(2)
	end
	a.Smoke:Emit(c.smoke)
	if c.sparks then a.Sparks:Emit(c.sparks) end
	if not c.quiet then flashLight(a.WorldPosition, a.WorldCFrame.LookVector, c.light, own, fx and fx.primary) end
	-- barrel smoke: more after a long burst
	local now = os.clock()
	for m in pairs(heat) do if not m.Parent then heat[m] = nil end end
	local h = heat[model] or { 0, 0 }
	heat[model] = h
	h[1] = math.min(14, math.max(0, h[1] - (now - h[2]) * 2.5) + c.wisp)
	h[2] = now
	local mark = now
	task.delay(0.22, function()
		if h[2] ~= mark or not a.Parent then return end -- still firing
		local n = math.clamp(math.floor(h[1] * 1.6), 1, 12)
		for _ = 1, n do
			if h[2] ~= mark or not a.Parent then return end
			a.Wisp:Emit(1)
			task.wait(0.09)
		end
	end)
end

---------------------------------------------------------------------------- the streak
local beams, beamI, flying = {}, 0, {}
function M.tracer(from, to, fx, faint)
	local seg = to - from
	local len = seg.Magnitude
	if len < 7 then return end
	beamI = beamI % 12 + 1
	local b = beams[beamI]
	if not b or not b.a.Parent then
		local a0, a1 = att("TracerTail"), att("TracerHead")
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = a0, a1
		beam.Texture, beam.TextureMode, beam.TextureLength = TEX.streak, Enum.TextureMode.Stretch, 1
		beam.FaceCamera, beam.Segments, beam.LightEmission, beam.LightInfluence = true, 1, 0.75, 0
		beam.Width0, beam.Width1 = 0.05, 0.1
		beam.Enabled = false
		beam.Parent = a0
		b = { a = a0, b = a1, beam = beam }
		beams[beamI] = b
	end
	b.from, b.dir, b.len, b.t = from, seg / len, len, 2
	b.beam.Color = ColorSequence.new(fx and fx.primary and rgb(255, 214, 160):Lerp(fx.primary, 0.6) or rgb(255, 214, 160))
	b.beam.Transparency = NumberSequence.new(faint and 0.62 or 0.3)
	flying[b] = true
end

---------------------------------------------------------------------------- brass and magazines: a tiny fall-and-bounce, no physics parts
local fallParams = RaycastParams.new()
fallParams.FilterType = Enum.RaycastFilterType.Exclude
fallParams.RespectCanCollide = true
local skipAt = 0
local function skip()
	local now = os.clock()
	if now < skipAt then return end
	skipAt = now + 1
	local t = {}
	for _, n in ipairs({ "Enemies", "Allies", "Items", "DroppedBags" }) do
		local f = workspace:FindFirstChild(n)
		if f then table.insert(t, f) end
	end
	for _, p in ipairs(Players:GetPlayers()) do if p.Character then table.insert(t, p.Character) end end
	fallParams.FilterDescendantsInstances = t
end
local sndList, sndI = {}, 0
local function clink(pos, list, vol, pitch)
	local cam = workspace.CurrentCamera
	if not cam or (cam.CFrame.Position - pos).Magnitude > 45 then return end
	sndI = sndI % 8 + 1
	local s = sndList[sndI]
	if not s or not s.Parent then
		s = Instance.new("Sound")
		s.RollOffMode, s.RollOffMinDistance, s.RollOffMaxDistance = Enum.RollOffMode.InverseTapered, 4, 45
		s.Parent = att("CasingSound")
		sndList[sndI] = s
	end
	s.Parent.WorldPosition = pos
	s:Stop()
	s.SoundId = "rbxassetid://" .. list[rnd:NextInteger(1, #list)]
	s.Volume, s.PlaybackSpeed, s.TimePosition = vol, pitch * rnd:NextNumber(0.92, 1.12), 0
	s:Play()
end

-- the cases are a little larger than life so they read in third person; this is their size in the world
local SCALE = { Casing_Pistol = 0.8, Casing_Rifle = 0.62, Casing_12ga = 0.66, Round_Rifle = 0.62 }
local props
local function propFolder()
	props = props or ReplicatedStorage:WaitForChild("HorrorGame"):FindFirstChild("GunProps")
	return props
end
function M.propFor(kind)
	local f = propFolder()
	local src = f and f:FindFirstChild(kind)
	if not src then return nil end
	local p = src:Clone()
	p.Size = src.Size * (SCALE[kind] or 1)
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Massless = false, false, false, false, true
	return p
end

local moving = {}
local pools = {} -- kind -> { i, parts }
local function launch(part, cf, vel, spin, bounce, rest, list, vol, pitch)
	part.Anchored = true
	part.CFrame = cf
	part.Transparency = 0
	part.Parent = hostPart()
	moving[part] = { pos = cf.Position, rot = cf.Rotation, vel = vel, spin = spin, bounce = bounce, rest = rest, n = 0, list = list, vol = vol, pitch = pitch, t = 0 }
end
function M.casing(kind, cf, vel, scale)
	local p = pools[kind]
	if not p then p = { i = 0 } pools[kind] = p end
	p.i = p.i % 26 + 1
	local part = p[p.i]
	if not part or part.Parent == nil and not pcall(function() part.Parent = hostPart() end) then
		part = M.propFor(kind)
		if not part then return end
		p[p.i] = part
	end
	scale = scale or 1
	if (part:GetAttribute("S") or 1) ~= scale then
		part:SetAttribute("S", scale)
		part.Size = propFolder()[kind].Size * (SCALE[kind] or 1) * scale
	end
	-- (the meshes lie along Z, like the gun)
	launch(part, cf, vel, Vector3.new(rnd:NextNumber(-22, 22), rnd:NextNumber(-9, 9), rnd:NextNumber(-22, 22)), 0.36,
		part.Size.X * 0.5, CLINK, kind == "Casing_12ga" and 0.1 or 0.2, kind == "Casing_Rifle" and 0.86 or (kind == "Casing_12ga" and 0.6 or 1.06))
end
local dropped = {}
function M.drop(src, vel)
	local part = src:Clone()
	for _, d in ipairs(part:GetChildren()) do
		if d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("Attachment") then d:Destroy() end
	end
	part.LocalTransparencyModifier = 0
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, true
	table.insert(dropped, part)
	if #dropped > 8 then table.remove(dropped, 1):Destroy() end
	launch(part, src.CFrame, vel, Vector3.new(rnd:NextNumber(-3, 3), rnd:NextNumber(-3, 3), rnd:NextNumber(-3, 3)), 0.14, part.Size.X * 0.5, CLUNK, 0.28, 0.8)
	task.delay(25, function()
		local i = table.find(dropped, part)
		if i then table.remove(dropped, i) part:Destroy() end
	end)
	return part
end

RunService.PreSimulation:Connect(function(dt)
	dt = math.min(dt, 1 / 30)
	for b in pairs(flying) do
		b.t += 950 * dt
		if b.t - 16 >= b.len then
			b.beam.Enabled = false
			flying[b] = nil
		else
			b.a.WorldPosition = b.from + b.dir * math.clamp(b.t - 16, 0, b.len)
			b.b.WorldPosition = b.from + b.dir * math.clamp(b.t, 0, b.len)
			b.beam.Enabled = true
		end
	end
	if next(moving) == nil then return end
	skip()
	for part, m in pairs(moving) do
		m.t += dt
		m.vel += Vector3.new(0, -78 * dt, 0)
		local step = m.vel * dt
		local hit = workspace:Raycast(m.pos, step + step.Unit * m.rest, fallParams)
		if hit then
			local n = hit.Normal
			local into = m.vel:Dot(n)
			m.n += 1
			if m.n == 1 or (m.n == 2 and into < -9) then
				local soft = hit.Material == Enum.Material.Grass or hit.Material == Enum.Material.LeafyGrass or hit.Material == Enum.Material.Ground or hit.Material == Enum.Material.Sand
					or hit.Material == Enum.Material.Mud or hit.Material == Enum.Material.Fabric or hit.Material == Enum.Material.Snow
				clink(hit.Position, m.list, m.vol * (soft and 0.25 or 1) / m.n, m.pitch * (soft and 0.7 or 1))
			end
			m.pos = hit.Position + n * m.rest
			local slide = m.vel - n * into
			m.vel = slide * 0.55 - n * into * m.bounce
			m.spin *= 0.5
			if n.Y > 0.5 and (math.abs(into) * m.bounce < 3 or m.n > 4) then
				-- comes to rest on its side
				local tall = part.Size.Y > part.Size.Z -- a magazine stands on Y and is thinnest across X; brass lies along Z
				local ax = tall and m.rot.UpVector or m.rot.ZVector
				local flat = Vector3.new(ax.X, 0, ax.Z)
				flat = flat.Magnitude > 0.05 and flat.Unit or Vector3.xAxis
				flat = (flat - n * flat:Dot(n)).Unit
				part.CFrame = tall and CFrame.fromMatrix(m.pos, n, flat, n:Cross(flat)) or CFrame.fromMatrix(m.pos, n:Cross(flat), n, flat)
				moving[part] = nil
				continue
			end
		else
			m.pos += step
		end
		local w = m.spin.Magnitude * dt
		if w > 1e-4 then m.rot = CFrame.fromAxisAngle(m.spin.Unit, w) * m.rot end
		part.CFrame = m.rot + m.pos
		if m.t > 6 then moving[part] = nil end
	end
end)

return M

-- (real weapons 5) Dec 24 2026

-- (real weapons 8) Dec 24 2026

-- (rifles 1) Dec 25 2026

-- (guns 2) Dec 25 2026

-- (silencer 1) Jan 1 2027

-- (exclusive 1) Jan 1 2027

-- (guns 5) Jan 2 2027
