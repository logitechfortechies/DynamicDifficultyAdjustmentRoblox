--!nocheck
-- ImpactFx (ModuleScript, ReplicatedStorage.HorrorGame.Modules, all places: keep identical) - Dec 23 2026
-- What a round, a blade or a boot does to the thing it hits. Client only.
--   ImpactFx.play(data)   data = { position, normal, hitPart, isHumanoid, dir, power, zone, skinId }
--   ImpactFx.world(pos, normal, part, power, opts)    a surface: dust, chips, sparks, splinters, a hole, a sound
--   ImpactFx.flesh(pos, normal, dir, power, zone, blunt)     a body: dark Kegare, a stain on whatever is behind it
--   ImpactFx.surfaceOf(part, pos, normal) -> name     (part attribute Surface = "metal" etc. overrides the guess)
-- Everything is pooled: no part, emitter or sound is made per shot. Nothing here glows except real sparks.
-- NEON: sounds are in SOUNDS below. Add your ids there; nil lists fall back to a neighbour.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ContentProvider = game:GetService("ContentProvider")

local M = {}
local rnd = Random.new()
local function id(n) return "rbxassetid://" .. tostring(n) end
local function nk(t, v) return NumberSequenceKeypoint.new(t, v) end
local function nke(t, v, e) return NumberSequenceKeypoint.new(t, v, e) end
local rgb = Color3.fromRGB

local TEX = {
	smoke = id(138041823087099), chips = id(114802085383970), spark = id(131998586030108), shard = id(78156731495561), leaf = id(112805449292278),
	spray = id(76969817456749),
	concrete = { id(78957258254414), id(129903339528760) }, metal = { id(73460812515400) }, wood = { id(90605037005896) }, glass = { id(85747295369754) },
	stain = { id(93255890751251), id(112518942701317), id(139468282377838), id(111482292512746) },
}
M.TEX = TEX

-- { id, start (s into the file), volume }  Pro Sound Effects (Roblox's own licensed library) unless noted
local SOUNDS = {
	concrete = { { 9114114690, 0, 0.55 }, { 9114114474, 0, 0.55 }, { 9114114604, 0, 0.55 } },
	dirt     = { { 9114102811, 0, 0.6 }, { 9118767941, 0, 0.7 }, { 9118767967, 0, 0.7 }, { 9118768545, 0, 0.7 } },
	wood     = { { 9120962232, 0, 0.55 }, { 9120962381, 0, 0.5 }, { 9119484178, 0, 0.45 } },
	metal    = { { 9119651975, 0, 0.55 }, { 9113633916, 0, 0.4 }, { 9113634070, 0, 0.4 }, { 9113633912, 0, 0.4 } },
	ricochet = { { 9118169272, 0, 0.35 }, { 9118169779, 0, 0.35 }, { 9113634061, 0, 0.35 }, { 9113634065, 0, 0.35 } },
	flesh    = { { 93187250058836, 0, 1.1 }, { 118429653763779, 0, 1.1 }, { 17545048936, 0, 1.1 } }, -- already in the game
	heavy    = { { 9113489220, 0, 0.5 } },
}
M.SOUNDS = SOUNDS
local SOUND_FALLBACK = { stone = "concrete", asphalt = "concrete", plaster = "concrete", tile = "concrete", glass = "metal",
	leaves = "dirt", cloth = "dirt", rubber = "dirt", water = "dirt" }

-- dust = colour, size, count; chips = colour, size, count; spark = chance, count; hole = texture set, size range
local SURF = {
	concrete = { dust = { rgb(158, 154, 146), 1.0, 5 }, chips = { rgb(140, 136, 128), 0.085, 11 }, spark = { 0.25, 4 }, hole = { "concrete", 0.36, 0.54 }, ric = 0.08 },
	stone    = { dust = { rgb(128, 125, 118), 0.9, 4 }, chips = { rgb(104, 101, 95), 0.09, 10 }, spark = { 0.4, 5 }, hole = { "concrete", 0.32, 0.46 }, ric = 0.16 },
	asphalt  = { dust = { rgb(96, 93, 88), 0.9, 4 }, chips = { rgb(48, 47, 46), 0.08, 12 }, spark = { 0.25, 4 }, hole = { "concrete", 0.30, 0.42, rgb(120, 118, 114) }, ric = 0.1 },
	plaster  = { dust = { rgb(205, 199, 188), 1.25, 6 }, chips = { rgb(190, 184, 172), 0.085, 11 }, spark = { 0, 0 }, hole = { "concrete", 0.36, 0.56, rgb(255, 250, 240) }, ric = 0 },
	tile     = { dust = { rgb(196, 194, 188), 0.8, 3 }, chips = { rgb(205, 203, 198), 0.1, 11 }, spark = { 0.15, 3 }, hole = { "concrete", 0.34, 0.5, rgb(255, 255, 252) }, ric = 0.05 },
	wood     = { dust = { rgb(166, 138, 104), 0.75, 3 }, chips = { rgb(176, 138, 92), 0.13, 10, 1.6 }, spark = { 0, 0 }, hole = { "wood", 0.42, 0.6 }, ric = 0 },
	metal    = { dust = { rgb(120, 118, 114), 0.45, 1 }, spark = { 1, 11 }, hole = { "metal", 0.20, 0.28 }, ric = 0.3 },
	glass    = { dust = { rgb(226, 232, 234), 0.5, 1 }, shards = 9, spark = { 0, 0 }, hole = { "glass", 0.8, 1.2 }, ric = 0 },
	dirt     = { dust = { rgb(112, 94, 72), 1.35, 6 }, chips = { rgb(70, 56, 42), 0.11, 13 }, spark = { 0, 0 }, ric = 0 },
	leaves   = { leaves = 6, spark = { 0, 0 }, ric = 0 },
	cloth    = { dust = { rgb(150, 142, 128), 0.6, 2 }, spark = { 0, 0 }, ric = 0 },
	rubber   = { dust = { rgb(52, 50, 48), 0.5, 2 }, chips = { rgb(26, 25, 25), 0.07, 5 }, spark = { 0, 0 }, ric = 0 },
}
M.SURF = SURF

---------------------------------------------------------------------------- what is it made of
local BY_MATERIAL = {
	Concrete = "concrete", Pavement = "concrete", Brick = "concrete", Limestone = "stone", Cobblestone = "stone", Slate = "stone", Granite = "stone",
	Marble = "stone", Sandstone = "stone", Rock = "stone", Basalt = "stone", CrackedLava = "stone", Pebble = "stone", Salt = "stone", Asphalt = "asphalt",
	Plaster = "plaster", CeramicTiles = "tile", ClayRoofTiles = "tile", RoofShingles = "tile", Wood = "wood", WoodPlanks = "wood", Cardboard = "cloth",
	Metal = "metal", CorrodedMetal = "metal", DiamondPlate = "metal", Foil = "metal", Glass = "glass", Ice = "glass", Glacier = "stone", Neon = "glass",
	ForceField = "glass", Sand = "dirt", Grass = "dirt", LeafyGrass = "dirt", Ground = "dirt", Mud = "dirt", Snow = "dirt", Fabric = "cloth", Carpet = "cloth",
	Leather = "cloth", Rubber = "rubber", Water = "dirt",
}
-- textured meshes are all Plastic to Roblox: go by the name of the part, then of the model it belongs to
local BY_NAME = {
	{ "leaves", { "conifer", "foliage", "leaf", "leaves", "reeds", "fern", "ivy", "briar", "bush", "grass" } },
	{ "glass", { "glass", "window_black", "lens", "screen", "bezel", "headlight", "lamp", "bulb" } },
	{ "cloth", { "cloth", "fabric", "cusion", "cushion", "tarp", "curtain", "sandbag", "paper", "rope", "shide", "mattress", "sofa", "seat" } },
	{ "rubber", { "rubber", "tyre", "tire", "wheel", "mudflap" } },
	{ "wood", { "wood", "lacquer", "plank", "crate", "shelf", "haft", "torii", "bench", "pallet", "cabinet", "desk", "table" } },
	{ "stone", { "stone", "rock", "_baked", "komainu", "granite", "fountain", "statue" } },
	{ "tile", { "roof_tile", "tile" } },
	{ "asphalt", { "asphalt", "road", "street" } },
	{ "metal", { "metal", "steel", "bronze", "iron", "hmv", "humvee", "jayhawk", "van", "truck", "car_", "bus", "barrel", "drain", "container", "shutter", "pole", "guard",
		"bollard", "plate", "missile", "hull", "cabin", "rotor", "chassis", "gear", "bumper", "exterior", "locker", "generator", "machine", "vending", "vm", "panel", "jerry",
		"ammo", "gascap", "door", "fence", "rail", "pipe", "tank", "sign", "radio", "can" } },
	{ "plaster", { "plaster", "wall", "core", "siding", "ceiling", "building", "floor", "trim", "interior", "mansion", "shop", "house" } },
}
local EXACT = { AC = "metal", ACDark = "metal", Body = "metal" }
local function byName(s)
	s = s:lower()
	for _, row in ipairs(BY_NAME) do
		for _, w in ipairs(row[2]) do
			if s:find(w, 1, true) then return row[1] end
		end
	end
	return nil
end
local terrainParams = RaycastParams.new()
terrainParams.FilterType = Enum.RaycastFilterType.Include
terrainParams.FilterDescendantsInstances = { workspace.Terrain }
function M.surfaceOf(part, pos, normal)
	if typeof(part) ~= "Instance" or not part:IsA("BasePart") then return "concrete" end
	local forced = part:GetAttribute("Surface")
	if type(forced) == "string" and SURF[forced] then return forced end
	if part:GetAttribute("BulletShield") then return "metal" end
	if part:GetAttribute("RangeTarget") then return "cloth" end
	if part:IsA("Terrain") then
		local hit = pos and workspace:Raycast(pos + (normal or Vector3.yAxis) * 0.4, (normal or Vector3.yAxis) * -1.2, terrainParams)
		return hit and BY_MATERIAL[hit.Material.Name] or "dirt"
	end
	local mat = part.Material
	if mat ~= Enum.Material.Plastic and mat ~= Enum.Material.SmoothPlastic then return BY_MATERIAL[mat.Name] or "concrete" end
	if EXACT[part.Name] then return EXACT[part.Name] end
	local got = byName(part.Name)
	if got then return got end
	local m, tries = part.Parent, 0
	while m and m ~= workspace and tries < 3 do
		got = byName(m.Name)
		if got then return got end
		m = m.Parent
		tries += 1
	end
	return "plaster"
end

---------------------------------------------------------------------------- pools
local host
local function hostPart()
	if host and host.Parent then return host end
	host = Instance.new("Part")
	host.Name = "ImpactFxHost"
	host.Anchored, host.CanCollide, host.CanQuery, host.CanTouch, host.CastShadow = true, false, false, false, false
	host.Transparency, host.Size, host.CFrame = 1, Vector3.one * 0.1, CFrame.identity
	host.Parent = workspace
	return host
end

local function emitter(att, props)
	local pe = Instance.new("ParticleEmitter")
	pe.Rate = 0
	pe.LightEmission, pe.LightInfluence = 0, 1
	pe.EmissionDirection = Enum.NormalId.Front
	pe.Rotation = NumberRange.new(0, 360)
	for k, v in pairs(props) do pe[k] = v end
	pe.Parent = att
	return pe
end
local function dustPuff(att, c, size)
	return emitter(att, { Name = "Puff", Texture = TEX.smoke, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
		Color = ColorSequence.new(c), Size = NumberSequence.new({ nk(0, size * 0.25), nk(0.25, size * 0.8), nk(1, size * 1.35) }),
		Transparency = NumberSequence.new({ nk(0, 0.35), nk(0.35, 0.6), nk(1, 1) }), Lifetime = NumberRange.new(0.35, 0.75), Speed = NumberRange.new(3, 9), Drag = 6,
		SpreadAngle = Vector2.new(26, 26), RotSpeed = NumberRange.new(-50, 50), Acceleration = Vector3.new(0, -1.5, 0) })
end
local function dustHang(att, c, size)
	return emitter(att, { Name = "Hang", Texture = TEX.smoke, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
		Color = ColorSequence.new(c), Size = NumberSequence.new({ nk(0, size * 0.5), nk(1, size * 2.4) }), Transparency = NumberSequence.new({ nk(0, 0.78), nk(0.4, 0.86), nk(1, 1) }),
		Lifetime = NumberRange.new(1.3, 2.3), Speed = NumberRange.new(0.4, 1.4), Drag = 1.5, SpreadAngle = Vector2.new(50, 50), RotSpeed = NumberRange.new(-14, 14),
		Acceleration = Vector3.new(0, -0.35, 0) })
end
local function chipsOf(att, c, size, stretch)
	return emitter(att, { Name = "Chips", Texture = TEX.chips, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.Random,
		Color = ColorSequence.new(c), Size = NumberSequence.new({ nke(0, size, size * 0.55), nke(1, size * 0.8, size * 0.4) }), Squash = NumberSequence.new(stretch or 0),
		Transparency = NumberSequence.new({ nk(0, 0), nk(0.85, 0), nk(1, 1) }), Lifetime = NumberRange.new(0.45, 0.95), Speed = NumberRange.new(7, 22), Drag = 0.6,
		Acceleration = Vector3.new(0, -62, 0), SpreadAngle = Vector2.new(48, 48), RotSpeed = NumberRange.new(-500, 500) })
end
local function sparksOf(att)
	return emitter(att, { Name = "Sparks", Texture = TEX.spark, Orientation = Enum.ParticleOrientation.VelocityParallel, LightEmission = 0.9, LightInfluence = 0, Rotation = NumberRange.new(0),
		Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(255, 236, 196)), ColorSequenceKeypoint.new(0.35, rgb(255, 176, 84)), ColorSequenceKeypoint.new(1, rgb(190, 62, 18)) }),
		Size = NumberSequence.new({ nke(0, 0.22, 0.1), nk(1, 0.02) }), Squash = NumberSequence.new(0.9), Transparency = NumberSequence.new({ nk(0, 0), nk(0.7, 0.2), nk(1, 1) }),
		Lifetime = NumberRange.new(0.12, 0.42), Speed = NumberRange.new(14, 44), Drag = 3, Acceleration = Vector3.new(0, -48, 0), SpreadAngle = Vector2.new(52, 52) })
end

local RIGS = 6
local pools = {}
local function pool(kind)
	local p = pools[kind]
	if p then return p end
	p = { i = 0 }
	pools[kind] = p
	for n = 1, RIGS do
		local att = Instance.new("Attachment")
		att.Name = "Impact_" .. kind
		att.Parent = hostPart()
		local r = { att = att }
		if kind == "flesh" then
			r.spray = emitter(att, { Name = "Spray", Texture = TEX.spray, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
				Color = ColorSequence.new(rgb(58, 16, 18), rgb(26, 8, 10)), Size = NumberSequence.new({ nk(0, 0.7), nk(1, 1.9) }), Transparency = NumberSequence.new({ nk(0, 0), nk(0.75, 0.15), nk(1, 0.9) }),
				Lifetime = NumberRange.new(0.26, 0.4), Speed = NumberRange.new(1.5, 4), SpreadAngle = Vector2.new(20, 20), Acceleration = Vector3.new(0, -10, 0) })
			r.mist = emitter(att, { Name = "Mist", Texture = TEX.smoke, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
				Color = ColorSequence.new(rgb(44, 18, 20), rgb(24, 14, 16)), Size = NumberSequence.new({ nk(0, 0.25), nk(1, 1.3) }), Transparency = NumberSequence.new({ nk(0, 0.5), nk(0.5, 0.75), nk(1, 1) }),
				Lifetime = NumberRange.new(0.35, 0.7), Speed = NumberRange.new(1.5, 5), Drag = 4, SpreadAngle = Vector2.new(30, 30), RotSpeed = NumberRange.new(-40, 40) })
			r.drops = emitter(att, { Name = "Drops", Texture = TEX.chips, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.Random,
				Color = ColorSequence.new(rgb(34, 9, 11)), Size = NumberSequence.new({ nke(0, 0.045, 0.02), nke(1, 0.035, 0.015) }), Transparency = NumberSequence.new({ nk(0, 0), nk(0.9, 0), nk(1, 1) }), Lifetime = NumberRange.new(0.4, 0.8),
				Speed = NumberRange.new(4, 15), Acceleration = Vector3.new(0, -66, 0), SpreadAngle = Vector2.new(38, 38), RotSpeed = NumberRange.new(-300, 300) })
		else
			local s = SURF[kind]
			if s.dust then r.puff, r.hang = dustPuff(att, s.dust[1], s.dust[2]), dustHang(att, s.dust[1], s.dust[2]) end
			if s.chips then r.chips = chipsOf(att, s.chips[1], s.chips[2], s.chips[4]) end
			if s.spark and s.spark[1] > 0 then r.sparks = sparksOf(att) end
			if s.shards then
				r.shards = emitter(att, { Name = "Shards", Texture = TEX.shard, Color = ColorSequence.new(rgb(214, 226, 230)), Size = NumberSequence.new({ nke(0, 0.16, 0.08), nke(1, 0.1, 0.05) }),
					Transparency = NumberSequence.new({ nk(0, 0.15), nk(0.85, 0.2), nk(1, 1) }), Lifetime = NumberRange.new(0.5, 0.95), Speed = NumberRange.new(5, 17), Acceleration = Vector3.new(0, -58, 0),
					SpreadAngle = Vector2.new(48, 48), RotSpeed = NumberRange.new(-420, 420) })
			end
			if s.leaves then
				r.leaves = emitter(att, { Name = "Leaves", Texture = TEX.leaf, Color = ColorSequence.new(rgb(78, 92, 46)), Size = NumberSequence.new(0.26), Transparency = NumberSequence.new({ nk(0, 0), nk(0.85, 0), nk(1, 1) }),
					Lifetime = NumberRange.new(1.4, 2.6), Speed = NumberRange.new(2, 8), Drag = 2.2, Acceleration = Vector3.new(0, -5, 0), SpreadAngle = Vector2.new(75, 75), RotSpeed = NumberRange.new(-220, 220) })
			end
		end
		p[n] = r
	end
	return p
end
local function nextRig(kind)
	local p = pool(kind)
	p.i = p.i % RIGS + 1
	return p[p.i]
end

local sounds, soundI = {}, 0
local function sound(kind, pos, vol, pitch)
	local list = SOUNDS[kind] or SOUNDS[SOUND_FALLBACK[kind] or "concrete"]
	if not list or #list == 0 then return end
	local e = list[rnd:NextInteger(1, #list)]
	soundI = soundI % 18 + 1
	local s = sounds[soundI]
	if not s or not s.att.Parent then
		local att = Instance.new("Attachment")
		att.Name = "ImpactSound"
		att.Parent = hostPart()
		local snd = Instance.new("Sound")
		snd.RollOffMode, snd.RollOffMinDistance, snd.RollOffMaxDistance = Enum.RollOffMode.InverseTapered, 9, 150
		snd.Parent = att
		s = { att = att, snd = snd }
		sounds[soundI] = s
	end
	s.att.WorldPosition = pos
	local snd = s.snd
	snd:Stop()
	snd.SoundId = id(e[1])
	snd.Volume = e[3] * (vol or 1)
	snd.PlaybackSpeed = (pitch or 1) * rnd:NextNumber(0.92, 1.08)
	snd.TimePosition = e[2]
	snd:Play()
end
M.sound = sound

---------------------------------------------------------------------------- marks that stay (holes, stains)
local function decalPool(size, name)
	return { n = 0, size = size, name = name, list = {} }
end
local holes, stains = decalPool(80, "BulletHole"), decalPool(40, "KegareStain")
local function mark(p, tex, cf, w, h, color, on, hold, fade, trans)
	p.n = p.n % p.size + 1
	local r = p.list[p.n]
	if not r or not r.part.Parent then
		local part = Instance.new("Part")
		part.Name = p.name
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow, part.Massless = true, false, false, false, false, true
		part.Transparency = 1
		local d = Instance.new("Decal")
		d.Face = Enum.NormalId.Front
		d.Parent = part
		r = { part = part, decal = d }
		p.list[p.n] = r
	end
	if r.weld then r.weld:Destroy() r.weld = nil end
	if r.tween then r.tween:Cancel() r.tween = nil end
	local part, d = r.part, r.decal
	part.Anchored = true
	part.Size = Vector3.new(w, h, 0.05)
	part.CFrame = cf * CFrame.new(0, 0, 0.012)
	d.Texture = tex
	d.Color3 = color or Color3.new(1, 1, 1)
	d.Transparency = trans or 0
	part.Parent = hostPart()
	r.on = on
	r.diesAt = os.clock() + hold
	r.fade = fade
	r.live = true
	if on and on:IsA("BasePart") and not on:IsA("Terrain") and not on.Anchored then
		part.Anchored = false -- before the weld: an anchored hole stops the whole vehicle it sits on
		part.AssemblyLinearVelocity = on.AssemblyLinearVelocity
		local w2 = Instance.new("WeldConstraint")
		w2.Part0, w2.Part1 = part, on
		w2.Parent = part
		r.weld = w2
	end
	return r
end
-- a mark goes with the thing it is on (broken walls, doors, cars taken away)
task.spawn(function()
	while true do
		task.wait(0.5)
		local now = os.clock()
		for _, p in ipairs({ holes, stains }) do
			for _, r in pairs(p.list) do
				if r.live then
					local gone = r.on and (not r.on:IsDescendantOf(workspace) or (r.on.Transparency >= 0.95 and not r.on:IsA("Terrain")))
					if gone then
						r.live = false
						r.part.Parent = nil
						if r.weld then r.weld:Destroy() r.weld = nil end
					elseif now > r.diesAt then
						r.live = false
						r.tween = TweenService:Create(r.decal, TweenInfo.new(r.fade), { Transparency = 1 })
						r.tween:Play()
					end
				end
			end
		end
	end
end)

local function lookAlong(pos, n)
	local up = math.abs(n.Y) > 0.98 and Vector3.xAxis or Vector3.yAxis
	return CFrame.lookAt(pos, pos + n, up)
end

---------------------------------------------------------------------------- how much is going on right now
local windowAt, windowN = 0, 0
local function crowd()
	local now = os.clock()
	if now - windowAt > 0.07 then windowAt, windowN = now, 0 end
	windowN += 1
	return windowN
end
local function detail()
	local s = _G.TLN_SETTINGS
	if s and (s.Particles == false or s.PerformanceMode == true) then return 0.45 end
	return 1
end
local function near(pos, range)
	local cam = workspace.CurrentCamera
	return cam ~= nil and (cam.CFrame.Position - pos).Magnitude < range
end
local function emit(pe, n)
	if pe and n > 0 then pe:Emit(math.max(1, math.floor(n + rnd:NextNumber()))) end
end

---------------------------------------------------------------------------- a surface
function M.world(pos, normal, part, power, opts)
	opts = opts or {}
	if not near(pos, 260) then return end
	local n = (typeof(normal) == "Vector3" and normal.Magnitude > 0.01) and normal.Unit or Vector3.yAxis
	power = math.clamp(power or 1, 0.3, 2.4)
	local kind = opts.surface or M.surfaceOf(part, pos, n)
	local s = SURF[kind] or SURF.concrete
	local k = crowd()
	local q = detail() * (k <= 2 and 1 or (k <= 5 and 0.55 or 0.3)) * math.sqrt(power)
	if near(pos, 170) then
		local r = nextRig(SURF[kind] and kind or "concrete")
		r.att.WorldCFrame = lookAlong(pos + n * 0.05, n)
		if s.dust then
			emit(r.puff, s.dust[3] * q)
			if k <= 3 then emit(r.hang, s.dust[3] * 0.35 * q) end
		end
		if s.chips then emit(r.chips, s.chips[3] * q) end
		if r.sparks and rnd:NextNumber() < s.spark[1] then emit(r.sparks, s.spark[2] * q) end
		if s.shards then emit(r.shards, s.shards * q) end
		if s.leaves then emit(r.leaves, s.leaves * q) end
	end
	if k <= 2 and opts.silent ~= true then
		sound(kind, pos, math.clamp(0.55 + power * 0.35, 0.5, 1.4) * (k == 1 and 1 or 0.6), opts.pitch)
		if s.ric > 0 and rnd:NextNumber() < s.ric and opts.noRicochet ~= true then
			task.delay(0.03, sound, "ricochet", pos, 0.8, rnd:NextNumber(0.95, 1.2))
		end
	end
	local shell = part and part:IsA("BasePart") and not part:IsA("Terrain") and not part.Anchored and part.Transparency >= 0.95 -- the hull of a vehicle: nobody sees a hole on it
	if s.hole and opts.noHole ~= true and not shell and not (part and part:GetAttribute("RangeTarget")) then
		local w = rnd:NextNumber(s.hole[2], s.hole[3]) * math.clamp(0.75 + power * 0.25, 0.8, 1.35)
		local set = TEX[s.hole[1]]
		local cf = lookAlong(pos, n)
		cf *= CFrame.Angles(0, 0, s.hole[1] == "wood" and rnd:NextNumber(-0.12, 0.12) or rnd:NextNumber(0, math.pi * 2)) -- splinters run with the grain
		mark(holes, set[rnd:NextInteger(1, #set)], cf, w, w, s.hole[4], part, 40, 5)
	end
	return kind
end

---------------------------------------------------------------------------- a body
local stainParams = RaycastParams.new()
stainParams.FilterType = Enum.RaycastFilterType.Exclude
local stainSkip, stainSkipAt = {}, 0
local function refreshSkip()
	local now = os.clock()
	if now < stainSkipAt then return end
	stainSkipAt = now + 1
	table.clear(stainSkip)
	for _, nm in ipairs({ "Enemies", "Allies", "NPCs", "LobbyNPCs", "SpellFx", "SpellFxLocal", "SpellMarks", "Items", "DroppedBags", "Lobby" }) do
		local f = workspace:FindFirstChild(nm)
		if f and nm ~= "Lobby" then table.insert(stainSkip, f) end
	end
	for _, p in ipairs(Players:GetPlayers()) do if p.Character then table.insert(stainSkip, p.Character) end end
	stainParams.FilterDescendantsInstances = stainSkip
end
local lastStain = 0
function M.stain(pos, dir, size)
	refreshSkip()
	local hit = workspace:Raycast(pos, dir, stainParams)
	if not hit or hit.Instance.Transparency > 0.6 or not hit.Instance.CanCollide or hit.Instance:FindFirstAncestorOfClass("Model") and hit.Instance:FindFirstAncestorOfClass("Model"):FindFirstChildOfClass("Humanoid") then return false end
	local cf = lookAlong(hit.Position, hit.Normal) * CFrame.Angles(0, 0, rnd:NextNumber(0, math.pi * 2))
	local r = mark(stains, TEX.stain[rnd:NextInteger(1, 4)], cf, size, size * rnd:NextNumber(0.85, 1.15), nil, hit.Instance, 45, 8, 0.06)
	return r ~= nil
end

function M.flesh(pos, normal, dir, power, zone, blunt)
	if not near(pos, 200) then return end
	local n = (typeof(normal) == "Vector3" and normal.Magnitude > 0.01) and normal.Unit or Vector3.yAxis
	power = math.clamp(power or 1, 0.3, 2.4)
	local k = crowd()
	local q = detail() * (k <= 2 and 1 or 0.45)
	local head = zone == "head"
	if blunt then
		-- a fist or a boot: dust off the clothes, and only a hard one brings up any Kegare
		local c = nextRig("cloth")
		c.att.WorldCFrame = lookAlong(pos + n * 0.1, n)
		emit(c.puff, 2 * q * power)
		if power < 1.6 then return end
		power *= 0.62
	end
	local r = nextRig("flesh")
	r.att.WorldCFrame = lookAlong(pos + n * 0.08, n)
	local size = (head and 1.25 or 0.95) * (0.65 + power * 0.35)
	r.spray.Size = NumberSequence.new({ nk(0, size * 0.55), nk(1, size * 1.7) })
	if k <= 3 then r.spray:Emit(1) end
	emit(r.mist, (head and 3 or 2) * q)
	emit(r.drops, (head and 8 or 5) * q * power)
	-- a strong hit goes through, and marks what is behind
	if dir and dir.Magnitude > 0.1 then
		dir = dir.Unit
		if power > 1.15 and k <= 2 then
			local x = nextRig("flesh")
			x.att.WorldCFrame = lookAlong(pos + dir * 1.1, dir)
			x.spray.Size = NumberSequence.new({ nk(0, size * 0.5), nk(1, size * 1.9) })
			x.spray:Emit(1)
			emit(x.drops, 5 * q * power)
		end
		local now = os.clock()
		if now - lastStain > 0.09 then
			lastStain = now
			local sz = rnd:NextNumber(0.9, 1.5) * (0.6 + power * 0.45)
			if not M.stain(pos + dir * 0.6, dir * 8, sz) then
				M.stain(pos + dir * rnd:NextNumber(0.8, 2.4), Vector3.new(0, -7, 0), sz * 0.85)
			end
		end
	end
	if k <= 2 and not blunt then
		sound("flesh", pos, math.clamp(0.6 + power * 0.3, 0.6, 1.2), head and 1.1 or 0.96)
		if power > 1.5 then sound("heavy", pos, 0.7, 0.9) end
	end
end

---------------------------------------------------------------------------- weapon skins: a pinch of their colour in the sparks
local skinAtt
function M.skin(pos, normal, fx)
	if not fx or not near(pos, 120) then return end
	if not skinAtt or not skinAtt.Parent then
		skinAtt = Instance.new("Attachment")
		skinAtt.Name = "ImpactSkin"
		skinAtt.Parent = hostPart()
		sparksOf(skinAtt)
	end
	local pe = skinAtt.Sparks
	pe.LightEmission = 0.55
	pe.Color = ColorSequence.new(fx.primary or Color3.new(1, 1, 1), fx.secondary or fx.primary or Color3.new(1, 1, 1))
	skinAtt.WorldCFrame = lookAlong(pos, (normal and normal.Magnitude > 0.1) and normal.Unit or Vector3.yAxis)
	pe:Emit(4)
end

---------------------------------------------------------------------------- one entry for the HitEffect remote and for predictions
local CosmeticCatalog
function M.play(d)
	local pos = d.position
	if typeof(pos) ~= "Vector3" then return end
	local part = d.hitPart
	local paper = typeof(part) == "Instance" and part:GetAttribute("RangeTarget") == true -- the range's paper men don't bleed
	if d.isHumanoid == true and not paper then
		local dir = typeof(d.dir) == "Vector3" and d.dir or (typeof(d.normal) == "Vector3" and -d.normal or nil)
		M.flesh(pos, d.normal, dir, d.power, d.zone, d.blunt)
	else
		M.world(pos, d.normal, part, d.power, d.opts)
	end
	if d.skinId and d.skinId ~= "Standard" then
		if CosmeticCatalog == nil then
			local ok, c = pcall(require, script.Parent:WaitForChild("CosmeticCatalog", 5))
			CosmeticCatalog = ok and c or false
		end
		if CosmeticCatalog and CosmeticCatalog.getWeaponFx then M.skin(pos, d.normal, CosmeticCatalog.getWeaponFx(d.skinId)) end
	end
end

-- build the pools and load the pictures before the first shot, a little at a time
function M.warm()
	local a = {}
	for _, t in pairs(TEX) do
		for _, v in ipairs(type(t) == "table" and t or { t }) do
			local d = Instance.new("Decal")
			d.Texture = v
			table.insert(a, d)
		end
	end
	for _, l in pairs(SOUNDS) do
		for _, e in ipairs(l) do
			local s = Instance.new("Sound")
			s.SoundId = id(e[1])
			table.insert(a, s)
		end
	end
	task.spawn(function()
		pcall(function() ContentProvider:PreloadAsync(a) end)
		for _, i in ipairs(a) do i:Destroy() end
	end)
	for _, kind in ipairs({ "flesh", "concrete", "metal", "wood", "dirt", "asphalt", "plaster", "stone", "glass", "tile", "cloth", "rubber", "leaves" }) do
		pool(kind)
		task.wait(0.1)
	end
end

return M

-- (hull 1) Dec 26 2026
