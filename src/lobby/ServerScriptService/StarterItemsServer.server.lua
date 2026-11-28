local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remotes = ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Remotes")
local pickupEvent = remotes:WaitForChild("PickupItem")

local _ok, ItemRegistry = pcall(require, ReplicatedStorage.HorrorGame.Modules.ItemRegistry)
if not _ok then
    task.wait(1)
    _ok, ItemRegistry = pcall(require, ReplicatedStorage.HorrorGame.Modules.ItemRegistry)
    if not _ok then
        warn("[StarterItemsServer] Failed to load ItemRegistry: " .. tostring(ItemRegistry))
        return
    end
end

local ServerInventory = require(ReplicatedStorage.HorrorGame.Modules.ServerInventory)

-- Define which items to give on spawn and their quantities
local STARTER_ITEMS = {
    -- Weapons (non-stackable, quantity 1 each)
    { id = "Handgun",    quantity = 1 },
    { id = "USP",        quantity = 1 },
    { id = "Shotgun",    quantity = 1 },
    { id = "M4",         quantity = 1 },
    { id = "Magnum44",   quantity = 1 },
    -- Ammo (stackable)
    { id = "Ammo9mm",    quantity = 50 },
    { id = "AmmoShotgun", quantity = 30 },
    { id = "AmmoRifle",  quantity = 60 },
    { id = "Ammo44",     quantity = 30 },
    -- Consumables
    { id = "GreenHerb",      quantity = 1 },
    { id = "HealthInjector", quantity = 2 },
    -- Crafting materials
    { id = "Scrap",      quantity = 5 },
    { id = "GunPowder",  quantity = 5 },
}

local function buildPayload(itemDef)
    local data = ItemRegistry.get(itemDef.id)
    if not data then return nil end

    local payload = {
        id           = itemDef.id,
        name         = data.name,
        icon         = data.icon or "",
        description  = data.description or "",
        quantity     = itemDef.quantity,
        stackable    = data.stackable or false,
        maxStack     = data.maxStack,
        canHeal      = data.canHeal or false,
        healQuantity = data.healQuantity or 0,
        canCraft     = data.canCraft or false,
        isWeapon     = data.isWeapon or false,
        weaponId     = data.weaponId,
        damage       = data.damage,
        fireRate     = data.fireRate,
        range        = data.range,
        magazineSize = data.magazineSize,
        currentAmmo  = 0,
        reloadTime   = data.reloadTime,
        shellReload  = data.shellReload or false,
        fireSoundId  = data.fireSoundId,
        reloadSoundId = data.reloadSoundId,
        emptySoundId = data.emptySoundId,
        equipSoundId = data.equipSoundId,
        modelName    = data.modelName,
        gripPosX     = data.gripPosX,
        gripPosY     = data.gripPosY,
        gripPosZ     = data.gripPosZ,
        gripRotX     = data.gripRotX,
        gripRotY     = data.gripRotY,
        gripRotZ     = data.gripRotZ,
        idleAnimId   = data.idleAnimId,
        WalkForwardAnimID = data.WalkForwardAnimID,
        WalkBackAnimID    = data.WalkBackAnimID,
        WalkLeftAnimID    = data.WalkLeftAnimID,
        WalkRightAnimID   = data.WalkRightAnimID,
        CrouchIdleAnimID    = data.CrouchIdleAnimID,
        CrouchForwardAnimID = data.CrouchForwardAnimID,
        CrouchBackAnimID    = data.CrouchBackAnimID,
        CrouchLeftAnimID    = data.CrouchLeftAnimID,
        CrouchRightAnimID   = data.CrouchRightAnimID,
        weaponSprintId = data.weaponSprintId,
        hitMultipliers = data.hitMultipliers,
        allowHipFire  = data.allowHipFire,
        aimingId      = data.aimingId,
        shootAimId    = data.shootAimId,
        shootHipId    = data.shootHipId,
        reloadAnimId  = data.reloadAnimId,
        equipAnimId   = data.equipAnimId,
        ammoId        = data.ammoId,
        fireMode      = data.fireMode,
        pellets       = data.pellets,
        spread        = data.spread,
        critChance    = data.critChance,
        recoilPitch   = data.recoilPitch,
        recoilYawMax  = data.recoilYawMax,
        recoilRollMax = data.recoilRollMax,
        recoilBack    = data.recoilBack,
        pumpSoundId   = data.pumpSoundId,
        pumpAnimId    = data.pumpAnimId,
        startReloadSoundId = data.startReloadSoundId,
        endReloadSoundId   = data.endReloadSoundId,
        startReloadAnimId  = data.startReloadAnimId,
        endReloadAnimId    = data.endReloadAnimId,
        -- No pickupToken: client won't try to confirm back to server
        pickupToken   = nil,
    }
    return payload
end

-- Players who have already been given (or are about to be given) their starter
-- items. Without this, the ClientReady handler AND the 8s fallback both fired,
-- so everyone got every starter item twice.
local starterGiven = {}

local function giveStarterItems(player)
    if starterGiven[player] then return end
    starterGiven[player] = true

    -- Small delay to ensure client-side scripts (PickupClient, InventoryLogic) are ready
    task.delay(3, function()
        if not player or not player.Parent then return end

        for _, itemDef in ipairs(STARTER_ITEMS) do
            local payload = buildPayload(itemDef)
            if payload then
                -- Record it in the authoritative server inventory first, then
                -- tell the client to show it.
                ServerInventory.AddItem(player, itemDef.id, itemDef.quantity)
                pickupEvent:FireClient(player, payload)
            end
        end
    end)
end

local function onPlayerAdded(player)
    -- Wait for PickupClient to signal it is ready before firing starter items
    local readyRemote = remotes:WaitForChild("ClientReady")
    local conn
    conn = readyRemote.OnServerEvent:Connect(function(firedPlayer)
        if firedPlayer == player then
            conn:Disconnect()
            giveStarterItems(player)
        end
    end)
    -- Fallback: give items anyway after 8s if ClientReady never fires
    task.delay(8, function()
        if not player or not player.Parent then return end
        giveStarterItems(player)
    end)
end

Players.PlayerAdded:Connect(onPlayerAdded)

Players.PlayerRemoving:Connect(function(player)
    starterGiven[player] = nil
    ServerInventory.ClearPlayer(player)
end)

-- Handle players already in the game
for _, player in ipairs(Players:GetPlayers()) do
    onPlayerAdded(player)
end

print("[StarterItemsServer] Active. Players will receive all starter items on spawn.")