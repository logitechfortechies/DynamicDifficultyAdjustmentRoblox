--!nocheck
-- ScreenKit (ReplicatedFirst, Dec 24 2026): one look for every loading screen and every change of place.
-- It is the title screen's look: black film bars, the picture between them, the title bottom left with a red rule and a typed
-- line, the tip and the progress on the lower bar. It needs nothing else, because it runs before the game has loaded.
--   local h = ScreenKit.open({ to = "road"|"home"|"ward"|"war"|"join", army = "Union" (war: its poster comes first), where = "GOING TO  TOKOYO", tips = {...}, again = bool, instant = bool })
--   h:set(0.4, "LOADING")   h:close()   h.gui        ScreenKit.adopt(gui) -> the same handle in the place you arrive in
local TweenService, RunService, ContentProvider, Players = game:GetService("TweenService"), game:GetService("RunService"), game:GetService("ContentProvider"), game:GetService("Players")
local S = {}
local rgb = Color3.fromRGB
local C = { BONE = rgb(232, 224, 210), SOFT = rgb(180, 176, 168), DIM = rgb(126, 126, 126), INK = rgb(6, 7, 8), RED = rgb(192, 44, 40) }
S.C = C
local function face(n, w) -- (Jan 1 2027) the same letters as MenuKit
	if n == "Oswald" then return Font.new("rbxasset://fonts/families/Oswald.json", w or Enum.FontWeight.Medium) end
	return Font.new("rbxasset://fonts/families/" .. (n == "RobotoCondensed" and "RobotoCondensed" or n) .. ".json", w or Enum.FontWeight.Regular)
end
S.BAR = 0.1 -- height of the film bars (the title screen uses the same)

function S.track(s)
	local out = {}
	for _, cp in utf8.codes(s) do table.insert(out, utf8.char(cp)) end
	return table.concat(out, "\u{2009}")
end

-- The pictures. on = the trips they are shown on. again = only for somebody who has been through the first loop (it gives the start away).
S.ART = {
	{ img = 114683579052225, title = "THE UNION INVASION", line = "They crossed the sea in one night.", on = { road = true, ward = true, join = true } },
	{ img = 86012100038373, title = "THE NORTHERN LINE", line = "Two armies. One road to hold.", on = { road = true, join = true, ward = true } },
	{ img = 112943482663100, title = "THE ROAD TO TOKOYO", line = "360 kilometres. Nobody has come back.", on = { road = true, join = true } },
	{ img = 103902807037276, title = "THE SANCTUARY", line = "Nothing crosses the torii.", on = { home = true, join = true } },
	{ img = 99639594677817, title = "HOLD THE NORTH", line = "Northern Command. Still standing.", on = { home = true, join = true } },
	{ img = 136166410317002, title = "TUNNEL 7", line = "You have been here before.", on = { road = true }, again = true },
	-- the posters: each side prints in its own language, English under it
	{ poster = 107387560792316, title = "THE FIRST NIGHT", line = "By morning this was on every wall in the north.", on = { road = true, home = true, ward = true, join = true } },
	{ poster = 94978915700714, title = "THE DEFENSE FORCE", line = "Half of them had never held a rifle.", on = { home = true, join = true, ward = true } },
	{ poster = 128588543652742, title = "THE LAST GATE", line = "The orders at the Sanctuary are three words long.", on = { home = true, join = true } },
	{ poster = 105651809913500, title = "THE PACIFIC COALITION", line = "Printed the day the marines landed.", on = { home = true, join = true, road = true } },
	{ poster = 119820671210352, title = "THE KEGARE", line = "It was in the water first.", on = { ward = true, home = true, road = true, join = true } },
	{ poster = 71684895655740, title = "THE BITE", line = "You have about six hours. Most people lie about it.", on = { ward = true, road = true, home = true } },
	{ poster = 109605855689974, title = "AFTER DARK", line = "It learns voices. It starts with your family.", on = { ward = true, road = true, join = true } },
	{ poster = 94535015255824, title = "THE DEAD", line = "The warning came two days too late.", on = { ward = true, road = true, home = true } },
	{ poster = 106818296692490, title = "THE EVACUATION", line = "They told everyone to go south. So did the water.", on = { road = true, join = true } },
	{ poster = 72290752296345, title = "SIGNAL 121", line = "If it knows your name, turn it off.", on = { road = true, ward = true, join = true } },
	{ poster = 120208256632778, title = "THE UNION", line = "They think they came to save the north.", on = { road = true, ward = true, join = true } },
	{ poster = 102119032430577, title = "THE FEDERATION", line = "The beach took nine hours.", on = { road = true, join = true, home = true } },
	{ poster = 123840965771672, title = "WAR BONDS", line = "The boat has not been built yet.", on = { home = true, road = true } },
	{ poster = 135306635332177, title = "THE DRAGON NATION", line = "Nobody asked them to come.", on = { road = true, ward = true } },
	{ poster = 88317113103442, title = "THE GREAT NATION", line = "The only army here that wants to leave.", on = { road = true, home = true } },
	{ poster = 109560956889485, title = "THE SHIP HOME", line = "It waits for one day. Then it leaves.", on = { home = true, join = true } },
	{ poster = 136911990430550, title = "THE REPAIR STOP", line = "The ice is real. Nobody knows where he gets it.", on = { road = true, home = true } },
	-- the new Ward (Dec 25 2026)
	{ img = 136516168899277, key = "story", title = "THE WARD", line = "It went dark at 02:40. Something under it is awake.", on = { ward = true, join = true } },
	{ img = 122424184779560, key = "war", title = "HOSHIZORA STREET", line = "Two armies, and the dead in between.", on = { war = true, join = true } },
	-- WAR: what each army hangs up in its own streets
	{ poster = 73125794194181, army = "Union", title = "THE UNION", line = "The harbour fell first. Now they want the town.", on = { war = true } },
	{ poster = 73257749307695, army = "Sakura", title = "SAKURA COUNTRY", line = "They grew up on these streets.", on = { war = true } },
	{ poster = 133883571923793, army = "Federation", title = "THE FEDERATION", line = "The marines were told it would take a day.", on = { war = true } },
	{ poster = 76207024346228, army = "Dragon", title = "THE DRAGON NATION", line = "They came to keep a promise to the Union.", on = { war = true } },
	{ poster = 140163659680305, army = "Great", title = "THE GREAT NATION", line = "They gave their word. Not their sons.", on = { war = true } },
	{ poster = 122354500912707, army = "Jade", title = "JADE ISLAND", line = "The lighthouse has not gone out once.", on = { war = true } },
	{ poster = 112694007060811, title = "TUNNEL 7", line = "They moved it on the fourteenth of May.", on = { road = true }, again = true },
	{ poster = 82106587378810, title = "DIRECTIVE ZERO", line = "This one was never meant to be found.", on = { road = true }, again = true },
}
S.TIPS = {
	join = { "Every shot is heard.", "What you carry is lost if you die. What is in the stash is safe.", "Kick a staggered one down, then finish it on the ground.", "Nothing crosses the torii." },
	war = { "Every place you hold gives points. So does every kill.", "Press [P] to change your class.", "The dead attack both sides.", "Spells are sealed here.", "You cannot lose your own gear here." },
}
-- the sound of each trip, quiet, under the picture (recorded by Neon)
S.SND = { into = 112266189819365, road = 131310426331692, ward = 133533395939504, home = 131635028555865, war = { 99505921910703, 82676716816645, 109346933516992 } }
local rng = Random.new()
function S.pick(to, again, army)
	local list = {}
	for _, a in ipairs(S.ART) do if a.on[to] and (not a.again or again) and (a.poster or a.img ~= 0) then table.insert(list, a) end end
	if to == "war" and army and rng:NextNumber() < 0.6 then for _, a in ipairs(list) do if a.army == army then return a end end end -- your own side
	local photos, posters = {}, {}
	for _, a in ipairs(list) do table.insert(a.img and photos or posters, a) end
	local from = (#posters == 0 or (#photos > 0 and rng:NextNumber() < 0.5)) and photos or posters -- half the time a picture, half the time a poster
	return from[rng:NextInteger(1, math.max(1, #from))] or S.ART[4]
end

local function new(class, props)
	local o = Instance.new(class)
	local parent = props.Parent
	props.Parent = nil
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function frame(p) p.BorderSizePixel = 0 return new("Frame", p) end
local function text(parent, name, t, font, size, col, pos, sz, o)
	o = o or {}
	return new("TextLabel", { Name = name, Parent = parent, BackgroundTransparency = 1, Text = t, FontFace = font, TextSize = size, TextColor3 = col, Position = pos, Size = sz,
		AnchorPoint = o.anchor or Vector2.zero, TextXAlignment = o.x or Enum.TextXAlignment.Left, TextYAlignment = o.y or Enum.TextYAlignment.Center, TextWrapped = o.wrap == true, ZIndex = 6, TextTransparency = o.t or 0 })
end
local function tw(o, t, props, style, dir)
	local x = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	x:Play()
	return x
end
local function url(id) return "rbxassetid://" .. id end

-- the sound: a swell when the screen comes up, then the trip itself (truck, helicopter, far guns)
local function hum(gui, to)
	local bed = S.SND[to]
	local function snd(id, vol, loop)
		if type(id) ~= "number" or id == 0 then return nil end
		local s = new("Sound", { Name = "Hum", SoundId = url(id), Volume = loop and 0 or vol, Looped = loop == true, Parent = gui })
		s:Play()
		if loop then tw(s, 1.2, { Volume = vol }) end
		return s
	end
	snd(S.SND.into, 0.3)
	if type(bed) == "table" then
		task.spawn(function() while gui.Parent do task.wait(rng:NextNumber(0.8, 2.6)) if gui.Parent then snd(bed[rng:NextInteger(1, #bed)], rng:NextNumber(0.12, 0.3)) end end end)
	else snd(bed, 0.22, true) end
end

local Handle = {}
Handle.__index = Handle
local function handle(gui)
	local h = setmetatable({ gui = gui, black = gui:WaitForChild("Black"), p = gui:GetAttribute("P") or 0 }, Handle)
	local function rescale()
		local cam = workspace.CurrentCamera
		local v = cam and cam.ViewportSize or Vector2.new(1920, 1080)
		local s = math.clamp(math.min(v.Y / 1080, v.X / 1500), 0.4, 1.6)
		for _, d in ipairs(gui:GetDescendants()) do if d:IsA("UIScale") and d.Name == "Scale" then d.Scale = s end end
		gui.Black.Low.Size = UDim2.new(1 / s, 0, 0, 40)
	end
	rescale()
	h.conn = workspace.CurrentCamera and workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	local tips = gui:GetAttribute("Tips")
	tips = tips and string.split(tips, "|") or {}
	local tip = h.black.Low.Tip
	task.spawn(function()
		local i = rng:NextInteger(1, math.max(1, #tips))
		while gui.Parent and #tips > 1 do
			task.wait(5)
			if not gui.Parent or h.closing then return end
			i = i % #tips + 1
			tw(tip, 0.3, { TextTransparency = 1 })
			task.wait(0.32)
			if h.closing then return end
			tip.Text = tips[i]
			tw(tip, 0.4, { TextTransparency = 0 })
		end
	end)
	return h
end
function Handle:set(p, msg)
	self.p = math.max(self.p, math.clamp(p, 0, 1))
	self.gui:SetAttribute("P", self.p)
	tw(self.black.Track.Fill, 0.4, { Size = UDim2.fromScale(self.p, 1) })
	self.black.Low.Pct.Text = math.floor(self.p * 100 + 0.5) .. "%"
	if msg then self.black.Low.Status.Text = S.track(msg) end
end
-- everything that is drawn, with how solid it is when shown
local function each(black, fn)
	for _, d in ipairs(black:GetDescendants()) do
		local k = d:IsA("TextLabel") and "TextTransparency" or d:IsA("ImageLabel") and "ImageTransparency" or d:IsA("UIStroke") and "Transparency" or d:IsA("Frame") and "BackgroundTransparency"
		if k then fn(d, k) end
	end
end
function Handle:show(t)
	t = t or 0.6
	tw(self.black, math.min(t, 0.5), { BackgroundTransparency = 0 }, Enum.EasingStyle.Sine)
	tw(self.black.Top, t, { Size = UDim2.fromScale(1, S.BAR) }, Enum.EasingStyle.Quart)
	tw(self.black.Bottom, t, { Size = UDim2.fromScale(1, S.BAR) }, Enum.EasingStyle.Quart)
	each(self.black, function(d, k)
		local to = d:GetAttribute("To")
		if to and d.Name ~= "Photo" and d.Name ~= "Shadow" then tw(d, t + 0.2, { [k] = to }) end
	end)
	tw(self.black.Text.Rule, t + 0.5, { Size = UDim2.fromOffset(self.black.Text.Rule:GetAttribute("W") or 72, 3) }, Enum.EasingStyle.Quart)
	local photo = self.black:FindFirstChild("Photo", true)
	if photo then
		task.spawn(function() -- fades in when it has arrived, never pops
			pcall(function() ContentProvider:PreloadAsync({ photo }) end)
			if not photo.Parent or self.closing then return end
			tw(photo, 0.7, { ImageTransparency = photo:GetAttribute("To") or 0 }, Enum.EasingStyle.Sine)
			local sh = self.black:FindFirstChild("Shadow")
			if sh then tw(sh, 0.7, { BackgroundTransparency = sh:GetAttribute("To") or 0.55 }, Enum.EasingStyle.Sine) end
			self.seen = os.clock() + 0.7
		end)
		tw(photo, 16, { Size = photo:GetAttribute("Grow") }, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
	end
end
-- hold until the picture has been on screen for `sec` (it never waits longer than `max` for one that does not come)
function Handle:look(sec, max)
	local t0 = os.clock()
	while self.gui.Parent and (self.seen and os.clock() - self.seen < sec or not self.seen and os.clock() - t0 < max) do task.wait(0.1) end
end
function Handle:close(t)
	if self.closing then return end
	self.closing = true
	t = t or 0.7
	for _, s in ipairs(self.gui:GetChildren()) do if s:IsA("Sound") then tw(s, t, { Volume = 0 }) end end
	each(self.black, function(d, k) if d.Name ~= "Top" and d.Name ~= "Bottom" then tw(d, t * 0.6, { [k] = 1 }) end end)
	task.wait(t * 0.35)
	tw(self.black, t, { BackgroundTransparency = 1 }, Enum.EasingStyle.Sine)
	tw(self.black.Top, t, { Size = UDim2.fromScale(1, 0) }, Enum.EasingStyle.Quart)
	tw(self.black.Bottom, t, { Size = UDim2.fromScale(1, 0) }, Enum.EasingStyle.Quart)
	task.wait(t + 0.05)
	if self.conn then self.conn:Disconnect() end
	self.gui:Destroy()
end

function S.open(o)
	o = o or {}
	local to = o.to or "home"
	local art = o.art or (S.next and S.next[to]) or S.pick(to, o.again, o.army)
	if S.next then S.next[to] = nil end
	local gui = new("ScreenGui", { Name = o.name or "TravelScreen", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = o.order or 900, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	gui:SetAttribute("MenuOverlay", true) -- the title screen leaves it alone
	gui:SetAttribute("Going", to)
	local tips = o.tips or S.TIPS[to] or S.TIPS.join
	gui:SetAttribute("Tips", table.concat(tips, "|"))
	local black = frame({ Name = "Black", Parent = gui, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.INK, BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 1 })
	if art.img then
		new("ImageLabel", { Name = "Photo", Parent = black, BackgroundTransparency = 1, Image = url(art.img), ScaleType = Enum.ScaleType.Crop, AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.02, 1.02), ZIndex = 2 }):SetAttribute("Grow", UDim2.fromScale(1.1, 1.1))
	else -- a poster pasted on a dark wall, light from above
		local wall = frame({ Name = "Wall", Parent = black, Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(58, 54, 50), ZIndex = 1 })
		new("UIGradient", { Parent = wall, Rotation = 78, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(255, 246, 232)), ColorSequenceKeypoint.new(0.45, rgb(150, 142, 134)), ColorSequenceKeypoint.new(1, rgb(34, 32, 32)) }) })
		local sh = frame({ Name = "Shadow", Parent = black, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.735, 10, 0.5, 14), Size = UDim2.fromScale(0.72 * 0.75, 0.72), SizeConstraint = Enum.SizeConstraint.RelativeYY, Rotation = 1.6,
			BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.55, ZIndex = 2 })
		sh:SetAttribute("To", 0.55)
		new("ImageLabel", { Name = "Photo", Parent = black, BackgroundTransparency = 1, Image = url(art.poster), ScaleType = Enum.ScaleType.Fit, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.735, 0.5),
			Size = UDim2.fromScale(0.72 * 0.75, 0.72), SizeConstraint = Enum.SizeConstraint.RelativeYY, Rotation = 1.6, ImageColor3 = rgb(226, 220, 212), ZIndex = 3 }):SetAttribute("Grow", UDim2.fromScale(0.75 * 0.75, 0.75))
	end
	-- the corner the words stand in is darker
	local shade = frame({ Name = "Shade", Parent = black, Size = UDim2.fromScale(0.62, 1), BackgroundColor3 = C.INK, ZIndex = 4 })
	new("UIGradient", { Parent = shade, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(0.55, 0.62), NumberSequenceKeypoint.new(1, 1) }) })
	local floor = frame({ Name = "Floor", Parent = black, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.55), BackgroundColor3 = C.INK, ZIndex = 4 })
	new("UIGradient", { Parent = floor, Rotation = -90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) }) })
	frame({ Name = "Top", Parent = black, Size = UDim2.fromScale(1, 0), BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 5 })
	frame({ Name = "Bottom", Parent = black, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 5 })

	local OSW, TYPE, BODY = function(w) return face("Oswald", w) end, face("SpecialElite"), face("RobotoCondensed")
	local t = frame({ Name = "Text", Parent = black, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1 - S.BAR, 0), Size = UDim2.fromOffset(1500, 260), BackgroundTransparency = 1, ZIndex = 6 })
	new("UIScale", { Name = "Scale", Parent = t })
	if to == "join" then -- the game's own name, as on the title screen that comes next
		text(t, "Kicker", "A  SURVIVAL  HORROR  EXPERIENCE", OSW(), 16, C.RED, UDim2.fromOffset(122, 4), UDim2.fromOffset(900, 20))
		text(t, "Title", S.track("THE LAST NOOBIAN"), OSW(Enum.FontWeight.Bold), 84, C.BONE, UDim2.fromOffset(118, 28), UDim2.fromOffset(1300, 110))
	else
		text(t, "Kicker", S.track(o.where or (to == "home" and "GOING HOME" or "ON THE WAY")), OSW(Enum.FontWeight.Medium), 17, C.RED, UDim2.fromOffset(122, 24), UDim2.fromOffset(1200, 22))
		text(t, "Title", S.track(art.title), OSW(Enum.FontWeight.Bold), 68, C.BONE, UDim2.fromOffset(119, 48), UDim2.fromOffset(1380, 92))
	end
	local rule = frame({ Name = "Rule", Parent = t, Position = UDim2.fromOffset(122, 152), Size = UDim2.fromOffset(0, 3), BackgroundColor3 = C.RED, ZIndex = 6 })
	rule:SetAttribute("W", to == "join" and 440 or 72)
	text(t, "Line", to == "join" and "One night. One city. No one left to save." or art.line, TYPE, 22, C.SOFT, UDim2.fromOffset(122, 170), UDim2.fromOffset(1200, 30))
	if to == "join" then
		local r = frame({ Name = "Right", Parent = black, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 0, 1 - S.BAR, 0), Size = UDim2.fromOffset(900, 120), BackgroundTransparency = 1, ZIndex = 6 })
		new("UIScale", { Name = "Scale", Parent = r })
		text(r, "Place", art.title, OSW(Enum.FontWeight.Medium), 17, C.BONE, UDim2.new(1, -120, 0, 34), UDim2.fromOffset(760, 24), { anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right })
		text(r, "Time", art.line, TYPE, 15, C.DIM, UDim2.new(1, -120, 0, 60), UDim2.fromOffset(760, 20), { anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right })
	end
	-- the lower bar: tip on the left, progress on the right, a red line along its edge
	local low = frame({ Name = "Low", Parent = black, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 1 - S.BAR / 2), Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, ZIndex = 6 })
	new("UIScale", { Name = "Scale", Parent = low })
	text(low, "TipTag", "TIP", OSW(Enum.FontWeight.Medium), 17, C.RED, UDim2.fromOffset(122, 0), UDim2.new(0, 40, 1, 0))
	text(low, "Tip", tips[rng:NextInteger(1, #tips)], BODY, 19, C.SOFT, UDim2.fromOffset(166, 0), UDim2.new(1, -640, 1, 0))
	text(low, "Status", S.track(o.status or "LOADING"), OSW(), 14, C.DIM, UDim2.new(1, -186, 0, 0), UDim2.new(0, 400, 1, 0), { anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right })
	text(low, "Pct", "0%", OSW(Enum.FontWeight.Medium), 17, C.BONE, UDim2.new(1, -120, 0, 0), UDim2.new(0, 60, 1, 0), { anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right })
	local track = frame({ Name = "Track", Parent = black, Position = UDim2.fromScale(0, 1 - S.BAR), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = rgb(40, 40, 42), ZIndex = 6 })
	frame({ Name = "Fill", Parent = track, Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.RED, ZIndex = 7 })

	-- start from nothing; show() brings each part to where it belongs
	each(black, function(d, k)
		if d.Name == "Top" or d.Name == "Bottom" then return end
		if d:GetAttribute("To") == nil then d:SetAttribute("To", d[k]) end
		d[k] = 1
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local h = handle(gui)
	hum(gui, to)
	if o.p then h:set(o.p) end
	if o.instant then
		black.BackgroundTransparency = 0
		black.Top.Size, black.Bottom.Size = UDim2.fromScale(1, S.BAR), UDim2.fromScale(1, S.BAR)
	end
	h:show(o.fade)
	return h
end

-- fetch the pictures for the next trip while nothing else is going on
function S.warm(to, again, army)
	local list = {}
	S.next = S.next or {}
	S.next[to] = S.pick(to, again, army) -- the one that will be shown, and only that one is fetched
	for _, a in ipairs({ S.next[to] }) do
		do
			local i = Instance.new("ImageLabel")
			i.Image = url(a.img or a.poster)
			table.insert(list, i)
		end
	end
	pcall(function() ContentProvider:PreloadAsync(list) end)
end

function S.adopt(gui)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	for _, s in ipairs(gui:GetChildren()) do if s:IsA("Sound") then s:Destroy() end end
	hum(gui, gui:GetAttribute("Going") or "road")
	return handle(gui)
end
return S
