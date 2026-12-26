local Players = game:GetService("Players")
local Keybinds = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Keybinds")) -- Settings > CONTROLS
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
-- RE-style key cap from Alex's UI kit (same look as the parry [F] and the interaction prompts)
local KeyCapUI = require(ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("KeyCapUI"))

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
	bb.Size = UDim2.new(0, 160, 0, 70)
	bb.StudsOffset = Vector3.new(0, 4, 0)
	bb.AlwaysOnTop = false -- (AlwaysOnTop billboards don't render in this game)
	bb.LightInfluence = 0
	bb.ResetOnSpawn = false
	bb.Enabled = true
	bb.Parent = model

	-- staggered marker: a small blinking diamond, as in the RE kit
	local arrow = Instance.new("TextLabel")
	arrow.Name = "Arrow"
	arrow.Size = UDim2.new(1, 0, 0, 20)
	arrow.Position = UDim2.new(0, 0, 0, 0)
	arrow.BackgroundTransparency = 1
	arrow.Text = "◆"
	arrow.TextColor3 = KeyCapUI.RING
	arrow.TextSize = 16
	arrow.FontFace = KeyCapUI.FONT_BOLD
	arrow.TextStrokeTransparency = 0.5
	arrow.TextTransparency = 0
	arrow.Parent = bb

	-- in range: [E] KICK as a key cap
	local promptLabel = KeyCapUI.hint(bb, Keybinds.keyName("Interact"), "Kick", 26)
	promptLabel.Name = "Prompt"
	promptLabel.AnchorPoint = Vector2.new(0.5, 0)
	promptLabel.Position = UDim2.new(0.5, 0, 0, 28)
	promptLabel.Visible = false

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

-- (Dec 23 2026) next to a staggered body [E] is KICK and nothing else: a bag or a door beside it used to take the key
local PPS = game:GetService("ProximityPromptService")
local heldPrompts = false
RunService.Heartbeat:Connect(function()
	local want = _G.KICK_TARGET_MODEL ~= nil
	if want and not heldPrompts and PPS.Enabled then
		PPS.Enabled, heldPrompts = false, true
	elseif not want and heldPrompts then
		heldPrompts = false
		local c = player.Character
		if player:GetAttribute("IsGrabbed") ~= true and not (c and c:GetAttribute("Downed") == true) then PPS.Enabled = true
		else player:SetAttribute("PromptGate", true) end -- grabbed meanwhile: GrabClient turns them back on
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
	if not Keybinds.is(input, "Interact") or _G.IS_ADS == true then return end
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

-- (lean 1) Dec 26 2026
