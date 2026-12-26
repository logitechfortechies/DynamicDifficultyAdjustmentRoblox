--!nocheck
-- WarChat (LocalScript, StarterPlayerScripts, match places) - Dec 26 2026, Alex: chat for the WAR, in the look of the rest.
--   TEAM  [UNION] [Comrade] Mambo: they are at the crossing          blue bar: only your side reads it
--   ALL   [SAKURA] [Survivor] Yuki: good fight                        bone bar: everybody
-- First the country you fight for, then the title you wear, then your name (blue: your side, red: the other one).
-- [/] or [Enter] writes, [Tab] changes TEAM / ALL while you write, [Enter] sends, [Esc] leaves it. Lines fade after a while; writing brings them back.
local RS, Players, UIS, TCS = game:GetService("ReplicatedStorage"), game:GetService("Players"), game:GetService("UserInputService"), game:GetService("TextChatService")
local player = Players.LocalPlayer
local Modules = RS:WaitForChild("HorrorGame"):WaitForChild("Modules")
if not require(Modules:WaitForChild("PlaceConfig")).isMatch() then return end
local War = require(Modules:WaitForChild("WarConfig"))
while not War.on() do task.wait(0.5) end
local MK = require(Modules:WaitForChild("MenuKit"))
local Role = require(Modules:WaitForChild("RoleData"))
local NATIONS = Role.CLASSES or {}
local C, OSW, W = MK.C, MK.oswald, Enum.FontWeight
local text, frame, new = MK.text, MK.frame, MK.new
local OURS, THEIRS = Color3.fromRGB(128, 160, 190), Color3.fromRGB(204, 62, 50)
local CH = { TEAM = { name = "TEAM", color = Color3.fromRGB(104, 158, 206), hold = "Write to your team" }, ALL = { name = "ALL", color = C.BONE, hold = "Write to everyone" } }
local STAY, KEEP, MAX = 12, 60, 200 -- seconds a line stays, lines kept, letters in one message

local folder = TCS:WaitForChild("TextChannels", 30)
local general = folder and folder:WaitForChild("RBXGeneral", 30)
local team = folder and folder:WaitForChild("WarTeam", 60)
if not general then return end
-- Roblox's own window and bar make room; no speech bubbles either: they would show the enemy where you are
local function ownOff()
	for _, c in ipairs({ "ChatWindowConfiguration", "ChatInputBarConfiguration", "BubbleChatConfiguration" }) do local x = TCS:FindFirstChildOfClass(c) if x and x.Enabled then x.Enabled = false end end
end
ownOff()

---------------------------------------------------------------------- the panel
local gui = new("ScreenGui", { Name = "WarChat", ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 16, Parent = player:WaitForChild("PlayerGui") })
local root = frame(gui, { Name = "Root", Size = UDim2.fromOffset(1920, 1080), AnchorPoint = Vector2.new(0, 0), Position = UDim2.fromScale(0, 0), BackgroundTransparency = 1 })
local scale = new("UIScale", { Parent = root })
local cam = workspace.CurrentCamera
local function rescale() scale.Scale = math.min(cam.ViewportSize.X / 1920, cam.ViewportSize.Y / 1080) end
rescale()
cam:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
local box = frame(root, { Name = "Chat", Position = UDim2.fromOffset(16, 44), Size = UDim2.fromOffset(520, 270), BackgroundColor3 = C.INK, BackgroundTransparency = 1 })
local list = new("ScrollingFrame", { Name = "Lines", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 1, -72), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 0, ScrollBarImageColor3 = C.LINE, ScrollingDirection = Enum.ScrollingDirection.Y, ScrollingEnabled = false, Parent = box })
new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 3), VerticalAlignment = Enum.VerticalAlignment.Top, Parent = list })
local bar = frame(box, { Name = "Bar", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = C.PANEL, BackgroundTransparency = 0.1, Visible = false })
local barLine = MK.stroke(bar, CH.TEAM.color, 0.35, 1)
local chip = MK.button(bar, "TEAM", { font = OSW(W.Bold), size = 18, color = C.INK, bg = CH.TEAM.color, sz = UDim2.fromOffset(74, 40), name = "Channel" })
local input = new("TextBox", { Name = "Write", BackgroundTransparency = 1, Position = UDim2.fromOffset(86, 0), Size = UDim2.new(1, -180, 1, 0), FontFace = MK.gotham(W.Medium), TextSize = 19, TextColor3 = C.BONE, PlaceholderColor3 = C.DIM,
	Text = "", ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left, ClipsDescendants = true, Parent = bar })
local swap = text(bar, "TAB  change", { font = OSW(W.Medium), size = 15, color = C.DIM, x = Enum.TextXAlignment.Right, sz = UDim2.fromOffset(90, 40), pos = UDim2.new(1, -10, 0, 0), anchor = Vector2.new(1, 0) })
local hint = text(box, "", { size = 15, color = C.SOFT, transp = 0.35, sz = UDim2.fromOffset(500, 20), pos = UDim2.fromOffset(10, 2) })
new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.55, Parent = hint })
local HINT, OPEN = "Press / to chat", "TEAM: only your side reads it   \u{00B7}   ALL: everybody"
hint.Text = HINT

---------------------------------------------------------------------- the lines
local function esc(s) return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"):gsub('"', "&quot;")) end -- (names; Roblox hands the message over escaped already)
local function paint(s, c) return ('<font color="#%s">%s</font>'):format(c:ToHex(), s) end
local lines, seq, open = {}, 0, false
local function show(l, on) -- a line comes or goes
	for _, x in ipairs({ l.t, l.k }) do MK.tween(x, on and 0.12 or 0.7, { TextTransparency = on and 0 or 1 }) end
	MK.tween(l.b, on and 0.12 or 0.7, { BackgroundTransparency = on and 0 or 1 })
	MK.tween(l.row, on and 0.12 or 0.7, { BackgroundTransparency = on and (open and 1 or 0.62) or 1 })
	for _, s in ipairs(l.s) do MK.tween(s, on and 0.12 or 0.7, { Transparency = on and 0.45 or 1 }) end
end
local function put(ch, rich)
	seq += 1
	local row = frame(list, { LayoutOrder = seq, Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C.INK, BackgroundTransparency = 0.62 })
	local b = frame(row, { Position = UDim2.fromOffset(0, 2), Size = UDim2.new(0, 3, 1, -4), BackgroundColor3 = ch.color })
	local k = text(row, ch.name, { font = OSW(W.Bold), size = 15, color = ch.color, sz = UDim2.fromOffset(46, 22), pos = UDim2.fromOffset(10, 0) })
	local t = text(row, rich, { font = MK.gotham(W.Medium), size = 18, sz = UDim2.new(1, -56, 0, 22), pos = UDim2.fromOffset(54, 0), rich = true, wrap = true, y = Enum.TextYAlignment.Top })
	t.AutomaticSize = Enum.AutomaticSize.Y
	local s = {}
	for i, x in ipairs({ t, k }) do s[i] = new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.45, Parent = x }) end
	local l = { row = row, t = t, k = k, b = b, s = s, at = os.clock(), on = true }
	lines[#lines + 1] = l
	if #lines > KEEP then table.remove(lines, 1).row:Destroy() end
	task.defer(function() list.CanvasPosition = Vector2.new(0, 1e6) end)
	return l
end
local function note(s, c) put({ name = "", color = c or C.DIM }, paint(esc(s), c or C.SOFT)) end

local function who(p)
	local out = {}
	local n = NATIONS[p:GetAttribute("WarArmy") or ""]
	if n then out[1] = paint("[" .. (n.short == "GREAT" and "GREAT NATION" or n.short) .. "]", n.color) end
	local t, c
	if _G.TLN_TitleOf then t, c = _G.TLN_TitleOf(p) end
	if t then out[#out + 1] = paint("[" .. esc(t) .. "]", c) end
	local mine = p:GetAttribute("WarSide") == player:GetAttribute("WarSide")
	out[#out + 1] = "<b>" .. paint(esc(p.DisplayName), mine and OURS or THEIRS) .. "</b>"
	return table.concat(out, " ")
end
TCS.MessageReceived:Connect(function(msg)
	local src = msg.TextSource
	if not src or (msg.TextChannel ~= general and msg.TextChannel ~= team) then return end
	if msg.Text == "" or msg.Text:sub(1, 1) == ";" then return end
	local p = Players:GetPlayerByUserId(src.UserId)
	if not p then return end
	put(msg.TextChannel == team and CH.TEAM or CH.ALL, who(p) .. paint(":  ", C.SOFT) .. msg.Text)
	if p ~= player then MK.sound(MK.SND.hover, msg.TextChannel == team and 0.28 or 0.16, msg.TextChannel == team and 1.25 or 1) end
end)

---------------------------------------------------------------------- writing
local at = "TEAM"
local function channel(k)
	at = k
	local c = CH[k]
	chip.Text, chip.BackgroundColor3, barLine.Color, input.PlaceholderText = c.name, c.color, c.color, c.hold
end
channel("TEAM")
local function other() channel(at == "TEAM" and "ALL" or "TEAM") MK.sound(MK.SND.click, 0.2) end
local SAY = {
	[Enum.TextChatMessageStatus.Floodchecked] = "Too fast. Wait a moment.",
	[Enum.TextChatMessageStatus.TextFilterFailed] = "Roblox could not check that message. Try again.",
	[Enum.TextChatMessageStatus.InvalidPrivacySettings] = "Your Roblox settings do not let you chat.",
	[Enum.TextChatMessageStatus.InvalidTextChannelPermissions] = "You cannot write in this channel.",
	[Enum.TextChatMessageStatus.MessageTooLong] = "That message is too long.",
	[Enum.TextChatMessageStatus.ModerationTimeout] = "You cannot chat right now.",
}
local function setOpen(on)
	if on == open then return end
	open = on
	bar.Visible, hint.Text = on, on and OPEN or HINT
	_G.CHAT_OPEN = on or nil
	list.ScrollingEnabled, list.ScrollBarThickness = on, on and 3 or 0
	MK.tween(box, 0.15, { BackgroundTransparency = on and 0.35 or 1 })
	for _, l in ipairs(lines) do l.on = on l.at = os.clock() - STAY + 3 show(l, true) l.on = true end
	list.CanvasPosition = Vector2.new(0, 1e6)
	if on then input.Text = "" task.defer(function() input:CaptureFocus() end) end
end
input:GetPropertyChangedSignal("Text"):Connect(function()
	local s = input.Text:gsub("[\t\r\n]", "")
	if #s > MAX then s = s:sub(1, utf8.offset(s, 0, MAX + 1) - 1) end
	if s ~= input.Text then input.Text = s end
end)
local changing = false
chip.Activated:Connect(function() changing = true other() input:CaptureFocus() changing = false end)
input.FocusLost:Connect(function(enter)
	if changing then return end
	local s = input.Text:match("^%s*(.-)%s*$") or ""
	task.defer(setOpen, false)
	if not enter or s == "" then return end
	local ch = at == "TEAM" and team or general
	local ok, msg = pcall(function() return ch:SendAsync(s) end)
	if not ok then note("The message was not sent.", C.RED) return end
	local why = msg and SAY[msg.Status]
	if why then note(why, C.RED) end
end)
local busyAt = 0 -- a menu was open a moment ago: that [Enter] was for the menu
local function free() return _G.MENU_OPEN ~= true and _G.INVENTORY_OPEN ~= true and _G.OVERLAY_OPEN ~= true and _G.WEAPON_WHEEL_OPEN ~= true and UIS:GetFocusedTextBox() == nil end
UIS.InputBegan:Connect(function(i, gp)
	if open then
		if i.KeyCode == Enum.KeyCode.Tab then other() end
		return
	end
	if gp or os.clock() - busyAt < 0.6 or not (i.KeyCode == Enum.KeyCode.Slash or i.KeyCode == Enum.KeyCode.Return or i.KeyCode == Enum.KeyCode.KeypadEnter) or not free() then return end
	setOpen(true)
end)
hint.Active = true
hint.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.Touch and free() then setOpen(true) end end)

local first = true
while true do
	ownOff()
	if _G.MENU_OPEN == true or _G.INVENTORY_OPEN == true then busyAt = os.clock() + 0.4 end
	gui.Enabled = _G.MENU_OPEN ~= true and _G.INVENTORY_OPEN ~= true and _G.CINE_CAM == nil
	if not gui.Enabled and open then input:ReleaseFocus() setOpen(false) end
	if gui.Enabled and first then first = false note("Team chat and chat for everybody. TAB changes between them while you write.") end
	if not open then
		for _, l in ipairs(lines) do if l.on and os.clock() - l.at > STAY then l.on = false show(l, false) end end
	end
	task.wait(0.4)
end
