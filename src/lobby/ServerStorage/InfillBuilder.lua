--!nocheck
-- InfillBuilder: builds the ward infill buildings from ServerStorage.InfillRecipes.
-- require(game.ServerStorage.InfillBuilder:Clone()).build("Hotel")   -- rebuild one
-- require(game.ServerStorage.InfillBuilder:Clone()).buildAll()       -- rebuild every recipe
local M = {}
function M.kit()
	return require(game.ServerStorage.InfillKit:Clone())
end
function M.build(name)
	local K = M.kit()
	local r = game.ServerStorage.InfillRecipes:FindFirstChild(name)
	assert(r, "no recipe " .. tostring(name))
	local fn = require(r:Clone())
	local t = os.clock()
	local model = fn(K)
	return model, os.clock() - t
end
function M.buildAll()
	local out = {}
	for _, r in ipairs(game.ServerStorage.InfillRecipes:GetChildren()) do
		local ok, m = pcall(M.build, r.Name)
		table.insert(out, r.Name .. ": " .. (ok and (m and (m:GetAttribute("Parts") or "?") .. " parts" or "built") or ("ERROR " .. tostring(m))))
		task.wait()
	end
	return table.concat(out, "\n")
end
-- Loot containers inside the walk-in infill buildings. Clones an existing container of each type
-- from Workspace.LootContainers (LootService wires up any container added there). Positions are
-- local to each building's pivot: { building, template, x, y(floor), z, yawDegrees }.
M.LOOT = {
	{ "Konbini_HoshiMart", "SupplyCrate", 12, 0.7, 2.5, 90 },
	{ "Pharmacy_Shimokawa", "MedCabinet", 8, 0.7, -3, 0 },
	{ "Warehouse_SupplyDepot", "SupplyCrate", -12, 0.6, -10, 0 },
	{ "Warehouse_SupplyDepot", "WeaponCase", 2, 0.6, -10, 90 },
	{ "Gym_EvacShelter", "SupplyCrate", 15.5, 0.8, -6, 90 },
	{ "Gym_EvacShelter", "MedCabinet", 26.5, 4.8, -4, 0 },
	{ "WardOffice_HQ", "WeaponCase", 25.5, 0.7, -5, 0 },
	{ "FireStation_Branch2", "MedCabinet", 14, 0.7, -2, 0 },
	{ "Hotel_TowerView", "SupplyCrate", -6, 0.7, -7, 90 },
	{ "DeconStation", "MedCabinet", 14, 0.4, 2.6, 90 },
	{ "CarPark_Shimokawa", "SupplyCrate", -10, 33.5, -38, 0 },
}
function M.placeLoot()
	local lc = workspace:FindFirstChild("LootContainers")
	if not lc then return "no LootContainers" end
	for _, c in ipairs(lc:GetChildren()) do
		if c:GetAttribute("InfillLoot") then c:Destroy() end
	end
	local templates = {}
	for _, c in ipairs(lc:GetChildren()) do
		if not templates[c.Name] and c:IsA("Model") and not c:GetAttribute("RequiresKey") then templates[c.Name] = c end
	end
	local n = 0
	for i, e in ipairs(M.LOOT) do
		local bld = workspace.Infill:FindFirstChild(e[1])
		local t = templates[e[2]]
		if bld and t then
			local c = t:Clone()
			c:SetAttribute("Searched", nil)
			c:SetAttribute("Unlocked", nil)
			c:SetAttribute("InfillLoot", e[1])
			for _, d in ipairs(c:GetDescendants()) do
				if d.Name == "SearchPrompt" or d.Name == "Glint" then d:Destroy() end
			end
			if e[2] == "SupplyCrate" then
				local body = c.PrimaryPart
				for _, d in ipairs(c:GetDescendants()) do
					if d:IsA("MeshPart") and body then
						local rel = body.CFrame:ToObjectSpace(d.CFrame)
						if math.abs(rel.X) > 1 then d:Destroy() else d.CFrame = body.CFrame * (CFrame.new(rel.X, -1.8, rel.Z) * rel.Rotation) end
					end
				end
			end
			local target = bld.WorldPivot * CFrame.new(e[3], e[4], e[5]) * CFrame.Angles(0, math.rad(e[6]), 0)
			c:PivotTo(target.Rotation + c:GetPivot().Position)
			local bcf, bs = c:GetBoundingBox()
			local lift = target.Position.Y - (bcf.Position.Y - bs.Y / 2)
			c:PivotTo(c:GetPivot() + Vector3.new(target.Position.X - bcf.Position.X, lift, target.Position.Z - bcf.Position.Z))
			local body = c.PrimaryPart or c:FindFirstChildWhichIsA("BasePart")
			c:SetAttribute("MapPos", body and body.Position or target.Position)
			c.Name = e[2]
			c.Parent = lc
			n += 1
		end
	end
	return "placed " .. n .. " infill loot containers"
end
return M
