-- GamepassConfig (shared, every place): the game passes. Plain words, and only what the pass really does (GamepassService and the files named there).
-- Pictures: our emblem + the things you get (Dec 24 2026). id = 0: the pass is not on Roblox yet, the shop shows "not for sale yet".
local GamepassConfig = {}

local function pic(id) return "rbxassetid://" .. id end

GamepassConfig.PASSES = {
	{
		key = "VIP", attr = "Pass_VIP", id = 2099736465, name = "SAKURA OFFICER", jp = "桜国将校", suggestedRobux = 299,
		icon = pic(87574552018773), accent = Color3.fromRGB(255, 196, 70), badge = "MORE PAY",
		blurb = "The Sakura Defense Force makes you an officer.",
		perks = {
			"+25% yen and XP",
			"Daily contracts pay double",
			"1,500 yen at every rest stop (normally 1,000)",
			"The gold title [Sakura Officer], yellow name and yellow chat",
		},
	},
	{
		key = "ExtraSlots", attr = "Pass_ExtraSlots", id = 2098350469, name = "EXPANDED PACK", jp = "拡張装備袋", suggestedRobux = 199,
		icon = pic(78186171784727), accent = Color3.fromRGB(100, 215, 145), badge = "MORE SPACE",
		blurb = "A long-range army pack. You bring more home.",
		perks = {
			"23 slots instead of 15",
			"More guns, ammo and medicine on you",
			"Works in every mode",
		},
	},
	{
		key = "TacticalKit", attr = "Pass_TacticalKit", id = 2100228407, name = "TACTICAL STARTER KIT", jp = "戦術支給品", suggestedRobux = 249,
		icon = pic(90878827743773), accent = Color3.fromRGB(245, 150, 62), badge = "START ARMED",
		blurb = "You never go out with empty hands.",
		perks = {
			"SFP9 pistol and 24 rounds",
			"A health injector and a grenade",
			"Topped up at the start of every trip",
		},
	},
	{
		key = "Marine", attr = "Pass_Marine", id = 0, name = "FEDERATION MARINE", jp = "連邦海兵隊", suggestedRobux = 349,
		icon = pic(138658546605625), accent = Color3.fromRGB(120, 150, 210), badge = "NEW",
		blurb = "First ashore. The Federation lends you its rifle.",
		perks = {
			"An M4A1 at the start of every trip (it goes back to the armoury when you get home)",
			"60 rifle rounds and a health injector",
			"The title [Federation Marine] before your name, in blue",
		},
	},
	{
		key = "Onmyodo", attr = "Pass_Onmyodo", id = 2101901598, name = "ONMYODO ADEPT", jp = "陰陽師の印", suggestedRobux = 349,
		icon = pic(88196792662289), accent = Color3.fromRGB(165, 115, 255), badge = "SPELLS",
		blurb = "The Keeper gives you her own seal.",
		perks = {
			"8 shrine spells learned at once",
			"+30% Kegare from the dead",
			"Every spell is ready 15% sooner",
		},
	},
	{
		key = "Gunship", attr = "Pass_Gunship", id = 2100180458, name = "RAIJIN PRIORITY STRIKE", jp = "雷神航空支援", suggestedRobux = 399,
		icon = pic(104017457464281), accent = Color3.fromRGB(235, 72, 62), badge = "AIR SUPPORT",
		blurb = "Your own line to the gunship Raijin 1-1.",
		perks = {
			"Call the gunship once per trip with [U]",
			"It fires missiles and its gun at the dead around you",
			"On the Highway it is free (normally 1,200 yen)",
		},
	},
}

GamepassConfig.BY_ID = {}
GamepassConfig.BY_KEY = {}
for _, p in ipairs(GamepassConfig.PASSES) do
	if p.id ~= 0 then GamepassConfig.BY_ID[p.id] = p end
	GamepassConfig.BY_KEY[p.key] = p
end

return GamepassConfig
