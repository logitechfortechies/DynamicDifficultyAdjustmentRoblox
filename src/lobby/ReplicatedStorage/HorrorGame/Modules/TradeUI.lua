-- TradeUI (client, ReplicatedStorage.HorrorGame.Modules)
-- Sanctuary Player-to-Player Trading Post for Weapon Skins, Spell Skins, Gacha Spell Scrolls & Yen.
-- Embedded inside LobbyHub's TRADE tab; talks to TradeService via Remotes.TradeRemote & TradeEvent.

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
local SpellData       = require(Mods:WaitForChild("SpellData"))

local C = table.clone(MenuKit.C)
C.AMBER = Color3.fromRGB(192, 44, 40)
local GOLD = Color3.fromRGB(255, 212, 72)
local frame, text, new = MenuKit.frame, MenuKit.text, MenuKit.new
local OSW, GOT = MenuKit.oswald, MenuKit.gotham
local SYM = WardInfo.Currency.symbol
local fmtYen = WardInfo.formatYen

local function track(s)
	local out = {}
	for _, cp in utf8.codes(s) do table.insert(out, utf8.char(cp)) end
	return table.concat(out, "\u{2009}")
end

local function lookupMeta(cat, id)
	if cat == "SpellScrolls" then
		return CosmeticCatalog.get("SpellUnlocks", id)
	end
	return CosmeticCatalog.get(cat, id)
end

local M = {}

function M.mount(parentFrame, callbacks)
	callbacks = callbacks or {}
	local say = callbacks.say or function() end
	local onCosmeticUpdate = callbacks.onCosmeticUpdate or function() end
	local onInviteBadge = callbacks.onInviteBadge or function() end
	local onOpenTradeTab = callbacks.onOpenTradeTab or function() end

	local tradeRemote = Remotes:WaitForChild("TradeRemote", 15)
	local tradeEvent  = Remotes:WaitForChild("TradeEvent", 15)
	local cosmeticRemote = Remotes:WaitForChild("CosmeticRemote", 15)

	local cosState = { owned = {}, counts = { WeaponSkins = {}, SpellSkins = {}, SpellScrolls = {} } }
	local activeSession = nil
	local pendingInvites = {}
	local onlinePlayers = {}
	local vaultFilter = "ALL"
	local busy = false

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
			Text = label, AutoButtonColor = false, FontFace = OSW(Enum.FontWeight.Bold), TextSize = 15,
			TextColor3 = col or C.BONE, BackgroundColor3 = bg or Color3.fromRGB(44, 46, 52),
			BackgroundTransparency = 0.08, BorderSizePixel = 0, Position = pos, Size = sz, ZIndex = z or 5, Parent = parent,
		})
		local st = MenuKit.stroke(b, C.LINE, 0.55)
		b.MouseEnter:Connect(function() MenuKit.sound(MenuKit.SND.hover, 0.1); st.Transparency = 0.2 end)
		b.MouseLeave:Connect(function() st.Transparency = 0.55 end)
		return b, st
	end

	-- =====================================================================
	-- TOP HEADER BAR
	-- =====================================================================
	local head = panel(parentFrame, UDim2.fromOffset(40, 0), UDim2.fromOffset(1840, 84), 2)
	frame(head, { Size = UDim2.fromOffset(48, 3), BackgroundColor3 = GOLD, ZIndex = 3 })
	text(head, track("SANCTUARY TRADING POST"), { font = OSW(Enum.FontWeight.Bold), size = 30, color = C.BONE, sz = UDim2.fromOffset(560, 36), pos = UDim2.fromOffset(26, 10), z = 3 })
	text(head, "PLAYER-TO-PLAYER EXCHANGE  \u{00B7}  WEAPON SKINS, SPELL SKINS, GACHA SPELL SCROLLS & YEN  \u{00B7}  4S ANTI-SCAM LOCK", { font = GOT(Enum.FontWeight.Bold), size = 10, color = C.DIM, sz = UDim2.fromOffset(960, 16), pos = UDim2.fromOffset(28, 52), z = 3 })
	local headStatusL = text(head, "SANCTUARY ONLINE: 0 SURVIVORS", { font = OSW(Enum.FontWeight.Medium), size = 20, color = GOLD, sz = UDim2.fromOffset(480, 28), pos = UDim2.fromOffset(1814, 28), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 3 })

	-- =====================================================================
	-- LEFT COLUMN: INCOMING INVITES + ONLINE SANCTUARY SURVIVORS
	-- =====================================================================
	local leftCol = panel(parentFrame, UDim2.fromOffset(40, 98), UDim2.fromOffset(410, 704), 2)
	frame(leftCol, { Size = UDim2.fromOffset(40, 2), BackgroundColor3 = C.AMBER, ZIndex = 3 })
	text(leftCol, track("INCOMING REQUESTS"), { font = OSW(Enum.FontWeight.Medium), size = 19, color = GOLD, sz = UDim2.fromOffset(360, 24), pos = UDim2.fromOffset(18, 14), z = 3 })
	local invScroll = new("ScrollingFrame", {
		Position = UDim2.fromOffset(14, 46), Size = UDim2.fromOffset(382, 186), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 4, ScrollBarImageColor3 = GOLD, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 3, Parent = leftCol,
	})
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = invScroll })

	frame(leftCol, { Position = UDim2.fromOffset(14, 244), Size = UDim2.fromOffset(382, 1), BackgroundColor3 = C.LINE, BackgroundTransparency = 0.72, ZIndex = 3 })
	text(leftCol, track("SURVIVORS IN SANCTUARY"), { font = OSW(Enum.FontWeight.Medium), size = 19, color = C.BONE, sz = UDim2.fromOffset(270, 24), pos = UDim2.fromOffset(18, 258), z = 3 })
	local refreshPlayersBtn = makeBtn(leftCol, "REFRESH", UDim2.fromOffset(308, 254), UDim2.fromOffset(88, 28), Color3.fromRGB(36, 38, 46), C.SOFT, 5)
	refreshPlayersBtn.TextSize = 12
	local playersScroll = new("ScrollingFrame", {
		Position = UDim2.fromOffset(14, 294), Size = UDim2.fromOffset(382, 396), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 4, ScrollBarImageColor3 = C.LINE, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 3, Parent = leftCol,
	})
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = playersScroll })

	-- =====================================================================
	-- CENTER COLUMN: ACTIVE TRADE TABLE (OR IDLE GUIDE)
	-- =====================================================================
	local centerCol = panel(parentFrame, UDim2.fromOffset(466, 98), UDim2.fromOffset(760, 704), 2)
	frame(centerCol, { Size = UDim2.fromOffset(44, 2), BackgroundColor3 = GOLD, ZIndex = 3 })

	local idleBox = frame(centerCol, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3 })
	text(idleBox, track("NO ACTIVE TRADE"), { font = OSW(Enum.FontWeight.Bold), size = 34, color = C.BONE, sz = UDim2.fromOffset(680, 42), pos = UDim2.fromOffset(40, 170), x = Enum.TextXAlignment.Center, z = 4 })
	text(idleBox, "Select any survivor on the left to send a trade invite, or accept an incoming request.\n\n1. Click items in your Tradable Vault (right) to offer up to 6 Weapon Skins, Spell Skins, or Gacha Spell Scrolls plus Yen.\n2. Both players click LOCK OFFER to trigger a 4-second anti-scam verification countdown.\n3. Any change to either offer immediately unlocks both sides.\n4. Click CONFIRM TRADE after the countdown to execute an atomic, disconnect-safe swap!", {
		size = 15, color = C.SOFT, wrap = true, y = Enum.TextYAlignment.Top,
		sz = UDim2.fromOffset(640, 220), pos = UDim2.fromOffset(60, 232), x = Enum.TextXAlignment.Center, z = 4,
	})
	local idleVaultNote = text(idleBox, "", { font = GOT(Enum.FontWeight.Bold), size = 12, color = GOLD, sz = UDim2.fromOffset(640, 24), pos = UDim2.fromOffset(60, 466), x = Enum.TextXAlignment.Center, z = 4 })

	local activeBox = frame(centerCol, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 3 })

	-- MY OFFER HALF
	local myHeadL = text(activeBox, "YOUR OFFER (CLICK SLOT TO REMOVE)", { font = OSW(Enum.FontWeight.Medium), size = 18, color = C.BONE, sz = UDim2.fromOffset(440, 24), pos = UDim2.fromOffset(18, 14), z = 4 })
	local myStateL = text(activeBox, "EDITING", { font = GOT(Enum.FontWeight.Bold), size = 12, color = C.DIM, sz = UDim2.fromOffset(220, 20), pos = UDim2.fromOffset(742, 16), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 4 })
	local myGrid = frame(activeBox, { Position = UDim2.fromOffset(18, 44), Size = UDim2.fromOffset(724, 176), BackgroundColor3 = Color3.fromRGB(10, 12, 16), BackgroundTransparency = 0.2, ZIndex = 4 })
	MenuKit.stroke(myGrid, C.LINE, 0.7)
	new("UIGridLayout", { CellSize = UDim2.fromOffset(230, 78), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = myGrid })
	new("UIPadding", { PaddingLeft = UDim.new(0, 7), PaddingTop = UDim.new(0, 5), Parent = myGrid })

	-- My Yen Row
	text(activeBox, "OFFER YEN:", { font = GOT(Enum.FontWeight.Bold), size = 12, color = GOLD, sz = UDim2.fromOffset(96, 34), pos = UDim2.fromOffset(18, 228), z = 4 })
	local yenInput = new("TextBox", {
		Text = "0", PlaceholderText = "0", ClearTextOnFocus = false, FontFace = OSW(Enum.FontWeight.Bold), TextSize = 18,
		TextColor3 = GOLD, BackgroundColor3 = Color3.fromRGB(14, 16, 22), BorderSizePixel = 0,
		Position = UDim2.fromOffset(114, 228), Size = UDim2.fromOffset(180, 34), ZIndex = 5, Parent = activeBox,
	})
	MenuKit.stroke(yenInput, GOLD, 0.5)
	local setYenBtn = makeBtn(activeBox, "SET YEN", UDim2.fromOffset(304, 228), UDim2.fromOffset(108, 34), Color3.fromRGB(72, 56, 18), GOLD, 5)
	setYenBtn.TextSize = 14
	local myYenActiveL = text(activeBox, "OFFERING: ¥0", { font = OSW(Enum.FontWeight.Medium), size = 17, color = GOLD, sz = UDim2.fromOffset(310, 34), pos = UDim2.fromOffset(742, 228), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 4 })

	-- DIVIDER
	frame(activeBox, { Position = UDim2.fromOffset(18, 274), Size = UDim2.fromOffset(724, 1), BackgroundColor3 = GOLD, BackgroundTransparency = 0.55, ZIndex = 4 })

	-- THEIR OFFER HALF
	local theirHeadL = text(activeBox, "PARTNER'S OFFER", { font = OSW(Enum.FontWeight.Medium), size = 18, color = Color3.fromRGB(115, 225, 255), sz = UDim2.fromOffset(440, 24), pos = UDim2.fromOffset(18, 286), z = 4 })
	local theirStateL = text(activeBox, "EDITING", { font = GOT(Enum.FontWeight.Bold), size = 12, color = C.DIM, sz = UDim2.fromOffset(220, 20), pos = UDim2.fromOffset(742, 288), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 4 })
	local theirGrid = frame(activeBox, { Position = UDim2.fromOffset(18, 316), Size = UDim2.fromOffset(724, 176), BackgroundColor3 = Color3.fromRGB(10, 12, 16), BackgroundTransparency = 0.2, ZIndex = 4 })
	MenuKit.stroke(theirGrid, C.LINE, 0.7)
	new("UIGridLayout", { CellSize = UDim2.fromOffset(230, 78), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = theirGrid })
	new("UIPadding", { PaddingLeft = UDim.new(0, 7), PaddingTop = UDim.new(0, 5), Parent = theirGrid })
	local theirYenL = text(activeBox, "PARTNER YEN OFFER: ¥0", { font = OSW(Enum.FontWeight.Bold), size = 18, color = GOLD, sz = UDim2.fromOffset(724, 28), pos = UDim2.fromOffset(18, 498), z = 4 })

	-- ANTI-SCAM STATUS + ACTION BAR
	local statusBox = frame(activeBox, { Position = UDim2.fromOffset(18, 534), Size = UDim2.fromOffset(724, 72), BackgroundColor3 = Color3.fromRGB(14, 16, 22), BackgroundTransparency = 0.1, ZIndex = 4 })
	local statusStroke = MenuKit.stroke(statusBox, C.LINE, 0.5)
	local tradeStatusL = text(statusBox, "ADD ITEMS FROM YOUR VAULT ON THE RIGHT, THEN LOCK YOUR OFFER.", { font = GOT(Enum.FontWeight.Bold), size = 12, color = C.SOFT, sz = UDim2.fromOffset(700, 34), pos = UDim2.fromOffset(12, 8), x = Enum.TextXAlignment.Center, wrap = true, z = 5 })
	local cdTrack = frame(statusBox, { Position = UDim2.fromOffset(18, 50), Size = UDim2.fromOffset(688, 10), BackgroundColor3 = C.FAINT, ZIndex = 5 })
	local cdFill = frame(cdTrack, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GOLD, ZIndex = 6 })

	local lockBtn = makeBtn(activeBox, "LOCK OFFER", UDim2.fromOffset(18, 622), UDim2.fromOffset(234, 62), Color3.fromRGB(48, 72, 128), C.BONE, 5)
	local confirmBtn = makeBtn(activeBox, "CONFIRM TRADE", UDim2.fromOffset(263, 622), UDim2.fromOffset(234, 62), Color3.fromRGB(36, 42, 46), C.DIM, 5)
	local cancelBtn = makeBtn(activeBox, "CANCEL TRADE", UDim2.fromOffset(508, 622), UDim2.fromOffset(234, 62), Color3.fromRGB(122, 28, 28), C.BONE, 5)
	lockBtn.TextSize = 20; confirmBtn.TextSize = 20; cancelBtn.TextSize = 18

	-- =====================================================================
	-- RIGHT COLUMN: YOUR TRADABLE VAULT (SKINS + SPELL SCROLLS)
	-- =====================================================================
	local rightCol = panel(parentFrame, UDim2.fromOffset(1242, 98), UDim2.fromOffset(638, 704), 2)
	frame(rightCol, { Size = UDim2.fromOffset(40, 2), BackgroundColor3 = Color3.fromRGB(92, 224, 255), ZIndex = 3 })
	text(rightCol, track("YOUR TRADABLE VAULT"), { font = OSW(Enum.FontWeight.Medium), size = 19, color = C.BONE, sz = UDim2.fromOffset(360, 24), pos = UDim2.fromOffset(18, 14), z = 3 })
	local vaultHintL = text(rightCol, "CLICK ANY ITEM TO ADD TO TRADE OFFER", { font = GOT(Enum.FontWeight.Bold), size = 10, color = C.DIM, sz = UDim2.fromOffset(360, 14), pos = UDim2.fromOffset(18, 40), z = 3 })

	local filterBtns = {}
	local FILTERS = {
		{ id = "ALL", label = "ALL" },
		{ id = "WeaponSkins", label = "WEAPONS" },
		{ id = "SpellSkins", label = "SPELLS" },
		{ id = "SpellScrolls", label = "SCROLLS" },
	}
	for i, fl in ipairs(FILTERS) do
		local fb = makeBtn(rightCol, fl.label, UDim2.fromOffset(18 + (i - 1) * 152, 62), UDim2.fromOffset(144, 30), i == 1 and Color3.fromRGB(154, 30, 28) or Color3.fromRGB(34, 36, 44), C.BONE, 5)
		fb.TextSize = 13
		filterBtns[fl.id] = fb
	end

	local vaultScroll = new("ScrollingFrame", {
		Position = UDim2.fromOffset(14, 102), Size = UDim2.fromOffset(610, 588), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 4, ScrollBarImageColor3 = GOLD, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 3, Parent = rightCol,
	})
	new("UIGridLayout", { CellSize = UDim2.fromOffset(292, 86), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = vaultScroll })

	-- =====================================================================
	-- RENDER HELPERS
	-- =====================================================================
	local function offeredQtyFor(cat, id)
		if not activeSession or not activeSession.myOffer then return 0 end
		for _, it in ipairs(activeSession.myOffer.items or {}) do
			if it.category == cat and it.id == id then return it.qty end
		end
		return 0
	end

	local renderAll -- forward

	local function buildOfferTile(parent, entry, removable)
		local meta = lookupMeta(entry.category, entry.id)
		local rm = LootboxCatalog.getRarity(meta and meta.rarity or "MilSpec")
		local tile = new("TextButton", {
			Text = "", AutoButtonColor = false, BackgroundColor3 = rm.bg, BackgroundTransparency = 0.16, BorderSizePixel = 0, ZIndex = 5, Parent = parent,
		})
		local st = MenuKit.stroke(tile, rm.color, 0.3)
		frame(tile, { Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = rm.color, ZIndex = 6 })
		local catTag = entry.category == "SpellScrolls" and "\u{2605} SPELL SCROLL" or (entry.category == "SpellSkins" and "SPELL SKIN" or "WEAPON SKIN")
		text(tile, catTag .. "  \u{00B7}  " .. rm.short, { font = GOT(Enum.FontWeight.Bold), size = 9, color = rm.color, sz = UDim2.fromOffset(180, 13), pos = UDim2.fromOffset(12, 8), z = 6 })
		text(tile, (meta and meta.name or entry.id):upper(), { font = OSW(Enum.FontWeight.Medium), size = 16, color = C.BONE, sz = UDim2.fromOffset(182, 22), pos = UDim2.fromOffset(12, 24), z = 6 })
		text(tile, removable and "CLICK TO REMOVE 1" or "OFFERED BY PARTNER", { font = GOT(Enum.FontWeight.Bold), size = 9, color = C.DIM, sz = UDim2.fromOffset(180, 14), pos = UDim2.fromOffset(12, 54), z = 6 })
		local qPill = frame(tile, { Position = UDim2.new(1, -8, 0.5, -14), AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromOffset(36, 28), BackgroundColor3 = Color3.fromRGB(16, 18, 24), ZIndex = 6 })
		MenuKit.stroke(qPill, GOLD, 0.3)
		text(qPill, "\u{00D7}" .. tostring(entry.qty or 1), { font = OSW(Enum.FontWeight.Bold), size = 15, color = GOLD, sz = UDim2.fromScale(1, 1), x = Enum.TextXAlignment.Center, z = 7 })
		if removable then
			tile.MouseEnter:Connect(function() st.Transparency = 0.05 end)
			tile.MouseLeave:Connect(function() st.Transparency = 0.3 end)
			tile.Activated:Connect(function()
				if busy or not tradeRemote then return end
				MenuKit.sound(MenuKit.SND.click, 0.22)
				busy = true
				local ok, res = pcall(function() return tradeRemote:InvokeServer("removeItem", entry.category, entry.id) end)
				busy = false
				if ok and type(res) == "table" and res.ok and res.session then
					activeSession = res.session
					renderAll()
				elseif ok and type(res) == "table" and res.msg then
					say(res.msg, C.RED)
				end
			end)
		end
	end

	local function renderInvitesAndPlayers()
		clear(invScroll)
		onInviteBadge(#pendingInvites)
		if #pendingInvites == 0 then
			text(invScroll, "No incoming trade requests.", { size = 13, color = C.DIM, sz = UDim2.new(1, -8, 0, 28), z = 4 })
		else
			for idx, inv in ipairs(pendingInvites) do
				local row = frame(invScroll, { Size = UDim2.new(1, -6, 0, 62), BackgroundColor3 = Color3.fromRGB(26, 24, 18), BackgroundTransparency = 0.1, LayoutOrder = idx, ZIndex = 4 })
				MenuKit.stroke(row, GOLD, 0.25)
				text(row, (inv.fromDisplay or inv.fromName):upper(), { font = OSW(Enum.FontWeight.Medium), size = 18, color = GOLD, sz = UDim2.fromOffset(200, 22), pos = UDim2.fromOffset(12, 8), z = 5 })
				text(row, "WANTS TO TRADE", { font = GOT(Enum.FontWeight.Bold), size = 10, color = C.SOFT, sz = UDim2.fromOffset(200, 14), pos = UDim2.fromOffset(12, 34), z = 5 })
				local acc = makeBtn(row, "ACCEPT", UDim2.new(1, -158, 0.5, -16), UDim2.fromOffset(74, 32), Color3.fromRGB(36, 114, 64), C.BONE, 6)
				local dec = makeBtn(row, "NO", UDim2.new(1, -78, 0.5, -16), UDim2.fromOffset(66, 32), Color3.fromRGB(96, 30, 30), C.BONE, 6)
				acc.TextSize = 13; dec.TextSize = 13
				acc.Activated:Connect(function()
					if busy or not tradeRemote then return end
					busy = true
					MenuKit.sound(MenuKit.SND.craft, 0.35)
					local ok, res = pcall(function() return tradeRemote:InvokeServer("accept", inv.fromId) end)
					busy = false
					if ok and type(res) == "table" and res.ok then
						activeSession = res.session
						for k = #pendingInvites, 1, -1 do if pendingInvites[k].fromId == inv.fromId then table.remove(pendingInvites, k) end end
						renderAll()
					else
						say(ok and tostring(res and res.msg) or "Trade failed.", C.RED)
					end
				end)
				dec.Activated:Connect(function()
					if busy or not tradeRemote then return end
					MenuKit.sound(MenuKit.SND.click, 0.2)
					pcall(function() tradeRemote:InvokeServer("decline", inv.fromId) end)
					for k = #pendingInvites, 1, -1 do if pendingInvites[k].fromId == inv.fromId then table.remove(pendingInvites, k) end end
					renderInvitesAndPlayers()
				end)
			end
		end

		clear(playersScroll)
		headStatusL.Text = activeSession
			and ("TRADING WITH " .. (activeSession.partner.displayName or activeSession.partner.name):upper())
			or ("SANCTUARY ONLINE: " .. #onlinePlayers .. " OTHER SURVIVOR" .. (#onlinePlayers == 1 and "" or "S"))
		if #onlinePlayers == 0 then
			text(playersScroll, "No other survivors in this Sanctuary server yet.\nInvite friends or deploy together — your Tradable Vault on the right is ready anytime!", {
				size = 13, color = C.DIM, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.new(1, -8, 0, 74), z = 4,
			})
		else
			for idx, pl in ipairs(onlinePlayers) do
				local row = frame(playersScroll, { Size = UDim2.new(1, -6, 0, 56), BackgroundColor3 = C.PANEL, BackgroundTransparency = 0.28, LayoutOrder = idx, ZIndex = 4 })
				MenuKit.stroke(row, C.LINE, 0.72)
				text(row, (pl.displayName or pl.name):upper(), { font = OSW(Enum.FontWeight.Medium), size = 18, color = C.BONE, sz = UDim2.fromOffset(230, 22), pos = UDim2.fromOffset(12, 8), z = 5 })
				text(row, pl.inTrade and "CURRENTLY IN A TRADE" or ("@" .. pl.name), { font = GOT(Enum.FontWeight.Bold), size = 10, color = pl.inTrade and GOLD or C.DIM, sz = UDim2.fromOffset(230, 14), pos = UDim2.fromOffset(12, 34), z = 5 })
				local reqBtn = makeBtn(row, pl.inTrade and "BUSY" or "TRADE", UDim2.new(1, -104, 0.5, -16), UDim2.fromOffset(92, 32), pl.inTrade and Color3.fromRGB(36, 38, 44) or Color3.fromRGB(154, 30, 28), C.BONE, 6)
				reqBtn.TextSize = 13
				if not pl.inTrade then
					reqBtn.Activated:Connect(function()
						if busy or not tradeRemote then return end
						busy = true
						MenuKit.sound(MenuKit.SND.click, 0.25)
						local ok, res = pcall(function() return tradeRemote:InvokeServer("request", pl.userId) end)
						busy = false
						if ok and type(res) == "table" then
							say(res.msg or "Request sent!", res.ok and GOLD or C.RED)
						end
					end)
				end
			end
		end
	end

	local function renderSession()
		if not activeSession then
			idleBox.Visible = true
			activeBox.Visible = false
			return
		end
		idleBox.Visible = false
		activeBox.Visible = true
		local my = activeSession.myOffer or { items = {}, yen = 0, locked = false, confirmed = false }
		local th = activeSession.theirOffer or { items = {}, yen = 0, locked = false, confirmed = false }
		local pName = (activeSession.partner and (activeSession.partner.displayName or activeSession.partner.name) or "PARTNER"):upper()

		myHeadL.Text = ("YOUR OFFER (%d / 6 SLOTS)"):format(#(my.items or {}))
		myStateL.Text = my.confirmed and "\u{2713} CONFIRMED" or (my.locked and "\u{1F512} LOCKED" or "EDITING")
		myStateL.TextColor3 = my.confirmed and C.GREEN or (my.locked and GOLD or C.DIM)
		myYenActiveL.Text = "OFFERING: " .. SYM .. fmtYen(my.yen or 0)

		theirHeadL.Text = pName .. ("'S OFFER (%d / 6 SLOTS)"):format(#(th.items or {}))
		theirStateL.Text = th.confirmed and "\u{2713} CONFIRMED" or (th.locked and "\u{1F512} LOCKED" or "EDITING")
		theirStateL.TextColor3 = th.confirmed and C.GREEN or (th.locked and GOLD or C.DIM)
		theirYenL.Text = pName .. " YEN OFFER:  " .. SYM .. fmtYen(th.yen or 0)

		clear(myGrid)
		for _, it in ipairs(my.items or {}) do buildOfferTile(myGrid, it, true) end
		clear(theirGrid)
		for _, it in ipairs(th.items or {}) do buildOfferTile(theirGrid, it, false) end

		lockBtn.Text = my.locked and "UNLOCK OFFER" or "LOCK OFFER"
		lockBtn.BackgroundColor3 = my.locked and Color3.fromRGB(92, 66, 20) or Color3.fromRGB(48, 72, 128)
		local ready = (activeSession.status == "ready")
		confirmBtn.BackgroundColor3 = (ready and not my.confirmed) and Color3.fromRGB(36, 124, 68) or Color3.fromRGB(36, 40, 46)
		confirmBtn.TextColor3 = (ready and not my.confirmed) and C.BONE or C.DIM
		confirmBtn.Text = my.confirmed and "WAITING PARTNER..." or "CONFIRM TRADE"

		if activeSession.status == "countdown" then
			statusStroke.Color = GOLD
			tradeStatusL.TextColor3 = GOLD
		elseif ready then
			statusStroke.Color = C.GREEN
			tradeStatusL.TextColor3 = C.GREEN
			tradeStatusL.Text = "ANTI-SCAM CHECK COMPLETE! BOTH PLAYERS CLICK CONFIRM TRADE TO SWAP."
			cdFill.Size = UDim2.fromScale(1, 1)
			cdFill.BackgroundColor3 = C.GREEN
		else
			statusStroke.Color = C.LINE
			tradeStatusL.TextColor3 = C.SOFT
			tradeStatusL.Text = (my.locked and not th.locked) and ("Waiting for " .. pName .. " to lock their offer...")
				or ((th.locked and not my.locked) and (pName .. " locked their offer! Review carefully and click LOCK OFFER."))
				or "Click items in your Vault (right) to offer them. Any edit resets both locks."
			cdFill.Size = UDim2.fromScale(0, 1)
			cdFill.BackgroundColor3 = GOLD
		end
	end

	local function renderVault()
		clear(vaultScroll)
		for id, fb in pairs(filterBtns) do
			fb.BackgroundColor3 = (id == vaultFilter) and Color3.fromRGB(154, 30, 28) or Color3.fromRGB(34, 36, 44)
		end
		local counts = cosState.counts or {}
		local entries = {}
		local totalItems = 0
		for _, cat in ipairs({ "SpellScrolls", "WeaponSkins", "SpellSkins" }) do
			local map = counts[cat] or {}
			for id, cnt in pairs(map) do
				local n = tonumber(cnt) or 0
				if n >= 1 and id ~= "Standard" and id ~= "Default" then
					totalItems += n
					if vaultFilter == "ALL" or vaultFilter == cat then
						local meta = lookupMeta(cat, id)
						if meta then
							local rm = LootboxCatalog.getRarity(meta.rarity)
							table.insert(entries, { cat = cat, id = id, count = n, meta = meta, rm = rm })
						end
					end
				end
			end
		end
		table.sort(entries, function(a, b)
			if a.rm.order ~= b.rm.order then return a.rm.order > b.rm.order end
			if a.cat ~= b.cat then return a.cat < b.cat end
			return a.meta.name < b.meta.name
		end)

		idleVaultNote.Text = ("YOUR TRADABLE VAULT: %d ITEM%s READY TO TRADE"):format(totalItems, totalItems == 1 and "" or "S")
		vaultHintL.Text = activeSession and "CLICK ANY ITEM TO ADD +1 COPY TO YOUR OFFER" or "START A TRADE TO OFFER ITEMS  ·  OR SELL DUPES IN ARMORY"

		if #entries == 0 then
			text(vaultScroll, "No tradable items in this category yet.\nUnbox Reliquary Cases to collect Weapon Skins, Spell Skins & Gacha Spell Scrolls!", {
				size = 14, color = C.DIM, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(580, 64), z = 4,
			})
			return
		end

		for idx, e in ipairs(entries) do
			local inOffer = offeredQtyFor(e.cat, e.id)
			local avail = math.max(0, e.count - inOffer)
			local card = new("TextButton", {
				Text = "", AutoButtonColor = false, LayoutOrder = idx,
				BackgroundColor3 = e.rm.bg, BackgroundTransparency = avail > 0 and 0.2 or 0.55, BorderSizePixel = 0, ZIndex = 4, Parent = vaultScroll,
			})
			local cst = MenuKit.stroke(card, e.rm.color, avail > 0 and 0.35 or 0.78)
			frame(card, { Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = e.rm.color, ZIndex = 5 })
			local catLbl = e.cat == "SpellScrolls" and "\u{2605} SPELL SCROLL" or (e.cat == "SpellSkins" and "SPELL SKIN" or "WEAPON SKIN")
			text(card, catLbl .. "  \u{00B7}  " .. e.rm.short, { font = GOT(Enum.FontWeight.Bold), size = 9, color = e.rm.color, sz = UDim2.fromOffset(220, 13), pos = UDim2.fromOffset(12, 8), z = 5 })
			text(card, e.meta.name:upper(), { font = OSW(Enum.FontWeight.Medium), size = 17, color = C.BONE, sz = UDim2.fromOffset(224, 22), pos = UDim2.fromOffset(12, 24), z = 5 })
			local sub = activeSession and (avail > 0 and "CLICK TO ADD TO OFFER" or "ALL COPIES IN OFFER") or ("VALUE: " .. SYM .. fmtYen(LootboxCatalog.salvageValue(e.meta.rarity)))
			text(card, sub, { font = GOT(Enum.FontWeight.Bold), size = 9, color = avail > 0 and C.SOFT or C.DIM, sz = UDim2.fromOffset(220, 14), pos = UDim2.fromOffset(12, 58), z = 5 })
			local qPill = frame(card, { Position = UDim2.new(1, -10, 0.5, -14), AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromOffset(44, 28), BackgroundColor3 = Color3.fromRGB(16, 18, 24), ZIndex = 5 })
			MenuKit.stroke(qPill, avail > 0 and GOLD or C.LINE, 0.35)
			text(qPill, "\u{00D7}" .. tostring(activeSession and avail or e.count), { font = OSW(Enum.FontWeight.Bold), size = 15, color = avail > 0 and GOLD or C.DIM, sz = UDim2.fromScale(1, 1), x = Enum.TextXAlignment.Center, z = 6 })

			card.MouseEnter:Connect(function() MenuKit.sound(MenuKit.SND.hover, 0.08); cst.Transparency = 0.08 end)
			card.MouseLeave:Connect(function() cst.Transparency = avail > 0 and 0.35 or 0.78 end)
			card.Activated:Connect(function()
				if not activeSession then
					say("Send or accept a trade request on the left to offer " .. e.meta.name .. "!", GOLD)
					return
				end
				if busy or avail <= 0 or not tradeRemote then return end
				MenuKit.sound(MenuKit.SND.click, 0.22)
				busy = true
				local ok, res = pcall(function() return tradeRemote:InvokeServer("addItem", e.cat, e.id) end)
				busy = false
				if ok and type(res) == "table" and res.ok and res.session then
					activeSession = res.session
					renderAll()
				elseif ok and type(res) == "table" and res.msg then
					say(res.msg, C.RED)
				end
			end)
		end
	end

	renderAll = function()
		renderInvitesAndPlayers()
		renderSession()
		renderVault()
	end

	-- Filter buttons
	for id, fb in pairs(filterBtns) do
		fb.Activated:Connect(function()
			MenuKit.sound(MenuKit.SND.click, 0.2)
			vaultFilter = id
			renderVault()
		end)
	end

	-- Session buttons
	setYenBtn.Activated:Connect(function()
		if busy or not activeSession or not tradeRemote then return end
		local amt = math.max(0, math.floor(tonumber(yenInput.Text:gsub("[^%d]", "")) or 0))
		busy = true
		MenuKit.sound(MenuKit.SND.click, 0.25)
		local ok, res = pcall(function() return tradeRemote:InvokeServer("setYen", amt) end)
		busy = false
		if ok and type(res) == "table" and res.ok then
			yenInput.Text = tostring(res.yen or 0)
			if res.session then activeSession = res.session end
			renderAll()
		elseif ok and type(res) == "table" and res.msg then
			say(res.msg, C.RED)
		end
	end)

	lockBtn.Activated:Connect(function()
		if busy or not activeSession or not tradeRemote then return end
		busy = true
		MenuKit.sound(MenuKit.SND.click, 0.3)
		local ok, res = pcall(function() return tradeRemote:InvokeServer("toggleLock") end)
		busy = false
		if ok and type(res) == "table" and res.ok and res.session then
			activeSession = res.session
			renderAll()
		elseif ok and type(res) == "table" and res.msg then
			say(res.msg, C.RED)
		end
	end)

	confirmBtn.Activated:Connect(function()
		if busy or not activeSession or activeSession.status ~= "ready" or not tradeRemote then return end
		busy = true
		MenuKit.sound(MenuKit.SND.craft, 0.4)
		local ok, res = pcall(function() return tradeRemote:InvokeServer("confirm") end)
		busy = false
		if ok and type(res) == "table" then
			if res.session then activeSession = res.session; renderAll() end
			if not res.ok and res.msg then say(res.msg, C.RED) end
		end
	end)

	cancelBtn.Activated:Connect(function()
		if busy or not activeSession or not tradeRemote then return end
		busy = true
		MenuKit.sound(MenuKit.SND.click, 0.25)
		pcall(function() tradeRemote:InvokeServer("cancel") end)
		busy = false
		activeSession = nil
		renderAll()
	end)

	local function pullState(overrideCos)
		if overrideCos then cosState = overrideCos end
		if not tradeRemote then renderAll() return end
		local ok, res = pcall(function() return tradeRemote:InvokeServer("state") end)
		if ok and type(res) == "table" and res.ok then
			activeSession = res.session
			pendingInvites = res.invites or {}
			onlinePlayers = res.players or {}
			if res.cosmetics then cosState = res.cosmetics end
		end
		renderAll()
	end

	refreshPlayersBtn.Activated:Connect(function()
		MenuKit.sound(MenuKit.SND.click, 0.2)
		pullState()
	end)

	-- Live countdown animation
	RunService.Heartbeat:Connect(function()
		if activeSession and activeSession.status == "countdown" and activeSession.countdownEnd and activeSession.countdownEnd > 0 then
			local left = math.max(0, activeSession.countdownEnd - workspace:GetServerTimeNow())
			tradeStatusL.Text = ("ANTI-SCAM VERIFICATION: %.1fs — CHECK PARTNER'S OFFER CAREFULLY!"):format(left)
			cdFill.Size = UDim2.fromScale(math.clamp(1 - left / 4.0, 0, 1), 1)
		end
	end)

	-- Live server push listener
	if tradeEvent then
		tradeEvent.OnClientEvent:Connect(function(kind, payload)
			payload = payload or {}
			if kind == "invite" then
				local exists = false
				for _, inv in ipairs(pendingInvites) do if inv.fromId == payload.fromId then exists = true break end end
				if not exists then table.insert(pendingInvites, payload) end
				MenuKit.sound(MenuKit.SND.craft, 0.35)
				say((payload.fromDisplay or payload.fromName or "A survivor") .. " sent you a Trade Request! Open the TRADE tab.", GOLD)
				renderInvitesAndPlayers()
			elseif kind == "update" then
				activeSession = payload
				renderAll()
			elseif kind == "closed" then
				activeSession = nil
				say(payload.reason or "Trade closed.", C.SOFT)
				pullState()
			elseif kind == "completed" then
				activeSession = nil
				if payload.cosmetics then
					cosState = payload.cosmetics
					onCosmeticUpdate(payload.cosmetics)
				end
				MenuKit.sound(MenuKit.SND.craft, 0.65)
				say(payload.msg or "Trade completed!", C.GREEN)
				pullState()
			elseif kind == "notice" then
				say(payload.msg or "", C.SOFT)
			end
		end)
	end

	local ctrl = {}
	function ctrl.refresh(overrideCos)
		pullState(overrideCos)
	end
	function ctrl.hasActiveTrade()
		return activeSession ~= nil
	end
	function ctrl.pendingCount()
		return #pendingInvites
	end

	task.defer(pullState)
	return ctrl
end

return M
