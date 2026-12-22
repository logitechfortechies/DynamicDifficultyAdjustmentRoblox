--!nocheck
-- WardRescale (edit-time tool, Nov 23 2026)
--
-- Alex: "make all the buildings in the ward 2x or 3x larger for realistic scaling".
-- Every generic kit building in workspace.WardDistricts.*.Buildings grows 2x in WIDTH and HEIGHT
-- (its facade plane) while its DEPTH stays the same, so its front stays on the same street line
-- and back-to-back rows inside a block never collide. From the street that reads exactly like a
-- uniform 2x building. Each street frontage (a "row": same facing, same front line, no gap wider
-- than SPLIT_GAP) is re-packed left to right: fewer, bigger buildings, original alley gaps kept,
-- never past the row's original ends (cross streets stay clear) and never into a FIXED building.
--
--   local R = require(game.ServerStorage.WardRescale:Clone())
--   print(R.plan())      -- dry run: rows, kept / removed, scale spread
--   R.apply()            -- does it (yields; ~1 min)
--
-- FIXED (gameplay interiors, campaign objectives) keep their size: WK_Arcade, WK_Underpass,
-- HoshizoraVision, MoriHouse, and anything holding a ProximityPrompt, Script or Seat, or tagged
-- with the attribute NoRescale. Vertical signs (nested WK_VertSign pieces) are moved with their
-- building and scaled uniformly. Kept buildings get the attribute Rescale = s (1..2).

local R = {}

local SS = game:GetService("ServerStorage")
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

R.S_TARGET = 2
R.S_MIN_KEEP = 1.6 -- a building that can't reach this is replaced by narrower pieces at 2x
-- refill palettes (WardDowntown's, trimmed to pieces narrow enough to double)
R.PAL = {
	commercial = { { "WK_Zakkyo_A", 5 }, { "WK_Zakkyo_B", 4 }, { "WK_ShopTall", 3 }, { "WK_ShopLow", 2 } },
	resid = { { "WK_House", 3 }, { "WK_Zakkyo_B", 2 }, { "WK_ShopLow", 2 }, { "WK_Zakkyo_A", 1 } },
}
R.RESID = { WK_House = true, WK_Walkup_A = true, WK_Walkup_B = true, WK_Mansion = true }
R.TINTS = {
	WK_House = { { Siding = rgb(206, 192, 160), Roof = rgb(60, 64, 72) }, { Siding = rgb(184, 192, 200), Roof = rgb(92, 52, 42) },
		{ Siding = rgb(214, 204, 190), Roof = rgb(46, 70, 84) }, { Siding = rgb(150, 140, 120), Roof = rgb(60, 64, 72) } },
	WK_ShopTall = { { Concrete = rgb(150, 147, 140) }, { Concrete = rgb(104, 106, 114) }, { Concrete = rgb(170, 158, 146) }, { Concrete = rgb(70, 74, 86) } },
	WK_ShopLow = { { Plaster = rgb(212, 202, 182) }, { Plaster = rgb(160, 150, 138) }, { Plaster = rgb(196, 186, 196) }, { Plaster = rgb(120, 110, 100) } },
	WK_Zakkyo_A = { { Tile = rgb(205, 200, 188) }, { Tile = rgb(150, 154, 160) }, { Tile = rgb(120, 124, 130) }, { Tile = rgb(140, 110, 96) },
		{ Tile = rgb(92, 96, 104) }, { Tile = rgb(184, 160, 120) } },
	WK_Zakkyo_B = { { Tile = rgb(210, 210, 204), Cloth = rgb(150, 24, 24) }, { Tile = rgb(110, 116, 124), Cloth = rgb(24, 90, 50) },
		{ Tile = rgb(168, 150, 130), Cloth = rgb(30, 42, 90) } },
}
R.SPLIT_GAP = 7 -- a gap wider than this along a frontage is a street or a lane: rows split there
R.FRONT_TOL = 2.5 -- front lines within this many studs belong to the same row
R.FIXED = { WK_Arcade = true, WK_Underpass = true, HoshizoraVision = true, MoriHouse = true }

local function buildingList()
	local list = {}
	for _, dist in ipairs(workspace.WardDistricts:GetChildren()) do
		local b = dist:FindFirstChild("Buildings")
		if b then
			for _, m in ipairs(b:GetDescendants()) do
				if m:IsA("Model") and (m.Parent == b or (m.Parent:IsA("Folder") and m.Parent.Parent == b)) then
					table.insert(list, m)
				end
			end
		end
	end
	return list
end
R.buildingList = buildingList

local function isFixed(m)
	if R.FIXED[m.Name] or m:GetAttribute("NoRescale") then return true end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("ProximityPrompt") or d:IsA("BaseScript") or d:IsA("Seat") then return true end
	end
	return false
end

-- nested rigid pieces (vertical signs etc.) inside a building
local function rigidSet(m)
	local rigid = {}
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("Model") and d ~= m and d:GetAttribute("Piece") then rigid[d] = true end
	end
	return rigid
end
local function inRigid(x, m, rigid)
	local p = x.Parent
	while p and p ~= m do
		if rigid[p] then return true end
		p = p.Parent
	end
	return false
end

-- footprint in the building's pivot space (signs left out)
local function extents(m)
	local pv = m:GetPivot()
	local rigid = rigidSet(m)
	local mn = Vector3.new(math.huge, math.huge, math.huge)
	local mx = -mn
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") and not inRigid(p, m, rigid) then
			local rel = pv:ToObjectSpace(p.CFrame)
			local h = p.Size / 2
			for _, sx in ipairs({ -1, 1 }) do
				for _, sy in ipairs({ -1, 1 }) do
					for _, sz in ipairs({ -1, 1 }) do
						local c = rel * Vector3.new(h.X * sx, h.Y * sy, h.Z * sz)
						mn = mn:Min(c)
						mx = mx:Max(c)
					end
				end
			end
		end
	end
	return mn, mx, pv
end

-- is there street (road / sidewalk / kerb / crossing) at this ground point?
local streetParams = RaycastParams.new()
streetParams.FilterType = Enum.RaycastFilterType.Include
local function isStreet(pos)
	local list = {}
	for _, d in ipairs(workspace.WardDistricts:GetChildren()) do
		local s = d:FindFirstChild("Streets")
		if s then table.insert(list, s) end
	end
	if workspace:FindFirstChild("ROAD") then table.insert(list, workspace.ROAD) end
	streetParams.FilterDescendantsInstances = list
	return workspace:Raycast(Vector3.new(pos.X, 60, pos.Z), Vector3.new(0, -120, 0), streetParams) ~= nil
end
R.isStreet = isStreet

local function cardinal(v)
	if math.abs(v.X) > math.abs(v.Z) then
		return v.X > 0 and "+X" or "-X", Vector3.zAxis
	end
	return v.Z > 0 and "+Z" or "-Z", Vector3.xAxis
end

-- rows: { dir, axis, items = { {m, a, b, fixed, mn, mx, pv} sorted by a } }
function R.rows()
	local byDir = {}
	for _, m in ipairs(buildingList()) do
		local mn, mx, pv = extents(m)
		if mn.X < math.huge then
			local dir, axis = cardinal(pv.LookVector)
			local front = (pv * Vector3.new(0, 0, mn.Z)):Dot(pv.LookVector) -- local -Z is the front
			local p1 = (pv * Vector3.new(mn.X, 0, 0)):Dot(axis)
			local p2 = (pv * Vector3.new(mx.X, 0, 0)):Dot(axis)
			byDir[dir] = byDir[dir] or { axis = axis, list = {} }
			table.insert(byDir[dir].list, { m = m, a = math.min(p1, p2), b = math.max(p1, p2), front = front,
				fixed = isFixed(m), mn = mn, mx = mx, pv = pv, axis = axis })
		end
	end
	local rows = {}
	for dir, g in pairs(byDir) do
		table.sort(g.list, function(x, y) return x.front < y.front end)
		-- cluster by front line
		local clusters, cur = {}, nil
		for _, it in ipairs(g.list) do
			if cur and it.front - cur.last <= R.FRONT_TOL then
				table.insert(cur.items, it)
				cur.last = it.front
			else
				cur = { items = { it }, last = it.front }
				table.insert(clusters, cur)
			end
		end
		-- split each front line into runs at street gaps (a wide gap that is a yard or an empty lot,
		-- not a street, stays inside the run so the buildings can grow across it)
		for _, c in ipairs(clusters) do
			table.sort(c.items, function(x, y) return x.a < y.a end)
			local run, reach, last = nil, -math.huge, nil
			for _, it in ipairs(c.items) do
				local join = false
				if run then
					local gap = it.a - reach
					if gap <= R.SPLIT_GAP then
						join = true
					elseif gap < 60 then
						-- probe the gap a few studs behind the front line, at 3 points across it
						local inward = -last.pv.LookVector
						local frontPt = last.pv * Vector3.new(0, 0, last.mn.Z)
						local street = false
						for _, f in ipairs({ 0.2, 0.5, 0.8 }) do
							local along = reach + gap * f
							local p = frontPt + inward * 4
							p = p + g.axis * (along - p:Dot(g.axis))
							if isStreet(p) then street = true break end
						end
						join = not street
					end
				end
				if join then
					table.insert(run.items, it)
				else
					run = { dir = dir, axis = g.axis, items = { it } }
					table.insert(rows, run)
				end
				reach = math.max(reach, it.b)
				last = it
			end
		end
	end
	-- fixed buildings standing in another row's band (deeper or set back) block that row too
	local fixed = {}
	for _, g in pairs(byDir) do
		for _, it in ipairs(g.list) do if it.fixed then table.insert(fixed, it) end end
	end
	for _, run in ipairs(rows) do
		local r0 = run.items[1]
		local look = r0.pv.LookVector
		local f0, depth = math.huge, 0
		local a, b = math.huge, -math.huge
		for _, it in ipairs(run.items) do
			f0 = math.min(f0, it.front)
			depth = math.max(depth, it.mx.Z - it.mn.Z)
			a = math.min(a, it.a); b = math.max(b, it.b)
		end
		for _, fx in ipairs(fixed) do
			local inRun = false
			for _, it in ipairs(run.items) do if it == fx then inRun = true end end
			if not inRun then
				local cf, sz = fx.m:GetBoundingBox()
				local c = cf.Position
				local halfL = math.abs(sz.X * cf.RightVector:Dot(run.axis)) / 2 + math.abs(sz.Z * cf.LookVector:Dot(run.axis)) / 2
				local halfP = math.abs(sz.X * cf.RightVector:Dot(look)) / 2 + math.abs(sz.Z * cf.LookVector:Dot(look)) / 2
				local fa, fb = c:Dot(run.axis) - halfL, c:Dot(run.axis) + halfL
				local pc = c:Dot(look)
				-- band runs from the front line (f0) inward by `depth`
				local bandHi, bandLo = f0, f0 - depth
				if pc - halfP < bandHi and pc + halfP > bandLo and fb > a - 1 and fa < b + 1 then
					table.insert(run.items, { m = fx.m, a = fa, b = fb, fixed = true, front = f0, mn = fx.mn, mx = fx.mx, pv = fx.pv })
				end
			end
		end
		table.sort(run.items, function(x, y) return x.a < y.a end)
	end
	return rows
end

-- decide placements for one row: returns list of { it, s, newA } and list of removed items
local function packRow(row)
	local items = row.items
	local runEnd = -math.huge
	for _, it in ipairs(items) do runEnd = math.max(runEnd, it.b) end
	local placed, removed = {}, {}
	local cursor = -math.huge
	local prevEnd = items[1].a
	for i, it in ipairs(items) do
		local w = it.b - it.a
		if it.fixed then
			cursor = math.max(cursor, it.b)
			prevEnd = it.b
		else
			-- the next fixed building (or the row end) is the limit
			local limit = runEnd
			for j = i + 1, #items do
				if items[j].fixed then limit = items[j].a break end
			end
			local gap = math.max(0, it.a - prevEnd)
			prevEnd = math.max(prevEnd, it.b)
			if cursor >= it.b - 0.25 * w then
				table.insert(removed, it) -- mostly covered by the bigger neighbour
			else
				local start = math.max(it.a, cursor + gap)
				if cursor == -math.huge then start = it.a end
				local avail = limit - start
				local s = math.min(R.S_TARGET, avail / w)
				if s < 1 then
					table.insert(removed, it)
				else
					table.insert(placed, { it = it, s = s, newA = start })
					cursor = start + s * w
				end
			end
		end
	end
	return placed, removed
end

function R.plan()
	local rows = R.rows()
	local nPlaced, nRemoved, nFixed, hist = 0, 0, 0, {}
	for _, row in ipairs(rows) do
		local placed, removed = packRow(row)
		nPlaced += #placed
		nRemoved += #removed
		for _, it in ipairs(row.items) do if it.fixed then nFixed += 1 end end
		for _, p in ipairs(placed) do
			local k = string.format("%.1f", math.floor(p.s * 4 + 0.5) / 4)
			hist[k] = (hist[k] or 0) + 1
		end
	end
	local h = {}
	for k, v in pairs(hist) do table.insert(h, "s" .. k .. "=" .. v) end
	table.sort(h)
	return string.format("rows %d | kept %d, removed %d, fixed %d | %s", #rows, nPlaced, nRemoved, nFixed, table.concat(h, " "))
end

-- scale one building by s in its local X and Y (depth unchanged), pivot moved to newPivot
function R.transform(m, s, newPivot)
	local pv = m:GetPivot()
	local rigid = rigidSet(m)
	-- rigid pieces first (their own pivots), scaled uniformly
	for r in pairs(rigid) do
		if not inRigid(r, m, rigid) then
			local rp = pv:ToObjectSpace(r:GetPivot())
			r:PivotTo(newPivot * CFrame.new(rp.X * s, rp.Y * s, rp.Z) * (rp - rp.Position))
			pcall(function() r:ScaleTo(r:GetScale() * s) end)
		end
	end
	local function sc(v) return Vector3.new(v.X * s, v.Y * s, v.Z) end
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") and not inRigid(p, m, rigid) then
			local rel = pv:ToObjectSpace(p.CFrame)
			local ax, ay, az = sc(rel.XVector), sc(rel.YVector), sc(rel.ZVector)
			local fx, fy, fz = ax.Magnitude, ay.Magnitude, az.Magnitude
			local nx = ax.Unit
			local ny = (ay - nx * ay:Dot(nx)).Unit
			local nz = nx:Cross(ny)
			local newRel = CFrame.fromMatrix(Vector3.new(rel.X * s, rel.Y * s, rel.Z), nx, ny, nz)
			p.Size = Vector3.new(p.Size.X * fx, p.Size.Y * fy, p.Size.Z * fz)
			p.CFrame = newPivot * newRel
			for _, a in ipairs(p:GetChildren()) do
				if a:IsA("Attachment") then
					a.Position = Vector3.new(a.Position.X * fx, a.Position.Y * fy, a.Position.Z * fz)
				elseif a:IsA("Light") then
					pcall(function() a.Range = math.min(60, a.Range * s) end)
				elseif a:IsA("SurfaceGui") then
					if a.SizingMode == Enum.SurfaceGuiSizingMode.PixelsPerStud then a.PixelsPerStud = a.PixelsPerStud / s end
				elseif a:IsA("Texture") then
					a.StudsPerTileU *= s
					a.StudsPerTileV *= s
				end
			end
		end
	end
	if m.PrimaryPart then
		m.PrimaryPart.PivotOffset = m.PrimaryPart.CFrame:ToObjectSpace(newPivot)
	else
		m.WorldPivot = newPivot
	end
	m:SetAttribute("Rescale", math.floor(s * 100 + 0.5) / 100)
end

-- fills along-axis span [a, b] of a frontage with new kit pieces at 2x (depth <= maxD), facing like `ref`
function R.refill(ref, axis, a, b, maxD, palName, rnd)
	local WK = require(SS.WardKit)
	local WB = require(SS.WardBuilder)
	local pal = R.PAL[palName]
	local out = {}
	local cursor = a
	local parent = ref.m.Parent
	local district = ref.m:FindFirstAncestorWhichIsA("Folder")
	while true do
		local remain = b - cursor
		local cand, tot = {}, 0
		for _, e in ipairs(pal) do
			local ft = WK.FOOT[e[1]]
			local tmn, tmx
			if ft then tmn, tmx = extents(WK.template(e[1])) end
			if ft and tmn and (tmx.Z - tmn.Z) <= maxD + 0.5 and (ft.x1 - ft.x0) * R.S_TARGET <= remain + 0.01 then
				table.insert(cand, e)
				tot += e[2]
			end
		end
		local pick, s
		if #cand > 0 then
			local r = rnd:NextNumber() * tot
			for _, e in ipairs(cand) do
				r -= e[2]
				if r <= 0 then pick = e[1] break end
			end
			pick = pick or cand[#cand][1]
			s = R.S_TARGET
		else
			-- last slot: the widest piece that still fits at >= S_MIN_KEEP
			local best, bs = nil, 0
			for _, e in ipairs(pal) do
				local ft = WK.FOOT[e[1]]
				local tmn, tmx
				if ft then tmn, tmx = extents(WK.template(e[1])) end
				if ft and tmn and (tmx.Z - tmn.Z) <= maxD + 0.5 then
					local fit = remain / (ft.x1 - ft.x0)
					if fit >= R.S_MIN_KEEP and fit <= R.S_TARGET and (ft.x1 - ft.x0) > bs then best, bs = e[1], ft.x1 - ft.x0 end
				end
			end
			if not best then break end
			pick = best
			s = remain / bs
		end
		local ft = WK.FOOT[pick]
		local w = ft.x1 - ft.x0
		-- 1x pivot on the same front line (aligned on the piece's real front, awnings and stoops
		-- included, not the kit footprint), then scaled into [cursor, cursor + s*w]
		local tmn = extents(WK.template(pick))
		local look = ref.pv.LookVector
		local frontPt = ref.pv * Vector3.new(0, 0, ref.mn.Z)
		local base = frontPt + look * tmn.Z
		local rot = ref.pv - ref.pv.Position
		local pv = CFrame.new(base.X, ref.pv.Y, base.Z) * rot
		local tints = R.TINTS[pick]
		local m = WK.place(pick, pv, parent, { tint = tints and tints[rnd:NextInteger(1, #tints)] or nil })
		pcall(WB.dress, m, rnd, district and district.Name or "Kamikawa")
		local pivAx = pv.Position:Dot(axis)
		local p1 = (pv * Vector3.new(ft.x0, 0, 0)):Dot(axis)
		local p2 = (pv * Vector3.new(ft.x1, 0, 0)):Dot(axis)
		local offC = (p1 + p2) / 2 - pivAx
		local newCentre = cursor + s * w / 2
		local newPivot = pv + axis * ((newCentre - s * offC) - pivAx)
		R.transform(m, s, newPivot)
		m:SetAttribute("Refill", true)
		table.insert(out, m)
		cursor += s * w + (rnd:NextNumber() < 0.5 and 0 or rnd:NextInteger(1, 3))
		if b - cursor < 8 then break end
	end
	return out
end

-- Nov 23 (later): Alex asked for 1.4x instead of 2x. Takes every rescaled building (attribute
-- Rescale) to `target` x its kit size, packs each frontage from its start (alley gaps kept, never
-- past a fixed building or the frontage's end) and refills what's left at the end with kit pieces
-- at `target`.
function R.toScale(target)
	target = target or 1.4
	local oldT, oldMin = R.S_TARGET, R.S_MIN_KEEP
	R.S_TARGET, R.S_MIN_KEEP = target, 1.05
	local rows = R.rows()
	local rnd = Random.new(1123)
	local scaled, added, n = 0, 0, 0
	for _, row in ipairs(rows) do
		-- segments between fixed buildings
		local segs, cur = {}, { items = {} }
		local segStart = row.items[1].a
		for _, it in ipairs(row.items) do
			if it.fixed then
				cur.a, cur.b = segStart, it.a
				table.insert(segs, cur)
				cur = { items = {} }
				segStart = it.b
			else
				table.insert(cur.items, it)
			end
		end
		local runEnd = -math.huge
		for _, it in ipairs(row.items) do if not it.fixed then runEnd = math.max(runEnd, it.b) end end
		cur.a, cur.b = segStart, runEnd
		table.insert(segs, cur)
		for _, seg in ipairs(segs) do
			if #seg.items > 0 then
				local cursor = seg.items[1].a
				local prevEnd = seg.items[1].a
				local last
				for _, it in ipairs(seg.items) do
					local s0 = it.m:GetAttribute("Rescale") or 1
					local k = target / s0
					local w = it.b - it.a
					local gap = math.max(0, it.a - prevEnd)
					prevEnd = it.b
					local start = cursor + (cursor == seg.items[1].a and 0 or gap)
					if start + k * w > seg.b then k = math.max(0.4, (seg.b - start) / w) end -- never past the segment end
					local pivAx = it.pv.Position:Dot(row.axis)
					local offC = (it.a + it.b) / 2 - pivAx
					local newCentre = start + k * w / 2
					local newPivot = it.pv + row.axis * ((newCentre - k * offC) - pivAx)
					if math.abs(k - 1) > 0.01 or math.abs(newCentre - (it.a + it.b) / 2) > 0.05 then
						R.transform(it.m, k, newPivot)
					end
					it.m:SetAttribute("Rescale", math.floor(s0 * k * 100 + 0.5) / 100)
					scaled += 1
					cursor = start + k * w
					last = it
				end
				-- what's left of the frontage: new kit pieces at the target scale
				local from = cursor + rnd:NextInteger(0, 2)
				if last and seg.b - from >= 14 then
					local depth = last.mx.Z - last.mn.Z
					local pal = R.RESID[last.m:GetAttribute("Piece") or last.m.Name] and "resid" or "commercial"
					-- refill measures from the original front: use the last building as the reference
					local new = R.refill(last, row.axis, from, seg.b, depth, pal, rnd)
					for _, m in ipairs(new) do m:SetAttribute("Rescale", m:GetAttribute("Rescale")) end
					added += #new
				end
			end
		end
		n += 1
		if n % 5 == 0 then task.wait() end
	end
	R.S_TARGET, R.S_MIN_KEEP = oldT, oldMin
	return string.format("rescaled %d buildings to %.2fx, added %d refill pieces", scaled, target, added)
end

-- does it. onlyDistrict (optional) limits it to one district folder name, for testing.
function R.apply(onlyDistrict)
	local rows = R.rows()
	local rnd = Random.new(2311)
	local done, gone, n, refilled = 0, 0, 0, 0
	for _, row in ipairs(rows) do
		local first = row.items[1].m
		local ok = (not onlyDistrict) or first:IsDescendantOf(workspace.WardDistricts:FindFirstChild(onlyDistrict))
		if ok then
			local placed, removed = packRow(row)
			for _, it in ipairs(removed) do
				it.m:Destroy()
				gone += 1
			end
			for _, p in ipairs(placed) do
				local it = p.it
				if p.s < R.S_MIN_KEEP and not it.m:GetAttribute("Rescale") then
					-- this one can't grow enough: narrower pieces at 2x take its frontage
					local w = it.b - it.a
					local a0, b0 = p.newA, p.newA + p.s * w
					local depth = it.mx.Z - it.mn.Z
					local pal = R.RESID[it.m:GetAttribute("Piece") or it.m.Name] and "resid" or "commercial"
					local new = R.refill(it, row.axis, a0, b0, depth, pal, rnd)
					if #new > 0 then
						it.m:Destroy()
						gone += 1
						refilled += #new
						p.s = nil
					end
				end
				if p.s and not it.m:GetAttribute("Rescale") then
					-- where the scaled span starts now vs where it started, along the row axis
					local pivAx = it.pv.Position:Dot(row.axis)
					local oldCentre = (it.a + it.b) / 2
					local offC = oldCentre - pivAx -- centre offset from the pivot along the axis
					local w = it.b - it.a
					local newCentre = p.newA + p.s * w / 2
					local newPivAx = newCentre - p.s * offC
					local newPivot = it.pv + row.axis * (newPivAx - pivAx)
					R.transform(it.m, p.s, newPivot)
					done += 1
				end
			end
			n += 1
			if n % 6 == 0 then task.wait() end
		end
	end
	return string.format("scaled %d buildings, removed %d, added %d refill pieces at 2x", done, gone, refilled)
end

return R
