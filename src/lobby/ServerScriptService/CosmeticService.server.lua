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
local Catalog   = require(Modules:WaitForChild("CosmeticCatalog"))
local SpellData = require(Modules:WaitForChild("SpellData"))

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
	return { owned = owned, equipped = equipped, weaponEquipped = weaponEquipped, spellEquipped = spellEquipped, dirty = false }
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
	local torso = char and char:FindFirstChild("Torso")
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

local function saveProfile(player)
	local prof = profiles[player]
	if not prof or not prof.dirty or not store or player.UserId <= 0 then return end
	prof.dirty = false
	local ownedSnap, eqSnap, weqSnap, seqSnap = prof.owned, prof.equipped, prof.weaponEquipped, prof.spellEquipped
	pcall(function()
		store:UpdateAsync("u_" .. player.UserId, function(old)
			local merged = normalize(old)
			for _, cat in ipairs(Catalog.CATEGORIES) do
				for id, v in pairs(ownedSnap[cat] or {}) do
					if v == true and Catalog.get(cat, id) then merged.owned[cat][id] = true end
				end
				local eq = eqSnap[cat]
				if type(eq) == "string" and merged.owned[cat][eq] then merged.equipped[cat] = eq end
			end
			for _, w in ipairs(Catalog.WEAPONS or {}) do
				local sk = weqSnap and weqSnap[w.id]
				if sk == "Standard" then
					merged.weaponEquipped[w.id] = "Standard"
				elseif type(sk) == "string" and merged.owned.WeaponSkins[sk] then
					merged.weaponEquipped[w.id] = sk
				end
			end
			for _, spId in ipairs(SpellData.ORDER or {}) do
				local sk = seqSnap and seqSnap[spId]
				if sk == "Default" then
					merged.spellEquipped[spId] = "Default"
				elseif type(sk) == "string" and merged.owned.SpellSkins and merged.owned.SpellSkins[sk] then
					merged.spellEquipped[spId] = sk
				end
			end
			return { owned = merged.owned, equipped = merged.equipped, weaponEquipped = merged.weaponEquipped, spellEquipped = merged.spellEquipped }
		end)
	end)
end

local function onPlayerAdded(player)
	loadProfile(player)
	player.CharacterAdded:Connect(function()
		task.delay(0.35, function()
			if player.Parent then applyFlashlightTint(player) end
		end)
	end)
	player:GetAttributeChangedSignal("UnlockedTitle_ShogunSlayer"):Connect(function()
		grantFreeAttrUnlocks(player)
		saveProfile(player)
	end)
	player:GetAttributeChangedSignal("UnlockedTitle_TenguSlayer"):Connect(function()
		grantFreeAttrUnlocks(player)
		saveProfile(player)
	end)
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

local function deductYen(player, cost)
	if cost <= 0 then return true end
	local yen = tonumber(player:GetAttribute("Yen")) or 0
	if yen < cost then return false end
	local hooks = ServerStorage:FindFirstChild("GameHooks")
	local addYen = hooks and hooks:FindFirstChild("AddYen")
	if not addYen then return false end
	addYen:Fire(player, -cost)
	return true
end

local function serialize(prof)
	return { owned = prof.owned, equipped = prof.equipped, weaponEquipped = prof.weaponEquipped, spellEquipped = prof.spellEquipped }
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

_G.TLN_GrantCosmetic = function(player, category, itemId, autoEquip)
	local prof = profiles[player]
	if not prof then loadProfile(player); prof = profiles[player] end
	local item = Catalog.get(category, itemId)
	if not item then return false, false, serialize(prof) end
	local already = prof.owned[category][item.id] == true
	if not already then
		prof.owned[category][item.id] = true
		if autoEquip then
			if category == "WeaponSkins" and item.weapon then prof.weaponEquipped[item.weapon] = item.id
			elseif category == "SpellSkins" and item.spell then prof.spellEquipped[item.spell] = item.id
			else prof.equipped[category] = item.id end
		end
		prof.dirty = true
		publish(player)
		task.spawn(saveProfile, player)
	end
	return true, not already, serialize(prof)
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
