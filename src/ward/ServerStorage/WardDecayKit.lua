-- WardDecayKit (edit-time tool, Dec 18 2026)
--
-- The decay and texture pass for the Shimokawa Ward. The Dec 16 audit found 12,436 ward MeshParts on plain
-- Roblox materials (13 SurfaceAppearances), 1,180+ Neon parts and no decay: "a tidy town at night".
--
-- * Textures: ten seamless weathered PBR sets made in Blender (Tools\ward_kit\ward_tex.py, ids also in
--   Assets\Props\Ward\tex\ward_tex_ids.json). The ward kit meshes carry box-projected UVs at 8 studs per tile,
--   so the sets go on as MaterialVariants (MaterialService.TLN_Ward*), assigned per part by its material group.
--   Colour maps are near-neutral: each part's Color still tints them, so every building keeps its own hue.
-- * Neon: most lit windows go dark, half the street lamps are dead, some lanterns are out, the black sign edges
--   stop being Neon. The choice is a hash of the part's full name, so it is stable between runs.
-- * Every change stores the old value in attributes (WDK_*), so revert() restores the ward exactly.
--
--   local K = require(game.ServerStorage.WardDecayKit)
--   K.ensureVariants()                    -- creates / updates MaterialService.TLN_Ward*
--   K.apply(workspace.WardDistricts)      -- textures, returns counts per group
--   K.neon(workspace.WardDistricts)       -- dims the Neon, returns counts
--   K.revert(workspace.WardDistricts)     -- undoes both
local MaterialService = game:GetService("MaterialService")
local E = Enum.Material
local K = {}

K.SETS = {
	Plaster = { color = 101768973451232, normal = 81053876205344, rough = 85082640330785 },
	Concrete = { color = 140339649556272, normal = 89754250389565, rough = 93471249138443 },
	Tile = { color = 138930777508110, normal = 71176861921273, rough = 120052156209000 },
	Brick = { color = 132805172936215, normal = 129875734058161, rough = 82077108058173 },
	Block = { color = 132429297483132, normal = 90529173969490, rough = 84089091718798 },
	Siding = { color = 76983192045769, normal = 121503173946842, rough = 127231434373780, metal = 81416958576100 },
	Roof = { color = 78902197966950, normal = 89593929399693, rough = 102318253086174, metal = 90540613863481 },
	Planks = { color = 81059013212011, normal = 102453037118441, rough = 119971222660835 },
	Metal = { color = 116337131753699, normal = 75528726909730, rough = 80772224693252, metal = 84287594160428 },
	Shutter = { color = 80604348117157, normal = 95404074476749, rough = 86439616097639, metal = 112593876930940 },
}

-- variant -> { base material, texture set }
K.VARIANTS = {
	TLN_WardPlaster = { E.Plaster, "Plaster" },
	TLN_WardConcrete = { E.Concrete, "Concrete" },
	TLN_WardBlock = { E.Pavement, "Block" },
	TLN_WardTile = { E.CeramicTiles, "Tile" },
	TLN_WardBrick = { E.Brick, "Brick" },
	TLN_WardSiding = { E.CorrodedMetal, "Siding" },
	TLN_WardRoof = { E.Slate, "Roof" },
	TLN_WardPlanks = { E.WoodPlanks, "Planks" },
	TLN_WardWood = { E.Wood, "Planks" },
	TLN_WardMetal = { E.Metal, "Metal" },
	TLN_WardShutter = { E.DiamondPlate, "Shutter" },
}

-- ward kit material group (part name without trailing digits) -> variant
K.GROUPS = {
	Plaster = "TLN_WardPlaster", Concrete = "TLN_WardConcrete", Trim = "TLN_WardConcrete", Stone = "TLN_WardConcrete",
	Block = "TLN_WardBlock", Tile = "TLN_WardTile", Brick = "TLN_WardBrick", Siding = "TLN_WardSiding", Roof = "TLN_WardRoof",
	Boards = "TLN_WardPlanks", WoodPale = "TLN_WardPlanks", Wood = "TLN_WardWood", WoodCrate = "TLN_WardWood",
	Rail = "TLN_WardMetal", Pipe = "TLN_WardMetal", Tank = "TLN_WardMetal", Frame = "TLN_WardMetal", Door = "TLN_WardMetal",
	SignBox = "TLN_WardMetal", Metal = "TLN_WardMetal", Steel = "TLN_WardMetal", AC = "TLN_WardMetal", ACDark = "TLN_WardMetal",
	Chassis = "TLN_WardMetal", Shutter = "TLN_WardShutter",
}

-- Neon groups: share switched off, what an "off" part becomes, optional colour for the ones left on
K.NEON = {
	Lit = { off = 0.65, mat = E.Glass, color = Color3.fromRGB(22, 24, 28), keep = Color3.fromRGB(170, 112, 64) },
	Lamp = { off = 0.5, mat = E.Glass, color = Color3.fromRGB(46, 46, 44) },
	Lantern = { off = 0.4, mat = E.Fabric, color = Color3.fromRGB(96, 26, 20) },
	SignEdge = { off = 1.0, mat = E.Metal },
}

local function group(p) return (p.Name:gsub("%d+$", "")) end
local function h01(s)
	local h = 5381
	for i = 1, #s do h = (h * 33 + string.byte(s, i)) % 4294967296 end
	return (h % 10007) / 10007
end

function K.ensureVariants()
	local made = {}
	for name, v in pairs(K.VARIANTS) do
		local set = K.SETS[v[2]]
		local mv = MaterialService:FindFirstChild(name)
		if not (mv and mv:IsA("MaterialVariant")) then
			mv = Instance.new("MaterialVariant")
			mv.Name = name
			mv.Parent = MaterialService
		end
		mv.BaseMaterial = v[1]
		mv.ColorMap = "rbxassetid://" .. set.color
		mv.NormalMap = "rbxassetid://" .. set.normal
		mv.RoughnessMap = "rbxassetid://" .. set.rough
		mv.MetalnessMap = set.metal and ("rbxassetid://" .. set.metal) or ""
		mv.StudsPerTile = 8
		table.insert(made, name)
	end
	table.sort(made)
	return made
end

function K.apply(root)
	local counts, n = {}, 0
	for _, p in ipairs(root:GetDescendants()) do
		if p:IsA("MeshPart") then
			local vname = K.GROUPS[group(p)]
			if vname and p.MaterialVariant ~= vname then
				if p:GetAttribute("WDK_Mat") == nil then
					p:SetAttribute("WDK_Mat", p.Material.Name)
					p:SetAttribute("WDK_MV", p.MaterialVariant)
				end
				p.Material = K.VARIANTS[vname][1]
				p.MaterialVariant = vname
				counts[vname] = (counts[vname] or 0) + 1
			end
			n += 1
			if n % 1500 == 0 then task.wait() end
		end
	end
	return counts
end

function K.neon(root)
	local counts, n = {}, 0
	for _, p in ipairs(root:GetDescendants()) do
		if p:IsA("BasePart") and p.Material == E.Neon then
			local g = group(p)
			local rule = K.NEON[g]
			if rule then
				if p:GetAttribute("WDK_NMat") == nil then
					p:SetAttribute("WDK_NMat", p.Material.Name)
					p:SetAttribute("WDK_NCol", p.Color)
				end
				if h01(p:GetFullName()) < rule.off then
					p.Material = rule.mat
					if rule.color then p.Color = rule.color end
					counts[g .. "_off"] = (counts[g .. "_off"] or 0) + 1
				elseif rule.keep then
					p.Color = rule.keep
					counts[g .. "_dim"] = (counts[g .. "_dim"] or 0) + 1
				end
			end
			n += 1
			if n % 1500 == 0 then task.wait() end
		end
	end
	return counts
end

-- Sign faces (shop signs with SurfaceGui text) dimmed and desaturated a little, so they read as old
-- paint next to the weathered walls. Stores the old colour in WDK_SCol.
K.AGE = { SignFace = { mul = 0.78, desat = 0.25 }, VertSign = { mul = 0.78, desat = 0.25 } }
function K.age(root)
	local n = 0
	for _, p in ipairs(root:GetDescendants()) do
		if p:IsA("BasePart") then
			local rule = K.AGE[group(p)]
			if rule and p:GetAttribute("WDK_SCol") == nil then
				p:SetAttribute("WDK_SCol", p.Color)
				local c = p.Color
				local g = (c.R + c.G + c.B) / 3
				local function f(x) return (x + (g - x) * rule.desat) * rule.mul end
				p.Color = Color3.new(f(c.R), f(c.G), f(c.B))
				n += 1
			end
		end
	end
	return n
end

function K.revert(root)
	local n = 0
	for _, p in ipairs(root:GetDescendants()) do
		if p:IsA("BasePart") then
			local m = p:GetAttribute("WDK_Mat")
			if m then
				p.Material = E[m]; p.MaterialVariant = p:GetAttribute("WDK_MV") or ""
				p:SetAttribute("WDK_Mat", nil); p:SetAttribute("WDK_MV", nil); n += 1
			end
			local sc = p:GetAttribute("WDK_SCol")
			if sc then p.Color = sc; p:SetAttribute("WDK_SCol", nil); n += 1 end
			local nm = p:GetAttribute("WDK_NMat")
			if nm then
				p.Material = E[nm]; p.Color = p:GetAttribute("WDK_NCol") or p.Color
				p:SetAttribute("WDK_NMat", nil); p:SetAttribute("WDK_NCol", nil); n += 1
			end
		end
	end
	return n
end

return K
