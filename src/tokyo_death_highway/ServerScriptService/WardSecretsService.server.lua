-- WardSecretsService
--
-- The RE-style layer on top of the extraction loop:
--   FILES     Notes and logs placed around the ward (Workspace.WardSecrets.Files).
--             Reading one adds it to your file collection for good; the text
--             is only ever sent to players who have found it.
--   SAFES     Combination safes (Workspace.WardSecrets.Safes). The client shows
--             the dial (SafeDial); the code is checked here. Codes are hidden
--             in files.
--   KEYS      Key items (ArmoryKey, PoliceKey) turn up next to certain files
--             while the locker they open is still locked. The locking itself
--             is handled by LootService (RequiresKey on a loot container).
--   YEN       Earned from kills (WeaponServer/MeleeServer tag LastHitBy),
--             safes and extracting; spent at the Sanctuary vending machine.
--   OFUDA     Talismans from the Sanctuary's shrine. Tainted Specimens (drawn
--             from bodies in the ward, HarvestService) + yen buy levels
--             (WardInfo.Ofuda). Published as Ofuda_<key> attributes: Vigor
--             raises max health here, the others are read where they apply.
--   GUNSMITH  The Sanctuary's workbench tunes weapons (WeaponUpgrades): yen +
--             Scrap carried to the bench buy levels of damage / capacity /
--             reload / fire rate. Published as Upg_<weaponId> attributes;
--             WeaponServer and WeaponController read them.
--
-- Saved per player in the TLN_Progress_v1 DataStore (yen, files found, safes
-- opened, ofuda) with a session lock, retries and a final save on leave/shutdown. If
-- the save can't be read the player plays on with saving switched off, so a
-- failed read never overwrites real progress.
--
--   SELLING   (Nov 17 2026) the vending machines also buy items back (SellRequest), at
--             SellPrices.unit(id) yen each.
--   OFFERING  (Nov 17 2026) the gabled shrine's offering box (tag OfferingBox): once per
--             UTC day, yen + a supply, more for a streak of days. Saved as profile.daily.
--
-- Remotes (HorrorGame.Remotes): FileSync (event, both ways), SafeTry,
-- ShopRequest, SellRequest, ShrineRequest, UpgradeRequest and OfferingRequest (functions),
-- GameHint (event, server -> client).
-- Hooks (ServerStorage.GameHooks): AddYen (BindableEvent: player, amount).

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage     = game:GetService("ServerStorage")
local DataStoreService  = game:GetService("DataStoreService")
local RunService        = game:GetService("RunService")

local HG              = ReplicatedStorage:WaitForChild("HorrorGame")
local modules         = HG:WaitForChild("Modules")
local ItemRegistry    = require(modules:WaitForChild("ItemRegistry"))
local ServerInventory = require(modules:WaitForChild("ServerInventory"))
local WardInfo        = require(modules:WaitForChild("WardInfo"))
local WeaponUpgrades  = require(modules:WaitForChild("WeaponUpgrades"))
local Attach          = require(modules:WaitForChild("WeaponAttachments")) -- (real weapons)
local Realism         = require(modules:WaitForChild("WeaponRealism"))
local Data            = require(ServerStorage:WaitForChild("WardSecretsData"))
local hooks           = ServerStorage:WaitForChild("GameHooks")
local templates       = ServerStorage:WaitForChild("ItemTemplates")
local remotes         = HG:WaitForChild("Remotes")

local function remote(name, class)
	local r = remotes:FindFirstChild(name)
	if not r then
		r = Instance.new(class)
		r.Name = name
		r.Parent = remotes
	end
	return r
end
local fileSync    = remote("FileSync", "RemoteEvent")
local safeTry     = remote("SafeTry", "RemoteFunction")
local shopRequest = remote("ShopRequest", "RemoteFunction")
local sellRequest = remote("SellRequest", "RemoteFunction")
local offeringRequest = remote("OfferingRequest", "RemoteFunction")
local SellPrices = require(modules:WaitForChild("SellPrices"))
local shrineRequest = remote("ShrineRequest", "RemoteFunction")
local upgradeRequest = remote("UpgradeRequest", "RemoteFunction")
local spellRequest = remote("SpellRequest", "RemoteFunction")
local spellEquip = remote("SpellEquip", "RemoteFunction")
local SpellData = require(modules:WaitForChild("SpellData"))
remote("GameHint", "RemoteEvent")
-- Sanctuary camp + survivor stats (Nov 21 2026, the lobby hub): see SanctuaryData
local SanctuaryData = require(modules:WaitForChild("SanctuaryData"))
local IS_LOBBY_W = require(modules:WaitForChild("PlaceConfig")).isLobby()
local campRequest = remote("CampRequest", "RemoteFunction")

local addYenHook = hooks:FindFirstChild("AddYen")
if not addYenHook then
	addYenHook = Instance.new("BindableEvent")
	addYenHook.Name = "AddYen"
	addYenHook.Parent = hooks
end

-- The ward's props only exist in match places and the vending machine only
-- in the lobby (PlaceConfig); a missing folder is just empty.
local function folder(parent, name)
	local f = parent:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent
	end
	return f
end
local secrets = folder(workspace, "WardSecrets")
local itemsFolder = folder(workspace, "Items")

local FILE = {}
for _, f in ipairs(Data.Files) do FILE[f.id] = f end

local READ_RANGE = 12
local SAFE_RANGE = 12

---------------------------------------------------------------------------
-- Rate limiting (token bucket per player per action)
---------------------------------------------------------------------------
local buckets = {}
local function allow(player, key, perSec, burst)
	local now = os.clock()
	local pb = buckets[player]
	if not pb then pb = {}; buckets[player] = pb end
	local b = pb[key]
	if not b then b = { tokens = burst, last = now }; pb[key] = b end
	b.tokens = math.min(burst, b.tokens + (now - b.last) * perSec)
	b.last = now
	if b.tokens < 1 then return false end
	b.tokens -= 1
	return true
end

local function rootOf(player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or not root or char:GetAttribute("Downed") == true then return nil end
	return root
end

local function near(player, pos, range)
	local root = rootOf(player)
	return root ~= nil and (root.Position - pos).Magnitude <= range
end

-- In the Sanctuary the lobby hub (TRADERS / SANCTUARY tabs) reaches every trader and the camp
-- from anywhere: being there, alive, is enough. In the ward the old distance checks still apply.
local function hubReach(player)
	return IS_LOBBY_W and player:GetAttribute("Mode") == "Lobby" and rootOf(player) ~= nil
end

---------------------------------------------------------------------------
-- Profiles (DataStore with a session lock)
---------------------------------------------------------------------------
local STORE_NAME = "TLN_Progress_v1"
local LOCK_STALE = 240 -- seconds; a crashed server's lock expires after this
local AUTOSAVE   = 60
local LOCK_WAIT  = 30  -- how long to wait for the server a player teleported from to let go

local store = nil
do
	local ok, result = pcall(function() return DataStoreService:GetDataStore(STORE_NAME) end)
	if ok then store = result else warn("[WardSecrets] DataStore unavailable - progress won't be saved: " .. tostring(result)) end
end

-- player -> { yen, files = {id = true}, safes = {id = true}, ofuda = {key = level}, canSave, dirty, ready }
local profiles = {}

local function cleanSet(t, valid)
	local out = {}
	if type(t) == "table" then
		for k, v in pairs(t) do
			if v == true and type(k) == "string" and valid[k] then out[k] = true end
		end
	end
	return out
end

local function cleanYen(n)
	n = tonumber(n)
	if not n or n ~= n then return WardInfo.StartingYen end
	return math.clamp(math.floor(n), 0, WardInfo.MaxYen)
end

local function keyFor(player) return "u_" .. player.UserId end

local function lockIsForeign(lock)
	if type(lock) ~= "table" or lock.job == game.JobId then return false end
	-- a Studio playtest (JobId "") never holds up a live server
	if lock.job == "" then return false end
	return (os.time() - (tonumber(lock.t) or 0)) < LOCK_STALE
end

local function cleanOfuda(t)
	local out = {}
	if type(t) == "table" then
		for _, o in ipairs(WardInfo.Ofuda) do
			local n = tonumber(t[o.key])
			if n and n == n and n >= 1 then out[o.key] = math.clamp(math.floor(n), 0, #o.levels) end
		end
	end
	return out
end

-- onmyodo spells (SpellData): { [spellId] = level 1-5 }; absent = the spell's starting level
local function cleanSpells(t)
	local out = {}
	if type(t) ~= "table" then return out end
	for _, id in ipairs(SpellData.ORDER) do
		local n = tonumber(t[id])
		if n and n == n and n >= 1 then out[id] = math.clamp(math.floor(n), 0, SpellData.MAX_LEVEL) end
	end
	-- (Dec 22 2026) a spell another place already has and this one doesn't: carry it through, or saving here would erase it
	for id, v in pairs(t) do
		local n = type(id) == "string" and #id <= 24 and not SpellData.SPELLS[id] and tonumber(v)
		if n and n == n and n >= 1 then out[id] = math.clamp(math.floor(n), 0, SpellData.MAX_LEVEL) end
	end
	return out
end

-- the B / N / H spell slots: up to three different non-ultimate spell ids
local function cleanLoadout(t)
	local out = {}
	if type(t) ~= "table" then return out end
	for i = 1, 3 do
		local id = t[i]
		local sp = type(id) == "string" and SpellData.SPELLS[id]
		if sp and not sp.ultimate and not table.find(out, id) then table.insert(out, id) end
	end
	return out
end
-- combos the player has found: { [comboKey] = true }
local function cleanCombos(t)
	local out = {}
	if type(t) ~= "table" then return out end
	for k, v in pairs(t) do
		if v == true and type(k) == "string" and SpellData.COMBOS[k] then out[k] = true end
	end
	return out
end
local function loadoutOf(prof)
	local out = table.clone(prof.loadout or {})
	for _, id in ipairs(SpellData.DEFAULT_LOADOUT) do
		if #out >= 3 then break end
		if not table.find(out, id) then table.insert(out, id) end
	end
	return out
end

-- weapon tune-ups: { [weaponId] = { damage = n, capacity = n, reload = n, rate = n } }
local function cleanUpgrades(t)
	local out = {}
	if type(t) ~= "table" then return out end
	for id, lv in pairs(t) do
		if WeaponUpgrades.spec(id) and type(lv) == "table" then
			local e, any = {}, false
			for _, s in ipairs(WeaponUpgrades.STATS) do
				local n = tonumber(lv[s.key])
				if n and n == n and n >= 1 then
					e[s.key] = math.clamp(math.floor(n), 0, WeaponUpgrades.maxLevel(id, s.key))
					any = any or e[s.key] > 0
				end
			end
			if any then out[id] = e end
		end
	end
	return out
end

-- daily offering: { day = UTC day number of the last offering, streak = days in a row }
local function cleanDaily(t)
	if type(t) ~= "table" then return { day = 0, streak = 0 } end
	local day, streak = tonumber(t.day), tonumber(t.streak)
	if not day or day ~= day then day = 0 end
	if not streak or streak ~= streak then streak = 0 end
	return { day = math.max(0, math.floor(day)), streak = math.clamp(math.floor(streak), 0, 9999) }
end

-- survivor stats: { Raids, Extracts, Deaths, Kills } (whole numbers)
local function cleanStats(t)
	local out = {}
	for _, k in ipairs(SanctuaryData.STATS) do
		local n = type(t) == "table" and tonumber(t[k]) or 0
		if not n or n ~= n then n = 0 end
		out[k] = math.clamp(math.floor(n), 0, 1e9)
	end
	return out
end
-- Sanctuary camp: { [stationKey] = level } and the raid count at each station's last collection
local function cleanCamp(t)
	local out = {}
	if type(t) ~= "table" then return out end
	for _, k in ipairs(SanctuaryData.ORDER) do
		local n = tonumber(t[k])
		if n and n == n and n >= 1 then out[k] = math.clamp(math.floor(n), 0, #SanctuaryData.STATIONS[k].levels) end
	end
	return out
end
local function cleanClaims(t)
	local out = {}
	if type(t) ~= "table" then return out end
	for _, k in ipairs(SanctuaryData.ORDER) do
		local n = tonumber(t[k])
		if n and n == n then out[k] = math.floor(n) end
	end
	return out
end

-- parts made at the crafting table: { [weaponId] = "RDS2*,SUPR1" } (WeaponAttachments)
local function cleanAttach(t)
	local out = {}
	if type(t) ~= "table" then return out end
	for wid in pairs(Attach.GUNS) do
		if type(t[wid]) == "string" and #t[wid] < 200 then out[wid] = Attach.encode(wid, Attach.parse(wid, t[wid])) end
	end
	return out
end

local function copyUpgrades(t)
	local out = {}
	for id, lv in pairs(t or {}) do out[id] = table.clone(lv) end
	return out
end

-- Ofuda of Vigor: more max health (on every spawn, and when a level is bought)
local function applyVigor(player)
	local prof = profiles[player]
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not prof or not hum or hum.Health <= 0 then return end
	local want = 100 + WardInfo.VigorPerLevel * (prof.ofuda.Vigor or 0)
	if hum.MaxHealth ~= want then
		local full = hum.Health >= hum.MaxHealth - 0.01
		hum.MaxHealth = want
		if full then hum.Health = want end
	end
end

-- Survivor Rank / contracts / last raid (ProgressionService, Nov 23 2026)
local function cleanProg(p)
	p = type(p) == "table" and p or {}
	local out = { xp = math.clamp(math.floor(tonumber(p.xp) or 0), 0, 1e8), contracts = { day = 0, list = {} }, tut = {}, last = nil }
	if type(p.contracts) == "table" then
		out.contracts.day = math.floor(tonumber(p.contracts.day) or 0)
		for i, c in ipairs(type(p.contracts.list) == "table" and p.contracts.list or {}) do
			if i <= 3 and type(c) == "table" and type(c.id) == "string" and #c.id <= 16 then
				table.insert(out.contracts.list, { id = c.id, n = math.clamp(math.floor(tonumber(c.n) or 0), 0, 1e6), done = c.done == true })
			end
		end
	end
	if type(p.tut) == "table" then
		for k, v in pairs(p.tut) do if type(k) == "string" and #k <= 16 and v == true then out.tut[k] = true end end
	end
	if type(p.last) == "table" then
		local l = {}
		for k, v in pairs(p.last) do
			if type(k) == "string" and #k <= 16 and (type(v) == "number" or type(v) == "boolean" or (type(v) == "string" and #v <= 40)) then l[k] = v end
		end
		out.last = l
	end
	return out
end
local function copyProg(p)
	local c = { xp = p.xp, contracts = { day = p.contracts.day, list = {} }, tut = table.clone(p.tut or {}), last = p.last and table.clone(p.last) or nil }
	for _, x in ipairs(p.contracts.list) do table.insert(c.contracts.list, table.clone(x)) end
	return c
end

-- prof.ext: small records owned by newer services (RosterService: squad role, daily ration streak;
-- Nov 27 2026). String keys, numbers / booleans / short strings, one level of nesting.
local function cleanExtValue(v, depth)
	local t = type(v)
	if t == "number" then return (v == v and v > -1e9 and v < 1e9) and v or nil end
	if t == "boolean" then return v end
	if t == "string" then return #v <= 64 and v or nil end
	if t == "table" and depth < 2 then
		local out, n = {}, 0
		for k, x in pairs(v) do
			if type(k) == "string" and #k <= 24 then
				local c = cleanExtValue(x, depth + 1)
				if c ~= nil then out[k] = c n += 1 end
				if n >= 24 then break end
			end
		end
		return out
	end
	return nil
end
local function cleanExt(e) return type(e) == "table" and cleanExtValue(e, 0) or {} end

local function publish(player)
	local prof = profiles[player]
	if not prof then return end
	player:SetAttribute("Yen", prof.yen)
	local opened = {}
	for id in pairs(prof.safes) do table.insert(opened, id) end
	table.sort(opened)
	player:SetAttribute("SafesOpened", table.concat(opened, ","))
	local n = 0
	for _ in pairs(prof.files) do n += 1 end
	player:SetAttribute("FilesFound", n)
	do
		local rn, e = 0, {}
		for id in pairs(prof.files) do if FILE[id] and FILE[id].road then rn += 1 end end
		player:SetAttribute("RoadFiles", rn)
		for id in pairs(type(prof.ext) == "table" and type(prof.ext.ends) == "table" and prof.ext.ends or {}) do table.insert(e, id) if id == "neutral" then player:SetAttribute("UnlockedTitle_Comrade", true) end end
		table.sort(e)
		player:SetAttribute("Endings", table.concat(e, ","))
	end
	for _, o in ipairs(WardInfo.Ofuda) do
		player:SetAttribute("Ofuda_" .. o.key, prof.ofuda[o.key] or 0)
	end
	for id in pairs(WeaponUpgrades.WEAPONS) do
		player:SetAttribute("Upg_" .. id, WeaponUpgrades.encode(prof.upgrades[id]))
	end
	for id in pairs(Attach.GUNS) do player:SetAttribute("Att_" .. id, prof.attach and prof.attach[id] or nil) end
	for _, id in ipairs(SpellData.ORDER) do
		player:SetAttribute("SpellLv_" .. id, prof.spells[id] or SpellData.SPELLS[id].start or 0)
	end
	player:SetAttribute("SpellLoadout", table.concat(loadoutOf(prof), ","))
	local seen = {}
	for k in pairs(prof.combos or {}) do table.insert(seen, k) end
	table.sort(seen)
	player:SetAttribute("CombosSeen", table.concat(seen, ","))
	player:SetAttribute("OfferingDay", prof.daily.day)
	player:SetAttribute("OfferingStreak", prof.daily.streak)
	player:SetAttribute("Campaign1Done", prof.campaign1Done == true)
	player:SetAttribute("Campaign2Done", prof.campaign2Done == true)
	player:SetAttribute("Campaign3Done", prof.campaign3Done == true)
	for _, k in ipairs(SanctuaryData.STATS) do player:SetAttribute("Stat_" .. k, prof.stats[k] or 0) end
	for _, k in ipairs(SanctuaryData.ORDER) do
		local lv = prof.camp[k] or 0
		local def = SanctuaryData.STATIONS[k].levels[lv]
		player:SetAttribute("Camp_" .. k, lv)
		player:SetAttribute("CampReady_" .. k, def ~= nil and def.give ~= nil and (prof.stats.Raids or 0) > (prof.claims[k] or 0))
	end
	applyVigor(player)
end

local function loadProfile(player)
	local prof = { yen = WardInfo.StartingYen, files = {}, safes = {}, ofuda = {}, upgrades = {}, attach = {}, spells = {}, loadout = {}, combos = {}, daily = { day = 0, streak = 0 },
		stats = cleanStats(nil), camp = {}, claims = {}, prog = cleanProg(nil), campaign1Done = false, campaign2Done = false, campaign3Done = false, ext = {},
		canSave = false, dirty = false, ready = false }
	if store and player.UserId > 0 then
		local claimed, stored, failed = false, nil, true
		local t0, errors = os.clock(), 0
		while true do
			local ok, err = pcall(function()
				store:UpdateAsync(keyFor(player), function(old)
					old = type(old) == "table" and old or nil
					if old and lockIsForeign(old.lock) then
						stored, claimed = old, false
						return nil -- another server still owns this save; don't write
					end
					local d = old or { v = 1, yen = WardInfo.StartingYen, files = {}, safes = {} }
					d.lock = { job = game.JobId, t = os.time() }
					stored, claimed = d, true
					return d
				end)
			end)
			if ok then
				failed = false
				if claimed then break end
				-- the server the player just teleported from still owns the save:
				-- it lets go when they leave it, so wait for that
				if os.clock() - t0 > LOCK_WAIT then break end
			else
				errors += 1
				warn(("[WardSecrets] Load attempt %d for %s failed: %s"):format(errors, player.Name, tostring(err)))
				-- Studio without "Enable Studio Access to API Services": retrying won't help
				if errors >= 4 or tostring(err):find("API access") or tostring(err):find("StudioAccessToApis") then break end
			end
			if not player.Parent then return end
			task.wait(ok and 1.5 or math.min(2 ^ errors, 8))
		end
		if stored then
			prof.yen = cleanYen(stored.yen)
			prof.files = cleanSet(stored.files, FILE)
			prof.safes = cleanSet(stored.safes, Data.Safes)
			prof.ofuda = cleanOfuda(stored.ofuda)
			prof.upgrades = cleanUpgrades(stored.upgrades)
			prof.attach = cleanAttach(stored.attach)
			prof.spells = cleanSpells(stored.spells)
			prof.loadout = cleanLoadout(stored.loadout)
			prof.combos = cleanCombos(stored.combos)
			prof.daily = cleanDaily(stored.daily)
			prof.stats = cleanStats(stored.stats)
			prof.camp = cleanCamp(stored.camp)
			prof.claims = cleanClaims(stored.claims)
			prof.prog = cleanProg(stored.prog)
			prof.campaign1Done = stored.campaign1Done == true
			prof.campaign2Done = stored.campaign2Done == true
			prof.campaign3Done = stored.campaign3Done == true
			prof.ext = cleanExt(stored.ext)
			for id in pairs(type(prof.ext.road) == "table" and prof.ext.road or {}) do if FILE[id] then prof.files[id] = true end end -- found on the Highway: ext is kept by every place
		end
		prof.canSave = claimed and not failed
		if not prof.canSave then
			warn(("[WardSecrets] %s's progress couldn't be claimed - playing without saving this session"):format(player.Name))
		end
	end
	if not player.Parent then return end
	prof.ready = true
	profiles[player] = prof
	publish(player)
end

local function saveProfile(player, release)
	local prof = profiles[player]
	if not prof or not prof.canSave or not store then return end
	local snap = { yen = prof.yen, files = table.clone(prof.files), safes = table.clone(prof.safes), ofuda = table.clone(prof.ofuda),
		upgrades = copyUpgrades(prof.upgrades), attach = table.clone(prof.attach or {}), spells = table.clone(prof.spells), loadout = table.clone(prof.loadout or {}), combos = table.clone(prof.combos or {}), daily = table.clone(prof.daily),
		stats = table.clone(prof.stats), camp = table.clone(prof.camp), claims = table.clone(prof.claims), prog = copyProg(prof.prog),
		campaign1Done = prof.campaign1Done == true, campaign2Done = prof.campaign2Done == true, campaign3Done = prof.campaign3Done == true, ext = cleanExt(prof.ext) }
	prof.dirty = false
	for attempt = 1, 3 do
		local lost = false
		local ok, err = pcall(function()
			store:UpdateAsync(keyFor(player), function(old)
				if type(old) == "table" and lockIsForeign(old.lock) then
					lost = true
					return nil
				end
				return { v = 1, yen = snap.yen, files = snap.files, safes = snap.safes, ofuda = snap.ofuda, upgrades = snap.upgrades, attach = snap.attach,
					spells = snap.spells, loadout = snap.loadout, combos = snap.combos, daily = snap.daily,
					stats = snap.stats, camp = snap.camp, claims = snap.claims, prog = snap.prog,
					campaign1Done = snap.campaign1Done, campaign2Done = snap.campaign2Done, campaign3Done = snap.campaign3Done, ext = snap.ext, lock = (not release) and { job = game.JobId, t = os.time() } or nil }
			end)
		end)
		if ok then
			if lost then
				prof.canSave = false
				warn("[WardSecrets] Another server took over " .. player.Name .. "'s save - stopped saving here")
			end
			return
		end
		warn(("[WardSecrets] Save attempt %d for %s failed: %s"):format(attempt, player.Name, tostring(err)))
		task.wait(attempt)
	end
	prof.dirty = true
end

-- At most one write per player every SAVE_GAP seconds. The first change saves
-- at once; a burst (shrine equips, shop clicks) folds into one trailing save,
-- so the DataStore queue for that key never fills up and drops a write. The
-- autosave, PlayerRemoving and BindToClose still save exactly as before.
local SAVE_GAP = 7
local lastSave, saveQueued = {}, {}
local function saveSoon(player)
	if saveQueued[player] then return end
	local waitFor = (lastSave[player] or -math.huge) + SAVE_GAP - os.clock()
	if waitFor <= 0 then
		lastSave[player] = os.clock()
		task.spawn(saveProfile, player, false)
		return
	end
	saveQueued[player] = true
	task.delay(waitFor, function()
		saveQueued[player] = nil
		local prof = profiles[player]
		if prof and not prof.leaving and player.Parent then
			lastSave[player] = os.clock()
			saveProfile(player, false)
		end
	end)
end

Players.PlayerAdded:Connect(loadProfile)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(loadProfile, p) end
-- other server scripts (ProgressionService) read and change the loaded profile through these
_G.TLN_GetProfile = function(p) local pr = profiles[p] return pr and pr.ready and pr or nil end
_G.TLN_DirtyProfile = function(p) local pr = profiles[p] if pr then pr.dirty = true end end
-- Vigor is re-applied on every spawn (a new character starts at 100)
local function watchSpawns(player)
	player.CharacterAdded:Connect(function(char)
		char:WaitForChild("Humanoid", 10)
		task.wait(0.2)
		applyVigor(player)
	end)
end
Players.PlayerAdded:Connect(watchSpawns)
for _, p in ipairs(Players:GetPlayers()) do watchSpawns(p) end

Players.PlayerRemoving:Connect(function(player)
	local leaving = profiles[player]
	if leaving then leaving.leaving = true end
	saveProfile(player, true)
	profiles[player] = nil
	buckets[player] = nil
	lastSave[player] = nil
	saveQueued[player] = nil
end)

task.spawn(function()
	while true do
		task.wait(AUTOSAVE)
		for player, prof in pairs(profiles) do
			if prof.canSave and not prof.leaving and player.Parent then
				-- also refreshes the session lock so it never goes stale
				lastSave[player] = os.clock()
				task.spawn(saveProfile, player, false)
			end
		end
	end
end)

game:BindToClose(function()
	local pending = 0
	for _, p in ipairs(Players:GetPlayers()) do
		pending += 1
		task.spawn(function()
			saveProfile(p, true)
			pending -= 1
		end)
	end
	local t0 = os.clock()
	local limit = RunService:IsStudio() and 3 or 25
	while pending > 0 and os.clock() - t0 < limit do task.wait(0.1) end
end)

---------------------------------------------------------------------------
-- Squad Bonus (+15% Yen & XP per extra survivor in server, max +45%)
---------------------------------------------------------------------------
local _isMatchPlace = false
do
	local okCfg, cfg = pcall(function()
		return require(ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("PlaceConfig"))
	end)
	if okCfg and type(cfg) == "table" and cfg.isMatch then _isMatchPlace = cfg.isMatch() end
end

local function syncSquadBonus()
	local extra = math.clamp(#Players:GetPlayers() - 1, 0, 3)
	local pct = extra * 15
	for _, p in ipairs(Players:GetPlayers()) do
		p:SetAttribute("SquadBonusPct", pct)
	end
end
Players.PlayerAdded:Connect(function() task.defer(syncSquadBonus) end)
Players.PlayerRemoving:Connect(function() task.defer(syncSquadBonus) end)
syncSquadBonus()

---------------------------------------------------------------------------
-- Yen
---------------------------------------------------------------------------
local function addYen(player, amount)
	local prof = profiles[player]
	amount = math.floor(tonumber(amount) or 0)
	if not prof or amount == 0 then return false end
	if amount > 0 then
		local mult = 1
		if player:GetAttribute("Pass_VIP") == true then mult *= 1.25 end
		if _isMatchPlace then
			local sqPct = tonumber(player:GetAttribute("SquadBonusPct")) or 0
			if sqPct > 0 then mult *= (1 + sqPct / 100) end
		end
		if mult ~= 1 then amount = math.floor(amount * mult + 0.5) end
	end
	prof.yen = math.clamp(prof.yen + amount, 0, WardInfo.MaxYen)
	prof.dirty = true
	player:SetAttribute("Yen", prof.yen)
	return true
end

addYenHook.Event:Connect(function(player, amount)
	if typeof(player) == "Instance" and player:IsA("Player") then addYen(player, amount) end
end)

local campDoneHook = hooks:FindFirstChild("CampaignComplete") or Instance.new("BindableEvent")
campDoneHook.Name = "CampaignComplete"
campDoneHook.Parent = hooks
campDoneHook.Event:Connect(function(player, chapterNum)
	if typeof(player) ~= "Instance" or not player:IsA("Player") then return end
	local prof = profiles[player]
	if not prof then return end
	local ch = math.clamp(math.floor(tonumber(chapterNum) or 1), 1, 3)
	local field = ("campaign%dDone"):format(ch)
	local attr  = ("Campaign%dDone"):format(ch)
	if not prof[field] then
		prof[field] = true
		prof.dirty = true
		player:SetAttribute(attr, true)
		saveSoon(player)
	end
end)

-- kills: WeaponServer / MeleeServer tag the zombie with LastHitBy = UserId
local enemies = folder(workspace, "Enemies")
local function watchEnemy(model)
	if not model:IsA("Model") then return end
	local hum = model:FindFirstChildOfClass("Humanoid") or model:WaitForChild("Humanoid", 5)
	if not hum or not hum:IsA("Humanoid") then return end
	hum.Died:Once(function()
		local uid = model:GetAttribute("LastHitBy")
		local p = type(uid) == "number" and Players:GetPlayerByUserId(uid)
		if not p or p:GetAttribute("InGame") ~= true then return end
		local t = model:FindFirstChild("Type")
		local kind = t and t:IsA("StringValue") and t.Value or ""
		-- (on the Highway WaystationService pays the bounty: it grows with the distance)
		if workspace:GetAttribute("PlaceMode") ~= "Endless" then addYen(p, WardInfo.KillReward[kind] or WardInfo.KillReward.default) end
		local prof = profiles[p]
		if prof then
			prof.stats.Kills = (prof.stats.Kills or 0) + 1
			prof.dirty = true
			p:SetAttribute("Stat_Kills", prof.stats.Kills)
		end
	end)
end
for _, m in ipairs(enemies:GetChildren()) do task.spawn(watchEnemy, m) end
enemies.ChildAdded:Connect(function(m) task.spawn(watchEnemy, m) end)

hooks:WaitForChild("PlayerExtracted").Event:Connect(function(player)
	if not (player and player.Parent) then return end
	local prof = profiles[player]
	-- the Sanctuary's generator: +10% per level on the extraction pay
	local gen = prof and prof.camp.Generator or 0
	addYen(player, math.floor(WardInfo.ExtractBonus * (1 + SanctuaryData.EXTRACT_BONUS_PER_LEVEL * gen)))
	if prof then
		prof.stats.Extracts = (prof.stats.Extracts or 0) + 1
		prof.dirty = true
		publish(player)
	end
end)

-- raids (arriving deployed in a match place) and deaths out there, for the hub's survivor stats
local counted = {}
local function bumpStat(player, key)
	local prof = profiles[player]
	if not prof then return end
	prof.stats[key] = (prof.stats[key] or 0) + 1
	prof.dirty = true
	publish(player)
end
local function watchStats(player)
	local function checkRaid()
		local mode = player:GetAttribute("Mode")
		if not IS_LOBBY_W and (mode == "Survival" or mode == "Campaign") and not counted[player] and profiles[player] then
			counted[player] = true
			bumpStat(player, "Raids")
		end
	end
	player:GetAttributeChangedSignal("Mode"):Connect(checkRaid)
	player:GetAttributeChangedSignal("IsDead"):Connect(function()
		if not IS_LOBBY_W and player:GetAttribute("IsDead") == true and player:GetAttribute("InGame") == true then
			bumpStat(player, "Deaths")
		end
	end)
	-- the profile can finish loading after the arrival set Mode
	task.spawn(function()
		for _ = 1, 90 do
			if not player.Parent then return end
			if profiles[player] then checkRaid() return end
			task.wait(1)
		end
	end)
end
Players.PlayerAdded:Connect(watchStats)
for _, p in ipairs(Players:GetPlayers()) do watchStats(p) end
Players.PlayerRemoving:Connect(function(p) counted[p] = nil end)

---------------------------------------------------------------------------
-- Files
---------------------------------------------------------------------------
local COUNT = { "One", "Two", "Three", "Four" }
local function fileView(f, player)
	local body = f.body
	if f.road then -- the reader is in it
		local names = {}
		for _, p in ipairs(Players:GetPlayers()) do table.insert(names, "Pvt. " .. p.DisplayName) end
		local fill = { me = player and player.DisplayName or "you", squad = table.concat(names, "\n"), count = COUNT[math.clamp(#names, 1, 4)] }
		body = body:gsub("{(%a+)}", fill)
	end
	return { id = f.id, title = f.title, category = f.category, style = f.style, header = f.header, body = body }
end
local okEnds, Ends = pcall(function() return require(modules:WaitForChild("RoadEndings", 5)) end)
-- what is still missing shows as ???, but only as far as you have been on that road
local function roadRows(prof, list)
	local ext = type(prof.ext) == "table" and prof.ext or {}
	local far = tonumber(ext.roadMax) or 0
	for _, f in ipairs(Data.Files) do
		if f.road and not prof.files[f.id] and f.loop <= math.max(far, 0) then table.insert(list, { id = "?" .. f.id, title = "???", category = f.category, style = "typed", locked = true, body = f.where }) end
	end
	if not okEnds or type(Ends) ~= "table" then return end
	local ends = type(ext.ends) == "table" and ext.ends or {}
	if far < 2 and next(ends) == nil then return end
	local have = 0
	for _, id in ipairs(Ends.ORDER) do if ends[id] then have += 1 end end
	local cat = ("Endings   %d / %d"):format(have, #Ends.ORDER)
	for _, id in ipairs(Ends.ORDER) do
		local d = Ends.DEF[id]
		if ends[id] then table.insert(list, { id = "End_" .. id, title = d.title, category = cat, style = "typed", header = d.kind, body = table.concat(d.lines, "\n\n") })
		else table.insert(list, { id = "?End_" .. id, title = "???", category = cat, style = "typed", locked = true, body = d.hint }) end
	end
end

local function syncFiles(player, openId, isNew)
	local prof = profiles[player]
	if not prof then return end
	local list = {}
	for _, f in ipairs(Data.Files) do
		if prof.files[f.id] then table.insert(list, fileView(f, player)) end
	end
	local found = #list
	pcall(roadRows, prof, list)
	fileSync:FireClient(player, { files = list, count = found, total = #Data.Files, categories = Data.Categories, open = openId, isNew = isNew })
end

_G.TLN_SyncFiles = function(p) if profiles[p] then syncFiles(p) end end
fileSync.OnServerEvent:Connect(function(player)
	if not allow(player, "FileSync", 0.5, 3) then return end
	local t0 = os.clock()
	while not profiles[player] and player.Parent and os.clock() - t0 < 20 do task.wait(0.25) end
	syncFiles(player)
end)

local function promptOn(part, props)
	local p = Instance.new("ProximityPrompt")
	for k, v in pairs(props) do
		if k ~= "attrs" then p[k] = v end
	end
	for k, v in pairs(props.attrs or {}) do p:SetAttribute(k, v) end
	p.RequiresLineOfSight = false
	p.Exclusivity = Enum.ProximityPromptExclusivity.OneGlobally
	p.Parent = part
	return p
end

local function setupFile(model)
	local f = FILE[model:GetAttribute("FileId") or ""]
	local part = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if not f or not part or part:FindFirstChild("ReadPrompt") then return end
	local prompt = promptOn(part, { Name = "ReadPrompt", ActionText = "Read", ObjectText = "File",
		HoldDuration = 0, MaxActivationDistance = 7, attrs = { FileId = f.id } })
	prompt.Triggered:Connect(function(player)
		local prof = profiles[player]
		if not prof or not allow(player, "Read", 2, 3) then return end
		if not near(player, part.Position, READ_RANGE) then return end
		local isNew = not prof.files[f.id]
		if isNew then
			prof.files[f.id] = true
			if f.road and type(prof.ext) == "table" then prof.ext.road = type(prof.ext.road) == "table" and prof.ext.road or {} prof.ext.road[f.id] = true end
			prof.dirty = true
			publish(player)
		end
		syncFiles(player, f.id, isNew)
	end)
end

local filesFolder = folder(secrets, "Files")
for _, m in ipairs(filesFolder:GetChildren()) do setupFile(m) end
filesFolder.ChildAdded:Connect(setupFile)

---------------------------------------------------------------------------
-- Safes
---------------------------------------------------------------------------
local safesFolder = folder(secrets, "Safes")
local function safeModel(id)
	for _, m in ipairs(safesFolder:GetChildren()) do
		if m:GetAttribute("SafeId") == id then return m end
	end
	return nil
end

local function setupSafe(model)
	local id = model:GetAttribute("SafeId")
	local s = id and Data.Safes[id]
	local part = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if not s or not part or part:FindFirstChild("SafePrompt") then return end
	-- the client opens the dial when this prompt is triggered (SafeDial)
	promptOn(part, { Name = "SafePrompt", ActionText = "Open", ObjectText = s.label,
		HoldDuration = 0, MaxActivationDistance = 7, attrs = { SafeId = id } })
end
for _, m in ipairs(safesFolder:GetChildren()) do setupSafe(m) end
safesFolder.ChildAdded:Connect(setupSafe)

-- one world pickup (used when a reward doesn't fit in the inventory)
local function dropPickup(id, qty, pos)
	local template = templates:FindFirstChild(id)
	if not template then return false end
	local m = template:Clone()
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false end
		if d:IsA("ProximityPrompt") then d:Destroy() end
	end
	local q = m:FindFirstChild("Quantity")
	if not q then q = Instance.new("IntValue"); q.Name = "Quantity"; q.Parent = m end
	q.Value = qty
	m:PivotTo(CFrame.new(pos) * m:GetPivot().Rotation)
	m:SetAttribute("LootDrop", true)
	m:SetAttribute("SpawnedAt", os.clock())
	m.Parent = itemsFolder
	return true
end

local function grant(player, list, dropAt)
	local given, changed = {}, false
	for i, e in ipairs(list) do
		local id, q = e[1], e[2]
		if ItemRegistry.get(id) then
			if ServerInventory.AddItem(player, id, q) then
				changed = true
				table.insert(given, { id = id, q = q })
			elseif dropAt then
				local a = i * 2.1
				dropPickup(id, q, dropAt + Vector3.new(math.cos(a) * 2, 0.3, math.sin(a) * 2))
				table.insert(given, { id = id, q = q, dropped = true })
			end
		end
	end
	if changed then hooks.InventoryChanged:Fire(player) end
	return given
end

safeTry.OnServerInvoke = function(player, safeId, entries)
	if not allow(player, "SafeTry", 1, 2) then return false, "busy" end
	if type(safeId) ~= "string" or type(entries) ~= "table" then return false, "bad" end
	local s = Data.Safes[safeId]
	local prof = profiles[player]
	if not s or not prof then return false, "bad" end
	local model = safeModel(safeId)
	if not model or not near(player, model:GetPivot().Position, SAFE_RANGE) then return false, "far" end
	if prof.safes[safeId] then return false, "empty" end
	if #entries ~= #s.combo then return false, "wrong" end
	for i, want in ipairs(s.combo) do
		local e = entries[i]
		if type(e) ~= "table" then return false, "bad" end
		local dir, num = e[1], e[2]
		if dir ~= "L" and dir ~= "R" then return false, "bad" end
		if type(num) ~= "number" or num ~= num or num ~= math.floor(num) or num < 0 or num >= WardInfo.DialNumbers then return false, "bad" end
		if dir ~= want[1] or num ~= want[2] then return false, "wrong" end
	end
	prof.safes[safeId] = true
	prof.dirty = true
	addYen(player, s.yen or 0)
	publish(player)
	local given = grant(player, s.items or {}, model:GetPivot().Position)
	print(("[WardSecrets] %s cracked the %s"):format(player.Name, s.label))
	return true, { yen = s.yen or 0, items = given }
end

---------------------------------------------------------------------------
-- Keys: put each key back on its note while its locker is still locked and
-- nobody is carrying one.
---------------------------------------------------------------------------
local containers = folder(workspace, "LootContainers")
local function lockStillLocked(keyId)
	for _, m in ipairs(containers:GetChildren()) do
		if m:GetAttribute("RequiresKey") == keyId and m:GetAttribute("Unlocked") ~= true then return true end
	end
	return false
end
local function keyAccountedFor(keyId)
	if itemsFolder:FindFirstChild(keyId) then return true end
	for _, p in ipairs(Players:GetPlayers()) do
		if ServerInventory.GetTotalQuantity(p, keyId) > 0 then return true end
	end
	return false
end
local function fileProp(fileId)
	for _, m in ipairs(filesFolder:GetChildren()) do
		if m:GetAttribute("FileId") == fileId then return m end
	end
	return nil
end
local function spawnKey(keyId, info)
	local template = templates:FindFirstChild(keyId)
	local note = fileProp(info.file)
	local paper = note and (note.PrimaryPart or note:FindFirstChildWhichIsA("BasePart", true))
	if not template or not paper then return end
	local m = template:Clone()
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false end
	end
	local q = m:FindFirstChild("Quantity")
	if not q then q = Instance.new("IntValue"); q.Name = "Quantity"; q.Parent = m end
	q.Value = 1
	-- lying on the paper, a little off-center
	local top = paper.CFrame * CFrame.new(paper.Size.X * 0.1, paper.Size.Y / 2 + 0.01, paper.Size.Z * 0.12)
	m:PivotTo(top * CFrame.Angles(0, math.rad(35), 0))
	m.Parent = itemsFolder
end
task.spawn(function()
	if workspace:GetAttribute("PlaceMode") == "Endless" then return end
	task.wait(5)
	while true do
		for keyId, info in pairs(Data.Keys) do
			if lockStillLocked(keyId) and not keyAccountedFor(keyId) then
				local ok, err = pcall(spawnKey, keyId, info)
				if not ok then warn("[WardSecrets] key spawn failed: " .. tostring(err)) end
			end
		end
		task.wait(15)
	end
end)

---------------------------------------------------------------------------
-- Vending machine (Sanctuary)
---------------------------------------------------------------------------
-- Every machine: Lobby.VendingMachine plus any model tagged "ShopMachine" (the market konbini's
-- machines, Nov 2026). A purchase is allowed next to any of them.
local CollectionService = game:GetService("CollectionService")
local function vendingMachines()
	local list = {}
	local lobby = workspace:FindFirstChild("Lobby")
	local main = lobby and lobby:FindFirstChild("VendingMachine")
	if main then table.insert(list, main) end
	for _, m in ipairs(CollectionService:GetTagged("ShopMachine")) do
		if m:IsDescendantOf(workspace) and m ~= main then table.insert(list, m) end
	end
	return list
end
local function nearMachine(player)
	for _, vm in ipairs(vendingMachines()) do
		if near(player, vm:GetPivot().Position, WardInfo.Shop.range) then return vm end
	end
	if hubReach(player) then return vendingMachines()[1] end
	return nil
end
local function wireMachine(vm)
	local part = vm and (vm.PrimaryPart or vm:FindFirstChildWhichIsA("BasePart", true))
	if part and not part:FindFirstChild("ShopPrompt") then
		promptOn(part, { Name = "ShopPrompt", ActionText = "Buy & sell", ObjectText = vm:GetAttribute("ShopName") or "Vending Machine",
			HoldDuration = 0, MaxActivationDistance = 8, attrs = { Shop = true } })
	end
end

task.spawn(function()
	local lobby = workspace:FindFirstChild("Lobby")
	if not lobby then return end -- match place: no machine
	wireMachine(lobby:WaitForChild("VendingMachine", 30))
	for _, m in ipairs(CollectionService:GetTagged("ShopMachine")) do wireMachine(m) end
	CollectionService:GetInstanceAddedSignal("ShopMachine"):Connect(wireMachine)
end)

shopRequest.OnServerInvoke = function(player, key)
	if not allow(player, "Shop", 4, 4) then return false, "Slow down." end
	if type(key) ~= "string" then return false, "Unknown item." end
	local entry = WardInfo.ShopByKey[key]
	local prof = profiles[player]
	if not entry or not prof or not ItemRegistry.get(entry.id) then return false, "Unknown item." end
	if player:GetAttribute("InGame") == true then return false, "The machine is back in the Sanctuary." end
	if not nearMachine(player) then return false, "You're too far from the machine." end
	if prof.yen < entry.price then return false, "Not enough yen." end
	local ok = ServerInventory.AddItem(player, entry.id, entry.qty)
	if not ok then return false, "Your inventory is full." end
	addYen(player, -entry.price)
	hooks.InventoryChanged:Fire(player)
	return true, { id = entry.id, qty = entry.qty, yen = prof.yen }
end

-- Selling (Nov 17 2026): the same machines buy items back at SellPrices.unit(id) each.
sellRequest.OnServerInvoke = function(player, id, qty)
	if not allow(player, "Sell", 4, 6) then return false, "Slow down." end
	if type(id) ~= "string" then return false, "Unknown item." end
	qty = tonumber(qty)
	if not qty or qty ~= qty or qty < 1 or qty > 999 or qty % 1 ~= 0 then return false, "Bad amount." end
	local prof = profiles[player]
	local unit = SellPrices.unit(id)
	if not prof or not unit or unit <= 0 then return false, "The machine won't take that." end
	if player:GetAttribute("InGame") == true then return false, "The machine is back in the Sanctuary." end
	if not nearMachine(player) then return false, "You're too far from the machine." end
	local have = ServerInventory.GetTotalQuantity(player, id)
	if have < qty then return false, "You don't have that many." end
	ServerInventory.RemoveById(player, id, qty)
	local sold = have - ServerInventory.GetTotalQuantity(player, id)
	if sold <= 0 then return false, "The machine jammed. Nothing was taken." end
	local earned = unit * sold
	addYen(player, earned)
	hooks.InventoryChanged:Fire(player)
	saveSoon(player)
	print(("[WardSecrets] %s sold %s x%d for %d"):format(player.Name, id, sold, earned))
	return true, { id = id, qty = sold, earned = earned, yen = prof.yen }
end

---------------------------------------------------------------------------
-- Daily offering (Nov 17 2026): the gabled shrine's offering box, once per UTC day
---------------------------------------------------------------------------
local OFFERING_RANGE = 10
local DAY = 86400
-- what the box gives on day 1..7 of a streak (day 8+ repeats day 7)
local OFFERING_REWARDS = {
	{ yen = 250, id = "GreenHerb", qty = 1 },
	{ yen = 300, id = "Ammo9mm", qty = 15 },
	{ yen = 350, id = "Scrap", qty = 2 },
	{ yen = 400, id = "GunPowder", qty = 2 },
	{ yen = 450, id = "AmmoShotgun", qty = 6 },
	{ yen = 500, id = "AmmoRifle", qty = 20 },
	{ yen = 700, id = "HealthInjector", qty = 1 },
}
local function today() return math.floor(os.time() / DAY) end

local function offeringBoxes()
	return CollectionService:GetTagged("OfferingBox")
end
local function nearOffering(player)
	for _, b in ipairs(offeringBoxes()) do
		if b:IsDescendantOf(workspace) and near(player, b:GetPivot().Position, OFFERING_RANGE) then return b end
	end
	return nil
end
local function wireOffering(box)
	local part = box and (box:IsA("BasePart") and box or box.PrimaryPart or box:FindFirstChildWhichIsA("BasePart", true))
	if part and not part:FindFirstChild("OfferingPrompt") then
		promptOn(part, { Name = "OfferingPrompt", ActionText = "Make an offering", ObjectText = "Offering box (daily)",
			HoldDuration = 0.6, MaxActivationDistance = 8, attrs = { Offering = true } })
	end
end
task.spawn(function()
	if not require(modules:WaitForChild("PlaceConfig")).isLobby() then return end
	for _, b in ipairs(offeringBoxes()) do wireOffering(b) end
	CollectionService:GetInstanceAddedSignal("OfferingBox"):Connect(wireOffering)
end)

offeringRequest.OnServerInvoke = function(player)
	if not allow(player, "Offering", 1, 2) then return false, "Slow down." end
	local prof = profiles[player]
	if not prof then return false, "The shrine is quiet. Try again in a moment." end
	if player:GetAttribute("InGame") == true then return false, "The shrine is back in the Sanctuary." end
	if not nearOffering(player) then return false, "You're too far from the offering box." end
	local d = today()
	if prof.daily.day == d then
		local left = (d + 1) * DAY - os.time()
		return false, ("You've already made today's offering. The box opens again in %dh %02dm."):format(left // 3600, (left % 3600) // 60)
	end
	local streak = (prof.daily.day == d - 1) and (prof.daily.streak + 1) or 1
	local r = OFFERING_REWARDS[math.min(streak, #OFFERING_REWARDS)]
	prof.daily = { day = d, streak = streak }
	prof.dirty = true
	addYen(player, r.yen)
	local gotItem = ItemRegistry.get(r.id) ~= nil and ServerInventory.AddItem(player, r.id, r.qty)
	if gotItem then hooks.InventoryChanged:Fire(player) end
	publish(player)
	saveSoon(player)
	print(("[WardSecrets] %s made offering day %d: +%d yen, %s x%d%s"):format(player.Name, streak, r.yen, r.id, r.qty, gotItem and "" or " (no room)"))
	return true, { streak = streak, yen = r.yen, id = r.id, qty = r.qty, gotItem = gotItem and true or false, balance = prof.yen,
		next = OFFERING_REWARDS[math.min(streak + 1, #OFFERING_REWARDS)] }
end

---------------------------------------------------------------------------
-- Shrine of purification (Sanctuary): Tainted Specimens + yen -> ofuda
---------------------------------------------------------------------------
local function shrineAltar()
	local lobby = workspace:FindFirstChild("Lobby")
	return lobby and lobby:FindFirstChild("ShrineAltar")
end

task.spawn(function()
	if not require(modules:WaitForChild("PlaceConfig")).isLobby() then return end
	local lobby = workspace:WaitForChild("Lobby", 30)
	local altar = lobby and lobby:WaitForChild("ShrineAltar", 30)
	local part = altar and (altar.PrimaryPart or altar:FindFirstChildWhichIsA("BasePart", true))
	if part and not part:FindFirstChild("ShrinePrompt") then
		promptOn(part, { Name = "ShrinePrompt", ActionText = "Purify", ObjectText = "Shrine",
			HoldDuration = 0, MaxActivationDistance = 9, attrs = { Shrine = true } })
	end
end)

shrineRequest.OnServerInvoke = function(player, key)
	if not allow(player, "Shrine", 2, 3) then return false, "Slow down." end
	if type(key) ~= "string" then return false, "Unknown ofuda." end
	local o = WardInfo.OfudaByKey[key]
	local prof = profiles[player]
	if not o or not prof then return false, "Unknown ofuda." end
	if player:GetAttribute("InGame") == true then return false, "The shrine is back in the Sanctuary." end
	local altar = shrineAltar()
	if not hubReach(player) and (not altar or not near(player, altar:GetPivot().Position, WardInfo.Shrine.range)) then return false, "You're too far from the shrine." end
	local have = prof.ofuda[key] or 0
	local cost = o.levels[have + 1]
	if not cost then return false, "This ofuda is already at full strength." end
	if prof.yen < cost.yen then return false, "Not enough yen for the offering." end
	if ServerInventory.GetTotalQuantity(player, "TaintedSpecimen") < cost.specimens then
		return false, ("The rite needs %d Tainted Specimen%s, carried to the shrine."):format(cost.specimens, cost.specimens > 1 and "s" or "")
	end
	ServerInventory.RemoveById(player, "TaintedSpecimen", cost.specimens)
	addYen(player, -cost.yen)
	prof.ofuda[key] = have + 1
	prof.dirty = true
	publish(player)
	hooks.InventoryChanged:Fire(player)
	saveSoon(player)
	print(("[WardSecrets] %s purified %s to level %d"):format(player.Name, o.name, prof.ofuda[key]))
	return true, { key = key, level = prof.ofuda[key], yen = prof.yen }
end

-- Spell rite (SPELLS tab of the shrine): Kegare + yen (+ Tainted Specimens) -> unseal / level a spell
spellRequest.OnServerInvoke = function(player, id)
	if not allow(player, "Spell", 2, 3) then return false, "Slow down." end
	if type(id) ~= "string" or not SpellData.SPELLS[id] then return false, "Unknown spell." end
	local prof = profiles[player]
	if not prof then return false, "The shrine is waking. Try again." end
	if player:GetAttribute("InGame") == true then return false, "The shrine is back in the Sanctuary." end
	local altar = shrineAltar()
	if not altar or not near(player, altar:GetPivot().Position, WardInfo.Shrine.range) then return false, "You're too far from the shrine." end
	local sp = SpellData.SPELLS[id]
	local have = prof.spells[id] or sp.start or 0
	if have <= 0 and sp.gachaOnly == true then
		return false, sp.name .. " is a Gacha Spell! Unbox it in the Onmyo Grimoire Case first."
	end
	local cost = SpellData.cost(id, have + 1)
	if not cost then return false, sp.name .. " is already at full strength." end
	local spec = cost.specimens or 0
	if prof.yen < (cost.yen or 0) then return false, "Not enough yen for the offering." end
	if ServerInventory.GetTotalQuantity(player, SpellData.KEGARE_ITEM) < (cost.kegare or 0) then
		return false, ("The rite needs %d Kegare, carried to the shrine."):format(cost.kegare)
	end
	if spec > 0 and ServerInventory.GetTotalQuantity(player, "TaintedSpecimen") < spec then
		return false, ("The rite needs %d Tainted Specimen%s as well."):format(spec, spec > 1 and "s" or "")
	end
	if (cost.kegare or 0) > 0 then ServerInventory.RemoveById(player, SpellData.KEGARE_ITEM, cost.kegare) end
	if spec > 0 then ServerInventory.RemoveById(player, "TaintedSpecimen", spec) end
	addYen(player, -(cost.yen or 0))
	prof.spells[id] = have + 1
	prof.dirty = true
	publish(player)
	hooks.InventoryChanged:Fire(player)
	saveSoon(player)
	print(("[WardSecrets] %s raised %s to level %d"):format(player.Name, sp.name, prof.spells[id]))
	return true, { id = id, level = prof.spells[id], yen = prof.yen }
end

-- Gacha Spell Unlock hook (used by LootboxService when unboxing Covert/Mythic spells from Onmyo Grimoire Case)
-- First pull unlocks Lv 1 permanently; duplicate pulls auto-level up +1 (up to Lv 5)!
_G.TLN_UnlockGachaSpell = function(player, spellId)
	local prof = profiles[player]
	local sp = type(spellId) == "string" and SpellData.SPELLS[spellId] or nil
	if not prof or not sp then return false, false, 0 end
	local have = prof.spells[spellId] or sp.start or 0
	if have <= 0 then
		prof.spells[spellId] = 1
		prof.dirty = true
		publish(player)
		saveSoon(player)
		print(("[WardSecrets] %s unboxed Gacha Spell %s -> Lv 1"):format(player.Name, sp.name))
		return true, true, 1
	elseif have < SpellData.MAX_LEVEL then
		prof.spells[spellId] = have + 1
		prof.dirty = true
		publish(player)
		saveSoon(player)
		print(("[WardSecrets] %s unboxed duplicate %s -> leveled up to Lv %d"):format(player.Name, sp.name, prof.spells[spellId]))
		return true, false, prof.spells[spellId]
	end
	return true, false, have
end

-- Admin helper: unlock all 20 spells at a chosen level (default Lv 3)
_G.TLN_AdminUnlockAllSpells = function(player, lv)
	local prof = profiles[player]
	if not prof then return false, "Profile not loaded." end
	local targetLv = math.clamp(math.floor(tonumber(lv) or 3), 1, SpellData.MAX_LEVEL)
	for _, id in ipairs(SpellData.ORDER) do
		prof.spells[id] = math.max(prof.spells[id] or 0, targetLv)
	end
	prof.dirty = true
	publish(player)
	saveSoon(player)
	return true, ("Unlocked all %d spells to at least Lv %d!"):format(#SpellData.ORDER, targetLv)
end

-- Equip (SPELLS tab of the shrine): put a learned spell in slot 1-3 (B / N / H); a spell already
-- slotted elsewhere swaps places
spellEquip.OnServerInvoke = function(player, id, slot)
	if not allow(player, "SpellEquip", 4, 6) then return false, "Slow down." end
	local prof = profiles[player]
	if not prof then return false, "The shrine is waking. Try again." end
	if type(id) ~= "string" or type(slot) ~= "number" or slot ~= slot then return false, "Unknown spell." end
	slot = math.floor(slot)
	local sp = SpellData.SPELLS[id]
	if not sp or sp.ultimate or slot < 1 or slot > 3 then return false, "That can't go in a slot." end
	-- (Dec 22 2026) slots are set from the shrine or the Operations Hub's Armory, anywhere in the Sanctuary; not mid-operation
	if player:GetAttribute("InGame") == true then return false, "Spells are slotted in the Sanctuary, before you deploy." end
	if (prof.spells[id] or sp.start or 0) <= 0 then return false, sp.name .. " is still sealed." end
	local lo = loadoutOf(prof)
	local was = table.find(lo, id)
	if was then lo[was] = lo[slot] end
	lo[slot] = id
	prof.loadout = lo
	prof.dirty = true
	publish(player)
	saveSoon(player)
	return true, table.concat(lo, ",")
end

-- SpellService (ward) fires GameHooks.ComboSeen the first time... and every time a combo goes off:
-- remember it, so the shrine can name it
do
	local h = hooks:FindFirstChild("ComboSeen")
	if not h then
		h = Instance.new("BindableEvent")
		h.Name = "ComboSeen"
		h.Parent = hooks
	end
	h.Event:Connect(function(player, key)
		local prof = profiles[player]
		if not prof or type(key) ~= "string" or not SpellData.COMBOS[key] then return end
		prof.combos = prof.combos or {}
		if prof.combos[key] then return end
		prof.combos[key] = true
		prof.dirty = true
		publish(player)
		saveSoon(player)
	end)
end

---------------------------------------------------------------------------
-- Gunsmith's workbench (Sanctuary): yen + Scrap -> weapon tune-ups
---------------------------------------------------------------------------
local BENCH_RANGE = 10
-- Every bench: Lobby.Workbench plus any model tagged "GunsmithBench" (the market gunsmith, Nov 2026).
local function benches()
	local list = {}
	local lobby = workspace:FindFirstChild("Lobby")
	local main = lobby and lobby:FindFirstChild("Workbench")
	if main then table.insert(list, main) end
	for _, m in ipairs(game:GetService("CollectionService"):GetTagged("GunsmithBench")) do
		if m:IsDescendantOf(workspace) and m ~= main then table.insert(list, m) end
	end
	return list
end
local function nearBench(player)
	for _, b in ipairs(benches()) do
		if near(player, b:GetPivot().Position, BENCH_RANGE) then return b end
	end
	if hubReach(player) then return benches()[1] end
	return nil
end
local function wireBench(bench)
	local part = bench and (bench.PrimaryPart or bench:FindFirstChildWhichIsA("BasePart", true))
	if part and not part:FindFirstChild("GunsmithPrompt") then
		promptOn(part, { Name = "GunsmithPrompt", ActionText = "Craft and upgrade", ObjectText = bench:GetAttribute("ShopName") or "Workbench",
			HoldDuration = 0, MaxActivationDistance = 8, attrs = { Gunsmith = true } })
	end
end

task.spawn(function()
	if not require(modules:WaitForChild("PlaceConfig")).isLobby() then return end
	local lobby = workspace:WaitForChild("Lobby", 30)
	wireBench(lobby and lobby:WaitForChild("Workbench", 30))
	local CS = game:GetService("CollectionService")
	for _, m in ipairs(CS:GetTagged("GunsmithBench")) do wireBench(m) end
	CS:GetInstanceAddedSignal("GunsmithBench"):Connect(wireBench)
end)

-- CRAFTING TABLE (Dec 24 2026): make, fit, take off and upgrade weapon parts; make weapons. The client only asks.
local attachRequest = remote("AttachRequest", "RemoteFunction")
attachRequest.OnServerInvoke = function(player, action, weaponId, part)
	if not allow(player, "Attach", 5, 5) then return false, "Slow down." end
	local prof = profiles[player]
	if type(action) ~= "string" or type(weaponId) ~= "string" or not prof then return false, "Try again." end
	if player:GetAttribute("InGame") == true then return false, "The table is back in the Sanctuary." end
	if not nearBench(player) then return false, "You're too far from the table." end
	if action == "craft" then
		local c = Realism.CRAFT[weaponId]
		if not c or not ItemRegistry.get(weaponId) then return false, "You can't make that." end
		if prof.yen < c.yen then return false, "Not enough yen." end
		if ServerInventory.GetTotalQuantity(player, "Scrap") < c.scrap then return false, ("You need %d Scrap."):format(c.scrap) end
		if not ServerInventory.AddItem(player, weaponId, 1) then return false, "Your inventory is full." end
		ServerInventory.RemoveById(player, "Scrap", c.scrap)
		addYen(player, -c.yen)
		prof.dirty = true
		hooks.InventoryChanged:Fire(player)
		saveSoon(player)
		return true, { made = weaponId }
	end
	if type(part) ~= "string" or not Attach.fits(weaponId, part) or not ItemRegistry.get(weaponId) then return false, "That doesn't fit." end
	if ServerInventory.GetTotalQuantity(player, weaponId) < 1 then return false, "Bring the weapon to the table first." end
	prof.attach = prof.attach or {}
	local set = Attach.parse(weaponId, prof.attach[weaponId])
	local have = set[part]
	if action == "make" or action == "upgrade" then
		if action == "make" and have then return false, "You already have it." end
		if action == "upgrade" and not have then return false, "Make it first." end
		local level = have and have.level + 1 or 1
		local yen, scrap = Attach.cost(part, level)
		if not yen then return false, "It can't get any better." end
		if prof.yen < yen then return false, "Not enough yen." end
		if ServerInventory.GetTotalQuantity(player, "Scrap") < scrap then return false, ("You need %d Scrap."):format(scrap) end
		ServerInventory.RemoveById(player, "Scrap", scrap)
		addYen(player, -yen)
		set[part] = { level = level, on = have and have.on or false }
		hooks.InventoryChanged:Fire(player)
	elseif action == "off" then
		if have then have.on = false end
	elseif action ~= "fit" or not have then
		return false, "Make it first."
	end
	if action == "fit" or action == "make" then -- a new part goes straight on
		for p, e in pairs(set) do
			if Attach.PARTS[p].slot == Attach.PARTS[part].slot then e.on = p == part end
		end
	end
	prof.attach[weaponId] = Attach.encode(weaponId, set)
	prof.dirty = true
	publish(player)
	saveSoon(player)
	return true, { weaponId = weaponId, part = part, level = set[part] and set[part].level }
end

upgradeRequest.OnServerInvoke = function(player, weaponId, stat)
	if not allow(player, "Upgrade", 3, 3) then return false, "Slow down." end
	if type(weaponId) ~= "string" or type(stat) ~= "string" then return false, "Unknown weapon." end
	local prof = profiles[player]
	if not prof or not WeaponUpgrades.spec(weaponId) or not ItemRegistry.get(weaponId) then return false, "Unknown weapon." end
	if player:GetAttribute("InGame") == true then return false, "The bench is back in the Sanctuary." end
	if not nearBench(player) then return false, "You're too far from the bench." end
	if ServerInventory.GetTotalQuantity(player, weaponId) < 1 then return false, "Bring the weapon to the bench first." end
	local levels = prof.upgrades[weaponId] or {}
	local have = levels[stat] or 0
	local yen, scrap = WeaponUpgrades.cost(weaponId, stat, have + 1)
	if not yen then return false, "There's nothing left to get out of that." end
	if prof.yen < yen then return false, "Not enough yen." end
	if ServerInventory.GetTotalQuantity(player, "Scrap") < scrap then
		return false, ("The work needs %d Scrap, carried to the bench."):format(scrap)
	end
	ServerInventory.RemoveById(player, "Scrap", scrap)
	addYen(player, -yen)
	levels[stat] = have + 1
	prof.upgrades[weaponId] = levels
	prof.dirty = true
	publish(player)
	hooks.InventoryChanged:Fire(player)
	saveSoon(player)
	print(("[WardSecrets] %s tuned %s: %s -> %d"):format(player.Name, weaponId, stat, levels[stat]))
	return true, { weaponId = weaponId, stat = stat, level = levels[stat], yen = prof.yen, scrap = scrap }
end

---------------------------------------------------------------------------
-- Sanctuary camp (lobby hub, SANCTUARY tab): build stations, collect per-raid supplies.
-- Costs: yen + materials, taken from what you carry first, then from your stash
-- (InventoryService's GameHooks StashCount / StashTake / StashGive).
---------------------------------------------------------------------------
local function stashHook(name)
	return hooks:FindFirstChild(name) or hooks:WaitForChild(name, 5)
end
local function haveTotal(player, id)
	local h = stashHook("StashCount")
	return ServerInventory.GetTotalQuantity(player, id) + (h and (tonumber(h:Invoke(player, id)) or 0) or 0)
end

campRequest.OnServerInvoke = function(player, action, key)
	if not allow(player, "Camp", 3, 4) then return false, "Slow down." end
	local prof = profiles[player]
	if not prof or not prof.ready then return false, "Your progress is still loading." end
	local def = type(key) == "string" and SanctuaryData.STATIONS[key]
	if not def then return false, "Unknown station." end
	if not hubReach(player) then return false, "Only in the Sanctuary." end
	local level = prof.camp[key] or 0
	if action == "build" then
		local nextDef = def.levels[level + 1]
		if not nextDef then return false, "Fully built." end
		local req = SanctuaryData.requirement(key, level + 1, prof.camp.Generator or 0)
		if req then return false, "Needs " .. req .. " first." end
		if prof.yen < nextDef.yen then return false, "Not enough yen." end
		for id, need in pairs(nextDef.items) do
			if haveTotal(player, id) < need then
				local reg = ItemRegistry.get(id)
				return false, ("Bring %d %s from a raid."):format(need, reg and reg.name or id)
			end
		end
		-- pay: carried first, then the stash
		local take = stashHook("StashTake")
		for id, need in pairs(nextDef.items) do
			local carried = math.min(need, ServerInventory.GetTotalQuantity(player, id))
			if carried > 0 then ServerInventory.RemoveById(player, id, carried) end
			if need - carried > 0 and take then take:Invoke(player, id, need - carried) end
		end
		addYen(player, -nextDef.yen)
		prof.camp[key] = level + 1
		-- a new station's first collection is ready at once
		if level == 0 and nextDef.give then prof.claims[key] = (prof.stats.Raids or 0) - 1 end
		prof.dirty = true
		publish(player)
		hooks.InventoryChanged:Fire(player)
		saveSoon(player)
		print(("[WardSecrets] %s built %s -> %d"):format(player.Name, key, level + 1))
		return true, { key = key, level = level + 1, yen = prof.yen }
	elseif action == "collect" then
		local cur = def.levels[level]
		if not cur or not cur.give then return false, "Nothing to collect here." end
		if (prof.stats.Raids or 0) <= (prof.claims[key] or 0) then return false, "Collect again after your next raid." end
		local give = stashHook("StashGive")
		if not give then return false, "The stash isn't ready yet." end
		local got = {}
		for id, qty in pairs(cur.give) do
			if give:Invoke(player, id, qty) then table.insert(got, { id = id, q = qty }) end
		end
		prof.claims[key] = prof.stats.Raids or 0
		prof.dirty = true
		publish(player)
		saveSoon(player)
		return true, { key = key, got = got }
	end
	return false, "?"
end

local safeCount = 0
for _ in pairs(Data.Safes) do safeCount += 1 end
print(("[WardSecrets] Active - %d files, %d safes, %s"):format(#Data.Files, safeCount, store and "saving on" or "saving off"))

-- (road 1) Dec 24 2026: the Highway's notes and endings

-- (titles 1) Dec 24 2026: titles in the chat
