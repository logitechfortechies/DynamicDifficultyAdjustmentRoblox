--!nocheck
-- FieldCraft (client, all places) - Dec 22 2026
-- The CRAFTING page of the field menu: the same layout as the bag (FieldItems). What you can make
-- as picture tiles on the left (the ones you have the parts for come first and are lit), the item
-- and what it needs on the right, one red CRAFT button. Crafting is checked and applied by the
-- server (ItemUseServer, CraftItem) and mirrored into _G.INVENTORY.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local K = require(Modules:WaitForChild("MenuKit"))
local ItemRegistry = require(Modules:WaitForChild("ItemRegistry"))
local ItemPayload = require(Modules:WaitForChild("ItemPayload"))
local ItemStage = require(Modules:WaitForChild("ItemStage"))
local craftRemote = HG:WaitForChild("Remotes"):WaitForChild("CraftItem")
local C = K.C
local frame, text, new, tween = K.frame, K.text, K.new, K.tween

local recipes = ItemRegistry.Recipes or {}
local function GRID() return _G.INVENTORY_SLOTS or 15 end

local function have(id)
	local t, inv = 0, _G.INVENTORY or {}
	for i = 1, GRID() do local s = inv[i] if s and s.id == id then t += tonumber(s.quantity) or 1 end end
	return t
end
local function maxTimes(r)
	local m = math.huge
	for _, ing in ipairs(r.ingredients) do m = math.min(m, math.floor(have(ing.id) / ing.quantity)) end
	return m == math.huge and 0 or m
end
local function maxStackOf(id)
	local reg = ItemRegistry.get(id)
	if not reg or not reg.stackable then return 1 end
	return math.max(1, math.floor(tonumber(reg.maxStack) or 10))
end
-- the bag after one craft (parts out, result stacked the way pickups stack), or nil + reason
local function planCraft(r)
	local inv, slots = _G.INVENTORY or {}, {}
	for i = 1, GRID() do
		local s = inv[i]
		slots[i] = s and { id = s.id, q = tonumber(s.quantity) or 1, max = tonumber(s.maxStack) or maxStackOf(s.id) } or false
	end
	for _, ing in ipairs(r.ingredients) do
		local rem = ing.quantity
		for i = GRID(), 1, -1 do
			local s = slots[i]
			if s and s.id == ing.id and rem > 0 then
				local take = math.min(s.q, rem)
				s.q -= take
				rem -= take
				if s.q <= 0 then slots[i] = false end
			end
		end
		if rem > 0 then return nil, "materials" end
	end
	local id, q = r.result.id, r.result.quantity
	local max, reg = maxStackOf(id), ItemRegistry.get(id)
	if reg and reg.stackable then
		for i = 1, GRID() do
			local s = slots[i]
			if q <= 0 then break end
			if s and s.id == id and s.q < s.max then
				local add = math.min(q, s.max - s.q)
				s.q += add
				q -= add
			end
		end
	end
	while q > 0 do
		local free
		for i = 1, GRID() do if not slots[i] then free = i break end end
		if not free then return nil, "room" end
		local add = math.min(q, max)
		slots[free] = { id = id, q = add, max = max, new = true }
		q -= add
	end
	return slots
end
local function applyPlan(slots)
	local inv = _G.INVENTORY
	for i = 1, GRID() do
		local s = slots[i]
		if not s then inv[i] = nil
		elseif s.new or not inv[i] or inv[i].id ~= s.id then
			local item = ItemPayload.build(s.id, s.q)
			if item then item.maxStack = s.max end
			inv[i] = item
		else inv[i].quantity = s.q end
	end
end

local F = {}
function F.build(page)
	local P = { visible = false }
	local selected, amount = 1, 1
	local order = {}

	---------------------------------------------------------------- left: the bench
	local bench = frame(page, { Name = "Bench", Position = UDim2.fromOffset(150, 150), Size = UDim2.fromOffset(940, 806), BackgroundColor3 = C.INK, BackgroundTransparency = 0.35, ZIndex = 2 })
	K.stroke(bench, C.LINE, 0.85)
	local count = text(bench, "", { font = K.oswald(Enum.FontWeight.Medium), size = 22, color = C.SOFT, rich = true, sz = UDim2.fromOffset(800, 30), pos = UDim2.fromOffset(24, 16), z = 3 })
	local scroll = new("ScrollingFrame", { Name = "Tiles", Position = UDim2.fromOffset(20, 60), Size = UDim2.new(1, -28, 1, -72), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 5, ScrollBarImageColor3 = C.LINE, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y, ZIndex = 3, Parent = bench })
	new("UIGridLayout", { CellSize = UDim2.fromOffset(212, 216), CellPadding = UDim2.fromOffset(12, 12), SortOrder = Enum.SortOrder.LayoutOrder, Parent = scroll })
	new("UIPadding", { PaddingTop = UDim.new(0, 3), PaddingLeft = UDim.new(0, 3), PaddingBottom = UDim.new(0, 6), Parent = scroll })
	local COLS = 4
	local tiles = {}

	---------------------------------------------------------------- right: the item
	local side = frame(page, { Name = "Make", Position = UDim2.fromOffset(1130, 150), Size = UDim2.fromOffset(640, 816), BackgroundTransparency = 1, ZIndex = 2 })
	local stage = ItemStage.new(side, 640, 270, 2)
	local name = text(side, "", { font = K.oswald(Enum.FontWeight.Bold), size = 42, sz = UDim2.fromOffset(640, 52), pos = UDim2.fromOffset(0, 282), z = 3 })
	name.TextTruncate = Enum.TextTruncate.AtEnd
	local desc = text(side, "", { size = 19, color = C.SOFT, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(640, 76), pos = UDim2.fromOffset(0, 340), z = 3 })
	desc.TextTruncate = Enum.TextTruncate.AtEnd
	text(side, K.track("YOU NEED"), { font = K.oswald(Enum.FontWeight.Bold), size = 20, color = C.BONE, sz = UDim2.fromOffset(300, 26), pos = UDim2.fromOffset(14, 424), z = 3 })
	frame(side, { Size = UDim2.fromOffset(4, 18), Position = UDim2.fromOffset(0, 428), BackgroundColor3 = C.ACCENT, ZIndex = 3 })
	local needs = {}
	for i = 1, 3 do
		local b = frame(side, { Name = "Need" .. i, Position = UDim2.fromOffset((i - 1) * 217, 460), Size = UDim2.fromOffset(206, 206), BackgroundColor3 = C.PANEL, BackgroundTransparency = 0.1, ZIndex = 3 })
		local st = K.stroke(b, C.LINE, 0.8)
		local ic = new("ImageLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.fromOffset(112, 112), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 4, Parent = b })
		local nm = text(b, "", { size = 16, color = C.SOFT, x = Enum.TextXAlignment.Center, sz = UDim2.new(1, -12, 0, 22), pos = UDim2.fromOffset(6, 120), z = 4 })
		nm.TextTruncate = Enum.TextTruncate.AtEnd
		local n = text(b, "", { font = K.oswald(Enum.FontWeight.Bold), size = 34, rich = true, x = Enum.TextXAlignment.Center, sz = UDim2.new(1, 0, 0, 44), pos = UDim2.fromOffset(0, 148), z = 4 })
		needs[i] = { b = b, stroke = st, icon = ic, name = nm, n = n }
	end
	local amt = frame(side, { Name = "Amount", Position = UDim2.fromOffset(0, 686), Size = UDim2.fromOffset(196, 76), BackgroundColor3 = C.PANEL, BackgroundTransparency = 0.1, ZIndex = 3 })
	K.stroke(amt, C.LINE, 0.75)
	local amtText = text(amt, "\u{00D7} 1", { font = K.oswald(Enum.FontWeight.Bold), size = 30, x = Enum.TextXAlignment.Center, sz = UDim2.fromScale(1, 1), z = 4 })
	local function step(label, x)
		return K.button(amt, label, { font = K.oswald(Enum.FontWeight.Bold), size = 34, color = C.SOFT, bgT = 1, sz = UDim2.fromOffset(58, 76), pos = UDim2.fromOffset(x, 0), z = 5 })
	end
	local minus, plus = step("\u{2212}", 0), step("+", 138)
	local craftB = K.primary(side, "Craft", { key = "Enter", size = 32, sz = UDim2.fromOffset(432, 76), pos = UDim2.fromOffset(208, 686), z = 4 })
	local status = text(side, "", { size = 19, color = C.SOFT, sz = UDim2.fromOffset(640, 28), pos = UDim2.fromOffset(0, 774), z = 3 })
	local statusUntil = 0
	local function say(t, col) status.Text = t status.TextColor3 = col or C.SOFT statusUntil = os.clock() + 3 end

	local refresh -- forward
	local function select(i, quiet)
		if not recipes[i] then return end
		selected, amount = i, 1
		if not quiet then K.sound(K.SND.hover, 0.18) end
		refresh()
	end
	for i, r in ipairs(recipes) do
		local reg = ItemRegistry.get(r.result.id)
		local b = new("TextButton", { Name = "Recipe" .. i, Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundColor3 = C.PANEL, ZIndex = 4, Parent = scroll })
		local st = K.stroke(b, C.LINE, 0.86)
		local ic = new("ImageLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12), Size = UDim2.fromOffset(122, 122), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 5, Parent = b })
		K.setIcon(ic, reg and reg.icon)
		local nm = text(b, reg and reg.name or r.result.id, { font = K.oswald(Enum.FontWeight.Medium), size = 20, x = Enum.TextXAlignment.Center, sz = UDim2.new(1, -12, 0, 26), pos = UDim2.fromOffset(6, 142), z = 5 })
		nm.TextTruncate = Enum.TextTruncate.AtEnd
		-- the parts, as small pictures: two recipes for the same round look different at a glance
		local parts = frame(b, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 172), Size = UDim2.fromOffset(0, 34), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, ZIndex = 5 })
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), VerticalAlignment = Enum.VerticalAlignment.Center, Parent = parts })
		local partIcons = {}
		for _, ing in ipairs(r.ingredients) do
			local ireg = ItemRegistry.get(ing.id)
			local pi = new("ImageLabel", { Size = UDim2.fromOffset(32, 32), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 5, Parent = parts })
			K.setIcon(pi, ireg and ireg.icon)
			table.insert(partIcons, { img = pi, id = ing.id, q = ing.quantity })
		end
		local q = text(b, r.result.quantity > 1 and ("\u{00D7}" .. r.result.quantity) or "", { font = K.oswald(Enum.FontWeight.Bold), size = 22, x = Enum.TextXAlignment.Right, anchor = Vector2.new(1, 0),
			pos = UDim2.new(1, -10, 0, 8), sz = UDim2.fromOffset(70, 28), z = 6 })
		local edge = frame(b, { Name = "Edge", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = C.ACCENT, Visible = false, ZIndex = 7 })
		tiles[i] = { b = b, stroke = st, icon = ic, name = nm, q = q, edge = edge, parts = partIcons }
		b.MouseEnter:Connect(function() if i ~= selected then K.sound(K.SND.hover, 0.12) b.BackgroundColor3 = Color3.fromRGB(26, 26, 28) end end)
		b.MouseLeave:Connect(function() if i ~= selected then b.BackgroundColor3 = C.PANEL end end)
		b.Activated:Connect(function() K.sound(K.SND.click, 0.25) select(i, true) end)
	end
	-- ready ones first, then recipe order; only re-sorted when the page opens so tiles don't jump about
	local function sortTiles()
		order = {}
		for i in ipairs(recipes) do order[i] = i end
		local can = {}
		for i, r in ipairs(recipes) do can[i] = maxTimes(r) > 0 end
		table.sort(order, function(a, b) if can[a] ~= can[b] then return can[a] end return a < b end)
		for p, i in ipairs(order) do tiles[i].b.LayoutOrder = p end
	end

	refresh = function()
		if not P.visible then return end
		local ready = 0
		for i, r in ipairs(recipes) do
			local t = tiles[i]
			local can = maxTimes(r) > 0
			if can then ready += 1 end
			local on = i == selected
			t.b.BackgroundColor3 = on and C.ROW_ON or C.PANEL
			t.b.BackgroundTransparency = on and 0 or 0.25
			t.stroke.Color = on and C.BONE or C.LINE
			t.stroke.Transparency = on and 0.3 or 0.88
			t.edge.Visible = on
			t.icon.ImageTransparency = can and 0 or 0.42
			t.name.TextColor3 = can and C.BONE or C.SOFT
			t.q.TextColor3 = can and C.BONE or C.DIM
			for _, p in ipairs(t.parts) do p.img.ImageTransparency = have(p.id) >= p.q and 0 or 0.55 end
		end
		count.Text = ('YOU CAN MAKE  <font color="%s"><b>%d</b></font><font color="#74767A">  OF %d</font>'):format(ready > 0 and "#E8E0D2" or "#D63A30", ready, #recipes)
		local r = recipes[selected]
		if not r then return end
		local reg = ItemRegistry.get(r.result.id)
		stage.show(r.result.id)
		name.Text = (reg and reg.name or r.result.id) .. (r.result.quantity > 1 and ("  \u{00D7}" .. r.result.quantity) or "")
		desc.Text = reg and reg.description or ""
		local times = maxTimes(r)
		amount = math.clamp(amount, 1, math.max(1, times))
		for i, nd in ipairs(needs) do
			local ing = r.ingredients[i]
			nd.b.Visible = ing ~= nil
			if ing then
				local ireg = ItemRegistry.get(ing.id)
				local h, need = have(ing.id), ing.quantity * amount
				local ok = h >= need
				if nd.b:GetAttribute("For") ~= ing.id then nd.b:SetAttribute("For", ing.id) K.setIcon(nd.icon, ireg and ireg.icon) end
				nd.icon.ImageTransparency = ok and 0 or 0.45
				nd.name.Text = ireg and ireg.name or ing.id
				nd.n.Text = ('<font color="%s">%d</font><font color="#74767A"> / %d</font>'):format(ok and "#E8E0D2" or "#D63A30", h, need)
				nd.stroke.Color = ok and C.LINE or C.RED
				nd.stroke.Transparency = ok and 0.8 or 0.35
			end
		end
		amtText.Text = "\u{00D7} " .. amount
		local plan, why = nil, "materials"
		if times > 0 then plan, why = planCraft(r) end
		K.setLabel(craftB, plan and "Craft" or (why == "room" and "Bag is full" or "Missing parts"))
		K.setEnabled(craftB, plan ~= nil)
		if os.clock() > statusUntil then
			local h = have(r.result.id)
			status.TextColor3 = C.DIM
			status.Text = h > 0 and ("You carry %d."):format(h) or ""
		end
	end

	function P.craft()
		local r = recipes[selected]
		if not r then return end
		local made, why = 0, nil
		for _ = 1, math.max(1, amount) do
			local plan, reason = planCraft(r)
			if not plan then why = reason break end
			applyPlan(plan)
			made += 1
		end
		-- one request for the whole batch: the server rate-limits crafts and re-checks it
		if made > 0 then
			craftRemote:FireServer(selected, made)
			K.sound(K.SND.craft, 0.45)
			if _G.RefreshInventoryUI then pcall(_G.RefreshInventoryUI) end
			local n = r.result.quantity * made
			if _G.PushPickupFeed then pcall(_G.PushPickupFeed, r.result.id, n, { crafted = true }) end
			local reg = ItemRegistry.get(r.result.id)
			say(("Made %s%s."):format(reg and reg.name or r.result.id, n > 1 and (" \u{00D7}" .. n) or ""), C.GREEN)
			stage.frame.BackgroundColor3 = Color3.fromRGB(70, 64, 52)
			tween(stage.frame, 0.7, { BackgroundColor3 = C.INK })
		else
			K.sound(K.SND.click, 0.25, 0.7)
			say(why == "room" and "Make room in your bag first." or "You are short of the parts marked red.", C.RED)
		end
		amount = 1
		refresh()
	end
	local function setAmount(d) amount = math.max(1, amount + d) K.sound(K.SND.hover, 0.15) refresh() end
	craftB.Activated:Connect(P.craft)
	minus.Activated:Connect(function() setAmount(-1) end)
	plus.Activated:Connect(function() setAmount(1) end)

	-- the recipe that uses this item (the bag's "Craft with this"): one you can make now, if any
	function P.selectFor(id)
		sortTiles()
		for _, i in ipairs(order) do
			for _, ing in ipairs(recipes[i].ingredients) do if ing.id == id then selected, amount = i, 1 return end end
		end
	end
	local function move(d)
		local p = table.find(order, selected) or 1
		local n = p + d
		if n < 1 or n > #order then return end
		select(order[n])
		local t = tiles[order[n]].b
		local top, bottom = t.AbsolutePosition.Y, t.AbsolutePosition.Y + t.AbsoluteSize.Y
		local vt, vb = scroll.AbsolutePosition.Y, scroll.AbsolutePosition.Y + scroll.AbsoluteWindowSize.Y
		if top < vt then scroll.CanvasPosition -= Vector2.new(0, vt - top + 6) elseif bottom > vb then scroll.CanvasPosition += Vector2.new(0, bottom - vb + 6) end
	end
	function P.key(k)
		if k == Enum.KeyCode.D or k == Enum.KeyCode.Right or k == Enum.KeyCode.DPadRight then move(1)
		elseif k == Enum.KeyCode.A or k == Enum.KeyCode.Left or k == Enum.KeyCode.DPadLeft then move(-1)
		elseif k == Enum.KeyCode.S or k == Enum.KeyCode.Down or k == Enum.KeyCode.DPadDown then move(COLS)
		elseif k == Enum.KeyCode.W or k == Enum.KeyCode.Up or k == Enum.KeyCode.DPadUp then move(-COLS)
		elseif k == Enum.KeyCode.Return or k == Enum.KeyCode.KeypadEnter or k == Enum.KeyCode.ButtonA then P.craft()
		elseif k == Enum.KeyCode.Equals or k == Enum.KeyCode.KeypadPlus or k == Enum.KeyCode.ButtonR2 then setAmount(1)
		elseif k == Enum.KeyCode.Minus or k == Enum.KeyCode.KeypadMinus or k == Enum.KeyCode.ButtonL2 then setAmount(-1)
		else return false end
		return true
	end
	function P.hints() return { { "WASD", "Choose" }, { "+", "More" }, { "-", "Less" } } end
	function P.setVisible(on)
		P.visible = on
		page.Visible = on
		if not on then return end
		sortTiles()
		if maxTimes(recipes[selected] or { ingredients = {} }) == 0 and not P.keep then selected = order[1] or 1 end
		P.keep = nil
		amount = 1
		status.Text = ""
		refresh()
	end
	local acc, hash = 0, ""
	function P.step(dt)
		stage.step(dt)
		acc += dt
		if acc < 0.25 then return end
		acc = 0
		local parts, inv = {}, _G.INVENTORY or {}
		for i = 1, GRID() do local s = inv[i] parts[i] = s and (s.id .. "=" .. tostring(s.quantity)) or "-" end
		parts[#parts + 1] = tostring(os.clock() > statusUntil)
		local h = table.concat(parts, ",")
		if h ~= hash then hash = h refresh() end
	end
	return P
end

return F
