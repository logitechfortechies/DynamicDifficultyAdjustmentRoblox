-- MilitaryZone (dev tool -- lives in ServerStorage, never runs in game)
--
-- Dresses the original city's empty ground with REAL assets only (MapKit,
-- MapKit.Military, the city's own cars and village lamps):
--   * T-wall perimeter along the original map boundary (scaled x0.55)
--   * East field = military evacuation staging zone: container yard by the
--     tower, military camp to the north (the LZ and convoy compound are built
--     by ExtractionSites inside this zone)
--   * The empty lot in the middle of town becomes a parking lot
-- Output: Workspace.MilitaryZone, Workspace.Perimeter
--     require(game.ServerStorage.MilitaryZone:Clone()).Build()

local M = {}
M.BOUNDS = { x0 = -435, x1 = 285, z0 = -228, z1 = 351 } -- original map x0.55
M.CAMP = Vector3.new(190, 0, 262)
M.YARD = Vector3.new(128, 0, -40)
M.PARKING = { x0 = -35, x1 = 85, z0 = 52, z1 = 112 }

local rng, params, kit, mil, folder

local function ground(x, z)
	local h = workspace:Raycast(Vector3.new(x, 120, z), Vector3.new(0, -200, 0), params)
	return h and h.Position or Vector3.new(x, 0, z)
end
local function src(name) return (kit and kit:FindFirstChild(name)) or (mil and mil:FindFirstChild(name)) end
local function put(name, x, z, yaw, parent)
	local s = src(name); if not s then return end
	local c = s:Clone()
	c:PivotTo(CFrame.new(ground(x, z)) * CFrame.Angles(0, math.rad(yaw or 0), 0))
	c.Parent = parent or folder
	return c
end

local lampSrc
local function lamp(x, z, parent)
	if not lampSrc then return end
	local c = lampSrc:Clone()
	for _, d in ipairs(c:GetDescendants()) do if d:IsA("LuaSourceContainer") then d:Destroy() elseif d:IsA("BasePart") then d.Anchored = true end end
	local cf, s = c:GetBoundingBox()
	local g = ground(x, z)
	c:PivotTo(c:GetPivot() + (g - (cf.Position - Vector3.new(0, s.Y / 2, 0))))
	c.Parent = parent or folder
	local top, ty = nil, -math.huge
	for _, d in ipairs(c:GetDescendants()) do if d:IsA("BasePart") and d.Position.Y > ty then top, ty = d, d.Position.Y end end
	if top and not c:FindFirstChildWhichIsA("Light", true) then
		local l = Instance.new("PointLight"); l.Range = 26; l.Brightness = 1.4; l.Color = Color3.fromRGB(255, 205, 150); l.Parent = top
	end
	return c
end

local function hescoLine(x0, z0, x1, z1, gapAt, parent)
	local a, b = Vector3.new(x0, 0, z0), Vector3.new(x1, 0, z1)
	local dir, len = (b - a).Unit, (b - a).Magnitude
	for d = 2.6, len, 5.2 do
		if not gapAt or math.abs(d - gapAt) > 8 then
			local p = a + dir * d
			put("Hesco", p.X, p.Z, 0, parent)
		end
	end
end

function M.Build()
	for _, n in ipairs({ "MilitaryZone", "Perimeter" }) do local o = workspace:FindFirstChild(n); if o then o:Destroy() end end
	folder = Instance.new("Folder"); folder.Name = "MilitaryZone"; folder.Parent = workspace
	local per = Instance.new("Folder"); per.Name = "Perimeter"; per.Parent = workspace
	rng = Random.new(5)
	kit = game.ServerStorage:FindFirstChild("MapKit")
	mil = kit and kit:FindFirstChild("Military")
	params = RaycastParams.new(); params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder, per, workspace.Enemies, workspace.Items, workspace.LootContainers }
	for _, d in ipairs(workspace.VILLAGE:GetDescendants()) do
		if d:IsA("Model") and d.Name == "StreetLamp" and d.Parent.Name == "StreetLamp" then lampSrc = d break end
	end
	local report = {}

	-- 1. T-wall perimeter along the original boundary
	local tw = src("TWall")
	if tw then
		local _, ts = tw:GetBoundingBox()
		local step = math.max(ts.X, ts.Z) - 0.05
		local B = M.BOUNDS
		local n = 0
		local function line(a, b)
			local dir, len = (b - a).Unit, (b - a).Magnitude
			local yaw = math.deg(math.atan2(-dir.Z, dir.X)) + (ts.X >= ts.Z and 0 or 90)
			for d = step / 2, len, step do
				local p = a + dir * d
				local c = tw:Clone(); c:PivotTo(CFrame.new(ground(p.X, p.Z)) * CFrame.Angles(0, math.rad(yaw), 0)); c.Parent = per
				n += 1
			end
		end
		line(Vector3.new(B.x0, 0, B.z0), Vector3.new(B.x1, 0, B.z0))
		line(Vector3.new(B.x1, 0, B.z0), Vector3.new(B.x1, 0, B.z1))
		line(Vector3.new(B.x1, 0, B.z1), Vector3.new(B.x0, 0, B.z1))
		line(Vector3.new(B.x0, 0, B.z1), Vector3.new(B.x0, 0, B.z0))
		report.twalls = n
	end

	-- 2. Military camp (north end of the east field)
	local camp = Instance.new("Model"); camp.Name = "MilitaryCamp"; camp.Parent = folder
	local C = M.CAMP
	hescoLine(C.X - 70, C.Z - 50, C.X + 70, C.Z - 50, 70, camp)
	hescoLine(C.X - 70, C.Z - 50, C.X - 70, C.Z + 60, nil, camp)
	local fleet = { { "Humvee", -45, -20, 0 }, { "Humvee", -30, -20, 0 }, { "APC", -15, -20, 0 }, { "TroopTruck", 15, -16, 90 }, { "CargoTruck", 15, 6, 90 }, { "Humvee", -45, 30, 180 } }
	for _, v in ipairs(fleet) do put(v[1], C.X + v[2], C.Z + v[3], v[4], camp) end
	put("CamoNet", C.X + 45, C.Z - 25, 0, camp); put("CamoNet", C.X + 45, C.Z - 5, 0, camp); put("CamoNet", C.X + 45, C.Z + 15, 90, camp)
	put("Tarp", C.X + 35, C.Z + 35, 0, camp)
	put("Generator", C.X - 10, C.Z + 40, 0, camp)
	put("ContainerStack", C.X + 55, C.Z + 45, 90, camp)
	for k = 0, 4 do put("Crate", C.X - 50 + k * 4.4, C.Z + 48, 90, camp) end
	for k = 0, 2 do put("Barrel", C.X + 20 + k * 2.6, C.Z + 44, 0, camp) end
	lamp(C.X - 60, C.Z - 40, camp); lamp(C.X + 60, C.Z - 40, camp); lamp(C.X, C.Z + 50, camp)

	-- 3. Container yard by the tower
	local yard = Instance.new("Model"); yard.Name = "ContainerYard"; yard.Parent = folder
	local Y = M.YARD
	local boxes = { { "ShippingContainer", -20, -28, 90 }, { "ShippingContainer", -20, -16, 90 }, { "ContainerStack", 8, -22, 0 }, { "ShippingContainer", 22, 10, 0 }, { "ShippingContainer", -22, 22, 88 }, { "ContainerStack", -4, 26, 90 } }
	for _, b in ipairs(boxes) do put(b[1], Y.X + b[2], Y.Z + b[3], b[4], yard) end
	for k = 0, 3 do put("Pallet", Y.X + 4 + k * 4, Y.Z + 2, 0, yard) end
	put("WireSpool", Y.X - 6, Y.Z + 4, 0, yard); put("WireSpool", Y.X - 2, Y.Z + 6, 30, yard)
	put("Stepladder", Y.X + 14, Y.Z - 6, 20, yard)
	put("TroopTruck", Y.X + 30, Y.Z - 18, 0, yard)
	lamp(Y.X - 30, Y.Z, yard); lamp(Y.X + 30, Y.Z + 30, yard)

	-- 4. Parking lot in the middle of town (the city's own cars)
	local lot = Instance.new("Model"); lot.Name = "ParkingLot"; lot.Parent = folder
	local cars = {}
	for _, v in ipairs(workspace.Vechiles:GetChildren()) do
		if v:IsA("Model") and #cars < 6 then
			local _, s = v:GetBoundingBox()
			if s.Z > s.X and s.Z < 24 and s.Y < 9 then table.insert(cars, v) end
		end
	end
	local P = M.PARKING
	local placed = 0
	for row = 0, 1 do
		for x = P.x0 + 10, P.x1 - 10, 11 do
			if #cars > 0 and rng:NextNumber() < 0.6 then
				local c = cars[rng:NextInteger(1, #cars)]:Clone()
				for _, d in ipairs(c:GetDescendants()) do if d:IsA("LuaSourceContainer") then d:Destroy() elseif d:IsA("BasePart") then d.Anchored = true end end
				local z = row == 0 and P.z0 + 14 or P.z1 - 14
				local cf, s = c:GetBoundingBox()
				local g = ground(x, z)
				local target = CFrame.new(g + Vector3.new(0, s.Y / 2, 0)) * CFrame.Angles(0, math.rad((row == 0 and 0 or 180) + rng:NextNumber(-6, 6)), 0)
				c:PivotTo(target * cf:ToObjectSpace(c:GetPivot()))
				c.Parent = lot
				placed += 1
			end
		end
	end
	lamp((P.x0 + P.x1) / 2, (P.z0 + P.z1) / 2, lot)
	report.parked = placed

	local parts = 0
	for _, d in ipairs(folder:GetDescendants()) do if d:IsA("BasePart") then parts += 1 end end
	for _, d in ipairs(per:GetDescendants()) do if d:IsA("BasePart") then parts += 1 end end
	report.parts = parts
	return report
end

return M
