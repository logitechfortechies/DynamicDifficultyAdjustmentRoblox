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

---------------------------------------------------------------------------- DUTY ROSTER
local roster = shell("DutyRoster", "DUTY ROSTER", "3rd Platoon, Shimokawa forward base. Serve in a class, specialise as you rise in rank - change it here between raids.")
roster.footer.Text = "[Up / Down] Class     [Left / Right] Role     [Enter] Assign     [Backspace] Leave"
local N = 4 -- cards per class: the base class + three specialisations
local classSel, cardSel = 1, 1
local busy = false
local tabs, cards = {}, {}
local stops = {}

local function clearStages()
	for _, stop in ipairs(stops) do pcall(stop) end
	stops = {}
end

-- class tabs
for i, cid in ipairs(R.CLASS_ORDER) do
	local cd = R.CLASSES[cid]
	local b = MenuKit.button(roster.root, cd.name .. "   " .. cd.jp, { font = MenuKit.oswald(), size = 24, bgT = 1, sz = UDim2.fromOffset(320, 46),
		pos = UDim2.fromOffset(150 + (i - 1) * 340, 158), z = 3 })
	b.TextXAlignment = Enum.TextXAlignment.Left
	local bar = frame(b, { Size = UDim2.new(1, 0, 0, 3), Position = UDim2.new(0, 0, 1, -3), BackgroundColor3 = cd.color, ZIndex = 4 })
	local dot = text(b, "\u{25CF} ASSIGNED", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 11, color = cd.color, sz = UDim2.fromOffset(120, 14),
		pos = UDim2.new(1, -4, 0, 2), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 4 })
	tabs[i] = { btn = b, bar = bar, dot = dot, id = cid }
end
frame(roster.root, { Size = UDim2.fromOffset(1620, 1), Position = UDim2.fromOffset(150, 205), BackgroundColor3 = C.LINE, BackgroundTransparency = 0.6, ZIndex = 3 })

-- the class banner
local banner = frame(roster.root, { Size = UDim2.fromOffset(1620, 84), Position = UDim2.fromOffset(150, 216), BackgroundColor3 = C.INK,
	BackgroundTransparency = 0.35, ZIndex = 2 })
MenuKit.stroke(banner, C.LINE, 0.65)
local bannerBar = frame(banner, { Size = UDim2.new(0, 5, 1, -20), Position = UDim2.fromOffset(10, 10), BackgroundColor3 = C.AMBER, ZIndex = 3 })
local bannerName = text(banner, "", { font = MenuKit.oswald(), size = 26, sz = UDim2.fromOffset(500, 32), pos = UDim2.fromOffset(28, 8), z = 3 })
local bannerBlurb = text(banner, "", { size = 15, color = C.SOFT, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(880, 40),
	pos = UDim2.fromOffset(28, 42), z = 3 })
text(banner, "CLASS PERKS  \u{00B7}  EVERY ROLE IN THE CLASS", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 11, color = C.DIM,
	sz = UDim2.fromOffset(600, 14), pos = UDim2.fromOffset(960, 12), z = 3 })
local bannerPerks = text(banner, "", { font = MenuKit.gotham(Enum.FontWeight.Medium), size = 15, color = C.BONE, wrap = true,
	y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(640, 54), pos = UDim2.fromOffset(960, 30), z = 3 })

local assign
local CW, GAP = 390, 20
local function buildCard(i)
	local card = MenuKit.button(roster.root, "", { bg = C.PANEL, bgT = 0.3, sz = UDim2.fromOffset(CW, 648),
		pos = UDim2.fromOffset(150 + (i - 1) * (CW + GAP), 314), z = 2 })
	local st = MenuKit.stroke(card, C.BONE, 0.85)
	local pt = portraitFrame(card, 12, 12, CW - 24, 300)
	local bar = frame(card, { Size = UDim2.fromOffset(4, 296), Position = UDim2.fromOffset(12, 326), BackgroundColor3 = C.AMBER, ZIndex = 3 })
	local name = text(card, "", { font = MenuKit.oswald(), size = 28, sz = UDim2.fromOffset(250, 36), pos = UDim2.fromOffset(26, 322), z = 3 })
	local jp = text(card, "", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 19, sz = UDim2.fromOffset(120, 36),
		pos = UDim2.fromOffset(CW - 14, 322), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 3 })
	local kind = text(card, "", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 11, color = C.DIM, sz = UDim2.fromOffset(CW - 40, 14),
		pos = UDim2.fromOffset(26, 358), z = 3 })
	local blurb = text(card, "", { size = 14, color = C.SOFT, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(CW - 40, 58),
		pos = UDim2.fromOffset(26, 380), z = 3 })
	local perksTitle = text(card, "PERKS", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 11, color = C.DIM, sz = UDim2.fromOffset(300, 14),
		pos = UDim2.fromOffset(26, 444), z = 3 })
	local perks = frame(card, { Size = UDim2.fromOffset(CW - 40, 92), Position = UDim2.fromOffset(26, 462), BackgroundTransparency = 1, ZIndex = 3 })
	new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, Parent = perks })
	text(card, "SHOUT WHEEL  [V]", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 11, color = C.DIM, sz = UDim2.fromOffset(200, 14),
		pos = UDim2.fromOffset(26, 556), z = 3 })
	local chips = frame(card, { Size = UDim2.fromOffset(CW - 40, 26), Position = UDim2.fromOffset(26, 572), BackgroundTransparency = 1, ZIndex = 3 })
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = chips })
	local btn = MenuKit.button(card, "ASSIGN", { font = MenuKit.oswald(), size = 20, bg = Color3.fromRGB(44, 46, 50), sz = UDim2.fromOffset(CW - 40, 36),
		pos = UDim2.fromOffset(26, 604), z = 3 })
	local bst = MenuKit.stroke(btn, C.BONE, 0.3)
	local c = { card = card, stroke = st, pt = pt, bar = bar, name = name, jp = jp, kind = kind, blurb = blurb, perksTitle = perksTitle,
		perks = perks, chips = chips, btn = btn, bstroke = bst }
	card.MouseEnter:Connect(function() if cardSel ~= i then cardSel = i MenuKit.sound(MenuKit.SND.hover, 0.12) if current then current.refresh() end end end)
	card.Activated:Connect(function() cardSel = i if current then current.refresh() end end)
	btn.Activated:Connect(function() cardSel = i assign() end)
	return c
end
for i = 1, N do cards[i] = buildCard(i) end

local function classRoles(cid)
	local cd = R.CLASSES[cid]
	local list = { cd.base }
	for _, id in ipairs(cd.roles) do table.insert(list, id) end
	return list
end

-- fill the four cards with the selected class: its base role, then its specialisations
local shownClass
local function showClass()
	local cid = R.CLASS_ORDER[classSel]
	local cd = R.CLASSES[cid]
	bannerName.Text = cd.name .. "  " .. cd.jp
	bannerName.TextColor3 = cd.color
	bannerBar.BackgroundColor3 = cd.color
	bannerBlurb.Text = cd.blurb
	local lines = {}
	for _, pk in ipairs(cd.perks) do table.insert(lines, "\u{2022}  " .. pk) end
	bannerPerks.Text = table.concat(lines, "\n")
	for i, id in ipairs(classRoles(cid)) do
		local c = cards[i]
		local def = R.ROLES[id]
		c.id, c.def = id, def
		c.name.Text = def.name
		c.jp.Text = def.jp
		c.jp.TextColor3 = def.color
		c.bar.BackgroundColor3 = def.color
		c.pt.glow.BackgroundColor3 = def.color
		c.blurb.Text = def.blurb
		c.kind.Text = def.base and "BASE CLASS  \u{00B7}  OPEN TO EVERY SURVIVOR" or ("SPECIALISATION  \u{00B7}  SURVIVOR RANK %d"):format(def.rank or 1)
		c.kind.TextColor3 = def.base and C.DIM or def.color
		c.pt.tag.Text = def.base and "BASE CLASS" or ("SPECIALISATION " .. (i - 1))
		-- a base class has the class perks only; a specialisation adds its own
		local list = def.base and cd.perks or def.perks
		c.perksTitle.Text = def.base and "PERKS  \u{00B7}  THE CLASS PERKS" or "PERKS  \u{00B7}  ON TOP OF THE CLASS PERKS"
		for _, ch in ipairs(c.perks:GetChildren()) do if ch:IsA("TextLabel") then ch:Destroy() end end
		for k, perk in ipairs(list) do
			local neg = string.find(perk, "-%d") ~= nil
			local l = text(c.perks, "\u{2022}  " .. perk, { font = MenuKit.gotham(Enum.FontWeight.Medium), size = 14, color = neg and C.DIM or C.BONE,
				wrap = true, z = 3 })
			l.AutomaticSize = Enum.AutomaticSize.Y
			l.Size = UDim2.new(1, 0, 0, 0)
			l.LayoutOrder = k
		end
		for _, ch in ipairs(c.chips:GetChildren()) do if ch:IsA("Frame") then ch:Destroy() end end
		if #def.actions == 0 then
			chip(c.chips, "Shouts only - specialise for a role action", C.DIM, true)
		else
			for _, a in ipairs(def.actions) do chip(c.chips, R.ACTIONS[a].label, def.color) end
		end
	end
	if shownClass ~= cid and current and current.key == "roster" then
		clearStages()
		for _, c in ipairs(cards) do
			task.spawn(function()
				local ok, stop = pcall(Portraits.stage, c.pt.vp, c.id)
				if ok and stop then table.insert(stops, stop) end
			end)
		end
	end
	shownClass = cid
end

local function refreshRoster()
	local mine = myRole()
	local md = R.ROLES[mine]
	local mc = R.classOf(mine)
	roster.big.Text = "ASSIGNED: " .. (md and md.base and md.name or ((mc and (mc.name .. " \u{00B7} ") or "") .. (md and md.name or "-")))
	roster.big.TextColor3 = md and md.color or C.AMBER
	roster.small.Text = ("SURVIVOR RANK %d  \u{00B7}  %s"):format(rank(), player:GetAttribute("RankTitle") or P.title(rank()))
	for i, t in ipairs(tabs) do
		local on = i == classSel
		t.btn.TextColor3 = on and C.BONE or C.DIM
		t.bar.Visible = on
		t.dot.Visible = md ~= nil and md.class == t.id
	end
	for i, c in ipairs(cards) do
		if c.def then
			local locked = not R.unlocked(c.id, rank(), player:GetAttribute("ClassesUnlocked") == true)
			local isMine = c.id == mine
			c.stroke.Color = (i == cardSel) and C.AMBER or (isMine and c.def.color or C.BONE)
			c.stroke.Transparency = (i == cardSel) and 0 or (isMine and 0.2 or 0.85)
			c.stroke.Thickness = (i == cardSel or isMine) and 2 or 1
			c.card.BackgroundTransparency = (i == cardSel) and 0.15 or 0.3
			c.pt.lock.Text = locked and ("LOCKED  \u{00B7}  SURVIVOR RANK %d"):format(c.def.rank) or ""
			c.pt.shade.BackgroundTransparency = locked and 0.45 or 1
			if locked then
				c.btn.Text = ("REACH SURVIVOR RANK %d"):format(c.def.rank)
				c.btn.TextColor3 = C.RED
				c.bstroke.Transparency = 0.8
			elseif isMine then
				c.btn.Text = "ASSIGNED"
				c.btn.TextColor3 = C.AMBER
				c.bstroke.Transparency = 0.8
			else
				c.btn.Text = "ASSIGN"
				c.btn.TextColor3 = C.BONE
				c.bstroke.Transparency = 0.3
			end
		end
	end
end

local function setClass(i)
	classSel = (i - 1) % #R.CLASS_ORDER + 1
	MenuKit.sound(MenuKit.SND.click, 0.25)
	showClass()
	refreshRoster()
end
for i, t in ipairs(tabs) do t.btn.Activated:Connect(function() if classSel ~= i then cardSel = 1 setClass(i) end end) end

assign = function()
	local c = cards[cardSel]
	if busy or not c or not c.def or not request then return end
	if c.id == myRole() then setStatus(roster, ("You already serve as %s."):format(c.def.name), C.DIM) return end
	busy = true
	local okCall, ok, res = pcall(function() return request:InvokeServer("role", c.id) end)
	busy = false
	if okCall and ok then
		MenuKit.sound(MenuKit.SND.craft, 0.45)
		local cd = R.classOf(c.id)
		local label = c.def.base and c.def.name or ((cd and (cd.name .. " \u{00B7} ") or "") .. c.def.name)
		setStatus(roster, ("Assigned: %s. The duty sergeant pins your name under it."):format(label), C.GREEN)
	else
		MenuKit.sound(MenuKit.SND.click, 0.3, 0.6)
		setStatus(roster, okCall and tostring(res) or "The roster won't take your name right now.", C.RED)
	end
	refreshRoster()
end
roster.close.Activated:Connect(closePanel)

---------------------------------------------------------------------------- DAILY RATION
local ration = shell("DailyRation", "DAILY RATION  \u{00B7}  \u{914D}\u{7D66}", "One draw a day from the JGSDF ration post. Keep the streak going - miss a day and the ladder starts again at day 1.")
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
local function openRoster(part)
	local mine = myRole()
	local md = R.ROLES[mine]
	classSel = table.find(R.CLASS_ORDER, md and md.class or "Soldier") or 1
	cardSel = table.find(classRoles(R.CLASS_ORDER[classSel]), mine) or 1
	shownClass = nil
	if openPanel("DutyRoster", roster, part, refreshRoster, "roster", function() clearStages() shownClass = nil end) then
		showClass()
		refreshRoster()
	end
end
local function openRation(part) openPanel("DailyRation", ration, part, refreshRation, "ration") end
_G.OpenDutyRoster = function() openRoster(nil) end
_G.OpenDailyRation = function() openRation(nil) end
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt:GetAttribute("RosterBoard") == true then
		openRoster(prompt.Parent)
	elseif prompt:GetAttribute("RationPost") == true then
		openRation(prompt.Parent)
	end
end)

UIS.InputBegan:Connect(function(input)
	if not current then return end
	local k = input.KeyCode
	if k == Enum.KeyCode.Backspace or k == Enum.KeyCode.Escape or k == Enum.KeyCode.ButtonB then
		closePanel()
	elseif k == Enum.KeyCode.Return or k == Enum.KeyCode.KeypadEnter or k == Enum.KeyCode.ButtonA then
		if current.key == "roster" then assign() else draw() end
	elseif current.key == "roster" then
		if k == Enum.KeyCode.Right or k == Enum.KeyCode.D or k == Enum.KeyCode.DPadRight then
			cardSel = cardSel % N + 1
			MenuKit.sound(MenuKit.SND.hover, 0.15)
			refreshRoster()
		elseif k == Enum.KeyCode.Left or k == Enum.KeyCode.A or k == Enum.KeyCode.DPadLeft then
			cardSel = (cardSel - 2) % N + 1
			MenuKit.sound(MenuKit.SND.hover, 0.15)
			refreshRoster()
		elseif k == Enum.KeyCode.Down or k == Enum.KeyCode.S or k == Enum.KeyCode.DPadDown or k == Enum.KeyCode.ButtonR1 then
			setClass(classSel + 1)
		elseif k == Enum.KeyCode.Up or k == Enum.KeyCode.W or k == Enum.KeyCode.DPadUp or k == Enum.KeyCode.ButtonL1 then
			setClass(classSel - 1)
		end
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
