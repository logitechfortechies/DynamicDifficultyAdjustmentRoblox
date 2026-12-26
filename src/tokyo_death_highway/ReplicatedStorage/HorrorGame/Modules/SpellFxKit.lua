-- SpellFxKit (shared, Dec 19 2026): the spell VFX + environment-impact toolkit.
-- Textures: Tools\spellfx\fx_textures.py (Blender/numpy-made, ours) -> ids in Tools\spellfx\fx_asset_ids.json.
--
-- Particles (server or client): K.fire / K.smoke / K.embers / K.sparks / K.debris / K.leaves / K.petals /
--   K.feathers / K.iceShards / K.mist  -> a ParticleEmitter (flipbook fire 8x8, smoke 4x4, debris 4x4 random).
-- Client effects: K.glowBurst, K.seal (glowing onmyo / forbidden circle), K.shockwave, K.pillar, K.lightning,
--   K.stream (textured energy beam between two attachments).
-- Environment (client): K.mark(kind, pos, radius, opts) leaves a ground mark that stays and fades:
--   scorch, embers (glowing), frost, wet, crater, slash, roots, seal (burnt-in circle). K.groundFire lingers and
--   burns. K.extinguish puts nearby fires/embers out in steam. K.lights flickers / surges / drains / reddens the
--   street lights near a spell. Server: K.serverBlast -> DestructionService (_G.TLN_Explode, silent) so heavy
--   spells breach and bring down buildings like explosives do.
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")

local K = {}
local function id(n) return "rbxassetid://" .. tostring(n) end
K.TEX = {
	fire = id(124218923315817), smoke = id(138041823087099), spark = id(131998586030108), glow = id(132430375527409),
	ember = id(128044979230358), shock = id(83932628325023), stream = id(116704573897849), ice = id(78156731495561),
	petal = id(97152459625470), leaf = id(112805449292278), feather = id(83623536168406), debris = id(114802085383970),
	sealOnmyo = id(127863975036997), sealForbidden = id(93776757754128), runeRing = id(88383187096127),
	lightningA = id(139540503347846), lightningB = id(80841806993615),
	scorch = id(137724701733361), embers = id(140664069562000), frost = id(124112923671569), wet = id(97219372741673),
	crater = id(85663248606888), slash = id(128547828625926), roots = id(90119651438531),
}
local T = K.TEX
local IS_CLIENT = RunService:IsClient()

local function nk(t, v) return NumberSequenceKeypoint.new(t, v) end
local function ck(t, c) return ColorSequenceKeypoint.new(t, c) end
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)

local function apply(o, props)
	if props then for k, v in pairs(props) do o[k] = v end end
	return o
end

---------------------------------------------------------------------------- particle presets
function K.fire(parent, color, size, rate, props)
	color = color or Color3.fromRGB(255, 140, 50)
	size = size or 2
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "SpellFire"
	pe.Texture = T.fire
	pe.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid8x8
	pe.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	pe.Orientation = Enum.ParticleOrientation.FacingCameraWorldUp
	pe.Color = ColorSequence.new({ ck(0, WHITE:Lerp(color, 0.25)), ck(0.35, color), ck(1, color:Lerp(BLACK, 0.5)) })
	pe.LightEmission = 0.9
	pe.Brightness = 1.6
	pe.Size = NumberSequence.new({ nk(0, size * 0.75), nk(0.45, size), nk(1, size * 0.8) })
	pe.Transparency = NumberSequence.new({ nk(0, 0.1), nk(0.75, 0.3), nk(1, 1) })
	pe.Lifetime = NumberRange.new(0.55, 0.95)
	pe.Rate = rate or 18
	pe.Speed = NumberRange.new(0.4, 1.8)
	pe.Acceleration = Vector3.new(0, 4.5, 0)
	pe.Rotation = NumberRange.new(-10, 10)
	pe.RotSpeed = NumberRange.new(-12, 12)
	pe.SpreadAngle = Vector2.new(12, 12)
	pe.EmissionDirection = Enum.NormalId.Top
	apply(pe, props)
	pe.Parent = parent
	return pe
end

function K.smoke(parent, color, size, rate, props)
	size = size or 3
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "SpellSmoke"
	pe.Texture = T.smoke
	pe.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
	pe.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	pe.Color = ColorSequence.new(color or Color3.fromRGB(70, 66, 62))
	pe.LightEmission = 0
	pe.LightInfluence = 1
	pe.Size = NumberSequence.new({ nk(0, size * 0.6), nk(1, size * 1.6) })
	pe.Transparency = NumberSequence.new({ nk(0, 0.35), nk(0.6, 0.55), nk(1, 1) })
	pe.Lifetime = NumberRange.new(1.4, 2.4)
	pe.Rate = rate or 6
	pe.Speed = NumberRange.new(0.8, 2.2)
	pe.Acceleration = Vector3.new(0, 1.6, 0)
	pe.Drag = 0.6
	pe.Rotation = NumberRange.new(0, 360)
	pe.RotSpeed = NumberRange.new(-20, 20)
	pe.SpreadAngle = Vector2.new(25, 25)
	apply(pe, props)
	pe.Parent = parent
	return pe
end

function K.embers(parent, color, rate, props)
	color = color or Color3.fromRGB(255, 150, 60)
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "SpellEmbers"
	pe.Texture = T.ember
	pe.Color = ColorSequence.new(WHITE:Lerp(color, 0.4), color)
	pe.LightEmission = 1
	pe.Brightness = 2
	pe.Size = NumberSequence.new({ nk(0, 0.22), nk(1, 0.05) })
	pe.Transparency = NumberSequence.new({ nk(0, 0), nk(0.8, 0.2), nk(1, 1) })
	pe.Lifetime = NumberRange.new(1.0, 2.2)
	pe.Rate = rate or 10
	pe.Speed = NumberRange.new(1, 3)
	pe.Acceleration = Vector3.new(0, 3, 0)
	pe.Drag = 1.2
	pe.SpreadAngle = Vector2.new(40, 40)
	pe.RotSpeed = NumberRange.new(-90, 90)
	apply(pe, props)
	pe.Parent = parent
	return pe
end

function K.sparks(parent, color, props)
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "SpellSparks"
	pe.Texture = T.spark
	pe.Orientation = Enum.ParticleOrientation.VelocityParallel
	pe.Color = ColorSequence.new({ ck(0, WHITE), ck(0.3, color or WHITE), ck(1, color or WHITE) })
	pe.LightEmission = 1
	pe.Brightness = 2
	pe.Squash = NumberSequence.new(0.6)
	pe.Size = NumberSequence.new({ nk(0, 0.5), nk(1, 0.05) })
	pe.Transparency = NumberSequence.new({ nk(0, 0), nk(0.8, 0.3), nk(1, 1) })
	pe.Lifetime = NumberRange.new(0.25, 0.6)
	pe.Speed = NumberRange.new(14, 30)
	pe.Acceleration = Vector3.new(0, -24, 0)
	pe.Drag = 2.5
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Rate = 0
	apply(pe, props)
	pe.Parent = parent
	return pe
end

function K.debris(parent, color, props)
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "SpellDebris"
	pe.Texture = T.debris
	pe.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
	pe.FlipbookMode = Enum.ParticleFlipbookMode.Random
	pe.Color = ColorSequence.new(color or Color3.fromRGB(110, 104, 96))
	pe.LightEmission = 0
	pe.LightInfluence = 1
	pe.Size = NumberSequence.new({ nk(0, 0.55), nk(1, 0.45) })
	pe.Transparency = NumberSequence.new({ nk(0, 0), nk(0.85, 0), nk(1, 1) })
	pe.Lifetime = NumberRange.new(0.9, 1.5)
	pe.Speed = NumberRange.new(12, 26)
	pe.Acceleration = Vector3.new(0, -60, 0)
	pe.SpreadAngle = Vector2.new(55, 55)
	pe.EmissionDirection = Enum.NormalId.Top
	pe.Rotation = NumberRange.new(0, 360)
	pe.RotSpeed = NumberRange.new(-260, 260)
	pe.Rate = 0
	apply(pe, props)
	pe.Parent = parent
	return pe
end

local function flutter(name, tex, parent, color, props)
	local pe = Instance.new("ParticleEmitter")
	pe.Name = name
	pe.Texture = tex
	pe.Color = ColorSequence.new(color)
	pe.LightInfluence = 1
	pe.Size = NumberSequence.new(0.35)
	pe.Transparency = NumberSequence.new({ nk(0, 0), nk(0.85, 0), nk(1, 1) })
	pe.Lifetime = NumberRange.new(2.2, 3.6)
	pe.Speed = NumberRange.new(3, 9)
	pe.Acceleration = Vector3.new(0, -3.2, 0)
	pe.Drag = 1.6
	pe.SpreadAngle = Vector2.new(70, 70)
	pe.Rotation = NumberRange.new(0, 360)
	pe.RotSpeed = NumberRange.new(-200, 200)
	pe.Rate = 0
	apply(pe, props)
	pe.Parent = parent
	return pe
end
function K.leaves(parent, color, props) return flutter("SpellLeaves", T.leaf, parent, color or Color3.fromRGB(96, 120, 46), props) end
function K.petals(parent, color, props) return flutter("SpellPetals", T.petal, parent, color or Color3.fromRGB(255, 196, 214), props) end
function K.feathers(parent, color, props)
	return flutter("SpellFeathers", T.feather, parent, color or Color3.fromRGB(24, 20, 26), apply({ Size = NumberSequence.new(0.7) }, props))
end

function K.iceShards(parent, color, props)
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "SpellIce"
	pe.Texture = T.ice
	pe.Color = ColorSequence.new(color or Color3.fromRGB(200, 236, 255))
	pe.LightEmission = 0.35
	pe.LightInfluence = 0.6
	pe.Size = NumberSequence.new({ nk(0, 0.55), nk(1, 0.35) })
	pe.Transparency = NumberSequence.new({ nk(0, 0.05), nk(0.8, 0.1), nk(1, 1) })
	pe.Lifetime = NumberRange.new(0.6, 1.1)
	pe.Speed = NumberRange.new(10, 22)
	pe.Acceleration = Vector3.new(0, -50, 0)
	pe.SpreadAngle = Vector2.new(70, 70)
	pe.EmissionDirection = Enum.NormalId.Top
	pe.Rotation = NumberRange.new(0, 360)
	pe.RotSpeed = NumberRange.new(-300, 300)
	pe.Rate = 0
	apply(pe, props)
	pe.Parent = parent
	return pe
end

function K.mist(parent, color, size, rate, props)
	return K.smoke(parent, color or Color3.fromRGB(205, 232, 246), size or 6, rate or 10, apply({
		Name = "SpellMist", LightInfluence = 0.6, LightEmission = 0.15,
		Transparency = NumberSequence.new({ nk(0, 0.62), nk(0.5, 0.72), nk(1, 1) }),
		Lifetime = NumberRange.new(2.6, 4.2), Speed = NumberRange.new(0.6, 1.8), Acceleration = Vector3.new(0, 0.3, 0),
	}, props))
end


---------------------------------------------------------------------------- client helpers
local fxRoot
local function root()
	if fxRoot and fxRoot.Parent then return fxRoot end
	fxRoot = workspace:FindFirstChild("SpellFxLocal") or Instance.new("Folder")
	fxRoot.Name = "SpellFxLocal"
	fxRoot.Parent = workspace
	return fxRoot
end
K.root = root

local function holder(cf, size)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	p.Size = size or Vector3.one * 0.2
	p.CFrame = cf
	p.Parent = root()
	return p
end
K.holder = holder

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local function skip()
	local t = { root() }
	for _, n in ipairs({ "SpellFx", "Enemies", "Allies", "SpellMarks" }) do
		local f = workspace:FindFirstChild(n)
		if f then table.insert(t, f) end
	end
	for _, p in ipairs(Players:GetPlayers()) do if p.Character then table.insert(t, p.Character) end end
	return t
end
-- the ground under pos: position + normal (nil when nothing solid is close)
function K.ground(pos, up, down)
	rayParams.FilterDescendantsInstances = skip()
	local o = pos + Vector3.new(0, up or 4, 0)
	for _ = 1, 3 do
		local hit = workspace:Raycast(o, Vector3.new(0, -((up or 4) + (down or 12)), 0), rayParams)
		if not hit then return nil end
		if (hit.Instance.Transparency < 0.9 or hit.Instance.Name == "Collider") and hit.Instance.CanCollide then return hit.Position, hit.Normal, hit.Instance end
		local l = rayParams.FilterDescendantsInstances
		table.insert(l, hit.Instance)
		rayParams.FilterDescendantsInstances = l
	end
	return nil
end

local function flatCF(p, n, yaw)
	n = (n and n.Magnitude > 0.1) and n.Unit or Vector3.yAxis
	local ref = math.abs(n.Y) < 0.95 and Vector3.yAxis or Vector3.xAxis
	local x = ref:Cross(n).Unit
	local z = x:Cross(n).Unit
	return CFrame.fromMatrix(p, x, n, z) * CFrame.Angles(0, yaw or math.random() * math.pi * 2, 0)
end
K.flatCF = flatCF

-- an unlit glowing image on a flat plate (SurfaceGui, LightInfluence 0): seals, shock rings, glowing cracks
local function glowPlate(cf, size, image, color, bright, transp)
	local p = holder(cf, Vector3.new(size, 0.05, size))
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Top
	sg.LightInfluence = 0
	sg.Brightness = bright or 2
	sg.CanvasSize = Vector2.new(512, 512)
	sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	sg.Parent = p
	local im = Instance.new("ImageLabel")
	im.BackgroundTransparency = 1
	im.Size = UDim2.fromScale(1, 1)
	im.Image = image
	im.ImageColor3 = color or WHITE
	im.ImageTransparency = transp or 0
	im.Parent = sg
	return p, im, sg
end
K.glowPlate = glowPlate

-- a short one-shot glow sprite + light (replaces the old neon ball flashes)
function K.glowBurst(pos, color, size, life, core)
	life = life or 0.35
	local h = holder(CFrame.new(pos))
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = T.glow
	pe.Color = ColorSequence.new(core or WHITE, color)
	pe.LightEmission = 1
	pe.Brightness = 3
	pe.Size = NumberSequence.new({ nk(0, size * 0.35), nk(0.25, size), nk(1, size * 1.15) })
	pe.Transparency = NumberSequence.new({ nk(0, 0), nk(0.4, 0.25), nk(1, 1) })
	pe.Lifetime = NumberRange.new(life)
	pe.Speed = NumberRange.new(0)
	pe.Rate = 0
	pe.LockedToPart = true
	pe.ZOffset = 1
	pe.Parent = h
	pe:Emit(1)
	local pl = Instance.new("PointLight")
	pl.Color = color
	pl.Range = math.clamp(size * 2.2, 12, 60)
	pl.Brightness = 3
	pl.Shadows = false
	pl.Parent = h
	TweenService:Create(pl, TweenInfo.new(life * 1.4, Enum.EasingStyle.Quad), { Brightness = 0 }):Play()
	Debris:AddItem(h, life * 1.5 + 0.1)
	return h
end

-- glowing magic circle on the ground: spins, swells in, fades out
function K.seal(pos, color, radius, life, style, spin, normal)
	life = life or 1
	local cf = flatCF(pos + (normal or Vector3.yAxis) * 0.12, normal, 0)
	local img = style == "forbidden" and T.sealForbidden or (style == "runes" and T.runeRing or T.sealOnmyo)
	local p, im = glowPlate(cf, radius * 2, img, color, 2.2, 1)
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local e = os.clock() - t0
		local u = e / life
		if not p.Parent or u >= 1 then
			conn:Disconnect()
			if p.Parent then p:Destroy() end
			return
		end
		local inn = math.clamp(e / 0.18, 0, 1)
		local out = u > 0.72 and (u - 0.72) / 0.28 or 0
		local sc = 0.55 + 0.45 * (1 - (1 - inn) ^ 3)
		p.Size = Vector3.new(radius * 2 * sc, 0.05, radius * 2 * sc)
		p.CFrame = cf * CFrame.Angles(0, (spin or 0.9) * e, 0)
		im.ImageTransparency = math.clamp(1 - inn + out, 0, 1)
	end)
	return p
end

-- flat expanding shock ring on the ground
function K.shockwave(pos, color, radius, life, normal)
	life = life or 0.5
	local cf = flatCF(pos + (normal or Vector3.yAxis) * 0.15, normal)
	local p, im = glowPlate(cf, radius * 0.3, T.shock, color, 2.4, 0)
	TweenService:Create(p, TweenInfo.new(life, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = Vector3.new(radius * 2.2, 0.05, radius * 2.2) }):Play()
	TweenService:Create(im, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { ImageTransparency = 1 }):Play()
	Debris:AddItem(p, life + 0.1)
	return p
end

-- textured energy beam between two attachments (FaceCamera ribbon, scrolling)
function K.stream(a0, a1, color, width, props)
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1 = a0, a1
	b.Texture = T.stream
	b.TextureMode = Enum.TextureMode.Stretch
	b.TextureLength = 1
	b.TextureSpeed = 1.6
	b.FaceCamera = true
	b.LightEmission = 1
	b.LightInfluence = 0
	b.Brightness = 3
	b.Width0, b.Width1 = width, width
	b.Color = ColorSequence.new(color)
	b.Transparency = NumberSequence.new({ nk(0, 0.35), nk(0.15, 0.05), nk(0.85, 0.05), nk(1, 0.6) })
	b.Segments = 10
	apply(b, props)
	b.Parent = a0.Parent
	return b
end

-- vertical light pillar: two scrolling energy ribbons (wide colour + thin white core) + ember lift
function K.pillar(pos, color, core, width, height, life)
	life = life or 0.6
	local h = holder(CFrame.new(pos))
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a1.Position = Vector3.new(0, height, 0)
	a0.Parent, a1.Parent = h, h
	local outer = K.stream(a0, a1, color, width * 1.6, { TextureSpeed = 2.2 })
	local inner = K.stream(a0, a1, core or WHITE, width * 0.55, { TextureSpeed = 3.4, Brightness = 4 })
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local u = (os.clock() - t0) / life
		if u >= 1 or not h.Parent then
			conn:Disconnect()
			if h.Parent then h:Destroy() end
			return
		end
		local grow = math.clamp(u / 0.12, 0, 1)
		a1.Position = Vector3.new(0, height * (0.3 + 0.7 * grow), 0)
		local w = 1 - u ^ 1.6
		outer.Width0, outer.Width1 = width * 1.6 * w, width * 1.2 * w
		inner.Width0, inner.Width1 = width * 0.55 * w, width * 0.4 * w
		local tr = NumberSequence.new({ nk(0, 0.3 + u * 0.7), nk(0.2, u ^ 1.2), nk(0.85, u ^ 1.2), nk(1, 0.7 + u * 0.3) })
		outer.Transparency, inner.Transparency = tr, tr
	end)
	return h
end

-- textured lightning bolt between two points (flickers, swaps bolt shapes)
function K.lightning(a, b, color, width, life)
	life = life or 0.32
	local h = holder(CFrame.new(a))
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Parent = h
	a1.Parent = h
	a0.WorldPosition = a
	a1.WorldPosition = b
	local function bolt(w, bright, col)
		local bm = Instance.new("Beam")
		bm.Attachment0, bm.Attachment1 = a0, a1
		bm.Texture = math.random() < 0.5 and T.lightningA or T.lightningB
		bm.TextureMode = Enum.TextureMode.Stretch
		bm.FaceCamera = true
		bm.LightEmission = 1
		bm.LightInfluence = 0
		bm.Brightness = bright
		bm.Width0, bm.Width1 = w, w
		bm.Color = ColorSequence.new(col)
		bm.Parent = h
		return bm
	end
	local glowB = bolt(width * 4, 2.5, color)
	local coreB = bolt(width * 2.2, 5, WHITE:Lerp(color, 0.25))
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < life and h.Parent do
			local u = (os.clock() - t0) / life
			for _, bm in ipairs({ glowB, coreB }) do
				if math.random() < 0.35 then bm.Texture = (bm.Texture == T.lightningA) and T.lightningB or T.lightningA end
				bm.Transparency = NumberSequence.new(math.clamp(u ^ 1.5 + (math.random() < 0.2 and 0.5 or 0), 0, 1))
			end
			task.wait(0.035)
		end
		if h.Parent then h:Destroy() end
	end)
	local pl = Instance.new("PointLight")
	pl.Color, pl.Range, pl.Brightness = color, 26, 4
	pl.Parent = a1
	return h
end


---------------------------------------------------------------------------- environment: ground marks
-- kind -> texture, default colour, alpha, glowing?, life (s)
local MARK = {
	scorch = { T.scorch, WHITE, 0.0, false, 28 },
	embers = { T.embers, WHITE, 0.0, true, 9 },
	frost = { T.frost, WHITE, 0.0, false, 20 },
	wet = { T.wet, WHITE, 0.0, false, 22 },
	crater = { T.crater, WHITE, 0.0, false, 32 },
	slash = { T.slash, WHITE, 0.0, false, 26 },
	roots = { T.roots, WHITE, 0.0, false, 26 },
	seal = { T.sealOnmyo, Color3.fromRGB(26, 20, 16), 0.15, false, 24 },
	sealForbidden = { T.sealForbidden, Color3.fromRGB(26, 12, 30), 0.15, false, 24 },
	glowCracks = { T.embers, WHITE, 0.0, true, 6 },
}
local MAX_MARKS = 56
local marks = {} -- { part, img (Decal or ImageLabel), glow, born, life, fadeIn, kind, pos, radius, base }
local markFolder
local function marksRoot()
	if markFolder and markFolder.Parent then return markFolder end
	markFolder = workspace:FindFirstChild("SpellMarks") or Instance.new("Folder")
	markFolder.Name = "SpellMarks"
	markFolder.Parent = workspace
	return markFolder
end

local function dropMark(i)
	local m = table.remove(marks, i)
	if m and m.part.Parent then m.part:Destroy() end
end

-- K.mark("scorch", pos, radius, { color=, life=, alpha=, normal=, yaw=, onWall= })
function K.mark(kind, pos, radius, opts)
	if not IS_CLIENT then return end
	opts = opts or {}
	local def = MARK[kind]
	if not def then return end
	local p, n = pos, opts.normal
	if not n then
		local gp, gn = K.ground(pos, opts.up or 3, opts.down or 10)
		if not gp then return end
		p, n = gp, gn
	end
	if #marks >= MAX_MARKS then dropMark(1) end
	local size = radius * 2
	local cf = flatCF(p + n * (0.035 + #marks * 0.0009), n, opts.yaw)
	local part = Instance.new("Part")
	part.Name = "Mark_" .. kind
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Transparency = 1
	part.Size = Vector3.new(size, 0.05, size)
	part.CFrame = cf
	local img
	local glow = def[4]
	if glow then
		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Top
		sg.LightInfluence = 0
		sg.Brightness = opts.bright or 1.6
		sg.CanvasSize = Vector2.new(512, 512)
		sg.Parent = part
		img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.Size = UDim2.fromScale(1, 1)
		img.Image = def[1]
		img.ImageColor3 = opts.color or def[2]
		img.ImageTransparency = 1
		img.Parent = sg
	else
		img = Instance.new("Decal")
		img.Face = Enum.NormalId.Top
		img.Texture = def[1]
		img.Color3 = opts.color or def[2]
		img.Transparency = 1
		img.Parent = part
	end
	part.Parent = marksRoot()
	table.insert(marks, {
		part = part, img = img, glow = glow, born = os.clock(), life = opts.life or def[5], fadeIn = opts.fadeIn or 0.18,
		kind = kind, pos = p, radius = radius, base = opts.alpha or def[3],
	})
	return part
end

-- everything near pos that burns (ground fires, ember marks) goes out in a puff of steam
local fires = {} -- { holder, emitters = {}, light, untilT, pos, radius }
function K.extinguish(pos, radius)
	if not IS_CLIENT then return 0 end
	local n = 0
	for i = #fires, 1, -1 do
		local f = fires[i]
		if (f.pos - pos).Magnitude <= radius + f.radius then
			f.untilT = 0
			n += 1
		end
	end
	for _, m in ipairs(marks) do
		if (m.kind == "embers" or m.kind == "glowCracks") and (m.pos - pos).Magnitude <= radius + m.radius then
			m.life = math.min(m.life, os.clock() - m.born + 0.4)
			n += 1
		end
	end
	if n > 0 then
		local h = holder(CFrame.new(pos + Vector3.new(0, 1, 0)), Vector3.new(radius * 1.6, 1, radius * 1.6))
		local st = K.smoke(h, Color3.fromRGB(226, 230, 236), 4, 0, { Shape = Enum.ParticleEmitterShape.Box, Acceleration = Vector3.new(0, 5, 0) })
		st:Emit(math.clamp(n * 6, 8, 40))
		Debris:AddItem(h, 3)
	end
	return n
end

-- a patch of fire that stays on the ground for a while (client, flipbook flames + smoke + embers + light)
function K.groundFire(pos, radius, dur, color)
	if not IS_CLIENT then return end
	local gp = K.ground(pos, 3, 10)
	if not gp then return end
	color = color or Color3.fromRGB(255, 130, 46)
	local h = holder(CFrame.new(gp + Vector3.new(0, 0.25, 0)), Vector3.new(radius * 1.7, 0.4, radius * 1.7))
	local fl = K.fire(h, color, math.clamp(radius * 0.55, 1.2, 3.2), math.floor(math.clamp(radius * radius * 0.9, 8, 60)), {
		Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
	})
	local sm = K.smoke(h, Color3.fromRGB(46, 42, 40), math.clamp(radius * 0.8, 2, 6), math.clamp(radius * 0.6, 2, 8), { Shape = Enum.ParticleEmitterShape.Box })
	local em = K.embers(h, color, math.clamp(radius * 2, 4, 20), { Shape = Enum.ParticleEmitterShape.Box })
	local pl = Instance.new("PointLight")
	pl.Color, pl.Range, pl.Brightness, pl.Shadows = color, math.clamp(radius * 2.6, 10, 36), 1.8, true
	pl.Parent = h
	table.insert(fires, { holder = h, emitters = { fl, sm, em }, light = pl, untilT = os.clock() + (dur or 5), pos = gp, radius = radius })
	return h
end

-- one loop fades the marks and lets fires burn out (flicker the fire lights while they burn)
if IS_CLIENT then
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for i = #marks, 1, -1 do
			local m = marks[i]
			if not m.part.Parent then
				table.remove(marks, i)
			else
				local e = now - m.born
				local a
				if e < m.fadeIn then
					a = 1 - (1 - m.base) * (e / m.fadeIn)
				elseif e > m.life - 2.5 then
					a = m.base + (1 - m.base) * math.clamp((e - (m.life - 2.5)) / 2.5, 0, 1)
				else
					a = m.base
				end
				if m.glow then
					-- glowing marks cool down: bright at first, then dim before they fade
					local cool = math.clamp(e / math.max(1, m.life * 0.7), 0, 1)
					m.img.ImageTransparency = math.clamp(a + cool * 0.45, 0, 1)
				else
					m.img.Transparency = a
				end
				if e >= m.life then dropMark(i) end
			end
		end
		for i = #fires, 1, -1 do
			local f = fires[i]
			if now >= f.untilT or not f.holder.Parent then
				table.remove(fires, i)
				for _, pe in ipairs(f.emitters) do pe.Enabled = false end
				if f.light.Parent then TweenService:Create(f.light, TweenInfo.new(0.8), { Brightness = 0 }):Play() end
				Debris:AddItem(f.holder, 2.6)
			elseif f.light.Parent then
				f.light.Brightness = 1.5 + math.noise(now * 6, i) * 0.7
			end
		end
	end)
end

---------------------------------------------------------------------------- environment: street lights
-- mode: "flicker" (a surge stutters them), "surge" (flare up then flicker), "drain" (the dark eats the light),
-- "blood" (they bleed red for a while). Restores every light exactly as it was.
local lightBusy = {}
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
function K.lights(pos, radius, dur, mode, color)
	if not IS_CLIENT then return 0 end
	overlap.FilterDescendantsInstances = skip()
	local found = {}
	for _, part in ipairs(workspace:GetPartBoundsInRadius(pos, radius, overlap)) do
		for _, l in ipairs(part:GetChildren()) do
			if l:IsA("Light") and l.Enabled and not lightBusy[l] then table.insert(found, l) end
		end
		if #found >= 24 then break end
	end
	for _, l in ipairs(found) do
		lightBusy[l] = true
		local b0, c0 = l.Brightness, l.Color
		task.spawn(function()
			local t0 = os.clock()
			local delay = ((l.Parent and l.Parent:IsA("BasePart") and (l.Parent.Position - pos).Magnitude) or 0) / 120
			task.wait(delay)
			while os.clock() - t0 < dur and l.Parent do
				local u = (os.clock() - t0) / dur
				if mode == "drain" then
					l.Brightness = b0 * math.clamp(u < 0.15 and 1 - u / 0.15 or (u > 0.85 and (u - 0.85) / 0.15 or 0), 0, 1)
				elseif mode == "blood" then
					l.Color = c0:Lerp(color or Color3.fromRGB(255, 40, 60), math.clamp(math.min(u / 0.1, (1 - u) / 0.15), 0, 1))
					l.Brightness = b0 * (0.85 + 0.25 * math.random())
				elseif mode == "surge" and u < 0.15 then
					l.Brightness = b0 * 3
				else
					l.Brightness = (math.random() < 0.45) and b0 * (0.05 + math.random() * 0.3) or b0 * (1 + math.random() * 0.6)
				end
				task.wait(mode == "drain" and 0.03 or 0.05 + math.random() * 0.07)
			end
			if l.Parent then l.Brightness, l.Color = b0, c0 end
			lightBusy[l] = nil
		end)
	end
	return #found
end

---------------------------------------------------------------------------- environment: buildings (server)
-- heavy spells hit buildings like explosives do (DestructionService): breaches, collapses, barrels go up.
-- silent = DestructionService plays no grenade blast of its own; the spell already has its look.
function K.serverBlast(pos, radius, buildingDamage, player)
	if IS_CLIENT then return end
	if _G.TLN_Explode then
		pcall(_G.TLN_Explode, pos, { radius = radius, damage = 0, building = buildingDamage, player = player, kind = "spell", noise = 0, silent = true })
	end
end

return K

-- (solid 1) Dec 25 2026
