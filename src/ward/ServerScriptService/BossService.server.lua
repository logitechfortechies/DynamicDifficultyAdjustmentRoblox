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

-- BossService (server, Shimokawa Ward)
-- Signature R6 Raid Boss: KUROGANE NO ONI (Corrupted Samurai Shogun of Shimokawa Castle).
-- Awakening triggers:
--   1. Hold E at the Cursed Well in CastleCourtyard ("DISTURB THE CURSED WELL")
--   2. Automatically awakens if players trigger an Extraction while no boss has spawned yet
-- Features: Full R6 locomotion, Phase II Enrage (<50% HP), telegraphed PARRYABLE Odachi Cleave
--           wired into ParryServer (_G.OpenParryWindow), Kegare Ground Slam shockwave,
--           high-value TaintedSpecimen + Kegare drop cluster, Yen/XP rewards & Shogun Slayer unlock.

local Players = game:GetService("Players")
local RS      = game:GetService("ReplicatedStorage")
local SS      = game:GetService("ServerStorage")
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
local shogunTpl = bossTemplates:WaitForChild("Boss_KuroganeNoOni")

local BOSS_NAME = "KUROGANE NO ONI"
local BOSS_TITLE = "CURSED SHOGUN OF SHIMOKAWA"
local WELL_COOLDOWN = 240 -- 4 min cooldown between ritual summons

local activeBoss = nil
local lastSpawnTime = -999
local hasAutoSpawned = false

local function broadcast(action, payload)
	bossRem:FireAllClients(action, payload)
end

-- Verified 3D spatial combat SFX (ProSoundEffects IDs; replaced old RE4 baseplate grunt)
local BOSS_ROARS = {
	"rbxassetid://9113987603", -- ProSoundEffects Giant Monster Roars 1
	"rbxassetid://9113980319", -- ProSoundEffects Giant Monster Roar Growl 1
	"rbxassetid://9113980644", -- ProSoundEffects Giant Monster Roar Growl 4
}
local BOSS_SFX = {
	roar  = { ids = BOSS_ROARS,                    speed = 0.78, vol = 1.85, maxDist = 240 },
	slash = { id = "rbxassetid://9120972444",      speed = 0.68, vol = 1.25, maxDist = 110 },
	slam  = { id = "rbxassetid://9114589313",      speed = 0.58, vol = 1.65, maxDist = 180 },
	parry = { id = "rbxassetid://9120972321",      speed = 1.45, vol = 1.4, maxDist = 110 },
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

local function spawnRewardDrops(pos)
	local itemsFolder = ws:FindFirstChild("Items")
	local itemTpls = SS:FindFirstChild("ItemTemplates")
	if not itemsFolder or not itemTpls then return end
	local drops = {
		{ id = "TaintedSpecimen", qty = 1 },
		{ id = "TaintedSpecimen", qty = 1 },
		{ id = "TaintedSpecimen", qty = 1 },
		{ id = "Kegare", qty = 3 },
		{ id = "Kegare", qty = 2 },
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

local function spawnGroundSlamVfx(pos, radius, duration)
	local ring = Instance.new("Part")
	ring.Name = "BossSlamTelegraph"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.25, radius * 2, radius * 2)
	ring.CFrame = CFrame.new(pos.X, pos.Y - 3.6, pos.Z) * CFrame.Angles(0, 0, math.rad(90))
	ring.Color = Color3.fromRGB(220, 28, 22)
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.55
	ring.Anchored = true; ring.CanCollide = false; ring.CanQuery = false; ring.CanTouch = false
	ring.Parent = ws
	task.delay(duration, function()
		if ring.Parent then ring:Destroy() end
	end)
	return ring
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

local function spawnBoss(spawnPos, triggerName)
	if activeBoss and activeBoss.Parent then return false end
	lastSpawnTime = os.clock()

	local enemiesFolder = ws:FindFirstChild("Enemies") or ws
	local boss = shogunTpl:Clone()
	boss.Name = "Boss_KuroganeNoOni"
	boss.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

	local deployed = 0
	for _, p in ipairs(Players:GetPlayers()) do
		if p:GetAttribute("InGame") == true then deployed += 1 end
	end
	local playerCount = math.max(1, deployed)
	local ddaScale = (_G.TLN_DDA and _G.TLN_DDA.squadScale and _G.TLN_DDA.squadScale()) or 1
	local maxHP = math.floor((2600 + (playerCount - 1) * 750) * math.clamp(ddaScale, 0.75, 1.35) + 0.5)
	local hum = boss:FindFirstChildOfClass("Humanoid")
	local hrp = boss:FindFirstChild("HumanoidRootPart")

	-- Remove any legacy Animate script so our smooth R6 Player animation controller owns all 6 R6 joints
	for _, sc in ipairs(boss:GetChildren()) do
		if sc:IsA("BaseScript") and sc.Name:lower():find("animate") then sc:Destroy() end
	end

	hum.MaxHealth = maxHP
	hum.Health = maxHP
	hum.WalkSpeed = 14.5
	hum.JumpPower = 62
	boss:PivotTo(CFrame.new(spawnPos + Vector3.new(0, 6, 0)))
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

	local phase = 1
	local staggeredUntil = 0
	local nextAttackAt = os.clock() + 2.2
	local attackIndex = 0
	local dead = false

	hum.Running:Connect(function(speed)
		if dead or os.clock() < staggeredUntil then
			setMoveTrack(nil)
			return
		end
		if speed > 1.5 then
			if phase == 2 and trSprint then
				setMoveTrack(trSprint, math.clamp(speed / 19, 0.75, 1.15))
			elseif trWalk then
				setMoveTrack(trWalk, math.clamp(speed / 16, 0.7, 1.1))
			end
		else
			setMoveTrack(nil)
		end
	end)

	broadcast("Spawn", { name = BOSS_NAME, title = BOSS_TITLE, hp = maxHP, maxHp = maxHP, phase = 1 })
	playBossSfx(hrp, "roar")
	if gameHint then
		gameHint:FireAllClients(BOSS_NAME .. " HAS AWAKENED! Prepare to parry or fall back!", "danger")
	end

	-- Health replication loop + Phase II check
	hum.HealthChanged:Connect(function(hp)
		if dead then return end
		if phase == 1 and hp <= maxHP * 0.5 and hp > 0 then
			phase = 2
			hum.WalkSpeed = 18.5
			playBossSfx(hrp, "roar")
			broadcast("Phase", { phase = 2, hp = hp, maxHp = maxHP })
			if gameHint then
				gameHint:FireAllClients(BOSS_NAME .. " ENTERS PHASE II — KEGARE UNLEASHED!", "danger")
			end
			-- Summon 2 corrupted retainers with active EnemyBrain AI via ZombieRoundDirector
			for i, zname in ipairs({ "Anom_Soldier", "Anom_Brute" }) do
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
		broadcast("Health", { hp = math.max(0, hp), maxHp = maxHP, phase = phase })
	end)

	hum.Died:Connect(function()
		if dead then return end
		dead = true
		activeBoss = nil
		local deathPos = hrp and hrp.Position or spawnPos
		broadcast("Defeated", { name = BOSS_NAME })
		spawnRewardDrops(deathPos)

		local addYen = Hooks:FindFirstChild("AddYen")
		local addXP  = Hooks:FindFirstChild("AddXP")
		for _, p in ipairs(Players:GetPlayers()) do
			p:SetAttribute("UnlockedTitle_ShogunSlayer", true)
			if addYen then addYen:Fire(p, 3500) end
			if addXP  then addXP:Fire(p, 600, "BOSS SLAIN") end
		end
		if gameHint then
			gameHint:FireAllClients(BOSS_NAME .. " VANQUISHED! +¥3,500 & Shogun Slayer Title unlocked — collect dropped specimens!", "info")
		end
		task.delay(14, function()
			if boss and boss.Parent then boss:Destroy() end
		end)
	end)

	-- Boss AI Combat Loop (with smart async PathfindingService routing + Oni car/obstacle leap-vault)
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
				hum.WalkSpeed = (phase == 2) and 18.5 or 14.5
			end

			local target, dist = nearestSurvivor(hrp.Position, 350)
			if target and target.Character and target.Character:FindFirstChild("HumanoidRootPart") then
				local tPos = target.Character.HumanoidRootPart.Position
				local bPos = hrp.Position

				if dist > 10 then
					-- Active sidestep around a parked car / barrier
					if now < bossSidestepUntil and bossSidestepPos then
						local sd = Vector3.new(bossSidestepPos.X - bPos.X, 0, bossSidestepPos.Z - bPos.Z).Magnitude
						if sd > 3.0 then
							hum:MoveTo(bossSidestepPos)
						else
							bossSidestepUntil = 0
							bossSidestepPos = nil
						end
					else
						-- Stuck check (0.85s): sidestep or Oni Vault Leap over parked vehicles!
						if now - bossStuckAt >= 0.85 then
							local moved = Vector3.new(bPos.X - bossStuckPos.X, 0, bPos.Z - bossStuckPos.Z).Magnitude
							bossStuckPos, bossStuckAt = bPos, now
							if moved < 1.3 then
								bossStuckCount += 1
								if bossStuckCount >= 2 and now >= bossLeapCd and dist <= 70 then
									-- Oni Vault Leap over parked cars / street barriers
									bossLeapCd = now + 3.2
									bossStuckCount = 0
									bossWps = nil
									bossRepathAt = 0
									local flatDir = Vector3.new(tPos.X - bPos.X, 0, tPos.Z - bPos.Z)
									flatDir = flatDir.Magnitude > 0.1 and flatDir.Unit or hrp.CFrame.LookVector
									hum.Jump = true
									hrp.AssemblyLinearVelocity = flatDir * 28 + Vector3.new(0, 44, 0)
									playBossSfx(hrp, "slam")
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

						-- Direct charge ONLY if unobstructed by parked cars / walls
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

				if now >= nextAttackAt and dist <= 18 then
					attackIndex += 1
					-- Face target sharply
					local flat = Vector3.new(tPos.X, hrp.Position.Y, tPos.Z)
					hrp.CFrame = CFrame.lookAt(hrp.Position, flat)

					if attackIndex % 3 == 0 then
						-- ATTACK 2: KEGARE GROUND SLAM (AOE Shockwave — smooth Charge Windup -> Heat Stomp!)
						local slamCenter = hrp.Position
						local windup = (phase == 2) and 0.85 or 1.05
						broadcast("Telegraph", { kind = "slam", text = "KEGARE GROUND SLAM — MOVE BACK!", duration = windup })
						spawnGroundSlamVfx(slamCenter, 17, windup)
						if trWindup then trWindup:Play(0.15, 1, 0.85) end
						hum.WalkSpeed = 2
						task.wait(windup)
						if trWindup and trWindup.IsPlaying then trWindup:Stop(0.08) end
						if dead or not boss.Parent or hum.Health <= 0 then break end
						if trSlam then trSlam:Play(0.08, 1, 1.1) end
						playBossSfx(hrp, "slam")
						-- Deal AOE shockwave damage to grounded players inside radius
						for _, p in ipairs(Players:GetPlayers()) do
							local ch = p.Character
							local ph = ch and ch:FindFirstChild("HumanoidRootPart")
							local phum = ch and ch:FindFirstChildOfClass("Humanoid")
							if ph and phum and phum.Health > 0 then
								local d2 = (Vector2.new(ph.Position.X, ph.Position.Z) - Vector2.new(slamCenter.X, slamCenter.Z)).Magnitude
								local dy = ph.Position.Y - slamCenter.Y
								if d2 <= 17.5 and dy < 5.5 then
									local _bd1 = math.max(1, math.floor((phase == 2 and 34 or 26) * (tonumber(ch:GetAttribute("DDA_DamageScale")) or 1) + 0.5)); phum:TakeDamage(_bd1); _fireBossHitDir(phum.Parent, hrp.Position, _bd1)
								end
							end
						end
						broadcast("Impact", { kind = "slam", pos = slamCenter })
						nextAttackAt = os.clock() + (phase == 2 and 2.3 or 3.0)
					else
						-- ATTACK 1: TELEGRAPHED ODACHI CLEAVE (PARRYABLE — smooth R6 2H Player Slash animations!)
						local parried = false
						local windup = (phase == 2) and 0.58 or 0.72
						broadcast("Telegraph", { kind = "parry", text = "PARRYABLE ODACHI STRIKE [F]!", duration = windup })
						local slashChoices = { trSlashA, trSlashB, trHeavy }
						local slashTrack = slashChoices[((attackIndex - 1) % #slashChoices) + 1] or trSlashA or trHeavy
						if slashTrack then
							-- Slow dramatic windup first, then snap into full-speed strike!
							slashTrack:Play(0.12, 1, 0.35)
						end
						hum.WalkSpeed = 4

						-- Open ParryServer window cleanly just before impact!
						task.delay(math.max(0.05, windup - 0.40), function()
							if dead or not boss.Parent then return end
							if _G.OpenParryWindow and target and target.Parent then
								_G.OpenParryWindow(target, function()
									if dead or not boss.Parent then return end
									parried = true
									staggeredUntil = os.clock() + 2.8
									if slashTrack and slashTrack.IsPlaying then slashTrack:Stop(0.08) end
									setMoveTrack(nil)
									if trStagger then trStagger:Play(0.06, 1, 0.9) end
									if trHurt then
										trHurt:Play(0.15, 1, 0.85)
										task.delay(2.7, function()
											if trHurt and trHurt.IsPlaying then trHurt:Stop(0.2) end
										end)
									end
									hum:TakeDamage(280)
									playBossSfx(hrp, "parry")
									broadcast("Parried", { by = target.Name })
									if gameHint then
										gameHint:FireAllClients(target.Name .. " PARRIED " .. BOSS_NAME .. "! STAGGERED!", "info")
									end
								end, boss)
							end
						end)

						task.wait(windup)
						if not parried and slashTrack and slashTrack.IsPlaying then
							slashTrack:AdjustSpeed(1.35)
						end
						if not parried then playBossSfx(hrp, "slash") end

						if not parried and not dead and boss.Parent and hum.Health > 0 then
							local ch = target.Character
							local ph = ch and ch:FindFirstChild("HumanoidRootPart")
							local phum = ch and ch:FindFirstChildOfClass("Humanoid")
							if ph and phum and phum.Health > 0 and (ph.Position - hrp.Position).Magnitude <= 14.5 then
								local _bd2 = math.max(1, math.floor((phase == 2 and 42 or 34) * (tonumber(ch:GetAttribute("DDA_DamageScale")) or 1) + 0.5)); phum:TakeDamage(_bd2); _fireBossHitDir(phum.Parent, hrp.Position, _bd2)
								broadcast("Impact", { kind = "cleave", pos = ph.Position })
							end
						end
						nextAttackAt = os.clock() + (phase == 2 and 1.8 or 2.5)
					end
				end
			end
			task.wait(0.14)
		end
	end)
	return true
end

-- Hook Trigger 1: Cursed Well Ritual ProximityPrompt in CastleCourtyard
task.spawn(function()
	local otc = ws:WaitForChild("WardDistricts", 15)
	otc = otc and otc:FindFirstChild("OldTownCastle")
	local cc = otc and otc:FindFirstChild("CastleCourtyard")
	local well = cc and cc:FindFirstChild("CursedWell")
	if well then
		local anchor = well:IsA("BasePart") and well or well:FindFirstChildWhichIsA("BasePart")
		if anchor then
			-- Eerie glowing crimson mist light inside the Cursed Well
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
					if gameHint then gameHint:FireClient(plr, BOSS_NAME .. " is already awakened!", "locked") end
					return
				end
				local cdLeft = WELL_COOLDOWN - (os.clock() - lastSpawnTime)
				if cdLeft > 0 then
					if gameHint then gameHint:FireClient(plr, ("The Cursed Well is dormant (%ds remaining)."):format(math.ceil(cdLeft)), "locked") end
					return
				end
				spawnBoss(anchor.Position + Vector3.new(12, 0, 0), plr.Name)
			end)
		end
	end
end)

-- Hook Trigger 2: Automatic Boss Awakening when an Extraction is called (once per server run if dormant)
task.spawn(function()
	while not hasAutoSpawned do
		task.wait(2.5)
		local ep = ws:FindFirstChild("ExtractionPoints")
		if ep and not (activeBoss and activeBoss.Parent) then
			for _, pt in ipairs(ep:GetChildren()) do
				local st = pt:GetAttribute("State") or pt:GetAttribute("Active")
				if st == "Called" or st == "Inbound" or st == true then
					hasAutoSpawned = true
					local p = pt:IsA("Model") and pt:GetPivot().Position or (pt:IsA("BasePart") and pt.Position or Vector3.new(279, 3, 180))
					spawnBoss(p + Vector3.new(-42, 2, -25), "Extraction")
					break
				end
			end
		end
	end
end)

_G.SpawnWardBoss = spawnBoss
print("[BossService] Active — Kurogane no Oni (R6 Raid Boss) ready at Cursed Well & Extraction.")
