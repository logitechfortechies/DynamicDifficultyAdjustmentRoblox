local Players           = game:GetService("Players")
local Keybinds = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Keybinds")) -- Settings > CONTROLS
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService      = game:GetService("TweenService")
local UserInputService  = game:GetService("UserInputService")
local StarterGui        = game:GetService("StarterGui")

local player      = Players.LocalPlayer
local remotes     = ReplicatedStorage:WaitForChild("HorrorGame", 10):WaitForChild("Remotes", 10)
local pickupEvent       = remotes:WaitForChild("PickupItem", 10)
local pickupResultEvent = remotes:WaitForChild("PickupResult", 10)
local useEvent          = remotes:WaitForChild("UseItem", 10)

local PICKUP_SOUND_ID = "rbxassetid://121233466860663"
local PICKUP_SOUND_VOLUME = 0.8

local function playOneShotSound(soundId, volume)
    if not soundId or soundId == "" or soundId == "rbxassetid://0" then return end

    local sound = Instance.new("Sound")
    sound.SoundId = soundId
    sound.Volume = volume or 1
    sound.RollOffMode = Enum.RollOffMode.InverseTapered
    sound.Parent = player:WaitForChild("PlayerGui")
    sound:Play()
    sound.Ended:Once(function()
        sound:Destroy()
    end)
    task.delay(8, function()
        if sound.Parent then sound:Destroy() end
    end)
end

_G.INVENTORY           = _G.INVENTORY or {}
_G.SelectedInventorySlot = _G.SelectedInventorySlot or 1

local function GRID_SLOTS() return _G.INVENTORY_SLOTS or 8 end

do
	local ordered = {}
	local maxKey = GRID_SLOTS()
	for k in pairs(_G.INVENTORY) do
		if typeof(k) == "number" and k > maxKey then maxKey = k end
	end
	for i = 1, maxKey do
		local slot = _G.INVENTORY[i]
		if slot then table.insert(ordered, slot) end
	end
	for k in pairs(_G.INVENTORY) do
		_G.INVENTORY[k] = nil
	end
	for i = 1, math.min(#ordered, GRID_SLOTS()) do
		_G.INVENTORY[i] = ordered[i]
	end
	if #ordered > GRID_SLOTS() then
	end
end

local function getIconNumericId(icon)
    if icon == nil then return nil end
    local s = tostring(icon)
    return string.match(s, "(%d+)")
end

local function normalizeIcon(icon)
    if icon == nil then return "" end
    local s = tostring(icon)
    if s == "" then return "" end
    if string.match(s, "^rbxassetid://") or string.match(s, "^rbxthumb://") or string.match(s, "^http") then
        return s
    end
    local numeric = getIconNumericId(s)
    return numeric and ("rbxassetid://"..numeric) or ""
end

local function setIconImage(imageLabel, rawIcon)
    -- Items without an uploaded icon use "text:NAME" and show a text badge.
    do
        local raw = rawIcon and tostring(rawIcon) or ""
        local badge = imageLabel and imageLabel:FindFirstChild("IconText")
        if imageLabel and raw:sub(1, 5) == "text:" then
            imageLabel.Image = ""
            imageLabel.ImageTransparency = 1
            imageLabel.Visible = true
            if not badge then
                badge = Instance.new("TextLabel")
                badge.Name = "IconText"
                badge.Size = UDim2.fromScale(0.92, 0.42)
                badge.Position = UDim2.fromScale(0.5, 0.5)
                badge.AnchorPoint = Vector2.new(0.5, 0.5)
                badge.BackgroundTransparency = 1
                badge.TextScaled = true
                badge.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
                badge.TextColor3 = Color3.fromRGB(232, 224, 210)
                local stroke = Instance.new("UIStroke")
                stroke.Thickness = 1
                stroke.Parent = badge
                badge.Parent = imageLabel
            end
            badge.Text = raw:sub(6)
            badge.Visible = true
            return
        elseif badge then
            badge.Visible = false
        end
    end

    if not imageLabel then return end

    local normalized = normalizeIcon(rawIcon)
    imageLabel.Image = normalized
    imageLabel.Visible = normalized ~= ""
    imageLabel.ImageTransparency = 0

    if normalized == "" or string.match(normalized, "^rbxthumb://") then return end

    local iconNumericId = getIconNumericId(rawIcon)
    task.delay(0.25, function()
        if not imageLabel.Parent then return end
        if imageLabel.IsLoaded then return end
        if not iconNumericId then return end
        imageLabel.Image = "rbxthumb://type=Asset&id="..iconNumericId.."&w=150&h=150"
    end)
end

local HEAL_USE_COOLDOWN = 1
local lastHealUseAt = 0

local function invOccupiedCount()
	local n = 0
	for i = 1, GRID_SLOTS() do
		if _G.INVENTORY[i] then
			n += 1
		end
	end
	return n
end

local function findFirstEmptySlot()
	for i = 1, GRID_SLOTS() do
		if not _G.INVENTORY[i] then
			return i
		end
	end
	return nil
end

local function getItemMaxStack(payload)
    if not payload.stackable then return 1 end
    local maxStack = tonumber(payload.maxStack) or 10
    return math.max(1, math.floor(maxStack))
end

local function makeInventoryItem(payload, quantity, stackable, maxStack)
    local item = {}
    for key, value in pairs(payload) do
        if key ~= "pickupToken" then
            item[key] = value
        end
    end
    item.quantity = quantity
    item.stackable = stackable
    item.maxStack = maxStack
    item.description = item.description or ""
    return item
end

local function canFitPayload(payload)
    local amount = math.max(1, math.floor(tonumber(payload.quantity) or 1))
    if not payload.stackable then
        return invOccupiedCount() < GRID_SLOTS()
    end

    local maxStack = getItemMaxStack(payload)
    local capacity = 0

    for i = 1, GRID_SLOTS() do
        local slot = _G.INVENTORY[i]
        if slot and slot.id == payload.id then
            local slotMax = tonumber(slot.maxStack) or maxStack
            capacity += math.max(0, slotMax - (slot.quantity or 0))
        end
    end

    local freeSlots = math.max(0, GRID_SLOTS() - invOccupiedCount())
    capacity += freeSlots * maxStack

    return capacity >= amount
end

local function addToInventory(payload)
    local amount = math.max(1, math.floor(tonumber(payload.quantity) or 1))
    local maxStack = getItemMaxStack(payload)

    if not canFitPayload(payload) then
        return nil, "full"
    end

    if payload.stackable then
        local remaining = amount

        for i = 1, GRID_SLOTS() do
            local slot = _G.INVENTORY[i]
            if slot and slot.id == payload.id and remaining > 0 then
                local slotMax = tonumber(slot.maxStack) or maxStack
                local available = math.max(0, slotMax - (slot.quantity or 0))
                if available > 0 then
                    local moved = math.min(remaining, available)
                    slot.quantity += moved
                    slot.maxStack = slotMax
                    remaining -= moved
                    if remaining <= 0 then
                        return i, "stacked"
                    end
                end
            end
        end

        local lastSlot = nil
        while remaining > 0 do
            local ei = findFirstEmptySlot()
            if not ei then
                return nil, "full"
            end
            local moved = math.min(remaining, maxStack)
            _G.INVENTORY[ei] = makeInventoryItem(payload, moved, true, maxStack)
            remaining -= moved
            lastSlot = ei
        end

        return lastSlot, "added"
    end

    local ei = findFirstEmptySlot()
    if not ei then
        return nil, "full"
    end

    _G.INVENTORY[ei] = makeInventoryItem(payload, amount, false, 1)

    return ei, "added"
end

local function refreshInventoryUI()
    if _G.RefreshInventoryUI then
        pcall(_G.RefreshInventoryUI)
        return
    end
    local invGui = player.PlayerGui:FindFirstChild("InventoryGui"); if not invGui then return end
    local panel  = invGui:FindFirstChild("InvPanel"); if not panel then return end
    local page   = panel:FindFirstChild("PageItems"); if not page then return end
    local grid   = page:FindFirstChild("Grid"); if not grid then return end
    for i = 1, (_G.INVENTORY_SLOTS or 8) do
        local slot = grid:FindFirstChild("Slot"..i); if not slot then continue end
        local item = _G.INVENTORY[i]
        local icon = slot:FindFirstChild("Icon")
        local qty  = slot:FindFirstChild("Qty")
        local dots = slot:FindFirstChild("Dots")
        if item then
            if icon then
                setIconImage(icon, item.icon)
            end
            if qty  then qty.Text  = item.quantity > 1 and tostring(item.quantity) or "" end
            if dots then dots.Visible = false end
        else
            if icon then
                icon.Image = ""
                icon.Visible = false
            end
            if qty  then qty.Text  = "" end
            if dots then dots.Visible = true end
        end
    end
end

local function useItem(slotIdx)
    local item = _G.INVENTORY[slotIdx]
    if not item then return false end
    if not item.canHeal then return false end

    local char = player.Character
    local humanoid = char and char:FindFirstChildOfClass("Humanoid")
    if not humanoid then return false end
    if humanoid.Health >= humanoid.MaxHealth then
        return false
    end

    local now = os.clock()
    if now - lastHealUseAt < HEAL_USE_COOLDOWN then
        return false
    end
    lastHealUseAt = now

    -- (Dec 23 2026) the wound is dressed first (HandWork), the item is used up when that is done: a shot, a run
    -- or a hand round your throat stops it and costs nothing
    local id = item.id
    local function used()
        local slot = _G.INVENTORY[slotIdx]
        if not slot or slot.id ~= id then
            slotIdx = nil
            for i = 1, GRID_SLOTS() do
                if _G.INVENTORY[i] and _G.INVENTORY[i].id == id then slotIdx = i break end
            end
            slot = slotIdx and _G.INVENTORY[slotIdx]
        end
        if not slot or humanoid.Health <= 0 or humanoid.Health >= humanoid.MaxHealth then return end
        useEvent:FireServer(slot)
        slot.quantity -= 1
        if slot.quantity <= 0 then _G.INVENTORY[slotIdx] = nil end
        refreshInventoryUI()
        if _G.RefreshInventoryUI then _G.RefreshInventoryUI() end
    end
    if _G.HandHeal then return _G.HandHeal(item, used) end
    used()
    return true
end
_G.UseSelectedItem = useItem

local function useFirstHealItem()
    for i = 1, GRID_SLOTS() do
        local item = _G.INVENTORY[i]
        if item and item.canHeal then
            local ok = useItem(i)
            if ok then
                return
            end
        end
    end
end

UserInputService.InputBegan:Connect(function(inp, gp)
    if gp then return end
    if Keybinds.is(inp, "Heal") then
        if _G.MENU_OPEN or _G.OVERLAY_OPEN or _G.FIELD_MENU_OPEN or (_G.IsLobbyHubOpen and _G.IsLobbyHubOpen()) then return end
        useFirstHealItem()
    elseif Keybinds.is(inp, "Interact") and _G.IS_ADS ~= true then
        if _G.INVENTORY_OPEN == true and not _G.OVERLAY_OPEN and not _G.FIELD_MENU_OPEN then
            useItem(_G.SelectedInventorySlot or 1)
        end
    end
end)

local _clientReadyEvent = remotes:WaitForChild("ClientReady", 10)
_clientReadyEvent:FireServer()
-- Tell server this client is ready to receive starter items

pickupEvent.OnClientEvent:Connect(function(payload)
    local idx, result = addToInventory(payload)

    if result == "full" then
        if payload.pickupToken then
            pickupResultEvent:FireServer(payload.pickupToken, false)
        end
        if _G.PushPickupFeed then pcall(_G.PushPickupFeed, payload.id, payload.quantity, { full = true }) end
        return
    end

    -- RE-style pickup line on the right (PickupFeed)
    if _G.PushPickupFeed then pcall(_G.PushPickupFeed, payload.id, payload.quantity) end
    -- key items get shown in the 3D inspect view (ItemInspect), RE style
    if payload.keyItem and _G.InspectItem then
        task.delay(0.25, function() pcall(_G.InspectItem, payload.id, { header = "KEY ITEM OBTAINED" }) end)
    end

    if payload.pickupToken then
        pickupResultEvent:FireServer(payload.pickupToken, true)
    end

    if payload.isWeapon and idx then
        task.spawn(function()
            local waited = 0
            while not _G.WEAPON_HOTKEYS and waited < 5 do
                task.wait(0.1); waited += 0.1
            end
            _G.WEAPON_HOTKEYS = _G.WEAPON_HOTKEYS or {}
            local alreadyHasKey = false
            for _, boundSlot in pairs(_G.WEAPON_HOTKEYS) do
                if boundSlot == idx then alreadyHasKey = true; break end
            end
            if not alreadyHasKey then
                for numKey = 1, 8 do
                    if not _G.WEAPON_HOTKEYS[numKey] then
                        if _G.AssignWeaponHotkey then
                            _G.AssignWeaponHotkey(numKey, idx)
                        else
                            _G.WEAPON_HOTKEYS[numKey] = idx
                        end
                        break
                    end
                end
            end
        end)
    end

    if _G.HandWork then
        task.delay(0.2, playOneShotSound, PICKUP_SOUND_ID, PICKUP_SOUND_VOLUME * 0.7) -- when the hand has it
    else
        playOneShotSound(PICKUP_SOUND_ID, PICKUP_SOUND_VOLUME)
    end
    if _G.PlayPickupAnim then _G.PlayPickupAnim() end
    refreshInventoryUI()
end)


-----------------------------------------------------------------------------
-- Server-authoritative inventory (InventoryService)
--  * InventorySync: the server sends the full inventory after it changes it
--    (joining with your saved gear, stash moves, a melee weapon breaking,
--    dying in the ward). We replace _G.INVENTORY in place with it.
--  * InventoryReport: we tell the server what we hold now and then. The server
--    keeps the LOWER count per item, so spending ammo or discarding items is
--    respected but nothing can be created client-side.
-----------------------------------------------------------------------------
do
    local hgRemotes = game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Remotes")
    local syncEvent = hgRemotes:WaitForChild("InventorySync")
    local reportEvent = hgRemotes:WaitForChild("InventoryReport")

    local function counts()
        local c = {}
        for i = 1, GRID_SLOTS() do
            local it = _G.INVENTORY[i]
            if it and it.id then c[it.id] = (c[it.id] or 0) + (tonumber(it.quantity) or 1) end
        end
        return c
    end
    local function serialize(c)
        local keys = {}
        for k in pairs(c) do table.insert(keys, k) end
        table.sort(keys)
        local parts = {}
        for _, k in ipairs(keys) do table.insert(parts, k .. "=" .. c[k]) end
        return table.concat(parts, ",")
    end
    local lastSent = nil

    syncEvent.OnClientEvent:Connect(function(data)
        if type(data) ~= "table" then return end
        local fresh = {}
        for _, entry in ipairs(data.slots or {}) do
            local p = entry.item
            if type(p) == "table" and entry.slot then
                fresh[entry.slot] = makeInventoryItem(p, tonumber(p.quantity) or 1, p.stackable == true, getItemMaxStack(p))
            end
        end
        -- keep loaded magazines for guns that are still in the same slot
        for i, old in pairs(_G.INVENTORY) do
            local new = fresh[i]
            if type(old) == "table" and new and old.id == new.id and old.currentAmmo then new.currentAmmo = old.currentAmmo end
        end
        -- put the gun away if the equipped slot no longer holds that weapon
        local eq = _G.EQUIPPED_WEAPON_SLOT
        if eq and not (fresh[eq] and fresh[eq].isWeapon and _G.INVENTORY[eq] and fresh[eq].id == _G.INVENTORY[eq].id) then
            if _G.UnequipWeapon then pcall(_G.UnequipWeapon) end
        end
        -- replace in place (other scripts hold a reference to this table)
        for k in pairs(_G.INVENTORY) do _G.INVENTORY[k] = nil end
        for k, v in pairs(fresh) do _G.INVENTORY[k] = v end
        -- weapon hotkeys 1..8 in slot order
        if _G.ResetWeaponHotkeys then pcall(_G.ResetWeaponHotkeys) end
        if _G.AssignWeaponHotkey then
            local key = 1
            for i = 1, GRID_SLOTS() do
                local it = _G.INVENTORY[i]
                if it and it.isWeapon and key <= 8 then
                    pcall(_G.AssignWeaponHotkey, key, i)
                    key += 1
                end
            end
        end
        refreshInventoryUI()
        if _G.RefreshInventoryUI then pcall(_G.RefreshInventoryUI) end
        lastSent = serialize(counts())
    end)

    task.spawn(function()
        while true do
            task.wait(1)
            local c = counts()
            local key = serialize(c)
            if key ~= lastSent then
                lastSent = key
                reportEvent:FireServer(c)
            end
        end
    end)
end

-- (lean 1) Dec 26 2026
