-- DownedClient
local Keybinds = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Keybinds")) -- Settings > CONTROLS
--
-- Client half of the co-op downed state (see ServerScriptService.DownedService).
--  * Disables the Dead humanoid state so 0 HP doesn't kill us outright; the
--    server decides between "downed" and "dead" and sets AllowDeath when we
--    should actually die.
--  * While downed: slumped pose, crawl only, no jumping, red-grey screen, and a
--    bleed-out bar.
--  * Hides the revive prompt on our own body (only teammates can revive us).

local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local TweenService      = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player    = Players.LocalPlayer
local character = script.Parent
local humanoid  = character:WaitForChild("Humanoid")
local animator  = humanoid:WaitForChild("Animator")
local root      = character:WaitForChild("HumanoidRootPart")
local camera    = workspace.CurrentCamera

local BLEED_OUT = 30 -- must match DownedService

humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, false)

---------------------------------------------------------------------------
-- Death handshake
---------------------------------------------------------------------------
local function dieIfAllowed()
	if character:GetAttribute("AllowDeath") == true then
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, true)
		if humanoid.Health <= 0 then humanoid:ChangeState(Enum.HumanoidStateType.Dead) end
	end
end
character:GetAttributeChangedSignal("AllowDeath"):Connect(dieIfAllowed)
humanoid.HealthChanged:Connect(function(h)
	if h <= 0 then dieIfAllowed() end
end)

---------------------------------------------------------------------------
-- Own revive prompt: teammates only
---------------------------------------------------------------------------
local function hidePrompt(c)
	if c:IsA("ProximityPrompt") and c.Name == "RevivePrompt" then c.Enabled = false end
end
root.ChildAdded:Connect(hidePrompt)
for _, c in ipairs(root:GetChildren()) do hidePrompt(c) end

---------------------------------------------------------------------------
-- HUD
---------------------------------------------------------------------------
local OSWALD = "rbxasset://fonts/families/Oswald.json"
local ELITE  = "rbxasset://fonts/families/SpecialElite.json"

local gui = Instance.new("ScreenGui")
gui.Name = "DownedGui"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = true
gui.DisplayOrder = 9
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local vignette = Instance.new("Frame")
vignette.Size = UDim2.fromScale(1, 1)
vignette.BackgroundColor3 = Color3.fromRGB(90, 0, 0)
vignette.BorderSizePixel = 0
vignette.Parent = gui
local vg = Instance.new("UIGradient")
vg.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.5, 1), NumberSequenceKeypoint.new(1, 0.35),
})
vg.Parent = vignette

local panel = Instance.new("Frame")
panel.Size = UDim2.fromOffset(560, 130)
panel.Position = UDim2.fromScale(0.5, 0.72)
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.BackgroundTransparency = 1
panel.Parent = gui
local scale = Instance.new("UIScale"); scale.Parent = panel

local title = Instance.new("TextLabel")
title.Size = UDim2.fromOffset(560, 54)
title.BackgroundTransparency = 1
title.FontFace = Font.new(OSWALD, Enum.FontWeight.Bold)
title.TextSize = 48
title.TextColor3 = Color3.fromRGB(205, 52, 44)
title.Text = "YOU'RE DOWN"
title.Parent = panel

local sub = Instance.new("TextLabel")
sub.Size = UDim2.fromOffset(560, 26)
sub.Position = UDim2.fromOffset(0, 56)
sub.BackgroundTransparency = 1
sub.FontFace = Font.new(ELITE)
sub.TextSize = 17
sub.TextColor3 = Color3.fromRGB(232, 224, 210)
sub.Text = Keybinds.fmt("Hold on. A teammate can revive you - they hold [E] next to you.")
sub.Parent = panel

local track = Instance.new("Frame")
track.Size = UDim2.fromOffset(360, 4)
track.Position = UDim2.new(0.5, 0, 0, 96)
track.AnchorPoint = Vector2.new(0.5, 0)
track.BackgroundColor3 = Color3.fromRGB(232, 224, 210)
track.BackgroundTransparency = 0.7
track.BorderSizePixel = 0
track.Parent = panel
local fill = Instance.new("Frame")
fill.Size = UDim2.fromScale(1, 1)
fill.BackgroundColor3 = Color3.fromRGB(205, 52, 44)
fill.BorderSizePixel = 0
fill.Parent = track

local timer = Instance.new("TextLabel")
timer.Size = UDim2.fromOffset(560, 20)
timer.Position = UDim2.fromOffset(0, 106)
timer.BackgroundTransparency = 1
timer.FontFace = Font.new(OSWALD, Enum.FontWeight.Bold)
timer.TextSize = 14
timer.TextColor3 = Color3.fromRGB(232, 224, 210)
timer.TextTransparency = 0.25
timer.Text = ""
timer.Parent = panel

local grade = Instance.new("ColorCorrectionEffect")
grade.Name = "DownedGrade"
grade.Saturation = -0.75
grade.TintColor = Color3.fromRGB(255, 205, 205)
grade.Contrast = 0.1
grade.Enabled = false
grade.Parent = camera
character.AncestryChanged:Connect(function()
	if not character.Parent then grade:Destroy() end
end)

---------------------------------------------------------------------------
-- Downed state
---------------------------------------------------------------------------
local LocalAnimations = require(ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("LocalAnimations"))
local downedTrack = nil
local function getTrack()
	if downedTrack then return downedTrack end
	local id = LocalAnimations.get("Player/Downed")
	if not id then return nil end
	local a = Instance.new("Animation")
	a.AnimationId = id
	downedTrack = animator:LoadAnimation(a)
	downedTrack.Priority = Enum.AnimationPriority.Action4
	downedTrack.Looped = true
	return downedTrack
end

local function setDowned(on)
	if on then
		_G.IS_AIMING = false
		if _G.CancelReload then pcall(_G.CancelReload) end
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
		humanoid.WalkSpeed = 2
		local t = getTrack()
		if t then t:Play(0.35) end
		gui.Enabled = true
		grade.Enabled = true
	else
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
		if downedTrack then downedTrack:Stop(0.4) end
		gui.Enabled = false
		grade.Enabled = false
	end
end
character:GetAttributeChangedSignal("Downed"):Connect(function()
	setDowned(character:GetAttribute("Downed") == true)
end)

RunService.RenderStepped:Connect(function()
	if not gui.Enabled then return end
	if character:GetAttribute("Downed") ~= true then setDowned(false) return end
	scale.Scale = math.clamp(camera.ViewportSize.Y / 1080, 0.55, 1.35)
	local at = character:GetAttribute("BleedOutAt")
	if at then
		local left = math.max(0, at - workspace:GetServerTimeNow())
		fill.Size = UDim2.fromScale(left / BLEED_OUT, 1)
		timer.Text = ("BLEEDING OUT   %d:%02d"):format(math.floor(left / 60), math.floor(left % 60))
	end
end)

-- (road 1) Dec 24 2026: the Highway's notes and endings
