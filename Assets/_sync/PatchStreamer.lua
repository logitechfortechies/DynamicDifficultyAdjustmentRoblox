-- patch for ServerScriptService.HighwayChunkStreamer (Dec 22 2026). Returns function(src) -> src, log
local function cut(src, a, b, new, log, what)
	local i = src:find(a, 1, true)
	local j = i and src:find(b, i + #a, true)
	if not (i and j) then table.insert(log, "MISS " .. what) return src end
	table.insert(log, "ok " .. what)
	return src:sub(1, i - 1) .. new .. src:sub(j)
end
local function rep(src, a, new, log, what)
	local i, j = src:find(a, 1, true)
	if not i then table.insert(log, "MISS " .. what) return src end
	table.insert(log, "ok " .. what)
	return src:sub(1, i - 1) .. new .. src:sub(j + 1)
end

local ROADSIDE = [==[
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
	local remTokyo = math.max(0, math.floor(Cfg.BARRIER_ZERO_KM - approxKm + 0.5))
	local nextWsKm = (math.floor(approxKm / Cfg.WAYSTATION_KM) + 1) * Cfg.WAYSTATION_KM
	local remWs = math.max(0.1, math.floor((nextWsKm - approxKm) * 10 + 0.5) / 10)
	for _, at in ipairs(m.PrimaryPart:GetChildren()) do
		if at:GetAttribute("Kind") == "sign" then
			POI.sign(m.PrimaryPart, at, SIGN_GREEN, SIGN_WHITE, ("東京 TOKYO   %d km"):format(remTokyo), ("休憩所 REST STOP   %.1f km"):format(remWs))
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
					POI.sign(m.PrimaryPart, at, Color3.fromRGB(30, 30, 30), Color3.fromRGB(222, 186, 96), "旭川駅  ASAHIKAWA")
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

]==]

return function(src)
	local log = {}
	src = rep(src, 'local WardDecay = tryModule("WardDecayKit")', 'local Land = require(ServerStorage:WaitForChild("HighwayLand"))\nlocal WardDecay = tryModule("WardDecayKit")', log, "land")
	src = cut(src, "-- Continuous Realistic Japanese W-Beam Steel Expressway Guardrail", "---------------------------------------------------------------------------\n-- 10 km Fortified Safe Shrine Waystation", ROADSIDE, log, "roadside")
	-- rest stop: land, pad, tunnel
	src = cut(src, "	-- Surrounding forest ridge framing around the Waystation", "	-- Entry & Perimeter Castle Fortifications", [==[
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

]==], log, "ws land")
	src = cut(src, '	makePart(model, "HelipadDeck"', "	-- Warm safe-haven PointLights", '	groundPlace("HK_Helipad", padPos.X, G, padPos.Z, math.pi, model)\n\n', log, "helipad")
	src = cut(src, "	-- Closed Barrier Gate blocking the Fog Tunnel", "	-- Invisible Re-Origin trigger volume", [==[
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
	local tf = makePart(model, "TunnelFloor", Vector3.new(Cfg.ROAD_WIDTH + 14, 2, 98), CFrame.new(0, G - 1, tunnelZ), Enum.Material.Asphalt, ASPHALT, true)
	POI.topTexture(tf, ROAD_TEX[1], Cfg.ROAD_WIDTH, 48, 0, 0)
	makePart(model, "TunnelEnd", Vector3.new(64, 30, 2), CFrame.new(0, G + 14, tunnelZ - 47), Enum.Material.Rock, Color3.fromRGB(8, 8, 9), true)

]==], log, "tunnel")
	src = rep(src, 'CFrame.new(0, G + 0.04, zCenter), Enum.Material.Asphalt, ASPHALT, true)', 'CFrame.new(0, G + 0.04, zCenter), Enum.Material.Asphalt, Color3.fromRGB(62, 64, 68), true)\n	POI.topTexture(model.ThroughRoad, ROAD_TEX[2], Cfg.ROAD_WIDTH, 48)\n	POI.topTexture(model.PlazaSlab, "rbxassetid://132964966555693", 48, 48)', log, "ws road")
	src = rep(src, 'groundPlace("LK_VendingMachine", -36, G, zCenter + 8, math.rad(90), model)', 'groundPlace("LK_VendingMachine", 38, G, zCenter - 2, math.rad(-90), model)', log, "ws vending")
	-- ordinary chunk: rails and paint
	src = cut(src, '		makePart(chunk, "EdgeLine"', "	-- 2. Overhead Streetlamps", [==[
		local sh = chunk:FindFirstChild("Shoulder" .. (s > 0 and "R" or "L"))
		if s < 0 then sh.CFrame *= CFrame.Angles(0, math.pi, 0) end -- the dirt gathers at the outside
		POI.topTexture(sh, SHOULDER_TEX, 16, 48)
		buildGuardrail(chunk, s, zCenter, G, poiSide == s and lot.half - 8 or nil)
	end

]==], log, "rails")
	src = rep(src, 'makePart(chunk, "RoadDeck", Vector3.new(Cfg.ROAD_WIDTH, 2, len), CFrame.new(0, G - 1, zCenter), Enum.Material.Asphalt, ASPHALT, true)',
		'local deck = makePart(chunk, "RoadDeck", Vector3.new(Cfg.ROAD_WIDTH, 2, len), CFrame.new(0, G - 1, zCenter), Enum.Material.Asphalt, Color3.fromRGB(62, 64, 68), true)\n	POI.topTexture(deck, ROAD_TEX[idx % 2 + 1], Cfg.ROAD_WIDTH, 48)', log, "deck")
	src = rep(src, 'makePart(chunk, "Shoulder", ', 'makePart(chunk, "Shoulder" .. (s > 0 and "R" or "L"), ', log, "shoulder name")
	src = rep(src, "	-- 1. Four-lane Flush Japanese Expressway Deck", [==[
	local lot = poiSide ~= 0 and POI.lot(chosenPoiKey) or nil
	local bridgeZ = (idx % 6 == 2) and zCenter - 70 or nil
	Land.begin(idx, zCenter, biome, kmOffset, { [poiSide ~= 0 and poiSide or 2] = lot }, { bridgeZ = bridgeZ })
	chunk:SetAttribute("BridgeZ", bridgeZ)
	if idx == 0 then -- what you see through the gate behind you
		Land.begin(-1, Cfg.CHUNK_LEN, biome, kmOffset, {})
		Land.write(-1, true)
		POI.topTexture(makePart(chunk, "RoadBehind", Vector3.new(Cfg.ROAD_WIDTH + Cfg.SHOULDER_WIDTH * 2, 2, len), CFrame.new(0, G - 1, Cfg.CHUNK_LEN), Enum.Material.Asphalt, Color3.fromRGB(62, 64, 68), true), SHOULDER_TEX, 48, 48)
	end
	if booted then task.spawn(Land.write, idx) else Land.write(idx, true) end

	-- 1. Four-lane Flush Japanese Expressway Deck]==], log, "land begin")
	src = rep(src, "		if poiSide ~= lSide or math.abs(zOff) > 55 then", "		if poiSide ~= lSide then", log, "lamps")
	src = cut(src, "	if idx > 0 and idx % 5 == 0 then\n		buildOverpassBridge", "	if idx > 0 and idx % 8 == 0 then", "	if bridgeZ then buildOverpassBridge(chunk, bridgeZ, G) end\n	if idx == maxChunkIdx - 1 then\n		local toll = groundPlace(\"HK_TollGate\", 0, G, zCenter - 84, math.pi, chunk)\n		local names = { \"ETC\", \"一般 ALL CARS\", \"ETC\" }\n		for i, at in ipairs(toll and toll.PrimaryPart:GetChildren() or {}) do\n			if at:GetAttribute(\"Kind\") == \"sign\" then POI.sign(toll.PrimaryPart, at, SIGN_GREEN, SIGN_WHITE, table.remove(names, 1) or \"ETC\") end\n		end\n	end\n", log, "overpass")
	src = rep(src, "	dressBiomeFlank(chunk, -1, zCenter, poiSide == -1, biome, G)\n	dressBiomeFlank(chunk, 1, zCenter, poiSide == 1, biome, G)", "	dressFlank(chunk, -1, zCenter, poiSide == -1 and lot or nil, biome, G)\n	dressFlank(chunk, 1, zCenter, poiSide == 1 and lot or nil, biome, G)", log, "flanks")
	src = cut(src, "	if idx >= 2 and rng:NextNumber() < 0.52 then", "	-- 6. Build 100%", "	if idx >= 2 and idx < maxChunkIdx - 1 then placeWrecks(chunk, idx, zCenter, G, poiSide) end\n\n", log, "wrecks")
	src = rep(src, "local isReorigining = false\n", "local isReorigining = false\nlocal booted = false -- the first chunks are built at once, later ones write their land in slices\n", log, "booted")
	src = rep(src, "	clearAllChunks()\n	for i = 0, Cfg.STREAM_AHEAD do\n		buildChunk(i)\n	end", "	clearAllChunks()\n	Land.clearAll()\n	booted = false\n	buildChunk(0) -- the road under the truck first, in one go, or it falls through\n	buildChunk(1)\n	booted = true", log, "reorigin")
	src = rep(src, "	onReorigin:Fire(kmOffset, legIndex", "	for i = 2, Cfg.STREAM_AHEAD do\n		buildChunk(i)\n		task.wait()\n	end\n\n	onReorigin:Fire(kmOffset, legIndex", log, "reorigin rest")
	src = rep(src, "for i = 0, Cfg.STREAM_AHEAD do\n	buildChunk(i)\nend", "Land.clearAll()\nfor i = 0, Cfg.STREAM_AHEAD do\n	buildChunk(i)\n	task.wait()\nend\nbooted = true", log, "boot")
	src = rep(src, "			activeChunks[idx] = nil\n			cleanupChunkArtifacts(tag)\n		end\n	end\nend)", "			activeChunks[idx] = nil\n			cleanupChunkArtifacts(tag)\n			Land.clear(idx)\n			if idx == 0 then Land.clear(-1) end\n		end\n	end\nend)", log, "land clear")
	-- one new chunk per beat, so the server never builds two at once
	src = rep(src, "		if not activeChunks[i] then\n			buildChunk(i)\n		end", "		if not activeChunks[i] then\n			buildChunk(i)\n			break\n		end", log, "one per beat")
	return src, log
end
