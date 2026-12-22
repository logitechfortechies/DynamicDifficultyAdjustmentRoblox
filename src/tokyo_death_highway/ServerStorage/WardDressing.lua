-- WardDressing (dev tool -- lives in ServerStorage, never runs in game)
--
-- Procedurally dresses the city as a quarantined ward at night:
--  * roadblocks where roads run out at the edge of the district (concrete
--    barriers, sawhorses, warning sign, tape, red/blue light bar)
--  * burning wrecks and fire barrels (warm light in the dark)
--  * rubble, litter, tyres and blood on street-level ground
--  * an invisible boundary round the whole map so nobody walks off the edge
-- Everything is built into Workspace.WardDressing from a fixed seed, so a
-- rebuild gives the same result. Regenerate from the command bar with:
--     require(game.ServerStorage.WardDressing:Clone()).Build()
-- Light tags read by the Weather client script: "FireLight" (flicker),
-- "Siren" (red/blue alternate).

local CollectionService = game:GetService("CollectionService")

local M = {}

M.SEED = 7
M.AREA = { x0 = -425, x1 = 275, z0 = -218, z1 = 341 } -- where clutter goes (original city, inset)
M.MAP  = { x0 = -437, x1 = 287, z0 = -230, z1 = 353 } -- outer boundary = original city (MilitaryZone.BOUNDS)
-- Code-built litter/rubble/tyres are retired (they looked fake); burning
-- barrels and roadblocks use real MapKit meshes.
M.COUNTS = { blood = 120, litter = 0, rubble = 0, tyres = 0, barrels = 24 }

local SIGN_LINES = {
	{ "QUARANTINE ZONE", "WARD 7 EMERGENCY CORDON  \u{00B7}  DO NOT CROSS" },
	{ "ROAD CLOSED", "INFECTED AREA  \u{00B7}  NO ENTRY BEYOND THIS POINT" },
	{ "STOP", "CONTAINMENT LINE  \u{00B7}  TURN BACK" },
}

local folder, rng, rayParams, overlap

local function part(props, parent)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do p[k] = v end
	p.Parent = parent or folder
	return p
end

local function groundAt(x, z)
	local h = workspace:Raycast(Vector3.new(x, 150, z), Vector3.new(0, -300, 0), rayParams)
	if h and h.Position.Y > -6 and h.Position.Y < 6 and h.Normal.Y > 0.9 then return h.Position, h.Instance end
	return nil
end

-- true if a box of `size` standing on `pos` only touches flat floor parts
local function clearAt(pos, size)
	local parts = workspace:GetPartBoundsInBox(CFrame.new(pos + Vector3.new(0, size.Y / 2 + 0.3, 0)), size, overlap)
	for _, p in ipairs(parts) do
		if not p:IsA("Terrain") and not (p.Size.Y <= 2 and p.Position.Y + p.Size.Y / 2 <= pos.Y + 0.6) then return false end
	end
	return true
end

local function inLobby(x, z)
	local lr = workspace.Lobby:FindFirstChild("LobbyRegion")
	if not lr then return false end
	local rel = lr.CFrame:PointToObjectSpace(Vector3.new(x, lr.Position.Y, z))
	return math.abs(rel.X) < lr.Size.X / 2 + 10 and math.abs(rel.Z) < lr.Size.Z / 2 + 10
end
local function nearSpawn(x, z, r)
	local sp = workspace:FindFirstChild("SurvivalSpawn")
	return sp and (Vector2.new(x, z) - Vector2.new(sp.Position.X, sp.Position.Z)).Magnitude < r
end

local function flatCylinder(pos, diameter, color, transp, name, parent)
	return part({
		Name = name, Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.06, diameter, diameter),
		CFrame = CFrame.new(pos + Vector3.new(0, 0.04, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = color, Transparency = transp or 0, Material = Enum.Material.SmoothPlastic, CanQuery = false,
	}, parent)
end

local function surfaceText(p, face, title, sub, bg, fg)
	local sg = Instance.new("SurfaceGui")
	sg.Face = face
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 40
	sg.LightInfluence = 0.6
	sg.Parent = p
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1); f.BackgroundColor3 = bg; f.BorderSizePixel = 0; f.Parent = sg
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(0.94, sub and 0.58 or 0.9); t.Position = UDim2.fromScale(0.03, 0.05)
	t.BackgroundTransparency = 1; t.TextScaled = true; t.Text = title; t.TextColor3 = fg
	t.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold); t.Parent = f
	if sub then
		local s = Instance.new("TextLabel")
		s.Size = UDim2.fromScale(0.94, 0.28); s.Position = UDim2.fromScale(0.03, 0.66)
		s.BackgroundTransparency = 1; s.TextScaled = true; s.Text = sub; s.TextColor3 = fg
		s.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Medium); s.Parent = f
	end
end

---------------------------------------------------------------------------
-- Props
---------------------------------------------------------------------------
local function fireLight(parent, range, brightness)
	local l = Instance.new("PointLight")
	l.Color = Color3.fromRGB(255, 140, 60); l.Range = range; l.Brightness = brightness; l.Shadows = true
	l:SetAttribute("Base", brightness)
	l.Parent = parent
	CollectionService:AddTag(l, "FireLight")
end

local function barrel(pos, parent)
	local m = Instance.new("Model"); m.Name = "FireBarrel"; m.Parent = parent or folder
	local up = CFrame.new(pos + Vector3.new(0, 1.6, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), math.rad(90))
	part({ Name = "Drum", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3.2, 2.2, 2.2), CFrame = up,
		Color = Color3.fromRGB(96, 58, 38), Material = Enum.Material.CorrodedMetal, CanCollide = true, CastShadow = true }, m)
	for _, y in ipairs({ -0.9, 0.9 }) do
		part({ Name = "Rib", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.15, 2.32, 2.32), CFrame = up * CFrame.new(y, 0, 0),
			Color = Color3.fromRGB(60, 36, 24), Material = Enum.Material.CorrodedMetal }, m)
	end
	local top = part({ Name = "FireSource", Size = Vector3.new(1, 0.2, 1), Transparency = 1, CFrame = CFrame.new(pos + Vector3.new(0, 3.3, 0)) }, m)
	local f = Instance.new("Fire"); f.Size = 3.5; f.Heat = 8; f.Color = Color3.fromRGB(255, 150, 60); f.SecondaryColor = Color3.fromRGB(150, 30, 10); f.Parent = top
	local s = Instance.new("Smoke"); s.Color = Color3.fromRGB(45, 45, 45); s.Opacity = 0.2; s.RiseVelocity = 5; s.Size = 2; s.Parent = top
	fireLight(top, 22, 2.2)
end

local function blood(pos)
	local dark = Color3.fromRGB(rng:NextInteger(58, 78), 6, 6)
	local d = rng:NextNumber(2, 5)
	flatCylinder(pos, d, dark, 0.12, "Blood")
	for _ = 1, rng:NextInteger(1, 3) do
		local o = Vector3.new(rng:NextNumber(-d, d) * 0.6, 0, rng:NextNumber(-d, d) * 0.6)
		flatCylinder(pos + o, rng:NextNumber(0.5, 1.6), dark, 0.18, "Blood")
	end
	if rng:NextNumber() < 0.4 then -- drag mark
		local len = rng:NextNumber(4, 9)
		part({ Name = "BloodDrag", Size = Vector3.new(rng:NextNumber(0.5, 0.9), 0.05, len), Color = dark, Transparency = 0.3,
			Material = Enum.Material.SmoothPlastic, CanQuery = false,
			CFrame = CFrame.new(pos + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0) * CFrame.new(0, 0, -len / 2) })
	end
end

local LITTER_COLORS = { Color3.fromRGB(214, 208, 192), Color3.fromRGB(196, 186, 150), Color3.fromRGB(150, 160, 170), Color3.fromRGB(120, 100, 80) }
local function litter(pos)
	for _ = 1, rng:NextInteger(4, 7) do
		local o = Vector3.new(rng:NextNumber(-3, 3), 0.04, rng:NextNumber(-3, 3))
		part({ Name = "Litter", Size = Vector3.new(rng:NextNumber(0.6, 1.1), 0.04, rng:NextNumber(0.8, 1.3)),
			Color = LITTER_COLORS[rng:NextInteger(1, #LITTER_COLORS)], Material = Enum.Material.SmoothPlastic, CanQuery = false,
			CFrame = CFrame.new(pos + o) * CFrame.Angles(math.rad(rng:NextNumber(-6, 6)), rng:NextNumber(0, 6.28), 0) })
	end
end

local function rubble(pos)
	local m = Instance.new("Model"); m.Name = "Rubble"; m.Parent = folder
	for _ = 1, rng:NextInteger(5, 8) do
		local s = rng:NextNumber(0.6, 2)
		local g = rng:NextInteger(95, 140)
		local p = Instance.new(rng:NextNumber() < 0.5 and "WedgePart" or "Part")
		p.Anchored = true; p.CanTouch = false; p.CastShadow = false
		p.Size = Vector3.new(s * rng:NextNumber(0.7, 1.4), s * rng:NextNumber(0.4, 0.9), s)
		p.Color = Color3.fromRGB(g, g - 4, g - 10)
		p.Material = rng:NextNumber() < 0.5 and Enum.Material.Concrete or Enum.Material.Slate
		p.CFrame = CFrame.new(pos + Vector3.new(rng:NextNumber(-2, 2), s * 0.3, rng:NextNumber(-2, 2)))
			* CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, 6.28), rng:NextNumber(-0.4, 0.4))
		p.CanCollide = s > 1.2
		p.Parent = m
	end
end

local function tyre(pos)
	local flat = rng:NextNumber() < 0.6
	local cf = flat and (CFrame.new(pos + Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, 0, math.rad(90)))
		or (CFrame.new(pos + Vector3.new(0, 1.2, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0))
	part({ Name = "Tyre", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.8, 2.4, 2.4), CFrame = cf,
		Color = Color3.fromRGB(28, 28, 30), Material = Enum.Material.Rubber, CanCollide = true })
end

local function burn(target)
	local cf, size
	if target:IsA("Model") then cf, size = target:GetBoundingBox() else cf, size = target.CFrame, target.Size end
	local g = groundAt(cf.Position.X, cf.Position.Z)
	local src = part({ Name = "WreckFire", Size = Vector3.new(1, 1, 1), Transparency = 1, CFrame = CFrame.new(cf.Position + Vector3.new(0, size.Y * 0.25, 0)) })
	local f = Instance.new("Fire"); f.Size = math.clamp(math.max(size.X, size.Z) * 0.45, 6, 12); f.Heat = 14
	f.Color = Color3.fromRGB(255, 140, 50); f.SecondaryColor = Color3.fromRGB(160, 30, 10); f.Parent = src
	local s = Instance.new("Smoke"); s.Color = Color3.fromRGB(30, 30, 32); s.Opacity = 0.35; s.RiseVelocity = 9; s.Size = 7; s.Parent = src
	fireLight(src, 30, 2.6)
	if g then flatCylinder(g, math.max(size.X, size.Z) + 5, Color3.fromRGB(14, 12, 12), 0.3, "Scorch") end
end

---------------------------------------------------------------------------
-- Roadblocks
---------------------------------------------------------------------------
local function roadblock(center, along, facing, width)
	local m = Instance.new("Model"); m.Name = "Roadblock"; m.Parent = folder
	local n = math.max(2, math.floor(width / 6.6))
	local first = center - along * (n - 1) * 3.3
	local ends = {}
	for i = 1, n do
		local p = first + along * (i - 1) * 6.6
		local g = groundAt(p.X, p.Z)
		if g then
			local tipped = rng:NextNumber() < 0.12
			local cf = CFrame.lookAt(g, g + facing) * CFrame.Angles(0, math.rad(rng:NextNumber(-7, 7)), 0)
			cf = tipped and (cf * CFrame.new(0, 0.7, 0) * CFrame.Angles(math.rad(80), 0, 0)) or (cf * CFrame.new(0, 1.3, 0))
			part({ Name = "Barrier", Size = Vector3.new(6.2, 2.6, 1.4), CFrame = cf, Color = Color3.fromRGB(150, 148, 140),
				Material = Enum.Material.Concrete, CanCollide = true, CastShadow = true }, m)
			if not tipped then
				part({ Name = "Band", Size = Vector3.new(6.22, 0.35, 1.42), CFrame = cf * CFrame.new(0, 0.7, 0),
					Color = Color3.fromRGB(200, 40, 34), Material = Enum.Material.SmoothPlastic }, m)
			end
			table.insert(ends, g)
		end
	end
	if #ends == 0 then m:Destroy() return end

	-- tape strung along the line, city side
	local a, b = ends[1], ends[#ends]
	local mid = (a + b) / 2 + Vector3.new(0, 3.4, 0) + facing * 1.2
	local len = (b - a).Magnitude + 4
	local tape = part({ Name = "Tape", Size = Vector3.new(len, 0.45, 0.05), CFrame = CFrame.lookAt(mid, mid + facing),
		Color = Color3.fromRGB(230, 196, 40), Material = Enum.Material.SmoothPlastic }, m)
	surfaceText(tape, Enum.NormalId.Front, string.rep("QUARANTINE  \u{00B7}  DO NOT CROSS  \u{00B7}  ", math.max(1, math.floor(len / 12))), nil,
		Color3.fromRGB(230, 196, 40), Color3.fromRGB(20, 20, 20))

	-- sawhorses in front
	for _ = 1, rng:NextInteger(1, 2) do
		local p = center + along * rng:NextNumber(-width * 0.35, width * 0.35) + facing * 4
		local g = groundAt(p.X, p.Z)
		if g then
			local cf = CFrame.lookAt(g, g + facing) * CFrame.Angles(0, math.rad(rng:NextNumber(-15, 15)), 0)
			for k = 0, 3 do
				part({ Name = "Board", Size = Vector3.new(1.25, 0.6, 0.15), CFrame = cf * CFrame.new(-1.875 + k * 1.25, 2.6, 0),
					Color = (k % 2 == 0) and Color3.fromRGB(205, 40, 34) or Color3.fromRGB(235, 232, 225), Material = Enum.Material.SmoothPlastic }, m)
			end
			for _, x in ipairs({ -2.2, 2.2 }) do
				part({ Name = "Leg", Size = Vector3.new(0.2, 2.6, 0.2), CFrame = cf * CFrame.new(x, 1.3, 0), Color = Color3.fromRGB(60, 60, 60), CanCollide = true }, m)
			end
		end
	end

	-- warning sign behind the line, facing the city
	local sp = center - facing * 3
	local g = groundAt(sp.X, sp.Z)
	if g then
		local lines = SIGN_LINES[rng:NextInteger(1, #SIGN_LINES)]
		local cf = CFrame.lookAt(g, g + facing)
		local board = part({ Name = "Sign", Size = Vector3.new(8, 3.4, 0.2), CFrame = cf * CFrame.new(0, 5.4, 0),
			Color = Color3.fromRGB(30, 30, 30), CanCollide = true, CastShadow = true }, m)
		surfaceText(board, Enum.NormalId.Front, lines[1], lines[2], Color3.fromRGB(196, 36, 30), Color3.fromRGB(245, 240, 230))
		for _, x in ipairs({ -3.4, 3.4 }) do
			part({ Name = "Post", Size = Vector3.new(0.3, 7, 0.3), CFrame = cf * CFrame.new(x, 3.5, 0.2), Color = Color3.fromRGB(70, 70, 72), CanCollide = true }, m)
		end
	end

	-- red/blue light bar on a pole at one end
	local lp = a + along * -2
	local pg = groundAt(lp.X, lp.Z)
	if pg then
		part({ Name = "LightPole", Size = Vector3.new(0.35, 6, 0.35), CFrame = CFrame.new(pg + Vector3.new(0, 3, 0)), Color = Color3.fromRGB(60, 60, 62), CanCollide = true }, m)
		for i, col in ipairs({ Color3.fromRGB(255, 40, 40), Color3.fromRGB(40, 90, 255) }) do
			local lamp = part({ Name = "Beacon", Size = Vector3.new(0.8, 0.6, 0.8), Material = Enum.Material.Neon, Color = col,
				CFrame = CFrame.new(pg + Vector3.new(0, 6.3, 0)) * CFrame.new(along * (i == 1 and -0.5 or 0.5)) }, m)
			local l = Instance.new("PointLight"); l.Color = col; l.Range = 24; l.Brightness = 3; l.Enabled = (i == 1)
			l:SetAttribute("SirenPhase", i); l.Parent = lamp
			CollectionService:AddTag(l, "Siren")
		end
	end

	-- a fire barrel on the city side
	local bp = b + facing * 5 + along * 2
	local bg = groundAt(bp.X, bp.Z)
	if bg and clearAt(bg, Vector3.new(3, 3, 3)) then barrel(bg, m) end
end

-- Roadblocks go where a road runs out onto filler terrain (the edge of the
-- district), never where it meets another road.
-- Real-asset versions ---------------------------------------------------
local function kitSrc(name)
	local kit = game.ServerStorage:FindFirstChild("MapKit")
	if not kit then return end
	return kit:FindFirstChild(name) or (kit:FindFirstChild("Military") and kit.Military:FindFirstChild(name))
end
local function kitPut(name, cf, parent)
	local s = kitSrc(name); if not s then return end
	local c = s:Clone(); c:PivotTo(cf); c.Parent = parent or folder; return c
end
local function barrelKit(pos, parent)
	local c = kitPut("Barrel", CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), parent)
	if not c then return barrel(pos, parent) end
	c.Name = "FireBarrel"
	local p = c:FindFirstChildWhichIsA("BasePart", true)
	if p then
		local fire = Instance.new("Fire"); fire.Size = 3; fire.Heat = 7; fire.Parent = p
		fireLight(p, 16, 1.6)
	end
	return c
end
local function roadblockKit(center, along, inward, width)
	local m = Instance.new("Model"); m.Name = "Roadblock"; m.Parent = folder
	local yawAcross = math.deg(math.atan2(-along.Z, along.X)) -- T-wall face runs along the line
	local n = math.floor(width / 5.2)
	for i = 0, n - 1 do
		local off = -width / 2 + 2.6 + i * 5.2
		local g = groundAt(center.X + along.X * off, center.Z + along.Z * off)
		if g then kitPut("Hesco", CFrame.new(g), m) end
	end
	for i = -1, 1 do
		local p = center + inward * 7 + along * (i * 6.4)
		local g = groundAt(p.X, p.Z)
		if g then kitPut("TWall", CFrame.new(g) * CFrame.Angles(0, math.rad(yawAcross), 0), m) end
	end
	local bp = center + inward * 4 + along * (width / 2 - 3)
	local bg = groundAt(bp.X, bp.Z)
	if bg then barrelKit(bg, m) end
	if rng:NextNumber() < 0.5 then
		local vp = center + inward * 18 + along * rng:NextNumber(-6, 6)
		local vg = groundAt(vp.X, vp.Z)
		if vg then kitPut(rng:NextNumber() < 0.6 and "Humvee" or "APC", CFrame.new(vg) * CFrame.Angles(0, math.rad(yawAcross + rng:NextNumber(-25, 25)), 0), m) end
	end
end

-- A cordon wherever a road runs into the quarantine wall (CityGen's gate
-- markers face inward, 12 studs in from the wall).
local function placeRoadblocks()
	local count = 0
	local d = workspace:FindFirstChild("Districts")
	local gates = d and d:FindFirstChild("GateMarkers")
	for _, g in ipairs(gates and gates:GetChildren() or {}) do
		local inward = Vector3.new(g.CFrame.LookVector.X, 0, g.CFrame.LookVector.Z).Unit
		local along = Vector3.new(-inward.Z, 0, inward.X)
		roadblockKit(Vector3.new(g.Position.X, 0.1, g.Position.Z), along, inward, g:GetAttribute("Width") or 30)
		count += 1
	end
	return count
end

local function placeRoadblocksLegacy() -- old city road ends (unused since the expansion)
	local count = 0
	for _, road in ipairs(workspace.ROAD:GetDescendants()) do
		if road:IsA("BasePart") and road.Name == "Road" and road.Position.Y > -6 then
			local cf, s = road.CFrame, road.Size
			local axis, len, width
			if s.Z >= s.X then axis, len, width = cf.LookVector, s.Z, s.X else axis, len, width = cf.RightVector, s.X, s.Z end
			axis = Vector3.new(axis.X, 0, axis.Z).Unit
			for _, sign in ipairs({ 1, -1 }) do
				local dir = axis * sign
				local tip = road.Position + dir * (len / 2)
				local beyond = tip + dir * 12
				local _, inst = groundAt(beyond.X, beyond.Z)
				if inst and inst:IsA("Terrain") and not inLobby(tip.X, tip.Z) then
					local along = Vector3.new(-dir.Z, 0, dir.X)
					roadblockKit(Vector3.new(tip.X, road.Position.Y, tip.Z) - dir * 5, along, -dir, width)
					count += 1
				end
			end
		end
	end
	return count
end

---------------------------------------------------------------------------
-- Build
---------------------------------------------------------------------------
function M.Build()
	local old = workspace:FindFirstChild("WardDressing")
	if old then old:Destroy() end
	folder = Instance.new("Folder")
	folder.Name = "WardDressing"
	folder.Parent = workspace
	rng = Random.new(M.SEED)

	local exclude = { folder, workspace.Lobby, workspace.Enemies, workspace.ZombieSpawns }
	rayParams = RaycastParams.new(); rayParams.RespectCanCollide = true
	rayParams.FilterType = Enum.RaycastFilterType.Exclude; rayParams.FilterDescendantsInstances = exclude
	overlap = OverlapParams.new(); overlap.RespectCanCollide = true
	overlap.FilterType = Enum.RaycastFilterType.Exclude; overlap.FilterDescendantsInstances = exclude

	local report = {}
	report.roadblocks = workspace:FindFirstChild("Districts") and placeRoadblocks() or placeRoadblocksLegacy()

	-- burning wrecks
	local wrecks = 0
	for _, c in ipairs(workspace:GetChildren()) do
		if c.Name == "Car4" then burn(c); wrecks += 1 end
	end
	for _, n in ipairs({ "Nissan GTR R35 Widebody Kit", "NSX DRIFT" }) do
		local v = workspace:FindFirstChild("Vechiles") and workspace.Vechiles:FindFirstChild(n)
		if v then burn(v); wrecks += 1 end
	end
	report.wrecks = wrecks

	-- blood around the squad drop point (grim welcome, off the drop slots)
	local sp = workspace:FindFirstChild("SurvivalSpawn")
	if sp then
		for _ = 1, 5 do
			local a, r = rng:NextNumber(0, 6.28), rng:NextNumber(14, 26)
			local g = groundAt(sp.Position.X + math.cos(a) * r, sp.Position.Z + math.sin(a) * r)
			if g then blood(g) end
		end
	end

	-- scatter
	local placed = { blood = 0, litter = 0, rubble = 0, tyres = 0, barrels = 0 }
	for _ = 1, 14000 do
		local x, z = rng:NextNumber(M.AREA.x0, M.AREA.x1), rng:NextNumber(M.AREA.z0, M.AREA.z1)
		if not inLobby(x, z) and not nearSpawn(x, z, 14) then
			local g = groundAt(x, z)
			if g then
				local roll = rng:NextNumber()
				if roll < 0.3 and placed.blood < M.COUNTS.blood then
					blood(g); placed.blood += 1
				elseif roll < 0.5 and placed.litter < M.COUNTS.litter then
					litter(g); placed.litter += 1
				elseif roll < 0.75 and placed.rubble < M.COUNTS.rubble and clearAt(g, Vector3.new(5, 3, 5)) then
					rubble(g); placed.rubble += 1
				elseif roll < 0.88 and placed.tyres < M.COUNTS.tyres and clearAt(g, Vector3.new(3, 3, 3)) then
					tyre(g); placed.tyres += 1
				elseif roll >= 0.88 and placed.barrels < M.COUNTS.barrels and clearAt(g, Vector3.new(3, 4, 3)) then
					barrelKit(g); placed.barrels += 1
				end
			end
		end
	end
	for k, v in pairs(placed) do report[k] = v end

	-- outer boundary
	local b = Instance.new("Folder"); b.Name = "OuterBoundary"; b.Parent = folder
	local X0, X1, Z0, Z1, H = M.MAP.x0, M.MAP.x1, M.MAP.z0, M.MAP.z1, 300
	local function wall(n, cf, size) part({ Name = n, CFrame = cf, Size = size, Transparency = 1, CanCollide = true, CanQuery = false }, b) end
	wall("West",  CFrame.new(X0, 50, (Z0 + Z1) / 2), Vector3.new(2, H, Z1 - Z0))
	wall("East",  CFrame.new(X1, 50, (Z0 + Z1) / 2), Vector3.new(2, H, Z1 - Z0))
	wall("South", CFrame.new((X0 + X1) / 2, 50, Z0), Vector3.new(X1 - X0, H, 2))
	wall("North", CFrame.new((X0 + X1) / 2, 50, Z1), Vector3.new(X1 - X0, H, 2))

	local n = 0
	for _ in ipairs(folder:GetDescendants()) do n += 1 end
	report.instances = n
	return report
end

return M
