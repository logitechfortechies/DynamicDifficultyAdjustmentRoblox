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
KeyCapUI.FONT = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium)
KeyCapUI.FONT_BOLD = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)

local SHORT = {
	LeftShift = "SHIFT", RightShift = "SHIFT", LeftControl = "CTRL", Space = "SPACE", Return = "ENTER", Tab = "TAB",
	ButtonA = "A", ButtonB = "B", ButtonX = "X", ButtonY = "Y", ButtonL1 = "LB", ButtonR1 = "RB", ButtonL2 = "LT", ButtonR2 = "RT",
	One = "1", Two = "2", Three = "3", Four = "4", MouseButton1 = "LMB", MouseButton2 = "RMB",
}
function KeyCapUI.label(key)
	if typeof(key) == "EnumItem" then key = key.Name end
	key = tostring(key or "E")
	return SHORT[key] or key:upper()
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
	t.TextSize = math.floor(px * (#text > 2 and 0.36 or 0.52))
	t.Parent = cap
	cap.Parent = parent
	return cap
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
	t.TextSize = math.floor(px * 0.55)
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
