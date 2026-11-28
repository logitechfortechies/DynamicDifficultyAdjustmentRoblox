--!nocheck
-- SanctuaryKit (ModuleScript, ServerStorage): turns the uploaded high-poly sanctuary FBX models into
-- ready-to-place templates in ServerStorage.SanctuaryTemplates. Run from the command bar / MCP (Edit):
--   local K = require(game.ServerStorage.SanctuaryKit:Clone())
--   K.buildAll()            -- loads every asset in SanctuaryManifest, dresses it, caches the template
--   K.build("Main_Hall")    -- one asset
--   K.place("Lantern_Kasuga", CFrame.new(x, y, z))  -- clone a template into the world
--
-- Each FBX holds one MeshPart per material (named <Asset>_<material>[_n]) or a single baked part
-- (<Asset>_baked, Makarov method: one unique texture set with baked AO and edge wear).
-- Tiling materials share one texture set per material (SanctuaryManifest.materials), so the whole
-- sanctuary uses ~12 texture sets. Paper becomes warm Neon (lit shoji), foliage gets alpha cut-out.
local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")

local K = {}

local function manifest()
	return require(ServerStorage:WaitForChild("SanctuaryManifest"):Clone())
end

local function templates()
	local f = ServerStorage:FindFirstChild("SanctuaryTemplates")
	if not f then
		f = Instance.new("Folder")
		f.Name = "SanctuaryTemplates"
		f.Parent = ServerStorage
	end
	return f
end

-- An uploaded image may be a Decal asset (Open Cloud "Decal"): resolve it to its image content id.
local texCache = {}
local function tex(id)
	if not id or id == 0 then return nil end
	if texCache[id] then return texCache[id] end
	local content = "rbxassetid://" .. tostring(id)
	local ok, res = pcall(function() return InsertService:LoadAsset(id) end)
	if ok and res then
		local d = res:FindFirstChildWhichIsA("Decal", true)
		if d and d.Texture ~= "" then content = d.Texture end
		res:Destroy()
	end
	texCache[id] = content
	return content
end

local function surface(part, maps, alpha)
	local old = part:FindFirstChildOfClass("SurfaceAppearance")
	if old then old:Destroy() end
	local sa = Instance.new("SurfaceAppearance")
	sa.Name = "Look"
	sa.ColorMap = tex(maps.color) or ""
	sa.NormalMap = tex(maps.normal) or ""
	sa.RoughnessMap = tex(maps.rough) or ""
	sa.MetalnessMap = tex(maps.metal) or ""
	if alpha then sa.AlphaMode = Enum.AlphaMode.Transparency end
	sa.Parent = part
end

local function partMaterial(assetName, partName)
	local rest = partName:sub(#assetName + 2)          -- strip "<Asset>_"
	rest = rest:gsub("_%d+$", "")                       -- chunk suffix
	return rest
end

local SMALL = { Lantern_Kasuga = true, Lantern_Yukimi = true, Lantern_Oki = true, Stone_Urn = true, Komainu_A = true,
	Komainu_Un = true, Dragon_Pillar = true }

local function dress(name, spec, M, model)
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("MeshPart") then
			p.Anchored = true
			p.CanTouch = false
			local mat = partMaterial(name, p.Name)
			if mat == "baked" and spec.baked then
				surface(p, spec.baked)
			elseif mat == "paper" then
				-- lit shoji / lantern windows: warm Neon so the paper glows through the fog
				p.Material = Enum.Material.Neon
				p.Color = Color3.fromRGB(196, 140, 86)
				p.CastShadow = false
				p.CanCollide = false
			elseif mat == "foliage" or mat == "conifer" then
				surface(p, M.materials[mat], true)
				p.CanCollide = false
				p.CanQuery = false
				p.CastShadow = false
			elseif M.materials[mat] then
				surface(p, M.materials[mat])
			end
			-- collision: walkable buildings need precise hulls; props a simple hull
			pcall(function()
				if mat == "foliage" or mat == "conifer" or mat == "paper" then return end
				if SMALL[name] then
					p.CollisionFidelity = Enum.CollisionFidelity.Hull
				elseif mat == "roof_tile" then
					p.CollisionFidelity = Enum.CollisionFidelity.Hull
				else
					p.CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition
				end
			end)
		end
	end
end

local function v3(t) return Vector3.new(t[1], t[2], t[3]) end

function K.build(name)
	local M = manifest()
	local spec = M.assets[name]
	assert(spec, "no manifest entry " .. tostring(name))
	assert(spec.model and spec.model ~= 0, name .. " has no uploaded model id yet (run the uploader)")
	local root = InsertService:LoadAsset(spec.model)
	local model = Instance.new("Model")
	model.Name = name
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("MeshPart") then d.Parent = model end
	end
	root:Destroy()
	assert(#model:GetChildren() > 0, name .. ": the asset had no MeshParts")
	model.Parent = templates()
	-- the orientation marker (exported outside the front-right corner) is set aside while measuring
	local marker = model:FindFirstChild(name .. "_marker")
	if marker then marker.Parent = nil end
	-- scale to the authored size (FBX unit conversion varies); height is the same whatever the yaw
	local want = v3(spec.size)
	local _, have = model:GetBoundingBox()
	local k = want.Y / math.max(have.Y, 1e-3)
	local P = model:GetPivot().Position                   -- ScaleTo scales about the model pivot
	model:ScaleTo(model:GetScale() * k)
	if marker then
		marker.Size *= k
		marker.Position = P + (marker.Position - P) * k
	end
	local cf = model:GetBoundingBox()
	-- undo any import turn: rotate so the marker sits where it was authored relative to the centre
	if marker and spec.marker then
		local ve = v3(spec.marker) - v3(spec.center)
		local va = marker.Position - cf.Position
		local yaw = math.atan2(-va.Z, va.X) - math.atan2(-ve.Z, ve.X)   -- turn that took expected -> actual
		local fix = CFrame.new(cf.Position) * CFrame.Angles(0, -yaw, 0) * CFrame.new(-cf.Position)
		model:PivotTo(fix * model:GetPivot())
		model:SetAttribute("ImportYawFixedDeg", math.floor(math.deg(yaw) + 0.5))
		cf = model:GetBoundingBox()
		marker:Destroy()
	end
	-- pivot = the authored origin (ground centre), facing -Z
	model.WorldPivot = CFrame.new(cf.Position - v3(spec.center))
	model:PivotTo(CFrame.new())
	dress(name, spec, M, model)
	-- interior / lantern lights
	local anchor = model:FindFirstChildWhichIsA("MeshPart")
	for i, L in ipairs(spec.lights or {}) do
		local a = Instance.new("Attachment")
		a.Name = "Light" .. i
		a.Parent = anchor
		a.WorldPosition = v3(L.pos_studs_roblox)
		local pl = Instance.new("PointLight")
		pl.Range = L.range or 16
		pl.Brightness = L.brightness or 1.2
		pl.Color = Color3.fromRGB(table.unpack(L.color or { 255, 190, 120 }))
		pl.Shadows = (L.range or 16) > 18
		pl.Parent = a
	end
	-- fountain / urn water
	for i, w in ipairs(spec.water or {}) do
		local disc = Instance.new("Part")
		disc.Name = "Water" .. i
		disc.Shape = Enum.PartType.Cylinder
		disc.Size = Vector3.new(0.15, w.radius * 2, w.radius * 2)
		disc.CFrame = CFrame.new(0, w.y, 0) * CFrame.Angles(0, 0, math.rad(90))
		disc.Material = Enum.Material.Glass
		disc.Color = Color3.fromRGB(82, 96, 86)
		disc.Transparency = 0.25
		disc.Anchored = true
		disc.CanCollide = false
		disc.Parent = model
	end
	if spec.water_y then
		local disc = Instance.new("Part")
		disc.Name = "Water"
		disc.Shape = Enum.PartType.Cylinder
		disc.Size = Vector3.new(0.15, 3.5, 3.5)
		disc.CFrame = CFrame.new(0, spec.water_y, 0) * CFrame.Angles(0, 0, math.rad(90))
		disc.Material = Enum.Material.Glass
		disc.Color = Color3.fromRGB(70, 84, 76)
		disc.Transparency = 0.2
		disc.Anchored = true
		disc.CanCollide = false
		disc.Parent = model
	end
	model:SetAttribute("SanctuaryAsset", name)
	model:SetAttribute("Tris", spec.tris)
	return model
end

function K.buildAll()
	local M = manifest()
	local out = {}
	for name in pairs(M.assets) do
		local ok, err = pcall(K.build, name)
		table.insert(out, name .. ": " .. (ok and "ok" or ("ERROR " .. tostring(err))))
		task.wait()
	end
	table.sort(out)
	return table.concat(out, "\n")
end

function K.place(name, cf, parent)
	local t = templates():FindFirstChild(name) or K.build(name)
	local m = t:Clone()
	m:PivotTo(cf)
	m.Parent = parent or workspace
	return m
end

return K
