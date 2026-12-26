--!nocheck
-- HitReactions (LocalScript, StarterPlayerScripts, all places: keep identical) - Dec 11 2026, rebuilt Dec 23 2026
-- A body gives where it is hit, on every screen: a head shot snaps the head back and the shoulders follow, a body
-- shot folds the chest and the head whips after it, an arm shot throws the arm and turns the shoulders, a leg shot
-- takes the leg out and the hips drop. Purely visual: sprung rotations about the joints on top of the clip
-- (joint.Transform, after the Animator). Works on Motor6D and on the new AnimationConstraint joints, R6 and R15.
-- It reads HitEffect (server, per pellet); your own hits play at once (_G.TLN_PredictHit) and the echo is skipped.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remotes = ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Remotes")
local hitEffect = remotes:WaitForChild("HitEffect", 30)
if not hitEffect then return end

local RANGE = 200               -- studs from the camera
local MAX_ANGLE = math.rad(48)  -- a shotgun blast stacks pellets, up to this
local FAST, SLOW = { 420, 24 }, { 210, 17 } -- spring, damping: limbs snap, the trunk rolls

-- { joint, degrees, delay (s), spring }. Negative degrees: that part lags behind and whips the other way.
local HEAD_R6 = { { "Neck", 30, 0, FAST }, { "RootJoint", 5, 0.03, SLOW } }
local TORSO_R6 = { { "RootJoint", 11, 0, SLOW }, { "Neck", -13, 0.02, FAST }, { "Right Shoulder", -7, 0.04, FAST }, { "Left Shoulder", -7, 0.04, FAST } }
local TORSO_R15 = { { "Waist", 15, 0, SLOW }, { "Root", 5, 0.02, SLOW }, { "Neck", -14, 0.02, FAST }, { "RightShoulder", -7, 0.04, FAST }, { "LeftShoulder", -7, 0.04, FAST } }
local ZONES = {
	Head = { { "Neck", 30, 0, FAST }, { "RootJoint", 5, 0.03, SLOW }, { "Waist", 8, 0.03, SLOW } },
	Torso = TORSO_R6, HumanoidRootPart = { { "RootJoint", 11, 0, SLOW }, { "Waist", 12, 0, SLOW }, { "Neck", -12, 0.02, FAST } },
	UpperTorso = TORSO_R15, LowerTorso = { { "Root", 10, 0, SLOW }, { "Waist", -8, 0.03, SLOW } },
	["Left Arm"] = { { "Left Shoulder", 36, 0, FAST }, { "RootJoint", 6, 0.03, SLOW } },
	["Right Arm"] = { { "Right Shoulder", 36, 0, FAST }, { "RootJoint", 6, 0.03, SLOW } },
	["Left Leg"] = { { "Left Hip", 24, 0, FAST }, { "RootJoint", 7, 0.05, SLOW } },
	["Right Leg"] = { { "Right Hip", 24, 0, FAST }, { "RootJoint", 7, 0.05, SLOW } },
}
for _, side in ipairs({ "Left", "Right" }) do
	ZONES[side .. "UpperArm"] = { { side .. "Shoulder", 32, 0, FAST }, { "Waist", 7, 0.03, SLOW } }
	ZONES[side .. "LowerArm"] = { { side .. "Elbow", 30, 0, FAST }, { side .. "Shoulder", 16, 0.02, FAST } }
	ZONES[side .. "Hand"] = { { side .. "Wrist", 30, 0, FAST }, { side .. "Shoulder", 18, 0.02, FAST } }
	ZONES[side .. "UpperLeg"] = { { side .. "Hip", 18, 0, FAST }, { "Root", 6, 0.04, SLOW } }
	ZONES[side .. "LowerLeg"] = { { side .. "Knee", 24, 0, FAST }, { side .. "Hip", 10, 0.02, FAST }, { "Root", 6, 0.05, SLOW } }
	ZONES[side .. "Foot"] = { { side .. "Knee", 20, 0, FAST }, { "Root", 5, 0.05, SLOW } }
end

local active = {} -- joint -> { axis, angle, vel, k, c, written, base }

local function frame0(j) return j:IsA("Motor6D") and j.C0 or j.Attachment0.CFrame end
local function part0(j)
	if j:IsA("Motor6D") then return j.Part0 end
	return j.Attachment0 and j.Attachment0.Parent
end
local function usable(j)
	if j:IsA("Motor6D") then return j.Enabled and j.Part0 and j.Part1 end
	return j:IsA("AnimationConstraint") and j.Enabled and j.Attachment0 and j.Attachment1
end
local function bodyPartOf(part)
	-- an accessory (catalog hair, hats...) passes the hit on to the part it is worn on
	if part.Name == "Handle" and part.Parent and part.Parent:IsA("Accoutrement") then
		local w = part:FindFirstChildWhichIsA("JointInstance")
		local other = w and ((w.Part0 == part) and w.Part1 or w.Part0)
		if other then return other end
	end
	return part
end
-- joints live in the torso (R6) or in the part they move (R15): look in the body parts only
local function findJoint(model, name)
	for _, p in ipairs(model:GetChildren()) do
		if p:IsA("BasePart") then
			local j = p:FindFirstChild(name)
			if j and usable(j) then return j end
		end
	end
	return nil
end

local function zoneOf(model, part)
	local z = ZONES[part.Name]
	if z then return z end
	-- skins and armour pieces are named LArm_Body, Head_Eye...: use the limb they are welded to
	for _, w in ipairs(part:GetJoints()) do
		local o = (w:IsA("JointInstance") or w:IsA("WeldConstraint")) and (w.Part0 == part and w.Part1 or w.Part0)
		if o and ZONES[o.Name] and o.Parent == model then return ZONES[o.Name] end
	end
	return ZONES.Torso
end

local function kick(joint, axisW, deg, spring, scale)
	local p = part0(joint)
	if not p then return end
	local frame = p.CFrame * frame0(joint)
	local axis = frame:VectorToObjectSpace(axisW)
	if axis.Magnitude < 1e-3 then return end
	axis = axis.Unit
	if deg < 0 then axis, deg = -axis, -deg end
	local v = math.rad(deg) * 2.6 * math.sqrt(spring[1]) * scale
	local rec = active[joint]
	if rec then
		local a = rec.axis * math.abs(rec.angle) + axis * math.rad(deg)
		if a.Magnitude > 1e-3 then rec.axis = a.Unit end
		rec.vel += v * 0.7
	else
		active[joint] = { axis = axis, angle = 0, vel = v, k = spring[1], c = spring[2] }
	end
end

local function react(hitPart, hitPos, push, scale)
	local model = hitPart:FindFirstAncestorOfClass("Model")
	while model and not model:FindFirstChildOfClass("Humanoid") do model = model:FindFirstAncestorOfClass("Model") end
	local hum = model and model:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or push.Magnitude < 1e-3 then return end
	local cam = workspace.CurrentCamera
	if cam and (hitPos - cam.CFrame.Position).Magnitude > RANGE then return end
	local zone = zoneOf(model, bodyPartOf(hitPart))
	push = push.Unit
	scale = math.clamp(scale or 1, 0.35, 2.6)
	-- big things barely notice
	local root = model:FindFirstChild("HumanoidRootPart")
	if root and root.Size.Y > 2.6 then scale *= 2.2 / root.Size.Y end
	local lead -- the axis of the first joint: the others follow or lag about the same line
	for _, e in ipairs(zone) do
		local joint = findJoint(model, e[1])
		if joint then
			local p = part0(joint)
			local frame = p.CFrame * frame0(joint)
			local axisW = (hitPos - frame.Position):Cross(push) -- turning about this moves the hit point along the shot
			if axisW.Magnitude < 0.12 then axisW = Vector3.yAxis:Cross(push) end
			if not lead then lead = axisW.Magnitude > 1e-3 and axisW.Unit or nil end
			local use = (e[2] < 0 and lead) or (axisW.Magnitude > 1e-3 and axisW.Unit) or lead
			if use then
				if e[3] > 0 then task.delay(e[3], function() if joint.Parent then kick(joint, use, e[2], e[4], scale) end end)
				else kick(joint, use, e[2], e[4], scale) end
			end
		end
	end
	if model == (game:GetService("Players").LocalPlayer.Character) and _G.BodyDip then _G.BodyDip(1.5 * scale) end
end

-- Your own hits: drawn on the frame they land; the server's HitEffect for the same body is skipped once for each.
local predicted = {} -- model -> { os.clock(), ... }
_G.TLN_PredictHit = function(part, pos, push, scale)
	if typeof(part) ~= "Instance" or not part:IsA("BasePart") then return end
	local now = os.clock()
	for m, q in pairs(predicted) do
		if #q == 0 or now - q[#q] > 2 then predicted[m] = nil end
	end
	local model = part:FindFirstAncestorOfClass("Model")
	if model then
		local q = predicted[model] or {}
		predicted[model] = q
		table.insert(q, now)
	end
	react(part, pos, push, scale)
end

hitEffect.OnClientEvent:Connect(function(data)
	if type(data) ~= "table" or data.isHumanoid ~= true then return end
	local part, pos = data.hitPart, data.position
	if typeof(part) ~= "Instance" or not part:IsA("BasePart") or typeof(pos) ~= "Vector3" then return end
	local model = part:FindFirstAncestorOfClass("Model")
	local q = model and predicted[model]
	if q then
		while q[1] and os.clock() - q[1] > 0.8 do table.remove(q, 1) end
		if q[1] then table.remove(q, 1) return end -- already played
	end
	local n = typeof(data.normal) == "Vector3" and data.normal or Vector3.zero
	local push = typeof(data.dir) == "Vector3" and data.dir or (n.Magnitude > 0.1 and -n.Unit or nil) -- the way the round was going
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
			rec.vel += (-rec.k * rec.angle - rec.c * rec.vel) * dt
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
if RunService:IsStudio() then _G.TLN_HitReactions = active end
