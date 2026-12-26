-- ExtractionVehicles (client) - Nov 20 2026 rewrite (old version: ServerStorage.ScriptBackups.ExtractionVehicles_v1)
--
-- Draws the extraction vehicles from ReplicatedStorage.HorrorGame.Vehicles on every client,
-- placed each frame from ExtractionRoutes (the same maths the server uses), so motion is
-- smooth and in sync through server time:
--   Kestrel 2 (EVAC LZ): orbits, gun run, lands, doors slide open, lifts off. Rotors, beacons,
--     searchlight, rotor-wash dust and the rotor sound. Door-gun tracers come from AllyClient.
--   Convoy (CONVOY): two HMVs drive in, stop, doors open, loop round the yard and leave.
-- The squad that boards gets a letterboxed scene (two shots, then fade) before the teleport;
-- anyone with the Boarded attribute is hidden.

local RS = game:GetService("ReplicatedStorage")
local HG = RS:WaitForChild("HorrorGame")
if not require(HG:WaitForChild("Modules"):WaitForChild("PlaceConfig")).isMatch() then return end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")

local Routes = require(HG.Modules:WaitForChild("ExtractionRoutes"))
local templates = HG:WaitForChild("Vehicles", 30)
local points = workspace:WaitForChild("ExtractionPoints", 30)
if not templates or not points then return end
local lzPoint = points:WaitForChild("EvacLZ", 10)
local cvPoint = points:WaitForChild("Convoy", 10)
local player = Players.LocalPlayer

local ROTOR_SOUND = "rbxassetid://18630771616" -- UH-1 rotor loop (Creator Store, free)
local ENGINE_SOUND = "rbxassetid://1493012080"  -- diesel idle loop
local DOOR_SOUND = "rbxassetid://142897445"

local function now() return workspace:GetServerTimeNow() end
local smooth = Routes.smooth
local HIDDEN = CFrame.new(0, -600, 0)

local fx = Instance.new("Folder")
fx.Name = "ExtractionFX"
fx.Parent = workspace

---------------------------------------------------------------------------
-- vehicle rigs (local clones moved with BulkMoveTo)
---------------------------------------------------------------------------
local function rig(name)
	local t = templates:WaitForChild(name, 30)
	if not t then return nil end
	local m = t:Clone()
	for _, n in ipairs({ "Chassis", "Colliders", "Seats" }) do
		local x = m:FindFirstChild(n)
		if x then x:Destroy() end
	end
	local base = m.PrimaryPart.CFrame
	local r = { model = m, static = { parts = {}, offs = {} }, groups = {}, lights = {} }
	local function add(list, p, rel)
		table.insert(list.parts, p)
		table.insert(list.offs, rel:ToObjectSpace(p.CFrame))
	end
	add(r.static, m.PrimaryPart, base)
	for _, child in ipairs(m:GetChildren()) do
		if child:IsA("Model") then
			local kind = child:GetAttribute("Kind")
			if kind then
				local g = { parts = {}, offs = {}, kind = kind, name = child.Name,
					pivot = base:ToObjectSpace(child:GetPivot()), axis = child:GetAttribute("Axis") or Vector3.yAxis,
					travel = child:GetAttribute("Travel") or Vector3.zero, angle = child:GetAttribute("Angle") or 0 }
				local at = base * g.pivot
				for _, d in ipairs(child:GetDescendants()) do if d:IsA("BasePart") then add(g, d, at) end end
				table.insert(r.groups, g)
			else
				for _, d in ipairs(child:GetDescendants()) do if d:IsA("BasePart") then add(r.static, d, base) end end
			end
		elseif child.Name == "Lights" then
			for _, d in ipairs(child:GetChildren()) do
				if d:IsA("BasePart") then
					add(r.static, d, base)
					r.lights[d.Name] = d
				end
			end
		end
	end
	m.Parent = fx
	return r
end

local function place(r, cf, spin, doors, wheel)
	local parts, cfs = {}, {}
	for i, p in ipairs(r.static.parts) do
		parts[#parts + 1] = p
		cfs[#cfs + 1] = cf * r.static.offs[i]
	end
	for _, g in ipairs(r.groups) do
		local loc
		if g.kind == "spin" then
			loc = g.pivot * CFrame.fromAxisAngle(g.axis, spin * (g.name == "RotorTail" and 1.8 or 1))
		elseif g.kind == "slide" then
			loc = g.pivot + g.travel * doors
		elseif g.kind == "hinge" then
			loc = g.pivot * CFrame.fromAxisAngle(g.axis, math.rad(g.angle) * doors)
		elseif g.kind == "wheel" then
			loc = g.pivot * CFrame.fromAxisAngle(g.axis, wheel)
		else
			loc = g.pivot
		end
		local w = cf * loc
		for i, p in ipairs(g.parts) do
			parts[#parts + 1] = p
			cfs[#cfs + 1] = w * g.offs[i]
		end
	end
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

local function setLight(part, on)
	if not part then return end
	part.Transparency = on and 0 or 0.6
	local l = part:FindFirstChild("Light")
	if l then l.Enabled = on end
end

local function loopSound(parent, id, vol, minD, maxD)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Looped = true
	s.Volume = vol
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = minD
	s.RollOffMaxDistance = maxD
	s.Parent = parent
	return s
end

---------------------------------------------------------------------------
-- Kestrel 2
---------------------------------------------------------------------------
local heli = lzPoint and rig("TLN_Kestrel")
local heliSound, disc, wash
if heli then
	local root = heli.model.PrimaryPart
	heliSound = loopSound(root, ROTOR_SOUND, 2.2, 45, 950)
	heliSound:Play()
	-- faint rotor disc so the blades read as a blur in flight
	disc = Instance.new("Part")
	disc.Name = "RotorDisc"
	disc.Shape = Enum.PartType.Cylinder
	disc.Size = Vector3.new(0.15, 65.4, 65.4)
	disc.Anchored = true
	disc.CanCollide = false
	disc.CanQuery = false
	disc.CanTouch = false
	disc.CastShadow = false
	disc.Material = Enum.Material.SmoothPlastic
	disc.Color = Color3.fromRGB(28, 30, 28)
	disc.Transparency = 0.9
	disc.Parent = heli.model
	-- rotor wash: dust thrown off the pad when it's low
	wash = Instance.new("Part")
	wash.Name = "RotorWash"
	wash.Size = Vector3.new(40, 1, 40)
	wash.Transparency = 1
	wash.Anchored = true
	wash.CanCollide = false
	wash.CanQuery = false
	wash.CanTouch = false
	wash.CFrame = Routes.landed(nil) + Vector3.new(0, 0.6, 0)
	wash.Parent = fx
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "Dust"
	pe.Texture = "rbxasset://textures/particles/smoke_main.dds"
	pe.Color = ColorSequence.new(Color3.fromRGB(120, 104, 84))
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 4), NumberSequenceKeypoint.new(1, 16) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	pe.Lifetime = NumberRange.new(1.4, 2.4)
	pe.Speed = NumberRange.new(30, 46)
	pe.SpreadAngle = Vector2.new(85, 85)
	pe.Acceleration = Vector3.new(0, 4, 0)
	pe.Drag = 1.5
	pe.LightInfluence = 0.6
	pe.Rate = 0
	pe.Parent = wash
end

local spin, blink = 0, 0
local function updateHeli(dt, t)
	local cf, phase, doors = Routes.kestrel(lzPoint, nil, t)
	spin = (spin + dt * 27) % (math.pi * 2)
	place(heli, cf, spin, doors, 0)
	local rotor
	for _, g in ipairs(heli.groups) do if g.name == "RotorMain" then rotor = g end end
	if rotor and disc then
		disc.CFrame = cf * rotor.pivot * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, math.rad(90))
	end
	blink = (blink + dt) % 1.2
	setLight(heli.lights.BeaconTop, blink < 0.15)
	setLight(heli.lights.BeaconLow, blink > 0.6 and blink < 0.75)
	local night = Lighting.ClockTime > 17.5 or Lighting.ClockTime < 6.5
	setLight(heli.lights.Searchlight, night or phase ~= "orbit")
	local h = cf.Position.Y - Routes.landed(nil).Position.Y
	if wash then
		wash.Dust.Rate = h < 50 and (1 - h / 50) * 70 or 0
	end
	if heliSound then heliSound.PlaybackSpeed = phase == "landed" and 0.92 or 1.0 end
	return cf, phase
end

---------------------------------------------------------------------------
-- Convoy
---------------------------------------------------------------------------
local convoy = {}
if cvPoint then
	for i = 1, 2 do
		local r = rig("TLN_HMV")
		if r then
			r.sound = loopSound(r.model.PrimaryPart, ENGINE_SOUND, 0.9, 20, 320)
			table.insert(convoy, r)
		end
	end
end
local lastDoors = 0
local function updateConvoy(dt, t)
	local s, phase, doors, visible = Routes.convoy(cvPoint, t)
	for i, r in ipairs(convoy) do
		local si = s - (i - 1) * Routes.CONVOY_GAP
		local cf = Routes.routeCF(si)
		local show = visible and si > 2 and cf.X < (Routes.GATE_X or math.huge) -- outside the gate = gone
		if show then
			place(r, cf, 0, doors, si / 1.86)
		else
			place(r, HIDDEN, 0, 0, 0)
		end
		for _, n in ipairs({ "HeadL", "HeadR", "TailL", "TailR" }) do setLight(r.lights[n], show) end
		if show and not r.sound.IsPlaying then r.sound:Play() elseif not show and r.sound.IsPlaying then r.sound:Stop() end
		r.sound.PlaybackSpeed = phase == "leaving" and 1.25 or (phase == "arriving" and 1.1 or 0.9)
	end
	if (doors > 0.05) ~= (lastDoors > 0.05) and visible and convoy[1] then
		local snd = Instance.new("Sound")
		snd.SoundId = DOOR_SOUND
		snd.Volume = 0.8
		snd.Parent = convoy[1].model.PrimaryPart
		snd:Play()
		game:GetService("Debris"):AddItem(snd, 3)
	end
	lastDoors = doors
end

---------------------------------------------------------------------------
-- hide the squad once it's aboard
---------------------------------------------------------------------------
local hidden = {}
local function hideBoarded()
	for _, p in ipairs(Players:GetPlayers()) do
		local char = p.Character
		local on = p:GetAttribute("Boarded") == true
		if char and (on or hidden[p]) then
			for _, d in ipairs(char:GetDescendants()) do
				if d:IsA("BasePart") or d:IsA("Decal") then d.LocalTransparencyModifier = on and 1 or 0 end
			end
			hidden[p] = on or nil
		end
	end
end

---------------------------------------------------------------------------
-- the boarding scene for the local squad member
---------------------------------------------------------------------------
local camera = workspace.CurrentCamera
local gui = Instance.new("ScreenGui")
gui.Name = "ExtractionScene"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 60
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")
local function bar(top)
	local f = Instance.new("Frame")
	f.BackgroundColor3 = Color3.new(0, 0, 0)
	f.BorderSizePixel = 0
	f.Size = UDim2.new(1, 0, 0.12, 0)
	f.Position = top and UDim2.new(0, 0, -0.12, 0) or UDim2.new(0, 0, 1, 0)
	f.Parent = gui
	return f
end
local topBar, botBar = bar(true), bar(false)
local fade = Instance.new("Frame")
fade.BackgroundColor3 = Color3.new(0, 0, 0)
fade.BorderSizePixel = 0
fade.Size = UDim2.fromScale(1, 1)
fade.BackgroundTransparency = 1
fade.Parent = gui
local caption = Instance.new("TextLabel")
caption.BackgroundTransparency = 1
caption.Size = UDim2.new(0, 700, 0, 40)
caption.Position = UDim2.new(0, 90, 0.94, 0)
caption.AnchorPoint = Vector2.new(0, 0.5)
caption.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
caption.TextSize = 24
caption.TextXAlignment = Enum.TextXAlignment.Left
caption.TextColor3 = Color3.fromRGB(232, 224, 210)
caption.TextTransparency = 1
caption.Parent = gui

local scene = nil
local function startScene(pointName)
	scene = { point = pointName, fov = camera.FieldOfView, hud = {} }
	gui.Enabled = true
	-- the HUD steps aside for the scene
	for _, g in ipairs(player.PlayerGui:GetChildren()) do
		if g:IsA("ScreenGui") and g ~= gui and g.Enabled then
			g.Enabled = false
			table.insert(scene.hud, g)
		end
	end
	_G.CINEMATIC = true
	require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Cine")).take("extraction", { keep = { gui }, body = true })
	TweenService:Create(topBar, TweenInfo.new(0.6), { Position = UDim2.new(0, 0, 0, 0) }):Play()
	TweenService:Create(botBar, TweenInfo.new(0.6), { Position = UDim2.new(0, 0, 0.88, 0) }):Play()
	caption.Text = pointName == "EvacLZ" and "KESTREL 2   \u{00B7}   EVAC LZ" or "SDF CONVOY   \u{00B7}   SOUTH YARD"
	TweenService:Create(caption, TweenInfo.new(1.0), { TextTransparency = 0 }):Play()
end
local function endScene()
	if not scene then return end
	require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Cine")).release("extraction")
	for _, g in ipairs(scene.hud) do if g.Parent then g.Enabled = true end end
	scene = nil
	_G.CINEMATIC = nil
	topBar.Position = UDim2.new(0, 0, -0.12, 0)
	botBar.Position = UDim2.new(0, 0, 1, 0)
	fade.BackgroundTransparency = 1
	caption.TextTransparency = 1
	gui.Enabled = false
end

local function sceneCamera(t)
	local pn = player:GetAttribute("Extracting")
	local t0 = player:GetAttribute("ExtractStart")
	if not pn or not t0 then endScene() return end
	if not scene then startScene(pn) end
	local e = t - t0
	local pos, look
	if pn == "EvacLZ" then
		local landed = Routes.landed(nil)
		if e < 3.2 then
			local k = smooth(e / 3.2)
			pos = (landed * CFrame.new(-30 + 6 * k, 3.5 + 1.5 * k, 8 - 6 * k)).Position
			look = (landed * CFrame.new(-4, 6, -12)).Position
		else
			local hcf = Routes.kestrel(lzPoint, nil, t)
			pos = (landed * CFrame.new(-62, 12, 46)).Position
			look = hcf.Position + Vector3.new(0, 8, 0)
		end
	else
		local lead = Routes.routeCF(Routes.STOP_S)
		if e < 3.4 then
			local k = smooth(e / 3.4)
			pos = (lead * CFrame.new(-18 + 4 * k, 4.5, 30 - 4 * k)).Position
			look = (lead * CFrame.new(0, 5, 4)).Position
		else
			-- from the middle of the yard, watching the convoy swing round and leave
			local s = Routes.convoy(cvPoint, t)
			local centre = cvPoint:FindFirstChild("Center") and cvPoint.Center.Position or lead.Position
			pos = centre + Vector3.new(21, 6, 2)
			look = Routes.routeCF(math.max(s - Routes.CONVOY_GAP * 0.5, 0)).Position + Vector3.new(0, 4, 0)
		end
	end
	camera.CFrame = CFrame.lookAt(pos, look)
	camera.FieldOfView = 55
	local fadeAt = Routes.TELEPORT_AT - 1.0
	fade.BackgroundTransparency = e > fadeAt and math.clamp(1 - (e - fadeAt) / 0.8, 0, 1) or 1
	if e > 5.5 then caption.TextTransparency = math.clamp((e - 5.5) / 0.8, 0, 1) end
end

---------------------------------------------------------------------------
local accHide = 0
RunService:BindToRenderStep("ExtractionVehicles", Enum.RenderPriority.Camera.Value + 2, function(dt)
	local t = now()
	if heli then updateHeli(dt, t) end
	if #convoy > 0 then updateConvoy(dt, t) end
	accHide += dt
	if accHide > 0.2 then
		accHide = 0
		hideBoarded()
	end
	sceneCamera(t)
end)

-- (cam 1) Dec 24 2026
