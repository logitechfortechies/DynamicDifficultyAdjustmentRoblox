local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remotes = ReplicatedStorage.HorrorGame.Remotes
local _itemRegModule = ReplicatedStorage.HorrorGame.Modules.ItemRegistry
local _ok, ItemRegistry = pcall(require, _itemRegModule)
if not _ok then

    task.wait(1)
    _ok, ItemRegistry = pcall(require, _itemRegModule)
    if not _ok then
        error("[ItemPickupServer] ItemRegistry inacessível: " .. tostring(ItemRegistry))
    end
end
local ServerInventory = require(ReplicatedStorage.HorrorGame.Modules.ServerInventory)
local ItemPayload = require(ReplicatedStorage.HorrorGame.Modules.ItemPayload)
local pickupEvent = remotes.PickupItem
local pickupResultEvent = remotes:FindFirstChild("PickupResult")
if not pickupResultEvent then
    pickupResultEvent = Instance.new("RemoteEvent")
    pickupResultEvent.Name = "PickupResult"
    pickupResultEvent.Parent = remotes
end

local function getModelValue(model, name, valueType)
    local v = model:FindFirstChild(name)
    if v and (v:IsA("StringValue") or v:IsA("IntValue") or v:IsA("NumberValue") or v:IsA("BoolValue")) then
        return v.Value
    end
    return nil
end

local pendingPickups = {}

local function setupItem(model)
    if not model:IsA("Model") then return end
    local data = ItemRegistry.get(model.Name)
    if not data then
        return
    end
    local rootPart = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
    if not rootPart then return end
    if rootPart:FindFirstChildOfClass("ProximityPrompt") then return end

    local icon     = getModelValue(model, "Icon")     or data.icon or ""
    local name     = getModelValue(model, "Name")     or data.name
    local quantity = getModelValue(model, "Quantity") or 1

    local prompt = Instance.new("ProximityPrompt")
    prompt.ActionText            = "Pick up"
    prompt.ObjectText            = name
    prompt.HoldDuration          = 0
    prompt.MaxActivationDistance = 7 -- an arm and a step, not a magnet
    prompt.RequiresLineOfSight   = false
	prompt.Parent                = rootPart
	prompt.Style = Enum.ProximityPromptStyle.Custom

    prompt.Triggered:Connect(function(player)
        if not player or not player:IsDescendantOf(Players) then return end
        if not model.Parent then return end
        if not prompt.Enabled then return end

        local token = HttpService:GenerateGUID(false)
        pendingPickups[player] = pendingPickups[player] or {}
        pendingPickups[player][token] = {
            model = model,
            prompt = prompt,
            itemName = name,
            quantity = quantity,
        }

        prompt.Enabled = false

        -- Every registry field is copied (see ItemPayload), so new item data
        -- such as animation clips or melee stats reaches the client automatically.
        pickupEvent:FireClient(player, ItemPayload.build(model.Name, quantity, {
            name = name,
            icon = icon,
            pickupToken = token,
        }))

        task.delay(5, function()
            local bucket = pendingPickups[player]
            local pending = bucket and bucket[token]
            if not pending then return end
            if pending.prompt and pending.prompt.Parent then
                pending.prompt.Enabled = true
            end
            bucket[token] = nil
        end)
    end)
end

pickupResultEvent.OnServerEvent:Connect(function(player, pickupToken, accepted)
    if type(pickupToken) ~= "string" then return end

    local bucket = pendingPickups[player]
    local pending = bucket and bucket[pickupToken]
    if not pending then return end

    bucket[pickupToken] = nil

    if accepted and pending.model and pending.model.Parent then
        -- Record the pickup in the authoritative server inventory.
        ServerInventory.AddItem(player, pending.model.Name, pending.quantity)
        pending.model:Destroy()
        return
    end

    if pending.prompt and pending.prompt.Parent then
        pending.prompt.Enabled = true
    end
end)

Players.PlayerRemoving:Connect(function(player)
    pendingPickups[player] = nil
end)

local itemsFolder = workspace:FindFirstChild("Items") or Instance.new("Folder", workspace)
itemsFolder.Name = "Items"
for _, m in ipairs(itemsFolder:GetChildren()) do setupItem(m) end
itemsFolder.ChildAdded:Connect(setupItem)