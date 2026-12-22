--!nocheck
-- HitReactions (LocalScript, StarterPlayerScripts, Ward + Lobby: keep them in step) - Dec 11 2026
-- Anomalies react where a round lands, on every screen: a head shot snaps the head back, a body shot
-- jolts the torso away from the shot, an arm or leg shot knocks that limb back. Purely visual: a
-- sprung rotation about the nearest joint, added on top of the animation (Motor6D.Transform, after
-- the Animator) for about a quarter of a second. It reads HitEffect (WeaponServer sends it to
-- everyone, per pellet), so it needs nothing from EnemyBrain and works on R6 and R15 (catalog) rigs.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remotes = ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Remotes")
local hitEffect = remotes:WaitForChild("HitEffect", 30)
if not hitEffect then return end

local RANGE = 200               -- studs from the camera
local MAX_ANGLE = math.rad(36)  -- a shotgun blast stacks pellets, up to this
local K, C = 380, 26            -- spring: settles in ~0.3 s, one small overshoot
-- body part -> joint names to try (R6 first, then R15) and how hard that joint reacts (degrees)
local ZONES = {
	Head = { { "Neck" }, 22 },
	Torso = { { "RootJoint" }, 8 },
	UpperTorso = { { "Waist" }, 13 },
	LowerTorso = { { "Root" }, 7 },
	HumanoidRootPart = { { "RootJoint", "Root" }, 7 },
	["Left Arm"] = { { "Left Shoulder" }, 28 },
	["Right Arm"] = { { "Right Shoulder" }, 28 },
	["Left Leg"] = { { "Left Hip" }, 15 },
	["Right Leg"] = { { "Right Hip" }, 15 },
	LeftUpperArm = { { "LeftShoulder" }, 26 }, LeftLowerArm = { { "LeftElbow" }, 28 }, LeftHand = { { "LeftWrist" }, 30 },
	RightUpperArm = { { "RightShoulder" }, 26 }, RightLowerArm = { { "RightElbow" }, 28 }, RightHand = { { "RightWrist" }, 30 },
	LeftUpperLeg = { { "LeftHip" }, 14 }, LeftLowerLeg = { { "LeftKnee" }, 16 }, LeftFoot = { { "LeftAnkle" }, 16 },
	RightUpperLeg = { { "RightHip" }, 14 }, RightLowerLeg = { { "RightKnee" }, 16 }, RightFoot = { { "RightAnkle" }, 16 },
}

-- live reactions: joint -> { axis (C0 space), angle, vel, written, base }
local active = {}

local function bodyPartOf(part)
	-- an accessory (catalog hair, hats...) passes the hit on to the part it is worn on
	if part.Name == "Handle" and part.Parent and part.Parent:IsA("Accoutrement") then
		local w = part:FindFirstChildWhichIsA("JointInstance")
		local other = w and ((w.Part0 == part) and w.Part1 or w.Part0)
		if other then return other end
	end
	return part
end

local function findJoint(model, names)
	for _, n in ipairs(names) do
		local j = model:FindFirstChild(n, true)
		if j and j:IsA("Motor6D") and j.Enabled and j.Part0 and j.Part1 then return j end
	end
	return nil
end

local function react(hitPart, hitPos, push, scale)
	local model = hitPart:FindFirstAncestorOfClass("Model")
	local hum = model and model:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return end
	local cam = workspace.CurrentCamera
	if cam and (hitPos - cam.CFrame.Position).Magnitude > RANGE then return end
	local body = bodyPartOf(hitPart)
	local zone = ZONES[body.Name]
	if not zone then return end
	local joint = findJoint(model, zone[1])
	if not joint then return end
	local frame = joint.Part0.CFrame * joint.C0          -- the joint's pivot, in the world
	local r = hitPos - frame.Position
	local axisW = r:Cross(push)                           -- turning about this moves the hit point along the shot
	if axisW.Magnitude < 1e-3 then
		axisW = Vector3.yAxis:Cross(push)
		if axisW.Magnitude < 1e-3 then return end
	end
	local axis = frame:VectorToObjectSpace(axisW.Unit)
	local rec = active[joint]
	local kickVel = math.rad(zone[2]) * 2.7 * math.sqrt(K) * math.clamp(scale or 1, 0.3, 3) -- peak ~ the zone's degrees (measured)
	if rec then
		-- blend a new hit into the one still playing (keeps the larger push direction stable)
		rec.axis = (rec.axis * math.abs(rec.angle) + axis * math.rad(zone[2])).Unit
		rec.vel += kickVel
	else
		active[joint] = { axis = axis, angle = 0, vel = kickVel }
	end
end

-- Melee: MeleeController calls this on the blow's contact frame (it can't wait for the server's
-- word, which arrives a round trip late); the server's HitEffect for the same body a moment later is
-- then skipped here, so the jolt doesn't play twice. scale: how hard (melee finishers ~2).
local predicted = {} -- model -> os.clock()
_G.TLN_PredictHit = function(part, pos, push, scale)
	if typeof(part) ~= "Instance" or not part:IsA("BasePart") then return end
	local now = os.clock()
	for m, t in pairs(predicted) do
		if now - t > 2 then predicted[m] = nil end
	end
	local model = part:FindFirstAncestorOfClass("Model")
	if model then predicted[model] = now end
	react(part, pos, push, scale)
end

hitEffect.OnClientEvent:Connect(function(data)
	if type(data) ~= "table" or data.isHumanoid ~= true then return end
	local part, pos = data.hitPart, data.position
	if typeof(part) ~= "Instance" or not part:IsA("BasePart") or typeof(pos) ~= "Vector3" then return end
	local model = part:FindFirstAncestorOfClass("Model")
	local pAt = model and predicted[model]
	if pAt then
		predicted[model] = nil
		if os.clock() - pAt < 0.6 then return end -- already played on the contact frame
	end
	-- the shot came from the far side of the surface it hit
	local n = typeof(data.normal) == "Vector3" and data.normal or Vector3.zero
	local push = n.Magnitude > 0.1 and -n.Unit or nil
	if not push then
		local cam = workspace.CurrentCamera
		if not cam then return end
		push = (pos - cam.CFrame.Position).Unit
	end
	react(part, pos, push, tonumber(data.power) or 1)
end)

-- after the Animator has posed everyone: add each live reaction on top of the clip's pose. A joint
-- the current clip doesn't key keeps our last value, so that case is detected and not compounded.
-- (Transform is stored at float precision: what we wrote is remembered as READ BACK, or the
-- comparison never matches and the offset stacks up frame after frame.)
RunService.PreSimulation:Connect(function(dt)
	dt = math.min(dt, 1 / 30)
	for joint, rec in pairs(active) do
		if not joint.Parent or not joint.Enabled then
			active[joint] = nil
		else
			local acc = -K * rec.angle - C * rec.vel
			rec.vel += acc * dt
			rec.angle = math.clamp(rec.angle + rec.vel * dt, -MAX_ANGLE, MAX_ANGLE)
			local cur = joint.Transform
			local base = (rec.written and cur == rec.written) and rec.base or cur
			if math.abs(rec.angle) < 0.002 and math.abs(rec.vel) < 0.02 then
				joint.Transform = base
				active[joint] = nil
			else
				rec.base = base
				joint.Transform = CFrame.fromAxisAngle(rec.axis, rec.angle) * base
				rec.written = joint.Transform
			end
		end
	end
end)
