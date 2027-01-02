--!nocheck
-- SoldierMind (ServerStorage, Jan 1 2027): what soldiers think. SoldierBrain is the body (walking, hands, shooting, cover), this is the head.
--   A man:   he knows where a round came from and answers at once; every class fights its own way (SoldierRoles); badly hurt he gets out of sight and calls
--            for the medic; the medic goes to whoever is hurt (players too); the heavy brings the launcher to a tank, everybody else hides from it;
--            the engineer builds and repairs; the recon marks for his side.
--   A squad: shares what each of them has seen; half of it moves while the other half keeps them busy; storms a place when it is strong enough, with a
--            grenade first; falls back when too few are left and waits for the next ones.
--   Orders:  the [V] wheel (RoleData.SHOUTS). Everybody drops what he does and answers in the same moment.
-- SB.tools = what the classes can do (ClassActions; WarService and RosterService set it), SB.mark(side, model) = show somebody to a side.
local Players, RS, SS = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
return function(SB, H)
	local Soldier, Squad, SAY = SB.Soldier, SB.Squad, SB.SAY
	local pick, flat, dist2, aimAt, seeThrough, Nav, NpcGun, rootOf, folder = H.pick, H.flat, H.dist2, H.aimAt, H.seeThrough, H.Nav, H.NpcGun, H.rootOf, H.folder
	local VData = require(H.Modules:WaitForChild("VehicleData"))
	local As = require(SS:WaitForChild("NpcAs"))
	local V3 = Vector3.new
	for k, v in pairs({
		tank = { "Tank! Get behind something!", "Armour on the street!", "Tank! Heavy, up front!" }, tube = { "Launcher! Clear behind me!", "I have a shot on it!", "Stand clear, firing!" }, shot = { "Take that!", "Shell gone!" }, empty = { "No shells left.", "The tube is empty." },
		move = { "Moving! Cover me!", "Go, go! We have you!", "Our turn. Move up!" }, storm = { "All of us, now! Go!", "Into it! Go, go!", "We take it now!" }, broke = { "Too many! Back!", "We can't hold this. Back!" },
		medic = { "Medic!", "I need a medic!", "I'm bleeding here!" }, coming = { "On my way!", "Hold on, I'm coming." }, patched = { "You're good. Up.", "That holds. Go." }, build = { "Wall going up.", "This will stop a few." }, fix = { "I'll get it running.", "Two minutes with the hammer." },
		attack = { "We take it.", "Going in.", "Understood. Forward!" }, defend = { "Nobody gets in here.", "We hold it." }, spread = { "Spreading out.", "More room. Got it." }, close = { "Closing up.", "Together again." },
		suppress = { "Covering fire!", "Heads down over there!" }, smoke = { "Smoke out!", "Smoke! Don't wait for it to clear." }, no = { "Can't do that from here.", "No way to do that." }, nosmoke = { "No smoke left." }, nonade = { "Not from here. Too close." },
		regroup = { "To you!", "Closing in on you." }, gun = { "I'm on the gun.", "Gun is mine." }, drive = { "I'll drive.", "Hold on to something." }, behind = { "Behind us!", "Contact, behind!" }, left = { "Contact, left!" }, right = { "Contact, right!" }, front = { "Contact, front!" }, sniper = { "Sniper! Heads down!" },
	}) do SAY[k] = v end

	function Soldier:who() -- he, where a player is asked for
		if not self.as then self.as = As.new({ name = self.name, side = self.sq.side, army = self.sq.army, class = self.roleId, model = self.m }) end
		return self.as
	end

	---------------------------------------------------------------- vehicles of the others
	function SB.carOf(char) -- the vehicle somebody sits in
		local h = char and char:FindFirstChildOfClass("Humanoid")
		local v = h and h.SeatPart
		local f = workspace:FindFirstChild("Vehicles")
		if not v or not f or not v:IsDescendantOf(f) then return nil end
		while v.Parent ~= f do v = v.Parent end
		return v, h.SeatPart
	end
	function SB.steel(char) -- he sits behind armour: a rifle does nothing to him
		local v, seat = SB.carOf(char)
		local d = v and VData.of(v)
		return d ~= nil and d ~= false and seat:GetAttribute("Closed") == true and seat:GetAttribute("Out") ~= true
	end
	function SB.sideOfCar(v) -- whose is it? the one who called it, else whoever sits in it
		local s = v:GetAttribute("WarSide")
		if s then return s end
		for _, x in ipairs(v:FindFirstChild("Seats") and v.Seats:GetChildren() or {}) do
			local h = (x:IsA("Seat") or x:IsA("VehicleSeat")) and x.Occupant
			local p = h and Players:GetPlayerFromCharacter(h.Parent)
			if h then return p and p:GetAttribute("WarSide") or h.Parent:GetAttribute("Side") end
		end
		return nil
	end
	function SB.crewed(v)
		for _, x in ipairs(v:FindFirstChild("Seats") and v.Seats:GetChildren() or {}) do if (x:IsA("Seat") or x:IsA("VehicleSeat")) and x.Occupant then return true end end
		return false
	end
	function SB.centre(v) local ch = v:FindFirstChild("Chassis") return (ch and ch.Position or v:GetPivot().Position) + V3(0, 2.6, 0) end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	-- does he see that vehicle from there? (bodies do not count)
	local function seesCar(s, v, from)
		local ex = seeThrough(s.sq)
		for _, n in ipairs({ "Enemies", "Allies", "WarFx" }) do local f = workspace:FindFirstChild(n) if f then ex[#ex + 1] = f end end
		for _, p in ipairs(Players:GetPlayers()) do if p.Character then ex[#ex + 1] = p.Character end end
		rp.FilterDescendantsInstances = ex
		local to = SB.centre(v)
		for _, up in ipairs({ 0, 3 }) do
			local hit = workspace:Raycast(from, to + V3(0, up, 0) - from, rp)
			if not hit or hit.Instance:IsDescendantOf(v) then return true end
		end
		return false
	end
	-- the squad's own eye on armour: the nearest enemy vehicle one of them can see
	function Squad:armour(now)
		if not self.side then return end
		local best, bd
		for _, v in ipairs(workspace:FindFirstChild("Vehicles") and workspace.Vehicles:GetChildren() or {}) do
			if v:IsA("Model") and not v:GetAttribute("Wreck") and (v:GetAttribute("WarHP") or 0) > 0 and v:FindFirstChild("Chassis") then
				local s = SB.sideOfCar(v)
				if s and s ~= self.side and SB.crewed(v) then
					local d = dist2(v.Chassis.Position, self.centre)
					if d < 260 and (self.carWish == v or not bd or d < bd) and not (best and best == self.carWish) then
						for _, m in ipairs(self.men) do if not m.dead and not m.hum.SeatPart and seesCar(m, v, m.head.Position) then best, bd = v, d break end end
					end
				end
			end
		end
		if best then
			local new = not self.tank or self.tank.v ~= best or now - self.tank.t > 12
			self.tank = { v = best, t = now, pos = best.Chassis.Position, hard = VData.of(best) ~= nil }
			if new and self.tank.hard then local L = self:nearestTo(self.tank.pos) if L then L:say(pick(SAY.tank), true) end end
		elseif self.tank and (now - self.tank.t > 9 or not self.tank.v.Parent or self.tank.v:GetAttribute("Wreck")) then self.tank = nil end
	end

	---------------------------------------------------------------- hit
	local WHERE = { { 45, "front" }, { 135, "side" } }
	function Soldier:struck(now)
		self.pressed = now + 1
		local from = self.m:GetAttribute("LastHitFrom")
		local dx, dz = self.m:GetAttribute("LastHitDirX"), self.m:GetAttribute("LastHitDirZ")
		local p = self.root.Position
		if typeof(from) ~= "Vector3" and dx and dz and (dx ~= 0 or dz ~= 0) then from = p - V3(dx, 0, dz).Unit * 45 end
		self.m:SetAttribute("LastHitFrom", nil)
		if typeof(from) ~= "Vector3" or self.sq.stance ~= "hostile" then return end
		-- it did not come from the one he is fighting: he turns round now, not in a second
		if not self.target or dist2(from, self.target:GetPivot().Position) > 25 then
			self.sq.contact = { pos = from, t = now }
			self.lastSeen, self.lookAt = from, 0
			self.seenAt = math.max(self.seenAt or 0, now - 1)
			if now - (self.sq.calledAt or 0) > 5 then
				self.sq.calledAt = now
				local l = self.root.CFrame:PointToObjectSpace(from)
				self:say(pick(dist2(from, p) > 130 and SAY.sniper or math.abs(l.X) > math.abs(l.Z) and (l.X > 0 and SAY.right or SAY.left) or l.Z > 0 and SAY.behind or SAY.front), true)
			end
		end
		if self.state == "stand" or self.state == "push" or self.state == "watch" then self.thinkAt, self.coverAt = 0, 0 end -- not one more second in the open
		if self.hum.Health < self.hum.MaxHealth * 0.5 and self.sq.side and now - (self.calledMedic or 0) > 9 then self.calledMedic = now self:say(pick(SAY.medic), true) end
	end

	---------------------------------------------------------------- jobs: true = this is all he does now
	-- the launcher ------------------------------------------------------------
	local Launcher
	local function launcher()
		if Launcher == nil then local m = game:GetService("ServerScriptService"):FindFirstChild("LauncherServer") local ok, l = pcall(require, m) Launcher = ok and l or false end
		return Launcher
	end
	function Soldier:lower()
		self.launching = nil
		self:aimSync(nil)
		self:crouch(false)
		self:hands("gun", 1.2)
	end
	local function clearLane(s, from, to) -- nobody of ours in front of the tube
		local way = to - from
		local len, u = way.Magnitude, way.Unit
		local function near(r)
			local v = r.Position - from
			local along = v:Dot(u)
			return along > 1 and along < len - 6 and (v - u * along).Magnitude < 2.6
		end
		for _, p in ipairs(Players:GetPlayers()) do local r = rootOf(p) if r and p:GetAttribute("WarSide") == s.sq.side and near(r) then return false end end
		for m, o in pairs(SB.of) do if o ~= s and not o.dead and o.sq.side == s.sq.side and m.Parent and near(o.root) then return false end end
		return true
	end
	function Soldier:launch(now)
		local L = self.launching
		local sq = self.sq
		if L then
			local v = L.v
			if not v.Parent or v:GetAttribute("Wreck") or now > L.stop then self:lower() return false end
			local at = SB.centre(v)
			local from = self.head.Position
			if seesCar(self, v, from) then L.seen = now elseif now - L.seen > 2.6 then self:lower() return false end
			self:halt()
			self:crouch(not L.stand)
			self:face(at, 0.6)
			if now > (self.drawn or 0) then self:pose("aim", true, 0.15, true) end
			self:aimSync(at, true)
			if now >= L.at and now - L.seen < 0.3 then
				local ch = v:FindFirstChild("Chassis")
				local d = (at - from).Magnitude
				local t = d / 340
				at += (ch and ch.AssemblyLinearVelocity or Vector3.zero) * t + V3(0, 0.5 * 22 * t * t, 0)
				local off = d / 120 * (now < (self.pressed or 0) and 2.4 or 1.1)
				at += V3((math.random() - 0.5) * 2 * off, (math.random() - 0.5) * off, (math.random() - 0.5) * 2 * off)
				local tip = self.muzzle and self.muzzle.Position or from
				if not clearLane(self, tip, at) then L.at = now + 0.5 return true end
				local api = launcher()
				if api then
					api.fire(self:who(), self.m, tip, (at - tip).Unit, self.tubeSpec, tonumber(self.tubeSpec.damage) or 260)
					self.shells -= 1
					self:say(pick(SAY.shot), true)
					if self.T.shoot then self.T.shoot:Play(0.02) end
				else self.shells = 0 end
				self.launching = nil
				self.nextTube = now + 7
				task.delay(0.7, function() if not self.dead then self:lower() if self.shells <= 0 then self:say(pick(SAY.empty)) if self.tubeModel then self.tubeModel:SetAttribute("Empty", true) local r = self.tubeModel:GetAttribute("GunKit") == "RPG7" and self.tubeModel:FindFirstChild("Shell") if r then r.Transparency = 1 end end end end end)
			end
			return true
		end
		if (self.shells or 0) <= 0 or not self.carry or not self.carry.W.tube or now < (self.nextTube or 0) or self.reloadUntil then return false end
		local k = sq.tank
		if not k or now - k.t > 5 or not (k.hard or (k.v:GetAttribute("WarHP") or 0) > 500) then return false end
		local d = dist2(self.root.Position, k.pos)
		if d < 24 or d > 250 or (self.nearD or 99) < 16 then return false end
		-- not two tubes on one thin truck
		if not k.hard then for _, o in ipairs(sq.men) do if o ~= self and o.launching then return false end end end
		local foot = self.root.Position - V3(0, self.hip or 3, 0)
		local kneel = seesCar(self, k.v, foot + V3(0, 3.2, 0))
		if kneel or seesCar(self, k.v, foot + V3(0, 5, 0)) then
			self:halt()
			self:crouch(kneel)
			local t = self:hands("tube", 1.1)
			self.launching = { v = k.v, at = now + t + 0.9 + math.random() * 0.8, seen = now, stop = now + t + 9, stand = not kneel }
			self:say(pick(SAY.tube), true)
			return true
		elseif now > (self.stalkAt or 0) and not (sq.order and sq.order.kind == "follow") and now - (self.hitAt or 0) > 1.5 then
			-- he goes to where he has it: the nearest spot with a clear line, a corner next to it if there is one
			self.stalkAt = now + 3.5
			local me = self.root.Position
			local way = flat(k.pos - me)
			way = way.Magnitude > 1 and way.Unit or self.root.CFrame.LookVector
			local best, bs
			for i = 0, 15 do
				local a = math.rad((i % 2 == 0 and 1 or -1) * math.ceil(i / 2) * 22)
				for _, r in ipairs({ 9, 18, 30 }) do
					local q = Nav.snapToGround(me + CFrame.Angles(0, a, 0):VectorToWorldSpace(way) * r + V3(0, 3, 0), self.m, 6, 16)
					if q and math.abs(q.Y - foot.Y) < 5 and dist2(q, k.pos) > 28 and seesCar(self, k.v, q + V3(0, 4.6, 0)) then
						local s = r + math.abs(a) * 6
						if not bs or s < bs then best, bs = q, s end
					end
				end
			end
			if best then self.cover, self.state = nil, "push" self:go(best, 17) end
		end
		return false
	end

	-- the wounded --------------------------------------------------------------
	local function hurtOnes(s, range)
		local best, bs
		local me = s.root.Position
		local function see(model, hum, root, need)
			if hum.Health <= 0 or hum.Health >= hum.MaxHealth * need or hum.SeatPart then return end
			local d = dist2(root.Position, me)
			if d > range or math.abs(root.Position.Y - me.Y) > 16 then return end
			for _, o in ipairs(s.sq.men) do if o ~= s and o.patient and o.patient.m == model then return end end
			local q = d + hum.Health / hum.MaxHealth * 40
			if not bs or q < bs then best, bs = { m = model, hum = hum, root = root }, q end
		end
		if s.sq.side then
			for m, o in pairs(SB.of) do if o ~= s and not o.dead and o.sq.side == s.sq.side and m.Parent then see(m, o.hum, o.root, 0.62) end end
			for _, p in ipairs(Players:GetPlayers()) do local r = rootOf(p) if r and p:GetAttribute("WarSide") == s.sq.side then see(p.Character, r.Parent:FindFirstChildOfClass("Humanoid"), r, 0.75) end end
		else for _, o in ipairs(s.sq.men) do if o ~= s and not o.dead then see(o.m, o.hum, o.root, 0.55) end end end
		return best
	end
	function Soldier:medic(now)
		if not self.role.heals then return false end
		local p = self.patient
		if p and (not p.m.Parent or p.hum.Health <= 0 or p.hum.Health >= p.hum.MaxHealth * 0.97 or now > p.stop) then
			self.patient, p = nil, nil
			if self.treatUntil then self.treatUntil = nil local c = self.moves and self.moves.Healing if c then c:Stop(0.15) end self:crouch(false) end
		end
		if not p then
			if now < (self.wardAt or 0) or self.reloadUntil then return false end
			self.wardAt = now + 0.8
			if self.target and dist2(self.target:GetPivot().Position, self.root.Position) < 26 then return false end
			p = hurtOnes(self, 75)
			if not p then return false end
			p.stop = now + 22
			self.patient = p
			self:say(pick(SAY.coming), true)
		end
		-- somebody stands right in front of him: first that one
		if self.target and self.kind ~= "dead" and now - (self.seenAt or 0) < 0.4 and dist2(self.target:GetPivot().Position, self.root.Position) < 20 then self.treatUntil = nil return false end
		local d = dist2(self.root.Position, p.root.Position)
		self:pose("aim", false)
		self:aimSync(nil)
		if d > 5 then
			self.treatUntil = nil
			self:crouch(false)
			self:free()
			if not self.goal or dist2(self.goal, p.root.Position) > 5 then self:go(p.root.Position + flat(self.root.Position - p.root.Position).Unit * 3 - V3(0, 2.9, 0), 18) end
			self:step(now, self.sq.dt)
			return true
		end
		if not self.treatUntil then
			self:halt()
			self:crouch(true)
			self.treatUntil = now + 2
			self:act("Healing", 0.2)
			local o = SB.of[p.m]
			if o and not o.target then o.state, o.stateUntil = "hide", now + 2.2 o:crouch(true) end
		end
		self:face(p.root.Position, 0.6)
		if now >= self.treatUntil then
			self.treatUntil = nil
			p.hum.Health = math.min(p.hum.MaxHealth, p.hum.Health + p.hum.MaxHealth * 0.7)
			local o = SB.of[p.m]
			if o then o.cried = nil end
			self:say(pick(SAY.patched), true)
			self.patient = nil
			self:crouch(false)
		end
		return true
	end

	-- the hammer ----------------------------------------------------------------
	function Soldier:mend(now)
		local sq, T = self.sq, SB.tools
		if not self.role.builds or not T or not sq.side then return false end
		if self.mending then
			local v = self.mending
			local hp, max = v.Parent and v:GetAttribute("WarHP"), v.Parent and v:GetAttribute("WarMaxHP")
			local ch = v.Parent and v:FindFirstChild("Chassis")
			if not hp or hp >= max * 0.98 or self.target or not ch or ch.AssemblyLinearVelocity.Magnitude > 9 then self.mending = nil self:crouch(false) return false end
			local d = VData.any(v)
			local reach = d and d.half and math.max(d.half.X, d.half.Z * 0.6) + 3 or 9
			local l = (self.root.Position - ch.Position)
			if flat(l).Magnitude > reach + 5 then
				self:crouch(false) self:free() self:pose("aim", false) self:aimSync(nil)
				self:go(ch.Position + flat(l).Unit * reach - V3(0, 2, 0), 17)
				self:step(now, sq.dt)
				return true
			end
			self:halt() self:crouch(true) self:face(ch.Position, 0.5)
			if now > (self.hitNext or 0) then
				self.hitNext = now + 1.8
				self:act("Melee Light A", 0.1, 0.8)
				pcall(T.repair, self:who(), nil, self.root, v)
			end
			return true
		end
		if now < (self.toolAt or 0) or self.target or now - (self.hitAt or 0) < 5 then return false end
		self.toolAt = now + 3
		for _, v in ipairs(workspace:FindFirstChild("Vehicles") and workspace.Vehicles:GetChildren() or {}) do
			local hp, max = v:GetAttribute("WarHP"), v:GetAttribute("WarMaxHP")
			local ch = v:FindFirstChild("Chassis")
			if hp and max and hp < max * 0.8 and ch and not v:GetAttribute("Wreck") and SB.sideOfCar(v) == sq.side and ch.AssemblyLinearVelocity.Magnitude < 3 and dist2(ch.Position, self.root.Position) < 70 then
				self.mending = v
				self:say(pick(SAY.fix), true)
				return true
			end
		end
		-- a place to hold: something to hide behind, and the gun that watches by itself
		if sq.task == "defend" and not self.goal and dist2(self.root.Position, self.home) < 8 and now > (self.buildAt or 0) then
			self.buildAt = now + 24
			local from = sq:threat()
			local way = from and flat(from - self.root.Position) or self.look
			way = way.Magnitude > 1 and way.Unit or self.root.CFrame.LookVector
			local yaw = math.deg(math.atan2(-way.X, -way.Z))
			self:face(self.root.Position + way * 10, 1)
			self:act("Melee Light A", 0.1, 0.7)
			local who = self:who()
			if now > (self.gunAt or 0) then
				if T.turret(who, self.root.Position + way * 6, self.root, nil, yaw) == nil then self.gunAt = now + 150 self:say(pick(SAY.build)) end
			elseif (self.walls or 0) < 4 and T.build(who, self.root.Position + way * 8, self.root, math.random() < 0.6 and "barrier" or "wall", yaw) == nil then self.walls = (self.walls or 0) + 1 self:say(pick(SAY.build)) end
		end
		-- tanks about: a mine on the road they come by
		if sq.tank and sq.tank.hard and (self.mines or 2) > 0 and now > (self.mineAt or 0) and dist2(sq.tank.pos, self.root.Position) > 60 and self.sq.task == "defend" then
			self.mineAt = now + 20
			local way = flat(sq.tank.pos - self.root.Position).Unit
			if T.mine(self:who(), self.root.Position + way * 9, self.root) == nil then self.mines = (self.mines or 2) - 1 end
		end
		return false
	end

	function Soldier:job(now)
		if self:isQuiet() then return false end
		if self.role.marks and self.target and SB.mark and self.sq.side and self.kind ~= "dead" and now > (self.markAt or 0) then self.markAt = now + 7 SB.mark(self.sq.side, self.target, self.name) end
		if self:launch(now) then return true end
		if self:medic(now) then return true end
		if self:mend(now) then return true end
		return false
	end

	---------------------------------------------------------------- what next (every third of a second). true = decided
	function Soldier:decide(now, tp, t, hidden, under, order)
		local sq, role = self.sq, self.role
		local me = self.root.Position
		local d = dist2(me, tp)
		-- a tank looks down this street: behind something that stops a shell, whoever has no tube
		local k = sq.tank
		if k and k.hard and now - k.t < 6 and (self.shells or 0) <= 0 and now > (self.hideAt or 0) and dist2(me, k.pos) < 170 then
			self.hideAt = now + 4.5
			local c = self:findCover(k.pos)
			if c then
				self.cover, self.state = c, "tocover"
				self:go(c.pos, 19)
				return true
			end
		end
		-- badly hurt with somebody looking at him: out of sight, away from them
		if self.hum.Health < self.hum.MaxHealth * 0.38 and (t or under) and now > (self.runAt or 0) then
			self.runAt = now + 10
			local away = flat(me - tp)
			away = away.Magnitude > 1 and away.Unit or -self.root.CFrame.LookVector
			local c = self:findCover(tp, me + away * 12)
			if c then
				self.cover, self.state = c, "tocover"
				self:go(c.pos, 19)
				return true
			end
		end
		-- the whole squad goes in
		if sq.storm and now < sq.storm.untilT and self.stormed ~= sq.storm and role.bold >= 0.5 and not self.launching then
			self.stormed = sq.storm
			local a = math.rad(self.n * 73)
			local p = Nav.snapToGround(sq.storm.pos + V3(math.cos(a), 0, math.sin(a)) * (4 + self.n % 3 * 3) + V3(0, 3, 0), self.m, 6, 18)
			if p then
				self.cover, self.state = nil, "push"
				self:go(p, 17)
				return true
			end
		end
		-- his half moves up
		local b = sq.bound
		if b and b.half == self.half and now < b.untilT and self.bounded ~= b and sq.goalPos and not self.reloadUntil then
			self.bounded = b
			local goal = sq.goalPos
			local way = flat(goal - me)
			if way.Magnitude > 12 then
				local c = self:findCover(tp, me + way.Unit * math.min(22, way.Magnitude), goal)
				if c then
					self.cover, self.state = c, "tocover"
					self:go(c.pos, 18)
					return true
				end
				local side = way.Unit:Cross(Vector3.yAxis) * (math.random() - 0.5) * 16
				local p = Nav.snapToGround(me + way.Unit * math.min(20, way.Magnitude) + side + V3(0, 3, 0), self.m, 6, 18)
				if p then
					self.cover, self.state = nil, "push"
					self:go(p, 15)
					return true
				end
			end
		end
		-- his gun wants another distance
		if t and self.kind ~= "dead" and now > (self.gapAt or 0) and self.state ~= "flank" then
			self.gapAt = now + 3.5
			if d < role.near * 0.75 and role.keeps then
				local q = self:giveGround(tp, math.min(16, role.near - d + 4))
				if q then self.cover, self.state = nil, "push" self:go(q, 15) return true end
			elseif d > role.far and not (order and order.kind == "hold") then
				local way = flat(tp - me).Unit
				local c = self:findCover(tp, me + way * 20)
				if c then self.cover, self.state = c, "tocover" self:go(c.pos, 17) return true end
			end
		end
		return false
	end

	---------------------------------------------------------------- the squad
	function Squad:seen(now, span) -- how many of the others they have seen lately, and where
		local n, sum = 0, Vector3.zero
		for m, k in pairs(self.known) do
			local h = m.Parent and m:FindFirstChildOfClass("Humanoid")
			if not h or h.Health <= 0 or now - k.t > 20 then self.known[m] = nil
			elseif now - k.t < (span or 7) then n += 1 sum += k.pos end
		end
		return n, n > 0 and sum / n or nil
	end
	function Squad:tactics(now)
		if now < (self.tacAt or 0) or self.stance ~= "hostile" then return end
		self.tacAt = now + 0.45
		self:armour(now)
		if not self.side then return end
		local c, goal, o = self.contact, self.goalPos, self.order
		local hot = c and now - c.t < 7
		local foes = self:seen(now, 8)
		local free = not o or o.kind == "attack"
		-- rounds over there: they turn that way before they see anybody
		if not hot and now > (self.earAt or 0) then
			self.earAt = now + 1
			local best, bd
			local t0 = workspace:GetServerTimeNow()
			for _, p in ipairs(Players:GetPlayers()) do
				local r = rootOf(p)
				if r and p:GetAttribute("WarSide") ~= self.side and t0 - (tonumber(r.Parent:GetAttribute("ShotAt")) or 0) < 1.5 then local d = dist2(r.Position, self.centre) if d < 150 and (not bd or d < bd) then best, bd = r.Position, d end end
			end
			for m, s in pairs(SB.of) do if not s.dead and s.sq.side ~= self.side and now - (s.firedAt or -9) < 1.5 and m.Parent then local d = dist2(s.root.Position, self.centre) if d < 130 and (not bd or d < bd) then best, bd = s.root.Position, d end end end
			if best then
				self.heard = { pos = best, t = now }
				for _, s in ipairs(self.men) do if not s.dead and not s.target and not s.goal then local w = flat(best - s.root.Position) if w.Magnitude > 2 then s.look = w.Unit end end end
			end
		end
		if not hot or not goal or not free or self.task == "defend" then return end
		local gd = dist2(self.centre, goal)
		-- half by half
		if gd > 16 and self.aliveN >= 2 and now > (self.boundAt or 0) and not (self.storm and now < self.storm.untilT) then
			self.boundAt = now + 3.2 + math.random() * 1.2
			self.turn = 3 - (self.turn or 1)
			local movers = 0
			for _, s in ipairs(self.men) do if not s.dead and s.half == self.turn then movers += 1 end end
			if movers == 0 then self.turn = 3 - self.turn end
			self.bound = { half = self.turn, untilT = now + 2.8 }
			local said = false
			for _, s in ipairs(self.men) do
				if not s.dead then
					if s.half ~= self.turn then s.coverUntil = now + 3.4 if s.state == "hide" and not s.reloadUntil then s.stateUntil = 0 end
					else s.thinkAt = 0 if not said and math.random() < 0.5 then said = true s:say(pick(SAY.move), true) end end
				end
			end
		end
		-- all at once: strong enough, close enough
		if gd < 46 and self.aliveN >= 3 and now > (self.stormAt or 0) and foes <= self.aliveN + 1 and not (self.tank and self.tank.hard) then
			self.stormAt = now + 15
			self.storm = { pos = goal, untilT = now + 5 }
			for _, s in ipairs(self.men) do
				if not s.dead and (s.role.nades or 0) > 0 and now > self.nadeAt then
					local d = dist2(s.root.Position, goal)
					if d > 20 and d < 60 and self:clearOf(goal, 17) and s:throw(now, goal) then break end
				end
			end
			local L = self:nearestTo(goal)
			if L then L:say(pick(SAY.storm), true) end
			for _, s in ipairs(self.men) do s.thinkAt = math.max(s.thinkAt or 0, now + 1.1) end -- (after the bang)
		end
		-- too few left for this
		if not o and self.size >= 3 and self.aliveN <= 1 and foes >= 2 and self.rally and now > (self.backAt or 0) then
			self.backAt = now + 25
			self.retreat = now + 20
			for _, s in ipairs(self.men) do if not s.dead then s:say(pick(SAY.broke), true) s.cover, s.state = nil, "stand" end end
			self:settle(self.rally, 8)
			self.order = { kind = "back", by = false, untilT = now + 16 }
		end
	end
	-- the men of another squad join this one
	function Squad:merge(o)
		if o == self or not o.alive then return end
		for _, s in ipairs(o.men) do
			if not s.dead then
				local i = 0
				for _, x in ipairs(self.men) do i = math.max(i, x.n) end
				s.n, s.half, s.sq = i + 1, (i + 1) % 2 + 1, self
				s.cover, s.bounded, s.stormed = nil, nil, nil
				self.men[#self.men + 1] = s
				self.aliveN += 1
				s.home = self.goalPos or self.centre
			end
		end
		self.size = math.max(self.size or 0, self.aliveN)
		o.men, o.aliveN, o.alive = {}, 0, false
		if self.goalPos and not self.order then self:settle(self.goalPos, self.goalSpread or 9) end
	end
	function Squad:snap() -- drop everything, listen
		local now = os.clock()
		for _, s in ipairs(self.men) do
			if not s.dead then
				s.thinkAt, s.coverAt, s.lookAt, s.cover, s.bounded = 0, now + 0.5, 0, nil, nil
				if not s.reloadUntil and not s.launching then s.state = "stand" s.goal, s.wps = nil, nil end
				s.patient, s.treatUntil, s.mending = nil, nil, nil
			end
		end
		self.flanker, self.movers, self.bound, self.storm = nil, 0, nil, nil
	end
	-- spread out or close together: how far apart they stand
	local settle = Squad.settle
	function Squad:settle(pos, spread)
		settle(self, pos, (spread or 9) * (self.loose and 1.8 or 1))
		-- the one with the long gun looks at the place from a distance
		for _, s in ipairs(self.men) do
			if not s.dead and s.role.marks and self.side and not (self.order and self.order.kind == "follow") then
				local back = flat(self.centre - pos)
				back = back.Magnitude > 1 and back.Unit or Vector3.zAxis
				rp.FilterDescendantsInstances = seeThrough(self)
				for i = 1, 14 do
					local a = math.rad((i % 2 == 0 and 1 or -1) * math.floor(i / 2) * 14)
					local q = Nav.snapToGround(pos + CFrame.Angles(0, a, 0):VectorToWorldSpace(back) * (38 + i % 4 * 9) + V3(0, 4, 0), s.m, 8, 24)
					if q and not workspace:Raycast(q + V3(0, 4.6, 0), pos + V3(0, 3, 0) - (q + V3(0, 4.6, 0)), rp) then s.home, s.look, s.kneel = q, -back, true break end
				end
			end
		end
	end

	---------------------------------------------------------------- orders
	local function carNear(pos, range, want)
		local best, bd
		for _, v in ipairs(workspace:FindFirstChild("Vehicles") and workspace.Vehicles:GetChildren() or {}) do
			if v:IsA("Model") and not v:GetAttribute("Wreck") and v:FindFirstChild("Chassis") and (not want or want(v)) then local d = (v.Chassis.Position - pos).Magnitude if d < range and (not bd or d < bd) then best, bd = v, d end end
		end
		return best
	end
	SB.carNear = carNear
	local function placeNear(pos) -- the places of a war (WarMap): the one that was meant
		local map, best, bd = workspace:FindFirstChild("WarMap"), nil, 60
		if not workspace:GetAttribute("War_Kind") then return nil end
		for _, p in ipairs(map and map:GetChildren() or {}) do if p:IsA("BasePart") and p:GetAttribute("Owner") ~= nil then local d = dist2(p.Position, pos) if d < bd then best, bd = p, d end end end
		return best
	end
	local hear = Squad.hear
	local ORDER = {}
	function ORDER.Attack(sq, player, aim, now, L, at)
		local p = placeNear(aim or at)
		if not aim and not p then return false end
		local pos = p and p.Position or aim
		sq:out()
		sq:snap()
		sq.task = "attack"
		sq.order = { kind = "attack", by = player, untilT = now + 150 }
		sq.goalPos, sq.goalSpread = pos, 10
		sq:settle(pos, 10)
		L:say(pick(SAY.attack), true)
		return true
	end
	function ORDER.Defend(sq, player, aim, now, L, at)
		local p = placeNear(aim or at)
		local pos = p and p.Position or aim or at
		sq:out()
		sq:snap()
		sq.task = "defend"
		sq.order = { kind = "hold", by = player, untilT = now + 300 }
		sq:settle(pos, 12)
		for _, s in ipairs(sq.men) do s.buildAt = now + 3 end
		L:say(pick(SAY.defend), true)
		return true
	end
	function ORDER.Spread(sq, player, _, now, L)
		sq.loose = not sq.loose
		L:say(pick(sq.loose and SAY.spread or SAY.close), true)
		for _, s in ipairs(sq.men) do s.formed = nil end
		if not (sq.order and sq.order.kind == "follow") then sq:settle(sq.goalPos and not sq.order and sq.goalPos or sq.centre - V3(0, 2.5, 0), 9) end
		return true
	end
	function ORDER.Suppress(sq, _, aim, now, L)
		if not aim then return false end
		sq.contact = { pos = aim, t = now }
		for _, s in ipairs(sq.men) do
			if not s.dead and not s.reloadUntil then
				s.lastSeen, s.seenAt, s.coverUntil = aim, now - 1.5, now + (s.role.keeps and 9 or 6)
				s.state, s.stateUntil = "peek", s.coverUntil
			end
		end
		L:say(pick(SAY.suppress), true)
		return true
	end
	function ORDER.Smoke(sq, _, aim, now, L)
		local T = SB.tools or _G.TLN_ClassUse
		if not aim or not T or not T.smoke then return false end
		for _, s in ipairs(sq.men) do
			if not s.dead and (s.smokes or 0) > 0 and dist2(s.root.Position, aim) < 90 then
				s.smokes -= 1
				s:face(aim, 1)
				s:act("Throw", 0.1)
				s:say(pick(SAY.smoke), true)
				task.delay(0.9, function() T.smoke(s:who(), aim) end)
				return true
			end
		end
		L:say(pick(SAY.nosmoke), true)
		return true
	end
	function ORDER.Grenade(sq, _, aim, now, L)
		if not aim then return false end
		if sq:clearOf(aim, 15) then
			for _, s in ipairs(sq.men) do if not s.dead and s.held == "gun" and dist2(s.root.Position, aim) < 62 and dist2(s.root.Position, aim) > 14 then s:face(aim, 1) if s:throw(now, aim) then return true end end end
		end
		L:say(pick(SAY.nonade), true)
		return true
	end
	function ORDER.AntiTank(sq, player, aim, now, L, at)
		local v = carNear(aim or at, aim and 30 or 260, function(x) local s = SB.sideOfCar(x) return s ~= nil and s ~= sq.side and SB.crewed(x) end)
		if not v then L:say("I see no vehicle.", true) return true end
		sq.carWish = v
		sq.tank = { v = v, t = now, pos = v.Chassis.Position, hard = VData.of(v) ~= nil }
		for _, s in ipairs(sq.men) do if not s.dead and (s.shells or 0) > 0 then s.nextTube, s.stalkAt = 0, 0 s:say(pick(SAY.focus), true) return true end end
		L:say(pick(SAY.empty), true)
		return true
	end
	function ORDER.Regroup(sq, player, _, now, L)
		sq:out()
		sq:snap()
		sq.loose = false
		sq.order = { kind = "follow", by = player, walk = true }
		for _, s in ipairs(sq.men) do s.formed = nil end
		L:say(pick(SAY.regroup), true)
		return true
	end
	function ORDER.GetOut(sq, player, _, now, L)
		sq:out(true)
		if sq.order then sq.order = { kind = "follow", by = player, walk = true } end
		return true
	end
	-- a man on the gun, a man at the wheel
	local function myCar(sq, player, aim)
		local v = SB.carOf(player.Character)
		if v then return v end
		local r = rootOf(player)
		local function mine(x) local s = SB.sideOfCar(x) return s == nil or not sq.side or s == sq.side end
		return aim and carNear(aim, 14, mine) or carNear(r.Position, 50, mine)
	end
	local function into(sq, player, aim, now, L, which, words)
		local v = myCar(sq, player, aim)
		local seat
		for _, n in ipairs(v and which(v) or {}) do local s = v.Seats:FindFirstChild(n) if s and not s.Occupant and not s.Disabled then seat = s break end end
		if not seat then L:say(pick(v and SAY.noride or { "No vehicle here." }), true) return true end
		local best, bd
		for _, s in ipairs(sq.men) do if not s.dead and not s.hum.SeatPart then local d = dist2(s.root.Position, seat.Position) - (s.role.drives and 400 or 0) + (s.role.shells and 60 or 0) if not bd or d < bd then best, bd = s, d end end end
		if not best then return false end
		best.post = { seat = seat, v = v, by = player, drive = seat.Name == "DriveSeat" }
		best:say(pick(words), true)
		return true
	end
	function ORDER.ManGun(sq, player, aim, now, L)
		return into(sq, player, aim, now, L, function(v)
			local list, d = {}, VData.any(v)
			for _, n in ipairs({ "Gunner", "Commander", "DoorL", "DoorR", "DoorGunL", "DoorGunR" }) do list[#list + 1] = n end
			for _, c in ipairs(v:FindFirstChild("Mounts") and v.Mounts:GetChildren() or {}) do local n = c:GetAttribute("Seat") if n and n ~= "Pilot" and not table.find(list, n) then list[#list + 1] = n end end
			return list
		end, SAY.gun)
	end
	function ORDER.Drive(sq, player, aim, now, L)
		return into(sq, player, nil, now, L, function() return { "DriveSeat" } end, SAY.drive)
	end
	function Squad:hear(player, id, aim)
		local f = ORDER[id]
		if not f then
			if id == "FollowMe" or id == "Hold" or id == "FallBack" or id == "Help" then self:snap() self.task = id == "Hold" and "defend" or nil end
			return hear(self, player, id, aim)
		end
		local r = rootOf(player)
		local L = r and self:nearestTo(r.Position)
		if not L then return false end
		return f(self, player, typeof(aim) == "Vector3" and aim or nil, os.clock(), L, r.Position - V3(0, 2.9, 0))
	end
	SB.ORDERS = ORDER
	-- a soldier drives and the player sits with him: a place = drive there, HOLD = stop
	function SB.driverHears(player, id, aim)
		local v = SB.carOf(player.Character)
		local seat = v and v:FindFirstChild("Seats") and v.Seats:FindFirstChild("DriveSeat")
		local c = seat and seat.Occupant and seat.Occupant.Parent
		if not c or Players:GetPlayerFromCharacter(c) then return false end
		local Bot = require(SS:WaitForChild("VehicleBot"))
		local function say(t) local o = SB.of[c] if o then o:say(t, true) end end
		if (id == "Point" or id == "Attack" or id == "Defend") and typeof(aim) == "Vector3" then Bot.goal[v] = { pos = aim, stop = 12 } say(pick({ "On it. Hold on.", "Driving there.", "Got it." })) return true
		elseif id == "Hold" or id == "HoldFire" then Bot.goal[v] = nil say("Stopping.") return true
		elseif id == "FallBack" then
			local f = v:GetPivot()
			Bot.goal[v] = { pos = f.Position - flat(f.LookVector).Unit * 90, stop = 14, fight = false }
			say(pick(SAY.fall))
			return true
		end
		return false
	end

	-- the man who was sent to a seat: he goes there, sits down and stays until he is told otherwise (VehicleBot works the gun and the wheel)
	function Soldier:toPost(now)
		local q = self.post
		if not q then return false end
		if self.hum.SeatPart then if self.hum.SeatPart ~= q.seat then self.post = nil end return false end
		if not q.v.Parent or q.v:GetAttribute("Wreck") or q.seat.Occupant or q.sat or now > (q.stop or math.huge) then self.post = nil return false end
		q.stop = q.stop or now + 40
		local ch = q.v:FindFirstChild("Chassis")
		local d = VData.any(q.v)
		local reach = (d and d.half and d.half.Z or 10) + 5
		if ch and (dist2(self.root.Position, q.seat.Position) < 12 or dist2(self.root.Position, ch.Position) < reach and ch.AssemblyLinearVelocity.Magnitude < 12) then
			q.sat = true
			if q.drive and q.by then require(SS:WaitForChild("VehicleBot")).goal[q.v] = { follow = q.by, stop = 24 } end
			self:board(q.seat)
			return true
		end
		self:crouch(false) self:free() self:pose("aim", false) self:aimSync(nil)
		self:go(q.seat.Position - V3(0, 2, 0), 19)
		self:step(now, self.sq.dt)
		return true
	end
	local job = Soldier.job
	function Soldier:job(now) return self:toPost(now) or job(self, now) end
	local die = Soldier.die
	function Soldier:die()
		if self.as then self.as.Parent = nil end -- (his turret goes with him)
		return die(self)
	end
	local riding = Soldier.riding
	function Soldier:riding(now)
		local B = self.hum.SeatPart and SS:FindFirstChild("VehicleBot") and require(SS.VehicleBot)
		if B and B.works(self.hum.SeatPart) then return end -- VehicleBot has his hands
		return riding(self, now)
	end
	require(SS:WaitForChild("VehicleBot"))
end

-- (guns 5) Jan 2 2027
