-- ItemPayload
--
-- Builds the item table the client keeps in _G.INVENTORY for any registry item.
-- It copies EVERY field from ItemRegistryData, so new fields (animation clips,
-- melee stats, ...) reach the client without editing a hand-written list.
-- Used by item pickups, loot, the stash and inventory sync.

local ItemRegistry = require(script.Parent.ItemRegistry)

local ItemPayload = {}

function ItemPayload.build(id, quantity, overrides)
	local data = ItemRegistry.get(id)
	if not data then return nil end
	local p = {}
	for k, v in pairs(data) do p[k] = v end
	p.id           = id
	p.name         = data.name or id
	p.icon         = data.icon or ""
	p.description  = data.description or ""
	p.quantity     = quantity or 1
	p.stackable    = data.stackable or false
	p.canHeal      = data.canHeal or false
	p.healQuantity = data.healQuantity or 0
	p.canCraft     = data.canCraft or false
	p.isWeapon     = data.isWeapon or false
	p.isMelee      = data.isMelee or false
	if p.isWeapon then p.currentAmmo = 0 end
	if overrides then
		for k, v in pairs(overrides) do p[k] = v end
	end
	return p
end

return ItemPayload
