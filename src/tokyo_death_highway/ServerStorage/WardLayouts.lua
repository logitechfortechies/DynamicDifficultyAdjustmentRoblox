-- WardLayouts (edit-time): the rebuilt districts of the Shimokawa Ward (Nov 17 2026).
--   local L = require(game.ServerStorage.WardLayouts:Clone())
--   L.Hoshizora()   -- 星空通り: neon shopping district east of the old city (x 205..422, z -164..130)
--   L.Sakuragaoka() -- 桜ヶ丘: residential quarter south of the convoy yard (x 160..422, z 270..522)
--   L.arcade()      -- cabinets, claw machines and lights inside GAME STATION HOSHIZORA
-- Reference shots (Alex, Nov 17) for mood only; every name and sign is our own.

local WK = require(script.Parent.WardKit)
local WB = require(script.Parent.WardBuilder)
local CollectionService = game:GetService("CollectionService")

local L = {}
local M = Enum.Material
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

local TINTS = {
	WK_Walkup_A = { { Brick = rgb(124, 66, 50) }, { Brick = rgb(156, 104, 74) }, { Brick = rgb(96, 58, 50) }, { Brick = rgb(176, 136, 96) } },
	WK_Walkup_B = { { Tile = rgb(205, 200, 188) }, { Tile = rgb(176, 166, 146) }, { Tile = rgb(148, 152, 158) }, { Tile = rgb(196, 176, 160) } },
	WK_House = { { Siding = rgb(206, 192, 160), Roof = rgb(60, 64, 72) }, { Siding = rgb(184, 192, 200), Roof = rgb(92, 52, 42) },
		{ Siding = rgb(214, 204, 190), Roof = rgb(46, 70, 84) }, { Siding = rgb(150, 140, 120), Roof = rgb(60, 64, 72) } },
	WK_ShopTall = { { Concrete = rgb(150, 147, 140) }, { Concrete = rgb(104, 106, 114) }, { Concrete = rgb(170, 158, 146) }, { Concrete = rgb(70, 74, 86) } },
	WK_ShopLow = { { Plaster = rgb(212, 202, 182) }, { Plaster = rgb(160, 150, 138) }, { Plaster = rgb(196, 186, 196) } },
}

local function tinted(rnd, piece, gap)
	local t = TINTS[piece]
	return { piece, gap, { tint = t and t[rnd:NextInteger(1, #t)] or nil } }
end

local function seq(rnd, list)
	local out = {}
	for _, e in ipairs(list) do table.insert(out, tinted(rnd, e[1], e[2])) end
	return out
end

local function dressAll(models, rnd)
	for _, m in ipairs(models) do
		WB.dress(m, rnd)
	end
end

local function carve(cf, size)
	workspace.Terrain:FillBlock(cf, size, M.Air)
end

-- ------------------------------------------------------------------ 星空通り HOSHIZORA-DORI
function L.Hoshizora()
	local G = WB.G
	local d = WB.root("Hoshizora")
	d:ClearAllChildren()
	local rnd = Random.new(1711)
	local B = Instance.new("Folder")
	B.Name = "Buildings"
	B.Parent = d
	-- streets: main street N-S at x 345, cross street E-W at z -40, back alleys at x 390
	WB.street(d, "z", 345, -164, -55, 18, 6)
	WB.street(d, "z", 345, -25, 130, 18, 6)
	WB.slab(d.Streets, "Road", 345, -40, 30, 30, G + 0.05, 1.2, M.Asphalt, rgb(46, 46, 50))
	WB.street(d, "x", -40, 205, 330, 18, 6)
	WB.street(d, "x", -40, 360, 380, 18, 6, { noCentre = true })
	WB.zebra(d, "z", 345, -52, 18)
	WB.zebra(d, "z", 345, -28, 18)
	WB.zebra(d, "x", -40, 333, 18)
	WB.zebra(d, "x", -40, 357, 18)
	-- diagonal scramble stripes
	for i = -3, 3 do
		local p = WB.slab(d.Streets, "Scramble", 345 + i * 2.2, -40 + i * 2.2, 0.8, 5, G + 0.09, 0.1, M.SmoothPlastic, rgb(222, 222, 214), false)
		p.CFrame = CFrame.new(345 + i * 2.2, G + 0.04, -40 - i * 2.2) * CFrame.Angles(0, math.rad(45), 0)
	end
	WB.street(d, "z", 390, -164, -60, 12, 0, { noCentre = true, col = rgb(58, 58, 60) })
	WB.street(d, "z", 390, -18, 130, 12, 0, { noCentre = true, col = rgb(58, 58, 60) })
	WB.street(d, "z", 418.5, -64, -16, 8, 0, { noCentre = true, noLines = true, col = rgb(58, 58, 60) })
	-- underpass plaza (SW corner) with the hole for the underpass
	local PAVE = rgb(176, 172, 164)
	WB.slab(d.Streets, "Plaza", 305.25, -7.5, 10.5, 35, G + 0.45, 1.6, M.Pavement, PAVE)
	WB.slab(d.Streets, "Plaza", 326.75, -7.5, 6.5, 35, G + 0.45, 1.6, M.Pavement, PAVE)
	WB.slab(d.Streets, "Plaza", 317, -23.5, 13, 3, G + 0.45, 1.6, M.Pavement, PAVE)
	WB.slab(d.Streets, "Plaza", 317, 8, 13, 4, G + 0.45, 1.6, M.Pavement, PAVE)
	carve(CFrame.new(317, G - 7, -8), Vector3.new(14, 16, 30))
	local up = WK.place("WK_Underpass", CFrame.new(317, G + 0.45, -8), B)
	local placed = { up }
	local function add(list) for _, m in ipairs(list) do table.insert(placed, m) end end
	-- main street, west side (front +X)
	add(WB.row(B, "z", 330, -1, -164, -55, seq(rnd, { { "WK_ShopTall", 2 }, { "WK_ShopTall", 3 }, { "WK_ShopTall", 3 }, { "WK_Arcade", 0 } }), rnd))
	add(WB.row(B, "z", 330, -1, 10, 130, seq(rnd, { { "WK_ShopTall", 2 }, { "WK_ShopLow", 3 }, { "WK_ShopTall", 2 }, { "WK_ShopLow", 0 } }), rnd))
	-- main street, east side (front -X) and the walk-ups on the back alley
	add(WB.row(B, "z", 360, 1, -164, -60, seq(rnd, { { "WK_ShopLow", 2 }, { "WK_ShopTall", 4 }, { "WK_ShopLow", 2 }, { "WK_ShopTall", 0 } }), rnd))
	add(WB.row(B, "z", 360, 1, -18, 130, seq(rnd, { { "WK_ShopTall", 2 }, { "WK_ShopLow", 3 }, { "WK_ShopTall", 2 }, { "WK_ShopLow", 3 }, { "WK_ShopTall", 0 } }), rnd))
	add(WB.row(B, "z", 396, 1, -164, -62, seq(rnd, { { "WK_Walkup_A", 4 }, { "WK_Walkup_A", 4 }, { "WK_House", 0 } }), rnd))
	add(WB.row(B, "z", 396, 1, -16, 130, seq(rnd, { { "WK_Walkup_A", 4 }, { "WK_House", 3 }, { "WK_Walkup_A", 4 }, { "WK_House", 0 } }), rnd))
	-- cross street rows, and the walk-ups facing the evac LZ
	add(WB.row(B, "x", -55, -1, 205, 297, seq(rnd, { { "WK_ShopLow", 2 }, { "WK_ShopTall", 3 }, { "WK_ShopLow", 2 } }), rnd))
	add(WB.row(B, "x", -25, 1, 205, 309, seq(rnd, { { "WK_ShopLow", 2 }, { "WK_ShopTall", 2 }, { "WK_ShopLow", 3 }, { "WK_ShopTall", 0 } }), rnd))
	add(WB.row(B, "x", -164, 1, 205, 297, seq(rnd, { { "WK_Walkup_B", 4 }, { "WK_Walkup_A", 0 } }), rnd))
	-- the big screen closes the view down the cross street
	local tower = WK.place("WK_ScreenTower", CFrame.new(397, G, -40) * CFrame.Angles(0, math.rad(90), 0), B, { tint = { Stone = rgb(56, 62, 78) } })
	tower.Name = "HoshizoraVision"
	table.insert(placed, tower)
	dressAll(placed, rnd)
	-- poles and wires
	local P = {}
	table.insert(P, WB.poles(d, "z", 357.6, -158, -64, 31, -1, rnd))
	table.insert(P, WB.poles(d, "z", 357.6, -14, 126, 35, -1, rnd))
	table.insert(P, WB.poles(d, "x", -27.6, 212, 322, 36, -1, rnd))
	table.insert(P, WB.poles(d, "z", 332.4, -150, -70, 40, 1, rnd))
	for _, list in ipairs(P) do WB.wireUp(list) end
	return #placed
end

-- ------------------------------------------------------------------ 桜ヶ丘 SAKURAGAOKA
function L.Sakuragaoka()
	local G = WB.G
	local d = WB.root("Sakuragaoka")
	d:ClearAllChildren()
	local rnd = Random.new(2402)
	local B = Instance.new("Folder")
	B.Name = "Buildings"
	B.Parent = d
	-- level the quarter to the district ground (rendered terrain top = G)
	workspace.Terrain:FillBlock(CFrame.new(291, G - 2 - 8, 396), Vector3.new(262, 16, 252), M.Pavement)
	workspace.Terrain:FillBlock(CFrame.new(291, G + 12, 396), Vector3.new(262, 20, 252), M.Air)
	local LANES = { 300, 410, 490 }
	local NS = { 230, 330 }
	local cutsNS = { { 222, 238 }, { 322, 338 } }
	WB.street(d, "x", 300, 160, 420, 10, 3, { cuts = { [-1] = cutsNS, [1] = cutsNS } })
	WB.street(d, "x", 410, 160, 420, 10, 3, { cuts = { [-1] = cutsNS, [1] = cutsNS } })
	WB.street(d, "x", 490, 160, 420, 10, 3, { cuts = { [-1] = cutsNS } })
	for _, x in ipairs(NS) do
		WB.street(d, "z", x, 270, 292, 10, 3)
		WB.street(d, "z", x, 308, 402, 10, 3)
		WB.street(d, "z", x, 418, 482, 10, 3)
	end
	local placed = {}
	local function add(list) for _, m in ipairs(list) do table.insert(placed, m) end end
	local function rowSet(fixed, side, segs)
		for _, s in ipairs(segs) do
			add(WB.row(B, "x", fixed, side, s[1], s[2], seq(rnd, s[3]), rnd))
		end
	end
	rowSet(292, -1, {
		{ 160, 222, { { "WK_House", 3 }, { "WK_Walkup_A", 0 } } },
		{ 238, 322, { { "WK_ShopLow", 2 }, { "WK_House", 3 }, { "WK_ShopLow", 0 } } },
		{ 338, 420, { { "WK_Walkup_A", 4 }, { "WK_Walkup_A", 0 } } },
	})
	rowSet(308, 1, {
		{ 160, 222, { { "WK_Walkup_B", 0 } } },
		{ 238, 322, { { "WK_House", 2 }, { "WK_Walkup_A", 2 }, { "WK_House", 0 } } },
		{ 338, 420, { { "WK_Walkup_B", 3 }, { "WK_House", 0 } } },
	})
	rowSet(402, -1, {
		{ 160, 222, { { "WK_House", 3 }, { "WK_Walkup_A", 0 } } },
		{ 238, 322, { { "WK_Walkup_B", 3 }, { "WK_House", 0 } } },
		{ 338, 420, { { "WK_Walkup_A", 4 }, { "WK_Walkup_A", 0 } } },
	})
	rowSet(418, 1, {
		{ 160, 222, { { "WK_ShopLow", 3 }, { "WK_House", 0 } } },
		{ 238, 322, { { "WK_Walkup_A", 3 }, { "WK_Walkup_A", 0 } } },
		{ 338, 420, { { "WK_House", 3 }, { "WK_Walkup_B", 0 } } },
	})
	rowSet(482, -1, {
		{ 160, 222, { { "WK_Walkup_A", 3 }, { "WK_House", 0 } } },
		{ 238, 322, { { "WK_House", 2 }, { "WK_ShopLow", 3 }, { "WK_House", 0 } } },
		{ 338, 420, { { "WK_Walkup_B", 3 }, { "WK_House", 0 } } },
	})
	rowSet(498, 1, {
		{ 160, 222, { { "WK_House", 3 }, { "WK_Walkup_A", 0 } } },
		{ 238, 322, { { "WK_House", 3 }, { "WK_House", 3 }, { "WK_House", 0 } } },
		{ 338, 420, { { "WK_Walkup_A", 4 }, { "WK_Walkup_A", 0 } } },
	})
	-- Dr. Mori's house (Campaign): the first house on the south side of lane 2
	for _, m in ipairs(placed) do
		if m:GetAttribute("Piece") == "WK_House" then
			local p = m:GetPivot().Position
			if math.abs(p.Z - 428) < 2 and p.X > 190 then
				m:SetAttribute("Family", "森")
				m.Name = "MoriHouse"
				break
			end
		end
	end
	dressAll(placed, rnd)
	local P = {}
	for _, z in ipairs(LANES) do
		table.insert(P, WB.poles(d, "x", z + 6.6, 166, 416, 32, -1, rnd))
	end
	for _, x in ipairs(NS) do
		table.insert(P, WB.poles(d, "z", x + 6.6, 330, 392, 31, -1, rnd))
		table.insert(P, WB.poles(d, "z", x + 6.6, 440, 470, 30, -1, rnd))
	end
	for _, list in ipairs(P) do WB.wireUp(list) end
	return #placed
end

-- ------------------------------------------------------------------ GAME STATION interior
L.GAMES = { "STAR BLASTER", "KEGARE FIGHTER II", "NEON DRIFT", "SHRINE RUNNER", "MAHJONG 2000", "PUZZLE PAGODA", "DRUM FEVER", "GALAXY PATROL", "NINJA ALLEY", "TOKYO RALLY", "SPACE KOI", "BLOCK DROP", "ROBO DUEL", "MIDNIGHT TAXI" }
function L.arcade()
	local arc = workspace.WardDistricts.Hoshizora.Buildings:FindFirstChild("WK_Arcade")
	assert(arc, "no arcade")
	local old = arc:FindFirstChild("Machines")
	if old then old:Destroy() end
	local mf = Instance.new("Folder")
	mf.Name = "Machines"
	mf.Parent = arc
	local rnd = Random.new(39)
	local SIDES = { rgb(206, 48, 62), rgb(40, 110, 220), rgb(250, 190, 30), rgb(30, 30, 36), rgb(150, 60, 220), rgb(40, 180, 120) }
	local gi = 0
	for _, a in ipairs(arc.Anchors:GetChildren()) do
		local k = a:GetAttribute("Kind")
		if k == "cabinet" then
			gi += 1
			local col = SIDES[rnd:NextInteger(1, #SIDES)]
			local c = WK.place("WK_Cabinet", a.CFrame, mf, { tint = { Side = col } })
			local title = L.GAMES[(gi - 1) % #L.GAMES + 1]
			for _, ca in ipairs(c.Anchors:GetChildren()) do
				if ca:GetAttribute("Kind") == "screen" then
					local sg = WK.sign(ca, "INSERT COIN", { bg = rgb(10, 10, 30), fg = rgb(120, 255, 255), font = Enum.Font.Arcade, bright = 2.4, maxDist = 90 })
					sg:SetAttribute("Title", title)
					CollectionService:AddTag(sg, "ArcadeScreen")
				else
					WK.sign(ca, title, { bg = col, fg = rgb(255, 255, 255), font = Enum.Font.Arcade, bright = 2, maxDist = 90 })
				end
			end
		elseif k == "crane" then
			local c = WK.place("WK_Crane", a.CFrame, mf, { tint = { Marquee = rgb(255, 120, 200), Side = rgb(250, 190, 220) } })
			for _, ca in ipairs(c.Anchors:GetChildren()) do
				WK.sign(ca, "CLAW CATCHER", { bg = rgb(255, 90, 180), fg = rgb(255, 255, 255), font = Enum.Font.GothamBlack, bright = 2, maxDist = 90 })
			end
		elseif k == "vending" then
			local src = workspace:FindFirstChild("StreetAcc") and workspace.StreetAcc:FindFirstChild("Vending Machine")
			if src then
				local v = src:Clone()
				local _, size = v:GetBoundingBox()
				v:PivotTo(a.CFrame * CFrame.new(0, size.Y / 2, 0) * (v:GetPivot().Rotation:Inverse() * v:GetPivot().Rotation))
				v.Parent = mf
			end
		elseif k == "counter" then
			WK.sign(a, "景品カウンター  PRIZE COUNTER", { bg = rgb(30, 10, 50), fg = rgb(255, 210, 90), bright = 2 })
		end
	end
	-- the arcade's own generator (Campaign: powers HOSHIZORA VISION), back-left corner
	local gcf = arc:GetPivot() * CFrame.new(-13.4, 0.64, 11.2) * CFrame.Angles(0, math.rad(90), 0)
	do -- portable generator (AK_Generator, high-poly)
		local g = WK.place("AK_Generator", gcf, mf)
		g.Name = "GeneratorModel"
	end
	local host = Instance.new("Part")
	host.Name = "ArcadeGenerator"
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.Transparency = 1
	host.Size = Vector3.new(2, 2, 2)
	host.CFrame = gcf * CFrame.new(0, 2, 0)
	host.Parent = mf
	-- interior lights
	local pv = arc:GetPivot()
	local offs = {}
	for _, x in ipairs({ -10, 0, 10 }) do
		for _, z in ipairs({ -8, 1, 10 }) do table.insert(offs, Vector3.new(x, 12.8, z)) end
	end
	for i, off in ipairs(offs) do
		local l = Instance.new("Part")
		l.Name = "ArcadeLight"
		l.Anchored = true
		l.CanCollide = false
		l.CanQuery = false
		l.CanTouch = false
		l.Transparency = 1
		l.Size = Vector3.new(1, 1, 1)
		l.CFrame = pv * CFrame.new(off)
		local pl = Instance.new("PointLight")
		pl.Range = 18
		pl.Brightness = 1.3
		pl.Color = ({ rgb(80, 220, 255), rgb(200, 100, 255), rgb(255, 120, 200) })[(i % 3) + 1]
		pl.Shadows = false
		pl.Parent = l
		l.Parent = mf
	end
	return #mf:GetChildren()
end

-- street clutter from our own high-poly props (cover + story): kei trucks, barriers, cones,
-- trash, and sandbag walls in front of every ally post
function L.clutter()
	local G = WB.G + 0.05
	local root = WB.root()
	local old = root:FindFirstChild("Clutter")
	if old then old:Destroy() end
	local f = Instance.new("Folder")
	f.Name = "Clutter"
	f.Parent = root
	local function at(x, z, yaw, y) return CFrame.new(x, y or G, z) * CFrame.Angles(0, math.rad(yaw or 0), 0) end
	local function put(name, cf) return WK.place(name, cf, f) end
	-- Hoshizora-dori: an abandoned kei truck, the cross street closed at its west mouth
	put("AK_KeiTruck", at(341, 44, 14))
	put("AK_KeiTruck", at(262, -36, 78))
	for _, z in ipairs({ -50, -30 }) do
		local b = put("AK_Barrier", at(214, z, 90))
		for _, a in ipairs(b.Anchors:GetChildren()) do
			WK.sign(a, "\u{7ACB}\u{5165}\u{7981}\u{6B62}", { bg = Color3.fromRGB(238, 238, 234), fg = Color3.fromRGB(190, 20, 20), sub = "KEEP OUT \u{00B7} JGSDF", font = Enum.Font.GothamBlack, bright = 0.8, maxDist = 90 })
		end
	end
	for i, c in ipairs({ { 216, -43 }, { 216, -37 }, { 352, -60 }, { 338, -60 }, { 345, 128 }, { 350, -160 }, { 340, -160 } }) do
		put("AK_Cone", at(c[1], c[2], i * 31))
	end
	for i, c in ipairs({ { 388, -100 }, { 391, 72 }, { 300, -132 }, { 386, -30 }, { 296, 20 } }) do
		put("AK_TrashBags", at(c[1], c[2], i * 47))
	end
	-- Sakuragaoka: kei trucks parked in the lanes, rubbish out for a collection that never came
	put("AK_KeiTruck", at(285, 407.6, 90))
	put("AK_KeiTruck", at(382, 297.6, -90))
	put("AK_KeiTruck", at(232, 458, 4))
	put("AK_KeiTruck", at(196, 492.4, 90))
	for i, c in ipairs({ { 236, 336 }, { 328, 352 }, { 410, 452 }, { 172, 470 }, { 258, 452 }, { 314, 312 } }) do
		put("AK_TrashBags", at(c[1], c[2], i * 53))
	end
	for _, z in ipairs({ 300, 490 }) do put("AK_Barrier", at(164, z, 90)) end
	for i, c in ipairs({ { 290, 402.5 }, { 278, 412 }, { 386, 304 } }) do put("AK_Cone", at(c[1], c[2], i * 40)) end
	-- sandbag walls in front of the ally posts
	local posts = workspace:FindFirstChild("AllyPosts")
	if posts then
		for _, p in ipairs(posts:GetChildren()) do
			if p:IsA("BasePart") and not p:GetAttribute("PatrolTo") then
				local look = (p.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
				local pos = p.Position + look * 3
				put("AK_Sandbags", CFrame.lookAt(pos, pos + look))
			end
		end
	end
	return #f:GetChildren()
end

-- JGSDF field post on the underpass plaza (Campaign step 1: the SITREP on the ops map)
function L.fieldPost()
	local G = WB.G + 0.45
	local d = WB.root("Hoshizora")
	local old = d:FindFirstChild("FieldPost")
	if old then old:Destroy() end
	local f = Instance.new("Folder")
	f.Name = "FieldPost"
	f.Parent = d
	local base = CFrame.new(305, G, -2) * CFrame.Angles(0, math.rad(90), 0)
	local desk = WK.place("AK_FieldDesk", base, f)
	for _, a in ipairs(desk.Anchors:GetChildren()) do
		local k = a:GetAttribute("Kind")
		if k == "map" then
			a.Name = "OpsMap"
			a.Parent = f
			WK.sign(a, "\u{4E0B}\u{5DDD}\u{533A} \u{4F5C}\u{6226}\u{56F3}", { bg = Color3.fromRGB(214, 206, 178), fg = Color3.fromRGB(120, 20, 20), sub = "OPS MAP \u{00B7} HOSHIZORA / SAKURAGAOKA / OLD TOWN", font = Enum.Font.GothamBold, bright = 0.9, maxDist = 60 })
		elseif k == "lamp" then
			local pl = Instance.new("PointLight")
			pl.Range = 16
			pl.Brightness = 1.4
			pl.Color = Color3.fromRGB(255, 214, 160)
			pl.Parent = a
		end
	end
	WK.place("AK_Generator", base * CFrame.new(-6, 0, 2.5) * CFrame.Angles(0, math.rad(20), 0), f)
	WK.place("AK_Sandbags", base * CFrame.new(0, 0, -5) * CFrame.Angles(0, math.rad(180), 0), f)
	return #f:GetChildren()
end

return L
