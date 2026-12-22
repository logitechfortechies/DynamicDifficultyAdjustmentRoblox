-- MapBake (edit-time): bakes the field map plan (ReplicatedStorage.HorrorGame.Modules.MapData)
-- from the ward as it stands, by raycasting a grid from above. Nov 17 2026.
--   require(game.ServerStorage.MapBake:Clone()).bake()      -- 5-stud cells
-- Classes: 0 void, 3 park, 4 water, 5 building, 6 structure, 7 wall, 8 building edge, 9 structure edge.
-- Ground (roads, pavement, sidewalks) is left as the map's base colour.
-- Labels and POIs live in B.LABELS / B.POIS (world studs, no scale).

local B = {}

B.X0, B.Z0, B.W, B.H = -700, -400, 1150, 980

B.LABELS = {
	{ "HOSHIZORA-DORI", 345, -110, 1.05 },
	{ "GAME STATION", 300, -83, 0.62 },
	{ "HOSHIZORA VISION", 400, -14, 0.62 },
	{ "FIELD POST", 296, 2, 0.6 },
	{ "SAKURAGAOKA", 290, 395, 1.05 },
	{ "DR. MORI", 200, 440, 0.55 },
	{ "EVAC LZ", 262, -228, 0.9 },
	{ "CONVOY YARD", 285, 205, 0.8 },
	{ "SHIMOKAWA GENERAL", 9, -275, 0.85 },
	{ "KAMIYAMA STREET", 3, 6, 0.85 },
	{ "MARKET ROW", -99, 180, 0.8 },
	{ "RESIDENTIAL", -99, -240, 0.8 },
	{ "SAKURA PARK", -196, -94, 0.85 },
	{ "THE GARDEN", -60, 380, 0.9 },
	{ "RIVER", -300, 430, 1.0 },
	{ "OLD BRIDGE", -340, 300, 0.7 },
	{ "OLD TOWN", -590, 260, 1.0 },
	{ "SHIMOKAWA CASTLE", -497, 110, 1.0 },
}
B.POIS = {
	{ kind = "drop", label = "DROP POINT", x = -135, z = -141 },
}

local function inFolder(inst, names)
	local n = inst
	while n and n ~= workspace do
		if names[n.Name] then return true end
		n = n.Parent
	end
	return false
end

local PARK = { ["ZEN POND"] = true, ["Sakura Garden"] = true, Trees = true }
local PARK_MAT = { [Enum.Material.Grass] = true, [Enum.Material.LeafyGrass] = true, [Enum.Material.Ground] = true, [Enum.Material.Mud] = true }

function B.bake(cell)
	cell = cell or 5
	local cols, rows = math.floor(B.W / cell), math.floor(B.H / cell)
	local ex = { workspace.Enemies, workspace.Items, workspace.LootContainers, workspace.ZombieSpawns }
	for _, n in ipairs({ "Trees", "CampaignProps", "DropConvoy" }) do
		if workspace:FindFirstChild(n) then table.insert(ex, workspace[n]) end
	end
	local ground = { workspace.Terrain }
	if workspace:FindFirstChild("ROAD") then table.insert(ground, workspace.ROAD) end
	local V = workspace:FindFirstChild("VILLAGE")
	if V then
		for _, n in ipairs({ "SideWalk", "SideRiver" }) do
			if V:FindFirstChild(n) then table.insert(ground, V[n]) end
		end
	end
	-- anything named like a walkable surface counts as ground too
	local function groundish(inst)
		local nm = inst.Name:lower()
		for _, k in ipairs({ "sidewalk", "road", "ground", "floor", "pave", "walk", "bridge", "stairs", "plaza", "kerb", "cobble", "base" }) do
			if nm:find(k, 1, true) then return true end
		end
		return false
	end
	if workspace:FindFirstChild("WardDistricts") then
		for _, d in ipairs(workspace.WardDistricts:GetChildren()) do
			if d:FindFirstChild("Streets") then table.insert(ground, d.Streets) end
		end
	end
	local rpG = RaycastParams.new()
	rpG.FilterType = Enum.RaycastFilterType.Include
	rpG.FilterDescendantsInstances = ground
	rpG.IgnoreWater = true
	local grid = table.create(rows)
	local n = 0
	for r = 1, rows do
		local row = table.create(cols, -1)
		grid[r] = row
		local z = B.Z0 + (r - 0.5) * cell
		for c = 1, cols do
			local x = B.X0 + (c - 0.5) * cell
			local rp = RaycastParams.new()
			rp.FilterType = Enum.RaycastFilterType.Exclude
			rp.FilterDescendantsInstances = ex
			rp.IgnoreWater = false
			local top
			for _ = 1, 6 do
				top = workspace:Raycast(Vector3.new(x, 420, z), Vector3.new(0, -900, 0), rp)
				if top and top.Instance:IsA("BasePart") and top.Instance.Transparency >= 0.95
					and top.Instance.Name ~= "Col" and top.Instance.Name ~= "Ramp" then
					rp:AddToFilter(top.Instance)
				else
					break
				end
			end
			local cls = 0
			if top then
				local inst = top.Instance
				if inst:IsA("Terrain") then
					if top.Material == Enum.Material.Water then cls = 4
					elseif PARK_MAT[top.Material] then cls = 3
					else cls = -1 end
				elseif inFolder(inst, { Perimeter = true }) then
					cls = 7
				elseif inFolder(inst, PARK) then
					cls = 3
				elseif groundish(inst) or inFolder(inst, { SideWalk = true, ROAD = true, Streets = true, SideRiver = true }) then
					cls = -1
				else
					local g = workspace:Raycast(top.Position + Vector3.new(0, 0.2, 0), Vector3.new(0, -400, 0), rpG)
					local gy = g and g.Position.Y or (top.Position.Y - 100)
					local h = top.Position.Y - gy
					cls = (h > 9) and 5 or ((h > 2.5) and 6 or -1)
				end
			end
			row[c] = cls
			n += 1
			if n % 1500 == 0 then task.wait() end
		end
	end
	-- edges
	local function cl(r, c) return (grid[r] and grid[r][c]) or 0 end
	local edge = table.create(rows)
	for r = 1, rows do
		edge[r] = table.create(cols, 0)
		for c = 1, cols do
			local v = grid[r][c]
			if v == 5 or v == 6 then
				if cl(r - 1, c) ~= v or cl(r + 1, c) ~= v or cl(r, c - 1) ~= v or cl(r, c + 1) ~= v then
					edge[r][c] = (v == 5) and 8 or 9
				end
			end
		end
	end
	local parts = {}
	local count = 0
	local function emit(get, cls)
		local open = {}
		local list = {}
		for r = 1, rows do
			local newOpen = {}
			local c = 1
			while c <= cols do
				if get(r, c) == cls then
					local s = c
					while c + 1 <= cols and get(r, c + 1) == cls do c += 1 end
					local key = s * 10000 + c
					local o = open[key]
					if o then
						o[4] += 1
					else
						o = { s, r, c - s + 1, 1 }
						table.insert(list, o)
					end
					newOpen[key] = o
				end
				c += 1
			end
			open = newOpen
		end
		for _, o in ipairs(list) do
			table.insert(parts, string.format("%d,%d,%d,%d,%d", (o[1] - 1) * cell, (o[2] - 1) * cell, o[3] * cell, o[4] * cell, cls))
			count += 1
		end
	end
	local function g(r, c) return grid[r][c] end
	local function e(r, c) return edge[r][c] end
	for _, cls in ipairs({ 3, 4, 7, 5, 6 }) do emit(g, cls) end
	emit(e, 8)
	emit(e, 9)
	-- write MapData
	local L = {}
	for _, l in ipairs(B.LABELS) do
		table.insert(L, string.format("\t\t{ text = %q, x = %d, z = %d, size = %.2f },", l[1], l[2], l[3], l[4]))
	end
	local P = {}
	for _, p in ipairs(B.POIS) do
		table.insert(P, string.format("\t\t{ kind = %q, label = %q, x = %d, z = %d },", p.kind, p.label, p.x, p.z))
	end
	local src = table.concat({
		"-- MapData (generated by ServerStorage.MapBake on " .. os.date("!%Y-%m-%d") .. "; re-run it if the ward changes)",
		"-- Top-down plan of Shimokawa Ward in world studs: rects = \"x,z,w,h,class;...\" relative to origin.",
		"-- classes: 0 void, 3 park, 4 water, 5 building, 6 structure, 7 wall, 8 building edge, 9 structure edge",
		"return {",
		string.format("\torigin = Vector2.new(%d, %d),", B.X0, B.Z0),
		string.format("\tsize = Vector2.new(%d, %d),", B.W, B.H),
		"\tlabels = {",
		table.concat(L, "\n"),
		"\t},",
		"\tpois = {",
		table.concat(P, "\n"),
		"\t},",
		"\trects = \"" .. table.concat(parts, ";") .. "\",",
		"}",
		"",
	}, "\n")
	local md = game.ReplicatedStorage.HorrorGame.Modules.MapData
	md.Source = src
	return count, #src
end

return B
