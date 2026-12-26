--!nocheck
-- HighwayLoop (ReplicatedStorage.HorrorGame.Modules, Dec 24 2026)
-- The Highway is a time loop: wake up in the destroyed convoy, drive, help people, reach the tunnel, wake up again.
-- What you fixed stays fixed, everything else starts over. Six people helped = the way out opens.
-- This table says what every loop looks like. ON = false brings the old 360 km road back.
local L = {}
L.ON = true

-- one line per loop: chunks (240 studs each, about 3.5 s at normal speed), what stands where (odd chunks), and km = which
-- part of the old road it looks and fights like (HighwayConfig.BIOMES). Alex, Dec 24: 15-30 minutes of driving in a run.
-- cycle = day, dusk and night take turns; next / after = one change; neither = the hour never moves
local FULL = { [13] = "GasStation", [45] = "Koban", [85] = "Konbini", [125] = "Clinic", [161] = "Shrine", [205] = "Union" }
L.LOOPS = {
	{ chunks = 64, stops = { [13] = "GasStation", [45] = "Konbini" }, km = 3, phase = "Day" },
	{ chunks = 160, stops = { [13] = "GasStation", [45] = "Koban", [85] = "Konbini", [125] = "Clinic" }, km = 5, phase = "Dusk", next = "Night", after = 330 },
	{ chunks = 240, stops = FULL, km = 44, phase = "Day", cycle = true },
	{ chunks = 240, stops = FULL, ambush = 185, boss = "Shogun", km = 96, phase = "Dusk", cycle = true },
	{ chunks = 240, stops = FULL, ambush = 185, km = 156, phase = "Night", cycle = true },
	{ chunks = 240, stops = FULL, ambush = 185, boss = "Tengu", km = 216, phase = "Dusk", cycle = true },
	{ chunks = 240, stops = FULL, ambush = 185, km = 270, phase = "BloodMoon" },
	{ chunks = 240, stops = FULL, ambush = 185, boss = "Shogun", km = 280, phase = "BloodMoon" },
}
-- what may stand between the six: places to search. The six keep their own kind of place for themselves
L.PLACES = { Konbini = 4, GasStation = 4, ServiceArea = 3, Motel = 3, MilitaryPost = 3, DeadTown = 2 }
function L.on()
	return L.ON and workspace:GetAttribute("Loop_Off") ~= true
end
function L.layout(n)
	return L.LOOPS[math.clamp(n, 1, #L.LOOPS)]
end
function L.current()
	return tonumber(workspace:GetAttribute("Loop_N")) or 1
end
function L.lootMult(n)
	return 1 + (math.max(1, n or L.current()) - 1) * 0.25
end

-- the six, in the order of the road. title = what you see on the screen when you are near
L.PEOPLE = {
	{ id = "kenta", name = "KENTA", call = "Kenta", stop = "GasStation" },
	{ id = "taka", name = "TAKAHASHI", call = "Takahashi", stop = "Koban" },
	{ id = "yuki", name = "YUKI", call = "Yuki", stop = "Konbini" },
	{ id = "mori", name = "DR. MORI", call = "Dr. Mori", stop = "Clinic" },
	{ id = "shrine", name = "THE SHRINE", call = "the shrine", stop = "Shrine" },
	{ id = "union", name = "THE UNION", call = "the Union soldiers", stop = "Union" },
}
-- what the next loop's card says about each of them
L.NEWS = {
	kenta = { yes = "Kenta is alive. He is waiting at the wreck.", no = "Kenta is under the car again." },
	taka = { yes = "The police box still stands.", no = "Nobody helped Takahashi." },
	yuki = { yes = "Yuki opened the shop.", no = "Yuki is still locked in." },
	mori = { yes = "Dr. Mori has her medicine.", no = "Dr. Mori ran out of medicine." },
	shrine = { yes = "The lamps on the road are lit.", no = "The shrine is dark." },
	union = { yes = "The Union remembers you.", fight = "The Union remembers what you did.", no = "Soldiers are standing on the road." },
}
-- the big signs over the road: the same road, a little more wrong every time
L.SIGNS = {
	{ "東京 TOKYO   360 km", "トンネル TUNNEL   %.1f km" },
	{ "東京 TOKYO   360 km", "トンネル TUNNEL   %.1f km" },
	{ "東京 TOKYO   360 km", "TURN AROUND" },
	{ "東京 TOKYO   361 km", "YOU WERE HERE" },
	{ "下川 SHIMOKAWA   0 km", "YOU WERE HERE" },
	{ "帰れない", "THERE IS NO TOKYO" },
}
function L.sign(n, kmLeft)
	local s = L.SIGNS[math.clamp(n, 1, #L.SIGNS)]
	return s[1], s[2]:format(kmLeft)
end
-- first words on the title card
L.OPEN = {
	"You are alive. Nobody else is here.",
	"This is where you started.",
	"The people are back. So are the dead.",
	"They are waiting for you now.",
	"It gets darker every time.",
	"How many times is it now?",
}
function L.opening(n) return L.OPEN[math.clamp(n, 1, #L.OPEN)] end
return L
