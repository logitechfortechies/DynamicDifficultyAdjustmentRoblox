--!nocheck
-- LobbyPvPClient (Sanctuary, Dec 24 2026): the combat simulation's terminal and its small HUD, in the same kit as every other screen (MenuKit).
-- Left: where. Middle: who you fight and how. Right: who else is here, and duels. One red button. M opens it while you are inside.
local RS, Players, TweenService, UIS = game:GetService("ReplicatedStorage"), game:GetService("Players"), game:GetService("TweenService"), game:GetService("UserInputService")
local player = Players.LocalPlayer
local HG = RS:WaitForChild("HorrorGame")
local Modules, Remotes = HG:WaitForChild("Modules"), HG:WaitForChild("Remotes")
if not require(Modules:WaitForChild("PlaceConfig")).isLobby() then return end
local Terrains = require(Modules:WaitForChild("CombatSimTerrains"))
local MK = require(Modules:WaitForChild("MenuKit"))
local KeyCapUI = require(Modules:WaitForChild("KeyCapUI"))
local pvpRemote = Remotes:WaitForChild("LobbyPvPEvent", 20)
if not pvpRemote then return end
local playerGui = player:WaitForChild("PlayerGui")
local C, OSW, W = MK.C, MK.oswald, Enum.FontWeight
local text, frame, new = MK.text, MK.frame, MK.new
local function send(t) pvpRemote:FireServer(t) end

local cur = { inPvP = false, stats = {}, cfg = { terrain = "SHRINE", zombieCount = 0, zombieMode = "MIXED", humanCount = 0, humanMode = "SDF", vehicleCount = 2, autoRespawn = true, pvpPlayers = true },
	liveZombies = 0, liveHumans = 0, liveVehicles = 0, leaderboard = {} }
local rule = "ALL"
local open = false

------------------------------------------------------------------ HUD: only while you are inside
local hud = new("ScreenGui", { Name = "LobbyPvPHud", ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 18, Parent = playerGui })
local hroot = frame(hud, { Name = "Root", Size = UDim2.fromOffset(1920, 1080), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), BackgroundTransparency = 1 })
local hscale = new("UIScale", { Parent = hroot })
local cam = workspace.CurrentCamera
local function rescale() hscale.Scale = math.min(cam.ViewportSize.X / 1920, cam.ViewportSize.Y / 1080) end
rescale()
cam:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)

local bar = frame(hroot, { Name = "Bar", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 84), Size = UDim2.fromOffset(620, 74), BackgroundColor3 = C.INK, BackgroundTransparency = 0.25, Visible = false })
frame(bar, { Position = UDim2.fromOffset(16, 14), Size = UDim2.fromOffset(3, 18), BackgroundColor3 = C.ACCENT })
local barTitle = text(bar, "", { font = OSW(W.Bold), size = 20, sz = UDim2.fromOffset(430, 24), pos = UDim2.fromOffset(30, 11) })
local barLine = text(bar, "", { size = 18, color = C.SOFT, sz = UDim2.fromOffset(560, 24), pos = UDim2.fromOffset(30, 39), rich = true })
local mHint = KeyCapUI.hint(bar, "M", "Set up", 28)
mHint.AnchorPoint, mHint.Position = Vector2.new(1, 0), UDim2.new(1, -16, 0, 10)
local opp = frame(hroot, { Name = "Opponent", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 164), Size = UDim2.fromOffset(620, 40), BackgroundColor3 = C.INK, BackgroundTransparency = 0.25, Visible = false })
local oppName = text(opp, "", { font = OSW(W.Medium), size = 18, sz = UDim2.fromOffset(560, 22), pos = UDim2.fromOffset(30, 5) })
local oppTrack = frame(opp, { Position = UDim2.fromOffset(30, 30), Size = UDim2.fromOffset(574, 3), BackgroundColor3 = C.FAINT })
local oppFill = frame(oppTrack, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.ACCENT })

local banner = text(hroot, "", { font = OSW(W.Bold), size = 46, x = Enum.TextXAlignment.Center, sz = UDim2.fromOffset(1400, 70), pos = UDim2.new(0.5, 0, 0, 280), anchor = Vector2.new(0.5, 0.5) })
banner.Visible = false
new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.35, Thickness = 1.5, Parent = banner })
local tok = 0
local function showBanner(t, col, dur, size)
	tok += 1
	local mine = tok
	banner.Text, banner.TextColor3, banner.TextSize, banner.TextTransparency, banner.UIStroke.Transparency, banner.Visible = MK.track(t:upper()), col or C.BONE, size or 40, 0, 0.35, true
	task.delay(dur or 2, function()
		if tok ~= mine then return end
		MK.tween(banner, 0.4, { TextTransparency = 1 })
		MK.tween(banner.UIStroke, 0.4, { Transparency = 1 })
		task.wait(0.45)
		if tok == mine then banner.Visible = false end
	end)
end

local feed = frame(hroot, { Name = "Feed", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(1896, 340), Size = UDim2.fromOffset(420, 200), BackgroundTransparency = 1 })
new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4), HorizontalAlignment = Enum.HorizontalAlignment.Right, Parent = feed })
local seq = 0
local function pushFeed(a, w, v, streak)
	if not cur.inPvP then return end
	seq += 1
	local row = text(feed, ("%s   <font color=\"#B4B0A8\">%s</font>   %s%s"):format(tostring(a), tostring(w), tostring(v), streak and streak >= 2 and ('   <font color="#CEAE74">\u{00D7}%d</font>'):format(streak) or ""),
		{ size = 18, x = Enum.TextXAlignment.Right, sz = UDim2.fromOffset(420, 26), rich = true })
	row.LayoutOrder = -seq
	new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.5, Parent = row })
	for _, ch in ipairs(feed:GetChildren()) do if ch:IsA("TextLabel") and ch.LayoutOrder > -seq + 4 then ch:Destroy() end end
	task.delay(5, function()
		if not row.Parent then return end
		MK.tween(row, 0.4, { TextTransparency = 1 })
		task.wait(0.45)
		row:Destroy()
	end)
end

-- somebody wants a duel
local inv = frame(hroot, { Name = "DuelInvite", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, 880), Size = UDim2.fromOffset(560, 150), BackgroundColor3 = C.INK, BackgroundTransparency = 0.1, Visible = false })
frame(inv, { Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = C.ACCENT })
text(inv, MK.track("DUEL"), { font = OSW(W.Bold), size = 26, sz = UDim2.fromOffset(300, 32), pos = UDim2.fromOffset(24, 12) })
local invLine = text(inv, "", { size = 20, color = C.SOFT, sz = UDim2.fromOffset(520, 26), pos = UDim2.fromOffset(24, 46) })
local yes = MK.primary(inv, "Accept", { key = "Y", size = 22, sz = UDim2.fromOffset(250, 50), pos = UDim2.fromOffset(24, 86) })
local no = MK.primary(inv, "Not now", { key = "N", plain = true, size = 22, sz = UDim2.fromOffset(250, 50), pos = UDim2.fromOffset(286, 86) })
local function answer(a) if inv.Visible then inv.Visible = false send({ action = "respondInvite", accept = a }) end end
yes.Activated:Connect(function() answer(true) end)
no.Activated:Connect(function() answer(false) end)

------------------------------------------------------------------ the terminal
local gui, root = MK.screen("SimTerminal", 60)
frame(gui, { Name = "Dim", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.INK, BackgroundTransparency = 0.12, ZIndex = 1 })
MK.title(root, "Combat simulation", "Nothing you use in here is lost.")
local function head(t, x, y, w) text(root, MK.track(t), { font = OSW(W.Medium), size = 18, color = C.SOFT, sz = UDim2.fromOffset(w or 500, 24), pos = UDim2.fromOffset(x, y), z = 4 }) end
local X1, X2, X3, Y0 = 150, 740, 1330, 190

-- where
head("WHERE", X1, Y0)
local maps = {}
for i, id in ipairs(Terrains.ORDER) do
	local m = Terrains.META[id]
	local b = new("TextButton", { Name = id, Text = "", AutoButtonColor = false, BorderSizePixel = 0, Position = UDim2.fromOffset(X1, Y0 + 34 + (i - 1) * 98), Size = UDim2.fromOffset(550, 88), ZIndex = 4, Parent = root })
	local st = MK.stroke(b, C.BONE, 0.9)
	text(b, m.name, { font = OSW(W.Bold), size = 24, sz = UDim2.fromOffset(500, 30), pos = UDim2.fromOffset(24, 14), z = 5 })
	text(b, m.desc, { size = 18, color = C.SOFT, sz = UDim2.fromOffset(500, 24), pos = UDim2.fromOffset(24, 48), z = 5 })
	maps[id] = { b = b, s = st }
	b.Activated:Connect(function() MK.sound(MK.SND.click, 0.25) send({ action = "setTerrain", terrain = id }) end)
end

-- a row of choices
local function chips(y, items, pick, w)
	local out, n = {}, #items
	w = w or 550
	local cw = (w - (n - 1) * 8) / n
	for i, it in ipairs(items) do
		local b = MK.button(root, it[2], { name = tostring(it[1]), font = OSW(W.Medium), size = 19, sz = UDim2.fromOffset(cw, 46), pos = UDim2.fromOffset(X2 + (i - 1) * (cw + 8), y), z = 4 })
		out[it[1]] = { b = b, s = MK.stroke(b, C.BONE, 0.9) }
		b.Activated:Connect(function() MK.sound(MK.SND.click, 0.25) pick(it[1]) end)
	end
	return out
end
local COUNT = { { 0, "NONE" }, { 2, "2" }, { 4, "4" }, { 6, "6" }, { 8, "8" } }
head("THE INFECTED", X2, Y0)
local zc = chips(Y0 + 34, COUNT, function(v) send({ action = "configureSim", zombieCount = v }) end)
local zm = chips(Y0 + 88, { { "MIXED", "MIXED" }, { "SHAMBLER", "WALKERS" }, { "RUNNER", "RUNNERS" }, { "BRUTE", "BRUTES" } }, function(v) send({ action = "configureSim", zombieMode = v }) end)
head("SOLDIERS", X2, Y0 + 156)
local hc = chips(Y0 + 190, COUNT, function(v) send({ action = "configureSim", humanCount = v }) end)
local hm = chips(Y0 + 244, { { "SDF", "ARMY" }, { "KOBAN", "POLICE" }, { "SHRINE", "SHRINE" }, { "ALL", "EVERYBODY" } }, function(v) send({ action = "configureSim", humanMode = v }) end)
head("WHAT YOU MAY USE", X2, Y0 + 312)
local rl = chips(Y0 + 346, { { "ALL", "EVERYTHING" }, { "GUNS", "GUNS" }, { "SPELLS", "SPELLS" }, { "MELEE", "BLADES" } }, function(v) rule = v send({ action = "setRule", rule = v }) end)
head("TRUCKS", X2, Y0 + 414)
local vc = chips(Y0 + 448, { { 0, "NONE" }, { 1, "1" }, { 2, "2" }, { 4, "4" } }, function(v) send({ action = "configureSim", vehicleCount = v }) end, 362)
local again = MK.primary(root, "Bring back", { plain = true, size = 19, sz = UDim2.fromOffset(180, 46), pos = UDim2.fromOffset(X2 + 370, Y0 + 448), z = 4 })
again.Activated:Connect(function() MK.sound(MK.SND.click, 0.25) send({ action = "respawnVehicles" }) end)

-- on / off lines
local function switch(y, label, fn)
	local r = frame(root, { Position = UDim2.fromOffset(X2, y), Size = UDim2.fromOffset(550, 48), BackgroundColor3 = C.PANEL, BackgroundTransparency = 0.35, ZIndex = 3 })
	text(r, label, { size = 20, sz = UDim2.fromOffset(380, 48), pos = UDim2.fromOffset(18, 0), z = 4 })
	local b = MK.button(r, "", { font = OSW(W.Medium), size = 18, sz = UDim2.fromOffset(130, 34), pos = UDim2.new(1, -7, 0.5, 0), anchor = Vector2.new(1, 0.5), z = 5 })
	b.Activated:Connect(function() MK.sound(MK.SND.click, 0.25) fn() end)
	return b
end
local swP = switch(Y0 + 520, "Other players are enemies", function() send({ action = "configureSim", pvpPlayers = not (cur.cfg.pvpPlayers ~= false) }) end)
local swR = switch(Y0 + 576, "The dead come back by themselves", function() send({ action = "configureSim", autoRespawn = not (cur.cfg.autoRespawn ~= false) }) end)

-- who else is here
head("WHO IS HERE", X3, Y0, 440)
local list = new("ScrollingFrame", { Position = UDim2.fromOffset(X3, Y0 + 34), Size = UDim2.fromOffset(440, 480), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = C.LINE,
	CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 4, Parent = root })
new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
local clear = MK.primary(root, "Clear them all", { plain = true, size = 20, sz = UDim2.fromOffset(440, 48), pos = UDim2.fromOffset(X3, Y0 + 576), z = 4 })
clear.Activated:Connect(function() MK.sound(MK.SND.click, 0.25) send({ action = "clearHostiles" }) end)

local go, goLabel = MK.primary(root, "Go in", { key = "Enter", size = 34, sz = UDim2.fromOffset(440, 84), pos = UDim2.fromOffset(X3, 860), z = 4 })
local leave = MK.primary(root, "Leave the simulation", { plain = true, size = 22, sz = UDim2.fromOffset(550, 84), pos = UDim2.fromOffset(X2, 860), z = 4 })

local function blocked()
	local mg = playerGui:FindFirstChild("MainMenuGui")
	if mg and mg:IsA("ScreenGui") and mg.Enabled then return true end
	return _G.MENU_OPEN == true or _G.HUB_OPEN == true or player:GetAttribute("InRoulette") == true or player:GetAttribute("InGame") == true
end
local function setOpen(on)
	if on and (blocked() or not MK.canOpen()) then return end
	if on == open then return end
	open = on
	gui.Enabled = on
	MK.blur("SimTerminal", on)
	if on then MK.pushFocus("SimTerminal") else MK.popFocus("SimTerminal") end
end
MK.footer(root, {}, function() setOpen(false) end)

local function light(map, key) for id, c in pairs(map) do
	local on = id == key
	c.b.BackgroundColor3 = on and C.ACCENT_DEEP or C.PANEL
	c.b.BackgroundTransparency = on and 0 or 0.35
	c.b.TextColor3 = on and C.BONE or C.SOFT
	c.s.Color, c.s.Transparency = on and C.ACCENT_HI or C.BONE, on and 0.4 or 0.9
end end
local function sw(b, on) b.Text = on and "YES" or "NO" b.BackgroundColor3 = on and C.ACCENT_DEEP or C.BTN b.TextColor3 = on and C.BONE or C.SOFT end
local shown
local function refresh()
	local cfg = cur.cfg or {}
	for id, m in pairs(maps) do MK.row(m.b, m.s, id == (cfg.terrain or "SHRINE")) end
	light(vc, cfg.vehicleCount or 0) light(zm, cfg.zombieMode or "MIXED") light(zc, cfg.zombieCount or 0) light(hm, cfg.humanMode or "SDF") light(hc, cfg.humanCount or 0) light(rl, rule)
	sw(swP, cfg.pvpPlayers ~= false) sw(swR, cfg.autoRespawn ~= false)
	goLabel.Text = MK.track(cur.inPvP and "BACK TO IT" or "GO IN")
	leave.Visible = cur.inPvP == true
	local sig = {}
	for _, r in ipairs(cur.leaderboard or {}) do table.insert(sig, ("%s/%s/%s/%s"):format(r.userId, r.kos, r.bestStreak, tostring(r.inPvP))) end
	sig = table.concat(sig, "|")
	if sig == shown then return end -- the list is only drawn again when it changed
	shown = sig
	for _, ch in ipairs(list:GetChildren()) do if ch:IsA("Frame") then ch:Destroy() end end
	for i, r in ipairs(cur.leaderboard or {}) do
		local me = r.userId == player.UserId
		local row = frame(list, { Size = UDim2.new(1, -8, 0, 68), BackgroundColor3 = me and C.ROW_ON or C.PANEL, BackgroundTransparency = me and 0 or 0.35, LayoutOrder = i, ZIndex = 4 })
		text(row, tostring(r.name), { font = OSW(W.Medium), size = 21, sz = UDim2.fromOffset(270, 26), pos = UDim2.fromOffset(16, 10), z = 5 }).TextTruncate = Enum.TextTruncate.AtEnd
		text(row, ("%d kills   \u{00B7}   best run %d%s"):format(r.kos or 0, r.bestStreak or 0, r.inPvP and "   \u{00B7}   inside" or ""), { size = 17, color = C.SOFT, sz = UDim2.fromOffset(300, 22), pos = UDim2.fromOffset(16, 37), z = 5 })
		if not me then
			local d = MK.primary(row, "Duel", { size = 19, sz = UDim2.fromOffset(104, 42), pos = UDim2.new(1, -12, 0.5, 0), anchor = Vector2.new(1, 0.5), z = 6 })
			d.Activated:Connect(function() send({ action = "challenge", targetUserId = r.userId, rule = rule }) setOpen(false) end)
		end
	end
end

local function refreshHud()
	local b = blocked()
	hud.Enabled = not b
	if b and open then setOpen(false) end
	local inside = cur.inPvP == true
	bar.Visible = inside and not open
	if inside then
		local m = Terrains.META[cur.cfg and cur.cfg.terrain or "SHRINE"] or Terrains.META.SHRINE
		barTitle.Text = MK.track(cur.duel and ("DUEL  %d : %d"):format(cur.duel.myScore or 0, cur.duel.oppScore or 0) or m.name)
		local s = cur.stats or {}
		local parts = { ("Kills <font color=\"#E8E0D2\">%d</font>"):format(s.kos or 0) }
		if (s.streak or 0) > 1 then table.insert(parts, ("In a row <font color=\"#CEAE74\">%d</font>"):format(s.streak)) end
		if (cur.liveZombies or 0) > 0 then table.insert(parts, ("Infected <font color=\"#E8E0D2\">%d</font>"):format(cur.liveZombies)) end
		if (cur.liveHumans or 0) > 0 then table.insert(parts, ("Soldiers <font color=\"#E8E0D2\">%d</font>"):format(cur.liveHumans)) end
		barLine.Text = table.concat(parts, "      ")
	end
	opp.Visible = inside and cur.duel ~= nil and not open
	if opp.Visible then
		oppName.Text = tostring(cur.duel.name or "")
		oppFill.Size = UDim2.fromScale(math.clamp((cur.duel.hp or 0) / math.max(1, cur.duel.maxHp or 100), 0, 1), 1)
	end
	if open then refresh() end
end

local function goIn() setOpen(false) if not cur.inPvP then send({ action = "enterArena" }) end end
go.Activated:Connect(goIn)
leave.Activated:Connect(function() setOpen(false) send({ action = "leaveArena" }) end)
UIS.InputBegan:Connect(function(input, gp)
	local k = input.KeyCode
	if inv.Visible and not open then
		if k == Enum.KeyCode.Y then return answer(true) elseif k == Enum.KeyCode.N then return answer(false) end
	end
	if open then
		if MK.isBack(k) or k == Enum.KeyCode.M then setOpen(false) elseif k == Enum.KeyCode.Return then goIn() end
		return
	end
	if not gp and k == Enum.KeyCode.M and cur.inPvP and not blocked() and os.clock() - (_G.OVERLAY_CLOSED_AT or 0) > 0.2 then send({ action = "openConsole" }) end
end)

pvpRemote.OnClientEvent:Connect(function(msg)
	if type(msg) ~= "table" then return end
	local k = msg.kind
	if k == "state" or k == "openConsole" then
		cur = msg
		cur.cfg = cur.cfg or {}
		if msg.rule then rule = msg.rule end
		if k == "openConsole" then setOpen(true) end
		refreshHud()
	elseif k == "killFeed" then pushFeed(msg.attacker, msg.weapon, msg.victim, msg.streak)
	elseif k == "koBanner" then showBanner(tostring(msg.text), msg.win and C.AMBER or C.RED, 2, 36)
	elseif k == "countdown" then
		if msg.count and msg.count > 0 then showBanner(("ROUND %d   \u{00B7}   %d"):format(msg.round or 1, msg.count), C.BONE, 0.9, 54) else showBanner("FIGHT", C.RED, 1.1, 60) end
	elseif k == "duelEnd" then showBanner(tostring(msg.winnerName) .. " WINS", C.AMBER, 3.2, 46)
	elseif k == "toast" then showBanner(tostring(msg.text or ""), C.BONE, 2.2, 28)
	elseif k == "invite" then
		invLine.Text = ("%s wants to fight you. First to three. %s."):format(tostring(msg.fromName), tostring(msg.ruleLabel or "Everything allowed"))
		inv.Visible = true
		local till = os.clock() + (msg.timeout or 20)
		inv:SetAttribute("Till", till)
		task.delay(msg.timeout or 20, function() if inv:GetAttribute("Till") == till then inv.Visible = false end end)
	end
end)
player:GetAttributeChangedSignal("InRoulette"):Connect(refreshHud)
player:GetAttributeChangedSignal("InPvP"):Connect(function() cur.inPvP = player:GetAttribute("InPvP") == true refreshHud() end)
task.spawn(function() while true do task.wait(0.5) refreshHud() end end)
-- (colours 1) (ui 2)
