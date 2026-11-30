-- MenuKit (client)
--
-- Small UI toolkit shared by the RE-style overlays (WardFiles reader,
-- ItemInspect, SafeDial, WalletShop): the palette and fonts the FieldMenu
-- uses, instance helpers, a 1920x1080 design canvas that scales to any
-- screen, and "focus" - while any overlay is open the mouse is free and
-- weapons, the camera and movement are blocked, exactly like the inventory.

local Players              = game:GetService("Players")
local RunService           = game:GetService("RunService")
local UIS                  = game:GetService("UserInputService")
local TweenService         = game:GetService("TweenService")
local SoundService         = game:GetService("SoundService")
local Lighting             = game:GetService("Lighting")
local ContextActionService = game:GetService("ContextActionService")

local player = Players.LocalPlayer
local MenuKit = {}

MenuKit.C = {
	BONE   = Color3.fromRGB(232, 224, 210),
	SOFT   = Color3.fromRGB(180, 176, 168),
	DIM    = Color3.fromRGB(116, 118, 122),
	FAINT  = Color3.fromRGB(62, 64, 68),
	LINE   = Color3.fromRGB(150, 154, 158),
	INK    = Color3.fromRGB(7, 8, 10),
	PANEL  = Color3.fromRGB(13, 14, 16),
	AMBER  = Color3.fromRGB(255, 196, 70),
	RED    = Color3.fromRGB(226, 64, 52),
	GREEN  = Color3.fromRGB(120, 200, 140),
	CYAN   = Color3.fromRGB(110, 190, 220),
	PAPER  = Color3.fromRGB(226, 220, 206),
	PENINK = Color3.fromRGB(40, 38, 36),
}
MenuKit.SND = {
	hover = "rbxassetid://119354387183704",
	click = "rbxassetid://135724757332905",
	craft = "rbxassetid://131598496122789",
}

local function family(name) return "rbxasset://fonts/families/" .. name .. ".json" end
function MenuKit.font(name, weight) return Font.new(family(name), weight or Enum.FontWeight.Regular) end
function MenuKit.oswald(w) return Font.new(family("Oswald"), w or Enum.FontWeight.Medium) end
function MenuKit.gotham(w) return Font.new(family("GothamSSm"), w or Enum.FontWeight.Regular) end

function MenuKit.new(class, props)
	local o = Instance.new(class)
	local parent = props.Parent
	props.Parent = nil
	for k, v in pairs(props) do o[k] = v end
	if parent then o.Parent = parent end
	return o
end

function MenuKit.frame(parent, props)
	props.Parent = parent
	if props.BorderSizePixel == nil then props.BorderSizePixel = 0 end
	return MenuKit.new("Frame", props)
end

-- text(parent, "label", { font, size, color, x, y, sz, pos, anchor, transp, rich, wrap, z, name })
function MenuKit.text(parent, t, p)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = t or ""
	l.FontFace = p.font or MenuKit.gotham()
	l.TextSize = p.size or 16
	l.TextColor3 = p.color or MenuKit.C.BONE
	l.TextXAlignment = p.x or Enum.TextXAlignment.Left
	l.TextYAlignment = p.y or Enum.TextYAlignment.Center
	l.Size = p.sz or UDim2.fromOffset(300, 24)
	l.Position = p.pos or UDim2.new()
	l.AnchorPoint = p.anchor or Vector2.zero
	l.TextTransparency = p.transp or 0
	l.RichText = p.rich == true
	l.TextWrapped = p.wrap == true
	l.ZIndex = p.z or 1
	if p.name then l.Name = p.name end
	l.Parent = parent
	return l
end

function MenuKit.button(parent, t, p)
	return MenuKit.new("TextButton", { Text = t, FontFace = p.font or MenuKit.gotham(Enum.FontWeight.Bold), TextSize = p.size or 18,
		TextColor3 = p.color or MenuKit.C.BONE, BackgroundColor3 = p.bg or MenuKit.C.PANEL, BackgroundTransparency = p.bgT or 0,
		AutoButtonColor = false, BorderSizePixel = 0, Size = p.sz, Position = p.pos or UDim2.new(),
		AnchorPoint = p.anchor or Vector2.zero, ZIndex = p.z or 1, Name = p.name or (t ~= "" and t or "Button"), Parent = parent })
end

function MenuKit.stroke(parent, color, transp, thick)
	return MenuKit.new("UIStroke", { Color = color or MenuKit.C.LINE, Transparency = transp or 0, Thickness = thick or 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = parent })
end

function MenuKit.corner(parent, r)
	return MenuKit.new("UICorner", { CornerRadius = r or UDim.new(1, 0), Parent = parent })
end

function MenuKit.tween(o, t, props, style, dir)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

function MenuKit.sound(id, vol, speed)
	if not id then return end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = vol or 0.3
	s.PlaybackSpeed = speed or 1
	s.Parent = SoundService
	s:Play()
	s.Ended:Once(function() s:Destroy() end)
	task.delay(4, function() if s.Parent then s:Destroy() end end)
	return s
end

-- item icons: "text:LABEL" badges, image assets, or a thumbnail fallback for decals
function MenuKit.setIcon(img, raw)
	raw = raw and tostring(raw) or ""
	local badge = img:FindFirstChild("IconText")
	if raw:sub(1, 5) == "text:" then
		img.Image = ""
		if not badge then
			badge = MenuKit.text(img, "", { font = MenuKit.oswald(Enum.FontWeight.Bold), sz = UDim2.fromScale(0.9, 0.42),
				pos = UDim2.fromScale(0.5, 0.5), anchor = Vector2.new(0.5, 0.5), x = Enum.TextXAlignment.Center, z = img.ZIndex + 1 })
			badge.Name = "IconText"
			badge.TextScaled = true
		end
		badge.Text = raw:sub(6)
		badge.Visible = true
		return
	end
	if badge then badge.Visible = false end
	if raw:sub(1, 11) == "rbxthumb://" then img.Image = raw return end
	local id = raw:match("(%d+)")
	if not id then img.Image = "" return end
	local direct = "rbxassetid://" .. id
	img.Image = direct
	task.delay(0.4, function()
		if img.Parent and img.Image == direct and not img.IsLoaded then
			img.Image = "rbxthumb://type=Asset&id=" .. id .. "&w=150&h=150"
		end
	end)
end

-- ScreenGui + a 1920x1080 root that scales to fit the screen
function MenuKit.screen(name, order)
	local gui = MenuKit.new("ScreenGui", { Name = name, ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = order,
		Enabled = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = player:WaitForChild("PlayerGui") })
	local root = MenuKit.frame(gui, { Name = "Root", Size = UDim2.fromOffset(1920, 1080), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, ZIndex = 2 })
	local scale = MenuKit.new("UIScale", { Parent = root })
	local camera = workspace.CurrentCamera
	local function rescale()
		local v = camera.ViewportSize
		scale.Scale = math.min(v.X / 1920, v.Y / 1080)
	end
	rescale()
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	return gui, root, scale
end

---------------------------------------------------------------------------
-- Focus: free mouse, block movement / weapons / camera while overlays are up
---------------------------------------------------------------------------
local SINK_KEYS = { Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D, Enum.KeyCode.Space,
	Enum.KeyCode.Up, Enum.KeyCode.Down, Enum.KeyCode.Left, Enum.KeyCode.Right, Enum.KeyCode.Q, Enum.KeyCode.E,
	Enum.KeyCode.R, Enum.KeyCode.F, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.LeftShift }
-- the same actions on whatever keys the player bound them to (Keybinds)
local SINK_ACTIONS = { "Heal", "Interact", "Reload", "Parry", "Melee", "Crouch", "Sprint" }
local function sinkKeys()
	local list, seen = {}, {}
	for _, k in ipairs(SINK_KEYS) do seen[k] = true; table.insert(list, k) end
	local ok, Keybinds = pcall(require, script.Parent:FindFirstChild("Keybinds"))
	if ok and Keybinds then
		for _, id in ipairs(SINK_ACTIONS) do
			for _, k in ipairs(Keybinds.keys(id)) do
				if not seen[k] then seen[k] = true; table.insert(list, k) end
			end
		end
	end
	return list
end
local holders = {}
local focusConn = nil

-- movement is bound to PlayerActions, which a KeyCode sink doesn't stop; the
-- ControlModule's own switch does
local controls = nil
local function getControls()
	if controls then return controls end
	local ok, pm = pcall(function()
		return require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 5))
	end)
	if ok and pm then controls = pm:GetControls() end
	return controls
end
function MenuKit.setMovement(on)
	local c = getControls()
	if not c then return end
	pcall(function() if on then c:Enable() else c:Disable() end end)
end

local function anyHolder() return next(holders) ~= nil end

function MenuKit.pushFocus(id)
	local first = not anyHolder()
	holders[id] = true
	if not first then return end
	_G.OVERLAY_OPEN = true
	_G.INVENTORY_OPEN = true -- the flag weapons, melee and the camera already respect
	ContextActionService:BindActionAtPriority("MenuKitSink", function() return Enum.ContextActionResult.Sink end,
		false, Enum.ContextActionPriority.High.Value + 200, table.unpack(sinkKeys()))
	MenuKit.setMovement(false)
	local lastLock = 0
	focusConn = RunService.RenderStepped:Connect(function()
		UIS.MouseBehavior = Enum.MouseBehavior.Default
		UIS.MouseIconEnabled = true
		-- the ControlModule switches itself back on when the input type changes
		if os.clock() - lastLock > 0.1 then
			lastLock = os.clock()
			local c = controls
			if c and c.activeController and c.activeController.enabled then MenuKit.setMovement(false) end
		end
	end)
end

function MenuKit.popFocus(id)
	if not holders[id] then return end
	holders[id] = nil
	-- menus underneath ignore the key press that closed this overlay
	_G.OVERLAY_CLOSED_AT = os.clock()
	if anyHolder() then return end
	_G.OVERLAY_OPEN = false
	ContextActionService:UnbindAction("MenuKitSink")
	if not _G.FIELD_MENU_OPEN then MenuKit.setMovement(true) end
	if focusConn then focusConn:Disconnect(); focusConn = nil end
	local invOpen = _G.IsInventoryOpen and _G.IsInventoryOpen() or false
	local fieldOpen = _G.FIELD_MENU_OPEN == true
	_G.INVENTORY_OPEN = invOpen or fieldOpen
	if not invOpen and not fieldOpen then
		if _G.ApplyMouseMode then pcall(_G.ApplyMouseMode) else UIS.MouseBehavior = Enum.MouseBehavior.LockCenter end
	end
end

function MenuKit.hasFocus() return anyHolder() end

-- one blur shared by all overlays
local blur = Lighting:FindFirstChild("OverlayBlur") or MenuKit.new("BlurEffect", { Name = "OverlayBlur", Size = 0, Enabled = false, Parent = Lighting })
local blurUsers = {}
function MenuKit.blur(id, on)
	blurUsers[id] = on or nil
	if next(blurUsers) ~= nil then
		blur.Enabled = true
		MenuKit.tween(blur, 0.25, { Size = 14 })
	else
		MenuKit.tween(blur, 0.15, { Size = 0 }).Completed:Connect(function()
			if next(blurUsers) == nil then blur.Enabled = false end
		end)
	end
end

-- true while the player can open a world overlay (alive, no title menu up)
function MenuKit.canOpen()
	if _G.MENU_OPEN or player:GetAttribute("IsDead") == true then return false end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.Health > 0
end

return MenuKit
