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
B.LAYOUT = {
	-- entrance from the spawn lawn
	{ "Gate_Korean", -58, 199, 0 },
	{ "Lantern_Kasuga", -66, 202, 0 }, { "Lantern_Kasuga", -50, 202, 0 },
	-- fountain court beside the spawn
	{ "Fountain", -38, 214, 0 },
	{ "Lantern_Oki", -30, 206, 20 }, { "Lantern_Oki", -46, 206, -20 },
	-- the main axis north to the hall: torii, paired lanterns, dragon pillars, komainu at the stair
	{ "Torii_Red", -52, 244, 0 },
	{ "Lantern_Kasuga", -60, 228, 0 }, { "Lantern_Kasuga", -44, 228, 0 },
	{ "Lantern_Kasuga", -60, 252, 0 }, { "Lantern_Kasuga", -44, 252, 0 },
	{ "Dragon_Pillar", -67, 262, 0 }, { "Dragon_Pillar", -37, 262, 0 },
	{ "Komainu_A", -59, 257, 25 }, { "Komainu_Un", -45, 257, -25 },
	{ "Main_Hall", -52, 279, 0 },
	{ "Stone_Urn", -73, 274, 0 }, { "Stone_Urn", -31, 274, 0 },
	-- the pagoda on the north-west rise, a stone torii on its path, overgrown
	{ "Pagoda", -93, 285, 30 },
	{ "Torii_Stone", -78, 262, -60 },
	{ "Lantern_Yukimi", -86, 266, 15 }, { "Lantern_Oki", -100, 268, 0 },
	-- the koi pond (existing terrain water, west of the spawn): bridge + snow-viewing lanterns
	{ "Bridge_Plank", -74, 226, 90, 0 },
	{ "Lantern_Yukimi", -84, 214, -30 }, { "Lantern_Yukimi", -66, 240, 40 },
	{ "Rock_A", -90, 230, 15 }, { "Rock_B", -80, 242, 60 }, { "Rock_B", -64, 213, 140 }, { "Rock_Step", -71, 209, 10 },
	-- the shrine house (stash + gunsmith) on the east side, facing west onto the axis
	{ "Shrine_House", -24, 232, 90 },
	{ "Lantern_Oki", -40, 222, 0 }, { "Lantern_Oki", -40, 242, 0 },
	-- the small gabled shrine tucked in the north-east corner
	{ "Shrine_Gable", -14, 284, -35 },
	{ "Rock_C", -6, 262, 30 }, { "Rock_A", -104, 252, -40 }, { "Rock_C", -104, 206, 200 },
	-- stepping stones from the spawn to the shrine house
	{ "Rock_Step", -50, 216, 0 }, { "Rock_Step", -46, 220, 30 }, { "Rock_Step", -42, 225, 70 },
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

function B.build()
	local K = require(ServerStorage:WaitForChild("SanctuaryKit"):Clone())
	local root = folder()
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
	return ("placed %d assets\n%s"):format(#placed, table.concat(report, "\n"))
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
