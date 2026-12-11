-- LootboxService (ServerScriptService)
-- Server-authoritative CS2-style Reliquary Case opening service.
-- Uses earned in-game Yen, transparent odds, 20-open Covert/Mythic pity counter,
-- generous duplicate Yen refunds, and atomic CosmeticService persistence.

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage     = game:GetService("ServerStorage")
local DataStoreService  = game:GetService("DataStoreService")
local RunService        = game:GetService("RunService")

local HG             = ReplicatedStorage:WaitForChild("HorrorGame")
local Modules        = HG:WaitForChild("Modules")
local Remotes        = HG:WaitForChild("Remotes")
local LootboxCatalog = require(Modules:WaitForChild("LootboxCatalog"))
local CosmeticCatalog = require(Modules:WaitForChild("CosmeticCatalog"))

local remote = Remotes:FindFirstChild("LootboxRemote")
if not remote then
	remote = Instance.new("RemoteFunction")
	remote.Name = "LootboxRemote"
	remote.Parent = Remotes
end

local store = nil
pcall(function() store = DataStoreService:GetDataStore("TLN_Lootbox_v1") end)

local rng = Random.new()
local stats = {} -- player -> { opened = n, pity = n, dirty = bool }
local busy = {}

local function publish(player)
	local st = stats[player]
	if not st then return end
	player:SetAttribute("Lootbox_Opened", st.opened)
	player:SetAttribute("Lootbox_Pity", st.pity)
end

local function loadPlayer(player)
	local st = { opened = 0, pity = 0, dirty = false }
	if store and player.UserId > 0 then
		local ok, raw = pcall(function() return store:GetAsync("u_" .. player.UserId) end)
		if ok and type(raw) == "table" then
			st.opened = math.max(0, math.floor(tonumber(raw.opened) or 0))
			st.pity = math.clamp(math.floor(tonumber(raw.pity) or 0), 0, LootboxCatalog.PITY_LIMIT)
		end
	end
	stats[player] = st
	publish(player)
end

local function savePlayer(player)
	local st = stats[player]
	if not st or not st.dirty or not store or player.UserId <= 0 then return end
	st.dirty = false
	local snap = { opened = st.opened, pity = st.pity }
	pcall(function() store:SetAsync("u_" .. player.UserId, snap) end)
end

Players.PlayerAdded:Connect(loadPlayer)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(loadPlayer, p) end
Players.PlayerRemoving:Connect(function(p)
	savePlayer(p)
	stats[p] = nil
	busy[p] = nil
end)
game:BindToClose(function()
	for _, p in ipairs(Players:GetPlayers()) do
		task.spawn(savePlayer, p)
	end
	task.wait(RunService:IsStudio() and 1 or 4)
end)

local function addYen(player, amount)
	local hooks = ServerStorage:FindFirstChild("GameHooks")
	local hook = hooks and hooks:FindFirstChild("AddYen")
	if not hook then return false end
	hook:Fire(player, amount)
	return true
end

local function rollRarity(caseDef, forceHigh)
	if forceHigh then
		-- Pity trigger: 92% Covert, 8% Mythic ★ (keeps 0.5% Mythic truly prestige while guaranteeing Covert at 20 opens)
		return (rng:NextNumber() < 0.08 and caseDef.pool.Mythic) and "Mythic" or "Covert"
	end
	local total = 0
	for _, o in ipairs(caseDef.odds) do total += o.weight end
	local r = rng:NextNumber(0, total)
	local acc = 0
	for _, o in ipairs(caseDef.odds) do
		acc += o.weight
		if r <= acc then return o.rarity end
	end
	return caseDef.odds[1].rarity
end

local function pickFromPool(caseDef, rarityKey)
	local list = caseDef.pool[rarityKey]
	if not list or #list == 0 then
		list = caseDef.pool.Restricted or caseDef.pool.MilSpec
	end
	return list[rng:NextInteger(1, #list)]
end

local function buildReel(caseDef, winRarity, winSkinId)
	local count = LootboxCatalog.REEL_COUNT
	local winIdx = LootboxCatalog.WIN_INDEX
	local cat = caseDef.category or "WeaponSkins"
	local reel = {}
	for i = 1, count do
		if i == winIdx then
			reel[i] = { skinId = winSkinId, rarity = winRarity, category = LootboxCatalog.resolveCategory(winSkinId, cat) }
		else
			local rKey = rollRarity(caseDef, false)
			local sId = pickFromPool(caseDef, rKey)
			reel[i] = { skinId = sId, rarity = rKey, category = LootboxCatalog.resolveCategory(sId, cat) }
		end
	end
	-- Authentic CS2 near-miss tension on decoy slot adjacent to winner (~38% chance when winner isn't already Covert/Mythic)
	if winRarity ~= "Covert" and winRarity ~= "Mythic" and rng:NextNumber() < 0.38 then
		local adj = (rng:NextNumber() < 0.5) and (winIdx - 1) or (winIdx + 1)
		local teaseR = (rng:NextNumber() < 0.35 and caseDef.pool.Mythic) and "Mythic" or "Covert"
		local teaseId = pickFromPool(caseDef, teaseR)
		reel[adj] = { skinId = teaseId, rarity = teaseR, category = LootboxCatalog.resolveCategory(teaseId, cat) }
	end
	return reel
end

remote.OnServerInvoke = function(player, action, caseId)
	local st = stats[player]
	if not st then loadPlayer(player); st = stats[player] end

	if action == "info" then
		return { ok = true, opened = st.opened, pity = st.pity, pityLimit = LootboxCatalog.PITY_LIMIT }
	end

	if action ~= "open" then
		return { ok = false, msg = "Invalid action." }
	end
	if busy[player] then
		return { ok = false, msg = "Reliquary is already opening." }
	end
	local caseDef = LootboxCatalog.getCase(tostring(caseId or ""))
	if not caseDef then
		return { ok = false, msg = "Unknown reliquary case." }
	end

	local yen = tonumber(player:GetAttribute("Yen")) or 0
	if yen < caseDef.price then
		return { ok = false, msg = ("Need \u{00A5}%d to unseal %s."):format(caseDef.price, caseDef.name) }
	end

	busy[player] = true
	if not addYen(player, -caseDef.price) then
		busy[player] = nil
		return { ok = false, msg = "Treasury unavailable." }
	end

	-- Roll authoritative winner (respecting pity limit)
	local hitPity = (st.pity + 1) >= LootboxCatalog.PITY_LIMIT
	local winRarity = rollRarity(caseDef, hitPity)
	local winSkinId = pickFromPool(caseDef, winRarity)

	st.opened += 1
	if winRarity == "Covert" or winRarity == "Mythic" then
		st.pity = 0
	else
		st.pity += 1
	end
	st.dirty = true
	publish(player)
	task.spawn(savePlayer, player)

	-- Grant item atomically (disconnect-safe!): SpellUnlocks unlock/level up via WardSecretsService; Skins via CosmeticService
	local cat = LootboxCatalog.resolveCategory(winSkinId, caseDef.category or "WeaponSkins")
	local itemMeta = CosmeticCatalog.get(cat, winSkinId)
	local isNew, cosData, spellLevel, upgraded = true, nil, 0, false
	local dupeYen = 0
	if cat == "SpellUnlocks" and itemMeta and itemMeta.spell then
		local prevLv = tonumber(player:GetAttribute("SpellLv_" .. itemMeta.spell)) or 0
		if _G.TLN_UnlockGachaSpell then
			local _, unlockedNew, newLv = _G.TLN_UnlockGachaSpell(player, itemMeta.spell)
			isNew = unlockedNew
			spellLevel = newLv or 1
			upgraded = (not isNew) and (spellLevel > prevLv)
		end
		if not isNew then
			local rMeta = LootboxCatalog.getRarity(winRarity)
			local baseDupe = rMeta and rMeta.dupeYen or 45000
			dupeYen = upgraded and math.floor(baseDupe * 0.5) or baseDupe
			addYen(player, dupeYen)
		end
	else
		if _G.TLN_GrantCosmetic then
			local _, grantedNew, snap = _G.TLN_GrantCosmetic(player, cat, winSkinId, false)
			isNew = grantedNew
			cosData = snap
		end
		if not isNew then
			local rMeta = LootboxCatalog.getRarity(winRarity)
			dupeYen = rMeta and rMeta.dupeYen or 6500
			addYen(player, dupeYen)
		end
	end

	local reel = buildReel(caseDef, winRarity, winSkinId)
	print(("[LootboxService] %s unsealed %s (%s) -> [%s] %s (%s)"):format(
		player.Name, caseDef.id, cat, winRarity, itemMeta and itemMeta.name or winSkinId,
		isNew and "NEW" or (upgraded and ("DUPE LV" .. spellLevel .. " +" .. dupeYen .. " Yen") or ("DUPE +" .. dupeYen .. " Yen"))
	))

	task.delay(0.8, function() busy[player] = nil end)
	return {
		ok = true,
		caseId = caseDef.id,
		category = cat,
		winIndex = LootboxCatalog.WIN_INDEX,
		winner = { skinId = winSkinId, rarity = winRarity, category = cat },
		isNew = isNew,
		dupeYen = dupeYen,
		spellLevel = spellLevel,
		upgraded = upgraded,
		reel = reel,
		pity = st.pity,
		pityLimit = LootboxCatalog.PITY_LIMIT,
		opened = st.opened,
		cosmetics = cosData,
		subOffset = rng:NextNumber(-0.36, 0.36), -- CS2 razor-edge landing tension!
	}
end

print("[LootboxService] Active - 3 CS2 Reliquary Cases ready (Weapons ¥25k/¥65k, Spells ¥50k, 0.5% Mythic).")
