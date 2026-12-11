-- VehicleClient (Nov 20 2026)
--
-- * Drives the HMV you're driving: raycast suspension, tyre grip and engine on this machine
--   (VehicleService gives the driver network ownership). Controls are Roblox's vehicle
--   controls: W/S (or the stick / thumbstick) throttle and brake, A/D steer. Jump gets out.
-- * Animates every nearby HMV for everyone: wheels spin, steer and follow the suspension,
--   doors swing when someone gets in or out (Door_<name> attributes from the server).

local RS = game:GetService("ReplicatedStorage")
local HG = RS:WaitForChild("HorrorGame")
if not require(HG:WaitForChild("Modules"):WaitForChild("PlaceConfig")).isMatch() then return end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Tune = require(HG.Modules:WaitForChild("VehicleTune"))
local player = Players.LocalPlayer
local folder = workspace:WaitForChild("Vehicles", 60)
if not folder then return end

local function now() return workspace:GetServerTimeNow() end

local cache = setmetatable({}, { __mode = "k" })

local function info(m)
	local c = cache[m]
	if c then return c end
	local ch = m:FindFirstChild("Chassis")
	local toVeh = ch and ch:GetAttribute("ChToVeh")
	if not ch or not toVeh then return nil end
	c = { model = m, ch = ch, toVeh = toVeh, wheels = {}, doors = {}, steer = 0 }
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = { m }
	c.ray = rp
	for _, mo in ipairs(ch:GetChildren()) do
		if mo:IsA("Motor6D") and mo.Part1 then
			local pm = mo.Part1.Parent
			local kind = pm:GetAttribute("Kind")
			if kind == "wheel" then
				-- wheel centre in vehicle space
				local p = (toVeh:Inverse() * mo.C0).Position
				table.insert(c.wheels, { motor = mo, x = p.X, z = p.Z, r = pm:GetAttribute("Radius") or 1.86,
					front = pm:GetAttribute("Front") == true, axis = pm:GetAttribute("Axis") or Vector3.new(-1, 0, 0), spin = 0, dy = 0 })
			elseif kind == "hinge" then
				table.insert(c.doors, { motor = mo, name = pm.Name, angle = math.rad(pm:GetAttribute("Angle") or 70) })
			end
		end
	end
	c.seat = m:FindFirstChild("Seats") and m.Seats:FindFirstChild("DriveSeat")
	cache[m] = c
	return c
end

---------------------------------------------------------------------------
-- driving (the local driver only)
---------------------------------------------------------------------------
local function drive(c, dt, thr, steer)
	local ch = c.ch
	if ch.Anchored then return end
	local mass = ch.AssemblyMass
	local g = workspace.Gravity
	local frame = ch.CFrame * c.toVeh
	local up, fwd = frame.UpVector, frame.LookVector
	local vel = ch.AssemblyLinearVelocity
	local vlong = vel:Dot(fwd)
	local sk = math.clamp(math.abs(vlong) / Tune.MAX_SPEED, 0, 1)
	local maxSteer = Tune.STEER_MAX + (Tune.STEER_MIN - Tune.STEER_MAX) * sk
	c.steer += (steer * maxSteer - c.steer) * math.min(1, dt * 6)
	local share = mass / 4
	local k = share * g / Tune.REST_COMP
	local damp = Tune.DAMP * 2 * math.sqrt(k * share)
	local L0 = Tune.MOUNT_Y + Tune.REST_COMP
	local grounded = 0
	for _, w in ipairs(c.wheels) do
		local mount = frame * Vector3.new(w.x, Tune.MOUNT_Y, w.z)
		local hit = workspace:Raycast(mount, -up * (Tune.MOUNT_Y + Tune.TRAVEL), c.ray)
		if hit then
			grounded += 1
			local d = (hit.Position - mount).Magnitude
			local vUp = ch:GetVelocityAtPosition(mount):Dot(up)
			local F = math.max(k * (L0 - d) - damp * vUp, 0)
			ch:ApplyImpulseAtPosition(up * F * dt, hit.Position)
			-- tyre
			local wf = fwd
			if w.front then wf = CFrame.fromAxisAngle(up, -c.steer):VectorToWorldSpace(fwd) end
			local n = hit.Normal
			wf = wf - n * wf:Dot(n)
			if wf.Magnitude < 1e-3 then wf = fwd end
			wf = wf.Unit
			local wr = wf:Cross(n).Unit
			local pv = ch:GetVelocityAtPosition(hit.Position)
			local vlat, vlg = pv:Dot(wr), pv:Dot(wf)
			local jl = -vlat * share * math.min(1, Tune.GRIP * dt)
			local jf
			if thr ~= 0 then
				if vlg * thr < -1 then
					jf = -math.sign(vlg) * math.min(Tune.BRAKE * dt, math.abs(vlg)) * share
				else
					local cap = thr > 0 and Tune.MAX_SPEED or Tune.MAX_REVERSE
					jf = math.abs(vlong) < cap and thr * Tune.ACCEL * dt * share or 0
				end
			else
				jf = -vlg * math.min(1, Tune.ROLL * dt) * share
			end
			local maxJ = Tune.MU * F * dt
			local mag = math.sqrt(jl * jl + jf * jf)
			if mag > maxJ and mag > 0 then
				jl, jf = jl * maxJ / mag, jf * maxJ / mag
			end
			ch:ApplyImpulseAtPosition(wr * jl + wf * jf, hit.Position + up * 0.8)
		end
	end
	-- damp roll / pitch spin (keeps it planted over kerbs); a little yaw damping when slow
	local av = ch.AssemblyAngularVelocity
	local yaw = av:Dot(up)
	local tilt = av - up * yaw
	local kd = math.min(1, Tune.ANG_DAMP * dt)
	if grounded == 0 then kd *= 0.3 end
	ch.AssemblyAngularVelocity = up * yaw * (1 - (math.abs(vlong) < 4 and kd or 0)) + tilt * (1 - kd)
end

RunService.PreSimulation:Connect(function(dt)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	if not seat or seat.Name ~= "DriveSeat" or not seat:IsA("VehicleSeat") then return end
	local m = seat.Parent and seat.Parent.Parent -- Vehicles.<model>.Seats.DriveSeat
	if not m or m.Parent ~= folder then return end
	local c = info(m)
	if not c then return end
	if char:GetAttribute("Downed") == true then
		drive(c, math.min(dt, 1 / 20), 0, 0) -- a downed driver has no control: the HMV rolls to a stop
		return
	end
	drive(c, math.min(dt, 1 / 20), seat.ThrottleFloat, seat.SteerFloat)
end)

-- Dec 11: no "Ride" / "Drive" prompts while you're already in a seat (local only)
local promptsHidden = false
local function setPrompts(hidden)
	if hidden == promptsHidden then return end
	promptsHidden = hidden
	for _, pr in ipairs(folder:GetDescendants()) do
		if pr:IsA("ProximityPrompt") then pr.Enabled = not hidden end
	end
end
RunService.Heartbeat:Connect(function()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	setPrompts(hum ~= nil and hum.SeatPart ~= nil)
end)
folder.DescendantAdded:Connect(function(d)
	if promptsHidden and d:IsA("ProximityPrompt") then d.Enabled = false end
end)

---------------------------------------------------------------------------
-- visuals for every nearby vehicle
---------------------------------------------------------------------------
local function doorK(e)
	if e < 0 then return 0 end
	if e < 0.35 then return e / 0.35 end
	if e < 1.0 then return 1 end
	if e < 1.5 then return 1 - (e - 1.0) / 0.5 end
	return 0
end

RunService.RenderStepped:Connect(function(dt)
	local cam = workspace.CurrentCamera.CFrame.Position
	local t = now()
	for _, m in ipairs(folder:GetChildren()) do
		local c = info(m)
		if c and (c.ch.Position - cam).Magnitude < 350 then
			local ch = c.ch
			local frame = ch.CFrame * c.toVeh
			local up = frame.UpVector
			local vlong = ch.AssemblyLinearVelocity:Dot(frame.LookVector)
			local steer = c.seat and c.seat.SteerFloat or 0
			c.vsteer = (c.vsteer or 0) + (steer * Tune.STEER_MAX - (c.vsteer or 0)) * math.min(1, dt * 6)
			for _, w in ipairs(c.wheels) do
				local dy = 0
				if not ch.Anchored then
					local mount = frame * Vector3.new(w.x, Tune.MOUNT_Y, w.z)
					local hit = workspace:Raycast(mount, -up * (Tune.MOUNT_Y + Tune.TRAVEL), c.ray)
					dy = hit and math.clamp(Tune.MOUNT_Y - (hit.Position - mount).Magnitude, -Tune.TRAVEL, 1.2) or -Tune.TRAVEL
				end
				w.dy += (dy - w.dy) * math.min(1, dt * 20)
				w.spin = (w.spin + vlong / w.r * dt) % (math.pi * 2)
				local st = w.front and CFrame.Angles(0, -c.vsteer, 0) or CFrame.new()
				w.motor.Transform = CFrame.new(0, w.dy, 0) * st * CFrame.fromAxisAngle(w.axis, w.spin)
			end
			for _, d in ipairs(c.doors) do
				local at = m:GetAttribute("Door_" .. d.name)
				local kk = at and doorK(t - at) or 0
				d.motor.Transform = CFrame.fromAxisAngle(Vector3.yAxis, d.angle * kk)
			end
		end
	end
end)
