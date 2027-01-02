--!nocheck
-- WarMind (ServerStorage, Jan 1 2027): the officer nobody sees. One for both sides of a WAR battle; WarService asks it instead of sending every group to
-- the nearest place.
--   * who comes next: the classes a side is missing (SoldierRoles), one Crewman and one Command at most; new people join a squad that lost some
--   * where each squad goes: takes what is weakly held, holds what is attacked, sends a second squad to a hard place, pulls a beaten squad back
--   * the Crewman calls a vehicle, drives it where the squads are going, brings it home when it is badly hit
--   * the Command calls the guns on people his side has SEEN standing together, and the gunship on a tank
--   local M = WarMind(ctx)   M.wave(side)   M.tick(dt)   M.send(entry)   M.taken(side, class)   M.reset()
local Players, SS, RS = game:GetService("Players"), game:GetService("ServerStorage"), game:GetService("ReplicatedStorage")
local Modules = RS:WaitForChild("HorrorGame"):WaitForChild("Modules")
local War = require(Modules:WaitForChild("WarConfig"))
local Roles = require(SS:WaitForChild("SoldierRoles"))
local VData = require(Modules:WaitForChild("VehicleData"))
local Bot = require(SS:WaitForChild("VehicleBot"))
local V3 = Vector3.new
local function flat(v) return V3(v.X, 0, v.Z) end
local function dist2(a, b) return flat(a - b).Magnitude end

return function(ctx)
	local SB = ctx.SB
	local M = {}
	local S = { {}, {} } -- of each side: crew = { at, next, v, man }, cmd = { guns, air }
	local function now() return os.clock() end
	function M.reset()
		for i = 1, 2 do S[i] = { callAt = now() + 22 + i * 3 + math.random() * 8, guns = now() + 60 + math.random() * 25, air = now() + 110 + math.random() * 40, turn = 0 } end
	end
	M.reset()
	SB.tools = ctx.tools
	SB.mark = function(side, model)
		for _, q in ipairs(Players:GetPlayers()) do if q:GetAttribute("WarSide") == side then ctx.fx:FireClient(q, "spot", { model }, War.markTime(1)) end end
	end

	local function squads(side) local t = {} for _, e in ipairs(ctx.squads()) do if e.side == side and e.sq.alive then t[#t + 1] = e end end return t end
	local function count(side) -- what this side has, players and soldiers
		local have, men = {}, 0
		for _, e in ipairs(squads(side)) do for _, s in ipairs(e.sq.men) do if not s.dead then men += 1 have[s.roleId or "Assault"] = (have[s.roleId or "Assault"] or 0) + 1 end end end
		local swarm = ctx.battle() and ctx.battle().kind == "swarm" -- there the soldiers keep a crewman of their own: one vehicle at a time, whoever else drives
		for _, p in ipairs(Players:GetPlayers()) do if p:GetAttribute("WarSide") == side and not (swarm and p:GetAttribute("WarClass") == "Crewman") then local c = p:GetAttribute("WarClass") or "Assault" have[c] = (have[c] or 0) + 1 end end
		return have, men
	end
	-- where a beaten squad goes: the nearest place that is ours, else the start
	local function home(side, from)
		local best, bd = ctx.entry(side).Position, nil
		bd = dist2(best, from)
		for _, pt in ipairs(ctx.points()) do if pt.owner == side and not pt.contested then local d = dist2(pt.part.Position, from) if d < bd then best, bd = pt.part.Position, d end end end
		return best
	end
	local function known(side, pos, r) -- how many of the others his people have seen near a place
		local n, seen = 0, {}
		for _, e in ipairs(squads(side)) do
			for m, k in pairs(e.sq.known) do
				if not seen[m] and m.Parent and now() - k.t < 12 and dist2(k.pos, pos) < r then
					local h = m:FindFirstChildOfClass("Humanoid")
					if h and h.Health > 0 then seen[m] = true n += 1 end
				end
			end
		end
		return n
	end

	---------------------------------------------------------------- orders for a squad
	-- how far behind a side is: 0 = not at all .. 1 = badly (its crewman gets the next vehicle sooner)
	local function behind(side)
		local a, b, n = 0, 0, #ctx.points()
		for _, pt in ipairs(ctx.points()) do if pt.owner == side then a += 1 elseif pt.owner ~= 0 then b += 1 end end
		return n > 1 and math.clamp((b - a) / n, 0, 1) or 0
	end
	local function choose(e)
		local list = ctx.points()
		if #list == 0 then return nil end
		if #list == 1 then return list[1], list[1].owner == e.side and "defend" or "attack" end
		local side, c = e.side, e.sq.centre
		local own = 0
		for _, pt in ipairs(list) do if pt.owner == side then own += 1 end end
		local best, bs
		for _, pt in ipairs(list) do
			local p = pt.part.Position
			local with = 0
			for _, o in ipairs(squads(side)) do if o ~= e and o.point == pt and not o.crew then with += o.sq.aliveN end end
			local foes = known(side, p, 48)
			local s = dist2(p, c) * 0.4 + with * 16 - (e.point == pt and 32 or 0)
			if pt.owner == side then
				-- ours: worth a walk only when somebody wants it, or when we have enough to keep
				s += pt.contested and -70 or foes > 0 and -20 or own >= 2 and with == 0 and 40 or 130
			else
				s += (foes >= 3 and with == 0 and 35 or 0) + (foes >= 3 and with > 0 and -45 or 0) -- a hard place: not alone, but gladly as the second squad
				if pt.contested then s -= 45 end
				if own == 0 then s -= with * 34 end -- they have everything: all of us to one place
			end
			if not bs or s < bs then best, bs = pt, s end
		end
		return best, best.owner == side and "defend" or "attack"
	end
	function M.send(e, calm)
		if e.crew or not e.sq.alive then return end
		e.sq.rally = home(e.side, e.sq.centre)
		if e.sq.order and e.sq.order.by ~= false then return end
		if (e.sq.retreat or 0) > now() then return end
		local pt, task_ = choose(e)
		if not pt then return end
		local p = pt.part.Position
		if calm and e.point == pt and e.sq.task == task_ and e.sq.goalPos == p then return end -- he knows already
		e.point = pt
		e.sq.task = task_
		e.sq:advance(p, task_ == "defend" and 13 or 10)
	end

	---------------------------------------------------------------- new people
	function M.wave(side)
		local B = ctx.battle()
		local have, men = count(side)
		local want = B.size[side] - ctx.onSide(side) - men
		if want < 1 then return end
		local n = math.min(4, want)
		local roles = Roles.next(have, n)
		local used = {}
		local function shield(s) if s then s.m:SetAttribute("WarShield", workspace:GetServerTimeNow() + 2.5) end end
		-- the crewman is on his own: he has a vehicle to look after
		for i = #roles, 1, -1 do
			if roles[i] == "Crewman" then
				table.remove(roles, i)
				local sq = SB.squad({ army = ctx.armyFor(side), at = { ctx.freeSpot(side, used, true) + V3(0, 0.5, 0) }, stance = "hostile", leash = 46, offset = math.random(0, 17), side = side, march = 16, skill = 1, roles = { "Crewman" }, onMan = function(s) ctx.onKill(s.m, side) end })
				local e = { sq = sq, side = side, crew = true }
				table.insert(ctx.squads(), e)
				shield(sq.men[1])
				sq.task = "defend"
				sq:advance(ctx.entry(side).Position, 6)
			end
		end
		-- a squad that lost some gets them first
		for _, e in ipairs(squads(side)) do
			while #roles > 0 and not e.crew and e.sq.aliveN < 4 do
				local s = e.sq:add(ctx.freeSpot(side, used, true) + V3(0, 0.5, 0), table.remove(roles, 1))
				shield(s)
				if not s then break end
				if e.sq.retreat and e.sq.aliveN >= 3 then e.sq.retreat = nil if e.sq.order and e.sq.order.by == false then e.sq.order = nil end end
			end
			if #roles > 0 and not e.crew then M.send(e) end
		end
		if #roles == 0 then return end
		local at = {}
		for i = 1, #roles do at[i] = ctx.freeSpot(side, used, true) + V3(0, 0.5, 0) end
		local sq = SB.squad({ army = ctx.armyFor(side), at = at, stance = "hostile", leash = 46, offset = math.random(0, 17), side = side, march = 17, skill = 1, roles = roles, onMan = function(s) ctx.onKill(s.m, side) end })
		local e = { sq = sq, side = side }
		table.insert(ctx.squads(), e)
		for _, s in ipairs(sq.men) do shield(s) end
		M.send(e)
	end

	---------------------------------------------------------------- the crewman
	local function alive(v) return v and v.Parent and not v:GetAttribute("Wreck") and (v:GetAttribute("WarHP") or 0) > 0 end
	local function crew(e, st)
		local man = e.sq.men[1]
		if not man or man.dead then return end
		local side = e.side
		if not alive(st.v) then
			if st.v then st.v = nil st.callAt = math.min(math.max(st.callAt, now() + 75), now() + 150 - behind(side) * 110) end
			if now() < st.callAt or man.target then return end
			-- which one: light first, the heavy one later in the battle; a side without armour has its truck
			local light = War.light(e.sq.army)
			st.turn += 1
			local id = light and "humvee" or ({ "ifv", "tank", ctx.battle().kind == "swarm" and "ifv" or "carrier", "heavy" })[(st.turn - 1) % 4 + 1]
			local look = ctx.points()[1] and ctx.points()[1].part.Position or man.root.Position + man.root.CFrame.LookVector * 20
			local why = ctx.tools[id](man:who(), look, man.root)
			if why then
				st.turn -= 1
				st.callAt = now() + 5
				local p = Bot.onRoad(man.root.Position) -- no room here: out onto the street
				if p then man.home = V3(p.X + math.random(-8, 8), man.root.Position.Y - 3, p.Z + math.random(-5, 5)) end
				return
			end
			st.v = ctx.tools._rides[man:who()]
			st.callAt = now() + (id == "heavy" and 220 or id == "tank" and 190 or id == "ifv" and 130 or 90)
			return
		end
		local v = st.v
		local ch = v:FindFirstChild("Chassis")
		if not ch then return end
		if not man.hum.SeatPart then
			local seat = v.Seats:FindFirstChild("DriveSeat")
			if seat and seat.Occupant and Players:GetPlayerFromCharacter(seat.Occupant.Parent) then -- somebody else drives it: he takes the gun
				local g = v.Seats:FindFirstChild("Gunner")
				seat = g and not g.Occupant and g or nil
			end
			if seat and not seat.Occupant then if not man.post then man.post = { seat = seat, v = v } end
			elseif not seat then st.v = nil st.callAt = now() + 120 end
			return
		end
		-- where to
		local hp, max = v:GetAttribute("WarHP"), v:GetAttribute("WarMaxHP") or 1
		local base = ctx.entry(side).Position
		local thrown = v:GetAttribute("Mod_TrackL") == 0 or v:GetAttribute("Mod_TrackR") == 0 or v:GetAttribute("Fire")
		if thrown or (hp < max * 0.3 and ch.AssemblyLinearVelocity.Magnitude < 2 and dist2(ch.Position, base) < 60) then
			Bot.goal[v] = nil
			if _G.TLN_CrewRepair and now() > (st.fixAt or 0) then st.fixAt = now() + 2 pcall(_G.TLN_CrewRepair, v, man:who(), true) end
		end
		if st.home then
			if dist2(ch.Position, base) < 60 and ch.AssemblyLinearVelocity.Magnitude < 3 then
				v:SetAttribute("WarHP", math.min(max, hp + max * 0.02))
				if hp > max * 0.8 then st.home = nil end
			end
		elseif hp < max * 0.33 then st.home = true end
		if thrown then return end
		if st.home then Bot.goal[v] = { pos = base, stop = 26, fight = false } return end
		-- with the squad that attacks; else to the place somebody wants from us
		local best, bs
		for _, pt in ipairs(ctx.points()) do
			local s = (pt.contested and -60 or 0) + (pt.owner ~= side and -20 or 0) + dist2(pt.part.Position, ch.Position) * 0.2
			for _, o in ipairs(squads(side)) do if o.point == pt and not o.crew then s -= o.sq.aliveN * 9 end end
			if st.pt == pt then s -= 25 end
			if not bs or s < bs then best, bs = pt, s end
		end
		if best then
			st.pt = best
			local p = best.part.Position
			local road = Bot.onRoad(p) or p
			-- it stays back from the place, on our side of it, and lets the gun do the walking
			local way = flat(base - road)
			local stay = V3(road.X, p.Y, road.Z)
			if way.Magnitude > 50 then
				local q = Bot.onRoad(road + way.Unit * 42)
				if q and dist2(q, road) > 15 then stay = V3(q.X, p.Y, q.Z) end
			end
			Bot.goal[v] = { pos = stay, stop = 15 }
		end
	end

	---------------------------------------------------------------- the command
	local function command(side, st)
		if ctx.battle().kind == "swarm" then return end -- he calls nothing tonight, he fights
		local man
		for _, e in ipairs(squads(side)) do for _, s in ipairs(e.sq.men) do if not s.dead and s.roleId == "Command" then man = s end end end
		if not man or (man.target and dist2(man.target:GetPivot().Position, man.root.Position) < 30) then return end
		local t = now()
		if t > st.guns then
			-- three of them together, seen just now, and nobody of ours near
			local spots = {}
			for _, e in ipairs(squads(side)) do for m, k in pairs(e.sq.known) do if t - k.t < 5 and m.Parent then spots[#spots + 1] = k.pos end end end
			local best, bn = nil, 2
			if ctx.battle().kind == "swarm" then -- on the dead where they stand thick
				bn = 5
				local en = workspace:FindFirstChild("Enemies")
				for _, m in ipairs(en and en:GetChildren() or {}) do local r = m:GetAttribute("Horde") == true and m.PrimaryPart if r and (r.Position - man.root.Position).Magnitude > 50 then spots[#spots + 1] = r.Position end end
			end
			for _, a in ipairs(spots) do
				local n, sum = 0, Vector3.zero
				for _, b in ipairs(spots) do if dist2(a, b) < 22 then n += 1 sum += b end end
				if n > bn then
					local c = sum / n
					local safe = true
					for _, r in ipairs(ctx.people(side)) do if dist2(r.Position, c) < 42 then safe = false break end end
					if safe then best, bn = c, n end
				end
			end
			if best and (best - man.root.Position).Magnitude < 420 then
				st.guns = t + War.CLASSES.Command.acts[1].cd * 1.25
				man:act("Talk Gesture", 0.2)
				man:say("Battery, fire mission!", true)
				ctx.tools.artillery(man:who(), ctx.floor(best), man.root)
				return
			end
		end
		if t > st.air and not ctx.battle().noAir then
			for _, e in ipairs(squads(side)) do
				local k = e.sq.tank
				if k and k.hard and t - k.t < 3 and alive(k.v) and k.v.Chassis.AssemblyLinearVelocity.Magnitude < 8 then
					local safe = true
					for _, r in ipairs(ctx.people(side)) do if dist2(r.Position, k.pos) < 34 then safe = false break end end
					if safe then
						st.air = t + War.CLASSES.Command.acts[2].cd * 1.3
						man:act("Talk Gesture", 0.2)
						man:say("Air support, on that tank!", true)
						ctx.tools.strike(man:who(), ctx.floor(k.pos), man.root)
						return
					end
				end
			end
		end
	end

	---------------------------------------------------------------- twice a second
	local acc = { send = 0, crew = 0, cmd = 0 }
	local was = {}
	function M.tick(dt)
		acc.send += dt acc.crew += dt acc.cmd += dt
		-- a place is being taken: whoever can answers now
		for _, pt in ipairs(ctx.points()) do
			local k = (pt.contested and "c" or "") .. tostring(pt.owner)
			if was[pt.key] ~= k then was[pt.key] = k acc.send = 9 end
		end
		if acc.send >= 4 then
			acc.send = 0
			for side = 1, 2 do
				local list = squads(side)
				-- the last man of a squad goes to the others
				for _, e in ipairs(list) do
					if not e.crew and e.sq.alive and e.sq.aliveN == 1 and not (e.sq.order and e.sq.order.by ~= false) then
						local best, bd
						for _, o in ipairs(list) do if o ~= e and not o.crew and o.sq.alive and o.sq.aliveN < 5 then local d = dist2(o.sq.centre, e.sq.centre) if d < 130 and (not bd or d < bd) then best, bd = o, d end end end
						if best then best.sq:merge(e.sq) end
					end
				end
				for _, e in ipairs(squads(side)) do M.send(e, true) end
			end
		end
		if acc.crew >= 1 then
			acc.crew = 0
			for side = 1, 2 do for _, e in ipairs(squads(side)) do if e.crew then local ok, err = pcall(crew, e, S[side]) if not ok and not M.said then M.said = true warn("[WarMind] crew: " .. tostring(err)) end end end end
		end
		if acc.cmd >= 3 then
			acc.cmd = 0
			for side = 1, 2 do local ok, err = pcall(command, side, S[side]) if not ok and not M.saidC then M.saidC = true warn("[WarMind] command: " .. tostring(err)) end end
		end
	end
	return M
end

-- (swarm 1) Jan 2 2027

-- (swarm 2) Jan 2 2027
