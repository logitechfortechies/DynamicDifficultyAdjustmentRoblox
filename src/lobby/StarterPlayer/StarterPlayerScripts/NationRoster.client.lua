--!nocheck
-- NationRoster (LocalScript, lobby, Dec 25 2026): pick your nation and your class. The same cards as the WAR mode (ClassKit).
-- Opens from the Duty Roster board at the Barracks (prompt attribute RosterBoard) and from anywhere with _G.OpenDutyRoster().
-- The CLASS tab of the operations screen shows the same board: _G.DutyRosterEmbed(frame) puts it there, _G.DutyRosterEmbed(nil) takes it back.
--   A / D or Q / E   the nation        1 - 7 or a click   the class        F   the uniform on or off        P, Backspace   leave
local RS, Players, UIS, PPS = game:GetService("ReplicatedStorage"), game:GetService("Players"), game:GetService("UserInputService"), game:GetService("ProximityPromptService")
local player = Players.LocalPlayer
local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
if require(Modules:WaitForChild("PlaceConfig")).isMatch() then return end
local MK = require(Modules:WaitForChild("MenuKit"))
local Kit = require(Modules:WaitForChild("ClassKit"))
local R = require(Modules:WaitForChild("RoleData"))
local Perk = require(Modules:WaitForChild("NationPerk"))
local Reg = require(Modules:WaitForChild("ItemRegistry"))
local request = HG:WaitForChild("Remotes"):WaitForChild("RosterRequest", 30)
if not request then return end
local C, OSW, W = MK.C, MK.oswald, Enum.FontWeight
local text, frame, new = MK.text, MK.frame, MK.new
local CX, RX = Enum.TextXAlignment.Center, Enum.TextXAlignment.Right
local function rank() return tonumber(player:GetAttribute("Rank")) or 1 end
local function mine() return R.resolve(player:GetAttribute("Role")) or R.DEFAULT end

local gui, scr = MK.screen("NationRoster", 58)
gui.Enabled = false
frame(gui, { Name = "Dim", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.INK, BackgroundTransparency = 0.1, ZIndex = 1 })
MK.title(scr, "Choose your class", "Who you are out there: on the Highway and in the Ward.")
local body = frame(scr, { Name = "Board", Size = UDim2.fromOffset(1920, 1080), BackgroundTransparency = 1, ZIndex = 2 }) -- everything under the title
local hub = nil -- the tab of the operations screen that holds the board now
local TOP = 226
local open, nation, sel, board = false, "Sakura", 1, nil

---------------------------------------------------------------------- the nations
local tabs = {}
local TW, GAP = 226, 6
for i, key in ipairs(R.CLASS_ORDER) do
	local n = R.CLASSES[key]
	local b = new("TextButton", { Name = key, Text = "", AutoButtonColor = false, BorderSizePixel = 0, Position = UDim2.fromOffset(150 + (i - 1) * (TW + GAP), 160), Size = UDim2.fromOffset(TW, 52), BackgroundColor3 = C.PANEL, BackgroundTransparency = 0.25, ZIndex = 4, Parent = body })
	local st = MK.stroke(b, C.BONE, 0.85, 1.5)
	local em = Kit.emblem(key)
	if em ~= "" then new("ImageLabel", { BackgroundTransparency = 1, Image = em, Position = UDim2.fromOffset(8, 6), Size = UDim2.fromOffset(40, 40), ScaleType = Enum.ScaleType.Fit, ZIndex = 5, Parent = b })
	else text(b, "\u{591C}", { size = 28, color = C.SOFT, x = CX, sz = UDim2.fromOffset(40, 40), pos = UDim2.fromOffset(8, 6), z = 5 }) end
	local t = text(b, n.short == "GREAT" and "GREAT NATION" or n.short == "DRAGON" and "DRAGON NATION" or n.short == "JADE" and "JADE ISLAND" or n.short == "UNION" and "THE UNION" or n.short == "NOOBIAN" and "THE NOOBIANS" or n.short, { font = OSW(W.Bold), size = 20, sz = UDim2.fromOffset(168, 52), pos = UDim2.fromOffset(56, 0), z = 5 })
	local dot = frame(b, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = C.AMBER, ZIndex = 6, Visible = false })
	tabs[i] = { key = key, b = b, st = st, t = t, dot = dot }
end

---------------------------------------------------------------------- the cards
local cards = {}
for i = 1, 7 do cards[i] = Kit.card(body, i, TOP) end
local side = Kit.nation(body, TOP)
local suit = new("TextButton", { Name = "Uniform", Text = "", AutoButtonColor = false, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.fromOffset(240, 36), BackgroundColor3 = C.PANEL, BackgroundTransparency = 0.1, ZIndex = 6, Parent = side.f })
MK.stroke(suit, C.BONE, 0.7, 1)
local suitT = text(suit, "", { font = OSW(W.Bold), size = 18, x = CX, sz = UDim2.fromScale(1, 1), z = 7 })
local foot = text(body, "[A] [D]  NATION     \u{00B7}     [1] - [7]  CLASS     \u{00B7}     [F]  UNIFORM     \u{00B7}     [BACKSPACE]  LEAVE", { font = OSW(W.Medium), size = 20, color = C.DIM, sz = UDim2.fromOffset(1000, 28), pos = UDim2.fromOffset(150, 966), z = 4 })
local serve = text(body, "", { font = OSW(W.Bold), size = 22, color = C.AMBER, x = RX, sz = UDim2.fromOffset(800, 28), pos = UDim2.fromOffset(1770, 966), anchor = Vector2.new(1, 0), z = 4 })
local close = new("TextButton", { Name = "Leave", Text = "", BackgroundTransparency = 1, Position = UDim2.fromOffset(700, 960), Size = UDim2.fromOffset(300, 40), ZIndex = 8, Parent = scr })

local asked = {}
local function refresh()
	if not open then return end
	local n = R.CLASSES[nation]
	local my = mine()
	local all = player:GetAttribute("ClassesUnlocked") == true
	for _, t in ipairs(tabs) do
		local on = t.key == nation
		t.st.Color, t.st.Transparency, t.st.Thickness = on and C.ACCENT or C.BONE, on and 0 or 0.85, on and 2.5 or 1.5
		t.t.TextColor3 = on and C.BONE or C.SOFT
		t.dot.Visible = R.ROLES[my] ~= nil and R.ROLES[my].nation == t.key
	end
	for i, c in ipairs(cards) do
		local id = n.roles[i]
		local r = id and R.ROLES[id]
		if not r then c.set(nil) continue end
		local g = Reg.get(R.gunOf(id, Reg.get) or "")
		local gear = {}
		if g then gear[1] = g.name end
		for _, x in ipairs(r.army and R.moreOf(id, Reg.get) or {}) do local d = Reg.get(x) if d and x ~= require(Modules:WaitForChild("WarConfig")).item(r.army, "pistol", Reg.get) then gear[#gear + 1] = d.name end end
		for _, e in ipairs(r.issue) do
			local d = Reg.get(e[1])
			if d and not e[1]:find("^Ammo") and e[1] ~= "Round84" and (e[1] ~= "HealthInjector" or e[2] > 2 or not r.army) then gear[#gear + 1] = (e[2] > 1 and e[2] .. "x " or "") .. d.name end
		end
		local shut = not R.unlocked(id, rank(), all)
		c.set({ name = r.name, line = r.line, gun = g, gear = table.concat(gear, "   \u{00B7}   "), bonus = r.bonus, use = #r.use > 0 and r.use or r.own, acts = r.acts, army = r.army, look = r.look, own = not r.army, prop = r.prop,
			on = id == my, locked = shut and ("RANK %d"):format(r.rank) or nil })
	end
	local pn, pl = Perk.words(nation)
	side.set({ key = nation, name = n.name, perk = pn, perkLine = pl, line = n.line })
	suit.Visible = n.army == true
	suitT.Text = "UNIFORM  " .. (player:GetAttribute("UniformOn") ~= false and "ON" or "OFF")
	local r = R.ROLES[my]
	serve.Text = r and ("YOU SERVE AS  " .. r.full) or ""
end
local function pickNation(key)
	nation = key
	refresh()
	if not asked[key] then -- the people of this nation come once
		asked[key] = true
		task.spawn(function()
			pcall(function() request:InvokeServer("looks", key) end)
			for i = 1, 40 do task.wait(i < 12 and 0.2 or 0.4) if nation == key and open then refresh() end end
		end)
	end
end
local function step(d)
	local i = table.find(R.CLASS_ORDER, nation) or 1
	MK.sound(MK.SND.hover or MK.SND.click, 0.2)
	pickNation(R.CLASS_ORDER[(i - 1 + d) % #R.CLASS_ORDER + 1])
end
local busy = false
local function serveAs(i)
	local id = R.CLASSES[nation].roles[i]
	local r = id and R.ROLES[id]
	if not r or busy then return end
	if not R.unlocked(id, rank(), player:GetAttribute("ClassesUnlocked") == true) then
		MK.sound(MK.SND.deny or MK.SND.click, 0.3)
		serve.Text = ("%s OPENS AT SURVIVOR RANK %d"):format(r.name, r.rank)
		return
	end
	if id == mine() then return end
	busy = true
	MK.sound(MK.SND.confirm or MK.SND.click, 0.35)
	local ok, res, msg = pcall(function() return request:InvokeServer("role", id) end)
	busy = false
	task.wait(0.05)
	refresh()
	if not (ok and res) then serve.Text = tostring(msg or "TRY AGAIN"):upper() end
end
local function setOpen(on, part)
	if open == on or hub then return end
	if on and not MK.canOpen() then return end
	open, board = on, part
	gui.Enabled = on
	if on then
		MK.pushFocus("NationRoster")
		MK.sound(MK.SND.click, 0.3)
		local r = R.ROLES[mine()]
		pickNation(r and r.nation or "Sakura")
	else MK.popFocus("NationRoster") end
end
for _, t in ipairs(tabs) do t.b.Activated:Connect(function() if nation ~= t.key then MK.sound(MK.SND.click, 0.25) pickNation(t.key) end end) end
for i, c in ipairs(cards) do c.btn.Activated:Connect(function() serveAs(i) end) end
local function flip()
	if not R.CLASSES[nation].army then return end
	MK.sound(MK.SND.click, 0.25)
	pcall(function() request:InvokeServer("uniform", player:GetAttribute("UniformOn") == false) end)
	refresh()
end
suit.Activated:Connect(flip)
close.Activated:Connect(function() setOpen(false) end)
for _, a in ipairs({ "Role", "Rank", "UniformOn", "ClassesUnlocked" }) do player:GetAttributeChangedSignal(a):Connect(refresh) end

local NUM = { One = 1, Two = 2, Three = 3, Four = 4, Five = 5, Six = 6, Seven = 7 }
UIS.InputBegan:Connect(function(input)
	if not open or UIS:GetFocusedTextBox() or _G.HUB_CHAT_TYPING then return end
	local k = input.KeyCode
	if NUM[k.Name] then serveAs(NUM[k.Name])
	elseif k == Enum.KeyCode.A or k == Enum.KeyCode.Q or k == Enum.KeyCode.Left or k == Enum.KeyCode.ButtonL1 then step(-1)
	elseif k == Enum.KeyCode.D or k == Enum.KeyCode.E or k == Enum.KeyCode.Right or k == Enum.KeyCode.ButtonR1 then step(1)
	elseif k == Enum.KeyCode.F or k == Enum.KeyCode.ButtonY then flip()
	elseif not hub and (k == Enum.KeyCode.Backspace or k == Enum.KeyCode.Escape or k == Enum.KeyCode.P or k == Enum.KeyCode.ButtonB) then setOpen(false) end
end)
_G.OpenDutyRoster = function() setOpen(true, nil) end
_G.DutyRosterEmbed = function(f)
	if f == hub then return end
	if f and open and not hub then setOpen(false) end
	hub, open, board = f, f ~= nil, nil
	body.Parent = f or scr
	body.Position = UDim2.fromOffset(0, f and -152 or 0)
	foot.Visible, close.Visible = f == nil, f == nil
	if f then
		if not f:FindFirstChild("Title") then text(f, MK.track("CHOOSE YOUR CLASS"), { font = OSW(W.Bold), size = 44, sz = UDim2.fromOffset(900, 54), pos = UDim2.fromOffset(40, -66), z = 3, name = "Title" }) end
		local r = R.ROLES[mine()]
		pickNation(r and r.nation or "Sakura")
	end
end
PPS.PromptTriggered:Connect(function(prompt) if prompt:GetAttribute("RosterBoard") == true then task.wait() setOpen(true, prompt.Parent) end end)
task.spawn(function()
	while true do
		task.wait(0.4)
		if open and not hub then
			local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if _G.MENU_OPEN == true or player:GetAttribute("InGame") == true or (r and board and board:IsA("BasePart") and (r.Position - board.Position).Magnitude > 18) then setOpen(false) end
		end
	end
end)

-- (kit 1) Dec 26 2026

-- (chat 1) Dec 26 2026
