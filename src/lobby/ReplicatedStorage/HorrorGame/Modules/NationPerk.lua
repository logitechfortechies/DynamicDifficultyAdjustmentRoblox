--!nocheck
-- NationPerk (ReplicatedStorage.HorrorGame.Modules, Dec 25 2026): one perk for each nation (Alex, Dec 25 12:30).
-- All of them are worth about the same, so nobody picks a side for its perk. War mode reads the player's WarArmy; the nation
-- classes of the lobby set the player attribute Nation (Highway and Ward). Players only: soldiers fight without perks.
--   heal   health per second (War: near a place your side holds, 4 s after the last hit; elsewhere: 8 s after the last hit, up to 60%)
--   guard  part of the damage that comes back while comrades stand close (War: two, elsewhere: one)
--   cool   share of the waiting time of the class tools      sprint how much faster you run      reload share of the reload time
--   seen   share of the distance enemies notice you from     mark   share of the time a mark stays on you
-- line = the WAR mode, story = everywhere else
local N = {}
N.PERK = {
	Sakura     = { name = "HOME GROUND",          line = "Wounds close slowly near a place your side holds.", story = "Wounds close slowly when nobody hits you, up to 60% health.", heal = 3 },
	Union      = { name = "SHOULDER TO SHOULDER", line = "10% less damage with two comrades close by.", story = "10% less damage with a friend close by.", guard = 0.10, near = 22, mates = 2 },
	Federation = { name = "SUPPLY LINE",          line = "Class tools are ready 20% sooner.", cool = 0.8 },
	Dragon     = { name = "FORCED MARCH",         line = "You sprint 8% faster.", sprint = 1.08 },
	Great      = { name = "UNSEEN",               line = "Enemies notice you later. Marks on you fade twice as fast.", story = "Enemies notice you later.", seen = 0.75, mark = 0.5 },
	Jade       = { name = "SMART GEAR",           line = "You reload 12% faster.", reload = 0.88 },
	Yomikawa   = { name = "LOCAL KNOWLEDGE",      line = "Raid XP +10%.", xp = 1.1 },
}
local NONE = {}
function N.nation(p)
	if workspace:GetAttribute("MatchMode") == "War" then return p:GetAttribute("WarArmy") end
	return p:GetAttribute("Nation")
end
function N.of(p) return N.PERK[p and N.nation(p) or ""] or NONE end
function N.words(key) local k = N.PERK[key or ""] or NONE return k.name or "", k.story or k.line or "" end
return N
