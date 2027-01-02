--!nocheck
-- VehicleClient (Nov 20 2026; driving rebuilt Dec 22 2026)
--
-- * Drives the HMV you're driving with VehicleDrive (VehicleService gives the driver network ownership).
--   W/S throttle and brake, A/D steer, [Space] handbrake, [T] horn, [Z] lights, [X] get out (F or E gets in: VehicleDoor).
--   Gamepad: triggers and stick, A handbrake, X get out. Touch: the jump button gets you out.
-- * Draws every nearby HMV for everyone: wheels spin, steer and follow the springs, doors swing, brake and head
--   lights, skid marks, tyre smoke, dust off the road, the dials, and an engine that sounds like its revs.
-- * The driver's card in the HUD: speed, gear, revs and the keys.
-- (Dec 26 2026) tracks: road wheels turn and follow the ground, each track runs (three meshes a third of a link apart, one shown at a time),
--   dust behind, exhaust, clatter; the ramp opens for whoever gets in or out behind. Everyone aboard sees how much armour is left.
local RS = game:GetService("ReplicatedStorage")
local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
if not require(Modules:WaitForChild("PlaceConfig")).isMatch() then return end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local CAS = game:GetService("ContextActionService")
local Debris = game:GetService("Debris")
local Tune = require(Modules:WaitForChild("VehicleTune"))
local Drive = require(Modules:WaitForChild("VehicleDrive"))
local VData = require(Modules:WaitForChild("VehicleData"))
local Keybinds = require(Modules:WaitForChild("Keybinds"))
local H = require(Modules:WaitForChild("HudLayout"))
local C = H.C
local player = Players.LocalPlayer
local folder = workspace:WaitForChild("Vehicles", 60)
if not folder then return end
local input = HG:WaitForChild("Remotes"):WaitForChild("VehicleInput", 60)

local KMH = 1.15 -- the clock (same as the Highway's truck card)
local SKID_SOUND = "rbxassetid://9120397746"  -- Pro Sound Effects, Vehicle Skid
local CRASH_SOUND = "rbxassetid://9116546326" -- Pro Sound Effects, Metal Crash
local DOOR_SOUND = "rbxassetid://142897445"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local info = Drive.info
local function now() return workspace:GetServerTimeNow() end

local function mySeat()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	local m = seat and seat.Parent and seat.Parent.Parent -- Vehicles.<model>.Seats.<seat>
	if not m or m.Parent ~= folder then return nil end
	return seat, m, char, hum
end

---------------------------------------------------------------------------
-- driving (the local driver only)
---------------------------------------------------------------------------
local hand = false
local function setHand(on)
	if on == hand then return end
	hand = on
	if input then input:FireServer("hand", on) end
end
local function handbrake(_, state)
	setHand(state == Enum.UserInputState.Begin)
	return Enum.ContextActionResult.Sink -- Space does not throw the driver out any more
end

local controls, askAt = nil, 0
local StarterPlayer = game:GetService("StarterPlayer")
local function hands() -- what the player really presses: keyboard, stick or thumb. Never waits for anything: the springs and the brakes hang on it
	if UIS:GetFocusedTextBox() or _G.INVENTORY_OPEN or _G.MENU_OPEN then return 0, 0 end
	local function key(a, b) return UIS:IsKeyDown(a) or UIS:IsKeyDown(b) end
	local K = Enum.KeyCode
	local thr = (key(K.W, K.Up) and 1 or 0) - (key(K.S, K.Down) and 1 or 0)
	local steer = (key(K.D, K.Right) and 1 or 0) - (key(K.A, K.Left) and 1 or 0)
	if thr ~= 0 or steer ~= 0 then return thr, steer end
	if not controls and os.clock() > askAt then
		askAt = os.clock() + 3
		task.spawn(function()
			local ps = player:FindFirstChild("PlayerScripts")
			local m = ps and ps:FindFirstChild("PlayerModule") or StarterPlayer:FindFirstChild("PlayerModule") -- Roblox keeps it there now
			local ok, x = pcall(function() return m and require(m):GetControls() end)
			if ok and x then controls = x end
		end)
	end
	if not controls then return 0, 0 end
	local ok, v = pcall(controls.GetMoveVector, controls)
	if not ok or typeof(v) ~= "Vector3" then return 0, 0 end
	return math.clamp(-v.Z, -1, 1), math.clamp(v.X, -1, 1)
end
local driving = nil -- the record of the truck I'm driving
RunService.PreSimulation:Connect(function(dt)
	local seat, m, char = mySeat()
	local c = seat and seat.Name == "DriveSeat" and seat:IsA("VehicleSeat") and info(m) or nil
	if c ~= driving then
		if c then CAS:BindActionAtPriority("TLN_Handbrake", handbrake, false, 3000, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)
		else CAS:UnbindAction("TLN_Handbrake") setHand(false) end
		driving = c
	end
	if not c then return end
	local thr, steer = seat.ThrottleFloat, seat.SteerFloat
	if math.abs(thr) < 0.01 and math.abs(steer) < 0.01 then thr, steer = hands() end -- Roblox's seat controls sleep after a change of seats
	if char:GetAttribute("Downed") == true then thr, steer = 0, 0 end -- a downed driver has no control: it rolls to a stop
	-- two halves keep the springs calm at low frame rates
	dt = math.min(dt, 1 / 20)
	local n = dt > 1 / 45 and 2 or 1
	for _ = 1, n do Drive.step(c, dt / n, thr, steer, hand) end
end)

-- keys while seated
UIS.InputBegan:Connect(function(i, gp)
	if gp or _G.INVENTORY_OPEN or _G.MENU_OPEN then return end
	local seat, _, _, hum = mySeat()
	if not seat then return end
	if Keybinds.is(i, "VehicleLeave") or i.KeyCode == Enum.KeyCode.ButtonX then
		if _G.VEHICLE_BOARDING or seat.Name == "Pilot" then return end -- the pilot holds it (AircraftClient)
		_G.SEAT_LEFT = os.clock() -- the same key lies you down on foot
		hum.Sit = false
	elseif seat.Name == "DriveSeat" and input then
		if Keybinds.is(i, "Melee") or i.KeyCode == Enum.KeyCode.ButtonL3 then input:FireServer("horn", true)
		elseif Keybinds.is(i, "Shove") or i.KeyCode == Enum.KeyCode.DPadUp then input:FireServer("lights", true) end
	end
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
-- the driver's card
---------------------------------------------------------------------------
local card, speedT, gearT, revs, armourT, armourF
local function armourRow(parent, order)
	local row = Instance.new("Frame")
	row.BackgroundTransparency, row.Size, row.LayoutOrder, row.Parent = 1, UDim2.new(1, 0, 0, 16), order, parent
	armourT = H.text(row, H.track("ARMOUR"), { size = 12, color = C.SOFT, font = H.oswald(Enum.FontWeight.Medium), h = 16 })
	local _
	_, armourF = H.bar(parent, order + 1, 4)
end
local function stepArmour(m)
	if not armourF or not m then return end
	local hp, max = m:GetAttribute("WarHP"), m:GetAttribute("WarMaxHP")
	local f = hp and max and math.clamp(hp / max, 0, 1) or 0
	armourF.Size = UDim2.fromScale(f, 1)
	armourF.BackgroundColor3 = f < 0.3 and C.RED or C.SOFT
	armourT.Text = H.track(("ARMOUR  %d%%"):format(math.ceil(f * 100)))
	armourT.TextColor3 = f < 0.3 and C.RED or C.SOFT
end
local function buildCard(c)
	card = H.card(H.column("BottomLeft"), -20, nil, "DriveCard")
	H.stack(card, 5)
	H.kicker(card, c.data and c.data.name or "DRIVING", 1)
	if c.data then armourRow(card, 6) end
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 34)
	row.LayoutOrder = 2
	row.Parent = card
	speedT = H.text(row, "0", { size = 30, color = C.BONE or C.TEXT, font = H.oswald(Enum.FontWeight.Bold), h = 34 })
	gearT = H.text(row, "GEAR 1", { size = 15, color = C.SOFT, font = H.oswald(Enum.FontWeight.Medium), h = 34 })
	gearT.TextXAlignment = Enum.TextXAlignment.Right
	local _
	_, revs = H.bar(card, 3, 4)
	for n, list in ipairs(c.data and { { { "Space", "Brake" }, { Keybinds.keyName("VehicleLeave"), "Get out" }, { Keybinds.keyName("Shove"), "Lights" } } } or { { { "Space", "Handbrake" }, { Keybinds.keyName("VehicleLeave"), "Get out" } }, { { Keybinds.keyName("Melee"), "Horn" }, { Keybinds.keyName("Shove"), "Lights" } } }) do
		local keys = Instance.new("Frame")
		keys.BackgroundTransparency = 1
		keys.Size = UDim2.new(1, 0, 0, 22)
		keys.LayoutOrder = 3 + n
		keys.Parent = card
		local l = Instance.new("UIListLayout")
		l.FillDirection = Enum.FillDirection.Horizontal
		l.Padding = UDim.new(0, 12)
		l.SortOrder = Enum.SortOrder.LayoutOrder
		l.Parent = keys
		for i, k in ipairs(list) do H.keyHint(keys, k[1], k[2], 18, i) end
	end
end
local function stepCard(c)
	c = nil -- everything has the same card now, lower right (VehicleCrew)
	if not c then
		if card then card:Destroy() card = nil armourT, armourF = nil, nil end
		return
	end
	if not card then buildCard(c) end
	if c.data then stepArmour(c.model) end
	speedT.Text = ("%d KM/H"):format(math.floor(math.abs(c.speed) * KMH + 0.5))
	gearT.Text = Drive.dead(c) and "ENGINE OFF" or hand and "HANDBRAKE" or c.gear == -1 and "REVERSE" or "GEAR " .. c.gear
	gearT.TextColor3 = (Drive.dead(c) or hand) and C.RED or C.SOFT
	local f = math.clamp((c.rpm - 500) / (c.tune.REDLINE - 500), 0, 1)
	revs.Size = UDim2.fromScale(f, 1)
	revs.BackgroundColor3 = f > 0.88 and C.RED or C.SOFT
end

-- everyone else aboard: what it is and how it is doing
local ride, rideOf
local function stepRide(m)
	m = nil -- (VehicleCrew shows it now)
	local d = m and VData.of(m)
	if not d or not m:GetAttribute("WarHP") then m = nil end
	if m ~= rideOf then
		if ride then ride:Destroy() ride = nil armourT, armourF = nil, nil end
		rideOf = m
		if m then
			ride = H.card(H.column("BottomLeft"), -21, nil, "RideCard")
			H.stack(ride, 5)
			H.kicker(ride, d.name, 1)
			armourRow(ride, 2)
			local keys = Instance.new("Frame")
			keys.BackgroundTransparency, keys.Size, keys.LayoutOrder, keys.Parent = 1, UDim2.new(1, 0, 0, 22), 5, ride
			H.keyHint(keys, Keybinds.keyName("VehicleLeave"), "Get out", 18, 1)
		end
	end
	if m then stepArmour(m) end
end

---------------------------------------------------------------------------
-- how every nearby vehicle looks and sounds
---------------------------------------------------------------------------
-- open for as long as the climb in takes (VehicleBoarding)
local function doorK(e)
	if e < 0.12 then return 0 end
	if e < 0.4 then return (e - 0.12) / 0.28 end
	if e < 1.15 then return 1 end
	if e < 1.5 then return 1 - (e - 1.15) / 0.35 end
	return 0
end

local function playAt(ch, id, vol, pitch, max)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = vol
	s.PlaybackSpeed = pitch or 1
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 14
	s.RollOffMaxDistance = max or 220
	s.Parent = ch
	s:Play()
	Debris:AddItem(s, 6)
end

local DUST = { Snow = Color3.fromRGB(226, 230, 236), Ice = Color3.fromRGB(226, 230, 236), Glacier = Color3.fromRGB(226, 230, 236), Sand = Color3.fromRGB(176, 156, 118),
	Mud = Color3.fromRGB(84, 66, 50), Ground = Color3.fromRGB(118, 98, 76), Grass = Color3.fromRGB(112, 104, 82), LeafyGrass = Color3.fromRGB(104, 98, 76) }
local TYRE_SMOKE = Color3.fromRGB(188, 186, 182)

-- what a tracked thing needs: dust behind each track, marks on soft ground, smoke out of the engine, the clatter
local function dressTracks(c)
	local ch, D = c.ch, c.data
	c.trail = {}
	for _, t in pairs(c.tracks) do
		local z = -1e9
		for _, w in ipairs(c.wheels) do if w.side == t.side then z = math.max(z, w.z) end end
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		local wide = c.wheeled and 0.55 or 1.05
		a0.CFrame, a1.CFrame = c.toVeh * CFrame.new(t.x - wide, 0.08, z), c.toVeh * CFrame.new(t.x + wide, 0.08, z)
		a0.Name, a1.Name, a0.Parent, a1.Parent = "TrackA", "TrackB", ch, ch
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = a0, a1
		tr.Color = ColorSequence.new(Color3.fromRGB(30, 26, 21))
		tr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.8, 0.72), NumberSequenceKeypoint.new(1, 1) })
		tr.LightInfluence, tr.LightEmission, tr.Lifetime, tr.MinLength, tr.Enabled, tr.Parent = 1, 0, 14, 1, false, ch
		local e = Instance.new("ParticleEmitter")
		e.Texture, e.LightInfluence, e.LightEmission = SMOKE, 1, 0
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.8), NumberSequenceKeypoint.new(1, 8.5) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.72), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime, e.Speed, e.SpreadAngle = NumberRange.new(1, 2.2), NumberRange.new(2, 6), Vector2.new(35, 35)
		e.Acceleration, e.Rotation, e.RotSpeed, e.Rate, e.Parent = Vector3.new(0, 2, 0), NumberRange.new(0, 360), NumberRange.new(-30, 30), 0, a1
		t.trail, t.dust = tr, e
	end
	c.exhaust = {}
	for _, a in ipairs(ch:GetChildren()) do
		if a:IsA("Attachment") and a.Name:find("^Exhaust") then
			local e = Instance.new("ParticleEmitter")
			e.Texture, e.LightInfluence, e.LightEmission = SMOKE, 1, 0
			e.Color = ColorSequence.new(Color3.fromRGB(58, 56, 54))
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 5) })
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.78), NumberSequenceKeypoint.new(1, 1) })
			e.Lifetime, e.Speed, e.SpreadAngle = NumberRange.new(0.8, 1.6), NumberRange.new(4, 8), Vector2.new(18, 18)
			e.Acceleration, e.Rotation, e.Rate, e.Parent = Vector3.new(0, 5, 0), NumberRange.new(0, 360), 0, a
			c.exhaust[#c.exhaust + 1] = e
		end
	end
	local function loop(name, id, max)
		local s = Instance.new("Sound")
		s.Name, s.SoundId, s.Looped, s.Volume = name, id, true, 0
		s.RollOffMode, s.RollOffMinDistance, s.RollOffMaxDistance, s.Parent = Enum.RollOffMode.InverseTapered, 18, max, ch
		return s
	end
	c.clatter = loop("Clatter", D.clatter.id, 340)
	c.skid = loop("Skid", SKID_SOUND, 260)
end

-- lights, dials, skid marks and smoke: made once per truck, on this machine only
local function dress(c)
	c.dressed = true
	local m, ch = c.model, c.ch
	c.head, c.tail = {}, {}
	local lf = m:FindFirstChild("Lights")
	for _, p in ipairs(lf and lf:GetDescendants() or {}) do
		if p:IsA("BasePart") then
			local light = p:FindFirstChildWhichIsA("Light")
			if p.Name:find("Head") then table.insert(c.head, { p, light })
			elseif p.Name:find("Tail") then table.insert(c.tail, { p, light })
			elseif p.Name == "Gauges" then
				local g = Instance.new("SurfaceGui")
				g.Name = "Dials"
				g.Face = Enum.NormalId.Back
				g.CanvasSize = Vector2.new(560, 120)
				g.LightInfluence = 0.4
				g.MaxDistance = 40
				g.Parent = p
				local function label(x, w, align)
					local t = Instance.new("TextLabel")
					t.BackgroundTransparency = 1
					t.Position = UDim2.fromOffset(x, 10)
					t.Size = UDim2.fromOffset(w, 70)
					t.FontFace = H.oswald(Enum.FontWeight.Medium)
					t.TextSize = 62
					t.TextColor3 = C.SOFT
					t.TextXAlignment = align
					t.Text = ""
					t.Parent = g
					return t
				end
				c.dialSpeed, c.dialGear = label(24, 320, Enum.TextXAlignment.Left), label(380, 156, Enum.TextXAlignment.Right)
				local b = Instance.new("Frame")
				b.BackgroundColor3 = C.SOFT
				b.BorderSizePixel = 0
				b.Position = UDim2.fromOffset(24, 92)
				b.Size = UDim2.fromOffset(0, 10)
				b.Parent = g
				c.dialRevs = b
			end
		end
	end
	if c.tracked then dressTracks(c) return end
	for _, w in ipairs(c.wheels) do
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Name, a1.Name = "SkidA", "SkidB"
		a0.Parent, a1.Parent = ch, ch
		local t = Instance.new("Trail")
		t.Attachment0, t.Attachment1 = a0, a1
		t.Color = ColorSequence.new(Color3.fromRGB(14, 13, 12))
		t.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.42), NumberSequenceKeypoint.new(0.8, 0.6), NumberSequenceKeypoint.new(1, 1) })
		t.LightInfluence = 1
		t.LightEmission = 0
		t.Lifetime = 8
		t.MinLength = 0.6
		t.Enabled = false
		t.Parent = ch
		local e = Instance.new("ParticleEmitter")
		e.Texture = SMOKE
		e.LightInfluence = 1
		e.LightEmission = 0
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 5.5) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(0.8, 1.6)
		e.Speed = NumberRange.new(1.5, 4)
		e.SpreadAngle = Vector2.new(40, 40)
		e.Acceleration = Vector3.new(0, 2.5, 0)
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-40, 40)
		e.Rate = 0
		e.Parent = a0
		w.a0, w.a1, w.trail, w.smoke = a0, a1, t, e
	end
	local s = Instance.new("Sound")
	s.Name = "Skid"
	s.SoundId = SKID_SOUND
	s.Looped = true
	s.Volume = 0
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 16
	s.RollOffMaxDistance = 260
	s.Parent = ch
	c.skid = s
end

local HEAD_ON, HEAD_OFF = Color3.fromRGB(255, 246, 222), Color3.fromRGB(150, 150, 144)
local TAIL_ON, TAIL_OFF = Color3.fromRGB(214, 34, 24), Color3.fromRGB(96, 14, 12)
local function setLights(c, on, stop)
	if c.lon ~= on then
		c.lon = on
		for _, h in ipairs(c.head) do
			h[1].Color = on and HEAD_ON or HEAD_OFF
			if h[2] then h[2].Enabled = on end
		end
	end
	local key = (on and 1 or 0) + (stop and 2 or 0)
	if c.tkey ~= key then
		c.tkey = key
		for _, t in ipairs(c.tail) do
			t[1].Color = stop and TAIL_ON or (on and TAIL_OFF:Lerp(TAIL_ON, 0.45) or TAIL_OFF)
			if t[2] then t[2].Enabled = on or stop t[2].Brightness = stop and 0.55 or 0.15 end
		end
	end
end

local function doors(c, t)
	for _, d in ipairs(c.doors) do
		local at = c.model:GetAttribute("Door_" .. d.name)
		local el = at and t - at or 99
		if d.ramp then -- down fast, up when everybody is in: a new passenger starts the clock again
			local want = el < 3.2 and 1 or 0
			d.k = (d.k or 0) + math.clamp(want - (d.k or 0), -d.dt * 0.75, d.dt * 1.5)
			if want ~= (d.was or 0) then d.was = want playAt(c.ch, "rbxassetid://9118971641", 0.6, want == 1 and 0.8 or 0.66, 140) end
			local k = d.k * d.k * (3 - 2 * d.k)
			d.motor.Transform = CFrame.fromAxisAngle(d.axis or Vector3.new(-1, 0, 0), -d.angle * k)
		else
			if at and el >= 1.42 and el < 2 and d.shut ~= at then
				d.shut = at
				playAt(c.ch, DOOR_SOUND, 0.7, 0.95, 120)
			end
			d.motor.Transform = CFrame.fromAxisAngle(Vector3.yAxis, d.angle * (at and doorK(el) or 0))
		end
	end
end

-- a thing on tracks, drawn from how its hull really moves (so it is right for everyone, whoever drives)
local function trackVisuals(c, dt, t)
	local m, ch, T, D = c.model, c.ch, c.tune, c.data
	local mine = c == driving
	local frame = ch.CFrame * c.toVeh
	local up, fwd, right = frame.UpVector, frame.LookVector, frame.RightVector
	local still = ch.Anchored
	local vel = ch.AssemblyLinearVelocity
	local v = vel:Dot(fwd)
	local near = (frame.Position - workspace.CurrentCamera.CFrame.Position).Magnitude < 170
	local soft, worst, top = nil, 0, 0
	-- how fast each track runs under the hull
	for _, tr in pairs(c.tracks) do
		local s = still and 0 or ch:GetVelocityAtPosition(frame * Vector3.new(tr.x, 1, 0)):Dot(fwd)
		tr.v = (tr.v or 0) + (s - (tr.v or 0)) * math.min(1, dt * 18)
		if math.abs(tr.v) < 0.15 then tr.v = 0 end
		top = math.max(top, math.abs(tr.v))
		-- never more than a third of a link a frame: faster than that the eye sees it run backwards
		tr.run = (tr.run + math.clamp(tr.v * dt, -tr.pitch * 0.34, tr.pitch * 0.34) / tr.pitch) % 1
		local show = math.floor(tr.run * 3) + 1
		if show ~= tr.show then
			tr.show = show
			for i = 1, 3 do local p = tr.mesh[i] if p then p.Transparency = i == show and 0 or 1 end end
		end
	end
	for _, w in ipairs(c.rollers) do
		local tr = c.tracks[w.side]
		local dy = w.dy
		if near and w.road then
			local want = 0
			if not still then
				local mount = frame * Vector3.new(w.x, T.MOUNT_Y, w.z)
				local hit = workspace:Raycast(mount, -up * (T.MOUNT_Y + 0.6), c.ray)
				if hit then
					want = math.clamp(T.MOUNT_Y - (hit.Position - mount).Magnitude, -0.28, 0.34)
					soft = soft or DUST[hit.Material.Name]
				else want = -0.2 end
			end
			dy += (want - dy) * math.min(1, dt * 16)
			w.dy = dy
		end
		if tr then w.spin = (w.spin + tr.v / w.r * dt) % (math.pi * 2) end
		w.motor.Transform = CFrame.new(0, dy, 0) * (w.turn and CFrame.Angles(0, -(c.vsteer or 0) * 0.5 * w.turn, 0) or CFrame.identity) * CFrame.fromAxisAngle(w.axis, w.spin)
	end
	if c.wheeled then -- my own hands, or a guess from the way somebody else's comes round
		local want = mine and c.steer or c.seat and c.seat.SteerFloat or 0
		if not mine and want == 0 and math.abs(v) > 2 then want = math.clamp(-ch.AssemblyAngularVelocity:Dot(up) / math.max(math.abs(v) * T.LOCK, 0.05) * (v < 0 and -1 or 1), -1, 1) end
		c.vsteer = (c.vsteer or 0) + (want - (c.vsteer or 0)) * math.min(1, dt * 7)
	end
	local slide = still and 0 or math.abs(vel:Dot(right))
	local yaw = still and 0 or math.abs(ch.AssemblyAngularVelocity:Dot(up))
	worst = math.clamp((slide - 4) / 16, 0, 1) + math.clamp((yaw - 0.35) * 0.45, 0, 0.35)
	for _, tr in pairs(c.tracks) do
		local a = math.abs(tr.v)
		local on = a > 2 and (soft ~= nil or yaw > 0.4 or slide > 4)
		if tr.trail and tr.trail.Enabled ~= on then tr.trail.Enabled = on end
		if tr.dust then
			local col = soft or TYRE_SMOKE
			if tr.col ~= col then tr.col = col tr.dust.Color = ColorSequence.new(col) end
			tr.dust.Rate = near and (soft and math.clamp(a * 0.5, 0, 18) or a > 14 and 3 or 0) or 0
		end
	end
	-- the engine
	local manned = m:GetAttribute("Driver") ~= nil
	local thr = c.seat and c.seat.ThrottleFloat or 0
	local st = c.seat and c.seat.SteerFloat or 0
	local rpm, load
	if mine then rpm, load = c.rpm, math.abs(c.push or 0) > 0 and 1 or 0
	else
		local _, r_ = Drive.guess(v, 0, T)
		rpm = math.max(r_, T.IDLE + (math.max(math.abs(thr), math.abs(st)) > 0 and 700 or 0))
		load = (thr ~= 0 or st ~= 0) and 1 or 0
		c.seen = (c.seen or rpm) + (rpm - (c.seen or rpm)) * math.min(1, dt * 5)
		rpm = c.seen
	end
	local f = math.clamp((rpm - T.IDLE) / (T.REDLINE - T.IDLE), 0, 1)
	local e = ch:FindFirstChild("Engine")
	if e then
		c.vol = (c.vol or 0.5) + ((0.55 + 0.35 * load + 0.3 * f) * D.engine.volume - (c.vol or 0.5)) * math.min(1, dt * 5)
		e.PlaybackSpeed = D.engine.low + f * (D.engine.high - D.engine.low)
		e.Volume = Drive.dead(c) and 0 or c.vol
	end
	local cl = D.clatter.volume > 0 and math.clamp(top / 16, 0, 1) or 0
	if cl > 0.04 then
		if not c.clatter.IsPlaying then c.clatter:Play() end
		c.clatter.Volume, c.clatter.PlaybackSpeed = cl * D.clatter.volume, 0.7 + math.clamp(top / 60, 0, 1) * 0.9
	elseif c.clatter.IsPlaying then c.clatter:Stop() end
	worst = soft and worst * 0.2 or worst
	c.skidV = (c.skidV or 0) + (worst - (c.skidV or 0)) * math.min(1, dt * 7)
	if c.skidV > 0.06 and top > 1.5 then
		if not c.skid.IsPlaying then c.skid:Play() end
		c.skid.Volume, c.skid.PlaybackSpeed = c.skidV * 0.4, 0.5
	elseif c.skid.IsPlaying then c.skid:Stop() end
	for _, x in ipairs(c.exhaust) do x.Rate = manned and near and 4 + load * 16 + f * 6 or 0 end
	if mine or select(2, mySeat()) == m then _G.TLN_TRUCK = { rpm = f, load = load } end
	if #c.head < 2 or #c.tail < 2 then -- they came in after the hull
		c.head, c.tail, c.lon, c.tkey = {}, {}, nil, nil
		local lf = m:FindFirstChild("Lights")
		for _, p in ipairs(lf and lf:GetChildren() or {}) do local l = p:FindFirstChildWhichIsA("Light") if l then table.insert(p.Name:find("Head") and c.head or c.tail, { p, l }) end end
	end
	setLights(c, manned and m:GetAttribute("LightsOn") ~= false, manned and ((mine and hand) or (thr ~= 0 and v * thr < -1.5) or m:GetAttribute("Handbrake") == true))
	for _, d in ipairs(c.doors) do d.dt = dt end
	doors(c, t)
end

local function visuals(c, dt, t)
	if c.model:GetAttribute("Wreck") then
		if not c.wrecked then
			c.wrecked = true
			for _, s in ipairs({ c.clatter, c.skid, c.ch:FindFirstChild("Engine") }) do if s then s:Stop() end end
			for _, tr in pairs(c.tracks) do if tr.dust then tr.dust.Rate = 0 end if tr.trail then tr.trail.Enabled = false end end
			for _, x in ipairs(c.exhaust or {}) do x.Rate = 0 end
		end
		return
	end
	if not c.dressed then dress(c) end
	if c.tracked then trackVisuals(c, dt, t) return end
	local m, ch = c.model, c.ch
	local mine = c == driving
	local frame = ch.CFrame * c.toVeh
	local up, right = frame.UpVector, frame.RightVector
	local v = ch.AssemblyLinearVelocity
	local vlong = v:Dot(frame.LookVector)
	local av = math.abs(vlong)
	local thr = c.seat and c.seat.ThrottleFloat or 0
	local steer = c.seat and c.seat.SteerFloat or 0
	local held = mine and hand or (not mine and m:GetAttribute("Handbrake") == true)
	local manned = m:GetAttribute("Driver") ~= nil
	-- front wheels: my own real angle, or a good guess for somebody else's
	local target = mine and c.steer or steer * math.clamp(math.atan(Tune.WHEELBASE * Tune.TYRE * 1.1 / math.max(vlong * vlong, 1)), Tune.STEER_MIN, Tune.STEER_MAX)
	c.vsteer = (c.vsteer or 0) + (target - (c.vsteer or 0)) * math.min(1, dt * 12)
	local stop = manned and (held or (thr ~= 0 and vlong * thr < -1.5))
	local worst = 0
	for _, w in ipairs(c.wheels) do
		local dy, hit = 0, nil
		if not ch.Anchored then
			local mount = frame * Vector3.new(w.x, Tune.MOUNT_Y, w.z)
			hit = workspace:Raycast(mount, -up * (Tune.MOUNT_Y + Tune.TRAVEL), c.ray)
			dy = hit and math.clamp(Tune.MOUNT_Y - (hit.Position - mount).Magnitude, -Tune.TRAVEL, 1.2) or -Tune.TRAVEL
		end
		w.dy += (dy - w.dy) * math.min(1, dt * 20)
		local locked = held and not w.front and av > 3
		if not locked then w.spin = (w.spin + vlong / w.r * dt) % (math.pi * 2) end
		local st = w.front and CFrame.Angles(0, -c.vsteer, 0) or CFrame.new()
		w.motor.Transform = CFrame.new(0, w.dy, 0) * st * CFrame.fromAxisAngle(w.axis, w.spin)
		-- marks and smoke
		local slide, dust = false, 0
		if hit then
			local soft = DUST[hit.Material.Name]
			local pv = ch:GetVelocityAtPosition(hit.Position)
			local side = math.abs(pv:Dot(right)) - (w.front and math.abs(math.sin(c.vsteer) * vlong) or 0)
			slide = locked or side > 7 or (mine and w.slide == true)
			local y = Tune.MOUNT_Y - (hit.Position - frame * Vector3.new(w.x, Tune.MOUNT_Y, w.z)).Magnitude + 0.06
			w.a0.CFrame = c.toVeh * CFrame.new(w.x - 0.42, y, w.z)
			w.a1.CFrame = c.toVeh * CFrame.new(w.x + 0.42, y, w.z)
			if slide then worst = math.max(worst, math.clamp((side + (locked and av * 0.35 or 0)) / 26, 0.25, 1)) end
			if soft then
				dust = av > 12 and math.clamp(av * 0.22, 2, 16) or 0
				if w.dust ~= soft then w.dust = soft w.smoke.Color = ColorSequence.new(soft) end
			else
				dust = slide and 14 or 0
				if w.dust ~= TYRE_SMOKE then w.dust = TYRE_SMOKE w.smoke.Color = ColorSequence.new(TYRE_SMOKE) end
				worst = worst
			end
			if soft then worst *= 0.35 end
		end
		if w.trail.Enabled ~= (slide and hit ~= nil) then w.trail.Enabled = slide and hit ~= nil end
		w.smoke.Rate = w.front and dust * 0.4 or dust
	end
	-- tyres
	c.skidV = (c.skidV or 0) + (worst - (c.skidV or 0)) * math.min(1, dt * 9)
	if c.skidV > 0.05 then
		if not c.skid.IsPlaying then c.skid:Play() end
		c.skid.Volume = c.skidV * 0.7
		c.skid.PlaybackSpeed = 0.82 + c.skidV * 0.3
	elseif c.skid.IsPlaying then c.skid:Stop() end
	-- engine: my own revs, or a guess from the speed
	local rpm, gear, load
	if mine then rpm, gear, load = c.rpm, c.gear, math.abs(c.push or 0) > 0 and 1 or 0
	else
		gear, rpm = Drive.guess(vlong, m:GetAttribute("EngineTier"))
		load = (thr ~= 0 and not stop) and 1 or 0
		if vlong < -1.5 then gear = -1 end
		c.seen = (c.seen or rpm) + (rpm - (c.seen or rpm)) * math.min(1, dt * 7)
		rpm = c.seen
	end
	local e = ch:FindFirstChild("Engine")
	local f = math.clamp((rpm - Tune.IDLE) / (Tune.REDLINE - Tune.IDLE), 0, 1)
	if e then
		c.vol = (c.vol or 0.5) + ((0.45 + 0.3 * load + 0.25 * f) - (c.vol or 0.5)) * math.min(1, dt * 6)
		e.PlaybackSpeed = 0.74 + f * 0.8
		e.Volume = Drive.dead(c) and 0 or c.vol
	end
	if mine or select(2, mySeat()) == m then _G.TLN_TRUCK = { rpm = f, load = load } end
	setLights(c, m:GetAttribute("LightsOn") ~= false, stop)
	if c.dialSpeed and (frame.Position - workspace.CurrentCamera.CFrame.Position).Magnitude < 40 then
		c.dialSpeed.Text = manned and ("%d km/h"):format(math.floor(av * KMH + 0.5)) or ""
		c.dialGear.Text = manned and (gear == -1 and "R" or "D" .. gear) or ""
		c.dialRevs.Size = UDim2.fromOffset(manned and 512 * f or 0, 10)
	end
	doors(c, t)
end

RunService.RenderStepped:Connect(function(dt)
	local cam = workspace.CurrentCamera.CFrame.Position
	local t = now()
	_G.TLN_TRUCK = nil
	for _, m in ipairs(folder:GetChildren()) do
		local c = info(m)
		if c and c.ch.Parent and (c.ch.Position - cam).Magnitude < (c.tracked and 500 or 350) then visuals(c, dt, t) end
	end
	stepCard(driving)
	stepRide(not driving and select(2, mySeat()) or nil)
end)

-- a crash: the sound for everyone, a shake for whoever is inside
if input then
	input.OnClientEvent:Connect(function(what, m, power)
		if what ~= "crash" or typeof(m) ~= "Instance" or not m:FindFirstChild("Chassis") then return end
		playAt(m.Chassis, CRASH_SOUND, 0.4 + 0.6 * power, 1.25 - 0.3 * power, 320)
		if select(2, mySeat()) == m and _G.TriggerCameraShake then _G.TriggerCameraShake(0.6 + power, 0.3) end
	end)
end
