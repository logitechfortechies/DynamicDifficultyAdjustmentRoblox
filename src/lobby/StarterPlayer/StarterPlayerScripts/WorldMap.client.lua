--!nocheck
-- WorldMap (LocalScript, lobby, Dec 25 2026): the map on the wall of the command center, close up. Opens at the wall, from the LORE page,
-- and from anywhere with _G.OpenWorldMap(whenClosed).
--   W / S  a country      drag or arrows  move      wheel, Q / E  closer      R  all of it      Backspace, Tab, Esc  back
local RS, Players, UIS, Run = game:GetService("ReplicatedStorage"), game:GetService("Players"), game:GetService("UserInputService"), game:GetService("RunService")
local PPS = game:GetService("ProximityPromptService")
local player = Players.LocalPlayer
local Modules = RS:WaitForChild("HorrorGame"):WaitForChild("Modules")
if require(Modules:WaitForChild("PlaceConfig")).isMatch() then return end
local MK, Lore, Emblems = require(Modules:WaitForChild("MenuKit")), require(Modules:WaitForChild("Lore")), require(Modules:WaitForChild("Emblems"))
local C, OSW, W = MK.C, MK.oswald, Enum.FontWeight
local text, frame, new = MK.text, MK.frame, MK.new
local MW, MH = 1200, 800 -- the window; the map is 3 : 2, so at 1 it fits
local CLOSEST = 4.5

local gui, scr = MK.screen("WorldMap", 217) -- over the LORE page
gui:SetAttribute("MenuOverlay", true)
frame(gui, { Name = "Dim", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.INK, ZIndex = 1 })
MK.title(scr, "World map", "Sakura Defense Force, map service.")

local win = frame(scr, { Name = "Window", Position = UDim2.fromOffset(150, 164), Size = UDim2.fromOffset(MW, MH), BackgroundColor3 = C.PANEL, ClipsDescendants = true, Active = true, ZIndex = 3 })
MK.stroke(win, C.BONE, 0.75, 1.5)
local sheet = frame(win, { Name = "Sheet", BackgroundTransparency = 1, Size = UDim2.fromOffset(MW, MH), ZIndex = 3 })
for i, id in ipairs(Lore.MAP.tiles) do
	local c, r = (i - 1) % 3, math.floor((i - 1) / 3)
	new("ImageLabel", { Name = "Tile" .. i, BackgroundTransparency = 1, Image = "rbxassetid://" .. id, Position = UDim2.fromScale(c / 3, r / 2), Size = UDim2.new(1 / 3, 1, 1 / 2, 1), ZIndex = 4, Parent = sheet })
end

-- the countries
local rows = {}
for i, n in ipairs(Lore.WORLD) do
	local b = new("TextButton", { Name = "Row" .. i, Text = "", AutoButtonColor = false, BorderSizePixel = 0, Position = UDim2.fromOffset(1374, 164 + (i - 1) * 54), Size = UDim2.fromOffset(396, 48), BackgroundColor3 = C.PANEL, ZIndex = 4, Parent = scr })
	local st = MK.stroke(b, C.BONE, 0.9, 1)
	local l = text(b, n.name, { font = OSW(W.Medium), size = 23, sz = UDim2.fromOffset(280, 48), pos = UDim2.fromOffset(n.key and 62 or 22, 0), z = 5 })
	if n.key then new("ImageLabel", { BackgroundTransparency = 1, Image = Emblems.ID[n.key] or "", ScaleType = Enum.ScaleType.Fit, Position = UDim2.fromOffset(16, 7), Size = UDim2.fromOffset(34, 34), ZIndex = 5, Parent = b }) end
	rows[i] = { b = b, st = st, l = l }
end
-- the one you picked
local card = frame(scr, { Name = "Card", Position = UDim2.fromOffset(1374, 556), Size = UDim2.fromOffset(396, 408), BackgroundColor3 = C.PANEL, BackgroundTransparency = 0.25, ZIndex = 3 })
MK.stroke(card, C.BONE, 0.85, 1.5)
local em = new("ImageLabel", { BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, Position = UDim2.fromOffset(20, 20), Size = UDim2.fromOffset(104, 104), ZIndex = 4, Parent = card })
local name = text(card, "", { font = OSW(W.Bold), size = 28, sz = UDim2.fromOffset(240, 36), z = 5 })
local side = text(card, "", { font = MK.typewriter(), size = 18, color = C.SOFT, sz = UDim2.fromOffset(240, 24), z = 5 })
local pips = {}
for i = 1, 3 do pips[i] = frame(card, { Size = UDim2.fromOffset(26, 5), Position = UDim2.fromOffset(142 + (i - 1) * 32, 90), BackgroundColor3 = C.ACCENT, ZIndex = 5 }) end
local power = text(card, "", { font = OSW(W.Bold), size = 19, sz = UDim2.fromOffset(240, 24), pos = UDim2.fromOffset(142, 100), z = 5 })
local capK = text(card, MK.track("CAPITAL"), { font = OSW(W.Medium), size = 16, color = C.DIM, sz = UDim2.fromOffset(120, 24), pos = UDim2.fromOffset(22, 146), z = 5 })
local capV = text(card, "", { font = OSW(W.Bold), size = 21, sz = UDim2.fromOffset(240, 26), pos = UDim2.fromOffset(142, 145), z = 5 })
local body = text(card, "", { size = 21, y = Enum.TextYAlignment.Top, wrap = true, sz = UDim2.fromOffset(352, 210), z = 5 })
body.LineHeight = 1.15

local open, sel, done = false, 1, nil
local u, v, z = 0.5, 0.5, 1 -- where the map is
local tu, tv, tz = 0.5, 0.5, 1 -- where it goes
local function clampTo()
	tz = math.clamp(tz, 1, CLOSEST)
	local h = 0.5 / tz
	tu, tv = math.clamp(tu, h, 1 - h), math.clamp(tv, h, 1 - h)
end
local function place()
	sheet.Size = UDim2.fromOffset(MW * z, MH * z)
	sheet.Position = UDim2.fromOffset(MW / 2 - u * MW * z, MH / 2 - v * MH * z)
end
local function pick(i, stay)
	sel = i
	local n = Lore.WORLD[i]
	for k, r in ipairs(rows) do MK.row(r.b, r.st, k == i) r.l.TextColor3 = k == i and C.BONE or C.SOFT end
	local has = n.key ~= nil
	em.Visible, power.Visible, capK.Visible, capV.Visible = has, has, has, has
	em.Image = has and Emblems.ID[n.key] or ""
	name.Text, side.Text, body.Text = MK.track(n.name:upper()), n.side or n.line or "", n.body
	name.Position, side.Position = UDim2.fromOffset(has and 142 or 22, 20), UDim2.fromOffset(has and 143 or 23, 56)
	body.Position = UDim2.fromOffset(22, has and 190 or 100)
	power.Text, capV.Text = n.power or "", n.capital or ""
	for k, p in ipairs(pips) do p.Visible = has p.BackgroundColor3 = k <= (n.pips or 0) and C.ACCENT or C.BONE p.BackgroundTransparency = k <= (n.pips or 0) and 0 or 0.8 end
	if not stay then tu, tv, tz = n.at[1], n.at[2], n.at[3] clampTo() end
end
for i, r in ipairs(rows) do
	r.b.MouseEnter:Connect(function() if sel ~= i then MK.sound(MK.SND.hover, 0.12) r.l.TextColor3 = C.BONE end end)
	r.b.MouseLeave:Connect(function() if sel ~= i then r.l.TextColor3 = C.SOFT end end)
	r.b.Activated:Connect(function() MK.sound(MK.SND.click, 0.22) pick(i) end)
end

local function px() return win.AbsoluteSize.X / MW end -- screen pixels for one of ours
-- closer, and the place under the mouse stays under the mouse
local function zoom(by, at)
	local old = tz
	tz = math.clamp(tz * by, 1, CLOSEST)
	if at then
		local k = px()
		local dx, dy = (at.X - win.AbsolutePosition.X) / k - MW / 2, (at.Y - win.AbsolutePosition.Y) / k - MH / 2
		tu += dx / MW * (1 / old - 1 / tz)
		tv += dy / MH * (1 / old - 1 / tz)
	end
	clampTo()
end
local drag
local fresh = false
win.InputBegan:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then drag = { i = i, at = i.Position, u = tu, v = tv } end
end)
UIS.InputChanged:Connect(function(i)
	if not open then return end
	if i.UserInputType == Enum.UserInputType.MouseWheel then
		local p = i.Position
		local a, s = win.AbsolutePosition, win.AbsoluteSize
		if p.X > a.X and p.Y > a.Y and p.X < a.X + s.X and p.Y < a.Y + s.Y then zoom(i.Position.Z > 0 and 1.25 or 0.8, p) end
	elseif drag and (i.UserInputType == Enum.UserInputType.MouseMovement or i == drag.i) then
		local d = i.Position - drag.at
		local k = px()
		tu, tv = drag.u - d.X / k / (MW * tz), drag.v - d.Y / k / (MH * tz)
		clampTo()
		u, v = tu, tv
	end
end)
UIS.InputEnded:Connect(function(i) if drag and (i == drag.i or i.UserInputType == Enum.UserInputType.MouseButton1) then drag = nil end end)
Run.RenderStepped:Connect(function(dt)
	if not open then return end
	local K = Enum.KeyCode
	local dx = (UIS:IsKeyDown(K.Right) and 1 or 0) - (UIS:IsKeyDown(K.Left) and 1 or 0)
	local dy = (UIS:IsKeyDown(K.Down) and 1 or 0) - (UIS:IsKeyDown(K.Up) and 1 or 0)
	if dx ~= 0 or dy ~= 0 then tu += dx * dt * 0.55 / tz tv += dy * dt * 0.75 / tz clampTo() end
	if not UIS:IsKeyDown(K.E) then fresh = false end -- E opened it
	if UIS:IsKeyDown(K.E) and not fresh then zoom(1 + dt * 1.4) elseif UIS:IsKeyDown(K.Q) then zoom(1 - dt * 1.2) end
	local f = 1 - math.exp(-dt * 7)
	u += (tu - u) * f v += (tv - v) * f z += (tz - z) * f
	place()
end)

local warmed = false
local function setOpen(on, cb)
	if on == open then return end
	open, _G.WORLD_MAP_OPEN = on, on
	gui.Enabled = on
	if on then
		if not warmed then
			warmed = true
			local l = sheet:GetChildren()
			task.spawn(function() pcall(function() game:GetService("ContentProvider"):PreloadAsync(l) end) end)
		end
		done, drag, fresh = cb, nil, true
		if not _G.MENU_OPEN then MK.pushFocus("WorldMap") end
		pick(1)
		u, v, z = tu, tv, tz
		place()
		MK.sound(MK.SND.click, 0.25)
	else
		MK.popFocus("WorldMap")
		MK.sound(MK.SND.click, 0.25)
		task.defer(function() _G.WORLD_MAP_OPEN = false end)
		local f = done
		done = nil
		if f then f() end
	end
end
MK.footer(scr, { { "W/S", "Country" }, { "Q/E", "Zoom" }, { "R", "All of it", function() pick(1) end } }, function() setOpen(false) end)
UIS.InputBegan:Connect(function(input)
	if not open then return end
	local k, K = input.KeyCode, Enum.KeyCode
	if MK.isBack(k) then _G.WORLD_MAP_OPEN = true setOpen(false) _G.WORLD_MAP_OPEN = true -- the page under it must not close with the same key
	elseif k == K.W or k == K.DPadUp then MK.sound(MK.SND.hover, 0.15) pick((sel - 2) % #rows + 1)
	elseif k == K.S or k == K.DPadDown then MK.sound(MK.SND.hover, 0.15) pick(sel % #rows + 1)
	elseif k == K.R or k == K.ButtonY then pick(1) end
end)
PPS.PromptTriggered:Connect(function(p) if p.Name == "WorldMapPrompt" and MK.canOpen() ~= false then setOpen(true) end end)
_G.OpenWorldMap = function(cb) setOpen(true, cb) end
