-- AdaptiveDifficulty (ModuleScript, server, match place) - Nov 28 2026
-- Dynamic difficulty adjustment (DDA) driven by a learned model of each player's skill.
-- Used by AIDirector; see the report, Section 6.3.
--
-- PLAYER MODEL  every player has a skill rating R on the Elo scale (starts at 1000), saved in
--   the DataStore TLN_Skill_v1. Each raid is scored like a match between the player and the ward:
--     performance S (0-1) = 0.5 outcome + 0.2 survival + 0.15 (1 - hurt) + 0.15 kills
--       outcome  extracted 1, left mid-raid 0.3, died 0
--       survival minutes in the raid / 12        hurt  HP lost per minute / 60
--       kills    kills per minute / 3            (each clamped to 0-1)
--     expected E = 1 / (1 + 10^((D - R) / 400)), D = the difficulty the player actually faced
--     R <- R + K (S - E), K = 48 for a player's first 5 raids, then 24 (Elo, 1978; Pelanek, 2016)
-- DIFFICULTY  the ward aims for TARGET_SUCCESS (60%) by setting D = R - 400 log10(T / (1 - T)).
--   D becomes a multiplier m = 1 + (D - BASE_D) / 800, clamped to M_MIN-M_MAX. A new player
--   (R 1000) gets m = 1.0: the game as designed.
-- KNOBS (Adaptive servers only; Fixed servers still learn ratings but change nothing)
--   demand  the mean m of the deployed survivors scales roamer numbers and pressure-horde size
--           (through AIDirector)
--   damage  each survivor's own m scales anomaly hits on them: character attribute
--           DDA_DamageScale (DMG_MIN-DMG_MAX), read by EnemyBrain and AnomalyAbilities
--   supply  as in Hamlet (Hunicke and Chapman, 2004): a survivor low on health or ammo, rated at
--           or below the baseline, may find one extra herb or a magazine for their gun when they
--           search a container (LootService), at most once every SUPPLY_COOLDOWN seconds
-- Players are never told, as with Resident Evil 4's hidden difficulty rank.

local Players          = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService       = game:GetService("RunService")

local Modules = ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Modules")
local ServerInventory = require(Modules:WaitForChild("ServerInventory"))
local ItemRegistry    = require(Modules:WaitForChild("ItemRegistry"))

local A = {}

-- Tuning -----------------------------------------------------------------------
local START_RATING    = 1000
local BASE_D          = 930     -- the difficulty a new player meets (m = 1.0)
local TARGET_SUCCESS  = 0.6
local OFFSET          = 400 * math.log10(TARGET_SUCCESS / (1 - TARGET_SUCCESS)) -- about 70
local M_MIN, M_MAX    = 0.7, 1.35
local DMG_MIN, DMG_MAX = 0.75, 1.25
local K_NEW, K_SETTLED, NEW_RAIDS = 48, 24, 5
local R_MIN, R_MAX    = 400, 2000
local MIN_MINUTES     = 1       -- shorter stays don't move the rating
local SUPPLY_COOLDOWN = 45
local SUPPLY_NEED     = 0.4     -- below 60% health or ammo before supply help is considered

local store = nil
pcall(function() store = DataStoreService:GetDataStore("TLN_Skill_v1") end)

local rng = Random.new()
local profiles = {}   -- player -> { rating, raids, loaded, canSave, supplies }
local lastSupply = {} -- player -> os.clock() of the last supply bonus
local pendingSaves = 0
local isAdaptive = function() return false end

local function key(p) return "u_" .. p.UserId end

local function profile(p)
	local pr = profiles[p]
	if not pr then
		pr = { rating = START_RATING, raids = 0, loaded = false, loading = false, canSave = false, supplies = 0 }
		profiles[p] = pr
	end
	return pr
end

-- rating -> difficulty multiplier
function A.multiplierFor(rating)
	return math.clamp(1 + (rating - OFFSET - BASE_D) / 800, M_MIN, M_MAX)
end
local function difficultyOf(m) return BASE_D + (m - 1) * 800 end

-- the multiplier this player meets right now (1 on a Fixed server)
function A.playerScale(p)
	if not isAdaptive() then return 1 end
	return A.multiplierFor(profile(p).rating)
end

-- the multiplier for ward-wide spawning: the mean over the deployed survivors
function A.squadScale()
	if not isAdaptive() then return 1 end
	local sum, n = 0, 0
	for _, p in ipairs(Players:GetPlayers()) do
		if p:GetAttribute("InGame") == true then
			sum += A.multiplierFor(profile(p).rating); n += 1
		end
	end
	return n > 0 and sum / n or 1
end

local function applyDamageScale(p)
	local c = p.Character
	if c then c:SetAttribute("DDA_DamageScale", math.clamp(A.playerScale(p), DMG_MIN, DMG_MAX)) end
end

local function load(p)
	local pr = profile(p)
	if pr.loaded or pr.loading then return end
	pr.loading = true
	if store then
		local ok, data = pcall(function() return store:GetAsync(key(p)) end)
		if ok then
			pr.canSave = true
			if type(data) == "table" and type(data.r) == "number" then
				pr.rating, pr.raids = data.r, tonumber(data.n) or 0
			end
		else
			warn(("[AdaptiveDifficulty] couldn't load %s's rating (%s) - using %d, not saving"):format(p.Name, tostring(data), pr.rating))
		end
	end
	pr.loading = false
	pr.loaded = true
	if p.Parent then
		p:SetAttribute("DDA_Rating", math.floor(pr.rating + 0.5))
		applyDamageScale(p)
	end
end

local function save(p, delta)
	if not store or (RunService:IsStudio() and workspace:GetAttribute("QA_NoSave") == true) then return end
	pendingSaves += 1
	local ok, err = pcall(function()
		store:UpdateAsync(key(p), function(old)
			old = type(old) == "table" and old or { r = START_RATING, n = 0 }
			old.r = math.clamp((tonumber(old.r) or START_RATING) + delta, R_MIN, R_MAX)
			old.n = (tonumber(old.n) or 0) + 1
			old.t = os.time()
			return old
		end)
	end)
	pendingSaves -= 1
	if not ok then warn(("[AdaptiveDifficulty] couldn't save %s's rating: %s"):format(p.Name, tostring(err))) end
end

-- a survivor deployed: load their rating; returns the context raidEnded needs
function A.raidStarted(p)
	local pr = profile(p)
	pr.supplies = 0
	task.spawn(load, p)
	return { kills0 = tonumber(p:GetAttribute("Kills")) or 0 }
end

-- score a finished raid and update the rating
-- rec: { minutes, damage, outcome = "Extracted" | "Died" | "Left", mAvg = mean multiplier faced }
function A.raidEnded(p, rec, ctx)
	local pr = profile(p)
	if not pr.loaded or rec.minutes < MIN_MINUTES then return nil end
	local kills = math.max(0, (tonumber(p:GetAttribute("Kills")) or 0) - (ctx and ctx.kills0 or 0))
	-- ignore quick non-combat leaves/disconnects so they don't drag Elo down or burn calibration raids
	if rec.outcome == "Left" and rec.minutes < 3 and kills == 0 and (rec.damage or 0) < 10 then return nil end
	local outcome = rec.outcome == "Extracted" and 1 or (rec.outcome == "Left" and 0.3 or 0)
	local survival = math.clamp(rec.minutes / 12, 0, 1)
	local hurt = math.clamp((rec.damage / rec.minutes) / 60, 0, 1)
	local killRate = math.clamp((kills / rec.minutes) / 3, 0, 1)
	local S = 0.5 * outcome + 0.2 * survival + 0.15 * (1 - hurt) + 0.15 * killRate
	local D = difficultyOf(rec.mAvg or 1)
	local E = 1 / (1 + 10 ^ ((D - pr.rating) / 400))
	local K = pr.raids < NEW_RAIDS and K_NEW or K_SETTLED
	local before = pr.rating
	pr.rating = math.clamp(before + K * (S - E), R_MIN, R_MAX)
	pr.raids += 1
	local delta = pr.rating - before
	if p.Parent then
		p:SetAttribute("DDA_Rating", math.floor(pr.rating + 0.5))
		applyDamageScale(p)
	end
	if pr.canSave then task.spawn(save, p, delta) end
	print(("[AdaptiveDifficulty] %s: performance %.2f vs expected %.2f (kills %d) -> rating %d -> %d (next difficulty x%.2f, %d supply drops)"):format(
		p.Name, S, E, kills, math.floor(before + 0.5), math.floor(pr.rating + 0.5), A.multiplierFor(pr.rating), pr.supplies))
	return { performance = S, expected = E, before = before, after = pr.rating, kills = kills, supplies = pr.supplies }
end

-- LootService asks when a survivor searches a container: extra items for a struggling player
function A.supplyFor(p)
	if not isAdaptive() or p:GetAttribute("InGame") ~= true then return {} end
	local now = os.clock()
	if now - (lastSupply[p] or -math.huge) < SUPPLY_COOLDOWN then return {} end
	local c = p.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return {} end
	local m = A.multiplierFor(profile(p).rating)
	if m > 1.05 then return {} end -- supply rubber-banding is for baseline and struggling survivors
	local healthNeed = 1 - hum.Health / math.max(1, hum.MaxHealth)
	-- check whether the player's best-supplied gun is still short of ammo (aligned with AIDirector)
	local gun, bestAmmo, lowestNeed, hasGun = nil, 0, -1, false
	for _, slot in pairs(ServerInventory.GetInventory(p)) do
		local reg = type(slot) == "table" and type(slot.id) == "string" and ItemRegistry.get(slot.id)
		if reg and reg.isWeapon and type(reg.ammoId) == "string" then
			hasGun = true
			local have = ServerInventory.GetTotalQuantity(p, reg.ammoId) or 0
			local ratio = math.clamp(have / math.max(1, (reg.magazineSize or 10) * 3), 0, 1)
			bestAmmo = math.max(bestAmmo, ratio)
			local need = 1 - ratio
			if need > lowestNeed then gun, lowestNeed = reg, need end
		end
	end
	local ammoNeed = hasGun and (1 - bestAmmo) or 0
	local need = math.max(healthNeed, ammoNeed)
	if need < SUPPLY_NEED then return {} end
	local chance = math.clamp(need * 0.8 + (1 - m) * 1.2, 0, 0.75)
	if rng:NextNumber() >= chance then return {} end
	lastSupply[p] = now
	profile(p).supplies += 1
	if gun and ammoNeed >= healthNeed then
		return { { id = gun.ammoId, q = math.max(1, gun.magazineSize or 6) } }
	end
	return { { id = "GreenHerb", q = 1 } }
end

function A.state(p)
	local pr = profile(p)
	return { rating = pr.rating, raids = pr.raids, multiplier = A.multiplierFor(pr.rating), applied = A.playerScale(p),
		loaded = pr.loaded, canSave = pr.canSave, supplies = pr.supplies }
end

-- isAdaptiveFn: returns true while this server runs the Adaptive condition (AIDirector's mode)
function A.start(isAdaptiveFn)
	isAdaptive = isAdaptiveFn
	local function hook(p)
		p.CharacterAdded:Connect(function(c)
			task.defer(function() if c.Parent then applyDamageScale(p) end end)
		end)
	end
	for _, p in ipairs(Players:GetPlayers()) do hook(p) end
	Players.PlayerAdded:Connect(hook)
	Players.PlayerRemoving:Connect(function(p)
		-- AIDirector ends the raid on the same signal; let that finish first
		task.delay(10, function()
			if not p.Parent then profiles[p] = nil; lastSupply[p] = nil end
		end)
	end)
	game:BindToClose(function()
		local t0 = os.clock()
		task.wait(1)
		while pendingSaves > 0 and os.clock() - t0 < 20 do task.wait(0.2) end
	end)
	_G.TLN_DDA = A
	print("[AdaptiveDifficulty] Active - Elo player model, target success " .. math.floor(TARGET_SUCCESS * 100) .. "%")
end

-- re-apply after the server's mode changes (Studio QA)
function A.refreshAll()
	for _, p in ipairs(Players:GetPlayers()) do applyDamageScale(p) end
end

return A
