--!nocheck
-- HighwayChunkStreamer (ServerScriptService/HighwayChunkStreamer.server.lua)
-- Massive 360 KM Expressway Generator for TOKOYO DEATH HIGHWAY (常世死道):
--   * Smooth 4-lane Japanese expressway with flush shoulders, continuous Z-aligned steel guardrails,
--     NEXCO live SurfaceGui overhead gantries, sodium-amber streetlights, and highway overpasses
--   * Lush biome-adaptive terrain embankments, terraced slopes, multi-layer cedar/autumn/sakura
--     forests, industrial container yards, hillside pagodas, and Tokoyo Bay urban skylines
--   * 100% ground-level enterable roadside POIs via HighwayPOIBuilder (zero floating/buried models!)
--   * 10 km Fortified Safe Shrine Waystations with painted Kestrel 2 Helipad LZ & Torii Fog Tunnel re-origin!

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage     = game:GetService("ServerStorage")
local RunService        = game:GetService("RunService")

local HG = ReplicatedStorage:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local PlaceConfig = require(Modules:WaitForChild("PlaceConfig"))
if PlaceConfig.matchMode() ~= "Endless" and workspace:GetAttribute("PlaceMode") ~= "Endless" then
	return
end

local Cfg = require(Modules:WaitForChild("HighwayConfig"))
local POI = require(ServerStorage:WaitForChild("HighwayPOIBuilder"))
local LoopMod = require(Modules:WaitForChild("HighwayLoop"))
local LOOP = LoopMod.on()
local Stage = require(ServerStorage:WaitForChild("HighwayStage"))

local function tryModule(name)
	local m = ServerStorage:FindFirstChild(name)
	if not m then return nil end
	local ok, res = pcall(require, m)
	return ok and res or nil
end

local Land = require(ServerStorage:WaitForChild("HighwayLand"))
local WardDecay = tryModule("WardDecayKit")
if WardDecay and WardDecay.ensureVariants then
	pcall(WardDecay.ensureVariants)
end

-- Workspace containers
local mapRoot = workspace:FindFirstChild("HighwayChunks") or Instance.new("Folder")
mapRoot.Name = "HighwayChunks"
mapRoot.Parent = workspace

local cargoFolder = workspace:FindFirstChild("HighwayCargo") or Instance.new("Folder")
cargoFolder.Name = "HighwayCargo"
cargoFolder.Parent = workspace

local lootFolder = workspace:FindFirstChild("LootContainers") or Instance.new("Folder")
lootFolder.Name = "LootContainers"
lootFolder.Parent = workspace

local LOOT_TABLE_FOR = {
	Loot_FirstAid  = "Medical",
	Loot_Relief    = "Supply",
	Loot_AmmoCan   = "Supply",
	Loot_Duffel    = "Supply",
	Loot_Locker    = "Weapon",
	Loot_RifleCase = "Weapon",
	Loot_Safe      = "Weapon",
}

local hooks = ServerStorage:FindFirstChild("GameHooks") or Instance.new("Folder")
hooks.Name = "GameHooks"
hooks.Parent = ServerStorage

local function ensureBindable(name)
	local b = hooks:FindFirstChild(name) or Instance.new("BindableEvent")
	b.Name = name
	b.Parent = hooks
	return b
end

local onChunkSpawned    = ensureBindable("HighwayChunkSpawned")
local onReorigin        = ensureBindable("HighwayReorigin")
local onWaystationBuilt = ensureBindable("HighwayWaystationBuilt")
local onServicePrompt   = ensureBindable("HighwayServicePromptTriggered")
local reoriginHook      = ensureBindable("TriggerHighwayReorigin")

-- State
local rng = Random.new(os.time() % 100000)
local activeChunks = {} -- chunkIndex (0..N) -> Model
local kmOffset = 0      -- increments by +10 every Torii Fog Tunnel crossing (0 -> 360+ km!)
local legIndex = 0
local legStuds = Cfg.WAYSTATION_KM * Cfg.STUDS_PER_KM
local maxChunkIdx = math.ceil(legStuds / Cfg.CHUNK_LEN) -- 32 chunks per 10 km leg
if LOOP then maxChunkIdx, kmOffset = Stage.layout().chunks, Stage.layout().km end
local isReorigining = false
local booted = false -- the first chunks are built at once, later ones write their land in slices

workspace:SetAttribute("Highway_KmOffset", 0)
workspace:SetAttribute("Highway_CurrentKm", 0)
workspace:SetAttribute("Highway_LegIndex", 0)
workspace:SetAttribute("Highway_WaystationOpen", false)
workspace:SetAttribute("Highway_GoalKm", Cfg.BARRIER_ZERO_KM)

---------------------------------------------------------------------------
-- Architectural Materials & Helpers (ZERO Neon!)
---------------------------------------------------------------------------
local ASPHALT   = Color3.fromRGB(38, 40, 44)
local SHOULDER  = Color3.fromRGB(58, 60, 62)
local CONCRETE  = Color3.fromRGB(116, 114, 108)
local RAIL_STL  = Color3.fromRGB(154, 158, 164)
local LINE_WHT  = Color3.fromRGB(214, 212, 202)
local LINE_YLW  = Color3.fromRGB(208, 162, 46)
local TUNNEL_DK = Color3.fromRGB(26, 28, 32)
local NEXCO_GRN = Color3.fromRGB(16, 78, 52)

local makePart = POI.makePart
local groundPlace = POI.groundPlace

local function placeLootContainer(tplName, cf, chunkTag)
	local _, wy, _ = cf:ToEulerAnglesYXZ()
	local clone = groundPlace(tplName, cf.Position.X, cf.Position.Y, cf.Position.Z, wy, lootFolder)
	if clone then
		local tbl = LOOT_TABLE_FOR[tplName] or "Supply"
		clone:SetAttribute("LootTable", tbl)
		clone:SetAttribute("Table", tbl)
		clone:SetAttribute("HighwayChunkTag", chunkTag)
	end
	return clone
end

local function spawnCargoPickup(itemKey, pos)
	local spec = Cfg.CARGO_ITEMS[itemKey]
	if not spec then return nil end
	local model = Instance.new("Model")
	model.Name = "Cargo_" .. itemKey
	model:SetAttribute("CargoType", itemKey)
	model:SetAttribute("CargoLabel", spec.label)
	model:SetAttribute("SellYen", spec.sellYen or 100)

	local body
	local tpl = spec.template and POI.findTemplate(spec.template)
	if tpl then
		local vis = tpl:Clone()
		vis.Parent = model
		body = vis.PrimaryPart or vis:FindFirstChildWhichIsA("BasePart", true)
		if body then
			for _, p in ipairs(vis:GetDescendants()) do
				if p:IsA("BasePart") then
					p.Anchored = true
					p.CanCollide = (p == body)
					if p.Material == Enum.Material.Neon then p.Material = Enum.Material.SmoothPlastic end
				end
			end
		end
	end
	if not body then
		body = Instance.new("Part")
		body.Name = "Body"
		body.Size = spec.size
		body.Color = spec.color
		body.Material = spec.mat
		body.Anchored = true
		body.CanCollide = true
		body.TopSurface = Enum.SurfaceType.Smooth
		body.BottomSurface = Enum.SurfaceType.Smooth
		body.Parent = model
		if spec.kind == "fuel" or spec.kind == "spirit_fuel" then
			local cap = Instance.new("Part")
			cap.Name = "Cap"; cap.Size = Vector3.new(0.28, 0.25, 0.28)
			cap.Color = Color3.fromRGB(38, 40, 44); cap.Material = Enum.Material.Metal
			cap.Anchored = true; cap.CanCollide = false
			cap.CFrame = body.CFrame * CFrame.new(spec.size.X * 0.25, spec.size.Y * 0.5 + 0.12, 0)
			cap.Parent = model
			local wc1 = Instance.new("WeldConstraint"); wc1.Part0 = body; wc1.Part1 = cap; wc1.Parent = cap
			local handle = Instance.new("Part")
			handle.Name = "Handle"; handle.Size = Vector3.new(spec.size.X * 0.55, 0.14, 0.16)
			handle.Color = spec.color; handle.Material = Enum.Material.Metal
			handle.Anchored = true; handle.CanCollide = false
			handle.CFrame = body.CFrame * CFrame.new(-spec.size.X * 0.1, spec.size.Y * 0.5 + 0.18, 0)
			handle.Parent = model
			local wc2 = Instance.new("WeldConstraint"); wc2.Part0 = body; wc2.Part1 = handle; wc2.Parent = handle
		elseif spec.kind == "repair" then
			local latch = Instance.new("Part")
			latch.Name = "Latch"; latch.Size = Vector3.new(spec.size.X * 0.4, 0.16, 0.14)
			latch.Color = Color3.fromRGB(186, 152, 64); latch.Material = Enum.Material.Metal
			latch.Anchored = true; latch.CanCollide = false
			latch.CFrame = body.CFrame * CFrame.new(0, spec.size.Y * 0.5 + 0.08, 0)
			latch.Parent = model
			local wc3 = Instance.new("WeldConstraint"); wc3.Part0 = body; wc3.Part1 = latch; wc3.Parent = latch
		end
	end
	model.PrimaryPart = body
	model:PivotTo(CFrame.new(pos))
	local ok, bbCF, bbSz = pcall(function() return model:GetBoundingBox() end)
	if ok and bbCF and bbSz then
		local minY = bbCF.Position.Y - bbSz.Y * 0.5
		model:PivotTo(model:GetPivot() + Vector3.new(0, (pos.Y + 0.05) - minY, 0))
	end

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "CargoPrompt"
	prompt.ActionText = "Pick up"
	prompt.ObjectText = spec.label
	prompt.HoldDuration = 0.35
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = body

	model.Parent = cargoFolder
	return model
end

-- Expose Cargo Spawner globally so Traders can spawn purchased Jerrycans/RepairKits/SpiritOil!
_G.TLN_SpawnHighwayCargo = spawnCargoPickup

local function hookServicePrompt(prompt, svcType, anchor)
	prompt.Triggered:Connect(function(player)
		onServicePrompt:Fire(player, svcType, anchor)
	end)
end

Stage.use({ groundPlace = groundPlace, makePart = makePart, POI = POI, Land = Land, spawnCargo = spawnCargoPickup, placeLoot = placeLootContainer, hookService = hookServicePrompt, mapRoot = mapRoot })

-- (Dec 22 2026) The road's own pieces are meshes from ServerStorage.HighwayTemplates (Blender, see HighwayKit), the land is
-- smooth Terrain from ServerStorage.HighwayLand. Nothing here is Neon.
local ROAD_TEX = { "rbxassetid://130139425724553", "rbxassetid://101517837790442" }
local SHOULDER_TEX = "rbxassetid://110435204192614"
local EDGE_X = Cfg.ROAD_WIDTH * 0.5 + Cfg.SHOULDER_WIDTH
local function faceRoad(side) return side > 0 and math.rad(90) or math.rad(-90) end

-- W-beam guard rail, 24 studs a piece; open(z) says where the way into a stop is
local function buildGuardrail(parent, side, zCenter, G, openHalf)
	for i = 0, 9 do
		local z = zCenter - Cfg.CHUNK_LEN * 0.5 + 12 + i * 24
		if not openHalf or math.abs(z - zCenter) > openHalf then
			groundPlace(rng:NextNumber() < 0.09 and "HK_GuardRailBent" or "HK_GuardRail", side * (EDGE_X - 0.6), G, z, faceRoad(side), parent)
		end
	end
end

-- street lamp; about half of them still work
local function buildHighwayLamp(parent, side, zPos, G)
	local m = groundPlace("HK_Lamp", side * (EDGE_X + 2.2), G, zPos, faceRoad(side), parent)
	if m and rng:NextNumber() < 0.5 then
		for _, at in ipairs(m.PrimaryPart:GetChildren()) do
			if at:GetAttribute("Kind") == "light" then
				local pl = Instance.new("PointLight")
				pl.Color = Color3.fromRGB(255, 206, 142)
				pl.Range = 50
				pl.Brightness = 1.6
				pl.Shadows = false
				pl.Parent = at
			end
		end
	end
end

local SIGN_GREEN, SIGN_WHITE = Color3.fromRGB(16, 78, 54), Color3.fromRGB(236, 234, 224)
local function buildNexcoGantry(parent, zPos, approxKm, biome, G)
	local m = groundPlace("HK_Gantry", 0, G, zPos, math.pi, parent)
	if not m then return end
	local remTokoyo = math.max(0, math.floor(Cfg.BARRIER_ZERO_KM - approxKm + 0.5))
	local nextWsKm = (math.floor(approxKm / Cfg.WAYSTATION_KM) + 1) * Cfg.WAYSTATION_KM
	local remWs = math.max(0.1, math.floor((nextWsKm - approxKm) * 10 + 0.5) / 10)
	for _, at in ipairs(m.PrimaryPart:GetChildren()) do
		if at:GetAttribute("Kind") == "sign" then
			if LOOP then
				POI.sign(m.PrimaryPart, at, SIGN_GREEN, SIGN_WHITE, Stage.sign(math.round(-zPos / Cfg.CHUNK_LEN), math.max(0.1, (maxChunkIdx * Cfg.CHUNK_LEN + zPos) / Cfg.STUDS_PER_KM)))
			else
				POI.sign(m.PrimaryPart, at, SIGN_GREEN, SIGN_WHITE, ("常世 TOKOYO   %d km"):format(remTokoyo), ("休憩所 REST STOP   %.1f km"):format(remWs))
			end
		end
	end
end

local function buildOverpassBridge(parent, zPos, G)
	groundPlace("HK_Overpass", 0, G, zPos, 0, parent)
end

-- what stands on the land: trees by region, rocks, and the buildings you see from the road
local TREES = {
	hokkaido = { "Cedar_Tall", "Cedar_Tall", "Fir_Medium", "Fir_Medium", "Fir_Medium" },
	autumn = { "WK_AutumnMaple", "WK_AutumnMaple", "WK_AutumnMaple", "Cedar_Tall", "Fir_Medium" },
	sakura = { "WK_Sakura", "WK_Sakura", "WK_AutumnMaple", "Fir_Medium" },
	pine = { "Cedar_Tall", "Fir_Medium", "Fir_Medium" },
}
local ADS = {
	{ Color3.fromRGB(150, 40, 34), SIGN_WHITE, "キタ石油  KITA OIL", "NEXT EXIT" },
	{ Color3.fromRGB(34, 74, 92), SIGN_WHITE, "ほしマート  HOSHI MART", "OPEN 24 HOURS" },
	{ Color3.fromRGB(222, 214, 194), Color3.fromRGB(120, 30, 26), "家に帰ろう", "STAY INSIDE. LOCK THE DOOR." },
	{ Color3.fromRGB(66, 74, 52), SIGN_WHITE, "この先 検問所", "ARMY CHECKPOINT AHEAD. DO NOT STOP." },
	{ Color3.fromRGB(210, 196, 158), Color3.fromRGB(52, 40, 32), "旅の宿  ROAD INN", "WARM ROOMS" },
}
local function dressFlank(chunk, side, zCenter, lot, biome, G)
	local len = Cfg.CHUNK_LEN
	local pool = TREES[biome.treeStyle] or TREES.pine
	local city = biome.skyline == "tokyo"
	local town = city or biome.skyline == "suburbs"
	local bridgeZ = chunk:GetAttribute("BridgeZ")
	local function free(x, z, pad)
		if bridgeZ and math.abs(z - bridgeZ) < 24 + pad and math.abs(x) < 104 then return false end
		return not lot or math.abs(z - zCenter) > lot.half + pad or math.abs(x) > EDGE_X + lot.depth + pad
	end
	local function plant(name, x, z, scale, sink)
		return groundPlace(name, x, Land.height(x, z) - (sink or 0.4), z, rng:NextNumber(0, 6.28), chunk, scale)
	end
	-- verge: grass, ferns and stones by the rail
	for zOff = -len * 0.5 + 10, len * 0.5 - 10, 17 do
		local x = side * (EDGE_X + rng:NextNumber(5, 22))
		local z = zCenter + zOff + rng:NextNumber(-7, 7)
		if free(x, z, 2) then
			plant(rng:NextNumber() < 0.6 and "Grass_Clump" or "Fern", x, z, rng:NextNumber(1.2, 2.1), 0.2)
			if rng:NextNumber() < 0.35 then plant(rng:NextNumber() < 0.5 and "Rock_A" or "Rock_C", x + side * 5, z + 4, rng:NextNumber(1.2, 2.8), 0.5) end
		end
	end
	-- forest: thin at the road, thicker up the hill
	local rows = town and { { 24, 60, 70 }, { 90, 150, 60 } } or { { 20, 44, 32 }, { 52, 92, 26 }, { 98, 150, 30 }, { 156, 220, 40 } }
	for _, r in ipairs(rows) do
		for zOff = -len * 0.5 + r[3] * 0.5, len * 0.5 - r[3] * 0.4, r[3] do
			local x = side * (EDGE_X + rng:NextNumber(r[1], r[2]))
			local z = zCenter + zOff + rng:NextNumber(-r[3] * 0.4, r[3] * 0.4)
			if free(x, z, 10) then plant(pool[rng:NextInteger(1, #pool)], x, z, rng:NextNumber(0.85, 1.4), 0.8) end
		end
	end
	if lot then return end
	local yawIn = faceRoad(side)
	local function stand(name, dx, zOff, scale, yawAdd)
		local x, z = side * (EDGE_X + dx), zCenter + zOff
		return groundPlace(name, x, Land.height(x, z) - 0.6, z, yawIn + (yawAdd or 0), chunk, scale)
	end
	if biome.skyline == "industrial" then
		if rng:NextNumber() < 0.5 then stand("ContainerStack", 60, rng:NextNumber(-50, 50), 1, rng:NextNumber(-0.2, 0.2)) else stand("ShippingContainer", 34, rng:NextNumber(-50, 50), 1, rng:NextNumber(-0.4, 0.4)) end
		if rng:NextNumber() < 0.4 then stand("PowerTower", 96, 40, 0.75) end
	elseif biome.skyline == "shrine_hills" then
		if rng:NextNumber() < 0.35 then stand(rng:NextNumber() < 0.5 and "Pagoda" or "Main_Hall", 120, 0, 1) end
	elseif biome.skyline == "suburbs" then
		local b = { "WK_House", "WK_ShopLow", "WK_Walkup_A", "WK_MachiyaShop", "WK_House" }
		for _, z in ipairs({ -84, -36, 24, 78 }) do stand(b[rng:NextInteger(1, #b)], 44 + rng:NextNumber(0, 10), z) end
	elseif city then
		local b = { "WK_Office", "WK_Mansion", "WK_ShopTall", "WK_ScreenTower", "WK_Zakkyo_A", "WK_Zakkyo_B", "WK_Walkup_B" }
		for _, z in ipairs({ -84, -28, 30, 86 }) do stand(b[rng:NextInteger(1, #b)], 48 + rng:NextNumber(0, 14), z, 0.9) end
	end
	-- sound walls in the towns, a billboard now and then in the country
	if town and rng:NextNumber() < 0.6 then
		for i = 0, 9 do
			if rng:NextNumber() < 0.9 then groundPlace("HK_SoundWall", side * (EDGE_X + 5), G - 0.3, zCenter - len * 0.5 + 12 + i * 24, faceRoad(side), chunk) end
		end
	elseif not town and rng:NextNumber() < 0.28 then
		local bb = stand("HK_Billboard", 26, rng:NextNumber(-60, 60), 1, (side > 0 and 1 or -1) * math.rad(48))
		if bb then
			for _, at in ipairs(bb.PrimaryPart:GetChildren()) do
				if at:GetAttribute("Kind") == "sign" then POI.sign(bb.PrimaryPart, at, table.unpack(ADS[rng:NextInteger(1, #ADS)])) end
			end
		end
	end
end

-- wrecks: always at the sides, so the truck can weave through
local function placeWrecks(chunk, idx, zCenter, G, poiSide)
	local r = rng:NextNumber()
	if r < 0.20 then -- a bus or a truck on the hard shoulder: walk in, loot it
		local s = poiSide ~= 0 and -poiSide or (rng:NextNumber() < 0.5 and 1 or -1)
		local name = rng:NextNumber() < 0.5 and "HK_Bus" or "HK_BoxTruck"
		local m = groundPlace(name, s * 29, G, zCenter + rng:NextNumber(-60, 60), (rng:NextNumber() < 0.5 and 0 or math.pi) + rng:NextNumber(-0.12, 0.12), chunk)
		if m then
			POI.tint(m, { CarPaint = ({ Color3.fromRGB(176, 176, 170), Color3.fromRGB(60, 84, 74), Color3.fromRGB(120, 58, 46), Color3.fromRGB(150, 140, 112) })[rng:NextInteger(1, 4)] })
			for _, at in ipairs(m.PrimaryPart:GetChildren()) do
				local k = at:GetAttribute("Kind")
				if k == "loot" and rng:NextNumber() < 0.8 then
					placeLootContainer(at:GetAttribute("Tpl"), m.PrimaryPart.CFrame * at.CFrame, chunk.Name)
				elseif k == "sign" then
					POI.sign(m.PrimaryPart, at, Color3.fromRGB(30, 30, 30), Color3.fromRGB(222, 186, 96), "市内循環  CITY LOOP")
				end
			end
		end
	end
	local n = r < 0.55 and 1 or (r < 0.8 and 2 or 0)
	for _ = 1, n do
		local x = (rng:NextNumber() < 0.5 and -1 or 1) * rng:NextNumber(9, 20)
		POI.placeCar(rng, x, G, zCenter + rng:NextNumber(-100, 100), rng:NextNumber(-0.7, 0.7) + (rng:NextNumber() < 0.5 and math.pi or 0), chunk)
	end
	if r > 0.86 then -- road works: one half closed off
		local s = rng:NextNumber() < 0.5 and 1 or -1
		local z0 = zCenter + rng:NextNumber(-40, 40)
		for i = 0, 2 do groundPlace("HK_Jersey", s * (20 - i * 5.5), G, z0 - i * 9, math.rad(90 - s * 32), chunk) end
		for i = 0, 3 do groundPlace("AK_Cone", s * (22 - i * 5), G, z0 + 14 - i * 5, 0, chunk) end
	end
end

---------------------------------------------------------------------------
-- 10 km Fortified Safe Shrine Waystation + KESTREL 2 HELIPAD LZ + Torii Tunnel
---------------------------------------------------------------------------
local function buildWaystationChunk(idx, zCenter, targetKm)
	local model = Instance.new("Model")
	model.Name = ("Waystation_%dkm"):format(targetKm)
	model:SetAttribute("IsWaystation", true)
	model:SetAttribute("WaystationKm", targetKm)
	model.Parent = mapRoot

	local G = Cfg.GROUND_Y
	local biome = Cfg.getBiome(targetKm)

	-- Wide fortified stone & asphalt plaza (164 x 192 studs) + smooth surrounding forest cliffs!
	makePart(model, "PlazaSlab", Vector3.new(164, 2, 192), CFrame.new(0, G - 1, zCenter), Enum.Material.Concrete, Color3.fromRGB(78, 76, 74), true, 0, "TLN_WardConcrete")
	makePart(model, "ThroughRoad", Vector3.new(Cfg.ROAD_WIDTH, 0.12, 192), CFrame.new(0, G + 0.04, zCenter), Enum.Material.Asphalt, Color3.fromRGB(62, 64, 68), true)
	POI.topTexture(model.ThroughRoad, ROAD_TEX[2], Cfg.ROAD_WIDTH, 48)
	POI.topTexture(model.PlazaSlab, "rbxassetid://132964966555693", 48, 48)

	-- the land around it: a hollow in the hills, with the tunnel going into the mountain behind
	Land.begin(idx, zCenter, biome, kmOffset, { [1] = { depth = 50, half = 112 }, [-1] = { depth = 50, half = 112 } }, { tunnelZ = zCenter - 78 })
	Land.begin(idx + 1, zCenter - Cfg.CHUNK_LEN, biome, kmOffset, {}, { tunnelZ = zCenter - 78 })
	Land.write(idx, not booted)
	Land.write(idx + 1, not booted)
	Land.capTunnel(idx)
	for _, s in ipairs({ -1, 1 }) do
		for zOff = -96, 96, 24 do
			local x, z = s * rng:NextNumber(98, 150), zCenter + zOff + rng:NextNumber(-8, 8)
			groundPlace(rng:NextNumber() < 0.6 and "Cedar_Tall" or "Fir_Medium", x, Land.height(x, z) - 0.6, z, rng:NextNumber(0, 6.28), model, rng:NextNumber(0.9, 1.3))
		end
	end

	-- Entry & Perimeter Castle Fortifications (ALL ground-aligned via groundPlace!)
	groundPlace("WK_CastleGate", 0, G, zCenter + 82, 0, model)
	groundPlace("WK_CastleWall", -44, G, zCenter + 82, 0, model)
	groundPlace("WK_CastleWall", 44, G, zCenter + 82, 0, model)
	groundPlace("WK_CastleWall", -78, G, zCenter + 20, math.rad(90), model)
	groundPlace("WK_CastleWall", -78, G, zCenter - 32, math.rad(90), model)
	groundPlace("WK_CastleWall", 78, G, zCenter + 20, math.rad(90), model)
	groundPlace("WK_CastleWall", 78, G, zCenter - 32, math.rad(90), model)

	-- Waystation Functional Stations (Mechanic Bench left, Shrine Trader & Ramen Yatai right!)
	groundPlace("LK_Workbench", -34, G, zCenter - 14, math.rad(90), model)
	groundPlace("LK_CamoNet", -36, G, zCenter - 10, 0, model)
	groundPlace("LK_VendingMachine", 38, G, zCenter - 2, math.rad(-90), model)
	groundPlace("Shrine_Gable", 34, G, zCenter - 22, math.rad(-90), model)
	groundPlace("LK_Yatai", 36, G, zCenter + 12, math.rad(-90), model)
	groundPlace("LK_MessTable", 26, G, zCenter + 16, 0, model)
	groundPlace("WK_GuardTower", 28, G, zCenter + 44, 0, model)
	groundPlace("WK_GuardTower", -28, G, zCenter + 44, 0, model)
	groundPlace("Torii_Red", 0, G, zCenter - 66, 0, model, 1.35)
	groundPlace("Lantern_Kasuga", -16, G, zCenter - 52, 0, model)
	groundPlace("Lantern_Kasuga", 16, G, zCenter - 52, 0, model)

	-- DEDICATED PAINTED HELICOPTER EXTRACTION PAD (KESTREL 2 LZ!) on West Terrace (-54, G, zCenter + 22)
	local padPos = Vector3.new(-54, G, zCenter + 22)
	groundPlace("HK_Helipad", padPos.X, G, padPos.Z, math.pi, model)

	-- Warm safe-haven PointLights
	for _, lp in ipairs({ Vector3.new(-28, G + 12, zCenter - 14), Vector3.new(28, G + 12, zCenter - 14), Vector3.new(0, G + 18, zCenter - 60), padPos + Vector3.new(0, 16, 0) }) do
		local lamp = makePart(model, "WaystationLamp", Vector3.new(0.8, 0.8, 0.8), CFrame.new(lp), Enum.Material.Metal, Color3.fromRGB(48, 46, 44), false)
		local pl = Instance.new("PointLight")
		pl.Color = Color3.fromRGB(255, 206, 140)
		pl.Range = 54
		pl.Brightness = 2.1
		pl.Parent = lamp
	end

	-- the tunnel: closed by a steel shutter until someone opens it. gateBar is only the wall you can't walk through
	local gateBar = makePart(model, "ToriiBarrierGate", Vector3.new(58, 16, 2.5), CFrame.new(0, G + 7, zCenter - 73), Enum.Material.Metal, Color3.fromRGB(118, 32, 28), true, 1)
	gateBar:SetAttribute("Locked", true)
	local shutter = makePart(model, "GateShutter", Vector3.new(58, 25.4, 0.8), CFrame.new(0, G + 12.7, zCenter - 74.5), Enum.Material.DiamondPlate, Color3.fromRGB(112, 96, 88), false, 0, "TLN_WardShutter")
	shutter.CastShadow = false

	local tunnelZ = zCenter - 118
	local tun = groundPlace("HK_Tunnel", 0, G, tunnelZ, math.pi, model)
	if tun then
		for _, at in ipairs(tun.PrimaryPart:GetChildren()) do
			local k = at:GetAttribute("Kind")
			if k == "sign" then
				POI.sign(tun.PrimaryPart, at, Color3.fromRGB(120, 118, 110), Color3.fromRGB(34, 32, 30), ("第%d隧道"):format(legIndex + 1), ("TUNNEL %d"):format(legIndex + 1))
			elseif k == "light" then
				local pl = Instance.new("PointLight")
				pl.Color = Color3.fromRGB(255, 190, 120)
				pl.Range = 30
				pl.Brightness = 0.9
				pl.Shadows = false
				pl.Parent = at
			end
		end
	end
	local tf = makePart(model, "TunnelFloor", Vector3.new(Cfg.ROAD_WIDTH + 14, 2, 98), CFrame.new(0, G - 0.96, tunnelZ), Enum.Material.Asphalt, ASPHALT, true)
	POI.topTexture(tf, ROAD_TEX[1], Cfg.ROAD_WIDTH, 48, 0, 0)
	makePart(model, "TunnelEnd", Vector3.new(64, 30, 2), CFrame.new(0, G + 14, tunnelZ - 47), Enum.Material.Rock, Color3.fromRGB(8, 8, 9), true)

	-- Invisible Re-Origin trigger volume deep inside the dark fog tunnel
	local trigger = makePart(model, "ReoriginTrigger", Vector3.new(Cfg.ROAD_WIDTH, 16, 18), CFrame.new(0, G + 8, zCenter - 134), Enum.Material.SmoothPlastic, TUNNEL_DK, false, 1)

	onWaystationBuilt:Fire(model, targetKm, Vector3.new(0, G, zCenter), gateBar, trigger, padPos)
	return model
end

---------------------------------------------------------------------------
-- Standard Expressway Chunk Builder
---------------------------------------------------------------------------
local function buildChunk(idx)
	if activeChunks[idx] then return activeChunks[idx] end
	local zCenter = -(idx * Cfg.CHUNK_LEN)
	if LOOP then rng = Random.new(Stage.seed * 1000 + idx) end -- the same road every time
	local approxKm = kmOffset + (idx * Cfg.CHUNK_LEN) / Cfg.STUDS_PER_KM
	local biome = Cfg.getBiome(approxKm)

	if LOOP and idx == maxChunkIdx then
		local tn = Stage.tunnel(idx, zCenter, booted)
		activeChunks[idx] = tn
		return tn
	end
	if idx == maxChunkIdx then
		local ws = buildWaystationChunk(idx, zCenter, kmOffset + Cfg.WAYSTATION_KM)
		activeChunks[idx] = ws
		return ws
	end

	local chunk = Instance.new("Model")
	chunk.Name = ("Chunk_%d_%d"):format(legIndex, idx)
	chunk:SetAttribute("ChunkIndex", idx)
	chunk:SetAttribute("Biome", biome.id)
	chunk.Parent = mapRoot

	local G = Cfg.GROUND_Y
	local len = Cfg.CHUNK_LEN
	local halfLen = len * 0.5

	-- Decide if a roadside Enterable POI sits on this chunk (every 2 chunks, starting at chunk 1!)
	local poiSide = 0
	local chosenPoiKey = nil
	if LOOP then
		chosenPoiKey = Stage.place(idx, rng)
		if chosenPoiKey then poiSide = ((idx // 2) % 2 == 0) and 1 or -1 end
	elseif idx >= 1 and idx % 2 == 1 then
		poiSide = ((idx // 2) % 2 == 0) and 1 or -1
		local entries = {}
		for k, w in pairs(biome.poiWeights) do
			table.insert(entries, { key = k, w = w })
		end
		chosenPoiKey = Cfg.pickWeighted(rng, entries).key
	end

	local lot = poiSide ~= 0 and (LOOP and Stage.lot[chosenPoiKey] or POI.lot(chosenPoiKey)) or nil
	local bridgeZ = (idx % 6 == 2) and zCenter - 70 or nil
	local backZ = LOOP and idx == 0 and Stage.PORTAL + 10 or nil
	Land.begin(idx, zCenter, biome, kmOffset, { [poiSide ~= 0 and poiSide or 2] = lot }, { bridgeZ = bridgeZ, backZ = backZ })
	chunk:SetAttribute("BridgeZ", bridgeZ)
	if backZ then -- the mountain you came out of
		Land.begin(-1, Cfg.CHUNK_LEN, biome, kmOffset, {}, { backZ = backZ })
		Land.write(-1, true)
	elseif idx == 0 then -- what you see through the gate behind you
		Land.begin(-1, Cfg.CHUNK_LEN, biome, kmOffset, {})
		Land.write(-1, true)
		POI.topTexture(makePart(chunk, "RoadBehind", Vector3.new(Cfg.ROAD_WIDTH + Cfg.SHOULDER_WIDTH * 2, 2, len), CFrame.new(0, G - 1, Cfg.CHUNK_LEN), Enum.Material.Asphalt, Color3.fromRGB(62, 64, 68), true), SHOULDER_TEX, 48, 48)
	end
	if booted then task.spawn(Land.write, idx) else Land.write(idx, true) end
	if backZ then Land.capBack(0) end

	-- 1. Four-lane Flush Japanese Expressway Deck + Shoulders + Markings
	local deck = makePart(chunk, "RoadDeck", Vector3.new(Cfg.ROAD_WIDTH, 2, len), CFrame.new(0, G - 1, zCenter), Enum.Material.Asphalt, Color3.fromRGB(62, 64, 68), true)
	POI.topTexture(deck, ROAD_TEX[idx % 2 + 1], Cfg.ROAD_WIDTH, 48)
	for _, s in ipairs({ -1, 1 }) do
		makePart(chunk, "Shoulder" .. (s > 0 and "R" or "L"), Vector3.new(Cfg.SHOULDER_WIDTH, 1.9, len), CFrame.new(s * (Cfg.ROAD_WIDTH * 0.5 + Cfg.SHOULDER_WIDTH * 0.5), G - 0.96, zCenter), Enum.Material.Concrete, SHOULDER, true)
		local sh = chunk:FindFirstChild("Shoulder" .. (s > 0 and "R" or "L"))
		if s < 0 then sh.CFrame *= CFrame.Angles(0, math.pi, 0) end -- the dirt gathers at the outside
		POI.topTexture(sh, SHOULDER_TEX, 16, 48)
		buildGuardrail(chunk, s, zCenter, G, poiSide == s and lot.half - 8 or nil)
	end

	-- 2. Overhead Streetlamps, Utility Poles, NEXCO Gantries & Overpass Bridges!
	for _, zOff in ipairs({ -60, 60 }) do
		local lSide = (zOff < 0) and -1 or 1
		if poiSide ~= lSide then
			buildHighwayLamp(chunk, lSide, zCenter + zOff, G)
		end
	end
	for _, s in ipairs({ -1, 1 }) do
		if poiSide ~= s then
			groundPlace("WK_Pole", s * (Cfg.ROAD_WIDTH * 0.5 + Cfg.SHOULDER_WIDTH + 3), G, zCenter, s > 0 and math.rad(90) or math.rad(-90), chunk)
		end
	end

	if (LOOP and idx % 4 == 2) or (not LOOP and idx > 0 and idx % 2 == 0) then
		buildNexcoGantry(chunk, zCenter, approxKm, biome, G)
	end
	if bridgeZ then buildOverpassBridge(chunk, bridgeZ, G) end
	if idx == maxChunkIdx - 1 then
		local toll = groundPlace("HK_TollGate", 0, G, zCenter - 84, math.pi, chunk)
		local names = { "ETC", "一般 ALL CARS", "ETC" }
		for i, at in ipairs(toll and toll.PrimaryPart:GetChildren() or {}) do
			if at:GetAttribute("Kind") == "sign" then POI.sign(toll.PrimaryPart, at, SIGN_GREEN, SIGN_WHITE, table.remove(names, 1) or "ETC") end
		end
	end
	if not LOOP and idx > 0 and idx % 8 == 0 then
		groundPlace("Torii_Red", 0, G, zCenter - 40, 0, chunk, 1.95)
	end

	-- 3. Lush Biome-Adaptive Flank Terrain, Cliffs, Forests & Skylines!
	dressFlank(chunk, -1, zCenter, poiSide == -1 and lot or nil, biome, G)
	dressFlank(chunk, 1, zCenter, poiSide == 1 and lot or nil, biome, G)

	-- 4. Chunk 0 Starter Launch Ramp (Yomikawa Quarantine Exit Gate + Helpful Starter Garrison!)
	if LOOP and idx == 0 then
		Stage.wreck(chunk, rng)
		activeChunks[idx] = chunk
		return chunk
	end
	if idx == 0 then
		groundPlace("WK_CastleGate", 0, G, 52, 0, chunk)
		groundPlace("LK_TWall", -34, G, 52, 0, chunk)
		groundPlace("LK_TWall", 34, G, 52, 0, chunk)
		groundPlace("WK_GuardTower", -34, G, 24, 0, chunk)
		groundPlace("WK_GuardTower", 34, G, 24, 0, chunk)
		groundPlace("LK_VendingMachine", 28.5, G, 12, math.rad(90), chunk)
		groundPlace("Lantern_Kasuga", -22, G, -6, 0, chunk)
		groundPlace("Lantern_Kasuga", 22, G, -6, 0, chunk)
		spawnCargoPickup("GasCan", Vector3.new(14, G, -14))
		spawnCargoPickup("RepairKit", Vector3.new(-14, G, -14))
		spawnCargoPickup("TurretAmmoBox", Vector3.new(14, G, -22))

		-- Friendly Starting R15 Gate Garrison (Officer + Soldier + Starter Highway Supply Trader!)
		if legIndex == 0 then
			local posts = workspace:FindFirstChild("AllyPosts") or Instance.new("Folder")
			posts.Name = "AllyPosts"; posts.Parent = workspace
			local starters = {
				{ kit = "Officer", callsign = "Capt. Arai", template = "R15_Officer", pos = Vector3.new(-22, G, 6), yaw = 90,
					lines = "Tokoyo is 360 km that way. Load the truck and stay alive.|There is a rest stop every 10 km. The helicopter lands there. Press [P] when you have had enough." },
				{ kit = "Soldier", callsign = "Cpl. Ono", template = "R15_Soldier_1", pos = Vector3.new(22, G, 6), yaw = -90,
					lines = "Take the red can and the ammo before you go. You can walk into every building on this road." },
				{ kit = "Keeper", callsign = "Haruka · Trader", template = "Keeper_R15", pos = Vector3.new(24, G, -12), yaw = -90,
					service = "trader", serviceTitle = "Buy and sell",
					lines = "Ammo, bandages, a flare for the helicopter. Buy it now. The next shop is 10 km away." },
			}
			for _, st in ipairs(starters) do
				local pt = Instance.new("Part")
				pt.Name = "HW_Start_" .. st.callsign:gsub("%s+", "_")
				pt.Anchored = true; pt.CanCollide = false; pt.Transparency = 1
				pt.Size = Vector3.new(2, 1, 2)
				pt.CFrame = CFrame.new(st.pos + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, math.rad(st.yaw), 0)
				pt:SetAttribute("HighwayPost", true)
				pt:SetAttribute("HighwayChunkTag", chunk.Name)
				pt:SetAttribute("Kit", st.kit)
				pt:SetAttribute("Callsign", st.callsign)
				pt:SetAttribute("R15Template", st.template)
				pt:SetAttribute("Lines", st.lines)
				pt.Parent = posts
				if st.service then
					local anchor = makePart(chunk, "StartTraderAnchor", Vector3.new(2, 2, 2), CFrame.new(st.pos + Vector3.new(-2, 3, 0)), Enum.Material.SmoothPlastic, CONCRETE, false, 1)
					local pr = Instance.new("ProximityPrompt")
					pr.ActionText = st.serviceTitle or "Trade"
					pr.ObjectText = st.callsign
					pr.HoldDuration = 0.3
					pr.MaxActivationDistance = 12
					pr.RequiresLineOfSight = false
					pr.Parent = anchor
					hookServicePrompt(pr, st.service, anchor)
				end
			end
		end

		activeChunks[idx] = chunk
		return chunk
	end

	-- 5. Properly Grounded Expressway Wrecks (offset to edges/lanes so HMV weaves cleanly!)
	if idx >= 2 and idx < maxChunkIdx - 1 and not (LOOP and (idx == Stage.layout().ambush or chosenPoiKey == "Union" or Stage.quiet(idx) or Stage.eventAt(idx))) then placeWrecks(chunk, idx, zCenter, G, poiSide) end

	-- 6. Build 100% Ground-Level Enterable Roadside POI Complex!
	local poiSpawns = {}
	if LOOP and chosenPoiKey and Stage.custom[chosenPoiKey] then
		task.spawn(Stage.custom[chosenPoiKey], chunk, poiSide, zCenter, rng)
	elseif poiSide ~= 0 and chosenPoiKey then
		local _, anchors = POI.buildPOI(chunk, chosenPoiKey, poiSide, zCenter, biome, rng, {
			placeLoot = placeLootContainer,
			spawnCargo = spawnCargoPickup,
			hookService = hookServicePrompt,
			stage = LOOP and Stage.stage(chosenPoiKey, idx) or nil,
		})
		poiSpawns = anchors
		if LOOP then Stage.stop(chunk, idx, chosenPoiKey, poiSide, zCenter, rng) end
	end

	if LOOP then
		if idx == Stage.layout().ambush then task.spawn(Stage.ambush, chunk, zCenter, rng) end
		Stage.lamps(chunk, zCenter)
		if Stage.eventAt(idx) then task.spawn(Stage.event, chunk, idx, zCenter) end
		Stage.wrong(chunk, idx, zCenter)
		task.delay(2, Stage.settle, chunk) -- nothing stands inside something else
		if idx > 0 and idx % 8 == 0 and not Stage.quiet(idx) then Stage.torii(chunk, idx, zCenter) end
	end
	activeChunks[idx] = chunk
	onChunkSpawned:Fire(chunk, idx, approxKm, biome, poiSpawns)
	return chunk
end

local function cleanupChunkArtifacts(chunkTag)
	if not chunkTag then return end
	for _, lc in ipairs(lootFolder:GetChildren()) do
		if lc:GetAttribute("HighwayChunkTag") == chunkTag then lc:Destroy() end
	end
	local posts = workspace:FindFirstChild("AllyPosts")
	if posts then
		for _, pt in ipairs(posts:GetChildren()) do
			if pt:GetAttribute("HighwayChunkTag") == chunkTag then pt:Destroy() end
		end
	end
end

local function clearAllChunks()
	for idx, m in pairs(activeChunks) do
		local tag = m and m.Name
		if m and m.Parent then m:Destroy() end
		activeChunks[idx] = nil
		cleanupChunkArtifacts(tag)
	end
	for _, c in ipairs(cargoFolder:GetChildren()) do
		if c:GetAttribute("WeldedToConvoy") ~= true then
			c:Destroy()
		end
	end
end

---------------------------------------------------------------------------
-- Seamless 10 km Torii Fog Tunnel Re-Origin (shifts world back to Z = 0!)
---------------------------------------------------------------------------
local function findConvoyHMV()
	local vf = workspace:FindFirstChild("Vehicles")
	if vf then
		for _, v in ipairs(vf:GetChildren()) do
			if v:IsA("Model") and v.Name == Cfg.VEHICLE.TemplateName then return v end
		end
	end
	return workspace:FindFirstChild(Cfg.VEHICLE.TemplateName, true)
end

local function reoriginConvoy()
	if isReorigining then return end
	isReorigining = true

	local hmv = findConvoyHMV()
	local shiftZ = 0
	if hmv then
		local ch = hmv:FindFirstChild("Chassis") or hmv.PrimaryPart
		if ch then shiftZ = -ch.Position.Z end
	end
	local delta = Vector3.new(0, 0, shiftZ)

	kmOffset += Cfg.WAYSTATION_KM
	legIndex += 1
	workspace:SetAttribute("Highway_KmOffset", kmOffset)
	workspace:SetAttribute("Highway_CurrentKm", kmOffset)
	workspace:SetAttribute("Highway_LegIndex", legIndex)
	workspace:SetAttribute("Highway_WaystationOpen", false)

	clearAllChunks()
	Land.clearAll()
	booted = false
	buildChunk(0) -- the road under the truck first, in one go, or it falls through
	buildChunk(1)
	booted = true

	if hmv then
		local ch = hmv:FindFirstChild("Chassis") or hmv.PrimaryPart
		if ch then
			local vel = ch.AssemblyLinearVelocity
			hmv:PivotTo(hmv:GetPivot() + delta)
			ch.AssemblyLinearVelocity = vel
		end
	end

	for _, v in ipairs(hmv and hmv.Parent:GetChildren() or {}) do -- everything else on wheels, tracks and rotors
		local ch = v ~= hmv and v:IsA("Model") and v:FindFirstChild("Chassis")
		if ch then local vel = ch.AssemblyLinearVelocity v:PivotTo(v:GetPivot() + delta) ch.AssemblyLinearVelocity = vel end
	end

	for _, p in ipairs(Players:GetPlayers()) do
		local char = p.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hrp and hum and not hum.SeatPart then
			char:PivotTo(char:GetPivot() + delta)
		end
	end

	-- Shift any recruited following allies cleanly along with the squad!
	local alliesF = workspace:FindFirstChild("Allies")
	if alliesF then
		for _, a in ipairs(alliesF:GetChildren()) do
			if a:IsA("Model") and a.PrimaryPart then
				a:PivotTo(a:GetPivot() + delta)
			end
		end
	end

	local enemies = workspace:FindFirstChild("Enemies")
	if enemies then
		for _, e in ipairs(enemies:GetChildren()) do e:Destroy() end
	end

	for i = 2, Cfg.STREAM_AHEAD do
		buildChunk(i)
		task.wait()
	end

	onReorigin:Fire(kmOffset, legIndex, Cfg.getBiome(kmOffset))
	task.delay(2.0, function() isReorigining = false end)
end

reoriginHook.Event:Connect(reoriginConvoy)
if LOOP then -- a new loop: throw the road away and lay it again from the wreck (HighwayLoopServer moves the truck and the people)
	local again = hooks:FindFirstChild("HighwayLoopRebuild") or Instance.new("BindableFunction")
	again.Name = "HighwayLoopRebuild"
	again.OnInvoke = function()
		isReorigining = true
		local lay = Stage.layout()
		legIndex, maxChunkIdx, kmOffset = Stage.n - 1, lay.chunks, lay.km
		workspace:SetAttribute("Highway_KmOffset", kmOffset)
		workspace:SetAttribute("Highway_CurrentKm", kmOffset)
		workspace:SetAttribute("Highway_LegIndex", legIndex)
		clearAllChunks()
		Land.clearAll()
		booted = false
		buildChunk(0)
		buildChunk(1)
		booted = true
		task.spawn(function()
			for i = 2, math.min(Cfg.STREAM_AHEAD, maxChunkIdx) do buildChunk(i) task.wait() end
			isReorigining = false
		end)
		return true
	end
	again.Parent = hooks
end

---------------------------------------------------------------------------
-- Initial Build & Continuous Streaming Heartbeat
---------------------------------------------------------------------------
Land.clearAll()
for i = 0, math.min(Cfg.STREAM_AHEAD, maxChunkIdx) do
	buildChunk(i)
	task.wait()
end
booted = true

local accum = 0
RunService.Heartbeat:Connect(function(dt)
	accum += dt
	if accum < 0.35 or isReorigining then return end
	accum = 0

	local focusZ = 0
	local hmv = findConvoyHMV()
	if hmv and (hmv:FindFirstChild("Chassis") or hmv.PrimaryPart) then
		focusZ = (hmv:FindFirstChild("Chassis") or hmv.PrimaryPart).Position.Z
	else
		for _, p in ipairs(Players:GetPlayers()) do
			local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if hrp and hrp.Position.Z < focusZ then focusZ = hrp.Position.Z end
		end
	end

	local rides = {}
	local vf = workspace:FindFirstChild("Vehicles")
	for _, v in ipairs(vf and vf:GetChildren() or {}) do
		local c = v:FindFirstChild("Chassis")
		if c then
			rides[#rides + 1] = c
			if v:GetAttribute("Driver") ~= nil and c.Position.Z < focusZ then focusZ = c.Position.Z end -- a tank in front of the truck
		end
	end

	local progressStuds = math.max(0, -focusZ)
	local liveKm = kmOffset + (progressStuds / Cfg.STUDS_PER_KM)
	workspace:SetAttribute("Highway_CurrentKm", math.floor(liveKm * 10) / 10)

	local curIdx = math.clamp(math.floor(progressStuds / Cfg.CHUNK_LEN), 0, maxChunkIdx)

	for i = math.max(0, curIdx - 1), math.min(maxChunkIdx, curIdx + Cfg.STREAM_AHEAD) do
		if not activeChunks[i] then
			buildChunk(i)
			break
		end
	end

	-- never the ground somebody is standing on: the truck may drive off without them
	local stoodOn = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if hrp then
			local at = math.floor(math.max(0, -hrp.Position.Z + Cfg.CHUNK_LEN * 0.5) / Cfg.CHUNK_LEN)
			for i = at - 1, at + 1 do stoodOn[i] = true end
		end
	end
	for _, c in ipairs(rides) do -- nor the ground under anything that is parked
		local at = math.floor(math.max(0, -c.Position.Z + Cfg.CHUNK_LEN * 0.5) / Cfg.CHUNK_LEN)
		for i = at - 1, at + 1 do stoodOn[i] = true end
	end
	for idx, m in pairs(activeChunks) do
		if idx < curIdx - Cfg.STREAM_BEHIND and not stoodOn[idx] then
			local tag = m and m.Name
			if m and m.Parent then m:Destroy() end
			activeChunks[idx] = nil
			cleanupChunkArtifacts(tag)
			Land.clear(idx)
			if idx == 0 then Land.clear(-1) end
		end
	end
end)

-- (loop 8) Dec 24 2026

-- (door 1) Dec 26 2026
