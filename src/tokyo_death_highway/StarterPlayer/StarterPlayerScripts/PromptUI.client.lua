-- PromptUI (client)
local Keybinds = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Keybinds")) -- Settings > CONTROLS
--
-- Every ProximityPrompt is drawn with the RE UI kit (MenuKit), so loot, containers,
-- files, allies, vehicles, radios and Kegare bodies all prompt the same way:
--
--    [ E ]  SEARCH          parry-style keycap, the action in Oswald,
--           Supply Crate    the object in Gotham; an amber bar fills the
--                           keycap while you hold.
--
-- Prompts are switched to Custom style here, on this client only (Style doesn't
-- replicate), so server scripts keep creating plain ProximityPrompts.
-- On touch screens the keycap is the button. Replaces CustomProximityScript.

local Players      = game:GetService("Players")
local PPS          = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")
local RS           = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local K = require(RS:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("MenuKit"))
local C = K.C
local KEYCAP_BG, KEYCAP_LINE = Color3.fromRGB(18, 18, 18), Color3.fromRGB(160, 160, 160)

local W, H, KEY = 320, 58, 38

-- Drawn on a ScreenGui and moved to the prompt's spot every frame: BillboardGuis
-- with AlwaysOnTop don't render in this place (post effects), and a normal
-- billboard would sink into the door / crate the prompt sits on.
local RunService = game:GetService("RunService")
local camera = workspace.CurrentCamera
local holder = Instance.new("ScreenGui")
holder.Name = "PromptUI"
holder.ResetOnSpawn = false
holder.IgnoreGuiInset = true
holder.DisplayOrder = 15
holder.Parent = player:WaitForChild("PlayerGui")


-- one prompt at a time (the nearest), like RE: two prompts on the same key used
-- to show together and E went to whichever the engine picked (an ammo box on a
-- body ate the Kegare harvest). AlwaysShow prompts are left alone.
-- prompts on the default interact key (E) follow the player's Interact key (Settings > CONTROLS)
local function followInteract(d)
	if d:GetAttribute("TLN_BaseKey") == nil then d:SetAttribute("TLN_BaseKey", d.KeyboardKeyCode.Name) end
	if d:GetAttribute("TLN_BaseKey") ~= "E" then return end
	local k = Keybinds.key("Interact")
	if k and d.KeyboardKeyCode ~= k then d.KeyboardKeyCode = k end
end
local function makeCustom(d)
	if not d:IsA("ProximityPrompt") then return end
	followInteract(d)
	if d.Style ~= Enum.ProximityPromptStyle.Custom then d.Style = Enum.ProximityPromptStyle.Custom end
	if d.Exclusivity == Enum.ProximityPromptExclusivity.OnePerButton then
		d.Exclusivity = Enum.ProximityPromptExclusivity.OneGlobally
	end
end
for _, d in ipairs(workspace:GetDescendants()) do makeCustom(d) end
workspace.DescendantAdded:Connect(makeCustom)
Keybinds.Changed:Connect(function()
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("ProximityPrompt") then followInteract(d) end
	end
end)

local GAMEPAD = { ButtonX = "X", ButtonY = "Y", ButtonA = "A", ButtonB = "B", ButtonR1 = "RB", ButtonL1 = "LB",
	ButtonR2 = "RT", ButtonL2 = "LT", DPadUp = "UP", DPadDown = "DOWN" }
local KEYS = { LeftShift = "SHIFT", LeftControl = "CTRL", Space = "SPACE", Return = "ENTER", Tab = "TAB" }

local function keyLabel(p, inputType)
	if inputType == Enum.ProximityPromptInputType.Gamepad then
		local n = p.GamepadKeyCode.Name
		return GAMEPAD[n] or (n:gsub("^Button", ""))
	elseif inputType == Enum.ProximityPromptInputType.Touch then
		return "TAP"
	end
	local n = p.KeyboardKeyCode.Name
	return KEYS[n] or Keybinds.labelOf(n)
end

local function tween(o, t, props, style)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function adorneeOf(p)
	local a = p.Parent
	if a and a:IsA("Model") then a = a.PrimaryPart or a:FindFirstChildWhichIsA("BasePart", true) end
	if a and (a:IsA("BasePart") or a:IsA("Attachment")) then return a end
	return nil
end

local shown = {} -- prompt -> ui record

local function build(p, inputType)
	local adornee = adorneeOf(p)
	if not adornee then return nil end
	local ui = { conns = {} }
	local bb = Instance.new("Frame")
	bb.Name = "Prompt"
	bb.BackgroundTransparency = 1
	bb.Size = UDim2.fromOffset(W, H)
	-- the keycap's centre sits on the prompt's anchor
	bb.AnchorPoint = Vector2.new((4 + KEY / 2) / W, 0.5)
	bb.Visible = false
	ui.bb = bb
	ui.adornee = adornee

	local grp = Instance.new("CanvasGroup")
	grp.Size = UDim2.fromScale(1, 1)
	grp.BackgroundTransparency = 1
	grp.GroupTransparency = 1
	grp.Parent = bb
	ui.grp = grp
	local scale = Instance.new("UIScale")
	scale.Scale = 0.92
	scale.Parent = grp
	ui.scale = scale

	-- dark band behind the words, fading out to the right (like the hint line)
	local band = K.frame(grp, { Name = "Band", Position = UDim2.fromOffset(4 + KEY / 2, (H - KEY) / 2), Size = UDim2.new(1, -(4 + KEY / 2), 0, KEY),
		BackgroundColor3 = C.INK, BackgroundTransparency = 0.3 })
	K.new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.55, 0.3),
		NumberSequenceKeypoint.new(1, 1) }), Parent = band })

	-- keycap
	local cap = K.new(inputType == Enum.ProximityPromptInputType.Touch and "TextButton" or "Frame", {
		Name = "Key", Position = UDim2.fromOffset(4, (H - KEY) / 2), Size = UDim2.fromOffset(KEY, KEY),
		BackgroundColor3 = KEYCAP_BG, BackgroundTransparency = 0.15, BorderSizePixel = 0, ZIndex = 3, Parent = grp })
	if cap:IsA("TextButton") then cap.Text = ""; cap.AutoButtonColor = false end
	local capStroke = K.stroke(cap, KEYCAP_LINE, 0, 1)
	local label = keyLabel(p, inputType)
	K.text(cap, label, { font = K.gotham(Enum.FontWeight.Medium), size = #label > 2 and 12 or 17, color = C.BONE,
		x = Enum.TextXAlignment.Center, sz = UDim2.fromScale(1, 1), z = 5 })
	local fill = K.frame(cap, { Name = "Hold", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(0, 0, 0, 4), BackgroundColor3 = C.ACCENT_HI, ZIndex = 4 })
	ui.cap, ui.capStroke, ui.fill = cap, capStroke, fill

	-- words
	local action = K.text(grp, "", { font = K.oswald(Enum.FontWeight.Medium), size = 19, color = C.BONE,
		sz = UDim2.new(1, -(KEY + 18), 0, 22), pos = UDim2.fromOffset(KEY + 14, H / 2 - 20), z = 3 })
	local object = K.text(grp, "", { font = K.gotham(), size = 13, color = C.SOFT,
		sz = UDim2.new(1, -(KEY + 18), 0, 16), pos = UDim2.fromOffset(KEY + 14, H / 2 + 2), z = 3 })
	action.TextTruncate = Enum.TextTruncate.AtEnd
	object.TextTruncate = Enum.TextTruncate.AtEnd
	local function refresh()
		action.Text = string.upper(p.ActionText ~= "" and p.ActionText or "Interact")
		object.Text = p.ObjectText
		object.Visible = p.ObjectText ~= ""
		action.Position = UDim2.fromOffset(KEY + 14, p.ObjectText ~= "" and (H / 2 - 20) or (H / 2 - 11))
	end
	refresh()
	table.insert(ui.conns, p:GetPropertyChangedSignal("ActionText"):Connect(refresh))
	table.insert(ui.conns, p:GetPropertyChangedSignal("ObjectText"):Connect(refresh))

	-- hold progress
	local holdTween
	table.insert(ui.conns, p.PromptButtonHoldBegan:Connect(function(who)
		if who ~= player then return end
		if holdTween then holdTween:Cancel() end
		fill.Size = UDim2.new(0, 0, 0, 3)
		holdTween = tween(fill, math.max(p.HoldDuration, 0.05), { Size = UDim2.new(1, 0, 0, 3) }, Enum.EasingStyle.Linear)
		tween(capStroke, 0.12, { Color = C.BONE })
	end))
	table.insert(ui.conns, p.PromptButtonHoldEnded:Connect(function(who)
		if who ~= player then return end
		if holdTween then holdTween:Cancel() end
		tween(fill, 0.15, { Size = UDim2.new(0, 0, 0, 3) })
		tween(capStroke, 0.2, { Color = KEYCAP_LINE })
	end))
	table.insert(ui.conns, p.Triggered:Connect(function(who)
		if who ~= player then return end
		cap.BackgroundColor3 = C.ACCENT
		capStroke.Color = C.BONE
		scale.Scale = 1.06
		tween(scale, 0.18, { Scale = 1 })
		tween(cap, 0.3, { BackgroundColor3 = KEYCAP_BG })
		tween(capStroke, 0.3, { Color = KEYCAP_LINE })
		fill.Size = UDim2.new(0, 0, 0, 3)
	end))

	-- touch: the keycap is the button
	if cap:IsA("TextButton") then
		cap.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				p:InputHoldBegin()
			end
		end)
		cap.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				p:InputHoldEnd()
			end
		end)
		bb.Active = true
	end

	bb.Parent = holder
	ui.place = function()
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local blocked = _G.MENU_OPEN == true
			or _G.INVENTORY_OPEN == true
			or _G.FIELD_MENU_OPEN == true
			or _G.OVERLAY_OPEN == true
			or player:GetAttribute("IsDead") == true
			or player:GetAttribute("IsGrabbed") == true -- [E] is Break Free then
			or player:GetAttribute("Downed") == true
			or (hum ~= nil and hum.Health <= 0)
		if blocked then
			bb.Visible = false
			return
		end
		local pos = adornee:IsA("Attachment") and adornee.WorldPosition or adornee.Position
		local v, onScreen = camera:WorldToViewportPoint(pos)
		bb.Visible = onScreen and v.Z > 0
		if bb.Visible then
			local vp = camera.ViewportSize
			local x = math.clamp(v.X, 28, math.max(28, vp.X - W + 24))
			-- stay above the bottom HUD band (spell bar, ammo ring)
			local y = math.clamp(v.Y, 36, math.max(36, vp.Y - 175))
			bb.Position = UDim2.fromOffset(x, y)
		end
	end
	ui.place()
	tween(grp, 0.16, { GroupTransparency = 0 })
	tween(scale, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
	return ui
end

local function close(p)
	local ui = shown[p]
	if not ui then return end
	shown[p] = nil
	for _, c in ipairs(ui.conns) do c:Disconnect() end
	tween(ui.grp, 0.12, { GroupTransparency = 1 })
	tween(ui.scale, 0.12, { Scale = 0.94 })
	task.delay(0.14, function() ui.bb:Destroy() end)
end

PPS.PromptShown:Connect(function(p, inputType)
	if p.Style ~= Enum.ProximityPromptStyle.Custom then p.Style = Enum.ProximityPromptStyle.Custom end
	close(p)
	local ui = build(p, inputType)
	if not ui then return end
	shown[p] = ui
	p.PromptHidden:Once(function() close(p) end)
end)

player.CharacterRemoving:Connect(function()
	for p in pairs(shown) do close(p) end
end)

RunService:BindToRenderStep("PromptUI", Enum.RenderPriority.Camera.Value + 5, function()
	for _, ui in pairs(shown) do
		if ui.place then ui.place() end
	end
end)
