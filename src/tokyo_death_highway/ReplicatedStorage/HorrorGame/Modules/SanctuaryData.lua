-- SanctuaryData (shared, Nov 21 2026): the survivors' camp in the shrine grounds, built up
-- with what players bring back from the ward. Read by WardSecretsService (CampRequest: build /
-- collect; the profile keeps camp levels, per-raid claims and survivor stats) and by the lobby
-- hub's SANCTUARY tab (LobbyHub). Costs are paid in yen plus materials, taken from what you
-- carry first and then from your stash.
--
-- Effects
--   Generator     extracting pays +10% yen per level; level N of any other station needs it at N
--   SupplyLocker  free ammo / materials once per raid, sent to your stash
--   MedTent       free herbs / an injector once per raid, sent to your stash
--   Radio         unlocks the emergency-band transmissions (story) in the hub
-- Player attributes published by WardSecretsService: Camp_<key> (level), CampReady_<key>
-- (true when a per-raid collection is waiting), Stat_Raids / Stat_Extracts / Stat_Deaths / Stat_Kills.

local S = {}

S.ORDER = { "Generator", "SupplyLocker", "MedTent", "Radio" }

S.STATIONS = {
	Generator = {
		name = "Generator", jp = "発電機",
		blurb = "A diesel generator the 2nd Company left at the gate. Light, heat, and a reason to come back up the hill.",
		levels = {
			{ yen = 1500, items = { Scrap = 3, GunPowder = 1 }, text = "Lamps on. Extracting pays 10% more yen." },
			{ yen = 4000, items = { Scrap = 6 }, text = "Steady power. Extracting pays 20% more. Every station can reach level 2." },
			{ yen = 9000, items = { Scrap = 10, GunPowder = 4 }, text = "Full power. Extracting pays 30% more. Every station can reach level 3." },
		},
	},
	SupplyLocker = {
		name = "Supply Locker", jp = "補給ロッカー",
		blurb = "A stockroom locker from the Hoshi Mart, refilled from the army's ration point whenever someone comes back alive.",
		levels = {
			{ yen = 1200, items = { Scrap = 2 }, text = "After every raid: 15 9mm rounds.",
			  give = { Ammo9mm = 15 } },
			{ yen = 3500, items = { Scrap = 4, GunPowder = 2 }, text = "After every raid: 15 9mm rounds, 2 Gun Powder and 2 Scrap.",
			  give = { Ammo9mm = 15, GunPowder = 2, Scrap = 2 } },
			{ yen = 7500, items = { Scrap = 6, GunPowder = 4 }, text = "After every raid: 30 9mm rounds, 6 shotgun shells, 3 Gun Powder and 3 Scrap.",
			  give = { Ammo9mm = 30, AmmoShotgun = 6, GunPowder = 3, Scrap = 3 } },
		},
	},
	MedTent = {
		name = "Med Tent", jp = "救護所",
		blurb = "A cot, a lamp and a cabinet with a padlock. Dr. Ishida keeps it stocked when she can.",
		levels = {
			{ yen = 1500, items = { GreenHerb = 1, Scrap = 1 }, text = "After every raid: 1 Green Herb.",
			  give = { GreenHerb = 1 } },
			{ yen = 4000, items = { GreenHerb = 2, Scrap = 3 }, text = "After every raid: 2 Green Herbs.",
			  give = { GreenHerb = 2 } },
			{ yen = 8500, items = { GreenHerb = 3, Scrap = 4, TaintedSpecimen = 1 }, text = "After every raid: 2 Green Herbs and a Health Injector.",
			  give = { GreenHerb = 2, HealthInjector = 1 } },
		},
	},
	Radio = {
		name = "Radio", jp = "無線機",
		blurb = "Officer Sato's koban set, wired to the bell tower for an aerial. Some nights it picks up more than it should.",
		levels = {
			{ yen = 2000, items = { Scrap = 2 }, text = "The emergency band: Yomikawa's last public broadcasts." },
			{ yen = 5000, items = { Scrap = 4, GunPowder = 1 }, text = "Army channels: northern front traffic, 2nd Company, and 3rd Platoon." },
			{ yen = 10000, items = { Scrap = 6, TaintedSpecimen = 1 }, text = "Classified Directive Zero — and whatever answered on 121.5." },
		},
	},
}

-- Radio transmissions, unlocked by Radio level (story; see STORY_BIBLE.md)
S.TRANSMISSIONS = {
	{ level = 1, band = "EMERGENCY BAND 121.5", time = "NOV 2 · 21:10",
	  text = "...this is the Yomikawa Ward Office. Residents are to stay indoors. Do not open your door to anyone with a fever. Do not attempt to restrain the sick..." },
	{ level = 1, band = "KAMIYAMA RELAY", time = "NOV 2 · 23:41",
	  text = "...they're at the gate. The generator, it's the generator, they can hear it - Kenji, cut the power, cut the -" },
	{ level = 1, band = "PREFECTURAL ORDER No. 7", time = "NOV 3 · 06:00",
	  text = "By order of the Governor, Yomikawa Ward in the Northern Province is sealed. Evacuation points: the helipad below the Kamiyama Broadcast Tower, and the SDF convoy marshalling area." },
	{ level = 1, band = "EMERGENCY BAND 121.5", time = "NOV 3 · LOOP",
	  text = "...if you can hear this, go up the hill. The shrine on Kamiyama. Nothing crosses the torii. If you can hear this, go up the hill..." },
	{ level = 2, band = "NORTHERN ARMY NET", time = "OCT 30 · 04:15",
	  text = "The northern line is folding. Union armor went straight through our coast. High Command says hold Yomikawa until the Hoshizora dig reaches the well." },
	{ level = 2, band = "2ND COMPANY NET", time = "NOV 3 · 01:12",
	  text = "Hotel Three, this is Kestrel Two. The LZ is hot. Our perimeter and the Union column went dark at the same time. Repeat, cannot set down. Holding over the tower." },
	{ level = 2, band = "3RD PLATOON", time = "NOV 3 · 02:31",
	  text = "Relay mast in sight. Sgt. Mori on point. The water in the drains is black. Not oil, not dirty. Black." },
	{ level = 2, band = "3RD PLATOON", time = "NOV 3 · 02:40",
	  text = "Contact - contact everywhere, our uniforms and Union ones both, they're coming up from under the - [the channel goes to static and stays there]" },
	{ level = 3, band = "DIRECTIVE ZERO", time = "OCT 31 · CLASSIFIED",
	  text = "...confirm seal breach beneath Yomikawa Castle. Two hundred years of containment lifted on High Command authority. Target: the Union landing force. God help us if it leaves the island." },
	{ level = 3, band = "NATIONAL RELAY", time = "NOV 14 · FINAL LOOP",
	  text = "To any surviving garrison: The Northern Province is lost. It crossed the strait and it is moving south, down the expressway toward Tokoyo. Seal every tunnel. Do not wait for orders." },
	{ level = 3, band = "121.5", time = "TIME UNKNOWN",
	  text = "...this is Daisuke. I'm under the castle. They opened the old well on purpose, Ayako. To stop the Union. It wasn't a tunnel accident. If you hear this, don't come looking." },
	{ level = 3, band = "121.5", time = "NOW",
	  text = "...we can hear your bell up there. You woke us to fight your war, and now the whole country belongs to the well. We always count the ones who come down..." },
}

S.EXTRACT_BONUS_PER_LEVEL = 0.10
S.STATS = { "Raids", "Extracts", "Deaths", "Kills" }

function S.station(key) return S.STATIONS[key] end

-- what building level `nextLevel` of `key` needs besides its cost (nil = nothing)
function S.requirement(key, nextLevel, gen)
	if key == "Generator" or nextLevel <= 1 then return nil end
	if (gen or 0) < nextLevel then return ("Generator level %d"):format(nextLevel) end
	return nil
end

function S.transmissionsFor(radioLevel)
	local out = {}
	for _, t in ipairs(S.TRANSMISSIONS) do
		if t.level <= (radioLevel or 0) then table.insert(out, t) end
	end
	return out
end

return S
