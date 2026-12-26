-- WardSecretsData (server only)
--
-- Content for the ward's secrets: readable files, combination safes and the
-- keys that open locked lockers. It lives in ServerStorage so the safe codes
-- and file texts can't be read out of the client; WardSecretsService sends
-- each player only the files they have actually found.
--
-- The props themselves are in Workspace.WardSecrets (Files / Safes) and the
-- locked lockers in Workspace.LootContainers (RequiresKey attribute). They
-- can be moved freely in Studio - nothing here depends on their position.
--
-- File fields
--   id, title, category  shown in the reader and the FILES tab
--   style               "typed" | "hand" | "marker"  (font of the paper copy)
--   header              letterhead line on the paper copy (optional)
--   body                paragraphs separated by a blank line

local Data = {}

Data.Categories = {
	"Yomikawa Ward Office", "SDF 34th Regiment", "Hoshizora Relay Room",
	"Yomikawa General Clinic", "Yomikawa Police", "Personal",
}

Data.Files = {
	{
		id = "EvacOrder", category = "Yomikawa Ward Office", style = "typed",
		title = "Evacuation Order No. 7",
		header = "YOMIKAWA WARD OFFICE  -  EMERGENCY NOTICE",
		body = [[To all residents of Yomikawa Ward:

Following the incident at Yomikawa General Clinic, the ward has been sealed by order of the Prefectural Governor. All roads out of the ward are closed. Do not attempt to leave on foot.

Evacuation will take place from two points only:
- The roof of Yomikawa General Hospital (HELICOPTER)
- The army gate at the west end of Hoshizora Street (TRUCKS)

Go there ONLY when the evacuation signal is given.

Until then, stay indoors and lock your doors. Do not open them for anyone who will not speak to you.

Above all, KEEP QUIET. Do not use car horns, alarms or firearms. The afflicted are drawn to noise.

- Disaster Response Division]],
	},
	{
		id = "NoiseMemo", category = "SDF 34th Regiment", style = "typed",
		title = "Memo: Noise Discipline",
		header = "SDF 34th INF. REGT.  -  RESTRICTED",
		body = [[ALL SECTIONS - EFFECTIVE IMMEDIATELY

1. The infected respond to sound, not light. A single rifle shot turns every one of them within several hundred meters toward the shooter. Sustained fire draws them in groups. Expect a horde within minutes.

2. Engage single targets with bayonet, entrenching tool or by hand wherever possible. A firm kick to a staggered infected will put it on the ground.

3. Headshots. Center mass does not stop them.

4. Personnel separated from their section make for the west gate or the hospital roof and hold until extraction. Aircraft and vehicles will not wait.

5. The armory cabinet stays LOCKED. Sgt. Mori holds the only key.

- Capt. H. Arai, 2nd Company]],
	},
	{
		id = "MoriNote", category = "SDF 34th Regiment", style = "marker",
		title = "Note with a Key",
		body = [["ARMORY KEY.
Hang on to it this time.
- Mori"

A key is taped to the back of the note.]],
	},
	{
		id = "RelayLog", category = "Hoshizora Relay Room", style = "typed",
		title = "Relay Operator's Log",
		header = "HOSHIZORA VISION  -  RELAY LOG",
		body = [[21:05 - Emergency broadcast loop running on all channels. Ward office says keep it going all night.

22:30 - Helicopters overhead. The military is landing on the hospital roof. Told them our generator is good for twelve hours.

23:10 - Screaming from the street. A lot of it. Shutting the doors.

23:41 - They're at the arcade doors. The generator noise is bringing them in. Can't shut it off without killing the broadcast.

23:58 - Locked the spare revolver and the cash box in the relay safe. Kenji, if you find this: the combination is the three relay channels, in the order we rotate them. Left, right, left. The duty roster has them - you left it at the school again.

00:20 -]],
	},
	{
		id = "DutyRoster", category = "Hoshizora Relay Room", style = "typed",
		title = "Relay Duty Roster",
		header = "HOSHIZORA RELAY ROOM  -  NOVEMBER ROTATION",
		body = [[NIGHT SHIFT (rotate in this order, do not skip)

1st rotation ..... CH 08 ..... Watanabe
2nd rotation ..... CH 21 ..... Kenji
3rd rotation ..... CH 33 ..... Ono

Generator check every two hours. Log every channel change.

(A sticky note in different handwriting:)
Kenji - third time you've left the roster at the school. Next time it goes in the safe with everything else. - W.]],
	},
	{
		id = "ClinicLog", category = "Yomikawa General Clinic", style = "typed",
		title = "Triage Log",
		header = "YOMIKAWA GENERAL CLINIC  -  TRIAGE",
		body = [[Nov. 1, 16:20 - Male, 40s. Bite wound, left forearm. Says a customer bit him. Cleaned and dressed. Fever 38.9.

Nov. 1, 19:45 - Same patient back. Fever 40.2. Pupils unresponsive. Very aggressive. Sedated.

Nov. 1, 21:10 - Six more bite cases, all with fever. Dr. Ishida says green herb poultices slowed it in two of them. Slowed, not stopped.

Nov. 1, 23:30 - The patient in bed 3 stopped breathing. Ten minutes later he sat up.

We are locking the ward doors. If you find this, don't come in. Take what's in the cabinets and go.]],
	},
	{
		id = "PatrolNotebook", category = "Yomikawa Police", style = "hand",
		title = "Officer Sato's Notebook",
		body = [[Nov. 2

Locked the evidence locker at the station before I left. The revolver we took off the Kurogane boys is still in there, with a box of .44s. Couldn't carry it and the radio both.

I've got the locker key on me. If I don't make it back, it's here with this book. Whoever finds it: the station is on Hoshizora Street, west of the crossing. Use it. Better you than them.

Dispatch stopped answering at 23:00.

- Sato]],
	},
	{
		id = "ShopNote", category = "Personal", style = "hand",
		title = "Shopkeeper's Note",
		body = [[Hana,

If you're reading this, I didn't make it back from the clinic. Don't cry. Listen.

The day's takings and the medicine are in the safe behind the counter. Same combination as always - the day we opened the shop. You remember the party. The 3rd of December, '27.

Left to the month. Right to the day. Left to the year.

Take everything and go up to the shrine. Don't open the shutter for anyone, not even if they sound like me.

- Dad]],
	},
	{
		id = "DiaryPage", category = "Personal", style = "hand",
		title = "Torn Diary Page",
		body = [[Nov. 2

Mika and I were in the park when the sirens started. Everyone ran toward the sound to see what was happening.

So did they.

There was a man by the fountain who kept walking into the fence, over and over. When the siren stopped he just stood there. Then a car alarm went off on Hoshizora Street and he turned his whole body toward it and started walking. Not running. Walking. And the others followed him.

We hid under the benches until dark. I don't know where Mika went. I'm going to the shrine. Grandma always said nothing bad crosses the torii.]],
	},
	{
		id = "ShrineDiary", category = "Personal", style = "hand",
		title = "Shrine Keeper's Diary",
		body = [[The old people say the castle quarter was built around the shrine, not the other way round. I never believed them.

Tonight I believe them.

They came up the hill road after the sirens. Dozens. They stopped at the torii and not one of them crossed. They stood there swaying until the bell was rung, then turned and walked back down toward the noise of the city.

I have opened the shrine grounds to anyone who can reach them. There is food, a stash chest, and an old vending machine that somehow still works. If you are out in the ward, come to the Sanctuary. Rest. Then go back out and bring others.]],
	},
}

-- Combination safes. combo = { {direction, number}, ... } on a 0-39 dial.
-- items go straight into the player's inventory (dropped at the safe if full).
Data.Safes = {
	ShopSafe = {
		label = "Shop Safe",
		combo = { { "L", 12 }, { "R", 3 }, { "L", 27 } },
		yen = 800,
		items = { { "HealthInjector", 1 }, { "Ammo9mm", 24 } },
	},
	RelaySafe = {
		label = "Relay Safe",
		combo = { { "L", 8 }, { "R", 21 }, { "L", 33 } },
		yen = 1500,
		items = { { "Magnum44", 1 }, { "Ammo44", 6 } },
	},
}

-- Keys for the locked lockers: where the key turns up (on which file prop)
-- while a locker that needs it (LootContainers, RequiresKey = id) is locked.
Data.Keys = {
	ArmoryKey = { file = "MoriNote" },
	PoliceKey = { file = "PatrolNotebook" },
}

-- the notes on the looping Highway (RoadFiles) belong to the same collection
do
	local m = script.Parent:FindFirstChild("RoadFiles")
	local ok, R = pcall(function() return m and require(m) end)
	if ok and R then
		for _, c in ipairs(R.CATS) do table.insert(Data.Categories, c) end
		for _, f in ipairs(R.Files) do table.insert(Data.Files, f) end
	end
end
return Data

-- (road 1) Dec 24 2026: the Highway's notes and endings
