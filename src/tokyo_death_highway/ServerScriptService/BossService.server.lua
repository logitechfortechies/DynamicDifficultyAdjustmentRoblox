local _bossDmgDir = nil
local function _fireBossHitDir(victimChar, bossPos, dmg)
	local plr = victimChar and game:GetService("Players"):GetPlayerFromCharacter(victimChar)
	if not plr or typeof(bossPos) ~= "Vector3" then return end
	if not _bossDmgDir then
		local hg = game:GetService("ReplicatedStorage"):FindFirstChild("HorrorGame")
		local rem = hg and hg:FindFirstChild("Remotes")
		_bossDmgDir = rem and rem:FindFirstChild("DamageDirection")
	end
	if _bossDmgDir then _bossDmgDir:FireClient(plr, bossPos, dmg or 30, "boss") end
end

-- BossService (server, Yomikawa Ward)
-- Dual Signature R6 Raid Bosses:
--   1. KUROGANE NO ONI (Corrupted Samurai Shogun)  — CastleCourtyard Cursed Well
--   2. YOMI NO DAITENGU (Storm Lord of Yomikawa) — Kamikawa SakuraPark Storm Altar
-- Awakening triggers:
--   1. Hold E at the Cursed Well in CastleCourtyard ("Awaken Kurogane no Oni")
--   2. Hold E at the Tengu Storm Altar in SakuraPark ("Ring Storm Bell")
--   3. Automatically awakens (Shogun or Daitengu) if players trigger an Extraction while dormant
-- Integrated with Opus's combat & interaction stack:
--   DamageDirection (_fireBossHitDir), ParryServer (_G.OpenParryWindow + ParriedAt riposte),
--   PromptUI (plain ProximityPrompts), NavHelper, DDA_DamageScale, and HitReactions (R6 limbs).

local Players = game:GetService("Players")
local RS      = game:GetService("ReplicatedStorage")
local SS      = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")
local ws      = workspace

local HG      = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local LocalAnimations = require(Modules:WaitForChild("LocalAnimations"))
local okNav, NavHelper = pcall(require, Modules:WaitForChild("NavHelper", 10))
if not okNav then NavHelper = nil end
local Remotes = HG:WaitForChild("Remotes")
local bossRem = Remotes:FindFirstChild("BossEvent") or Instance.new("RemoteEvent")
bossRem.Name = "BossEvent"; bossRem.Parent = Remotes
local gameHint = Remotes:FindFirstChild("GameHint")

local Hooks = SS:WaitForChild("GameHooks")
local bossTemplates = SS:WaitForChild("BossTemplates")

local WELL_COOLDOWN = 240 -- 4 min cooldown between ritual summons

local BOSS_DEFS = {
	Shogun = {
		id = "Shogun",
		templateName = "Boss_KuroganeNoOni",
		name = "KUROGANE NO ONI",
		title = "THE CURSED SHOGUN",
		baseHP = 2600,
		hpPerPlayer = 750,
		walkP1 = 14.5,
		walkP2 = 18.5,
		jumpPower = 62,
		yen = 6500,
		xp = 750,
		titleAttr = "UnlockedTitle_ShogunSlayer",
		titleName = "Shogun Slayer",
		phaseText = "PHASE II — KEGARE UNLEASHED!",
		retainers = { "Anom_Soldier", "Anom_Brute" },
		ringColor = Color3.fromRGB(220, 28, 22),
		spawnYOffset = 6,
		parryDamage = 280,
		parryStagger = 2.8,
	},
	Tengu = {
		id = "Tengu",
		templateName = "Boss_YomiTengu",
		name = "YOMI NO DAITENGU",
		title = "LORD OF THE STORM",
		baseHP = 2400,
		hpPerPlayer = 750,
		walkP1 = 17.5,
		walkP2 = 22.0,
		jumpPower = 74,
		yen = 8000,
		xp = 900,
		titleAttr = "UnlockedTitle_TenguSlayer",
		titleName = "Storm Breaker",
		phaseText = "PHASE II — TEMPEST OF YOMI UNLEASHED!",
		retainers = { "Anom_Screamer", "Anom_Runner" },
		ringColor = Color3.fromRGB(80, 228, 255),
		spawnYOffset = 6.5,
		parryDamage = 300,
		parryStagger = 3.0,
	},
}

local activeBoss = nil
local lastSpawnTime = -999
local hasAutoSpawned = false

local function broadcast(action, payload)
	bossRem:FireAllClients(action, payload)
end

-- Verified 3D spatial combat SFX (ProSoundEffects IDs)
local BOSS_ROARS = {
	"rbxassetid://9113987603",
	"rbxassetid://9113980319",
	"rbxassetid://9113980644",
}
local BOSS_SFX = {
	roar      = { ids = BOSS_ROARS,                    speed = 0.78, vol = 1.85, maxDist = 240 },
	tenguRoar = { ids = BOSS_ROARS,                    speed = 1.12, vol = 1.85, maxDist = 260 },
	slash     = { id = "rbxassetid://9120972444",      speed = 0.68, vol = 1.25, maxDist = 110 },
	dashSlash = { id = "rbxassetid://9120972444",      speed = 1.18, vol = 1.35, maxDist = 130 },
	slam      = { id = "rbxassetid://9114589313",      speed = 0.58, vol = 1.65, maxDist = 180 },
	thunder   = { id = "rbxassetid://9114589313",      speed = 1.28, vol = 1.75, maxDist = 240 },
	gale      = { id = "rbxassetid://9114589313",      speed = 0.92, vol = 1.50, maxDist = 180 },
	parry     = { id = "rbxassetid://9120972321",      speed = 1.45, vol = 1.40, maxDist = 110 },
}
local function playBossSfx(parentPart, kind)
	local def = BOSS_SFX[kind]
	if not def or not parentPart or not parentPart.Parent then return end
	local s = Instance.new("Sound")
	s.SoundId = def.ids and def.ids[math.random(#def.ids)] or def.id
	s.PlaybackSpeed = def.speed + (math.random() - 0.5) * 0.06
	s.Volume = def.vol
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 14
	s.RollOffMaxDistance = def.maxDist
	s.Parent = parentPart
	s:Play()
	task.delay(6.5, function() if s.Parent then s:Destroy() end end)
end

local function spawnRewardDrops(pos, bossId)
	local itemsFolder = ws:FindFirstChild("Items")
	local itemTpls = SS:FindFirstChild("ItemTemplates")
	if not itemsFolder or not itemTpls then return end
	local drops = {
		{ id = "TaintedSpecimen", qty = 1 },
		{ id = "TaintedSpecimen", qty = 1 },
		{ id = "TaintedSpecimen", qty = 1 },
		{ id = "Kegare", qty = (bossId == "Tengu") and 4 or 3 },
		{ id = "Kegare", qty = (bossId == "Tengu") and 3 or 2 },
	}
	for i, d in ipairs(drops) do
		local tpl = itemTpls:FindFirstChild(d.id)
		if tpl then
			local m = tpl:Clone()
			local ang = (i / #drops) * math.pi * 2
			local r = 3.5 + (i % 2) * 1.8
			local dropPos = pos + Vector3.new(math.cos(ang) * r, 2.2, math.sin(ang) * r)
			if m:IsA("Model") then
				m:PivotTo(CFrame.new(dropPos))
			elseif m:IsA("BasePart") then
				m.CFrame = CFrame.new(dropPos)
			end
			m:SetAttribute("ItemId", d.id)
			m:SetAttribute("Quantity", d.qty)
			m.Parent = itemsFolder
		end
	end
end

-- (road 1) Dec 24 2026: a mark on the ground that burns in until the hit lands, then cracks. Nothing glows
local TEX = { scorch = "rbxassetid://137724701733361", crater = "rbxassetid://85663248606888", ring = "rbxassetid://88383187096127", boltA = "rbxassetid://139540503347846", boltB = "rbxassetid://80841806993615" }
local function groundDecal(parent, pos, radius, tex, color, tr)
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = "BossMark", true, false, false, false, false
	p.Transparency, p.Size = 1, Vector3.new(radius * 2, 0.1, radius * 2)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances, params.FilterType = { ws:FindFirstChild("Enemies"), ws:FindFirstChild("Allies") }, Enum.RaycastFilterType.Exclude
	local hit = ws:Raycast(pos + Vector3.new(0, 2, 0), Vector3.new(0, -14, 0), params)
	p.CFrame = CFrame.new(pos.X, (hit and hit.Position.Y or pos.Y) + 0.06, pos.Z) * CFrame.Angles(0, math.random() * 6.28, 0)
	local d = Instance.new("Decal")
	d.Face, d.Texture, d.Color3, d.Transparency = Enum.NormalId.Top, tex, color, tr
	d.Parent = p
	p.Parent = parent
	return p, d
end
local function spawnGroundRingVfx(pos, radius, duration, color, yOffset)
	local at = pos - Vector3.new(0, yOffset or 3.6, 0)
	local ring, d = groundDecal(ws, at, radius, TEX.ring, Color3.fromRGB(150, 22, 16), 0.75)
	local inner, d2 = groundDecal(ring, at, radius * 0.15, TEX.scorch, Color3.fromRGB(70, 10, 8), 0.35)
	inner.CFrame += Vector3.new(0, 0.03, 0)
	TweenService:Create(d, TweenInfo.new(duration, Enum.EasingStyle.Quad), { Transparency = 0.05 }):Play()
	TweenService:Create(inner, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = Vector3.new(radius * 2, 0.1, radius * 2) }):Play()
	task.delay(duration, function()
		if ring.Parent then ring:Destroy() end
		local crack, c = groundDecal(ws, at, radius * 0.8, TEX.crater, Color3.fromRGB(255, 255, 255), 0.1)
		TweenService:Create(c, TweenInfo.new(6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 }):Play()
		game:GetService("Debris"):AddItem(crack, 6.2)
	end)
	return ring
end

local function spawnLightningBoltVfx(strikePos)
	local folder = Instance.new("Folder")
	folder.Name = "TenguLightningBolt"
	folder.Parent = ws
	local mark, md = groundDecal(folder, strikePos, 7, TEX.scorch, Color3.fromRGB(255, 255, 255), 0.05)
	TweenService:Create(md, TweenInfo.new(5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 }):Play()
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(math.random(-9, 9), 90, math.random(-9, 9)), Vector3.zero
	a0.Parent, a1.Parent = mark, mark
	for i, w in ipairs({ 13, 8 }) do
		local b = Instance.new("Beam")
		b.Texture, b.TextureMode, b.TextureLength, b.TextureSpeed = i == 1 and TEX.boltA or TEX.boltB, Enum.TextureMode.Stretch, 1, 0
		b.Attachment0, b.Attachment1, b.Width0, b.Width1, b.FaceCamera, b.Segments = a0, a1, w, w * 0.7, true, 1
		b.Color, b.LightEmission, b.LightInfluence, b.Brightness = ColorSequence.new(Color3.fromRGB(214, 226, 240)), 0.8, 0, 1.4
		b.Transparency = NumberSequence.new(0.05)
		b.Parent = mark
		task.spawn(function()
			for _, on in ipairs({ true, false, true, true, false, true }) do if not b.Parent then return end b.Enabled = on task.wait(0.05) end
			b:Destroy()
		end)
	end
	local pl = Instance.new("PointLight")
	pl.Color, pl.Brightness, pl.Range, pl.Shadows = Color3.fromRGB(206, 222, 244), 4, 44, false
	pl.Parent = mark
	TweenService:Create(pl, TweenInfo.new(0.35), { Brightness = 0 }):Play()
	playBossSfx(mark, "thunder")
	game:GetService("Debris"):AddItem(folder, 5.2)
end

local function nearestSurvivor(fromPos, maxDist)
	local bestP, bestDist = nil, maxDist or 260
	for _, p in ipairs(Players:GetPlayers()) do
		local ch = p.Character
		local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
		local hum = ch and ch:FindFirstChildOfClass("Humanoid")
		if hrp and hum and hum.Health > 0 and ch:GetAttribute("Downed") ~= true then
			local d = (hrp.Position - fromPos).Magnitude
			if d < bestDist then bestDist = d; bestP = p end
		end
	end
	return bestP, bestDist
end

local function resolveBossDef(bossId)
	if bossId == "Random" then
		return (math.random() < 0.5) and BOSS_DEFS.Tengu or BOSS_DEFS.Shogun
	end
	if type(bossId) == "string" then
		local low = string.lower(bossId)
		if low == "tengu" or low == "daitengu" or low == "boss_yomitengu" then
			return BOSS_DEFS.Tengu
		end
	end
	return BOSS_DEFS.Shogun
end

local function spawnBoss(spawnPos, triggerName, bossId, opts)
	opts = type(opts) == "table" and opts or {}
	if activeBoss and activeBoss.Parent then
		if opts.force then
			pcall(function() activeBoss:Destroy() end)
			activeBoss = nil
		else
			return false, activeBoss.Name
		end
	end
	local def = resolveBossDef(bossId)
	local tpl = bossTemplates:FindFirstChild(def.templateName) or bossTemplates:FindFirstChild("Boss_KuroganeNoOni")
	if not tpl then return false, "MissingTemplate" end

	lastSpawnTime = os.clock()

	local enemiesFolder = ws:FindFirstChild("Enemies") or ws
	local boss = tpl:Clone()
	boss.Name = def.templateName
	boss:SetAttribute("IsBoss", true)
	boss:SetAttribute("BossId", def.id)
	boss.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

	local deployed = 0
	for _, p in ipairs(Players:GetPlayers()) do
		if p:GetAttribute("InGame") == true then deployed += 1 end
	end
	local playerCount = math.max(1, deployed)
	local ddaScale = (_G.TLN_DDA and _G.TLN_DDA.squadScale and _G.TLN_DDA.squadScale()) or 1
	local hpMult = tonumber(opts.hpMult) or 1
	local maxHP = math.floor((def.baseHP + (playerCount - 1) * def.hpPerPlayer) * math.clamp(ddaScale, 0.75, 1.35) * hpMult + 0.5)
	local hum = boss:FindFirstChildOfClass("Humanoid")
	local hrp = boss:FindFirstChild("HumanoidRootPart")

	-- Remove any legacy Animate script so our smooth R6 Player animation controller owns all 6 R6 joints
	for _, sc in ipairs(boss:GetChildren()) do
		if sc:IsA("BaseScript") and sc.Name:lower():find("animate") then sc:Destroy() end
	end

	hum.MaxHealth = maxHP
	hum.Health = maxHP
	hum.WalkSpeed = def.walkP1
	hum.JumpPower = def.jumpPower
	boss:PivotTo(CFrame.new(spawnPos + Vector3.new(0, def.spawnYOffset, 0)))
	boss.Parent = enemiesFolder
	activeBoss = boss
	if NavHelper then NavHelper.setGroup(boss, NavHelper.GROUPS.ENEMY) end

	-- Set network ownership to server for smooth authoritative boss combat
	pcall(function() hrp:SetNetworkOwner(nil) end)

	-- Load existing smooth R6 Player animations via LocalAnimations (uses owned uploaded AnimIds)
	local animator = hum:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = hum
	end
	local function loadTrack(clipPath, priority, looped)
		local id = LocalAnimations.get(clipPath)
		if not id or id == "" then return nil end
		local a = Instance.new("Animation")
		a.AnimationId = id
		local ok, tr = pcall(function() return animator:LoadAnimation(a) end)
		a:Destroy()
		if ok and tr then
			tr.Priority = priority or Enum.AnimationPriority.Action
			tr.Looped = looped == true
			return tr
		end
		return nil
	end

	local trIdle    = loadTrack("Player/Melee 2H Ready", Enum.AnimationPriority.Idle, true)
		or loadTrack("Player/Idle", Enum.AnimationPriority.Idle, true)
	local trWalk    = loadTrack("Player/Walk Forward", Enum.AnimationPriority.Movement, true)
	local trSprint  = loadTrack("Player/Sprint", Enum.AnimationPriority.Movement, true)
	local trSlashA  = loadTrack("Player/Melee 2H Light A", Enum.AnimationPriority.Action2, false)
	local trSlashB  = loadTrack("Player/Melee 2H Light B", Enum.AnimationPriority.Action2, false)
	local trHeavy   = loadTrack("Player/Melee Heavy", Enum.AnimationPriority.Action2, false)
	local trWindup  = loadTrack("Player/Charge Windup", Enum.AnimationPriority.Action2, true)
	local trSlam    = loadTrack("Player/Heat Stomp", Enum.AnimationPriority.Action3, false)
		or loadTrack("Player/Stomp", Enum.AnimationPriority.Action3, false)
	local trStagger = loadTrack("Player/Hit Flinch", Enum.AnimationPriority.Action3, false)
	local trHurt    = loadTrack("Player/Idle Hurt", Enum.AnimationPriority.Action2, true)

	if trIdle then trIdle:Play(0.2) end
	local activeMoveTrack = nil
	local function setMoveTrack(want, speed)
		if activeMoveTrack == want then
			if want and speed then want:AdjustSpeed(speed) end
			return
		end
		if activeMoveTrack and activeMoveTrack.IsPlaying then activeMoveTrack:Stop(0.18) end
		activeMoveTrack = want
		if want then
			want:Play(0.18, 1, speed or 1)
		end
	end

	local isTengu = (def.id == "Tengu")
	local phase = 1
	local staggeredUntil = 0
	local nextAttackAt = os.clock() + 2.2
	local nextLightningAt = os.clock() + 5.0
	local attackIndex = 0
	local dead = false

	hum.Running:Connect(function(speed)
		if dead or os.clock() < staggeredUntil then
			setMoveTrack(nil)
			return
		end
		if speed > 1.5 then
			if (phase == 2 or isTengu) and trSprint then
				setMoveTrack(trSprint, math.clamp(speed / 19, 0.78, 1.25))
			elseif trWalk then
				setMoveTrack(trWalk, math.clamp(speed / 16, 0.7, 1.1))
			end
		else
			setMoveTrack(nil)
		end
	end)

	broadcast("Spawn", { bossId = def.id, name = def.name, title = def.title, hp = maxHP, maxHp = maxHP, phase = 1 })
	playBossSfx(hrp, isTengu and "tenguRoar" or "roar")
	if isTengu then
		-- Dramatic entrance lightning strike right behind Yomi no Daitengu!
		spawnLightningBoltVfx(spawnPos + Vector3.new(0, 0.5, 0))
	end
	if gameHint then
		gameHint:FireAllClients(def.name .. " HAS AWAKENED! Prepare to parry or fall back!", "danger")
	end

	-- Health replication loop + Phase II check
	hum.HealthChanged:Connect(function(hp)
		if dead then return end
		if phase == 1 and hp <= maxHP * 0.5 and hp > 0 then
			phase = 2
			hum.WalkSpeed = def.walkP2
			playBossSfx(hrp, isTengu and "tenguRoar" or "roar")
			broadcast("Phase", { bossId = def.id, phase = 2, hp = hp, maxHp = maxHP, text = def.phaseText })
			if gameHint then
				gameHint:FireAllClients(def.name .. " ENTERS " .. def.phaseText, "danger")
			end
			-- Intensify aura particles in Phase II
			local torso = boss:FindFirstChild("Torso")
			local aura = torso and torso:FindFirstChild("BossAura")
			if aura and aura:IsA("ParticleEmitter") then aura.Rate = 38 end
			if isTengu and hrp and hrp.Parent then
				spawnLightningBoltVfx(hrp.Position)
			end
			-- Summon 2 corrupted retainers with active EnemyBrain AI via ZombieRoundDirector
			for i, zname in ipairs(def.retainers) do
				if hrp and hrp.Parent then
					local off = Vector3.new((i == 1 and -10 or 10), 4, 6)
					if _G.TLN_SpawnAnomaly then
						_G.TLN_SpawnAnomaly(zname, hrp.Position + off)
					else
						local zf = RS:FindFirstChild("ZombieWaveSystemV1") and RS.ZombieWaveSystemV1:FindFirstChild("Zombies")
						local zt = zf and zf:FindFirstChild(zname)
						if zt then
							local m = zt:Clone()
							m:PivotTo(CFrame.new(hrp.Position + off))
							m.Parent = enemiesFolder
						end
					end
				end
			end
		end
		broadcast("Health", { bossId = def.id, hp = math.max(0, hp), maxHp = maxHP, phase = phase })
	end)

	hum.Died:Connect(function()
		if dead then return end
		dead = true
		activeBoss = nil
		local deathPos = hrp and hrp.Position or spawnPos
		broadcast("Defeated", { bossId = def.id, name = def.name, yen = def.yen, titleUnlocked = def.titleName })
		spawnRewardDrops(deathPos, def.id)

		local addYen = Hooks:FindFirstChild("AddYen")
		local addXP  = Hooks:FindFirstChild("AddXP")
		for _, p in ipairs(Players:GetPlayers()) do
			p:SetAttribute(def.titleAttr, true)
			if addYen then addYen:Fire(p, def.yen) end
			if addXP  then addXP:Fire(p, def.xp, "BOSS SLAIN") end
		end
		if gameHint then
			gameHint:FireAllClients(("%s is dead. +¥%d. New title: %s. Take what it dropped."):format(def.name, def.yen, def.titleName), "info")
		end
		task.delay(14, function()
			if boss and boss.Parent then boss:Destroy() end
		end)
	end)

	-- Helper: Yomi no Daitengu Call Lightning Barrage (ranged & close-quarters storm strikes)
	local function runTenguLightningBarrage()
		local strikeCount = (phase == 2) and 5 or 3
		local windup = (phase == 2) and 0.85 or 1.05
		broadcast("Telegraph", { kind = "lightning", text = "CALL LIGHTNING — EVADE STORM RINGS!", duration = windup })
		if trWindup then trWindup:Play(0.15, 1, 1.05) end
		hum.WalkSpeed = 3

		-- Pick target positions around living survivors within 75 studs
		local targets = {}
		local survivors = {}
		for _, p in ipairs(Players:GetPlayers()) do
			local ch = p.Character
			local ph = ch and ch:FindFirstChild("HumanoidRootPart")
			local phum = ch and ch:FindFirstChildOfClass("Humanoid")
			if ph and phum and phum.Health > 0 and ch:GetAttribute("Downed") ~= true and (ph.Position - hrp.Position).Magnitude <= 85 then
				table.insert(survivors, ph.Position)
			end
		end
		if #survivors == 0 then
			table.insert(survivors, hrp.Position + hrp.CFrame.LookVector * 14)
		end
		for i = 1, strikeCount do
			local baseP = survivors[((i - 1) % #survivors) + 1]
			local spread = (i == 1) and Vector3.zero or Vector3.new((math.random() - 0.5) * 18, 0, (math.random() - 0.5) * 18)
			local sPos = baseP + spread
			table.insert(targets, sPos)
			spawnGroundRingVfx(sPos, 9.0, windup, Color3.fromRGB(92, 232, 255), 2.7)
		end

		task.wait(windup)
		if trWindup and trWindup.IsPlaying then trWindup:Stop(0.08) end
		if dead or not boss.Parent or hum.Health <= 0 then return end
		if trSlam then trSlam:Play(0.06, 1, 1.2) end

		for _, sPos in ipairs(targets) do
			spawnLightningBoltVfx(sPos)
			for _, p in ipairs(Players:GetPlayers()) do
				local ch = p.Character
				local ph = ch and ch:FindFirstChild("HumanoidRootPart")
				local phum = ch and ch:FindFirstChildOfClass("Humanoid")
				if ph and phum and phum.Health > 0 then
					local d2 = (Vector2.new(ph.Position.X, ph.Position.Z) - Vector2.new(sPos.X, sPos.Z)).Magnitude
					if d2 <= 9.5 and math.abs(ph.Position.Y - sPos.Y) < 12 then
						local dmg = (phase == 2 and 36 or 28) * (tonumber(ch:GetAttribute("DDA_DamageScale")) or 1)
						phum:TakeDamage(dmg)
						_fireBossHitDir(phum.Parent, sPos, dmg)
					end
				end
			end
		end
		broadcast("Impact", { kind = "lightning", pos = targets[1] })
		nextLightningAt = os.clock() + (phase == 2 and 4.8 or 6.5)
		nextAttackAt = os.clock() + (phase == 2 and 1.8 or 2.4)
	end

	-- Boss AI Combat Loop (smart async PathfindingService routing + leap-vault + boss-specific attack suites)
	task.spawn(function()
		local bossWps, bossWi, bossRepathAt, bossPathPending, bossLastDest = nil, 2, 0, false, nil
		local bossStuckPos, bossStuckAt, bossStuckCount = hrp.Position, os.clock(), 0
		local bossSidestepPos, bossSidestepUntil, bossLeapCd = nil, 0, 0

		while not dead and boss.Parent and hum.Health > 0 do
			local now = os.clock()
			if now < staggeredUntil then
				hum.WalkSpeed = 0
				bossWps = nil
				task.wait(0.15)
				continue
			else
				hum.WalkSpeed = (phase == 2) and def.walkP2 or def.walkP1
			end

			local target, dist = nearestSurvivor(hrp.Position, 350)
			if target and target.Character and target.Character:FindFirstChild("HumanoidRootPart") then
				local tPos = target.Character.HumanoidRootPart.Position
				local bPos = hrp.Position

				if dist > 10 then
					if now < bossSidestepUntil and bossSidestepPos then
						local sd = Vector3.new(bossSidestepPos.X - bPos.X, 0, bossSidestepPos.Z - bPos.Z).Magnitude
						if sd > 3.0 then
							hum:MoveTo(bossSidestepPos)
						else
							bossSidestepUntil = 0
							bossSidestepPos = nil
						end
					else
						if now - bossStuckAt >= 0.85 then
							local moved = Vector3.new(bPos.X - bossStuckPos.X, 0, bPos.Z - bossStuckPos.Z).Magnitude
							bossStuckPos, bossStuckAt = bPos, now
							if moved < 1.3 then
								bossStuckCount += 1
								if bossStuckCount >= 2 and now >= bossLeapCd and dist <= 75 then
									bossLeapCd = now + 3.0
									bossStuckCount = 0
									bossWps = nil
									bossRepathAt = 0
									local flatDir = Vector3.new(tPos.X - bPos.X, 0, tPos.Z - bPos.Z)
									flatDir = flatDir.Magnitude > 0.1 and flatDir.Unit or hrp.CFrame.LookVector
									hum.Jump = true
									hrp.AssemblyLinearVelocity = flatDir * (isTengu and 36 or 28) + Vector3.new(0, isTengu and 52 or 44, 0)
									playBossSfx(hrp, isTengu and "gale" or "slam")
								elseif NavHelper then
									hum.Jump = true
									bossSidestepPos = NavHelper.pickSidestep(bPos, tPos, 7.5, boss)
									bossSidestepUntil = now + 0.65
									bossWps = nil
									bossRepathAt = 0
									hum:MoveTo(bossSidestepPos)
								else
									hum.Jump = true
								end
							else
								bossStuckCount = 0
							end
						end

						local clearDirect = dist <= 22 and (not NavHelper or NavHelper.hasDirectClearance(bPos, tPos, 3.0, 3.2, boss))
						if clearDirect then
							bossWps = nil
							hum:MoveTo(tPos)
						else
							local repathGap = dist < 40 and 0.9 or 1.6
							local wantPath = (not bossWps or bossWi > #bossWps) or (now >= bossRepathAt and (not bossLastDest or (bossLastDest - tPos).Magnitude > 6))
							if wantPath and now >= bossRepathAt and not bossPathPending and NavHelper then
								bossPathPending = true
								bossRepathAt = now + repathGap
								bossLastDest = tPos
								local okReq = NavHelper.computeAsync(bPos, tPos, {
									agentRadius = 3.2,
									agentHeight = 11.0,
									canJump = true,
									exclude = boss,
									allowPartial = true,
									perimeterRadius = 7.5,
									waypointSpacing = 5,
								}, function(newWps, usedDest)
									bossPathPending = false
									if dead or not boss.Parent then return end
									if newWps and #newWps >= 2 then
										bossWps = newWps
										bossLastDest = usedDest or tPos
										local _, idx = NavHelper.pickForwardWaypoint(newWps, hrp.Position, 3.2)
										bossWi = idx
									else
										bossRepathAt = os.clock() + 0.7
									end
								end)
								if not okReq then
									bossPathPending = false
									bossRepathAt = now + 0.25
								end
							end

							if bossWps then
								while bossWi <= #bossWps do
									local wp = bossWps[bossWi]
									local wd = Vector3.new(wp.Position.X - bPos.X, 0, wp.Position.Z - bPos.Z).Magnitude
									if wd <= 4.2 and math.abs(wp.Position.Y - bPos.Y) < 6 then
										bossWi += 1
									else
										break
									end
								end
								local curWp = bossWps[bossWi]
								if curWp then
									if curWp.Action == Enum.PathWaypointAction.Jump then hum.Jump = true end
									hum:MoveTo(curWp.Position)
								else
									bossWps = nil
									hum:MoveTo(tPos)
								end
							else
								hum:MoveTo(tPos)
							end
						end
					end
				else
					bossWps = nil
					bossStuckCount = 0
					hum:MoveTo(bPos)
				end

				-- TENGU RANGED SPECIAL: Call Lightning Barrage when survivor kites at 18–62 studs!
				if isTengu and now >= nextAttackAt and now >= nextLightningAt and dist > 18 and dist <= 62 then
					local flat = Vector3.new(tPos.X, hrp.Position.Y, tPos.Z)
					hrp.CFrame = CFrame.lookAt(hrp.Position, flat)
					runTenguLightningBarrage()
				elseif now >= nextAttackAt and dist <= (isTengu and 22 or 18) then
					attackIndex += 1
					local flat = Vector3.new(tPos.X, hrp.Position.Y, tPos.Z)
					hrp.CFrame = CFrame.lookAt(hrp.Position, flat)

					if isTengu and attackIndex % 3 == 0 and now >= nextLightningAt then
						runTenguLightningBarrage()
					elseif isTengu and attackIndex % 4 == 0 then
						-- TENGU ATTACK 3: CURSED GALE SHOCKWAVE (AOE Wind Blast + Knockback)
						local galeCenter = hrp.Position
						local windup = (phase == 2) and 0.78 or 0.95
						broadcast("Telegraph", { kind = "gale", text = "CURSED GALE — MOVE BACK!", duration = windup })
						spawnGroundRingVfx(galeCenter, 18.5, windup, def.ringColor, 3.6)
						if trWindup then trWindup:Play(0.12, 1, 1.0) end
						hum.WalkSpeed = 2
						task.wait(windup)
						if trWindup and trWindup.IsPlaying then trWindup:Stop(0.08) end
						if dead or not boss.Parent or hum.Health <= 0 then break end
						if trSlam then trSlam:Play(0.06, 1, 1.2) end
						playBossSfx(hrp, "gale")
						for _, p in ipairs(Players:GetPlayers()) do
							local ch = p.Character
							local ph = ch and ch:FindFirstChild("HumanoidRootPart")
							local phum = ch and ch:FindFirstChildOfClass("Humanoid")
							if ph and phum and phum.Health > 0 then
								local d2 = (Vector2.new(ph.Position.X, ph.Position.Z) - Vector2.new(galeCenter.X, galeCenter.Z)).Magnitude
								if d2 <= 19.0 and math.abs(ph.Position.Y - galeCenter.Y) < 8 then
									local dmg = (phase == 2 and 32 or 24) * (tonumber(ch:GetAttribute("DDA_DamageScale")) or 1)
									phum:TakeDamage(dmg)
									_fireBossHitDir(phum.Parent, hrp.Position, dmg)
									local away = Vector3.new(ph.Position.X - galeCenter.X, 0, ph.Position.Z - galeCenter.Z)
									away = away.Magnitude > 0.1 and away.Unit or hrp.CFrame.LookVector
									ph.AssemblyLinearVelocity = away * 48 + Vector3.new(0, 18, 0)
								end
							end
						end
						broadcast("Impact", { kind = "gale", pos = galeCenter })
						nextAttackAt = os.clock() + (phase == 2 and 2.1 or 2.8)
					elseif not isTengu and attackIndex % 3 == 0 then
						-- SHOGUN ATTACK 2: KEGARE GROUND SLAM (AOE Shockwave)
						local slamCenter = hrp.Position
						local windup = (phase == 2) and 0.85 or 1.05
						broadcast("Telegraph", { kind = "slam", text = "KEGARE GROUND SLAM — MOVE BACK!", duration = windup })
						spawnGroundRingVfx(slamCenter, 17, windup, def.ringColor, 3.6)
						if trWindup then trWindup:Play(0.15, 1, 0.85) end
						hum.WalkSpeed = 2
						task.wait(windup)
						if trWindup and trWindup.IsPlaying then trWindup:Stop(0.08) end
						if dead or not boss.Parent or hum.Health <= 0 then break end
						if trSlam then trSlam:Play(0.08, 1, 1.1) end
						playBossSfx(hrp, "slam")
						for _, p in ipairs(Players:GetPlayers()) do
							local ch = p.Character
							local ph = ch and ch:FindFirstChild("HumanoidRootPart")
							local phum = ch and ch:FindFirstChildOfClass("Humanoid")
							if ph and phum and phum.Health > 0 then
								local d2 = (Vector2.new(ph.Position.X, ph.Position.Z) - Vector2.new(slamCenter.X, slamCenter.Z)).Magnitude
								local dy = ph.Position.Y - slamCenter.Y
								if d2 <= 17.5 and dy < 5.5 then
									local _bd1 = (phase == 2 and 34 or 26) * (tonumber(ch:GetAttribute("DDA_DamageScale")) or 1)
									phum:TakeDamage(_bd1)
									_fireBossHitDir(phum.Parent, hrp.Position, _bd1)
								end
							end
						end
						broadcast("Impact", { kind = "slam", pos = slamCenter })
						nextAttackAt = os.clock() + (phase == 2 and 2.3 or 3.0)
					else
						-- SIGNATURE PARRYABLE STRIKE (Odachi Cleave for Shogun / Storm Dash-Slash for Tengu!)
						local parried = false
						local windup = isTengu and ((phase == 2) and 0.56 or 0.68) or ((phase == 2) and 0.58 or 0.72)
						local teleMsg = isTengu and "PARRYABLE STORM DASH-SLASH [F]!" or "PARRYABLE ODACHI STRIKE [F]!"
						broadcast("Telegraph", { kind = "parry", text = teleMsg, duration = windup })
						local slashChoices = { trSlashA, trSlashB, trHeavy }
						local slashTrack = slashChoices[((attackIndex - 1) % #slashChoices) + 1] or trSlashA or trHeavy
						if slashTrack then
							slashTrack:Play(0.12, 1, 0.35)
						end
						hum.WalkSpeed = 4

						-- Open ParryServer window cleanly just before impact (works with Opus's MeleeServer ParriedAt riposte!)
						task.delay(math.max(0.05, windup - 0.40), function()
							if dead or not boss.Parent then return end
							if _G.OpenParryWindow and target and target.Parent then
								_G.OpenParryWindow(target, function()
									if dead or not boss.Parent then return end
									parried = true
									staggeredUntil = os.clock() + def.parryStagger
									hrp.AssemblyLinearVelocity = Vector3.zero
									if slashTrack and slashTrack.IsPlaying then slashTrack:Stop(0.08) end
									setMoveTrack(nil)
									if trStagger then trStagger:Play(0.06, 1, 0.9) end
									if trHurt then
										trHurt:Play(0.15, 1, 0.85)
										task.delay(def.parryStagger - 0.1, function()
											if trHurt and trHurt.IsPlaying then trHurt:Stop(0.2) end
										end)
									end
									hum:TakeDamage(def.parryDamage)
									playBossSfx(hrp, "parry")
									broadcast("Parried", { by = target.Name })
									if gameHint then
										gameHint:FireAllClients(target.Name .. " PARRIED " .. def.name .. "! STAGGERED!", "info")
									end
								end, boss)
							end
						end)

						task.wait(windup)
						if not parried and slashTrack and slashTrack.IsPlaying then
							slashTrack:AdjustSpeed(isTengu and 1.50 or 1.35)
						end
						if not parried and isTengu and not dead and boss.Parent then
							-- Storm lunge forward toward survivor!
							local dashDir = Vector3.new(tPos.X - hrp.Position.X, 0, tPos.Z - hrp.Position.Z)
							dashDir = dashDir.Magnitude > 0.1 and dashDir.Unit or hrp.CFrame.LookVector
							hrp.AssemblyLinearVelocity = dashDir * 42 + Vector3.new(0, 6, 0)
						end
						if not parried then playBossSfx(hrp, isTengu and "dashSlash" or "slash") end

						if not parried and not dead and boss.Parent and hum.Health > 0 then
							local ch = target.Character
							local ph = ch and ch:FindFirstChild("HumanoidRootPart")
							local phum = ch and ch:FindFirstChildOfClass("Humanoid")
							local hitReach = isTengu and 17.5 or 14.5
							if ph and phum and phum.Health > 0 and (ph.Position - hrp.Position).Magnitude <= hitReach then
								local baseDmg = isTengu and (phase == 2 and 38 or 30) or (phase == 2 and 42 or 34)
								local _bd2 = baseDmg * (tonumber(ch:GetAttribute("DDA_DamageScale")) or 1)
								phum:TakeDamage(_bd2)
								_fireBossHitDir(phum.Parent, hrp.Position, _bd2)
								broadcast("Impact", { kind = isTengu and "dashSlash" or "cleave", pos = ph.Position })
							end
						end
						nextAttackAt = os.clock() + (isTengu and (phase == 2 and 1.55 or 2.2) or (phase == 2 and 1.8 or 2.5))
					end
				end
			end
			task.wait(0.14)
		end
	end)
	return true, def.name, boss, hum
end

-- Hook Trigger 1: Cursed Well Ritual ProximityPrompt in CastleCourtyard (KUROGANE NO ONI)
task.spawn(function()
	local otc = ws:WaitForChild("WardDistricts", 15)
	otc = otc and otc:FindFirstChild("OldTownCastle")
	local cc = otc and otc:FindFirstChild("CastleCourtyard")
	local well = cc and cc:FindFirstChild("CursedWell")
	if well then
		local anchor = well:IsA("BasePart") and well or well:FindFirstChildWhichIsA("BasePart")
		if anchor then
			if not anchor:FindFirstChild("WellCrimsonGlow") then
				local gl = Instance.new("PointLight")
				gl.Name = "WellCrimsonGlow"; gl.Color = Color3.fromRGB(220, 26, 22)
				gl.Brightness = 2.2; gl.Range = 28; gl.Parent = anchor
			end
			local oldP = anchor:FindFirstChild("AwakenBossPrompt")
			if oldP then oldP:Destroy() end
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "AwakenBossPrompt"
			prompt.ActionText = "Awaken Kurogane no Oni"
			prompt.ObjectText = "Cursed Well (RAID BOSS)"
			prompt.HoldDuration = 1.6
			prompt.MaxActivationDistance = 12
			prompt.RequiresLineOfSight = false
			prompt.Parent = anchor

			prompt.Triggered:Connect(function(plr)
				if activeBoss and activeBoss.Parent then
					if gameHint then gameHint:FireClient(plr, "A Raid Boss is already awakened!", "locked") end
					return
				end
				local cdLeft = WELL_COOLDOWN - (os.clock() - lastSpawnTime)
				if cdLeft > 0 then
					if gameHint then gameHint:FireClient(plr, ("The Cursed Well is dormant (%ds remaining)."):format(math.ceil(cdLeft)), "locked") end
					return
				end
				spawnBoss(anchor.Position + Vector3.new(12, 0, 0), plr.Name, "Shogun")
			end)
		end
	end
end)

-- Hook Trigger 2: Tengu Storm Altar ProximityPrompt in Kamikawa SakuraPark (YOMI NO DAITENGU)
task.spawn(function()
	local wd = ws:WaitForChild("WardDistricts", 15)
	local kam = wd and wd:FindFirstChild("Kamikawa")
	local park = kam and kam:FindFirstChild("SakuraPark")
	local altar = park and park:FindFirstChild("TenguStormAltar")
	if altar then
		local anchor = altar:FindFirstChild("StormCore") or altar.PrimaryPart or altar:FindFirstChildWhichIsA("BasePart")
		if anchor then
			local oldP = anchor:FindFirstChild("AwakenTenguPrompt")
			if oldP then oldP:Destroy() end
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "AwakenTenguPrompt"
			prompt.ActionText = "Ring Storm Bell"
			prompt.ObjectText = "Tengu Storm Altar (RAID BOSS)"
			prompt.HoldDuration = 1.6
			prompt.MaxActivationDistance = 13
			prompt.RequiresLineOfSight = false
			prompt.Parent = anchor

			prompt.Triggered:Connect(function(plr)
				if activeBoss and activeBoss.Parent then
					if gameHint then gameHint:FireClient(plr, "A Raid Boss is already awakened!", "locked") end
					return
				end
				local cdLeft = WELL_COOLDOWN - (os.clock() - lastSpawnTime)
				if cdLeft > 0 then
					if gameHint then gameHint:FireClient(plr, ("The Storm Bell is silent (%ds remaining)."):format(math.ceil(cdLeft)), "locked") end
					return
				end
				spawnBoss(anchor.Position + Vector3.new(0, 0, 14), plr.Name, "Tengu")
			end)
		end
	end
end)

-- Hook Trigger 3: Automatic Boss Awakening when an Extraction is called (Survival only; Campaign spawns its own scripted Raid Bosses!)
task.spawn(function()
	local PlaceConfig = require(Modules:WaitForChild("PlaceConfig"))
	while not hasAutoSpawned do
		task.wait(2.5)
		if ws:GetAttribute(PlaceConfig.MODE_ATTRIBUTE) == "Campaign" or ws:GetAttribute(PlaceConfig.MODE_ATTRIBUTE) == "Endless" then continue end
		local ep = ws:FindFirstChild("ExtractionPoints")
		if ep and not (activeBoss and activeBoss.Parent) then
			for _, pt in ipairs(ep:GetChildren()) do
				local st = pt:GetAttribute("State") or pt:GetAttribute("Active")
				if st == "Called" or st == "Inbound" or st == true then
					hasAutoSpawned = true
					local p = pt:IsA("Model") and pt:GetPivot().Position or (pt:IsA("BasePart") and pt.Position or Vector3.new(279, 3, 180))
					spawnBoss(p + Vector3.new(-42, 2, -25), "Extraction", "Random")
					break
				end
			end
		end
	end
end)

_G.SpawnWardBoss = spawnBoss
_G.TLN_SpawnCampaignBoss = function(bossId, pos, opts)
	opts = type(opts) == "table" and opts or {}
	opts.force = true
	return spawnBoss(pos, "Campaign", bossId, opts)
end
_G.GetActiveWardBoss = function() return activeBoss end
print("[BossService] Active — Kurogane no Oni (Castle Well) & Yomi no Daitengu (Sakura Park Storm Altar) ready.")

-- Tokoyo Death Highway milestone boss hook (20 km Shogun, 40 km Tengu, 80 km Barrier Zero)
do
	local spawnBossHook = Hooks:FindFirstChild("SpawnBoss") or Instance.new("BindableEvent")
	spawnBossHook.Name = "SpawnBoss"
	spawnBossHook.Parent = Hooks
	spawnBossHook.Event:Connect(function(bossId, pos)
		if typeof(pos) == "Vector3" then
			spawnBoss(pos, "Highway", tostring(bossId or "Shogun"), { force = true })
		end
	end)
end

-- (road 1) Dec 24 2026
