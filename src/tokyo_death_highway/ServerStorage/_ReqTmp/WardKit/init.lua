-- WardKit (edit-time tool): the Blender-made Yomikawa Ward building kit (Nov 17 2026).
--
-- Source: C:\Users\ACER\Documents\TheLastNoobian\Tools\ward_kit\ward_kit.py (headless Blender:
--   blender -b --factory-startup -P ward_kit.py -- all). FBX files in Assets\Props\Ward, uploaded as
--   Model assets (ids below). make_lua.py writes WardKit.Data (colliders + anchors per piece).
-- Each piece is one MeshPart per material group ("<piece>_<Group>"), styled here by group.
-- Visual MeshParts never collide or take raycasts; invisible box colliders from the manifest do
-- (bullets and players hit those). Anchor parts mark sign faces, screens, cabinets, wires...
--
--   local WK = require(game.ServerStorage.WardKit)
--   WK.place("WK_ShopTall", CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(90), 0), parent)
--   WK.sign(anchorPart, "text", {bg = Color3, fg = Color3, vertical = true})
-- Piece origin = ground centre of the footprint, front = -Z.

local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")

local WK = {}
WK.Data = require(script.Data)

WK.ASSETS = {
	WK_Walkup_A = 71328712168770,
	WK_Walkup_B = 120691389466249,
	WK_House = 134917690349703,
	WK_ShopTall = 84382060226285,
	WK_ShopLow = 97430455196406,
	WK_ScreenTower = 93862366782765,
	WK_Arcade = 111850652321459,
	WK_Cabinet = 123767214344971,
	WK_Crane = 75004240110065,
	WK_Underpass = 74710900499859,
	WK_Pole = 70463534832357,
	WK_VertSign = 138200428527467,
	WK_HangSign = 90288562856159,
	-- ally soldier + field props (Tools\ward_kit\ally_kit.py, subdivided high-poly)
	-- spell kit (Tools\ward_kit\spell_kit.py): onmyodo magic prototype
	SK_Ofuda = 123352316311012,
	SK_Ibara = 132080688087687,
	SK_Shimenawa = 119309189002999,
	SK_Onibi = 77468650050372,
	SK_Kodama = 109709344753115,
	SK_Ishigaki = 87051073209609,
	SK_Iwanami = 113171225190769,
	AK_Soldier = 74748768609688, -- v2 R6 avatar (ally_r6.py); v1 was 128355668564598
	AK_Generator = 78600910437563,
	AK_FieldDesk = 128952642653280,
	AK_Sandbags = 76533560593666,
	AK_Barrier = 84837634556779,
	AK_Cone = 111147305468941,
	AK_TrashBags = 138148125782382,
	AK_KeiTruck = 121748584277444,
	-- density pack (Tools\ward_kit\ward_kit4.py, Nov 21): Tokoyo / Osaka-tight downtown
	WK_Zakkyo_A = 122078917026132,
	WK_Zakkyo_B = 131877144420775,
	WK_Mansion = 117446429137619,
	WK_Office = 107332938380420,
	WK_Shotengai = 103224007045099,
	WK_ShotengaiGate = 71182069437670,
	WK_Sedan = 96229569660705,
	-- story + extraction pack (Tools\ward_kit\ward_kit5.py, Nov 21)
	WK_FireStair = 102307607518556,
	WK_Koban = 86479134384234,
	WK_Prefab = 87191708210223,
	WK_Sakura = 101439821401791,
	WK_Tent = 123001195287751,
	WK_GuardTower = 136167164918384,
	WK_FlareGun = 123968351684468,
	WK_Radio = 122052727185335,
	-- enterable buildings (Tools\ward_kit\ward_kit6.py, Nov 21): loot + interaction inside
	WK_Konbini = 105550738925143,
	WK_ZakkyoOpen = 94883002296832,
}

-- footprint in piece space (Roblox): x range, depth D (front face at z = -D/2), how far things stick out in front
WK.FOOT = {
	WK_Walkup_A = { x0 = -18, x1 = 18, D = 22, front = 3.6 },
	WK_Walkup_B = { x0 = -29.2, x1 = 22, D = 20, front = 3.8 },
	WK_House = { x0 = -11, x1 = 11, D = 20, front = 0, lot = true },
	WK_ShopTall = { x0 = -11, x1 = 11, D = 24, front = 1.0 },
	WK_ShopLow = { x0 = -13, x1 = 13, D = 20, front = 2.6 },
	WK_ScreenTower = { x0 = -20, x1 = 20, D = 34, front = 5.2 },
	WK_Arcade = { x0 = -17, x1 = 17, D = 30, front = 1.4 },
	WK_Zakkyo_A = { x0 = -7, x1 = 7, D = 20, front = 1.2 },
	WK_Zakkyo_B = { x0 = -8, x1 = 8, D = 18, front = 3.2 },
	WK_Mansion = { x0 = -20, x1 = 20, D = 22, front = 3.4 },
	WK_Office = { x0 = -15.5, x1 = 15.5, D = 28, front = 5.4 },
	WK_Konbini = { x0 = -12, x1 = 12, D = 18, front = 1.2, open = true },
	WK_ZakkyoOpen = { x0 = -8, x1 = 8, D = 20, front = 1.0, open = true },
}

local M = Enum.Material
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
-- group = { material, colour, transparency, castShadow }
WK.STYLE = {
	Brick = { M.Brick, rgb(124, 66, 50) },
	Tile = { M.CeramicTiles, rgb(205, 200, 188) },
	Concrete = { M.Concrete, rgb(150, 147, 140) },
	Trim = { M.Concrete, rgb(188, 185, 176) },
	Frame = { M.Metal, rgb(138, 143, 148) },
	Glass = { M.Glass, rgb(58, 78, 88), 0.35, false },
	Core = { M.SmoothPlastic, rgb(13, 13, 15) },
	Curtain = { M.Fabric, rgb(186, 168, 128) },
	Lit = { M.Neon, rgb(196, 132, 78), 0, false },
	Boards = { M.WoodPlanks, rgb(118, 90, 60) },
	Rail = { M.Metal, rgb(56, 58, 62) },
	Panel = { M.Glass, rgb(186, 196, 202), 0.2, false },
	AC = { M.SmoothPlastic, rgb(222, 222, 214) },
	ACDark = { M.SmoothPlastic, rgb(38, 38, 40) },
	Pipe = { M.Metal, rgb(108, 108, 104) },
	Door = { M.Metal, rgb(84, 94, 104) },
	Lamp = { M.Neon, rgb(255, 232, 196), 0, false },
	Tank = { M.Metal, rgb(172, 177, 183) },
	Siding = { M.Plaster, rgb(206, 192, 160) },
	Roof = { M.Slate, rgb(60, 64, 72) },
	Block = { M.Concrete, rgb(166, 164, 156) },
	Wood = { M.Wood, rgb(102, 68, 40) },
	Cloth = { M.Fabric, rgb(30, 42, 80) },
	Shutter = { M.Metal, rgb(146, 148, 151) },
	Screen = { M.SmoothPlastic, rgb(9, 9, 13) },
	Lights = { M.Neon, rgb(186, 84, 255), 0, false },
	Interior = { M.SmoothPlastic, rgb(40, 26, 52) },
	Floor = { M.Carpet, rgb(52, 24, 68) },
	Ceiling = { M.SmoothPlastic, rgb(12, 12, 14) },
	Counter = { M.SmoothPlastic, rgb(68, 68, 84) },
	Body = { M.SmoothPlastic, rgb(228, 228, 224) },
	Side = { M.SmoothPlastic, rgb(206, 48, 62) },
	CtrlPanel = { M.SmoothPlastic, rgb(28, 28, 32) },
	Ball = { M.SmoothPlastic, rgb(226, 30, 30) },
	Buttons = { M.Neon, rgb(255, 200, 40), 0, false },
	Bezel = { M.SmoothPlastic, rgb(14, 14, 16) },
	Marquee = { M.Neon, rgb(255, 146, 58), 0, false },
	Prize = { M.Fabric, rgb(238, 148, 172) },
	SignBox = { M.Metal, rgb(66, 68, 74) },
	SignFace = { M.SmoothPlastic, rgb(236, 236, 236) },
	SignEdge = { M.Neon, rgb(70, 226, 255), 0, false },
	Leaves = { M.LeafyGrass, rgb(52, 86, 40) },
	Grate = { M.DiamondPlate, rgb(88, 88, 92) },
	Lantern = { M.Neon, rgb(214, 44, 26), 0, false },
	Stone = { M.Slate, rgb(132, 128, 120) },
	Plaster = { M.Plaster, rgb(212, 202, 182) },
	Shoji = { M.SmoothPlastic, rgb(240, 228, 200) },
	Insulator = { M.SmoothPlastic, rgb(218, 218, 212) },
	Rubber = { M.Rubber, rgb(18, 18, 18) },
	Nosing = { M.SmoothPlastic, rgb(210, 172, 48) },
	RedLight = { M.Neon, rgb(255, 28, 20), 0, false },
	-- ally kit (soldier groups are <Limb>_<Group>; the style is looked up by <Group>)
	Cloth = { M.Fabric, rgb(84, 90, 62) },
	Gear = { M.Fabric, rgb(78, 86, 58) },
	Strap = { M.Fabric, rgb(62, 60, 48) },
	Mask = { M.Fabric, rgb(40, 42, 34) },
	Helmet = { M.Fabric, rgb(84, 92, 62) },
	Lens = { M.Glass, rgb(40, 70, 70), 0.05 },
	Glove = { M.Leather, rgb(22, 22, 22) },
	Boot = { M.Leather, rgb(34, 28, 24) },
	Patch = { M.Fabric, rgb(236, 236, 230) },
	Sun = { M.Fabric, rgb(196, 24, 32) },
	Metal = { M.Metal, rgb(98, 100, 104) },
	Pad = { M.Rubber, rgb(52, 54, 48) },
	Pack = { M.Fabric, rgb(92, 86, 64) },
	Mag = { M.Metal, rgb(30, 30, 32) },
	-- ally soldier v2 (Tools\ward_kit\ally_r6.py): R6 Roblox avatar, JGSDF camo
	Uniform = { M.Fabric, rgb(112, 118, 82) },
	CamoG = { M.Fabric, rgb(52, 72, 42) },
	CamoB = { M.Fabric, rgb(96, 72, 48) },
	Skin = { M.SmoothPlastic, rgb(234, 184, 146) },
	Face = { M.SmoothPlastic, rgb(24, 20, 20) },
	Glint = { M.SmoothPlastic, rgb(250, 250, 250) },
	-- spell kit
	Ofuda = { M.SmoothPlastic, rgb(238, 228, 204) },
	Ink = { M.SmoothPlastic, rgb(22, 18, 18) },
	Seal = { M.SmoothPlastic, rgb(186, 28, 28) },
	Vine = { M.Wood, rgb(58, 46, 34) },
	Thorn = { M.SmoothPlastic, rgb(196, 182, 150) },
	Leaf = { M.Grass, rgb(52, 78, 40) },
	Rope = { M.Fabric, rgb(196, 170, 108) },
	Shide = { M.SmoothPlastic, rgb(246, 244, 236) },
	Glyph = { M.Neon, rgb(255, 214, 140), 0.25, false },
	Flame = { M.Neon, rgb(110, 190, 255), 0.35, false },
	Wisp = { M.Neon, rgb(225, 242, 255), 0, false },
	Ember = { M.Neon, rgb(160, 215, 255), 0.1, false },
	Bark = { M.Wood, rgb(92, 66, 44) },
	Hollow = { M.SmoothPlastic, rgb(14, 10, 8) },
	Spirit = { M.Neon, rgb(150, 230, 140), 0.2, false },
	Moss = { M.Grass, rgb(66, 96, 48) },
	Fill = { M.Slate, rgb(60, 58, 56) },
	Granite = { M.Slate, rgb(128, 126, 120) },
	Granite2 = { M.Slate, rgb(104, 102, 98) },
	Rock = { M.Rock, rgb(112, 98, 84) },
	Rock2 = { M.Rock, rgb(92, 82, 72) },
	Rubble = { M.Rock, rgb(72, 64, 56) },
	Yellow = { M.SmoothPlastic, rgb(240, 186, 24) },
	Black = { M.SmoothPlastic, rgb(18, 18, 18) },
	White = { M.SmoothPlastic, rgb(238, 238, 234) },
	Orange = { M.SmoothPlastic, rgb(250, 92, 18) },
	Bag = { M.Plastic, rgb(16, 16, 18) },
	Sandbag = { M.Fabric, rgb(140, 122, 88) },
	Paper = { M.SmoothPlastic, rgb(226, 220, 198) },
	Engine = { M.Metal, rgb(78, 78, 82) },
	Paint = { M.SmoothPlastic, rgb(214, 214, 206) },
	Tire = { M.Rubber, rgb(20, 20, 20) },
	Chrome = { M.Metal, rgb(190, 190, 196) },
	Seat = { M.Fabric, rgb(38, 38, 40) },
	Red = { M.Neon, rgb(170, 20, 16), 0, false },
	Sheet = { M.Glass, rgb(176, 196, 204), 0.45, false },
	Canvas = { M.Fabric, rgb(92, 96, 70) },
	Blossom = { M.LeafyGrass, rgb(240, 178, 198) },
	Blossom2 = { M.LeafyGrass, rgb(222, 148, 174) },
	OD = { M.Metal, rgb(84, 94, 64) },
	Felt = { M.Fabric, rgb(26, 90, 52) },
	Bedding = { M.Fabric, rgb(196, 188, 168) },
	Tatami = { M.Fabric, rgb(178, 166, 110) },
	Green = { M.SmoothPlastic, rgb(50, 140, 76) },
	Blue = { M.SmoothPlastic, rgb(40, 76, 156) },
}

local function templates()
	local f = ServerStorage:FindFirstChild("WardKitTemplates")
	if not f then
		f = Instance.new("Folder")
		f.Name = "WardKitTemplates"
		f.Parent = ServerStorage
	end
	return f
end

local function entryCF(e)
	local r = e[7]
	if type(r) == "table" then
		return CFrame.new(e[1], e[2], e[3], r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9])
	elseif type(r) == "number" then
		return CFrame.new(e[1], e[2], e[3]) * CFrame.Angles(0, math.rad(r), 0)
	end
	return CFrame.new(e[1], e[2], e[3])
end

local function box(name, cf, size, parent)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = Vector3.new(math.max(size.X, 0.05), math.max(size.Y, 0.05), math.max(size.Z, 0.05))
	p.CFrame = cf
	p.Transparency = 1
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Loads (once) and normalises a piece: origin at the ground centre, scaled to studs, styled,
-- with Collision and Anchors folders. Cached in ServerStorage.WardKitTemplates.
function WK.template(name, rebuild)
	local tf = templates()
	local cached = tf:FindFirstChild(name)
	if cached and not rebuild then return cached end
	if cached then cached:Destroy() end
	local id = assert(WK.ASSETS[name], "no asset for " .. name)
	local asset = InsertService:LoadAsset(id)
	local function find(sfx)
		for _, d in ipairs(asset:GetDescendants()) do
			if d:IsA("BasePart") and d.Name:sub(-#sfx) == sfx then return d end
		end
	end
	local o, up, fw = find("_MarkO"), find("_MarkUp"), find("_MarkFwd")
	assert(o and up and fw, name .. ": markers missing")
	local vy = (up.Position - o.Position)
	local scale = 10 / vy.Magnitude
	vy = vy.Unit
	local vz = -(fw.Position - o.Position).Unit
	local vx = vy:Cross(vz)
	local origin = CFrame.fromMatrix(o.Position, vx, vy, vz)
	local model = Instance.new("Model")
	model.Name = name
	local vis = Instance.new("Folder")
	vis.Name = "Visual"
	vis.Parent = model
	for _, d in ipairs(asset:GetDescendants()) do
		if d:IsA("MeshPart") and d ~= o and d ~= up and d ~= fw then
			local rel = origin:ToObjectSpace(d.CFrame)
			d.Size = d.Size * scale
			d.CFrame = CFrame.new(rel.Position * scale) * rel.Rotation
			local g = d.Name:sub(#name + 2):gsub("%d+$", "")
			d.Name = g
			d:SetAttribute("Group", g)
			d.TextureID = ""
			for _, c in ipairs(d:GetChildren()) do c:Destroy() end
			local st = WK.STYLE[g] or WK.STYLE[g:match("_(%a+)$") or ""]
			if st then
				d.Material = st[1]
				d.Color = st[2]
				d.Transparency = st[3] or 0
				d.CastShadow = st[4] ~= false
			end
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			pcall(function() d.CollisionFidelity = Enum.CollisionFidelity.Box end)
			d.Parent = vis
		end
	end
	asset:Destroy()
	local data = WK.Data[name] or { c = {}, a = {} }
	local col = Instance.new("Folder")
	col.Name = "Collision"
	col.Parent = model
	for i, e in ipairs(data.c) do
		local p = box(e[8] and "Ramp" or "Col", entryCF(e), Vector3.new(e[4], e[5], e[6]), col)
		p.CanCollide = true
		p.CanQuery = true
		p.CanTouch = false
	end
	local an = Instance.new("Folder")
	an.Name = "Anchors"
	an.Parent = model
	for i, e in ipairs(data.a) do
		local p = box(e[8], entryCF(e), Vector3.new(e[4], e[5], e[6]), an)
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p:SetAttribute("Kind", e[8])
		if e[9] then p:SetAttribute("Floor", e[9]) end
	end
	model.WorldPivot = CFrame.new()
	model:SetAttribute("Piece", name)
	model.Parent = tf
	return model
end

-- opts.tint = { Group = Color3 }, opts.scale = number, opts.name = string
function WK.place(name, cf, parent, opts)
	opts = opts or {}
	local m = WK.template(name):Clone()
	if opts.name then m.Name = opts.name end
	if opts.tint then
		for _, p in ipairs(m.Visual:GetChildren()) do
			local c = opts.tint[p:GetAttribute("Group")]
			if c then p.Color = c end
		end
	end
	if opts.scale and opts.scale ~= 1 then m:ScaleTo(opts.scale) end
	m:PivotTo(cf)
	m.Parent = parent
	return m
end

function WK.anchors(model, kind)
	local list = {}
	for _, p in ipairs(model.Anchors:GetChildren()) do
		if kind == nil or p:GetAttribute("Kind") == kind then table.insert(list, p) end
	end
	return list
end

-- text on an anchor face. opts: bg, fg, vertical, font, bright, sub (smaller second line), stroke
function WK.sign(anchor, text, opts)
	opts = opts or {}
	local old = anchor:FindFirstChild("Sign")
	if old then old:Destroy() end
	local w, h = anchor.Size.X, anchor.Size.Y
	local chars = utf8.len(text) or #text
	local em = 0
	for _, c in utf8.codes(text) do em += (c < 128) and 0.66 or 1.12 end
	local pps = 40
	local ts
	if opts.vertical then
		ts = math.min(w * pps * 0.8, h * pps / math.max(chars, 1) * 0.86)
	else
		ts = math.min(h * pps * (opts.sub and 0.5 or 0.72), w * pps * 0.92 / math.max(em, 1))
	end
	if ts > 96 then
		pps = pps * 96 / ts
		ts = 96
	end
	local sg = Instance.new("SurfaceGui")
	sg.Name = "Sign"
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = pps
	sg.LightInfluence = 0
	sg.Brightness = opts.bright or 1.6
	sg.MaxDistance = opts.maxDist or 320
	sg.ResetOnSpawn = false
	sg.Adornee = anchor
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = opts.bg or Color3.fromRGB(20, 20, 24)
	f.BackgroundTransparency = opts.bgT or 0
	f.BorderSizePixel = 0
	f.Parent = sg
	if opts.border then
		local s = Instance.new("UIStroke")
		s.Color = opts.border
		s.Thickness = math.max(2, pps * 0.12)
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		s.Parent = f
	end
	local t = Instance.new("TextLabel")
	t.Name = "Text"
	t.BackgroundTransparency = 1
	t.Size = opts.sub and UDim2.fromScale(0.94, 0.62) or UDim2.fromScale(0.94, 0.92)
	t.Position = UDim2.fromScale(0.03, opts.sub and 0.02 or 0.04)
	t.Font = opts.font or Enum.Font.Oswald
	t.TextColor3 = opts.fg or Color3.new(1, 1, 1)
	t.TextScaled = false
	t.TextSize = math.floor(ts)
	t.TextWrapped = opts.vertical == true
	t.LineHeight = opts.vertical and 0.95 or 1
	if opts.vertical then
		local list = {}
		for _, c in utf8.codes(text) do table.insert(list, utf8.char(c)) end
		t.Text = table.concat(list, "\n")
	else
		t.Text = text
	end
	if opts.stroke then
		t.TextStrokeColor3 = opts.stroke
		t.TextStrokeTransparency = 0.2
	end
	t.Parent = f
	if opts.sub then
		local s = Instance.new("TextLabel")
		s.Name = "Sub"
		s.BackgroundTransparency = 1
		s.Size = UDim2.fromScale(0.94, 0.3)
		s.Position = UDim2.fromScale(0.03, 0.66)
		s.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold)
		s.TextColor3 = opts.fg or Color3.new(1, 1, 1)
		s.TextScaled = false
		s.TextSize = math.floor(math.min(h * pps * 0.24, w * pps * 0.9 / math.max(#opts.sub * 0.62, 1)))
		s.Text = opts.sub
		s.Parent = f
	end
	sg.Parent = anchor
	return sg
end

return WK
