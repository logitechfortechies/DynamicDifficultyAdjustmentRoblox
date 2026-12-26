--!nocheck
-- GunshipFlightClient (client, match place) - Dec 11 2026
-- The flyable Raijin gunship (GunshipFlightService):
--   * For everyone nearby: rotors turn with the RPM attribute (blur disc at speed), rotor sound, the
--     beacons blink, rotor wash kicks up dust when it is low.
--   * For the pilot (seat "Pilot"): this machine owns the physics and flies it by setting the
--     Chassis's FlightVel (LinearVelocity) and FlightRot (AlignOrientation):
--       W / S forward / back   A / D slide   Space climb   Shift descend   mouse: the nose follows the camera
--       LMB Hellfire at the crosshair (remote GunshipControl)   RMB zoom   hold E: get out (landed / low)
--     Space never throws you out of the seat here (it climbs). Prompts are off while you fly, and
--     your own weapon is put away (_G.MOUNTED_GUN). A pilot card (RE UI kit) shows altitude, speed,
--     heading, hull, fuel, missiles and warnings.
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
local H = require(Modules:WaitForChild("HudLayout"))
local C = H.C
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
	for _, n in ipairs({ "BeaconTop", "BeaconLow" }) do
		local b = lights and lights:FindFirstChild(n)
		if b then table.insert(v.beacons, b) end
	end
	-- rotor blur disc and sound (local)
	local main
	for _, r in ipairs(v.rotors) do if r.main then main = r end end
	if main and main.pivot then
		local disc = Instance.new("Part")
		disc.Name = "RotorBlur"
		disc.Shape = Enum.PartType.Cylinder
		disc.Size = Vector3.new(0.12, 65, 65)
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
				if v.disc then v.disc.Transparency = 1 - math.clamp((v.rpm - 0.5) * 2, 0, 1) * 0.12 end
				if v.sound then
					if v.rpm > 0.02 and not v.sound.IsPlaying then v.sound:Play() end
					v.sound.Volume = 2.4 * math.clamp(v.rpm * 1.3, 0, 1)
					v.sound.PlaybackSpeed = 0.55 + 0.45 * v.rpm
					if v.rpm <= 0.02 and v.sound.IsPlaying then v.sound:Stop() end
				end
				local on = m:GetAttribute("Engine") == true and (t % 1) < 0.12
				for _, b in ipairs(v.beacons) do b.LocalTransparencyModifier = on and 0 or 0.9 end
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
local flying = nil -- { model, ch, vel, rot }
local vCmd = Vector3.zero
local heading = 0
local zoomed, baseFov = false, nil
local holdE = nil
local card, rows = nil, {}
local lastShot = 0

local function sink() return Enum.ContextActionResult.Sink end

local function buildCard()
	if card then card:Destroy() end
	local col = H.column("BottomLeft")
	card = H.card(col, -21, nil, "GunshipCard")
	H.stack(card, 5)
	H.kicker(card, "RAIJIN 1-1  ·  GUNSHIP", 1)
	rows.flight = H.text(card, "", { size = 13, color = C.BONE, font = H.oswald(Enum.FontWeight.Medium), order = 2, h = 16 })
	local function barRow(label, order)
		local t = H.text(card, H.track(label), { size = 11, color = C.SOFT, font = H.oswald(Enum.FontWeight.Medium), order = order, h = 13 })
		local _, fill = H.bar(card, order + 0.5, 4)
		return t, fill
	end
	rows.hullT, rows.hull = barRow("HULL", 3)
	rows.fuelT, rows.fuel = barRow("FUEL", 4)
	-- missiles: drawn pips (the kit fonts have no block glyphs)
	local mrow = Instance.new("Frame")
	mrow.BackgroundTransparency = 1
	mrow.Size = UDim2.new(1, 0, 0, 16)
	mrow.LayoutOrder = 5
	mrow.Parent = card
	local ml = Instance.new("UIListLayout")
	ml.FillDirection = Enum.FillDirection.Horizontal
	ml.VerticalAlignment = Enum.VerticalAlignment.Center
	ml.Padding = UDim.new(0, 4)
	ml.SortOrder = Enum.SortOrder.LayoutOrder
	ml.Parent = mrow
	local lab = H.text(mrow, H.track("HELLFIRE"), { size = 11, color = C.SOFT, font = H.oswald(Enum.FontWeight.Medium), h = 16 })
	lab.Size = UDim2.fromOffset(78, 16)
	lab.LayoutOrder = 0
	rows.pips = {}
	for i = 1, T.MISSILES do
		local pip = Instance.new("Frame")
		pip.Size = UDim2.fromOffset(9, 12)
		pip.BorderSizePixel = 0
		pip.BackgroundColor3 = C.AMBER
		pip.LayoutOrder = i
		local s = Instance.new("UIStroke")
		s.Color = C.LINE
		s.Transparency = 0.5
		s.Parent = pip
		pip.Parent = mrow
		rows.pips[i] = pip
	end
	rows.warn = H.text(card, "", { size = 13, color = C.RED, font = H.oswald(Enum.FontWeight.Bold), order = 6, h = 16 })
	local function keyRow(order, list)
		local f = Instance.new("Frame")
		f.BackgroundTransparency = 1
		f.Size = UDim2.new(1, 0, 0, 20)
		f.LayoutOrder = order
		f.Parent = card
		local l = Instance.new("UIListLayout")
		l.FillDirection = Enum.FillDirection.Horizontal
		l.Padding = UDim.new(0, 10)
		l.SortOrder = Enum.SortOrder.LayoutOrder
		l.Parent = f
		for i, k in ipairs(list) do H.keyHint(f, k[1], k[2], 17, i) end
	end
	keyRow(7, { { "Space", "Climb" }, { "LeftShift", "Descend" }, { "MouseButton1", "Hellfire" } })
	keyRow(8, { { "W", "Fly" }, { "MouseButton2", "Zoom" }, { "E", "Get out (hold)" } })
end

local function setZoom(on)
	if on == zoomed then return end
	zoomed = on
	local cam = workspace.CurrentCamera
	if on then
		baseFov = baseFov or cam.FieldOfView
		TweenService:Create(cam, TweenInfo.new(0.15), { FieldOfView = baseFov / 1.8 }):Play()
	elseif baseFov then
		TweenService:Create(cam, TweenInfo.new(0.15), { FieldOfView = baseFov }):Play()
	end
end

local function startFlying(m)
	local ch = m:FindFirstChild("Chassis")
	if not ch then return end
	flying = { model = m, ch = ch, vel = ch:FindFirstChild("FlightVel"), rot = ch:FindFirstChild("FlightRot") }
	local look = ch.CFrame.LookVector
	heading = math.atan2(-look.X, -look.Z)
	vCmd = Vector3.zero
	_G.MOUNTED_GUN = { pilot = true, model = m }
	if _G.EQUIPPED_WEAPON_SLOT and _G.UnequipWeapon then pcall(_G.UnequipWeapon) end
	PPS.Enabled = false
	-- Space climbs here: keep it from reaching the jump (which would throw you out)
	CAS:BindActionAtPriority("TLN_GunshipKeys", sink, false, 3000, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)
	buildCard()
end

local function stopFlying()
	if not flying then return end
	if flying.vel then flying.vel.Enabled = false end
	if flying.rot then flying.rot.Enabled = false end
	flying = nil
	_G.MOUNTED_GUN = nil
	PPS.Enabled = true
	CAS:UnbindAction("TLN_GunshipKeys")
	setZoom(false)
	holdE = nil
	if card then card:Destroy() card = nil end
end

local function aimPoint(m)
	local cam = workspace.CurrentCamera
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	p.FilterDescendantsInstances = { m, player.Character, workspace:FindFirstChild("GunshipFX"), workspace:FindFirstChild("VehicleFX") }
	local hit = workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * T.MISSILE_RANGE * 1.4, p)
	return hit and hit.Position or cam.CFrame.Position + cam.CFrame.LookVector * T.MISSILE_RANGE
end

UIS.InputBegan:Connect(function(input, gp)
	if not flying then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		if _G.CURSOR_UNLOCKED or _G.MENU_OPEN or _G.OVERLAY_OPEN or _G.INVENTORY_OPEN then return end
		if os.clock() - lastShot < T.MISSILE_COOLDOWN * 0.9 then return end
		lastShot = os.clock()
		control:FireServer("missile", aimPoint(flying.model))
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		setZoom(true)
	elseif input.KeyCode == Enum.KeyCode.E then
		holdE = os.clock()
	end
end)
UIS.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton2 then setZoom(false)
	elseif input.KeyCode == Enum.KeyCode.E then holdE = nil end
end)

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude

local function fly(dt)
	local f = flying
	local m, ch = f.model, f.ch
	local vel, rot = f.vel, f.rot
	if not vel or not rot or not m.Parent or m:GetAttribute("Destroyed") then return end
	local typing = UIS:GetFocusedTextBox() ~= nil or _G.MENU_OPEN or _G.OVERLAY_OPEN
	local function key(k) return not typing and UIS:IsKeyDown(k) end
	local fwdIn = (key(Enum.KeyCode.W) and 1 or 0) - (key(Enum.KeyCode.S) and 1 or 0)
	local sideIn = (key(Enum.KeyCode.D) and 1 or 0) - (key(Enum.KeyCode.A) and 1 or 0)
	local liftIn = (key(Enum.KeyCode.Space) and 1 or 0) - ((key(Enum.KeyCode.LeftShift) or key(Enum.KeyCode.RightShift)) and 1 or 0)
	local mass = ch.AssemblyMass
	local rpm = m:GetAttribute("RPM") or 0
	local engine = m:GetAttribute("Engine") == true
	local fuel = m:GetAttribute("Fuel") or 0
	-- ground under the chassis
	groundParams.FilterDescendantsInstances = { m, player.Character, workspace:FindFirstChild("Enemies") }
	local pos = ch.Position
	local g = workspace:Raycast(pos, Vector3.new(0, -400, 0), groundParams)
	local agl = g and math.max(0, pos.Y - g.Position.Y - T.REST_HEIGHT) or 400
	f.agl = agl
	-- heading follows the camera's yaw
	local cl = workspace.CurrentCamera.CFrame.LookVector
	local camYaw = math.atan2(-cl.X, -cl.Z)
	local dYaw = wrap(camYaw - heading)
	local maxYaw = R(T.YAW_RATE) * dt
	local yawStep = math.clamp(dYaw, -maxYaw, maxYaw)
	if agl > 1.5 or liftIn > 0 then heading = wrap(heading + yawStep) end
	local Hcf = CFrame.Angles(0, heading, 0)
	-- what the controls ask for
	local fwdSpeed = fwdIn > 0 and T.MAX_FWD or T.MAX_BACK
	local vDes = Hcf:VectorToWorldSpace(Vector3.new(sideIn * T.MAX_SIDE, 0, -fwdIn * fwdSpeed))
	vDes += Vector3.new(0, liftIn > 0 and T.CLIMB or (liftIn < 0 and -T.DESCEND or 0), 0)
	if agl < 1.5 and liftIn <= 0 then vDes = Vector3.new(0, -4, 0) end -- on the ground: stay put until you climb
	if agl > T.CEILING - 25 and vDes.Y > 0 then vDes = Vector3.new(vDes.X, vDes.Y * math.clamp((T.CEILING - agl) / 25, 0, 1), vDes.Z) end
	if agl > T.CEILING then vDes += Vector3.new(0, -8, 0) end
	local B = T.BOUNDS
	local push = Vector3.new(pos.X < B.minX and 1 or (pos.X > B.maxX and -1 or 0), 0, pos.Z < B.minZ and 1 or (pos.Z > B.maxZ and -1 or 0))
	if push.Magnitude > 0 then vDes += push.Unit * 45 end
	local noLift = not engine or rpm < 0.85 or fuel <= 0
	if noLift then vDes = Vector3.new(vDes.X * 0.3, math.min(vDes.Y, fuel <= 0 and -20 or -30), vDes.Z * 0.3) end
	-- the commanded velocity eases toward that
	local dv = vDes - vCmd
	local maxDv = T.ACCEL * dt
	if dv.Magnitude > maxDv then dv = dv.Unit * maxDv end
	vCmd += dv
	local grounded = agl < 1.5 and liftIn <= 0 and vCmd.Magnitude < 6
	if rpm < 0.85 and agl < 1.5 then grounded = true end
	vel.MaxForce = mass * T.FORCE
	rot.MaxTorque = mass * 6000
	vel.Enabled = not grounded
	rot.Enabled = true
	if grounded then vCmd = Vector3.zero end
	vel.VectorVelocity = vCmd
	-- attitude: nose down to go forward, bank into slides and turns
	local localV = Hcf:VectorToObjectSpace(vCmd)
	local pitch = -R(T.TILT_FWD) * math.clamp(-localV.Z / T.MAX_FWD, -0.6, 1)
	local roll = -R(T.TILT_SIDE) * math.clamp(localV.X / T.MAX_SIDE, -1, 1) - R(T.BANK_YAW) * math.clamp(yawStep / math.max(maxYaw, 1e-4), -1, 1) * math.clamp(-localV.Z / T.MAX_FWD, 0, 1)
	if grounded then pitch, roll = 0, 0 end
	rot.CFrame = Hcf * CFrame.Angles(pitch, 0, roll)
	-- get out: hold E (on the ground or low and slow)
	if holdE and os.clock() - holdE > 0.45 then
		holdE = nil
		if agl < 8 and ch.AssemblyLinearVelocity.Magnitude < 12 then
			local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if hum then hum.Sit = false end
		else
			f.warnUntil = os.clock() + 2
		end
	end
end

local function updateCard()
	if not card or not flying then return end
	local m, ch = flying.model, flying.ch
	local v = ch.AssemblyLinearVelocity
	local look = ch.CFrame.LookVector
	local hdg = (D(math.atan2(look.X, -look.Z)) + 360) % 360
	rows.flight.Text = H.track(("ALT %d   SPD %d   HDG %03d"):format(math.floor(flying.agl or 0), math.floor(Vector3.new(v.X, 0, v.Z).Magnitude), math.floor(hdg)))
	local hull = (m:GetAttribute("Hull") or 0) / (m:GetAttribute("HullMax") or T.HULL)
	local fuel = (m:GetAttribute("Fuel") or 0) / (m:GetAttribute("FuelMax") or T.FUEL)
	rows.hull.Size = UDim2.fromScale(math.clamp(hull, 0, 1), 1)
	rows.hull.BackgroundColor3 = hull < 0.3 and C.RED or C.AMBER
	rows.fuel.Size = UDim2.fromScale(math.clamp(fuel, 0, 1), 1)
	rows.fuel.BackgroundColor3 = fuel < 0.2 and C.RED or C.AMBER
	local n = m:GetAttribute("Missiles") or 0
	for i, pip in ipairs(rows.pips) do
		pip.BackgroundColor3 = i <= n and C.AMBER or C.FAINT
		pip.BackgroundTransparency = i <= n and 0 or 0.4
	end
	local w = ""
	if m:GetAttribute("OutOfBounds") then w = "TURN BACK — LEAVING THE WARD"
	elseif (m:GetAttribute("RPM") or 0) < 0.85 and m:GetAttribute("Engine") then w = "ROTOR SPOOLING UP"
	elseif (m:GetAttribute("Fuel") or 0) <= 0 then w = "FUEL OUT — AUTOROTATE"
	elseif fuel < 0.2 then w = "LOW FUEL — RETURN TO THE PAD"
	elseif m:GetAttribute("Rearming") then w = "SERVICING ON THE PAD"
	elseif flying.warnUntil and os.clock() < flying.warnUntil then w = "LAND FIRST TO GET OUT"
	elseif hull < 0.3 then w = "HULL CRITICAL" end
	rows.warn.Text = H.track(w)
	rows.warn.TextColor3 = (w == "SERVICING ON THE PAD" or w == "ROTOR SPOOLING UP") and C.AMBER or C.RED
	rows.warn.Visible = w ~= ""
end

RunService.PreSimulation:Connect(function(dt)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	local m = seat and seat.Name == "Pilot" and seat.Parent and seat.Parent.Parent
	if m and m.Parent == vehicles and isHeli(m) and char:GetAttribute("Downed") ~= true then
		if not flying or flying.model ~= m then
			stopFlying()
			startFlying(m)
		end
		if flying then fly(math.min(dt, 1 / 20)) end
	elseif flying then
		stopFlying()
	end
end)

RunService.RenderStepped:Connect(function(dt)
	stepVisuals(dt)
	updateCard()
end)

player.CharacterRemoving:Connect(stopFlying)
