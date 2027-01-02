-- EnemyHunt (ReplicatedStorage.HorrorGame.Modules, used by EnemyBrain on the server) - Dec 25 2026
-- How the dead hunt:
--   search    where you were last seen they look round corners and into rooms, each of them somewhere else, and they smell you when they are close
--   surround  one comes at you, the others go round: left, right, behind. The one in front takes its time until they are there
--   climb     some go up the outside of a house (you are upstairs, or the way in is too long): over the roof edge, through a hole or a window
--   ambush    some wait: in a dark room, behind a corner, or lying down like a corpse
local Players = game:GetService("Players")
local Nav = require(script.Parent:WaitForChild("NavHelper"))
local LocalAnimations = require(script.Parent:WaitForChild("LocalAnimations"))
local H = {}
local V3 = Vector3.new
local E = {} -- what EnemyBrain lends: registry, ragdoll, unragdoll, stand, best, alert, voice, lobby
function H.bind(t) for k, v in pairs(t) do E[k] = v end end
H.LURE = {} -- voices behind a door (Neon): sound ids

local function flat(v) return V3(v.X, 0, v.Z) end
local rp = RaycastParams.new()
rp.FilterType, rp.RespectCanCollide = Enum.RaycastFilterType.Exclude, true
local function exclude(self)
	local ex = { self.model }
	for _, n in ipairs({ "Enemies", "Allies", "AllyFX", "SpellFx", "DroppedBags", "DestructionFX" }) do local f = workspace:FindFirstChild(n) if f then ex[#ex + 1] = f end end
	for _, p in ipairs(Players:GetPlayers()) do if p.Character then ex[#ex + 1] = p.Character end end
	rp.FilterDescendantsInstances = ex
end
local function ray(a, d) return workspace:Raycast(a, d, rp) end
local function crouched(root) return root.Parent and (root.Parent:GetAttribute("Crouching") == true) end

------------------------------------------------------------------------------------------------ searching
local claims = {} -- places somebody has looked at a moment ago
local function claimed(p)
	local now = os.clock()
	for i = #claims, 1, -1 do
		local c = claims[i]
		if now - c.t > 18 then table.remove(claims, i) elseif math.abs(c.p.Y - p.Y) < 6 and flat(c.p - p).Magnitude < 8 then return true end
	end
	return false
end
function H.searchSpot(self, center)
	exclude(self)
	local me = self.root.Position
	local y = math.abs(center.Y - me.Y) < 5 and me.Y or center.Y
	local eye = V3(center.X, y + 0.6, center.Z)
	local v = self.lastKnownVelocity
	local way = v and flat(v).Magnitude > 2 and flat(v).Unit or nil
	local best, bs
	local function offer(p, d, dir, bonus)
		if d < 7 then return end
		local s = math.random() * 6 + bonus + (way and way:Dot(dir) * 8 or 0) + (d > 10 and d < 26 and 3 or 0)
		if claimed(p) then s -= 20 end
		if ray(me + V3(0, 1, 0), p - me) then s += 4 end -- it cannot see that place from here
		if not bs or s > bs then best, bs = p, s end
	end
	local spin = math.random() * math.pi
	local ends = {}
	for i = 0, 11 do
		local dir = CFrame.Angles(0, spin + i * math.pi / 6, 0).LookVector
		local hit = ray(eye, dir * 28)
		local d = hit and hit.Distance - 2.4 or 24
		if d > 5 then
			local p = eye + dir * d
			offer(p, d, dir, 0)
			ends[#ends + 1] = { p, d, dir }
		end
	end
	-- and one look round each corner
	table.sort(ends, function(a, b) return (way and way:Dot(a[3]) or 0) * 10 + a[2] > (way and way:Dot(b[3]) or 0) * 10 + b[2] end)
	for i = 1, math.min(4, #ends) do
		local e = ends[i]
		for _, s in ipairs({ 1, -1 }) do
			local dir = V3(-e[3].Z, 0, e[3].X) * s
			local hit = ray(e[1], dir * 24)
			local d = hit and hit.Distance - 2.4 or 18
			if d > 5 then offer(e[1] + dir * d, e[2] * 0.6 + d, dir, 2.5) end
		end
	end
	if not best then return center end
	local g = Nav.snapToGround(best + V3(0, 0.5, 0), self.model, 1.5, 9)
	if not g or math.abs(g.Y - (y - 3)) > 5 then return center end
	claims[#claims + 1] = { p = V3(g.X, y, g.Z), t = os.clock() }
	return g + V3(0, 2.4, 0)
end
local function sniff(self, now)
	if now < (self._sniffAt or 0) then return end
	self._sniffAt = now + 1.1
	local r, _, d = E.best(self, self.root.Position)
	if not r or math.abs(r.Position.Y - self.root.Position.Y) > 6 then return end
	local reach = crouched(r) and 6 or 13
	if d < reach and math.random() < 0.55 then
		self.lastKnownPosition, self.lastKnownVelocity = r.Position, nil
		self._searchLeft, self._searchPauseUntil = nil, nil
		self:_cancelPathTask()
		self.waypoints = nil
	end
end

------------------------------------------------------------------------------------------------ surrounding
local function pack(tr)
	local n, front, busy, used = 0, nil, 0, { left = 0, right = 0, behind = 0 }
	for _, b in pairs(E.registry) do
		if b.targetRoot == tr and not b.isDead and b.root and b._role and b._roleOf == tr then
			n += 1
			if b._role == "front" then front = b else used[b._role] += 1 if not b._roleDone then busy += 1 end end
		end
	end
	return n, front, busy, used
end
local TURN = { left = math.rad(100), right = math.rad(-100), behind = math.pi }
-- where a chaser goes instead of straight at you; nil: straight at you
function H.flank(self, dist, tr)
	self._slow = nil
	local cfg = self.config
	if self.model:GetAttribute("Horde") == true or cfg.Shielded or cfg.CanBeKicked == false or cfg.Crawler or dist < 9 or dist > 75 then return nil end
	local now, tp, me = os.clock(), tr.Position, self.root.Position
	if math.abs(tp.Y - me.Y) > 7 then return nil end
	if self._roleOf ~= tr or now - (self._roleAt or 0) > 26 then
		self._role = nil
		local n, front, _, used = pack(tr)
		if not front then self._role = "front"
		else
			self._role = used.left <= used.right and "left" or "right"
			if n >= 3 and used.behind < math.min(used.left, used.right) + 1 and used.behind <= math.max(0, (n - 2) // 2) and math.random() < 0.6 then self._role = "behind" end
		end
		self._roleOf, self._roleAt, self._roleDone, self._flankPos = tr, now, false, nil
		self._from = flat((front and front.root.Position or me) - tp)
	end
	local v = flat(tr.AssemblyLinearVelocity).Magnitude
	if self._role == "front" then
		local _, _, busy = pack(tr)
		if busy > 0 and dist > 15 and dist < 48 and v < 13 and now - self._roleAt < 6 and now - (self._lastHitAt or 0) > 1.5 then self._slow = true end
		return nil
	end
	if self._roleDone then return nil end
	if now - self._roleAt > 9 or v > 16 or now - (self._lastHitAt or 0) < 0.8 and dist < 16 then self._roleDone = true return nil end
	if not self._flankPos or now > (self._flankAt or 0) then
		self._flankAt = now + 0.7
		if self._from.Magnitude < 0.5 then self._roleDone = true return nil end
		-- round you, not through you: a part of the turn at a time
		local mine = flat(me - tp)
		local want = math.atan2(-self._from.X, -self._from.Z) + TURN[self._role]
		local cur = math.atan2(-mine.X, -mine.Z)
		local delta = (want - cur + math.pi) % (2 * math.pi) - math.pi
		if math.abs(delta) < math.rad(22) then self._roleDone = true return nil end
		local ang = cur + math.clamp(delta, math.rad(-62), math.rad(62))
		local R = math.clamp(dist * 0.75, 13, 25)
		local p = tp + CFrame.Angles(0, ang, 0).LookVector * R
		local g = Nav.snapToGround(p + V3(0, 1, 0), self.model, 3, 12)
		if not g or math.abs(g.Y - (tp.Y - 3)) > 6 then
			-- no way round on this side: try closer, then give it up
			g = Nav.snapToGround(tp + CFrame.Angles(0, ang, 0).LookVector * 11 + V3(0, 1, 0), self.model, 3, 12)
			if not g or math.abs(g.Y - (tp.Y - 3)) > 6 then self._roleDone = true return nil end
		end
		self._flankPos = g + V3(0, 2.4, 0)
	end
	if flat(self._flankPos - me).Magnitude < 5 then self._flankAt = 0 end
	return self._flankPos
end

------------------------------------------------------------------------------------------------ climbing
local ALWAYS = { Crawler = true, Yomigaeri = true, Enforcer = true, GanadoSprint = true, Hanayome = true }
local NEVER = { Tank = true, Riot = true, Bloater = true, Smokeeater = true, Drowned = true }
local function climber(self)
	if workspace:GetAttribute("War_Kind") == "swarm" then return not NEVER[self.enemyType] end -- THE LAST BOAT: all of them
	if self._climber == nil then self._climber = ALWAYS[self.enemyType] == true or (not NEVER[self.enemyType] and self.config.CanBeKicked ~= false and math.random() < 0.3) end
	return self._climber
end
local function breakIn(part, pos) return _G.TLN_HitTown and _G.TLN_HitTown(part, 420, pos) end
-- the wall between it and you: where is the way in? gives the foot of the climb, the height, the way in, and the window to smash
local function wayUp(self, tp)
	local me = self.root.Position
	local to = flat(tp - me)
	if to.Magnitude < 0.5 then to = flat(self.root.CFrame.LookVector) end
	local hit = ray(me + V3(0, 0.5, 0), to.Unit * 15)
	if not hit then return nil end
	local n = flat(hit.Normal)
	if n.Magnitude < 0.6 then return nil end
	n = n.Unit
	local foot = hit.Position + n * 2.6
	local top = tp.Y + 9
	local clear, open, glass, gy = 0, nil, nil, nil
	for h = me.Y + 2.5, math.min(top, me.Y + 46), 1.4 do
		local w = ray(V3(foot.X, h, foot.Z) - n * 0.4, -n * 5.2)
		if ray(V3(foot.X, h - 1.4, foot.Z), V3(0, 1.4, 0)) then break end -- something sticks out over it
		if not w then
			clear += 1
			if clear >= 3 then
				local at = V3(foot.X, h - 2.2, foot.Z)
				local ground = ray(at - n * 5 + V3(0, 1.5, 0), V3(0, -9, 0))
				if ground and ground.Position.Y > tp.Y - 9 then open = { y = math.max(at.Y, ground.Position.Y + 1.2), floor = ground.Position } break end
			end
		else
			clear = 0
			local m = w.Instance:FindFirstAncestorWhichIsA("Model")
			while m and not m:GetAttribute("BK") and m.Parent ~= workspace do m = m:FindFirstAncestorWhichIsA("Model") end
			if m and m:GetAttribute("BK") == "wall" and m.Name:find("Win") and math.abs(h - tp.Y) < 4.5 and (not gy or math.abs(h - tp.Y) < math.abs(gy - tp.Y)) then glass, gy = w, h end
		end
	end
	if open and (not glass or math.abs(open.y - tp.Y) < 6) then return foot, n, open.y end
	if glass then return foot, n, gy, glass end
	return nil
end
local function endClimb(self, c)
	for _, x in ipairs(c.things) do x:Destroy() end
	if c.track then c.track:Stop(0.15) end
	if self.isDead or not self.model.Parent then return end
	self.humanoid.PlatformStand = false
	self.humanoid.AutoRotate = true
	if self.state == "Climb" then
		self.humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		self.nextRepathAt, self.waypoints, self._stuckCount = 0, nil, 0
		self:setState(self.targetRoot and "Chase" or "Idle")
	end
end
local function climb(self, foot, n, y, glass)
	local root, hum = self.root, self.humanoid
	self:_cancelPathTask()
	self.waypoints = nil
	self:setState("Climb")
	hum.PlatformStand, hum.AutoRotate = true, false
	local c = { things = {} }
	local att = Instance.new("Attachment")
	att.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0, lv.MaxForce, lv.VectorVelocity, lv.RelativeTo = att, 1e6, Vector3.zero, Enum.ActuatorRelativeTo.World
	lv.Parent = root
	local ao = Instance.new("AlignOrientation")
	ao.Mode, ao.Attachment0, ao.MaxTorque, ao.Responsiveness = Enum.OrientationAlignmentMode.OneAttachment, att, 1e6, 22
	local own = self.animator and self.animator.tracks and self.animator.tracks.climb -- "Swarm Climb": made for a body that stands against the wall
	ao.CFrame = own and CFrame.lookAt(Vector3.zero, -n) or CFrame.lookAt(Vector3.zero, Vector3.yAxis, n) -- belly to the wall, head up
	ao.Parent = root
	c.things = { lv, ao, att }
	local id = LocalAnimations.get("Zombie/Crawler Crawl")
	local an = hum:FindFirstChildOfClass("Animator")
	if own then
		c.track = own
		own.Priority = Enum.AnimationPriority.Action4
		own:Play(0.15, 1, 1.3)
	elseif id and an then
		local a = Instance.new("Animation")
		a.AnimationId = id
		c.track = an:LoadAnimation(a)
		c.track.Looped, c.track.Priority = true, Enum.AnimationPriority.Action4
		c.track:Play(0.15, 1, 1.7)
	end
	E.voice(self, "Combat")
	task.spawn(function()
		local t0, hp = os.clock(), hum.Health
		local function on() return self.state == "Climb" and not self.isDead and self.model.Parent and os.clock() - t0 < 7 end
		local function go(goal, speed, near)
			while on() do
				local d = goal - root.Position
				if d.Magnitude < near then return true end
				lv.VectorVelocity = d.Unit * math.min(speed, d.Magnitude * 8)
				if hum.Health < hp - 9 then -- shot off the wall
					self:knockDown(nil, 0.01, 5)
					return false
				end
				task.wait()
			end
			return false
		end
		local done = go(V3(foot.X, root.Position.Y + 1.2, foot.Z), 14, 0.7) and go(V3(foot.X, y + 1.2, foot.Z), 11, 0.7)
		if done and glass then
			-- it beats the window in first
			for _ = 1, 3 do if not on() then break end task.wait(0.22) if glass.Instance.Parent then breakIn(glass.Instance, glass.Position) end end
			task.wait(0.1)
		end
		if done and on() then
			ao.CFrame = CFrame.lookAt(Vector3.zero, -n)
			local inside = V3(foot.X, y + 1.0, foot.Z) - n * 6.4
			local t1 = os.clock()
			local slow = t0
			t0 = os.clock() - 5.6 -- (a second and a half to get through)
			go(inside, 12, 1)
			t0 = slow
			if self.state == "Climb" and flat(root.Position - inside).Magnitude > 2.5 and os.clock() - t1 > 1 then self._climbAt = os.clock() + 20 end -- it did not fit
		end
		endClimb(self, c)
	end)
end
function H.tryClimb(self, now)
	local tr = self.targetRoot
	if not tr or self.state ~= "Chase" or now < (self._climbAt or 0) or self.isAttacking or not climber(self) then return false end
	self._climbAt = now + 0.9
	local me, tp = self.root.Position, tr.Position
	local dy, d = tp.Y - me.Y, flat(tp - me).Magnitude
	local up = dy > 6.5 and d < 42
	local shut = not up and math.abs(dy) < 5 and d < 26 and (self._stuckCount or 0) >= 2 -- walls all round you: over them
	if not (up or shut) or now - (self._lastHitAt or 0) < 1 then return false end
	exclude(self)
	local foot, n, y, glass = wayUp(self, tp)
	if not foot then return false end
	if flat(foot - me).Magnitude > 13 then return false end
	self._climbAt = now + 9
	climb(self, foot, n, y, glass)
	return true
end

------------------------------------------------------------------------------------------------ waiting for you
local hidden = 0
local rooms -- furniture of the houses you can walk into: that is where they stand
local function roomNear(self, pos)
	if rooms == nil then
		rooms = {}
		local wd = workspace:FindFirstChild("WardDistricts")
		local b = wd and wd:FindFirstChild("Town") and wd.Town:FindFirstChild("Blocks")
		for _, d in ipairs(b and b:GetDescendants() or {}) do if d:IsA("Model") and d:GetAttribute("F") and d.Name:sub(1, 3) == "TF_" then rooms[#rooms + 1] = d end end
	end
	if #rooms == 0 then return nil end
	exclude(self)
	for _ = 1, 24 do
		local f = rooms[math.random(#rooms)]
		if f.Parent then
			local c = f:GetPivot().Position
			if (c - pos).Magnitude < 90 then
				local a = math.random() * math.pi * 2
				local g = Nav.snapToGround(c + V3(math.cos(a) * 4.5, 2.5, math.sin(a) * 4.5), self.model, 1, 8)
				if g and math.abs(g.Y - c.Y) < 5 and ray(g + V3(0, 3, 0), V3(0, 14, 0)) and not ray(g + V3(0, 3, 0), CFrame.Angles(0, a, 0).LookVector * 2) then
					local far = true
					for _, p in ipairs(Players:GetPlayers()) do local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") if r and (r.Position - g).Magnitude < 40 then far = false end end
					if far then return g end
				end
			end
		end
	end
end
local function stopHiding(self)
	if self._amb then self._amb = nil hidden = math.max(0, hidden - 1) end
	self.model:SetAttribute("PlayDead", nil)
	self.model:SetAttribute("Waiting", nil)
end
local function wake(self, root)
	local how = self._amb and self._amb.how
	stopHiding(self)
	if self.isDead or not self.model.Parent then return end
	if root then
		self.targetRoot, self.targetPlayer = root, Players:GetPlayerFromCharacter(root.Parent)
		self.lastSeenAt, self.lastKnownPosition = os.clock(), root.Position
	end
	if how == "dead" then
		if self.state ~= "Ragdoll" then return end
		E.unragdoll(self.model)
		self.humanoid.PlatformStand = false
		E.stand(self.model, self.root, root and root.Position - self.root.Position or self.root.CFrame.LookVector)
		self.humanoid.AutoRotate = true
		self:setState("Idle")
		self:rise()
	else
		self:setState(root and "Chase" or "Investigate")
		if not root then self.lastKnownPosition = self.lastKnownPosition or self.root.Position end
		self.nextAttackAt = os.clock() + 0.25
	end
	E.voice(self, "Combat")
	if root then E.alert(self, root) end
end
function H.hide(self)
	if self.isDead or not self.model.Parent or self.targetRoot or self._amb or hidden >= 9 then return end
	if self.state ~= "Idle" and self.state ~= "Patrol" then return end
	local how = math.random() < 0.42 and not self.config.Crawler and "dead" or "wait"
	local at = roomNear(self, self.root.Position)
	if at then
		local leg = self.model:FindFirstChild("Left Leg")
		self.root.CFrame = CFrame.new(at + V3(0, (leg and leg.Size.Y or 2) + self.root.Size.Y / 2, 0)) * CFrame.Angles(0, math.random() * math.pi * 2, 0)
	elseif how == "wait" then return end -- out in the open nobody hides standing up
	self:_cancelPathTask()
	self.waypoints, self.patrolDestination = nil, nil
	self._amb = { how = how, t = os.clock(), hp = self.humanoid.Health, stay = 70 + math.random() * 60 }
	hidden += 1
	if how == "dead" then
		self:setState("Ragdoll")
		self.animator:stopAll()
		E.ragdoll(self.model)
		self.model:SetAttribute("PlayDead", true)
		self.root.AssemblyLinearVelocity = CFrame.Angles(0, math.random() * 6.28, 0).LookVector * 4
	else
		self:setState("Ambush")
		self.model:SetAttribute("Waiting", true)
		self.humanoid.WalkSpeed = 0
		self.humanoid:MoveTo(self.root.Position)
	end
end
function H.born(self)
	if E.lobby or self.model:GetAttribute("Horde") == true or NEVER[self.enemyType] or self.config.Ability == "Burst" then return end
	for _, a in ipairs({ "Boss", "IsBoss", "Spar", "Sparring", "Campaign", "Katashiro", "NoAmbush" }) do if self.model:GetAttribute(a) then return end end
	if self.model.Name:find("Boss") or math.random() > 0.3 then return end
	task.delay(1.2, function()
		local ok, err = pcall(function()
			for _, p in ipairs(Players:GetPlayers()) do local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") if r and (r.Position - self.root.Position).Magnitude < 60 then return end end
			H.hide(self)
		end)
		if not ok then warn("[EnemyHunt] hide: " .. tostring(err)) end
	end)
end
local function watch(self, now)
	local a = self._amb
	if self.isDead or (a.how == "dead" and self.state ~= "Ragdoll") or (a.how == "wait" and self.state ~= "Ambush") then stopHiding(self) return false end
	if self.model:GetAttribute("Horde") == true then wake(self) return true end
	if self.humanoid.Health < a.hp - 0.5 then wake(self, (E.best(self, self.root.Position))) return true end
	if now < (a.at or 0) then return true end
	a.at = now + 0.2
	if a.how == "wait" then self:updateAnimation() end
	local r, _, d = E.best(self, self.root.Position)
	if r then
		local me = self.root.Position
		local rel = r.Position - me
		if math.abs(rel.Y) < 6 then
			local fl = flat(rel).Magnitude
			local away = flat(rel).Magnitude > 0.1 and r.CFrame.LookVector:Dot(-flat(rel).Unit) < -0.1 -- your back is turned
			local reach = a.how == "dead" and (away and 14 or 7.5) or (away and 17 or 12)
			if fl < reach then
				exclude(self)
				if fl < 5 or not ray(me + V3(0, 1.2, 0), rel) then
					if a.how == "wait" then self.root.CFrame = CFrame.lookAt(me, V3(r.Position.X, me.Y, r.Position.Z)) end
					wake(self, r)
					return true
				end
			end
		end
		-- (a voice from the room, when there are voices)
		if a.how == "wait" and #H.LURE > 0 and d > 16 and d < 60 and now > (a.voice or 0) then
			a.voice = now + 14 + math.random() * 10
			local s = Instance.new("Sound")
			s.SoundId, s.Volume, s.RollOffMaxDistance, s.RollOffMinDistance = H.LURE[math.random(#H.LURE)], 0.9, 75, 8
			s.Parent = self.root
			s:Play()
			game:GetService("Debris"):AddItem(s, 9)
		end
	end
	if now - a.t > a.stay then wake(self) end -- nobody came: it goes looking
	return true
end

------------------------------------------------------------------------------------------------ every step of EnemyBrain:update. true: nothing else this time
function H.update(self, now)
	if self.state == "Climb" then return true end
	if self._amb then return watch(self, now) end
	if self.state == "Chase" then return H.tryClimb(self, now)
	elseif self.state == "Investigate" and self.lastKnownPosition then
		if self._legPos ~= self.lastKnownPosition then self._legPos, self._legAt = self.lastKnownPosition, now
		elseif now - self._legAt > 10 and (self.lastKnownPosition - self.root.Position).Magnitude > 4 then self.lastKnownPosition = self.root.Position end -- it does not get there
		sniff(self, now)
	end
	return false
end
return H

-- (swarm 3) Jan 2 2027
