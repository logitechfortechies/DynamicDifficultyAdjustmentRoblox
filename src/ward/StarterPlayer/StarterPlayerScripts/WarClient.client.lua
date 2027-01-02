--!nocheck
-- WarClient (LocalScript, match places, Dec 25 2026): everything you see of the WAR mode. Same kit as every other screen (MenuKit).
-- Top: both armies, the places, the clock. In the world: the places and your own side. [P] classes. What your class can call is on the [Q] wheel (WeaponWheel, ItemHands).
local RS, Players, UIS, RunService, Debris, TS = game:GetService("ReplicatedStorage"), game:GetService("Players"), game:GetService("UserInputService"), game:GetService("RunService"), game:GetService("Debris"), game:GetService("TweenService")
local player = Players.LocalPlayer
local HG = RS:WaitForChild("HorrorGame")
local Modules, Remotes = HG:WaitForChild("Modules"), HG:WaitForChild("Remotes")
if not require(Modules:WaitForChild("PlaceConfig")).isMatch() then return end
local War = require(Modules:WaitForChild("WarConfig"))
local Perk = require(Modules:WaitForChild("NationPerk"))
while not War.on() do task.wait(0.5) end

local MK = require(Modules:WaitForChild("MenuKit"))
local KeyCapUI = require(Modules:WaitForChild("KeyCapUI"))
local Kit = require(Modules:WaitForChild("ClassKit")) -- cards, tools and effects, the same as the nation classes
local okE, Emblems = pcall(require, Modules:WaitForChild("Emblems", 10))
local C, OSW, W = MK.C, MK.oswald, Enum.FontWeight
local text, frame, new = MK.text, MK.frame, MK.new
local CX, LX, RX = Enum.TextXAlignment.Center, Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
local playerGui = player:WaitForChild("PlayerGui")
local feedRE, fxRE, actRE = Remotes:WaitForChild("WarFeed", 60), Remotes:WaitForChild("WarFx", 60), Remotes:WaitForChild("WarAction", 60)
if not feedRE or not fxRE or not actRE then return end
local map = workspace:WaitForChild("WarMap", 60)
local OURS, THEIRS, NOBODY = Color3.fromRGB(64, 156, 255), Color3.fromRGB(255, 66, 46), Color3.fromRGB(196, 190, 178)
local function now() return workspace:GetServerTimeNow() end
local function mine() return player:GetAttribute("WarSide") or 1 end
local function tone(side) return side == nil and NOBODY or side == 0 and NOBODY or side == mine() and OURS or THEIRS end
local function att(n, d) local v = workspace:GetAttribute(n) if v == nil then return d end return v end

-- the screens of the story modes stay away
local HIDE = { "ThreatHud", "ProgressHud", "ExtractionHud", "ObjectiveTracker", "CampaignHud", "OverseerHud", "OverseerGui", "SquadHud", "AirSupportHud", "BossHud", "HudLayout", "HudCanvas", "WeaponAbility" }
for _, n in ipairs({ "ThreatHud", "ProgressHud", "ExtractionHud", "ObjectiveTracker", "CampaignHud", "OverseerClient", "AirSupportClient", "BossHud", "LootBeaconClient", "InteractMarkers", "HeliDeployClient", "ExtractionVehicles", "ExtractionSignals", "HarvestClient", "ShrineMenu", "WardFiles", "SafeDial" }) do
	local s = player:FindFirstChild("PlayerScripts") and player.PlayerScripts:FindFirstChild(n)
	if s and s:IsA("LocalScript") then s.Enabled = false end
end
for _, n in ipairs({ "ExtractionFX" }) do local f = workspace:FindFirstChild(n) if f then f:Destroy() end end
task.spawn(function()
	while true do
		for _, n in ipairs(HIDE) do local g = playerGui:FindFirstChild(n) if g and g:IsA("ScreenGui") then g.Enabled = false end end
		local th = playerGui:FindFirstChild("TLN_Hud")
		for _, n in ipairs(th and { "NoiseMeter", "Contracts", "RankChip" } or {}) do local nm = th:FindFirstChild(n, true) if nm then nm.Visible = false end end
		task.wait(1)
	end
end)

---------------------------------------------------------------------- HUD
local hud = new("ScreenGui", { Name = "WarHud", ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 14, Parent = playerGui })
local root = frame(hud, { Name = "Root", Size = UDim2.fromOffset(1920, 1080), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), BackgroundTransparency = 1 })
local scale = new("UIScale", { Parent = root })
local cam = workspace.CurrentCamera
local function rescale() scale.Scale = math.min(cam.ViewportSize.X / 1920, cam.ViewportSize.Y / 1080) end
rescale()
cam:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)

local top = frame(root, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 22), Size = UDim2.fromOffset(900, 84), BackgroundTransparency = 1 })
local mid = frame(top, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(250, 78), BackgroundColor3 = C.INK, BackgroundTransparency = 0.25 })
local clock = text(mid, "", { font = OSW(W.Bold), size = 26, x = CX, sz = UDim2.new(1, 0, 0, 30), pos = UDim2.fromOffset(0, 4) })
local chips = {}
for i = 1, 4 do
	local f = frame(mid, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(0, 38), Size = UDim2.fromOffset(34, 32), BackgroundColor3 = C.PANEL, BackgroundTransparency = 0.1, ClipsDescendants = true })
	local fill = frame(f, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), BackgroundTransparency = 0.25 })
	local st = MK.stroke(f, NOBODY, 0.2, 1.5)
	local t = text(f, "", { font = OSW(W.Bold), size = 20, x = CX, sz = UDim2.fromScale(1, 1), z = 3 })
	chips[i] = { f = f, fill = fill, st = st, t = t }
end
local function sideCard(right)
	local f = frame(top, { AnchorPoint = Vector2.new(right and 1 or 0, 0), Position = UDim2.fromScale(right and 1 or 0, 0), Size = UDim2.fromOffset(312, 78), BackgroundColor3 = C.INK, BackgroundTransparency = 0.25 })
	local bar = frame(f, { AnchorPoint = Vector2.new(right and 1 or 0, 1), Position = UDim2.new(right and 1 or 0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = NOBODY })
	local ax = right and 1 or 0
	local im = {}
	for i = 1, 2 do im[i] = new("ImageLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(ax, 0.5), Position = UDim2.new(ax, (right and -1 or 1) * (10 + (i - 1) * 52), 0.5, -2), Size = UDim2.fromOffset(56, 56), ScaleType = Enum.ScaleType.Fit, Visible = false, Parent = f }) end
	local name = text(f, "", { font = OSW(W.Medium), size = 19, color = C.SOFT, x = right and RX or LX, sz = UDim2.fromOffset(236, 24), pos = UDim2.new(ax, (right and -1 or 1) * 74, 0, 8), anchor = Vector2.new(ax, 0) })
	local n = text(f, "", { font = OSW(W.Bold), size = 34, x = right and RX or LX, sz = UDim2.fromOffset(236, 38), pos = UDim2.new(ax, (right and -1 or 1) * 74, 0, 30), anchor = Vector2.new(ax, 0) })
	return { f = f, bar = bar, im = im, name = name, n = n, right = right }
end
local cards = { sideCard(false), sideCard(true) }
local job = text(root, "", { font = MK.typewriter(), size = 20, color = C.SOFT, x = CX, sz = UDim2.fromOffset(900, 26), pos = UDim2.new(0.5, 0, 0, 108), anchor = Vector2.new(0.5, 0) })
new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.45, Parent = job })

-- big line in the middle: Prompt, the same for every mode (Jan 2 2027)
local Prompt = require(Modules:WaitForChild("Prompt"))
local function say(a, b, col, dur)
	Prompt.say(a, b, col, dur)
end

local tell = Kit.note(root)

-- who got whom
local feed = frame(root, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(1896, 130), Size = UDim2.fromOffset(460, 200), BackgroundTransparency = 1 })
new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 3), HorizontalAlignment = Enum.HorizontalAlignment.Right, Parent = feed })
local seq = 0
local function hex(c) return ("#%02X%02X%02X"):format(math.floor(c.R * 255), math.floor(c.G * 255), math.floor(c.B * 255)) end
feedRE.OnClientEvent:Connect(function(a, as, v, vs)
	seq += 1
	local row = text(feed, ('<font color="%s">%s</font>   <font color="#8C887E">></font>   <font color="%s">%s</font>'):format(hex(tone(as)), tostring(a):gsub("[<>&]", ""), hex(tone(vs)), (tostring(v):gsub("[<>&]", ""))),
		{ font = OSW(W.Medium), size = 18, x = RX, sz = UDim2.fromOffset(460, 24), rich = true })
	row.LayoutOrder = -seq
	new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.5, Parent = row })
	for _, ch in ipairs(feed:GetChildren()) do if ch:IsA("TextLabel") and ch.LayoutOrder > -seq + 5 then ch:Destroy() end end
	Debris:AddItem(row, 6)
end)


---------------------------------------------------------------------- in the world
local marks = {}
local function mark(part)
	local bb = new("BillboardGui", { Name = "WarMark", AlwaysOnTop = true, Size = UDim2.fromOffset(120, 62), StudsOffsetWorldSpace = Vector3.new(0, 13, 0), LightInfluence = 0, MaxDistance = 900, Adornee = part, Parent = playerGui })
	local f = frame(bb, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(34, 34), BackgroundColor3 = C.INK, BackgroundTransparency = 0.25, ClipsDescendants = true })
	local fill = frame(f, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), BackgroundTransparency = 0.2 })
	local st = MK.stroke(f, NOBODY, 0, 2)
	local t = text(f, "", { font = OSW(W.Bold), size = 20, x = CX, sz = UDim2.fromScale(1, 1), z = 3 })
	local d = text(bb, "", { font = OSW(W.Medium), size = 15, x = CX, sz = UDim2.new(1, 0, 0, 20), pos = UDim2.fromOffset(0, 38) })
	new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.4, Parent = d })
	marks[part] = { bb = bb, fill = fill, st = st, t = t, d = d }
	return marks[part]
end
-- your own side carries a small arrow; enemy names are not for you
local tags = {}
local function tagFor(m, name)
	local head = m:FindFirstChild("Head")
	if not head then return end
	local bb = new("BillboardGui", { Name = "WarFriend", AlwaysOnTop = true, Size = UDim2.fromOffset(120, 26), StudsOffsetWorldSpace = Vector3.new(0, 2.4, 0), LightInfluence = 0, MaxDistance = 140, Adornee = head, Parent = playerGui })
	local t = text(bb, name, { font = OSW(W.Medium), size = 14, color = OURS, x = CX, sz = UDim2.fromScale(1, 1) })
	new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.4, Parent = t })
	tags[m] = bb
end
---------------------------------------------------------------------- the class screen
local gui, scr = MK.screen("WarClasses", 58)
gui.Enabled = false
frame(gui, { Name = "Dim", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.INK, BackgroundTransparency = 0.14, ZIndex = 1 })
MK.title(scr, "Choose your class", "Only for this battle. Your own gear stays home, safe.")
local info = text(scr, "", { size = 22, color = C.SOFT, sz = UDim2.fromOffset(1500, 30), pos = UDim2.fromOffset(150, 176), z = 4, rich = true })
info.Text = ('Hold <font color="#DCD6CA">[%s]</font> in the battle: the wheel has everything your class carries. What is <font color="#CEAE74">yellow</font> here only your class has.'):format(require(Modules:WaitForChild("Keybinds")).label("WeaponCycle"))
local clsCards = {}
local function recount() if gui.Enabled then for _, c in pairs(clsCards) do if c.count then pcall(c.count) end end end end
task.spawn(function() while true do task.wait(0.4) recount() end end)
workspace.AttributeChanged:Connect(function(n) if n:sub(1, 9) == "War_Taken" then recount() end end)
local Reg = require(Modules:WaitForChild("ItemRegistry"))
local Own = require(Modules:WaitForChild("Exclusives"))
local function gunName(id)
	return War.item(player:GetAttribute("WarArmy"), id, Reg.get) or id
end
local function setOpen(on)
	if gui.Enabled == on then return end
	gui.Enabled = on
	_G.OVERLAY_OPEN = on or nil
	if on then MK.pushFocus("WarClasses") else MK.popFocus("WarClasses") end
	if on then for _, c in pairs(clsCards) do c.refresh() end end
end
local function gunDamage(key) -- "AK-12  60 damage"
	local g = War.GUNS[gunName(key) or ""]
	return g and ("  %d damage"):format(g.damage) or nil
end
for i, id in ipairs(War.CLASS_ORDER) do
	local k = War.CLASSES[id]
	local card = Kit.card(scr, i, 226)
	clsCards[id] = { refresh = function()
		local army = player:GetAttribute("WarArmy")
		local t = {}
		for _, e in ipairs(k.gear) do
			local own = Own.war(player, id, e[1], War.PACT[army or ""]) -- a gun that is yours alone
			local r = Reg.get(own or gunName(e[1]))
			if r and not e[1]:find("^ammo:") and not (e[1] == "Grenade" and (e[2] or 1) == 1) and e[1] ~= "pistol" and e[1] ~= "CombatKnife" and e[1] ~= "HealthInjector" and e[1] ~= "Round84" then t[#t + 1] = (e[2] and e[2] > 1 and e[2] .. "x " or "") .. r.name .. (gunDamage(own or e[1]) or "") end
		end
		local shown = War.classFor(id, army) or k -- the tanks have the names of your own army
		card.set({ name = k.name, line = shown.line or k.line, gun = Reg.get(Own.war(player, id, k.gear[1][1], War.PACT[army or ""]) or gunName(k.gear[1][1])), gear = k.off or table.concat(t, "   \u{00B7}   "), use = #shown.use > 0 and shown.use or k.own, acts = shown.acts, army = army, look = id, on = player:GetAttribute("WarClass") == id })
		clsCards[id].count()
	end, count = function() -- how many of your side have it
		local n = War.maxOf(id) and workspace:GetAttribute("War_Taken" .. mine() .. "_" .. id) -- the server counts (WarService)
		if type(n) ~= "number" then
			n = 0
			for _, q in ipairs(Players:GetPlayers()) do if q:GetAttribute("WarSide") == mine() and q:GetAttribute("WarClass") == id then n += 1 end end
		end
		clsCards[id].full = card.count(n, War.maxOf(id), player:GetAttribute("WarClass") == id)
	end }
	card.btn.Activated:Connect(function()
		if k.off or clsCards[id].full then MK.sound(MK.SND.deny or MK.SND.click, 0.25) return end
		MK.sound(MK.SND.click, 0.3)
		actRE:FireServer("class", id)
		task.wait(0.1)
		setOpen(false)
	end)
end
-- the last place: whose side you are on, and what everybody carries
do
	local side = Kit.nation(scr, 226)
	clsCards._side = { refresh = function()
		local a = player:GetAttribute("WarArmy") or ""
		local pk = Perk.of(player)
		side.set({ key = a, name = (War.ARMY[a] or {}).name or "", perk = pk.name or "", perkLine = pk.line or "", line = "Everyone also carries a pistol, a blade, a grenade and injectors." })
	end }
end
local foot = text(scr, "", { font = OSW(W.Medium), size = 20, color = C.DIM, sz = UDim2.fromOffset(1600, 28), pos = UDim2.fromOffset(150, 966), z = 4 })
foot.Text = War.battle() and War.battle().kind == "swarm" and "SPELLS ARE SEALED HERE   \u{00B7}   BOTH ARMIES ARE ON YOUR SIDE   \u{00B7}   YOUR OWN GEAR STAYS HOME, SAFE" or "SPELLS ARE SEALED HERE   \u{00B7}   BOTH SIDES ARE EVEN   \u{00B7}   YOUR SKINS AND ATTACHMENTS COUNT, UPGRADES DO NOT"

---------------------------------------------------------------------- the side screen: who you fight for (friends can stand with you or against you)
local sgui, sscr = MK.screen("WarSides", 59)
sgui.Enabled = false
frame(sgui, { Name = "Dim", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.INK, BackgroundTransparency = 0.1, ZIndex = 1 })
MK.title(sscr, workspace:GetAttribute("War_Kind") == "swarm" and "Choose your army" or "Choose your side", workspace:GetAttribute("War_Kind") == "swarm" and "Tonight all of them stand on the same side. Soldiers fill the empty places." or "Same side as your friends, or against them. Soldiers fill the empty places.")
local sideCards, friendOf = {}, {}
local setSides
local function isFriend(p)
	if friendOf[p.UserId] == nil then
		friendOf[p.UserId] = false
		task.spawn(function() local ok, f = pcall(function() return player:IsFriendsWithAsync(p.UserId) end) friendOf[p.UserId] = ok and f == true end)
	end
	return friendOf[p.UserId]
end
local function armies() -- every army of this battle with its side
	local b, t = War.battle(), {}
	for side, list in ipairs(b and b.sides or {}) do for _, a in ipairs(list) do t[#t + 1] = { army = a, side = side } end end
	return t, b
end
local picking = false
local function pickSide(i)
	local c = sideCards[i]
	if picking or not c or not c.army then return end
	if player:GetAttribute("WarArmy") ~= c.army and c.full then MK.sound(MK.SND.deny or MK.SND.click, 0.25) return end
	picking = true
	MK.sound(MK.SND.click, 0.3)
	actRE:FireServer("side", c.army)
	local t0 = os.clock()
	while player:GetAttribute("WarArmy") ~= c.army and os.clock() - t0 < 1.5 do task.wait(0.05) end
	picking = false
	if player:GetAttribute("WarArmy") ~= c.army then return end
	setSides(false)
	task.wait(0.1)
	setOpen(true)
end
for i = 1, 4 do
	local b = new("TextButton", { Name = "Side" .. i, Text = "", AutoButtonColor = false, BorderSizePixel = 0, Size = UDim2.fromOffset(800, 700), Position = UDim2.fromOffset(150, 226), BackgroundColor3 = C.PANEL, BackgroundTransparency = 0.12, ZIndex = 4, Visible = false, Parent = sscr })
	local st = MK.stroke(b, C.BONE, 0.85, 1.5)
	local show = Kit.soldier(b)
	b.Soldier.Size, b.Soldier.Position = UDim2.fromOffset(360, 580), UDim2.new(1, -14, 1, -70)
	local em = new("ImageLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(28, 26), Size = UDim2.fromOffset(150, 150), ScaleType = Enum.ScaleType.Fit, ZIndex = 6, Parent = b })
	text(b, tostring(i), { font = OSW(W.Medium), size = 26, color = C.DIM, x = RX, sz = UDim2.fromOffset(60, 30), pos = UDim2.new(1, -24, 0, 22), anchor = Vector2.new(1, 0), z = 7 })
	local nm = text(b, "", { font = OSW(W.Bold), size = 36, sz = UDim2.fromOffset(480, 46), pos = UDim2.fromOffset(28, 190), z = 7 })
	local job1 = text(b, "", { font = MK.typewriter(), size = 20, color = C.SOFT, sz = UDim2.fromOffset(420, 28), pos = UDim2.fromOffset(28, 236), z = 7 })
	local pn = text(b, "", { font = OSW(W.Bold), size = 22, color = C.AMBER, sz = UDim2.fromOffset(400, 28), pos = UDim2.fromOffset(28, 288), z = 7 })
	local pl = text(b, "", { size = 20, color = C.BONE, sz = UDim2.fromOffset(330, 76), pos = UDim2.fromOffset(28, 318), z = 7 })
	pl.TextWrapped, pl.TextYAlignment = true, Enum.TextYAlignment.Top
	local num = text(b, "", { font = OSW(W.Bold), size = 34, sz = UDim2.fromOffset(330, 40), pos = UDim2.fromOffset(28, 404), z = 7, rich = true })
	local who = text(b, "", { size = 20, color = C.SOFT, sz = UDim2.fromOffset(330, 176), pos = UDim2.fromOffset(28, 446), z = 7, rich = true })
	who.TextYAlignment, who.TextWrapped = Enum.TextYAlignment.Top, true
	local bar = frame(b, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 56), BackgroundColor3 = C.ACCENT, ZIndex = 6 })
	local num2 = text(b, "", { font = OSW(W.Medium), size = 22, color = C.SOFT, sz = UDim2.fromOffset(330, 28), pos = UDim2.fromOffset(28, 262), z = 7 }) -- the tickets of an Invasion
	local bt = text(bar, "", { font = OSW(W.Bold), size = 24, x = CX, sz = UDim2.fromScale(1, 1), z = 7 })
	local card = {}
	sideCards[i] = card
	card.refresh = function()
		local list, bat = armies()
		local e = list[i]
		b.Visible = e ~= nil
		card.army = e and e.army
		if not e then return end
		local w = (1620 - 20 * (#list - 1)) / #list
		b.Size, b.Position = UDim2.fromOffset(w, 700), UDim2.fromOffset(150 + (i - 1) * (w + 20), 226)
		local slim = w < 700
		local four = #list > 3
		b.Soldier.Size = four and UDim2.fromOffset(215, 350) or slim and UDim2.fromOffset(250, 470) or UDim2.fromOffset(360, 580)
		b.Soldier.Position = UDim2.new(1, four and 6 or -14, 1, -58)
		local tw = slim and 250 or 400
		pl.Size, num.Size, who.Size = UDim2.fromOffset(four and w - 50 or tw, 76), UDim2.fromOffset(four and w - 50 or tw, 40), UDim2.fromOffset(four and 170 or tw, 176)
		local a, pk = War.ARMY[e.army] or {}, Perk.PERK[e.army] or {}
		em.Image = Kit.emblem(e.army)
		nm.Text = MK.track(a.name or e.army)
		job1.Text = bat.kind == "swarm" and "With everybody, against the dead." or bat.kind ~= "hold" and (e.side == 1 and (bat.armour == 1 and "They attack, with tanks." or "They attack.") or "They hold the town.") or "They want the town."
		num2.Text = bat.tickets and ("%d TICKETS"):format(bat.tickets[e.side]) or ""
		pn.Text, pl.Text = pk.name or "", pk.line or ""
		show(e.army, "Assault", Reg.get(a.rifle))
		-- who is there
		local n, names = 0, {}
		for _, p in ipairs(Players:GetPlayers()) do
			if p:GetAttribute("WarSide") == e.side then
				n += 1
				if #bat.sides[e.side] == 1 or p:GetAttribute("WarArmy") == e.army then
					local nice = p.DisplayName:gsub("[<>&]", "")
					names[#names + 1] = p == player and "You" or isFriend(p) and ('<font color="#CEAE74">%s</font>'):format(nice) or nice
				end
			end
		end
		local size = bat.size[e.side]
		card.full = n >= size and player:GetAttribute("WarSide") ~= e.side
		num.Text = ('%d <font color="#8A857B">/ %d PLAYERS</font>'):format(n, size)
		who.Text = #names > 0 and table.concat(names, "\n") or "Only soldiers so far"
		local mineNow = player:GetAttribute("WarArmy") == e.army
		bt.Text = card.full and "FULL" or "FIGHT FOR THEM"
		bar.BackgroundColor3 = card.full and C.INK or C.ACCENT
		bt.TextColor3 = card.full and C.DIM or C.BONE
		st.Color, st.Transparency, st.Thickness = mineNow and C.ACCENT or C.BONE, mineNow and 0 or 0.85, mineNow and 3 or 1.5
	end
	b.Activated:Connect(function() pickSide(i) end)
end
function setSides(on)
	if sgui.Enabled == on then return end
	if on then setOpen(false) end
	sgui.Enabled = on
	_G.OVERLAY_OPEN = on or nil
	if on then MK.pushFocus("WarSides") else MK.popFocus("WarSides") end
	if on then task.spawn(function() while sgui.Enabled do for _, c in ipairs(sideCards) do c.refresh() end task.wait(0.5) end end) end
end
-- from the class screen: the last place shows your side, press it to change
do
	local btn = new("TextButton", { Name = "ChangeSide", Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundTransparency = 1, Position = UDim2.fromOffset(150 + 3 * 409, 226 + 362), Size = UDim2.fromOffset(393, 344), ZIndex = 7, Parent = scr })
	MK.stroke(btn, C.BONE, 0.85, 1.5)
	local h = KeyCapUI.hint(scr, "B", "Change side", 28)
	h.AnchorPoint, h.Position = Vector2.new(0.5, 1), UDim2.fromOffset(150 + 3 * 409 + 196, 226 + 362 + 332)
	h.ZIndex = 8
	btn.Activated:Connect(function() MK.sound(MK.SND.click, 0.3) setSides(true) end)
end

---------------------------------------------------------------------- your death, and the end of a battle
local dead = frame(root, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 640), Size = UDim2.fromOffset(760, 132), BackgroundColor3 = C.INK, BackgroundTransparency = 0.2, Visible = false })
frame(dead, { Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = C.ACCENT })
local deadT = text(dead, "", { font = OSW(W.Bold), size = 34, sz = UDim2.fromOffset(700, 42), pos = UDim2.fromOffset(28, 16), rich = true })
local deadL = text(dead, "", { font = MK.typewriter(), size = 22, color = C.SOFT, sz = UDim2.fromOffset(700, 28), pos = UDim2.fromOffset(28, 62) })
local deadK = KeyCapUI.hint(dead, "P", "Change class", 28)
deadK.Position = UDim2.fromOffset(28, 94)

local function onChar(char)
	dead.Visible = false
	local hum = char:WaitForChild("Humanoid", 10)
	if not hum then return end
	hum.Died:Once(function()
		task.wait(0.15)
		local t0 = os.clock()
		dead.Visible = true
		while dead.Visible and os.clock() - t0 < 8 do
			deadT.Text = ("KILLED BY  <font color=\"%s\">%s</font>"):format(hex(THEIRS), tostring(player:GetAttribute("WarKiller") or "the dead"):upper():gsub("[<>&]", ""))
			deadL.Text = ("Back in %d."):format(math.max(0, math.ceil(5.4 - (os.clock() - t0)))) .. (att("War_Kind") == "swarm" and ("   %d lives left for all of you."):format(math.max(0, att("War_SwarmLives", 0))) or "")
			task.wait(0.1)
		end
	end)
end
player.CharacterAdded:Connect(onChar)
if player.Character then task.spawn(onChar, player.Character) end

-- the rifle is in your hands, loaded, when you arrive
local pickedAt = -100
local function ready()
	local at = player:GetAttribute("WarSpawnedAt")
	task.wait(0.2)
	if _G.EQUIPPED_WEAPON_SLOT and _G.UnequipWeapon then pcall(_G.UnequipWeapon) task.wait(0.1) end
	for _ = 1, 40 do
		task.wait(0.1)
		if player:GetAttribute("WarSpawnedAt") ~= at then return end
		local inv = _G.INVENTORY
		local first
		for i = 1, 24 do
			local it = type(inv) == "table" and inv[i]
			if it and it.isWeapon then
				local d = Reg.get(it.id)
				it.currentAmmo = d and d.magazineSize or it.magazineSize or 30
				first = first or i
			end
		end
		if first and _G.EquipWeaponSlot then
			if _G.EQUIPPED_WEAPON_SLOT ~= first then pcall(_G.EquipWeaponSlot, first) end
			-- the number that picked the class is also a weapon key: the first gun still wins
			for _ = 1, 3 do
				task.wait(0.35)
				if os.clock() - pickedAt > 2.5 or player:GetAttribute("WarSpawnedAt") ~= at then return end
				if _G.EQUIPPED_WEAPON_SLOT ~= first then pcall(_G.EquipWeaponSlot, first) end
			end
			return
		end
	end
end
player:GetAttributeChangedSignal("WarSpawnedAt"):Connect(function() task.spawn(ready) end)

---------------------------------------------------------------------- keys
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude
local function lookAt()
	rp.FilterDescendantsInstances = { player.Character, workspace:FindFirstChild("WarFx") }
	local ray = cam:ViewportPointToRay(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2)
	local h = workspace:Raycast(ray.Origin, ray.Direction * 400, rp)
	return h and h.Position or ray.Origin + ray.Direction * 200
end
local function busy() return _G.MENU_OPEN == true or _G.INVENTORY_OPEN == true or UIS:GetFocusedTextBox() ~= nil end
local NUM = { One = 1, Two = 2, Three = 3, Four = 4, Five = 5, Six = 6, Seven = 7 }
UIS.InputBegan:Connect(function(input, typed)
	if typed and not gui.Enabled and not sgui.Enabled then return end
	if UIS:GetFocusedTextBox() then return end
	local k = input.KeyCode
	if sgui.Enabled then
		local n = NUM[k.Name]
		if n and sideCards[n] then pickSide(n)
		elseif k == Enum.KeyCode.P or k == Enum.KeyCode.Escape then setSides(false) end
		return
	end
	if gui.Enabled then
		local n = NUM[k.Name]
		local id = n and War.CLASS_ORDER[n]
		if id and clsCards[id].full then MK.sound(MK.SND.deny or MK.SND.click, 0.25)
		elseif id and not War.CLASSES[id].off then pickedAt = os.clock() MK.sound(MK.SND.click, 0.3) actRE:FireServer("class", id) task.wait(0.1) setOpen(false)
		elseif k == Enum.KeyCode.B then setSides(true)
		elseif k == Enum.KeyCode.P or k == Enum.KeyCode.Escape then setOpen(false) end
		return
	end
	if busy() then return end
	if k == Enum.KeyCode.P then setOpen(true)
	end
end)

---------------------------------------------------------------------- effects
local FX = Kit.fx({ mine = mine, tell = tell })
function FX.say(a, b, tone, sec) Prompt.say(a, b, tone, sec) end
function FX.taken(key, side)
	local part = map and map:FindFirstChild(key)
	local n = (part and part:GetAttribute("Label")) or key
	say((side == mine() and "WE HOLD " or "WE LOST ") .. n:upper(), nil, side == mine() and C.AMBER or THEIRS, 3)
	MK.sound(side == mine() and MK.SND.confirm or MK.SND.back or MK.SND.click, 0.4)
end
fxRE.OnClientEvent:Connect(function(kind, ...) if FX[kind] then FX[kind](...) end end)

---------------------------------------------------------------------- keeping it all up to date
local function battleIntro()
	local b = War.battle()
	if not b then return end
	local a = War.ARMY[player:GetAttribute("WarArmy") or ""]
	say(b.title, a and ("You fight for %s. %s"):format((a.name:lower():gsub("%f[%a].", string.upper)), b.line) or b.line, C.BONE, 7)
end
local lastBattle
local function setSide(card, side)
	local b = War.battle()
	if not b then return end
	local list = b.sides[side]
	local n = {}
	for i = 1, 2 do
		local ar = list[i]
		card.im[i].Visible = ar ~= nil
		if ar then
			n[i] = (War.ARMY[ar] or {}).name or ar
			local id = okE and Emblems.ID and Emblems.ID[ar]
			card.im[i].Image = id and ("rbxassetid://" .. tostring(id):gsub("%D", "")) or ""
		end
	end
	local off = #list == 2 and 126 or 74
	card.name.Position = UDim2.new(card.right and 1 or 0, (card.right and -1 or 1) * off, 0, 8)
	card.n.Position = UDim2.new(card.right and 1 or 0, (card.right and -1 or 1) * off, 0, 30)
	card.name.Text = #n == 2 and (list[1] .. " + " .. list[2]):upper() or n[1] or ""
end
local ended, tagSide, asked
task.spawn(function()
	while true do
		local b, id = War.battle(), att("War_Battle", "")
		hud.Enabled = _G.MENU_OPEN ~= true and _G.INVENTORY_OPEN ~= true and not gui.Enabled and not sgui.Enabled and b ~= nil
		if b then
			local me = mine()
			if me ~= tagSide then tagSide = me for m, bb in pairs(tags) do bb:Destroy() tags[m] = nil end end -- the other side now: other friends
			if id ~= lastBattle and player:GetAttribute("WarArmy") then
				if asked then task.spawn(function() task.wait(2.5) if _G.MENU_OPEN ~= true then setSides(true) end end) end -- other armies: choose again
				lastBattle, asked = id, true
				task.spawn(function() while _G.MENU_OPEN == true do task.wait(0.3) end task.wait(1) battleIntro() end)
			end
			-- you are always on the left
			local L, R = me, 3 - me
			setSide(cards[1], L)
			setSide(cards[2], R)
			cards[1].bar.BackgroundColor3, cards[2].bar.BackgroundColor3 = OURS, THEIRS
			local left = math.max(0, (att("War_EndsAt", 0)) - now())
			clock.Text = ("%d:%02d"):format(left // 60, left % 60)
			local many = b.kind ~= "assault" -- three places at once
			top.Visible, job.Visible = b.kind ~= "swarm", b.kind ~= "swarm" -- (SwarmHud)
			local keys = b.kind == "swarm" and {} or many and { "A", "B", "C" } or { "Line1", "Line2", "Line3", "Line4" }
			local line = att("War_Line", 1)
			if b.kind == "swarm" then job.Text = ""
			elseif b.kind == "hold" then
				for i, s in ipairs({ L, R }) do
					cards[i].n.Text = tostring(att("War_Score" .. s, 0))
					cards[i].bar.Size = UDim2.new(math.clamp(att("War_Score" .. s, 0) / War.HOLD_GOAL, 0.01, 1), 0, 0, 4)
				end
				job.Text = "Hold the places. First to " .. War.HOLD_GOAL .. "."
			elseif b.kind == "invasion" then
				for i, s in ipairs({ L, R }) do
					local v = att("War_Left" .. s, 0)
					cards[i].n.Text = tostring(v)
					cards[i].bar.Size = UDim2.new(math.clamp(v / b.tickets[s], 0.01, 1), 0, 0, 4)
				end
				job.Text = me == 1 and "Take the places. Each one you hold costs them tickets." or "Hold the places. They run out of people before you do."
			else
				for i, s in ipairs({ L, R }) do
					local v = s == 1 and att("War_Tickets", 0) or (5 - line)
					cards[i].n.Text = s == 1 and ("%d LEFT"):format(v) or ("%d TO TAKE"):format(v)
					cards[i].bar.Size = UDim2.new(math.clamp(s == 1 and v / War.ASSAULT_TICKETS or v / 4, 0.01, 1), 0, 0, 4)
				end
				local p = map and map:FindFirstChild("Line" .. line)
				local n = (p and p:GetAttribute("Label") or ""):gsub("^The ", "the ")
				job.Text = me == 1 and ("Take %s."):format(n) or ("Hold %s until the time runs out."):format(n)
			end
			for i, c in ipairs(chips) do
				local k = keys[i]
				local p = k and map and map:FindFirstChild(k)
				c.f.Visible = p ~= nil
				if p then
					c.f.Position = UDim2.new(0.5, (i - (#keys + 1) / 2) * 44, 0, 38)
					local own, v = p:GetAttribute("Owner") or 0, p:GetAttribute("Value") or 0
					local by = v < 0 and 1 or 2
					c.t.Text = many and k or tostring(i)
					c.fill.Size, c.fill.BackgroundColor3 = UDim2.fromScale(1, math.abs(v)), tone(by)
					local on = many or i == line
					c.st.Color, c.st.Transparency = tone(own), on and 0 or 0.75
					local m = marks[p] or mark(p)
					m.bb.Enabled = on and hud.Enabled
					m.t.Text, m.fill.Size, m.fill.BackgroundColor3, m.st.Color = c.t.Text, c.fill.Size, c.fill.BackgroundColor3, (p:GetAttribute("Contested") and os.clock() % 0.6 < 0.3) and C.BONE or tone(own)
					m.d.Text = ("%s   %dm"):format(tostring(p:GetAttribute("Label") or k):upper(), math.floor((cam.CFrame.Position - p.Position).Magnitude * 0.28))
				end
			end
			for p, m in pairs(marks) do local used = false for _, k in ipairs(keys) do if map:FindFirstChild(k) == p then used = true end end if not used then m.bb.Enabled = false end end
			-- friends
			for m, bb in pairs(tags) do if not m.Parent or not bb.Parent or (m:FindFirstChildOfClass("Humanoid") and m:FindFirstChildOfClass("Humanoid").Health <= 0) then bb:Destroy() tags[m] = nil end end
			local en = workspace:FindFirstChild("Enemies")
			for _, m in ipairs(en and en:GetChildren() or {}) do
				local s = m:GetAttribute("Side")
				if s then
					local h = m:FindFirstChild("Head")
					local tag = h and h:FindFirstChild("SoldierTag")
					if tag and tag.Enabled then tag.Enabled = false end
					local hum = m:FindFirstChildOfClass("Humanoid")
					if s == me and not tags[m] and hum and hum.Health > 0 then tagFor(m, m:GetAttribute("Callsign") or "") end
				end
			end
			for _, p in ipairs(Players:GetPlayers()) do
				if p ~= player and p:GetAttribute("WarSide") == me and p.Character and not tags[p.Character] then tagFor(p.Character, p.DisplayName) end
			end
			-- the end
			local st = att("War_State", "")
			if st == "over" and ended ~= id then
				ended = id
				local win = att("War_Winner", 0)
				if b.kind == "swarm" then
					local out = player:GetAttribute("SwarmOut") == true and win == me
					say(out and "YOU GOT OUT" or win == me and "THE BOAT LEFT WITHOUT YOU" or "NOBODY GOT OUT", ("%d killed   \u{00B7}   +%s yen   \u{00B7}   it starts again soon"):format(player:GetAttribute("WarKills") or 0, tostring(player:GetAttribute("WarPay") or 0)), out and C.AMBER or THEIRS, War.BREAK - 2)
				else say(win == me and "WE WON" or win == 0 and "NOBODY WON" or "WE LOST", ("%d kills   \u{00B7}   +%s yen   \u{00B7}   the next battle starts soon"):format(player:GetAttribute("WarKills") or 0, tostring(player:GetAttribute("WarPay") or 0)), win == me and C.AMBER or THEIRS, War.BREAK - 2) end
			elseif st == "live" and ended == id then ended = nil lastBattle = nil end
		end
		task.wait(0.15)
	end
end)

-- first thing you do: pick a side, then a class
task.spawn(function()
	while _G.MENU_OPEN == true or not player.Character or not player:GetAttribute("WarSpawnedAt") do task.wait(0.3) end
	task.wait(0.6)
	setSides(true)
end)

-- (swarm 1) Jan 2 2027

-- (swarm 2) Jan 2 2027
