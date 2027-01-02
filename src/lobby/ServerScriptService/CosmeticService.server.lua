-- CosmeticService
-- DataStore-backed Endgame Yen Sinks: Weapon Skins, Flashlight Lenses, Survivor Titles.
-- Spends Yen via ServerStorage.GameHooks.AddYen and replicates equipped cosmetics via Player Attributes.

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage     = game:GetService("ServerStorage")
local DataStoreService  = game:GetService("DataStoreService")
local RunService        = game:GetService("RunService")

local HG      = ReplicatedStorage:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local Remotes = HG:WaitForChild("Remotes")
local Catalog        = require(Modules:WaitForChild("CosmeticCatalog"))
local LootboxCatalog = require(Modules:WaitForChild("LootboxCatalog"))
local SpellData      = require(Modules:WaitForChild("SpellData"))

local remote = Remotes:FindFirstChild("CosmeticRemote")
if not remote then
	remote = Instance.new("RemoteFunction")
	remote.Name = "CosmeticRemote"
	remote.Parent = Remotes
end

local store = nil
pcall(function() store = DataStoreService:GetDataStore("TLN_Cosmetics_v1") end)

local profiles = {}
local buying = {}

local function defaultProfile()
	local owned = {}
	local equipped = {}
	for _, cat in ipairs(Catalog.CATEGORIES) do
		local defId = Catalog.DEFAULTS[cat]
		owned[cat] = { [defId] = true }
		equipped[cat] = defId
	end
	local weaponEquipped = {}
	for _, w in ipairs(Catalog.WEAPONS or {}) do
		weaponEquipped[w.id] = "Standard"
	end
	local spellEquipped = {}
	for _, spId in ipairs(SpellData.ORDER or {}) do
		spellEquipped[spId] = "Default"
	end
	local counts = { WeaponSkins = {}, SpellSkins = {}, SpellScrolls = {} }
	return { owned = owned, counts = counts, equipped = equipped, weaponEquipped = weaponEquipped, spellEquipped = spellEquipped, dirty = false }
end

local function normalize(raw)
	local p = defaultProfile()
	if type(raw) ~= "table" then return p end
	if type(raw.owned) == "table" then
		for _, cat in ipairs(Catalog.CATEGORIES) do
			if type(raw.owned[cat]) == "table" then
				for id, v in pairs(raw.owned[cat]) do
					if v == true and Catalog.get(cat, id) then
						p.owned[cat][id] = true
					end
				end
			end
		end
	end
	if type(raw.counts) == "table" then
		for _, cCat in ipairs({ "WeaponSkins", "SpellSkins" }) do
			if type(raw.counts[cCat]) == "table" then
				for id, n in pairs(raw.counts[cCat]) do
					local q = math.floor(tonumber(n) or 0)
					if q >= 1 and id ~= Catalog.DEFAULTS[cCat] and Catalog.get(cCat, id) then
						p.counts[cCat][id] = math.min(q, 999)
						p.owned[cCat][id] = true
					end
				end
			end
		end
		if type(raw.counts.SpellScrolls) == "table" then
			for id, n in pairs(raw.counts.SpellScrolls) do
				local q = math.floor(tonumber(n) or 0)
				if q >= 1 and Catalog.get("SpellUnlocks", id) then
					p.counts.SpellScrolls[id] = math.min(q, 999)
				end
			end
		end
	end
	-- Backwards-compatible migration: ensure every owned non-default skin has count >= 1
	for _, cCat in ipairs({ "WeaponSkins", "SpellSkins" }) do
		for id, v in pairs(p.owned[cCat]) do
			if v == true and id ~= Catalog.DEFAULTS[cCat] and (p.counts[cCat][id] or 0) < 1 then
				p.counts[cCat][id] = 1
			end
		end
	end
	if type(raw.equipped) == "table" then
		for _, cat in ipairs(Catalog.CATEGORIES) do
			local eq = raw.equipped[cat]
			if type(eq) == "string" and p.owned[cat][eq] and Catalog.get(cat, eq) then
				p.equipped[cat] = eq
			end
		end
	end
	if type(raw.weaponEquipped) == "table" then
		for _, w in ipairs(Catalog.WEAPONS or {}) do
			local skId = raw.weaponEquipped[w.id]
			if type(skId) == "string" and skId ~= "Standard" and p.owned.WeaponSkins[skId] then
				local item = Catalog.get("WeaponSkins", skId)
				if item and item.weapon == w.id then
					p.weaponEquipped[w.id] = skId
				end
			end
		end
	end
	if type(raw.spellEquipped) == "table" then
		for _, spId in ipairs(SpellData.ORDER or {}) do
			local skId = raw.spellEquipped[spId]
			if type(skId) == "string" and skId ~= "Default" and p.owned.SpellSkins and p.owned.SpellSkins[skId] then
				local item = Catalog.get("SpellSkins", skId)
				if item and item.spell == spId then
					p.spellEquipped[spId] = skId
				end
			end
		end
	end
	return p
end

local function applyFlashlightTint(player)
	local char = player.Character
	local torso = char and (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso"))
	local att = torso and torso:FindFirstChild("FlashlightAttachment")
	local light = att and att:FindFirstChild("Flashlight")
	if light and light:IsA("SpotLight") then
		light.Color = Catalog.flashlightColor(player:GetAttribute("Cosmetic_Flashlight"))
	end
end

local function publish(player)
	local prof = profiles[player]
	if not prof then return end
	local skinId  = prof.equipped.WeaponSkins or "Standard"
	local flId    = prof.equipped.FlashlightLenses or "White"
	local titleId = prof.equipped.SurvivorTitles or "Default"
	local titleDef = Catalog.get("SurvivorTitles", titleId)
	player:SetAttribute("Cosmetic_WeaponSkin", skinId)
	player:SetAttribute("Cosmetic_Flashlight", flId)
	player:SetAttribute("Cosmetic_Title", titleId)
	player:SetAttribute("Cosmetic_TitleLabel", titleDef and (titleDef.label or "") or "")
	player:SetAttribute("Cosmetic_TitleColor", titleDef and titleDef.swatch or nil)
	for _, w in ipairs(Catalog.WEAPONS or {}) do
		player:SetAttribute("WeaponSkin_" .. w.id, (prof.weaponEquipped and prof.weaponEquipped[w.id]) or "Standard")
	end
	for _, spId in ipairs(SpellData.ORDER or {}) do
		player:SetAttribute("SpellSkin_" .. spId, (prof.spellEquipped and prof.spellEquipped[spId]) or "Default")
	end
	applyFlashlightTint(player)
end

local function grantFreeAttrUnlocks(player)
	local prof = profiles[player]
	if not prof then return end
	local changed = false
	for _, cat in ipairs(Catalog.CATEGORIES) do
		for _, item in ipairs(Catalog.ITEMS[cat]) do
			if item.freeAttr and player:GetAttribute(item.freeAttr) == true and not prof.owned[cat][item.id] then
				prof.owned[cat][item.id] = true
				prof.dirty = true
				changed = true
				if cat == "SurvivorTitles" then -- a new title goes on by itself if you wear none
					local on = (prof.equipped.SurvivorTitles or "Default") == "Default"
					if on then prof.equipped.SurvivorTitles = item.id end
					local hint = Remotes:FindFirstChild("GameHint")
					if hint then hint:FireClient(player, ("New title: %s. %s"):format(item.name, on and "It stands before your name in the chat." or "Put it on in the armory."), "info") end
				end
			end
		end
	end
	if changed then publish(player) end
end

local function loadProfile(player)
	local prof = defaultProfile()
	if store and player.UserId > 0 then
		local ok, data = pcall(function() return store:GetAsync("u_" .. player.UserId) end)
		if ok and data then prof = normalize(data) end
	end
	profiles[player] = prof
	grantFreeAttrUnlocks(player)
	publish(player)
end

local function copyNested(t)
	local out = {}
	for k, v in pairs(t or {}) do
		out[k] = type(v) == "table" and table.clone(v) or v
	end
	return out
end

local function saveProfile(player)
	local prof = profiles[player]
	if not prof or not prof.dirty or not store or player.UserId <= 0 then return end
	prof.dirty = false
	local snap = {
		owned = copyNested(prof.owned),
		counts = copyNested(prof.counts),
		equipped = table.clone(prof.equipped),
		weaponEquipped = table.clone(prof.weaponEquipped),
		spellEquipped = table.clone(prof.spellEquipped),
	}
	pcall(function()
		store:SetAsync("u_" .. player.UserId, snap)
	end)
end

local Exclusives = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Exclusives"))
local function ownFinishes(player) -- the finish of a gun that is yours alone; nobody else keeps one
	local prof = profiles[player]
	if not prof then return end
	local changed = false
	for skin, gun in pairs(Exclusives.SKINS) do
		local may = Exclusives.may(player, gun)
		if (prof.owned.WeaponSkins[skin] == true) ~= may then
			prof.owned.WeaponSkins[skin] = may or nil
			if may then prof.weaponEquipped[gun] = skin elseif prof.weaponEquipped[gun] == skin then prof.weaponEquipped[gun] = nil end
			prof.dirty, changed = true, true
		end
	end
	if changed then publish(player) end
end
local function onPlayerAdded(player)
	loadProfile(player)
	ownFinishes(player)
	player.CharacterAdded:Connect(function()
		task.delay(0.35, function()
			if player.Parent then applyFlashlightTint(player) end
		end)
	end)
	for _, item in ipairs(Catalog.ITEMS.SurvivorTitles) do
		if item.freeAttr then
			player:GetAttributeChangedSignal(item.freeAttr):Connect(function()
				grantFreeAttrUnlocks(player)
				saveProfile(player)
			end)
		end
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(onPlayerAdded, p) end

Players.PlayerRemoving:Connect(function(player)
	saveProfile(player)
	profiles[player] = nil
	buying[player] = nil
end)

game:BindToClose(function()
	local pending = 0
	for _, p in ipairs(Players:GetPlayers()) do
		pending += 1
		task.spawn(function()
			saveProfile(p)
			pending -= 1
		end)
	end
	local t0 = os.clock()
	local limit = RunService:IsStudio() and 2 or 12
	while pending > 0 and os.clock() - t0 < limit do task.wait(0.1) end
end)

local function addYen(player, amount)
	local hooks = ServerStorage:FindFirstChild("GameHooks")
	local hook = hooks and hooks:FindFirstChild("AddYen")
	if not hook then return false end
	hook:Fire(player, amount)
	return true
end

local function deductYen(player, cost)
	if cost <= 0 then return true end
	local yen = tonumber(player:GetAttribute("Yen")) or 0
	if yen < cost then return false end
	return addYen(player, -cost)
end

local function serialize(prof)
	return {
		owned = copyNested(prof.owned),
		counts = copyNested(prof.counts),
		equipped = table.clone(prof.equipped),
		weaponEquipped = table.clone(prof.weaponEquipped),
		spellEquipped = table.clone(prof.spellEquipped),
	}
end

remote.OnServerInvoke = function(player, action, category, itemId)
	local prof = profiles[player]
	if not prof then
		loadProfile(player)
		prof = profiles[player]
	end
	grantFreeAttrUnlocks(player)

	if action == "get" then
		return { ok = true, data = serialize(prof) }
	end

	-- Salvage 1 duplicate WeaponSkin / SpellSkin (requires count >= 2) or 1 SpellScroll (requires count >= 1) for Yen
	if action == "salvage" then
		if buying[player] then return { ok = false, msg = "Please wait.", data = serialize(prof) } end
		local cat = tostring(category or "")
		local id = tostring(itemId or "")
		if cat ~= "WeaponSkins" and cat ~= "SpellSkins" and cat ~= "SpellScrolls" then
			return { ok = false, msg = "That item cannot be salvaged.", data = serialize(prof) }
		end
		local lookupCat = (cat == "SpellScrolls") and "SpellUnlocks" or cat
		local meta = Catalog.get(lookupCat, id)
		if not meta or id == "Standard" or id == "Default" then
			return { ok = false, msg = "Unknown item.", data = serialize(prof) }
		end
		local have = (prof.counts[cat] and prof.counts[cat][id]) or 0
		local minKeep = (cat == "SpellScrolls") and 1 or 2
		if have < minKeep then
			return { ok = false, msg = cat == "SpellScrolls" and "No scroll available to sell." or "Only duplicate copies (x2+) can be sold for Yen.", data = serialize(prof) }
		end
		buying[player] = true
		local yenGain = LootboxCatalog.salvageValue(meta.worth or meta.rarity)
		local nextCount = have - 1
		if nextCount <= 0 then prof.counts[cat][id] = nil else prof.counts[cat][id] = nextCount end
		addYen(player, yenGain)
		prof.dirty = true
		task.spawn(saveProfile, player)
		task.delay(0.25, function() buying[player] = nil end)
		return { ok = true, yen = yenGain, remaining = nextCount, msg = ("Sold 1x %s for +\u{00A5}%d!"):format(meta.name, yenGain), data = serialize(prof) }
	end

	-- Consume 1 tradable Gacha Spell Scroll to unlock Lv 1 or upgrade +1 Spell Level (up to Lv 5)
	if action == "consumeScroll" then
		if buying[player] then return { ok = false, msg = "Please wait.", data = serialize(prof) } end
		local scrollId = tostring(itemId or category or "")
		local meta = Catalog.get("SpellUnlocks", scrollId)
		if not meta or not meta.spell then
			return { ok = false, msg = "Unknown Spell Scroll.", data = serialize(prof) }
		end
		local have = (prof.counts.SpellScrolls and prof.counts.SpellScrolls[scrollId]) or 0
		if have < 1 then
			return { ok = false, msg = "You don't have a scroll for " .. meta.spell .. ".", data = serialize(prof) }
		end
		local curLv = SpellData.level(player, meta.spell)
		if curLv >= SpellData.MAX_LEVEL then
			return { ok = false, msg = meta.spell .. " is already Max Lv " .. SpellData.MAX_LEVEL .. "! Trade or sell this scroll instead.", data = serialize(prof) }
		end
		if not _G.TLN_UnlockGachaSpell then
			return { ok = false, msg = "Shrine spell service unavailable.", data = serialize(prof) }
		end
		buying[player] = true
		local okU, isNew, newLv = _G.TLN_UnlockGachaSpell(player, meta.spell)
		if not okU then
			buying[player] = nil
			return { ok = false, msg = "Failed to channel scroll.", data = serialize(prof) }
		end
		local nextCount = have - 1
		if nextCount <= 0 then prof.counts.SpellScrolls[scrollId] = nil else prof.counts.SpellScrolls[scrollId] = nextCount end
		prof.dirty = true
		task.spawn(saveProfile, player)
		task.delay(0.25, function() buying[player] = nil end)
		local msg = isNew and ("Unsealed " .. meta.spell .. " (Lv 1)!") or (meta.spell .. " leveled up to Lv " .. tostring(newLv) .. "!")
		return { ok = true, level = newLv, isNew = isNew, remaining = nextCount, msg = msg, data = serialize(prof) }
	end

	-- Per-weapon high-poly 3D skin equip: (action="equipWeaponSkin", weaponId, skinId)
	if action == "equipWeaponSkin" then
		local weaponId, skinId = tostring(category or ""), tostring(itemId or "Standard")
		if not Catalog.getWeapon(weaponId) then
			return { ok = false, msg = "Unknown weapon.", data = serialize(prof) }
		end
		if skinId == "Standard" then
			prof.weaponEquipped[weaponId] = "Standard"
			prof.dirty = true
			publish(player)
			task.spawn(saveProfile, player)
			return { ok = true, msg = "Restored Factory Issue finish.", data = serialize(prof) }
		end
		local item = Catalog.get("WeaponSkins", skinId)
		if not item or item.weapon ~= weaponId then
			return { ok = false, msg = "That skin does not fit this weapon.", data = serialize(prof) }
		end
		if not prof.owned.WeaponSkins[skinId] then
			return { ok = false, msg = "Unbox this skin in Reliquary Cases first.", data = serialize(prof) }
		end
		prof.weaponEquipped[weaponId] = skinId
		prof.dirty = true
		publish(player)
		task.spawn(saveProfile, player)
		return { ok = true, msg = "Equipped " .. item.name .. "!", data = serialize(prof) }
	end

	-- Per-spell VFX & SFX skin equip: (action="equipSpellSkin", spellId, skinId)
	if action == "equipSpellSkin" then
		local spellId, skinId = tostring(category or ""), tostring(itemId or "Default")
		if not SpellData.SPELLS[spellId] then
			return { ok = false, msg = "Unknown spell.", data = serialize(prof) }
		end
		if skinId == "Default" then
			prof.spellEquipped[spellId] = "Default"
			prof.dirty = true
			publish(player)
			task.spawn(saveProfile, player)
			return { ok = true, msg = "Restored Traditional Rite.", data = serialize(prof) }
		end
		local item = Catalog.get("SpellSkins", skinId)
		if not item or item.spell ~= spellId then
			return { ok = false, msg = "That skin does not fit this spell.", data = serialize(prof) }
		end
		if not prof.owned.SpellSkins[skinId] then
			return { ok = false, msg = "Unbox this Spell Skin in Onmyo Grimoire Cases first.", data = serialize(prof) }
		end
		prof.spellEquipped[spellId] = skinId
		prof.dirty = true
		publish(player)
		task.spawn(saveProfile, player)
		return { ok = true, msg = "Equipped " .. item.name .. "!", data = serialize(prof) }
	end

	local item = Catalog.get(category, itemId)
	if not item then
		return { ok = false, msg = "Unknown cosmetic item.", data = serialize(prof) }
	end

	if action == "equip" then
		if not prof.owned[category][item.id] then
			return { ok = false, msg = "Not unlocked yet.", data = serialize(prof) }
		end
		if category == "WeaponSkins" and item.weapon then
			prof.weaponEquipped[item.weapon] = item.id
		else
			prof.equipped[category] = item.id
		end
		prof.dirty = true
		publish(player)
		task.spawn(saveProfile, player)
		return { ok = true, msg = "Equipped " .. item.name, data = serialize(prof) }
	elseif action == "buy" then
		if buying[player] then
			return { ok = false, msg = "Purchase already in progress.", data = serialize(prof) }
		end
		buying[player] = true
		if prof.owned[category][item.id] then
			if category == "WeaponSkins" and item.weapon then
				prof.weaponEquipped[item.weapon] = item.id
			else
				prof.equipped[category] = item.id
			end
			prof.dirty = true
			publish(player)
			buying[player] = nil
			return { ok = true, msg = "Equipped " .. item.name, data = serialize(prof) }
		end
		if item.locked and not (item.freeAttr and player:GetAttribute(item.freeAttr) == true) then
			buying[player] = nil
			return { ok = false, msg = item.locked, data = serialize(prof) }
		end
		if item.caseOnly then
			buying[player] = nil
			return { ok = false, msg = "Unbox " .. item.name .. " in Reliquary Cases!", data = serialize(prof) }
		end
		local price = tonumber(item.price) or 0
		if item.freeAttr and player:GetAttribute(item.freeAttr) == true then price = 0 end
		if not deductYen(player, price) then
			buying[player] = nil
			return { ok = false, msg = ("Need \u{00A5}%d to unlock %s."):format(price, item.name), data = serialize(prof) }
		end
		prof.owned[category][item.id] = true
		if category == "WeaponSkins" and item.weapon then
			prof.weaponEquipped[item.weapon] = item.id
		else
			prof.equipped[category] = item.id
		end
		prof.dirty = true
		publish(player)
		task.spawn(saveProfile, player)
		task.delay(0.35, function() buying[player] = nil end)
		return { ok = true, msg = "Unlocked & equipped " .. item.name .. "!", data = serialize(prof) }
	end

	return { ok = false, msg = "Invalid action.", data = serialize(prof) }
end

-- Server-to-server atomic cosmetic grant hook (used by LootboxService)
_G.TLN_GrantCosmetic = function(player, category, itemId, autoEquip, stackable)
	local prof = profiles[player]
	if not prof then loadProfile(player); prof = profiles[player] end
	if category == "SpellScrolls" then
		local item = Catalog.get("SpellUnlocks", itemId)
		if not item then return false, false, serialize(prof), 0 end
		local prev = (prof.counts.SpellScrolls and prof.counts.SpellScrolls[item.id]) or 0
		local nxt = math.min(prev + 1, 999)
		prof.counts.SpellScrolls[item.id] = nxt
		prof.dirty = true
		task.spawn(saveProfile, player)
		return true, (prev == 0), serialize(prof), nxt
	end
	local item = Catalog.get(category, itemId)
	if not item then return false, false, serialize(prof), 0 end
	local already = prof.owned[category][item.id] == true
	local isStackCat = (category == "WeaponSkins" or category == "SpellSkins")
	local curCount = (isStackCat and prof.counts[category] and prof.counts[category][item.id]) or (already and 1 or 0)
	if not already then
		prof.owned[category][item.id] = true
		if isStackCat and item.id ~= Catalog.DEFAULTS[category] then
			prof.counts[category][item.id] = 1
			curCount = 1
		end
		if autoEquip then
			if category == "WeaponSkins" and item.weapon then prof.weaponEquipped[item.weapon] = item.id
			elseif category == "SpellSkins" and item.spell then prof.spellEquipped[item.spell] = item.id
			else prof.equipped[category] = item.id end
		end
		prof.dirty = true
		publish(player)
		task.spawn(saveProfile, player)
		return true, true, serialize(prof), curCount
	elseif stackable and isStackCat and item.id ~= Catalog.DEFAULTS[category] then
		local nxt = math.min(curCount + 1, 999)
		prof.counts[category][item.id] = nxt
		prof.dirty = true
		task.spawn(saveProfile, player)
		return true, false, serialize(prof), nxt
	end
	return true, false, serialize(prof), curCount
end

_G.TLN_GetCosmeticSnapshot = function(player)
	local prof = profiles[player]
	if not prof then loadProfile(player); prof = profiles[player] end
	return serialize(prof)
end

-- Atomic zero-yield trade transfer for WeaponSkins, SpellSkins, and SpellScrolls between two players
_G.TLN_CommitTradeCosmetics = function(pA, pB, itemsA, itemsB)
	local profA, profB = profiles[pA], profiles[pB]
	if not profA or not profB then return false, "Player cosmetic profile unavailable." end

	local function validateOffer(prof, items, label)
		local agg = { WeaponSkins = {}, SpellSkins = {}, SpellScrolls = {} }
		for _, entry in ipairs(items or {}) do
			if type(entry) ~= "table" then return nil, "Bad trade entry." end
			local cat = tostring(entry.category or "")
			local id = tostring(entry.id or "")
			local qty = math.floor(tonumber(entry.qty) or 1)
			if not agg[cat] or qty < 1 or qty > 99 then return nil, "Invalid tradable item." end
			if id == "Standard" or id == "Default" then return nil, "Default finishes cannot be traded." end
			if Exclusives.SKINS[id] then return nil, "That one is yours alone." end
			if cat == "SpellScrolls" and Exclusives.SPELLS[id:match("^SPELL_(%w+)") or ""] then return nil, "Admin spells can't be traded." end
			local lookupCat = (cat == "SpellScrolls") and "SpellUnlocks" or cat
			if not Catalog.get(lookupCat, id) then return nil, "Unknown trade item: " .. id end
			agg[cat][id] = (agg[cat][id] or 0) + qty
		end
		for cat, map in pairs(agg) do
			for id, need in pairs(map) do
				local have = (prof.counts[cat] and prof.counts[cat][id]) or 0
				if have < need then
					return nil, label .. " no longer owns enough copies of " .. id .. "."
				end
			end
		end
		return agg, nil
	end

	local aggA, errA = validateOffer(profA, itemsA, pA.Name)
	if not aggA then return false, errA end
	local aggB, errB = validateOffer(profB, itemsB, pB.Name)
	if not aggB then return false, errB end

	local function applyDelta(senderProf, recvProf, agg)
		for cat, map in pairs(agg) do
			for id, qty in pairs(map) do
				local sLeft = ((senderProf.counts[cat] and senderProf.counts[cat][id]) or 0) - qty
				if sLeft <= 0 then
					senderProf.counts[cat][id] = nil
					if cat == "WeaponSkins" or cat == "SpellSkins" then
						senderProf.owned[cat][id] = nil
						if cat == "WeaponSkins" then
							for wId, eqId in pairs(senderProf.weaponEquipped) do
								if eqId == id then senderProf.weaponEquipped[wId] = "Standard" end
							end
							if senderProf.equipped.WeaponSkins == id then senderProf.equipped.WeaponSkins = "Standard" end
						elseif cat == "SpellSkins" then
							for spId, eqId in pairs(senderProf.spellEquipped) do
								if eqId == id then senderProf.spellEquipped[spId] = "Default" end
							end
							if senderProf.equipped.SpellSkins == id then senderProf.equipped.SpellSkins = "Default" end
						end
					end
				else
					senderProf.counts[cat][id] = sLeft
				end
				local rNow = ((recvProf.counts[cat] and recvProf.counts[cat][id]) or 0) + qty
				recvProf.counts[cat][id] = math.min(rNow, 999)
				if cat == "WeaponSkins" or cat == "SpellSkins" then
					recvProf.owned[cat][id] = true
				end
			end
		end
	end

	applyDelta(profA, profB, aggA)
	applyDelta(profB, profA, aggB)
	profA.dirty = true
	profB.dirty = true
	publish(pA)
	publish(pB)
	task.spawn(saveProfile, pA)
	task.spawn(saveProfile, pB)
	return true, serialize(profA), serialize(profB)
end

-- Admin helper for AdminCommands / ChatCommands
_G.TLN_AdminCosmetic = function(player, action, category, itemId)
	local prof = profiles[player]
	if not prof then loadProfile(player); prof = profiles[player] end
	if action == "unlockall" then
		local count = 0
		for _, cat in ipairs(Catalog.CATEGORIES) do
			for _, item in ipairs(Catalog.ITEMS[cat]) do
				prof.owned[cat][item.id] = true
				if (cat == "WeaponSkins" or cat == "SpellSkins") and item.id ~= Catalog.DEFAULTS[cat] then
					prof.counts[cat][item.id] = math.max(prof.counts[cat][item.id] or 0, 1)
				end
				count += 1
			end
		end
		player:SetAttribute("UnlockedTitle_ShogunSlayer", true)
		player:SetAttribute("UnlockedTitle_TenguSlayer", true)
		prof.dirty = true
		publish(player)
		task.spawn(saveProfile, player)
		return true, ("Unlocked all %d Armory cosmetics (Weapon Skins, Spell Skins, Lenses, Titles)!"):format(count)
	elseif action == "set" then
		local list = Catalog.ITEMS[category]
		if not list then return false, "Unknown category." end
		local want = tostring(itemId or ""):lower()
		local found = nil
		for _, item in ipairs(list) do
			if item.id:lower() == want or item.name:lower():find(want, 1, true) then
				found = item
				break
			end
		end
		if not found then
			local ids = {}
			for _, item in ipairs(list) do table.insert(ids, item.id) end
			return false, "Options: " .. table.concat(ids, ", ")
		end
		prof.owned[category][found.id] = true
		if category == "WeaponSkins" and found.weapon then
			prof.weaponEquipped[found.weapon] = found.id
		elseif category == "SpellSkins" and found.spell then
			prof.spellEquipped[found.spell] = found.id
		else
			prof.equipped[category] = found.id
		end
		prof.dirty = true
		publish(player)
		task.spawn(saveProfile, player)
		return true, ("Equipped %s (%s)"):format(found.name, found.id)
	end
	return false, "Unknown admin cosmetic action."
end

print("[CosmeticService] Active.")

-- (titles 1) Dec 24 2026: titles in the chat

-- (exclusive 1) Jan 1 2027

-- (admin spells 1) Jan 2 2027
