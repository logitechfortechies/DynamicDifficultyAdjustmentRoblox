-- LobbyHub (client, lobby only, Nov 21 2026): the Sanctuary's menu, laid out like an extraction-
-- shooter hub (top tabs, squad strip, raid brief + DEPLOY, character / stash, traders, tasks, the
-- camp) but built from MenuKit / KeyCapUI so it matches every other RE-style screen in the game.
--   PLAY        raid brief for Survival / Campaign, DEPLOY (Remotes.HubDeploy -> QueueService puts
--               you in that convoy's boarding box), survivor record, radio ticker
--   CHARACTER   loadout summary, what you carry, your stash (StashRequest / StashSync)
--   TRADERS     Hoshi Mart, the JGSDF armourer, the Purify Shrine (their own menus), the people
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
C.AMBER = Color3.fromRGB(192, 44, 40) -- a touch brighter than the title bar so small red text stays legible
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

local topBar = frame(root, { Name = "TopBar", Size = UDim2.fromOffset(1920, 92), BackgroundColor3 = C.INK, BackgroundTransparency = 0.25, ZIndex = 2 })
new("UIGradient", { Parent = topBar, Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(1, 0.45) }) })
frame(topBar, { Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -1), BackgroundColor3 = C.LINE, BackgroundTransparency = 0.8, ZIndex = 3 })
-- logo starts right of Roblox's top-left menu buttons
text(topBar, track("THE LAST NOOBIAN"), { font = OSW(Enum.FontWeight.Bold), size = 22, color = C.BONE, sz = UDim2.fromOffset(330, 30), pos = UDim2.fromOffset(78, 22), z = 3 })
text(topBar, track("SANCTUARY · SHIMOKAWA WARD"), { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.AMBER, sz = UDim2.fromOffset(330, 16), pos = UDim2.fromOffset(79, 54), z = 3 })

local TABS = { "PLAY", "CHARACTER", "ARMORY", "SHOP", "TRADERS", "TASKS", "SANCTUARY", "SETTINGS" }
local tabButtons, tabFrames, current = {}, {}, nil
local tabRow = frame(topBar, { Name = "Tabs", Position = UDim2.fromOffset(396, 0), Size = UDim2.fromOffset(1220, 92), BackgroundTransparency = 1, ZIndex = 3 })
new("UIListLayout", { Parent = tabRow, FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 20), VerticalAlignment = Enum.VerticalAlignment.Center,
	SortOrder = Enum.SortOrder.LayoutOrder })
local function setTab(name) end -- forward
for i, name in ipairs(TABS) do
	local b = new("TextButton", { Name = name, Text = track(name), AutoButtonColor = false, BackgroundTransparency = 1, LayoutOrder = i,
		FontFace = OSW(Enum.FontWeight.Medium), TextSize = 19, TextColor3 = C.DIM, AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 92), ZIndex = 4, Parent = tabRow })
	new("UIPadding", { Parent = b, PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) })
	local bar = frame(b, { Name = "Bar", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, -24), Size = UDim2.new(0, 0, 0, 3),
		BackgroundColor3 = C.AMBER, ZIndex = 5 })
	b.MouseEnter:Connect(function() if current ~= name then MenuKit.sound(MenuKit.SND.hover, 0.12) tween(b, 0.12, { TextColor3 = C.BONE }) end end)
	b.MouseLeave:Connect(function() if current ~= name then tween(b, 0.18, { TextColor3 = C.DIM }) end end)
	b.Activated:Connect(function() setTab(name) end)
	tabButtons[name] = { b = b, bar = bar }
end
-- yen + prominent Close button, top right
text(topBar, "YEN", { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.DIM, sz = UDim2.fromOffset(220, 14), pos = UDim2.fromOffset(1720, 20),
	anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 3 })
local yenL = text(topBar, "", { font = OSW(Enum.FontWeight.Medium), size = 32, color = C.BONE, sz = UDim2.fromOffset(220, 38),
	pos = UDim2.fromOffset(1720, 34), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 3 })
local closeTopBtn = button(topBar, "\u{2715}  CLOSE", { name = "CloseHubBtn", sz = UDim2.fromOffset(132, 42), pos = UDim2.fromOffset(1880, 25),
	anchor = Vector2.new(1, 0), size = 16, z = 6 })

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
local footL = text(footer, "", { font = GOT(Enum.FontWeight.Medium), size = 13, color = C.DIM, sz = UDim2.fromOffset(900, 20), pos = UDim2.fromOffset(40, 10), z = 4 })
local exploreHint = KeyCapUI.hint(footer, "P", "Explore the Sanctuary", 24)
exploreHint.AnchorPoint = Vector2.new(1, 0)
exploreHint.Position = UDim2.fromOffset(1880, 8)
for _, d in ipairs(exploreHint:GetDescendants()) do if d:IsA("GuiObject") then d.ZIndex = 5 end end
local exploreBtn = new("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.fromOffset(280, 34), Position = UDim2.fromOffset(1880, 4),
	AnchorPoint = Vector2.new(1, 0), ZIndex = 6, Parent = footer })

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
-- PLAY
---------------------------------------------------------------------------
local P = tabFrames.PLAY
local MODES = { "Survival", "Campaign" }
local modeIndex = 1
local briefCol = frame(P, { Position = UDim2.fromOffset(1220, 0), Size = UDim2.fromOffset(660, 856), BackgroundTransparency = 1, ZIndex = 2 })
header(briefCol, "Raid brief", 0, 0, 400)
local squadNote = text(briefCol, "", { font = GOT(Enum.FontWeight.Bold), size = 12, color = C.DIM, sz = UDim2.fromOffset(300, 22), pos = UDim2.fromOffset(660, 0),
	anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 3 })
local card = frame(briefCol, { Position = UDim2.fromOffset(0, 34), Size = UDim2.fromOffset(660, 250), BackgroundColor3 = CARD_BG, ZIndex = 3, ClipsDescendants = true })
MenuKit.stroke(card, C.LINE, 0.7)
-- a real shot of the Ward behind the brief (the same dynamic-light shots as the loading screen,
-- Assets/Loading/ward_*.jpg), with a left-to-right shade so the title stays readable
local BRIEF_SHOTS = {
	Survival = "rbxassetid://138061105390326", -- Shimokawa General, the army convoy
	Campaign = "rbxassetid://115262813170876", -- the castle (Chapter 1 ends at its well)
}
local briefShot = new("ImageLabel", { Name = "Shot", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Crop,
	Image = BRIEF_SHOTS.Survival, ZIndex = 3, Parent = card })
local briefShade = frame(card, { Name = "Shade", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(6, 6, 7), ZIndex = 4 })
new("UIGradient", { Parent = briefShade, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3),
	NumberSequenceKeypoint.new(0.55, 0.72), NumberSequenceKeypoint.new(1, 0.92) }) })
local briefFloor = frame(card, { Name = "Floor", Size = UDim2.new(1, 0, 0, 90), Position = UDim2.new(0, 0, 1, -90), BackgroundColor3 = Color3.fromRGB(6, 6, 7), ZIndex = 4 })
new("UIGradient", { Parent = briefFloor, Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.35) }) })
local beacon = frame(card, { Size = UDim2.fromOffset(8, 8), Position = UDim2.fromOffset(632, 20), BackgroundColor3 = C.RED, ZIndex = 5 })
MenuKit.corner(beacon)
local kicker = text(card, "", { font = GOT(Enum.FontWeight.Bold), size = 13, color = C.AMBER, sz = UDim2.fromOffset(360, 26), pos = UDim2.fromOffset(30, 26), z = 5 })
local kickerBox = frame(card, { Size = UDim2.fromOffset(10, 28), Position = UDim2.fromOffset(22, 25), BackgroundColor3 = C.INK, BackgroundTransparency = 0.25, ZIndex = 4 })
MenuKit.stroke(kickerBox, C.AMBER, 0.2)
kicker:GetPropertyChangedSignal("TextBounds"):Connect(function()
	kickerBox.Size = UDim2.fromOffset(canvasX(kicker.TextBounds.X) + 18, 28)
end)
local modeTitle = text(card, "", { font = OSW(Enum.FontWeight.Bold), size = 54, sz = UDim2.fromOffset(600, 62), pos = UDim2.fromOffset(28, 120), z = 5 })
local modeMap = text(card, "", { font = GOT(Enum.FontWeight.Medium), size = 17, color = C.SOFT, sz = UDim2.fromOffset(600, 22), pos = UDim2.fromOffset(30, 184), z = 5 })
local modeLine = text(card, "", { font = OSW(), size = 14, color = C.DIM, sz = UDim2.fromOffset(600, 20), pos = UDim2.fromOffset(30, 212), z = 5 })
local nextMode = button(card, ">", { sz = UDim2.fromOffset(46, 46), pos = UDim2.fromOffset(596, 102), size = 22, z = 6 })
local modeSurvPill = button(briefCol, "Survival", { sz = UDim2.fromOffset(132, 26), pos = UDim2.fromOffset(148, -2), size = 13, z = 6 })
local modeCampPill = button(briefCol, "Campaign", { sz = UDim2.fromOffset(132, 26), pos = UDim2.fromOffset(286, -2), size = 13, z = 6 })

local function tile(parent, x, y, w, h, label)
	local t = frame(parent, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = C.INK, BackgroundTransparency = 0.3, ZIndex = 3 })
	MenuKit.stroke(t, C.LINE, 0.75)
	text(t, track(label), { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.DIM, sz = UDim2.fromOffset(w - 40, 16), pos = UDim2.fromOffset(20, 14), z = 4 })
	local v = text(t, "", { font = OSW(Enum.FontWeight.Medium), size = 24, sz = UDim2.fromOffset(w - 40, 30), pos = UDim2.fromOffset(20, 32), z = 4 })
	local s = text(t, "", { size = 14, color = C.DIM, sz = UDim2.fromOffset(w - 40, 18), pos = UDim2.fromOffset(20, 66), z = 4 })
	return v, s
end
local tPressV, tPressS = tile(briefCol, 0, 300, 322, 96, "THREAT")
local tTimeV, tTimeS = tile(briefCol, 338, 300, 322, 96, "TIME OF DAY")
local tKitV, tKitS = tile(briefCol, 0, 408, 322, 96, "KIT")
local tServV, tServS = tile(briefCol, 338, 408, 322, 96, "SERVER")
local blurb = text(briefCol, "", { size = 17, color = C.SOFT, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(660, 110), pos = UDim2.fromOffset(0, 524), z = 3 })
local deployNote = text(briefCol, "", { font = GOT(Enum.FontWeight.Bold), size = 13, color = C.SOFT, sz = UDim2.fromOffset(660, 18), pos = UDim2.fromOffset(0, 650), z = 3 })
local deployBtn = button(briefCol, "Deploy", { primary = true, sz = UDim2.fromOffset(660, 84), pos = UDim2.fromOffset(0, 676), size = 32, z = 4 })

-- left column: camp / radio / files cards
local leftCol = frame(P, { Position = UDim2.fromOffset(40, 0), Size = UDim2.fromOffset(460, 520), BackgroundTransparency = 1, ZIndex = 2 })
local function sideCard(y, title)
	local b = new("TextButton", { Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(460, 96), BackgroundColor3 = C.INK,
		BackgroundTransparency = 0.3, BorderSizePixel = 0, ZIndex = 3, Parent = leftCol })
	local st = MenuKit.stroke(b, C.LINE, 0.75)
	hoverable(b, st, 0.3, 0.12)
	frame(b, { Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = C.AMBER, BackgroundTransparency = 0.2, ZIndex = 4 })
	text(b, track(title), { font = OSW(Enum.FontWeight.Medium), size = 22, sz = UDim2.fromOffset(360, 28), pos = UDim2.fromOffset(26, 16), z = 4 })
	local sub = text(b, "", { size = 15, color = C.SOFT, sz = UDim2.fromOffset(330, 40), pos = UDim2.fromOffset(26, 46), wrap = true, y = Enum.TextYAlignment.Top, z = 4 })
	local badge = frame(b, { Size = UDim2.fromOffset(34, 34), Position = UDim2.fromOffset(406, 31), BackgroundColor3 = C.AMBER, Visible = false, ZIndex = 4 })
	local badgeT = text(badge, "!", { font = OSW(Enum.FontWeight.Bold), size = 20, color = C.BONE, sz = UDim2.fromScale(1, 1), x = Enum.TextXAlignment.Center, z = 5 })
	return b, sub, badge, badgeT
end
local campCard, campSub, campBadge = sideCard(18, "SANCTUARY")
local quickCollectBtn = button(campCard, "Collect", { primary = true, sz = UDim2.fromOffset(96, 30), pos = UDim2.fromOffset(352, 54), size = 13, z = 6 })
quickCollectBtn.Visible = false
local shopCard, shopSub, shopBadge, shopBadgeT = sideCard(124, "REQUISITIONS")
shopBadge.BackgroundColor3 = Color3.fromRGB(196, 160, 92) -- brass, not tactical yellow
local filesCard, filesSub = sideCard(230, "WARD FILES")
local talkCard, talkSub = sideCard(336, "PEOPLE")
local radioCard, radioSub = sideCard(442, "RADIO")
radioCard.Visible = false
-- Daily Contracts preview panel on PLAY
local conPanel = panel(leftCol, { Position = UDim2.fromOffset(0, 444), Size = UDim2.fromOffset(460, 178), BackgroundTransparency = 0.24, ZIndex = 3 })
frame(conPanel, { Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = C.AMBER, BackgroundTransparency = 0.2, ZIndex = 4 })
text(conPanel, track("DAILY CONTRACTS"), { font = OSW(Enum.FontWeight.Medium), size = 17, color = C.BONE, sz = UDim2.fromOffset(260, 22), pos = UDim2.fromOffset(18, 10), z = 4 })
local conVipTag = text(conPanel, "VIP 2x", { font = GOT(Enum.FontWeight.Bold), size = 11, color = Color3.fromRGB(196, 160, 92), sz = UDim2.fromOffset(90, 18), pos = UDim2.fromOffset(442, 12), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 4 })
conVipTag.Visible = false
local conList = frame(conPanel, { Position = UDim2.fromOffset(18, 38), Size = UDim2.fromOffset(424, 132), BackgroundTransparency = 1, ZIndex = 4 })
-- Subtle drifting embers on PLAY
local emberLayer = frame(P, { Name = "Embers", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 1, ClipsDescendants = true })
local embers = {}
for ei = 1, 22 do
	local sz = math.random(2, 5)
	local ef = frame(emberLayer, { Size = UDim2.fromOffset(sz, sz), Position = UDim2.fromScale(math.random(), math.random()), BackgroundColor3 = ei % 3 == 0 and Color3.fromRGB(255, 120, 60) or C.AMBER, BackgroundTransparency = 0.45 + math.random() * 0.4, ZIndex = 1 })
	MenuKit.corner(ef)
	embers[ei] = { f = ef, vy = 0.015 + math.random() * 0.03, vx = (math.random() - 0.5) * 0.014, phase = math.random() * 6.28 }
end

-- bottom left: who you are
local nameBig = text(P, "", { font = OSW(Enum.FontWeight.Bold), size = 64, sz = UDim2.fromOffset(900, 70), pos = UDim2.fromOffset(40, 640), z = 3 })
local nameSub = text(P, track("SURVIVOR"), { font = GOT(Enum.FontWeight.Bold), size = 13, color = C.AMBER, sz = UDim2.fromOffset(500, 18), pos = UDim2.fromOffset(42, 712), z = 3 })
local xpTrack = frame(P, { Size = UDim2.fromOffset(360, 4), Position = UDim2.fromOffset(42, 732), BackgroundColor3 = C.FAINT, ZIndex = 3 })
local xpFill = frame(xpTrack, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.AMBER, ZIndex = 4 })
local statLine = text(P, "", { font = OSW(), size = 16, color = C.SOFT, sz = UDim2.fromOffset(900, 22), pos = UDim2.fromOffset(42, 744), z = 3 })
local radioDot = frame(P, { Size = UDim2.fromOffset(9, 9), Position = UDim2.fromOffset(42, 786), BackgroundColor3 = C.RED, ZIndex = 3 })
local radioBand = text(P, "", { font = GOT(Enum.FontWeight.Bold), size = 13, color = C.RED, sz = UDim2.fromOffset(900, 18), pos = UDim2.fromOffset(60, 781), z = 3 })
local radioLine = text(P, "", { size = 17, color = C.SOFT, sz = UDim2.fromOffset(1100, 24), pos = UDim2.fromOffset(42, 806), z = 3, transp = 0 })

local function modeKey() return MODES[modeIndex] end
local function refreshPlay()
	local key = modeKey()
	local def = PlaceConfig.MODES[key] or {}
	briefShot.Image = BRIEF_SHOTS[key] or BRIEF_SHOTS.Survival
	kicker.Text = track((def.kicker or key):gsub("%s+", " "))
	kickerBox.Size = UDim2.fromOffset(canvasX(kicker.TextBounds.X) + 18, 28)
	modeTitle.Text = track(def.title or key:upper())
	modeMap.Text = "Shimokawa Ward  \u{00B7}  sealed quarantine zone"
	modeLine.Text = key == "Campaign" and "Story chapter  \u{00B7}  private squad  \u{00B7}  up to " .. (def.squadMax or 4)
		or "Extraction  \u{00B7}  public server  \u{00B7}  up to " .. (PlaceConfig.MATCH_SERVER_SIZE or 12) .. " survivors"
	tPressV.Text = "ADAPTS TO YOU"
	tPressS.Text = "Grows the longer you last out there"
	tTimeV.Text = "NIGHT"
	tTimeS.Text = "The ward never sees the sun"
	local v = kitValue()
	tKitV.Text = SYM .. fmtYen(v)
	tKitS.Text = v > 0 and "at stake if you die" or "you carry nothing of value"
	tServV.Text = key == "Campaign" and "PRIVATE" or "PUBLIC"
	tServS.Text = key == "Campaign" and "Only your squad" or "Other survivors can join"
	blurb.Text = def.blurb or ""
	local queued = player:GetAttribute("QueuePad")
	if queued then
		deployBtn.Text = track("IN THE CONVOY")
		setDisabled(deployBtn, true, true)
		deployNote.Text = "Step out of the boarding box to leave the squad."
	elseif def.enabled == false then
		deployBtn.Text = track("LOCKED")
		setDisabled(deployBtn, true, true)
		deployNote.Text = "Not open yet."
	else
		deployBtn.Text = "\u{2191}  " .. track("DEPLOY")
		setDisabled(deployBtn, false, true)
		deployNote.Text = key == "Campaign" and "Boards the campaign convoy in the market." or "Boards the army convoy on the north road."
	end
	-- left cards
	local built, ready = 0, 0
	for _, k in ipairs(SanctuaryData.ORDER) do
		if campLevel(k) > 0 then built += 1 end
		if campReady(k) then ready += 1 end
	end
	campSub.Text = ("%d of %d stations built%s"):format(built, #SanctuaryData.ORDER, ready > 0 and ("  \u{00B7}  %d to collect"):format(ready) or "")
	campBadge.Visible = ready > 0
	local tx = SanctuaryData.transmissionsFor(campLevel("Radio"))
	radioSub.Text = #tx > 0 and ("%d transmissions logged"):format(#tx) or "Static. Build the radio to listen in."
	filesSub.Text = ("%d found in the ward"):format(tonumber(player:GetAttribute("FilesFound")) or 0)
	talkSub.Text = "Capt. Arai, Dr. Ishida, the Keeper and the others"
	local isVip = player:GetAttribute("Pass_VIP") == true
	nameBig.Text = track((player.DisplayName or player.Name):upper()) .. (isVip and "  [VIP]" or "")
	nameBig.TextColor3 = isVip and Color3.fromRGB(255, 228, 155) or C.BONE
	local rank = tonumber(player:GetAttribute("Rank")) or 1
	local cTitle = tostring(player:GetAttribute("Cosmetic_TitleLabel") or "")
	local rTitle = cTitle ~= "" and cTitle or tostring(player:GetAttribute("RankTitle") or "SURVIVOR")
	local rxp = tonumber(player:GetAttribute("RankXP")) or 0
	local rneed = math.max(1, tonumber(player:GetAttribute("RankNeed")) or 100)
	local sqPct = tonumber(player:GetAttribute("SquadBonusPct")) or 0
	local sqTag = sqPct > 0 and (" · SQUAD +" .. sqPct .. "%") or ""
	nameSub.Text = track(("RANK %d · %s · %d/%d XP%s"):format(rank, rTitle:upper(), rxp, rneed, sqTag))
	xpFill.Size = UDim2.fromScale(math.clamp(rxp / rneed, 0, 1), 1)
	local raids, ext = stat("Raids"), stat("Extracts")
	statLine.Text = ("RAIDS %d     EXTRACTS %d     SURVIVAL %d%%     KILLS %d"):format(raids, ext, raids > 0 and math.floor(ext / raids * 100 + 0.5) or 0, stat("Kills"))
	-- Mode pills highlight
	modeSurvPill.BackgroundColor3 = key == "Survival" and C.AMBER or BTN_BG
	modeSurvPill.TextColor3 = C.BONE
	modeCampPill.BackgroundColor3 = key == "Campaign" and C.AMBER or BTN_BG
	modeCampPill.TextColor3 = C.BONE
	-- Quick-collect & Shop card
	quickCollectBtn.Visible = ready > 0
	campBadge.Visible = false
	local ownedGP = 0
	if okGP and GamepassConfig then
		for _, gp in ipairs(GamepassConfig.PASSES) do
			if player:GetAttribute(gp.attr) == true then ownedGP += 1 end
		end
		shopSub.Text = ownedGP > 0 and ("%d / %d tactical passes active"):format(ownedGP, #GamepassConfig.PASSES) or "VIP, +8 Pack, Tactical Kit, Onmyodo & Gunship"
		shopBadge.Visible = ownedGP < #GamepassConfig.PASSES
		shopBadgeT.Text = ownedGP > 0 and tostring(ownedGP) or "5"
	else
		shopSub.Text = "Special Sanctuary requisitions"
	end
	-- Daily Contracts mini-tracker
	conVipTag.Visible = isVip
	clear(conList)
	local cRaw = player:GetAttribute("Contracts")
	local cList = (okProg and ProgMod and ProgMod.decode and type(cRaw) == "string") and ProgMod.decode(cRaw) or {}
	if #cList == 0 then
		text(conList, "Deploy to the ward to receive today's contracts.", { size = 14, color = C.DIM, sz = UDim2.fromOffset(420, 24), pos = UDim2.fromOffset(0, 6), z = 5 })
	else
		for ci = 1, math.min(3, #cList) do
			local c = cList[ci]
			local def = ProgMod.BY_ID and ProgMod.BY_ID[c.id]
			if def then
				local cy = (ci - 1) * 42
				local curN = math.min(def.goal, tonumber(c.n) or 0)
				local done = c.done == true or curN >= def.goal
				text(conList, def.text:format(def.goal), { size = 14, color = done and C.GREEN or C.BONE, sz = UDim2.fromOffset(330, 18), pos = UDim2.fromOffset(0, cy), z = 5 })
				text(conList, done and "DONE" or ("%d/%d"):format(curN, def.goal), { font = OSW(Enum.FontWeight.Medium), size = 14, color = done and C.GREEN or C.AMBER, sz = UDim2.fromOffset(84, 18), pos = UDim2.fromOffset(424, cy), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 5 })
				local bar = frame(conList, { Size = UDim2.fromOffset(424, 5), Position = UDim2.fromOffset(0, cy + 23), BackgroundColor3 = C.FAINT, ZIndex = 5 })
				frame(bar, { Size = UDim2.fromScale(math.clamp(curN / math.max(1, def.goal), 0, 1), 1), BackgroundColor3 = done and C.GREEN or C.AMBER, ZIndex = 6 })
			end
		end
	end
end

local radioIdx = 0
local function cycleRadio()
	local tx = SanctuaryData.transmissionsFor(campLevel("Radio"))
	if #tx == 0 then
		radioBand.Text = track("EMERGENCY BAND 121.5")
		radioLine.Text = "...static..."
		return
	end
	radioIdx = radioIdx % #tx + 1
	local t = tx[radioIdx]
	radioBand.Text = track(t.band .. "  \u{00B7}  " .. t.time)
	radioLine.Text = t.text
	radioLine.TextTransparency = 1
	tween(radioLine, 0.8, { TextTransparency = 0.1 })
end

nextMode.Activated:Connect(function()
	MenuKit.sound(MenuKit.SND.click, 0.25)
	modeIndex = modeIndex % #MODES + 1
	refreshPlay()
end)
modeSurvPill.Activated:Connect(function()
	if modeIndex ~= 1 then MenuKit.sound(MenuKit.SND.click, 0.25); modeIndex = 1; refreshPlay() end
end)
modeCampPill.Activated:Connect(function()
	if modeIndex ~= 2 then MenuKit.sound(MenuKit.SND.click, 0.25); modeIndex = 2; refreshPlay() end
end)
quickCollectBtn.Activated:Connect(function()
	if not campRequest then return end
	MenuKit.sound(MenuKit.SND.craft, 0.45)
	local gotN = 0
	for _, k in ipairs(SanctuaryData.ORDER) do
		if campReady(k) then
			local ok = pcall(function() return campRequest:InvokeServer("collect", k) end)
			if ok then gotN += 1 end
		end
	end
	if gotN > 0 then
		say(("Collected supplies from %d Sanctuary station%s to your stash."):format(gotN, gotN == 1 and "" or "s"), C.AMBER)
		if stashRequest then stashRequest:FireServer({ action = "refresh" }) end
		task.defer(refreshPlay)
	end
end)
local function closeHub() end -- forward
deployBtn.Activated:Connect(function()
	if deployBtn:GetAttribute("Disabled") or not hubDeploy then return end
	MenuKit.sound(MenuKit.SND.click, 0.35)
	hubDeploy:FireServer(modeKey())
	closeHub()
end)

---------------------------------------------------------------------------
-- CHARACTER
---------------------------------------------------------------------------
local CH = tabFrames.CHARACTER
local function column(x, w, title, sub)
	local p = panel(CH, { Position = UDim2.fromOffset(x, 0), Size = UDim2.fromOffset(w, 800), ZIndex = 2 })
	frame(p, { Size = UDim2.fromOffset(40, 2), Position = UDim2.fromOffset(0, 0), BackgroundColor3 = C.AMBER, ZIndex = 3 })
	text(p, track(title), { font = OSW(Enum.FontWeight.Medium), size = 22, sz = UDim2.fromOffset(w - 40, 28), pos = UDim2.fromOffset(22, 18), z = 3 })
	text(p, sub, { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.DIM, sz = UDim2.fromOffset(w - 40, 16), pos = UDim2.fromOffset(23, 48), z = 3 })
	return p
end
local eqCol = column(40, 520, "EQUIPMENT", "ON YOUR BODY")
local gearCol = column(580, 640, "GEAR", "CARRIED INTO THE NEXT RAID")
local stashCol = column(1240, 640, "STASH", "EVERYTHING YOU KEEP IN THE SANCTUARY")

local viewport = new("ViewportFrame", { Position = UDim2.fromOffset(20, 78), Size = UDim2.fromOffset(480, 430), BackgroundColor3 = CARD_BG,
	BackgroundTransparency = 0.2, Ambient = Color3.fromRGB(150, 150, 160), LightColor = Color3.fromRGB(255, 236, 210), LightDirection = Vector3.new(-1, -1, -1.4),
	ZIndex = 3, Parent = eqCol })
MenuKit.stroke(viewport, C.LINE, 0.75)
local vpCam = new("Camera", { FieldOfView = 34, Parent = viewport })
viewport.CurrentCamera = vpCam
local loadoutBox = frame(eqCol, { Position = UDim2.fromOffset(20, 528), Size = UDim2.fromOffset(480, 252), BackgroundTransparency = 1, ZIndex = 3 })

local function scroller(parent, y, h)
	local s = new("ScrollingFrame", { Position = UDim2.fromOffset(16, y), Size = UDim2.new(1, -32, 0, h), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 4, ScrollBarImageColor3 = C.LINE, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 3, Parent = parent })
	new("UIListLayout", { Parent = s, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder })
	return s
end
local gearList = scroller(gearCol, 84, 650)
local stashList = scroller(stashCol, 84, 650)
local gearFoot = text(gearCol, "", { size = 14, color = C.DIM, sz = UDim2.fromOffset(600, 20), pos = UDim2.fromOffset(22, 760), z = 3 })
local stashFoot = text(stashCol, "", { size = 14, color = C.DIM, sz = UDim2.fromOffset(440, 20), pos = UDim2.fromOffset(22, 760), z = 3 })
local allToStash = button(gearCol, "All to stash", { sz = UDim2.fromOffset(150, 32), pos = UDim2.fromOffset(618, 20), anchor = Vector2.new(1, 0), size = 14, z = 4 })

local function itemRow(list, order, id, name, count, label, onClick)
	local r = frame(list, { Size = UDim2.new(1, -8, 0, 60), BackgroundColor3 = C.PANEL, BackgroundTransparency = 0.35, LayoutOrder = order, ZIndex = 4 })
	MenuKit.stroke(r, C.LINE, 0.82)
	iconBox(r, id, 48, UDim2.fromOffset(6, 6), 5)
	text(r, name, { font = GOT(Enum.FontWeight.Medium), size = 17, sz = UDim2.fromOffset(330, 22), pos = UDim2.fromOffset(68, 10), z = 5 })
	text(r, count > 1 and ("\u{00D7} " .. count) or "", { font = OSW(), size = 15, color = C.DIM, sz = UDim2.fromOffset(200, 18), pos = UDim2.fromOffset(68, 33), z = 5 })
	local b = button(r, label, { sz = UDim2.fromOffset(96, 34), pos = UDim2.new(1, -106, 0, 13), size = 14, z = 6 })
	b.Activated:Connect(function() MenuKit.sound(MenuKit.SND.click, 0.25) onClick() end)
	return r
end

local vpModel, vpYaw, vpDrag, vpLastX = nil, math.rad(20), false, 0
local vpHint = text(eqCol, "DRAG TO ROTATE 360°", { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.DIM, sz = UDim2.fromOffset(220, 16), pos = UDim2.fromOffset(486, 488), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 6 })
viewport.InputBegan:Connect(function(inp)
	if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
		vpDrag = true; vpLastX = inp.Position.X
	end
end)
UIS.InputChanged:Connect(function(inp)
	if vpDrag and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
		local dx = inp.Position.X - vpLastX
		vpLastX = inp.Position.X
		vpYaw += dx * 0.014
		if vpModel and vpModel.Parent then vpModel:PivotTo(CFrame.Angles(0, vpYaw, 0)) end
	end
end)
UIS.InputEnded:Connect(function(inp)
	if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then vpDrag = false end
end)
local function refreshViewport()
	vpModel = nil
	viewport:ClearAllChildren()
	vpCam = new("Camera", { FieldOfView = 34, Parent = viewport })
	viewport.CurrentCamera = vpCam
	local char = player.Character
	if not char then return end
	local was = char.Archivable
	char.Archivable = true
	local ok, copy = pcall(function() return char:Clone() end)
	char.Archivable = was
	if not ok or not copy then return end
	for _, d in ipairs(copy:GetDescendants()) do
		if d:IsA("BaseScript") or d:IsA("Sound") or d:IsA("BillboardGui") or d:IsA("ParticleEmitter") then d:Destroy() end
	end
	vpYaw = math.rad(20)
	copy:PivotTo(CFrame.Angles(0, vpYaw, 0))
	copy.Parent = viewport
	vpModel = copy
	vpCam.CFrame = CFrame.lookAt(Vector3.new(0, 0.5, -10.5), Vector3.new(0, 0.1, 0))
end

local function refreshCharacter()
	clear(gearList)
	clear(stashList)
	clear(loadoutBox)
	local list = carried()
	local guns, meds, ammo = {}, 0, 0
	for _, e in ipairs(list) do
		local d = ItemRegistry.get(e.id)
		if d and d.isWeapon then table.insert(guns, e.name)
		elseif d and d.canHeal then meds += e.q
		elseif e.id:sub(1, 4) == "Ammo" then ammo += e.q end
		itemRow(gearList, e.slot, e.id, e.name, e.q, "Store", function()
			stashRequest:FireServer({ action = "deposit", slot = e.slot })
		end)
	end
	if #list == 0 then
		text(gearList, "You carry nothing. Take gear from your stash, or buy it from the traders.", { size = 15, color = C.DIM, wrap = true,
			sz = UDim2.new(1, -8, 0, 44), z = 4 })
	end
	for i, e in ipairs(stash) do
		itemRow(stashList, i, e.id, e.name, e.count, "Take", function()
			stashRequest:FireServer({ action = "withdraw", id = e.id })
		end)
	end
	if #stash == 0 then
		text(stashList, "Empty. Extract with loot and store it here.", { size = 15, color = C.DIM, sz = UDim2.new(1, -8, 0, 30), z = 4 })
	end
	local slots = _G.INVENTORY_SLOTS or 15
	gearFoot.Text = ("%d / %d slots  \u{00B7}  worth %s%s"):format(#list, slots, SYM, fmtYen(kitValue()))
	stashFoot.Text = stashMsg or (stashSaving and "Saved between sessions." or "Not saving this session (Studio without API access).")
	local rows = {
		{ "WEAPONS", #guns > 0 and table.concat(guns, ", ") or "None - you'd go in empty-handed" },
		{ "MEDICAL", tostring(meds) },
		{ "AMMUNITION", tostring(ammo) .. " rounds" },
		{ "KIT VALUE", SYM .. fmtYen(kitValue()) },
	}
	for i, r in ipairs(rows) do
		local y = (i - 1) * 56
		frame(loadoutBox, { Size = UDim2.new(1, 0, 0, 1), Position = UDim2.fromOffset(0, y), BackgroundColor3 = C.LINE, BackgroundTransparency = 0.82, ZIndex = 3 })
		text(loadoutBox, track(r[1]), { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.DIM, sz = UDim2.fromOffset(160, 16), pos = UDim2.fromOffset(0, y + 10), z = 4 })
		text(loadoutBox, r[2], { font = GOT(Enum.FontWeight.Medium), size = 16, sz = UDim2.fromOffset(480, 22), pos = UDim2.fromOffset(0, y + 28), z = 4,
			color = (i == 1 and #guns == 0) and C.RED or C.BONE })
	end
end
allToStash.Activated:Connect(function()
	MenuKit.sound(MenuKit.SND.click, 0.25)
	for _, e in ipairs(carried()) do
		stashRequest:FireServer({ action = "deposit", slot = e.slot })
		task.wait(0.2)
	end
end)

---------------------------------------------------------------------------
-- ARMORY (Endgame Yen Sinks: Weapon Skins, Flashlight Lenses, Survivor Titles)
---------------------------------------------------------------------------
local AR = tabFrames.ARMORY
local armoryHead = panel(AR, { Position = UDim2.fromOffset(40, 0), Size = UDim2.fromOffset(1840, 96), ZIndex = 2 })
frame(armoryHead, { Size = UDim2.fromOffset(48, 3), BackgroundColor3 = C.AMBER, ZIndex = 3 })
text(armoryHead, track("ARMORY & VANITY"), { font = OSW(Enum.FontWeight.Bold), size = 34, color = C.BONE, sz = UDim2.fromOffset(600, 40), pos = UDim2.fromOffset(26, 14), z = 3 })
text(armoryHead, "ENDGAME YEN UNLOCKS  \u{00B7}  SAVED PERMANENTLY ACROSS SANCTUARY & SHIMOKAWA WARD", { font = GOT(Enum.FontWeight.Bold), size = 12, color = C.DIM, sz = UDim2.fromOffset(920, 18), pos = UDim2.fromOffset(28, 60), z = 3 })
local armoryEquippedL = text(armoryHead, "", { font = OSW(Enum.FontWeight.Medium), size = 18, color = C.AMBER, sz = UDim2.fromOffset(720, 32), pos = UDim2.fromOffset(1812, 32), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 3 })

local cosState = { owned = {}, equipped = {} }
local armoryScrollers = {}
local armoryBusy = false

local function refreshArmory()
	if not (okCos and CosmeticCatalog) then return end
	if cosmeticRemote then
		local ok, res = pcall(function() return cosmeticRemote:InvokeServer("get") end)
		if ok and type(res) == "table" and type(res.data) == "table" then
			cosState = res.data
		end
	end
	local yenNow = tonumber(player:GetAttribute("Yen")) or 0
	local eqSkin  = (cosState.equipped and cosState.equipped.WeaponSkins) or tostring(player:GetAttribute("Cosmetic_WeaponSkin") or "Standard")
	local eqFlash = (cosState.equipped and cosState.equipped.FlashlightLenses) or tostring(player:GetAttribute("Cosmetic_Flashlight") or "White")
	local eqTitle = (cosState.equipped and cosState.equipped.SurvivorTitles) or tostring(player:GetAttribute("Cosmetic_Title") or "Default")
	local skD = CosmeticCatalog.get("WeaponSkins", eqSkin)
	local flD = CosmeticCatalog.get("FlashlightLenses", eqFlash)
	local tiD = CosmeticCatalog.get("SurvivorTitles", eqTitle)
	armoryEquippedL.Text = ("SKIN: %s   \u{00B7}   LENS: %s   \u{00B7}   TITLE: %s"):format(
		(skD and skD.name or "Issue Matte"):upper(),
		(flD and flD.name or "Standard Halogen"):upper(),
		(tiD and tiD.name or "Rank Title"):upper()
	)

	for _, cat in ipairs(CosmeticCatalog.CATEGORIES) do
		local sc = armoryScrollers[cat]
		if sc then
			clear(sc)
			local ownedCat = (cosState.owned and cosState.owned[cat]) or {}
			local eqId = (cosState.equipped and cosState.equipped[cat]) or CosmeticCatalog.DEFAULTS[cat]
			for idx, item in ipairs(CosmeticCatalog.ITEMS[cat]) do
				local isFreeUnlock = item.freeAttr and player:GetAttribute(item.freeAttr) == true
				local owned = (ownedCat[item.id] == true) or (item.price == 0) or isFreeUnlock
				local equipped = (eqId == item.id)

				local row = frame(sc, { Size = UDim2.new(1, -8, 0, 92), BackgroundColor3 = equipped and Color3.fromRGB(24, 24, 20) or C.PANEL, BackgroundTransparency = equipped and 0.12 or 0.3, LayoutOrder = idx, ZIndex = 4 })
				MenuKit.stroke(row, equipped and C.AMBER or C.LINE, equipped and 0.25 or 0.8)
				-- Swatch preview block
				local sw = frame(row, { Size = UDim2.fromOffset(48, 68), Position = UDim2.fromOffset(12, 12), BackgroundColor3 = item.swatch or C.DIM, BackgroundTransparency = 0, ZIndex = 5 })
				MenuKit.stroke(sw, equipped and C.AMBER or C.BONE, equipped and 0.1 or 0.65)
				if cat == "FlashlightLenses" then
					-- soft inner beam highlight
					frame(sw, { Size = UDim2.fromOffset(22, 22), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.45, ZIndex = 6 })
				elseif cat == "SurvivorTitles" then
					text(sw, "T", { font = OSW(Enum.FontWeight.Bold), size = 26, color = C.INK, sz = UDim2.fromScale(1, 1), x = Enum.TextXAlignment.Center, z = 6 })
				end

				text(row, item.name:upper(), { font = OSW(Enum.FontWeight.Medium), size = 20, color = equipped and C.AMBER or C.BONE, sz = UDim2.fromOffset(330, 24), pos = UDim2.fromOffset(74, 12), z = 5 })
				text(row, item.desc or "", { size = 13, color = C.SOFT, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(330, 44), pos = UDim2.fromOffset(74, 38), z = 5 })

				local btnLabel, isPrimary, canAfford = "", false, true
				if equipped then
					btnLabel = "\u{2713} EQUIPPED"
				elseif owned then
					btnLabel = "EQUIP"
				else
					btnLabel = SYM .. fmtYen(item.price)
					isPrimary = true
					canAfford = yenNow >= item.price
				end
				local btn = button(row, btnLabel, { primary = isPrimary and canAfford, sz = UDim2.fromOffset(132, 42), pos = UDim2.new(1, -144, 0.5, -21), size = 15, z = 6 })
				if equipped then
					btn.BackgroundColor3 = Color3.fromRGB(34, 58, 38)
					btn.TextColor3 = C.GREEN
					setDisabled(btn, true, false)
				elseif not owned and not canAfford then
					setDisabled(btn, true, false)
				end
				btn.Activated:Connect(function()
					if armoryBusy or equipped or not cosmeticRemote then return end
					if not owned and yenNow < item.price then
						say(("Need %s%s to unlock %s."):format(SYM, fmtYen(item.price), item.name), C.RED)
						return
					end
					armoryBusy = true
					MenuKit.sound(MenuKit.SND.click, 0.3)
					local act = owned and "equip" or "buy"
					local ok, res = pcall(function() return cosmeticRemote:InvokeServer(act, cat, item.id) end)
					armoryBusy = false
					if ok and type(res) == "table" then
						if res.data then cosState = res.data end
						say(res.msg or (res.ok and "Updated!" or "Failed."), res.ok and C.AMBER or C.RED)
						if res.ok and act == "buy" then MenuKit.sound(MenuKit.SND.craft, 0.4) end
					end
					task.defer(function()
						refreshArmory()
						refreshPlay()
					end)
				end)
			end
		end
	end
end

if okCos and CosmeticCatalog then
	local colW = 596
	local colGap = 26
	for ci, cat in ipairs(CosmeticCatalog.CATEGORIES) do
		local meta = CosmeticCatalog.CATEGORY_META[cat]
		local cx = 40 + (ci - 1) * (colW + colGap)
		local p = panel(AR, { Position = UDim2.fromOffset(cx, 118), Size = UDim2.fromOffset(colW, 682), ZIndex = 2 })
		frame(p, { Size = UDim2.fromOffset(40, 2), Position = UDim2.fromOffset(0, 0), BackgroundColor3 = C.AMBER, ZIndex = 3 })
		text(p, track(meta.title), { font = OSW(Enum.FontWeight.Medium), size = 22, sz = UDim2.fromOffset(colW - 40, 28), pos = UDim2.fromOffset(22, 18), z = 3 })
		text(p, meta.sub, { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.DIM, sz = UDim2.fromOffset(colW - 40, 16), pos = UDim2.fromOffset(23, 48), z = 3 })
		armoryScrollers[cat] = scroller(p, 80, 586)
	end
	task.delay(1.5, refreshArmory)
	player:GetAttributeChangedSignal("Yen"):Connect(function()
		if isOpen and current == "ARMORY" then refreshArmory() end
	end)
end

---------------------------------------------------------------------------
-- SHOP (Game Passes — Blender 3D icons + live Open Cloud / Marketplace prices)
---------------------------------------------------------------------------
local SH = tabFrames.SHOP
local shopHead = panel(SH, { Position = UDim2.fromOffset(40, 0), Size = UDim2.fromOffset(1840, 96), ZIndex = 2 })
frame(shopHead, { Size = UDim2.fromOffset(48, 3), BackgroundColor3 = C.AMBER, ZIndex = 3 })
text(shopHead, track("SPECIAL REQUISITIONS"), { font = OSW(Enum.FontWeight.Bold), size = 34, color = C.BONE, sz = UDim2.fromOffset(600, 40), pos = UDim2.fromOffset(26, 14), z = 3 })
text(shopHead, "PERMANENT ACCOUNT UPGRADES  \u{00B7}  ACTIVE IN BOTH THE SANCTUARY AND SHIMOKAWA WARD", { font = GOT(Enum.FontWeight.Bold), size = 12, color = C.DIM, sz = UDim2.fromOffset(900, 18), pos = UDim2.fromOffset(28, 60), z = 3 })
local shopCountL = text(shopHead, "0 / 5 ACTIVE", { font = OSW(Enum.FontWeight.Medium), size = 24, color = C.AMBER, sz = UDim2.fromOffset(300, 32), pos = UDim2.fromOffset(1812, 32), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 3 })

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
			ui.ownedPill.Visible = owned
			ui.cardStroke.Color = owned and C.GREEN or gp.accent
			ui.cardStroke.Transparency = owned and 0.15 or 0.55
			if owned then
				ui.buyBtn.Text = "\u{2713}  " .. track("OWNED")
				ui.buyBtn.BackgroundColor3 = Color3.fromRGB(34, 62, 42)
				ui.buyBtn.TextColor3 = C.GREEN
				setDisabled(ui.buyBtn, true, false)
			else
				local info = passMetaCache[gp.id]
				local onSale = info and info.IsForSale == true
				local price = (info and tonumber(info.PriceInRobux)) or gp.suggestedRobux
				ui.buyBtn.Text = onSale and ("R$ " .. tostring(price) .. "  \u{00B7}  BUY") or ("PREVIEW  \u{00B7}  R$ " .. tostring(price))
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
	local cardW = 352
	local gap = 20
	for i, gp in ipairs(list) do
		local x = 40 + (i - 1) * (cardW + gap)
		local c = panel(SH, { Position = UDim2.fromOffset(x, 118), Size = UDim2.fromOffset(cardW, 678), BackgroundColor3 = Color3.fromRGB(14, 16, 20), BackgroundTransparency = 0.08, ZIndex = 2 })
		local cStroke = MenuKit.stroke(c, gp.accent, 0.55)
		frame(c, { Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = gp.accent, ZIndex = 4 })
		new("UIGradient", { Parent = c, Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(28, 30, 36), Color3.fromRGB(11, 12, 15)) })

		-- 3D Blender icon showcase box
		local artFrame = frame(c, { Position = UDim2.fromOffset(26, 24), Size = UDim2.fromOffset(300, 210), BackgroundColor3 = Color3.fromRGB(10, 11, 14), BackgroundTransparency = 0.15, ZIndex = 3 })
		MenuKit.stroke(artFrame, gp.accent, 0.72)
		local iconImg = new("ImageLabel", { Size = UDim2.fromOffset(188, 188), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 4, Parent = artFrame })
		MenuKit.setIcon(iconImg, gp.icon)
		local ownedPill = frame(artFrame, { Size = UDim2.fromOffset(86, 24), Position = UDim2.new(1, -10, 0, 10), AnchorPoint = Vector2.new(1, 0), BackgroundColor3 = Color3.fromRGB(26, 56, 36), Visible = false, ZIndex = 6 })
		MenuKit.stroke(ownedPill, C.GREEN, 0.2)
		text(ownedPill, "ACTIVE", { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.GREEN, sz = UDim2.fromScale(1, 1), x = Enum.TextXAlignment.Center, z = 7 })

		text(c, (gp.badge or gp.jp or "UPGRADE"):upper(), { font = GOT(Enum.FontWeight.Bold), size = 11, color = gp.accent, sz = UDim2.fromOffset(300, 16), pos = UDim2.fromOffset(26, 248), z = 4 })
		text(c, track(gp.name:upper()), { font = OSW(Enum.FontWeight.Bold), size = 26, color = C.BONE, sz = UDim2.fromOffset(300, 34), pos = UDim2.fromOffset(26, 266), z = 4 })
		text(c, (gp.blurb or ""), { size = 14, color = C.SOFT, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(300, 68), pos = UDim2.fromOffset(26, 306), z = 4 })
		frame(c, { Size = UDim2.fromOffset(300, 1), Position = UDim2.fromOffset(26, 384), BackgroundColor3 = C.LINE, BackgroundTransparency = 0.78, ZIndex = 4 })

		for bi, bullet in ipairs(gp.perks or {}) do
			local by = 400 + (bi - 1) * 44
			frame(c, { Size = UDim2.fromOffset(6, 6), Position = UDim2.fromOffset(28, by + 7), BackgroundColor3 = gp.accent, ZIndex = 4 })
			text(c, bullet, { font = GOT(Enum.FontWeight.Medium), size = 14, color = C.BONE, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(284, 38), pos = UDim2.fromOffset(44, by), z = 4 })
		end

		local buyBtn = button(c, "R$ " .. tostring(gp.suggestedRobux), { primary = true, sz = UDim2.fromOffset(300, 54), pos = UDim2.fromOffset(26, 602), size = 20, z = 5 })
		buyBtn.Activated:Connect(function()
			if player:GetAttribute(gp.attr) == true then return end
			MenuKit.sound(MenuKit.SND.click, 0.3)
			local info = passMetaCache[gp.id]
			if info and info.IsForSale == false then
				say(gp.name .. " is in preview (off-sale). Enable it in Creator Hub when ready!", C.AMBER)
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
			say("Requisition confirmed! Perks activated.", C.GREEN)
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
	{ name = "JGSDF ARMOURER", jp = "\u{6B66}\u{5668}\u{6574}\u{5099}", who = "Weapon tuning",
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
	{ "Cpl. Nakano", "JGSDF medic, by the market." },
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
local story = panel(TA, { Position = UDim2.fromOffset(40, 0), Size = UDim2.fromOffset(560, 800), ZIndex = 2 })
frame(story, { Size = UDim2.fromOffset(40, 2), BackgroundColor3 = C.AMBER, ZIndex = 3 })
text(story, track("THE STORY"), { font = OSW(Enum.FontWeight.Medium), size = 22, sz = UDim2.fromOffset(500, 28), pos = UDim2.fromOffset(22, 18), z = 3 })
text(story, "SHIMOKAWA WARD, NOVEMBER", { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.DIM, sz = UDim2.fromOffset(500, 16), pos = UDim2.fromOffset(23, 48), z = 3 })
local ch1StateLbl = nil
local CHAPTERS = {
	{ tag = "PROLOGUE", title = "The First Night", state = "SEEN", text = "23:41. The dead reach the relay gate, drawn by the generator. The ward goes dark." },
	{ tag = "CHAPTER 1", title = "Last Light", state = "OPEN", text = "Someone is still broadcasting. Re-light HOSHIZORA VISION, find Dr. Mori, and follow her notes to the castle well." },
	{ tag = "CHAPTER 2", title = "\u{2014}", state = "LOCKED", text = "Finish Last Light." },
	{ tag = "CHAPTER 3", title = "\u{2014}", state = "LOCKED", text = "" },
}
for i, ch in ipairs(CHAPTERS) do
	local y = 84 + (i - 1) * 168
	local c = frame(story, { Position = UDim2.fromOffset(16, y), Size = UDim2.fromOffset(528, 156), BackgroundColor3 = C.PANEL,
		BackgroundTransparency = ch.state == "LOCKED" and 0.6 or 0.25, ZIndex = 3 })
	MenuKit.stroke(c, ch.state == "OPEN" and C.AMBER or C.LINE, ch.state == "OPEN" and 0.3 or 0.8)
	text(c, track(ch.tag), { font = GOT(Enum.FontWeight.Bold), size = 12, color = ch.state == "OPEN" and C.AMBER or C.DIM, sz = UDim2.fromOffset(300, 16), pos = UDim2.fromOffset(20, 18), z = 4 })
	local stLbl = text(c, ch.state, { font = GOT(Enum.FontWeight.Bold), size = 12, color = ch.state == "SEEN" and C.GREEN or (ch.state == "OPEN" and C.AMBER or C.FAINT),
		sz = UDim2.fromOffset(160, 16), pos = UDim2.fromOffset(508, 18), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 4 })
	if i == 2 then ch1StateLbl = stLbl end
	text(c, track(ch.title:upper()), { font = OSW(Enum.FontWeight.Bold), size = 30, color = ch.state == "LOCKED" and C.FAINT or C.BONE, sz = UDim2.fromOffset(480, 36), pos = UDim2.fromOffset(20, 40), z = 4 })
	text(c, ch.text, { size = 15, color = ch.state == "LOCKED" and C.FAINT or C.SOFT, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(488, 60), pos = UDim2.fromOffset(20, 84), z = 4 })
end
local brief = panel(TA, { Position = UDim2.fromOffset(620, 0), Size = UDim2.fromOffset(720, 800), ZIndex = 2 })
frame(brief, { Size = UDim2.fromOffset(40, 2), BackgroundColor3 = C.AMBER, ZIndex = 3 })
text(brief, track("CHAPTER 1 · LAST LIGHT"), { font = OSW(Enum.FontWeight.Medium), size = 22, sz = UDim2.fromOffset(660, 28), pos = UDim2.fromOffset(22, 18), z = 3 })
text(brief, "THE ROUTE - PRIVATE SQUAD, EVAC AT THE END", { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.DIM, sz = UDim2.fromOffset(660, 16), pos = UDim2.fromOffset(23, 48), z = 3 })
local STEPS = {
	"Read the SITREP at the field post on the Hoshizora crossing",
	"Start the arcade generator - HOSHIZORA VISION goes on air",
	"Hold the arcade for 90 seconds until Dr. Mori answers",
	"Search Dr. Mori's house in Sakuragaoka for the quarantine key",
	"Open the hospital's quarantine wing and find her notes",
	"Cross the old bridge - both banks will come for you",
	"Kill the Oni of Shimokawa-j\u{014D} at the castle plaza",
	"Get back to the EVAC LZ for Kestrel 2",
}
for i, s in ipairs(STEPS) do
	local y = 88 + (i - 1) * 66
	local n = frame(brief, { Size = UDim2.fromOffset(36, 36), Position = UDim2.fromOffset(24, y), BackgroundColor3 = C.PANEL, ZIndex = 3 })
	MenuKit.stroke(n, C.LINE, 0.6)
	text(n, tostring(i), { font = OSW(Enum.FontWeight.Medium), size = 18, sz = UDim2.fromScale(1, 1), x = Enum.TextXAlignment.Center, z = 4 })
	text(brief, s, { font = GOT(Enum.FontWeight.Medium), size = 17, color = C.SOFT, wrap = true, sz = UDim2.fromOffset(620, 40), pos = UDim2.fromOffset(76, y - 2), z = 3 })
end
local campaignBtn = button(brief, "Deploy to Last Light", { sz = UDim2.fromOffset(672, 64), pos = UDim2.fromOffset(24, 712), size = 22, z = 4 })
campaignBtn.Activated:Connect(function()
	modeIndex = 2
	setTab("PLAY")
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
local function refreshTasks()
	recRows["RAIDS"].Text = tostring(stat("Raids"))
	recRows["EXTRACTS"].Text = tostring(stat("Extracts"))
	recRows["DEATHS"].Text = tostring(stat("Deaths"))
	recRows["KILLS"].Text = tostring(stat("Kills"))
	recRows["FILES FOUND"].Text = tostring(tonumber(player:GetAttribute("FilesFound")) or 0)
	local safes = player:GetAttribute("SafesOpened")
	recRows["SAFES OPENED"].Text = tostring(type(safes) == "string" and safes ~= "" and #string.split(safes, ",") or 0)
	if ch1StateLbl then
		local done = player:GetAttribute("Campaign1Done") == true
		ch1StateLbl.Text = done and "COMPLETED" or "OPEN"
		ch1StateLbl.TextColor3 = done and C.GREEN or C.AMBER
	end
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
local REFRESH = { PLAY = refreshPlay, CHARACTER = refreshCharacter, ARMORY = refreshArmory, SHOP = refreshShop, TASKS = refreshTasks, SANCTUARY = refreshCamp }
function setTab(name)
	if name == "SETTINGS" then
		if _G.OpenSettings then
			MenuKit.sound(MenuKit.SND.click, 0.3)
			_G.OpenSettings(function() end)
		end
		return
	end
	if current == name then return end
	if current then
		local old = tabButtons[current]
		tween(old.b, 0.15, { TextColor3 = C.DIM })
		tween(old.bar, 0.15, { Size = UDim2.new(0, 0, 0, 3) })
		tabFrames[current].Visible = false
	end
	current = name
	local t = tabButtons[name]
	tween(t.b, 0.15, { TextColor3 = C.BONE })
	tween(t.bar, 0.25, { Size = UDim2.new(1, 0, 0, 3) }, Enum.EasingStyle.Quart)
	tween(veil, 0.3, { BackgroundTransparency = name == "PLAY" and 1 or 0.38 })
	local f = tabFrames[name]
	f.Visible = true
	f.Position = UDim2.fromOffset(0, 12)
	tween(f, 0.3, { Position = UDim2.fromOffset(0, 0) }, Enum.EasingStyle.Quint)
	if name == "CHARACTER" then
		refreshViewport()
		if stashRequest then stashRequest:FireServer({ action = "refresh" }) end
	end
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
		if current == "PLAY" then
			for _, em in ipairs(embers) do
				local p = em.f.Position
				local ny = p.Y.Scale - em.vy * dt
				local nx = p.X.Scale + (em.vx + math.sin(camT + em.phase) * 0.008) * dt
				if ny < -0.04 then ny = 1.04; nx = math.random() end
				em.f.Position = UDim2.fromScale(nx, ny)
			end
		end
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
	-- the chat window sits over the hub's left column: hide it while the hub is up
	pcall(function() game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.Chat, false) end)
	MenuKit.pushFocus("LobbyHub")
	dof = dof or new("DepthOfFieldEffect", { Name = "HubDOF", FarIntensity = 0.35, FocusDistance = 10, InFocusRadius = 8, NearIntensity = 0, Parent = camera })
	dof.Enabled = true
	startCamera()
	shade.BackgroundTransparency = 1
	tween(shade, 0.4, { BackgroundTransparency = 0 })
	topBar.Position = UDim2.fromOffset(0, -20)
	tween(topBar, 0.45, { Position = UDim2.fromOffset(0, 0) }, Enum.EasingStyle.Quint)
	footL.Text = ("THE LAST NOOBIAN  \u{00B7}  SANCTUARY  \u{00B7}  %s"):format((player.DisplayName or player.Name):upper())
	stashRequest:FireServer({ action = "refresh" })
	local want = tab or current or "PLAY"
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
	pcall(function() game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.Chat, true) end)
	veil.BackgroundTransparency = 1
	MenuKit.popFocus("LobbyHub")
	if _G.CloseSettings then pcall(_G.CloseSettings) end
end

_G.OpenLobbyHub = openHub
_G.CloseLobbyHub = closeHub
_G.IsLobbyHubOpen = function() return isOpen end

exploreBtn.Activated:Connect(closeHub)
closeTopBtn.Activated:Connect(closeHub)

---------------------------------------------------------------------------
-- Ops card (Nov 28 2026): the Sanctuary's quick dock at the top of the HUD's right column
-- (HudLayout), in the same card look as every other HUD panel. Never locks the camera or
-- movement: pick SURVIVAL / CAMPAIGN, DEPLOY, or jump into the Ops Hub tabs. [P] opens the hub.
---------------------------------------------------------------------------
local HudLayout = require(Modules:WaitForChild("HudLayout"))
local miniCollapsed = false
local miniCard = HudLayout.card(HudLayout.column("Right"), 1, nil, "OpsCard")
local miniBody = frame(miniCard, { Name = "Body", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 })
HudLayout.stack(miniBody, 8)

local miniHead = frame(miniBody, { Name = "Header", Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, LayoutOrder = 1 })
local miniKick = HudLayout.kicker(miniHead, "OPERATIONS", 0)
miniKick.Size = UDim2.new(1, -30, 1, 0)
local miniMinBtn = new("TextButton", { Name = "Minimize", Text = "\u{2013}", AutoButtonColor = false, BackgroundTransparency = 1,
	FontFace = OSW(Enum.FontWeight.Bold), TextSize = 16, TextColor3 = C.DIM, Size = UDim2.fromOffset(22, 18),
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 4, 0, 0), Parent = miniHead })
miniMinBtn.MouseEnter:Connect(function() miniMinBtn.TextColor3 = C.BONE end)
miniMinBtn.MouseLeave:Connect(function() miniMinBtn.TextColor3 = C.DIM end)

-- mode selector: two outlined tabs; the chosen one is lit (bone text, amber underline)
local miniModes = frame(miniBody, { Name = "Modes", Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1, LayoutOrder = 2 })
local function modeTab(label, x)
	local b = new("TextButton", { Name = label, Text = track(label), AutoButtonColor = false, FontFace = OSW(Enum.FontWeight.Medium), TextSize = 13,
		TextColor3 = C.SOFT, BackgroundColor3 = C.INK, BackgroundTransparency = 0.4, BorderSizePixel = 0,
		Size = UDim2.new(0.5, -3, 1, 0), Position = UDim2.new(x, x > 0 and 3 or 0, 0, 0), Parent = miniModes })
	local st = MenuKit.stroke(b, C.LINE, 0.7)
	local under = frame(b, { Name = "Under", Size = UDim2.new(1, 0, 0, 2), Position = UDim2.new(0, 0, 1, -2), BackgroundColor3 = C.AMBER, Visible = false })
	b.MouseEnter:Connect(function() MenuKit.sound(MenuKit.SND.hover, 0.1); st.Transparency = 0.35 end)
	b.MouseLeave:Connect(function() st.Transparency = 0.7 end)
	return b, under
end
local miniSurv, miniSurvU = modeTab("SURVIVAL", 0)
local miniCamp, miniCampU = modeTab("CAMPAIGN", 0.5)

-- the one amber call to action
local miniDeploy = button(miniBody, "DEPLOY", { name = "MiniDeploy", primary = true, sz = UDim2.new(1, 0, 0, 38), size = 18, z = 4 })
miniDeploy.LayoutOrder = 3

local miniLinks = frame(miniBody, { Name = "Links", Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1, LayoutOrder = 4 })
local function linkBtn(label, i)
	local b = button(miniLinks, label, { name = "Mini" .. label, sz = UDim2.new(1 / 3, -4, 1, 0), size = 12, z = 4 })
	b.Position = UDim2.new((i - 1) / 3, (i - 1) * 2, 0, 0)
	return b
end
local miniHubBtn = linkBtn("HUB", 1)
local miniShopBtn = linkBtn("SHOP", 2)
local miniStashBtn = linkBtn("STASH", 3)

local miniHints = frame(miniBody, { Name = "Hints", Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, LayoutOrder = 5 })
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 14), VerticalAlignment = Enum.VerticalAlignment.Center, Parent = miniHints })
KeyCapUI.hint(miniHints, "P", "Ops Hub", 16)
local okKB, Keybinds = pcall(require, Modules:WaitForChild("Keybinds", 5))
KeyCapUI.hint(miniHints, okKB and Keybinds and Keybinds.keyName("FreeCursor") or "LeftControl", "Cursor", 16)

-- collapsed: one header line in the same card
local miniPill = HudLayout.card(HudLayout.column("Right"), 1, 38, "OpsPill")
miniPill.Visible = false
local pillBtn = new("TextButton", { Name = "Open", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = miniPill })
local pillKick = HudLayout.kicker(pillBtn, "OPERATIONS", 0)
pillKick.Size = UDim2.new(1, -90, 1, 0)
local pillHint = KeyCapUI.hint(pillBtn, "P", "Open", 16)
pillHint.AnchorPoint = Vector2.new(1, 0.5)
pillHint.Position = UDim2.new(1, 0, 0.5, 0)

local function refreshMini()
	local key = modeKey()
	local queued = player:GetAttribute("QueuePad")
	for _, t in ipairs({ { miniSurv, miniSurvU, "Survival" }, { miniCamp, miniCampU, "Campaign" } }) do
		local on = key == t[3]
		t[1].TextColor3 = on and C.BONE or C.DIM
		t[1].BackgroundTransparency = on and 0.1 or 0.5
		t[2].Visible = on
	end
	if queued then
		miniDeploy.Text = track("IN CONVOY")
		setDisabled(miniDeploy, true, true)
	else
		miniDeploy.Text = "\u{2191}  " .. track("DEPLOY")
		setDisabled(miniDeploy, false, true)
	end
end

miniMinBtn.Activated:Connect(function()
	MenuKit.sound(MenuKit.SND.click, 0.2)
	miniCollapsed = true
end)
pillBtn.Activated:Connect(function()
	MenuKit.sound(MenuKit.SND.click, 0.2)
	miniCollapsed = false
end)
miniSurv.Activated:Connect(function()
	MenuKit.sound(MenuKit.SND.click, 0.2)
	modeIndex = 1
	refreshMini()
	if isOpen and current == "PLAY" then refreshPlay() end
end)
miniCamp.Activated:Connect(function()
	MenuKit.sound(MenuKit.SND.click, 0.2)
	modeIndex = 2
	refreshMini()
	if isOpen and current == "PLAY" then refreshPlay() end
end)
miniDeploy.Activated:Connect(function()
	if miniDeploy:GetAttribute("Disabled") or not hubDeploy then return end
	MenuKit.sound(MenuKit.SND.click, 0.35)
	hubDeploy:FireServer(modeKey())
end)
miniHubBtn.Activated:Connect(function() openHub("PLAY") end)
miniShopBtn.Activated:Connect(function() openHub("SHOP") end)
miniStashBtn.Activated:Connect(function() openHub("CHARACTER") end)

player:GetAttributeChangedSignal("QueuePad"):Connect(refreshMini)
refreshMini()

-- the HUD canvas already hides for menus / overlays; the card also steps aside for the
-- Sanctuary's own screens and outside the lobby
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
	local card = show and not miniCollapsed
	local pill = show and miniCollapsed
	if miniCard.Visible ~= card then miniCard.Visible = card end
	if miniPill.Visible ~= pill then miniPill.Visible = pill end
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
	if require(game:GetService("ReplicatedStorage").HorrorGame.Modules.Keybinds).is(input, "OpsHub") and not processed then
		if UIS:GetFocusedTextBox() then return end
		if isOpen then
			if not overlayOnTop() then closeHub() end
		elseif not _G.OVERLAY_OPEN and not _G.FIELD_MENU_OPEN and not (_G.IsInventoryOpen and _G.IsInventoryOpen()) then
			openHub()
		end
	elseif input.KeyCode == Enum.KeyCode.Escape and isOpen and not overlayOnTop() then
		closeHub()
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
	elseif a:sub(1, 5) == "Stat_" or a == "Rank" or a == "RankXP" or a == "Contracts" or a == "Campaign1Done" then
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
			squadNote.Text = #mates > 1 and ("SQUAD OF %d"):format(#mates) or "SOLO"
			hideWorldTags() -- callout bubbles and streamed-in signs
			beacon.BackgroundTransparency = (math.floor(os.clock() * 1.4) % 2 == 0) and 0 or 0.7
		end
		task.wait(0.5)
	end
end)
task.spawn(function()
	while true do
		if isOpen and current == "PLAY" then cycleRadio() end
		task.wait(9)
	end
end)
campCard.Activated:Connect(function() setTab("SANCTUARY") end)
radioCard.Activated:Connect(function() selStation = "Radio" setTab("SANCTUARY") refreshCamp() end)
filesCard.Activated:Connect(function() setTab("TASKS") end)
talkCard.Activated:Connect(function() setTab("TRADERS") end)
shopCard.Activated:Connect(function() setTab("SHOP") end)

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
