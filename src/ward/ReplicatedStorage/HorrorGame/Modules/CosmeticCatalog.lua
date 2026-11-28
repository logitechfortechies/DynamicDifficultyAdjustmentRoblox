-- CosmeticCatalog
-- Shared catalog of Endgame Yen Sink cosmetics (Weapon Skins, Flashlight Lenses, Survivor Titles).
-- Used by CosmeticService (server), FlashlightService (server), CosmeticClient (client), and LobbyHub (client).

local Catalog = {}

Catalog.CATEGORIES = { "WeaponSkins", "FlashlightLenses", "SurvivorTitles" }

Catalog.CATEGORY_META = {
	WeaponSkins      = { title = "WEAPON SKINS",      sub = "CUSTOM FINISHES APPLIED LIVE TO EQUIPPED FIREARMS", attr = "Cosmetic_WeaponSkin" },
	FlashlightLenses = { title = "FLASHLIGHT LENSES", sub = "TACTICAL BEAM FILTERS VISIBLE TO YOUR WHOLE SQUAD", attr = "Cosmetic_Flashlight" },
	SurvivorTitles   = { title = "SURVIVOR TITLES",   sub = "DISPLAYED ON YOUR SANCTUARY PROFILE & SQUAD TAG",   attr = "Cosmetic_Title" },
}

Catalog.ITEMS = {
	WeaponSkins = {
		{
			id = "Standard",
			name = "Issue Matte",
			price = 0,
			desc = "Factory JGSDF parkerized finish.",
			swatch = Color3.fromRGB(72, 76, 82),
			primary = nil, -- restores original weapon colors
		},
		{
			id = "Kurogane",
			name = "Kurogane Obsidian",
			price = 1500,
			desc = "Blackened iron forged against the Ward mist.",
			swatch = Color3.fromRGB(24, 26, 32),
			primary = Color3.fromRGB(24, 26, 32),
			secondary = Color3.fromRGB(48, 52, 60),
			material = Enum.Material.Metal,
			reflectance = 0.08,
		},
		{
			id = "CrimsonKegare",
			name = "Kegare Bloodline",
			price = 4000,
			desc = "Cursed crimson lacquer etched over charcoal steel.",
			swatch = Color3.fromRGB(145, 22, 28),
			primary = Color3.fromRGB(132, 20, 26),
			secondary = Color3.fromRGB(28, 22, 24),
			material = Enum.Material.Metal,
			reflectance = 0.12,
		},
		{
			id = "ImperialGold",
			name = "Imperial Brass & Gold",
			price = 8500,
			desc = "Ceremonial gold plating with dark walnut grip accents.",
			swatch = Color3.fromRGB(212, 174, 72),
			primary = Color3.fromRGB(205, 168, 68),
			secondary = Color3.fromRGB(44, 32, 24),
			material = Enum.Material.Metal,
			reflectance = 0.2,
		},
		{
			id = "Damascus",
			name = "Damascus Slate",
			price = 12000,
			desc = "Folded cold-forged blue steel favored by veteran raiders.",
			swatch = Color3.fromRGB(98, 118, 138),
			primary = Color3.fromRGB(92, 108, 126),
			secondary = Color3.fromRGB(40, 46, 56),
			material = Enum.Material.Metal,
			reflectance = 0.24,
		},
		{
			id = "OnmyoSeal",
			name = "Onmyoji Sacred Ivory",
			price = 18000,
			desc = "Purified bone-ivory casing inlaid with shrine vermilion.",
			swatch = Color3.fromRGB(228, 218, 198),
			primary = Color3.fromRGB(224, 214, 194),
			secondary = Color3.fromRGB(162, 34, 34),
			material = Enum.Material.SmoothPlastic,
			reflectance = 0.05,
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

function Catalog.flashlightColor(id)
	local item = Catalog.get("FlashlightLenses", id) or Catalog.get("FlashlightLenses", "White")
	return item and item.color or Color3.fromRGB(255, 244, 224)
end

return Catalog
