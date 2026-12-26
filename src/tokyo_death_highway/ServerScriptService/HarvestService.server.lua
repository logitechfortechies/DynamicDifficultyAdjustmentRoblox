-- HarvestService (match places only)
--
-- Kegare (穢れ, "impurity"): the black ichor in the dead.
--   * A zombie's body stays where it fell (EnemyBrain tags it "Corpse" and keeps
--     it for workspace.CorpseTime seconds, which this script sets). Once it has
--     settled it's frozen in place - no more physics, bullets and players pass
--     through it - and a thin black mist rises off it.
--   * Hold [E] over a body to draw the Kegare out. It's loud: while you hold,
--     zombies nearby hear it (_G.ReportEnemyNoise, EnemyBrain) and come to look.
--   * A body gives Kegare once, and now and then a Tainted Specimen - rare, and
--     only worth anything if you extract with it (the Sanctuary's shrine
--     purifies it into an ofuda; WardSecretsService).
--   * Ofuda the player owns change it (player attributes, WardSecretsService):
--     Ofuda_Plenty = more Kegare per body, Ofuda_Silence = quieter harvesting.
--   * A drained body crumbles away. When there are more than MAX_BODIES the
--     oldest go first.
--   * Yomigaeri (黄泉帰り, "back from the dead"): a body left full of Kegare
--     can get up again - horned, red-eyed and much tougher. Some bodies (more
--     each round) start stirring RISE_WARN s after death and rise at RISE_AT s
--     (ZombieRoundDirector, GameHooks.SpawnAnomaly). Draining it stops it.
-- The client shows what you got in the pickup feed (HarvestFeed -> HarvestClient).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HG = ReplicatedStorage:WaitForChild("HorrorGame")
if not require(HG:WaitForChild("Modules"):WaitForChild("PlaceConfig")).isMatch() then return end

local Players           = game:GetService("Players")
local ServerStorage     = game:GetService("ServerStorage")
local CollectionService = game:GetService("CollectionService")
local TweenService      = game:GetService("TweenService")

local ServerInventory = require(HG.Modules:WaitForChild("ServerInventory"))
local hooks       = ServerStorage:WaitForChild("GameHooks")
local remotes     = HG:WaitForChild("Remotes")
local gameHint    = remotes:WaitForChild("GameHint")
local harvestFeed = remotes:WaitForChild("HarvestFeed")

local CORPSE_TIME     = 45    -- seconds a body stays (EnemyBrain reads workspace.CorpseTime)
local SETTLE          = 2.5   -- seconds of ragdoll before a body is frozen and can be harvested
local MAX_BODIES      = 14    -- more than this and the oldest crumble away
local HOLD            = 2.2   -- seconds to hold [E]
local RANGE           = 7     -- studs
local YIELD           = { 6, 11 }
local SPECIMEN_CHANCE = 0.12
local NOISE_RADIUS    = 46    -- studs; zombies within (and within their own hearing range) come
local NOISE_EVERY     = 1.0   -- seconds between noises while holding
local MIST_COLOR      = Color3.fromRGB(22, 18, 22)
local RISE_TYPES      = { Ganado = true, Soldier = true, GanadoSprint = true, Horde = true }
local RISE_WARN       = 14    -- seconds after death: the body starts stirring
local RISE_AT         = 22    -- seconds after death: it gets up
local RISE_MAX        = 3     -- Yomigaeri up at once
local GROWL           = "rbxassetid://9113985604" -- ProSoundEffects Creature Roar Mix (Yomigaeri rising)

workspace:SetAttribute("CorpseTime", CORPSE_TIME)

local rng = Random.new()
local bodies = {}  -- models, oldest first
local holding = {} -- player -> model being harvested

local function level(player, key)
	return math.clamp(math.floor(tonumber(player:GetAttribute("Ofuda_" .. key)) or 0), 0, 5)
end

local function torso(model)
	return model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso")
		or model:FindFirstChild("HumanoidRootPart") or model:FindFirstChildWhichIsA("BasePart")
end

local function canHarvest(player, model)
	if player:GetAttribute("InGame") ~= true or model:GetAttribute("Drained") then return false end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or not root or char:GetAttribute("Downed") == true then return false end
	local t = torso(model)
	return t ~= nil and (t.Position - root.Position).Magnitude <= RANGE + 3
end

local function noise(player, pos, scale)
	if not _G.ReportEnemyNoise then return end
	local radius = NOISE_RADIUS * (scale or 1) * math.max(0.25, 1 - 0.3 * level(player, "Silence"))
	_G.ReportEnemyNoise(pos, radius)
end

-- the body stops being a physics object: it stays in its last pose, and
-- bullets, players and other zombies pass through it
local function freeze(model)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
end

local function addMist(part)
	local a = Instance.new("Attachment")
	a.Name = "KegareMist"
	a.Parent = part
	local p = Instance.new("ParticleEmitter")
	p.Name = "Mist"
	p.Texture = "rbxasset://textures/particles/smoke_main.dds"
	p.Color = ColorSequence.new(MIST_COLOR)
	p.LightInfluence = 1
	p.LightEmission = 0
	p.Rate = 3
	p.Lifetime = NumberRange.new(2, 3.5)
	p.Speed = NumberRange.new(0.3, 0.9)
	p.SpreadAngle = Vector2.new(25, 25)
	p.EmissionDirection = Enum.NormalId.Top
	p.Acceleration = Vector3.new(0, 0.6, 0)
	p.Rotation = NumberRange.new(0, 360)
	p.RotSpeed = NumberRange.new(-20, 20)
	p.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 2.2) })
	p.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.55), NumberSequenceKeypoint.new(1, 1) })
	p.Parent = a
	return p
end

-- a drained (or surplus) body sinks into a last puff of mist and is gone
local function crumble(model)
	if not model.Parent or model:GetAttribute("Crumbling") then return end
	model:SetAttribute("Crumbling", true)
	local info = TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 1 then
			TweenService:Create(d, info, { Transparency = 1, Color = MIST_COLOR }):Play()
		elseif d:IsA("Decal") then
			TweenService:Create(d, info, { Transparency = 1 }):Play()
		elseif d:IsA("ParticleEmitter") and d.Name == "Mist" then
			d.Rate = 0
			d:Emit(14)
		end
	end
	task.delay(2.2, function() if model.Parent then model:Destroy() end end)
end

local function harvest(player, model, prompt)
	holding[player] = nil
	if not model.Parent or not canHarvest(player, model) then return end
	local t = torso(model)
	local onmyoMult = player:GetAttribute("Pass_Onmyodo") == true and 1.3 or 1
	local amount = math.floor(rng:NextInteger(YIELD[1], YIELD[2]) * (1 + 0.25 * level(player, "Plenty")) * onmyoMult + 0.5)
	if not ServerInventory.AddItem(player, "Kegare", amount) then
		gameHint:FireClient(player, "No room for the Kegare. Free up a slot in your inventory.", "locked")
		return -- the body can still be harvested
	end
	model:SetAttribute("Drained", true)
	prompt.Enabled = false
	local got = { { id = "Kegare", q = amount } }
	if rng:NextNumber() < SPECIMEN_CHANCE and ServerInventory.AddItem(player, "TaintedSpecimen", 1) then
		table.insert(got, { id = "TaintedSpecimen", q = 1 })
	end
	hooks.InventoryChanged:Fire(player)
	harvestFeed:FireClient(player, got)
	if t then noise(player, t.Position, 0.6) end
	crumble(model)
end

-- the black stream drawn from the body into the harvester's right hand (everyone sees it)
local streams = {} -- player -> { beam, a0, a1 }
local function endStream(player)
	local s = streams[player]
	streams[player] = nil
	if s then for _, o in ipairs(s) do if o.Parent then o:Destroy() end end end
end
local function startStream(player, t)
	endStream(player)
	local arm = player.Character and player.Character:FindFirstChild("Right Arm")
	if not arm then return end
	local a0 = Instance.new("Attachment")
	a0.Name = "KegareFrom"
	a0.Position = Vector3.new(0, 0.3, 0)
	a0.Parent = t
	local a1 = Instance.new("Attachment")
	a1.Name = "KegareTo"
	a1.Position = Vector3.new(0, -1, 0)
	a1.Parent = arm
	local beam = Instance.new("Beam")
	beam.Name = "KegareStream"
	beam.Attachment0, beam.Attachment1 = a0, a1
	beam.Texture = "rbxasset://textures/particles/smoke_main.dds"
	beam.TextureMode = Enum.TextureMode.Wrap
	beam.TextureLength = 1.6
	beam.TextureSpeed = 1.4
	beam.Color = ColorSequence.new(Color3.fromRGB(26, 10, 30), Color3.fromRGB(70, 20, 80))
	beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.85), NumberSequenceKeypoint.new(0.3, 0.25),
		NumberSequenceKeypoint.new(0.85, 0.35), NumberSequenceKeypoint.new(1, 0.9) })
	beam.Width0, beam.Width1 = 0.9, 0.18
	beam.CurveSize0, beam.CurveSize1 = 1.2, -0.6
	beam.LightEmission = 0
	beam.LightInfluence = 1
	beam.FaceCamera = true
	beam.Segments = 16
	beam.Parent = t
	-- wisps curling off the hand
	local wisp = Instance.new("ParticleEmitter")
	wisp.Texture = "rbxasset://textures/particles/smoke_main.dds"
	wisp.Color = ColorSequence.new(Color3.fromRGB(30, 12, 34))
	wisp.Rate = 10
	wisp.Lifetime = NumberRange.new(0.5, 0.9)
	wisp.Speed = NumberRange.new(0.4, 1)
	wisp.SpreadAngle = Vector2.new(180, 180)
	wisp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0.7) })
	wisp.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
	wisp.LightInfluence = 1
	wisp.Parent = a1
	streams[player] = { beam, a0, a1 }
end

local function makeHarvestable(model)
	local t = torso(model)
	if not t or t:FindFirstChild("HarvestPrompt") then return end
	addMist(t)
	local p = Instance.new("ProximityPrompt")
	p.Name = "HarvestPrompt"
	p.ActionText = "Harvest Kegare"
	p.ObjectText = "Body"
	p.HoldDuration = HOLD
	p.MaxActivationDistance = RANGE
	p.RequiresLineOfSight = false
	p.Exclusivity = Enum.ProximityPromptExclusivity.OneGlobally
	p.Parent = t
	p.PromptButtonHoldBegan:Connect(function(player)
		if not canHarvest(player, model) then return end
		holding[player] = model
		startStream(player, t)
		task.spawn(function()
			while holding[player] == model and model.Parent and not model:GetAttribute("Drained") do
				noise(player, t.Position)
				task.wait(NOISE_EVERY)
			end
		end)
	end)
	p.PromptButtonHoldEnded:Connect(function(player)
		if holding[player] == model then holding[player] = nil end
		endStream(player)
	end)
	p.Triggered:Connect(function(player)
		endStream(player)
		harvest(player, model, p)
	end)
end

local function riseChance()
	local round = tonumber(workspace:GetAttribute("SurvivalRound")) or 1
	return math.clamp(0.06 + 0.04 * round, 0.08, 0.4)
end

local function risenAlive()
	local n = 0
	local folder = workspace:FindFirstChild("Enemies")
	if not folder then return 0 end
	for _, m in ipairs(folder:GetChildren()) do
		local hum = m:GetAttribute("Yomigaeri") and m:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 then n += 1 end
	end
	return n
end

local function stillThere(model)
	return model.Parent ~= nil and not model:GetAttribute("Drained") and not model:GetAttribute("Crumbling")
end

-- the warning: the mist thickens, the body groans, players close by are told
local function stir(model)
	if not stillThere(model) then return end
	local t = torso(model)
	if not t then return end
	model:SetAttribute("Stirring", true)
	local mist = t:FindFirstChild("KegareMist")
	local p = mist and mist:FindFirstChild("Mist")
	if p then
		p.Rate = 14
		p.Color = ColorSequence.new(Color3.fromRGB(10, 4, 10))
	end
	local prompt = t:FindFirstChild("HarvestPrompt")
	if prompt then prompt.ObjectText = "Body (stirring)" end
	local s = Instance.new("Sound")
	s.SoundId = GROWL
	s.Volume = 0.9
	s.PlaybackSpeed = 0.75
	s.RollOffMaxDistance = 70
	s.Parent = t
	s:Play()
	task.delay(4, function() s:Destroy() end)
	for _, player in ipairs(Players:GetPlayers()) do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and (root.Position - t.Position).Magnitude < 45 and not player:GetAttribute("SeenStirHint") then
			player:SetAttribute("SeenStirHint", true)
			gameHint:FireClient(player, "A body is stirring. Drain its Kegare before it rises.", "locked")
		end
	end
end

-- it gets up: the body is replaced by a Yomigaeri standing where it lay
local function rise(model, anomaly)
	if not stillThere(model) then return end
	local t = torso(model)
	if not t or risenAlive() >= RISE_MAX then
		if t then
			local prompt = t:FindFirstChild("HarvestPrompt")
			if prompt then prompt.ObjectText = "Body" end
		end
		return
	end
	local ignore = { model }
	local enemies = workspace:FindFirstChild("Enemies")
	if enemies then table.insert(ignore, enemies) end
	for _, player in ipairs(Players:GetPlayers()) do
		if player.Character then table.insert(ignore, player.Character) end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(t.Position + Vector3.new(0, 2, 0), Vector3.new(0, -14, 0), params)
	local ground = hit and hit.Position or (t.Position - Vector3.new(0, 0.6, 0))
	local look = t.CFrame.UpVector * Vector3.new(1, 0, 1) -- the way its head pointed
	if look.Magnitude < 0.1 then look = Vector3.new(0, 0, -1) end
	local pos = ground + Vector3.new(0, 3, 0)
	-- a last burst of mist where the body was
	local puff = Instance.new("Part")
	puff.Anchored = true
	puff.CanCollide = false
	puff.CanQuery = false
	puff.CanTouch = false
	puff.Transparency = 1
	puff.Size = Vector3.new(1, 1, 1)
	puff.CFrame = CFrame.new(t.Position)
	puff.Parent = workspace
	local em = addMist(puff)
	em.Rate = 0
	em:Emit(24)
	task.delay(4, function() puff:Destroy() end)
	model:SetAttribute("Crumbling", true)
	model:Destroy()
	local spawnAnomaly = hooks:FindFirstChild("SpawnAnomaly")
	if spawnAnomaly then
		spawnAnomaly:Fire(CFrame.lookAt(pos, pos + look.Unit), "Anom_" .. anomaly, "Yomigaeri", true)
	end
end

_G.TLN_RaiseCorpse = function(model) -- the doctor's patient (EnemyMoves)
	local a = model:GetAttribute("Anomaly") or model.Name:match("Anom_(%w+)")
	if a then rise(model, a) end
end

local function onCorpse(model)
	if not model:IsA("Model") or not model:IsDescendantOf(workspace) or table.find(bodies, model) then return end
	table.insert(bodies, model)
	local anomaly = model:GetAttribute("Anomaly")
	local tv = model:FindFirstChild("Type")
	if type(anomaly) == "string" and tv and RISE_TYPES[tv.Value] and not model:GetAttribute("Yomigaeri")
		and hooks:FindFirstChild("SpawnAnomaly") and rng:NextNumber() < riseChance() then
		model:SetAttribute("WillRise", true)
		task.delay(RISE_WARN, stir, model)
		task.delay(RISE_AT, rise, model, anomaly)
	end
	model.AncestryChanged:Connect(function()
		if model.Parent then return end
		local i = table.find(bodies, model)
		if i then table.remove(bodies, i) end
	end)
	while #bodies > MAX_BODIES do
		crumble(table.remove(bodies, 1))
	end
	task.delay(SETTLE, function()
		if not model.Parent or model:GetAttribute("Crumbling") then return end
		freeze(model)
		makeHarvestable(model)
	end)
end

CollectionService:GetInstanceAddedSignal("Corpse"):Connect(onCorpse)
for _, m in ipairs(CollectionService:GetTagged("Corpse")) do task.spawn(onCorpse, m) end

Players.PlayerRemoving:Connect(function(p) holding[p] = nil; endStream(p) end)

print("[HarvestService] Active - bodies stay " .. CORPSE_TIME .. "s")

-- (moves 1) Dec 25 2026
