-- WardBuilder (edit-time): lays out the rebuilt districts of the Yomikawa Ward with the
-- Blender kit (ServerStorage.WardKit). Nov 17 2026.
--   local WB = require(game.ServerStorage.WardBuilder:Clone())
--   WB.district("Hoshizora")   -- east neon shopping district (x 205..422, z -164..130)
--   WB.district("Sakuragaoka") -- south-east residential quarter (x 160..422, z 270..522)
--   WB.arcade() / WB.wires() / WB.relocate()
-- Everything goes into workspace.WardDistricts.<District>; rebuilding a district replaces it.
-- Ground level of both districts is G = 3 (terrain Pavement); roads are Parts on top.

local WK = require(script.Parent.WardKit)
local CollectionService = game:GetService("CollectionService")

local WB = {}
WB.G = 3

local M = Enum.Material
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

local ROAD = rgb(46, 46, 50)
local WALK = rgb(126, 78, 66)
local KERB = rgb(170, 168, 160)
local LINE = rgb(222, 222, 214)

function WB.root(name)
	local r = workspace:FindFirstChild("WardDistricts")
	if not r then
		r = Instance.new("Folder")
		r.Name = "WardDistricts"
		r.Parent = workspace
	end
	if not name then return r end
	local d = r:FindFirstChild(name)
	if not d then
		d = Instance.new("Folder")
		d.Name = name
		d.Parent = r
	end
	return d
end

local function sub(parent, name)
	local f = parent:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent
	end
	return f
end

function WB.slab(parent, name, cx, cz, sx, sz, top, thick, mat, col, collide)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = Vector3.new(sx, thick, sz)
	p.CFrame = CFrame.new(cx, top - thick / 2, cz)
	p.Material = mat
	p.Color = col
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = collide ~= false
	p.CastShadow = false
	p.Parent = parent
	return p
end

-- a street: asphalt + red-brick sidewalks + kerbs + markings. axis "x" runs east-west at z = c,
-- axis "z" runs north-south at x = c. a..b = extent along the axis. road = carriageway width.
function WB.street(parent, axis, c, a, b, road, walk, opts)
	opts = opts or {}
	local G = WB.G
	local f = sub(parent, "Streets")
	local len = b - a
	local mid = (a + b) / 2
	local function S(name, along, across, alen, aw, top, thick, mat, col, collide)
		if axis == "x" then
			return WB.slab(f, name, along, c + across, alen, aw, top, thick, mat, col, collide)
		end
		return WB.slab(f, name, c + across, along, aw, alen, top, thick, mat, col, collide)
	end
	S("Road", mid, 0, len, road, G + 0.05, 1.2, opts.mat or M.Asphalt, opts.col or ROAD)
	if walk > 0 then
		for _, s in ipairs({ -1, 1 }) do
			if not (opts.noWalk and opts.noWalk[s]) then
				-- sidewalk pieces between cuts (lane mouths)
				local cuts = (opts.cuts and opts.cuts[s]) or {}
				table.sort(cuts, function(u, v) return u[1] < v[1] end)
				local segs, p = {}, a
				for _, cu in ipairs(cuts) do
					if cu[1] > p then table.insert(segs, { p, cu[1] }) end
					p = math.max(p, cu[2])
				end
				if p < b then table.insert(segs, { p, b }) end
				for _, sg in ipairs(segs) do
					local l2, m2 = sg[2] - sg[1], (sg[1] + sg[2]) / 2
					S("Sidewalk", m2, s * (road / 2 + walk / 2 + 0.25), l2, walk - 0.5, G + 0.45, 1.6, M.Brick, WALK)
					S("Kerb", m2, s * (road / 2 + 0.25), l2, 0.5, G + 0.5, 1.6, M.Concrete, KERB)
				end
				for _, cu in ipairs(cuts) do
					S("Road", (cu[1] + cu[2]) / 2, s * (road / 2 + walk / 2), cu[2] - cu[1], walk, G + 0.05, 1.2, opts.mat or M.Asphalt, opts.col or ROAD)
				end
			end
		end
	end
	if opts.noLines then return end
	-- markings: edge lines and a dashed centre line
	for _, s in ipairs({ -1, 1 }) do
		S("Line", mid, s * (road / 2 - 0.8), len, 0.25, G + 0.08, 0.1, M.SmoothPlastic, LINE, false)
	end
	if road >= 14 and not opts.noCentre then
		local x = a + 4
		while x + 6 < b do
			S("Dash", x + 3, 0, 6, 0.3, G + 0.08, 0.1, M.SmoothPlastic, LINE, false)
			x += 12
		end
	end
end

-- zebra crossing across a street (axis of the street, its centre c, position along it p)
function WB.zebra(parent, axis, c, p, road)
	local f = sub(parent, "Streets")
	local n = math.floor(road / 1.6)
	for i = 0, n - 1 do
		local across = -road / 2 + 0.8 + i * 1.6
		if axis == "x" then
			WB.slab(f, "Zebra", p, c + across, 5, 0.8, WB.G + 0.09, 0.1, M.SmoothPlastic, LINE, false)
		else
			WB.slab(f, "Zebra", c + across, p, 0.8, 5, WB.G + 0.09, 0.1, M.SmoothPlastic, LINE, false)
		end
	end
end

-- yaw so a building on `side` of a street line along `axis` faces the street
local function yawFor(axis, side)
	if axis == "z" then return side < 0 and -90 or 90 end
	return side < 0 and 180 or 0
end

-- places a row of pieces along a frontage line. axis "z": line x = fixed; axis "x": line z = fixed.
-- side = which side of the line the buildings stand (+1 / -1). seq = { {piece, gap, opts}, ... }
function WB.row(parent, axis, fixed, side, from, to, seq, rnd)
	local yaw = yawFor(axis, side)
	local th = math.rad(yaw)
	local lx = Vector3.new(math.cos(th), 0, -math.sin(th))
	local along = axis == "z" and Vector3.new(0, 0, 1) or Vector3.new(1, 0, 0)
	local s = lx:Dot(along) > 0 and 1 or -1
	local cursor = from
	local placed = {}
	for _, e in ipairs(seq) do
		local piece, gap, opts = e[1], e[2] or 0, e[3] or {}
		if piece == "gap" then
			cursor += gap
		else
			local ft = WK.FOOT[piece]
			local w = ft.x1 - ft.x0
			if cursor + w > to + 0.01 then break end
			local c = (s > 0) and (cursor - ft.x0) or (cursor + ft.x1)
			local perp = fixed + side * (ft.D / 2)
			local pos = axis == "z" and Vector3.new(perp, WB.G, c) or Vector3.new(c, WB.G, perp)
			local m = WK.place(piece, CFrame.new(pos) * CFrame.Angles(0, th, 0), parent, opts)
			table.insert(placed, m)
			cursor += w + gap
		end
	end
	return placed, cursor
end

-- ------------------------------------------------------------------ signage
WB.BANDS = {
	{ "ほしぞら薬局", "HOSHIZORA PHARMACY", rgb(28, 120, 70) },
	{ "カラオケ 夜鳴", "KARAOKE YONAKI", rgb(200, 28, 62) },
	{ "ラーメン 炎", "RAMEN HOMURA", rgb(176, 38, 28) },
	{ "喫茶 ひだまり", "KISSA HIDAMARI", rgb(92, 60, 38) },
	{ "古着 リウェア", "VINTAGE REWEAR", rgb(36, 36, 42) },
	{ "焼肉 黒牛", "YAKINIKU KUROUSHI", rgb(18, 18, 18), rgb(232, 190, 80) },
	{ "コインランドリー", "COIN LAUNDRY 24H", rgb(28, 88, 170) },
	{ "書店 しおり", "SHIORI BOOKS", rgb(232, 230, 220), rgb(30, 30, 34) },
	{ "眼鏡のミトス", "MITOS OPTICAL", rgb(20, 58, 118) },
	{ "携帯ショップ", "MOBILE PLAZA", rgb(238, 118, 20) },
	{ "寿司 波", "SUSHI NAMI", rgb(240, 238, 232), rgb(160, 22, 22) },
	{ "マッサージ 和", "MASSAGE NAGOMI", rgb(118, 64, 148) },
	{ "不動産 ひかり", "HIKARI REALTY", rgb(36, 104, 150) },
	{ "ドラッグ ミドリ", "DRUG MIDORI", rgb(250, 214, 40), rgb(20, 20, 20) },
	{ "パン工房 こむぎ", "BAKERY KOMUGI", rgb(214, 160, 90), rgb(60, 30, 10) },
	{ "花屋 すずらん", "FLORIST SUZURAN", rgb(244, 182, 200), rgb(70, 30, 50) },
	{ "中華 龍門", "RYUMON CHINESE", rgb(186, 20, 20), rgb(250, 210, 80) },
	{ "質 まるや", "PAWN MARUYA", rgb(20, 20, 60) },
	{ "ゲームセンター", "GAME CENTER", rgb(56, 16, 90), rgb(120, 250, 255) },
	{ "立ち食いそば", "STAND SOBA", rgb(240, 240, 236), rgb(10, 60, 120) },
}
WB.TENANTS = { "雀荘 東風", "整体院 ほぐし", "英会話 ACE", "バー 灯", "カラオケ 夜鳴", "ネイル LUNA", "税理士事務所", "漫画喫茶 ZERO", "歯科クリニック", "スナック 舞", "ダンス教室", "空室 FOR RENT" }
WB.VERT = { "カラオケ", "居酒屋", "薬", "ラーメン", "焼肉", "麻雀", "質", "整体", "ホテル", "喫茶", "歯科", "ゲーム", "カフェ", "書店", "銭湯", "スナック", "BAR" }
WB.VCOL = {
	{ rgb(240, 240, 236), rgb(20, 20, 24) }, { rgb(200, 24, 40), rgb(255, 255, 255) }, { rgb(250, 210, 40), rgb(20, 20, 20) },
	{ rgb(20, 20, 24), rgb(255, 120, 200) }, { rgb(24, 70, 160), rgb(255, 255, 255) }, { rgb(30, 140, 90), rgb(255, 255, 255) },
	{ rgb(246, 128, 30), rgb(255, 255, 255) }, { rgb(16, 16, 20), rgb(90, 240, 255) },
}
WB.ROOF = {
	{ "夜見川ビール", "YOMIKAWA BEER", rgb(170, 22, 22) },
	{ "星空銀行", "HOSHIZORA BANK", rgb(20, 50, 110) },
	{ "避難指示 発令中", "EVACUATION ORDER IN EFFECT", rgb(230, 190, 20), rgb(10, 10, 10) },
	{ "ネオン・ソーダ", "NEON SODA", rgb(20, 20, 24), rgb(80, 255, 200) },
	{ "東海電機", "TOKAI ELECTRIC", rgb(240, 240, 240), rgb(20, 60, 140) },
	{ "スマイル保険", "SMILE INSURANCE", rgb(250, 140, 30) },
}
WB.LABELS = { "コーポ桜", "メゾン夜見川", "ハイツ星", "サンライズ荘", "グリーンハイム", "第二松風荘", "レジデンス月見", "コーポ白鷺" }
WB.NAMES = { "田中", "佐藤", "鈴木", "高橋", "渡辺", "伊藤", "山本", "中村", "小林", "加藤" }

local function pick(rnd, list) return list[rnd:NextInteger(1, #list)] end

-- signs every anchor of a placed building; adds vertical signs on ShopTall
function WB.dress(m, rnd, district)
	local piece = m:GetAttribute("Piece")
	for _, a in ipairs(m.Anchors:GetChildren()) do
		local k = a:GetAttribute("Kind")
		if k == "band" then
			if piece == "WK_Underpass" then
				WK.sign(a, "地下街 入口", { bg = rgb(16, 120, 130), fg = rgb(255, 255, 255), sub = "YOMIKAWA UNDERGROUND" })
			elseif piece == "WK_Arcade" then
				WK.sign(a, "ARCADE · CLAW CATCHER · PRIZES · 24H", { bg = rgb(30, 10, 50), fg = rgb(255, 120, 230) })
			else
				local b = pick(rnd, WB.BANDS)
				WK.sign(a, b[1], { bg = b[3], fg = b[4] or rgb(255, 255, 255), sub = b[2] })
			end
		elseif k == "tenant" then
			if rnd:NextNumber() < 0.75 then
				local col = pick(rnd, WB.VCOL)
				WK.sign(a, a:GetAttribute("Floor") + 1 .. "F  " .. pick(rnd, WB.TENANTS), { bg = col[1], fg = col[2], font = Enum.Font.RobotoCondensed })
			end
		elseif k == "roofsign" then
			local r = pick(rnd, WB.ROOF)
			WK.sign(a, r[1], { bg = r[3], fg = r[4] or rgb(255, 255, 255), sub = r[2], bright = 2 })
		elseif k == "vsign" then
			if rnd:NextNumber() < 0.6 then
				local sc = 0.75 + rnd:NextNumber() * 0.45
				local vs = WK.place("WK_VertSign", a.CFrame * CFrame.new(0, -0.5, 0), m, { scale = sc })
				local txt = pick(rnd, WB.VERT)
				local col = pick(rnd, WB.VCOL)
				for _, f in ipairs(vs.Anchors:GetChildren()) do
					WK.sign(f, txt, { bg = col[1], fg = col[2], vertical = true, font = Enum.Font.Oswald })
				end
				for _, p in ipairs(vs.Visual:GetChildren()) do
					if p.Name == "SignEdge" then p.Color = col[2] end
				end
			end
		elseif k == "izakaya" then
			WK.sign(a, pick(rnd, { "居酒屋 とり吉", "酒処 ちょうちん", "串焼 ひのき", "おでん 椿" }), { bg = rgb(30, 22, 16), fg = rgb(250, 236, 210), font = Enum.Font.RobotoCondensed })
		elseif k == "small" then
			local col = pick(rnd, WB.VCOL)
			WK.sign(a, pick(rnd, WB.VERT), { bg = col[1], fg = col[2], vertical = true })
		elseif k == "label" then
			WK.sign(a, pick(rnd, WB.LABELS), { bg = rgb(60, 62, 66), fg = rgb(236, 230, 210), font = Enum.Font.RobotoCondensed, bright = 0.8 })
		elseif k == "nameplate" then
			local n = m:GetAttribute("Family") or pick(rnd, WB.NAMES)
			WK.sign(a, n, { bg = rgb(232, 226, 210), fg = rgb(20, 20, 20), vertical = true, font = Enum.Font.RobotoCondensed, bright = 0.6 })
		elseif k == "arcadesign" then
			WK.sign(a, "GAME STATION ほしぞら", { bg = rgb(18, 6, 30), fg = rgb(255, 92, 220), sub = "HOSHIZORA ARCADE · 2F PRIZE CORNER", bright = 2.2, border = rgb(90, 240, 255) })
		elseif k == "b1sign" then
			WK.sign(a, "B1 閉鎖中", { bg = rgb(150, 20, 20), fg = rgb(255, 255, 255), sub = "CLOSED BY ORDER OF JGSDF" })
		elseif k == "screen" and piece == "WK_ScreenTower" then
			local sg = WK.sign(a, "緊急速報", { bg = rgb(10, 10, 16), fg = rgb(255, 60, 60), sub = "EMERGENCY BROADCAST · YOMIKAWA WARD", bright = 2.5 })
			CollectionService:AddTag(sg, "WardScreen")
		end
	end
	-- a light under the shopfront / entrance
	if piece ~= "WK_VertSign" and piece ~= "WK_Pole" then
		local pv = m:GetPivot()
		local ft = WK.FOOT[piece]
		if ft and rnd:NextNumber() < 0.7 then
			local l = Instance.new("Part")
			l.Name = "FrontLight"
			l.Anchored = true
			l.CanCollide = false
			l.CanQuery = false
			l.CanTouch = false
			l.Transparency = 1
			l.Size = Vector3.new(1, 1, 1)
			l.CFrame = pv * CFrame.new(0, 10, -ft.D / 2 - 2.5)
			local pl = Instance.new("PointLight")
			pl.Range = 22
			pl.Brightness = 1.1
			pl.Color = (piece == "WK_ShopTall" or piece == "WK_ShopLow") and rgb(255, 196, 150) or rgb(255, 220, 180)
			pl.Shadows = false
			pl.Parent = l
			l.Parent = m
		end
	end
end

-- ------------------------------------------------------------------ poles and wires
-- poles along a line (axis, at fixed coordinate), every `step`, crossarms along the street,
-- streetlight arm pointing to `toward` side (+1/-1 across the line).
function WB.poles(parent, axis, fixed, from, to, step, toward, rnd)
	local f = sub(parent, "Poles")
	local list = {}
	local yaw
	if axis == "x" then
		yaw = toward > 0 and 180 or 0 -- light arm points along local -Z
	else
		yaw = toward > 0 and -90 or 90
	end
	local p = from
	local i = 0
	while p <= to do
		i += 1
		local pos = axis == "x" and Vector3.new(p, WB.G + 0.4, fixed) or Vector3.new(fixed, WB.G + 0.4, p)
		local m = WK.place("WK_Pole", CFrame.new(pos) * CFrame.Angles(0, math.rad(yaw), 0), f)
		for _, a in ipairs(m.Anchors:GetChildren()) do
			local k = a:GetAttribute("Kind")
			if k == "light" then
				local pl = Instance.new("SpotLight")
				pl.Face = Enum.NormalId.Bottom
				pl.Angle = 110
				pl.Range = 34
				pl.Brightness = 1.6
				pl.Color = rgb(255, 214, 160)
				pl.Shadows = false
				pl.Parent = a
			elseif k == "poletag" then
				WK.sign(a, string.format("夜見川%d-%d", rnd:NextInteger(1, 4), rnd:NextInteger(1, 30)), { bg = rgb(230, 230, 226), fg = rgb(20, 20, 20), vertical = true, font = Enum.Font.RobotoCondensed, bright = 0.5, maxDist = 60 })
			end
		end
		table.insert(list, m)
		p += step
	end
	return list
end

-- sagging wires (Beams) between consecutive poles of each list
function WB.wireUp(list)
	local function wires(m)
		local t = {}
		for _, a in ipairs(m.Anchors:GetChildren()) do
			if a:GetAttribute("Kind") == "wire" then table.insert(t, a) end
		end
		table.sort(t, function(u, v)
			local pu = m:GetPivot():PointToObjectSpace(u.Position)
			local pv = m:GetPivot():PointToObjectSpace(v.Position)
			if math.abs(pu.Y - pv.Y) > 0.5 then return pu.Y > pv.Y end
			return pu.X < pv.X
		end)
		return t
	end
	local function att(a)
		local at = a:FindFirstChild("W")
		if not at then
			at = Instance.new("Attachment")
			at.Name = "W"
			at.CFrame = CFrame.fromMatrix(Vector3.zero, Vector3.new(0, -1, 0), Vector3.new(1, 0, 0))
			at.Parent = a
		end
		return at
	end
	for i = 1, #list - 1 do
		local A, B = wires(list[i]), wires(list[i + 1])
		local ra, rb = list[i]:GetPivot(), list[i + 1]:GetPivot()
		local flip = (ra.RightVector:Dot(rb.Position - ra.Position) < 0) ~= (rb.RightVector:Dot(rb.Position - ra.Position) < 0)
		for j = 1, math.min(#A, #B) do
			local jb = j
			if flip then
				local row = (j <= 4) and 0 or 4
				jb = row + (5 - (j - row))
			end
			local a0, a1 = att(A[j]), att(B[jb])
			local L = (a1.WorldPosition - a0.WorldPosition).Magnitude
			local bm = Instance.new("Beam")
			bm.Attachment0 = a0
			bm.Attachment1 = a1
			bm.CurveSize0 = L * 0.12 + 0.4
			bm.CurveSize1 = -(L * 0.12 + 0.4)
			bm.Width0 = 0.1
			bm.Width1 = 0.1
			bm.FaceCamera = true
			bm.Segments = 12
			bm.Color = ColorSequence.new(rgb(20, 20, 22))
			bm.LightInfluence = 1
			bm.Texture = ""
			bm.Parent = A[j]
		end
	end
end

return WB
