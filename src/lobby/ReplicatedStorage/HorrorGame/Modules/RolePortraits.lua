--!nocheck
-- RolePortraits (ReplicatedStorage.HorrorGame.Modules) - Nov 27 2026
-- The Duty Roster's role pictures: YOUR avatar as it is (no costume), facing the viewer, posed for
-- the role and HOLDING its items - the game's own models wherever we have them:
--   Soldier        (base) the M4, aimed
--   Devil Cleanser (base) one ofuda held up (SK_Ofuda), a stone shard (SK_Iwanami), rocks rising
--   Civilian       (base) the combat knife, a green herb
--   Officer        the USP, pointing the squad on
--   Medic          the injector raised, a green herb
--   Command        a radio handset, pointing the Raijin gunship in overhead; the Humvee behind
--   Shrine Maiden  the gohei raised, kagura bells
--   Talisman User  a fan of ofuda (SK_Ofuda), an Iwanami rock (SK_Iwanami) called up, the rock wave
--   Exorcist       stone-bound fists (SK_Iwanami), prayer beads, the Ishigaki wall (SK_Ishigaki) behind
--   Martial Artist the tactical axe (FireAxe), guard up
--   Engineer       the hammer (build tool), the crowbar; the sandbag wall and two grenades at their feet
--   Doctor         the injector, the doctor's bag
-- API: RolePortraits.stage(viewport, roleId, character?) -> stop()
--   Builds a WorldModel "Stage" (and the camera) inside the ViewportFrame; stop() clears it.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local okIds, AnimIds = pcall(require, Modules:WaitForChild("AnimIds", 10))
if not okIds then AnimIds = {} end

local RP = {}
local INSPECT = HG:FindFirstChild("InspectModels")
local SPELLS = HG:FindFirstChild("SpellAssets")
local VEH = HG:FindFirstChild("Vehicles")
local GUNS = HG:FindFirstChild("WeaponModel")
local SM, FAB, MET, NEON, WOOD = Enum.Material.SmoothPlastic, Enum.Material.Fabric, Enum.Material.Metal, Enum.Material.Neon, Enum.Material.Wood
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
local function asset(folder, name) return folder and folder:FindFirstChild(name) end
local function deg(x, y, z) return CFrame.Angles(math.rad(x or 0), math.rad(y or 0), math.rad(z or 0)) end

---------------------------------------------------------------------------- building blocks
local function prop(size, color, mat, shape)
	local p = Instance.new("Part")
	p.Size = size
	p.Color = color
	p.Material = mat or SM
	if shape then p.Shape = shape end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanQuery = false
	p.Massless = true
	return p
end
local function weld(limb, p, c0)
	if not limb then return p end
	local w = Instance.new("Weld")
	w.Part0 = limb
	w.Part1 = p
	w.C0 = c0
	w.Parent = p
	p.Parent = limb.Parent
	return p
end
local function sphere(p, s)
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Sphere
	if s then m.Scale = s end
	m.Parent = p
	return p
end
-- a red cross plate, its flat face along the limb's Z
local function cross(limb, cf, s)
	s = s or 1
	weld(limb, prop(Vector3.new(0.11 * s, 0.34 * s, 0.06), rgb(200, 30, 30)), cf)
	weld(limb, prop(Vector3.new(0.34 * s, 0.11 * s, 0.06), rgb(200, 30, 30)), cf)
end
local function strip(g)
	for _, d in ipairs(g:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("Sound") then d:Destroy() end
	end
end
-- a game model in a hand: its parts welded to one grip part, the grip welded to the limb. Plain Welds
-- with explicit offsets - a WorldModel in a viewport doesn't solve WeldConstraints.
local function hold(src, limb, c0, scale)
	if not src or not limb then return nil end
	local g = src:Clone()
	strip(g)
	for _, d in ipairs(g:GetDescendants()) do
		if d:IsA("JointInstance") or d:IsA("WeldConstraint") then d:Destroy() end
	end
	if g:IsA("Model") and scale and scale ~= 1 then pcall(function() g:ScaleTo(g:GetScale() * scale) end) end
	local h = (g:IsA("Model") and g.PrimaryPart) or g:FindFirstChildWhichIsA("BasePart", true)
	if not h then g:Destroy() return nil end
	local pv = g:GetPivot()
	for _, d in ipairs(g:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.Massless = true
			if d ~= h then
				local w = Instance.new("Weld")
				w.Part0 = h
				w.Part1 = d
				w.C0 = h.CFrame:ToObjectSpace(d.CFrame)
				w.Parent = d
			end
		end
	end
	g.Parent = limb.Parent
	local w = Instance.new("Weld")
	w.Part0 = limb
	w.Part1 = h
	w.C0 = c0 * pv:ToObjectSpace(h.CFrame)
	w.Parent = h
	return g
end
-- a game model standing in the scene (anchored), its base on the ground at `at`
local function place(stage, src, at, scale)
	if not src then return nil end
	local g = src:Clone()
	strip(g)
	if g:IsA("Model") and scale and scale ~= 1 then pcall(function() g:ScaleTo(g:GetScale() * scale) end) end
	for _, d in ipairs(g:GetDescendants()) do if d:IsA("BasePart") then d.Anchored = true d.CanCollide = false end end
	g:PivotTo(at)
	if g:IsA("Model") then
		local cf, size = g:GetBoundingBox()
		g:PivotTo(g:GetPivot() + Vector3.new(0, at.Position.Y - (cf.Position.Y - size.Y / 2), 0))
	end
	g.Parent = stage
	return g
end
-- pose a joint by a rotation in torso space (R6: the character faces -Z, its right is +X, up is +Y)
--   arms: deg(+x) swings an arm forward; deg(0,0,+z) swings the RIGHT arm out and up (-z the left);
--   z = 90 is level with the shoulder, 120 points up and out
local function bend(m, jointName, rot)
	local torso = m:FindFirstChild("Torso")
	local j = torso and torso:FindFirstChild(jointName)
	if j and j:IsA("Motor6D") then j.C0 = CFrame.new(j.C0.Position) * rot * j.C0.Rotation end
end
-- grips on an R6 arm (hand at (0,-1,0)); a weapon's barrel / haft runs along its -Z.
--   GRIP_FORWARD: the item carries on out of the fist along the arm; GRIP_UP: held upright, tilted forward
local GRIP_FORWARD = CFrame.new(0, -1, -0.1) * deg(-90, 0, 0)
local GRIP_UP = CFrame.new(0, -1.05, -0.05) * deg(60, 0, 0)
local RAISED = { Vector3.new(0, 3.9, -11), Vector3.new(0, 3.3, 0) } -- a little headroom for an item held up high
-- a grip that stands the item straight up (its -Z to the sky, tilted `tilt` degrees outward) from an arm
-- bent by `rot` with bend(): what a long item (an axe) wants so it stays in the picture
local function upright(rot, tilt)
	local up = rot:Inverse() * (deg(0, 0, -(tilt or 0)) * Vector3.new(0, 1, 0))
	local hand = Vector3.new(0, -1.05, 0)
	return CFrame.lookAt(hand, hand + up)
end

---------------------------------------------------------------------------- items
-- the green-gel injector (the inspect model is a placeholder, so it's built), out of the fist
local function injector(arm)
	if hold(asset(INSPECT, "HealthInjector"), arm, GRIP_FORWARD, 1.3) then return end
	local at = CFrame.new(0, -1.15, -0.05)
	weld(arm, prop(Vector3.new(1.0, 0.34, 0.34), rgb(236, 236, 232), SM, Enum.PartType.Cylinder), at * deg(0, 0, 90))
	weld(arm, prop(Vector3.new(0.62, 0.26, 0.26), rgb(90, 220, 130), NEON, Enum.PartType.Cylinder), at * CFrame.new(0, -0.1, 0) * deg(0, 0, 90))
	weld(arm, prop(Vector3.new(0.4, 0.1, 0.1), rgb(200, 200, 205), MET, Enum.PartType.Cylinder), at * CFrame.new(0, -0.7, 0) * deg(0, 0, 90))
	weld(arm, prop(Vector3.new(0.12, 0.34, 0.34), rgb(40, 40, 44), SM, Enum.PartType.Cylinder), at * CFrame.new(0, 0.55, 0) * deg(0, 0, 90))
end
-- an RE green herb in its pot, sitting on the palm
local function herb(arm, at)
	weld(arm, prop(Vector3.new(0.6, 0.55, 0.55), rgb(150, 80, 50), SM, Enum.PartType.Cylinder), at * deg(0, 0, 90))
	for k = 0, 5 do
		local a = k / 6 * math.pi * 2
		weld(arm, sphere(prop(Vector3.new(0.42, 0.62, 0.24), rgb(70, 160, 60), Enum.Material.Grass)),
			at * CFrame.new(math.cos(a) * 0.17, -0.48, math.sin(a) * 0.17) * deg(math.sin(a) * 28, 0, math.cos(a) * 28))
	end
end
-- the field radio's handset
local function handset(arm)
	weld(arm, prop(Vector3.new(0.34, 1.0, 0.3), rgb(28, 28, 30), SM), CFrame.new(0, -1.4, -0.05))
	weld(arm, prop(Vector3.new(0.42, 0.26, 0.36), rgb(40, 40, 42), SM), CFrame.new(0, -1.95, -0.08))
	weld(arm, prop(Vector3.new(0.1, 0.1, 0.06), rgb(255, 70, 50), NEON), CFrame.new(0.1, -1.2, -0.21))
	weld(arm, prop(Vector3.new(0.06, 1.1, 0.06), rgb(20, 20, 20), SM), CFrame.new(0.12, -0.4, 0.2) * deg(14, 0, 0)) -- the cord
end
-- the doctor's bag, hanging from the hand
local function medBag(arm)
	weld(arm, prop(Vector3.new(0.4, 0.5, 0.1), rgb(40, 28, 20), FAB), CFrame.new(0, -1.2, 0))
	weld(arm, prop(Vector3.new(1.3, 0.95, 0.65), rgb(110, 64, 38), FAB), CFrame.new(0, -1.85, 0))
	weld(arm, prop(Vector3.new(1.34, 0.12, 0.69), rgb(70, 40, 24), FAB), CFrame.new(0, -1.5, 0))
	weld(arm, prop(Vector3.new(0.5, 0.5, 0.04), rgb(240, 240, 236), SM), CFrame.new(0, -1.9, -0.34))
	cross(arm, CFrame.new(0, -1.9, -0.37), 1.1)
end
-- kagura suzu: a short handle and a cluster of shrine bells, out of the fist
local function suzu(arm)
	weld(arm, prop(Vector3.new(0.14, 1.1, 0.14), rgb(150, 30, 34), WOOD), CFrame.new(0, -1.5, 0))
	for k = 0, 5 do
		local a = k / 6 * math.pi * 2
		weld(arm, sphere(prop(Vector3.new(0.26, 0.26, 0.26), rgb(222, 180, 70), MET)), CFrame.new(math.cos(a) * 0.22, -2.1 - (k % 2) * 0.2, math.sin(a) * 0.22))
	end
	for _, sx in ipairs({ -0.2, 0, 0.2 }) do weld(arm, prop(Vector3.new(0.06, 0.9, 0.02), ({ rgb(200, 40, 40), rgb(240, 240, 236), rgb(60, 140, 80) })[math.floor(sx * 5 + 2)], FAB), CFrame.new(sx, -0.8, 0)) end
end
-- the juzu looped over the fist, a short strand hanging
local function juzu(arm)
	for k = 0, 9 do
		local a = k / 10 * math.pi * 2
		weld(arm, sphere(prop(Vector3.new(0.2, 0.2, 0.2), rgb(90, 50, 30), WOOD)), CFrame.new(math.cos(a) * 0.58, -0.75, math.sin(a) * 0.58))
	end
	for k = 1, 4 do weld(arm, sphere(prop(Vector3.new(0.18, 0.18, 0.18), rgb(90, 50, 30), WOOD)), CFrame.new(0.5, -0.75 - k * 0.2, -0.3)) end
	weld(arm, prop(Vector3.new(0.12, 0.4, 0.12), rgb(200, 60, 60), FAB), CFrame.new(0.5, -1.8, -0.3))
end
local function rockFist(arm)
	if not hold(asset(SPELLS, "SK_Iwanami"), arm, CFrame.new(0, -1.05, 0) * deg(20, 30, 0), 0.24) then
		weld(arm, prop(Vector3.new(1.15, 0.7, 1.15), rgb(112, 98, 84), Enum.Material.Rock), CFrame.new(0, -0.75, 0))
	end
end
-- a spell item held up off the hand (a fallback card if the model is missing)
local function ofudaIn(arm, at, scale)
	if not hold(asset(SPELLS, "SK_Ofuda"), arm, at, scale) then weld(arm, prop(Vector3.new(0.5, 1.6, 0.04), rgb(232, 222, 196)), at) end
end

---------------------------------------------------------------------------- the roles
-- each: { yaw = degrees the avatar turns (to its left, +) while still facing you, anim = AnimIds key,
--   freeze = seconds (hold the clip there), cam = {pos, look}, kit = function(m), scene = function(stage) }
local ROLES = {}

-- the three base classes (open from rank 1)
ROLES.Soldier = { yaw = 34, anim = "Weapon/Rifle Aim", kit = function(m)
	hold(asset(GUNS, "TLN_M4"), m:FindFirstChild("Right Arm"), GRIP_FORWARD, 1.05)
end }
ROLES.DevilCleanser = { yaw = -20, cam = RAISED, kit = function(m)
	bend(m, "Right Shoulder", deg(10, 0, 118)) -- one ofuda held up
	bend(m, "Left Shoulder", deg(40, 0, -30))
	ofudaIn(m:FindFirstChild("Right Arm"), CFrame.new(0, -1.95, 0) * deg(0, 0, 8), 1.6)
	hold(asset(SPELLS, "SK_Iwanami"), m:FindFirstChild("Left Arm"), CFrame.new(0, -1.9, -0.2) * deg(10, 60, 0), 0.2)
end, scene = function(stage)
	place(stage, asset(SPELLS, "SK_Iwanami"), CFrame.new(3.4, 0, 2.2) * deg(0, -20, 0), 0.55)
end }
ROLES.Civilian = { yaw = 22, cam = RAISED, kit = function(m)
	bend(m, "Right Shoulder", deg(10, 0, 112)) -- knife up and out
	bend(m, "Left Shoulder", deg(70, 0, -38)) -- a green herb, the survivor's friend
	local ra = m:FindFirstChild("Right Arm")
	if not hold(asset(INSPECT, "CombatKnife"), ra, GRIP_FORWARD, 1.7) then
		weld(ra, prop(Vector3.new(0.1, 0.3, 1.6), rgb(200, 204, 208), MET), CFrame.new(0, -1.9, 0) * deg(90, 0, 0))
	end
	herb(m:FindFirstChild("Left Arm"), CFrame.new(0, -1.3, 0))
end }

-- Soldier specialisations
ROLES.Officer = { yaw = 24, kit = function(m)
	bend(m, "Right Shoulder", deg(20, 0, 38)) -- pistol low and out
	bend(m, "Left Shoulder", deg(92, 0, -42)) -- pointing the squad on
	hold(asset(GUNS, "TLN_USP"), m:FindFirstChild("Right Arm"), GRIP_FORWARD, 1.35)
end }
ROLES.Medic = { yaw = -24, kit = function(m)
	bend(m, "Right Shoulder", deg(150, 0, 16)) -- the injector raised
	bend(m, "Left Shoulder", deg(62, 0, -32)) -- a green herb from the issue
	injector(m:FindFirstChild("Right Arm"))
	herb(m:FindFirstChild("Left Arm"), CFrame.new(0, -1.3, 0))
end }
ROLES.Command = { yaw = 30, cam = { Vector3.new(0, 4.2, -11), Vector3.new(-1.5, 4.6, 0) }, kit = function(m)
	bend(m, "Right Shoulder", deg(158, 0, 26)) -- pointing the gunship in
	bend(m, "Left Shoulder", deg(52, 0, -26)) -- on the handset
	bend(m, "Neck", deg(14, 0, 0))
	handset(m:FindFirstChild("Left Arm"))
end, scene = function(stage)
	-- the Raijin gunship banking overhead (Kestrel + its gun pods), the Humvee pulled up behind
	local at = CFrame.new(13, 19, 80) * deg(0, 125, 0) * deg(-8, 0, -14)
	for _, n in ipairs({ "TLN_Kestrel", "TLN_ESSS" }) do
		local src = asset(VEH, n)
		if src then
			local v = src:Clone()
			strip(v)
			for _, d in ipairs(v:GetDescendants()) do if d:IsA("BasePart") then d.Anchored = true end end
			v:PivotTo(at)
			v.Parent = stage
		end
	end
	place(stage, asset(VEH, "TLN_HMV"), CFrame.new(-12, 0, 30) * deg(0, -40, 0), 1)
end }

-- Devil Cleanser specialisations
ROLES.ShrineMaiden = { yaw = 20, cam = RAISED, kit = function(m)
	local ra = m:FindFirstChild("Right Arm")
	bend(m, "Right Shoulder", deg(10, 0, 120)) -- the gohei raised
	bend(m, "Left Shoulder", deg(12, 0, -62)) -- the bells out to the side
	-- gohei: the wand out of the fist (along the arm), its zig-zag shide at the tip
	local g = CFrame.new(0, -1.0, 0) * deg(90, 0, 0)
	weld(ra, prop(Vector3.new(0.16, 0.16, 2.8), rgb(196, 160, 110), WOOD), g * CFrame.new(0, 0, 1.2))
	for i = 1, 4 do
		local side = (i % 2 == 0) and 1 or -1
		weld(ra, prop(Vector3.new(0.4, 0.05, 0.46), rgb(250, 250, 246), SM), g * CFrame.new(side * 0.24, 0, 2.6 - i * 0.32) * deg(0, side * 25, 0))
	end
	suzu(m:FindFirstChild("Left Arm"))
end }
ROLES.TalismanUser = { yaw = -18, kit = function(m)
	local ra = m:FindFirstChild("Right Arm")
	bend(m, "Right Shoulder", deg(14, 0, 100)) -- the ofuda fan held out to the side
	bend(m, "Left Shoulder", deg(128, 0, -34)) -- calling the rock up
	for i = -2, 2 do ofudaIn(ra, CFrame.new(0, -1.2, 0) * deg(0, 0, i * 17) * CFrame.new(0, -0.75, 0), 1.3) end
	hold(asset(SPELLS, "SK_Iwanami"), m:FindFirstChild("Left Arm"), CFrame.new(0, -2.3, 0) * deg(30, 40, 0), 0.26)
end, scene = function(stage)
	-- Iwanami: the rock wave tearing up out of the ground beside them
	place(stage, asset(SPELLS, "SK_Iwanami"), CFrame.new(3.6, 0, 1.5) * deg(0, -30, 0), 0.85)
	place(stage, asset(SPELLS, "SK_Iwanami"), CFrame.new(5.4, 0, 4.5) * deg(0, 50, 0), 1.15)
end }
ROLES.Exorcist = { yaw = 14, anim = "Player/Fight Stance", kit = function(m)
	local ra, la = m:FindFirstChild("Right Arm"), m:FindFirstChild("Left Arm")
	rockFist(ra)
	rockFist(la)
	juzu(la)
end, scene = function(stage)
	-- Ishigaki: the stone wall raised behind them
	place(stage, asset(SPELLS, "SK_Ishigaki"), CFrame.new(0, 0, 6) * deg(0, 8, 0), 0.62)
end }

-- Civilian specialisations
ROLES.MartialArtist = { yaw = 18, cam = RAISED, kit = function(m)
	local arm = deg(10, 0, 55)
	bend(m, "Right Shoulder", arm) -- the tactical axe held up, ready
	bend(m, "Left Shoulder", deg(58, 0, -24)) -- guard up
	-- the FireAxe in tactical black: dark steel head, bright edge, black haft
	local axe = hold(asset(INSPECT, "FireAxe"), m:FindFirstChild("Right Arm"), upright(arm, 14), 0.95)
	if axe then
		for _, p in ipairs(axe:GetDescendants()) do
			if p:IsA("BasePart") then
				if p.Name == "Head" then p.Color = rgb(62, 66, 72) p.Material = MET
				elseif p.Name == "Edge" or p.Name == "Steel" then p.Color = rgb(214, 218, 222) p.Material = MET
				elseif p.Name == "Haft" or p.Name == "Grip" then p.Color = rgb(34, 34, 36) end
			end
		end
	end
end }
ROLES.Engineer = { yaw = 28, anim = "Player/Melee 1H Ready", freeze = 0.28, kit = function(m)
	local ra, la = m:FindFirstChild("Right Arm"), m:FindFirstChild("Left Arm")
	-- the hammer (the build tool)
	local hm = GRIP_UP
	weld(ra, prop(Vector3.new(0.18, 0.18, 2.0), rgb(150, 110, 70), WOOD), hm * CFrame.new(0, 0, -0.75))
	weld(ra, prop(Vector3.new(0.3, 0.3, 0.6), rgb(30, 30, 32), FAB), hm * CFrame.new(0, 0, 0.05))
	weld(ra, prop(Vector3.new(0.3, 0.32, 0.32), rgb(120, 124, 130), MET), hm * CFrame.new(0, -0.32, -1.72) * deg(90, 0, 0))
	weld(ra, prop(Vector3.new(0.34, 0.34, 0.26), rgb(150, 154, 160), MET, Enum.PartType.Cylinder), hm * CFrame.new(0, -0.62, -1.72) * deg(0, 0, 90))
	weld(ra, prop(Vector3.new(0.16, 0.5, 0.12), rgb(120, 124, 130), MET), hm * CFrame.new(0, 0.12, -1.72) * deg(-25, 0, 0))
	-- the crowbar (exclusive)
	if not hold(asset(INSPECT, "Crowbar"), la, CFrame.new(0, -1.05, -0.1) * deg(-75, 0, 0), 1.25) then
		weld(la, prop(Vector3.new(0.12, 0.12, 2.6), rgb(170, 30, 26), MET), CFrame.new(0, -1.05, -1.2))
	end
end, scene = function(stage)
	-- the sandbag wall (Barricade), two grenades (exclusive) at their feet
	for k = 0, 2 do
		local bag = sphere(prop(Vector3.new(2, 0.9, 1.2), rgb(122, 110, 82), FAB))
		bag.Anchored = true
		bag.CFrame = CFrame.new(2.2 - (k % 2) * 0.4, 0.45 + math.floor(k / 2) * 0.85, 1.2 + k * 0.3) * deg(0, 20 + k * 8, 0)
		bag.Parent = stage
	end
	for i, at in ipairs({ CFrame.new(-1.9, 0, -1.1), CFrame.new(-2.6, 0, -0.6) }) do
		if not place(stage, asset(VEH, "TLN_Grenade"), at * deg(0, i * 50, 0), 1.4) then
			local gr = sphere(prop(Vector3.new(0.6, 0.75, 0.6), rgb(78, 84, 58), MET))
			gr.Anchored = true
			gr.CFrame = at + Vector3.new(0, 0.38, 0)
			gr.Parent = stage
		end
	end
end }
ROLES.Doctor = { yaw = -24, kit = function(m)
	bend(m, "Right Shoulder", deg(98, 0, 22)) -- showing the injector
	bend(m, "Left Shoulder", deg(6, 0, -10)) -- the bag at the side
	injector(m:FindFirstChild("Right Arm"))
	medBag(m:FindFirstChild("Left Arm"))
end }

---------------------------------------------------------------------------- the avatar
local function cloneAvatar(character)
	local char = character or (Players.LocalPlayer and Players.LocalPlayer.Character)
	if not char or not char:FindFirstChildOfClass("Humanoid") then return nil end
	local was = char.Archivable
	char.Archivable = true
	local ok, m = pcall(function() return char:Clone() end)
	char.Archivable = was
	if not ok or not m then return nil end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("Tool") or d:IsA("BillboardGui") or d:IsA("ForceField") or d:IsA("Sound")
			or d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("BodyMover") or d:IsA("Constraint") then
			d:Destroy()
		elseif d:IsA("Model") and d.Parent == m then
			d:Destroy()
		end
	end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = d.Name == "HumanoidRootPart"
			d.CanCollide = false
			if d.Name == "HumanoidRootPart" then d.Transparency = 1 end
		end
	end
	local h = m:FindFirstChildOfClass("Humanoid")
	h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	if not h:FindFirstChildOfClass("Animator") then Instance.new("Animator").Parent = h end
	return m
end

---------------------------------------------------------------------------- stage
function RP.stage(vp, id, character)
	local def = ROLES[id]
	local old = vp:FindFirstChild("Stage")
	if old then old:Destroy() end
	if not def then return function() end end
	local cam = vp.CurrentCamera
	if not cam then
		cam = Instance.new("Camera")
		cam.Parent = vp
		vp.CurrentCamera = cam
	end
	cam.FieldOfView = 34
	local c = def.cam or { Vector3.new(0, 3.5, -10), Vector3.new(0, 2.8, 0) }
	cam.CFrame = CFrame.lookAt(c[1], c[2])
	local m = cloneAvatar(character)
	if not m then return function() end end
	m:PivotTo(CFrame.new(0, 3, 0) * deg(0, def.yaw or 20, 0))
	pcall(def.kit, m)
	local stage = Instance.new("WorldModel")
	stage.Name = "Stage"
	m.Parent = stage
	if def.scene then pcall(def.scene, stage) end
	stage.Parent = vp
	local track
	local animId = def.anim and AnimIds[def.anim] and AnimIds[def.anim].id
	local animator = m:FindFirstChildOfClass("Humanoid"):FindFirstChildOfClass("Animator")
	if animId and animator then
		local a = Instance.new("Animation")
		a.AnimationId = animId
		local ok, tr = pcall(function() return animator:LoadAnimation(a) end)
		if ok and tr then
			track = tr
			tr.Looped = true
			tr:Play(0)
			if def.freeze then task.delay(def.freeze, function() if tr.IsPlaying then tr:AdjustSpeed(0) end end) end
		end
	end
	return function()
		if track then pcall(function() track:Stop(0) end) end
		if stage.Parent then stage:Destroy() end
	end
end

RP.ROLES = ROLES -- open for tuning (a role's yaw / anim / cam / kit / scene)
RP.util = { prop = prop, weld = weld, sphere = sphere, cross = cross, hold = hold, place = place, bend = bend, deg = deg, rgb = rgb,
	asset = asset, injector = injector, herb = herb, handset = handset, medBag = medBag, suzu = suzu, juzu = juzu,
	GRIP_FORWARD = GRIP_FORWARD, GRIP_UP = GRIP_UP, upright = upright, INSPECT = INSPECT, SPELLS = SPELLS, VEH = VEH, GUNS = GUNS }
return RP
