-- NavHelper (server, ReplicatedStorage.HorrorGame.Modules)
-- Shared smart navigation & collision-group layer for Enemies, Allies, and Bosses:
--   * Collision groups (TLN_Enemies, TLN_Allies, Horde) prevent NPCs from physically
--     jamming each other in doorways/streets while keeping full world & player collision.
--   * RespectCanCollide waist+shin 3-lane clearance checks before direct straight-line MoveTo
--     so NPCs route AROUND parked cars, fences, sandbags, and corners instead of pushing into them.
--   * Budgeted non-blocking async PathfindingService queries (AgentCanJump = true) with
--     perimeter floor-snap fallback when a target stands on a car roof, curb, or tight corner.
--   * Forward-waypoint selection (zero backward stutter on repath) and lateral+jump unstick.

local Players            = game:GetService("Players")
local PhysicsService     = game:GetService("PhysicsService")
local PathfindingService = game:GetService("PathfindingService")

local NavHelper = {}

NavHelper.GROUPS = {
	ENEMY = "TLN_Enemies",
	ALLY  = "TLN_Allies",
	HORDE = "Horde",
}

local _groupsReady = false
function NavHelper.initCollisionGroups()
	if _groupsReady then return end
	_groupsReady = true
	local function ensure(name)
		pcall(function()
			if not PhysicsService:IsCollisionGroupRegistered(name) then
				PhysicsService:RegisterCollisionGroup(name)
			end
		end)
	end
	ensure(NavHelper.GROUPS.ENEMY)
	ensure(NavHelper.GROUPS.ALLY)
	ensure(NavHelper.GROUPS.HORDE)

	local function noCollide(a, b)
		pcall(function() PhysicsService:CollisionGroupSetCollidable(a, b, false) end)
	end
	noCollide(NavHelper.GROUPS.ENEMY, NavHelper.GROUPS.ENEMY)
	noCollide(NavHelper.GROUPS.ENEMY, NavHelper.GROUPS.HORDE)
	noCollide(NavHelper.GROUPS.HORDE, NavHelper.GROUPS.HORDE)
	noCollide(NavHelper.GROUPS.ALLY,  NavHelper.GROUPS.ALLY)
	noCollide(NavHelper.GROUPS.ALLY,  NavHelper.GROUPS.ENEMY)
	noCollide(NavHelper.GROUPS.ALLY,  NavHelper.GROUPS.HORDE)
end

function NavHelper.setGroup(model, groupName)
	if not model then return end
	NavHelper.initCollisionGroups()
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			local cur = d.CollisionGroup
			if cur == "Default" or cur == NavHelper.GROUPS.ENEMY or cur == NavHelper.GROUPS.ALLY or cur == NavHelper.GROUPS.HORDE then
				d.CollisionGroup = groupName
			end
		end
	end
end

local function buildWorldRayParams(extraExclude)
	local ex = {}
	local en = workspace:FindFirstChild("Enemies")
	if en then table.insert(ex, en) end
	local al = workspace:FindFirstChild("Allies")
	if al then table.insert(ex, al) end
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then table.insert(ex, p.Character) end
	end
	if type(extraExclude) == "table" then
		for _, inst in ipairs(extraExclude) do table.insert(ex, inst) end
	elseif extraExclude then
		table.insert(ex, extraExclude)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ex
	params.RespectCanCollide = true
	return params
end

function NavHelper.snapToGround(pos, extraExclude, upCast, downCast)
	local params = buildWorldRayParams(extraExclude)
	local up = upCast or 4.5
	local down = downCast or 24
	local origin = pos + Vector3.new(0, up, 0)
	local hit = workspace:Raycast(origin, Vector3.new(0, -(up + down), 0), params)
	if hit and hit.Instance and (hit.Instance.Transparency < 0.95 or hit.Instance.Name == "Collider") then
		return hit.Position
	end
	return nil
end

function NavHelper.hasDirectClearance(fromPos, toPos, agentRadius, maxDy, extraExclude)
	local dy = math.abs(toPos.Y - fromPos.Y)
	if dy > (maxDy or 2.6) then return false end

	local flat = Vector3.new(toPos.X - fromPos.X, 0, toPos.Z - fromPos.Z)
	local dist = flat.Magnitude
	if dist < 1.8 then return true end

	local dir = flat / dist
	local right = Vector3.new(-dir.Z, 0, dir.X)
	local halfW = math.clamp((agentRadius or 2.0) * 0.72, 0.9, 2.8)
	local params = buildWorldRayParams(extraExclude)

	local checkLen = math.max(0.5, dist - 1.2)
	local vec = dir * checkLen

	local heights = { 0.4, -1.0 }
	local lanes   = { 0, -halfW, halfW }
	for _, hy in ipairs(heights) do
		local y = fromPos.Y + hy
		for _, lx in ipairs(lanes) do
			local startPos = Vector3.new(fromPos.X, y, fromPos.Z) + right * lx
			local hit = workspace:Raycast(startPos, vec, params)
			if hit then
				return false
			end
		end
	end
	return true
end

function NavHelper.pickForwardWaypoint(wps, rootPos, minAhead)
	if not wps or #wps == 0 then return nil, 1 end
	local thresh = minAhead or 2.2
	local bestIdx = math.min(2, #wps)
	for i = 2, #wps do
		local wp = wps[i].Position
		local d = Vector3.new(wp.X - rootPos.X, 0, wp.Z - rootPos.Z).Magnitude
		if d >= thresh or wps[i].Action == Enum.PathWaypointAction.Jump then
			bestIdx = i
			break
		end
		bestIdx = i
	end
	return wps[bestIdx], bestIdx
end

function NavHelper.pickSidestep(rootPos, goalPos, stepDist, extraExclude)
	local dist = stepDist or 5.5
	local flat = Vector3.new(goalPos.X - rootPos.X, 0, goalPos.Z - rootPos.Z)
	local fwd = flat.Magnitude > 0.1 and flat.Unit or Vector3.new(0, 0, -1)
	local right = Vector3.new(-fwd.Z, 0, fwd.X)
	local params = buildWorldRayParams(extraExclude)

	local candidates = {
		(right * 0.85 + fwd * 0.52).Unit,
		(-right * 0.85 + fwd * 0.52).Unit,
		(right * 0.85 - fwd * 0.52).Unit,
		(-right * 0.85 - fwd * 0.52).Unit,
	}
	local bestDir, bestClear = nil, -1
	for _, cdir in ipairs(candidates) do
		local h = workspace:Raycast(rootPos + Vector3.new(0, 0.3, 0), cdir * (dist + 2), params)
		local clear = h and h.Distance or (dist + 2)
		if clear > bestClear then
			bestClear = clear
			bestDir = cdir
		end
	end
	local moveDist = math.min(dist, math.max(2.5, bestClear - 1.2))
	local target = rootPos + (bestDir or right) * moveDist
	local floored = NavHelper.snapToGround(target, extraExclude, 4, 14)
	return floored or target
end

local MAX_ACTIVE_COMPUTES = 6
local _activeComputes = 0

local flights -- every stair: the points of its two flights, from the foot to the top
local function linkStairs()
	if flights then return end
	flights = {}
	if not game:GetService("RunService"):IsServer() then return end
	local wd = workspace:FindFirstChild("WardDistricts")
	local town = wd and wd:FindFirstChild("Town")
	if not town then return end
	local f = Instance.new("Folder")
	f.Name, f.Parent = "NavLinks", workspace
	for _, m in ipairs(town:GetDescendants()) do
		if m:IsA("Model") and m.Name:sub(1, 8) == "TK_Stair" then
			local cf, pts = m:GetPivot(), { lanes = {} } -- (Jan 2 2027) the wide stairs: two lanes side by side, so a crowd does not queue
			for n, x in ipairs({ 1.9, 4.0 }) do
				local lane, z = {}, n == 1 and 7.0 or 9.0
				for k, v in ipairs({ Vector3.new(x, 0.3, -6.6), Vector3.new(x, 0.4, -3.3), Vector3.new(x, 6.6, z), Vector3.new(-x, 6.6, z), Vector3.new(-x, 13.2, -3.3), Vector3.new(-x, 13.2, -6.6) }) do lane[k] = cf * v end
				pts.lanes[n] = lane
			end
			pts[1], pts[6] = cf * Vector3.new(3, 0.3, -7), cf * Vector3.new(-3, 13.2, -7)
			local p = Instance.new("Part")
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency, p.Size, p.CFrame, p.Parent = true, false, false, true, 1, Vector3.one, cf, f -- (with CanTouch off the link is dead)
			local a, b = Instance.new("Attachment"), Instance.new("Attachment")
			a.Parent, b.Parent = p, p
			a.WorldPosition, b.WorldPosition = cf * Vector3.new(3, 0.2, -7.5), cf * Vector3.new(-3, 13.2, -7.5)
			local l = Instance.new("PathfindingLink")
			l.Attachment0, l.Attachment1, l.IsBidirectional, l.Label = a, b, true, "Stairs"
			l.Parent = f
			flights[#flights + 1] = pts
			m.Destroying:Once(function() p:Destroy() l:Destroy() end)
		end
	end
end
local function overStairs(list)
	local out
	for i, w in ipairs(list) do
		local pts, up
		if w.Label == "Stairs" then -- (the point where the link comes out carries its name)
			local best = 9
			for _, q in ipairs(flights or {}) do
				local a, b = (w.Position - q[1]).Magnitude, (w.Position - q[6]).Magnitude
				if a < best then best, pts, up = a, q, false end
				if b < best then best, pts, up = b, q, true end
			end
		end
		if pts then
			out = out or table.move(list, 1, i - 1, 1, {})
			pts = pts.lanes[math.random(1, 2)]
			for k = 1, 6 do out[#out + 1] = PathWaypoint.new(pts[up and k or 7 - k], Enum.PathWaypointAction.Walk) end
		elseif out then out[#out + 1] = w end
	end
	return out or list
end
function NavHelper.isBusy()
	return _activeComputes >= MAX_ACTIVE_COMPUTES
end

function NavHelper.computeAsync(fromPos, toPos, opts, callback)
	if _activeComputes >= MAX_ACTIVE_COMPUTES then
		return false
	end
	_activeComputes += 1
	opts = opts or {}
	linkStairs()

	task.spawn(function()
		local wps, usedDest, status = nil, toPos, Enum.PathStatus.NoPath
		local okRun = pcall(function()
			local path = PathfindingService:CreatePath({
				AgentRadius     = opts.agentRadius or 2.0,
				AgentHeight     = opts.agentHeight or 5.5,
				AgentCanJump    = opts.canJump ~= false,
				AgentCanClimb   = false,
				WaypointSpacing = opts.waypointSpacing or 4,
			})

			local function tryGoal(src, dst)
				local ok = pcall(function() path:ComputeAsync(src, dst) end)
				if ok and (path.Status == Enum.PathStatus.Success or (opts.allowPartial and path.Status == Enum.PathStatus.ClosestNoPath)) then
					local list = overStairs(path:GetWaypoints())
					if list and #list >= 2 then
						return list, dst, path.Status
					end
				end
				return nil, dst, path.Status
			end

			local startPos = NavHelper.snapToGround(fromPos, opts.exclude, 3, 10) or fromPos
			local snappedTo = NavHelper.snapToGround(toPos, opts.exclude, 4, 16) or toPos

			wps, usedDest, status = tryGoal(startPos, snappedTo)

			if not wps and opts.tryPerimeter ~= false then
				local flat = Vector3.new(startPos.X - toPos.X, 0, startPos.Z - toPos.Z)
				local backDir = flat.Magnitude > 0.1 and flat.Unit or Vector3.new(0, 0, 1)
				local sideDir = Vector3.new(-backDir.Z, 0, backDir.X)
				local r = opts.perimeterRadius or 5.5
				local probes = {
					toPos + backDir * r,
					toPos + sideDir * r,
					toPos - sideDir * r,
					toPos + backDir * (r * 1.7),
				}
				for _, p in ipairs(probes) do
					local g = NavHelper.snapToGround(p, opts.exclude, 6, 20)
					if g then
						local list, ud, st = tryGoal(startPos, g)
						if list then
							wps, usedDest, status = list, ud, st
							break
						end
					end
				end
			end
		end)

		_activeComputes = math.max(0, _activeComputes - 1)
		if callback then
			pcall(callback, okRun and wps or nil, usedDest, status)
		end
	end)

	return true
end

return NavHelper
-- (solid 1) Dec 25 2026

-- (stairs 1) Dec 25 2026

-- (wide stairs 1) Jan 2 2027
