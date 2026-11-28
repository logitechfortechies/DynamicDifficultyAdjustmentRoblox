-- CityGen (dev tool -- lives in ServerStorage, never runs in game)
--
-- Generates the districts around the (rescaled) old city core into
-- Workspace.Districts: a ring road hugging the core, a 170-stud road grid out
-- to a quarantine perimeter wall, and 65 blocks:
--   West   - Old Town: the city's own shop buildings, parks
--   East/S - Downtown: towers from ServerStorage.CityBuildingPack
--   NE/SE  - Industrial yards built from ServerStorage.MapKit (SCP props)
--   Mixed  - parking lots; checkpoints at ring-road junctions
-- plus street lamps, abandoned cars, terrain ground and gate markers (used by
-- WardDressing for roadblocks). Two blocks are left empty for the extraction
-- sites (ExtractionSites.BuildAt). Fixed seed: a rebuild gives the same city.
--     require(game.ServerStorage.CityGen:Clone()).Build()

local CollectionService = game:GetService("CollectionService")

local M = {}
M.SEED = 21
M.SCALE = 0.55 -- CityBuildingPack is authored at the old (2x) scale
M.WORLD = { x0 = -680, x1 = 510, z0 = -630, z1 = 630 } -- one ring of blocks around the core
M.CORE  = { x0 = -485, x1 = 315, z0 = -435, z1 = 435 } -- ring roads run on these lines
M.CORE_TERRAIN = { x0 = -444, x1 = 300, z0 = -412, z1 = 364 } -- rescaled terrain, left untouched
M.XS = { -655, -485, -315, -145, 25, 195, 315, 485 }
M.ZS = { -605, -435, -265, -95, 75, 245, 435, 605 }
M.ROAD_W = 30
M.LZ_CELL = Vector2.new(1e5, 1e5) -- the LZ now sits on open ground just south of the old city (not a block)
M.CONVOY_CELL = Vector2.new(400, -10) -- block right across the east ring road from the city

local SLAB_TOP = 0.5
local folder, rng, rayParams

local function part(parent, props)
	local p = Instance.new(props.ClassName or "Part")
	props.ClassName = nil
	p.Anchored = true; p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do p[k] = v end
	p.Parent = parent
	return p
end
local function groundY(x, z)
	local h = workspace:Raycast(Vector3.new(x, 120, z), Vector3.new(0, -200, 0), rayParams)
	return h and h.Position.Y or 0
end
local function isFull(list, v) for _, x in ipairs(list) do if x == v then return true end end return false end
local FULL_X = { -655, -485, 315, 485 }
local FULL_Z = { -605, -435, 435, 605 }

---------------------------------------------------------------------------
-- Templates
---------------------------------------------------------------------------
local function strip(m)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("ProximityPrompt") or d:IsA("ClickDetector") then d:Destroy()
		elseif d:IsA("BasePart") then d.Anchored = true; d.CanTouch = false end
	end
end

-- Turn a model into a template with a world-axis-aligned box.
-- front: local direction its entrance faces (+X/-X/+Z/-Z), or nil.
local function makeTemplate(m, groundOffset, holder)
	local pos = m:GetPivot().Position
	m.PrimaryPart = nil
	m.WorldPivot = CFrame.new(pos)
	local box, size = m:GetBoundingBox()
	local front
	local sum, n = Vector3.zero, 0
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			local ln = d.Name:lower()
			if ln:find("door") or ln:find("entrance") or ln:find("shutter") or ln:find("grg") then sum += d.Position; n += 1 end
		end
	end
	if n > 0 then
		local off = sum / n - box.Position
		if math.abs(off.X) / size.X > math.abs(off.Z) / size.Z then front = Vector3.new(math.sign(off.X), 0, 0) else front = Vector3.new(0, 0, math.sign(off.Z)) end
	end
	m.Parent = holder
	return { model = m, box = box, size = size, rel = box:ToObjectSpace(m:GetPivot()), front = front, ground = groundOffset or 0 }
end

local function loadTemplates(holder)
	local shops, towers, trees, cars, benches = {}, {}, {}, {}, {}
	-- Old Town shops: the city's own buildings (already rescaled)
	local bf = workspace:FindFirstChild("BUILDING")
	for _, b in ipairs(bf and bf:GetChildren() or {}) do
		if b:IsA("Model") then
			local ok, obox, osize = pcall(function() return b:GetBoundingBox() end)
			if ok then
				local gs = {}
				for _, c in ipairs({ Vector3.new(1, 0, 1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, -1) }) do
					local p = obox.Position + Vector3.new(c.X * (osize.X / 2 + 3), 0, c.Z * (osize.Z / 2 + 3))
					local h = workspace:Raycast(Vector3.new(p.X, obox.Position.Y + osize.Y, p.Z), Vector3.new(0, -osize.Y - 40, 0), rayParams)
					if h then table.insert(gs, h.Position.Y) end
				end
				table.sort(gs)
				local g0 = gs[math.ceil(#gs / 2)] or (obox.Position.Y - osize.Y / 2)
				local c = b:Clone(); strip(c)
				local t = makeTemplate(c, nil, holder)
				t.ground = (t.box.Position.Y - t.size.Y / 2) - g0 -- negative = foundation below street
				local aligned = (t.size.X * t.size.Z) <= (osize.X * osize.Z) * 1.2
				local parts = 0
				for _, d in ipairs(c:GetDescendants()) do if d:IsA("BasePart") then parts += 1 end end
				if aligned and t.size.X < 120 and t.size.Z < 120 and parts < 900 then table.insert(shops, t) else c:Destroy() end
			end
		end
	end
	-- Downtown towers: CityBuildingPack, scaled to player size
	local pack = game.ServerStorage:FindFirstChild("CityBuildingPack")
	for _, b in ipairs(pack and pack:GetChildren() or {}) do
		if b:IsA("Model") and b.Name:match("^building_%d+$") then
			local c = b:Clone(); strip(c)
			c:ScaleTo(M.SCALE)
			local t = makeTemplate(c, 0, holder)
			if t.size.X <= 134 and t.size.Z <= 134 then table.insert(towers, t) else c:Destroy() end
		end
	end
	-- Trees, cars, benches from the city
	local tf = workspace:FindFirstChild("Trees")
	for _, tr in ipairs(tf and tf:GetChildren() or {}) do
		if tr:IsA("Model") and #trees < 6 then
			local _, s = tr:GetBoundingBox()
			local parts = 0
			for _, d in ipairs(tr:GetDescendants()) do if d:IsA("BasePart") then parts += 1 end end
			if s.Y > 14 and s.Y < 80 and s.X < 40 and parts <= 8 then local c = tr:Clone(); strip(c); table.insert(trees, makeTemplate(c, 0, holder)) end
		end
	end
	local vf = workspace:FindFirstChild("Vechiles")
	for _, v in ipairs(vf and vf:GetChildren() or {}) do
		if v:IsA("Model") and #cars < 10 then
			local _, s = v:GetBoundingBox()
			local parts = 0
			for _, d in ipairs(v:GetDescendants()) do if d:IsA("BasePart") then parts += 1 end end
			if s.Z > s.X and s.Z < 24 and s.Y < 9 and parts < 150 then local c = v:Clone(); strip(c); table.insert(cars, makeTemplate(c, 0, holder)) end
		end
	end
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("Model") and d.Name == "NewBench" and #benches < 1 then local c = d:Clone(); strip(c); table.insert(benches, makeTemplate(c, 0, holder)) end
	end
	return shops, towers, trees, cars, benches
end

-- Place template t with its box bottom on y, centred at (x, z), rotated yaw (deg)
local function place(t, x, y, z, yaw, parent)
	local c = t.model:Clone()
	local b = CFrame.new(x, y + t.ground + t.size.Y / 2, z) * CFrame.Angles(0, math.rad(yaw), 0)
	c:PivotTo(b * t.rel)
	c.Parent = parent
	return c
end
local function footprint(t, yaw)
	if yaw % 180 == 90 then return t.size.Z, t.size.X end
	return t.size.X, t.size.Z
end
local function yawFor(front, D)
	if not front then return rng:NextInteger(0, 3) * 90 end
	for _, yaw in ipairs({ 0, 90, 180, 270 }) do
		if CFrame.Angles(0, math.rad(yaw), 0):VectorToWorldSpace(front):Dot(D) > 0.9 then return yaw end
	end
	return 0
end

---------------------------------------------------------------------------
-- Kit props (ServerStorage.MapKit, ground pivots) and simple builds
---------------------------------------------------------------------------
local kit
local function kitProp(name, pos, yaw, parent)
	local k = kit and kit:FindFirstChild(name)
	if not k then return end
	local c = k:Clone()
	c:PivotTo(CFrame.new(pos) * CFrame.Angles(0, math.rad(yaw or 0), 0))
	c.Parent = parent
	return c
end

local CONTAINER_COLORS = { Color3.fromRGB(128, 52, 36), Color3.fromRGB(44, 74, 104), Color3.fromRGB(62, 84, 54), Color3.fromRGB(150, 110, 40), Color3.fromRGB(110, 110, 112) }
local function containerProcedural(parent, cf) -- fallback only
	local col = CONTAINER_COLORS[rng:NextInteger(1, #CONTAINER_COLORS)]
	local m = Instance.new("Model"); m.Name = "Container"; m.Parent = parent
	part(m, { Name = "Box", Size = Vector3.new(8, 8.6, 20), CFrame = cf * CFrame.new(0, 4.3, 0), Color = col, Material = Enum.Material.CorrodedMetal, CanCollide = true })
	for _, z in ipairs({ -9.9, 9.9 }) do
		part(m, { Name = "End", Size = Vector3.new(8.2, 8.8, 0.3), CFrame = cf * CFrame.new(0, 4.3, z), Color = col:Lerp(Color3.new(), 0.3), Material = Enum.Material.CorrodedMetal, CanCollide = false, CastShadow = false })
	end
end

local function lampProcedural(parent, pos, facing, lit, flicker) -- fallback only
	local m = Instance.new("Model"); m.Name = "StreetLamp"; m.Parent = parent
	local dark = Color3.fromRGB(40, 42, 44)
	part(m, { Name = "Pole", Size = Vector3.new(0.45, 13, 0.45), CFrame = CFrame.new(pos + Vector3.new(0, 6.5, 0)), Color = dark, Material = Enum.Material.Metal, CanCollide = true })
	part(m, { Name = "Arm", Size = Vector3.new(0.3, 0.3, 3.2), CFrame = CFrame.lookAt(pos + Vector3.new(0, 12.8, 0) + facing * 1.5, pos + Vector3.new(0, 12.8, 0) + facing * 3), Color = dark, Material = Enum.Material.Metal, CanCollide = false, CastShadow = false })
	local head = part(m, { Name = "Head", Size = Vector3.new(1.4, 0.45, 0.9), CFrame = CFrame.lookAt(pos + Vector3.new(0, 12.6, 0) + facing * 3, pos + Vector3.new(0, 12.6, 0) + facing * 4),
		Color = lit and Color3.fromRGB(255, 214, 160) or Color3.fromRGB(60, 60, 58), Material = lit and Enum.Material.Neon or Enum.Material.SmoothPlastic, CanCollide = false, CastShadow = false })
	if lit then
		local s = Instance.new("SpotLight"); s.Face = Enum.NormalId.Bottom; s.Angle = 110; s.Range = 30; s.Brightness = 1.5
		s.Color = Color3.fromRGB(255, 205, 150); s.Parent = head
		if flicker then CollectionService:AddTag(s, "Flicker") end
	end
end

-- Real assets: the village's lamp posts, the city's street furniture and the
-- Site-Foxtrot military kit (ServerStorage.MapKit.Military).
local lampTemplate, streetProps, mil = nil, {}, nil
local function lamp(parent, pos, facing, lit, flicker)
	if not lampTemplate then return lampProcedural(parent, pos, facing, lit, flicker) end
	local m = place(lampTemplate, pos.X, pos.Y, pos.Z, math.deg(math.atan2(-facing.X, -facing.Z)), parent)
	m.Name = "StreetLamp"
	local hasLight = false
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("Light") then
			hasLight = true; d.Enabled = lit
			if lit and flicker then CollectionService:AddTag(d, "Flicker") end
		elseif d:IsA("BasePart") and d.Material == Enum.Material.Neon and not lit then
			d.Material = Enum.Material.SmoothPlastic; d.Color = Color3.fromRGB(70, 70, 66)
		end
	end
	if lit and not hasLight then
		local top, ty = nil, -math.huge
		for _, d in ipairs(m:GetDescendants()) do if d:IsA("BasePart") and d.Position.Y > ty then top, ty = d, d.Position.Y end end
		if top then
			local l = Instance.new("PointLight"); l.Range = 24; l.Brightness = 1.4; l.Color = Color3.fromRGB(255, 205, 150); l.Parent = top
			if flicker then CollectionService:AddTag(l, "Flicker") end
		end
	end
	return m
end

local function container(parent, cf)
	local src = mil and mil:FindFirstChild(rng:NextNumber() < 0.25 and "ContainerStack" or "ShippingContainer")
	if not src then return containerProcedural(parent, cf) end
	local c = src:Clone(); c:PivotTo(cf); c.Parent = parent
	return c
end

local function milVehicle(name, cf, parent)
	local src = mil and mil:FindFirstChild(name)
	if not src then return end
	local c = src:Clone(); c:PivotTo(cf); c.Parent = parent
	return c
end

-- City street furniture along the outer edge of a block
local function furnish(m, c, n)
	if #streetProps == 0 then return end
	for _ = 1, n or 5 do
		local side = rng:NextInteger(1, 4)
		local x, z, yaw
		if side == 1 then x, z, yaw = rng:NextNumber(c.x0 + 6, c.x1 - 6), c.z0 + 2, 180
		elseif side == 2 then x, z, yaw = rng:NextNumber(c.x0 + 6, c.x1 - 6), c.z1 - 2, 0
		elseif side == 3 then x, z, yaw = c.x0 + 2, rng:NextNumber(c.z0 + 6, c.z1 - 6), 270
		else x, z, yaw = c.x1 - 2, rng:NextNumber(c.z0 + 6, c.z1 - 6), 90 end
		place(streetProps[rng:NextInteger(1, #streetProps)], x, SLAB_TOP, z, yaw, m)
	end
end

local function slab(parent, x0, x1, z0, z1, color)
	return part(parent, { Name = "Sidewalk", Size = Vector3.new(x1 - x0, SLAB_TOP, z1 - z0), CFrame = CFrame.new((x0 + x1) / 2, SLAB_TOP / 2, (z0 + z1) / 2),
		Color = color or Color3.fromRGB(104, 104, 102), Material = Enum.Material.Concrete, CanCollide = true, CastShadow = false })
end

---------------------------------------------------------------------------
-- Block types
---------------------------------------------------------------------------
local function buildLots(parent, cell, list, lots)
	local placed = 0
	for _, lot in ipairs(lots) do
		local lw, ld = lot.x1 - lot.x0, lot.z1 - lot.z0
		local order = {}
		for i = 1, #list do table.insert(order, i) end
		for i = #order, 2, -1 do local j = rng:NextInteger(1, i); order[i], order[j] = order[j], order[i] end
		for _, i in ipairs(order) do
			local t = list[i]
			local yaw = yawFor(t.front, lot.D)
			local fx, fz = footprint(t, yaw)
			if fx <= lw - 4 and fz <= ld - 4 then
				local cx, cz = (lot.x0 + lot.x1) / 2, (lot.z0 + lot.z1) / 2
				local halfLot = lot.D.X ~= 0 and lw / 2 or ld / 2
				local halfFoot = lot.D.X ~= 0 and fx / 2 or fz / 2
				local p = Vector3.new(cx, 0, cz) + lot.D * (halfLot - 3 - halfFoot)
				place(t, p.X, SLAB_TOP, p.Z, yaw, parent)
				placed += 1
				local back = Vector3.new(cx, SLAB_TOP, cz) - lot.D * (halfLot - 4)
				if rng:NextNumber() < 0.6 then kitProp(rng:NextNumber() < 0.5 and "Barrel" or "Pallet", back + Vector3.new(rng:NextNumber(-6, 6), 0, rng:NextNumber(-6, 6)), rng:NextInteger(0, 359), parent) end
				break
			end
		end
	end
	return placed
end

local function quadLots(c)
	local mx, mz = (c.x0 + c.x1) / 2, (c.z0 + c.z1) / 2
	local function pick(sx, sz) return rng:NextNumber() < 0.5 and Vector3.new(sx, 0, 0) or Vector3.new(0, 0, sz) end
	return {
		{ x0 = c.x0, x1 = mx, z0 = c.z0, z1 = mz, D = pick(-1, -1) }, { x0 = mx, x1 = c.x1, z0 = c.z0, z1 = mz, D = pick(1, -1) },
		{ x0 = c.x0, x1 = mx, z0 = mz, z1 = c.z1, D = pick(-1, 1) }, { x0 = mx, x1 = c.x1, z0 = mz, z1 = c.z1, D = pick(1, 1) },
	}
end
local function halfLots(c)
	if rng:NextNumber() < 0.5 then
		local mx = (c.x0 + c.x1) / 2
		return { { x0 = c.x0, x1 = mx, z0 = c.z0, z1 = c.z1, D = Vector3.new(-1, 0, 0) }, { x0 = mx, x1 = c.x1, z0 = c.z0, z1 = c.z1, D = Vector3.new(1, 0, 0) } }
	end
	local mz = (c.z0 + c.z1) / 2
	return { { x0 = c.x0, x1 = c.x1, z0 = c.z0, z1 = mz, D = Vector3.new(0, 0, -1) }, { x0 = c.x0, x1 = c.x1, z0 = mz, z1 = c.z1, D = Vector3.new(0, 0, 1) } }
end

local BUILD = {}
function BUILD.shops(m, c, T)
	slab(m, c.x0, c.x1, c.z0, c.z1)
	furnish(m, c, 6)
	return buildLots(m, c, T.shops, quadLots(c))
end
function BUILD.towers(m, c, T)
	slab(m, c.x0, c.x1, c.z0, c.z1)
	furnish(m, c, 4)
	local n = buildLots(m, c, T.towers, rng:NextNumber() < 0.5 and halfLots(c) or { { x0 = c.x0, x1 = c.x1, z0 = c.z0, z1 = c.z1, D = Vector3.new(0, 0, rng:NextNumber() < 0.5 and 1 or -1) } })
	for _ = 1, 4 do
		kitProp(rng:NextNumber() < 0.5 and "Plant" or "Bollard", Vector3.new(rng:NextNumber(c.x0 + 4, c.x1 - 4), SLAB_TOP, rng:NextNumber(c.z0 + 4, c.z0 + 10)), 0, m)
	end
	return n
end
function BUILD.park(m, c, T)
	-- Preserve the place's existing terrain; parks only add parts and props.
	local mx, mz = (c.x0 + c.x1) / 2, (c.z0 + c.z1) / 2
	part(m, { Name = "Path", Size = Vector3.new(c.x1 - c.x0, 0.3, 6), CFrame = CFrame.new(mx, 0.15, mz), Color = Color3.fromRGB(120, 112, 98), Material = Enum.Material.Cobblestone, CanCollide = true, CastShadow = false })
	part(m, { Name = "Path", Size = Vector3.new(6, 0.3, c.z1 - c.z0), CFrame = CFrame.new(mx, 0.16, mz), Color = Color3.fromRGB(120, 112, 98), Material = Enum.Material.Cobblestone, CanCollide = true, CastShadow = false })
	local n = 0
	for _ = 1, 12 do
		local x, z = rng:NextNumber(c.x0 + 8, c.x1 - 8), rng:NextNumber(c.z0 + 8, c.z1 - 8)
		if #T.trees > 0 and math.abs(x - mx) > 8 and math.abs(z - mz) > 8 then place(T.trees[rng:NextInteger(1, #T.trees)], x, 0, z, rng:NextInteger(0, 3) * 90, m); n += 1 end
	end
	for _, o in ipairs({ { 10, 5, 0 }, { -10, -5, 180 }, { 5, -10, 90 }, { -5, 10, 270 } }) do
		if #T.benches > 0 then place(T.benches[1], mx + o[1], 0.3, mz + o[2], o[3], m) end
	end
	lamp(m, Vector3.new(mx + 5, 0.3, mz + 5), Vector3.new(-1, 0, 0), rng:NextNumber() < 0.5, rng:NextNumber() < 0.3)
	return n
end
function BUILD.parking(m, c, T)
	local n = 0
	for row = 0, 3 do
		local z = c.z0 + 18 + row * ((c.z1 - c.z0 - 36) / 3)
		for x = c.x0 + 10, c.x1 - 10, 11 do
			if #T.cars > 0 and rng:NextNumber() < 0.45 then
				place(T.cars[rng:NextInteger(1, #T.cars)], x, 0, z, (row % 2 == 0 and 0 or 180) + rng:NextNumber(-8, 8), m); n += 1
			end
		end
	end
	for _, o in ipairs({ { 0.25, 0.5 }, { 0.75, 0.5 } }) do
		lamp(m, Vector3.new(c.x0 + (c.x1 - c.x0) * o[1], 0, c.z0 + (c.z1 - c.z0) * o[2]), Vector3.new(1, 0, 0), rng:NextNumber() < 0.5, rng:NextNumber() < 0.4)
	end
	return n
end
function BUILD.industrial(m, c, T)
	local gapSide = rng:NextInteger(1, 4)
	local edges = {
		{ Vector3.new(c.x0, 0, c.z0), Vector3.new(c.x1, 0, c.z0) }, { Vector3.new(c.x1, 0, c.z0), Vector3.new(c.x1, 0, c.z1) },
		{ Vector3.new(c.x1, 0, c.z1), Vector3.new(c.x0, 0, c.z1) }, { Vector3.new(c.x0, 0, c.z1), Vector3.new(c.x0, 0, c.z0) },
	}
	for i, e in ipairs(edges) do
		local dir = (e[2] - e[1]).Unit
		local len = (e[2] - e[1]).Magnitude
		local yaw = math.deg(math.atan2(-dir.X, -dir.Z))
		for d = 5, len - 5, 9.6 do
			if not (i == gapSide and math.abs(d - len / 2) < 14) then
				kitProp("FencePanel", e[1] + dir * d + Vector3.new(0, 0.1, 0), yaw, m)
			end
		end
	end
	local n = 0
	for _ = 1, 7 do
		local x, z = rng:NextNumber(c.x0 + 16, c.x1 - 16), rng:NextNumber(c.z0 + 16, c.z1 - 16)
		container(m, CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(rng:NextInteger(0, 1) * 90 + rng:NextNumber(-6, 6)), 0)); n += 1
	end
	for _ = 1, 10 do
		local p = Vector3.new(rng:NextNumber(c.x0 + 8, c.x1 - 8), 0, rng:NextNumber(c.z0 + 8, c.z1 - 8))
		local pick = ({ "Crate", "Pallet", "Barrel", "WireSpool", "Hesco", "Stepladder", "Tarp", "Pipes" })[rng:NextInteger(1, 8)]
		kitProp(pick, p, rng:NextInteger(0, 359), m)
		if pick == "Crate" then kitProp("Crate", p + Vector3.new(0, 3.9, 0), rng:NextInteger(0, 359), m) end
	end
	if rng:NextNumber() < 0.6 then kitProp("CamoNet", Vector3.new(rng:NextNumber(c.x0 + 20, c.x1 - 20), 0, rng:NextNumber(c.z0 + 20, c.z1 - 20)), rng:NextInteger(0, 359), m) end
	if rng:NextNumber() < 0.45 then kitProp("PowerTower", Vector3.new(c.x0 + 18, 0, c.z0 + 18), 0, m) end
	for i = 1, rng:NextInteger(1, 2) do -- parked military trucks
		milVehicle(rng:NextNumber() < 0.5 and "TroopTruck" or "CargoTruck", CFrame.new(c.x1 - 16, 0, c.z0 + 20 + i * 14) * CFrame.Angles(0, math.rad(rng:NextNumber(-6, 6)), 0), m)
	end
	lamp(m, Vector3.new((c.x0 + c.x1) / 2, 0, (c.z0 + c.z1) / 2), Vector3.new(1, 0, 0), true, rng:NextNumber() < 0.5)
	return n
end
function BUILD.military(m, c, T)
	slab(m, c.x0, c.x1, c.z0, c.z1, Color3.fromRGB(86, 86, 82))
	local mx, mz = (c.x0 + c.x1) / 2, (c.z0 + c.z1) / 2
	for x = c.x0 + 3, c.x1 - 3, 5.2 do
		if math.abs(x - mx) > 10 then kitProp("Hesco", Vector3.new(x, SLAB_TOP, c.z0 + 3), 0, m) end
		kitProp("Hesco", Vector3.new(x, SLAB_TOP, c.z1 - 3), 0, m)
	end
	for z = c.z0 + 8.2, c.z1 - 8.2, 5.2 do
		kitProp("Hesco", Vector3.new(c.x0 + 3, SLAB_TOP, z), 0, m)
		kitProp("Hesco", Vector3.new(c.x1 - 3, SLAB_TOP, z), 0, m)
	end
	local fleet = { "Humvee", "APC", "TroopTruck", "Humvee", "CargoTruck" }
	for i, v in ipairs(fleet) do
		milVehicle(v, CFrame.new(c.x0 + 18 + (i - 1) * 24, SLAB_TOP, mz + 8 + rng:NextNumber(-4, 4)) * CFrame.Angles(0, math.rad(90 + rng:NextNumber(-6, 6)), 0), m)
	end
	kitProp("CamoNet", Vector3.new(c.x0 + 26, SLAB_TOP, mz - 30), 0, m)
	kitProp("CamoNet", Vector3.new(c.x1 - 26, SLAB_TOP, mz - 30), 90, m)
	kitProp("Tarp", Vector3.new(mx, SLAB_TOP, mz - 34), 0, m)
	for k = 0, 3 do kitProp("Crate", Vector3.new(mx - 30 + k * 5, SLAB_TOP, c.z1 - 14), 90, m) end
	container(m, CFrame.new(c.x1 - 18, SLAB_TOP, c.z1 - 26))
	milVehicle("Generator", CFrame.new(mx + 10, SLAB_TOP, c.z0 + 18), m)
	lamp(m, Vector3.new(c.x0 + 12, SLAB_TOP, c.z0 + 12), Vector3.new(1, 0, 0), true, false)
	lamp(m, Vector3.new(c.x1 - 12, SLAB_TOP, c.z1 - 12), Vector3.new(-1, 0, 0), true, rng:NextNumber() < 0.5)
	return #fleet
end

local function blockType(c)
	local cx, cz = (c.x0 + c.x1) / 2, (c.z0 + c.z1) / 2
	if (Vector2.new(cx, cz) - M.LZ_CELL).Magnitude < 40 then return "lz" end
	if (Vector2.new(cx, cz) - M.CONVOY_CELL).Magnitude < 40 then return "convoy" end
	local r = rng:NextNumber()
	if r < 0.14 then return "military" end
	r = rng:NextNumber()
	if cx > 315 and cz > 245 then return r < 0.65 and "industrial" or "towers" end
	if cz < -605 and cx > 25 then return r < 0.5 and "industrial" or (r < 0.8 and "towers" or "parking") end
	if cx < -485 then return r < 0.55 and "shops" or (r < 0.75 and "park" or (r < 0.87 and "parking" or "towers")) end
	if cz > 435 then return r < 0.4 and "shops" or (r < 0.6 and "park" or (r < 0.9 and "towers" or "parking")) end
	if cx > 315 then return r < 0.7 and "towers" or (r < 0.85 and "parking" or "shops") end
	return r < 0.5 and "towers" or (r < 0.7 and "parking" or (r < 0.9 and "shops" or "park"))
end

---------------------------------------------------------------------------
-- Build
---------------------------------------------------------------------------
function M.Build()
	for _, n in ipairs({ "Districts", "ExtractionSites", "ExtractionPoints", "WardDressing" }) do
		local o = workspace:FindFirstChild(n); if o then o:Destroy() end -- rebuilt after this
	end
	folder = Instance.new("Folder"); folder.Name = "Districts"; folder.Parent = workspace
	rng = Random.new(M.SEED)
	kit = game.ServerStorage:FindFirstChild("MapKit")
	rayParams = RaycastParams.new(); rayParams.FilterType = Enum.RaycastFilterType.Exclude; rayParams.RespectCanCollide = true
	rayParams.FilterDescendantsInstances = { folder, workspace:FindFirstChild("Enemies") or folder, workspace:FindFirstChild("LootContainers") or folder }
	local W = M.WORLD
	local report = {}

	-- Terrain is left untouched; CityGen only builds city objects and parts.

	-- 1. templates
	local holder = Instance.new("Folder"); holder.Name = "_templates"; holder.Parent = game.ServerStorage
	local T = {}
	T.shops, T.towers, T.trees, T.cars, T.benches = loadTemplates(holder)
	report.templates = ("shops %d towers %d trees %d cars %d benches %d"):format(#T.shops, #T.towers, #T.trees, #T.cars, #T.benches)
	mil = kit and kit:FindFirstChild("Military")
	lampTemplate, streetProps = nil, {}
	local want = { NewBench = true, Bin = true, Dumpster = true, Vending = true, UmbrellaStand = true, ["Road Mirror"] = true }
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("Model") and not d:IsDescendantOf(folder) then
			if d.Name == "StreetLamp" and not lampTemplate and d.Parent and d.Parent.Name == "StreetLamp" then
				local c = d:Clone(); strip(c); lampTemplate = makeTemplate(c, 0, holder)
			elseif want[d.Name] then
				want[d.Name] = nil
				local c = d:Clone(); strip(c); table.insert(streetProps, makeTemplate(c, 0, holder))
			end
		end
	end
	report.realProps = ("lamp %s, street props %d, military kit %s"):format(tostring(lampTemplate ~= nil), #streetProps, tostring(mil ~= nil))

	-- 3. roads: centre lines, lamps, abandoned cars, gate markers
	local roads = Instance.new("Folder"); roads.Name = "Streets"; roads.Parent = folder
	local gates = Instance.new("Folder"); gates.Name = "GateMarkers"; gates.Parent = folder
	local half = M.ROAD_W / 2
	local zsExt = { W.z0 }; for _, z in ipairs(M.ZS) do table.insert(zsExt, z) end; table.insert(zsExt, W.z1)
	local xsExt = { W.x0 }; for _, x in ipairs(M.XS) do table.insert(xsExt, x) end; table.insert(xsExt, W.x1)
	local segments = {}
	for _, x in ipairs(M.XS) do
		for i = 1, #zsExt - 1 do
			local a, b = zsExt[i], zsExt[i + 1]
			if isFull(FULL_X, x) or b <= M.CORE.z0 or a >= M.CORE.z1 then table.insert(segments, { axis = "z", c = x, a = a, b = b }) end
		end
	end
	for _, z in ipairs(M.ZS) do
		for i = 1, #xsExt - 1 do
			local a, b = xsExt[i], xsExt[i + 1]
			if isFull(FULL_Z, z) or b <= M.CORE.x0 or a >= M.CORE.x1 then table.insert(segments, { axis = "x", c = z, a = a, b = b }) end
		end
	end
	local lamps, carsPlaced = 0, 0
	for _, s in ipairs(segments) do
		local a = (s.a == W.x0 or s.a == W.z0) and s.a or s.a + half
		local b = (s.b == W.x1 or s.b == W.z1) and s.b or s.b - half
		if b - a > 4 then
			local len, mid = b - a, (a + b) / 2
			local along = s.axis == "z" and Vector3.new(0, 0, 1) or Vector3.new(1, 0, 0)
			local side = s.axis == "z" and Vector3.new(1, 0, 0) or Vector3.new(0, 0, 1)
			local center = s.axis == "z" and Vector3.new(s.c, 0, mid) or Vector3.new(mid, 0, s.c)
			part(roads, { Name = "CenterLine", Size = s.axis == "z" and Vector3.new(0.5, 0.06, len) or Vector3.new(len, 0.06, 0.5), CFrame = CFrame.new(center + Vector3.new(0, 0.04, 0)),
				Color = Color3.fromRGB(205, 168, 52), Material = Enum.Material.SmoothPlastic, CanCollide = false, CanQuery = false, CastShadow = false })
			local k = 0
			for d = a + 16, b - 10, 45 do
				k += 1
				local sg = (k % 2 == 0) and 1 or -1
				local base = (s.axis == "z" and Vector3.new(s.c, 0, d) or Vector3.new(d, 0, s.c)) + side * sg * (half + 1.5)
				local lit = rng:NextNumber() < 0.6
				lamp(roads, Vector3.new(base.X, groundY(base.X, base.Z), base.Z), -side * sg, lit, lit and rng:NextNumber() < 0.25)
				lamps += 1
			end
			for d = a + 25, b - 25, 50 do
				if #T.cars > 0 and rng:NextNumber() < 0.28 then
					local lane = (rng:NextNumber() < 0.5 and 1 or -1) * rng:NextNumber(5, 9)
					local p = (s.axis == "z" and Vector3.new(s.c, 0, d) or Vector3.new(d, 0, s.c)) + side * lane
					local yaw = (s.axis == "z" and 0 or 90) + (rng:NextNumber() < 0.5 and 180 or 0) + rng:NextNumber(-25, 25)
					place(T.cars[rng:NextInteger(1, #T.cars)], p.X, 0, p.Z, yaw, roads); carsPlaced += 1
				end
			end
			for _, endV in ipairs({ { s.a, 1 }, { s.b, -1 } }) do
				if endV[1] == W.x0 or endV[1] == W.x1 or endV[1] == W.z0 or endV[1] == W.z1 then
					local p = s.axis == "z" and Vector3.new(s.c, 0.1, endV[1] + endV[2] * 12) or Vector3.new(endV[1] + endV[2] * 12, 0.1, s.c)
					local g = part(gates, { Name = "Gate", Size = Vector3.new(2, 2, 2), CFrame = CFrame.lookAt(p, p + along * endV[2]), Transparency = 1, CanCollide = false, CanQuery = false })
					g:SetAttribute("Width", M.ROAD_W)
				end
			end
		end
	end
	report.segments, report.lamps, report.roadCars = #segments, lamps, carsPlaced

	-- 4. blocks
	local counts = {}
	for i = 1, #M.XS - 1 do
		for j = 1, #M.ZS - 1 do
			local xa, xb, za, zb = M.XS[i], M.XS[i + 1], M.ZS[j], M.ZS[j + 1]
			local inCore = xa >= M.CORE.x0 and xb <= M.CORE.x1 and za >= M.CORE.z0 and zb <= M.CORE.z1
			if not inCore then
				local c = { x0 = xa + half, x1 = xb - half, z0 = za + half, z1 = zb - half }
				local kind = blockType(c)
				counts[kind] = (counts[kind] or 0) + 1
				if BUILD[kind] then
					local m = Instance.new("Model"); m.Name = "Block_" .. kind; m.Parent = folder
					BUILD[kind](m, c, T)
				end
			end
		end
	end
	local cs = {}
	for k, v in pairs(counts) do table.insert(cs, k .. "=" .. v) end
	report.blocks = table.concat(cs, " ")

	-- 5. checkpoints at ring-road junctions (hesco + T-walls, one lane open)
	local cp = Instance.new("Folder"); cp.Name = "Checkpoints"; cp.Parent = folder
	local junctions = {}
	for _, x in ipairs(M.XS) do for _, z in ipairs({ M.CORE.z0, M.CORE.z1 }) do table.insert(junctions, Vector3.new(x, 0, z)) end end
	for _, z in ipairs(M.ZS) do for _, x in ipairs({ M.CORE.x0, M.CORE.x1 }) do if z > M.CORE.z0 and z < M.CORE.z1 then table.insert(junctions, Vector3.new(x, 0, z)) end end end
	local made = 0
	for _, jn in ipairs(junctions) do
		if rng:NextNumber() < 0.35 then
			local dir = rng:NextNumber() < 0.5 and Vector3.new(1, 0, 0) or Vector3.new(0, 0, 1)
			local across = Vector3.new(dir.Z, 0, dir.X)
			local base = jn + dir * (half + 8)
			for k = -2, 1 do kitProp("Hesco", base + across * (k * 5.2 - 4), 0, cp) end
			for k = 0, 2 do kitProp("TWall", base + dir * 6 + across * (8 + k * 6.4), math.deg(math.atan2(across.X, across.Z)) + 90, cp) end
			kitProp("Barrel", base + across * -14 + dir * 3, 0, cp)
			kitProp("CamoNet", base + dir * 10 + across * 14, 0, cp)
			made += 1
		end
	end
	report.checkpoints = made

	-- 6. perimeter quarantine wall
	local pw = Instance.new("Folder"); pw.Name = "PerimeterWall"; pw.Parent = folder
	local function wallLinePanels(a, b) -- old concrete panels (unused)
		local dir = (b - a).Unit
		local len = (b - a).Magnitude
		local n = math.ceil(len / 24)
		for k = 0, n - 1 do
			local p = a + dir * ((k + 0.5) * len / n)
			local panel = part(pw, { Name = "WallPanel", Size = Vector3.new(len / n + 0.1, 14, 1.6), CFrame = CFrame.lookAt(p + Vector3.new(0, 7, 0), p + Vector3.new(0, 7, 0) + Vector3.new(dir.Z, 0, -dir.X)),
				Color = Color3.fromRGB(128 + (k % 3) * 5, 124 + (k % 3) * 5, 116), Material = Enum.Material.Concrete, CanCollide = true })
			if k % 7 == 3 then
				for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
					local sg = Instance.new("SurfaceGui"); sg.Face = face; sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; sg.PixelsPerStud = 20; sg.LightInfluence = 1; sg.Parent = panel
					local t = Instance.new("TextLabel"); t.Size = UDim2.fromScale(0.9, 0.25); t.Position = UDim2.fromScale(0.05, 0.35); t.BackgroundTransparency = 1
					t.TextScaled = true; t.Text = "QUARANTINE  -  DO NOT CROSS"; t.TextColor3 = Color3.fromRGB(200, 40, 34)
					t.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold); t.Parent = sg
				end
			end
		end
	end
	-- Perimeter of real T-walls (MapKit.TWall), panels side by side
	local function wallLine(a, b)
		local tw = kit and kit:FindFirstChild("TWall")
		if not tw then return wallLinePanels(a, b) end
		local _, ts = tw:GetBoundingBox()
		local step = math.max(ts.X, ts.Z) - 0.05
		local dir = (b - a).Unit
		local yaw = math.deg(math.atan2(-dir.Z, dir.X)) + (ts.X >= ts.Z and 0 or 90)
		local len = (b - a).Magnitude
		for d = step / 2, len, step do
			local p = a + dir * d
			local c = tw:Clone(); c:PivotTo(CFrame.new(p.X, groundY(p.X, p.Z), p.Z) * CFrame.Angles(0, math.rad(yaw), 0)); c.Parent = pw
		end
	end
	wallLine(Vector3.new(W.x0 + 1, 0, W.z0 + 1), Vector3.new(W.x1 - 1, 0, W.z0 + 1))
	wallLine(Vector3.new(W.x1 - 1, 0, W.z0 + 1), Vector3.new(W.x1 - 1, 0, W.z1 - 1))
	wallLine(Vector3.new(W.x1 - 1, 0, W.z1 - 1), Vector3.new(W.x0 + 1, 0, W.z1 - 1))
	wallLine(Vector3.new(W.x0 + 1, 0, W.z1 - 1), Vector3.new(W.x0 + 1, 0, W.z0 + 1))

	holder:Destroy()
	local parts = 0
	for _, d in ipairs(folder:GetDescendants()) do if d:IsA("BasePart") then parts += 1 end end
	report.parts = parts
	return report
end

return M
