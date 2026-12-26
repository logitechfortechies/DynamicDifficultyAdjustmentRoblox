--!nocheck
-- MeleeFx (ModuleScript, ReplicatedStorage.HorrorGame.Modules, all places: keep identical) - Dec 23 2026
-- Where a blow lands and which way it drives the body: one table for the server (MeleeServer sends it to everyone in
-- HitEffect) and for the attacker's own screen (MeleeController draws it on the contact frame).
--   MeleeFx.contact(attackerRoot, model, kind, side, itemId) -> { position, normal, dir, hitPart, power, zone, blunt, melee }
--   MeleeFx.shove(root, dir, studs, seconds)      server: the target is moved by the blow, on its feet
--   MeleeFx.BREATH[kind]                          what a blow costs you in breath (0..1)
local M = {}

-- part, then the way it goes: right (+) / left (-) of the attacker, up, forward; power; how far it moves the target
local BLOW = {
	jab        = { "Head",  0.10, 0.05, 1.0, 0.75, 0.25 },
	cross      = { "Head", -0.35, 0.00, 1.0, 1.25, 0.6 },
	hook       = { "Head", -1.00, 0.05, 0.35, 1.45, 0.5 },
	uppercut   = { "Head",  0.00, 1.00, 0.45, 2.1, 0 },
	light      = { "Torso", -1.0, -0.15, 0.55, 1.15, 0.5 },
	heavy      = { "Torso", -0.25, -0.75, 0.8, 1.7, 1.2 },
	stab       = { "Torso", 0, 0.05, 1.0, 1.6, 0.9 },
	push       = { "Torso", 0, 0.10, 1.0, 1.2, 2.4 },
	roundhouse = { "Torso", -0.9, 0.10, 0.6, 2.0, 0 },
	counter    = { "Head",  0.15, 0.10, 1.0, 1.9, 0 },
	stomp      = { "Torso", 0, -1.0, 0.05, 1.7, 0 },
	charge     = { "Torso", 0, 0.15, 1.0, 2.0, 0 },
	kick       = { "Torso", 0, 0.10, 1.0, 2.2, 0 },
	execution  = { "Head", -0.2, -0.9, 0.5, 2.4, 0 },
}
M.BLOW = BLOW
M.BREATH = { jab = 0.02, cross = 0.03, hook = 0.035, uppercut = 0.06, light = 0.04, heavy = 0.10, push = 0.045, roundhouse = 0.075, counter = 0.03, stomp = 0.05, charge = 0.11, kick = 0.06 }
local SHARP = { CombatKnife = true, FireAxe = true, Katana = true }

local function partOf(model, want)
	if want == "Head" then return model:FindFirstChild("Head") or model:FindFirstChild("HumanoidRootPart") end
	return model:FindFirstChild("Torso") or model:FindFirstChild("UpperTorso") or model:FindFirstChild("HumanoidRootPart")
end

-- side: +1 / -1 flips a swing (forehand, backhand)
function M.contact(attackerRoot, model, kind, side, itemId)
	local b = BLOW[kind] or BLOW.light
	if kind == "heavy" and itemId == "CombatKnife" then b = BLOW.stab end
	local part = partOf(model, b[1])
	if not part then return nil end
	local off = part.Position - attackerRoot.Position
	local fwd = Vector3.new(off.X, 0, off.Z)
	fwd = fwd.Magnitude > 0.2 and fwd.Unit or Vector3.new(attackerRoot.CFrame.LookVector.X, 0, attackerRoot.CFrame.LookVector.Z).Unit
	local right = fwd:Cross(Vector3.yAxis)
	local r = b[2] * (side or 1)
	local dir = (right * r + Vector3.yAxis * b[3] + fwd * b[4]).Unit
	local half = part.Size * 0.5
	-- the side of the body it comes in from
	local pos = part.Position - fwd * math.min(half.Z, half.X) - right * math.clamp(r, -1, 1) * half.X * 0.55 - Vector3.yAxis * math.clamp(b[3], -1, 1) * half.Y * 0.75
	local n = (fwd * -0.6 - dir * 0.6)
	return { position = pos, normal = n.Magnitude > 0.05 and n.Unit or -fwd, dir = dir, hitPart = part, isHumanoid = true, power = b[5], zone = b[1] == "Head" and "head" or "torso",
		blunt = not (itemId and SHARP[itemId]), melee = kind, move = b[6], fwd = fwd }
end

-- pushed back on its feet for a moment (a staggered body is held in place by StaggerFreeze: move that instead)
function M.shove(root, dir, studs, seconds)
	if not root or not root.Parent or studs <= 0.02 then return end
	seconds = seconds or 0.16
	local v = Vector3.new(dir.X, 0, dir.Z)
	if v.Magnitude < 0.05 then return end
	v = v.Unit * (studs / seconds)
	local hold = root:FindFirstChild("StaggerFreeze")
	if hold and hold:IsA("LinearVelocity") then
		hold.VectorVelocity = v
		task.delay(seconds, function() if hold.Parent then hold.VectorVelocity = Vector3.zero end end)
		return
	end
	local old = root:FindFirstChild("MeleeShove")
	if old then old:Destroy() end
	local att = root:FindFirstChild("MeleeShoveAtt")
	if not att then
		att = Instance.new("Attachment")
		att.Name = "MeleeShoveAtt"
		att.Parent = root
	end
	local lv = Instance.new("LinearVelocity")
	lv.Name = "MeleeShove"
	lv.Attachment0 = att
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	lv.PrimaryTangentAxis, lv.SecondaryTangentAxis = Vector3.xAxis, Vector3.zAxis
	lv.PlaneVelocity = Vector2.new(v.X, v.Z)
	lv.ForceLimitMode = Enum.ForceLimitMode.Magnitude
	lv.MaxForce = 60000
	lv.Parent = root
	task.delay(seconds, function() if lv.Parent then lv:Destroy() end end)
end

return M
