--!nocheck
-- PlazaBuilder (edit-time tool, the Sanctuary) - Nov 27 2026
-- Dresses the empty north strip of the market plaza (x 26..139, z 49..88, paving at y 2.2) with
-- the squad layer's places, built from our own pieces:
--   Barracks      WK_ZakkyoOpen (4 walk-in floors + roof), 3rd Platoon quarters; the DUTY ROSTER
--                 board by its door (prompt RosterBoard -> SanctuaryBoards)
--   RecordsWall   three leaderboard panels (Panel_XP / Panel_Extracts / Panel_Kills; RecordsService)
--   RationPost    WK_Konbini as the JGSDF ration post; the counter prompt (RationPost)
--   FeedScreen    the LIVE WARD FEED billboard on the ration post's roof (Screen; RecordsService)
--   Campfire      fire pit, five log benches with seats (Campfire attribute: RosterService's Rested)
--   require(game.ServerStorage.PlazaBuilder).build()
-- The ward-kit pieces load from their asset ids exactly as ServerStorage.WardKit does in the ward
-- (marker cubes give origin / scale / facing; colliders and anchors from the ward kit's data).

local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")
local M = Enum.Material
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

local B = {}
local G = 2.2 -- the plaza paving

---------------------------------------------------------------------------- ward-kit pieces
B.PIECES = {
	WK_ZakkyoOpen = { id = 94883002296832, foot = {["front"]=1,["open"]=true,["D"]=20,["x0"]=-8,["x1"]=8}, data = {["c"]={{0,0.4,0,16,0.8,20},{2.5,12.5,0,9.4,0.6,18.4},{-4.7,12.5,-5.6,5,0.6,7.2},{2.5,24.5,0,9.4,0.6,18.4},{-4.7,24.5,-5.6,5,0.6,7.2},{2.5,36.5,0,9.4,0.6,18.4},{-4.7,36.5,-5.6,5,0.6,7.2},{2.5,48.5,0,9.4,0.6,18.4},{-4.7,48.5,-5.6,5,0.6,7.2},{-3.45,3.64,2.41,2.5,0.4,10.69,{1,0,0,0,0.82,0.57,0,-0.57,0.82},true},{-5.95,9.64,2.19,2.5,0.4,10.69,{1,0,0,0,0.82,-0.57,0,0.57,0.82},true},{-4.7,6.55,7.9,5,0.5,2.6},{-3.45,15.64,2.41,2.5,0.4,10.69,{1,0,0,0,0.82,0.57,0,-0.57,0.82},true},{-5.95,21.64,2.19,2.5,0.4,10.69,{1,0,0,0,0.82,-0.57,0,0.57,0.82},true},{-4.7,18.55,7.9,5,0.5,2.6},{-3.45,27.64,2.41,2.5,0.4,10.69,{1,0,0,0,0.82,0.57,0,-0.57,0.82},true},{-5.95,33.64,2.19,2.5,0.4,10.69,{1,0,0,0,0.82,-0.57,0,0.57,0.82},true},{-4.7,30.55,7.9,5,0.5,2.6},{-3.45,39.64,2.41,2.5,0.4,10.69,{1,0,0,0,0.82,0.57,0,-0.57,0.82},true},{-5.95,45.64,2.19,2.5,0.4,10.69,{1,0,0,0,0.82,-0.57,0,0.57,0.82},true},{-4.7,42.55,7.9,5,0.5,2.6},{-2.05,6.4,4.2,0.3,11.2,10},{-2.05,18.4,4.2,0.3,11.2,10},{-2.05,30.4,4.2,0.3,11.2,10},{-2.05,42.4,4.2,0.3,11.2,10},{-4.6,5.9,-9.6,6.8,10.2,0.8},{7.6,5.9,-9.6,0.8,10.2,0.8},{6,5.9,-9.6,2.4,10.2,0.8},{0.2,5.9,-9.6,2.4,10.2,0.8},{0,30.4,-9.6,16,37.8,0.8},{7.6,24.4,0,0.8,48.8,20},{-7.6,24.4,0,0.8,48.8,20},{0,24.4,9.6,16,48.8,0.8},{0,49.7,-9.75,16,1.8,0.5},{0,49.7,9.75,16,1.8,0.5},{7.75,49.7,0,0.5,1.8,20},{-7.75,49.7,0,0.5,1.8,20},{-4.4,53.3,9,5.6,9,0.4},{-1.8,53.3,2.3,0.4,9,13.8},{-5.95,53.3,-4.4,2.5,9,0.4},{-4.4,58.1,2.3,6,0.6,14.2},{5,2.7,3,4.2,3.8,1.4},{6.4,2.3,-3.6,2.4,4.6,5},{1,2.3,-2,2.4,4.6,4.4},{4.6,14.1,-4.8,4.6,2.6,2.4},{4.6,14.1,0.6,4.6,2.6,2.4},{0.6,14.1,-6.4,4.6,2.6,2.4},{6.9,15.4,6.5,1.4,5.2,4.5},{4.4,26.2,-4.6,3.4,2.8,3.4},{4.4,26.2,2.4,3.4,2.8,3.4},{0.8,38.6,-7.8,5.6,3.6,1.6},{6.6,40,-7.6,1.8,6.4,1.8}},["a"]={{0,12,-10.8,15,1.4,0.1,nil,"band"},{0,23.4,-10.65,13.6,1,0.1,nil,"tenant",1},{0,35.4,-10.65,13.6,1,0.1,nil,"tenant",2},{0,47.4,-10.65,13.6,1,0.1,nil,"tenant",3},{7.1,16,-10,1,1,1,nil,"vsign"},{7.1,28,-10,1,1,1,nil,"vsign"},{7.1,40,-10,1,1,1,nil,"vsign"},{5,0.8,5.2,2,1,1,nil,"loot",1},{3,11.4,0,0.5,0.5,0.5,nil,"light"},{6.4,12.8,3,2,1,1,nil,"loot",2},{3,23.4,0,0.5,0.5,0.5,nil,"light"},{1,24.8,7.8,2,1,1,nil,"loot",3},{3,35.4,0,0.5,0.5,0.5,nil,"light"},{6.2,36.8,1.8,2,1,1,nil,"loot",4},{3,47.4,0,0.5,0.5,0.5,nil,"light"}}} },
	WK_Konbini = { id = 105550738925143, foot = {["front"]=1.2,["open"]=true,["D"]=18,["x0"]=-12,["x1"]=12}, data = {["c"]={{-3.7,5.5,-8.7,16.6,9,0.6},{10.2,5.5,-8.7,3.6,9,0.6},{0,10.1,-8.7,24,1.8,0.6},{11.7,5.5,0,0.6,11,18},{-11.7,5.5,0,0.6,11,18},{7,5.5,8.7,10,11,0.6},{-7,5.5,8.7,10,11,0.6},{0,9.8,8.7,4,2.4,0.6},{0,11.3,0,24,0.6,18},{3,5.5,4.3,13.6,9.8,0.3},{-10.4,5.5,4.3,2,9.8,0.3},{10.5,4,-1.5,1.8,7.6,10},{5.5,2.6,-1.6,2.4,5.2,8},{0.5,2.6,-1.6,2.4,5.2,8},{-4.5,2.6,-1.6,2.4,5.2,8},{3.5,1.95,-6.2,6.2,3.9,1.8},{6,3,7,10,6,3.2}},["a"]={{0,10.1,-9.75,22.8,1.4,0.1,nil,"band"},{7,9.8,-1,0.5,0.5,0.5,nil,"light"},{0,9.8,-1,0.5,0.5,0.5,nil,"light"},{-7,9.8,-1,0.5,0.5,0.5,nil,"light"},{3.5,0.6,-4.9,2,1,1,nil,"loot",1},{-6,0.6,7.2,2,1,1,nil,"loot",1}}} },
}
B.STYLE = {["AC"] = {M.SmoothPlastic,rgb(222,222,214),0,true},["Tank"] = {M.Metal,rgb(172,177,183),0,true},["Screen"] = {M.SmoothPlastic,rgb(9,9,13),0,true},["Plaster"] = {M.Plaster,rgb(212,202,182),0,true},["Panel"] = {M.Glass,rgb(186,196,202),0.2,false},["Prize"] = {M.Fabric,rgb(238,148,172),0,true},["Blue"] = {M.SmoothPlastic,rgb(40,76,156),0,true},["Seat"] = {M.Fabric,rgb(38,38,40),0,true},["Boards"] = {M.WoodPlanks,rgb(118,90,60),0,true},["SignBox"] = {M.Metal,rgb(66,68,74),0,true},["Green"] = {M.SmoothPlastic,rgb(50,140,76),0,true},["Bedding"] = {M.Fabric,rgb(196,188,168),0,true},["Frame"] = {M.Metal,rgb(138,143,148),0,true},["ACDark"] = {M.SmoothPlastic,rgb(38,38,40),0,true},["Glass"] = {M.Glass,rgb(58,78,88),0.35,false},["Rail"] = {M.Metal,rgb(56,58,62),0,true},["Lamp"] = {M.Neon,rgb(255,232,196),0,false},["Yellow"] = {M.SmoothPlastic,rgb(240,186,24),0,true},["Orange"] = {M.SmoothPlastic,rgb(250,92,18),0,true},["Door"] = {M.Metal,rgb(84,94,104),0,true},["Wood"] = {M.Wood,rgb(102,68,40),0,true},["White"] = {M.SmoothPlastic,rgb(238,238,234),0,true},["Shutter"] = {M.Metal,rgb(146,148,151),0,true},["Tile"] = {M.CeramicTiles,rgb(205,200,188),0,true},["Trim"] = {M.Concrete,rgb(188,185,176),0,true},["Concrete"] = {M.Concrete,rgb(150,147,140),0,true},["Ceiling"] = {M.SmoothPlastic,rgb(12,12,14),0,true},["Tatami"] = {M.Fabric,rgb(178,166,110),0,true},["Metal"] = {M.Metal,rgb(98,100,104),0,true},["Pipe"] = {M.Metal,rgb(108,108,104),0,true},["Felt"] = {M.Fabric,rgb(26,90,52),0,true},["Red"] = {M.Neon,rgb(170,20,16),0,false},["Cloth"] = {M.Fabric,rgb(84,90,62),0,true},["Paper"] = {M.SmoothPlastic,rgb(226,220,198),0,true},["Black"] = {M.SmoothPlastic,rgb(18,18,18),0,true},["Lit"] = {M.Neon,rgb(196,132,78),0,false}}

local function entryCF(e)
	local r = e[7]
	if type(r) == "table" then return CFrame.new(e[1], e[2], e[3], r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9]) end
	if type(r) == "number" then return CFrame.new(e[1], e[2], e[3]) * CFrame.Angles(0, math.rad(r), 0) end
	return CFrame.new(e[1], e[2], e[3])
end
local function box(name, cf, size, parent)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = Vector3.new(math.max(size.X, 0.05), math.max(size.Y, 0.05), math.max(size.Z, 0.05))
	p.CFrame = cf
	p.Transparency = 1
	p.CastShadow = false
	p.Parent = parent
	return p
end

local function templates()
	local f = ServerStorage:FindFirstChild("PlazaKitTemplates")
	if not f then f = Instance.new("Folder") f.Name = "PlazaKitTemplates" f.Parent = ServerStorage end
	return f
end

function B.template(name, rebuild)
	local tf = templates()
	local cached = tf:FindFirstChild(name)
	if cached and not rebuild then return cached end
	if cached then cached:Destroy() end
	local spec = assert(B.PIECES[name], "no piece " .. name)
	local asset = InsertService:LoadAsset(spec.id)
	local function find(sfx)
		for _, d in ipairs(asset:GetDescendants()) do
			if d:IsA("BasePart") and d.Name:sub(-#sfx) == sfx then return d end
		end
	end
	local o, up, fw = find("_MarkO"), find("_MarkUp"), find("_MarkFwd")
	assert(o and up and fw, name .. ": markers missing")
	local vy = (up.Position - o.Position)
	local scale = 10 / vy.Magnitude
	vy = vy.Unit
	local vz = -(fw.Position - o.Position).Unit
	local vx = vy:Cross(vz)
	local origin = CFrame.fromMatrix(o.Position, vx, vy, vz)
	local model = Instance.new("Model")
	model.Name = name
	local vis = Instance.new("Folder")
	vis.Name = "Visual"
	vis.Parent = model
	for _, d in ipairs(asset:GetDescendants()) do
		if d:IsA("MeshPart") and d ~= o and d ~= up and d ~= fw then
			local rel = origin:ToObjectSpace(d.CFrame)
			d.Size = d.Size * scale
			d.CFrame = CFrame.new(rel.Position * scale) * rel.Rotation
			local g = d.Name:sub(#name + 2):gsub("%d+$", "")
			d.Name = g
			d:SetAttribute("Group", g)
			d.TextureID = ""
			for _, c in ipairs(d:GetChildren()) do c:Destroy() end
			local st = B.STYLE[g] or B.STYLE[g:match("_(%a+)$") or ""]
			if st then
				d.Material = st[1]
				d.Color = st[2]
				d.Transparency = st[3] or 0
				d.CastShadow = st[4] ~= false
			end
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			pcall(function() d.CollisionFidelity = Enum.CollisionFidelity.Box end)
			d.Parent = vis
		end
	end
	asset:Destroy()
	local col = Instance.new("Folder")
	col.Name = "Collision"
	col.Parent = model
	for _, e in ipairs(spec.data.c) do
		local p = box(e[8] and "Ramp" or "Col", entryCF(e), Vector3.new(e[4], e[5], e[6]), col)
		p.CanCollide = true
		p.CanQuery = true
		p.CanTouch = false
	end
	local an = Instance.new("Folder")
	an.Name = "Anchors"
	an.Parent = model
	for _, e in ipairs(spec.data.a) do
		local p = box(e[8], entryCF(e), Vector3.new(e[4], e[5], e[6]), an)
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p:SetAttribute("Kind", e[8])
		if e[9] then p:SetAttribute("Floor", e[9]) end
	end
	model.WorldPivot = CFrame.new()
	model:SetAttribute("Piece", name)
	model.Parent = tf
	return model
end

function B.place(name, cf, parent, tint)
	local m = B.template(name):Clone()
	for _, p in ipairs(m.Visual:GetChildren()) do
		local c = tint and tint[p:GetAttribute("Group")]
		if c then p.Color = c end
	end
	m:PivotTo(cf)
	m.Parent = parent
	return m
end

local function anchors(m, kind)
	local t = {}
	for _, a in ipairs(m.Anchors:GetChildren()) do if a:GetAttribute("Kind") == kind then table.insert(t, a) end end
	return t
end

---------------------------------------------------------------------------- small helpers
local function part(parent, name, size, cf, mat, col, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Material = mat or M.SmoothPlastic
	p.Color = col or rgb(120, 120, 120)
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props or {}) do p[k] = v end
	p.Parent = parent
	return p
end
local function folder(parent, name)
	local f = Instance.new("Model")
	f.Name = name
	f.Parent = parent
	return f
end
local OSWALD = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
local GOTHAM_B = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold)
local GOTHAM_M = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Medium)

-- a sign face on a part's Front: big line + small line
local function signGui(p, big, small, bg, fg, ppx, lightInfluence)
	local g = Instance.new("SurfaceGui")
	g.Name = "Sign"
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = ppx or 40
	g.LightInfluence = lightInfluence or 0.2
	g.Parent = p
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = bg or rgb(18, 18, 18)
	f.BorderSizePixel = 0
	f.Parent = g
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.new(1, -20, small and 0.62 or 1, 0)
	t.Position = UDim2.fromOffset(10, 0)
	t.FontFace = GOTHAM_B
	t.TextScaled = true
	t.TextColor3 = fg or rgb(232, 224, 210)
	t.Text = big
	t.Parent = f
	if small then
		local s = t:Clone()
		s.FontFace = OSWALD
		s.Size = UDim2.new(1, -20, 0.3, 0)
		s.Position = UDim2.new(0, 10, 0.64, 0)
		s.Text = small
		s.TextTransparency = 0.15
		s.Parent = f
	end
	return g
end

local function prompt(parent, action, object, attr)
	local pp = Instance.new("ProximityPrompt")
	pp.Name = "Prompt"
	pp.ActionText = action
	pp.ObjectText = object
	pp.Style = Enum.ProximityPromptStyle.Custom
	pp.HoldDuration = 0.3
	pp.MaxActivationDistance = 10
	pp.RequiresLineOfSight = false
	pp.KeyboardKeyCode = Enum.KeyCode.E
	pp:SetAttribute(attr, true)
	pp.Parent = parent
	return pp
end

local function lightsAt(m, color, range, bright)
	for _, a in ipairs(anchors(m, "light")) do
		local l = Instance.new("PointLight")
		l.Color = color
		l.Range = range
		l.Brightness = bright
		l.Shadows = false
		l.Parent = a
	end
end

-- a face-on yaw: local -Z (the piece's front) toward +Z (the plaza road)
local FACE_ROAD = CFrame.Angles(0, math.pi, 0)

---------------------------------------------------------------------------- the places
function B.barracks(plaza)
	local f = folder(plaza, "Barracks")
	local cf = CFrame.new(68, G, 59) * FACE_ROAD
	local m = B.place("WK_ZakkyoOpen", cf, f, { Tile = rgb(150, 154, 146), Cloth = rgb(84, 90, 62) })
	lightsAt(m, rgb(255, 200, 150), 14, 0.7)
	for _, a in ipairs(anchors(m, "band")) do
		local s = part(f, "BandSign", Vector3.new(a.Size.X, a.Size.Y, 0.15), a.CFrame, M.SmoothPlastic, rgb(40, 44, 36), { CanCollide = false })
		signGui(s, "第3小隊  兵舎", "3RD PLATOON BARRACKS", rgb(40, 44, 36), rgb(232, 224, 210), 40, 0)
	end
	for i, a in ipairs(anchors(m, "tenant")) do
		local s = part(f, "TenantSign", Vector3.new(a.Size.X, a.Size.Y, 0.12), a.CFrame, M.SmoothPlastic, rgb(20, 20, 20), { CanCollide = false })
		local lines = { { "寝室  ·  第1班", "QUARTERS - 1ST SECTION" }, { "武器庫  ·  管理", "ARMS LOCKER" }, { "通信室", "SIGNALS ROOM" } }
		local l = lines[i] or lines[1]
		signGui(s, l[1], l[2], rgb(20, 20, 20), rgb(220, 214, 200), 40, 0)
	end
	-- the duty roster: a sandbagged notice board right of the door
	local at = cf * CFrame.new(-5.2, 0, -12.2) * CFrame.Angles(0, math.pi, 0) -- local front, back toward the building
	local board = folder(f, "RosterBoard")
	for _, sx in ipairs({ -2.3, 2.3 }) do
		part(board, "Leg", Vector3.new(0.35, 6.4, 0.35), at * CFrame.new(sx, 3.2, 0), M.Wood, rgb(70, 52, 36))
	end
	local back = part(board, "Board", Vector3.new(5.2, 3.6, 0.25), at * CFrame.new(0, 4.3, 0), M.Wood, rgb(92, 70, 48))
	local cork = part(board, "Face", Vector3.new(4.8, 3.2, 0.06), at * CFrame.new(0, 4.3, 0.16) * CFrame.Angles(0, math.pi, 0), M.Fabric, rgb(150, 116, 80), { CanCollide = false })
	signGui(cork, "兵員配置表", "DUTY ROSTER  ·  PICK YOUR ROLE", rgb(226, 220, 198), rgb(40, 38, 36), 60, 0.4)
	part(board, "Roof", Vector3.new(5.8, 0.25, 1.2), at * CFrame.new(0, 6.3, 0.2) * CFrame.Angles(math.rad(-12), 0, 0), M.WoodPlanks, rgb(60, 46, 34))
	local lamp = part(board, "Lamp", Vector3.new(0.5, 0.3, 0.5), at * CFrame.new(0, 6.0, 0.7), M.Neon, rgb(255, 220, 170), { CanCollide = false })
	local sl = Instance.new("SpotLight")
	sl.Face = Enum.NormalId.Bottom
	sl.Range = 10
	sl.Angle = 80
	sl.Brightness = 1.6
	sl.Color = rgb(255, 214, 160)
	sl.Parent = lamp
	prompt(back, "Duty Roster", "BARRACKS · PICK YOUR ROLE", "RosterBoard")
	return f
end

function B.recordsWall(plaza)
	local f = folder(plaza, "RecordsWall")
	local base = CFrame.new(98, G, 52) * FACE_ROAD
	part(f, "Plinth", Vector3.new(36, 1, 4), base * CFrame.new(0, 0.5, 0), M.Concrete, rgb(96, 96, 92))
	part(f, "Wall", Vector3.new(34, 14, 1.2), base * CFrame.new(0, 8, 0.6), M.Concrete, rgb(58, 60, 64))
	part(f, "Cap", Vector3.new(34.6, 0.6, 1.8), base * CFrame.new(0, 15.3, 0.6), M.Concrete, rgb(84, 86, 88))
	local head = part(f, "Header", Vector3.new(22, 1.6, 0.12), base * CFrame.new(0, 13.9, -0.06) * FACE_ROAD * FACE_ROAD, M.SmoothPlastic, rgb(12, 12, 14), { CanCollide = false })
	signGui(head, "WARD RECORDS  ·  夜見川区記録", nil, rgb(12, 12, 14), rgb(255, 196, 70), 50, 0)
	for i, key in ipairs({ "XP", "Extracts", "Kills" }) do
		local x = (2 - i) * 11 -- XP on the left as you face the wall
		part(f, "Bezel", Vector3.new(10.4, 11.4, 0.3), base * CFrame.new(x, 7.2, -0.12), M.Metal, rgb(30, 31, 34), { CanCollide = false })
		-- Panel's Front faces the plaza (+Z)
		part(f, "Panel_" .. key, Vector3.new(10, 11, 0.1), base * CFrame.new(x, 7.2, -0.32), M.SmoothPlastic, rgb(7, 8, 10), { CanCollide = false })
	end
	-- two floodlights on short poles in front, aimed at the wall
	for _, sx in ipairs({ -13, 13 }) do
		local at = base * CFrame.new(sx, 0, -9)
		part(f, "FloodPole", Vector3.new(0.4, 5, 0.4), at * CFrame.new(0, 2.5, 0), M.Metal, rgb(50, 52, 56))
		local head2 = part(f, "FloodHead", Vector3.new(1.4, 0.9, 0.6), at * CFrame.new(0, 5.2, 0) * CFrame.Angles(math.rad(-25), 0, 0), M.Metal, rgb(40, 40, 42))
		local s = Instance.new("SpotLight")
		s.Face = Enum.NormalId.Back
		s.Range = 20
		s.Angle = 70
		s.Brightness = 1.2
		s.Color = rgb(255, 226, 190)
		s.Parent = head2
	end
	return f
end

function B.rationPost(plaza)
	local f = folder(plaza, "RationPost")
	local cf = CFrame.new(127, G, 59) * FACE_ROAD
	local m = B.place("WK_Konbini", cf, f, { Plaster = rgb(176, 178, 160) })
	lightsAt(m, rgb(225, 238, 255), 16, 0.9)
	for _, a in ipairs(anchors(m, "band")) do
		local s = part(f, "BandSign", Vector3.new(a.Size.X, a.Size.Y, 0.15), a.CFrame, M.SmoothPlastic, rgb(60, 70, 48), { CanCollide = false })
		signGui(s, "陸上自衛隊  配給所", "JGSDF RATION POST  ·  ONE DRAW A DAY", rgb(60, 70, 48), rgb(240, 236, 220), 40, 0)
	end
	-- the counter (the register block in the piece)
	local counter = box("Counter", cf * CFrame.new(3.5, 4.3, -6.2), Vector3.new(6, 1, 1.8), f)
	counter.CanCollide = false
	prompt(counter, "Draw Daily Ration", "RATION POST · 配給", "RationPost")
	-- a pallet of ration crates outside
	local OK = require(ServerStorage.OwnKit)
	for k = 0, 3 do
		pcall(function() OK.place("LK_Crate", cf * CFrame.new(-10 + k * 2.7, 0, -12.6) * CFrame.Angles(0, math.rad((k % 2) * 8), 0), f) end)
	end
	pcall(function() OK.place("LK_Pallet", cf * CFrame.new(8.5, 0, -12.6), f) end)
	return f, cf
end

function B.feedScreen(plaza, postCF)
	local f = folder(plaza, "FeedScreen")
	local roof = postCF * CFrame.new(0, 11.6, 3) -- on the roof, toward the back
	for _, sx in ipairs({ -7, 7 }) do
		part(f, "Leg", Vector3.new(0.6, 5, 0.6), roof * CFrame.new(sx, 2.5, 0), M.Metal, rgb(46, 48, 52))
		part(f, "Brace", Vector3.new(0.3, 5.4, 0.3), roof * CFrame.new(sx, 2.4, 1.8) * CFrame.Angles(math.rad(25), 0, 0), M.Metal, rgb(46, 48, 52))
	end
	part(f, "Frame", Vector3.new(19, 10.6, 0.8), roof * CFrame.new(0, 10, 0), M.Metal, rgb(28, 29, 32))
	local screen = part(f, "Screen", Vector3.new(18, 9.6, 0.1), roof * CFrame.new(0, 10, -0.45) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(0, math.pi, 0), M.SmoothPlastic, rgb(7, 8, 10), { CanCollide = false })
	local glow = Instance.new("SurfaceLight")
	glow.Face = Enum.NormalId.Front
	glow.Range = 16
	glow.Brightness = 0.6
	glow.Color = rgb(200, 210, 230)
	glow.Parent = screen
	return f
end

function B.campfire(plaza)
	local f = folder(plaza, "Campfire")
	local c = Vector3.new(44, G, 68)
	local rnd = Random.new(27)
	-- the pit: a ring of stones, charred logs, the fire
	for i = 1, 11 do
		local a = i / 11 * math.pi * 2
		local s = part(f, "Stone", Vector3.new(1.3, 0.8, 1.1), CFrame.new(c + Vector3.new(math.cos(a) * 2.3, 0.35, math.sin(a) * 2.3)) * CFrame.Angles(0, a + rnd:NextNumber(), 0), M.Slate, rgb(84, 82, 78))
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = Enum.MeshType.Sphere
		sm.Parent = s
	end
	part(f, "Ash", Vector3.new(0.3, 3.6, 3.6), CFrame.new(c + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.pi / 2), M.Slate, rgb(36, 34, 32), { Shape = Enum.PartType.Cylinder, CanCollide = false })
	for i = 1, 4 do
		local a = i / 4 * math.pi
		part(f, "Log", Vector3.new(3.2, 0.5, 0.5), CFrame.new(c + Vector3.new(0, 0.55, 0)) * CFrame.Angles(0, a, math.rad(18)), M.Wood, rgb(52, 36, 24), { Shape = Enum.PartType.Cylinder, CanCollide = false })
	end
	local ember = part(f, "Embers", Vector3.new(1.4, 0.4, 1.4), CFrame.new(c + Vector3.new(0, 0.5, 0)), M.Neon, rgb(255, 120, 40), { CanCollide = false, CastShadow = false })
	local fire = Instance.new("Fire")
	fire.Size = 5
	fire.Heat = 9
	fire.Color = rgb(255, 140, 50)
	fire.SecondaryColor = rgb(255, 60, 20)
	fire.Parent = ember
	local smoke = Instance.new("Smoke")
	smoke.Color = rgb(70, 66, 62)
	smoke.Opacity = 0.08
	smoke.RiseVelocity = 4
	smoke.Size = 3
	smoke.Parent = ember
	local light = Instance.new("PointLight")
	light.Name = "FireLight"
	light.Color = rgb(255, 150, 70)
	light.Range = 24
	light.Brightness = 2.2
	light.Shadows = true
	light.Parent = ember
	-- five log benches facing the fire, two seats each
	for i = 1, 5 do
		local a = (i - 0.5) / 5 * math.pi * 2
		local at = CFrame.lookAt(c + Vector3.new(math.cos(a) * 7.2, 0, math.sin(a) * 7.2), c) -- -Z toward the fire
		local bench = folder(f, "Bench" .. i)
		part(bench, "Log", Vector3.new(5.4, 1.5, 1.5), at * CFrame.new(0, 0.75, 0), M.Wood, rgb(92, 66, 44), { Shape = Enum.PartType.Cylinder })
		for _, sx in ipairs({ -1.25, 1.25 }) do
			local s = Instance.new("Seat")
			s.Name = "Seat"
			s.Size = Vector3.new(1.8, 0.2, 1.4)
			s.CFrame = at * CFrame.new(sx, 1.55, 0.1)
			s.Anchored = true
			s.Transparency = 1
			s.CanCollide = false
			s:SetAttribute("Campfire", true)
			s.Parent = bench
		end
	end
	-- crates and a barrel to put a cup on, a stack of firewood
	local OK = require(ServerStorage.OwnKit)
	pcall(function() OK.place("LK_Crate", CFrame.new(c + Vector3.new(9.5, 0, -6)) * CFrame.Angles(0, 0.4, 0), f) end)
	pcall(function() OK.place("LK_Barrel", CFrame.new(c + Vector3.new(-9.6, 0, 5.5)), f) end)
	for k = 0, 5 do
		part(f, "Firewood", Vector3.new(3, 0.55, 0.55), CFrame.new(c + Vector3.new(-9.8, 0.3 + math.floor(k / 3) * 0.5, -5 + (k % 3) * 0.58)) * CFrame.Angles(0, math.rad(90), 0), M.Wood, rgb(110, 78, 50), { Shape = Enum.PartType.Cylinder })
	end
	-- a hand-painted sign
	local at = CFrame.lookAt(c + Vector3.new(0, 0, 10.5), c + Vector3.new(0, 0, 30))
	part(f, "SignPost", Vector3.new(0.3, 3.6, 0.3), at * CFrame.new(0, 1.8, 0), M.Wood, rgb(70, 52, 36))
	local sg = part(f, "Sign", Vector3.new(3.4, 1.3, 0.15), at * CFrame.new(0, 3.3, -0.1), M.Wood, rgb(110, 84, 56), { CanCollide = false })
	signGui(sg, "焚き火", "SIT A WHILE: RESTED +10% XP", rgb(110, 84, 56), rgb(240, 230, 210), 60, 0.5)
	f:SetAttribute("Center", c)
	return f
end

---------------------------------------------------------------------------- build
function B.build()
	local lobby = workspace:WaitForChild("Lobby")
	local old = lobby:FindFirstChild("Plaza")
	if old then old:Destroy() end
	local plaza = Instance.new("Folder")
	plaza.Name = "Plaza"
	plaza.Parent = lobby
	local out = {}
	local function step(name, fn)
		local ok, err = pcall(fn)
		table.insert(out, name .. (ok and " ok" or (" FAILED: " .. tostring(err))))
		task.wait()
	end
	local postCF
	step("campfire", function() B.campfire(plaza) end)
	step("barracks", function() B.barracks(plaza) end)
	step("records", function() B.recordsWall(plaza) end)
	step("ration", function() local _, cf = B.rationPost(plaza) postCF = cf end)
	step("feed", function() B.feedScreen(plaza, postCF or (CFrame.new(127, G, 59) * FACE_ROAD)) end)
	return table.concat(out, ", ")
end

return B
