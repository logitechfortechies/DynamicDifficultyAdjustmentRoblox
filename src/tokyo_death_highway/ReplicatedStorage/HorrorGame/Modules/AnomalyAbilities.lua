local _dmgDirRemote = nil
local function _fireDmgDir(plr, srcPos, dmg, kind)
	if not plr or typeof(srcPos) ~= "Vector3" then return end
	if not _dmgDirRemote then
		local hg = game:GetService("ReplicatedStorage"):FindFirstChild("HorrorGame")
		local rem = hg and hg:FindFirstChild("Remotes")
		_dmgDirRemote = rem and rem:FindFirstChild("DamageDirection")
	end
	if _dmgDirRemote then _dmgDirRemote:FireClient(plr, srcPos, dmg or 10, kind or "acid") end
end

-- AnomalyAbilities (server)
--
-- Special behaviour for anomaly types whose EnemyConfig has an `Ability`.
-- EnemyBrain.new attaches one (brain.ability) and EnemyBrain:update gives it
-- first say every tick: ability:update(hasSight, now) returning true means the
-- ability is busy and the normal chase/attack logic is skipped this tick.
-- While busy the brain is in the "Ability" state; a stagger, grab or death
-- (anything that changes the state) cancels it.
--
--   Shriek (onryo screamer): stops and screams. A huge _G.ReportEnemyNoise -
--     nearby anomalies come running and the director's threat meter jumps
--     (a horde comes sooner). Players nearby get a camera shake + blur.
--   Spit (gaki): from range, heaves a glob of Kegare in an arc. A direct hit
--     hurts; wherever it lands it leaves a puddle that burns anyone standing
--     in it. A dead gaki bursts into one more puddle.
--
-- Clients: HorrorGame.Remotes.AnomalyFX (server -> client only) carries the
-- screen effects (AnomalyFX LocalScript).

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService        = game:GetService("RunService")
local TweenService      = game:GetService("TweenService")
local Debris            = game:GetService("Debris")

local remotes = ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Remotes")
local fx = remotes:FindFirstChild("AnomalyFX")
if not fx then
	fx = Instance.new("RemoteEvent")
	fx.Name = "AnomalyFX"
	fx.Parent = remotes
end

local KEGARE = Color3.fromRGB(14, 10, 16)

local Abilities = {}

local function playSound(parent, id, volume, range)
	if not id or id == "" then return end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume or 1
	s.RollOffMaxDistance = range or 80
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.Parent = parent
	s:Play()
	Debris:AddItem(s, 8)
	return s
end

local function face(brain, pos)
	local root = brain.root
	local flat = Vector3.new(pos.X, root.Position.Y, pos.Z)
	if (flat - root.Position).Magnitude > 0.1 then
		root.CFrame = CFrame.lookAt(root.Position, flat)
	end
end

-- the ability clip, loaded by EnemyAnimator from config.Animations[name]
local function actionTrack(brain, name)
	local tr = brain.animator and brain.animator.tracks[name]
	if tr and not tr:GetAttribute("_ability") then
		tr.Looped = false
		tr.Priority = Enum.AnimationPriority.Action3
		tr:SetAttribute("_ability", true)
	end
	return tr
end

local function stop(brain)
	brain.humanoid:MoveTo(brain.root.Position)
	brain.humanoid.WalkSpeed = 0
end

local function resume(brain)
	if brain.isDead then return end
	brain.humanoid.WalkSpeed = brain.config.WalkSpeed
	if brain.state == "Ability" then
		brain:setState(brain.targetRoot and "Chase" or "Idle")
	end
end

-- base: busy bookkeeping shared by every ability
local Base = {}
Base.__index = Base

function Base:busy(now)
	if not self.busyUntil then return false end
	if self.brain.state ~= "Ability" then -- staggered / grabbed / ragdolled: interrupted
		self.busyUntil = nil
		self.token += 1
		return false
	end
	if now < self.busyUntil then return true end
	self.busyUntil = nil
	resume(self.brain)
	return false
end

function Base:begin(duration)
	local b = self.brain
	self.token += 1
	b:setState("Ability")
	stop(b)
	self.busyUntil = os.clock() + duration
	return self.token
end

function Base:alive(token)
	local b = self.brain
	return not b.isDead and b.model.Parent ~= nil and self.token == token and b.state == "Ability"
end

----------------------------------------------------------------------------
-- Shriek
----------------------------------------------------------------------------
local Shriek = setmetatable({}, { __index = Base })
Shriek.__index = Shriek

function Shriek.new(brain)
	return setmetatable({ brain = brain, token = 0, nextAt = os.clock() + 2 }, Shriek)
end

function Shriek:update(hasSight, now)
	if self:busy(now) then return true end
	local b, cfg = self.brain, self.brain.config
	if not (hasSight and b.targetRoot) or now < self.nextAt then return false end
	local d = (b.targetRoot.Position - b.root.Position).Magnitude
	if d > (cfg.ShriekRange or 50) then return false end
	self.nextAt = now + (cfg.ShriekCooldown or 16)
	self:shriek()
	return true
end

function Shriek:shriek()
	local b, cfg = self.brain, self.brain.config
	local token = self:begin(cfg.ShriekDuration or 2.2)
	face(b, b.targetRoot.Position)
	local tr = actionTrack(b, "shriek")
	if tr then b.animator:playAction("shriek") end
	task.delay(cfg.ShriekWindup or 0.45, function()
		if not self:alive(token) then return end
		local head = b.model:FindFirstChild("Head") or b.root
		playSound(head, cfg.ShriekSound, 2.2, 160)
		local pos = head.Position
		local radius = cfg.ShriekRadius or 150
		if _G.ReportEnemyNoise then _G.ReportEnemyNoise(pos, radius) end
		fx:FireAllClients("shriek", pos, radius)
		-- black breath bursting out of the mouth
		local att = Instance.new("Attachment")
		att.Position = Vector3.new(0, -0.1, -0.6)
		att.Parent = head
		local p = Instance.new("ParticleEmitter")
		p.Texture = "rbxasset://textures/particles/smoke_main.dds"
		p.Color = ColorSequence.new(KEGARE)
		p.LightInfluence = 1
		p.Speed = NumberRange.new(6, 12)
		p.SpreadAngle = Vector2.new(25, 25)
		p.Lifetime = NumberRange.new(0.8, 1.4)
		p.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 3.5) })
		p.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
		p.EmissionDirection = Enum.NormalId.Front
		p.Enabled = false
		p.Parent = att
		p:Emit(40)
		Debris:AddItem(att, 3)
	end)
end

----------------------------------------------------------------------------
-- Spit
----------------------------------------------------------------------------
local Spit = setmetatable({}, { __index = Base })
Spit.__index = Spit

local GRAVITY = 70

local function charOf(part)
	local m = part and part:FindFirstAncestorOfClass("Model")
	while m and not Players:GetPlayerFromCharacter(m) do
		m = m:FindFirstAncestorOfClass("Model")
	end
	return m
end

local function makePuddle(pos, cfg, scale)
	scale = scale or 1
	local r = (cfg.PuddleRadius or 3.6) * scale
	local p = Instance.new("Part")
	p.Name = "KegarePuddle"
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(0.12, r * 2, r * 2)
	p.CFrame = CFrame.new(pos + Vector3.new(0, 0.06, 0)) * CFrame.Angles(0, 0, math.rad(90))
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Color = KEGARE
	p.Material = Enum.Material.SmoothPlastic
	p.Reflectance = 0.25
	p.CastShadow = false
	local att = Instance.new("Attachment")
	att.Parent = p
	local m = Instance.new("ParticleEmitter")
	m.Texture = "rbxasset://textures/particles/smoke_main.dds"
	m.Color = ColorSequence.new(Color3.fromRGB(24, 16, 26))
	m.LightInfluence = 1
	m.Rate = 6 * scale
	m.Lifetime = NumberRange.new(1.5, 2.5)
	m.Speed = NumberRange.new(0.4, 1)
	m.EmissionDirection = Enum.NormalId.Right -- the cylinder's axis points up
	m.Shape = Enum.ParticleEmitterShape.Disc
	m.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	m.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 2.4) })
	m.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) })
	m.Parent = att
	p.Parent = workspace
	local life = cfg.PuddleTime or 7
	local dps = cfg.PuddleDps or 8
	task.spawn(function()
		local t0 = os.clock()
		while p.Parent and os.clock() - t0 < life do
			for _, plr in ipairs(Players:GetPlayers()) do
				local char = plr.Character
				local root = char and char:FindFirstChild("HumanoidRootPart")
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				if root and hum and hum.Health > 0 and plr:GetAttribute("InGame") == true then
					local d = root.Position - p.Position
					if Vector3.new(d.X, 0, d.Z).Magnitude <= r and d.Y > -1 and d.Y < 5 then
						local _bd = dps * 0.5 * (tonumber(char:GetAttribute("DDA_DamageScale")) or 1)
						hum:TakeDamage(_bd) -- AdaptiveDifficulty
						fx:FireClient(plr, "burn")
						_fireDmgDir(plr, p.Position, _bd, "acid")
					end
				end
			end
			task.wait(0.5)
		end
		m.Enabled = false
		TweenService:Create(p, TweenInfo.new(1.2), { Transparency = 1 }):Play()
		task.delay(1.3, function() if p.Parent then p:Destroy() end end)
	end)
	return p
end
Abilities.makePuddle = makePuddle

function Spit.new(brain)
	return setmetatable({ brain = brain, token = 0, nextAt = os.clock() + 2.5 }, Spit)
end

function Spit:update(hasSight, now)
	if self:busy(now) then return true end
	local b, cfg = self.brain, self.brain.config
	if not (hasSight and b.targetRoot) or now < self.nextAt then return false end
	local d = (b.targetRoot.Position - b.root.Position).Magnitude
	if d < (cfg.SpitMinRange or 9) or d > (cfg.SpitMaxRange or 46) then return false end
	self.nextAt = now + (cfg.SpitCooldown or 5)
	self:spit()
	return true
end

function Spit:spit()
	local b, cfg = self.brain, self.brain.config
	local token = self:begin(cfg.SpitDuration or 1.1)
	face(b, b.targetRoot.Position)
	if actionTrack(b, "spit") then b.animator:playAction("spit") end
	local head = b.model:FindFirstChild("Head") or b.root
	task.delay(cfg.SpitRelease or 0.55, function()
		if not self:alive(token) or not b.targetRoot then return end
		playSound(head, cfg.SpitSound, 1.6, 90)
		self:launch(head.Position + b.root.CFrame.LookVector * 0.9, b.targetRoot)
	end)
end

function Spit:launch(origin, targetRoot)
	local b, cfg = self.brain, self.brain.config
	local vel = targetRoot.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
	local dist = (targetRoot.Position - origin).Magnitude
	local T = math.clamp(dist / 34, 0.45, 1.25)
	local aim = targetRoot.Position + vel * T * 0.6 - Vector3.new(0, 1.5, 0)
	local v = (aim - origin) / T + Vector3.new(0, 0.5 * GRAVITY * T, 0)

	local glob = Instance.new("Part")
	glob.Name = "KegareGlob"
	glob.Shape = Enum.PartType.Ball
	glob.Size = Vector3.new(0.9, 0.9, 0.9)
	glob.Color = KEGARE
	glob.Material = Enum.Material.SmoothPlastic
	glob.Reflectance = 0.3
	glob.Anchored = true
	glob.CanCollide = false
	glob.CanQuery = false
	glob.CanTouch = false
	glob.CFrame = CFrame.new(origin)
	local a0 = Instance.new("Attachment"); a0.Position = Vector3.new(0, 0.3, 0); a0.Parent = glob
	local a1 = Instance.new("Attachment"); a1.Position = Vector3.new(0, -0.3, 0); a1.Parent = glob
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Color = ColorSequence.new(KEGARE)
	trail.Lifetime = 0.25
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.LightInfluence = 1
	trail.Parent = glob
	glob.Parent = workspace

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = { glob, b.model }
	local enemies = workspace:FindFirstChild("Enemies")
	if enemies then table.insert(ignore, enemies) end
	params.FilterDescendantsInstances = ignore

	local pos, t0 = origin, os.clock()
	local conn
	conn = RunService.Heartbeat:Connect(function(dt)
		local nv = v - Vector3.new(0, GRAVITY * dt, 0)
		local step = (v + nv) * 0.5 * dt
		v = nv
		local hit = workspace:Raycast(pos, step, params)
		if hit or os.clock() - t0 > 3 then
			conn:Disconnect()
			local at = hit and hit.Position or pos
			glob:Destroy()
			local splash = Instance.new("Part")
			splash.Anchored = true; splash.CanCollide = false; splash.CanQuery = false; splash.Transparency = 1
			splash.Size = Vector3.one; splash.CFrame = CFrame.new(at); splash.Parent = workspace
			playSound(splash, cfg.SplatSound, 1.4, 70)
			Debris:AddItem(splash, 4)
			local char = hit and charOf(hit.Instance)
			if char then
				local hum = char:FindFirstChildOfClass("Humanoid")
				local _sd = (cfg.SpitDamage or 14) * (tonumber(char:GetAttribute("DDA_DamageScale")) or 1)
				if hum and hum.Health > 0 then hum:TakeDamage(_sd) end -- AdaptiveDifficulty
				local plr = Players:GetPlayerFromCharacter(char)
				if plr then fx:FireClient(plr, "spithit"); _fireDmgDir(plr, (b and b.root and b.root.Position) or at, _sd, "spit") end
			end
			-- puddle on the ground below the impact
			local groundParams = RaycastParams.new()
			groundParams.FilterType = Enum.RaycastFilterType.Exclude
			local ex = { b.model }
			if enemies then table.insert(ex, enemies) end
			for _, plr in ipairs(Players:GetPlayers()) do if plr.Character then table.insert(ex, plr.Character) end end
			groundParams.FilterDescendantsInstances = ex
			local down = workspace:Raycast(at + Vector3.new(0, 2, 0), Vector3.new(0, -14, 0), groundParams)
			if down then makePuddle(down.Position, cfg) end
			return
		end
		pos += step
		glob.CFrame = CFrame.new(pos)
	end)
end

function Spit:onDeath()
	local b = self.brain
	local pos = b.root and b.root.Position
	if not pos then return end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { b.model }
	local down = workspace:Raycast(pos, Vector3.new(0, -8, 0), params)
	if down then
		playSound(b.root, b.config.SplatSound, 1.6, 70)
		makePuddle(down.Position, b.config, 1.3)
	end
end

----------------------------------------------------------------------------
-- Burst (Anom_Hazmat, Dec 21 2026): no attack of its own. When it dies the
-- suit tears: a gas burst hurts anyone close, leaves a wide burning puddle and
-- makes a noise that calls the dead.
----------------------------------------------------------------------------
local Burst = setmetatable({}, { __index = Base })
Burst.__index = Burst

function Burst.new(brain)
	return setmetatable({ brain = brain, token = 0, nextAt = 0 }, Burst)
end

function Burst:update()
	return false
end

function Burst:onDeath()
	local b, cfg = self.brain, self.brain.config
	local pos = b.root and b.root.Position
	if not pos then return end
	if cfg.BurstExplode then -- fuel cans (Anom_PumpMan, Dec 22 2026): a hiss, then the same blast an explosive barrel makes
		local killer = Players:GetPlayerByUserId(tonumber(b.model:GetAttribute("LastHitBy")) or 0)
		playSound(b.root, cfg.SplatSound, 1.6, 80)
		task.delay(cfg.BurstFuse or 0.5, function()
			local at = b.root and b.root.Parent and b.root.Position or pos
			for _, d in ipairs(b.model.Parent and b.model:GetDescendants() or {}) do
				if d:IsA("BasePart") and d.Name == "GR_FuelCans_Body" then d.Transparency = 1 end
			end
			if _G.TLN_Explode then
				_G.TLN_Explode(at, { radius = cfg.BurstRadius or 13, damage = cfg.BurstDamage or 150, building = 160, kind = "barrel",
					player = killer, hurtPlayers = cfg.BurstHurt or 34 })
			end
			if _G.ReportEnemyNoise then _G.ReportEnemyNoise(at, cfg.BurstNoise or 120) end
			local rp = RaycastParams.new()
			rp.FilterType = Enum.RaycastFilterType.Exclude
			rp.FilterDescendantsInstances = { b.model }
			local g = workspace:Raycast(at + Vector3.new(0, 1, 0), Vector3.new(0, -9, 0), rp)
			if g then makePuddle(g.Position, cfg, cfg.BurstPuddleScale or 2) end
		end)
		return
	end
	playSound(b.root, cfg.BurstSound or cfg.SplatSound, 2, 110)
	if _G.ReportEnemyNoise then _G.ReportEnemyNoise(pos, cfg.BurstNoise or 90) end
	local holder = Instance.new("Part")
	holder.Anchored = true; holder.CanCollide = false; holder.CanQuery = false; holder.CanTouch = false
	holder.Transparency = 1; holder.Size = Vector3.one; holder.CFrame = CFrame.new(pos)
	local att = Instance.new("Attachment"); att.Parent = holder
	local p = Instance.new("ParticleEmitter")
	p.Texture = "rbxasset://textures/particles/smoke_main.dds"
	p.Color = ColorSequence.new(Color3.fromRGB(26, 20, 30), Color3.fromRGB(58, 52, 40))
	p.LightInfluence = 1
	p.Speed = NumberRange.new(7, 15)
	p.SpreadAngle = Vector2.new(180, 180)
	p.Drag = 3
	p.Lifetime = NumberRange.new(1.4, 2.4)
	p.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 7) })
	p.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
	p.Enabled = false
	p.Parent = att
	holder.Parent = workspace
	p:Emit(70)
	Debris:AddItem(holder, 4)
	local r = cfg.BurstRadius or 9
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if root and hum and hum.Health > 0 and plr:GetAttribute("InGame") == true then
			local d = (root.Position - pos).Magnitude
			if d <= r then
				local dmg = (cfg.BurstDamage or 24) * (1 - 0.5 * d / r) * (tonumber(char:GetAttribute("DDA_DamageScale")) or 1)
				hum:TakeDamage(dmg) -- AdaptiveDifficulty
				fx:FireClient(plr, "burn")
				_fireDmgDir(plr, pos, dmg, "acid")
			end
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { b.model }
	local down = workspace:Raycast(pos, Vector3.new(0, -8, 0), params)
	if down then makePuddle(down.Position, cfg, cfg.BurstPuddleScale or 2) end
end

----------------------------------------------------------------------------
local KINDS = { Shriek = Shriek, Spit = Spit, Burst = Burst }

function Abilities.attach(brain)
	local kind = KINDS[brain.config.Ability]
	return kind and kind.new(brain) or nil
end

return Abilities
