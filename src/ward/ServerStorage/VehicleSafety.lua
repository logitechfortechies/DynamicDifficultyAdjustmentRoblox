--!nocheck
-- VehicleSafety (server, Dec 11 2026)
-- Shared by VehicleService (HMV) and GunshipFlight: getting out of a vehicle without getting stuck.
--   VehicleSafety.exitCFrame(model, frame, seat, char, exits, pref) -> CFrame to stand the character at
--     exits = { name = Vector3 offset at ground level in vehicle space (right = +X, front = -Z) }
--     pref  = the exit name to try first (the side the seat is on)
--   A spot counts when it has solid ground (within 7 studs of the vehicle's ground point), room
--   for an R6 body and no wall between it and the vehicle. Each exit is tried slid along the
--   vehicle too; among clear spots, fewer anomalies around wins. Last resort: on the roof.
--   VehicleSafety.place(char, cf)   puts a character there with no leftover velocity
--   VehicleSafety.setGroup(char, g)  collision group on every part of a character
local Players = game:GetService("Players")
local V = {}

local box = OverlapParams.new()
box.FilterType = Enum.RaycastFilterType.Exclude
box.RespectCanCollide = true
local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Exclude
ray.RespectCanCollide = true

local function enemiesNear(p, r)
	local f = workspace:FindFirstChild("Enemies")
	if not f then return 0 end
	local n = 0
	for _, e in ipairs(f:GetChildren()) do
		local rp = e:FindFirstChild("HumanoidRootPart")
		local h = e:FindFirstChildOfClass("Humanoid")
		if rp and h and h.Health > 0 and (rp.Position - p).Magnitude < r then n += 1 end
	end
	return n
end

local function ignoreList(model, char)
	local ig = { model }
	if char then table.insert(ig, char) end
	for _, n in ipairs({ "Enemies", "Allies", "Items", "DroppedBags", "GunshipFX" }) do
		local f = workspace:FindFirstChild(n)
		if f then table.insert(ig, f) end
	end
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character and p.Character ~= char then table.insert(ig, p.Character) end
	end
	return ig
end

function V.standable(pos, groundY, centre)
	-- ground under the spot
	local g = workspace:Raycast(pos + Vector3.new(0, 6, 0), Vector3.new(0, -16, 0), ray)
	if not g or g.Normal.Y < 0.6 or math.abs(g.Position.Y - groundY) > 7 then return nil end
	local stand = g.Position + Vector3.new(0, 3.05, 0)
	-- room for the body (R6: 2 wide, 5 tall, root 3 above the feet)
	if #workspace:GetPartBoundsInBox(CFrame.new(stand + Vector3.new(0, -0.1, 0)), Vector3.new(2.2, 4.8, 2.2), box) > 0 then return nil end
	-- no wall between the vehicle and the spot
	if centre then
		local from = Vector3.new(centre.X, stand.Y, centre.Z)
		local d = stand - from
		if d.Magnitude > 0.5 and workspace:Raycast(from, d, ray) then return nil end
	end
	return stand
end

function V.exitCFrame(model, frame, seat, char, exits, pref)
	local ig = ignoreList(model, char)
	box.FilterDescendantsInstances = ig
	ray.FilterDescendantsInstances = ig
	local order = {}
	if pref and exits[pref] then table.insert(order, pref) end
	for _, k in ipairs({ "R", "L", "Rear", "Front" }) do
		if k ~= pref and exits[k] then table.insert(order, k) end
	end
	for k in pairs(exits) do
		if not table.find(order, k) then table.insert(order, k) end
	end
	local groundY = frame.Position.Y
	local centre = frame * Vector3.new(0, 0, 0)
	local best, bestScore
	for i, k in ipairs(order) do
		local off = exits[k]
		-- slide along the vehicle's side (sides) or across its end (front / back)
		local along = math.abs(off.X) > math.abs(off.Z) and Vector3.new(0, 0, 1) or Vector3.new(1, 0, 0)
		for j, s in ipairs({ 0, -3, 3, -6, 6 }) do
			local p = frame * (off + along * s)
			local stand = V.standable(p, groundY, centre)
			if stand then
				local score = (i - 1) * 2 + (j - 1) * 0.5 + enemiesNear(stand, 7) * 3
				if not bestScore or score < bestScore then best, bestScore = stand, score end
				break
			end
		end
		if bestScore and bestScore < 1 then break end -- the preferred side, clear and quiet
	end
	local look = Vector3.new(frame.LookVector.X, 0, frame.LookVector.Z)
	if look.Magnitude < 0.05 then look = Vector3.new(0, 0, -1) end
	look = look.Unit
	if best then return CFrame.lookAt(best, best + look), true end
	-- nowhere clear beside it: stand on top
	local cf, size = model:GetBoundingBox()
	local top = Vector3.new(frame.Position.X, cf.Position.Y + size.Y / 2 + 3.2, frame.Position.Z)
	return CFrame.lookAt(top, top + look), false
end

function V.setGroup(char, group)
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") then d.CollisionGroup = group end
	end
end

function V.place(char, cf)
	if not char or not char.Parent then return end
	char:PivotTo(cf)
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") then
			d.AssemblyLinearVelocity = Vector3.zero
			d.AssemblyAngularVelocity = Vector3.zero
		end
	end
end

return V
