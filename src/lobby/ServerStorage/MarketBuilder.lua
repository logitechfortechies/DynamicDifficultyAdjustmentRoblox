--!nocheck
-- MarketBuilder: the Sanctuary market street 夜見川横丁 (Yomikawa Yokocho), on the paved
-- plain south-east of the garden. Holds the hangout shops, the sparring ring and the
-- shooting range (moved out of the garden in Nov 2026).
--   local MB = require(game.ServerStorage.MarketBuilder:Clone())
--   MB.ground()   -- clears terrain, lays the paving and the street, district walls
--   MB.stairs()   -- the garden's back stairs over the boulders, and the south-wall gap
--   MB.shops()    -- Infill recipes (konbini, shop row, pharmacy) placed on the street
--   MB.dressing() -- seats, stalls, lamps, signs, MapKit props
--   MB.build()    -- all of the above
local M = {}

M.X0, M.X1, M.Z0, M.Z1 = -15, 142, 45, 152 -- district bounds (the garden cliff is north, z > 152)
M.G = 2.2                                  -- street level: top of the paving
M.STREET_Z0, M.STREET_Z1 = 92, 106         -- the lane itself (east-west)
M.STAIR_X = -5                             -- the back stairs run down the garden's south-east corner
M.STAIR_TOP_Z, M.DECK_Z0, M.DECK_Z1, M.STAIR_FOOT_Z = 236, 206, 156, 128
M.DECK_Y = 21

local rgb = Color3.fromRGB
local C = {
	paving = rgb(128, 124, 116), lane = rgb(52, 52, 56), kerb = rgb(170, 166, 156), line = rgb(210, 206, 196),
	wood = rgb(118, 84, 56), darkwood = rgb(72, 52, 38), lacquer = rgb(178, 34, 34), black = rgb(24, 22, 22),
	paper = rgb(246, 228, 196), stone = rgb(150, 146, 136),
}
local OSWALD = "rbxasset://fonts/families/Oswald.json"
local JP = "rbxasset://fonts/families/RobotoCondensed.json"

local function part(parent, name, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	for k, v in pairs(props) do p[k] = v end
	p.Parent = parent
	return p
end
M.part = part

local function beam(parent, name, a, b, w, h, col, mat)
	local len = (b - a).Magnitude
	return part(parent, name, { Size = Vector3.new(w, h, len), CFrame = CFrame.lookAt((a + b) / 2, b), Color = col, Material = mat or Enum.Material.Wood })
end
M.beam = beam

function M.root()
	local lobby = workspace:WaitForChild("Lobby")
	local m = lobby:FindFirstChild("Market")
	if not m then m = Instance.new("Folder"); m.Name = "Market"; m.Parent = lobby end
	return m
end

local function fresh(name)
	local root = M.root()
	local old = root:FindFirstChild(name)
	if old then old:Destroy() end
	local f = Instance.new("Model"); f.Name = name; f.Parent = root
	return f
end
M.fresh = fresh

-- a sign board with text on its front (-Z of cf by default)
function M.sign(parent, name, cf, size, lines, o)
	o = o or {}
	local p = part(parent, name, { Size = size, CFrame = cf, Color = o.bg or C.black, Material = o.mat or Enum.Material.Wood })
	local g = Instance.new("SurfaceGui")
	g.Face = o.face or Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 40
	g.LightInfluence = o.glow and 0 or 1
	g.Parent = p
	local list = Instance.new("UIListLayout"); list.VerticalAlignment = Enum.VerticalAlignment.Center; list.HorizontalAlignment = Enum.HorizontalAlignment.Center; list.Parent = g
	for i, l in ipairs(lines) do
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.new(1, -20, l.h or (1 / #lines), 0)
		t.Text = l.text
		t.TextScaled = true
		t.FontFace = Font.new(l.jp and JP or OSWALD, Enum.FontWeight.Bold)
		t.TextColor3 = l.col or C.paper
		t.LayoutOrder = i
		t.Parent = g
	end
	return p
end

function M.lamp(parent, pos, h, col)
	local pole = part(parent, "LampPost", { Size = Vector3.new(0.5, h, 0.5), CFrame = CFrame.new(pos + Vector3.new(0, h / 2, 0)), Color = C.black, Material = Enum.Material.Metal })
	local head = part(parent, "LampHead", { Size = Vector3.new(1.4, 1.8, 1.4), CFrame = CFrame.new(pos + Vector3.new(0, h + 0.9, 0)), Color = col or C.paper, Material = Enum.Material.Neon, CanCollide = false })
	local L = Instance.new("PointLight"); L.Range = 22; L.Brightness = 1.6; L.Color = rgb(255, 214, 160); L.Shadows = false; L.Parent = head
	return pole, head
end

-- ===== ground: terrain cleared above the street, paving, lane, kerbs, district walls =====
function M.ground()
	local X0, X1, Z0, Z1, G = M.X0, M.X1, M.Z0, M.Z1, M.G
	local f = fresh("Ground")
	local cx, cz, w, d = (X0 + X1) / 2, (Z0 + Z1) / 2, X1 - X0, Z1 - Z0
	workspace.Terrain:FillBlock(CFrame.new(cx, G - 1.2 + 25, cz), Vector3.new(w + 8, 50, d), Enum.Material.Air)
	part(f, "Paving", { Size = Vector3.new(w, 2, d), CFrame = CFrame.new(cx, G - 1, cz), Color = C.paving, Material = Enum.Material.Pavement })
	local lz = (M.STREET_Z0 + M.STREET_Z1) / 2
	part(f, "Lane", { Size = Vector3.new(w, 0.1, M.STREET_Z1 - M.STREET_Z0), CFrame = CFrame.new(cx, G + 0.03, lz), Color = C.lane, Material = Enum.Material.Asphalt, CanCollide = false })
	for _, z in ipairs({ M.STREET_Z0 + 0.6, M.STREET_Z1 - 0.6 }) do
		part(f, "EdgeLine", { Size = Vector3.new(w, 0.12, 0.25), CFrame = CFrame.new(cx, G + 0.05, z), Color = C.line, Material = Enum.Material.SmoothPlastic, CanCollide = false })
	end
	-- a low kerb round the edge of the paving so the drop beyond reads as an edge
	for _, s in ipairs({ { cx, Z0 + 0.5, w, 1 }, { X0 + 0.5, cz, 1, d }, { X1 - 0.5, cz, 1, d } }) do
		part(f, "Kerb", { Size = Vector3.new(s[3], 0.8, s[4]), CFrame = CFrame.new(s[1], G + 0.4, s[2]), Color = C.kerb, Material = Enum.Material.Concrete })
	end
	-- invisible district walls (the stair corridor is the only way up to the garden)
	local B = workspace.Lobby.Boundary
	for _, n in ipairs({ "MarketN1", "MarketN2", "MarketE", "MarketS", "MarketW", "StairWallW", "StairWallE" }) do
		local o = B:FindFirstChild(n); if o then o:Destroy() end
	end
	local function wall(n, a, b)
		local mid = (a + b) / 2
		local size = Vector3.new(math.max(1.1, math.abs(b.X - a.X)), 44, math.max(1.1, math.abs(b.Z - a.Z)))
		part(B, n, { Size = size, CFrame = CFrame.new(mid.X, 16.5, mid.Z), Transparency = 1, CanQuery = false, CanTouch = false })
	end
	local sx = M.STAIR_X
	wall("MarketN1", Vector3.new(X0, 0, Z1 + 1), Vector3.new(sx - 4, 0, Z1 + 1))
	wall("MarketN2", Vector3.new(sx + 4, 0, Z1 + 1), Vector3.new(X1, 0, Z1 + 1))
	wall("MarketE", Vector3.new(X1 + 0.5, 0, Z0), Vector3.new(X1 + 0.5, 0, Z1 + 1))
	wall("MarketS", Vector3.new(X0, 0, Z0 - 0.5), Vector3.new(X1, 0, Z0 - 0.5))
	wall("MarketW", Vector3.new(X0 - 0.5, 0, Z0), Vector3.new(X0 - 0.5, 0, Z1 + 1))
	wall("StairWallW", Vector3.new(sx - 4, 0, Z1 + 1), Vector3.new(sx - 4, 0, M.STAIR_TOP_Z - 6))
	wall("StairWallE", Vector3.new(sx + 4, 0, Z1 + 1), Vector3.new(sx + 4, 0, M.STAIR_TOP_Z - 6))
	return f
end

-- ===== the back stairs: lawn -> up over the moss boulders -> down into the market =====
function M.stairs()
	local f = fresh("BackStairs")
	local x, W = M.STAIR_X, 6
	local yTop, yLawn, yFoot = M.DECK_Y, 2.9, M.G
	local function flight(zA, yA, zB, yB, tag)
		-- zA -> zB along -Z, yA -> yB; each step is a solid timber block
		local n = math.ceil(math.abs(yB - yA) / 0.9)
		local run = (zA - zB) / n
		local rise = (yB - yA) / n
		for i = 1, n do
			local top = yA + rise * (rise > 0 and i or (i - 1))
			local z1 = zA - (i - 1) * run
			local z2 = zA - i * run
			local h = 2.4
			part(f, tag .. "Step" .. i, { Size = Vector3.new(W, h, math.abs(run) + 0.02), CFrame = CFrame.new(x, top - h / 2, (z1 + z2) / 2), Color = (i % 2 == 0) and C.wood or rgb(126, 90, 60), Material = Enum.Material.WoodPlanks })
		end
		-- handrails and their posts
		for _, side in ipairs({ -1, 1 }) do
			local rx = x + side * (W / 2 - 0.2)
			beam(f, tag .. "Rail", Vector3.new(rx, yA + 3.4, zA), Vector3.new(rx, yB + 3.4, zB), 0.35, 0.35, C.lacquer, Enum.Material.Wood)
			for k = 0, 4 do
				local t = k / 4
				local pz, py = zA + (zB - zA) * t, yA + (yB - yA) * t
				part(f, tag .. "Baluster", { Size = Vector3.new(0.35, 3.4, 0.35), CFrame = CFrame.new(rx, py + 1.7, pz), Color = C.lacquer, Material = Enum.Material.Wood })
			end
		end
	end
	flight(M.STAIR_TOP_Z, yLawn, M.DECK_Z0, yTop, "Up")
	-- the footbridge over the boulders
	local dz = (M.DECK_Z0 + M.DECK_Z1) / 2
	local dl = M.DECK_Z0 - M.DECK_Z1
	part(f, "Deck", { Size = Vector3.new(W + 1, 1, dl), CFrame = CFrame.new(x, yTop - 0.5, dz), Color = C.wood, Material = Enum.Material.WoodPlanks })
	for _, side in ipairs({ -1, 1 }) do
		local rx = x + side * (W / 2 + 0.3)
		part(f, "DeckRail", { Size = Vector3.new(0.4, 0.4, dl), CFrame = CFrame.new(rx, yTop + 3.4, dz), Color = C.lacquer, Material = Enum.Material.Wood })
		for z = M.DECK_Z1, M.DECK_Z0, 10 do
			part(f, "DeckPost", { Size = Vector3.new(0.5, 3.6, 0.5), CFrame = CFrame.new(rx, yTop + 1.6, z), Color = C.lacquer, Material = Enum.Material.Wood })
			-- timber legs down onto the rocks
			part(f, "DeckLeg", { Size = Vector3.new(0.8, 12, 0.8), CFrame = CFrame.new(rx, yTop - 6.5, z), Color = C.darkwood, Material = Enum.Material.Wood })
		end
	end
	-- paper lanterns along the bridge
	for z = M.DECK_Z1 + 5, M.DECK_Z0 - 5, 15 do
		local lan = part(f, "Lantern", { Shape = Enum.PartType.Ball, Size = Vector3.new(1.4, 1.8, 1.4), CFrame = CFrame.new(x + W / 2 + 0.3, yTop + 4.6, z), Color = rgb(235, 90, 60), Material = Enum.Material.Neon, CanCollide = false })
		local L = Instance.new("PointLight"); L.Range = 14; L.Brightness = 1.2; L.Color = rgb(255, 170, 120); L.Parent = lan
	end
	flight(M.DECK_Z1, yTop, M.STAIR_FOOT_Z, yFoot, "Down")
	-- a small vermilion torii at each end
	local function torii(z, y)
		for _, side in ipairs({ -1, 1 }) do
			part(f, "ToriiPillar", { Shape = Enum.PartType.Cylinder, Size = Vector3.new(9, 0.9, 0.9), CFrame = CFrame.new(x + side * 3.8, y + 4.5, z) * CFrame.Angles(0, 0, math.rad(90)), Color = C.lacquer, Material = Enum.Material.SmoothPlastic })
		end
		part(f, "ToriiKasagi", { Size = Vector3.new(10.5, 0.8, 1.1), CFrame = CFrame.new(x, y + 9.3, z), Color = C.black, Material = Enum.Material.SmoothPlastic })
		part(f, "ToriiNuki", { Size = Vector3.new(9, 0.5, 0.6), CFrame = CFrame.new(x, y + 7.8, z), Color = C.lacquer, Material = Enum.Material.SmoothPlastic })
	end
	torii(M.STAIR_TOP_Z + 2, yLawn)
	torii(M.STAIR_FOOT_Z - 3, yFoot)
	-- signs at both ends
	M.sign(f, "GardenSign", CFrame.new(x + 6.2, yLawn + 4, M.STAIR_TOP_Z + 3) * CFrame.Angles(0, math.rad(-35), 0), Vector3.new(4.6, 3.4, 0.3), {
		{ text = "夜見川横丁", jp = true, h = 0.42 },
		{ text = "MARKET · RANGE · RING", h = 0.3, col = rgb(240, 200, 120) },
		{ text = "↓ DOWN THE BACK STAIRS", h = 0.24 },
	}, { face = Enum.NormalId.Back })
	part(f, "GardenSignPost", { Size = Vector3.new(0.4, 4, 0.4), CFrame = CFrame.new(x + 6.2, yLawn + 0.6, M.STAIR_TOP_Z + 3), Color = C.darkwood, Material = Enum.Material.Wood })
	-- open the garden's south wall where the stairs cross it
	local south = workspace.Lobby.Boundary:FindFirstChild("South")
	if south and not south:GetAttribute("MovedFrom") then
		south:SetAttribute("MovedFrom", tostring(south.Size) .. " @ " .. tostring(south.Position))
		south:SetAttribute("MovedWhy", "Nov 2026: opened x > -9 for the back stairs down to the market")
		local west = south.Position.X - south.Size.X / 2
		local east = x - 4
		south.Size = Vector3.new(east - west, south.Size.Y, south.Size.Z)
		south.Position = Vector3.new((west + east) / 2, south.Position.Y, south.Position.Z)
	end
	return f
end

-- ===== kit props: clone a MapKit / Lobby model and stand it on the paving =====
local function kit(path)
	-- our own props first (ServerStorage.OwnKit, Nov 21 2026); MapKit (Toolbox) is the fallback
	local okKit, OwnKit = pcall(function() return require(game.ServerStorage:WaitForChild("OwnKit", 2)) end)
	if okKit and type(OwnKit) == "table" and OwnKit.resolve then
		local own = OwnKit.resolve(path)
		if own then return own end
	end
	local node = game.ServerStorage.MapKit
	for seg in path:gmatch("[^/]+") do node = node and node:FindFirstChild(seg) end
	return node
end
function M.place(parent, src, pos, yaw, o)
	o = o or {}
	if type(src) == "string" then src = kit(src) end
	if not src then return nil end
	local m = src:Clone()
	if m:IsA("BasePart") then local w = Instance.new("Model"); w.Name = m.Name; m.Parent = w; m = w end
	if o.scale then m:ScaleTo(o.scale) end
	for _, d in ipairs(m:GetDescendants()) do if d:IsA("BasePart") then d.Anchored = true end end
	m.Parent = parent
	-- rotate first, then sit the bounding box on the ground at pos
	m:PivotTo(CFrame.new(m:GetPivot().Position) * CFrame.Angles(0, math.rad(yaw or 0), 0))
	local cf, size = m:GetBoundingBox()
	local ground = o.y or M.G
	m:PivotTo(m:GetPivot() + (Vector3.new(pos.X, ground + size.Y / 2, pos.Z) - cf.Position))
	if o.name then m.Name = o.name end
	return m
end

local function seat(parent, pos, yaw, size)
	local s = Instance.new("Seat")
	s.Name = "Seat"
	s.Anchored = true
	s.Size = size or Vector3.new(1.6, 0.5, 1.6)
	s.CFrame = CFrame.new(pos) * CFrame.Angles(0, math.rad(yaw or 0), 0)
	s.Color = C.darkwood
	s.Material = Enum.Material.Wood
	s.TopSurface, s.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	s.Parent = parent
	return s
end
M.seat = seat

-- ===== dressing: gate, lamps, lanterns, yatai, mess tables, shops, T-walls, props =====
function M.dressing()
	local G = M.G
	local f = fresh("Dressing")
	local z0, z1 = M.STREET_Z0, M.STREET_Z1

	-- gate over the lane where the arrival plaza meets it
	local gx = 14
	for _, z in ipairs({ z0 - 1, z1 + 1 }) do
		part(f, "GatePost", { Size = Vector3.new(0.9, 14, 0.9), CFrame = CFrame.new(gx, G + 7, z), Color = C.black, Material = Enum.Material.Metal })
	end
	M.sign(f, "GateSign", CFrame.new(gx, G + 13.2, (z0 + z1) / 2) * CFrame.Angles(0, math.rad(90), 0), Vector3.new(z1 - z0 + 3, 3.4, 0.5), {
		{ text = "夜見川横丁", jp = true, h = 0.55, col = rgb(255, 214, 140) },
		{ text = "YOMIKAWA YOKOCHŌ  ·  SANCTUARY MARKET", h = 0.35 },
	}, { glow = true, face = Enum.NormalId.Front })
	M.sign(f, "GateSignBack", CFrame.new(gx + 0.5, G + 13.2, (z0 + z1) / 2) * CFrame.Angles(0, math.rad(-90), 0), Vector3.new(z1 - z0 + 3, 3.4, 0.2), {
		{ text = "← GARDEN  ·  BACK STAIRS", h = 0.5 },
	}, { glow = true })

	-- street lamps both sides, staggered
	for x = -5, 135, 20 do
		M.lamp(f, Vector3.new(x, G, z0 - 1.5), 10)
		M.lamp(f, Vector3.new(x + 10, G, z1 + 1.5), 10)
	end
	-- paper lanterns strung across the lane
	-- (none east of x 85: the Campaign convoy waits and drives off there)
	for _, x in ipairs({ 22, 47, 72 }) do
		beam(f, "LanternWire", Vector3.new(x, G + 11, z0 - 1.5), Vector3.new(x, G + 11, z1 + 1.5), 0.12, 0.12, C.black, Enum.Material.Metal)
		for k = 1, 5 do
			local z = z0 - 1.5 + k * (z1 - z0 + 3) / 6
			local lan = part(f, "Chochin", { Shape = Enum.PartType.Ball, Size = Vector3.new(1.3, 1.7, 1.3), CFrame = CFrame.new(x, G + 10.1, z), Color = (k % 2 == 0) and rgb(240, 236, 220) or rgb(225, 60, 45), Material = Enum.Material.Neon, CanCollide = false, CanQuery = false })
			if k == 3 then local L = Instance.new("PointLight"); L.Range = 16; L.Brightness = 1; L.Color = rgb(255, 180, 130); L.Parent = lan end
		end
	end

	-- yatai noodle cart on the arrival plaza, four stools
	local yt = Instance.new("Model"); yt.Name = "Yatai"; yt.Parent = f
	local cx, cz = 6, 141
	part(yt, "CartBody", { Size = Vector3.new(8, 3, 3), CFrame = CFrame.new(cx, G + 1.9, cz), Color = rgb(96, 64, 40), Material = Enum.Material.WoodPlanks })
	part(yt, "Counter", { Size = Vector3.new(8.6, 0.3, 1.4), CFrame = CFrame.new(cx, G + 3.5, cz - 2), Color = rgb(150, 110, 70), Material = Enum.Material.Wood })
	for _, dx in ipairs({ -4, 4 }) do for _, dz in ipairs({ -1.3, 1.3 }) do
		part(yt, "RoofPost", { Size = Vector3.new(0.3, 4.4, 0.3), CFrame = CFrame.new(cx + dx, G + 5.6, cz + dz), Color = C.darkwood, Material = Enum.Material.Wood })
	end end
	part(yt, "Roof", { Size = Vector3.new(9.6, 0.4, 4.6), CFrame = CFrame.new(cx, G + 8, cz) * CFrame.Angles(math.rad(-8), 0, 0), Color = rgb(70, 46, 30), Material = Enum.Material.WoodPlanks })
	local noren = part(yt, "Noren", { Size = Vector3.new(8.4, 1.5, 0.1), CFrame = CFrame.new(cx, G + 6.9, cz - 2.2), Color = rgb(150, 28, 28), Material = Enum.Material.Fabric, CanCollide = false })
	local ng = Instance.new("SurfaceGui"); ng.Face = Enum.NormalId.Front; ng.PixelsPerStud = 40; ng.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; ng.Parent = noren
	local nt = Instance.new("TextLabel"); nt.Size = UDim2.fromScale(1, 1); nt.BackgroundTransparency = 1; nt.Text = "らーめん · おでん"; nt.TextScaled = true; nt.TextColor3 = C.paper; nt.FontFace = Font.new(JP, Enum.FontWeight.Bold); nt.Parent = ng
	local lan = part(yt, "Lantern", { Shape = Enum.PartType.Ball, Size = Vector3.new(1.4, 1.9, 1.4), CFrame = CFrame.new(cx + 4.4, G + 6.2, cz - 2.4), Color = rgb(225, 60, 45), Material = Enum.Material.Neon, CanCollide = false })
	local L = Instance.new("PointLight"); L.Range = 14; L.Brightness = 1.4; L.Color = rgb(255, 170, 120); L.Parent = lan
	for i = 0, 3 do
		local sx = cx - 3 + i * 2
		part(yt, "StoolLeg", { Size = Vector3.new(0.4, 1.6, 0.4), CFrame = CFrame.new(sx, G + 0.8, cz - 3.6), Color = C.black, Material = Enum.Material.Metal })
		seat(yt, Vector3.new(sx, G + 1.8, cz - 3.6), 180, Vector3.new(1.4, 0.4, 1.4))
	end

	-- SDF mess tables in the konbini forecourt, under a camo canopy
	local mess = Instance.new("Model"); mess.Name = "MessArea"; mess.Parent = f
	for i, tx in ipairs({ 100, 108 }) do
		for _, tz in ipairs({ 111.5, 117.5 }) do
			part(mess, "Table", { Size = Vector3.new(3, 0.3, 6), CFrame = CFrame.new(tx, G + 3, tz), Color = rgb(96, 100, 74), Material = Enum.Material.Wood })
			part(mess, "TableLeg", { Size = Vector3.new(0.4, 2.8, 5), CFrame = CFrame.new(tx, G + 1.4, tz), Color = rgb(60, 62, 50), Material = Enum.Material.Metal })
			for _, side in ipairs({ -1, 1 }) do
				part(mess, "Bench", { Size = Vector3.new(1.2, 0.3, 6), CFrame = CFrame.new(tx + side * 2.4, G + 1.7, tz), Color = rgb(96, 100, 74), Material = Enum.Material.Wood })
				for _, dz in ipairs({ -1.5, 1.5 }) do seat(mess, Vector3.new(tx + side * 2.4, G + 2.0, tz + dz), side > 0 and 90 or -90, Vector3.new(1.2, 0.3, 1.4)).Transparency = 1 end
			end
		end
	end
	for _, px in ipairs({ 96, 112 }) do for _, pz in ipairs({ 108.5, 120.5 }) do
		part(mess, "CanopyPole", { Size = Vector3.new(0.4, 8, 0.4), CFrame = CFrame.new(px, G + 4, pz), Color = rgb(60, 62, 50), Material = Enum.Material.Metal })
	end end
	part(mess, "Canopy", { Size = Vector3.new(17, 0.2, 13), CFrame = CFrame.new(104, G + 8.1, 114.5), Color = rgb(84, 92, 62), Material = Enum.Material.Fabric })
	M.place(mess, "CamoNet", Vector3.new(104, 0, 114.5), 90, { y = G + 8.2, scale = 1.4 })

	-- working shops: two konbini vending machines and the market armourer's bench
	local vmSrc = workspace.Lobby:FindFirstChild("VendingMachine")
	local CS = game:GetService("CollectionService")
	if vmSrc then
		for i, x in ipairs({ 80, 83.2 }) do
			local vm = M.place(f, vmSrc, Vector3.new(x, 0, 120.4), 0, { name = "KonbiniMachine" .. i })
			vm:SetAttribute("ShopName", "Hoshi Mart")
			CS:AddTag(vm, "ShopMachine")
		end
	end
	local benchSrc = workspace.Lobby:FindFirstChild("Workbench")
	if benchSrc then
		local b = M.place(f, benchSrc, Vector3.new(124, 0, 108.6), 0, { name = "ArmourerBench" })
		b:SetAttribute("ShopName", "SDF Armourer")
		CS:AddTag(b, "GunsmithBench")
		M.sign(f, "ArmourerSign", CFrame.new(124, G + 7.5, 110.2), Vector3.new(7, 1.6, 0.3), {
			{ text = "武器整備  ARMOURER", h = 1 },
		}, { glow = true, bg = rgb(52, 58, 40) })
		for _, sx in ipairs({ 120.5, 127.5 }) do part(f, "ArmourerPost", { Size = Vector3.new(0.4, 7, 0.4), CFrame = CFrame.new(sx, G + 3.5, 110.2), Color = rgb(60, 62, 50), Material = Enum.Material.Metal }) end
	end
	-- (the east end of the lane is the Campaign convoy's: QueuePadBuilder "CampaignConvoy")

	-- T-walls along the open east and south edges
	for z = 48, 150, 5.2 do
		-- checkpoint gap where the lane leaves the market (the convoy drives out here)
		if z < z0 - 2 or z > z1 + 2 then M.place(f, "TWall", Vector3.new(140.6, 0, z), 90) end
	end
	for _, z in ipairs({ z0 - 2.6, z1 + 2.6 }) do
		M.place(f, "Hesco", Vector3.new(139, 0, z), 0)
	end
	for x = -12, 140, 5.2 do M.place(f, "TWall", Vector3.new(x, 0, 46.8), 0) end
	-- bollards across the lane's west end, hesco at the corners
	for z = z0 + 1.5, z1 - 1.5, 2.5 do M.place(f, "Bollard", Vector3.new(-13, 0, z), 0) end
	for _, p in ipairs({ { 137, 50 }, { 137, 148 }, { -11, 50 } }) do M.place(f, "Hesco", Vector3.new(p[1], 0, p[2]), 0) end
	-- clutter: barrels, pallets, crates by the range and shopfronts, potted plants by doors
	for _, p in ipairs({ { 17, 108 }, { 17.5, 110.5 }, { 73, 108 }, { 22, 89 }, { 25, 89.5 }, { 138, 120 } }) do M.place(f, "Barrel", Vector3.new(p[1], 0, p[2]), math.random(0, 359)) end
	for _, p in ipairs({ { 20, 112 }, { 136, 92 }, { 60, 89.5 } }) do M.place(f, "Pallet", Vector3.new(p[1], 0, p[2]), math.random(0, 359)) end
	for _, p in ipairs({ { 72, 112 }, { 112, 108 } }) do M.place(f, "Crate", Vector3.new(p[1], 0, p[2]), 90) end
	for _, x in ipairs({ 36, 48, 62, 74, 88, 100, 114, 126 }) do M.place(f, "Plant", Vector3.new(x, 0, 90.4), 0) end
	M.place(f, "Stepladder", Vector3.new(114.5, 0, 112), 0)

	-- notice board on the arrival plaza
	M.sign(f, "NoticeBoard", CFrame.new(-11, G + 4.2, 124) * CFrame.Angles(0, math.rad(-90), 0), Vector3.new(7, 4.6, 0.3), {
		{ text = "SANCTUARY MARKET", h = 0.22, col = rgb(255, 214, 140) },
		{ text = "★ HOSHI MART · supplies (vending)", h = 0.15 },
		{ text = "★ ARMOURER · tune weapons", h = 0.15 },
		{ text = "★ RANGE · draw a gun on the line", h = 0.15 },
		{ text = "★ RING · spar with an anomaly", h = 0.15 },
		{ text = "YATAI · MESS TENT · SIT AND TALK", h = 0.15, col = rgb(200, 196, 186) },
	}, { glow = true, bg = rgb(36, 30, 26), face = Enum.NormalId.Front })
	for _, dz in ipairs({ -3.3, 3.3 }) do part(f, "NoticePost", { Size = Vector3.new(0.4, 6.5, 0.4), CFrame = CFrame.new(-11, G + 3.25, 124 + dz), Color = C.darkwood, Material = Enum.Material.Wood }) end
	return f
end

function M.build()
	M.ground(); M.stairs(); M.dressing()
end

return M
