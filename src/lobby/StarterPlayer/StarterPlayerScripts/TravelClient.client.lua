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
	"Light the screen at the arcade. Someone may answer.",
	"The arcade generator makes noise. Be ready before you start it.",
	"The doctor kept the key. Third floor of the hospital.",
	"Nothing under the ground breaks. Everything above it does.",
	"Three jars came out of the well. They want to go back.",
}

local HINTS_WAR = {
	"Every place you hold gives points. So does every kill.",
	"Press [P] to change your class.",
	"The dead attack both sides.",
	"Spells are sealed here.",
	"You cannot lose your own gear here.",
	"Houses come down. Do not stay in one that is burning.",
}
local goingTo = nil -- the mode we are leaving for; nil on the way home
local ScreenKit = require(game:GetService("ReplicatedFirst"):WaitForChild("ScreenKit"))
local function showLoading(title, kicker, note)
	if loading then loading.gui:Destroy() end
	local up = tostring(title or ""):upper()
	local home, road = up:find("SANCTUARY") or up:find("HOME"), up:find("HIGHWAY")
	local war, story = not home and goingTo == "War", not home and goingTo == "Campaign"
	local tips = {}
	for i, h in ipairs(home and HINTS_HOME or road and HINTS_ROAD or war and HINTS_WAR or story and HINTS_CAMPAIGN or HINTS_WARD) do tips[i] = Keybinds.fmt(h) end
	local h = ScreenKit.open({ to = home and "home" or road and "road" or war and "war" or "ward", army = player:GetAttribute("Nation"), where = home and "GOING HOME" or up .. (note and note ~= "" and not road and "   \u{00B7}   " .. tostring(note):upper() or ""),
		status = home and "GOING HOME" or "ON THE WAY", tips = tips, p = 0.06, again = player:GetAttribute("BeenThroughLoop") == true })
	loading = h
	task.wait(0.7)
	if loading ~= h then return end
	h:set(0.38)
	task.wait(1) -- the screen as it looks now is what shows during the teleport
	if loading == h then pcall(function() TeleportService:SetTeleportGui(h.gui) end) end
end
task.delay(25, function() ScreenKit.warm(IS_LOBBY and "road" or "home", player:GetAttribute("BeenThroughLoop") == true) end)
local function hideLoading()
	local h = loading
	loading = nil
	if not h then return end
	pcall(function() TeleportService:SetTeleportGui(nil) end)
	h:close()
end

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
local CRANK = 1.15           -- (engine 1) how long the starter turns before the engine catches
local function smoke(m) -- the exhaust pipe (only the lobby's trucks have one)
	local at = m.PrimaryPart and m.PrimaryPart:FindFirstChild("Exhaust")
	if not at then return nil end
	local e = Instance.new("ParticleEmitter")
	e.Name, e.Texture, e.Rate, e.LightInfluence, e.LightEmission = "Smoke", "rbxasset://textures/particles/smoke_main.dds", 0, 1, 0
	e.Lifetime, e.Speed, e.Drag, e.SpreadAngle = NumberRange.new(0.9, 1.9), NumberRange.new(2.5, 5), 1.8, Vector2.new(13, 13)
	e.Rotation, e.RotSpeed, e.Acceleration, e.EmissionDirection = NumberRange.new(0, 360), NumberRange.new(-30, 30), Vector3.new(0.4, 1.5, 0), Enum.NormalId.Front
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 2.9) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.62), NumberSequenceKeypoint.new(0.3, 0.72), NumberSequenceKeypoint.new(1, 1) })
	e.Color = ColorSequence.new(Color3.fromRGB(70, 68, 66), Color3.fromRGB(120, 116, 110))
	e.Parent = at
	return e
end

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
	if typeof(parked) ~= "CFrame" or not m.PrimaryPart then return nil end
	local want = m:GetAttribute("Parts")
	if want then -- not all of it is here yet
		local n = 0
		for _, d in ipairs(m:GetDescendants()) do if d:IsA("BasePart") then n += 1 end end
		if n < want then return nil end
	end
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
		elseif d:IsA("PointLight") and d.Name == "Tail" then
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
	s.smoke = smoke(m)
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
	local dist, speed, accelerating, gone, rev = 0, 0, false, false, 0
	if departedAt then
		local d = now() - departedAt - s.delay
		dist = driven(d)
		if d > -1.3 and d < 0.5 then rev = math.sin(math.clamp((d + 1.3) / 1.8, 0, 1) * math.pi) end -- a foot on the pedal before it goes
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
		s.onAt, s.lit, s.caught = on and os.clock() or nil, nil, nil
		if on then
			if s.smoke then oneShot(SND.start, 0.5, m.PrimaryPart).RollOffMaxDistance = 90 end
		else
			s.engine:Stop()
			for _, b in ipairs(s.beams) do b.Enabled = false end
			if s.smoke then s.smoke.Rate = 0 end
		end
	end
	local e = s.onAt and os.clock() - s.onAt or 0
	local crank = s.smoke and CRANK or 0
	if on then
		if not s.lit and e >= crank * 0.72 then s.lit = true for _, b in ipairs(s.beams) do b.Enabled = true end end
		if not s.caught and e >= crank then
			s.caught = true
			s.engine:Play()
			if s.smoke then s.smoke:Emit(16) end
		end
		local up = s.caught and s.smoke and math.exp(-(e - crank) * 2.4) or 0 -- it catches with a roar and settles
		s.engine.Volume = s.caught and (0.35 + 0.03 * speed + 0.25 * up + 0.2 * rev) or 0
		s.engine.PlaybackSpeed = 0.75 + 0.05 * speed + 0.4 * up + 0.4 * rev
		if s.smoke then s.smoke.Rate = s.caught and (4 + 16 * rev + (accelerating and 16 or 0)) or 0 end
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
	local roll = 0
	if on and s.smoke then
		if e < crank then roll = math.rad(0.32) * math.sin(e * 40) * math.min(1, e * 5)      -- the starter rocks it
		else roll = math.rad(1.15) * math.exp(-(e - crank) * 4.2) * math.cos((e - crank) * 17) + math.rad(0.05) * math.sin(os.clock() * 31 + s.phase) + math.rad(0.35) * rev end
	end
	local bodyCF = CFrame.new(0, on and (e >= crank) and SHAKE * math.sin(os.clock() * 43 + s.phase) or 0, 0)
		* CFrame.new(h) * CFrame.Angles(s.pitch, 0, 0) * CFrame.new(-h) * CFrame.new(0, 1.9, 0) * CFrame.Angles(0, 0, roll) * CFrame.new(0, -1.9, 0)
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
		showLoading(def.map or "YOMIKAWA WARD", "ARMY CONVOY   \u{00B7}   EN ROUTE", def.title)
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
	local seenAt = os.clock()
	RunService:BindToRenderStep("ConvoyCam", Enum.RenderPriority.Camera.Value + 2, function()
		if rollAt and now() < rollAt + 0.55 then
			local k = os.clock() - seenAt
			camera.CFrame = CFrame.lookAt((parked * CFrame.new(8.1 - k * 0.25, 1.9 + k * 0.08, 13.6 - k * 0.5)).Position, (parked * CFrame.new(1.2, 3.3, -1)).Position)
			camera.FieldOfView = 46
			return
		end
		local target = transport:GetPivot().Position + Vector3.new(0, 3.2, 0)
		camera.CFrame = CFrame.lookAt(camPos, target)
		camera.FieldOfView = 52
	end)
	for _, b in ipairs(bars) do tween(b, 0.6, { Size = UDim2.fromScale(1, 0.1) }) end
	task.wait(0.3)
	if cin.stop then return end
	tween(black, 0.6, { BackgroundTransparency = 1 })
	-- watch it roll, then the loading screen
	local fadeAt = (rollAt or now()) + 3.2
	while now() < fadeAt and not cin.stop do task.wait() end
	if cin.stop then return end
	showLoading(def.map or "YOMIKAWA WARD", "ARMY CONVOY   \u{00B7}   EN ROUTE TO THE WARD", def.title)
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
	for i, h in ipairs({ { "Enter", "Go now", "__go" }, { require(HG.Modules:WaitForChild("Keybinds")).keyName("VehicleLeave"), "Get out", "__leave" } }) do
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
		elseif require(HG.Modules.Keybinds).is(input, "VehicleLeave") or input.KeyCode == Enum.KeyCode.ButtonB then queueAction("__leave") end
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
		goingTo = ev.mode
		local def = PlaceConfig.MODES[ev.mode] or {}
		local chDef = (ev.mode == "Campaign" and PlaceConfig.getChapter) and PlaceConfig.getChapter(ev.chapter or 1) or nil
		message = nil
		local pads = workspace:FindFirstChild("Lobby") and workspace.Lobby:FindFirstChild("QueuePads")
		local pad = pads and type(ev.pad) == "string" and pads:FindFirstChild(ev.pad)
		if chDef then
			MenuKit.sound(MenuKit.SND.click, 0.35)
			showLoading(def.map or "YOMIKAWA WARD", "KESTREL 2   \u{00B7}   " .. "BY HELICOPTER", chDef.title)
		elseif pad and pad:FindFirstChild("Vehicles") then
			convoyDeparture(pad, tonumber(ev.rollAt), def)
		else
			MenuKit.sound(MenuKit.SND.click, 0.35)
			showLoading(def.map or "YOMIKAWA WARD", def.kicker, def.title)
		end
	elseif ev.kind == "leaving" then
		goingTo = nil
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

-- (engine 1) Dec 26 2026

-- (door 1) Dec 26 2026
