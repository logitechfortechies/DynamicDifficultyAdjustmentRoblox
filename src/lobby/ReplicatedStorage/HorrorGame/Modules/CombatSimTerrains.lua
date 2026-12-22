-- CombatSimTerrains (shared, Lobby): 5 swappable 280x280 007 Combat Simulator terrains
-- Builds cleanly inside Workspace.Lobby.PvPArena.TerrainActive with fast chunked parenting.

local ServerStorage = game:GetService("ServerStorage")

local M = {}

M.ORDER = { "SHRINE", "STREETS", "OUTPOST", "FOREST", "COMPOUND" }

M.META = {
	SHRINE   = { id = "SHRINE",   name = "SHIMOKAWA TEMPLE",   tag = "SHRINE GROUNDS",   desc = "Tiered sanctuary pavilion, Blender torii lanes & archery towers", floorMat = Enum.Material.Cobblestone, floorCol = Color3.fromRGB(64, 61, 56) },
	STREETS  = { id = "STREETS",  name = "SHIMOKAWA STREETS",  tag = "URBAN NIGHT",      desc = "Crossroads intersection, alley blocks & climbable rooftops",      floorMat = Enum.Material.Asphalt,     floorCol = Color3.fromRGB(44, 45, 48) },
	OUTPOST  = { id = "OUTPOST",  name = "JGSDF CRATER BASE",  tag = "TACTICAL OUTPOST", desc = "Central command bunker, shipping containers & watchtowers",      floorMat = Enum.Material.Ground,      floorCol = Color3.fromRGB(88, 78, 64) },
	FOREST   = { id = "FOREST",   name = "KEGARE MIST WOODS",  tag = "FOREST CLEARING",  desc = "Pine forest hills, boulders, twin bridges & lookout tower",      floorMat = Enum.Material.LeafyGrass,  floorCol = Color3.fromRGB(54, 70, 44) },
	COMPOUND = { id = "COMPOUND", name = "007 COMPLEX ARENA",  tag = "PROVING COMPLEX",  desc = "Classic multi-level catwalks, ramps & sunken pillar pit",        floorMat = Enum.Material.Concrete,    floorCol = Color3.fromRGB(68, 70, 74) },
}

local function mk(parent, props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do p[k] = v end
	p.Parent = parent
	return p
end

local function addRamp(parent, pStart, pEnd, width, mat, col)
	local mid = (pStart + pEnd) * 0.5
	local dir = pEnd - pStart
	local len = dir.Magnitude
	local cf = CFrame.lookAt(mid, pEnd)
	return mk(parent, {
		Name = "Ramp",
		Size = Vector3.new(width, 0.8, len),
		CFrame = cf * CFrame.new(0, -0.4, 0),
		Material = mat or Enum.Material.Concrete,
		Color = col or Color3.fromRGB(76, 76, 78),
	})
end

local function addTower(parent, cx, y0, cz, h, mat, wallCol, roofCol, rampSide)
	local w = 14
	-- 4 corner posts
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			mk(parent, { Name = "TowerPost", Size = Vector3.new(1.4, h, 1.4), CFrame = CFrame.new(cx + sx * 5.8, y0 + h * 0.5, cz + sz * 5.8), Material = mat, Color = wallCol })
		end
	end
	-- Deck
	mk(parent, { Name = "TowerDeck", Size = Vector3.new(w, 1.0, w), CFrame = CFrame.new(cx, y0 + h, cz), Material = mat, Color = roofCol })
	-- Waist-high protective railings on 3 sides (leaving ramp side open!)
	local sides = {
		N = { sz = Vector3.new(w, 3.2, 0.8), off = Vector3.new(0, h + 2.1,  w * 0.5 - 0.4) },
		S = { sz = Vector3.new(w, 3.2, 0.8), off = Vector3.new(0, h + 2.1, -w * 0.5 + 0.4) },
		E = { sz = Vector3.new(0.8, 3.2, w), off = Vector3.new( w * 0.5 - 0.4, h + 2.1, 0) },
		W = { sz = Vector3.new(0.8, 3.2, w), off = Vector3.new(-w * 0.5 + 0.4, h + 2.1, 0) },
	}
	for k, s in pairs(sides) do
		if k ~= rampSide then
			mk(parent, { Name = "TowerRail", Size = s.sz, CFrame = CFrame.new(Vector3.new(cx, y0, cz) + s.off), Material = mat, Color = wallCol })
		end
	end
	-- Smooth walkable access ramp
	local rOff = ({ N = Vector3.new(0, 0, 1), S = Vector3.new(0, 0, -1), E = Vector3.new(1, 0, 0), W = Vector3.new(-1, 0, 0) })[rampSide or "S"]
	local pTop = Vector3.new(cx, y0 + h + 0.4, cz) + rOff * (w * 0.5)
	local pBot = Vector3.new(cx, y0 + 0.2, cz) + rOff * (w * 0.5 + h * 1.9)
	addRamp(parent, pBot, pTop, 6.2, mat, roofCol)
end

local function addLamp(parent, x, y0, z, col)
	-- Disabled: no generated Part lamps/PointLights — let the game's weather & high-poly Blender braziers light the arena!
end

local function placeBlenderTorii(parent, pos, yawDeg)
	local assets = ServerStorage:FindFirstChild("CombatSimAssets")
	local tpl = assets and assets:FindFirstChild("ToriiTemplate")
	if not tpl then return end
	local t = tpl:Clone()
	t.Name = "SimTorii"
	t:PivotTo(CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg or 0), 0))
	local cf, sz = t:GetBoundingBox()
	t:PivotTo(t:GetPivot() + Vector3.new(0, pos.Y - (cf.Y - sz.Y * 0.5), 0))
	t.Parent = parent
end

---------------------------------------------------------------------------
-- 1. SHRINE — SHIMOKAWA TEMPLE GROUNDS
---------------------------------------------------------------------------
local function buildShrine(root, cx, y0, cz)
	-- Cross stone avenues
	mk(root, { Name = "AveNS", Size = Vector3.new(22, 0.25, 264), CFrame = CFrame.new(cx, y0 + 0.125, cz), Material = Enum.Material.Granite, Color = Color3.fromRGB(82, 78, 72) })
	mk(root, { Name = "AveEW", Size = Vector3.new(264, 0.25, 22), CFrame = CFrame.new(cx, y0 + 0.125, cz), Material = Enum.Material.Granite, Color = Color3.fromRGB(82, 78, 72) })

	-- Central Raised Shrine Pavilion (36x36, Y=+4.2 with 4 wide staircases & pagoda roof!)
	local pw, ph = 38, 4.2
	mk(root, { Name = "PavilionDeck", Size = Vector3.new(pw, ph, pw), CFrame = CFrame.new(cx, y0 + ph * 0.5, cz), Material = Enum.Material.Granite, Color = Color3.fromRGB(76, 72, 66) })
	mk(root, { Name = "PavilionTrim", Size = Vector3.new(pw - 3, 0.2, pw - 3), CFrame = CFrame.new(cx, y0 + ph + 0.1, cz), Material = Enum.Material.WoodPlanks, Color = Color3.fromRGB(92, 46, 32) })
	for _, dir in ipairs({ Vector3.new(1,0,0), Vector3.new(-1,0,0), Vector3.new(0,0,1), Vector3.new(0,0,-1) }) do
		addRamp(root, Vector3.new(cx, y0 + 0.2, cz) + dir * (pw * 0.5 + 9), Vector3.new(cx, y0 + ph + 0.1, cz) + dir * (pw * 0.5), 12, Enum.Material.Granite, Color3.fromRGB(84, 80, 74))
	end
	-- 4 Vermilion Pavilion Pillars + Sloped Pagoda Roof overhead (tall 14-stud clearance for jumping & spells!)
	for _, sx in ipairs({ -13, 13 }) do
		for _, sz in ipairs({ -13, 13 }) do
			mk(root, { Name = "PavPillar", Size = Vector3.new(2.2, 14, 2.2), CFrame = CFrame.new(cx + sx, y0 + ph + 7, cz + sz), Material = Enum.Material.Wood, Color = Color3.fromRGB(146, 26, 20) })
		end
	end
	mk(root, { Name = "PavRoofLower", Size = Vector3.new(44, 1.4, 44), CFrame = CFrame.new(cx, y0 + ph + 14.5, cz), Material = Enum.Material.Slate, Color = Color3.fromRGB(36, 38, 42) })
	mk(root, { Name = "PavRoofUpper", Size = Vector3.new(28, 2.2, 28), CFrame = CFrame.new(cx, y0 + ph + 16.3, cz), Material = Enum.Material.Slate, Color = Color3.fromRGB(42, 44, 48) })
	mk(root, { Name = "PavCrest",     Size = Vector3.new(6, 2.6, 6),   CFrame = CFrame.new(cx, y0 + ph + 18.4, cz), Material = Enum.Material.Metal, Color = Color3.fromRGB(218, 174, 74) })
	-- Pavilion roof kept clean without generated floating PointLight orb (weather lights the grounds naturally)

	-- 4 Blender Torii Archways framing the 4 cardinal avenues!
	placeBlenderTorii(root, Vector3.new(cx, y0, cz - 58), 0)
	placeBlenderTorii(root, Vector3.new(cx, y0, cz + 58), 180)
	placeBlenderTorii(root, Vector3.new(cx - 58, y0, cz), 90)
	placeBlenderTorii(root, Vector3.new(cx + 58, y0, cz), -90)

	-- 2 Wooden Overwatch Archery Towers on East & West flanks
	addTower(root, cx - 82, y0, cz - 28, 12, Enum.Material.WoodPlanks, Color3.fromRGB(64, 42, 30), Color3.fromRGB(82, 54, 36), "S")
	addTower(root, cx + 82, y0, cz + 28, 12, Enum.Material.WoodPlanks, Color3.fromRGB(64, 42, 30), Color3.fromRGB(82, 54, 36), "N")

	-- Symmetrical Zen Stone Walls & Obelisks in all 4 quadrants
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			local qx, qz = cx + sx * 52, cz + sz * 52
			mk(root, { Name = "ZenWallA", Size = Vector3.new(18, 4.4, 2.2), CFrame = CFrame.new(qx, y0 + 2.2, qz - sz * 12), Material = Enum.Material.Granite, Color = Color3.fromRGB(78, 75, 70) })
			mk(root, { Name = "ZenCapA",  Size = Vector3.new(19, 0.5, 2.8), CFrame = CFrame.new(qx, y0 + 4.65, qz - sz * 12), Material = Enum.Material.Slate, Color = Color3.fromRGB(40, 42, 46) })
			mk(root, { Name = "ZenWallB", Size = Vector3.new(2.2, 4.4, 18), CFrame = CFrame.new(qx - sx * 12, y0 + 2.2, qz), Material = Enum.Material.Granite, Color = Color3.fromRGB(78, 75, 70) })
			-- Tall stone shrine obelisk in outer quadrant
			mk(root, { Name = "ShrineObelisk", Size = Vector3.new(4.2, 11, 4.2), CFrame = CFrame.new(cx + sx * 88, y0 + 5.5, cz + sz * 76), Material = Enum.Material.Granite, Color = Color3.fromRGB(74, 72, 68) })
			addLamp(root, cx + sx * 34, y0, cz + sz * 34, Color3.fromRGB(255, 186, 98))
		end
	end
end

---------------------------------------------------------------------------
-- 2. STREETS — SHIMOKAWA NIGHT WARD (Urban Blocks + Rooftops)
---------------------------------------------------------------------------
local function buildStreets(root, cx, y0, cz)
	-- Crossroad white lane markings & sidewalks
	for i = -5, 5 do
		if i ~= 0 then
			mk(root, { Name = "RoadDashN", Size = Vector3.new(0.8, 0.08, 12), CFrame = CFrame.new(cx, y0 + 0.05, cz + i * 22), Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(220, 212, 184), CanCollide = false })
			mk(root, { Name = "RoadDashE", Size = Vector3.new(12, 0.08, 0.8), CFrame = CFrame.new(cx + i * 22, y0 + 0.05, cz), Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(220, 212, 184), CanCollide = false })
		end
	end

	-- 4 Urban Building Blocks in the 4 quadrants (with rooftop access ramps & interior cover alleys!)
	local bCols = { Color3.fromRGB(92, 88, 84), Color3.fromRGB(76, 80, 84), Color3.fromRGB(98, 84, 76), Color3.fromRGB(74, 76, 82) }
	local idx = 0
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			idx += 1
			local bx, bz = cx + sx * 56, cz + sz * 56
			-- Raised sidewalk block
			mk(root, { Name = "Sidewalk", Size = Vector3.new(76, 0.5, 76), CFrame = CFrame.new(bx, y0 + 0.25, bz), Material = Enum.Material.Concrete, Color = Color3.fromRGB(108, 106, 102) })
			-- Two-story main shop building (climbable rooftop!)
			local bh = 14
			mk(root, { Name = "ShopBuilding", Size = Vector3.new(34, bh, 26), CFrame = CFrame.new(bx + sx * 6, y0 + 0.5 + bh * 0.5, bz + sz * 6), Material = Enum.Material.Concrete, Color = bCols[idx] })
			-- Glowing storefront signage strip
			mk(root, { Name = "ShopSign", Size = Vector3.new(22, 2.2, 0.5), CFrame = CFrame.new(bx + sx * 6, y0 + 9.2, bz + sz * 6 - sz * 13.2), Material = Enum.Material.SmoothPlastic, Color = (idx % 2 == 0) and Color3.fromRGB(240, 176, 78) or Color3.fromRGB(224, 88, 72), CanCollide = false })
			-- Rooftop parapet waist-cover
			mk(root, { Name = "RoofParapet", Size = Vector3.new(34, 3.0, 1.0), CFrame = CFrame.new(bx + sx * 6, y0 + bh + 2.0, bz + sz * 6 - sz * 12.5), Material = Enum.Material.Concrete, Color = Color3.fromRGB(64, 64, 68) })
			-- Exterior tactical staircase/ramp up onto rooftop!
			local rStart = Vector3.new(bx - sx * 14, y0 + 0.6, bz - sz * 10)
			local rEnd   = Vector3.new(bx - sx * 11, y0 + bh + 0.5, bz + sz * 6)
			addRamp(root, rStart, rEnd, 5.5, Enum.Material.DiamondPlate, Color3.fromRGB(68, 72, 76))
			-- Secondary corner kiosk / utility shack for alley CQB
			mk(root, { Name = "KobanKiosk", Size = Vector3.new(16, 9, 14), CFrame = CFrame.new(bx - sx * 22, y0 + 5, bz + sz * 22), Material = Enum.Material.Brick, Color = Color3.fromRGB(104, 72, 62) })
			-- Streetlamp on intersection corner
			addLamp(root, cx + sx * 20, y0, cz + sz * 20, Color3.fromRGB(255, 206, 134))
		end
	end

	-- Central intersection roadblocks & tactical vans
	for _, ang in ipairs({ 0, 90, 180, 270 }) do
		local cf = CFrame.new(cx, y0, cz) * CFrame.Angles(0, math.rad(ang), 0)
		mk(root, { Name = "JerseyBarrier", Size = Vector3.new(11, 3.4, 2.0), CFrame = cf * CFrame.new(0, 1.7, 22), Material = Enum.Material.Concrete, Color = Color3.fromRGB(118, 116, 110) })
		mk(root, { Name = "PoliceBarrier", Size = Vector3.new(8, 3.0, 1.4), CFrame = cf * CFrame.new(16, 1.5, 48), Material = Enum.Material.Metal, Color = Color3.fromRGB(168, 52, 42) })
	end
	-- Center armored patrol truck hull (cover centerpiece)
	mk(root, { Name = "PatrolVanBody", Size = Vector3.new(8.5, 6.2, 17), CFrame = CFrame.new(cx, y0 + 3.4, cz) * CFrame.Angles(0, math.rad(28), 0), Material = Enum.Material.Metal, Color = Color3.fromRGB(56, 66, 54) })
	mk(root, { Name = "PatrolVanCab",  Size = Vector3.new(8.0, 4.4, 6.5), CFrame = CFrame.new(cx, y0 + 2.5, cz) * CFrame.Angles(0, math.rad(28), 0) * CFrame.new(0, 0, -10.5), Material = Enum.Material.Metal, Color = Color3.fromRGB(48, 56, 46) })
end

---------------------------------------------------------------------------
-- 3. OUTPOST — JGSDF CRATER BUNKER (Military Containers + Command Bunker)
---------------------------------------------------------------------------
local function buildOutpost(root, cx, y0, cz)
	-- Central Command Bunker (walkable roof + 4 open doorway approaches + interior cover!)
	local bw, bh = 36, 11
	mk(root, { Name = "BunkerRoof", Size = Vector3.new(bw, 1.8, bw), CFrame = CFrame.new(cx, y0 + bh, cz), Material = Enum.Material.Concrete, Color = Color3.fromRGB(84, 86, 82) })
	-- 4 Corner L-walls leaving wide 12-stud doorways on N/S/E/W
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			mk(root, { Name = "BunkerWallX", Size = Vector3.new(11, bh, 2.2), CFrame = CFrame.new(cx + sx * 12, y0 + bh * 0.5, cz + sz * 17), Material = Enum.Material.Concrete, Color = Color3.fromRGB(76, 78, 74) })
			mk(root, { Name = "BunkerWallZ", Size = Vector3.new(2.2, bh, 11), CFrame = CFrame.new(cx + sx * 17, y0 + bh * 0.5, cz + sz * 12), Material = Enum.Material.Concrete, Color = Color3.fromRGB(76, 78, 74) })
			-- Roof sandbag parapets
			mk(root, { Name = "BunkerBag", Size = Vector3.new(10, 3.0, 2.0), CFrame = CFrame.new(cx + sx * 11, y0 + bh + 2.2, cz + sz * 17), Material = Enum.Material.Sand, Color = Color3.fromRGB(132, 118, 92) })
		end
	end
	-- Dual exterior steel ramps onto Bunker Roof
	addRamp(root, Vector3.new(cx - 38, y0 + 0.2, cz), Vector3.new(cx - 18, y0 + bh + 0.8, cz), 7, Enum.Material.DiamondPlate, Color3.fromRGB(64, 68, 66))
	addRamp(root, Vector3.new(cx + 38, y0 + 0.2, cz), Vector3.new(cx + 18, y0 + bh + 0.8, cz), 7, Enum.Material.DiamondPlate, Color3.fromRGB(64, 68, 66))

	-- 12 Tactical Shipping Containers creating classic CQB corridors!
	local cCols = { Color3.fromRGB(64, 82, 58), Color3.fromRGB(122, 52, 42), Color3.fromRGB(52, 72, 92), Color3.fromRGB(132, 112, 76) }
	local containers = {
		{ -56, -42, 0, 1 }, { -56, -24, 0, 2 }, { -78, 12, 90, 3 }, { -46, 56, 15, 4 },
		{  56,  42, 0, 2 }, {  56,  24, 0, 1 }, {  78,-12, 90, 4 }, {  46,-56,-15, 3 },
		{ -14, -76, 90, 1 }, { 14, 76, 90, 2 }, { -92, -62, 35, 3 }, { 92, 62, 35, 4 },
	}
	for _, c in ipairs(containers) do
		mk(root, {
			Name = "CargoContainer",
			Size = Vector3.new(22, 8.8, 9.2),
			CFrame = CFrame.new(cx + c[1], y0 + 4.4, cz + c[2]) * CFrame.Angles(0, math.rad(c[3]), 0),
			Material = Enum.Material.CorrodedMetal,
			Color = cCols[c[4]],
		})
	end

	-- 4 Perimeter JGSDF Watchtowers + Hesco Cover
	addTower(root, cx - 90, y0, cz - 86, 13, Enum.Material.Metal, Color3.fromRGB(64, 68, 62), Color3.fromRGB(54, 58, 54), "E")
	addTower(root, cx + 90, y0, cz - 86, 13, Enum.Material.Metal, Color3.fromRGB(64, 68, 62), Color3.fromRGB(54, 58, 54), "W")
	addTower(root, cx - 90, y0, cz + 86, 13, Enum.Material.Metal, Color3.fromRGB(64, 68, 62), Color3.fromRGB(54, 58, 54), "E")
	addTower(root, cx + 90, y0, cz + 86, 13, Enum.Material.Metal, Color3.fromRGB(64, 68, 62), Color3.fromRGB(54, 58, 54), "W")

	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			mk(root, { Name = "HescoWall", Size = Vector3.new(12, 4.4, 4.4), CFrame = CFrame.new(cx + sx * 36, y0 + 2.2, cz + sz * 36) * CFrame.Angles(0, math.rad(sx * sz * 45), 0), Material = Enum.Material.Sand, Color = Color3.fromRGB(134, 120, 94) })
			addLamp(root, cx + sx * 48, y0, cz + sz * 48, Color3.fromRGB(255, 224, 162))
		end
	end
end

---------------------------------------------------------------------------
-- 4. FOREST — KEGARE MIST WOODS (Hills, Pine Forest, Creek & Bridges)
---------------------------------------------------------------------------
local function buildForest(root, cx, y0, cz)
	-- Shallow mist-lit central stream cutting W -> E across the clearing
	mk(root, { Name = "CreekWater", Size = Vector3.new(274, 0.25, 18), CFrame = CFrame.new(cx, y0 + 0.14, cz), Material = Enum.Material.Glass, Color = Color3.fromRGB(48, 86, 98), Transparency = 0.25, CanCollide = false })
	-- Twin arched red-wood Shrine Bridges crossing the stream!
	for _, bx in ipairs({ cx - 44, cx + 44 }) do
		mk(root, { Name = "BridgeDeck", Size = Vector3.new(12, 0.8, 24), CFrame = CFrame.new(bx, y0 + 1.8, cz), Material = Enum.Material.WoodPlanks, Color = Color3.fromRGB(92, 62, 44) })
		addRamp(root, Vector3.new(bx, y0 + 0.2, cz - 18), Vector3.new(bx, y0 + 2.1, cz - 11.5), 12, Enum.Material.WoodPlanks, Color3.fromRGB(86, 58, 42))
		addRamp(root, Vector3.new(bx, y0 + 0.2, cz + 18), Vector3.new(bx, y0 + 2.1, cz + 11.5), 12, Enum.Material.WoodPlanks, Color3.fromRGB(86, 58, 42))
		for _, sx in ipairs({ -5.6, 5.6 }) do
			mk(root, { Name = "BridgeRail", Size = Vector3.new(0.5, 2.8, 24), CFrame = CFrame.new(bx + sx, y0 + 3.4, cz), Material = Enum.Material.Wood, Color = Color3.fromRGB(142, 28, 22) })
		end
	end

	-- 4 Elevated Grassy Hill Plateaus (walkable slopes for elevation fights!)
	local hills = {
		{ -66, -62, 52, 44, 5.0 },
		{  66, -62, 52, 44, 5.0 },
		{ -66,  62, 52, 44, 5.5 },
		{  66,  62, 52, 44, 5.5 },
	}
	for _, h in ipairs(hills) do
		local hx, hz, hw, hd, hh = cx + h[1], cz + h[2], h[3], h[4], h[5]
		mk(root, { Name = "HillPlateau", Size = Vector3.new(hw, hh, hd), CFrame = CFrame.new(hx, y0 + hh * 0.5, hz), Material = Enum.Material.LeafyGrass, Color = Color3.fromRGB(58, 76, 46) })
		local dirZ = h[2] < 0 and 1 or -1
		addRamp(root, Vector3.new(hx, y0 + 0.2, hz + dirZ * (hd * 0.5 + 14)), Vector3.new(hx, y0 + hh + 0.1, hz + dirZ * (hd * 0.5)), 16, Enum.Material.Ground, Color3.fromRGB(76, 66, 52))
	end

	-- Central Ranger Lookout Tower overlooking the creek
	addTower(root, cx, y0, cz - 34, 13, Enum.Material.WoodPlanks, Color3.fromRGB(72, 52, 36), Color3.fromRGB(86, 62, 42), "S")

	-- 30 Stylized Layered Pine Trees (deterministic golden-angle placement, clear of spawns & bridges!)
	local rng = Random.new(7007)
	for i = 1, 30 do
		local ang = i * 2.39996
		local rad = 26 + math.sqrt(i / 30) * 96
		local tx = cx + math.cos(ang) * rad
		local tz = cz + math.sin(ang) * rad
		if math.abs(tz - cz) > 14 and (math.abs(tx - cx) > 16 or math.abs(tz - (cz - 34)) > 20) then
			local baseH = y0
			for _, h in ipairs(hills) do
				if math.abs(tx - (cx + h[1])) < h[3] * 0.48 and math.abs(tz - (cz + h[2])) < h[4] * 0.48 then
					baseH = y0 + h[5]
				end
			end
			local th = rng:NextNumber(16, 26)
			mk(root, { Name = "PineTrunk", Size = Vector3.new(2.2, th, 2.2), CFrame = CFrame.new(tx, baseH + th * 0.5, tz), Material = Enum.Material.Wood, Color = Color3.fromRGB(68, 48, 34) })
			for tier = 1, 3 do
				local cw = (12 - tier * 2.6)
				mk(root, {
					Name = "PineFoliage",
					Size = Vector3.new(cw, 4.5, cw),
					CFrame = CFrame.new(tx, baseH + th * 0.55 + tier * 3.8, tz) * CFrame.Angles(0, math.rad(tier * 28), 0),
					Material = Enum.Material.Grass,
					Color = Color3.fromRGB(38 + tier * 5, 58 + tier * 6, 36),
					CanCollide = false,
				})
			end
		end
	end

	-- Mossy Granite Boulder Cover Clusters + Glowing Shrine Lanterns
	for i = 1, 14 do
		local ang = i * 1.618 * math.pi
		local rad = 22 + (i % 5) * 18
		local rx, rz = cx + math.cos(ang) * rad, cz + math.sin(ang) * rad
		if math.abs(rz - cz) > 12 then
			local sz = 5 + (i % 4) * 2
			mk(root, { Name = "MossBoulder", Size = Vector3.new(sz, sz * 0.72, sz * 0.88), CFrame = CFrame.new(rx, y0 + sz * 0.34, rz) * CFrame.Angles(0, math.rad(i * 37), 0), Material = Enum.Material.Rock, Color = Color3.fromRGB(78, 80, 74) })
		end
	end
	for _, sx in ipairs({ -44, 0, 44 }) do
		addLamp(root, cx + sx, y0, cz - 14, Color3.fromRGB(255, 194, 114))
		addLamp(root, cx + sx, y0, cz + 14, Color3.fromRGB(255, 194, 114))
	end
end

---------------------------------------------------------------------------
-- 5. COMPOUND — 007 PROVING COMPLEX (GoldenEye / Perfect Dark Multi-Level!)
---------------------------------------------------------------------------
local function buildCompound(root, cx, y0, cz)
	local CAT_Y = y0 + 12.0
	local catMat, catCol = Enum.Material.Metal, Color3.fromRGB(64, 68, 74)
	local wallCol = Color3.fromRGB(82, 86, 92)

	-- Interconnected Square Upper Catwalk Ring (120x120 outer, 14-stud wide walkways!)
	mk(root, { Name = "CatwalkN", Size = Vector3.new(134, 1.2, 14), CFrame = CFrame.new(cx, CAT_Y, cz + 60), Material = catMat, Color = catCol })
	mk(root, { Name = "CatwalkS", Size = Vector3.new(134, 1.2, 14), CFrame = CFrame.new(cx, CAT_Y, cz - 60), Material = catMat, Color = catCol })
	mk(root, { Name = "CatwalkW", Size = Vector3.new(14, 1.2, 106), CFrame = CFrame.new(cx - 60, CAT_Y, cz), Material = catMat, Color = catCol })
	mk(root, { Name = "CatwalkE", Size = Vector3.new(14, 1.2, 106), CFrame = CFrame.new(cx + 60, CAT_Y, cz), Material = catMat, Color = catCol })

	-- 4 Wide Tactical Ramps connecting Ground Floor <-> Upper Catwalk Ring!
	addRamp(root, Vector3.new(cx - 32, y0 + 0.2, cz - 60), Vector3.new(cx - 8, CAT_Y + 0.5, cz - 60), 10, Enum.Material.DiamondPlate, Color3.fromRGB(76, 80, 86))
	addRamp(root, Vector3.new(cx + 32, y0 + 0.2, cz + 60), Vector3.new(cx + 8, CAT_Y + 0.5, cz + 60), 10, Enum.Material.DiamondPlate, Color3.fromRGB(76, 80, 86))
	addRamp(root, Vector3.new(cx - 60, y0 + 0.2, cz + 32), Vector3.new(cx - 60, CAT_Y + 0.5, cz + 8), 10, Enum.Material.DiamondPlate, Color3.fromRGB(76, 80, 86))
	addRamp(root, Vector3.new(cx + 60, y0 + 0.2, cz - 32), Vector3.new(cx + 60, CAT_Y + 0.5, cz - 8), 10, Enum.Material.DiamondPlate, Color3.fromRGB(76, 80, 86))

	-- Central Raised Cross-Bridge connecting W <-> E catwalks right over the center pit!
	mk(root, { Name = "CenterBridge", Size = Vector3.new(106, 1.2, 12), CFrame = CFrame.new(cx, CAT_Y, cz), Material = catMat, Color = Color3.fromRGB(72, 76, 84) })
	-- Waist-high amber-trimmed tactical chest cover on upper catwalk corners
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			mk(root, { Name = "CatSupport", Size = Vector3.new(4, 12, 4), CFrame = CFrame.new(cx + sx * 60, y0 + 6, cz + sz * 60), Material = Enum.Material.Concrete, Color = wallCol })
			mk(root, { Name = "UpperCover", Size = Vector3.new(10, 3.4, 1.4), CFrame = CFrame.new(cx + sx * 54, CAT_Y + 2.3, cz + sz * 53), Material = Enum.Material.Metal, Color = Color3.fromRGB(54, 58, 64) })
			-- Tactical Ground Flank Rooms / Baffle Walls
			mk(root, { Name = "BaffleWallA", Size = Vector3.new(26, 9, 2.2), CFrame = CFrame.new(cx + sx * 86, y0 + 4.5, cz + sz * 44), Material = Enum.Material.Concrete, Color = wallCol })
			mk(root, { Name = "BaffleWallB", Size = Vector3.new(2.2, 9, 26), CFrame = CFrame.new(cx + sx * 44, y0 + 4.5, cz + sz * 86), Material = Enum.Material.Concrete, Color = wallCol })
			-- Central Pit Cover Pillars
			mk(root, { Name = "PitPillar", Size = Vector3.new(5.5, 11.4, 5.5), CFrame = CFrame.new(cx + sx * 24, y0 + 5.7, cz + sz * 24), Material = Enum.Material.Concrete, Color = Color3.fromRGB(72, 74, 78) })
			-- Subtle architectural accent beam along catwalk underside (no generated PointLight)
			mk(root, { Name = "CatwalkBeam", Size = Vector3.new(18, 0.5, 0.5), CFrame = CFrame.new(cx + sx * 30, CAT_Y - 0.8, cz + sz * 54), Material = Enum.Material.Metal, Color = Color3.fromRGB(142, 116, 62), CanCollide = false })
		end
	end
	-- Center pit low diamond cover
	for _, ang in ipairs({ 0, 90, 180, 270 }) do
		local cf = CFrame.new(cx, y0, cz) * CFrame.Angles(0, math.rad(ang), 0)
		mk(root, { Name = "PitCover", Size = Vector3.new(10, 3.6, 1.8), CFrame = cf * CFrame.new(0, 1.8, 13), Material = Enum.Material.Metal, Color = Color3.fromRGB(60, 64, 70) })
	end
end

local BUILDERS = {
	SHRINE   = buildShrine,
	STREETS  = buildStreets,
	OUTPOST  = buildOutpost,
	FOREST   = buildForest,
	COMPOUND = buildCompound,
}

function M.apply(arena, presetId)
	local id = BUILDERS[presetId] and presetId or "SHRINE"
	local meta = M.META[id]
	local active = arena:FindFirstChild("TerrainActive")
	if not active then
		active = Instance.new("Folder")
		active.Name = "TerrainActive"
		active.Parent = arena
	end
	active:ClearAllChildren()

	local shell = arena:FindFirstChild("SimShell")
	local floor = shell and shell:FindFirstChild("SimBaseFloor")
	local cx, y0, cz = 480, 10.0, 134
	if floor then
		cx, y0, cz = floor.Position.X, floor.Position.Y + floor.Size.Y * 0.5, floor.Position.Z
		floor.Material = meta.floorMat
		floor.Color = meta.floorCol
	end

	-- Build detached container first, then parent in one clean swap
	local pack = Instance.new("Model")
	pack.Name = "Map_" .. id
	BUILDERS[id](pack, cx, y0, cz)
	pack.Parent = active
	arena:SetAttribute("ActiveTerrain", id)
	return id, meta
end

return M
