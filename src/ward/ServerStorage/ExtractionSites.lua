-- ExtractionSites (dev tool -- lives in ServerStorage, never runs in game)
--
-- Builds the two extraction sites and the map expansion they need:
--   EVAC LZ (south): new ground past the old south roadblock (now an open
--     checkpoint gate), a road, a helipad with floodlights, sandbags, tents,
--     a radio post and the evac helicopter.
--   CONVOY (north-east): a fenced military compound with an armoured troop
--     truck, a tank, sandbag bunkers, floodlights and tents.
-- Replaces Workspace.ExtractionPoints and moves the outer boundary.
-- Vehicles are animated on each client by ExtractionVehicles (from the
-- point attributes ExtractionService sets).
--     require(game.ServerStorage.ExtractionSites:Clone()).Build()

local M = {}

local OLIVE  = Color3.fromRGB(78, 86, 58)
local DARK   = Color3.fromRGB(38, 40, 36)
local STEEL  = Color3.fromRGB(70, 72, 74)
local SAND   = Color3.fromRGB(150, 132, 96)
local YELLOW = Color3.fromRGB(230, 190, 40)

local rayParams

local function part(parent, props)
	local p = Instance.new(props.ClassName or "Part")
	props.ClassName = nil
	p.Anchored = true; p.CanTouch = false; p.CastShadow = true
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do p[k] = v end
	p.Parent = parent
	return p
end
local function cyl(parent, cf, length, diameter, props)
	props = props or {}
	props.Shape = Enum.PartType.Cylinder
	props.Size = Vector3.new(length, diameter, diameter)
	props.CFrame = cf
	return part(parent, props)
end
local function ground(x, z)
	local h = workspace:Raycast(Vector3.new(x, 200, z), Vector3.new(0, -400, 0), rayParams)
	return h and h.Position or Vector3.new(x, 0.2, z)
end
local function stencil(p, face, text, color)
	local sg = Instance.new("SurfaceGui"); sg.Face = face; sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 30; sg.LightInfluence = 1; sg.Parent = p
	local t = Instance.new("TextLabel"); t.Size = UDim2.fromScale(0.9, 0.6); t.Position = UDim2.fromScale(0.05, 0.2)
	t.BackgroundTransparency = 1; t.TextScaled = true; t.Text = text; t.TextColor3 = color; t.TextTransparency = 0.1
	t.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold); t.Parent = sg
end

---------------------------------------------------------------------------
-- Props
---------------------------------------------------------------------------
local function sandbagWall(parent, cf, length)
	local m = Instance.new("Model"); m.Name = "Sandbags"; m.Parent = parent
	local n = math.max(2, math.floor(length / 1.6))
	for row = 0, 2 do
		for i = 0, n - 1 - (row % 2) do
			local x = -length / 2 + 0.8 + i * 1.6 + (row % 2) * 0.8
			part(m, { Name = "Bag", Size = Vector3.new(1.55, 0.7, 0.9), CFrame = cf * CFrame.new(x, 0.35 + row * 0.68, 0) * CFrame.Angles(0, math.rad((i * 37) % 7 - 3), 0),
				Color = SAND, Material = Enum.Material.Fabric, CanCollide = true, CastShadow = false })
		end
	end
	return m
end

local function floodlight(parent, base, aimAt)
	local m = Instance.new("Model"); m.Name = "Floodlight"; m.Parent = parent
	part(m, { Name = "Pole", Size = Vector3.new(0.5, 14, 0.5), CFrame = CFrame.new(base + Vector3.new(0, 7, 0)), Color = STEEL, Material = Enum.Material.Metal, CanCollide = true })
	local head = part(m, { Name = "Lamp", Size = Vector3.new(3, 1.6, 1), CFrame = CFrame.lookAt(base + Vector3.new(0, 14.2, 0), aimAt),
		Color = Color3.fromRGB(170, 166, 150), Material = Enum.Material.Neon, CanCollide = false })
	local s = Instance.new("SpotLight"); s.Face = Enum.NormalId.Front; s.Angle = 70; s.Range = 70; s.Brightness = 1.3
	s.Color = Color3.fromRGB(255, 244, 222); s.Shadows = true; s.Parent = head
	return m
end

local function tent(parent, cf)
	local m = Instance.new("Model"); m.Name = "Tent"; m.Parent = parent
	part(m, { Name = "Base", Size = Vector3.new(12, 4, 9), CFrame = cf * CFrame.new(0, 2, 0), Color = OLIVE, Material = Enum.Material.Fabric, CanCollide = true })
	part(m, { ClassName = "WedgePart", Name = "RoofA", Size = Vector3.new(12, 2.6, 4.5), CFrame = cf * CFrame.new(0, 5.3, -2.25), Color = OLIVE, Material = Enum.Material.Fabric, CanCollide = true })
	part(m, { ClassName = "WedgePart", Name = "RoofB", Size = Vector3.new(12, 2.6, 4.5), CFrame = cf * CFrame.new(0, 5.3, 2.25) * CFrame.Angles(0, math.pi, 0), Color = OLIVE, Material = Enum.Material.Fabric, CanCollide = true })
	part(m, { Name = "Door", Size = Vector3.new(0.1, 3, 2.4), CFrame = cf * CFrame.new(6.02, 1.5, 0), Color = Color3.fromRGB(20, 20, 18), Material = Enum.Material.Fabric, CanCollide = false })
	return m
end

local function crates(parent, cf)
	for i = 0, 2 do
		part(parent, { Name = "Crate", Size = Vector3.new(3, 3, 3), CFrame = cf * CFrame.new(i * 3.2 - 3.2, 1.5, 0) * CFrame.Angles(0, math.rad(i * 9), 0),
			Color = Color3.fromRGB(96, 92, 62), Material = Enum.Material.WoodPlanks, CanCollide = true })
	end
	part(parent, { Name = "Crate", Size = Vector3.new(3, 3, 3), CFrame = cf * CFrame.new(-1.6, 4.5, 0) * CFrame.Angles(0, math.rad(14), 0),
		Color = Color3.fromRGB(96, 92, 62), Material = Enum.Material.WoodPlanks, CanCollide = true })
end

local function barrier(parent, cf)
	part(parent, { Name = "Barrier", Size = Vector3.new(6.2, 2.6, 1.4), CFrame = cf * CFrame.new(0, 1.3, 0), Color = Color3.fromRGB(150, 148, 140), Material = Enum.Material.Concrete, CanCollide = true })
	part(parent, { Name = "Band", Size = Vector3.new(6.22, 0.35, 1.42), CFrame = cf * CFrame.new(0, 2, 0), Color = Color3.fromRGB(200, 40, 34), Material = Enum.Material.SmoothPlastic, CanCollide = false })
end

-- Fence of chain-link panels from a to b
local function fence(parent, a, b)
	local dir = b - a
	local len = dir.Magnitude
	local cf = CFrame.lookAt((a + b) / 2, (a + b) / 2 + Vector3.new(dir.Z, 0, -dir.X))
	part(parent, { Name = "Fence", Size = Vector3.new(len, 8, 0.15), CFrame = cf * CFrame.new(0, 4, 0), Color = Color3.fromRGB(150, 155, 160),
		Material = Enum.Material.DiamondPlate, Transparency = 0.55, CanCollide = true, CastShadow = false })
	for t = 0, len, 10 do
		part(parent, { Name = "Post", Size = Vector3.new(0.35, 8.6, 0.35), CFrame = CFrame.new(a + dir.Unit * t + Vector3.new(0, 4.3, 0)), Color = STEEL, Material = Enum.Material.Metal, CanCollide = true })
	end
end

-- Radio post where players call the extraction (ExtractionService/Hud look for
-- a part named "Flare" with a BillboardGui "Beacon" and a "CallPrompt").
local function radioPost(point, base, label, action)
	part(point, { Name = "PostBase", Size = Vector3.new(1.8, 1, 1.8), CFrame = CFrame.new(base + Vector3.new(0, 0.5, 0)), Color = STEEL, Material = Enum.Material.Metal, CanCollide = true })
	part(point, { Name = "Pole", Size = Vector3.new(0.3, 7, 0.3), CFrame = CFrame.new(base + Vector3.new(0, 4.5, 0)), Color = STEEL, Material = Enum.Material.Metal, CanCollide = true })
	local radio = part(point, { Name = "Radio", Size = Vector3.new(1.6, 1.2, 1), CFrame = CFrame.new(base + Vector3.new(0, 2.2, -0.6)), Color = OLIVE, Material = Enum.Material.Metal, CanCollide = false })
	local prompt = Instance.new("ProximityPrompt"); prompt.Name = "CallPrompt"; prompt.ActionText = action; prompt.ObjectText = label
	prompt.HoldDuration = 2; prompt.MaxActivationDistance = 9; prompt.RequiresLineOfSight = false
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow; prompt.Parent = radio
	local flare = part(point, { Name = "Flare", Size = Vector3.new(0.6, 0.9, 0.6), CFrame = CFrame.new(base + Vector3.new(0, 8.4, 0)), Color = Color3.fromRGB(255, 40, 30), Material = Enum.Material.Neon, CanCollide = false })
	local smoke = Instance.new("Smoke"); smoke.Color = Color3.fromRGB(190, 30, 30); smoke.Opacity = 0.25; smoke.RiseVelocity = 10; smoke.Size = 3; smoke.Parent = flare
	local light = Instance.new("PointLight"); light.Name = "FlareLight"; light.Color = Color3.fromRGB(255, 60, 40); light.Range = 30; light.Brightness = 2.4; light.Parent = flare
	local bb = Instance.new("BillboardGui"); bb.Name = "Beacon"; bb.Size = UDim2.fromOffset(240, 46); bb.StudsOffset = Vector3.new(0, 4, 0)
	bb.AlwaysOnTop = true; bb.MaxDistance = 1200; bb.LightInfluence = 0; bb.Parent = flare
	local t = Instance.new("TextLabel"); t.Name = "Title"; t.Size = UDim2.new(1, 0, 0.55, 0); t.BackgroundTransparency = 1; t.TextScaled = true
	t.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold); t.TextColor3 = Color3.fromRGB(255, 196, 70)
	t.TextStrokeTransparency = 0.3; t.Text = label; t.Parent = bb
	local s = Instance.new("TextLabel"); s.Name = "Status"; s.Size = UDim2.new(1, 0, 0.42, 0); s.Position = UDim2.fromScale(0, 0.58); s.BackgroundTransparency = 1
	s.TextScaled = true; s.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Medium); s.TextColor3 = Color3.fromRGB(232, 224, 210)
	s.TextStrokeTransparency = 0.3; s.Text = ""; s.Parent = bb
end

-- Concrete T-wall line (blast walls) from a to b.
local function blastWall(parent, a, b)
	local dir = b - a
	local u = dir.Unit
	for i = 0, math.floor(dir.Magnitude / 4) - 1 do
		local p = a + u * (i * 4 + 2)
		local gp = ground(p.X, p.Z)
		local cf = CFrame.lookAt(gp, gp + Vector3.new(u.Z, 0, -u.X))
		part(parent, { Name = "TWall", Size = Vector3.new(3.9, 11, 0.9), CFrame = cf * CFrame.new(0, 5.5, 0) * CFrame.Angles(0, 0, math.rad((i % 3) - 1) * 0.6),
			Color = Color3.fromRGB(122 + (i % 4) * 4, 118 + (i % 4) * 4, 110), Material = Enum.Material.Concrete, CanCollide = true })
		part(parent, { Name = "TBase", Size = Vector3.new(3.9, 1.2, 3.4), CFrame = cf * CFrame.new(0, 0.6, 0), Color = Color3.fromRGB(116, 112, 104), Material = Enum.Material.Concrete, CanCollide = true })
	end
end

local CONTAINER_COLORS = { Color3.fromRGB(128, 52, 36), Color3.fromRGB(44, 74, 104), Color3.fromRGB(62, 84, 54), Color3.fromRGB(150, 110, 40) }
local function container(parent, cf, i)
	local m = Instance.new("Model"); m.Name = "Container"; m.Parent = parent
	local col = CONTAINER_COLORS[(i % #CONTAINER_COLORS) + 1]
	part(m, { Name = "Box", Size = Vector3.new(8, 8.6, 20), CFrame = cf * CFrame.new(0, 4.3, 0), Color = col, Material = Enum.Material.CorrodedMetal, CanCollide = true })
	for k = -4, 4 do
		part(m, { Name = "Rib", Size = Vector3.new(8.15, 8.2, 0.25), CFrame = cf * CFrame.new(0, 4.3, k * 2.1), Color = col:Lerp(Color3.new(0, 0, 0), 0.25), Material = Enum.Material.CorrodedMetal, CanCollide = false, CastShadow = false })
	end
	return m
end

-- Abandoned car (boxy, doors open, lights dead).
local function wreck(parent, cf, i)
	local m = Instance.new("Model"); m.Name = "AbandonedCar"; m.Parent = parent
	local col = ({ Color3.fromRGB(110, 112, 116), Color3.fromRGB(150, 30, 30), Color3.fromRGB(200, 200, 196), Color3.fromRGB(30, 40, 60) })[(i % 4) + 1]
	part(m, { Name = "Body", Size = Vector3.new(6, 2.2, 13), CFrame = cf * CFrame.new(0, 1.9, 0), Color = col, Material = Enum.Material.Metal, CanCollide = true })
	part(m, { Name = "Cabin", Size = Vector3.new(5.6, 2, 6.5), CFrame = cf * CFrame.new(0, 4, 0.8), Color = col, Material = Enum.Material.Metal, CanCollide = true })
	part(m, { Name = "Glass", Size = Vector3.new(5.7, 1.5, 6.6), CFrame = cf * CFrame.new(0, 4.1, 0.8), Color = Color3.fromRGB(18, 22, 26), Material = Enum.Material.Glass, Transparency = 0.2, CanCollide = false })
	part(m, { Name = "OpenDoor", Size = Vector3.new(0.2, 2.2, 3.4), CFrame = cf * CFrame.new(4.2, 2.2, -0.6) * CFrame.Angles(0, math.rad(-55), 0), Color = col, Material = Enum.Material.Metal, CanCollide = false })
	for _, z in ipairs({ -4.2, 4.2 }) do
		for _, x in ipairs({ -3, 3 }) do
			cyl(m, cf * CFrame.new(x, 1.15, z), 0.9, 2.3, { Name = "Wheel", Color = Color3.fromRGB(24, 24, 24), Material = Enum.Material.Rubber, CanCollide = false })
		end
	end
	return m
end

local function circleMarkers(point, center, radius)
	for k = 0, 19 do
		local a = k / 20 * math.pi * 2
		part(point, { Name = "Marker", Size = Vector3.new(0.7, 0.12, 1.6), CFrame = CFrame.new(center + Vector3.new(math.cos(a) * radius, 0.12, math.sin(a) * radius)) * CFrame.Angles(0, -a, 0),
			Color = Color3.fromRGB(255, 176, 40), Material = Enum.Material.Neon, CanCollide = false, CanQuery = false, CastShadow = false })
	end
end

---------------------------------------------------------------------------
-- Vehicles (built around a ground-level pivot; nose / front toward -Z)
---------------------------------------------------------------------------
local function helicopter(cf)
	local m = Instance.new("Model"); m.Name = "Helicopter"
	local function p(props) props.CanCollide = false; return part(m, props) end
	local body = p({ Name = "Body", Size = Vector3.new(8, 7, 16), CFrame = cf * CFrame.new(0, 5.5, 0), Color = OLIVE, Material = Enum.Material.Metal })
	p({ Name = "Nose", Size = Vector3.new(7, 5, 5), CFrame = cf * CFrame.new(0, 5, -10), Color = OLIVE, Material = Enum.Material.Metal })
	p({ Name = "Cockpit", Size = Vector3.new(6.8, 3, 3.4), CFrame = cf * CFrame.new(0, 7.2, -10.6), Color = Color3.fromRGB(20, 28, 32), Material = Enum.Material.Glass, Transparency = 0.25, Reflectance = 0.2 })
	p({ Name = "Engine", Size = Vector3.new(5, 2, 8), CFrame = cf * CFrame.new(0, 9.6, 1), Color = DARK, Material = Enum.Material.Metal })
	local boom = p({ Name = "TailBoom", Size = Vector3.new(1.8, 1.8, 18), CFrame = cf * CFrame.new(0, 6.5, 17), Color = OLIVE, Material = Enum.Material.Metal })
	p({ Name = "TailFin", Size = Vector3.new(0.4, 5, 3), CFrame = cf * CFrame.new(0, 9, 25.5), Color = OLIVE, Material = Enum.Material.Metal })
	p({ Name = "Door", Size = Vector3.new(0.1, 4.2, 5.5), CFrame = cf * CFrame.new(4.03, 5, -1.5), Color = Color3.fromRGB(12, 12, 12), Material = Enum.Material.SmoothPlastic })
	p({ Name = "Mast", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.6, 1, 1), CFrame = cf * CFrame.new(0, 11.2, 1) * CFrame.Angles(0, 0, math.rad(90)), Color = DARK, Material = Enum.Material.Metal })
	local rotor = Instance.new("Model"); rotor.Name = "MainRotor"; rotor.Parent = m
	local hub = part(rotor, { Name = "Hub", Size = Vector3.new(1.4, 0.5, 1.4), CFrame = cf * CFrame.new(0, 12.1, 1), Color = DARK, Material = Enum.Material.Metal, CanCollide = false })
	part(rotor, { Name = "BladeA", Size = Vector3.new(1.1, 0.15, 44), CFrame = cf * CFrame.new(0, 12.2, 1), Color = Color3.fromRGB(28, 28, 28), Material = Enum.Material.Metal, CanCollide = false, CastShadow = false })
	part(rotor, { Name = "BladeB", Size = Vector3.new(44, 0.15, 1.1), CFrame = cf * CFrame.new(0, 12.2, 1), Color = Color3.fromRGB(28, 28, 28), Material = Enum.Material.Metal, CanCollide = false, CastShadow = false })
	rotor.PrimaryPart = hub
	local tr = Instance.new("Model"); tr.Name = "TailRotor"; tr.Parent = m
	local thub = part(tr, { Name = "Hub", Size = Vector3.new(0.3, 0.6, 0.6), CFrame = cf * CFrame.new(0.5, 9, 25.5), Color = DARK, Material = Enum.Material.Metal, CanCollide = false })
	part(tr, { Name = "Blade", Size = Vector3.new(0.12, 5, 0.5), CFrame = cf * CFrame.new(0.55, 9, 25.5), Color = Color3.fromRGB(28, 28, 28), Material = Enum.Material.Metal, CanCollide = false, CastShadow = false })
	tr.PrimaryPart = thub
	for _, side in ipairs({ -1, 1 }) do
		p({ Name = "Skid", Size = Vector3.new(0.5, 0.5, 17), CFrame = cf * CFrame.new(side * 4.3, 0.25, -0.5), Color = DARK, Material = Enum.Material.Metal })
		for _, z in ipairs({ -4.5, 4 }) do
			p({ Name = "Strut", Size = Vector3.new(0.4, 2.4, 0.4), CFrame = cf * CFrame.new(side * 3.7, 1.5, z) * CFrame.Angles(0, 0, side * 0.35), Color = DARK, Material = Enum.Material.Metal })
		end
	end
	local nav = p({ Name = "NavLight", Size = Vector3.new(0.4, 0.4, 0.4), CFrame = cf * CFrame.new(0, 3, -12.6), Color = Color3.fromRGB(255, 60, 40), Material = Enum.Material.Neon })
	local search = Instance.new("SpotLight"); search.Name = "Searchlight"; search.Face = Enum.NormalId.Bottom; search.Angle = 45; search.Range = 90
	search.Brightness = 4; search.Color = Color3.fromRGB(255, 248, 230); search.Shadows = true; search.Parent = nav
	stencil(boom, Enum.NormalId.Right, "EVAC 07", Color3.fromRGB(230, 226, 210))
	stencil(boom, Enum.NormalId.Left, "EVAC 07", Color3.fromRGB(230, 226, 210))
	-- Flown on clients only; never block shots or queries at the parked spot.
	for _, d in ipairs(m:GetDescendants()) do if d:IsA("BasePart") then d.CanQuery = false end end
	m.PrimaryPart = body
	m.WorldPivot = cf
	return m
end

local function truck(cf)
	local m = Instance.new("Model"); m.Name = "Truck"
	local function p(props) props.CanCollide = props.CanCollide ~= false; return part(m, props) end
	local chassis = p({ Name = "Chassis", Size = Vector3.new(7, 1, 22), CFrame = cf * CFrame.new(0, 1.8, -3), Color = DARK, Material = Enum.Material.Metal })
	p({ Name = "Cab", Size = Vector3.new(8, 6.5, 6), CFrame = cf * CFrame.new(0, 5.4, -10), Color = OLIVE, Material = Enum.Material.Metal })
	p({ Name = "Windshield", Size = Vector3.new(7.4, 2.4, 0.2), CFrame = cf * CFrame.new(0, 6.8, -13.05), Color = Color3.fromRGB(20, 28, 32), Material = Enum.Material.Glass, Transparency = 0.3, CanCollide = false })
	p({ Name = "Grille", Size = Vector3.new(6, 2.2, 0.3), CFrame = cf * CFrame.new(0, 3.6, -13.1), Color = DARK, Material = Enum.Material.DiamondPlate })
	p({ Name = "Cargo", Size = Vector3.new(8.4, 7, 14), CFrame = cf * CFrame.new(0, 6, 2), Color = OLIVE, Material = Enum.Material.Fabric })
	p({ Name = "Canvas", Size = Vector3.new(8.7, 0.5, 14.3), CFrame = cf * CFrame.new(0, 9.6, 2), Color = Color3.fromRGB(64, 70, 48), Material = Enum.Material.Fabric })
	p({ Name = "RearOpening", Size = Vector3.new(7.4, 6, 0.2), CFrame = cf * CFrame.new(0, 6, 9.05), Color = Color3.fromRGB(10, 10, 10), Material = Enum.Material.SmoothPlastic, CanCollide = false })
	p({ Name = "Ramp", Size = Vector3.new(6.6, 0.3, 5), CFrame = cf * CFrame.new(0, 1.4, 11.2) * CFrame.Angles(math.rad(-22), 0, 0), Color = STEEL, Material = Enum.Material.DiamondPlate })
	for _, z in ipairs({ -10, 0, 5 }) do
		for _, side in ipairs({ -1, 1 }) do
			cyl(m, cf * CFrame.new(side * 4.3, 1.8, z), 1.3, 3.6, { Name = "Wheel", Color = Color3.fromRGB(26, 26, 26), Material = Enum.Material.Rubber, CanCollide = true })
		end
	end
	for _, side in ipairs({ -1, 1 }) do
		local hl = p({ Name = "Headlight", Size = Vector3.new(1, 0.8, 0.2), CFrame = cf * CFrame.new(side * 2.9, 4.2, -13.15), Color = Color3.fromRGB(255, 240, 200), Material = Enum.Material.Neon, CanCollide = false })
		local s = Instance.new("SpotLight"); s.Name = "Beam"; s.Face = Enum.NormalId.Front; s.Angle = 50; s.Range = 50; s.Brightness = 3
		s.Color = Color3.fromRGB(255, 240, 210); s.Enabled = false; s.Parent = hl
	end
	local ex = p({ Name = "Exhaust", Size = Vector3.new(0.5, 3, 0.5), CFrame = cf * CFrame.new(4.4, 8.2, -7.5), Color = DARK, Material = Enum.Material.Metal, CanCollide = false })
	local smoke = Instance.new("Smoke"); smoke.Name = "EngineSmoke"; smoke.Color = Color3.fromRGB(40, 40, 40); smoke.Opacity = 0.3; smoke.RiseVelocity = 6; smoke.Size = 1.5
	smoke.Enabled = false; smoke.Parent = ex
	m.PrimaryPart = chassis
	m.WorldPivot = cf
	return m
end

local function tank(cf)
	local m = Instance.new("Model"); m.Name = "Tank"
	local function p(props) props.CanCollide = true; return part(m, props) end
	local hull = p({ Name = "Hull", Size = Vector3.new(11, 3.2, 20), CFrame = cf * CFrame.new(0, 3.4, 0), Color = OLIVE, Material = Enum.Material.Metal })
	p({ ClassName = "WedgePart", Name = "Glacis", Size = Vector3.new(11, 2.2, 4), CFrame = cf * CFrame.new(0, 3.9, -12) * CFrame.Angles(0, math.pi, 0), Color = OLIVE, Material = Enum.Material.Metal })
	for _, side in ipairs({ -1, 1 }) do
		p({ Name = "Track", Size = Vector3.new(2.6, 3.2, 21.5), CFrame = cf * CFrame.new(side * 6.7, 1.7, 0), Color = Color3.fromRGB(34, 34, 32), Material = Enum.Material.Slate })
		for i = 0, 5 do
			cyl(m, cf * CFrame.new(side * 6.75, 1.6, -8.5 + i * 3.4), 2.7, 2.6, { Name = "RoadWheel", Color = Color3.fromRGB(52, 54, 46), Material = Enum.Material.Metal, CanCollide = false })
		end
	end
	local turret = Instance.new("Model"); turret.Name = "Turret"; turret.Parent = m
	local tb = cyl(turret, cf * CFrame.new(0, 5.3, 1.5) * CFrame.Angles(0, 0, math.rad(90)), 1, 7.5, { Name = "Ring", Color = OLIVE, Material = Enum.Material.Metal, CanCollide = true })
	part(turret, { Name = "House", Size = Vector3.new(7.4, 2.6, 8.5), CFrame = cf * CFrame.new(0, 6.9, 1.5), Color = OLIVE, Material = Enum.Material.Metal, CanCollide = true })
	cyl(turret, cf * CFrame.new(0, 6.9, -9.2) * CFrame.Angles(0, math.rad(90), 0), 14, 0.9, { Name = "Barrel", Color = OLIVE, Material = Enum.Material.Metal, CanCollide = true })
	cyl(turret, cf * CFrame.new(1.8, 8.4, 3) * CFrame.Angles(0, 0, math.rad(90)), 0.5, 2, { Name = "Hatch", Color = DARK, Material = Enum.Material.Metal, CanCollide = false })
	turret.PrimaryPart = tb
	stencil(hull, Enum.NormalId.Back, "W-7", Color3.fromRGB(230, 226, 210))
	m.PrimaryPart = hull
	m.WorldPivot = cf
	return m
end

---------------------------------------------------------------------------
-- Build
---------------------------------------------------------------------------
function M.BuildLegacy() -- original layout for the pre-rescale city (unused)
	local report = {}
	local old = workspace:FindFirstChild("ExtractionPoints"); if old then old:Destroy() end
	local oldSites = workspace:FindFirstChild("ExtractionSites"); if oldSites then oldSites:Destroy() end
	local points = Instance.new("Folder"); points.Name = "ExtractionPoints"; points.Parent = workspace
	local sites = Instance.new("Folder"); sites.Name = "ExtractionSites"; sites.Parent = workspace
	local T = workspace.Terrain
	rayParams = RaycastParams.new(); rayParams.RespectCanCollide = true
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { points, sites, workspace.Lobby, workspace.Enemies, workspace:FindFirstChild("WardDressing") and workspace.WardDressing.OuterBoundary or sites }

	-- 1. South expansion ground + boundary --------------------------------
	local X0, X1, Z0, Z1 = -64, 164, -728, -416
	-- (terrain snaps to a 4-stud grid: a block topped at -2 gives a surface at ~0)
	local FZ1 = -380 -- start the re-level just past the old road end
	T:FillBlock(CFrame.new((X0 + X1) / 2, 4, (Z0 + FZ1) / 2), Vector3.new(X1 - X0, 16, FZ1 - Z0), Enum.Material.Air)
	T:FillBlock(CFrame.new((X0 + X1) / 2, -8, (Z0 + FZ1) / 2), Vector3.new(X1 - X0, 12, FZ1 - Z0), Enum.Material.Asphalt)
	T:FillBlock(CFrame.new(49, 4, -375), Vector3.new(56, 8, 18), Enum.Material.Air) -- old road end -> evac road
	T:FillBlock(CFrame.new(49, -8, -375), Vector3.new(56, 12, 18), Enum.Material.Asphalt)
	T:SetMaterialColor(Enum.Material.Asphalt, Color3.fromRGB(58, 58, 60))
	local ob = workspace:FindFirstChild("WardDressing") and workspace.WardDressing:FindFirstChild("OuterBoundary")
	if ob then
		local south = ob:FindFirstChild("South")
		if south then
			local y, h = south.Position.Y, south.Size.Y
			local zS = south.Position.Z
			local leftLen = X0 - (-790)
			south.Size = Vector3.new(leftLen, h, 2); south.CFrame = CFrame.new(-790 + leftLen / 2, y, zS)
			local function wall(n, cf, size)
				local w = ob:FindFirstChild(n) or south:Clone(); w.Name = n; w.CFrame = cf; w.Size = size; w.Parent = ob
			end
			wall("SouthEast", CFrame.new((X1 + 518) / 2, y, zS), Vector3.new(518 - X1, h, 2))
			wall("ExpansionWest", CFrame.new(X0, y, (Z0 + zS) / 2), Vector3.new(2, h, zS - Z0))
			wall("ExpansionEast", CFrame.new(X1, y, (Z0 + zS) / 2), Vector3.new(2, h, zS - Z0))
			wall("ExpansionSouth", CFrame.new((X0 + X1) / 2, y, Z0), Vector3.new(X1 - X0, h, 2))
		end
	end

	-- 2. Open the old south roadblock into a checkpoint gate ----------------
	local dressing = workspace:FindFirstChild("WardDressing")
	if dressing then
		for _, m in ipairs(dressing:GetChildren()) do
			if m.Name == "Roadblock" and m:IsA("Model") then
				local p = m:GetBoundingBox().Position
				if (math.abs(p.X - 49) < 30 and math.abs(p.Z + 366) < 30) or (math.abs(p.X - 199) < 30 and math.abs(p.Z - 183) < 30) then
					m:Destroy(); report.openedRoadblocks = (report.openedRoadblocks or 0) + 1
				end
			end
		end
	end
	local gate = Instance.new("Model"); gate.Name = "EvacGate"; gate.Parent = sites
	local gz = -372
	for _, x in ipairs({ 22, 28.4, 69.6, 76 }) do barrier(gate, CFrame.new(ground(x, gz))) end
	local arm = part(gate, { Name = "BoomArm", Size = Vector3.new(24, 0.4, 0.4), CFrame = CFrame.new(ground(38, gz) + Vector3.new(0, 3.2, 0)) * CFrame.Angles(0, 0, math.rad(62)),
		Color = Color3.fromRGB(220, 40, 34), Material = Enum.Material.SmoothPlastic, CanCollide = false })
	local signBoard = part(gate, { Name = "Sign", Size = Vector3.new(9, 3, 0.2), CFrame = CFrame.lookAt(ground(80, gz - 2) + Vector3.new(0, 5.5, 0), ground(80, gz + 30) + Vector3.new(0, 5.5, 0)),
		Color = Color3.fromRGB(30, 30, 30), CanCollide = true })
	stencil(signBoard, Enum.NormalId.Front, "EVAC ROUTE  >>  LANDING ZONE", Color3.fromRGB(255, 196, 70))
	-- North-east avenue gate toward the convoy
	local gate2 = Instance.new("Model"); gate2.Name = "ConvoyGate"; gate2.Parent = sites
	for _, x in ipairs({ 172, 178.4, 219.6, 226 }) do barrier(gate2, CFrame.new(ground(x, 186))) end
	local sign2 = part(gate2, { Name = "Sign", Size = Vector3.new(9, 3, 0.2), CFrame = CFrame.lookAt(ground(228, 190) + Vector3.new(0, 5.5, 0), ground(228, 150) + Vector3.new(0, 5.5, 0)),
		Color = Color3.fromRGB(30, 30, 30), CanCollide = true })
	stencil(sign2, Enum.NormalId.Front, "CONVOY CHECKPOINT  >>", Color3.fromRGB(255, 196, 70))

	-- 3. Road to the LZ ------------------------------------------------------
	local roadTop, roadZ0, roadZ1 = 0.2, -366, -578
	part(sites, { Name = "EvacRoad", Size = Vector3.new(30, 0.2, roadZ0 - roadZ1), CFrame = CFrame.new(49, roadTop - 0.1, (roadZ0 + roadZ1) / 2),
		Color = Color3.fromRGB(46, 46, 48), Material = Enum.Material.Asphalt, CanCollide = true, CastShadow = false })
	for z = roadZ0 - 6, roadZ1 + 6, -14 do
		part(sites, { Name = "Lane", Size = Vector3.new(0.5, 0.05, 6), CFrame = CFrame.new(49, roadTop + 0.02, z), Color = Color3.fromRGB(220, 214, 190), Material = Enum.Material.SmoothPlastic, CanCollide = false, CanQuery = false, CastShadow = false })
	end

	-- 3b. Dress the expansion: blast walls on the edges, containers, wrecks --
	local yard = Instance.new("Model"); yard.Name = "EvacYard"; yard.Parent = sites
	blastWall(yard, Vector3.new(X0 + 2, 0, Z1 - 2), Vector3.new(X0 + 2, 0, Z0 + 2))
	blastWall(yard, Vector3.new(X1 - 2, 0, Z1 - 2), Vector3.new(X1 - 2, 0, Z0 + 2))
	blastWall(yard, Vector3.new(X0 + 2, 0, Z0 + 2), Vector3.new(X1 - 2, 0, Z0 + 2))
	for i, c in ipairs({ { -22, -470, 10 }, { -26, -500, -6 }, { 122, -462, 90 }, { 128, -540, 4 }, { -30, -690, 80 }, { 132, -700, 86 }, { 10, -700, 2 } }) do
		container(yard, CFrame.new(ground(c[1], c[2])) * CFrame.Angles(0, math.rad(c[3]), 0), i)
	end
	for i, w in ipairs({ { 40, -420, 14 }, { 62, -468, -160 }, { 30, -520, 200 }, { 90, -560, 40 } }) do
		wreck(yard, CFrame.new(ground(w[1], w[2])) * CFrame.Angles(0, math.rad(w[3]), 0), i)
	end

	-- 4. Landing zone --------------------------------------------------------
	local lzc = Vector3.new(49, 0.25, -630)
	local lz = Instance.new("Model"); lz.Name = "EvacLZ"; lz.Parent = sites
	part(lz, { Name = "Pad", Size = Vector3.new(56, 0.3, 56), CFrame = CFrame.new(lzc), Color = Color3.fromRGB(72, 72, 70), Material = Enum.Material.Concrete, CanCollide = true, CastShadow = false })
	for k = 0, 23 do
		local a = k / 24 * math.pi * 2
		part(lz, { Name = "Ring", Size = Vector3.new(0.8, 0.06, 3.4), CFrame = CFrame.new(lzc + Vector3.new(math.cos(a) * 20, 0.18, math.sin(a) * 20)) * CFrame.Angles(0, -a, 0),
			Color = YELLOW, Material = Enum.Material.SmoothPlastic, CanCollide = false, CanQuery = false, CastShadow = false })
	end
	for _, pr in ipairs({ { -4, 0, 1.4, 12 }, { 4, 0, 1.4, 12 }, { 0, 0, 8, 1.4 } }) do
		part(lz, { Name = "H", Size = Vector3.new(pr[3], 0.06, pr[4]), CFrame = CFrame.new(lzc + Vector3.new(pr[1], 0.18, pr[2])), Color = Color3.fromRGB(235, 232, 225), Material = Enum.Material.SmoothPlastic, CanCollide = false, CanQuery = false, CastShadow = false })
	end
	for _, c in ipairs({ Vector3.new(-30, 0, -30), Vector3.new(30, 0, -30), Vector3.new(-30, 0, 30), Vector3.new(30, 0, 30) }) do
		floodlight(lz, ground(lzc.X + c.X * 1.15, lzc.Z + c.Z * 1.15), lzc)
	end
	sandbagWall(lz, CFrame.new(ground(lzc.X - 40, lzc.Z - 6)) * CFrame.Angles(0, math.rad(90), 0), 16)
	sandbagWall(lz, CFrame.new(ground(lzc.X + 40, lzc.Z + 6)) * CFrame.Angles(0, math.rad(90), 0), 16)
	sandbagWall(lz, CFrame.new(ground(lzc.X - 16, lzc.Z + 42)), 14)
	tent(lz, CFrame.new(ground(lzc.X - 52, lzc.Z - 30)) * CFrame.Angles(0, math.rad(90), 0))
	tent(lz, CFrame.new(ground(lzc.X + 54, lzc.Z - 26)) * CFrame.Angles(0, math.rad(-90), 0))
	crates(lz, CFrame.new(ground(lzc.X + 46, lzc.Z + 34)))
	local heli = helicopter(CFrame.new(lzc + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, math.rad(35), 0))
	heli.Parent = lz

	local lzPoint = Instance.new("Model"); lzPoint.Name = "EvacLZ"
	local center = part(lzPoint, { Name = "Center", Size = Vector3.new(2, 0.2, 2), CFrame = CFrame.new(lzc), Transparency = 1, CanCollide = false, CanQuery = false })
	lzPoint.PrimaryPart = center
	radioPost(lzPoint, ground(lzc.X + 26, lzc.Z + 26), "EVAC LZ", "Radio for the helicopter")
	circleMarkers(lzPoint, lzc, 24)
	lzPoint:SetAttribute("Label", "EVAC LZ"); lzPoint:SetAttribute("Radius", 24); lzPoint:SetAttribute("State", "Ready")
	lzPoint:SetAttribute("Vehicle", "Helicopter")
	lzPoint.Parent = points
	heli:SetAttribute("ForPoint", "EvacLZ")

	-- 5. Convoy checkpoint (north-east) -------------------------------------
	local cc = ground(300, 300)
	local cp = Instance.new("Model"); cp.Name = "ConvoyCheckpoint"; cp.Parent = sites
	local function g(dx, dz) return ground(cc.X + dx, cc.Z + dz) end
	fence(cp, g(-46, -40), g(46, -40))
	fence(cp, g(-46, 40), g(46, 40))
	fence(cp, g(-46, -40), g(-46, -12))
	fence(cp, g(-46, 12), g(-46, 40))
	for _, dz in ipairs({ -10, -4, 4, 10 }) do barrier(cp, CFrame.lookAt(g(-50, dz), g(-60, dz))) end
	floodlight(cp, g(-40, -34), cc); floodlight(cp, g(40, 34), cc); floodlight(cp, g(-40, 34), cc)
	sandbagWall(cp, CFrame.new(g(-30, -20)) * CFrame.Angles(0, math.rad(90), 0), 10)
	sandbagWall(cp, CFrame.new(g(-30, 20)) * CFrame.Angles(0, math.rad(90), 0), 10)
	tent(cp, CFrame.new(g(24, -28)))
	crates(cp, CFrame.new(g(-10, 32)))
	local truckCf = CFrame.lookAt(cc + Vector3.new(6, 0, 0), cc + Vector3.new(60, 0, 0)) -- facing east, back toward the gate
	local tk = truck(truckCf); tk.Parent = cp
	tk:SetAttribute("ForPoint", "Convoy")
	local tankM = tank(CFrame.lookAt(cc + Vector3.new(14, 0, -26), cc + Vector3.new(-60, 0, -26))); tankM.Parent = cp

	local ccExtract = cc + Vector3.new(-14, 0, 0) -- behind the truck
	local cvPoint = Instance.new("Model"); cvPoint.Name = "Convoy"
	local center2 = part(cvPoint, { Name = "Center", Size = Vector3.new(2, 0.2, 2), CFrame = CFrame.new(ccExtract), Transparency = 1, CanCollide = false, CanQuery = false })
	cvPoint.PrimaryPart = center2
	radioPost(cvPoint, ccExtract + Vector3.new(-6, 0, 14), "CONVOY", "Radio the convoy")
	circleMarkers(cvPoint, ccExtract, 16)
	cvPoint:SetAttribute("Label", "CONVOY"); cvPoint:SetAttribute("Radius", 16); cvPoint:SetAttribute("State", "Ready")
	cvPoint:SetAttribute("Vehicle", "Truck")
	cvPoint.Parent = points

	-- 6. High-value loot near the exits (risk vs reward) ---------------------
	local lc = workspace:FindFirstChild("LootContainers")
	if lc then -- remove cases from an earlier build
		for _, c in ipairs(lc:GetChildren()) do if c:GetAttribute("SiteCase") then c:Destroy() end end
	end
	local template = lc and lc:FindFirstChild("WeaponCase")
	if template then
		for i, pos in ipairs({ g(20, 30), g(34, -10), ground(lzc.X - 44, lzc.Z + 20), ground(lzc.X + 30, lzc.Z - 40) }) do
			local c = template:Clone()
			c:PivotTo(CFrame.new(pos) * CFrame.Angles(0, i, 0))
			local bcf, bsize = c:GetBoundingBox()
			c:PivotTo(c:GetPivot() + Vector3.new(0, pos.Y - (bcf.Position.Y - bsize.Y / 2), 0)) -- sit on the ground
			c:SetAttribute("Searched", nil)
			c:SetAttribute("SiteCase", true)
			c.Parent = lc
		end
		report.extraCases = 4
	end

	report.lz = tostring(lzc)
	report.convoy = tostring(ccExtract)
	return report
end

---------------------------------------------------------------------------
-- BuildAt: sites for the expanded, rescaled city (CityGen leaves these two
-- blocks empty). lzc = landing-zone centre, cc = convoy compound centre.
---------------------------------------------------------------------------
function M.BuildAt(lzc, cc)
	local report = {}
	for _, n in ipairs({ "ExtractionPoints", "ExtractionSites" }) do local o = workspace:FindFirstChild(n); if o then o:Destroy() end end
	local points = Instance.new("Folder"); points.Name = "ExtractionPoints"; points.Parent = workspace
	local sites = Instance.new("Folder"); sites.Name = "ExtractionSites"; sites.Parent = workspace
	rayParams = RaycastParams.new(); rayParams.RespectCanCollide = true
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { points, sites, workspace.Lobby, workspace.Enemies }

	-- Landing zone ----------------------------------------------------------
	lzc = ground(lzc.X, lzc.Z) + Vector3.new(0, 0.25, 0)
	local lz = Instance.new("Model"); lz.Name = "EvacLZ"; lz.Parent = sites
	part(lz, { Name = "Pad", Size = Vector3.new(56, 0.3, 56), CFrame = CFrame.new(lzc), Color = Color3.fromRGB(72, 72, 70), Material = Enum.Material.Concrete, CanCollide = true, CastShadow = false })
	for k = 0, 23 do
		local a = k / 24 * math.pi * 2
		part(lz, { Name = "Ring", Size = Vector3.new(0.8, 0.06, 3.4), CFrame = CFrame.new(lzc + Vector3.new(math.cos(a) * 20, 0.18, math.sin(a) * 20)) * CFrame.Angles(0, -a, 0),
			Color = YELLOW, Material = Enum.Material.SmoothPlastic, CanCollide = false, CanQuery = false, CastShadow = false })
	end
	for _, pr in ipairs({ { -4, 0, 1.4, 12 }, { 4, 0, 1.4, 12 }, { 0, 0, 8, 1.4 } }) do
		part(lz, { Name = "H", Size = Vector3.new(pr[3], 0.06, pr[4]), CFrame = CFrame.new(lzc + Vector3.new(pr[1], 0.18, pr[2])), Color = Color3.fromRGB(235, 232, 225), Material = Enum.Material.SmoothPlastic, CanCollide = false, CanQuery = false, CastShadow = false })
	end
	for _, c in ipairs({ Vector3.new(-34, 0, -34), Vector3.new(34, 0, -34), Vector3.new(-34, 0, 34), Vector3.new(34, 0, 34) }) do
		floodlight(lz, ground(lzc.X + c.X, lzc.Z + c.Z), lzc)
	end
	sandbagWall(lz, CFrame.new(ground(lzc.X - 40, lzc.Z - 6)) * CFrame.Angles(0, math.rad(90), 0), 16)
	sandbagWall(lz, CFrame.new(ground(lzc.X + 40, lzc.Z + 6)) * CFrame.Angles(0, math.rad(90), 0), 16)
	tent(lz, CFrame.new(ground(lzc.X - 52, lzc.Z - 30)) * CFrame.Angles(0, math.rad(90), 0))
	tent(lz, CFrame.new(ground(lzc.X + 54, lzc.Z - 26)) * CFrame.Angles(0, math.rad(-90), 0))
	crates(lz, CFrame.new(ground(lzc.X + 46, lzc.Z + 34)))
	local yard = Instance.new("Model"); yard.Name = "EvacYard"; yard.Parent = sites
	blastWall(yard, lzc + Vector3.new(-64, 0, -64), lzc + Vector3.new(64, 0, -64))
	blastWall(yard, lzc + Vector3.new(-64, 0, -64), lzc + Vector3.new(-64, 0, 20))
	blastWall(yard, lzc + Vector3.new(64, 0, -64), lzc + Vector3.new(64, 0, 20))
	for i, c in ipairs({ { -48, -50, 90 }, { 50, -48, 86 }, { -50, 6, 4 } }) do
		container(yard, CFrame.new(ground(lzc.X + c[1], lzc.Z + c[2])) * CFrame.Angles(0, math.rad(c[3]), 0), i)
	end
	local heli = helicopter(CFrame.new(lzc + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, math.rad(35), 0))
	heli.Parent = lz
	local lzPoint = Instance.new("Model"); lzPoint.Name = "EvacLZ"
	local center = part(lzPoint, { Name = "Center", Size = Vector3.new(2, 0.2, 2), CFrame = CFrame.new(lzc), Transparency = 1, CanCollide = false, CanQuery = false })
	lzPoint.PrimaryPart = center
	radioPost(lzPoint, ground(lzc.X + 26, lzc.Z + 26), "EVAC LZ", "Radio for the helicopter")
	circleMarkers(lzPoint, lzc, 24)
	lzPoint:SetAttribute("Label", "EVAC LZ"); lzPoint:SetAttribute("Radius", 24); lzPoint:SetAttribute("State", "Ready")
	lzPoint:SetAttribute("Vehicle", "Helicopter")
	lzPoint.Parent = points

	-- Convoy compound (truck faces north, out through a gate in the wall) ---
	local base = ground(cc.X, cc.Z)
	local cp = Instance.new("Model"); cp.Name = "ConvoyCheckpoint"; cp.Parent = sites
	local function g(dx, dz) return ground(base.X + dx, base.Z + dz) end
	fence(cp, g(-46, -40), g(-46, 40)); fence(cp, g(46, -40), g(46, 40))
	fence(cp, g(-46, 40), g(-12, 40)); fence(cp, g(12, 40), g(46, 40))
	fence(cp, g(-46, -40), g(-16, -40)); fence(cp, g(16, -40), g(46, -40))
	for _, dx in ipairs({ -22, -16, 16, 22 }) do barrier(cp, CFrame.lookAt(g(dx, -44), g(dx, -60))) end
	floodlight(cp, g(-40, -34), base); floodlight(cp, g(40, 34), base); floodlight(cp, g(40, -34), base)
	sandbagWall(cp, CFrame.new(g(-28, -24)), 10)
	sandbagWall(cp, CFrame.new(g(28, -24)), 10)
	tent(cp, CFrame.new(g(30, 18)) * CFrame.Angles(0, math.rad(90), 0))
	crates(cp, CFrame.new(g(-30, 26)))
	local tk = truck(CFrame.lookAt(base + Vector3.new(0, 0, 6), base + Vector3.new(0, 0, 80))); tk.Parent = cp
	tk:SetAttribute("ForPoint", "Convoy")
	local tankM = tank(CFrame.lookAt(base + Vector3.new(-26, 0, 2), base + Vector3.new(-26, 0, -80))); tankM.Parent = cp
	local ccExtract = base + Vector3.new(0, 0, -14)
	local cvPoint = Instance.new("Model"); cvPoint.Name = "Convoy"
	local center2 = part(cvPoint, { Name = "Center", Size = Vector3.new(2, 0.2, 2), CFrame = CFrame.new(ccExtract), Transparency = 1, CanCollide = false, CanQuery = false })
	cvPoint.PrimaryPart = center2
	radioPost(cvPoint, ccExtract + Vector3.new(14, 0, -8), "CONVOY", "Radio the convoy")
	circleMarkers(cvPoint, ccExtract, 14)
	cvPoint:SetAttribute("Label", "CONVOY"); cvPoint:SetAttribute("Radius", 14); cvPoint:SetAttribute("State", "Ready")
	cvPoint:SetAttribute("Vehicle", "Truck")
	cvPoint.Parent = points
	-- open the perimeter wall in front of the truck and mark the gate
	local d = workspace:FindFirstChild("Districts")
	local pw = d and d:FindFirstChild("PerimeterWall")
	local wallZ
	for _, p in ipairs(pw and pw:GetChildren() or {}) do
		if p:IsA("BasePart") and p.Position.Z > base.Z + 60 and math.abs(p.Position.X - base.X) < 22 then wallZ = p.Position.Z; p:Destroy() end
	end
	if wallZ then
		local gate = Instance.new("Model"); gate.Name = "ConvoyGate"; gate.Parent = sites
		for _, dx in ipairs({ -15, 15 }) do
			part(gate, { Name = "Pillar", Size = Vector3.new(3, 16, 3), CFrame = CFrame.new(base.X + dx, 8, wallZ), Color = Color3.fromRGB(120, 116, 108), Material = Enum.Material.Concrete, CanCollide = true })
		end
		part(gate, { Name = "BoomArm", Size = Vector3.new(26, 0.4, 0.4), CFrame = CFrame.new(base.X - 2, 9, wallZ - 2) * CFrame.Angles(0, 0, math.rad(55)), Color = Color3.fromRGB(220, 40, 34), Material = Enum.Material.SmoothPlastic, CanCollide = false })
		local sign = part(gate, { Name = "Sign", Size = Vector3.new(14, 3, 0.2), CFrame = CFrame.lookAt(Vector3.new(base.X, 13, wallZ - 1.8), Vector3.new(base.X, 13, wallZ - 20)), Color = Color3.fromRGB(30, 30, 30), CanCollide = false })
		stencil(sign, Enum.NormalId.Front, "MILITARY EXIT  -  CONVOY ONLY", Color3.fromRGB(255, 196, 70))
	end

	-- High-value cases at both exits
	local lc = workspace:FindFirstChild("LootContainers")
	if lc then for _, c in ipairs(lc:GetChildren()) do if c:GetAttribute("SiteCase") then c:Destroy() end end end
	local template = lc and lc:FindFirstChild("WeaponCase")
	if template then
		for i, pos in ipairs({ g(20, 30), g(34, -10), ground(lzc.X - 44, lzc.Z + 20), ground(lzc.X + 30, lzc.Z - 40) }) do
			local c = template:Clone()
			c:PivotTo(CFrame.new(pos) * CFrame.Angles(0, i, 0))
			local bcf, bsize = c:GetBoundingBox()
			c:PivotTo(c:GetPivot() + Vector3.new(0, pos.Y - (bcf.Position.Y - bsize.Y / 2), 0))
			c:SetAttribute("Searched", nil); c:SetAttribute("SiteCase", true)
			c.Parent = lc
		end
		report.extraCases = 4
	end
	report.lz = tostring(lzc); report.convoy = tostring(ccExtract); report.gate = wallZ ~= nil
	return report
end

-- Current layout (CityGen's reserved blocks)
---------------------------------------------------------------------------
-- BuildAt2: same two sites, dressed only with real assets (MapKit +
-- MapKit.Military: Jayhawk, troop/cargo trucks, Humvee, APC, containers,
-- hesco, camo nets, village lamps). Gameplay pieces (radio post + flare,
-- circle markers, pad markings) stay.
---------------------------------------------------------------------------
function M.BuildAt2(lzc, cc)
	local report = {}
	for _, n in ipairs({ "ExtractionPoints", "ExtractionSites" }) do local o = workspace:FindFirstChild(n); if o then o:Destroy() end end
	local points = Instance.new("Folder"); points.Name = "ExtractionPoints"; points.Parent = workspace
	local sites = Instance.new("Folder"); sites.Name = "ExtractionSites"; sites.Parent = workspace
	rayParams = RaycastParams.new(); rayParams.RespectCanCollide = true
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { points, sites, workspace.Lobby, workspace.Enemies }
	local kit = game.ServerStorage:FindFirstChild("MapKit")
	local mil = kit and kit:FindFirstChild("Military")
	local function src(name) return (kit and kit:FindFirstChild(name)) or (mil and mil:FindFirstChild(name)) end
	local function put(name, cf, parent)
		local s = src(name); if not s then return end
		local c = s:Clone(); c:PivotTo(cf); c.Parent = parent; return c
	end
	local lampSrc
	for _, d in ipairs(workspace.VILLAGE:GetDescendants()) do
		if d:IsA("Model") and d.Name == "StreetLamp" and d.Parent.Name == "StreetLamp" then lampSrc = d break end
	end
	local function lampAt(pos, parent, bright)
		if not lampSrc then return end
		local c = lampSrc:Clone()
		for _, d in ipairs(c:GetDescendants()) do if d:IsA("LuaSourceContainer") then d:Destroy() elseif d:IsA("BasePart") then d.Anchored = true end end
		local cf, s = c:GetBoundingBox()
		c:PivotTo(c:GetPivot() + (pos - (cf.Position - Vector3.new(0, s.Y / 2, 0))))
		c.Parent = parent
		local top, ty = nil, -math.huge
		for _, d in ipairs(c:GetDescendants()) do if d:IsA("BasePart") and d.Position.Y > ty then top, ty = d, d.Position.Y end end
		if top and bright then
			local l = Instance.new("SpotLight"); l.Face = Enum.NormalId.Bottom; l.Angle = 120; l.Range = 45; l.Brightness = 2; l.Color = Color3.fromRGB(255, 240, 215); l.Parent = top
		end
		return c
	end

	-- Landing zone ----------------------------------------------------------
	lzc = ground(lzc.X, lzc.Z) + Vector3.new(0, 0.25, 0)
	local lz = Instance.new("Model"); lz.Name = "EvacLZ"; lz.Parent = sites
	part(lz, { Name = "Pad", Size = Vector3.new(56, 0.3, 56), CFrame = CFrame.new(lzc), Color = Color3.fromRGB(72, 72, 70), Material = Enum.Material.Concrete, CanCollide = true, CastShadow = false })
	for k = 0, 23 do
		local a = k / 24 * math.pi * 2
		part(lz, { Name = "Ring", Size = Vector3.new(0.8, 0.06, 3.4), CFrame = CFrame.new(lzc + Vector3.new(math.cos(a) * 20, 0.18, math.sin(a) * 20)) * CFrame.Angles(0, -a, 0),
			Color = YELLOW, Material = Enum.Material.SmoothPlastic, CanCollide = false, CanQuery = false, CastShadow = false })
	end
	for _, pr in ipairs({ { -4, 0, 1.4, 12 }, { 4, 0, 1.4, 12 }, { 0, 0, 8, 1.4 } }) do
		part(lz, { Name = "H", Size = Vector3.new(pr[3], 0.06, pr[4]), CFrame = CFrame.new(lzc + Vector3.new(pr[1], 0.18, pr[2])), Color = Color3.fromRGB(235, 232, 225), Material = Enum.Material.SmoothPlastic, CanCollide = false, CanQuery = false, CastShadow = false })
	end
	-- hesco on three sides (north side open to the road)
	for x = -46, 46, 5.2 do put("Hesco", CFrame.new(ground(lzc.X + x, lzc.Z - 48)), lz) end
	for z = -42.8, 30, 5.2 do
		put("Hesco", CFrame.new(ground(lzc.X - 48, lzc.Z + z)), lz)
		put("Hesco", CFrame.new(ground(lzc.X + 48, lzc.Z + z)), lz)
	end
	put("ShippingContainer", CFrame.new(ground(lzc.X - 38, lzc.Z - 36)) * CFrame.Angles(0, math.rad(90), 0), lz)
	put("ContainerStack", CFrame.new(ground(lzc.X + 36, lzc.Z - 32)), lz)
	put("CamoNet", CFrame.new(ground(lzc.X - 38, lzc.Z + 14)), lz)
	put("Tarp", CFrame.new(ground(lzc.X + 38, lzc.Z + 16)), lz)
	put("Generator", CFrame.new(ground(lzc.X, lzc.Z - 40)), lz)
	for k = 0, 2 do put("Crate", CFrame.new(ground(lzc.X + 30 + k * 4.5, lzc.Z + 30)), lz) end
	for _, c in ipairs({ Vector3.new(-30, 0, -30), Vector3.new(30, 0, -30), Vector3.new(-30, 0, 30), Vector3.new(30, 0, 30) }) do
		lampAt(ground(lzc.X + c.X, lzc.Z + c.Z), lz, true)
	end
	local heli = put("Jayhawk", CFrame.new(lzc + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, math.rad(35), 0), lz)
	if heli then
		heli.Name = "Helicopter"
		local body, by = nil, -1
		for _, d in ipairs(heli:GetDescendants()) do
			if d:IsA("BasePart") and not d:IsDescendantOf(heli:FindFirstChild("MainRotor") or heli) and d.Size.Magnitude > by then body, by = d, d.Size.Magnitude end
		end
		if body then
			local s = Instance.new("SpotLight"); s.Name = "Searchlight"; s.Face = Enum.NormalId.Bottom; s.Angle = 45; s.Range = 90; s.Brightness = 4
			s.Color = Color3.fromRGB(255, 248, 230); s.Shadows = true; s.Parent = body
		end
	end
	local lzPoint = Instance.new("Model"); lzPoint.Name = "EvacLZ"
	local center = part(lzPoint, { Name = "Center", Size = Vector3.new(2, 0.2, 2), CFrame = CFrame.new(lzc), Transparency = 1, CanCollide = false, CanQuery = false })
	lzPoint.PrimaryPart = center
	radioPost(lzPoint, ground(lzc.X + 26, lzc.Z + 26), "EVAC LZ", "Radio for the helicopter")
	circleMarkers(lzPoint, lzc, 24)
	lzPoint:SetAttribute("Label", "EVAC LZ"); lzPoint:SetAttribute("Radius", 24); lzPoint:SetAttribute("State", "Ready")
	lzPoint:SetAttribute("Vehicle", "Helicopter")
	lzPoint.Parent = points

	-- Convoy compound ---------------------------------------------------------
	local base = ground(cc.X, cc.Z)
	local cp = Instance.new("Model"); cp.Name = "ConvoyCheckpoint"; cp.Parent = sites
	local function g(dx, dz) return ground(base.X + dx, base.Z + dz) end
	local fp = src("FencePanel")
	if fp then
		local _, fs = fp:GetBoundingBox()
		local step = math.max(fs.X, fs.Z) - 0.1
		local along = fs.Z >= fs.X -- panel runs along its local Z
		local function fenceLine(a, b, gapAt)
			local dir = (b - a).Unit
			local yaw = math.deg(math.atan2(-dir.X, -dir.Z)) + (along and 0 or 90)
			for d = step / 2, (b - a).Magnitude, step do
				if not gapAt or math.abs(d - gapAt) > 12 then
					local p = a + dir * d
					put("FencePanel", CFrame.new(ground(p.X, p.Z)) * CFrame.Angles(0, math.rad(yaw), 0), cp)
				end
			end
		end
		fenceLine(Vector3.new(base.X - 46, 0, base.Z - 40), Vector3.new(base.X - 46, 0, base.Z + 40))
		fenceLine(Vector3.new(base.X + 46, 0, base.Z - 40), Vector3.new(base.X + 46, 0, base.Z + 40))
		fenceLine(Vector3.new(base.X - 46, 0, base.Z + 40), Vector3.new(base.X + 46, 0, base.Z + 40), 46)
		fenceLine(Vector3.new(base.X - 46, 0, base.Z - 40), Vector3.new(base.X + 46, 0, base.Z - 40), 46)
	end
	for _, dx in ipairs({ -20, -15, 15, 20 }) do put("Hesco", CFrame.new(g(dx, -45)), cp) end
	-- the escape truck: its forward axis points north so the client drives it out
	local tk = put("TroopTruck", CFrame.new(base + Vector3.new(0, 0, 6)), cp)
	if tk then
		tk.Name = "Truck"; tk:SetAttribute("ForPoint", "Convoy")
		local pv = tk:GetPivot()
		local _, ts = tk:GetBoundingBox()
		local axis = ts.X >= ts.Z and Vector3.new(1, 0, 0) or Vector3.new(0, 0, 1)
		local seat = tk:FindFirstChildWhichIsA("VehicleSeat", true) or tk:FindFirstChildWhichIsA("Seat", true)
		local sign = 1
		if seat then sign = ((seat.Position - pv.Position):Dot(axis) >= 0) and 1 or -1 end
		local fwd = axis * sign
		tk.WorldPivot = CFrame.lookAt(pv.Position, pv.Position + fwd)
		tk:PivotTo(CFrame.lookAt(base + Vector3.new(0, 0, 6), base + Vector3.new(0, 0, 60)))
	end
	put("Humvee", CFrame.new(g(-24, 10)) * CFrame.Angles(0, math.rad(8), 0), cp)
	put("APC", CFrame.new(g(24, 12)) * CFrame.Angles(0, math.rad(-6), 0), cp)
	put("CargoTruck", CFrame.new(g(28, -20)) * CFrame.Angles(0, math.rad(90), 0), cp)
	put("Generator", CFrame.new(g(-26, -26)), cp)
	put("CamoNet", CFrame.new(g(-30, 28)), cp)
	for k = 0, 3 do put("Crate", CFrame.new(g(-34 + k * 4.5, -34)), cp) end
	lampAt(g(-40, -34), cp, true); lampAt(g(40, 34), cp, true); lampAt(g(40, -34), cp, true)
	local ccExtract = base + Vector3.new(0, 0, -14)
	local cvPoint = Instance.new("Model"); cvPoint.Name = "Convoy"
	local center2 = part(cvPoint, { Name = "Center", Size = Vector3.new(2, 0.2, 2), CFrame = CFrame.new(ccExtract), Transparency = 1, CanCollide = false, CanQuery = false })
	cvPoint.PrimaryPart = center2
	radioPost(cvPoint, ccExtract + Vector3.new(14, 0, -8), "CONVOY", "Radio the convoy")
	circleMarkers(cvPoint, ccExtract, 14)
	cvPoint:SetAttribute("Label", "CONVOY"); cvPoint:SetAttribute("Radius", 14); cvPoint:SetAttribute("State", "Ready")
	cvPoint:SetAttribute("Vehicle", "Truck")
	cvPoint.Parent = points
	-- Turn the whole compound to face the exit direction (it's laid out facing north).
	local exitDir = (M.CONVOY_EXIT or Vector3.new(0, 0, 1)).Unit
	local turn = math.atan2(exitDir.X, exitDir.Z)
	if math.abs(turn) > 0.01 then
		local rot = CFrame.new(base) * CFrame.Angles(0, turn, 0) * CFrame.new(-base)
		cp:PivotTo(rot * cp:GetPivot())
		cvPoint:PivotTo(rot * cvPoint:GetPivot())
	end
	local d = workspace:FindFirstChild("Districts")
	local pw = (d and d:FindFirstChild("PerimeterWall")) or workspace:FindFirstChild("Perimeter")
	local opened = 0
	for _, w in ipairs(pw and pw:GetChildren() or {}) do
		local pos = w:IsA("BasePart") and w.Position or (w:IsA("Model") and w:GetPivot().Position)
		local rel = pos and (pos - base)
		local ahead = rel and rel:Dot(exitDir)
		if rel and ahead > 60 and (rel - exitDir * ahead).Magnitude < 16 then w:Destroy(); opened += 1 end
	end
	report.gateOpened = opened

	-- High-value cases at both exits
	local lc = workspace:FindFirstChild("LootContainers")
	if lc then for _, c in ipairs(lc:GetChildren()) do if c:GetAttribute("SiteCase") then c:Destroy() end end end
	local template = lc and lc:FindFirstChild("WeaponCase")
	if template then
		for i, pos in ipairs({ g(20, 30), g(34, -2), ground(lzc.X - 40, lzc.Z + 26), ground(lzc.X + 26, lzc.Z - 40) }) do
			local c = template:Clone()
			c:PivotTo(CFrame.new(pos) * CFrame.Angles(0, i, 0))
			local bcf, bsize = c:GetBoundingBox()
			c:PivotTo(c:GetPivot() + Vector3.new(0, pos.Y - (bcf.Position.Y - bsize.Y / 2), 0))
			c:SetAttribute("Searched", nil); c:SetAttribute("SiteCase", true)
			c.Parent = lc
		end
		report.extraCases = 4
	end
	report.lz = tostring(lzc); report.convoy = tostring(ccExtract); report.heli = heli ~= nil; report.truck = tk ~= nil
	return report
end

-- Current layout: both sites in the military staging zone on the original
-- city's east field (MilitaryZone), convoy driving out through the east wall.
M.CONVOY_EXIT = Vector3.new(1, 0, 0)
M.Build = function() return M.BuildAt2(Vector3.new(175, 0, -150), Vector3.new(200, 0, 120)) end

return M
