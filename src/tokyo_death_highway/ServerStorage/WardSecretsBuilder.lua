-- WardSecretsBuilder (Studio tool, not used at runtime)
--
-- Builds the props for the ward's secrets in Edit mode:
--   Workspace.WardSecrets.Files   one model per file (FileId attribute)
--   Workspace.WardSecrets.Safes   combination safes (SafeId attribute)
--   Workspace.LootContainers      the two locked lockers (RequiresKey)
--   Workspace.Lobby.VendingMachine
-- Run from the command bar:  require(game.ServerStorage.WardSecretsBuilder).Build()
-- Re-running replaces everything it built before (models tagged WardSecretProp),
-- so hand-moved props go back to these spots. Each prop snaps to whatever
-- surface is under its x/z.

local Builder = {}

local PAPER = Color3.fromRGB(226, 220, 204)
local INK   = Color3.fromRGB(60, 58, 56)

-- where everything goes (x/z; y comes from a raycast)
local SPOTS = {
	files = {
		EvacOrder      = { kind = "board", x = -84, z = -100, face = Vector3.new(-1, 0, 0) },
		DiaryPage      = { kind = "ground", x = -140, z = -60, rot = 25 },
		ShopNote       = { kind = "onSafe", safe = "ShopSafe", rot = -10 },
		NoiseMemo      = { kind = "onTop", x = 175, z = 286, rot = 15, clip = true },
		MoriNote       = { kind = "crate", x = 120, z = 8, face = Vector3.new(0, 0, -1), rot = -12 },
		RelayLog       = { kind = "table", x = 218, z = -40, faceTo = Vector3.new(209, 0, -32), clip = true, radio = true },
		DutyRoster     = { kind = "table", x = -85, z = 87, face = Vector3.new(-1, 0, 0), clip = true },
		ClinicLog      = { kind = "table", x = -108, z = 172, face = Vector3.new(1, 0, 0), clip = true },
		PatrolNotebook = { kind = "onTop", x = -83, z = -167.2, rot = 70, notebook = true },
		ShrineDiary    = { kind = "crate", x = -370, z = 110, face = Vector3.new(0, 0, 1), rot = 12 },
	},
	safes = {
		ShopSafe  = { x = -109.1, z = -6, face = Vector3.new(1, 0, 0), top = 10 },
		RelaySafe = { nextTo = "RelayLog", offset = Vector3.new(4.2, 0, 0.3) },
	},
	lockers = {
		{ name = "ArmoryCabinet", x = 186, z = 292, faceTo = Vector3.new(192, 0, 300), lootTable = "Armory", key = "ArmoryKey",
			color = Color3.fromRGB(70, 82, 58), label = "ARMORY", sub = "SDF 34th  -  AUTHORISED PERSONNEL ONLY" },
		{ name = "EvidenceLocker", x = -1, z = -14.23, face = Vector3.new(0, 0, 1), lootTable = "Evidence", key = "PoliceKey",
			color = Color3.fromRGB(66, 76, 92), label = "EVIDENCE", sub = "YOMIKAWA POLICE  -  KOBAN 3" },
	},
	vending = { x = -70, z = 194.6, face = Vector3.new(0, 0, 1) },
}

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function exclusions()
	local list = {}
	for _, n in ipairs({ "Enemies", "Items", "WardSecrets" }) do
		local f = workspace:FindFirstChild(n)
		if f then table.insert(list, f) end
	end
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("Model") and d:GetAttribute("WardSecretProp") then table.insert(list, d) end
	end
	return list
end

local function surface(x, z, top)
	local hit = workspace:Raycast(Vector3.new(x, top or 80, z), Vector3.new(0, -200, 0), rayParams)
	return hit and hit.Position or Vector3.new(x, 0, z), hit and hit.Normal or Vector3.yAxis
end

local function baseCF(pos, spot)
	local dir = spot.face
	if spot.faceTo then dir = spot.faceTo - pos end
	dir = dir and Vector3.new(dir.X, 0, dir.Z) or Vector3.new(0, 0, -1)
	if dir.Magnitude < 0.01 then dir = Vector3.new(0, 0, -1) end
	return CFrame.lookAt(pos, pos + dir.Unit)
end

local function P(parent, name, size, cf, color, mat, o)
	o = o or {}
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = o.collide ~= false
	p.CanTouch = false
	p.CastShadow = o.shadow ~= false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if o.shape then p.Shape = o.shape end
	if o.transparency then p.Transparency = o.transparency end
	p.Parent = parent
	return p
end

local function gui(part, face, ppS)
	local sg = Instance.new("SurfaceGui")
	sg.Face = face
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = ppS or 60
	sg.LightInfluence = 1
	sg.Parent = part
	return sg
end

local function F(parent, props)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	for k, v in pairs(props) do f[k] = v end
	f.Parent = parent
	return f
end

local function L(parent, text, props)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = text
	l.TextScaled = true
	for k, v in pairs(props) do l[k] = v end
	l.Parent = parent
	return l
end

-- faint "writing" on a sheet
local function scribble(part, face, rows, hand)
	local sg = gui(part, face, 80)
	local rng = Random.new(#part.Name + rows)
	for i = 1, rows do
		F(sg, { Size = UDim2.new(rng:NextNumber(0.45, 0.8), 0, 0, hand and 3 or 2),
			Position = UDim2.new(0.1, 0, 0.1 + (i - 1) * (0.8 / rows), 0),
			BackgroundColor3 = INK, BackgroundTransparency = hand and 0.45 or 0.35, Rotation = hand and rng:NextNumber(-1.5, 1.5) or 0 })
	end
	return sg
end

-- a flat sheet lying on a surface (thin along Y)
local function sheet(model, cf, hand)
	local p = P(model, "Paper", Vector3.new(1.1, 0.02, 1.45), cf * CFrame.new(0, 0.012, 0), PAPER, Enum.Material.SmoothPlastic, { collide = false, shadow = false })
	scribble(p, Enum.NormalId.Top, 9, hand)
	return p
end

local function clipboard(model, cf)
	local board = P(model, "Clipboard", Vector3.new(1.3, 0.06, 1.8), cf * CFrame.new(0, 0.03, 0), Color3.fromRGB(112, 82, 52), Enum.Material.Wood, { collide = false })
	P(model, "Clip", Vector3.new(0.55, 0.1, 0.16), cf * CFrame.new(0, 0.09, -0.78), Color3.fromRGB(150, 152, 155), Enum.Material.Metal, { collide = false, shadow = false })
	local paper = sheet(model, cf * CFrame.new(0, 0.06, 0.06), false)
	return paper, board
end

local function notebook(model, cf)
	P(model, "Cover", Vector3.new(1.5, 0.05, 1.05), cf * CFrame.new(0, 0.025, 0), Color3.fromRGB(28, 34, 52), Enum.Material.Fabric, { collide = false })
	local left = P(model, "PageL", Vector3.new(0.68, 0.03, 0.95), cf * CFrame.new(-0.36, 0.06, 0) * CFrame.Angles(0, 0, math.rad(-3)), PAPER, Enum.Material.SmoothPlastic, { collide = false, shadow = false })
	local right = P(model, "Paper", Vector3.new(0.68, 0.03, 0.95), cf * CFrame.new(0.36, 0.06, 0) * CFrame.Angles(0, 0, math.rad(3)), PAPER, Enum.Material.SmoothPlastic, { collide = false, shadow = false })
	scribble(left, Enum.NormalId.Top, 7, true)
	scribble(right, Enum.NormalId.Top, 6, true)
	return right
end

local function foldingTable(model, cf)
	local h = 2.6
	local top = P(model, "TableTop", Vector3.new(4, 0.14, 2.2), cf * CFrame.new(0, h - 0.07, 0), Color3.fromRGB(96, 90, 78), Enum.Material.Wood)
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			P(model, "Leg", Vector3.new(0.12, h - 0.14, 0.12), cf * CFrame.new(sx * 1.8, (h - 0.14) / 2, sz * 0.95), Color3.fromRGB(40, 42, 44), Enum.Material.Metal)
		end
	end
	P(model, "Brace", Vector3.new(3.6, 0.08, 0.08), cf * CFrame.new(0, 0.6, 0), Color3.fromRGB(40, 42, 44), Enum.Material.Metal)
	return cf * CFrame.new(0, h, 0), top
end

local function crate(model, cf, size)
	size = size or Vector3.new(2.2, 1.7, 2.2)
	local body = P(model, "Crate", size, cf * CFrame.new(0, size.Y / 2, 0), Color3.fromRGB(118, 90, 58), Enum.Material.Wood)
	for _, y in ipairs({ 0.25, size.Y - 0.25 }) do
		P(model, "Band", Vector3.new(size.X + 0.04, 0.16, size.Z + 0.04), cf * CFrame.new(0, y, 0), Color3.fromRGB(80, 60, 38), Enum.Material.Wood, { shadow = false })
	end
	return cf * CFrame.new(0, size.Y, 0), body
end

local function radio(model, cf)
	P(model, "Radio", Vector3.new(1.2, 0.75, 0.7), cf * CFrame.new(0, 0.375, 0), Color3.fromRGB(58, 68, 50), Enum.Material.Metal, { collide = false })
	P(model, "Dial", Vector3.new(0.05, 0.2, 0.2), cf * CFrame.new(0.3, 0.45, -0.36) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(20, 20, 20), Enum.Material.SmoothPlastic,
		{ collide = false, shape = Enum.PartType.Cylinder, shadow = false })
	P(model, "Antenna", Vector3.new(0.04, 1.6, 0.04), cf * CFrame.new(-0.45, 1.5, 0.2) * CFrame.Angles(0, 0, math.rad(-8)), Color3.fromRGB(30, 30, 30), Enum.Material.Metal, { collide = false, shadow = false })
	local glow = P(model, "Lamp", Vector3.new(0.1, 0.1, 0.05), cf * CFrame.new(-0.3, 0.5, -0.36), Color3.fromRGB(255, 120, 60), Enum.Material.Neon, { collide = false, shadow = false })
	local l = Instance.new("PointLight")
	l.Color = Color3.fromRGB(255, 150, 90)
	l.Range = 6
	l.Brightness = 0.8
	l.Parent = glow
end

local function noticeBoard(model, cf)
	for _, sx in ipairs({ -1.5, 1.5 }) do
		P(model, "Post", Vector3.new(0.25, 4.6, 0.25), cf * CFrame.new(sx, 2.3, 0), Color3.fromRGB(70, 56, 40), Enum.Material.Wood)
	end
	P(model, "Board", Vector3.new(3.4, 2.3, 0.14), cf * CFrame.new(0, 3.2, 0), Color3.fromRGB(150, 112, 74), Enum.Material.Wood)
	P(model, "Roof", Vector3.new(3.9, 0.15, 0.7), cf * CFrame.new(0, 4.45, -0.05), Color3.fromRGB(56, 50, 46), Enum.Material.Wood)
	local rng = Random.new(7)
	for i = 1, 3 do
		local old = P(model, "OldNotice", Vector3.new(rng:NextNumber(0.7, 0.95), rng:NextNumber(0.9, 1.2), 0.02),
			cf * CFrame.new(-1.0 + (i - 1) * 0.55, 3.0 + rng:NextNumber(-0.3, 0.4), -0.08 - i * 0.003) * CFrame.Angles(0, 0, math.rad(rng:NextNumber(-6, 6))),
			Color3.fromRGB(196, 190, 170), Enum.Material.SmoothPlastic, { collide = false, shadow = false })
		scribble(old, Enum.NormalId.Front, 5, false)
	end
	local paper = P(model, "Paper", Vector3.new(1.35, 1.8, 0.02), cf * CFrame.new(0.75, 3.15, -0.1) * CFrame.Angles(0, 0, math.rad(-3)),
		Color3.fromRGB(236, 232, 220), Enum.Material.SmoothPlastic, { collide = false, shadow = false })
	local sg = gui(paper, Enum.NormalId.Front, 80)
	L(sg, "EVACUATION ORDER", { Size = UDim2.new(0.84, 0, 0.09, 0), Position = UDim2.new(0.08, 0, 0.07, 0),
		TextColor3 = Color3.fromRGB(150, 28, 24), FontFace = Font.new("rbxasset://fonts/families/SpecialElite.json", Enum.FontWeight.Bold) })
	F(sg, { Size = UDim2.new(0.84, 0, 0, 3), Position = UDim2.new(0.08, 0, 0.18, 0), BackgroundColor3 = Color3.fromRGB(150, 28, 24) })
	for i = 1, 9 do
		F(sg, { Size = UDim2.new(i % 3 == 0 and 0.5 or 0.8, 0, 0, 3), Position = UDim2.new(0.1, 0, 0.24 + i * 0.07, 0),
			BackgroundColor3 = INK, BackgroundTransparency = 0.35 })
	end
	P(model, "Pin", Vector3.new(0.08, 0.08, 0.08), cf * CFrame.new(0.75, 3.98, -0.13), Color3.fromRGB(190, 30, 30), Enum.Material.SmoothPlastic, { collide = false, shadow = false })
	return paper
end

---------------------------------------------------------------------------
-- Safe / locker / vending machine
---------------------------------------------------------------------------
local function buildSafe(id, cf)
	local m = Instance.new("Model")
	m.Name = id
	m:SetAttribute("SafeId", id)
	m:SetAttribute("WardSecretProp", true)
	local W, H, D = 2.6, 2.8, 2.3
	local body = P(m, "Body", Vector3.new(W, H, D), cf * CFrame.new(0, H / 2 + 0.15, 0), Color3.fromRGB(52, 60, 56), Enum.Material.Metal)
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			P(m, "Foot", Vector3.new(0.35, 0.15, 0.35), cf * CFrame.new(sx * (W / 2 - 0.3), 0.075, sz * (D / 2 - 0.3)), Color3.fromRGB(26, 26, 26), Enum.Material.Metal)
		end
	end
	local door = P(m, "Door", Vector3.new(W - 0.3, H - 0.3, 0.12), cf * CFrame.new(0, H / 2 + 0.15, -D / 2 - 0.06), Color3.fromRGB(60, 70, 64), Enum.Material.Metal)
	local sg = gui(door, Enum.NormalId.Front, 100)
	local dial = F(sg, { Size = UDim2.fromOffset(110, 110), Position = UDim2.new(0.42, 0, 0.42, 0), AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.fromRGB(28, 29, 30) })
	Instance.new("UICorner", dial).CornerRadius = UDim.new(1, 0)
	local st = Instance.new("UIStroke"); st.Color = Color3.fromRGB(170, 172, 168); st.Thickness = 4; st.Parent = dial
	for i = 0, 7 do
		local a = math.rad(i * 45)
		F(dial, { Size = UDim2.fromOffset(4, 12), Position = UDim2.fromOffset(55 + math.sin(a) * 44, 55 - math.cos(a) * 44), AnchorPoint = Vector2.new(0.5, 0.5),
			Rotation = i * 45, BackgroundColor3 = Color3.fromRGB(220, 214, 200) })
	end
	local knob = F(dial, { Size = UDim2.fromOffset(46, 46), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(90, 92, 94) })
	Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)
	F(sg, { Size = UDim2.fromOffset(80, 16), Position = UDim2.new(0.8, 0, 0.42, 0), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(170, 172, 174) })
	F(sg, { Size = UDim2.fromOffset(28, 28), Position = UDim2.new(0.8, 0, 0.42, 0), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(40, 42, 44) })
	L(sg, "KUROGANE", { Size = UDim2.new(0.5, 0, 0.07, 0), Position = UDim2.new(0.25, 0, 0.8, 0), TextColor3 = Color3.fromRGB(200, 180, 120),
		FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold) })
	m.PrimaryPart = body
	return m
end

local function buildLocker(spot, cf)
	local m = Instance.new("Model")
	m.Name = spot.name
	m:SetAttribute("LootTable", spot.lootTable)
	m:SetAttribute("RequiresKey", spot.key)
	m:SetAttribute("WardSecretProp", true)
	local W, H, D = 3.2, 6.4, 1.8
	local body = P(m, "Body", Vector3.new(W, H, D), cf * CFrame.new(0, H / 2, 0), spot.color, Enum.Material.Metal)
	local door = P(m, "Door", Vector3.new(W - 0.2, H - 0.3, 0.12), cf * CFrame.new(0, H / 2, -D / 2 - 0.06), spot.color:Lerp(Color3.new(1, 1, 1), 0.06), Enum.Material.Metal)
	-- dark inside and two shelves, hidden behind the door until it swings open
	P(m, "Interior", Vector3.new(W - 0.36, H - 0.5, 0.02), cf * CFrame.new(0, H / 2, -D / 2 - 0.01), Color3.fromRGB(16, 17, 19),
		Enum.Material.SmoothPlastic, { collide = false, shadow = false })
	for _, f in ipairs({ 0.34, 0.62 }) do
		P(m, "Shelf", Vector3.new(W - 0.36, 0.08, 0.04), cf * CFrame.new(0, H * f, -D / 2 - 0.02), spot.color:Lerp(Color3.new(0, 0, 0), 0.35),
			Enum.Material.Metal, { collide = false, shadow = false })
	end
	local sg = gui(door, Enum.NormalId.Front, 60)
	L(sg, spot.label, { Size = UDim2.new(0.8, 0, 0.07, 0), Position = UDim2.new(0.1, 0, 0.08, 0), TextColor3 = Color3.fromRGB(230, 222, 200),
		TextTransparency = 0.15, FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold) })
	L(sg, spot.sub, { Size = UDim2.new(0.8, 0, 0.025, 0), Position = UDim2.new(0.1, 0, 0.16, 0), TextColor3 = Color3.fromRGB(230, 222, 200), TextTransparency = 0.35,
		FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold) })
	for i = 1, 6 do
		F(sg, { Size = UDim2.new(0.5, 0, 0, 5), Position = UDim2.new(0.25, 0, 0.26 + i * 0.03, 0), BackgroundColor3 = Color3.fromRGB(18, 20, 22), BackgroundTransparency = 0.2 })
		F(sg, { Size = UDim2.new(0.5, 0, 0, 5), Position = UDim2.new(0.25, 0, 0.7 + i * 0.03, 0), BackgroundColor3 = Color3.fromRGB(18, 20, 22), BackgroundTransparency = 0.2 })
	end
	F(sg, { Size = UDim2.new(0.04, 0, 0.14, 0), Position = UDim2.new(0.86, 0, 0.47, 0), BackgroundColor3 = Color3.fromRGB(150, 152, 154) })
	local lockCF = cf * CFrame.new(W / 2 - 0.45, H * 0.52, -D / 2 - 0.2)
	local lock = Instance.new("Model")
	lock.Name = "Padlock"
	P(lock, "LockBody", Vector3.new(0.42, 0.48, 0.18), lockCF, Color3.fromRGB(190, 156, 70), Enum.Material.Metal, { collide = false })
	P(lock, "Shackle", Vector3.new(0.06, 0.34, 0.34), lockCF * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(170, 172, 174), Enum.Material.Metal,
		{ collide = false, shape = Enum.PartType.Cylinder })
	lock.Parent = m
	m.PrimaryPart = body
	return m
end

local function buildVending(cf)
	local m = Instance.new("Model")
	m.Name = "VendingMachine"
	m:SetAttribute("WardSecretProp", true)
	local W, H, D = 3.4, 6.6, 2.6
	local body = P(m, "Body", Vector3.new(W, H, D), cf * CFrame.new(0, H / 2, 0), Color3.fromRGB(150, 30, 34), Enum.Material.SmoothPlastic)
	local window = P(m, "Window", Vector3.new(W - 0.4, 3.3, 0.08), cf * CFrame.new(0, 4.2, -D / 2 - 0.04), Color3.fromRGB(230, 236, 240), Enum.Material.Glass,
		{ collide = false, shadow = false })
	local sg = gui(window, Enum.NormalId.Front, 60)
	sg.LightInfluence = 0
	sg.Brightness = 1.4
	F(sg, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(226, 232, 236) })
	local goods = { Color3.fromRGB(196, 46, 40), Color3.fromRGB(60, 120, 70), Color3.fromRGB(200, 170, 60), Color3.fromRGB(70, 90, 150),
		Color3.fromRGB(150, 150, 150), Color3.fromRGB(110, 70, 50) }
	for row = 0, 2 do
		F(sg, { Size = UDim2.new(0.92, 0, 0, 4), Position = UDim2.new(0.04, 0, 0.3 + row * 0.31, 0), BackgroundColor3 = Color3.fromRGB(120, 124, 128) })
		for col = 0, 4 do
			local c = goods[(row * 5 + col) % #goods + 1]
			F(sg, { Size = UDim2.new(0.13, 0, 0.2, 0), Position = UDim2.new(0.06 + col * 0.18, 0, 0.09 + row * 0.31, 0), BackgroundColor3 = c })
			F(sg, { Size = UDim2.new(0.12, 0, 0, 10), Position = UDim2.new(0.065 + col * 0.18, 0, 0.32 + row * 0.31, 0), BackgroundColor3 = Color3.fromRGB(40, 40, 40) })
		end
	end
	local header = P(m, "Header", Vector3.new(W - 0.4, 0.7, 0.06), cf * CFrame.new(0, 6.15, -D / 2 - 0.03), Color3.fromRGB(240, 238, 230), Enum.Material.Neon,
		{ collide = false, shadow = false })
	local hg = gui(header, Enum.NormalId.Front, 60)
	hg.LightInfluence = 0
	L(hg, "SUPPLY  \u{88DC}\u{7D66}", { Size = UDim2.new(0.9, 0, 0.75, 0), Position = UDim2.new(0.05, 0, 0.12, 0), TextColor3 = Color3.fromRGB(150, 30, 34),
		FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold) })
	local panel = P(m, "Panel", Vector3.new(W - 0.4, 1.6, 0.06), cf * CFrame.new(0, 1.95, -D / 2 - 0.03), Color3.fromRGB(34, 34, 36), Enum.Material.SmoothPlastic,
		{ collide = false, shadow = false })
	local pg = gui(panel, Enum.NormalId.Front, 60)
	F(pg, { Size = UDim2.new(0.12, 0, 0.3, 0), Position = UDim2.new(0.78, 0, 0.15, 0), BackgroundColor3 = Color3.fromRGB(180, 182, 184) })
	F(pg, { Size = UDim2.new(0.03, 0, 0.18, 0), Position = UDim2.new(0.825, 0, 0.21, 0), BackgroundColor3 = Color3.fromRGB(20, 20, 20) })
	L(pg, "\u{00A5}", { Size = UDim2.new(0.1, 0, 0.25, 0), Position = UDim2.new(0.79, 0, 0.5, 0), TextColor3 = Color3.fromRGB(255, 196, 70),
		FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold) })
	P(m, "Tray", Vector3.new(W - 1.0, 0.7, 0.3), cf * CFrame.new(-0.2, 0.75, -D / 2 - 0.1), Color3.fromRGB(16, 16, 18), Enum.Material.SmoothPlastic, { shadow = false })
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(220, 236, 255)
	glow.Range = 12
	glow.Brightness = 1.1
	glow.Shadows = true
	glow.Parent = window
	m.PrimaryPart = body
	return m
end

---------------------------------------------------------------------------
-- Build
---------------------------------------------------------------------------
function Builder.Build()
	local report = {}
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("Model") and d:GetAttribute("WardSecretProp") then d:Destroy() end
	end
	local root = workspace:FindFirstChild("WardSecrets") or Instance.new("Folder")
	root.Name = "WardSecrets"
	root.Parent = workspace
	local filesF = root:FindFirstChild("Files") or Instance.new("Folder")
	filesF.Name = "Files"; filesF.Parent = root
	local safesF = root:FindFirstChild("Safes") or Instance.new("Folder")
	safesF.Name = "Safes"; safesF.Parent = root
	for _, c in ipairs(filesF:GetChildren()) do c:Destroy() end
	for _, c in ipairs(safesF:GetChildren()) do c:Destroy() end

	rayParams.FilterDescendantsInstances = exclusions()
	local fileModels = {}

	local function fileModel(id)
		local m = Instance.new("Model")
		m.Name = "File_" .. id
		m:SetAttribute("FileId", id)
		m:SetAttribute("WardSecretProp", true)
		return m
	end

	-- 1) files that stand on their own
	for id, spot in pairs(SPOTS.files) do
		if spot.kind ~= "onSafe" then
			local m = fileModel(id)
			local pos = surface(spot.x, spot.z, spot.top)
			local cf = baseCF(pos, spot)
			local spin = CFrame.Angles(0, math.rad(spot.rot or 0), 0)
			local paper
			if spot.kind == "board" then
				paper = noticeBoard(m, cf)
			elseif spot.kind == "ground" then
				paper = sheet(m, cf * spin, true)
			elseif spot.kind == "onTop" then
				if spot.notebook then paper = notebook(m, cf * spin) else paper = (clipboard(m, cf * spin)) end
			elseif spot.kind == "crate" then
				local top = crate(m, cf)
				paper = sheet(m, top * spin, true)
			elseif spot.kind == "table" then
				local top = foldingTable(m, cf)
				if spot.radio then radio(m, top * CFrame.new(1.2, 0, 0.1)) end
				if spot.clip then paper = (clipboard(m, top * CFrame.new(spot.radio and -0.6 or 0, 0, 0) * CFrame.Angles(0, math.rad(8), 0))) else paper = sheet(m, top, false) end
			end
			m.PrimaryPart = paper
			m.Parent = filesF
			fileModels[id] = { model = m, cf = cf }
			table.insert(report, ("%s at (%.1f, %.1f, %.1f)"):format(id, pos.X, pos.Y, pos.Z))
		end
	end

	-- 2) safes
	local safeCF = {}
	for id, spot in pairs(SPOTS.safes) do
		local cf
		if spot.nextTo then
			local ref = fileModels[spot.nextTo]
			local p = ref.cf * CFrame.new(spot.offset)
			local pos = surface(p.X, p.Z)
			cf = CFrame.lookAt(pos, pos + ref.cf.LookVector)
		else
			local pos = surface(spot.x, spot.z, spot.top)
			cf = baseCF(pos, spot)
		end
		local m = buildSafe(id, cf)
		m.Parent = safesF
		safeCF[id] = { cf = cf, model = m }
		table.insert(report, ("%s at (%.1f, %.1f, %.1f)"):format(id, cf.X, cf.Y, cf.Z))
	end

	-- 3) files that lie on a safe
	for id, spot in pairs(SPOTS.files) do
		if spot.kind == "onSafe" then
			local s = safeCF[spot.safe]
			local body = s.model.PrimaryPart
			local top = body.CFrame * CFrame.new(-0.2, body.Size.Y / 2, 0.1) * CFrame.Angles(0, math.rad(spot.rot or 0), 0)
			local m = fileModel(id)
			m.PrimaryPart = sheet(m, top, true)
			m.Parent = filesF
			table.insert(report, ("%s on %s"):format(id, spot.safe))
		end
	end

	-- 4) lockers (loot containers that need a key)
	local containers = workspace:FindFirstChild("LootContainers")
	for _, spot in ipairs(SPOTS.lockers) do
		local pos = surface(spot.x, spot.z, spot.top)
		local m = buildLocker(spot, baseCF(pos, spot))
		m.Parent = containers
		table.insert(report, ("%s at (%.1f, %.1f, %.1f)"):format(spot.name, pos.X, pos.Y, pos.Z))
	end

	-- 5) the Sanctuary vending machine
	local v = SPOTS.vending
	local vpos = surface(v.x, v.z, v.top)
	local vm = buildVending(baseCF(vpos, v))
	vm.Parent = workspace:FindFirstChild("Lobby")
	table.insert(report, ("VendingMachine at (%.1f, %.1f, %.1f)"):format(vpos.X, vpos.Y, vpos.Z))

	return table.concat(report, "\n")
end

return Builder
