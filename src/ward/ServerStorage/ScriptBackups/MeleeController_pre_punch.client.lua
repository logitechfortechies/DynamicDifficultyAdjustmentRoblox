-- MeleeController
--
--   [X] tap   light swing (alternates forehand / backhand) with your best
--             melee weapon (Fire Axe > Crowbar)
--   [X] hold  heavy overhead blow (fires on release after 0.3s, or at 0.6s)
--   [Z]       push - shoves zombies back and staggers them; a staggered
--             zombie can then be kicked with [E] (the existing kick)
-- MeleeServer does the hit detection; this plays the animation, blocks
-- gunfire during the swing and shows weapon durability.

local Players           = game:GetService("Players")
local UserInputService  = game:GetService("UserInputService")
local RunService        = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService      = game:GetService("TweenService")

local player    = Players.LocalPlayer
local character = script.Parent
local humanoid  = character:WaitForChild("Humanoid")
local animator  = humanoid:WaitForChild("Animator")
local camera    = workspace.CurrentCamera

local hg = ReplicatedStorage:WaitForChild("HorrorGame")
local LocalAnimations = require(hg:WaitForChild("Modules"):WaitForChild("LocalAnimations"))
local meleeRequest  = hg.Remotes:WaitForChild("MeleeRequest")
local meleeFeedback = hg.Remotes:WaitForChild("MeleeFeedback")

local CLIPS    = { lightA = "Player/Melee Light A", lightB = "Player/Melee Light B", heavy = "Player/Melee Heavy", push = "Player/Push" }
local DURATION = { light = 0.50, heavy = 0.95, push = 0.60 }
local COOLDOWN = { light = 0.42, heavy = 0.90, push = 1.10 } -- matches MeleeServer
local HEAVY_HOLD, HEAVY_AUTO = 0.3, 0.6

---------------------------------------------------------------------------
-- HUD: durability bar + short messages
---------------------------------------------------------------------------
local OSWALD = "rbxasset://fonts/families/Oswald.json"
local gui = Instance.new("ScreenGui")
gui.Name = "MeleeHud"
gui.ResetOnSpawn = true
gui.IgnoreGuiInset = true
gui.DisplayOrder = 4
gui.Parent = player:WaitForChild("PlayerGui")

local box = Instance.new("Frame")
box.Size = UDim2.fromOffset(260, 46)
box.Position = UDim2.new(0.5, 0, 1, -150)
box.AnchorPoint = Vector2.new(0.5, 1)
box.BackgroundTransparency = 1
box.Parent = gui
local scale = Instance.new("UIScale"); scale.Parent = box

local label = Instance.new("TextLabel")
label.Size = UDim2.new(1, 0, 0, 22)
label.BackgroundTransparency = 1
label.FontFace = Font.new(OSWALD, Enum.FontWeight.Medium)
label.TextSize = 16
label.TextColor3 = Color3.fromRGB(232, 224, 210)
label.TextStrokeTransparency = 0.5
label.TextTransparency = 1
label.Text = ""
label.Parent = box

local track = Instance.new("Frame")
track.Size = UDim2.fromOffset(180, 4)
track.Position = UDim2.new(0.5, 0, 0, 28)
track.AnchorPoint = Vector2.new(0.5, 0)
track.BackgroundColor3 = Color3.new(0, 0, 0)
track.BackgroundTransparency = 1
track.BorderSizePixel = 0
track.Parent = box
local fill = Instance.new("Frame")
fill.Size = UDim2.fromScale(1, 1)
fill.BackgroundColor3 = Color3.fromRGB(232, 224, 210)
fill.BackgroundTransparency = 1
fill.BorderSizePixel = 0
fill.Parent = track

local hudToken = 0
local function flash(text, color, frac)
	hudToken += 1
	local my = hudToken
	scale.Scale = math.clamp(camera.ViewportSize.Y / 1080, 0.6, 1.3)
	label.Text = text
	label.TextColor3 = color or Color3.fromRGB(232, 224, 210)
	label.TextTransparency = 0
	if frac then
		track.BackgroundTransparency = 0.4
		fill.BackgroundTransparency = 0
		fill.Size = UDim2.fromScale(math.clamp(frac, 0, 1), 1)
		fill.BackgroundColor3 = frac > 0.3 and Color3.fromRGB(232, 224, 210) or Color3.fromRGB(205, 52, 44)
	else
		track.BackgroundTransparency = 1
		fill.BackgroundTransparency = 1
	end
	task.delay(2.2, function()
		if my ~= hudToken then return end
		local ti = TweenInfo.new(0.5)
		TweenService:Create(label, ti, { TextTransparency = 1 }):Play()
		TweenService:Create(track, ti, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(fill, ti, { BackgroundTransparency = 1 }):Play()
	end)
end

meleeFeedback.OnClientEvent:Connect(function(fb)
	if type(fb) ~= "table" or not fb.item then return end
	if fb.broke then
		flash(string.upper(fb.name or "weapon") .. " BROKE", Color3.fromRGB(205, 52, 44), nil)
	else
		flash(string.upper(fb.name or "") .. ("   %d / %d"):format(fb.left or 0, fb.max or 0), nil, (fb.left or 0) / math.max(1, fb.max or 1))
	end
end)

---------------------------------------------------------------------------
-- Attacks
---------------------------------------------------------------------------
local tracks = {}
local function getTrack(key)
	if tracks[key] == nil then
		local id = LocalAnimations.get(CLIPS[key])
		if id then
			local a = Instance.new("Animation")
			a.AnimationId = id
			local t = animator:LoadAnimation(a)
			t.Priority = Enum.AnimationPriority.Action4
			t.Looped = false
			tracks[key] = t
		else
			tracks[key] = false
		end
	end
	return tracks[key] or nil
end

local function hasMelee()
	for _, item in pairs(_G.INVENTORY or {}) do
		if type(item) == "table" and item.isMelee then return true end
	end
	return false
end

local function blocked()
	return _G.MENU_OPEN == true or _G.INVENTORY_OPEN == true
		or humanoid.Health <= 0
		or player:GetAttribute("InGame") ~= true
		or character:GetAttribute("Downed") == true
		or character:GetAttribute("IsGrabbed") == true
		or player:GetAttribute("IsGrabbed") == true
		or _G.IS_GRABBED == true or _G.IS_KICKING == true
end

local busyUntil, lastLight, flip, meleeToken = 0, 0, false, 0

local function perform(kind)
	if blocked() or os.clock() < busyUntil then return end
	if kind ~= "push" and not hasMelee() then
		flash("NO MELEE WEAPON   \u{00B7}   [Z] TO PUSH", nil, nil)
		return
	end
	busyUntil = os.clock() + COOLDOWN[kind]
	local key = kind
	if kind == "light" then
		flip = (os.clock() - lastLight < 0.9) and not flip or false
		lastLight = os.clock()
		key = flip and "lightB" or "lightA"
	end
	_G.IS_AIMING = false
	_G.IS_MELEE = true
	meleeToken += 1
	local my = meleeToken
	local t = getTrack(key)
	if t then t:Play(0.05) end
	meleeRequest:FireServer(kind)
	task.delay(DURATION[kind], function()
		if my == meleeToken then _G.IS_MELEE = false end
	end)
end

local holdStart = nil
UserInputService.InputBegan:Connect(function(input, gp)
	if gp then return end
	if input.KeyCode == Enum.KeyCode.X then
		holdStart = os.clock()
	elseif input.KeyCode == Enum.KeyCode.Z then
		perform("push")
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.X and holdStart then
		local held = os.clock() - holdStart
		holdStart = nil
		perform(held >= HEAVY_HOLD and "heavy" or "light")
	end
end)
RunService.Heartbeat:Connect(function()
	if holdStart and os.clock() - holdStart >= HEAVY_AUTO then
		holdStart = nil
		perform("heavy")
	end
end)

character.AncestryChanged:Connect(function()
	if not character.Parent then _G.IS_MELEE = false end
end)
