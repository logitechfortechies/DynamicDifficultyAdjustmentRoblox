--!nocheck
-- FieldItems (client, all places) - Dec 22 2026
-- The ITEMS page of the field menu (Tab), laid out like Resident Evil's attache case: the case on
-- the left, the one thing you picked up large on the right, one red button for what it does.
-- Replaces the old side panel (StarterGui.InventoryLogic / InventoryGui) and keeps every _G hook
-- the weapon, pickup and stash scripts use.
--   click = pick   drag = move   drag out of the case = throw away   1-8 = put a gun on that key
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RS = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local K = require(Modules:WaitForChild("MenuKit"))
local KeyCapUI = require(Modules:WaitForChild("KeyCapUI"))
local ItemRegistry = require(Modules:WaitForChild("ItemRegistry"))
local WardInfo = require(Modules:WaitForChild("WardInfo"))
local okWT, WeaponThumb = pcall(require, Modules:WaitForChild("WeaponThumb", 5))
if not okWT then WeaponThumb = nil end
local okSell, SellPrices = pcall(require, Modules:WaitForChild("SellPrices", 5))
local ItemStage = require(Modules:WaitForChild("ItemStage"))
local IS_LOBBY = require(Modules:WaitForChild("PlaceConfig")).isLobby()
local C = K.C
local frame, text, new, tween = K.frame, K.text, K.new, K.tween
local SYM = WardInfo.Currency.symbol
local fmt = WardInfo.formatYen

local F = {}

_G.INVENTORY = _G.INVENTORY or {}
_G.WEAPON_HOTKEYS = _G.WEAPON_HOTKEYS or {}
_G.SelectedInventorySlot = _G.SelectedInventorySlot or 1
_G.INVENTORY_SLOTS = tonumber(player:GetAttribute("InventorySlots")) or _G.INVENTORY_SLOTS or 15

local FELT, CELL, CELL_ON = Color3.fromRGB(17, 16, 15), Color3.fromRGB(24, 23, 22), Color3.fromRGB(46, 42, 38)
local LEATHER, LEATHER_EDGE = Color3.fromRGB(31, 25, 21), Color3.fromRGB(92, 76, 58)

local NUM = { [Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3, [Enum.KeyCode.Four] = 4,
	[Enum.KeyCode.Five] = 5, [Enum.KeyCode.Six] = 6, [Enum.KeyCode.Seven] = 7, [Enum.KeyCode.Eight] = 8 }

local function INV() return _G.INVENTORY end
local function count() return _G.INVENTORY_SLOTS or 15 end

local function kindOf(id, reg)
	if reg.isWeapon then return "FIREARM" end
	if reg.isMelee then return "MELEE WEAPON" end
	if reg.isExplosive then return "EXPLOSIVE" end
	if reg.canHeal then return "RECOVERY" end
	if reg.keyItem then return "KEY ITEM" end
	if tostring(id):sub(1, 4) == "Ammo" then return "AMMUNITION" end
	return "MATERIAL"
end
local usedIn = {}
for _, r in ipairs(ItemRegistry.Recipes or {}) do for _, ing in ipairs(r.ingredients) do usedIn[ing.id] = true end end

---------------------------------------------------------------------------
-- hotkeys: _G.WEAPON_HOTKEYS[key] = slot is the only record; badges are drawn from it
---------------------------------------------------------------------------
local function keyOf(slot)
	for k, s in pairs(_G.WEAPON_HOTKEYS) do if s == slot then return k end end
	return nil
end
local refresh -- forward
local function assign(numKey, slot)
	for k, s in pairs(_G.WEAPON_HOTKEYS) do if s == slot then _G.WEAPON_HOTKEYS[k] = nil end end
	_G.WEAPON_HOTKEYS[numKey] = slot
	if refresh then refresh() end
end
_G.AssignWeaponHotkey = assign
_G.ResetWeaponHotkeys = function()
	for k in pairs(_G.WEAPON_HOTKEYS) do _G.WEAPON_HOTKEYS[k] = nil end
	if refresh then refresh() end
end

-- api: { close = fn, craft = fn } ; returns the page's controller
function F.build(page, gui, api)
	local P = { visible = false }
	local selected = 1
	local cells = {}
	local cols, cell = 5, 160
	local GAP = 10

	-- the case
	local caseInfo
	local case = frame(page, { Name = "Case", Position = UDim2.fromOffset(150, 168), Size = UDim2.fromOffset(940, 760), BackgroundColor3 = LEATHER, ZIndex = 2 })
	new("UIGradient", { Parent = case, Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(170, 164, 158)) })
	K.stroke(case, LEATHER_EDGE, 0.35, 2)
	-- handle and brass corners
	local handle = frame(case, { Name = "Handle", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(190, 14), BackgroundColor3 = LEATHER, ZIndex = 2 })
	K.stroke(handle, LEATHER_EDGE, 0.45, 2)
	for _, c in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
		local plate = frame(case, { Name = "Corner", AnchorPoint = Vector2.new(c[1], c[2]), Position = UDim2.new(c[1], c[1] == 0 and -3 or 3, c[2], c[2] == 0 and -3 or 3),
			Size = UDim2.fromOffset(30, 30), BackgroundColor3 = Color3.fromRGB(118, 98, 66), ZIndex = 3 })
		new("UIGradient", { Parent = plate, Rotation = 45, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(120, 116, 110)) })
		frame(plate, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(8, 8), BackgroundColor3 = Color3.fromRGB(64, 52, 36), ZIndex = 4 })
	end
	local felt = frame(case, { Name = "Felt", Position = UDim2.fromOffset(28, 28), Size = UDim2.new(1, -56, 1, -56), BackgroundColor3 = FELT, ZIndex = 3 })
	K.stroke(felt, Color3.new(0, 0, 0), 0.2, 2)
	local grid = frame(felt, { Name = "Grid", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, ZIndex = 4 })

	caseInfo = text(page, "", { font = K.oswald(Enum.FontWeight.Medium), size = 22, color = C.SOFT, rich = true, sz = UDim2.fromOffset(940, 28), pos = UDim2.fromOffset(150, 938), z = 4 })

	-- the thing in your hand
	local side = frame(page, { Name = "Item", Position = UDim2.fromOffset(1130, 150), Size = UDim2.fromOffset(640, 816), BackgroundTransparency = 1, ZIndex = 2 })
	local stage = ItemStage.new(side, 640, 340, 2)
	local tag = text(side, "", { font = K.oswald(Enum.FontWeight.Medium), size = 18, color = C.DIM, sz = UDim2.fromOffset(400, 24), pos = UDim2.fromOffset(0, 356), z = 3 })
	local worth = text(side, "", { font = K.oswald(Enum.FontWeight.Medium), size = 22, color = C.AMBER, sz = UDim2.fromOffset(240, 26), pos = UDim2.fromOffset(640, 355),
		anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 3 })
	local name = text(side, "", { font = K.oswald(Enum.FontWeight.Bold), size = 42, sz = UDim2.fromOffset(640, 52), pos = UDim2.fromOffset(0, 380), z = 3 })
	name.TextTruncate = Enum.TextTruncate.AtEnd
	local desc = text(side, "", { size = 20, color = C.SOFT, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(640, 112), pos = UDim2.fromOffset(0, 442), z = 3 })
	desc.LineHeight = 1.12
	local stats = text(side, "", { font = K.oswald(Enum.FontWeight.Medium), size = 22, color = C.BONE, rich = true, sz = UDim2.fromOffset(640, 30), pos = UDim2.fromOffset(0, 562), z = 3 })
	local empty = text(page, "Your bag is empty.\nSearch crates, cabinets and bodies.", { font = K.typewriter(), size = 24, color = C.DIM, wrap = true, x = Enum.TextXAlignment.Center,
		sz = UDim2.fromOffset(560, 90), pos = UDim2.fromOffset(1450, 560), anchor = Vector2.new(0.5, 0.5), z = 3 })

	local main = K.primary(side, "Use", { name = "Main", key = "Enter", sz = UDim2.fromOffset(640, 76), pos = UDim2.fromOffset(0, 624), z = 4 })
	local second = {}
	for i, d in ipairs({ { "Examine", "F" }, { "Store", "G" }, { "Throw away", "X" } }) do
		second[i] = K.primary(side, d[1], { name = d[1], plain = true, key = d[2], size = 20, sz = UDim2.fromOffset(206, 58), pos = UDim2.fromOffset((i - 1) * 217, 714), z = 4 })
		local l = second[i].Label
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.Position = UDim2.fromOffset(16, 0)
	end
	local examineB, storeB, dropB = second[1], second[2], second[3]
	local status = text(side, "", { size = 18, color = C.SOFT, sz = UDim2.fromOffset(640, 26), pos = UDim2.fromOffset(0, 784), z = 3 })
	local statusUntil, armDrop, armUntil = 0, nil, 0
	local function say(t, col)
		status.Text = t
		status.TextColor3 = col or C.SOFT
		statusUntil = os.clock() + 3
	end

	---------------------------------------------------------------- grid
	local dragIcon = new("ImageLabel", { Name = "FieldItemsDrag", Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 60, Parent = gui })
	local function visual(img, item)
		if WeaponThumb and WeaponThumb.apply(img, item, { aspect = 1 }) then return end
		if WeaponThumb then WeaponThumb.clear(img) end
		K.setIcon(img, item.icon)
	end
	local drag = nil
	local function select(i, quiet)
		selected = math.clamp(i, 1, count())
		_G.SelectedInventorySlot = selected
		armDrop = nil
		if not quiet then K.sound(K.SND.hover, 0.18) end
		refresh()
	end
	local function buildGrid()
		for _, c in ipairs(grid:GetChildren()) do c:Destroy() end
		table.clear(cells)
		local n = count()
		cols = n > 15 and 6 or 5
		local rowsN = math.ceil(n / cols)
		cell = math.min(math.floor((884 - 24 - GAP * (cols - 1)) / cols), math.floor((704 - 24 - GAP * (rowsN - 1)) / rowsN))
		grid.Size = UDim2.fromOffset(cols * cell + (cols - 1) * GAP, rowsN * cell + (rowsN - 1) * GAP)
		-- the case closes round what it holds
		local ch = rowsN * cell + (rowsN - 1) * GAP + 24 + 56
		case.Size = UDim2.fromOffset(940, ch)
		caseInfo.Position = UDim2.fromOffset(150, 168 + ch + 12)
		for i = 1, n do
			local cx, cy = (i - 1) % cols, (i - 1) // cols
			local b = new("TextButton", { Name = "Slot" .. i, Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundColor3 = CELL, ZIndex = 5,
				Size = UDim2.fromOffset(cell, cell), Position = UDim2.fromOffset(cx * (cell + GAP), cy * (cell + GAP)), Parent = grid })
			local st = K.stroke(b, C.LINE, 0.86)
			local icon = new("ImageLabel", { Name = "Icon", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.82, 0.82),
				BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 6, Parent = b })
			local qty = text(b, "", { font = K.oswald(Enum.FontWeight.Bold), size = 24, anchor = Vector2.new(1, 1), pos = UDim2.new(1, -10, 1, -4), sz = UDim2.fromOffset(80, 28), x = Enum.TextXAlignment.Right, z = 8 })
			qty.TextStrokeTransparency = 0.4
			local hand = text(b, "IN HAND", { font = K.oswald(Enum.FontWeight.Bold), size = 14, color = C.BONE, sz = UDim2.fromOffset(66, 20), pos = UDim2.new(0, 0, 1, -20), x = Enum.TextXAlignment.Center, z = 8 })
			hand.BackgroundColor3 = C.ACCENT_DEEP
			hand.BackgroundTransparency = 0
			hand.Visible = false
			local cap = KeyCapUI.make(b, "1", 26)
			cap.AnchorPoint = Vector2.new(1, 0)
			cap.Position = UDim2.new(1, -7, 0, 7)
			cap.ZIndex = 8
			for _, d in ipairs(cap:GetDescendants()) do if d:IsA("GuiObject") then d.ZIndex = 9 end end
			local edge = frame(b, { Name = "Edge", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = C.ACCENT, Visible = false, ZIndex = 9 })
			local e = { b = b, stroke = st, icon = icon, qty = qty, hand = hand, cap = cap, edge = edge, sig = nil }
			cells[i] = e
			b.MouseEnter:Connect(function()
				P.hover = i
				if i ~= selected and INV()[i] then K.sound(K.SND.hover, 0.12) b.BackgroundColor3 = Color3.fromRGB(34, 32, 30) end
			end)
			b.MouseLeave:Connect(function()
				if P.hover == i then P.hover = nil end
				if i ~= selected then b.BackgroundColor3 = CELL end
			end)
			b.InputBegan:Connect(function(inp)
				if inp.UserInputType ~= Enum.UserInputType.MouseButton1 and inp.UserInputType ~= Enum.UserInputType.Touch then return end
				local again = selected == i and P.lastClick and os.clock() - P.lastClick < 0.35
				P.lastClick = os.clock()
				select(i)
				if again then P.primary() return end
				if INV()[i] then drag = { from = i, start = UIS:GetMouseLocation(), on = false } end
			end)
		end
	end

	local function worthOf(id)
		if not (okSell and SellPrices and SellPrices.unit) then return 0 end
		local ok, u = pcall(SellPrices.unit, id)
		return ok and tonumber(u) or 0
	end

	refresh = function()
		if #cells ~= count() then buildGrid() end
		if not P.visible then return end
		local used, value = 0, 0
		for i, e in ipairs(cells) do
			local it = INV()[i]
			local sig = it and (tostring(it.id) .. "|" .. tostring(player:GetAttribute("WeaponSkin_" .. tostring(it.weaponId or it.id)))) or ""
			if sig ~= e.sig then
				e.sig = sig
				if it then
					e.icon.Visible = true
					visual(e.icon, it)
				else
					if WeaponThumb then WeaponThumb.clear(e.icon) end
					e.icon.Image = ""
					e.icon.Visible = false
				end
			end
			if it then
				used += 1
				value += worthOf(it.id) * (tonumber(it.quantity) or 1)
			end
			e.qty.Text = it and (tonumber(it.quantity) or 1) > 1 and tostring(it.quantity) or ""
			local k = it and it.isWeapon and keyOf(i) or nil
			e.cap.Visible = k ~= nil
			if k then KeyCapUI.relabel(e.cap, tostring(k)) end
			e.hand.Visible = it ~= nil and it.isWeapon == true and _G.EQUIPPED_WEAPON_SLOT == i
			local on = i == selected
			e.b.BackgroundColor3 = on and CELL_ON or (P.hover == i and it and Color3.fromRGB(34, 32, 30) or CELL)
			e.stroke.Color = on and C.BONE or C.LINE
			e.stroke.Transparency = on and 0.25 or 0.86
			e.edge.Visible = on
		end
		caseInfo.Text = ('%d / %d SPACES'):format(used, #cells) .. (value > 0 and ('<font color="#74767A">     \u{00B7}     </font>WORTH <font color="#CEAE74">%s%s</font>'):format(SYM, fmt(value))
			.. (IS_LOBBY and "" or '<font color="#74767A">     lost if you die</font>') or "")

		local it = INV()[selected]
		local reg = it and (ItemRegistry.get(it.id) or it)
		empty.Visible = used == 0
		side.Visible = used > 0
		stage.show(it and it.id)
		main.Visible = it ~= nil
		examineB.Visible, dropB.Visible = it ~= nil, it ~= nil
		storeB.Visible = it ~= nil and IS_LOBBY
		dropB.Position = UDim2.fromOffset(IS_LOBBY and 434 or 217, 714)
		if not it then
			tag.Text, name.Text, desc.Text, worth.Text, stats.Text = "EMPTY", "", "", "", ""
			return
		end
		tag.Text = kindOf(it.id, reg) .. (reg.admin and "     ADMIN" or "")
		tag.TextColor3 = reg.admin and C.RED or C.DIM
		name.Text = reg.name or it.name or it.id
		desc.Text = reg.description or ""
		local w = worthOf(it.id)
		worth.Text = w > 0 and (SYM .. fmt(w * (tonumber(it.quantity) or 1))) or ""
		local bits = {}
		if it.isWeapon then
			if tonumber(it.currentAmmo) then table.insert(bits, ("LOADED  <b>%d</b>"):format(it.currentAmmo)) end
			local k = keyOf(selected)
			table.insert(bits, k and ("KEY  <b>%d</b>"):format(k) or '<font color="#74767A">press 1-8 to give it a key</font>')
		elseif reg.canHeal and tonumber(reg.healQuantity) then
			table.insert(bits, ("HEALS  <b>%d</b>"):format(reg.healQuantity))
		elseif reg.isMelee and tonumber(reg.durability) then
			table.insert(bits, ("DURABILITY  <b>%d</b>"):format(tonumber(it.durabilityLeft) or reg.durability))
		end
		stats.Text = table.concat(bits, '<font color="#74767A">     \u{00B7}     </font>')
		-- one red button: what this item is for
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if it.isWeapon then
			P.act = "equip"
			K.setLabel(main, _G.EQUIPPED_WEAPON_SLOT == selected and "Put away" or "Equip")
			K.setEnabled(main, _G.EquipWeaponSlot ~= nil)
		elseif it.canHeal then
			P.act = "use"
			local hurt = hum ~= nil and hum.Health < hum.MaxHealth - 0.5
			K.setLabel(main, hurt and "Use" or "Health is full")
			K.setEnabled(main, hurt)
		elseif usedIn[it.id] then
			P.act = "craft"
			K.setLabel(main, "Craft with this")
			K.setEnabled(main, true)
		else
			P.act = nil
			main.Visible = false
		end
		local armed = armDrop == selected and os.clock() < armUntil
		K.setLabel(dropB, armed and "Sure?" or "Discard")
		dropB.BackgroundColor3 = armed and C.ACCENT_DEEP or C.BTN
		dropB.BackgroundTransparency = armed and 0 or 0.35
	end

	---------------------------------------------------------------- actions
	function P.primary()
		local it = INV()[selected]
		if not it or not main.Visible or main:GetAttribute("Off") then return end
		if P.act == "equip" then
			-- back in the game with it in your hands
			local slot = selected
			K.sound(K.SND.click, 0.35)
			api.close()
			task.delay(0.08, function() if _G.EquipWeaponSlot then pcall(_G.EquipWeaponSlot, slot) end end)
		elseif P.act == "use" then
			local ok, used = pcall(function() return _G.UseSelectedItem and _G.UseSelectedItem(selected) end)
			if ok and used then
				K.sound(K.SND.click, 0.35)
				say(("Used %s."):format(it.name or it.id), C.GREEN)
			end
			refresh()
		elseif P.act == "craft" then
			api.craft(it.id)
		end
	end
	function P.examine()
		local it = INV()[selected]
		if it and _G.InspectItem then K.sound(K.SND.click, 0.3) _G.InspectItem(it.id) end
	end
	function P.store()
		local it = INV()[selected]
		local r = HG.Remotes:FindFirstChild("StashRequest")
		if not it or not IS_LOBBY or not r then return end
		if _G.EQUIPPED_WEAPON_SLOT == selected and _G.UnequipWeapon then pcall(_G.UnequipWeapon) end
		K.sound(K.SND.click, 0.35)
		r:FireServer({ action = "deposit", slot = selected })
		say(("%s is in your stash."):format(it.name or it.id), C.GREEN)
	end
	function P.discard()
		local it = INV()[selected]
		if not it then return end
		if not (armDrop == selected and os.clock() < armUntil) then
			armDrop, armUntil = selected, os.clock() + 2.5
			K.sound(K.SND.click, 0.3)
			say("Press again to throw it away for good.", C.RED)
			refresh()
			return
		end
		armDrop = nil
		if _G.EQUIPPED_WEAPON_SLOT == selected and _G.UnequipWeapon then pcall(_G.UnequipWeapon) end
		INV()[selected] = nil
		for k, s in pairs(_G.WEAPON_HOTKEYS) do if s == selected then _G.WEAPON_HOTKEYS[k] = nil end end
		K.sound(K.SND.click, 0.35, 0.8)
		say(("%s thrown away."):format(it.name or it.id))
		refresh()
	end
	main.Activated:Connect(P.primary)
	examineB.Activated:Connect(P.examine)
	storeB.Activated:Connect(P.store)
	dropB.Activated:Connect(P.discard)

	local function slotAt(m)
		for i, e in ipairs(cells) do
			local a, s = e.b.AbsolutePosition, e.b.AbsoluteSize
			-- AbsolutePosition leaves out the top bar inset; the mouse position has it
			local y = m.Y - game:GetService("GuiService"):GetGuiInset().Y
			if gui.IgnoreGuiInset then y = m.Y end
			if m.X >= a.X and m.X <= a.X + s.X and y >= a.Y and y <= a.Y + s.Y then return i end
		end
		return nil
	end
	UIS.InputChanged:Connect(function(inp)
		if not drag or not P.visible then return end
		if inp.UserInputType ~= Enum.UserInputType.MouseMovement and inp.UserInputType ~= Enum.UserInputType.Touch then return end
		local m = UIS:GetMouseLocation()
		if not drag.on and (m - drag.start).Magnitude > 10 then
			drag.on = true
			local it = INV()[drag.from]
			if it then visual(dragIcon, it) end
			dragIcon.Size = UDim2.fromOffset(cells[drag.from].b.AbsoluteSize.X * 0.9, cells[drag.from].b.AbsoluteSize.Y * 0.9)
			dragIcon.Visible = true
			cells[drag.from].icon.ImageTransparency = 0.6
		end
		if drag.on then dragIcon.Position = UDim2.fromOffset(m.X, m.Y) end
	end)
	UIS.InputEnded:Connect(function(inp)
		if not drag then return end
		if inp.UserInputType ~= Enum.UserInputType.MouseButton1 and inp.UserInputType ~= Enum.UserInputType.Touch then return end
		local d = drag
		drag = nil
		dragIcon.Visible = false
		if cells[d.from] then cells[d.from].icon.ImageTransparency = 0 end
		if not d.on or not P.visible then return end
		local m = UIS:GetMouseLocation()
		local to = slotAt(m)
		if to and to ~= d.from then
			local inv = INV()
			inv[d.from], inv[to] = inv[to], inv[d.from]
			for k, s in pairs(_G.WEAPON_HOTKEYS) do
				if s == d.from then _G.WEAPON_HOTKEYS[k] = to elseif s == to then _G.WEAPON_HOTKEYS[k] = d.from end
			end
			if _G.RemapEquippedSlot then pcall(_G.RemapEquippedSlot, d.from, to) end
			K.sound(K.SND.click, 0.3)
			select(to, true)
		elseif not to then
			local a, s = case.AbsolutePosition, case.AbsoluteSize
			if m.X < a.X or m.X > a.X + s.X or m.Y < a.Y or m.Y > a.Y + s.Y then P.discard() end
		end
	end)

	---------------------------------------------------------------- keys (the field menu passes them on)
	function P.key(k)
		if k == Enum.KeyCode.Right or k == Enum.KeyCode.D or k == Enum.KeyCode.DPadRight then select(selected % count() + 1)
		elseif k == Enum.KeyCode.Left or k == Enum.KeyCode.A or k == Enum.KeyCode.DPadLeft then select((selected - 2) % count() + 1)
		elseif k == Enum.KeyCode.Down or k == Enum.KeyCode.S or k == Enum.KeyCode.DPadDown then select(selected + cols <= count() and selected + cols or (selected - 1) % cols + 1)
		elseif k == Enum.KeyCode.Up or k == Enum.KeyCode.W or k == Enum.KeyCode.DPadUp then
			local t = selected - cols
			if t < 1 then t = selected while t + cols <= count() do t += cols end end
			select(t)
		elseif k == Enum.KeyCode.Return or k == Enum.KeyCode.KeypadEnter or k == Enum.KeyCode.ButtonA then P.primary()
		elseif k == Enum.KeyCode.F or k == Enum.KeyCode.ButtonY then P.examine()
		elseif k == Enum.KeyCode.G and IS_LOBBY then P.store()
		elseif k == Enum.KeyCode.X or k == Enum.KeyCode.ButtonX then P.discard()
		elseif NUM[k] then
			local slot = (P.hover and INV()[P.hover]) and P.hover or selected
			local it = INV()[slot]
			if it and it.isWeapon == true then
				assign(NUM[k], slot)
				K.sound(K.SND.click, 0.3)
				say(("%s is on key %d."):format(it.name or it.id, NUM[k]), C.GREEN)
			end
		else return false end
		return true
	end
	function P.hints()
		return { { "WASD", "Choose" }, { "1-8", "Set gun key" }, { "Drag", "Move" } }
	end
	function P.setVisible(on)
		P.visible = on
		page.Visible = on
		if not on then drag = nil dragIcon.Visible = false return end
		-- land on something: the gun in hand, or the first thing you own
		if not INV()[selected] then
			selected = 1
			for i = 1, count() do if INV()[i] then selected = i break end end
		end
		_G.SelectedInventorySlot = selected
		armDrop = nil
		status.Text = ""
		refresh()
	end
	local acc, hash = 0, ""
	function P.step(dt)
		stage.step(dt)
		if status.Text ~= "" and os.clock() > statusUntil then status.Text = "" end
		acc += dt
		if acc < 0.2 then return end
		acc = 0
		local parts = { tostring(_G.EQUIPPED_WEAPON_SLOT), tostring(armDrop ~= nil and os.clock() < armUntil) }
		for i = 1, count() do local s = INV()[i] parts[#parts + 1] = s and (s.id .. s.quantity .. tostring(s.currentAmmo)) or "-" end
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		parts[#parts + 1] = hum and tostring(math.floor(hum.Health)) or ""
		local h = table.concat(parts, ",")
		if h ~= hash then hash = h refresh() end
	end

	player:GetAttributeChangedSignal("InventorySlots"):Connect(function()
		_G.INVENTORY_SLOTS = tonumber(player:GetAttribute("InventorySlots")) or _G.INVENTORY_SLOTS
		refresh()
	end)
	_G.RefreshInventoryUI = function() refresh() end
	_G.RefreshCraftUI = _G.RefreshCraftUI or function() end
	buildGrid()
	return P
end

return F
