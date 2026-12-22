
local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService  = game:GetService("UserInputService")
local TweenService      = game:GetService("TweenService")
local ContextActionService = game:GetService("ContextActionService")
local RunService        = game:GetService("RunService")

local player    = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui", 10)
local remotes   = ReplicatedStorage:WaitForChild("HorrorGame", 10):WaitForChild("Remotes", 10)

local grabStartedRE  = remotes:WaitForChild("GrabStarted", 10)
local grabEndedRE    = remotes:WaitForChild("GrabEnded", 10)
local grabBreakRE    = remotes:WaitForChild("GrabBreakRequest", 10)
local grabProgressRE = remotes:WaitForChild("GrabEscapeProgress", 10)

local escapeGui, panel, xButton, progressFill

local function getGui()
	if escapeGui and escapeGui.Parent then return true end
	escapeGui    = playerGui:FindFirstChild("GrabEscapeGui")
	if not escapeGui then return false end
	panel        = escapeGui:FindFirstChild("BreakFreePanel")
	xButton      = panel and panel:FindFirstChild("XButton")
	local pb     = panel and panel:FindFirstChild("ProgressBg")
	progressFill = pb and pb:FindFirstChild("Fill")
	return (escapeGui and panel and progressFill) ~= nil
end

local isGrabbed        = false
_G.IS_GRABBED = false
local grabThreshold    = 14
local playerGrabTracks = {}
local cachedGrabAnims  = {}
local _savedWalkSpeed  = 16
local _savedJumpPower  = 50
local _savedJumpHeight = 7.2

local BASE_POS = UDim2.new(0.5, 0, 0.88, 0)
local HIDE_POS = UDim2.new(0.5, 0, 0.94, 0)
local tweenIn  = TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local tweenOut = TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.In)

local function showGui()
	if not getGui() then return end
	progressFill.Size = UDim2.new(0, 0, 1, 0)
	panel.Position    = HIDE_POS
	panel.Visible     = true
	escapeGui.Enabled = true
	TweenService:Create(panel, tweenIn, { Position = BASE_POS }):Play()
end

local function hideGui()
	if not getGui() then return end
	TweenService:Create(panel, tweenOut, { Position = HIDE_POS }):Play()
	task.delay(0.22, function()
		if escapeGui then escapeGui.Enabled = false end
		if panel then panel.Position = BASE_POS end
	end)
end

local xConnected = false
local function ensureXConnected()
	if xConnected or not getGui() then return end
	xConnected = true

	xButton.MouseEnter:Connect(function()
		TweenService:Create(xButton, TweenInfo.new(0.12), {BackgroundColor3 = Color3.fromRGB(220, 60, 60)}):Play()
	end)
	xButton.MouseLeave:Connect(function()
		TweenService:Create(xButton, TweenInfo.new(0.12), {BackgroundColor3 = Color3.fromRGB(185, 40, 40)}):Play()
	end)
	xButton.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
		if not isGrabbed then return end
		grabBreakRE:FireServer()
		task.delay(0.09, function()
			TweenService:Create(xButton, TweenInfo.new(0.08), {BackgroundColor3 = Color3.fromRGB(185, 40, 40)}):Play()
		end)
	end)
end

local Keybinds = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Keybinds")) -- Settings > CONTROLS
local inputConn
local function startInputListener()
	if inputConn then inputConn:Disconnect() end
	inputConn = UserInputService.InputBegan:Connect(function(input, gpe)
		if gpe or not isGrabbed then return end
		if Keybinds.is(input, "Interact") then
			grabBreakRE:FireServer()
		end
	end)
end
local function stopInputListener()
	if inputConn then inputConn:Disconnect(); inputConn = nil end
end

grabProgressRE.OnClientEvent:Connect(function(count, threshold)
	grabThreshold = threshold or grabThreshold
	if not getGui() then return end
	local pct = math.clamp(count / grabThreshold, 0, 1)
	TweenService:Create(progressFill, TweenInfo.new(0.1), {
		Size = UDim2.new(pct, 0, 1, 0)
	}):Play()
end)

local function getAnimator()
	local char = player.Character
	local hum  = char and char:FindFirstChildOfClass("Humanoid")
	return hum and hum:FindFirstChildOfClass("Animator")
end

local function loadAndPlay(animId, looped, fadeIn)
	if not animId or animId == "" or animId == "rbxassetid://" or animId == "rbxassetid://0" then return nil end
	local animator = getAnimator()
	if not animator then return nil end
	local anim       = Instance.new("Animation")
	anim.AnimationId = require(game:GetService("ReplicatedStorage").HorrorGame.Modules.LocalAnimations).resolve(animId)
	local track      = animator:LoadAnimation(anim)
	track.Looped     = looped == true
	track.Priority   = Enum.AnimationPriority.Action3
	track:Play(fadeIn or 0.1)
	return track
end

-- EnemyConfig's per-anomaly player clips are empty (rbxassetid://0), so the
-- shared move set fills in: Grabbed Start -> Grabbed Struggle (loop) while
-- held, Grab Escape (shove it off, drop to a knee, stand) on breaking free
local OWN_GRAB = {
	playerGrabStart = "Player/Grabbed Start",
	playerGrabLoop  = "Player/Grabbed Struggle",
	playerGrabEnd   = "Player/Grab Escape",
}
local function grabAnim(key)
	local id = cachedGrabAnims[key]
	if id and id ~= "" and id ~= "rbxassetid://" and id ~= "rbxassetid://0" then return id end
	local ok, LA = pcall(require, game:GetService("ReplicatedStorage").HorrorGame.Modules.LocalAnimations)
	return ok and LA.get(OWN_GRAB[key]) or nil
end

local function stopPlayerGrabAnims(fadeOut)
	for _, t in ipairs(playerGrabTracks) do
		if t and t.IsPlaying then t:Stop(fadeOut or 0.2) end
	end
	playerGrabTracks = {}
end

local GRAB_LOCK = "GrabMovementLock"
local cameraRotConn

local function lockMovement()

	ContextActionService:BindAction(GRAB_LOCK, function() return Enum.ContextActionResult.Sink end, false,
		Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D,
		Enum.KeyCode.Up, Enum.KeyCode.Down, Enum.KeyCode.Left, Enum.KeyCode.Right,
		Enum.KeyCode.Space
	)

	local cam = workspace.CurrentCamera
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum  = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		_savedWalkSpeed  = hum.WalkSpeed
		_savedJumpPower  = hum.JumpPower
		_savedJumpHeight = hum.JumpHeight or 7.2
		hum.AutoRotate   = false
		hum.WalkSpeed    = 0
		hum.JumpPower    = 0
		hum.JumpHeight   = 0
	end

	if root then
		local frozenCF = root.CFrame
		cameraRotConn = RunService.RenderStepped:Connect(function()
			if not isGrabbed then return end
			root.CFrame = CFrame.new(root.Position, frozenCF.LookVector + root.Position)

			local h = root.Parent and root.Parent:FindFirstChildOfClass("Humanoid")
			if h then
				h:Move(Vector3.zero, true)
				h.WalkSpeed = 0
			end
		end)
	end
end

local function unlockMovement()
	ContextActionService:UnbindAction(GRAB_LOCK)
	if cameraRotConn then cameraRotConn:Disconnect(); cameraRotConn = nil end
	local char = player.Character
	local hum  = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.AutoRotate  = true
		hum.WalkSpeed   = _savedWalkSpeed
		hum.JumpPower   = _savedJumpPower
		hum.JumpHeight  = _savedJumpHeight
	end
end

grabStartedRE.OnClientEvent:Connect(function(zombieModel, grabAnims, threshold)
	if isGrabbed then return end
	isGrabbed       = true
	_G.IS_GRABBED = true
	player:SetAttribute("IsGrabbed", true)
	local grabbedChar = player.Character
	if grabbedChar then grabbedChar:SetAttribute("IsGrabbed", true) end
	if _G.CancelWeaponActions then _G.CancelWeaponActions() end
	lockMovement()
	grabThreshold   = threshold or 14
	cachedGrabAnims = grabAnims or {}

	if _G.CancelReload then _G.CancelReload() end
	if _G.HideEquippedWeapon then _G.HideEquippedWeapon() end

	ensureXConnected()
	showGui()
	startInputListener()
	stopPlayerGrabAnims(0)

	local startTrack = loadAndPlay(grabAnim("playerGrabStart"), false, 0.1)
	if startTrack then
		table.insert(playerGrabTracks, startTrack)
		startTrack.Stopped:Connect(function()
			if not isGrabbed then return end
			local loopTrack = loadAndPlay(grabAnim("playerGrabLoop"), true, 0.15)
			if loopTrack then table.insert(playerGrabTracks, loopTrack) end
		end)
	else
		local loopTrack = loadAndPlay(grabAnim("playerGrabLoop"), true, 0.1)
		if loopTrack then table.insert(playerGrabTracks, loopTrack) end
	end
end)

grabEndedRE.OnClientEvent:Connect(function(playerEscaped)
	isGrabbed = false
	_G.IS_GRABBED = false
	player:SetAttribute("IsGrabbed", false)
	local grabbedChar = player.Character
	if grabbedChar then grabbedChar:SetAttribute("IsGrabbed", false) end
	unlockMovement()
	hideGui()
	stopInputListener()
	stopPlayerGrabAnims(0.2)

	if playerEscaped then

		local kickSound = Instance.new("Sound")
		kickSound.SoundId = cachedGrabAnims.escapeKickSound or ""
		kickSound.Volume = 1
		kickSound.Parent = player.Character and player.Character:FindFirstChild("HumanoidRootPart") or player.Character
		if kickSound.Parent and kickSound.SoundId ~= "" then kickSound:Play() end
		game:GetService("Debris"):AddItem(kickSound, 4)
		local endTrack = loadAndPlay(grabAnim("playerGrabEnd"), false, 0.1)
		if endTrack then
			endTrack.Priority = Enum.AnimationPriority.Action4
			table.insert(playerGrabTracks, endTrack)
			-- down on one knee for most of it: stay put until standing again
			-- (held every frame: RECameraController sets WalkSpeed each frame)
			local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if hum then
				local back = hum.WalkSpeed
				local untilT = os.clock() + 0.9
				local kneel
				kneel = RunService.RenderStepped:Connect(function()
					if os.clock() > untilT or isGrabbed or not hum.Parent then
						kneel:Disconnect()
						if hum.Parent and hum.WalkSpeed == 0 and not isGrabbed then hum.WalkSpeed = back end
						return
					end
					hum.WalkSpeed = 0
					hum:Move(Vector3.zero, true)
				end)
			end
			endTrack.Stopped:Connect(function()
				stopPlayerGrabAnims(0.2)

				if _G.ShowEquippedWeapon then _G.ShowEquippedWeapon() end
			end)
		else

			if _G.ShowEquippedWeapon then _G.ShowEquippedWeapon() end
		end
	else

		if _G.ShowEquippedWeapon then _G.ShowEquippedWeapon() end
	end
	cachedGrabAnims = {}
end)

local function onCharacterAdded(char)
	local hum = char:WaitForChild("Humanoid", 10)
	hum.Died:Connect(function()
		if not isGrabbed then return end
		isGrabbed = false
	_G.IS_GRABBED = false
		player:SetAttribute("IsGrabbed", false)
		local grabbedChar = player.Character
		if grabbedChar then grabbedChar:SetAttribute("IsGrabbed", false) end
		hideGui()
		stopInputListener()
		unlockMovement()
		stopPlayerGrabAnims(0)
		if _G.ShowEquippedWeapon then _G.ShowEquippedWeapon() end
		cachedGrabAnims = {}
	end)
end

if player.Character then onCharacterAdded(player.Character) end

-- No interaction prompts while grabbed or downed: [E] is the Break Free key, and
-- mashing it used to loot whatever lay nearby. The gate only re-enables prompts it
-- turned off itself; its state lives on the player because this script restarts
-- on respawn.
do
	local PPS = game:GetService("ProximityPromptService")
	local function blocked()
		local char = player.Character
		return player:GetAttribute("IsGrabbed") == true or player:GetAttribute("Downed") == true
			or (char ~= nil and char:GetAttribute("Downed") == true)
	end
	local function apply()
		if blocked() then
			if PPS.Enabled then
				PPS.Enabled = false
				player:SetAttribute("PromptGate", true)
			end
		elseif player:GetAttribute("PromptGate") == true then
			player:SetAttribute("PromptGate", nil)
			PPS.Enabled = true
		end
	end
	player:GetAttributeChangedSignal("IsGrabbed"):Connect(apply)
	player:GetAttributeChangedSignal("Downed"):Connect(apply)
	local function watch(char) char:GetAttributeChangedSignal("Downed"):Connect(apply); apply() end
	if player.Character then watch(player.Character) end
	player.CharacterAdded:Connect(watch)
end
player.CharacterAdded:Connect(onCharacterAdded)
