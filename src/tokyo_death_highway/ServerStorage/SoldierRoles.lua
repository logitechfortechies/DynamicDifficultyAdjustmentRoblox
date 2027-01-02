--!nocheck
-- SoldierRoles (ServerStorage, Jan 1 2027): what kind of soldier he is. The same classes as the players have (WarConfig.CLASSES), how each of them fights,
-- and who is missing on a side. SoldierMind reads it in every fight, WarMind when a side gets new people.
--   near, far  how close he wants to be to the one he shoots at     burst, rest  rounds in a row, seconds between     acc  how well he shoots
--   bold       0..1.3: how gladly he goes forward (under 0.5 he never storms a place)
local R = {}
R.ROLES = {
	Assault = { name = "ASSAULT", look = "Assault", gun = "rifle", hp = 100, near = 14, far = 80, burst = { 3, 6 }, rest = { 0.3, 0.75 }, acc = 1.05, nades = 2, smokes = 1, bold = 1.2 },
	Heavy = { name = "HEAVY", look = "Heavy", gun = "mg", hp = 130, slow = 0.93, near = 26, far = 140, burst = { 9, 18 }, rest = { 0.45, 1 }, acc = 0.85, shells = 2, bold = 0.8, keeps = true },
	Medic = { name = "MEDIC", look = "Support", gun = "rifle", hp = 100, near = 24, far = 85, burst = { 3, 5 }, rest = { 0.45, 0.95 }, acc = 0.95, heals = true, bold = 0.6 },
	Recon = { name = "RECON", look = "Recon", gun = "sniper", hp = 100, near = 50, far = 240, burst = { 1, 1 }, rest = { 1.5, 2.4 }, acc = 1.35, marks = true, bold = 0.3, keeps = true },
	Engineer = { name = "ENGINEER", look = "Engineer", gun = "smg", hp = 100, near = 12, far = 60, burst = { 4, 7 }, rest = { 0.35, 0.7 }, acc = 0.95, builds = true, nades = 1, bold = 0.8 },
	Command = { name = "COMMAND", look = "Command", gun = "smg", hp = 100, near = 24, far = 75, burst = { 3, 5 }, rest = { 0.4, 0.9 }, acc = 1, calls = true, bold = 0.45 },
	Crewman = { name = "CREWMAN", look = "Crewman", gun = "smg", hp = 100, near = 20, far = 60, burst = { 3, 6 }, rest = { 0.4, 0.9 }, acc = 0.95, drives = true, bold = 0.5 },
}
-- who comes first when a side is short of people, and how many of each a side has at most (players on the same job count too)
R.ORDER = { "Heavy", "Medic", "Crewman", "Assault", "Command", "Heavy", "Assault", "Engineer", "Recon", "Heavy", "Assault", "Assault" }
R.MAX = { Heavy = 3, Medic = 1, Recon = 1, Engineer = 1, Command = 1, Crewman = 1 }
function R.get(id) return R.ROLES[id or ""] or R.ROLES.Assault end
-- have = { Heavy = 2, ... } who is there already; n = how many are wanted
function R.next(have, n)
	local out, seen = {}, {}
	have = table.clone(have)
	for _, id in ipairs(R.ORDER) do
		if #out >= n then break end
		seen[id] = (seen[id] or 0) + 1
		if (have[id] or 0) < seen[id] and (have[id] or 0) < (R.MAX[id] or 99) then out[#out + 1] = id have[id] = (have[id] or 0) + 1 end
	end
	while #out < n do out[#out + 1] = "Assault" end
	return out
end
return R
