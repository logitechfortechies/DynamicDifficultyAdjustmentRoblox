local Players = game:GetService("Players")
local Keybinds = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Keybinds")) -- Settings > CONTROLS
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer

local remotes = ReplicatedStorage:WaitForChild("HorrorGame", 10):WaitForChild("Remotes", 10)
local playerKickRequest = remotes:WaitForChild("PlayerKickRequest", 10)

local MAX_KICK_DIST = 6 -- a pushed zombie lands ~4.5 studs away

local activeEnemyGuis = {}

-- a changed Interact key relabels the kick prompts already on screen
Keybinds.Changed:Connect(function()
	for _, bb in pairs(activeEnemyGuis) do
		local p = bb:FindFirstChild("Prompt")
		if p and p:IsA("TextLabel") then
			p.Text = "[" .. Keybinds.label("Interact") .. "] KICK"
		elseif p then
			require(ReplicatedStorage.HorrorGame.Modules.KeyCapUI).relabel(p:FindFirstChild("KeyCap"), Keybinds.keyName("Interact"))
		end
	end
end)

local function createEnemyBillboard(model)
	local root = model:FindFirstChild("HumanoidRootPart")
	if not root then return end

	if activeEnemyGuis[model] then
		activeEnemyGuis[model]:Destroy()
		activeEnemyGuis[model] = nil
	end

	local bb = Instance.new("BillboardGui")
	bb.Name = "KickBillboard"
	bb.Adornee = root
	bb.Size = UDim2.new(0, 50, 0, 75)
	bb.StudsOffset = Vector3.new(0, 4, 0)
	bb.AlwaysOnTop = false
	bb.ResetOnSpawn = false
	bb.Enabled = true  
	bb.Parent = model

	local arrow = Instance.new("TextLabel")
	arrow.Name = "Arrow"
	arrow.Size = UDim2.new(1, 0, 0.55, 0)
	arrow.Position = UDim2.new(0, 0, 0, 0)
	arrow.BackgroundTransparency = 1
	arrow.Text = "▼"
	arrow.TextColor3 = Color3.new(1, 1, 1)
	arrow.TextScaled = true
	arrow.Font = Enum.Font.GothamBold
	arrow.TextTransparency = 0
	arrow.Parent = bb

	local promptLabel = Instance.new("TextLabel")
	promptLabel.Name = "Prompt"
	promptLabel.Size = UDim2.new(1, 0, 0.38, 0)
	promptLabel.Position = UDim2.new(0, 0, 0.6, 0)
	promptLabel.BackgroundTransparency = 1
	promptLabel.BorderSizePixel = 0
	promptLabel.Text = "[" .. Keybinds.label("Interact") .. "] KICK"
	promptLabel.TextColor3 = Color3.new(1, 1, 1)
	promptLabel.TextScaled = true
	promptLabel.Font = Enum.Font.GothamBold
	promptLabel.Visible = false  
	promptLabel.Parent = bb

	activeEnemyGuis[model] = bb
end

local function removeBillboard(model)
	if activeEnemyGuis[model] then
		activeEnemyGuis[model]:Destroy()
		activeEnemyGuis[model] = nil
	end
	if _G.KICK_TARGET_MODEL == model then
		_G.KICK_TARGET_MODEL = nil
	end
end

local blinkTime = 0
local BLINK_ON  = 0.35
local BLINK_OFF = 0.25

RunService.Heartbeat:Connect(function(dt)
	blinkTime += dt

	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if not hrp then return end

	local cycle = BLINK_ON + BLINK_OFF
	local blink = (blinkTime % cycle) < BLINK_ON

	for model, bb in pairs(activeEnemyGuis) do
		if not model.Parent then
			activeEnemyGuis[model] = nil
			continue
		end

		local enemyRoot = model:FindFirstChild("HumanoidRootPart")
		if not enemyRoot then continue end

		local dist = (hrp.Position - enemyRoot.Position).Magnitude
		local inRange = dist <= MAX_KICK_DIST

		local arrow = bb:FindFirstChild("Arrow")
		if arrow then
			arrow.TextTransparency = blink and 0 or 0.9
		end

		local prompt = bb:FindFirstChild("Prompt")
		if prompt then
			prompt.Visible = inRange
		end

		if inRange then
			_G.KICK_TARGET_MODEL = model
		elseif _G.KICK_TARGET_MODEL == model then
			_G.KICK_TARGET_MODEL = nil
		end
	end
end)

local trackedConnections = {}

local function trackEnemy(model)
	if trackedConnections[model] then return end

	trackedConnections[model] = model:GetAttributeChangedSignal("KickPromptVisible"):Connect(function()
		local visible = model:GetAttribute("KickPromptVisible")
		if visible then
			createEnemyBillboard(model)
		else
			removeBillboard(model)
		end
	end)

	model.AncestryChanged:Connect(function()
		if not model.Parent then
			removeBillboard(model)
			if trackedConnections[model] then
				trackedConnections[model]:Disconnect()
				trackedConnections[model] = nil
			end
		end
	end)
end

local enemiesFolder = workspace:WaitForChild("Enemies", 10)
if enemiesFolder then
	for _, m in ipairs(enemiesFolder:GetChildren()) do
		if m:IsA("Model") then trackEnemy(m) end
	end
	enemiesFolder.ChildAdded:Connect(function(child)
		if child:IsA("Model") then task.defer(trackEnemy, child) end
	end)
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if not Keybinds.is(input, "Interact") then return end
	if not _G.KICK_TARGET_MODEL or _G.IS_KICKING then return end
	if _G.IS_GRABBED then return end

	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	local enemyRoot = _G.KICK_TARGET_MODEL:FindFirstChild("HumanoidRootPart")
	if not hrp or not enemyRoot then return end

	if (hrp.Position - enemyRoot.Position).Magnitude > MAX_KICK_DIST then return end

	playerKickRequest:FireServer(_G.KICK_TARGET_MODEL)
	removeBillboard(_G.KICK_TARGET_MODEL)
end)
