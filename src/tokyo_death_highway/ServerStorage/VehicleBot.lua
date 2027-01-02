--!nocheck
-- VehicleBot (ServerStorage, Jan 1 2027): a soldier at the wheel and a soldier on the gun. Whoever of them sits in a crew seat works it by himself, in every
-- vehicle of VehicleData: trucks, fighting vehicles, tanks. The physics are the players' own (VehicleDrive), the rounds too (MountedGunService).
--   Bot.goal[vehicle] = { pos = Vector3 } | { follow = Player }, stop = studs before it, fight = false (drives on under fire)
--   Bot.status[vehicle] = { mode = "drive" | "fight" | "wait" | "stuck", left = studs to go }
--   _G.TLN_VehicleBot[vehicle] = { thr, steer, hand }: VehicleService drives with it while no player has the wheel
-- Roads: the streets of the town (ROADS), everywhere else the PathfindingService with a wide body.
local Players, RS, SS, PFS = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("ServerStorage"), game:GetService("PathfindingService")
local Modules = RS:WaitForChild("HorrorGame"):WaitForChild("Modules")
local VData = require(Modules:WaitForChild("VehicleData"))
local Guns = require(Modules:WaitForChild("MountedGunData"))
local Drive = require(Modules:WaitForChild("VehicleDrive"))
local As = require(SS:WaitForChild("NpcAs"))
local V3 = Vector3.new
local Bot = { goal = setmetatable({}, { __mode = "k" }), status = setmetatable({}, { __mode = "k" }) }
local input = setmetatable({}, { __mode = "k" })
_G.TLN_VehicleBot = input
local function flat(v) return V3(v.X, 0, v.Z) end
local function dist2(a, b) return flat(a - b).Magnitude end
local function frameOf(m) local ch = m.Chassis local t = ch:GetAttribute("ChToVeh") return typeof(t) == "CFrame" and ch.CFrame * t or ch.CFrame end

---------------------------------------------------------------- the streets of Yomikawa: middle lines (the same lanes WarService keeps free)
local ROADS = { { -246, 0, 246, 0 }, { -240, -90, 240, -90 }, { -240, 90, 240, 90 }, { -118, -90, -118, 90 }, { 118, -90, 118, 90 }, { 0, 0, 0, -90 } }
local NODES, EDGES = {}, {}
do
	local function node(x, z)
		for i, n in ipairs(NODES) do if math.abs(n.X - x) < 1 and math.abs(n.Z - z) < 1 then return i end end
		NODES[#NODES + 1] = V3(x, 0, z)
		EDGES[#NODES] = {}
		return #NODES
	end
	for _, r in ipairs(ROADS) do
		local along = r[2] == r[4] -- along x
		local cuts = { along and r[1] or r[2], along and r[3] or r[4] }
		for _, q in ipairs(ROADS) do
			if (q[2] == q[4]) ~= along then
				if along then if q[1] > r[1] and q[1] < r[3] and r[2] >= math.min(q[2], q[4]) - 1 and r[2] <= math.max(q[2], q[4]) + 1 then cuts[#cuts + 1] = q[1] end
				elseif q[2] >= math.min(r[2], r[4]) and q[2] <= math.max(r[2], r[4]) and r[1] >= q[1] and r[1] <= q[3] then cuts[#cuts + 1] = q[2] end
			end
		end
		table.sort(cuts)
		local last
		for _, c in ipairs(cuts) do
			local n = along and node(c, r[2]) or node(r[1], c)
			if last and last ~= n then
				if not table.find(EDGES[last], n) then table.insert(EDGES[last], n) table.insert(EDGES[n], last) end
			end
			last = n
		end
	end
end
local function town() return workspace:FindFirstChild("WarMap") ~= nil end
-- the nearest spot on a street: which one, and its two ends
local function onRoad(p)
	local best, bd, a, b
	for i, list in ipairs(EDGES) do
		for _, j in ipairs(list) do
			if j > i then
				local A, B = NODES[i], NODES[j]
				local ab = B - A
				local t = math.clamp(flat(p - A):Dot(ab) / ab:Dot(ab), 0, 1)
				local q = A + ab * t
				local d = dist2(q, p)
				if not bd or d < bd then best, bd, a, b = q, d, i, j end
			end
		end
	end
	return best, bd, a, b
end
Bot.onRoad = onRoad
local function streets(from, to)
	local p, pd, a1, b1 = onRoad(from)
	local q, qd, a2, b2 = onRoad(to)
	if pd > 70 or qd > 70 then return nil end
	if a1 == a2 and b1 == b2 then return { p, q } end
	local cost, prev, open = { [a1] = dist2(p, NODES[a1]), [b1] = dist2(p, NODES[b1]) }, {}, { [a1] = true, [b1] = true }
	while true do
		local n, c
		for k in pairs(open) do if not c or cost[k] < c then n, c = k, cost[k] end end
		if not n then break end
		open[n] = nil
		for _, k in ipairs(EDGES[n]) do
			local w = c + dist2(NODES[n], NODES[k])
			if not cost[k] or w < cost[k] - 0.1 then cost[k], prev[k], open[k] = w, n, true end
		end
	end
	local e = (cost[a2] or 1e9) + dist2(q, NODES[a2]) < (cost[b2] or 1e9) + dist2(q, NODES[b2]) and a2 or b2
	if not cost[e] then return nil end
	local list = { q }
	local n = e
	while n do table.insert(list, 1, NODES[n]) n = prev[n] end
	table.insert(list, 1, p)
	-- the first corner lies behind him: leave it out
	if #list >= 3 and (list[2] - p):Dot(list[3] - p) < 0 and dist2(p, list[2]) < 1 then table.remove(list, 2) end
	return list
end

---------------------------------------------------------------- who sits there
local function npcIn(seat)
	local h = seat and seat.Occupant
	local c = h and h.Parent
	if not c or Players:GetPlayerFromCharacter(c) or h.Health <= 0 then return nil end
	return c, h
end
local names = setmetatable({}, { __mode = "k" })
function Bot.who(char)
	local s = _G.TLN_SB and _G.TLN_SB.of[char]
	if s then return s:who() end
	if not names[char] then names[char] = As.new({ name = char:GetAttribute("Callsign") or char.Name, side = char:GetAttribute("Side"), army = char:GetAttribute("Army"), model = char }) end
	return names[char]
end
local function sideOf(char) return char:GetAttribute("Side") end

local world = RaycastParams.new()
world.FilterType, world.RespectCanCollide = Enum.RaycastFilterType.Exclude, true
local worldAt = 0
local function look(v)
	local now = os.clock()
	if now - worldAt > 0.5 or not world.FilterDescendantsInstances[1] then
		worldAt = now
		local ex = {}
		for _, n in ipairs({ "Enemies", "Allies", "Neutrals", "WarFx", "VehicleFX", "DestructionFX", "GunshipFX", "SpellFx", "WarGhost", "DroppedBags", "Items", "AllyFX" }) do local f = workspace:FindFirstChild(n) if f then ex[#ex + 1] = f end end
		for _, p in ipairs(Players:GetPlayers()) do if p.Character then ex[#ex + 1] = p.Character end end
		world.FilterDescendantsInstances = ex
	end
	return world
end
local function ray(v, from, way)
	local p = look(v)
	local pos, left = from, way
	for _ = 1, 4 do -- his own vehicle is no obstacle
		local h = workspace:Raycast(pos, left, p)
		if not h then return nil end
		if not h.Instance:IsDescendantOf(v) then return h end
		local step = h.Distance + 0.3
		if step >= left.Magnitude then return nil end
		pos += left.Unit * step
		left = left.Unit * (left.Magnitude - step)
	end
	return nil
end

---------------------------------------------------------------- the wheel
local st_ = setmetatable({}, { __mode = "k" })
local function plan(v, s, to, half)
	local from = frameOf(v).Position
	s.to, s.at, s.i = to, os.clock(), 2
	local list = town() and streets(from, to) or nil
	if list then
		-- the last stretch, off the street, only if it is free
		if dist2(list[#list], to) > 8 then local a = list[#list] + V3(0, from.Y + 2.5, 0) if not ray(v, a, flat(to - a)) then list[#list + 1] = to end end
		if dist2(from, list[1]) < 9 then s.i = 2 else s.i = 1 end
		s.path = list
		return
	end
	s.path = { from, to }
	task.spawn(function()
		local path = PFS:CreatePath({ AgentRadius = half + 1.5, AgentHeight = 9, AgentCanJump = false, WaypointSpacing = 14 })
		local ok = pcall(function() path:ComputeAsync(from + V3(0, 1, 0), to) end)
		if ok and path.Status == Enum.PathStatus.Success and s.to == to then
			local out = {}
			for _, w in ipairs(path:GetWaypoints()) do out[#out + 1] = w.Position end
			s.path, s.i = out, 2
		end
	end)
end
local function wheel(v, man, now, dt)
	local s = st_[v]
	if not s then s = { stuck = 0 } st_[v] = s end
	local ch = v.Chassis
	local info = Drive.info(v)
	local put = input[v]
	if not put then put = { thr = 0, steer = 0, hand = true } input[v] = put end
	local function stop(mode, left) put.thr, put.steer, put.hand = 0, 0, true Bot.status[v] = { mode = mode or "wait", left = left or 0 } s.stuck = 0 end
	if not info then return stop() end
	local d = VData.any(v)
	local half = d and d.half or V3(4.6, 0, 10)
	local tracked = v:GetAttribute("Tracked") == true
	local f = frameOf(v)
	local pos = f.Position
	local speed = ch.AssemblyLinearVelocity:Dot(f.LookVector)
	local g = Bot.goal[v]
	local to = g and g.pos
	if g and g.follow then
		local r = g.follow.Parent and g.follow.Character and g.follow.Character:FindFirstChild("HumanoidRootPart")
		local h = r and r.Parent:FindFirstChildOfClass("Humanoid")
		if h and h.SeatPart and h.SeatPart:IsDescendantOf(v) then to = nil else to = r and r.Position end
	end
	-- something to shoot at: the front towards it, and stand still for the gunner
	local foe = s.foe
	if foe and now - foe.t < 3 and not (g and g.fight == false) and foe.hard then
		local l = f:PointToObjectSpace(foe.pos)
		local a = math.atan2(l.X, -l.Z)
		put.thr, put.hand = 0, true
		put.steer = tracked and math.abs(a) > 0.16 and math.clamp(a * 1.4, -1, 1) or 0
		if tracked and put.steer ~= 0 then put.hand = false end
		-- and back behind the corner while the gun is loading
		if tracked and foe.loading and math.abs(a) < 0.6 and now > (s.backAt or 0) and now - (s.hurt or 0) < 4 then
			local b = ray(v, pos + V3(0, 3, 0), -f.LookVector * (half.Z + 12))
			if not b then put.thr, put.hand = -0.7, false end
		end
		Bot.status[v] = { mode = "fight", left = to and dist2(pos, to) or 0 }
		s.stuck = 0
		return
	end
	if not to then return stop("wait") end
	local left = dist2(pos, to)
	if left < (g.stop or 14) then return stop("there", left) end
	if not s.path or not s.to or dist2(s.to, to) > 18 or now - (s.at or 0) > 14 then plan(v, s, to, half.X) end
	local wp = s.path[s.i]
	while wp and s.i < #s.path and dist2(pos, wp) < math.max(11, math.abs(speed) * 0.45) do s.i += 1 wp = s.path[s.i] end
	if not wp then s.path = nil return stop("wait", left) end
	-- backwards out of it
	if s.back and now < s.back then
		put.thr, put.steer, put.hand = -0.8, s.backSteer or 0, false
		Bot.status[v] = { mode = "stuck", left = left }
		return
	end
	local l = f:PointToObjectSpace(wp + V3(0, pos.Y, 0))
	local a = math.atan2(l.X, -l.Z) -- + = right
	-- the corner after this one: slow enough for it
	local nextp = s.path[s.i + 1]
	local bend = 0
	if nextp then local u, w = flat(wp - pos), flat(nextp - wp) if u.Magnitude > 1 and w.Magnitude > 1 then bend = math.acos(math.clamp(u.Unit:Dot(w.Unit), -1, 1)) end end
	local want = tracked and 34 or 46
	local near = dist2(pos, wp)
	if bend > 0.5 then want = math.min(want, 12 + near * 0.45) end
	if s.i == #s.path then want = math.min(want, 8 + left * 0.5) end
	local steer, thr = math.clamp(a * (tracked and 1.5 or 1.9), -1, 1), 1
	if tracked then if math.abs(a) > 0.85 then thr = 0 elseif math.abs(a) > 0.4 then want = math.min(want, 14) end
	elseif math.abs(a) > 1.2 then want = math.min(want, 12) end
	-- what stands in the way
	local v0 = math.abs(speed)
	local reach = half.Z + 7 + v0 * 0.8
	local hitC
	local free = { reach, reach, reach }
	for i, x in ipairs({ 0, -half.X - 0.4, half.X + 0.4 }) do
		local h = ray(v, f * V3(x, 3, -half.Z + 2), f.LookVector * reach)
		if h and h.Normal.Y < 0.6 then free[i] = h.Distance if not hitC or h.Distance < hitC.Distance then hitC = h end end
	end
	if hitC and hitC.Distance < reach - 1 then
		local gap = hitC.Distance - 2
		want = math.min(want, math.max(0, gap * 0.9))
		local car = hitC.Instance:FindFirstAncestorOfClass("Model")
		local other = car and hitC.Instance:FindFirstAncestor("Vehicles") and true
		if not other or now - (s.waitAt or now) > 3 then -- round it, to the side with more room
			local L = ray(v, f * V3(-half.X, 3, -half.Z), (f * CFrame.Angles(0, 0.6, 0)).LookVector * 26)
			local Rr = ray(v, f * V3(half.X, 3, -half.Z), (f * CFrame.Angles(0, -0.6, 0)).LookVector * 26)
			local dl, dr = L and L.Distance or 26, Rr and Rr.Distance or 26
			steer = math.clamp(steer + (dr > dl and 0.8 or -0.8), -1, 1)
			if want < 7 then want = 7 end
		end
		s.waitAt = s.waitAt or now
	else s.waitAt = nil end
	-- people of his own in front of it: he waits for them
	local mine = sideOf(man)
	local function inFront(r)
		local q = f:PointToObjectSpace(r.Position)
		return math.abs(q.X) < half.X + 1.2 and q.Z < -half.Z + 2 and q.Z > -half.Z - 8 - v0 * 0.9 and math.abs(q.Y) < 9
	end
	local stand = false
	for _, p in ipairs(Players:GetPlayers()) do local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") if r and p.Character:GetAttribute("InVehicle") == nil and (mine == nil or p:GetAttribute("WarSide") == mine) and inFront(r) then stand = true break end end
	if not stand and _G.TLN_SB then for m, o in pairs(_G.TLN_SB.of) do if not o.dead and o.sq.side == mine and not o.hum.SeatPart and m.Parent and inFront(o.root) then stand = true break end end end
	if stand then want = 0 end
	if speed > want + 3 then thr = speed > 6 and -0.6 or 0 elseif speed > want then thr = 0 elseif want < 20 then thr = math.min(thr, 0.55) end
	put.thr, put.steer, put.hand = thr, steer, want <= 0.1
	-- does it move at all?
	local trying = thr > 0.2 or (tracked and math.abs(steer) > 0.5)
	local turned = math.abs(ch.AssemblyAngularVelocity.Y)
	if trying and not stand and v0 < 1.6 and turned < 0.12 then s.stuck += dt else s.stuck = math.max(0, s.stuck - dt * 2) end
	if s.stuck > 1.8 then
		s.stuck = 0
		s.times = (s.times or 0) + 1
		s.back, s.backSteer = now + 1.3 + math.random() * 0.8, (math.random() < 0.5 and 1 or -1) * 0.9
		if s.times % 3 == 0 then s.path = nil end
	end
	Bot.status[v] = { mode = "drive", left = left }
end

---------------------------------------------------------------- the gun
local gun_ = setmetatable({}, { __mode = "k" }) -- seat's man -> what he is doing
local function foesOf(side)
	local out = {}
	local en = workspace:FindFirstChild("Enemies")
	for _, m in ipairs(en and en:GetChildren() or {}) do
		local h, r = m:FindFirstChildOfClass("Humanoid"), m:FindFirstChild("HumanoidRootPart")
		if h and r and h.Health > 0 and not m:GetAttribute("PlayDead") and m:GetAttribute("AIState") ~= "Dead" and (side == nil or m:GetAttribute("Side") ~= side) and not h.SeatPart then out[#out + 1] = { m = m, r = r, human = m:GetAttribute("Human") == true } end
	end
	if side then
		for _, p in ipairs(Players:GetPlayers()) do
			local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			local h = r and p.Character:FindFirstChildOfClass("Humanoid")
			if h and h.Health > 0 and p:GetAttribute("WarSide") ~= side and not h.SeatPart and (p.Character:GetAttribute("SpawnShieldUntil") or 0) <= workspace:GetServerTimeNow() and (tonumber(p.Character:GetAttribute("WarShield")) or 0) <= workspace:GetServerTimeNow()
				and (tonumber(p.Character:GetAttribute("SmokeUntil")) or 0) <= workspace:GetServerTimeNow() then out[#out + 1] = { m = p.Character, r = r, human = true, player = true } end
		end
	end
	return out
end
local function carsOf(side)
	local out, SB = {}, _G.TLN_SB
	if not side or not SB or not SB.sideOfCar then return out end
	for _, v in ipairs(workspace:FindFirstChild("Vehicles") and workspace.Vehicles:GetChildren() or {}) do
		if v:IsA("Model") and v:FindFirstChild("Chassis") and not v:GetAttribute("Wreck") and (v:GetAttribute("WarHP") or 0) > 0 and SB.crewed(v) then
			local s = SB.sideOfCar(v)
			if s and s ~= side then out[#out + 1] = v end
		end
	end
	return out
end
-- people who have only just come in are left alone by the vehicles: nobody is shelled at his own start
local function atHome(e)
	local map = workspace:FindFirstChild("WarMap")
	local b = map and map:FindFirstChild("Base" .. tostring(e.player and Players:GetPlayerFromCharacter(e.m):GetAttribute("WarSide") or e.m:GetAttribute("Side")))
	return b ~= nil and dist2(b.Position, e.r.Position) < 46
end
-- which gun for which target: a list of { gun index, load } from best to worst
local function choose(list, t)
	local best, bs
	for i, id in ipairs(list) do
		local q = Guns[id]
		local k = q.kind or "bullet"
		local s, l = nil, 1
		if t.car then
			if t.air then s = k == "bullet" and 3 or k == "cannon" and not q.rocket and 4 or nil
			elseif t.hard then s = k == "shell" and 6 or k == "missile" and 5 or k == "cannon" and 2 or (q.hurt == "hmg" and 0.5) or nil
			else s = k == "cannon" and 6 or k == "shell" and 5 or q.hurt == "hmg" and 4 or k == "bullet" and 2 or k == "missile" and 1 or nil end
		else
			l = 2
			s = k == "bullet" and (t.d < 190 and 5 or 3) or k == "cannon" and 4 or k == "shell" and ((t.crowd or 1) >= 3 or t.d > 150) and 6 or nil
			if k == "missile" then s = nil end
		end
		if s and t.d > (q.range or 600) * 0.9 then s = nil end
		if s and (not bs or s > bs) then best, bs = { i, (q.ammo and q.ammo[l]) and l or 1, id }, s end
	end
	return best
end
local function gunner(v, name, info, man, now, dt)
	local G = _G.TLN_MountedGun
	local s = gun_[man]
	if not s or s.v ~= v or s.name ~= name then s = { v = v, name = name, off = Vector2.zero } gun_[man] = s end
	local side = sideOf(man)
	local d = VData.any(v)
	local md
	for _, q in ipairs(d and d.mounts or {}) do if q[1] == name then md = q end end
	local f = frameOf(v)
	local eye = f * (md and md.eye or V3(0, 9, 0))
	local soldier = _G.TLN_SB and _G.TLN_SB.of[man]
	-- whom
	if now > (s.lookAt or 0) then
		s.lookAt = now + 0.3 + math.random() * 0.1
		local best, bs
		local function open(at, model)
			local h = ray(v, eye, (at - eye) * 0.985)
			return not h or h.Instance:IsDescendantOf(model)
		end
		for _, c in ipairs(carsOf(side)) do
			local at = c.Chassis.Position + V3(0, 2.4, 0)
			local dd = (at - eye).Magnitude
			local t = { car = c, hard = (function() local q = VData.of(c) return q ~= nil and (q.class:find("TANK") ~= nil or q.name:find("BMPT") ~= nil) end)(), air = VData.air(c) ~= nil, d = dd, at = at, v = c.Chassis.AssemblyLinearVelocity, model = c }
			if dd < 400 then
				t.gun = choose(info.guns, t)
				local sc = dd * (t.hard and 0.45 or 0.65) - (s.t and s.t.car == c and 60 or 0)
				if t.gun and (not bs or sc < bs) and (open(at, c) or open(at + V3(0, 4, 0), c)) then best, bs = t, sc end
			end
		end
		local list = foesOf(side)
		for _, e in ipairs(list) do
			local at = e.r.Position + V3(0, 0.4, 0)
			local dd = (at - eye).Magnitude
			if dd < (e.human and 230 or 170) and dd > 5 and not (e.human and atHome(e)) then
				local sc = dd * (e.human and 1 or 0.8) - (s.t and s.t.model == e.m and 25 or 0)
				if (not bs or sc < bs) and open(at, e.m) then
					local n = 0
					for _, o in ipairs(list) do if (o.r.Position - e.r.Position).Magnitude < 10 then n += 1 end end
					local t = { model = e.m, human = e.human, player = e.player, d = dd, at = at, v = e.r.AssemblyLinearVelocity, crowd = n, root = e.r }
					t.gun = choose(info.guns, t)
					if t.gun then best, bs = t, sc end
				end
			end
		end
		if best then
			if not s.t or s.t.model ~= best.model then s.since = now s.off = Vector2.new((math.random() - 0.5) * 5, (math.random() - 0.5) * 1.6) end
			s.t, s.seen = best, now
			local w = st_[v]
			if w and best.car then w.foe = { t = now, pos = best.car.Chassis.Position, hard = best.hard or best.d < 120, loading = w.foe and w.foe.loading } end
		elseif s.t and now - (s.seen or 0) > 2.2 then s.t = nil end
	end
	local t = s.t
	local yaw, pitch = G.now(v, name)
	if not yaw then return end
	local quick = (md and md.traverse or Guns[info.gun].traverse or 60) * 0.85
	local function turn(ty, tp, k)
		local dy = (ty - yaw + 180) % 360 - 180
		local st = quick * (k or 1) * dt
		yaw += math.clamp(dy, -st, st)
		pitch += math.clamp(tp - pitch, -st * 0.7, st * 0.7)
		G.aim(v, name, yaw, pitch)
		return math.abs(dy), math.abs(tp - pitch)
	end
	if not t or not t.model.Parent then
		if s.firing then s.firing = false G.fire(v, name, false) end
		-- nobody there: the barrel goes slowly from side to side, where the others are expected
		if now > (s.idleAt or 0) then s.idleAt = now + 2.5 + math.random() * 3 s.idle = (math.random() - 0.5) * 110 end
		turn(s.idle or 0, 0, 0.3)
		return
	end
	if soldier then soldier.target = nil end
	local pk = t.gun
	if v:GetAttribute("Pick_" .. name) ~= pk[1] then G.pick(v, name, pk[1]) end
	if G.load and Guns[pk[3]].ammo and v:GetAttribute("Load_" .. name) ~= pk[2] and now > (s.loadAt or 0) then s.loadAt = now + 8 G.load(v, name, pk[2]) end
	local q = Guns[pk[3]]
	-- where it will be when the round gets there
	local at = t.car and t.car.Chassis.Position + V3(0, 2.2, 0) or t.root.Position + V3(0, q.splash and q.kind == "shell" and -1.6 or 0.3, 0)
	local vel = t.car and t.car.Chassis.AssemblyLinearVelocity or t.root.AssemblyLinearVelocity
	if q.speed and q.kind ~= "missile" then
		local fly = (at - eye).Magnitude / q.speed
		at += vel * fly + V3(0, 0.5 * Guns.DROP * fly * fly, 0)
	end
	local ty, tp = G.aimAt(v, name, at)
	if not ty then return end
	-- the longer he looks at it, the better; the first round is seldom the best one
	local on = now - (s.since or now)
	local k = 1 / (1 + on * (q.kind and 0.9 or 0.6)) * (soldier and now < (soldier.pressed or 0) and 1.5 or 1)
	local ey, ep = turn(ty + s.off.X * k, tp + s.off.Y * k)
	local calm = q.kind == "shell" and 1.3 or q.kind == "cannon" and 1 or q.kind == "missile" and 2 or 0.8
	local tight = q.kind == "shell" and 0.35 or q.kind == "missile" and 1.5 or 2
	local ready = on > calm and ey < tight + 0.05 and ep < tight and now - (s.seen or 0) < 0.6
	if ready and q.splash and q.kind ~= "missile" and t.d < (q.splash.r or 8) + 8 then ready = false end -- not in front of his own nose
	if ready and side and _G.TLN_SB then -- nobody of his own in the way
		local cf = CFrame.lookAt(eye, at)
		for m, o in pairs(_G.TLN_SB.of) do if not o.dead and o.sq.side == side and not o.hum.SeatPart and m.Parent then local l = cf:PointToObjectSpace(o.root.Position) if l.Z < -4 and -l.Z < t.d - 4 and math.abs(l.X) < 2.4 and math.abs(l.Y) < 3.4 then ready = false break end end end
		for _, p in ipairs(Players:GetPlayers()) do local r = p:GetAttribute("WarSide") == side and p.Character and p.Character:FindFirstChild("HumanoidRootPart") if ready and r then local l = cf:PointToObjectSpace(r.Position) if l.Z < -4 and -l.Z < t.d - 4 and math.abs(l.X) < 2.4 and math.abs(l.Y) < 3.4 then ready = false end end end
	end
	local w = st_[v]
	if w and w.foe then w.foe.loading = q.mag ~= nil and not G.ready(v, name) end
	if q.mag then -- one round, then loading
		if ready and G.ready(v, name) then
			G.fire(v, name, true)
			s.firing = true
			s.off = Vector2.new((math.random() - 0.5) * 2.2, (math.random() - 0.5) * 0.7)
			s.since = now - 1
		elseif s.firing then s.firing = false G.fire(v, name, false) end
	else -- bursts
		if ready and now > (s.restUntil or 0) then
			if not s.firing then s.firing = true s.burstUntil = now + 0.7 + math.random() * (q.kind == "cannon" and 1.2 or 0.9) G.fire(v, name, true) end
		end
		if s.firing and (not ready and now - (s.seen or 0) > 0.6 or now > (s.burstUntil or 0)) then
			s.firing = false
			G.fire(v, name, false)
			s.restUntil = now + 0.45 + math.random() * 0.7
			s.off = Vector2.new((math.random() - 0.5) * 3, (math.random() - 0.5) * 1)
		end
	end
end

---------------------------------------------------------------- ten times a second
function Bot.works(seat) -- does the man in this seat have something better to do than look out of the window?
	local m = seat.Parent and seat.Parent.Parent
	if seat.Name == "DriveSeat" then return true end
	for _, i in pairs(_G.TLN_MountedGun and m and _G.TLN_MountedGun.mounts(m) or {}) do if i.seat == seat then return true end end
	return false
end
task.spawn(function()
	local last = os.clock()
	local said = false
	while true do
		task.wait(0.07)
		local now = os.clock()
		local dt = math.min(now - last, 0.2)
		last = now
		local ok, err = pcall(function()
			for _, v in ipairs(workspace:FindFirstChild("Vehicles") and workspace.Vehicles:GetChildren() or {}) do
				local seats, ch = v:FindFirstChild("Seats"), v:FindFirstChild("Chassis")
				if not seats or not ch or v:GetAttribute("Wreck") then input[v] = nil continue end
				local dman = npcIn(seats:FindFirstChild("DriveSeat"))
				if dman then
					local s = st_[v]
					local hp = v:GetAttribute("WarHP")
					if s then if hp and s.hp and hp < s.hp then s.hurt = now end s.hp = hp end
					wheel(v, dman, now, dt)
					local put = input[v]
					if ch.Anchored and put and (put.thr ~= 0 or put.steer ~= 0) then ch.Anchored = false pcall(function() ch:SetNetworkOwner(nil) end) end
				elseif input[v] then input[v] = nil end
				if _G.TLN_MountedGun then
					for name, info in pairs(_G.TLN_MountedGun.mounts(v)) do
						local gman = npcIn(info.seat)
						if not gman and dman and not info.seat.Occupant and info.alt then -- alone in there: he does both
							local alone = true
							for _, x in ipairs(seats:GetChildren()) do if x ~= info.alt and (x:IsA("Seat") or x:IsA("VehicleSeat")) and x.Occupant and VData.isCrew(VData.of(v), x.Name) then alone = false end end
							if alone then gman = dman end
						end
						if gman then gunner(v, name, info, gman, now, dt) end
					end
				end
			end
		end)
		if not ok and not said then said = true warn("[VehicleBot] " .. tostring(err)) end
	end
end)
return Bot
