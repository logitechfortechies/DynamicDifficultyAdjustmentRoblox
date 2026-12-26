-- TravelClient
local Keybinds = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Keybinds")) -- Settings > CONTROLS
--
-- Client side of moving between places (LobbyService / QueueService):
--   * the queue panel while you stand in a queue pad in the Sanctuary: the
--     mode, your squad and the countdown (step away to leave)
--   * the army convoy (Survival): its Humvees idle with their lights on while a
--     squad gathers and drive off when it departs - animated here on every
--     client from the pad's State / DepartedAt, like the extraction vehicles.
--     Boarded players are hidden: they're inside.
--   * the departure itself: a cut to black (climbing in), the engine, a
--     roadside shot of the convoy pulling away, then the loading screen.
--   * the loading screen, handed to TeleportService:SetTeleportGui so it stays
--     up through the teleport; ReplicatedFirst.ArrivalScreen fades it out on
--     the other side once the place has loaded.
--   * match place: the Humvee that dropped the squad off (Workspace.DropConvoy)
--     drives away down the street a few seconds after they arrive.
--   * a failed teleport puts you back with the reason on screen

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService   = game:GetService("TeleportService")
local RunService        = game:GetService("RunService")
local SoundService      = game:GetService("SoundService")

local player      = Players.LocalPlayer
local camera      = workspace.CurrentCamera
local HG          = ReplicatedStorage:WaitForChild("HorrorGame")
local MenuKit     = require(HG:WaitForChild("Modules"):WaitForChild("MenuKit"))
local PlaceConfig = require(HG.Modules:WaitForChild("PlaceConfig"))
local queueEvent  = HG:WaitForChild("Remotes"):WaitForChild("QueueEvent")

local C = MenuKit.C
local frame, text, new, tween = MenuKit.frame, MenuKit.text, MenuKit.new, MenuKit.tween
local IS_LOBBY = PlaceConfig.isLobby()

local SND = {
	door   = "rbxassetid://142897445",  -- Humvee door shut (A-Chassis kit)
	start  = "rbxassetid://1724601063", -- engine start
	engine = "rbxassetid://1493012080", -- engine loop
}

local function now() return workspace:GetServerTimeNow() end

---------------------------------------------------------------------------
-- Loading screen (survives the teleport)
---------------------------------------------------------------------------
local loading = nil

-- Night shots of the current ward, dynamic lights on (29 Nov 2026; sources in Assets/Loading/ward_*.jpg)
local WARD_SHOTS = {
	{ img = "rbxassetid://115262813170876", spot = "SHIMOKAWA CASTLE  \u{00B7}  OLD TOWN" },
	{ img = "rbxassetid://105749131091444", spot = "GINZA SHOTENGAI  \u{00B7}  KAMIYAMA STREET" },
	{ img = "rbxassetid://138061105390326", spot = "SHIMOKAWA GENERAL  \u{00B7}  NORTH WARD" },
	{ img = "rbxassetid://120461829482020", spot = "THE OLD BRIDGE  \u{00B7}  WEST CROSSING" },
	{ img = "rbxassetid://97556657607384",  spot = "SAKURA PARK  \u{00B7}  EVACUATION ROUTE" },
}
-- Dec 22 2026: one short line each; nobody reads a paragraph on a loading screen
local HINTS_WARD = {
	"Every shot is heard.",
	"Press [F] just before they hit you. They stumble. Kick them.",
	"What you carry is lost if you die. What is in the stash is safe.",
	"No flare gun or radio, no ride home.",
	"Aim for the head.",
	"Hold [E] on a body. Bring what you find to the shrine and learn a spell.",
	"[H] heals. [Tab] is your bag.",
	"Hurt one of them and all of them know where you are.",
}
local HINTS_ROAD = {
	"No fuel, no drive. Red cans are fuel.",
	"Every 10 km there is a rest stop. It is safe there.",
	"The farther you get, the more your loot is worth.",
	"Press [P] at a rest stop to fly home with everything you carry.",
	"At night they run. Keep driving.",
	"Someone should be on the roof gun.",
	"The truck can die too. Repair kits fix it.",
}
local HINTS_HOME = {
	"Put your loot in the stash. It is safe there.",
	"The shrine turns what you find into spells.",
	"The workbench makes your guns better.",
	"Press [P] when you want to go back out.",
}
local HINTS_CAMPAIGN = {
	"Chapter 1 starts at the army post. Read what they left behind.",
	"The arcade generator makes noise. Be ready before you start it.",
	"Look for the name \u{68EE} in Sakuragaoka. The doctor's key is there.",
	"They wait on both sides of the Old Bridge.",
	"Something lives in the castle well.",
}

local function trackText(s)
	local out = {}
	for _, cp in utf8.codes(s) do table.insert(out, utf8.char(cp)) end
	return table.concat(out, "\u{2009}")
end

local function buildLoading(title, kicker, note)
	local g = new("ScreenGui", { Name = "TravelScreen", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 900,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	local black = frame(g, { Name = "Black", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(7, 8, 10), BackgroundTransparency = 1, ClipsDescendants = true })
	new("UIGradient", { Parent = black, Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(22, 24, 28), Color3.fromRGB(6, 7, 9)) })

	-- Subtle atmospheric Ward backdrop photo + heavy dark veil (cohesive with start LoadingScreen)
	local upT = type(title) == "string" and title:upper() or ""
	local upN = type(note) == "string" and note:upper() or ""
	local upK = type(kicker) == "string" and kicker:upper() or ""
	local isCampaign = upT:find("LIGHT") or upT:find("STORM") or upT:find("ECLIPSE") or upN:find("LIGHT") or upN:find("STORM") or upN:find("ECLIPSE") or upK:find("CHAPTER") or upK:find("KESTREL")
	local isSanctuary = type(title) == "string" and (title:upper():find("SANCTUARY") ~= nil or title:upper():find("HOME") ~= nil)
	local isRoad = type(title) == "string" and title:upper():find("HIGHWAY") ~= nil
	local shot = isCampaign and WARD_SHOTS[1] or WARD_SHOTS[math.random(1, #WARD_SHOTS)]
	if not isSanctuary then
		local bgImg = new("ImageLabel", { Name = "WardPhoto", Size = UDim2.fromScale(1.06, 1.06), Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Image = shot.img, ImageTransparency = 1,
			ScaleType = Enum.ScaleType.Crop, ZIndex = 1, Parent = black })
		bgImg:SetAttribute("To", 0.5)
		tween(bgImg, 14, { Size = UDim2.fromScale(1.13, 1.13) }, Enum.EasingStyle.Sine)
		-- dark veil: a band behind the title and a heavier floor under the tip and progress bar
		local veil = frame(black, { Name = "Veil", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(6, 7, 9), BackgroundTransparency = 1, ZIndex = 2 })
		veil:SetAttribute("To", 0)
		new("UIGradient", { Parent = veil, Rotation = 90, Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(0.33, 0.55), NumberSequenceKeypoint.new(0.62, 0.55),
			NumberSequenceKeypoint.new(0.82, 0.7), NumberSequenceKeypoint.new(1, 0.2) }) })
	end

	-- Rain streaks matching ReplicatedFirst.LoadingScreen
	local rainFolder = frame(black, { Name = "Rain", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 2 })
	local rain = {}
	for i = 1, 46 do
		local targetT = 0.88 + math.random() * 0.08
		local s = frame(rainFolder, { Name = "Drop" .. i, BackgroundColor3 = Color3.fromRGB(150, 160, 175), BackgroundTransparency = 1,
			Size = UDim2.fromOffset(1, math.random(60, 160)), Rotation = 14, ZIndex = 2,
			Position = UDim2.fromScale(math.random(), math.random()) })
		s:SetAttribute("To", targetT)
		s:SetAttribute("Speed", 0.25 + math.random() * 0.35)
		rain[i] = { f = s, speed = s:GetAttribute("Speed") }
	end

	-- 1920x1080 scaled layout matching start LoadingScreen
	local rt = frame(black, { Name = "Root", Size = UDim2.fromOffset(1920, 1080), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, ZIndex = 3 })
	local sc = new("UIScale", { Name = "Scale", Parent = rt })
	local vp = camera and camera.ViewportSize or Vector2.new(1920, 1080)
	sc.Scale = math.min(vp.X / 1920, vp.Y / 1080)

	local dispTitle = trackText((title or "SHIMOKAWA WARD"):upper())
	text(rt, dispTitle, { name = "Title", font = MenuKit.oswald(Enum.FontWeight.Bold), size = 104, color = C.BONE,
		sz = UDim2.fromOffset(1800, 120), pos = UDim2.fromOffset(960, 425), anchor = Vector2.new(0.5, 0.5),
		x = Enum.TextXAlignment.Center, z = 4 })
	local rule = frame(rt, { Name = "Rule", BackgroundColor3 = C.ACCENT, AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromOffset(960, 520), Size = UDim2.fromOffset(220, 3), ZIndex = 4 })
	rule:SetAttribute("To", 0)
	text(rt, trackText((kicker and kicker ~= "" and kicker or "ZOMBIE SURVIVAL HORROR"):upper()), { name = "Sub",
		font = MenuKit.oswald(Enum.FontWeight.Medium), size = 24, color = C.DIM,
		sz = UDim2.fromOffset(1200, 32), pos = UDim2.fromOffset(960, 558), anchor = Vector2.new(0.5, 0),
		x = Enum.TextXAlignment.Center, z = 4 })
	text(rt, isSanctuary and "聖域  ·  THE SANCTUARY" or isRoad and "常世死道  ·  360 KM TO TOKOYO" or ("下川区  ·  " .. (note and note ~= "" and note:upper() or shot.spot)), { name = "Place",
		font = MenuKit.gotham(Enum.FontWeight.Bold), size = 14, color = Color3.fromRGB(165, 68, 58),
		sz = UDim2.fromOffset(1200, 22), pos = UDim2.fromOffset(960, 604), anchor = Vector2.new(0.5, 0),
		x = Enum.TextXAlignment.Center, z = 4 })

	local hintPool = isSanctuary and HINTS_HOME or isRoad and HINTS_ROAD or isCampaign and HINTS_CAMPAIGN or HINTS_WARD
	local hintPick = Keybinds.fmt(hintPool[math.random(1, #hintPool)])
	text(rt, "TIP", { name = "TipTag", font = MenuKit.oswald(Enum.FontWeight.Medium), size = 18, color = C.ACCENT,
		sz = UDim2.fromOffset(60, 24), pos = UDim2.fromOffset(80, 948), x = Enum.TextXAlignment.Left, z = 4 })
	text(rt, hintPick, { name = "Tip", font = MenuKit.gotham(), size = 19, color = Color3.fromRGB(180, 176, 168),
		sz = UDim2.fromOffset(1620, 26), pos = UDim2.fromOffset(140, 948), x = Enum.TextXAlignment.Left, z = 4 })

	text(rt, trackText(isSanctuary and "GOING HOME" or "ON THE WAY"), { name = "Status",
		font = MenuKit.oswald(), size = 14, color = C.DIM, sz = UDim2.fromOffset(700, 18),
		pos = UDim2.fromOffset(80, 1004), x = Enum.TextXAlignment.Left, z = 4 })
	text(rt, "32%", { name = "Pct", font = MenuKit.gotham(), size = 14, color = C.DIM, sz = UDim2.fromOffset(200, 18),
		pos = UDim2.fromOffset(1840, 1004), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 4 })
	local trackBar = frame(rt, { Name = "Track", BackgroundColor3 = Color3.fromRGB(40, 42, 46),
		Position = UDim2.fromOffset(80, 1030), Size = UDim2.fromOffset(1760, 2), BackgroundTransparency = 1, ZIndex = 4 })
	trackBar:SetAttribute("To", 0)
	local fill = frame(trackBar, { Name = "Fill", BackgroundColor3 = C.ACCENT, Size = UDim2.fromScale(0.08, 1), ZIndex = 5 })
	fill:SetAttribute("To", 0)
	tween(fill, 4.5, { Size = UDim2.fromScale(0.38, 1) }, Enum.EasingStyle.Quad)

	-- Animate rain locally while on this place before teleport completes
	local rainConn
	rainConn = RunService.RenderStepped:Connect(function(dt)
		if not g.Parent then rainConn:Disconnect() return end
		for _, r in ipairs(rain) do
			local p = r.f.Position
			local y = p.Y.Scale + r.speed * dt
			local x = p.X.Scale - r.speed * dt * 0.25
			if y > 1.1 then y = -0.15; x = math.random() * 1.2 end
			r.f.Position = UDim2.fromScale(x, y)
		end
	end)

	-- Rotate tips while teleporting
	task.spawn(function()
		local idx = math.random(1, #hintPool)
		local ht = rt:FindFirstChild("Tip")
		while g.Parent and ht do
			task.wait(5)
			if not g.Parent then break end
			idx = idx % #hintPool + 1
			ht.Text = Keybinds.fmt(hintPool[idx])
		end
	end)

	-- Fade all text/bars in after the background settles
	for _, d in ipairs(black:GetDescendants()) do
		if d:IsA("TextLabel") then d:SetAttribute("To", d.TextTransparency); d.TextTransparency = 1
		elseif d:IsA("Frame") and d:GetAttribute("To") ~= nil then d.BackgroundTransparency = 1 end
	end
	return g
end

local function showLoading(title, kicker, note)
	if loading then loading:Destroy() end
	local g = buildLoading(title, kicker, note)
	loading = g
	g.Parent = player:WaitForChild("PlayerGui")
	tween(g.Black, 0.6, { BackgroundTransparency = 0 }, Enum.EasingStyle.Sine).Completed:Wait()
	if loading ~= g then return end
	for _, d in ipairs(g.Black:GetDescendants()) do
		local to = d:GetAttribute("To")
		if to then
			if d:IsA("TextLabel") then tween(d, 0.8, { TextTransparency = to }) elseif d:IsA("ImageLabel") then tween(d, 0.9, { ImageTransparency = to }) else tween(d, 0.8, { BackgroundTransparency = to }) end
		end
	end
	task.wait(0.8)
	-- the screen as it looks now is what shows during the teleport
	if loading == g then pcall(function() TeleportService:SetTeleportGui(g) end) end
end

local function hideLoading()
	local g = loading
	loading = nil
	if not g then return end
	pcall(function() TeleportService:SetTeleportGui(nil) end)
	for _, d in ipairs(g.Black:GetDescendants()) do
		if d:IsA("TextLabel") then tween(d, 0.3, { TextTransparency = 1 }) elseif d:IsA("ImageLabel") then tween(d, 0.4, { ImageTransparency = 1 }) elseif d:IsA("Frame") then tween(d, 0.3, { BackgroundTransparency = 1 }) end
	end
	tween(g.Black, 0.6, { BackgroundTransparency = 1 }, Enum.EasingStyle.Sine).Completed:Wait()
	g:Destroy()
end

RunService.Heartbeat:Connect(function()
	local l = loading and loading.Black:FindFirstChild("Loading")
	if l and l:GetAttribute("To") ~= nil and l.TextTransparency < 0.99 then
		l.TextTransparency = 0.25 + 0.35 * (0.5 + 0.5 * math.sin(os.clock() * 3))
	end
end)

local function oneShot(id, vol, parent)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = vol
	s.Parent = parent or SoundService
	s:Play()
	s.Ended:Once(function() s:Destroy() end)
	task.delay(8, function() if s.Parent then s:Destroy() end end)
	return s
end

---------------------------------------------------------------------------
-- Vehicles: a convoy's Humvees (lobby) or the drop-off Humvee (match place)
-- move from server time, so every client sees the same thing.
---------------------------------------------------------------------------
local vehicles = {} -- model -> state (see vehicleState)

local FADE  = 16             -- the last studs of a drive, over which a vehicle fades into the dark
local SQUAT = math.rad(1.6)  -- how far the body tips back as it pulls away
local SHAKE = 0.02           -- the body's engine shake while it runs (studs)

-- Every part's place relative to the vehicle's pivot is worked out once, so the
-- whole vehicle can be put anywhere along the road with one BulkMoveTo: the body
-- (with its squat and engine shake) and each wheel, turning as it rolls. Wheels
-- are the kit's Wheels.<name> parts; what turns is inside their "Parts" model.
-- the doors of the truck (TruckBoarding sets Door_<name> = when it was opened): hinge, how far it swings
local DOORS = { DoorFL = { CFrame.new(-4.26, 4.8, -2.76), 70 }, DoorFR = { CFrame.new(4.26, 4.8, -2.76), -70 }, DoorRL = { CFrame.new(-4.26, 4.8, 1.08), 70 }, DoorRR = { CFrame.new(4.26, 4.8, 1.08), -70 } }
local function doorK(e) -- the same swing as on the Highway (VehicleClient)
	if e < 0.12 then return 0 end
	if e < 0.4 then return (e - 0.12) / 0.28 end
	if e < 1.15 then return 1 end
	if e < 1.5 then return 1 - (e - 1.15) / 0.35 end
	return 0
end
local function vehicleState(m)
	local s = vehicles[m]
	if s then return s end
	local parked = m:GetAttribute("Parked")
	if typeof(parked) ~= "CFrame" then return nil end
	local pivot = m:GetPivot()
	s = { parked = parked, beams = {}, running = false, fade = 0, delay = m.Name == "Lead" and -0.5 or 0,
		parts = {}, rel = {}, door = {}, doorCF = {}, doorAt = {}, wheelOf = {}, wheels = {}, turned = {}, cframes = {},
		pitch = 0, phase = math.random() * 6.28, settled = false, gone = false, hinge = Vector3.zero }
	local turning = {}
	local wheelModel = m:FindFirstChild("Wheels")
	local rearZ = -math.huge
	for _, w in ipairs(wheelModel and wheelModel:GetChildren() or {}) do
		local spinning = w:FindFirstChild("Parts")
		if w:IsA("BasePart") and spinning then
			local centre = pivot:PointToObjectSpace(w.Position)
			table.insert(s.wheels, { axle = CFrame.new(centre), radius = math.max(w.Size.Y / 2, 0.3) })
			for _, d in ipairs(spinning:GetDescendants()) do
				if d:IsA("BasePart") then turning[d] = #s.wheels end
			end
			if centre.Z > rearZ then rearZ, s.hinge = centre.Z, Vector3.new(0, centre.Y, centre.Z) end -- squat about the rear axle
		end
	end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			local rel = pivot:ToObjectSpace(d.CFrame)
			local wi = turning[d]
			if wi then rel = s.wheels[wi].axle:ToObjectSpace(rel) end
			table.insert(s.parts, d)
			table.insert(s.rel, rel)
			table.insert(s.wheelOf, wi or 0)
			s.door[#s.parts] = d:GetAttribute("Door") or false
		elseif d:IsA("SpotLight") and d.Name == "Beam" then
			table.insert(s.beams, d)
		end
	end
	local root = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
	local engine = Instance.new("Sound")
	engine.Name = "Engine"
	engine.SoundId = SND.engine
	engine.Looped = true
	engine.Volume = 0
	engine.RollOffMaxDistance = 90
	engine.RollOffMinDistance = 8
	engine.Parent = root
	s.engine = engine
	vehicles[m] = s
	return s
end

-- puts the vehicle at cf (on the road), its body offset by bodyCF, its wheels
-- turned for `rolled` studs of travel
local function place(s, cf, bodyCF, rolled)
	for i, w in ipairs(s.wheels) do
		s.turned[i] = cf * w.axle * CFrame.Angles(-rolled / w.radius, 0, 0)
	end
	local body = cf * bodyCF
	local out, rel, wheelOf, turned = s.cframes, s.rel, s.wheelOf, s.turned
	for i = 1, #s.parts do
		local wi = wheelOf[i]
		local swing = s.door[i] and s.doorCF[s.door[i]]
		out[i] = (wi > 0 and turned[wi] or swing and body * swing or body) * rel[i]
	end
	workspace:BulkMoveTo(s.parts, out, Enum.BulkMoveMode.FireCFrameChanged)
end

-- distance driven d seconds after pulling away: eases off the kerb, then cruises
local function driven(d)
	if d <= 0 then return 0 end
	if d < 3 then return 1.6 * d * d end
	return 14.4 + 9.6 * (d - 3)
end

local function drive(m, running, departedAt, maxDist, dt)
	local s = vehicleState(m)
	if not s then return end
	local dist, speed, accelerating, gone = 0, 0, false, false
	if departedAt then
		local d = now() - departedAt - s.delay
		dist = driven(d)
		if dist > maxDist then
			gone = true
		elseif d > 0 then
			speed = d < 3 and 3.2 * d or 9.6
			accelerating = d < 3
		end
	end

	-- engine and headlights
	local on = running and not gone
	if on ~= s.running then
		s.running = on
		for _, b in ipairs(s.beams) do b.Enabled = on end
		if on then s.engine:Play() else s.engine:Stop() end
	end
	if on then
		s.engine.Volume = 0.35 + 0.03 * speed
		s.engine.PlaybackSpeed = 0.75 + 0.05 * speed
	end

	-- fading into the dark at the end of the drive
	local fade = gone and 0 or math.clamp((dist - (maxDist - FADE)) / FADE, 0, 1)
	if fade ~= s.fade then
		s.fade = fade
		for _, p in ipairs(s.parts) do p.LocalTransparencyModifier = fade end
	end
	if gone then
		if not s.gone then
			s.gone, s.settled = true, false
			place(s, s.parked - Vector3.new(0, 600, 0), CFrame.identity, 0)
		end
		return
	end
	s.gone = false

	-- the body tips back as it pulls away and shakes while the engine runs
	s.pitch += ((accelerating and SQUAT or 0) - s.pitch) * math.min(1, dt * 5)
	local swinging = false
	for name, d in pairs(DOORS) do
		local t = m:GetAttribute("Door_" .. name)
		local e = t and now() - t
		if e and e >= 0 and e < 1.6 then
			swinging = true
			s.doorCF[name] = d[1] * CFrame.Angles(0, math.rad(d[2] * doorK(e)), 0) * d[1]:Inverse()
			local step = e >= 1.42 and 2 or e >= 0.12 and 1 or 0
			if s.doorAt[name] ~= t + step and step > 0 then
				s.doorAt[name] = t + step
				oneShot(SND.door, step == 2 and 0.6 or 0.25, m.PrimaryPart)
			end
		else
			s.doorCF[name] = nil
		end
	end
	local still = not on and dist == 0 and math.abs(s.pitch) < 1e-4 and not swinging
	if still and s.settled then return end
	s.settled = still
	if still then s.pitch = 0 end
	local h = s.hinge
	local bodyCF = CFrame.new(0, on and SHAKE * math.sin(os.clock() * 43 + s.phase) or 0, 0)
		* CFrame.new(h) * CFrame.Angles(s.pitch, 0, 0) * CFrame.new(-h)
	place(s, s.parked * CFrame.new(0, 0, -dist), bodyCF, dist) -- the front is the pivot's look direction
end

local function convoyPads()
	local lobby = workspace:FindFirstChild("Lobby")
	local folder = lobby and lobby:FindFirstChild("QueuePads")
	return folder and folder:GetChildren() or {}
end

-- boarded squads are inside the Humvees
local hiddenChars = {}
local function setHidden(char, on)
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("Decal") then d.LocalTransparencyModifier = on and 1 or 0 end
	end
end

RunService.Heartbeat:Connect(function(dt)
	for m in pairs(vehicles) do
		if not m.Parent then vehicles[m] = nil end -- streamed out or rebuilt
	end
	-- lobby convoys
	for _, pad in ipairs(convoyPads()) do
		local list = pad:FindFirstChild("Vehicles")
		if list then
			local state = pad:GetAttribute("State")
			local departedAt = pad:GetAttribute("DepartedAt")
			local running = state == "Counting" or state == "Departing"
			for _, v in ipairs(list:GetChildren()) do
				if v:IsA("Model") then drive(v, running, state == "Departing" and departedAt or nil, pad:GetAttribute("Drive") or 90, dt) end
			end
		end
	end
	-- the match place's drop-off Humvee
	local drop = workspace:FindFirstChild("DropConvoy")
	if drop then
		local departAt = drop:GetAttribute("DepartAt")
		for _, v in ipairs(drop:GetChildren()) do
			if v:IsA("Model") then drive(v, departAt ~= nil, departAt, drop:GetAttribute("Drive") or 110, dt) end
		end
	end
	-- hide boarded players
	for _, p in ipairs(Players:GetPlayers()) do
		local char = p.Character
		if char then
			local boarded = p:GetAttribute("Boarded") == true and char:GetAttribute("InVehicle") ~= true -- in a seat you can see them ride off
			if boarded and hiddenChars[char] == nil then
				hiddenChars[char] = true
				setHidden(char, true)
			elseif not boarded and hiddenChars[char] then
				hiddenChars[char] = nil
				setHidden(char, false)
			end
		end
	end
	for char in pairs(hiddenChars) do
		if not char.Parent then hiddenChars[char] = nil end
	end
end)

---------------------------------------------------------------------------
-- Departure by convoy (the squad's own clients)
---------------------------------------------------------------------------
local cinematic = nil -- { gui, stop = bool }

local function endCinematic()
	if not cinematic then return end
	cinematic.stop = true
	RunService:UnbindFromRenderStep("ConvoyCam")
	require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Cine")).release("convoy")
	if cinematic.gui then cinematic.gui:Destroy() end
	cinematic = nil
	if _G.ApplyMouseMode then pcall(_G.ApplyMouseMode) end
end

local function convoyDeparture(pad, rollAt, def)
	local transport = pad:FindFirstChild("Vehicles") and pad.Vehicles:FindFirstChild("Transport")
	local parked = transport and transport:GetAttribute("Parked")
	if typeof(parked) ~= "CFrame" then
		showLoading(def.map or "SHIMOKAWA WARD", "ARMY CONVOY   \u{00B7}   EN ROUTE", def.title)
		return
	end
	endCinematic()
	local gui = new("ScreenGui", { Name = "ConvoyCut", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 899,
		Parent = player:WaitForChild("PlayerGui") })
	local black = frame(gui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1 })
	local bars = {}
	for i, anchor in ipairs({ 0, 1 }) do
		bars[i] = frame(gui, { Size = UDim2.fromScale(1, 0), Position = UDim2.fromScale(0, anchor), AnchorPoint = Vector2.new(0, anchor),
			BackgroundColor3 = Color3.new(0, 0, 0) })
	end
	local cin = { gui = gui, stop = false }
	cinematic = cin

	-- climbing in
	tween(black, 0.35, { BackgroundTransparency = 0 }).Completed:Wait()
	if cin.stop then return end
	oneShot(SND.door, 0.7)
	-- up the road, the convoy coming at the lens with its lights on
	local look, right = parked.LookVector, parked.RightVector
	local camPos = parked.Position + look * 40 - right * 6.5 + Vector3.new(0, 5.4, 0)
	require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Cine")).take("convoy", { keep = { cinematic and cinematic.gui }, body = true })
	RunService:BindToRenderStep("ConvoyCam", Enum.RenderPriority.Camera.Value + 2, function()
		local target = transport:GetPivot().Position + Vector3.new(0, 3.2, 0)
		camera.CFrame = CFrame.lookAt(camPos, target)
		camera.FieldOfView = 52
	end)
	for _, b in ipairs(bars) do tween(b, 0.6, { Size = UDim2.fromScale(1, 0.1) }) end
	task.wait(0.3)
	if cin.stop then return end
	tween(black, 0.6, { BackgroundTransparency = 1 })
	task.delay(0.4, function() if not cin.stop then oneShot(SND.start, 0.6, transport.PrimaryPart) end end)
	-- watch it roll, then the loading screen
	local fadeAt = (rollAt or now()) + 2.6
	while now() < fadeAt and not cin.stop do task.wait() end
	if cin.stop then return end
	showLoading(def.map or "SHIMOKAWA WARD", "ARMY CONVOY   \u{00B7}   EN ROUTE TO THE WARD", def.title)
end

---------------------------------------------------------------------------
-- Queue panel (lobby), Dec 22 2026: the countdown, large, at the top of the screen: where you
-- are going, who with, [ENTER] go now, [X] get out. (It was a page of text on the right.)
---------------------------------------------------------------------------
local panelGui, pRoot, pNum, pUnit, pTitle, pNames, pFill, pHints
local hubDeploy = nil
local function queueAction(what)
	hubDeploy = hubDeploy or HG.Remotes:FindFirstChild("HubDeploy")
	if hubDeploy then MenuKit.sound(MenuKit.SND.click, 0.3) hubDeploy:FireServer(what) end
end
if IS_LOBBY then
	local KeyCapUI = require(HG.Modules:WaitForChild("KeyCapUI"))
	panelGui = new("ScreenGui", { Name = "QueuePanel", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 30, Enabled = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = player:WaitForChild("PlayerGui") })
	pRoot = frame(panelGui, { Name = "Panel", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 76), Size = UDim2.fromOffset(860, 168), BackgroundColor3 = C.INK, BackgroundTransparency = 0.12 })
	new("UIScale", { Name = "Scale", Parent = pRoot })
	frame(pRoot, { Name = "Edge", Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = C.ACCENT, ZIndex = 2 })
	pNum = text(pRoot, "", { font = MenuKit.oswald(Enum.FontWeight.Bold), size = 104, x = Enum.TextXAlignment.Center, sz = UDim2.fromOffset(200, 116), pos = UDim2.fromOffset(0, 14), z = 3 })
	pUnit = text(pRoot, MenuKit.track("LEAVING IN"), { font = MenuKit.oswald(Enum.FontWeight.Medium), size = 16, color = C.DIM, x = Enum.TextXAlignment.Center, sz = UDim2.fromOffset(200, 22), pos = UDim2.fromOffset(0, 130), z = 3 })
	frame(pRoot, { Size = UDim2.fromOffset(1, 120), Position = UDim2.fromOffset(204, 26), BackgroundColor3 = C.LINE, BackgroundTransparency = 0.75, ZIndex = 2 })
	pTitle = text(pRoot, "", { font = MenuKit.oswald(Enum.FontWeight.Bold), size = 38, sz = UDim2.fromOffset(620, 46), pos = UDim2.fromOffset(232, 20), z = 3 })
	pNames = text(pRoot, "", { size = 20, color = C.SOFT, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(600, 50), pos = UDim2.fromOffset(233, 68), z = 3 })
	pHints = frame(pRoot, { Name = "Hints", Position = UDim2.fromOffset(232, 118), Size = UDim2.fromOffset(600, 34), BackgroundTransparency = 1, ZIndex = 3 })
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 30), VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Parent = pHints })
	for i, h in ipairs({ { "Enter", "Go now", "__go" }, { "X", "Get out", "__leave" } }) do
		local row = KeyCapUI.hint(pHints, h[1], h[2], 30)
		row.LayoutOrder = i
		for _, d in ipairs(row:GetChildren()) do
			if d:IsA("GuiObject") then
				local hit = new("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 6, Parent = d })
				hit.Activated:Connect(function() queueAction(h[3]) end)
			end
		end
	end
	pFill = frame(pRoot, { Name = "Time", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = C.ACCENT, ZIndex = 3 })
	game:GetService("UserInputService").InputBegan:Connect(function(input, gp)
		if gp or not panelGui.Enabled or not player:GetAttribute("QueuePad") then return end
		if input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.ButtonA then queueAction("__go")
		elseif input.KeyCode == Enum.KeyCode.X or input.KeyCode == Enum.KeyCode.ButtonB then queueAction("__leave") end
	end)
end

local message, messageUntil = nil, 0
local lastMode = nil
local function setMessage(msg)
	message, messageUntil = msg, os.clock() + 7
end

local total, lastLeft = 10, nil
local function refreshPanel()
	local padName = player:GetAttribute("QueuePad")
	local pads = workspace:FindFirstChild("Lobby") and workspace.Lobby:FindFirstChild("QueuePads")
	local pad = padName and pads and pads:FindFirstChild(padName)
	local hasMessage = message ~= nil and os.clock() < messageUntil
	local show = (pad ~= nil or hasMessage) and not _G.MENU_OPEN and loading == nil and cinematic == nil
		and not _G.FIELD_MENU_OPEN and not _G.HUB_OPEN and not _G.OVERLAY_OPEN
	panelGui.Enabled = show
	if not show then lastLeft = nil return end
	pRoot.Scale.Scale = math.clamp(camera.ViewportSize.Y / 1080, 0.6, 1.3)
	local mode = pad and pad:GetAttribute("Mode") or lastMode
	local def = PlaceConfig.MODES[mode or ""] or {}
	local chDef = mode == "Campaign" and PlaceConfig.getChapter and PlaceConfig.getChapter(pad and pad:GetAttribute("Chapter") or 1) or nil
	pTitle.Text = MenuKit.track(chDef and (chDef.tag .. "  \u{00B7}  " .. chDef.title) or def.title or mode or "")
	if hasMessage then
		pNum.Text, pNum.TextColor3 = "!", C.RED
		pUnit.Text = MenuKit.track("NO LUCK")
		pNames.Text = message
		pHints.Visible, pFill.Visible = false, false
		return
	end
	local state = pad:GetAttribute("State")
	pHints.Visible = state == "Counting"
	pFill.Visible = state == "Counting"
	if state == "Locked" then
		pNum.Text, pNum.TextColor3 = "\u{2013}", C.DIM
		pUnit.Text = MenuKit.track("CLOSED")
		pNames.Text = "Not open yet."
		return
	end
	local count, max = pad:GetAttribute("Count") or 0, pad:GetAttribute("Max") or def.squadMax or 4
	local list = {}
	for name in string.gmatch(pad:GetAttribute("Names") or "", "[^\n]+") do table.insert(list, name) end
	pNames.Text = table.concat(list, ",  ") .. (count < max and ("     (%d of %d)"):format(count, max) or "     (full)")
		.. (count > 1 and state == "Counting" and "\nEveryone presses " .. "ENTER to leave now." or "")
	local endsAt = pad:GetAttribute("EndsAt")
	pUnit.Text = MenuKit.track(state == "Departing" and "MOVING OUT" or "LEAVING IN")
	if state == "Departing" then
		pNum.Text, pNum.TextColor3 = "0", C.RED
	elseif endsAt then
		local t = math.max(0, endsAt - now())
		local left = math.ceil(t)
		if lastLeft == nil or t > total then total = math.max(1, t) end
		if lastLeft ~= nil and left ~= lastLeft and left <= 3 and left > 0 then MenuKit.sound(MenuKit.SND.hover, 0.35, 0.8) end
		lastLeft = left
		pNum.Text = tostring(left)
		pNum.TextColor3 = left <= 3 and C.RED or C.BONE
		pFill.Size = UDim2.new(math.clamp(t / total, 0, 1), 0, 0, 4)
	else
		pNum.Text, pNum.TextColor3 = "\u{2026}", C.DIM
	end
end

if IS_LOBBY then
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.1 then return end
		acc = 0
		local ok, err = pcall(refreshPanel)
		if not ok then warn("[TravelClient] " .. tostring(err)) end
	end)
	player:GetAttributeChangedSignal("QueuePad"):Connect(function()
		local padName = player:GetAttribute("QueuePad")
		if padName then
			local pads = workspace.Lobby:FindFirstChild("QueuePads")
			local pad = pads and pads:FindFirstChild(padName)
			if pad then lastMode = pad:GetAttribute("Mode") end
			MenuKit.sound(MenuKit.SND.hover, 0.25)
		end
	end)
end

---------------------------------------------------------------------------
-- Server events
---------------------------------------------------------------------------
queueEvent.OnClientEvent:Connect(function(ev)
	if type(ev) ~= "table" then return end
	if ev.kind == "depart" then
		local def = PlaceConfig.MODES[ev.mode] or {}
		local chDef = (ev.mode == "Campaign" and PlaceConfig.getChapter) and PlaceConfig.getChapter(ev.chapter or 1) or nil
		message = nil
		local pads = workspace:FindFirstChild("Lobby") and workspace.Lobby:FindFirstChild("QueuePads")
		local pad = pads and type(ev.pad) == "string" and pads:FindFirstChild(ev.pad)
		if chDef then
			MenuKit.sound(MenuKit.SND.click, 0.35)
			showLoading(def.map or "SHIMOKAWA WARD", "KESTREL 2   \u{00B7}   " .. chDef.tag .. " HELICOPTER INSERTION", chDef.title)
		elseif pad and pad:FindFirstChild("Vehicles") then
			convoyDeparture(pad, tonumber(ev.rollAt), def)
		else
			MenuKit.sound(MenuKit.SND.click, 0.35)
			showLoading(def.map or "SHIMOKAWA WARD", def.kicker, def.title)
		end
	elseif ev.kind == "leaving" then
		local extracted = ev.exit == "extract"
		showLoading("GOING HOME",
			extracted and "YOU MADE IT OUT" or "YOU DIED",
			extracted and "Loot secured. Store what you brought back at the stash chest." or "You made it back. Your gear didn't.")
	elseif ev.kind == "failed" then
		setMessage(type(ev.message) == "string" and ev.message:sub(1, 200) or "The teleport failed.")
		endCinematic()
		task.spawn(hideLoading)
		if not IS_LOBBY and _G.ShowHint and type(ev.message) == "string" then _G.ShowHint(ev.message:sub(1, 160), "locked") end
	end
end)

-- (trucks 1) Dec 24 2026

-- (cam 1) Dec 24 2026
