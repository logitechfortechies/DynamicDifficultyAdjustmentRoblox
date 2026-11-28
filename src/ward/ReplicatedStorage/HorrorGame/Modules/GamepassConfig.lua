-- GamepassConfig (shared, both places)
-- Central catalog of Shop Game Passes for The Last Noobian / Shimokawa Ward.
-- Pass IDs are live on Universe 532668559 (initially created Off Sale for price review).

local GamepassConfig = {}

GamepassConfig.PASSES = {
	{
		key = "VIP",
		attr = "Pass_VIP",
		id = 2099736465,
		name = "VIP SURVIVOR",
		jp = "特別隊員",
		suggestedRobux = 299,
		icon = "rbxthumb://type=Asset&id=100324240141551&w=420&h=420",
		accent = Color3.fromRGB(255, 196, 70),
		badge = "POPULAR",
		blurb = "Command-priority survivor status across the Sanctuary and Shimokawa Ward.",
		perks = {
			"+25% Yen & XP on every extraction and kill",
			"2x Daily Contract payout rewards",
			"Golden [VIP] survivor nameplate & squad badge",
		},
	},
	{
		key = "ExtraSlots",
		attr = "Pass_ExtraSlots",
		id = 2098350469,
		name = "EXPANDED PACK (+8 SLOTS)",
		jp = "拡張装備袋",
		suggestedRobux = 199,
		icon = "rbxthumb://type=Asset&id=77964403016582&w=420&h=420",
		accent = Color3.fromRGB(100, 215, 145),
		badge = "UTILITY",
		blurb = "JGSDF long-range field rucksack. Carry significantly more loot out of every raid.",
		perks = {
			"Permanently expands inventory from 15 → 23 slots",
			"Carry extra weapons, ammo, herbs & specimens",
			"Active in both the Sanctuary and Shimokawa Ward",
		},
	},
	{
		key = "TacticalKit",
		attr = "Pass_TacticalKit",
		id = 2100228407,
		name = "TACTICAL STARTER KIT",
		jp = "戦術支給品",
		suggestedRobux = 249,
		icon = "rbxthumb://type=Asset&id=139730662269318&w=420&h=420",
		accent = Color3.fromRGB(245, 150, 62),
		badge = "COMBAT",
		blurb = "Emergency JGSDF requisition drop whenever you deploy into the ward under-equipped.",
		perks = {
			"Spawn with a USP 9mm sidearm if unarmed",
			"+24x 9mm rounds, 1x Health Injector & 1x Grenade",
			"Replenishes automatically on every fresh raid",
		},
	},
	{
		key = "Onmyodo",
		attr = "Pass_Onmyodo",
		id = 2101901598,
		name = "ONMYODO ADEPT",
		jp = "陰陽師の印",
		suggestedRobux = 349,
		icon = "rbxthumb://type=Asset&id=76205857907352&w=420&h=420",
		accent = Color3.fromRGB(165, 115, 255),
		badge = "ARCANE",
		blurb = "The Keeper's inner seal. Master the shrine rites and draw deeper from the Kegare.",
		perks = {
			"All 8 Purify Shrine spells immediately unsealed",
			"+30% Kegare yield from harvesting fallen anomalies",
			"-15% cooldown on every equipped Onmyodo spell",
		},
	},
	{
		key = "Gunship",
		attr = "Pass_Gunship",
		id = 2100180458,
		name = "RAIJIN PRIORITY STRIKE",
		jp = "雷神航空支援",
		suggestedRobux = 399,
		icon = "rbxthumb://type=Asset&id=106271520833619&w=420&h=420",
		accent = Color3.fromRGB(235, 72, 62),
		badge = "HEAVY",
		blurb = "Encrypted command frequency straight to Raijin 1-1 orbiting above Shimokawa.",
		perks = {
			"Press [U] in the ward to call Raijin 1-1 once per raid",
			"Armed Kestrel fires Hellfire missiles & chin gun on your area",
			"Turns the tide during Extraction holds & Boss fights",
		},
	},
}

GamepassConfig.BY_ID = {}
GamepassConfig.BY_KEY = {}
for _, p in ipairs(GamepassConfig.PASSES) do
	GamepassConfig.BY_ID[p.id] = p
	GamepassConfig.BY_KEY[p.key] = p
end

return GamepassConfig
