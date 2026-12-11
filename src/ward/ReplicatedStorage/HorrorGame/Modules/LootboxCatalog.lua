-- LootboxCatalog (shared, ReplicatedStorage.HorrorGame.Modules)
local Catalog = {}

Catalog.PITY_LIMIT = 20
Catalog.REEL_COUNT = 58
Catalog.WIN_INDEX  = 46

Catalog.RARITIES = {
	MilSpec    = { id = "MilSpec",    name = "MIL-SPEC",           short = "MIL-SPEC",   order = 1, color = Color3.fromRGB(75, 105, 255),  bg = Color3.fromRGB(20, 28, 56), dupeYen = 800 },
	Restricted = { id = "Restricted", name = "RESTRICTED",         short = "RESTRICTED", order = 2, color = Color3.fromRGB(136, 71, 255),  bg = Color3.fromRGB(34, 20, 58), dupeYen = 1800 },
	Classified = { id = "Classified", name = "CLASSIFIED",         short = "CLASSIFIED", order = 3, color = Color3.fromRGB(211, 44, 230),  bg = Color3.fromRGB(50, 18, 54), dupeYen = 3800 },
	Covert     = { id = "Covert",     name = "COVERT",             short = "COVERT",     order = 4, color = Color3.fromRGB(235, 75, 75),   bg = Color3.fromRGB(58, 20, 22), dupeYen = 8000 },
	Mythic     = { id = "Mythic",     name = "EXCEEDINGLY RARE ★", short = "★ MYTHIC ★", order = 5, color = Color3.fromRGB(255, 215, 0),   bg = Color3.fromRGB(60, 48, 14), dupeYen = 16000 },
}

Catalog.RARITY_ORDER = { "MilSpec", "Restricted", "Classified", "Covert", "Mythic" }
Catalog.CASES = {}
Catalog.BY_ID = {}
function Catalog.getCase(id) return Catalog.BY_ID[id] end
function Catalog.getRarity(id) return Catalog.RARITIES[id] or Catalog.RARITIES.MilSpec end
return Catalog
