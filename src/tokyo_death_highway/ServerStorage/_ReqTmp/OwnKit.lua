-- OwnKit (edit-time tool, Nov 21 2026): our own props, vehicles and landmarks, modelled in Blender
-- (Tools\ward_kit\lobby_kit.py / ward_kit3.py, which reuse ward_kit.py) and uploaded under Alex's
-- account. They replace the Toolbox / copied models the lobby and the ward used.
--
--   local OK = require(game.ServerStorage.OwnKit:Clone())
--   OK.buildAll()                 -- loads every piece into ServerStorage.OwnKitTemplates
--   OK.get("LK_TWall")            -- template (built on demand)
--   OK.vehicle("LK_HMV")          -- an HMV assembled for TravelClient (Root pivot on the ground,
--                                 -- Wheels.<id> parts with spinning "Parts", headlight "Beam"s)
--
-- Piece space: origin on the ground at the footprint centre, front = -Z. Visual MeshParts never
-- collide or take raycasts; invisible "Collider" boxes from the Blender manifest do. MarketBuilder
-- and QueuePadBuilder look here first and fall back to MapKit.

local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")

local OK = {}
local M = Enum.Material
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

OK.DATA = {
	LK_Barrel = { id = 121981770485846, colliders = { {p = {0, 1.55, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {2.2, 3.1, 2.2}} }, anchors = {  } },
	LK_Bollard = { id = 127681778334121, colliders = { {p = {0, 2.5, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {0.7, 5, 0.7}} }, anchors = {  } },
	LK_CamoNet = { id = 79440312957643, colliders = { {p = {0, 0.1, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {0.1, 0.1, 0.1}} }, anchors = {  } },
	LK_Crate = { id = 107409479888771, colliders = { {p = {0, 1.95, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {3.9, 3.9, 7.3}} }, anchors = {  } },
	LK_HMV = { id = 139149725276354, colliders = { {p = {0, 5.3, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {9.4, 8.4, 21.9}} }, anchors = { {kind = "Wheel", p = {3.85, 2.25, -6.9}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {1.7, 4.5, 4.5}, id = "FL", side = -1}, {kind = "Wheel", p = {-3.85, 2.25, -6.9}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {1.7, 4.5, 4.5}, id = "FR", side = 1}, {kind = "Wheel", p = {3.85, 2.25, 6.2}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {1.7, 4.5, 4.5}, id = "RL", side = -1}, {kind = "Wheel", p = {-3.85, 2.25, 6.2}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {1.7, 4.5, 4.5}, id = "RR", side = 1}, {kind = "Headlight", p = {3.25, 5, -11.3}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {0.5, 0.5, 0.5}, side = -1}, {kind = "Headlight", p = {-3.25, 5, -11.3}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {0.5, 0.5, 0.5}, side = 1} } },
	LK_HMV_Wheel = { id = 125834312726845, colliders = { {p = {0, 0, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {1.7, 4.5, 4.5}} }, anchors = {  } },
	LK_Hesco = { id = 89073486243444, colliders = { {p = {0, 2.5, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {5, 5, 5}} }, anchors = {  } },
	LK_Pallet = { id = 116170203333279, colliders = { {p = {0, 0.25, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {3.7, 0.5, 4.3}} }, anchors = {  } },
	LK_Plant = { id = 74772127787500, colliders = { {p = {0, 0.75, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {1.6, 1.5, 1.6}} }, anchors = {  } },
	LK_Stepladder = { id = 102469013741031, colliders = { {p = {0, 4.3, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {2.4, 8.6, 6}} }, anchors = {  } },
	LK_Drain = { id = 83067431558020, colliders = { {p = {0, 0.2, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {4, 0.4, 2}} }, anchors = {  } },
	LK_GuardRail = { id = 131466283604201, colliders = { {p = {0, 1.55, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {5.4, 3.1, 0.5}} }, anchors = {  } },
	LK_LampBollard = { id = 115211300228623, colliders = { {p = {0, 1.9, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {0.6, 3.8, 0.6}} }, anchors = { {kind = "Light", p = {0, 3.55, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {0.4, 0.4, 0.4}} } },
	LK_MessTable = { id = 90131955044602, colliders = { {p = {0, 1.35, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {7, 2.7, 2.4}}, {p = {0, 0.8, -2.2}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {7, 1.6, 0.9}}, {p = {0, 0.8, 2.2}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {7, 1.6, 0.9}} }, anchors = {  } },
	LK_StashChest = { id = 132088037944392, colliders = { {p = {0, 1.3, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {4.1, 2.6, 2.6}} }, anchors = { {kind = "Prompt", p = {0, 1.3, -1.6}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {1, 1, 1}} } },
	LK_VendingMachine = { id = 96883724858946, colliders = { {p = {0, 3.3, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {3.4, 6.6, 2.8}} }, anchors = { {kind = "Prompt", p = {0, 2.6, -1.6}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {1, 1, 1}} } },
	LK_Workbench = { id = 100590694690422, colliders = { {p = {0, 1.5, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {6, 3, 2.7}}, {p = {0, 5, 1.25}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {5.6, 3.6, 0.2}} }, anchors = { {kind = "Prompt", p = {0, 3, -1.65}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {1, 1, 1}}, {kind = "Light", p = {1.8, 5, -0.3}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {0.3, 0.3, 0.3}} } },
	LK_Yatai = { id = 139779383328615, colliders = { {p = {0, 1.55, 0.6}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {7.2, 3.1, 2.6}} }, anchors = { {kind = "Light", p = {4, 5.65, -1.9}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {0.5, 0.5, 0.5}}, {kind = "Light", p = {-4, 5.65, -1.9}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {0.5, 0.5, 0.5}} } },
	LK_TWall = { id = 105009016804288, colliders = { {p = {0, 6.65, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {6, 13.3, 1.2}}, {p = {0, 0.75, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {6, 1.5, 4.5}} }, anchors = {  } },
	-- ward landmarks (ward_kit3.py, Nov 21): replace the copied hospital and castle
	-- roof walkable at 63.6 (the EVAC LZ helipad): body up to the roof slab, parapet walls with a gap at the
	-- back where the fire stair's bridge comes over, the stair head on the roof
	WK_Hospital = { id = 129835324032327, colliders = { {p = {0, 31.8, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {84, 63.6, 34}},
		{p = {0, 64.5, -16.75}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {84, 1.8, 0.5}},
		{p = {-18.75, 64.5, 16.75}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {45.5, 1.8, 0.5}}, {p = {26.25, 64.5, 16.75}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {31.5, 1.8, 0.5}},
		{p = {-41.75, 64.5, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {0.5, 1.8, 33}}, {p = {41.75, 64.5, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {0.5, 1.8, 33}},
		{p = {24, 67.6, -6}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {10, 8, 8}}, {p = {-21, 12, 30}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {34, 24, 26}}, {p = {0, 11.4, -24}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {32, 1, 14}}, {p = {14, 5.85, -29.6}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {1.1, 10.1, 1.1}}, {p = {-14, 5.85, -29.6}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {1.1, 10.1, 1.1}} }, anchors = { {kind = "band", p = {0, 12, -17.85}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {29.4, 1.7, 0.1}}, {kind = "er", p = {-42.85, 10.8, -0}, r = {0, 0, 1, 0, 1, 0, -1, 0, 0}, s = {13.4, 1.5, 0.1}}, {kind = "canopy", p = {0, 11.4, -31.25}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {31, 1.2, 0.1}}, {kind = "roofsign", p = {0, 68, -17.3}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {39, 5.4, 0.1}}, {kind = "quarantine", p = {-21, 10, 43.85}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {20, 3, 0.1}} } },
	WK_CastleKeep = { id = 135355909830679, colliders = { {p = {0, 7, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {46.92, 14, 38.92}}, {p = {0, 20.1, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {36, 11, 28}}, {p = {0, 33.55, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {27, 9.5, 21}}, {p = {0, 45.35, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {19, 8.5, 15}} }, anchors = { {kind = "plaque", p = {0, 3, -30.6}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {4, 1.6, 0.1}}, {kind = "light", p = {0, 23, -22}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {0.5, 0.5, 0.5}} } },
	WK_CastleGate = { id = 92703907673872, colliders = { {p = {14, 4, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {13, 8, 13}}, {p = {-14, 4, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {13, 8, 13}}, {p = {0, 15, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {39.12, 14, 11.12}} }, anchors = { {kind = "light", p = {0, 7, -8}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {0.5, 0.5, 0.5}} } },
	WK_CastleWall = { id = 119808720471764, colliders = { {p = {0, 3, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {40, 6, 7.2}}, {p = {0, 9.2, 0.9}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {40, 6.4, 1.8}} }, anchors = {  } },
}
-- group -> { material, colour, transparency?, castShadow? }
OK.STYLE = {
	OD = { M.Metal, rgb(84, 94, 64) }, ODDark = { M.Metal, rgb(54, 60, 42) }, Canvas = { M.Fabric, rgb(98, 98, 74) },
	Chassis = { M.Metal, rgb(30, 30, 30) }, Tyre = { M.Rubber, rgb(22, 22, 22) }, Rim = { M.Metal, rgb(64, 72, 48) },
	Chrome = { M.Metal, rgb(165, 166, 170) }, HeadLamp = { M.Glass, rgb(250, 245, 222), 0.15 }, Amber = { M.SmoothPlastic, rgb(255, 140, 12) },
	TailLamp = { M.SmoothPlastic, rgb(190, 22, 12) }, Plate = { M.SmoothPlastic, rgb(236, 236, 230) }, Seat = { M.Fabric, rgb(28, 28, 26) },
	Strap = { M.Fabric, rgb(34, 34, 26) }, Glass = { M.Glass, rgb(70, 90, 100), 0.35, false }, Core = { M.SmoothPlastic, rgb(10, 10, 12), 0, false },
	ConcreteT = { M.Concrete, rgb(152, 150, 142) }, ConcreteDark = { M.Concrete, rgb(92, 92, 90) }, Rebar = { M.CorrodedMetal, rgb(112, 62, 36) },
	Stencil = { M.SmoothPlastic, rgb(230, 225, 205) }, DrumPaint = { M.Metal, rgb(54, 72, 86) }, Rust = { M.CorrodedMetal, rgb(104, 48, 22) },
	Steel = { M.Metal, rgb(118, 120, 124) }, WoodCrate = { M.Wood, rgb(118, 94, 58) }, WoodPale = { M.WoodPlanks, rgb(172, 142, 100) },
	Rope = { M.Fabric, rgb(142, 124, 86) }, Reflect = { M.SmoothPlastic, rgb(245, 192, 26) }, Net = { M.Fabric, rgb(44, 56, 32), 0, true },
	NetLeaf = { M.Fabric, rgb(68, 76, 40) }, Pot = { M.SmoothPlastic, rgb(142, 74, 46) }, Soil = { M.Ground, rgb(44, 30, 20) },
	Leaf = { M.Grass, rgb(46, 90, 38) }, LeafLight = { M.Grass, rgb(78, 116, 48) }, Alu = { M.Metal, rgb(186, 188, 192) },
	Sand = { M.Fabric, rgb(160, 142, 104) }, Wire = { M.Metal, rgb(72, 72, 70) }, BollardPaint = { M.Metal, rgb(34, 34, 36) },
	Rubber = { M.Rubber, rgb(14, 14, 14) }, Wood = { M.Wood, rgb(108, 74, 42) },
	RailPaint = { M.Metal, rgb(184, 186, 190) }, LampGlow = { M.Neon, rgb(255, 238, 205) }, Grate = { M.DiamondPlate, rgb(34, 34, 36) },
	-- Sanctuary gameplay props
	VMBody = { M.SmoothPlastic, rgb(176, 26, 22) }, VMWhite = { M.SmoothPlastic, rgb(232, 232, 228) }, VMLit = { M.Neon, rgb(255, 248, 228) },
	VMDark = { M.SmoothPlastic, rgb(22, 22, 24) }, CanA = { M.SmoothPlastic, rgb(214, 30, 28) }, CanB = { M.SmoothPlastic, rgb(28, 88, 200) },
	CanC = { M.SmoothPlastic, rgb(240, 190, 30) }, CanD = { M.SmoothPlastic, rgb(40, 150, 64) }, CanE = { M.SmoothPlastic, rgb(240, 240, 240) },
	Button = { M.Neon, rgb(60, 220, 90) }, Iron = { M.Metal, rgb(34, 34, 34) }, Tansu = { M.Wood, rgb(92, 50, 26) },
	TansuDark = { M.Wood, rgb(58, 30, 16) }, Brass = { M.Metal, rgb(180, 142, 58) }, Pegboard = { M.Wood, rgb(156, 124, 84) },
	BenchTop = { M.WoodPlanks, rgb(112, 80, 48) }, ToolRed = { M.SmoothPlastic, rgb(178, 28, 22) }, Noren = { M.Fabric, rgb(30, 36, 78) },
	NorenText = { M.Fabric, rgb(240, 240, 232) }, LanternRed = { M.Neon, rgb(220, 40, 24) }, Paper = { M.SmoothPlastic, rgb(240, 230, 200) },
	TableTop = { M.Metal, rgb(128, 132, 116) }, TableLeg = { M.Metal, rgb(64, 66, 68) }, Bench = { M.WoodPlanks, rgb(118, 88, 54) },
	Bulb = { M.Neon, rgb(255, 220, 150) }, Roof = { M.Metal, rgb(66, 70, 78) },
	-- ward kit groups
	Brick = { M.Brick, rgb(116, 66, 48) }, Tile = { M.Concrete, rgb(214, 210, 198) }, Concrete = { M.Concrete, rgb(152, 150, 142) },
	Trim = { M.Concrete, rgb(192, 190, 180) }, Frame = { M.Metal, rgb(140, 146, 152) }, Curtain = { M.Fabric, rgb(184, 168, 128) },
	Lit = { M.Neon, rgb(255, 196, 120) }, Boards = { M.WoodPlanks, rgb(128, 98, 64) }, Rail = { M.Metal, rgb(62, 64, 68) },
	Panel = { M.SmoothPlastic, rgb(190, 204, 210) }, AC = { M.SmoothPlastic, rgb(224, 224, 216) }, ACDark = { M.SmoothPlastic, rgb(38, 38, 38) },
	Pipe = { M.Metal, rgb(106, 106, 106) }, Door = { M.Metal, rgb(86, 96, 106) }, Lamp = { M.Neon, rgb(255, 240, 205) },
	Tank = { M.Metal, rgb(178, 182, 190) }, Siding = { M.SmoothPlastic, rgb(208, 194, 158) }, Block = { M.Concrete, rgb(168, 166, 154) },
	Cloth = { M.Fabric, rgb(34, 44, 82) }, Shutter = { M.Metal, rgb(158, 160, 162) }, Screen = { M.Neon, rgb(40, 60, 120) },
	Lights = { M.Neon, rgb(180, 90, 255) }, Interior = { M.SmoothPlastic, rgb(40, 26, 52) }, Floor = { M.SmoothPlastic, rgb(56, 26, 72) },
	Ceiling = { M.SmoothPlastic, rgb(14, 14, 16) }, Counter = { M.SmoothPlastic, rgb(76, 76, 92) }, SignBox = { M.Metal, rgb(76, 76, 82) },
	SignFace = { M.Neon, rgb(255, 255, 255) }, SignEdge = { M.Neon, rgb(76, 230, 255) }, Leaves = { M.Grass, rgb(52, 90, 40) },
	Lantern = { M.Neon, rgb(216, 40, 26) }, Stone = { M.Slate, rgb(140, 136, 128) }, Plaster = { M.Plaster, rgb(214, 204, 184) },
	Shoji = { M.Fabric, rgb(242, 234, 210) }, Insulator = { M.SmoothPlastic, rgb(230, 230, 224) }, Nosing = { M.Metal, rgb(216, 178, 52) },
	RedLight = { M.Neon, rgb(255, 26, 14) }, Marquee = { M.Neon, rgb(255, 152, 52) },
	-- ward landmarks (castle, hospital)
	CastleWhite = { M.Plaster, rgb(236, 234, 226) }, WoodDark = { M.Wood, rgb(52, 36, 24) }, Kawara = { M.Slate, rgb(58, 60, 66) },
	StoneDark = { M.Slate, rgb(96, 94, 88) }, Sheet = { M.SmoothPlastic, rgb(180, 198, 204), 0.35, false }, HeliPad = { M.Concrete, rgb(64, 68, 72) },
}

local function templates()
	local f = ServerStorage:FindFirstChild("OwnKitTemplates")
	if not f then
		f = Instance.new("Folder")
		f.Name = "OwnKitTemplates"
		f.Parent = ServerStorage
	end
	return f
end

local function cf(p, r)
	return CFrame.new(p[1], p[2], p[3], r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9])
end

function OK.build(name)
	local def = assert(OK.DATA[name], "no piece " .. tostring(name))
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
	local up = marks.MarkUp.Position - o
	local fwd = marks.MarkFwd.Position - o
	local scale = up.Magnitude / 10
	local frame = CFrame.fromMatrix(o, up.Unit:Cross(-fwd.Unit), up.Unit, -fwd.Unit)

	local model = Instance.new("Model")
	model.Name = name
	model:SetAttribute("OwnKit", name)
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(0.2, 0.2, 0.2)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide, root.CanQuery, root.CanTouch = false, false, false
	root.CFrame = CFrame.new()
	root.Parent = model
	local vis = Instance.new("Folder")
	vis.Name = "Visual"
	vis.Parent = model
	local missing = {}
	for _, mp in ipairs(meshes) do
		local base = mp.Name:gsub("%.%d+$", "")
		local group = base:sub(#name + 2)
		local key = group:gsub("%d+$", "")
		local rel = frame:ToObjectSpace(mp.CFrame)
		if math.abs(scale - 1) > 1e-3 then
			mp.Size = mp.Size / scale
			rel = CFrame.new(rel.Position / scale) * rel.Rotation
		end
		mp.CFrame = rel
		mp.PivotOffset = CFrame.new()
		mp.Name = group
		mp.Anchored = true
		mp.CanCollide, mp.CanQuery, mp.CanTouch = false, false, false
		mp.Massless = true
		mp.RenderFidelity = Enum.RenderFidelity.Automatic
		mp.CollisionFidelity = Enum.CollisionFidelity.Box
		local st = OK.STYLE[key]
		if not st then missing[key] = true st = { M.SmoothPlastic, rgb(160, 160, 160) } end
		mp.Material = st[1]
		mp.Color = st[2]
		mp.Transparency = st[3] or 0
		mp.CastShadow = st[4] ~= false
		mp.Parent = vis
	end
	for i, c in ipairs(def.colliders) do
		local p = Instance.new("Part")
		p.Name = "Collider"
		p.Size = Vector3.new(c.s[1], c.s[2], c.s[3])
		p.CFrame = cf(c.p, c.r)
		p.Transparency = 1
		p.Anchored = true
		p.CanCollide = true
		p.CanQuery = true
		p.CanTouch = false
		p.Parent = model
	end
	for _, a in ipairs(def.anchors) do
		local at = Instance.new("Attachment")
		at.Name = a.kind .. (a.id and ("_" .. a.id) or "")
		at.CFrame = cf(a.p, a.r)
		at:SetAttribute("Kind", a.kind)
		at:SetAttribute("Size", Vector3.new(a.s[1], a.s[2], a.s[3]))
		if a.side then at:SetAttribute("Side", a.side) end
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

function OK.get(name)
	local f = templates()
	local t = f:FindFirstChild(name)
	if not t and OK.DATA[name] then OK.build(name) t = f:FindFirstChild(name) end
	return t
end

function OK.buildAll()
	local out = {}
	for name in pairs(OK.DATA) do
		local ok, res = pcall(OK.build, name)
		table.insert(out, ok and res or ("ERR " .. name .. ": " .. tostring(res)))
		task.wait()
	end
	table.sort(out)
	return table.concat(out, "\n")
end

-- MapKit names the builders ask for -> our pieces
OK.ALIASES = {
	TWall = "LK_TWall", Hesco = "LK_Hesco", Barrel = "LK_Barrel", Bollard = "LK_Bollard", Crate = "LK_Crate",
	Pallet = "LK_Pallet", Plant = "LK_Plant", Stepladder = "LK_Stepladder", CamoNet = "LK_CamoNet",
	["Military/Humvee"] = "LK_HMV",
}
function OK.resolve(path) local n = OK.ALIASES[path] return n and OK.get(n) or nil end

-- an assembled vehicle (anchored, no seats): the body template plus a wheel clone at each Wheel
-- anchor, wrapped the way TravelClient drives it (Wheels.<id> BasePart with a "Parts" model
-- inside that turns; SpotLight "Beam"s on headlight attachments; PrimaryPart = Root on the ground)
function OK.vehicle(name, wheelName)
	local body = OK.get(name)
	local wheel = OK.get(wheelName or (name .. "_Wheel"))
	local m = body:Clone()
	local root = m.Root
	local wheels = Instance.new("Model")
	wheels.Name = "Wheels"
	wheels.Parent = m
	for _, at in ipairs(root:GetChildren()) do
		if at:IsA("Attachment") and at:GetAttribute("Kind") == "Wheel" then
			local hub = Instance.new("Part")
			hub.Name = at.Name:gsub("^Wheel_", "")
			hub.Size = at:GetAttribute("Size")
			hub.CFrame = root.CFrame * at.CFrame
			hub.Transparency = 1
			hub.Anchored = true
			hub.CanCollide, hub.CanQuery, hub.CanTouch = false, false, false
			hub.Parent = wheels
			local parts = Instance.new("Model")
			parts.Name = "Parts"
			parts.Parent = hub
			for _, mp in ipairs(wheel.Visual:GetChildren()) do
				local c = mp:Clone()
				c.CFrame = hub.CFrame * mp.CFrame
				c.Parent = parts
			end
		elseif at:IsA("Attachment") and at:GetAttribute("Kind") == "Headlight" then
			local s = Instance.new("SpotLight")
			s.Name = "Beam"
			s.Face = Enum.NormalId.Front
			s.Angle = 55
			s.Range = 40
			s.Brightness = 3
			s.Color = Color3.fromRGB(255, 240, 210)
			s.Shadows = true
			s.Enabled = false
			s.Parent = at
		end
	end
	m.PrimaryPart = root
	return m
end

-- a placed copy: template clone pivoted to cf (Root on the ground), parented
function OK.place(name, cframe, parent)
	local m = OK.get(name):Clone()
	m:PivotTo(cframe)
	m.Parent = parent
	return m
end

return OK
