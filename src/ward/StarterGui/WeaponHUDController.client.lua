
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

local crossCanvas = gui:WaitForChild("CrossCanvas", 10)
local ammoHolder  = gui:WaitForChild("AmmoHolder", 10)
local weaponIcon  = nil
local ammoText    = nil
local arcSegments = {}

local slotWidgets = {}
for hk = 1, 8 do
    local frame = crossCanvas:FindFirstChild("HK_" .. hk)
    if frame then
        local ic = frame:FindFirstChild("Icon")
        if ic then
            ic.Size = UDim2.fromOffset(72, 42)
            ic.Position = UDim2.new(0.5, 0, 0.45, 0)
            ic.AnchorPoint = Vector2.new(0.5, 0.5)
        end
        slotWidgets[hk] = {
            frame  = frame,
            icon   = ic,
            ammo   = frame:FindFirstChild("Ammo"),
            num    = frame:FindFirstChild("Num"),
            stroke = frame:FindFirstChildOfClass("UIStroke"),
        }
    end
end

local C_BG_EMPTY   = Color3.fromRGB(10,  10,  12)
local C_BG_ITEM    = Color3.fromRGB(16,  16,  20)
local C_BG_SEL     = Color3.fromRGB(32,  32,  40)
local C_BORDER     = Color3.fromRGB(65,  65,  72)
local C_BORDER_SEL = Color3.fromRGB(215, 215, 225)
local C_NUM        = Color3.fromRGB(160, 160, 168)
local C_NUM_SEL    = Color3.fromRGB(255, 255, 255)
local C_AMMO       = Color3.fromRGB(200, 200, 208)

local SHOW_DURATION = 2.2
local FADE_IN_TIME  = 0.12
local FADE_OUT_TIME = 0.40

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

local tweenIn   = nil
local tweenOut  = nil
local hideTask  = nil

local function cancelAll()
    if tweenIn  then tweenIn:Cancel();  tweenIn  = nil end
    if tweenOut then tweenOut:Cancel(); tweenOut = nil end
    if hideTask then task.cancel(hideTask); hideTask = nil end
end

local function hideCross()
    cancelAll()
    tweenOut = TweenService:Create(
        crossCanvas,
        TweenInfo.new(FADE_OUT_TIME, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
        {GroupTransparency = 1}
    )
    tweenOut:Play()
    tweenOut.Completed:Connect(function(state)
        if state == Enum.PlaybackState.Completed then
            crossCanvas.Visible = false
        end
    end)
end

local function showCross()
    cancelAll()
    crossCanvas.Visible = true
    tweenIn = TweenService:Create(
        crossCanvas,
        TweenInfo.new(FADE_IN_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        {GroupTransparency = 0}
    )
    tweenIn:Play()

    hideTask = task.delay(SHOW_DURATION, function()
        hideTask = nil
        hideCross()
    end)
end

local function refreshCross()
    local inv      = _G.INVENTORY or {}
    local hotkeys  = _G.WEAPON_HOTKEYS or {}
    local eqSlot   = _G.EQUIPPED_WEAPON_SLOT

    for hk, w in pairs(slotWidgets) do
        if not w.frame then continue end
        local invSlot  = hotkeys[hk]
        local item     = invSlot and inv[invSlot] or nil
        if item and item.isWeapon ~= true then item = nil end

        local isSel = invSlot ~= nil and eqSlot == invSlot

        if isSel then
            w.frame.BackgroundColor3 = C_BG_SEL
            w.stroke.Color           = C_BORDER_SEL
            w.stroke.Thickness       = 1.5
            w.num.TextColor3         = C_NUM_SEL
        elseif item then
            w.frame.BackgroundColor3 = C_BG_ITEM
            w.stroke.Color           = C_BORDER
            w.stroke.Thickness       = 1
            w.num.TextColor3         = C_NUM
        else
            w.frame.BackgroundColor3 = C_BG_EMPTY
            w.stroke.Color           = C_BORDER
            w.stroke.Thickness       = 1
            w.num.TextColor3         = C_NUM
        end

        if item then
            local wt = getWeaponThumb()
            local shown3d = wt and w.icon and wt.apply(w.icon, item, {
                aspect = 72 / 42,
                flat = true,
                transparency = isSel and 0 or 0.22,
            })
            if not shown3d and w.icon then
                w.icon.Image             = normalizeIcon(getHudIcon(item))
                w.icon.ImageTransparency = isSel and 0 or 0.20
                w.icon.Visible           = w.icon.Image ~= ""
            end
            local cur = math.max(0, tonumber(item.currentAmmo) or 0)
            local res = getReserveAmmo(inv, item.ammoId)
            w.ammo.Text = cur .. "/" .. res
        else
            local wt = getWeaponThumb()
            if wt and w.icon then wt.clear(w.icon) end
            if w.icon then
                w.icon.Image = ""
                w.icon.Visible = false
            end
            w.ammo.Text  = ""
        end
    end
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
    if crossCanvas.Visible then refreshCross() end
end

local lastEquipped    = "INIT"
local lastAmmoHash    = ""
local lastInvOpen     = false

buildCircularHUD()

RunService.Heartbeat:Connect(function()
    local inv     = _G.INVENTORY or {}
    local hotkeys = _G.WEAPON_HOTKEYS or {}
    local eqSlot  = _G.EQUIPPED_WEAPON_SLOT

    local invOpen = _G.INVENTORY_OPEN == true
    if invOpen and not lastInvOpen then
        if crossCanvas.Visible then hideCross() end
        ammoHolder.Visible = false
    elseif not invOpen and lastInvOpen then
        refreshAmmoHUD()
    end
    lastInvOpen = invOpen

    local eqStr = tostring(eqSlot or "nil")
    if eqStr ~= lastEquipped then
        lastEquipped = eqStr
        if eqSlot then
            refreshCross()
            showCross()
        else
            hideCross()
        end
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
    for hk = 1, 8 do
        local si = hotkeys[hk]
        local it = si and inv[si]
        if it and it.isWeapon then
            hash ..= "|" .. hk .. "=" .. tostring(it.id or it.weaponId or "") .. ":" .. tostring(it.currentAmmo or 0)
        end
    end

    if hash ~= lastAmmoHash then
        lastAmmoHash = hash
        refreshAmmoHUD()
        if crossCanvas.Visible then refreshCross() end
    end
end)
