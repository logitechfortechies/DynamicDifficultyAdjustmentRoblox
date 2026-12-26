-- PotionRouletteData (shared, ReplicatedStorage.HorrorGame.Modules)
-- Lobby-only Shrine Keeper Elixir Trial ("Kegare Cup") rules, stakes/gacha tiers,
-- Shrine Alchemy talisman cards, rule changes, elixir visuals, sounds, and custom Keeper dialogue.
-- 100% Roblox policy-compliant Japanese Onmyo Shrine Alchemy theme.

local Data = {}

Data.MAX_HAND_SIZE = 5
Data.GLASS_COUNT   = 3
Data.START_CARDS   = 2
Data.ROUND_DRAW    = 1
Data.FREE_GACHA_COOLDOWN = 180 -- seconds between free Yomikawa Reliquary gacha rolls

-- Swappable Shrine Keeper model config (defaults to ServerStorage.AllyTemplates.Keeper_R15;
-- set Workspace.Lobby.PotionRouletteTable attributes KeeperTemplateName, KeeperUserId, or KeeperRig="R6"|"R15" to swap!)
Data.DEFAULT_KEEPER_NAME = "The Keeper"
Data.DEFAULT_KEEPER_UNIT = "神山神社 · SHRINE KEEPER"

-- Blender-authored R15 & R6 animations (uploaded via Open Cloud; local KeyframeSequences
-- also preserved under PotionRouletteAssets.AnimSaves for future editing in Studio/Blender).
-- PotionRouletteClient auto-detects RigType and plays each slot on the matching beat!
Data.KEEPER_ANIMS = {
	R15 = {
		idle  = "rbxassetid://85747310933981",  -- PR_R15_Keeper_Idle
		talk  = "rbxassetid://83275211819325",  -- PR_R15_Keeper_Talk
		pour  = "rbxassetid://123196828585417", -- PR_R15_Keeper_Pour
		drink = "rbxassetid://84626371969081",  -- PR_R15_Keeper_Drink
		tipsy = "rbxassetid://114084026238341", -- PR_R15_Keeper_SwayIdle
		dance = "rbxassetid://112493709283353", -- PR_R15_Keeper_TauntDance
		bust       = "rbxassetid://74597206261044",  -- PR_R15_Keeper_Bust
		suspicious = "rbxassetid://107325454674789", -- PR_R15_Keeper_Suspicious
		shock      = "rbxassetid://94987251279813",  -- PR_R15_Keeper_Shock
		smug       = "rbxassetid://124731366556779", -- PR_R15_Keeper_SmugLaugh
		gavel      = "rbxassetid://113109201345486", -- PR_R15_Keeper_GavelSlam
		nervous    = "rbxassetid://78041305327549",  -- PR_R15_Keeper_Nervous
	},
	R6 = {
		idle  = "rbxassetid://84265218978570",  -- PR_R6_Keeper_Idle
		talk  = "rbxassetid://112218633260338", -- PR_R6_Keeper_Talk
		pour  = "rbxassetid://71949774555539",  -- PR_R6_Keeper_Pour
		drink = "rbxassetid://103965489417557", -- PR_R6_Keeper_Drink
		tipsy = "rbxassetid://110954031215419", -- PR_R6_Keeper_SwayIdle
		dance = "rbxassetid://83283013067773",  -- PR_R6_Keeper_TauntDance
		bust       = "rbxassetid://75969560810709",  -- PR_R6_Keeper_Bust
		suspicious = "rbxassetid://90011926915092",  -- PR_R6_Keeper_Suspicious
		shock      = "rbxassetid://133800361357864", -- PR_R6_Keeper_Shock
		smug       = "rbxassetid://89963896537387",  -- PR_R6_Keeper_SmugLaugh
		gavel      = "rbxassetid://140040512328951", -- PR_R6_Keeper_GavelSlam
		nervous    = "rbxassetid://123775305117536", -- PR_R6_Keeper_Nervous
	},
}

Data.PLAYER_ANIMS = {
	R15 = {
		drink = "rbxassetid://85007066701870",  -- PR_R15_Player_Drink
	},
	R6 = {
		drink = "rbxassetid://112237557518785", -- PR_R6_Player_Drink
	},
}

Data.ANIM_CLIP_NAMES = {
	idle        = "Keeper_Idle",
	talk        = "Keeper_Talk",
	pour        = "Keeper_Pour",
	drink       = "Keeper_Drink",
	tipsy       = "Keeper_TipsyIdle",
	dance       = "Keeper_TauntDance",
	bust        = "Keeper_Bust",
	suspicious  = "Keeper_Suspicious",
	shock       = "Keeper_Shock",
	smug        = "Keeper_SmugLaugh",
	gavel       = "Keeper_GavelSlam",
	nervous     = "Keeper_Nervous",
	playerDrink = "Player_Drink",
}

---------------------------------------------------------------------------
-- Stakes & Reliquary Gacha Tiers
---------------------------------------------------------------------------
Data.TIER_ORDER = { "shimokawa", "grimoire", "spiritum" }

Data.TIERS = {
	shimokawa = {
		id = "shimokawa",
		name = "YOMIKAWA TRIAL",
		jp = "夜見川霊盃",
		ante = 0,
		caseId = "ShimokawaCase",
		caseLabel = "YOMIKAWA RELIQUARY CASE",
		winYen = 1200,
		cooldownYen = 1000,
		winXP = 120,
		playerLimit = 15,
		keeperLimit = 15,
		aiSkill = 0.48,
		ruleStartRound = 2,
		spiritumStart = false,
		accent = Color3.fromRGB(218, 165, 76),
		tag = "FREE ENTRY  ·  WEAPON SKIN GACHA",
		desc = "No entry fee. Outlast The Keeper's spirit elixirs to unseal a free Yomikawa Reliquary Case (3m gacha cooldown; ¥1,000 bonus anytime).",
	},
	grimoire = {
		id = "grimoire",
		name = "ONMYO GRIMOIRE TRIAL",
		jp = "陰陽霊盃",
		ante = 4000,
		caseId = "GrimoireCase",
		caseLabel = "ONMYO GRIMOIRE CASE",
		winYen = 2500,
		cooldownYen = 2500,
		winXP = 220,
		playerLimit = 15,
		keeperLimit = 18,
		aiSkill = 0.68,
		ruleStartRound = 2,
		spiritumStart = false,
		accent = Color3.fromRGB(92, 224, 255),
		tag = "¥4,000 OFFERING  ·  FORBIDDEN SPELL GACHA",
		desc = "Offer ¥4,000 against a sharper Keeper (18 spirit limit). Victory awards a free Onmyo Grimoire Case spin (worth ¥50,000!).",
	},
	spiritum = {
		id = "spiritum",
		name = "SPIRITUM ALCHEMY TRIAL",
		jp = "禁霊・精霊盃",
		ante = 9000,
		caseId = "OnmyoCase",
		caseLabel = "CURSED ONMYO CASE",
		winYen = 5000,
		cooldownYen = 5000,
		winXP = 350,
		playerLimit = 14,
		keeperLimit = 20,
		aiSkill = 0.84,
		ruleStartRound = 1,
		spiritumStart = true,
		accent = Color3.fromRGB(235, 62, 168),
		tag = "¥9,000 OFFERING  ·  ELITE GACHA (3× MYTHIC)",
		desc = "Spiritum Elixir (Level 9) is brewed from Round 1. Outlast The Keeper at full shrine power to win a Cursed Onmyo Case spin (worth ¥65,000!).",
	},
}

function Data.getTier(id)
	return Data.TIERS[tostring(id or "")] or Data.TIERS.shimokawa
end

---------------------------------------------------------------------------
-- Shrine Elixir Potency Visuals (100% Fantasy Alchemy)
---------------------------------------------------------------------------
Data.POTIONS = {
	[1] = { name = "Sakura Dew",            color = Color3.fromRGB(255, 168, 218), foam = Color3.fromRGB(255, 236, 246), danger = 1 },
	[2] = { name = "Plum Blossom Nectar",   color = Color3.fromRGB(246, 118, 198), foam = Color3.fromRGB(255, 218, 240), danger = 1 },
	[3] = { name = "Violet Incense Elixir", color = Color3.fromRGB(196, 88, 255),  foam = Color3.fromRGB(238, 206, 255), danger = 2 },
	[4] = { name = "Ember Kitsune Tea",     color = Color3.fromRGB(255, 118, 62),  foam = Color3.fromRGB(255, 216, 184), danger = 2 },
	[5] = { name = "Black Well Essence",    color = Color3.fromRGB(244, 48, 108),  foam = Color3.fromRGB(255, 184, 208), danger = 3 },
	[9] = { name = "SPIRITUM ELIXIR (LV.9)",color = Color3.fromRGB(255, 18, 66),   foam = Color3.fromRGB(255, 140, 168), danger = 4 },
}

function Data.potionVisual(potency, revealed)
	if not revealed then
		return {
			name = "Mystery Elixir",
			color = Color3.fromRGB(252, 128, 198),
			foam = Color3.fromRGB(255, 232, 246),
			danger = 1,
		}
	end
	if Data.POTIONS[potency] then return Data.POTIONS[potency] end
	if potency >= 8 then
		return { name = ("OVERCHARGED ELIXIR (LV.%d)"):format(potency), color = Color3.fromRGB(255, 18, 66), foam = Color3.fromRGB(255, 165, 185), danger = 4 }
	elseif potency >= 6 then
		return { name = ("CURSED ELIXIR (LV.%d)"):format(potency), color = Color3.fromRGB(240, 44, 128), foam = Color3.fromRGB(255, 190, 220), danger = 3 }
	end
	return Data.POTIONS[math.clamp(math.floor(potency or 1), 1, 5)]
end

---------------------------------------------------------------------------
-- Shrine Alchemy Talisman Cards (Illustrated Tarot Deck!)
---------------------------------------------------------------------------
Data.CARD_ORDER = { "IcePick", "SpiritSight", "SleightSwap", "DoublePour", "KeepersToast", "SacredSalt" }

Data.CARDS = {
	IcePick = {
		id = "IcePick",
		name = "Frost Prism Lotus",
		short = "FROST PRISM",
		glyph = "氷",
		tag = "CRYSTAL PURIFICATION",
		desc = "Clears 3 Spirit Overload immediately with soothing shrine frost.",
		target = "self",
		color = Color3.fromRGB(72, 238, 196),
		image = "rbxassetid://119636514246607",
		weight = 20,
	},
	SpiritSight = {
		id = "SpiritSight",
		name = "Spirit Sight Ofuda",
		short = "SPIRIT SIGHT",
		glyph = "視",
		tag = "SHRINE DIVINATION",
		desc = "Peeks beneath the seal — reveals 1 elixir cup's potency to you only.",
		target = "glass",
		color = Color3.fromRGB(255, 204, 82),
		image = "rbxassetid://91800670462157",
		weight = 22,
	},
	SleightSwap = {
		id = "SleightSwap",
		name = "Sleight of Hand",
		short = "SLEIGHT SWAP",
		glyph = "換",
		tag = "SHRINE ILLUSION",
		desc = "Silently swaps the chosen cup with another, scrambling The Keeper's memory.",
		target = "glass",
		color = Color3.fromRGB(186, 110, 255),
		image = "rbxassetid://133562067221904",
		weight = 16,
	},
	DoublePour = {
		id = "DoublePour",
		name = "Double Pour",
		short = "DOUBLE 2×",
		glyph = "倍",
		tag = "ALCHEMY AMPLIFY",
		desc = "Doubles (2×) the spirit potency of the chosen cup. Pair with Keeper's Offering!",
		target = "glass",
		color = Color3.fromRGB(255, 102, 72),
		image = "rbxassetid://99919073240447",
		weight = 15,
	},
	KeepersToast = {
		id = "KeepersToast",
		name = "Keeper's Offering",
		short = "OFFER CUP",
		glyph = "献",
		tag = "SHRINE REVERSAL",
		desc = "Offers your chosen cup to The Keeper so she must sip it immediately instead of you!",
		target = "glass",
		color = Color3.fromRGB(246, 108, 212),
		image = "rbxassetid://129287836177397",
		weight = 14,
	},
	SacredSalt = {
		id = "SacredSalt",
		name = "Sacred Crystal Ward",
		short = "SACRED WARD",
		glyph = "清",
		tag = "PURIFICATION",
		desc = "Halves (rounded down) the Spirit Overload of the next elixir cup you sip.",
		target = "self",
		color = Color3.fromRGB(106, 240, 168),
		image = "rbxassetid://122125942703289",
		weight = 18,
	},
}

function Data.getCard(id)
	return Data.CARDS[tostring(id or "")]
end

---------------------------------------------------------------------------
-- Rule Change Events (Between Rounds — Accept vs Refuse!)
---------------------------------------------------------------------------
Data.RULE_CHANGES = {
	Spiritum = {
		id = "Spiritum",
		title = "I've Got Something Fun",
		badge = "SPIRITUM LV.9",
		desc = "Adds Spiritum Elixir (Potency Level 9) to the shrine menu!",
		refuseYen = 500,
		winBonusYen = 1500,
		accent = Color3.fromRGB(255, 58, 128),
	},
	HeavyCup = {
		id = "HeavyCup",
		title = "No Half Measures",
		badge = "+1 POTENCY",
		desc = "Every newly poured elixir gains +1 spirit potency for the rest of the match.",
		refuseYen = 600,
		winBonusYen = 1500,
		accent = Color3.fromRGB(255, 138, 62),
	},
	ThinBlood = {
		id = "ThinBlood",
		title = "Feeling Dizzy Yet?",
		badge = "-2 LIMIT",
		desc = "Both your and The Keeper's Spirit Overload limits shrink by 2!",
		refuseYen = 750,
		winBonusYen = 2000,
		accent = Color3.fromRGB(218, 74, 246),
	},
	BlindPour = {
		id = "BlindPour",
		title = "Eyes Closed, Challenger",
		badge = "BLIND +1 CARD",
		desc = "All cups pour sealed (?), but both players draw +1 extra Talisman card per round.",
		refuseYen = 400,
		winBonusYen = 1000,
		accent = Color3.fromRGB(98, 216, 255),
	},
}

Data.RULE_ORDER = { "Spiritum", "HeavyCup", "ThinBlood", "BlindPour" }

---------------------------------------------------------------------------
-- Verified Roblox Audio Asset IDs (already active in The Last Noobian)
---------------------------------------------------------------------------
Data.SOUNDS = {
	bell         = "rbxassetid://186311262",       -- Mystic Shrine Bell / Turn cue
	chime        = "rbxassetid://131598496122789", -- Purification / Victory chime
	celestial    = "rbxassetid://136408311261279", -- High rarity gacha drop!
	pour         = "rbxassetid://85428221738306",  -- Custom Shrine Elixir Pour (Studio SFX)
	sip          = "rbxassetid://9114171955",      -- Drinking / gentle elixir sip
	clink        = "rbxassetid://137212568357148", -- Crisp crystal clink / frost prism
	gavel        = "rbxassetid://92670473987218",  -- Custom Shrine Gavel Slam (Studio SFX)
	heartbeat    = "rbxassetid://80696937241778",  -- Tense Heartbeat Pulse (near overload!)
	endingTrue   = "rbxassetid://121510844074274", -- Grand Japanese True/Special Ending Fanfare
	endingCursed = "rbxassetid://107012619210229", -- Ominous Cursed Bell Toll (Bad Ending)
	rulePulse    = "rbxassetid://9114795437",      -- Forbidden Rule Change hum
	taiko        = "rbxassetid://1846266639",      -- New round drum
	cardWhoosh   = "rbxassetid://9114446852",      -- Card play swoosh
	hover        = "rbxassetid://119354387183704",
	click        = "rbxassetid://135724757332905",
}

---------------------------------------------------------------------------
-- 6 Unlockable Kegare Cup Endings (First-Clear Yen/XP + Endings Gallery!)
---------------------------------------------------------------------------
Data.ENDING_ORDER = { "victor", "flawless", "trickster", "true_spiritum", "secret_pact", "overload" }

Data.ENDINGS = {
	victor = {
		id = "victor",
		numeral = "ENDING I",
		title = "YOMIKAWA VICTOR",
		jp = "銀盃の勝者",
		tag = "STANDARD ENDING",
		color = Color3.fromRGB(255, 212, 72),
		bonusYen = 1000,
		bonusXP = 100,
		hint = "Outlast The Keeper in any Kegare Cup trial.",
		keeperAnim = "bust",
		camPreset = "victor",
		epilogue = "The lacquer counter settles beneath warm lantern light. You kept your balance while The Keeper yielded — earning the Shrine's sealed reliquary.",
		quote = "You held steady all the way through... alright, traveler, this reliquary belongs to you tonight.",
	},
	flawless = {
		id = "flawless",
		numeral = "ENDING II",
		title = "IRON SPIRIT · FLAWLESS",
		jp = "鉄心無傷",
		tag = "MASTERY ENDING",
		color = Color3.fromRGB(98, 244, 178),
		bonusYen = 3500,
		bonusXP = 250,
		hint = "Win a trial while finishing at 5 Spirit Overload or less.",
		keeperAnim = "shock",
		camPreset = "flawless",
		epilogue = "Not a single tremor in your hand, barely a ripple in your spirit gauge. Even the shrine chimes fall hushed in respect.",
		quote = "Wait — your spirit gauge barely even moved?! What ARE you made of, cold the Northern Province cedar?!",
	},
	trickster = {
		id = "trickster",
		numeral = "ENDING III",
		title = "TRICKSTER'S GAMBIT",
		jp = "狐の罠",
		tag = "SCHEMER ENDING",
		color = Color3.fromRGB(196, 114, 255),
		bonusYen = 4000,
		bonusXP = 280,
		hint = "Defeat The Keeper with Keeper's Offering, or after setting a Double Pour / Sleight Swap trap.",
		keeperAnim = "shock",
		camPreset = "trickster",
		epilogue = "Sleight of hand, inverted seals, and a smiling offer across the mat. Even an Onmyo Shrine Keeper can be outfoxed by a clever challenger.",
		quote = "YOU—! You swapped and doubled that right under my nose!! Hehe... okay, fine, that was wickedly smart.",
	},
	true_spiritum = {
		id = "true_spiritum",
		numeral = "ENDING IV",
		title = "TRUE ENDING · MASTER OF SPIRITUM",
		jp = "真終幕 · 禁霊制覇",
		tag = "TRUE ENDING",
		color = Color3.fromRGB(255, 68, 148),
		bonusYen = 7500,
		bonusXP = 500,
		hint = "Drink Lv.9 Spiritum Elixir yourself and still win, OR conquer the Spiritum Tier with 2+ accepted rules.",
		keeperAnim = "bust",
		camPreset = "true_spiritum",
		epilogue = "Crimson Black Well lightning arcs through your veins — and bends to your will. The Keeper leans closer and whispers the truth of Yomikawa's sealed well before handing over the shrine's highest relic.",
		quote = "You swallowed Black Well Spiritum and DIDN'T fall... Listen closely, survivor: the seal beneath the ward answers only to a will like yours.",
	},
	secret_pact = {
		id = "secret_pact",
		numeral = "ENDING V",
		title = "SECRET ENDING · MIDNIGHT PACT",
		jp = "秘終幕 · 深夜の契り",
		tag = "SECRET ENDING",
		color = Color3.fromRGB(108, 224, 255),
		bonusYen = 5000,
		bonusXP = 350,
		hint = "When BOTH you and The Keeper reach 70%+ overload (Round 2+), choose 'TOAST TOGETHER · 乾杯' instead of fighting.",
		keeperAnim = "smug",
		camPreset = "secret_pact",
		epilogue = "At the brink of mutual collapse, you lower your talismans and raise your cup in peace. Crystal clinks beneath the glowing lanterns — no winner, no loser, only an oath sealed before dawn.",
		quote = "A truce when we're both one sip from falling? ...Hehehe. Kanpai, traveler. Take a reliquary on the house — and come back alive from the ward.",
	},
	overload = {
		id = "overload",
		numeral = "ENDING VI",
		title = "BAD ENDING · SPIRIT OVERLOAD",
		jp = "凶終幕 · 霊酔の夢",
		tag = "BAD ENDING",
		color = Color3.fromRGB(235, 74, 74),
		bonusYen = 500,
		bonusXP = 60,
		hint = "Exceed your Spirit Overload limit during any Kegare Cup trial.",
		keeperAnim = "dance",
		camPreset = "overload",
		epilogue = "Lantern halos spin into violet constellations as your aura spills over. The Keeper catches your shoulder with a sly laugh and brews soothing temple tea to bring you back.",
		quote = "Oops~ straight past your limit! Drink this cool temple tea, catch your breath, and come rematch me whenever you're ready!",
	},
}

function Data.getEnding(id)
	return Data.ENDINGS[tostring(id or "")] or Data.ENDINGS.victor
end

---------------------------------------------------------------------------
-- Kegare Cup Original Parlor Soundtrack (8 Uploaded Tracks + Mood Mapping)
---------------------------------------------------------------------------
Data.OST_TRACKS = {
	{ id = "03_velvet_kitsune_lounge",    name = "Velvet Kitsune Lounge",       mood = "calm",     asset = "rbxassetid://111542546983550", vol = 0.42 },
	{ id = "01_parlor_jazz",              name = "Kegare Parlor Jazz",          mood = "calm",     asset = "rbxassetid://107155527901192", vol = 0.42 },
	{ id = "06_sakura_midnight_bossa",    name = "Sakura Midnight Bossa",       mood = "calm",     asset = "rbxassetid://131800104292566", vol = 0.42 },
	{ id = "04_yakuza_backalley_funk",    name = "Yakuza Back-Alley Funk",      mood = "tipsy",    asset = "rbxassetid://75284677942190",  vol = 0.44 },
	{ id = "07_onmyo_fox_trickster_swing",name = "Onmyo Fox Trickster Swing",   mood = "tipsy",    asset = "rbxassetid://111516433556542", vol = 0.44 },
	{ id = "05_kegare_candle_and_dice",   name = "Kegare Candle & Dice",        mood = "tipsy",    asset = "rbxassetid://94621768896242",  vol = 0.44 },
	{ id = "02_spiritum_overcharged",     name = "Spiritum Overcharged Jazz",   mood = "unhinged", asset = "rbxassetid://126421939477860", vol = 0.48 },
	{ id = "08_blood_moon_all_in_bigband",name = "Blood Moon All-In Big-Band",  mood = "unhinged", asset = "rbxassetid://117108397464376", vol = 0.48 },
}

Data.OST_BY_MOOD = {
	calm     = { 1, 2, 3 },
	tipsy    = { 4, 5, 6 },
	unhinged = { 7, 8 },
}

---------------------------------------------------------------------------
-- Custom Shrine Keeper Dialogue Bank (Serene -> Giddy -> Overcharged!)
---------------------------------------------------------------------------
function Data.moodFor(cur, limit)
	local ratio = (limit and limit > 0) and (cur / limit) or 0
	if ratio >= 0.68 then return "unhinged" end
	if ratio >= 0.34 then return "tipsy" end
	return "calm"
end

Data.DIALOG = {
	lobbyGreet = {
		"Step inside the lantern light, traveler. Care to test your luck with three shrine elixirs before heading back to the ward?",
		"The purification rites can wait a moment. Three cups, a handful of talismans — and a Reliquary Case if you outlast me.",
		"Nothing crosses the torii tonight. Sit with me, choose your elixir wisely, and let's see how steady your spirit really is.",
	},
	matchIntro = {
		shimokawa = {
			"A gentle elixir trial to warm the night. Stay below your spirit limit, and I'll unseal a Yomikawa Reliquary for you.",
			"Three glowing cups on the ritual mat. Simple enough, isn't it? Let's see whose aura overloads first.",
		},
		grimoire = {
			"Ooh, playing for the Onmyo Grimoire? Brave little survivor... I won't brew these gently this time.",
			"Four thousand yen offered on the lacquer. Outlast me, and the forbidden grimoire opens just for you.",
		},
		spiritum = {
			"Spiritum Elixir from the very first pour?! Hehe... oh, I like your nerve. Try not to overload too fast!",
			"The Cursed Onmyo Case sits on the shelf behind me. Survive my Level 9 shrine brew, and it's yours.",
		},
	},
	roundPour = {
		calm = {
			"Three fresh cups. One is sweeter than it looks... one carries heavy shrine energy.",
			"The incense settles. Choose whichever elixir cup calls your name.",
			"Poured to the brim. Use your talismans wisely — or trust your intuition.",
		},
		tipsy = {
			"Hehe~ fresh pour! Wait, which cup did I infuse strongest again? Let's find out together!",
			"Don't stare at the cups too hard~ pick one before the spirit mist hides them!",
			"Mm, that sakura steam is sparkling... your turn! Or are you shy to reach out?",
		},
		unhinged = {
			"AhaHAHA! Three MORE! The lantern aura's swirling so fast — come on, sip with me!!",
			"One of these is pure Black Well essence~ go ahead, pick it, PICK IT!",
			"Everything's glowing neon pink... hehe, don't you dare cool down with Frost Prism now!!",
		},
	},
	playerDrinkLow = {
		calm = {
			"Light as spring rain. Lucky draw.",
			"Only a whisper of sakura dew. Your spirit is still steady.",
			"Hmph. Barely even warmed your aura.",
		},
		tipsy = {
			"Aw, a tiny one? You're no fun~ let me try the next!",
			"Safe for now! Hehe, my turn to tempt fate~",
		},
		unhinged = {
			"Tch — ONLY THAT MUCH?! Come on, the heavy elixirs are still sitting right there!",
			"You dodged it! Haha, alright, watch THIS!",
		},
	},
	playerDrinkHigh = {
		calm = {
			"Ooh... that one had Black Well essence at the bottom. Still steady?",
			"Careful now. Your spirit meter is glowing bright from over here.",
		},
		tipsy = {
			"Oooooh! Look at that spark — that kitsune tea had a real kick, didn't it?!",
			"Hehehe~ lanterns spinning yet? Hold onto your seat!",
		},
		unhinged = {
			"YES!! THAT'S THE STRONG BREW!! Feel that spirit surge yet?! HAHAHA!",
			"Ohhh, straight to your aura!! One more like that and this round is mine~",
		},
	},
	playerDrinkSpiritum = {
		calm = {
			"Level-9 Spiritum Elixir... stars above, you actually finished the whole cup!",
		},
		tipsy = {
			"SPIRITUM!! Oh my goodness — your eyes just lit up like lanterns!!",
		},
		unhinged = {
			"BWAHAHAHA!! LEVEL NINE SPIRITUM IN ONE GO!! HOW ARE YOU STILL SITTING UPRIGHT?!",
		},
	},
	keeperDrinkLow = {
		calm = {
			"Mild. Like temple matcha on a cool morning.",
			"Mm. Barely a ripple. Your turn, challenger.",
		},
		tipsy = {
			"Whew~ safe! Thought that one was gonna make my ears spin!",
			"Hehe, just a gentle dew~ you're up!",
		},
		unhinged = {
			"Hah! Still standing! Still grinning! Your turn, survivor!!",
			"Oh thank the kami, that was tiny— I mean, HA! MY AURA IS UNBREAKABLE!",
		},
	},
	keeperDrinkHigh = {
		calm = {
			"...Kgh! Goodness, I brewed that elixir stronger than I meant to.",
			"Whoa... spicy. Very spicy. Give me half a second.",
		},
		tipsy = {
			"Ack—!! Whoa, okay, that lantern just turned into TWO lanterns... hehe~",
			"Nngh! That zinged!! Stop smirking at me!!",
		},
		unhinged = {
			"GAAAH—!! MY BELLS ARE RINGING!! Hehehe... oh no, oh THAT WAS HUGE!!",
			"W-whoa!! The mat's floating!! Don't touch the table, I'm totally fine!!",
		},
	},
	keeperDrinkSpiritum = {
		calm = {
			"Ngh— SPIRITUM?! Why did I even uncork that decanter tonight...!",
		},
		tipsy = {
			"ACK!! LEVEL NINE?! Everything just turned starry violet—!!",
		},
		unhinged = {
			"WHOAHAHAHA!! SPIRITUM STRAIGHT TO MY CHAKRA!! I CAN HEAR EVERY WIND CHIME IN YOMIKAWA!!",
		},
	},
	cardIcePick = {
		calm = { "Clever. A soothing frost lotus to calm the spirit haze." },
		tipsy = { "Hey! Cooling off mid-round with Frost Prism? Sneaky~!" },
		unhinged = { "NO FAIR!! Why do YOU get cool frost crystals while my aura's sparkling like fireworks?!" },
	},
	cardSpiritSight = {
		calm = { "Peeking through the ofuda seal... the kami allow it, once." },
		tipsy = { "Ooh, peeking at my elixirs? Tell me what you saw~ no? Fine!" },
		unhinged = { "PEEKING?! Hehe, knowing which cup is overloaded only makes it more thrilling!" },
	},
	cardSleightSwap = {
		calm = { "Quick hands. Wait... which cup did you slide?" },
		tipsy = { "H-hey!! Stop shuffling them, I already forgot which was which!!" },
		unhinged = { "WAIT STOP SWAPPING THEM— the whole parlor's ALREADY sparkling!!" },
	},
	cardDoublePour = {
		calm = { "Doubling the elixir's charge? Bold gamble — hope you don't end up sipping it." },
		tipsy = { "DOUBLE?! Oh, you mischievous little thing... now THAT'S exciting!" },
		unhinged = { "YES!! DOUBLE IT!! MAKE IT GLOW!! LET'S SEE WHO OVERCHARGES FIRST!!" },
	},
	cardKeepersToast = {
		calm = { "Offering that cup to me? ...Very well. To the Sanctuary." },
		tipsy = { "W-wait, THAT one?! You're offering it to ME?! Mean!!" },
		unhinged = { "OH YOU LITTLE TRICKSTER— FINE! ONE BIG SIP THEN!!" },
	},
	cardSacredSalt = {
		calm = { "A sacred crystal ward on your seat. Smart — it halves the next surge." },
		tipsy = { "Putting up a purification ward? Playing it safe, hmm?" },
		unhinged = { "Even a crystal ward will tremble if I pour Spiritum next~ hehe!" },
	},
	keeperUsesCard = {
		IcePick = {
			"Allow me to cool my aura for a moment...",
			"Hehe, my turn for a Frost Prism! Ahh~ crisp and clear!",
		},
		DoublePour = {
			"Let's make this cup a little more... energetic.",
			"Oops~ my teapot slipped and doubled that elixir! Hehe!",
		},
		SacredSalt = {
			"A sacred crystal ward for myself. Only fair.",
			"Gotta shield my poor spirit meter somehow~!",
		},
	},
	ruleOffer = {
		Spiritum = {
			"Wait a second... I've got something FUN under the counter. Level 9 Spiritum Elixir. Say yes — or offer yen to keep it sealed!",
		},
		HeavyCup = {
			"These brews feel too gentle. Let's add +1 spirit potency to every cup from here on out, hmm?",
		},
		ThinBlood = {
			"Let's raise the tension — shrink both our Spirit Limits by 2! One big cup ends it all. Deal?",
		},
		BlindPour = {
			"Let's play by intuition — sealed cups, extra talismans every round. Accept my rule?",
		},
	},
	ruleAccepted = {
		"Hehehe~ THAT'S the spirit!! Ring the shrine bell — new rules are live!",
		"Oh, you actually accepted?! You're going to make tonight's trial unforgettable!",
	},
	ruleRefused = {
		"Playing it cautious, hm? Fine, I'll accept your shrine offering and keep it sealed... for now.",
		"Aww, careful challenger! At least your yen chimes nicely.",
	},
	playerWin = {
		"Whoa... okay, okay, I yield! Too many sparkles... here — take your Reliquary Case, you earned it~",
		"Nngh... you actually outlasted me at my own shrine counter! Fine, unseal your prize while I catch my breath...",
		"Phew— I'm overcharged! You've got an iron spirit, traveler. Here's your gacha chest — don't gloat too loud!",
	},
	keeperWin = {
		"Careful now — your spirit gauge maxed out! Rest by the lanterns and try again whenever you're ready~",
		"Hehehe~ another challenger overcharged! Catch your breath and rematch me for the Reliquary!",
		"Oh dear, right past your limit! Don't worry, the Shrine restores you right away. Ready for another trial?",
	},
}

function Data.pick(list)
	if type(list) ~= "table" or #list == 0 then return "..." end
	return list[math.random(1, #list)]
end

function Data.pickMood(group, mood)
	local g = Data.DIALOG[group]
	if not g then return "..." end
	if g[mood] then return Data.pick(g[mood]) end
	if g.calm then return Data.pick(g.calm) end
	return Data.pick(g)
end

return Data
