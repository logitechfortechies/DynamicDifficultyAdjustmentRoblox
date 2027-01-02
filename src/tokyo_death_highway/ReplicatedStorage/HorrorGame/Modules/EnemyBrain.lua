local _dmgDirRemote = nil
local function _fireDmgDir(victimChar, attackerPos, dmg, kind)
	if not victimChar or typeof(attackerPos) ~= "Vector3" then return end
	local plr = game:GetService("Players"):GetPlayerFromCharacter(victimChar)
	if not plr then return end
	if not _dmgDirRemote then
		local hg = game:GetService("ReplicatedStorage"):FindFirstChild("HorrorGame")
		local rem = hg and hg:FindFirstChild("Remotes")
		_dmgDirRemote = rem and rem:FindFirstChild("DamageDirection")
	end
	if _dmgDirRemote then _dmgDirRemote:FireClient(plr, attackerPos, dmg or 15, kind or "melee") end
end

local Players            = game:GetService("Players")
local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage  = game:GetService("ReplicatedStorage")
local modules       = ReplicatedStorage:WaitForChild("HorrorGame", 10):WaitForChild("Modules", 10)
local EnemyConfig   = require(modules:WaitForChild("EnemyConfig", 10))
local EnemyDirector = require(modules:WaitForChild("EnemyDirector", 10))
local EnemyAnimator = require(modules:WaitForChild("EnemyAnimator", 10))
local NavHelper do
	local m = modules:FindFirstChild("NavHelper")
	local ok, res = pcall(function() return m and require(m) end)
	NavHelper = ok and res or nil
end
-- special anomaly behaviour (shriek, spit); optional so a missing module can't break the AI
local AnomalyAbilities do
	local m = modules:FindFirstChild("AnomalyAbilities")
	local ok, res = pcall(function() return m and require(m) end)
	AnomalyAbilities = ok and res or nil
end
local remotes          = ReplicatedStorage:WaitForChild("HorrorGame", 10):WaitForChild("Remotes", 10)
local kickFeedback     = remotes:WaitForChild("KickFeedback", 10)
local MeleeFx = require(script.Parent:WaitForChild("MeleeFx"))
local grabStartedRE    = remotes:WaitForChild("GrabStarted", 10)
local grabEndedRE      = remotes:WaitForChild("GrabEnded", 10)
local grabBreakRE      = remotes:WaitForChild("GrabBreakRequest", 10)
local grabProgressRE   = remotes:WaitForChild("GrabEscapeProgress", 10)
local _grabbedPlayers = {}
_G.GrabbedPlayers = _grabbedPlayers
local function playSound(parent, soundId, volume, pitchMin, pitchMax)
	if not soundId or soundId == "" or soundId == "rbxassetid://" then return end
	if type(soundId) == "table" then
		if #soundId == 0 then return end
		soundId = soundId[math.random(1, #soundId)]
	end
	local s = Instance.new("Sound")
	s.SoundId = soundId
	s.Volume  = volume or 1
	if pitchMin then
		s.PlaybackSpeed = pitchMin + math.random() * ((pitchMax or pitchMin) - pitchMin)
	end
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 6
	s.RollOffMaxDistance = 65
	s.Parent  = parent
	s:Play()
	game:GetService("Debris"):AddItem(s, 4)
end
local EnemyBrain = {}
EnemyBrain.__index = EnemyBrain
local _registry = {}
local _thralls = {} -- brains under a command ofuda (HYAKKI, see thrallUpdate)
local function isThrall(model) return (model:GetAttribute("ThrallUntil") or 0) > workspace:GetServerTimeNow() end
EnemyBrain.isThrall = isThrall
-- who the anomalies may hunt: survivors in a match, the sparring ring, and the lobby's combat simulation (LobbyPvPService)
-- the silenced rifle's GHOST (WeaponAbilityServer): nothing can find you while it runs -- (arms patch)
local function ghosted(player)
	return player ~= nil and (tonumber(player:GetAttribute("GhostUntil")) or 0) > workspace:GetServerTimeNow()
end
local function huntable(player)
	if ghosted(player) then return false end
	return player:GetAttribute("InGame") == true or player:GetAttribute("InRing") == true
		or (player:GetAttribute("InPvP") == true and player:GetAttribute("PvPInvuln") ~= true and player:GetAttribute("PvPDuelId") == nil)
end
function EnemyBrain.getByModel(model) return _registry[model] end
local noiseEvents = {}
local enemyLineRE = remotes:WaitForChild("EnemyLine", 10)
local function pickRandom(t)
	return t[math.random(1, #t)]
end
local function getVoiceModeConfig(config, mode)
	local vl = config and config.VoiceLines
	local cfg = vl and vl[mode]
	if cfg and cfg.lines and #cfg.lines > 0 then
		return cfg
	end
	local fallback = EnemyConfig.Types[EnemyConfig.DefaultType]
	local fallbackVl = fallback and fallback.VoiceLines
	local fallbackCfg = fallbackVl and fallbackVl[mode]
	if fallbackCfg and fallbackCfg.lines and #fallbackCfg.lines > 0 then
		return fallbackCfg
	end
	return nil
end
local function tickVoice(self, mode)
	if self._quiet and self.state ~= "Attack" and self.state ~= "Grab" then return end -- you do not hear this one coming
	local cfg = getVoiceModeConfig(self.config, mode)
	if not cfg then return end
	local now = os.clock()
	if mode == "Idle" then
		if now < self._nextIdleLine then return end
		local interval = (cfg.intervalMin or 12) + math.random() * math.max(0, (cfg.intervalMax or 25) - (cfg.intervalMin or 12))
		self._nextIdleLine = now + interval
		if math.random() > (cfg.chance or 0.35) then return end
	elseif mode == "Combat" then
		if now < self._nextCombatLine then return end
		local interval = (cfg.intervalMin or 6) + math.random() * math.max(0, (cfg.intervalMax or 12) - (cfg.intervalMin or 6))
		self._nextCombatLine = now + interval
	end
	local soundId = pickRandom(cfg.lines)
	if not soundId or soundId == "" then return end
	if enemyLineRE then
		enemyLineRE:FireAllClients(self.model, soundId)
	end
end
_G.ReportEnemyNoise = function(position, radius)
	if typeof(position) ~= "Vector3" then return end
	table.insert(noiseEvents, {
		position  = position,
		radius    = tonumber(radius) or 60,
		expiresAt = os.clock() + 2.5,
	})
end
local function pruneNoise()
	local now = os.clock()
	for i = #noiseEvents, 1, -1 do
		if noiseEvents[i].expiresAt <= now then table.remove(noiseEvents, i) end
	end
end
local function getNearestAlivePlayer(fromPosition)
	local bestPlayer, bestRoot, bestHumanoid, bestDist = nil, nil, nil, math.huge
	for _, player in ipairs(Players:GetPlayers()) do
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local hum  = char and char:FindFirstChildOfClass("Humanoid")
		-- Only players deployed in Survival are hunted, and downed players are
		-- left alone so teammates have a chance to revive them.
		-- A fresh spawn is shielded for a few seconds (SpawnShieldUntil, set by
		-- ZombieRoundDirector) so a respawn can't be camped.
		-- (InRing: sparring in the Sanctuary's ring - BoxingService)
		if root and hum and hum.Health > 0 and huntable(player)
			and char:GetAttribute("Downed") ~= true
			and (char:GetAttribute("SpawnShieldUntil") or 0) <= workspace:GetServerTimeNow() then
			local d = (root.Position - fromPosition).Magnitude
			if d < bestDist then
				bestPlayer, bestRoot, bestHumanoid, bestDist = player, root, hum, d
			end
		end
	end
	return bestPlayer, bestRoot, bestHumanoid, bestDist
end
-- Dec 21 2026 AI --------------------------------------------------------------
-- Targets: survivors and (in the ward) the ally cast. An ally counts as a bit farther away
-- than a survivor, and whoever just shot this anomaly counts as closer (it turns on them).
-- Packs: an anomaly that spots someone calls the idle ones around it. Footsteps: sprinting
-- survivors make noise (walking makes a little); crouching or riding makes none.
local RunService = game:GetService("RunService")
local IS_SERVER = RunService:IsServer()
local IN_LOBBY = false
do
	local pc = modules:FindFirstChild("PlaceConfig")
	local ok, PC = pcall(function() return pc and require(pc) end)
	if ok and PC and PC.isLobby then
		local ok2, v = pcall(PC.isLobby)
		IN_LOBBY = ok2 and v == true
	end
end
local ALLY_WEIGHT, REVENGE_WEIGHT = 1.25, 0.7
local function getBestTarget(self, fromPosition)
	local bestRoot, bestHum, bestScore = nil, nil, math.huge
	local lastBy = self and self.model:GetAttribute("LastHitBy")
	local revenge = self and (os.clock() - (self._lastHitAt or 0) < 6)
	local now = workspace:GetServerTimeNow()
	for _, player in ipairs(Players:GetPlayers()) do
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local hum  = char and char:FindFirstChildOfClass("Humanoid")
		if root and hum and hum.Health > 0 and huntable(player)
			and char:GetAttribute("Downed") ~= true
			and (char:GetAttribute("SpawnShieldUntil") or 0) <= now then
			local d = (root.Position - fromPosition).Magnitude
			if revenge and lastBy == player.UserId then d *= REVENGE_WEIGHT end
			if d < bestScore then bestRoot, bestHum, bestScore = root, hum, d end
		end
	end
	do -- (the lobby's staff are off limits; paper soldiers of KATASHIRO are fair game everywhere)
		local allies = workspace:FindFirstChild("Allies")
		if allies then
			for _, m in ipairs(allies:GetChildren()) do
				if m:GetAttribute("Targetable") == true and (not IN_LOBBY or m:GetAttribute("Katashiro") == true) and m:GetAttribute("Downed") ~= true then
					local r = m:FindFirstChild("HumanoidRootPart")
					local h = m:FindFirstChildOfClass("Humanoid")
					if r and h and h.Health > 1 then
						local d = (r.Position - fromPosition).Magnitude * ALLY_WEIGHT
						if d < bestScore then bestRoot, bestHum, bestScore = r, h, d end
					end
				end
			end
		end
	end
	if not IN_LOBBY then -- soldiers with guns are only meat to them (SoldierBrain)
		local ef = workspace:FindFirstChild("Enemies")
		for _, m in ipairs(ef and ef:GetChildren() or {}) do
			if m:GetAttribute("Human") == true then
				local r, h = m:FindFirstChild("HumanoidRootPart"), m:FindFirstChildOfClass("Humanoid")
				if r and h and h.Health > 0 then
					local d = (r.Position - fromPosition).Magnitude * 1.15
					if d < bestScore then bestRoot, bestHum, bestScore = r, h, d end
				end
			end
		end
	end
	for b in pairs(_thralls) do -- and the traitors under a command ofuda
		if b ~= self and not b.isDead and b.model.Parent and b.root then
			local d = (b.root.Position - fromPosition).Magnitude * 1.1
			if d < bestScore then bestRoot, bestHum, bestScore = b.root, b.humanoid, d end
		end
	end
	return bestRoot, bestHum, bestScore
end
local function alertPack(self, root)
	local now = os.clock()
	if now - (self._lastPackCall or 0) < 4 then return end
	self._lastPackCall = now
	local myPos = self.root.Position
	local radius = self.config.PackRadius or 38
	for model, b in pairs(_registry) do
		if b ~= self and not b.isDead and model.Parent and not b.targetRoot and b.root then
			local st = b.state
			if (st == "Idle" or st == "Patrol" or st == "Investigate") and (b.root.Position - myPos).Magnitude <= radius then
				task.delay(0.15 + math.random() * 0.7, function()
					if b.isDead or b.targetRoot or not b.model.Parent then return end
					b.lastKnownPosition, b._calledAt = root.Position, os.clock()
					b._searchLeft, b._searchPauseUntil = nil, nil
					b.patrolDestination = nil
					b:_cancelPathTask()
					b.waypoints = nil
					b:setState("Investigate")
				end)
			end
		end
	end
	tickVoice(self, "Combat")
end
if IS_SERVER then
	task.spawn(function()
		while true do
			task.wait(0.5)
			for _, player in ipairs(Players:GetPlayers()) do
				local char = player.Character
				local root = char and char:FindFirstChild("HumanoidRootPart")
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				if root and hum and hum.Health > 0 and player:GetAttribute("InGame") == true and char:GetAttribute("InVehicle") ~= true
					and hum.FloorMaterial ~= Enum.Material.Air and _G.ReportEnemyNoise then
					local v = root.AssemblyLinearVelocity
					local spd = Vector3.new(v.X, 0, v.Z).Magnitude
					if spd > 17 then
						_G.ReportEnemyNoise(root.Position, 24)
					elseif spd > 9 and char:GetAttribute("Crouching") ~= true then
						_G.ReportEnemyNoise(root.Position, 9)
					end
				end
			end
		end
	end)
end

local Hunt = require(script.Parent:WaitForChild("EnemyHunt")) -- how they search, surround, climb and wait (Dec 25 2026)
local Moves = require(script.Parent:WaitForChild("EnemyMoves")) -- what each kind does: stalk, leap, combos, grabs, tricks (Dec 25 2026)
function EnemyBrain.new(model)
	local typeValue = model:FindFirstChild("Type")
	local enemyType = (typeValue and typeValue:IsA("StringValue") and typeValue.Value ~= "")
		and typeValue.Value or EnemyConfig.DefaultType
	local config = EnemyConfig.Types[enemyType]
	if not config then return nil end
	local humanoid  = model:FindFirstChildOfClass("Humanoid")
	local root      = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	if not humanoid or not root then return nil end
	model.PrimaryPart        = root
	humanoid.MaxHealth       = tonumber(model:GetAttribute("MaxHealth")) or config.MaxHealth
	-- a fresh spawn starts at full health (the templates' Humanoid.Health is
	-- whatever the rig shipped with - 40 - so only clamping it left every
	-- enemy at 40 HP)
	humanoid.Health = humanoid.MaxHealth
	humanoid.AutoRotate  = true
	humanoid.WalkSpeed   = config.WalkSpeed
	humanoid.BreakJointsOnDeath = false
	if NavHelper then
		NavHelper.setGroup(model, model:GetAttribute("Horde") == true and NavHelper.GROUPS.HORDE or NavHelper.GROUPS.ENEMY)
	end
	local isHeavy = (enemyType == "Tank") or model.Name:lower():find("brute") ~= nil
	local self = setmetatable({
		model            = model,
		humanoid         = humanoid,
		root             = root,
		config           = config,
		animator         = EnemyAnimator.new(model, config),
		state            = "Idle",
		targetPlayer     = nil,
		targetRoot       = nil,
		lastSeenAt       = 0,
		lastKnownPosition= nil,
		patrolOrigin     = root.Position,
		patrolDestination= nil,
		nextPatrolAt     = 0,
		nextRepathAt     = 0,
		currentPath      = nil,
		waypoints        = nil,
		_pathTask        = nil,
		_pathPending     = false,
		_pathToken       = 0,
		_lastPathDest    = nil,
		_agentRadius     = isHeavy and 2.8 or 2.0,
		_agentHeight     = isHeavy and 6.5 or 5.5,
		_canJump         = config.Crawler ~= true,
		_stuckPos        = root.Position,
		_stuckAt         = os.clock(),
		_stuckCount      = 0,
		_sidestepPos     = nil,
		_sidestepUntil   = 0,
		waypointIndex    = 1,
		nextAttackAt     = 0,
		isAttacking      = false,
		_attackToken     = 0,
		_getUpToken      = 0,
		isDead           = false,
		enemyType        = enemyType,
		lastHealth       = humanoid.Health,
		_staggerEndsAt   = 0,
		_lastHitAt       = 0,
		_kickGuiActive   = false,
		isGrabbing       = false,
		grabTarget       = nil,
		grabEscapeCount  = 0,
		nextGrabAt       = 0,
		_grabWeld        = nil,
		_grabConn        = nil,
		_grabDamageTask  = nil,
		_grabTimeoutTask = nil,
		_grabCharConn    = nil,
		_nextIdleLine    = 0,
		_nextCombatLine  = 0,
	}, EnemyBrain)
	if not humanoid or not humanoid.Parent then return nil end
	humanoid.HealthChanged:Connect(function(health) self:onHealthChanged(health) end)
	humanoid.Died:Connect(function() self:die() end)
	model:SetAttribute("AIState", self.state)
	_registry[model] = self
	if config.Ability and AnomalyAbilities then
		local ok, ab = pcall(AnomalyAbilities.attach, self)
		if ok then self.ability = ab else warn("[EnemyBrain] ability failed: " .. tostring(ab)) end
	end
	if config.Crawler then
		-- the crawl clips lay the body on the ground: it must not collide with it.
		-- The root keeps colliding (at hip height) so walls still stop it.
		for _, n in ipairs({ "Torso", "Head" }) do
			local p = model:FindFirstChild(n)
			if p then p.CanCollide = false end
		end
		root.CanCollide = true
	end
	humanoid.UseJumpPower, humanoid.JumpHeight = false, 5
	if IS_SERVER then
		Moves.bind({ registry = _registry, director = EnemyDirector, sound = playSound, dmgDir = _fireDmgDir, voice = tickVoice, lobby = IN_LOBBY })
		Moves.born(self)
		Hunt.born(self)
	end
	return self
end
function EnemyBrain:setState(state)
	if self.state == state then return end
	if state ~= "Chase" and state ~= "Attack" and self._face then
		self:leaveFootwork(state == "Stagger" or state == "Ragdoll" or state == "GettingUp" or state == "Grab" or state == "Held" or state == "Dead")
	end
	self.state = state
	self.model:SetAttribute("AIState", state)
end
function EnemyBrain:_cancelAttackAction(stopGetUp)
	self._attackToken = (self._attackToken or 0) + 1
	self.isAttacking = false
	if self._parryCloseAttack then
		self._parryCloseAttack()
		self._parryCloseAttack = nil
	end
	if self._parryCloseGrab then
		self._parryCloseGrab()
		self._parryCloseGrab = nil
	end
	EnemyDirector.releaseAttack(self.model)
	local tracks = self.animator and self.animator.tracks
	if not tracks then return end
	for _, name in ipairs({"attack", "grabStart", "grabLoop", "grabEnd"}) do
		local track = tracks[name]
		if track and track.IsPlaying then
			track:Stop(0.05)
		end
	end
	if stopGetUp then
		local getUpTrack = tracks.getUp
		if getUpTrack and getUpTrack.IsPlaying then
			getUpTrack:Stop(0.05)
		end
	end
end
function EnemyBrain:showKickPromptGui()
	self.model:SetAttribute("KickPromptVisible", true)
	self._kickGuiActive = true
end
function EnemyBrain:hideKickPromptGui()
	self.model:SetAttribute("KickPromptVisible", false)
	self._kickGuiActive = false
end
function EnemyBrain:enterStagger()
	self:_cancelAttackAction(true)
	if self.state == "GettingUp" then
		self._getUpToken = (self._getUpToken or 0) + 1
		self.humanoid.WalkSpeed = 0
	end
	if self.isGrabbing then
		self:releaseGrab(false)
	else
		self.isGrabbing = false
	end
	self:setState("Stagger")
	self.animator:playAction("stagger")
	self:_cancelPathTask()
	self.humanoid.WalkSpeed = 0
	self.humanoid.AutoRotate = false
	self.waypoints = nil
	self.currentPath = nil
	self.nextRepathAt = os.clock() + 999
	self.root.AssemblyLinearVelocity = Vector3.zero
	self.root.AssemblyAngularVelocity = Vector3.zero
	self.humanoid:MoveTo(self.root.Position)
	if self._staggerFreeze then
		if self._staggerFreeze.Attachment0 then self._staggerFreeze.Attachment0:Destroy() end
		self._staggerFreeze:Destroy()
	end
	local att = Instance.new("Attachment")
	att.Name = "StaggerFreezeAtt"
	att.Parent = self.root
	local lv = Instance.new("LinearVelocity")
	lv.Name = "StaggerFreeze"
	lv.Attachment0 = att
	lv.VectorVelocity = Vector3.zero
	lv.MaxForce = 1e5
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.Parent = self.root
	self._staggerFreeze = lv
	self._staggerEndsAt = os.clock() + (self.config.StaggerTime or 0.9)
	if self.config.CanBeKicked ~= false then
		self:showKickPromptGui()
		if not self._kickRemote then
			local kickRemote = remotes:FindFirstChild("PlayerKickRequest")
			self._kickRemote = kickRemote
		end
		if not self._kickConn then
			self._kickConn = remotes.PlayerKickRequest.OnServerEvent:Connect(function(player, targetModel)
				if targetModel ~= self.model then return end
				if self.isDead or self.state ~= "Stagger" then return end
				-- the kicker must actually be next to this enemy (client range is 6)
				local kchar = player.Character
				local kroot = kchar and kchar:FindFirstChild("HumanoidRootPart")
				if not kroot or (kroot.Position - self.root.Position).Magnitude > 9 then return end
				self:onPlayerKick(player)
			end)
		end
	end
end
function EnemyBrain:leaveStagger()
	self:hideKickPromptGui()
	if self.animator.tracks.stagger then
		self.animator.tracks.stagger:Stop(0.2)
	end
	if self._kickConn then
		self._kickConn:Disconnect()
		self._kickConn = nil
	end
	if self._staggerFreeze then
		if self._staggerFreeze.Attachment0 then self._staggerFreeze.Attachment0:Destroy() end
		self._staggerFreeze:Destroy()
		self._staggerFreeze = nil
	end
	self.humanoid.AutoRotate = true
	self.humanoid.WalkSpeed = self.config.WalkSpeed
	self.nextRepathAt = 0
	if not self.targetRoot then
		local _, root = getNearestAlivePlayer(self.root.Position)
		if root then
			local p = Players:GetPlayerFromCharacter(root.Parent)
			local dist = (root.Position - self.root.Position).Magnitude
			if dist <= self.config.SightRange then
				self.targetRoot   = root
				self.targetPlayer = p
				self.lastSeenAt   = os.clock()
				self.lastKnownPosition = root.Position
			end
		end
	end
	self:setState(self.targetRoot and "Chase" or "Idle")
end
-- Ragdoll (rebuilt Nov 17 2026): per-joint cone + twist limits with the cone axis along the
-- way each limb hangs, joint friction so bodies settle instead of flopping, only the six R6
-- limbs collide (with the world, never with each other: collision group RagdollLimb), the
-- welded visual meshes and the root stay non-colliding, and the root stays rigid to the torso.
local PhysicsService = game:GetService("PhysicsService")
local RAGDOLL_GROUP = "RagdollLimb"
pcall(function()
	if not PhysicsService:IsCollisionGroupRegistered(RAGDOLL_GROUP) then PhysicsService:RegisterCollisionGroup(RAGDOLL_GROUP) end
	PhysicsService:CollisionGroupSetCollidable(RAGDOLL_GROUP, RAGDOLL_GROUP, false)
end)
local RAGDOLL_LIMBS = { Head = true, Torso = true, ["Left Arm"] = true, ["Right Arm"] = true, ["Left Leg"] = true, ["Right Leg"] = true }
-- motor = { child limb, pivot in torso half-extents, hang direction (torso space), cone, twist }
local RAGDOLL_JOINTS = {
	Neck = { "Head", Vector3.new(0, 1, 0), Vector3.new(0, 1, 0), 35, 40 },
	["Right Shoulder"] = { "Right Arm", Vector3.new(1.5, 0.75, 0), Vector3.new(0, -1, 0), 95, 70 },
	["Left Shoulder"] = { "Left Arm", Vector3.new(-1.5, 0.75, 0), Vector3.new(0, -1, 0), 95, 70 },
	["Right Hip"] = { "Right Leg", Vector3.new(0.5, -1, 0), Vector3.new(0, -1, 0), 75, 30 },
	["Left Hip"] = { "Left Leg", Vector3.new(-0.5, -1, 0), Vector3.new(0, -1, 0), 75, 30 },
}
local function ragdollOn(model)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.PlatformStand = true
		humanoid.AutoRotate = false
	end
	local torso = model:FindFirstChild("Torso")
	if not torso or torso:FindFirstChild("Ragdoll_Neck") or torso:FindFirstChild("Ragdoll_Right Hip") then return end
	local root = model:FindFirstChild("HumanoidRootPart")
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			if part:GetAttribute("_ragdollCanCollide") == nil then part:SetAttribute("_ragdollCanCollide", part.CanCollide) end
			if RAGDOLL_LIMBS[part.Name] and part.Parent == model then
				part:SetAttribute("_ragdollGroup", part.CollisionGroup)
				part.CanCollide = true
				part.CollisionGroup = RAGDOLL_GROUP
			else
				part.CanCollide = false
			end
		end
	end
	if root then
		root:SetAttribute("_ragdollMassless", root.Massless)
		root.Massless = true
	end
	local hx, hy = torso.Size.X / 2, torso.Size.Y / 2
	for _, obj in ipairs(model:GetDescendants()) do
		if obj:IsA("Motor6D") then
			local j = RAGDOLL_JOINTS[obj.Name]
			local child = j and model:FindFirstChild(j[1])
			if child then
				local pivot = torso.CFrame * Vector3.new(j[2].X * hx, j[2].Y * hy, 0)
				local axis = torso.CFrame:VectorToWorldSpace(j[3])
				local frame = CFrame.fromMatrix(pivot, axis, torso.CFrame.LookVector)
				local a0 = Instance.new("Attachment")
				a0.Name = "RagdollA0_" .. obj.Name
				a0.Parent = torso
				a0.WorldCFrame = frame
				local a1 = Instance.new("Attachment")
				a1.Name = "RagdollA1_" .. obj.Name
				a1.Parent = child
				a1.WorldCFrame = frame
				local ball = Instance.new("BallSocketConstraint")
				ball.Name = "Ragdoll_" .. obj.Name
				ball.Attachment0 = a0
				ball.Attachment1 = a1
				ball.LimitsEnabled = true
				ball.UpperAngle = j[4]
				ball.TwistLimitsEnabled = true
				ball.TwistLowerAngle = -j[5]
				ball.TwistUpperAngle = j[5]
				ball.Restitution = 0
				pcall(function() ball.MaxFrictionTorque = 6 end)
				ball.Parent = torso
				obj.Enabled = false
			end
		end
	end
end
local function enableRagdoll(model)
	ragdollOn(model)
end
local function enableKickRagdoll(model)
	ragdollOn(model)
end
-- The limb a shot landed on (WeaponServer's LastHitZone), for the death push.
local function ragdollHitLimb(model)
	local z = tostring(model:GetAttribute("LastHitZone") or ""):lower()
	local side = math.random() < 0.5 and "Left" or "Right"
	if z:find("head") then return model:FindFirstChild("Head") end
	if z:find("leg") or z:find("foot") then return model:FindFirstChild(side .. " Leg") end
	if z:find("arm") or z:find("hand") then return model:FindFirstChild(side .. " Arm") end
	return model:FindFirstChild("Torso")
end
-- Push a fresh ragdoll: the torso (and the root riding on it) takes the full push plus a spin
-- that tips the body over in the push direction, the hit limb a bit more, the other limbs
-- less so they trail behind instead of the whole body sliding as one block.
local function ragdollPush(model, vel, hitPart)
	local torso = model:FindFirstChild("Torso")
	if not torso then
		for _, part in ipairs(model:GetDescendants()) do
			if part:IsA("BasePart") and not part.Anchored then part.AssemblyLinearVelocity = vel end
		end
		return
	end
	local flat = Vector3.new(vel.X, 0, vel.Z)
	local spin = flat.Magnitude > 0.05 and Vector3.yAxis:Cross(flat.Unit) * math.clamp(flat.Magnitude * 0.2, 2.5, 9) or Vector3.zero
	for _, part in ipairs(model:GetChildren()) do
		if part:IsA("BasePart") and not part.Anchored and RAGDOLL_LIMBS[part.Name] then
			local k = (part == torso) and 1 or ((part == hitPart) and 1.35 or 0.7)
			part.AssemblyLinearVelocity = vel * k
			part.AssemblyAngularVelocity = (part == torso) and spin or Vector3.zero
		end
	end
end
-- Back on its feet after a ragdoll: the root goes upright where the torso landed, at standing
-- height over the ground there (legs + half the root), facing `look`.
local standParams = RaycastParams.new()
standParams.FilterType = Enum.RaycastFilterType.Exclude
local function ragdollStandUp(model, root, look)
	if not root then return end
	local torso = model:FindFirstChild("Torso")
	local pos = (torso or root).Position
	local leg = model:FindFirstChild("Left Leg")
	local stand = (leg and leg.Size.Y or 2) + root.Size.Y / 2
	local skip = { model }
	local enemies = workspace:FindFirstChild("Enemies")
	if enemies then table.insert(skip, enemies) end
	standParams.FilterDescendantsInstances = skip
	local hit = workspace:Raycast(pos + Vector3.new(0, 2.5, 0), Vector3.new(0, -14, 0), standParams)
	local at = Vector3.new(pos.X, hit and (hit.Position.Y + stand) or (pos.Y + 1.5), pos.Z)
	look = (look and Vector3.new(look.X, 0, look.Z).Magnitude > 0.01) and Vector3.new(look.X, 0, look.Z).Unit or Vector3.new(0, 0, -1)
	root.CFrame = CFrame.lookAt(at, at + look)
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
end
local function disableRagdoll(model)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			part.AssemblyLinearVelocity = Vector3.zero
			part.AssemblyAngularVelocity = Vector3.zero
		end
	end
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			local g = part:GetAttribute("_ragdollGroup")
			if g ~= nil then
				part.CollisionGroup = g
				part:SetAttribute("_ragdollGroup", nil)
			end
			local ml = part:GetAttribute("_ragdollMassless")
			if ml ~= nil then
				part.Massless = ml
				part:SetAttribute("_ragdollMassless", nil)
			end
		end
	end
	if humanoid then humanoid.PlatformStand = false end
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			local original = part:GetAttribute("_ragdollCanCollide")
			if original ~= nil then
				part.CanCollide = original
				part:SetAttribute("_ragdollCanCollide", nil)
			end
		end
	end
	for _, obj in ipairs(model:GetDescendants()) do
		if obj.Name:find("^Ragdoll_") and obj:IsA("BallSocketConstraint") then obj:Destroy() end
		if obj.Name:find("^RagdollA0_") or obj.Name:find("^RagdollA1_") then obj:Destroy() end
	end
	task.defer(function()
		for _, obj in ipairs(model:GetDescendants()) do
			if obj:IsA("Motor6D") then obj.Enabled = true end
		end
	end)
end
function EnemyBrain:tryGrab()
	local cfg = self.config
	if self._noGrab or not cfg.GrabChance or cfg.GrabChance <= 0 then return false end
	if self.isGrabbing or self.isAttacking then return false end
	if self.targetPlayer and self.targetPlayer:GetAttribute("IsDead") == true then return false end
	if self.state == "Stagger" or self.state == "Ragdoll" or self.state == "GettingUp" or self.state == "Dead" then return false end
	if os.clock() < self.nextGrabAt then return false end
	if not self.targetPlayer or not self.targetRoot then return false end
	if self.targetRoot.Parent and self.targetRoot.Parent:GetAttribute("HeatInvuln") == true then return false end
	if (tonumber(self.targetPlayer:GetAttribute("StormUntil")) or 0) > workspace:GetServerTimeNow() then return false end -- the minigun's BULLET STORM
	if self.targetRoot.Parent and self.targetRoot.Parent:GetAttribute("InVehicle") == true then return false end -- riders in an HMV (VehicleService)
	if (self.targetRoot.Position - self.root.Position).Magnitude > cfg.AttackRange then return false end
	if not EnemyDirector.requestAttack(self.model) then return false end
	if math.random() > Moves.grabChance(self) then
		EnemyDirector.releaseAttack(self.model)
		self.nextGrabAt = os.clock() + (cfg.GrabFailCooldown or cfg.AttackCooldown * 2)
		return false
	end
	self.isAttacking = true
	self:setState("Attack")
	self:stepIn(cfg.GrabWindup or cfg.AttackWindup or 0.5)
	self.animator:playAction("grabStart")
	local capturedSelfGrab = self
	local myToken = self._attackToken
	if self.targetPlayer and _G.OpenParryWindow then
		capturedSelfGrab._parriedGrab = false
		task.delay(0.055, function()
			if capturedSelfGrab.isDead then return end
			if capturedSelfGrab._attackToken ~= myToken then return end
			if not capturedSelfGrab.isAttacking then return end
			if _grabbedPlayers[capturedSelfGrab.targetPlayer] then return end
			capturedSelfGrab._parryCloseGrab = _G.OpenParryWindow(capturedSelfGrab.targetPlayer, function()
				capturedSelfGrab._parriedGrab = true
				capturedSelfGrab._parryCloseGrab = nil
				capturedSelfGrab.isAttacking = false
				if not capturedSelfGrab.isDead and capturedSelfGrab.model.Parent then
					capturedSelfGrab:enterStagger()
				end
			end, capturedSelfGrab.model)
		end)
	end
	local windupPlayer = self.targetPlayer
	task.delay(cfg.GrabWindup or cfg.AttackWindup or 0.5, function()
		if capturedSelfGrab._attackToken ~= myToken then
			EnemyDirector.releaseAttack(capturedSelfGrab.model)
			return
		end
		capturedSelfGrab.isAttacking = false
		if capturedSelfGrab._parriedGrab then
			capturedSelfGrab._parriedGrab = false
			EnemyDirector.releaseAttack(capturedSelfGrab.model)
			if not capturedSelfGrab.isDead then capturedSelfGrab:setState(capturedSelfGrab.targetRoot and "Chase" or "Idle") end
			return
		end
		if capturedSelfGrab._parryCloseGrab then
			capturedSelfGrab._parryCloseGrab()
			capturedSelfGrab._parryCloseGrab = nil
		end
		if capturedSelfGrab.isDead or capturedSelfGrab.isGrabbing then
			EnemyDirector.releaseAttack(capturedSelfGrab.model)
			return
		end
		local char2 = windupPlayer and windupPlayer.Character
		local root2 = char2 and char2:FindFirstChild("HumanoidRootPart")
		local hum2  = char2 and char2:FindFirstChildOfClass("Humanoid")
		if not root2 or not hum2 or hum2.Health <= 0 then
			EnemyDirector.releaseAttack(capturedSelfGrab.model)
			capturedSelfGrab:setState(capturedSelfGrab.targetRoot and "Chase" or "Idle")
			return
		end
		if (root2.Position - capturedSelfGrab.root.Position).Magnitude > (cfg.AttackRange + 2) then
			EnemyDirector.releaseAttack(capturedSelfGrab.model)
			capturedSelfGrab.nextGrabAt = os.clock() + (cfg.GrabFailCooldown or cfg.AttackCooldown * 2)
			capturedSelfGrab:setState(capturedSelfGrab.targetRoot and "Chase" or "Idle")
			return
		end
		capturedSelfGrab:startGrab(windupPlayer)
	end)
	return true
end
function EnemyBrain:startGrab(player)
	local cfg = self.config
	local char = player and player.Character
	local playerRoot = char and char:FindFirstChild("HumanoidRootPart")
	local playerHum  = char and char:FindFirstChildOfClass("Humanoid")
	if not playerRoot or not playerHum or playerHum.Health <= 0 then
		EnemyDirector.releaseAttack(self.model)
		self:setState(self.targetRoot and "Chase" or "Idle")
		return
	end
	-- Não iniciar grab em jogador que já está na death screen
	if player:GetAttribute("IsDead") == true then
		EnemyDirector.releaseAttack(self.model)
		self:setState(self.targetRoot and "Chase" or "Idle")
		return
	end
	if _grabbedPlayers[player] then
		EnemyDirector.releaseAttack(self.model)
		self.nextGrabAt = os.clock() + (self.config.GrabFailCooldown or self.config.AttackCooldown * 2)
		self:setState(self.targetRoot and "Chase" or "Idle")
		return
	end
	_grabbedPlayers[player] = true
	player:SetAttribute("IsGrabbed", true)
	if char then char:SetAttribute("IsGrabbed", true) end
	if self._parryCloseGrab then
		self._parryCloseGrab()
		self._parryCloseGrab = nil
	end
	self.isGrabbing    = true
	self.grabTarget    = player
	self.grabEscapeCount = 0
	self:setState("Grab")
	self:_cancelPathTask()
	self.humanoid.WalkSpeed = 0
	self.humanoid.AutoRotate = false
	self.humanoid:MoveTo(self.root.Position)
	local toPlayer = (playerRoot.Position - self.root.Position) * Vector3.new(1,0,1)
	if toPlayer.Magnitude > 0.1 then
		self.root.CFrame = CFrame.new(self.root.Position, self.root.Position + toPlayer)
	end
	local weldOffset = cfg.GrabWeldOffset or CFrame.new(0, 0, -1.5)
	local weld = Instance.new("Weld")
	weld.Name = "GrabWeld"
	weld.Part0 = self.root
	weld.Part1 = playerRoot
	weld.C0 = weldOffset
	weld.C1 = CFrame.new()
	weld.Parent = self.root
	self._grabWeld = weld
	self._grabOriginalWalkSpeed  = playerHum.WalkSpeed
	self._grabOriginalJumpPower  = playerHum.JumpPower
	self._grabOriginalJumpHeight = playerHum.JumpHeight
	playerHum.WalkSpeed = 0
	playerHum.JumpPower = 0
	playerHum.JumpHeight = 0
	playerRoot.Anchored = false
	local grabAnims = cfg.GrabAnimations or {}
	self.animator:playAction("grabStart")
	self.animator:play("grabLoop", 0.15)
	grabStartedRE:FireClient(player, self.model, grabAnims, cfg.GrabEscapeThreshold or 14)
	Moves.grabbed(self, player)
	local dmgPerSec = cfg.GrabDamagePerSecond or 4
	local biteTick = 0
	self._grabDamageTask = task.spawn(function()
		while self.isGrabbing and not self.isDead do
			task.wait(1)
			if self.isGrabbing and not self.isDead then
				local ph = char and char:FindFirstChildOfClass("Humanoid")
				if ph and ph.Health > 0 then
					local _gd = dmgPerSec * (tonumber(char:GetAttribute("DDA_DamageScale")) or 1)
					ph:TakeDamage(_gd) -- AdaptiveDifficulty
					biteTick += 1
					if biteTick % 2 == 1 and cfg.AttackSounds and cfg.AttackSounds.bite then
						playSound(self.root, cfg.AttackSounds.bite, 0.85, 0.88, 1.12)
					end
					if self.root then _fireDmgDir(char, self.root.Position, _gd, "grab") end
				else
					self:releaseGrab(false)
					break
				end
			end
		end
	end)
	local maxDur = cfg.GrabDuration or 7
	self._grabTimeoutTask = task.delay(maxDur, function()
		if self.isGrabbing then
			local timeoutChar = player and player.Character
			local timeoutHum  = timeoutChar and timeoutChar:FindFirstChildOfClass("Humanoid")
			if timeoutHum and timeoutHum.Health > 0 then
				timeoutHum.Health = 0
			end
			self:releaseGrab(false)
		end
	end)
	if self._grabConn then self._grabConn:Disconnect() end
	self._grabConn = grabBreakRE.OnServerEvent:Connect(function(requestPlayer)
		if requestPlayer ~= player then return end
		if not self.isGrabbing then return end
		self.grabEscapeCount += 1
		local threshold = cfg.GrabEscapeThreshold or 14
		grabProgressRE:FireClient(player, self.grabEscapeCount, threshold)
		if self.grabEscapeCount >= threshold then
			self:releaseGrab(true)
		end
	end)
	if self._grabCharConn then self._grabCharConn:Disconnect() end
	self._grabCharConn = player.CharacterRemoving:Connect(function()
		self._grabCharConn:Disconnect()
		self._grabCharConn = nil
		if self.isGrabbing and self.grabTarget == player then
			self:releaseGrab(false)
		end
	end)
end
function EnemyBrain:releaseGrab(playerEscaped)
	if not self.isGrabbing then return end
	local player = self.grabTarget
	if player then
		_grabbedPlayers[player] = nil
		player:SetAttribute("IsGrabbed", false)
		local char = player.Character
		if char then char:SetAttribute("IsGrabbed", false) end
	end
	self.grabTarget = nil
	self.grabEscapeCount = 0
	self.nextGrabAt = os.clock() + (self.config.GrabCooldown or 8)
	if self._grabConn then
		self._grabConn:Disconnect()
		self._grabConn = nil
	end
	if self._grabCharConn then
		self._grabCharConn:Disconnect()
		self._grabCharConn = nil
	end
	if self._grabDamageTask then
		pcall(task.cancel, self._grabDamageTask)
		self._grabDamageTask = nil
	end
	if self._grabTimeoutTask then
		pcall(task.cancel, self._grabTimeoutTask)
		self._grabTimeoutTask = nil
	end
	if self.root and self.root.Parent then
		self.root.AssemblyLinearVelocity = Vector3.zero
		self.root.AssemblyAngularVelocity = Vector3.zero
	end
	if self._grabWeld then
		self._grabWeld:Destroy()
		self._grabWeld = nil
	end
	local char = player and player.Character
	local playerRoot = char and char:FindFirstChild("HumanoidRootPart")
	local playerHum  = char and char:FindFirstChildOfClass("Humanoid")
	if self.root and self.root.Parent then
		for _, w in ipairs(self.root:GetChildren()) do
			if w:IsA("Weld") and w.Name == "GrabWeld" then w:Destroy() end
		end
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		local plrChar = plr.Character
		local plrRoot = plrChar and plrChar:FindFirstChild("HumanoidRootPart")
		if plrRoot then
			for _, w in ipairs(plrRoot:GetChildren()) do
				if w:IsA("Weld") and w.Name == "GrabWeld" then w:Destroy() end
			end
		end
	end
	if playerHum and playerHum.Health > 0 then
		playerHum.WalkSpeed = self._grabOriginalWalkSpeed or 16
		playerHum.JumpPower = self._grabOriginalJumpPower or 50
		playerHum.JumpHeight = self._grabOriginalJumpHeight or 7.2
		playerHum.PlatformStand = false
	end
	self._grabOriginalWalkSpeed  = nil
	self._grabOriginalJumpPower  = nil
	self._grabOriginalJumpHeight = nil
	self.isGrabbing = false
	if player then
		grabEndedRE:FireClient(player, playerEscaped)
	end
	EnemyDirector.releaseAttack(self.model)
	if playerEscaped then
		local char2 = player and player.Character
		local playerRoot2 = char2 and char2:FindFirstChild("HumanoidRootPart")
		local knockDir = Vector3.new(0, 0.35, 0)
		if playerRoot2 then
			local flat = (self.root.Position - playerRoot2.Position) * Vector3.new(1, 0, 1)
			if flat.Magnitude > 0.01 then
				knockDir = (flat.Unit + Vector3.new(0, 0.4, 0)).Unit
			end
		end
		local preLook do
			local lv = self.root.CFrame.LookVector
			local flat = Vector3.new(lv.X, 0, lv.Z)
			preLook = flat.Magnitude > 0.01 and flat.Unit or Vector3.new(0, 0, 1)
		end
		self:setState("Ragdoll")
		self.humanoid.AutoRotate = false
		self.humanoid.WalkSpeed = 0
		self.waypoints = nil
		self.currentPath = nil
		self.nextRepathAt = os.clock() + 999
		self.humanoid:MoveTo(self.root.Position)
		self.animator:stopAll()
		enableKickRagdoll(self.model)
		local force = self.config.GrabEscapeKnockback or 45
		task.defer(function()
			if not self.model.Parent then return end
			local vel = knockDir * force
			ragdollPush(self.model, vel)
		end)
		local ragdollTime = self.config.GrabEscapeRagdollTime or 2.0
		task.delay(ragdollTime, function()
			if self.isDead or not self.model.Parent then return end
			disableRagdoll(self.model)
			self.humanoid.PlatformStand = false
			local hrp = self.root
			ragdollStandUp(self.model, hrp, preLook)
			self.humanoid.AutoRotate = true
			self:setState("GettingUp")
			self._getUpToken = (self._getUpToken or 0) + 1
			local getUpToken = self._getUpToken
			self:hideKickPromptGui()
			local getUpTrack = self.animator:playAction("getUp")
			local getUpTime = 1.8
			if getUpTrack and getUpTrack.Length > 0.1 then getUpTime = getUpTrack.Length end
			task.delay(getUpTime, function()
				if self.isDead or not self.model.Parent then return end
				if self.state ~= "GettingUp" or self._getUpToken ~= getUpToken then return end
				self.humanoid.WalkSpeed = self.config.WalkSpeed
				self.nextAttackAt = os.clock() + (self.config.AttackCooldown or 2.2)
				self:setState(self.targetRoot and "Chase" or "Idle")
			end)
		end)
	else
		self.animator:stopAll()
		self.humanoid.AutoRotate = true
		self.humanoid.WalkSpeed = self.config.WalkSpeed
		self:setState(self.targetRoot and "Chase" or "Idle")
	end
end
-- Spawned lying down (a Yomigaeri rising from its body, HarvestService):
-- play the get-up clip and hold still until it is on its feet.
function EnemyBrain:rise()
	if self.isDead then return end
	self:setState("GettingUp")
	self._getUpToken = (self._getUpToken or 0) + 1
	local token = self._getUpToken
	self.humanoid.WalkSpeed = 0
	local track = self.animator:playAction("getUp")
	local t = 1.8
	if track and track.Length > 0.1 then t = track.Length end
	task.delay(t, function()
		if self.isDead or not self.model.Parent then return end
		if self.state ~= "GettingUp" or self._getUpToken ~= token then return end
		self.humanoid.WalkSpeed = self.config.WalkSpeed
		self:setState(self.targetRoot and "Chase" or "Idle")
	end)
end

function EnemyBrain:onPlayerKick(player)
	if self.isDead then return end
	if _grabbedPlayers and _grabbedPlayers[player] then return end
	self:hideKickPromptGui()
	if self._kickConn then self._kickConn:Disconnect(); self._kickConn = nil end
	self._attackToken = (self._attackToken or 0) + 1
	local cfg = self.config
	local sounds = cfg.KickSounds or {}
	playSound(self.root, sounds.kickSwing, 0.9)
	playSound(self.root, sounds.kickVoice, 0.85)
	if kickFeedback and player then kickFeedback:FireClient(player, self.model) end
	local windupDelay = cfg.KickWindup or 0.28
	self._staggerEndsAt = os.clock() + windupDelay + 0.5 -- it stays reeling until the foot gets there
	task.delay(windupDelay, function()
		if not self.model.Parent then return end
		if not self.isDead then self:_kickLands(player) end
		playSound(self.root, sounds.zombieGrunt, 1.0)
		playSound(self.root, sounds.kickImpact, 1.0)
		local kickerChar2 = player and player.Character
		local kickerRoot2 = kickerChar2 and kickerChar2:FindFirstChild("HumanoidRootPart")
		if kickerRoot2 then
			local splashRadius = cfg.KickSplashRange or cfg.KickRange or 7.0
			local look2D = kickerRoot2.CFrame.LookVector * Vector3.new(1, 0, 1)
			if look2D.Magnitude > 0.01 then look2D = look2D.Unit end
			for enemyModel, otherBrain in pairs(_registry) do
				if enemyModel ~= self.model and not otherBrain.isDead then
					local eRoot = enemyModel:FindFirstChild("HumanoidRootPart")
					if eRoot then
						local toEnemy = (eRoot.Position - kickerRoot2.Position) * Vector3.new(1, 0, 1)
						local dist = toEnemy.Magnitude
						if dist <= splashRadius then
							local dot = (dist > 0.01) and look2D:Dot(toEnemy.Unit) or 1
							if dot > 0 then
								otherBrain:applySplashKick(player)
							end
						end
					end
				end
			end
		end
	end)
end
-- (Dec 23 2026) damage, ragdoll and flight on the contact frame; they used to come the moment [E] was pressed,
-- so it was already flying before the kick reached it
function EnemyBrain:_kickLands(player)
	local cfg = self.config
	local kc = player and player.Character
	local kr = kc and kc:FindFirstChild("HumanoidRootPart")
	local hitEffect = remotes:FindFirstChild("HitEffect")
	if kr and hitEffect then
		local c = MeleeFx.contact(kr, self.model, "kick")
		if c then hitEffect:FireAllClients(c) end
	end
	local damage = cfg.KickDamage or 35
	self.humanoid:TakeDamage(damage)
	local killedByKick = (self.humanoid.Health <= 0)
	if killedByKick then self._diedFromKick = true end
	if self._staggerFreeze then self._staggerFreeze:Destroy(); self._staggerFreeze = nil end
	local preLook do
		local lv = self.root.CFrame.LookVector
		local flat = Vector3.new(lv.X, 0, lv.Z)
		preLook = flat.Magnitude > 0.01 and flat.Unit or Vector3.new(0, 0, 1)
	end
	self:setState("Ragdoll")
	self.humanoid.AutoRotate = false
	self.humanoid.WalkSpeed = 0
	self.waypoints = nil; self.currentPath = nil
	self.nextRepathAt = os.clock() + 999
	self.humanoid:MoveTo(self.root.Position)
	self.animator:stopAll()
	enableKickRagdoll(self.model)
	local kickDir = Vector3.new(0, 0.35, 0)
	local kickerChar = player and player.Character
	local kickerRoot = kickerChar and kickerChar:FindFirstChild("HumanoidRootPart")
	if kickerRoot then
		local flat = (self.root.Position - kickerRoot.Position) * Vector3.new(1, 0, 1)
		if flat.Magnitude > 0.01 then kickDir = (flat.Unit + Vector3.new(0, 0.4, 0)).Unit end
	end
	local force = cfg.KickForce or 80
	local deathForce = cfg.KickDeathForce or 30
	task.defer(function()
		if not self.model.Parent then return end
		local vel = kickDir * (killedByKick and deathForce or (force * 2.2))
		ragdollPush(self.model, vel)
	end)
	local ragdollTime = cfg.KickRagdollTime or 2.2
	task.delay(ragdollTime, function()
		if self.isDead or not self.model.Parent then return end
		disableRagdoll(self.model)
		self.humanoid.PlatformStand = false
		local hrp = self.root
		ragdollStandUp(self.model, hrp, preLook)
		self.humanoid.AutoRotate = true
		self:setState("GettingUp")
		self._getUpToken = (self._getUpToken or 0) + 1
		local getUpToken = self._getUpToken
		self:hideKickPromptGui()
		local getUpTrack = self.animator:playAction("getUp")
		local getUpTime = 1.8
		if getUpTrack and getUpTrack.Length > 0.1 then getUpTime = getUpTrack.Length end
		task.delay(getUpTime, function()
			if self.isDead or not self.model.Parent then return end
			if self.state ~= "GettingUp" or self._getUpToken ~= getUpToken then return end
			self.humanoid.WalkSpeed = cfg.WalkSpeed
			self._staggerEndsAt = 0
			self.nextRepathAt = 0
			if not self.targetRoot then
				local _, root = getNearestAlivePlayer(self.root.Position)
				if root then
					local p = Players:GetPlayerFromCharacter(root.Parent)
					local dist = (root.Position - self.root.Position).Magnitude
					if dist <= cfg.SightRange then
						self.targetRoot = root; self.targetPlayer = p
						self.lastSeenAt = os.clock()
						self.lastKnownPosition = root.Position
					end
				end
			end
			self.nextAttackAt = os.clock() + (cfg.AttackCooldown or 2.2)
			self:setState(self.targetRoot and "Chase" or "Idle")
		end)
	end)
end
local Stance = require(script.Parent:WaitForChild("Stance"))
function EnemyBrain:canSee(root)
	if not root then return false end
	local cfg    = self.config
	local offset = root.Position - self.root.Position
	local dist   = offset.Magnitude
	local share = self.targetRoot ~= root and root.Parent and tonumber(root.Parent:GetAttribute("SeenShare")) or 1
	if self.targetRoot ~= root and root.Parent then share *= Stance.share(root.Parent, Stance.SEEN) end
	if share < 1 and workspace:GetServerTimeNow() - (tonumber(root.Parent:GetAttribute("ShotAt")) or 0) < 3 then share = 1 end
	if root.Parent and (tonumber(root.Parent:GetAttribute("SmokeUntil")) or 0) > workspace:GetServerTimeNow() then share = 0.15 end
	if dist > cfg.SightRange * share then return false end
	if dist < 0.1 then return true end
	local dot    = self.root.CFrame.LookVector:Dot(offset.Unit)
	local minDot = math.cos(math.rad((cfg.SightFovDegrees or 110) * 0.5))
	if dot < minDot then return false end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { self.model }
	local origin = self.root.Position + Vector3.new(0, 2.2, 0)
	local dest   = root.Position    + Vector3.new(0, 1.6, 0)
	local result = workspace:Raycast(origin, dest - origin, params)
	return result and result.Instance and result.Instance:IsDescendantOf(root.Parent)
end
function EnemyBrain:hearNoise()
	pruneNoise()
	for _, noise in ipairs(noiseEvents) do
		local d = (noise.position - self.root.Position).Magnitude
		if d <= math.min(noise.radius * (self._ears or 1), self.config.HearingRange or noise.radius) then
			return noise.position
		end
	end
	return nil
end
function EnemyBrain:updatePerception()
	if self.targetPlayer and ghosted(self.targetPlayer) then
		-- gone: it goes to where you were and looks around
		if self.targetRoot then self.lastKnownPosition = self.targetRoot.Position end
		self.targetRoot, self.targetPlayer = nil, nil
		self:_cancelPathTask()
		self.waypoints = nil
		if self.state == "Chase" or self.state == "Surround" or self.state == "Attack" then self:setState("Investigate") end
	end
	local root = getBestTarget(self, self.root.Position)
	-- Horde zombies (WWZ-style swarm) always know where the nearest survivor
	-- is and run them down; no sight check, no losing track.
	if root and self.model:GetAttribute("Horde") == true then
		self.targetRoot   = root
		self.targetPlayer = Players:GetPlayerFromCharacter(root.Parent)
		self.lastSeenAt   = os.clock()
		self.lastKnownPosition = root.Position
		return true
	end
	if root and self:canSee(root) then
		local fresh = self.targetRoot ~= root or os.clock() - (self.lastSeenAt or 0) > 4
		self.targetRoot   = root
		self.targetPlayer = Players:GetPlayerFromCharacter(root.Parent)
		self.lastSeenAt   = os.clock()
		self.lastKnownPosition = root.Position
		self.lastKnownVelocity = root.AssemblyLinearVelocity
		self._searchLeft, self._searchPauseUntil = nil, nil
		if fresh then alertPack(self, root) end
		return true
	end
	local heard = self:hearNoise()
	if heard then
		self.lastKnownPosition = heard
		self._searchLeft, self._searchPauseUntil = nil, nil
		self.patrolDestination = nil
		self:_cancelPathTask()
		self.waypoints = nil
		if self.state == "Idle" or self.state == "Patrol" then
			self:setState("Investigate")
		end
	end
	return false
end
-- a spot to sweep after reaching the last sighting: ahead along the way the target was
-- moving (if it was), otherwise anywhere around, 8-16 studs out, on the ground
function EnemyBrain:pickSearchSpot(center)
	do return Hunt.searchSpot(self, center) end
	local v = self.lastKnownVelocity
	local base = (v and Vector3.new(v.X, 0, v.Z).Magnitude > 2) and Vector3.new(v.X, 0, v.Z).Unit
		or CFrame.Angles(0, math.random() * math.pi * 2, 0).LookVector
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { self.model }
	for _ = 1, 4 do
		local dir = CFrame.Angles(0, math.rad(math.random(-70, 70)), 0):VectorToWorldSpace(base)
		local flat = center + dir * (8 + math.random() * 8)
		local ground = workspace:Raycast(flat + Vector3.new(0, 12, 0), Vector3.new(0, -40, 0), params)
		if ground then return Vector3.new(flat.X, ground.Position.Y, flat.Z) end
	end
	return center
end
-- where a chaser heads: a little ahead of a moving target, and with three or more on one
-- target the ones further back fan out to the sides instead of queueing behind the first.
-- Agile anomalies side-step out of a survivor's aim.
function EnemyBrain:chaseGoal(dist)
	local tr, cfg = self.targetRoot, self.config
	local tp = tr.Position
	local now = os.clock()
	if cfg.Agile and self.targetPlayer and dist > 10 and dist < 50 and now >= (self._nextDodgeAt or 0) then
		local toMe = self.root.Position - tp
		if toMe.Magnitude > 0.1 and tr.CFrame.LookVector:Dot(toMe.Unit) > 0.965 then
			self._nextDodgeAt = now + 1.4 + math.random() * 1.4
			local side = Vector3.new(-toMe.Z, 0, toMe.X).Unit * (math.random() < 0.5 and -1 or 1)
			local p = self.root.Position + side * (4 + math.random() * 2.5) - Vector3.new(toMe.X, 0, toMe.Z).Unit * 2
			if not NavHelper or NavHelper.hasDirectClearance(self.root.Position, p, self._agentRadius or 2.0, 2.5, self.model) then
				self._sidestepPos = p
				self._sidestepUntil = now + 0.45
			end
		end
	end
	self._slow = nil
	if dist < 7 or cfg.Crawler then return tp end
	local round = Hunt.flank(self, dist, tr)
	if round then return round end
	local goal = tp
	local v = tr.AssemblyLinearVelocity
	local flatV = Vector3.new(v.X, 0, v.Z)
	if flatV.Magnitude > 2 then
		goal = tp + flatV * math.clamp(dist / math.max(self.humanoid.WalkSpeed, 4), 0, 1.2) * 0.55
	end
	if not cfg.Shielded and cfg.CanBeKicked ~= false and dist > 9 and dist < 34 then
		local n, closer = 0, 0
		for _, b in pairs(_registry) do
			if b.targetRoot == tr and not b.isDead and b.root then
				n += 1
				if (b.root.Position - tp).Magnitude < dist then closer += 1 end
			end
		end
		if n >= 3 and closer >= 1 and self._role ~= "front" then
			local away = Vector3.new(self.root.Position.X - tp.X, 0, self.root.Position.Z - tp.Z)
			if away.Magnitude > 0.1 then
				self._flankSide = self._flankSide or (math.random() < 0.5 and -1 or 1)
				local ang = math.rad(self._flankSide * (40 + (closer % 3) * 22))
				goal = tp + CFrame.Angles(0, ang, 0):VectorToWorldSpace(away.Unit) * math.min(dist * 0.55, 11)
			end
		end
	end
	return goal
end
function EnemyBrain:makePath(dest)
	local path = PathfindingService:CreatePath({
		AgentRadius = self._agentRadius or 2,
		AgentHeight = self._agentHeight or 5.5,
		AgentCanJump = self._canJump ~= false,
		AgentCanClimb = false,
		WaypointSpacing = 4,
	})
	local ok = pcall(function() path:ComputeAsync(self.root.Position, dest) end)
	if not ok or path.Status ~= Enum.PathStatus.Success then return nil end
	return path:GetWaypoints()
end
function EnemyBrain:_cancelPathTask()
	self._pathToken = (self._pathToken or 0) + 1
	self._pathPending = false
	self._sidestepPos = nil
	self._sidestepUntil = 0
	if self._pathTask then
		task.cancel(self._pathTask)
		self._pathTask = nil
	end
end
function EnemyBrain:_startPathTask(waypoints, _finalDest)
	self.waypoints = waypoints
	if NavHelper then
		local _, idx = NavHelper.pickForwardWaypoint(waypoints, self.root.Position, 2.2)
		self.waypointIndex = idx
	else
		self.waypointIndex = math.min(2, #waypoints)
	end
end
function EnemyBrain:moveToward(dest, running)
	local cfg  = self.config
	local now  = os.clock()
	local pos  = self.root.Position
	local flatDiff = Vector3.new(dest.X - pos.X, 0, dest.Z - pos.Z)
	local dist = flatDiff.Magnitude
	self:leaveFootwork()
	self.humanoid.WalkSpeed = ((running and cfg.CanRun ~= false) and cfg.RunSpeed or cfg.WalkSpeed) * (self._limp or 1) * (self._pace or 1)

	if now < (self._sidestepUntil or 0) and self._sidestepPos then
		local sd = Vector3.new(self._sidestepPos.X - pos.X, 0, self._sidestepPos.Z - pos.Z).Magnitude
		if sd > 2.2 then
			self.humanoid:MoveTo(self._sidestepPos)
			return
		end
		self._sidestepUntil = 0
		self._sidestepPos = nil
	end

	if now - (self._stuckAt or 0) >= 0.85 then
		local moved = Vector3.new(pos.X - (self._stuckPos and self._stuckPos.X or pos.X), 0, pos.Z - (self._stuckPos and self._stuckPos.Z or pos.Z)).Magnitude
		self._stuckPos = pos
		self._stuckAt = now
		if not self._aimDest or (self._aimDest - dest).Magnitude > 4 then self._aimDest, self._best, self._noGain = dest, dist, 0
		elseif dist < self._best - 1.5 then self._best, self._noGain = dist, 0
		else
			self._noGain += 1
			if self._noGain >= 5 then
				self._noGain, self._best = 0, dist
				self._noDirectUntil, self.waypoints, self.nextRepathAt = now + 6, nil, 0
				if self.state == "Patrol" then
					self.patrolDestination, self.nextPatrolAt = nil, now + 2 + math.random() * 3
					self.humanoid:MoveTo(pos)
					return
				end
			end
		end
		if moved < 0.85 and dist > (cfg.AttackRange or 4.5) and self.humanoid.WalkSpeed > 1 then
			self._stuckCount = (self._stuckCount or 0) + 1
			local low = false
			if self._canJump and self._stuckCount <= 2 and dist > 0.5 then
				local q = RaycastParams.new()
				q.FilterType, q.FilterDescendantsInstances, q.RespectCanCollide = Enum.RaycastFilterType.Exclude, { workspace:FindFirstChild("Enemies") or self.model, self.model }, true
				local dir = flatDiff.Unit * 4
				low = workspace:Raycast(pos - Vector3.new(0, 2, 0), dir, q) ~= nil and workspace:Raycast(pos + Vector3.new(0, 2, 0), dir, q) == nil
			end
			if low then
				self.humanoid.Jump = true
			end
			if NavHelper then
				local side = NavHelper.pickSidestep(pos, dest, 4.5 + math.min(self._stuckCount, 3) * 1.2, self.model)
				self._sidestepPos = side
				self._sidestepUntil = now + 0.55
				self.waypoints = nil
				self.nextRepathAt = 0
				self.humanoid:MoveTo(side)
				return
			else
				self.waypoints = nil
				self.nextRepathAt = 0
			end
		else
			self._stuckCount = 0
		end
	end

	local directOk = dist <= (cfg.DirectMoveDistance or 18)
	if directOk and NavHelper then
		directOk = NavHelper.hasDirectClearance(pos, dest, self._agentRadius or 2.0, 2.5, self.model)
		self._clear = directOk and (self._clear or 0) + 1 or 0
		if (self.waypoints and self._clear < 3) or now < (self._noDirectUntil or 0) then directOk = false end
	end
	if directOk then
		if self.waypoints then
			self:_cancelPathTask()
			self.currentPath = nil
			self.waypoints = nil
			self._lastPathDest = nil
		end
		self.humanoid:MoveTo(dest)
		return
	end

	local repathInterval = dist < 28 and 0.95 or (dist < 65 and 1.55 or (cfg.RepathInterval or 2.2))
	local needsRepath = (not self.waypoints or self.waypointIndex > #self.waypoints) and now >= (self.nextRepathAt or 0)
	if not needsRepath and now >= (self.nextRepathAt or 0) then
		local last = self._lastPathDest
		if not last or (last - dest).Magnitude > 5.5 then
			needsRepath = true
		else
			self.nextRepathAt = now + repathInterval
		end
	end

	if needsRepath and not self._pathPending then
		if NavHelper then
			local token = (self._pathToken or 0) + 1
			self._pathToken = token
			self._pathPending = true
			self._lastPathDest = dest
			self.nextRepathAt = now + repathInterval
			local accepted = NavHelper.computeAsync(pos, dest, {
				agentRadius = self._agentRadius or 2.0,
				agentHeight = self._agentHeight or 5.5,
				canJump = self._canJump ~= false,
				exclude = self.model,
				allowPartial = true,
				perimeterRadius = 5.5,
			}, function(newWps, usedDest)
				self._pathPending = false
				if self.isDead or not self.model.Parent or self._pathToken ~= token then return end
				if newWps and #newWps >= 2 then
					self.waypoints = newWps
					self._lastPathDest = usedDest or dest
					local _, idx = NavHelper.pickForwardWaypoint(newWps, self.root.Position, 2.2)
					self.waypointIndex = idx
				else
					self.nextRepathAt = os.clock() + 0.7
				end
			end)
			if not accepted then
				self._pathPending = false
				self.nextRepathAt = now + 0.25
			end
		else
			self.nextRepathAt = now + repathInterval
			self._lastPathDest = dest
			local newWps = self:makePath(dest)
			if newWps and #newWps > 1 then
				self:_startPathTask(newWps, dest)
			end
		end
	end

	local wps = self.waypoints
	if wps and #wps >= 2 then
		local idx = self.waypointIndex or 2
		while idx <= #wps do
			local wp = wps[idx]
			local wd = Vector3.new(wp.Position.X - pos.X, 0, wp.Position.Z - pos.Z).Magnitude
			local wdy = math.abs(wp.Position.Y - pos.Y)
			if wd <= 3.1 and wdy < 4.5 then
				idx += 1
			else
				break
			end
		end
		self.waypointIndex = idx
		local curWp = wps[idx]
		if curWp then
			if curWp.Action == Enum.PathWaypointAction.Jump and self._canJump and now >= (self._jumpAt or 0) and Vector3.new(curWp.Position.X - pos.X, 0, curWp.Position.Z - pos.Z).Magnitude < 5 then
				self._jumpAt = now + 1.3
				self.humanoid.Jump = true
			end
			self.humanoid:MoveTo(curWp.Position)
			self._lastWp = curWp.Position
			return
		else
			self.waypoints, self._lastWp = nil, nil
			self.nextRepathAt = 0
			if dist > 6 then -- this is as near as it gets: stay, look for another way in a moment
				self._ends = self._endDest and (self._endDest - dest).Magnitude < 5 and (self._ends or 0) + 1 or 1
				self._endDest = dest
				if self._ends >= 2 then
					self._ends, self._waitUntil, self.nextRepathAt = 0, now + 1.5, now + 1.5
					if self.state == "Patrol" then self.patrolDestination = nil end
				end
			end
		end
	end
	if dist > 6 and now < (self._waitUntil or 0) then self.humanoid:MoveTo(self.root.Position) return end
	if self._pathPending and self._lastWp then self.humanoid:MoveTo(self._lastWp) return end

	self.humanoid:MoveTo(dest)
end
function EnemyBrain:getPatrolSettings()
	local cfg = self.config
	local enabled = cfg.PatrolEnabled ~= false
	local enabledAttr = self.model:GetAttribute("PatrolEnabled")
	if enabledAttr ~= nil then enabled = enabledAttr == true end
	local radius = tonumber(self.model:GetAttribute("PatrolRadius")) or cfg.PatrolRadius or 0
	if radius <= 0 then enabled = false end
	local minRadius = tonumber(self.model:GetAttribute("PatrolMinRadius")) or cfg.PatrolMinRadius or (radius * 0.45)
	minRadius = math.max(0, math.min(minRadius, radius))
	local pauseMin = tonumber(self.model:GetAttribute("PatrolPauseMin")) or cfg.PatrolPauseMin or 1
	local pauseMax = tonumber(self.model:GetAttribute("PatrolPauseMax")) or cfg.PatrolPauseMax or pauseMin
	if pauseMax < pauseMin then pauseMax = pauseMin end
	local reachDistance = tonumber(self.model:GetAttribute("PatrolReachDistance")) or cfg.PatrolReachDistance or 3.5
	return enabled, radius, minRadius, pauseMin, pauseMax, reachDistance
end
function EnemyBrain:scheduleNextPatrol(pauseMin, pauseMax)
	self.nextPatrolAt = os.clock() + pauseMin + math.random() * math.max(0, pauseMax - pauseMin)
end
function EnemyBrain:pickPatrolDestination(radius, minRadius)
	local origin = self.patrolOrigin or self.root.Position
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { self.model }
	for _ = 1, 3 do
		local angle = math.random() * math.pi * 2
		local distance = minRadius + math.random() * math.max(0, radius - minRadius)
		local flat = origin + Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
		local ground = workspace:Raycast(flat + Vector3.new(0, 30, 0), Vector3.new(0, -100, 0), params)
		if ground then
			return Vector3.new(flat.X, ground.Position.Y, flat.Z)
		end
	end
	return origin
end
function EnemyBrain:updatePatrol(now)
	local enabled, radius, minRadius, pauseMin, pauseMax, reachDistance = self:getPatrolSettings()
	if not enabled then
		self:setState("Idle")
		self.humanoid:MoveTo(self.root.Position)
		tickVoice(self, "Idle")
		return
	end
	if self.patrolDestination and (self.patrolDestination - self.root.Position).Magnitude <= reachDistance then
		self.patrolDestination = nil
		self:_cancelPathTask()
		self.waypoints = nil
		self.currentPath = nil
		self:scheduleNextPatrol(pauseMin, pauseMax)
		self:setState("Idle")
		self.humanoid:MoveTo(self.root.Position)
		return
	end
	if not self.patrolDestination then
		if now < (self.nextPatrolAt or 0) then
			self:setState("Idle")
			self.humanoid:MoveTo(self.root.Position)
			tickVoice(self, "Idle")
			return
		end
		self.patrolDestination = self:pickPatrolDestination(radius, minRadius)
		self.nextRepathAt = 0
	end
	self:setState("Patrol")
	self:moveToward(self.patrolDestination, false)
	tickVoice(self, "Idle")
end
-- (Dec 23 2026) footwork: it stops at arm's length instead of walking into you, keeps its face on you, circles and
-- gives a little ground between two blows, then steps in with the next one
function EnemyBrain:keepDistance()
	if not self._keep then
		local wide = self.root.Size.X / 2 -- 1 for an ordinary body
		self._keep = math.clamp(self.config.KeepDistance or (1.35 + 1.75 * wide), 2.6, math.max(2.7, (self.config.AttackRange or 5) - 1.3))
	end
	return self._keep
end
local function flatOf(v) return Vector3.new(v.X, 0, v.Z) end
-- (an AlignOrientation, not root.CFrame: writing the CFrame every tick stops the Humanoid from walking)
function EnemyBrain:faceTarget()
	local tr = self.targetRoot
	if not tr then return end
	local to = flatOf(tr.Position - self.root.Position)
	if to.Magnitude < 0.2 then return end
	local a = self._face
	if not a or not a.Parent then
		local att = Instance.new("Attachment")
		att.Name = "FaceAtt"
		att.Parent = self.root
		a = Instance.new("AlignOrientation")
		a.Name = "FaceTarget"
		a.Mode = Enum.OrientationAlignmentMode.OneAttachment
		a.Attachment0 = att
		a.MaxTorque = 200000
		a.Responsiveness = 22
		a.Parent = self.root
		self._face = a
	end
	a.CFrame = CFrame.lookAt(Vector3.zero, to)
	a.Enabled = true
	self._fw = true
	self.humanoid.AutoRotate = false
end
function EnemyBrain:leaveFootwork(keepStill)
	if self._face then self._face.Enabled = false end
	if self._fw then
		self._fw = nil
		if not keepStill then self.humanoid.AutoRotate = true end
	end
end
function EnemyBrain:footwork(now)
	local tr = self.targetRoot
	local away = flatOf(self.root.Position - tr.Position)
	if away.Magnitude < 0.05 then away = -flatOf(tr.CFrame.LookVector) end
	if away.Magnitude < 0.05 then return end
	away = away.Unit
	if now >= (self._footAt or 0) then
		self._footAt = now + 0.55 + math.random() * 0.9
		self._footTurn = (math.random() - 0.5) * math.rad(70)
		self._footOut = (math.random() < 0.4 and self.nextAttackAt - now > 0.7) and 1.2 or 0
	end
	local want = tr.Position + CFrame.Angles(0, self._footTurn, 0):VectorToWorldSpace(away) * (self:keepDistance() + self._footOut)
	local step = flatOf(want - self.root.Position)
	if step.Magnitude > 0.35 then
		self.humanoid.WalkSpeed = math.clamp(step.Magnitude * 3.4, 3, (self.config.WalkSpeed or 6) * 1.25) * (self._limp or 1)
		self.humanoid:MoveTo(self.root.Position + step.Unit * 5) -- (a MoveTo closer than a stud counts as "already there")
	else
		self.humanoid:MoveTo(self.root.Position)
	end
	self:faceTarget()
end
-- the step that carries the blow: as long as the wind-up, no longer than it needs
function EnemyBrain:stepIn(seconds)
	local tr = self.targetRoot
	local to = flatOf(tr.Position - self.root.Position)
	local gap = to.Magnitude - self:keepDistance() * 0.95
	self:faceTarget()
	if math.abs(gap) > 0.3 and to.Magnitude > 0.1 then -- a step in, or half a step back when it is already on top of you
		local dir = gap > 0 and 1 or -1
		self.humanoid.WalkSpeed = math.clamp(math.abs(gap) / math.max(seconds * 0.8, 0.15), 4, 20)
		self.humanoid:MoveTo(self.root.Position + to.Unit * (gap + 4 * dir))
		local id = os.clock()
		self._stepping = id
		local stop = id + math.min(seconds, math.abs(gap) / self.humanoid.WalkSpeed + 0.15)
		task.spawn(function() -- watched every frame: the brain's own tick is too slow and it walked into you
			while self._stepping == id and not self.isDead and self.state == "Attack" and os.clock() < stop
				and tr.Parent and (flatOf(tr.Position - self.root.Position).Magnitude - self:keepDistance() * 0.95) * dir > 0.05 do
				RunService.Heartbeat:Wait()
			end
			if self._stepping == id then
				self._stepping = nil
				if self.state == "Attack" and not self.isDead then self.humanoid:MoveTo(self.root.Position) end
			end
		end)
	else
		self.humanoid:MoveTo(self.root.Position)
	end
	self._trackUntil = os.clock() + seconds * 0.6 -- it follows you until then; a late sidestep beats it
end
function EnemyBrain:reaches(root)
	local to = flatOf(root.Position - self.root.Position)
	local d = (root.Position - self.root.Position).Magnitude
	if d > math.min((self.config.AttackRange or 5) + 1, self:keepDistance() + 2.1) then return false end
	return to.Magnitude < 1.6 or to.Unit:Dot(flatOf(self.root.CFrame.LookVector).Unit) > 0.35
end

-- shot in the leg it limps, then goes down on a knee (kick it); shot in the arm the blow is lost and hits weaker
function EnemyBrain:limbHit(dmg, now)
	local at = self.model:GetAttribute("LastHitStamp")
	if type(at) ~= "number" or now - at > 0.2 then return false end
	local zone = self.model:GetAttribute("LastHitZone")
	local part = tonumber(self.model:GetAttribute("LastHitShare")) or dmg / math.max(self.humanoid.MaxHealth, 1) -- (BodyHealth: 0.3 = the limb is done)
	self.model:SetAttribute("LastHitShare", nil)
	if zone == "leg" then
		local was = self._legHurt or 0
		self._legHurt = was + part
		if self._legHurt >= 0.3 then self._limp = 0.5 elseif self._legHurt >= 0.12 then self._limp = 0.74 end
		if was < 0.3 and self._legHurt >= 0.3 and self.config.CanBeKicked ~= false and not self.config.Crawler and self.state ~= "Ragdoll" and self.state ~= "GettingUp" and self.state ~= "Held" then
			self:enterStagger()
			return true
		end
	elseif zone == "arm" then
		self._armHurt = (self._armHurt or 0) + part
		if self._armHurt >= 0.25 then self._weakArm = 0.7 end
		if self.isAttacking and part >= 0.06 and self.config.CanBeKicked ~= false and math.random() < 0.5 then
			self:_cancelAttackAction(false)
			EnemyDirector.releaseAttack(self.model)
			self.nextAttackAt = now + 0.9
			self:setState(self.targetRoot and "Chase" or "Idle")
		end
	end
	return false
end

-- a limb is done (BodyHealth): a leg and it drags itself, an arm and the arm is gone
if game:GetService("RunService"):IsServer() then
	_G.TLN_LimbBroke = function(model, key)
		local b = EnemyBrain.getByModel(model)
		if not b or b.isDead then return end
		if key:sub(1, 3) == "Leg" then
			b._limp = b._legGone and 0.36 or 0.5
			b._legGone = true
			if (b._legHurt or 0) < 0.3 and b.config.CanBeKicked ~= false and not b.config.Crawler and b.state ~= "Ragdoll" and b.state ~= "GettingUp" and b.state ~= "Held" then b:enterStagger() end
			b._legHurt = 1
		else
			b._armHurt, b._noGrab = 1, true
			b._weakArm = b._armGone and 0.4 or 0.65
			b._armGone = true
			if b.isAttacking then
				pcall(function() b:_cancelAttackAction(false) EnemyDirector.releaseAttack(b.model) end)
				b.nextAttackAt = os.clock() + 1
				b:setState(b.targetRoot and "Chase" or "Idle")
			end
			require(script.Parent:WaitForChild("BodyHealth")).dropArm(model, key)
		end
	end
end

function EnemyBrain:tryAttack()
	if self.isAttacking or self.isGrabbing then return end
	if self.state == "Stagger" or self.state == "Ragdoll" or self.state == "GettingUp" or self.state == "Dead" then return end
	local cfg = self.config
	if os.clock() < self.nextAttackAt then return end
	if not self.targetRoot then return end
	if (self.targetRoot.Position - self.root.Position).Magnitude > cfg.AttackRange then return end
	if self:tryGrab() then return end
	if not EnemyDirector.requestAttack(self.model) then
		if self.state ~= "Surround" then
			self:setState("Surround")
		end
		return
	end
	self.isAttacking = true
	self:setState("Attack")
	local mv = Moves.swing(self)
	self:stepIn(mv.w + mv.hold)
	Moves.play(self, self.animator:playAction("attack"), mv)
	local myToken = self._attackToken
	if self.targetPlayer and _G.OpenParryWindow then
		local capturedSelf = self
		capturedSelf._parriedAttack = false
		task.delay(0.055 + mv.hold, function()
			if capturedSelf.isDead then return end
			if capturedSelf._attackToken ~= myToken then return end
			if not capturedSelf.isAttacking then return end
			if _grabbedPlayers[capturedSelf.targetPlayer] then return end
			capturedSelf._parryCloseAttack = _G.OpenParryWindow(capturedSelf.targetPlayer, function()
				capturedSelf._parriedAttack = true
				capturedSelf._parryCloseAttack = nil
				capturedSelf.isAttacking = false
				if not capturedSelf.isDead and capturedSelf.model.Parent then
					capturedSelf:enterStagger()
				end
			end, capturedSelf.model)
		end)
	end
	task.delay(mv.w + mv.hold, function()
		if self._attackToken ~= myToken then
			EnemyDirector.releaseAttack(self.model)
			return
		end
		if self.isDead or not self.isAttacking then
			EnemyDirector.releaseAttack(self.model)
			return
		end
		if self._parriedAttack then
			self._parriedAttack = false
			return
		end
		if self._parryCloseAttack then
			self._parryCloseAttack()
			self._parryCloseAttack = nil
		end
		local targetHum = self.targetRoot and self.targetRoot.Parent
			and self.targetRoot.Parent:FindFirstChildOfClass("Humanoid")
		if targetHum and targetHum.Health > 0 and targetHum.Parent:GetAttribute("HeatInvuln") ~= true
			and self:reaches(self.targetRoot) then
			local _ad = cfg.AttackDamage * mv.d * (self._weakArm or 1) * (tonumber(targetHum.Parent:GetAttribute("DDA_DamageScale")) or 1)
			if targetHum.Parent and targetHum.Parent:GetAttribute("InVehicle") then _ad *= 1 - 0.25 * math.clamp(tonumber(workspace:GetAttribute("HMV_ArmorTier")) or 0, 0, 3) end
			targetHum:TakeDamage(_ad) -- AdaptiveDifficulty
			Moves.landed(self, targetHum)
			if cfg.AttackSounds then
				playSound(self.root, cfg.AttackSounds.hit or cfg.AttackSounds.bite, 0.9, 0.90, 1.10)
			end
			if self.root then _fireDmgDir(targetHum.Parent, self.root.Position, _ad, "melee") end
		end
	end)
	task.delay(mv.w + mv.hold + mv.r, function()
		if self._attackToken ~= myToken then return end
		self.isAttacking = false
		self.nextAttackAt = os.clock() + Moves.rest(self, cfg.AttackCooldown)
		EnemyDirector.releaseAttack(self.model)
		if not self.isDead then
			local s = self.state
			if s == "Attack" or s == "Surround" then
				self:setState(self.targetRoot and "Chase" or "Idle")
				Moves.after(self)
			end
		end
	end)
end
function EnemyBrain:onHealthChanged(health)
	if self.isDead then return end
	local dmg = self.lastHealth - health
	if dmg <= 0 then self.lastHealth = health; return end
	self.lastHealth = health
	if health <= 0 then
		if self.state == "Stagger" and not self._diedFromKick then
			self._diedFromKick = true
			if self._staggerFreeze then self._staggerFreeze:Destroy(); self._staggerFreeze = nil end
			if self._kickConn then self._kickConn:Disconnect(); self._kickConn = nil end
			self:hideKickPromptGui()
			for _, track in pairs(self.animator.tracks) do if track.IsPlaying then track:Stop(0) end end
			enableKickRagdoll(self.model)
			task.defer(function()
				if not self.model.Parent then return end
				local dx = tonumber(self.model:GetAttribute("LastHitDirX")) or 0
				local dy = tonumber(self.model:GetAttribute("LastHitDirY")) or 0
				local dz = tonumber(self.model:GetAttribute("LastHitDirZ")) or 0
				local shotDir = Vector3.new(dx, dy, dz)
				if shotDir.Magnitude > 0.01 then
					local impulseDir = Vector3.new(shotDir.X, 0.3, shotDir.Z).Unit
					local force = tonumber(self.model:GetAttribute("LastShotRagdollForce")) or self.config.DeathShotImpulse or 18
					ragdollPush(self.model, impulseDir * force, ragdollHitLimb(self.model))
				end
			end)
		end
		return
	end
	if self.isGrabbing then
		self:releaseGrab(true)
		return
	end
	local cfg = self.config
	local now = os.clock()
	self._lastHitAt = now
	if self:limbHit(dmg, now) then return end
	-- (Dec 21 2026) shot by a survivor it can't see: turn on them
	local uid = self.model:GetAttribute("LastHitBy")
	if type(uid) == "number" and (not self.targetRoot or now - (self.lastSeenAt or 0) > 1.5) then
		local p = Players:GetPlayerByUserId(uid)
		local r = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if r and (ghosted(p) or self.model:GetAttribute("LastHitSilent") == true) then
			-- hit by something it never heard: it knows the direction, not who or where
			local d = Vector3.new(tonumber(self.model:GetAttribute("LastHitDirX")) or 0, 0, tonumber(self.model:GetAttribute("LastHitDirZ")) or 0)
			if d.Magnitude > 0.1 and not self.targetRoot then
				self.lastKnownPosition = self.root.Position - d.Unit * math.min(26, (r.Position - self.root.Position).Magnitude)
				if self.state == "Idle" or self.state == "Patrol" then self:setState("Investigate") end
			end
		elseif r and (r.Position - self.root.Position).Magnitude < 120 then
			self.targetRoot, self.targetPlayer = r, p
			self.lastSeenAt = now
			self.lastKnownPosition = r.Position
			if self.state == "Idle" or self.state == "Patrol" or self.state == "Investigate" then self:setState("Chase") end
		end
	end
	-- a shield bearer turns its shield to whoever is shooting its flank
	if cfg.Shielded then
		local dir = Vector3.new(tonumber(self.model:GetAttribute("LastHitDirX")) or 0, 0, tonumber(self.model:GetAttribute("LastHitDirZ")) or 0)
		if dir.Magnitude > 0.1 then
			self.root.CFrame = CFrame.lookAt(self.root.Position, self.root.Position - dir.Unit)
		end
	end
	if self.state == "Stagger" or self.state == "Ragdoll" or self.state == "GettingUp" then return end
	self.humanoid.WalkSpeed = cfg.HitStunSpeed or 3.0
	task.delay(cfg.HitStunTime or 0.18, function()
		if not self.isDead and self.state ~= "Stagger" and self.state ~= "Ragdoll" then
			self.humanoid.WalkSpeed = ((self.state == "Chase") and cfg.RunSpeed or cfg.WalkSpeed) * (self._limp or 1)
		end
	end)
	self.animator:playHit()
	local isCritical = self.model:GetAttribute("LastHitIsCritical") == true
	if isCritical and self.config.CanBeKicked ~= false then
		self.model:SetAttribute("LastHitIsCritical", false)
		self:enterStagger()
	end
end
function EnemyBrain:die()
	if self.isDead then return end
	self.isDead = true
	self:_cancelPathTask()
	_registry[self.model] = nil
	self:hideKickPromptGui()
	if self._kickConn then self._kickConn:Disconnect(); self._kickConn = nil end
	if self._staggerFreeze then self._staggerFreeze:Destroy(); self._staggerFreeze = nil end
	if self._grabCharConn then self._grabCharConn:Disconnect(); self._grabCharConn = nil end
	if self.isGrabbing then self:releaseGrab(true) end
	_thralls[self] = nil
	if self._heldWeld or self.state == "Held" then self:endHeld() end
	EnemyDirector.releaseAttack(self.model)
	if self.ability and self.ability.onDeath then pcall(self.ability.onDeath, self.ability) end
	self:setState("Dead")
	self.humanoid.WalkSpeed = 0
	self.humanoid:MoveTo(self.root.Position)
	self.animator:stopAll()
	if not self._diedFromKick then
		enableKickRagdoll(self.model)
		task.defer(function()
			if not self.model.Parent then return end
			local dx = tonumber(self.model:GetAttribute("LastHitDirX")) or 0
			local dy = tonumber(self.model:GetAttribute("LastHitDirY")) or 0
			local dz = tonumber(self.model:GetAttribute("LastHitDirZ")) or 0
			local shotDir = Vector3.new(dx, dy, dz)
			if shotDir.Magnitude > 0.01 then
				local impulseDir = Vector3.new(shotDir.X, 0.3, shotDir.Z).Unit
				local force = tonumber(self.model:GetAttribute("LastShotRagdollForce")) or self.config.DeathShotImpulse or 18
				ragdollPush(self.model, impulseDir * force, ragdollHitLimb(self.model))
			end
		end)
	end
	local deathPos = self.root and self.root.Position or Vector3.new(0, 0, 0)
	if self.config and self.config.LootTable then
		local drops = EnemyConfig.rollLoot(self.enemyType)
		if #drops > 0 then
			local drop = drops[math.random(1, #drops)]
			task.delay(0.2, function()
				local itemsFolder = workspace:FindFirstChild("Items")
				if not itemsFolder then
					itemsFolder = Instance.new("Folder")
					itemsFolder.Name = "Items"
					itemsFolder.Parent = workspace
				end
				local templates = game:GetService("ServerStorage"):FindFirstChild("ItemTemplates")
				local template = templates and templates:FindFirstChild(drop.itemId)
				local model = template and template:Clone() or Instance.new("Model")
				model.Name = drop.itemId
				local qtyVal = model:FindFirstChild("Quantity")
				if not qtyVal then
					qtyVal = Instance.new("IntValue")
					qtyVal.Name = "Quantity"
					qtyVal.Parent = model
				end
				qtyVal.Value = drop.quantity
				local spawnPos = deathPos + Vector3.new(0, 0.6, 0)
				for _, part in ipairs(model:GetDescendants()) do
					if part:IsA("BasePart") then
						part.Anchored = true
						part.AssemblyLinearVelocity  = Vector3.new(0,0,0)
						part.AssemblyAngularVelocity = Vector3.new(0,0,0)
						part.CFrame = CFrame.new(spawnPos)
					end
				end
				model.Parent = itemsFolder
				local rootPart = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
				if rootPart then
					-- RE-style item shimmer: a few tiny sparkles on the item itself, no light
					-- and no beam (InteractMarkers draws the hollow ring when you're near)
					local att = Instance.new("Attachment")
					att.Name = "Shimmer"
					att.Position = Vector3.new(0, 0.25, 0)
					att.Parent = rootPart
					local sp = Instance.new("ParticleEmitter")
					sp.Name = "Shimmer"
					sp.Texture = "rbxasset://textures/particles/sparkles_main.dds"
					sp.Color = ColorSequence.new(Color3.fromRGB(255, 236, 190))
					sp.LightEmission = 0.6
					sp.LightInfluence = 0.2
					sp.Rate = 1.2
					sp.Lifetime = NumberRange.new(0.5, 0.8)
					sp.Speed = NumberRange.new(0, 0)
					sp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.4, 0.28), NumberSequenceKeypoint.new(1, 0) })
					sp.Transparency = NumberSequence.new(0.15)
					sp.Rotation = NumberRange.new(0, 360)
					sp.SpreadAngle = Vector2.new(180, 180)
					sp.Shape = Enum.ParticleEmitterShape.Box
					sp.Parent = att
				end
				task.defer(function()
					if not model.Parent then return end
					for _, part in ipairs(model:GetDescendants()) do
						if part:IsA("BasePart") and part.Name ~= "_beamTop" then
							part.Anchored = false
						end
					end
				end)
			end)
		end
	end
	-- the body stays where it fell: in the ward HarvestService lets survivors
	-- draw Kegare out of it (it sets workspace.CorpseTime, freezes settled
	-- bodies and clears them early when drained or when there are too many)
	self.model:SetAttribute("DiedAt", workspace:GetServerTimeNow())
	game:GetService("CollectionService"):AddTag(self.model, "Corpse")
	task.delay(tonumber(workspace:GetAttribute("CorpseTime")) or 4, function()
		if self.model.Parent then self.model:Destroy() end
	end)
end
function EnemyBrain:updateAnimation()
	if self.state == "Grab" then return end
	local vel        = self.root.AssemblyLinearVelocity
	local horizontal = Vector3.new(vel.X, 0, vel.Z)
	local running    = self.state == "Chase" and self.config.CanRun ~= false
	self.animator:updateDirectional(
		self.root, horizontal, running,
		self.humanoid.WalkSpeed, self.config.WalkSpeed, self.config.RunSpeed
	)
end
-- HYAKKI (Dec 22 2026, the ??? spell - ServerScriptService.SpellUnknown). An anomaly under a command ofuda carries
-- ThrallUntil (server time), ThrallOwner (userId), ThrallHome, and while it has an order ThrallGoal / ThrallGoalUntil.
-- It hunts the other anomalies around its goal (or the standard), they go for it, and the Director's attack slots
-- don't apply: those pace the survivors.
function EnemyBrain:beginThrall()
	self._thrall = true
	_thralls[self] = true
	if self.isGrabbing then self:releaseGrab(true) end
	self:_cancelAttackAction(false)
	self:_cancelPathTask()
	self.waypoints, self.currentPath, self.patrolDestination = nil, nil, nil
	self.targetRoot, self.targetPlayer, self.lastKnownPosition = nil, nil, nil
	self._thrallTarget, self._thrallPick = nil, 0
	self._thrallSlot = math.random() * math.pi * 2
	for _, b in pairs(_registry) do -- nobody hunts for it any more
		if b ~= self and b._thrallTarget == self then b._thrallTarget = nil end
	end
end
function EnemyBrain:endThrall()
	self._thrall, self._thrallTarget = nil, nil
	_thralls[self] = nil
	if self.isDead then return end
	self:_cancelAttackAction(false)
	self:_cancelPathTask()
	self.waypoints, self.currentPath = nil, nil
	self.targetRoot, self.targetPlayer = nil, nil
	self.nextRepathAt = 0
	self:setState("Idle")
end
function EnemyBrain:thrallAttack(t)
	local pos = self.root.Position
	self.humanoid:MoveTo(pos)
	if self.isAttacking or os.clock() < self.nextAttackAt then return end
	local cfg = self.config
	self.isAttacking = true
	self:setState("Attack")
	local tp = t.root.Position
	if Vector3.new(tp.X - pos.X, 0, tp.Z - pos.Z).Magnitude > 0.2 then self.root.CFrame = CFrame.lookAt(pos, Vector3.new(tp.X, pos.Y, tp.Z)) end
	self.animator:playAction("attack")
	local tok = self._attackToken
	task.delay(cfg.AttackWindup or 0.4, function()
		if self._attackToken ~= tok or self.isDead or t.isDead or not t.model.Parent then return end
		local off = t.root.Position - self.root.Position
		if off.Magnitude > (cfg.AttackRange or 5) + 2.2 then return end
		local dmg = math.max(40, (cfg.AttackDamage or 15) * 3)
		if cfg.AttackSounds then playSound(self.root, cfg.AttackSounds.hit or cfg.AttackSounds.bite, 0.9, 0.90, 1.10) end
		local owner = self.model:GetAttribute("ThrallOwner")
		if t.model:GetAttribute("PvPBot") == true and _G.TLN_PvPDamage then -- combat simulation
			local p = owner and Players:GetPlayerByUserId(owner)
			if p then _G.TLN_PvPDamage(p, t.model, dmg, "Onmyo Spell", self.root.Position, false, "spell") end
			return
		end
		t.targetRoot, t.targetPlayer, t.lastSeenAt = self.root, nil, os.clock() -- it turns on what hit it, not on the caster
		if owner then t.model:SetAttribute("LastHitBy", owner) end
		local d = Vector3.new(off.X, 0, off.Z)
		d = d.Magnitude > 0.05 and d.Unit or Vector3.zAxis
		t.model:SetAttribute("LastHitDirX", d.X)
		t.model:SetAttribute("LastHitDirY", 0.15)
		t.model:SetAttribute("LastHitDirZ", d.Z)
		t.model:SetAttribute("LastShotRagdollForce", 22)
		t.model:SetAttribute("LastHitZone", "Torso")
		t.humanoid:TakeDamage(dmg)
	end)
	task.delay((cfg.AttackWindup or 0.4) + (cfg.AttackRecovery or 0.5), function()
		if self._attackToken ~= tok then return end
		self.isAttacking = false
		self.nextAttackAt = os.clock() + (cfg.AttackCooldown or 1.4) * 0.6
		if not self.isDead and self.state == "Attack" then self:setState("Chase") end
	end)
end
function EnemyBrain:thrallUpdate()
	local now = os.clock()
	local pos = self.root.Position
	local goal = self.model:GetAttribute("ThrallGoal")
	if (self.model:GetAttribute("ThrallGoalUntil") or 0) < workspace:GetServerTimeNow() then goal = nil end
	local anchor = goal or self.model:GetAttribute("ThrallHome") or pos
	local t = self._thrallTarget
	if t and t.human and t.humanoid.Health <= 0 then t = nil end
	if not t or t.isDead or t._thrall or not t.model.Parent or now >= (self._thrallPick or 0) then
		self._thrallPick = now + 0.4
		local best, bestD
		for _, b in pairs(_registry) do
			if b ~= self and not b.isDead and not b._thrall and b.root and b.model.Parent and b.humanoid.Health > 0 and not b.model:GetAttribute("Spar") then
				local bp = b.root.Position
				local d = (bp - pos).Magnitude
				if (d < 12 or (bp - anchor).Magnitude < (goal and 28 or 50)) and math.abs(bp.Y - pos.Y) < 14 then
					for o in pairs(_thralls) do if o ~= self and o._thrallTarget == b then d += 5 end end -- spread out
					if d < (bestD or 95) then best, bestD = b, d end
				end
			end
		end
		for _, m in ipairs(self.model.Parent and self.model.Parent:GetChildren() or {}) do -- human squads (always R15) have no brain here
			if m:GetAttribute("PvPBot") == true then
				local h = m:FindFirstChildOfClass("Humanoid")
				local r = h and h.Health > 0 and h.RigType == Enum.HumanoidRigType.R15 and m:FindFirstChild("HumanoidRootPart")
				if r then
					local d = (r.Position - pos).Magnitude
					if (d < 12 or (r.Position - anchor).Magnitude < (goal and 28 or 50)) and math.abs(r.Position.Y - pos.Y) < 14 and d < (bestD or 95) then
						best, bestD = { model = m, root = r, humanoid = h, human = true }, d
					end
				end
			end
		end
		t = best
		self._thrallTarget = t
	end
	if t then
		self:setState("Chase")
		if (t.root.Position - pos).Magnitude <= (self.config.AttackRange or 5) + 0.6 then
			self:thrallAttack(t)
		else
			self:moveToward(t.root.Position, true)
		end
	else
		local a = self._thrallSlot or 0
		local spot = anchor + Vector3.new(math.cos(a) * 6.5, 0, math.sin(a) * 6.5)
		if Vector3.new(spot.X - pos.X, 0, spot.Z - pos.Z).Magnitude > 3.6 then
			self:setState("Chase")
			self:moveToward(Vector3.new(spot.X, pos.Y, spot.Z), true)
		else
			self:setState("Idle")
			self.humanoid:MoveTo(pos)
		end
	end
	self:updateAnimation()
end
function EnemyBrain:update(dt)
	if self.isDead or self.humanoid.Health <= 0 then return end
	if not self._thrall and isThrall(self.model) then self:beginThrall() end
	if not self._thrall and Hunt.update(self, os.clock()) then return end
	if not self._thrall and Moves.update(self, os.clock()) then return end
	self._updateCounter = (self._updateCounter or 0) + 1
	local isCriticalState = self.state == "Grab" or self.state == "Attack" or self.state == "Stagger" or self.state == "Ragdoll" or self.state == "GettingUp" or self.state == "Held"
	if not isCriticalState and self._updateCounter % 2 == 0 then
		self:updateAnimation()
		return
	end
	if self.state == "Grab" then
		local char = self.grabTarget and self.grabTarget.Character
		local playerHum = char and char:FindFirstChildOfClass("Humanoid")
		if not playerHum or playerHum.Health <= 0 then
			self:releaseGrab(false)
		end
		return
	end
	if self.state == "Held" then
		-- carried by a player (melee grab): let go if they die, leave or hold on too long
		local holder = self._heldBy
		local hc = holder and holder.Character
		local hh = hc and hc:FindFirstChildOfClass("Humanoid")
		if not hh or hh.Health <= 0 or not (self._heldWeld and self._heldWeld.Parent) or os.clock() - (self._heldAt or 0) > 8
			or hc:GetAttribute("IsGrabbed") == true or holder:GetAttribute("IsGrabbed") == true or hc:GetAttribute("Downed") == true then
			self:dropHeld()
		end
		return
	end
	if self.state == "Attack" or self.state == "Stagger" or self.state == "Ragdoll" or self.state == "GettingUp" then
		if self.state == "Attack" and self.isAttacking and os.clock() < (self._trackUntil or 0) then self:faceTarget() end
		if self.state == "Stagger" then
			self.humanoid.WalkSpeed = 0
			self.humanoid:MoveTo(self.root.Position)
			if os.clock() >= self._staggerEndsAt then
				self:leaveStagger()
			end
		end
		self:updateAnimation()
		return
	end
	-- Pinned by a spell (SpellService: Ibara thorns): rooted in place until the server time in
	-- the PinnedUntil attribute, but still claws at anyone who comes within reach
	local pinnedUntil = self.model:GetAttribute("PinnedUntil")
	if pinnedUntil and workspace:GetServerTimeNow() < pinnedUntil then
		if not self._pinned then
			self._pinned = true
			self:_cancelPathTask()
			self.waypoints, self.currentPath = nil, nil
		end
		self.humanoid.WalkSpeed = 0
		self.humanoid:MoveTo(self.root.Position)
		if not self._thrall and self:updatePerception() and self.targetRoot and (self.targetRoot.Position - self.root.Position).Magnitude <= self.config.AttackRange then
			self:tryAttack()
		end
		self:updateAnimation()
		return
	elseif self._pinned then
		self._pinned = false
		self.nextRepathAt = 0
	end
	-- under a command ofuda: fights for whoever wrote it
	if self._thrall then
		if isThrall(self.model) then self:thrallUpdate() return end
		self:endThrall()
	end
	-- Lured by a Kodama (SpellService): walk to LurePos and claw at the spirit until LureUntil,
	-- unless a survivor is close enough to hit
	local lureUntil = self.model:GetAttribute("LureUntil")
	if lureUntil and workspace:GetServerTimeNow() < lureUntil then
		local lp = self.model:GetAttribute("LurePos")
		if typeof(lp) == "Vector3" then
			if self:updatePerception() and self.targetRoot and (self.targetRoot.Position - self.root.Position).Magnitude <= self.config.AttackRange then
				self:tryAttack()
				self:updateAnimation()
				return
			end
			local flatD = Vector3.new(lp.X - self.root.Position.X, 0, lp.Z - self.root.Position.Z)
			if flatD.Magnitude > 3.6 then
				self:moveToward(Vector3.new(lp.X, self.root.Position.Y, lp.Z), true)
			else
				self.humanoid:MoveTo(self.root.Position)
				self.root.CFrame = CFrame.lookAt(self.root.Position, Vector3.new(lp.X, self.root.Position.Y, lp.Z))
				if os.clock() >= (self._lureSwingAt or 0) then
					self._lureSwingAt = os.clock() + 1.3 + math.random() * 0.5
					pcall(function() self.animator:playAction("attack") end)
				end
			end
			self:updateAnimation()
			return
		end
	end
	local hasSight = self:updatePerception()
	local now = os.clock()
	if self.ability then
		local ok, busy = pcall(self.ability.update, self.ability, hasSight, now)
		if ok and busy then
			self:updateAnimation()
			return
		elseif not ok then
			warn("[EnemyBrain] ability update: " .. tostring(busy))
		end
	end
	if hasSight and Moves.wantStalk(self, now) then self:updateAnimation() return end
	if hasSight then
		if self.patrolDestination then
			self.patrolDestination = nil
			self:_cancelPathTask()
			self.waypoints = nil
			self.currentPath = nil
		end
		self:setState("Chase")
	elseif self.targetRoot and now - self.lastSeenAt > self.config.LoseSightTime then
		self.targetRoot   = nil
		self.targetPlayer = nil
		self:setState(self.lastKnownPosition and "Investigate" or "Idle")
	end
	if self.state == "Chase" and self.targetRoot then
		local dist = (self.targetRoot.Position - self.root.Position).Magnitude
		if dist <= self.config.AttackRange then
			tickVoice(self, "Combat")
			self:tryAttack()
			if self.state == "Chase" and not self.isAttacking and not self.isGrabbing and self.targetRoot then self:footwork(now) end
		else
			tickVoice(self, "Combat")
			local goal = self:chaseGoal(dist)
			self:moveToward(goal, self._slow ~= true)
		end
	elseif self.state == "Surround" and self.targetRoot then
		local distToPlayer = (self.targetRoot.Position - self.root.Position).Magnitude
		local shouldMove = true
		if distToPlayer <= self.config.AttackRange then
			self:tryAttack()
			if self.state ~= "Surround" then shouldMove = false end
		end
		if shouldMove then
			local surroundPos = EnemyDirector.getSurroundPosition(self.model, self.targetRoot)
			self:moveToward(surroundPos or self.targetRoot.Position, false)
		end
	elseif self.state == "Investigate" and self.lastKnownPosition then
		self.patrolDestination = nil
		if (self.lastKnownPosition - self.root.Position).Magnitude < 4 then
			-- (Dec 21 2026) at the last sighting: stop, look around, then sweep a few spots nearby
			local n2 = os.clock()
			if self._searchLeft == nil then self._searchLeft = self.config.SearchSpots or 6 end
			if not self._searchPauseUntil then self._searchPauseUntil = n2 + 0.7 + math.random() * 1.0 end
			if n2 < self._searchPauseUntil then
				self.humanoid:MoveTo(self.root.Position)
				self.root.CFrame = self.root.CFrame * CFrame.Angles(0, math.rad(2.5), 0)
			elseif self._searchLeft > 0 then
				self._searchLeft -= 1
				self._searchPauseUntil = nil
				self.lastKnownPosition = self:pickSearchSpot(self.lastKnownPosition)
			else
				self.lastKnownPosition, self.lastKnownVelocity = nil, nil
				self._searchLeft, self._searchPauseUntil = nil, nil
				self:scheduleNextPatrol(self.config.PatrolPauseMin or 1, self.config.PatrolPauseMax or 2)
				self.patrolOrigin = self.root.Position -- it stays around here
				self:setState("Idle")
			end
		else
			self:moveToward(self.lastKnownPosition, self._searchLeft == nil and now - math.max(self.lastSeenAt or 0, self._calledAt or 0) < 14)
		end
	else
		self:updatePatrol(now)
	end
	self:updateAnimation()
end
-- Knocked off its feet: ragdoll, flung away from the player, then the get-up
-- clip. Used by the kick's splash and the melee shoulder charge. Does nothing
-- to anomalies that can't be kicked (brutes) or that are already down.
function EnemyBrain:knockDown(player, damage, force)
	if self.config.CanBeKicked == false then return end
	if self.isDead then return end
	if self.state == "Ragdoll" or self.state == "GettingUp" or self.state == "Dead" then return end
	local cfg    = self.config
	local sounds = cfg.KickSounds or {}
	self:_cancelAttackAction(false)
	if self.isGrabbing then
		self:releaseGrab(false)
	end
	if self._staggerFreeze then self._staggerFreeze:Destroy(); self._staggerFreeze = nil end
	self.humanoid:TakeDamage(damage or cfg.KickDamage or 8)
	local killedBySplash = (self.humanoid.Health <= 0)
	if killedBySplash then self._diedFromKick = true end
	local kickerChar = player and player.Character
	local kickerRoot = kickerChar and kickerChar:FindFirstChild("HumanoidRootPart")
	local preLook do
		local lv = self.root.CFrame.LookVector
		local flat = Vector3.new(lv.X, 0, lv.Z)
		preLook = flat.Magnitude > 0.01 and flat.Unit or Vector3.new(0, 0, 1)
	end
	self.humanoid.AutoRotate = false
	self.humanoid.WalkSpeed = 0
	self.waypoints = nil; self.currentPath = nil
	self.nextRepathAt = os.clock() + 999
	self.humanoid:MoveTo(self.root.Position)
	local kickDir = Vector3.new(0, 0.35, 0)
	if kickerRoot then
		local flat = (self.root.Position - kickerRoot.Position) * Vector3.new(1, 0, 1)
		if flat.Magnitude > 0.01 then kickDir = (flat.Unit + Vector3.new(0, 0.4, 0)).Unit end
	end
	force = force or cfg.KickForce or 20
	local deathForce = cfg.KickDeathForce or 30
	self:setState("Ragdoll")
	self.animator:stopAll()
	enableKickRagdoll(self.model)
	task.defer(function()
		if not self.model.Parent then return end
		local vel = kickDir * (killedBySplash and deathForce or (force * 2.2))
		ragdollPush(self.model, vel)
	end)
	local ragdollTime = cfg.KickRagdollTime or 2.2
	task.delay(ragdollTime, function()
		if self.isDead or not self.model.Parent then return end
		disableRagdoll(self.model)
		self.humanoid.PlatformStand = false
		local hrp = self.root
		ragdollStandUp(self.model, hrp, preLook)
		self.humanoid.AutoRotate = true
		self:setState("GettingUp")
		self._getUpToken = (self._getUpToken or 0) + 1
		local getUpToken = self._getUpToken
		self:hideKickPromptGui()
		local getUpTrack = self.animator:playAction("getUp")
		local getUpTime = 1.8
		if getUpTrack and getUpTrack.Length > 0.1 then getUpTime = getUpTrack.Length end
		task.delay(getUpTime, function()
			if self.isDead or not self.model.Parent then return end
			if self.state ~= "GettingUp" or self._getUpToken ~= getUpToken then return end
			self.humanoid.WalkSpeed = cfg.WalkSpeed
			self._staggerEndsAt = 0
			self.nextRepathAt = 0
			if not self.targetRoot then
				local _, root = getNearestAlivePlayer(self.root.Position)
				if root then
					local p = Players:GetPlayerFromCharacter(root.Parent)
					if (root.Position - self.root.Position).Magnitude <= cfg.SightRange then
						self.targetRoot = root; self.targetPlayer = p
						self.lastSeenAt = os.clock()
						self.lastKnownPosition = root.Position
					end
				end
			end
			self.nextAttackAt = os.clock() + (cfg.AttackCooldown or 2.2)
			self:setState(self.targetRoot and "Chase" or "Idle")
		end)
	end)
end

-- Picked up by a player (melee grab, MeleeServer): carried in front of them
-- with the AI paused. MeleeServer throws it (throwFrom); update() drops it if
-- the holder dies, leaves or gets grabbed, or after 8 s. Brutes (CanBeKicked = false) can't
-- be lifted.
Hunt.bind({ registry = _registry, ragdoll = ragdollOn, unragdoll = disableRagdoll, stand = ragdollStandUp, best = getBestTarget, alert = alertPack, voice = tickVoice, lobby = IN_LOBBY })
function EnemyBrain:beginHeld(player)
	if self.isDead or self.config.CanBeKicked == false then return false end
	if self.state == "Held" or self.state == "Dead" or self.state == "Ragdoll" or self.state == "Grab" then return false end
	local char = player and player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then return false end
	self:_cancelAttackAction(true)
	EnemyDirector.releaseAttack(self.model)
	if self.isGrabbing then self:releaseGrab(false) end
	if self._staggerFreeze then self._staggerFreeze:Destroy(); self._staggerFreeze = nil end
	self._getUpToken = (self._getUpToken or 0) + 1
	self:hideKickPromptGui()
	self:_cancelPathTask()
	self.waypoints = nil; self.currentPath = nil
	self.nextRepathAt = os.clock() + 999
	self.humanoid.AutoRotate = false
	self.humanoid.WalkSpeed = 0
	self.humanoid.PlatformStand = true
	self:setState("Held")
	self.animator:stopAll()
	pcall(function() self.animator:playAction("stagger") end)
	-- no collision and no mass while carried, so the holder walks normally
	self._heldParts = {}
	for _, p in ipairs(self.model:GetDescendants()) do
		if p:IsA("BasePart") then
			self._heldParts[p] = { p.CanCollide, p.Massless }
			p.CanCollide = false
			p.Massless = true
		end
	end
	self.root.AssemblyLinearVelocity = Vector3.zero
	self.root.CFrame = hrp.CFrame * CFrame.new(0, 0.4, -3.1) * CFrame.Angles(0, math.pi, 0)
	local w = Instance.new("WeldConstraint")
	w.Name = "HeldWeld"
	w.Part0 = hrp
	w.Part1 = self.root
	w.Parent = self.root
	self._heldWeld, self._heldBy, self._heldAt = w, player, os.clock()
	player:SetAttribute("Holding", true)
	return true
end

-- Let go: unweld, give the body its collision and mass back, server owns it
-- again. Returns the player who was holding it.
function EnemyBrain:endHeld()
	if self._heldWeld then self._heldWeld:Destroy() end
	self._heldWeld = nil
	for p, v in pairs(self._heldParts or {}) do
		if p.Parent then p.CanCollide = v[1]; p.Massless = v[2] end
	end
	self._heldParts = nil
	local holder = self._heldBy
	self._heldBy = nil
	if holder and holder.Parent then holder:SetAttribute("Holding", nil) end
	if self.root and self.root.Parent then
		pcall(function() self.root:SetNetworkOwner(nil) end)
	end
	return holder
end

-- Dropped (holder died, timed out): falls over at their feet.
function EnemyBrain:dropHeld()
	local holder = self:endHeld()
	if self.isDead then return end
	if self.state == "Held" then self:setState("Stagger") end -- so knockDown accepts it
	self:knockDown(holder, 0, 6)
end

-- Thrown by the holder: knocked off its feet away from them (knockDown's
-- ragdoll and get-up follow). force ~ launch speed / 2.2.
function EnemyBrain:throwFrom(player, damage, force)
	local holder = self:endHeld()
	if self.isDead then return false end
	if self.state == "Held" then self:setState("Stagger") end
	self:knockDown(player or holder, damage or 0, force or 26)
	return true
end

function EnemyBrain:applySplashKick(player)
	return self:knockDown(player, self.config.KickDamage or 8, self.config.KickForce or 20)
end
-- Studio QA: set attribute QA_Knock (a force, e.g. 20) on an anomaly to knock it down as if the
-- first player kicked it; used to check the ragdoll and get-up without a client.
if game:GetService("RunService"):IsStudio() then
	local baseNew = EnemyBrain.new
	function EnemyBrain.new(model, ...)
		local self = baseNew(model, ...)
		if self and typeof(model) == "Instance" then
			model:GetAttributeChangedSignal("QA_Knock"):Connect(function()
				local f = tonumber(model:GetAttribute("QA_Knock"))
				if f then self:knockDown(Players:GetPlayers()[1], 0, f) end
			end)
		end
		return self
	end
end

return EnemyBrain
-- (loop 8) Dec 24 2026

-- (seen share) Dec 25 2026

-- (smoke 1) Dec 25 2026

-- (hunt 1) Dec 25 2026

-- (body 1) Dec 25 2026

-- (moves 1) Dec 25 2026

-- (drive 1) Dec 26 2026

-- (stance 1) Dec 26 2026

-- (walk 1) Jan 1 2027

-- (walk 2) Jan 1 2027

-- (walk 3) Jan 1 2027
