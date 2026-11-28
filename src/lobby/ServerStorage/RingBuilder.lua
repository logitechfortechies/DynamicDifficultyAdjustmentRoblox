-- RingBuilder (Studio tool): the Sanctuary's sparring ring, workspace.Lobby.Ring.
--   require(game.ServerStorage.RingBuilder:Clone()).build()
-- Rebuilding replaces the old ring. BoxingService runs it (partners, zone, console).
--   RingZone          the box above the canvas; standing in it sets InRing
--   Walls             invisible, collision group RingWall: they keep sparring
--                     partners (group SparPartner) in; players walk through
--   Console.Buttons   one part per partner choice, a ProximityPrompt each
--   Spawn             where partners come in

local PhysicsService = game:GetService("PhysicsService")

local RB = {}
RB.CENTER = Vector3.new(3, 2.2, 72) -- market street, south side (moved out of the garden Nov 2026)
RB.SIZE = 24                             -- canvas side
RB.HEIGHT = 2                            -- platform height
local OSWALD = "rbxasset://fonts/families/Oswald.json"

local function part(parent, name, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do p[k] = v end
	p.Parent = parent
	return p
end

local function cyl(parent, name, a, b, dia, color, mat)
	local len = (b - a).Magnitude
	return part(parent, name, {
		Shape = Enum.PartType.Cylinder, Size = Vector3.new(len, dia, dia),
		CFrame = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0),
		Color = color, Material = mat or Enum.Material.SmoothPlastic,
	})
end

local function setupGroups()
	for _, g in ipairs({ "RingWall", "SparPartner" }) do
		if not PhysicsService:IsCollisionGroupRegistered(g) then PhysicsService:RegisterCollisionGroup(g) end
	end
	-- the walls stop only sparring partners; players step through the ropes
	for _, g in ipairs(PhysicsService:GetRegisteredCollisionGroups()) do
		if g.name ~= "RingWall" then
			PhysicsService:CollisionGroupSetCollidable("RingWall", g.name, g.name == "SparPartner")
		end
	end
end

local function label(parent, face, ppsm, lines)
	local sg = Instance.new("SurfaceGui")
	sg.Face = face
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = ppsm
	sg.LightInfluence = 0.4
	sg.Parent = parent
	local list = Instance.new("UIListLayout")
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 6)
	list.Parent = sg
	for i, l in ipairs(lines) do
		local t = Instance.new("TextLabel")
		t.LayoutOrder = i
		t.BackgroundTransparency = 1
		t.Size = UDim2.new(1, -20, 0, l.size + 8)
		t.Text = l.text
		t.TextSize = l.size
		t.TextColor3 = l.color or Color3.fromRGB(232, 224, 210)
		if not l.cjk then t.FontFace = Font.new(OSWALD, l.bold and Enum.FontWeight.Bold or Enum.FontWeight.Medium) end
		t.TextWrapped = true
		t.Parent = sg
	end
	return sg
end

function RB.build()
	setupGroups()
	local lobby = workspace:WaitForChild("Lobby")
	local old = lobby:FindFirstChild("Ring")
	if old then old:Destroy() end
	local ring = Instance.new("Model")
	ring.Name = "Ring"
	local C, S, H = RB.CENTER, RB.SIZE, RB.HEIGHT
	local top = C.Y + H
	local WOOD = Color3.fromRGB(62, 42, 30)
	local LACQUER = Color3.fromRGB(24, 20, 20)
	local RED = Color3.fromRGB(158, 30, 26)
	local IVORY = Color3.fromRGB(226, 216, 196)

	part(ring, "Platform", { Size = Vector3.new(S + 1, H, S + 1), CFrame = CFrame.new(C + Vector3.new(0, H / 2, 0)), Color = WOOD, Material = Enum.Material.WoodPlanks })
	part(ring, "Skirt", { Size = Vector3.new(S + 1.3, 0.35, S + 1.3), CFrame = CFrame.new(C.X, top - 0.25, C.Z), Color = LACQUER, Material = Enum.Material.SmoothPlastic })
	part(ring, "Canvas", { Size = Vector3.new(S, 0.2, S), CFrame = CFrame.new(C.X, top + 0.1, C.Z), Color = IVORY, Material = Enum.Material.Fabric })
	part(ring, "Emblem", { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.04, 9, 9), CFrame = CFrame.new(C.X, top + 0.22, C.Z) * CFrame.Angles(0, 0, math.rad(90)), Color = RED, Material = Enum.Material.Fabric, CanCollide = false, CanQuery = false })
	local emblemText = part(ring, "EmblemText", { Size = Vector3.new(7, 0.05, 7), CFrame = CFrame.new(C.X, top + 0.26, C.Z), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	label(emblemText, Enum.NormalId.Top, 40, { { text = "稽古", size = 150, cjk = true, color = IVORY } })

	local h = S / 2 - 0.4
	local corners = { Vector3.new(-h, 0, -h), Vector3.new(h, 0, -h), Vector3.new(h, 0, h), Vector3.new(-h, 0, h) }
	local posts = {}
	for i, off in ipairs(corners) do
		local base = Vector3.new(C.X + off.X, top, C.Z + off.Z)
		cyl(ring, "Post" .. i, base, base + Vector3.new(0, 5, 0), 0.7, LACQUER)
		part(ring, "PostCap" .. i, { Shape = Enum.PartType.Ball, Size = Vector3.new(0.85, 0.85, 0.85), CFrame = CFrame.new(base + Vector3.new(0, 5.1, 0)), Color = Color3.fromRGB(190, 150, 70), Material = Enum.Material.Metal })
		local inward = -Vector3.new(off.X, 0, off.Z).Unit
		part(ring, "CornerPad" .. i, { Size = Vector3.new(0.9, 3.8, 0.9), CFrame = CFrame.new(base + inward * 0.55 + Vector3.new(0, 2.6, 0)), Color = (i % 2 == 1) and RED or IVORY, Material = Enum.Material.Fabric, CanCollide = false })
		posts[i] = base
	end
	local ropeColors = { RED, IVORY, RED }
	for i = 1, 4 do
		local a, b = posts[i], posts[i % 4 + 1]
		for tier, y in ipairs({ 1.3, 2.4, 3.5 }) do
			local r = cyl(ring, ("Rope%d_%d"):format(i, tier), a + Vector3.new(0, y, 0), b + Vector3.new(0, y, 0), 0.22, ropeColors[tier], Enum.Material.Fabric)
			r.CanCollide = false
		end
	end

	local walls = Instance.new("Folder"); walls.Name = "Walls"; walls.Parent = ring
	for i = 1, 4 do
		local a, b = posts[i], posts[i % 4 + 1]
		local mid = (a + b) / 2 + Vector3.new(0, 3.5, 0)
		part(walls, "Wall" .. i, {
			Size = Vector3.new((b - a).Magnitude, 7, 0.6), CFrame = CFrame.lookAt(mid, mid + (b - a).Unit) * CFrame.Angles(0, math.rad(90), 0),
			Transparency = 1, CanQuery = false, CanTouch = false, CollisionGroup = "RingWall",
		})
	end

	part(ring, "RingZone", { Size = Vector3.new(S, 10, S), CFrame = CFrame.new(C.X, top + 5, C.Z), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	part(ring, "Spawn", { Size = Vector3.new(2, 0.2, 2), CFrame = CFrame.new(C.X, top + 0.2, C.Z + S / 2 - 4), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	for i, hh in ipairs({ 0.7, 1.4 }) do
		part(ring, "Step" .. i, { Size = Vector3.new(4, hh, 1.2), CFrame = CFrame.new(C.X, C.Y + hh / 2, C.Z - S / 2 - 0.5 - (2 - i) * 1.2 - 0.6), Color = WOOD, Material = Enum.Material.WoodPlanks })
	end

	for i, off in ipairs({ Vector3.new(-S / 2 - 3, 0, -S / 2 - 3), Vector3.new(S / 2 + 3, 0, S / 2 + 3) }) do
		local base = Vector3.new(C.X + off.X, C.Y, C.Z + off.Z)
		cyl(ring, "LampPole" .. i, base, base + Vector3.new(0, 13, 0), 0.5, LACQUER)
		local lamp = part(ring, "Lamp" .. i, { Size = Vector3.new(1.6, 1.0, 1.6), CFrame = CFrame.lookAt(base + Vector3.new(0, 13, 0), Vector3.new(C.X, top, C.Z)), Color = Color3.fromRGB(255, 226, 170), Material = Enum.Material.Neon })
		local sl = Instance.new("SpotLight")
		sl.Face = Enum.NormalId.Front; sl.Angle = 75; sl.Range = 30; sl.Brightness = 3.2; sl.Color = Color3.fromRGB(255, 232, 196); sl.Shadows = true
		sl.Parent = lamp
	end
	local fill = part(ring, "Fill", { Size = Vector3.new(0.2, 0.2, 0.2), CFrame = CFrame.new(C.X, top + 12, C.Z), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	local pl = Instance.new("PointLight"); pl.Range = 22; pl.Brightness = 0.9; pl.Color = Color3.fromRGB(255, 236, 210); pl.Parent = fill

	local signPos = Vector3.new(C.X - 8, C.Y, C.Z - S / 2 - 6)
	for _, dx in ipairs({ -3, 3 }) do
		part(ring, "SignLeg", { Size = Vector3.new(0.4, 4.2, 0.4), CFrame = CFrame.new(signPos + Vector3.new(dx, 2.1, 0)), Color = LACQUER, Material = Enum.Material.Wood })
	end
	local board = part(ring, "SignBoard", { Size = Vector3.new(7.4, 3.6, 0.3), CFrame = CFrame.new(signPos + Vector3.new(0, 4.6, 0)) * CFrame.Angles(0, math.rad(180), 0), Color = WOOD, Material = Enum.Material.Wood })
	label(board, Enum.NormalId.Front, 60, {
		{ text = "稽古場", size = 64, cjk = true, color = Color3.fromRGB(240, 200, 120) },
		{ text = "SPARRING RING", size = 38, bold = true },
		{ text = "Step in.  LEFT MOUSE fights  \u{00B7}  hold for a heavy  \u{00B7}  RIGHT MOUSE shoves", size = 18 },
		{ text = "Pick a partner at the console.  Nobody gets hurt in here.", size = 18, color = Color3.fromRGB(190, 182, 170) },
	})

	local console = Instance.new("Model"); console.Name = "Console"; console.Parent = ring
	local deskPos = Vector3.new(C.X + 7, C.Y, C.Z - S / 2 - 5)
	part(console, "Desk", { Size = Vector3.new(11, 3, 2), CFrame = CFrame.new(deskPos + Vector3.new(0, 1.5, 0)), Color = WOOD, Material = Enum.Material.Wood })
	part(console, "DeskTop", { Size = Vector3.new(11.4, 0.25, 2.4), CFrame = CFrame.new(deskPos + Vector3.new(0, 3.1, 0)), Color = LACQUER })
	local buttons = Instance.new("Folder"); buttons.Name = "Buttons"; buttons.Parent = console
	local CHOICES = {
		{ id = "Shambler", text = "SHAMBLER", color = Color3.fromRGB(200, 186, 150) },
		{ id = "Pair",     text = "TWO AT ONCE", color = Color3.fromRGB(214, 160, 70) },
		{ id = "Runner",   text = "RUNNER", color = Color3.fromRGB(110, 170, 210) },
		{ id = "Brute",    text = "BRUTE", color = Color3.fromRGB(190, 60, 50) },
		{ id = "Clear",    text = "CLEAR RING", color = Color3.fromRGB(120, 120, 120) },
	}
	for i, ch in ipairs(CHOICES) do
		local x = (i - 3) * 2.1
		local b = part(buttons, ch.id, { Size = Vector3.new(1.5, 0.35, 1.2), CFrame = CFrame.new(deskPos + Vector3.new(x, 3.4, 0)), Color = ch.color, Material = Enum.Material.Neon })
		b:SetAttribute("Choice", ch.id)
		local pr = Instance.new("ProximityPrompt")
		pr.Name = "Prompt"; pr.ActionText = ch.text; pr.ObjectText = (ch.id == "Clear") and "Sparring ring" or "Sparring partner"
		pr.HoldDuration = 0.25; pr.MaxActivationDistance = 4.5; pr.RequiresLineOfSight = false
		pr.Parent = b
		local tag = part(buttons, ch.id .. "Label", { Size = Vector3.new(2.0, 0.6, 0.05), CFrame = CFrame.new(deskPos + Vector3.new(x, 2.4, -1.03)) * CFrame.Angles(0, math.rad(180), 0), Transparency = 1, CanCollide = false, CanQuery = false })
		label(tag, Enum.NormalId.Front, 60, { { text = ch.text, size = 20, bold = true, color = ch.color } })
	end

	ring.Parent = lobby
	return ring
end

return RB
