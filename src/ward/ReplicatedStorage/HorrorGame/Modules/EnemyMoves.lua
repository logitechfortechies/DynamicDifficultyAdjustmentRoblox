--!nocheck
-- EnemyMoves (ReplicatedStorage.HorrorGame.Modules, used by EnemyBrain on the server) - Dec 25 2026
-- What the dead do besides walking up to you: EnemyTraits says which kind does what.
--   stalk    it follows you from far away, stands still when you look, comes closer when you do not, and picks its moment
--   freeze   some never move while you look at them
--   leap     from a run, over ten to eighteen studs; it goes down on its knees first, so you see it coming
--   swing    combos, blows that hang in the air a moment, one blow and away
--   grab     from behind, dragging you off, throwing you
--   can      whistle, throw, raise, flash, charge
local Players, RunService, CollectionService, Debris = game:GetService("Players"), game:GetService("RunService"), game:GetService("CollectionService"), game:GetService("Debris")
local RS = game:GetService("ReplicatedStorage")
local HG = RS:WaitForChild("HorrorGame")
local Nav = require(script.Parent:WaitForChild("NavHelper"))
local Traits = require(script.Parent:WaitForChild("EnemyTraits"))
local M = {}
local V3 = Vector3.new
local E = {} -- what EnemyBrain lends: registry, director, sound, dmgDir, voice, lobby
function M.bind(t) for k, v in pairs(t) do E[k] = v end end
local SND = { whistle = "rbxassetid://9117260209", camera = "rbxassetid://9113674022", throw = "rbxassetid://9114446852", roar = "rbxassetid://9113985604", hit = "rbxassetid://9117969687" }
local function flat(v) return V3(v.X, 0, v.Z) end
local function unit(v) return v.Magnitude > 0.05 and v.Unit or V3(0, 0, -1) end

if RunService:IsServer() then
	-- the client says when its hands are busy with a magazine: a good moment for them
	task.spawn(function()
		local remotes = HG:WaitForChild("Remotes")
		local r = remotes:FindFirstChild("HandsBusy") or Instance.new("RemoteEvent")
		r.Name, r.Parent = "HandsBusy", remotes
		local last = {}
		r.OnServerEvent:Connect(function(p, on)
			if os.clock() - (last[p] or 0) < 0.1 then return end
			last[p] = os.clock()
			if p.Character then p.Character:SetAttribute("Reloading", on == true or nil) end
		end)
		Players.PlayerRemoving:Connect(function(p) last[p] = nil end)
	end)
end

local rp = RaycastParams.new()
rp.FilterType, rp.RespectCanCollide = Enum.RaycastFilterType.Exclude, true
local function world(a, d) -- walls only
	local ex = {}
	for _, n in ipairs({ "Enemies", "Allies", "AllyFX", "SpellFx", "DroppedBags", "DestructionFX" }) do local f = workspace:FindFirstChild(n) if f then ex[#ex + 1] = f end end
	for _, p in ipairs(Players:GetPlayers()) do if p.Character then ex[#ex + 1] = p.Character end end
	rp.FilterDescendantsInstances = ex
	return workspace:Raycast(a, d, rp)
end
local function sees(a, b) return world(a, b - a) == nil end
-- is anybody looking at it?
local function watched(self, now)
	if now < (self._watchAt or 0) then return self._watched end
	self._watchAt = now + 0.18
	local me = self.root.Position + V3(0, 1.2, 0)
	self._watched = false
	for _, p in ipairs(Players:GetPlayers()) do
		local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if r then
			local to = me - r.Position
			if to.Magnitude < 85 and flat(r.CFrame.LookVector):Dot(unit(flat(to))) > 0.62 and sees(r.Position + V3(0, 1.6, 0), me) then self._watched = true break end
		end
	end
	return self._watched
end
local function humOf(root) return root and root.Parent and root.Parent:FindFirstChildOfClass("Humanoid") end
-- hurt, reloading or held by somebody else
local function weak(root)
	local c = root.Parent
	local h = humOf(root)
	return c:GetAttribute("Reloading") == true or c:GetAttribute("IsGrabbed") == true or (h and h.Health < h.MaxHealth * 0.35)
end
local function hurt(self, root, amount, kind)
	local h = humOf(root)
	if not h or h.Health <= 0 or h.Parent:GetAttribute("HeatInvuln") == true then return end
	local d = amount * (self._weakArm or 1) * (tonumber(h.Parent:GetAttribute("DDA_DamageScale")) or 1)
	h:TakeDamage(d)
	E.sound(self.root, self.config.AttackSounds and self.config.AttackSounds.hit or SND.hit, 0.95, 0.9, 1.1)
	E.dmgDir(h.Parent, self.root.Position, d, kind or "melee")
end
-- throws somebody: on the body's own computer, so it works for players too
local function push(root, vel, sec)
	local a = Instance.new("Attachment")
	a.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0, lv.MaxForce, lv.VectorVelocity, lv.RelativeTo = a, 2.4e5, vel, Enum.ActuatorRelativeTo.World
	lv.Parent = root
	Debris:AddItem(lv, sec)
	Debris:AddItem(a, sec + 0.1)
end
local function still(self)
	self.humanoid.WalkSpeed = 0
	self.humanoid:MoveTo(self.root.Position)
end
local function dropPath(self) self:_cancelPathTask() self.waypoints, self.currentPath = nil, nil end

------------------------------------------------------------------------------------------------ born
function M.born(self)
	local m = self.model
	for _, a in ipairs({ "Boss", "IsBoss", "Spar", "Sparring" }) do if m:GetAttribute(a) then return end end
	if m.Name:find("Boss") then return end
	local t = Traits.of(m)
	self.T = t
	self._quiet, self._ears = t.quiet, t.ears
	-- its own numbers over those of its type
	local over = {}
	if t.sight then over.SightRange = (self.config.SightRange or 45) * t.sight end
	if t.ears then over.HearingRange = (self.config.HearingRange or 85) * t.ears end
	if t.grab and (self.config.GrabChance or 0) > 0 then over.GrabChance = math.max(t.grab[1], self.config.GrabChance > 0.3 and self.config.GrabChance or 0) end
	self.config = setmetatable(over, { __index = self.config })
	self._leapAt, self._canAt = 0, 0
	self._beat = math.random() * 3
end

------------------------------------------------------------------------------------------------ how fast
local function pace(self, now, d)
	local t, k = self.T, 1
	if self.state == "Chase" then
		k = t.pace or 1
		if t.burst then
			local b = t.burst
			local at = (now + self._beat) % (b[1] + b[2])
			k *= at < b[1] and b[3] or b[4]
		end
		if now < (self._rushUntil or 0) then k = math.max(k, t.rush or 1.5) end
		if d and d < 32 and weak(self.targetRoot) then k *= 1.22 end
	end
	return k
end

------------------------------------------------------------------------------------------------ stalking
-- a place close by that the one it follows cannot see
local function cover(self, tr, near, far)
	local eye, me = tr.Position + V3(0, 1.6, 0), self.root.Position
	local best, bs
	for i = 0, 11 do
		local a = i * math.pi / 6 + math.random() * 0.4
		local p = me + V3(math.cos(a), 0, math.sin(a)) * (near + math.random() * (far - near))
		if not sees(eye, p + V3(0, 1, 0)) then
			local d = (p - tr.Position).Magnitude
			local s = -math.abs(d - 24) - (p - me).Magnitude * 0.4 + math.random() * 3
			if d > 9 and (not bs or s > bs) then
				local g = Nav.snapToGround(p + V3(0, 0.5, 0), self.model, 1.5, 9)
				if g and math.abs(g.Y - (me.Y - 3)) < 5 then best, bs = g + V3(0, 2.4, 0), s end
			end
		end
	end
	return best
end
local function riding(root) return root and root.Parent and root.Parent:GetAttribute("InVehicle") == true end
function M.wantStalk(self, now)
	local t = self.T
	if not t or not t.stalk or E.lobby or self._stalk or self.state == "Chase" or self.state == "Attack" or self.state == "Surround" then return false end
	if now < (self._stalkAgain or 0) or self.model:GetAttribute("Horde") == true or not self.targetPlayer or riding(self.targetRoot) then return false end
	self._stalkAgain = now + 30
	if (self.targetRoot.Position - self.root.Position).Magnitude < 13 or now - (self._lastHitAt or 0) < 5 or math.random() > t.stalk then return false end
	self._stalk = { t = now, till = now + 16 + math.random() * 20, gap = 26 + math.random() * 10, nerve = 1.2 + math.random() * 2.2 }
	dropPath(self)
	self:setState("Stalk")
	return true
end
local function strike(self, now, dash)
	self._stalk, self._hideTo = nil, nil
	self._stalkAgain = now + 40
	self:leaveFootwork()
	dropPath(self)
	self:setState("Chase")
	if dash then self._rushUntil = now + 2.8 end
	self._leapAt = math.min(self._leapAt or 0, now + 0.6)
	self._quietUntil = self.T.quiet and now + 2 or nil
end
local function stone(self, on) -- not a finger moves
	if self.model:GetAttribute("Frozen") ~= on then self.model:SetAttribute("Frozen", on) end
end
local function stalk(self, now)
	local s, t = self._stalk, self.T
	if not s then self:setState(self.targetRoot and "Chase" or "Idle") return true end
	if now >= (s.look or 0) then s.look = now + 0.3 self:updatePerception() if self.state ~= "Stalk" then self._stalk = nil return true end end
	local tr = self.targetRoot
	local h = humOf(tr)
	if not tr or not tr.Parent or not h or h.Health <= 0 or now - (self.lastSeenAt or 0) > 9 then
		self._stalk, self._hideTo = nil, nil
		self:setState(self.lastKnownPosition and "Investigate" or "Idle")
		return true
	end
	local to = flat(self.root.Position - tr.Position)
	local d = to.Magnitude
	local back = flat(tr.CFrame.LookVector):Dot(unit(to)) < -0.15
	-- the moment
	if (self._lastHitAt or 0) > s.t or d < 8 or riding(tr) then strike(self, now, true) return true end
	if (back and d < 17) or (weak(tr) and d < 28) or now > s.till then strike(self, now, true) E.voice(self, "Combat") return true end
	if now > (s.mates or 0) then
		s.mates = now + 0.8
		for _, b in pairs(E.registry) do if b ~= self and b.targetRoot == tr and not b.isDead and (b.state == "Attack" or b.state == "Grab") then strike(self, now, true) return true end end
	end
	if watched(self, now) then
		s.seen = s.seen or now
		if not t.watched and now - s.seen > s.nerve and not self._hideTo and now > (s.hideAgain or 0) then
			self._hideTo = cover(self, tr, 6, 20)
			s.hideAgain = now + 5
		end
		if self._hideTo then
			if flat(self._hideTo - self.root.Position).Magnitude < 3.5 or now - s.seen > 7 then self._hideTo = nil else self._pace = 1.35 self:moveToward(self._hideTo, true) return true end
		end
		self._pace = 1
		still(self)
		if t.watched then stone(self, true) else self:faceTarget() end
	else
		s.seen, self._hideTo = nil, nil
		stone(self, nil)
		local gap = math.max(9, s.gap - (now - s.t) * 0.7)
		if d > gap then
			self._pace = t.watched and 1.5 or 1.05
			self:moveToward(tr.Position, true)
		else
			self._pace = 1
			still(self)
			self:faceTarget()
		end
	end
	return true
end

------------------------------------------------------------------------------------------------ not while you look
local turn = setmetatable({}, { __mode = "k" }) -- whose turn it is, for each one they hunt
local function freeze(self, now, d)
	local t = self.T
	local on = t.watched and d > 8 and d < 48 and now - (self._lastHitAt or 0) > 2 and now > (self._freeAt or 0) and watched(self, now)
	if on then
		self._frozenAt = self._frozenAt or now
		-- it cannot stand it for ever, but of a group only one at a time moves while you look
		local tr = self.targetRoot
		if now - self._frozenAt > (t.hold or 3) and now > (turn[tr] or 0) then
			turn[tr] = now + 3 + math.random()
			self._frozenAt, self._freeAt, on = nil, now + 1.4 + math.random() * 0.8, false
		end
	else self._frozenAt = nil end
	stone(self, on or nil)
	if on then still(self) return true end
	if t.watched and d > 10 and not self._watched then self._pace = (self._pace or 1) * 1.45 end
	return false
end

------------------------------------------------------------------------------------------------ the leap
local G = 78
local function leap(self, now, tr, d)
	local root, hum, cfg = self.root, self.humanoid, self.config
	if not E.director.requestAttack(self.model) then self._leapAt = now + 1 return false end
	self._leapAt = now + 7 + math.random() * 6
	dropPath(self)
	self:setState("Leap")
	self.model:SetAttribute("Pose", "coil")
	still(self)
	self:faceTarget()
	E.voice(self, "Combat")
	local function on() return self.state == "Leap" and not self.isDead and self.model.Parent end
	task.spawn(function()
		local t0 = os.clock()
		while on() and os.clock() - t0 < 0.45 do self:faceTarget() task.wait(0.05) end
		local hitIt = false
		if on() and tr.Parent then
			self.model:SetAttribute("Pose", "leap")
			local aim = tr.Position + flat(tr.AssemblyLinearVelocity) * 0.3
			local go = flat(aim - root.Position)
			local dist = math.clamp(go.Magnitude, 5, 20)
			local dir = unit(go)
			local sec = math.clamp(dist / 34, 0.34, 0.6)
			local dy = math.clamp(tr.Position.Y - root.Position.Y, -4, 4)
			local vy = (dy + 0.5 * G * sec * sec) / sec
			self:leaveFootwork(true)
			hum.PlatformStand = true
			pcall(root.SetNetworkOwner, root, nil) -- the server flies it, or it lands in two places
			local att = Instance.new("Attachment")
			att.Parent = root
			local lv = Instance.new("LinearVelocity")
			lv.Attachment0, lv.MaxForce, lv.RelativeTo = att, 1e6, Enum.ActuatorRelativeTo.World
			lv.Parent = root
			local ao = Instance.new("AlignOrientation")
			ao.Mode, ao.Attachment0, ao.MaxTorque, ao.Responsiveness, ao.CFrame = Enum.OrientationAlignmentMode.OneAttachment, att, 1e6, 40, CFrame.lookAt(Vector3.zero, dir)
			ao.Parent = root
			local close
			local plr = Players:GetPlayerFromCharacter(tr.Parent)
			local parried = false
			if plr and _G.OpenParryWindow then close = _G.OpenParryWindow(plr, function() parried, close = true, nil end, self.model) end
			local s = os.clock()
			while on() and not parried do
				local at = os.clock() - s
				if at > sec + 0.2 then break end
				lv.VectorVelocity = dir * (dist / sec) + V3(0, vy - G * at, 0)
				if tr.Parent and (tr.Position - root.Position).Magnitude < 4.2 then hitIt = true break end
				if at > 0.08 and world(root.Position, dir * 2.4) then break end
				if at > sec * 0.6 and world(root.Position, V3(0, -2.6, 0)) then break end
				RunService.Heartbeat:Wait()
			end
			if on() and not parried and not hitIt and tr.Parent and (tr.Position - root.Position).Magnitude < 5.2 then hitIt = true end
			if close then close() end
			lv:Destroy() ao:Destroy() att:Destroy()
			hum.PlatformStand = false
			if on() then
				hum:ChangeState(Enum.HumanoidStateType.Running)
				root.AssemblyLinearVelocity = dir * 4
			end
			if parried and not self.isDead and self.state == "Leap" then
				self.model:SetAttribute("Pose", nil)
				E.director.releaseAttack(self.model)
				self:enterStagger()
				return
			end
			if hitIt and on() then
				hurt(self, tr, (cfg.AttackDamage or 12) * 1.15)
				push(tr, dir * 24 + V3(0, 5, 0), 0.14)
			end
		end
		if on() then
			self.model:SetAttribute("Pose", "land")
			task.wait(hitIt and 0.45 or 0.85)
		end
		self.model:SetAttribute("Pose", nil)
		E.director.releaseAttack(self.model)
		if on() then
			hum.AutoRotate = true
			self.nextAttackAt, self.nextRepathAt = os.clock() + (hitIt and 1.1 or 0.5), 0
			self:setState(self.targetRoot and "Chase" or "Idle")
			if hitIt then M.after(self) end
		end
	end)
	return true
end

------------------------------------------------------------------------------------------------ the blow (EnemyBrain:tryAttack)
function M.swing(self)
	local cfg, t = self.config, self.T
	local w, r = cfg.AttackWindup or 0.42, cfg.AttackRecovery or 0.65
	if t and (self._blows or 0) > 0 then
		self._blows -= 1
		return { w = w * 0.66, r = r * 0.6, d = 0.7, hold = 0, speed = 1.5 }
	end
	self._blows = nil
	if t and t.combo and math.random() < t.combo[1] then
		self._blows = t.combo[2] - 1
		return { w = w, r = r * 0.55, d = 0.8, hold = 0, speed = 1.1 }
	end
	if t and t.feint and self.targetPlayer and math.random() < t.feint then return { w = w, r = r, d = 1.1, hold = 0.3 + math.random() * 0.35, speed = 1 } end
	return { w = w, r = r, d = 1, hold = 0, speed = 1 }
end
function M.play(self, track, mv)
	if not track then return end
	pcall(track.AdjustSpeed, track, mv.speed)
	if mv.hold > 0 then -- the arm hangs in the air a moment
		local token = self._attackToken
		task.delay(mv.w * 0.6, function()
			if self._attackToken ~= token or not self.isAttacking then return end
			track:AdjustSpeed(0.04)
			task.wait(mv.hold)
			if track.IsPlaying then track:AdjustSpeed(1.5) end
		end)
	end
end
function M.rest(self, sec)
	if (self._blows or 0) > 0 and self.targetRoot and (self.targetRoot.Position - self.root.Position).Magnitude < (self.config.AttackRange or 5) + 2.5 then return 0.02 end
	self._blows = nil
	if self.targetRoot and self.targetRoot.Parent and weak(self.targetRoot) then return sec * 0.62 end
	return sec * (0.85 + math.random() * 0.3)
end
function M.landed(self, hum)
	local t = self.T
	if t and t.bite == "leg" then
		-- (BodyHealth) it goes for your legs: they are done sooner than the rest of you
		local ok, Body = pcall(require, script.Parent:FindFirstChild("BodyHealth"))
		if ok and Body and Body.hit then pcall(Body.hit, hum.Parent, hum, math.random() < 0.5 and "LegL" or "LegR", 14) end
	end
end
-- the blow is over: some do not stay for yours
function M.after(self)
	local t = self.T
	local tr = self.targetRoot
	if not t or not t.hitrun or (self._blows or 0) > 0 or not tr or self.isDead or math.random() > t.hitrun or self.model:GetAttribute("Horde") == true then return end
	local p = cover(self, tr, 12, 26)
	if not p then
		local away = unit(flat(self.root.Position - tr.Position))
		p = Nav.snapToGround(self.root.Position + CFrame.Angles(0, (math.random() - 0.5) * 1.6, 0):VectorToWorldSpace(away) * 18 + V3(0, 1, 0), self.model, 2, 10)
		p = p and p + V3(0, 2.4, 0)
	end
	if not p then return end
	dropPath(self)
	self._leave = { p = p, till = os.clock() + 2.2 + math.random() * 1.2 }
	self:setState("Leave")
end
local function leave(self, now)
	local l = self._leave
	if self.state ~= "Leave" then self._leave = nil return false end
	if now > l.till or flat(l.p - self.root.Position).Magnitude < 4 then
		self._leave = nil
		self._role, self._roleOf = nil, nil -- it comes back another way
		self._leapAt = math.min(self._leapAt or 0, now + 0.8)
		self:setState(self.targetRoot and "Chase" or "Idle")
		return true
	end
	self._pace = 1.4
	self:moveToward(l.p, true)
	return true
end

------------------------------------------------------------------------------------------------ the grab
function M.grabChance(self)
	local t, base = self.T, self.config.GrabChance or 0
	local tr = self.targetRoot
	if t and t.grab and tr then
		local back = flat(tr.CFrame.LookVector):Dot(unit(flat(self.root.Position - tr.Position))) < -0.2
		if back then base += t.grab[2] end
		if tr.Parent:GetAttribute("Reloading") == true then base += 0.15 end
	end
	return base
end
function M.grabbed(self, player)
	local t = self.T
	local style = t and t.grab and t.grab[3]
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root or style == "hold" or not style then return end
	if style == "drag" then
		-- away from your people, into the next dark corner
		local dir = -flat(self.root.CFrame.LookVector)
		local mates, n = Vector3.zero, 0
		for _, p in ipairs(Players:GetPlayers()) do
			local r = p ~= player and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if r and (r.Position - root.Position).Magnitude < 90 then mates += r.Position n += 1 end
		end
		if n > 0 then dir = flat(self.root.Position - mates / n) end
		dir = unit(dir)
		local att = Instance.new("Attachment")
		att.Parent = self.root
		local lv = Instance.new("LinearVelocity")
		lv.Attachment0, lv.RelativeTo, lv.VelocityConstraintMode, lv.MaxForce = att, Enum.ActuatorRelativeTo.World, Enum.VelocityConstraintMode.Plane, 9e4
		lv.PrimaryTangentAxis, lv.SecondaryTangentAxis, lv.PlaneVelocity = Vector3.xAxis, Vector3.zAxis, Vector2.zero
		lv.Parent = self.root
		task.spawn(function()
			while self.isGrabbing and self.grabTarget == player and not self.isDead and lv.Parent do
				local me = self.root.Position
				local ok = nil
				for _, a in ipairs({ 0, 35, -35, 75, -75, 120, -120 }) do -- round what is in the way
					local v = CFrame.Angles(0, math.rad(a), 0):VectorToWorldSpace(dir)
					if not world(me, v * 5) and world(me + v * 4, V3(0, -7, 0)) then ok = v break end
				end
				lv.PlaneVelocity = ok and Vector2.new(ok.X, ok.Z) * 6.5 or Vector2.zero
				if ok then dir = ok end
				task.wait(0.15)
			end
			lv:Destroy() att:Destroy()
		end)
	elseif style == "throw" then
		task.delay(1.15, function()
			if not (self.isGrabbing and self.grabTarget == player) or self.isDead then return end
			-- where there is room
			local look = unit(flat(self.root.CFrame.LookVector))
			local best, bd = look, 0
			for _, a in ipairs({ 0, 40, -40, 90, -90, 180 }) do
				local v = CFrame.Angles(0, math.rad(a), 0):VectorToWorldSpace(look)
				local h = world(self.root.Position, v * 24)
				local dd = h and h.Distance or 24
				if dd > bd + 3 then best, bd = v, dd end
			end
			self.model:SetAttribute("Pose", "heave")
			self:releaseGrab(false)
			push(root, best * 46 + V3(0, 20, 0), 0.24)
			hurt(self, root, 11, "melee")
			self.nextAttackAt = os.clock() + 1.6
			task.delay(0.5, function() if self.model:GetAttribute("Pose") == "heave" then self.model:SetAttribute("Pose", nil) end end)
		end)
	end
end

------------------------------------------------------------------------------------------------ what only some can do
local CAN = {}
local fx
local function client(p, ...) fx = fx or HG.Remotes:FindFirstChild("AnomalyFX") if fx then fx:FireClient(p, ...) end end
-- runs f while the state lasts; sec = how long it is busy
local function act(self, pose, sec, f)
	dropPath(self)
	self:setState("Special")
	self.model:SetAttribute("Pose", pose)
	still(self)
	self:faceTarget()
	local function on() return self.state == "Special" and not self.isDead and self.model.Parent ~= nil end
	task.spawn(function()
		local ok, err = pcall(f, on)
		if not ok then warn("[EnemyMoves] " .. pose .. ": " .. tostring(err)) end
		self.model:SetAttribute("Pose", nil)
		if on() then
			self:leaveFootwork()
			self.nextRepathAt = 0
			self:setState(self.targetRoot and "Chase" or "Idle")
		end
	end)
	return true
end
local function waitOn(on, sec, each) local t0 = os.clock() while on() and os.clock() - t0 < sec do if each then each() end task.wait(0.05) end return on() end

function CAN.whistle(self, now, tr, d) -- the policeman: everybody comes
	if d < 12 or d > 60 then return false end
	self._canAt = now + 24 + math.random() * 10
	return act(self, "whistle", 1.2, function(on)
		if not waitOn(on, 0.35) then return end
		E.sound(self.model:FindFirstChild("Head") or self.root, SND.whistle, 1.6, 0.82, 0.92)
		local at = tr.Position
		if _G.ReportEnemyNoise then _G.ReportEnemyNoise(at, 100) end
		for _, b in pairs(E.registry) do
			if b ~= self and not b.isDead and not b.targetRoot and b.root and (b.root.Position - at).Magnitude < 120 and (b.state == "Idle" or b.state == "Patrol" or b.state == "Investigate") then
				b.lastKnownPosition, b._calledAt, b._searchLeft, b._searchPauseUntil, b.patrolDestination = at, os.clock(), nil, nil, nil
				b:_cancelPathTask()
				b.waypoints = nil
				b:setState("Investigate")
			end
		end
		for _, p in ipairs(Players:GetPlayers()) do local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") if r and (r.Position - at).Magnitude < 60 then client(p, "whistle") end end
		waitOn(on, 0.7)
	end)
end
function CAN.throw(self, now, tr, d) -- the worker his hammer, the cook his knife
	if d < 13 or d > 42 or not sees(self.root.Position + V3(0, 1.8, 0), tr.Position + V3(0, 1, 0)) then return false end
	self._canAt = now + 8 + math.random() * 5
	return act(self, "throw", 1.1, function(on)
		if not waitOn(on, 0.62, function() self:faceTarget() end) or not tr.Parent then return end
		local src = HG:FindFirstChild("InspectModels") and HG.InspectModels:FindFirstChild(self.T.item or "Hammer")
		local item = src and src:Clone() or Instance.new("Model")
		local hand = self.model:FindFirstChild("Right Arm") or self.root
		local from = (hand.CFrame * CFrame.new(0, -0.8, -0.6)).Position
		for _, x in ipairs(item:GetDescendants()) do
			if x:IsA("BasePart") then x.Anchored, x.CanCollide, x.CanQuery, x.CanTouch, x.CastShadow = true, false, false, false, false
			elseif x:IsA("LuaSourceContainer") or x:IsA("Light") or x:IsA("ParticleEmitter") then x:Destroy() end
		end
		local _, size = item:GetBoundingBox()
		if size.Magnitude > 0.1 then item:ScaleTo(item:GetScale() * math.clamp(1.5 / math.max(size.X, size.Y, size.Z), 0.3, 4)) end
		item.Name = "ThrownItem"
		item:PivotTo(CFrame.new(from))
		item.Parent = workspace:FindFirstChild("AllyFX") or workspace
		Debris:AddItem(item, 8)
		E.sound(self.root, SND.throw, 0.7, 1.2, 1.4)
		local sec = math.clamp(d / 62, 0.25, 0.75)
		local aim = tr.Position + flat(tr.AssemblyLinearVelocity) * sec * 0.7 + V3(0, 0.4, 0)
		local g = 58
		local v = (aim - from) / sec + V3(0, 0.5 * g * sec, 0)
		task.spawn(function()
			local pos, t0, spin = from, os.clock(), 0
			local victim = nil
			while item.Parent and os.clock() - t0 < 2.4 do
				local dt = RunService.Heartbeat:Wait()
				v -= V3(0, g * dt, 0)
				local step = v * dt
				local h = world(pos, step)
				for _, p in ipairs(Players:GetPlayers()) do
					local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
					if r and math.abs(r.Position.Y + 0.4 - pos.Y) < 3 and flat(r.Position - pos).Magnitude < 1.7 then victim = r end
				end
				if not victim and tr.Parent and (tr.Position - pos).Magnitude < 2.2 then victim = tr end
				if victim or h then if h and not victim then pos = h.Position end break end
				pos += step
				spin += dt * 17
				item:PivotTo(CFrame.lookAt(pos, pos + unit(flat(v))) * CFrame.Angles(-spin, 0, 0))
			end
			if victim and not self.isDead then hurt(self, victim, 13, "thrown") item:Destroy()
			elseif item.Parent then E.sound(item:FindFirstChildWhichIsA("BasePart", true) or self.root, SND.hit, 0.5, 1.3, 1.5) Debris:AddItem(item, 3) end
		end)
		waitOn(on, 0.45)
	end)
end
function CAN.raise(self, now, tr, d) -- the doctor: one more patient
	if d < 9 or not _G.TLN_RaiseCorpse then return false end
	self._canAt = now + 1.5
	local best, bd
	for _, c in ipairs(CollectionService:GetTagged("Corpse")) do
		local t = c:IsDescendantOf(workspace) and (c:FindFirstChild("Torso") or c:FindFirstChild("UpperTorso"))
		if t and not c:GetAttribute("Drained") and not c:GetAttribute("Crumbling") and not c:GetAttribute("Yomigaeri") and not c:GetAttribute("Treated") then
			local x = (t.Position - self.root.Position).Magnitude
			if x < 26 and (not bd or x < bd) then best, bd = c, x end
		end
	end
	if not best then return false end
	self._canAt = now + 20 + math.random() * 8
	best:SetAttribute("Treated", true)
	return act(self, nil, 7, function(on)
		local t = best:FindFirstChild("Torso") or best:FindFirstChild("UpperTorso")
		self:leaveFootwork()
		self._pace = 1.3
		if not waitOn(on, 4, function() if t.Parent and flat(t.Position - self.root.Position).Magnitude > 3.6 then self:moveToward(V3(t.Position.X, self.root.Position.Y, t.Position.Z), true) self:updateAnimation() end end) then return end
		if not t.Parent or flat(t.Position - self.root.Position).Magnitude > 6 then return end
		still(self)
		self.model:SetAttribute("Pose", "kneel")
		if waitOn(on, 1.9) and best.Parent then _G.TLN_RaiseCorpse(best) end
		waitOn(on, 0.3)
	end)
end
function CAN.flash(self, now, tr, d) -- the tourist: smile
	if d < 9 or d > 44 or not watched(self, now) then return false end
	self._canAt = now + 17 + math.random() * 6
	return act(self, "camera", 1.6, function(on)
		E.sound(self.model:FindFirstChild("Head") or self.root, SND.camera, 1.2, 1, 1)
		if not waitOn(on, 0.95, function() self:faceTarget() end) then return end
		local eye = self.root.Position + V3(0, 1.8, 0)
		for _, p in ipairs(Players:GetPlayers()) do
			local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if r then
				local to = eye - r.Position
				if to.Magnitude < 46 and flat(r.CFrame.LookVector):Dot(unit(flat(to))) > 0.2 and sees(r.Position + V3(0, 1.6, 0), eye) then client(p, "flash", eye) end
			end
		end
		if _G.ReportEnemyNoise and tr.Parent then _G.ReportEnemyNoise(tr.Position, 70) end
		waitOn(on, 0.5)
	end)
end
function CAN.charge(self, now, tr, d) -- the big one: straight at you, through what is in the way
	if d < 15 or d > 46 or math.abs(tr.Position.Y - self.root.Position.Y) > 5 then return false end
	self._canAt = now + 12 + math.random() * 7
	return act(self, "brace", 3, function(on)
		E.sound(self.root, SND.roar, 1.5, 0.62, 0.72)
		if not waitOn(on, 0.95, function() self:faceTarget() end) or not tr.Parent then return end
		self.model:SetAttribute("Pose", "charge")
		local dir = unit(flat(tr.Position - self.root.Position))
		self:leaveFootwork()
		local done, t0 = {}, os.clock()
		local wall = false
		while on() and os.clock() - t0 < 1.7 do
			self.humanoid.WalkSpeed = 31 * (self._limp or 1)
			self.humanoid:MoveTo(self.root.Position + dir * 14)
			self:updateAnimation()
			local h = world(self.root.Position, dir * 4.5)
			if h and math.abs(h.Normal.Y) < 0.5 then
				if _G.TLN_HitTown then pcall(_G.TLN_HitTown, h.Instance, 1400, h.Position) end
				if os.clock() - t0 > 0.25 then
					task.wait(0.06)
					if world(self.root.Position, dir * 4.5) then wall = true break end -- it held
				end
			end
			local folder = workspace:FindFirstChild("Allies")
			local list = {}
			for _, p in ipairs(Players:GetPlayers()) do list[#list + 1] = p.Character end
			for _, m in ipairs(folder and folder:GetChildren() or {}) do list[#list + 1] = m end
			for _, m in ipairs(list) do
				local r = m:FindFirstChild("HumanoidRootPart")
				if r and not done[m] and (r.Position - self.root.Position).Magnitude < 6 then
					done[m] = true
					hurt(self, r, (self.config.AttackDamage or 28) * 1.1)
					local side = unit(flat(r.Position - self.root.Position))
					push(r, (dir * 0.8 + side * 0.6).Unit * 44 + V3(0, 16, 0), 0.2)
				end
			end
			task.wait(0.05)
		end
		still(self)
		self.model:SetAttribute("Pose", wall and "dazed" or nil)
		waitOn(on, wall and 1.8 or 0.5)
	end)
end

------------------------------------------------------------------------------------------------ every step of EnemyBrain:update. true: nothing else this time
function M.update(self, now)
	local t = self.T
	if not t or self.isDead then return false end
	local st = self.state
	if st == "Leap" or st == "Special" then return true end
	if self._leave then local r = leave(self, now) if r then self:updateAnimation() return true end end
	if st == "Stalk" then stalk(self, now) self:updateAnimation() return true end
	if self._stalk then self._stalk, self._hideTo = nil, nil end -- something else happened to it
	if st ~= "Chase" or not self.targetRoot or not self.targetRoot.Parent then
		if self.model:GetAttribute("Frozen") then self.model:SetAttribute("Frozen", nil) end
		self._pace = 1
		return false
	end
	local tr = self.targetRoot
	local d = (tr.Position - self.root.Position).Magnitude
	self._pace = pace(self, now, d)
	if not self._met then self._met = true self._leapAt, self._canAt = now + 0.4 + math.random() * 1.6, now + 0.5 + math.random() * 1.4 end
	if self.model:GetAttribute("Horde") == true then return false end
	if riding(tr) and t.can ~= "whistle" then stone(self, nil) return false end -- somebody in a car: just run after it
	if freeze(self, now, d) then
		self:updatePerception()
		self:updateAnimation()
		return true
	end
	if t.can and now > self._canAt and not self.isAttacking and now - (self.lastSeenAt or 0) < 1.5 and not self.config.PinnedUntil then
		local ok, r = pcall(CAN[t.can], self, now, tr, d)
		if not ok then warn("[EnemyMoves] " .. t.can .. ": " .. tostring(r)) self._canAt = now + 10 elseif r then return true end
	end
	if t.leap and now > self._leapAt and not self.isAttacking and d > 8.5 and d < 18.5 and now - (self.lastSeenAt or 0) < 1 and math.abs(tr.Position.Y - self.root.Position.Y) < 4.5 then
		if math.random() > t.leap then self._leapAt = now + 1.6
		elseif self.humanoid.FloorMaterial ~= Enum.Material.Air and Nav.hasDirectClearance(self.root.Position, tr.Position, self._agentRadius or 2, 2.5, self.model) then
			if leap(self, now, tr, d) then return true end
		end
	end
	return false
end
return M
