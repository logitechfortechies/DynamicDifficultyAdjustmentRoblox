-- this script re-runs on every respawn but its HPIconGui survives (ResetOnSpawn = false): drop the old copy, whose script is gone
do local pg = game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui"); local old = pg and pg:FindFirstChild("HPIconGui"); if old then old:Destroy() end end
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer

local CONFIG = {
	icons = {
		high   = "109607771582287", 
		medium = "130291243413981",  
		low    = "108366270459874",  
	},

	thresholdLowPct    = 0.20,
	thresholdMediumPct = 0.50,

	iconSize     = UDim2.new(0, 320, 0, 200),
	iconPosition = UDim2.new(1, -260, 1, -60),

	fadeInDuration  = 0.4,  
	flashDuration   = 2.5, 
	fadeOutDuration = 0.6, 
}

local function getThumb(assetId)
	return ("rbxthumb://type=Asset&id=%s&w=420&h=420"):format(assetId)
end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "HPIconGui"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = player.PlayerGui

local iconImage = Instance.new("ImageLabel")
iconImage.Name = "HPIcon"
iconImage.BackgroundTransparency = 1
iconImage.Size = CONFIG.iconSize
iconImage.Position = CONFIG.iconPosition
iconImage.AnchorPoint = Vector2.new(1, 1)
iconImage.ScaleType = Enum.ScaleType.Stretch
iconImage.ImageTransparency = 1
iconImage.Visible = false
iconImage.Parent = screenGui

local currentState = "high"
local pulseTween  = nil
local flashTimer  = nil
local fadeId      = 0

local function stopPulse()
	if pulseTween then
		pulseTween:Cancel()
		pulseTween = nil
	end
end

local function stopAll()
	fadeId += 1
	stopPulse()
	if flashTimer then task.cancel(flashTimer); flashTimer = nil end
	iconImage.ImageTransparency = 1
	iconImage.Visible = false
end

local function fadeIn(steps, duration, callback)
	local myFadeId = fadeId
	local stepTime = duration / steps
	iconImage.ImageTransparency = 1
	iconImage.Visible = true
	for i = 1, steps do
		if fadeId ~= myFadeId then return end
		iconImage.ImageTransparency = 1 - (i / steps)
		task.wait(stepTime)
	end
	if fadeId ~= myFadeId then return end
	iconImage.ImageTransparency = 0
	if callback then callback() end
end

local function fadeOut(myFadeId)
	local steps = 20
	local stepTime = CONFIG.fadeOutDuration / steps
	for i = 1, steps do
		if fadeId ~= myFadeId then return end
		iconImage.ImageTransparency = i / steps
		task.wait(stepTime)
	end
	if fadeId ~= myFadeId then return end
	iconImage.Visible = false
	iconImage.ImageTransparency = 1
end

local function flashAndFade(assetId)
	stopAll()
	local myFadeId = fadeId

	iconImage.Image = getThumb(assetId)

	task.spawn(function()
		fadeIn(20, CONFIG.fadeInDuration, nil)
		if fadeId ~= myFadeId then return end

		flashTimer = task.delay(CONFIG.flashDuration, function()
			if fadeId ~= myFadeId then return end
			fadeOut(myFadeId)
		end)
	end)
end

local function startPulse(assetId)
	stopAll()
	local myFadeId = fadeId

	iconImage.Image = getThumb(assetId)

	task.spawn(function()
		fadeIn(20, CONFIG.fadeInDuration, function()
			if fadeId ~= myFadeId then return end

			local tweenInfo = TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
			pulseTween = TweenService:Create(iconImage, tweenInfo, { ImageTransparency = 0.5 })
			pulseTween:Play()
		end)
	end)
end

local function updateIcon(currentHealth, maxHealth)
	if currentHealth <= 0 then
		currentState = "dead"
		stopAll()
		return
	end

	local pct = currentHealth / math.max(1, maxHealth or 100)
	if pct <= CONFIG.thresholdLowPct then
		if currentState ~= "low" then
			currentState = "low"
			startPulse(CONFIG.icons.low)
		end

	elseif pct <= CONFIG.thresholdMediumPct then
		if currentState ~= "medium" then
			currentState = "medium"
			flashAndFade(CONFIG.icons.medium)
		end

	else
		if currentState ~= "high" then
			currentState = "high"
			flashAndFade(CONFIG.icons.high)
		end
	end
end

local function onCharacterAdded(character)
	local humanoid = character:WaitForChild("Humanoid", 10)

	currentState = "high"
	stopAll()

	humanoid.HealthChanged:Connect(function(newHealth)
		updateIcon(newHealth, humanoid.MaxHealth)
	end)

	humanoid.Died:Connect(function()
		currentState = "dead"
		stopAll()
	end)
end

if player.Character then
	onCharacterAdded(player.Character)
end
player.CharacterAdded:Connect(onCharacterAdded)

RunService.Heartbeat:Connect(function()
	screenGui.Enabled = not _G.INVENTORY_OPEN
end)