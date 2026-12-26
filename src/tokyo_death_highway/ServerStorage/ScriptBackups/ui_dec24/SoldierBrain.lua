--!nocheck
-- SoldierBrain (ServerStorage, Dec 24 2026): human soldiers who can point a gun at you.
-- A squad stands off first (aims and shouts). Gun away and walk up = you can talk. Shoot, or push in with a gun out = they
-- fight: burst fire from cover, duck, reload behind it, one goes around the side, they move up when they lose you, and
-- they shoot the dead too. Shots are real rays, so cars, walls and barriers stop them.
--   local sq = SB.squad({ army = "Union", at = { CFrame, ... }, stance = "standoff"|"hostile", leash = 60,
--       onTalk = function(player, sq) end, onHostile = function(player, sq) end, onWiped = function(sq) end })
--   sq:makeHostile(player)   sq:toAllies(tag)   sq:destroy()   sq.alive
local Players, RS, SS = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
local HG = RS:WaitForChild("HorrorGame")
local Modules, Remotes = HG:WaitForChild("Modules"), HG:WaitForChild("Remotes")
local Army = require(Modules:WaitForChild("ArmyData"))
local LocalAnimations = require(Modules:WaitForChild("LocalAnimations"))
local Nav = require(Modules:WaitForChild("NavHelper"))
local LocoBlend = require(Modules:WaitForChild("LocoBlend"))
local NpcGun = require(SS:WaitForChild("NpcGun")) -- the players' guns in a soldier's hands
local WeaponModels = HG:WaitForChild("WeaponModel")
local shot = Remotes:WaitForChild("AllyShot", 20)
local SB = { squads = {} }

local function pick(t) return t[math.random(1, #t)] end
local function flat(v) return Vector3.new(v.X, 0, v.Z) end
local function dist2(a, b) return flat(a - b).Magnitude end
local function folder(n) local f = workspace:FindFirstChild(n) if not f then f = Instance.new("Folder") f.Name = n f.Parent = workspace end return f end
local standing = folder("Neutrals") -- squads that have not decided yet: nobody's guns look for them here

local R6_GRIP = CFrame.new(0, -1, 0) * CFrame.Angles(math.rad(-90), 0, 0)
local function gripC0(spec, hand)
	local c0 = CFrame.new(tonumber(spec.gripPosX) or 0, tonumber(spec.gripPosY) or -1, tonumber(spec.gripPosZ) or 0.1)
		* CFrame.Angles(math.rad(tonumber(spec.gripRotX) or -81), math.rad(tonumber(spec.gripRotY) or -4), math.rad(tonumber(spec.gripRotZ) or 0))
	local att = hand:FindFirstChild("RightGripAttachment")
	return (att and att.CFrame or CFrame.new(0, -0.15, 0) * CFrame.Angles(math.rad(-90), 0, 0)) * R6_GRIP:Inverse() * c0
end
-- is this player holding a gun right now? (WeaponDisplayService puts it in their hand on the server)
function SB.gunOut(player)
	for _, m in ipairs(player.Character and player.Character:GetChildren() or {}) do
		if m:GetAttribute("_TLNServerWeapon") and m:GetAttribute("Hidden") ~= true then return true end
	end
	return false
end

local function label(parent, y, h, font, size, col, txt)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency, t.Position, t.Size = 1, UDim2.fromScale(0, y), UDim2.fromScale(1, h)
	t.Font, t.TextScaled, t.TextColor3, t.TextStrokeTransparency, t.Text = font, true, col, 0.6, txt
	t.Parent = parent
	return t
end

---------------------------------------------------------------------------
-- one soldier
---------------------------------------------------------------------------
local Soldier = {}
Soldier.__index = Soldier

local function build(sq, i, cf)
	local a = Army.ARMY[sq.army]
	local tplF = SS:FindFirstChild("AllyTemplates")
	local tpl = tplF and (tplF:FindFirstChild(("R15_%s_%d"):format(sq.army, (i - 1) % a.looks + 1)) or tplF:FindFirstChild("R15_Soldier_1"))
	if not tpl then return nil end
	local m = tpl:Clone()
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BaseScript") or d:IsA("ProximityPrompt") or d:IsA("BillboardGui") then d:Destroy() end
	end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = false
			if d.Parent ~= m or d:GetAttribute("Uniform") then d.CanCollide, d.CanQuery, d.CanTouch, d.Massless = false, false, false, true end
		end
	end
	local name = Army.callsign(sq.army, i + sq.offset)
	m.Name = "Soldier_" .. sq.army .. "_" .. i
	m:SetAttribute("Human", true)
	m:SetAttribute("Army", sq.army)
	m:SetAttribute("Callsign", name)
	m:SetAttribute("Template", tpl.Name)
	local hum = m:FindFirstChildOfClass("Humanoid")
	hum.MaxHealth, hum.Health = a.hp, a.hp
	hum.BreakJointsOnDeath, hum.RequiresNeck = false, false
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	local root, head, hand = m:FindFirstChild("HumanoidRootPart"), m:FindFirstChild("Head"), m:FindFirstChild("RightHand")
	local spec = Army.spec(a.gun)
	local src = spec and WeaponModels:FindFirstChild(spec.modelName or "")
	local muzzle = head
	if src and hand then
		local gun = src:Clone()
		gun.Name = "Gun"
		NpcGun.dress(gun, a.gun, m)
		for _, d in ipairs(gun:GetDescendants()) do
			if d:IsA("BasePart") then d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.Massless = false, false, false, false, true end
		end
		local handle = gun:FindFirstChild("Handle") or gun:FindFirstChildWhichIsA("BasePart", true)
		local motor = Instance.new("Motor6D")
		motor.Name, motor.Part0, motor.Part1, motor.C0 = "WeaponGrip", hand, handle, gripC0(spec, hand)
		gun.Parent = m
		motor.Parent = hand
		muzzle = gun:FindFirstChild("End", true) or handle
	end
	-- the name over the head; who they belong to, under it
	local bb = Instance.new("BillboardGui")
	bb.Name, bb.Size, bb.StudsOffset, bb.MaxDistance, bb.Adornee = "SoldierTag", UDim2.fromOffset(170, 32), Vector3.new(0, 2.7, 0), 40, head
	label(bb, 0, 0.6, Enum.Font.Oswald, 0, Color3.fromRGB(236, 230, 216), name:upper())
	local side = label(bb, 0.6, 0.4, Enum.Font.Gotham, 0, Color3.fromRGB(178, 170, 154), a.name)
	bb.Parent = head
	local say = Instance.new("BillboardGui")
	say.Name, say.Size, say.StudsOffset, say.MaxDistance, say.Enabled, say.Adornee = "AllyCallout", UDim2.fromOffset(200, 24), Vector3.new(0, 4.3, 0), 110, false, head
	local sl = label(say, 0, 1, Enum.Font.GothamBold, 0, Color3.fromRGB(236, 230, 216), "")
	sl.BackgroundTransparency, sl.BackgroundColor3 = 0.3, Color3.fromRGB(14, 14, 12)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 4), UDim.new(0, 4), UDim.new(0, 8), UDim.new(0, 8)
	pad.Parent = sl
	say.Parent = head
	-- feet on the ground
	local foot = m:FindFirstChild("LeftFoot")
	local hip = foot and (root.Position.Y - (foot.Position.Y - foot.Size.Y / 2)) or 3
	local g = Nav.snapToGround(cf.Position + Vector3.new(0, 2, 0), m, 6, 20) or cf.Position
	m:PivotTo((CFrame.new(g + Vector3.new(0, hip, 0)) * cf.Rotation) * root.CFrame:ToObjectSpace(m:GetPivot()))
	if Nav.setGroup then pcall(Nav.setGroup, m, Nav.GROUPS.ALLY) end
	m.Parent = sq.stance == "hostile" and folder("Enemies") or standing
	for _, d in ipairs(m:GetDescendants()) do if d:IsA("BasePart") and d:CanSetNetworkOwnership() then pcall(function() d:SetNetworkOwner(nil) end) end end

	local self = setmetatable({ sq = sq, m = m, hum = hum, root = root, head = head, muzzle = muzzle, spec = spec, hip = hip, name = name, tag = bb, side = side, say_ = say, sayL = sl,
		home = g, look = cf.LookVector, mag = tonumber(spec and spec.magazineSize) or 30, lastHP = a.hp, n = i, sayAt = 0, state = "watch" }, Soldier)
	self.ammo = self.mag
	-- the players' own rifle clips
	local an = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)
	local fam = tostring(spec and spec.idleAnimId or "Rifle"):find("Pistol") and "Weapon/Pistol" or "Weapon/Rifle"
	local function clip(key, looped)
		local id = LocalAnimations.get(key, m)
		if not id then return nil end
		local x = Instance.new("Animation")
		x.AnimationId = id
		local ok, t = pcall(function() return an:LoadAnimation(x) end)
		if not ok then return nil end
		t.Looped = looped
		return t
	end
	self.T = { idle = clip(fam .. " Idle", true), aim = clip(fam .. " Aim", true), shoot = clip(fam .. " Shoot", false), reload = clip(fam .. " Reload", false), crouch = clip(fam .. " Crouch Idle", true),
		fwd = clip(fam .. " Walk Forward", true), back = clip(fam .. " Walk Back", true), left = clip(fam .. " Walk Left", true), right = clip(fam .. " Walk Right", true), run = clip(fam .. " Sprint", true),
		cfwd = clip(fam .. " Crouch Walk", true), cback = clip(fam .. " Crouch Walk Back", true), cleft = clip(fam .. " Crouch Walk Left", true), cright = clip(fam .. " Crouch Walk Right", true) }
	if self.T.idle then self.T.idle:Play(0.2) end
	hum:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	hum.HealthChanged:Connect(function(h) self:onHealth(h) end)
	hum.Died:Connect(function() self:die() end)
	return self
end

function Soldier:say(text, force)
	local now = os.clock()
	if not force and (now - self.sayAt < 5 or now - (self.sq.sayAt or 0) < 1.6) then return end
	self.sayAt, self.sq.sayAt = now, now
	self.sayL.Text = text
	self.say_.Enabled = true
	local at = now
	task.delay(math.clamp(#text * 0.07, 1.8, 4), function() if self.sayAt == at and self.say_.Parent then self.say_.Enabled = false end end)
end
function Soldier:pose(name, on, fade)
	local t = self.T[name]
	if not t then return end
	if on and not t.IsPlaying then t:Play(fade or 0.2) elseif not on and t.IsPlaying then t:Stop(fade or 0.2) end
end
function Soldier:crouch(on)
	if self.low == on then return end
	self.low = on
	self:pose("crouch", on, 0.25)
end
function Soldier:face(pos, a)
	local to = flat(pos - self.root.Position)
	if to.Magnitude < 0.5 then return end
	self.hum.AutoRotate = false
	self.root.CFrame = self.root.CFrame:Lerp(CFrame.lookAt(self.root.Position, self.root.Position + to), a or 0.35)
end

-- walking: straight if the way is clear, else along a path
function Soldier:go(pos, speed)
	if self.goal and dist2(self.goal, pos) < 1.5 then self.speed = speed return end
	self.goal, self.speed, self.wps, self.pathAt, self.stuck, self.lastP = pos, speed, nil, 0, 0, self.root.Position
end
function Soldier:halt()
	self.goal, self.wps = nil, nil
	self.hum:MoveTo(self.root.Position)
end
function Soldier:step(now, dt)
	local g = self.goal
	if not g then return true end
	local p = self.root.Position
	if dist2(p, g) < 2 then self:halt() return true end
	self.hum.WalkSpeed = self.speed or 11
	self.moved = (self.moved or 0) * 0.8 + dist2(p, self.lastP or p) * 0.2
	if dist2(p, self.lastP or p) < 0.25 * dt * (self.speed or 11) then self.stuck = (self.stuck or 0) + dt else self.stuck = 0 end
	self.lastP = p
	if self.stuck > 0.7 then
		self.stuck, self.wps, self.pathAt = 0, nil, 0
		self.fails = (self.fails or 0) + 1
		self.hum.Jump = true
		if self.fails > 4 then self.fails = 0 self:halt() return true end
	end
	if not self.wps and Nav.hasDirectClearance(p, g, 1.6, 2.5, self.m) then self.hum:MoveTo(g) return false end
	if not self.wps and not self.pending and now >= (self.pathAt or 0) then
		self.pathAt, self.pending = now + 1.2, true
		local ok = Nav.computeAsync(p, g, { agentRadius = 1.8, agentHeight = 5.5, canJump = true, exclude = self.m, allowPartial = true, perimeterRadius = 4 }, function(w)
			self.pending = false
			if self.goal ~= g then return end
			if w and #w >= 2 then
				self.wps = w
				local _, i = Nav.pickForwardWaypoint(w, self.root.Position, 2)
				self.wi = i or 2
			end
		end)
		if not ok then self.pending, self.pathAt = false, now + 0.3 end
	end
	if self.wps then
		local w = self.wps[self.wi]
		while w and dist2(p, w.Position) < 2.4 and self.wi < #self.wps do self.wi += 1 w = self.wps[self.wi] end
		if w then
			if w.Action == Enum.PathWaypointAction.Jump then self.hum.Jump = true end
			self.hum:MoveTo(w.Position)
			if self.wi >= #self.wps and dist2(p, w.Position) < 2.6 then self:halt() return true end
		end
	else self.hum:MoveTo(g) end
	return false
end
-- leg clips follow the way they move, whichever way they look
function Soldier:legs()
	local v = flat(self.root.AssemblyLinearVelocity)
	local want
	if v.Magnitude > 1.2 then
		local l = self.root.CFrame:VectorToObjectSpace(v)
		if math.abs(l.X) > math.abs(l.Z) * 1.2 then want = l.X > 0 and "right" or "left"
		elseif l.Z > 0 then want = "back" else want = v.Magnitude > 13 and "run" or "fwd" end
	end
	if want and self.low and self.T["c" .. want] then want = "c" .. want end -- crouched, still moving
	if want ~= self.leg then
		-- the new steps start where the old ones were in their stride (LocoBlend), so the legs never fold
		local phase = self.leg and LocoBlend.phase(self.T[self.leg]) or nil
		if self.leg then self:pose(self.leg, false, 0.2) end
		self.leg = want
		if want and self.T[want] then LocoBlend.start(self.T[want], phase, 0.2) end
	end
	if self.low then self:pose("crouch", want == nil or want:sub(1, 1) ~= "c", 0.2) end
	local t = want and self.T[want]
	if t then t:AdjustSpeed(math.clamp(v.Magnitude / (want == "run" and 17 or want:sub(1, 1) == "c" and 6 or 8), 0.6, 1.6)) end
end
-- where the gun points, for everyone's screen
function Soldier:aimSync(pos)
	local up = self.T.aim ~= nil and self.T.aim.IsPlaying and not self.reloadUntil
	NpcGun.aim(self.m, pos, up)
end

-- seeing and shooting -----------------------------------------------------
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude
local function seeThrough(sq)
	local ex = { standing, workspace:FindFirstChild("Allies"), workspace:FindFirstChild("AllyFX"), workspace:FindFirstChild("SpellFx"), workspace:FindFirstChild("DroppedBags") }
	for _, s in ipairs(sq.men) do ex[#ex + 1] = s.m end
	return ex
end
local function aimAt(t)
	local p = t:FindFirstChild("UpperTorso") or t:FindFirstChild("Torso") or t:FindFirstChild("HumanoidRootPart")
	return p and p.Position
end
function Soldier:canSee(t, from)
	from = from or self.head.Position
	rp.FilterDescendantsInstances = seeThrough(self.sq)
	for _, n in ipairs({ "UpperTorso", "Torso", "Head" }) do
		local p = t:FindFirstChild(n)
		if p then
			local hit = workspace:Raycast(from, p.Position - from, rp)
			if not hit or hit.Instance:IsDescendantOf(t) then return true end
			local hum = t:FindFirstChildOfClass("Humanoid")
			local seat = hum and hum.SeatPart
			if seat and hit.Instance:IsDescendantOf(seat:FindFirstAncestorOfClass("Model") or seat) then return true, true end -- in the truck: they shoot the truck
		end
	end
	return false
end
function Soldier:targets()
	local out, me = {}, self.root.Position
	local function add(t, w, kind)
		local h, r = t:FindFirstChildOfClass("Humanoid"), t:FindFirstChild("HumanoidRootPart")
		if h and r and h.Health > 0 and t:GetAttribute("Downed") ~= true then
			local d = (r.Position - me).Magnitude
			if d < 170 then out[#out + 1] = { t, d * w, d, kind, r } end
		end
	end
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character and p:GetAttribute("InGame") ~= false and (p.Character:GetAttribute("SpawnShieldUntil") or 0) <= workspace:GetServerTimeNow() then add(p.Character, 1, "player") end
	end
	local al = workspace:FindFirstChild("Allies")
	for _, m in ipairs(al and al:GetChildren() or {}) do if m:GetAttribute("Targetable") == true then add(m, 1.15, "ally") end end
	local en = workspace:FindFirstChild("Enemies")
	for _, m in ipairs(en and en:GetChildren() or {}) do if not m:GetAttribute("Human") then add(m, 0.7, "dead") elseif m:GetAttribute("Army") ~= self.sq.army then add(m, 1.1, "human") end end
	table.sort(out, function(a, b) return a[2] < b[2] end)
	return out
end
function Soldier:look_(now)
	if now < (self.lookAt or 0) then return end
	self.lookAt = now + 0.22 + math.random() * 0.12
	local best
	for i, c in ipairs(self:targets()) do
		if i > 4 or (c[4] == "dead" and c[3] > 45) then if i > 4 then break end continue end
		local seen, inTruck = self:canSee(c[1])
		if seen then best = c best.truck = inTruck break end
	end
	if best then
		self.target, self.kind, self.inTruck = best[1], best[4], best.truck
		self.seenAt, self.lastSeen = now, best[5].Position
		self.exposed = (self.exposed or 0) + 0.25
		if best[4] ~= "dead" then self.sq.contact = { pos = best[5].Position, t = now, who = best[1] } end
	else
		self.exposed = 0
		if self.target and now - (self.seenAt or 0) > 1.2 then self.target = nil end
		local c = self.sq.contact
		if c and now - c.t < 14 then self.lastSeen = c.pos end
	end
end
function Soldier:fire(now)
	local t = self.target
	if not t or not t.Parent or self.ammo <= 0 then return false end
	local goal = aimAt(t)
	if not goal then return false end
	local to = goal - self.root.Position
	if self.root.CFrame.LookVector:Dot(flat(to).Magnitude > 0.1 and flat(to).Unit or self.root.CFrame.LookVector) < 0.86 then return false end
	self.ammo -= 1
	local r = t:FindFirstChild("HumanoidRootPart")
	local speed = r and r.AssemblyLinearVelocity.Magnitude or 0
	local d = to.Magnitude
	-- a fair fight: the first rounds go wide, moving and distance help you, standing in the open does not
	local chance = self.kind == "dead" and 0.75 or math.clamp(0.50 - d / 330 - speed * 0.011 + math.min(self.exposed or 0, 4) * 0.045, 0.07, 0.58) * (self.sq.skill or 1)
	local from = self.muzzle.Position
	local at = goal
	local hitIt = math.random() < chance
	if not hitIt then
		local side = to.Unit:Cross(Vector3.yAxis)
		at += side * (math.random() < 0.5 and -1 or 1) * (1.6 + math.random() * 1.8) + Vector3.new(0, math.random() * 2.2 - 0.6, 0)
	end
	rp.FilterDescendantsInstances = seeThrough(self.sq)
	local dir = (at - from).Unit * math.min(260, (at - from).Magnitude + 40)
	local hit = workspace:Raycast(from, dir, rp)
	local stop = hit and hit.Position or from + dir
	if hit then
		local th = t:FindFirstChildOfClass("Humanoid")
		if hit.Instance:IsDescendantOf(t) then
			if hitIt and th then
				-- the gun decides (M4 6, AS VAL 7, QBZ-191 8 on a player)
				local power = tonumber(self.spec.damage) or 12
				local dmg = self.kind == "dead" and 14 + power * 0.8 or 5 + power * 0.13
				if self.kind == "ally" then dmg = 9 + power * 0.2 end
				if self.kind == "player" then t:SetAttribute("LastHitFrom", from) end
				th:TakeDamage(dmg)
			end
		elseif self.inTruck then
			local seat = th and th.SeatPart
			if seat and hit.Instance:IsDescendantOf(seat:FindFirstAncestorOfClass("Model") or seat) then
				local hooks = SS:FindFirstChild("GameHooks")
				local api = hooks and hooks:FindFirstChild("ConvoyServiceAPI")
				if api then pcall(api.Invoke, api, "DamageHull", 5) end
			end
		end
	end
	local info = { flesh = hit ~= nil and hitIt and hit.Instance:IsDescendantOf(t), n = hit and hit.Normal, part = hit and hit.Instance }
	local struck = hit ~= nil and (info.flesh or not hit.Instance:IsDescendantOf(t))
	if self.T.shoot then self.T.shoot:Play(0.02) end
	if shot then
		for _, p in ipairs(Players:GetPlayers()) do
			local c = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if c and (c.Position - from).Magnitude < 380 then shot:FireClient(p, from, stop, self.spec.fireSoundId, struck, self.m, info) end
		end
	end
	return true
end

-- cover: a spot that something solid hides, with a step to the side (or up) from which they can shoot
function Soldier:findCover(threat, near)
	local me = near or self.root.Position
	local ex = seeThrough(self.sq)
	for _, n in ipairs({ "Enemies", "Allies" }) do local f = workspace:FindFirstChild(n) if f then ex[#ex + 1] = f end end
	for _, p in ipairs(Players:GetPlayers()) do if p.Character then ex[#ex + 1] = p.Character end end
	local q = RaycastParams.new()
	q.FilterType, q.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, ex
	local best, bestS
	local a0 = math.random() * math.pi * 2
	for i = 0, 15 do
		local ang = a0 + i / 16 * math.pi * 2
		for _, r in ipairs({ 6, 13, 22 }) do
			local p = me + Vector3.new(math.cos(ang) * r, 0, math.sin(ang) * r)
			if dist2(p, self.sq.centre) < self.sq.leash then
				local g = workspace:Raycast(p + Vector3.new(0, 5, 0), Vector3.new(0, -11, 0), q)
				if g and g.Normal.Y > 0.75 and math.abs(g.Position.Y - self.home.Y) < 4 then
					local low = g.Position + Vector3.new(0, 1.7, 0)
					local td = dist2(g.Position, threat)
					local block = td > 14 and workspace:Raycast(low, (threat + Vector3.new(0, 1.2, 0)) - low, q)
					if block and (block.Position - low).Magnitude < 6 then
						local taken = false
						for _, o in ipairs(self.sq.men) do if o ~= self and o.alive ~= false and o.cover and dist2(o.cover.pos, g.Position) < 4 then taken = true break end end
						if not taken then
							local eye = g.Position + Vector3.new(0, 4.7, 0)
							local aim = threat + Vector3.new(0, 1.5, 0)
							local over = workspace:Raycast(eye, aim - eye, q)
							local peek, up
							if not over or (over.Position - aim).Magnitude < 5 then peek, up = g.Position, true
							else
								local side = flat(threat - g.Position).Unit:Cross(Vector3.yAxis)
								for _, s in ipairs({ 1, -1 }) do
									local e2 = eye + side * s * 3.6
									local h2 = workspace:Raycast(e2, aim - e2, q)
									if (not h2 or (h2.Position - aim).Magnitude < 5) and not workspace:Raycast(eye, side * s * 4, q) then peek = g.Position + side * s * 3.6 break end
								end
							end
							if peek then
								local s = dist2(self.root.Position, g.Position) + math.abs(td - 48) * 0.35 + (up and 0 or 4)
								if not bestS or s < bestS then best, bestS = { pos = g.Position, peek = peek, up = up }, s end
							end
						end
					end
				end
			end
		end
	end
	return best
end

function Soldier:onHealth(h)
	local was = self.lastHP
	self.lastHP = h
	if h >= was or self.dead then return end
	self.hitAt = os.clock()
	local by = Players:GetPlayerByUserId(tonumber(self.m:GetAttribute("LastHitBy")) or 0)
	if self.sq.stance ~= "hostile" and by then self.sq:makeHostile(by) end
	if h < self.hum.MaxHealth * 0.4 and not self.cried then self.cried = true self:say(pick(Army.SHOUT.hurt), true) end
	if by and by.Character then local r = by.Character:FindFirstChild("HumanoidRootPart") if r then self.sq.contact = { pos = r.Position, t = os.clock(), who = by.Character } end end
end

function Soldier:die()
	if self.dead then return end
	self.dead, self.alive = true, false
	local m, sq = self.m, self.sq
	self.tag:Destroy()
	self.say_.Enabled = false
	for _, t in pairs(self.T) do if typeof(t) == "Instance" then t:Stop(0) end end
	-- limp: joints become ball sockets, the body falls where it stood
	for _, p in ipairs(m:GetChildren()) do if p:IsA("BasePart") then p.CanCollide = p ~= self.root end end
	for _, j in ipairs(m:GetDescendants()) do
		if j:IsA("Motor6D") and j.Part0 and j.Part1 and j.Name ~= "WeaponGrip" and j.Name ~= "Root" then
			local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
			a0.CFrame, a1.CFrame, a0.Parent, a1.Parent = j.C0, j.C1, j.Part0, j.Part1
			local b = Instance.new("BallSocketConstraint")
			b.Attachment0, b.Attachment1, b.LimitsEnabled, b.UpperAngle, b.TwistLimitsEnabled = a0, a1, true, 45, true
			b.TwistLowerAngle, b.TwistUpperAngle = -30, 30
			b.Parent = j.Parent
			j.Enabled = false
		end
	end
	local dir = Vector3.new(m:GetAttribute("LastHitDirX") or 0, 0, m:GetAttribute("LastHitDirZ") or 0)
	pcall(function() self.root.AssemblyLinearVelocity = dir * 12 + Vector3.new(0, 4, 0) end)
	-- what they carried
	local a = Army.ARMY[sq.army]
	local list = {}
	for _, d in ipairs(a.drops or {}) do
		if math.random() < (d[4] or 1) then list[#list + 1] = { id = d[1], q = math.random(d[2], d[3]) } end
	end
	local hooks = SS:FindFirstChild("GameHooks")
	local bag = hooks and hooks:FindFirstChild("DropBag")
	if bag and #list > 0 then bag:Fire(self.root.Position, list, self.name) end
	game:GetService("Debris"):AddItem(m, 45)
	sq:lost(self)
end

---------------------------------------------------------------------------
-- standing off
---------------------------------------------------------------------------
function Soldier:watch(now)
	local near, nd, armed
	for _, p in ipairs(Players:GetPlayers()) do
		local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if r and h and h.Health > 0 then
			local d = dist2(r.Position, self.root.Position)
			if not nd or d < nd then near, nd, armed = p, d, SB.gunOut(p) end
		end
	end
	-- the dead come first: they shoot them and stay where they are
	self:look_(now)
	if self.target and self.kind == "dead" then
		self:face(self.target:GetPivot().Position, 0.4)
		self:pose("aim", true)
		self:aimSync(aimAt(self.target))
		if now > (self.nextShot or 0) then self.nextShot = now + 0.16 + (math.random() < 0.2 and 0.7 or 0) if self.ammo <= 0 then self.ammo = self.mag end self:fire(now) end
		return
	end
	if nd and nd < 85 then
		self:face(near.Character.HumanoidRootPart.Position, 0.25)
		self:pose("aim", armed or nd < 30)
		self:aimSync(near.Character.HumanoidRootPart.Position + Vector3.new(0, 0.8, 0))
		if self.n == 1 then self.sq:leaderWatch(near, nd, armed, now) end
	else
		self:pose("aim", false)
		self:aimSync(nil)
		self:face(self.root.Position + self.look * 10, 0.1)
	end
	if dist2(self.root.Position, self.home) > 3 then self:go(self.home, 8) end
	self:step(now, self.sq.dt)
	self:legs()
end

---------------------------------------------------------------------------
-- fighting
---------------------------------------------------------------------------
function Soldier:fight(now)
	self:look_(now)
	local t = self.target
	local tp = t and t.Parent and aimAt(t) or self.lastSeen
	local under = now - (self.hitAt or 0) < 1.6
	-- reload first, out of sight if there is somewhere
	if self.ammo <= 0 and not self.reloadUntil then
		local rt = NpcGun.reloadTime(self.spec)
		self.reloadUntil = now + rt
		NpcGun.reloadClip(self.T.reload, rt)
		if shot then
			for _, p in ipairs(Players:GetPlayers()) do
				local c = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				if c and (c.Position - self.root.Position).Magnitude < 120 then shot:FireClient(p, nil, self.root.Position, self.spec.reloadSoundId, false, self.m, { reload = rt }) end
			end
		end
		self:say(pick(Army.SHOUT.reload))
		self.state = "hide"
		self.stateUntil = now + rt
		if self.cover then self:go(self.cover.pos, 13) end
	end
	if self.reloadUntil and now >= self.reloadUntil then self.reloadUntil, self.ammo = nil, self.mag end
	if t and self.kind == "dead" and self.target:GetPivot().Position and dist2(self.root.Position, t:GetPivot().Position) < 16 and not self.reloadUntil then
		self:halt()
		self:crouch(false)
		self:face(tp, 0.5)
		self:pose("aim", true)
		self:aimSync(tp)
		self.sq.sayDead = self.sq.sayDead or (self:say(pick(Army.SHOUT.dead)) or true)
		if now > (self.nextShot or 0) then self.nextShot = now + 0.14 self:fire(now) end
		self:legs()
		return
	end
	if not tp then -- nobody to fight: hold the ground
		self:pose("aim", false)
		self:aimSync(nil)
		self:crouch(false)
		if dist2(self.root.Position, self.home) > 4 then self:go(self.home, 9) end
		self:step(now, self.sq.dt)
		self:legs()
		return
	end
	-- pick what to do next
	if now > (self.thinkAt or 0) and not self.reloadUntil then
		self.thinkAt = now + 0.6 + math.random() * 0.5
		local hidden = now - (self.seenAt or 0)
		if self.sq.flanker == self and now > (self.flankUntil or 0) then self.sq.flanker = nil end
		if self.state ~= "flank" and not self.sq.flanker and self.sq.aliveN >= 3 and self.n ~= 1 and now > (self.sq.flankAt or 0) and dist2(self.root.Position, tp) > 26 then
			-- one of them goes around the side
			local side = flat(tp - self.sq.centre).Unit:Cross(Vector3.yAxis) * (math.random() < 0.5 and 1 or -1)
			local spot = Nav.snapToGround(tp + side * 34 + flat(self.sq.centre - tp).Unit * 14 + Vector3.new(0, 4, 0), self.m, 6, 20)
			if spot and dist2(spot, self.sq.centre) < self.sq.leash + 25 then
				self.sq.flanker, self.sq.flankAt, self.state, self.flankUntil, self.cover = self, now + 16, "flank", now + 9, nil
				self:go(spot, 16)
				self:say(pick(Army.SHOUT.flank))
			else self.sq.flankAt = now + 5 end
		elseif hidden > 4.5 and self.state ~= "flank" and dist2(self.root.Position, tp) > 18 then
			-- lost them: move up to where they were, two at a time
			if (self.sq.movers or 0) < 2 or self.state == "push" then
				if self.state ~= "push" then self.sq.movers = (self.sq.movers or 0) + 1 self:say(pick(Army.SHOUT.lost)) end
				self.state, self.cover = "push", nil
				local p = tp + flat(self.root.Position - tp).Unit * 14
				if dist2(p, self.sq.centre) < self.sq.leash + 10 then self:go(p, 12) end
			end
		elseif self.state ~= "flank" and (not self.cover or (under and self.state == "stand")) and now > (self.coverAt or 0) then
			self.coverAt = now + 2.6
			self.cover = self:findCover(tp)
			if self.cover then
				if self.state == "push" then self.sq.movers = math.max(0, (self.sq.movers or 1) - 1) end
				self.state = "tocover"
				self:go(self.cover.pos, 16)
				self:say(pick(Army.SHOUT.cover))
			elseif self.state ~= "push" then self.state = "stand" end
		end
	end
	local there = self:step(now, self.sq.dt)
	local s = self.state
	if s == "flank" or s == "push" or s == "tocover" then
		self:crouch(false)
		if there then
			if s == "flank" then self.cover, self.coverAt, self.state = nil, 0, "stand"
			elseif s == "push" then self.sq.movers = math.max(0, (self.sq.movers or 1) - 1) self.state, self.coverAt = "stand", 0
			else self.state, self.stateUntil = "hide", now + 0.6 + math.random() * 0.8 end
		end
	elseif s == "hide" then
		self:crouch(true)
		if now > (self.stateUntil or 0) and not self.reloadUntil and not under then
			self.state, self.stateUntil = "peek", now + 1.7 + math.random() * 1.3
			if self.cover and not self.cover.up then self:go(self.cover.peek, 9) end
			self.burst = math.random(3, 5)
		end
	elseif s == "peek" then
		self:crouch(self.cover ~= nil and not self.cover.up)
		if now > (self.stateUntil or 0) or (under and math.random() < 0.10) then
			self.state, self.stateUntil = "hide", now + 1.0 + math.random() * 1.6
			if self.cover then
				self:go(self.cover.pos, 11)
				if not self.target or dist2(self.cover.pos, tp) < 12 or math.random() < 0.18 then self.cover = nil end -- not the same corner for ever
			end
			if not self.cover then self.state = "stand" self.coverAt = 0 end
		end
	else -- standing in the open: keep moving sideways
		self:crouch(false)
		if there and now > (self.strafeAt or 0) then
			self.strafeAt = now + 1.4 + math.random()
			local side = flat(tp - self.root.Position).Unit:Cross(Vector3.yAxis) * (math.random() < 0.5 and 1 or -1)
			local p = self.root.Position + side * (5 + math.random() * 5)
			if dist2(p, self.sq.centre) < self.sq.leash and Nav.hasDirectClearance(self.root.Position, p, 1.6, 2, self.m) then self:go(p, 9) end
		end
	end
	-- eyes and gun on them, unless they are running
	local sprint = s == "tocover" or s == "flank"
	if sprint and self.goal then
		self.hum.AutoRotate = true
		self:pose("aim", false)
		self:aimSync(nil)
	else
		self:face(tp, 0.4)
		self:pose("aim", not self.reloadUntil)
		self:aimSync(tp)
	end
	if t and not self.reloadUntil and s ~= "hide" and not sprint and now - (self.seenAt or 0) < 0.6 and now > (self.nextShot or 0) then
		-- no more than two guns on one person at the same moment
		local tok = self.sq.firing
		tok[t] = tok[t] or {}
		local n = 0
		for o, at in pairs(tok[t]) do if o ~= self and now - at < 0.5 then n += 1 end end
		if n < 2 or self.kind == "dead" then
			tok[t][self] = now
			if self:fire(now) then
				self.burst = (self.burst or 4) - 1
				self.nextShot = now + 1 / math.min(tonumber(self.spec.fireRate) or 8, 9)
				if self.burst <= 0 then self.burst = math.random(3, 5) self.nextShot = now + 0.55 + math.random() * 0.75 end
			end
		else self.nextShot = now + 0.3 end
	end
	self:legs()
end

---------------------------------------------------------------------------
-- a squad
---------------------------------------------------------------------------
local Squad = {}
Squad.__index = Squad
function Squad:leaderWatch(p, d, armed, now)
	local L = self.men[1]
	local a = Army.ARMY[self.army]
	if self.prompt then self.prompt.Enabled = d < 24 and not armed end
	if d < 80 and not self.shouted then self.shouted = true L:say(pick(a.stop or { "Stop!" }), true) self.pushAt = nil return end
	if armed and d < 34 then
		self.pushAt = self.pushAt or now
		if now - (self.warnAt or 0) > 4.5 then self.warnAt = now L:say(pick(now - self.pushAt > 5 and a.last or a.lower), true) end
		if d < 17 and now - self.pushAt > 7 then self:makeHostile(p) end
	else self.pushAt = nil end
end
function Squad:makeHostile(by)
	if self.stance == "hostile" then return end
	self.stance = "hostile"
	if self.prompt then self.prompt:Destroy() self.prompt = nil end
	local en = folder("Enemies")
	for _, s in ipairs(self.men) do
		if not s.dead then
			s.m.Parent = en
			s.side.TextColor3 = Color3.fromRGB(214, 74, 60)
			s.thinkAt, s.state = os.clock() + math.random() * 0.4, "stand"
		end
	end
	if by and by.Character then local r = by.Character:FindFirstChild("HumanoidRootPart") if r then self.contact = { pos = r.Position, t = os.clock(), who = by.Character } end end
	local L = self.men[1]
	if L and not L.dead then L:say(pick(Army.ARMY[self.army].fight or { "Open fire!" }), true) end
	if self.onHostile then task.spawn(self.onHostile, by, self) end
end
function Squad:lost(s)
	self.aliveN -= 1
	if self.flanker == s then self.flanker = nil end
	if self.aliveN <= 0 then
		self.alive = false
		if self.onWiped then task.spawn(self.onWiped, self) end
		return
	end
	for _, o in ipairs(self.men) do if not o.dead then o:say(pick(self.aliveN == 1 and Army.SHOUT.last or Army.SHOUT.down), true) break end end
end
-- they are with you now: the same men, run by AllyService from here on
function Squad:toAllies(tag, extra)
	local posts = folder("AllyPosts")
	for _, s in ipairs(self.men) do
		if not s.dead then
			local pt = Instance.new("Part")
			pt.Name = "HW_" .. self.army .. "_" .. s.n
			pt.Anchored, pt.CanCollide, pt.CanQuery, pt.Transparency, pt.Size = true, false, false, 1, Vector3.new(2, 1, 2)
			pt.CFrame = CFrame.new(s.root.Position - Vector3.new(0, s.hip - 0.5, 0)) * s.root.CFrame.Rotation
			for k, v in pairs({ Kit = self.army, Callsign = s.name, R15Template = s.m:GetAttribute("Template"), Weapon = Army.ARMY[self.army].gun, Unit = Army.ARMY[self.army].name,
				Range = 120, RoamRadius = 10, Leash = 55, HighwayPost = true, HighwayChunkTag = tag }) do pt:SetAttribute(k, v) end
			for k, v in pairs(extra or {}) do pt:SetAttribute(k, v) end
			s.dead = true
			s.m:Destroy()
			pt.Parent = posts
		end
	end
	self.alive = false
end
function Squad:destroy()
	self.alive = false
	for _, s in ipairs(self.men) do s.dead = true if s.m.Parent then s.m:Destroy() end end
end

function SB.squad(o)
	local sq = setmetatable({ army = o.army, stance = o.stance or "hostile", leash = o.leash or 60, men = {}, firing = setmetatable({}, { __mode = "k" }), offset = o.offset or 0, skill = o.skill, alive = true,
		onHostile = o.onHostile, onWiped = o.onWiped }, Squad)
	local c = Vector3.zero
	for _, cf in ipairs(o.at) do c += cf.Position end
	sq.centre = c / #o.at
	for i, cf in ipairs(o.at) do local s = build(sq, i, cf) if s then sq.men[#sq.men + 1] = s end end
	sq.aliveN = #sq.men
	if sq.aliveN == 0 then sq.alive = false return sq end
	if o.onTalk and sq.stance == "standoff" then
		local pr = Instance.new("ProximityPrompt")
		pr.Name, pr.ActionText, pr.ObjectText, pr.HoldDuration, pr.MaxActivationDistance, pr.RequiresLineOfSight, pr.Enabled = "SquadTalk", "Talk", sq.men[1].name, 0.4, 12, false, false
		pr.Parent = sq.men[1].root
		pr.Triggered:Connect(function(p) if sq.stance == "standoff" and not SB.gunOut(p) then o.onTalk(p, sq) end end)
		sq.prompt = pr
	end
	SB.squads[sq] = true
	task.spawn(function()
		local last = os.clock()
		while sq.alive do
			task.wait(0.1)
			local now = os.clock()
			sq.dt = now - last
			last = now
			-- asleep while nobody is near
			local close = false
			for _, p in ipairs(Players:GetPlayers()) do
				local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				if r and dist2(r.Position, sq.centre) < 320 then close = true break end
			end
			if close then
				for _, s in ipairs(sq.men) do
					if not s.dead then
						if not s.m.Parent or s.root.Position.Y < workspace.FallenPartsDestroyHeight + 20 then s.dead = true sq:lost(s) continue end
						local ok, err = pcall(sq.stance == "hostile" and s.fight or s.watch, s, now)
						if not ok and not sq.warned then sq.warned = true warn("[SoldierBrain] " .. tostring(err)) end
					end
				end
			else task.wait(0.5) end
		end
		SB.squads[sq] = nil
	end)
	return sq
end
return SB
