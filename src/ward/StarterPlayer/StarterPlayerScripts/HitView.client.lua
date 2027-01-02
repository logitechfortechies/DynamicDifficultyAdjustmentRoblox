--!nocheck
-- HitView (StarterPlayerScripts, Jan 1 2027, Alex: "a penetration image like in War Thunder"): after you hit an armoured vehicle a small picture of it
-- comes up. The plates are see-through, inside stand the engine, the ammunition, the gun and the crew, and you see your shell fly in: where it
-- met the plate, how far it got, what it broke. Below it: your round in millimetres against the plate in millimetres.
-- ArmourService sends it (remote MountedGunFx, { view = { ... } }, everything in the space of the Chassis).
local RS = game:GetService("ReplicatedStorage")
local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
if not require(Modules:WaitForChild("PlaceConfig")).isMatch() then return end
local RunService = game:GetService("RunService")
local H = require(Modules:WaitForChild("HudLayout"))
local VData = require(Modules:WaitForChild("VehicleData"))
local Steel = require(Modules:WaitForChild("ArmourData"))
local fx = HG:WaitForChild("Remotes"):WaitForChild("MountedGunFx", 60)
local kit = HG:WaitForChild("HitParts", 60)
if not fx or not kit then return end
local C, W = H.C, Enum.FontWeight
local WIDTH, HIGH = 316, 212
local GHOST, FINE, HURT, BROKEN = Color3.fromRGB(118, 126, 126), Color3.fromRGB(196, 200, 198), Color3.fromRGB(226, 156, 40), Color3.fromRGB(206, 30, 22)
local MAN, SHELLS = Color3.fromRGB(222, 200, 160), Color3.fromRGB(176, 142, 78)
local function new(cls, p) local x = Instance.new(cls) for k, v in pairs(p) do if k ~= "Parent" then x[k] = v end end x.Parent = p.Parent return x end
local function label(parent, size, x, y, w, h, align, weight)
	return new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), Text = "", TextSize = size, TextColor3 = C.BONE, TextXAlignment = align or Enum.TextXAlignment.Left, FontFace = H.oswald(weight), TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 4, Parent = parent })
end

local card = new("CanvasGroup", { Name = "HitView", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -H.MARGIN, 0, 332), Size = UDim2.fromOffset(WIDTH, HIGH + 56), BackgroundColor3 = C.INK, BackgroundTransparency = 0.12, BorderSizePixel = 0, GroupTransparency = 1, Visible = false, Parent = H.canvas() })
new("UIStroke", { Color = C.LINE, Transparency = H.STROKE_T, Parent = card })
local red = new("Frame", { BackgroundColor3 = C.ACCENT, BorderSizePixel = 0, Position = UDim2.fromOffset(12, 11), Size = UDim2.fromOffset(3, 15), ZIndex = 4, Parent = card })
local title = label(card, 17, 23, 8, 150, 20, nil, W.Bold)
local word = label(card, 15, 120, HIGH + 2, WIDTH - 132, 22, Enum.TextXAlignment.Right, W.Bold)
local place = label(card, 14, 12, HIGH + 2, 130, 22)
local mine = label(card, 15, 12, HIGH + 27, 150, 20)
local plate = label(card, 15, WIDTH - 162, HIGH + 27, 150, 20, Enum.TextXAlignment.Right)
local rail = new("Frame", { BackgroundColor3 = C.FAINT, BorderSizePixel = 0, Position = UDim2.fromOffset(12, HIGH + 48), Size = UDim2.fromOffset(WIDTH - 24, 3), ZIndex = 4, Parent = card })
local fill = new("Frame", { BackgroundColor3 = C.SOFT, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1), ZIndex = 4, Parent = rail })
local vp = new("ViewportFrame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(WIDTH, HIGH), Ambient = Color3.fromRGB(120, 122, 126), LightColor = Color3.fromRGB(255, 246, 228), LightDirection = Vector3.new(-0.4, -1, -0.5), ZIndex = 2, Parent = card })
local cam = new("Camera", { FieldOfView = 24, Parent = vp })
vp.CurrentCamera = cam
local world = new("WorldModel", { Parent = vp })

local function put(name, cf, size, color, parent)
	local t = kit:FindFirstChild(name)
	if not t then return nil end
	local p = t:Clone()
	p.Size, p.CFrame, p.Color, p.Material, p.Anchored = size, cf, color, Enum.Material.SmoothPlastic, true
	p.Parent = parent or world
	return p
end
local function scaled(name, k) local t = kit:FindFirstChild(name) return t and t.Size * k or Vector3.one end

local S -- what is on the picture now
local function state(v) return v <= 0 and BROKEN or v < 1 and HURT or FINE end
local function mod(m, n) return m:GetAttribute("Mod_" .. n) or 1 end
local function build(m, d, view)
	world:ClearAllChildren()
	local ch = m:FindFirstChild("Chassis")
	local base = ch.CFrame:Inverse()
	local s = { m = m, d = d, t0 = os.clock(), till = 0, paths = {}, parts = {}, n = 0 }
	-- the plates: the real meshes, see-through
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("MeshPart") and p.Transparency < 1 and not p:FindFirstAncestor("Seats") and math.max(p.Size.X, p.Size.Y, p.Size.Z) > 1 then
			local owner = p.Parent and p.Parent.Name or ""
			local track = owner:sub(1, 6) == "TrackL" and "TrackL" or owner:sub(1, 6) == "TrackR" and "TrackR" or nil
			local wheel = not track and m:GetAttribute("Wheeled") and owner:match("^%a+([LR])%d") or nil
			local c = Instance.new("MeshPart")
			local ok = pcall(function() c = p:Clone() end)
			if ok and c then
				for _, x in ipairs(c:GetChildren()) do x:Destroy() end
				c.TextureID, c.Material, c.Color, c.Anchored, c.CastShadow = "", Enum.Material.SmoothPlastic, GHOST, true, false
				c.Transparency = track and 0.8 or wheel and 0.72 or p.Name == "Run" and 0.9 or 0.86
				c.CFrame = base * p.CFrame
				c.Parent = world
				local key = track or wheel and "Track" .. wheel
				if key then s.parts[#s.parts + 1] = { p = c, mod = key, ghost = true } end
			end
		end
	end
	local function add(p, key) if p then s.parts[#s.parts + 1] = { p = p, mod = key } end return p end
	local veh = ch:GetAttribute("ChToVeh") or CFrame.new()
	local k = d.half.X / 7.6 -- the parts are made for a wide tank
	-- the engine stands across the back (or the front), with its gearbox to the end plate
	local front = d.engineFront and -1 or 1
	local e = kit:FindFirstChild("Engine")
	if e then
		local q = math.min(d.half.X * 1.0 / e.Size.X, d.half.Z * 0.5 / e.Size.Z) * (front < 0 and 0.9 or 1)
		add(put("Engine", veh * CFrame.new(front < 0 and d.half.X * 0.28 or 0, 3.6, d.half.Z * 0.62 * front) * CFrame.Angles(0, front < 0 and math.pi or 0, 0), e.Size * q, FINE), "Engine")
	end
	local ty, gun = m:FindFirstChild("TurretYaw"), m:FindFirstChild("TurretGun")
	local yaw, pit = ty and ty.PrimaryPart, gun and gun.PrimaryPart
	if yaw then
		local wide = math.min(d.half.X * 1.15, 8.6) * (d.class:find("TANK") and 1 or 0.72)
		local r = kit:FindFirstChild("TurretRing")
		if r then add(put("TurretRing", base * yaw.CFrame * CFrame.new(0, -0.3, 0), r.Size * (wide / r.Size.X), FINE), "Turret") end
	end
	if pit then add(put("Breech", base * pit.CFrame * CFrame.new(0, 0, 0.6), scaled("Breech", d.class:find("TANK") and 3.4 or 2), FINE), "Gun") end
	local at, _, how = Steel.store(m, d)
	if at then
		if how == "ring" then local r = kit.AmmoRing s.ammo = put("AmmoRing", base * at * CFrame.new(0, 0.3, 0), r.Size * (math.min(d.half.X * 1.05, 7.4) / r.Size.X), SHELLS)
		else local r = kit.AmmoRack s.ammo = put("AmmoRack", base * at * CFrame.new(0, -0.1, 0), r.Size * (math.min(d.half.X * 1.1, 8) / r.Size.X), SHELLS) end
	end
	s.men = {}
	for _, x in ipairs(m.Seats:GetChildren()) do
		if (x:IsA("Seat") or x:IsA("VehicleSeat")) and x:GetAttribute("Closed") and x.Occupant then
			s.men[x.Name] = put("Crew", base * x.CFrame * CFrame.new(0, 0.9, -0.2), scaled("Crew", 2.5), MAN)
		end
	end
	-- the camera stands on the side the shot came from, a little above
	local dir = Vector3.new(view.dir.X, 0, view.dir.Z)
	dir = dir.Magnitude > 0.05 and dir.Unit or -Vector3.zAxis
	s.look = math.atan2(-dir.X, -dir.Z)
	s.side = (dir:Cross(Vector3.yAxis)):Dot(Vector3.new(view.at.X, 0, view.at.Z)) >= 0 and 1 or -1
	s.mid = veh.Position + Vector3.new(0, 5.4, 0)
	s.far = math.max(d.half.Z, d.half.X) * 2 * 1.62
	return s
end
local function line(a, b, thick, color, clear)
	local len = (b - a).Magnitude
	local p = new("Part", { Shape = Enum.PartType.Cylinder, Anchored = true, CastShadow = false, Material = Enum.Material.Neon, Color = color, Transparency = clear or 0, Size = Vector3.new(math.max(len, 0.05), thick, thick), CFrame = len > 0.01 and CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0) or CFrame.new(a), Parent = world })
	return p
end
local function stretch(p, a, b, thick) local len = (b - a).Magnitude p.Size = Vector3.new(math.max(len, 0.05), thick, thick) if len > 0.01 then p.CFrame = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0) end end

local function shoot(s, v) -- one more shot in the picture
	s.n += 1
	local small = v.kind == "cannon" or v.kind == "hmg"
	local way = v.dir.Unit
	local thick = small and 0.16 or 0.3
	local col = v.through and C.RED or C.AMBER
	local from = v.at - way * (small and 9 or 15)
	local p = { t = os.clock(), v = v, from = from, way = way, thick = thick, small = small, body = line(from, from + way * 0.1, thick, col), col = col }
	local k = kit:FindFirstChild(v.heat and "Missile" or "Dart")
	if k and not small then p.shell = put(k.Name, CFrame.lookAt(from, v.at), k.Size * (v.heat and 4.6 or 6.5), Color3.fromRGB(225, 222, 210)) end
	s.paths[#s.paths + 1] = p
	if #s.paths > 14 then local o = table.remove(s.paths, 1) for _, x in ipairs({ o.body, o.shell, o.inner, o.off }) do x:Destroy() end for _, x in ipairs(o.bits or {}) do x[1]:Destroy() end end
	s.last, s.till = v, os.clock() + (v.dead and 4.6 or small and 2.6 or 3.8)
end
local function met(s, p) -- it has arrived
	local v = p.v
	p.done = os.clock()
	if p.shell then p.shell:Destroy() p.shell = nil end
	if v.through then
		p.inner = line(v.at, v.at + p.way * 0.1, p.thick * 0.8, C.RED)
		p.bits = {}
		local n = p.small and 3 or 9
		local rnd = Random.new(s.n * 7 + 3)
		for _ = 1, n do -- what the plate throws into the room behind it
			local w = (CFrame.lookAt(Vector3.zero, p.way) * CFrame.Angles(0, 0, rnd:NextNumber(0, 6.28)) * CFrame.Angles(math.rad(rnd:NextNumber(5, p.small and 14 or 26)), 0, 0)).LookVector
			p.bits[#p.bits + 1] = { line(v.at, v.at + w * 0.1, p.thick * 0.28, C.AMBER, 0.25), w, rnd:NextNumber(0.45, 1) * (v.deep or 8) }
		end
	else
		local n = v.n.Magnitude > 0 and v.n.Unit or -p.way
		local w = v.bounce and (p.way - n * 2 * p.way:Dot(n)).Unit or nil
		if w then p.off, p.offWay = line(v.at, v.at + w * 0.1, p.thick * 0.7, C.AMBER, 0.2), w end
	end
	for name, man in pairs(s.men) do if v.men and table.find(v.men, name) then man.Color = BROKEN end end
	if v.ammo and s.ammo then s.ammo.Color = v.word == "AMMUNITION HIT" and BROKEN or HURT end
	if v.dead then
		for _, x in ipairs(s.parts) do x.p.Color = BROKEN end
		for _, x in pairs(s.men) do x.Color = BROKEN end
		if s.ammo then s.ammo.Color = BROKEN end
	end
	-- the words
	word.Text, word.TextColor3 = (v.word or ""):gsub("^.- PENETRATED$", "PENETRATED"), v.good and C.BONE or C.RED
	if v.dead then word.TextColor3 = C.AMBER end
	place.Text = tostring(v.place or ""):upper()
	mine.Text, plate.Text = ("SHELL  %d MM"):format(v.force or 0), ("ARMOUR  %d MM"):format(v.mm or 0)
	mine.TextColor3, plate.TextColor3 = v.through and C.BONE or C.DIM, v.through and C.DIM or C.BONE
	fill.BackgroundColor3 = v.through and C.AMBER or C.RED
	fill.Size = UDim2.fromScale(math.clamp((v.force or 0) / math.max(1, (v.mm or 1)) * 0.5, 0.02, 1), 1)
end

local alpha = 0
new("Frame", { BackgroundColor3 = C.BONE, BackgroundTransparency = 0.3, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(2, 9), ZIndex = 5, Parent = rail })
RunService.RenderStepped:Connect(function(dt)
	if not S then return end
	local t = os.clock()
	alpha = math.clamp(alpha + (t < S.till and dt / 0.12 or -dt / 0.4), 0, 1)
	card.GroupTransparency = 1 - alpha
	if alpha <= 0 and t >= S.till then card.Visible = false world:ClearAllChildren() S = nil return end
	card.Visible = true
	local a = S.look + S.side * (0.72 + (t - S.t0) * 0.035) -- it turns, slowly: that is what makes it deep
	local off = CFrame.Angles(0, a, 0) * CFrame.Angles(-0.36, 0, 0) * Vector3.new(0, 0, S.far)
	cam.CFrame = CFrame.lookAt(S.mid + off, S.mid)
	for _, p in ipairs(S.paths) do
		local e = t - p.t
		local fly = p.small and 0.06 or 0.24
		if not p.done then
			local k = math.min(1, e / fly)
			local tip = p.from:Lerp(p.v.at, k)
			stretch(p.body, p.from, tip, p.thick)
			if p.shell then p.shell.CFrame = CFrame.lookAt(tip - p.way * 2, tip) end
			if k >= 1 then met(S, p) end
		else
			local k = math.min(1, (t - p.done) / (p.small and 0.08 or 0.2))
			local out = 1 - (1 - k) ^ 2
			if p.inner then stretch(p.inner, p.v.at, p.v.at + p.way * p.v.deep * out, p.thick * 0.8) end
			for _, x in ipairs(p.bits or {}) do stretch(x[1], p.v.at, p.v.at + x[2] * x[3] * out, p.thick * 0.28) end
			if p.off then stretch(p.off, p.v.at, p.v.at + p.offWay * 9 * out, p.thick * 0.7) end
		end
	end
	if not S.last.dead and S.m.Parent and (S.tick or 0) < t then -- what is broken, as it stands now
		S.tick = t + 0.15
		if S.paths[1] and S.paths[#S.paths].done then
			for _, x in ipairs(S.parts) do
				local c = state(mod(S.m, x.mod))
				x.p.Color = x.ghost and c == FINE and GHOST or c
				if x.ghost then x.p.Transparency = c == FINE and 0.8 or 0.25 end
			end
		end
	end
end)

fx.OnClientEvent:Connect(function(d)
	local v = type(d) == "table" and d.view
	if type(v) ~= "table" or typeof(v.m) ~= "Instance" or typeof(v.at) ~= "Vector3" or typeof(v.dir) ~= "Vector3" then return end
	if _G.TLN_HitView == false then return end -- Settings
	local data = VData.of(v.m)
	if not data or not v.m:FindFirstChild("Chassis") then return end
	if not S or S.m ~= v.m or v.kind == "shell" or v.kind == "missile" or os.clock() > S.till then
		local ok, s = pcall(build, v.m, data, v)
		if not ok then warn("[HitView] " .. tostring(s)) return end
		S = s
		title.Text, word.Text, place.Text, mine.Text, plate.Text, fill.Size = data.name:upper(), "", "", "", "", UDim2.fromScale(0, 1)
	end
	shoot(S, v)
end)
