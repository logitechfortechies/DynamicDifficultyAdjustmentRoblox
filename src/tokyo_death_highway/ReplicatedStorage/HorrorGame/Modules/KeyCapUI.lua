--!nocheck
-- KeyCapUI: the Resident Evil-style key cap from Alex's UI kit (the parry [F] and [E] look):
-- a small square near-black cap with a thin grey outline and a grey key letter, plus the
-- parry ring that closes onto it. Every interaction prompt and key hint uses this so they
-- all match.
local KeyCapUI = {}

KeyCapUI.CAP_BG = Color3.fromRGB(18, 18, 18)
KeyCapUI.CAP_STROKE = Color3.fromRGB(160, 160, 160)
KeyCapUI.KEY = Color3.fromRGB(220, 220, 220)
KeyCapUI.TEXT = Color3.fromRGB(225, 225, 225)
KeyCapUI.DIM = Color3.fromRGB(150, 150, 150)
KeyCapUI.RING = Color3.fromRGB(230, 230, 230)
KeyCapUI.GOLD = Color3.fromRGB(255, 210, 80)
KeyCapUI.RED = Color3.fromRGB(180, 60, 60)
KeyCapUI.FONT = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Medium)
KeyCapUI.FONT_BOLD = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold)

local SHORT = {
	LeftShift = "SHIFT", RightShift = "SHIFT", LeftControl = "CTRL", RightControl = "CTRL", LeftAlt = "ALT", RightAlt = "ALT",
	Space = "SPACE", Return = "ENTER", Tab = "TAB", CapsLock = "CAPS", Backquote = "~", Minus = "-", Equals = "=",
	LeftBracket = "[", RightBracket = "]", BackSlash = "\\", Semicolon = ";", Quote = "'", Comma = ",", Period = ".",
	Insert = "INS", Delete = "DEL", PageUp = "PG UP", PageDown = "PG DN",
	ButtonA = "A", ButtonB = "B", ButtonX = "X", ButtonY = "Y", ButtonL1 = "LB", ButtonR1 = "RB", ButtonL2 = "LT", ButtonR2 = "RT",
	Zero = "0", One = "1", Two = "2", Three = "3", Four = "4", Five = "5", Six = "6", Seven = "7", Eight = "8", Nine = "9",
	MouseButton1 = "LMB", MouseButton2 = "RMB", MouseButton3 = "MMB",
}
local PAD_OPS = { Period = ".", Plus = "+", Minus = "-", Multiply = "*", Divide = "/" }
function KeyCapUI.label(key)
	if typeof(key) == "EnumItem" then key = key.Name end
	key = tostring(key or "E")
	if SHORT[key] then return SHORT[key] end
	if key:sub(1, 6) == "Keypad" and #key > 6 then
		local rest = key:sub(7)
		return "NUM " .. (SHORT[rest] or PAD_OPS[rest] or rest:upper())
	end
	return key:upper()
end

-- a key cap Frame (or TextButton when o.button) sized `px` high; wider for long labels
function KeyCapUI.make(parent, key, px, o)
	o = o or {}
	px = px or 30
	local text = KeyCapUI.label(key)
	local w = math.max(px, math.floor(px * 0.42 * #text + px * 0.5))
	local cap = Instance.new(o.button and "TextButton" or "Frame")
	cap.Name = "KeyCap"
	cap.Size = UDim2.fromOffset(w, px)
	cap.BackgroundColor3 = KeyCapUI.CAP_BG
	cap.BackgroundTransparency = o.bgTransparency or 0.1
	cap.BorderSizePixel = 0
	if o.button then cap.Text = ""; cap.AutoButtonColor = false end
	local stroke = Instance.new("UIStroke")
	stroke.Name = "Outline"
	stroke.Color = KeyCapUI.CAP_STROKE
	stroke.Thickness = o.stroke or 1.5
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = cap
	local t = Instance.new("TextLabel")
	t.Name = "Key"
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Text = text
	t.FontFace = KeyCapUI.FONT
	t.TextColor3 = KeyCapUI.KEY
	t.TextSize = math.floor(px * (#text > 2 and 0.44 or 0.55))
	t.Parent = cap
	cap.Parent = parent
	return cap
end

-- change the key on an existing cap (same sizing rules as make); used when a binding changes
function KeyCapUI.relabel(cap, key)
	if not cap then return end
	local text = KeyCapUI.label(key)
	local px = cap.Size.Y.Offset
	cap.Size = UDim2.fromOffset(math.max(px, math.floor(px * 0.42 * #text + px * 0.5)), px)
	local t = cap:FindFirstChild("Key")
	if t then
		t.Text = text
		t.TextSize = math.floor(px * (#text > 2 and 0.44 or 0.55))
	end
end

-- an inline hint: [cap] ACTION, as one Frame (for HUD hints such as KICK or HEAT ACTION)
function KeyCapUI.hint(parent, key, action, px)
	px = px or 26
	local row = Instance.new("Frame")
	row.Name = "KeyHint"
	row.BackgroundTransparency = 1
	row.AutomaticSize = Enum.AutomaticSize.X
	row.Size = UDim2.fromOffset(0, px)
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, math.floor(px * 0.3))
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = row
	local cap = KeyCapUI.make(row, key, px)
	cap.LayoutOrder = 1
	local t = Instance.new("TextLabel")
	t.Name = "Action"
	t.LayoutOrder = 2
	t.BackgroundTransparency = 1
	t.AutomaticSize = Enum.AutomaticSize.X
	t.Size = UDim2.fromOffset(0, px)
	t.Text = tostring(action or ""):upper()
	t.FontFace = KeyCapUI.FONT
	t.TextSize = math.floor(px * 0.6)
	t.TextColor3 = KeyCapUI.TEXT
	t.TextStrokeTransparency = 0.6
	t.Parent = row
	row.Parent = parent
	return row, cap, t
end

-- the parry ring: a circle outline centred on `cap`, to tween from big down onto the cap
function KeyCapUI.ring(parent, startPx)
	local r = Instance.new("Frame")
	r.Name = "Ring"
	r.AnchorPoint = Vector2.new(0.5, 0.5)
	r.Position = UDim2.fromScale(0.5, 0.5)
	r.Size = UDim2.fromOffset(startPx, startPx)
	r.BackgroundTransparency = 1
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = r
	local s = Instance.new("UIStroke"); s.Name = "Stroke"; s.Color = KeyCapUI.RING; s.Thickness = 2; s.Parent = r
	r.Parent = parent
	return r, s
end

return KeyCapUI
