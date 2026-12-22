-- LootPlacement (dev tool -- lives in ServerStorage, never runs in game)
--
-- Places searchable loot containers around the ward into
-- Workspace.LootContainers (LootService runs them in game). Fixed seed, so a
-- rebuild gives the same layout. Move/delete containers by hand afterwards if
-- you like; LootService works with whatever is in the folder.
--     require(game.ServerStorage.LootPlacement:Clone()).Build()

local M = {}
M.SEED = 11
M.AREA = { x0 = -425, x1 = 275, z0 = -218, z1 = 341 } -- original city (MilitaryZone.BOUNDS, inset)
M.COUNTS = { Supply = 40, Medical = 20, Weapon = 10 }
M.MIN_SPACING = 30

local folder, rng, rayParams, overlap

local function part(model, props)
	local p = Instance.new("Part")
	p.Anchored = true; p.CanTouch = false; p.CastShadow = true
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do p[k] = v end
	p.Parent = model
	return p
end

local function stencil(p, face, text, color)
	local sg = Instance.new("SurfaceGui")
	sg.Face = face; sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; sg.PixelsPerStud = 50; sg.LightInfluence = 1
	sg.Parent = p
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(0.9, 0.5); t.Position = UDim2.fromScale(0.05, 0.25); t.BackgroundTransparency = 1
	t.TextScaled = true; t.Text = text; t.TextColor3 = color; t.TextTransparency = 0.15
	t.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold); t.Parent = sg
end

local BUILDERS = {}

function BUILDERS.Supply(cf)
	local m = Instance.new("Model"); m.Name = "SupplyCrate"
	local body = part(m, { Name = "Body", Size = Vector3.new(3, 2.4, 3), CFrame = cf * CFrame.new(0, 1.2, 0),
		Color = Color3.fromRGB(112, 86, 56), Material = Enum.Material.WoodPlanks, CanCollide = true })
	for _, y in ipairs({ -0.9, 0.9 }) do
		part(m, { Name = "Band", Size = Vector3.new(3.06, 0.25, 3.06), CFrame = cf * CFrame.new(0, 1.2 + y, 0), Color = Color3.fromRGB(72, 54, 34), Material = Enum.Material.Wood, CanCollide = false })
	end
	stencil(body, Enum.NormalId.Front, "SUPPLIES", Color3.fromRGB(30, 24, 18))
	return m, body
end

function BUILDERS.Medical(cf)
	local m = Instance.new("Model"); m.Name = "MedCabinet"
	local body = part(m, { Name = "Body", Size = Vector3.new(2.6, 2, 1.6), CFrame = cf * CFrame.new(0, 1, 0),
		Color = Color3.fromRGB(222, 222, 216), Material = Enum.Material.SmoothPlastic, CanCollide = true })
	part(m, { Name = "CrossV", Size = Vector3.new(0.35, 1.1, 0.05), CFrame = cf * CFrame.new(0, 1.05, -0.82), Color = Color3.fromRGB(196, 30, 30), Material = Enum.Material.SmoothPlastic, CanCollide = false })
	part(m, { Name = "CrossH", Size = Vector3.new(1.1, 0.35, 0.05), CFrame = cf * CFrame.new(0, 1.05, -0.82), Color = Color3.fromRGB(196, 30, 30), Material = Enum.Material.SmoothPlastic, CanCollide = false })
	return m, body
end

function BUILDERS.Weapon(cf)
	local m = Instance.new("Model"); m.Name = "WeaponCase"
	local body = part(m, { Name = "Body", Size = Vector3.new(4.2, 1.2, 1.8), CFrame = cf * CFrame.new(0, 0.6, 0),
		Color = Color3.fromRGB(58, 70, 44), Material = Enum.Material.Metal, CanCollide = true })
	for _, x in ipairs({ -1.4, 1.4 }) do
		part(m, { Name = "Latch", Size = Vector3.new(0.3, 0.3, 0.1), CFrame = cf * CFrame.new(x, 0.85, -0.92), Color = Color3.fromRGB(180, 170, 120), Material = Enum.Material.Metal, CanCollide = false })
	end
	stencil(body, Enum.NormalId.Top, "MUNITIONS", Color3.fromRGB(214, 190, 70))
	return m, body
end

local function groundAt(x, z)
	local h = workspace:Raycast(Vector3.new(x, 150, z), Vector3.new(0, -300, 0), rayParams)
	if h and h.Position.Y > -6 and h.Position.Y < 6 and h.Normal.Y > 0.9 then return h.Position end
	return nil
end

local function clearAt(pos, size)
	local parts = workspace:GetPartBoundsInBox(CFrame.new(pos + Vector3.new(0, size.Y / 2 + 0.3, 0)), size, overlap)
	for _, p in ipairs(parts) do
		if not p:IsA("Terrain") and not (p.Size.Y <= 2 and p.Position.Y + p.Size.Y / 2 <= pos.Y + 0.6) then return false end
	end
	return true
end

function M.Build()
	local old = workspace:FindFirstChild("LootContainers")
	if old then old:Destroy() end
	folder = Instance.new("Folder")
	folder.Name = "LootContainers"
	folder.Parent = workspace
	rng = Random.new(M.SEED)
	local exclude = { folder, workspace.Lobby, workspace.Enemies, workspace.ZombieSpawns }
	if workspace:FindFirstChild("WardDressing") then table.insert(exclude, workspace.WardDressing) end
	rayParams = RaycastParams.new(); rayParams.RespectCanCollide = true
	rayParams.FilterType = Enum.RaycastFilterType.Exclude; rayParams.FilterDescendantsInstances = exclude
	overlap = OverlapParams.new(); overlap.RespectCanCollide = true
	overlap.FilterType = Enum.RaycastFilterType.Exclude; overlap.FilterDescendantsInstances = { folder, workspace.Enemies }

	local sp = workspace:FindFirstChild("SurvivalSpawn")
	local placed = {}
	local report = {}
	for _, kind in ipairs({ "Weapon", "Medical", "Supply" }) do
		local want, got = M.COUNTS[kind], 0
		local lr = workspace.Lobby:FindFirstChild("LobbyRegion")
		for _ = 1, 8000 do
			if got >= want then break end
			local x, z = rng:NextNumber(M.AREA.x0, M.AREA.x1), rng:NextNumber(M.AREA.z0, M.AREA.z1)
			local ok = true
			if lr then -- keep out of the Sanctuary (+ margin)
				local rel = lr.CFrame:PointToObjectSpace(Vector3.new(x, lr.Position.Y, z))
				if math.abs(rel.X) < lr.Size.X / 2 + 12 and math.abs(rel.Z) < lr.Size.Z / 2 + 12 then ok = false end
			end
			if ok and sp and (Vector2.new(x, z) - Vector2.new(sp.Position.X, sp.Position.Z)).Magnitude < 20 then ok = false end
			if ok then
				for _, q in ipairs(placed) do
					if (q - Vector2.new(x, z)).Magnitude < M.MIN_SPACING then ok = false break end
				end
			end
			local g = ok and groundAt(x, z)
			if g and clearAt(g, Vector3.new(5, 3, 5)) then
				local cf = CFrame.new(g) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
				local m, body = BUILDERS[kind](cf)
				m.PrimaryPart = body
				m:SetAttribute("LootTable", kind)
				m:SetAttribute("MapPos", body.Position) -- read by the FieldMenu map (works with streaming)
				m.Parent = folder
				table.insert(placed, Vector2.new(x, z))
				got += 1
			end
		end
		report[kind] = got
	end
	-- Reskin with real crate meshes (MapKit.Crate); Body stays as the
	-- invisible hitbox / prompt anchor that LootService uses.
	local kit = game.ServerStorage:FindFirstChild("MapKit")
	local crate = kit and kit:FindFirstChild("Crate")
	if crate then
		for _, m in ipairs(folder:GetChildren()) do M.Reskin(m, crate) end
		report.reskinned = #folder:GetChildren()
	end
	return report
end

local function topLabel(model, text, color)
	local best, area = nil, 0
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") and p.Size.X * p.Size.Z > area then best, area = p, p.Size.X * p.Size.Z end
	end
	if not best then return end
	local sg = Instance.new("SurfaceGui"); sg.Face = Enum.NormalId.Top; sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; sg.PixelsPerStud = 40
	sg.LightInfluence = 1; sg.Parent = best
	local t = Instance.new("TextLabel"); t.Size = UDim2.fromScale(0.9, 0.5); t.Position = UDim2.fromScale(0.05, 0.25); t.BackgroundTransparency = 1
	t.TextScaled = true; t.Text = text; t.TextColor3 = color; t.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold); t.Parent = sg
end

-- Replace a container's code-built look with real crate meshes.
function M.Reskin(m, crate)
	if not crate or m:GetAttribute("Reskinned") then return end
	local body = m.PrimaryPart
	if not body then return end
	local kind = m:GetAttribute("LootTable")
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then d.Transparency = 1; d.CastShadow = false
		elseif d:IsA("SurfaceGui") then d.Enabled = false
		elseif d:IsA("Decal") or d:IsA("Texture") then d.Transparency = 1 end
	end
	local vis = Instance.new("Model"); vis.Name = "Visual"; vis.Parent = m
	local base = CFrame.new(body.Position - Vector3.new(0, body.Size.Y / 2, 0)) * body.CFrame.Rotation
	local _, cs = crate:GetBoundingBox()
	local function add(cf)
		local c = crate:Clone()
		for _, p in ipairs(c:GetDescendants()) do
			if p:IsA("BasePart") then p.Anchored = true; p.CanCollide = true; p.CanQuery = false; p.CanTouch = false end
		end
		c:PivotTo(cf); c.Parent = vis
		return c
	end
	if kind == "Supply" then
		add(base * CFrame.new(-cs.X * 0.55, 0, 0))
		add(base * CFrame.new(cs.X * 0.55, 0, 0))
		topLabel(add(base * CFrame.new(0, cs.Y, 0) * CFrame.Angles(0, math.rad(90), 0)), "SUPPLIES", Color3.fromRGB(235, 225, 200))
	elseif kind == "Weapon" then
		topLabel(add(base), "WEAPONS", Color3.fromRGB(255, 196, 70))
	else
		topLabel(add(base), "+ MEDICAL", Color3.fromRGB(220, 40, 34))
	end
	m:SetAttribute("Reskinned", true)
end

return M
