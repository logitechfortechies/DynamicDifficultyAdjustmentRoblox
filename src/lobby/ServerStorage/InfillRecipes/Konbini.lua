--!nocheck
-- Hoshi Mart (lot 10): the konbini the JGSDF used as a ration point. Still lit. Walk-in.
return function(K)
	local C, M = K.C, K.M
	local rgb = Color3.fromRGB
	local W, D = 32, 28
	local b = K.new("Konbini_HoshiMart", { center = Vector3.new(281, 0, 256), face = Vector3.new(-1, 0, 0), W = W + 4, D = D + 30 })
	local R = { -W / 2, W / 2, -D / 2, D / 2 }
	local RS = { R[1], R[2], R[3] + 1, R[4] - 1 }
	local IN = { R[1] + 1, R[2] - 1, R[3] + 1, R[4] - 1 }
	local L1, CEIL, TOP = 0.5, 12.5, 15
	local teal, yellow = rgb(0, 128, 136), rgb(250, 200, 30)
	local wallCol = rgb(232, 230, 222)
	b:plinth({ R[1] - 1, R[2] + 1, R[3] - 1, R[4] + 1 }, L1)
	b:facade({ face = "front", rect = R, y0 = L1, y1 = TOP, col = wallCol, mat = M.SmoothPlastic, cols = { { 1, 12 }, { 12.6, 18.6 }, { 19.2, 31 } }, rows = { { 1.2, 10.4 } },
		cell = function(ci) if ci == 2 then return "glassdoor", L1, L1 + 9.9 end return "shop" end })
	b:facade({ face = "right", rect = RS, y0 = L1, y1 = TOP, col = wallCol, mat = M.SmoothPlastic, cols = { { 2, 16 } }, rows = { { 1.2, 10.4 } }, cell = function() return "shop" end })
	b:wall("left", RS, L1, TOP, 1, wallCol, M.SmoothPlastic)
	b:facade({ face = "back", rect = R, y0 = L1, y1 = TOP, col = wallCol, mat = M.SmoothPlastic, cols = { { 24, 28 } }, rows = { { L1, L1 + 8.8 } }, cell = function() return "door" end })
	b:slab(IN, CEIL + 1, 1, C.darkConc)
	b:coping(R, TOP, C.alu)
	b:rooftop(IN, CEIL + 1, { tank = false, ac = 4, antenna = false })
	-- brand band: teal lightbox with a yellow stripe
	local fcf = b:faceCF("front", R)
	b:sign(W + 1, 3.2, fcf * CFrame.new(W / 2, 12.6, 0.45), { { text = "★ ほしマート   HOSHI MART", color = C.white } }, { bg = teal, depth = 0.6, glow = true, panel = teal, brightness = 1.1, name = "BrandBand" })
	b:box(Vector3.new(W + 1, 0.6, 0.65), fcf * CFrame.new(W / 2, 10.7, 0.45), yellow, M.Neon, { name = "BrandStripe", group = "Signs", shadow = false })
	local rcf = b:faceCF("right", RS)
	b:sign(D - 2, 3.2, rcf * CFrame.new((D - 2) / 2, 12.6, 0.45), { { text = "★ HOSHI MART   24H", color = C.white } }, { bg = teal, depth = 0.6, glow = true, panel = teal, brightness = 1.1, name = "BrandBandSide" })
	-- window notices
	b:sign(4, 5, fcf * CFrame.new(5, 6, -0.45), { { text = "臨時配給所", h = 1.2, color = rgb(170, 20, 20) }, { text = "FOOD RATIONS", h = 0.8 }, { text = "10:00–12:00", h = 0.8 }, { text = "陸上自衛隊", h = 0.7 } },
		{ bg = C.white, depth = 0.05, collide = false, name = "RationNotice" })
	b:sign(3.4, 3.4, fcf * CFrame.new(27, 7, -0.45), { { text = "一人一点まで", h = 1, color = C.black }, { text = "ONE PER PERSON", h = 0.8 } }, { bg = rgb(255, 240, 160), depth = 0.05, collide = false, name = "Notice" })
	-- interior
	local F = L1 + 0.2
	b:aabb(IN[1], L1, IN[3], IN[2], F, IN[4], rgb(228, 228, 224), M.CeramicTiles, { name = "Floor", group = "Interior" })
	b:slab(IN, CEIL, 0.6, rgb(236, 236, 232), M.SmoothPlastic, { name = "Ceiling", group = "Interior" })
	-- counter along the south wall, cigarettes behind it
	b:desk(CFrame.new(-12, F, -1) * CFrame.Angles(0, math.pi / 2, 0), 12, 2.8, 3.6, rgb(236, 236, 230), { solid = true, mat = M.SmoothPlastic, baseCol = teal })
	b:box(Vector3.new(1.6, 1.4, 1.4), CFrame.new(-12, F + 4.3, -3), C.black, M.SmoothPlastic, { name = "Register", group = "Interior" })
	b:shelf(CFrame.new(-14.6, F, -1) * CFrame.Angles(0, -math.pi / 2, 0), 10, 7, 1, { levels = 6, empty = 0.5, palette = { C.white, rgb(30, 60, 140), rgb(200, 30, 30), rgb(220, 200, 60) } })
	-- drinks fridge along the back wall
	local fr = CFrame.new(1, F, 11.8)
	b:shelf(fr, 22, 8, 2, { levels = 4, empty = 0.35, palette = { rgb(230, 60, 40), rgb(40, 140, 220), rgb(250, 230, 120), rgb(90, 180, 90), rgb(240, 240, 240), rgb(120, 70, 40) } })
	b:box(Vector3.new(22, 8, 0.2), fr * CFrame.new(0, 4, -1.2), rgb(190, 220, 230), M.Glass, { name = "FridgeGlass", group = "Interior", transp = 0.55 })
	for i = 0, 5 do b:box(Vector3.new(0.3, 8, 0.4), fr * CFrame.new(-11 + i * 4.4, 4, -1.2), C.alu, M.Metal, { name = "FridgeMullion", group = "Interior" }) end
	b:box(Vector3.new(22, 0.4, 0.4), fr * CFrame.new(0, 8.3, -1), rgb(220, 240, 255), M.Neon, { name = "FridgeLight", group = "Lights", shadow = false })
	-- aisle islands (two double-sided runs), one knocked over
	for i, z in ipairs({ -5.7, 3.3 }) do
		for _, s in ipairs({ -1, 1 }) do
			local cf = CFrame.new(0.5, F, z + s * 1.25) * CFrame.Angles(0, s > 0 and math.pi or 0, 0)
			if i == 2 and s > 0 then
				cf = CFrame.new(0.5, F, z + 1.4) * CFrame.Angles(0, 0.15, 0) * CFrame.Angles(math.rad(80), 0, 0) * CFrame.new(0, -1.1, 0)
			end
			b:shelf(cf, 11, 5.4, 2.2, { levels = 3, empty = 0.45 })
		end
	end
	-- magazine rack under the front window, copier, ATM
	b:shelf(CFrame.new(9, F, -12.2) * CFrame.Angles(0, math.pi, 0), 8, 3.2, 1.4, { levels = 2, empty = 0.3, palette = { rgb(240, 80, 120), rgb(80, 160, 230), rgb(250, 220, 90), C.white } })
	b:box(Vector3.new(3, 4, 2.4), CFrame.new(-8, F + 2, -11.6), rgb(220, 220, 214), M.SmoothPlastic, { name = "Copier", group = "Interior" })
	b:box(Vector3.new(2.6, 5.4, 2), CFrame.new(13.3, F + 2.7, 10.5), rgb(200, 204, 210), M.SmoothPlastic, { name = "ATM", group = "Interior" })
	b:box(Vector3.new(1.6, 1.2, 0.1), CFrame.new(13.3, F + 4, 9.45), rgb(120, 220, 160), M.Neon, { name = "ATMScreen", group = "Interior", shadow = false, collide = false })
	for i = 0, 5 do b:box(Vector3.new(2.6, 2, 2), CFrame.new(-9 + (i % 3) * 2.7, F + 1 + math.floor(i / 3) * 2.05, 9.2), C.jgsdf, M.Cardboard, { name = "RationBox", group = "Interior" }) end
	for _, x in ipairs({ -8, 1, 10 }) do b:ceilingLamp(Vector3.new(x, CEIL - 0.75, -1.5), 8, { off = x == 10 }) end
	b:light(Vector3.new(0, CEIL - 2, 0), { brightness = 0.9, range = 26, color = rgb(235, 245, 255) })
	-- forecourt: parking lines, wheel stops, bins, freezer, pole sign
	for i = 0, 4 do
		local u = 2 + i * 7
		b:box(Vector3.new(0.35, 0.06, 9), fcf * CFrame.new(u, 0.03, 10), C.white, M.SmoothPlastic, { name = "BayLine", group = "Detail", collide = false, shadow = false })
		if i < 4 then b:box(Vector3.new(4, 0.5, 0.8), fcf * CFrame.new(u + 3.5, 0.25, 6.5), rgb(200, 200, 196), M.Concrete, { name = "WheelStop", group = "Detail" }) end
	end
	for i, col in ipairs({ rgb(60, 120, 200), rgb(60, 160, 80), rgb(220, 140, 40) }) do
		b:box(Vector3.new(1.8, 3.2, 1.8), fcf * CFrame.new(1.5 + i * 2.1, 1.6 + 0.1, 1.4), col, M.SmoothPlastic, { name = "Bin", group = "Detail" })
	end
	b:box(Vector3.new(5, 3.2, 2.4), fcf * CFrame.new(23, 1.7, 1.8), C.white, M.SmoothPlastic, { name = "IceFreezer", group = "Detail" })
	local pole = fcf * CFrame.new(-2, 0, 15)
	b:vcyl(18, 0.8, pole.Position, C.alu, M.Metal, { name = "SignPole", group = "Signs" })
	b:sign(7, 4.4, pole * CFrame.new(0, 20, 0), { { text = "★", h = 1.2, color = yellow }, { text = "HOSHI MART", h = 0.8, color = C.white } }, { bg = teal, depth = 1.2, glow = true, panel = teal, both = true, name = "PoleSign" })
	return b:done({ Lot = 10, Lore = "Konbini that became the JGSDF ration point; still on mains power" })
end
