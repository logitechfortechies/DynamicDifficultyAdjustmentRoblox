-- this script re-runs on every respawn but its CrosshairGui survives (ResetOnSpawn = false): drop the old copy, whose script is gone
do local pg = game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui"); local old = pg and pg:FindFirstChild("CrosshairGui"); if old then old:Destroy() end end
-- CrosshairController
--
-- With a gun out the four bars sit on the edge of the real cone the next shot
-- can land in (WeaponController: _G.WEAPON_SPREAD_DEG, hipfire wide / ADS
-- tight, blooming with every shot), at the current camera zoom. Aiming down
-- sights with a scoped weapon (_G.WEAPON_SCOPE) shows a round sight picture
-- instead. No gun: a small dot. Free cursor (menus, Alt): nothing.

local Players          = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService       = game:GetService("RunService")

local player    = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui", 10)
local camera    = workspace.CurrentCamera

local screenGui = Instance.new("ScreenGui")
screenGui.Name           = "CrosshairGui"
screenGui.ResetOnSpawn   = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder   = 10
screenGui.Parent         = playerGui

local container = Instance.new("Frame")
container.BackgroundTransparency = 1
container.AnchorPoint = Vector2.new(0.5, 0.5)
container.Position    = UDim2.new(0.5, 0, 0.5, 0)
container.Size        = UDim2.new(0, 120, 0, 120)
container.Parent      = screenGui

-- (Dec 11 2026) the RE kit's palette (MenuKit): bone bars on ink, amber while on an anomaly, a red X
-- where the gun is blocked; faded while sprinting / reloading (you can't shoot then)
local WHITE = Color3.fromRGB(232, 224, 210) -- MenuKit BONE
local BLACK = Color3.fromRGB(7, 8, 10)      -- MenuKit INK
local AMBER = Color3.fromRGB(206, 174, 116)  -- MenuKit AMBER
local RED   = Color3.fromRGB(226, 64, 52)   -- MenuKit RED

local SPREAD_REST = 5
local BAR_LEN     = 9
local BAR_THICK   = 2

local function makeBar(name)
	local out = Instance.new("Frame")
	out.Name = name .. "Out"; out.BackgroundColor3 = BLACK
	out.BackgroundTransparency = 0.40; out.BorderSizePixel = 0
	out.AnchorPoint = Vector2.new(0.5, 0.5); out.ZIndex = 1; out.Parent = container
	local bar = Instance.new("Frame")
	bar.Name = name; bar.BackgroundColor3 = WHITE
	bar.BackgroundTransparency = 0; bar.BorderSizePixel = 0
	bar.AnchorPoint = Vector2.new(0.5, 0.5); bar.ZIndex = 2; bar.Parent = container
	return bar, out
end

local bT, bTO = makeBar("Top")
local bB, bBO = makeBar("Bot")
local bL, bLO = makeBar("Lft")
local bR, bRO = makeBar("Rgt")
local BARS = { bT, bB, bL, bR }
local OUTS = { bTO, bBO, bLO, bRO }

local function makeDot(sz, parent)
	local o = Instance.new("Frame")
	o.BackgroundColor3 = BLACK; o.BackgroundTransparency = 0.4
	o.BorderSizePixel = 0; o.AnchorPoint = Vector2.new(0.5, 0.5)
	o.Position = UDim2.new(0.5, 0, 0.5, 0); o.Size = UDim2.new(0, sz + 2, 0, sz + 2); o.ZIndex = 1; o.Parent = parent
	Instance.new("UICorner", o).CornerRadius = UDim.new(1, 0)
	local d = Instance.new("Frame")
	d.BackgroundColor3 = WHITE; d.BackgroundTransparency = 0
	d.BorderSizePixel = 0; d.AnchorPoint = Vector2.new(0.5, 0.5)
	d.Position = UDim2.new(0.5, 0, 0.5, 0); d.Size = UDim2.new(0, sz, 0, sz); d.ZIndex = 2; d.Parent = parent
	Instance.new("UICorner", d).CornerRadius = UDim.new(1, 0)
	return d, o
end

local dotInWeapon, dotInWeaponOut = makeDot(3, container)

local simpleDot = Instance.new("Frame")
simpleDot.BackgroundTransparency = 1; simpleDot.AnchorPoint = Vector2.new(0.5, 0.5)
simpleDot.Position = UDim2.new(0.5, 0, 0.5, 0); simpleDot.Size = UDim2.new(0, 30, 0, 30); simpleDot.Parent = screenGui
makeDot(4, simpleDot)

-- blocked-gun marker: a small red X on the cover the gun would hit first (AimLine)
local blockMark = Instance.new("Frame")
blockMark.Name = "Blocked"; blockMark.BackgroundTransparency = 1
blockMark.AnchorPoint = Vector2.new(0.5, 0.5); blockMark.Size = UDim2.fromOffset(16, 16)
blockMark.Visible = false; blockMark.Parent = screenGui
for _, rot in ipairs({ 45, -45 }) do
	local o = Instance.new("Frame"); o.BorderSizePixel = 0; o.BackgroundColor3 = BLACK; o.BackgroundTransparency = 0.4
	o.AnchorPoint = Vector2.new(0.5, 0.5); o.Position = UDim2.fromScale(0.5, 0.5); o.Size = UDim2.fromOffset(16, 4); o.Rotation = rot; o.Parent = blockMark
	local b = Instance.new("Frame"); b.BorderSizePixel = 0; b.BackgroundColor3 = RED
	b.AnchorPoint = Vector2.new(0.5, 0.5); b.Position = UDim2.fromScale(0.5, 0.5); b.Size = UDim2.fromOffset(14, 2); b.Rotation = rot; b.ZIndex = 2; b.Parent = blockMark
end
local AimLine = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("AimLine"))
local aimAt, onAnomaly, blockedAt = 0, false, nil
local tint, fade = 0, 0
local function isAnomaly(inst)
	local m = inst and inst:FindFirstAncestorOfClass("Model")
	local h = m and m:FindFirstChildOfClass("Humanoid")
	if not h or h.Health <= 0 or m:GetAttribute("Ally") == true then return false end
	return Players:GetPlayerFromCharacter(m) == nil
end

local function applyGap(g)
	local h = BAR_LEN / 2
	bT.Size = UDim2.new(0, BAR_THICK, 0, BAR_LEN); bTO.Size = UDim2.new(0, BAR_THICK + 2, 0, BAR_LEN + 2)
	bT.Position = UDim2.new(0.5, 0, 0.5, -(g + h)); bTO.Position = bT.Position
	bB.Size = UDim2.new(0, BAR_THICK, 0, BAR_LEN); bBO.Size = UDim2.new(0, BAR_THICK + 2, 0, BAR_LEN + 2)
	bB.Position = UDim2.new(0.5, 0, 0.5, (g + h)); bBO.Position = bB.Position
	bL.Size = UDim2.new(0, BAR_LEN, 0, BAR_THICK); bLO.Size = UDim2.new(0, BAR_LEN + 2, 0, BAR_THICK + 2)
	bL.Position = UDim2.new(0.5, -(g + h), 0.5, 0); bLO.Position = bL.Position
	bR.Size = UDim2.new(0, BAR_LEN, 0, BAR_THICK); bRO.Size = UDim2.new(0, BAR_LEN + 2, 0, BAR_THICK + 2)
	bR.Position = UDim2.new(0.5, (g + h), 0.5, 0); bRO.Position = bR.Position
end

local curGap = SPREAD_REST
local kick = 0
applyGap(SPREAD_REST)
container.Visible = false
simpleDot.Visible = false

-- the scope: a circle whose huge stroke blacks out everything around it
local scope = Instance.new("Frame")
scope.Name = "Scope"
scope.AnchorPoint = Vector2.new(0.5, 0.5)
scope.Position = UDim2.fromScale(0.5, 0.5)
scope.Size = UDim2.fromScale(0.86, 0.86)
scope.BackgroundTransparency = 1
scope.Visible = false
scope.Parent = screenGui
local aspect = Instance.new("UIAspectRatioConstraint")
aspect.AspectRatio = 1
aspect.DominantAxis = Enum.DominantAxis.Height
aspect.Parent = scope
Instance.new("UICorner", scope).CornerRadius = UDim.new(0.5, 0)
local outside = Instance.new("UIStroke")
outside.Color = BLACK
outside.Thickness = 1600
outside.Parent = scope
local rim = Instance.new("Frame")
rim.BackgroundTransparency = 1
rim.Size = UDim2.fromScale(1, 1)
rim.Parent = scope
Instance.new("UICorner", rim).CornerRadius = UDim.new(0.5, 0)
local rimStroke = Instance.new("UIStroke")
rimStroke.Color = Color3.fromRGB(26, 26, 28)
rimStroke.Thickness = 12
rimStroke.Transparency = 0.15
rimStroke.Parent = rim
local function line(size, pos, color)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color or BLACK
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = size
	f.Position = pos
	f.Parent = scope
	return f
end
line(UDim2.new(1, 0, 0, 2), UDim2.fromScale(0.5, 0.5))
line(UDim2.new(0, 2, 1, 0), UDim2.fromScale(0.5, 0.5))
line(UDim2.new(0.32, 0, 0, 6), UDim2.fromScale(0.16, 0.5))
line(UDim2.new(0.32, 0, 0, 6), UDim2.fromScale(0.84, 0.5))
line(UDim2.new(0, 6, 0.32, 0), UDim2.fromScale(0.5, 0.84))
local red = line(UDim2.fromOffset(4, 4), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(230, 40, 30))
Instance.new("UICorner", red).CornerRadius = UDim.new(1, 0)

local MODE_NONE   = "none"
local MODE_WEAPON = "weapon"
local MODE_FREE   = "free"
local curMode     = nil

local function setMode(m)
	if m == curMode then return end
	curMode = m
	if m == MODE_WEAPON then
		container.Visible = true
		simpleDot.Visible = false
		UserInputService.MouseIconEnabled = false
	elseif m == MODE_NONE then
		container.Visible = false
		simpleDot.Visible = true
		UserInputService.MouseIconEnabled = false
	else
		container.Visible = false
		simpleDot.Visible = false
		UserInputService.MouseIconEnabled = true
	end
end

-- a small visual kick on every shot (the real bloom is in the spread)
_G.OnWeaponShot = function()
	if curMode ~= MODE_WEAPON then return end
	kick = 6
end

RunService.Heartbeat:Connect(function(dt)
	local isFree = _G.FORCE_MOUSE_DEFAULT == true or _G.INVENTORY_OPEN == true or _G.CURSOR_UNLOCKED == true
	if isFree then setMode(MODE_FREE); scope.Visible = false; blockMark.Visible = false; return end

	if _G.EQUIPPED_WEAPON_SLOT == nil then setMode(MODE_NONE); scope.Visible = false; blockMark.Visible = false; return end
	setMode(MODE_WEAPON)

	local scoped = _G.SCOPE_VIEW == true or _G.SIGHT_VIEW == true -- ScopeView draws the glass (real weapons)
	scope.Visible = false
	container.Visible = not scoped

	local spread = tonumber(_G.WEAPON_SPREAD_DEG) or 2
	local cam = workspace.CurrentCamera or camera
	local half = math.tan(math.rad(cam.FieldOfView / 2))
	local px = math.tan(math.rad(spread)) / half * (cam.ViewportSize.Y / 2)
	kick = math.max(0, kick - dt * 45)
	local target = math.clamp(px, 2, 160) + kick
	curGap = curGap + (target - curGap) * math.min(1, dt * 20)
	applyGap(curGap)
	-- what the crosshair is on (30 times a second): an anomaly turns it amber; cover the gun would hit
	-- first gets a red X and the bars fade
	local now = os.clock()
	if now >= aimAt then
		aimAt = now + 1 / 30
		local it = (_G.INVENTORY or {})[_G.EQUIPPED_WEAPON_SLOT]
		local range = math.clamp(tonumber(it and it.range) or 250, 20, 600)
		local _, _, hit, _, blocked = AimLine.solve(player.Character, cam.CFrame, cam.CFrame.LookVector, range)
		onAnomaly = hit ~= nil and not blocked and isAnomaly(hit.Instance)
		blockedAt = blocked and blocked.Position or nil
	end
	tint += ((onAnomaly and 1 or 0) - tint) * math.min(1, dt * 14)
	local wantFade = (_G.IS_SPRINTING == true and 0.85) or (_G.IS_RELOADING == true and 0.55) or (blockedAt and 0.5) or 0
	fade += (wantFade - fade) * math.min(1, dt * 12)
	local col = WHITE:Lerp(AMBER, tint)
	for i, b in ipairs(BARS) do
		b.BackgroundColor3 = col
		b.BackgroundTransparency = fade
		OUTS[i].BackgroundTransparency = 0.4 + 0.6 * fade
	end
	dotInWeapon.BackgroundColor3 = col
	if blockedAt and not scoped then
		local sp, onScreen = cam:WorldToViewportPoint(blockedAt)
		blockMark.Visible = onScreen
		blockMark.Position = UDim2.fromOffset(sp.X, sp.Y)
	else
		blockMark.Visible = false
	end
	dotInWeapon.Visible = _G.IS_ADS == true or spread < 1
	dotInWeaponOut.Visible = dotInWeapon.Visible
end)

-- (sight 1) Dec 25 2026
