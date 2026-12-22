-- HighwayKit (edit-time tool, Dec 22 2026): the roadside of Tokyo Death Highway, modelled in Blender
-- (Tools\ward_kit\highway_kit.py, highway_props.py, highway_props2.py) and uploaded under Alex's account.
-- Seven buildings you can walk into, loot and fight in, plus the road's own pieces and wrecks.
--
--   local HK = require(game.ServerStorage.HighwayKit:Clone())
--   HK.buildAll()          -- (re)builds every template in ServerStorage.HighwayTemplates
--   HK.restyle()           -- puts STYLE on the templates again, without loading the meshes
--
-- The running game never loads this module: HighwayPOIBuilder and HighwayChunkStreamer clone the templates.
-- Piece space: origin on the ground at the footprint centre, front = -Z. Meshes never collide or take raycasts,
-- the invisible "Collider" boxes do. Anchors (loot, spawn, npc, light, sign) are attachments on Root.
-- Textures: the ward's weathered sets (MaterialService.TLN_Ward*, see WardDecayKit) and two of its own. Nothing is Neon.

local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")
local HK = {}
local M = Enum.Material
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

HK.DATA = {
--@DATA@
}

local VAR = {
	Plaster = { M.Plaster, "TLN_WardPlaster" }, Concrete = { M.Concrete, "TLN_WardConcrete" }, Block = { M.Pavement, "TLN_WardBlock" },
	Tile = { M.CeramicTiles, "TLN_WardTile" }, Brick = { M.Brick, "TLN_WardBrick" }, Siding = { M.CorrodedMetal, "TLN_WardSiding" },
	Roof = { M.Slate, "TLN_WardRoof" }, Planks = { M.WoodPlanks, "TLN_WardPlanks" }, Wood = { M.Wood, "TLN_WardWood" },
	Metal = { M.Metal, "TLN_WardMetal" }, Shutter = { M.DiamondPlate, "TLN_WardShutter" },
	Paint = { M.Metal, "TLN_Paint" }, Panel = { M.CorrodedMetal, "TLN_Panel" },
}
-- our own two sets (Tools\ward_kit\highway_tex.py): painted metal with a few chips, ribbed wall panel
HK.SETS = {
	TLN_Paint = { M.Metal, 137341575987140, 118316117555014, 120094165340313 },
	TLN_Panel = { M.CorrodedMetal, 74834015322612, 105329869573906, 104811437140395 },
}
function HK.ensureVariants()
	local MS = game:GetService("MaterialService")
	for n, v in pairs(HK.SETS) do
		local mv = MS:FindFirstChild(n) or Instance.new("MaterialVariant")
		mv.Name = n
		mv.BaseMaterial = v[1]
		mv.ColorMap, mv.NormalMap, mv.RoughnessMap = "rbxassetid://" .. v[2], "rbxassetid://" .. v[3], "rbxassetid://" .. v[4]
		mv.StudsPerTile = 8
		mv.Parent = MS
	end
end

-- group -> { set above or material, colour, transparency, casts shadow }
HK.STYLE = {
	Plaster = { "Plaster", rgb(206, 198, 180) }, InWall = { "Plaster", rgb(214, 210, 198) }, CeilTile = { "Plaster", rgb(200, 198, 190), 0, false },
	InTile = { "Tile", rgb(196, 204, 200) }, FloorTile = { "Tile", rgb(168, 164, 154), 0, false }, Tile = { "Tile", rgb(196, 192, 180) },
	Concrete = { "Concrete", rgb(150, 148, 140) }, Trim = { "Concrete", rgb(182, 178, 168) }, Rubble = { "Concrete", rgb(124, 120, 112) },
	Block = { "Block", rgb(158, 156, 146) }, Siding = { "Panel", rgb(196, 188, 166) }, Roof = { "Roof", rgb(72, 76, 84) },
	Boards = { "Planks", rgb(132, 102, 68) }, Pallet = { "Planks", rgb(150, 120, 82) }, Wood = { "Wood", rgb(112, 80, 50) },
	Grid = { "Paint", rgb(168, 170, 170), 0, false }, ShelfSteel = { "Paint", rgb(188, 190, 188) }, Steel = { "Paint", rgb(134, 137, 141) },
	Rail = { "Paint", rgb(150, 154, 158) }, RailPost = { "Paint", rgb(128, 132, 136) }, Pipe = { "Metal", rgb(118, 120, 120) },
	Frame = { "Paint", rgb(116, 122, 128) }, Door = { "Paint", rgb(84, 100, 112) }, AC = { "Paint", rgb(202, 202, 194) }, ACDark = { "Paint", rgb(38, 38, 40) },
	Tank = { "Paint", rgb(170, 174, 178) }, Body = { "Paint", rgb(204, 204, 198) }, SignBox = { "Paint", rgb(66, 66, 70) }, Nosing = { "Paint", rgb(208, 170, 54) },
	Accent = { "Paint", rgb(150, 40, 34) }, Accent2 = { "Paint", rgb(28, 84, 62) }, RackBlue = { "Paint", rgb(42, 68, 112) }, RackOrange = { "Paint", rgb(190, 96, 34) },
	Hazard = { "Paint", rgb(204, 156, 38) }, Olive = { "Paint", rgb(78, 86, 60) }, CarPaint = { "Paint", rgb(186, 186, 182) }, Shutter = { "Shutter", rgb(148, 152, 156) },
	RustDeep = { M.CorrodedMetal, rgb(116, 70, 46) }, Dark = { M.Metal, rgb(26, 26, 28), 0, false }, CarDark = { M.Rubber, rgb(26, 26, 28) },
	Wire = { M.Rubber, rgb(18, 18, 18), 0, false }, Rubber = { M.Rubber, rgb(40, 40, 42), 0, false }, Chrome = { M.Metal, rgb(172, 174, 178) },
	Carton = { M.Cardboard, rgb(170, 136, 94) }, GoodsPale = { M.Cardboard, rgb(214, 206, 186) }, GoodsBlue = { M.Cardboard, rgb(66, 98, 146) },
	GoodsRed = { M.Cardboard, rgb(166, 56, 46) }, GoodsGreen = { M.Cardboard, rgb(78, 122, 70) }, Paper = { M.Cardboard, rgb(222, 216, 200), 0, false },
	Mattress = { M.Fabric, rgb(200, 196, 186) }, Blanket = { M.Fabric, rgb(88, 104, 122) }, Curtain = { M.Fabric, rgb(184, 172, 142) },
	Cushion = { M.Leather, rgb(112, 46, 40) }, Carpet = { M.Carpet, rgb(112, 50, 44), 0, false }, Asphalt = { M.Asphalt, rgb(58, 60, 64), 0, false },
	Glass = { M.Glass, rgb(150, 176, 184), 0.55, false }, CarGlass = { M.Glass, rgb(20, 27, 32), 0.08 }, LampOff = { M.SmoothPlastic, rgb(176, 176, 168), 0, false },
	Lamp = { M.SmoothPlastic, rgb(240, 232, 210), 0, false }, LampFace = { M.SmoothPlastic, rgb(238, 226, 194), 0, false }, SignFace = { "Paint", rgb(214, 210, 198), 0, false },
	SignGreen = { "Paint", rgb(16, 78, 54) }, LineWhite = { "Plaster", rgb(214, 210, 198), 0, false }, Reflector = { M.SmoothPlastic, rgb(222, 138, 32), 0, false },
	TailRed = { M.SmoothPlastic, rgb(138, 26, 20) }, Tatami = { M.Fabric, rgb(150, 142, 96), 0, false }, Rope = { M.Fabric, rgb(176, 152, 98) }, Cloth = { M.Fabric, rgb(108, 30, 28) },
}

local function templates()
	local f = ServerStorage:FindFirstChild("HighwayTemplates")
	if not f then
		f = Instance.new("Folder")
		f.Name = "HighwayTemplates"
		f.Parent = ServerStorage
	end
	return f
end
local ID = { 1, 0, 0, 0, 1, 0, 0, 0, 1 }
local function cf(p, r)
	r = r or ID
	return CFrame.new(p[1], p[2], p[3], r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9])
end

function HK.dress(mp, key)
	local st = HK.STYLE[key] or { M.SmoothPlastic, rgb(160, 160, 160) }
	local v = type(st[1]) == "string" and VAR[st[1]]
	if v then mp.Material = v[1] mp.MaterialVariant = v[2] else mp.Material = st[1] mp.MaterialVariant = "" end
	mp.Color = st[2]
	mp.Transparency = st[3] or 0
	mp.CastShadow = st[4] ~= false
end

function HK.restyle()
	HK.ensureVariants()
	local n = 0
	for _, t in ipairs(templates():GetChildren()) do
		if t:GetAttribute("HighwayKit") then
			for _, mp in ipairs(t.Visual:GetChildren()) do HK.dress(mp, mp.Name) n += 1 end
		end
	end
	return n
end

function HK.build(name)
	local def = assert(HK.DATA[name], "no piece " .. tostring(name))
	local loaded = InsertService:LoadAsset(def.id)
	local meshes, marks = {}, {}
	for _, d in ipairs(loaded:GetDescendants()) do
		if d:IsA("MeshPart") then
			local base = d.Name:gsub("%.%d+$", "")
			local mk = base:match("_(Mark%a+)$")
			if mk then marks[mk] = d else table.insert(meshes, d) end
		end
	end
	assert(marks.MarkO and marks.MarkUp and marks.MarkFwd, name .. ": markers missing")
	local o = marks.MarkO.Position
	local up, fwd = marks.MarkUp.Position - o, marks.MarkFwd.Position - o
	local scale = up.Magnitude / 10
	local frame = CFrame.fromMatrix(o, up.Unit:Cross(-fwd.Unit), up.Unit, -fwd.Unit)
	local model = Instance.new("Model")
	model.Name = name
	model:SetAttribute("HighwayKit", name)
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(0.2, 0.2, 0.2)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide, root.CanQuery, root.CanTouch, root.CastShadow = false, false, false, false
	root.CFrame = CFrame.new()
	root.Parent = model
	local vis = Instance.new("Folder")
	vis.Name = "Visual"
	vis.Parent = model
	local missing = {}
	for _, mp in ipairs(meshes) do
		local base = mp.Name:gsub("%.%d+$", "")
		local group = base:sub(#name + 2)
		local key = HK.STYLE[group] and group or group:gsub("%d+$", "")
		local rel = frame:ToObjectSpace(mp.CFrame)
		if math.abs(scale - 1) > 1e-3 then
			mp.Size = mp.Size / scale
			rel = CFrame.new(rel.Position / scale) * rel.Rotation
		end
		mp.CFrame = rel
		mp.PivotOffset = CFrame.new()
		mp.Name = key
		mp.Anchored = true
		mp.CanCollide, mp.CanQuery, mp.CanTouch = false, false, false
		mp.RenderFidelity = Enum.RenderFidelity.Automatic
		mp.CollisionFidelity = Enum.CollisionFidelity.Box
		mp.DoubleSided = false
		if not HK.STYLE[key] then missing[key] = true end
		HK.dress(mp, key)
		mp.Parent = vis
	end
	for _, c in ipairs(def.colliders) do
		local p = Instance.new("Part")
		p.Name = "Collider"
		p.Size = Vector3.new(c[2][1], c[2][2], c[2][3])
		p.CFrame = cf(c[1], c[3])
		p.Transparency = 1
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, true, false, false
		p.Material = M.Concrete
		p.Parent = model
	end
	for i, a in ipairs(def.anchors) do
		local at = Instance.new("Attachment")
		at.Name = a.kind .. "_" .. i
		at.CFrame = cf(a.p, a.r)
		at:SetAttribute("Kind", a.kind)
		at:SetAttribute("Size", Vector3.new(a.s[1], a.s[2], a.s[3]))
		at:SetAttribute("Tpl", a.tpl)
		at:SetAttribute("Who", a.who)
		at.Parent = root
	end
	for _, mk in pairs(marks) do mk:Destroy() end
	loaded:Destroy()
	model.PrimaryPart = root
	local f = templates()
	local old = f:FindFirstChild(name)
	if old then old:Destroy() end
	model.Parent = f
	local miss = {}
	for t in pairs(missing) do table.insert(miss, t) end
	return ("%s: %d meshes%s"):format(name, #meshes, #miss > 0 and (" (unstyled: " .. table.concat(miss, ", ") .. ")") or "")
end

function HK.buildAll()
	HK.ensureVariants()
	local out = {}
	for name in pairs(HK.DATA) do
		local ok, res = pcall(HK.build, name)
		table.insert(out, ok and res or ("ERR " .. name .. ": " .. tostring(res)))
		task.wait()
	end
	table.sort(out)
	return table.concat(out, "\n")
end

return HK
