-- SpellLoadoutUI (ModuleScript, HorrorGame.Modules, client): the Armory's SPELL LOADOUT page (Dec 22 2026).
-- Pick a spell on the left, read it in the middle, put it on a key on the right - from the Operations Hub, anywhere in
-- the Sanctuary, no trip to the Purify Shrine. (Unsealing and levelling stay at the shrine; ??? / Mythic / Covert
-- spells come out of the Onmyo Grimoire Case.) Mounted by ArmoryUI:
--   local page = SpellLoadoutUI.mount(viewFrame, { say = fn(msg, color), openCases = fn(), onChanged = fn() })
--   page.refresh()   page.setVisible(on)
-- Server: Remotes.SpellEquip(id, slot) (WardSecretsService); state: player attributes SpellLoadout + SpellLv_<id>.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local HG = RS:WaitForChild("HorrorGame")
local Mods = HG:WaitForChild("Modules")
local Remotes = HG:WaitForChild("Remotes")
local MenuKit = require(Mods:WaitForChild("MenuKit"))
local S = require(Mods:WaitForChild("SpellData"))
local SpellViewport = require(Mods:WaitForChild("SpellDemoViewport"))
local okK, Keybinds = pcall(function() return require(Mods:WaitForChild("Keybinds", 5)) end)

local C = MenuKit.C
local RED = Color3.fromRGB(192, 44, 40)
local GOLD = Color3.fromRGB(206, 174, 116)
local DARK = Color3.fromRGB(10, 12, 17)
local frame, text, new, stroke = MenuKit.frame, MenuKit.text, MenuKit.new, MenuKit.stroke
local OSW, GOT = MenuKit.oswald, MenuKit.gotham
local CENTER = Enum.TextXAlignment.Center

local function track(s)
	local out = {}
	for _, cp in utf8.codes(s) do table.insert(out, utf8.char(cp)) end
	return table.concat(out, "\u{2009}")
end
local function keyLabel(i)
	if okK and Keybinds and Keybinds.label then
		local ok, l = pcall(Keybinds.label, "Spell" .. i)
		if ok and l then return tostring(l) end
	end
	return S.SLOT_LABELS[i]
end
local function hex(c) return "#" .. c:ToHex() end

local ELEMENT = {
	FIRE = Color3.fromRGB(255, 132, 66), WOOD = Color3.fromRGB(138, 196, 104), EARTH = Color3.fromRGB(212, 178, 124),
	WATER = Color3.fromRGB(110, 186, 224), METAL = Color3.fromRGB(206, 214, 226), FORBIDDEN = Color3.fromRGB(214, 74, 104),
}

local M = {}

function M.mount(view, ctx)
	ctx = ctx or {}
	local say = ctx.say or function() end
	local openCases = ctx.openCases or function() end
	local onChanged = ctx.onChanged or function() end
	local remote = Remotes:WaitForChild("SpellEquip", 15)
	local sel, filter, visible, busy = nil, "ALL", false, false

	local function panel(pos, sz)
		local p = frame(view, { Position = pos, Size = sz, BackgroundColor3 = C.INK, BackgroundTransparency = 0.16, ZIndex = 2 })
		stroke(p, C.LINE, 0.72)
		return p
	end
	local function hover(b, st, rest)
		b.MouseEnter:Connect(function() MenuKit.sound(MenuKit.SND.hover, 0.12) st.Transparency = 0.15 end)
		b.MouseLeave:Connect(function() st.Transparency = rest() end)
	end

	------------------------------------------------------------------ left: the grimoire
	local left = panel(UDim2.fromOffset(0, 0), UDim2.fromOffset(560, 694))
	frame(left, { Size = UDim2.fromOffset(40, 2), BackgroundColor3 = RED, ZIndex = 3 })
	text(left, track("GRIMOIRE"), { font = OSW(), size = 20, sz = UDim2.fromOffset(300, 26), pos = UDim2.fromOffset(20, 14), z = 3 })
	local countL = text(left, "", { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.DIM, x = Enum.TextXAlignment.Right, sz = UDim2.fromOffset(240, 26), pos = UDim2.fromOffset(300, 14), z = 3 })
	local chips = {}
	do
		local x = 16
		for _, el in ipairs(S.ELEMENTS) do
			local w = el == "ALL" and 50 or (el == "FORBIDDEN" and 104 or 70)
			local b = MenuKit.button(left, el, { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.SOFT, bg = C.PANEL, bgT = 0.3, sz = UDim2.fromOffset(w, 28), pos = UDim2.fromOffset(x, 50), z = 4 })
			local st = stroke(b, ELEMENT[el] or C.LINE, 0.7)
			chips[el] = { b = b, st = st }
			x += w + 6
		end
	end
	local list = new("ScrollingFrame", { Position = UDim2.fromOffset(14, 90), Size = UDim2.fromOffset(534, 592), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 4, ScrollBarImageColor3 = C.LINE, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 3, Parent = left })
	new("UIGridLayout", { CellSize = UDim2.fromOffset(256, 92), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })

	------------------------------------------------------------------ middle: the spell
	local mid = panel(UDim2.fromOffset(582, 0), UDim2.fromOffset(790, 694))
	local bar = frame(mid, { Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = GOLD, ZIndex = 4 })
	local rarL = text(mid, "", { font = GOT(Enum.FontWeight.Bold), size = 12, color = GOLD, sz = UDim2.fromOffset(560, 18), pos = UDim2.fromOffset(26, 18), z = 4 })
	local titleL = text(mid, "", { font = OSW(Enum.FontWeight.Bold), size = 38, sz = UDim2.fromOffset(560, 44), pos = UDim2.fromOffset(26, 36), z = 4 })
	local statusL = text(mid, "", { font = OSW(Enum.FontWeight.Bold), size = 18, color = C.GREEN, sz = UDim2.fromOffset(240, 28), pos = UDim2.fromOffset(764, 42), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 4 })
	local vpBox = frame(mid, { Position = UDim2.fromOffset(26, 92), Size = UDim2.fromOffset(738, 338), BackgroundColor3 = DARK, BackgroundTransparency = 0.08, ClipsDescendants = true, ZIndex = 3 })
	stroke(vpBox, C.LINE, 0.55)
	local vp = SpellViewport.create(vpBox)
	vp:setActive(false)
	text(vpBox, "DRAG TO ORBIT 360\u{00B0}", { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.DIM, sz = UDim2.fromOffset(300, 18), pos = UDim2.fromOffset(14, 312), z = 9 })
	local descL = text(mid, "", { size = 15, color = C.SOFT, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(738, 62), pos = UDim2.fromOffset(26, 442), z = 4 })
	local statsL = text(mid, "", { font = OSW(), size = 17, color = C.BONE, rich = true, sz = UDim2.fromOffset(738, 24), pos = UDim2.fromOffset(26, 508), z = 4 })
	frame(mid, { Position = UDim2.fromOffset(26, 542), Size = UDim2.fromOffset(738, 1), BackgroundColor3 = C.LINE, BackgroundTransparency = 0.75, ZIndex = 4 })
	local comboT = text(mid, "", { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.DIM, sz = UDim2.fromOffset(738, 16), pos = UDim2.fromOffset(26, 552), z = 4 })
	local comboL = {}
	for i = 1, 10 do
		comboL[i] = text(mid, "", { size = 14, color = C.SOFT, rich = true, sz = UDim2.fromOffset(362, 20), pos = UDim2.fromOffset(26 + ((i - 1) % 2) * 372, 574 + math.floor((i - 1) / 2) * 21), z = 4 })
	end

	------------------------------------------------------------------ right: the three keys
	local right = panel(UDim2.fromOffset(1394, 0), UDim2.fromOffset(446, 694))
	frame(right, { Size = UDim2.fromOffset(40, 2), BackgroundColor3 = GOLD, ZIndex = 3 })
	text(right, track("YOUR THREE SPELLS"), { font = OSW(), size = 20, sz = UDim2.fromOffset(400, 26), pos = UDim2.fromOffset(20, 14), z = 3 })
	text(right, "THEY GO WITH YOU INTO EVERY OPERATION", { font = GOT(Enum.FontWeight.Bold), size = 10, color = C.DIM, sz = UDim2.fromOffset(400, 14), pos = UDim2.fromOffset(20, 40), z = 3 })
	local slots = {}
	for i = 1, 3 do
		local card = new("TextButton", { Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(16, 66 + (i - 1) * 176), Size = UDim2.fromOffset(414, 166),
			BackgroundColor3 = C.PANEL, BackgroundTransparency = 0.25, BorderSizePixel = 0, ZIndex = 4, Parent = right })
		local st = stroke(card, C.LINE, 0.6)
		local art = new("ImageLabel", { Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(94, 142), BackgroundColor3 = DARK, BorderSizePixel = 0, ScaleType = Enum.ScaleType.Crop, ZIndex = 5, Parent = card })
		stroke(art, C.LINE, 0.4)
		local glyph = text(art, "", { font = GOT(Enum.FontWeight.Bold), size = 48, sz = UDim2.fromScale(1, 1), x = CENTER, z = 6 })
		local key = frame(card, { Position = UDim2.fromOffset(120, 12), Size = UDim2.fromOffset(40, 32), BackgroundColor3 = C.INK, BackgroundTransparency = 0.1, ZIndex = 5 })
		stroke(key, C.BONE, 0.3)
		local keyL = text(key, "", { font = OSW(Enum.FontWeight.Bold), size = 18, sz = UDim2.fromScale(1, 1), x = CENTER, z = 6 })
		local nameL = text(card, "", { font = OSW(Enum.FontWeight.Bold), size = 23, sz = UDim2.fromOffset(236, 32), pos = UDim2.fromOffset(170, 12), z = 5 })
		local subL = text(card, "", { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.DIM, sz = UDim2.fromOffset(280, 18), pos = UDim2.fromOffset(120, 54), z = 5 })
		local btn = MenuKit.button(card, "", { font = OSW(Enum.FontWeight.Bold), size = 17, bg = RED, bgT = 0.05, sz = UDim2.fromOffset(280, 46), pos = UDim2.fromOffset(120, 106), z = 6, name = "Equip" .. i })
		local bst = stroke(btn, C.LINE, 0.5)
		hover(btn, bst, function() return 0.5 end)
		slots[i] = { card = card, st = st, art = art, glyph = glyph, keyL = keyL, nameL = nameL, subL = subL, btn = btn, bst = bst }
	end
	local footL = text(right, "", { size = 13, color = C.DIM, wrap = true, rich = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(410, 86), pos = UDim2.fromOffset(18, 600), z = 4 })

	------------------------------------------------------------------ state -> pixels
	local tiles = {}
	local function tierOf(sp) return sp.gachaOnly and S.GACHA_TIERS and S.GACHA_TIERS[sp.gachaRarity] or nil end
	local function setArt(img, glyph, id, dim)
		local sp = S.SPELLS[id]
		local art = S.cardImage and S.cardImage(id)
		img.Image = art or ""
		img.ImageColor3 = dim and Color3.fromRGB(96, 96, 104) or Color3.new(1, 1, 1)
		glyph.Text = art and "" or (sp and sp.glyph or "")
		glyph.TextColor3 = dim and C.DIM or (sp and sp.color or C.BONE)
	end
	local refresh
	local function select(id)
		sel = id
		refresh()
	end
	local function equip(slot)
		if busy or not remote or not sel then return end
		local sp = S.SPELLS[sel]
		if S.level(player, sel) <= 0 then
			if sp.admin then say(sp.name .. " is an admin spell.", RED) elseif sp.gachaOnly then openCases() else say(sp.name .. " is still sealed. The Purify Shrine unseals it.", RED) end
			return
		end
		if S.loadout(player)[slot] == sel then return end
		busy = true
		MenuKit.sound(MenuKit.SND.craft, 0.35)
		local ok, res, msg = pcall(function() return remote:InvokeServer(sel, slot) end)
		busy = false
		if ok and res then
			say(("%s is ready on [%s]."):format(sp.name, keyLabel(slot)), C.GREEN)
			local sfx = S.SOUNDS and S.SOUNDS.ward
			if sfx then MenuKit.sound(sfx, 0.35, 1.05) end
		else
			say(ok and tostring(msg or "That didn't take.") or "The grimoire didn't answer. Try again.", RED)
		end
		refresh()
		onChanged()
	end
	for i, s in ipairs(slots) do
		s.btn.Activated:Connect(function() equip(i) end)
		s.card.Activated:Connect(function()
			MenuKit.sound(MenuKit.SND.click, 0.22)
			select(S.loadout(player)[i])
		end)
	end
	for el, c in pairs(chips) do
		c.b.Activated:Connect(function()
			MenuKit.sound(MenuKit.SND.click, 0.2)
			filter = el
			list.CanvasPosition = Vector2.zero
			refresh()
		end)
	end
	for idx, id in ipairs(S.ORDER) do
		local sp = S.SPELLS[id]
		local b = new("TextButton", { Text = "", AutoButtonColor = false, LayoutOrder = idx, BackgroundColor3 = C.PANEL, BackgroundTransparency = 0.35, BorderSizePixel = 0, ZIndex = 4, Name = id, Parent = list })
		local st = stroke(b, C.LINE, 0.78)
		local edge = frame(b, { Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = ELEMENT[sp.element] or C.LINE, ZIndex = 5 })
		local art = new("ImageLabel", { Position = UDim2.fromOffset(12, 8), Size = UDim2.fromOffset(50, 76), BackgroundColor3 = DARK, BorderSizePixel = 0, ScaleType = Enum.ScaleType.Crop, ZIndex = 5, Parent = b })
		local glyph = text(art, "", { font = GOT(Enum.FontWeight.Bold), size = 28, sz = UDim2.fromScale(1, 1), x = CENTER, z = 6 })
		local nameL = text(b, sp.name, { font = OSW(), size = 18, sz = UDim2.fromOffset(150, 24), pos = UDim2.fromOffset(72, 8), z = 5 })
		local elL = text(b, sp.element, { font = GOT(Enum.FontWeight.Bold), size = 10, color = ELEMENT[sp.element] or C.DIM, sz = UDim2.fromOffset(150, 14), pos = UDim2.fromOffset(72, 34), z = 5 })
		local lvL = text(b, "", { font = GOT(Enum.FontWeight.Bold), size = 10, color = C.DIM, sz = UDim2.fromOffset(180, 14), pos = UDim2.fromOffset(72, 60), z = 5 })
		local tag = frame(b, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.fromOffset(28, 24), BackgroundColor3 = GOLD, ZIndex = 6, Visible = false })
		local tagL = text(tag, "", { font = OSW(Enum.FontWeight.Bold), size = 15, color = C.INK, sz = UDim2.fromScale(1, 1), x = CENTER, z = 7 })
		hover(b, st, function() return sel == id and 0.1 or 0.78 end)
		b.Activated:Connect(function() MenuKit.sound(MenuKit.SND.click, 0.22) select(id) end)
		tiles[id] = { b = b, st = st, edge = edge, art = art, glyph = glyph, nameL = nameL, elL = elL, lvL = lvL, tag = tag, tagL = tagL }
	end

	function refresh()
		local lo = S.loadout(player)
		if not sel or not S.SPELLS[sel] then sel = lo[1] end
		local known = 0
		for id, t in pairs(tiles) do
			local sp = S.SPELLS[id]
			local lv = S.level(player, id)
			local on = id == sel
			local tier = tierOf(sp)
			if lv > 0 then known += 1 end
			t.b.Visible = filter == "ALL" or sp.element == filter
			t.b.BackgroundColor3 = on and Color3.fromRGB(34, 36, 44) or C.PANEL
			t.b.BackgroundTransparency = on and 0.05 or 0.35
			t.st.Color = on and (ELEMENT[sp.element] or RED) or C.LINE
			t.st.Transparency = on and 0.1 or 0.78
			t.nameL.TextColor3 = lv > 0 and C.BONE or C.DIM
			setArt(t.art, t.glyph, id, lv <= 0)
			if lv > 0 then
				t.lvL.Text = sp.ultimate and ("ULTIMATE  \u{00B7}  LV " .. lv) or (lv >= S.MAX_LEVEL and "LV MAX" or ("LV %d / %d"):format(lv, S.MAX_LEVEL))
				t.lvL.TextColor3 = lv >= S.MAX_LEVEL and GOLD or C.SOFT
			else
				t.lvL.Text = tier and tier.short or "SEALED"
				t.lvL.TextColor3 = tier and tier.color or C.DIM
			end
			local at = table.find(lo, id)
			t.tag.Visible = at ~= nil and lv > 0
			if at then t.tagL.Text = keyLabel(at) end
		end
		countL.Text = ("%d / %d LEARNED"):format(known, #S.ORDER)
		for el, c in pairs(chips) do
			local on = el == filter
			c.b.TextColor3 = on and C.BONE or C.SOFT
			c.b.BackgroundColor3 = on and (ELEMENT[el] or RED):Lerp(C.INK, 0.55) or C.PANEL
			c.b.BackgroundTransparency = on and 0 or 0.3
			c.st.Transparency = on and 0.2 or 0.7
		end

		local sp = S.SPELLS[sel]
		local lv = S.level(player, sel)
		local tier = tierOf(sp)
		local col = ELEMENT[sp.element] or RED
		bar.BackgroundColor3 = tier and tier.color or col
		rarL.Text = ('%s   \u{00B7}   %s'):format(sp.element, sp.ultimate and "ULTIMATE" or (tier and tier.long or "SHRINE SPELL"))
		rarL.TextColor3 = tier and tier.color or col
		titleL.Text = track(sp.name) .. "   " .. (sp.jp or "")
		statusL.Text = lv > 0 and ("LEVEL %d / %d"):format(lv, S.MAX_LEVEL) or (sp.admin and "ADMIN ONLY" or sp.gachaOnly and "GRIMOIRE CASE" or "SEALED")
		statusL.TextColor3 = lv > 0 and C.GREEN or C.DIM
		descL.Text = sp.desc or ""
		do
			local st = S.stats(sel, math.max(1, lv))
			local parts = {}
			local function add(label, v) table.insert(parts, ('<font color="%s">%s</font>  %s'):format(hex(C.DIM), label, v)) end
			if st.damage then add("DAMAGE", tostring(math.floor(st.damage + 0.5))) end
			if st.count then add(sel == "Hyakki" and "COMMANDS" or "SOLDIERS", tostring(math.floor(st.count))) end
			if st.radius then add("RADIUS", ("%.0f"):format(st.radius)) elseif st.length then add("REACH", ("%.0f"):format(st.length)) end
			local lasts = st.duration or st.lifetime or st.life
			if lasts then add("LASTS", ("%.1fs"):format(lasts)) end
			add("COOLDOWN", ("%.0fs"):format(st.cooldown))
			if st.kegare then add("KEGARE", tostring(math.floor(st.kegare + 0.5))) end
			statsL.Text = table.concat(parts, "      ")
		end
		local combos = S.combosFor(sel)
		local found = 0
		for i, l in ipairs(comboL) do
			local c = combos[i]
			if not c then
				l.Text = ""
			else
				local seen = S.seen(player, c.key)
				if seen then found += 1 end
				local partner = c.secret and not seen and "a secret" or ("with " .. c.partner)
				l.Text = ('<font color="%s">%s</font><font color="%s">   \u{00B7}   %s</font>'):format(hex(seen and GOLD or C.SOFT), seen and c.name or "???", hex(C.DIM), partner)
			end
		end
		comboT.Text = ("COMBOS   \u{00B7}   %d / %d FOUND"):format(found, #combos)

		for i, s in ipairs(slots) do
			local id = lo[i]
			local q = S.SPELLS[id]
			local qlv = S.level(player, id)
			setArt(s.art, s.glyph, id, qlv <= 0)
			s.keyL.Text = keyLabel(i)
			s.nameL.Text = q.name
			s.nameL.TextColor3 = qlv > 0 and C.BONE or C.DIM
			s.subL.Text = q.element .. "   \u{00B7}   " .. (qlv > 0 and ("LV " .. qlv) or "SEALED")
			s.subL.TextColor3 = ELEMENT[q.element] or C.DIM
			local here = id == sel
			s.st.Color = here and (ELEMENT[q.element] or GOLD) or C.LINE
			s.st.Transparency = here and 0.1 or 0.6
			local label, bg, tc = "EQUIP " .. sp.name .. " HERE", RED, C.BONE
			if sp.ultimate then
				label, bg, tc = "ALWAYS READY", Color3.fromRGB(38, 40, 46), C.DIM
			elseif here and lv > 0 then
				label, bg, tc = "\u{2713}  EQUIPPED", Color3.fromRGB(30, 38, 33), C.GREEN
			elseif lv <= 0 then
				label, bg, tc = sp.admin and "ADMIN ONLY" or sp.gachaOnly and "\u{2605}  ONMYO GRIMOIRE CASE" or "SEALED", Color3.fromRGB(38, 40, 46), sp.gachaOnly and not sp.admin and GOLD or C.DIM
			end
			s.btn.Text, s.btn.BackgroundColor3, s.btn.TextColor3 = label, bg, tc
		end
		footL.Text = ('<font color="%s">[%s]</font>  %s is always with you: hold to breathe fire.\nSpells are unsealed and levelled at the Purify Shrine.'):format(hex(C.BONE), S.ULT_LABEL, S.SPELLS[S.ULTIMATE].name)
		vp:setSpell(sel)
		vp:setActive(visible)
	end

	player.AttributeChanged:Connect(function(a)
		if visible and (a == "SpellLoadout" or a == "CombosSeen" or a:sub(1, 8) == "SpellLv_") then refresh() end
	end)

	local ctrl = {}
	ctrl.refresh = function() refresh() end
	ctrl.select = select
	function ctrl.setVisible(on)
		visible = on
		if on then refresh() else vp:setActive(false) end
	end
	return ctrl
end

return M

-- (admin spells 1) Jan 2 2027
