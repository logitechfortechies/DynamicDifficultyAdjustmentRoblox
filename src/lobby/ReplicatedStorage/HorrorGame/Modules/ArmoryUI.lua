-- ArmoryUI (client, ReplicatedStorage.HorrorGame.Modules)
-- High-Poly 3D Weapon Skin Armory + Flashlight Lenses & Survivor Titles Yen Sinks.
-- Embedded inside LobbyHub's ARMORY tab; pairs with WeaponSkinViewport & LootboxUI.

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local HG     = ReplicatedStorage:WaitForChild("HorrorGame")
local Mods   = HG:WaitForChild("Modules")
local Remotes = HG:WaitForChild("Remotes")

local MenuKit         = require(Mods:WaitForChild("MenuKit"))
local WardInfo        = require(Mods:WaitForChild("WardInfo"))
local CosmeticCatalog = require(Mods:WaitForChild("CosmeticCatalog"))
local GunReg, Exclusives = require(Mods:WaitForChild("ItemRegistry")), require(Mods:WaitForChild("Exclusives"))
local function hits(id) -- what one round does, as a number
	local d = GunReg.get(id)
	if not d or d.isWeapon ~= true or d.launcher or not tonumber(d.damage) then return nil end
	return ("%d"):format(d.damage) .. ((tonumber(d.pellets) or 1) > 1 and " x" .. d.pellets or ""), d
end
local LootboxCatalog  = require(Mods:WaitForChild("LootboxCatalog"))
local SpellData       = require(Mods:WaitForChild("SpellData"))
local WeaponViewport  = require(Mods:WaitForChild("WeaponSkinViewport"))
local SpellViewport   = require(Mods:WaitForChild("SpellDemoViewport"))

local C = table.clone(MenuKit.C)
C.AMBER = Color3.fromRGB(192, 44, 40)
local GOLD = Color3.fromRGB(206, 174, 116)
local frame, text, new = MenuKit.frame, MenuKit.text, MenuKit.new
local OSW, GOT = MenuKit.oswald, MenuKit.gotham
local SYM = WardInfo.Currency.symbol
local fmtYen = WardInfo.formatYen

local function track(s)
	local out = {}
	for _, cp in utf8.codes(s) do table.insert(out, utf8.char(cp)) end
	return table.concat(out, "\u{2009}")
end

local M = {}

function M.mount(parentFrame, callbacks)
	callbacks = callbacks or {}
	local say = callbacks.say or function() end
	local openCases = callbacks.openCases or function() end
	local openTrade = callbacks.openTrade or function() end
	local onRefreshPlay = callbacks.onRefreshPlay or function() end
	local field = callbacks.field == true -- (Dec 24 2026) shown in the Tab menu: no cases or trades from here unless we are in the lobby
	local canCases = callbacks.canCases ~= false

	local cosmeticRemote = Remotes:WaitForChild("CosmeticRemote", 15)
	local cosState = { owned = {}, counts = { WeaponSkins = {}, SpellSkins = {}, SpellScrolls = {} }, equipped = {}, weaponEquipped = {}, spellEquipped = {} }
	local subTab = "skins"
	local selWeaponId = CosmeticCatalog.WEAPONS[1].id
	local selSkinId = "Standard"
	local selSpellId = SpellData.ORDER[1] or "Kitsunebi"
	local selSpellSkinId = "Default"
	local selScrollId = (CosmeticCatalog.ITEMS.SpellUnlocks and CosmeticCatalog.ITEMS.SpellUnlocks[1] and CosmeticCatalog.ITEMS.SpellUnlocks[1].id) or "SPELL_Amaterasu"
	local busy = false
	local tabVisible = false
	local function countOf(cat, id)
		local c = cosState.counts and cosState.counts[cat]
		return (c and tonumber(c[id])) or 0
	end

	local function clear(f)
		for _, c in ipairs(f:GetChildren()) do
			if c:IsA("GuiObject") then c:Destroy() end
		end
	end

	local function panel(parent, pos, sz, z)
		local p = frame(parent, { Position = pos, Size = sz, BackgroundColor3 = C.INK, BackgroundTransparency = 0.16, ZIndex = z or 2 })
		MenuKit.stroke(p, C.LINE, 0.72)
		return p
	end

	local function makeBtn(parent, label, pos, sz, bg, col, z)
		local b = new("TextButton", {
			Text = label, AutoButtonColor = false, FontFace = OSW(Enum.FontWeight.Bold), TextSize = 17,
			TextColor3 = col or C.BONE, BackgroundColor3 = bg or Color3.fromRGB(44, 46, 52),
			BackgroundTransparency = 0.08, BorderSizePixel = 0, Position = pos, Size = sz, ZIndex = z or 5, Parent = parent,
		})
		local st = MenuKit.stroke(b, C.LINE, 0.55)
		b.MouseEnter:Connect(function() MenuKit.sound(MenuKit.SND.hover, 0.12); st.Transparency = 0.2 end)
		b.MouseLeave:Connect(function() st.Transparency = 0.55 end)
		return b, st
	end

	local head = panel(parentFrame, UDim2.fromOffset(40, 0), UDim2.fromOffset(1840, 92), 2)
	frame(head, { Size = UDim2.fromOffset(48, 3), BackgroundColor3 = C.AMBER, ZIndex = 3 })
	text(head, track("ARMORY & SKINS"), { font = OSW(Enum.FontWeight.Bold), size = 32, color = C.BONE, sz = UDim2.fromOffset(420, 38), pos = UDim2.fromOffset(26, 12), z = 3 })
	text(head, "SKINS, SPELLS, LENSES AND TITLES  \u{00B7}  SAVED PERMANENTLY", { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.DIM, sz = UDim2.fromOffset(680, 16), pos = UDim2.fromOffset(28, 56), z = 3 })

	local btnSubSkins = makeBtn(head, "WEAPON SKINS", UDim2.fromOffset(660, 22), UDim2.fromOffset(158, 48), Color3.fromRGB(128, 24, 24), C.BONE, 4)
	local btnSubLoadout = makeBtn(head, "SPELL LOADOUT", UDim2.fromOffset(828, 22), UDim2.fromOffset(170, 48), Color3.fromRGB(36, 37, 41), C.SOFT, 4) -- (Dec 22) SpellLoadoutUI
	local btnSubSpells = makeBtn(head, "SPELL SKINS", UDim2.fromOffset(1008, 22), UDim2.fromOffset(144, 48), Color3.fromRGB(36, 37, 41), C.SOFT, 4)
	local btnSubScrolls = makeBtn(head, "SPELL SCROLLS", UDim2.fromOffset(1162, 22), UDim2.fromOffset(176, 48), Color3.fromRGB(36, 37, 41), GOLD, 4)
	local btnSubVanity = makeBtn(head, "LENSES & TITLES", UDim2.fromOffset(1348, 22), UDim2.fromOffset(180, 48), Color3.fromRGB(36, 37, 41), C.SOFT, 4)
	local btnGotoCases, stGotoCases = makeBtn(head, "GACHA", UDim2.fromOffset(1544, 22), UDim2.fromOffset(272, 48), Color3.fromRGB(44, 46, 50), GOLD, 4)
	stGotoCases.Color = GOLD
	btnGotoCases.Visible = canCases

	-- VIEW 0: SPELL LOADOUT (which three spells sit on the keys)
	local loadoutView = frame(parentFrame, { Position = UDim2.fromOffset(40, 108), Size = UDim2.fromOffset(1840, 694), BackgroundTransparency = 1, ZIndex = 2, Visible = false })
	local loadoutPage = nil
	do
		local m = Mods:WaitForChild("SpellLoadoutUI", 5)
		local ok, res = pcall(function() return require(m).mount(loadoutView, { say = say, openCases = openCases, onChanged = onRefreshPlay }) end)
		if ok then loadoutPage = res else warn("[ArmoryUI] SpellLoadoutUI: " .. tostring(res)) end
	end

	-- VIEW 1: 3D WEAPON SKINS
	local skinsView = frame(parentFrame, { Position = UDim2.fromOffset(40, 108), Size = UDim2.fromOffset(1840, 694), BackgroundTransparency = 1, ZIndex = 2 })

	local gunCol = panel(skinsView, UDim2.fromOffset(0, 0), UDim2.fromOffset(390, 694), 2)
	frame(gunCol, { Size = UDim2.fromOffset(40, 2), BackgroundColor3 = C.AMBER, ZIndex = 3 })
	text(gunCol, track("FIREARMS"), { font = OSW(Enum.FontWeight.Medium), size = 20, sz = UDim2.fromOffset(340, 26), pos = UDim2.fromOffset(20, 14), z = 3 })
	local gunScroll = new("ScrollingFrame", {
		Position = UDim2.fromOffset(12, 50), Size = UDim2.fromOffset(366, 632), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 4, ScrollBarImageColor3 = C.LINE, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 3, Parent = gunCol,
	})
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = gunScroll })

	local stageCol = panel(skinsView, UDim2.fromOffset(412, 0), UDim2.fromOffset(900, 694), 2)
	local stageBar = frame(stageCol, { Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = GOLD, ZIndex = 4 })
	local stageRarL = text(stageCol, "", { font = GOT(Enum.FontWeight.Bold), size = 12, color = GOLD, sz = UDim2.fromOffset(600, 18), pos = UDim2.fromOffset(26, 18), z = 4 })
	local stageTitleL = text(stageCol, "", { font = OSW(Enum.FontWeight.Bold), size = 38, color = C.BONE, sz = UDim2.fromOffset(640, 44), pos = UDim2.fromOffset(26, 36), z = 4 })
	local stageStatusL = text(stageCol, "", { font = OSW(Enum.FontWeight.Bold), size = 18, color = C.GREEN, sz = UDim2.fromOffset(240, 28), pos = UDim2.fromOffset(874, 42), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 4 })

	local vpBox = frame(stageCol, { Position = UDim2.fromOffset(26, 94), Size = UDim2.fromOffset(848, 430), BackgroundColor3 = Color3.fromRGB(10, 12, 17), BackgroundTransparency = 0.08, ClipsDescendants = true, ZIndex = 3 })
	MenuKit.stroke(vpBox, C.LINE, 0.55)
	local weaponVP = WeaponViewport.create(vpBox)
	text(vpBox, "DRAG TO ORBIT 360\u{00B0}  \u{00B7}  LIVE 3D MODEL PREVIEW", { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.DIM, sz = UDim2.fromOffset(420, 18), pos = UDim2.fromOffset(14, 404), z = 9 })

	local stageDescL = text(stageCol, "", { size = 16, color = C.SOFT, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(848, 48), pos = UDim2.fromOffset(26, 538), z = 4 })
	local actionBtn, actionStroke = makeBtn(stageCol, "EQUIP SKIN", UDim2.fromOffset(26, 608), UDim2.fromOffset(848, 60), Color3.fromRGB(128, 24, 24), C.BONE, 5)
	actionBtn.TextSize = 24
	-- the parts of this gun: free, from here or from the Tab menu, wherever you are
	local partsBtn = makeBtn(stageCol, "PARTS", UDim2.fromOffset(664, 608), UDim2.fromOffset(210, 60), Color3.fromRGB(44, 46, 50), C.BONE, 6)
	partsBtn.TextSize = 24
	partsBtn.Activated:Connect(function()
		if not _G.OpenParts then return end
		MenuKit.sound(MenuKit.SND.click, 0.3)
		local id, back = selWeaponId, nil
		if _G.FIELD_MENU_OPEN and _G.CloseFieldMenu then _G.CloseFieldMenu() back = function() if _G.OpenFieldMenu then _G.OpenFieldMenu("armory") end end
		elseif _G.IsLobbyHubOpen and _G.IsLobbyHubOpen() then _G.CloseLobbyHub() back = function() if _G.OpenLobbyHub then _G.OpenLobbyHub("ARMORY") end end end
		task.wait(0.15)
		if not _G.OpenParts(id, back) and back then back() end
	end)
	local sellSkinBtn = makeBtn(stageCol, "SELL DUPE", UDim2.fromOffset(430, 608), UDim2.fromOffset(224, 60), Color3.fromRGB(44, 46, 50), GOLD, 6)
	sellSkinBtn.TextSize = 18
	sellSkinBtn.Visible = false

	local skinCol = panel(skinsView, UDim2.fromOffset(1334, 0), UDim2.fromOffset(506, 694), 2)
	frame(skinCol, { Size = UDim2.fromOffset(40, 2), BackgroundColor3 = GOLD, ZIndex = 3 })
	local skinColTitle = text(skinCol, track("AVAILABLE FINISHES"), { font = OSW(Enum.FontWeight.Medium), size = 20, sz = UDim2.fromOffset(460, 26), pos = UDim2.fromOffset(20, 14), z = 3 })
	local skinScroll = new("ScrollingFrame", {
		Position = UDim2.fromOffset(14, 50), Size = UDim2.fromOffset(478, 632), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 4, ScrollBarImageColor3 = GOLD, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 3, Parent = skinCol,
	})
	new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = skinScroll })

	-- VIEW 2: 3D SPELL VFX & SFX SKINS
	local spellSkinsView = frame(parentFrame, { Position = UDim2.fromOffset(40, 108), Size = UDim2.fromOffset(1840, 694), BackgroundTransparency = 1, ZIndex = 2, Visible = false })

	local spCol = panel(spellSkinsView, UDim2.fromOffset(0, 0), UDim2.fromOffset(390, 694), 2)
	frame(spCol, { Size = UDim2.fromOffset(40, 2), BackgroundColor3 = Color3.fromRGB(138, 176, 194), ZIndex = 3 })
	text(spCol, track("ONMYODO SPELLS (" .. #SpellData.ORDER .. ")"), { font = OSW(Enum.FontWeight.Medium), size = 20, sz = UDim2.fromOffset(340, 26), pos = UDim2.fromOffset(20, 14), z = 3 })
	local spScroll = new("ScrollingFrame", {
		Position = UDim2.fromOffset(12, 50), Size = UDim2.fromOffset(366, 632), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 4, ScrollBarImageColor3 = C.LINE, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 3, Parent = spCol,
	})
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = spScroll })

	local spStageCol = panel(spellSkinsView, UDim2.fromOffset(412, 0), UDim2.fromOffset(900, 694), 2)
	local spStageBar = frame(spStageCol, { Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = GOLD, ZIndex = 4 })
	local spStageRarL = text(spStageCol, "", { font = GOT(Enum.FontWeight.Bold), size = 12, color = GOLD, sz = UDim2.fromOffset(600, 18), pos = UDim2.fromOffset(26, 18), z = 4 })
	local spStageTitleL = text(spStageCol, "", { font = OSW(Enum.FontWeight.Bold), size = 38, color = C.BONE, sz = UDim2.fromOffset(640, 44), pos = UDim2.fromOffset(26, 36), z = 4 })
	local spStageStatusL = text(spStageCol, "", { font = OSW(Enum.FontWeight.Bold), size = 18, color = C.GREEN, sz = UDim2.fromOffset(240, 28), pos = UDim2.fromOffset(874, 42), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 4 })

	local spVpBox = frame(spStageCol, { Position = UDim2.fromOffset(26, 94), Size = UDim2.fromOffset(848, 430), BackgroundColor3 = Color3.fromRGB(10, 12, 17), BackgroundTransparency = 0.08, ClipsDescendants = true, ZIndex = 3 })
	MenuKit.stroke(spVpBox, C.LINE, 0.55)
	local spellVP = SpellViewport.create(spVpBox)
	spellVP:setActive(false)
	text(spVpBox, "DRAG TO ORBIT 360\u{00B0}  \u{00B7}  LIVE 3D SPELL VFX & SFX PREVIEW", { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.DIM, sz = UDim2.fromOffset(460, 18), pos = UDim2.fromOffset(14, 404), z = 9 })
	local spSfxBtn = makeBtn(spVpBox, "PREVIEW SFX + ANIM", UDim2.fromOffset(660, 388), UDim2.fromOffset(176, 32), Color3.fromRGB(44, 46, 50), GOLD, 10)
	spSfxBtn.TextSize = 13

	local spStageDescL = text(spStageCol, "", { size = 16, color = C.SOFT, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(848, 48), pos = UDim2.fromOffset(26, 538), z = 4 })
	local spActionBtn, spActionStroke = makeBtn(spStageCol, "EQUIP SPELL SKIN", UDim2.fromOffset(26, 608), UDim2.fromOffset(848, 60), Color3.fromRGB(128, 24, 24), C.BONE, 5)
	spActionBtn.TextSize = 24
	local sellSpSkinBtn = makeBtn(spStageCol, "SELL DUPE", UDim2.fromOffset(604, 608), UDim2.fromOffset(270, 60), Color3.fromRGB(44, 46, 50), GOLD, 6)
	sellSpSkinBtn.TextSize = 18
	sellSpSkinBtn.Visible = false

	local spSkinCol = panel(spellSkinsView, UDim2.fromOffset(1334, 0), UDim2.fromOffset(506, 694), 2)
	frame(spSkinCol, { Size = UDim2.fromOffset(40, 2), BackgroundColor3 = GOLD, ZIndex = 3 })
	local spSkinColTitle = text(spSkinCol, track("SPELL VFX SKINS"), { font = OSW(Enum.FontWeight.Medium), size = 20, sz = UDim2.fromOffset(460, 26), pos = UDim2.fromOffset(20, 14), z = 3 })
	local spSkinScroll = new("ScrollingFrame", {
		Position = UDim2.fromOffset(14, 50), Size = UDim2.fromOffset(478, 632), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 4, ScrollBarImageColor3 = GOLD, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 3, Parent = spSkinCol,
	})
	new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = spSkinScroll })

	-- VIEW 2B: TRADABLE GACHA SPELL SCROLLS (CONSUME +1 LV, SELL FOR YEN, OR TRADE!)
	local scrollsView = frame(parentFrame, { Position = UDim2.fromOffset(40, 108), Size = UDim2.fromOffset(1840, 694), BackgroundTransparency = 1, ZIndex = 2, Visible = false })
	local scListCol = panel(scrollsView, UDim2.fromOffset(0, 0), UDim2.fromOffset(720, 694), 2)
	frame(scListCol, { Size = UDim2.fromOffset(44, 2), BackgroundColor3 = GOLD, ZIndex = 3 })
	text(scListCol, track("TRADABLE GACHA SPELL SCROLLS"), { font = OSW(Enum.FontWeight.Medium), size = 21, sz = UDim2.fromOffset(660, 26), pos = UDim2.fromOffset(20, 14), z = 3 })
	text(scListCol, "DUPLICATE GACHA SPELL PULLS ARE STORED AS SCROLLS  \u{00B7}  USE FOR +1 LV, SELL, OR TRADE!", { font = GOT(Enum.FontWeight.Bold), size = 10, color = C.DIM, sz = UDim2.fromOffset(680, 14), pos = UDim2.fromOffset(20, 44), z = 3 })
	local scScroll = new("ScrollingFrame", {
		Position = UDim2.fromOffset(16, 68), Size = UDim2.fromOffset(688, 610), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 4, ScrollBarImageColor3 = GOLD, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 3, Parent = scListCol,
	})
	new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = scScroll })

	local scStageCol = panel(scrollsView, UDim2.fromOffset(742, 0), UDim2.fromOffset(1098, 694), 2)
	local scStageBar = frame(scStageCol, { Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = GOLD, ZIndex = 4 })
	local scStageRarL = text(scStageCol, "", { font = GOT(Enum.FontWeight.Bold), size = 12, color = GOLD, sz = UDim2.fromOffset(720, 18), pos = UDim2.fromOffset(28, 18), z = 4 })
	local scStageTitleL = text(scStageCol, "", { font = OSW(Enum.FontWeight.Bold), size = 38, color = C.BONE, sz = UDim2.fromOffset(720, 44), pos = UDim2.fromOffset(28, 36), z = 4 })
	local scStageStatusL = text(scStageCol, "", { font = OSW(Enum.FontWeight.Bold), size = 20, color = GOLD, sz = UDim2.fromOffset(320, 28), pos = UDim2.fromOffset(1070, 42), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 4 })
	local scVpBox = frame(scStageCol, { Position = UDim2.fromOffset(28, 94), Size = UDim2.fromOffset(1042, 430), BackgroundColor3 = Color3.fromRGB(10, 12, 17), BackgroundTransparency = 0.08, ClipsDescendants = true, ZIndex = 3 })
	MenuKit.stroke(scVpBox, C.LINE, 0.55)
	local scrollVP = SpellViewport.create(scVpBox)
	scrollVP:setActive(false)
	local scStageDescL = text(scStageCol, "", { size = 16, color = C.SOFT, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(1042, 48), pos = UDim2.fromOffset(28, 538), z = 4 })
	local scUseBtn = makeBtn(scStageCol, "USE SCROLL (+1 LV)", UDim2.fromOffset(28, 608), UDim2.fromOffset(340, 60), Color3.fromRGB(128, 24, 24), C.BONE, 5)
	local scSellBtn = makeBtn(scStageCol, "SELL SCROLL", UDim2.fromOffset(380, 608), UDim2.fromOffset(340, 60), Color3.fromRGB(44, 46, 50), GOLD, 5)
	local scTradeBtn = makeBtn(scStageCol, "TRADE IN SANCTUARY", UDim2.fromOffset(732, 608), UDim2.fromOffset(338, 60), Color3.fromRGB(44, 46, 50), C.BONE, 5)
	scUseBtn.TextSize = 18; scSellBtn.TextSize = 18; scTradeBtn.TextSize = 18

	-- VIEW 3: FLASHLIGHT LENSES & SURVIVOR TITLES
	local vanityView = frame(parentFrame, { Position = UDim2.fromOffset(40, 108), Size = UDim2.fromOffset(1840, 694), BackgroundTransparency = 1, ZIndex = 2, Visible = false })
	local vanityScrollers = {}
	for vi, cat in ipairs({ "FlashlightLenses", "SurvivorTitles" }) do
		local meta = CosmeticCatalog.CATEGORY_META[cat]
		local p = panel(vanityView, UDim2.fromOffset((vi - 1) * 932, 0), UDim2.fromOffset(908, 694), 2)
		frame(p, { Size = UDim2.fromOffset(44, 2), BackgroundColor3 = C.AMBER, ZIndex = 3 })
		text(p, track(meta.title), { font = OSW(Enum.FontWeight.Medium), size = 22, sz = UDim2.fromOffset(860, 28), pos = UDim2.fromOffset(22, 16), z = 3 })
		text(p, meta.sub, { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.DIM, sz = UDim2.fromOffset(860, 16), pos = UDim2.fromOffset(23, 46), z = 3 })
		local sc = new("ScrollingFrame", {
			Position = UDim2.fromOffset(16, 76), Size = UDim2.fromOffset(876, 604), BackgroundTransparency = 1, BorderSizePixel = 0,
			ScrollBarThickness = 4, ScrollBarImageColor3 = C.LINE, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 3, Parent = p,
		})
		new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = sc })
		vanityScrollers[cat] = sc
	end

	local function equippedSkinFor(weaponId)
		local weq = cosState.weaponEquipped
		if weq and weq[weaponId] then return weq[weaponId] end
		return tostring(player:GetAttribute("WeaponSkin_" .. weaponId) or "Standard")
	end

	local function equippedSpellSkinFor(spellId)
		local seq = cosState.spellEquipped
		if seq and seq[spellId] then return seq[spellId] end
		return tostring(player:GetAttribute("SpellSkin_" .. spellId) or "Default")
	end

	local function playSpellPreviewSound(skinId)
		local sk = CosmeticCatalog.getSpellSkin and CosmeticCatalog.getSpellSkin(skinId) or nil
		local sid = (sk and sk.soundPack and sk.soundPack.cast) or (SpellData.SOUNDS and SpellData.SOUNDS.cast) or "rbxassetid://186311262"
		local pitch = (sk and sk.soundPack and sk.soundPack.pitch) or 1.0
		MenuKit.sound(sid, 0.48, pitch)
		if sk and sk.soundPack and sk.soundPack.burst and sk.soundPack.burst ~= sid then
			task.delay(0.28, function() MenuKit.sound(sk.soundPack.burst, 0.4, pitch * 0.96) end)
		end
	end

	local function refreshSpellSkinsView()
		local ownedSkins = (cosState.owned and cosState.owned.SpellSkins) or {}

		clear(spScroll)
		for idx, spId in ipairs(SpellData.ORDER) do
			local sp = SpellData.SPELLS[spId]
			if sp then
				local on = spId == selSpellId
				local eqId = equippedSpellSkinFor(spId)
				local eqMeta = CosmeticCatalog.get("SpellSkins", eqId)
				local rm = eqMeta and eqMeta.rarity and LootboxCatalog.getRarity(eqMeta.rarity) or nil
				local skinsCount = #(CosmeticCatalog.skinsForSpell(spId)) - 1
				local b = new("TextButton", {
					Text = "", AutoButtonColor = false, LayoutOrder = idx, Size = UDim2.new(1, -6, 0, 68),
					BackgroundColor3 = on and Color3.fromRGB(28, 30, 38) or C.PANEL, BackgroundTransparency = on and 0.05 or 0.35, BorderSizePixel = 0, ZIndex = 4, Parent = spScroll,
				})
				MenuKit.stroke(b, on and (sp.color or C.AMBER) or C.LINE, on and 0.15 or 0.78)
				frame(b, { Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = rm and rm.color or (sp.color or C.DIM), ZIndex = 5 })
				local gTile = frame(b, { Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(44, 44), BackgroundColor3 = Color3.fromRGB(16, 18, 26), ZIndex = 5 })
				MenuKit.stroke(gTile, sp.color or C.LINE, 0.45)
				text(gTile, sp.glyph or "", { font = GOT(Enum.FontWeight.Bold), size = 24, color = sp.color or C.BONE, sz = UDim2.fromScale(1, 1), x = Enum.TextXAlignment.Center, z = 6 })
				text(b, sp.name:upper() .. "  " .. (sp.jp or ""), { font = OSW(Enum.FontWeight.Medium), size = 19, color = on and C.BONE or C.SOFT, sz = UDim2.fromOffset(290, 24), pos = UDim2.fromOffset(66, 9), z = 5 })
				local subLbl = eqId == "Default" and (sp.element .. (skinsCount > 0 and ("  ·  " .. skinsCount .. " SKIN" .. (skinsCount > 1 and "S" or "")) or "  ·  TRADITIONAL")) or ("EQUIPPED: " .. (eqMeta and eqMeta.name:upper() or eqId))
				text(b, subLbl, { font = GOT(Enum.FontWeight.Bold), size = 10, color = rm and rm.color or C.DIM, sz = UDim2.fromOffset(290, 16), pos = UDim2.fromOffset(66, 38), z = 5 })
				b.Activated:Connect(function()
					MenuKit.sound(MenuKit.SND.click, 0.22)
					selSpellId = spId
					selSpellSkinId = equippedSpellSkinFor(spId)
					refreshSpellSkinsView()
				end)
			end
		end

		local sp = SpellData.SPELLS[selSpellId] or { name = selSpellId, element = "ONMYO", glyph = "\u{970A}", color = C.AMBER }
		spSkinColTitle.Text = track(sp.name:upper() .. " VFX & SFX SKINS")
		local list = CosmeticCatalog.skinsForSpell(selSpellId)
		local foundSel = false
		for _, s in ipairs(list) do if s.id == selSpellSkinId then foundSel = true break end end
		if not foundSel then selSpellSkinId = "Default" end

		local curEq = equippedSpellSkinFor(selSpellId)
		clear(spSkinScroll)
		for idx, sk in ipairs(list) do
			local on = sk.id == selSpellSkinId
			local isEq = sk.id == curEq
			local isOwned = (sk.id == "Default") or (ownedSkins[sk.id] == true)
			local rm = sk.rarity and LootboxCatalog.getRarity(sk.rarity) or nil
			local accent = (sk.primary) or (rm and rm.color) or (sp.color) or C.LINE
			local secCol = (sk.secondary) or Color3.fromRGB(22, 24, 34)

			local b = new("TextButton", {
				Text = "", AutoButtonColor = false, LayoutOrder = idx, Size = UDim2.new(1, -6, 0, 108),
				BackgroundColor3 = on and (rm and rm.bg or Color3.fromRGB(30, 32, 40)) or C.PANEL,
				BackgroundTransparency = on and 0.1 or 0.32, BorderSizePixel = 0, ZIndex = 4, Parent = spSkinScroll,
			})
			MenuKit.stroke(b, on and accent or C.LINE, on and 0.1 or 0.78)
			frame(b, { Size = UDim2.new(0, 5, 1, 0), BackgroundColor3 = rm and rm.color or accent, ZIndex = 5 })

			local thumb = frame(b, { Position = UDim2.fromOffset(14, 12), Size = UDim2.fromOffset(108, 84), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.08, ZIndex = 5 })
			MenuKit.stroke(thumb, accent, 0.4)
			new("UIGradient", {
				Parent = thumb, Rotation = 135,
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, secCol:Lerp(Color3.fromRGB(10, 12, 18), 0.35)),
					ColorSequenceKeypoint.new(1, accent:Lerp(Color3.fromRGB(12, 14, 22), 0.25)),
				}),
			})
			text(thumb, sp.glyph or "", { font = GOT(Enum.FontWeight.Bold), size = 40, color = sk.core or Color3.new(1, 1, 1), sz = UDim2.fromScale(1, 1), x = Enum.TextXAlignment.Center, z = 6 })

			text(b, rm and rm.name or "TRADITIONAL RITE", { font = GOT(Enum.FontWeight.Bold), size = 10, color = rm and rm.color or C.DIM, sz = UDim2.fromOffset(315, 14), pos = UDim2.fromOffset(136, 14), z = 5 })
			text(b, sk.name:upper(), { font = OSW(Enum.FontWeight.Medium), size = 21, color = C.BONE, sz = UDim2.fromOffset(315, 26), pos = UDim2.fromOffset(136, 30), z = 5 })
			local stText = isEq and "\u{2713} EQUIPPED" or (isOwned and "OWNED  \u{00B7}  CLICK TO PREVIEW" or sp.admin and "LOCKED  \u{00B7}  ADMIN SPELL" or "LOCKED  \u{00B7}  ONMYO GRIMOIRE CASE")
			local cnt = (sk.id ~= "Default") and countOf("SpellSkins", sk.id) or 0
			if cnt >= 2 then stText = stText .. ("  \u{00B7}  \u{00D7}%d"):format(cnt) end
			local stCol = isEq and C.GREEN or (isOwned and GOLD or C.DIM)
			text(b, stText, { font = GOT(Enum.FontWeight.Bold), size = 11, color = stCol, sz = UDim2.fromOffset(315, 16), pos = UDim2.fromOffset(136, 66), z = 5 })

			b.Activated:Connect(function()
				MenuKit.sound(MenuKit.SND.click, 0.22)
				selSpellSkinId = sk.id
				refreshSpellSkinsView()
				playSpellPreviewSound(sk.id)
			end)
		end

		local curSk = CosmeticCatalog.get("SpellSkins", selSpellSkinId) or CosmeticCatalog.get("SpellSkins", "Default")
		local rm = curSk and curSk.rarity and LootboxCatalog.getRarity(curSk.rarity) or nil
		local accent = (curSk and curSk.primary) or (rm and rm.color) or (sp.color) or C.LINE
		local isEq = selSpellSkinId == curEq
		local isOwned = (selSpellSkinId == "Default") or (ownedSkins[selSpellSkinId] == true)

		spStageBar.BackgroundColor3 = rm and rm.color or accent
		spStageRarL.Text = (sp.name:upper() .. " · " .. sp.element) .. "   \u{00B7}   " .. (rm and rm.name or "TRADITIONAL RITE")
		spStageRarL.TextColor3 = rm and rm.color or accent
		spStageTitleL.Text = track((curSk and curSk.name or "Traditional Rite"):upper())
		spStageDescL.Text = (curSk and curSk.desc) or ""
		local spCnt = (selSpellSkinId ~= "Default") and countOf("SpellSkins", selSpellSkinId) or 0
		spStageStatusL.Text = (isEq and "\u{2713} EQUIPPED" or (isOwned and "UNLOCKED" or sp.admin and "ADMIN SPELL" or "GRIMOIRE CASE")) .. (spCnt >= 2 and (" (\u{00D7}" .. spCnt .. ")") or "")
		spStageStatusL.TextColor3 = isEq and C.GREEN or (isOwned and GOLD or C.DIM)

		local canSellSp = spCnt >= 2
		spActionBtn.Size = UDim2.fromOffset(canSellSp and 566 or 848, 60)
		sellSpSkinBtn.Visible = canSellSp
		if canSellSp then
			local sal = LootboxCatalog.salvageValue(curSk and curSk.rarity)
			sellSpSkinBtn.Text = ("SELL 1 DUPE (+%s%s)"):format(SYM, fmtYen(sal))
		end

		if isEq then
			spActionBtn.Text = "\u{2713}  CURRENTLY EQUIPPED ON " .. sp.name:upper()
			spActionBtn.BackgroundColor3 = Color3.fromRGB(30, 38, 33)
			spActionBtn.TextColor3 = C.GREEN
			spActionStroke.Color = C.GREEN
		elseif isOwned then
			spActionBtn.Text = "EQUIP ON " .. sp.name:upper()
			spActionBtn.BackgroundColor3 = Color3.fromRGB(128, 24, 24)
			spActionBtn.TextColor3 = C.BONE
			spActionStroke.Color = C.GREEN
		else
			spActionBtn.Text = canCases and "GET IT IN THE GACHA" or "FROM THE GACHA, BACK AT THE SANCTUARY"
			spActionBtn.BackgroundColor3 = Color3.fromRGB(128, 24, 24)
			spActionBtn.TextColor3 = GOLD
			spActionStroke.Color = GOLD
		end

		spellVP:setSpell(selSpellId, selSpellSkinId)
		spellVP:setActive(tabVisible and subTab == "spells")
	end

	local function refreshSkinsView()
		local ownedSkins = (cosState.owned and cosState.owned.WeaponSkins) or {}

		clear(gunScroll)
		for idx, w in ipairs(CosmeticCatalog.WEAPONS) do
			if not Exclusives.may(game:GetService("Players").LocalPlayer, w.id) then continue end -- somebody else's own
			local on = w.id == selWeaponId
			local eqId = equippedSkinFor(w.id)
			local eqMeta = CosmeticCatalog.get("WeaponSkins", eqId)
			local rMeta = eqMeta and eqMeta.rarity and LootboxCatalog.getRarity(eqMeta.rarity) or nil
			local b = new("TextButton", {
				Text = "", AutoButtonColor = false, LayoutOrder = idx, Size = UDim2.new(1, -6, 0, 70),
				BackgroundColor3 = on and Color3.fromRGB(28, 30, 38) or C.PANEL, BackgroundTransparency = on and 0.05 or 0.35, BorderSizePixel = 0, ZIndex = 4, Parent = gunScroll,
			})
			MenuKit.stroke(b, on and C.AMBER or C.LINE, on and 0.15 or 0.78)
			frame(b, { Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = rMeta and rMeta.color or C.DIM, ZIndex = 5 })
			text(b, w.name:upper(), { font = OSW(Enum.FontWeight.Medium), size = 21, color = on and C.BONE or C.SOFT, sz = UDim2.fromOffset(320, 26), pos = UDim2.fromOffset(18, 10), z = 5 })
			text(b, eqId == "Standard" and "FACTORY ISSUE" or ("EQUIPPED: " .. (eqMeta and eqMeta.name:upper() or eqId)), {
				font = GOT(Enum.FontWeight.Bold), size = 11, color = rMeta and rMeta.color or C.DIM, sz = UDim2.fromOffset(320, 16), pos = UDim2.fromOffset(18, 40), z = 5,
			})
			local dmg = hits(w.id)
			if dmg then
				text(b, dmg, { font = OSW(Enum.FontWeight.Bold), size = 30, color = C.BONE, x = Enum.TextXAlignment.Right, sz = UDim2.fromOffset(110, 32), pos = UDim2.new(1, -124, 0, 6), z = 6 })
				text(b, "DAMAGE", { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.DIM, x = Enum.TextXAlignment.Right, sz = UDim2.fromOffset(110, 16), pos = UDim2.new(1, -124, 0, 40), z = 6 })
			end
			b.Activated:Connect(function()
				MenuKit.sound(MenuKit.SND.click, 0.22)
				selWeaponId = w.id
				selSkinId = equippedSkinFor(w.id)
				refreshSkinsView()
			end)
		end

		local wMeta = CosmeticCatalog.getWeapon(selWeaponId)
		skinColTitle.Text = track(((wMeta and wMeta.name) or selWeaponId):upper() .. " FINISHES")
		local list = CosmeticCatalog.skinsForWeapon(selWeaponId)
		local foundSel = false
		for _, s in ipairs(list) do if s.id == selSkinId then foundSel = true break end end
		if not foundSel then selSkinId = "Standard" end

		local curEq = equippedSkinFor(selWeaponId)
		clear(skinScroll)
		for idx, sk in ipairs(list) do
			local on = sk.id == selSkinId
			local isEq = sk.id == curEq
			local isOwned = (sk.id == "Standard") or (ownedSkins[sk.id] == true)
			local rm = sk.rarity and LootboxCatalog.getRarity(sk.rarity) or nil
			local accent = rm and rm.color or C.LINE

			local b = new("TextButton", {
				Text = "", AutoButtonColor = false, LayoutOrder = idx, Size = UDim2.new(1, -6, 0, 108),
				BackgroundColor3 = on and (rm and rm.bg or Color3.fromRGB(30, 32, 40)) or C.PANEL,
				BackgroundTransparency = on and 0.1 or 0.32, BorderSizePixel = 0, ZIndex = 4, Parent = skinScroll,
			})
			MenuKit.stroke(b, on and accent or C.LINE, on and 0.1 or 0.78)
			frame(b, { Size = UDim2.new(0, 5, 1, 0), BackgroundColor3 = accent, ZIndex = 5 })

			local thumb = frame(b, { Position = UDim2.fromOffset(14, 12), Size = UDim2.fromOffset(132, 84), BackgroundColor3 = Color3.fromRGB(12, 14, 18), BackgroundTransparency = 0.2, ZIndex = 5 })
			MenuKit.stroke(thumb, accent, 0.65)
			if sk.icon and sk.icon ~= "" then
				local im = new("ImageLabel", { Size = UDim2.fromScale(0.92, 0.92), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 6, Parent = thumb })
				MenuKit.setIcon(im, sk.icon)
			else
				frame(thumb, { Size = UDim2.fromOffset(40, 40), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = sk.swatch or C.DIM, ZIndex = 6 })
			end

			text(b, rm and rm.name or "FACTORY ISSUE", { font = GOT(Enum.FontWeight.Bold), size = 10, color = rm and rm.color or C.DIM, sz = UDim2.fromOffset(290, 14), pos = UDim2.fromOffset(158, 14), z = 5 })
			text(b, sk.name:upper(), { font = OSW(Enum.FontWeight.Medium), size = 21, color = C.BONE, sz = UDim2.fromOffset(290, 26), pos = UDim2.fromOffset(158, 30), z = 5 })
			local stText = isEq and "\u{2713} EQUIPPED" or (isOwned and "OWNED  \u{00B7}  CLICK TO PREVIEW" or "LOCKED  \u{00B7}  GACHA")
			local cnt = (sk.id ~= "Standard") and countOf("WeaponSkins", sk.id) or 0
			if cnt >= 2 then stText = stText .. ("  \u{00B7}  \u{00D7}%d"):format(cnt) end
			local stCol = isEq and C.GREEN or (isOwned and GOLD or C.DIM)
			text(b, stText, { font = GOT(Enum.FontWeight.Bold), size = 11, color = stCol, sz = UDim2.fromOffset(290, 16), pos = UDim2.fromOffset(158, 66), z = 5 })

			b.Activated:Connect(function()
				MenuKit.sound(MenuKit.SND.click, 0.22)
				selSkinId = sk.id
				refreshSkinsView()
			end)
		end

		local curSk = CosmeticCatalog.get("WeaponSkins", selSkinId) or CosmeticCatalog.get("WeaponSkins", "Standard")
		local rm = curSk and curSk.rarity and LootboxCatalog.getRarity(curSk.rarity) or nil
		local accent = rm and rm.color or C.LINE
		local isEq = selSkinId == curEq
		local isOwned = (selSkinId == "Standard") or (ownedSkins[selSkinId] == true)

		stageBar.BackgroundColor3 = accent
		stageRarL.Text = ((wMeta and wMeta.name or selWeaponId):upper()) .. "   \u{00B7}   " .. (rm and rm.name or "FACTORY STANDARD")
		stageRarL.TextColor3 = accent
		stageTitleL.Text = track((curSk and curSk.name or "Factory Issue"):upper())
		local dmg, reg = hits(selWeaponId)
		stageDescL.Text = (dmg and ("Damage %s     %s shots a second     %d rounds\n"):format(dmg, ("%.1f"):format(reg.fireRate or 1):gsub("%.0$", ""), reg.magazineSize or 1) or "") .. ((curSk and curSk.desc) or "")
		local wCnt = (selSkinId ~= "Standard") and countOf("WeaponSkins", selSkinId) or 0
		stageStatusL.Text = (isEq and "\u{2713} EQUIPPED" or (isOwned and "UNLOCKED" or "GACHA")) .. (wCnt >= 2 and (" (\u{00D7}" .. wCnt .. ")") or "")
		stageStatusL.TextColor3 = isEq and C.GREEN or (isOwned and GOLD or C.DIM)

		local canSellW = wCnt >= 2
		actionBtn.Size = UDim2.fromOffset(canSellW and 394 or 628, 60)
		partsBtn.Visible = selWeaponId ~= nil and require(script.Parent:WaitForChild("WeaponAttachments")).gun(selWeaponId) ~= nil
		sellSkinBtn.Visible = canSellW
		if canSellW then
			local sal = LootboxCatalog.salvageValue(curSk and curSk.rarity)
			sellSkinBtn.Text = ("SELL 1 DUPE (+%s%s)"):format(SYM, fmtYen(sal))
		end

		if isEq then
			actionBtn.Text = "\u{2713}  ON YOUR " .. ((wMeta and wMeta.name or selWeaponId):upper())
			actionBtn.BackgroundColor3 = Color3.fromRGB(30, 38, 33)
			actionBtn.TextColor3 = C.GREEN
			actionStroke.Color = C.GREEN
		elseif isOwned then
			actionBtn.Text = "EQUIP ON " .. ((wMeta and wMeta.name or selWeaponId):upper())
			actionBtn.BackgroundColor3 = Color3.fromRGB(128, 24, 24)
			actionBtn.TextColor3 = C.BONE
			actionStroke.Color = C.GREEN
		else
			actionBtn.Text = canCases and "GET IT IN THE GACHA" or "FROM THE GACHA, BACK AT THE SANCTUARY"
			actionBtn.BackgroundColor3 = Color3.fromRGB(128, 24, 24)
			actionBtn.TextColor3 = GOLD
			actionStroke.Color = GOLD
		end

		weaponVP:show(selWeaponId, curSk and curSk.model or nil, accent)
		weaponVP:setActive(tabVisible and subTab == "skins")
	end

	local function refreshVanityView()
		local yenNow = tonumber(player:GetAttribute("Yen")) or 0
		for _, cat in ipairs({ "FlashlightLenses", "SurvivorTitles" }) do
			local sc = vanityScrollers[cat]
			if sc then
				clear(sc)
				local ownedCat = (cosState.owned and cosState.owned[cat]) or {}
				local eqId = (cosState.equipped and cosState.equipped[cat]) or CosmeticCatalog.DEFAULTS[cat]
				for idx, item in ipairs(CosmeticCatalog.ITEMS[cat]) do
					local isFree = item.freeAttr and player:GetAttribute(item.freeAttr) == true
					local owned = (ownedCat[item.id] == true) or (item.price == 0 and not item.locked) or isFree
					local eq = eqId == item.id
					local row = frame(sc, { Size = UDim2.new(1, -8, 0, 88), BackgroundColor3 = eq and Color3.fromRGB(24, 26, 22) or C.PANEL, BackgroundTransparency = eq and 0.1 or 0.32, LayoutOrder = idx, ZIndex = 4 })
					MenuKit.stroke(row, eq and GOLD or C.LINE, eq and 0.25 or 0.8)
					local sw = frame(row, { Size = UDim2.fromOffset(48, 64), Position = UDim2.fromOffset(12, 12), BackgroundColor3 = item.swatch or C.DIM, ZIndex = 5 })
					MenuKit.stroke(sw, eq and GOLD or C.BONE, 0.5)
					if cat == "SurvivorTitles" then
						text(sw, "T", { font = OSW(Enum.FontWeight.Bold), size = 26, color = C.INK, sz = UDim2.fromScale(1, 1), x = Enum.TextXAlignment.Center, z = 6 })
					end
					text(row, item.name:upper(), { font = OSW(Enum.FontWeight.Medium), size = 20, color = eq and GOLD or C.BONE, sz = UDim2.fromOffset(560, 24), pos = UDim2.fromOffset(74, 12), z = 5 })
					text(row, item.desc or "", { size = 13, color = C.SOFT, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(560, 40), pos = UDim2.fromOffset(74, 38), z = 5 })
					local lbl = eq and "\u{2713} EQUIPPED" or (owned and "EQUIP" or (item.locked and "LOCKED" or (SYM .. fmtYen(item.price))))
					local bg = eq and Color3.fromRGB(30, 38, 33) or (owned and Color3.fromRGB(48, 52, 60) or (yenNow >= item.price and not item.locked and Color3.fromRGB(128, 24, 24) or Color3.fromRGB(36, 38, 42)))
					local b = makeBtn(row, lbl, UDim2.new(1, -158, 0.5, -21), UDim2.fromOffset(144, 42), bg, eq and C.GREEN or C.BONE, 6)
					b.TextSize = 15
					b.Activated:Connect(function()
						if busy or eq or not cosmeticRemote then return end
						if item.locked and not owned then say(item.locked, C.SOFT) return end
						if not owned and yenNow < item.price then
							say(("Need %s%s to unlock %s."):format(SYM, fmtYen(item.price), item.name), C.RED)
							return
						end
						busy = true
						MenuKit.sound(MenuKit.SND.click, 0.3)
						local act = owned and "equip" or "buy"
						local ok, res = pcall(function() return cosmeticRemote:InvokeServer(act, cat, item.id) end)
						busy = false
						if ok and type(res) == "table" then
							if res.data then cosState = res.data end
							say(res.msg or "Updated!", res.ok and GOLD or C.RED)
							if res.ok and act == "buy" then MenuKit.sound(MenuKit.SND.craft, 0.4) end
						end
						refreshVanityView()
						onRefreshPlay()
					end)
				end
			end
		end
	end

	actionBtn.Activated:Connect(function()
		if busy then return end
		local ownedSkins = (cosState.owned and cosState.owned.WeaponSkins) or {}
		local isOwned = (selSkinId == "Standard") or (ownedSkins[selSkinId] == true)
		local isEq = selSkinId == equippedSkinFor(selWeaponId)
		if isEq then return end
		if not isOwned then
			if not canCases then say("Cases open at the Sanctuary.", C.SOFT) return end
			MenuKit.sound(MenuKit.SND.click, 0.25)
			openCases()
			return
		end
		if not cosmeticRemote then return end
		busy = true
		MenuKit.sound(MenuKit.SND.craft, 0.35)
		local ok, res = pcall(function() return cosmeticRemote:InvokeServer("equipWeaponSkin", selWeaponId, selSkinId) end)
		busy = false
		if ok and type(res) == "table" then
			if res.data then cosState = res.data end
			say(res.msg or "Equipped!", res.ok and C.GREEN or C.RED)
		end
		refreshSkinsView()
		onRefreshPlay()
	end)

	spSfxBtn.Activated:Connect(function()
		spellVP:replay()
		playSpellPreviewSound(selSpellSkinId)
	end)

	spActionBtn.Activated:Connect(function()
		if busy then return end
		local ownedSkins = (cosState.owned and cosState.owned.SpellSkins) or {}
		local isOwned = (selSpellSkinId == "Default") or (ownedSkins[selSpellSkinId] == true)
		local isEq = selSpellSkinId == equippedSpellSkinFor(selSpellId)
		if isEq then return end
		if not isOwned then
			if not canCases then say("Cases open at the Sanctuary.", C.SOFT) return end
			MenuKit.sound(MenuKit.SND.click, 0.25)
			openCases()
			return
		end
		if not cosmeticRemote then return end
		busy = true
		MenuKit.sound(MenuKit.SND.craft, 0.35)
		local ok, res = pcall(function() return cosmeticRemote:InvokeServer("equipSpellSkin", selSpellId, selSpellSkinId) end)
		busy = false
		if ok and type(res) == "table" then
			if res.data then cosState = res.data end
			say(res.msg or "Spell Skin equipped!", res.ok and C.GREEN or C.RED)
		end
		refreshSpellSkinsView()
		playSpellPreviewSound(selSpellSkinId)
		onRefreshPlay()
	end)

	local function refreshScrollsView()
		clear(scScroll)
		local totalScrolls = 0
		for _, item in ipairs(CosmeticCatalog.ITEMS.SpellUnlocks or {}) do
			totalScrolls += countOf("SpellScrolls", item.id)
		end
		btnSubScrolls.Text = totalScrolls > 0 and ("SPELL SCROLLS (" .. totalScrolls .. ")") or "SPELL SCROLLS"
		for idx, item in ipairs(CosmeticCatalog.ITEMS.SpellUnlocks or {}) do
			local sp = SpellData.SPELLS[item.spell]
			local lv = SpellData.level(player, item.spell)
			local cnt = countOf("SpellScrolls", item.id)
			local rm = LootboxCatalog.getRarity(item.rarity)
			local on = (item.id == selScrollId)
			local b = new("TextButton", {
				Text = "", AutoButtonColor = false, LayoutOrder = idx, Size = UDim2.new(1, -6, 0, 90),
				BackgroundColor3 = on and rm.bg or C.PANEL, BackgroundTransparency = on and 0.12 or 0.34, BorderSizePixel = 0, ZIndex = 4, Parent = scScroll,
			})
			MenuKit.stroke(b, on and rm.color or C.LINE, on and 0.1 or 0.78)
			frame(b, { Size = UDim2.new(0, 5, 1, 0), BackgroundColor3 = rm.color, ZIndex = 5 })
			local gTile = frame(b, { Position = UDim2.fromOffset(14, 15), Size = UDim2.fromOffset(60, 60), BackgroundColor3 = Color3.fromRGB(16, 18, 26), ZIndex = 5 })
			MenuKit.stroke(gTile, item.primary or rm.color, 0.35)
			text(gTile, sp and sp.glyph or "\u{970A}", { font = GOT(Enum.FontWeight.Bold), size = 34, color = item.core or Color3.new(1, 1, 1), sz = UDim2.fromScale(1, 1), x = Enum.TextXAlignment.Center, z = 6 })
			text(b, rm.name .. "  \u{00B7}  " .. (sp and sp.element or "SPELL"), { font = GOT(Enum.FontWeight.Bold), size = 10, color = rm.color, sz = UDim2.fromOffset(420, 14), pos = UDim2.fromOffset(88, 12), z = 5 })
			text(b, item.name:upper(), { font = OSW(Enum.FontWeight.Medium), size = 21, color = C.BONE, sz = UDim2.fromOffset(420, 26), pos = UDim2.fromOffset(88, 28), z = 5 })
			local stLbl = (lv > 0 and ("SPELL LV " .. lv .. " / " .. SpellData.MAX_LEVEL) or "SPELL SEALED (LV 0)")
			text(b, stLbl, { font = GOT(Enum.FontWeight.Bold), size = 11, color = lv > 0 and C.GREEN or C.DIM, sz = UDim2.fromOffset(300, 16), pos = UDim2.fromOffset(88, 60), z = 5 })
			local cntPill = frame(b, { Position = UDim2.new(1, -14, 0.5, -16), AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromOffset(130, 32), BackgroundColor3 = cnt > 0 and Color3.fromRGB(48, 38, 14) or Color3.fromRGB(22, 24, 30), ZIndex = 6 })
			MenuKit.stroke(cntPill, cnt > 0 and GOLD or C.LINE, cnt > 0 and 0.2 or 0.75)
			text(cntPill, cnt > 0 and ("SCROLL \u{00D7}" .. cnt) or "NO SCROLLS", { font = OSW(Enum.FontWeight.Bold), size = 14, color = cnt > 0 and GOLD or C.DIM, sz = UDim2.fromScale(1, 1), x = Enum.TextXAlignment.Center, z = 7 })
			b.Activated:Connect(function()
				MenuKit.sound(MenuKit.SND.click, 0.22)
				selScrollId = item.id
				refreshScrollsView()
			end)
		end
		local cur = CosmeticCatalog.get("SpellUnlocks", selScrollId)
		if cur then
			local rm = LootboxCatalog.getRarity(cur.rarity)
			local lv = SpellData.level(player, cur.spell)
			local cnt = countOf("SpellScrolls", cur.id)
			local sal = LootboxCatalog.salvageValue(cur.worth or cur.rarity)
			scStageBar.BackgroundColor3 = rm.color
			scStageRarL.Text = rm.name .. (cur.rarity == "Admin" and "   \u{00B7}   IN NO CASE, CAN'T BE TRADED" or "   \u{00B7}   TRADABLE GACHA SPELL SCROLL")
			scStageRarL.TextColor3 = rm.color
			scStageTitleL.Text = track(cur.name:upper())
			scStageStatusL.Text = ("SCROLLS: \u{00D7}%d  \u{00B7}  SPELL LV %d"):format(cnt, lv)
			scStageStatusL.TextColor3 = cnt > 0 and GOLD or C.DIM
			scStageDescL.Text = cur.desc or ""
			local canUse = cnt >= 1 and lv < SpellData.MAX_LEVEL
			scUseBtn.Text = (lv >= SpellData.MAX_LEVEL) and "SPELL MAX LV 5" or (cnt >= 1 and (lv <= 0 and "UNSEAL SPELL (LV 1)" or ("USE SCROLL (\u{2192} LV " .. (lv + 1) .. ")")) or "NEED SCROLL")
			scUseBtn.BackgroundColor3 = canUse and Color3.fromRGB(128, 24, 24) or Color3.fromRGB(38, 40, 46)
			scSellBtn.Text = ("SELL 1 (+%s%s)"):format(SYM, fmtYen(sal))
			scSellBtn.BackgroundColor3 = cnt >= 1 and Color3.fromRGB(44, 46, 50) or Color3.fromRGB(38, 40, 46)
			scrollVP:setSpell(cur.spell, "Default")
			scrollVP:setActive(tabVisible and subTab == "scrolls")
		end
	end

	sellSkinBtn.Activated:Connect(function()
		if busy or not cosmeticRemote or selSkinId == "Standard" then return end
		busy = true
		MenuKit.sound(MenuKit.SND.click, 0.35)
		local ok, res = pcall(function() return cosmeticRemote:InvokeServer("salvage", "WeaponSkins", selSkinId) end)
		busy = false
		if ok and type(res) == "table" then
			if res.data then cosState = res.data end
			say(res.msg or "Sold duplicate!", res.ok and GOLD or C.RED)
		end
		refreshSkinsView()
		onRefreshPlay()
	end)

	sellSpSkinBtn.Activated:Connect(function()
		if busy or not cosmeticRemote or selSpellSkinId == "Default" then return end
		busy = true
		MenuKit.sound(MenuKit.SND.click, 0.35)
		local ok, res = pcall(function() return cosmeticRemote:InvokeServer("salvage", "SpellSkins", selSpellSkinId) end)
		busy = false
		if ok and type(res) == "table" then
			if res.data then cosState = res.data end
			say(res.msg or "Sold duplicate!", res.ok and GOLD or C.RED)
		end
		refreshSpellSkinsView()
		onRefreshPlay()
	end)

	scUseBtn.Activated:Connect(function()
		if busy or not cosmeticRemote then return end
		busy = true
		MenuKit.sound(MenuKit.SND.craft, 0.4)
		local ok, res = pcall(function() return cosmeticRemote:InvokeServer("consumeScroll", "SpellScrolls", selScrollId) end)
		busy = false
		if ok and type(res) == "table" then
			if res.data then cosState = res.data end
			say(res.msg or "Updated!", res.ok and GOLD or C.RED)
		end
		refreshScrollsView()
		onRefreshPlay()
	end)

	scSellBtn.Activated:Connect(function()
		if busy or not cosmeticRemote then return end
		busy = true
		MenuKit.sound(MenuKit.SND.click, 0.35)
		local ok, res = pcall(function() return cosmeticRemote:InvokeServer("salvage", "SpellScrolls", selScrollId) end)
		busy = false
		if ok and type(res) == "table" then
			if res.data then cosState = res.data end
			say(res.msg or "Sold scroll!", res.ok and GOLD or C.RED)
		end
		refreshScrollsView()
		onRefreshPlay()
	end)

	scTradeBtn.Visible = canCases
	scTradeBtn.Activated:Connect(function()
		MenuKit.sound(MenuKit.SND.click, 0.25)
		openTrade()
	end)

	local function setSubTab(t)
		subTab = t
		skinsView.Visible = t == "skins"
		spellSkinsView.Visible = t == "spells"
		scrollsView.Visible = t == "scrolls"
		vanityView.Visible = t == "vanity"
		loadoutView.Visible = t == "loadout"
		btnSubLoadout.BackgroundColor3 = t == "loadout" and Color3.fromRGB(128, 24, 24) or Color3.fromRGB(36, 37, 41)
		btnSubLoadout.TextColor3 = t == "loadout" and C.BONE or C.SOFT
		if loadoutPage then loadoutPage.setVisible(tabVisible and t == "loadout") end
		btnSubSkins.BackgroundColor3 = t == "skins" and Color3.fromRGB(128, 24, 24) or Color3.fromRGB(36, 37, 41)
		btnSubSkins.TextColor3 = t == "skins" and C.BONE or C.SOFT
		btnSubSpells.BackgroundColor3 = t == "spells" and Color3.fromRGB(128, 24, 24) or Color3.fromRGB(36, 37, 41)
		btnSubSpells.TextColor3 = t == "spells" and C.BONE or C.SOFT
		btnSubScrolls.BackgroundColor3 = t == "scrolls" and Color3.fromRGB(128, 24, 24) or Color3.fromRGB(36, 37, 41)
		btnSubScrolls.TextColor3 = t == "scrolls" and C.BONE or GOLD
		btnSubVanity.BackgroundColor3 = t == "vanity" and Color3.fromRGB(128, 24, 24) or Color3.fromRGB(36, 37, 41)
		btnSubVanity.TextColor3 = t == "vanity" and C.BONE or C.SOFT
		weaponVP:setActive(tabVisible and t == "skins")
		spellVP:setActive(tabVisible and t == "spells")
		scrollVP:setActive(tabVisible and t == "scrolls")
		if t == "loadout" then return end
		if t == "skins" then refreshSkinsView()
		elseif t == "spells" then refreshSpellSkinsView()
		elseif t == "scrolls" then refreshScrollsView()
		else refreshVanityView() end
	end

	btnSubSkins.Activated:Connect(function() MenuKit.sound(MenuKit.SND.click, 0.22); setSubTab("skins") end)
	btnSubLoadout.Activated:Connect(function() MenuKit.sound(MenuKit.SND.click, 0.22); setSubTab("loadout") end)
	btnSubSpells.Activated:Connect(function() MenuKit.sound(MenuKit.SND.click, 0.22); setSubTab("spells") end)
	btnSubScrolls.Activated:Connect(function() MenuKit.sound(MenuKit.SND.click, 0.22); setSubTab("scrolls") end)
	btnSubVanity.Activated:Connect(function() MenuKit.sound(MenuKit.SND.click, 0.22); setSubTab("vanity") end)
	btnGotoCases.Activated:Connect(function() MenuKit.sound(MenuKit.SND.click, 0.25); openCases() end)

	local ctrl = {}
	function ctrl.refresh(overrideData)
		if overrideData then
			cosState = overrideData
		elseif cosmeticRemote then
			local ok, res = pcall(function() return cosmeticRemote:InvokeServer("get") end)
			if ok and type(res) == "table" and type(res.data) == "table" then
				cosState = res.data
			end
		end
		local totalScrolls = 0
		for _, item in ipairs(CosmeticCatalog.ITEMS.SpellUnlocks or {}) do
			totalScrolls += countOf("SpellScrolls", item.id)
		end
		btnSubScrolls.Text = totalScrolls > 0 and ("SPELL SCROLLS (" .. totalScrolls .. ")") or "SPELL SCROLLS"
		if subTab == "loadout" then
			if loadoutPage and tabVisible then loadoutPage.refresh() end
			return cosState
		end
		if subTab == "skins" then refreshSkinsView()
		elseif subTab == "spells" then refreshSpellSkinsView()
		elseif subTab == "scrolls" then refreshScrollsView()
		else refreshVanityView() end
		return cosState
	end
	function ctrl.setVisible(on)
		tabVisible = on
		weaponVP:setActive(on and subTab == "skins")
		if loadoutPage then loadoutPage.setVisible(on and subTab == "loadout") end
		spellVP:setActive(on and subTab == "spells")
		scrollVP:setActive(on and subTab == "scrolls")
	end
	function ctrl.getState()
		return cosState
	end
	return ctrl
end

return M

-- (titles 1) Dec 24 2026: titles in the chat

-- (parts 1) Jan 1 2027

-- (numbers 1) Jan 1 2027

-- (gacha 1) Jan 1 2027

-- (admin spells 1) Jan 2 2027
