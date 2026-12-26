--!nocheck
-- RoadEndings (ReplicatedStorage.HorrorGame.Modules, Dec 24 2026): the six ways the Highway can end (Alex, Dec 24).
-- HighwayLoopServer decides, HighwayLoopClient shows it (ScreenKit), WardSecretsService lists them under FILES.
-- Saved in prof.ext.ends = { [id] = times }.
local E = {}
E.ORDER = { "true", "good", "neutral", "bad", "nuclear", "secret" }
E.RESETS = 9 -- this many times in a row, straight away, with every file read
E.DEF = {
	["true"] = { kind = "TRUE ENDING", title = "THE ROAD ENDS", img = 103902807037276, first = 10000,
		lines = { "The fire is still burning behind you.", "All of them walked out of the tunnel with you.", "It is the fourth of November. Nobody has ever seen that date on this road." },
		hint = "Six people are waiting on that road. All six, and then the fire." },
	good = { kind = "GOOD ENDING", title = "TOKOYO", img = 112943482663100, first = 5000,
		lines = { "The gate was open. They had your name on a list.", "There was hot food and a bed. Nobody asked about the road.", "At five in the morning you heard five trucks leave." },
		hint = "The marines by the last tunnel know a pilot." },
	neutral = { kind = "COMRADE ENDING", title = "THE GREY COAT", poster = 120208256632778, first = 5000,
		lines = { "Petrov gave you a grey coat and half of his bread.", "The road still starts over every morning.", "You are not alone on it any more." },
		hint = "Put the gun away. Come back to them the next time." },
	bad = { kind = "BAD ENDING", title = "ON SCHEDULE", img = 136166410317002, first = 1000,
		lines = { "You stopped counting.", "The radio says you are on schedule.", "It is the third of November, fourteen minutes past five." },
		hint = "The road is patient. It asks eight times." },
	nuclear = { kind = "NUCLEAR ENDING", title = "DIRECTIVE ZERO", poster = 82106587378810, first = 5000,
		lines = { "The black water got out.", "Severograd kept its word.", "There is no road now. There is nothing left to start over." },
		hint = "The Union has orders. Read them, then do the opposite." },
	secret = { kind = "SECRET ENDING", title = "NINE KNOTS", poster = 112694007060811, first = 15000,
		lines = { "The road had nothing left to wake you up with.", "You opened your eyes in the Sanctuary. The five trucks were still parked outside.", "Nobody had left yet." },
		hint = "Read everything. Then stop driving." },
}
return E
