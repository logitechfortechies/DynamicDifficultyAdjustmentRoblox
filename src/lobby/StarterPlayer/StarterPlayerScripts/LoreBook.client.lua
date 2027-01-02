--!nocheck
-- LoreBook (LocalScript, lobby, Dec 25 2026): the LORE page. Opens from the main menu, and from anywhere with _G.OpenLore(whenClosed).
--   A / D  the chapter      W / S  the entry      Backspace, Tab, Esc  back
local RS, Players, UIS = game:GetService("ReplicatedStorage"), game:GetService("Players"), game:GetService("UserInputService")
local player = Players.LocalPlayer
local Modules = RS:WaitForChild("HorrorGame"):WaitForChild("Modules")
if require(Modules:WaitForChild("PlaceConfig")).isMatch() then return end
local MK, Lore, Emblems = require(Modules:WaitForChild("MenuKit")), require(Modules:WaitForChild("Lore")), require(Modules:WaitForChild("Emblems"))
local C, OSW, W = MK.C, MK.oswald, Enum.FontWeight
local text, frame, new = MK.text, MK.frame, MK.new

local gui, scr = MK.screen("LoreBook", 215) -- over the main menu
gui:SetAttribute("MenuOverlay", true)
frame(gui, { Name = "Dim", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.INK, ZIndex = 1 })
MK.title(scr, "Lore", "What people here know. The rest is out there, on paper.")

local TOP = 232
local open, tab, sel, done = false, 1, 1, nil
local book = frame(scr, { Name = "Book", Size = UDim2.fromOffset(1920, 1080), BackgroundTransparency = 1, ZIndex = 2 })
local inHub = false -- it is a page of the lobby menu now
local pick -- forward

---------------------------------------------------------------------- the chapters
local tabs = {}
for i, t in ipairs(Lore.TABS) do
	local b = new("TextButton", { Name = t.name, Text = "", AutoButtonColor = false, BorderSizePixel = 0, Position = UDim2.fromOffset(150 + (i - 1) * 326, 160), Size = UDim2.fromOffset(316, 52), BackgroundColor3 = C.PANEL, BackgroundTransparency = 0.25, ZIndex = 4, Parent = book })
	local st = MK.stroke(b, C.BONE, 0.85, 1.5)
	local l = text(b, MK.track(t.name), { font = OSW(W.Bold), size = 20, x = Enum.TextXAlignment.Center, sz = UDim2.fromScale(1, 1), z = 5 })
	b.Activated:Connect(function() if tab ~= i then MK.sound(MK.SND.click, 0.25) pick(i, 1) end end)
	tabs[i] = { st = st, l = l }
end

---------------------------------------------------------------------- the entries on the left
local rows, most = {}, 0
for _, t in ipairs(Lore.TABS) do most = math.max(most, #t.list) end
for i = 1, most do
	local b = new("TextButton", { Name = "Entry" .. i, Text = "", AutoButtonColor = false, BorderSizePixel = 0, Position = UDim2.fromOffset(150, TOP + (i - 1) * 66), Size = UDim2.fromOffset(420, 58), BackgroundColor3 = C.PANEL, ZIndex = 4, Parent = book })
	local st = MK.stroke(b, C.BONE, 0.9, 1)
	local l = text(b, "", { font = OSW(W.Medium), size = 25, sz = UDim2.fromOffset(380, 58), pos = UDim2.fromOffset(24, 0), z = 5 })
	b.MouseEnter:Connect(function() if sel ~= i then MK.sound(MK.SND.hover, 0.12) l.TextColor3 = C.BONE end end)
	b.MouseLeave:Connect(function() if sel ~= i then l.TextColor3 = C.SOFT end end)
	b.Activated:Connect(function() if sel ~= i then MK.sound(MK.SND.click, 0.22) pick(tab, i) end end)
	rows[i] = { b = b, st = st, l = l }
end

---------------------------------------------------------------------- the page on the right
local page = frame(book, { Name = "Page", Position = UDim2.fromOffset(596, TOP), Size = UDim2.fromOffset(1174, 718), BackgroundColor3 = C.PANEL, BackgroundTransparency = 0.25, ClipsDescendants = true, ZIndex = 3 })
MK.stroke(page, C.BONE, 0.85, 1.5)
local wide = new("ImageLabel", { Name = "Photo", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 410), ScaleType = Enum.ScaleType.Crop, ZIndex = 4, Parent = page })
local fade = frame(wide, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 180), BackgroundColor3 = C.INK, ZIndex = 5 })
new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0.1), Parent = fade })
local tall = new("ImageLabel", { Name = "Poster", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -36, 0.5, 0), Size = UDim2.fromOffset(440, 646), ScaleType = Enum.ScaleType.Fit, ZIndex = 4, Parent = page })
local emblem = new("ImageLabel", { Name = "Emblem", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(1, -220, 0, 52), Size = UDim2.fromOffset(300, 300), ScaleType = Enum.ScaleType.Fit, ZIndex = 4, Parent = page })
local flag = new("ImageLabel", { Name = "Flag", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(1, -220, 0, 42), Size = UDim2.fromOffset(408, 272), ScaleType = Enum.ScaleType.Stretch, Visible = false, ZIndex = 5, Parent = page })
MK.stroke(flag, C.INK, 0.2, 2)
local branch = {}
for i, b in ipairs(Emblems.ORDER) do
	local x = 41 + (i - 1) * 160
	local im = new("ImageLabel", { Name = b[1], BackgroundTransparency = 1, Position = UDim2.fromOffset(x, 528), Size = UDim2.fromOffset(136, 136), ScaleType = Enum.ScaleType.Fit, Visible = false, ZIndex = 5, Parent = page })
	local l = text(page, b[2], { font = OSW(W.Bold), size = 17, color = C.SOFT, x = Enum.TextXAlignment.Center, sz = UDim2.fromOffset(160, 22), pos = UDim2.fromOffset(x - 12, 672), z = 6 })
	l.Visible = false
	branch[i] = { im = im, l = l, key = b[1] }
end
local name = text(page, "", { font = OSW(W.Bold), size = 42, sz = UDim2.fromOffset(700, 54), z = 6 })
local line = text(page, "", { font = MK.typewriter(), size = 21, color = C.SOFT, sz = UDim2.fromOffset(700, 28), z = 6 })
local rule = frame(page, { Size = UDim2.fromOffset(56, 3), BackgroundColor3 = C.ACCENT, ZIndex = 6 })
local body = text(page, "", { size = 24, color = C.BONE, y = Enum.TextYAlignment.Top, wrap = true, z = 6 })
body.LineHeight = 1.18
local facts = {}
for i = 1, 5 do
	local k = text(page, "", { font = OSW(W.Medium), size = 17, color = C.DIM, x = Enum.TextXAlignment.Center, sz = UDim2.fromOffset(400, 22), pos = UDim2.fromOffset(754, 376 + (i - 1) * 66), z = 6 })
	local v = text(page, "", { font = OSW(W.Bold), size = 24, x = Enum.TextXAlignment.Center, sz = UDim2.fromOffset(400, 32), pos = UDim2.fromOffset(754, 397 + (i - 1) * 66), z = 6 })
	facts[i] = { k = k, v = v }
end
local shut = text(page, "", { font = MK.typewriter(), size = 24, color = C.SOFT, x = Enum.TextXAlignment.Center, sz = UDim2.new(1, -80, 0, 40), pos = UDim2.new(0, 40, 0.5, 14), z = 6 })
local shutT = text(page, MK.track("NOT FOUND YET"), { font = OSW(W.Bold), size = 40, color = C.DIM, x = Enum.TextXAlignment.Center, sz = UDim2.new(1, 0, 0, 50), pos = UDim2.new(0, 0, 0.5, -46), z = 6 })

-- the world: the whole map, from here
local mapBtn = MK.primary(page, "Open the map", { key = "M", anchor = Vector2.new(1, 1), pos = UDim2.new(1, -40, 1, -34), sz = UDim2.fromOffset(330, 60), size = 24, z = 6 })
local setOpen
local function openMap()
	if not (open or inHub) or not mapBtn.Visible or not _G.OpenWorldMap then return end
	MK.sound(MK.SND.click, 0.25)
	_G.OpenWorldMap()
end
mapBtn.Activated:Connect(openMap)
local function locked(e) return e.need ~= nil and (tonumber(player:GetAttribute(e.need[1])) or 0) < e.need[2] end
local function draw()
	for i, t in ipairs(tabs) do
		local on = i == tab
		t.st.Color, t.st.Transparency, t.st.Thickness = on and C.ACCENT or C.BONE, on and 0 or 0.85, on and 2.5 or 1.5
		t.l.TextColor3 = on and C.BONE or C.SOFT
	end
	local list = Lore.TABS[tab].list
	for i, r in ipairs(rows) do
		local e = list[i]
		r.b.Visible = e ~= nil
		if e then
			MK.row(r.b, r.st, i == sel)
			r.l.Text = locked(e) and "? ? ?" or e.name
			r.l.TextColor3 = i == sel and C.BONE or locked(e) and C.DIM or C.SOFT
		end
	end
	local e = list[sel]
	local no = locked(e)
	shut.Visible, shutT.Visible = no, no
	shut.Text = no and ("%s   (%d / %d)"):format(e.need[3], math.min(e.need[2], tonumber(player:GetAttribute(e.need[1])) or 0), e.need[2]) or ""
	mapBtn.Visible = not no and e.map == true
	wide.Visible, tall.Visible, emblem.Visible = not no and e.wide ~= nil, not no and e.tall ~= nil, not no and e.emblem ~= nil
	if e.wide then wide.Image = "rbxassetid://" .. e.wide end
	wide.ImageRectOffset, wide.ImageRectSize = e.map and Vector2.new(0, 16) or Vector2.zero, e.map and Vector2.new(1024, 358) or Vector2.zero -- of the map, the north
	if e.tall then tall.Image = "rbxassetid://" .. e.tall end
	if e.emblem then emblem.Image = Emblems.ID[e.emblem] or "" end
	flag.Visible = not no and e.flag ~= nil
	if flag.Visible then flag.Image, emblem.Visible = Emblems.FLAG[e.flag] or "", false end
	for _, b in ipairs(branch) do
		local id = flag.Visible and (Emblems.BRANCH[e.flag] or {})[b.key] or nil
		b.im.Visible, b.l.Visible = id ~= nil, id ~= nil
		if id then b.im.Image = id end
	end
	for i, f in ipairs(facts) do
		local d = not no and e.facts and e.facts[i]
		f.k.Text, f.v.Text = d and MK.track(d[1]) or "", d and d[2] or ""
	end
	name.Visible, line.Visible, rule.Visible, body.Visible = not no, not no, not no, not no
	name.Text, line.Text, body.Text = MK.track(e.name:upper()), e.line or "", e.body
	local y, w = e.wide and 330 or 40, e.wide and 1094 or 640
	name.Position, line.Position = UDim2.fromOffset(40, y), UDim2.fromOffset(41, y + 54)
	rule.Position = UDim2.fromOffset(42, y + 94)
	body.Position, body.Size = UDim2.fromOffset(41, y + 118), UDim2.fromOffset(w, 700 - y - 130)
end
function pick(t, i)
	tab, sel = t, i
	draw()
	for _, o in ipairs({ name, line, body }) do o.TextTransparency = 1 MK.tween(o, 0.3, { TextTransparency = 0 }) end
end
local warmed = false
local function warm() -- the pictures come once, all together, so a page never opens empty
	if warmed then return end
	warmed = true
	local ids = {}
	for _, t in ipairs(Lore.TABS) do for _, e in ipairs(t.list) do
		if e.wide or e.tall then ids[#ids + 1] = "rbxassetid://" .. (e.wide or e.tall) end
		if e.emblem then ids[#ids + 1] = Emblems.ID[e.emblem] end
		if e.flag then ids[#ids + 1] = Emblems.FLAG[e.flag] for _, id in pairs(Emblems.BRANCH[e.flag] or {}) do ids[#ids + 1] = id end end
	end end
	task.spawn(function() pcall(function() game:GetService("ContentProvider"):PreloadAsync(ids) end) end)
end
function setOpen(on, cb)
	if on == open then return end
	open = on
	gui.Enabled = on
	if on then warm() end
	if on then
		done = cb
		if not _G.MENU_OPEN then MK.pushFocus("LoreBook") end
		pick(tab, sel)
	else
		MK.popFocus("LoreBook")
		MK.sound(MK.SND.click, 0.25)
		local f = done
		done = nil
		if f then f() end
	end
end
MK.footer(scr, { { "A/D", "Chapter" }, { "W/S", "Entry" } }, function() setOpen(false) end)
UIS.InputBegan:Connect(function(input)
	if not (open or inHub) or _G.WORLD_MAP_OPEN or (inHub and (_G.HUB_CHAT_TYPING or UIS:GetFocusedTextBox())) then return end
	local k, K = input.KeyCode, Enum.KeyCode
	if k == K.M or k == K.ButtonX then openMap() return end
	if MK.isBack(k) then if open then setOpen(false) end -- (the lobby menu closes itself)
	elseif k == K.A or k == K.Left or k == K.DPadLeft or k == K.ButtonL1 then MK.sound(MK.SND.hover, 0.2) pick((tab - 2) % #Lore.TABS + 1, 1)
	elseif k == K.D or k == K.Right or k == K.DPadRight or k == K.ButtonR1 then MK.sound(MK.SND.hover, 0.2) pick(tab % #Lore.TABS + 1, 1)
	elseif k == K.W or k == K.Up or k == K.DPadUp then MK.sound(MK.SND.hover, 0.15) pick(tab, (sel - 2) % #Lore.TABS[tab].list + 1)
	elseif k == K.S or k == K.Down or k == K.DPadDown then MK.sound(MK.SND.hover, 0.15) pick(tab, sel % #Lore.TABS[tab].list + 1) end
end)
for _, a in ipairs({ "FilesFound", "RoadFiles" }) do player:GetAttributeChangedSignal(a):Connect(function() if open or inHub then draw() end end) end
function _G.LoreEmbed(f)
	if f then
		if open then setOpen(false) end
		inHub = true
		warm()
		book.Parent, book.Position = f, UDim2.fromOffset(0, -152)
		pick(tab, sel)
	elseif inHub then
		inHub = false
		book.Parent, book.Position = scr, UDim2.new()
	end
end
_G.OpenLore = function(cb) setOpen(true, cb) end

-- (tab 1) Jan 1 2027

-- (flags 1) Jan 1 2027
