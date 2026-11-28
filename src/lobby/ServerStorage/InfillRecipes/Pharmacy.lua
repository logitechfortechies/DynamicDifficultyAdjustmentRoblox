--!nocheck
-- Shimokawa Pharmacy (lot 14): dispensing pharmacy next to the hospital. Ground floor enterable.
return function(K)
	local C, M = K.C, K.M
	local rgb = Color3.fromRGB
	local W, D = 26, 34
	local b = K.new("Pharmacy_Shimokawa", { center = Vector3.new(104, 0, -284), face = Vector3.new(0, 0, 1), W = W + 4, D = D + 10 })
	local R = { -W / 2, W / 2, -D / 2, D / 2 }
	local RS = { R[1], R[2], R[3] + 1, R[4] - 1 }
	local IN = { R[1] + 1, R[2] - 1, R[3] + 1, R[4] - 1 }
	local L1, L2, ROOF = 0.5, 15.5, 27.5
	local TOP = ROOF + 2.5
	local wallCol = rgb(226, 222, 210)
	b:plinth({ R[1] - 1, R[2] + 1, R[3] - 1, R[4] + 1 }, L1)
	b:facade({ face = "front", rect = R, y0 = L1, y1 = L2, col = rgb(200, 204, 200), mat = M.CeramicTiles,
		cols = { { 1.5, 10.5 }, { 11, 16 }, { 16.5, 24.5 } }, rows = { { 1.4, 11.5 } },
		cell = function(ci) if ci == 2 then return "glassdoor", L1, L1 + 9.8 end return "shop" end })
	b:facade({ face = "left", rect = RS, y0 = L1, y1 = L2, col = rgb(200, 204, 200), mat = M.CeramicTiles, cols = { { 4, 14 } }, rows = { { 4, 11 } }, cell = function() return "shop" end })
	b:facade({ face = "right", rect = RS, y0 = L1, y1 = L2, col = rgb(200, 204, 200), mat = M.CeramicTiles, cols = { { 22, 27 } }, rows = { { L1, L1 + 9 } }, cell = function() return "door" end })
	b:facade({ face = "back", rect = R, y0 = L1, y1 = L2, col = rgb(200, 204, 200), mat = M.CeramicTiles, cols = { { 9, 17 } }, rows = { { 5, 9 } } })
	local rows = { { L2 + 3, L2 + 9 } }
	local function up(ci) return b:pick({ win = 5, curtain = 2, cold = 1 }) end
	b:facade({ face = "front", rect = R, y0 = L2, y1 = TOP, col = wallCol, mat = M.Plaster, cols = K.cols(W, 3, 5), rows = rows, cell = up })
	b:facade({ face = "back", rect = R, y0 = L2, y1 = TOP, col = wallCol, mat = M.Plaster, cols = K.cols(W, 2, 4), rows = rows, sill = false, cell = up })
	for _, f in ipairs({ "left", "right" }) do
		b:facade({ face = f, rect = RS, y0 = L2, y1 = TOP, col = wallCol, mat = M.Plaster, cols = K.cols(D - 2, 3, 4.5, 2), rows = rows, sill = false, cell = up })
	end
	b:slab(IN, ROOF, 1, C.darkConc)
	b:coping(R, TOP, C.alu)
	b:rooftop(IN, ROOF, { tank = false, ac = 3, antenna = false })
	-- fascia sign band and the round 薬 blade sign
	local fcf = b:faceCF("front", R)
	b:sign(W + 1, 2.6, fcf * CFrame.new(W / 2, L2 - 1.2, 0.5), { { text = "調剤薬局  下川ファーマシー", h = 1.2, color = C.white }, { text = "SHIMOKAWA PHARMACY · 処方せん受付", h = 0.7, color = C.white } },
		{ bg = rgb(40, 130, 90), depth = 0.6, glow = true, panel = rgb(40, 130, 90), brightness = 0.9, name = "PharmacySign" })
	local disc = b:hcyl(0.6, 5, fcf * CFrame.new(1.5, L2 + 7, 3.4), C.white, M.SmoothPlastic, { name = "KusuriSign", group = "Signs" })
	for _, f in ipairs({ Enum.NormalId.Left, Enum.NormalId.Right }) do K.text(disc, f, { { text = "薬", color = rgb(40, 130, 90) } }, { glow = true, panel = nil }) end
	b:box(Vector3.new(0.3, 0.3, 2.2), fcf * CFrame.new(1.5, L2 + 7, 1.1), C.steel, M.Metal, { name = "Bracket", group = "Signs" })
	-- notices taped to the glass
	b:sign(3.2, 4, fcf * CFrame.new(5, 6.5, -0.45), { { text = "在庫なし", h = 1.2, color = rgb(180, 20, 20) }, { text = "OUT OF STOCK", h = 0.7 }, { text = "解熱剤・抗生物質", h = 0.7 } },
		{ bg = C.white, depth = 0.05, collide = false, font = Enum.Font.PermanentMarker, name = "Notice" })
	b:sign(3.2, 4, fcf * CFrame.new(21, 6, -0.45), { { text = "臨時休業", h = 1.2, color = C.black }, { text = "CLOSED", h = 0.7 }, { text = "自衛隊の指示による", h = 0.6 } },
		{ bg = rgb(250, 240, 200), depth = 0.05, collide = false, name = "Notice" })
	-- interior: dispensary counter, medicine shelves, waiting bench, looted boxes
	local F = L1 + 0.2
	b:aabb(IN[1], L1, IN[3], IN[2], F, IN[4], rgb(214, 214, 208), M.CeramicTiles, { name = "Floor", group = "Interior" })
	b:slab(IN, L2, 1, C.offWhite, M.SmoothPlastic, { name = "Ceiling", group = "Interior" })
	b:desk(CFrame.new(0, F, 6), 20, 2.6, 3.6, C.offWhite, { solid = true, mat = M.SmoothPlastic, baseCol = rgb(150, 190, 170) })
	local medPal = { C.white, rgb(220, 230, 240), rgb(120, 180, 140), rgb(90, 140, 200), rgb(240, 220, 200) }
	for _, x in ipairs({ -6.5, 6.5 }) do
		b:shelf(CFrame.new(x, F, 13.6), 11, 9, 2.4, { palette = medPal, levels = 5, empty = 0.45 })
	end
	b:shelf(CFrame.new(-8, F, -6) * CFrame.Angles(0, -math.pi / 2, 0), 9, 6, 2.4, { palette = medPal, levels = 3, empty = 0.6 })
	b:box(Vector3.new(9, 0.5, 1.8), CFrame.new(8, F + 1.9, -11), rgb(80, 120, 150), M.SmoothPlastic, { name = "Bench", group = "Interior" })
	b:box(Vector3.new(9, 1.9, 0.5), CFrame.new(8, F + 0.95, -11), C.steel, M.Metal, { name = "BenchBase", group = "Interior" })
	for i = 1, 9 do
		b:box(Vector3.new(b.rng:NextNumber(0.6, 1.4), 0.5, b.rng:NextNumber(0.8, 1.6)), CFrame.new(b.rng:NextNumber(-10, 10), F + 0.25, b.rng:NextNumber(-6, 4)) * CFrame.Angles(0, b.rng:NextNumber(0, 6.28), 0),
			medPal[b.rng:NextInteger(1, #medPal)], M.SmoothPlastic, { name = "DroppedBox", group = "Interior", collide = false, shadow = false })
	end
	b:sign(10, 1.4, CFrame.new(0, L2 - 3, 9.8) * CFrame.Angles(0, math.pi, 0), { { text = "お薬お渡し口   DISPENSING", color = C.white } }, { bg = rgb(40, 130, 90), depth = 0.15, collide = false, name = "CounterSign" })
	for _, x in ipairs({ -6, 6 }) do b:ceilingLamp(Vector3.new(x, L2 - 1.15, 0), 5, { off = x > 0 }) end
	b:light(Vector3.new(0, L2 - 3, 0), { brightness = 0.5, range = 22, color = rgb(225, 240, 235) })
	return b:done({ Lot = 14, Lore = "Dispensing pharmacy beside the hospital; stripped of fever meds and antibiotics" })
end
