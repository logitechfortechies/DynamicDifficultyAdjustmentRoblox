local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remotes = ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Remotes")
local modules = ReplicatedStorage.HorrorGame:WaitForChild("Modules")
local ItemRegistry    = require(modules:WaitForChild("ItemRegistry"))
local ServerInventory = require(modules:WaitForChild("ServerInventory"))
local WeaponUpgrades  = require(modules:WaitForChild("WeaponUpgrades"))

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
	if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" then return end
	if direction.Magnitude < 0.001 then return end

	-- Weapon stats come from ItemRegistry on the server. The client only says
	-- which weapon it fired, and it must actually own that weapon.
	if type(payload.weaponId) ~= "string" then return end
	local stats = ItemRegistry.get(payload.weaponId)
	if not stats or not stats.isWeapon then return end
	if ServerInventory.GetTotalQuantity(player, payload.weaponId) < 1 then return end

	-- the player's gunsmith tune-ups (WeaponUpgrades) on top of the stock stats
	local tuned  = WeaponUpgrades.forPlayer(player, payload.weaponId, stats)
	local range  = math.clamp(tonumber(stats.range)  or DEFAULT_RANGE, 20, 600)
	local damage = math.clamp(tonumber(tuned.damage) or 20, 1, 200)
	local ragdollForce = math.clamp(tonumber(stats.ragdollForce) or 18, 0, 200)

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
	lastShotByPlayer[player] = now

	-- Only shots that actually go off make noise (feeds the horde meter).
	if _G.ReportEnemyNoise then
		_G.ReportEnemyNoise(origin, math.clamp(range * 0.45, 55, 160))
	end

	if (origin - root.Position).Magnitude > 12 then
		origin = root.Position + Vector3.new(0, 1.5, 0)
		if typeof(aimPoint) == "Vector3" then
			local corrected = aimPoint - origin
			if corrected.Magnitude > 0.01 then direction = corrected.Unit end
		end
	end

	local pellets   = math.clamp(math.floor(tonumber(stats.pellets) or 1), 1, 20)
	local spreadDeg = math.clamp(tonumber(stats.spread) or 0, 0, 45)
	local spreadRad = math.rad(spreadDeg)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = {char}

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

	local hitHumanoids = {}
	local dealtThisShot = {} -- humanoid -> damage queued this shot (TakeDamage is deferred)

	for pellet = 1, pellets do
		local pelletDir = applySpread(direction.Unit, spreadRad)
		local result = workspace:Raycast(origin, pelletDir * range, params)
		if not result then continue end

		local hitPos   = result.Position
		local hitNormal = result.Normal
		local hitPart  = result.Instance

		hitEffectEvent:FireAllClients({
			position   = hitPos,
			normal     = hitNormal,
			isHumanoid = getCharacterHumanoid(hitPart) ~= nil,
			hitPart    = hitPart,
		})

		-- spell objects you can shoot (SpellService sets SpellShootable, e.g. the Onibi wisp): secret combos
		if hitPart:GetAttribute("SpellShootable") then
			local gh = game:GetService("ServerStorage"):FindFirstChild("GameHooks")
			local ev = gh and gh:FindFirstChild("SpellShot")
			if ev then ev:Fire(player, hitPart, hitPos) end
			continue
		end
		local targetHumanoid, enemyModel = getCharacterHumanoid(hitPart)
		if not targetHumanoid or not enemyModel then
			-- walls, buildings, explosive barrels: DestructionService (GameHooks.WorldShot)
			if not rangeOnly then
				local gh = game:GetService("ServerStorage"):FindFirstChild("GameHooks")
				local ws = gh and gh:FindFirstChild("WorldShot")
				if ws then ws:Fire(player, hitPart, hitPos, hitNormal, damage) end
			end
			continue
		end
		if rangeOnly and not onRangeTarget(enemyModel) then continue end
		if char and targetHumanoid.Parent == char then continue end
		-- more pellets of one blast on the same target: extra damage, no extra crit rolls
		local extraPellet = hitHumanoids[targetHumanoid] == true
		-- Players still in the lobby can't be damaged.
		local targetPlayer = Players:GetPlayerFromCharacter(enemyModel)
		if targetPlayer and targetPlayer:GetAttribute("InGame") ~= true then continue end
		if targetPlayer and not FRIENDLY_FIRE then continue end
		if targetPlayer and enemyModel:GetAttribute("Downed") == true then continue end -- downed: revive, don't finish

		-- Team system removed: all players can damage each other (hostile).
		-- Zombies aren't Players, so GetPlayerFromCharacter returns nil for them.

		if not hitStreaks[enemyModel] then
			watchEnemy(enemyModel)
		end

		local zone       = getZone(hitPart.Name, hitPart)
		local multiplier = wm[zone] or defaults[zone] or 1.0
		local finalDamage = math.floor(damage * multiplier * (extraPellet and EXTRA_PELLET or 1) + 0.5)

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
		if not extraPellet then enemyModel:SetAttribute("LastHitIsCritical", isCritical) end
		enemyModel:SetAttribute("LastHitBy", player.UserId) -- kill rewards (WardSecretsService)
		hitHumanoids[targetHumanoid] = true
		if not targetPlayer and _G.TLN_RoleMult then finalDamage *= _G.TLN_RoleMult(player, "gun") end -- squad role perks (RosterService)

		local capturedHumanoid = targetHumanoid
		local capturedModel    = enemyModel
		local capturedDamage   = finalDamage
		local capturedDir      = pelletDir
		capturedModel:SetAttribute("LastHitDirX", capturedDir.X)
		capturedModel:SetAttribute("LastHitDirY", capturedDir.Y)
		capturedModel:SetAttribute("LastHitDirZ", capturedDir.Z)
		capturedModel:SetAttribute("LastShotRagdollForce", ragdollForce)
		if not targetPlayer then
			local dealt = (dealtThisShot[targetHumanoid] or 0) + finalDamage
			dealtThisShot[targetHumanoid] = dealt
			local willKill = targetHumanoid.Health > 0 and targetHumanoid.Health - dealt <= 0
			hitConfirmEvent:FireClient(player, {
				damage = finalDamage, zone = zone, crit = isCritical, kill = willKill,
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
end)

Players.PlayerRemoving:Connect(function(player)
	lastShotByPlayer[player] = nil
	fireBuckets[player] = nil
end)
