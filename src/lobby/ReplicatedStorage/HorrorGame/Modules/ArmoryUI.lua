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
local LootboxCatalog  = require(Mods:WaitForChild("LootboxCatalog"))
local WeaponViewport  = require(Mods:WaitForChild("WeaponSkinViewport"))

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

local M = {}

function M.mount(parentFrame, callbacks)
	callbacks = callbacks or {}
	local say = callbacks.say or function() end
	local openCases = callbacks.openCases or function() end
	local onRefreshPlay = callbacks.onRefreshPlay or function() end

	local cosmeticRemote = Remotes:WaitForChild("CosmeticRemote", 15)
	local cosState = { owned = {}, equipped = {}, weaponEquipped = {} }
	local subTab = "skins"
	local selWeaponId = CosmeticCatalog.WEAPONS[1].id
	local selSkinId = "Standard"
	local busy = false
	local tabVisible = false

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
	text(head, track("ARMORY & WEAPON SKINS"), { font = OSW(Enum.FontWeight.Bold), size = 32, color = C.BONE, sz = UDim2.fromOffset(520, 38), pos = UDim2.fromOffset(26, 12), z = 3 })
	text(head, "HIGH-POLY 3D WEAPON FINISHES  \u{00B7}  SAVED PERMANENTLY ACROSS SANCTUARY & SHIMOKAWA WARD", { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.DIM, sz = UDim2.fromOffset(720, 16), pos = UDim2.fromOffset(28, 56), z = 3 })

	local btnSubSkins = makeBtn(head, "WEAPON SKINS (3D)", UDim2.fromOffset(1020, 22), UDim2.fromOffset(240, 48), Color3.fromRGB(154, 30, 28), C.BONE, 4)
	local btnSubVanity = makeBtn(head, "LENSES & TITLES", UDim2.fromOffset(1274, 22), UDim2.fromOffset(240, 48), Color3.fromRGB(36, 38, 46), C.SOFT, 4)
	local btnGotoCases, stGotoCases = makeBtn(head, "\u{2605} OPEN RELIQUARY CASES", UDim2.fromOffset(1536, 22), UDim2.fromOffset(280, 48), Color3.fromRGB(64, 48, 16), GOLD, 4)
	stGotoCases.Color = GOLD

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
	local actionBtn, actionStroke = makeBtn(stageCol, "EQUIP SKIN", UDim2.fromOffset(26, 608), UDim2.fromOffset(848, 60), Color3.fromRGB(36, 108, 62), C.BONE, 5)
	actionBtn.TextSize = 24

	local skinCol = panel(skinsView, UDim2.fromOffset(1334, 0), UDim2.fromOffset(506, 694), 2)
	frame(skinCol, { Size = UDim2.fromOffset(40, 2), BackgroundColor3 = GOLD, ZIndex = 3 })
	local skinColTitle = text(skinCol, track("AVAILABLE FINISHES"), { font = OSW(Enum.FontWeight.Medium), size = 20, sz = UDim2.fromOffset(460, 26), pos = UDim2.fromOffset(20, 14), z = 3 })
	local skinScroll = new("ScrollingFrame", {
		Position = UDim2.fromOffset(14, 50), Size = UDim2.fromOffset(478, 632), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 4, ScrollBarImageColor3 = GOLD, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 3, Parent = skinCol,
	})
	new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = skinScroll })

	-- VIEW 2: FLASHLIGHT LENSES & SURVIVOR TITLES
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

	local function refreshSkinsView()
		local ownedSkins = (cosState.owned and cosState.owned.WeaponSkins) or {}

		clear(gunScroll)
		for idx, w in ipairs(CosmeticCatalog.WEAPONS) do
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
			local stText = isEq and "\u{2713} EQUIPPED" or (isOwned and "OWNED  \u{00B7}  CLICK TO PREVIEW" or "LOCKED  \u{00B7}  RELIQUARY CASE")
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
		stageDescL.Text = (curSk and curSk.desc) or ""
		stageStatusL.Text = isEq and "\u{2713} EQUIPPED" or (isOwned and "UNLOCKED" or "CASE DROP")
		stageStatusL.TextColor3 = isEq and C.GREEN or (isOwned and GOLD or C.DIM)

		if isEq then
			actionBtn.Text = "\u{2713}  CURRENTLY EQUIPPED ON " .. ((wMeta and wMeta.name or selWeaponId):upper())
			actionBtn.BackgroundColor3 = Color3.fromRGB(30, 56, 38)
			actionBtn.TextColor3 = C.GREEN
			actionStroke.Color = C.GREEN
		elseif isOwned then
			actionBtn.Text = "EQUIP ON " .. ((wMeta and wMeta.name or selWeaponId):upper())
			actionBtn.BackgroundColor3 = Color3.fromRGB(36, 114, 64)
			actionBtn.TextColor3 = C.BONE
			actionStroke.Color = C.GREEN
		else
			actionBtn.Text = "\u{2605}  UNBOX IN RELIQUARY CASES"
			actionBtn.BackgroundColor3 = Color3.fromRGB(154, 30, 28)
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
					local owned = (ownedCat[item.id] == true) or (item.price == 0) or isFree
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
					local lbl = eq and "\u{2713} EQUIPPED" or (owned and "EQUIP" or (SYM .. fmtYen(item.price)))
					local bg = eq and Color3.fromRGB(30, 56, 38) or (owned and Color3.fromRGB(48, 52, 60) or (yenNow >= item.price and Color3.fromRGB(154, 30, 28) or Color3.fromRGB(36, 38, 42)))
					local b = makeBtn(row, lbl, UDim2.new(1, -158, 0.5, -21), UDim2.fromOffset(144, 42), bg, eq and C.GREEN or C.BONE, 6)
					b.TextSize = 15
					b.Activated:Connect(function()
						if busy or eq or not cosmeticRemote then return end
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

	local function setSubTab(t)
		subTab = t
		skinsView.Visible = t == "skins"
		vanityView.Visible = t == "vanity"
		btnSubSkins.BackgroundColor3 = t == "skins" and Color3.fromRGB(154, 30, 28) or Color3.fromRGB(36, 38, 46)
		btnSubSkins.TextColor3 = t == "skins" and C.BONE or C.SOFT
		btnSubVanity.BackgroundColor3 = t == "vanity" and Color3.fromRGB(154, 30, 28) or Color3.fromRGB(36, 38, 46)
		btnSubVanity.TextColor3 = t == "vanity" and C.BONE or C.SOFT
		weaponVP:setActive(tabVisible and t == "skins")
		if t == "skins" then refreshSkinsView() else refreshVanityView() end
	end

	btnSubSkins.Activated:Connect(function() MenuKit.sound(MenuKit.SND.click, 0.22); setSubTab("skins") end)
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
		if subTab == "skins" then refreshSkinsView() else refreshVanityView() end
		return cosState
	end
	function ctrl.setVisible(on)
		tabVisible = on
		weaponVP:setActive(on and subTab == "skins")
	end
	function ctrl.getState()
		return cosState
	end
	return ctrl
end

return M
