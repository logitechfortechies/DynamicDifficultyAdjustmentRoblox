
local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local TweenService      = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local _ItemRegistry = nil
local function getItemRegistry()
    if _ItemRegistry then return _ItemRegistry end
    local ok, reg = pcall(require,
        ReplicatedStorage
            :WaitForChild("HorrorGame", 10)
            :WaitForChild("Modules", 10)
            :WaitForChild("ItemRegistry", 10)
    )
    if ok then _ItemRegistry = reg end
    return _ItemRegistry
end

local _WeaponThumb = nil
local function getWeaponThumb()
    if _WeaponThumb ~= nil then return _WeaponThumb end
    local hg = ReplicatedStorage:FindFirstChild("HorrorGame")
    local mods = hg and hg:FindFirstChild("Modules")
    local mod = mods and mods:FindFirstChild("WeaponThumb")
    if mod then
        local ok, wt = pcall(require, mod)
        if ok then _WeaponThumb = wt; return wt end
    end
    return nil
end

local player    = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui", 10)
local gui       = playerGui:WaitForChild("WeaponHUD", 10)

-- (Dec 11 2026) the old RE quick-slot cross (CrossCanvas, HK_1..8) is retired: the weapon wheel
-- (WeaponWheel, [Q]) lists every gun and melee weapon now. Its frame stays in WeaponHUD, hidden.
local crossCanvas = gui:FindFirstChild("CrossCanvas")
if crossCanvas then crossCanvas.Visible = false end
local ammoHolder  = gui:WaitForChild("AmmoHolder", 10)
local weaponIcon  = nil
local ammoText    = nil
local arcSegments = {}

local function normalizeIcon(raw)
    if not raw then return "" end
    local id = tostring(raw):match("(%d+)")
    return id and ("rbxthumb://type=Asset&id=" .. id .. "&w=150&h=150") or ""
end

local function getHudIcon(item)
    if item.hudIcon and item.hudIcon ~= "" then
        return item.hudIcon
    end

    local reg = getItemRegistry()
    local data = reg and reg.get(item.id or item.weaponId or item.name) or nil
    if data and data.hudIcon and data.hudIcon ~= "" then
        item.hudIcon = data.hudIcon  
        return data.hudIcon
    end
    return item.icon or ""
end

local function getReserveAmmo(inv, ammoId)
    if not ammoId or ammoId == "" then return 0 end
    local total = 0
    for _, slot in pairs(inv) do
        if type(slot) == "table" and slot.id == ammoId then
            total += math.max(0, tonumber(slot.quantity) or 0)
        end
    end
    return total
end

local HUD_SIZE      = 130
local ARC_SEGMENTS  = 90
local ARC_START_DEG = 120    
local ARC_TOTAL_DEG = 300    
local ARC_RADIUS    = 54
local ARC_THICKNESS = 8

local C_ARC_HI  = Color3.fromRGB(115,  172, 120)
local C_ARC_MID = Color3.fromRGB(195, 176,  102)
local C_ARC_LOW = Color3.fromRGB(95,  55,  55)
local C_ARC_OFF = Color3.fromRGB(30,   35,  40)

local function buildCircularHUD()

    weaponIcon = ammoHolder:FindFirstChild("WeaponIcon")
    if weaponIcon then
        weaponIcon.Size = UDim2.fromOffset(74, 42)
        weaponIcon.Position = UDim2.new(0.5, 0, 0.43, 0)
        weaponIcon.AnchorPoint = Vector2.new(0.5, 0.5)
    end
    ammoText   = ammoHolder:FindFirstChild("AmmoText")
    arcSegments = {}
    for i = 0, ARC_SEGMENTS - 1 do
        local seg = ammoHolder:FindFirstChild("Seg_" .. i)
        if seg then arcSegments[i] = seg end
    end
end

local function updateHealthArc(pct)
    local lit = math.floor(pct * ARC_SEGMENTS + 0.5)
    local col = pct > 0.5 and C_ARC_HI or (pct > 0.25 and C_ARC_MID or C_ARC_LOW)
    for i = 0, ARC_SEGMENTS - 1 do
        local seg = arcSegments[i]
        if not seg then continue end
        if i < lit then
            seg.BackgroundColor3       = col
            seg.BackgroundTransparency = 0
        else

            seg.BackgroundTransparency = 1
        end
    end
end

local function refreshAmmoHUD()
    local inv    = _G.INVENTORY or {}
    local eqSlot = _G.EQUIPPED_WEAPON_SLOT
    local item   = eqSlot and inv[eqSlot]

    if not item or item.isWeapon ~= true or _G.INVENTORY_OPEN then
        -- (Dec 11 2026) a melee weapon drawn on the weapon wheel shows in the ring like a gun: its icon
        -- and the hits it has left (MeleeServer: MeleeDrawn / MeleeDurability / MeleeDurabilityMax)
        local drawnId = player:GetAttribute("MeleeDrawn")
        if drawnId and drawnId ~= "Fists" and not _G.INVENTORY_OPEN then
            local melee = { id = drawnId }
            if weaponIcon then
                local wt = getWeaponThumb()
                local shown3d = wt and wt.apply(weaponIcon, melee, { aspect = 74 / 42, flat = true })
                if not shown3d then
                    local img = normalizeIcon(getHudIcon(melee))
                    weaponIcon.Image   = img
                    weaponIcon.Visible = img ~= ""
                end
            end
            if ammoText then
                local left = tonumber(player:GetAttribute("MeleeDurability")) or 0
                local max = tonumber(player:GetAttribute("MeleeDurabilityMax")) or left
                ammoText.Text = '<b>' .. left .. '</b><font size="12" color="rgb(180,185,195)">/' .. max .. '</font>'
            end
            ammoHolder.Visible = true
            local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
            if hum then updateHealthArc(math.clamp(hum.Health / hum.MaxHealth, 0, 1)) end
            return
        end
        ammoHolder.Visible = false
        return
    end

    local cur = math.max(0, tonumber(item.currentAmmo) or 0)
    local res = getReserveAmmo(inv, item.ammoId)

    if weaponIcon then
        local wt = getWeaponThumb()
        local shown3d = wt and wt.apply(weaponIcon, item, { aspect = 74 / 42, flat = true })
        if not shown3d then
            local img = normalizeIcon(getHudIcon(item))
            weaponIcon.Image   = img
            weaponIcon.Visible = img ~= ""
        end
    end
    if ammoText then
        ammoText.Text = '<b>' .. cur .. '</b><font size="12" color="rgb(180,185,195)">/' .. res .. '</font>'
    end
    ammoHolder.Visible = true

    local char = game:GetService("Players").LocalPlayer.Character
    local hum  = char and char:FindFirstChildOfClass("Humanoid")
    if hum then
        updateHealthArc(math.clamp(hum.Health / hum.MaxHealth, 0, 1))
    end
end

_G.UpdateWeaponHUD = function(_item)
    refreshAmmoHUD()
end

local lastEquipped    = "INIT"
local lastAmmoHash    = ""
local lastInvOpen     = false

buildCircularHUD()

RunService.Heartbeat:Connect(function()
    local inv     = _G.INVENTORY or {}
    local eqSlot  = _G.EQUIPPED_WEAPON_SLOT

    local invOpen = _G.INVENTORY_OPEN == true
    if invOpen and not lastInvOpen then
        ammoHolder.Visible = false
    elseif not invOpen and lastInvOpen then
        refreshAmmoHUD()
    end
    lastInvOpen = invOpen

    local eqStr = tostring(eqSlot or "nil")
    if eqStr ~= lastEquipped then
        lastEquipped = eqStr
        refreshAmmoHUD()
    end

    local item = eqSlot and inv[eqSlot]
    local char__ = game:GetService("Players").LocalPlayer.Character
    local hum__  = char__ and char__:FindFirstChildOfClass("Humanoid")
    local hp__   = hum__ and math.floor(hum__.Health) or -1
    local reserveHash = ""
    if item and item.ammoId and item.ammoId ~= "" then
        local r = getReserveAmmo(inv, item.ammoId)
        reserveHash = "|res=" .. r
    end
    local hash = tostring(eqSlot) .. "|" .. tostring(item and (item.id or item.weaponId) or "") .. "|" .. tostring(item and item.currentAmmo or -1) .. "|hp=" .. hp__ .. reserveHash
        .. "|m=" .. tostring(player:GetAttribute("MeleeDrawn")) .. ":" .. tostring(player:GetAttribute("MeleeDurability"))
    if hash ~= lastAmmoHash then
        lastAmmoHash = hash
        refreshAmmoHUD()
    end
end)
