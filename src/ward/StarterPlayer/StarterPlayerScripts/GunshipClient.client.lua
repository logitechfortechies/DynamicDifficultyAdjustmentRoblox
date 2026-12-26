--!nocheck
-- GunshipClient (client, match place) - Nov 23 2026
-- Draws Raijin 1-1 from GunshipService's remote GunshipFx:
--   sortie  : a local rig of TLN_Kestrel + TLN_ESSS (our Blender models; the weapons package is built
--             in the Kestrel's frame, so it bolts on with no offset), placed every frame from
--             GunshipPath at server time: rotors, blinking beacons, searchlight, rotor sound.
--   missile : the missile leaves its rail and flies on a smoke trail (the boom is DestructionClient's)
--   burst   : door-gun tracers into the pack

local RS = game:GetService("ReplicatedStorage")
local HG = RS:WaitForChild("HorrorGame")
if not require(HG:WaitForChild("Modules"):WaitForChild("PlaceConfig")).isMatch() then return end

local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local Path = require(HG.Modules:WaitForChild("GunshipPath"))
local templates = HG:WaitForChild("Vehicles", 30)
local remote = HG:WaitForChild("Remotes"):WaitForChild("GunshipFx", 60)
if not remote or not templates then return end

local ROTOR_SOUND = "rbxassetid://18630771616"
local LAUNCH_SOUND = "rbxassetid://122942867574393"
local GUN_SOUND = "rbxassetid://115357684629977"

local folder = Instance.new("Folder")
folder.Name = "GunshipFX"
folder.Parent = workspace

local function now() return workspace:GetServerTimeNow() end
local rigs = {} -- sortie id -> rig

local function quiet(p)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
end

-- the missile model parts (relative to the missile's own pivot, nose = -Z)
local missileTemplate
local function getMissileTemplate()
	if missileTemplate then return missileTemplate end
	local e = templates:FindFirstChild("TLN_ESSS")
	local g = e and e:FindFirstChild("Missile1")
	if not g then return nil end
	local pv = CFrame.new(g:GetPivot().Position)
	missileTemplate = {}
	for _, p in ipairs(g:GetDescendants()) do
		if p:IsA("BasePart") and p.Name ~= "Pivot" then table.insert(missileTemplate, { p, pv:ToObjectSpace(p.CFrame) }) end
	end
	return missileTemplate
end

local function buildRig(spec)
	local k = templates:FindFirstChild(spec.model or "TLN_Apache") or templates:FindFirstChild("TLN_Apache") or templates:FindFirstChild("TLN_Kestrel")
	local e = templates:FindFirstChild("TLN_ESSS")
	if not k then return nil end
	local m = Instance.new("Model")
	m.Name = "Raijin11"
	local r = { model = m, static = {}, staticRel = {}, spin = {}, missiles = {}, beacons = {} }
	local function addModel(src)
		local c = src:Clone()
		local base = (c.PrimaryPart and c.PrimaryPart.CFrame) or CFrame.identity
		for _, n in ipairs({ "Chassis", "Colliders", "Seats" }) do local x = c:FindFirstChild(n) if x then x:Destroy() end end
		for _, child in ipairs(c:GetChildren()) do
			local kind = child:IsA("Model") and child:GetAttribute("Kind")
			if kind == "spin" then
				local pv = base:ToObjectSpace(child:GetPivot())
				local at = base * pv
				local g = { name = child.Name, parts = {}, rel = {}, pivot = pv, axis = child:GetAttribute("Axis") or Vector3.yAxis, rate = (child.Name == "RotorTail") and 14 or 4.5 }
				for _, p in ipairs(child:GetDescendants()) do
					if p:IsA("BasePart") then quiet(p) table.insert(g.parts, p) table.insert(g.rel, at:ToObjectSpace(p.CFrame)) end
				end
				table.insert(r.spin, g)
				if child.Name == "RotorMain" then r.mainRotor = g end
			else
				local list = {}
				for _, p in ipairs(child:IsA("BasePart") and { child } or child:GetDescendants()) do
					if p:IsA("BasePart") then
						quiet(p)
						table.insert(r.static, p)
						table.insert(r.staticRel, base:ToObjectSpace(p.CFrame))
						table.insert(list, p)
						if p.Name == "BeaconTop" or p.Name == "BeaconLow" then table.insert(r.beacons, p) end
					end
				end
				local idx = kind == "missile" and tonumber(child.Name:match("%d+"))
				if idx then r.missiles[idx] = list end
			end
		end
		c.Parent = m
	end
	addModel(k)
	if e and k.Name == "TLN_Kestrel" then addModel(e) end
	if spec.nation then -- the paint of its army
		local col = require(HG.Modules:WaitForChild("VehicleData")).PAINT[spec.nation]
		for _, p in ipairs(col and m:GetDescendants() or {}) do if p:IsA("BasePart") and p:GetAttribute("Paint") then p.Color = col end end
	end
	-- Faint spinning rotor blur disc (matches Kestrel 2 extraction heli)
	local disc = Instance.new("Part")
	disc.Name = "RotorDisc"
	disc.Shape = Enum.PartType.Cylinder
	disc.Size = Vector3.new(0.15, 65.4, 65.4)
	quiet(disc)
	disc.CastShadow = false
	disc.Material = Enum.Material.SmoothPlastic
	disc.Color = Color3.fromRGB(28, 30, 28)
	disc.Transparency = 0.88
	disc.Parent = m
	r.disc = disc
	local snd = Instance.new("Part")
	quiet(snd)
	snd.Transparency = 1
	snd.Size = Vector3.one
	snd.Parent = m
	local s = Instance.new("Sound")
	s.SoundId = ROTOR_SOUND
	s.Looped = true
	s.Volume = 2.4
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 60
	s.RollOffMaxDistance = 1300
	s.Parent = snd
	s:Play()
	r.sound = snd
	m.Parent = folder
	return r
end

local function startSortie(spec)
	if rigs[spec.id] then return end
	local r = buildRig(spec)
	if not r then return end
	rigs[spec.id] = r
	local conn
	local spinPhase = 0
	conn = RunService.RenderStepped:Connect(function(dt)
		local t = now()
		local cf = Path.cframe(spec, t)
		if not cf then
			if t > spec.t0 then
				conn:Disconnect()
				rigs[spec.id] = nil
				r.model:Destroy()
			end
			return
		end
		-- Accumulate spin modulo 2*pi (using raw Unix server time overflows 32-bit float angle precision and freezes rotors)
		spinPhase = (spinPhase + dt) % 1000
		local parts, cfs = {}, {}
		for i, p in ipairs(r.static) do
			parts[#parts + 1] = p
			cfs[#cfs + 1] = cf * r.staticRel[i]
		end
		for _, g in ipairs(r.spin) do
			local ang = ((spinPhase * g.rate) % 1) * math.pi * 2
			local rot = cf * g.pivot * CFrame.fromAxisAngle(g.axis, ang)
			for i, p in ipairs(g.parts) do
				parts[#parts + 1] = p
				cfs[#cfs + 1] = rot * g.rel[i]
			end
		end
		if r.disc and r.mainRotor then
			parts[#parts + 1] = r.disc
			cfs[#cfs + 1] = cf * r.mainRotor.pivot * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, math.rad(90))
		end
		parts[#parts + 1] = r.sound
		cfs[#cfs + 1] = cf
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		local on = (t % 1) < 0.12
		for _, b in ipairs(r.beacons) do b.LocalTransparencyModifier = on and 0 or 0.9 end
	end)
end

local function sound(id, pos, vol, maxd, life)
	local a = Instance.new("Part")
	quiet(a)
	a.Transparency = 1
	a.Size = Vector3.one
	a.CFrame = CFrame.new(pos)
	a.Parent = folder
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = vol
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 30
	s.RollOffMaxDistance = maxd or 800
	s.Parent = a
	s:Play()
	Debris:AddItem(a, life or 6)
end

local function missile(d)
	local r = rigs[d.id]
	if r and r.missiles[d.rail] then
		for _, p in ipairs(r.missiles[d.rail]) do p.LocalTransparencyModifier = 1 end
	end
	sound(LAUNCH_SOUND, d.from, 2.2, 900, 5)
	local tpl = getMissileTemplate()
	local m = Instance.new("Model")
	m.Name = "Hellfire"
	local parts, rel = {}, {}
	if tpl then
		for _, x in ipairs(tpl) do
			local p = x[1]:Clone()
			quiet(p)
			p.Parent = m
			table.insert(parts, p)
			table.insert(rel, x[2])
		end
	end
	-- exhaust: fire, smoke trail, light
	local tail = Instance.new("Part")
	quiet(tail)
	tail.Transparency = 1
	tail.Size = Vector3.new(0.4, 0.4, 0.4)
	tail.Parent = m
	local a0 = Instance.new("Attachment") a0.Position = Vector3.new(0, 0.35, 0) a0.Parent = tail
	local a1 = Instance.new("Attachment") a1.Position = Vector3.new(0, -0.35, 0) a1.Parent = tail
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Lifetime = 1.6
	trail.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 6) })
	trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	trail.Color = ColorSequence.new(Color3.fromRGB(200, 196, 188), Color3.fromRGB(120, 116, 110))
	trail.FaceCamera = true
	trail.Parent = tail
	local fire = Instance.new("ParticleEmitter")
	fire.Texture = "rbxasset://textures/particles/fire_main.dds"
	fire.Color = ColorSequence.new(Color3.fromRGB(255, 240, 200), Color3.fromRGB(255, 110, 30))
	fire.LightEmission = 1
	fire.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 0.2) })
	fire.Lifetime = NumberRange.new(0.08, 0.16)
	fire.Rate = 120
	fire.Speed = NumberRange.new(4, 8)
	fire.Parent = tail
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 170, 90)
	light.Range = 22
	light.Brightness = 3
	light.Shadows = false
	light.Parent = tail
	m.Parent = folder
	local from, to, t0, dur = d.from, d.to, d.t, math.max(0.1, d.dur)
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local a = (now() - t0) / dur
		if a >= 1 then
			conn:Disconnect()
			for _, p in ipairs(parts) do p:Destroy() end
			fire.Enabled = false
			light:Destroy()
			Debris:AddItem(m, 2)
			return
		end
		a = math.max(a, 0)
		local pos = Path.missile(from, to, a)
		local ahead = Path.missile(from, to, math.min(1, a + 0.02))
		local cf = CFrame.lookAt(pos, ahead + Vector3.new(0, 1e-3, 0))
		local cfs = {}
		for i = 1, #parts do cfs[i] = cf * rel[i] end
		table.insert(parts, tail)
		table.insert(cfs, cf * CFrame.new(0, 0, 3.6))
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		table.remove(parts)
	end)
end

local function burst(d)
	local r = rigs[d.id]
	local spec = r and r.spec
	local t0, dur = d.t, d.dur or 1
	local fired = 0
	local conn
	conn = RunService.Heartbeat:Connect(function()
		local t = now()
		if t > t0 + dur then conn:Disconnect() return end
		if t < t0 or t - fired < 0.07 then return end
		fired = t
		local from = d.spec and Path.nose(d.spec, t) or (r and r.lastNose) or d.to + Vector3.new(0, 120, 0)
		local to = d.to + Vector3.new(math.random(-30, 30) / 10, math.random(0, 20) / 10, math.random(-30, 30) / 10)
		local tr = Instance.new("Part")
		quiet(tr)
		tr.Material = Enum.Material.Neon
		tr.Color = Color3.fromRGB(255, 200, 110)
		tr.Size = Vector3.new(0.22, 0.22, 7)
		tr.CFrame = CFrame.lookAt(from, to)
		tr.Parent = folder
		local tw = game:GetService("TweenService"):Create(tr, TweenInfo.new(0.14, Enum.EasingStyle.Linear), { CFrame = CFrame.lookAt(to, to + (to - from).Unit) })
		tw:Play()
		Debris:AddItem(tr, 0.16)
		if math.random() < 0.35 then sound(GUN_SOUND, from, 1.4, 700, 2) end
	end)
end

remote.OnClientEvent:Connect(function(d)
	if type(d) ~= "table" then return end
	if d.kind == "sortie" and type(d.spec) == "table" then
		startSortie(d.spec)
		if rigs[d.spec.id] then rigs[d.spec.id].spec = d.spec end
	elseif d.kind == "missile" then
		missile(d)
	elseif d.kind == "burst" then
		local r = rigs[d.id]
		d.spec = r and r.spec
		burst(d)
	end
end)

-- (air 1) Dec 26 2026

-- (model 1) Dec 26 2026
