-- LootboxUI (client, ReplicatedStorage.HorrorGame.Modules)
-- Authentic CS2-style Reliquary Case Opening UI + Live 3D Weapon Skin Reveal & Inspector.
-- Embedded cleanly inside LobbyHub's CASES tab.

local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local HG     = ReplicatedStorage:WaitForChild("HorrorGame")
local Mods   = HG:WaitForChild("Modules")
local Remotes = HG:WaitForChild("Remotes")

local MenuKit         = require(Mods:WaitForChild("MenuKit"))
local WardInfo        = require(Mods:WaitForChild("WardInfo"))
local CosmeticCatalog = require(Mods:WaitForChild("CosmeticCatalog"))
local LootboxCatalog  = require(Mods:WaitForChild("LootboxCatalog"))
local WeaponViewport  = require(Mods:WaitForChild("WeaponSkinViewport"))

local C = table.clone(MenuKit.C)
C.AMBER = Color3.fromRGB(192, 44, 40)
local GOLD = Color3.fromRGB(255, 212, 72)
local frame, text, new, tween = MenuKit.frame, MenuKit.text, MenuKit.new, MenuKit.tween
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
	local onCosmeticUpdate = callbacks.onCosmeticUpdate or function() end

	local lootboxRemote = Remotes:WaitForChild("LootboxRemote", 15)
	local cosmeticRemote = Remotes:WaitForChild("CosmeticRemote", 15)

	local selCaseId = LootboxCatalog.CASES[1].id
	local spinning = false
	local skipRequested = false
	local cosOwned = {}
	local activeRevealVP = nil

	local function clear(f)
		for _, c in ipairs(f:GetChildren()) do
			if c:IsA("GuiObject") then c:Destroy() end
		end
	end

	local function makeBtn(parent, label, pos, sz, bg, textCol, z)
		local b = new("TextButton", {
			Text = label, AutoButtonColor = false, FontFace = OSW(Enum.FontWeight.Bold), TextSize = 18,
			TextColor3 = textCol or C.BONE, BackgroundColor3 = bg or Color3.fromRGB(44, 46, 52),
			BackgroundTransparency = 0.08, BorderSizePixel = 0, Position = pos, Size = sz, ZIndex = z or 6, Parent = parent,
		})
		local st = MenuKit.stroke(b, C.LINE, 0.55)
		b.MouseEnter:Connect(function() MenuKit.sound(MenuKit.SND.hover, 0.12); st.Transparency = 0.2 end)
		b.MouseLeave:Connect(function() st.Transparency = 0.55 end)
		return b, st
	end

	-- =====================================================================
	-- TOP BAR: CASE SELECTOR + ODDS + PITY METER (Y = 0..146)
	-- =====================================================================
	local topRow = frame(parentFrame, { Position = UDim2.fromOffset(40, 0), Size = UDim2.fromOffset(1840, 144), BackgroundColor3 = C.INK, BackgroundTransparency = 0.16, ZIndex = 2 })
	MenuKit.stroke(topRow, C.LINE, 0.7)
	frame(topRow, { Size = UDim2.fromOffset(48, 3), BackgroundColor3 = GOLD, ZIndex = 3 })

	local caseCards = {}
	for i, cDef in ipairs(LootboxCatalog.CASES) do
		local cx = 20 + (i - 1) * 430
		local b = new("TextButton", {
			Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(cx, 16), Size = UDim2.fromOffset(412, 112),
			BackgroundColor3 = Color3.fromRGB(18, 20, 26), BackgroundTransparency = 0.08, BorderSizePixel = 0, ZIndex = 3, Parent = topRow,
		})
		local st = MenuKit.stroke(b, cDef.accent, 0.55)
		frame(b, { Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = cDef.accent, ZIndex = 4 })
		text(b, cDef.jp .. "   \u{00B7}   " .. cDef.tag, { font = GOT(Enum.FontWeight.Bold), size = 11, color = cDef.accent, sz = UDim2.fromOffset(380, 16), pos = UDim2.fromOffset(18, 12), z = 4 })
		text(b, track(cDef.name), { font = OSW(Enum.FontWeight.Bold), size = 26, color = C.BONE, sz = UDim2.fromOffset(300, 32), pos = UDim2.fromOffset(18, 30), z = 4 })
		text(b, SYM .. fmtYen(cDef.price), { font = OSW(Enum.FontWeight.Bold), size = 28, color = GOLD, sz = UDim2.fromOffset(130, 34), pos = UDim2.fromOffset(394, 28), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 4 })
		text(b, cDef.desc, { size = 12, color = C.SOFT, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(378, 38), pos = UDim2.fromOffset(18, 66), z = 4 })
		caseCards[cDef.id] = { btn = b, stroke = st, def = cDef }
	end

	-- Right half of top bar: Transparent Drop Odds + Pity Counter + OPEN CASE CTA
	local oddsPanel = frame(topRow, { Position = UDim2.fromOffset(896, 16), Size = UDim2.fromOffset(556, 112), BackgroundColor3 = Color3.fromRGB(12, 14, 18), BackgroundTransparency = 0.2, ZIndex = 3 })
	MenuKit.stroke(oddsPanel, C.LINE, 0.72)
	text(oddsPanel, "TRANSPARENT DROP ODDS  \u{00B7}  DUPLICATES REFUND YEN", { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.DIM, sz = UDim2.fromOffset(530, 16), pos = UDim2.fromOffset(14, 10), z = 4 })
	local oddsRow = frame(oddsPanel, { Position = UDim2.fromOffset(14, 30), Size = UDim2.fromOffset(528, 36), BackgroundTransparency = 1, ZIndex = 4 })
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = oddsRow })

	local pityLabel = text(oddsPanel, "COVERT / MYTHIC PITY: 0 / 20", { font = GOT(Enum.FontWeight.Bold), size = 11, color = GOLD, sz = UDim2.fromOffset(320, 16), pos = UDim2.fromOffset(14, 74), z = 4 })
	local openedLabel = text(oddsPanel, "OPENED: 0", { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.DIM, sz = UDim2.fromOffset(180, 16), pos = UDim2.fromOffset(540, 74), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 4 })
	local pityTrack = frame(oddsPanel, { Position = UDim2.fromOffset(14, 94), Size = UDim2.fromOffset(528, 7), BackgroundColor3 = C.FAINT, ZIndex = 4 })
	local pityFill = frame(pityTrack, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GOLD, ZIndex = 5 })

	local openBtn, openStroke = makeBtn(topRow, "UNSEAL CASE", UDim2.fromOffset(1474, 22), UDim2.fromOffset(346, 68), Color3.fromRGB(154, 30, 28), C.BONE, 5)
	openBtn.TextSize = 26
	openStroke.Color = GOLD
	local skipBtn = makeBtn(topRow, "SKIP SPIN", UDim2.fromOffset(1474, 96), UDim2.fromOffset(346, 32), Color3.fromRGB(36, 38, 46), C.SOFT, 5)
	skipBtn.TextSize = 14
	skipBtn.Visible = false

	-- =====================================================================
	-- CENTER STAGE: CS2 HORIZONTAL ROULETTE TAPE (Y = 160..414)
	-- =====================================================================
	local reelFrame = frame(parentFrame, { Name = "CS2ReelBox", Position = UDim2.fromOffset(40, 160), Size = UDim2.fromOffset(1840, 246), BackgroundColor3 = Color3.fromRGB(10, 12, 16), BackgroundTransparency = 0.05, ClipsDescendants = true, ZIndex = 2 })
	MenuKit.stroke(reelFrame, GOLD, 0.55)
	frame(reelFrame, { Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = GOLD, BackgroundTransparency = 0.35, ZIndex = 6 })
	frame(reelFrame, { Size = UDim2.new(1, 0, 0, 2), Position = UDim2.new(0, 0, 1, -2), BackgroundColor3 = GOLD, BackgroundTransparency = 0.35, ZIndex = 6 })

	local tape = frame(reelFrame, { Name = "ReelTape", Position = UDim2.fromOffset(0, 26), Size = UDim2.fromOffset(14000, 194), BackgroundTransparency = 1, ZIndex = 3 })

	-- Edge shadow vignettes so cards smoothly emerge from darkness like CS2
	local vigL = frame(reelFrame, { Size = UDim2.fromOffset(220, 246), BackgroundColor3 = Color3.fromRGB(6, 7, 10), ZIndex = 7 })
	new("UIGradient", { Parent = vigL, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.02), NumberSequenceKeypoint.new(1, 1) }) })
	local vigR = frame(reelFrame, { Size = UDim2.fromOffset(220, 246), Position = UDim2.new(1, -220, 0, 0), BackgroundColor3 = Color3.fromRGB(6, 7, 10), ZIndex = 7 })
	new("UIGradient", { Parent = vigR, Rotation = 180, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.02), NumberSequenceKeypoint.new(1, 1) }) })

	-- Center CS2 Golden Ticker Needle + Arrows
	local needle = frame(reelFrame, { Name = "CenterNeedle", Position = UDim2.new(0.5, -2, 0, 0), Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = GOLD, ZIndex = 9 })
	frame(reelFrame, { Position = UDim2.new(0.5, -14, 0, 2), Size = UDim2.fromOffset(28, 12), BackgroundColor3 = GOLD, ZIndex = 10 })
	frame(reelFrame, { Position = UDim2.new(0.5, -14, 1, -14), Size = UDim2.fromOffset(28, 12), BackgroundColor3 = GOLD, ZIndex = 10 })
	local reelStatus = text(reelFrame, "SELECT A RELIQUARY ABOVE AND CLICK UNSEAL TO ROLL", {
		font = OSW(Enum.FontWeight.Medium), size = 14, color = C.DIM,
		sz = UDim2.fromOffset(720, 20), pos = UDim2.fromOffset(22, 4), x = Enum.TextXAlignment.Left, z = 8,
	})
	local reelFlash = frame(reelFrame, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = GOLD, BackgroundTransparency = 1, ZIndex = 11 })

	-- =====================================================================
	-- BOTTOM GRID: CASE CONTENTS (CLICK ANY SKIN FOR LIVE 3D INSPECT!) (Y = 422..810)
	-- =====================================================================
	local gridPanel = frame(parentFrame, { Position = UDim2.fromOffset(40, 422), Size = UDim2.fromOffset(1840, 384), BackgroundColor3 = C.INK, BackgroundTransparency = 0.16, ZIndex = 2 })
	MenuKit.stroke(gridPanel, C.LINE, 0.7)
	frame(gridPanel, { Size = UDim2.fromOffset(44, 2), BackgroundColor3 = C.AMBER, ZIndex = 3 })
	text(gridPanel, track("RELIQUARY CONTENTS  \u{00B7}  CLICK ANY SKIN TO INSPECT IN LIVE 3D"), { font = OSW(Enum.FontWeight.Medium), size = 18, color = C.BONE, sz = UDim2.fromOffset(900, 24), pos = UDim2.fromOffset(20, 12), z = 3 })

	local gridScroll = new("ScrollingFrame", {
		Position = UDim2.fromOffset(16, 44), Size = UDim2.fromOffset(1808, 326), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 5, ScrollBarImageColor3 = GOLD, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 3, Parent = gridPanel,
	})
	new("UIGridLayout", {
		CellSize = UDim2.fromOffset(244, 152), CellPadding = UDim2.fromOffset(12, 12),
		SortOrder = Enum.SortOrder.LayoutOrder, Parent = gridScroll,
	})
	new("UIPadding", { PaddingBottom = UDim.new(0, 12), Parent = gridScroll })

	-- =====================================================================
	-- DRAMATIC LIVE 3D REVEAL / INSPECT MODAL (OVERLAYS CASES TAB)
	-- =====================================================================
	local modal = frame(parentFrame, { Name = "RevealModal", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(6, 7, 10), BackgroundTransparency = 0.14, ZIndex = 25, Visible = false })
	local modalBox = frame(modal, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.49), Size = UDim2.fromOffset(1080, 690), BackgroundColor3 = Color3.fromRGB(14, 16, 22), BackgroundTransparency = 0.04, ZIndex = 26 })
	local modalStroke = MenuKit.stroke(modalBox, GOLD, 0.15)
	local modalBar = frame(modalBox, { Size = UDim2.new(1, 0, 0, 5), BackgroundColor3 = GOLD, ZIndex = 27 })
	local modalRarL = text(modalBox, "", { font = GOT(Enum.FontWeight.Bold), size = 14, color = GOLD, sz = UDim2.fromOffset(900, 22), pos = UDim2.fromOffset(36, 20), z = 27 })
	local modalTitleL = text(modalBox, "", { font = OSW(Enum.FontWeight.Bold), size = 44, color = C.BONE, sz = UDim2.fromOffset(820, 50), pos = UDim2.fromOffset(36, 42), z = 27 })
	local modalBadge = text(modalBox, "", { font = OSW(Enum.FontWeight.Bold), size = 20, color = C.GREEN, sz = UDim2.fromOffset(320, 34), pos = UDim2.fromOffset(1044, 48), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 27 })

	local vpFrame = frame(modalBox, { Position = UDim2.fromOffset(36, 104), Size = UDim2.fromOffset(1008, 424), BackgroundColor3 = Color3.fromRGB(10, 12, 17), BackgroundTransparency = 0.08, ClipsDescendants = true, ZIndex = 27 })
	MenuKit.stroke(vpFrame, C.LINE, 0.55)
	local revealVP = WeaponViewport.create(vpFrame)
	text(vpFrame, "DRAG TO INSPECT 360\u{00B0}  \u{00B7}  HIGH-POLY 3D WEAPON SKIN", { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.DIM, sz = UDim2.fromOffset(420, 18), pos = UDim2.fromOffset(14, 398), z = 31 })

	local modalDescL = text(modalBox, "", { size = 16, color = C.SOFT, wrap = true, sz = UDim2.fromOffset(1008, 44), pos = UDim2.fromOffset(36, 540), z = 27 })
	local modalEquipBtn = makeBtn(modalBox, "EQUIP SKIN NOW", UDim2.fromOffset(36, 600), UDim2.fromOffset(320, 58), Color3.fromRGB(36, 108, 62), C.BONE, 28)
	local modalAgainBtn = makeBtn(modalBox, "OPEN ANOTHER", UDim2.fromOffset(380, 600), UDim2.fromOffset(320, 58), Color3.fromRGB(154, 30, 28), C.BONE, 28)
	local modalCloseBtn = makeBtn(modalBox, "CLOSE", UDim2.fromOffset(724, 600), UDim2.fromOffset(320, 58), Color3.fromRGB(40, 42, 48), C.BONE, 28)

	local modalItem = nil
	local function closeModal()
		modal.Visible = false
		revealVP:setActive(false)
		modalItem = nil
	end
	modalCloseBtn.Activated:Connect(function() MenuKit.sound(MenuKit.SND.click, 0.25); closeModal() end)

	local function openRevealModal(skinId, rarityKey, isUnbox, isNew, dupeYen)
		local sk = CosmeticCatalog.get("WeaponSkins", skinId)
		local rMeta = LootboxCatalog.getRarity(rarityKey or (sk and sk.rarity) or "MilSpec")
		if not sk then return end
		modalItem = sk
		local wMeta = CosmeticCatalog.getWeapon(sk.weapon)
		modalStroke.Color = rMeta.color
		modalBar.BackgroundColor3 = rMeta.color
		modalRarL.Text = track((rMeta.name or rarityKey) .. "   \u{00B7}   " .. (wMeta and wMeta.name:upper() or sk.weapon:upper()))
		modalRarL.TextColor3 = rMeta.color
		modalTitleL.Text = track(sk.name:upper())
		modalDescL.Text = sk.desc or ""
		if isUnbox then
			if isNew then
				modalBadge.Text = "NEW SKIN UNLOCKED!"
				modalBadge.TextColor3 = C.GREEN
			else
				modalBadge.Text = ("DUPLICATE  \u{00B7}  +%s%s YEN"):format(SYM, fmtYen(dupeYen or 0))
				modalBadge.TextColor3 = GOLD
			end
			modalAgainBtn.Visible = true
		else
			local owned = cosOwned[sk.id] == true
			modalBadge.Text = owned and "\u{2713} OWNED IN ARMORY" or "LOCKED · UNBOX TO CLAIM"
			modalBadge.TextColor3 = owned and C.GREEN or C.DIM
			modalAgainBtn.Visible = false
		end
		local canEquip = isUnbox or (cosOwned[sk.id] == true)
		modalEquipBtn.Visible = canEquip
		modalEquipBtn.Text = ("EQUIP ON %s"):format((wMeta and wMeta.name or sk.weapon):upper())
		modal.Visible = true
		revealVP:show(sk.weapon, sk.model, rMeta.color)
		revealVP:setActive(true)
	end

	modalEquipBtn.Activated:Connect(function()
		if not modalItem or not cosmeticRemote then return end
		MenuKit.sound(MenuKit.SND.craft, 0.4)
		local ok, res = pcall(function() return cosmeticRemote:InvokeServer("equipWeaponSkin", modalItem.weapon, modalItem.id) end)
		if ok and type(res) == "table" and res.ok then
			say("Equipped " .. modalItem.name .. " on " .. modalItem.weapon .. "!", C.GREEN)
			if res.data then onCosmeticUpdate(res.data) end
			modalEquipBtn.Text = "\u{2713} EQUIPPED!"
		else
			say(ok and tostring(res and res.msg) or "Failed to equip.", C.RED)
		end
	end)

	-- =====================================================================
	-- ROULETTE CARD BUILDER + AUTHENTIC CS2 SPIN PHYSICS
	-- =====================================================================
	local CARD_W, CARD_H, CARD_GAP = 196, 186, 10
	local STRIDE = CARD_W + CARD_GAP

	local function buildReelTile(idx, entry, concealMythic)
		local sk = CosmeticCatalog.get("WeaponSkins", entry.skinId)
		local rMeta = LootboxCatalog.getRarity(entry.rarity)
		local isSecretMythic = concealMythic and entry.rarity == "Mythic"
		local card = frame(tape, {
			Position = UDim2.fromOffset((idx - 1) * STRIDE, 4),
			Size = UDim2.fromOffset(CARD_W, CARD_H),
			BackgroundColor3 = isSecretMythic and Color3.fromRGB(48, 38, 10) or rMeta.bg,
			BackgroundTransparency = 0.08, ZIndex = 4,
		})
		MenuKit.stroke(card, rMeta.color, isSecretMythic and 0.05 or 0.42)
		frame(card, { Position = UDim2.new(0, 0, 1, -6), Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = rMeta.color, ZIndex = 6 })

		if isSecretMythic then
			text(card, "\u{2605}", { font = OSW(Enum.FontWeight.Bold), size = 68, color = GOLD, sz = UDim2.fromOffset(CARD_W, 88), pos = UDim2.fromOffset(0, 14), x = Enum.TextXAlignment.Center, z = 5 })
			text(card, "RARE SPECIAL ITEM", { font = OSW(Enum.FontWeight.Bold), size = 16, color = GOLD, sz = UDim2.fromOffset(CARD_W - 12, 24), pos = UDim2.fromOffset(6, 118), x = Enum.TextXAlignment.Center, z = 5 })
			text(card, "EXCEEDINGLY RARE", { font = GOT(Enum.FontWeight.Bold), size = 10, color = Color3.fromRGB(255, 238, 175), sz = UDim2.fromOffset(CARD_W - 12, 16), pos = UDim2.fromOffset(6, 146), x = Enum.TextXAlignment.Center, z = 5 })
		else
			local img = new("ImageLabel", {
				Position = UDim2.fromOffset(8, 8), Size = UDim2.fromOffset(CARD_W - 16, 114),
				BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 5, Parent = card,
			})
			if sk and sk.icon and sk.icon ~= "" then
				MenuKit.setIcon(img, sk.icon)
			end
			local wMeta = sk and CosmeticCatalog.getWeapon(sk.weapon)
			text(card, (wMeta and wMeta.name or (sk and sk.weapon or "")):upper(), { font = GOT(Enum.FontWeight.Bold), size = 10, color = rMeta.color, sz = UDim2.fromOffset(CARD_W - 16, 14), pos = UDim2.fromOffset(8, 128), z = 5 })
			text(card, sk and sk.name:upper() or entry.skinId, { font = OSW(Enum.FontWeight.Medium), size = 16, color = C.BONE, sz = UDim2.fromOffset(CARD_W - 16, 22), pos = UDim2.fromOffset(8, 144), z = 5 })
		end
		return card
	end

	local function populateIdleTape()
		clear(tape)
		local cDef = LootboxCatalog.getCase(selCaseId)
		if not cDef then return end
		local items = LootboxCatalog.allItemsInCase(cDef)
		if #items == 0 then return end
		for i = 1, 14 do
			local pick = items[((i - 1) % #items) + 1]
			buildReelTile(i, pick, false)
		end
		tape.Position = UDim2.fromOffset(18, 26)
	end

	local function refreshCaseUI(keepTape)
		local cDef = LootboxCatalog.getCase(selCaseId)
		if not cDef then return end
		for id, cc in pairs(caseCards) do
			local on = id == selCaseId
			cc.stroke.Transparency = on and 0.05 or 0.72
			cc.btn.BackgroundColor3 = on and Color3.fromRGB(24, 26, 36) or Color3.fromRGB(16, 18, 24)
		end
		-- Odds pills
		clear(oddsRow)
		for idx, o in ipairs(cDef.odds) do
			local rm = LootboxCatalog.getRarity(o.rarity)
			local pill = frame(oddsRow, { Size = UDim2.fromOffset(98, 34), BackgroundColor3 = rm.bg, BackgroundTransparency = 0.1, LayoutOrder = idx, ZIndex = 5 })
			MenuKit.stroke(pill, rm.color, 0.35)
			text(pill, rm.short, { font = GOT(Enum.FontWeight.Bold), size = 9, color = rm.color, sz = UDim2.fromOffset(92, 13), pos = UDim2.fromOffset(3, 3), x = Enum.TextXAlignment.Center, z = 6 })
			text(pill, string.format("%.1f%%", o.weight), { font = OSW(Enum.FontWeight.Bold), size = 15, color = C.BONE, sz = UDim2.fromOffset(92, 16), pos = UDim2.fromOffset(3, 15), x = Enum.TextXAlignment.Center, z = 6 })
		end
		-- Pity + Opens
		local pity = tonumber(player:GetAttribute("Lootbox_Pity")) or 0
		local opened = tonumber(player:GetAttribute("Lootbox_Opened")) or 0
		pityLabel.Text = ("COVERT / MYTHIC PITY:  %d / %d"):format(pity, LootboxCatalog.PITY_LIMIT)
		openedLabel.Text = ("CASES UNSEALED:  %d"):format(opened)
		pityFill.Size = UDim2.fromScale(math.clamp(pity / LootboxCatalog.PITY_LIMIT, 0, 1), 1)
		-- Open button state
		local yen = tonumber(player:GetAttribute("Yen")) or 0
		openBtn.Text = spinning and "UNSEALING..." or ("UNSEAL  \u{00B7}  %s%s"):format(SYM, fmtYen(cDef.price))
		openBtn.BackgroundColor3 = (not spinning and yen >= cDef.price) and Color3.fromRGB(154, 30, 28) or Color3.fromRGB(48, 50, 56)

		-- Contents grid
		clear(gridScroll)
		local items = LootboxCatalog.allItemsInCase(cDef)
		for idx, entry in ipairs(items) do
			local sk = CosmeticCatalog.get("WeaponSkins", entry.skinId)
			local rm = LootboxCatalog.getRarity(entry.rarity)
			if sk then
				local owned = cosOwned[sk.id] == true
				local card = new("TextButton", {
					Text = "", AutoButtonColor = false, LayoutOrder = idx,
					BackgroundColor3 = rm.bg, BackgroundTransparency = 0.25, BorderSizePixel = 0, ZIndex = 4, Parent = gridScroll,
				})
				local cst = MenuKit.stroke(card, rm.color, 0.45)
				frame(card, { Position = UDim2.new(0, 0, 1, -5), Size = UDim2.new(1, 0, 0, 5), BackgroundColor3 = rm.color, ZIndex = 6 })
				local img = new("ImageLabel", {
					Position = UDim2.fromOffset(10, 8), Size = UDim2.fromOffset(224, 92),
					BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 5, Parent = card,
				})
				if sk.icon and sk.icon ~= "" then MenuKit.setIcon(img, sk.icon) end
				local wMeta = CosmeticCatalog.getWeapon(sk.weapon)
				text(card, (wMeta and wMeta.name or sk.weapon):upper() .. "  \u{00B7}  " .. rm.short, { font = GOT(Enum.FontWeight.Bold), size = 10, color = rm.color, sz = UDim2.fromOffset(224, 14), pos = UDim2.fromOffset(10, 102), z = 5 })
				text(card, sk.name:upper(), { font = OSW(Enum.FontWeight.Medium), size = 17, color = C.BONE, sz = UDim2.fromOffset(224, 22), pos = UDim2.fromOffset(10, 118), z = 5 })
				if owned then
					local tag = frame(card, { Position = UDim2.new(1, -8, 0, 8), AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromOffset(62, 18), BackgroundColor3 = Color3.fromRGB(22, 54, 34), ZIndex = 6 })
					MenuKit.stroke(tag, C.GREEN, 0.2)
					text(tag, "OWNED", { font = GOT(Enum.FontWeight.Bold), size = 9, color = C.GREEN, sz = UDim2.fromScale(1, 1), x = Enum.TextXAlignment.Center, z = 7 })
				end
				card.MouseEnter:Connect(function() MenuKit.sound(MenuKit.SND.hover, 0.1); cst.Transparency = 0.08 end)
				card.MouseLeave:Connect(function() cst.Transparency = 0.45 end)
				card.Activated:Connect(function()
					if spinning then return end
					MenuKit.sound(MenuKit.SND.click, 0.25)
					openRevealModal(sk.id, entry.rarity, false, false, 0)
				end)
			end
		end
		if not spinning and not keepTape then populateIdleTape() end
	end

	for id, cc in pairs(caseCards) do
		cc.btn.Activated:Connect(function()
			if spinning or selCaseId == id then return end
			MenuKit.sound(MenuKit.SND.click, 0.25)
			selCaseId = id
			refreshCaseUI()
		end)
	end

	local function startSpin()
		if spinning or not lootboxRemote then return end
		local cDef = LootboxCatalog.getCase(selCaseId)
		if not cDef then return end
		local yen = tonumber(player:GetAttribute("Yen")) or 0
		if yen < cDef.price then
			say(("Need %s%s Yen to unseal %s."):format(SYM, fmtYen(cDef.price), cDef.name), C.RED)
			MenuKit.sound(MenuKit.SND.click, 0.3, 0.6)
			return
		end

		closeModal()
		spinning = true
		skipRequested = false
		skipBtn.Visible = true
		openBtn.Text = "UNSEALING..."
		reelStatus.Text = "UNSEALING " .. cDef.name .. "..."
		reelStatus.TextColor3 = GOLD

		local okCall, res = pcall(function() return lootboxRemote:InvokeServer("open", selCaseId) end)
		if not okCall or type(res) ~= "table" or not res.ok then
			spinning = false
			skipBtn.Visible = false
			say(okCall and tostring(res and res.msg) or "Reliquary unavailable.", C.RED)
			refreshCaseUI()
			return
		end

		if res.cosmetics then onCosmeticUpdate(res.cosmetics) end
		if res.cosmetics and res.cosmetics.owned and res.cosmetics.owned.WeaponSkins then
			cosOwned = res.cosmetics.owned.WeaponSkins
		end

		-- Build the 58-tile CS2 spinning tape!
		clear(tape)
		local reel = res.reel or {}
		for i, entry in ipairs(reel) do
			buildReelTile(i, entry, true)
		end

		local winIdx = res.winIndex or LootboxCatalog.WIN_INDEX
		local subOff = tonumber(res.subOffset) or 0
		local viewCenterX = 1840 * 0.5
		local targetCardCenter = (winIdx - 1) * STRIDE + CARD_W * 0.5 + subOff * CARD_W
		local startX = viewCenterX - (2.5 * STRIDE)
		local endX = viewCenterX - targetCardCenter
		local totalDist = endX - startX -- negative (scrolls tape left)

		MenuKit.sound(MenuKit.SND.craft, 0.35, 1.2)
		local duration = 6.0
		local t0 = os.clock()
		local lastSlot = -1

		local conn
		conn = RunService.RenderStepped:Connect(function()
			local u = skipRequested and 1 or math.clamp((os.clock() - t0) / duration, 0, 1)
			-- Authentic CS2 deceleration curve: explosive launch, agonizing final 1.8s crawl!
			local ease = 1 - (1 - u) ^ 4.35
			local curX = startX + totalDist * ease
			tape.Position = UDim2.fromOffset(curX, 26)

			-- Procedural CS2 mechanical tick every time a tile crosses the center golden needle!
			local centerWorldX = viewCenterX - curX
			local curSlot = math.floor(centerWorldX / STRIDE)
			if curSlot ~= lastSlot and not skipRequested then
				lastSlot = curSlot
				local pitch = 1.38 - ease * 0.52
				MenuKit.sound(MenuKit.SND.hover, 0.28, pitch)
				-- Subtle needle kick
				needle.BackgroundColor3 = Color3.new(1, 1, 1)
				task.delay(0.03, function() if needle.Parent then needle.BackgroundColor3 = GOLD end end)
			end

			if u >= 1 then
				conn:Disconnect()
				spinning = false
				skipBtn.Visible = false

				local win = res.winner
				local rMeta = LootboxCatalog.getRarity(win.rarity)
				-- Dramatic rarity flash + reveal chime!
				reelFlash.BackgroundColor3 = rMeta.color
				reelFlash.BackgroundTransparency = 0.25
				tween(reelFlash, 0.85, { BackgroundTransparency = 1 })
				MenuKit.sound(MenuKit.SND.craft, win.rarity == "Mythic" and 0.7 or 0.5, win.rarity == "Mythic" and 1.35 or 1.05)

				reelStatus.Text = "UNSEALED: " .. (CosmeticCatalog.get("WeaponSkins", win.skinId) and CosmeticCatalog.get("WeaponSkins", win.skinId).name:upper() or win.skinId)
				reelStatus.TextColor3 = rMeta.color

				task.delay(skipRequested and 0.12 or 0.55, function()
					refreshCaseUI(true)
					openRevealModal(win.skinId, win.rarity, true, res.isNew, res.dupeYen)
				end)
			end
		end)
	end

	openBtn.Activated:Connect(startSpin)
	modalAgainBtn.Activated:Connect(startSpin)
	skipBtn.Activated:Connect(function()
		if spinning then
			skipRequested = true
			MenuKit.sound(MenuKit.SND.click, 0.22)
		end
	end)

	local controller = {}
	function controller.refresh(cosData)
		if cosData and cosData.owned and cosData.owned.WeaponSkins then
			cosOwned = cosData.owned.WeaponSkins
		end
		refreshCaseUI()
	end
	function controller.onHide()
		closeModal()
	end
	function controller.isSpinning()
		return spinning
	end

	refreshCaseUI()
	return controller
end

return M
