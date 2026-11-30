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
	-- NPCs flow past each other in doorways/alleys without hard capsule logjams;
	-- all groups remain collidable with "Default" (buildings, cars, roads, players).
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

-- Drops a position onto the nearest solid walkable floor below it (skipping characters & invisible walls).
function NavHelper.snapToGround(pos, extraExclude, upCast, downCast)
	local params = buildWorldRayParams(extraExclude)
	local up = upCast or 4.5
	local down = downCast or 24
	local origin = pos + Vector3.new(0, up, 0)
	local hit = workspace:Raycast(origin, Vector3.new(0, -(up + down), 0), params)
	if hit and hit.Instance and hit.Instance.Transparency < 0.95 then
		return hit.Position
	end
	return nil
end

-- True ONLY if a 3-lane (left/center/right) x 2-height (waist + shin) sweep between
-- fromPos and toPos hits zero solid world obstacles (cars, walls, fences, railings, curbs).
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

	-- Sweep slightly shorter than full distance so standing right next to a player doesn't graze wall behind them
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

-- Picks the first waypoint in `wps` that lies meaningfully ahead of `rootPos` so
-- async repaths never yank the NPC backwards toward an already-passed node.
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

-- Picks a clear lateral sidestep point around a snagged bumper/pole/corner.
function NavHelper.pickSidestep(rootPos, goalPos, stepDist, extraExclude)
	local dist = stepDist or 5.5
	local flat = Vector3.new(goalPos.X - rootPos.X, 0, goalPos.Z - rootPos.Z)
	local fwd = flat.Magnitude > 0.1 and flat.Unit or Vector3.new(0, 0, -1)
	local right = Vector3.new(-fwd.Z, 0, fwd.X)
	local params = buildWorldRayParams(extraExclude)

	-- Probe right, left, back-right, back-left and choose the lane with the most open room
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

-- Global async ComputeAsync concurrency cap so 25+ horde zombies never stall server frames.
local MAX_ACTIVE_COMPUTES = 6
local _activeComputes = 0

function NavHelper.isBusy()
	return _activeComputes >= MAX_ACTIVE_COMPUTES
end

-- Computes a path asynchronously on a worker thread.
-- Returns true if the request was accepted (callback will be invoked), false if over budget.
-- callback(waypointsOrNil, usedDest, pathStatus)
function NavHelper.computeAsync(fromPos, toPos, opts, callback)
	if _activeComputes >= MAX_ACTIVE_COMPUTES then
		return false
	end
	_activeComputes += 1
	opts = opts or {}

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
					local list = path:GetWaypoints()
					if list and #list >= 2 then
						return list, dst, path.Status
					end
				end
				return nil, dst, path.Status
			end

			local startPos = NavHelper.snapToGround(fromPos, opts.exclude, 3, 10) or fromPos
			local snappedTo = NavHelper.snapToGround(toPos, opts.exclude, 4, 16) or toPos

			wps, usedDest, status = tryGoal(startPos, snappedTo)

			-- If target is standing on a parked car roof, curb lip, or tight wall corner,
			-- probe 4 perimeter spots around the target (starting toward the NPC) so we still route right up to them!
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
