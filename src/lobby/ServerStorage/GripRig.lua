-- GripRig (edit-time tool, not used at runtime)
--
-- Puts a static R6 rig (ServerStorage.GripRigTemplate) in the real weapon
-- hold poses and a gun in its right hand with a given grip, so gripPos /
-- gripRot can be tuned with screenshots instead of playtests.
-- POSES are the Motor6D.Transform values of the Pistol/Rifle idle and aim
-- animations (local:Weapon/...), recorded from a live character.
--
--   local GR = require(game.ServerStorage.GripRig)
--   GR.stage(origin, {
--     { model = "TLN_M4", pose = "RifleAim", pos = {x,y,z}, rot = {x,y,z} }, ...
--   })
-- Rigs face +X, 6 studs apart along +X; look at them from +Z.

local GripRig = {}

local C = CFrame.new
GripRig.POSES = {
	PistolIdle = {
		["Left Shoulder"] = C(0,0,0,0.7522207498550415,0.6109306216239929,-0.2468355894088745,-0.6589112877845764,0.6974422931671143,-0.28179824352264404,-0.000005610287189483643,0.37461721897125244,0.9271795749664307),
		["Right Shoulder"] = C(0,0,0,0.8068305253982544,-0.5818027853965759,0.10261596739292145,0.5907829403877258,0.7945793867111206,-0.14006806910037994,-0.000044539570808410645,0.17363496124744415,0.9848101139068604),
		["Neck"] = C(0,0,0,1,0,0,0,0.9959083199501038,-0.09036926925182343,0,0.09036926925182343,0.9959083199501038),
		["RootJoint"] = C(0,0,0.024270454421639442,1,0,0,0,0.9975618124008179,-0.06978825479745865,0,0.06978825479745865,0.9975618124008179),
	},
	PistolAim = {
		["Left Shoulder"] = C(0,0,0,0.017758527770638466,0.8976526856422424,-0.4403456151485443,-0.9918666481971741,0.0713333934545517,0.10541382431983948,0.1260363757610321,0.4348921477794647,0.8916184902191162),
		["Right Shoulder"] = C(0,0,0,-0.016966775059700012,-0.9779382944107056,0.20820367336273193,0.9996225833892822,-0.021090958267450333,-0.01760432869195938,0.02160714566707611,0.2078264057636261,0.9779269099235535),
		["Neck"] = C(0,0,0,0.996201753616333,0.06967465579509735,-0.05222557485103607,-0.07222451269626617,0.996201753616333,-0.04863833636045456,0.04863833636045456,0.05222557485103607,0.9974501132965088),
	},
	RifleIdle = {
		["Left Shoulder"] = C(0,0,0,0.5562002658843994,0.6890329122543335,-0.46462345123291016,-0.8310483694076538,0.4611389636993408,-0.3109816610813141,-0.000020697712898254395,0.55909264087677,0.8291053175926208),
		["Right Shoulder"] = C(0,0,0,0.7523245215415955,-0.6551812887191772,0.06888652592897415,0.6587927341461182,0.7482040524482727,-0.07863091677427292,-0.000023677945137023926,0.10453791171312332,0.994520902633667),
		["Neck"] = C(0,0,0,0.9902634024620056,-0.13920626044273376,0.000019898172467947006,0.13863679766654968,0.9861994385719299,-0.09050165116786957,0.012578750029206276,0.08962324261665344,0.9958963394165039),
		["RootJoint"] = C(0,0,0.024270454421639442,0.9848105907440186,0.1736319661140442,-0.000036290381103754044,-0.17321211099624634,0.9824146628379822,-0.0697060078382492,-0.012067552655935287,0.06865349411964417,0.9975675940513611),
	},
	RifleAim = {
		["Left Shoulder"] = C(0,0,0,-0.0517449826002121,0.7893083095550537,-0.6118125915527344,-0.995926022529602,0.004517152905464172,0.09005957841873169,0.07384848594665527,0.6139802932739258,0.7858589887619019),
		["Right Shoulder"] = C(0,0,0,0.15687952935695648,-0.9850643873214722,0.07097067683935165,0.9875282049179077,0.15742701292037964,0.0021528229117393494,-0.013293372467160225,0.06974781304597855,0.9974759817123413),
		["Neck"] = C(0,0,0,0.9686509966850281,-0.20778143405914307,-0.13616958260536194,0.19007569551467896,0.9728140234947205,-0.132303386926651,0.1599578559398651,0.10227330774068832,0.9818114042282104),
	},
}

local ORDER = { "RootJoint", "Neck", "Right Shoulder", "Left Shoulder", "Right Hip", "Left Hip" }

-- a posed, fully anchored rig at `cf` (HumanoidRootPart CFrame); returns rig, right arm CFrame
function GripRig.rig(cf, poseName)
	local pose = GripRig.POSES[poseName] or {}
	local rig = game.ServerStorage.GripRigTemplate:Clone()
	local hrp = rig.HumanoidRootPart
	local motors = {}
	for _, m in ipairs(rig:GetDescendants()) do
		if m:IsA("Motor6D") then motors[m.Name] = m end
	end
	local target = { [hrp] = cf }
	for _, name in ipairs(ORDER) do
		local m = motors[name]
		if m and target[m.Part0] then
			target[m.Part1] = target[m.Part0] * m.C0 * (pose[name] or CFrame.new()) * m.C1:Inverse()
		end
	end
	for _, m in pairs(motors) do m:Destroy() end
	for part, pcf in pairs(target) do
		part.Anchored = true
		part.CFrame = pcf
	end
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("BasePart") then d.Anchored = true end
	end
	return rig, target[rig["Right Arm"]]
end

-- the gun as WeaponController mounts it: Handle = arm * C0
function GripRig.gun(modelName, armCF, pos, rot)
	local src = game.ReplicatedStorage.HorrorGame.WeaponModel:FindFirstChild(modelName)
	assert(src, "no weapon model " .. tostring(modelName))
	local g = src:Clone()
	for _, d in ipairs(g:GetDescendants()) do
		if d:IsA("WeldConstraint") then d:Destroy() elseif d:IsA("BasePart") then d.Anchored = true end
	end
	local c0 = CFrame.new(pos[1], pos[2], pos[3]) * CFrame.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3]))
	g:PivotTo(armCF * c0)
	return g
end

function GripRig.stage(origin, entries)
	local f = workspace:FindFirstChild("_GripStage")
	if f then f:Destroy() end
	f = Instance.new("Folder")
	f.Name = "_GripStage"
	local n = #entries
	local floor = Instance.new("Part")
	floor.Anchored = true
	floor.Size = Vector3.new(n * 6 + 6, 1, 12)
	floor.CFrame = CFrame.new(origin + Vector3.new((n - 1) * 3, -0.5, 0))
	floor.Color = Color3.fromRGB(150, 150, 146)
	floor.Material = Enum.Material.SmoothPlastic
	floor.Parent = f
	local wall = floor:Clone()
	wall.Size = Vector3.new(n * 6 + 6, 12, 1)
	wall.CFrame = CFrame.new(origin + Vector3.new((n - 1) * 3, 6, -4))
	wall.Color = Color3.fromRGB(205, 205, 200)
	wall.Parent = f
	for i, e in ipairs(entries) do
		local base = origin + Vector3.new((i - 1) * 6, 3, 0)
		local cf = CFrame.lookAt(base, base + Vector3.new(1, 0, 0))
		local rig, arm = GripRig.rig(cf, e.pose)
		rig.Name = string.format("%02d_%s_%s", i, e.model, e.pose)
		local g = GripRig.gun(e.model, arm, e.pos, e.rot)
		g.Parent = rig
		rig.Parent = f
	end
	f.Parent = workspace
	return f
end

return GripRig
