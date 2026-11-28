-- RangeBuilder (ServerStorage, Studio tool)
--
-- Builds the Sanctuary's shooting range into workspace.Lobby.Range:
--   require(game.ServerStorage.RangeBuilder).build()
-- Re-running replaces the old one. RangeService (ServerScriptService) runs it.
--
-- Layout (Roblox studs, lanes run north, +Z):
--   firing line z = 262 (shooters stand at z 251-262, just north of the red
--   bridge), stop fence z = 271, targets at z 279 / 289 / 297, backstop z 301.
--   Five lanes, x -78 .. -34. Practice anomalies spawn at z 296 (SpawnZ).

local RangeBuilder = {}

-- Nov 2026: moved out of the garden to the market street (MarketBuilder); fires north into the garden cliff
RangeBuilder.X0, RangeBuilder.X1 = 20, 64
RangeBuilder.GROUND = 2.2
RangeBuilder.LINE_Z = 115
RangeBuilder.FENCE_Z = 124
RangeBuilder.BACK_Z = 151
RangeBuilder.LANES = 5
RangeBuilder.TARGET_Z = { 132, 142, 150 }

local WOOD = Color3.fromRGB(110, 82, 56)
local DARKWOOD = Color3.fromRGB(70, 52, 38)
local SAND = Color3.fromRGB(150, 132, 98)
local OLIVE = Color3.fromRGB(78, 84, 58)
local STEEL = Color3.fromRGB(70, 72, 76)
local PAPER = Color3.fromRGB(226, 220, 204)

local function part(parent, props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do p[k] = v end
	p.Parent = parent
	return p
end

local function label(p, face, text, size, color, bg)
	local g = Instance.new("SurfaceGui")
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 40
	g.LightInfluence = 0.6
	g.Parent = p
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = bg and 0 or 1
	t.BackgroundColor3 = bg or Color3.new()
	t.TextColor3 = color or Color3.fromRGB(235, 230, 220)
	t.TextScaled = true
	t.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
	t.Text = text
	t.Parent = g
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.04, 0); pad.PaddingRight = UDim.new(0.04, 0)
	pad.PaddingTop = UDim.new(0.08, 0); pad.PaddingBottom = UDim.new(0.08, 0)
	pad.Parent = t
	return t
end

-- a sandbag: a flattened rounded block
local function sandbag(parent, cf)
	local p = part(parent, {
		Name = "Sandbag", Size = Vector3.new(2.4, 0.9, 1.2), CFrame = cf,
		Color = SAND, Material = Enum.Material.Fabric, Shape = Enum.PartType.Block,
	})
	return p
end

local function sandbagWall(parent, x0, x1, z, rows, alongX)
	local n = 0
	for r = 0, rows - 1 do
		local off = (r % 2) * 1.2
		local x = x0 + off
		while x + 1.2 <= x1 do
			local y = RangeBuilder.GROUND + 0.45 + r * 0.85
			local cf = alongX and CFrame.new(x + 1.2, y, z) or CFrame.new(z, y, x + 1.2) * CFrame.Angles(0, math.rad(90), 0)
			sandbag(parent, cf * CFrame.Angles(0, math.rad((n % 3 - 1) * 2), 0))
			x += 2.45
			n += 1
		end
	end
end

-- paper silhouette target on a wooden stand; a Humanoid model so WeaponServer
-- registers hits. The board hinges at its bottom edge (RangeService flips it).
local function target(parent, name, x, z)
	local m = Instance.new("Model")
	m.Name = name
	local G = RangeBuilder.GROUND
	-- stand (doesn't take hits)
	part(m, { Name = "StandL", Size = Vector3.new(0.3, 3.2, 0.3), CFrame = CFrame.new(x - 1.4, G + 1.6, z), Color = DARKWOOD, Material = Enum.Material.Wood, CanCollide = false, CanQuery = false })
	part(m, { Name = "StandR", Size = Vector3.new(0.3, 3.2, 0.3), CFrame = CFrame.new(x + 1.4, G + 1.6, z), Color = DARKWOOD, Material = Enum.Material.Wood, CanCollide = false, CanQuery = false })
	part(m, { Name = "Foot", Size = Vector3.new(3.6, 0.3, 1.4), CFrame = CFrame.new(x, G + 0.15, z), Color = DARKWOOD, Material = Enum.Material.Wood, CanCollide = false, CanQuery = false })
	local hinge = part(m, { Name = "Hinge", Size = Vector3.new(3.0, 0.3, 0.3), CFrame = CFrame.new(x, G + 3.2, z), Color = STEEL, Material = Enum.Material.Metal, CanCollide = false, CanQuery = false })
	-- the board: torso-sized silhouette, bullseye head plate on top. Not named
	-- Torso/Head: a Humanoid forces those parts to collide, and a folded-down
	-- board would then trip the practice anomalies.
	local board = part(m, { Name = "Board", Size = Vector3.new(2.6, 3.6, 0.15), CFrame = CFrame.new(x, G + 5.05, z), Color = PAPER, Material = Enum.Material.SmoothPlastic, CanCollide = false })
	local head = part(m, { Name = "HeadPlate", Size = Vector3.new(1.3, 1.3, 0.15), CFrame = CFrame.new(x, G + 7.55, z), Color = PAPER, Material = Enum.Material.SmoothPlastic, CanCollide = false })
	for _, p in ipairs({ board, head }) do
		p:SetAttribute("RangeTarget", true)
		local g = Instance.new("SurfaceGui")
		g.Face = Enum.NormalId.Front
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 60
		g.Parent = p
		for i, s in ipairs({ 1, 0.7, 0.42, 0.18 }) do
			local f = Instance.new("Frame")
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.Position = UDim2.fromScale(0.5, p == head and 0.5 or 0.42)
			f.Size = UDim2.fromScale(s * (p == head and 0.9 or 0.85), s * (p == head and 0.9 or 0.6))
			f.BackgroundColor3 = (i % 2 == 1) and Color3.fromRGB(28, 26, 24) or PAPER
			f.Parent = g
			local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0.5, 0); c.Parent = f
		end
	end
	-- the hit parts follow the hinge (RangeService rotates the hinge)
	for _, p in ipairs({ board, head }) do
		local w = Instance.new("WeldConstraint"); w.Part0 = hinge; w.Part1 = p; w.Parent = p
		p.Anchored = false
		p.Massless = true
	end
	local hum = Instance.new("Humanoid")
	hum.MaxHealth = 100000; hum.Health = 100000
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.BreakJointsOnDeath = false
	hum.RequiresNeck = false
	hum.Parent = m
	m.PrimaryPart = hinge
	m:SetAttribute("RangeTarget", true)
	m.Parent = parent
	return m
end

function RangeBuilder.build()
	local lobby = workspace:WaitForChild("Lobby")
	local old = lobby:FindFirstChild("Range")
	if old then old:Destroy() end
	local R = Instance.new("Model")
	R.Name = "Range"
	local deco = Instance.new("Folder"); deco.Name = "Deco"; deco.Parent = R
	local targets = Instance.new("Folder"); targets.Name = "Targets"; targets.Parent = R
	local npcs = Instance.new("Folder"); npcs.Name = "NPCs"; npcs.Parent = R

	local X0, X1, G = RangeBuilder.X0, RangeBuilder.X1, RangeBuilder.GROUND
	local W = X1 - X0
	local LZ, FZ, BZ = RangeBuilder.LINE_Z, RangeBuilder.FENCE_Z, RangeBuilder.BACK_Z
	local laneW = W / RangeBuilder.LANES

	-- gravel bed over the lanes, duckboards behind the line
	part(deco, { Name = "LaneBed", Size = Vector3.new(W + 4, 0.2, BZ - LZ), CFrame = CFrame.new((X0 + X1) / 2, G + 0.1, (LZ + BZ) / 2), Color = Color3.fromRGB(96, 92, 84), Material = Enum.Material.Pebble, CanCollide = false })
	part(deco, { Name = "Duckboard", Size = Vector3.new(W + 4, 0.25, 8), CFrame = CFrame.new((X0 + X1) / 2, G + 0.12, LZ - 4.5), Color = WOOD, Material = Enum.Material.WoodPlanks })

	-- firing line: counter, lane dividers, lane numbers
	part(deco, { Name = "Counter", Size = Vector3.new(W, 0.4, 1.6), CFrame = CFrame.new((X0 + X1) / 2, G + 3.2, LZ), Color = WOOD, Material = Enum.Material.WoodPlanks })
	part(deco, { Name = "CounterFront", Size = Vector3.new(W, 3.0, 0.3), CFrame = CFrame.new((X0 + X1) / 2, G + 1.5, LZ + 0.65), Color = DARKWOOD, Material = Enum.Material.WoodPlanks })
	for i = 0, RangeBuilder.LANES do
		local x = X0 + i * laneW
		part(deco, { Name = "Divider", Size = Vector3.new(0.25, 6, 5), CFrame = CFrame.new(x, G + 3, LZ - 2), Color = OLIVE, Material = Enum.Material.Wood })
		part(deco, { Name = "DividerPost", Size = Vector3.new(0.4, 7, 0.4), CFrame = CFrame.new(x, G + 3.5, LZ + 0.4), Color = DARKWOOD, Material = Enum.Material.Wood })
	end
	for i = 1, RangeBuilder.LANES do
		local x = X0 + (i - 0.5) * laneW
		local n = part(deco, { Name = "LaneNo", Size = Vector3.new(1.4, 1.2, 0.12), CFrame = CFrame.new(x - laneW / 2 + 1.3, G + 4.0, LZ + 0.55), Color = PAPER, Material = Enum.Material.SmoothPlastic })
		-- numbered left to right as the shooter sees them (lane 1 is the east end)
		label(n, Enum.NormalId.Front, tostring(RangeBuilder.LANES - i + 1), nil, Color3.fromRGB(20, 20, 20))
		for _, z in ipairs(RangeBuilder.TARGET_Z) do
			target(targets, ("Target_L%d_%d"):format(i, z - LZ), x, z)
		end
	end
	-- distance markers beside the lanes
	for _, z in ipairs(RangeBuilder.TARGET_Z) do
		local m = part(deco, { Name = "DistMark", Size = Vector3.new(1.8, 0.9, 0.1), CFrame = CFrame.new(X0 - 1.8, G + 0.9, z) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(30, 30, 30), Material = Enum.Material.SmoothPlastic })
		label(m, Enum.NormalId.Front, ("%dm"):format(z - LZ), nil, Color3.fromRGB(240, 200, 60))
		label(m, Enum.NormalId.Back, ("%dm"):format(z - LZ), nil, Color3.fromRGB(240, 200, 60))
	end

	-- sandbag walls at both ends of the line (they run along Z)
	sandbagWall(deco, LZ - 10, LZ + 1, X0 - 2.2, 3, false)
	sandbagWall(deco, LZ - 10, LZ + 1, X1 + 2.2, 3, false)

	-- stop fence: chain-link the practice anomalies can't get past
	local fence = Instance.new("Folder"); fence.Name = "StopFence"; fence.Parent = R
	part(fence, { Name = "Mesh", Size = Vector3.new(W + 8, 5, 0.1), CFrame = CFrame.new((X0 + X1) / 2, G + 2.5, FZ), Color = STEEL, Material = Enum.Material.DiamondPlate, Transparency = 0.55, CanQuery = false })
	for i = 0, 8 do
		local x = X0 - 4 + i * (W + 8) / 8
		part(fence, { Name = "Post", Size = Vector3.new(0.3, 5.6, 0.3), CFrame = CFrame.new(x, G + 2.8, FZ), Color = STEEL, Material = Enum.Material.Metal, CanQuery = false })
	end
	part(fence, { Name = "Rail", Size = Vector3.new(W + 8, 0.25, 0.25), CFrame = CFrame.new((X0 + X1) / 2, G + 5.4, FZ), Color = STEEL, Material = Enum.Material.Metal, CanQuery = false })
	-- side walls so nothing wanders off the range
	for _, x in ipairs({ X0 - 4, X1 + 4 }) do
		part(fence, { Name = "SideMesh", Size = Vector3.new(0.1, 5, BZ - FZ), CFrame = CFrame.new(x, G + 2.5, (FZ + BZ) / 2), Color = STEEL, Material = Enum.Material.DiamondPlate, Transparency = 0.55, CanQuery = false })
	end

	-- backstop: timber frame and a sandbag berm
	part(deco, { Name = "Berm", Size = Vector3.new(W + 10, 10, 4), CFrame = CFrame.new((X0 + X1) / 2, G + 5, BZ + 1), Color = Color3.fromRGB(92, 80, 60), Material = Enum.Material.Ground })
	sandbagWall(deco, X0 - 4, X1 + 4, BZ - 1.2, 6, true)
	for i = 0, 6 do
		local x = X0 - 4 + i * (W + 8) / 6
		part(deco, { Name = "Beam", Size = Vector3.new(0.8, 12, 0.8), CFrame = CFrame.new(x, G + 6, BZ - 1.8), Color = DARKWOOD, Material = Enum.Material.Wood })
	end

	-- sign over the line, facing the players walking up from the bridge
	for _, x in ipairs({ X0 - 2, X1 + 2 }) do
		part(deco, { Name = "SignPost", Size = Vector3.new(0.6, 11, 0.6), CFrame = CFrame.new(x, G + 5.5, LZ - 1), Color = DARKWOOD, Material = Enum.Material.Wood })
	end
	local sign = part(deco, { Name = "Sign", Size = Vector3.new(W + 4, 2.4, 0.3), CFrame = CFrame.new((X0 + X1) / 2, G + 9.6, LZ - 1), Color = OLIVE, Material = Enum.Material.Wood })
	label(sign, Enum.NormalId.Front, "\u{5C04}\u{6483}\u{5834}   \u{00B7}   SANCTUARY RANGE   \u{00B7}   GUNS LIVE ON THE LINE ONLY", nil, Color3.fromRGB(236, 228, 210))

	-- floodlights
	for _, x in ipairs({ X0 - 3, X1 + 3 }) do
		part(deco, { Name = "LightPole", Size = Vector3.new(0.5, 14, 0.5), CFrame = CFrame.new(x, G + 7, FZ - 2), Color = STEEL, Material = Enum.Material.Metal })
		local lamp = part(deco, { Name = "Lamp", Size = Vector3.new(1.6, 1, 1), CFrame = CFrame.lookAt(Vector3.new(x, G + 14, FZ - 2), Vector3.new((X0 + X1) / 2, G, (FZ + BZ) / 2)), Color = Color3.fromRGB(240, 236, 220), Material = Enum.Material.Neon })
		local s = Instance.new("SpotLight"); s.Face = Enum.NormalId.Front; s.Range = 60; s.Angle = 70; s.Brightness = 3; s.Color = Color3.fromRGB(255, 240, 210); s.Shadows = true; s.Parent = lamp
	end

	-- the shooters' zone: standing here makes guns live (RangeService)
	part(R, { Name = "FiringLine", Size = Vector3.new(W + 4, 12, 11.5), CFrame = CFrame.new((X0 + X1) / 2, G + 6, LZ - 5.25), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })

	-- console: six buttons (walker / runner / wave x5, next unique type, spawn unique, clear)
	local console = Instance.new("Model"); console.Name = "Console"; console.Parent = R
	local cx, cz = X1 + 9, LZ - 4
	part(console, { Name = "Desk", Size = Vector3.new(3, 3.4, 19), CFrame = CFrame.new(cx, G + 1.7, cz), Color = OLIVE, Material = Enum.Material.Metal })
	local buttons = {
		{ "SpawnWalker", "Walker", "Practice anomaly (slow)", Color3.fromRGB(200, 160, 40) },
		{ "SpawnRunner", "Runner", "Practice anomaly (fast)", Color3.fromRGB(200, 160, 40) },
		{ "SpawnWave", "Wave x5", "Five at once", Color3.fromRGB(200, 160, 40) },
		{ "NextUnique", "Next type", "Pick a unique anomaly", Color3.fromRGB(70, 130, 190) },
		{ "SpawnUnique", "Spawn unique", "Unique anomaly", Color3.fromRGB(130, 60, 170) },
		{ "Clear", "Clear range", "Remove every practice anomaly", Color3.fromRGB(150, 40, 36) },
	}
	for i, b in ipairs(buttons) do
		local z = cz - 7.5 + (i - 1) * 3
		local btn = part(console, { Name = b[1], Size = Vector3.new(1.4, 0.4, 1.4), CFrame = CFrame.new(cx - 0.4, G + 3.6, z), Color = b[4], Material = Enum.Material.Neon })
		local pp = Instance.new("ProximityPrompt")
		pp.Name = "Prompt"
		pp.ActionText = b[2]
		pp.ObjectText = b[3]
		pp.MaxActivationDistance = 3.2 -- buttons are 3 apart: only the one in front of you
		pp.RequiresLineOfSight = false
		pp.HoldDuration = 0
		pp.Parent = btn
		btn:SetAttribute("RangeButton", b[1])
	end
	-- scoreboard: its big face looks west, at whoever stands at the console
	local board = part(console, { Name = "Board", Size = Vector3.new(11, 5, 0.3), CFrame = CFrame.new(cx + 1.4, G + 6.4, cz) * CFrame.Angles(0, math.rad(-90), 0), Color = Color3.fromRGB(24, 26, 24), Material = Enum.Material.SmoothPlastic })
	local t = label(board, Enum.NormalId.Front, "RANGE\nwalk onto the line to shoot", nil, Color3.fromRGB(230, 225, 210))
	t.Name = "ScoreText"
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextYAlignment = Enum.TextYAlignment.Top
	t.FontFace = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Medium)
	board:FindFirstChildOfClass("SurfaceGui").Face = Enum.NormalId.Back

	R:SetAttribute("SpawnZ", BZ - 5)
	R.Parent = lobby
	return R
end

return RangeBuilder
