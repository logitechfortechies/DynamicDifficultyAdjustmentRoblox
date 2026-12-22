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
local LootboxCatalog  = require(Modules:WaitForChild("LootboxCatalog"))
local CosmeticCatalog = require(Modules:WaitForChild("CosmeticCatalog"))
local SpellData       = require(Modules:WaitForChild("SpellData"))

local COVERT_LIMIT = LootboxCatalog.COVERT_PITY_LIMIT or 20
local MYTHIC_LIMIT = LootboxCatalog.MYTHIC_PITY_LIMIT or 60

local remote = Remotes:FindFirstChild("LootboxRemote")
if not remote then
	remote = Instance.new("RemoteFunction")
	remote.Name = "LootboxRemote"
	remote.Parent = Remotes
end

local store = nil
pcall(function() store = DataStoreService:GetDataStore("TLN_Lootbox_v1") end)

local rng = Random.new()
local stats = {} -- player -> { opened, weaponOpened, spellOpened, weaponPity, weaponMythicPity, spellPity, spellMythicPity, dirty }
local busy = {}

local function publish(player)
	local st = stats[player]
	if not st then return end
	player:SetAttribute("Lootbox_Opened", st.opened)
	player:SetAttribute("Lootbox_WeaponOpened", st.weaponOpened)
	player:SetAttribute("Lootbox_SpellOpened", st.spellOpened)
	player:SetAttribute("Lootbox_WeaponPity", st.weaponPity)
	player:SetAttribute("Lootbox_WeaponMythicPity", st.weaponMythicPity)
	player:SetAttribute("Lootbox_SpellPity", st.spellPity)
	player:SetAttribute("Lootbox_SpellMythicPity", st.spellMythicPity)
	player:SetAttribute("Lootbox_Pity", math.max(st.weaponPity, st.spellPity))
end

local function loadPlayer(player)
	local st = {
		opened = 0, weaponOpened = 0, spellOpened = 0,
		weaponPity = 0, weaponMythicPity = 0,
		spellPity = 0, spellMythicPity = 0,
		dirty = false,
	}
	if store and player.UserId > 0 then
		local ok, raw = pcall(function() return store:GetAsync("u_" .. player.UserId) end)
		if ok and type(raw) == "table" then
			st.opened = math.max(0, math.floor(tonumber(raw.opened) or 0))
			st.weaponOpened = math.max(0, math.floor(tonumber(raw.weaponOpened) or 0))
			st.spellOpened = math.max(0, math.floor(tonumber(raw.spellOpened) or 0))
			local legacyPity = math.clamp(math.floor(tonumber(raw.pity) or 0), 0, COVERT_LIMIT)
			st.weaponPity = math.clamp(math.floor(tonumber(raw.weaponPity) or legacyPity), 0, COVERT_LIMIT)
			st.spellPity = math.clamp(math.floor(tonumber(raw.spellPity) or legacyPity), 0, COVERT_LIMIT)
			st.weaponMythicPity = math.clamp(math.floor(tonumber(raw.weaponMythicPity) or 0), 0, MYTHIC_LIMIT)
			st.spellMythicPity = math.clamp(math.floor(tonumber(raw.spellMythicPity) or 0), 0, MYTHIC_LIMIT)
		end
	end
	stats[player] = st
	publish(player)
end

local function savePlayer(player)
	local st = stats[player]
	if not st or not st.dirty or not store or player.UserId <= 0 then return end
	st.dirty = false
	local snap = {
		opened = st.opened,
		weaponOpened = st.weaponOpened,
		spellOpened = st.spellOpened,
		weaponPity = st.weaponPity,
		weaponMythicPity = st.weaponMythicPity,
		spellPity = st.spellPity,
		spellMythicPity = st.spellMythicPity,
		pity = math.max(st.weaponPity, st.spellPity),
	}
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
	if winRarity ~= "Covert" and winRarity ~= "Mythic" and winRarity ~= "Unknown" and rng:NextNumber() < 0.38 then
		local adj = (rng:NextNumber() < 0.5) and (winIdx - 1) or (winIdx + 1)
		local teaseR = (rng:NextNumber() < 0.35 and caseDef.pool.Mythic) and "Mythic" or "Covert"
		local teaseId = pickFromPool(caseDef, teaseR)
		reel[adj] = { skinId = teaseId, rarity = teaseR, category = LootboxCatalog.resolveCategory(teaseId, cat) }
	end
	return reel
end

local function pickMythicPreferUnowned(player, caseDef)
	local list = caseDef.pool.Mythic
	if not list or #list == 0 then return pickFromPool(caseDef, "Covert") end
	local cosSnap = _G.TLN_GetCosmeticSnapshot and _G.TLN_GetCosmeticSnapshot(player) or nil
	local unowned = {}
	for _, sId in ipairs(list) do
		local eCat = LootboxCatalog.resolveCategory(sId, caseDef.category)
		local owned = false
		if eCat == "SpellUnlocks" then
			local meta = CosmeticCatalog.get("SpellUnlocks", sId)
			owned = meta ~= nil and SpellData.level(player, meta.spell) > 0
		elseif cosSnap and cosSnap.owned and cosSnap.owned[eCat] then
			owned = cosSnap.owned[eCat][sId] == true
		end
		if not owned then table.insert(unowned, sId) end
	end
	if #unowned > 0 then
		return unowned[rng:NextInteger(1, #unowned)]
	end
	return list[rng:NextInteger(1, #list)]
end

local function executeCaseOpen(player, caseDef, chargeYen, sourceTag, skipSave)
	local st = stats[player]
	if not st then loadPlayer(player); st = stats[player] end

	if chargeYen then
		local yen = tonumber(player:GetAttribute("Yen")) or 0
		if yen < caseDef.price then
			return { ok = false, msg = ("Need \u{00A5}%d to unseal %s."):format(caseDef.price, caseDef.name) }
		end
		if not addYen(player, -caseDef.price) then
			return { ok = false, msg = "Treasury unavailable." }
		end
	end

	-- Separate Weapon vs. Spell pity tracks with Covert (20) + ★ Mythic Hard Pity (60)!
	local track = caseDef.pityTrack or (caseDef.category == "SpellSkins" and "Spell" or "Weapon")
	local isSpellTrack = (track == "Spell")
	local curCovert = isSpellTrack and st.spellPity or st.weaponPity
	local curMythic = isSpellTrack and st.spellMythicPity or st.weaponMythicPity

	local hitMythicPity = (curMythic + 1) >= MYTHIC_LIMIT and caseDef.pool.Mythic ~= nil
	local hitCovertPity = (not hitMythicPity) and ((curCovert + 1) >= COVERT_LIMIT)

	local winRarity, winSkinId
	if hitMythicPity then
		winRarity = "Mythic"
		winSkinId = pickMythicPreferUnowned(player, caseDef)
	elseif hitCovertPity then
		winRarity = rollRarity(caseDef, true)
		winSkinId = (winRarity == "Mythic") and pickMythicPreferUnowned(player, caseDef) or pickFromPool(caseDef, winRarity)
	else
		winRarity = rollRarity(caseDef, false)
		winSkinId = pickFromPool(caseDef, winRarity)
	end

	st.opened += 1
	if isSpellTrack then st.spellOpened += 1 else st.weaponOpened += 1 end

	local nextCovert, nextMythic
	if winRarity == "Mythic" or winRarity == "Unknown" then -- (Dec 19) a ??? drop resets both pity tracks too
		nextCovert, nextMythic = 0, 0
	elseif winRarity == "Covert" then
		nextCovert, nextMythic = 0, curMythic + 1
	else
		nextCovert, nextMythic = curCovert + 1, curMythic + 1
	end
	if isSpellTrack then
		st.spellPity = nextCovert
		st.spellMythicPity = nextMythic
	else
		st.weaponPity = nextCovert
		st.weaponMythicPity = nextMythic
	end
	st.dirty = true
	publish(player)
	if not skipSave then
		task.spawn(savePlayer, player)
	end

	-- Grant atomically with STACKABLE DUPLICATES & TRADABLE SPELL SCROLLS!
	local cat = LootboxCatalog.resolveCategory(winSkinId, caseDef.category or "WeaponSkins")
	local itemMeta = CosmeticCatalog.get(cat, winSkinId)
	local rarMeta = LootboxCatalog.getRarity(winRarity)
	local salvageYen = LootboxCatalog.salvageValue(winRarity)
	local isNew, cosData, spellLevel, storedAsScroll, stackCount = true, nil, 0, false, 1

	if cat == "SpellUnlocks" and itemMeta and itemMeta.spell then
		local prevLv = SpellData.level(player, itemMeta.spell)
		if prevLv <= 0 then
			if _G.TLN_UnlockGachaSpell then
				local _, unlockedNew, newLv = _G.TLN_UnlockGachaSpell(player, itemMeta.spell)
				isNew = unlockedNew
				spellLevel = newLv or 1
			end
			cosData = _G.TLN_GetCosmeticSnapshot and _G.TLN_GetCosmeticSnapshot(player) or nil
		else
			-- Duplicate Gacha Spell -> stored as a Tradable Spell Scroll! (Player chooses: Use +1 Lv, Trade, or Sell for Yen)
			isNew = false
			storedAsScroll = true
			spellLevel = prevLv
			if _G.TLN_GrantCosmetic then
				local _, _, snap, cnt = _G.TLN_GrantCosmetic(player, "SpellScrolls", winSkinId, false, true)
				cosData = snap
				stackCount = cnt or 1
			end
		end
	else
		if _G.TLN_GrantCosmetic then
			local _, grantedNew, snap, cnt = _G.TLN_GrantCosmetic(player, cat, winSkinId, false, true)
			isNew = grantedNew
			cosData = snap
			stackCount = cnt or 1
		end
	end

	local reel = buildReel(caseDef, winRarity, winSkinId)
	print(("[LootboxService%s] %s unsealed %s [%s track %d/%d | ★%d/%d] -> [%s] %s (%s)"):format(
		sourceTag and (" · " .. sourceTag) or "",
		player.Name, caseDef.id, track, nextCovert, COVERT_LIMIT, nextMythic, MYTHIC_LIMIT,
		winRarity, itemMeta and itemMeta.name or winSkinId,
		isNew and "NEW" or (storedAsScroll and ("SCROLL x" .. stackCount) or ("STACK x" .. stackCount))
	))

	return {
		ok = true,
		caseId = caseDef.id,
		caseName = caseDef.name,
		category = cat,
		pityTrack = track,
		winIndex = LootboxCatalog.WIN_INDEX,
		winner = {
			skinId = winSkinId,
			name = (itemMeta and itemMeta.name) or winSkinId,
			rarity = winRarity,
			rarityName = rarMeta and rarMeta.name or winRarity,
			rarityShort = rarMeta and rarMeta.short or winRarity,
			rarityColor = rarMeta and { rarMeta.color.R, rarMeta.color.G, rarMeta.color.B } or { 0.4, 0.6, 1 },
			category = cat,
		},
		isNew = isNew,
		dupeYen = 0,
		salvageYen = salvageYen,
		stackCount = stackCount,
		storedAsScroll = storedAsScroll,
		spellLevel = spellLevel,
		hitMythicPity = hitMythicPity,
		reel = reel,
		pity = nextCovert,
		pityLimit = COVERT_LIMIT,
		weaponPity = st.weaponPity,
		weaponMythicPity = st.weaponMythicPity,
		spellPity = st.spellPity,
		spellMythicPity = st.spellMythicPity,
		covertPityLimit = COVERT_LIMIT,
		mythicPityLimit = MYTHIC_LIMIT,
		opened = st.opened,
		cosmetics = cosData,
		subOffset = rng:NextNumber(-0.36, 0.36),
	}
end

-- Server-only reward hook for Lobby minigames (e.g., Potion Roulette victory Reliquary spin!)
_G.TLN_RollReliquaryReward = function(player, caseId, sourceTag)
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return { ok = false, msg = "Invalid player." }
	end
	local caseDef = LootboxCatalog.getCase(tostring(caseId or "ShimokawaCase"))
	if not caseDef then
		return { ok = false, msg = "Unknown reliquary case." }
	end
	return executeCaseOpen(player, caseDef, false, sourceTag or "Minigame")
end

remote.OnServerInvoke = function(player, action, caseId)
	local st = stats[player]
	if not st then loadPlayer(player); st = stats[player] end

	if action == "info" then
		return {
			ok = true,
			opened = st.opened,
			weaponOpened = st.weaponOpened,
			spellOpened = st.spellOpened,
			weaponPity = st.weaponPity,
			weaponMythicPity = st.weaponMythicPity,
			spellPity = st.spellPity,
			spellMythicPity = st.spellMythicPity,
			pity = math.max(st.weaponPity, st.spellPity),
			pityLimit = COVERT_LIMIT,
			covertPityLimit = COVERT_LIMIT,
			mythicPityLimit = MYTHIC_LIMIT,
		}
	end

	local function broadcastRareDrop(plr, result)
		if not result or not result.ok or not result.winner then return end
		local r = result.winner.rarity
		if r ~= "Covert" and r ~= "Mythic" and r ~= "Unknown" then return end
		local hint = Remotes:FindFirstChild("GameHint")
		local fxEv = Remotes:FindFirstChild("SanctuaryWorldFx")
		if not fxEv then
			fxEv = Instance.new("RemoteEvent")
			fxEv.Name = "SanctuaryWorldFx"
			fxEv.Parent = Remotes
		end
		local rarTag = result.winner.rarityShort or r
		local msg = ("\u{2605} %s UNSEALED [%s] %s!"):format(plr.DisplayName or plr.Name, rarTag, result.winner.name or result.winner.skinId)
		task.delay(3.2, function()
			if not plr.Parent then return end
			if hint then
				pcall(function() hint:FireAllClients(msg, "unlock") end)
			end
			pcall(function()
				fxEv:FireAllClients("gachaRare", {
					userId = plr.UserId,
					rarity = r,
					color = result.winner.rarityColor,
					itemName = result.winner.name,
				})
			end)
		end)
	end

	if action == "openMulti" then
		if busy[player] then
			return { ok = false, msg = "Reliquary is already opening." }
		end
		local caseDef = LootboxCatalog.getCase(tostring(caseId or ""))
		if not caseDef then
			return { ok = false, msg = "Unknown reliquary case." }
		end
		local count = 3
		local totalCost = caseDef.price * count
		local yen = tonumber(player:GetAttribute("Yen")) or 0
		if yen < totalCost then
			return { ok = false, msg = ("Need \u{00A5}%d to unseal 3\u{00D7} %s."):format(totalCost, caseDef.name) }
		end
		busy[player] = true
		local results = {}
		local lastCos = nil
		for k = 1, count do
			local r = executeCaseOpen(player, caseDef, true, "Multi3", k < count)
			if not r.ok then
				busy[player] = nil
				if #results == 0 then return r end
				break
			end
			table.insert(results, r)
			if r.cosmetics then lastCos = r.cosmetics end
			broadcastRareDrop(player, r)
		end
		task.delay(1.0, function() busy[player] = nil end)
		return {
			ok = true,
			multi = true,
			caseId = caseDef.id,
			caseName = caseDef.name,
			results = results,
			cosmetics = lastCos,
		}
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

	busy[player] = true
	local result = executeCaseOpen(player, caseDef, true, nil)
	if result and result.ok then
		broadcastRareDrop(player, result)
	end
	task.delay(result.ok and 0.8 or 0.1, function() busy[player] = nil end)
	return result
end

print("[LootboxService] Active - Separate Weapon & Spell Pity (20 Covert / 60 ★ Mythic Hard Pity) + Stackable Duplicates & Spell Scrolls.")
