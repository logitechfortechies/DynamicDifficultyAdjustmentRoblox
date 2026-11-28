-- WardDowntown (edit-time): 上川 KAMIKAWA, the packed downtown of the Shimokawa Ward (Nov 21 2026).
-- Replaces the copied city pack with our own kit on a tight Tokyo / Osaka grid: narrow streets,
-- 4-6 stud back alleys, pencil buildings shoulder to shoulder, a covered shotengai, a yokocho
-- lantern lane, wires everywhere, wrecked cars and police lines (Resident Evil night streets).
--   local D = require(game.ServerStorage.WardDowntown:Clone())
--   D.clear()        -- moves the copied downtown folders into ServerStorage._Removed, levels the ground
--   D.build()        -- streets, blocks, landmarks, dressing -> workspace.WardDistricts.Kamikawa
-- Ground G = 3 (WardBuilder). Block interiors are terrain at G - 0.6; streets are Parts on top.

local WK = require(script.Parent.WardKit)
local WB = require(script.Parent.WardBuilder)
local OK = require(script.Parent.OwnKit)
local CollectionService = game:GetService("CollectionService")

local D = {}
local M = Enum.Material
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
local G = WB.G

-- ------------------------------------------------------------------ grid
-- N-S streets (x centre). walk = sidewalk width each side. River Rd only has the east walk.
D.NS = {
	{ name = "RiverRd", x = -217, road = 10, walk = 3, z0 = -336, z1 = 300, west = true },
	{ name = "Nishi", x = -144, road = 16, walk = 5 },
	{ name = "Kamiyama", x = -70, road = 10, walk = 4 },
	{ name = "Ginza", x = 0, road = 16, walk = 0, arcade = true, from = 2 },
	{ name = "Chuo", x = 74, road = 16, walk = 5 },
	{ name = "Higashi", x = 150, road = 12, walk = 4, z1 = 305 },
}
-- E-W streets (z centre), west to east from River Rd's east road edge. -Z is north (Kamiyama hill,
-- the clinic, the EVAC LZ); +Z is south (the Ward Office, the convoy side, the old bridge).
D.EW = {
	{ name = "Kitamachi-dori", z = -309, road = 10, walk = 4, x1 = 200 },
	{ name = "Byoin-dori", z = -182, road = 12, walk = 4, x1 = 160 },
	{ name = "Sanchome", z = -114, road = 10, walk = 4, x1 = 160 },
	{ name = "Hoshizora-dori", z = -40, road = 18, walk = 6, x1 = 205 },
	{ name = "Nichome", z = 34, road = 10, walk = 4, x1 = 160 },
	{ name = "Kuyakusho-dori", z = 106, road = 14, walk = 5, x1 = 200 },
	{ name = "Ichome", z = 178, road = 10, walk = 4, x1 = 160 },
	{ name = "Yokocho", z = 241, road = 8, walk = 0, x1 = 140, lane = true },
	{ name = "Ohashi-dori", z = 277, road = 14, walk = 5, x1 = 160 },
}
D.X0 = -212 -- River Rd east road edge: where the E-W streets start
D.EAST = 200 -- east edge of the downtown (Hoshizora's buildings start at x 205)
D.SOUTH = -338

local function half(s) return s.road / 2 + s.walk end

-- ------------------------------------------------------------------ palettes
local PAL = {
	commercial = { { "WK_Zakkyo_A", 5 }, { "WK_Zakkyo_B", 4 }, { "WK_ShopTall", 3 }, { "WK_ShopLow", 1 } },
	arcade = { { "WK_ShopLow", 4 }, { "WK_Zakkyo_B", 3 }, { "WK_Zakkyo_A", 3 }, { "WK_ShopTall", 2 } },
	office = { { "WK_Office", 3 }, { "WK_Zakkyo_A", 3 }, { "WK_ShopTall", 2 }, { "WK_Zakkyo_B", 2 }, { "WK_Mansion", 1 } },
	mixed = { { "WK_Zakkyo_A", 3 }, { "WK_Zakkyo_B", 3 }, { "WK_Walkup_A", 3 }, { "WK_ShopLow", 2 }, { "WK_Mansion", 2 }, { "WK_Walkup_B", 1 } },
	resid = { { "WK_Walkup_A", 4 }, { "WK_Walkup_B", 3 }, { "WK_House", 3 }, { "WK_Mansion", 2 }, { "WK_ShopLow", 1 }, { "WK_Zakkyo_B", 1 } },
	lane = { { "WK_ShopLow", 5 }, { "WK_House", 2 }, { "WK_Zakkyo_B", 2 } },
}

local TINTS = {
	WK_Walkup_A = { { Brick = rgb(124, 66, 50) }, { Brick = rgb(156, 104, 74) }, { Brick = rgb(96, 58, 50) }, { Brick = rgb(176, 136, 96) } },
	WK_Walkup_B = { { Tile = rgb(205, 200, 188) }, { Tile = rgb(176, 166, 146) }, { Tile = rgb(148, 152, 158) }, { Tile = rgb(196, 176, 160) } },
	WK_House = { { Siding = rgb(206, 192, 160), Roof = rgb(60, 64, 72) }, { Siding = rgb(184, 192, 200), Roof = rgb(92, 52, 42) },
		{ Siding = rgb(214, 204, 190), Roof = rgb(46, 70, 84) }, { Siding = rgb(150, 140, 120), Roof = rgb(60, 64, 72) } },
	WK_ShopTall = { { Concrete = rgb(150, 147, 140) }, { Concrete = rgb(104, 106, 114) }, { Concrete = rgb(170, 158, 146) }, { Concrete = rgb(70, 74, 86) },
		{ Concrete = rgb(200, 198, 192) }, { Concrete = rgb(124, 98, 84) } },
	WK_ShopLow = { { Plaster = rgb(212, 202, 182) }, { Plaster = rgb(160, 150, 138) }, { Plaster = rgb(196, 186, 196) }, { Plaster = rgb(120, 110, 100) },
		{ Plaster = rgb(178, 190, 186) } },
	WK_Zakkyo_A = { { Tile = rgb(205, 200, 188) }, { Tile = rgb(150, 154, 160) }, { Tile = rgb(120, 124, 130) }, { Tile = rgb(232, 232, 228) },
		{ Tile = rgb(92, 96, 104) }, { Tile = rgb(140, 110, 96) }, { Tile = rgb(110, 84, 70) }, { Tile = rgb(168, 178, 170) },
		{ Tile = rgb(184, 160, 120) }, { Tile = rgb(70, 74, 82) }, { Tile = rgb(196, 176, 160) }, { Tile = rgb(126, 140, 150) } },
	WK_Zakkyo_B = { { Tile = rgb(210, 210, 204), Cloth = rgb(150, 24, 24) }, { Tile = rgb(110, 116, 124), Cloth = rgb(24, 90, 50) },
		{ Tile = rgb(168, 150, 130), Cloth = rgb(30, 42, 90) }, { Tile = rgb(84, 88, 96), Cloth = rgb(200, 120, 20) },
		{ Tile = rgb(60, 62, 68), Cloth = rgb(180, 30, 30) }, { Tile = rgb(230, 228, 220), Cloth = rgb(40, 40, 44) },
		{ Tile = rgb(132, 96, 78), Cloth = rgb(30, 100, 120) }, { Tile = rgb(150, 160, 150), Cloth = rgb(120, 20, 60) } },
	WK_Mansion = { { Tile = rgb(214, 206, 190) }, { Tile = rgb(170, 174, 180) }, { Tile = rgb(236, 234, 228) }, { Tile = rgb(140, 130, 120) },
		{ Tile = rgb(160, 118, 96) }, { Tile = rgb(118, 124, 132) }, { Tile = rgb(196, 188, 178) } },
	WK_Office = { { Trim = rgb(188, 185, 176), Glass = rgb(58, 78, 88) }, { Trim = rgb(110, 114, 122), Glass = rgb(40, 52, 70) },
		{ Trim = rgb(60, 64, 72), Glass = rgb(70, 84, 72) } },
}

-- re-tints already placed buildings from the palettes above (no rebuild)
function D.recolor(rnd)
	local n = 0
	for _, m in ipairs(WB.root("Kamikawa").Buildings:GetDescendants()) do
		if m:IsA("Model") and m:GetAttribute("Piece") and m:FindFirstChild("Visual") then
			local t = TINTS[m:GetAttribute("Piece")]
			if t then
				local tint = t[rnd:NextInteger(1, #t)]
				for _, p in ipairs(m.Visual:GetChildren()) do
					local c = tint[p:GetAttribute("Group")]
					if c then p.Color = c end
				end
				n += 1
			end
		end
	end
	return n
end

local function tintFor(rnd, piece)
	local t = TINTS[piece]
	return t and t[rnd:NextInteger(1, #t)] or nil
end

-- fills a frontage a..b (along axis) with pieces from a palette; pieces deeper than maxD are skipped.
-- gaps: "tight" (shopfronts wall to wall) or "mixed" (slits and 4-6 stud passages between buildings)
local function fillRow(parent, axis, fixed, side, a, b, pal, rnd, maxD, gaps, force)
	local seq, cur = {}, a
	local list = PAL[pal]
	local first = force
	while true do
		local remain = b - cur
		local cand, tot = {}, 0
		for _, e in ipairs(list) do
			local ft = WK.FOOT[e[1]]
			if ft.D <= maxD and (ft.x1 - ft.x0) <= remain + 0.01 then
				table.insert(cand, e)
				tot += e[2]
			end
		end
		if #cand == 0 then break end
		local pick
		if first and WK.FOOT[first].D <= maxD and (WK.FOOT[first].x1 - WK.FOOT[first].x0) <= remain then
			pick = first
		else
			local r = rnd:NextNumber() * tot
			for _, e in ipairs(cand) do
				r -= e[2]
				if r <= 0 then pick = e[1] break end
			end
			pick = pick or cand[#cand][1]
		end
		first = nil
		local ft = WK.FOOT[pick]
		local w = ft.x1 - ft.x0
		local g = rnd:NextNumber()
		local gap
		if gaps == "tight" then
			gap = g < 0.85 and 0 or 1
		else
			gap = g < 0.55 and 0 or (g < 0.86 and rnd:NextInteger(1, 2) or rnd:NextInteger(4, 6))
		end
		table.insert(seq, { pick, gap, { tint = tintFor(rnd, pick) } })
		cur += w + gap
	end
	if #seq == 0 then return {} end
	local lastGap = seq[#seq][2]
	local leftover = b - (cur - lastGap)
	local start = a + math.floor(leftover / 2)
	local placed = WB.row(parent, axis, fixed, side, start, b, seq, rnd)
	return placed
end

-- ------------------------------------------------------------------ clear + ground
local function pivotOf(inst)
	if inst:IsA("BasePart") then return inst.Position end
	if inst:IsA("Model") then return inst:GetPivot().Position end
	return nil
end

local function splitMove(f, dst, pred)
	local n = 0
	for _, ch in ipairs(f:GetChildren()) do
		local p = pivotOf(ch)
		if p then
			if pred(p) then ch.Parent = dst n += 1 end
		elseif ch:IsA("Folder") then
			n += splitMove(ch, dst, pred)
		end
	end
	return n
end

-- the copied downtown goes to ServerStorage._Removed (deleted for good once the ward is signed off)
function D.clear()
	local bin = game.ServerStorage:FindFirstChild("_Removed") or Instance.new("Folder")
	bin.Name = "_Removed"
	bin.Parent = game.ServerStorage
	local log = {}
	for _, n in ipairs({ "BUILDING", "Traffic", "StreetAcc", "1-NewSidewalk", "5-JapaneseShop", "Sakura Garden", "Vechiles", "ZEN POND" }) do
		local f = workspace:FindFirstChild(n)
		if f then
			f.Parent = bin
			table.insert(log, n)
			task.wait()
		end
	end
	-- the old town still stands on its road parts until it is rebuilt: only the downtown half goes
	for _, n in ipairs({ "ROAD", "Trees" }) do
		local f = workspace:FindFirstChild(n)
		if f then
			local dst = bin:FindFirstChild(n) or Instance.new("Folder")
			dst.Name = n
			dst.Parent = bin
			local c = splitMove(f, dst, function(p) return p.X > -236 end)
			table.insert(log, n .. " x>-236: " .. c)
			task.wait()
		end
	end
	return table.concat(log, ", ")
end

-- level a rectangle so the terrain renders at G and the street slabs (top G + 0.05) show.
-- Nov 27: the old G - 0.6 top left the [0,4] voxel layer at occupancy 0.6, which renders and
-- raycasts at y 4.00 and buried every road. Now: air from y 0 (empties that layer), then pavement
-- with its top at G - 2 = 1 (occupancy 0.25), the same as Hoshizora and Sakuragaoka.
function D.groundFill(x0, x1, z0, z1)
	local T = workspace.Terrain
	for x = x0, x1 - 1, 120 do
		for z = z0, z1 - 1, 120 do
			local sx, sz = math.min(120, x1 - x), math.min(120, z1 - z)
			local cx, cz = x + sx / 2, z + sz / 2
			T:FillBlock(CFrame.new(cx, G - 3 + 75, cz), Vector3.new(sx, 150, sz), M.Air)
			T:FillBlock(CFrame.new(cx, G - 2 - 14, cz), Vector3.new(sx, 28, sz), M.Pavement)
			task.wait()
		end
	end
end

function D.ground()
	local T = workspace.Terrain
	D.groundFill(-228, 200, -340, 268)
	D.groundFill(-228, 156, 268, 300)
	-- the embankment face down to the east promenade (-30)
	T:FillBlock(CFrame.new(-226, -14.3, -20), Vector3.new(4, 34, 640), M.Concrete)
end

-- ------------------------------------------------------------------ streets
local function crosses(n, i)
	local e = D.EW[i]
	if n.west then return true end
	if n.from and i < n.from then return false end
	return n.x < e.x1
end
D.crosses = crosses

function D.xBlocks()
	local t = {}
	for j = 1, #D.NS - 1 do
		local a, b = D.NS[j], D.NS[j + 1]
		table.insert(t, { a.x + a.road / 2 + a.walk, b.x - half(b) })
	end
	local last = D.NS[#D.NS]
	table.insert(t, { last.x + half(last), D.EAST })
	return t
end

function D.zBlocks()
	local t = { { D.SOUTH, D.EW[1].z - half(D.EW[1]) } }
	for i = 1, #D.EW - 1 do
		table.insert(t, { D.EW[i].z + half(D.EW[i]), D.EW[i + 1].z - half(D.EW[i + 1]) })
	end
	return t
end

local ARCADE_PAVE = rgb(150, 144, 136)
local LANE = rgb(72, 70, 68)

function D.streets(d)
	local NS, EW = D.NS, D.EW
	for i, e in ipairs(EW) do
		if e.skip then continue end -- drawn by a neighbouring district
		local cuts = {}
		for _, n in ipairs(NS) do
			if not n.west and crosses(n, i) then
				table.insert(cuts, { n.x - n.road / 2, n.x + n.road / 2 })
			end
		end
		local opts = { cuts = { [-1] = cuts, [1] = cuts } }
		if e.lane then
			opts = { noLines = true, mat = M.Pavement, col = LANE }
		end
		WB.street(d, "x", e.z, D.X0, e.x1, e.road, e.walk, opts)
		-- zebras either side of every crossing
		if not e.lane then
			for _, n in ipairs(NS) do
				if crosses(n, i) and not n.arcade then
					for _, s in ipairs({ -1, 1 }) do
						local p = n.x + s * (half(n) + 3.2)
						if p > D.X0 + 3 and p < e.x1 - 3 then WB.zebra(d, "x", e.z, p, e.road) end
					end
				end
			end
		end
	end
	for _, n in ipairs(NS) do
		if n.west then
			local cuts = {}
			for _, e in ipairs(EW) do
				if e.walk > 0 or e.lane then table.insert(cuts, { e.z - e.road / 2, e.z + e.road / 2 }) end
			end
			WB.street(d, "z", n.x, n.z0, n.z1, n.road, n.walk, { cuts = { [1] = cuts }, noWalk = { [-1] = true } })
		else
			local idx = {}
			for i = 1, #EW do if crosses(n, i) then table.insert(idx, i) end end
			for k = 1, #idx - 1 do
				local ea, eb = EW[idx[k]], EW[idx[k + 1]]
				local za, zb = ea.z + half(ea), eb.z - half(eb)
				if n.arcade then
					WB.slab(d.Streets, "Arcade", n.x, (za + zb) / 2, n.road, zb - za, G + 0.3, 1.4, M.Pavement, ARCADE_PAVE)
					for _, sx in ipairs({ -1, 1 }) do
						WB.slab(d.Streets, "ArcadeEdge", n.x + sx * (n.road / 2 - 0.6), (za + zb) / 2, 1.2, zb - za, G + 0.34, 1.4, M.Granite, rgb(96, 94, 90))
					end
				else
					WB.street(d, "z", n.x, za, zb, n.road, n.walk)
					if n.road >= 10 then
						for _, s in ipairs({ -1, 1 }) do
							local e2 = s < 0 and ea or eb
							local p = e2.z - s * (half(e2) + 3.2)
							if not e2.lane then WB.zebra(d, "z", n.x, p, n.road) end
						end
					end
				end
			end
			if n.z1 and (D.ROOT or "Kamikawa") == "Kamikawa" then
				local eb = EW[idx[#idx]]
				WB.street(d, "z", n.x, eb.z + half(eb), n.z1, n.road, n.walk)
				-- joins Sakuragaoka's first lane (z 300, from x 160)
				WB.street(d, "x", 300, n.x + n.road / 2, 160.5, 10, 0, { noLines = true })
			end
		end
	end
	-- the lane through the deep block west of the hospital
	if (D.ROOT or "Kamikawa") == "Kamikawa" then
		local xb = D.xBlocks()[2]
		WB.street(d, "x", -246, xb[1] - 0.5, xb[2] + 0.5, 8, 0, { noLines = true, mat = M.Pavement, col = LANE })
	end
end

-- ------------------------------------------------------------------ blocks
-- row spec: { axis, fixed, side, a, b, palette, maxD, gaps, force }
local function ew2(xr, zr, pS, pN, dS, dN, gS, gN, fS, fN)
	return {
		{ "x", zr[1], 1, xr[1], xr[2], pS, dS or 22, gS or "mixed", fS },
		{ "x", zr[2], -1, xr[1], xr[2], pN, dN or 22, gN or "mixed", fN },
	}
end
local function ns2(xr, zr, pW, pE, dW, dE, gW, gE, fW, fE)
	return {
		{ "z", xr[1], 1, zr[1], zr[2], pW, dW or 22, gW or "mixed", fW },
		{ "z", xr[2], -1, zr[1], zr[2], pE, dE or 22, gE or "mixed", fE },
	}
end

-- zi: 1 south strip, 2 hospital row (Minami..Byoin), 3..8 the blocks up to Ichome, 8 backs on the
-- yokocho, 9 the strip on Ohashi-dori. xi: 1 riverside .. 6 east of Higashi-dori
function D.rowsFor(xi, zi, xr, zr)
	if zi == 1 then return { { "x", zr[2], -1, xr[1], xr[2], "resid", 20, "mixed" } } end
	if zi == 9 then return { { "x", zr[2], -1, xr[1], xr[2], "mixed", 20, "mixed" } } end
	if xi == 1 then
		if zi == 4 then return "park" end
		if zi == 5 then return "works" end
		return ns2(xr, zr, "mixed", "commercial", 22, 22, "mixed", "tight")
	elseif xi == 2 or xi == 5 then
		if zi == 2 then
			if xi == 5 then return "plaza" end
			local mid = (zr[1] + zr[2]) / 2
			local r = ew2(xr, zr, "resid", "mixed")
			table.insert(r, { "x", mid - 4, -1, xr[1], xr[2], "resid", 22, "mixed" })
			table.insert(r, { "x", mid + 4, 1, xr[1], xr[2], "lane", 22, "tight" })
			return r
		elseif zi == 3 then return ew2(xr, zr, xi == 5 and "commercial" or "mixed", "mixed", 22, 22, "mixed", "mixed", xi == 5 and "WK_ShopLow" or nil)
		elseif zi == 7 and xi == 5 then return "wardoffice"
		elseif zi == 4 then return ew2(xr, zr, "mixed", xi == 5 and "office" or "commercial", xi == 5 and 18 or 22, xi == 5 and 28 or 22, "mixed", "tight", nil, xi == 5 and "WK_Office" or nil)
		elseif zi == 5 then return ew2(xr, zr, "office", "commercial", 28, 18, "tight", "mixed", "WK_Office", nil)
		elseif zi == 6 then return ew2(xr, zr, "mixed", "commercial", 22, 22, "mixed", "tight")
		elseif zi == 7 then return ew2(xr, zr, "resid", "resid")
		else return ew2(xr, zr, "resid", "lane", 22, 20, "mixed", "tight") end
	elseif xi == 3 then
		if zi == 2 then return { { "z", xr[1], 1, zr[1], zr[2], "mixed", 22, "mixed" } } end
		if zi == 4 then
			-- the koban takes the corner of Kamiyama-dori and Hoshizora-dori
			local r = ns2(xr, zr, "mixed", "arcade", 22, 22, "mixed", "tight")
			r[1][5] = zr[2] - 14
			return r
		end
		return ns2(xr, zr, zi >= 7 and "resid" or "mixed", "arcade", 22, 22, "mixed", "tight")
	elseif xi == 4 then
		if zi == 2 then return "hospital" end
		if zi == 4 or zi == 5 or zi == 6 then
			return ns2(xr, zr, "arcade", "office", 21, 28, "tight", "mixed", nil, "WK_Office")
		end
		return ns2(xr, zr, "arcade", "commercial", 22, 22, "tight", "tight")
	else
		return { { "z", xr[1], 1, zr[1], zr[2], zi <= 5 and "commercial" or "mixed", 28, "mixed" } }
	end
end

function D.blocks(d, rnd, progress)
	local B = Instance.new("Folder")
	B.Name = "Buildings"
	B.Parent = d
	local placed, specials = {}, {}
	local xs, zs = D.xBlocks(), D.zBlocks()
	for zi, zr in ipairs(zs) do
		for xi, xr in ipairs(xs) do
			local plan = D.rowsFor(xi, zi, xr, zr)
			if type(plan) == "string" then
				specials[plan] = { xr = xr, zr = zr }
			else
				local f = Instance.new("Folder")
				f.Name = ("Block_%d_%d"):format(xi, zi)
				f.Parent = B
				for _, r in ipairs(plan) do
					local list = fillRow(f, r[1], r[2], r[3], r[4], r[5], r[6], rnd, r[7], r[8], r[9])
					for _, m in ipairs(list) do
						m:SetAttribute("Street", r[1] .. ":" .. r[2] .. ":" .. r[3])
						table.insert(placed, m)
					end
				end
				if progress then progress(("blocks %d/%d"):format((zi - 1) * #xs + xi, #xs * #zs)) end
				task.wait()
			end
		end
	end
	return placed, specials
end

-- ------------------------------------------------------------------ helpers
local function folder(parent, name)
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
local function groundY(x, z, fallback)
	local root = WB.root(D.ROOT or "Kamikawa")
	groundParams.FilterDescendantsInstances = { workspace.Terrain, root:FindFirstChild("Streets") or workspace.Terrain, root:FindFirstChild("Hospital") or workspace.Terrain, root:FindFirstChild("HospitalPlaza") or workspace.Terrain }
	local r = workspace:Raycast(Vector3.new(x, G + 6, z), Vector3.new(0, -14, 0), groundParams)
	return r and r.Position.Y or (fallback or G)
end
D.groundY = groundY

local function light(parent, cf, range, bright, col)
	local p = Instance.new("Part")
	p.Name = "Light"
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.Transparency = 1
	p.Size = Vector3.new(0.4, 0.4, 0.4)
	p.CFrame = cf
	local pl = Instance.new("PointLight")
	pl.Range = range
	pl.Brightness = bright
	pl.Color = col
	pl.Shadows = false
	pl.Parent = p
	p.Parent = parent
	return p
end

local function signPart(parent, cf, size)
	local p = Instance.new("Part")
	p.Name = "SignFace"
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.Transparency = 1
	p.Size = size
	p.CFrame = cf
	p.Parent = parent
	return p
end

-- signs on an OwnKit piece's anchor attachments: map kind -> { text, opts }
local function ownSigns(m, map)
	local root = m.PrimaryPart
	for _, at in ipairs(root:GetChildren()) do
		if at:IsA("Attachment") then
			local spec = map[at:GetAttribute("Kind")]
			if spec then
				local p = signPart(m, root.CFrame * at.CFrame, at:GetAttribute("Size"))
				WK.sign(p, spec[1], spec[2])
			end
		end
	end
end
D.ownSigns = ownSigns

local CAR_PAINT = { rgb(232, 232, 228), rgb(178, 180, 184), rgb(26, 26, 28), rgb(116, 20, 24), rgb(30, 44, 80),
	rgb(232, 168, 30), rgb(40, 88, 58), rgb(206, 204, 192), rgb(140, 140, 136), rgb(60, 66, 74) }
local BURNT = { Paint = rgb(38, 34, 32), Glass = rgb(8, 8, 8), Chrome = rgb(46, 42, 38), Seat = rgb(14, 12, 10) }

local function car(parent, cf, rnd, piece)
	piece = piece or (rnd:NextNumber() < 0.2 and "AK_KeiTruck" or "WK_Sedan")
	local tint
	if rnd:NextNumber() < 0.25 then
		tint = BURNT
	else
		tint = { Paint = CAR_PAINT[rnd:NextInteger(1, #CAR_PAINT)] }
	end
	local m = WK.place(piece, cf, parent, { tint = tint })
	m:SetAttribute("Wreck", true)
	return m
end
D.car = car

-- ------------------------------------------------------------------ hospital + checkpoint plaza
function D.hospital(d, s, rnd)
	local f = folder(d, "Hospital")
	local z0, z1 = s.zr[1], s.zr[2]
	WB.slab(f, "Grounds", 11, (z0 + z1) / 2, 100, z1 - z0, G + 0.25, 1.2, M.Concrete, rgb(124, 122, 116))
	local hosp = OK.place("WK_Hospital", CFrame.new(33, G + 0.25, -241) * CFrame.Angles(0, math.rad(-90), 0), f)
	hosp.Name = "ShimokawaGeneral"
	ownSigns(hosp, {
		band = { "下川総合クリニック", { bg = rgb(240, 240, 236), fg = rgb(20, 70, 130), sub = "SHIMOKAWA GENERAL CLINIC" } },
		er = { "救急外来  EMERGENCY", { bg = rgb(176, 18, 18), fg = rgb(255, 255, 255), bright = 2 } },
		canopy = { "正面玄関  MAIN ENTRANCE", { bg = rgb(28, 58, 108), fg = rgb(255, 255, 255) } },
		roofsign = { "下川総合クリニック", { bg = rgb(20, 70, 130), fg = rgb(255, 255, 255), sub = "SHIMOKAWA GENERAL CLINIC", bright = 2 } },
		quarantine = { "隔離病棟  立入禁止", { bg = rgb(230, 190, 20), fg = rgb(10, 10, 10), sub = "QUARANTINE WARD · NO ENTRY" } },
	})
	-- service yard: parking bays, abandoned cars, the army's trucks at the ER
	for z = z0 + 8, z1 - 8, 6.5 do
		WB.slab(f, "Bay", -30, z, 12, 0.3, G + 0.27, 0.1, M.SmoothPlastic, rgb(220, 220, 212), false)
	end
	for z = z0 + 11, z1 - 11, 6.5 do
		if rnd:NextNumber() < 0.45 then
			car(f, CFrame.new(-30 + rnd:NextNumber() * 1.2, G + 0.25, z + 0.2) * CFrame.Angles(0, math.rad((rnd:NextNumber() < 0.5 and 90 or -90) + rnd:NextNumber() * 8 - 4), 0), rnd, "WK_Sedan")
		end
	end
	local hmv = OK.vehicle("LK_HMV")
	hmv:PivotTo(CFrame.new(20, G + 0.25, -292) * CFrame.Angles(0, math.rad(90), 0))
	hmv.Parent = f
	for i = 0, 3 do
		WK.place("AK_Barrier", CFrame.new(54 + i * 0.2, G + 0.25, -296 + i * 0.4) * CFrame.Angles(0, math.rad(90), 0), f)
	end
	for _, z in ipairs({ -205, -277 }) do
		for i = -1, 1 do
			WK.place("AK_Barrier", CFrame.new(56 + i * 5.2, G + 0.25, z) * CFrame.Angles(0, math.rad(rnd:NextNumber() * 10 - 5), 0), f)
		end
		WK.place("AK_Cone", CFrame.new(48, G + 0.25, z + 1.5), f)
	end
	light(f, CFrame.new(57, G + 10, -241), 30, 1.6, rgb(225, 238, 255))
	-- the fire stair up the back to the roof helipad: Kestrel 2's LZ (fire a flare from the pad)
	local st = WK.place("WK_FireStair", CFrame.new(11, G + 0.25, -223) * CFrame.Angles(0, math.rad(90), 0), f)
	st.Name = "RoofStair"
	for _, a in ipairs(st.Anchors:GetChildren()) do
		local k = a:GetAttribute("Kind")
		if k == "sign" then
			WK.sign(a, "屋上ヘリポート", { bg = rgb(20, 90, 50), fg = rgb(255, 255, 255), sub = "ROOF HELIPAD ↑", bright = 1.4, maxDist = 160 })
		elseif k == "light" then
			local pl = Instance.new("PointLight")
			pl.Range = 24
			pl.Brightness = 1.2
			pl.Color = rgb(255, 230, 190)
			pl.Shadows = false
			pl.Parent = a
		end
	end
	local roofY = G + 0.25 + 63.6
	f:SetAttribute("HelipadCenter", Vector3.new(33, roofY, -255))
	light(f, CFrame.new(33, roofY + 6, -255), 30, 0.9, rgb(255, 210, 160))
	return hosp
end

function D.plaza(d, s, rnd)
	local f = folder(d, "HospitalPlaza")
	local xr, zr = s.xr, s.zr
	local cx, cz = (xr[1] + xr[2]) / 2, (zr[1] + zr[2]) / 2
	local top = G + 0.4
	WB.slab(f, "Plaza", cx, cz, xr[2] - xr[1], zr[2] - zr[1], top, 1.4, M.Pavement, rgb(166, 162, 154))
	for z = zr[1] + 6, zr[2] - 6, 12 do
		WB.slab(f, "PaveLine", cx, z, xr[2] - xr[1] - 4, 0.6, top + 0.03, 0.1, M.Granite, rgb(118, 114, 108), false)
	end
	-- the JGSDF line: T-walls along x = 100 with a gate in front of the hospital entrance
	for z = zr[1] + 3.2, zr[2] - 3, 6.1 do
		if z < -252 or z > -230 then
			OK.place("LK_TWall", CFrame.new(100, top, z) * CFrame.Angles(0, math.rad(90), 0), f)
		end
	end
	for _, p in ipairs({ { 95, -252 }, { 95, -230 }, { 106, -245 }, { 106, -237 } }) do
		OK.place("LK_Hesco", CFrame.new(p[1], top, p[2]), f)
	end
	WK.place("AK_Sandbags", CFrame.new(93, top, -258) * CFrame.Angles(0, math.rad(-90), 0), f)
	WK.place("AK_Sandbags", CFrame.new(93, top, -224) * CFrame.Angles(0, math.rad(-90), 0), f)
	-- command post under a camo net
	OK.place("LK_CamoNet", CFrame.new(122, top, -241), f)
	WK.place("AK_FieldDesk", CFrame.new(122, top, -241) * CFrame.Angles(0, math.rad(-90), 0), f)
	WK.place("AK_Generator", CFrame.new(128, top, -232), f)
	for i = 0, 4 do
		OK.place("LK_Crate", CFrame.new(132, top + (i >= 3 and 3.9 or 0), -262 + (i % 3) * 4.2) * CFrame.Angles(0, math.rad(90), 0), f)
	end
	for _, p in ipairs({ { 118, -216, 0 }, { 126, -268, 180 } }) do
		local v = OK.vehicle("LK_HMV")
		v:PivotTo(CFrame.new(p[1], top, p[2]) * CFrame.Angles(0, math.rad(p[3]), 0))
		v.Parent = f
	end
	for _, p in ipairs({ { 104, -260 }, { 104, -222 }, { 136, -205 }, { 136, -285 }, { 112, -295 }, { 112, -197 } }) do
		OK.place("LK_LampBollard", CFrame.new(p[1], top, p[2]), f)
	end
	-- floodlight on the gate
	local mast = WB.slab(f, "FloodMast", 108, -230, 0.6, 0.6, top + 16, 16, M.Metal, rgb(60, 62, 64))
	local fl = Instance.new("SpotLight")
	fl.Face = Enum.NormalId.Left
	fl.Angle = 70
	fl.Range = 60
	fl.Brightness = 2.4
	fl.Color = rgb(230, 240, 255)
	fl.Shadows = true
	fl.Parent = mast
	return f
end

-- ------------------------------------------------------------------ Sakura Park (riverside pocket park)
function D.park(d, s, rnd)
	local f = folder(d, "SakuraPark")
	local xr, zr = s.xr, s.zr
	local cx, cz = (xr[1] + xr[2]) / 2, (zr[1] + zr[2]) / 2
	local w, h = xr[2] - xr[1], zr[2] - zr[1]
	-- grass keeps the pavement's height (G): repaint the top voxels only
	workspace.Terrain:ReplaceMaterial(Region3.new(Vector3.new(xr[1], -8, zr[1]), Vector3.new(xr[2], 4, zr[2])):ExpandToGrid(4), 4, M.Pavement, M.Grass)
	WB.slab(f, "Path", cx, cz, 5, h, G + 0.25, 1, M.Pavement, rgb(152, 142, 124))
	WB.slab(f, "Path", cx, cz, w, 5, G + 0.26, 1, M.Pavement, rgb(152, 142, 124))
	WB.slab(f, "Path", cx, cz, 12, 12, G + 0.27, 1, M.Pavement, rgb(160, 150, 132))
	for _, sx in ipairs({ -1, 1 }) do
		WB.slab(f, "Edge", cx + sx * (w / 2 - 0.4), cz, 0.8, h, G + 0.6, 1.4, M.Granite, rgb(110, 108, 104))
		WB.slab(f, "Edge", cx, cz + sx * (h / 2 - 0.4), w, 0.8, G + 0.6, 1.4, M.Granite, rgb(110, 108, 104))
	end
	for _, p in ipairs({ { -14, -14 }, { 14, -14 }, { -14, 14 }, { 14, 14 } }) do
		OK.place("LK_MessTable", CFrame.new(cx + p[1], G + 0.1, cz + p[2]) * CFrame.Angles(0, math.rad(rnd:NextInteger(-20, 20)), 0), f)
	end
	for _, p in ipairs({ { -4, -20 }, { 4, 20 }, { -20, 4 }, { 20, -4 }, { 0, 0 } }) do
		OK.place("LK_LampBollard", CFrame.new(cx + p[1], G + 0.27, cz + p[2]), f)
	end
	f:SetAttribute("TreeSpots", true)
	return f
end

-- ------------------------------------------------------------------ Ginza shotengai
D.BANNERS = { "下川銀座", "大売出し", "夏まつり", "福引き", "ようこそ", "商店街", "大特価", "越年市" }
local BANNER_COL = { { rgb(186, 24, 30), rgb(255, 255, 255) }, { rgb(240, 236, 226), rgb(160, 20, 20) }, { rgb(30, 60, 140), rgb(255, 255, 255) }, { rgb(240, 196, 40), rgb(30, 20, 10) } }

local function dressArcadePiece(m, rnd)
	for _, a in ipairs(m.Anchors:GetChildren()) do
		local k = a:GetAttribute("Kind")
		if k == "banner" then
			local c = BANNER_COL[rnd:NextInteger(1, #BANNER_COL)]
			WK.sign(a, D.BANNERS[rnd:NextInteger(1, #D.BANNERS)], { bg = c[1], fg = c[2], vertical = true, font = Enum.Font.GothamBlack, bright = 1.2, maxDist = 180 })
		elseif k == "gatesign" then
			WK.sign(a, "下川銀座商店街", { bg = rgb(150, 18, 22), fg = rgb(255, 236, 200), sub = "SHIMOKAWA GINZA SHOTENGAI", bright = 2, border = rgb(230, 180, 60) })
		elseif k == "light" then
			local pl = Instance.new("PointLight")
			pl.Range = 18
			pl.Brightness = 0.9
			pl.Color = rgb(255, 214, 160)
			pl.Shadows = false
			pl.Parent = a
		end
	end
end

function D.arcade(d, rnd)
	local f = folder(d, "GinzaShotengai")
	local n = D.NS[4]
	local zs = D.zBlocks()
	local count = 0
	for zi = n.from + 1, #zs do
		local zr = zs[zi]
		local len = zr[2] - zr[1]
		local cnt = math.floor((len - 2) / 24)
		local z0 = zr[1] + (len - cnt * 24) / 2
		for k = 0, cnt - 1 do
			local m = WK.place("WK_Shotengai", CFrame.new(n.x, G + 0.3, z0 + 12 + k * 24), f)
			dressArcadePiece(m, rnd)
			count += 1
		end
		for _, z in ipairs({ zr[1] + 1, zr[2] - 1 }) do
			local g = WK.place("WK_ShotengaiGate", CFrame.new(n.x, G + 0.3, z), f)
			dressArcadePiece(g, rnd)
		end
		task.wait()
	end
	return count
end

-- ------------------------------------------------------------------ yokocho lantern lane
function D.yokocho(d, rnd)
	local e = D.EW[8]
	local f = folder(d, "YokochoLanterns")
	local i = 0
	for x = D.X0 + 6, e.x1 - 4, 8 do
		local skip = false
		for _, n in ipairs(D.NS) do
			if not n.west and math.abs(x - n.x) < half(n) + 2 then skip = true end
		end
		if not skip then
			i += 1
			local rope = WB.slab(f, "Rope", x, e.z, 0.1, e.road + 1.6, G + 13.05, 0.1, M.Fabric, rgb(40, 34, 28), false)
			rope.CanQuery = false
			for k = -1, 1 do
				local l = Instance.new("Part")
				l.Name = "Lantern"
				l.Shape = Enum.PartType.Ball
				l.Size = Vector3.new(1.3, 1.3, 1.3)
				l.Anchored = true
				l.CanCollide, l.CanQuery, l.CanTouch = false, false, false
				l.Material = M.Neon
				l.Color = (k == 0 and i % 2 == 0) and rgb(250, 230, 190) or rgb(200, 34, 22)
				l.CFrame = CFrame.new(x, G + 12.1 - math.abs(k) * 0.35, e.z + k * 2.4)
				l.Parent = f
			end
			if i % 2 == 0 then light(f, CFrame.new(x, G + 11, e.z), 14, 0.8, rgb(255, 120, 80)) end
		end
	end
	return i
end

-- ------------------------------------------------------------------ poles and wires
function D.poles(d, rnd)
	local runs = {}
	for i, e in ipairs(D.EW) do
		if not e.lane and not e.skip then
			local cuts = {}
			for _, n in ipairs(D.NS) do
				if not n.west and crosses(n, i) then table.insert(cuts, { n.x - half(n), n.x + half(n) }) end
			end
			table.sort(cuts, function(a, b) return a[1] < b[1] end)
			local fixed = e.z + e.road / 2 + 0.9
			local p = D.X0
			for _, c in ipairs(cuts) do
				if c[1] - p > 16 then table.insert(runs, { "x", fixed, p + 5, c[1] - 5, -1 }) end
				p = c[2]
			end
			if e.x1 - p > 16 then table.insert(runs, { "x", fixed, p + 5, e.x1 - 5, -1 }) end
		end
	end
	for _, n in ipairs(D.NS) do
		if not n.arcade then
			local fixed = n.x + n.road / 2 + 0.9
			local idx = {}
			for i = 1, #D.EW do if crosses(n, i) then table.insert(idx, i) end end
			for k = 1, #idx - 1 do
				local ea, eb = D.EW[idx[k]], D.EW[idx[k + 1]]
				local za, zb = ea.z + half(ea), eb.z - half(eb)
				if zb - za > 16 then table.insert(runs, { "z", fixed, za + 5, zb - 5, -1 }) end
			end
		end
	end
	local count = 0
	for _, r in ipairs(runs) do
		local len = r[4] - r[3]
		local nposts = math.max(2, math.floor(len / 30) + 1)
		local list = WB.poles(d, r[1], r[2], r[3], r[4] + 0.01, len / (nposts - 1), r[5], rnd)
		WB.wireUp(list)
		-- every other streetlight is dead: darker streets, fewer lights to render
		for j, m in ipairs(list) do
			if j % 2 == 0 then
				for _, l in ipairs(m:GetDescendants()) do
					if l:IsA("SpotLight") then l:Destroy() end
				end
			end
		end
		count += #list
		task.wait()
	end
	return count
end

-- ------------------------------------------------------------------ street props
local function onGround(parent, piece, cf, kit, opts)
	local y = groundY(cf.X, cf.Z)
	local c = CFrame.new(cf.X, y, cf.Z) * cf.Rotation
	if kit == "OK" then return OK.place(piece, c, parent) end
	return WK.place(piece, c, parent, opts)
end

function D.props(d, placed, rnd)
	local f = folder(d, "Props")
	local n = 0
	for i, m in ipairs(placed) do
		local piece = m:GetAttribute("Piece")
		local ft = WK.FOOT[piece]
		local pv = m:GetPivot()
		if ft then
			if piece ~= "WK_Office" and piece ~= "WK_House" and rnd:NextNumber() < 0.17 then
				local x = (rnd:NextNumber() < 0.5) and (ft.x0 + 2.0) or (ft.x1 - 2.0)
				onGround(f, "LK_VendingMachine", pv * CFrame.new(x, 0, -ft.D / 2 - 1.5), "OK")
				n += 1
			end
			local r = rnd:NextNumber()
			local bx = ft.x0 + 2 + rnd:NextNumber() * (ft.x1 - ft.x0 - 4)
			local back = pv * CFrame.new(bx, 0, ft.D / 2 + 1.6) * CFrame.Angles(0, math.rad(rnd:NextInteger(-30, 30)), 0)
			if r < 0.28 then
				onGround(f, "AK_TrashBags", back)
			elseif r < 0.38 then
				onGround(f, "LK_Barrel", back, "OK")
			elseif r < 0.44 then
				onGround(f, "LK_Crate", back, "OK")
			elseif r < 0.50 then
				onGround(f, "LK_Pallet", back, "OK")
			end
			if rnd:NextNumber() < 0.12 then
				onGround(f, "LK_Plant", pv * CFrame.new(ft.x0 + 1.2, 0, -ft.D / 2 - 0.9), "OK")
			end
		end
		if i % 40 == 0 then task.wait() end
	end
	return n
end

-- wrecked and abandoned cars along the carriageways (none in crossings or by the drop point)
D.KEEP_CLEAR = {
	{ -165, -128, -185, -125 }, -- survival drop / convoy on Nishi-dori
	{ 55, 100, -265, -215 }, -- clinic entrance and the checkpoint gate
}
local function clear(x, z)
	for _, b in ipairs(D.KEEP_CLEAR) do
		if x > b[1] and x < b[2] and z > b[3] and z < b[4] then return false end
	end
	for _, n in ipairs(D.NS) do
		if not n.west and math.abs(x - n.x) < half(n) + 3 then
			for _, e in ipairs(D.EW) do
				if math.abs(z - e.z) < half(e) + 3 then return false end
			end
		end
	end
	return true
end

function D.wrecks(d, rnd)
	local f = folder(d, "Wrecks")
	local n = 0
	local function along(axis, c, a, b, road)
		local len = b - a
		local cnt = math.floor(len / 75) + (rnd:NextNumber() < 0.6 and 1 or 0)
		for _ = 1, cnt do
			local t = a + 8 + rnd:NextNumber() * math.max(0, len - 16)
			local off = (rnd:NextNumber() * 2 - 1) * math.max(0, road / 2 - 3.6)
			local x, z
			if axis == "x" then x, z = t, c + off else x, z = c + off, t end
			if clear(x, z) then
				local yaw = (axis == "x" and 90 or 0) + rnd:NextInteger(-32, 32) + (rnd:NextNumber() < 0.5 and 180 or 0)
				car(f, CFrame.new(x, G + 0.05, z) * CFrame.Angles(0, math.rad(yaw), 0), rnd)
				n += 1
			end
		end
	end
	for _, e in ipairs(D.EW) do
		if not e.lane and not e.skip then along("x", e.z, D.X0, e.x1, e.road) end
	end
	for _, nn in ipairs(D.NS) do
		if not nn.arcade then along("z", nn.x, nn.z0 or (D.EW[1].z + 12), nn.z1 or (D.EW[#D.EW].z - 12), nn.road) end
	end
	return n
end

-- ------------------------------------------------------------------ the story on the streets
local function has(piece) return WK.ASSETS[piece] ~= nil end

local function burn(m)
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") and p.Transparency < 1 then
			local h, s, v = p.Color:ToHSV()
			p.Color = Color3.fromHSV(h, s * 0.3, v * 0.28)
			if p.Material == M.Glass then p.Transparency = 0 end
		end
	end
end

local function fireBarrel(parent, pos)
	local b = OK.place("LK_Barrel", CFrame.new(pos), parent)
	local emit = Instance.new("Part")
	emit.Name = "Fire"
	emit.Anchored = true
	emit.CanCollide, emit.CanQuery, emit.CanTouch = false, false, false
	emit.Transparency = 1
	emit.Size = Vector3.new(1.6, 0.4, 1.6)
	emit.CFrame = CFrame.new(pos + Vector3.new(0, 3.2, 0))
	local fire = Instance.new("Fire")
	fire.Size = 4
	fire.Heat = 7
	fire.Color = rgb(255, 120, 40)
	fire.SecondaryColor = rgb(160, 30, 10)
	fire.Parent = emit
	local pl = Instance.new("PointLight")
	pl.Range = 22
	pl.Brightness = 1.6
	pl.Color = rgb(255, 140, 60)
	pl.Shadows = false
	pl.Parent = emit
	emit.Parent = b
	return b
end
D.fireBarrel = fireBarrel

-- black Kegare water: glossy puddles seeping out of the ground
local function kegare(parent, x, z, r, y)
	local p = Instance.new("Part")
	p.Name = "KegareWater"
	p.Shape = Enum.PartType.Cylinder
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.Material = M.Glass
	p.Reflectance = 0.25
	p.Color = rgb(8, 6, 10)
	p.Size = Vector3.new(0.08, r * 2, r * (1.4 + math.random() * 0.8))
	p.CFrame = CFrame.new(x, (y or G) + 0.06, z) * CFrame.Angles(0, math.rad(math.random(0, 179)), math.rad(90))
	p.Parent = parent
	CollectionService:AddTag(p, "Kegare")
	return p
end
D.kegare = kegare

local function hoardingPanel(parent, cf, w, h, text, sub)
	local p = Instance.new("Part")
	p.Name = "Hoarding"
	p.Anchored = true
	p.Size = Vector3.new(w, h, 0.3)
	p.CFrame = cf * CFrame.new(0, h / 2, 0)
	p.Material = M.SmoothPlastic
	p.Color = rgb(226, 226, 220)
	p.Parent = parent
	local stripe = Instance.new("Part")
	stripe.Name = "Stripe"
	stripe.Anchored = true
	stripe.CanCollide, stripe.CanQuery, stripe.CanTouch = false, false, false
	stripe.Size = Vector3.new(w, 0.8, 0.34)
	stripe.CFrame = cf * CFrame.new(0, 0.9, 0)
	stripe.Material = M.SmoothPlastic
	stripe.Color = rgb(30, 70, 150)
	stripe.Parent = parent
	if text then
		local a = signPart(parent, cf * CFrame.new(0, h * 0.58, -0.2), Vector3.new(w - 1, h * 0.42, 0.1))
		WK.sign(a, text, { bg = rgb(240, 240, 234), fg = rgb(20, 60, 140), sub = sub, bright = 0.9, maxDist = 200 })
	end
	return p
end

-- Hoshizora Redevelopment: the underground concourse dig that broke into the castle well
function D.works(d, s, rnd)
	local f = folder(d, "TunnelWorks")
	local xr, zr = s.xr, s.zr
	local cx, cz = (xr[1] + xr[2]) / 2, (zr[1] + zr[2]) / 2
	WB.slab(f, "Yard", cx, cz, xr[2] - xr[1], zr[2] - zr[1], G + 0.15, 1, M.Ground, rgb(86, 76, 62))
	-- hoardings round the site, the gate on Hoshizora-dori
	local i = 0
	for x = xr[1] + 4, xr[2] - 4, 8 do
		i += 1
		if math.abs(x - cx) > 7 then
			hoardingPanel(f, CFrame.new(x, G + 0.15, zr[1] + 0.4), 8, 8.5, (i % 2 == 0) and "星空再開発 地下コンコース工事" or "関係者以外立入禁止", (i % 2 == 0) and "HOSHIZORA REDEVELOPMENT · UNDERGROUND CONCOURSE" or "AUTHORISED PERSONNEL ONLY")
		end
		hoardingPanel(f, CFrame.new(x, G + 0.15, zr[2] - 0.4) * CFrame.Angles(0, math.pi, 0), 8, 8.5)
	end
	for z = zr[1] + 4, zr[2] - 4, 8 do
		hoardingPanel(f, CFrame.new(xr[1] + 0.4, G + 0.15, z) * CFrame.Angles(0, math.rad(-90), 0), 8, 8.5)
		hoardingPanel(f, CFrame.new(xr[2] - 0.4, G + 0.15, z) * CFrame.Angles(0, math.rad(90), 0), 8, 8.5, (z > cz) and "工事中  ご迷惑をおかけします" or nil, "WORKS IN PROGRESS")
	end
	-- the shaft: terrain cut, lined, a headframe over it, black water at the bottom
	local sx, sz = cx - 6, cz + 4
	workspace.Terrain:FillBlock(CFrame.new(sx, G - 16, sz), Vector3.new(16, 36, 16), M.Air)
	for _, e in ipairs({ { 0, -8.2, 16.8, 0.8 }, { 0, 8.2, 16.8, 0.8 }, { -8.2, 0, 0.8, 16.8 }, { 8.2, 0, 0.8, 16.8 } }) do
		WB.slab(f, "ShaftWall", sx + e[1], sz + e[2], e[3], e[4], G + 1.0, 33, M.Concrete, rgb(92, 90, 86))
	end
	local pool = WB.slab(f, "ShaftWater", sx, sz, 15.6, 15.6, G - 26, 0.4, M.Glass, rgb(6, 4, 8), false)
	pool.Reflectance = 0.3
	CollectionService:AddTag(pool, "Kegare")
	for _, c in ipairs({ { -7, -7 }, { 7, -7 }, { -7, 7 }, { 7, 7 } }) do
		WB.slab(f, "HeadframeLeg", sx + c[1] * 0.92, sz + c[2] * 0.92, 0.6, 0.6, G + 15, 14, M.Metal, rgb(196, 140, 30))
	end
	for _, c in ipairs({ { 0, -6.4, 13.4, 0.5 }, { 0, 6.4, 13.4, 0.5 }, { -6.4, 0, 0.5, 13.4 }, { 6.4, 0, 0.5, 13.4 } }) do
		WB.slab(f, "HeadframeBeam", sx + c[1], sz + c[2], c[3], c[4], G + 15.3, 0.6, M.Metal, rgb(196, 140, 30))
	end
	local wheel = Instance.new("Part")
	wheel.Name = "Sheave"
	wheel.Shape = Enum.PartType.Cylinder
	wheel.Anchored = true
	wheel.Size = Vector3.new(0.5, 4, 4)
	wheel.CFrame = CFrame.new(sx, G + 17.4, sz)
	wheel.Material = M.Metal
	wheel.Color = rgb(60, 60, 62)
	wheel.Parent = f
	WB.slab(f, "Cable", sx, sz, 0.15, 0.15, G + 17, 42, M.Metal, rgb(30, 30, 30), false)
	for k = 0, 3 do
		hoardingPanel(f, CFrame.new(sx + (k - 1.5) * 4.4, G + 0.15, sz - 9.6), 4.2, 3.6)
	end
	-- the seep: black water out of the shaft, across the yard and out under the gate
	local y = G + 0.15
	for k = 0, 9 do
		kegare(f, sx + 2 + k * 1.6 + rnd:NextNumber() * 2, sz - 10 - k * 3.2, 1.2 + rnd:NextNumber() * 1.6, y)
	end
	for k = 0, 5 do
		kegare(f, cx + rnd:NextNumber() * 8 - 4, zr[1] - 2 - k * 2.6, 0.8 + rnd:NextNumber() * 1.2, G + 0.45)
	end
	-- plant and the site office
	WK.place("AK_Generator", CFrame.new(xr[2] - 8, y, zr[1] + 10) * CFrame.Angles(0, math.rad(90), 0), f)
	WK.place("AK_KeiTruck", CFrame.new(xr[1] + 10, y, cz + 10) * CFrame.Angles(0, math.rad(8), 0), f, { tint = { Paint = rgb(240, 240, 236) } })
	for k = 0, 3 do OK.place("LK_Pallet", CFrame.new(xr[2] - 9, y + k * 0.5, zr[2] - 9) * CFrame.Angles(0, math.rad(k * 7), 0), f) end
	OK.place("LK_Stepladder", CFrame.new(sx + 9.5, y, sz) * CFrame.Angles(0, math.rad(90), 0), f)
	for k = 0, 2 do WK.place("AK_Cone", CFrame.new(cx - 4 + k * 4, G + 0.45, zr[1] - 3), f) end
	if has("WK_Prefab") then
		WK.place("WK_Prefab", CFrame.new(xr[2] - 10, y, cz + 8) * CFrame.Angles(0, math.rad(90), 0), f)
	else
		for k = 0, 2 do OK.place("LK_Crate", CFrame.new(xr[2] - 8, y + (k == 2 and 3.9 or 0), cz + 6 + (k % 2) * 7.6), f) end
	end
	light(f, CFrame.new(sx, G + 14, sz), 26, 1.1, rgb(255, 230, 180))
	return f
end

-- the koban on the corner of Kamiyama-dori and Hoshizora-dori, and the army roadblock
function D.koban(d, s, rnd)
	local f = folder(d, "Koban")
	local x, z = s.xr[1], s.zr[2]
	local pos = CFrame.new(x + 7, G, z - 6.5) * CFrame.Angles(0, math.rad(90), 0)
	if has("WK_Koban") then
		local m = WK.place("WK_Koban", pos, f)
		m.Name = "KamiyamaKoban"
		for _, a in ipairs(m.Anchors:GetChildren()) do
			if a:GetAttribute("Kind") == "koban" then
				WK.sign(a, "交番", { bg = rgb(240, 240, 236), fg = rgb(20, 40, 110), sub = "KAMIYAMA KOBAN · POLICE", bright = 1.4 })
			elseif a:GetAttribute("Kind") == "notice" then
				WK.sign(a, "避難指示 第7号", { bg = rgb(250, 246, 230), fg = rgb(160, 20, 20), sub = "EVACUATION ORDER No.7", bright = 0.8 })
			end
		end
	end
	f:SetAttribute("Spot", pos.Position)
	-- the roadblock across Kamiyama-dori, the Humvee Sato left his key on
	local n = D.NS[3]
	local hmv = OK.vehicle("LK_HMV")
	hmv.Name = "RoadblockHumvee"
	hmv:PivotTo(CFrame.new(n.x - 1, G + 0.05, z - 14) * CFrame.Angles(0, math.rad(82), 0))
	hmv.Parent = f
	for k = -1, 1 do
		WK.place("AK_Barrier", CFrame.new(n.x + k * 5.2, G + 0.05, z - 24) * CFrame.Angles(0, math.rad(rnd:NextInteger(-6, 6)), 0), f)
	end
	WK.place("AK_Cone", CFrame.new(n.x + 7, G + 0.45, z - 25), f)
	WK.place("AK_Sandbags", CFrame.new(n.x + 2, G + 0.05, z - 5), f)
	return f
end

-- the Ward Office: the JGSDF 34th Regiment's disaster HQ
function D.wardOffice(d, s, rnd)
	local f = folder(d, "WardOffice")
	local xr, zr = s.xr, s.zr
	local cx = (xr[1] + xr[2]) / 2
	local m = WK.place("WK_Office", CFrame.new(cx, G, zr[1] + 14), f, { tint = { Trim = rgb(176, 172, 160), Glass = rgb(52, 66, 74) } })
	m.Name = "ShimokawaWardOffice"
	for _, a in ipairs(m.Anchors:GetChildren()) do
		local k = a:GetAttribute("Kind")
		if k == "band" then
			WK.sign(a, "下川区役所", { bg = rgb(236, 234, 226), fg = rgb(20, 40, 90), sub = "SHIMOKAWA WARD OFFICE" })
		elseif k == "roofsign" then
			WK.sign(a, "災害対策本部", { bg = rgb(40, 60, 36), fg = rgb(255, 255, 255), sub = "JGSDF 34th REGT · DISASTER HQ", bright = 1.8 })
		end
	end
	local y = G + 0.15
	local bz0, bz1 = zr[1] + 29, zr[2] - 1
	WB.slab(f, "Compound", cx, (bz0 + bz1) / 2, xr[2] - xr[1], bz1 - bz0, y, 1, M.Concrete, rgb(110, 108, 102))
	for x = xr[1] + 3, xr[2] - 3, 5.2 do
		OK.place("LK_Hesco", CFrame.new(x, y, bz1 - 2.6), f)
	end
	for _, p in ipairs({ { xr[1] + 12, 0 }, { xr[2] - 12, 180 } }) do
		local v = OK.vehicle("LK_HMV")
		v:PivotTo(CFrame.new(p[1], y, (bz0 + bz1) / 2 - 1) * CFrame.Angles(0, math.rad(p[2] + 90), 0))
		v.Parent = f
	end
	OK.place("LK_CamoNet", CFrame.new(cx, y, (bz0 + bz1) / 2), f)
	local desk = WK.place("AK_FieldDesk", CFrame.new(cx, y, (bz0 + bz1) / 2), f)
	desk.Name = "HQDesk"
	WK.place("AK_Generator", CFrame.new(cx + 7, y, (bz0 + bz1) / 2 + 3), f)
	-- sandbagged entrance on Kuyakusho-dori
	WK.place("AK_Sandbags", CFrame.new(cx - 9, G + 0.45, zr[1] - 3) * CFrame.Angles(0, math.rad(180), 0), f)
	WK.place("AK_Sandbags", CFrame.new(cx + 9, G + 0.45, zr[1] - 3) * CFrame.Angles(0, math.rad(180), 0), f)
	light(f, CFrame.new(cx, G + 9, zr[1] - 5), 28, 1.3, rgb(230, 240, 255))
	return f
end

-- Ohashi-dori: the line the army failed to hold in front of the old bridge
function D.bridgehead(d, rnd)
	local f = folder(d, "Bridgehead")
	local e = D.EW[9]
	local z = e.z
	for _, p in ipairs({ { -196, z - 3, 64 }, { -178, z + 4, 110 } }) do
		local v = OK.vehicle("LK_HMV")
		v:PivotTo(CFrame.new(p[1], G + 0.05, p[2]) * CFrame.Angles(0, math.rad(p[3]), 0))
		v.Parent = f
		burn(v)
	end
	for _, p in ipairs({ { -205, z - 7, 90 }, { -205, z + 6, 90 }, { -188, z + 1, 80 }, { -165, z - 6, 100 } }) do
		local sb = WK.place("AK_Sandbags", CFrame.new(p[1], G + 0.05, p[2]) * CFrame.Angles(0, math.rad(p[3]), 0), f)
		burn(sb)
	end
	for _, p in ipairs({ { -170, z + 2, 0, 0 }, { -160, z - 3, 30, 90 }, { -154, z + 5, -20, 0 } }) do
		local b = WK.place("AK_Barrier", CFrame.new(p[1], G + 0.05, p[2]) * CFrame.Angles(0, math.rad(p[3]), math.rad(p[4])) * CFrame.new(0, p[4] ~= 0 and 0.45 or 0, 0), f)
		burn(b)
	end
	for _, p in ipairs({ { -199, z + 9 }, { -183, z - 9 } }) do
		OK.place("LK_Hesco", CFrame.new(p[1], G + 0.05, p[2]) * CFrame.Angles(math.rad(8), math.rad(rnd:NextInteger(0, 40)), 0), f)
	end
	fireBarrel(f, Vector3.new(-192, G + 0.05, z + 8))
	fireBarrel(f, Vector3.new(-170, G + 0.05, z - 8))
	for k = 0, 3 do
		OK.place("LK_Crate", CFrame.new(-186 + k * 3, G + 0.05, z - 2 + k) * CFrame.Angles(0, math.rad(rnd:NextInteger(0, 90)), 0), f)
	end
	return f
end

-- rename a placed building's shop band (the pharmacy by the clinic, Hana's father's shop)
local function resign(placed, near, text, opts)
	local best, bd
	for _, m in ipairs(placed) do
		local dd = (m:GetPivot().Position - near).Magnitude
		if not bd or dd < bd then
			for _, a in ipairs(m.Anchors:GetChildren()) do
				if a:GetAttribute("Kind") == "band" then best, bd = m, dd break end
			end
		end
	end
	if best then
		for _, a in ipairs(best.Anchors:GetChildren()) do
			if a:GetAttribute("Kind") == "band" then WK.sign(a, text, opts) break end
		end
		return best
	end
end

-- ------------------------------------------------------------------ build
function D.build(progress)
	progress = progress or function() end
	local d = WB.root("Kamikawa")
	for _, c in ipairs(d:GetChildren()) do c:Destroy() task.wait() end
	local rnd = Random.new(1121)
	progress("streets")
	D.streets(d)
	task.wait()
	local placed, specials = D.blocks(d, rnd, progress)
	progress("signs")
	for i, m in ipairs(placed) do
		WB.dress(m, rnd)
		local fl = m:FindFirstChild("FrontLight")
		if fl and rnd:NextNumber() < 0.5 then fl:Destroy() end
		if i % 15 == 0 then task.wait() end
	end
	progress("landmarks")
	if specials.hospital then D.hospital(d, specials.hospital, rnd) end
	if specials.plaza then D.plaza(d, specials.plaza, rnd) end
	if specials.park then D.park(d, specials.park, rnd) end
	if specials.works then D.works(d, specials.works, rnd) end
	if specials.wardoffice then D.wardOffice(d, specials.wardoffice, rnd) end
	local xs, zs = D.xBlocks(), D.zBlocks()
	D.koban(d, { xr = xs[3], zr = zs[4] }, rnd)
	D.bridgehead(d, rnd)
	task.wait()
	local pharm = resign(placed, Vector3.new(95, G, -165), "下川薬局", { bg = rgb(28, 120, 70), fg = rgb(255, 255, 255), sub = "SHIMOKAWA PHARMACY" })
	if pharm then pharm:SetAttribute("Lore", "Pharmacy") end
	local hana = resign(placed, Vector3.new(-105, G, -66), "はなや雑貨店", { bg = rgb(236, 210, 220), fg = rgb(110, 30, 60), sub = "HANAYA GENERAL STORE" })
	if hana then hana:SetAttribute("Lore", "HanaShop") end
	progress("arcade")
	D.arcade(d, rnd)
	D.yokocho(d, rnd)
	progress("poles")
	local np = D.poles(d, rnd)
	progress("props")
	local nv = D.props(d, placed, rnd)
	local nw = D.wrecks(d, rnd)
	return ("%d buildings, %d poles, %d vending, %d wrecks"):format(#placed, np, nv, nw)
end

-- ------------------------------------------------------------------ other districts (Nov 27)
-- Builds a district with the same street / block / dressing code as Kamikawa, by swapping the
-- grid tables for cfg's. cfg = { NS, EW, X0, EAST, SOUTH, rowsFor, ground = {{x0,x1,z0,z1},...}, seed }
-- An EW entry with skip = true counts for blocks and crossings but is drawn by its own district.
function D.district(name, cfg, progress)
	progress = progress or function() end
	local keep = { D.NS, D.EW, D.X0, D.EAST, D.SOUTH, D.rowsFor, D.ROOT }
	D.NS, D.EW, D.X0, D.EAST, D.SOUTH, D.rowsFor, D.ROOT = cfg.NS, cfg.EW, cfg.X0, cfg.EAST, cfg.SOUTH, cfg.rowsFor, name
	local ok, res = pcall(function()
		local d = WB.root(name)
		for _, c in ipairs(d:GetChildren()) do c:Destroy() task.wait() end
		local rnd = Random.new(cfg.seed or 27)
		for _, g in ipairs(cfg.ground or {}) do D.groundFill(g[1], g[2], g[3], g[4]) end
		progress(name .. ": streets")
		D.streets(d)
		task.wait()
		local placed = D.blocks(d, rnd, function(s) progress(name .. ": " .. s) end)
		for i, m in ipairs(placed) do
			WB.dress(m, rnd)
			local fl = m:FindFirstChild("FrontLight")
			if fl and rnd:NextNumber() < 0.5 then fl:Destroy() end
			if i % 15 == 0 then task.wait() end
		end
		progress(name .. ": poles")
		local np = D.poles(d, rnd)
		local nv = D.props(d, placed, rnd)
		local nw = D.wrecks(d, rnd)
		if cfg.after then cfg.after(d, placed, rnd) end
		return ("%s: %d buildings, %d poles, %d vending, %d wrecks"):format(name, #placed, np, nv, nw)
	end)
	D.NS, D.EW, D.X0, D.EAST, D.SOUTH, D.rowsFor, D.ROOT = table.unpack(keep, 1, 7)
	if not ok then error(res, 0) end
	return res
end

D.PAL = PAL
D.fillRow = fillRow
D.groundY = function(x, z, fb) return groundY(x, z, fb) end

return D
