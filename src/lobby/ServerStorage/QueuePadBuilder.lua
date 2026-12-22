-- QueuePadBuilder (Studio tool, not used at runtime)
--
-- Builds what QueueService runs, in the lobby (Workspace.Lobby.QueuePads):
--   * the Survival CONVOY: two army Humvees waiting on the road at the
--     garden's north-west corner, a floodlight, a checkpoint sign and a painted
--     boarding box behind the rear Humvee (the queue zone). The garden's
--     invisible wall gets a gap there and a fenced bay around the convoy.
--   * circle pads (Campaign, "in development", at the temple)
-- and, in a match place, the Humvee that drops a squad off (Workspace.DropConvoy).
--
-- Run from the command bar:
--   require(game.ServerStorage.QueuePadBuilder).Build()           -- lobby
--   require(game.ServerStorage.QueuePadBuilder).BuildDropConvoy() -- match place
-- Re-running rebuilds. To add a mode: add it to PlaceConfig.MODES, add an
-- entry to PADS below, run Build().

local Builder = {}

local PADS = {
	{ kind = "convoy", name = "SurvivalConvoy", mode = "Endless",
	  road = Vector3.new(-97, 0, 177),     -- the rear (boarding) Humvee's centre, on the road
	  face = Vector3.new(0, 0, -1),        -- the convoy faces north, out of town
	  gap = 20,                            -- the lead Humvee's centre is this far ahead
	  zone = { across = 14, depth = 10.5 },-- boarding box behind the rear Humvee
	  bay = { minX = -110, maxX = -86, minZ = 146, maxZ = 192.5 }, -- walled loading bay
	  drive = 90,                          -- studs it drives before it's gone
	  color = Color3.fromRGB(205, 52, 44),
	  title = "TOKYO DEATH HIGHWAY", sub = "0-80 km+ Endless Convoy  \u{00B7}  board at the rear" },
	{ kind = "convoy", name = "CampaignConvoy", mode = "Campaign",
	  road = Vector3.new(100, 0, 99),     -- market lane (MarketBuilder), rear Humvee's centre
	  face = Vector3.new(1, 0, 0),        -- drives east out through the checkpoint gap in the T-walls
	  gap = 20,
	  zone = { across = 14, depth = 10.5 },
	  drive = 90,
	  color = Color3.fromRGB(196, 176, 120),
	  title = "CAMPAIGN", sub = "Chapter 1  \u{00B7}  Last Light  \u{00B7}  private squad" },
}

local STONE = Color3.fromRGB(58, 56, 54)
local STONE_LIGHT = Color3.fromRGB(78, 75, 71)
local BONE = Color3.fromRGB(225, 218, 205)
local PAINT = Color3.fromRGB(214, 176, 54)
local OSWALD = "rbxasset://fonts/families/Oswald.json"

local function part(parent, name, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do p[k] = v end
	p.Parent = parent
	return p
end

local function ground(x, z, exclude)
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.FilterDescendantsInstances = exclude
	local hit = workspace:Raycast(Vector3.new(x, 60, z), Vector3.new(0, -120, 0), ray)
	return hit and hit.Position.Y or 0
end

local function label(parent, name, text, props)
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Text = text
	l.TextScaled = true
	for k, v in pairs(props) do l[k] = v end
	local stroke = Instance.new("UIStroke")
	stroke.Transparency = 0.45
	stroke.Parent = l
	l.Parent = parent
	return l
end

-- the floating sign over a pad: title, subtitle, and the Status line QueueService writes
local function sign(parent, at, spec)
	local anchor = part(parent, "SignAnchor", { Size = Vector3.new(0.2, 0.2, 0.2), CFrame = CFrame.new(at),
		Transparency = 1, CanCollide = false, CanQuery = false })
	local bb = Instance.new("BillboardGui")
	bb.Name = "Sign"
	bb.Size = UDim2.fromOffset(320, 96)
	bb.MaxDistance = 80
	bb.LightInfluence = 0
	bb.Parent = anchor
	label(bb, "Title", spec.title, { Size = UDim2.fromScale(1, 0.48), TextColor3 = spec.color, FontFace = Font.new(OSWALD, Enum.FontWeight.Bold) })
	label(bb, "Sub", spec.sub, { Size = UDim2.fromScale(1, 0.26), Position = UDim2.fromScale(0, 0.5), TextColor3 = BONE,
		FontFace = Font.new(OSWALD, Enum.FontWeight.Regular) })
	label(bb, "Status", "", { Size = UDim2.fromScale(1, 0.22), Position = UDim2.fromScale(0, 0.78), TextColor3 = BONE, TextTransparency = 0.15,
		FontFace = Font.new(OSWALD, Enum.FontWeight.Medium) })
	return anchor
end

---------------------------------------------------------------------------
-- Humvees
---------------------------------------------------------------------------
-- a static Humvee from the map kit, seats disabled, headlight beams added.
-- Its pivot (the Root part) is where the tyres meet the road, front = look
-- direction, so PivotTo a point on the ground stands it on its wheels.
-- (Studio's move tool drops a model by its bounding box, which hangs below the
-- tyres here, so dragging one by hand leaves it floating - and TravelClient puts
-- it back on its Parked CFrame at runtime anyway. Move it here and rebuild.)
local TYRE_SINK = 0.06 -- tyres pressed a hair into the road
local HUMVEE_SCALE = 1.5 -- R6 players are 4 wide and 5.5 tall; the kit Humvee is real-world size (ward rescale, Nov 2026)

local function lowestY(p)
	local c, h = p.CFrame, p.Size / 2
	return c.Position.Y - (math.abs(c.RightVector.Y) * h.X + math.abs(c.UpVector.Y) * h.Y + math.abs(c.LookVector.Y) * h.Z)
end

local function humvee(parent, name, cf)
	-- our own JGSDF High Mobility Vehicle (ServerStorage.OwnKit, Nov 21 2026) when it's there;
	-- the MapKit (Toolbox) Humvee below is only the fallback
	local okKit, OwnKit = pcall(function() return require(game:GetService("ServerStorage"):WaitForChild("OwnKit", 2)) end)
	if okKit and type(OwnKit) == "table" and OwnKit.vehicle and OwnKit.DATA and OwnKit.DATA.LK_HMV then
		local v = OwnKit.vehicle("LK_HMV")
		v.Name = name
		v.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- streams in whole, so it can drive as one
		v:PivotTo(cf)
		v:SetAttribute("Parked", cf)
		v.Parent = parent
		return v
	end
	local src = game:GetService("ServerStorage").MapKit.Military.Humvee
	local m = src:Clone()
	m.Name = name
	m:ScaleTo(m:GetScale() * HUMVEE_SCALE)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- streams in whole, so it can drive as one
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("Seat") or d:IsA("VehicleSeat") then d.Disabled = true end
		if d:IsA("BasePart") then d.Anchored = true; d.CanTouch = false end
		if d:IsA("LuaSourceContainer") then d:Destroy() end
	end
	-- the bottom of the visible tyres, above the kit model's own pivot
	local base = m:GetPivot()
	local tyre = math.huge
	local wheels = m:FindFirstChild("Wheels")
	for _, d in ipairs((wheels or m):GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 1 then tyre = math.min(tyre, lowestY(d) - base.Position.Y) end
	end
	if tyre == math.huge then tyre = 0 end
	local lift = tyre + TYRE_SINK -- the pivot sits this far above the kit's, just above the tyre bottoms
	-- headlight beams (off until the engine runs; TravelClient switches them)
	local body = Instance.new("Part")
	body.Name = "Root"
	body.Size = Vector3.new(0.2, 0.2, 0.2)
	body.Transparency = 1
	body.Anchored = true
	body.CanCollide = false
	body.CanQuery = false
	body.CanTouch = false
	body.CFrame = base * CFrame.new(0, lift, 0)
	body.Parent = m
	for _, side in ipairs({ -2.2, 2.2 }) do
		local a = Instance.new("Attachment")
		a.Name = "Headlight"
		a.Position = Vector3.new(side * HUMVEE_SCALE, 3.1 * HUMVEE_SCALE - lift, -7.7 * HUMVEE_SCALE)
		a.Parent = body
		local s = Instance.new("SpotLight")
		s.Name = "Beam"
		s.Face = Enum.NormalId.Front
		s.Angle = 55
		s.Range = 40
		s.Brightness = 3
		s.Color = Color3.fromRGB(255, 240, 210)
		s.Shadows = true
		s.Enabled = false
		s.Parent = a
	end
	m.PrimaryPart = body
	m:PivotTo(cf)
	m:SetAttribute("Parked", cf)
	m.Parent = parent
	return m
end

---------------------------------------------------------------------------
-- Convoy pad (lobby)
---------------------------------------------------------------------------
local function buildConvoy(folder, spec)
	local lobby = workspace.Lobby
	local exclude = { folder, lobby }
	local look = spec.face.Unit
	local right = look:Cross(Vector3.yAxis)
	local back = -look

	local m = Instance.new("Model")
	m.Name = spec.name
	m:SetAttribute("Mode", spec.mode)
	m:SetAttribute("Color", spec.color)
	m:SetAttribute("Kind", "convoy")
	m:SetAttribute("Drive", spec.drive)
	m:SetAttribute("IdleText", "BOARD AT THE REAR")
	m:SetAttribute("LeaveHint", "Step away from the convoy to leave")

	-- vehicles
	local vehicles = Instance.new("Folder")
	vehicles.Name = "Vehicles"
	vehicles.Parent = m
	local rearPos = Vector3.new(spec.road.X, ground(spec.road.X, spec.road.Z, exclude), spec.road.Z)
	local leadPos = rearPos + look * spec.gap * HUMVEE_SCALE
	leadPos = Vector3.new(leadPos.X, ground(leadPos.X, leadPos.Z, exclude), leadPos.Z)
	humvee(vehicles, "Transport", CFrame.lookAt(rearPos, rearPos + look))
	humvee(vehicles, "Lead", CFrame.lookAt(leadPos, leadPos + look))

	-- boarding box behind the transport (the queue zone) and its paint
	local zoneCenter = rearPos + back * (7.8 * HUMVEE_SCALE + spec.zone.depth / 2) + Vector3.new(0, 3.5, 0)
	local zone = part(m, "Zone", { Size = Vector3.new(spec.zone.across, 7, spec.zone.depth),
		CFrame = CFrame.lookAt(zoneCenter, zoneCenter + look), Transparency = 1, CanCollide = false, CanQuery = false })
	m.PrimaryPart = zone
	local gy = rearPos.Y + 0.06
	local zc = Vector3.new(zoneCenter.X, gy, zoneCenter.Z)
	local function stripe(name, offset, len, alongLook)
		local size = alongLook and Vector3.new(0.35, 0.05, len) or Vector3.new(len, 0.05, 0.35)
		part(m, name, { Size = size, CFrame = CFrame.lookAt(zc + offset, zc + offset + look), Color = PAINT,
			Material = Enum.Material.SmoothPlastic, CanCollide = false, CanQuery = false, CastShadow = false })
	end
	local hx, hz = spec.zone.across / 2, spec.zone.depth / 2
	stripe("Paint", right * hx, spec.zone.depth, true)
	stripe("Paint", -right * hx, spec.zone.depth, true)
	stripe("Paint", look * hz, spec.zone.across, false)
	stripe("Paint", back * hz, spec.zone.across, false)
	local stencil = part(m, "Stencil", { Size = Vector3.new(8, 0.05, 2.4), CFrame = CFrame.lookAt(zc + back * 1.2, zc + back * 1.2 + back),
		Transparency = 1, CanCollide = false, CanQuery = false })
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Top
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 40
	sg.LightInfluence = 1
	sg.Parent = stencil
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = "CONVOY  \u{00B7}  BOARD HERE"
	t.TextScaled = true
	t.TextColor3 = PAINT
	t.TextTransparency = 0.15
	t.FontFace = Font.new(OSWALD, Enum.FontWeight.Bold)
	t.Parent = sg

	-- floodlight on a pole at the bay's side, aimed at the boarding box
	local polePos = zc + right * (hx + 2.2) + back * (hz - 1)
	part(m, "FloodPole", { Size = Vector3.new(0.5, 9, 0.5), CFrame = CFrame.new(polePos + Vector3.new(0, 4.5, 0)),
		Color = Color3.fromRGB(46, 50, 44), Material = Enum.Material.Metal, CanCollide = true })
	local headPos = polePos + Vector3.new(0, 8.8, 0)
	local lamp = part(m, "FloodLamp", { Size = Vector3.new(1.6, 1, 0.8), CFrame = CFrame.lookAt(headPos, zc + look * 2),
		Color = Color3.fromRGB(240, 236, 220), Material = Enum.Material.Neon, CanCollide = false, CastShadow = false })
	local fl = Instance.new("SpotLight")
	fl.Face = Enum.NormalId.Front
	fl.Angle = 70
	fl.Range = 34
	fl.Brightness = 2.2
	fl.Color = Color3.fromRGB(255, 236, 200)
	fl.Shadows = true
	fl.Parent = lamp

	-- checkpoint board on the other side, facing the garden
	local boardPos = zc - right * (hx + 2) + back * (hz - 0.5)
	for _, dx in ipairs({ -1.4, 1.4 }) do
		part(m, "BoardLeg", { Size = Vector3.new(0.3, 3.4, 0.3), CFrame = CFrame.new(boardPos + right * dx + Vector3.new(0, 1.7, 0)),
			Color = Color3.fromRGB(46, 50, 44), Material = Enum.Material.Metal, CanCollide = true })
	end
	local board = part(m, "Board", { Size = Vector3.new(3.8, 2.2, 0.15), CFrame = CFrame.lookAt(boardPos + Vector3.new(0, 3.9, 0), boardPos + Vector3.new(0, 3.9, 0) + back),
		Color = Color3.fromRGB(70, 78, 58), Material = Enum.Material.SmoothPlastic, CanCollide = true })
	local bg = Instance.new("SurfaceGui")
	bg.Face = Enum.NormalId.Front
	bg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	bg.PixelsPerStud = 80
	bg.LightInfluence = 1
	bg.Parent = board
	local function boardText(text, y, h, font, color)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size = UDim2.new(0.9, 0, h, 0)
		l.Position = UDim2.new(0.05, 0, y, 0)
		l.Text = text
		l.TextScaled = true
		l.TextColor3 = color
		l.FontFace = Font.new(OSWALD, font)
		l.Parent = bg
	end
	boardText("JGSDF 34TH  \u{00B7}  EVAC CONVOY", 0.08, 0.16, Enum.FontWeight.Medium, Color3.fromRGB(232, 224, 200))
	boardText("SHIMOKAWA WARD", 0.27, 0.34, Enum.FontWeight.Bold, Color3.fromRGB(240, 232, 210))
	boardText("SQUADS OF FOUR  \u{00B7}  BOARD AT THE REAR", 0.66, 0.15, Enum.FontWeight.Regular, Color3.fromRGB(214, 176, 54))
	boardText("ARMED PERSONNEL ONLY", 0.82, 0.12, Enum.FontWeight.Regular, Color3.fromRGB(200, 90, 70))

	-- sign over the transport, and where players coming back from a match land
	sign(m, rearPos + Vector3.new(0, 12, 0), spec)
	-- (on the grass just behind the boarding box, so landing there doesn't queue you)
	local ap = zc + back * (hz + 3.5)
	local arrivalPos = Vector3.new(ap.X, ground(ap.X, ap.Z, exclude) + 3, ap.Z)
	part(m, "Arrival", { Size = Vector3.new(1, 1, 1), CFrame = CFrame.lookAt(arrivalPos, arrivalPos + back),
		Transparency = 1, CanCollide = false, CanQuery = false })

	m.Parent = folder

	-- the garden's invisible wall: open a gap onto the road and wall in the bay
	local b = spec.bay
	local walls = b and lobby:FindFirstChild("Boundary") -- only the Survival convoy has a walled bay
	if walls then
		for _, w in ipairs(walls:GetChildren()) do
			if w.Name:sub(1, 3) == "Bay" then w:Destroy() end
		end
		local south = walls:FindFirstChild("South")
		if south then
			local x0 = b.maxX
			local x1 = south:GetAttribute("FullMaxX") or (south.Position.X + south.Size.X / 2)
			south:SetAttribute("FullMaxX", x1)
			south.Size = Vector3.new(x1 - x0, south.Size.Y, south.Size.Z)
			south.Position = Vector3.new((x0 + x1) / 2, south.Position.Y, south.Position.Z)
		end
		local H, Y = 44, 16.5
		local function wall(name, a, c)
			local mid = (a + c) / 2
			local size = Vector3.new(math.max(1.1, math.abs(c.X - a.X)), H, math.max(1.1, math.abs(c.Z - a.Z)))
			part(walls, name, { Size = size, CFrame = CFrame.new(mid.X, Y, mid.Z), Transparency = 1, CanCollide = true, CanQuery = false })
		end
		wall("BayWest", Vector3.new(b.minX, 0, b.minZ), Vector3.new(b.minX, 0, b.maxZ))
		wall("BayEast", Vector3.new(b.maxX, 0, b.minZ), Vector3.new(b.maxX, 0, b.maxZ))
		wall("BayNorth", Vector3.new(b.minX, 0, b.minZ), Vector3.new(b.maxX, 0, b.minZ))
	end
	return ("%s: transport at (%.1f, %.1f, %.1f), zone %s"):format(spec.name, rearPos.X, rearPos.Y, rearPos.Z, tostring(zone.Position))
end

---------------------------------------------------------------------------
-- Circle pad (lobby)
---------------------------------------------------------------------------
local function disc(parent, name, center, diameter, thickness, top, color, material)
	return part(parent, name, {
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(thickness, diameter, diameter),
		CFrame = CFrame.new(center.X, top - thickness / 2, center.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = color, Material = material, CanCollide = false, CastShadow = false,
	})
end

local function buildCircle(folder, spec, marker)
	local g = ground(spec.x, spec.z, { folder, workspace.Lobby })
	local c = Vector3.new(spec.x, g, spec.z)
	local look = spec.face.Unit
	local right = look:Cross(Vector3.yAxis)
	local r = spec.radius

	local m = Instance.new("Model")
	m.Name = spec.name
	m:SetAttribute("Mode", spec.mode)
	m:SetAttribute("Radius", r)
	m:SetAttribute("Color", spec.color)
	m:SetAttribute("Kind", "circle")

	local center = part(m, "Center", { Size = Vector3.new(1, 1, 1), CFrame = CFrame.lookAt(c, c + look),
		Transparency = 1, CanCollide = false, CanQuery = false })
	m.PrimaryPart = center

	disc(m, "Rim", c, 2 * r + 0.6, 0.2, g + 0.1, spec.color, Enum.Material.Neon)
	disc(m, "Floor", c, 2 * r, 0.24, g + 0.14, STONE, Enum.Material.Slate)
	disc(m, "InnerRim", c, 2 * r * 0.62 + 0.3, 0.2, g + 0.16, spec.color, Enum.Material.Neon)
	disc(m, "InnerFloor", c, 2 * r * 0.62, 0.24, g + 0.18, STONE_LIGHT, Enum.Material.Slate)

	for i = 0, 3 do
		local a = math.rad(45 + 90 * i)
		local dir = look * math.cos(a) + right * math.sin(a)
		local p = c + dir * (r + 0.9)
		part(m, "Post", { Size = Vector3.new(0.8, 2.4, 0.8), CFrame = CFrame.lookAt(p + Vector3.new(0, 1.2, 0), p + Vector3.new(0, 1.2, 0) + look),
			Color = STONE, Material = Enum.Material.Slate, CanCollide = true })
		local cap = part(m, "Light", { Size = Vector3.new(0.5, 0.35, 0.5), CFrame = CFrame.new(p + Vector3.new(0, 2.575, 0)),
			Color = spec.color, Material = Enum.Material.Neon, CanCollide = false, CastShadow = false })
		if i == 0 then
			local light = Instance.new("PointLight")
			light.Color = spec.color
			light.Range = 10
			light.Brightness = 0.7
			light.Shadows = false
			light.Parent = cap
		end
	end

	if marker then
		for _, d in ipairs(marker:GetChildren()) do
			if d:IsA("ProximityPrompt") or d:IsA("BillboardGui") then d:Destroy() end
		end
		marker.Name = "Marker"
		marker.CFrame = CFrame.lookAt(c + Vector3.new(0, 0.8, 0), c + Vector3.new(0, 0.8, 0) + look)
		marker.Parent = m
	end

	sign(m, c + Vector3.new(0, spec.signHeight, 0), spec)
	m.Parent = folder
	return ("%s at (%.1f, %.1f, %.1f) r=%.1f"):format(spec.name, c.X, c.Y, c.Z, r)
end

---------------------------------------------------------------------------
function Builder.Build()
	local lobby = workspace:FindFirstChild("Lobby")
	assert(lobby, "Workspace.Lobby is missing")
	local old = lobby:FindFirstChild("QueuePads")

	-- the old torii pad's mist and red glow stay under the torii as decoration
	local toriiMist = lobby:FindFirstChild("ToriiMist")
	if not toriiMist then
		toriiMist = lobby:FindFirstChild("SurvivalGate")
			or (old and old:FindFirstChild("SurvivalPad") and old.SurvivalPad:FindFirstChild("Marker"))
		if toriiMist then
			for _, d in ipairs(toriiMist:GetChildren()) do
				if d:IsA("ProximityPrompt") or d:IsA("BillboardGui") then d:Destroy() end
			end
			toriiMist.Name = "ToriiMist"
			toriiMist.Parent = lobby
		end
	end

	-- keep circle pads' old markers (they may already sit inside the pads)
	local markers = {}
	for _, spec in ipairs(PADS) do
		if spec.marker then
			local mk = lobby:FindFirstChild(spec.marker)
			local pad = old and old:FindFirstChild(spec.name)
			if not mk and pad then mk = pad:FindFirstChild("Marker") end
			if mk then mk.Parent = nil; markers[spec.name] = mk end
		end
	end
	if old then old:Destroy() end
	local folder = Instance.new("Folder")
	folder.Name = "QueuePads"
	folder.Parent = lobby

	local report = {}
	for _, spec in ipairs(PADS) do
		if spec.kind == "convoy" then
			table.insert(report, buildConvoy(folder, spec))
		else
			table.insert(report, buildCircle(folder, spec, markers[spec.name]))
		end
	end
	local remotes = game:GetService("ReplicatedStorage").HorrorGame.Remotes
	if not remotes:FindFirstChild("QueueEvent") then
		local e = Instance.new("RemoteEvent")
		e.Name = "QueueEvent"
		e.Parent = remotes
	end
	return table.concat(report, "\n")
end

-- Match place: the Humvee that has just dropped the squad off, parked right in
-- front of the landing slots at SurvivalSpawn. LobbyService sends it off.
function Builder.BuildDropConvoy()
	local spawn = workspace:FindFirstChild("SurvivalSpawn")
	assert(spawn, "Workspace.SurvivalSpawn is missing")
	local old = workspace:FindFirstChild("DropConvoy")
	if old then old:Destroy() end
	local look = Vector3.new(spawn.CFrame.LookVector.X, 0, spawn.CFrame.LookVector.Z).Unit
	-- the squad stands in two rows (0 and 4 studs ahead of the spawn); park ahead of them
	local p = spawn.Position + look * (4 + 3 + 7.8)
	p = Vector3.new(p.X, ground(p.X, p.Z, { spawn }), p.Z)
	local m = Instance.new("Model")
	m.Name = "DropConvoy"
	m:SetAttribute("Drive", 64) -- (Shimokawa Ward: stops short of the supply crate at the next crossroads)
	local v = humvee(m, "Transport", CFrame.lookAt(p, p + look))
	m.PrimaryPart = v.PrimaryPart
	m.Parent = workspace
	return ("DropConvoy at (%.1f, %.1f, %.1f)"):format(p.X, p.Y, p.Z)
end

return Builder
