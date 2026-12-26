--!nocheck
-- Ragdoll (ServerStorage, Dec 26 2026): one way for a body to go limp, for players (DeathSystemServer) and soldiers (SoldierBrain), R15 and R6.
-- What used to throw bodies around in PvP, and what is done about it here:
--   * every part was solid (limbs, helmets, uniforms, holstered guns) and they all pushed each other apart
--       -> only the limbs are solid, in a group that never touches itself, other bodies, vehicles or living people
--   * HumanoidRootPart hung on a loose joint and dragged the body along -> it is welded to the hips, weighs nothing, touches nothing
--   * every limb is its own piece once the joints are gone, and Roblox gave each piece to whichever player stood nearest
--       -> the server moves all of them
--   * a joint that starts outside its limits snaps back with force -> limits are measured from the pose the body died in
--   * on top of that nothing ever goes faster than a falling body, and once it lies still it stays still
--   Ragdoll.on(character, { push = Vector3 })     Ragdoll.living(character)   (a living player: walks through the dead)
local PhysicsService, RunService, Players = game:GetService("PhysicsService"), game:GetService("RunService"), game:GetService("Players")
local Ragdoll = {}
Ragdoll.DEAD, Ragdoll.LIVING = "DeadBody", "PlayerBody"

local ready = false
local function groups()
	if ready then return end
	ready = true
	for _, g in ipairs({ "DeadBody", "PlayerBody", "RagdollLimb", "Vehicle", "Riders", "TLN_Enemies", "TLN_Allies", "Horde" }) do
		pcall(function() if not PhysicsService:IsCollisionGroupRegistered(g) then PhysicsService:RegisterCollisionGroup(g) end end)
	end
	for _, g in ipairs({ "DeadBody", "PlayerBody", "RagdollLimb", "Vehicle", "Riders", "TLN_Enemies", "TLN_Allies", "Horde" }) do
		pcall(function() PhysicsService:CollisionGroupSetCollidable("DeadBody", g, false) end)
	end
end

-- how each limb hangs on the one above it: ball { cone, twist } or hinge { from, to } (degrees, + = forward), "weld" = stiff
local LIMB = {
	UpperTorso = { "ball", 16, 12 }, Head = { "ball", 32, 35 },
	LeftUpperArm = { "ball", 78, 45 }, RightUpperArm = { "ball", 78, 45 },
	LeftLowerArm = { "hinge", 0, 135 }, RightLowerArm = { "hinge", 0, 135 },
	LeftUpperLeg = { "ball", 52, 18 }, RightUpperLeg = { "ball", 52, 18 },
	LeftLowerLeg = { "hinge", -130, 0 }, RightLowerLeg = { "hinge", -130, 0 },
	LeftHand = { "weld" }, RightHand = { "weld" }, LeftFoot = { "weld" }, RightFoot = { "weld" },
	["Left Arm"] = { "ball", 82, 45 }, ["Right Arm"] = { "ball", 82, 45 }, ["Left Leg"] = { "ball", 60, 20 }, ["Right Leg"] = { "ball", 60, 20 },
}
local SOLID = PhysicalProperties.new(1, 0.95, 0, 1, 100) -- heavy, rough, does not bounce
local MOVERS = { "AlignPosition", "AlignOrientation", "LinearVelocity", "AngularVelocity", "VectorForce", "LineForce", "Torque", "BodyMover" }

local function weld(a, b) -- a and b stay as they are now
	local w = Instance.new("Weld")
	w.Name, w.Part0, w.Part1, w.C0 = "RagdollWeld", a, b, a.CFrame:ToObjectSpace(b.CFrame)
	w.Parent = a
end
local function pair(a, b, frame)
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Name, a1.Name, a0.Parent, a1.Parent = "RagdollA0", "RagdollA1", a, b
	a0.WorldCFrame, a1.WorldCFrame = frame, frame
	return a0, a1
end

function Ragdoll.on(char, opts)
	if not char or char:GetAttribute("Limp") then return false end
	local hum, root = char:FindFirstChildOfClass("Humanoid"), char:FindFirstChild("HumanoidRootPart")
	local hips = char:FindFirstChild("LowerTorso") or char:FindFirstChild("Torso")
	if not hum or not root or not hips then return false end
	groups()
	char:SetAttribute("Limp", true)
	hum.AutoRotate = false
	-- out of the seat first: a body welded to a tank is part of the tank
	for _, d in ipairs(root:GetJoints()) do if d.Name == "SeatWeld" then d:Destroy() end end
	local was = root.AssemblyLinearVelocity
	local anim = hum:FindFirstChildOfClass("Animator")
	if anim then for _, t in ipairs(anim:GetPlayingAnimationTracks()) do t:Stop(0) end end

	local limbs, joints = {}, {}
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") then
			local limb = d.Parent == char and (LIMB[d.Name] or d == hips)
			d.CanTouch = false
			d.CollisionGroup = Ragdoll.DEAD
			if limb then
				limbs[#limbs + 1] = d
				d.CanCollide, d.Massless, d.Anchored, d.CustomPhysicalProperties = true, false, false, SOLID
			else d.CanCollide, d.Massless = false, true end
		elseif d:IsA("Motor6D") and d.Part0 and d.Part1 then joints[#joints + 1] = { d, d.Part0, d.Part1, d.C1.Position }
		elseif d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1 then joints[#joints + 1] = { d, d.Attachment0.Parent, d.Attachment1.Parent, d.Attachment1.Position }
		elseif d:IsA("BallSocketConstraint") or d:IsA("NoCollisionConstraint") then d:Destroy() -- the avatar's own, for Roblox's ragdoll
		else for _, c in ipairs(MOVERS) do if d:IsA(c) then d:Destroy() break end end end
	end
	for _, j in ipairs(joints) do
		local motor, a, b, pivot = j[1], j[2], j[3], j[4]
		local how = a and b and a.Parent == char and b.Parent == char and LIMB[b.Name]
		if a == root or b == root then
			weld(hips, root)
			motor.Enabled = false
		elseif how then
			if how[1] == "weld" then weld(a, b)
			elseif how[1] == "ball" then
				local at = b.CFrame * pivot
				local along = b.Position - at
				along = along.Magnitude > 0.05 and along.Unit or -b.CFrame.UpVector
				local side = math.abs(along:Dot(a.CFrame.LookVector)) < 0.95 and a.CFrame.LookVector or a.CFrame.RightVector
				local up = (side - along * side:Dot(along)).Unit
				local a0, a1 = pair(a, b, CFrame.fromMatrix(at, along, up))
				local c = Instance.new("BallSocketConstraint")
				c.Name, c.Attachment0, c.Attachment1 = "Ragdoll_" .. b.Name, a0, a1
				c.LimitsEnabled, c.UpperAngle, c.TwistLimitsEnabled, c.TwistLowerAngle, c.TwistUpperAngle = true, how[2], true, -how[3], how[3]
				c.Restitution, c.MaxFrictionTorque = 0, 22
				c.Parent = a
			else -- knees and elbows bend one way
				local at, x = b.CFrame * pivot, a.CFrame.RightVector
				local y = a.CFrame.UpVector
				local rel = a.CFrame:VectorToObjectSpace(b.CFrame.UpVector)
				local bent = math.clamp(math.deg(math.atan2(rel.Z, rel.Y)), -140, 140) -- what it is bent now
				local a0, a1 = pair(a, b, CFrame.fromMatrix(at, x, y))
				local c = Instance.new("HingeConstraint")
				c.Name, c.Attachment0, c.Attachment1 = "Ragdoll_" .. b.Name, a0, a1
				c.LimitsEnabled, c.LowerAngle, c.UpperAngle, c.Restitution = true, math.min(how[2] - bent, -4), math.max(how[3] - bent, 4), 0
				c.ActuatorType, c.AngularVelocity, c.MotorMaxTorque = Enum.ActuatorType.Motor, 0, 30 -- stiff joints: friction
				c.Parent = a
			end
			motor.Enabled = false
		end
	end
	-- the server moves every piece
	for _, p in ipairs(limbs) do pcall(function() p:SetNetworkOwner(nil) end) end
	pcall(function() root:SetNetworkOwner(nil) end)

	-- it falls the way it was going, and a little the way it was hit
	local push = opts and opts.push
	if not push then
		local from = char:GetAttribute("LastHitFrom")
		local d = typeof(from) == "Vector3" and (hips.Position - from) * Vector3.new(1, 0, 1) or Vector3.new(char:GetAttribute("LastHitDirX") or 0, 0, char:GetAttribute("LastHitDirZ") or 0)
		push = d.Magnitude > 0.05 and d.Unit * 9 or Vector3.zero
	end
	local flat = Vector3.new(was.X, 0, was.Z)
	if flat.Magnitude > 22 then flat = flat.Unit * 22 end
	local v = flat * 0.7 + push + Vector3.new(0, math.clamp(was.Y, -60, 4), 0)
	local spin = push.Magnitude > 0.5 and Vector3.yAxis:Cross(push.Unit) * 3 or Vector3.zero
	for _, p in ipairs(limbs) do p.AssemblyLinearVelocity, p.AssemblyAngularVelocity = v, p == hips and spin or Vector3.zero end

	-- never faster than a falling body; when it lies still it stays there
	local t0, still = os.clock(), 0
	local con
	con = RunService.Heartbeat:Connect(function(dt)
		if not char:IsDescendantOf(workspace) or not hips.Parent then con:Disconnect() return end
		local top = 0
		for _, p in ipairs(limbs) do
			if p.Parent then
				local q, w = p.AssemblyLinearVelocity, p.AssemblyAngularVelocity
				local h = Vector3.new(q.X, 0, q.Z)
				local bad = q.Y > 16 or h.Magnitude > 34
				if bad then p.AssemblyLinearVelocity = (h.Magnitude > 34 and h.Unit * 34 or h) + Vector3.new(0, math.min(q.Y, 16), 0) end
				if w.Magnitude > 14 then p.AssemblyAngularVelocity = w.Unit * 14 end
				top = math.max(top, q.Magnitude)
			end
		end
		local t = os.clock() - t0
		still = top < (t > 3 and 5 or 1.6) and still + dt or 0
		if t > 0.6 and still > 0.35 then
			con:Disconnect()
			for _, p in ipairs(limbs) do if p.Parent then p.Anchored, p.CanCollide = true, false end end
		end
	end)
	return true
end

-- a living player's own body: the world is solid, the dead are not
function Ragdoll.living(char)
	groups()
	local function set(d) if d:IsA("BasePart") and d.CollisionGroup == "Default" then d.CollisionGroup = Ragdoll.LIVING end end
	for _, d in ipairs(char:GetDescendants()) do set(d) end
	char.DescendantAdded:Connect(function(d) if not char:GetAttribute("Limp") then set(d) end end)
end
return Ragdoll
