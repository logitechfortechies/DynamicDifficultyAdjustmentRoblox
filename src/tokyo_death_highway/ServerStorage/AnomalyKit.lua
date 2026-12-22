-- AnomalyKit (edit-time tool, not used at runtime)
--
-- Dresses the R6 zombie rigs in the anomaly bodies made in Blender
-- (text "anom_body" in Assets\Props\Untitled.blend): Roblox-style block bodies
-- with a cylinder head and decal-like zombie face, Japanese outfits on top
-- (the earlier organic version is kept as text "anom_body_organic"). The rig is untouched
-- underneath: the six limb Parts, their Motor6Ds, Humanoid and Animate stay,
-- so every R6 animation, the ragdoll, headshots (part names), kicks, grabs
-- and Kegare harvesting keep working. The limbs just turn invisible and the
-- visual MeshParts are welded onto them (massless, no collision/query, so
-- bullets still hit the limb boxes).
--
-- Asset parts are named <Coll>_<Limb>_<Material>, positioned in R6 body space
-- (torso centre = origin, facing -Z). Each is welded to its limb at
-- (piece position - limb rest position).
--
--   local AK = require(game.ServerStorage.AnomalyKit)
--   AK.buildTemplates()       -- (re)make every Anom_* template
--   AK.dress(rig, "Salaryman")

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local AK = {}

AK.ASSETS = {
	Base = 110918530446542, Office = 105412528319209, Worker = 82271633361459, Police = 88476633366269,
	Nurse = 138517903036981, Clerk = 115387581775874, Elder = 132258492039060, Runner = 132980720088825,
	Brute = 101337703514573, Screamer = 100225671093985, Crawler = 103104748249845, Spitter = 136012161796793,
	Doctor = 92354357010079, Maid = 90785014544403, Soldier = 105091575870816,
}

local LIMBS = {
	Torso = { "Torso", Vector3.new(0, 0, 0) }, Head = { "Head", Vector3.new(0, 1.5, 0) },
	RArm = { "Right Arm", Vector3.new(1.5, 0, 0) }, LArm = { "Left Arm", Vector3.new(-1.5, 0, 0) },
	RLeg = { "Right Leg", Vector3.new(0.5, -2, 0) }, LLeg = { "Left Leg", Vector3.new(-0.5, -2, 0) },
}

local M = Enum.Material
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

-- shared looks; variants override per material group
AK.DEFAULT = {
	Skin = { rgb(150, 162, 140), M.SmoothPlastic }, Dark = { rgb(16, 11, 12), M.SmoothPlastic },
	Eye = { rgb(176, 168, 128), M.Neon }, Bone = { rgb(196, 186, 156), M.SmoothPlastic },
	Kegare = { rgb(13, 9, 15), M.SmoothPlastic, reflectance = 0.18 }, Growth = { rgb(30, 12, 40), M.Glass },
	Sac = { rgb(26, 12, 28), M.SmoothPlastic, reflectance = 0.2 }, Hair = { rgb(20, 18, 17), M.SmoothPlastic },
	Cloth1 = { rgb(190, 188, 178), M.Fabric }, Cloth2 = { rgb(36, 37, 43), M.Fabric }, Cloth3 = { rgb(220, 218, 208), M.Fabric },
	Accent = { rgb(90, 24, 30), M.Fabric }, Stripe = { rgb(205, 205, 196), M.SmoothPlastic, reflectance = 0.25 },
	Shoe = { rgb(18, 18, 20), M.SmoothPlastic }, Badge = { rgb(198, 162, 72), M.Metal },
	Helmet = { rgb(232, 230, 220), M.SmoothPlastic }, Cap = { rgb(30, 36, 62), M.Fabric },
	Lens = { rgb(170, 200, 220), M.Glass, transparency = 0.55 }, Mask = { rgb(28, 28, 30), M.SmoothPlastic },
}

-- body = full-body asset, outfit = clothing asset on the Base body.
-- type = EnemyConfig type, scale = rig scale
AK.VARIANTS = {
	Salaryman = { outfit = "Office", type = "Ganado", looks = {
		Cloth2 = { rgb(104, 106, 110), M.Fabric }, Cloth1 = { rgb(200, 198, 190), M.Fabric }, Accent = { rgb(86, 30, 44), M.Fabric } } },
	Worker = { outfit = "Worker", type = "Ganado", looks = {
		Cloth1 = { rgb(112, 114, 110), M.Fabric }, Cloth2 = { rgb(54, 60, 72), M.Fabric }, Accent = { rgb(226, 108, 26), M.Fabric },
		Shoe = { rgb(36, 38, 50), M.Fabric }, Skin = { rgb(150, 146, 134), M.SmoothPlastic } } },
	Police = { outfit = "Police", type = "Ganado", looks = {
		Cloth1 = { rgb(104, 124, 156), M.Fabric }, Cloth2 = { rgb(32, 38, 60), M.Fabric }, Cap = { rgb(34, 40, 64), M.Fabric } } },
	Doctor = { outfit = "Doctor", type = "Ganado", looks = {
		Cloth3 = { rgb(234, 234, 230), M.Fabric }, Cloth1 = { rgb(112, 132, 152), M.Fabric }, Cloth2 = { rgb(46, 46, 52), M.Fabric },
		Accent = { rgb(40, 42, 62), M.Fabric }, Dark = { rgb(20, 20, 22), M.SmoothPlastic } } },
	Maid = { outfit = "Maid", type = "Ganado", looks = {
		Cloth1 = { rgb(42, 46, 60), M.Fabric }, Cloth3 = { rgb(232, 230, 224), M.Fabric }, Hair = { rgb(38, 28, 22), M.SmoothPlastic } } },
	Soldier = { outfit = "Soldier", type = "Soldier", looks = {
		Cloth1 = { rgb(80, 86, 68), M.Fabric }, Cloth2 = { rgb(80, 86, 68), M.Fabric }, Accent = { rgb(34, 35, 36), M.Fabric },
		Shoe = { rgb(22, 22, 24), M.SmoothPlastic }, Helmet = { rgb(70, 76, 60), M.SmoothPlastic }, Badge = { rgb(150, 136, 90), M.Fabric },
		Lens = { rgb(220, 30, 30), M.Neon }, Mask = { rgb(28, 28, 30), M.SmoothPlastic } } },
	Nurse = { outfit = "Nurse", type = "Ganado", looks = {
		Cloth1 = { rgb(226, 184, 194), M.Fabric }, Accent = { rgb(236, 236, 234), M.Fabric }, Skin = { rgb(166, 164, 150), M.SmoothPlastic },
		Hair = { rgb(34, 24, 20), M.SmoothPlastic } } },
	Clerk = { outfit = "Clerk", type = "Ganado", looks = {
		Cloth1 = { rgb(222, 222, 218), M.Fabric }, Accent = { rgb(58, 108, 168), M.Fabric }, Stripe = { rgb(232, 232, 230), M.Fabric },
		Badge = { rgb(240, 240, 236), M.SmoothPlastic }, Cloth2 = { rgb(44, 44, 50), M.Fabric } } },
	Elder = { outfit = "Elder", type = "Ganado", looks = {
		Cloth1 = { rgb(50, 60, 92), M.Fabric }, Cloth3 = { rgb(222, 220, 212), M.Fabric }, Accent = { rgb(118, 58, 40), M.Fabric },
		Hair = { rgb(148, 146, 143), M.SmoothPlastic }, Skin = { rgb(160, 152, 136), M.SmoothPlastic } } },
	Runner = { outfit = "Runner", type = "GanadoSprint", looks = {
		Cloth1 = { rgb(40, 54, 112), M.Fabric }, Stripe = { rgb(230, 230, 228), M.Fabric }, Cloth2 = { rgb(30, 30, 34), M.Fabric },
		Accent = { rgb(214, 214, 210), M.SmoothPlastic } } },
	Brute = { body = "Brute", type = "Tank", scale = 1.15, looks = {
		Skin = { rgb(122, 112, 116), M.SmoothPlastic }, Cloth2 = { rgb(72, 62, 50), M.Fabric }, Cloth3 = { rgb(150, 130, 92), M.Fabric },
		Shoe = { rgb(32, 32, 38), M.Fabric } } },
	Screamer = { body = "Screamer", type = "Screamer", looks = {
		Skin = { rgb(184, 188, 190), M.SmoothPlastic }, Cloth1 = { rgb(176, 172, 162), M.Fabric }, Cloth3 = { rgb(236, 236, 232), M.Fabric },
		Hair = { rgb(196, 194, 188), M.SmoothPlastic }, Eye = { rgb(200, 205, 210), M.Neon } } },
	Crawler = { body = "Crawler", type = "Crawler", looks = {
		Skin = { rgb(172, 170, 156), M.SmoothPlastic }, Cloth1 = { rgb(150, 170, 164), M.Fabric }, Hair = { rgb(12, 12, 14), M.SmoothPlastic } } },
	Gaki = { body = "Spitter", type = "Spitter", looks = {
		Skin = { rgb(138, 118, 108), M.SmoothPlastic }, Cloth1 = { rgb(198, 188, 162), M.Fabric }, Hair = { rgb(24, 20, 18), M.SmoothPlastic } } },
}

local cache = {}
local function pieces(key)
	if not cache[key] then
		local m = InsertService:LoadAsset(AK.ASSETS[key])
		local list = {}
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("MeshPart") then
				local name = d.Name:gsub("%.%d+$", "")
				local _, limb, mat = name:match("^(%w+)_(%w+)_(%w+)$")
				if limb and LIMBS[limb] then
					d.PivotOffset = CFrame.new()
					table.insert(list, { part = d, limb = limb, mat = mat, pos = d.Position })
				end
			end
		end
		cache[key] = list
	end
	return cache[key]
end

local function strip(rig)
	for _, d in ipairs(rig:GetChildren()) do
		if d:IsA("Accessory") or d:IsA("Shirt") or d:IsA("Pants") or d:IsA("ShirtGraphic") or d:IsA("Tool") or d:IsA("BodyColors") then
			d:Destroy()
		elseif d:IsA("Folder") and d.Name == "AnomalyVisual" then
			d:Destroy()
		end
	end
	for _, info in pairs(LIMBS) do
		local limb = rig:FindFirstChild(info[1])
		if limb then
			limb.Transparency = 1
			for _, d in ipairs(limb:GetChildren()) do
				if d:IsA("Decal") or d:IsA("SpecialMesh") or d:IsA("CharacterMesh") then d:Destroy() end
			end
		end
	end
end

-- rig must be an unscaled (1x) R6 rig; scale afterwards with rig:ScaleTo
function AK.dress(rig, variantName)
	local v = AK.VARIANTS[variantName]
	assert(v, "no anomaly variant " .. tostring(variantName))
	strip(rig)
	local folder = Instance.new("Folder")
	folder.Name = "AnomalyVisual"
	local sets = v.body and { v.body } or { "Base", v.outfit }
	local n = 0
	for _, key in ipairs(sets) do
		for _, e in ipairs(pieces(key)) do
			local limb = rig:FindFirstChild(LIMBS[e.limb][1])
			if limb then
				local p = e.part:Clone()
				p.Name = e.limb .. "_" .. e.mat
				local look = v.looks[e.mat] or AK.DEFAULT[e.mat] or AK.DEFAULT.Skin
				p.Color = look[1]
				p.Material = look[2]
				p.Reflectance = look.reflectance or 0
				p.Transparency = look.transparency or 0
				p.Anchored = false
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
				p.Massless = true
				p.CastShadow = true
				p.CFrame = limb.CFrame * CFrame.new(e.pos - LIMBS[e.limb][2])
				local w = Instance.new("WeldConstraint")
				w.Part0 = limb
				w.Part1 = p
				w.Parent = p
				p.Parent = folder
				n += 1
			end
		end
	end
	folder.Parent = rig
	rig:SetAttribute("Anomaly", variantName)
	return n
end

-- Every variant as ReplicatedStorage.ZombieWaveSystemV1.Zombies.Anom_<Variant>,
-- built on a clean copy of NormalZombie1 (the old templates are moved to
-- ServerStorage.ZombieBackup the first time).
function AK.buildTemplates(only)
	local zf = ReplicatedStorage.ZombieWaveSystemV1.Zombies
	local backup = ServerStorage:FindFirstChild("ZombieBackup")
	if not backup then
		backup = Instance.new("Folder")
		backup.Name = "ZombieBackup"
		backup.Parent = ServerStorage
		for _, m in ipairs(zf:GetChildren()) do m:Clone().Parent = backup end
	end
	local base = backup:FindFirstChild("NormalZombie1")
	assert(base, "no NormalZombie1 in ZombieBackup")
	local out = {}
	for name, v in pairs(AK.VARIANTS) do
		if not only or only == name then
			local rig = base:Clone()
			rig.Name = "Anom_" .. name
			rig:PivotTo(CFrame.new(0, 50, 0))
			local n = AK.dress(rig, name)
			local tv = rig:FindFirstChild("Type") or Instance.new("StringValue")
			tv.Name = "Type"
			tv.Value = v.type
			tv.Parent = rig
			if v.scale and v.scale ~= 1 then rig:ScaleTo(v.scale) end
			local old = zf:FindFirstChild(rig.Name)
			if old then old:Destroy() end
			rig.Parent = zf
			table.insert(out, string.format("%s: %d pieces, type %s", rig.Name, n, v.type))
		end
	end
	table.sort(out)
	return out
end

return AK
