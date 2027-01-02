--!nocheck
-- EnemyTraits (ReplicatedStorage.HorrorGame.Modules, Dec 25 2026): every kind of the dead is its own kind. The models stay the same;
-- how they walk, follow, hit, grab and what they can do is here. Server: EnemyMoves. Client: AnomalyMotion (the gait).
--   pace    speed while it hunts        burst  { fast s, slow s, fast x, slow x }: runs in bursts      rush  speed of the last dash
--   stalk   0-1: how often it follows you first instead of coming at you      watched  it does not move while you look at it
--   hold    seconds it can stand still for your eyes before it has to move
--   leap    0-1   feint  0-1   combo  { chance, blows }   hitrun  0-1: one blow, gone, back from the other side
--   grab    { chance, from behind +, style }: "hold" | "drag" (away from your people) | "throw"      bite  "leg": it goes for your legs
--   can     what only this kind does: whistle, throw, raise, flash, charge
--   sight / ears  share of the usual      quiet  you do not hear it coming
-- gait (degrees): lean, run (lean when it runs), side (sway), head (tilted head), lock (how far its head turns after you), armL/armR (share of
--   the arm swing left), upL/upR (arm held out), limp "L"/"R", yaw (it walks half sideways), fps (0 = smooth; 8 = moves in jerks), twitch
local T = {}
T.Salaryman = { stalk = 0.55, watched = true, hold = 3.2, feint = 0.25, rush = 1.75, grab = { 0.2, 0.35, "hold" },
	gait = { lean = 4, run = 10, side = 3, head = 24, lock = 160, armL = 0.12, armR = 0.12, twitch = 1.2 }, idle = "bow" }
T.OfficeLady = { stalk = 0.75, watched = true, hold = 4.0, leap = 0.35, rush = 1.9, grab = { 0.15, 0.4, "hold" }, quiet = true,
	gait = { lean = 2, run = 16, side = 1, head = -30, lock = 170, armL = 0.05, armR = 0.05, fps = 9, twitch = 0.8 }, idle = "sway" }
T.Clerk = { feint = 0.45, combo = { 0.2, 2 }, stalk = 0.25, grab = { 0.2, 0.3, "hold" },
	gait = { lean = -4, run = 6, side = 8, head = 18, lock = 120, armL = 0.6, armR = 0.6, upL = 24, upR = 24, fps = 8, twitch = 2.2 }, idle = "bow" }
T.Worker = { can = "throw", item = "Hammer", combo = { 0.35, 2 }, pace = 0.95, grab = { 0.15, 0.2, "hold" },
	gait = { lean = 12, run = 18, side = 7, head = -10, lock = 80, armL = 0.9, armR = 0.05, limp = "R", twitch = 0.6 }, idle = "work" }
T.Police = { can = "whistle", combo = { 0.25, 2 }, feint = 0.15, grab = { 0.2, 0.2, "hold" },
	gait = { lean = 0, run = 8, side = 2, head = 8, lock = 100, armL = 1, armR = 1, twitch = 0.7 }, idle = "salute" }
T.Nurse = { sight = 0.22, ears = 1.9, burst = { 1.6, 0.9, 1.5, 0.45 }, grab = { 0.35, 0.2, "hold" },
	gait = { lean = 8, run = 12, side = 4, head = 35, lock = 0, armL = 0.2, armR = 0.2, upL = 62, upR = 62, fps = 10, twitch = 2.4 }, idle = "listen" }
T.Doctor = { can = "raise", pace = 0.92, feint = 0.2, grab = { 0.2, 0.3, "hold" },
	gait = { lean = 6, run = 10, side = 6, head = -16, lock = 140, armL = 0.5, armR = 0.9, limp = "L", twitch = 0.7 }, idle = "work" }
T.Elder = { stalk = 0.85, pace = 0.85, rush = 2.1, quiet = true, grab = { 0.3, 0.55, "hold" }, burst = { 1.1, 1.4, 1.5, 0.6 },
	gait = { lean = 26, run = 34, side = 3, head = 28, lock = 175, armL = 0.3, armR = 0.3, limp = "R", twitch = 0.5 }, idle = "sway" }
T.Maid = { stalk = 0.9, rush = 1.8, quiet = true, grab = { 0.25, 0.6, "hold" },
	gait = { lean = 3, run = 14, side = 1, head = -14, lock = 178, armL = 0.05, armR = 0.05, yaw = 18, twitch = 0.6 }, idle = "work" }
T.Runner = { leap = 0.7, hitrun = 0.6, pace = 1.16, burst = { 2.4, 0.5, 1.18, 0.6 }, grab = { 0.08, 0.2, "hold" },
	gait = { lean = 14, run = 30, side = 6, head = 12, lock = 90, armL = 1.25, armR = 1.25, twitch = 1.4 }, idle = "stretch" }
T.Courier = { leap = 0.5, hitrun = 0.75, pace = 1.1, feint = 0.2, grab = { 0.08, 0.2, "hold" },
	gait = { lean = 10, run = 24, side = 12, head = -20, lock = 110, armL = 1.1, armR = 0.2, twitch = 1.6 }, idle = "sway" }
T.Soldier = { combo = { 0.4, 3 }, feint = 0.3, leap = 0.15, pace = 1.04, grab = { 0.15, 0.3, "throw" },
	gait = { lean = 8, run = 14, side = 3, head = 6, lock = 95, armL = 1, armR = 1, twitch = 0.5 }, idle = "salute" }
T.Chef = { can = "throw", item = "CombatKnife", combo = { 0.45, 2 }, pace = 0.95, grab = { 0.2, 0.2, "hold" },
	gait = { lean = 6, run = 12, side = 9, head = 12, lock = 90, armL = 0.5, armR = 1.2, twitch = 0.6 }, idle = "chop" }
T.Tourist = { stalk = 0.3, burst = { 1.2, 0.8, 1.35, 0.6 }, grab = { 0.15, 0.3, "hold" },
	gait = { lean = -8, run = 4, side = 11, head = 26, lock = 130, armL = 0.7, armR = 0.7, upR = 20, fps = 9, twitch = 1.5 }, idle = "camera" }
T.Drowned = { pace = 0.82, quiet = true, stalk = 0.35, grab = { 0.5, 0.35, "drag" },
	gait = { lean = 16, run = 20, side = 13, head = -34, lock = 70, armL = 0.05, armR = 0.05, limp = "L", twitch = 0.3 }, idle = "sway" }
T.Yakuza = { combo = { 0.55, 3 }, feint = 0.35, pace = 1.06, grab = { 0.3, 0.1, "throw" },
	gait = { lean = -3, run = 12, side = 9, head = 8, lock = 95, armL = 1.1, armR = 1.1, twitch = 0.4 }, idle = "smoke" }
T.Riot = { combo = { 0.3, 2 }, feint = 0.25, gait = { lean = 6, run = 10, side = 3, head = 0, lock = 60, armL = 0.6, armR = 1, twitch = 0.3 }, idle = "salute" }
T.Hazmat = { pace = 0.9, gait = { lean = 4, run = 8, side = 15, head = 10, lock = 60, armL = 0.6, armR = 0.6, upL = 14, upR = 14, twitch = 0.4 }, idle = "sway" }
T.Firefighter = { combo = { 0.25, 2 }, grab = { 0.25, 0.1, "throw" }, gait = { lean = 10, run = 14, side = 8, head = -8, lock = 70, armL = 0.9, armR = 0.3, limp = "L", twitch = 0.3 }, idle = "work" }
T.Bride = { stalk = 1, watched = true, hold = 5.5, leap = 0.3, rush = 2.2, quiet = true, grab = { 0.2, 0.5, "hold" },
	gait = { lean = 0, run = 8, side = 0, head = 20, lock = 178, armL = 0.02, armR = 0.02, fps = 7, twitch = 0.5 }, idle = "sway" }
T.Brute = { can = "charge", combo = { 0.3, 2 }, gait = { lean = 10, run = 16, side = 9, head = 0, lock = 60, armL = 1, armR = 1, twitch = 0.2 } }
T.Crawler = { bite = "leg", leap = 0.45, hitrun = 0.35, burst = { 1.4, 0.7, 1.45, 0.5 }, gait = { crawl = true, lock = 120, twitch = 1.4 } }
T.Screamer = { stalk = 0.4, burst = { 0.9, 0.5, 1.6, 0.4 }, gait = { lean = 6, run = 18, side = 2, head = 30, lock = 170, armL = 0.15, armR = 0.15, fps = 8, twitch = 2 }, idle = "sway" }
T.Gaki = { hitrun = 0.4, gait = { lean = 14, run = 18, side = 10, head = -12, lock = 90, armL = 0.8, armR = 0.8, twitch = 1.2 } }
-- only on the Highway
T.Trucker = { can = "throw", item = "Crowbar", combo = { 0.3, 2 }, pace = 0.95, grab = { 0.3, 0.1, "throw" },
	gait = { lean = 9, run = 14, side = 12, head = 6, lock = 80, armL = 0.9, armR = 0.4, limp = "L", twitch = 0.4 }, idle = "stretch" }
T.Bosozoku = { combo = { 0.45, 3 }, feint = 0.3, hitrun = 0.3, pace = 1.05, grab = { 0.1, 0.2, "throw" },
	gait = { lean = -5, run = 14, side = 12, head = 14, lock = 100, armL = 1.2, armR = 0.8, twitch = 1 }, idle = "smoke" }
T.Racer = { leap = 0.6, hitrun = 0.7, pace = 1.1, burst = { 2.2, 0.5, 1.2, 0.6 }, quiet = true,
	gait = { lean = 16, run = 32, side = 4, head = 0, lock = 70, armL = 0.5, armR = 0.5, twitch = 0.8 }, idle = "stretch" }
-- Jan 2 2027: the shrine, and those who have nothing left
T.Miko = { stalk = 0.8, watched = true, hold = 3.6, leap = 0.3, rush = 1.9, quiet = true, grab = { 0.2, 0.45, "hold" },
	gait = { lean = 2, run = 14, side = 1, head = -26, lock = 175, armL = 0.3, armR = 0.3, fps = 8, twitch = 0.7 }, idle = "sway" }
T.Monk = { combo = { 0.35, 2 }, pace = 0.92, stalk = 0.3, grab = { 0.25, 0.3, "hold" },
	gait = { lean = 6, run = 12, side = 10, head = 0, lock = 90, armL = 0.9, armR = 0.5, limp = "L", twitch = 0.5 }, idle = "bow" }
T.Mukuro1 = { combo = { 0.5, 3 }, feint = 0.2, leap = 0.25, grab = { 0.15, 0.2, "throw" }, gait = { lean = 4, run = 6, side = 7, head = 14, lock = 120, armL = 1, armR = 1, twitch = 1.6 } }
T.Mukuro2 = { combo = { 0.6, 3 }, pace = 1.05, leap = 0.2, grab = { 0.15, 0.2, "throw" }, gait = { lean = 4, run = 8, side = 9, head = 0, lock = 70, armL = 1, armR = 1, limp = "R", twitch = 1 } }
T.Mukuro3 = { leap = 0.8, hitrun = 0.55, pace = 1.12, burst = { 2.2, 0.5, 1.2, 0.6 }, gait = { crawl = true, quad = true, lock = 80, twitch = 1.6 } }
T.Mukuro4 = { leap = 0.6, hitrun = 0.4, pace = 1.05, quiet = true, gait = { crawl = true, quad = true, lock = 150, twitch = 1 } }
T.DEFAULT = { feint = 0.15, gait = { lean = 6, run = 10, side = 5, head = 10, lock = 90, armL = 0.7, armR = 0.7, twitch = 0.8 }, idle = "sway" }
local M = { T = T }
function M.name(model) return model:GetAttribute("Anomaly") or model.Name:match("Anom_(%w+)") or "" end
function M.of(model) return T[M.name(model)] or T.DEFAULT end
return M

-- (blocks 1) Jan 2 2027
