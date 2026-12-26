--!nocheck
-- HighwayLoopClient (StarterPlayerScripts, Tokoyo Death Highway only, Dec 24 2026)
-- Waking up in the wreck, the loop's title card, what to do now, the six people, labels in the world, the end.
-- Same kit as the rest of the HUD (MenuKit, HudLayout). Numbers come from workspace attributes (HighwayLoopServer).
local Players, RS, RunService, TS, UIS, Lighting = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("TweenService"), game:GetService("UserInputService"), game:GetService("Lighting")
local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local PlaceConfig = require(Modules:WaitForChild("PlaceConfig"))
if PlaceConfig.matchMode() ~= "Endless" and workspace:GetAttribute("PlaceMode") ~= "Endless" then return end
local Loop = require(Modules:WaitForChild("HighwayLoop"))
if not Loop.on() then return end
local MK, H = require(Modules:WaitForChild("MenuKit")), require(Modules:WaitForChild("HudLayout"))
local Cine = require(Modules:WaitForChild("Cine")) -- the camera, the HUD and your body, while a scene runs
local C, frame, text = MK.C, MK.frame, MK.text
local Ends = require(Modules:WaitForChild("RoadEndings"))
local ScreenKit = require(game:GetService("ReplicatedFirst"):WaitForChild("ScreenKit"))
local X = Enum.TextXAlignment
local rem = HG:WaitForChild("Remotes"):WaitForChild("HighwayLoop", 60)
if not rem then return end
local player = Players.LocalPlayer
local BOLD, MED = MK.oswald(Enum.FontWeight.Bold), MK.oswald(Enum.FontWeight.Medium)
local function tw(o, t, p, s, d) local x = TS:Create(o, TweenInfo.new(t, s or Enum.EasingStyle.Quad, d or Enum.EasingDirection.Out), p) x:Play() return x end
local function snd(id, v, sp) local s = Instance.new("Sound") s.SoundId, s.Volume, s.PlaybackSpeed = "rbxassetid://" .. id, v or 0.6, sp or 1 s.Parent = workspace s:Play() game:GetService("Debris"):AddItem(s, 9) return s end

---------------------------------------------------------------------------
-- the black screen everything happens behind
---------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset, gui.DisplayOrder, gui.ZIndexBehavior = "HighwayLoop", false, true, 90, Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")
local black = frame(gui, { Name = "Black", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, ZIndex = 1 })
-- two eyelids
local top = frame(gui, { Name = "LidTop", Size = UDim2.fromScale(1, 0), BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 2 })
local bot = frame(gui, { Name = "LidBottom", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 2 })
local card = frame(gui, { Name = "Card", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(1100, 420), BackgroundTransparency = 1, ZIndex = 5 })
local cs = Instance.new("UIScale")
cs.Parent = card
local function rescale() cs.Scale = math.clamp(workspace.CurrentCamera.ViewportSize.Y / 1080, 0.5, 1.4) end
rescale()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
local big = text(card, "", { font = BOLD, size = 110, x = X.Center, sz = UDim2.fromOffset(1100, 130), pos = UDim2.fromOffset(0, 40), z = 6 })
local line = frame(card, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 178), Size = UDim2.fromOffset(0, 3), BackgroundColor3 = C.ACCENT, ZIndex = 6 })
local sub = text(card, "", { font = MK.typewriter(), size = 30, color = C.BONE, x = X.Center, sz = UDim2.fromOffset(1100, 40), pos = UDim2.fromOffset(0, 200), z = 6 })
local news = {}
for i = 1, 3 do news[i] = text(card, "", { font = MED, size = 24, color = C.SOFT, x = X.Center, sz = UDim2.fromOffset(1100, 32), pos = UDim2.fromOffset(0, 248 + i * 34), z = 6 }) end
local skip = text(card, "", { font = MED, size = 18, color = C.DIM, x = X.Center, sz = UDim2.fromOffset(1100, 24), pos = UDim2.fromOffset(0, 420), z = 6 })
local function setCard(a) for _, l in ipairs({ big, sub, skip, news[1], news[2], news[3] }) do l.TextTransparency = a l.TextStrokeTransparency = 1 end end
setCard(1)
local function fadeCard(a, t) for _, l in ipairs({ big, sub, skip, news[1], news[2], news[3] }) do tw(l, t, { TextTransparency = a }) end end

local blur = Instance.new("BlurEffect")
blur.Name, blur.Size, blur.Parent = "LoopBlur", 0, Lighting
local cc = Instance.new("ColorCorrectionEffect")
cc.Name, cc.Parent = "LoopColor", Lighting
local controls
pcall(function() controls = require(player.PlayerScripts:FindFirstChild("PlayerModule") or game:GetService("StarterPlayer"):FindFirstChild("PlayerModule")):GetControls() end)

local waking = 0
local function showCard(d)
	big.Text = MK.track(d.n > 1 and ("LOOP " .. d.n) or "360 KM TO TOKOYO") -- nothing gives the loop away the first time
	sub.Text = d.open or ""
	for i = 1, 3 do
		local n = d.news and d.news[i]
		news[i].Text = n and n[1] or ""
		news[i].TextColor3 = n and (n[2] and C.BONE or C.RED) or C.SOFT
	end
	if d.notes and news[3].Text == "" and not d.again then news[3].Text, news[3].TextColor3 = ("Notes found: %d of %d"):format(d.notes[1], d.notes[2]), C.DIM end
	skip.Text = (d.late or d.again) and "" or "SPACE  Skip"
	line.Size = UDim2.fromOffset(0, 3)
	fadeCard(0, 0.35)
	tw(line, 0.9, { Size = UDim2.fromOffset(420, 3) })
end
local function finish(tok)
	if waking ~= tok then return end
	waking = 0
	_G.LOOP_WAKING = nil
	Cine.release("loop")
	if controls then controls:Enable() end
	tw(blur, 0.8, { Size = 0 })
	tw(cc, 1.2, { Saturation = 0, Brightness = 0, Contrast = 0 })
	tw(black, 0.4, { BackgroundTransparency = 1 })
	tw(top, 0.3, { Size = UDim2.fromScale(1, 0) })
	tw(bot, 0.3, { Size = UDim2.fromScale(1, 0) })
	fadeCard(1, 0.6)
	tw(line, 0.5, { Size = UDim2.fromOffset(0, 3) })
end
local function wakeUp(d)
	waking += 1
	local tok = os.clock()
	waking = tok
	if d.late or d.skip then
		Cine.release("loop")
		showCard(d)
		if d.again then -- started over by hand: it comes back worse every time
			snd(9116546326, 0.35 + d.again * 0.05, 1 - d.again * 0.06)
			cc.Saturation, cc.Contrast, cc.Brightness = -0.1 * d.again, 0.03 * d.again, -0.012 * d.again
			for _ = 1, d.again do black.BackgroundTransparency = 0.25 task.wait(0.04) black.BackgroundTransparency = 0.8 task.wait(0.05) end
		end
		tw(black, 0.8, { BackgroundTransparency = 1 })
		task.wait(d.again and 2.4 or 3.5)
		finish(tok)
		if d.again then tw(cc, 1.5, { Saturation = -0.09 * d.again, Contrast = 0.03 * d.again, Brightness = -0.01 * d.again }) end
		return
	end
	_G.LOOP_WAKING = true
	black.BackgroundTransparency = 0
	Cine.take("loop", { keep = { gui } }) -- HUD, spells and your own body stay out of the shot
	top.Size, bot.Size = UDim2.fromScale(1, 0.5), UDim2.fromScale(1, 0.5)
	if controls then controls:Disable() end
	-- the crash: always the same sound
	snd(9120397746, 0.5)
	task.wait(0.55)
	if waking ~= tok then return end
	snd(9116546326, 0.9, 0.85)
	task.wait(0.9)
	if waking ~= tok then return end
	showCard(d)
	task.wait(1.5)
	if waking ~= tok then return end
	-- lying on the road, looking up; two blinks, then up
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then finish(tok) return end
	local cam = workspace.CurrentCamera
	local ground = root.Position - Vector3.new(0, 2.6, 0)
	local look = root.CFrame.LookVector
	local low = CFrame.lookAt(ground + Vector3.new(0, 0.9, 0), ground + look * 6 + Vector3.new(0, 4.2, 0)) * CFrame.Angles(0, 0, math.rad(62))
	local mid = CFrame.lookAt(ground + Vector3.new(0, 1.6, 0) - look * 0.6, ground + look * 9 + Vector3.new(0, 2.6, 0)) * CFrame.Angles(0, 0, math.rad(24))
	local high = CFrame.lookAt(ground + Vector3.new(0, 4.6, 0) - look * 0.4, ground + look * 14 + Vector3.new(0, 3.6, 0))
	local v = Instance.new("CFrameValue")
	v.Value = low
	local follow = RunService.RenderStepped:Connect(function()
		local s = math.sin(os.clock() * 1.7) * 0.012
		cam.CFrame = v.Value * CFrame.Angles(s, s * 0.6, 0)
		cam.FieldOfView = 70
	end)
	blur.Size = 34
	cc.Saturation, cc.Brightness, cc.Contrast = -0.75, -0.05, 0.12
	black.BackgroundTransparency = 1
	local function lids(a, t) tw(top, t, { Size = UDim2.fromScale(1, a) }, Enum.EasingStyle.Sine) tw(bot, t, { Size = UDim2.fromScale(1, a) }, Enum.EasingStyle.Sine) end
	local steps = {
		{ 0.05, function() lids(0.30, 0.6) tw(blur, 1.4, { Size = 22 }) end }, { 0.7, function() lids(0.5, 0.18) end }, { 0.28, function() lids(0.12, 0.5) tw(v, 1.5, { Value = mid }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut) tw(blur, 1.5, { Size = 10 }) end },
		{ 1.1, function() lids(0.46, 0.14) end }, { 0.2, function() lids(0, 0.5) tw(v, 1.5, { Value = high }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut) tw(blur, 1.4, { Size = 3 }) tw(cc, 2, { Saturation = -0.2, Brightness = 0 }) end }, { 1.6, function() end },
	}
	for _, s in ipairs(steps) do
		task.wait(s[1])
		if waking ~= tok then break end
		s[2]()
	end
	follow:Disconnect()
	v:Destroy()
	finish(tok)
end
UIS.InputBegan:Connect(function(i)
	if waking ~= 0 and (i.KeyCode == Enum.KeyCode.Space or i.KeyCode == Enum.KeyCode.ButtonA) then finish(waking) end
end)

---------------------------------------------------------------------------
-- what to do now: one card under the trip strip, with the six people on it
---------------------------------------------------------------------------
local goal = frame(H.canvas(), { Name = "LoopGoal", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 104), Size = UDim2.fromOffset(640, 78), BackgroundColor3 = C.PANEL, BackgroundTransparency = H.PANEL_T, Visible = false })
MK.stroke(goal, C.LINE, H.STROKE_T)
frame(goal, { Name = "Tick", Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = C.ACCENT })
local gT = text(goal, "", { font = BOLD, size = 24, sz = UDim2.fromOffset(480, 30), pos = UDim2.fromOffset(18, 5) })
local gS = text(goal, "", { font = MK.typewriter(), size = 17, color = C.SOFT, sz = UDim2.fromOffset(600, 20), pos = UDim2.fromOffset(18, 33) })
local gN = text(goal, "", { font = BOLD, size = 30, x = X.Right, sz = UDim2.fromOffset(130, 34), pos = UDim2.new(1, -146, 0, 4) })
local cells, row = {}, frame(goal, { Name = "People", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
for i, p in ipairs(Loop.PEOPLE) do
	local w = 604 / #Loop.PEOPLE
	local cell = frame(row, { Position = UDim2.fromOffset(18 + (i - 1) * w, 57), Size = UDim2.fromOffset(w - 8, 18), BackgroundTransparency = 1 })
	cells[p.id] = { frame(cell, { Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = C.FAINT }), text(cell, p.name, { font = MED, size = 12, color = C.DIM, sz = UDim2.new(1, 0, 0, 14), pos = UDim2.fromOffset(0, 4) }) }
end
-- "KENTA IS SAFE": a short banner
local ban = frame(H.canvas(), { Name = "LoopSaved", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 190), Size = UDim2.fromOffset(560, 84), BackgroundColor3 = C.PANEL, BackgroundTransparency = 0.1, Visible = false })
MK.stroke(ban, C.LINE, 0.7)
frame(ban, { Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = C.AMBER })
local bT = text(ban, "", { font = BOLD, size = 32, sz = UDim2.fromOffset(530, 40), pos = UDim2.fromOffset(20, 6) })
local bS = text(ban, "", { font = MK.typewriter(), size = 18, color = C.SOFT, sz = UDim2.fromOffset(530, 24), pos = UDim2.fromOffset(20, 48) })
local banTok = 0
local function banner(t, s)
	banTok += 1
	local mine = banTok
	bT.Text, bS.Text, ban.Visible = MK.track(t), s or "", true
	task.delay(6, function() if banTok == mine then ban.Visible = false end end)
end

---------------------------------------------------------------------------
-- labels over the things that matter (LoopMarks)
---------------------------------------------------------------------------
local tags = {}
local function tagFor(p)
	local g = Instance.new("BillboardGui")
	local label = string.upper(p:GetAttribute("Label") or "")
	g.Name, g.Adornee, g.AlwaysOnTop, g.LightInfluence, g.MaxDistance = "LoopTag", p, false, 0, p:GetAttribute("Range") or 150
	g.Size = UDim2.fromOffset(#label * 9 + 26, 30)
	local l = Instance.new("TextLabel")
	l.Size, l.BorderSizePixel, l.BackgroundColor3, l.BackgroundTransparency = UDim2.fromScale(1, 1), 0, C.PANEL, 0.12
	l.FontFace, l.TextSize, l.TextColor3, l.Text = BOLD, 17, C.BONE, label
	l.Parent = g
	local r = Instance.new("Frame")
	r.Size, r.Position, r.BorderSizePixel, r.BackgroundColor3 = UDim2.new(1, 0, 0, 2), UDim2.new(0, 0, 1, -2), 0, C.ACCENT
	r.Parent = l
	g.Parent = p
	return g
end
local marks = workspace:WaitForChild("LoopMarks", 60)
if marks then
	marks.ChildAdded:Connect(function(p) task.wait() if p.Parent then tags[p] = tagFor(p) end end)
	task.spawn(function() -- a note you have read needs no label
		while true do
			task.wait(1.5)
			local by = _G.WARD_FILES and _G.WARD_FILES.byId
			for p, g in pairs(tags) do local id = p:GetAttribute("FileId") if id and by then g.Enabled = by[id] == nil end end
		end
	end)
	marks.ChildRemoved:Connect(function(p) if tags[p] then tags[p]:Destroy() tags[p] = nil end end)
	for _, p in ipairs(marks:GetChildren()) do tags[p] = tagFor(p) end
end

---------------------------------------------------------------------------
rem.OnClientEvent:Connect(function(what, d)
	d = type(d) == "table" and d or {}
	if what == "fade" or what == "end" then -- nobody stays in a menu through this
		if _G.CloseFileReader then pcall(_G.CloseFileReader) end
		if _G.CloseFieldMenu then pcall(_G.CloseFieldMenu) end
	end
	if what == "fade" then
		waking = 0
		if d.reason == "death" then
			big.Text, sub.Text = MK.track(#Players:GetPlayers() > 1 and "YOU ALL DIED" or "YOU DIED"), "The road starts again."
			for i = 1, 3 do news[i].Text = "" end
			skip.Text = "L  Go home"
			local ds = player.PlayerGui:FindFirstChild("DeathScreen") -- one screen is enough
			if ds then ds.Enabled = false task.delay(9, function() if ds.Parent then ds.Enabled = true end end) end
			fadeCard(0, 0.6)
		end
		tw(black, 1.1, { BackgroundTransparency = 0 })
		task.delay(1.1, function() if waking == 0 and black.BackgroundTransparency < 0.5 then Cine.take("loop", { keep = { gui } }) end end) -- nothing flashes on the black
		task.delay(3, function() if waking == 0 then fadeCard(1, 0.5) end end)
	elseif what == "wake" then
		task.spawn(wakeUp, d)
	elseif what == "helped" then
		local name = ""
		for _, p in ipairs(Loop.PEOPLE) do if p.id == d.id then name = p.name end end
		banner(d.id == "shrine" and "THE LAMP IS LIT" or (d.id == "union" and (workspace:GetAttribute("Loop_Fought") and "THE UNION IS GONE" or "THE UNION IS WITH YOU") or name .. " IS SAFE"), (d.text or "") .. ("  %d/%d"):format(d.n or 0, d.all or 6))
	elseif what == "flash" then
		black.BackgroundColor3 = Color3.fromRGB(255, 250, 238)
		tw(black, 0.12, { BackgroundTransparency = 0 })
		snd(9116546326, 1, 0.35)
		task.wait(0.5)
		snd(9116546326, 1, 0.22)
		tw(black, 2.6, { BackgroundColor3 = Color3.fromRGB(38, 14, 8) }, Enum.EasingStyle.Sine)
	elseif what == "end" then -- one of the six (RoadEndings): the same screen as every change of place, with its picture or its poster
		local def = Ends.DEF[d.id]
		if not def then return end
		local mine = os.clock()
		waking = mine
		if controls then controls:Disable() end
		local h = ScreenKit.open({ to = "home", name = "RoadEnding", where = ("ENDING  %d / %d   \u{00B7}   %s"):format(d.have or 1, #Ends.ORDER, def.kind), order = 400, fade = 1.8, tips = { "" }, status = " ",
			art = { img = def.img, poster = def.poster, title = def.title, line = def.lines[1] } })
		Cine.take("end", { keep = { gui, h.gui } })
		local b = h.black
		b.Track.Visible, b.Low.Pct.Visible, b.Low.TipTag.Visible = false, false, false
		b.Low.Tip.Position, b.Low.Tip.Text = UDim2.fromOffset(122, 0), (d.first and "Found for the first time   \u{00B7}   " or "") .. ("+\u{00A5}%d"):format(d.yen or 0)
		task.delay(3, function() black.BackgroundTransparency, black.BackgroundColor3 = 1, Color3.new(0, 0, 0) end)
		local l = b.Text.Line
		for i = 2, #def.lines do
			task.wait(4.6)
			if h.closing or not l.Parent then break end
			tw(l, 0.5, { TextTransparency = 1 })
			task.wait(0.6)
			l.Text = def.lines[i]
			tw(l, 0.7, { TextTransparency = 0 })
		end
		task.wait(24) -- still here (Studio, or the way home failed): back to the road
		if h.gui.Parent and player.Parent then
			h:close(1)
			waking = 0
			Cine.release("end")
			if controls then controls:Enable() end
		end
	end
end)

while true do
	task.wait(0.2)
	local g = workspace:GetAttribute("Loop_Goal")
	local show = type(g) == "string" and waking == 0 and not (_G.MENU_OPEN or _G.INVENTORY_OPEN or _G.OVERLAY_OPEN)
	goal.Visible = show
	if show then
		gT.Text = MK.track(g)
		local known = (tonumber(workspace:GetAttribute("Loop_N")) or 1) > 1 -- the six only after the first loop
		row.Visible = known
		goal.Size = UDim2.fromOffset(640, known and 78 or 62)
		local bh = player.PlayerGui:FindFirstChild("BossHudGui")
		goal.Position = UDim2.new(0.5, 0, 0, bh and bh.Enabled and 214 or 104)
		gS.Text = workspace:GetAttribute("Loop_Sub") or ""
		local e = workspace:GetAttribute("Loop_TimerEnds")
		local left = e and math.max(0, math.ceil(e - workspace:GetServerTimeNow()))
		gN.Text = left and ("%d:%02d"):format(left // 60, left % 60) or ""
		gN.TextColor3 = left and left <= 10 and C.RED or C.BONE
		local has = {}
		for id in string.gmatch(workspace:GetAttribute("Loop_Helped") or "", "[^,]+") do has[id] = true end
		for id, c in pairs(cells) do
			c[1].BackgroundColor3 = has[id] and C.AMBER or C.FAINT
			c[2].TextColor3 = has[id] and C.BONE or C.DIM
		end
	end
end

-- (door 2) Dec 26 2026
