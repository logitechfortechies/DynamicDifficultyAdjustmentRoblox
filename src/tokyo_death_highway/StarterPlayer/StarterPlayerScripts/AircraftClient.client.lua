--!nocheck
-- AircraftClient (client, match places; Dec 11 2026, real flight Dec 26 2026)
-- The helicopters of AircraftService:
--   * For everyone nearby: rotors turn with the RPM attribute (blur disc at speed), rotor sound, beacons blink, rotor wash over the ground.
--   * For the pilot: this machine owns the body and works out the forces on it (Chassis.FlightForce, FlightRot). Nothing moves it but the rotor:
--       the lift goes along the mast, so tilting it is the only way to go anywhere, and tilting too far costs height;
--       air drag (much more sideways than nose first), weight, more lift at speed (clean air) and close to the ground (a cushion);
--       coming down fast and straight the rotor falls into its own wash; turning at speed means banking;
--       no engine: hold the lever down and the air keeps the rotor turning, pull it up late and it sets you down (autorotation);
--       no tail rotor: it turns round itself, the more lift the faster.
--     W / S nose down / up   A / D roll   mouse: the nose follows   Space / Shift lever up / down (let go: it holds the height)
--     LMB weapon, Q next weapon, RMB zoom (MountedGunClient)   C seat (VehicleCrew)   hold X: get out
--   The card in the lower right corner is VehicleCrew's; _G.FLIGHT_WARN = { text, quiet } is what it says in red.
local RS = game:GetService("ReplicatedStorage")
local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
if not require(Modules:WaitForChild("PlaceConfig")).isMatch() then return end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local CAS = game:GetService("ContextActionService")
local PPS = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")
local T = require(Modules:WaitForChild("GunshipTune"))
local Keybinds = require(Modules:WaitForChild("Keybinds"))
local VData = require(Modules:WaitForChild("VehicleData"))
local player = Players.LocalPlayer
local vehicles = workspace:WaitForChild("Vehicles", 60)
local control = HG:WaitForChild("Remotes"):WaitForChild("GunshipControl", 60)
if not vehicles or not control then return end

local ROTOR_SOUND = "rbxassetid://18630771616"
local R, D = math.rad, math.deg

local function isHeli(m) return m and m:GetAttribute("Kind") == "heli" end
local function frameOf(m)
	local ch = m:FindFirstChild("Chassis")
	local t = ch and ch:GetAttribute("ChToVeh")
	if typeof(t) == "CFrame" then return ch.CFrame * t end
	return nil
end
local function wrap(a) return (a + math.pi) % (math.pi * 2) - math.pi end

---------------------------------------------------------------------------- visuals for every gunship
local vis = setmetatable({}, { __mode = "k" })
local function visOf(m)
	local v = vis[m]
	if v ~= nil then return v end
	local ch = m:FindFirstChild("Chassis")
	if not ch then return nil end
	v = { rotors = {}, beacons = {}, phase = 0 }
	for _, n in ipairs({ "RotorMain", "RotorTail" }) do
		local mo = ch:FindFirstChild("Motor_" .. n)
		local pm = m:FindFirstChild(n)
		if mo and pm then
			table.insert(v.rotors, { motor = mo, axis = pm:GetAttribute("Axis") or Vector3.yAxis, rate = n == "RotorTail" and 5.2 or 1.6, angle = 0, main = n == "RotorMain", pivot = pm.PrimaryPart })
		end
	end
	local lights = m:FindFirstChild("Lights")
	v.lamps = {}
	for _, n in ipairs({ "BeaconTop", "NavPort", "NavStbd", "TailLight", "Searchlight" }) do
		local b = lights and lights:FindFirstChild(n)
		local l = b and b:FindFirstChildWhichIsA("Light")
		if l then if n == "BeaconTop" then table.insert(v.beacons, l) else v.lamps[#v.lamps + 1] = l end end
	end
	-- rotor blur disc and sound (local)
	local main
	for _, r in ipairs(v.rotors) do if r.main then main = r end end
	if main and main.pivot then
		local disc = Instance.new("Part")
		disc.Name = "RotorBlur"
		disc.Shape = Enum.PartType.Cylinder
		local rad = (main.pivot.Parent:GetAttribute("Radius") or 32) * 2
		disc.Size = Vector3.new(0.12, rad, rad)
		disc.Anchored = false
		disc.CanCollide = false
		disc.CanQuery = false
		disc.CanTouch = false
		disc.Massless = true
		disc.CastShadow = false
		disc.Material = Enum.Material.SmoothPlastic
		disc.Color = Color3.fromRGB(26, 28, 26)
		disc.Transparency = 1
		disc.CFrame = main.pivot.CFrame * CFrame.new(0, 0.35, 0) * CFrame.Angles(0, 0, math.rad(90))
		local w = Instance.new("WeldConstraint")
		w.Part0 = main.pivot
		w.Part1 = disc
		w.Parent = disc
		disc.Parent = m
		v.disc = disc
	end
	local s = Instance.new("Sound")
	s.Name = "RotorLoop"
	s.SoundId = ROTOR_SOUND
	s.Looped = true
	s.Volume = 0
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 50
	s.RollOffMaxDistance = 1300
	s.Parent = ch
	v.sound = s
	-- rotor wash: dust where the downdraft hits the ground
	local wash = Instance.new("Part")
	wash.Name = "RotorWash"
	wash.Anchored = true
	wash.CanCollide = false
	wash.CanQuery = false
	wash.CanTouch = false
	wash.Transparency = 1
	wash.Size = Vector3.new(50, 1, 50)
	wash.Parent = workspace:FindFirstChild("VehicleFX") or workspace
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(120, 112, 98))
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 1) })
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 4), NumberSequenceKeypoint.new(1, 12) })
	e.Lifetime = NumberRange.new(0.8, 1.6)
	e.Speed = NumberRange.new(20, 34)
	e.SpreadAngle = Vector2.new(80, 10)
	e.EmissionDirection = Enum.NormalId.Top
	e.Rate = 0
	e.Parent = wash
	v.wash, v.washEmitter = wash, e
	m.AncestryChanged:Connect(function()
		if not m.Parent then wash:Destroy() end
	end)
	vis[m] = v
	return v
end

local washParams = RaycastParams.new()
washParams.FilterType = Enum.RaycastFilterType.Exclude

local function stepVisuals(dt)
	local cam = workspace.CurrentCamera.CFrame.Position
	local t = workspace:GetServerTimeNow()
	for _, m in ipairs(vehicles:GetChildren()) do
		if isHeli(m) then
			local v = visOf(m)
			local ch = m:FindFirstChild("Chassis")
			if v and ch and (ch.Position - cam).Magnitude < 1400 then
				local rpm = m:GetAttribute("RPM") or 0
				v.rpm = (v.rpm or 0) + (rpm - (v.rpm or 0)) * math.min(1, dt * 3)
				for _, r in ipairs(v.rotors) do
					r.angle = (r.angle + v.rpm * r.rate * math.pi * 2 * dt) % (math.pi * 2)
					r.motor.Transform = CFrame.fromAxisAngle(r.axis, r.angle)
				end
				if v.disc then v.disc.Transparency = 1 - math.clamp((v.rpm - 0.5) * 2, 0, 1) * 0.07 end
				if v.sound then
					if v.rpm > 0.02 and not v.sound.IsPlaying then v.sound:Play() end
					v.sound.Volume = 2.4 * math.clamp(v.rpm * 1.3, 0, 1)
					-- it labours when it pulls: more lever, a lower and louder beat
					v.sound.PlaybackSpeed = 0.5 + 0.5 * v.rpm - 0.05 * math.clamp(((m:GetAttribute("Lever") or 0.6) - 0.6) * 2, -1, 1)
					if v.rpm <= 0.02 and v.sound.IsPlaying then v.sound:Stop() end
				end
				local power = m:GetAttribute("Engine") == true
				local on = power and (t % 1.1) < 0.12
				for _, b in ipairs(v.beacons) do b.Enabled = on end
				if v.power ~= power then v.power = power for _, l in ipairs(v.lamps) do l.Enabled = power end end
				-- rotor wash
				if v.washEmitter then
					washParams.FilterDescendantsInstances = { m }
					local hit = v.rpm > 0.5 and workspace:Raycast(ch.Position, Vector3.new(0, -60, 0), washParams)
					if hit then
						v.wash.CFrame = CFrame.new(hit.Position)
						v.washEmitter.Rate = 60 * v.rpm * (1 - math.clamp(hit.Distance / 60, 0, 1))
					else
						v.washEmitter.Rate = 0
					end
				end
			end
		end
	end
end

---------------------------------------------------------------------------- the pilot
local G = 45 -- studs/s2: gravity as it feels at this scale (4 studs = 1 m). The world's own 196 is carried away by the same force.
local fly = nil -- { model, ch, force, rot, F, ... }
local holdE = nil
local lastLever, sentLever = 0, -1

local function sink() return Enum.ContextActionResult.Sink end
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude

local function startFlying(m)
	local ch = m:FindFirstChild("Chassis")
	local d = VData.air(m)
	if not ch or not d then return end
	local look = ch.CFrame.LookVector
	fly = { model = m, ch = ch, force = ch:FindFirstChild("FlightForce"), rot = ch:FindFirstChild("FlightRot"), F = d.fly, rest = d.chassis[5],
		yaw = math.atan2(-look.X, -look.Z), pitch = 0, roll = 0, vp = 0, vr = 0, vy = 0, lever = 0, thrust = 0, wash = 0, t0 = os.clock(), hist = {} }
	PPS.Enabled = false
	-- Space lifts here: keep it from reaching the jump (which would throw you out)
	CAS:BindActionAtPriority("TLN_GunshipKeys", sink, false, 3000, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)
end

local function stopFlying()
	if not fly then return end
	if fly.force then fly.force.Enabled = false end
	if fly.rot then fly.rot.Enabled = false end
	fly = nil
	_G.FLIGHT_WARN = nil
	PPS.Enabled = true
	CAS:UnbindAction("TLN_GunshipKeys")
	holdE = nil
end

local function leaveKey(input) return Keybinds.is(input, "VehicleLeave") or input.KeyCode == Enum.KeyCode.ButtonX end
UIS.InputBegan:Connect(function(input)
	if fly and not UIS:GetFocusedTextBox() and leaveKey(input) then holdE = os.clock() end
end)
UIS.InputEnded:Connect(function(input)
	if leaveKey(input) then holdE = nil end
end)

-- a heavy thing follows what the stick asks for: it gathers speed, and it stops turning late
local function follow(x, v, want, rate, dt)
	local a = math.clamp((want - x) * 7 - v * 4.6, -rate * 3.4, rate * 3.4)
	v = math.clamp(v + a * dt, -rate, rate)
	return x + v * dt, v
end

local function step(dt)
	local f = fly
	local m, ch, F = f.model, f.ch, f.F
	local force, rot = f.force, f.rot
	if not force or not rot or not m.Parent or m:GetAttribute("Wreck") then return end
	local typing = UIS:GetFocusedTextBox() ~= nil or _G.MENU_OPEN or _G.OVERLAY_OPEN
	local function key(k) return not typing and UIS:IsKeyDown(k) end
	local fwd = (key(Enum.KeyCode.W) and 1 or 0) - (key(Enum.KeyCode.S) and 1 or 0)
	local side = (key(Enum.KeyCode.D) and 1 or 0) - (key(Enum.KeyCode.A) and 1 or 0)
	local up = (key(Enum.KeyCode.Space) and 1 or 0) - ((key(Enum.KeyCode.LeftShift) or key(Enum.KeyCode.RightShift)) and 1 or 0)
	local rpm = m:GetAttribute("RPM") or 0
	f.rpm = (f.rpm or rpm) + (rpm - (f.rpm or rpm)) * math.min(1, dt * 6)
	rpm = f.rpm
	local engine = m:GetAttribute("Engine") == true
	local tail = (m:GetAttribute("Mod_Tail") or 1) > 0
	local pos, v = ch.Position, ch.AssemblyLinearVelocity
	-- a bump: how much of the speed is gone inside a fifth of a second. The server works out what that broke
	local t = os.clock()
	local h = f.hist
	if not h[1] or t - h[#h].t > 0.02 then h[#h + 1] = { t = t, v = v } end
	while h[1] and t - h[1].t > 0.2 do table.remove(h, 1) end
	local dv = h[1] and (v - h[1].v).Magnitude or 0
	if f.bump then
		f.bump.dv = math.max(f.bump.dv, dv)
		if t - f.bump.t > 0.16 then control:FireServer("hit", f.bump.dv) f.bump, f.hitAt = nil, t table.clear(h) end
	elseif dv > 24 and t - f.t0 > 1.5 and t - (f.hitAt or 0) > 0.4 then f.bump, f.hold = { t = t, dv = dv }, nil end
	groundParams.FilterDescendantsInstances = { m, player.Character, workspace:FindFirstChild("Enemies"), workspace:FindFirstChild("Allies") }
	local g = workspace:Raycast(pos, Vector3.new(0, -400, 0), groundParams)
	local agl = g and math.max(0, pos.Y - g.Position.Y - f.rest) or 400
	f.agl = agl
	local grounded = agl < 0.9
	local Hcf = CFrame.Angles(0, f.yaw, 0)
	local lv = Hcf:VectorToObjectSpace(v) -- x right, -z forward
	local vf, vs = -lv.Z, lv.X
	local vh = math.sqrt(vf * vf + vs * vs)

	-- the nose: it goes where you look; at speed only as fast as the bank can carry it round
	local cl = workspace.CurrentCamera.CFrame.LookVector
	local err = wrap(math.atan2(-cl.X, -cl.Z) - f.yaw)
	local fast = math.clamp(vf / 60, 0, 1)
	local maxYaw = R(F.yaw) * (1 - fast) + math.min(R(F.yaw), G * math.tan(R(F.roll)) / math.max(vf, 20)) * fast
	local wantYaw = grounded and 0 or math.clamp(err * 2.2, -maxYaw, maxYaw)
	if not tail then wantYaw = f.vy + (2.6 * math.max(f.lever, 0) * rpm - f.vy * 0.4) * dt * 1.2 end -- nothing holds it against the rotor any more
	f.vy += math.clamp(wantYaw - f.vy, -R(F.yaw) * 2.2 * dt, R(F.yaw) * 2.2 * dt)
	f.yaw = wrap(f.yaw + f.vy * dt)

	-- the stick: how far it leans. Hands off, it levels itself and leans a little against the way it is still going
	local wantP, wantR
	if fwd ~= 0 then wantP = fwd > 0 and -R(F.pitch) or R(F.pitch * 0.72) else wantP = R(math.clamp(vf * 0.34, -9, 11)) end
	if side ~= 0 then wantR = -R(F.roll * 0.62) * side else wantR = R(math.clamp(vs * 0.5, -9, 9)) end
	wantR += math.atan(f.vy * math.max(vf, 0) / G) * fast * (tail and 1 or 0) -- into the turn
	wantR = math.clamp(wantR, -R(F.roll), R(F.roll))
	if grounded then wantP, wantR = 0, 0 end
	local hands = math.clamp(rpm * 1.4 - 0.4, 0, 1) -- a slow rotor hardly answers
	f.pitch, f.vp = follow(f.pitch, f.vp, wantP * hands, R(F.rate), dt)
	f.roll, f.vr = follow(f.roll, f.vr, wantR * hands, R(F.rate) * 1.25, dt)
	local att = Hcf * CFrame.Angles(f.pitch, 0, 0) * CFrame.Angles(0, 0, f.roll)

	-- what the rotor can lift now
	local people = 0
	for _, s in ipairs(m.Seats:GetChildren()) do if s.Occupant then people += 1 end end
	local can = G * (F.lift - 0.012 * people) * rpm * rpm
	can *= 1 + 0.16 * math.clamp(vh / 55, 0, 1) -- clean air
	can *= 1 + 0.2 * math.clamp(1 - agl / F.rotor, 0, 1) -- the cushion over the ground
	local sinking = v.Y < -26 and vh < 24 and agl > 12 and f.lever > 0.35 and engine
	f.wash = math.clamp(f.wash + (sinking and dt * 0.9 or -dt * 1.4), 0, 1)
	can *= 1 - 0.55 * f.wash
	-- the lever: up, down, or hold the height by itself
	local lean = math.max(att.UpVector.Y, 0.35)
	local lever
	if engine then
		local climb = up > 0 and 34 or up < 0 and -30 or 0
		if up == 0 then
			f.hold = f.hold or pos.Y + v.Y * 0.5
			climb = math.clamp((f.hold - pos.Y) * 0.9, -12, 12)
		else f.hold = nil end
		if pos.Y - (g and g.Position.Y or pos.Y - 400) > T.CEILING then climb = math.min(climb, -6) f.hold = nil end
		lever = (G + math.clamp((climb - v.Y) * 1.5, -22, 26)) / lean / math.max(can, 1)
		if grounded and up <= 0 then lever = 0.08 f.hold = nil end
	else -- no engine: your hand is on it
		lever = up > 0 and 1 or up < 0 and 0 or 0.12
		f.hold = nil
	end
	lever = math.clamp(lever, 0, 1)
	f.lever += math.clamp(lever - f.lever, -1.6 * dt, 1.3 * dt)
	f.thrust += (can * f.lever - f.thrust) * math.min(1, dt * 5) -- the blades need a moment

	-- all of it together
	local a = att.UpVector * f.thrust
	if not engine and v.Y < 0 then a += Vector3.new(0, math.min(-v.Y * 1.5, 36) * rpm, 0) end -- the turning rotor brakes the fall like a parachute
	local kf, ks, kv = G * math.tan(R(F.pitch)) / (F.top * F.top), 0.0065, 0.004
	a += Hcf:VectorToWorldSpace(Vector3.new(-vs * math.abs(vs) * ks - vs * 0.12, 0, (vf * math.abs(vf) * kf + vf * 0.03)))
	a -= Vector3.new(0, v.Y * math.abs(v.Y) * kv, 0)
	local B = T.BOUNDS
	local push = Vector3.new(pos.X < B.minX and 1 or (pos.X > B.maxX and -1 or 0), 0, pos.Z < B.minZ and 1 or (pos.Z > B.maxZ and -1 or 0))
	if push.Magnitude > 0 then a += push.Unit * 34 end
	local mass, W = ch.AssemblyMass, workspace.Gravity
	rot.MaxTorque = mass * 7000
	if grounded and f.thrust * lean < G then -- on its wheels: the lift only takes weight off them
		force.Force = Vector3.new(0, mass * W * math.clamp(f.thrust / G, 0, 1), 0)
		rot.Enabled = f.thrust > G * 0.55
	else
		force.Force = (a + Vector3.new(0, W - G, 0)) * mass
		rot.Enabled = true
	end
	rot.CFrame = att
	force.Enabled = true

	-- the server wants to know how hard it pulls (fuel, rotor speed), everybody hears it
	if os.clock() - lastLever > 0.2 and math.abs(f.lever - sentLever) > 0.03 then
		lastLever, sentLever = os.clock(), f.lever
		control:FireServer("coll", f.lever)
	end
	-- get out: hold X (on the ground or low and slow)
	if holdE and os.clock() - holdE > 0.45 then
		holdE = nil
		if agl < 8 and v.Magnitude < 12 then
			local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if hum then _G.SEAT_LEFT = os.clock() hum.Sit = false end
		else f.warnUntil = os.clock() + 2 end
	end
	local fuel = (m:GetAttribute("Fuel") or 0) / math.max(1, m:GetAttribute("FuelMax") or 1)
	_G.FLIGHT_WARN = m:GetAttribute("OutOfBounds") and { "TURN BACK, YOU ARE LEAVING THE AREA" }
		or f.warnHit and os.clock() < f.warnHit and { "THE ROTOR HITS SOMETHING" }
		or engine and rpm < 0.92 and { ("ROTOR  %d%%"):format(math.floor(rpm * 100)), true }
		or fuel <= 0 and { "NO FUEL.  GLIDE DOWN, PULL UP LATE" }
		or f.wash > 0.35 and { "SINKING.  FLY FORWARD" }
		or engine and up == 0 and f.lever > 0.985 and v.Y < -5 and { "TOO MUCH LEAN.  IT CANNOT HOLD THE HEIGHT" }
		or fuel < 0.2 and { "LOW FUEL.  BACK TO THE PAD" }
		or f.warnUntil and os.clock() < f.warnUntil and { "LAND FIRST" } or nil
end

RunService.PreSimulation:Connect(function(dt)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	local m = seat and seat.Name == "Pilot" and seat.Parent and seat.Parent.Parent
	if m and m.Parent == vehicles and isHeli(m) and char:GetAttribute("Downed") ~= true then
		if not fly or fly.model ~= m then
			stopFlying()
			startFlying(m)
		end
		if fly then step(math.min(dt, 1 / 20)) end
	elseif fly then
		stopFlying()
	end
end)

RunService.RenderStepped:Connect(function(dt) stepVisuals(dt) end)

-- the blades hit something: sparks where it was, and the whole machine jumps
local fxRemote = HG.Remotes:WaitForChild("GunshipFx", 30)
if fxRemote then fxRemote.OnClientEvent:Connect(function(d)
	if type(d) ~= "table" or d.kind ~= "strike" or typeof(d.pos) ~= "Vector3" then return end
	if (d.pos - workspace.CurrentCamera.CFrame.Position).Magnitude > 700 then return end
	local p = Instance.new("Attachment")
	p.WorldPosition = d.pos
	p.Parent = workspace.Terrain
	for _, k in ipairs({ { "sparks_main", Color3.fromRGB(255, 196, 120), 0.7, 0.35, 34, 1, 26 }, { "smoke_main", Color3.fromRGB(96, 92, 86), 2.4, 1.2, 9, 0, 8 } }) do
		local e = Instance.new("ParticleEmitter")
		e.Texture, e.Color, e.LightEmission, e.LightInfluence = "rbxasset://textures/particles/" .. k[1] .. ".dds", ColorSequence.new(k[2]), k[6], 1 - k[6]
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, k[3]), NumberSequenceKeypoint.new(1, k[6] == 1 and 0 or k[3] * 2.6) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime, e.Speed, e.SpreadAngle, e.Rate = NumberRange.new(k[4] * 0.6, k[4]), NumberRange.new(k[5] * 0.5, k[5]), Vector2.new(180, 180), 0
		e.Acceleration, e.Parent = Vector3.new(0, k[6] == 1 and -50 or 3, 0), p
		e:Emit(k[7])
	end
	game:GetService("Debris"):AddItem(p, 1.6)
	if fly and fly.model == d.m then
		fly.warnHit = os.clock() + 0.8
		if _G.TriggerCameraShake then _G.TriggerCameraShake(0.7, 0.25) end
	end
end) end
player.CharacterRemoving:Connect(stopFlying)

-- (cam 1) Dec 24 2026
