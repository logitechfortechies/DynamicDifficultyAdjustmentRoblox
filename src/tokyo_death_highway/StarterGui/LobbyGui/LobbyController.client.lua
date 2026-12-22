-- LobbyController
--
-- Location title cards and the Survival-only HUD:
--  * ShowLocation:Fire(title, subtitle) shows a location card (the title menu
--    and the arrival after a teleport use it)
--  * a card when you extract ("EXTRACTED", just before the teleport home)
--  * the wave HUD (EndlessZombiesGui) is only shown in Survival
-- Queueing for a match lives in TravelClient / QueueService (the pads in the
-- Sanctuary); leaving a match in LobbyService.

local Players      = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local gui    = script.Parent

local showLocation = gui:WaitForChild("ShowLocation")
local card         = gui:WaitForChild("LocationCard")

-- the old mission card and hold-[L] bar aren't used any more
for _, name in ipairs({ "Mission", "ReturnHint" }) do
	local old = gui:FindFirstChild(name)
	if old then old.Visible = false end
end

local function tween(obj, t, props, style, dir)
	local tw = TweenService:Create(obj, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function rescale()
	local s = math.clamp(camera.ViewportSize.Y / 1080, 0.55, 1.35)
	for _, d in ipairs(gui:GetDescendants()) do
		if d:IsA("UIScale") and d.Name == "Scale" then d.Scale = s end
	end
end
rescale()
camera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)

local function isAlive()
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.Health > 0
end

---------------------------------------------------------------------------
-- Location title card
---------------------------------------------------------------------------
local cardToken = 0
local function showCard(title, subtitle)
	cardToken += 1
	local my = cardToken
	_G.LOCATION_CARD_UNTIL = os.clock() + 5.3 -- ProgressHud banners wait for the card to clear
	card.Title.Text = title
	card.Subtitle.Text = subtitle or ""
	card.Title.TextTransparency = 1
	card.Title.UIStroke.Transparency = 1
	card.Subtitle.TextTransparency = 1
	card.Rule.Size = UDim2.fromOffset(0, 2)
	card.Visible = true
	tween(card.Title, 1.2, { TextTransparency = 0 })
	tween(card.Title.UIStroke, 1.2, { Transparency = 0.55 })
	tween(card.Rule, 1.0, { Size = UDim2.fromOffset(260, 2) }, Enum.EasingStyle.Quart)
	task.delay(0.4, function()
		if my == cardToken then tween(card.Subtitle, 1.2, { TextTransparency = 0.15 }) end
	end)
	task.delay(4.2, function()
		if my ~= cardToken then return end
		tween(card.Title, 1.0, { TextTransparency = 1 })
		tween(card.Title.UIStroke, 1.0, { Transparency = 1 })
		tween(card.Subtitle, 1.0, { TextTransparency = 1 })
		tween(card.Rule, 0.8, { Size = UDim2.fromOffset(0, 2) })
		task.delay(1.0, function() if my == cardToken then card.Visible = false end end)
	end)
end

---------------------------------------------------------------------------
-- Mode-dependent HUD
---------------------------------------------------------------------------
local function applyMode()
	if _G.MENU_OPEN then return end
	local survival = player:GetAttribute("Mode") == "Survival"
	local waveHud = player.PlayerGui:FindFirstChild("EndlessZombiesGui")
	if waveHud then waveHud.Enabled = survival end
end

showLocation.Event:Connect(function(title, subtitle)
	applyMode()
	showCard(title, subtitle)
end)

local lastMode = player:GetAttribute("Mode")
player:GetAttributeChangedSignal("Mode"):Connect(function()
	local mode = player:GetAttribute("Mode")
	applyMode()
	if mode == "Extracted" and lastMode == "Survival" and isAlive() then
		showCard("EXTRACTED", "Loot secured   \u{00B7}   Heading back to the Sanctuary")
	end
	lastMode = mode
end)

player.CharacterAdded:Connect(function()
	task.wait(0.3)
	applyMode()
end)
-- The wave HUD is recreated on respawn (ResetOnSpawn), so re-apply then too.
player.PlayerGui.ChildAdded:Connect(function(c)
	if c.Name == "EndlessZombiesGui" then task.defer(applyMode) end
end)
applyMode()
