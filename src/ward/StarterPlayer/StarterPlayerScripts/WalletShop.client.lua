-- WalletShop
--
-- YEN on the client:
--   * the wallet counter top-right (RE-style): it slides in with a +amount
--     whenever your yen changes and stays up while the inventory is open
--   * the Sanctuary vending machine: triggering its prompt (Shop attribute)
--     opens the shop. Purchases are requested from WardSecretsService
--     (ShopRequest), which checks price, distance and room on the server.
-- Yen itself is the player's "Yen" attribute, set only by the server.

local Players                = game:GetService("Players")
local RunService             = game:GetService("RunService")
local UIS                    = game:GetService("UserInputService")
local ReplicatedStorage      = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")

local player       = Players.LocalPlayer
local HG           = ReplicatedStorage:WaitForChild("HorrorGame")
local Modules      = HG:WaitForChild("Modules")
local MenuKit      = require(Modules:WaitForChild("MenuKit"))
local WardInfo     = require(Modules:WaitForChild("WardInfo"))
local ItemRegistry = require(Modules:WaitForChild("ItemRegistry"))
local okWT, WeaponThumb = pcall(require, Modules:WaitForChild("WeaponThumb", 5))
if not okWT then WeaponThumb = nil end
local shopRequest  = HG:WaitForChild("Remotes"):WaitForChild("ShopRequest")
local SellPrices   = require(Modules:WaitForChild("SellPrices"))
-- SELL tab and offering box (Nov 17 2026): created by WardSecretsService, so looked up when used
local function remoteNamed(name) return HG.Remotes:FindFirstChild(name) end

local C = MenuKit.C
local frame, text, new, tween = MenuKit.frame, MenuKit.text, MenuKit.new, MenuKit.tween
local SYM = WardInfo.Currency.symbol
local fmt = WardInfo.formatYen

local SND_COIN = "rbxassetid://9113704038" -- coin drop (Pro Sound Effects)

---------------------------------------------------------------------------
-- Wallet counter
---------------------------------------------------------------------------
local hud = new("ScreenGui", { Name = "WalletHud", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 36,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = player:WaitForChild("PlayerGui") })
local pill = frame(hud, { Name = "Wallet", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -28, 0, 92),
	Size = UDim2.fromOffset(250, 42), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.2, Visible = false })
local hudScale = new("UIScale", { Parent = pill })
new("UIGradient", { Parent = pill, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.35, 0.45), NumberSequenceKeypoint.new(1, 0.25) }) })
frame(pill, { Size = UDim2.new(0, 2, 1, -10), Position = UDim2.new(1, -2, 0, 5), BackgroundColor3 = C.AMBER, BackgroundTransparency = 0.2 })
local coin = frame(pill, { Size = UDim2.fromOffset(26, 26), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0),
	BackgroundColor3 = Color3.fromRGB(40, 34, 18) })
MenuKit.corner(coin)
MenuKit.stroke(coin, C.AMBER, 0.15, 1.5)
text(coin, SYM, { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 16, color = C.AMBER, sz = UDim2.fromScale(1, 1), x = Enum.TextXAlignment.Center })
local amount = text(pill, "0", { font = MenuKit.oswald(Enum.FontWeight.Medium), size = 28, sz = UDim2.new(1, -56, 1, 0),
	x = Enum.TextXAlignment.Right })
local delta = text(pill, "", { font = MenuKit.oswald(Enum.FontWeight.Medium), size = 22, color = C.GREEN, sz = UDim2.fromOffset(120, 24),
	pos = UDim2.new(1, -56, 1, 4), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, transp = 1 })

local shown = tonumber(player:GetAttribute("Yen")) or 0
local counter = new("NumberValue", { Value = shown })
counter.Changed:Connect(function(v) amount.Text = fmt(v) end)
amount.Text = fmt(shown)

local showUntil = 0
local pendingDelta, deltaToken = 0, nil
local function bumpWallet(change)
	showUntil = os.clock() + 4
	if change == 0 then return end
	pendingDelta += change
	local token = {}
	deltaToken = token
	delta.Text = (pendingDelta > 0 and "+" or "\u{2212}") .. fmt(math.abs(pendingDelta))
	delta.TextColor3 = pendingDelta > 0 and C.GREEN or C.RED
	delta.TextTransparency = 0
	delta.Position = UDim2.new(1, -56, 1, 4)
	tween(delta, 0.4, { Position = UDim2.new(1, -56, 1, 0) })
	task.delay(2.2, function()
		if deltaToken ~= token then return end
		pendingDelta = 0
		tween(delta, 0.5, { TextTransparency = 1 })
	end)
end

local firstValue = player:GetAttribute("Yen") == nil
player:GetAttributeChangedSignal("Yen"):Connect(function()
	local v = tonumber(player:GetAttribute("Yen")) or 0
	local change = v - shown
	shown = v
	if firstValue then
		-- the first value is the saved balance, not something we just earned
		firstValue = false
		counter.Value = v
		return
	end
	tween(counter, 0.6, { Value = v }, Enum.EasingStyle.Quart)
	bumpWallet(change)
end)

local shopOpen = false

RunService.Heartbeat:Connect(function()
	local has = player:GetAttribute("Yen") ~= nil
	-- up in the inventory and for a few seconds after a change; hidden under the
	-- field menu tabs, in the shop (it shows its own total) and behind other overlays
	local inventory = _G.IsInventoryOpen and _G.IsInventoryOpen() or false
	local covered = _G.MENU_OPEN or shopOpen or _G.FIELD_MENU_OPEN == true or _G.OVERLAY_OPEN == true
	local want = has and not covered and (inventory or os.clock() < showUntil)
	if want ~= pill.Visible then pill.Visible = want end
	hudScale.Scale = math.clamp(workspace.CurrentCamera.ViewportSize.Y / 1080, 0.6, 1.3)
	-- slide left of the inventory panel while that is open (like the pickup feed)
	local inv = _G.IsInventoryOpen and _G.IsInventoryOpen() and not _G.FIELD_MENU_OPEN
	local x = -28
	if inv then
		local g = player.PlayerGui:FindFirstChild("InventoryGui")
		local panel = g and g:FindFirstChild("InvPanel")
		x = -(panel and panel.AbsoluteSize.X or 320) - 24
	end
	if pill.Position.X.Offset ~= x and not pill:GetAttribute("Sliding") then
		pill:SetAttribute("Sliding", true)
		tween(pill, 0.25, { Position = UDim2.new(1, x, 0, 92) }).Completed:Connect(function() pill:SetAttribute("Sliding", nil) end)
	end
end)

---------------------------------------------------------------------------
-- Shop UI
---------------------------------------------------------------------------
local gui, root = MenuKit.screen("VendingShop", 38)
local backdrop = frame(gui, { Name = "Backdrop", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.INK, BackgroundTransparency = 0.15, ZIndex = 1 })

text(root, WardInfo.Shop.title, { font = MenuKit.oswald(), size = 40, sz = UDim2.fromOffset(900, 48), pos = UDim2.fromOffset(150, 70), z = 3 })
local subtitle = text(root, "", { size = 17, color = C.DIM, sz = UDim2.fromOffset(620, 24), pos = UDim2.fromOffset(150, 120), z = 3 })
-- BUY / SELL tabs
local tabBuy = MenuKit.button(root, "BUY", { font = MenuKit.oswald(), size = 20, bg = Color3.fromRGB(44, 46, 50),
	sz = UDim2.fromOffset(110, 36), pos = UDim2.fromOffset(890, 124), anchor = Vector2.new(1, 0), z = 3 })
local tabBuyStroke = MenuKit.stroke(tabBuy, C.BONE, 0.15)
local tabSell = MenuKit.button(root, "SELL", { font = MenuKit.oswald(), size = 20, bg = Color3.fromRGB(44, 46, 50),
	sz = UDim2.fromOffset(110, 36), pos = UDim2.fromOffset(1010, 124), anchor = Vector2.new(1, 0), z = 3 })
local tabSellStroke = MenuKit.stroke(tabSell, C.BONE, 0.85)
local walletBig = text(root, "", { font = MenuKit.oswald(Enum.FontWeight.Medium), size = 40, color = C.AMBER, sz = UDim2.fromOffset(500, 48),
	pos = UDim2.fromOffset(1770, 70), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 3 })
text(root, "YOUR YEN", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 12, color = C.DIM, sz = UDim2.fromOffset(500, 16),
	pos = UDim2.fromOffset(1770, 122), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 3 })

local listPanel = frame(root, { Position = UDim2.fromOffset(150, 170), Size = UDim2.fromOffset(860, 780), BackgroundColor3 = C.INK,
	BackgroundTransparency = 0.35, ZIndex = 2 })
MenuKit.stroke(listPanel, C.LINE, 0.65)
local listScroll = new("ScrollingFrame", { Position = UDim2.fromOffset(12, 12), Size = UDim2.new(1, -24, 1, -24), BackgroundTransparency = 1,
	BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = C.LINE, CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 3, Parent = listPanel })
new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = listScroll })

local detail = frame(root, { Position = UDim2.fromOffset(1070, 170), Size = UDim2.fromOffset(700, 780), BackgroundColor3 = C.INK,
	BackgroundTransparency = 0.35, ZIndex = 2 })
MenuKit.stroke(detail, C.LINE, 0.65)
local dIconBox = frame(detail, { Size = UDim2.fromOffset(220, 220), Position = UDim2.fromOffset(40, 40), BackgroundColor3 = C.PANEL, ZIndex = 3 })
MenuKit.stroke(dIconBox, C.LINE, 0.6)
local dIcon = new("ImageLabel", { Size = UDim2.fromScale(0.8, 0.8), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 4, Parent = dIconBox })
local dTag = text(detail, "", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 13, color = C.DIM, sz = UDim2.fromOffset(380, 18),
	pos = UDim2.fromOffset(290, 48), z = 3 })
local dName = text(detail, "", { font = MenuKit.oswald(), size = 34, sz = UDim2.fromOffset(380, 84), pos = UDim2.fromOffset(290, 70),
	wrap = true, y = Enum.TextYAlignment.Top, z = 3 })
local dQty = text(detail, "", { size = 18, color = C.SOFT, sz = UDim2.fromOffset(380, 24), pos = UDim2.fromOffset(290, 166), z = 3 })
local dOwned = text(detail, "", { size = 16, color = C.DIM, sz = UDim2.fromOffset(380, 22), pos = UDim2.fromOffset(290, 196), z = 3 })
local dDesc = text(detail, "", { size = 19, color = C.SOFT, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(620, 220),
	pos = UDim2.fromOffset(40, 300), z = 3 })
local dPrice = text(detail, "", { font = MenuKit.oswald(Enum.FontWeight.Medium), size = 44, color = C.AMBER, sz = UDim2.fromOffset(300, 52),
	pos = UDim2.fromOffset(40, 560), z = 3 })
local buyBtn = MenuKit.button(detail, "BUY", { font = MenuKit.oswald(), size = 26, bg = Color3.fromRGB(44, 46, 50),
	sz = UDim2.fromOffset(300, 58), pos = UDim2.fromOffset(360, 556), z = 3 })
local buyStroke = MenuKit.stroke(buyBtn, C.BONE, 0.3)
local sellAllBtn = MenuKit.button(detail, "SELL ALL", { font = MenuKit.oswald(), size = 22, bg = Color3.fromRGB(44, 46, 50),
	sz = UDim2.fromOffset(300, 46), pos = UDim2.fromOffset(360, 626), z = 3 })
MenuKit.stroke(sellAllBtn, C.BONE, 0.5)
sellAllBtn.Visible = false
local statusText = text(detail, "", { font = MenuKit.gotham(Enum.FontWeight.Medium), size = 18, color = C.SOFT, sz = UDim2.fromOffset(620, 52),
	pos = UDim2.fromOffset(40, 694), wrap = true, y = Enum.TextYAlignment.Top, z = 3 })

local keysHint = text(root, "", { size = 15, color = C.DIM, sz = UDim2.fromOffset(1000, 22),
	pos = UDim2.fromOffset(1770, 1010), anchor = Vector2.new(1, 0.5), x = Enum.TextXAlignment.Right, z = 3 })
local closeBtn = MenuKit.button(root, "\u{00D7}  LEAVE", { size = 15, color = C.SOFT, bgT = 1, sz = UDim2.fromOffset(120, 30),
	pos = UDim2.fromOffset(150, 1010), anchor = Vector2.new(0, 0.5), z = 3 })
closeBtn.TextXAlignment = Enum.TextXAlignment.Left

local function tagOf(id, reg)
	if reg.isWeapon then return "FIREARM" end
	if reg.isMelee then return "MELEE WEAPON" end
	if reg.canHeal then return "RECOVERY" end
	if id:sub(1, 4) == "Ammo" then return "AMMUNITION" end
	return "CRAFTING MATERIAL"
end

local function owned(id)
	local n = 0
	for _, s in pairs(_G.INVENTORY or {}) do
		if type(s) == "table" and s.id == id then n += tonumber(s.quantity) or 1 end
	end
	return n
end

local rows = {}
local selected = 1
local busy = false
local statusUntil = 0

local function setStatus(msg, color)
	statusText.Text = msg or ""
	statusText.TextColor3 = color or C.SOFT
	statusUntil = os.clock() + 3
end

local iconFor = nil -- item id whose icon the detail panel shows
local mode = "buy" -- "buy" | "sell"
local confirmKey, confirmUntil = nil, 0 -- second press needed to sell weapons / big stacks
local function refresh()
	local yen = tonumber(player:GetAttribute("Yen")) or 0
	walletBig.Text = SYM .. " " .. fmt(yen)
	for i, r in ipairs(rows) do
		local on = i == selected
		r.btn.BackgroundColor3 = on and Color3.fromRGB(38, 40, 44) or C.PANEL
		r.btn.BackgroundTransparency = on and 0 or 0.3
		r.stroke.Transparency = on and 0.15 or 0.85
		if mode == "buy" then
			r.price.TextColor3 = yen >= r.entry.price and C.BONE or Color3.fromRGB(150, 80, 72)
		else
			r.price.TextColor3 = C.GREEN
		end
	end
	if os.clock() > statusUntil then statusText.Text = "" end
	local e = rows[selected] and rows[selected].entry
	local reg = e and ItemRegistry.get(e.id)
	if not reg then
		-- empty SELL list
		dIconBox.Visible = false
		iconFor = nil
		dTag.Text = ""
		dName.Text = mode == "sell" and "Nothing to sell" or ""
		dQty.Text, dOwned.Text, dPrice.Text = "", "", ""
		dDesc.Text = mode == "sell" and "The machine buys ammunition, recovery items, materials and weapons you carry. Key items stay with you." or ""
		buyBtn.Visible = false
		sellAllBtn.Visible = false
		return
	end
	dIconBox.Visible = true
	buyBtn.Visible = true
	if iconFor ~= e.id then
		iconFor = e.id
		if not (WeaponThumb and WeaponThumb.apply(dIcon, e.id, { aspect = 1 })) then
			if WeaponThumb then WeaponThumb.clear(dIcon) end
			MenuKit.setIcon(dIcon, reg.icon)
		end
	end
	dTag.Text = tagOf(e.id, reg)
	dName.Text = reg.name
	dDesc.Text = reg.description or ""
	if mode == "buy" then
		dQty.Text = e.qty > 1 and ("Pack of " .. e.qty) or "Single item"
		dOwned.Text = "In your inventory: " .. owned(e.id)
		dPrice.Text = SYM .. " " .. fmt(e.price)
		local afford = yen >= e.price
		buyBtn.Text = "BUY"
		buyBtn.TextColor3 = afford and C.BONE or C.DIM
		buyStroke.Transparency = afford and 0.3 or 0.8
		dPrice.TextColor3 = afford and C.AMBER or Color3.fromRGB(150, 80, 72)
		sellAllBtn.Visible = false
	else
		local have = owned(e.id)
		local armed = os.clock() < confirmUntil
		dQty.Text = ("The machine pays %s %s each"):format(SYM, fmt(e.unit))
		dOwned.Text = "You carry: " .. have
		dPrice.Text = "+" .. SYM .. " " .. fmt(e.unit)
		dPrice.TextColor3 = C.GREEN
		buyBtn.Text = (armed and confirmKey == e.id) and "CONFIRM" or "SELL ONE"
		buyBtn.TextColor3 = have > 0 and C.BONE or C.DIM
		buyStroke.Transparency = have > 0 and 0.3 or 0.8
		sellAllBtn.Visible = have > 1
		sellAllBtn.Text = (armed and confirmKey == e.id .. "*") and "CONFIRM" or ("SELL ALL  +%s %s"):format(SYM, fmt(e.unit * have))
	end
end

local function selectRow(i)
	if #rows == 0 then return end
	selected = (i - 1) % #rows + 1
	refresh()
	local r = rows[selected]
	local top, bottom = r.btn.AbsolutePosition.Y, r.btn.AbsolutePosition.Y + r.btn.AbsoluteSize.Y
	local vTop, vBottom = listScroll.AbsolutePosition.Y, listScroll.AbsolutePosition.Y + listScroll.AbsoluteSize.Y
	if top < vTop then
		listScroll.CanvasPosition -= Vector2.new(0, vTop - top + 6)
	elseif bottom > vBottom then
		listScroll.CanvasPosition += Vector2.new(0, bottom - vBottom + 6)
	end
end

local function addRow(e, label, priceText, order)
	local reg = ItemRegistry.get(e.id)
	local btn = MenuKit.button(listScroll, "", { bg = C.PANEL, bgT = 0.3, sz = UDim2.new(1, -10, 0, 64), z = 3 })
	btn.LayoutOrder = order
	local st = MenuKit.stroke(btn, C.BONE, 0.85)
	local ib = frame(btn, { Size = UDim2.fromOffset(48, 48), Position = UDim2.fromOffset(10, 8), BackgroundColor3 = Color3.fromRGB(20, 21, 23), ZIndex = 4 })
	local ic = new("ImageLabel", { Size = UDim2.fromScale(0.86, 0.86), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 5, Parent = ib })
	if not (WeaponThumb and WeaponThumb.apply(ic, e.id, { aspect = 1 })) then
		MenuKit.setIcon(ic, reg.icon)
	end
	text(btn, label, { size = 20, rich = true, sz = UDim2.fromOffset(520, 30), pos = UDim2.fromOffset(74, 17), z = 4 })
	local price = text(btn, priceText, { font = MenuKit.oswald(Enum.FontWeight.Medium), size = 24,
		sz = UDim2.fromOffset(200, 30), pos = UDim2.new(1, -20, 0.5, 0), anchor = Vector2.new(1, 0.5), x = Enum.TextXAlignment.Right, z = 4 })
	local index = #rows + 1
	btn.MouseEnter:Connect(function() MenuKit.sound(MenuKit.SND.hover, 0.12) end)
	btn.Activated:Connect(function()
		if selected ~= index then MenuKit.sound(MenuKit.SND.click, 0.25) end
		selectRow(index)
	end)
	table.insert(rows, { btn = btn, stroke = st, price = price, entry = e })
end

-- what the SELL tab lists: everything carried that the machine takes, most valuable stack first
local function sellEntries()
	local counts, order = {}, {}
	for _, s in pairs(_G.INVENTORY or {}) do
		if type(s) == "table" and type(s.id) == "string" then
			if not counts[s.id] then table.insert(order, s.id) end
			counts[s.id] = (counts[s.id] or 0) + (tonumber(s.quantity) or 1)
		end
	end
	local list = {}
	for _, id in ipairs(order) do
		local unit = SellPrices.unit(id)
		if unit and counts[id] > 0 and ItemRegistry.get(id) then table.insert(list, { id = id, unit = unit, have = counts[id] }) end
	end
	table.sort(list, function(a, b) return a.unit * a.have > b.unit * b.have end)
	return list
end
local function signature(list)
	local t = {}
	for _, e in ipairs(list) do t[#t + 1] = e.id .. ":" .. e.have end
	return table.concat(t, ",")
end
local sellSig = ""

local function buildRows()
	local keepId = rows[selected] and rows[selected].entry.id
	for _, r in ipairs(rows) do r.btn:Destroy() end
	table.clear(rows)
	if mode == "buy" then
		for i, e in ipairs(WardInfo.Shop.items) do
			local reg = ItemRegistry.get(e.id)
			if reg then
				addRow(e, reg.name .. (e.qty > 1 and ('  <font color="#9C988F">\u{00D7}' .. e.qty .. "</font>") or ""), SYM .. " " .. fmt(e.price), i)
			end
		end
	else
		local list = sellEntries()
		sellSig = signature(list)
		for i, e in ipairs(list) do
			local reg = ItemRegistry.get(e.id)
			addRow(e, reg.name .. ('  <font color="#9C988F">\u{00D7}' .. e.have .. "</font>"), "+" .. SYM .. " " .. fmt(e.unit), i)
		end
	end
	selected = 1
	if keepId then
		for i, r in ipairs(rows) do if r.entry.id == keepId then selected = i break end end
	end
end

local function setMode(m)
	mode = m
	confirmKey = nil
	tabBuyStroke.Transparency = m == "buy" and 0.15 or 0.85
	tabSellStroke.Transparency = m == "sell" and 0.15 or 0.85
	tabBuy.TextColor3 = m == "buy" and C.BONE or C.DIM
	tabSell.TextColor3 = m == "sell" and C.BONE or C.DIM
	subtitle.Text = m == "buy" and "Payment in yen only. The machine doesn't give change."
		or ("Sells at %d%% of the shop price. Tune-ups stay with you."):format(math.floor(SellPrices.RATE * 100 + 0.5))
	keysHint.Text = m == "buy" and "[Left / Right] Buy / Sell     [Up / Down] Select     [Enter] Buy     [Backspace] Leave"
		or "[Left / Right] Buy / Sell     [Up / Down] Select     [Enter] Sell one     [F] Sell all     [Backspace] Leave"
	buildRows()
	listScroll.CanvasPosition = Vector2.zero
	selectRow(selected)
	refresh()
end
tabBuy.Activated:Connect(function() if mode ~= "buy" then MenuKit.sound(MenuKit.SND.click, 0.25); setMode("buy") end end)
tabSell.Activated:Connect(function() if mode ~= "sell" then MenuKit.sound(MenuKit.SND.click, 0.25); setMode("sell") end end)
setMode("buy")

local function buy()
	local r = rows[selected]
	if busy or not r then return end
	local yen = tonumber(player:GetAttribute("Yen")) or 0
	if yen < r.entry.price then
		setStatus("Not enough yen.", C.RED)
		MenuKit.sound(MenuKit.SND.click, 0.3, 0.6)
		return
	end
	busy = true
	local okCall, ok, result = pcall(function() return shopRequest:InvokeServer(r.entry.key) end)
	busy = false
	if okCall and ok then
		MenuKit.sound(SND_COIN, 0.45)
		local reg = ItemRegistry.get(r.entry.id)
		setStatus(("Purchased %s%s."):format(reg and reg.name or r.entry.id, r.entry.qty > 1 and (" \u{00D7}" .. r.entry.qty) or ""), C.GREEN)
		if _G.PushPickupFeed then
			pcall(_G.PushPickupFeed, r.entry.id, r.entry.qty, { header = "PURCHASED", color = C.GREEN })
		end
	else
		setStatus(okCall and tostring(result) or "The machine didn't respond.", C.RED)
		MenuKit.sound(MenuKit.SND.click, 0.3, 0.6)
	end
	refresh()
end

local function sell(all)
	local r = rows[selected]
	if busy or not r then return end
	local e = r.entry
	local have = owned(e.id)
	if have < 1 then
		setStatus("You don't have any left.", C.RED)
		return
	end
	local reg = ItemRegistry.get(e.id)
	local qty = all and have or 1
	local key = e.id .. (all and "*" or "")
	-- weapons and big sales need a second press
	if (reg and (reg.isWeapon or reg.isMelee)) or e.unit * qty >= 1000 then
		if not (confirmKey == key and os.clock() < confirmUntil) then
			confirmKey, confirmUntil = key, os.clock() + 3
			setStatus(("Press again to sell %s%s for %s %s."):format(reg and reg.name or e.id, qty > 1 and (" \u{00D7}" .. qty) or "",
				SYM, fmt(e.unit * qty)), C.AMBER)
			MenuKit.sound(MenuKit.SND.click, 0.25)
			refresh()
			return
		end
	end
	confirmKey, confirmUntil = nil, 0
	if reg and reg.isWeapon and _G.UnequipWeapon then pcall(_G.UnequipWeapon) end
	local rf = remoteNamed("SellRequest")
	if not rf then
		setStatus("The machine isn't buying right now.", C.RED)
		return
	end
	busy = true
	local okCall, ok, result = pcall(function() return rf:InvokeServer(e.id, qty) end)
	busy = false
	if okCall and ok and type(result) == "table" then
		MenuKit.sound(SND_COIN, 0.45)
		setStatus(("Sold %s%s for %s %s."):format(reg and reg.name or e.id, (result.qty or 1) > 1 and (" \u{00D7}" .. result.qty) or "",
			SYM, fmt(result.earned or 0)), C.GREEN)
	else
		setStatus(okCall and tostring(result) or "The machine didn't respond.", C.RED)
		MenuKit.sound(MenuKit.SND.click, 0.3, 0.6)
	end
	refresh()
end

buyBtn.Activated:Connect(function() if mode == "buy" then buy() else sell(false) end end)
sellAllBtn.Activated:Connect(function() if mode == "sell" then sell(true) end end)

local machinePart = nil
local function close()
	if not shopOpen then return end
	shopOpen = false
	gui.Enabled = false
	MenuKit.blur("VendingShop", false)
	MenuKit.popFocus("VendingShop")
end

local function open(part)
	if shopOpen or not MenuKit.canOpen() then return end
	machinePart = part
	shopOpen = true
	MenuKit.pushFocus("VendingShop")
	MenuKit.blur("VendingShop", true)
	gui.Enabled = true
	backdrop.BackgroundTransparency = 1
	tween(backdrop, 0.25, { BackgroundTransparency = 0.15 })
	listPanel.Position = UDim2.fromOffset(120, 170)
	tween(listPanel, 0.3, { Position = UDim2.fromOffset(150, 170) }, Enum.EasingStyle.Quint)
	setStatus("")
	setMode(mode)
	MenuKit.sound(MenuKit.SND.click, 0.3)
end
closeBtn.Activated:Connect(close)
_G.OpenVendingShop = open

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt:GetAttribute("Shop") == true then open(prompt.Parent) end
end)

UIS.InputBegan:Connect(function(input)
	if not shopOpen then return end
	local k = input.KeyCode
	if k == Enum.KeyCode.Backspace or k == Enum.KeyCode.Escape or k == Enum.KeyCode.ButtonB then
		close()
	elseif k == Enum.KeyCode.Up or k == Enum.KeyCode.W or k == Enum.KeyCode.DPadUp then
		selectRow(selected - 1); MenuKit.sound(MenuKit.SND.hover, 0.15)
	elseif k == Enum.KeyCode.Down or k == Enum.KeyCode.S or k == Enum.KeyCode.DPadDown then
		selectRow(selected + 1); MenuKit.sound(MenuKit.SND.hover, 0.15)
	elseif k == Enum.KeyCode.Left or k == Enum.KeyCode.Right or k == Enum.KeyCode.A or k == Enum.KeyCode.D
		or k == Enum.KeyCode.DPadLeft or k == Enum.KeyCode.DPadRight or k == Enum.KeyCode.ButtonL1 or k == Enum.KeyCode.ButtonR1 then
		MenuKit.sound(MenuKit.SND.click, 0.25)
		setMode(mode == "buy" and "sell" or "buy")
	elseif k == Enum.KeyCode.Return or k == Enum.KeyCode.KeypadEnter or k == Enum.KeyCode.ButtonA then
		if mode == "buy" then buy() else sell(false) end
	elseif (k == Enum.KeyCode.F or k == Enum.KeyCode.ButtonX) and mode == "sell" then
		sell(true)
	end
end)

local acc = 0
RunService.Heartbeat:Connect(function(dt)
	if not shopOpen then return end
	if _G.MENU_OPEN or player:GetAttribute("InGame") == true then close() return end
	acc += dt
	if acc < 0.25 then return end
	acc = 0
	if mode == "sell" then
		-- the inventory syncs in after each sale: rebuild the list when what you carry changes
		local sig = signature(sellEntries())
		if sig ~= sellSig then
			buildRows()
			selectRow(math.min(selected, math.max(1, #rows)))
		end
	end
	refresh()
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if machinePart and hrp and (hrp.Position - machinePart.Position).Magnitude > WardInfo.Shop.range + 4 then close() end
end)

local died = HG.Remotes:FindFirstChild("PlayerDied")
if died then died.OnClientEvent:Connect(close) end

---------------------------------------------------------------------------
-- Daily offering box at the gabled shrine (Nov 17 2026)
---------------------------------------------------------------------------
local offeringBusy = false
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt:GetAttribute("Offering") ~= true or offeringBusy then return end
	local rf = remoteNamed("OfferingRequest")
	if not rf then return end
	offeringBusy = true
	local okCall, ok, res = pcall(function() return rf:InvokeServer() end)
	offeringBusy = false
	local hint = _G.ShowHint
	if okCall and ok and type(res) == "table" then
		MenuKit.sound(SND_COIN, 0.5)
		local reg = ItemRegistry.get(res.id)
		local msg = ("Offering accepted. Day %d in a row: +%s %s"):format(res.streak, SYM, fmt(res.yen))
		if res.gotItem and reg then
			msg ..= (" and %s%s."):format(reg.name, res.qty > 1 and (" \u{00D7}" .. res.qty) or "")
			if _G.PushPickupFeed then pcall(_G.PushPickupFeed, res.id, res.qty, { header = "OFFERING", color = C.AMBER }) end
		elseif reg then
			msg ..= (". No room for the %s."):format(reg.name)
		else
			msg ..= "."
		end
		if res.next then msg ..= (" Come back tomorrow for %s %s."):format(SYM, fmt(res.next.yen)) end
		if hint then pcall(hint, msg, "info") end
	elseif hint then
		pcall(hint, okCall and tostring(res) or "The shrine didn't answer.", "locked")
	end
end)
