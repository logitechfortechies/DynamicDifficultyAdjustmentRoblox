-- IntroSetBuilder (edit-time tool, Dec 14 2026)
--
-- Builds everything the lobby's cinematic intro (ReplicatedStorage.HorrorGame.Modules.IntroCinematic)
-- clones on the client, into ReplicatedStorage.HorrorGame.Intro:
--   Set     : a ward street sealed by a JGSDF T-wall line, from our own Blender kits only
--             (WardKit buildings / poles / army props, OwnKit T-walls, HMV, hesco, barrels) plus the
--             road surface. Anchored, no collision, no queries. Pivot = the stage origin (ORIGIN):
--             the wall runs along X at local z = 0, the horde side is +Z, the army side -Z.
--   Cast    : the anomaly templates the horde is cloned from (scripts stripped).
--   Gunship : Raijin 1-1 = TLN_KestrelG (M134 door guns) + TLN_ESSS (stub wings, 8 Hellfires),
--             cabin doors open, Muzzle attachments on both door guns.
-- The stage sits far outside the Sanctuary (ORIGIN), so nothing of the lobby is in shot.
--
--   require(game.ServerStorage.IntroSetBuilder:Clone()).build()      -- everything
--   require(game.ServerStorage.IntroSetBuilder:Clone()).preview()    -- a copy of the set in Workspace
--   require(game.ServerStorage.IntroSetBuilder:Clone()).unpreview()

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local B = {}
B.ORIGIN = Vector3.new(0, 0, -1100)

local M = Enum.Material
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

local function holder()
	local hg = ReplicatedStorage:WaitForChild("HorrorGame")
	local f = hg:FindFirstChild("Intro")
	if not f then
		f = Instance.new("Folder")
		f.Name = "Intro"
		f.Parent = hg
	end
	return f
end

-- every part of the stage: visual only
local function quiet(root)
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
end

-- strip gameplay bits from a kit piece (colliders, anchors, prompts, scripts)
local function strip(m)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("ProximityPrompt") then
			d:Destroy()
		end
	end
	for _, n in ipairs({ "Collision", "Anchors" }) do
		local f = m:FindFirstChild(n)
		if f then f:Destroy() end
	end
	for _, c in ipairs(m:GetChildren()) do
		if c:IsA("BasePart") and (c.Name == "Collider" or c.Name == "Col") then c:Destroy() end
	end
	quiet(m)
	return m
end

local function part(parent, props)
	local p = Instance.new(props.Shape and "Part" or (props.Wedge and "WedgePart" or "Part"))
	props.Wedge = nil
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do p[k] = v end
	p.Parent = parent
	return p
end

------------------------------------------------------------------------------- the set
-- buildings down both sides: { piece, gap after, tint }
local LEFT = {
	{ "WK_Walkup_B", 3 }, { "WK_ShopLow", 2 }, { "WK_ShopTall", 3 }, { "WK_Walkup_A", 2 }, { "WK_House", 4 },
	{ "WK_ShopLow", 2 }, { "WK_Walkup_B", 3 }, { "WK_ShopTall", 2 }, { "WK_Walkup_A", 2 }, { "WK_ShopLow", 2 },
}
local RIGHT = {
	{ "WK_ShopTall", 2 }, { "WK_Walkup_A", 3 }, { "WK_ShopLow", 2 }, { "WK_Walkup_B", 2 }, { "WK_House", 3 },
	{ "WK_Walkup_A", 2 }, { "WK_ShopTall", 3 }, { "WK_ShopLow", 2 }, { "WK_Walkup_B", 2 }, { "WK_Walkup_A", 2 },
}
local TINTS = {
	WK_Walkup_A = { { Brick = rgb(124, 66, 50) }, { Brick = rgb(96, 58, 50) }, { Brick = rgb(150, 100, 72) } },
	WK_Walkup_B = { { Tile = rgb(205, 200, 188) }, { Tile = rgb(148, 152, 158) }, { Tile = rgb(176, 166, 146) } },
}
B.STREET_HALF = 32 -- building fronts sit on x = +-32

function B.buildSet()
	local WK = require(ServerStorage.WardKit)
	local OKT = ServerStorage:WaitForChild("OwnKitTemplates")
	local O = B.ORIGIN
	local function L(x, y, z) return O + Vector3.new(x, y, z) end
	local function at(x, y, z, yawDeg) return CFrame.new(L(x, y, z)) * CFrame.Angles(0, math.rad(yawDeg or 0), 0) end

	local set = Instance.new("Model")
	set.Name = "Set"
	local ground = Instance.new("Folder")
	ground.Name = "Ground"
	ground.Parent = set
	local bld = Instance.new("Folder")
	bld.Name = "Buildings"
	bld.Parent = set
	local wall = Instance.new("Folder")
	wall.Name = "Wall"
	wall.Parent = set
	local props = Instance.new("Folder")
	props.Name = "Props"
	props.Parent = set
	local lights = Instance.new("Folder")
	lights.Name = "Lights"
	lights.Parent = set

	-- ground: road, kerbs, pavements, the lots under the buildings, centre-line paint
	part(ground, { Name = "Road", Size = Vector3.new(46, 1, 420), CFrame = at(0, -0.5, 50), Material = M.Asphalt, Color = rgb(44, 44, 46) })
	for _, s in ipairs({ -1, 1 }) do
		part(ground, { Name = "Kerb", Size = Vector3.new(0.8, 1.4, 420), CFrame = at(s * 23.4, -0.3, 50), Material = M.Concrete, Color = rgb(128, 126, 120) })
		part(ground, { Name = "Pavement", Size = Vector3.new(8.4, 1.3, 420), CFrame = at(s * 28, -0.35, 50), Material = M.Concrete, Color = rgb(92, 90, 86) })
		part(ground, { Name = "Lot", Size = Vector3.new(80, 1, 420), CFrame = at(s * 72, -0.45, 50), Material = M.Concrete, Color = rgb(62, 60, 58) })
	end
	for z = -140, 250, 14 do
		if math.abs(z) > 8 then
			part(ground, { Name = "Paint", Size = Vector3.new(0.45, 0.06, 6), CFrame = at(0, 0.03, z), Material = M.SmoothPlastic, Color = rgb(186, 182, 168) })
		end
	end
	-- stop line and 止まれ-style hatching in front of the wall on the army side
	part(ground, { Name = "Paint", Size = Vector3.new(22, 0.06, 0.8), CFrame = at(-11, 0.03, -14), Material = M.SmoothPlastic, Color = rgb(186, 182, 168) })

	-- buildings, fronts on the street
	local function side(list, s, zStart)
		local z = zStart
		local yaw = s < 0 and -90 or 90
		for i, e in ipairs(list) do
			local name, gap = e[1], e[2]
			local f = WK.FOOT[name]
			local cx = s * (B.STREET_HALF + f.D / 2 + f.front)
			local zc
			if s < 0 then
				zc = z - f.x0
				z = zc + f.x1 + gap
			else
				zc = z + f.x0
				z = zc - f.x1 - gap
			end
			local tints = TINTS[name]
			local m = WK.place(name, at(cx, 0, zc, yaw), bld, { tint = tints and tints[(i % #tints) + 1] or nil, name = name .. "_" .. (s < 0 and "L" or "R") .. i })
			strip(m)
		end
	end
	side(LEFT, -1, -140)
	side(RIGHT, 1, 270)

	-- the wall: JGSDF T-walls across the whole street, stencil side (-Z) facing the army
	local tw = OKT:FindFirstChild("LK_TWall")
	for i = -6, 6 do
		local m = strip(tw:Clone())
		m.Name = "TWall"
		m:PivotTo(at(i * 6, 0, 0))
		m.Parent = wall
	end
	-- hesco either side, where the T-walls meet the buildings
	local hesco = OKT:FindFirstChild("LK_Hesco")
	for _, p in ipairs({ { -36, -3.5 }, { 36, -3.5 }, { -36, -8.7 }, { 36, -8.7 } }) do
		local m = strip(hesco:Clone())
		m:PivotTo(at(p[1], 0, p[2]))
		m.Parent = wall
	end

	-- the army side: HMV, sandbags, barriers, generator, burn barrels
	local function own(name, x, y, z, yaw, parent)
		local t = OKT:FindFirstChild(name)
		if not t then return nil end
		local m = strip(t:Clone())
		m:PivotTo(at(x, y, z, yaw))
		m.Parent = parent or props
		return m
	end
	local function wk(name, x, y, z, yaw, parent)
		local ok, m = pcall(WK.place, name, at(x, y, z, yaw), parent or props)
		if ok and m then return strip(m) end
		warn("IntroSetBuilder: " .. name .. " failed: " .. tostring(m))
		return nil
	end
	own("LK_HMV", 12, 0, -30, 196)
	own("LK_CamoNet", -15, 0, -30, 8)
	wk("AK_Sandbags", -6, 0, -12, 0)
	wk("AK_Sandbags", 4, 0, -12.5, 6)
	wk("AK_Generator", -19, 0, -16, 90)
	wk("AK_Barrier", -10, 0, -44, 0)
	wk("AK_Barrier", 6, 0, -46, 0)
	wk("AK_Cone", -2, 0, -40, 0)
	wk("AK_Cone", 1.5, 0, -38, 30)
	local barrels = {}
	for _, p in ipairs({ { -20, -8 }, { 19, -14 }, { -4, -24 } }) do
		local m = own("LK_Barrel", p[1], 0, p[2], math.random(0, 359))
		if m then table.insert(barrels, m) end
	end

	-- the horde side: what the town left in the street
	wk("AK_KeiTruck", 15, 0, 58, 204)
	wk("AK_TrashBags", -20, 0, 34, 0)
	wk("AK_TrashBags", 21, 0, 96, 90)
	own("LK_Barrel", -14, 0, 74, 0)
	wk("AK_Cone", 6, 0, 40, 70)
	wk("AK_Barrier", -6, 0, 120, 25)

	-- poles: floodlights on the army side, dead street lights on the horde side
	local poles = {}
	for _, p in ipairs({ { -26, -6, 90 }, { 26, -6, -90 }, { -26.5, 70, 90 }, { 26.5, 150, -90 }, { -26.5, 210, 90 } }) do
		local m = wk("WK_Pole", p[1], 0, p[2], p[3], props)
		if m then table.insert(poles, m) end
	end

	-- floodlight heads, aimed over the wall at the pile
	local target = L(0, 4, 12)
	local function flood(name, pos, aimAt, bright, range, angle, col)
		local head = part(lights, { Name = name, Size = Vector3.new(2.2, 1.4, 0.5), CFrame = CFrame.lookAt(pos, aimAt), Material = M.Neon,
			Color = col or rgb(255, 222, 176), CastShadow = false })
		local housing = part(lights, { Name = name .. "Housing", Size = Vector3.new(2.6, 1.8, 1.2), CFrame = CFrame.lookAt(pos, aimAt) * CFrame.new(0, 0, 0.7),
			Material = M.Metal, Color = rgb(40, 42, 44) })
		local s = Instance.new("SpotLight")
		s.Name = "Light"
		s.Face = Enum.NormalId.Front
		s.Brightness = bright or 6
		s.Range = range or 90
		s.Angle = angle or 55
		s.Color = col or rgb(255, 214, 160)
		s.Shadows = true
		s.Parent = head
		return head, housing
	end
	flood("FloodL1", L(-24.5, 31, -6), target + Vector3.new(-4, 0, 0), 1.6, 80, 60)
	flood("FloodL2", L(-22.5, 31, -6), L(-2, 0, 36), 1.0, 110, 45)
	flood("FloodR1", L(24.5, 31, -6), target + Vector3.new(4, 0, 0), 1.6, 80, 60)
	flood("FloodR2", L(22.5, 31, -6), L(2, 0, 30), 1.0, 110, 45)
	-- a work light on the army side so the HMV and sandbags read from the low shot
	local work = part(lights, { Name = "WorkLight", Size = Vector3.new(0.6, 0.6, 0.6), CFrame = CFrame.new(L(-8, 9, -22)), Transparency = 1 })
	local pl = Instance.new("PointLight")
	pl.Color = rgb(255, 190, 130)
	pl.Range = 34
	pl.Brightness = 0.8
	pl.Parent = work
	-- a dying street light far down the horde side (the client flickers lights tagged Flicker)
	local sl = part(lights, { Name = "StreetLamp", Size = Vector3.new(1.4, 0.4, 0.8), CFrame = CFrame.new(L(-21, 30, 150)), Material = M.Neon, Color = rgb(210, 230, 255) })
	local sll = Instance.new("SpotLight")
	sll.Face = Enum.NormalId.Bottom
	sll.Brightness = 3
	sll.Range = 46
	sll.Angle = 80
	sll.Color = rgb(200, 220, 255)
	sll.Parent = sl
	sl:SetAttribute("Flicker", true)

	-- fires: burn barrels on the army side, the kei truck burning in the street
	local function fire(name, pos, scale)
		local a = part(lights, { Name = name, Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(pos), Transparency = 1 })
		local e = Instance.new("ParticleEmitter")
		e.Name = "Flame"
		e.Texture = "rbxasset://textures/particles/fire_main.dds"
		e.Color = ColorSequence.new(rgb(255, 214, 140), rgb(255, 90, 30))
		e.LightEmission = 1
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4 * scale), NumberSequenceKeypoint.new(1, 0.2 * scale) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(0.5, 1.0)
		e.Rate = 30 * scale
		e.Speed = NumberRange.new(2, 5)
		e.SpreadAngle = Vector2.new(12, 12)
		e.Acceleration = Vector3.new(0, 6, 0)
		e.Parent = a
		local sm = Instance.new("ParticleEmitter")
		sm.Name = "Smoke"
		sm.Texture = "rbxasset://textures/particles/smoke_main.dds"
		sm.Color = ColorSequence.new(rgb(40, 36, 34), rgb(20, 20, 20))
		sm.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2 * scale), NumberSequenceKeypoint.new(1, 8 * scale) })
		sm.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
		sm.Lifetime = NumberRange.new(3, 5)
		sm.Rate = 4 * scale
		sm.Speed = NumberRange.new(3, 6)
		sm.Acceleration = Vector3.new(1.5, 3, 0)
		sm.Parent = a
		local l = Instance.new("PointLight")
		l.Name = "Glow"
		l.Color = rgb(255, 140, 60)
		l.Range = 13 * scale
		l.Brightness = 1.1
		l.Shadows = false
		l.Parent = a
		a:SetAttribute("Flicker", true)
		return a
	end
	for i, m in ipairs(barrels) do fire("BarrelFire" .. i, m:GetPivot().Position + Vector3.new(0, 3.4, 0), 0.8) end
	fire("TruckFire", L(15, 4, 58), 1.6)

	-- the pile's core: a dark mound under the bodies so the stack never shows daylight through it.
	-- The client sizes it as the pile grows (attributes: Run = depth of the pile at the base).
	local core = part(set, { Wedge = true, Name = "PileCore", Size = Vector3.new(26, 6, 15), Material = M.Slate, Color = rgb(22, 19, 18),
		CFrame = CFrame.new(L(0, 3, 0.6 + 7.5)) * CFrame.Angles(0, math.rad(180), 0) })
	core:SetAttribute("Run", 15)
	core:SetAttribute("Width", 26)

	-- markers the client reads
	local marks = Instance.new("Folder")
	marks.Name = "Marks"
	marks.Parent = set
	local function mark(name, pos)
		local p = part(marks, { Name = name, Size = Vector3.new(0.5, 0.5, 0.5), CFrame = CFrame.new(pos), Transparency = 1 })
		return p
	end
	mark("WallFace", L(0, 0, 0.6))
	mark("WallTop", L(0, 13.3, 0))

	local root = part(set, { Name = "Root", Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(O), Transparency = 1 })
	set.PrimaryPart = root
	set:SetAttribute("Origin", O)
	quiet(set)
	return set
end

------------------------------------------------------------------------------- the cast
-- Neon's UGC catalog anomalies only (Dec 14 2026: the old generic Anom_* are gone from the lobby)
B.CAST = {
	{ "RangeAnomalies", { "Anom_Runner", "Anom_Soldier", "Anom_Worker", "Anom_Doctor", "Anom_Maid", "Anom_Elder", "Anom_Gaki", "Anom_Brute" } },
}
function B.buildCast()
	local f = Instance.new("Folder")
	f.Name = "Cast"
	for _, src in ipairs(B.CAST) do
		local from = src[1] == "RangeAnomalies" and ServerStorage.RangeAnomalies or ReplicatedStorage.ZombieWaveSystemV1.Zombies
		for _, n in ipairs(src[2]) do
			local t = from:FindFirstChild(n)
			if t then
				local c = t:Clone()
				for _, d in ipairs(c:GetDescendants()) do
					if d:IsA("LuaSourceContainer") or d:IsA("ProximityPrompt") or d:IsA("BillboardGui") then d:Destroy() end
				end
				for _, d in ipairs(c:GetDescendants()) do
					if d:IsA("BasePart") then
						d.CanCollide = false
						d.CanQuery = false
						d.CanTouch = false
					end
				end
				local hum = c:FindFirstChildOfClass("Humanoid")
				if hum then
					hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
					hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
					if not hum:FindFirstChildOfClass("Animator") then Instance.new("Animator").Parent = hum end
				end
				c:SetAttribute("Heavy", n == "Anom_Brute")
				c.Parent = f
			else
				warn("IntroSetBuilder: no template " .. n)
			end
		end
	end
	return f
end

------------------------------------------------------------------------------- the survivor
-- The Noobian in the cold open is one of our JGSDF soldiers: the same R6 catalog kit the Sanctuary's
-- allies wear (ServerStorage.AllyTemplates.Catalog_Soldier), so our own R6 clips drive it.
function B.buildSurvivor()
	local t = ServerStorage:WaitForChild("AllyTemplates"):FindFirstChild("Catalog_Soldier")
	assert(t, "no AllyTemplates.Catalog_Soldier")
	local c = t:Clone()
	for _, d in ipairs(c:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("ProximityPrompt") or d:IsA("BillboardGui") then d:Destroy() end
	end
	for _, d in ipairs(c:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	local hum = c:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		if not hum:FindFirstChildOfClass("Animator") then Instance.new("Animator").Parent = hum end
	end
	return c
end

------------------------------------------------------------------------------- the gunship
-- door-gun muzzles in the Kestrel frame (VehicleKit SPECS.TLN_KestrelG.partAnchors)
local MUZZLE = { DoorGunL = Vector3.new(-4.0, 7.12, -21.2), DoorGunR = Vector3.new(4.0, 7.12, -21.2) }
function B.buildGunship()
	local V = ReplicatedStorage.HorrorGame:WaitForChild("Vehicles")
	local k = V:FindFirstChild("TLN_KestrelG")
	local e = V:FindFirstChild("TLN_ESSS")
	assert(k and e, "build TLN_KestrelG and TLN_ESSS first (VehicleKit)")
	local m = k:Clone()
	m.Name = "Gunship"
	for _, c in ipairs(e:GetChildren()) do
		if c:IsA("Model") then
			local cc = c:Clone()
			if cc.Name == "Body" then cc.Name = "Wings" end
			cc.Parent = m
		end
	end
	for gn, pos in pairs(MUZZLE) do
		local g = m:FindFirstChild(gn)
		if g and g.PrimaryPart then
			local at = Instance.new("Attachment")
			at.Name = "Muzzle"
			at.Parent = g.PrimaryPart
			at.WorldCFrame = CFrame.new(pos)
		end
	end
	for _, dn in ipairs({ "DoorL", "DoorR" }) do
		local d = m:FindFirstChild(dn)
		local tr = d and d:GetAttribute("Travel")
		if tr then d:PivotTo(d:GetPivot() + tr) end
	end
	local anchors = m:FindFirstChild("Anchors")
	if anchors then anchors:Destroy() end
	quiet(m)
	m:SetAttribute("Callsign", "Raijin 1-1")
	return m
end

------------------------------------------------------------------------------- all
function B.build()
	local f = holder()
	local out = {}
	for name, fn in pairs({ Set = B.buildSet, Cast = B.buildCast, Gunship = B.buildGunship, Survivor = B.buildSurvivor }) do
		local ok, res = pcall(fn)
		if ok then
			local old = f:FindFirstChild(name)
			if old then old:Destroy() end
			res.Name = name
			res.Parent = f
			local n = 0
			for _, d in ipairs(res:GetDescendants()) do if d:IsA("BasePart") then n += 1 end end
			table.insert(out, ("%s: %d parts"):format(name, n))
		else
			table.insert(out, name .. " FAILED: " .. tostring(res))
		end
	end
	return table.concat(out, "\n")
end

function B.preview()
	B.unpreview()
	local f = holder()
	local pv = Instance.new("Folder")
	pv.Name = "_IntroPreview"
	for _, n in ipairs({ "Set" }) do
		local s = f:FindFirstChild(n)
		if s then s:Clone().Parent = pv end
	end
	pv.Parent = workspace
	return pv
end

function B.unpreview()
	local old = workspace:FindFirstChild("_IntroPreview")
	if old then old:Destroy() end
end

return B
