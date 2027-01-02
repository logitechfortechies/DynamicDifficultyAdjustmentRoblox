--!nocheck
-- Lore (ReplicatedStorage.HorrorGame.Modules, Dec 25 2026): what the LORE page of the main menu says. Words only; LoreBook draws it.
-- Entry: name, line (typed, under the name), body, and one picture: wide = a photo, tall = a poster, emblem = a nation of Emblems.
-- flag = a nation of Emblems.FLAG: its flag and the emblems of its branches instead of the one emblem.   facts = { { "SIDE", "Iron Pact" }, ... }   need = { "FilesFound" | "RoadFiles", how many, "how to open it" } keeps it shut until then.
-- Never write what the first Highway loop hides, or who opened the well, in an entry without a need.
local L = {}
-- the world map (Tools\\world_map): 3 x 2 pieces, and one small picture of all of it. at = middle (0-1) and how close, for the WorldMap screen
L.MAP = { small = 107276101866253, tiles = { 131455840642862, 85522081949822, 98905676732543, 70702956453315, 115973508295605, 132960557743060 } }
L.WORLD = {
	{ name = "The World", at = { 0.5, 0.5, 1 }, line = "Redrawn every week.", body = "Three superpowers. Everybody else lives between them." },
	{ name = "The Union", key = "Union", side = "Iron Pact", power = "Superpower", pips = 3, capital = "Mosscowgrad", at = { 0.265, 0.13, 2.05 }, body = "The biggest country there is, from the western lands to the eastern sea. In one night it crossed that sea." },
	{ name = "Dragon Nation", key = "Dragon", side = "Iron Pact", power = "Superpower", pips = 3, capital = "Longdu", at = { 0.30, 0.255, 2.7 }, body = "More people than anybody. Its ships leave from Eastern Port and go where the Union goes." },
	{ name = "Great Nation", key = "Great", side = "Iron Pact", power = "Minor power", pips = 1, capital = "Đế Đô", at = { 0.30, 0.39, 3.7 }, body = "Small, and very hard to beat at home. It signed the Pact and stayed out of the invasion." },
	{ name = "The Federation", key = "Federation", side = "Pacific Coalition", power = "Superpower", pips = 3, capital = "New City DC", at = { 0.80, 0.20, 2.1 }, body = "It holds its whole side of the ocean, and took the land south of it too. Its marines sail from West Harbour." },
	{ name = "Sakura Country", key = "Sakura", side = "Pacific Coalition", power = "Regional power", pips = 2, capital = "Tokoyo", at = { 0.694, 0.58, 2.45 }, body = "The strongest of the small ones. The Union is in the north, and Yomikawa is under the black water. Route 121 is the only road out." },
	{ name = "Jade Island", key = "Jade", side = "Pacific Coalition", power = "Minor power", pips = 1, capital = "Yucheng", at = { 0.40, 0.365, 3.7 }, body = "One island between two bigger neighbours. It has the best radios in the world." },
}
L.TABS = {
	{ name = "THE WAR", list = {
		{ name = "The World", line = "Redrawn every week. Look at the date before you believe it.", wide = L.MAP.small, map = true, body = [[There are three superpowers: the Union, the Dragon Nation and the Federation. Two of them are on the same side.

Sakura Country is a regional power, and it lies between them. The Great Nation and Jade Island are small. They live next to bigger neighbours and they watch the map more than anybody.]] },
		{ name = "Two Sides", line = "They crossed the sea in one night.", wide = 114683579052225, body = [[On one side is the Iron Pact: the Union, the Dragon Nation and the Great Nation. On the other is the Pacific Coalition: Sakura Country, the Federation and Jade Island.

They have been rivals for as long as anybody can remember. This autumn the Union sent its marines across the sea. They landed in the north of Sakura Country, and the Dragon Nation came with them.]] },
		{ name = "The Iron Pact", line = "Three names on one paper.", tall = 120208256632778, body = [[The Union leads it. The Dragon Nation fights next to it.

The Great Nation signed it too, but it did not come. Its promise is only to defend the Union if somebody attacks the Union at home. Nobody has.

So two of the three are here, a long way from home, on a road with no front line any more.]] },
		{ name = "The Pacific Coalition", line = "Printed the day the marines landed.", tall = 105651809913500, body = [[Sakura Country asked for help, and help came. The Federation sent its marines. Jade Island sent its aircrews.

They came to stop an army. Nobody told them what else was in the north.]] },
		{ name = "Four Days", line = "By morning this was on every wall in the north.", tall = 107387560792316, body = [[31 OCTOBER
The northern line breaks. That night black water comes up under Yomikawa castle.

1 NOVEMBER
16:20. A man with a bite walks into the clinic. At 23:30 the patient in bed 3 dies. Then he sits up.

2 NOVEMBER
Sirens. The town is closed. At 23:41 the dead reach the gate of the radio station.

3 NOVEMBER
02:40. 3rd Platoon stops answering. At 05:00 a convoy leaves for the capital.]] },
	} },
	{ name = "THE NATIONS", list = {
		{ name = "Sakura Country", line = "Their home. Their streets.", flag = "Sakura", emblem = "Sakura", facts = { { "STATE", "Republic" }, { "SIDE", "Pacific Coalition" }, { "ARMY", "Sakura Defense Force" }, { "POWER", "Regional power" }, { "CAPITAL", "Tokoyo" } }, body = [[The war came to them. The Union landed in the north, and the Defense Force has been falling back ever since.

The 34th Regiment was sent to hold Yomikawa. Half of them had never held a rifle before. The ones who are left hold the Sanctuary.]] },
		{ name = "The Federation", line = "Marines from across the sea. They came to help.", flag = "Federation", emblem = "Federation", facts = { { "STATE", "Republic" }, { "SIDE", "Pacific Coalition" }, { "ARMY", "Federation Marines" }, { "POWER", "Superpower" }, { "CAPITAL", "New City DC" } }, body = [[An old friend of Sakura Country, from the other side of the ocean. The beach took their marines nine hours.

They have the best supplies of anybody here. They hold the checkpoints on the highway and the wall in front of the capital.]] },
		{ name = "The Union", line = "They think they came to save the north.", flag = "Union", emblem = "Union", facts = { { "STATE", "Socialist state" }, { "SIDE", "Iron Pact" }, { "ARMY", "Naval Infantry" }, { "POWER", "Superpower" }, { "CAPITAL", "Mosscowgrad" } }, body = [[They started it. Their marines crossed the sea in one night and broke the northern line.

Then the dead got up on both sides of it. Now there is no line, and the radio only says one thing. The ones who are still alive want to go home. Some of them will share their bread with you. Some of them will shoot.]] },
		{ name = "Dragon Nation", line = "Nobody asked them to come.", flag = "Dragon", emblem = "Dragon", facts = { { "STATE", "Totalist state" }, { "SIDE", "Iron Pact" }, { "ARMY", "Expeditionary Force" }, { "POWER", "Superpower" }, { "CAPITAL", "Longdu" } }, body = [[They fight next to the Union: fast troops, long marches, their own supplies dropped from the sky.

Their orders were to win a war in the north. Nobody has sent them new ones.]] },
		{ name = "Great Nation", line = "They did not come to invade. They came to keep a promise.", flag = "Great", emblem = "Great", facts = { { "STATE", "Socialist state" }, { "SIDE", "Iron Pact" }, { "ARMY", "Great Nation Commandos" }, { "POWER", "Minor power" }, { "CAPITAL", "Đế Đô" } }, body = [[In their own language, Đại Quốc. They are in the Iron Pact, but they took no part in the invasion. They fight only if the Union itself is attacked.

Many of their people worked in the north before the war, as mechanics and builders. The commandos you meet came to bring them home.]] },
		{ name = "Jade Island", line = "A small island with good machines and long nights.", flag = "Jade", emblem = "Jade", facts = { { "STATE", "Democracy" }, { "SIDE", "Pacific Coalition" }, { "ARMY", "Jade Island Aircrews" }, { "POWER", "Minor power" }, { "CAPITAL", "Yucheng" } }, body = [[Small, careful, and never without a radio. Its aircrews were sent north when the war began.

Then something started to talk on the emergency channel, and they could not find the ground any more.]] },
		{ name = "The Noobians", line = "The first people of the valley. Not one of them is a soldier.", emblem = "Yomikawa", facts = { { "STATE", "None" }, { "SIDE", "Their own" }, { "ARMY", "Also none" } }, body = [[They were in this valley before the castle, before the road and before the first map. Yellow hands, blue shirts, green trousers. Nobody remembers who started it, and nobody has ever changed it.

They build things. They fall off them. They get up again.

Two hundred years ago they found what sleeps under the hill, and they were the only ones clever enough to leave it alone.

The soldiers call them noobs, because they had never held a gun. They liked it. They kept it.]] },
	} },
	{ name = "THE CURSE", list = {
		{ name = "Kegare", line = "It was in the water first.", tall = 119820671210352, body = [[The black water inside the dead. The army calls it Kegare, which means something unclean.

It does not ask what uniform you wear. Medicine slows it down. Only the shrine can take it out of a body, and what is left can be written on paper and used. That is what your spells are.]] },
		{ name = "The Bite", line = "You have about six hours. Most people lie about it.", tall = 71684895655740, body = [[It travels in a bite, like a sickness. First you are thirsty. Then you are cold. Then you are very polite, and then you are not there.

Green herb gives you time. Use it.]] },
		{ name = "The Dead", line = "The warning came two days too late.", tall = 94535015255824, body = [[They were clerks, nurses, police, soldiers from every side. They still try to do what they did every day.

They hunt by sound, not by light. A shot brings all of them. Kick one down and finish it on the ground, and nobody else will hear.]] },
		{ name = "Know Your Friends", line = "A notice from the first week. Signed: Capt. H. Arai.", emblem = "Sakura", body = [["If something moves sluggish and broken, it's not your friend."

The living bend. Watch the elbows, the knees, the hands. The dead forget how. They wear our uniforms and our faces, but they do not move like us.

Do not call out a name. Do not wait for an answer.

Written underneath, in pencil: Whoever wrote this never met a runner.]] },
		{ name = "Signal 121", line = "If it knows your name, turn it off.", tall = 72290752296345, body = [[121.5 is the emergency channel. Every army listens to it. Since the first night, something else is on it.

It is loudest before they come. It learns voices, and it starts with your family.]] },
		{ name = "The Warning", line = "Two hundred years old.", emblem = "Yomikawa", need = { "FilesFound", 3, "Find 3 files in the Ward." }, body = [[Two hundred years ago a sickness came to this valley. The Noobians did not kill it. They said it was a visitor that had been treated badly.

They gave it a place to sleep, in a stone, at the bottom of a well. They put a ring of stakes around it and painted them yellow, blue and green, so that nobody could say he had not seen it. They asked everybody who came after them for one thing only.

Leave the stone where it is.]] },
		{ name = "The Well", line = "It was not an accident.", wide = 115262813170876, need = { "FilesFound", 6, "Find 6 files in the Ward." }, body = [[The signs said they were building a shopping street under Hoshizora. They were digging to the well.

The north was lost, and High Command wanted something that would stop the Union. On 31 October they broke the stone on purpose.

It did stop the Union. Then it kept going.]] },
	} },
	{ name = "PLACES", list = {
		{ name = "Yomikawa", line = "The river you see at night.", wide = 138061105390326, body = [[A castle town in the north. A river, an old bridge, a clinic, a shopping street and a hill with a shrine on it.

The army closed it on 2 November. There are still people inside. That is why you keep going back down.]] },
		{ name = "The Sanctuary", line = "Nothing crosses the torii.", wide = 103902807037276, body = [[The shrine on the hill above the town. On the first night, people ran up the steps because their grandmothers had told them to.

The dead came after them and stopped at the red gate. They have never come past it. The keeper opened the grounds to everybody, and the army moved in next door.]] },
		{ name = "The Road to Tokoyo", line = "360 kilometres. Nobody has come back.", wide = 112943482663100, body = [[One highway goes from Yomikawa to the capital. At the end of it is Bay Barrier Zero, the last wall in front of Tokoyo.

Convoys leave the Sanctuary for it. On the radio, Command says that they are on schedule.]] },
		{ name = "Tunnel 7", line = "You have been here before.", wide = 136166410317002, need = { "RoadFiles", 6, "Find 6 notes on the Highway." }, body = [[In 1968 a stone lay across the north mouth of the tunnel, with a rope around it. The men from the village would not touch it. They said it kept the river on its own side.

The road builders moved it on 14 May. On 15 May the first car drove in at the north end. It came out at the north end.]] },
	} },
	{ name = "THE PEOPLE", list = {
		{ name = "The Last Noobian", line = "That is you.", emblem = "Yomikawa", body = [[There is always one who goes back down when everybody else has stopped. The soldiers bet on how long it takes. The keeper does not bet.

It is not a rank and nobody gives it to you. It is only what they call the one who is still walking.]] },
		{ name = "Dr. Mori and Sgt. Mori", line = "A sister and a brother.", emblem = "Sakura", body = [[Dr. Ayako Mori runs the clinic. When bed 3 sat up, she locked the quarantine wing and stayed.

Her younger brother Daisuke is a sergeant in 3rd Platoon. At 02:40 on 3 November he was on the radio. At 02:41 he was not.]] },
		{ name = "Capt. Arai", line = "The rules on the wall are his.", emblem = "Sakura", body = [[2nd Company, 34th Regiment. He was the first one to write down that the dead follow sound and not light.

Most of the people who are alive here are alive because they read it.]] },
		{ name = "The Keeper", line = "Somebody going down, somebody coming up, and a stone.", emblem = "Yomikawa", body = [[A Noobian, like everybody in the family before. Looks after the shrine, as they always have. Takes the black water out of whatever you carry up, and teaches the old papers to anybody who wants to learn.

Asks one thing. Close the gate behind you.]] },
	} },
}
return L

-- (noobians 1) Jan 1 2027

-- (noobians 2) Jan 1 2027
