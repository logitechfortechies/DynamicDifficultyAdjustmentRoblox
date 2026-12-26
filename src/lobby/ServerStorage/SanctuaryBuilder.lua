--!nocheck
-- SanctuaryBuilder (ModuleScript, ServerStorage): lays out the high-poly sanctuary in the lobby garden
-- (plateau x -110..0, z 193..301) from the templates SanctuaryKit makes. Data-driven: tune LAYOUT and
-- rebuild. Everything goes into Workspace.Lobby.Sanctuary (rebuilt from scratch each run).
--   local B = require(game.ServerStorage.SanctuaryBuilder:Clone())
--   print(B.build())        -- place buildings + props, move the stash/bench/altar in, scatter foliage
--   print(B.check())        -- overlaps / water / out-of-bounds report
--
-- Front of every asset is -Z (yaw 0 faces south, toward the spawn and the convoys).
local ServerStorage = game:GetService("ServerStorage")

local B = {}

B.BOUNDS = { x0 = -108, x1 = -2, z0 = 194, z1 = 299 }
B.SEED = 1113

-- { asset, x, z, yawDeg, [dy] }  y snaps to the terrain under the footprint
-- Tuned in Studio Nov 17 against the real terrain: the koi pond is a diagonal basin (x -90..-52, z 212..244, its
-- north-east lobe reaches x -52 at z 240), so the main axis runs at x -48; the market stairs arrive at (-5, 238).
B.LAYOUT = {
	-- the south gate framing the view down to the convoys, in front of the spawn
	{ "Gate_Korean", -58, 199, 0 },
	{ "Lantern_Kasuga", -66, 202, 0 }, { "Lantern_Kasuga", -50, 202, 0 },
	-- fountain court south-east of the spawn plaza (vending machine moves to its south side)
	{ "Fountain", -38, 206, 0 },
	{ "Lantern_Oki", -30, 211, 20 }, { "Lantern_Oki", -30, 201, -20 },
	-- the main axis (x -48) north to the hall: lantern pair, red torii, komainu at the stair, dragon pillars
	{ "Lantern_Kasuga", -54, 226, 0 }, { "Lantern_Kasuga", -42, 226, 0 },
	{ "Torii_Red", -48, 247, 0 },
	{ "Dragon_Pillar", -63, 262, 0 }, { "Dragon_Pillar", -33, 262, 0 },
	{ "Komainu_A", -55, 257, 25 }, { "Komainu_Un", -41, 257, -25 },
	{ "Main_Hall", -48, 279, 0 },
	{ "Stone_Urn", -68.5, 268, 0 }, { "Stone_Urn", -27.5, 268, 0 },
	-- the pagoda on the north-west rise, facing the garden, with the overgrown stone torii on its path
	{ "Pagoda", -89, 283, -30 },
	{ "Torii_Stone", -78, 262, -60 },
	{ "Lantern_Yukimi", -96, 262, 15 }, { "Lantern_Oki", -102, 262, 0 },
	-- the koi pond: the bridge crosses its narrow neck (z 214) from the spawn plaza to the west bank
	{ "Bridge_Plank", -76, 214, 0, 0 },
	{ "Lantern_Yukimi", -92, 219, -30 }, { "Lantern_Yukimi", -88, 237, 40 },
	{ "Rock_A", -94.5, 226, 15 }, { "Rock_B", -80, 245, 60 }, { "Rock_B", -68, 207.5, 140 },
	-- the shrine house (stash + gunsmith) on the east side, door facing west onto the axis
	{ "Shrine_House", -21, 232, 90 },
	{ "Lantern_Oki", -41, 220, 0 }, { "Lantern_Oki", -41, 244, 0 },
	-- the small gabled shrine in the north-east corner, facing the garden, stepping stones up to it
	{ "Shrine_Gable", -14, 284, 40 },
	{ "Rock_Step", -13, 256, 0 }, { "Rock_Step", -15, 262, 30 }, { "Rock_Step", -17, 267, 70 }, { "Rock_Step", -19, 272, 10 },
	{ "Rock_C", -6, 262, 30 }, { "Rock_A", -104, 252, -40 }, { "Rock_C", -104, 216, 200 },
}

-- stone paths painted into the terrain (and kept clear of foliage)
B.PATH_MATERIAL = Enum.Material.Cobblestone
B.PATHS = {
	{ rect = { -64, 205, -44, 222 } }, -- spawn plaza (covers the spawn pad)
	{ line = { { -48, 222 }, { -48, 258 } }, w = 6 }, -- main axis to the hall stairs
	{ line = { { -48, 232 }, { -38, 232 } }, w = 5 }, -- shrine house door
	{ line = { { -5, 236 }, { -5, 251 }, { -48, 251 } }, w = 5 }, -- market stairs into the garden
	{ line = { { -87, 214 }, { -94, 214 }, { -94, 248 }, { -80, 259 }, { -78, 262 }, { -83, 270 } }, w = 5 }, -- west bank to the pagoda
	{ line = { { -51, 251 }, { -60, 251 }, { -74, 259 } }, w = 4 }, -- axis to the stone torii
}

-- functional pieces moved into the new buildings: { name, host asset, local x, local z }
B.MOVE = {
	{ "StashChest", "Shrine_House", 5, 2 },
	{ "Workbench", "Shrine_House", -5, 2 },
	{ "ShrineAltar", "Main_Hall", 0, 3 },
	{ "VendingMachine", "Fountain", 0, -8.5 },
}

B.SCATTER = {
	{ "Grass_Clump", 220, "grass" }, { "Grass_Tall", 80, "grass" }, { "Fern", 90, "shade" }, { "Reeds_Clump", 55, "shore" },
}

local GRASSY = { [Enum.Material.Grass] = true, [Enum.Material.LeafyGrass] = true, [Enum.Material.Ground] = true, [Enum.Material.Mud] = true }

local function folder()
	local lobby = workspace:WaitForChild("Lobby")
	local old = lobby:FindFirstChild("Sanctuary")
	if old then old:Destroy() end
	local f = Instance.new("Folder")
	f.Name = "Sanctuary"
	f.Parent = lobby
	return f
end

local function terrainHit(x, z)
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { workspace.Terrain }
	return workspace:Raycast(Vector3.new(x, 400, z), Vector3.new(0, -800, 0), rp)
end

local function groundY(x, z, r)
	local best = -math.huge
	for _, o in ipairs({ { 0, 0 }, { r, 0 }, { -r, 0 }, { 0, r }, { 0, -r } }) do
		local h = terrainHit(x + o[1], z + o[2])
		if h and h.Material ~= Enum.Material.Water then best = math.max(best, h.Position.Y) end
	end
	return best == -math.huge and 2.6 or best
end

-- paint B.PATHS into the terrain (grass-type voxels only, so water and rock are left alone)
function B.paintPaths()
	local T = workspace.Terrain
	local n = 0
	local function cell(x0, z0, x1, z1)
		local r = Region3.new(Vector3.new(math.min(x0, x1), -6, math.min(z0, z1)), Vector3.new(math.max(x0, x1), 12, math.max(z0, z1))):ExpandToGrid(4)
		for m in pairs(GRASSY) do T:ReplaceMaterial(r, 4, m, B.PATH_MATERIAL) end
		n += 1
	end
	for _, p in ipairs(B.PATHS) do
		if p.rect then
			cell(p.rect[1], p.rect[2], p.rect[3], p.rect[4])
		else
			local h = (p.w or 5) / 2
			for i = 1, #p.line - 1 do
				local a, b = Vector2.new(p.line[i][1], p.line[i][2]), Vector2.new(p.line[i + 1][1], p.line[i + 1][2])
				local steps = math.max(1, math.ceil((b - a).Magnitude / 3))
				for s = 0, steps do
					local q = a:Lerp(b, s / steps)
					cell(q.X - h, q.Y - h, q.X + h, q.Y + h)
				end
			end
		end
	end
	return n
end

-- Lobby functions (Nov 17 2026): the offering box at the gabled shrine (WardSecretsService wires every model
-- tagged OfferingBox: daily reward) and world signs over each station so they read from across the garden.
B.SIGNS = {
	-- { anchor, local offset (x, y, z) from the anchor's pivot, kanji, title, subtitle }
	{ "VendingMachine", { 0, 5.2, 0 }, "補給", "SUPPLY", "Buy and sell" },
	{ "Shrine_House", { 0, 12.5, -20.5 }, "蔵", "STASH & GUNSMITH", "Store items · tune weapons" },
	{ "Main_Hall", { 0, 14, -19 }, "祓", "SHRINE", "Purify specimens into ofuda" },
	{ "OfferingBox", { 0, 6.2, 0 }, "賽銭", "OFFERING", "A gift, once a day" },
	{ "@", { -5, 11, 244 }, "横丁", "MARKET", "Shops · range · sparring ring" },
}

local function groundAt(x, z)
	local h = terrainHit(x, z)
	return h and h.Position.Y or 3
end

local function part(parent, props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do p[k] = v end
	p.Parent = parent
	return p
end

-- saisen-bako: a slatted wooden offering box on a stone step, in front of a host model
function B.offeringBox(root, host)
	local base = host:GetPivot() * CFrame.new(0, 0, -10.5)
	local y = groundAt(base.X, base.Z)
	local cf = CFrame.new(base.X, y, base.Z) * (base - base.Position)
	local m = Instance.new("Model")
	m.Name = "OfferingBox"
	local wood = Color3.fromRGB(92, 58, 34)
	local step = part(m, { Name = "Step", Size = Vector3.new(5.2, 0.5, 3.6), CFrame = cf * CFrame.new(0, 0.25, 0),
		Material = Enum.Material.Slate, Color = Color3.fromRGB(118, 114, 104) })
	local body = part(m, { Name = "Body", Size = Vector3.new(3.8, 2.2, 2.4), CFrame = cf * CFrame.new(0, 1.6, 0),
		Material = Enum.Material.Wood, Color = wood })
	for i = -3, 3 do -- the slatted top the coins fall through
		part(m, { Name = "Slat", Size = Vector3.new(0.32, 0.22, 2.5), CFrame = cf * CFrame.new(i * 0.52, 2.78, 0) * CFrame.Angles(0, 0, math.rad(35)),
			Material = Enum.Material.Wood, Color = Color3.fromRGB(74, 46, 27), CanCollide = false })
	end
	for _, sx in ipairs({ -1, 1 }) do
		part(m, { Name = "Rail", Size = Vector3.new(0.3, 0.4, 2.6), CFrame = cf * CFrame.new(sx * 2.0, 2.75, 0), Material = Enum.Material.Wood, Color = wood })
	end
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.CanvasSize = Vector2.new(380, 220)
	sg.LightInfluence = 1
	sg.Parent = body
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Text = "奉納"
	t.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold)
	t.TextScaled = true
	t.TextColor3 = Color3.fromRGB(226, 196, 140)
	t.Parent = sg
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = UDim.new(0.18, 0), UDim.new(0.18, 0), UDim.new(0.2, 0), UDim.new(0.2, 0)
	pad.Parent = t
	m.PrimaryPart = body
	m.Parent = root
	game:GetService("CollectionService"):AddTag(m, "OfferingBox")
	return m
end

local function sign(parent, pos, kanji, title, sub)
	local a = part(parent, { Name = "Sign_" .. title:gsub("[^%w]", ""), Size = Vector3.new(0.2, 0.2, 0.2), CFrame = CFrame.new(pos),
		Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(9, 2.2) -- studs: a world-sized sign, not a screen overlay
	bb.LightInfluence = 0
	bb.MaxDistance = 150
	bb.Parent = a
	local plate = Instance.new("Frame")
	plate.Size = UDim2.fromScale(1, 1)
	plate.BackgroundColor3 = Color3.fromRGB(14, 12, 10)
	plate.BackgroundTransparency = 0.35
	plate.BorderSizePixel = 0
	plate.Parent = bb
	local line = Instance.new("Frame")
	line.Size = UDim2.new(0, 3, 0.8, 0)
	line.Position = UDim2.fromScale(0.25, 0.1)
	line.BackgroundColor3 = Color3.fromRGB(214, 160, 82)
	line.BorderSizePixel = 0
	line.Parent = plate
	local function lbl(text, pos, size, font, color)
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Position, t.Size = pos, size
		t.Text = text
		t.Font = font
		t.TextScaled = true
		t.TextColor3 = color
		t.TextXAlignment = Enum.TextXAlignment.Left
		t.Parent = plate
		return t
	end
	local k = lbl(kanji, UDim2.fromScale(0.03, 0.12), UDim2.fromScale(0.2, 0.76), Enum.Font.RobotoCondensed, Color3.fromRGB(214, 160, 82))
	k.TextXAlignment = Enum.TextXAlignment.Center
	lbl(title, UDim2.fromScale(0.3, 0.1), UDim2.fromScale(0.66, 0.48), Enum.Font.Oswald, Color3.fromRGB(236, 230, 216))
	lbl(sub, UDim2.fromScale(0.3, 0.6), UDim2.fromScale(0.66, 0.28), Enum.Font.RobotoCondensed, Color3.fromRGB(170, 162, 148))
	return a
end

function B.extras(root, placed)
	local byName = {}
	for _, m in ipairs(placed) do byName[m.Name] = byName[m.Name] or m end
	local out = {}
	if byName.Shrine_Gable then
		byName.OfferingBox = B.offeringBox(root, byName.Shrine_Gable)
		-- clear the grass the scatter put where the box now stands
		local at = byName.OfferingBox:GetPivot().Position
		local fol = root:FindFirstChild("Foliage")
		if fol then
			for _, f in ipairs(fol:GetChildren()) do
				local p = f:GetPivot().Position
				if Vector2.new(p.X - at.X, p.Z - at.Z).Magnitude < 5 then f:Destroy() end
			end
		end
		table.insert(out, "offering box at the gable shrine")
	end
	byName.VendingMachine = workspace.Lobby:FindFirstChild("VendingMachine")
	local signs = Instance.new("Folder")
	signs.Name = "Signs"
	signs.Parent = root
	for _, s in ipairs(B.SIGNS) do
		local pos
		if s[1] == "@" then
			pos = Vector3.new(s[2][1], s[2][2], s[2][3])
		elseif byName[s[1]] then
			pos = (byName[s[1]]:GetPivot() * CFrame.new(s[2][1], s[2][2], s[2][3])).Position
		end
		if pos then
			sign(signs, pos, s[3], s[4], s[5])
			table.insert(out, "sign " .. s[4])
		end
	end
	return table.concat(out, ", ")
end

-- Terrain (Nov 17 2026, Alex: "remove all the weird huge auto generated terrain"): the old city's paving/asphalt sheet
-- is cleared everywhere except the garden plateau, and a grass apron is added outside the garden's west, north and east
-- walls for the tree line. B.backupTerrain() keeps a copy in ServerStorage (_TerrainBackup) first.
B.KEEP = { x0 = -120, x1 = 8, z0 = 184, z1 = 308 } -- multiples of 4 (voxel grid)
B.APRON = {
	{ -152, 184, -116, 340 }, -- west
	{ -152, 304, 40, 340 }, -- north
	{ 4, 240, 40, 340 }, -- east (north of the market stairs)
}
B.TREES = {
	-- { asset, x, z, yaw }
	{ "Cedar_Tall", -136, 200, 10 }, { "Cedar_Tall", -134, 238, 80 }, { "Cedar_Tall", -138, 274, 140 }, { "Cedar_Tall", -132, 318, 200 },
	{ "Fir_Medium", -126, 218, 30 }, { "Fir_Medium", -127, 256, 100 }, { "Fir_Medium", -125, 292, 170 }, { "Fir_Medium", -146, 226, 250 },
	{ "Fir_Medium", -146, 260, 320 },
	{ "Cedar_Tall", -96, 324, 60 }, { "Cedar_Tall", -44, 326, 120 }, { "Cedar_Tall", 12, 324, 300 },
	{ "Fir_Medium", -116, 316, 20 }, { "Fir_Medium", -70, 316, 90 }, { "Fir_Medium", -20, 316, 160 }, { "Fir_Medium", -58, 334, 230 },
	{ "Fir_Medium", 20, 254, 40 }, { "Fir_Medium", 24, 282, 110 }, { "Cedar_Tall", 28, 302, 210 },
}

function B.backupTerrain()
	local T = workspace.Terrain
	local old = ServerStorage:FindFirstChild("_TerrainBackup")
	if old then return "backup already exists (kept)" end
	local region = Region3int16.new(Vector3int16.new(-160, -24, -112), Vector3int16.new(160, 24, 176))
	local copy = T:CopyRegion(region)
	copy.Name = "_TerrainBackup"
	copy:SetAttribute("Note", "Whole lobby terrain before the Nov 17 2026 clean-up. Restore: workspace.Terrain:PasteRegion(this, Vector3int16.new(-160, -24, -112), true)")
	copy.Parent = ServerStorage
	return "backed up"
end

function B.terrain()
	local T = workspace.Terrain
	local k = B.KEEP
	local Y0, Y1 = -60, 80
	local far = 800
	local function air(x0, z0, x1, z1)
		T:FillRegion(Region3.new(Vector3.new(x0, Y0, z0), Vector3.new(x1, Y1, z1)), 4, Enum.Material.Air)
		task.wait()
	end
	-- everything outside the keep box, in strips so no single call is huge
	for x = -far, k.x0 - 4, 200 do air(x, -far, math.min(x + 200, k.x0), far) end
	for x = k.x1, far - 4, 200 do air(x, -far, math.min(x + 200, far), far) end
	air(k.x0, -far, k.x1, k.z0)
	air(k.x0, k.z1, k.x1, far)
	-- the apron for the tree line: level with the garden (top y ~3)
	for _, a in ipairs(B.APRON) do
		T:FillRegion(Region3.new(Vector3.new(a[1], -8, a[2]), Vector3.new(a[3], 0, a[4])), 4, Enum.Material.LeafyGrass)
		task.wait()
	end
	return "terrain cleared outside the garden; apron filled"
end

function B.trees(root, K)
	local f = Instance.new("Folder")
	f.Name = "TreeLine"
	f.Parent = root
	local n = 0
	for _, t in ipairs(B.TREES) do
		local ok = pcall(function()
			local y = groundY(t[2], t[3], 2) - 0.4
			K.place(t[1], CFrame.new(t[2], y, t[3]) * CFrame.Angles(0, math.rad(t[4]), 0), f)
		end)
		if ok then n += 1 end
	end
	return n
end

function B.build()
	local K = require(ServerStorage:WaitForChild("SanctuaryKit"):Clone())
	local root = folder()
	local painted = B.paintPaths()
	local placed = {}
	local report = {}
	for _, e in ipairs(B.LAYOUT) do
		local name, x, z, yaw, dy = e[1], e[2], e[3], e[4], e[5]
		local ok, m = pcall(function()
			local t = ServerStorage:FindFirstChild("SanctuaryTemplates") and ServerStorage.SanctuaryTemplates:FindFirstChild(name) or K.build(name)
			local _, size = t:GetBoundingBox()
			local y = dy ~= nil and (groundY(x, z, 0) + dy) or (groundY(x, z, math.min(size.X, size.Z) * 0.3) - 0.15)
			return K.place(name, CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw or 0), 0), root)
		end)
		if ok then
			table.insert(placed, m)
		else
			table.insert(report, "place " .. name .. ": " .. tostring(m))
		end
	end
	-- walk-in interiors: their lights at half strength (full strength blows characters out under Bloom)
	for _, m in ipairs(placed) do
		if m.Name == "Shrine_House" or m.Name == "Main_Hall" then
			for _, l in ipairs(m:GetDescendants()) do
				if l:IsA("PointLight") then l.Brightness *= 0.5 end
			end
		end
	end
	-- move the working pieces in
	local lobby = workspace.Lobby
	for _, mv in ipairs(B.MOVE) do
		local obj = lobby:FindFirstChild(mv[1])
		local host
		for _, m in ipairs(placed) do if m.Name == mv[2] then host = m break end end
		if obj and host then
			local spec = require(ServerStorage.SanctuaryManifest:Clone()).assets[mv[2]]
			local floor = (spec.interior and spec.interior.floor_y) or 0.4
			local target = host:GetPivot() * CFrame.new(mv[3], floor, mv[4])
			local _, s = obj:GetBoundingBox()
			obj:SetAttribute("MovedFrom", tostring(obj:GetPivot().Position))
			obj:PivotTo(target * CFrame.new(0, s.Y / 2, 0) * CFrame.Angles(0, math.rad(180), 0))
			table.insert(report, ("moved %s into %s"):format(mv[1], mv[2]))
		elseif obj then
			table.insert(report, "move " .. mv[1] .. ": host " .. mv[2] .. " not placed")
		end
	end
	-- foliage
	local boxes = {}
	for _, m in ipairs(placed) do
		local cf, s = m:GetBoundingBox()
		table.insert(boxes, { cf = cf, s = s + Vector3.new(3, 0, 3) })
	end
	local function blocked(p)
		for _, b in ipairs(boxes) do
			local l = b.cf:PointToObjectSpace(p)
			if math.abs(l.X) < b.s.X / 2 and math.abs(l.Z) < b.s.Z / 2 then return true end
		end
		return false
	end
	local function nearWater(x, z)
		for _, o in ipairs({ { 4, 0 }, { -4, 0 }, { 0, 4 }, { 0, -4 } }) do
			local h = terrainHit(x + o[1], z + o[2])
			if h and h.Material == Enum.Material.Water then return true end
		end
		return false
	end
	local function nearMass(p)
		for _, b in ipairs(boxes) do
			local l = b.cf:PointToObjectSpace(p)
			if math.abs(l.X) < b.s.X / 2 + 6 and math.abs(l.Z) < b.s.Z / 2 + 6 then return true end
		end
		return false
	end
	local rnd = Random.new(B.SEED)
	local fol = Instance.new("Folder"); fol.Name = "Foliage"; fol.Parent = root
	local counts = {}
	for _, sc in ipairs(B.SCATTER) do
		local name, want, where = sc[1], sc[2], sc[3]
		local n, tries = 0, 0
		while n < want and tries < want * 40 do
			tries += 1
			local x = rnd:NextNumber(B.BOUNDS.x0, B.BOUNDS.x1)
			local z = rnd:NextNumber(B.BOUNDS.z0, B.BOUNDS.z1)
			local h = terrainHit(x, z)
			if h and GRASSY[h.Material] and not blocked(h.Position) then
				local okWhere = (where == "grass") or (where == "shore" and nearWater(x, z)) or (where == "shade" and nearMass(h.Position))
				if okWhere then
					K.place(name, CFrame.new(h.Position - Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, rnd:NextNumber(0, math.pi * 2), 0)
						* CFrame.new(0, 0, 0), fol)
					n += 1
				end
			end
		end
		counts[name] = n
	end
	for k, v in pairs(counts) do table.insert(report, ("%s x%d"):format(k, v)) end
	-- ivy on the overgrown stone torii and the hall terrace face
	for _, m in ipairs(placed) do
		if m.Name == "Torii_Stone" then
			for _, u in ipairs({ -4, 0, 3.5 }) do
				K.place("Ivy_Curtain", m:GetPivot() * CFrame.new(u, 14.0, -0.5), fol)
			end
		elseif m.Name == "Main_Hall" then
			for _, u in ipairs({ -12, -7, 7, 12 }) do
				K.place("Ivy_Curtain", m:GetPivot() * CFrame.new(u, 3.8, -14.9), fol)
			end
		end
	end
	table.insert(report, "extras: " .. B.extras(root, placed))
	table.insert(report, "tree line: " .. B.trees(root, K) .. " trees")
	return ("placed %d assets, %d path cells\n%s"):format(#placed, painted, table.concat(report, "\n"))
end

function B.check()
	local root = workspace.Lobby:FindFirstChild("Sanctuary")
	if not root then return "nothing built" end
	local out = {}
	local list = {}
	for _, m in ipairs(root:GetChildren()) do if m:IsA("Model") then table.insert(list, m) end end
	for i, a in ipairs(list) do
		local ca, sa = a:GetBoundingBox()
		local p = ca.Position
		if p.X < B.BOUNDS.x0 or p.X > B.BOUNDS.x1 or p.Z < B.BOUNDS.z0 - 8 or p.Z > B.BOUNDS.z1 then
			table.insert(out, a.Name .. " is outside the garden at " .. tostring(p))
		end
		local h = terrainHit(p.X, p.Z)
		if h and h.Material == Enum.Material.Water and a.Name ~= "Bridge_Plank" then
			table.insert(out, a.Name .. " stands in water at " .. tostring(p))
		end
		for j = i + 1, #list do
			local b = list[j]
			local cb, sb = b:GetBoundingBox()
			local d = cb.Position - p
			if math.abs(d.X) < (sa.X + sb.X) / 2 - 1 and math.abs(d.Z) < (sa.Z + sb.Z) / 2 - 1 then
				table.insert(out, ("overlap: %s / %s"):format(a.Name, b.Name))
			end
		end
	end
	return #out > 0 and table.concat(out, "\n") or "clean"
end

return B
