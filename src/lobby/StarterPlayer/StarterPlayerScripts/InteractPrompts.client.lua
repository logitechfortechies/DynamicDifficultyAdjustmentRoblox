-- InteractPrompts (client): every ProximityPrompt drawn in the Resident Evil style of Alex's
-- UI kit (KeyCapUI, the parry [F] / [E] look): the key cap sits on the object, the object
-- name (dim) and the action (bright, caps) beside it. A hold prompt gets the parry ring
-- closing onto the cap; when it fires, the cap flashes gold like a good parry.
-- Replaces Roblox's default prompt and the old CustomProximity template.

local Players = game:GetService("Players")
local PPS = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local RS = game:GetService("ReplicatedStorage")
local KeyCapUI = require(RS:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("KeyCapUI"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local CAP, RING0 = 30, 68

-- drawn in screen space, projected onto the object every frame: AlwaysOnTop BillboardGuis
-- don't render in this game, and a plain billboard gets hidden inside the object it marks
local layer = Instance.new("ScreenGui")
layer.Name = "InteractPrompts"
layer.ResetOnSpawn = false
layer.IgnoreGuiInset = true
layer.DisplayOrder = 6
layer.Parent = playerGui

-- every prompt uses this UI (local change only; the server's prompts are untouched)
local function claim(d)
	if d:IsA("ProximityPrompt") then d.Style = Enum.ProximityPromptStyle.Custom end
end
for _, d in ipairs(workspace:GetDescendants()) do claim(d) end
workspace.DescendantAdded:Connect(claim)

local function adorneeFor(p)
	local par = p.Parent
	if not par then return nil end
	if par:IsA("BasePart") or par:IsA("Attachment") then return par end
	if par:IsA("Model") then return par.PrimaryPart or par:FindFirstChildWhichIsA("BasePart", true) end
	return par:FindFirstAncestorWhichIsA("BasePart")
end

local function keyFor(p)
	local t = UIS:GetLastInputType()
	if t == Enum.UserInputType.Touch then return "TAP" end
	if t.Name:find("Gamepad") then return p.GamepadKeyCode end
	return p.KeyboardKeyCode
end

local open = {} -- prompt -> ui

local function build(p)
	local ad = adorneeFor(p)
	if not ad then return nil end
	local bb = Instance.new("Frame")
	bb.Name = "InteractPrompt"
	bb.AnchorPoint = Vector2.new(0.5, 0.5)
	bb.Size = UDim2.fromOffset(320, 90)
	bb.BackgroundTransparency = 1
	bb.Visible = false
	local root = Instance.new("Frame")
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.Position = UDim2.fromOffset(p.UIOffset.X, p.UIOffset.Y)
	root.Parent = bb
	local pop = Instance.new("UIScale"); pop.Scale = 0.85; pop.Parent = root
	-- the cap, centred on the object
	local holder = Instance.new("Frame")
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromOffset(CAP, CAP)
	holder.BackgroundTransparency = 1
	holder.Parent = root
	local ring, ringStroke = KeyCapUI.ring(holder, RING0)
	ringStroke.Transparency = 1
	local glow = Instance.new("Frame")
	glow.AnchorPoint = Vector2.new(0.5, 0.5); glow.Position = UDim2.fromScale(0.5, 0.5)
	glow.Size = UDim2.fromOffset(8, 8); glow.BackgroundColor3 = Color3.new(1, 1, 1); glow.BackgroundTransparency = 1
	local gc = Instance.new("UICorner"); gc.CornerRadius = UDim.new(1, 0); gc.Parent = glow
	glow.Parent = holder
	local cap = KeyCapUI.make(holder, keyFor(p), CAP, { button = true })
	cap.AnchorPoint = Vector2.new(0.5, 0.5)
	cap.Position = UDim2.fromScale(0.5, 0.5)
	-- text to the right, on a soft dark fade
	local capW = cap.Size.X.Offset
	local txt = Instance.new("Frame")
	txt.AnchorPoint = Vector2.new(0, 0.5)
	txt.Position = UDim2.new(0.5, capW / 2 + 8, 0.5, 0)
	txt.Size = UDim2.fromOffset(150, 38)
	txt.BackgroundColor3 = Color3.new(0, 0, 0)
	txt.BackgroundTransparency = 0.45
	txt.BorderSizePixel = 0
	local grad = Instance.new("UIGradient")
	grad.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.7, 0.35), NumberSequenceKeypoint.new(1, 1) })
	grad.Parent = txt
	local pad = Instance.new("UIPadding"); pad.PaddingLeft = UDim.new(0, 8); pad.Parent = txt
	txt.Parent = root
	local hasObj = p.ObjectText ~= ""
	local obj = Instance.new("TextLabel")
	obj.BackgroundTransparency = 1
	obj.Size = UDim2.new(1, 0, 0, 14)
	obj.Position = UDim2.fromOffset(0, 3)
	obj.Text = p.ObjectText:upper()
	obj.FontFace = KeyCapUI.FONT
	obj.TextSize = 11
	obj.TextColor3 = KeyCapUI.DIM
	obj.TextXAlignment = Enum.TextXAlignment.Left
	obj.Visible = hasObj
	obj.Parent = txt
	local act = Instance.new("TextLabel")
	act.BackgroundTransparency = 1
	act.Size = UDim2.new(1, 0, 0, 18)
	act.Position = hasObj and UDim2.fromOffset(0, 17) or UDim2.fromOffset(0, 10)
	act.Text = (p.ActionText ~= "" and p.ActionText or "Interact"):upper()
	act.FontFace = KeyCapUI.FONT_BOLD
	act.TextSize = 15
	act.TextColor3 = KeyCapUI.TEXT
	act.TextXAlignment = Enum.TextXAlignment.Left
	act.Parent = txt
	if p.HoldDuration > 0 then
		local hold = Instance.new("TextLabel")
		hold.BackgroundTransparency = 1
		hold.AnchorPoint = Vector2.new(0.5, 0)
		hold.Position = UDim2.new(0.5, 0, 0.5, CAP / 2 + 4)
		hold.Size = UDim2.fromOffset(60, 12)
		hold.Text = "HOLD"
		hold.FontFace = KeyCapUI.FONT
		hold.TextSize = 9
		hold.TextColor3 = KeyCapUI.DIM
		hold.Parent = root
	end
	bb.Parent = layer
	-- touch: the cap is the button
	cap.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then p:InputHoldBegin() end
	end)
	cap.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then p:InputHoldEnd() end
	end)
	TweenService:Create(pop, TweenInfo.new(0.14, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	return { bb = bb, ad = ad, root = root, pop = pop, ring = ring, ringStroke = ringStroke, cap = cap, glow = glow, act = act, obj = obj }
end

local function close(p)
	local ui = open[p]
	if not ui then return end
	open[p] = nil
	local tw = TweenService:Create(ui.pop, TweenInfo.new(0.1), { Scale = 0.6 })
	tw:Play()
	tw.Completed:Connect(function() ui.bb:Destroy() end)
end

PPS.PromptShown:Connect(function(p)
	if p.Style ~= Enum.ProximityPromptStyle.Custom or open[p] then return end
	local ui = build(p)
	if not ui then return end
	open[p] = ui
	-- live text (some prompts change their action while shown)
	local c1 = p:GetPropertyChangedSignal("ActionText"):Connect(function() ui.act.Text = (p.ActionText ~= "" and p.ActionText or "Interact"):upper() end)
	local c2 = p:GetPropertyChangedSignal("ObjectText"):Connect(function() ui.obj.Text = p.ObjectText:upper() end)
	local hidden
	hidden = p.PromptHidden:Connect(function()
		hidden:Disconnect(); c1:Disconnect(); c2:Disconnect()
		close(p)
	end)
end)

PPS.PromptButtonHoldBegan:Connect(function(p)
	local ui = open[p]
	if not ui or p.HoldDuration <= 0 then return end
	ui.ring.Size = UDim2.fromOffset(RING0, RING0)
	ui.ringStroke.Color = KeyCapUI.RING
	ui.ringStroke.Transparency = 0
	ui.holdTween = TweenService:Create(ui.ring, TweenInfo.new(p.HoldDuration, Enum.EasingStyle.Linear), { Size = UDim2.fromOffset(CAP, CAP) })
	ui.holdTween:Play()
end)

PPS.PromptButtonHoldEnded:Connect(function(p)
	local ui = open[p]
	if not ui or not ui.holdTween then return end
	ui.holdTween:Cancel()
	ui.holdTween = nil
	TweenService:Create(ui.ring, TweenInfo.new(0.15), { Size = UDim2.fromOffset(RING0, RING0) }):Play()
	TweenService:Create(ui.ringStroke, TweenInfo.new(0.15), { Transparency = 1 }):Play()
end)

PPS.PromptTriggered:Connect(function(p)
	local ui = open[p]
	if not ui then return end
	if ui.holdTween then ui.holdTween:Cancel(); ui.holdTween = nil end
	-- the parry "good" flash
	local outline = ui.cap:FindFirstChild("Outline")
	if outline then outline.Color = KeyCapUI.GOLD end
	ui.ringStroke.Color = KeyCapUI.GOLD
	ui.ringStroke.Transparency = 0
	ui.ring.Size = UDim2.fromOffset(CAP, CAP)
	TweenService:Create(ui.ring, TweenInfo.new(0.25, Enum.EasingStyle.Quint), { Size = UDim2.fromOffset(CAP + 26, CAP + 26) }):Play()
	TweenService:Create(ui.ringStroke, TweenInfo.new(0.25), { Transparency = 1 }):Play()
	ui.glow.Size = UDim2.fromOffset(8, 8); ui.glow.BackgroundTransparency = 0.2
	TweenService:Create(ui.glow, TweenInfo.new(0.22, Enum.EasingStyle.Quint), { Size = UDim2.fromOffset(44, 44), BackgroundTransparency = 1 }):Play()
	task.delay(0.35, function()
		if outline and outline.Parent then outline.Color = KeyCapUI.CAP_STROKE end
	end)
end)

-- follow each prompt's object on screen
game:GetService("RunService").RenderStepped:Connect(function()
	local cam = workspace.CurrentCamera
	for _, ui in pairs(open) do
		local ad = ui.ad
		local pos = ad and ad.Parent and (ad:IsA("Attachment") and ad.WorldPosition or ad.Position)
		if pos then
			local v, on = cam:WorldToViewportPoint(pos + Vector3.new(0, 0.4, 0))
			ui.bb.Visible = on and v.Z > 0
			ui.bb.Position = UDim2.fromOffset(v.X, v.Y)
		else
			ui.bb.Visible = false
		end
	end
end)

-- key label follows the device in use (keyboard / gamepad / touch)
UIS.LastInputTypeChanged:Connect(function()
	for p, ui in pairs(open) do
		local k = ui.cap:FindFirstChild("Key")
		if k then k.Text = KeyCapUI.label(keyFor(p)) end
	end
end)
