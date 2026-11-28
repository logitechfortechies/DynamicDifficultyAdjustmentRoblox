-- PropKit (Studio tool, not used at runtime)
--
-- Turns the props modelled in Blender into game objects. Each prop is
-- exported as FBX to Documents\TheLastNoobian\Assets\Props and uploaded as a
-- Model asset (1 Blender unit = 1 stud; Blender's Z is up here, and Blender's
-- -Y, the front of a prop, comes in as -Z: a prop faces its LookVector). This loads the asset, gives every part its Roblox material and colour
-- by name (LOOKS, longest matching prefix), welds it into one model and files it:
--   items  -> ServerStorage.ItemTemplates.<id>            (the world pickup)
--             ReplicatedStorage.HorrorGame.InspectModels.<id> (3D inspect copy)
--   altar  -> Workspace.Lobby.ShrineAltar                 (the Sanctuary shrine)
-- The places don't share instances, so run it in each place that needs them:
--   require(game.ServerStorage.PropKit).BuildItems()
--   require(game.ServerStorage.PropKit).BuildAltar(cframe)   -- lobby only
-- Re-running replaces what it built before.

local InsertService     = game:GetService("InsertService")
local ServerStorage     = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PropKit = {}

local M = Enum.Material
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

PropKit.LOOKS = {
	-- vials, jars and tins
	Glass   = { Material = M.Glass, Color = rgb(196, 206, 204), Transparency = 0.55 },
	Ichor   = { Material = M.SmoothPlastic, Color = rgb(16, 8, 12), Reflectance = 0.25 },
	Cap     = { Material = M.Metal, Color = rgb(58, 60, 64) },
	Label   = { Material = M.SmoothPlastic, Color = rgb(184, 172, 146) },
	Seal    = { Material = M.SmoothPlastic, Color = rgb(150, 30, 26) },
	WaxSeal = { Material = M.SmoothPlastic, Color = rgb(128, 20, 18), Reflectance = 0.1 },
	Cork    = { Material = M.Wood, Color = rgb(150, 112, 74) },
	Growth  = { Material = M.SmoothPlastic, Color = rgb(92, 20, 26), Reflectance = 0.15 },
	Tag     = { Material = M.SmoothPlastic, Color = rgb(184, 170, 140) },
	String  = { Material = M.Fabric, Color = rgb(120, 30, 26) },
	Tin     = { Material = M.Metal, Color = rgb(122, 112, 94) },
	Lid     = { Material = M.Metal, Color = rgb(96, 86, 70) },
	Paper   = { Material = M.SmoothPlastic, Color = rgb(200, 188, 160) },
	-- shrine altar
	Stone   = { Material = M.Slate, Color = rgb(92, 90, 86) },
	Bronze  = { Material = M.Metal, Color = rgb(92, 70, 44) },
	Ash     = { Material = M.Sand, Color = rgb(150, 146, 138) },
	Wax     = { Material = M.SmoothPlastic, Color = rgb(234, 228, 212) },
	Flame   = { Material = M.Neon, Color = rgb(255, 168, 80) },
	Wood    = { Material = M.Wood, Color = rgb(160, 122, 80) },
	RedInk  = { Material = M.SmoothPlastic, Color = rgb(150, 30, 26) },
	Rope    = { Material = M.Fabric, Color = rgb(204, 186, 140) },
}

-- id -> asset, how big it is in the world, how many a pickup holds, glint colour
PropKit.ITEMS = {
	Kegare          = { asset = 77995405040365,  scale = 1.5, quantity = 10, primary = "Glass", light = rgb(150, 40, 40) },
	TaintedSpecimen = { asset = 90539435872340,  scale = 1.5, quantity = 1,  primary = "Glass", light = rgb(200, 52, 40) },
	KegareSalve     = { asset = 115106543782889, scale = 1.6, quantity = 1,  primary = "Tin",   light = rgb(214, 176, 120) },
}
PropKit.ALTAR_ASSET = 131867670659775

local function lookFor(name)
	local best, len = nil, -1
	for prefix, look in pairs(PropKit.LOOKS) do
		if #prefix > len and name:sub(1, #prefix) == prefix then best, len = look, #prefix end
	end
	return best
end

-- the uploaded asset's parts, loose in a new model (pivot = the Blender origin)
local function load(assetId, name)
	local root = InsertService:LoadAsset(assetId)
	local m = Instance.new("Model")
	m.Name = name
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Name = d.Name:gsub("%.%d+$", "") -- Blender's ".001" suffixes
			d.Parent = m
		end
	end
	root:Destroy()
	m.WorldPivot = CFrame.new()
	for _, p in ipairs(m:GetChildren()) do
		local look = lookFor(p.Name)
		if look then
			for k, v in pairs(look) do p[k] = v end
		end
		p.PivotOffset = CFrame.new() -- the importer leaves Blender's Z-up turn in it
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.Massless = true
		if p:IsA("MeshPart") and p.Material == M.Glass then pcall(function() p.DoubleSided = true end) end
	end
	return m
end

local function weld(m, primary)
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") and p ~= primary then
			local w = Instance.new("WeldConstraint")
			w.Part0 = primary
			w.Part1 = p
			w.Parent = p
		end
	end
end

local function replace(parent, inst)
	local old = parent:FindFirstChild(inst.Name)
	if old then old:Destroy() end
	inst.Parent = parent
end

function PropKit.BuildItem(id)
	local spec = PropKit.ITEMS[id]
	assert(spec, "unknown prop item " .. tostring(id))
	local m = load(spec.asset, id)
	local primary = m:FindFirstChild(spec.primary) or m:FindFirstChildWhichIsA("BasePart")
	m.PrimaryPart = primary
	m:ScaleTo(spec.scale)
	primary.CanCollide = true
	primary.Massless = false
	weld(m, primary)
	local glint = Instance.new("PointLight")
	glint.Color = spec.light
	glint.Range = 5
	glint.Brightness = 0.7
	glint.Shadows = false
	glint.Parent = primary
	local q = Instance.new("IntValue")
	q.Name = "Quantity"
	q.Value = spec.quantity
	q.Parent = m
	m:SetAttribute("Prop", spec.asset)
	replace(ServerStorage:WaitForChild("ItemTemplates"), m)
	local inspect = m:Clone()
	replace(ReplicatedStorage.HorrorGame:WaitForChild("InspectModels"), inspect)
	local _, size = m:GetBoundingBox()
	return ("%s: %d parts, %.2f x %.2f x %.2f studs"):format(id, #m:GetChildren() - 1, size.X, size.Y, size.Z)
end

function PropKit.BuildItems()
	local out = {}
	for id in pairs(PropKit.ITEMS) do table.insert(out, PropKit.BuildItem(id)) end
	table.sort(out)
	return table.concat(out, "\n")
end

-- The Sanctuary's shrine of purification. Its front (rope and paper streamers)
-- faces cf's LookVector; cf is where the middle of its base goes. The prompt
-- (WardSecretsService) sits on PromptAnchor, above the incense burner.
function PropKit.BuildAltar(cf)
	local lobby = workspace:FindFirstChild("Lobby")
	assert(lobby, "Workspace.Lobby is missing")
	local m = load(PropKit.ALTAR_ASSET, "ShrineAltar")
	for _, p in ipairs(m:GetChildren()) do
		p.Massless = false
		p.CanCollide = p.Name == "Stone"
		p.CastShadow = p.Name ~= "Flame"
	end
	local anchor = Instance.new("Part")
	anchor.Name = "PromptAnchor"
	anchor.Size = Vector3.new(0.4, 0.4, 0.4)
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CFrame = CFrame.new(0, 4.3, -1.2)
	anchor.PivotOffset = anchor.CFrame:Inverse() -- the model's pivot stays on the ground, at the middle
	anchor.Parent = m
	m.PrimaryPart = anchor
	-- candle flames (one mesh, two flames) and the incense smoke
	local flame = m:FindFirstChild("Flame")
	local ash = m:FindFirstChild("Ash")
	for _, x in ipairs({ -2.0, 2.0 }) do
		local a = Instance.new("Attachment")
		a.Name = "CandleLight"
		a.WorldPosition = Vector3.new(x, 4.85, -0.7)
		a.Parent = flame
		local l = Instance.new("PointLight")
		l.Color = rgb(255, 170, 90)
		l.Range = 11
		l.Brightness = 1.1
		l.Shadows = true
		l.Parent = a
	end
	local sa = Instance.new("Attachment")
	sa.Name = "Incense"
	sa.WorldPosition = Vector3.new(0, 4.0, -0.6)
	sa.Parent = ash
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "Smoke"
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(rgb(200, 196, 190))
	smoke.LightInfluence = 1
	smoke.Rate = 5
	smoke.Lifetime = NumberRange.new(4, 6)
	smoke.Speed = NumberRange.new(0.8, 1.4)
	smoke.SpreadAngle = Vector2.new(6, 6)
	smoke.EmissionDirection = Enum.NormalId.Top
	smoke.Acceleration = Vector3.new(0.15, 0.25, 0)
	smoke.RotSpeed = NumberRange.new(-15, 15)
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1.6) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.3, 0.75), NumberSequenceKeypoint.new(1, 1) })
	smoke.Parent = sa
	m:PivotTo(cf)
	m:SetAttribute("Prop", PropKit.ALTAR_ASSET)
	replace(lobby, m)
	return ("ShrineAltar at %s"):format(tostring(cf.Position))
end

return PropKit
