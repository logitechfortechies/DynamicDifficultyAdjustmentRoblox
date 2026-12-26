--!nocheck
-- SanctuaryBoards (client, the Sanctuary) - Nov 27 2026
-- Two station panels in the UI kit's look (same shell as the Shrine and the Gunsmith):
--   * DUTY ROSTER: the Barracks board (prompt attribute RosterBoard). Three classes - SOLDIER,
--     DEVIL CLEANSER, CIVILIAN - as tabs. Each shows four cards: the base class (open to everyone)
--     and its three specialisations, which unlock with Survivor Rank (RoleData). Every card shows
--     YOUR avatar, facing you, posed for the role and carrying its kit (RolePortraits).
--     Assigning goes through RosterRequest("role", id).
--   * DAILY RATION: the Ration Post counter (prompt attribute RationPost). The 7-day ladder; drawing
--     goes through RosterRequest("ration").

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local ProximityPromptService = game:GetService("ProximityPromptService")

local player = Players.LocalPlayer
local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local PlaceConfig = require(Modules:WaitForChild("PlaceConfig"))
if PlaceConfig.isMatch() then return end
local MenuKit = require(Modules:WaitForChild("MenuKit"))
local R = require(Modules:WaitForChild("RoleData"))
local P = require(Modules:WaitForChild("Progression"))
local ItemRegistry = require(Modules:WaitForChild("ItemRegistry"))
local Portraits = require(Modules:WaitForChild("RolePortraits"))
local request = HG:WaitForChild("Remotes"):WaitForChild("RosterRequest", 30)

local C = MenuKit.C
local frame, text, new, tween = MenuKit.frame, MenuKit.text, MenuKit.new, MenuKit.tween

local function rank() return tonumber(player:GetAttribute("Rank")) or 1 end
local function myRole() return R.resolve(player:GetAttribute("Role")) or R.DEFAULT end

---------------------------------------------------------------------------- shared shell
local function shell(name, title, sub)
	local gui, root = MenuKit.screen(name, 38)
	local backdrop = frame(gui, { Name = "Backdrop", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.INK, BackgroundTransparency = 0.15, ZIndex = 1 })
	text(root, title, { font = MenuKit.oswald(), size = 40, sz = UDim2.fromOffset(900, 48), pos = UDim2.fromOffset(150, 70), z = 3 })
	text(root, sub, { size = 17, color = C.DIM, sz = UDim2.fromOffset(1100, 24), pos = UDim2.fromOffset(150, 120), z = 3 })
	local big = text(root, "", { font = MenuKit.oswald(Enum.FontWeight.Medium), size = 34, color = C.AMBER, sz = UDim2.fromOffset(700, 44),
		pos = UDim2.fromOffset(1770, 70), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 3 })
	local small = text(root, "", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 13, color = C.DIM, sz = UDim2.fromOffset(700, 16),
		pos = UDim2.fromOffset(1770, 120), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 3 })
	local status = text(root, "", { font = MenuKit.gotham(Enum.FontWeight.Medium), size = 18, color = C.SOFT, sz = UDim2.fromOffset(1200, 24),
		pos = UDim2.fromOffset(150, 978), anchor = Vector2.new(0, 0.5), z = 3 })
	local footer = text(root, "", { size = 15, color = C.DIM, sz = UDim2.fromOffset(900, 22), pos = UDim2.fromOffset(1770, 1012),
		anchor = Vector2.new(1, 0.5), x = Enum.TextXAlignment.Right, z = 3 })
	local closeBtn = MenuKit.button(root, "\u{00D7}  LEAVE", { size = 15, color = C.SOFT, bgT = 1, sz = UDim2.fromOffset(120, 30),
		pos = UDim2.fromOffset(150, 1012), anchor = Vector2.new(0, 0.5), z = 3 })
	closeBtn.TextXAlignment = Enum.TextXAlignment.Left
	return { gui = gui, root = root, backdrop = backdrop, big = big, small = small, status = status, footer = footer, close = closeBtn }
end

local current -- the open panel: { name, shell, part, refresh, key }
local function setStatus(s, msg, color)
	s.status.Text = msg or ""
	s.status.TextColor3 = color or C.SOFT
end
local function closePanel()
	if not current then return end
	local c = current
	current = nil
	c.shell.gui.Enabled = false
	MenuKit.blur(c.name, false)
	MenuKit.popFocus(c.name)
	if c.onClose then c.onClose() end
end
local function openPanel(name, s, part, refresh, key, onClose)
	if current or not MenuKit.canOpen() then return false end
	current = { name = name, shell = s, part = part, refresh = refresh, key = key, onClose = onClose }
	MenuKit.pushFocus(name)
	MenuKit.blur(name, true)
	s.gui.Enabled = true
	s.backdrop.BackgroundTransparency = 1
	tween(s.backdrop, 0.25, { BackgroundTransparency = 0.15 })
	setStatus(s, "")
	refresh()
	MenuKit.sound(MenuKit.SND.click, 0.3)
	return true
end

local function chip(parent, label, color, dim)
	local f = frame(parent, { AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 26),
		BackgroundColor3 = Color3.fromRGB(18, 18, 18), BackgroundTransparency = dim and 1 or 0.1, ZIndex = 4 })
	if not dim then MenuKit.stroke(f, Color3.fromRGB(160, 160, 160), 0.4) end
	new("UIPadding", { PaddingLeft = UDim.new(0, dim and 0 or 9), PaddingRight = UDim.new(0, 9), Parent = f })
	local t = text(f, label, { font = dim and MenuKit.gotham(Enum.FontWeight.Medium) or MenuKit.oswald(Enum.FontWeight.Medium), size = dim and 13 or 15,
		color = color, sz = UDim2.fromOffset(0, 26), x = Enum.TextXAlignment.Center, z = 5 })
	t.AutomaticSize = Enum.AutomaticSize.X
	return f
end

local function portraitFrame(parent, x, y, w, h)
	local bg = frame(parent, { Name = "Portrait", Size = UDim2.fromOffset(w, h), Position = UDim2.fromOffset(x, y), BackgroundColor3 = C.INK,
		BackgroundTransparency = 0.2, ZIndex = 3, ClipsDescendants = true })
	MenuKit.stroke(bg, C.LINE, 0.75)
	local glow = frame(bg, { Name = "Glow", Size = UDim2.new(1, 0, 0.6, 0), AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1),
		BackgroundColor3 = C.AMBER, BackgroundTransparency = 0.5, ZIndex = 3 })
	new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.3) }), Parent = glow })
	local vp = new("ViewportFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 4, Ambient = Color3.fromRGB(124, 120, 114),
		LightColor = Color3.fromRGB(255, 232, 205), LightDirection = Vector3.new(-0.6, -1, -0.5), Parent = bg })
	local shade = frame(bg, { Name = "Shade", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.INK, BackgroundTransparency = 1, ZIndex = 5 })
	local lock = text(bg, "", { font = MenuKit.oswald(), size = 22, color = C.BONE, sz = UDim2.new(1, 0, 0, 30), pos = UDim2.new(0, 0, 0.5, -15),
		x = Enum.TextXAlignment.Center, z = 6 })
	lock.TextStrokeTransparency = 0.4
	local tag = text(bg, "", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 11, color = C.BONE, sz = UDim2.fromOffset(0, 22),
		pos = UDim2.fromOffset(8, 8), z = 6 })
	tag.BackgroundColor3 = C.INK
	tag.BackgroundTransparency = 0.25
	tag.AutomaticSize = Enum.AutomaticSize.X
	tag.TextXAlignment = Enum.TextXAlignment.Center
	new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), Parent = tag })
	return { bg = bg, glow = glow, vp = vp, shade = shade, lock = lock, tag = tag }
end

-- (Dec 25 2026) the Duty Roster is NationRoster now
local busy = false
---------------------------------------------------------------------------- DAILY RATION
local ration = shell("DailyRation", "DAILY RATION  \u{00B7}  \u{914D}\u{7D66}", "One draw a day from the SDF ration post. Keep the streak going - miss a day and the ladder starts again at day 1.")
ration.footer.Text = "[Enter] Draw     [Backspace] Leave"
local tiles = {}
for d, rw in ipairs(R.RATION) do
	local tile = frame(ration.root, { Size = UDim2.fromOffset(214, 430), Position = UDim2.fromOffset(150 + (d - 1) * 234, 230),
		BackgroundColor3 = C.PANEL, BackgroundTransparency = 0.3, ZIndex = 2 })
	local st = MenuKit.stroke(tile, C.BONE, 0.85)
	text(tile, "DAY " .. d, { font = MenuKit.oswald(), size = 30, sz = UDim2.new(1, 0, 0, 40), pos = UDim2.fromOffset(0, 20), x = Enum.TextXAlignment.Center, z = 3 })
	local icon = new("ImageLabel", { Size = UDim2.fromOffset(110, 110), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 90),
		BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 3, Parent = tile })
	local first = rw.items and rw.items[#rw.items]
	local reg = first and ItemRegistry.get(first[1])
	if reg and reg.icon then MenuKit.setIcon(icon, reg.icon) else
		text(icon, "\u{00A5}", { font = MenuKit.oswald(), size = 90, color = C.AMBER, sz = UDim2.fromScale(1, 1), x = Enum.TextXAlignment.Center, z = 4 })
	end
	text(tile, rw.text, { font = MenuKit.oswald(Enum.FontWeight.Medium), size = 22, color = C.AMBER, wrap = true, sz = UDim2.new(1, -24, 0, 70),
		pos = UDim2.fromOffset(12, 228), x = Enum.TextXAlignment.Center, y = Enum.TextYAlignment.Top, z = 3 })
	local state = text(tile, "", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 14, color = C.DIM, sz = UDim2.new(1, 0, 0, 20),
		pos = UDim2.new(0, 0, 1, -40), x = Enum.TextXAlignment.Center, z = 3 })
	local shade = frame(tile, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.INK, BackgroundTransparency = 1, ZIndex = 5 })
	tiles[d] = { tile = tile, stroke = st, state = state, shade = shade }
end
local drawBtn = MenuKit.button(ration.root, "DRAW TODAY'S RATION", { font = MenuKit.oswald(), size = 26, bg = Color3.fromRGB(44, 46, 50),
	sz = UDim2.fromOffset(700, 60), pos = UDim2.fromOffset(960, 730), anchor = Vector2.new(0.5, 0), z = 3 })
local drawStroke = MenuKit.stroke(drawBtn, C.BONE, 0.3)
local resetText = text(ration.root, "", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 14, color = C.DIM, sz = UDim2.fromOffset(700, 20),
	pos = UDim2.fromOffset(960, 806), anchor = Vector2.new(0.5, 0), x = Enum.TextXAlignment.Center, z = 3 })

local function untilReset()
	local left = 86400 - (os.time() % 86400)
	return ("%dh %02dm"):format(math.floor(left / 3600), math.floor(left % 3600 / 60))
end

local function refreshRation()
	local nxt = tonumber(player:GetAttribute("RationNext")) or 0
	local streak = tonumber(player:GetAttribute("RationStreak")) or 0
	local todayDay = nxt > 0 and nxt or streak
	local drawnUpTo = nxt > 0 and (nxt - 1) or streak
	ration.big.Text = nxt > 0 and ("DAY %d READY"):format(nxt) or "DRAWN TODAY"
	ration.big.TextColor3 = nxt > 0 and C.AMBER or C.GREEN
	ration.small.Text = ("STREAK %d / 7  \u{00B7}  NEXT DAY IN %s"):format(drawnUpTo, untilReset())
	for d, t in ipairs(tiles) do
		local isToday = d == todayDay
		local drawn = d <= drawnUpTo
		t.stroke.Color = isToday and (nxt > 0 and C.AMBER or C.GREEN) or C.BONE
		t.stroke.Transparency = isToday and 0 or 0.85
		t.stroke.Thickness = isToday and 2 or 1
		t.shade.BackgroundTransparency = (drawn and not isToday) and 0.45 or ((d > todayDay) and 0.6 or 1)
		t.state.Text = isToday and (nxt > 0 and "TODAY" or "DRAWN TODAY") or (drawn and "DRAWN" or "")
		t.state.TextColor3 = isToday and (nxt > 0 and C.AMBER or C.GREEN) or C.DIM
	end
	if nxt > 0 then
		drawBtn.Text = "DRAW TODAY'S RATION"
		drawBtn.TextColor3 = C.BONE
		drawStroke.Transparency = 0.3
		resetText.Text = ""
	else
		drawBtn.Text = "COME BACK TOMORROW"
		drawBtn.TextColor3 = C.DIM
		drawStroke.Transparency = 0.8
		resetText.Text = "THE NEXT RATION IS READY IN " .. untilReset()
	end
end

local function draw()
	if busy or not request then return end
	if (tonumber(player:GetAttribute("RationNext")) or 0) <= 0 then setStatus(ration, "Today's ration is already drawn.", C.DIM) return end
	busy = true
	local okCall, ok, res = pcall(function() return request:InvokeServer("ration") end)
	busy = false
	if okCall and ok then
		MenuKit.sound(MenuKit.SND.craft, 0.5)
		setStatus(ration, ("DAY %d DRAWN: %s. Items went to your stash."):format(res.day, res.text), C.GREEN)
	else
		MenuKit.sound(MenuKit.SND.click, 0.3, 0.6)
		setStatus(ration, okCall and tostring(res) or "The ration post is shut.", C.RED)
	end
	refreshRation()
end
drawBtn.Activated:Connect(draw)
ration.close.Activated:Connect(closePanel)

---------------------------------------------------------------------------- input
local function openRation(part) openPanel("DailyRation", ration, part, refreshRation, "ration") end
_G.OpenDailyRation = function() openRation(nil) end
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt:GetAttribute("RationPost") == true then
		openRation(prompt.Parent)
	end
end)

UIS.InputBegan:Connect(function(input)
	if not current then return end
	local k = input.KeyCode
	if k == Enum.KeyCode.Backspace or k == Enum.KeyCode.Escape or k == Enum.KeyCode.ButtonB then
		closePanel()
	elseif k == Enum.KeyCode.Return or k == Enum.KeyCode.KeypadEnter or k == Enum.KeyCode.ButtonA then
		draw()
	end
end)

local acc = 0
RunService.Heartbeat:Connect(function(dt)
	if not current then return end
	if _G.MENU_OPEN or player:GetAttribute("InGame") == true then closePanel() return end
	acc += dt
	if acc < 0.5 then return end
	acc = 0
	current.refresh()
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local part = current.part
	local pos = part and (part:IsA("BasePart") and part.Position or (part:IsA("Attachment") and part.WorldPosition))
	if hrp and pos and (hrp.Position - pos).Magnitude > 16 then closePanel() end
end)
local died = HG.Remotes:FindFirstChild("PlayerDied")
if died then died.OnClientEvent:Connect(closePanel) end

-- (nations 1) Dec 25 2026
