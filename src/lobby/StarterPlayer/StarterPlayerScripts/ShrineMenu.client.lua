-- ShrineMenu
local Keybinds = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Keybinds")) -- Settings > CONTROLS
--
-- The Sanctuary's shrine of purification. Triggering its prompt (Shrine
-- attribute, WardSecretsService) opens this: the ofuda (WardInfo.Ofuda), their
-- levels, and the offering the next level needs - Tainted Specimens you carry
-- (drawn from bodies in the ward and extracted with) plus yen. The rite itself
-- is checked and done on the server (ShrineRequest). Levels are the player's
-- Ofuda_<key> attributes, set only by the server.

local Players                = game:GetService("Players")
local RunService             = game:GetService("RunService")
local UIS                    = game:GetService("UserInputService")
local ReplicatedStorage      = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")

local player        = Players.LocalPlayer
local HG            = ReplicatedStorage:WaitForChild("HorrorGame")
local Modules       = HG:WaitForChild("Modules")
local MenuKit       = require(Modules:WaitForChild("MenuKit"))
local WardInfo      = require(Modules:WaitForChild("WardInfo"))
local ItemRegistry  = require(Modules:WaitForChild("ItemRegistry"))
local shrineRequest = HG:WaitForChild("Remotes"):WaitForChild("ShrineRequest")
local spellRequest  = HG:WaitForChild("Remotes"):WaitForChild("SpellRequest", 15)
local spellEquip    = HG:WaitForChild("Remotes"):WaitForChild("SpellEquip", 15)
local cosmeticRemote = HG:WaitForChild("Remotes"):WaitForChild("CosmeticRemote", 10)
local SpellData     = require(Modules:WaitForChild("SpellData"))
local SpellDemo     = require(Modules:WaitForChild("SpellDemoViewport"))
local okCos, CosmeticCatalog = pcall(require, Modules:WaitForChild("CosmeticCatalog", 5))
local okLb, LootboxCatalog = pcall(require, Modules:WaitForChild("LootboxCatalog", 5))

local C = MenuKit.C
local frame, text, new, tween = MenuKit.frame, MenuKit.text, MenuKit.new, MenuKit.tween
local SYM = WardInfo.Currency.symbol
local fmt = WardInfo.formatYen

local PAPER   = Color3.fromRGB(226, 214, 186)
local INK_RED = Color3.fromRGB(150, 30, 26)
local SND_RITE = MenuKit.SND.craft

local function levelOf(key) return math.max(0, math.floor(tonumber(player:GetAttribute("Ofuda_" .. key)) or 0)) end

local function carried(id)
	local n = 0
	for _, s in pairs(_G.INVENTORY or {}) do
		if type(s) == "table" and s.id == id then n += tonumber(s.quantity) or 1 end
	end
	return n
end
local function specimens() return carried("TaintedSpecimen") end

---------------------------------------------------------------------------
-- UI
---------------------------------------------------------------------------
local gui, root = MenuKit.screen("ShrineMenu", 38)
local backdrop = frame(gui, { Name = "Backdrop", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.INK, BackgroundTransparency = 0.15, ZIndex = 1 })

text(root, WardInfo.Shrine.title, { font = MenuKit.oswald(), size = 40, sz = UDim2.fromOffset(900, 48), pos = UDim2.fromOffset(150, 70), z = 3 })
text(root, "Offer what you drew out of the dead. The shrine burns it clean, and keeps what it gives you.", { size = 17, color = C.DIM,
	sz = UDim2.fromOffset(1000, 24), pos = UDim2.fromOffset(150, 120), z = 3 })
local walletBig = text(root, "", { font = MenuKit.oswald(Enum.FontWeight.Medium), size = 40, color = C.AMBER, sz = UDim2.fromOffset(500, 48),
	pos = UDim2.fromOffset(1770, 70), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 3 })
local specBig = text(root, "", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 13, color = C.DIM, sz = UDim2.fromOffset(600, 16),
	pos = UDim2.fromOffset(1770, 122), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 3 })

local listPanel = frame(root, { Position = UDim2.fromOffset(150, 170), Size = UDim2.fromOffset(760, 780), BackgroundColor3 = C.INK,
	BackgroundTransparency = 0.35, ZIndex = 2 })
MenuKit.stroke(listPanel, C.LINE, 0.65)
local list = frame(listPanel, { Position = UDim2.fromOffset(12, 66), Size = UDim2.new(1, -24, 1, -78), BackgroundTransparency = 1, ZIndex = 3 })
new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
-- SPELLS tab (18 spells across Gogyo + Forbidden): scrollable list + element filter strip
local elemFilter = "ALL"
local filterBar = frame(listPanel, { Name = "ElemFilterBar", Position = UDim2.fromOffset(12, 62), Size = UDim2.new(1, -24, 0, 30), BackgroundTransparency = 1, ZIndex = 4, Visible = false })
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = filterBar })
local filterBtns = {}
local applySpellFilter
for fi, el in ipairs(SpellData.ELEMENTS or { "ALL", "FIRE", "WOOD", "EARTH", "WATER", "METAL", "FORBIDDEN" }) do
	local fb = MenuKit.button(filterBar, el, { font = MenuKit.oswald(Enum.FontWeight.Medium), size = 13, color = el == "ALL" and C.AMBER or C.DIM,
		bg = C.PANEL, bgT = el == "ALL" and 0.1 or 0.45, sz = UDim2.fromOffset(el == "FORBIDDEN" and 104 or (el == "ALL" and 56 or 78), 28), z = 5 })
	fb.LayoutOrder = fi
	local fst = MenuKit.stroke(fb, el == "ALL" and C.AMBER or C.LINE, el == "ALL" and 0.2 or 0.72)
	fb.MouseEnter:Connect(function() MenuKit.sound(MenuKit.SND.hover, 0.1) end)
	fb.Activated:Connect(function()
		MenuKit.sound(MenuKit.SND.click, 0.2)
		elemFilter = el
		if applySpellFilter then applySpellFilter() end
	end)
	filterBtns[el] = { btn = fb, stroke = fst }
end

local spellList = new("ScrollingFrame", {
	Name = "SpellList", Position = UDim2.fromOffset(12, 100), Size = UDim2.new(1, -24, 1, -112),
	BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 5, ScrollBarImageColor3 = C.AMBER,
	CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 3, Visible = false, Parent = listPanel,
})
new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = spellList })
new("UIPadding", { PaddingRight = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), Parent = spellList })
local mode = "ofuda"
local tabs = {}
local function tabButton(i, label, key)
	local b = MenuKit.button(listPanel, label, { font = MenuKit.oswald(), size = 22, bgT = 1, sz = UDim2.fromOffset(150, 40),
		pos = UDim2.fromOffset(12 + (i - 1) * 160, 12), z = 4 })
	local bar = frame(b, { Size = UDim2.new(1, 0, 0, 2), Position = UDim2.new(0, 0, 1, -2), BackgroundColor3 = C.AMBER, ZIndex = 5 })
	tabs[key] = { btn = b, bar = bar }
	return b
end
local tabOfuda = tabButton(1, "OFUDA", "ofuda")
local tabSpells = tabButton(2, "SPELLS", "spells")
frame(listPanel, { Size = UDim2.new(1, -24, 0, 1), Position = UDim2.fromOffset(12, 54), BackgroundColor3 = C.LINE, BackgroundTransparency = 0.6, ZIndex = 3 })

local detail = frame(root, { Position = UDim2.fromOffset(970, 170), Size = UDim2.fromOffset(800, 780), BackgroundColor3 = C.INK,
	BackgroundTransparency = 0.35, ZIndex = 2 })
MenuKit.stroke(detail, C.LINE, 0.65)
-- the talisman itself: a paper strip with a red seal and the kanji in black ink
local strip = frame(detail, { Size = UDim2.fromOffset(150, 400), Position = UDim2.fromOffset(50, 50), BackgroundColor3 = PAPER, ZIndex = 3 })
MenuKit.stroke(strip, Color3.fromRGB(120, 104, 80), 0.3)
local seal = frame(strip, { Size = UDim2.fromOffset(70, 70), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 24),
	BackgroundColor3 = INK_RED, ZIndex = 4 })
local sealGlyph = text(seal, "", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 40, color = PAPER, sz = UDim2.fromScale(1, 1),
	x = Enum.TextXAlignment.Center, z = 5 })
local bigGlyph = text(strip, "", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 96, color = Color3.fromRGB(26, 22, 20),
	sz = UDim2.fromOffset(150, 120), pos = UDim2.fromOffset(0, 130), x = Enum.TextXAlignment.Center, z = 4 })
frame(strip, { Size = UDim2.fromOffset(4, 110), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 270),
	BackgroundColor3 = Color3.fromRGB(26, 22, 20), BackgroundTransparency = 0.2, ZIndex = 4 })

-- live 3D spell showcase viewport (shown in SPELLS tab instead of the flat ofuda paper strip)
local spellDemoBox = frame(detail, { Name = "SpellDemoBox", Size = UDim2.fromOffset(288, 378), Position = UDim2.fromOffset(36, 36),
	BackgroundColor3 = Color3.fromRGB(14, 16, 21), BackgroundTransparency = 0.08, ClipsDescendants = true, ZIndex = 3, Visible = false })
local demoStroke = MenuKit.stroke(spellDemoBox, C.LINE, 0.45)
local demoAccent = frame(spellDemoBox, { Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = C.AMBER, ZIndex = 6 })
local demoStage = frame(spellDemoBox, { Size = UDim2.new(1, 0, 1, -34), Position = UDim2.fromOffset(0, 3), BackgroundTransparency = 1, ZIndex = 4 })
local spellDemo = SpellDemo.create(demoStage)
local demoBadge = text(spellDemoBox, "", { font = MenuKit.oswald(Enum.FontWeight.Medium), size = 15, color = C.AMBER,
	sz = UDim2.fromOffset(180, 22), pos = UDim2.fromOffset(10, 10), z = 7 })
text(spellDemoBox, "LIVE 3D DEMO", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 10, color = C.DIM,
	sz = UDim2.fromOffset(92, 16), pos = UDim2.new(1, -10, 0, 12), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 7 })
local demoFooter = frame(spellDemoBox, { Size = UDim2.new(1, 0, 0, 32), Position = UDim2.new(0, 0, 1, -32),
	BackgroundColor3 = Color3.fromRGB(10, 12, 16), BackgroundTransparency = 0.15, ZIndex = 7 })
frame(demoFooter, { Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = C.LINE, BackgroundTransparency = 0.65, ZIndex = 8 })
text(demoFooter, "DRAG TO ORBIT 360\u{00B0}", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 10, color = C.DIM,
	sz = UDim2.fromOffset(150, 32), pos = UDim2.fromOffset(10, 0), z = 8 })
local demoReplayBtn = MenuKit.button(demoFooter, "REPLAY", { font = MenuKit.oswald(Enum.FontWeight.Medium), size = 13, color = C.BONE,
	bg = Color3.fromRGB(34, 38, 46), bgT = 0.1, sz = UDim2.fromOffset(72, 22), pos = UDim2.new(1, -8, 0.5, 0), anchor = Vector2.new(1, 0.5), z = 8 })
MenuKit.stroke(demoReplayBtn, C.LINE, 0.45)
demoReplayBtn.MouseEnter:Connect(function() MenuKit.sound(MenuKit.SND.hover, 0.12) end)
demoReplayBtn.Activated:Connect(function()
	MenuKit.sound(MenuKit.SND.click, 0.22)
	spellDemo:replay()
end)

-- Spell VFX & SFX Skin selector strip right beneath the 3D demo
local ownedSpellSkins = {}
local previewSkinBySpell = {}
local spellSkinBox = frame(detail, { Name = "SpellSkinBox", Size = UDim2.fromOffset(288, 56), Position = UDim2.fromOffset(36, 420),
	BackgroundColor3 = Color3.fromRGB(14, 16, 22), BackgroundTransparency = 0.1, ZIndex = 4, Visible = false })
local skinBoxStroke = MenuKit.stroke(spellSkinBox, C.LINE, 0.5)
text(spellSkinBox, "VFX / SFX SKIN", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 9, color = C.DIM,
	sz = UDim2.fromOffset(110, 14), pos = UDim2.fromOffset(8, 4), z = 5 })
local skinRarL = text(spellSkinBox, "TRADITIONAL", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 9, color = C.SOFT,
	sz = UDim2.fromOffset(160, 14), pos = UDim2.new(1, -8, 0, 4), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 5 })
local skinPrevBtn = MenuKit.button(spellSkinBox, "<", { font = MenuKit.oswald(Enum.FontWeight.Bold), size = 16, color = C.BONE,
	bg = Color3.fromRGB(28, 30, 38), bgT = 0.1, sz = UDim2.fromOffset(26, 28), pos = UDim2.fromOffset(6, 22), z = 6 })
MenuKit.stroke(skinPrevBtn, C.LINE, 0.55)
local skinActionBtn = MenuKit.button(spellSkinBox, "Traditional Rite", { font = MenuKit.oswald(Enum.FontWeight.Medium), size = 13, color = C.BONE,
	bg = Color3.fromRGB(28, 32, 40), bgT = 0.1, sz = UDim2.fromOffset(180, 28), pos = UDim2.fromOffset(36, 22), z = 6 })
local skinActionStroke = MenuKit.stroke(skinActionBtn, C.LINE, 0.55)
local skinSfxBtn = MenuKit.button(spellSkinBox, "SFX", { font = MenuKit.oswald(Enum.FontWeight.Bold), size = 12, color = C.AMBER,
	bg = Color3.fromRGB(34, 32, 26), bgT = 0.1, sz = UDim2.fromOffset(32, 28), pos = UDim2.fromOffset(220, 22), z = 6 })
MenuKit.stroke(skinSfxBtn, C.AMBER, 0.55)
local skinNextBtn = MenuKit.button(spellSkinBox, ">", { font = MenuKit.oswald(Enum.FontWeight.Bold), size = 16, color = C.BONE,
	bg = Color3.fromRGB(28, 30, 38), bgT = 0.1, sz = UDim2.fromOffset(26, 28), pos = UDim2.fromOffset(256, 22), z = 6 })
MenuKit.stroke(skinNextBtn, C.LINE, 0.55)

local dName = text(detail, "", { font = MenuKit.oswald(), size = 38, sz = UDim2.fromOffset(520, 48), pos = UDim2.fromOffset(240, 50), z = 3 })
local dEffect = text(detail, "", { font = MenuKit.oswald(Enum.FontWeight.Medium), size = 22, color = C.AMBER, sz = UDim2.fromOffset(520, 28),
	pos = UDim2.fromOffset(240, 104), z = 3 })
local dLevel = text(detail, "", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 14, color = C.DIM, sz = UDim2.fromOffset(520, 18),
	pos = UDim2.fromOffset(240, 144), z = 3 })
local pips = frame(detail, { Size = UDim2.fromOffset(300, 14), Position = UDim2.fromOffset(240, 170), BackgroundTransparency = 1, ZIndex = 3 })
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), Parent = pips })
local dDesc = text(detail, "", { size = 19, color = C.SOFT, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(520, 150),
	pos = UDim2.fromOffset(240, 210), z = 3 })

frame(detail, { Size = UDim2.fromOffset(700, 1), Position = UDim2.fromOffset(50, 486), BackgroundColor3 = C.LINE, BackgroundTransparency = 0.6, ZIndex = 3 })
text(detail, "OFFERING FOR THE NEXT LEVEL", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 13, color = C.DIM, sz = UDim2.fromOffset(500, 18),
	pos = UDim2.fromOffset(50, 506), z = 3 })
local specIcon = new("ImageLabel", { Size = UDim2.fromOffset(44, 44), Position = UDim2.fromOffset(50, 538), BackgroundTransparency = 1,
	ScaleType = Enum.ScaleType.Fit, ZIndex = 3, Parent = detail })
local dSpec = text(detail, "", { font = MenuKit.oswald(Enum.FontWeight.Medium), size = 26, rich = true, sz = UDim2.fromOffset(430, 44),
	pos = UDim2.fromOffset(104, 538), z = 3 })
local dYen = text(detail, "", { font = MenuKit.oswald(Enum.FontWeight.Medium), size = 34, color = C.AMBER, sz = UDim2.fromOffset(300, 44),
	pos = UDim2.fromOffset(750, 538), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 3 })
local riteBtn = MenuKit.button(detail, "PURIFY", { font = MenuKit.oswald(), size = 26, bg = Color3.fromRGB(44, 46, 50),
	sz = UDim2.fromOffset(700, 58), pos = UDim2.fromOffset(50, 610), z = 3 })
local riteStroke = MenuKit.stroke(riteBtn, C.BONE, 0.3)
local statusText = text(detail, "", { font = MenuKit.gotham(Enum.FontWeight.Medium), size = 18, color = C.SOFT, wrap = true,
	sz = UDim2.fromOffset(700, 48), pos = UDim2.fromOffset(50, 690), z = 3 })

-- SPELLS mode extras: the combos a spell takes part in, and EQUIP to B / N / H
local equipSelected
local spellExtras = frame(detail, { Position = UDim2.fromOffset(240, 332), Size = UDim2.fromOffset(520, 140), BackgroundTransparency = 1, ZIndex = 3, Visible = false })
local comboTitle = text(spellExtras, "COMBOS", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 12, color = C.DIM, sz = UDim2.fromOffset(520, 16), z = 3 })
local comboLines = {}
for i = 1, 5 do
	comboLines[i] = text(spellExtras, "", { size = 14, color = C.SOFT, rich = true, sz = UDim2.fromOffset(520, 17), pos = UDim2.fromOffset(0, 17 + (i - 1) * 17), z = 3 })
end
local equipTitle = text(spellExtras, "EQUIP TO", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 12, color = C.DIM, sz = UDim2.fromOffset(420, 16),
	pos = UDim2.fromOffset(0, 114), z = 3 })
local equipBtns = {}
for i = 1, 3 do
	local b = MenuKit.button(spellExtras, "[" .. Keybinds.label("Spell" .. i) .. "]", { font = MenuKit.oswald(), size = 18, bg = C.PANEL, bgT = 0.2,
		sz = UDim2.fromOffset(64, 30), pos = UDim2.fromOffset(120 + (i - 1) * 74, 107), z = 4 })
	local st = MenuKit.stroke(b, C.LINE, 0.55)
	b.MouseEnter:Connect(function() MenuKit.sound(MenuKit.SND.hover, 0.12) end)
	b.Activated:Connect(function() if equipSelected then equipSelected(i) end end)
	equipBtns[i] = { btn = b, stroke = st }
end

local FOOT_OFUDA = "[Left / Right] Ofuda / Spells     [Up / Down] Select     [Enter] Purify     [Backspace] Leave"
local FOOT_SPELLS = "[Left / Right] Ofuda / Spells     [Up / Down] Select     [1 - 3] Equip     [Enter] Purify     [Backspace] Leave"
local footer = text(root, FOOT_OFUDA, { size = 15, color = C.DIM, sz = UDim2.fromOffset(900, 22),
	pos = UDim2.fromOffset(1770, 1010), anchor = Vector2.new(1, 0.5), x = Enum.TextXAlignment.Right, z = 3 })
local closeBtn = MenuKit.button(root, "\u{00D7}  LEAVE", { size = 15, color = C.SOFT, bgT = 1, sz = UDim2.fromOffset(120, 30),
	pos = UDim2.fromOffset(150, 1010), anchor = Vector2.new(0, 0.5), z = 3 })
closeBtn.TextXAlignment = Enum.TextXAlignment.Left

local specReg = ItemRegistry.get("TaintedSpecimen")
if specReg then MenuKit.setIcon(specIcon, specReg.icon) end

---------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------
local rows = {}
local selected = 1
local busy = false
local statusUntil = 0
local open_ = false

local function setStatus(msg, color)
	statusText.Text = msg or ""
	statusText.TextColor3 = color or C.SOFT
	statusUntil = os.clock() + 4
end

for i, o in ipairs(WardInfo.Ofuda) do
	local btn = MenuKit.button(list, "", { bg = C.PANEL, bgT = 0.3, sz = UDim2.new(1, 0, 0, 96), z = 3 })
	btn.LayoutOrder = i
	local st = MenuKit.stroke(btn, C.BONE, 0.85)
	local tile = frame(btn, { Size = UDim2.fromOffset(46, 76), Position = UDim2.fromOffset(12, 10), BackgroundColor3 = PAPER, ZIndex = 4 })
	text(tile, o.kanji, { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 30, color = Color3.fromRGB(26, 22, 20), sz = UDim2.fromScale(1, 1),
		x = Enum.TextXAlignment.Center, z = 5 })
	text(btn, o.name, { size = 22, sz = UDim2.fromOffset(460, 30), pos = UDim2.fromOffset(78, 16), z = 4 })
	text(btn, o.effect, { size = 16, color = C.DIM, sz = UDim2.fromOffset(460, 22), pos = UDim2.fromOffset(78, 52), z = 4 })
	local lvl = text(btn, "", { font = MenuKit.oswald(Enum.FontWeight.Medium), size = 24, sz = UDim2.fromOffset(160, 30),
		pos = UDim2.new(1, -20, 0.5, 0), anchor = Vector2.new(1, 0.5), x = Enum.TextXAlignment.Right, z = 4 })
	btn.MouseEnter:Connect(function() MenuKit.sound(MenuKit.SND.hover, 0.12) end)
	btn.Activated:Connect(function()
		if selected ~= i then MenuKit.sound(MenuKit.SND.click, 0.25) end
		selected = i
	end)
	table.insert(rows, { btn = btn, stroke = st, lvl = lvl, ofuda = o })
end

local spellRows = {}
local spellSel = 1
local function keyLabel(id)
	if id == SpellData.ULTIMATE then return "HOLD [" .. SpellData.ULT_LABEL .. "]" end
	local i = table.find(SpellData.loadout(player), id)
	return i and ("KEY [" .. Keybinds.label("Spell" .. i) .. "]") or "NOT EQUIPPED"
end
for i, id in ipairs(SpellData.ORDER) do
	local sp = SpellData.SPELLS[id]
	local btn = MenuKit.button(spellList, "", { bg = C.PANEL, bgT = 0.3, sz = UDim2.new(1, 0, 0, 72), z = 3 })
	btn.LayoutOrder = i
	local st = MenuKit.stroke(btn, C.BONE, 0.85)
	local tile = frame(btn, { Size = UDim2.fromOffset(42, 60), Position = UDim2.fromOffset(10, 6), BackgroundColor3 = PAPER, ClipsDescendants = true, ZIndex = 4 })
	local cardArt = SpellData.cardImage and SpellData.cardImage(id)
	if cardArt then
		local img = Instance.new("ImageLabel")
		img.Name = "CardArt"
		img.Size = UDim2.fromScale(1, 1)
		img.BackgroundTransparency = 1
		img.Image = cardArt
		img.ScaleType = Enum.ScaleType.Crop
		img.ZIndex = 5
		img.Parent = tile
		MenuKit.stroke(tile, sp.color or C.AMBER, 0.25, 1)
	else
		text(tile, sp.glyph, { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 26, color = Color3.fromRGB(26, 22, 20), sz = UDim2.fromScale(1, 1),
			x = Enum.TextXAlignment.Center, z = 5 })
	end
	frame(tile, { Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = sp.color, ZIndex = 6 })
	text(btn, sp.name .. "   " .. sp.jp, { size = 21, sz = UDim2.fromOffset(410, 28), pos = UDim2.fromOffset(66, 8), z = 4 })
	if sp.isNew then
		local nb = frame(btn, { Size = UDim2.fromOffset(44, 18), Position = UDim2.fromOffset(466, 13), BackgroundColor3 = Color3.fromRGB(48, 36, 18), ZIndex = 5 })
		MenuKit.stroke(nb, C.AMBER, 0.25)
		text(nb, "NEW", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 10, color = C.AMBER, sz = UDim2.fromScale(1, 1), x = Enum.TextXAlignment.Center, z = 6 })
	end
	local sub = text(btn, "", { size = 15, color = C.DIM, sz = UDim2.fromOffset(450, 20), pos = UDim2.fromOffset(66, 40), z = 4 })
	local lvl = text(btn, "", { font = MenuKit.oswald(Enum.FontWeight.Medium), size = 22, sz = UDim2.fromOffset(160, 28),
		pos = UDim2.new(1, -18, 0.5, 0), anchor = Vector2.new(1, 0.5), x = Enum.TextXAlignment.Right, z = 4 })
	btn.MouseEnter:Connect(function() MenuKit.sound(MenuKit.SND.hover, 0.12) end)
	btn.Activated:Connect(function()
		if spellSel ~= i then MenuKit.sound(MenuKit.SND.click, 0.25) end
		spellSel = i
	end)
	table.insert(spellRows, { btn = btn, stroke = st, lvl = lvl, id = id, sub = sub, elem = sp.element })
end

local function scrollToSpell(idx)
	local visIdx = 0
	for i, r in ipairs(spellRows) do
		if r.btn.Visible then
			visIdx += 1
			if i == idx then
				local rowY = (visIdx - 1) * 78
				local curY = spellList.CanvasPosition.Y
				local viewH = spellList.AbsoluteWindowSize.Y
				if viewH > 10 then
					if rowY < curY then
						spellList.CanvasPosition = Vector2.new(0, rowY)
					elseif rowY + 78 > curY + viewH then
						spellList.CanvasPosition = Vector2.new(0, rowY + 78 - viewH)
					end
				end
				break
			end
		end
	end
end

applySpellFilter = function()
	local firstVis = nil
	local curStillVis = false
	for el, f in pairs(filterBtns) do
		local on = el == elemFilter
		f.btn.TextColor3 = on and C.AMBER or C.DIM
		f.btn.BackgroundTransparency = on and 0.1 or 0.45
		f.stroke.Color = on and C.AMBER or C.LINE
		f.stroke.Transparency = on and 0.2 or 0.72
	end
	for i, r in ipairs(spellRows) do
		local show = (elemFilter == "ALL") or (r.elem == elemFilter)
		r.btn.Visible = show
		if show then
			if not firstVis then firstVis = i end
			if i == spellSel then curStillVis = true end
		end
	end
	if not curStillVis and firstVis then spellSel = firstVis end
	spellList.CanvasPosition = Vector2.new(0, 0)
end

local pipFrames = {}
local function setPips(have, max)
	for i = 1, math.max(#pipFrames, max) do
		local p = pipFrames[i]
		if i <= max then
			if not p then
				p = frame(pips, { Size = UDim2.fromOffset(36, 12), BackgroundColor3 = C.LINE, ZIndex = 4 })
				pipFrames[i] = p
			end
			p.Visible = true
			p.BackgroundColor3 = i <= have and INK_RED or Color3.fromRGB(58, 58, 62)
		elseif p then
			p.Visible = false
		end
	end
end

local function statsLine(id, st)
	local parts = {}
	if st.damage then table.insert(parts, ("Damage %d"):format(st.damage)) end
	if st.blades then table.insert(parts, ("%d Blades"):format(st.blades)) end
	if st.radius then table.insert(parts, ("Radius %.1f"):format(st.radius)) end
	if st.length then table.insert(parts, ("Reach %d"):format(st.length)) end
	if st.heal then table.insert(parts, ("Heals %d"):format(st.heal)) end
	if st.lifetime then table.insert(parts, ("Lasts %.1fs"):format(st.lifetime)) end
	if st.duration then table.insert(parts, ("Lasts %.1fs"):format(st.duration)) end
	table.insert(parts, ("Cooldown %.1fs"):format(st.cooldown))
	if st.kegare then table.insert(parts, ("%d Kegare"):format(st.kegare)) end
	return table.concat(parts, "   \u{00B7}   ")
end
local function refreshSpells(yen)
	local keg, spec = carried(SpellData.KEGARE_ITEM), specimens()
	specBig.Text = ("KEGARE CARRIED: %d      TAINTED SPECIMENS: %d"):format(keg, spec)
	for i, r in ipairs(spellRows) do
		local on = i == spellSel
		r.btn.BackgroundColor3 = on and Color3.fromRGB(38, 40, 44) or C.PANEL
		r.btn.BackgroundTransparency = on and 0 or 0.3
		r.stroke.Transparency = on and 0.15 or 0.85
		local lv = SpellData.level(player, r.id)
		local rsp = SpellData.SPELLS[r.id]
		if lv <= 0 and rsp.gachaOnly then
			r.lvl.Text = rsp.gachaRarity == "Mythic" and "\u{2605} 0.5% GACHA" or "COVERT GACHA"
			r.lvl.TextColor3 = rsp.gachaRarity == "Mythic" and Color3.fromRGB(255, 215, 0) or Color3.fromRGB(235, 75, 75)
		else
			r.lvl.Text = lv <= 0 and "SEALED" or (lv >= SpellData.MAX_LEVEL and "COMPLETE" or ("LV %d / %d"):format(lv, SpellData.MAX_LEVEL))
			r.lvl.TextColor3 = lv <= 0 and C.DIM or (lv >= SpellData.MAX_LEVEL and C.AMBER or C.BONE)
		end
		r.sub.Text = (rsp.ultimate and "ULTIMATE  \u{00B7}  " or (rsp.gachaOnly and "GRIMOIRE CASE  \u{00B7}  " or "")) .. rsp.element .. "  \u{00B7}  " .. (lv > 0 and keyLabel(r.id) or (rsp.gachaOnly and "GACHA LOCKED" or "SEALED"))
	end
	local r = spellRows[spellSel]
	if not r then return end
	local id = r.id
	local sp = SpellData.SPELLS[id]
	local lv = SpellData.level(player, id)
	sealGlyph.Text = sp.glyph
	bigGlyph.Text = sp.glyph
	-- Spell VFX / SFX Skin resolution & preview
	local skinList = (okCos and CosmeticCatalog and CosmeticCatalog.skinsForSpell) and CosmeticCatalog.skinsForSpell(id) or { { id = "Default", name = "Traditional Rite" } }
	local eqSkinId = tostring(player:GetAttribute("SpellSkin_" .. id) or "Default")
	local prevSkinId = previewSkinBySpell[id] or eqSkinId
	local curSk = skinList[1]
	for _, s in ipairs(skinList) do
		if s.id == prevSkinId then curSk = s break end
	end
	prevSkinId = curSk.id
	previewSkinBySpell[id] = prevSkinId
	local isSkinOwned = (prevSkinId == "Default") or (ownedSpellSkins[prevSkinId] == true) or (prevSkinId == eqSkinId)
	local isSkinEq = (prevSkinId == eqSkinId)
	local rm = (curSk.rarity and okLb and LootboxCatalog) and LootboxCatalog.getRarity(curSk.rarity) or nil
	local skinAccent = (curSk.primary) or (sp.color) or C.AMBER
	demoAccent.BackgroundColor3 = skinAccent
	demoBadge.Text = (sp.glyph or "") .. "   \u{00B7}   " .. (sp.element or "")
	demoBadge.TextColor3 = skinAccent
	spellDemo:setSpell(id, prevSkinId)
	skinBoxStroke.Color = rm and rm.color or C.LINE
	skinRarL.Text = rm and (rm.short .. "  (" .. #skinList .. ")") or ("DEFAULT  (" .. #skinList .. ")")
	skinRarL.TextColor3 = rm and rm.color or C.DIM
	skinPrevBtn.TextColor3 = #skinList > 1 and C.BONE or C.FAINT
	skinNextBtn.TextColor3 = #skinList > 1 and C.BONE or C.FAINT
	if isSkinEq then
		skinActionBtn.Text = "\u{2713} " .. curSk.name
		skinActionBtn.TextColor3 = C.GREEN
		skinActionBtn.BackgroundColor3 = Color3.fromRGB(24, 46, 32)
		skinActionStroke.Color = C.GREEN
	elseif isSkinOwned then
		skinActionBtn.Text = "EQUIP: " .. curSk.name
		skinActionBtn.TextColor3 = C.BONE
		skinActionBtn.BackgroundColor3 = Color3.fromRGB(32, 92, 54)
		skinActionStroke.Color = C.GREEN
	else
		skinActionBtn.Text = "\u{1F512} " .. curSk.name
		skinActionBtn.TextColor3 = rm and rm.color or C.DIM
		skinActionBtn.BackgroundColor3 = Color3.fromRGB(34, 24, 28)
		skinActionStroke.Color = rm and rm.color or C.LINE
	end
	dName.Text = sp.name .. "  " .. sp.jp
	dEffect.Text = (sp.ultimate and "ULTIMATE  \u{00B7}  " or "") .. sp.element .. " SPELL  \u{00B7}  " .. keyLabel(id)
	dLevel.Text = (lv <= 0 and sp.gachaOnly)
		and (sp.gachaRarity == "Mythic" and "\u{2605} 0.5% FORBIDDEN GACHA SPELL  \u{00B7}  ONMYO GRIMOIRE CASE" or "COVERT STRONG GACHA SPELL  \u{00B7}  ONMYO GRIMOIRE CASE")
		or (lv <= 0 and "SEALED - NOT YET LEARNED" or ("LEVEL %d OF %d"):format(lv, SpellData.MAX_LEVEL))
	setPips(lv, SpellData.MAX_LEVEL)
	local cur = statsLine(id, SpellData.stats(id, math.max(1, lv)))
	if lv <= 0 then
		dDesc.Text = sp.desc .. "\n\nLevel 1:  " .. cur
	elseif lv >= SpellData.MAX_LEVEL then
		dDesc.Text = sp.desc .. "\n\n" .. cur
	else
		dDesc.Text = sp.desc .. "\n\nNow:  " .. cur .. "\nNext:  " .. SpellData.describeNext(id, lv)
	end
	-- combos (names stay hidden until found in the ward)
	local combos = SpellData.combosFor(id)
	local found = 0
	for i, l in ipairs(comboLines) do
		local c = combos[i]
		if c then
			local seen = SpellData.seen(player, c.key)
			if seen then found += 1 end
			if c.secret and not seen then
				l.Text = '<font color="#74767A">???   \u{00B7}   a secret</font>'
			elseif seen then
				l.Text = ('<font color="#FFC446">%s</font><font color="#74767A">   \u{00B7}   with %s</font>'):format(c.name, c.partner)
			else
				l.Text = ('<font color="#B4B0A8">???</font><font color="#74767A">   \u{00B7}   with %s</font>'):format(c.partner)
			end
		else
			l.Text = ""
		end
	end
	comboTitle.Text = ("COMBOS   \u{00B7}   %d / %d FOUND"):format(found, #combos)
	local slotted = table.find(SpellData.loadout(player), id)
	for i, e in ipairs(equipBtns) do
		e.btn.Visible = not sp.ultimate
		e.btn.Text = "[" .. Keybinds.label("Spell" .. i) .. "]"
		local on = slotted == i
		e.stroke.Color = on and C.AMBER or C.LINE
		e.stroke.Transparency = on and 0 or 0.55
		e.btn.TextColor3 = (lv > 0) and (on and C.AMBER or C.BONE) or C.FAINT
	end
	equipTitle.Text = sp.ultimate and ("ALWAYS READY   \u{00B7}   HOLD [" .. SpellData.ULT_LABEL .. "]") or (lv > 0 and "EQUIP TO" or (sp.gachaOnly and "UNBOX IN GRIMOIRE CASE TO EQUIP" or "UNSEAL TO EQUIP"))
	local cost = SpellData.cost(id, lv + 1)
	local can = false
	if lv <= 0 and sp.gachaOnly then
		dSpec.Text = '<font color="#FFD700">Unbox in Onmyo Grimoire Case (Reliquary Cases) to unlock Lv 1. Duplicates auto-grant +1 Lv!</font>'
		dYen.Text = SYM .. " 50,000"
		dYen.TextColor3 = Color3.fromRGB(92, 224, 255)
		riteBtn.Text = "\u{2605} UNBOX IN ONMYO GRIMOIRE CASE"
		can = false
	elseif cost then
		local needK, needS, needY = cost.kegare or 0, cost.specimens or 0, cost.yen or 0
		local okK, okS, okY = keg >= needK, spec >= needS, yen >= needY
		can = okK and okS and okY
		local s = ('<font color="%s">%d</font><font color="#74767A">  /  %d carried</font>   Kegare'):format(okK and "#E8E0D2" or "#E24034", needK, keg)
		if needS > 0 then
			s ..= ('   <font color="%s">+ %d</font> Specimen%s'):format(okS and "#E8E0D2" or "#E24034", needS, needS > 1 and "s" or "")
		end
		dSpec.Text = s
		dYen.Text = SYM .. " " .. fmt(needY)
		dYen.TextColor3 = okY and C.AMBER or Color3.fromRGB(150, 80, 72)
		riteBtn.Text = lv <= 0 and "UNSEAL" or "PURIFY"
	else
		dSpec.Text = '<font color="#9C988F">Nothing more to offer. This spell is at full strength.</font>'
		dYen.Text = ""
		riteBtn.Text = "COMPLETE"
	end
	riteBtn.TextColor3 = can and C.BONE or C.DIM
	riteStroke.Transparency = can and 0.3 or 0.8
	if os.clock() > statusUntil then
		statusText.Text = (cost and keg < (cost.kegare or 0)) and "Kegare comes from draining bodies in the ward. Extract with it and bring it here." or ""
		statusText.TextColor3 = C.DIM
	end
end

local function refresh()
	local yen = tonumber(player:GetAttribute("Yen")) or 0
	local spec = specimens()
	walletBig.Text = SYM .. " " .. fmt(yen)
	if mode == "spells" then refreshSpells(yen) return end
	specBig.Text = ("TAINTED SPECIMENS CARRIED: %d"):format(spec)
	for i, r in ipairs(rows) do
		local on = i == selected
		r.btn.BackgroundColor3 = on and Color3.fromRGB(38, 40, 44) or C.PANEL
		r.btn.BackgroundTransparency = on and 0 or 0.3
		r.stroke.Transparency = on and 0.15 or 0.85
		local have, max = levelOf(r.ofuda.key), #r.ofuda.levels
		r.lvl.Text = have >= max and "COMPLETE" or ("LV %d / %d"):format(have, max)
		r.lvl.TextColor3 = have >= max and C.AMBER or (have > 0 and C.BONE or C.DIM)
	end
	local o = rows[selected] and rows[selected].ofuda
	if not o then return end
	local have, max = levelOf(o.key), #o.levels
	sealGlyph.Text = o.kanji
	bigGlyph.Text = o.kanji
	dName.Text = o.name
	dEffect.Text = o.effect .. " per level"
	dLevel.Text = ("LEVEL %d OF %d"):format(have, max)
	setPips(have, max)
	dDesc.Text = o.blurb
	local cost = o.levels[have + 1]
	local can = false
	if cost then
		local okSpec, okYen = spec >= cost.specimens, yen >= cost.yen
		can = okSpec and okYen
		dSpec.Text = ('<font color="%s">%d</font><font color="#74767A">  /  %d carried</font>   Tainted Specimen%s'):format(
			okSpec and "#E8E0D2" or "#E24034", cost.specimens, spec, cost.specimens > 1 and "s" or "")
		dYen.Text = SYM .. " " .. fmt(cost.yen)
		dYen.TextColor3 = okYen and C.AMBER or Color3.fromRGB(150, 80, 72)
		riteBtn.Text = "PURIFY"
	else
		dSpec.Text = '<font color="#9C988F">Nothing more to offer. This ofuda is at full strength.</font>'
		dYen.Text = ""
		riteBtn.Text = "COMPLETE"
	end
	riteBtn.TextColor3 = can and C.BONE or C.DIM
	riteStroke.Transparency = can and 0.3 or 0.8
	if os.clock() > statusUntil then
		if cost and spec < cost.specimens then
			statusText.Text = "Tainted Specimens come from bodies in the ward, now and then. Extract with them and bring them here."
			statusText.TextColor3 = C.DIM
		else
			statusText.Text = ""
		end
	end
end

local function spellRite()
	local r = spellRows[spellSel]
	if busy or not r or not spellRequest then return end
	local id = r.id
	local sp = SpellData.SPELLS[id]
	local lv = SpellData.level(player, id)
	if lv <= 0 and sp.gachaOnly then
		setStatus(sp.name .. " can only be unlocked from the Onmyo Grimoire Case in Reliquary Cases!", Color3.fromRGB(255, 215, 0))
		MenuKit.sound(MenuKit.SND.click, 0.3, 0.7)
		return
	end
	local cost = SpellData.cost(id, lv + 1)
	if not cost then
		setStatus(sp.name .. " is already at full strength.", C.DIM)
		return
	end
	busy = true
	local okCall, ok, result = pcall(function() return spellRequest:InvokeServer(id) end)
	busy = false
	if okCall and ok then
		MenuKit.sound(SND_RITE, 0.5)
		local level = type(result) == "table" and tonumber(result.level) or SpellData.level(player, id)
		setStatus(level == 1 and ("The seal breaks. You know %s now."):format(sp.name) or ("The shrine accepts the offering. %s - level %d."):format(sp.name, level), C.GREEN)
		strip.BackgroundColor3 = Color3.fromRGB(255, 240, 200)
		tween(strip, 1.2, { BackgroundColor3 = PAPER })
		demoStroke.Color = C.AMBER
		tween(demoStroke, 1.2, { Color = C.LINE })
		spellDemo:replay()
		if _G.PushPickupFeed and (cost.kegare or 0) > 0 then
			pcall(_G.PushPickupFeed, SpellData.KEGARE_ITEM, cost.kegare, { header = "OFFERED TO THE SHRINE", color = INK_RED })
		end
	else
		setStatus(okCall and tostring(result) or "The shrine is silent.", C.RED)
		MenuKit.sound(MenuKit.SND.click, 0.3, 0.6)
	end
	refresh()
end

equipSelected = function(slot)
	local r = spellRows[spellSel]
	if busy or mode ~= "spells" or not r or not spellEquip then return end
	local sp = SpellData.SPELLS[r.id]
	if sp.ultimate then return end
	if SpellData.level(player, r.id) <= 0 then
		setStatus(sp.name .. " is still sealed. Unseal it first.", C.RED)
		return
	end
	busy = true
	local okCall, ok, res = pcall(function() return spellEquip:InvokeServer(r.id, slot) end)
	busy = false
	if okCall and ok then
		MenuKit.sound(MenuKit.SND.click, 0.35)
		setStatus(("%s is ready on [%s]."):format(sp.name, Keybinds.label("Spell" .. slot)), C.GREEN)
	else
		setStatus(okCall and tostring(res) or "The shrine is silent.", C.RED)
		MenuKit.sound(MenuKit.SND.click, 0.3, 0.6)
	end
	refresh()
end

local kegReg = ItemRegistry.get(SpellData.KEGARE_ITEM)
local function setMode(m)
	if mode == m then return end
	mode = m
	list.Visible = m == "ofuda"
	filterBar.Visible = m == "spells"
	spellList.Visible = m == "spells"
	for key, t in pairs(tabs) do
		t.btn.TextColor3 = key == m and C.BONE or C.DIM
		t.bar.Visible = key == m
	end
	local reg = m == "spells" and kegReg or specReg
	if reg then MenuKit.setIcon(specIcon, reg.icon) end
	local isSpells = m == "spells"
	strip.Visible = not isSpells
	spellDemoBox.Visible = isSpells
	spellSkinBox.Visible = isSpells
	spellDemo:setActive(open_ and isSpells)
	local colX = isSpells and 344 or 240
	local colW = isSpells and 426 or 520
	dName.Position = UDim2.fromOffset(colX, isSpells and 40 or 50)
	dName.Size = UDim2.fromOffset(colW, 48)
	dEffect.Position = UDim2.fromOffset(colX, isSpells and 92 or 104)
	dEffect.Size = UDim2.fromOffset(colW, 28)
	dLevel.Position = UDim2.fromOffset(colX, isSpells and 128 or 144)
	dLevel.Size = UDim2.fromOffset(colW, 18)
	pips.Position = UDim2.fromOffset(colX, isSpells and 152 or 170)
	dDesc.Position = UDim2.fromOffset(colX, isSpells and 182 or 210)
	dDesc.TextSize = isSpells and 15 or 19
	dDesc.Size = UDim2.fromOffset(colW, isSpells and 136 or 150)
	spellExtras.Position = UDim2.fromOffset(colX, 326)
	spellExtras.Size = UDim2.fromOffset(colW, 144)
	comboTitle.Size = UDim2.fromOffset(colW, 16)
	for _, cl in ipairs(comboLines) do cl.Size = UDim2.fromOffset(colW, 17) end
	spellExtras.Visible = isSpells
	footer.Text = isSpells and FOOT_SPELLS or FOOT_OFUDA
	statusUntil = 0
	MenuKit.sound(MenuKit.SND.click, 0.25)
	refresh()
end
tabOfuda.Activated:Connect(function() setMode("ofuda") end)
tabSpells.Activated:Connect(function() setMode("spells") end)
tabs.spells.btn.TextColor3 = C.DIM
tabs.spells.bar.Visible = false

local function rite()
	if mode == "spells" then spellRite() return end
	local r = rows[selected]
	if busy or not r then return end
	local o = r.ofuda
	local cost = o.levels[levelOf(o.key) + 1]
	if not cost then
		setStatus("This ofuda is already at full strength.", C.DIM)
		return
	end
	busy = true
	local okCall, ok, result = pcall(function() return shrineRequest:InvokeServer(o.key) end)
	busy = false
	if okCall and ok then
		MenuKit.sound(SND_RITE, 0.5)
		local level = type(result) == "table" and tonumber(result.level) or levelOf(o.key)
		setStatus(("The shrine accepts the offering. %s - level %d."):format(o.name, level), C.GREEN)
		strip.BackgroundColor3 = Color3.fromRGB(255, 240, 200)
		tween(strip, 1.2, { BackgroundColor3 = PAPER })
		if _G.PushPickupFeed then
			pcall(_G.PushPickupFeed, "TaintedSpecimen", cost.specimens, { header = "OFFERED TO THE SHRINE", color = INK_RED })
		end
	else
		setStatus(okCall and tostring(result) or "The shrine is silent.", C.RED)
		MenuKit.sound(MenuKit.SND.click, 0.3, 0.6)
	end
	refresh()
end
riteBtn.Activated:Connect(rite)

-- Spell Skin cycling, SFX preview & equip buttons
local function playPreviewSfx(id, skinId)
	local sk = (okCos and CosmeticCatalog and CosmeticCatalog.getSpellSkin) and CosmeticCatalog.getSpellSkin(skinId) or nil
	local sid = (sk and sk.soundPack and sk.soundPack.cast) or (SpellData.SOUNDS and SpellData.SOUNDS.cast) or "rbxassetid://186311262"
	local pitch = (sk and sk.soundPack and sk.soundPack.pitch) or 1.0
	MenuKit.sound(sid, 0.42, pitch)
end
local function cycleSpellSkin(delta)
	local r = spellRows[spellSel]
	if not r or not (okCos and CosmeticCatalog and CosmeticCatalog.skinsForSpell) then return end
	local skins = CosmeticCatalog.skinsForSpell(r.id)
	if #skins <= 1 then MenuKit.sound(MenuKit.SND.click, 0.18, 0.7) return end
	local curId = previewSkinBySpell[r.id] or tostring(player:GetAttribute("SpellSkin_" .. r.id) or "Default")
	local idx = 1
	for i, s in ipairs(skins) do if s.id == curId then idx = i break end end
	idx = ((idx - 1 + delta) % #skins) + 1
	previewSkinBySpell[r.id] = skins[idx].id
	spellDemo:setSpell(r.id, skins[idx].id)
	spellDemo:replay()
	playPreviewSfx(r.id, skins[idx].id)
	refresh()
end
skinPrevBtn.Activated:Connect(function() cycleSpellSkin(-1) end)
skinNextBtn.Activated:Connect(function() cycleSpellSkin(1) end)
skinSfxBtn.Activated:Connect(function()
	local r = spellRows[spellSel]
	if not r then return end
	local curId = previewSkinBySpell[r.id] or tostring(player:GetAttribute("SpellSkin_" .. r.id) or "Default")
	spellDemo:replay()
	playPreviewSfx(r.id, curId)
end)
skinActionBtn.Activated:Connect(function()
	local r = spellRows[spellSel]
	if busy or not r or not cosmeticRemote then return end
	local curId = previewSkinBySpell[r.id] or "Default"
	local eqId = tostring(player:GetAttribute("SpellSkin_" .. r.id) or "Default")
	if curId == eqId then
		playPreviewSfx(r.id, curId)
		spellDemo:replay()
		return
	end
	if curId ~= "Default" and not ownedSpellSkins[curId] then
		setStatus("Unbox this Spell Skin in the Onmyo Grimoire Case (Reliquary Cases)!", C.AMBER)
		MenuKit.sound(MenuKit.SND.click, 0.25, 0.7)
		return
	end
	busy = true
	local ok, res = pcall(function() return cosmeticRemote:InvokeServer("equipSpellSkin", r.id, curId) end)
	busy = false
	if ok and type(res) == "table" and res.ok then
		if res.data and res.data.owned and res.data.owned.SpellSkins then
			ownedSpellSkins = res.data.owned.SpellSkins
		end
		playPreviewSfx(r.id, curId)
		spellDemo:replay()
		setStatus(res.msg or "Spell Skin equipped!", C.GREEN)
	else
		setStatus(ok and tostring(res and res.msg) or "Could not equip Spell Skin.", C.RED)
	end
	refresh()
end)

---------------------------------------------------------------------------
-- Open / close
---------------------------------------------------------------------------
local altarPart = nil
local function close()
	if not open_ then return end
	open_ = false
	spellDemo:setActive(false)
	gui.Enabled = false
	MenuKit.blur("ShrineMenu", false)
	MenuKit.popFocus("ShrineMenu")
end

local function open(part)
	if open_ or not MenuKit.canOpen() then return end
	altarPart = part
	open_ = true
	MenuKit.pushFocus("ShrineMenu")
	MenuKit.blur("ShrineMenu", true)
	gui.Enabled = true
	backdrop.BackgroundTransparency = 1
	tween(backdrop, 0.25, { BackgroundTransparency = 0.15 })
	listPanel.Position = UDim2.fromOffset(120, 170)
	tween(listPanel, 0.3, { Position = UDim2.fromOffset(150, 170) }, Enum.EasingStyle.Quint)
	statusText.Text = ""
	statusUntil = 0
	table.clear(previewSkinBySpell)
	if cosmeticRemote then
		task.spawn(function()
			local ok, res = pcall(function() return cosmeticRemote:InvokeServer("get") end)
			if ok and type(res) == "table" and type(res.data) == "table" and type(res.data.owned) == "table" then
				ownedSpellSkins = res.data.owned.SpellSkins or {}
				if open_ then refresh() end
			end
		end)
	end
	refresh()
	spellDemo:setActive(mode == "spells")
	if mode == "spells" then spellDemo:replay() end
	MenuKit.sound(MenuKit.SND.click, 0.3)
end
closeBtn.Activated:Connect(close)
_G.OpenShrine = open

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt:GetAttribute("Shrine") == true then open(prompt.Parent) end
end)

UIS.InputBegan:Connect(function(input)
	if not open_ then return end
	local k = input.KeyCode
	if k == Enum.KeyCode.Backspace or k == Enum.KeyCode.Escape or k == Enum.KeyCode.ButtonB then
		close()
	elseif mode == "spells" and (k == Enum.KeyCode.One or k == Enum.KeyCode.Two or k == Enum.KeyCode.Three) then
		equipSelected(k == Enum.KeyCode.One and 1 or (k == Enum.KeyCode.Two and 2 or 3))
	elseif k == Enum.KeyCode.Left or k == Enum.KeyCode.Right or k == Enum.KeyCode.ButtonL1 or k == Enum.KeyCode.ButtonR1 then
		setMode(mode == "ofuda" and "spells" or "ofuda")
	elseif k == Enum.KeyCode.Up or k == Enum.KeyCode.W or k == Enum.KeyCode.DPadUp then
		if mode == "spells" then
			local vis = {}
			for i, r in ipairs(spellRows) do if r.btn.Visible then table.insert(vis, i) end end
			if #vis > 0 then
				local p = table.find(vis, spellSel) or 1
				spellSel = vis[(p - 2) % #vis + 1]
				scrollToSpell(spellSel)
			end
		else
			selected = (selected - 2) % #rows + 1
		end
		MenuKit.sound(MenuKit.SND.hover, 0.15)
	elseif k == Enum.KeyCode.Down or k == Enum.KeyCode.S or k == Enum.KeyCode.DPadDown then
		if mode == "spells" then
			local vis = {}
			for i, r in ipairs(spellRows) do if r.btn.Visible then table.insert(vis, i) end end
			if #vis > 0 then
				local p = table.find(vis, spellSel) or 1
				spellSel = vis[p % #vis + 1]
				scrollToSpell(spellSel)
			end
		else
			selected = selected % #rows + 1
		end
		MenuKit.sound(MenuKit.SND.hover, 0.15)
	elseif k == Enum.KeyCode.Return or k == Enum.KeyCode.KeypadEnter or k == Enum.KeyCode.ButtonA then
		rite()
	end
end)

local acc = 0
RunService.Heartbeat:Connect(function(dt)
	if not open_ then return end
	if _G.MENU_OPEN or player:GetAttribute("InGame") == true then close() return end
	acc += dt
	if acc < 0.15 then return end
	acc = 0
	refresh()
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if altarPart and hrp and (hrp.Position - altarPart.Position).Magnitude > WardInfo.Shrine.range + 4 then close() end
end)

local died = HG.Remotes:FindFirstChild("PlayerDied")
if died then died.OnClientEvent:Connect(close) end
