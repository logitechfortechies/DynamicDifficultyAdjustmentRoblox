--!native
-- HighwayLand (ServerStorage, Dec 22 2026): the land beside Tokoyo Death Highway as smooth Terrain.
-- One height function for the whole road, so hills run on from chunk to chunk, trees stand on the ground and the
-- lots of the buildings are cut flat into the slope. Chunks are written in slices (no hitch) and wiped when they leave.
--   L.height(x, z)                -- ground height at a world point (uses the lots of the live chunks)
--   L.begin(idx, zCenter, biome, kmOffset, lots)   -- register a chunk: lots = { [1] = {depth, half} or nil, [-1] = ... }
--   L.write(idx), L.clear(idx), L.clearAll()

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Cfg = require(ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("HighwayConfig"))
local Terrain = workspace.Terrain
local L = {}
local MAT = Enum.Material
local AIR = MAT.Air
local G, LEN = Cfg.GROUND_Y, Cfg.CHUNK_LEN
local EDGE = Cfg.ROAD_WIDTH * 0.5 + Cfg.SHOULDER_WIDTH -- 40
local OUT = 304   -- how far from the middle of the road the land goes
local IN = 28     -- it starts under the hard shoulder
local BOT = -8
local noise, clamp, floor, abs, max, min = math.noise, math.clamp, math.floor, math.abs, math.max, math.min

-- hill = how high the land climbs, near = studs of flat verge, rough = small bumps; top / slope / rock = what it is made of
local LOOK = {
	ShimokawaPass       = { hill = 78, near = 22, rough = 1.6, top = MAT.LeafyGrass, slope = MAT.Ground, rock = MAT.Rock, patch = MAT.Snow, patchAt = 0.16 },
	AsahikawaIndustrial = { hill = 34, near = 60, rough = 1.0, top = MAT.Ground, slope = MAT.Mud, rock = MAT.Slate, patch = MAT.Grass, patchAt = 0.05 },
	TohokuAutumnGorge   = { hill = 96, near = 16, rough = 1.8, top = MAT.LeafyGrass, slope = MAT.Ground, rock = MAT.Rock, patch = MAT.Grass, patchAt = 0.0 },
	SendaiStormViaduct  = { hill = 40, near = 46, rough = 1.2, top = MAT.Grass, slope = MAT.Mud, rock = MAT.Slate, patch = MAT.Mud, patchAt = 0.12 },
	KantoDeadSuburbs    = { hill = 12, near = 110, rough = 0.7, top = MAT.Grass, slope = MAT.Ground, rock = MAT.Slate, patch = MAT.Ground, patchAt = 0.08 },
	ShutoBloodMoonRing  = { hill = 6, near = 150, rough = 0.4, top = MAT.Ground, slope = MAT.Ground, rock = MAT.Slate, patch = MAT.Concrete, patchAt = 0.02 },
	TokyoBayBarrierZero = { hill = 5, near = 160, rough = 0.4, top = MAT.Ground, slope = MAT.Ground, rock = MAT.Slate, patch = MAT.Concrete, patchAt = 0.0 },
}
-- (the ground, mud and rock textures are dark by themselves, so their tints are light)
local COLORS = {
	ShimokawaPass       = { LeafyGrass = Color3.fromRGB(86, 92, 72), Ground = Color3.fromRGB(197, 180, 159), Rock = Color3.fromRGB(210, 210, 215), Snow = Color3.fromRGB(190, 194, 202) },
	AsahikawaIndustrial = { Ground = Color3.fromRGB(206, 189, 163), Mud = Color3.fromRGB(180, 154, 129), Grass = Color3.fromRGB(92, 96, 68), Slate = Color3.fromRGB(197, 197, 202) },
	TohokuAutumnGorge   = { LeafyGrass = Color3.fromRGB(122, 88, 50), Ground = Color3.fromRGB(223, 167, 120), Rock = Color3.fromRGB(223, 210, 197), Grass = Color3.fromRGB(112, 100, 56) },
	SendaiStormViaduct  = { Grass = Color3.fromRGB(78, 88, 66), Mud = Color3.fromRGB(167, 150, 133), Slate = Color3.fromRGB(184, 193, 206) },
	KantoDeadSuburbs    = { Grass = Color3.fromRGB(94, 94, 66), Ground = Color3.fromRGB(215, 197, 172), Slate = Color3.fromRGB(197, 197, 202) },
	ShutoBloodMoonRing  = { Ground = Color3.fromRGB(189, 176, 167), Concrete = Color3.fromRGB(236, 232, 223), Slate = Color3.fromRGB(176, 172, 180) },
	TokyoBayBarrierZero = { Ground = Color3.fromRGB(180, 172, 167), Concrete = Color3.fromRGB(223, 219, 215), Slate = Color3.fromRGB(172, 167, 176) },
}

local live = {} -- idx -> { z, look, lots, maxY }
local colored
local function smooth(x, a, b)
	local t = clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function rise(chunk, x, z)
	local look = chunk.look
	local side = x > 0 and 1 or -1
	local d = abs(x) - EDGE
	local gz = z - chunk.zShift -- a coordinate that keeps running when the world is moved back to the start
	local sx = x + side * 700
	local big = noise(gz / 310, side * 7.3, chunk.seed) * 0.9 + 0.55
	local mid = noise(sx / 120, gz / 120, 3.1 + chunk.seed)
	local fine = noise(sx / 34, gz / 34, 9.7)
	local climb = smooth(d, look.near, 235)
	local h = climb * look.hill * clamp(big, 0.18, 1.35) + climb * mid * look.hill * 0.42
	h += (mid * 2.2 + fine * 1.5) * look.rough * smooth(d, 3, 26)
	-- a shallow ditch along the road
	h -= 1.6 * math.exp(-((d - 9) / 4) ^ 2)
	local lot = chunk.lots[side]
	if lot then -- cut flat for the building, eased back into the hill
		local dz = max(abs(z - chunk.z) - lot.half, d - lot.depth)
		h *= smooth(dz, 2, 44)
		h -= 1.5 * (1 - smooth(max(abs(z - chunk.z) - lot.half + 15, d - lot.depth + 3), -5, 0)) * smooth(d, 0, 5) -- under the asphalt
	end
	local ax = abs(x)
	if chunk.bridgeZ then -- banks that carry the road over ours
		h = max(h, 24.2 * smooth(ax, 56, 74) * (1 - smooth(abs(z - chunk.bridgeZ), 13, 46)))
	end
	if chunk.tunnelZ and z < chunk.tunnelZ then -- the mountain behind the rest stop
		local back = chunk.tunnelZ - z
		local hill = (43 + mid * 7) * (1 - 0.45 * smooth(d, 110, 250))
		if ax > 60 then hill *= smooth(back, (ax - 60) * 0.35 - 10, (ax - 60) * 0.35 + 30) end
		h = max(h, hill)
	end
	if chunk.backZ and z > chunk.backZ then -- the same mountain, behind the place where the road starts
		local back = z - chunk.backZ
		local hill = (43 + mid * 7) * (1 - 0.45 * smooth(d, 110, 250))
		if ax > 60 then hill *= smooth(back, (ax - 60) * 0.35 - 10, (ax - 60) * 0.35 + 30) end
		h = max(h, hill)
	end
	if h < -1.5 then h = max(-1.5 + (h + 1.5) * 0.25, -5) end -- a valley, never deeper than the terrain goes
	return h
end

local function chunkAt(z)
	local i = floor((-z) / LEN + 0.5)
	return live[i] or live[i - 1] or live[i + 1]
end

function L.height(x, z)
	local c = chunkAt(z)
	if not c or abs(x) < EDGE then return G end
	return G - 0.35 + rise(c, x, z)
end

function L.begin(idx, zCenter, biome, kmOffset, lots, opts)
	local id = biome.id
	live[idx] = { z = zCenter, look = LOOK[id] or LOOK.ShimokawaPass, lots = lots or {}, zShift = kmOffset * Cfg.STUDS_PER_KM, seed = 0.37, idx = idx, bridgeZ = opts and opts.bridgeZ, tunnelZ = opts and opts.tunnelZ, backZ = opts and opts.backZ }
	if colored ~= id then
		colored = id
		for name, col in pairs(COLORS[id] or {}) do pcall(function() Terrain:SetMaterialColor(MAT[name], col) end) end
	end
end

local SLICE = 48 -- studs of road per write
local function grass(m) return m == Enum.Material.Grass or m == Enum.Material.LeafyGrass end
local function onLot(c, side, ax, z) -- under a paved lot nothing grows
	local lot = c.lots and c.lots[side]
	return lot and abs(z - c.z) < lot.half + 1 and ax < EDGE + lot.depth
end
local function writeSlice(c, side, z0)
	local look = c.look
	local nx, nz = (OUT - IN) / 4, SLICE / 4
	local hs, top = table.create(nx * nz), G
	for ix = 1, nx do
		local ax = IN + (ix - 0.5) * 4
		for iz = 1, nz do
			local z = z0 + (iz - 0.5) * 4
			local h
			if (c.tunnelZ and z < c.tunnelZ and ax < 32) or (c.backZ and z > c.backZ and ax < 32) then h = G - 3.4
			elseif ax < EDGE - 4 then h = G - 3.4 elseif ax < EDGE then h = G - 1.9 else h = G - 0.35 + rise(c, side * ax, z) end
			hs[(ix - 1) * nz + iz] = h
			if h > top then top = h end
		end
	end
	local ny = math.ceil((top + 4 - BOT) / 4)
	local mats, occ = table.create(nx), table.create(nx)
	for ix = 1, nx do
		local col = side > 0 and ix or (nx + 1 - ix)
		local mx, ox = table.create(ny), table.create(ny)
		for iy = 1, ny do mx[iy] = table.create(nz, AIR) ox[iy] = table.create(nz, 0) end
		for iz = 1, nz do
			local h = hs[(col - 1) * nz + iz]
			local h2 = hs[(min(col + 1, nx) - 1) * nz + iz]
			local h3 = hs[(col - 1) * nz + min(iz + 1, nz)]
			local steep = max(abs(h2 - h), abs(h3 - h))
			local ax = IN + (col - 0.5) * 4
			local p = noise(ax / 46, (z0 + iz * 4 - c.zShift) / 46, 21.5 + side)
			local m = look.top
			if steep > 4.6 then m = look.rock elseif steep > 2.7 then m = look.slope elseif p > look.patchAt + 0.12 then m = look.patch end
			local up = (h - 2 - BOT) / 4 -- measured: the surface lies 2 studs + 4 x occupancy above the cell
			local full = floor(up)
			for iy = 1, min(full, ny) do mx[iy][iz] = (iy < full - 1) and look.rock or m ox[iy][iz] = 1 end
			local part = up - full
			if grass(m) and onLot(c, side, ax, z0 + (iz - 0.5) * 4) then m = Enum.Material.Ground if full >= 1 and full <= ny then mx[full][iz] = m end end
			if part > 0.02 and full + 1 <= ny then mx[full + 1][iz] = m ox[full + 1][iz] = part end
		end
		mats[ix], occ[ix] = mx, ox
	end
	local xa, xb = side > 0 and IN or -OUT, side > 0 and OUT or -IN
	Terrain:WriteVoxels(Region3.new(Vector3.new(xa, BOT, z0), Vector3.new(xb, BOT + ny * 4, z0 + SLICE)), 4, mats, occ)
	if BOT + ny * 4 > (c.maxY or 0) then c.maxY = BOT + ny * 4 end
end

function L.write(idx, fast)
	local c = live[idx]
	if not c then return end
	for z0 = c.z - LEN / 2, c.z + LEN / 2 - SLICE, SLICE do
		for _, side in ipairs({ -1, 1 }) do
			if live[idx] ~= c then return end
			writeSlice(c, side, z0)
			if not fast then task.wait() end
		end
	end
	c.done = true
end

-- closes the hill over the tunnel tube
function L.capTunnel(idx)
	local c = live[idx]
	if not (c and c.tunnelZ) then return end
	Terrain:FillBlock(CFrame.new(0, G + 36.5, c.tunnelZ - 46), Vector3.new(68, 15, 88), c.look.top)
	c.maxY = max(c.maxY or 0, 60)
end

function L.capBack(idx)
	local c = live[idx]
	if not (c and c.backZ) then return end
	Terrain:FillBlock(CFrame.new(0, G + 36.5, c.backZ + 46), Vector3.new(68, 15, 88), c.look.top)
	c.maxY = max(c.maxY or 0, 60)
end

function L.clear(idx)
	local c = live[idx]
	if not c then return end
	live[idx] = nil
	local top = (c.maxY or 120) + 4
	for _, side in ipairs({ -1, 1 }) do
		local xa, xb = side > 0 and IN or -OUT, side > 0 and OUT or -IN
		Terrain:FillRegion(Region3.new(Vector3.new(xa, BOT, c.z - LEN / 2), Vector3.new(xb, BOT + math.ceil((top - BOT) / 4) * 4, c.z + LEN / 2)), 4, AIR)
	end
end

function L.clearAll()
	table.clear(live)
	Terrain:Clear()
end

return L

-- (loop 8) Dec 24 2026
