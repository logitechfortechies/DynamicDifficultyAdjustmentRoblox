local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remotes = ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Remotes")
local modules = ReplicatedStorage.HorrorGame:WaitForChild("Modules")
local ItemRegistry    = require(modules:WaitForChild("ItemRegistry"))
local ServerInventory = require(modules:WaitForChild("ServerInventory"))
local WeaponUpgrades  = require(modules:WaitForChild("WeaponUpgrades"))
local Attach = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("WeaponAttachments"))
local Brains = require(modules:WaitForChild("EnemyBrain")) -- (real weapons)
local Launcher = require(game:GetService("ServerScriptService"):WaitForChild("LauncherServer")) -- the 84mm
local Body = require(modules:WaitForChild("BodyHealth")) -- head, body, arms and legs
local perkMem = {} -- player -> { [weaponId] = { shot = time, streak = n, hit = time } }
game:GetService("Players").PlayerRemoving:Connect(function(p) perkMem[p] = nil end)
local Abilities = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("WeaponAbilities"))

local fireWeaponEvent = remotes:FindFirstChild("FireWeapon") or Instance.new("RemoteEvent")
fireWeaponEvent.Name = "FireWeapon"
fireWeaponEvent.Parent = remotes

local hitEffectEvent = remotes:FindFirstChild("HitEffect") or Instance.new("RemoteEvent")
hitEffectEvent.Name = "HitEffect"
hitEffectEvent.Parent = remotes

-- Shooter-only hit confirmation (hit marker, damage number, kill ping on the client).
local hitConfirmEvent = remotes:FindFirstChild("HitConfirm") or Instance.new("RemoteEvent")
hitConfirmEvent.Name = "HitConfirm"
hitConfirmEvent.Parent = remotes

-- Everyone else sees / hears your shots (Dec 11 2026): muzzle flash, light, 3D gunshot, tracer and
-- a kick on your server-built gun (WeaponDisplayService), drawn by RemoteWeaponPose on their screens.
-- Unreliable: a dropped flash costs nothing. The shooter draws their own (WeaponController).
local weaponFxEvent = remotes:FindFirstChild("WeaponFx")
if weaponFxEvent and not weaponFxEvent:IsA("UnreliableRemoteEvent") then weaponFxEvent:Destroy() weaponFxEvent = nil end
if not weaponFxEvent then
	weaponFxEvent = Instance.new("UnreliableRemoteEvent")
	weaponFxEvent.Name = "WeaponFx"
	weaponFxEvent.Parent = remotes
end
-- Favour the shooter (Dec 11 2026): the client sends what its round hit on ITS screen (payload
-- hitPart / hitPos). An anomaly on the move is a little further on by the time a shot arrives, so a
-- server re-trace missed shots that had plainly landed. For a single-shot gun the claim is used when
-- it checks out: on the client's ray, within range, on (or just behind, for a moving target) the
-- part it names, and nothing solid between the muzzle and the point. Otherwise the server traces.
local Stance = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Stance"))
local claimParams = RaycastParams.new()
claimParams.FilterType = Enum.RaycastFilterType.Exclude
local function validateClaim(char, origin, dir, range, part, pos)
	if not part:IsA("BasePart") or not part:IsDescendantOf(workspace) or part:IsDescendantOf(char) then return nil end
	local rel = pos - origin
	local along = rel:Dot(dir)
	if along < 0 or along > range + 1 then return nil end
	if (rel - dir * along).Magnitude > 1 then return nil end
	local lp = part.CFrame:PointToObjectSpace(pos)
	local slack = 1.25 + math.clamp(part.AssemblyLinearVelocity.Magnitude * 0.4, 0, 8)
	local h = part.Size / 2
	if math.abs(lp.X) > h.X + slack or math.abs(lp.Y) > h.Y + slack or math.abs(lp.Z) > h.Z + slack then return nil end
	-- line of sight through the static world only (characters and anomalies move, so they don't count)
	local ignore = { char }
	local target = part:FindFirstAncestorOfClass("Model")
	if target and target:FindFirstChildOfClass("Humanoid") then table.insert(ignore, target) end
	for _, n in ipairs({ "Enemies", "Allies" }) do
		local f = workspace:FindFirstChild(n)
		if f then table.insert(ignore, f) end
	end
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then table.insert(ignore, p.Character) end
	end
	claimParams.FilterDescendantsInstances = ignore
	if along > 1 and workspace:Raycast(origin, dir * (along - 0.75), claimParams) then return nil end
	return { Instance = part, Position = pos, Normal = -dir }
end

local FX_RANGE = 650
local function broadcastShot(shooter, weaponId, origin, endPos)
	if typeof(endPos) ~= "Vector3" then return end
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= shooter then
			local c = p.Character
			local r = c and c.PrimaryPart
			if r and (r.Position - origin).Magnitude <= FX_RANGE then
				weaponFxEvent:FireClient(p, shooter, weaponId, endPos)
			end
		end
	end
end

local lastShotByPlayer = {}
local DEFAULT_RANGE    = 250
local MIN_FIRE_INTERVAL = 0.05 -- hard floor for any gun (fastest: the tuned SMG, ~16/s)
local FIRE_TOLERANCE    = 1.25 -- network jitter: shots may arrive this much faster than the gun fires
local FIRE_BURST        = 2
local EXTRA_PELLET      = 0.4  -- every pellet after the first on the same target adds 40% of its damage
-- deployed survivors can shoot each other only when PlaceConfig.PVP is on (melee
-- too: MeleeServer). Off = co-op, which public match servers need.
local FRIENDLY_FIRE = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("PlaceConfig")).PVP == true
local DEBUG_HITS = false    -- print every hit / crit to the server log

local DEFAULT_CRIT_ZONES = {
	head = true,
	leg  = true,
}

local hitStreaks = {}

-- Per weapon fire rate (token bucket): a gun can't shoot faster than its own
-- (upgraded) fire rate, whatever the client sends.
local fireBuckets = {}
local ammoTrack = {}
local function isFiniteVec(v)
	return typeof(v) == "Vector3"
		and v.X == v.X and v.Y == v.Y and v.Z == v.Z
		and math.abs(v.X) < 1e6 and math.abs(v.Y) < 1e6 and math.abs(v.Z) < 1e6
end
local function allowAmmo(player, weaponId, ammoId, magSize)
	if type(ammoId) ~= "string" then return true end
	local pt = ammoTrack[player]
	if not pt then pt = {}; ammoTrack[player] = pt end
	local cur = ServerInventory.GetTotalQuantity(player, ammoId) or 0
	local t = pt[weaponId]
	if not t then
		t = { shots = 0, last = cur }
		pt[weaponId] = t
	elseif cur < t.last then
		t.shots = 0
		t.last = cur
	elseif cur > t.last then
		t.last = cur
	end
	t.shots += 1
	local limit = math.max(1, tonumber(magSize) or 12) + 4
	if t.shots > limit then
		if cur <= 0 then return false end
		ServerInventory.RemoveById(player, ammoId, 1)
		t.last = math.max(0, cur - 1)
	end
	return true
end
local function allowShot(player, weaponId, rate)
	local now = os.clock()
	local pb = fireBuckets[player]
	if not pb then pb = {}; fireBuckets[player] = pb end
	local b = pb[weaponId]
	if not b then b = { tokens = FIRE_BURST, last = now }; pb[weaponId] = b end
	b.tokens = math.min(FIRE_BURST, b.tokens + (now - b.last) * rate * FIRE_TOLERANCE)
	b.last = now
	if b.tokens < 1 then return false end
	b.tokens -= 1
	return true
end

local function isPlayerGrabbed(player)
	if _G.GrabbedPlayers and _G.GrabbedPlayers[player] then return true end
	local char = player.Character
	return player:GetAttribute("IsGrabbed") == true
		or (char and char:GetAttribute("IsGrabbed") == true)
end

local function getHitStreak(enemyModel, zone)
	if not hitStreaks[enemyModel] then hitStreaks[enemyModel] = {} end
	return hitStreaks[enemyModel][zone] or 0
end

local function incrementHitStreak(enemyModel, zone)
	if not hitStreaks[enemyModel] then hitStreaks[enemyModel] = {} end
	hitStreaks[enemyModel][zone] = (hitStreaks[enemyModel][zone] or 0) + 1
	return hitStreaks[enemyModel][zone]
end

local function resetHitStreak(enemyModel, zone)
	if hitStreaks[enemyModel] then
		hitStreaks[enemyModel][zone] = 0
	end
end

local function watchEnemy(model)
	model.AncestryChanged:Connect(function()
		if not model.Parent then
			hitStreaks[model] = nil
		end
	end)
end

-- the Sanctuary range (RangeService): its targets and practice anomalies
local function onRangeTarget(model)
	local lobby = workspace:FindFirstChild("Lobby")
	local range = lobby and lobby:FindFirstChild("Range")
	return range ~= nil and model:IsDescendantOf(range)
end

local function getCharacterHumanoid(instance)
	if not instance then return nil, nil end
	local model = instance:FindFirstAncestorOfClass("Model")
	if not model then return nil, nil end
	return model:FindFirstChildOfClass("Humanoid"), model
end

local function getZone(partName, hitPart)
	local lname = partName:lower()
	if lname == "head" then return "head"
	elseif lname == "torso" or lname == "humanoidrootpart" then return "torso"
	elseif lname:find("arm") then return "arm"
	elseif lname:find("leg") then return "leg"
	elseif lname == "handle" then

		if hitPart then
			local accessory = hitPart.Parent
			local char = accessory and accessory.Parent
			if char then
				local head = char:FindFirstChild("Head")
				if head and (hitPart.Position - head.Position).Magnitude < 1.5 then
					return "head"
				end
			end
		end
		return "torso"
	else return "torso" end
end

local defaults = {
	head  = 3.5,
	torso = 1.0,
	arm   = 0.75,
	leg   = 0.75,
}

fireWeaponEvent.OnServerEvent:Connect(function(player, payload)
	if type(payload) ~= "table" then return end
	-- The lobby is a safe zone: only players deployed in Survival can hurt anything,
	-- except on the Sanctuary range's firing line (RangeService sets InRange),
	-- where only the range's own targets and practice anomalies take hits.
	local rangeOnly = player:GetAttribute("InGame") ~= true
	if rangeOnly and player:GetAttribute("InRange") ~= true then return end
	if player.Character and player.Character:GetAttribute("Downed") == true then return end
	if isPlayerGrabbed(player) then return end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return end

	local origin    = payload.origin
	local direction = payload.direction
	local aimPoint  = payload.aimPoint
	if not isFiniteVec(origin) or not isFiniteVec(direction) then return end
	if direction.Magnitude < 0.001 then return end
	if aimPoint ~= nil and not isFiniteVec(aimPoint) then aimPoint = nil end

	-- Weapon stats come from ItemRegistry on the server. The client only says
	-- which weapon it fired, and it must actually own that weapon.
	if type(payload.weaponId) ~= "string" then return end
	local stats = ItemRegistry.get(payload.weaponId)
	if not stats or not stats.isWeapon then return end
	if ServerInventory.GetTotalQuantity(player, payload.weaponId) < 1 then return end
	local skinId = tostring(player:GetAttribute("WeaponSkin_" .. payload.weaponId) or "Standard")

	-- the player's gunsmith tune-ups (WeaponUpgrades) on top of the stock stats
	local tuned  = WeaponUpgrades.forPlayer(player, payload.weaponId, stats)
	local range  = math.clamp(tonumber(stats.range)  or DEFAULT_RANGE, 20, 1200)
	local damage = math.clamp(tonumber(tuned.damage) or 45, 1, 1000)
	local ragdollForce = math.clamp(tonumber(stats.ragdollForce) or 18, 0, 200)

	-- (Dec 23 2026) weapon abilities (WeaponAbilityServer) -- (arms patch)
	local tNow = workspace:GetServerTimeNow()
	local ab = Abilities[payload.weaponId]
	local storm = ab ~= nil and ab.id == "Storm" and (tonumber(player:GetAttribute("StormUntil")) or 0) > tNow
	if ab and ab.id == "Ghost" and (tonumber(player:GetAttribute("GhostUntil")) or 0) > tNow then damage *= ab.damage or 2 end
	-- (Dec 24 2026) one perk per weapon (WeaponRealism) and the parts on it (WeaponAttachments)
	local perk, mods = stats.perk or {}, Attach.mods(player, payload.weaponId)
	local pm = perkMem[player]
	if not pm then pm = {} perkMem[player] = pm end
	local mem = pm[payload.weaponId]
	if not mem then mem = { shot = 0, streak = 0, hit = 0 } pm[payload.weaponId] = mem end
	if perk.wait and tNow - mem.shot >= perk.wait then damage *= perk.mult or 1.5 end
	if perk.step then
		if tNow - mem.hit > (perk.hold or 1.5) then mem.streak = 0 end
		damage *= 1 + math.min(perk.cap or 0.5, perk.step * mem.streak)
	end
	local floored, landed = {}, false
	local fall = type(stats.falloff) == "table" and stats.falloff or nil -- { from, to, what is left }: subsonic rounds drop off

	local critChance = math.clamp(tonumber(stats.critChance) or 0, 0, 1)

	local critZonesLookup = DEFAULT_CRIT_ZONES
	if type(stats.critZones) == "table" and #stats.critZones > 0 then
		critZonesLookup = {}
		for _, zone in ipairs(stats.critZones) do
			if type(zone) == "string" then
				critZonesLookup[zone:lower()] = true
			end
		end
	end

	local now = os.clock()
	local last = lastShotByPlayer[player] or 0
	if now - last < MIN_FIRE_INTERVAL then return end
	if not allowShot(player, payload.weaponId, math.clamp(tonumber(tuned.fireRate) or 3, 0.2, 20)) then return end
	if not rangeOnly and not storm and not allowAmmo(player, payload.weaponId, stats.ammoId, tuned.magazineSize or stats.magazineSize) then return end
	lastShotByPlayer[player] = now
	mem.shot = tNow
	do
		local c, t = player.Character, workspace:GetServerTimeNow()
		if c and t - (tonumber(c:GetAttribute("ShotAt")) or 0) > 0.5 then c:SetAttribute("ShotAt", t) end
	end

	-- Only shots that actually go off make noise (feeds the horde meter).
	if _G.ReportEnemyNoise and stats.silent ~= true then
		_G.ReportEnemyNoise(origin, math.clamp((tonumber(stats.loud) or range) * 0.45, 55, 160) * (mods and mods.noise or 1))
	end

	local eyePos = root.CFrame * (Stance.HEAD[Stance.of(char)] + Vector3.new(Stance.lean(char) * Stance.LEAN, 0, 0)) -- where the head is: standing, on a knee, on the belly
	local originBlocked = false
	if (origin - eyePos).Magnitude > 0.25 then
		local checkParams = RaycastParams.new()
		checkParams.FilterType = Enum.RaycastFilterType.Exclude
		checkParams.FilterDescendantsInstances = { char }
		checkParams.RespectCanCollide = true
		local wall = workspace:Raycast(eyePos, origin - eyePos, checkParams)
		if wall then originBlocked = true end
	end
	local originOk = not originBlocked and (origin - root.Position).Magnitude <= 6 -- favour-the-shooter needs a trusted muzzle
	if originBlocked or (origin - root.Position).Magnitude > 6 then
		origin = eyePos
		if typeof(aimPoint) == "Vector3" then
			local corrected = aimPoint - origin
			if corrected.Magnitude > 0.01 then direction = corrected.Unit end
		end
	end

	if stats.launcher then -- a shell, not a bullet: it flies and blows up (LauncherServer)
		Launcher.fire(player, char, origin, direction.Unit, stats, damage)
		return
	end
	local pellets   = math.clamp(math.floor(tonumber(stats.pellets) or 1), 1, 20)
	-- (Dec 11 2026) only a pellet pattern spreads here. A single-shot gun's spread is already in the
	-- cone the client fired through (and drew on the crosshair); adding it again made shots stray unseen.
	local spreadDeg = pellets > 1 and math.clamp(tonumber(stats.spread) or 0, 0, 45) or 0
	local spreadRad = math.rad(spreadDeg)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = Stance.boxes({ char }, char)
	params.FilterDescendantsInstances = ignore

	local wm = (type(stats.hitMultipliers) == "table") and stats.hitMultipliers or {}

	local function applySpread(baseDir, spreadRadians)
		if spreadRadians <= 0 then return baseDir end
		local right = baseDir:Cross(Vector3.new(0, 1, 0))
		if right.Magnitude < 0.01 then right = baseDir:Cross(Vector3.new(1, 0, 0)) end
		right = right.Unit
		local up = right:Cross(baseDir).Unit
		local angle   = math.random() * spreadRadians
		local azimuth = math.random() * math.pi * 2
		return (baseDir + (right * math.cos(azimuth) + up * math.sin(azimuth)) * math.tan(angle)).Unit
	end

	local feel = Body.feel(damage, pellets)
	local hitPower = math.clamp(0.45 + feel * 0.036, 0.5, 2.1) -- how hard it lands on screen (ImpactFx, HitReactions)
	local hitHumanoids = {}
	local dealtThisShot = {} -- humanoid -> damage queued this shot (TakeDamage is deferred)
	local fxEnd = nil -- where the first pellet stopped: the tracer other players see
	local claim = nil
	if pellets == 1 and originOk and typeof(payload.hitPart) == "Instance" and isFiniteVec(payload.hitPos) then
		claim = validateClaim(char, origin, direction.Unit, range, payload.hitPart, payload.hitPos)
	end

	-- BULLET STORM: a round goes on through the body it hit
	local passes, through = (storm and pellets == 1) and (ab.pierce or 3) or (perk.pierce and pellets == 1) and perk.pierce or pellets, nil
	for pellet = 1, passes do
		if passes ~= pellets and pellet > 1 then
			if not through then break end
			table.insert(ignore, through)
			params.FilterDescendantsInstances = ignore
			through = nil
		end
		local pelletDir = applySpread(direction.Unit, spreadRad)
		local result = (pellet == 1 and claim) or workspace:Raycast(origin, pelletDir * range, params)
		if pellet == 1 then fxEnd = result and result.Position or (origin + pelletDir * range) end
		if not result then continue end

		local hitPos   = result.Position
		local hitNormal = result.Normal
		local hitPart  = result.Instance

		-- spell objects you can shoot (SpellService sets SpellShootable, e.g. the Onibi wisp): secret combos
		if hitPart:GetAttribute("SpellShootable") then
			hitEffectEvent:FireAllClients({
				position   = hitPos,
				normal     = hitNormal,
				isHumanoid = false,
				hitPart    = hitPart,
				skinId     = skinId,
				dir        = pelletDir,
				power      = hitPower,
			})
			local gh = game:GetService("ServerStorage"):FindFirstChild("GameHooks")
			local ev = gh and gh:FindFirstChild("SpellShot")
			if ev then ev:Fire(player, hitPart, hitPos) end
			continue
		end
		-- riot shields (Anom_Riot, Dec 21 2026): the duralumin plate stops the round - a spark, no damage
		if hitPart:GetAttribute("BulletShield") then
			hitEffectEvent:FireAllClients({
				position   = hitPos,
				normal     = hitNormal,
				isHumanoid = false,
				hitPart    = hitPart,
				skinId     = skinId,
				dir        = pelletDir,
				power      = hitPower,
			})
			local sm = hitPart:FindFirstAncestorOfClass("Model")
			if sm then sm:SetAttribute("ShieldHits", (tonumber(sm:GetAttribute("ShieldHits")) or 0) + 1) end
			-- some gear only holds so long (Anom_Racer's helmet, Dec 22 2026): ShieldHP rounds, then it comes off
			local left = tonumber(hitPart:GetAttribute("ShieldHP"))
			if left then
				left -= 1
				hitPart:SetAttribute("ShieldHP", left)
				if left <= 0 then
					hitPart:SetAttribute("BulletShield", nil)
					for _, j in ipairs(hitPart:GetChildren()) do if j:IsA("WeldConstraint") or j:IsA("JointInstance") then j:Destroy() end end
					hitPart.Parent = workspace
					hitPart.Massless, hitPart.CanCollide, hitPart.CanQuery = false, true, false
					local dir = root and (hitPart.Position - root.Position) or Vector3.zAxis
					dir = dir.Magnitude > 0.1 and dir.Unit or Vector3.zAxis
					hitPart.AssemblyLinearVelocity = dir * 22 + Vector3.new(0, 26, 0)
					hitPart.AssemblyAngularVelocity = Vector3.new(math.random(-14, 14), math.random(-14, 14), math.random(-14, 14))
					game:GetService("Debris"):AddItem(hitPart, 9)
				end
			end
			continue
		end
		local targetHumanoid, enemyModel = getCharacterHumanoid(hitPart)
		if not targetHumanoid or not enemyModel then
			hitEffectEvent:FireAllClients({
				position   = hitPos,
				normal     = hitNormal,
				isHumanoid = false,
				hitPart    = hitPart,
				skinId     = skinId,
				dir        = pelletDir,
				power      = hitPower,
			})
			-- walls, buildings, explosive barrels: DestructionService (GameHooks.WorldShot)
			if not rangeOnly then
				local gh = game:GetService("ServerStorage"):FindFirstChild("GameHooks")
				local ws = gh and gh:FindFirstChild("WorldShot")
				if ws then ws:Fire(player, hitPart, hitPos, hitNormal, feel * (perk.world or 1)) end
			end
			continue
		end
		through = enemyModel
		if enemyModel:GetAttribute("Ally") == true then continue end
		if rangeOnly and not onRangeTarget(enemyModel) then continue end
		if char and targetHumanoid.Parent == char then continue end
		-- more pellets of one blast on the same target: extra damage, no extra crit rolls
		local extraPellet = hitHumanoids[targetHumanoid] == true
		-- Players still in the lobby can't be damaged.
		local targetPlayer = Players:GetPlayerFromCharacter(enemyModel)
		if targetPlayer and targetPlayer:GetAttribute("InGame") ~= true then continue end
		if targetPlayer and not FRIENDLY_FIRE then continue end
		if targetPlayer and enemyModel:GetAttribute("Downed") == true then continue end -- downed: revive, don't finish

		hitEffectEvent:FireAllClients({
			position   = hitPos,
			normal     = hitNormal,
			isHumanoid = true,
			hitPart    = hitPart,
			skinId     = skinId,
			dir        = pelletDir,
			power      = hitPower * (extraPellet and 0.8 or 1),
			zone       = getZone(hitPart.Name, hitPart),
		})

		-- Team system removed: all players can damage each other (hostile).
		-- Zombies aren't Players, so GetPlayerFromCharacter returns nil for them.

		if not hitStreaks[enemyModel] then
			watchEnemy(enemyModel)
		end

		local key        = Body.partOf(hitPart, enemyModel)
		local zone       = Body.zone(key)
		local multiplier = stats.launcher and wm[zone] or 1.0 -- the part has its own health, that is the headshot
		if fall then multiplier *= 1 - math.clamp(((hitPos - origin).Magnitude - fall[1]) / math.max(1, fall[2] - fall[1]), 0, 1) * (1 - fall[3]) end
		enemyModel:SetAttribute("LastHitSilent", (stats.silent == true or (mods ~= nil and mods.quiet)) or nil) -- (EnemyBrain: it doesn't know who)
		local finalDamage = math.floor(damage * multiplier + 0.5)

		local isCritical = false

		if critZonesLookup[zone] and not extraPellet then

			local streak = incrementHitStreak(enemyModel, zone)

			if streak >= 5 then

				isCritical = true
				resetHitStreak(enemyModel, zone)
			else

				if math.random() < critChance then
					isCritical = true
					if DEBUG_HITS then
						print(string.format("[WeaponServer] CRIT (%.0f%%) streak=%d zone=%s on %s",
							critChance * 100, streak, zone, enemyModel.Name))
					end
				end
			end
		else

		end

		enemyModel:SetAttribute("LastHitZone", zone)
		enemyModel:SetAttribute("LastHitStamp", os.clock()) -- (EnemyBrain:limbHit)
		if not extraPellet then enemyModel:SetAttribute("LastHitIsCritical", isCritical) end
		enemyModel:SetAttribute("LastHitBy", player.UserId) -- kill rewards (WardSecretsService)
		hitHumanoids[targetHumanoid] = true
		if not targetPlayer and _G.TLN_RoleMult then finalDamage *= _G.TLN_RoleMult(player, "gun") end -- squad role perks (RosterService)

		local capturedHumanoid = targetHumanoid
		local capturedModel    = enemyModel
		local loss = Body.hit(enemyModel, targetHumanoid, key, finalDamage)
		local capturedDamage   = loss
		local capturedDir      = pelletDir
		capturedModel:SetAttribute("LastHitDirX", capturedDir.X)
		capturedModel:SetAttribute("LastHitDirY", capturedDir.Y)
		capturedModel:SetAttribute("LastHitDirZ", capturedDir.Z)
		capturedModel:SetAttribute("LastShotRagdollForce", ragdollForce)
		if not targetPlayer then
			local dealt = (dealtThisShot[targetHumanoid] or 0) + loss
			dealtThisShot[targetHumanoid] = dealt
			local willKill = targetHumanoid.Health > 0 and targetHumanoid.Health - dealt <= 0
			landed = true
			-- thrown off their feet: a big round in the head, or a sawn-off up close (not the big ones)
			if not willKill and not floored[enemyModel] and ((perk.floorHead and zone == "head") or (perk.floorRange and (hitPos - origin).Magnitude <= perk.floorRange)) then
				floored[enemyModel] = true
				local brain = Brains.getByModel(enemyModel)
				if brain and brain.config and brain.config.CanBeKicked ~= false then
					task.delay(0.03, function() if targetHumanoid.Health > 0 then pcall(function() brain:knockDown(player, 1, 26) end) end end)
				end
			end
			if willKill and perk.refund and ammoTrack[player] and ammoTrack[player][payload.weaponId] then ammoTrack[player][payload.weaponId].shots -= perk.refund end
			hitConfirmEvent:FireClient(player, {
				refund = willKill and perk.refund or nil,
				damage = math.floor(finalDamage + 0.5), zone = zone, crit = isCritical, kill = willKill,
				position = hitPos, extra = extraPellet,
			})
		end
		task.defer(function()
			if capturedHumanoid and capturedHumanoid.Parent then
				capturedHumanoid:TakeDamage(capturedDamage)
			end
		end)

		if DEBUG_HITS then
			print(string.format("[WeaponServer] hit '%s' zone=%s crit=%s | %d x%.2f = %d",
				hitPart.Name, zone, tostring(isCritical), damage, multiplier, finalDamage))
		end
	end
	if perk.step then
		if landed then mem.streak += 1 mem.hit = tNow else mem.streak = 0 end
	end
	broadcastShot(player, payload.weaponId, origin, fxEnd)
end)

Players.PlayerRemoving:Connect(function(player)
	lastShotByPlayer[player] = nil
	fireBuckets[player] = nil
	ammoTrack[player] = nil
end)

-- (real weapons 5) Dec 24 2026

-- (shot at) Dec 25 2026

-- (body 1) Dec 25 2026

-- (stance 1) Dec 26 2026

-- (lean 1) Dec 26 2026

-- (reach 1) Jan 1 2027
