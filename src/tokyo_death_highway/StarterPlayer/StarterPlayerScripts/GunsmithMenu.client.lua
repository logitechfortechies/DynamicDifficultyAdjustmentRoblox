-- GunsmithMenu = WEAPON PARTS and the crafting table (Dec 24 2026; parts are free since Jan 1 2027).
--   PARTS  the gun lies in the middle, turning. Pick a place on it (sight, muzzle, grip, laser, magazine) and click a part: it is on the gun. Click it again
--          and it is off. Everything is free and works everywhere, in the middle of a raid too: _G.OpenParts(weaponId, whenClosed) (AttachRequest)
--   TUNE   the four stats, only at the bench (UpgradeRequest, WeaponUpgrades)
--   MAKE   whole weapons from yen and Scrap, only at the bench (AttachRequest "craft", WeaponRealism.CRAFT)
-- The server checks and does everything; this only asks.
local Players, RunService, UIS = game:GetService("Players"), game:GetService("RunService"), game:GetService("UserInputService")
local ReplicatedStorage, PPS = game:GetService("ReplicatedStorage"), game:GetService("ProximityPromptService")
local player = Players.LocalPlayer
local HG = ReplicatedStorage:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local function mod(n) return require(Modules:WaitForChild(n)) end
local MenuKit, WardInfo, ItemRegistry, WeaponUpgrades = mod("MenuKit"), mod("WardInfo"), mod("ItemRegistry"), mod("WeaponUpgrades")
local Attach, Realism = mod("WeaponAttachments"), mod("WeaponRealism")
local okC, Cosmetics = pcall(mod, "CosmeticCatalog")
local remotes = HG:WaitForChild("Remotes")
local upgradeRequest, attachRequest = remotes:WaitForChild("UpgradeRequest"), remotes:WaitForChild("AttachRequest", 20)
local C = MenuKit.C
local frame, text, new, tween = MenuKit.frame, MenuKit.text, MenuKit.new, MenuKit.tween
local SYM, fmt = WardInfo.Currency.symbol, WardInfo.formatYen
local RANGE = 10
local SND_WORK = "rbxassetid://9113104337" -- a magazine seated (Pro Sound Effects)
local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
local function carried(id)
	local n = 0
	for _, s in pairs(_G.INVENTORY or {}) do
		if type(s) == "table" and s.id == id then n += tonumber(s.quantity) or 1 end
	end
	return n
end

-- lists -------------------------------------------------------------------------------
local GUNS, MAKE = {}, {}
do
	local seen = {}
	for _, src in ipairs({ Attach.GUNS, WeaponUpgrades.WEAPONS }) do
		for id in pairs(src) do
			local reg = ItemRegistry.get(id)
			if reg and not seen[id] and not (reg.admin and carried(id) == 0 and src == Attach.GUNS and player.UserId ~= 487656533) then
				seen[id] = true
				table.insert(GUNS, { id = id, reg = reg, price = (WeaponUpgrades.WEAPONS[id] or { price = 9999 }).price })
			end
		end
	end
	table.sort(GUNS, function(a, b) return a.price < b.price end)
	for id, c in pairs(Realism.CRAFT) do
		local reg = ItemRegistry.get(id)
		if reg then table.insert(MAKE, { id = id, reg = reg, price = c.yen, craft = c }) end
	end
	table.sort(MAKE, function(a, b) return a.price < b.price end)
end

-- screen ------------------------------------------------------------------------------
local gui, root = MenuKit.screen("GunsmithMenu", 38)
local backdrop = frame(gui, { Name = "Backdrop", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.INK, BackgroundTransparency = 0.1, ZIndex = 1 })
local PARTS_TITLE = { "Weapon parts", "Everything is free. Click a part to put it on." }
local tHold = { frame(root, { Name = "TitleParts", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 2 }), frame(root, { Name = "TitleBench", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 2 }) }
MenuKit.title(tHold[1], PARTS_TITLE[1], PARTS_TITLE[2])
MenuKit.title(tHold[2], "Crafting table", "Fit parts for free. Tune a gun. Make weapons.")
local wallet = text(root, "", { font = MenuKit.oswald(Enum.FontWeight.Medium), size = 40, color = C.AMBER, sz = UDim2.fromOffset(500, 48), pos = UDim2.fromOffset(1770, 66), anchor = Vector2.new(1, 0), x = RIGHT, z = 3 })
local scrapT = text(root, "", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 14, color = C.DIM, sz = UDim2.fromOffset(600, 18), pos = UDim2.fromOffset(1770, 118), anchor = Vector2.new(1, 0), x = RIGHT, z = 3 })
local function panel(x, y, w, h)
	local p = frame(root, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = C.INK, BackgroundTransparency = 0.35, ZIndex = 2 })
	MenuKit.stroke(p, C.LINE, 0.65)
	return p
end
local TABS = { { "PARTS", "Parts" }, { "TUNE", "Tune" }, { "MAKE", "Make weapons" } }
local tab, sel, pick, busy, open_ = 1, { 1, 1, 1 }, { 1, 1, 1 }, false, false
local anywhere, whenClosed = false, nil -- opened without the bench: only the parts
local tabBtns = {}
local refresh, act, close, setTab
for i, t in ipairs(TABS) do
	local b = MenuKit.button(root, t[2]:upper(), { font = MenuKit.oswald(), size = 24, bg = C.PANEL, bgT = 0.3, sz = UDim2.fromOffset(i == 3 and 210 or 130, 46), pos = UDim2.fromOffset(150 + (i - 1) * 142, 158), z = 3 })
	tabBtns[i] = { b = b, st = MenuKit.stroke(b, C.BONE, 0.85) }
	b.Activated:Connect(function() setTab(i) end)
end
local listP, midP, sideP = panel(150, 218, 400, 732), panel(570, 218, 730, 732), panel(1320, 218, 450, 732)
local list = new("ScrollingFrame", { Position = UDim2.fromOffset(10, 10), Size = UDim2.new(1, -20, 1, -20), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = C.LINE, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 3, Parent = listP })
new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
local side = new("ScrollingFrame", { Position = UDim2.fromOffset(12, 52), Size = UDim2.new(1, -24, 1, -64), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = C.LINE, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 3, Parent = sideP })
new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = side })
local sideHead = text(sideP, "", { font = MenuKit.oswald(), size = 26, sz = UDim2.fromOffset(420, 32), pos = UDim2.fromOffset(16, 12), z = 3 })
local gName = text(midP, "", { font = MenuKit.oswald(), size = 40, sz = UDim2.fromOffset(500, 48), pos = UDim2.fromOffset(24, 14), z = 5 })
local gNote = text(midP, "", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 14, color = C.DIM, sz = UDim2.fromOffset(300, 18), pos = UDim2.new(1, -24, 0, 30), anchor = Vector2.new(1, 0), x = RIGHT, z = 5 })
local gPerk = text(midP, "", { font = MenuKit.typewriter(), size = 20, color = C.SOFT, rich = true, wrap = true, sz = UDim2.fromOffset(680, 26), pos = UDim2.fromOffset(24, 64), z = 5 })
local status = text(midP, "", { font = MenuKit.gotham(Enum.FontWeight.Medium), size = 18, color = C.SOFT, wrap = true, sz = UDim2.fromOffset(680, 24), pos = UDim2.fromOffset(24, 694), z = 5 })

-- the gun on the table ------------------------------------------------------------------
local vf = new("ViewportFrame", { Position = UDim2.fromOffset(4, 100), Size = UDim2.fromOffset(722, 430), BackgroundTransparency = 1, ZIndex = 3, Ambient = Color3.fromRGB(200, 198, 192), LightColor = Color3.fromRGB(255, 247, 232), LightDirection = Vector3.new(-0.7, -0.6, 0.35), Parent = midP })
local vcam = new("Camera", { FieldOfView = 20, Parent = vf })
vf.CurrentCamera = vcam
local world = new("WorldModel", { Parent = vf })
local shownKey, vModel, spin, spinV, drag, dist = nil, nil, 0, 0, nil, 10
local center = Vector3.zero
local function show(id, set, key)
	if shownKey == key then return end
	shownKey = key
	if vModel then vModel:Destroy() vModel = nil end
	local reg = ItemRegistry.get(id)
	local src = reg.isWeapon and okC and Cosmetics.resolveWeaponSource(player, id, reg.modelName) or nil
	src = src or HG.WeaponModel:FindFirstChild(reg.modelName or "") or (HG:FindFirstChild("InspectModels") and HG.InspectModels:FindFirstChild(id))
	if not src then return end
	local m = src:Clone()
	for _, p in ipairs(m:GetDescendants()) do if p:IsA("BasePart") then p.Anchored = true end end
	m:PivotTo(CFrame.new())
	if set then pcall(Attach.dress, m, id, set) end
	for _, p in ipairs(m:GetDescendants()) do if p:IsA("BasePart") then p.Anchored = true end end
	m.Parent = world
	vModel = m
	local lo, hi = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") and p.Transparency < 1 then
			lo, hi = lo:Min(p.Position - p.Size / 2), hi:Max(p.Position + p.Size / 2)
		end
	end
	center = (lo + hi) / 2
	local s = hi - lo
	dist = math.max(s.Z * 0.56 / (722 / 430), s.Y * 0.62) / math.tan(math.rad(10)) * 1.12
end
vf.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then drag = i.Position.X end end)
UIS.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then drag = nil end end)
UIS.InputChanged:Connect(function(i)
	if drag and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
		spinV = (i.Position.X - drag) * 0.35
		drag = i.Position.X
	end
end)

local selPart, preview = nil, nil
-- slots under the gun --------------------------------------------------------------------
local slotBtns = {}
for i, s in ipairs(Attach.SLOTS) do
	local b = MenuKit.button(midP, "", { bg = C.PANEL, bgT = 0.3, sz = UDim2.fromOffset(130, 104), pos = UDim2.fromOffset(22 + (i - 1) * 139, 560), z = 4 })
	local st = MenuKit.stroke(b, C.BONE, 0.85)
	text(b, s.name, { font = MenuKit.oswald(), size = 22, sz = UDim2.new(1, -16, 0, 28), pos = UDim2.fromOffset(10, 10), z = 5 })
	local part = text(b, "", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 14, color = C.DIM, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.new(1, -16, 0, 36), pos = UDim2.fromOffset(10, 42), z = 5 })
	local lv = text(b, "", { font = MenuKit.oswald(), size = 16, color = C.AMBER, sz = UDim2.new(1, -16, 0, 18), pos = UDim2.fromOffset(10, 80), z = 5 })
	slotBtns[i] = { b = b, st = st, part = part, lv = lv, slot = s }
	b.Activated:Connect(function() pick[1], selPart, preview = i, nil, nil MenuKit.sound(MenuKit.SND.click, 0.25) refresh(true) end)
end

local function money(yen, scrap, haveYen, haveScrap)
	if scrap <= 0 then return ('<font color="%s">%s %s</font>'):format(haveYen >= yen and "#CEAE74" or "#C2453A", SYM, fmt(yen)) end
	return ('<font color="%s">%s %s</font><font color="#74767A">  +  </font><font color="%s">%d Scrap</font>'):format(haveYen >= yen and "#CEAE74" or "#C2453A", SYM, fmt(yen), haveScrap >= scrap and "#E8E0D2" or "#C2453A", scrap)
end
local function pct(v) return ("%d%%"):format(math.floor(math.abs(1 - v) * 100 + 0.5)) end
local function effect(part, lv, wid)
	local p, t = Attach.PARTS[part], {}
	if p.zoom then table.insert(t, (p.scope and "Zoom %.1fx" or "Zoom %.1fx"):format(p.zoom[lv])) end
	if p.ads then table.insert(t, "Aim +" .. pct(p.ads[lv])) end
	if p.hip then table.insert(t, "Hip +" .. pct(p.hip[lv])) end
	if p.kick then table.insert(t, "Kick -" .. pct(p.kick[lv])) end
	if p.yaw then table.insert(t, "Drift -" .. pct(p.yaw[lv])) end
	if p.crouchKick then table.insert(t, "Kick -" .. pct(p.crouchKick[lv]) .. " crouched") end
	if p.noise then table.insert(t, (p.noise[lv] < 1 and "Noise -" or "Noise +") .. pct(p.noise[lv])) end
	if p.adsWalk then table.insert(t, "Aim walk +" .. pct(p.adsWalk[lv])) end
	if p.blast then table.insert(t, "Blast " .. p.blast[lv] .. " studs") end
	if p.rounds then table.insert(t, "+" .. ((Attach.GUNS[wid].ext or {})[lv] or 0) .. " rounds") end
	return table.concat(t, "   ")
end

-- side rows (parts of a slot, or the four stats) -------------------------------------------
local rows = {}
local function sideRow(i)
	local r = rows[i]
	if r then r.b.Visible = true return r end
	local b = MenuKit.button(side, "", { bg = C.PANEL, bgT = 0.3, sz = UDim2.new(1, -8, 0, 148), z = 4 })
	b.LayoutOrder = i
	r = { b = b, st = MenuKit.stroke(b, C.BONE, 0.85) }
	r.name = text(b, "", { font = MenuKit.oswald(), size = 24, sz = UDim2.fromOffset(280, 30), pos = UDim2.fromOffset(14, 8), z = 5 })
	r.lv = text(b, "", { font = MenuKit.oswald(), size = 17, color = C.AMBER, sz = UDim2.fromOffset(130, 22), pos = UDim2.new(1, -14, 0, 13), anchor = Vector2.new(1, 0), x = RIGHT, z = 5 })
	r.line = text(b, "", { size = 16, color = C.SOFT, sz = UDim2.fromOffset(390, 20), pos = UDim2.fromOffset(14, 40), z = 5 })
	r.fx = text(b, "", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 14, color = C.BONE, rich = true, sz = UDim2.fromOffset(390, 18), pos = UDim2.fromOffset(14, 64), z = 5 })
	r.cost = text(b, "", { font = MenuKit.oswald(Enum.FontWeight.Medium), size = 18, rich = true, sz = UDim2.fromOffset(230, 24), pos = UDim2.fromOffset(14, 104), z = 5 })
	r.go = MenuKit.button(b, "", { font = MenuKit.oswald(), size = 18, bg = Color3.fromRGB(44, 46, 50), sz = UDim2.fromOffset(104, 40), pos = UDim2.new(1, -12, 1, -10), anchor = Vector2.new(1, 1), z = 6 })
	r.fit = MenuKit.button(b, "", { font = MenuKit.oswald(), size = 18, bg = Color3.fromRGB(44, 46, 50), sz = UDim2.fromOffset(92, 40), pos = UDim2.new(1, -124, 1, -10), anchor = Vector2.new(1, 1), z = 6 })
	MenuKit.styleButton(r.go, true)
	MenuKit.styleButton(r.fit)
	b.Activated:Connect(function() r.press() end)
	b.MouseEnter:Connect(function() if r.hover then r.hover() end end)
	r.go.Activated:Connect(function() if r.doGo then r.doGo() end end)
	r.fit.Activated:Connect(function() if r.doFit then r.doFit() end end)
	rows[i] = r
	return r
end
local statusUntil = 0
local function say(msg, color)
	status.Text, status.TextColor3 = msg or "", color or C.SOFT
	statusUntil = os.clock() + 4
end
local function ask(fn, okMsg, snd)
	if busy then return end
	busy = true
	local called, ok, res = pcall(fn)
	busy = false
	if called and ok then
		MenuKit.sound(snd or SND_WORK, 0.6)
		say(okMsg, C.GREEN)
	else
		say(called and tostring(res) or "The table is busy.", C.RED)
		MenuKit.sound(MenuKit.SND.click, 0.3, 0.6)
	end
	refresh(true)
end

-- weapon list --------------------------------------------------------------------------------
local wrows = {}
local function current() local l = tab == 3 and MAKE or GUNS return l[sel[tab]], l end
local function buildList()
	for _, r in ipairs(wrows) do r.b:Destroy() end
	table.clear(wrows)
	local _, l = current()
	for i, w in ipairs(l) do
		local b = MenuKit.button(list, "", { bg = C.PANEL, bgT = 0.3, sz = UDim2.new(1, -8, 0, 62), z = 4 })
		b.LayoutOrder = i
		local r = { b = b, st = MenuKit.stroke(b, C.BONE, 0.85), w = w }
		text(b, w.reg.name or w.id, { size = 21, sz = UDim2.fromOffset(250, 28), pos = UDim2.fromOffset(14, 7), z = 5 })
		r.note = text(b, "", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 14, color = C.DIM, sz = UDim2.fromOffset(250, 16), pos = UDim2.fromOffset(14, 37), z = 5 })
		b.MouseEnter:Connect(function() MenuKit.sound(MenuKit.SND.hover, 0.1) end)
		b.Activated:Connect(function() sel[tab] = i selPart, preview = nil, nil MenuKit.sound(MenuKit.SND.click, 0.25) refresh(true) end)
		wrows[i] = r
	end
end
function setTab(i)
	tab = (i - 1) % #TABS + 1
	selPart, preview = nil, nil
	MenuKit.sound(MenuKit.SND.click, 0.25)
	buildList()
	refresh(true)
end

function refresh()
	local yen, scrap = tonumber(player:GetAttribute("Yen")) or 0, carried("Scrap")
	wallet.Text = tab == 1 and "" or SYM .. " " .. fmt(yen)
	scrapT.Text = tab ~= 3 and "" or ("SCRAP CARRIED: %d"):format(scrap)
	for i, t in ipairs(tabBtns) do MenuKit.row(t.b, t.st, i == tab) end
	local w = current()
	for i, r in ipairs(wrows) do
		MenuKit.row(r.b, r.st, i == sel[tab])
		local here = carried(r.w.id) > 0
		r.note.Text = tab == 1 and (here and "ON YOU" or "") or tab == 3 and (SYM .. " " .. fmt(r.w.craft.yen) .. "  +  " .. r.w.craft.scrap .. " SCRAP") or (here and "ON YOU" or "NOT CARRIED")
		r.note.TextColor3 = (tab == 3 and yen >= r.w.craft.yen and scrap >= r.w.craft.scrap or tab ~= 3 and here) and C.AMBER or C.DIM
	end
	if not w then return end
	local here = carried(w.id) > 0
	gName.Text = w.reg.name or w.id
	gNote.Text = tab ~= 2 and "" or (here and "ON THE TABLE" or "BRING IT TO THE TABLE")
	gNote.TextColor3 = here and C.AMBER or C.RED
	gPerk.Text = w.reg.perk and ('<font color="#CEAE74">' .. w.reg.perk.name .. "</font>   " .. w.reg.perk.line) or ""
	local set = Attach.setFor(player, w.id)
	local g = Attach.gun(w.id)
	for _, s in ipairs(slotBtns) do s.b.Visible = tab == 1 end
	for _, r in ipairs(rows) do r.b.Visible = false end
	local showSet, key = set, Attach.encode(w.id, set)
	if tab == 1 then
		if g and pick[1] > 0 then -- land on a slot this gun has
			local ok = false
			for _, p in ipairs(g.parts) do if Attach.PARTS[p].slot == Attach.SLOTS[pick[1]].key then ok = true end end
			if not ok then for i, s in ipairs(Attach.SLOTS) do for _, p in ipairs(g.parts) do if Attach.PARTS[p].slot == s.key then pick[1] = i ok = true break end end if ok then break end end end
		end
		for i, s in ipairs(slotBtns) do
			local any = false
			for _, p in ipairs(g and g.parts or {}) do if Attach.PARTS[p].slot == s.slot.key then any = true end end
			local part, lv = Attach.fitted(set, s.slot.key)
			MenuKit.row(s.b, s.st, any and i == pick[1])
			s.b.Active = any
			s.part.Text = any and (part and Attach.PARTS[part].name or "Empty") or "-"
			s.part.TextColor3 = part and C.BONE or C.DIM
			s.lv.Text = ""
		end
		local slot = Attach.SLOTS[pick[1]]
		sideHead.Text = slot.name
		local n = 0
		for _, part in ipairs(g and g.parts or {}) do
			local p = Attach.PARTS[part]
			if p.slot == slot.key then
				n += 1
				local r, have = sideRow(n), set[part]
				r.part = part
				if not selPart or not Attach.PARTS[selPart] or Attach.PARTS[selPart].slot ~= slot.key then selPart = part end
				r.b.Size = UDim2.new(1, -8, 0, 100)
				MenuKit.row(r.b, r.st, have.on)
				r.name.Text, r.line.Text = p.name, p.line
				r.lv.Text = have.on and "ON THE GUN" or ""
				r.fx.Text, r.cost.Text = effect(part, have.level, w.id), ""
				r.go.Visible, r.fit.Visible = false, false
				r.hover = function() selPart, preview = part, part refresh() end
				r.doGo = nil
				r.doFit = function()
					selPart, preview = part, nil
					ask(function() return attachRequest:InvokeServer(have.on and "off" or "fit", w.id, part) end, have.on and (p.name .. " is off.") or (p.name .. " is on."), "rbxassetid://9113104176")
				end
				r.press = r.doFit
			end
		end
		if n == 0 then sideHead.Text = "NOTHING FITS THIS GUN" end
		if preview and g and Attach.fits(w.id, preview) then -- how it would look
			showSet = {}
			for k, e in pairs(set) do showSet[k] = { level = e.level, on = e.on and Attach.PARTS[k].slot ~= Attach.PARTS[preview].slot } end
			showSet[preview] = { level = set[preview] and set[preview].level or 1, on = true }
			key = Attach.encode(w.id, showSet)
		end
	elseif tab == 2 then
		sideHead.Text = WeaponUpgrades.spec(w.id) and "TUNING" or "NOTHING TO TUNE"
		local levels = WeaponUpgrades.levelsFor(player, w.id)
		local now, n = WeaponUpgrades.forPlayer(player, w.id, w.reg), 0
		for _, s in ipairs(WeaponUpgrades.STATS) do
			local max = WeaponUpgrades.maxLevel(w.id, s.key)
			if max > 0 then
				n += 1
				local r, have = sideRow(n), levels[s.key]
				local i = n
				MenuKit.row(r.b, r.st, pick[2] == i)
				r.b.Size = UDim2.new(1, -8, 0, 148)
				r.name.Text, r.lv.Text = s.name, have >= max and "MAX" or ("LV %d / %d"):format(have, max)
				r.line.Text = ""
				local cy, cs = WeaponUpgrades.cost(w.id, s.key, have + 1)
				local after = table.clone(levels)
				after[s.key] = have + 1
				local nxt = WeaponUpgrades.stats(w.id, w.reg, after)
				nxt.magazineSize += now.magazineSize - WeaponUpgrades.stats(w.id, w.reg, levels).magazineSize
				r.fx.Text = WeaponUpgrades.format(s.key, now) .. (cy and '<font color="#CEAE74">   \u{2192}   ' .. WeaponUpgrades.format(s.key, nxt) .. "</font>" or "")
				r.cost.Text = cy and money(cy, cs, yen, scrap) or '<font color="#CEAE74">BEST IT GETS</font>'
				r.fit.Visible, r.go.Visible = false, cy ~= nil
				MenuKit.setLabel(r.go, "UPGRADE")
				MenuKit.setEnabled(r.go, here and cy ~= nil and yen >= cy and scrap >= cs)
				r.press = function() pick[2] = i MenuKit.sound(MenuKit.SND.click, 0.2) refresh() end
				r.hover = nil
				r.doGo = function()
					pick[2] = i
					ask(function() return upgradeRequest:InvokeServer(w.id, s.key) end, s.name .. " raised.")
				end
				r.doFit = nil
			end
		end
	else
		sideHead.Text = "MAKE IT"
		local r, c = sideRow(1), w.craft
		MenuKit.row(r.b, r.st, true)
		r.b.Size = UDim2.new(1, -8, 0, 148)
		r.name.Text, r.lv.Text = w.reg.name or w.id, here and "YOU HAVE ONE" or ""
		r.line.Text = w.reg.isMelee and "Melee" or "Gun"
		r.fx.Text = w.reg.isMelee and ("Light %d   Heavy %d"):format(w.reg.meleeLight or 0, w.reg.meleeHeavy or 0)
			or ("Damage %s   Magazine %d   %.1f shots/s"):format(tostring(w.reg.damage) .. ((w.reg.pellets or 1) > 1 and " x" .. w.reg.pellets or ""), w.reg.magazineSize or 1, w.reg.fireRate or 1)
		r.cost.Text = money(c.yen, c.scrap, yen, scrap)
		r.fit.Visible, r.go.Visible = false, true
		MenuKit.setLabel(r.go, "MAKE")
		MenuKit.setEnabled(r.go, yen >= c.yen and scrap >= c.scrap)
		r.press, r.hover, r.doFit = function() end, nil, nil
		r.doGo = function() ask(function() return attachRequest:InvokeServer("craft", w.id) end, (w.reg.name or w.id) .. " made. It's in your bag.") end
	end
	show(w.id, w.reg.isWeapon and g and showSet or nil, w.id .. "|" .. key .. "|" .. tostring(player:GetAttribute("WeaponSkin_" .. w.id)))
	if os.clock() > statusUntil then
		status.Text = tab == 1 and "Everyone sees the parts on your gun." or tab == 2 and not here and "You can only tune a gun you're carrying." or (tab == 3 and scrap == 0 and "Scrap comes from the raids. Carry it back here." or "")
		status.TextColor3 = C.DIM
	end
end
function act()
	if tab == 1 then
		for _, r in ipairs(rows) do
			if r.b.Visible and r.part == selPart then
				r.doFit()
				return
			end
		end
	else
		local r = rows[tab == 2 and pick[2] or 1]
		if r and r.b.Visible and r.go.Visible then r.doGo() end
	end
end
MenuKit.footer(root, { { "W/S", "Weapon" }, { "A/D", "Place" }, { "Enter", "Put on / take off", function() act() end } }, function() close() end)

-- open / close ---------------------------------------------------------------------------------
local bench = nil
function close()
	if not open_ then return end
	open_ = false
	gui.Enabled = false
	MenuKit.blur("GunsmithMenu", false)
	MenuKit.popFocus("GunsmithMenu")
	local back = whenClosed
	whenClosed = nil
	if back then task.defer(back) end
end
local openedAt = 0
local function open(part, id)
	if _G.FIELD_MENU_OPEN then return end
	openedAt = os.clock()
	if open_ or not MenuKit.canOpen() then return end
	bench, open_ = part, true
	anywhere = part == nil
	tHold[1].Visible, tHold[2].Visible = anywhere, not anywhere
	for _, t in ipairs(tabBtns) do t.b.Visible = not anywhere end
	tab = 1
	table.sort(GUNS, function(a, b) -- what you carry comes first
		local x, y = carried(a.id) > 0, carried(b.id) > 0
		if x ~= y then return x end
		return a.price < b.price
	end)
	MenuKit.pushFocus("GunsmithMenu")
	MenuKit.blur("GunsmithMenu", true)
	gui.Enabled = true
	backdrop.BackgroundTransparency = 1
	tween(backdrop, 0.25, { BackgroundTransparency = 0.1 })
	for i, w in ipairs(GUNS) do if (id and w.id == id) or (not id and carried(w.id) > 0) then sel[1], sel[2] = i, i break end end
	statusUntil, shownKey, selPart, preview = 0, nil, nil, nil
	buildList()
	refresh()
	MenuKit.sound(MenuKit.SND.click, 0.3)
end
_G.OpenGunsmith = open
-- from the armory, the bag, the class screen: wherever you are
_G.OpenParts = function(id, back)
	if open_ then return end
	open(nil, id)
	whenClosed = open_ and back or nil
	return open_
end
PPS.PromptTriggered:Connect(function(prompt) if prompt:GetAttribute("Gunsmith") == true then open(prompt.Parent) end end)

UIS.InputBegan:Connect(function(input)
	if not open_ or os.clock() - openedAt < 0.4 then return end -- the E that opened the table is not also "next page"
	local k, K = input.KeyCode, Enum.KeyCode
	local _, l = current()
	if MenuKit.isBack(k) then close()
	elseif not anywhere and (k == K.Q or k == K.ButtonL1) then setTab(tab - 1)
	elseif not anywhere and (k == K.E or k == K.ButtonR1) then setTab(tab + 1)
	elseif k == K.W or k == K.Up or k == K.DPadUp then sel[tab] = (sel[tab] - 2) % #l + 1 selPart, preview = nil, nil MenuKit.sound(MenuKit.SND.hover, 0.15) refresh()
	elseif k == K.S or k == K.Down or k == K.DPadDown then sel[tab] = sel[tab] % #l + 1 selPart, preview = nil, nil MenuKit.sound(MenuKit.SND.hover, 0.15) refresh()
	elseif k == K.A or k == K.Left or k == K.DPadLeft or k == K.D or k == K.Right or k == K.DPadRight then
		local d = (k == K.D or k == K.Right or k == K.DPadRight) and 1 or -1
		if tab == 1 then
			local g = Attach.gun(current().id)
			for _ = 1, #Attach.SLOTS do
				pick[1] = (pick[1] - 1 + d) % #Attach.SLOTS + 1
				local hit = false
				for _, p in ipairs(g and g.parts or {}) do if Attach.PARTS[p].slot == Attach.SLOTS[pick[1]].key then hit = true end end
				if hit then break end
			end
			selPart, preview = nil, nil
		elseif tab == 2 then pick[2] = (pick[2] - 1 + d) % 4 + 1 end
		MenuKit.sound(MenuKit.SND.hover, 0.15)
		refresh()
	elseif k == K.Return or k == K.KeypadEnter or k == K.ButtonA then act() end
end)

local acc = 0
RunService.RenderStepped:Connect(function(dt)
	if not open_ then return end
	-- the gun turns slowly on its own; drag it to look round it
	if not drag then spinV *= math.max(0, 1 - dt * 3) end
	spin += spinV * dt * 60 * 0.012
	if drag then spinV = 0 end
	local yaw = math.rad(90) + math.sin(os.clock() * 0.45) * 0.42 + spin
	local dir = CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.rad(-9), 0, 0)
	vcam.CFrame = CFrame.new(center) * dir * CFrame.new(0, 0, dist)
	acc += dt
	if acc < 0.2 then return end
	acc = 0
	if _G.MENU_OPEN or (not anywhere and player:GetAttribute("InGame") == true) or not MenuKit.canOpen() then close() return end
	refresh()
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if bench and hrp and bench:IsA("BasePart") and (hrp.Position - bench.Position).Magnitude > RANGE + 4 then close() end
end)
local died = remotes:FindFirstChild("PlayerDied")
if died then died.OnClientEvent:Connect(function() close() end) end

-- (rifles 1) Dec 25 2026

-- (no scrap 1) Jan 2 2027
