-- VehicleKit (edit-time tool, Nov 20 2026)
--
-- Builds the JGSDF vehicle templates from the Blender exports (Tools\vehicles\veh_kit.py)
-- into ReplicatedStorage.HorrorGame.Vehicles:
--   TLN_Kestrel  Kestrel 2, the UH-60-style rescue helicopter (extraction, cinematic only)
--   TLN_HMV      the Humvee-style high-mobility vehicle (driveable + extraction convoy)
-- Each FBX object is "<V>_<Part>_<Set><n>": Part = moving piece (Body, RotorMain, DoorL,
-- WheelFL ...), Set = baked texture atlas (one SurfaceAppearance per set). Glass is Roblox
-- glass; the merged Neon mesh is replaced by real light parts here (one per colour).
-- Three marker cubes (MarkO / MarkUp / MarkFwd) give the exact origin, scale and facing.
--
-- Template layout:
--   Model <V> (PrimaryPart Root, the ground point under the vehicle, front = -Z)
--     Root, Body (Model), <moving part> (Model, PrimaryPart "Pivot" + Kind / Axis / Travel /
--     Angle / Radius attributes), Lights (Folder), Anchors (Folder of Attachments on Root)
--   TLN_HMV also gets the drive rig: Chassis (physics root), Colliders, seats (VehicleSeat
--   "DriveSeat" + Seats) - VehicleService turns a clone into a working vehicle.
--
--   require(game.ServerStorage.VehicleKit).buildAll()

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local VK = {}
local M = Enum.Material
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
local function v3(t) return Vector3.new(t[1], t[2], t[3]) end

-- texture order: colour, normal, roughness, metalness (IMAGE ids: the uploads were Decals,
-- resolved with InsertService:LoadAsset(decal).Decal.Texture; decal ids in Tools\vehicles\vehicle_asset_ids.json)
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
			-- door-gun muzzles (left / right), used for the gun-run tracers
			MuzzleL = { -7.84, 7.04, -17.68, -1, 0, 0 }, MuzzleR = { 7.84, 7.04, -17.68, 1, 0, 0 },
		},
		-- light parts: { name, position, size, colour, light kind, extra }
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
		collide = false,
	},
	-- Raijin 1-1 weapons package (Tools\vehicles\gunship_kit.py esss, Nov 23 2026): ESSS stub wings,
	-- launchers and eight Hellfire-style missiles in the Kestrel's own frame (bolts on with no offset).
	-- Missile order = GunshipPath.RAILS. Decals 120193188547012 / 79005871793679 / 124336901525281 / 121300741244269.
	TLN_ESSS = {
		asset = 113073405505158,
		tex = { Arms = { 110873058903629, 138627952219768, 97969469134044, 119467406348402 } },
		parts = {
			Missile1 = { kind = "missile", pivot = { -9.4, 8.1, -12.2 } }, Missile2 = { kind = "missile", pivot = { -9.4, 6.7, -12.2 } },
			Missile3 = { kind = "missile", pivot = { -13.4, 8.1, -12.2 } }, Missile4 = { kind = "missile", pivot = { -13.4, 6.7, -12.2 } },
			Missile5 = { kind = "missile", pivot = { 9.4, 8.1, -12.2 } }, Missile6 = { kind = "missile", pivot = { 9.4, 6.7, -12.2 } },
			Missile7 = { kind = "missile", pivot = { 13.4, 8.1, -12.2 } }, Missile8 = { kind = "missile", pivot = { 13.4, 6.7, -12.2 } },
		},
		anchors = {}, lights = {}, collide = false,
	},
	-- HMV roof turret (Tools\vehicles\turret_kit.py m2, Dec 11 2026): 12.7 mm HMG on a ring carriage
	-- with a gun shield, in the HMV's own frame. TurretGun pitches inside TurretYaw (ParentPart).
	-- Decals 77826387735875 / 135820989072933 / 134768053439737 / 109490889705336.
	TLN_Turret = {
		asset = 92347646243549,
		tex = { Turret = { 100809807335471, 93625610196089, 72923641054809, 103288861208720 } },
		parts = {
			TurretYaw = { kind = "yaw", pivot = { 0, 7.84, 2.0 }, axis = { 0, 1, 0 } },
			TurretGun = { kind = "pitch", pivot = { 0, 8.88, -0.64 }, axis = { -1, 0, 0 } },
		},
		anchors = {}, lights = {}, collide = false,
		-- attachments that ride on a moving part: { part, x, y, z }
		partAnchors = {
			Muzzle = { "TurretGun", 0, 9.08, -5.36 }, GripL = { "TurretGun", -0.3, 8.96, 1.08 }, GripR = { "TurretGun", 0.3, 8.96, 1.08 },
			Eye = { "TurretYaw", 0, 10.48, 2.48 },
		},
	},
	-- Kestrel gunship hull (Tools\vehicles\turret_kit.py kestrelg, Dec 11 2026): the Kestrel without the
	-- static M240s, plus two M134-style miniguns (DoorGunL / DoorGunR, modelled pointing forward; the game
	-- swings them outboard) with spinning barrel packs (SpinL / SpinR inside them). asset / tex filled in
	-- after the upload. Used by VK.buildRaijin (the flyable gunship).
	TLN_KestrelG = {
		asset = 102226632923365,
		-- decals: Hull 128714663231408/95440203078570/92521939578596/71686574501717, Gear 77697887128846/121249686720900/
		-- 82033319711073/71232539467446, Cabin 95136983327015/111737047528586/118743754031446/83254749499040, Rotor
		-- 110261327474294/123349343007219/105155433830380/127485253537215, Gun 89670881676871/97499163652227/123064756686486/105229921793561
		tex = {
			Cabin = { 95987925368297, 138811379961571, 139284628142926, 99309989153918 },
			Gear = { 110932892094146, 99980863688831, 114551144386794, 76788503427861 },
			Gun = { 80193858218730, 125880309288652, 108393484862352, 113864774590090 },
			Hull = { 86009231231731, 130445962245341, 101420861596904, 112346620677441 },
			Rotor = { 83751535663569, 137003138004020, 103014634617351, 116503372360008 },
		},
		parts = {
			RotorMain = { kind = "spin", pivot = { 0, 14.48, -7.0 }, axis = { 0, 1, 0 }, radius = 32.72 },
			RotorTail = { kind = "spin", pivot = { 1.6, 14.64, 31.92 }, axis = { 0.93969, 0.34202, 0 }, radius = 6.72 },
			DoorL = { kind = "slide", pivot = { -4.84, 6.0, -12.72 }, travel = { 0, 0, 7.8 } },
			DoorR = { kind = "slide", pivot = { 4.84, 6.0, -12.72 }, travel = { 0, 0, 7.8 } },
			DoorGunL = { kind = "mount", pivot = { -4.0, 6.64, -17.68 }, axis = { 0, 1, 0 } },
			DoorGunR = { kind = "mount", pivot = { 4.0, 6.64, -17.68 }, axis = { 0, 1, 0 } },
			SpinL = { kind = "spin", pivot = { -4.0, 7.12, -17.68 }, axis = { 0, 0, -1 }, parent = "DoorGunL" },
			SpinR = { kind = "spin", pivot = { 4.0, 7.12, -17.68 }, axis = { 0, 0, -1 }, parent = "DoorGunR" },
		},
		anchors = {
			Seat1 = { 3.36, 4.8, 2.2, 0, 0, -1 }, Seat2 = { 1.16, 4.8, 2.2, 0, 0, -1 }, Seat3 = { -1.16, 4.8, 2.2, 0, 0, -1 },
			Seat4 = { -3.36, 4.8, 2.2, 0, 0, -1 }, Gunner1 = { -2.2, 4.8, -17.4, -1, 0, 0 }, Gunner2 = { 2.2, 4.8, -17.4, 1, 0, 0 },
			Pilot = { 2.0, 4.8, -21.4, 0, 0, -1 }, CoPilot = { -2.0, 4.8, -21.4, 0, 0, -1 },
			BoardL = { -7.6, 0, -12.8, 1, 0, 0 }, BoardR = { 7.6, 0, -12.8, -1, 0, 0 },
		},
		partAnchors = {
			Muzzle = { "DoorGunL", -4.0, 7.12, -21.2 }, GripL = { "DoorGunL", -4.272, 7.12, -17.2 }, GripR = { "DoorGunL", -3.728, 7.12, -17.2 },
			["Muzzle#R"] = { "DoorGunR", 4.0, 7.12, -21.2 }, ["GripL#R"] = { "DoorGunR", 3.728, 7.12, -17.2 }, ["GripR#R"] = { "DoorGunR", 4.272, 7.12, -17.2 },
		},
		lightsFrom = "TLN_Kestrel",
		collide = false,
	},
	-- JGSDF hand grenade (gunship_kit.py grenade). Decals 135230505584749 / 128575342130940 / 93171666716836 / 91425337551759.
	TLN_Grenade = {
		asset = 90939080553821,
		tex = { Arms = { 76702917072573, 84989166003260, 110715821873460, 123257707945577 } },
		parts = {}, anchors = {}, lights = {}, collide = false,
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
		-- seat anchors: x, y (seat top), z, look; door = the door that swings when someone gets in
		anchors = {
			Driver = { 1.92, 3.92, -0.4, 0, 0, -1 }, Passenger = { -1.92, 3.92, -0.4, 0, 0, -1 },
			RearR = { 1.92, 3.92, 2.8, 0, 0, -1 }, RearL = { -1.92, 3.92, 2.8, 0, 0, -1 },
			Gunner = { 0, 6.1, 2.0, 0, 0, -1 },
			BenchL1 = { -2.96, 4.0, 6.0, 1, 0, 0 }, BenchL2 = { -2.96, 4.0, 8.48, 1, 0, 0 },
			BenchR1 = { 2.96, 4.0, 6.0, -1, 0, 0 }, BenchR2 = { 2.96, 4.0, 8.48, -1, 0, 0 },
			ExitL = { -7.0, 0, 0.8, 0, 0, -1 }, ExitR = { 7.0, 0, 0.8, 0, 0, -1 }, ExitRear = { 0, 0, 12.8, 0, 0, 1 },
		},
		seats = {
			{ "Driver", "drive", "DoorFR" }, { "Passenger", "ride", "DoorFL" }, { "RearR", "ride", "DoorRR" }, { "RearL", "ride", "DoorRL" },
			{ "Gunner", "gunner", "DoorRL" }, { "BenchL1", "ride" }, { "BenchL2", "ride" }, { "BenchR1", "ride" }, { "BenchR2", "ride" },
		},
		lights = {
			{ "HeadL", { -2.48, 3.72, -9.58 }, { 0.72, 0.72, 0.08 }, rgb(255, 244, 214), "spot", { face = "Front", range = 70, angle = 60, brightness = 4, shape = "disc" } },
			{ "HeadR", { 2.48, 3.72, -9.58 }, { 0.72, 0.72, 0.08 }, rgb(255, 244, 214), "spot", { face = "Front", range = 70, angle = 60, brightness = 4, shape = "disc" } },
			{ "TurnL", { -3.72, 4.48, -9.47 }, { 0.4, 0.24, 0.1 }, rgb(255, 140, 20), nil, {} },
			{ "TurnR", { 3.72, 4.48, -9.47 }, { 0.4, 0.24, 0.1 }, rgb(255, 140, 20), nil, {} },
			{ "TailL", { -3.84, 3.92, 9.76 }, { 0.48, 0.4, 0.08 }, rgb(255, 20, 10), "point", { range = 8, brightness = 1.5, face = "Back" } },
			{ "TailR", { 3.84, 3.92, 9.76 }, { 0.48, 0.4, 0.08 }, rgb(255, 20, 10), "point", { range = 8, brightness = 1.5, face = "Back" } },
			{ "Gauges", { 2.4, 4.8, -1.87 }, { 1.4, 0.3, 0.03 }, rgb(60, 200, 120), nil, {} },
		},
		collide = true,
		cam = { dist = 25, height = 7.5, pitch = -14 }, -- vehicle camera (RECameraController, Dec 11)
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
			if pd.parent then m:SetAttribute("ParentPart", pd.parent) end
		end
		partModels[pn] = m
		return m
	end
	local counts = {}
	for _, mp in ipairs(meshes) do
		local base = mp.Name:gsub("%.%d+$", "")
		local rest = base:sub(#name + 2) -- "<Part>_<Set><n>"
		local pn, setn = rest:match("^(%w+)_(%a+)%d*$")
		if not pn then pn, setn = "Body", rest end
		if setn == "Neon" then
			mp:Destroy() -- replaced by the light parts below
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
			counts[pn] = (counts[pn] or 0) + 1
			mp.Parent = partModel(pn)
		end
	end
	for _, m in pairs(marks) do m:Destroy() end
	loaded:Destroy()

	-- lights
	local lights = Instance.new("Folder")
	lights.Name = "Lights"
	lights.Parent = model
	for _, L in ipairs(spec.lights or (spec.lightsFrom and VK.SPECS[spec.lightsFrom].lights) or {}) do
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
			if ex.shape == "disc" then s.Face = Enum.NormalId.Left end -- cylinder axis is X; turned to face -Z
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

	-- anchors
	local anchors = Instance.new("Folder")
	anchors.Name = "Anchors"
	anchors.Parent = model
	for an, a in pairs(spec.anchors or {}) do
		local at = Instance.new("Attachment")
		at.Name = an
		local pos = Vector3.new(a[1], a[2], a[3])
		local look = Vector3.new(a[4], a[5], a[6])
		at.CFrame = CFrame.lookAt(pos, pos + look)
		at.Parent = root
		local ref = Instance.new("ObjectValue")
		ref.Name = an
		ref.Value = at
		ref.Parent = anchors
	end

	VK.fixLeftWheels(model)
	if spec.collide then VK.rigHMV(model, spec) end
	if spec.cam then
		model:SetAttribute("CamDist", spec.cam.dist)
		model:SetAttribute("CamHeight", spec.cam.height)
		model:SetAttribute("CamPitch", spec.cam.pitch)
	end
	model:SetAttribute("Vehicle", name)
	model:SetAttribute("BuiltFrom", spec.asset)

	local f = holder()
	local old = f:FindFirstChild(name)
	if old then old:Destroy() end
	model.Parent = f
	local n = 0
	for _, d in ipairs(model:GetDescendants()) do if d:IsA("MeshPart") then n += 1 end end
	return ("%s: %d meshes, scale %.3f, parts %s"):format(name, n, scale, (function()
		local t = {}
		for k, v in pairs(counts) do table.insert(t, k .. "=" .. v) end
		return table.concat(t, " ")
	end)())
end

-- The exported left-side wheel meshes (FL/RL) render inside-out once their SurfaceAppearance
-- loads, so they vanish from outside. A wheel is symmetric about its axle, so the left wheels
-- use the right-side mesh turned 180 degrees about the vertical axis (outboard face out).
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

-- Drive rig for the HMV: an invisible Chassis (the physics root), box colliders, seats.
-- Visual parts are massless and welded at runtime (VehicleService); in the template
-- everything is anchored so it can sit in ReplicatedStorage and be used for cinematics.
function VK.rigHMV(model, spec)
	local root = model.PrimaryPart
	local chassis = newPart({ Name = "Chassis", Size = Vector3.new(8.4, 1.2, 18.6), CFrame = CFrame.new(0, 3.0, 0.1),
		Transparency = 1, CanCollide = false })
	chassis.CustomPhysicalProperties = PhysicalProperties.new(1.4, 0.3, 0.1, 1, 1)
	chassis.Parent = model
	local cols = Instance.new("Folder")
	cols.Name = "Colliders"
	cols.Parent = model
	local function col(nm, size, pos)
		local p = newPart({ Name = nm, Size = size, CFrame = CFrame.new(pos), Transparency = 1, CanCollide = true, CanTouch = true })
		p.CustomPhysicalProperties = PhysicalProperties.new(0.35, 0.25, 0.05, 1, 1)
		p.Parent = cols
		return p
	end
	col("Hull", Vector3.new(8.64, 2.9, 19.6), Vector3.new(0, 3.75, 0.1))
	col("Cab", Vector3.new(8.5, 2.3, 12.4), Vector3.new(0, 6.35, 3.4))
	-- seats (Disabled: you get in through the prompts, never by bumping into a seat)
	local seats = Instance.new("Folder")
	seats.Name = "Seats"
	seats.Parent = model
	for _, s in ipairs(spec.seats) do
		local an = spec.anchors[s[1]]
		local pos = Vector3.new(an[1], an[2] - 0.2, an[3])
		local look = Vector3.new(an[4], an[5], an[6])
		local seat = Instance.new(s[2] == "drive" and "VehicleSeat" or "Seat")
		seat.Name = s[2] == "drive" and "DriveSeat" or s[1]
		seat.Size = Vector3.new(2, 0.4, 2)
		seat.CFrame = CFrame.lookAt(pos, pos + look)
		seat.Transparency = 1
		seat.Anchored = true
		seat.CanCollide = false
		seat.CanTouch = false
		seat.CanQuery = false
		seat.Massless = true
		seat.Disabled = true
		seat:SetAttribute("Role", s[2])
		seat:SetAttribute("Anchor", s[1])
		if s[3] then seat:SetAttribute("Door", s[3]) end
		if seat:IsA("VehicleSeat") then
			seat.MaxSpeed = 0
			seat.Torque = 0
			seat.HeadsUpDisplay = false
		end
		seat.Parent = seats
	end
end

-- Put the turret on a vehicle template (Dec 11 2026). The TLN_Turret template's parts are copied in
-- (same frame, no offset); TurretGun hangs on TurretYaw (attribute ParentPart, VehicleService
-- joins it with a Motor6D to the yaw pivot). Muzzle / grip attachments ride on the gun pivot, the
-- camera eye on the yaw pivot. A Mounts folder tells MountedGunService what drives it.
--   seat: the seat that mans it (raised so the gunner stands in the hatch, welded to the turret
--   so they turn with it). gun: MountedGunData entry.
function VK.mountTurret(vehicleName, turretName, mountName, seatName, gun, seatTop)
	turretName = turretName or "TLN_Turret"
	mountName, seatName, gun = mountName or "Roof", seatName or "Gunner", gun or "M2"
	local f = holder()
	local v = f:FindFirstChild(vehicleName)
	local t = f:FindFirstChild(turretName)
	assert(v and t, "build " .. vehicleName .. " and " .. turretName .. " first")
	local spec = VK.SPECS[turretName]
	for pn in pairs(spec.parts) do
		local old = v:FindFirstChild(pn)
		if old then old:Destroy() end
	end
	local copies = {}
	for pn in pairs(spec.parts) do
		local c = t:FindFirstChild(pn):Clone()
		c.Parent = v
		copies[pn] = c
	end
	if copies.TurretGun then copies.TurretGun:SetAttribute("ParentPart", "TurretYaw") end
	for an, a in pairs(spec.partAnchors or {}) do
		local pm = copies[a[1]]
		local at = Instance.new("Attachment")
		at.Name = an
		at.Parent = pm.PrimaryPart -- parent first: WorldCFrame on a loose attachment is just its CFrame
		at.WorldCFrame = CFrame.new(a[2], a[3], a[4])
	end
	local mounts = v:FindFirstChild("Mounts") or Instance.new("Folder")
	mounts.Name = "Mounts"
	mounts.Parent = v
	local old = mounts:FindFirstChild(mountName)
	if old then old:Destroy() end
	local cfg = Instance.new("Configuration")
	cfg.Name = mountName
	cfg:SetAttribute("Seat", seatName)
	cfg:SetAttribute("Gun", gun)
	cfg:SetAttribute("Yaw", "TurretYaw")
	cfg:SetAttribute("Pitch", "TurretGun")
	cfg.Parent = mounts
	local seat = v.Seats:FindFirstChild(seatName)
	if seat then
		local p = seat.Position
		if seatTop then seat.CFrame = CFrame.new(p.X, seatTop - 0.2, p.Z) * seat.CFrame.Rotation end
		seat:SetAttribute("WeldTo", "TurretYaw")
		seat:SetAttribute("Mount", mountName)
		seat:SetAttribute("CamDist", 11)
		seat:SetAttribute("CamHeight", 4.0)
		seat:SetAttribute("CamSide", 2.6) -- over the right shoulder, so the gun stays in view
	end
	v:SetAttribute("Turret", turretName)
	return ("%s: %s mounted on %s (seat %s, gun %s)"):format(vehicleName, turretName, mountName, seatName, gun)
end

-- The flyable gunship (Dec 11 2026): TLN_KestrelG + TLN_ESSS (missile wings) + the flight rig.
--   Chassis (physics root) with FlightAtt / FlightVel (LinearVelocity) / FlightRot (AlignOrientation):
--   the pilot's client drives them (GunshipFlightClient), the server uses them for the autopilot.
--   Colliders: cabin, rear fuselage, tail boom, wings, rotor disc (bumps buildings), three wheel feet.
--   Seats: Pilot (drive), CoPilot + Seat1-4 (ride), Gunner1 / Gunner2 (door guns, mounts DoorL / DoorR).
--   Cabin doors are slid open (passengers shoot out of them).
function VK.buildRaijin()
	local f = holder()
	local k = f:FindFirstChild("TLN_KestrelG")
	local e = f:FindFirstChild("TLN_ESSS")
	assert(k and e, "build TLN_KestrelG and TLN_ESSS first")
	local spec = VK.SPECS.TLN_KestrelG
	local model = k:Clone()
	model.Name = "TLN_Raijin"
	local root = model.PrimaryPart
	-- the weapons package: its Body becomes Wings, missiles keep their names
	for _, c in ipairs(e:GetChildren()) do
		if c:IsA("Model") then
			local cc = c:Clone()
			if cc.Name == "Body" then cc.Name = "Wings" end
			cc.Parent = model
		end
	end
	-- door-gun attachments ride on the gun pivots ("#R" = the right gun's copy of the name)
	for an, a in pairs(spec.partAnchors) do
		local pm = model:FindFirstChild(a[1])
		if pm and pm.PrimaryPart then
			local at = Instance.new("Attachment")
			at.Name = an:gsub("#R$", "")
			at.Parent = pm.PrimaryPart
			at.WorldCFrame = CFrame.new(a[2], a[3], a[4])
		end
	end
	-- cabin doors open
	for _, dn in ipairs({ "DoorL", "DoorR" }) do
		local d = model:FindFirstChild(dn)
		local tr = d and d:GetAttribute("Travel")
		if tr then d:PivotTo(d:GetPivot() + tr) d:SetAttribute("Open", true) end
	end
	-- physics root and flight constraints
	local chassis = newPart({ Name = "Chassis", Size = Vector3.new(8, 2, 24), CFrame = CFrame.new(0, 4.2, -9), Transparency = 1 })
	chassis.CustomPhysicalProperties = PhysicalProperties.new(1.2, 0.3, 0.1, 1, 1)
	chassis.Parent = model
	local att = Instance.new("Attachment")
	att.Name = "FlightAtt"
	att.Parent = chassis
	local lv = Instance.new("LinearVelocity")
	lv.Name = "FlightVel"
	lv.Attachment0 = att
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.MaxForce = 0
	lv.Enabled = false
	lv.Parent = chassis
	local ao = Instance.new("AlignOrientation")
	ao.Name = "FlightRot"
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.Attachment0 = att
	ao.Responsiveness = 10
	ao.MaxTorque = 0
	ao.MaxAngularVelocity = 2.5
	ao.Enabled = false
	ao.Parent = chassis
	local cols = Instance.new("Folder")
	cols.Name = "Colliders"
	cols.Parent = model
	local function col(nm, size, pos, shape)
		local p = newPart({ Name = nm, Size = size, CFrame = CFrame.new(pos), Transparency = 1, CanCollide = true, CanTouch = true })
		if shape then p.Shape = shape end
		p.CustomPhysicalProperties = PhysicalProperties.new(0.3, 0.4, 0.1, 1, 1)
		p.Parent = cols
		return p
	end
	col("Cabin", Vector3.new(9.2, 6.4, 22), Vector3.new(0, 5.6, -14))
	col("Rear", Vector3.new(6.6, 5.6, 10), Vector3.new(0, 6.6, 2))
	col("Boom", Vector3.new(2.4, 2.4, 25), Vector3.new(0, 9.4, 19.5))
	col("Wings", Vector3.new(29, 1.4, 4.6), Vector3.new(0, 7.6, -12.2))
	local disc = col("RotorDisc", Vector3.new(0.5, 62, 62), Vector3.new(0, 14.6, -7.0), Enum.PartType.Cylinder)
	disc.CFrame = CFrame.new(0, 14.6, -7.0) * CFrame.Angles(0, 0, math.rad(90))
	for _, p in ipairs({ { -5.2, -17.5 }, { 5.2, -17.5 }, { 0, 28.5 } }) do
		local ft = col("Foot", Vector3.new(2, 2, 2), Vector3.new(p[1], 1.0, p[2]), Enum.PartType.Ball)
		ft.CustomPhysicalProperties = PhysicalProperties.new(0.5, 0.9, 0.05, 100, 1)
	end
	-- seats
	local seats = Instance.new("Folder")
	seats.Name = "Seats"
	seats.Parent = model
	local SEATS = {
		{ "Pilot", "drive" }, { "CoPilot", "ride" }, { "Gunner1", "gunner", "DoorL" }, { "Gunner2", "gunner", "DoorR" },
		{ "Seat1", "ride" }, { "Seat2", "ride" }, { "Seat3", "ride" }, { "Seat4", "ride" },
	}
	for _, s in ipairs(SEATS) do
		local an = spec.anchors[s[1]]
		local pos = Vector3.new(an[1], an[2] - 0.2, an[3])
		local look = Vector3.new(an[4], an[5], an[6])
		local seat = Instance.new("Seat")
		seat.Name = s[1]
		seat.Size = Vector3.new(2, 0.4, 2)
		seat.CFrame = CFrame.lookAt(pos, pos + look)
		seat.Transparency = 1
		seat.Anchored = true
		seat.CanCollide = false
		seat.CanTouch = false
		seat.CanQuery = false
		seat.Massless = true
		seat.Disabled = true
		seat:SetAttribute("Role", s[2])
		seat:SetAttribute("Anchor", s[1])
		if s[3] then
			seat:SetAttribute("Mount", s[3])
			seat:SetAttribute("CamDist", 10)
			seat:SetAttribute("CamHeight", 3.6)
			seat:SetAttribute("CamSide", s[3] == "DoorL" and -2.2 or 2.2)
		end
		seat.Parent = seats
	end
	-- door-gun mounts
	local mounts = Instance.new("Folder")
	mounts.Name = "Mounts"
	mounts.Parent = model
	for _, m in ipairs({ { "DoorL", "Gunner1", "DoorGunL", "SpinL", 90 }, { "DoorR", "Gunner2", "DoorGunR", "SpinR", -90 } }) do
		local cfg = Instance.new("Configuration")
		cfg.Name = m[1]
		cfg:SetAttribute("Seat", m[2])
		cfg:SetAttribute("Gun", "M134")
		cfg:SetAttribute("Yaw", m[3])
		cfg:SetAttribute("Pitch", m[3])
		cfg:SetAttribute("Spin", m[4])
		cfg:SetAttribute("YawCentre", m[5])
		cfg.Parent = mounts
	end
	model:SetAttribute("Vehicle", "TLN_Raijin")
	model:SetAttribute("Kind", "heli")
	model:SetAttribute("CamDist", 58)
	model:SetAttribute("CamHeight", 12)
	model:SetAttribute("CamPitch", -10)
	local old = f:FindFirstChild("TLN_Raijin")
	if old then old:Destroy() end
	model.Parent = f
	return "TLN_Raijin built"
end

function VK.buildAll()
	local out = {}
	for name in pairs(VK.SPECS) do table.insert(out, VK.build(name)) end
	table.insert(out, VK.mountTurret("TLN_HMV", "TLN_Turret", "Roof", "Gunner", "M2", 7.4))
	return table.concat(out, "\n")
end

return VK
