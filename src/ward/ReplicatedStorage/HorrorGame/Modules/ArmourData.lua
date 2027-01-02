--!nocheck
-- ArmourData (ReplicatedStorage.HorrorGame.Modules, Jan 1 2027, DIRECTIVE ZERO): what steel does to a shot, the way War Thunder does it.
-- Every plate has a thickness in millimetres. A shot that comes in at an angle has more steel in front of it. Every round has a number too: how
-- many millimetres it goes through. More than the plate: it is in, and breaks what lies behind. Less: it is blocked. Very flat: it bounces off.
--   A.look(model, part, pos, normal, dir, info)  -> nil (no plates on this one) or { mm, zone, sector, name, face, bounce }
--   A.chance(r, info, model)                     -> 1 goes through, 0 may go through, -1 does not (the gunner's ring shows it before he fires)
-- The same numbers for both sides (Alex: no side has the better steel): Abrams = T-80BVM, Leopard 2A8 = T-90M.
--   hull / turret = { front, side, rear }   roof   heat = how much more the plate is worth against a shaped charge
local A = {}
A.PLATES = {
	TLN_Abrams  = { hull = { 600, 130, 50 }, turret = { 760, 190, 60 }, roof = 45, heat = 1.3 },
	TLN_T80     = { hull = { 600, 130, 50 }, turret = { 760, 190, 60 }, roof = 45, heat = 1.3 },
	TLN_Leopard = { hull = { 690, 150, 55 }, turret = { 850, 220, 70 }, roof = 50, heat = 1.3 },
	TLN_T90     = { hull = { 690, 150, 55 }, turret = { 850, 220, 70 }, roof = 50, heat = 1.3 },
	TLN_T14     = { hull = { 950, 160, 60 }, turret = { 340, 130, 60 }, roof = 50, heat = 1.3 }, -- the crew sits in the hull. Nobody is in the turret
	TLN_BMPT    = { hull = { 680, 140, 50 }, turret = { 120, 70, 40 }, roof = 40, heat = 1.2 },
	TLN_Bradley = { hull = { 120, 80, 40 }, turret = { 120, 75, 40 }, roof = 25, heat = 1 },
	TLN_AAV7    = { hull = { 45, 35, 30 }, turret = { 40, 30, 25 }, roof = 20, heat = 1 },
	TLN_LAV25   = { hull = { 16, 12, 10 }, turret = { 16, 12, 10 }, roof = 8, heat = 1 },
	TLN_BTR80   = { hull = { 16, 12, 10 }, turret = { 16, 12, 10 }, roof = 8, heat = 1 },
}
-- what each place is called, and how much of the plate is really there
A.WEAK = { lower = 0.72, shield = 0.78, ring = 0.55 }
A.NAME = { lower = "LOWER PLATE", shield = "GUN SHIELD", ring = "TURRET RING", roof = "ROOF" }
A.ZONE = { front = 0.85, side = 1, rear = 1.35, roof = 1.2 } -- what a shot that went through is worth from there
A.KIND = { bullet = 0.25, hmg = 0.4, cannon = 0.85, shell = 1, missile = 1 } -- of the damage of the round, once it is in
A.HELD = { bullet = 0, hmg = 0, cannon = 0.04, shell = 0.08, missile = 0.08 } -- and when it is not
A.BOUNCE = math.cos(math.rad(71)) -- flatter than this a dart or a bullet slides off
A.ROLL = 0.06 -- no two rounds are the same: 6 percent more or less
-- APS: only on the machines that carry one in real life (Alex, Jan 1 2027): Trophy, Iron Fist, Arena-M, Afghanit. Everything else lives on its tiles and its smoke
A.GUARD = { TLN_Abrams = "TROPHY", TLN_Leopard = "TROPHY", TLN_Bradley = "IRON FIST", TLN_T80 = "ARENA-M", TLN_T90 = "ARENA-M", TLN_T14 = "AFGHANIT" }
-- the crew presses a button: it is awake for a few seconds and shoots down what comes (two at most), then it loads again. on = seconds awake, wait =
-- seconds to load after it fired, empty = after a press for nothing, blind = a shot from nearer than this gets through, reach = where it meets them
A.APS = { charges = 2, on = 6, wait = 35, empty = 16, blind = 45, reach = 13, warn = 650 }
-- the armour kit: tiles that go off against the first big hit on each side. They take this much of its force, and of what it does inside
A.KIT = { pen = 0.5, dart = 0.85, harm = 0.5, from = 180 } -- from = rounds weaker than this do not set them off
A.SECTORS = { "HF", "HL", "HR", "TF", "TL", "TR" }
function A.has(m) return m ~= nil and A.PLATES[m:GetAttribute("Vehicle") or m.Name] ~= nil end

function A.guard(m) return m and A.GUARD[m:GetAttribute("Vehicle") or m.Name] end -- the name of its APS, or nil

function A.store(m, d) -- the big rounds: in the turret's tail (Coalition), in a ring under the turret (Pact). -> place, radius, "rack" | "ring"
	local ty = m:FindFirstChild("TurretYaw")
	local pv = ty and ty.PrimaryPart
	if not pv or not d or not d.class or d.class:find("TANK") == nil then return nil end
	if d.side == "Pact" then return pv.CFrame * CFrame.new(0, -2.4, 0), 3.2, "ring" end
	return pv.CFrame * CFrame.new(0, 1.6, 8), 3, "rack"
end

function A.look(m, part, pos, normal, dir, info)
	local p = A.PLATES[m:GetAttribute("Vehicle") or m.Name]
	if not p or not part or typeof(normal) ~= "Vector3" or typeof(dir) ~= "Vector3" then return nil end
	local cf = part.CFrame -- the boxes stand straight in the hull, or in the turret they are fixed to
	local n, d, l = cf:VectorToObjectSpace(normal), cf:VectorToObjectSpace(dir), cf:PointToObjectSpace(pos)
	local up = part:GetAttribute("WeldTo") == "TurretYaw"
	local set = up and p.turret or p.hull
	local r = { heat = p.heat }
	local slope = part:IsA("WedgePart") and n.Y > 0.05 and n.Z < -0.05 -- the sloped nose of a hull or a turret: that is the front, not the roof
	if (n.Y > 0.86 or n.Y < -0.5) and not slope then
		r.zone, r.face, r.name = "roof", p.roof, A.NAME.roof
		local c = math.abs(d.Y)
		r.mm, r.bounce = p.roof / math.max(c, 0.12), c < 0.26
	else
		local flat, way = Vector3.new(n.X, 0, n.Z), Vector3.new(-d.X, 0, -d.Z)
		local c = flat.Magnitude > 1e-3 and way.Magnitude > 1e-3 and flat.Unit:Dot(way.Unit) or 1
		local side = math.abs(n.X) > math.abs(n.Z)
		r.zone = side and "side" or n.Z < 0 and "front" or "rear"
		r.face = set[side and 2 or n.Z < 0 and 1 or 3]
		if up then
			local ty = m:FindFirstChild("TurretYaw")
			local pv = ty and ty.PrimaryPart
			local t = pv and pv.CFrame:PointToObjectSpace(pos) or l
			if t.Y < 0.5 then r.face, r.name = r.face * A.WEAK.ring, A.NAME.ring
			elseif r.zone == "front" and math.abs(t.X) < 1.7 then r.face, r.name = r.face * A.WEAK.shield, A.NAME.shield end
		elseif r.zone == "front" and part.Name == "Hull" then r.face, r.name = r.face * A.WEAK.lower, A.NAME.lower end
		r.mm, r.bounce = r.face / math.max(c, 0.28), c < A.BOUNCE
		r.left = side and n.X < 0
	end
	if info and info.heat then r.mm *= p.heat r.bounce = false elseif info and (info.pen or 0) > r.face * 8 then r.bounce = false end -- a big dart does not care about thin sheet
	local s = r.zone == "side" and (r.left and "L" or "R") or r.zone ~= "rear" and "F" or nil
	r.sector = r.zone ~= "roof" and s and (up and "T" or "H") .. s or nil
	return r
end
-- what the round can do: how many millimetres (pen = a dart or a bullet, heat = a shaped charge)
function A.force(info, m, r)
	local v = info.heat or info.pen or 0
	if r and r.sector and m and m:GetAttribute("Kit_" .. r.sector) and v >= A.KIT.from then v *= info.heat and A.KIT.pen or A.KIT.dart end
	return v
end
function A.chance(r, info, m)
	if r.bounce then return -1 end
	local v = A.force(info, m, r)
	if v * (1 - A.ROLL) > r.mm then return 1 end
	if v * (1 + A.ROLL) < r.mm then return -1 end
	return 0
end
return A
