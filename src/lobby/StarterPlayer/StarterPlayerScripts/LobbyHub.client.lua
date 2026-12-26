-- LobbyHub (client, lobby only, Nov 21 2026): the Sanctuary's menu, laid out like an extraction-
-- shooter hub (top tabs, squad strip, raid brief + DEPLOY, character / stash, traders, tasks, the
-- camp) but built from MenuKit / KeyCapUI so it matches every other RE-style screen in the game.
--   PLAY        raid brief for Survival / Campaign, DEPLOY (Remotes.HubDeploy -> QueueService puts
--               you in that convoy's boarding box), survivor record, radio ticker
--   CHARACTER   loadout summary, what you carry, your stash (StashRequest / StashSync)
--   TRADERS     Hoshi Mart, the SDF armourer, the Purify Shrine (their own menus), the people
--   TASKS       the story so far, Chapter 1 briefing, ward files, survivor record
--   SANCTUARY   the camp: build stations, collect per-raid supplies, the radio log (CampRequest)
--   SETTINGS    the existing settings panel
-- Opens after the title screen, with [P] anywhere in the Sanctuary, from the stash chest
-- (CHARACTER) and from Capt. Arai ("Request deployment"). _G.OpenLobbyHub(tab), _G.CloseLobbyHub().

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local ProximityPromptService = game:GetService("ProximityPromptService")
local MarketplaceService = game:GetService("MarketplaceService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local PlaceConfig = require(Modules:WaitForChild("PlaceConfig"))
if not PlaceConfig.isLobby() then return end

local MenuKit = require(Modules:WaitForChild("MenuKit"))
local KeyCapUI = require(Modules:WaitForChild("KeyCapUI"))
local WardInfo = require(Modules:WaitForChild("WardInfo"))
local ItemRegistry = require(Modules:WaitForChild("ItemRegistry"))
local SanctuaryData = require(Modules:WaitForChild("SanctuaryData"))
local okGP, GamepassConfig = pcall(require, Modules:WaitForChild("GamepassConfig", 5))
local okProg, ProgMod = pcall(require, Modules:WaitForChild("Progression", 5))
local okSell, SellPrices = pcall(require, Modules:WaitForChild("SellPrices", 5))
local okCos, CosmeticCatalog = pcall(require, Modules:WaitForChild("CosmeticCatalog", 5))
local okArmUI, ArmoryUI = pcall(require, Modules:WaitForChild("ArmoryUI", 5))
local okBoxUI, LootboxUI = pcall(require, Modules:WaitForChild("LootboxUI", 5))
local okTrdUI, TradeUI = pcall(require, Modules:WaitForChild("TradeUI", 5))
local Remotes = HG:WaitForChild("Remotes")
local hubDeploy = Remotes:WaitForChild("HubDeploy", 30)
local campRequest = Remotes:WaitForChild("CampRequest", 30)
local stashRequest = Remotes:WaitForChild("StashRequest", 30)
local stashSync = Remotes:WaitForChild("StashSync", 30)
local cosmeticRemote = Remotes:WaitForChild("CosmeticRemote", 15)

-- RE theme (Nov 30 2026): the title screen's blood red replaces the tactical amber that made the
-- hub read like HUSH; primary buttons are crimson with bone text. Layout is unchanged. C is a
-- local copy, so MenuKit's shared palette (FieldMenu markers etc.) keeps its amber.
local C = table.clone(MenuKit.C)
C.AMBER = MenuKit.C.ACCENT -- in this file "AMBER" is the red accent; yen and XP use MenuKit.C.AMBER (brass)
local ACCENT_HI = Color3.fromRGB(196, 46, 40)   -- primary hover
local ACCENT_DEEP = Color3.fromRGB(128, 24, 24) -- primary face
local frame, text, new, tween = MenuKit.frame, MenuKit.text, MenuKit.new, MenuKit.tween
local fmtYen = WardInfo.formatYen
local SYM = WardInfo.Currency.symbol
local OSW = MenuKit.oswald
local GOT = MenuKit.gotham
local BTN_BG = Color3.fromRGB(44, 46, 50)
local CARD_BG = Color3.fromRGB(16, 18, 21)

-- thin spaces between letters: the tracked caps of the reference layout (Roblox has no tracking)
local function track(s)
	local out = {}
	for _, cp in utf8.codes(s) do table.insert(out, utf8.char(cp)) end
	return table.concat(out, "\u{2009}")
end

---------------------------------------------------------------------------
-- Building blocks
---------------------------------------------------------------------------
local gui, root, canvasScale = MenuKit.screen("LobbyHub", 34)
-- TextBounds are screen pixels; the 1920x1080 canvas is scaled, so divide to get canvas pixels
local function canvasX(px) return px / math.max(0.05, canvasScale.Scale) end

local function panel(parent, props)
	props.BackgroundColor3 = props.BackgroundColor3 or C.INK
	if props.BackgroundTransparency == nil then props.BackgroundTransparency = 0.16 end
	local f = frame(parent, props)
	MenuKit.stroke(f, C.LINE, 0.72)
	return f
end

local function header(parent, label, x, y, w, z)
	local h = frame(parent, { Name = "Header", Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w or 400, 22),
		BackgroundTransparency = 1, ZIndex = z or 3 })
	frame(h, { Size = UDim2.fromOffset(3, 16), Position = UDim2.fromOffset(0, 3), BackgroundColor3 = C.AMBER, ZIndex = (z or 3) + 1 })
	text(h, track(label:upper()), { font = OSW(Enum.FontWeight.Medium), size = 15, color = C.BONE, sz = UDim2.new(1, -14, 1, 0),
		pos = UDim2.fromOffset(14, 0), z = (z or 3) + 1 })
	return h
end

local function hoverable(b, stroke, base, hover)
	b.MouseEnter:Connect(function()
		if b:GetAttribute("Disabled") then return end
		MenuKit.sound(MenuKit.SND.hover, 0.12)
		tween(b, 0.12, { BackgroundTransparency = hover })
		if stroke then tween(stroke, 0.12, { Transparency = 0.3 }) end
	end)
	b.MouseLeave:Connect(function()
		tween(b, 0.18, { BackgroundTransparency = base })
		if stroke then tween(stroke, 0.18, { Transparency = 0.75 }) end
	end)
end

-- primary = crimson with bone text (DEPLOY / BUILD), otherwise the dark outlined button
local function button(parent, label, o)
	local primary = o.primary
	local b = new("TextButton", { Name = o.name or label, Text = primary and track(label:upper()) or label:upper(), AutoButtonColor = false,
		FontFace = OSW(primary and Enum.FontWeight.Bold or Enum.FontWeight.Medium), TextSize = o.size or (primary and 26 or 17),
		TextColor3 = C.BONE, BackgroundColor3 = primary and ACCENT_DEEP or BTN_BG,
		BackgroundTransparency = primary and 0 or 0.35, BorderSizePixel = 0, Size = o.sz, Position = o.pos or UDim2.new(),
		AnchorPoint = o.anchor or Vector2.zero, ZIndex = o.z or 4, Parent = parent })
	local st = MenuKit.stroke(b, primary and C.AMBER or C.BONE, 0.75)
	if primary then
		b.MouseEnter:Connect(function()
			if b:GetAttribute("Disabled") then return end
			MenuKit.sound(MenuKit.SND.hover, 0.12)
			tween(b, 0.12, { BackgroundColor3 = ACCENT_HI })
		end)
		b.MouseLeave:Connect(function() tween(b, 0.18, { BackgroundColor3 = b:GetAttribute("Disabled") and C.FAINT or ACCENT_DEEP }) end)
	else
		hoverable(b, st, 0.35, 0.1)
	end
	return b, st
end

local function setDisabled(b, off, primary)
	b:SetAttribute("Disabled", off or nil)
	b.AutoButtonColor = false
	if primary then
		b.BackgroundColor3 = off and C.FAINT or ACCENT_DEEP
		b.TextColor3 = off and C.DIM or C.BONE
	else
		b.TextTransparency = off and 0.55 or 0
	end
end

local function clear(f)
	for _, c in ipairs(f:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
end

local function itemName(id)
	local d = ItemRegistry.get(id)
	return d and d.name or id
end
local function iconBox(parent, id, size, pos, z)
	local box = frame(parent, { Size = UDim2.fromOffset(size, size), Position = pos, BackgroundColor3 = C.PANEL, BackgroundTransparency = 0.1, ZIndex = z })
	MenuKit.stroke(box, C.LINE, 0.7)
	local img = new("ImageLabel", { Size = UDim2.fromScale(0.82, 0.82), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = z + 1, Parent = box })
	local d = ItemRegistry.get(id)
	MenuKit.setIcon(img, d and d.icon or ("text:" .. tostring(id):sub(1, 6):upper()))
	return box
end

---------------------------------------------------------------------------
-- Data: carried items (_G.INVENTORY), stash (StashSync), yen / stats / camp (attributes)
---------------------------------------------------------------------------
local stash, stashSaving, stashMsg = {}, false, nil
local function carried()
	local list = {}
	for i = 1, (_G.INVENTORY_SLOTS or 15) do
		local it = (_G.INVENTORY or {})[i]
		if type(it) == "table" and it.id then table.insert(list, { slot = i, id = it.id, name = it.name or itemName(it.id), q = tonumber(it.quantity) or 1 }) end
	end
	return list
end
local function carriedCount(id)
	local n = 0
	for _, e in ipairs(carried()) do if e.id == id then n += e.q end end
	return n
end
local function stashCount(id)
	for _, e in ipairs(stash) do if e.id == id then return e.count end end
	return 0
end
local function haveTotal(id) return carriedCount(id) + stashCount(id) end
local function kitValue()
	local v = 0
	if okSell and SellPrices and SellPrices.unit then
		for _, e in ipairs(carried()) do
			local ok, u = pcall(SellPrices.unit, e.id)
			if ok and tonumber(u) then v += u * e.q end
		end
	end
	return v
end
local function stat(k) return tonumber(player:GetAttribute("Stat_" .. k)) or 0 end
local function campLevel(k) return tonumber(player:GetAttribute("Camp_" .. k)) or 0 end
local function campReady(k) return player:GetAttribute("CampReady_" .. k) == true end

---------------------------------------------------------------------------
-- Frame: top bar, squad strip, footer
---------------------------------------------------------------------------
local shade = frame(gui, { Name = "Shade", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.INK, BackgroundTransparency = 1, ZIndex = 1 })
new("UIGradient", { Parent = shade, Rotation = 0, Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(0.32, 0.75), NumberSequenceKeypoint.new(0.6, 0.6), NumberSequenceKeypoint.new(1, 0.1) }) })

-- the other tabs sit on a darker veil; PLAY leaves the Sanctuary in view behind the brief
local veil = frame(gui, { Name = "Veil", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.INK, BackgroundTransparency = 1, ZIndex = 1 })

local topBar = frame(root, { Name = "TopBar", Size = UDim2.fromOffset(1920, 92), BackgroundColor3 = C.INK, BackgroundTransparency = 1, ZIndex = 2 })
new("UIGradient", { Parent = topBar, Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(1, 0.45) }) })
frame(topBar, { Size = UDim2.new(1, -80, 0, 1), Position = UDim2.new(0, 40, 1, -1), BackgroundColor3 = C.LINE, BackgroundTransparency = 0.8, ZIndex = 3 })
-- logo starts right of Roblox's top-left menu buttons
text(topBar, track("THE LAST NOOBIAN"), { font = OSW(Enum.FontWeight.Bold), size = 22, color = C.BONE, sz = UDim2.fromOffset(330, 30), pos = UDim2.fromOffset(78, 22), z = 3 })
text(topBar, track("THE SANCTUARY"), { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.AMBER, sz = UDim2.fromOffset(330, 16), pos = UDim2.fromOffset(79, 54), z = 3 })

local TABS = { "PLAY", "CLASS", "CHARACTER", "ARMORY", "CASES", "SHOP", "TRADE", "TASKS", "SANCTUARY", "TRADERS", "SETTINGS" }
local TAB_LABEL = { CHARACTER = "STASH", SANCTUARY = "CAMP" }
-- a first-timer sees a few tabs, not all. TRADERS (walk up to them) has no button.
local ROOKIE_TABS = { PLAY = true, CLASS = true, CHARACTER = true, ARMORY = true, SHOP = true, SETTINGS = true }
local tabButtons, tabFrames, current = {}, {}, nil
local tabRow = frame(topBar, { Name = "Tabs", Position = UDim2.fromOffset(384, 0), Size = UDim2.fromOffset(1270, 92), BackgroundTransparency = 1, ZIndex = 3 })
new("UIListLayout", { Parent = tabRow, FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 18), VerticalAlignment = Enum.VerticalAlignment.Center,
	SortOrder = Enum.SortOrder.LayoutOrder })
local function setTab(name) end -- forward
for i, name in ipairs(TABS) do
	local b = new("TextButton", { Name = name, Text = track(TAB_LABEL[name] or name), AutoButtonColor = false, BackgroundTransparency = 1, LayoutOrder = i,
		FontFace = OSW(Enum.FontWeight.Bold), TextSize = 25, TextColor3 = C.DIM, AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 92), ZIndex = 4, Parent = tabRow })
	new("UIPadding", { Parent = b, PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) })
	local bar = frame(b, { Name = "Bar", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, -24), Size = UDim2.new(0, 0, 0, 3),
		BackgroundColor3 = C.AMBER, ZIndex = 5 })
	b.MouseEnter:Connect(function() if current ~= name then MenuKit.sound(MenuKit.SND.hover, 0.12) tween(b, 0.12, { TextColor3 = C.BONE }) end end)
	b.MouseLeave:Connect(function() if current ~= name then tween(b, 0.18, { TextColor3 = C.DIM }) end end)
	b.Activated:Connect(function() setTab(name) end)
	tabButtons[name] = { b = b, bar = bar }
end
local function updateTabs()
	local rookie = player:GetAttribute("Stat_Raids") == 0
	for name, t in pairs(tabButtons) do
		t.b.Visible = name ~= "TRADERS" and (not rookie or ROOKIE_TABS[name] == true)
	end
end
-- yen + prominent Close button, top right
text(topBar, "YEN", { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.DIM, sz = UDim2.fromOffset(220, 14), pos = UDim2.fromOffset(1720, 20),
	anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 3 })
local yenL = text(topBar, "", { font = OSW(Enum.FontWeight.Medium), size = 36, color = MenuKit.C.AMBER, sz = UDim2.fromOffset(220, 38),
	pos = UDim2.fromOffset(1720, 34), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 3 })
local closeTopBtn = button(topBar, "\u{00D7}  CLOSE", { name = "CloseHubBtn", sz = UDim2.fromOffset(132, 42), pos = UDim2.fromOffset(1880, 25),
	anchor = Vector2.new(1, 0), size = 16, z = 6 })

-- (Dec 26 2026) CHAT: the Roblox chat over the menu, on or off. It sits at the bottom left while the menu is open; / opens it as everywhere
local TCS, StarterGui = game:GetService("TextChatService"), game:GetService("StarterGui")
local chatBtn = button(topBar, "CHAT", { name = "ChatBtn", sz = UDim2.fromOffset(104, 42), pos = UDim2.fromOffset(1580, 25), anchor = Vector2.new(1, 0), size = 16, z = 6 })
local chatDot = frame(chatBtn, { Name = "New", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(10, 10), BackgroundColor3 = C.AMBER, ZIndex = 8, Visible = false })
local chatOn, chatWas = false, nil
_G.HUB_CHAT_TYPING = nil -- true while you write: the menu's keys stay quiet
local function showChat(on, hub) -- hub = the menu is open
	local cfg = TCS:FindFirstChildOfClass("ChatWindowConfiguration")
	if hub then
		if cfg and not chatWas then chatWas = { cfg.HorizontalAlignment, cfg.VerticalAlignment } end
		if cfg then cfg.HorizontalAlignment, cfg.VerticalAlignment = Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Bottom end
		chatDot.Visible = false
		chatBtn.BackgroundColor3 = on and ACCENT_DEEP or BTN_BG
		chatBtn.BackgroundTransparency = on and 0 or 0.35
	elseif cfg and chatWas then
		cfg.HorizontalAlignment, cfg.VerticalAlignment = chatWas[1], chatWas[2]
		chatWas = nil
	end
	pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, on) end)
	if on and hub then pcall(function() StarterGui:SetCore("ChatActive", true) end) end
end
chatBtn.Activated:Connect(function()
	chatOn = not chatOn
	MenuKit.sound(MenuKit.SND.click, 0.25)
	showChat(chatOn, true)
end)
task.spawn(function()
	local bar = TCS:WaitForChild("ChatInputBarConfiguration", 20)
	if not bar then return end
	bar:GetPropertyChangedSignal("IsFocused"):Connect(function()
		if bar.IsFocused then _G.HUB_CHAT_TYPING = true
		else task.delay(0.2, function() if not bar.IsFocused then _G.HUB_CHAT_TYPING = nil end end) end -- Enter sends the message, it does not deploy
	end)
end)
TCS.MessageReceived:Connect(function(m)
	if _G.HUB_OPEN == true and not chatOn and m.TextSource and m.TextSource.UserId ~= player.UserId then chatDot.Visible = true end
end)

-- squad strip (players standing in the same convoy box as you)
local squadRow = frame(root, { Name = "Squad", Position = UDim2.fromOffset(1880, 104), AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromOffset(980, 58),
	BackgroundTransparency = 1, ZIndex = 3 })
new("UIListLayout", { Parent = squadRow, FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right,
	Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Center })
text(squadRow, track("SQUAD"), { font = GOT(Enum.FontWeight.Bold), size = 12, color = C.DIM, sz = UDim2.fromOffset(70, 58), x = Enum.TextXAlignment.Right, z = 4 }).LayoutOrder = 0
local squadSlots = {}
for i = 1, 4 do
	local s = frame(squadRow, { Name = "Slot" .. i, LayoutOrder = i, Size = UDim2.fromOffset(i == 1 and 230 or 170, 58), BackgroundColor3 = C.INK,
		BackgroundTransparency = 0.3, ZIndex = 4 })
	local st = MenuKit.stroke(s, i == 1 and C.AMBER or C.LINE, i == 1 and 0.2 or 0.75)
	local dot = frame(s, { Size = UDim2.fromOffset(8, 8), Position = UDim2.fromOffset(14, 15), BackgroundColor3 = C.GREEN, ZIndex = 5 })
	local nm = text(s, "", { font = GOT(Enum.FontWeight.Medium), size = 16, sz = UDim2.new(1, -40, 0, 20), pos = UDim2.fromOffset(30, 8), z = 5 })
	local sub = text(s, "", { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.DIM, sz = UDim2.new(1, -40, 0, 14), pos = UDim2.fromOffset(30, 32), z = 5 })
	local plus = text(s, "+", { font = GOT(), size = 26, color = C.DIM, sz = UDim2.fromScale(1, 1), x = Enum.TextXAlignment.Center, z = 5 })
	squadSlots[i] = { f = s, dot = dot, name = nm, sub = sub, plus = plus, stroke = st }
end

local footer = frame(root, { Name = "Footer", Position = UDim2.fromOffset(0, 1040), Size = UDim2.fromOffset(1920, 40), BackgroundTransparency = 1, ZIndex = 3 })
-- the same footer as every other screen: [TAB] BACK on the left, this page's keys on the right
local setHints, footBar = MenuKit.footer(root, {}, function() if _G.CloseLobbyHub then _G.CloseLobbyHub() end end)
footBar.Position = UDim2.fromOffset(40, 1028)
footBar.Size = UDim2.fromOffset(1840, 52)
for _, g in ipairs(footBar:GetChildren()) do if g:IsA("Frame") and g.Name ~= "Frame" then g.Position = UDim2.fromOffset(0, 9) end end

local toast = text(root, "", { font = GOT(Enum.FontWeight.Medium), size = 18, color = C.BONE, sz = UDim2.fromOffset(900, 40), pos = UDim2.fromOffset(960, 186),
	anchor = Vector2.new(0.5, 0), x = Enum.TextXAlignment.Center, z = 20, transp = 1 })
local toastBg = frame(root, { Size = UDim2.fromOffset(0, 40), Position = UDim2.fromOffset(960, 186), AnchorPoint = Vector2.new(0.5, 0), BackgroundColor3 = C.INK,
	BackgroundTransparency = 1, ZIndex = 19 })
local toastTok = 0
local function say(msg, color)
	toastTok += 1
	local tok = toastTok
	toast.Text = msg
	toast.TextColor3 = color or C.BONE
	toastBg.Size = UDim2.fromOffset(math.min(900, canvasX(toast.TextBounds.X) + 60), 40)
	toast.TextTransparency = 0
	toastBg.BackgroundTransparency = 0.2
	task.delay(3, function()
		if toastTok ~= tok then return end
		tween(toast, 0.4, { TextTransparency = 1 })
		tween(toastBg, 0.4, { BackgroundTransparency = 1 })
	end)
end

local content = frame(root, { Name = "Content", Position = UDim2.fromOffset(0, 176), Size = UDim2.fromOffset(1920, 856), BackgroundTransparency = 1, ZIndex = 2 })
for _, name in ipairs(TABS) do
	tabFrames[name] = frame(content, { Name = name, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 2 })
end

---------------------------------------------------------------------------
-- PLAY (Dec 22 2026): one question, one button. Two places to go as big pictures, a three-line kit
-- check, DEPLOY. Everything else that used to sit here has its own tab.
---------------------------------------------------------------------------
local P = tabFrames.PLAY
local MODES = { "Endless", "Campaign", "War" } -- (ops 1) three places to go, one picture each
local modeIndex = 1
local BRASS = MenuKit.C.AMBER
text(P, track("WHERE TO?"), { font = OSW(Enum.FontWeight.Bold), size = 44, sz = UDim2.fromOffset(700, 54), pos = UDim2.fromOffset(40, -66), z = 3 })

local PLACES = {
	Endless = { kind = "ENDLESS", title = "TOKOYO DEATH HIGHWAY", line = "Drive. Loot. Get out alive.", image = "rbxassetid://112943482663100" },
	Campaign = { kind = "STORY", title = "YOMIKAWA WARD", line = "One town. The only way is down.", image = "rbxassetid://136516168899277" },
	War = { kind = "WAR", title = "BATTLE FOR YOMIKAWA", line = "Two armies, and the dead in between.", image = "rbxassetid://122424184779560" },
}
local function modeKey() return MODES[modeIndex] end
local refreshPlay -- forward
local placeCards = {}
local okKit, LoadKit = pcall(function() return require(game:GetService("ReplicatedFirst"):WaitForChild("ScreenKit", 5)) end)
local function pickMode(i)
	modeIndex = i
	refreshPlay()
	if okKit and MODES[i] ~= "Endless" then -- the picture of that trip, before you leave
		local to = MODES[i] == "War" and "war" or "ward"
		if not (LoadKit.next and LoadKit.next[to]) then task.spawn(LoadKit.warm, to, false, player:GetAttribute("Nation")) end
	end
end
for i, key in ipairs(MODES) do
	local info = PLACES[key]
	local def = PlaceConfig.MODES[key] or {}
	local card = new("TextButton", { Name = key, Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundColor3 = CARD_BG, ClipsDescendants = true,
		Position = UDim2.fromOffset(40 + (i - 1) * 620, 0), Size = UDim2.fromOffset(600, 500), ZIndex = 3, Parent = P })
	local st = MenuKit.stroke(card, C.BONE, 0.8, 1)
	local img = new("ImageLabel", { Name = "Shot", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Crop, Image = info.image, ZIndex = 3, Parent = card })
	local floor = frame(card, { Name = "Floor", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 280), BackgroundColor3 = Color3.fromRGB(6, 6, 7), ZIndex = 4 })
	new("UIGradient", { Parent = floor, Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.55, 0.25), NumberSequenceKeypoint.new(1, 0.04) }) })
	text(card, track(info.kind), { font = OSW(Enum.FontWeight.Medium), size = 19, color = BRASS, sz = UDim2.fromOffset(540, 24), pos = UDim2.fromOffset(28, 334), z = 5 })
	local title = text(card, track(info.title), { font = OSW(Enum.FontWeight.Bold), size = 40, sz = UDim2.fromOffset(546, 52), pos = UDim2.fromOffset(27, 358), z = 5 })
	title.TextScaled = true
	new("UITextSizeConstraint", { MaxTextSize = 40, Parent = title })
	text(card, info.line, { font = MenuKit.typewriter(), size = 21, color = C.SOFT, sz = UDim2.fromOffset(546, 28), pos = UDim2.fromOffset(28, 416), z = 5 })
	local foot = text(card, "", { font = OSW(Enum.FontWeight.Medium), size = 18, color = C.SOFT, rich = true, sz = UDim2.fromOffset(546, 26), pos = UDim2.fromOffset(28, 454), z = 5 })
	local edge = frame(card, { Name = "Edge", Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = C.ACCENT, Visible = false, ZIndex = 6 })
	placeCards[key] = { b = card, stroke = st, img = img, foot = foot, edge = edge, def = def }
	card.MouseEnter:Connect(function() if modeKey() ~= key then MenuKit.sound(MenuKit.SND.hover, 0.14) tween(img, 0.2, { ImageTransparency = 0.25 }) end end)
	card.MouseLeave:Connect(function() if modeKey() ~= key then tween(img, 0.2, { ImageTransparency = 0.55 }) end end)
	card.Activated:Connect(function()
		MenuKit.sound(MenuKit.SND.click, 0.25)
		pickMode(i)
	end)
end

-- kit check: gun, ammo, healing
local kitBoxes = {}
for i, k in ipairs({ "GUN", "AMMO", "HEALING" }) do
	local b = frame(P, { Name = "Kit" .. k, Position = UDim2.fromOffset(40 + (i - 1) * 307, 524), Size = UDim2.fromOffset(296, 104), BackgroundColor3 = C.INK, BackgroundTransparency = 0.25, ZIndex = 3 })
	local st = MenuKit.stroke(b, C.LINE, 0.85)
	local ic = new("ImageLabel", { Name = "Icon", Position = UDim2.fromOffset(10, 12), Size = UDim2.fromOffset(80, 80), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 4, Parent = b })
	text(b, track(k), { font = OSW(Enum.FontWeight.Medium), size = 17, color = C.DIM, sz = UDim2.fromOffset(160, 22), pos = UDim2.fromOffset(100, 20), z = 4 })
	local v = text(b, "", { font = OSW(Enum.FontWeight.Bold), size = 27, sz = UDim2.fromOffset(160, 36), pos = UDim2.fromOffset(100, 44), z = 4 })
	v.TextTruncate = Enum.TextTruncate.AtEnd
	kitBoxes[k] = { b = b, stroke = st, icon = ic, v = v }
end
local okThumb, WeaponThumb = pcall(require, Modules:WaitForChild("WeaponThumb", 5))
local function kitIcon(img, id)
	if img:GetAttribute("For") == id then return end
	img:SetAttribute("For", id)
	if okThumb and WeaponThumb then
		if WeaponThumb.apply(img, id, { aspect = 1 }) then return end
		WeaponThumb.clear(img)
	end
	local d = ItemRegistry.get(id)
	MenuKit.setIcon(img, d and d.icon)
end
-- what you carry, and what the stash could fill in
local function kitCheck()
	local k = { gun = nil, gunId = nil, ammoId = nil, ammo = 0, heal = 0 }
	local wants = {}
	for _, e in ipairs(carried()) do
		local d = ItemRegistry.get(e.id)
		if d and d.isWeapon then
			if not k.gun then k.gun, k.gunId, k.ammoId = d.name, e.id, d.ammoId end
			if d.ammoId then wants[d.ammoId] = true end
		elseif d and d.canHeal then k.heal += e.q end
	end
	for id in pairs(wants) do k.ammo += carriedCount(id) end
	return k
end
local function stashPlan(k)
	local plan = {}
	local gunAmmo = k.ammoId
	if not k.gun then
		local best
		for _, e in ipairs(stash) do
			local d = ItemRegistry.get(e.id)
			if d and d.isWeapon then
				local loaded = d.ammoId and haveTotal(d.ammoId) > 0
				if not best or (loaded and not best.loaded) then best = { id = e.id, ammo = d.ammoId, loaded = loaded } end
			end
		end
		if best then table.insert(plan, best.id) gunAmmo = best.ammo end
	end
	if gunAmmo and carriedCount(gunAmmo) == 0 and stashCount(gunAmmo) > 0 then table.insert(plan, gunAmmo) end
	if k.heal == 0 then
		for _, e in ipairs(stash) do
			local d = ItemRegistry.get(e.id)
			if d and d.canHeal then table.insert(plan, e.id) break end
		end
	end
	return plan
end

local deployBtn, deployLabel = MenuKit.primary(P, "Deploy", { key = "Enter", size = 44, sz = UDim2.fromOffset(910, 104), pos = UDim2.fromOffset(970, 524), z = 4 })
local fillBtn = MenuKit.primary(P, "Fill my kit from the stash", { plain = true, key = "G", size = 22, sz = UDim2.fromOffset(910, 58), pos = UDim2.fromOffset(40, 640), z = 4 })
local deployNote = text(P, "", { size = 20, color = C.SOFT, sz = UDim2.fromOffset(910, 28), pos = UDim2.fromOffset(972, 644), z = 3 })

-- your class, under DEPLOY: a click (or C) opens the CLASS tab
do
local classRow = new("TextButton", { Name = "Class", Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundColor3 = C.INK, BackgroundTransparency = 0.25, Position = UDim2.fromOffset(970, 718), Size = UDim2.fromOffset(910, 104), ZIndex = 3, Parent = P })
local classSt = MenuKit.stroke(classRow, C.LINE, 0.85)
local classEm = new("ImageLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 12), Size = UDim2.fromOffset(80, 80), ScaleType = Enum.ScaleType.Fit, ZIndex = 4, Parent = classRow })
text(classRow, track("YOUR CLASS"), { font = OSW(Enum.FontWeight.Medium), size = 17, color = C.DIM, sz = UDim2.fromOffset(300, 22), pos = UDim2.fromOffset(118, 20), z = 4 })
local classT = text(classRow, "", { font = OSW(Enum.FontWeight.Bold), size = 32, sz = UDim2.fromOffset(560, 40), pos = UDim2.fromOffset(118, 44), z = 4 })
text(classRow, track("CHANGE"), { font = OSW(Enum.FontWeight.Medium), size = 19, color = C.SOFT, x = Enum.TextXAlignment.Right, sz = UDim2.fromOffset(160, 104), pos = UDim2.fromOffset(662, 0), z = 4 })
local classKey = frame(classRow, { Position = UDim2.fromOffset(844, 32), Size = UDim2.fromOffset(40, 40), BackgroundColor3 = C.INK, BackgroundTransparency = 0.1, ZIndex = 4 })
MenuKit.stroke(classKey, C.BONE, 0.4, 1.5)
text(classKey, "C", { font = OSW(Enum.FontWeight.Medium), size = 20, x = Enum.TextXAlignment.Center, sz = UDim2.fromScale(1, 1), z = 5 })
classRow.MouseEnter:Connect(function() MenuKit.sound(MenuKit.SND.hover, 0.14) classSt.Transparency = 0.4 end)
classRow.MouseLeave:Connect(function() classSt.Transparency = 0.85 end)
classRow.Activated:Connect(function() setTab("CLASS") end)
local RoleBook, ClassArt = require(Modules:WaitForChild("RoleData")), require(Modules:WaitForChild("Emblems"))
do -- (ops 1) the armies of the war, side against side
	local card = placeCards.War.b
	for i, n in ipairs({ "Union", "Dragon", "Sakura", "Federation" }) do
		new("ImageLabel", { Name = "Army" .. n, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(600 - 22 - (4 - i) * 62 - (i <= 2 and 22 or 0), 24), Size = UDim2.fromOffset(54, 54),
			ScaleType = Enum.ScaleType.Fit, Image = ClassArt.ID[n] or "", ZIndex = 5, Parent = card })
	end
	frame(card, { Name = "Between", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(600 - 22 - 124 - 11, 32), Size = UDim2.fromOffset(2, 38), BackgroundColor3 = C.BONE, BackgroundTransparency = 0.5, ZIndex = 5 })
end
local function refreshClass()
	local r = RoleBook.ROLES[RoleBook.resolve(player:GetAttribute("Role")) or RoleBook.DEFAULT]
	if r then classT.Text, classEm.Image = r.full, ClassArt.ID[r.nation] or "" end
end
player:GetAttributeChangedSignal("Role"):Connect(refreshClass)
refreshClass()
end

-- who you are: one line at the bottom
local nameBig = text(P, "", { font = OSW(Enum.FontWeight.Bold), size = 34, rich = true, sz = UDim2.fromOffset(910, 42), pos = UDim2.fromOffset(40, 742), z = 3 })
local xpTrack = frame(P, { Size = UDim2.fromOffset(910, 4), Position = UDim2.fromOffset(40, 790), BackgroundColor3 = C.FAINT, ZIndex = 3 })
local xpFill = frame(xpTrack, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = BRASS, ZIndex = 4 })
local statLine = text(P, "", { font = OSW(Enum.FontWeight.Medium), size = 19, color = C.DIM, sz = UDim2.fromOffset(910, 26), pos = UDim2.fromOffset(40, 802), z = 3 })

refreshPlay = function()
	local key = modeKey()
	for k, c in pairs(placeCards) do
		local on = k == key
		c.edge.Visible = on
		c.stroke.Color = on and C.ACCENT or C.BONE
		c.stroke.Thickness = on and 3 or 1
		c.stroke.Transparency = on and 0 or 0.8
		tween(c.img, 0.25, { ImageTransparency = on and 0 or 0.55 })
	end
	local best = tonumber(player:GetAttribute("BestHighwayKm")) or 0
	placeCards.Endless.foot.Text = "1 - 4 PLAYERS" .. (best > 0 and ('     \u{00B7}     YOUR BEST  <font color="#CEAE74">%.1f KM</font>'):format(best) or "     \u{00B7}     ENDLESS")
	placeCards.Campaign.foot.Text = "1 - 4 PLAYERS     \u{00B7}     " .. (player:GetAttribute("Campaign1Done") == true and '<font color="#CEAE74">FINISHED</font>' or "ABOUT 25 MINUTES")
	placeCards.War.foot.Text = "ARMY AGAINST ARMY     \u{00B7}     JOIN ANY TIME"

	local k = kitCheck()
	local function box(name, ok, value, iconId)
		local b = kitBoxes[name]
		b.v.Text = value
		b.v.TextColor3 = ok and C.BONE or C.RED
		b.stroke.Color = ok and C.LINE or C.RED
		b.stroke.Transparency = ok and 0.85 or 0.35
		b.icon.ImageTransparency = ok and 0 or 0.6
		kitIcon(b.icon, iconId)
	end
	local war = key == "War" -- the army hands out everything there
	box("GUN", war or k.gun ~= nil, war and "ARMY ISSUE" or k.gun or "NONE", not war and k.gunId or "Handgun")
	box("AMMO", war or k.ammo > 0, war and "ARMY ISSUE" or k.ammo > 0 and tostring(k.ammo) or "NONE", not war and k.ammoId or "Ammo9mm")
	box("HEALING", war or k.heal > 0, war and "ARMY ISSUE" or k.heal > 0 and ("\u{00D7} " .. k.heal) or "NONE", "GreenHerb")
	fillBtn.Visible = not war and #stashPlan(k) > 0

	local def = PlaceConfig.MODES[key] or {}
	if player:GetAttribute("QueuePad") then
		MenuKit.setLabel(deployBtn, "In the convoy")
		MenuKit.setEnabled(deployBtn, false)
		deployNote.Text = "Leaving in a moment."
	elseif def.enabled == false then
		MenuKit.setLabel(deployBtn, "Closed")
		MenuKit.setEnabled(deployBtn, false)
		deployNote.Text = "Not open yet."
	else
		MenuKit.setLabel(deployBtn, "Deploy")
		MenuKit.setEnabled(deployBtn, true)
		deployNote.Text = war and "Your class brings the gun. You cannot lose your own things." or not k.gun and "You have no gun." or "What you carry is lost if you die. What you bring back is yours."
	end
	deployNote.TextColor3 = not war and not k.gun and C.RED or C.SOFT

	local isVip = player:GetAttribute("Pass_VIP") == true
	local rank = tonumber(player:GetAttribute("Rank")) or 1
	local cTitle = tostring(player:GetAttribute("Cosmetic_TitleLabel") or "")
	local rTitle = cTitle ~= "" and cTitle or tostring(player:GetAttribute("RankTitle") or "SURVIVOR")
	local rxp, rneed = tonumber(player:GetAttribute("RankXP")) or 0, math.max(1, tonumber(player:GetAttribute("RankNeed")) or 100)
	nameBig.Text = track((player.DisplayName or player.Name):upper()) .. ('   <font color="#74767A" size="22">RANK %d  \u{00B7}  %s%s</font>'):format(rank, rTitle:upper(), isVip and rTitle:upper() ~= "SAKURA OFFICER" and "  \u{00B7}  OFFICER" or "")
	xpFill.Size = UDim2.fromScale(math.clamp(rxp / rneed, 0, 1), 1)
	local raids, ext = stat("Raids"), stat("Extracts")
	statLine.Text = raids == 0 and "Your first run. Good luck." or ("RAIDS %d     OUT ALIVE %d     KILLS %d     XP %d / %d"):format(raids, ext, stat("Kills"), rxp, rneed)
end

local filling = false
local function fillKit()
	if filling or not stashRequest then return end
	local plan = stashPlan(kitCheck())
	if #plan == 0 then return end
	filling = true
	MenuKit.sound(MenuKit.SND.click, 0.3)
	for _, id in ipairs(plan) do
		stashRequest:FireServer({ action = "withdraw", id = id })
		task.wait(0.22) -- the server takes one stash move at a time
	end
	filling = false
	task.delay(0.4, function() refreshPlay() end)
end
fillBtn.Activated:Connect(fillKit)
local function closeHub() end -- forward
local function deploy()
	if deployBtn:GetAttribute("Off") or not hubDeploy then return end
	MenuKit.sound(MenuKit.SND.click, 0.35)
	hubDeploy:FireServer(modeKey(), 1)
	closeHub()
end
deployBtn.Activated:Connect(deploy)

---------------------------------------------------------------------------
-- STASH (the CHARACTER tab), Dec 22 2026: the bag and the stash as two cases side by side. Click a
-- thing and it moves to the other side. That is the whole page.
---------------------------------------------------------------------------
local CH = tabFrames.CHARACTER
local function scroller(parent, y, h)
	local s = new("ScrollingFrame", { Position = UDim2.fromOffset(16, y), Size = UDim2.new(1, -32, 0, h), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 4, ScrollBarImageColor3 = C.LINE, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 3, Parent = parent })
	new("UIListLayout", { Parent = s, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder })
	return s
end
local function caseBox(x, title, caption)
	local head = text(CH, track(title), { font = OSW(Enum.FontWeight.Bold), size = 36, sz = UDim2.fromOffset(500, 44), pos = UDim2.fromOffset(x + 18, 0), z = 3 })
	frame(CH, { Size = UDim2.fromOffset(5, 32), Position = UDim2.fromOffset(x, 7), BackgroundColor3 = C.AMBER, ZIndex = 3 })
	text(CH, caption, { font = MenuKit.typewriter(), size = 20, color = C.SOFT, sz = UDim2.fromOffset(700, 26), pos = UDim2.fromOffset(x + 18, 46), z = 3 })
	local p = frame(CH, { Position = UDim2.fromOffset(x, 88), Size = UDim2.fromOffset(910, 640), BackgroundColor3 = Color3.fromRGB(17, 16, 15), BackgroundTransparency = 0.12, ZIndex = 2 })
	MenuKit.stroke(p, Color3.fromRGB(92, 76, 58), 0.35, 2)
	local s = new("ScrollingFrame", { Position = UDim2.fromOffset(18, 18), Size = UDim2.new(1, -26, 1, -36), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 5,
		ScrollBarImageColor3 = C.LINE, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y, ZIndex = 3, Parent = p })
	new("UIGridLayout", { CellSize = UDim2.fromOffset(164, 164), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = s })
	new("UIPadding", { PaddingTop = UDim.new(0, 2), PaddingLeft = UDim.new(0, 2), Parent = s })
	local none = text(p, "", { font = MenuKit.typewriter(), size = 22, color = C.DIM, wrap = true, x = Enum.TextXAlignment.Center, sz = UDim2.fromOffset(620, 80), pos = UDim2.fromScale(0.5, 0.45), anchor = Vector2.new(0.5, 0.5), z = 4 })
	local info = text(CH, "", { font = OSW(Enum.FontWeight.Medium), size = 21, color = C.SOFT, rich = true, sz = UDim2.fromOffset(560, 28), pos = UDim2.fromOffset(x, 742), z = 3 })
	return { panel = p, list = s, none = none, info = info, tiles = {}, head = head }
end
local bagBox = caseBox(40, "YOUR BAG", "Goes with you. Lost if you die.")
local stashBox = caseBox(970, "STASH", "Stays here. Always safe.")
local storeAllBtn = MenuKit.primary(CH, "Store all", { plain = true, key = "G", size = 20, sz = UDim2.fromOffset(300, 52), pos = UDim2.fromOffset(950, 738), anchor = Vector2.new(1, 0), z = 4 })
local fillBtn2 = MenuKit.primary(CH, "Fill my kit", { plain = true, key = "F", size = 20, sz = UDim2.fromOffset(300, 52), pos = UDim2.fromOffset(1880, 738), anchor = Vector2.new(1, 0), z = 4 })

local hoverTip = text(root, "", { font = OSW(Enum.FontWeight.Medium), size = 20, sz = UDim2.fromOffset(0, 34), z = 30 })
hoverTip.AutomaticSize = Enum.AutomaticSize.X
hoverTip.BackgroundColor3 = C.INK
hoverTip.BackgroundTransparency = 0.05
hoverTip.Visible = false
new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), Parent = hoverTip })
MenuKit.stroke(hoverTip, C.LINE, 0.7)

local moveBusy = 0
local function move(req)
	if os.clock() - moveBusy < 0.17 or not stashRequest then return end -- the server takes one move at a time
	moveBusy = os.clock()
	MenuKit.sound(MenuKit.SND.click, 0.3)
	stashRequest:FireServer(req)
end
-- entries = { { key, id, name, q, req, verb }, ... }; tiles are kept and only redrawn when they change
local function drawTiles(box, entries, minCells)
	local n = math.max(#entries, minCells or 0)
	for i = 1, math.max(n, #box.tiles) do
		local t = box.tiles[i]
		if i > n then
			if t then t.b.Visible = false end
		else
			if not t then
				local b = new("TextButton", { Name = "T" .. i, Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundColor3 = Color3.fromRGB(24, 23, 22), LayoutOrder = i, ZIndex = 4, Parent = box.list })
				local st = MenuKit.stroke(b, C.LINE, 0.86)
				local ic = new("ImageLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -6), Size = UDim2.fromScale(0.74, 0.74), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 5, Parent = b })
				local q = text(b, "", { font = OSW(Enum.FontWeight.Bold), size = 24, x = Enum.TextXAlignment.Right, anchor = Vector2.new(1, 1), pos = UDim2.new(1, -10, 1, -4), sz = UDim2.fromOffset(110, 28), z = 7 })
				q.TextStrokeTransparency = 0.4
				t = { b = b, stroke = st, icon = ic, q = q }
				box.tiles[i] = t
				b.MouseEnter:Connect(function()
					if not t.e then return end
					MenuKit.sound(MenuKit.SND.hover, 0.12)
					b.BackgroundColor3 = Color3.fromRGB(46, 42, 38)
					st.Color, st.Transparency = C.BONE, 0.3
					hoverTip.Text = t.e.name .. "    \u{2192}  " .. t.e.verb
					hoverTip.Visible = true
				end)
				b.MouseMoved:Connect(function(x, y)
					local s = canvasScale.Scale
					local o = root.AbsolutePosition
					hoverTip.Position = UDim2.fromOffset((x - o.X) / s + 18, (y - o.Y) / s + 6)
				end)
				b.MouseLeave:Connect(function()
					b.BackgroundColor3 = Color3.fromRGB(24, 23, 22)
					st.Color, st.Transparency = C.LINE, 0.86
					hoverTip.Visible = false
				end)
				b.Activated:Connect(function() if t.e then move(t.e.req) end end)
			end
			local e = entries[i]
			t.e = e
			t.b.Visible = true
			t.icon.Visible = e ~= nil
			t.q.Text = e and e.q > 1 and tostring(e.q) or ""
			if e then kitIcon(t.icon, e.id) end
		end
	end
	if #entries == 0 then hoverTip.Visible = false end
end
local function refreshViewport() end -- (the character view went with the old page)
local function refreshCharacter()
	local bag = {}
	for _, e in ipairs(carried()) do table.insert(bag, { id = e.id, name = e.name, q = e.q, req = { action = "deposit", slot = e.slot }, verb = "STASH" }) end
	drawTiles(bagBox, bag, math.min(_G.INVENTORY_SLOTS or 15, 15))
	bagBox.none.Text = ""
	bagBox.info.Text = ("%d / %d SPACES"):format(#bag, _G.INVENTORY_SLOTS or 15) .. ('     <font color="#74767A">\u{00B7}</font>     WORTH <font color="#CEAE74">%s%s</font>'):format(SYM, fmtYen(kitValue()))
	local st = {}
	for _, e in ipairs(stash) do table.insert(st, { id = e.id, name = e.name or itemName(e.id), q = e.count, req = { action = "withdraw", id = e.id }, verb = "BAG" }) end
	-- guns first, then healing, ammunition, the rest
	local function rankOf(id)
		local d = ItemRegistry.get(id) or {}
		return d.isWeapon and 1 or (d.isMelee and 2 or (d.canHeal and 3 or (id:sub(1, 4) == "Ammo" and 4 or 5)))
	end
	table.sort(st, function(a, b) local ra, rb = rankOf(a.id), rankOf(b.id) if ra ~= rb then return ra < rb end return a.name < b.name end)
	drawTiles(stashBox, st, 0)
	stashBox.none.Text = #st == 0 and "Nothing here yet.\nBring something back alive and put it in." or ""
	stashBox.info.Text = stashMsg and ('<font color="#D63A30">%s</font>'):format(tostring(stashMsg)) or (stashSaving and "" or "Not saving in this session.")
	MenuKit.setEnabled(storeAllBtn, #bag > 0)
	fillBtn2.Visible = #stashPlan(kitCheck()) > 0
end
local function storeAll()
	if storeAllBtn:GetAttribute("Off") then return end
	MenuKit.sound(MenuKit.SND.click, 0.3)
	for _, e in ipairs(carried()) do
		stashRequest:FireServer({ action = "deposit", slot = e.slot })
		task.wait(0.2)
	end
end
storeAllBtn.Activated:Connect(storeAll)
fillBtn2.Activated:Connect(fillKit)

---------------------------------------------------------------------------
-- ARMORY (3D High-Poly Weapon Skins + Lenses & Titles) & CASES (CS2 Reliquary Lootboxes)
---------------------------------------------------------------------------
local AR = tabFrames.ARMORY
local CS = tabFrames.CASES
local TR = tabFrames.TRADE
local armoryCtrl, lootboxCtrl, tradeCtrl = nil, nil, nil

local function refreshArmory()
	if armoryCtrl then
		local data = armoryCtrl.refresh()
		if lootboxCtrl then lootboxCtrl.refresh(data) end
		if tradeCtrl then tradeCtrl.refresh(data) end
	end
end

local function refreshCases()
	if armoryCtrl and lootboxCtrl then
		local data = armoryCtrl.refresh()
		lootboxCtrl.refresh(data)
	elseif lootboxCtrl then
		lootboxCtrl.refresh()
	end
end

local function refreshTrade()
	if tradeCtrl then
		local data = armoryCtrl and armoryCtrl.getState() or nil
		tradeCtrl.refresh(data)
	end
end

if okArmUI and ArmoryUI then
	armoryCtrl = ArmoryUI.mount(AR, {
		say = say,
		openCases = function() setTab("CASES") end,
		openTrade = function() setTab("TRADE") end,
		onRefreshPlay = refreshPlay,
	})
end

if okBoxUI and LootboxUI then
	lootboxCtrl = LootboxUI.mount(CS, {
		say = say,
		onCosmeticUpdate = function(data)
			if armoryCtrl then armoryCtrl.refresh(data) end
			if tradeCtrl then tradeCtrl.refresh(data) end
			refreshPlay()
		end,
	})
end

if okTrdUI and TradeUI then
	tradeCtrl = TradeUI.mount(TR, {
		say = say,
		onCosmeticUpdate = function(data)
			if armoryCtrl then armoryCtrl.refresh(data) end
			if lootboxCtrl then lootboxCtrl.refresh(data) end
			refreshPlay()
		end,
		onInviteBadge = function(count)
			local tb = tabButtons["TRADE"]
			if tb and tb.b then
				tb.b.Text = count > 0 and track(("TRADE (%d)"):format(count)) or track("TRADE")
			end
		end,
		onOpenTradeTab = function() if _G.OpenLobbyHub then _G.OpenLobbyHub("TRADE") end end,
	})
end

player:GetAttributeChangedSignal("Yen"):Connect(function()
	if isOpen and current == "ARMORY" then refreshArmory()
	elseif isOpen and current == "CASES" then refreshCases()
	elseif isOpen and current == "TRADE" then refreshTrade() end
end)

---------------------------------------------------------------------------
-- SHOP (Game Passes — Blender 3D icons + live Open Cloud / Marketplace prices)
---------------------------------------------------------------------------
local SH = tabFrames.SHOP
local shopHead = panel(SH, { Position = UDim2.fromOffset(40, 0), Size = UDim2.fromOffset(1840, 96), ZIndex = 2 })
frame(shopHead, { Size = UDim2.fromOffset(48, 3), BackgroundColor3 = C.AMBER, ZIndex = 3 })
text(shopHead, track("GAME PASSES"), { font = OSW(Enum.FontWeight.Bold), size = 34, color = C.BONE, sz = UDim2.fromOffset(600, 40), pos = UDim2.fromOffset(26, 14), z = 3 })
text(shopHead, "BUY ONCE, KEEP FOREVER. THEY WORK EVERYWHERE IN THE GAME.", { font = GOT(Enum.FontWeight.Bold), size = 12, color = C.DIM, sz = UDim2.fromOffset(900, 18), pos = UDim2.fromOffset(28, 60), z = 3 })
local shopCountL = text(shopHead, "0 / 6 ACTIVE", { font = OSW(Enum.FontWeight.Medium), size = 24, color = C.AMBER, sz = UDim2.fromOffset(300, 32), pos = UDim2.fromOffset(1812, 32), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 3 })

for _, gp in ipairs(okGP and GamepassConfig and GamepassConfig.PASSES or {}) do gp.accent = MenuKit.C.AMBER end -- one accent, not five
local shopCards = {}
local passMetaCache = {}
local function refreshShop()
	if not (okGP and GamepassConfig) then return end
	local active = 0
	for _, gp in ipairs(GamepassConfig.PASSES) do
		local owned = player:GetAttribute(gp.attr) == true
		if owned then active += 1 end
		local ui = shopCards[gp.key]
		if ui then
			ui.ownedPill.Visible = false -- the button already says it
			ui.cardStroke.Color = owned and C.LINE or gp.accent
			ui.cardStroke.Transparency = owned and 0.75 or 0.55
			if owned then
				ui.buyBtn.Text = "\u{2713}  " .. track("OWNED")
				ui.buyBtn.BackgroundColor3 = Color3.fromRGB(30, 38, 33)
				ui.buyBtn.TextColor3 = C.GREEN
				setDisabled(ui.buyBtn, true, false)
			else
				local info = passMetaCache[gp.id]
				local onSale = info and info.IsForSale == true
				local price = (info and tonumber(info.PriceInRobux)) or gp.suggestedRobux
				ui.buyBtn.Text = onSale and ("R$ " .. tostring(price) .. "  \u{00B7}  BUY") or "NOT FOR SALE YET"
				ui.buyBtn.BackgroundColor3 = onSale and ACCENT_DEEP or Color3.fromRGB(52, 54, 60)
				ui.buyBtn.TextColor3 = C.BONE
				setDisabled(ui.buyBtn, false, onSale)
			end
		end
	end
	shopCountL.Text = ("%d / %d ACTIVE"):format(active, #GamepassConfig.PASSES)
end

if okGP and GamepassConfig then
	local list = GamepassConfig.PASSES
	local cardW, cardH, gap = 600, 329, 20
	for i, gp in ipairs(list) do
		local x = 40 + ((i - 1) % 3) * (cardW + gap)
		local c = panel(SH, { Position = UDim2.fromOffset(x, 118 + math.floor((i - 1) / 3) * (cardH + gap)), Size = UDim2.fromOffset(cardW, cardH), BackgroundColor3 = Color3.fromRGB(14, 16, 20), BackgroundTransparency = 0.08, ZIndex = 2 })
		local cStroke = MenuKit.stroke(c, gp.accent, 0.55)
		frame(c, { Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = gp.accent, ZIndex = 4 })
		new("UIGradient", { Parent = c, Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(28, 30, 36), Color3.fromRGB(11, 12, 15)) })

		-- the emblem with what you get lying on it
		local artFrame = frame(c, { Position = UDim2.fromOffset(20, 24), Size = UDim2.fromOffset(212, 212), BackgroundTransparency = 1, ZIndex = 3 })
		local iconImg = new("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Crop, Image = gp.icon, ZIndex = 4, Parent = artFrame })
		new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = iconImg })
		local ownedPill = frame(artFrame, { Size = UDim2.fromOffset(86, 24), Position = UDim2.new(0.5, 0, 1, -6), AnchorPoint = Vector2.new(0.5, 1), BackgroundColor3 = Color3.fromRGB(26, 56, 36), Visible = false, ZIndex = 6 })
		MenuKit.stroke(ownedPill, C.GREEN, 0.2)
		text(ownedPill, "ACTIVE", { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.GREEN, sz = UDim2.fromScale(1, 1), x = Enum.TextXAlignment.Center, z = 7 })

		text(c, (gp.badge or gp.jp or "PASS"):upper(), { font = GOT(Enum.FontWeight.Bold), size = 11, color = gp.accent, sz = UDim2.fromOffset(324, 16), pos = UDim2.fromOffset(256, 22), z = 4 })
		text(c, track(gp.name:upper()), { font = OSW(Enum.FontWeight.Bold), size = 25, color = C.BONE, sz = UDim2.fromOffset(330, 34), pos = UDim2.fromOffset(256, 40), z = 4 })
		text(c, (gp.blurb or ""), { size = 15, color = C.SOFT, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(324, 42), pos = UDim2.fromOffset(256, 80), z = 4 })
		frame(c, { Size = UDim2.fromOffset(324, 1), Position = UDim2.fromOffset(256, 130), BackgroundColor3 = C.LINE, BackgroundTransparency = 0.78, ZIndex = 4 })
		for bi, bullet in ipairs(gp.perks or {}) do
			local by = 146 + (bi - 1) * (#gp.perks > 3 and 43 or 56)
			frame(c, { Size = UDim2.fromOffset(6, 6), Position = UDim2.fromOffset(257, by + 7), BackgroundColor3 = gp.accent, ZIndex = 4 })
			text(c, bullet, { font = GOT(Enum.FontWeight.Medium), size = 15, color = C.BONE, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(306, 54), pos = UDim2.fromOffset(274, by), z = 4 })
		end

		local buyBtn = button(c, "R$ " .. tostring(gp.suggestedRobux), { primary = true, sz = UDim2.fromOffset(212, 52), pos = UDim2.fromOffset(20, 254), size = 18, z = 5 })
		buyBtn.Activated:Connect(function()
			if player:GetAttribute(gp.attr) == true then return end
			MenuKit.sound(MenuKit.SND.click, 0.3)
			local info = passMetaCache[gp.id]
			if gp.id == 0 or (info and info.IsForSale == false) then
				say(gp.name .. " is not for sale yet.", C.AMBER)
				return
			end
			pcall(function() MarketplaceService:PromptGamePassPurchase(player, gp.id) end)
		end)
		shopCards[gp.key] = { card = c, cardStroke = cStroke, buyBtn = buyBtn, ownedPill = ownedPill }

		-- Fetch live price/sale status asynchronously
		task.spawn(function()
			local ok, info = pcall(function() return MarketplaceService:GetProductInfo(gp.id, Enum.InfoType.GamePass) end)
			if ok and type(info) == "table" then
				passMetaCache[gp.id] = info
				if isOpen and current == "SHOP" then refreshShop() end
			end
		end)
	end
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(p, passId, wasPurchased)
		if p == player and wasPurchased then
			say("Thank you. The pass is active.", C.GREEN)
			task.delay(0.5, function()
				if isOpen then refreshShop(); refreshPlay() end
			end)
		end
	end)
end

---------------------------------------------------------------------------
-- TRADERS
---------------------------------------------------------------------------
local TR = tabFrames.TRADERS
local TRADERS = {
	{ name = "HOSHI MART", jp = "\u{307B}\u{3057}\u{30DE}\u{30FC}\u{30C8}", who = "Supplies, buy and sell",
	  text = "The konbini that never closed. The army fills its shelves; you pay in yen and sell back what you drag up the hill.",
	  lines = { "Ammunition, herbs, injectors", "Sells back anything you bring", "Two machines on the market lane" }, open = "OpenVendingShop" },
	{ name = "SDF ARMOURER", jp = "\u{6B66}\u{5668}\u{6574}\u{5099}", who = "Weapon tuning",
	  text = "A bench, a vice and a corporal who has rebuilt every rifle in the company twice. Yen and scrap buy you an edge.",
	  lines = { "Damage, capacity, reload, rate of fire", "Bring the weapon and the scrap", "By the pharmacy, and in the shrine yard" }, open = "OpenGunsmith" },
	{ name = "PURIFY SHRINE", jp = "\u{7953}\u{3044}\u{306E}\u{793E}", who = "OFUDA AND ONMY\u{014C}D\u{014C}",
	  text = "The Keeper cleanses the Kegare you carry out of the ward and teaches the old rites in return.",
	  lines = { "Ofuda: lasting blessings", "Spells and their upgrades", "Kegare and tainted specimens" }, open = "OpenShrine" },
}
for i, t in ipairs(TRADERS) do
	local x = 40 + (i - 1) * 470
	local c = panel(TR, { Position = UDim2.fromOffset(x, 0), Size = UDim2.fromOffset(450, 560), ZIndex = 2 })
	frame(c, { Size = UDim2.fromOffset(40, 2), BackgroundColor3 = C.AMBER, ZIndex = 3 })
	text(c, t.jp, { font = GOT(Enum.FontWeight.Bold), size = 14, color = C.AMBER, sz = UDim2.fromOffset(400, 18), pos = UDim2.fromOffset(28, 26), z = 3 })
	text(c, track(t.name), { font = OSW(Enum.FontWeight.Bold), size = 34, sz = UDim2.fromOffset(400, 40), pos = UDim2.fromOffset(28, 46), z = 3 })
	text(c, t.who:upper(), { font = GOT(Enum.FontWeight.Bold), size = 12, color = C.DIM, sz = UDim2.fromOffset(400, 16), pos = UDim2.fromOffset(29, 92), z = 3 })
	text(c, t.text, { size = 16, color = C.SOFT, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(394, 100), pos = UDim2.fromOffset(28, 128), z = 3 })
	for j, l in ipairs(t.lines) do
		frame(c, { Size = UDim2.fromOffset(6, 6), Position = UDim2.fromOffset(30, 254 + (j - 1) * 34), BackgroundColor3 = C.AMBER, ZIndex = 3 })
		text(c, l, { font = GOT(Enum.FontWeight.Medium), size = 16, sz = UDim2.fromOffset(380, 20), pos = UDim2.fromOffset(46, 246 + (j - 1) * 34), z = 3 })
	end
	local b = button(c, "Open", { sz = UDim2.fromOffset(394, 56), pos = UDim2.fromOffset(28, 476), size = 20, z = 4 })
	b.Activated:Connect(function()
		local fn = _G[t.open]
		if not fn then return say("That trader isn't ready yet.", C.RED) end
		MenuKit.sound(MenuKit.SND.click, 0.3)
		pcall(fn, nil)
	end)
end
-- the people of the Sanctuary (talk to them in person)
local people = panel(TR, { Position = UDim2.fromOffset(1450, 0), Size = UDim2.fromOffset(430, 560), ZIndex = 2 })
frame(people, { Size = UDim2.fromOffset(40, 2), BackgroundColor3 = C.AMBER, ZIndex = 3 })
text(people, track("PEOPLE"), { font = OSW(Enum.FontWeight.Bold), size = 34, sz = UDim2.fromOffset(380, 40), pos = UDim2.fromOffset(28, 26), z = 3 })
text(people, require(game:GetService("ReplicatedStorage").HorrorGame.Modules.Keybinds).fmt("FIND THEM IN THE SANCTUARY - [E] TO TALK"), { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.DIM, sz = UDim2.fromOffset(380, 16), pos = UDim2.fromOffset(29, 72), z = 3 })
local PEOPLE = {
	{ "Capt. Arai", "2nd Company. Runs the convoy. Deployment." },
	{ "Dr. Ishida", "Clinic doctor. Treats your wounds." },
	{ "The Keeper", "Shrine keeper. Purification." },
	{ "Cpl. Nakano", "SDF medic, by the market." },
	{ "Kondo", "Hoshizora tunnel worker. Spare supplies." },
}
for i, p in ipairs(PEOPLE) do
	local y = 108 + (i - 1) * 86
	frame(people, { Size = UDim2.new(1, -56, 0, 1), Position = UDim2.fromOffset(28, y), BackgroundColor3 = C.LINE, BackgroundTransparency = 0.82, ZIndex = 3 })
	text(people, p[1]:upper(), { font = OSW(Enum.FontWeight.Medium), size = 22, sz = UDim2.fromOffset(380, 28), pos = UDim2.fromOffset(28, y + 14), z = 3 })
	text(people, p[2], { size = 15, color = C.SOFT, sz = UDim2.fromOffset(380, 20), pos = UDim2.fromOffset(28, y + 46), z = 3 })
end

---------------------------------------------------------------------------
-- TASKS
---------------------------------------------------------------------------
local TA = tabFrames.TASKS
-- (ops 1) what there is to do: the story, the road, the war. Click one and read it on the right.
local story = panel(TA, { Position = UDim2.fromOffset(40, 0), Size = UDim2.fromOffset(560, 800), ZIndex = 2 })
frame(story, { Size = UDim2.fromOffset(40, 2), BackgroundColor3 = C.AMBER, ZIndex = 3 })
text(story, track("WHAT TO DO"), { font = OSW(Enum.FontWeight.Medium), size = 24, sz = UDim2.fromOffset(500, 30), pos = UDim2.fromOffset(22, 18), z = 3 })
local taskSel = "Campaign"
local taskCards = {}
local LAST = PlaceConfig.getChapter(1)
local TASK_LIST = {
	{ tag = "2 NOVEMBER, 23:41", title = "THE FIRST NIGHT", text = "The noise of a generator brought them to the arcade. Then the whole town went dark." },
	{ key = "Campaign", tag = "STORY", title = LAST.title, text = "Light the arcade. Find the doctor's key. Follow the army's dig down to the well.", steps = LAST.steps },
	{ key = "Endless", tag = "ENDLESS", title = "TOKOYO DEATH HIGHWAY", text = "360 kilometres to the capital. Nobody has come back.", steps = {
		"Get in a truck. It seats four.",
		"Find fuel and parts. No fuel, no drive.",
		"Every 10 km there is a rest stop. It is safe there.",
		"Press [P] at a rest stop to fly home with everything you carry.",
		"The farther you get, the more your loot is worth.",
		"The capital is 360 km away. Find out what is there.",
	} },
	{ key = "War", tag = "WAR", title = "BATTLE FOR YOMIKAWA", text = "The Pact wants the harbour and the well. The Coalition wants them back.", steps = {
		"Pick a class. Your army gives you the gun and the uniform.",
		"Hold the places. Every place and every kill gives points.",
		"In an assault, take one place after the other, or hold them until the time runs out.",
		"The dead attack both sides. So do worse things.",
		"[P] changes your class. [U] and [I] call what your class can call.",
		"Spells are sealed. You cannot lose your own things.",
	} },
}
local refreshTasks -- forward
for i, ent in ipairs(TASK_LIST) do
	local open = ent.key ~= nil
	local c = new(open and "TextButton" or "Frame", { Position = UDim2.fromOffset(16, 72 + (i - 1) * 178), Size = UDim2.fromOffset(528, 166), BackgroundColor3 = C.PANEL, BackgroundTransparency = open and 0.3 or 0.5, BorderSizePixel = 0, ZIndex = 3, Parent = story })
	if open then c.Text, c.AutoButtonColor = "", false end
	local st = MenuKit.stroke(c, C.LINE, 0.8)
	text(c, track(ent.tag), { font = OSW(Enum.FontWeight.Medium), size = 17, color = open and C.AMBER or C.DIM, sz = UDim2.fromOffset(300, 22), pos = UDim2.fromOffset(20, 14), z = 4 })
	local state = text(c, open and "" or track("SEEN"), { font = OSW(Enum.FontWeight.Medium), size = 17, color = C.DIM, sz = UDim2.fromOffset(200, 22), pos = UDim2.fromOffset(508, 14), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 4 })
	text(c, track(ent.title), { font = OSW(Enum.FontWeight.Bold), size = 29, sz = UDim2.fromOffset(492, 38), pos = UDim2.fromOffset(20, 38), z = 4 })
	text(c, ent.text, { size = 18, color = C.SOFT, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(488, 72), pos = UDim2.fromOffset(20, 84), z = 4 })
	if open then
		taskCards[ent.key] = { btn = c, stroke = st, state = state, ent = ent }
		c.MouseEnter:Connect(function() MenuKit.sound(MenuKit.SND.hover, 0.14) end)
		c.Activated:Connect(function()
			MenuKit.sound(MenuKit.SND.click, 0.25)
			taskSel = ent.key
			refreshTasks()
		end)
	end
end
local brief = panel(TA, { Position = UDim2.fromOffset(620, 0), Size = UDim2.fromOffset(720, 800), ZIndex = 2 })
frame(brief, { Size = UDim2.fromOffset(40, 2), BackgroundColor3 = C.AMBER, ZIndex = 3 })
local briefHeader = text(brief, "", { font = OSW(Enum.FontWeight.Medium), size = 24, sz = UDim2.fromOffset(660, 30), pos = UDim2.fromOffset(22, 18), z = 3 })
local briefSub = text(brief, "", { font = OSW(Enum.FontWeight.Medium), size = 17, color = C.AMBER, sz = UDim2.fromOffset(670, 22), pos = UDim2.fromOffset(23, 50), z = 3 })
local briefStepsBox = frame(brief, { Position = UDim2.fromOffset(0, 88), Size = UDim2.fromOffset(720, 610), BackgroundTransparency = 1, ZIndex = 3 })
local campaignBtn = button(brief, "Go", { primary = true, sz = UDim2.fromOffset(672, 64), pos = UDim2.fromOffset(24, 712), size = 22, z = 4 })
campaignBtn.Activated:Connect(function()
	modeIndex = table.find(MODES, taskSel) or 1
	setTab("PLAY")
	refreshPlay()
end)
local record = panel(TA, { Position = UDim2.fromOffset(1360, 0), Size = UDim2.fromOffset(520, 800), ZIndex = 2 })
frame(record, { Size = UDim2.fromOffset(40, 2), BackgroundColor3 = C.AMBER, ZIndex = 3 })
text(record, track("SURVIVOR RECORD"), { font = OSW(Enum.FontWeight.Medium), size = 22, sz = UDim2.fromOffset(460, 28), pos = UDim2.fromOffset(22, 18), z = 3 })
local recRows = {}
for i, k in ipairs({ "RAIDS", "EXTRACTS", "DEATHS", "KILLS", "FILES FOUND", "SAFES OPENED" }) do
	local y = 84 + (i - 1) * 74
	frame(record, { Size = UDim2.new(1, -44, 0, 1), Position = UDim2.fromOffset(22, y), BackgroundColor3 = C.LINE, BackgroundTransparency = 0.82, ZIndex = 3 })
	text(record, track(k), { font = GOT(Enum.FontWeight.Bold), size = 12, color = C.DIM, sz = UDim2.fromOffset(300, 16), pos = UDim2.fromOffset(22, y + 14), z = 3 })
	recRows[k] = text(record, "0", { font = OSW(Enum.FontWeight.Medium), size = 30, sz = UDim2.fromOffset(300, 34), pos = UDim2.fromOffset(22, y + 30), z = 3 })
end
local filesBtn = button(record, "Read your files", { sz = UDim2.fromOffset(476, 56), pos = UDim2.fromOffset(22, 722), size = 18, z = 4 })
filesBtn.Activated:Connect(function()
	if _G.OpenFieldMenu then
		MenuKit.sound(MenuKit.SND.click, 0.3)
		pcall(_G.OpenFieldMenu, "files")
	else
		say("The file reader isn't ready.", C.RED)
	end
end)
function refreshTasks()
	recRows["RAIDS"].Text = tostring(stat("Raids"))
	recRows["EXTRACTS"].Text = tostring(stat("Extracts"))
	recRows["DEATHS"].Text = tostring(stat("Deaths"))
	recRows["KILLS"].Text = tostring(stat("Kills"))
	recRows["FILES FOUND"].Text = tostring(tonumber(player:GetAttribute("FilesFound")) or 0)
	local safes = player:GetAttribute("SafesOpened")
	recRows["SAFES OPENED"].Text = tostring(type(safes) == "string" and safes ~= "" and #string.split(safes, ",") or 0)

	-- (ops 1) the three things to do
	local best = tonumber(player:GetAttribute("BestHighwayKm")) or 0
	local done = player:GetAttribute(LAST.doneAttr) == true
	for key, card in pairs(taskCards) do
		local sel = key == taskSel
		card.stroke.Color, card.stroke.Transparency, card.stroke.Thickness = sel and C.ACCENT or C.LINE, sel and 0 or 0.8, sel and 2 or 1
		card.btn.BackgroundTransparency = sel and 0.12 or 0.34
		card.state.Text = track(key == "Campaign" and (done and "FINISHED" or "OPEN") or key == "Endless" and best > 0 and ("BEST %.1f KM"):format(best) or "OPEN")
		card.state.TextColor3 = (key == "Campaign" and done or key == "Endless" and best > 0) and C.AMBER or C.SOFT
	end
	local ent = taskCards[taskSel].ent
	briefHeader.Text = track(ent.title)
	briefSub.Text = track(taskSel == "Campaign" and ("REWARD  %s%s"):format(SYM, fmtYen(LAST.rewardYen + (done and 0 or LAST.firstClearBonus))) or taskSel == "Endless" and "YOU KEEP WHAT YOU BRING HOME" or "UNION, DRAGON NATION  AGAINST  SAKURA, FEDERATION")
	clear(briefStepsBox)
	local gap = #ent.steps > 7 and 60 or 78
	for i, s in ipairs(ent.steps) do
		local y = 6 + (i - 1) * gap
		local n = frame(briefStepsBox, { Size = UDim2.fromOffset(38, 38), Position = UDim2.fromOffset(24, y), BackgroundColor3 = C.PANEL, ZIndex = 4 })
		MenuKit.stroke(n, C.AMBER, 0.55)
		text(n, tostring(i), { font = OSW(Enum.FontWeight.Medium), size = 19, sz = UDim2.fromScale(1, 1), x = Enum.TextXAlignment.Center, z = 5 })
		text(briefStepsBox, s, { size = 20, color = C.SOFT, wrap = true, sz = UDim2.fromOffset(610, 50), pos = UDim2.fromOffset(80, y - 6), z = 4 })
	end
	campaignBtn.Text = track(taskSel == "Campaign" and "PLAY THE STORY" or taskSel == "Endless" and "TAKE THE ROAD" or "JOIN THE WAR")
end

---------------------------------------------------------------------------
-- SANCTUARY (the camp)
---------------------------------------------------------------------------
local SA = tabFrames.SANCTUARY
local stList = panel(SA, { Position = UDim2.fromOffset(40, 0), Size = UDim2.fromOffset(460, 800), ZIndex = 2 })
frame(stList, { Size = UDim2.fromOffset(40, 2), BackgroundColor3 = C.AMBER, ZIndex = 3 })
text(stList, track("STATIONS"), { font = OSW(Enum.FontWeight.Medium), size = 22, sz = UDim2.fromOffset(400, 28), pos = UDim2.fromOffset(22, 18), z = 3 })
text(stList, "THE SURVIVORS' CAMP IN THE SHRINE GROUNDS", { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.DIM, sz = UDim2.fromOffset(420, 16), pos = UDim2.fromOffset(23, 48), z = 3 })
local stRows = {}
local selStation = SanctuaryData.ORDER[1]
local detail = panel(SA, { Position = UDim2.fromOffset(520, 0), Size = UDim2.fromOffset(1360, 800), ZIndex = 2 })
local selectStation -- forward
for i, key in ipairs(SanctuaryData.ORDER) do
	local def = SanctuaryData.STATIONS[key]
	local b = new("TextButton", { Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(16, 84 + (i - 1) * 84), Size = UDim2.fromOffset(428, 74),
		BackgroundColor3 = C.PANEL, BackgroundTransparency = 0.45, BorderSizePixel = 0, ZIndex = 3, Parent = stList })
	local st = MenuKit.stroke(b, C.LINE, 0.8)
	local bar = frame(b, { Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = C.AMBER, Visible = false, ZIndex = 4 })
	text(b, def.jp, { font = GOT(Enum.FontWeight.Bold), size = 12, color = C.AMBER, sz = UDim2.fromOffset(240, 16), pos = UDim2.fromOffset(20, 12), z = 4 })
	text(b, track(def.name:upper()), { font = OSW(Enum.FontWeight.Medium), size = 22, sz = UDim2.fromOffset(260, 28), pos = UDim2.fromOffset(20, 30), z = 4 })
	local status = text(b, "", { font = GOT(Enum.FontWeight.Bold), size = 12, color = C.DIM, sz = UDim2.fromOffset(180, 16), pos = UDim2.fromOffset(410, 30),
		anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 4 })
	b.MouseEnter:Connect(function() if selStation ~= key then MenuKit.sound(MenuKit.SND.hover, 0.12) tween(b, 0.12, { BackgroundTransparency = 0.25 }) end end)
	b.MouseLeave:Connect(function() if selStation ~= key then tween(b, 0.18, { BackgroundTransparency = 0.45 }) end end)
	b.Activated:Connect(function() MenuKit.sound(MenuKit.SND.click, 0.25) selectStation(key) end)
	stRows[key] = { b = b, bar = bar, status = status, stroke = st }
end
local campNote = text(stList, "Costs come out of what you carry first, then your stash.", { size = 14, color = C.DIM, wrap = true,
	sz = UDim2.fromOffset(420, 40), pos = UDim2.fromOffset(22, 740), y = Enum.TextYAlignment.Top, z = 3 })

local busy = false
local function refreshCamp()
	for _, key in ipairs(SanctuaryData.ORDER) do
		local r = stRows[key]
		local lv = campLevel(key)
		local sel = key == selStation
		r.bar.Visible = sel
		r.b.BackgroundTransparency = sel and 0.15 or 0.45
		r.stroke.Transparency = sel and 0.5 or 0.8
		if campReady(key) then
			r.status.Text = "READY TO COLLECT"
			r.status.TextColor3 = C.AMBER
		elseif lv == 0 then
			r.status.Text = "NOT BUILT"
			r.status.TextColor3 = C.DIM
		else
			r.status.Text = ("LEVEL %d / %d"):format(lv, #SanctuaryData.STATIONS[key].levels)
			r.status.TextColor3 = C.SOFT
		end
	end
	clear(detail)
	local key = selStation
	local def = SanctuaryData.STATIONS[key]
	local lv = campLevel(key)
	local maxLv = #def.levels
	frame(detail, { Size = UDim2.fromOffset(40, 2), BackgroundColor3 = C.AMBER, ZIndex = 3 })
	-- left half: what it is, its levels
	text(detail, def.jp, { font = GOT(Enum.FontWeight.Bold), size = 14, color = C.AMBER, sz = UDim2.fromOffset(500, 18), pos = UDim2.fromOffset(32, 26), z = 3 })
	text(detail, track(def.name:upper()), { font = OSW(Enum.FontWeight.Bold), size = 44, sz = UDim2.fromOffset(560, 52), pos = UDim2.fromOffset(30, 44), z = 3 })
	for i = 1, maxLv do
		frame(detail, { Size = UDim2.fromOffset(176, 6), Position = UDim2.fromOffset(32 + (i - 1) * 184, 106), ZIndex = 3,
			BackgroundColor3 = i <= lv and C.AMBER or C.FAINT })
	end
	text(detail, lv == 0 and "NOT BUILT" or ("LEVEL %d"):format(lv), { font = GOT(Enum.FontWeight.Bold), size = 12, color = lv == 0 and C.DIM or C.AMBER,
		sz = UDim2.fromOffset(300, 16), pos = UDim2.fromOffset(32, 122), z = 3 })
	text(detail, def.blurb, { size = 16, color = C.SOFT, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(540, 64), pos = UDim2.fromOffset(32, 152), z = 3 })
	header(detail, "Levels", 32, 236, 540)
	for i, L in ipairs(def.levels) do
		local y = 272 + (i - 1) * 92
		local done = i <= lv
		local nextOne = i == lv + 1
		local mark = frame(detail, { Size = UDim2.fromOffset(28, 28), Position = UDim2.fromOffset(32, y), BackgroundColor3 = done and C.AMBER or C.PANEL, ZIndex = 3 })
		MenuKit.stroke(mark, nextOne and C.AMBER or C.LINE, nextOne and 0.2 or 0.7)
		text(mark, done and "\u{2713}" or tostring(i), { font = OSW(Enum.FontWeight.Medium), size = 15, color = done and C.BONE or C.SOFT, sz = UDim2.fromScale(1, 1),
			x = Enum.TextXAlignment.Center, z = 4 })
		text(detail, ("LEVEL %d"):format(i), { font = GOT(Enum.FontWeight.Bold), size = 12, color = nextOne and C.AMBER or C.DIM, sz = UDim2.fromOffset(200, 16),
			pos = UDim2.fromOffset(74, y + 2), z = 3 })
		text(detail, L.text, { font = GOT(Enum.FontWeight.Medium), size = 16, color = done and C.BONE or C.SOFT, wrap = true, y = Enum.TextYAlignment.Top,
			sz = UDim2.fromOffset(500, 44), pos = UDim2.fromOffset(74, y + 22), z = 3 })
		local req = SanctuaryData.requirement(key, i, campLevel("Generator"))
		if req and not done then
			text(detail, "NEEDS " .. req:upper(), { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.RED, sz = UDim2.fromOffset(300, 14),
				pos = UDim2.fromOffset(300, y + 4), z = 3 })
		end
	end
	-- right half: build / upgrade, and the station's own use
	local rx = 640
	frame(detail, { Size = UDim2.new(0, 1, 1, -60), Position = UDim2.fromOffset(rx - 24, 30), BackgroundColor3 = C.LINE, BackgroundTransparency = 0.8, ZIndex = 3 })
	local nextDef = def.levels[lv + 1]
	header(detail, nextDef and (lv == 0 and "Build" or "Upgrade") or "Built", rx, 30, 680)
	local box = frame(detail, { Position = UDim2.fromOffset(rx, 64), Size = UDim2.fromOffset(690, nextDef and 330 or 110), BackgroundColor3 = C.INK,
		BackgroundTransparency = 0.25, ZIndex = 3 })
	MenuKit.stroke(box, C.LINE, 0.75)
	if not nextDef then
		text(box, track("FULLY BUILT"), { font = OSW(Enum.FontWeight.Bold), size = 26, sz = UDim2.fromOffset(600, 32), pos = UDim2.fromOffset(24, 22), z = 4 })
		text(box, def.levels[lv].text, { size = 16, color = C.SOFT, wrap = true, sz = UDim2.fromOffset(640, 40), pos = UDim2.fromOffset(24, 60), z = 4 })
	else
		text(box, track((lv == 0 and "BUILD THE STATION" or ("UPGRADE TO LEVEL %d"):format(lv + 1))), { font = OSW(Enum.FontWeight.Bold), size = 24,
			sz = UDim2.fromOffset(600, 30), pos = UDim2.fromOffset(24, 18), z = 4 })
		text(box, "UNLOCKS", { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.DIM, sz = UDim2.fromOffset(200, 14), pos = UDim2.fromOffset(24, 58), z = 4 })
		text(box, nextDef.text, { font = GOT(Enum.FontWeight.Medium), size = 17, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(640, 44),
			pos = UDim2.fromOffset(24, 76), z = 4 })
		text(box, "COST", { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.DIM, sz = UDim2.fromOffset(200, 14), pos = UDim2.fromOffset(24, 128), z = 4 })
		local yenOk = (tonumber(player:GetAttribute("Yen")) or 0) >= nextDef.yen
		local yt = frame(box, { Size = UDim2.fromOffset(150, 96), Position = UDim2.fromOffset(24, 148), BackgroundColor3 = C.PANEL, ZIndex = 4 })
		MenuKit.stroke(yt, yenOk and C.LINE or C.RED, yenOk and 0.7 or 0.2)
		text(yt, SYM .. fmtYen(nextDef.yen), { font = OSW(Enum.FontWeight.Medium), size = 24, color = yenOk and C.BONE or C.RED, sz = UDim2.fromOffset(130, 30),
			pos = UDim2.fromOffset(12, 22), z = 5 })
		text(yt, "YEN", { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.DIM, sz = UDim2.fromOffset(130, 14), pos = UDim2.fromOffset(13, 58), z = 5 })
		local allOk = yenOk
		local ix = 184
		local ids = {}
		for id in pairs(nextDef.items) do table.insert(ids, id) end
		table.sort(ids)
		for _, id in ipairs(ids) do
			local need = nextDef.items[id]
			local have = haveTotal(id)
			local ok = have >= need
			allOk = allOk and ok
			local t = iconBox(box, id, 96, UDim2.fromOffset(ix, 148), 4)
			MenuKit.stroke(t, ok and C.LINE or C.RED, ok and 0.7 or 0.2)
			text(t, ("%d/%d"):format(math.min(have, need), need), { font = OSW(), size = 15, color = ok and C.GREEN or C.RED, sz = UDim2.fromOffset(86, 18),
				pos = UDim2.new(1, -6, 1, -4), anchor = Vector2.new(1, 1), x = Enum.TextXAlignment.Right, z = 7 })
			text(box, itemName(id):upper(), { font = GOT(Enum.FontWeight.Bold), size = 10, color = C.DIM, sz = UDim2.fromOffset(96, 14),
				pos = UDim2.fromOffset(ix, 248), x = Enum.TextXAlignment.Center, z = 4 })
			ix += 106
		end
		local req = SanctuaryData.requirement(key, lv + 1, campLevel("Generator"))
		local b = button(box, req and ("Needs " .. req) or "Build", { primary = true, sz = UDim2.fromOffset(642, 54), pos = UDim2.fromOffset(24, 266), size = 22, z = 5 })
		setDisabled(b, req ~= nil or not allOk, true)
		b.Activated:Connect(function()
			if busy or b:GetAttribute("Disabled") then return end
			busy = true
			local ok, res = campRequest:InvokeServer("build", key)
			busy = false
			if ok then
				MenuKit.sound(MenuKit.SND.craft, 0.45)
				say(("%s - level %d built."):format(def.name, res.level), C.AMBER)
				stashRequest:FireServer({ action = "refresh" })
			else
				say(tostring(res), C.RED)
			end
			task.defer(refreshCamp)
		end)
	end
	-- the station's own panel
	local y2 = nextDef and 418 or 198
	local cur = def.levels[lv]
	if key == "Radio" then
		header(detail, "Radio log", rx, y2, 680)
		local s = new("ScrollingFrame", { Position = UDim2.fromOffset(rx, y2 + 34), Size = UDim2.fromOffset(690, 760 - y2 - 34), BackgroundTransparency = 1,
			BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = C.LINE, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ZIndex = 3, Parent = detail })
		new("UIListLayout", { Parent = s, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder })
		for i, t in ipairs(SanctuaryData.TRANSMISSIONS) do
			local open = t.level <= lv
			local e = frame(s, { Size = UDim2.new(1, -10, 0, open and 96 or 44), BackgroundColor3 = C.PANEL, BackgroundTransparency = open and 0.3 or 0.6,
				LayoutOrder = i, ZIndex = 4 })
			MenuKit.stroke(e, C.LINE, 0.82)
			text(e, track(open and (t.band .. "  \u{00B7}  " .. t.time) or ("LEVEL %d  \u{00B7}  NO SIGNAL"):format(t.level)), { font = GOT(Enum.FontWeight.Bold),
				size = 11, color = open and C.RED or C.FAINT, sz = UDim2.fromOffset(640, 14), pos = UDim2.fromOffset(16, 14), z = 5 })
			if open then
				text(e, t.text, { size = 15, color = C.SOFT, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(640, 56), pos = UDim2.fromOffset(16, 34), z = 5 })
			end
		end
	elseif (cur and cur.give) or (def.levels[1] and def.levels[1].give) then
		header(detail, "After every raid", rx, y2, 680)
		local give = (cur or def.levels[1]).give
		local gx = rx
		local ids = {}
		for id in pairs(give) do table.insert(ids, id) end
		table.sort(ids)
		for _, id in ipairs(ids) do
			local t = iconBox(detail, id, 90, UDim2.fromOffset(gx, y2 + 40), 3)
			text(t, "\u{00D7}" .. give[id], { font = OSW(), size = 15, color = C.BONE, sz = UDim2.fromOffset(80, 18), pos = UDim2.new(1, -6, 1, -4),
				anchor = Vector2.new(1, 1), x = Enum.TextXAlignment.Right, z = 6 })
			gx += 100
		end
		local ready = campReady(key)
		local label = lv == 0 and "Build it first" or (ready and "Collect to stash" or "Collect again after your next raid")
		local b = button(detail, label, { sz = UDim2.fromOffset(690, 54), pos = UDim2.fromOffset(rx, y2 + 146), size = 18, z = 4 })
		setDisabled(b, not ready, false)
		if ready then
			b.BackgroundColor3 = Color3.fromRGB(70, 58, 28)
			b.TextColor3 = C.AMBER
		end
		b.Activated:Connect(function()
			if busy or b:GetAttribute("Disabled") then return end
			busy = true
			local ok, res = campRequest:InvokeServer("collect", key)
			busy = false
			if ok then
				MenuKit.sound(MenuKit.SND.craft, 0.45)
				local parts = {}
				for _, g in ipairs(res.got or {}) do table.insert(parts, ("%d %s"):format(g.q, itemName(g.id))) end
				say("To your stash: " .. table.concat(parts, ", "), C.AMBER)
				stashRequest:FireServer({ action = "refresh" })
			else
				say(tostring(res), C.RED)
			end
			task.defer(refreshCamp)
		end)
	elseif key == "Generator" then
		header(detail, "Power", rx, y2, 680)
		local pct = lv * math.floor(SanctuaryData.EXTRACT_BONUS_PER_LEVEL * 100 + 0.5)
		local t1 = frame(detail, { Position = UDim2.fromOffset(rx, y2 + 40), Size = UDim2.fromOffset(337, 130), BackgroundColor3 = C.INK, BackgroundTransparency = 0.25, ZIndex = 3 })
		MenuKit.stroke(t1, C.LINE, 0.75)
		text(t1, "LIGHTS", { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.DIM, sz = UDim2.fromOffset(300, 14), pos = UDim2.fromOffset(20, 18), z = 4 })
		text(t1, lv == 0 and "LANTERNS" or (lv == 1 and "LAMPS" or (lv == 2 and "STEADY" or "FULL POWER")), { font = OSW(Enum.FontWeight.Medium), size = 30,
			sz = UDim2.fromOffset(300, 36), pos = UDim2.fromOffset(20, 40), z = 4 })
		text(t1, lv == 0 and "Candles and oil, nothing else" or "The shrine grounds after dark", { size = 14, color = C.DIM, sz = UDim2.fromOffset(300, 18), pos = UDim2.fromOffset(20, 86), z = 4 })
		local t2 = frame(detail, { Position = UDim2.fromOffset(rx + 353, y2 + 40), Size = UDim2.fromOffset(337, 130), BackgroundColor3 = C.INK, BackgroundTransparency = 0.25, ZIndex = 3 })
		MenuKit.stroke(t2, C.LINE, 0.75)
		text(t2, "EXTRACTION PAY", { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.DIM, sz = UDim2.fromOffset(300, 14), pos = UDim2.fromOffset(20, 18), z = 4 })
		text(t2, ("+%d%%"):format(pct), { font = OSW(Enum.FontWeight.Medium), size = 30, color = pct > 0 and C.AMBER or C.BONE, sz = UDim2.fromOffset(300, 36), pos = UDim2.fromOffset(20, 40), z = 4 })
		text(t2, ("Base %s%s per extraction"):format(SYM, fmtYen(WardInfo.ExtractBonus or 0)), { size = 14, color = C.DIM, sz = UDim2.fromOffset(300, 18), pos = UDim2.fromOffset(20, 86), z = 4 })
	end
end
function selectStation(key)
	selStation = key
	refreshCamp()
end

---------------------------------------------------------------------------
-- Tabs, open / close, camera
---------------------------------------------------------------------------
local isOpen = false
-- SETTINGS (Dec 26 2026): the same list as [F1], as a page of its own
local setScroll
local function refreshSettings()
	if not setScroll then
		local F = tabFrames.SETTINGS
		text(F, track("SETTINGS"), { font = OSW(Enum.FontWeight.Bold), size = 44, sz = UDim2.fromOffset(700, 54), pos = UDim2.fromOffset(40, -66), z = 3 })
		setScroll = new("ScrollingFrame", { Name = "SettingsScroll", Position = UDim2.fromOffset(40, 0), Size = UDim2.fromOffset(1840, 836), BackgroundTransparency = 1, BorderSizePixel = 0,
			ScrollBarThickness = 9, ScrollBarImageColor3 = Color3.fromRGB(205, 192, 160), ScrollBarImageTransparency = 0.05, ScrollingDirection = Enum.ScrollingDirection.Y,
			VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar, ElasticBehavior = Enum.ElasticBehavior.Never, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 3, Parent = F })
	end
	if _G.PopulateRESettings then _G.PopulateRESettings(setScroll, false) end
	setScroll.CanvasPosition = Vector2.zero
end
local REFRESH = { SETTINGS = refreshSettings, PLAY = refreshPlay, CHARACTER = refreshCharacter, ARMORY = refreshArmory, CASES = refreshCases, TRADE = refreshTrade, SHOP = refreshShop, TASKS = refreshTasks, SANCTUARY = refreshCamp }
function setTab(name)
	if current == name then return end
	if current then
		local old = tabButtons[current]
		tween(old.b, 0.15, { TextColor3 = C.DIM })
		tween(old.bar, 0.15, { Size = UDim2.new(0, 0, 0, 3) })
		tabFrames[current].Visible = false
		if current == "ARMORY" and armoryCtrl then armoryCtrl.setVisible(false) end
		if current == "CLASS" and _G.DutyRosterEmbed then _G.DutyRosterEmbed(nil) end
		if current == "CASES" and lootboxCtrl then lootboxCtrl.onHide() end
	end
	current = name
	_G.HUB_TAB = name
	local t = tabButtons[name]
	tween(t.b, 0.15, { TextColor3 = C.BONE })
	tween(t.bar, 0.25, { Size = UDim2.new(1, 0, 0, 3) }, Enum.EasingStyle.Quart)
	tween(veil, 0.3, { BackgroundTransparency = name == "PLAY" and 0.5 or (name == "CLASS" or name == "SETTINGS") and 0.12 or 0.38 })
	setHints(name == "PLAY" and { { "A/D", "Where" }, { "Enter", "Deploy" }, { "F1", "Settings", function() setTab("SETTINGS") end } }
		or name == "CLASS" and { { "A/D", "Nation" }, { "1-7", "Class" }, { "F", "Uniform on / off" } }
		or name == "SETTINGS" and {}
		or { { "F1", "Settings", function() setTab("SETTINGS") end } })
	local f = tabFrames[name]
	f.Visible = true
	f.Position = UDim2.fromOffset(0, 12)
	tween(f, 0.3, { Position = UDim2.fromOffset(0, 0) }, Enum.EasingStyle.Quint)
	if name == "CHARACTER" then
		refreshViewport()
		if stashRequest then stashRequest:FireServer({ action = "refresh" }) end
	end
	if name == "ARMORY" and armoryCtrl then armoryCtrl.setVisible(true) end
	if name == "CLASS" and _G.DutyRosterEmbed then _G.DutyRosterEmbed(f) end
	if REFRESH[name] then REFRESH[name]() end
	MenuKit.sound(MenuKit.SND.click, 0.22)
end

local hiddenGuis = {}
-- world name tags and signs (allies, the convoy board, shop signs) would show through the panels
local hiddenTags = {}
local function hideWorldTags()
	for _, folderName in ipairs({ "Lobby", "Allies" }) do
		local f = workspace:FindFirstChild(folderName)
		for _, d in ipairs(f and f:GetDescendants() or {}) do
			-- (not the callout bubbles: the server switches those on and off itself)
			if d:IsA("BillboardGui") and d.Enabled and d.Name ~= "AllyCallout" then
				d.Enabled = false
				hiddenTags[d] = true
			end
		end
	end
end
local function showWorldTags()
	for d in pairs(hiddenTags) do if d.Parent then d.Enabled = true end end
	hiddenTags = {}
end
local dof = nil
local camT = 0
local hubCF = nil
local function startCamera()
	camT = 0
	hubCF = nil
	RunService:BindToRenderStep("LobbyHubCam", Enum.RenderPriority.Camera.Value + 5, function(dt)
		if not isOpen then return end
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if not hrp then return end
		camT += dt
		camera.CameraType = Enum.CameraType.Scriptable
		local base = CFrame.new(hrp.Position) * hrp.CFrame.Rotation
		-- behind the right shoulder, the survivor on the left third, looking out past them
		local sway = Vector3.new(math.sin(camT * 0.31) * 0.25, math.sin(camT * 0.47) * 0.12, 0)
		local camOff, lookOff = Vector3.new(3.4, 1.6, 9.5), Vector3.new(3.0, 1.0, -14)
		if current == "CHARACTER" or current == "ARMORY" then camOff, lookOff = Vector3.new(-2.1, 1.2, 6.2), Vector3.new(0.4, 0.9, -4)
		elseif current == "SHOP" then camOff, lookOff = Vector3.new(4.4, 0.9, 8.2), Vector3.new(1.5, 1.5, -10)
		elseif current == "TRADERS" then camOff, lookOff = Vector3.new(7.5, 5.2, 13.5), Vector3.new(-2.0, 1.0, -12)
		elseif current == "TASKS" or current == "SANCTUARY" then camOff, lookOff = Vector3.new(-7.0, 5.6, 14.0), Vector3.new(2.0, 1.2, -14) end
		local pos = (base * CFrame.new(camOff)).Position + sway
		local look = (base * CFrame.new(lookOff)).Position
		local goal = CFrame.lookAt(pos, look)
		-- our own smoothed state: the gameplay camera writes camera.CFrame every frame before us
		hubCF = hubCF and hubCF:Lerp(goal, math.clamp(dt * 6, 0, 1)) or goal
		camera.CFrame = hubCF
		camera.FieldOfView = 58
	end)
end
local function stopCamera()
	pcall(function() RunService:UnbindFromRenderStep("LobbyHubCam") end)
	-- the gameplay camera (RECameraController) takes over again on the next frame
end

local refreshConn
local function openHub(tab)
	if _G.MENU_OPEN or player:GetAttribute("Mode") ~= "Lobby" or player:GetAttribute("Boarded") then return end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return end
	if isOpen then
		if tab then setTab(tab) end
		return
	end
	isOpen = true
	_G.HUB_OPEN = true
	ProximityPromptService.Enabled = false
	for _, g in ipairs(player.PlayerGui:GetChildren()) do
		if g:IsA("ScreenGui") and g ~= gui and g.Enabled and not g:GetAttribute("MenuOverlay") and g.Name ~= "Freecam" then
			g.Enabled = false
			hiddenGuis[g] = true
		end
	end
	gui.Enabled = true
	hideWorldTags()
	showChat(chatOn, true) -- only if you want to see it (the CHAT button)
	MenuKit.pushFocus("LobbyHub")
	dof = dof or new("DepthOfFieldEffect", { Name = "HubDOF", FarIntensity = 0.35, FocusDistance = 10, InFocusRadius = 8, NearIntensity = 0, Parent = camera })
	dof.Enabled = true
	startCamera()
	shade.BackgroundTransparency = 1
	tween(shade, 0.4, { BackgroundTransparency = 0 })
	topBar.Position = UDim2.fromOffset(0, -20)
	tween(topBar, 0.45, { Position = UDim2.fromOffset(0, 0) }, Enum.EasingStyle.Quint)
	updateTabs()
	stashRequest:FireServer({ action = "refresh" })
	local want = tab or "PLAY" -- [P] always opens on the same page
	current = nil
	for n, t in pairs(tabButtons) do t.b.TextColor3 = C.DIM t.bar.Size = UDim2.new(0, 0, 0, 3) tabFrames[n].Visible = false end
	setTab(want)
	MenuKit.sound(MenuKit.SND.click, 0.3)
	local lastSig = ""
	refreshConn = RunService.Heartbeat:Connect(function()
		-- live data: inventory changes, yen, squad
		local parts = {}
		for _, e in ipairs(carried()) do table.insert(parts, e.slot .. e.id .. e.q) end
		local sig = table.concat(parts, "|")
		if sig ~= lastSig then
			lastSig = sig
			if current == "CHARACTER" then refreshCharacter() end
			if current == "SANCTUARY" then refreshCamp() end
			if current == "PLAY" then refreshPlay() end
		end
		local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if player:GetAttribute("Mode") ~= "Lobby" or player:GetAttribute("Boarded") or not h or h.Health <= 0 then closeHub() end
	end)
end

function closeHub()
	if not isOpen then return end
	isOpen = false
	_G.HUB_OPEN = false
	_G.HUB_TAB = nil
	if armoryCtrl then armoryCtrl.setVisible(false) end
	if _G.DutyRosterEmbed then _G.DutyRosterEmbed(nil) end
	if lootboxCtrl then lootboxCtrl.onHide() end
	task.defer(function()
		if not isOpen then ProximityPromptService.Enabled = true end
	end)
	if refreshConn then refreshConn:Disconnect() refreshConn = nil end
	stopCamera()
	if dof then dof.Enabled = false end
	tween(shade, 0.2, { BackgroundTransparency = 1 })
	gui.Enabled = false
	for g in pairs(hiddenGuis) do if g.Parent then g.Enabled = true end end
	hiddenGuis = {}
	showWorldTags()
	showChat(true, false)
	veil.BackgroundTransparency = 1
	MenuKit.popFocus("LobbyHub")
	if _G.CloseSettings then pcall(_G.CloseSettings) end
end

_G.OpenLobbyHub = openHub
_G.CloseLobbyHub = closeHub
_G.IsLobbyHubOpen = function() return isOpen end
_G.OpenLootbox = function() openHub("CASES") end
_G.OpenArmory = function() openHub("ARMORY") end
_G.OpenTrade = function() openHub("TRADE") end

closeTopBtn.Activated:Connect(closeHub)

---------------------------------------------------------------------------
-- The next thing to do (Dec 22 2026): one red button at the top of the HUD's right column. It was
-- a small operations panel with nine controls; the hub it opens has all of those.
---------------------------------------------------------------------------
local HudLayout = require(Modules:WaitForChild("HudLayout"))
local okKB, Keybinds = pcall(require, Modules:WaitForChild("Keybinds", 5))
local miniCard = HudLayout.card(HudLayout.column("Right"), 1, nil, "OpsCard")
local miniBody = frame(miniCard, { Name = "Body", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 })
HudLayout.stack(miniBody, 8)
local miniKick = HudLayout.kicker(miniBody, "READY TO GO?", 1)
local miniDeploy, _, miniCap = MenuKit.primary(miniBody, "Deploy", { name = "MiniDeploy", key = okKB and Keybinds and Keybinds.keyName("OpsHub") or "P", size = 26, sz = UDim2.new(1, 0, 0, 58), z = 4 })
miniDeploy.LayoutOrder = 2
if miniCap then
	miniCap.Size = UDim2.fromOffset(28, 28)
	miniCap.Key.TextSize = 15
end
if okKB and Keybinds then Keybinds.Changed:Connect(function() KeyCapUI.relabel(miniCap, Keybinds.keyName("OpsHub")) end) end
local function refreshMini()
	local queued = player:GetAttribute("QueuePad") ~= nil
	MenuKit.setLabel(miniDeploy, queued and "In convoy" or "Deploy")
	MenuKit.setEnabled(miniDeploy, not queued)
end
miniDeploy.Activated:Connect(function()
	if not miniDeploy:GetAttribute("Off") then openHub("PLAY") end
end)
player:GetAttributeChangedSignal("QueuePad"):Connect(refreshMini)
refreshMini()

local miniAcc = 0
RunService.Heartbeat:Connect(function(dt)
	miniAcc += dt
	if miniAcc < 0.15 then return end
	miniAcc = 0
	local show = player:GetAttribute("Mode") == "Lobby" and not isOpen
	if show then
		for _, n in ipairs({ "VendingShop", "GunsmithMenu", "ShrineMenu", "AllyDialog", "SettingsGui", "QueuePanel" }) do
			local g = player.PlayerGui:FindFirstChild(n)
			if g and g.Enabled then show = false break end
		end
	end
	if miniCard.Visible ~= show then miniCard.Visible = show end
end)

-- keys: [P] toggles; Esc closes when nothing is open on top of the hub
local OTHER_OVERLAYS = { "VendingShop", "GunsmithMenu", "ShrineMenu", "AllyDialog" }
local function overlayOnTop()
	for _, n in ipairs(OTHER_OVERLAYS) do
		local g = player.PlayerGui:FindFirstChild(n)
		if g and g.Enabled then return true end
	end
	return _G.IsFileReaderOpen and _G.IsFileReaderOpen() or false
end
UIS.InputBegan:Connect(function(input, processed)
	if _G.HUB_CHAT_TYPING then return end
	if isOpen and input.KeyCode == Enum.KeyCode.Slash and not chatOn and not UIS:GetFocusedTextBox() then chatOn = true showChat(true, true) return end
	if require(game:GetService("ReplicatedStorage").HorrorGame.Modules.Keybinds).is(input, "OpsHub") and not processed then
		if UIS:GetFocusedTextBox() then return end
		if isOpen then
			if not overlayOnTop() then closeHub() end
		elseif not _G.OVERLAY_OPEN and not _G.FIELD_MENU_OPEN and not (_G.IsInventoryOpen and _G.IsInventoryOpen()) then
			openHub()
		end
	elseif isOpen and MenuKit.isBack(input.KeyCode) and not overlayOnTop() and not UIS:GetFocusedTextBox() then
		local sg = player.PlayerGui:FindFirstChild("SettingsGui")
		if not (sg and sg.Enabled) then closeHub() end
	elseif isOpen and current == "CHARACTER" and not overlayOnTop() and (input.KeyCode == Enum.KeyCode.G or input.KeyCode == Enum.KeyCode.F) then
		if input.KeyCode == Enum.KeyCode.G then storeAll() elseif fillBtn2.Visible then fillKit() end
	elseif isOpen and current == "PLAY" and not overlayOnTop() then
		local k = input.KeyCode
		if k == Enum.KeyCode.Return or k == Enum.KeyCode.KeypadEnter or k == Enum.KeyCode.ButtonA then deploy()
		elseif k == Enum.KeyCode.G or k == Enum.KeyCode.ButtonX then fillKit()
		elseif k == Enum.KeyCode.C then setTab("CLASS")
		elseif k == Enum.KeyCode.A or k == Enum.KeyCode.D or k == Enum.KeyCode.Left or k == Enum.KeyCode.Right or k == Enum.KeyCode.DPadLeft or k == Enum.KeyCode.DPadRight then
			MenuKit.sound(MenuKit.SND.click, 0.22)
			modeIndex = modeIndex % #MODES + 1
			refreshPlay()
		end
	end
end)

-- the stash chest opens the CHARACTER tab
ProximityPromptService.PromptTriggered:Connect(function(prompt, who)
	if who == player and prompt:GetAttribute("LobbyStash") then openHub("CHARACTER")
	elseif who == player and prompt:GetAttribute("LobbyShop") then openHub("SHOP") end
end)

-- stash data
if stashSync then
	stashSync.OnClientEvent:Connect(function(data)
		if type(data) ~= "table" then return end
		stash = data.stash or {}
		stashSaving = data.saving == true
		stashMsg = data.message
		if isOpen and current == "CHARACTER" then refreshCharacter() end
		if isOpen and current == "SANCTUARY" then refreshCamp() end
		if isOpen and current == "PLAY" then refreshPlay() end
	end)
end

-- yen, squad, radio and live attributes
local function refreshYen()
	yenL.Text = SYM .. fmtYen(tonumber(player:GetAttribute("Yen")) or 0)
end
player:GetAttributeChangedSignal("Yen"):Connect(function()
	refreshYen()
	if isOpen and current == "SANCTUARY" then refreshCamp() end
end)
refreshYen()
player.AttributeChanged:Connect(function(a)
	if not isOpen then return end
	if a:sub(1, 5) == "Camp_" or a:sub(1, 10) == "CampReady_" then
		if current == "SANCTUARY" then refreshCamp() elseif current == "PLAY" then refreshPlay() end
	elseif a == "QueuePad" and current == "PLAY" then
		refreshPlay()
	elseif a:sub(1, 5) == "Stat_" or a == "Rank" or a == "RankXP" or a == "Contracts" or a == "Campaign1Done" or a == "Campaign2Done" or a == "Campaign3Done" then
		if current == "PLAY" then refreshPlay() elseif current == "TASKS" then refreshTasks() end
	elseif a:sub(1, 5) == "Pass_" then
		if current == "SHOP" then refreshShop() elseif current == "PLAY" then refreshPlay() end
	end
end)

task.spawn(function()
	while true do
		if isOpen then
			-- squad: you plus whoever stands in the same convoy box
			local pad = player:GetAttribute("QueuePad")
			local mates = { player }
			if pad then
				for _, p in ipairs(Players:GetPlayers()) do
					if p ~= player and p:GetAttribute("QueuePad") == pad then table.insert(mates, p) end
				end
			end
			for i, s in ipairs(squadSlots) do
				local p = mates[i]
				s.dot.Visible = p ~= nil
				s.plus.Visible = p == nil
				s.name.Text = p and (p.DisplayName or p.Name) or ""
				s.sub.Text = p and (pad and "IN THE CONVOY" or (i == 1 and "SANCTUARY" or "")) or ""
				s.sub.TextColor3 = pad and C.AMBER or C.GREEN
			end
			hideWorldTags() -- callout bubbles and streamed-in signs
		end
		task.wait(0.5)
	end
end)

-- keep the camera sane if the character respawns while the hub is open
player.CharacterAdded:Connect(function()
	if isOpen then closeHub() end
end)

-- Signal server that LobbyHub GUI has finished loading so initial character spawn is gated cleanly
task.spawn(function()
	if not game:IsLoaded() then game.Loaded:Wait() end
	local lgr = Remotes:WaitForChild("LobbyGuiReady", 10)
	if lgr then lgr:FireServer() end
end)

-- (ui 2) Dec 24 2026: plain words, one look

-- (store 1) Dec 24 2026: new passes, emblems

-- (titles 1) Dec 24 2026: titles in the chat

-- (class tab 1) Dec 25 2026

-- (settings 1) Dec 26 2026
