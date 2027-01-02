-- ServerInventory.lua
-- Authoritative, server-side, per-player inventory store.
-- This module is the single source of truth for what a player actually holds.
-- Client-side _G.INVENTORY (in InventoryLogic/PickupClient) is a DISPLAY MIRROR
-- of what this module reports -- it must never be trusted as a source of truth
-- for granting items, consuming ammo, or crafting.

local ItemRegistry = require(script.Parent.ItemRegistry)

local ServerInventory = {}

ServerInventory.Config = {
	MaxSlots = 15, -- base slots; Expanded Pack gamepass raises per-player cap to 23
}

function ServerInventory.GetMaxSlots(player)
	if player and player:GetAttribute("Pass_ExtraSlots") == true then
		return 23
	end
	return ServerInventory.Config.MaxSlots
end

-- playerInventories[userId] = { [slotIndex] = { id=, quantity=, ...full ItemRegistry data... } }
local playerInventories = {}

local function getOrCreate(userId)
	if not playerInventories[userId] then
		playerInventories[userId] = {}
	end
	return playerInventories[userId]
end

-- Returns the player's full inventory table (slotIndex -> item).
-- Callers must treat this as read-only; use the mutator functions below to change it.
function ServerInventory.GetInventory(player)
	return getOrCreate(player.UserId)
end

-- Finds the first empty slot, or nil if full.
local function firstEmptySlot(inv, maxSlots)
	for i = 1, (maxSlots or ServerInventory.Config.MaxSlots) do
		if not inv[i] then return i end
	end
	return nil
end

-- Finds an existing stackable slot holding this item id, if any.
local function findStackableSlot(inv, itemId, maxSlots)
	local reg = ItemRegistry.get(itemId)
	if not reg or not reg.stackable then return nil end
	for i = 1, (maxSlots or ServerInventory.Config.MaxSlots) do
		local slot = inv[i]
		if slot and slot.id == itemId then return i end
	end
	return nil
end

-- Adds `quantity` of `itemId` to the player's server-side inventory.
-- itemId is ALWAYS validated against ItemRegistry here -- this function never
-- trusts a stat blob handed to it by client code. Returns:
--   true, slotIndex   on success
--   false, reason      on failure (e.g. "unknown_item", "inventory_full")
function ServerInventory.AddItem(player, itemId, quantity)
	quantity = quantity or 1
	local reg = ItemRegistry.get(itemId)
	if not reg then
		return false, "unknown_item"
	end
	if reg.exclusive and not require(script.Parent:WaitForChild("Exclusives")).may(player, itemId) then return false, "not_yours" end

	local inv = getOrCreate(player.UserId)
	local maxSlots = ServerInventory.GetMaxSlots(player)

	local stackSlot = findStackableSlot(inv, itemId, maxSlots)
	if stackSlot then
		inv[stackSlot].quantity += quantity
		return true, stackSlot
	end

	local slot = firstEmptySlot(inv, maxSlots)
	if not slot then
		return false, "inventory_full"
	end

	inv[slot] = {
		id = itemId,
		name = reg.name,
		icon = reg.icon,
		description = reg.description or "",
		quantity = quantity,
		stackable = reg.stackable or false,
		isWeapon = reg.isWeapon or false,
		canHeal = reg.canHeal or false,
		healQuantity = reg.healQuantity or 0,
		ammoId = reg.ammoId,
		magazineSize = reg.magazineSize,
		currentAmmo = reg.isWeapon and 0 or nil,
	}
	return true, slot
end

-- Removes up to `quantity` from the given slot. If the slot's quantity drops
-- to 0 or below, the slot is cleared. Returns true if any amount was removed.
function ServerInventory.RemoveItem(player, slotIndex, quantity)
	quantity = quantity or 1
	local inv = getOrCreate(player.UserId)
	local slot = inv[slotIndex]
	if not slot then return false end

	slot.quantity -= quantity
	if slot.quantity <= 0 then
		inv[slotIndex] = nil
	end
	return true
end

-- Removes `quantity` of itemId across however many slots hold it.
-- Returns true only if the player held enough; otherwise nothing is removed.
function ServerInventory.RemoveById(player, itemId, quantity)
	quantity = quantity or 1
	if ServerInventory.GetTotalQuantity(player, itemId) < quantity then
		return false
	end
	local inv = getOrCreate(player.UserId)
	local remaining = quantity
	for i = ServerInventory.GetMaxSlots(player), 1, -1 do
		local slot = inv[i]
		if slot and slot.id == itemId and remaining > 0 then
			local take = math.min(slot.quantity, remaining)
			slot.quantity -= take
			remaining -= take
			if slot.quantity <= 0 then inv[i] = nil end
		end
	end
	return true
end

-- Returns the total quantity of itemId the player holds across all slots.
function ServerInventory.GetTotalQuantity(player, itemId)
	local inv = getOrCreate(player.UserId)
	local total = 0
	for i = 1, ServerInventory.GetMaxSlots(player) do
		local slot = inv[i]
		if slot and slot.id == itemId then
			total += slot.quantity
		end
	end
	return total
end

-- Checks whether the player holds enough of every ingredient for a recipe.
-- `recipe.ingredients` is the same shape used in ItemRegistry.Recipes:
-- { {id=..., quantity=...}, ... }
function ServerInventory.HasIngredients(player, recipe)
	for _, ing in ipairs(recipe.ingredients) do
		if ServerInventory.GetTotalQuantity(player, ing.id) < ing.quantity then
			return false
		end
	end
	return true
end

-- Cleans up a player's inventory when they leave. Call this from
-- Players.PlayerRemoving in a server script that requires this module.
function ServerInventory.ClearPlayer(player)
	playerInventories[player.UserId] = nil
end

return ServerInventory

-- (exclusive 1) Jan 1 2027
