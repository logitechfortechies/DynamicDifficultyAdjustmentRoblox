--!nocheck
-- TownBase (edit-time tool, Dec 25 2026): lays out the new Yomikawa Ward. Small and deep, streets wide enough for armour.
--   local B = require(game.ServerStorage.TownBase:Clone())   then B.wipe() B.land() B.streets() B.blocks(1..n) B.castle() B.under() B.props() B.game()
-- x = east, z = south, street = 0. West: Sakura's army gate. East: the harbour (the Union). North: hospital, castle hill. South: arcade,
-- underpass, railway. Under it: hall -> service tunnel -> pump room -> the dig -> the well under the castle -> lift up to the castle yard.
local SS, CS, RS = game:GetService("ServerStorage"), game:GetService("CollectionService"), game:GetService("ReplicatedStorage")
local T, M, rgb, V3 = workspace.Terrain, Enum.Material, Color3.fromRGB, Vector3.new
local K = require(SS.TownKit:Clone()) -- a clone, or Studio hands back the version it read first
local B = {}
local PAVE = 0.85 -- top of the pavements and of every ground floor

local function town()
	local wd = workspace:FindFirstChild("WardDistricts") or Instance.new("Folder")
	wd.Name, wd.Parent = "WardDistricts", workspace
	local t = wd:FindFirstChild("Town") or Instance.new("Folder")
	t.Name, t.Parent = "Town", wd
	return t
end
B.town = town
local function sub(parent, name, fresh)
	local f = parent:FindFirstChild(name)
	if f and fresh then f:Destroy() f = nil end
	if not f then f = Instance.new("Folder") f.Name, f.Parent = name, parent end
	return f
end
local HOMES = { "TownTemplates", "OwnKitTemplates", "WardKitTemplates", "WardFillKit", "SanctuaryTemplates", "LootTemplates" }
local function tpl(name)
	for _, h in ipairs(HOMES) do
		local f = SS:FindFirstChild(h)
		local t = f and f:FindFirstChild(name)
		if t then return t end
	end
	error("no template " .. name)
end
B.tpl = tpl
local OLDWALL = { Plaster = true, Tile = true, Siding = true, Concrete = true, Brick = true }
-- one model on its ground point. o: skin, tint (car paint), scale, tilt, prop (class for the damage service), rnd
local function put(parent, name, x, y, z, yaw, o)
	o = o or {}
	local t = tpl(name)
	local m = t:Clone()
	if o.scale then m:ScaleTo(o.scale) end
	local new = t.Parent.Name == "TownTemplates"
	local at = CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw or 0), 0) * (o.tilt or CFrame.new())
	if new or m:FindFirstChild("Root") then m:PivotTo(at)
	else -- older models: put the bottom of the box on the ground
		m:PivotTo(CFrame.new() )
		local cf, s = m:GetBoundingBox()
		local off = m:GetPivot():ToObjectSpace(CFrame.new(cf.X, cf.Y - s.Y / 2, cf.Z))
		m:PivotTo(at * off:Inverse())
	end
	if not new then K.unify(m, { skin = o.skin, walls = OLDWALL }) end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			if o.leaf and d.Name:find("^Lea") then d.Color = o.leaf end
			if o.skin and new and d.Name == "Skin" then K.dress(d, K.SKIN[o.skin]) end
			if o.tint and d.Name == "CarPaint" then d.Color = o.tint end
			if o.shadow == false then d.CastShadow = false end
		elseif d:IsA("Light") then d.Shadows = false end
	end
	if o.name then m.Name = o.name end
	if o.prop then m:SetAttribute("Prop", o.prop) CS:AddTag(m, "TownProp") end
	m.Parent = parent
	return m
end
B.put = put

---------------------------------------------------------------- signs, posters
local function print_(part, cf, size, img)
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Transparency = "Print", true, false, false, false, false, 1
	p.Size, p.CFrame, p.Parent = size, cf, part
	if img then local d = Instance.new("Decal") d.Texture, d.Face, d.Color3, d.Parent = "rbxassetid://" .. img, Enum.NormalId.Front, rgb(206, 200, 188), p end
	return p
end
local OSW, ELITE = "rbxasset://fonts/families/Oswald.json", "rbxasset://fonts/families/SpecialElite.json"
local INK, BONE, RED, GREEN, BLUE, OLIVE, SAND = rgb(34, 32, 30), rgb(196, 188, 170), rgb(104, 32, 28), rgb(34, 66, 52), rgb(38, 54, 78), rgb(60, 66, 48), rgb(170, 160, 138)
local function words(p, rows, bg)
	local g = Instance.new("SurfaceGui")
	g.Name, g.Face, g.SizingMode, g.PixelsPerStud, g.LightInfluence, g.MaxDistance = "Sign", Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.PixelsPerStud, 24, 1, 300
	if bg then local f = Instance.new("Frame") f.Size, f.BackgroundColor3, f.BorderSizePixel, f.ZIndex, f.Parent = UDim2.fromScale(1, 1), bg, 0, 0, g end
	local y = 0
	for _, r in ipairs(rows) do
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency, t.TextScaled, t.Text, t.TextColor3, t.FontFace = 1, true, r[1], r[3] or BONE, Font.new(r[4] or OSW, Enum.FontWeight.Bold)
		t.Position, t.Size, t.Parent = UDim2.fromScale(0.03, y + 0.03), UDim2.fromScale(0.94, r[2] - 0.06), g
		y += r[2]
	end
	g.Parent = p
end
B.words, B.print = words, print_
B.IMG = { map = 90289336920923, hold = 94978915700714, torii = 128588543652742, landed = 107387560792316, together = 105651809913500, name = 72290752296345, water = 119820671210352, bitten = 71684895655740, door = 109605855689974, dead = 94535015255824, evac = 106818296692490 }
local POSTERS = { "water", "door", "evac", "name", "hold", "bitten", "torii", "landed", "together", "dead" }
local np = 0
local function dressSigns(m, sign)
	local root = m:FindFirstChild("Root")
	if not root then return end
	for _, a in ipairs(root:GetChildren()) do
		if a:IsA("Attachment") then
			local kind, s = a:GetAttribute("Kind"), a:GetAttribute("Size")
			if kind == "sign" and sign then words(print_(m, a.WorldCFrame, V3(s.X, s.Y, 0.05)), sign[1], sign[2])
			elseif kind == "poster" then
				np += 1
				local w, h = s.X, s.Y
				if h / w < 4 / 3 then w = h * 0.75 else h = w / 0.75 end
				print_(m, a.WorldCFrame, V3(w, h, 0.05), B.IMG[POSTERS[(np - 1) % #POSTERS + 1]])
			end
		end
	end
end
B.dressSigns = dressSigns

---------------------------------------------------------------- 1. the old map goes, the land is made
B.OLD = { "WardDistricts", "WardInfill", "OuterBorderTerrain", "Perimeter", "VILLAGE", "Trees", "WardDressing", "ROAD", "WardInteriors", "ZombieSpawns", "ExplosiveBarrels", "OldTownToriiRed", "ExtractionSites" }
function B.wipe()
	local n = 0
	for _, name in ipairs(B.OLD) do
		local f = workspace:FindFirstChild(name)
		if f then n += #f:GetDescendants() f:Destroy() task.wait() end
	end
	T:Clear()
	return "gone: " .. n
end
local function fill(x0, x1, y0, y1, z0, z1, mat) T:FillBlock(CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), V3(x1 - x0, y1 - y0, z1 - z0), mat) end
B.fill = fill
-- Terrain is drawn 2 studs past the box you fill. solid() and carve() give the surface where you ask for it
local function solid(x0, x1, y0, y1, z0, z1, mat) fill(x0 + 2, x1 - 2, y0, y1 - 2, z0 + 2, z1 - 2, mat) end
local function carve(x0, x1, y0, y1, z0, z1) fill(x0 - 2, x1 + 2, y0 - 2, y1 + 2, z0 - 2, z1 + 2, M.Air) end
function B.land()
	T.WaterColor, T.WaterTransparency, T.WaterReflectance, T.WaterWaveSize, T.WaterWaveSpeed = rgb(14, 14, 17), 0.05, 0.35, 0.12, 6 -- the black water
	T:SetMaterialColor(M.Grass, rgb(74, 82, 56)) T:SetMaterialColor(M.LeafyGrass, rgb(70, 76, 54)) T:SetMaterialColor(M.Ground, rgb(126, 112, 92)) T:SetMaterialColor(M.Mud, rgb(112, 96, 78)) T:SetMaterialColor(M.Rock, rgb(112, 108, 102)) T:SetMaterialColor(M.Slate, rgb(84, 83, 80)) T:SetMaterialColor(M.Asphalt, rgb(74, 74, 76)) T:SetMaterialColor(M.Pavement, rgb(118, 114, 106)) T:SetMaterialColor(M.Concrete, rgb(116, 113, 106))
	for x = -520, 200, 120 do fill(x, math.min(x + 120, 262), -100, -2, -520, 360, M.Ground) task.wait() end
	-- harbour and river
	fill(262, 800, -60, -8, -520, 360, M.Water) task.wait()
	fill(262, 800, -100, -60, -520, 360, M.Mud) task.wait()
	-- yards of the town
	fill(-250, 262, -6, -2, -76, 76, M.Pavement)
	fill(-250, 262, -6, -2, -104, -76, M.Asphalt) fill(-250, 262, -6, -2, 76, 104, M.Asphalt)
	fill(-60, 60, -6, -2, -196, -104, M.Pavement) fill(-60, 60, -6, -2, 104, 220, M.Pavement)
	fill(60, 262, -6, -2, -160, -104, M.Pavement) fill(-250, -60, -6, -2, -190, -104, M.LeafyGrass) fill(-250, -60, -6, -2, 104, 186, M.Pavement) fill(60, 262, -6, -2, 104, 186, M.Pavement)
	task.wait()
	-- castle hill: three stone terraces to the yard at 44
	solid(-200, 200, -4, 16, -420, -204, M.Ground) solid(-186, 186, 12, 32, -410, -216, M.Ground) task.wait()
	solid(-172, 172, 28, 44, -400, -228, M.Ground) fill(-152, 152, 38, 42, -390, -232, M.Pavement) task.wait()
	-- the hills round the town: soft lumps, so the edge of the world is forest
	local r = Random.new(7)
	local function hill(x, z, rad, h, mat) T:FillBall(V3(x, h - rad, z), rad, mat) end
	for x = -500, 250, 62 do hill(x + r:NextNumber(-16, 16), 290 + r:NextNumber(-14, 20), r:NextNumber(82, 112), r:NextNumber(26, 52), M.LeafyGrass) end
	task.wait()
	for z = -500, 330, 62 do hill(-420 + r:NextNumber(-24, 14), z, r:NextNumber(84, 118), r:NextNumber(30, 66), M.LeafyGrass) end
	task.wait()
	for x = -480, 260, 66 do hill(x + r:NextNumber(-16, 16), -470 + r:NextNumber(-20, 14), r:NextNumber(96, 128), r:NextNumber(52, 92), M.LeafyGrass) end
	task.wait()
	for _, p in ipairs({ { -262, -330, 92, 52 }, { -300, -262, 80, 30 }, { 246, -330, 88, 46 }, { 252, -240, 60, 22 } }) do hill(p[1], p[2], p[3], p[4], M.LeafyGrass) end
	task.wait()
	return "land done"
end

---------------------------------------------------------------- 2. streets
B.SIDE = { -118, 118 }
function B.streets()
	local f = sub(town(), "Streets", true)
	local n = 0
	local function p(...) n += 1 return put(f, ...) end
	p("TK_Cross", 0, 0, 0, 0)
	for i = 0, 8 do
		for s = -1, 1, 2 do
			local x = s * (40 + 24 * i)
			p(i % 2 == 0 and "TK_RoadA" or "TK_RoadB", x, 0, 0, (i + (s + 1) / 2) % 2 == 0 and 180 or 0)
			p("TK_Walk", x, 0, -24, 180) p("TK_Walk", x, 0, 24, 0)
		end
	end
	p("TK_WalkCorner", -24, 0, -24, -90) p("TK_WalkCorner", 24, 0, -24, 180) p("TK_WalkCorner", 24, 0, 24, 90) p("TK_WalkCorner", -24, 0, 24, 0)
	-- avenue to the hospital
	for i, z in ipairs({ -40, -64 }) do p(i == 1 and "TK_RoadB" or "TK_RoadA", 0, 0, z, 90) p("TK_Walk", -24, 0, z, -90) p("TK_Walk", 24, 0, z, 90) end
	-- back lanes and side streets
	for x = -240, 240, 24 do p("TK_Lane", x, 0, -90, (x / 24) % 2 == 0 and 0 or 180) p("TK_Lane", x, 0, 90, (x / 24) % 2 == 0 and 180 or 0) end
	for _, x in ipairs(B.SIDE) do for _, z in ipairs({ -64, -40, 40, 64 }) do p("TK_Lane", x, 0, z, z % 48 == 40 and 90 or -90) end end
	task.wait()
	-- hospital square, arcade floor, underpass square
	for _, z in ipairs({ -116, -140 }) do for _, x in ipairs({ -36, -12, 12, 36 }) do p("TK_Plaza", x, 0, z, 0) end end
	for _, z in ipairs({ 40, 64 }) do p("TK_Plaza", 0, 0, z, 0) end
	for _, x in ipairs({ -36, -12, 12, 36 }) do p("TK_Plaza", x, 0, 116, 0) end
	p("TK_Plaza", -36, 0, 140, 0) p("TK_Plaza", 36, 0, 140, 0)
	for _, x in ipairs({ -17.5, 17.5 }) do for _, z in ipairs({ 134, 146, 158 }) do p("TK_Ground", x, -0.55, z, 0) end end
	-- quay
	for z = -156, 156, 24 do p("TK_Quay", 262, 0, z, -90) end
	for _, d in ipairs(f:GetDescendants()) do if d:IsA("BasePart") then d.CastShadow = false end end
	return "streets " .. n
end

---------------------------------------------------------------- 3. houses you can enter and break
-- letters of a wall, one per bay, seen from inside the plan: W wall, N window, M small windows, B balcony, D door, S shop, R shutter, . nothing
local WALL = { W = "TK_Wall", N = "TK_Win", M = "TK_WinB", B = "TK_Balcony", D = "TK_Door", S = "TK_Shop", R = "TK_Shutter" }
local OPEN = { D = true, S = true, B = true, ["."] = true }
B.HP = { parapet = 150, sign = 220, wall = 300, floor = 420, inner = 170, post = 700, stair = 1e9, roof = 420 }
-- what stands in the rooms: template, distance from the wall to its middle, how often
local FURN = {
	shop = { { "TF_Shelf", 2.9, 5 }, { "TF_ShelfDown", 3.4, 1 }, { "TF_Fridge", 2.3, 2 }, { "TF_Counter", 3.2, 1 }, { "TF_Mess", 6, 1 } },
	store = { { "TF_Rack", 3.3, 5 }, { "TF_Pallet", 3.6, 3 }, { "TF_Mess", 6, 1 }, { "TF_Lockers", 2.1, 1 } },
	office = { { "TF_Desk", 2.8, 5 }, { "TF_Cabinet", 2.1, 2 }, { "TF_Lockers", 2.1, 1 }, { "TF_Table", 5, 1 }, { "TF_Mess", 6, 1 } },
	flat = { { "TF_Bed", 5.4, 3 }, { "TF_Sofa", 2.7, 3 }, { "TF_TableDown", 5, 1 }, { "TF_Table", 5, 2 }, { "TF_Cabinet", 2.1, 2 }, { "TF_Mess", 6, 2 } },
	ward = { { "TF_HospBed", 5.2, 7 }, { "TF_Cabinet", 2.1, 2 }, { "TF_Screen", 5.2, 1 }, { "TF_Mess", 6, 1 } },
	lobby = { { "TF_Sofa", 2.7, 4 }, { "TF_Counter", 3.2, 2 }, { "TF_Cabinet", 2.1, 1 }, { "TF_Mess", 6, 2 } },
	school = { { "TF_Desk", 2.8, 4 }, { "TF_Table", 5, 2 }, { "TF_TableDown", 5, 1 }, { "TF_Lockers", 2.1, 2 }, { "TF_Mess", 6, 2 } },
	arcade = { { "WK_Cabinet", 2.6, 5 }, { "WK_Crane", 2.9, 3 }, { "TF_Sofa", 2.7, 1 }, { "TF_Mess", 6, 1 } },
	police = { { "TF_Desk", 2.8, 4 }, { "TF_Lockers", 2.1, 3 }, { "TF_Counter", 3.2, 1 }, { "TF_Cabinet", 2.1, 1 }, { "TF_Mess", 6, 1 } },
}
-- x, z = middle, yaw: 180 = front looks south, 0 = north, 90 = west, -90 = east
B.BLOCKS = {
	{ id = "Hospital", x = 0, z = -166, yaw = 180, nx = 6, nz = 4, f = 3, skin = "hosp", stair = { { 1, 4 }, { 6, 4 } }, theme = { "lobby", "ward", "ward" }, seed = 3, reinforced = true, pad = true,
		front = { "NNDDNN", "NNNNNN", "NNNNNN" }, back = { "WDMMDW" }, name = { { "YOMIKAWA GENERAL HOSPITAL", 0.5 }, { "夜見川総合病院", 0.5 } }, col = GREEN },
	{ id = "Police", x = -152, z = -47, yaw = 180, nx = 3, nz = 3, f = 2, skin = "ash", stair = { { 3, 3 } }, theme = { "police", "office" }, seed = 5, front = { "NDN" }, name = { { "YOMIKAWA POLICE  夜見川警察", 1 } }, col = BLUE },
	{ id = "GameStation", hold = true, x = -54, z = -47, yaw = 180, nx = 4, nz = 3, f = 3, skin = "slate", stair = { { 4, 3 } }, theme = { "arcade", "arcade", "office" }, seed = 8, front = { "SDDS", "MNNM", "NNNN" }, name = { { "GAME STATION HOSHIZORA", 0.55 }, { "ゲームステーション星空", 0.45 } }, col = rgb(52, 44, 66), screen = true },
	{ id = "Marutoku", x = 54, z = -47, yaw = 180, nx = 4, nz = 3, f = 3, skin = "tile", stair = { { 1, 3 } }, theme = { "shop", "shop", "store" }, seed = 11, front = { "SDDS", "NNNN", "MNNM" }, name = { { "MARUTOKU  丸徳百貨店", 1 } }, col = RED },
	{ id = "HarbourOffice", x = 152, z = -47, yaw = 180, nx = 3, nz = 3, f = 2, skin = "bone", stair = { { 1, 3 } }, theme = { "office", "office" }, seed = 14, front = { "NDN" }, name = { { "HARBOUR OFFICE  港湾事務所", 1 } }, col = BLUE },
	{ id = "Hotel", x = -152, z = 47, yaw = 0, nx = 3, nz = 3, f = 3, skin = "clay", stair = { { 1, 3 } }, theme = { "lobby", "flat", "flat" }, seed = 17, front = { "NDN", "BBB", "BBB" }, name = { { "HOTEL KITA  ホテル北", 1 } }, col = RED },
	{ id = "HoshiMart", x = -38, z = 47, yaw = 0, nx = 4, nz = 3, f = 2, skin = "brick", stair = { { 1, 3 } }, theme = { "shop", "flat" }, seed = 20, front = { "SDSS", "NBBN" }, name = { { "HOSHI MART  ほしマート", 1 } }, col = GREEN },
	{ id = "Pharmacy", x = 38, z = 47, yaw = 0, nx = 4, nz = 3, f = 2, skin = "sage", stair = { { 4, 3 } }, theme = { "shop", "office" }, seed = 23, front = { "SSDS", "NMMN" }, name = { { "MORI PHARMACY & BOOKS  森薬局・書店", 1 } }, col = GREEN },
	{ id = "Warehouse", x = 160, z = 47, yaw = 0, nx = 4, nz = 3, f = 2, skin = "block", stair = { { 4, 3 } }, theme = { "store", "store" }, seed = 26, front = { "RDRR", "MWWM" }, name = { { "YOMIKAWA FERRY CARGO  貨物", 1 } }, col = OLIVE },
	{ id = "Danchi", x = 150, z = -122, yaw = 180, nx = 5, nz = 2, f = 3, skin = "bone", stair = { { 3, 2 } }, theme = { "flat", "flat", "flat" }, seed = 29, front = { "NDNDN", "BBBBB", "BBBBB" }, back = { "MDWMM" }, name = { { "DANCHI 2  二号棟", 1 } }, col = INK },
	{ id = "School", x = -140, z = 124, yaw = 0, nx = 6, nz = 2, f = 2, skin = "ash", stair = { { 1, 2 }, { 6, 2 } }, theme = { "school", "school" }, seed = 32, front = { "NNDDNN", "NNNNNN" }, back = { "WMMMMW" }, name = { { "YOMIKAWA SCHOOL  夜見川学校", 1 } }, col = INK },
	{ id = "PrintWorks", x = 146, z = 124, yaw = 0, nx = 4, nz = 2, f = 2, skin = "brick", stair = { { 4, 2 } }, theme = { "store", "office" }, seed = 35, front = { "RDNN", "MNNM" }, name = { { "PRINT WORKS  印刷所", 1 } }, col = OLIVE },
}
B.loot, B.spots, B.lamps = {}, {}, {}
function B.block(spec)
	local r = Random.new(spec.seed * 101)
	local home = sub(town(), "Blocks")
	if home:FindFirstChild(spec.id) then home[spec.id]:Destroy() end
	local m = Instance.new("Model")
	m.Name = spec.id
	local nx, nz, nf = spec.nx, spec.nz, spec.f
	local W, D = nx * 12, nz * 12
	local base = CFrame.new(spec.x, 0, spec.z) * CFrame.Angles(0, math.rad(spec.yaw), 0)
	m:SetAttribute("TownBlock", true) m:SetAttribute("Floors", nf) m:SetAttribute("Skin", spec.skin) m:SetAttribute("Size", V3(W, nf * 13 + 3, D)) m:SetAttribute("Base", base)
	if spec.reinforced or spec.hold then m:SetAttribute("Reinforced", true) end
	local count = 0
	local function piece(name, lx, y, lz, yaw, kind, floor, o)
		o = o or {} o.skin = spec.skin
		local p = put(m, name, 0, 0, 0, 0, o)
		p:PivotTo(base * CFrame.new(lx, y, lz) * CFrame.Angles(0, math.rad(yaw), 0))
		if kind then p:SetAttribute("BK", kind) p:SetAttribute("F", floor) p:SetAttribute("HP", B.HP[kind]) end
		count += 1
		return p
	end
	-- an inside wall that meets the outside wall stops inside it (its end used to lie in the face of the house and flickered there)
	local function trim(p, lo, hi)
		local pv = p:GetPivot()
		for _, d in ipairs(p:GetDescendants()) do
			if d:IsA("BasePart") and d.Name ~= "Root" then
				local r = pv:ToObjectSpace(d.CFrame)
				local x0, x1 = r.X - d.Size.X / 2, r.X + d.Size.X / 2
				local y0, y1 = (lo and x0 < -5.9) and -5.4 or x0, (hi and x1 > 5.9) and 5.4 or x1
				if y0 ~= x0 or y1 ~= x1 then
					d.Size = Vector3.new(y1 - y0, d.Size.Y, d.Size.Z)
					d.CFrame = pv * CFrame.new((y0 + y1) / 2, r.Y, r.Z) * r.Rotation
				end
			end
		end
		p:SetAttribute("Trimmed", true)
	end
	local function bay(i, j) return -W / 2 + 12 * (i - 0.5), -D / 2 + 12 * (j - 0.5) end
	local stairs = {}
	for _, s in ipairs(spec.stair) do stairs[s[1] .. "," .. s[2]] = true end
	local function letters(side, f, n)
		local t = spec[side]
		local s = t and (t[f] or (side == "front" and t[#t])) or nil
		if s then return s end
		s = ""
		for i = 1, n do s ..= (r:NextNumber() < 0.42 and "W" or (r:NextNumber() < 0.6 and "N" or "M")) end
		if side == "back" and f == 1 then local q = r:NextInteger(1, n) while stairs[q .. "," .. nz] do q = q % n + 1 end s = s:sub(1, q - 1) .. "D" .. s:sub(q + 1) end
		return s
	end
	-- the edge a stair landing looks at stays free
	local solid = {} -- [f][i,j] = { front, back, left, right } true when a wall without a way through
	for f = 1, nf do
		local y = PAVE + 13 * (f - 1)
		local L = { front = letters("front", f, nx), back = letters("back", f, nx), left = letters("left", f, nz), right = letters("right", f, nz) }
		solid[f] = {}
		local function sset(i, j, e) solid[f][i .. "," .. j] = solid[f][i .. "," .. j] or {} solid[f][i .. "," .. j][e] = true end
		for i = 1, nx do
			local x = bay(i, 1)
			local a, b = L.front:sub(i, i), L.back:sub(i, i)
			local pf = piece(WALL[a] or "TK_Wall", x, y, -D / 2, 0, "wall", f)
			if a == "S" or a == "R" then dressSigns(pf, { i % 2 == 0 and { { "営業中", 0.5 }, { "OPEN", 0.5 } } or { { spec.name[1][1]:match("^[%w%s&]+") or "SHOP", 1 } }, spec.col }) end
			if not stairs[i .. "," .. nz] then piece(WALL[b] or "TK_Wall", x, y, D / 2, 180, "wall", f) end -- (Jan 2 2027) the stairs have a tower there
			if not OPEN[a] then sset(i, 1, "front") end
			if not OPEN[b] then sset(i, nz, "back") end
		end
		for j = 1, nz do
			local _, z = bay(1, j)
			local a, b = L.left:sub(j, j), L.right:sub(j, j)
			piece(WALL[a] or "TK_Wall", -W / 2, y, z, 90, "wall", f) piece(WALL[b] or "TK_Wall", W / 2, y, z, -90, "wall", f)
			if not OPEN[a] then sset(1, j, "left") end
			if not OPEN[b] then sset(nx, j, "right") end
		end
		for _, c in ipairs({ { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }) do if not (c[2] == 1 and stairs[(c[1] == 1 and nx or 1) .. "," .. nz]) then piece("TK_Post", c[1] * (W / 2 - 0.6), y, c[2] * (D / 2 - 0.6), 0, "post", f) end end
		-- floors and stairs
		for i = 1, nx do for j = 1, nz do
			local x, z = bay(i, j)
			if f == 1 then piece("TK_Ground", x, 0, z, 0) end
			if stairs[i .. "," .. j] then piece(f < nf and "TK_StairM" or "TK_Stair", x, y, z, 0, "stair", f)
			else piece(f == nf and "TK_Roof" or "TK_Floor", x, y + 13, z, 0, f == nf and "roof" or "floor", f + 1) end
		end end
		task.wait()
		-- inside walls: every room can be reached (tree of doors), the rest by chance
		local seen, stack, link = { ["1,1"] = true }, { { 1, 1 } }, {}
		while #stack > 0 do
			local c = stack[#stack]
			local nb = {}
			for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do local a, b = c[1] + d[1], c[2] + d[2] if a >= 1 and a <= nx and b >= 1 and b <= nz and not seen[a .. "," .. b] then nb[#nb + 1] = { a, b } end end
			if #nb == 0 then stack[#stack] = nil else local q = nb[r:NextInteger(1, #nb)] seen[q[1] .. "," .. q[2]] = true link[c[1] .. "," .. c[2] .. ">" .. q[1] .. "," .. q[2]] = true link[q[1] .. "," .. q[2] .. ">" .. c[1] .. "," .. c[2]] = true stack[#stack + 1] = q end
		end
		local th = spec.theme[f]
		local pin = (th == "shop" or th == "store" or th == "arcade") and 0.12 or (th == "lobby" and 0.3 or 0.72)
		local function inner(i, j, a, b, x, z, yaw, e1, e2)
			local function piece_(n) local p = piece(n, x, y, z, yaw, "inner", f) if yaw == 0 then trim(p, i == 1, i == nx) else trim(p, j == nz, j == 1) end end
			local st = stairs[i .. "," .. j] or stairs[a .. "," .. b]
			if st and e1 == "back" or st and e2 == "front" and stairs[a .. "," .. b] then return end -- the way out of a stair (front side)
			if st then if stairs[i .. "," .. j] and stairs[a .. "," .. b] then return end piece_("TK_In") sset(i, j, e1) sset(a, b, e2) return end
			if r:NextNumber() > pin then return end
			if link[i .. "," .. j .. ">" .. a .. "," .. b] or r:NextNumber() < 0.45 then piece_("TK_InDoor")
			else piece_("TK_In") sset(i, j, e1) sset(a, b, e2) end
		end
		for i = 1, nx do for j = 1, nz do
			local x, z = bay(i, j)
			if i < nx then inner(i, j, i + 1, j, x + 6, z, 90, "right", "left") end
			if j < nz then inner(i, j, i, j + 1, x, z + 6, 0, "back", "front") end
		end end
		-- furniture, loot places, lamps
		local list, total = FURN[th], 0
		for _, q in ipairs(list) do total += q[3] end
		local function pick() local v = r:NextNumber(0, total) for _, q in ipairs(list) do v -= q[3] if v <= 0 then return q end end return list[1] end
		for i = 1, nx do for j = 1, nz do
			local key = i .. "," .. j
			if not stairs[key] and not stairs[i .. "," .. (j + 1)] then
				local x, z = bay(i, j)
				local e = {}
				for _, n in ipairs({ "back", "left", "right", "front" }) do if solid[f][key] and solid[f][key][n] then e[#e + 1] = n end end
				local function against(edge, d) -- back of the thing to that wall
					local k_ = 6 - d
					if edge == "back" then return x, z + k_, 0 elseif edge == "front" then return x, z - k_, 180 elseif edge == "left" then return x - k_, z, 90 + 180 else return x + k_, z, 90 end
				end
				if #e > 0 and r:NextNumber() < 0.86 then
					local q, edge = pick(), e[r:NextInteger(1, #e)]
					local fx, fz, fy = against(edge, q[2])
					if edge == "left" then fy = -90 elseif edge == "right" then fy = 90 end
					local g = piece(q[1], fx, y, fz, fy + (q[2] == 6 and r:NextInteger(0, 3) * 90 or 0), nil, f, { prop = "furn", shadow = false })
					g:SetAttribute("F", f)
					for _, o in ipairs(e) do if o ~= edge then local lx, lz, ly = against(o, 2.4) B.loot[#B.loot + 1] = { base * CFrame.new(lx, y, lz) * CFrame.Angles(0, math.rad(o == "left" and -90 or (o == "right" and 90 or ly)), 0), spec.id, f, th } break end end
				elseif #e > 0 then local lx, lz, ly = against(e[1], 2.4) B.loot[#B.loot + 1] = { base * CFrame.new(lx, y, lz) * CFrame.Angles(0, math.rad(e[1] == "left" and -90 or (e[1] == "right" and 90 or ly)), 0), spec.id, f, th } end
				B.spots[#B.spots + 1] = { base * CFrame.new(x, y, z), spec.id, f }
				if (i * 3 + j * 5 + f) % 5 == 0 then B.lamps[#B.lamps + 1] = { m, base * CFrame.new(x, y + 11, z) } end
			end
		end end
		task.wait()
	end
	-- roof
	local y = PAVE + 13 * nf
	for i = 1, nx do local x = bay(i, 1) piece("TK_Parapet", x, y, -D / 2, 0, "parapet", nf + 1) if not stairs[i .. "," .. nz] then piece("TK_Parapet", x, y, D / 2, 180, "parapet", nf + 1) end end -- (the tower of the stairs stands there)
	for j = 1, nz do local _, z = bay(1, j) piece("TK_Parapet", -W / 2, y, z, 90, "parapet", nf + 1) piece("TK_Parapet", W / 2, y, z, -90, "parapet", nf + 1) end
	for i = 1, nx do for j = 1, nz do local x, z = bay(i, j) if stairs[i .. "," .. j] then piece("TK_RoofBox", x, y, z, 0, "stair", nf + 1) elseif not spec.pad and (i + j * 2 + spec.seed) % 4 == 0 then piece("TK_RoofGear", x, y, z, r:NextInteger(0, 3) * 90, nil, nil, { prop = "furn" }) end end end
	if spec.pad then piece("HK_Helipad", 0, y, -0.6, 0, nil, nil, { scale = 0.84 }).Name = "Helipad" end
	-- the name over the door
	if spec.name then
		local w = math.min(W * 0.72, 40)
		local h = #spec.name == 2 and 5.2 or 3.2
		words(print_(m, base * CFrame.new(0, PAVE + 13 * math.min(nf, 2) + (spec.reinforced and 14.6 or -0.4) + (nf < 2 and 0 or 0), -D / 2 - 0.5), V3(w, h, 0.05)), spec.name, spec.col)
	end
	m.Parent = home
	for _, l in ipairs(B.lamps) do if l[1] == m and not l[3] then l[3] = true
		local a = Instance.new("Part") a.Name, a.Anchored, a.CanCollide, a.CanQuery, a.CanTouch, a.Transparency, a.Size, a.CFrame = "RoomLamp", true, false, false, false, 1, V3(0.4, 0.4, 0.4), l[2]
		local p = Instance.new("PointLight") p.Color, p.Range, p.Brightness, p.Shadows, p.Parent = rgb(224, 217, 200), 24, 0.6, false, a
		a.Parent = m
	end end
	return spec.id .. " " .. count
end

---------------------------------------------------------------- 4. castle
function B.castle()
	local f = sub(town(), "Castle", true)
	for lv, d in ipairs({ { -204, 0, 192, 8 }, { -216, 16, 180, 7 }, { -228, 28, 168, 7 } }) do
		for x = -d[3] + 12, d[3], 24 do put(f, "TK_Stone", x, d[2], d[1] + 1, 180) end
		if lv > 1 then for i = 0, 2 do put(f, "TK_Stone", d[3] + 8, d[2], d[1] - 12 - 24 * i, -90) put(f, "TK_Stone", -d[3] - 8, d[2], d[1] - 12 - 24 * i, 90) end end
		task.wait()
	end
	put(f, "TC_Base", 0, 44, -306, 180) put(f, "TC_Keep", 0, 78, -306, 180)
	task.wait()
	put(f, "TC_Gate", 0, 44, -234, 180)
	for i = 0, 4 do for s = -1, 1, 2 do put(f, "TC_Wall", s * (34 + 24 * i), 44, -232, 180) end end
	put(f, "TC_Turret", 150, 44, -240, 180) put(f, "TC_Turret", -150, 44, -240, 180) put(f, "TC_Turret", 146, 44, -384, 90)
	for i = 0, 4 do put(f, "TC_Wall", 152, 44, -266 - 24 * i, -90) put(f, "TC_Wall", -152, 44, -266 - 24 * i, 90) end
	-- the yard: landing place, lanterns, trees that lost their leaves early
	put(f, "HK_Helipad", 116, 44, -306, 90)
	for _, p in ipairs({ { 78, -262 }, { 78, -346 }, { 134, -270 }, { -84, -262 } }) do put(f, "Lantern_Kasuga", p[1], 44, p[2], 0) end
	put(f, "Komainu_A", 16, 44, -244, 180) put(f, "Komainu_Un", -16, 44, -244, 180)
	for _, p in ipairs({ { 92, -258, 0.9 }, { 138, -350, 1.1 }, { -110, -270, 1.2 }, { -120, -330, 1 }, { 92, -368, 1 } }) do put(f, "Fir_Medium", p[1], 44, p[2], p[1] * 7, { scale = p[3] * 0.75, prop = "tree" }) end
	return "castle done"
end

---------------------------------------------------------------- 5. under the town
B.DEEP = { hall = -21.7, dig = -48.7, well = -62 }
function B.under()
	local f = sub(town(), "Under", true)
	local air = M.Air
	local h = B.DEEP.hall
	local lights = {}
	local function lamp(x, y, z, range, bright, col) lights[#lights + 1] = { x, y, z, range, bright, col } end
	-- way down and the hall
	carve(-10.6, 10.6, h - 1.4, 2, 127.6, 163) carve(-37.6, 37.6, h - 1.2, h + 15.4, 161, 211.6)
	put(f, "TK_Entry", 0, 0.3, 128, 0)
	dressSigns(f.TK_Entry, { { { "HOSHIZORA UNDERPASS", 0.55 }, { "星空地下道  ·  SHELTER", 0.45 } }, GREEN })
	for _, x in ipairs({ -24, 0, 24 }) do for _, z in ipairs({ 174, 198 }) do put(f, "TK_Hall", x, h, z, (x + z) % 48 == 0 and 180 or 0) end dressSigns(put(f, "TK_HallWall", x, h, 210, 0)) end
	dressSigns(put(f, "TK_HallWall", -24, h, 162, 180))
	for _, z in ipairs({ 174, 198 }) do dressSigns(put(f, "TK_HallWall", 36, h, z, 90)) dressSigns(put(f, "TK_HallWall", -36, h, z, -90)) end
	lamp(0, h + 15, 146, 34, 0.9)
	for _, p in ipairs({ { -12, 186 }, { 12, 186 }, { -11.4, 163.2 }, { 11.4, 163.2 }, { 36, 162.6 }, { -36, 162.6 }, { 36, 209.6 }, { -36, 209.6 } }) do put(f, "TK_HallColumn", p[1], h, p[2], 0) end
	local function mouth(x, z, yaw, rows) dressSigns(put(f, "TK_TunnelDoor", x, h, z, yaw), { rows, INK }) end
	mouth(24, 162, 180, { { "SERVICE TUNNEL", 0.55 }, { "作業用通路  ·  STAFF ONLY", 0.45 } })
	put(f, "TK_BigDoor", 24, h, 162.9, 180, { name = "UnderDoor" })
	task.wait()
	-- service tunnel, pump room, service tunnel
	carve(13.4, 34.6, h - 1.2, h + 15, 63.6, 161.4) carve(13.4, 34.6, h - 1.2, h + 15, -80, 17) carve(-1.6, 49.6, h - 1.2, h + 15.4, 15.4, 65.8)
	for i = 0, 3 do put(f, "TK_Tunnel", 24, h, 148.6 - 24 * i, 0) put(f, "TK_Tunnel", 24, h, 4.6 - 24 * i, 180) if i % 2 == 0 then lamp(25, h + 11.5, 148.6 - 24 * i, 26, 0.7) lamp(23, h + 11.5, 4.6 - 24 * i, 26, 0.6) end end
	mouth(24, 64.6, 0, { { "PUMP ROOM", 0.55 }, { "ポンプ室", 0.45 } }) mouth(24, 16.6, 180, { { "SITE 7  第七現場", 0.55 }, { "EXCAVATION. HARD HATS", 0.45 } })
	for _, x in ipairs({ 1, 47 }) do put(f, "TK_HallWall", x, h, 64.7, 0) put(f, "TK_HallWall", x, h, 16.5, 180) end
	for _, z in ipairs({ 52.6, 28.6 }) do for _, x in ipairs({ 12, 36 }) do put(f, "TK_Hall", x, h, z, 0) end put(f, "TK_HallWall", 0, h, z, -90) put(f, "TK_HallWall", 48, h, z, 90) end
	put(f, "TK_Pump", 8, h, 27, -90, { name = "PumpA" }) put(f, "TK_Pump", 40, h, 54, 90, { name = "PumpB" })
	put(f, "TF_Lockers", 44, h, 30, 90) put(f, "TF_Rack", 5, h, 54, -90) put(f, "TF_Pallet", 41, h, 21, 10)
	lamp(12, h + 11, 40, 30, 0.8) lamp(36, h + 11, 40, 30, 0.8) lamp(0, h + 11, 186, 34, 0.8) lamp(-24, h + 11, 174, 26, 0.6) lamp(24, h + 11, 198, 26, 0.6)
	task.wait()
	-- the dig: a pit under the hospital
	local d = B.DEEP.dig
	carve(-26, 74, d, -9, -180, -79.4)
	local r = Random.new(5)
	for i = 1, 26 do
		local x, y, z, q = r:NextNumber(-22, 70), -12 + r:NextNumber(-3, 1), r:NextNumber(-176, -84), r:NextNumber(4, 7)
		if not (z > -112 and math.abs(x - 24) < 22) then T:FillBall(V3(x, y, z), q, i % 3 == 0 and M.Rock or air) end
	end
	fill(-28, 76, d - 8, d - 2, -182, -78, M.Mud)
	fill(13, 35, d - 2, h - 2, -91, -79, M.Ground) T:FillWedge(CFrame.new(24, (d + h) / 2 - 2.4, -126), V3(22, h - d, 70), M.Ground)
	for i = 0, 3 do put(f, "TK_Shoring", -23.5, d, -92 - 25 * i, -90) put(f, "TK_Shoring", 71.5, d, -92 - 25 * i, 90) end
	for _, x in ipairs({ -14, 62 }) do put(f, "TK_Shoring", x, d, -177.5, 180) end put(f, "TK_Shoring", 42, d, -177.9, 180) put(f, "TK_Shoring", 6, d, -177.9, 180)
	for _, x in ipairs({ -14, 0, 48, 62 }) do put(f, "TK_Shoring", x, d, -82, 0) end
	put(f, "TK_Scaffold", -16, d, -112, 90) put(f, "TK_Scaffold", 64, d, -140, -90) put(f, "TK_Scaffold", 56, d, -90, 0)
	for _, p in ipairs({ { -4, -100, 140 }, { 52, -112, -140 }, { -8, -150, 60 }, { 50, -168, -60 }, { 20, -170, 0 } }) do put(f, "TK_WorkLight", p[1], d, p[2], p[3]) lamp(p[1], d + 10, p[2], 60, 0.95, rgb(232, 224, 198)) end lamp(24, d + 26, -128, 60, 0.8, rgb(196, 204, 216))
	put(f, "ShippingContainer", 60, d, -158, 8) put(f, "TF_Pallet", 0, d, -128, 30) put(f, "TF_Pallet", 6, d, -134, 80) put(f, "TK_Pump", -18, d, -140, -90, { name = "PumpC" }) put(f, "LK_Barrel", 48, d, -128, 0) put(f, "LK_Barrel", 50.5, d, -130, 40)
	put(f, "LK_Crate", 54, d, -122, 20) put(f, "LK_Crate", -10, d, -166, 70) put(f, "AK_FieldDesk", -14, d, -90, 200) put(f, "AK_Barrier", 34, h, -84, 90) put(f, "AK_Barrier", 14, h, -84, 90) put(f, "AK_Cone", 30, h, -88, 0)
	fill(56, 72, d - 6, d - 2, -128, -104, M.Air) fill(56, 72, d - 6, d - 2.6, -128, -104, M.Water) -- black water comes up through the floor
	task.wait()
	-- old rock passage, with timber
	local a, b = V3(24, d, -178), V3(0, B.DEEP.well, -262)
	local L = (b - a).Magnitude
	local dir = (b - a).Unit
	for s = 0, L, 3 do
		local p = a + dir * s
		local c = CFrame.lookAt(p, p + dir) * CFrame.new(0, 6.6, 0)
		T:FillBlock(c, V3(17.5, 16.4, 9), air)
		if s % 9 == 0 then T:FillBall((c * CFrame.new(r:NextNumber(-3, 3), r:NextNumber(2, 5), 0)).Position, r:NextNumber(6, 8), air) end
		if s % 15 == 0 and s > 4 and s < L - 6 then local m = put(f, "TK_Timber", 0, 0, 0, 0) m:PivotTo(CFrame.lookAt(p, p + V3(dir.X, 0, dir.Z)) * CFrame.new(0, -0.3, 0)) if s % 30 == 0 then lamp(p.X, p.Y + 10, p.Z, 26, 0.7, rgb(224, 184, 128)) end end
	end
	task.wait()
	-- the well
	local w, cz = B.DEEP.well, -306
	T:FillCylinder(CFrame.new(0, w + 20, cz), 40, 46, air) T:FillBall(V3(0, w + 20, cz), 45, air) T:FillCylinder(CFrame.new(0, w - 5.4, cz), 6, 50, M.Slate)
	T:FillCylinder(CFrame.new(0, w - 14, cz), 36, 10, air)
	for i = 1, 7 do if i ~= 2 then put(f, "TK_WellWall", math.sin(math.rad(i * 45)) * 39.6, w, cz + math.cos(math.rad(i * 45)) * 39.6, i * 45) end end
	put(f, "TK_WellFloor", 0, w + 0.05, cz, 0) put(f, "TK_Well", 0, w + 0.05, cz, 0, { name = "TheWell" })
	for i = 0, 7 do local q = math.rad(i * 45 + 22.5) if i ~= 1 and i ~= 2 then put(f, "Lantern_Kasuga", math.sin(q) * 32, w, cz + math.cos(q) * 32, i * 45 + 202) lamp(math.sin(q) * 30, w + 7, cz + math.cos(q) * 30, 40, 0.9, rgb(220, 176, 122)) end end
	put(f, "Torii_Stone", 0, w, cz + 40, 0)
	lamp(0, w + 20, cz, 60, 1.3, rgb(178, 184, 194))
	for _, p in ipairs({ { 22, -286, 150 }, { -24, -326, -30 } }) do put(f, "TK_WorkLight", p[1], w + 0.1, p[2], p[3]) lamp(p[1], w + 9, p[2], 44, 0.8, rgb(232, 224, 198)) end
	-- side passage to the lift shaft
	carve(40, 94, w, w + 13, cz - 8, cz + 8) carve(76, 92, w, 34, cz - 7, cz + 7) carve(79, 89, 30, 50, cz - 6, cz + 6) fill(40, 94, w - 8, w - 2, cz - 9, cz + 9, M.Slate)
	put(f, "TK_Timber", 52, w, cz, 90) put(f, "TK_Timber", 66, w, cz, 90)
	put(f, "TK_Lift", 84, w + 0.8, cz, 90, { name = "Lift" }) put(f, "TK_Lift", 84, 44.7, cz, 90, { name = "LiftTop" })
	for _, p in ipairs({ { 84, cz - 8.6, 0 }, { 84, cz + 8.6, 0 }, { 92.4, cz, 90 } }) do put(f, "HK_Jersey", p[1], 44, p[2], p[3]) end for _, z in ipairs({ -3.4, 3.4 }) do put(f, "LK_Pallet", 76.6, 44.05, cz + z, 90) end lamp(66, w + 10, cz, 26, 0.8) lamp(84, w + 12, cz, 24, 0.7)
	for _, l in ipairs(lights) do
		local p = Instance.new("Part") p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency, p.Size, p.Position = "DeepLamp", true, false, false, false, 1, V3(0.4, 0.4, 0.4), V3(l[1], l[2], l[3])
		local q = Instance.new("PointLight") q.Color, q.Range, q.Brightness, q.Shadows, q.Parent = l[6] or rgb(222, 212, 184), l[4], l[5], false, p
		p.Parent = f
	end
	-- old stone, not cream
	for _, d in ipairs(f:GetDescendants()) do
		local lamp = d.Name == "Lantern_Kasuga_baked"
		local sa = (lamp or d.Name:sub(1, 11) == "Torii_Stone") and d:IsA("BasePart") and d:FindFirstChildOfClass("SurfaceAppearance")
		if sa then sa.Color = lamp and rgb(176, 174, 166) or rgb(140, 138, 130) end
	end
	return "under done, lights " .. #lights
end

---------------------------------------------------------------- 6. closed houses, street things, borders, forest
local PAINT = { rgb(150, 150, 146), rgb(122, 126, 130), rgb(66, 70, 76), rgb(52, 58, 70), rgb(98, 46, 40), rgb(72, 84, 78), rgb(134, 124, 104), rgb(42, 43, 46) }
function B.props()
	local t = town()
	local h, s, r = sub(t, "Buildings", true), sub(t, "Street", true), Random.new(41)
	-- closed houses between the ones you can enter. They break and fall too (damage service)
	local function house(name, x, z, yaw, skin, o) o = o or {} o.skin = skin return put(h, name, x, 0, z, yaw, o) end
	house("WK_Walkup_B", -206, -46, 180, "bone") house("WK_Zakkyo_A", -92, -43, 180, "tile") house("WK_ShopTall", 92, -45, 180, "slate") house("WK_Walkup_A", 194, -46, 180, "clay") house("WK_ShopLow", 228, -44, 180, "sage")
	house("WK_Zakkyo_B", -184, 43, 0, "ash") house("WK_ShopLow", -206, 43, 0, "bone") house("WK_House", -230, 44, 0, "clay") house("WK_ShopLow", -78, 43, 0, "tile") house("WK_Zakkyo_A", -97, 43, 0, "slate")
	house("WK_ShopLow", 78, 43, 0, "clay") house("WK_Zakkyo_B", 97, 43, 0, "bone") house("WK_House", 200, 44, 0, "ash") house("WK_House", 226, 44, 0, "sage")
	house("WK_House", -78, -122, 180, "clay") house("WK_House", -152, -122, 180, "bone") house("WK_House", -180, -124, 180, "ash") house("WK_GardenHouse", -212, -124, 180, "clay") house("WK_MachiyaShop", -232, 122, 0, "bone") house("WK_House", 72, 126, 0, "bone") house("WK_House", 200, 124, 0, "tile") house("WK_MachiyaCafe", 228, 122, 0, "ash")
	house("WK_Koban", 34, -60, 90, "hosp", { scale = 0.9 })
	local vis = SS:FindFirstChild("_KeepOld")
	if vis and vis:FindFirstChild("MoriHouse") then
		local m = vis.MoriHouse:Clone()
		local cf, z = m:GetBoundingBox()
		m:PivotTo(CFrame.new(-112, 0, -122) * CFrame.Angles(0, math.rad(180), 0) * (cf * CFrame.new(0, -z.Y / 2, 0)):ToObjectSpace(m:GetPivot()))
		K.unify(m, { skin = "clay", walls = OLDWALL }) m.Parent = h
	end
	task.wait()
	-- arcade roof over the passage from the crossing to the underpass
	for _, z in ipairs({ 41, 67 }) do put(s, "WK_Shotengai", 0, 0.3, z, 0, { scale = 1.0, prop = "arch" }) end
	-- railway: legs, deck, a train that stopped and a car that came down
	local rail = sub(t, "Railway", true)
	for x = -252, 252, 24 do put(rail, "TK_Viaduct", x, 0, 176, 0) if (x / 24) % 2 == 0.5 then put(rail, "TK_Mast", x, 20, 176, 0, { prop = "pole" }) end end
	put(rail, "TK_Train", -96, 20.9, 171, 0, { prop = "train" }) put(rail, "TK_Train", -153, 20.9, 171, 0, { prop = "train" })
	put(rail, "TK_Train", 66, 0, 0, 0, { prop = "train", name = "FallenCar" }):PivotTo(CFrame.new(64, 9.6, 146) * CFrame.Angles(0, math.rad(98), 0) * CFrame.Angles(math.rad(7), 0, math.rad(-21)))
	task.wait()
	-- cars: along the kerbs, some across the road. Street stays open for armour (18 studs at least)
	local CARS = { "HK_Sedan", "HK_Hatch", "HK_Van", "HK_Sedan", "HK_Hatch", "HK_BoxTruck" }
	local function car(name, x, z, yaw, o) o = o or {} o.prop, o.tint = "car", o.tint or PAINT[r:NextInteger(1, #PAINT)] return put(s, name, x, 0.25, z, yaw, o) end
	for _, c in ipairs({ { -186, 1 }, { -146, 1 }, { -134, -1 }, { -92, 1 }, { -74, -1 }, { -48, 1 }, { 46, -1 }, { 70, 1 }, { 140, 1 }, { 164, -1 }, { 186, 1 }, { 210, -1 } }) do car(CARS[r:NextInteger(1, #CARS)], c[1], c[2] * 15.6 + r:NextNumber(-0.8, 0.8), 90 * c[2] + r:NextNumber(-7, 7)) end
	car("HK_Van", -126, 13.4, 97) car("HK_Sedan", 141, -14.4, 84) put(s, "HK_Bus", 100, 0.25, -11.6, 95, { prop = "car" }) put(s, "HK_Bus", -34, 0.25, -68, 12, { prop = "car" })
	for _, c in ipairs({ { -200, -94, 80 }, { -66, -96, 100 }, { 70, -84, 94 }, { 220, -96, 78 }, { -92, 96, 86 }, { 84, 84, 104 }, { 186, 96, 92 }, { -196, 84, 70 }, { -118, -52, 4 }, { 118, 54, 176 }, { 86, -118, 0 }, { 98, -118, 4 }, { 96, -142, 182 }, { 208, -128, 90 }, { 208, -140, 92 }, { 222, -150, 80 } }) do car(CARS[r:NextInteger(1, #CARS)], c[1], c[2], c[3] + r:NextNumber(-6, 6)) end
	for _, c in ipairs({ { "TD_Sedan", 18, 14, 80 }, { "TD_Van", -104, 12, 96 }, { "TD_Hatch", 178, -12, 80 }, { "TD_BoxTruck", -168, 13, 92 } }) do put(s, c[1], c[2], 0.25, c[3], c[4], { tint = PAINT[r:NextInteger(1, #PAINT)], prop = "wreck" }) end
	task.wait()
	-- pavements. Two rows on each side: by the wall and by the kerb
	local WALLSIDE = { { "LK_VendingMachine", 3.4, 6 }, { "TS_Bins", 7, 3 }, { "TS_Crates", 5, 3 }, { "TS_Pots", 8.6, 4 }, { "TS_Bikes", 11, 3 }, { "AK_TrashBags", 4, 4 }, { "TS_Board", 3, 3 }, { "TS_Scooter", 3, 2 }, { "LK_Crate", 5, 1 } }
	local KERB = { { "TS_Fence", 8.4, 9 }, { "TS_Sign", 1, 2 }, { "TK_Planter", 9.4, 3 }, { "TS_PostBox", 2.6, 1 }, { "TS_Bike", 5, 2 }, { "WK_ParkBench", 9, 2 }, { "TS_Bags", 6, 2 }, { "TS_Stroller", 3, 1 } }
	local function pick(list) local n = 0 for _, q in ipairs(list) do n += q[3] end local v = r:NextNumber(0, n) for _, q in ipairs(list) do v -= q[3] if v <= 0 then return q end end return list[1] end
	local function clear(x) return math.abs(x) > 33 and math.abs(math.abs(x) - 118) > 17 end
	for sd = -1, 1, 2 do
		local face = sd < 0 and 180 or 0 -- they look at the road
		local x = -232
		while x < 236 do
			local q = pick(WALLSIDE)
			if clear(x) and clear(x + q[2]) then put(s, q[1], x + q[2] / 2, PAVE, sd * 26.6, face, { prop = "small", rnd = true }) end
			x += q[2] + r:NextNumber(3, 13)
		end
		x = -236
		while x < 238 do
			local q = pick(KERB)
			if clear(x) and clear(x + q[2]) then put(s, q[1], x + q[2] / 2, PAVE, sd * 21.8, face, { prop = "small" }) end
			x += q[2] + r:NextNumber(0.4, 7)
		end
		for x_ = -224, 224, 64 do if clear(x_) then put(s, "HK_Lamp", x_, PAVE, sd * 21.4, sd < 0 and 180 or 0, { prop = "pole" }) end end
		for _, x_ in ipairs({ -192, -68, 60, 176 }) do put(s, "Fir_Medium", x_, PAVE - 0.3, sd * 24, x_, { prop = "tree", scale = 0.55 }) end
	end
	task.wait()
	put(s, "TS_BusStop", -74, PAVE, -25.4, 180, { prop = "small" }) put(s, "TS_BusStop", 148, PAVE, 25.4, 0, { prop = "small" })
	put(s, "TS_Phone", 32, PAVE, 26, 0, { prop = "small" }) put(s, "TS_Phone", -170, PAVE, -26, 180, { prop = "small" }) dressSigns(put(s, "TS_Kiosk", -32, 0.3, -34, 90, { prop = "small" }), { { { "NEWS  ·  TOBACCO", 0.55 }, { "新聞・たばこ", 0.45 } }, GREEN })
	for _, p in ipairs({ { -21, -21, 0 }, { 21, -21, -90 }, { 21, 21, 180 }, { -21, 21, 90 } }) do put(s, "TS_TrafficLight", p[1], PAVE, p[2], p[3], { prop = "pole" }) end
	-- lanes: power poles, gas, dumpsters, air of a back street
	for sd = -1, 1, 2 do
		for x = -226, 226, 44 do if math.abs(math.abs(x) - 118) > 16 then put(s, "WK_Pole", x, 0.2, sd * 101, sd < 0 and 0 or 180, { prop = "pole" }) end end
		local x = -230
		while x < 232 do
			local q = pick({ { "TS_Gas", 4, 4 }, { "TS_Dumpster", 9, 3 }, { "AK_TrashBags", 4, 4 }, { "TS_Crates", 5, 3 }, { "LK_Pallet", 5, 2 }, { "TS_Bins", 7, 1 }, { "TF_Pallet", 5, 1 } })
			if math.abs(math.abs(x) - 118) > 18 and math.abs(x) > 32 then put(s, q[1], x + q[2] / 2, 0.1, sd * 72.6, sd < 0 and 0 or 180, { prop = "small" }) end
			x += q[2] + r:NextNumber(6, 26)
		end
	end
	for _, p in ipairs({ { -44, -112, 0 }, { 44, -112, 0 }, { -44, 112, 0 }, { 44, 112, 0 } }) do put(s, "HK_Lamp", p[1], 0.3, p[2], p[1] < 0 and 90 or -90, { prop = "pole" }) put(s, "Fir_Medium", p[1] * 1.28, 0, p[2] + (p[2] < 0 and -10 or 10), p[1], { prop = "tree", scale = 0.6 }) end
	for _, p in ipairs({ { -22, -122, 20 }, { 24, -128, -30 }, { -30, 118, 10 }, { 28, 122, 200 } }) do put(s, "TS_Bags", p[1], 0.3, p[2], p[3], { prop = "small" }) end
	put(s, "LK_Yatai", 30, 0.3, 112, 160, { prop = "small" }) put(s, "WK_ParkBench", -34, 0.3, -138, 90, { prop = "small" }) put(s, "WK_ParkBench", 34, 0.3, -134, -90, { prop = "small" })
	-- the hospital was a triage post: tents, stretchers, families
	put(s, "SW_Refugee", -40, 0.3, -124, 90, { prop = "small" }) put(s, "SW_Refugee", 40, 0.3, -122, -90, { prop = "small" }) for _, p in ipairs({ { -14, -118, 10 }, { -8, -124, 60 }, { 12, -116, -20 }, { 16, -126, 5 } }) do put(s, "SW_Stretcher", p[1], 0.3, p[2], p[3], { prop = "small" }) end
	put(s, "SW_Speaker", -52, 0, -112, 0, { prop = "pole" }) put(s, "SW_Speaker", 52, 0, 110, 0, { prop = "pole" })
	-- what the war put on the road
	local w = sub(t, "Defences", true)
	for _, p in ipairs({ { -172, -14.6, 90 }, { -140, 14.4, 86 }, { -28, -15, 97 }, { -30, 15, 86 }, { 30, 15, 94 }, { 29, -15, 84 }, { 156, -14.4, 94 }, { 172, 14.6, 90 }, { 214, 15, 90 }, { 214, -15, 90 }, { -15, -84, 0 }, { 15.4, -84, 8 }, { -15, 98, 0 }, { 15, 97, -8 } }) do put(w, "HK_Jersey", p[1], 0.25, p[2], p[3], { prop = "heavy" }) end
	for _, p in ipairs({ { -194, 14.5, 0 }, { -160, -13.5, 40 }, { 196, 14.5, 10 }, { 190, -14.5, 60 }, { -70, 14, 20 }, { 76, -14, 70 }, { -128, 27, 0 }, { 128, -29, 30 } }) do put(w, "TK_Hedgehog", p[1], 0.25, p[2], p[3], { prop = "heavy" }) end
	for _, p in ipairs({ { -184, -14, 90 }, { 184, 14, 90 }, { -46, -90, 90 }, { 48, 90, 90 }, { -86, 90, 90 }, { 88, -92, 90 } }) do put(w, "TK_Wire", p[1], 0.25, p[2], p[3], { prop = "small" }) end
	for _, p in ipairs({ { -22, 3 }, { 100, 6 }, { -96, -12 }, { -58, 90 }, { 62, -92 }, { 216, 0 }, { 8, -56 }, { -160, 12 } }) do put(w, "TK_Crater", p[1], 0.22, p[2], r:NextNumber(0, 360), { scale = r:NextNumber(0.6, 0.95) }) end
	for _, p in ipairs({ { -24, -92, 0 }, { 26, -96, 20 }, { -20, 108, 180 }, { 22, 110, 200 }, { 120, -34, 90 }, { -120, 34, -90 } }) do put(w, "LK_Hesco", p[1], 0.2, p[2], p[3], { prop = "heavy" }) put(w, "LK_Hesco", p[1] + 5.2, 0.2, p[2], p[3], { prop = "heavy" }) end
	task.wait()
	return "props " .. #s:GetChildren() .. " houses " .. #h:GetChildren()
end

function B.border()
	local t = town()
	local e = sub(t, "Edge", true)
	local r = Random.new(77)
	-- west: Sakura's gate and camp
	dressSigns(put(e, "SW_Gate", -247, 0.2, 0, -90), { { { "YOMIKAWA  夜見川", 0.6 }, { "NORTHERN COMMAND  ·  QUARANTINE LINE", 0.4 } }, RED })
	for _, z in ipairs({ -43, -83, -123, 43, 83, 123, 158 }) do dressSigns(put(e, "SW_Wall", -250, -0.2, z, -90)) end
	put(e, "SW_Tower", -238, 0, -28, -90, { prop = "arch" }) put(e, "SW_Tower", -238, 0, 30, -90, { prop = "arch" })
	put(e, "SW_Barracks", -290, 0, -50, 90) put(e, "SW_Barracks", -290, 0, 48, 90) put(e, "SW_Howitzer", -318, 0, -26, -90) put(e, "SW_Shells", -304, 0, -30, 0) put(e, "SW_Flag", -268, 0, -18, 0) put(e, "SW_FlagFed", -268, 0, 18, 0)
	-- east: the quay, containers, what is left of the ferry company
	put(e, "ContainerStack", 246, 0.2, -112, 0, { prop = "box" }) put(e, "ContainerStack", 246, 0.2, 112, 0, { prop = "box" }) for _, p in ipairs({ { 240, -62, 84 }, { 244, 56, 95 }, { 232, 134, 20 } }) do put(e, "ShippingContainer", p[1], 0.2, p[2], p[3], { prop = "box" }) end
	-- behind the railway: a dark row of the next district, too far to reach
	for _, b in ipairs({ { "WK_Mansion", -190, 226, 0, "ash" }, { "WK_Office", -120, 232, 0, "slate" }, { "WK_Mansion", -40, 228, 0, "tile" }, { "WK_Walkup_B", 30, 224, 0, "clay" }, { "WK_Office", 96, 234, 0, "ash" }, { "WK_Mansion", 176, 228, 0, "bone" }, { "WK_Zakkyo_A", 226, 222, 0, "slate" }, { "WK_Walkup_B", -246, 224, 0, "bone" } }) do local m = put(e, b[1], b[2], 0, b[3], b[4], { skin = b[5], shadow = false }) for _, d in ipairs(m:GetDescendants()) do if d:IsA("BasePart") then d.CanCollide, d.CanTouch = false, false end end end
	task.wait()
	-- forest on the hills
	local rp = RaycastParams.new() rp.FilterType, rp.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { T }
	local f = sub(t, "Forest", true)
	local n = 0
	local function tree(x, z, big)
		local hit = workspace:Raycast(V3(x, 260, z), V3(0, -400, 0), rp)
		if not hit or hit.Material == M.Water then return end
		n += 1
		local m = put(f, r:NextNumber() < 0.55 and "Cedar_Tall" or "Fir_Medium", x, hit.Position.Y - 0.6, z, r:NextNumber(0, 360), { scale = r:NextNumber(0.8, 1.35) * (big or 1), shadow = false })
		for _, d in ipairs(m:GetDescendants()) do if d:IsA("BasePart") then d.CanCollide, d.CanTouch, d.CanQuery = false, false, false end end
	end
	for x = -340, 250, 23 do for z = 250, 296, 23 do tree(x + r:NextNumber(-8, 8), z + r:NextNumber(-8, 8)) end end
	for z = -430, 230, 23 do for x = -372, -318, 24 do tree(x + r:NextNumber(-8, 8), z + r:NextNumber(-8, 8)) end end
	for x = -330, 250, 25 do for z = -440, -412, 24 do tree(x + r:NextNumber(-9, 9), z + r:NextNumber(-8, 8), 1.15) end end
	for _, a in ipairs({ { -300, -212, -400, -190 }, { 206, 252, -400, -196 } }) do for x = a[1], a[2], 22 do for z = a[3], a[4], 26 do tree(x + r:NextNumber(-7, 7), z + r:NextNumber(-7, 7)) end end end
	task.wait()
	-- nobody walks out of the world
	local bd = sub(t, "Bounds", true)
	local function stop(x0, x1, y0, y1, z0, z1) local p = Instance.new("Part") p.Name, p.Anchored, p.Transparency, p.CanQuery, p.CanTouch, p.CastShadow = "Stop", true, 1, false, false, false p.Size, p.Position, p.Parent = V3(x1 - x0, y1 - y0, z1 - z0), V3((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), bd end
	stop(-253, -251, -4, 90, -204, 190) stop(263.4, 265, -20, 90, -204, 190) stop(-253, 265, -4, 90, 187, 189) stop(-253, -60, -4, 40, -206, -204) stop(60, 265, -4, 40, -206, -204)
	return "border, trees " .. n
end
---------------------------------------------------------------- 7. what the game needs: arrival, the dead, chests, notes, ways out, war points
B.CONVOY = V3(-214, 0.25, 0)
B.PAD = { roof = CFrame.new(0, PAVE + 39 + 0.62, -166.6), yard = CFrame.new(120, 44.72, -306) * CFrame.Angles(0, math.rad(90), 0) }
local function ground(x, z, from, to)
	local rp = RaycastParams.new()
	rp.FilterType, rp.RespectCanCollide = Enum.RaycastFilterType.Exclude, true
	rp.FilterDescendantsInstances = { workspace:FindFirstChild("Items"), workspace:FindFirstChild("LootContainers"), town():FindFirstChild("Bounds") }
	local hit = workspace:Raycast(V3(x, from or 90, z), V3(0, to or -140, 0), rp)
	return hit and hit.Position, hit
end
B.ground = ground
local function mark(parent, name, pos, size, at)
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Transparency = name, true, false, false, false, false, 1
	p.Size = size or V3(2, 0.2, 2)
	if typeof(pos) == "CFrame" then p.CFrame = pos else p.Position = pos end
	for k, v in pairs(at or {}) do p:SetAttribute(k, v) end
	p.Parent = parent
	return p
end
local function east(x, y, z, deg) return CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(deg or -90), 0) end -- -90 = looks east
function B.arrive()
	for _, n in ipairs({ "SurvivalSpawn", "WardSpawn" }) do local p = workspace:FindFirstChild(n) if p then p.CFrame = east(-198, 0.9, 3) p.Transparency, p.CanCollide = 1, false end end
	local dc = workspace:FindFirstChild("DropConvoy")
	if dc then
		for _, v in ipairs(dc:GetChildren()) do
			if v:IsA("Model") then local cf = east(-222, 0.3, -8, 90) v:PivotTo(cf) v:SetAttribute("Parked", cf) end
		end
		dc:SetAttribute("Drive", 74)
	end
	-- vehicles to drive
	local vs = sub(workspace, "VehicleSpawns", true)
	for _, v in ipairs({ { "HMV_Gate", -206, 0.35, -13, -90 }, { "HMV_School", -118, 0.35, 74, 0 }, { "HMV_Hospital", 72, 0.35, -132, 180 }, { "HMV_Harbour", 214, 0.35, 0, 90 } }) do mark(vs, v[1], east(v[2], v[3], v[4], v[5]), V3(2, 0.2, 4), { Vehicle = "TLN_HMV" }) end
	mark(sub(workspace, "AircraftSpawns", true), "Raijin_Pad", east(-80, 0.3, 138, 180), V3(4, 1, 4), { Vehicle = "TLN_Raijin" })
	return "arrival"
end
function B.dead()
	local f, n = sub(workspace, "ZombieSpawns", true), 0
	local function try(x, z)
		local p, hit = ground(x, z)
		if p and p.Y > -1.5 and p.Y < 2.5 and not workspace:Raycast(p + V3(0, 0.6, 0), V3(0, 12, 0)) then mark(f, "Spawner", p + V3(0, 0.8, 0), V3(6, 1.5, 6), { Street = true }) n += 1 end
	end
	for x = -232, 240, 26 do for _, z in ipairs({ -92, 92, -4, 10 }) do try(x + (z % 7), z) end end
	for x = -236, 240, 30 do try(x, -150) try(x, 150) try(x, -116) try(x, 112) end
	for _, x in ipairs({ -118, 118 }) do for _, z in ipairs({ -58, -36, 36, 58 }) do try(x, z) end end
	for z = -110, 110, 30 do try(246, z) end
	local d = sub(workspace, "DeepSpawns", true)
	local h, g, w = B.DEEP.hall + 1.2, B.DEEP.dig + 1.2, B.DEEP.well + 1.4
	for _, p in ipairs({ { 30, h, 204 }, { -30, h, 204 }, { -30, h, 168 }, { 5, h, 60 }, { 44, h, 20 }, { 24, h, 100 }, { 24, h, 128 }, { 24, h, -40 }, { 24, h, -6 }, { 60, g, -170 }, { -16, g, -170 }, { 64, g, -98 }, { -16, g, -98 }, { 38, g, -172 }, { 4, g, -150 } }) do mark(d, "Deep", V3(p[1], p[2], p[3])) end
	for i = 0, 5 do local q = math.rad(i * 60 + 10) mark(d, "Deep", V3(math.sin(q) * 28, w, -306 + math.cos(q) * 28)) end
	for _, p in ipairs({ { -104, -268 }, { 104, -372 }, { -64, -384 }, { 126, -262 }, { 40, -248 }, { -40, -248 } }) do mark(d, "High", V3(p[1], 45.4, p[2])) end
	-- barrels that blow up
	local b, k = sub(workspace, "ExplosiveBarrels", true), 0
	for _, p in ipairs({ { -136, 27 }, { -138, 29 }, { 134, 27 }, { 136, 29.4 }, { 200, -27 }, { -64, 27.4 }, { 98, -72 }, { 101, -71 }, { -104, 72 }, { 184, 72 }, { 187, 73 }, { 236, 30 }, { 238, 33 }, { 236, -96 }, { -40, -140 }, { 70, 110 }, { 72, 108 }, { -98, 110 }, { -230, 70 }, { 20, 74 } }) do
		local y = ground(p[1], p[2])
		if y then local m = put(b, "LK_Barrel", p[1], y.Y, p[2], p[1] * 31) m.Name = "ExplosiveBarrel" m:SetAttribute("ExplosiveBarrel", true) m:SetAttribute("OwnKit", "LK_Barrel") CS:AddTag(m, "ExplosiveBarrel") k += 1 end
	end
	return ("street spawns %d, deep %d, barrels %d"):format(n, #d:GetChildren(), k)
end

local LOOTMIX = {
	ward = { Loot_FirstAid = 6, Loot_Relief = 3, Loot_AmmoCan = 2 }, lobby = { Loot_FirstAid = 4, Loot_Relief = 3, Loot_AmmoCan = 2 }, police = { Loot_RifleCase = 3, Loot_AmmoCan = 5, Loot_FirstAid = 1 },
	store = { Loot_Relief = 4, Loot_AmmoCan = 4, Loot_RifleCase = 2 }, office = { Loot_AmmoCan = 4, Loot_Relief = 2, Loot_FirstAid = 2, Loot_RifleCase = 1 }, flat = { Loot_FirstAid = 3, Loot_Relief = 3, Loot_AmmoCan = 3 },
	school = { Loot_Relief = 4, Loot_AmmoCan = 3, Loot_FirstAid = 2 }, shop = { Loot_Relief = 5, Loot_AmmoCan = 3, Loot_FirstAid = 2 }, arcade = { Loot_AmmoCan = 4, Loot_Relief = 3 },
}
local LTABLE = { Loot_FirstAid = "Medical", Loot_Relief = "Supply", Loot_AmmoCan = "Supply", Loot_RifleCase = "Weapon", Loot_Duffel = "Weapon" }
local function chest(kind, cf, o) -- cf = floor point at the wall, front = -Z
	o = o or {}
	local f = workspace.LootContainers
	local m = SS.LootTemplates[kind]:Clone()
	if o.scale then m:ScaleTo(o.scale) end
	m:PivotTo(cf * CFrame.new(0, kind == "Loot_FirstAid" and 3.2 or 0.02, -(m:GetAttribute("BackZ") or 0)))
	for _, d in ipairs(m:GetDescendants()) do if d:IsA("BasePart") then d.Anchored = true end end
	m.Name = o.name or kind
	m:SetAttribute("LootTable", o.table or LTABLE[kind])
	if o.key then m:SetAttribute("RequiresKey", o.key) end
	m:SetAttribute("MapPos", cf.Position)
	m.Parent = f
	return m
end
function B.chests()
	local f = sub(workspace, "LootContainers", true)
	local r, n, per = Random.new(515), 0, {}
	local list = table.clone(B.loot)
	for i = #list, 2, -1 do local j = r:NextInteger(1, i) list[i], list[j] = list[j], list[i] end
	for _, l in ipairs(list) do
		local key = l[2] .. l[3]
		local cap = (l[2] == "Hospital" or l[2] == "School") and 5 or 3
		if (per[key] or 0) < cap then
			per[key] = (per[key] or 0) + 1
			local mix, tot = LOOTMIX[l[4]] or LOOTMIX.office, 0
			for _, v in pairs(mix) do tot += v end
			local v, pick = r:NextNumber(0, tot), nil
			for _, k in ipairs({ "Loot_AmmoCan", "Loot_FirstAid", "Loot_Relief", "Loot_RifleCase" }) do if mix[k] then v -= mix[k] if v <= 0 then pick = k break end end end
			chest(pick or "Loot_AmmoCan", l[1] * CFrame.new(0, 0.05, 1.8))
			n += 1
		end
	end
	local h, d = B.DEEP.hall, B.DEEP.dig
	-- under the ground and up at the castle
	chest("Loot_Duffel", CFrame.new(-30, h, 209.2) , { name = "Underpass_Duffel" }) chest("Loot_AmmoCan", CFrame.new(-20, h, 209.2), { name = "Underpass_AmmoCan", table = "Armory" }) chest("Loot_Relief", CFrame.new(16, h, 209.2)) chest("Loot_FirstAid", CFrame.new(30, h, 209.4))
	chest("Loot_RifleCase", CFrame.new(20, h, 64) * CFrame.Angles(0, 0, 0)) chest("Loot_FirstAid", CFrame.new(47.3, h, 40) * CFrame.Angles(0, math.rad(90), 0)) chest("Loot_AmmoCan", CFrame.new(2, h, 17.4) * CFrame.Angles(0, math.rad(180), 0))
	chest("Loot_Relief", CFrame.new(44, d, -100) * CFrame.Angles(0, math.rad(80), 0)) chest("Loot_RifleCase", CFrame.new(0, d, -118) * CFrame.Angles(0, math.rad(200), 0), { name = "Vault_RifleCase", table = "Armory" }) chest("Loot_Relief", CFrame.new(8, d, -168) * CFrame.Angles(0, math.rad(20), 0))
	chest("Loot_Relief", CFrame.new(60, 44, -262) * CFrame.Angles(0, math.rad(150), 0)) chest("Loot_AmmoCan", CFrame.new(63.5, 44, -264) * CFrame.Angles(0, math.rad(200), 0))
	-- the two lockers that need a key, and the note places
	local function wall(id, floor) for i, l in ipairs(list) do if l[2] == id and l[3] == floor and not l.used then l.used = true return l[1] end end end
	local function clearAt(cf) for _, c in ipairs(f:GetChildren()) do local p = c:GetAttribute("MapPos") if p and (p - cf.Position).Magnitude < 5 then c:Destroy() n -= 1 end end return cf * CFrame.new(0, 0.05, 1.8) end
	chest("Loot_Locker", clearAt(wall("Police", 1)), { name = "EvidenceLocker", table = "Evidence", key = "PoliceKey" }):SetAttribute("WardSecretProp", true)
	chest("Loot_Locker", clearAt(wall("Warehouse", 1)), { name = "ArmoryCabinet", table = "Armory", key = "ArmoryKey" }):SetAttribute("WardSecretProp", true)
	-- safes
	local sec = sub(workspace, "WardSecrets")
	local sf = sub(sec, "Safes", true)
	for _, q in ipairs({ { "ShopSafe", "Pharmacy", 1 }, { "RelaySafe", "GameStation", 3 } }) do
		local cf = clearAt(wall(q[2], q[3]))
		local m = SS.LootTemplates.Loot_Safe:Clone()
		m:ScaleTo(1.5) m:PivotTo(cf) m.Name = q[1]
		for _, p in ipairs(m:GetDescendants()) do if p:IsA("BasePart") then p.Anchored = true end end
		m:SetAttribute("SafeId", q[1]) m:SetAttribute("WardSecretProp", true) m.Parent = sf
	end
	-- notes: a clipboard on a small desk
	local nf = sub(sec, "Files", true)
	local function note(id, cf)
		local desk = put(nf, "AK_FieldDesk", 0, 0, 0, 0, { name = "Desk_" .. id })
		local dcf, ds = desk:GetBoundingBox()
		desk:PivotTo(cf * CFrame.new(0, 0, -1.4) * CFrame.new(0, 0, 0) * (dcf * CFrame.new(0, -ds.Y / 2, 0)):ToObjectSpace(desk:GetPivot()))
		local top = desk:GetBoundingBox()
		local rp = RaycastParams.new() rp.FilterType, rp.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { desk }
		local hit
		for _, x in ipairs({ -1.6, 0, 1.6 }) do local q = (top * CFrame.new(x, 6, -0.4)).Position local g = workspace:Raycast(q, V3(0, -9, 0), rp) if g and (not hit or g.Position.Y < hit.Position.Y) and g.Position.Y > cf.Position.Y + 1.5 then hit = g end end
		local m = SS.LootTemplates.Loot_Clipboard:Clone()
		m:ScaleTo(1.35)
		m:PivotTo((cf - cf.Position + (hit and hit.Position or (cf.Position + V3(0, 3, 0)))) * CFrame.new(0, 0.02, 0.8) * CFrame.Angles(0, math.rad(12), 0))
		for _, p in ipairs(m:GetDescendants()) do if p:IsA("BasePart") then p.Anchored = true end end
		m.Name = "File_" .. id m:SetAttribute("FileId", id) m:SetAttribute("WardSecretProp", true) m.Parent = nf
	end
	for _, q in ipairs({ { "ClinicLog", "Hospital", 1 }, { "MoriNote", "Hospital", 3 }, { "ShopNote", "Pharmacy", 2 }, { "DiaryPage", "Hotel", 2 }, { "EvacOrder", "HarbourOffice", 1 }, { "RelayLog", "GameStation", 3 }, { "DutyRoster", "School", 2 }, { "PatrolNotebook", "Danchi", 2 } }) do
		local cf = wall(q[2], q[3]) or wall(q[2], 1)
		note(q[1], clearAt(cf))
	end
	note("NoiseMemo", CFrame.new(44, 0.35, -146) * CFrame.Angles(0, math.rad(200), 0))
	note("ShrineDiary", CFrame.new(-66, 44.1, -254) * CFrame.Angles(0, math.rad(160), 0))
	return ("chests %d, notes %d, safes %d"):format(#f:GetChildren(), #nf:GetChildren() / 2, #sf:GetChildren())
end
function B.exits()
	local ep = workspace.ExtractionPoints
	local function move(point, to)
		local c = point:FindFirstChild("Center")
		local d = to - c.Position
		for _, p in ipairs(point:GetDescendants()) do if p:IsA("BasePart") then p.CFrame += d end end
		point:SetAttribute("MapPos", to)
	end
	local function hide(point, names) for _, p in ipairs(point:GetChildren()) do if p:IsA("BasePart") and (p.Name == "Marker" or names[p.Name]) then if p.Name == "Marker" then p:Destroy() else p.Transparency, p.CastShadow, p.CanCollide = 1, false, false end end end local o = point:FindFirstChild("Kit") if o then o:Destroy() end local k = Instance.new("Model") k.Name, k.Parent = "Kit", point return k end
	local lz, cv = ep.EvacLZ, ep.Convoy
	local k = hide(lz, { SignalCase = true, CaseStripe = true, Center = true })
	move(lz, B.PAD.roof.Position + V3(0, 0.1, 0))
	local c = lz.SignalCase.Position
	local kit = put(k, "LK_Crate", c.X, lz.Center.Position.Y - 0.1, c.Z, 90)
	kit:SetAttribute("Part", "Crate")
	lz:SetAttribute("Radius", 19) lz:SetAttribute("HeightRange", 9)
	k = hide(cv, { Radio = true, PostBase = true, Pole = true, Center = true, Flare = true })
	for _, d in ipairs(cv.Flare:GetDescendants()) do if d:IsA("Light") then d.Enabled = false end end
	move(cv, B.CONVOY + V3(0, 0.1, 0))
	local rp = V3(-228, 0.95, 25.5)
	for _, n in ipairs({ "Radio", "PostBase", "Pole" }) do cv[n].Position = rp + V3(0, 3, 0) end cv.Flare.Position = rp + V3(0, 6, 0)
	put(k, "AK_FieldDesk", rp.X, 0.85, rp.Z, 180)
	local rad = put(k, "WK_Radio", rp.X, 4, rp.Z, 180)
	local dcf, ds = k.AK_FieldDesk:GetBoundingBox() local g = workspace:Raycast(rp + V3(0, 9, 0), V3(0, -10, 0)) if g then rad:PivotTo(rad:GetPivot() + V3(0, g.Position.Y - 4, 0)) end
	cv:SetAttribute("Radius", 21)
	workspace:SetAttribute("KestrelLanded", B.PAD.roof) workspace:SetAttribute("KestrelRunH", 58) workspace:SetAttribute("KestrelOrbitH", 118)
	-- flare guns and radios lie in fixed places
	local xk = sub(workspace, "ExtractionKit", true)
	local function kitSpot(name, item, id, floor, i) local n = 0 for _, q in ipairs(B.spots) do if q[2] == id and q[3] == floor then n += 1 if n == i then mark(xk, name, q[1].Position + V3(1.5, 0.3, 0), V3(1, 0.2, 1), { Item = item }) return end end end end
	kitSpot("PoliceDesk", "FieldRadio", "Police", 2, 4) kitSpot("HarbourDesk", "FieldRadio", "HarbourOffice", 2, 5) kitSpot("SchoolDesk", "FieldRadio", "School", 1, 6) kitSpot("HospitalWard", "FlareGun", "Hospital", 2, 9) kitSpot("StoreRoom", "FlareGun", "Marutoku", 3, 5)
	return "exits, kit spots " .. #xk:GetChildren()
end
function B.people()
	local f = sub(workspace, "AllyPosts", true)
	local function post(name, x, y, z, yaw, a) mark(f, name, CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw or 0), 0), V3(2, 0.2, 2), a) end
	post("Convoy_A", -232, 1, 21, -90, { Callsign = "Lt. Aoki", Kit = "Officer", Weapon = "Handgun", Unit = "2nd Company · LIEUTENANT", Lines = "The trucks still run. Come back when you're done out there.|Hoshizora Street is east of here. Straight on.|Two ways out: my trucks at this gate, or the helicopter on the hospital roof." })
	post("Convoy_B", -232, 1, -21, -90, { Callsign = "Pvt. Endo", Weapon = "SMG", PatrolTo = V3(-196, 1, -21) })
	post("Drop_A", -188, 1, 21, 180, { Callsign = "Cpl. Fujita", Weapon = "M4", Lines = "Welcome to Yomikawa. Stay together and keep your noise down.|Search the houses, then find a way out. Don't get greedy.|Walls here don't stop a tank. Nothing here does." })
	post("Drop_Police", -146, 1, -25, 180, { Callsign = "Officer Sato", Kit = "Police", RoamRadius = 8, Lines = "Sato, Yomikawa police. Still on duty. Nobody told me to stop.|Keep to the main street. The back lanes are where they wait.|Need rounds? Ask. I've more than I can fire." })
	post("LZ_A", -20, 0.6, -134, 180, { Callsign = "Sgt. Okada", Weapon = "M4", Lines = "The helicopter lands on the hospital roof. Take the stairs.|Don't call the bird until everyone's up there." })
	post("LZ_B", 22, 0.6, -132, 180, { Callsign = "Pvt. Ueda", Weapon = "Shotgun" })
	post("Hospital_A", -8, 1, -139, 180, { Callsign = "Cpl. Ito", Weapon = "M4", Lines = "The upper floors stay shut. Doctor's orders.|Whatever's up there was patients once." })
	post("Hospital_B", 10, 1, -137, 180, { Callsign = "Cpl. Kudo", Kit = "Medic", Weapon = "SMG" })
	post("Clinic_Doctor", 0, 1.2, -158, 180, { Callsign = "Dr. Mori", Kit = "Doctor", RoamRadius = 5, Lines = "I locked the stairs myself. Don't go up unless you have to.|Bed three sat up at 23:30. I wrote it down because I didn't believe it.|If they bit you, tell me now. Not later." })
	post("FieldPost_A", -14, 0.6, 108, 0, { Callsign = "Sgt. Kato", Weapon = "M4", Lines = "This underpass was a shelter. Nobody down there answers now.|The big shutter at the back is army work. Ask yourself why.|The arcade has its own generator. That screen is all we've got left." })
	post("FieldPost_B", 14, 0.6, 110, 0, { Callsign = "Pvt. Hayashi", Weapon = "SMG" })
	post("FieldPost_Fire", -26, 0.6, 118, 20, { Callsign = "Lt. Hara", Kit = "Firefighter", RoamRadius = 10, Unit = "夜見川消防 · STATION 2" })
	post("FieldPost_Worker", 32, 0.6, 120, -30, { Callsign = "Takeda", Kit = "Worker", RoamRadius = 6, Lines = "They told us it was a car park. You don't dig a car park that deep.|I worked the pumps. When the water turned black we ran." })
	return "people " .. #f:GetChildren()
end
function B.war()
	local f = workspace:FindFirstChild("WarMap")
	if not f then return "no WarMap" end
	local n = 0
	for name, p in pairs({ Base1 = east(222, 1, 0, 90), Base2 = east(-222, 1, 0, -90), A = CFrame.new(0, 0.5, -128), B = CFrame.new(0, 0.5, 0), C = CFrame.new(0, 0.5, 114), Line1 = CFrame.new(112, 0.5, 0), Line2 = CFrame.new(0, 0.5, 0), Line3 = CFrame.new(0, 0.5, -128), Line4 = CFrame.new(-176, 0.5, 0) }) do
		local m = f:FindFirstChild(name)
		if m then if m:IsA("Model") then m:PivotTo(p) else m.CFrame = p end n += 1 end
	end
	local L = { A = "HOSPITAL", B = "CROSSING", C = "UNDERPASS", Line1 = "HARBOUR STREET", Line2 = "CROSSING", Line3 = "HOSPITAL", Line4 = "ARMY GATE" }
	for k, v in pairs(L) do if f:FindFirstChild(k) then f[k]:SetAttribute("Label", v) end end
	return "war points " .. n
end
-- the big screen on the arcade's roof, the generator, the rooms that sound like inside
function B.extras()
	local t = town()
	local gs = t.Blocks.GameStation
	local old = gs:FindFirstChild("Vision") if old then old:Destroy() end
	local scr = put(gs, "HK_Billboard", -54, PAVE + 39, -33.5, 180, { name = "Vision", scale = 0.9 })
	for _, a in ipairs(scr.Root:GetChildren()) do
		if a:IsA("Attachment") and a:GetAttribute("Kind") == "sign" then
			local s = a:GetAttribute("Size") * 0.9
			local p = print_(scr, a.WorldCFrame, V3(s.X, s.Y, 0.05))
			local g = Instance.new("SurfaceGui")
			g.Name, g.Face, g.SizingMode, g.PixelsPerStud, g.LightInfluence, g.MaxDistance = "WardScreen", Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.PixelsPerStud, 16, 0.75, 420
			local fr = Instance.new("Frame") fr.Size, fr.BorderSizePixel, fr.BackgroundColor3, fr.Parent = UDim2.fromScale(1, 1), 0, rgb(12, 12, 16), g
			for _, q in ipairs({ { "Text", 0.12, 0.5, 700 }, { "Sub", 0.66, 0.2, 500 } }) do local l = Instance.new("TextLabel") l.Name, l.BackgroundTransparency, l.TextScaled, l.TextColor3, l.FontFace = q[1], 1, true, BONE, Font.new(OSW, Enum.FontWeight.Bold) l.Position, l.Size, l.Text, l.Parent = UDim2.fromScale(0.04, q[2]), UDim2.fromScale(0.92, q[3]), "", fr end
			g.Parent = p
			CS:AddTag(g, "WardScreen")
		end
	end
	local g = put(gs, "AK_Generator", 0, 0, 0, 0, { name = "Generator", scale = 1.5 })
	local n
	for _, q in ipairs(B.spots) do if q[2] == "GameStation" and q[3] == 2 then n = q[1] end end
	local cf, s = g:GetBoundingBox()
	g:PivotTo(CFrame.new((n or CFrame.new(-60, 14, -50)).Position) * (cf * CFrame.new(0, -s.Y / 2, 0)):ToObjectSpace(g:GetPivot()))
	-- inside sounds: boxes made of two hidden corners
	local wi = sub(workspace, "WardInteriors", true)
	local function room(name, a, b) local m = Instance.new("Model") m.Name = name mark(m, "a", a, V3(0.2, 0.2, 0.2)) mark(m, "b", b, V3(0.2, 0.2, 0.2)) m.Parent = wi end
	room("UnderHall", V3(-37, -22, 161), V3(37, -6, 211)) room("Tunnel", V3(13, -22, -80), V3(35, -6, 162)) room("Pumps", V3(-1, -22, 16), V3(49, -6, 65)) room("Dig", V3(-26, -49, -180), V3(74, -9, -80)) room("Well", V3(-46, -63, -352), V3(94, -10, -178))
	return "extras"
end
function B.game()
	return table.concat({ B.arrive(), B.dead(), B.chests(), B.exits(), B.people(), B.war(), B.extras() }, " | ")
end
function B.all()
	T:Clear() B.land() B.streets() table.clear(B.loot) table.clear(B.spots) table.clear(B.lamps)
	for _, s in ipairs(B.BLOCKS) do B.block(s) end
	B.castle() B.under() B.props() B.border()
	return B.game()
end
return B

-- (everything breaks 1) Jan 2 2027
