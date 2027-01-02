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
	-- One style everywhere (Dec 22 2026), after the title screen and Resident Evil's menus:
	--   ACCENT (blood red)  the thing to press, the thing that is selected, danger
	--   AMBER (aged brass)  what you earn: yen, XP, progress. (It was tactical yellow; the name
	--                       stays so every screen that uses it follows.)
	--   BONE / SOFT / DIM   everything else
	AMBER  = Color3.fromRGB(206, 174, 116),
	RED    = Color3.fromRGB(214, 58, 48),
	GREEN  = Color3.fromRGB(132, 182, 138),
	CYAN   = Color3.fromRGB(138, 176, 194),
	ACCENT      = Color3.fromRGB(192, 44, 40),
	ACCENT_DEEP = Color3.fromRGB(128, 24, 24),
	ACCENT_HI   = Color3.fromRGB(196, 46, 40),
	BTN         = Color3.fromRGB(44, 46, 50),
	ROW_ON      = Color3.fromRGB(40, 41, 45),
	BAD         = Color3.fromRGB(158, 84, 76),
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
-- (Jan 1 2027) the letters of every screen in all three places are set here. HEAD = headings and numbers, TEXT = everything you read, the typewriter = notes and the title screen
MenuKit.HEAD, MenuKit.TEXT = "rbxasset://fonts/families/Oswald.json", "rbxasset://fonts/families/RobotoCondensed.json" -- (Jan 2 2027, Alex: the first ones were better)
function MenuKit.oswald(w) return Font.new(MenuKit.HEAD, w or Enum.FontWeight.Medium) end
function MenuKit.gotham(w) return Font.new(MenuKit.TEXT, w or Enum.FontWeight.Regular) end
function MenuKit.typewriter() return Font.new(family("SpecialElite"), Enum.FontWeight.Regular) end

-- thin spaces between letters: the tracked caps of the title screen (Roblox has no letter spacing)
function MenuKit.track(s)
	local out = {}
	for _, cp in utf8.codes(s) do table.insert(out, utf8.char(cp)) end
	return table.concat(out, "\u{2009}")
end

-- nothing in the kit is drawn smaller than this on the 1920x1080 canvas
MenuKit.MIN_TEXT = 16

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
	l.TextSize = math.max(p.size or 16, p.tiny and 1 or MenuKit.MIN_TEXT)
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
-- Screen parts: every full-screen menu is put together from these, so a player who has learned
-- one screen has learned them all.
--   MenuKit.title(root, "VENDING MACHINE", "typed caption")      top left, red rule
--   MenuKit.primary(parent, "BUY", { key = "Enter", ... })       the one red button
--   MenuKit.styleButton(btn, primary) / MenuKit.setEnabled(btn, on)   the same look on a TextButton
--   MenuKit.row(btn, stroke, on)                                 a selected list row
--   MenuKit.footer(root, hints, onBack)                          key caps, [TAB] BACK on the left
---------------------------------------------------------------------------
function MenuKit.title(root, title, caption, o)
	o = o or {}
	local C = MenuKit.C
	local x, y = o.x or 150, o.y or 62
	local t = MenuKit.text(root, MenuKit.track(title:upper()), { font = MenuKit.oswald(Enum.FontWeight.Bold), size = o.size or 44,
		sz = UDim2.fromOffset(1100, 54), pos = UDim2.fromOffset(x, y), z = 5, name = "Title" })
	MenuKit.frame(root, { Name = "TitleRule", Size = UDim2.fromOffset(56, 3), Position = UDim2.fromOffset(x + 2, y + 68), BackgroundColor3 = C.ACCENT, ZIndex = 5 })
	local c = MenuKit.text(root, caption or "", { font = MenuKit.typewriter(), size = 18, color = C.SOFT,
		sz = UDim2.fromOffset(o.capW or 720, 24), pos = UDim2.fromOffset(x + 72, y + 58), z = 5, name = "Caption" })
	return t, c
end

function MenuKit.setEnabled(b, on)
	local C = MenuKit.C
	local primary = b:GetAttribute("Primary") == true
	if b:GetAttribute("Off") == (not on) then return end
	b:SetAttribute("Off", not on)
	b.TextColor3 = on and C.BONE or C.DIM
	b.BackgroundColor3 = primary and (on and C.ACCENT_DEEP or Color3.fromRGB(34, 34, 37)) or C.BTN
	b.BackgroundTransparency = primary and 0 or (on and 0.35 or 0.7)
	local l = b:FindFirstChild("Label")
	if l then l.TextColor3 = on and C.BONE or C.DIM end
	local s = b:FindFirstChildOfClass("UIStroke")
	if s then s.Transparency = on and 0.6 or 0.88 end
end

function MenuKit.styleButton(b, primary)
	local C = MenuKit.C
	b:SetAttribute("Primary", primary == true)
	b.AutoButtonColor = false
	b.BorderSizePixel = 0
	b.BackgroundColor3 = primary and C.ACCENT_DEEP or C.BTN
	b.BackgroundTransparency = primary and 0 or 0.35
	b.TextColor3 = C.BONE
	local s = b:FindFirstChildOfClass("UIStroke") or MenuKit.stroke(b, C.BONE, 0.6)
	s.Color = primary and C.ACCENT_HI or C.BONE
	s.Transparency = 0.6
	b.MouseEnter:Connect(function()
		if b:GetAttribute("Off") then return end
		MenuKit.sound(MenuKit.SND.hover, 0.12)
		MenuKit.tween(b, 0.1, primary and { BackgroundColor3 = C.ACCENT_HI } or { BackgroundTransparency = 0.05 })
		MenuKit.tween(s, 0.1, { Transparency = 0.15 })
	end)
	b.MouseLeave:Connect(function()
		local off = b:GetAttribute("Off")
		MenuKit.tween(b, 0.18, primary and { BackgroundColor3 = off and Color3.fromRGB(34, 34, 37) or C.ACCENT_DEEP } or { BackgroundTransparency = off and 0.7 or 0.35 })
		MenuKit.tween(s, 0.18, { Transparency = off and 0.88 or 0.6 })
	end)
	return b, s
end

-- the one thing to press on a screen. o: key (key cap on the right), size, sz, pos, anchor, z, name, plain
function MenuKit.primary(parent, label, o)
	local KeyCapUI = require(script.Parent:WaitForChild("KeyCapUI"))
	local z = o.z or 5
	local b = MenuKit.new("TextButton", { Name = o.name or label, Text = "", Size = o.sz or UDim2.fromOffset(420, 72), Position = o.pos or UDim2.new(),
		AnchorPoint = o.anchor or Vector2.zero, ZIndex = z, Parent = parent })
	MenuKit.styleButton(b, not o.plain)
	local l = MenuKit.text(b, MenuKit.track(label:upper()), { font = MenuKit.oswald(Enum.FontWeight.Bold), size = o.size or 28,
		x = Enum.TextXAlignment.Center, sz = UDim2.fromScale(1, 1), z = z + 1, name = "Label" })
	local cap = nil
	if o.key then
		local h = math.floor((o.sz and o.sz.Y.Offset or 72) * 0.46)
		cap = KeyCapUI.make(b, o.key, h)
		cap.AnchorPoint = Vector2.new(1, 0.5)
		cap.Position = UDim2.new(1, -16, 0.5, 0)
		cap.ZIndex = z + 1
		l.Size = UDim2.new(1, -(cap.Size.X.Offset + 26), 1, 0) -- keep clear of the key cap
		for _, d in ipairs(cap:GetDescendants()) do if d:IsA("GuiObject") then d.ZIndex = z + 2 end end
	end
	return b, l, cap
end
function MenuKit.setLabel(b, t)
	local l = b:FindFirstChild("Label")
	if l then l.Text = MenuKit.track(t:upper()) else b.Text = t end
end

-- a list row: lit with a red edge when selected
function MenuKit.row(b, stroke, on)
	local C = MenuKit.C
	b.BackgroundColor3 = on and C.ROW_ON or C.PANEL
	b.BackgroundTransparency = on and 0 or 0.35
	if stroke then
		stroke.Color = C.BONE
		stroke.Transparency = on and 0.55 or 0.9
	end
	local e = b:FindFirstChild("Edge")
	if on and not e then
		e = MenuKit.frame(b, { Name = "Edge", Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = C.ACCENT, ZIndex = b.ZIndex + 1 })
	end
	if e then e.Visible = on end
end

-- hints = { { "Enter", "Buy", fn }, ... }; a hint with fn can be clicked. Returns set(hints).
function MenuKit.footer(root, hints, onBack, backLabel)
	local KeyCapUI = require(script.Parent:WaitForChild("KeyCapUI"))
	local C = MenuKit.C
	local bar = MenuKit.frame(root, { Name = "Footer", Position = UDim2.fromOffset(150, 984), Size = UDim2.fromOffset(1620, 60), BackgroundTransparency = 1, ZIndex = 6 })
	MenuKit.frame(bar, { Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = C.LINE, BackgroundTransparency = 0.8, ZIndex = 6 })
	local function group(name, align)
		local g = MenuKit.frame(bar, { Name = name, Position = UDim2.fromOffset(0, 14), Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1, ZIndex = 6 })
		MenuKit.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = align, VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 30), SortOrder = Enum.SortOrder.LayoutOrder, Parent = g })
		return g
	end
	local leftG, rightG = group("Back", Enum.HorizontalAlignment.Left), group("Hints", Enum.HorizontalAlignment.Right)
	local function add(g, i, h)
		local row = KeyCapUI.hint(g, h[1], h[2], 30)
		row.LayoutOrder = i
		for _, d in ipairs(row:GetDescendants()) do
			if d:IsA("GuiObject") then d.ZIndex = 7 end
			if d:IsA("TextLabel") and d.Name == "Action" then d.TextColor3 = C.SOFT; d.TextStrokeTransparency = 1 end
		end
		if h[3] then
			-- the row lays its children out, so the hit area sits on the cap itself and on the label
			for _, d in ipairs(row:GetChildren()) do
				if d:IsA("GuiObject") then
					local hit = MenuKit.new("TextButton", { Name = "Hit", Text = "", BackgroundTransparency = 1, Size = UDim2.new(1, 8, 1, 12), Position = UDim2.fromOffset(-4, -6), ZIndex = 9, Parent = d })
					hit.Activated:Connect(h[3])
					hit.MouseEnter:Connect(function() local a = row:FindFirstChild("Action") if a then a.TextColor3 = C.BONE end end)
					hit.MouseLeave:Connect(function() local a = row:FindFirstChild("Action") if a then a.TextColor3 = C.SOFT end end)
				end
			end
		end
	end
	local function set(list)
		for _, c in ipairs(rightG:GetChildren()) do if c:IsA("GuiObject") then c:Destroy() end end
		for i, h in ipairs(list or {}) do add(rightG, i, h) end
	end
	if onBack then add(leftG, 1, { "Tab", backLabel or "Back", onBack }) end
	set(hints)
	return set, bar
end
-- the keys that leave any screen
function MenuKit.isBack(k)
	return k == Enum.KeyCode.Tab or k == Enum.KeyCode.Backspace or k == Enum.KeyCode.Escape or k == Enum.KeyCode.ButtonB
end

---------------------------------------------------------------------------
-- Focus: free mouse, block movement / weapons / camera while overlays are up
---------------------------------------------------------------------------
local SINK_KEYS = { Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D, Enum.KeyCode.Space,
	Enum.KeyCode.Up, Enum.KeyCode.Down, Enum.KeyCode.Left, Enum.KeyCode.Right, Enum.KeyCode.Q, Enum.KeyCode.E,
	Enum.KeyCode.R, Enum.KeyCode.F, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.LeftShift }
-- the same actions on whatever keys the player bound them to (Keybinds)
local SINK_ACTIONS = { "Heal", "Interact", "Reload", "Parry", "Melee", "Crouch", "Prone", "Sprint" }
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
	-- Roblox keeps it in PlayerScripts, or (newer engine) under StarterPlayer. Never wait for it: a menu
	-- that waits here never finishes opening or closing.
	local ps = player:FindFirstChild("PlayerScripts")
	local m = ps and ps:FindFirstChild("PlayerModule") or game:GetService("StarterPlayer"):FindFirstChild("PlayerModule")
	local ok, pm = false, nil
	if m then ok, pm = pcall(require, m) end
	if ok and type(pm) == "table" and pm.GetControls then controls = pm:GetControls() end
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

-- (stance 2) Dec 26 2026

-- (letters 1) Jan 1 2027

-- (letters 2) Jan 2 2027
