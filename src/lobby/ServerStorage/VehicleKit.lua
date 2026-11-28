-- VehicleKit (edit-time tool; the Sanctuary copy, Nov 27 2026 - the ward's builds the drive rig too)
--
-- Builds the JGSDF vehicle templates from the Blender exports (Tools\vehicles\veh_kit.py)
-- into ReplicatedStorage.HorrorGame.Vehicles: TLN_Kestrel (the helicopter), TLN_ESSS (Raijin 1-1's
-- stub wings + missiles, bolts onto the Kestrel with no offset), TLN_Grenade, TLN_HMV (visual).
-- In the Sanctuary they dress the heliport and the Duty Roster portraits.
-- Each FBX object is "<V>_<Part>_<Set><n>"; marker cubes (MarkO / MarkUp / MarkFwd) give origin,
-- scale and facing. Template: Model <V> (PrimaryPart Root, ground point, front = -Z), Body,
-- moving parts (Model, PrimaryPart "Pivot" + Kind / Axis / Travel / Angle / Radius), Lights, Anchors.
--   require(game.ServerStorage.VehicleKit).buildAll()

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local VK = {}
local M = Enum.Material
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
local function v3(t) return Vector3.new(t[1], t[2], t[3]) end

VK.SPECS = {
	TLN_Kestrel = {
		asset = 87253348901689,
		tex = {
			Hull = { 80189664820580, 87031471551552, 101959495788616, 137783839771831 },
			Gear = { 77508036237318, 136643077390931, 93970068606678, 86286024589510 },
			Cabin = { 78408878534079, 104447465692381, 100617737630677, 94357634438427 },
			Rotor = { 124134612674133, 113220330021830, 117282051779683, 126176629333356 },
		},
		parts = {
			RotorMain = { kind = "spin", pivot = { 0, 14.48, -7.0 }, axis = { 0, 1, 0 }, radius = 32.72 },
			RotorTail = { kind = "spin", pivot = { 1.6, 14.64, 31.92 }, axis = { 0.93969, 0.34202, 0 }, radius = 6.72 },
			DoorL = { kind = "slide", pivot = { -4.84, 6.0, -12.72 }, travel = { 0, 0, 7.8 } },
			DoorR = { kind = "slide", pivot = { 4.84, 6.0, -12.72 }, travel = { 0, 0, 7.8 } },
		},
		anchors = {
			Seat1 = { 3.36, 4.8, 2.2, 0, 0, -1 }, Seat2 = { 1.16, 4.8, 2.2, 0, 0, -1 }, Seat3 = { -1.16, 4.8, 2.2, 0, 0, -1 },
			Seat4 = { -3.36, 4.8, 2.2, 0, 0, -1 }, Gunner1 = { -2.2, 4.8, -17.4, -1, 0, 0 }, Gunner2 = { 2.2, 4.8, -17.4, 1, 0, 0 },
			Pilot = { 2.0, 4.8, -21.4, 0, 0, -1 }, CoPilot = { -2.0, 4.8, -21.4, 0, 0, -1 },
			BoardL = { -7.6, 0, -12.8, 1, 0, 0 }, BoardR = { 7.6, 0, -12.8, -1, 0, 0 },
			MuzzleL = { -7.84, 7.04, -17.68, -1, 0, 0 }, MuzzleR = { 7.84, 7.04, -17.68, 1, 0, 0 },
		},
		lights = {
			{ "Searchlight", { 0, 1.9, -22.4 }, { 1.1, 0.15, 1.1 }, rgb(255, 244, 214), "spot", { face = "Bottom", range = 90, angle = 55, brightness = 8 } },
			{ "NavPort", { -4.25, 9.75, -19.4 }, { 0.35, 0.35, 0.35 }, rgb(255, 30, 20), "point", { range = 6, brightness = 2 } },
			{ "NavStbd", { 4.25, 9.75, -19.4 }, { 0.35, 0.35, 0.35 }, rgb(40, 255, 70), "point", { range = 6, brightness = 2 } },
			{ "BeaconTop", { 0, 17.75, 33.4 }, { 0.5, 0.35, 0.5 }, rgb(255, 20, 10), "point", { range = 7, brightness = 1.5, blink = true } },
			{ "BeaconLow", { 0, 2.35, -4.8 }, { 0.5, 0.3, 0.5 }, rgb(255, 20, 10), "point", { range = 6, brightness = 1.2, blink = true } },
			{ "TailLight", { 0, 15.6, 34.2 }, { 0.25, 0.3, 0.2 }, rgb(255, 250, 235), "point", { range = 6, brightness = 2 } },
			{ "Dome1", { 0, 9.2, -14.4 }, { 0.64, 0.12, 0.4 }, rgb(255, 40, 30), "point", { range = 7, brightness = 0.5 } },
			{ "Dome2", { 0, 9.2, -7.6 }, { 0.64, 0.12, 0.4 }, rgb(255, 40, 30), "point", { range = 7, brightness = 0.5 } },
			{ "Dome3", { 0, 9.2, -0.8 }, { 0.64, 0.12, 0.4 }, rgb(255, 40, 30), "point", { range = 7, brightness = 0.5 } },
			{ "MFD1", { 2.64, 5.72, -25.99 }, { 1.0, 0.84, 0.05 }, rgb(40, 140, 80), nil, { tilt = 14 } },
			{ "MFD2", { 1.36, 5.72, -25.99 }, { 1.0, 0.84, 0.05 }, rgb(40, 140, 80), nil, { tilt = 14 } },
			{ "MFD3", { -1.36, 5.72, -25.99 }, { 1.0, 0.84, 0.05 }, rgb(40, 140, 80), nil, { tilt = 14 } },
			{ "MFD4", { -2.64, 5.72, -25.99 }, { 1.0, 0.84, 0.05 }, rgb(40, 140, 80), nil, { tilt = 14 } },
		},
	},
	TLN_ESSS = {
		asset = 113073405505158,
		tex = { Arms = { 110873058903629, 138627952219768, 97969469134044, 119467406348402 } },
		parts = {
			Missile1 = { kind = "missile", pivot = { -9.4, 8.1, -12.2 } }, Missile2 = { kind = "missile", pivot = { -9.4, 6.7, -12.2 } },
			Missile3 = { kind = "missile", pivot = { -13.4, 8.1, -12.2 } }, Missile4 = { kind = "missile", pivot = { -13.4, 6.7, -12.2 } },
			Missile5 = { kind = "missile", pivot = { 9.4, 8.1, -12.2 } }, Missile6 = { kind = "missile", pivot = { 9.4, 6.7, -12.2 } },
			Missile7 = { kind = "missile", pivot = { 13.4, 8.1, -12.2 } }, Missile8 = { kind = "missile", pivot = { 13.4, 6.7, -12.2 } },
		},
		anchors = {}, lights = {},
	},
	TLN_Grenade = {
		asset = 90939080553821,
		tex = { Arms = { 76702917072573, 84989166003260, 110715821873460, 123257707945577 } },
		parts = {}, anchors = {}, lights = {},
	},
	TLN_HMV = {
		asset = 81553118876969,
		tex = {
			Body = { 91426368304880, 92425536091199, 78285371400660, 134358947854048 },
			Cabin = { 120997071218621, 132574635593854, 136692215255895, 96011992701535 },
			Wheel = { 112661377101703, 114149947714704, 71776835156971, 90140457876351 },
		},
		parts = {
			WheelFL = { kind = "wheel", pivot = { -3.52, 1.86, -6.6 }, axis = { -1, 0, 0 }, radius = 1.86, front = true },
			WheelFR = { kind = "wheel", pivot = { 3.52, 1.86, -6.6 }, axis = { -1, 0, 0 }, radius = 1.86, front = true },
			WheelRL = { kind = "wheel", pivot = { -3.52, 1.86, 6.6 }, axis = { -1, 0, 0 }, radius = 1.86 },
			WheelRR = { kind = "wheel", pivot = { 3.52, 1.86, 6.6 }, axis = { -1, 0, 0 }, radius = 1.86 },
			DoorFL = { kind = "hinge", pivot = { -4.26, 4.8, -2.76 }, axis = { 0, 1, 0 }, angle = 70 },
			DoorFR = { kind = "hinge", pivot = { 4.26, 4.8, -2.76 }, axis = { 0, 1, 0 }, angle = -70 },
			DoorRL = { kind = "hinge", pivot = { -4.26, 4.8, 1.08 }, axis = { 0, 1, 0 }, angle = 70 },
			DoorRR = { kind = "hinge", pivot = { 4.26, 4.8, 1.08 }, axis = { 0, 1, 0 }, angle = -70 },
		},
		anchors = {},
		lights = {
			{ "HeadL", { -2.48, 3.72, -9.58 }, { 0.72, 0.72, 0.08 }, rgb(255, 244, 214), nil, { shape = "disc" } },
			{ "HeadR", { 2.48, 3.72, -9.58 }, { 0.72, 0.72, 0.08 }, rgb(255, 244, 214), nil, { shape = "disc" } },
			{ "TailL", { -3.84, 3.92, 9.76 }, { 0.48, 0.4, 0.08 }, rgb(255, 20, 10), nil, {} },
			{ "TailR", { 3.84, 3.92, 9.76 }, { 0.48, 0.4, 0.08 }, rgb(255, 20, 10), nil, {} },
		},
	},
}

local function holder()
	local hg = ReplicatedStorage:WaitForChild("HorrorGame")
	local f = hg:FindFirstChild("Vehicles")
	if not f then
		f = Instance.new("Folder")
		f.Name = "Vehicles"
		f.Parent = hg
	end
	return f
end

local function newPart(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do p[k] = v end
	return p
end

function VK.build(name)
	local spec = VK.SPECS[name]
	assert(spec, "no vehicle " .. tostring(name))
	local loaded = InsertService:LoadAsset(spec.asset)
	local meshes, marks = {}, {}
	for _, d in ipairs(loaded:GetDescendants()) do
		if d:IsA("MeshPart") then
			local base = d.Name:gsub("%.%d+$", "")
			local mk = base:match("_(Mark%a+)$")
			if mk then marks[mk] = d else table.insert(meshes, d) end
		end
	end
	assert(marks.MarkO and marks.MarkUp and marks.MarkFwd, name .. ": markers missing")
	local o = marks.MarkO.Position
	local up = marks.MarkUp.Position - o
	local fwd = marks.MarkFwd.Position - o
	local scale = up.Magnitude / 10
	local vy = up.Unit
	local vz = -fwd.Unit
	local vx = vy:Cross(vz)
	local frame = CFrame.fromMatrix(o, vx, vy, vz)
	local model = Instance.new("Model")
	model.Name = name
	local root = newPart({ Name = "Root", Size = Vector3.new(1, 1, 1), Transparency = 1, CFrame = CFrame.new() })
	root.Parent = model
	model.PrimaryPart = root
	local partModels = {}
	local function partModel(pn)
		if partModels[pn] then return partModels[pn] end
		local m = Instance.new("Model")
		m.Name = pn
		m.Parent = model
		local pd = spec.parts[pn]
		if pd then
			local pv = newPart({ Name = "Pivot", Size = Vector3.new(0.4, 0.4, 0.4), Transparency = 1, CFrame = CFrame.new(v3(pd.pivot)) })
			pv.Parent = m
			m.PrimaryPart = pv
			m:SetAttribute("Kind", pd.kind)
			if pd.axis then m:SetAttribute("Axis", v3(pd.axis)) end
			if pd.travel then m:SetAttribute("Travel", v3(pd.travel)) end
			if pd.angle then m:SetAttribute("Angle", pd.angle) end
			if pd.radius then m:SetAttribute("Radius", pd.radius) end
			if pd.front then m:SetAttribute("Front", true) end
		end
		partModels[pn] = m
		return m
	end
	for _, mp in ipairs(meshes) do
		local base = mp.Name:gsub("%.%d+$", "")
		local rest = base:sub(#name + 2)
		local pn, setn = rest:match("^(%w+)_(%a+)%d*$")
		if not pn then pn, setn = "Body", rest end
		if setn == "Neon" then
			mp:Destroy()
		else
			local rel = frame:ToObjectSpace(mp.CFrame)
			if math.abs(scale - 1) > 1e-3 then
				mp.Size = mp.Size / scale
				rel = CFrame.new(rel.Position / scale) * rel.Rotation
			end
			mp.CFrame = rel
			mp.Name = setn
			mp.Anchored = true
			mp.CanCollide = false
			mp.CanTouch = false
			mp.CanQuery = false
			mp.Massless = true
			mp.CastShadow = setn ~= "Glass"
			if setn == "Glass" then
				mp.Material = M.Glass
				mp.Color = rgb(52, 66, 74)
				mp.Transparency = 0.45
				mp.Reflectance = 0.15
			else
				local t = spec.tex[setn]
				mp.Material = M.SmoothPlastic
				mp.Color = rgb(255, 255, 255)
				if t then
					local sa = Instance.new("SurfaceAppearance")
					sa.ColorMap = "rbxassetid://" .. t[1]
					sa.NormalMap = "rbxassetid://" .. t[2]
					sa.RoughnessMap = "rbxassetid://" .. t[3]
					sa.MetalnessMap = "rbxassetid://" .. t[4]
					sa.Parent = mp
				end
			end
			mp.Parent = partModel(pn)
		end
	end
	for _, m in pairs(marks) do m:Destroy() end
	loaded:Destroy()
	local lights = Instance.new("Folder")
	lights.Name = "Lights"
	lights.Parent = model
	for _, L in ipairs(spec.lights or {}) do
		local nm, pos, size, col, kind, ex = L[1], L[2], L[3], L[4], L[5], L[6] or {}
		local cf = CFrame.new(v3(pos))
		if ex.tilt then cf = cf * CFrame.Angles(math.rad(ex.tilt), 0, 0) end
		local p = newPart({ Name = nm, Size = v3(size), CFrame = cf, Material = M.Neon, Color = col })
		if ex.shape == "disc" then
			p.Shape = Enum.PartType.Cylinder
			p.Size = Vector3.new(size[3], size[1], size[2])
			p.CFrame = cf * CFrame.Angles(0, math.rad(90), 0)
		end
		if kind == "spot" then
			local s = Instance.new("SpotLight")
			s.Name = "Light"
			s.Color = col
			s.Range = ex.range or 60
			s.Angle = ex.angle or 60
			s.Brightness = ex.brightness or 4
			s.Shadows = true
			s.Face = Enum.NormalId[ex.face or "Front"]
			s.Parent = p
		elseif kind == "point" then
			local s = Instance.new("PointLight")
			s.Name = "Light"
			s.Color = col
			s.Range = ex.range or 8
			s.Brightness = ex.brightness or 1
			s.Shadows = false
			s.Parent = p
		end
		if ex.blink then p:SetAttribute("Blink", true) end
		p.Parent = lights
	end
	local anchors = Instance.new("Folder")
	anchors.Name = "Anchors"
	anchors.Parent = model
	for an, a in pairs(spec.anchors or {}) do
		local at = Instance.new("Attachment")
		at.Name = an
		local pos = Vector3.new(a[1], a[2], a[3])
		at.CFrame = CFrame.lookAt(pos, pos + Vector3.new(a[4], a[5], a[6]))
		at.Parent = root
		local ref = Instance.new("ObjectValue")
		ref.Name = an
		ref.Value = at
		ref.Parent = anchors
	end
	VK.fixLeftWheels(model)
	model:SetAttribute("Vehicle", name)
	model:SetAttribute("BuiltFrom", spec.asset)
	local f = holder()
	local old = f:FindFirstChild(name)
	if old then old:Destroy() end
	model.Parent = f
	local n = 0
	for _, d in ipairs(model:GetDescendants()) do if d:IsA("MeshPart") then n += 1 end end
	return ("%s: %d meshes, scale %.3f"):format(name, n, scale)
end

-- the exported left wheels render inside-out once textured: use the right mesh turned round
function VK.fixLeftWheels(model)
	for left, right in pairs({ WheelFL = "WheelFR", WheelRL = "WheelRR" }) do
		local L, R = model:FindFirstChild(left), model:FindFirstChild(right)
		local lm = L and L:FindFirstChild("Wheel")
		local rm = R and R:FindFirstChild("Wheel")
		if lm and rm and not L:GetAttribute("MirroredFrom") then
			local c = rm:Clone()
			c.Transparency = 0
			c.CFrame = CFrame.new(lm.Position) * CFrame.Angles(0, math.pi, 0) * rm.CFrame.Rotation
			lm:Destroy()
			c.Parent = L
			L:SetAttribute("MirroredFrom", right)
		end
	end
end

function VK.buildAll()
	local out = {}
	for name in pairs(VK.SPECS) do
		local ok, r = pcall(VK.build, name)
		table.insert(out, ok and r or (name .. " FAILED: " .. tostring(r)))
	end
	return table.concat(out, "\n")
end

return VK
