-- GunsmithMenu
--
-- The Sanctuary's workbench. Triggering its prompt (Gunsmith attribute,
-- WardSecretsService) opens this: every weapon that can be tuned
-- (WeaponUpgrades.WEAPONS), its four stats, their levels and what the next
-- level costs - yen plus Scrap you carry. The work itself is checked and done
-- on the server (UpgradeRequest); levels are the player's Upg_<weaponId>
-- attributes, set only by the server. A weapon has to be carried to the bench.

local Players                = game:GetService("Players")
local RunService             = game:GetService("RunService")
local UIS                    = game:GetService("UserInputService")
local ReplicatedStorage      = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")

local player         = Players.LocalPlayer
local HG             = ReplicatedStorage:WaitForChild("HorrorGame")
local Modules        = HG:WaitForChild("Modules")
local MenuKit        = require(Modules:WaitForChild("MenuKit"))
local WardInfo       = require(Modules:WaitForChild("WardInfo"))
local ItemRegistry   = require(Modules:WaitForChild("ItemRegistry"))
local WeaponUpgrades = require(Modules:WaitForChild("WeaponUpgrades"))
local okWT, WeaponThumb = pcall(require, Modules:WaitForChild("WeaponThumb", 5))
if not okWT then WeaponThumb = nil end
local upgradeRequest = HG:WaitForChild("Remotes"):WaitForChild("UpgradeRequest")

local C = MenuKit.C
local frame, text, new, tween = MenuKit.frame, MenuKit.text, MenuKit.new, MenuKit.tween
local SYM = WardInfo.Currency.symbol
local fmt = WardInfo.formatYen

local RANGE    = 10
local STEEL    = Color3.fromRGB(150, 156, 166)
local SND_WORK = "rbxassetid://138659998970219" -- a slide racked back home

local function carried(id)
	local n = 0
	for _, s in pairs(_G.INVENTORY or {}) do
		if type(s) == "table" and s.id == id then n += tonumber(s.quantity) or 1 end
	end
	return n
end

-- the weapons, cheapest first
local WEAPONS = {}
for id, spec in pairs(WeaponUpgrades.WEAPONS) do
	if ItemRegistry.get(id) then table.insert(WEAPONS, { id = id, spec = spec, reg = ItemRegistry.get(id) }) end
end
table.sort(WEAPONS, function(a, b) return a.spec.price < b.spec.price end)

---------------------------------------------------------------------------
-- UI
---------------------------------------------------------------------------
local gui, root = MenuKit.screen("GunsmithMenu", 38)
local backdrop = frame(gui, { Name = "Backdrop", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.INK, BackgroundTransparency = 0.15, ZIndex = 1 })

text(root, "THE GUNSMITH'S BENCH", { font = MenuKit.oswald(), size = 40, sz = UDim2.fromOffset(900, 48), pos = UDim2.fromOffset(150, 70), z = 3 })
text(root, "Bring the gun and the scrap to work it with. What you change here stays changed.", { size = 17, color = C.DIM,
	sz = UDim2.fromOffset(1000, 24), pos = UDim2.fromOffset(150, 120), z = 3 })
local walletBig = text(root, "", { font = MenuKit.oswald(Enum.FontWeight.Medium), size = 40, color = C.AMBER, sz = UDim2.fromOffset(500, 48),
	pos = UDim2.fromOffset(1770, 70), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 3 })
local scrapBig = text(root, "", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 13, color = C.DIM, sz = UDim2.fromOffset(600, 16),
	pos = UDim2.fromOffset(1770, 122), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 3 })

local listPanel = frame(root, { Position = UDim2.fromOffset(150, 170), Size = UDim2.fromOffset(600, 780), BackgroundColor3 = C.INK,
	BackgroundTransparency = 0.35, ZIndex = 2 })
MenuKit.stroke(listPanel, C.LINE, 0.65)
local list = new("ScrollingFrame", { Position = UDim2.fromOffset(12, 12), Size = UDim2.new(1, -24, 1, -24), BackgroundTransparency = 1,
	BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = C.LINE, CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 3, Parent = listPanel })
new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })

local detail = frame(root, { Position = UDim2.fromOffset(790, 170), Size = UDim2.fromOffset(980, 780), BackgroundColor3 = C.INK,
	BackgroundTransparency = 0.35, ZIndex = 2 })
MenuKit.stroke(detail, C.LINE, 0.65)
local dIcon = new("ImageLabel", { Size = UDim2.fromOffset(172, 110), Position = UDim2.fromOffset(30, 36), BackgroundTransparency = 1,
	ScaleType = Enum.ScaleType.Fit, ZIndex = 3, Parent = detail })
local dName = text(detail, "", { font = MenuKit.oswald(), size = 38, sz = UDim2.fromOffset(700, 48), pos = UDim2.fromOffset(220, 40), z = 3 })
local dNote = text(detail, "", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 14, color = C.DIM, sz = UDim2.fromOffset(700, 18),
	pos = UDim2.fromOffset(220, 94), z = 3 })
local dDesc = text(detail, "", { size = 17, color = C.SOFT, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(700, 44),
	pos = UDim2.fromOffset(220, 118), z = 3 })
frame(detail, { Size = UDim2.fromOffset(900, 1), Position = UDim2.fromOffset(40, 172), BackgroundColor3 = C.LINE, BackgroundTransparency = 0.6, ZIndex = 3 })

local statRows = {}
for i, s in ipairs(WeaponUpgrades.STATS) do
	local y = 190 + (i - 1) * 118
	local row = MenuKit.button(detail, "", { bg = C.PANEL, bgT = 0.3, sz = UDim2.fromOffset(900, 106), pos = UDim2.fromOffset(40, y), z = 3 })
	local st = MenuKit.stroke(row, C.BONE, 0.85)
	text(row, string.upper(s.name), { font = MenuKit.oswald(Enum.FontWeight.Medium), size = 24, sz = UDim2.fromOffset(260, 30), pos = UDim2.fromOffset(20, 14), z = 4 })
	local pips = frame(row, { Size = UDim2.fromOffset(260, 12), Position = UDim2.fromOffset(20, 56), BackgroundTransparency = 1, ZIndex = 4 })
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), Parent = pips })
	local lvl = text(row, "", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 12, color = C.DIM, sz = UDim2.fromOffset(260, 16), pos = UDim2.fromOffset(20, 76), z = 4 })
	local val = text(row, "", { font = MenuKit.oswald(Enum.FontWeight.Medium), size = 28, rich = true, sz = UDim2.fromOffset(280, 36),
		pos = UDim2.fromOffset(300, 22), z = 4 })
	local cost = text(row, "", { font = MenuKit.oswald(Enum.FontWeight.Medium), size = 20, rich = true, sz = UDim2.fromOffset(280, 26),
		pos = UDim2.fromOffset(300, 62), z = 4 })
	local btn = MenuKit.button(row, "UPGRADE", { font = MenuKit.oswald(), size = 22, bg = Color3.fromRGB(44, 46, 50),
		sz = UDim2.fromOffset(250, 58), pos = UDim2.new(1, -20, 0.5, 0), anchor = Vector2.new(1, 0.5), z = 4 })
	local bStroke = MenuKit.stroke(btn, C.BONE, 0.3)
	table.insert(statRows, { stat = s, row = row, stroke = st, pips = pips, pipFrames = {}, lvl = lvl, val = val, cost = cost, btn = btn, bStroke = bStroke })
end

local statusText = text(detail, "", { font = MenuKit.gotham(Enum.FontWeight.Medium), size = 18, color = C.SOFT, wrap = true,
	sz = UDim2.fromOffset(900, 48), pos = UDim2.fromOffset(40, 680), z = 3 })

text(root, "[Up / Down] Weapon     [Left / Right] Stat     [Enter] Upgrade     [Backspace] Leave", { size = 15, color = C.DIM,
	sz = UDim2.fromOffset(1100, 22), pos = UDim2.fromOffset(1770, 1010), anchor = Vector2.new(1, 0.5), x = Enum.TextXAlignment.Right, z = 3 })
local closeBtn = MenuKit.button(root, "\u{00D7}  LEAVE", { size = 15, color = C.SOFT, bgT = 1, sz = UDim2.fromOffset(120, 30),
	pos = UDim2.fromOffset(150, 1010), anchor = Vector2.new(0, 0.5), z = 3 })
closeBtn.TextXAlignment = Enum.TextXAlignment.Left

---------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------
local rows = {}
local selected, selStat = 1, 1
local lastDetailWeaponId = nil
local busy, open_ = false, false
local statusUntil = 0

local function setStatus(msg, color)
	statusText.Text = msg or ""
	statusText.TextColor3 = color or C.SOFT
	statusUntil = os.clock() + 4
end

for i, w in ipairs(WEAPONS) do
	local btn = MenuKit.button(list, "", { bg = C.PANEL, bgT = 0.3, sz = UDim2.new(1, -8, 0, 84), z = 4 })
	btn.LayoutOrder = i
	local st = MenuKit.stroke(btn, C.BONE, 0.85)
	local icon = new("ImageLabel", { Size = UDim2.fromOffset(102, 64), Position = UDim2.fromOffset(8, 10), BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Fit, ZIndex = 5, Parent = btn })
	if not (WeaponThumb and WeaponThumb.apply(icon, w.id, { aspect = 102 / 64, flat = true })) then
		MenuKit.setIcon(icon, w.reg.hudIcon or w.reg.icon)
	end
	text(btn, w.reg.name or w.id, { size = 22, sz = UDim2.fromOffset(300, 30), pos = UDim2.fromOffset(120, 12), z = 5 })
	local note = text(btn, "", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 12, color = C.DIM, sz = UDim2.fromOffset(300, 16), pos = UDim2.fromOffset(120, 50), z = 5 })
	local lvl = text(btn, "", { font = MenuKit.oswald(Enum.FontWeight.Medium), size = 20, sz = UDim2.fromOffset(120, 30),
		pos = UDim2.new(1, -16, 0.5, 0), anchor = Vector2.new(1, 0.5), x = Enum.TextXAlignment.Right, z = 5 })
	btn.MouseEnter:Connect(function() MenuKit.sound(MenuKit.SND.hover, 0.12) end)
	btn.Activated:Connect(function()
		if selected ~= i then MenuKit.sound(MenuKit.SND.click, 0.25) end
		selected = i
		refresh()
	end)
	table.insert(rows, { btn = btn, stroke = st, note = note, lvl = lvl, w = w })
end

local function setPips(r, have, max)
	for i = 1, math.max(#r.pipFrames, max) do
		local p = r.pipFrames[i]
		if i <= max then
			if not p then
				p = frame(r.pips, { Size = UDim2.fromOffset(34, 12), BackgroundColor3 = C.LINE, ZIndex = 5 })
				r.pipFrames[i] = p
			end
			p.Visible = true
			p.BackgroundColor3 = i <= have and C.AMBER or Color3.fromRGB(58, 58, 62)
		elseif p then
			p.Visible = false
		end
	end
end

local function totals(id)
	local lv, have, max = WeaponUpgrades.levelsFor(player, id), 0, 0
	for _, s in ipairs(WeaponUpgrades.STATS) do
		have += lv[s.key]
		max += WeaponUpgrades.maxLevel(id, s.key)
	end
	return have, max
end

local function refresh()
	local yen = tonumber(player:GetAttribute("Yen")) or 0
	local scrap = carried("Scrap")
	walletBig.Text = SYM .. " " .. fmt(yen)
	scrapBig.Text = ("SCRAP CARRIED: %d"):format(scrap)
	for i, r in ipairs(rows) do
		local on = i == selected
		r.btn.BackgroundColor3 = on and Color3.fromRGB(38, 40, 44) or C.PANEL
		r.btn.BackgroundTransparency = on and 0 or 0.3
		r.stroke.Transparency = on and 0.15 or 0.85
		local have, max = totals(r.w.id)
		r.lvl.Text = have >= max and "MAX" or ("%d / %d"):format(have, max)
		r.lvl.TextColor3 = have >= max and C.AMBER or (have > 0 and C.BONE or C.DIM)
		local here = carried(r.w.id) > 0
		r.note.Text = here and "ON YOU" or "NOT CARRIED"
		r.note.TextColor3 = here and STEEL or C.DIM
	end
	local w = rows[selected] and rows[selected].w
	if not w then return end
	local here = carried(w.id) > 0
	if lastDetailWeaponId ~= w.id then
		lastDetailWeaponId = w.id
		if not (WeaponThumb and WeaponThumb.apply(dIcon, w.id, { aspect = 172 / 110, flat = true })) then
			if WeaponThumb then WeaponThumb.clear(dIcon) end
			MenuKit.setIcon(dIcon, w.reg.hudIcon or w.reg.icon)
		end
	end
	dName.Text = w.reg.name or w.id
	dNote.Text = here and "ON THE BENCH" or "NOT CARRIED - BRING IT TO THE BENCH"
	dNote.TextColor3 = here and STEEL or Color3.fromRGB(150, 80, 72)
	dDesc.Text = w.reg.description or ""
	local levels = WeaponUpgrades.levelsFor(player, w.id)
	local now = WeaponUpgrades.stats(w.id, w.reg, levels)
	local hint = nil
	for i, r in ipairs(statRows) do
		local key = r.stat.key
		local have, max = levels[key], WeaponUpgrades.maxLevel(w.id, key)
		local on = i == selStat
		r.row.Visible = max > 0
		r.row.BackgroundColor3 = on and Color3.fromRGB(38, 40, 44) or C.PANEL
		r.row.BackgroundTransparency = on and 0 or 0.3
		r.stroke.Transparency = on and 0.15 or 0.85
		setPips(r, have, max)
		r.lvl.Text = have >= max and "FULLY TUNED" or ("LEVEL %d OF %d"):format(have, max)
		local yenCost, scrapCost = WeaponUpgrades.cost(w.id, key, have + 1)
		if yenCost then
			local nextLv = table.clone(levels)
			nextLv[key] = have + 1
			local after = WeaponUpgrades.stats(w.id, w.reg, nextLv)
			r.val.Text = ('%s<font color="#74767A">  \u{2192}  </font><font color="#E8B860">%s</font>'):format(
				WeaponUpgrades.format(key, now), WeaponUpgrades.format(key, after))
			local okYen, okScrap = yen >= yenCost, scrap >= scrapCost
			r.cost.Text = ('<font color="%s">%s %s</font><font color="#74767A">   +   </font><font color="%s">%d Scrap</font>'):format(
				okYen and "#E8B860" or "#96504A", SYM, fmt(yenCost), okScrap and "#E8E0D2" or "#E24034", scrapCost)
			local can = here and okYen and okScrap
			r.btn.Text = "UPGRADE"
			r.btn.TextColor3 = can and C.BONE or C.DIM
			r.bStroke.Transparency = can and 0.3 or 0.8
			if on and not hint then
				hint = (not here and "The gunsmith can only work on a gun you've brought to the bench.")
					or (not okScrap and "Scrap turns up in the ward. Carry it back here.") or nil
			end
		else
			r.val.Text = WeaponUpgrades.format(key, now)
			r.cost.Text = ""
			r.btn.Text = "MAX"
			r.btn.TextColor3 = C.AMBER
			r.bStroke.Transparency = 0.8
		end
	end
	if os.clock() > statusUntil then
		statusText.Text = hint or ""
		statusText.TextColor3 = C.DIM
	end
end

local function work(statIndex)
	local w = rows[selected] and rows[selected].w
	local r = statRows[statIndex or selStat]
	if busy or not w or not r or not r.row.Visible then return end
	local key = r.stat.key
	local levels = WeaponUpgrades.levelsFor(player, w.id)
	if levels[key] >= WeaponUpgrades.maxLevel(w.id, key) then
		setStatus("There's nothing left to get out of that.", C.DIM)
		return
	end
	busy = true
	local okCall, ok, result = pcall(function() return upgradeRequest:InvokeServer(w.id, key) end)
	busy = false
	if okCall and ok then
		MenuKit.sound(SND_WORK, 0.6)
		local lv = type(result) == "table" and tonumber(result.level) or (levels[key] + 1)
		setStatus(("%s - %s raised to level %d."):format(w.reg.name or w.id, r.stat.name, lv), C.GREEN)
		r.row.BackgroundColor3 = Color3.fromRGB(70, 64, 44)
		tween(r.row, 0.8, { BackgroundColor3 = Color3.fromRGB(38, 40, 44) })
		if _G.PushPickupFeed and type(result) == "table" and (result.scrap or 0) > 0 then
			pcall(_G.PushPickupFeed, "Scrap", result.scrap, { header = "USED AT THE BENCH", color = C.AMBER })
		end
	else
		setStatus(okCall and tostring(result) or "The bench is busy.", C.RED)
		MenuKit.sound(MenuKit.SND.click, 0.3, 0.6)
	end
	refresh()
end

for i, r in ipairs(statRows) do
	r.row.Activated:Connect(function()
		if selStat ~= i then MenuKit.sound(MenuKit.SND.click, 0.25) end
		selStat = i
		refresh()
	end)
	r.btn.Activated:Connect(function()
		selStat = i
		work(i)
	end)
end

---------------------------------------------------------------------------
-- Open / close
---------------------------------------------------------------------------
local benchPart = nil
local function close()
	if not open_ then return end
	open_ = false
	gui.Enabled = false
	MenuKit.blur("GunsmithMenu", false)
	MenuKit.popFocus("GunsmithMenu")
end

local function open(part)
	if open_ or not MenuKit.canOpen() then return end
	benchPart = part
	open_ = true
	MenuKit.pushFocus("GunsmithMenu")
	MenuKit.blur("GunsmithMenu", true)
	gui.Enabled = true
	backdrop.BackgroundTransparency = 1
	tween(backdrop, 0.25, { BackgroundTransparency = 0.15 })
	listPanel.Position = UDim2.fromOffset(120, 170)
	tween(listPanel, 0.3, { Position = UDim2.fromOffset(150, 170) }, Enum.EasingStyle.Quint)
	-- start on the first weapon you're carrying
	for i, r in ipairs(rows) do
		if carried(r.w.id) > 0 then selected = i break end
	end
	setStatus("")
	statusUntil = 0
	lastDetailWeaponId = nil
	refresh()
	MenuKit.sound(MenuKit.SND.click, 0.3)
end
closeBtn.Activated:Connect(close)
_G.OpenGunsmith = open

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt:GetAttribute("Gunsmith") == true then open(prompt.Parent) end
end)

UIS.InputBegan:Connect(function(input)
	if not open_ then return end
	local k = input.KeyCode
	if k == Enum.KeyCode.Backspace or k == Enum.KeyCode.Escape or k == Enum.KeyCode.ButtonB then
		close()
	elseif k == Enum.KeyCode.Up or k == Enum.KeyCode.W or k == Enum.KeyCode.DPadUp then
		selected = (selected - 2) % #rows + 1; MenuKit.sound(MenuKit.SND.hover, 0.15)
	elseif k == Enum.KeyCode.Down or k == Enum.KeyCode.S or k == Enum.KeyCode.DPadDown then
		selected = selected % #rows + 1; MenuKit.sound(MenuKit.SND.hover, 0.15)
	elseif k == Enum.KeyCode.Left or k == Enum.KeyCode.A or k == Enum.KeyCode.DPadLeft then
		selStat = (selStat - 2) % #statRows + 1; MenuKit.sound(MenuKit.SND.hover, 0.15)
	elseif k == Enum.KeyCode.Right or k == Enum.KeyCode.D or k == Enum.KeyCode.DPadRight then
		selStat = selStat % #statRows + 1; MenuKit.sound(MenuKit.SND.hover, 0.15)
	elseif k == Enum.KeyCode.Return or k == Enum.KeyCode.KeypadEnter or k == Enum.KeyCode.ButtonA then
		work()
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
	if benchPart and hrp and (hrp.Position - benchPart.Position).Magnitude > RANGE + 4 then close() end
end)

local died = HG.Remotes:FindFirstChild("PlayerDied")
if died then died.OnClientEvent:Connect(close) end
