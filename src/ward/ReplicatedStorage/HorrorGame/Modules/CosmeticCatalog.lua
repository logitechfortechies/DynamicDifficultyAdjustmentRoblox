-- CosmeticCatalog
-- Shared catalog of High-Poly 3D Weapon Skins (14 custom Blender PBR models across all 8 firearms),
-- Flashlight Lenses, and Survivor Titles.
-- Used by CosmeticService, LootboxService, WeaponDisplayService, WeaponController, CosmeticClient, ArmoryUI, LootboxUI.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = {}

Catalog.CATEGORIES = { "WeaponSkins", "FlashlightLenses", "SurvivorTitles" }

Catalog.CATEGORY_META = {
	WeaponSkins      = { title = "WEAPON SKINS",      sub = "HIGH-POLY 3D CUSTOM FIREARM MODELS UNBOXED IN RELIQUARY CASES", attr = "Cosmetic_WeaponSkin" },
	FlashlightLenses = { title = "FLASHLIGHT LENSES", sub = "TACTICAL BEAM FILTERS VISIBLE TO YOUR WHOLE SQUAD",             attr = "Cosmetic_Flashlight" },
	SurvivorTitles   = { title = "SURVIVOR TITLES",   sub = "DISPLAYED ON YOUR SANCTUARY PROFILE & SQUAD TAG",               attr = "Cosmetic_Title" },
}

Catalog.WEAPONS = {
	{ id = "M4",           name = "M4 Carbine",    baseModel = "TLN_M4" },
	{ id = "Shotgun",      name = "Pump Shotgun",  baseModel = "TLN_Shotgun" },
	{ id = "Magnum44",     name = "Magnum .44",    baseModel = "TLN_Magnum" },
	{ id = "HuntingRifle", name = "Hunting Rifle", baseModel = "TLN_HuntingRifle" },
	{ id = "SMG",          name = "Uzi SMG",       baseModel = "TLN_SMG" },
	{ id = "USP",          name = "USP .45",       baseModel = "TLN_USP" },
	{ id = "Handgun",      name = "Marakov",       baseModel = "TLN_Marakov" },
	{ id = "Judge",        name = "Engraved .410", baseModel = "TLN_Judge" },
}

Catalog.WEAPONS_BY_ID = {}
for _, w in ipairs(Catalog.WEAPONS) do
	Catalog.WEAPONS_BY_ID[w.id] = w
end

Catalog.ITEMS = {
	WeaponSkins = {
		{
			id = "Standard",
			name = "Factory Issue",
			weapon = nil, -- applies as default for every firearm
			model = nil,
			rarity = nil,
			price = 0,
			desc = "Standard-issue factory parkerized firearm finish.",
			swatch = Color3.fromRGB(72, 76, 82),
			icon = "",
		},
		-- MIL-SPEC (BLUE)
		{
			id = "WS_Marakov_NightOps",
			name = "JGSDF Night Ops",
			weapon = "Handgun",
			model = "WS_Marakov_NightOps",
			rarity = "MilSpec",
			caseOnly = true,
			price = 0,
			desc = "Urban splinter-camo Marakov fitted with a fluted night suppressor and glowing tritium sights.",
			swatch = Color3.fromRGB(75, 105, 255),
			icon = "rbxassetid://120789536337204",
		},
		{
			id = "WS_SMG_Hazard",
			name = "Hoshizora Hazard",
			weapon = "SMG",
			model = "WS_SMG_Hazard",
			rarity = "MilSpec",
			caseOnly = true,
			price = 0,
			desc = "Subway maintenance hazard-striped Uzi with tactical side rails and a slotted muzzle brake.",
			swatch = Color3.fromRGB(240, 178, 28),
			icon = "rbxassetid://82671737278267",
		},
		{
			id = "WS_Judge_SakuraBrass",
			name = "Sakura Brass",
			weapon = "Judge",
			model = "WS_Judge_SakuraBrass",
			rarity = "MilSpec",
			caseOnly = true,
			price = 0,
			desc = "Scale-engraved antique brass revolver paired with lacquered sakura cherrywood grip panels.",
			swatch = Color3.fromRGB(218, 168, 74),
			icon = "rbxassetid://108833269069823",
		},
		{
			id = "WS_Rifle_CedarStalker",
			name = "Cedar Stalker",
			weapon = "HuntingRifle",
			model = "WS_Rifle_CedarStalker",
			rarity = "MilSpec",
			caseOnly = true,
			price = 0,
			desc = "Weathered mountain cedar stock bound with shrine cloth wraps along the barrel and scope.",
			swatch = Color3.fromRGB(150, 92, 54),
			icon = "rbxassetid://78516806424494",
		},
		-- RESTRICTED (PURPLE)
		{
			id = "WS_USP_Printstream",
			name = "Printstream Ivory",
			weapon = "USP",
			model = "WS_USP_Printstream",
			rarity = "Restricted",
			caseOnly = true,
			price = 0,
			desc = "Pearlescent bone-ivory slide etched with vermilion lines, match compensator, and cyan night sights.",
			swatch = Color3.fromRGB(232, 228, 222),
			icon = "rbxassetid://97121313006008",
		},
		{
			id = "WS_Shotgun_Damascus",
			name = "Kurogane Damascus",
			weapon = "Shotgun",
			model = "WS_Shotgun_Damascus",
			rarity = "Restricted",
			caseOnly = true,
			price = 0,
			desc = "Cold-forged folded Damascus steel pump shotgun topped with a perforated barrel heatshield.",
			swatch = Color3.fromRGB(115, 138, 165),
			icon = "rbxassetid://87563966579039",
		},
		{
			id = "WS_M4_KitsuneAzure",
			name = "Kitsune Azure",
			weapon = "M4",
			model = "WS_M4_KitsuneAzure",
			rarity = "Restricted",
			caseOnly = true,
			price = 0,
			desc = "Porcelain-and-indigo carbine swirling with blue foxfire, twin fox-ear sight wings, and a dangling ofuda charm.",
			swatch = Color3.fromRGB(70, 185, 255),
			icon = "rbxassetid://118107514847839",
		},
		-- CLASSIFIED (PINK)
		{
			id = "WS_Magnum_Raijin",
			name = "Raijin Thunder",
			weapon = "Magnum44",
			model = "WS_Magnum_Raijin",
			rarity = "Classified",
			caseOnly = true,
			price = 0,
			desc = "Forged cobalt-and-copper heavy revolver flanked by twin Tesla conductor rails and glowing plasma vents.",
			swatch = Color3.fromRGB(68, 175, 255),
			icon = "rbxassetid://96684884481657",
		},
		{
			id = "WS_SMG_YomiCrimson",
			name = "Yomi Crimson",
			weapon = "SMG",
			model = "WS_SMG_YomiCrimson",
			rarity = "Classified",
			caseOnly = true,
			price = 0,
			desc = "Cursed obsidian Uzi split by glowing Kegare fissures, crowned with serrated bone horns and a dark talisman.",
			swatch = Color3.fromRGB(220, 46, 128),
			icon = "rbxassetid://90846987136661",
		},
		{
			id = "WS_Rifle_HisameFrost",
			name = "Hisame Frostbite",
			weapon = "HuntingRifle",
			model = "WS_Rifle_HisameFrost",
			rarity = "Classified",
			caseOnly = true,
			price = 0,
			desc = "Glacial sapphire bolt-action rifle bristling with razor black-ice shards along its scope bridge and barrel.",
			swatch = Color3.fromRGB(110, 224, 255),
			icon = "rbxassetid://131972031706360",
		},
		-- COVERT (RED)
		{
			id = "WS_Shotgun_Kagutsuchi",
			name = "Kagutsuchi Dragon",
			weapon = "Shotgun",
			model = "WS_Shotgun_Kagutsuchi",
			rarity = "Covert",
			caseOnly = true,
			price = 0,
			desc = "Dragon-scale crimson shotgun armored in a spiked bronze heatshield, braided shimenawa rope, and molten ember vents.",
			swatch = Color3.fromRGB(235, 75, 45),
			icon = "rbxassetid://90855433152695",
		},
		{
			id = "WS_M4_OniShogun",
			name = "Oni Shogun",
			weapon = "M4",
			model = "WS_M4_OniShogun",
			rarity = "Covert",
			caseOnly = true,
			price = 0,
			desc = "Imperial vermilion & 24K gold M4 bearing swept sculpted Oni horns, shimenawa buffer collar, sacred ofuda, and ruby vents.",
			swatch = Color3.fromRGB(220, 38, 42),
			icon = "rbxassetid://120231714316585",
		},
		-- EXCEEDINGLY RARE SPECIAL ITEM (GOLD ★)
		{
			id = "WS_Magnum_Amaterasu",
			name = "★ Amaterasu Sovereign",
			weapon = "Magnum44",
			model = "WS_Magnum_Amaterasu",
			rarity = "Mythic",
			caseOnly = true,
			price = 0,
			desc = "Exceedingly Rare. Sculpted 24K sun-gold revolver encircled by a floating golden solar halo and ivory pearl grip.",
			swatch = Color3.fromRGB(255, 215, 0),
			icon = "rbxassetid://84481169755243",
		},
		{
			id = "WS_M4_Futsunushi",
			name = "★ Futsunushi Astral",
			weapon = "M4",
			model = "WS_M4_Futsunushi",
			rarity = "Mythic",
			caseOnly = true,
			price = 0,
			desc = "Exceedingly Rare. Celestial white-gold & jade M4 armed with floating magatama fins, sacred ofuda, and a glowing astral bayonet.",
			swatch = Color3.fromRGB(255, 215, 0),
			icon = "rbxassetid://125518685159349",
		},
	},
	FlashlightLenses = {
		{
			id = "White",
			name = "Standard Halogen",
			price = 0,
			desc = "Warm white issue tactical beam.",
			swatch = Color3.fromRGB(255, 244, 224),
			color = Color3.fromRGB(255, 244, 224),
		},
		{
			id = "Tungsten",
			name = "Amber Tungsten",
			price = 800,
			desc = "Cuts cleanly through heavy Shimokawa rain and fog.",
			swatch = Color3.fromRGB(255, 196, 118),
			color = Color3.fromRGB(255, 196, 118),
		},
		{
			id = "CrimsonNV",
			name = "Tactical Crimson",
			price = 2500,
			desc = "Low-glare red filter for dark corridor clearing.",
			swatch = Color3.fromRGB(255, 84, 84),
			color = Color3.fromRGB(255, 84, 84),
		},
		{
			id = "JadeOnmyo",
			name = "Spectral Jade",
			price = 3500,
			desc = "Blessed emerald lens attuned to shrine fire.",
			swatch = Color3.fromRGB(115, 245, 195),
			color = Color3.fromRGB(115, 245, 195),
		},
		{
			id = "Ultraviolet",
			name = "Ultraviolet Recon",
			price = 5000,
			desc = "Cold violet-blue spectrum used by bio-containment teams.",
			swatch = Color3.fromRGB(152, 138, 255),
			color = Color3.fromRGB(152, 138, 255),
		},
	},
	SurvivorTitles = {
		{
			id = "Default",
			name = "Rank Title (Default)",
			price = 0,
			label = "",
			desc = "Displays your standard progression rank title.",
			swatch = Color3.fromRGB(150, 145, 138),
		},
		{
			id = "WardWalker",
			name = "Ward Walker",
			price = 1200,
			label = "WARD WALKER",
			desc = "For survivors who know every alley in Hoshizora.",
			swatch = Color3.fromRGB(190, 185, 175),
		},
		{
			id = "ShrineGuardian",
			name = "Shrine Guardian",
			price = 3000,
			label = "SHRINE GUARDIAN",
			desc = "Keeper of the Sanctuary hillside and purification rites.",
			swatch = Color3.fromRGB(218, 165, 76),
		},
		{
			id = "DemonParrier",
			name = "Demon Parrier",
			price = 6000,
			label = "DEMON PARRIER",
			desc = "Faces Kegare blades head-on without flinching.",
			swatch = Color3.fromRGB(215, 75, 68),
		},
		{
			id = "ShogunSlayer",
			name = "Shogun Slayer",
			price = 10000,
			label = "SHOGUN SLAYER",
			freeAttr = "UnlockedTitle_ShogunSlayer",
			desc = "Free upon defeating Kurogane no Oni at the Castle Well, or claimable with Yen.",
			swatch = Color3.fromRGB(220, 42, 42),
		},
		{
			id = "TenguSlayer",
			name = "Storm Breaker",
			price = 12000,
			label = "STORM BREAKER",
			freeAttr = "UnlockedTitle_TenguSlayer",
			desc = "Free upon vanquishing Yomi no Daitengu at Sakura Park Storm Altar, or claimable with Yen.",
			swatch = Color3.fromRGB(88, 228, 255),
		},
		{
			id = "LastNoobian",
			name = "The Last Noobian",
			price = 25000,
			label = "THE LAST NOOBIAN",
			desc = "Ultimate prestige mark of a true Shimokawa veteran.",
			swatch = Color3.fromRGB(245, 204, 92),
		},
	},
}

Catalog.DEFAULTS = {
	WeaponSkins      = "Standard",
	FlashlightLenses = "White",
	SurvivorTitles   = "Default",
}

function Catalog.get(category, id)
	local list = Catalog.ITEMS[category]
	if not list then return nil end
	for _, item in ipairs(list) do
		if item.id == id then return item end
	end
	return nil
end

function Catalog.getWeapon(weaponId)
	return Catalog.WEAPONS_BY_ID[weaponId]
end

function Catalog.skinsForWeapon(weaponId)
	local out = { Catalog.ITEMS.WeaponSkins[1] } -- Factory Issue first
	for _, item in ipairs(Catalog.ITEMS.WeaponSkins) do
		if item.weapon == weaponId then
			table.insert(out, item)
		end
	end
	return out
end

-- Resolves the high-poly 3D weapon model (custom skin from HorrorGame.WeaponSkins, or base TLN_* model)
function Catalog.resolveWeaponSource(player, weaponId, fallbackModelName)
	local hg = ReplicatedStorage:FindFirstChild("HorrorGame")
	if not hg then return nil end
	if player and weaponId then
		local skinId = tostring(player:GetAttribute("WeaponSkin_" .. weaponId) or "Standard")
		if skinId ~= "" and skinId ~= "Standard" then
			local sk = Catalog.get("WeaponSkins", skinId)
			if sk and sk.weapon == weaponId and sk.model then
				local sf = hg:FindFirstChild("WeaponSkins")
				local m = sf and sf:FindFirstChild(sk.model)
				if m then return m end
			end
		end
	end
	local wm = hg:FindFirstChild("WeaponModel") or hg:FindFirstChild("WeaponModels")
	if wm and fallbackModelName then
		return wm:FindFirstChild(fallbackModelName)
	end
	return nil
end

function Catalog.flashlightColor(id)
	local item = Catalog.get("FlashlightLenses", id) or Catalog.get("FlashlightLenses", "White")
	return item and item.color or Color3.fromRGB(255, 244, 224)
end

return Catalog
