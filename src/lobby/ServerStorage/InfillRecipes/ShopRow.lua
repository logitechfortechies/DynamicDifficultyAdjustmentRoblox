--!nocheck
-- Shotengai row (lot 6): four shop-houses facing east onto the lane along the compound fence.
-- North to south: Kissa Maron (cafe), Ramen Ryu (walk-in), Drug Shimokawa (shuttered), Shimokawa Fudosan.
return function(K)
	local C, M = K.C, K.M
	local rgb = Color3.fromRGB
	local b = K.new("ShopRow_Shotengai", { center = Vector3.new(140, 0, 371), face = Vector3.new(1, 0, 0), W = 106, D = 30, y = -1 })
	b:plinth({ -54, 54, -16, 16 }, 0.5)
	local specs = {
		{ name = "Maron", floors = 2, col = rgb(150, 104, 80), mat = M.Brick, upCol = rgb(150, 104, 80), set = 0 },
		{ name = "Ramen", floors = 2, col = rgb(60, 44, 34), mat = M.Wood, upCol = rgb(224, 214, 190), set = 1.5 },
		{ name = "Drug", floors = 3, col = rgb(200, 204, 206), mat = M.CeramicTiles, upCol = rgb(200, 204, 206), set = 0 },
		{ name = "Fudosan", floors = 2, col = rgb(214, 206, 186), mat = M.Plaster, upCol = rgb(214, 206, 186), set = 1 },
	}
	local GH, UH = 13, 11
	for i, s in ipairs(specs) do
		-- local +x runs south; shop i spans its own slice of the row
		local xa = 53 - i * 26.5 + 1.5
		local xb = xa + 25
		local R = { xa, xb, -15 + s.set, 15 }
		local RS = { R[1], R[2], R[3] + 1, R[4] - 1 }
		local IN = { R[1] + 1, R[2] - 1, R[3] + 1, R[4] - 1 }
		local L2 = 0.5 + GH
		local ROOF = L2 + UH * (s.floors - 1)
		local TOP = ROOF + 2
		local fcf = b:faceCF("front", R)
		-- ground floor front
		local gcell, gcols
		if s.name == "Ramen" then
			gcols = { { 2, 10 }, { 11, 16.5 }, { 17.5, 23 } }
			gcell = function(ci) if ci == 2 then return "open", 0.5, 9.5 end return "shop" end
		elseif s.name == "Drug" then
			gcols = { { 1.5, 23.5 } }
			gcell = function() return "shutter", 0.5, 10.5 end
		else
			gcols = { { 1.5, 15 }, { 16, 21 } }
			gcell = function(ci) if ci == 2 then return "door", 0.5, 9 end return "shop", 1.2, 10 end
		end
		b:facade({ face = "front", rect = R, y0 = 0.5, y1 = L2, col = s.col, mat = s.mat, cols = gcols, rows = { { 1.2, 10 } }, cell = gcell, doorCol = rgb(110, 80, 56) })
		if s.floors > 1 then
			b:facade({ face = "front", rect = R, y0 = L2, y1 = TOP, col = s.upCol, mat = s.mat == M.Wood and M.Plaster or s.mat, cols = K.cols(25, 3, 4.4), rows = K.rows(L2, UH, s.floors - 1, 2.6, 5.4),
				cell = function() return b:pick({ win = 5, curtain = 3, lit = 1 }) end })
		end
		b:wall("back", R, 0.5, TOP, 1, s.upCol, M.Concrete)
		b:wall("left", RS, 0.5, TOP, 1, s.upCol, M.Concrete)
		b:wall("right", RS, 0.5, TOP, 1, s.upCol, M.Concrete)
		b:slab(IN, ROOF, 1, C.darkConc)
		b:coping(R, TOP, C.alu)
		b:rooftop(IN, ROOF, { tank = i == 3, ac = 2, antenna = i ~= 2, antennaH = 8 })
		b:band("front", R, L2 - 0.3, 0.6, 0.4, C.alu, M.Metal)
		-- AC units hung on the upper facade
		b:box(Vector3.new(3.2, 2.4, 1.3), fcf * CFrame.new(20.5, L2 + 1.6, 0.75), C.offWhite, M.SmoothPlastic, { name = "ACUnit", group = "Detail" })
		if s.name == "Maron" then
			b:ramp(Vector3.new((xa + xb) / 2, 10.6, R[3] + 0.5), Vector3.new((xa + xb) / 2, 9, R[3] - 4), 24, rgb(170, 40, 40), M.Fabric, { name = "Awning", t = 0.25, group = "Detail" })
			b:sign(20, 2.4, fcf * CFrame.new(12.5, L2 - 1.6, 0.35), { { text = "喫茶 マロン   KISSA MARON", color = rgb(250, 236, 200) } }, { bg = rgb(70, 40, 30), depth = 0.4, name = "ShopSign" })
			b:sign(3, 3.4, fcf * CFrame.new(18.5, 6.2, -0.45), { { text = "準備中", h = 1.2, color = rgb(160, 20, 20) }, { text = "CLOSED", h = 0.7 } }, { bg = C.white, depth = 0.05, collide = false, name = "Notice" })
		elseif s.name == "Ramen" then
			b:sign(22, 2.6, fcf * CFrame.new(12.5, L2 - 1.6, 0.35), { { text = "ラーメン 龍   RAMEN RYU", color = rgb(250, 230, 120) } }, { bg = rgb(150, 20, 20), depth = 0.4, glow = true, panel = rgb(150, 20, 20), brightness = 0.9, name = "ShopSign" })
			for k, t in ipairs({ "ラ", "龍", "麺" }) do
				b:sign(1.7, 2.8, fcf * CFrame.new(11.9 + (k - 2) * 1.8, 8.1, 0.15), { { text = t, color = C.white } }, { bg = C.navy, mat = M.Fabric, depth = 0.05, collide = false, name = "Noren" })
			end
			for _, u in ipairs({ 9.5, 18.5 }) do
				b:box(Vector3.new(1.6, 2.2, 1.6), fcf * CFrame.new(u, 10.4, 1.2), rgb(220, 40, 30), M.Neon, { name = "Chochin", group = "Lights", shape = Enum.PartType.Ball, collide = false, shadow = false })
			end
			-- walk-in counter
			local F = 0.7
			b:aabb(IN[1], 0.5, IN[3], IN[2], F, IN[4], rgb(120, 100, 80), M.WoodPlanks, { name = "Floor", group = "Interior" })
			b:slab(IN, L2, 0.8, rgb(90, 70, 50), M.Wood, { name = "Ceiling", group = "Interior" })
			local mx = (xa + xb) / 2
			b:desk(CFrame.new(mx, F, 4), 20, 2.4, 3.6, rgb(150, 110, 70), { solid = true })
			for k = -2, 2 do b:vcyl(2.4, 1.4, Vector3.new(mx + k * 3.6, F, 1.6), rgb(150, 30, 30), M.Fabric, { name = "Stool", group = "Interior" }) end
			b:shelf(CFrame.new(mx, F, 12.8), 20, 6, 1.6, { levels = 3, empty = 0.3, palette = { C.white, rgb(200, 60, 40), rgb(240, 220, 160), rgb(40, 40, 40) } })
			b:sign(14, 2.2, CFrame.new(mx, L2 - 2.4, 13.4) * CFrame.Angles(0, math.pi, 0), { { text = "ラーメン 700円 · 餃子 400円 · ビール 500円", color = C.black } }, { bg = rgb(244, 232, 200), mat = M.Wood, depth = 0.1, collide = false, name = "Menu" })
			for k = 1, 4 do b:vcyl(0.9, 1.6, Vector3.new(mx + b.rng:NextNumber(-8, 8), F + 3.8, 4 + b.rng:NextNumber(-0.6, 0.6)), C.white, M.SmoothPlastic, { name = "Bowl", group = "Interior", collide = false, shadow = false }) end
			b:light(Vector3.new(mx, L2 - 2, 2), { brightness = 0.6, range = 18, color = rgb(255, 200, 140) })
		elseif s.name == "Drug" then
			b:sign(22, 2.6, fcf * CFrame.new(12.5, L2 - 1.6, 0.35), { { text = "ドラッグ しもかわ   DRUG SHIMOKAWA", color = C.white } }, { bg = rgb(20, 100, 190), depth = 0.4, name = "ShopSign" })
			b:sign(18, 3, fcf * CFrame.new(12.5, 6, 0.05), { { text = "略奪禁止 — 薬は空", h = 1.2, color = rgb(190, 20, 20) }, { text = "NO LOOTING · NO MEDS INSIDE", h = 0.8, color = rgb(20, 20, 20) } },
				{ bg = C.shutter, mat = M.Metal, depth = 0.05, collide = false, font = Enum.Font.PermanentMarker, name = "ShutterGraffiti" })
			b:bladeSign("front", R, 2.2, L2 + 1, ROOF - 1, 3.4, { { text = "ドラッグ", vertical = true, color = C.white } }, { bg = rgb(20, 100, 190), glow = true, panel = rgb(20, 100, 190), brightness = 0.8, name = "BladeSign" })
		else
			b:sign(20, 2.4, fcf * CFrame.new(12.5, L2 - 1.6, 0.35), { { text = "下川不動産   SHIMOKAWA REAL ESTATE", color = C.navy } }, { bg = C.white, depth = 0.4, name = "ShopSign" })
			for r = 0, 1 do for c = 0, 3 do
				b:sign(2.6, 3.2, fcf * CFrame.new(3.4 + c * 3.1, 3.4 + r * 3.6, -0.45), { { text = ({ "1K", "2LDK", "3DK", "1R" })[c + 1], h = 1, color = rgb(190, 20, 20) }, { text = "¥" .. tostring(48 + c * 9 + r * 4) .. ",000", h = 0.8 } },
					{ bg = C.white, depth = 0.04, collide = false, name = "Listing" })
			end end
		end
	end
	return b:done({ Lot = 6, Lore = "Neighbourhood shopping street left as it was the day the ward was sealed" })
end
