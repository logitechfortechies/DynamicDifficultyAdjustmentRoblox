--!nocheck
-- SoldierBrain (ServerStorage, Dec 24 2026): human soldiers who can point a gun at you.
-- A squad stands off first (aims and shouts). Gun away and walk up = you can talk. Shoot, or push in with a gun out = they
-- fight: burst fire from cover, duck, reload behind it, one goes around the side, they move up when they lose you, and
-- they shoot the dead too. Shots are real rays, so cars, walls and barriers stop them.
--   local sq = SB.squad({ army = "Union", at = { CFrame, ... }, stance = "standoff"|"hostile", leash = 60,
--       onTalk = function(player, sq) end, onHostile = function(player, sq) end, onWiped = function(sq) end })
--   sq:makeHostile(player)   sq:toAllies(tag)   sq:destroy()   sq.alive
-- WAR mode (Dec 25 2026): side = 1 | 2 (friends share a side, not an army), hp, gun, march = running speed, onMan(soldier) at a death,
--   sq:advance(position, spread) sends them to a place
-- (Jan 1 2027) roles = { "Heavy", "Medic", ... } one for each man (SoldierRoles: gun, health, how he fights). What they think is in SoldierMind: they move
-- forward half by half, storm a place, call for the medic, bring the launcher to a tank, hide from armour, fall back when too few are left.
--   sq:add(CFrame, role)   one more man for a squad that lost some      SB.of[model] -> the soldier
local Players, RS, SS = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
local HG = RS:WaitForChild("HorrorGame")
local Modules, Remotes = HG:WaitForChild("Modules"), HG:WaitForChild("Remotes")
local Army = require(Modules:WaitForChild("ArmyData"))
local Turn = require(SS:WaitForChild("NpcTurn"))
local LocalAnimations = require(Modules:WaitForChild("LocalAnimations"))
local Nav = require(Modules:WaitForChild("NavHelper"))
local LocoBlend = require(Modules:WaitForChild("LocoBlend"))
local NpcGun = require(SS:WaitForChild("NpcGun")) -- the players' guns in a soldier's hands
local Holster = require(Modules:WaitForChild("HolsterKit"))
local Body = require(game:GetService("ReplicatedStorage").HorrorGame.Modules:WaitForChild("BodyHealth"))
local WeaponModels = HG:WaitForChild("WeaponModel")
local shot = Remotes:WaitForChild("AllyShot", 20)
local SB = { squads = {}, nades = {}, of = setmetatable({}, { __mode = "k" }) }
local Roles = require(SS:WaitForChild("SoldierRoles"))
local Registry = require(Modules:WaitForChild("ItemRegistry"))
local Brain -- EnemyBrain: parry, stagger and kick go through it, the same as a player's
local function brainOf(m)
	if Brain == nil then local ok, b = pcall(require, Modules:WaitForChild("EnemyBrain")) Brain = ok and b or false end
	return Brain and Brain.getByModel and Brain.getByModel(m) or nil
end
local function hook(n) local h = SS:FindFirstChild("GameHooks") return h and h:FindFirstChild(n) end
-- words for what they do now (short, plain; ArmyData.SHOUT has the rest)
local SAY = {
	covering = { "Covering!", "I've got you, reload!" }, knife = { "Too close!", "Get off me!", "Knife!" }, pistol = { "Switching!", "Sidearm!" }, back = { "Back, back!", "Too many! Step back!" },
	nade = { "Grenade!", "Grenade out!" }, away = { "Grenade! Move!", "Get away from it!" }, patch = { "Patching up.", "Give me a second." }, car = { "Vehicle! Move!" },
	follow = { "On you.", "Right behind you.", "Moving with you." }, hold = { "Holding here.", "We stay. Eyes open." }, look = { "Checking it.", "Moving to look." }, focus = { "That one!", "I see him!", "On target!" },
	help = { "Coming to you!", "Hold on, moving!" }, fall = { "Falling back!", "Back, everyone back!" }, quiet = { "Going quiet.", "Weapons down. Quiet." }, loud = { "They saw us! Open up!" }, ride = { "Getting in.", "Mounting up." }, noride = { "No seat left.", "No vehicle here." }, out = { "Getting out." },
	salute = { "Ready!", "At your orders." }, wave = { "Hey.", "Good to see you." }, cheer = { "Yes!", "Come on!" }, thanks = { "Any time.", "That is the job." }, busy = { "Can't, contact!" }, up = { "Get up! You're all right!" },
}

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

local function specOf(id) return Army.spec(id) or Registry.get(id) end
local function build(sq, i, cf, roleId)
	local a = Army.ARMY[sq.army] or Army.ARMY.Sakura
	local role = roleId and Roles.get(roleId) or nil
	local tplF = SS:FindFirstChild("AllyTemplates")
	local as = role and role.look or sq.looks and sq.looks[(i + sq.offset) % #sq.looks + 1] -- WAR: dressed like one of the classes
	local gunId = a.guns and a.guns[(i + sq.offset) % #a.guns + 1] or a.gun
	if role then
		local W = require(Modules:WaitForChild("WarConfig"))
		local g = W.item(sq.army, role.gun, Registry.get)
		local d = g and specOf(g)
		if d and WeaponModels:FindFirstChild(d.modelName or "") then gunId = g end
	end
	local tpl = tplF and (as and tplF:FindFirstChild("R15_" .. sq.army .. "_" .. as) or tplF:FindFirstChild(("R15_%s_%d"):format(sq.army, (i - 1) % a.looks + 1)) or tplF:FindFirstChild("R15_Soldier_1"))
	if not tpl then return nil end
	local m = tpl:Clone()
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BaseScript") or d:IsA("ProximityPrompt") or d:IsA("BillboardGui") then d:Destroy() end
	end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored, d.CastShadow = false, false -- nobody but the players throws a shadow (Alex, Dec 25)
			if d.Parent ~= m or d:GetAttribute("Uniform") then d.CanCollide, d.CanQuery, d.CanTouch, d.Massless = false, false, false, true end
		end
	end
	local name = Army.callsign(sq.army, i + sq.offset)
	m.Name = "Soldier_" .. sq.army .. "_" .. i
	m:SetAttribute("Human", true)
	m:SetAttribute("Army", sq.army)
	if sq.side then m:SetAttribute("Side", sq.side) end
	m:SetAttribute("Callsign", name)
	m:SetAttribute("Template", tpl.Name)
	local hum = m:FindFirstChildOfClass("Humanoid")
	local full = role and role.hp or sq.hp or a.hp
	hum.MaxHealth, hum.Health = full, full
	if roleId then m:SetAttribute("Role", roleId) end
	hum.BreakJointsOnDeath, hum.RequiresNeck = false, false
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	local root, head, hand = m:FindFirstChild("HumanoidRootPart"), m:FindFirstChild("Head"), m:FindFirstChild("RightHand")
	local spec = specOf(gunId)
	local src = spec and WeaponModels:FindFirstChild(spec.modelName or "")
	local muzzle = head
	if src and hand then
		local gun = src:Clone()
		gun.Name = "Gun"
		NpcGun.dress(gun, gunId, m)
		for _, d in ipairs(gun:GetDescendants()) do
			if d:IsA("BasePart") then d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.Massless, d.CastShadow = false, false, false, false, true, false end
		end
		local handle = gun:FindFirstChild("Handle") or gun:FindFirstChildWhichIsA("BasePart", true)
		local motor = Instance.new("Motor6D")
		motor.Name, motor.Part0, motor.Part1, motor.C0 = "WeaponGrip", hand, handle, gripC0(spec, hand)
		gun.Parent = m
		motor.Parent = hand
		muzzle = gun:FindFirstChild("End", true) or handle
		m:SetAttribute("Rifle", gunId)
	end
	-- the name over the head; who they belong to, under it
	local bb = Instance.new("BillboardGui")
	bb.Name, bb.Size, bb.StudsOffset, bb.MaxDistance, bb.Adornee = "SoldierTag", UDim2.fromOffset(170, 32), Vector3.new(0, 2.7, 0), 40, head
	label(bb, 0, 0.6, Enum.Font.Oswald, 0, Color3.fromRGB(236, 230, 216), name:upper())
	local side = label(bb, 0.6, 0.4, Enum.Font.RobotoCondensed, 0, Color3.fromRGB(178, 170, 154), a.name)
	bb.Parent = head
	local say = Instance.new("BillboardGui")
	say.Name, say.Size, say.StudsOffset, say.MaxDistance, say.Enabled, say.Adornee = "AllyCallout", UDim2.fromOffset(200, 24), Vector3.new(0, 4.3, 0), 110, false, head
	local sl = label(say, 0, 1, Enum.Font.RobotoCondensed, 0, Color3.fromRGB(236, 230, 216), "")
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
		home = g, look = cf.LookVector, mag = tonumber(spec and spec.magazineSize) or 30, lastHP = full, n = i, roleId = roleId, role = role or Roles.ROLES.Assault, half = i % 2 + 1, shells = role and role.shells, smokes = role and role.smokes or 0, sayAt = 0, state = "watch" }, Soldier)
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
	self.clip = clip
	self.gun, self.grip, self.rifleMuzzle, self.hand, self.held, self.pistolAmmo, self.look0 = m:FindFirstChild("Gun"), hand and hand:FindFirstChild("WeaponGrip"), muzzle, hand, "gun", 8, as
	self.gripHome = self.grip and self.grip.C0
	self:arm()
	if _G.TLN_SoldierFace then _G.TLN_SoldierFace(m, sq.side) end -- (;setnpc) somebody's face
	self.T = { idle = clip(fam .. " Idle", true), aim = clip(fam .. " Aim", true), shoot = clip(fam .. " Shoot", false), reload = clip(fam .. " Reload", false), crouch = clip(fam .. " Crouch Idle", true),
		fwd = clip(fam .. " Walk Forward", true), back = clip(fam .. " Walk Back", true), left = clip(fam .. " Walk Left", true), right = clip(fam .. " Walk Right", true), run = clip(fam .. " Sprint", true),
		cfwd = clip(fam .. " Crouch Walk", true), cback = clip(fam .. " Crouch Walk Back", true), cleft = clip(fam .. " Crouch Walk Left", true), cright = clip(fam .. " Crouch Walk Right", true) }
	if self.T.idle then self.T.idle:Play(0.2) end
	hum:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	hum.AutoJumpEnabled = false
	hum.UseJumpPower, hum.JumpHeight = false, 4.2 -- a hop over a barrier, not a leap (Dec 25)
	hum.HealthChanged:Connect(function(h) self:onHealth(h) end)
	hum.Died:Connect(function() self:die() end)
	SB.of[m] = self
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
function Soldier:pose(name, on, fade, sure)
	local t = self.T[name]
	if not t then return end
	if on and not sure and (name == "aim" or name == "idle") and (self.held ~= "gun" and self.held ~= "tube" or os.clock() < (self.drawn or 0) - 0.1) then return end -- his hands are busy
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
	Turn.look(self.root, to, a)
end
function Soldier:free() -- he looks where he walks
	Turn.free(self.root)
	self.hum.AutoRotate = true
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
-- a hop, only over something low right in front (or where the path says so)
function Soldier:hop(now, to, sure)
	if now < (self.hopAt or 0) then return end
	local p = self.root.Position
	local d = flat(to - p)
	if d.Magnitude < 0.3 then return end
	d = d.Unit * 3.6
	if not sure then
		local q = RaycastParams.new()
		q.FilterType, q.FilterDescendantsInstances, q.RespectCanCollide = Enum.RaycastFilterType.Exclude, { self.m }, true
		if not workspace:Raycast(p - Vector3.new(0, 2.1, 0), d, q) or workspace:Raycast(p + Vector3.new(0, 1.8, 0), d, q) then return end
	end
	self.hopAt = now + 1.6
	self.hum.Jump = true
end
function Soldier:step(now, dt)
	local g = self.goal
	if not g then return true end
	local p = self.root.Position
	if dist2(p, g) < 2 and math.abs(p.Y - self.hip - g.Y) < 5 then self:halt() return true end
	self.hum.WalkSpeed = (self.speed or 11) * (self.role.slow or 1) * Body.legs(self.m)
	self.moved = (self.moved or 0) * 0.8 + dist2(p, self.lastP or p) * 0.2
	if dist2(p, self.lastP or p) < 0.25 * dt * (self.speed or 11) then self.stuck = (self.stuck or 0) + dt else self.stuck = 0 end
	self.lastP = p
	if self.stuck > 0.7 then
		self.stuck, self.pathAt = 0, 0
		self.fails = (self.fails or 0) + 1
		self:hop(now, self.wps and self.wps[self.wi] and self.wps[self.wi].Position or g)
		self.wps = nil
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
			if w.Action == Enum.PathWaypointAction.Jump and dist2(p, w.Position) < 5 then self:hop(now, w.Position, true) end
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
	if want and self.leg and want ~= self.leg and want ~= self.legNext then self.legNext = want want = self.leg else self.legNext = nil end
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
-- what is in the hands: "gun", "pistol" or "knife". The others hang on him: the rifle on the back, the pistol on the hip, the knife on
-- the belt (HolsterKit), and every change is a move of the arm. Gives back how long it takes
function Soldier:arm()
	local m, hand = self.m, self.hand
	if not (self.gun and self.grip and hand and m:FindFirstChild("LowerTorso")) then return end
	local c = Holster.new(m, hand, function(key) return self.clip(key, false) end)
	c:add("gun", { model = self.gun, motor = self.grip, home = self.gripHome, muzzle = self.rifleMuzzle, kind = "back", inHand = true, mark = function(on)
		self.gun.Name = on and "Gun" or "Slung"
		self.gun:SetAttribute("NpcGun", on and m:GetAttribute("Rifle") or nil)
		if on then self.muzzle = self.rifleMuzzle end
	end })
	self.gun:SetAttribute("NpcGun", m:GetAttribute("Rifle"))
	for _, what in ipairs({ "pistol", "knife" }) do
		local id = what == "pistol" and (SB.PISTOL[self.sq.army] or "USP") or "CombatKnife"
		local spec = Army.spec(id) or {}
		local src = what == "pistol" and WeaponModels:FindFirstChild(spec.modelName or "") or what == "knife" and SS:FindFirstChild("ItemTemplates") and SS.ItemTemplates:FindFirstChild("CombatKnife")
		if src then
			local g = src:Clone()
			if what == "pistol" then NpcGun.dress(g, id, m) end
			local handle = g:FindFirstChild("Handle") or g.PrimaryPart or g:FindFirstChildWhichIsA("BasePart", true)
			for _, d in ipairs(g:GetDescendants()) do
				if d:IsA("BasePart") then d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.Massless, d.CastShadow = false, false, false, false, true, false elseif d:IsA("ProximityPrompt") or d:IsA("BaseScript") or d:IsA("ValueBase") then d:Destroy() end
			end
			g.Name = what == "pistol" and "Sidearm" or "Knife"
			local mo = Instance.new("Motor6D")
			mo.Name, mo.Part0, mo.Part1 = what == "pistol" and "WeaponGripB" or "WeaponGripC", m.LowerTorso, handle
			local muzzle = g:FindFirstChild("End", true) or handle
			g.Parent = m
			mo.Parent = handle
			c:add(what, { model = g, motor = mo, home = what == "pistol" and Holster.grip(spec, hand) or Holster.bladeGrip(hand, -60), kind = what == "pistol" and "hip" or "belt", mark = function(on)
				if what == "pistol" then g.Name = on and "Gun" or "Sidearm" g:SetAttribute("NpcGun", on and id or nil) end
				if on then self.muzzle = muzzle end
			end })
			if what == "pistol" then self.pistolSpec = spec end
		end
	end
	if self.shells then self:tube(c) end
	self.carry = c
end
-- the launcher of a heavy: it rides on the back beside the machine gun
function Soldier:tube(c)
	local m, hand = self.m, self.hand
	local id = SB.TUBE and SB.TUBE[self.sq.army] and specOf(SB.TUBE[self.sq.army]) and SB.TUBE[self.sq.army] or "Gustaf"
	local spec = specOf(id)
	local src = spec and WeaponModels:FindFirstChild(spec.modelName or "")
	if not src then self.shells = nil return end
	local g = src:Clone()
	NpcGun.dress(g, id, m)
	for _, d in ipairs(g:GetDescendants()) do if d:IsA("BasePart") then d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.Massless, d.CastShadow = false, false, false, false, true, false end end
	local handle = g:FindFirstChild("Handle") or g:FindFirstChildWhichIsA("BasePart", true)
	g.Name = "Tube"
	local mo = Instance.new("Motor6D")
	mo.Name, mo.Part0, mo.Part1 = "WeaponGripD", m.LowerTorso, handle
	local muzzle = g:FindFirstChild("End", true) or handle
	g.Parent = m
	mo.Parent = handle
	g:SetAttribute("NpcGun", nil)
	c:add("tube", { model = g, motor = mo, home = Holster.grip(spec, hand), muzzle = muzzle, kind = "back", lift = 0.34, mark = function(on)
		g.Name = on and "Gun" or "Tube"
		g:SetAttribute("NpcGun", on and id or nil)
		if on then self.muzzle = muzzle end
	end })
	self.tubeSpec, self.tubeModel = spec, g
end
function Soldier:hands(what, k)
	local c = self.carry
	if not c or self.held == what or not c.W[what] then return 0 end
	self.held = what
	for _, n in ipairs({ "aim", "idle" }) do self:pose(n, false, 0.1) end
	if self.P then for _, t in pairs(self.P) do if t.IsPlaying then t:Stop(0.1) end end end
	NpcGun.aim(self.m, nil, false)
	if what == "pistol" then self.P = self.P or { idle = self.clip("Weapon/Pistol Idle", true), aim = self.clip("Weapon/Pistol Aim", true), shoot = self.clip("Weapon/Pistol Shoot", false) } end
	local t = c:to(what, k, function()
		if self.dead then return end
		if what == "gun" or what == "tube" then self:pose("idle", true, 0.15, true) elseif what == "pistol" and self.P.idle then self.P.idle:Play(0.15) end
	end)
	self.drawn = os.clock() + t
	self.nextShot = math.max(self.nextShot or 0, self.drawn)
	return t
end
SB.TUBE = { Union = "RPG7", Dragon = "RPG7", Great = "RPG7" } -- (Jan 2 2027) the Pact's heavies; everybody else has the Gustaf
SB.PISTOL = { Union = "Handgun", Dragon = "Handgun", Great = "Handgun", Sakura = "USP", Federation = "USP", Jade = "USP" }
-- a clip of the players' own body moves, loaded the first time it is needed
function Soldier:act(key, fade, speed)
	self.moves = self.moves or {}
	local c = self.moves[key]
	if c == nil then c = self.clip("Player/" .. key, false) or false self.moves[key] = c end
	if c then c:Play(fade or 0.06, 1, speed or 1) end
	return c
end

-- the dead close by: the nearest, how far, how many within 13 studs, and which way they stand
function Soldier:danger(now)
	if now < (self.dangerAt or 0) and (not self.near or self.near.Parent) then return self.near, self.nearD, self.crowd or 0, self.crowdPos end
	self.dangerAt = now + 0.15
	local me, best, bd, n, sum = self.root.Position, nil, 30, 0, Vector3.zero
	local en = workspace:FindFirstChild("Enemies")
	for _, e in ipairs(en and en:GetChildren() or {}) do
		if not e:GetAttribute("Human") and not e:GetAttribute("PlayDead") then
			local r, h = e:FindFirstChild("HumanoidRootPart"), e:FindFirstChildOfClass("Humanoid")
			local st = e:GetAttribute("AIState")
			if r and h and h.Health > 0 and st ~= "Dead" and math.abs(r.Position.Y - me.Y) < 5 then
				local d = dist2(r.Position, me)
				if d < 13 and st ~= "Ragdoll" then n += 1 sum += r.Position end
				if d < bd then best, bd = e, d end
			end
		end
	end
	self.near, self.nearD, self.crowd, self.crowdPos = best, bd, n, n > 0 and sum / n or nil
	return best, bd, n, self.crowdPos
end
local function hurtHuman(self, t, dmg) -- a blade or a blast on a person
	local h = t:FindFirstChildOfClass("Humanoid")
	if not h or h.Health <= 0 then return end
	if self.sq.side then t:SetAttribute("LastHitName", self.name) t:SetAttribute("LastHitSide", self.sq.side) t:SetAttribute("LastHitWhen", os.clock()) end
	t:SetAttribute("LastHitFrom", self.root.Position)
	h:TakeDamage(dmg)
end
-- one move at arm's length, the players' own: parry and answer, kick a staggered one down, stomp, sweep two or more, or the knife
function Soldier:strike(now, e, er)
	if now < (self.strikeAt or 0) then return end
	local st, brain, eh = e:GetAttribute("AIState"), brainOf(e), e:FindFirstChildOfClass("Humanoid")
	local me = { Character = self.m }
	local human = e:GetAttribute("Human") or Players:GetPlayerFromCharacter(e) ~= nil
	local function close(r) return er.Parent and eh and eh.Health > 0 and dist2(er.Position, self.root.Position) < (r or 7.5) end
	local function floor_(d, f) if brain and brain.config and brain.config.CanBeKicked ~= false then pcall(function() brain:knockDown(me, d, f) end) else eh:TakeDamage(d) end end
	self:face(er.Position, 1)
	if st == "GettingUp" then return end
	if human then
		if self.held ~= "knife" then self.strikeAt = now + self:hands("knife", 1.7) return end
		self:act(math.random() < 0.5 and "Melee Light A" or "Melee Light B")
		task.delay(0.2, function() if close() and not self.dead then hurtHuman(self, e, Players:GetPlayerFromCharacter(e) and 18 or 34) end end)
		self.strikeAt = now + 0.85
	elseif st == "Ragdoll" then
		self:act("Stomp")
		task.delay(0.32, function() if close(6) and not self.dead then eh:TakeDamage(34) end end)
		self.strikeAt = now + 1.0
	elseif st == "Attack" and now >= (self.parryAt or 0) then
		self.parryAt = now + 3.5
		self:act("Parry")
		task.delay(0.12, function() if brain and e.Parent and not self.dead then pcall(function() brain:enterStagger() end) end end)
		task.delay(0.45, function() if close() and not self.dead then self:act("Parry Counter") task.delay(0.2, function() if close() and not self.dead then floor_(28, 22) end end) end end)
		self.strikeAt = now + 1.2
	elseif st == "Stagger" or (self.crowd or 0) >= 2 and now >= (self.sweepAt or 0) then
		if (self.crowd or 0) >= 2 then
			self.sweepAt = now + 3
			self:act("Kick Roundhouse")
			task.delay(0.3, function()
				if self.dead then return end
				local en, k = workspace:FindFirstChild("Enemies"), 0
				for _, o in ipairs(en and en:GetChildren() or {}) do
					local r2, h2 = o:FindFirstChild("HumanoidRootPart"), o:FindFirstChildOfClass("Humanoid")
					if k < 3 and not o:GetAttribute("Human") and r2 and h2 and h2.Health > 0 and (r2.Position - self.root.Position).Magnitude < 7.5 then
						k += 1
						local b2 = brainOf(o)
						if b2 and b2.config and b2.config.CanBeKicked ~= false then pcall(function() b2:knockDown(me, 14, 26) end) else h2:TakeDamage(18) end
					end
				end
			end)
			self.strikeAt = now + 1.15
		else
			self:act("Kick")
			task.delay(0.22, function() if close() and not self.dead then floor_(12, 22) end end)
			self.strikeAt = now + 0.95
		end
	else
		if self.held ~= "knife" then
			-- a kick for room first, then the rifle goes over the shoulder and the knife comes out
			if now > (self.kickAt or 0) and er.Parent then
				self.kickAt = now + 3
				self:act("Kick")
				task.delay(0.22, function() if close() and not self.dead then floor_(12, 22) end end)
				task.delay(0.5, function() if not self.dead then self:hands("knife", 1.7) end end)
				self.strikeAt = now + 1.05
			else self.strikeAt = now + self:hands("knife", 1.7) end
			self:say(pick(SAY.knife))
			return
		end
		self:act((self.stab or 0) % 2 == 0 and "Melee Light A" or "Melee Light B")
		self.stab = (self.stab or 0) + 1
		task.delay(0.18, function()
			if not close() or self.dead then return end
			eh:TakeDamage(e.Name:find("^Boss_") and 8 or 26)
			if brain and math.random() < 0.4 then pcall(function() brain:enterStagger() end) end
		end)
		self.strikeAt = now + 0.62
	end
	self:say(pick(SAY.knife))
end
-- a step away from them that is really free
function Soldier:giveGround(from, len)
	local p = self.root.Position
	local away = flat(p - from)
	away = away.Magnitude > 0.1 and away.Unit or -self.root.CFrame.LookVector
	for _, deg in ipairs({ 0, 35, -35, 70, -70 }) do
		local q = p + CFrame.Angles(0, math.rad(deg), 0):VectorToWorldSpace(away) * len
		if Nav.hasDirectClearance(p, q, 1.4, 2.5, self.m) then return q end
	end
	return nil
end
-- the dead have come close. true = this is all he does right now
function Soldier:closeFight(now)
	local e, d, crowd, mid = self:danger(now)
	local er = e and e:FindFirstChild("HumanoidRootPart")
	if not er or d > 24 then
		if self.held ~= "gun" and now > (self.keepUntil or 0) then self:hands("gun") end
		return false
	end
	local quiet = self:isQuiet()
	if quiet and d > 7 then return false end
	local empty = quiet or self.ammo <= 0 or self.reloadUntil ~= nil
	-- nobody stands there with an open rifle while they walk up to him
	if self.reloadUntil and d < 15 and self.reloadUntil - now > 0.6 then
		self.reloadUntil, self.ammo = nil, 0
		if self.T.reload then self.T.reload:Stop(0.1) end
		empty = true
	end
	if d < 6.2 then
		self:crouch(false)
		self:aimSync(nil)
		if (empty or d < 4.6 or self.held == "knife") then
			self:halt()
			self:strike(now, e, er)
			self.keepUntil = now + 1.6
			return true
		end
	end
	if quiet or d > (empty and 24 or 15) and crowd < 3 then
		if self.held ~= "gun" and now > (self.keepUntil or 0) then self:hands("gun") end
		return false
	end
	-- shoot and step back; with an empty rifle the sidearm comes out
	if empty and self.held ~= "pistol" and self.pistolAmmo > 0 then self:hands("pistol", 1.6) self:say(pick(SAY.pistol)) end
	if self.held == "knife" and not empty and d > 6.5 then self:hands("gun", 1.4) end
	self.keepUntil = now + 1.2
	self:crouch(false)
	if (d < 11 or crowd >= 3) and now > (self.backAt or 0) then
		self.backAt = now + 0.7
		local q = self:giveGround(mid or er.Position, 9)
		if q then self:go(q, crowd >= 3 and 14 or 10) if crowd >= 3 then self:say(pick(SAY.back)) end end
	end
	self:step(now, self.sq.dt)
	local tp = aimAt(e) or er.Position
	self:face(tp, 0.6)
	local pistol = self.held == "pistol"
	if pistol and now > (self.drawn or 0) and self.P and self.P.aim and not self.P.aim.IsPlaying then self.P.aim:Play(0.12) end
	if not pistol then self:pose("aim", true) end
	self:aimSync(tp, pistol)
	if now > (self.drawn or 0) and now > (self.nextShot or 0) and self:canSee(e) then
		if pistol then
			if self.pistolAmmo > 0 then
				self.pistolAmmo -= 1
				self.nextShot = now + 0.24
				self:fire(now, e, "dead", self.pistolSpec)
			elseif d > 9 and not self.pistolReload then
				self.pistolReload = true
				task.delay(1.5, function() self.pistolAmmo, self.pistolReload = 8, nil end)
			end
		elseif self.ammo > 0 then self.nextShot = now + 0.13 self:fire(now, e, "dead") end
	end
	return true
end

-- a car comes straight at him: out of the way
function Soldier:dodge(now)
	if now < (self.carAt or 0) then return self.dodging and now < self.dodging end
	self.carAt = now + 0.25
	local f = workspace:FindFirstChild("Vehicles")
	local me = self.root.Position
	for _, v in ipairs(f and f:GetChildren() or {}) do
		local ch = v:IsA("Model") and (v.PrimaryPart or v:FindFirstChild("Chassis"))
		if ch and ch:IsA("BasePart") then
			local vel = flat(ch.AssemblyLinearVelocity)
			local to = flat(me - ch.Position)
			if vel.Magnitude > 16 and to.Magnitude < vel.Magnitude * 1.3 + 8 and to.Magnitude > 2 and vel.Unit:Dot(to.Unit) > 0.9 then
				local side = vel.Unit:Cross(Vector3.yAxis)
				if side:Dot(to) < 0 then side = -side end
				for _, s in ipairs({ side, -side }) do
					if Nav.hasDirectClearance(me, me + s * 9, 1.2, 3, self.m) then
						self:go(me + s * 9, 19)
						self.dodging = now + 0.8
						self:say(pick(SAY.car))
						return true
					end
				end
			end
		end
	end
	-- and away from a grenade that lies here
	for g in pairs(SB.nades) do
		if g.Parent and dist2(g.Position, me) < 15 then
			local q = self:giveGround(g.Position, 16)
			if q then self:go(q, 18) self.dodging = now + 1.2 self:say(pick(SAY.away)) return true end
		end
	end
	return false
end

-- a hand grenade at somebody who will not come out. It lies there for a moment: whoever sees it can run
function Soldier:throw(now, at)
	local sq = self.sq
	local from = self.head.Position + self.root.CFrame.LookVector * 1.5 + Vector3.new(0, 0.6, 0)
	local to = at - from
	local d = flat(to).Magnitude
	local high = Vector3.new(0, 7 + d * 0.12, 0)
	rp.FilterDescendantsInstances = seeThrough(sq)
	if workspace:Raycast(from, high, rp) or workspace:Raycast(from + high, at + high - (from + high), rp) then return false end
	sq.nadeAt = now + 26 + math.random() * 10
	self:say(pick(SAY.nade), true)
	self:act("Melee Light A", 0.1, 0.8)
	task.delay(0.35, function()
		if self.dead then return end
		local src = HG:FindFirstChild("InspectModels") and HG.InspectModels:FindFirstChild("Grenade")
		local ball = Instance.new("Part")
		ball.Name, ball.Shape, ball.Size, ball.Transparency, ball.CanCollide, ball.CanQuery, ball.CustomPhysicalProperties = "NpcGrenade", Enum.PartType.Ball, Vector3.one * 0.7, 1, true, false, PhysicalProperties.new(2, 0.9, 0.12, 5, 5)
		ball.CFrame = CFrame.new(from)
		if src then
			local g = src:Clone()
			local cf, s = g:GetBoundingBox()
			local k = 0.8 / math.max(s.X, s.Y, s.Z)
			g:ScaleTo(k * g:GetScale())
			cf = g:GetBoundingBox()
			for _, x in ipairs(g:GetDescendants()) do
				if x:IsA("BasePart") then
					x.CFrame = ball.CFrame * cf:ToObjectSpace(x.CFrame)
					x.Anchored, x.CanCollide, x.CanQuery, x.CanTouch, x.Massless = false, false, false, false, true
					local w = Instance.new("WeldConstraint") w.Part0, w.Part1, w.Parent = ball, x, x
				end
			end
			g.Parent = ball
		end
		ball.Parent = folder("AllyFX")
		local time_ = math.clamp(d / 38, 0.7, 1.6)
		ball.AssemblyLinearVelocity = flat(to) / time_ + Vector3.new(0, to.Y / time_ + workspace.Gravity * time_ / 2, 0)
		ball.AssemblyAngularVelocity = Vector3.new(8, 3, 5)
		pcall(function() ball:SetNetworkOwner(nil) end)
		SB.nades[ball] = true
		task.wait(time_ + 1.9)
		SB.nades[ball] = nil
		local pos = ball.Position
		ball:Destroy()
		local boom = hook("Explode")
		if boom then boom:Fire(pos, { radius = 12, damage = 0, building = 130, kind = "grenade" }) end
		local function near(t, r, amount)
			local dd = (r.Position - pos).Magnitude
			if dd > 13 then return end
			local q = RaycastParams.new()
			q.FilterType, q.FilterDescendantsInstances, q.RespectCanCollide = Enum.RaycastFilterType.Exclude, { t }, true
			local w = workspace:Raycast(pos + Vector3.new(0, 0.6, 0), r.Position - pos, q)
			if w and (w.Position - r.Position).Magnitude > 3 then return end
			hurtHuman(self, t, amount * (1 - dd / 15))
		end
		for _, p in ipairs(Players:GetPlayers()) do
			local c = p.Character
			local r = c and c:FindFirstChild("HumanoidRootPart")
			if r and not (sq.side and p:GetAttribute("WarSide") == sq.side) and (c:GetAttribute("SpawnShieldUntil") or 0) <= workspace:GetServerTimeNow() then near(c, r, 62) end
		end
		for _, n in ipairs({ "Enemies", "Allies" }) do
			for _, m in ipairs(workspace:FindFirstChild(n) and workspace[n]:GetChildren() or {}) do
				local r = m:FindFirstChild("HumanoidRootPart")
				if r and m ~= self.m and not (m:GetAttribute("Human") and m:GetAttribute("Side") == sq.side and m:GetAttribute("Army") == sq.army) then near(m, r, m:GetAttribute("Human") and 80 or 130) end
			end
		end
	end)
	return true
end

-- seeing and shooting -----------------------------------------------------
-- a bullet takes the window out and flies on
local function paneShot(from, dir, rp)
	local hit = workspace:Raycast(from, dir, rp)
	for _ = 1, 2 do
		if not (hit and hit.Instance:GetAttribute("Glass")) then break end
		if _G.TLN_HitTown then pcall(_G.TLN_HitTown, hit.Instance, 1, hit.Position, dir.Unit) end
		local on = hit.Position + dir.Unit * 0.6
		hit = workspace:Raycast(on, dir - dir.Unit * (on - from).Magnitude, rp)
	end
	return hit
end
function Soldier:canSee(t, from)
	from = from or self.head.Position
	rp.FilterDescendantsInstances = seeThrough(self.sq)
	for _, n in ipairs({ "UpperTorso", "Torso", "Head" }) do
		local p = t:FindFirstChild(n)
		if p then
			local hit = workspace:Raycast(from, p.Position - from, rp)
			for _ = 1, 2 do if hit and hit.Instance:GetAttribute("Glass") then local on = hit.Position + (p.Position - from).Unit * 0.6 hit = workspace:Raycast(on, p.Position - on, rp) end end -- a window hides nobody
			if not hit or hit.Instance:IsDescendantOf(t) then return true end
			local hum = t:FindFirstChildOfClass("Humanoid")
			local seat = hum and hum.SeatPart
			if seat and hit.Instance:IsDescendantOf(seat:FindFirstAncestorOfClass("Model") or seat) then return true, true end -- in the truck: they shoot the truck
		end
	end
	return false
end
-- crouching, lying down or the Great Nation's perk: you are noticed later (character attribute SeenShare), but not while you shoot
local Stance = require(game:GetService("ReplicatedStorage").HorrorGame.Modules:WaitForChild("Stance"))
local function seenShare(t)
	if (tonumber(t:GetAttribute("SmokeUntil")) or 0) > workspace:GetServerTimeNow() then return 0.12 end
	local k = (tonumber(t:GetAttribute("SeenShare")) or 1) * Stance.share(t, Stance.SEEN)
	if k >= 1 or workspace:GetServerTimeNow() - (tonumber(t:GetAttribute("ShotAt")) or 0) < 3 then return 1 end
	return k
end
function Soldier:targets()
	local out, me = {}, self.root.Position
	local function add(t, w, kind)
		local h, r = t:FindFirstChildOfClass("Humanoid"), t:FindFirstChild("HumanoidRootPart")
		if h and r and h.Health > 0 and t:GetAttribute("Downed") ~= true then
			local d = (r.Position - me).Magnitude
			if self.sq.focus == t and (self.sq.focusUntil or 0) > os.clock() then w *= 0.25 end
			-- eyes in front: whoever comes from behind and does not shoot is noticed late
			if t ~= self.target and d > 20 and kind ~= "dead" and not (self.sq.contact and os.clock() - self.sq.contact.t < 6) then
				local to = flat(r.Position - me)
				if to.Magnitude > 1 and flat(self.root.CFrame.LookVector):Dot(to.Unit) < 0.15 and os.clock() - (self.hitAt or 0) > 4 and workspace:GetServerTimeNow() - (tonumber(t:GetAttribute("ShotAt")) or 0) > 3 then return end
			end
			if d < 170 * ((t == self.target and (tonumber(t:GetAttribute("SmokeUntil")) or 0) < workspace:GetServerTimeNow()) and 1 or seenShare(t)) then out[#out + 1] = { t, d * w, d, kind, r } end
		end
	end
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character and p:GetAttribute("InGame") ~= false and not (self.sq.side and p:GetAttribute("WarSide") == self.sq.side) and (p.Character:GetAttribute("SpawnShieldUntil") or 0) <= workspace:GetServerTimeNow() then add(p.Character, 1, "player") end
	end
	local al = workspace:FindFirstChild("Allies")
	for _, m in ipairs(al and al:GetChildren() or {}) do if m:GetAttribute("Targetable") == true then add(m, 1.15, "ally") end end
	local en = workspace:FindFirstChild("Enemies")
	for _, m in ipairs(en and en:GetChildren() or {}) do if m:GetAttribute("PlayDead") then continue end if not m:GetAttribute("Human") then add(m, 0.7, "dead") elseif self.sq.side then if m:GetAttribute("Side") ~= self.sq.side then add(m, 1.0, "human") end elseif m:GetAttribute("Army") ~= self.sq.army then add(m, 1.1, "human") end end
	table.sort(out, function(a, b) return a[2] < b[2] end)
	return out
end
function Soldier:look_(now)
	if now < (self.lookAt or 0) then return end
	self.lookAt = now + (self.target and 0.2 or 0.13) + math.random() * 0.08
	local best
	for i, c in ipairs(self:targets()) do
		if i > 4 or (c[4] == "dead" and c[3] > 45) then if i > 4 then break end continue end
		local seen, inTruck = self:canSee(c[1])
		if seen and not (inTruck and SB.steel(c[1])) then best = c best.truck = inTruck break end
	end
	if best then
		self.target, self.kind, self.inTruck = best[1], best[4], best.truck
		self.seenAt, self.lastSeen = now, best[5].Position
		self.exposed = (self.exposed or 0) + 0.25
		if self.target ~= self.aimed then self.aimed, self.aimFrom = self.target, now end
		if best[4] ~= "dead" then self.sq.known[best[1]] = { pos = best[5].Position, t = now } end
		if best[4] ~= "dead" then self.sq.contact = { pos = best[5].Position, t = now, who = best[1] } end
	else
		self.exposed = 0
		if self.target and now - (self.seenAt or 0) > 1.2 then self.target = nil end
		local c = self.sq.contact
		if c and now - c.t < (self.sq.side and 7 or 14) then self.lastSeen = c.pos end
	end
end
function Soldier:fire(now, tt, kk, sp, anyWay)
	local t, kind, spec = tt or self.target, kk or self.kind, sp or self.spec
	if not t or not t.Parent or (not sp and self.ammo <= 0) or now < (self.drawn or 0) or (not sp and self.held ~= "gun") then return false end
	local goal = aimAt(t)
	if not goal then return false end
	local to = goal - self.root.Position
	if not anyWay and self.root.CFrame.LookVector:Dot(flat(to).Magnitude > 0.1 and flat(to).Unit or self.root.CFrame.LookVector) < 0.86 then return false end
	if not sp then self.ammo -= 1 end
	local r = t:FindFirstChild("HumanoidRootPart")
	local speed = r and r.AssemblyLinearVelocity.Magnitude or 0
	local d = to.Magnitude
	-- a fair fight: the first rounds go wide, moving and distance help you, standing in the open does not
	local chance = kind == "dead" and 0.75 or math.clamp(0.50 - d / 360 - speed * 0.010 + math.min(self.exposed or 0, 4) * 0.045, 0.07, kind == "human" and 0.66 or 0.58) * (self.sq.skill or 1) * Body.arms(self.m)
	if kind ~= "dead" then -- his job, whether he stands still and kneels, whether rounds are coming his way
		chance *= self.role.acc * (self.low and 1.1 or 1) * (self.root.AssemblyLinearVelocity.Magnitude > 7 and 0.7 or 1) * (now < (self.pressed or 0) and 0.7 or 1)
	end
	local from = self.muzzle.Position
	local at = goal
	local hitIt = math.random() < chance
	if not hitIt then
		local side = to.Unit:Cross(Vector3.yAxis)
		at += side * (math.random() < 0.5 and -1 or 1) * (1.6 + math.random() * 1.8) + Vector3.new(0, math.random() * 2.2 - 0.6, 0)
	end
	rp.FilterDescendantsInstances = seeThrough(self.sq)
	local dir = (at - from).Unit * math.min(260, (at - from).Magnitude + 40)
	local hit = paneShot(from, dir, rp)
	local stop = hit and hit.Position or from + dir
	if hit then
		local th = t:FindFirstChildOfClass("Humanoid")
		if hit.Instance:IsDescendantOf(t) then
			if hitIt and th then
				-- the gun decides, and where it lands (BodyHealth): a rifle round from a soldier counts as 10 points on a player
				local dmg = Body.npc(kind, spec)
				if t.Name:find("^Boss_") then dmg *= 0.3 end -- the big ones are for the players
				t:SetAttribute("LastHitFrom", from)
				if self.sq.side then
					t:SetAttribute("LastHitName", self.name) t:SetAttribute("LastHitSide", self.sq.side) t:SetAttribute("LastHitWhen", os.clock())
				end
				th:TakeDamage((Body.hit(t, th, Body.somewhere(kind == "player" and 0.05 or 0.1), dmg)))
			end
		elseif self.inTruck then
			local seat = th and th.SeatPart
			if seat and hit.Instance:IsDescendantOf(seat:FindFirstAncestorOfClass("Model") or seat) then
				local car = seat:FindFirstAncestorOfClass("Model")
				while car and car.Parent and car.Parent.Name ~= "Vehicles" and car.Parent ~= workspace do car = car.Parent end
				if self.sq.side and _G.TLN_VehicleHurt and car and car:IsA("Model") then _G.TLN_VehicleHurt(car, tonumber(spec.damage) or 40, self:who(), self.role.gun == "mg" and "hmg" or "bullet", from, hit.Position, hit.Instance)
				else
					local hooks = SS:FindFirstChild("GameHooks")
					local api = hooks and hooks:FindFirstChild("ConvoyServiceAPI")
					if api then pcall(api.Invoke, api, "DamageHull", 5) end
				end
			end
		end
	end
	local other = not hitIt and SB.of[t] -- it went past his ear: he keeps his head down for a moment
	if other then other.pressed = now + 0.9 end
	self.firedAt = now
	local info = { flesh = hit ~= nil and hitIt and hit.Instance:IsDescendantOf(t), n = hit and hit.Normal, part = hit and hit.Instance }
	local struck = hit ~= nil and (info.flesh or not hit.Instance:IsDescendantOf(t))
	local kick = sp and self.P and self.P.shoot or self.T.shoot
	if kick then kick:Play(0.02) end
	if shot then
		for _, p in ipairs(Players:GetPlayers()) do
			local c = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if c and (c.Position - from).Magnitude < 380 then shot:FireClient(p, from, stop, spec.fireSoundId, struck, self.m, info) end
		end
	end
	return true
end

-- fire at the place where somebody hides, so he keeps his head down (it can hit, but seldom does)
function Soldier:suppress(now, pos)
	if self.ammo <= 4 or now < (self.nextShot or 0) or self.held ~= "gun" or now < (self.drawn or 0) then return end
	local from = self.muzzle.Position
	local at = pos + Vector3.new((math.random() - 0.5) * 4, 0.6 + math.random() * 2, (math.random() - 0.5) * 4)
	if self.root.CFrame.LookVector:Dot(flat(at - from).Unit) < 0.86 then return end
	self.ammo -= 1
	self.supp = (self.supp or 0) + 1
	self.nextShot = now + (self.supp % 4 == 0 and 0.7 + math.random() * 0.5 or 0.13)
	rp.FilterDescendantsInstances = seeThrough(self.sq)
	local dir = (at - from).Unit * math.min(260, (at - from).Magnitude + 20)
	local hit = paneShot(from, dir, rp)
	local stop = hit and hit.Position or from + dir
	local m = hit and hit.Instance:FindFirstAncestorOfClass("Model")
	local h = m and m:FindFirstChildOfClass("Humanoid")
	if h and h.Health > 0 and not (self.sq.side and (m:GetAttribute("Side") == self.sq.side or (Players:GetPlayerFromCharacter(m) and Players:GetPlayerFromCharacter(m):GetAttribute("WarSide") == self.sq.side))) then hurtHuman(self, m, 7) end
	if self.T.shoot then self.T.shoot:Play(0.02) end
	if shot then
		local info = { flesh = h ~= nil, n = hit and hit.Normal, part = hit and hit.Instance }
		for _, p in ipairs(Players:GetPlayers()) do
			local c = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if c and (c.Position - from).Magnitude < 380 then shot:FireClient(p, from, stop, self.spec.fireSoundId, hit ~= nil, self.m, info) end
		end
	end
end

-- cover: a spot that something solid hides, with a step to the side (or up) from which they can shoot
function Soldier:findCover(threat, near, to)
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
		for _, r in ipairs(self.sq.side and { 6, 13, 22, 32, 43 } or { 6, 13, 22 }) do
			local p = me + Vector3.new(math.cos(ang) * r, 0, math.sin(ang) * r)
			if dist2(p, self.sq.centre) < self.sq.leash + (to and 30 or 0) and (not to or dist2(p, to) < dist2(self.root.Position, to) - 4) then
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
								local s = dist2(self.root.Position, g.Position) * (to and 0.5 or 1) + math.abs(td - (self.role.near + self.role.far) * 0.42) * 0.35 + (up and 0 or 4) + (to and dist2(g.Position, to) * 0.7 or 0)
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
	self:struck(self.hitAt)
	if self.sq.quietUntil and os.clock() < self.sq.quietUntil then self.sq.quietUntil = nil self:say(pick(SAY.loud), true) end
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
	-- (ragdoll 1) limp, the same way as a player (ServerStorage.Ragdoll)
	local dir = Vector3.new(m:GetAttribute("LastHitDirX") or 0, 0, m:GetAttribute("LastHitDirZ") or 0)
	require(SS:WaitForChild("Ragdoll")).on(m, { push = dir.Magnitude > 0.05 and dir.Unit * 10 or Vector3.zero })
	-- what they carried
	local a = Army.ARMY[sq.army]
	local list = {}
	if sq.onMan then task.spawn(sq.onMan, self) end
	for _, d in ipairs(not sq.side and a.drops or {}) do
		if math.random() < (d[4] or 1) then list[#list + 1] = { id = d[1], q = math.random(d[2], d[3]) } end
	end
	local hooks = SS:FindFirstChild("GameHooks")
	local bag = hooks and hooks:FindFirstChild("DropBag")
	if bag and #list > 0 then bag:Fire(self.root.Position, list, self.name) end
	game:GetService("Debris"):AddItem(m, sq.side and 14 or 45)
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
	if self:closeFight(now) then self:legs() return end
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
function Soldier:isQuiet() return self.sq.quietUntil ~= nil and os.clock() < self.sq.quietUntil end
-- not two on one spot
function Soldier:roomy(now)
	if now < (self.roomAt or 0) then return end
	self.roomAt = now + 0.8 + math.random() * 0.4
	for _, o in ipairs(self.sq.men) do
		if o ~= self and not o.dead and o.n < self.n then
			local d = flat(self.root.Position - o.root.Position)
			if d.Magnitude < 3.6 then
				local q = self:giveGround(d.Magnitude > 0.2 and o.root.Position or o.root.Position + Vector3.new(math.random() - 0.5, 0, math.random() - 0.5), 5)
				if q then self:go(q, 9) self.home = Nav.snapToGround(q, self.m, 4, 12) or q end
				return
			end
		end
	end
end
-- sitting in a truck: he looks out and shoots what he sees
function Soldier:riding(now)
	self:look_(now)
	local t = self.target
	if self.reloadUntil and now >= self.reloadUntil then self.reloadUntil, self.ammo = nil, self.mag end
	if self.ammo <= 0 and not self.reloadUntil then self.reloadUntil = now + NpcGun.reloadTime(self.spec) end
	if t and not self.reloadUntil and not self:isQuiet() and now > (self.nextShot or 0) and now - (self.seenAt or 0) < 0.5 then
		self.nextShot = now + (math.random() < 0.25 and 0.8 or 0.16)
		self:fire(now, nil, nil, nil, true)
	end
end
function Soldier:startReload(now)
	local rt = NpcGun.reloadTime(self.spec)
	self.reloadUntil = now + rt
	NpcGun.reloadClip(self.T.reload, rt)
	if shot then
		for _, p in ipairs(Players:GetPlayers()) do
			local c = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if c and (c.Position - self.root.Position).Magnitude < 120 then shot:FireClient(p, nil, self.root.Position, self.spec.reloadSoundId, false, self.m, { reload = rt }) end
		end
	end
	return rt
end

function Soldier:fight(now)
	local sq = self.sq
	if self.hum.SeatPart then return self:riding(now) end
	-- bandaging: nothing else until it is done, or until something is too close
	if self.patchUntil then
		if now >= self.patchUntil then
			self.patchUntil, self.patched = nil, true
			self.hum.Health = math.min(self.hum.MaxHealth, self.hum.Health + self.hum.MaxHealth * 0.45)
			self.lastHP = self.hum.Health
		elseif now - (self.hitAt or 0) < 0.4 or select(2, self:danger(now)) < 12 then self.patchUntil = nil local c = self.moves and self.moves.Healing if c then c:Stop(0.1) end
		else self:legs() return end
	end
	if self:closeFight(now) then self:legs() return end
	if self:dodge(now) then self:crouch(false) self:pose("aim", false) self:aimSync(nil) self:free() self:step(now, sq.dt) self:legs() return end
	self:look_(now)
	if self:job(now) then self:legs() return end -- the launcher, the wounded, a wall to build (SoldierMind)
	if sq.side and not self.target and self.lastSeen and now - (self.seenAt or 0) > 6 then
		self.lastSeen, self.cover, self.state = nil, nil, "stand"
		if sq.flanker == self then sq.flanker = nil end
		self:halt()
	end
	local quiet = self:isQuiet()
	local t = self.target
	local tp = t and t.Parent and aimAt(t) or self.lastSeen
	-- with a player: never lose them for a fight
	local order = sq.order
	local left = order and order.kind == "follow" and dist2(self.root.Position, self.home) > 36
	if left or (order and order.kind == "back" and now < order.untilT and dist2(self.root.Position, self.home) > 6) then tp, t, self.cover, self.state = nil, nil, nil, "stand" end
	if quiet and tp and (not t or dist2(self.root.Position, tp) > 9) then
		-- quiet: down, gun up, not a sound
		self:crouch(true)
		if order and order.kind == "follow" and dist2(self.root.Position, self.home) > 5 then self:go(self.home, 8) end
		self:step(now, sq.dt)
		if not self.goal then self:face(tp, 0.2) self:pose("aim", true) self:aimSync(tp) else self:free() self:pose("aim", false) self:aimSync(nil) end
		self:legs()
		return
	end
	local under = now - (self.hitAt or 0) < 1.6
	local hidden = now - (self.seenAt or 0)
	local calm = not t and hidden > 2.5 and (self.nearD or 99) > 25
	-- reload: when it is empty, or early, while it is quiet. Somebody covers him
	if not self.reloadUntil and self.held == "gun" and now > (self.drawn or 0) and (self.ammo <= 0 or (calm and self.ammo < self.mag * 0.4)) then
		local rt = self:startReload(now)
		if tp then
			self:say(pick(Army.SHOUT.reload))
			self.state, self.stateUntil = "hide", now + rt
			if self.cover then self:go(self.cover.pos, 13) end
			sq:coverMe(self, rt, now)
		end
	end
	if self.reloadUntil and now >= self.reloadUntil then self.reloadUntil, self.ammo = nil, self.mag end
	-- wounded and out of sight: a bandage, once
	if not self.patched and not self.patchUntil and self.hum.Health < self.hum.MaxHealth * 0.45 and calm and not self.reloadUntil and not left then
		self.patchUntil = now + 3.4
		self:halt()
		self:crouch(true)
		self:pose("aim", false)
		self:aimSync(nil)
		self:act("Healing", 0.2)
		self:say(pick(SAY.patch), true)
		return
	end
	if not tp then -- nobody to fight: hold the ground, everyone watches his own side
		self:pose("aim", false)
		self:aimSync(nil)
		local far = dist2(self.root.Position, self.home)
		local lim = order and order.kind == "follow" and 3.5 or sq.side and 5 or 4
		if far > lim then
			self:crouch(quiet)
			self:free()
			self:go(self.home, quiet and 8 or far > 26 and 19 or order and order.kind == "follow" and math.max(9, math.min(17, far * 1.1)) or sq.march or 9)
		elseif not self.goal then
			self:crouch(self.kneel == true or quiet)
			local a = math.rad(math.sin(now * 0.35 + self.n * 2) * 34)
			self:face(self.root.Position + CFrame.Angles(0, a, 0):VectorToWorldSpace(self.look) * 10, 0.08)
			self:roomy(now)
		end
		self:step(now, sq.dt)
		self:legs()
		return
	end
	-- a grenade for somebody who does not come out, or for a crowd of them
	if now > sq.nadeAt and not quiet and not self.reloadUntil and self.goal == nil then
		local d = dist2(self.root.Position, tp)
		local want = d > 24 and d < 60 and ((self.kind ~= "dead" and not t and hidden > 2.2 and hidden < 9) or (self.kind == "dead" and t and sq:deadNear(tp, 11) >= 4))
		if want and sq:clearOf(tp, 17) then if self:throw(now, tp) then self.nextShot = now + 1.3 else sq.nadeAt = now + 4 end end
	end
	-- pick what to do next
	if now > (self.thinkAt or 0) and not self.reloadUntil then
		self.thinkAt = now + 0.35 + math.random() * 0.3
		if sq.flanker == self and now > (self.flankUntil or 0) then sq.flanker = nil end
		if self:decide(now, tp, t, hidden, under, order) then -- (SoldierMind)
		elseif self.state ~= "flank" and not sq.flanker and sq.aliveN >= 3 and self.n ~= 1 and self.kind ~= "dead" and not order and now > (sq.flankAt or 0) and dist2(self.root.Position, tp) > 26 then
			-- one of them goes around the side while the others keep them busy
			local side = flat(tp - sq.centre).Unit:Cross(Vector3.yAxis) * (math.random() < 0.5 and 1 or -1)
			local spot = Nav.snapToGround(tp + side * 34 + flat(sq.centre - tp).Unit * 14 + Vector3.new(0, 4, 0), self.m, 6, 20)
			if spot and dist2(spot, sq.centre) < sq.leash + 25 then
				sq.flanker, sq.flankAt, self.state, self.flankUntil, self.cover = self, now + 16, "flank", now + 9, nil
				self:go(spot, 16)
				self:say(pick(Army.SHOUT.flank))
				for _, o in ipairs(sq.men) do if o ~= self and not o.dead and not o.reloadUntil then o.coverUntil = now + 5 end end
			else sq.flankAt = now + 5 end
		elseif hidden > 4.5 and self.state ~= "flank" and dist2(self.root.Position, tp) > 18 and not (order and order.kind == "hold") then
			-- lost them: move up to where they were, two at a time, the rest watches
			if (sq.movers or 0) < 2 or self.state == "push" then
				if self.state ~= "push" then sq.movers = (sq.movers or 0) + 1 self:say(pick(Army.SHOUT.lost)) end
				self.state, self.cover = "push", nil
				local a = math.rad((self.n % 3 - 1) * 50)
				local p = tp + CFrame.Angles(0, a, 0):VectorToWorldSpace(flat(self.root.Position - tp).Unit) * 14
				if dist2(p, sq.centre) < sq.leash + 10 then self:go(p, 12) end
			end
		elseif self.state ~= "flank" and (not self.cover or (under and self.state == "stand")) and now > (self.coverAt or 0) then
			self.coverAt = now + 2.6
			self.cover = self:findCover(tp)
			if self.cover then
				if self.state == "push" then sq.movers = math.max(0, (sq.movers or 1) - 1) end
				self.state = "tocover"
				self:go(self.cover.pos, 16)
				self:say(pick(Army.SHOUT.cover))
			elseif self.state ~= "push" then self.state = "stand" end
		end
	end
	local there = self:step(now, sq.dt)
	local covering = now < (self.coverUntil or 0) and not self.reloadUntil
	if covering and self.state == "hide" then
		self.state, self.stateUntil = "peek", self.coverUntil
		if self.cover and not self.cover.up then self:go(self.cover.peek, 11) end
	end
	local s = self.state
	if s == "flank" or s == "push" or s == "tocover" then
		self:crouch(false)
		if there then
			if s == "flank" then self.cover, self.coverAt, self.state = nil, 0, "stand"
			elseif s == "push" then sq.movers = math.max(0, (sq.movers or 1) - 1) self.state, self.coverAt = "stand", 0
			else self.state, self.stateUntil = "hide", now + 0.6 + math.random() * 0.8 end
		end
	elseif s == "hide" then
		self:crouch(true)
		if now > (self.stateUntil or 0) and not self.reloadUntil and not under then
			self.state, self.stateUntil = "peek", now + (self.role.keeps and 3 or 1.9) + math.random() * 1.4
			if self.cover and not self.cover.up then self:go(self.cover.peek, 9) end
			self.burst = math.random(self.role.burst[1], self.role.burst[2])
		end
	elseif s == "peek" then
		self:crouch(self.cover ~= nil and not self.cover.up)
		if now > (self.stateUntil or 0) or (under and math.random() < 0.10) then
			self.state, self.stateUntil = "hide", now + 0.7 + math.random() * 1.1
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
			if dist2(p, sq.centre) < sq.leash and Nav.hasDirectClearance(self.root.Position, p, 1.6, 2, self.m) then self:go(p, 9) end
		end
	end
	-- eyes and gun on them, unless they are running
	local sprint = s == "tocover" or s == "flank"
	if sprint and self.goal then
		self:free()
		self:pose("aim", false)
		self:aimSync(nil)
	else
		self:face(tp, 0.4)
		self:pose("aim", not self.reloadUntil)
		self:aimSync(tp)
	end
	if t and not self.reloadUntil and s ~= "hide" and not sprint and now - (self.seenAt or 0) < 0.6 and now > (self.nextShot or 0) then
		-- no more than two guns on one person at the same moment
		local tok = sq.firing
		tok[t] = tok[t] or {}
		local n = 0
		for o, at in pairs(tok[t]) do if o ~= self and now - at < 0.5 then n += 1 end end
		if n < (self.kind == "player" and 2 or 3) or self.kind == "dead" then
			tok[t][self] = now
			if self:fire(now) then
				self.burst = (self.burst or 4) - 1
				self.nextShot = now + 1 / math.min(tonumber(self.spec.fireRate) or 8, 9)
				if self.burst <= 0 then
					local q = self.role
					self.burst = math.random(q.burst[1], q.burst[2])
					self.nextShot = now + q.rest[1] + math.random() * (q.rest[2] - q.rest[1]) + math.clamp(dist2(self.root.Position, tp) / 400, 0, 0.35)
				end
			end
		else self.nextShot = now + 0.3 end
	elseif not t and covering and s ~= "hide" and not sprint and self.kind ~= "dead" and hidden < 9 then self:suppress(now, tp) end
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
-- a mate with a full rifle keeps their heads down while this one reloads
function Squad:coverMe(who, rt, now)
	local best, bd
	for _, o in ipairs(self.men) do
		if o ~= who and not o.dead and not o.reloadUntil and o.ammo > 6 and o.state ~= "flank" then
			local d = dist2(o.root.Position, who.root.Position)
			if d < 45 and (not bd or d < bd) then best, bd = o, d end
		end
	end
	if best then best.coverUntil = now + rt + 0.4 task.delay(0.35, function() if not best.dead then best:say(pick(SAY.covering)) end end) end
end
function Squad:deadNear(pos, r)
	local n, en = 0, workspace:FindFirstChild("Enemies")
	for _, e in ipairs(en and en:GetChildren() or {}) do
		local p = not e:GetAttribute("Human") and e:FindFirstChild("HumanoidRootPart")
		if p and (p.Position - pos).Magnitude < r then n += 1 end
	end
	return n
end
-- nobody of ours in the way of a grenade
function Squad:clearOf(pos, r)
	for _, p in ipairs(Players:GetPlayers()) do
		local c = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if c and self.side and p:GetAttribute("WarSide") == self.side and (c.Position - pos).Magnitude < r then return false end
	end
	for _, n in ipairs({ "Enemies", "Allies", "Neutrals" }) do
		for _, m in ipairs(workspace:FindFirstChild(n) and workspace[n]:GetChildren() or {}) do
			local c = m:FindFirstChild("HumanoidRootPart")
			local ours = n ~= "Enemies" or (m:GetAttribute("Human") and (self.side and m:GetAttribute("Side") == self.side or not self.side and m:GetAttribute("Army") == self.army))
			if c and ours and (c.Position - pos).Magnitude < r then return false end
		end
	end
	return true
end
-- a place for every man round pos: behind something if there is something, seven studs apart, eyes outward
function Squad:posts(pos, spread, from)
	local ex = {}
	for _, n in ipairs({ "Enemies", "Allies", "Neutrals", "AllyFX", "DroppedBags" }) do local f = workspace:FindFirstChild(n) if f then ex[#ex + 1] = f end end
	for _, p in ipairs(Players:GetPlayers()) do if p.Character then ex[#ex + 1] = p.Character end end
	local q = RaycastParams.new()
	q.FilterType, q.FilterDescendantsInstances, q.RespectCanCollide = Enum.RaycastFilterType.Exclude, ex, true
	local list, turn = {}, math.random() * 6.28
	for k, ring in ipairs({ 0.35, 0.7, 1.05 }) do
		for i = 0, 8 do
			local a = turn + k * 0.4 + i / 9 * math.pi * 2
			local p = pos + Vector3.new(math.cos(a), 0, math.sin(a)) * spread * ring
			local g = workspace:Raycast(p + Vector3.new(0, 4, 0), Vector3.new(0, -9, 0), q)
			if g and g.Normal.Y > 0.75 and math.abs(g.Position.Y - pos.Y) < 4.5 and not workspace:Raycast(g.Position + Vector3.new(0, 0.6, 0), Vector3.new(0, 5, 0), q) then
				local s = math.random() * 2
				if from then
					local dir = flat(from - g.Position)
					if dir.Magnitude > 1 then
						dir = dir.Unit
						if workspace:Raycast(g.Position + Vector3.new(0, 1.7, 0), dir * 4.5, q) then s += 8 end
						if not workspace:Raycast(g.Position + Vector3.new(0, 4.6, 0), dir * 16, q) then s += 4 end
					end
				end
				list[#list + 1] = { g.Position, s }
			end
		end
	end
	table.sort(list, function(a, b) return a[2] > b[2] end)
	local got = {}
	for _, gap in ipairs({ 7, 4.5, 0 }) do
		for _, c in ipairs(list) do
			if #got >= self.aliveN then return got end
			local ok = true
			for _, g in ipairs(got) do if dist2(g, c[1]) < gap or g == c[1] then ok = false break end end
			if ok then got[#got + 1] = c[1] end
		end
	end
	return got
end
-- who stands against them, as far as they know
function Squad:threat()
	if self.contact and os.clock() - self.contact.t < 25 then return self.contact.pos end
	local best, bd
	local en = workspace:FindFirstChild("Enemies")
	for _, e in ipairs(en and en:GetChildren() or {}) do
		local r = e:FindFirstChild("HumanoidRootPart")
		if r and (self.side and e:GetAttribute("Human") and e:GetAttribute("Side") ~= self.side or not e:GetAttribute("Human")) then
			local d = dist2(r.Position, self.centre) + (e:GetAttribute("Human") and 0 or 60)
			if not bd or d < bd then best, bd = r.Position, d end
		end
	end
	return best
end
function Squad:settle(pos, spread)
	local from = self:threat()
	local spots = self:posts(pos, spread, from)
	local face = from and flat(from - pos)
	face = face and face.Magnitude > 1 and face.Unit or flat(pos - self.centre).Magnitude > 1 and flat(pos - self.centre).Unit or Vector3.zAxis
	local k = 0
	-- the nearest man takes the nearest place, so they do not cross each other
	for _, sp in ipairs(spots) do
		local best, bd
		for _, s in ipairs(self.men) do if not s.dead and s.sent ~= pos then local d = dist2(s.root.Position, sp) if not bd or d < bd then best, bd = s, d end end end
		if best then
			best.sent, best.home = pos, sp
			best.look = CFrame.Angles(0, math.rad(({ 0, 65, -65, 130, -130, 180 })[k % 6 + 1]), 0):VectorToWorldSpace(face)
			best.kneel = k % 2 == 1
			k += 1
		end
	end
	for _, s in ipairs(self.men) do if not s.dead and s.sent ~= pos then s.home, s.look = Nav.snapToGround(pos + Vector3.new(math.random(-4, 4), 5, math.random(-4, 4)), s.m, 8, 24) or pos, face end s.sent = nil end
end
-- WAR: the next place to be. An order from a player goes first; the war gets them back when it is over
function Squad:advance(pos, spread)
	self.goalPos, self.goalSpread = pos, spread
	if self.order then return end
	self:settle(pos, spread or 9)
end

---------------------------------------------------------------------------
-- orders (the wheel, [V]): RosterService calls _G.TLN_SoldierHearShout(player, id, aim)
---------------------------------------------------------------------------
local function rootOf(p) local c = p and p.Parent and p.Character local h = c and c:FindFirstChildOfClass("Humanoid") return h and h.Health > 0 and c:FindFirstChild("HumanoidRootPart") or nil end
function Squad:nearestTo(pos)
	local best, bd
	for _, s in ipairs(self.men) do if not s.dead then local d = (s.root.Position - pos).Magnitude if not bd or d < bd then best, bd = s, d end end end
	return best, bd
end
function Squad:drop() -- the order is over
	self.order, self.focus = nil, nil
	if self.goalPos and self.side then self:settle(self.goalPos, self.goalSpread or 9) end
end
local function stand(hum) -- up from the seat: the weld goes, and the seat does not take him back at once
	local seat = hum.SeatPart
	hum.Sit = false
	if seat then
		local w = seat:FindFirstChild("SeatWeld")
		if w then w:Destroy() end
		if not seat.Disabled then seat.Disabled = true task.delay(1.5, function() if seat.Parent then seat.Disabled = false end end) end
	end
	hum:ChangeState(Enum.HumanoidStateType.GettingUp)
end
function Squad:out(say) -- out of the truck
	for _, s in ipairs(self.men) do
		if not s.dead and s.hum.SeatPart then
			local v = s.hum.SeatPart:FindFirstAncestorWhichIsA("Model")
			stand(s.hum)
			for _, d in ipairs(s.m:GetDescendants()) do if d:IsA("BasePart") and d:GetAttribute("RideCol") ~= nil then d.CanCollide, d.Massless = d:GetAttribute("RideCol"), d:GetAttribute("RideMass") d:SetAttribute("RideCol", nil) end end
			task.delay(0.1, function()
				if s.dead or not s.m.Parent then return end
				local side = s.root.CFrame.RightVector * (s.n % 2 == 0 and 8 or -8)
				local g = Nav.snapToGround(s.root.Position + side, { s.m, v }, 4, 14)
				if g then s.m:PivotTo(CFrame.new(g + Vector3.new(0, s.hip + 0.2, 0)) * s.root.CFrame.Rotation) end
			end)
			if say then s:say(pick(SAY.out)) say = false end
		end
	end
end
function SB.freeSeats(v) -- only the places for passengers: a soldier in the commander's or the gunner's seat took the gun away from the driver
	local list = {}
	local VData = require(Modules:WaitForChild("VehicleData"))
	local data = VData.any(v)
	for _, d in ipairs(v:GetDescendants()) do
		if (d:IsA("Seat") or d:IsA("VehicleSeat")) and not d.Occupant and not d.Disabled and not d.Name:find("Drive") and not d.Name:find("Gun") and not d.Name:find("Turret") and d.Name ~= "Commander" and d.Name ~= "Pilot" and not (data and VData.isCrew(data, d.Name)) then list[#list + 1] = d end
	end
	return list
end
function SB.vehicleNear(pos, range)
	local best, bd
	local f = workspace:FindFirstChild("Vehicles")
	for _, v in ipairs(f and f:GetChildren() or {}) do
		if v:IsA("Model") then
			local d = (v:GetPivot().Position - pos).Magnitude
			if d < range and (not bd or d < bd) then best, bd = v, d end
		end
	end
	return best
end
function Soldier:board(seat)
	for _, d in ipairs(self.m:GetDescendants()) do
		if d:IsA("BasePart") then d:SetAttribute("RideCol", d.CanCollide) d:SetAttribute("RideMass", d.Massless) d.CanCollide, d.Massless = false, true end
	end
	self:hands("gun")
	self:halt()
	self:crouch(false)
	self:pose("aim", false)
	self:aimSync(nil)
	Turn.free(self.root)
	seat:Sit(self.hum)
end
-- the same for the people of AllyService: into a seat and out of it, and a knife in the hand while the rifle hangs on the back
function SB.seat(m, hum, seat)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and d:GetAttribute("RideCol") == nil then d:SetAttribute("RideCol", d.CanCollide) d:SetAttribute("RideMass", d.Massless) d.CanCollide, d.Massless = false, true end
	end
	seat:Sit(hum)
end
function SB.unseat(m, hum, side)
	local r = m:FindFirstChild("HumanoidRootPart")
	stand(hum)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and d:GetAttribute("RideCol") ~= nil then d.CanCollide, d.Massless = d:GetAttribute("RideCol"), d:GetAttribute("RideMass") d:SetAttribute("RideCol", nil) d:SetAttribute("RideMass", nil) end
	end
	if r and side then
		local g = Nav.snapToGround(side + Vector3.new(0, 1, 0), m, 6, 12)
		if g then m:PivotTo(CFrame.new(g + Vector3.new(0, 3, 0)) * r.CFrame.Rotation) end
		r.AssemblyLinearVelocity = Vector3.zero
	end
end
local FORM = { Vector3.new(-5, 0, 5), Vector3.new(5, 0, 6), Vector3.new(0, 0, 11), Vector3.new(-6, 0, 13), Vector3.new(6, 0, 14), Vector3.new(0, 0, 18) }
function Squad:tickOrder(now)
	local o = self.order
	if not o then return end
	local r = rootOf(o.by)
	if (not r and o.by ~= false) or (o.untilT and now > o.untilT) then self:out() self:drop() return end
	if not r then return end -- (nobody's order: they fell back on their own)
	if o.kind == "follow" then
		self.centre = r.Position
		if now < (o.at or 0) then return end
		o.at = now + 0.35
		local hum = r.Parent:FindFirstChildOfClass("Humanoid")
		if hum and hum.SeatPart and not o.walk then -- the player drives off: they come along
			local v = hum.SeatPart:FindFirstAncestorWhichIsA("Model")
			while v and v.Parent ~= workspace:FindFirstChild("Vehicles") and v.Parent ~= workspace do v = v.Parent end
			if v and v:IsA("Model") and #SB.freeSeats(v) > 0 then self:ride(v, o.by) return end
		end
		local _, yaw = r.CFrame:ToOrientation()
		local v = flat(r.AssemblyLinearVelocity)
		if v.Magnitude > 3 then yaw = math.atan2(-v.X, -v.Z) end
		local base = CFrame.new(r.Position) * CFrame.Angles(0, yaw, 0)
		local i = 0
		for _, s in ipairs(self.men) do
			if not s.dead then
				i += 1
				local p = base:PointToWorldSpace(FORM[(i - 1) % #FORM + 1])
				if v.Magnitude > 3 or dist2(s.home, r.Position) > 16 or not s.formed then -- while the player stands still they stay where they are
					local g = Nav.snapToGround(p + Vector3.new(0, 1, 0), s.m, 3, 9)
					s.home = g and math.abs(g.Y - (r.Position.Y - 2.9)) < 4 and g or r.Position - Vector3.new(0, 2.9, 0)
					s.formed = v.Magnitude <= 3
				end
				s.look = CFrame.Angles(0, yaw + math.rad(({ 50, -50, 180, 110, -110, 180 })[(i - 1) % 6 + 1]), 0).LookVector
				s.kneel = i == 3
			end
		end
	elseif o.kind == "ride" then
		self.centre = r.Position
		local hum = r.Parent:FindFirstChildOfClass("Humanoid")
		if not o.v.Parent or (o.v:GetAttribute("HP") or 1) <= 0 then self:out() self.order = { kind = "follow", by = o.by } return end
		local inside = hum and hum.SeatPart and hum.SeatPart:IsDescendantOf(o.v)
		if inside then o.was = true elseif o.was then self:out(true) self.order = { kind = "follow", by = o.by } return end -- the player got out: so do they
		for _, s in ipairs(self.men) do
			if not s.dead and not s.hum.SeatPart then
				local seats = SB.freeSeats(o.v)
				local seat = seats[1]
				if seat then
					s.home = o.v:GetPivot().Position
					if dist2(s.root.Position, seat.Position) < 13 then s:board(seat) end
				else s.home = r.Position - Vector3.new(0, 2.9, 0) end
			end
		end
	elseif o.kind == "help" then
		self.centre = r.Position
		if now < (o.at or 0) then return end
		o.at = now + 0.4
		local s, d = self:nearestTo(r.Position)
		for i, x in ipairs(self.men) do if not x.dead then x.home = x == s and r.Position + flat(x.root.Position - r.Position).Unit * 3 - Vector3.new(0, 2.9, 0) or Nav.snapToGround(r.Position + CFrame.Angles(0, i * 2.1, 0).LookVector * 9, x.m, 4, 12) or x.home end end
		if s and d < 7 and not o.knelt then
			local ch = r.Parent
			local h = ch:FindFirstChildOfClass("Humanoid")
			if ch:GetAttribute("Downed") == true or h.Health < h.MaxHealth * 0.75 then
				o.knelt = now + 2.8
				s:act("Healing", 0.2)
				s:say(pick(SAY.up), true)
			end
		elseif o.knelt and now > o.knelt then
			local ch = r.Parent
			local h = ch:FindFirstChildOfClass("Humanoid")
			if d < 10 then
				if ch:GetAttribute("Downed") == true then if _G.TLN_ReviveByAlly then pcall(_G.TLN_ReviveByAlly, o.by, 0.4) end
				elseif now > (self.healAt or 0) then self.healAt = now + 45 h.Health = math.min(h.MaxHealth, h.Health + h.MaxHealth * 0.35) end
			end
			o.kind, o.untilT, o.knelt = "follow", nil, nil
		end
	end
end
function Squad:ride(v, by)
	self.order = { kind = "ride", by = by, v = v }
	local L = self:nearestTo(v:GetPivot().Position)
	if L then L:say(pick(SAY.ride), true) end
end
local SOCIAL = { Salute = { "Salute", "salute" }, Wave = { "Talk Gesture", "wave" }, Cheer = { nil, "cheer" }, Thanks = { "Salute", "thanks" } }
function Squad:hear(player, id, aim)
	local r = rootOf(player)
	local L = r and self:nearestTo(r.Position)
	if not L then return false end
	local now, at = os.clock(), r.Position - Vector3.new(0, 2.9, 0)
	if SOCIAL[id] then
		if L.target or (L.root.Position - r.Position).Magnitude > 32 then return false end
		L:face(r.Position, 1)
		L.look = flat(r.Position - L.root.Position).Magnitude > 0.5 and flat(r.Position - L.root.Position).Unit or L.look
		if SOCIAL[id][1] then local c = L:act(SOCIAL[id][1], 0.2) if c and c.Looped then task.delay(2, function() c:Stop(0.3) end) end end
		L:say(pick(SAY[SOCIAL[id][2]]), true)
		return true
	end
	if id == "HoldFire" then
		if self.quietUntil and now < self.quietUntil then self.quietUntil = nil L:say("Weapons free.", true) else self.quietUntil = now + 60 L:say(pick(SAY.quiet), true) end
		return true
	end
	if id == "Point" then
		if typeof(aim) ~= "Vector3" then return false end
		-- somebody there: everyone shoots that one. A vehicle: get in. Anything else: go and look
		local best, bd
		for _, n in ipairs({ "Enemies" }) do
			for _, e in ipairs(workspace:FindFirstChild(n) and workspace[n]:GetChildren() or {}) do
				local er, eh = e:FindFirstChild("HumanoidRootPart"), e:FindFirstChildOfClass("Humanoid")
				if er and eh and eh.Health > 0 and not (self.side and e:GetAttribute("Side") == self.side) then local d = (er.Position - aim).Magnitude if d < 11 and (not bd or d < bd) then best, bd = e, d end end
			end
		end
		for _, p in ipairs(Players:GetPlayers()) do local er = rootOf(p) if er and self.side and p:GetAttribute("WarSide") ~= self.side then local d = (er.Position - aim).Magnitude if d < 11 and (not bd or d < bd) then best, bd = p.Character, d end end end
		if best then
			self.focus, self.focusUntil, self.quietUntil = best, now + 14, nil
			self.contact = { pos = best:GetPivot().Position, t = now, who = best }
			for _, s in ipairs(self.men) do s.lookAt, s.lastSeen, s.seenAt = 0, best:GetPivot().Position, now end
			L:say(pick(SAY.focus), true)
			return true
		end
		local v = SB.vehicleNear(aim, 11)
		if v and #SB.freeSeats(v) > 0 then self:ride(v, player) return true end
		self:out()
		self.order = { kind = "hold", by = player, untilT = now + 150 }
		self:settle(aim, 7)
		L:say(pick(SAY.look), true)
		return true
	end
	if id == "FollowMe" then self:out() self.order = { kind = "follow", by = player, walk = nil } for _, s in ipairs(self.men) do s.formed = nil end L:say(pick(SAY.follow), true)
	elseif id == "Hold" then self:out() self.order = { kind = "hold", by = player, untilT = now + 240 } self:settle(at, 9) L:say(pick(SAY.hold), true)
	elseif id == "Help" then self:out() self.order = { kind = "help", by = player, untilT = now + 25 } L:say(pick(SAY.help), true)
	elseif id == "FallBack" then
		self:out()
		local c = self:threat()
		local dir = c and flat(at - c) or r.CFrame.LookVector * -1
		dir = dir.Magnitude > 1 and dir.Unit or -r.CFrame.LookVector
		local p = Nav.snapToGround(at + dir * 30 + Vector3.new(0, 3, 0), L.m, 5, 18) or at
		self.order = { kind = "back", by = player, untilT = now + 45 }
		self:settle(p, 8)
		L:say(pick(SAY.fall), true)
	elseif id == "Ride" then
		local v = SB.vehicleNear(r.Position, 45)
		if v and #SB.freeSeats(v) > 0 then self:ride(v, player) else L:say(pick(v and SAY.noride or { "No vehicle here." }), true) end
	else return false end
	return true
end
-- the nearest squad of your own hears you; with FOLLOW ME already said, it is the one that is with you
_G.TLN_SoldierHearShout = function(player, id, aim)
	local r = rootOf(player)
	local side = player:GetAttribute("WarSide")
	if not r then return false end
	if SB.driverHears(player, id, aim) then return true end
	local best, bd
	-- whoever leads the side is heard by all of it
	local wide, all = player:GetAttribute("WarClass") == "Command" and (id == "Attack" or id == "Defend" or id == "FallBack" or id == "Regroup" or id == "Spread" or id == "HoldFire"), {}
	if player:GetAttribute("WarClass") == "Command" and workspace:GetAttribute("War_Kind") == "swarm" and (id == "FollowMe" or id == "Hold" or id == "Suppress" or id == "Point") then wide = true end -- THE LAST BOAT: all of them, for every order
	for sq in pairs(SB.squads) do
		if sq.alive and sq.side and sq.side == side then
			local _, d = sq:nearestTo(r.Position)
			local far = d and d > (id == "Help" and 150 or (id == "ManGun" or id == "Drive" or id == "AntiTank") and 110 or 75)
			if d and sq.order and sq.order.by == player then d -= 1000 elseif d and sq.order and sq.order.by then d += 500 end
			if d and id == "Help" then for _, s in ipairs(sq.men) do if not s.dead and s.role.heals then d -= 300 break end end end
			if d and id == "AntiTank" then local t = 0 for _, s in ipairs(sq.men) do if not s.dead then t += s.shells or 0 end end d -= t * 300 end
			if d and not far and (not bd or d < bd) then best, bd = sq, d end
			if d and wide and d < 600 then all[#all + 1] = sq end
		end
	end
	if wide and #all > 0 then
		local ok = false
		for _, sq in ipairs(all) do if sq:hear(player, id, aim) then ok = true end end
		return ok
	end
	return best ~= nil and best:hear(player, id, aim) or false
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
	local sq = setmetatable({ army = o.army, stance = o.stance or "hostile", leash = o.leash or 60, men = {}, known = setmetatable({}, { __mode = "k" }), roles = o.roles, firing = setmetatable({}, { __mode = "k" }), offset = o.offset or 0, skill = o.skill, alive = true, side = o.side, looks = o.looks, hp = o.hp, march = o.march, onMan = o.onMan,
		onHostile = o.onHostile, onWiped = o.onWiped }, Squad)
	local c = Vector3.zero
	for _, cf in ipairs(o.at) do c += cf.Position end
	sq.centre = c / #o.at
	for i, cf in ipairs(o.at) do local s = build(sq, i, cf, o.roles and o.roles[i]) if s then sq.men[#sq.men + 1] = s end end
	sq.size = #sq.men
	sq.aliveN = #sq.men
	sq.nadeAt = os.clock() + 9 + math.random() * 12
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
			local close = sq.side ~= nil
			if sq.side then -- they are on the move: cover is looked for around where they are now
				local c, k = Vector3.zero, 0
				for _, s in ipairs(sq.men) do if not s.dead then c += s.root.Position k += 1 end end
				if k > 0 then sq.centre = c / k end
			end
			do local ok, err = pcall(sq.tactics, sq, now) if not ok and not sq.warnedT then sq.warnedT = true warn("[SoldierMind] " .. tostring(err)) end end
			if sq.order then local ok, err = pcall(sq.tickOrder, sq, now) if not ok then sq.order = nil warn("[SoldierBrain] order: " .. tostring(err)) end end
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
-- one more man for a squad that is short of people: he runs to the others
function Squad:add(cf, roleId)
	local i = 0
	for _, s in ipairs(self.men) do i = math.max(i, s.n) end
	local s = build(self, i + 1, cf, roleId)
	if not s then return nil end
	for k = #self.men, 1, -1 do if self.men[k].dead then table.remove(self.men, k) end end
	self.men[#self.men + 1] = s
	self.aliveN += 1
	self.size = math.max(self.size or 0, self.aliveN)
	s.home = self.goalPos or self.centre
	s.fresh = os.clock() + 20
	return s
end
SB.Soldier, SB.Squad, SB.SAY = Soldier, Squad, SAY
require(SS:WaitForChild("SoldierMind"))(SB, { pick = pick, flat = flat, dist2 = dist2, aimAt = aimAt, seeThrough = seeThrough, hurtHuman = hurtHuman, folder = folder, hook = hook, rootOf = rootOf, specOf = specOf,
	Army = Army, Nav = Nav, NpcGun = NpcGun, Body = Body, Modules = Modules, Remotes = Remotes, seenShare = seenShare })
_G.TLN_SB = SB
return SB

-- (stance 1) Dec 26 2026

-- (houses 1) Dec 26 2026

-- (face 1) Dec 26 2026

-- (seats 1) Jan 1 2027

-- (turn 1) Jan 1 2027

-- (mind 1) Jan 1 2027

-- (guns 5) Jan 2 2027

-- (everything breaks 1) Jan 2 2027

-- (swarm 2) Jan 2 2027
