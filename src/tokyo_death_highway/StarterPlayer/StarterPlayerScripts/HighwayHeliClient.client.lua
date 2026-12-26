--!nocheck
-- HighwayHeliClient (StarterPlayerScripts/HighwayHeliClient)
-- Client-side animated Kestrel 2 Helicopter Extraction visuals for TOKOYO DEATH HIGHWAY:
--   * Rising red signal flare & swirling crimson LZ smoke column
--   * Full TLN_Kestrel animated rig via BulkMoveTo: spinning main & tail rotors, blur rotor disc,
--     blinking aviation beacons, searchlight sweeping the highway, rotor-wash dust, sliding cabin doors,
--     and dramatic letterboxed liftoff chase camera when you board Kestrel 2!

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService        = game:GetService("RunService")

local HG      = ReplicatedStorage:WaitForChild("HorrorGame", 10)
local Modules = HG and HG:WaitForChild("Modules", 8)
local PlaceConfig = Modules and require(Modules:WaitForChild("PlaceConfig", 8))
if PlaceConfig and PlaceConfig.matchMode() ~= "Endless" and workspace:GetAttribute("PlaceMode") ~= "Endless" then
	return
end

local Remotes   = HG:WaitForChild("Remotes")
local heliEv    = Remotes:WaitForChild("HighwayHeliEvac", 20)
local templates = HG:WaitForChild("Vehicles", 20)
if not heliEv or not templates then return end

local player = Players.LocalPlayer
local Cine = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Cine")) -- the ride home has the camera alone
local ROTOR_SOUND = "rbxassetid://18630771616"
local DOOR_SOUND  = "rbxassetid://142897445"

local fxFolder = Instance.new("Folder")
fxFolder.Name = "HighwayHeliFX"
fxFolder.Parent = workspace

local function smooth(a) a = math.clamp(a, 0, 1); return a * a * (3 - 2 * a) end

local function buildKestrelRig()
	local tpl = templates:FindFirstChild("TLN_Kestrel")
	if not tpl then return nil end
	local m = tpl:Clone()
	for _, n in ipairs({ "Chassis", "Colliders", "Seats" }) do
		local x = m:FindFirstChild(n)
		if x then x:Destroy() end
	end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false
		end
	end
	local base = m.PrimaryPart.CFrame
	local r = { model = m, static = { parts = {}, offs = {} }, groups = {}, lights = {} }
	local function add(list, p, rel)
		table.insert(list.parts, p)
		table.insert(list.offs, rel:ToObjectSpace(p.CFrame))
	end
	add(r.static, m.PrimaryPart, base)
	for _, child in ipairs(m:GetChildren()) do
		if child:IsA("Model") then
			local kind = child:GetAttribute("Kind")
			if kind then
				local g = {
					parts = {}, offs = {}, kind = kind, name = child.Name,
					pivot = base:ToObjectSpace(child:GetPivot()),
					axis = child:GetAttribute("Axis") or Vector3.yAxis,
					travel = child:GetAttribute("Travel") or Vector3.zero,
					angle = child:GetAttribute("Angle") or 0,
				}
				local at = base * g.pivot
				for _, d in ipairs(child:GetDescendants()) do if d:IsA("BasePart") then add(g, d, at) end end
				table.insert(r.groups, g)
			else
				for _, d in ipairs(child:GetDescendants()) do if d:IsA("BasePart") then add(r.static, d, base) end end
			end
		elseif child.Name == "Lights" then
			for _, d in ipairs(child:GetChildren()) do
				if d:IsA("BasePart") then
					add(r.static, d, base)
					r.lights[d.Name] = d
				end
			end
		end
	end

	-- Rotor blur disc
	local disc = Instance.new("Part")
	disc.Name = "RotorDisc"; disc.Shape = Enum.PartType.Cylinder
	disc.Size = Vector3.new(0.15, 64, 64)
	disc.Anchored = true; disc.CanCollide = false; disc.CanQuery = false; disc.CastShadow = false
	disc.Material = Enum.Material.SmoothPlastic; disc.Color = Color3.fromRGB(28, 30, 28); disc.Transparency = 0.88
	disc.Parent = m
	r.disc = disc

	-- Spatial UH-60 rotor loop
	local snd = Instance.new("Sound")
	snd.SoundId = ROTOR_SOUND; snd.Looped = true; snd.Volume = 1.9
	snd.RollOffMode = Enum.RollOffMode.InverseTapered
	snd.RollOffMinDistance = 40; snd.RollOffMaxDistance = 900
	snd.Parent = m.PrimaryPart
	snd:Play()
	r.rotorSound = snd

	m.Parent = fxFolder
	return r
end

local function placeRig(r, cf, spin, doors)
	local parts, cfs = {}, {}
	for i, p in ipairs(r.static.parts) do
		parts[#parts + 1] = p; cfs[#cfs + 1] = cf * r.static.offs[i]
	end
	for _, g in ipairs(r.groups) do
		local loc
		if g.kind == "spin" then
			loc = g.pivot * CFrame.fromAxisAngle(g.axis, spin * (g.name == "RotorTail" and 1.8 or 1))
		elseif g.kind == "slide" then
			loc = g.pivot + g.travel * doors
		elseif g.kind == "hinge" then
			loc = g.pivot * CFrame.fromAxisAngle(g.axis, math.rad(g.angle) * doors)
		else
			loc = g.pivot
		end
		local w = cf * loc
		for i, p in ipairs(g.parts) do
			parts[#parts + 1] = p; cfs[#cfs + 1] = w * g.offs[i]
		end
	end
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	if r.disc and r.disc.Parent then
		r.disc.CFrame = cf * CFrame.new(0, 16.5, -2.5) * CFrame.Angles(0, 0, math.pi * 0.5)
	end
end

local active = nil -- { spec, rig, smokePart, washPart, washEmitter, doorPlayed, boardedCam }

local function cleanupActive()
	if not active then return end
	if active.rig and active.rig.model and active.rig.model.Parent then active.rig.model:Destroy() end
	if active.smokePart and active.smokePart.Parent then active.smokePart:Destroy() end
	if active.washPart and active.washPart.Parent then active.washPart:Destroy() end
	active = nil
	Cine.release("evac")
end

local function spawnLzSmokeAndWash(padPos)
	local sm = Instance.new("Part")
	sm.Name = "EvacSmokeBeacon"; sm.Size = Vector3.new(1, 1, 1); sm.Transparency = 1
	sm.Anchored = true; sm.CanCollide = false; sm.CanQuery = false
	sm.CFrame = CFrame.new(padPos + Vector3.new(10, 0.8, 10))
	sm.Parent = fxFolder

	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/smoke_main.dds"
	pe.Color = ColorSequence.new(Color3.fromRGB(220, 42, 36), Color3.fromRGB(165, 36, 36))
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.8), NumberSequenceKeypoint.new(0.5, 5.5), NumberSequenceKeypoint.new(1, 12) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.28), NumberSequenceKeypoint.new(1, 1) })
	pe.Lifetime = NumberRange.new(2.2, 3.8)
	pe.Speed = NumberRange.new(10, 18)
	pe.SpreadAngle = Vector2.new(18, 18)
	pe.Acceleration = Vector3.new(2, 6, 0)
	pe.Rate = 22
	pe.Parent = sm

	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(255, 62, 48); pl.Range = 36; pl.Brightness = 2.6; pl.Parent = sm

	local wp = Instance.new("Part")
	wp.Name = "KestrelRotorWash"; wp.Size = Vector3.new(38, 1, 38); wp.Transparency = 1
	wp.Anchored = true; wp.CanCollide = false; wp.CanQuery = false
	wp.CFrame = CFrame.new(padPos + Vector3.new(0, 0.7, 0))
	wp.Parent = fxFolder
	local wpe = Instance.new("ParticleEmitter")
	wpe.Texture = "rbxasset://textures/particles/smoke_main.dds"
	wpe.Color = ColorSequence.new(Color3.fromRGB(142, 134, 122))
	wpe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 14) })
	wpe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.52), NumberSequenceKeypoint.new(1, 1) })
	wpe.Lifetime = NumberRange.new(1.2, 2.0)
	wpe.Speed = NumberRange.new(26, 44)
	wpe.SpreadAngle = Vector2.new(85, 85)
	wpe.Drag = 1.6
	wpe.Rate = 0
	wpe.Parent = wp

	return sm, wp, wpe
end

heliEv.OnClientEvent:Connect(function(kind, data)
	if kind == "start" and type(data) == "table" then
		cleanupActive()
		local r = buildKestrelRig()
		if not r then return end
		local sm, wp, wpe = spawnLzSmokeAndWash(data.padPos)
		active = {
			spec = data, rig = r,
			smokePart = sm, washPart = wp, washEmitter = wpe,
			doorOpenPlayed = false, doorClosePlayed = false, boardedCam = false,
		}
	elseif kind == "boarded" then
		if active then
			active.boardedCam = true
			Cine.take("evac") -- HUD, spells and your own body stay out of the shot
		end
	elseif kind == "cancel" then -- a new loop started
		cleanupActive()
	end
end)
player.CharacterAdded:Connect(function() if active then active.boardedCam = false end Cine.release("evac") end)
local camParams = RaycastParams.new()
camParams.FilterType = Enum.RaycastFilterType.Exclude

local spinAngle = 0
RunService.RenderStepped:Connect(function(dt)
	if not active then return end
	local s = active.spec
	local nowT = workspace:GetServerTimeNow()
	if nowT >= s.doneAt then
		cleanupActive()
		return
	end

	spinAngle += dt * 24
	local pad = s.padPos
	local landCF = CFrame.new(pad + Vector3.new(0, 0.55, 0))
	local cf, doors = landCF, 0
	local alt = 0

	local approachEnd = s.t0 + 12
	local descentStart = s.landAt - 12

	if nowT < approachEnd then
		-- Scream in from northern horizon into orbit ring!
		local u = smooth((nowT - s.t0) / 12)
		local startPos = pad + Vector3.new(380, 165, -420)
		local ringPos = pad + Vector3.new(66, 62, 0)
		local pos = startPos:Lerp(ringPos, u)
		local fwd = (ringPos - startPos).Unit
		cf = CFrame.lookAt(pos, pos + fwd) * CFrame.Angles(math.rad(-10 * (1 - u)), 0, math.rad(-14 * u))
		alt = pos.Y - pad.Y
	elseif nowT < descentStart then
		-- Low gun-run orbit circling the Highway LZ while door gunners clear anomalies!
		local ang = (nowT - approachEnd) * 0.48
		local pos = pad + Vector3.new(math.cos(ang) * 66, 62 + math.sin(ang * 2) * 3, math.sin(ang) * 66)
		local tang = Vector3.new(-math.sin(ang), 0, math.cos(ang)).Unit
		cf = CFrame.lookAt(pos, pos + tang) * CFrame.Angles(math.rad(-5), 0, math.rad(-18))
		alt = pos.Y - pad.Y
	elseif nowT < s.landAt then
		-- Smooth vertical flare & touchdown onto the Helipad / Highway LZ!
		local u = smooth((nowT - descentStart) / 12)
		local startAng = (descentStart - approachEnd) * 0.48
		local fromPos = pad + Vector3.new(math.cos(startAng) * 66, 62, math.sin(startAng) * 66)
		local goalPos = landCF.Position
		local pos = fromPos:Lerp(goalPos, u) + Vector3.new(0, math.sin(u * math.pi) * 6, 0)
		local lookDir = Vector3.new(0, 0, -1)
		local flarePitch = math.sin(u * math.pi) * 10
		cf = CFrame.lookAt(pos, pos + lookDir) * CFrame.Angles(math.rad(flarePitch), 0, 0)
		alt = pos.Y - pad.Y
	elseif nowT < s.departAt then
		-- Landed on Helipad: slide BOTH cabin doors open for boarding!
		cf = landCF
		alt = 0
		local sinceLand = nowT - s.landAt
		local untilDep = s.departAt - nowT
		if untilDep < 1.2 then
			doors = smooth(untilDep / 1.2)
			if not active.doorClosePlayed then
				active.doorClosePlayed = true
				local ds = Instance.new("Sound"); ds.SoundId = DOOR_SOUND; ds.Volume = 0.85; ds.Parent = active.rig.model.PrimaryPart; ds:Play()
			end
		else
			doors = smooth(sinceLand / 1.1)
			if not active.doorOpenPlayed then
				active.doorOpenPlayed = true
				local ds = Instance.new("Sound"); ds.SoundId = DOOR_SOUND; ds.Volume = 0.85; ds.Parent = active.rig.model.PrimaryPart; ds:Play()
			end
		end
	else
		-- Dramatic liftoff & climb out into the sky!
		local u = math.clamp((nowT - s.departAt) / (s.doneAt - s.departAt), 0, 1)
		local climb = u * u
		local pos = landCF.Position + Vector3.new(-140 * climb, 12 + 190 * climb, -360 * climb)
		local fwd = Vector3.new(-0.35, 0.15, -1).Unit
		cf = CFrame.lookAt(pos, pos + fwd) * CFrame.Angles(math.rad(-14 * math.min(1, u * 2)), 0, math.rad(12 * math.min(1, u * 2)))
		alt = pos.Y - pad.Y
	end

	placeRig(active.rig, cf, spinAngle, doors)

	-- Rotor-wash dust when hovering low over the pad
	if active.washEmitter then
		active.washEmitter.Rate = (alt < 42) and math.floor(48 * (1 - alt / 42)) or 0
	end

	-- Blinking aviation strobe beacons
	local blink = (math.floor(nowT * 2.2) % 2 == 0)
	for name, part in pairs(active.rig.lights) do
		if name:lower():find("beacon") or name:lower():find("strobe") then
			local lt = part:FindFirstChildOfClass("PointLight") or part:FindFirstChildOfClass("SpotLight")
			if lt then lt.Enabled = blink end
		end
	end

	-- Cinematic chase camera once player boards Kestrel 2!
	if active.boardedCam then
		local cam = workspace.CurrentCamera
		-- from the road beside it, then after it; never inside a tree or a wall
		local look = cf.Position + Vector3.new(0, 6, 0)
		local up = nowT > s.departAt and smooth((nowT - s.departAt) / (s.doneAt - s.departAt) * 1.5) or 0
		local camPos = (pad + Vector3.new(17, 7, 42)):Lerp(cf.Position + Vector3.new(34, 12, 64), up)
		camParams.FilterDescendantsInstances = { fxFolder, player.Character, workspace:FindFirstChild("Enemies"), workspace:FindFirstChild("Allies") }
		local hit = workspace:Raycast(look, camPos - look, camParams)
		if hit then camPos = look + (hit.Position - look) * 0.92 end
		cam.CFrame = CFrame.lookAt(camPos, look)
		cam.FieldOfView = 60
	end
end)

-- (cam 1) Dec 24 2026
