--!nocheck
-- SanctuaryKit (synced from Sanctuary lobby place; builds owned PBR templates in ServerStorage.SanctuaryTemplates)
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
	local rest = partName:sub(#assetName + 2)
	rest = rest:gsub("_%d+$", "")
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
			pcall(function()
				if mat == "foliage" or mat == "conifer" or mat == "paper" then return end
				if SMALL[name] or mat == "roof_tile" then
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
	local existing = templates():FindFirstChild(name)
	if existing then return existing end
	local M = manifest()
	local spec = M.assets[name]
	assert(spec, "no manifest entry " .. tostring(name))
	local root = InsertService:LoadAsset(spec.model)
	local model = Instance.new("Model")
	model.Name = name
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("MeshPart") then d.Parent = model end
	end
	root:Destroy()
	assert(#model:GetChildren() > 0, name .. ": no MeshParts")
	model.Parent = templates()
	local marker = model:FindFirstChild(name .. "_marker")
	if marker then marker.Parent = nil end
	local want = v3(spec.size)
	local _, have = model:GetBoundingBox()
	local k = want.Y / math.max(have.Y, 1e-3)
	local P = model:GetPivot().Position
	model:ScaleTo(model:GetScale() * k)
	if marker then
		marker.Size *= k
		marker.Position = P + (marker.Position - P) * k
	end
	local cf = model:GetBoundingBox()
	if marker and spec.marker then
		local ve = v3(spec.marker) - v3(spec.center)
		local va = marker.Position - cf.Position
		local yaw = math.atan2(-va.Z, va.X) - math.atan2(-ve.Z, ve.X)
		local fix = CFrame.new(cf.Position) * CFrame.Angles(0, -yaw, 0) * CFrame.new(-cf.Position)
		model:PivotTo(fix * model:GetPivot())
		cf = model:GetBoundingBox()
		marker:Destroy()
	end
	model.WorldPivot = CFrame.new(cf.Position - v3(spec.center))
	model:PivotTo(CFrame.new())
	dress(name, spec, M, model)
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
	model:SetAttribute("SanctuaryAsset", name)
	return model
end

function K.place(name, cf, parent, scaleMul)
	local t = templates():FindFirstChild(name) or K.build(name)
	local m = t:Clone()
	if scaleMul and math.abs(scaleMul - 1) > 0.01 then
		m:ScaleTo(m:GetScale() * scaleMul)
	end
	m:PivotTo(cf)
	m.Parent = parent or workspace
	return m
end

return K