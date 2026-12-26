-- GunKit (edit-time tool, not used at runtime)
--
-- Turns the gun models made in Blender (tln_tools / gun_* texts in
-- Assets\Props\Untitled.blend) into weapon models WeaponController can mount:
--   * one MeshPart per material group, named by group (Slide, Mag, Bolt, Pump...)
--     so they can be animated later
--   * "Handle" = the grip (origin of the Blender model), "End" = the muzzle
--   * everything welded to Handle, unanchored, massless, no collisions
--   * scaled so the gun is `length` studs long
-- Results go to ReplicatedStorage.HorrorGame.WeaponModel as TLN_<key>. The
-- old store models are left untouched next to them.
--
-- Imported axes: Blender (x, y, z) -> Roblox (-x, z, y). In the model the
-- barrel points along Handle -Z and the top of the gun is Handle +Y, same as
-- the old Marakov. Grips tuned on GripRig with the real hold poses:
--   pistols   gripPos (0, -0.94, 0.15)  gripRot (-90, 0, 0)
--   long guns gripPos (0, -1.0, 0.1)    gripRot (-81, -4, 0)  (levels them in Rifle Aim)
--
--   require(game.ServerStorage.GunKit).build("M4")   -- one
--   require(game.ServerStorage.GunKit).buildAll()

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GunKit = {}

local M = Enum.Material
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

-- shared looks (per gun overrides below)
local DARK   = { rgb(14, 14, 16), M.SmoothPlastic }
local RUBBER = { rgb(24, 24, 26), M.SmoothPlastic }

GunKit.GUNS = {
	-- v2 remodels (Blender text gun_v2): M1934-style Marakov, tactical M4 / pump,
	-- railed stainless Magnum, Uzi-style SMG, engraved .410 revolver
	Marakov = {
		-- high-quality remake (Blender text hq_guns, Nov 11 2026); the low-poly one was 131969258442350
		asset = 98651778250149, length = 1.36,
		-- baked PBR maps shared by every part (one atlas): a SurfaceAppearance per part
		tex = { color = 111634374350091, normal = 98501674166707, rough = 117066013359359, metal = 113148597072036 },
		looks = {
			Steel = { rgb(44, 46, 52), M.Metal }, Slide = { rgb(50, 52, 58), M.Metal }, Barrel = { rgb(70, 72, 78), M.Metal },
			Grip = { rgb(92, 58, 38), M.SmoothPlastic }, Logo = { rgb(176, 146, 84), M.Metal },
			Dark = DARK, Hammer = { rgb(58, 60, 66), M.Metal }, Mag = { rgb(40, 42, 48), M.Metal },
		},
	},
	-- Nov 17 2026: high-quality remakes from Blender text hq_guns2 (build_usp / build_magnum / build_judge /
	-- build_smg / build_rifle / build_m4v2) and hq_guns build_shotgun, each with one baked 2K PBR atlas.
	-- Asset ids also in Tools\weapon_asset_ids.json. The previous ids are in the comments.
	USP = { -- was 140573889721746 (low-poly)
		asset = 95460462392107, length = 1.50,
		tex = { color = 118120670538526, normal = 117820762143554, rough = 130595050431534, metal = 88173742909069 },
		looks = {},
	},
	M4 = {
		-- high-quality remake (Blender text hq_guns build_m4, Nov 12 2026): M4A1 with free-float
		-- M-LOK handguard, holo sight, weapon light, AFG, FDE furniture. The v2 one was 85542109096795.
		-- v2 (Nov 17 2026, build_m4v2): lighter finishes with edge wear, tube red-dot, tan mag.
		-- The Nov 12 HQ one was 85856743883469 (tex color 84290751922965).
		asset = 119218495222072, length = 4.40,
		tex = { color = 98831736321672, normal = 99025291053019, rough = 110154325285788, metal = 78665268455710 },
		-- glass and the glowing reticle keep their own look instead of the baked atlas
		notex = { Lens = true, LightLens = true, Reticle = true },
		looks = {
			Lens = { rgb(110, 140, 150), M.Glass, transparency = 0.6, reflectance = 0.15 },
			LightLens = { rgb(236, 236, 226), M.Glass, transparency = 0.15 },
			Reticle = { rgb(255, 46, 32), M.Neon },
		},
	},
	Shotgun = { -- 870-style police pump with side saddle; was 75800717473148
		asset = 120820584054805, length = 4.6,
		tex = { color = 74699984542444, normal = 112391052040099, rough = 101473539609583, metal = 102463549599719 },
		looks = {},
	},
	Magnum = { -- satin .44, 6" shroud, top rail; was 119731499169623
		asset = 79057216401046, length = 2.35,
		tex = { color = 78624392124228, normal = 75202104024087, rough = 129769621461119, metal = 99083327989785 },
		-- the red front-sight insert glows (fibre optic)
		notex = { Vents = true },
		looks = { Vents = { rgb(255, 60, 30), M.Neon } },
	},
	SMG = { -- tube-receiver 9mm, strut stock, foregrip; was 100813749546189
		asset = 115288364372932, length = 2.0,
		tex = { color = 97300901844692, normal = 83372952995514, rough = 82748090337481, metal = 116828840467254 },
		looks = {},
	},
	Judge = { -- satin 5-shot .410, ribbed grip; was 93422364091638
		asset = 85588837992508, length = 1.75,
		tex = { color = 78457500716510, normal = 140027722327018, rough = 92688463093898, metal = 80538151553035 },
		notex = { Fiber = true },
		looks = { Fiber = { rgb(255, 60, 30), M.Neon } },
	},
	HuntingRifle = { -- walnut Monte Carlo bolt-action with 3-9x scope; was 136918118504248
		asset = 125100685155630, length = 5.10,
		tex = { color = 85414292668743, normal = 107249228762312, rough = 137752382023924, metal = 127944008692039 },
		notex = { Lens = true },
		looks = { Lens = { rgb(70, 100, 130), M.Glass, transparency = 0.25, reflectance = 0.3 } },
	},
}

-- Melee weapons (MeleeServer shows ServerStorage.ItemTemplates[<itemId>] in the
-- right hand): same axes as the guns - grip at Handle, blade along -Z, edge -Y.
GunKit.MELEE = {
	-- high-quality remakes (Blender text hq_guns build_tacaxe / build_knife / build_crowbar, Nov 12 2026),
	-- one baked 1K PBR atlas each. Old low-poly: axe 100400040825887, knife 89748744819115.
	FireAxe = { -- the tactical axe (item id kept so saves and the shop still work)
		asset = 118808312316655, length = 2.6,
		tex = { color = 93403364781252, normal = 137921723807376, rough = 102517413908282, metal = 130463227362221 },
		looks = {},
	},
	CombatKnife = { -- the Bowie knife
		asset = 92563131986291, length = 1.78,
		tex = { color = 88933769238147, normal = 125089855247190, rough = 91243603948377, metal = 104957928398361 },
		looks = {},
	},
	Crowbar = { -- hex wrecking bar, worn red paint; replaces the part-built one (kept in WeaponBackup)
		asset = 72596022223384, length = 3.6,
		tex = { color = 95655988151316, normal = 91816205341507, rough = 136194971688901, metal = 139636832115516 },
		looks = {},
	},
	Katana = { -- admin weapon (Dec 23 2026)
		asset = 112656392257234, length = 5.0,
		tex = { color = 110605888547708, normal = 101997121430628, rough = 104818348855539, metal = 134348039656126 },
		looks = {},
	},
}

-- MELEE_V3 (Dec 19 2026): the v3 melee remodels built on Dec 18 (Assets\Weapons_v3\src\knife3.py / axe3.py /
-- crowbar3.py in a background Blender, 2K PBR in Assets\Weapons_v3\tex), uploaded Dec 19. Same group names and
-- in-hand lengths as the default melee above; ids also in Tools\melee_asset_ids_v3.json.
GunKit.MELEE_V3 = {
	CombatKnife = { asset = 99387860536577, length = 1.78, -- Bowie: brass guard and pommel, stacked leather grip
		tex = { color = 72109714659388, normal = 89431677212162, rough = 118374514045451, metal = 94142346766191 }, looks = {} },
	FireAxe = { asset = 110080412317215, length = 2.6, -- red fire axe, ash haft, black cloth wrap
		tex = { color = 110950795956110, normal = 130254876784148, rough = 135651183040555, metal = 96414926503171 }, looks = {} },
	Crowbar = { asset = 84679203304121, length = 3.6, -- hex wrecking bar, worn red paint, taped grip
		tex = { color = 79462204034609, normal = 79529155932959, rough = 97593771354833, metal = 88369198401786 }, looks = {} },
}
-- (Dec 19) Alex: keep the Nov 12 melee as the default; these v3 models are melee skins (GunKit.buildMeleeSkin).

-- V3_BEGIN (Dec 18 2026): v3 remodels from Blender (Assets\Weapons_v3\src\*3.py, built in a background Blender,
-- textures in Assets\Weapons_v3\tex). Flat-slab parts reshaped, strong material contrast (black nitride /
-- stainless / gold TiN / FDE / walnut / rosewood ...). Each `length` keeps the gun's previous in-hand size
-- (same Scale as the Nov 17 model). The entries above are the previous versions; their built models are in
-- ServerStorage.WeaponBackup.Dec18_TLN_*. To roll one back, delete its line here and rebuild.
GunKit.V3 = {
	Judge = { asset = 132809386836101, length = 1.774,
		tex = { color = 101949769718331, normal = 79626684546509, rough = 71817628649681, metal = 74190956128431 },
		looks = {} }, -- (Dec 19) the fibre sight uses its baked red paint, no Neon
	USP = { asset = 133928811177660, length = 1.449,
		tex = { color = 77109465011792, normal = 130312525179103, rough = 95402654661813, metal = 135664219030169 },
		looks = {} },
	Magnum = { asset = 138105047134898, length = 2.275,
		tex = { color = 81772115277405, normal = 82209335207443, rough = 127040711915961, metal = 76765210805506 },
		looks = {} }, -- (Dec 19) the vent inserts use their baked red paint, no Neon
	SMG = { asset = 135132426287519, length = 1.728, -- stock shortened by 2.7": shorter overall at the same in-hand size
		tex = { color = 137202704055445, normal = 79751779098443, rough = 104438146812544, metal = 114708627425435 },
		looks = {} },
	Shotgun = { asset = 92253016218527, length = 4.6,
		tex = { color = 89461665839211, normal = 130709231618053, rough = 95116868571732, metal = 135589660050784 },
		looks = {} },
	HuntingRifle = { asset = 89379860677703, length = 5.100,
		tex = { color = 104709734836489, normal = 122667448315027, rough = 121192603736341, metal = 87567944590400 },
		notex = { Lens = true }, looks = { Lens = { rgb(70, 100, 130), M.Glass, transparency = 0.25, reflectance = 0.3 } } },
	Marakov = { asset = 73899037288669, length = 1.360,
		tex = { color = 137884334112138, normal = 77226577822895, rough = 131861909305748, metal = 124788677198645 },
		looks = {} },
	M4 = { asset = 117855108097315, length = 4.400,
		tex = { color = 82002121570342, normal = 84656679598247, rough = 80222738181125, metal = 124950961775370 },
		notex = { Lens = true, LightLens = true }, -- (Dec 19) reticle: baked red paint, no Neon
		looks = {
			Lens = { rgb(110, 140, 150), M.Glass, transparency = 0.6, reflectance = 0.15 },
			LightLens = { rgb(236, 236, 226), M.Glass, transparency = 0.15 },
		} },
	ASVAL = { asset = 114828929021760, length = 4.400,
		tex = { color = 130347682737408, normal = 114003775158308, rough = 72764205520903, metal = 88633289281558 },
		notex = { Lens = true }, looks = { Lens = { rgb(58, 74, 84), M.Glass, transparency = 0.2, reflectance = 0.25 } } },
	Minigun = { asset = 135088690800620, length = 4.800,
		tex = { color = 107719027177205, normal = 126264424607611, rough = 93683899668520, metal = 103496726478887 },
		looks = {} },
	-- V3_END
}
for key, spec in pairs(GunKit.V3) do GunKit.GUNS[key] = spec end

local function folder()
	return ReplicatedStorage.HorrorGame:WaitForChild("WeaponModel")
end

-- spec / parent / name default to GunKit.GUNS[key], HorrorGame.WeaponModel, "TLN_" .. key
function GunKit.build(key, spec, parent, name)
	spec = spec or GunKit.GUNS[key]
	assert(spec, "no gun " .. tostring(key))
	local loaded = InsertService:LoadAsset(spec.asset)
	local model = Instance.new("Model")
	model.Name = name or ("TLN_" .. key)
	local handle, parts = nil, {}
	for _, d in ipairs(loaded:GetDescendants()) do
		if d:IsA("MeshPart") then
			local base = d.Name:gsub("%.%d+$", "")
			local group = base:match("_(%w+)$") or base
			d.Name = group
			d.PivotOffset = CFrame.new()
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.Massless = true
			if group == "Handle" or group == "End" then
				d.Transparency = 1
				d.CastShadow = false
			else
				local look = spec.looks[group] or { rgb(60, 62, 66), M.Metal }
				d.Color = look[1]
				d.Material = look[2]
				d.Transparency = look.transparency or 0
				d.Reflectance = look.reflectance or 0
				if spec.tex and not (spec.notex and spec.notex[group]) then
					-- textured model: the maps carry the colour, so the part is neutral
					-- (groups in spec.notex - glass, lenses, glowing reticles - keep their look)
					d.Color = rgb(255, 255, 255)
					d.Material = M.SmoothPlastic
					d.Reflectance = 0
					local sa = Instance.new("SurfaceAppearance")
					sa.ColorMap = "rbxassetid://" .. spec.tex.color
					sa.NormalMap = "rbxassetid://" .. spec.tex.normal
					sa.RoughnessMap = "rbxassetid://" .. spec.tex.rough
					sa.MetalnessMap = "rbxassetid://" .. spec.tex.metal
					sa.Parent = d
				end
			end
			d.Parent = model
			if group == "Handle" then handle = d else table.insert(parts, d) end
		end
	end
	loaded:Destroy()
	assert(handle, key .. ": no Handle part in the asset")
	assert(model:FindFirstChild("End"), key .. ": no End part in the asset")
	model.PrimaryPart = handle

	-- scale to length (along the barrel, Z)
	local zmin, zmax = math.huge, -math.huge
	for _, p in ipairs(parts) do
		if p.Transparency < 1 then
			local rel = handle.CFrame:PointToObjectSpace(p.Position)
			zmin = math.min(zmin, rel.Z - p.Size.Z / 2)
			zmax = math.max(zmax, rel.Z + p.Size.Z / 2)
		end
	end
	local scale = spec.length / (zmax - zmin)
	model:ScaleTo(scale)

	for _, p in ipairs(parts) do
		local w = Instance.new("WeldConstraint")
		w.Name = p.Name
		w.Part0 = handle
		w.Part1 = p
		w.Parent = handle
	end
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then p.Anchored = false end
	end
	model:SetAttribute("GunKit", key)
	model:SetAttribute("Scale", scale)

	local f = parent or folder()
	local old = f:FindFirstChild(model.Name)
	if old then old:Destroy() end
	model.Parent = f
	return model, scale
end

-- A melee weapon as its pickup template (ServerStorage.ItemTemplates) and its
-- inspect model, placed where the old ones were (old ones kept in
-- ServerStorage.WeaponBackup the first time).
function GunKit.buildMelee(itemId)
	local spec = GunKit.MELEE[itemId]
	assert(spec, "no melee weapon " .. tostring(itemId))
	local SS = game:GetService("ServerStorage")
	local backup = SS:FindFirstChild("WeaponBackup")
	if not backup then
		backup = Instance.new("Folder")
		backup.Name = "WeaponBackup"
		backup.Parent = SS
	end
	local out = {}
	local targets = { { SS:WaitForChild("ItemTemplates"), "Template_" }, { ReplicatedStorage.HorrorGame:FindFirstChild("InspectModels"), "Inspect_" } }
	for _, t in ipairs(targets) do
		local dest, tag = t[1], t[2]
		if dest then
			local old = dest:FindFirstChild(itemId)
			local pivot = old and old:GetPivot() or CFrame.new(0, 10, 0)
			local qty = old and old:FindFirstChild("Quantity")
			if old and not old:GetAttribute("GunKit") and not backup:FindFirstChild(tag .. itemId) then
				local b = old:Clone()
				b.Name = tag .. itemId
				b.Parent = backup
			end
			local model = GunKit.build(itemId, spec, dest, itemId)
			model:PivotTo(CFrame.new(pivot.Position) * pivot.Rotation)
			if qty or tag == "Template_" then
				local q = Instance.new("IntValue")
				q.Name = "Quantity"
				q.Value = qty and qty.Value or 1
				q.Parent = model
			end
			table.insert(out, dest.Name .. "." .. itemId)
		end
	end
	return out
end

-- Pickup template (ServerStorage.ItemTemplates[itemId]) and inspect model
-- (HorrorGame.InspectModels[itemId]) as copies of the current weapon model
-- HorrorGame.WeaponModel[modelName]: same pivot and the same longest size as
-- the copy they replace, extra children (Quantity...) and attributes carried
-- over. Run after rebuilding a gun, e.g. GunKit.refreshProps("M4", "TLN_M4").
function GunKit.refreshProps(itemId, modelName)
	local SS = game:GetService("ServerStorage")
	local src = folder():FindFirstChild(modelName)
	assert(src, "no weapon model " .. tostring(modelName))
	local function longest(m)
		local _, s = m:GetBoundingBox()
		return math.max(s.X, s.Y, s.Z)
	end
	local done = {}
	for _, dest in ipairs({ SS:FindFirstChild("ItemTemplates"), ReplicatedStorage.HorrorGame:FindFirstChild("InspectModels") }) do
		local old = dest and dest:FindFirstChild(itemId)
		if old then
			local m = src:Clone()
			m.Name = itemId
			for _, p in ipairs(m:GetDescendants()) do
				if p:IsA("BasePart") then p.Anchored = true end
			end
			local k = longest(old) / longest(m)
			if math.abs(k - 1) > 1e-3 then m:ScaleTo(m:GetScale() * k) end
			m:PivotTo(old:GetPivot())
			for name, v in pairs(old:GetAttributes()) do
				if name ~= "Scale" and name ~= "GunKit" then m:SetAttribute(name, v) end
			end
			m:SetAttribute("GunKit", modelName)
			for _, ch in ipairs(old:GetChildren()) do
				if not ch:IsA("BasePart") then ch.Parent = m end
			end
			-- pickups lie in the world: keep them anchored like the old ones were
			local anchored = old.PrimaryPart and old.PrimaryPart.Anchored
			for _, p in ipairs(m:GetDescendants()) do
				if p:IsA("BasePart") then p.Anchored = anchored == true end
			end
			old:Destroy()
			m.Parent = dest
			table.insert(done, dest.Name)
		end
	end
	return done
end

function GunKit.buildAll()
	local out = {}
	for key in pairs(GunKit.GUNS) do
		local ok, m, s = pcall(GunKit.build, key)
		table.insert(out, key .. (ok and string.format(" ok (scale %.2f, %d parts)", s, #m:GetChildren()) or (" FAILED " .. tostring(m))))
		task.wait()
	end
	table.sort(out)
	return out
end

-- SKINS_BEGIN (Dec 19 2026): weapon skins on the v3 guns. A skin is its gun's v3 mesh (GunKit.GUNS[gun].asset) with its
-- own baked maps (Assets\Weapons_v3\src\skin3.py + bgskin.py; ids also in Tools\skin_asset_ids_v3.json), built into
-- HorrorGame.WeaponSkins under the skin id by GunKit.buildSkin(id). The old skin models were exported to
-- Assets\Backup\Dec19_Lobby (.rbxm) before they were replaced.
GunKit.SKINS = {
	WS_USP_Printstream = { gun = "USP", tex = { color = 77094893454242, normal = 117600288696133, rough = 103647986790674, metal = 127977765474295 } },
	WS_Marakov_NightOps = { gun = "Marakov", tex = { color = 125845721322812, normal = 87350502638874, rough = 133987273507478, metal = 138149769307069 } },
	WS_SMG_Hazard = { gun = "SMG", tex = { color = 81067532431034, normal = 123880832408083, rough = 128663259426439, metal = 71993459459462 } },
	WS_Judge_SakuraBrass = { gun = "Judge", tex = { color = 72073189682845, normal = 88991401715310, rough = 71084645529056, metal = 128153483457660 } },
	WS_Rifle_CedarStalker = { gun = "HuntingRifle", tex = { color = 85141075898253, normal = 88244066725499, rough = 92252077392931, metal = 80251462206613 } },
	WS_Shotgun_Damascus = { gun = "Shotgun", tex = { color = 93004491591324, normal = 103096344602557, rough = 84593486711007, metal = 75327888526371 } },
	WS_M4_KitsuneAzure = { gun = "M4", tex = { color = 129057478749954, normal = 123024949324033, rough = 116716481796463, metal = 98628976921392 } },
	WS_Magnum_Raijin = { gun = "Magnum", tex = { color = 101101297970218, normal = 99328105640907, rough = 77902163972431, metal = 132681046628275 } },
	WS_SMG_YomiCrimson = { gun = "SMG", tex = { color = 71995445704820, normal = 103103197597357, rough = 84410713135599, metal = 135900223681495 } },
	WS_Rifle_HisameFrost = { gun = "HuntingRifle", tex = { color = 96956816037683, normal = 115608929587402, rough = 98341105216705, metal = 103303899576532 } },
	WS_Shotgun_Kagutsuchi = { gun = "Shotgun", tex = { color = 87276691575394, normal = 104353995776941, rough = 103872849290084, metal = 70937491805842 } },
	WS_M4_OniShogun = { gun = "M4", tex = { color = 100867107953475, normal = 116026344661485, rough = 91073862772202, metal = 136753801885006 } },
	WS_Magnum_Amaterasu = { gun = "Magnum", tex = { color = 116413437173757, normal = 128707187746006, rough = 79077633728507, metal = 109955124494704 } },
	WS_M4_Futsunushi = { gun = "M4", tex = { color = 118076934055541, normal = 103232437602316, rough = 135283019536056, metal = 71452054018968 } },
	WS_M4_Tenku = { gun = "M4", tex = { color = 98004645750596, normal = 103927319590998, rough = 118377985160125, metal = 76627943210064 } },
	WS_Shotgun_Hanafubuki = { gun = "Shotgun", tex = { color = 129034675178662, normal = 76544770920324, rough = 136407573624769, metal = 138197273009702 } },
	-- SKINS_END
}
function GunKit.buildSkin(id)
	local sk = GunKit.SKINS[id]
	assert(sk, "no skin " .. tostring(id))
	local base = GunKit.GUNS[sk.gun]
	assert(base, "no gun " .. tostring(sk.gun))
	local spec = table.clone(base)
	spec.tex = sk.tex
	local model, scale = GunKit.build(sk.gun, spec, ReplicatedStorage.HorrorGame:WaitForChild("WeaponSkins"), id)
	model:SetAttribute("SkinOf", sk.gun)
	return model, scale
end

-- Melee skins (Dec 19 2026): the v3 melee models (GunKit.MELEE_V3) as skins of the default melee, built into
-- HorrorGame.WeaponSkins under the skin id (CosmeticCatalog WeaponSkins items with weapon = the melee item id).
-- Same in-hand length as the default, so MeleeServer.showWeapon can swap one for the other.
GunKit.MELEE_SKINS = { WS_Knife_Bowie = "CombatKnife", WS_Axe_FireBrigade = "FireAxe", WS_Crowbar_Wrecker = "Crowbar" }
function GunKit.buildMeleeSkin(skinName)
	local itemId = GunKit.MELEE_SKINS[skinName]
	assert(itemId, "no melee skin " .. tostring(skinName))
	local model, scale = GunKit.build(itemId, GunKit.MELEE_V3[itemId], ReplicatedStorage.HorrorGame:WaitForChild("WeaponSkins"), skinName)
	model:SetAttribute("MeleeSkinOf", itemId)
	return model, scale
end

return GunKit
