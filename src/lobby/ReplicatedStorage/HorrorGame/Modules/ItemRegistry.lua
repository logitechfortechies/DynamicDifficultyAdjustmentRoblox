
local data = require(script.Parent.ItemRegistryData)
do -- (real weapons) names, numbers, perks and the new weapons: WeaponRealism
	local realism = script.Parent:WaitForChild("WeaponRealism", 10)
	if realism then data = require(realism).apply(data) end
	local feel = script.Parent:WaitForChild("WeaponFeel", 10) -- how long a reload takes, by the kind of weapon
	if feel then data = require(feel).apply(data) end
end

local ItemRegistry = {}
for k, v in pairs(data) do
    if k ~= "Recipes" then
        ItemRegistry[k] = v
    end
end

ItemRegistry.Recipes = data.Recipes or {}

function ItemRegistry.get(modelName)
    return ItemRegistry[modelName] or nil
end

function ItemRegistry.findCraftable(inventory)
    local results = {}
    for _, recipe in ipairs(ItemRegistry.Recipes) do
        local canCraft = true
        for _, ing in ipairs(recipe.ingredients) do
            local total = 0
            for _, slot in ipairs(inventory) do
                if slot.id == ing.id then total += slot.quantity end
            end
            if total < ing.quantity then canCraft = false; break end
        end
        if canCraft then table.insert(results, recipe) end
    end
    return results
end

return ItemRegistry

-- (feel 1) Dec 26 2026
