--!nocheck
-- HighwayPOIBuilder (ServerStorage/HighwayPOIBuilder)
-- The places you can stop at on Tokoyo Death Highway. Rewritten Dec 22 2026: every stop is now a real building from
-- ServerStorage.HighwayTemplates (made in Blender, see HighwayKit), 50 to 110 studs wide, that you can walk into,
-- loot and fight inside. Loot, zombies, people, lamps and sign text go where the building's anchors say.
--   M.lot(poiType)      -> how much room the stop takes: { depth, half } (studs from the road edge, half length along the road)
--   M.buildPOI(...)     -> model, spawn anchors (same call as before)

local ServerStorage     = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HG  = ReplicatedStorage:WaitForChild("HorrorGame")
local Cfg = require(HG:WaitForChild("Modules"):WaitForChild("HighwayConfig"))

local M = {}
local rgb = Color3.fromRGB
local MAT = Enum.Material

local TPL_FOLDERS = { "HighwayTemplates", "WardKitTemplates", "SanctuaryTemplates", "OwnKitTemplates", "WardFillKit", "LootTemplates", "ItemTemplates" }
local LOT_TEX = "rbxassetid://132964966555693"

function M.findTemplate(name)
	for _, fn in ipairs(TPL_FOLDERS) do
		local f = ServerStorage:FindFirstChild(fn)
		local found = f and f:FindFirstChild(name)
		if found then return found end
	end
	return nil
end

function M.makePart(parent, name, size, cf, mat, col, collide, trans, mv)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Material = mat or MAT.Concrete
	p.Color = col or rgb(112, 110, 104)
	p.CanCollide = collide ~= false
	p.Transparency = trans or 0
	p.CastShadow = (size.Y > 1.2 and (trans or 0) < 0.5)
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if mv then pcall(function() p.MaterialVariant = mv end) end
	p.Parent = parent
	return p
end

-- see-through layer on top of a part (lane paint, cracks, dirt)
function M.topTexture(part, id, u, v, offU, offV)
	local t = Instance.new("Texture")
	t.Face = Enum.NormalId.Top
	t.Texture = id
	t.StudsPerTileU, t.StudsPerTileV = u, v
	t.OffsetStudsU, t.OffsetStudsV = offU or 0, offV or 0
	t.Parent = part
	return t
end

-- Puts a template on the ground. Highway pieces have their origin on the ground; for every other model the lowest
-- point is found from its bounding box, so nothing floats or sinks.
function M.groundPlace(name, x, floorY, z, yawRad, parent, scaleMul, extraY)
	local tpl = M.findTemplate(name)
	if not tpl then return nil end
	local clone = tpl:Clone()
	if scaleMul and math.abs(scaleMul - 1) > 0.01 then
		pcall(function() clone:ScaleTo(clone:GetScale() * scaleMul) end)
	end
	clone:PivotTo(CFrame.new(x, floorY + (extraY or 0), z) * CFrame.Angles(0, yawRad or 0, 0))
	if tpl:GetAttribute("HighwayKit") then
		clone.Parent = parent
		return clone
	end
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			if d.Material == MAT.Neon then d.Material = MAT.SmoothPlastic end
		end
	end
	local ok, bbCF, bbSz = pcall(function() return clone:GetBoundingBox() end)
	if ok and bbCF and bbSz then
		clone:PivotTo(clone:GetPivot() + Vector3.new(0, floorY + (extraY or 0) - (bbCF.Position.Y - bbSz.Y * 0.5), 0))
	end
	clone.Parent = parent
	return clone
end

function M.groundPlaceCF(name, baseCF, localOff, localYawRad, floorY, parent, scaleMul, extraY)
	local w = baseCF * CFrame.new(localOff) * CFrame.Angles(0, localYawRad or 0, 0)
	local _, wy = w:ToEulerAnglesYXZ()
	return M.groundPlace(name, w.Position.X, floorY, w.Position.Z, wy, parent, scaleMul, extraY)
end

-- repaints a placed highway piece: { group = colour }
function M.tint(model, map)
	local vis = model and model:FindFirstChild("Visual")
	if not vis then return end
	for _, p in ipairs(vis:GetChildren()) do
		if map[p.Name] then p.Color = map[p.Name] end
	end
end

local CAR_PAINT = { rgb(176, 176, 170), rgb(150, 154, 158), rgb(62, 66, 72), rgb(92, 34, 30), rgb(44, 62, 86), rgb(70, 84, 66), rgb(156, 136, 96), rgb(188, 184, 172) }
local CARS = { "HK_Sedan", "HK_Sedan", "HK_Hatch", "HK_Hatch", "HK_Van" }
function M.placeCar(rng, x, G, z, yaw, parent, name)
	local m = M.groundPlace(name or CARS[rng:NextInteger(1, #CARS)], x, G, z, yaw, parent)
	M.tint(m, { CarPaint = CAR_PAINT[rng:NextInteger(1, #CAR_PAINT)] })
	return m
end

-- words painted on a board: big line in Japanese and English, a small line under it. Lit by the world, never by itself.
function M.sign(root, at, bg, ink, top, sub)
	local size = at:GetAttribute("Size")
	local p = Instance.new("Part")
	p.Name = "SignText"
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Size = Vector3.new(size.X, size.Y, 0.05)
	p.CFrame = root.CFrame * at.CFrame
	p.Material = MAT.SmoothPlastic
	p.Color = bg
	p.Parent = root.Parent
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = math.clamp(700 / size.X, 16, 60)
	g.LightInfluence = 1
	g.MaxDistance = 420
	g.Parent = p
	local function line(text, y, h, font, col)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Position, l.Size = UDim2.fromScale(0.03, y), UDim2.fromScale(0.94, h)
		l.Font = font
		l.TextScaled = true
		l.TextColor3 = col
		l.Text = text
		l.Parent = g
	end
	line(top, sub and 0.03 or -0.04, sub and 0.64 or 1.08, Enum.Font.Oswald, ink)
	if sub then line(sub, 0.66, 0.27, Enum.Font.Oswald, ink:Lerp(bg, 0.25)) end
	return p
end

local function lampAt(at, col, range, bright)
	local pl = Instance.new("PointLight")
	pl.Color = col
	pl.Range = range
	pl.Brightness = bright
	pl.Shadows = false
	pl.Parent = at
end

---------------------------------------------------------------------------
-- The people
---------------------------------------------------------------------------
local PEOPLE = {
	trader = { kit = "Worker", unit = "行商人 · TRADER", callsign = "Haruka", template = "NPC_Haruka_R15", roam = 4, service = "trader", act = "Buy and sell", obj = "Haruka",
		lines = "Come in. Ammo, bandages, a flare for the helicopter.|Found something old in a shrine? I pay well for it." },
	cook = { kit = "Cook", callsign = "Goro", template = "R15_Cook", roam = 4, service = "cook", act = "Eat hot ramen (full health)", obj = "Goro",
		lines = "Sit down and eat. It fixes everything.|Eat before it gets dark. You don't want to be out there hungry." },
	guard = { kit = "Soldier", callsign = "Pvt. Nakamura", template = "R15_Soldier_2", roam = 14, range = 95,
		lines = "It's quiet here for now. Ask me to follow you if you need another gun." },
	mechanic = { kit = "Mechanic", unit = "整備士 · MECHANIC", callsign = "Kenta", template = "R15_Mechanic", roam = 8, service = "mechanic", act = "Fix and upgrade the truck", obj = "Kenta",
		lines = "Drive the truck into the garage, I'll look at it.|Take the fuel cans by the pumps. Nobody else is going to." },
	clerk = { kit = "Worker", unit = "店員 · SHOP CLERK", callsign = "Yuki", template = "R15_Worker_1", roam = 6,
		lines = "I locked myself in the back for two days. Take what you want.|There's a safe in the back room. I never had the key." },
	hunter = { kit = "Hunter", callsign = "Genzo", template = "R15_Hunter", roam = 14, range = 85,
		lines = "I cleared the rooms downstairs. Upstairs, I'm not so sure.|Want another gun with you? Ask me to follow." },
	doctor = { kit = "Doctor", callsign = "Dr. Mori", template = "R15_Doctor_2", roam = 8,
		lines = "Come here, let me see that. I can patch you up.|Take the first aid kits in the back. Don't drive hurt." },
	paramedic = { kit = "Paramedic", callsign = "Saki", template = "R15_Paramedic", roam = 12,
		lines = "Stay close to me if one of you goes down." },
	officer = { kit = "Officer", callsign = "Lt. Hayashi", template = "R15_Officer", roam = 8, range = 110, service = "gunship", act = "Call the gunship (¥1,200)", obj = "Army radio",
		lines = "We hold this road as long as we can. Take ammo for your roof gun.|I can call the gunship for you. It isn't free." },
	soldier = { kit = "Soldier", callsign = "Cpl. Tanaka", template = "R15_Soldier_1", roam = 14, range = 115 },
	soldier2 = { kit = "Soldier", callsign = "Pvt. Endo", template = "R15_Soldier_3", roam = 14, range = 115 },
	marksman = { kit = "Marksman", callsign = "Sgt. Kuroda", template = "R15_Marksman", roam = 0, range = 145 },
	keeper = { kit = "Keeper", callsign = "Shrine Keeper", template = "Keeper_R15", roam = 6, service = "trader", act = "Buy and sell", obj = "Shrine Keeper",
		lines = "You may rest here, traveller. I buy old shrine things.|The road gets darker every ten kilometres." },
	police = { kit = "Police", callsign = "Officer Takahashi", template = "R15_Police_1", roam = 14, range = 95,
		lines = "Need ammo? Take it from the locker inside.|Keep going south. Don't stop on the road at night." },
	riot = { kit = "Riot", callsign = "Sgt. Inoue", template = "R15_Riot", roam = 12, range = 90,
		lines = "Park behind our wall if they are chasing you." },
}

local function spawnNpc(chunkTag, cf, who)
	local spec = PEOPLE[who]
	if not spec then return end
	local posts = workspace:FindFirstChild("AllyPosts") or Instance.new("Folder")
	posts.Name = "AllyPosts"
	posts.Parent = workspace
	local _, wy = cf:ToEulerAnglesYXZ()
	local pt = Instance.new("Part")
	pt.Name = "HW_" .. spec.callsign:gsub("%s+", "_")
	pt.Anchored = true
	pt.CanCollide, pt.CanQuery = false, false
	pt.Transparency = 1
	pt.Size = Vector3.new(2, 1, 2)
	pt.CFrame = CFrame.new(cf.Position + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, wy, 0)
	pt:SetAttribute("HighwayPost", true)
	pt:SetAttribute("HighwayChunkTag", chunkTag)
	pt:SetAttribute("Kit", spec.kit)
	pt:SetAttribute("Callsign", spec.callsign)
	pt:SetAttribute("R15Template", spec.template)
	pt:SetAttribute("Unit", spec.unit)
	pt:SetAttribute("Lines", spec.lines)
	pt:SetAttribute("Range", spec.range)
	pt:SetAttribute("RoamRadius", spec.roam)
	pt.Parent = posts
	return pt
end

local function serviceAt(parent, pos, spec)
	local p = Instance.new("Part")
	p.Name = "HighwayService_" .. spec.service
	p.Anchored = true
	p.CanCollide = false
	p.Transparency = 1
	p.Size = Vector3.new(2.4, 3, 2.4)
	p.CFrame = CFrame.new(pos + Vector3.new(0, 2.8, 0))
	p:SetAttribute("HighwayService", spec.service)
	p.Parent = parent
	local pr = Instance.new("ProximityPrompt")
	pr.Name = "HighwayServicePrompt"
	pr.ActionText = spec.act
	pr.ObjectText = spec.obj
	pr.HoldDuration = 0.35
	pr.MaxActivationDistance = 12
	pr.RequiresLineOfSight = false
	pr.Parent = p
	return p, pr
end

---------------------------------------------------------------------------
-- The stops. front = studs from the building's origin to its front edge, back = to its back edge, park = parking in front.
-- props: { template, x, z (building space, front = -Z), yaw in degrees }; cars: parking spots; cargo: things to carry
---------------------------------------------------------------------------
local WHITE, INK = rgb(226, 222, 208), rgb(38, 36, 34)
local STOPS = {
	Konbini = {
		tpl = "HK_Konbini", front = 25, back = 23, park = 46, half = 62, npc = 0.45, alive = { 2, 3 },
		tint = { Accent = rgb(176, 104, 36), Accent2 = rgb(34, 74, 92) },
		sign = { WHITE, rgb(34, 74, 92), "ほしマート  HOSHI MART", "OPEN 24 HOURS" },
		props = { { "LK_VendingMachine", 25, -27, 0 }, { "LK_VendingMachine", 29, -27, 0 }, { "AK_TrashBags", -30, -27, 20 }, { "AK_TrashBags", 36, 8, 80 }, { "WK_ParkBench", -20, -27, 0 } },
		cars = { { -26, -44 }, { -12, -44 }, { 16, -44 } }, cargo = { { "GasCan", 34, -30 }, { "RepairKit", -35, -20, 0.6 } }, outside = { { 2, -40 }, { -34, -34 } },
	},
	GasStation = {
		tpl = "HK_GasStation", front = 38, back = 34, park = 26, half = 70, npc = 0.65, alive = { 2, 3 },
		sign = { WHITE, rgb(150, 40, 34), "キタ石油  KITA OIL" }, sign2 = { rgb(150, 40, 34), WHITE, "キタ石油  KITA OIL" },
		price = { WHITE, INK, "REGULAR 168", "DIESEL 148" },
		props = { { "LK_Barrel", -38, -6, 0 }, { "LK_Barrel", -40, -3, 40 }, { "AK_Generator", -40, 14, 90 }, { "LK_VendingMachine", 37, -6, 0 } },
		cars = { { 0, -24 }, { -45, -30 }, { 47, -14 } }, cargo = { { "GasCan", 13, -26 }, { "GasCan", -13, -17 }, { "RepairKit", -28, 24 }, { "SpiritFuelCan", 34, 12, 0.5 }, { "ArmorPlate", -32, 12, 0.5 } },
		outside = { { 0, -46 }, { 44, -34 } },
	},
	Koban = {
		tpl = "HK_Checkpoint", front = 24, back = 23, park = 42, half = 62, npc = 1, alive = { 1, 2 },
		tint = { Accent = rgb(34, 48, 78), Olive = rgb(52, 60, 76), Accent2 = rgb(34, 48, 78) },
		who = { officer = false, soldier = "police", soldier2 = "riot" },
		sign = { rgb(30, 42, 70), WHITE, "警察  POLICE" },
		props = { { "AK_Cone", -30, -44, 0 }, { "AK_Cone", -22, -46, 0 }, { "AK_Cone", 30, -45, 0 }, { "AK_Barrier", 0, -44, 0 }, { "AK_Barrier", 7, -44, 4 } },
		cars = { { -40, -34, 24 }, { 38, -36, -30 } }, cargo = { { "TurretAmmoBox", -9, -25 }, { "ArmorPlate", 22, -26, 0.6 } }, outside = { { 10, -52 }, { -14, -52 } },
	},
	MilitaryPost = {
		tpl = "HK_Checkpoint", front = 24, back = 23, park = 42, half = 64, npc = 1, alive = { 1, 2 },
		sign = { rgb(66, 74, 52), WHITE, "検問所  ARMY CHECKPOINT" },
		props = { { "LK_Hesco", -44, -40, 0 }, { "LK_Hesco", -39, -40, 0 }, { "LK_Hesco", 44, -40, 0 }, { "LK_Hesco", 39, -40, 0 }, { "LK_CamoNet", 46, 6, 90 }, { "AK_Generator", 38, 14, 90 }, { "LK_Crate", 46, 10, 20 }, { "HK_Jersey", -14, -47, 6 }, { "HK_Jersey", 12, -47, -8 } },
		cars = {}, cargo = { { "TurretAmmoBox", -9, -25 }, { "ArmorPlate", 22, -26 }, { "RepairKit", 26, -25 } }, outside = { { 0, -56 }, { -30, -54 }, { 30, -54 } },
	},
	ServiceArea = {
		tpl = "HK_ServiceArea", front = 28, back = 27, park = 50, half = 80, npc = 1, alive = { 0, 1 },
		sign = { rgb(28, 84, 62), WHITE, "北の駅  KITA REST AREA", "FOOD   SHOP   REST" },
		props = { { "LK_VendingMachine", -30, -30, 0 }, { "LK_VendingMachine", -26, -30, 0 }, { "LK_VendingMachine", -22, -30, 0 }, { "WK_ParkBench", 38, -31, 0 }, { "WK_ParkBench", 12, -31, 0 }, { "HK_Bus", 60, -58, 84 } },
		cars = { { -40, -52 }, { -26, -52 }, { -12, -52 }, { 16, -52 } }, cargo = { { "GasCan", -46, -34 }, { "RepairKit", 46, -33, 0.5 } }, outside = { { 0, -60 }, { -56, -50 } },
	},
	DeadTown = {
		tpl = "HK_Warehouse", front = 33, back = 32, park = 48, half = 82, npc = 0, alive = { 4, 5 },
		sign = { rgb(42, 62, 96), WHITE, "北物流  FREIGHT DEPOT" },
		props = { { "ShippingContainer", 62, 6, 0 }, { "ShippingContainer", 62, -28, 4 }, { "ContainerStack", -72, 4, 0 }, { "LK_Pallet", 20, -38, 10 }, { "LK_Pallet", 25, -40, 30 }, { "LK_Barrel", -20, -36, 0 } },
		trucks = { { "HK_BoxTruck", -34, -58, 176 }, { "HK_BoxTruck", 40, -60, 190 } },
		cars = { { 4, -58 } }, cargo = { { "GasCan", 10, -36 }, { "ShrineRelic", -44, 24 }, { "KegareCore", 44, 24, 0.5 }, { "ArmorPlate", -8, 20, 0.5 } }, outside = { { 0, -46 }, { -52, -50 } },
	},
	Clinic = {
		tpl = "HK_Clinic", front = 38, back = 28, park = 36, half = 70, npc = 0.7, alive = { 3, 4 },
		sign = { WHITE, rgb(28, 84, 62), "診療所  CLINIC", "EMERGENCY" },
		props = { { "AK_Generator", -46, 12, 90 }, { "WK_ParkBench", 26, -31, 0 }, { "WK_ParkBench", -30, -31, 0 }, { "AK_TrashBags", 44, 14, 0 }, { "AK_Cone", -20, -44, 0 } },
		cars = { { -34, -48 }, { 28, -48 } }, van = { 2, -48, 90 }, cargo = { { "SpiritFuelCan", -46, 4, 0.6 }, { "KegareCore", 20, 22, 0.4 } }, outside = { { 14, -56 }, { -44, -40 } },
	},
	Shrine = {
		tpl = "HK_Shrine", front = 36, back = 29, park = 44, half = 66, npc = 0.7, alive = { 2, 3 }, stone = true,
		props = { { "Torii_Red", 0, -70, 0 }, { "Lantern_Kasuga", -14, -60, 0 }, { "Lantern_Kasuga", 14, -60, 0 }, { "Lantern_Kasuga", -14, -48, 0 }, { "Lantern_Kasuga", 14, -48, 0 }, { "Komainu_A", -11, -40, 0 }, { "Komainu_Un", 11, -40, 0 }, { "Stone_Urn", 24, -42, 0 }, { "WK_Sakura", -46, -30, 0 }, { "WK_AutumnMaple", 46, -28, 0 }, { "Cedar_Tall", -52, 18, 0 }, { "Cedar_Tall", 52, 20, 60 } },
		cars = { { 44, -66 } }, cargo = { { "ShrineRelic", 6, 12 }, { "SpiritFuelCan", -8, 11 }, { "KegareCore", -24, 6, 0.6 } }, outside = { { -26, -50 }, { 30, -54 } },
	},
	Motel = {
		tpl = "HK_Motel", front = 28, back = 17, park = 42, half = 78, npc = 0.6, alive = { 3, 5 },
		sign = { rgb(72, 40, 34), rgb(232, 212, 168), "旅の宿  ROAD INN", "ROOMS" },
		props = { { "LK_VendingMachine", 34, -28, 0 }, { "LK_VendingMachine", 30, -28, 0 }, { "WK_ParkBench", 48, -28, 0 }, { "AK_TrashBags", -60, 6, 0 } },
		cars = { { -34, -46 }, { -20, -46 }, { 8, -46 }, { 22, -46 } }, cargo = { { "GasCan", 26, -30 }, { "RepairKit", -48, -28, 0.6 } }, outside = { { -8, -40 }, { 40, -44 } },
	},
}
M.STOPS = STOPS

function M.lot(poiType)
	local s = STOPS[poiType] or STOPS.Motel
	return { depth = s.park + s.front + s.back + 12, half = s.half, centre = s.park + s.front }
end

---------------------------------------------------------------------------
-- callbacks = { placeLoot(tpl, cf, chunkTag), spawnCargo(itemKey, pos), hookService(prompt, svcType, anchor) }
---------------------------------------------------------------------------
function M.buildPOI(chunk, poiType, side, zCenter, biome, rng, callbacks)
	local S = STOPS[poiType] or STOPS.Motel
	local G = Cfg.GROUND_Y
	local edge = Cfg.ROAD_WIDTH * 0.5 + Cfg.SHOULDER_WIDTH
	local lot = M.lot(poiType)
	local yaw = side > 0 and math.rad(90) or math.rad(-90) -- the front (local -Z) looks at the road
	local base = CFrame.new(side * (edge + lot.centre), G, zCenter) * CFrame.Angles(0, yaw, 0)
	local chunkTag = chunk.Name

	local poi = Instance.new("Model")
	poi.Name = "POI_" .. poiType
	poi:SetAttribute("PoiType", poiType)

	-- the lot: worn asphalt (or stone at a shrine), kerb at the back, lanes on and off the road
	local pave, tone, mv = MAT.Asphalt, rgb(64, 66, 70), nil
	if S.stone then pave, tone, mv = MAT.Pavement, rgb(132, 128, 118), "TLN_WardBlock" end
	local apron = M.makePart(poi, "PullOffApron", Vector3.new(lot.depth, 2, lot.half * 2 - 24), CFrame.new(side * (edge + lot.depth * 0.5 - 0.2), G - 1, zCenter), pave, tone, true, 0, mv)
	M.topTexture(apron, LOT_TEX, 48, 48)
	for _, zs in ipairs({ -1, 1 }) do
		local ramp = M.makePart(poi, "SlipLane", Vector3.new(22, 2, 26), CFrame.new(side * (edge + 9), G - 1.02, zCenter + zs * (lot.half - 4)) * CFrame.Angles(0, side * zs * math.rad(24), 0), MAT.Asphalt, rgb(62, 64, 68), true)
		M.topTexture(ramp, LOT_TEX, 48, 48)
	end
	M.makePart(poi, "LotKerb", Vector3.new(1.2, 0.8, lot.half * 2 - 26), CFrame.new(side * (edge + lot.depth - 1), G + 0.3, zCenter), MAT.Concrete, rgb(146, 143, 134), true, 0, "TLN_WardConcrete")

	-- the building
	local b = M.groundPlace(S.tpl, base.Position.X, G, base.Position.Z, yaw, poi)
	if S.tint then M.tint(b, S.tint) end
	local root = b.PrimaryPart
	local loot, spawns = {}, {}
	local stage = callbacks.stage -- (the time loop) who is here, how many of the dead, lamps on or off
	local peopleHere = rng:NextNumber() < (S.npc or 0)
	if stage then peopleHere = stage.people end
	local glow = (biome.id == "ShutoBloodMoonRing" or biome.id == "TokyoBayBarrierZero") and rgb(255, 196, 150) or rgb(255, 222, 176)
	for _, at in ipairs(root:GetChildren()) do
		if at:IsA("Attachment") then
			local kind = at:GetAttribute("Kind")
			local world = root.CFrame * at.CFrame
			if kind == "loot" then
				table.insert(loot, { at:GetAttribute("Tpl"), world })
			elseif kind == "spawn" then
				table.insert(spawns, world.Position)
			elseif kind == "light" then
				if not (stage and stage.dark) then lampAt(at, glow, 36, 1.25) end
			elseif kind == "npc" and peopleHere then
				local who = at:GetAttribute("Who")
				if S.who and S.who[who] ~= nil then who = S.who[who] end
				if who then
					spawnNpc(chunkTag, world, who)
					local spec = PEOPLE[who]
					if spec and spec.service then
						local anchor, pr = serviceAt(poi, (world * CFrame.new(0, 0, -2.5)).Position, spec)
						if callbacks.hookService then callbacks.hookService(pr, spec.service, anchor) end
					end
				end
			elseif (kind == "sign" or kind == "sign2" or kind == "price") and S[kind] then
				M.sign(root, at, table.unpack(S[kind]))
			end
		end
	end
	poi.Parent = chunk

	-- things around it
	for _, p in ipairs(S.props or {}) do
		M.groundPlaceCF(p[1], base, Vector3.new(p[2], 0, p[3]), math.rad(p[4] or 0), G, poi)
	end
	for _, c in ipairs(S.cars or {}) do
		if rng:NextNumber() < 0.75 then
			local w = base * CFrame.new(c[1], 0, c[2])
			M.placeCar(rng, w.Position.X, G, w.Position.Z, yaw + math.rad((c[3] or 0) + (rng:NextNumber() < 0.5 and 180 or 0) + rng:NextNumber(-7, 7)), poi)
		end
	end
	for _, c in ipairs(S.trucks or {}) do
		local t = M.groundPlaceCF(c[1], base, Vector3.new(c[2], 0, c[3]), math.rad(c[4]), G, poi)
		M.tint(t, { CarPaint = CAR_PAINT[rng:NextInteger(1, #CAR_PAINT)] })
		for _, at in ipairs(t and t.PrimaryPart:GetChildren() or {}) do
			if at:GetAttribute("Kind") == "loot" and rng:NextNumber() < 0.6 and callbacks.placeLoot then callbacks.placeLoot(at:GetAttribute("Tpl"), t.PrimaryPart.CFrame * at.CFrame, chunkTag) end
		end
	end
	if S.van then
		local w = base * CFrame.new(S.van[1], 0, S.van[2])
		local v = M.placeCar(rng, w.Position.X, G, w.Position.Z, yaw + math.rad(S.van[3]), poi, "HK_Van")
		M.tint(v, { CarPaint = rgb(206, 204, 196) })
	end
	-- painted bays where the cars stand
	if S.cars and #S.cars > 1 and not S.stone then
		local z0 = S.cars[1][2]
		for px = -lot.half + 26, lot.half - 26, 14 do
			M.makePart(poi, "ParkStripe", Vector3.new(0.45, 0.06, 20), base * CFrame.new(px, 0.03, z0), MAT.Plaster, rgb(196, 192, 180), false, 0.15, "TLN_WardPlaster")
		end
	end
	for _, zs in ipairs({ -1, 1 }) do
		M.groundPlace("HK_Lamp", side * (edge + 5), G, zCenter + zs * (lot.half - 24), side > 0 and math.rad(-90) or math.rad(90), poi)
	end

	-- loot: about two thirds of the places, never fewer than three
	for i = #loot, 2, -1 do local j = rng:NextInteger(1, i) loot[i], loot[j] = loot[j], loot[i] end
	local n = math.max(3, math.floor(#loot * 0.66 + 0.5))
	for i = 1, math.min(n, #loot) do
		if callbacks.placeLoot then callbacks.placeLoot(loot[i][1], loot[i][2], chunkTag) end
	end
	for _, c in ipairs(S.cargo or {}) do
		if callbacks.spawnCargo and rng:NextNumber() < (c[4] or 1) then
			local floorUp = S.stone and math.abs(c[2]) < 28 and c[3] > -21 and 2.7 or 0.1
			callbacks.spawnCargo(c[1], (base * CFrame.new(c[2], floorUp, c[3])).Position)
		end
	end

	-- where the dead stand: a few inside, one or two in front
	local anchors = {}
	local function mark(pos)
		local a = Instance.new("Part")
		a.Name = "ZombieSpawn"
		a.Anchored = true
		a.CanCollide, a.CanQuery, a.CanTouch = false, false, false
		a.Transparency = 1
		a.Size = Vector3.new(1, 1, 1)
		a.CFrame = CFrame.new(pos)
		a:SetAttribute("Indoors", true)
		a.Parent = poi
		table.insert(anchors, a)
		return a
	end
	for i = #spawns, 2, -1 do local j = rng:NextInteger(1, i) spawns[i], spawns[j] = spawns[j], spawns[i] end
	local lo, hi = S.alive[1], S.alive[2]
	if stage then lo, hi = stage.alive[1], stage.alive[2] elseif S.npc < 1 and not peopleHere then lo, hi = lo + 1, hi + 1 end
	for i = 1, math.min(rng:NextInteger(lo, hi), #spawns) do mark(spawns[i]) end
	for _, o in ipairs(S.outside or {}) do
		if rng:NextNumber() < (stage and stage.out or 0.7) then mark((base * CFrame.new(o[1], 0, o[2])).Position):SetAttribute("Indoors", false) end
	end
	return poi, anchors
end

return M

-- (loop 8) Dec 24 2026
