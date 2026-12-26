--!nocheck
-- MountedGunClient (client, match place) - Dec 11 2026
-- The client half of MountedGunService:
--   * poses every mounted gun near you: yaw / pitch motors follow the model's Aim_<mount>
--     attribute (smoothed), or, for your own gun, your aim straight away;
--   * when you sit in a mount's seat: the gun follows your crosshair at its traverse speed (sent to
--     the server 15 times a second), LMB fires, RMB zooms, your own weapon is put away
--     (_G.MOUNTED_GUN blocks it) and a gunner card shows heat and keys (RE UI kit, HudLayout);
--   * draws the shots for everyone from remote MountedGunFx: tracers, muzzle flash, sound, impacts.
local RS = game:GetService("ReplicatedStorage")
local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
if not require(Modules:WaitForChild("PlaceConfig")).isMatch() then return end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local Data = require(Modules:WaitForChild("MountedGunData"))
local H = require(Modules:WaitForChild("HudLayout"))
local player = Players.LocalPlayer
local vehicles = workspace:WaitForChild("Vehicles", 60)
local Remotes = HG:WaitForChild("Remotes")
local remote = Remotes:WaitForChild("MountedGun", 60)
local fxRemote = Remotes:WaitForChild("MountedGunFx", 60)
if not vehicles or not remote or not fxRemote then return end

local R, D = math.rad, math.deg
local C = H.C

local function vehFrame(m)
	local ch = m:FindFirstChild("Chassis")
	if ch then
		local t = ch:GetAttribute("ChToVeh")
		return typeof(t) == "CFrame" and ch.CFrame * t or ch.CFrame
	end
	return m:GetPivot()
end
local function wrap(a) return (a + 180) % 360 - 180 end

---------------------------------------------------------------------------- mounts
local cache = setmetatable({}, { __mode = "k" }) -- model -> { [name] = mount }
local function mountsOf(m)
	local c = cache[m]
	if c ~= nil then return c end
	local folder = m:FindFirstChild("Mounts")
	local ch = m:FindFirstChild("Chassis")
	local toVeh = ch and ch:GetAttribute("ChToVeh")
	if not folder or not ch or typeof(toVeh) ~= "CFrame" then return nil end -- not built yet: try again later
	c = {}
	for _, cfg in ipairs(folder:GetChildren()) do
		local d = Data[cfg:GetAttribute("Gun")]
		local yawName = cfg:GetAttribute("Yaw")
		local pitchName = cfg:GetAttribute("Pitch") or yawName
		local ym = ch:FindFirstChild("Motor_" .. tostring(yawName))
		local pm = ch:FindFirstChild("Motor_" .. tostring(pitchName))
		if d and ym and pm then
			local split = pitchName ~= yawName
			local gun = pm.Part1
			local spinName = cfg:GetAttribute("Spin")
			c[cfg.Name] = { name = cfg.Name, data = d, yawMotor = ym, pitchMotor = pm, split = split, gun = gun,
				centre = cfg:GetAttribute("YawCentre") or d.yawCentre or 0, model = m,
				spinMotor = spinName and ch:FindFirstChild("Motor_" .. spinName), spinAngle = 0, spinRate = 0,
				muzzle = gun and gun:FindFirstChild("Muzzle"), seatName = cfg:GetAttribute("Seat"),
				yawPivot = (toVeh:Inverse() * ym.C0).Position, pitchOff = split and pm.C0.Position or Vector3.zero,
				yaw = 0, pitch = 0 }
		end
	end
	cache[m] = c
	return c
end

local function pose(mt, dt)
	local yaw = R(mt.yaw + mt.centre)
	-- minigun barrels: spin up while the trigger is down, run down after
	if mt.spinMotor then
		local want = mt.model:GetAttribute("Firing_" .. mt.name) and 40 or 0
		mt.spinRate += (want - mt.spinRate) * math.min(1, (dt or 0) * (want > 0 and 5 or 1.2))
		mt.spinAngle = (mt.spinAngle + mt.spinRate * (dt or 0)) % (math.pi * 2)
		mt.spinMotor.Transform = CFrame.Angles(0, 0, mt.spinAngle)
	end
	if mt.split then
		mt.yawMotor.Transform = CFrame.Angles(0, yaw, 0)
		mt.pitchMotor.Transform = CFrame.Angles(R(mt.pitch), 0, 0)
	else
		mt.yawMotor.Transform = CFrame.Angles(0, yaw, 0) * CFrame.Angles(R(mt.pitch), 0, 0)
	end
end

---------------------------------------------------------------------------- my gun
local mine = nil -- { model, mt, seat }
local aimYaw, aimPitch = 0, 0
local lastSent, sentYaw, sentPitch = 0, 999, 999
local firing = false
local zoomed = false
local baseFov = nil
local card, heatFill, heatText, titleText

local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude

local function setZoom(on)
	if not mine then on = false end
	if on == zoomed then return end
	zoomed = on
	local cam = workspace.CurrentCamera
	if on then
		baseFov = baseFov or cam.FieldOfView
		TweenService:Create(cam, TweenInfo.new(0.15), { FieldOfView = baseFov / mine.mt.data.zoom }):Play()
	elseif baseFov then
		TweenService:Create(cam, TweenInfo.new(0.15), { FieldOfView = baseFov }):Play()
	end
end

local function setFiring(on)
	if not mine then on = false end
	if on == firing then return end
	firing = on
	if mine then remote:FireServer(mine.model, mine.mt.name, "fire", on) end
end

local function buildCard(mt)
	if card then card:Destroy() end
	local col = H.column("BottomLeft")
	card = H.card(col, -20, nil, "MountedGunCard")
	H.stack(card, 5)
	H.kicker(card, mt.data.label .. "  ·  " .. (mt.data.yawLimit and "DOOR GUN" or "ROOF GUN"), 1)
	titleText = H.text(card, mt.data.kana or "", { size = 12, color = C.DIM, order = 2, h = 14 })
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 16)
	row.LayoutOrder = 3
	row.Parent = card
	heatText = H.text(row, H.track("HEAT"), { size = 12, color = C.SOFT, font = H.oswald(Enum.FontWeight.Medium), h = 16 })
	local bar
	bar, heatFill = H.bar(card, 4, 4)
	local keys = Instance.new("Frame")
	keys.BackgroundTransparency = 1
	keys.Size = UDim2.new(1, 0, 0, 22)
	keys.LayoutOrder = 5
	keys.Parent = card
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Horizontal
	l.Padding = UDim.new(0, 12)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = keys
	H.keyHint(keys, "MouseButton1", "Fire", 18, 1)
	H.keyHint(keys, "MouseButton2", "Zoom", 18, 2)
	H.keyHint(keys, require(Modules:WaitForChild("Keybinds")).keyName("Interact"), "Get out", 18, 3)
end

local function enter(model, mt, seat)
	mine = { model = model, mt = mt, seat = seat }
	_G.MOUNTED_GUN = mine
	if _G.EQUIPPED_WEAPON_SLOT and _G.UnequipWeapon then pcall(_G.UnequipWeapon) end
	local a = model:GetAttribute("Aim_" .. mt.name)
	aimYaw, aimPitch = typeof(a) == "Vector2" and a.X or 0, typeof(a) == "Vector2" and a.Y or 0
	buildCard(mt)
end

local function leave()
	setFiring(false)
	setZoom(false)
	mine = nil
	_G.MOUNTED_GUN = nil
	if card then card:Destroy() card = nil end
end

UIS.InputBegan:Connect(function(input, gp)
	if not mine then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		if _G.INVENTORY_OPEN or _G.MENU_OPEN or _G.OVERLAY_OPEN or _G.CURSOR_UNLOCKED then return end
		setFiring(true)
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		setZoom(true)
	end
end)
UIS.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then setFiring(false)
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then setZoom(false) end
end)

-- where my gun should point: the crosshair's target, seen from the gun's pitch pivot
local function desiredAim(model, mt)
	local cam = workspace.CurrentCamera
	local ex = { model, player.Character }
	local gf = workspace:FindFirstChild("GunshipFX")
	if gf then table.insert(ex, gf) end
	rp.FilterDescendantsInstances = ex
	local hit = workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * 900, rp)
	local target = hit and hit.Position or cam.CFrame.Position + cam.CFrame.LookVector * 900
	local frame = vehFrame(model)
	local yawNow = R(mt.yaw + mt.centre)
	local origin = frame * (mt.yawPivot + CFrame.Angles(0, yawNow, 0):VectorToWorldSpace(mt.pitchOff))
	local v = frame:VectorToObjectSpace(target - origin)
	local yaw = D(math.atan2(-v.X, -v.Z)) - mt.centre
	local pitch = D(math.atan2(v.Y, math.sqrt(v.X * v.X + v.Z * v.Z)))
	yaw = wrap(yaw)
	if mt.data.yawLimit then yaw = math.clamp(yaw, -mt.data.yawLimit, mt.data.yawLimit) end
	return yaw, math.clamp(pitch, mt.data.pitchMin, mt.data.pitchMax)
end

local function stepMine(dt)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	local want, wantMt, wantModel
	if seat and seat:GetAttribute("Mount") then
		local m = seat.Parent and seat.Parent.Parent
		if m and m.Parent == vehicles then
			local ms = mountsOf(m)
			local mt = ms and ms[seat:GetAttribute("Mount")]
			if mt then want, wantMt, wantModel = seat, mt, m end
		end
	end
	if char and char:GetAttribute("Downed") == true then want = nil end
	if want ~= (mine and mine.seat) then
		if mine then leave() end
		if want then enter(wantModel, wantMt, want) end
	end
	if not mine then return end
	local mt, d = mine.mt, mine.mt.data
	local ty, tp = desiredAim(mine.model, mt)
	local dy = wrap(ty - aimYaw)
	local maxY, maxP = d.traverse * dt, d.elevate * dt
	aimYaw = wrap(aimYaw + math.clamp(dy, -maxY, maxY))
	aimPitch = aimPitch + math.clamp(tp - aimPitch, -maxP, maxP)
	if d.yawLimit then aimYaw = math.clamp(aimYaw, -d.yawLimit, d.yawLimit) end
	mt.yaw, mt.pitch = aimYaw, aimPitch
	local t = os.clock()
	if t - lastSent > 1 / 15 and (math.abs(wrap(aimYaw - sentYaw)) > 0.2 or math.abs(aimPitch - sentPitch) > 0.2) then
		lastSent, sentYaw, sentPitch = t, aimYaw, aimPitch
		remote:FireServer(mine.model, mt.name, "aim", aimYaw, aimPitch)
	end
	-- the card
	if card then
		local heat = mine.model:GetAttribute("Heat_" .. mt.name) or 0
		local over = mine.model:GetAttribute("Overheat_" .. mt.name) == true
		heatFill.Size = UDim2.fromScale(math.clamp(heat, 0, 1), 1)
		heatFill.BackgroundColor3 = over and C.RED or (heat > 0.75 and C.RED:Lerp(C.AMBER, 0.4) or C.AMBER)
		heatText.Text = H.track(over and "TOO HOT. WAIT" or "HEAT")
		heatText.TextColor3 = over and C.RED or C.SOFT
		if over and firing then setFiring(false) end
	end
end

---------------------------------------------------------------------------- posing everyone's guns
RunService.RenderStepped:Connect(function(dt)
	stepMine(dt)
	local cam = workspace.CurrentCamera.CFrame.Position
	for _, m in ipairs(vehicles:GetChildren()) do
		local ms = m:FindFirstChild("Mounts") and mountsOf(m)
		if ms and (vehFrame(m).Position - cam).Magnitude < 450 then
			for name, mt in pairs(ms) do
				if not (mine and mine.mt == mt) then
					local a = m:GetAttribute("Aim_" .. name)
					if typeof(a) == "Vector2" then
						local k = math.min(1, dt * 12)
						mt.yaw = wrap(mt.yaw + wrap(a.X - mt.yaw) * k)
						mt.pitch = mt.pitch + (a.Y - mt.pitch) * k
					end
				end
				pose(mt, dt)
			end
		end
	end
end)

---------------------------------------------------------------------------- gunners' hands on the grips
-- R6 arms are one joint each: after the Animator has posed the body (Stepped runs after animation),
-- each shoulder Motor6D is turned so the hand points at its grip on the gun. Done on every client
-- for every manned mount nearby, so everyone sees the gunner holding the gun.
local ARMS = { { "Right Arm", "Right Shoulder", "RightGripAttachment", "GripR" }, { "Left Arm", "Left Shoulder", "LeftGripAttachment", "GripL" } }
local LimbReach = require(Modules:WaitForChild("LimbReach"))
local function aimArm(char, gun, a)
	-- (Dec 22) R15 gunners hold the grips too: elbow and wrist bend, the real hand lands on the grip
	local upper = char:FindFirstChild("UpperTorso")
	if upper then
		local rig = LimbReach.rig(char)
		local g = gun:FindFirstChild(a[4])
		if rig and g and not (_G.VEHICLE_BOARDING and char == player.Character) then LimbReach.arm(rig, a[4] == "GripR" and "Right" or "Left", upper.CFrame, g.WorldPosition, 1) end
		return
	end
	local torso = char:FindFirstChild("Torso")
	local arm = char:FindFirstChild(a[1])
	local joint = torso and torso:FindFirstChild(a[2])
	local hand = arm and arm:FindFirstChild(a[3])
	local grip = gun:FindFirstChild(a[4])
	if not (joint and hand and grip) or not joint:IsA("Motor6D") then return end
	local J = torso.CFrame * joint.C0                     -- the shoulder, in the world
	local hRest = joint.C1:Inverse() * hand.Position      -- the hand at rest, shoulder space
	local t = J:PointToObjectSpace(grip.WorldPosition)    -- the grip, shoulder space
	if hRest.Magnitude < 1e-3 or t.Magnitude < 1e-3 then return end
	local u, v = hRest.Unit, t.Unit
	local axis = u:Cross(v)
	local ang = math.acos(math.clamp(u:Dot(v), -1, 1))
	if axis.Magnitude < 1e-4 then return end
	joint.Transform = CFrame.fromAxisAngle(axis.Unit, ang)
end
RunService.Stepped:Connect(function()
	local cam = workspace.CurrentCamera.CFrame.Position
	for _, m in ipairs(vehicles:GetChildren()) do
		local ms = m:FindFirstChild("Mounts") and mountsOf(m)
		local seats = m:FindFirstChild("Seats")
		if ms and seats and (vehFrame(m).Position - cam).Magnitude < 250 then
			for _, mt in pairs(ms) do
				local seat = seats:FindFirstChild(mt.seatName or "")
				local hum = seat and seat.Occupant
				if hum and mt.gun then
					for _, a in ipairs(ARMS) do aimArm(hum.Parent, mt.gun, a) end
				end
			end
		end
	end
end)

---------------------------------------------------------------------------- shots
local fxFolder = workspace:FindFirstChild("VehicleFX") or Instance.new("Folder")
fxFolder.Name = "VehicleFX"
fxFolder.Parent = workspace

local function quiet(p)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
end

local function flashKit(mt)
	local mz = mt.muzzle
	if not mz then return nil end
	local k = mz:FindFirstChild("FlashLight")
	if k then return mz end
	local l = Instance.new("PointLight")
	l.Name = "FlashLight"
	l.Color = Color3.fromRGB(255, 196, 120)
	l.Range = 16
	l.Brightness = 0
	l.Shadows = false
	l.Parent = mz
	local e = Instance.new("ParticleEmitter")
	e.Name = "Flash"
	e.Texture = "rbxasset://textures/particles/fire_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(255, 236, 190), Color3.fromRGB(255, 140, 40))
	e.LightEmission = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, mt.data.flash * 0.5), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(0.04, 0.07)
	e.Speed = NumberRange.new(10, 18)
	e.SpreadAngle = Vector2.new(8, 8)
	e.EmissionDirection = Enum.NormalId.Front
	e.Rate = 0
	e.Parent = mz
	local s = Instance.new("ParticleEmitter")
	s.Name = "Smoke"
	s.Texture = "rbxasset://textures/particles/smoke_main.dds"
	s.Color = ColorSequence.new(Color3.fromRGB(150, 146, 140))
	s.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 1) })
	s.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 2.4) })
	s.Lifetime = NumberRange.new(0.5, 0.9)
	s.Speed = NumberRange.new(2, 4)
	s.EmissionDirection = Enum.NormalId.Front
	s.Rate = 0
	s.Parent = mz
	return mz
end

local function shotSound(mt, pos)
	local a = Instance.new("Part")
	quiet(a)
	a.Transparency = 1
	a.Size = Vector3.one
	a.CFrame = CFrame.new(pos)
	a.Parent = fxFolder
	local s = Instance.new("Sound")
	s.SoundId = mt.data.sound
	s.Volume = mt.data.soundVolume or 1.5
	s.PlaybackSpeed = (mt.data.soundPitch or 1) * (0.96 + math.random() * 0.08)
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 25
	s.RollOffMaxDistance = 700
	s.Parent = a
	s:Play()
	Debris:AddItem(a, 2)
end

local function tracer(from, to)
	local tr = Instance.new("Part")
	quiet(tr)
	tr.Material = Enum.Material.Neon
	tr.Color = Color3.fromRGB(255, 196, 110)
	tr.Size = Vector3.new(0.18, 0.18, 6)
	local dir = (to - from)
	if dir.Magnitude < 1 then return end
	tr.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -3)
	tr.Parent = fxFolder
	local dur = math.clamp(dir.Magnitude / 900, 0.04, 0.5)
	TweenService:Create(tr, TweenInfo.new(dur, Enum.EasingStyle.Linear), { CFrame = CFrame.lookAt(to, to + dir.Unit) * CFrame.new(0, 0, 3) }):Play()
	Debris:AddItem(tr, dur + 0.02)
end

local function impact(pos, kind)
	local p = Instance.new("Part")
	quiet(p)
	p.Transparency = 1
	p.Size = Vector3.one
	p.CFrame = CFrame.new(pos)
	p.Parent = fxFolder
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = kind == 2 and ColorSequence.new(Color3.fromRGB(40, 20, 22)) or ColorSequence.new(Color3.fromRGB(130, 120, 105))
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1.8) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.25, 0.45)
	e.Speed = NumberRange.new(4, 9)
	e.SpreadAngle = Vector2.new(60, 60)
	e.Rate = 0
	e.Parent = p
	e:Emit(kind == 2 and 4 or 6)
	if kind == 1 then
		local sp = Instance.new("ParticleEmitter")
		sp.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sp.Color = ColorSequence.new(Color3.fromRGB(255, 210, 140))
		sp.LightEmission = 1
		sp.Size = NumberSequence.new(0.25, 0)
		sp.Lifetime = NumberRange.new(0.1, 0.25)
		sp.Speed = NumberRange.new(12, 24)
		sp.SpreadAngle = Vector2.new(70, 70)
		sp.Rate = 0
		sp.Parent = p
		sp:Emit(5)
	end
	Debris:AddItem(p, 1.2)
end

fxRemote.OnClientEvent:Connect(function(d)
	if type(d) ~= "table" or typeof(d.v) ~= "Instance" or type(d.h) ~= "table" then return end
	local ms = mountsOf(d.v)
	local mt = ms and ms[d.m]
	if not mt then return end
	local cam = workspace.CurrentCamera.CFrame.Position
	if (vehFrame(d.v).Position - cam).Magnitude > 700 then return end
	local kit = flashKit(mt)
	local gap = 1 / mt.data.rate
	for i, pos in ipairs(d.h) do
		task.delay((i - 1) * gap, function()
			local mz = mt.muzzle
			if not mz or not mz.Parent then return end
			local from = mz.WorldPosition
			if kit then
				local fl, sm, li = mz:FindFirstChild("Flash"), mz:FindFirstChild("Smoke"), mz:FindFirstChild("FlashLight")
				if fl then fl:Emit(2) end
				if sm and math.random() < 0.5 then sm:Emit(1) end
				if li then
					li.Brightness = 5
					task.delay(0.04, function() if li.Parent then li.Brightness = 0 end end)
				end
			end
			if i % (mt.data.tracerEvery or 2) == 1 or mt.data.tracerEvery == 1 then tracer(from, pos) end
			if mt.data.rate <= 12 or i % 3 == 1 then shotSound(mt, from) end
			local k = d.k and d.k[i] or 0
			if k ~= 0 and (mt.data.rate <= 12 or i % 2 == 1) then impact(pos, k) end
			if mine and mine.mt == mt and _G.TriggerCameraShake then _G.TriggerCameraShake(0.25, 0.05) end
		end)
	end
end)

player.CharacterRemoving:Connect(function() if mine then leave() end end)
