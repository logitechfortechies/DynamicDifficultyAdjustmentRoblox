local InventoryModule = {}

InventoryModule.Config = {
	MaxSlots = 16,
}

local inventory = {}

function InventoryModule.AddItem(item)
	if #inventory >= InventoryModule.Config.MaxSlots then
		return false, "Inventário cheio!"
	end
	table.insert(inventory, item)
	return true
end

function InventoryModule.RemoveItem(id)
	for i, item in ipairs(inventory) do
		if item.id == id then
			table.remove(inventory, i)
			return true
		end
	end
	return false
end

function InventoryModule.HasItem(id)
	for _, item in ipairs(inventory) do
		if item.id == id then return true end
	end
	return false
end

function InventoryModule.GetAll()
	return inventory
end

function InventoryModule.Clear()
	inventory = {}
end

return InventoryModule
