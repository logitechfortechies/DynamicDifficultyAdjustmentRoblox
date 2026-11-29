local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players           = game:GetService("Players")

local modules         = ReplicatedStorage.HorrorGame.Modules
local ItemRegistry    = require(modules.ItemRegistry)
local ServerInventory = require(modules.ServerInventory)

local useEvent   = ReplicatedStorage.HorrorGame.Remotes.UseItem
local healEvent  = ReplicatedStorage.HorrorGame.Remotes.HealPlayer
local craftEvent = ReplicatedStorage.HorrorGame.Remotes:WaitForChild("CraftItem")
local hooks      = game:GetService("ServerStorage"):WaitForChild("GameHooks")

local lastUse, lastCraft = {}, {}
Players.PlayerRemoving:Connect(function(p)
    lastUse[p] = nil
    lastCraft[p] = nil
end)

-- Healing: the client only tells us WHICH item it used. Whether it's a heal
-- item, how much it heals, and whether the player actually owns one all come
-- from the server (ItemRegistry + ServerInventory), never from the client.
useEvent.OnServerEvent:Connect(function(player, itemData)
    local now = os.clock()
    if now - (lastUse[player] or 0) < 0.3 then return end
    lastUse[player] = now
    if type(itemData) ~= "table" or type(itemData.id) ~= "string" then return end
    local reg = ItemRegistry.get(itemData.id)
    if not reg or not reg.canHeal then return end

    local char     = player.Character
    local humanoid = char and char:FindFirstChildOfClass("Humanoid")
    if not humanoid or humanoid.Health <= 0 then return end
    if char:GetAttribute("Downed") == true or player:GetAttribute("Downed") == true then return end
    if humanoid.Health >= humanoid.MaxHealth then return end

    if not ServerInventory.RemoveById(player, itemData.id, 1) then return end

    local before = humanoid.Health
    local amount = tonumber(reg.healQuantity) or 0
    if _G.TLN_RoleMult then amount *= _G.TLN_RoleMult(player, "heal") end -- Doctor (RosterService)
    humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + amount)
    local healed = humanoid.Health - before

    healEvent:FireClient(player, healed)
end)

-- Crafting: validate the recipe against the server inventory and apply it, so
-- crafted items exist server-side too.
craftEvent.OnServerEvent:Connect(function(player, recipeIndex)
    local now = os.clock()
    if now - (lastCraft[player] or 0) < 0.25 then return end
    lastCraft[player] = now
    if type(recipeIndex) ~= "number" then return end
    local recipe = ItemRegistry.Recipes[recipeIndex]
    if not recipe then return end
    if not ServerInventory.HasIngredients(player, recipe) then return end
    for _, ing in ipairs(recipe.ingredients) do
        ServerInventory.RemoveById(player, ing.id, ing.quantity)
    end
    if not ServerInventory.AddItem(player, recipe.result.id, recipe.result.quantity) then
        -- no room for the result: give the ingredients back and correct the
        -- client, which already applied the craft locally
        for _, ing in ipairs(recipe.ingredients) do
            ServerInventory.AddItem(player, ing.id, ing.quantity)
        end
        hooks.InventoryChanged:Fire(player)
    end
end)
