--!nocheck
-- SightView (StarterPlayerScripts, Dec 25 2026, Alex): aiming through a red dot or a holo sight, in first person. Right mouse puts your eye
-- behind the sight that is really on your gun; magnified scopes have their own picture (ScopeView).
-- What you see is your own gun and your own hands: copies that sit in front of the camera and move exactly like the real ones
-- (bolt, magazine, fingers), only turned so that the sight is in front of your eye. The mark floats where the round goes, not on the glass:
-- that is how these sights work, the gun may sway around it.
-- A bare gun is aimed through its own iron sights ("IRON"). In the WAR always, so nobody looks round a corner while he aims; elsewhere
-- Settings > Camera > "Aim in first person" turns all of this off.
-- (Dec 26 2026) The gun comes up from below and to the right, as fast as its weight allows (WeaponFeel), and goes down the same way. It trails behind
-- your eyes, moves with your steps, sinks when you land, and kicks against your shoulder; what is close to the eye is a little out of focus.
-- WeaponController says which sight is on the gun (_G.WEAPON_SIGHT = "RDS" | "HOLO" | "IRON" | nil), RECameraController puts the camera in your eye.
local Players, RunService = game:GetService("Players"), game:GetService("RunService")
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local SHEET = "rbxassetid://80216620065241"
local RED, BONE = Color3.fromRGB(214, 46, 36), Color3.fromRGB(232, 224, 210)
local SIGHT = {
	HOLO = { rect = Vector2.new(0, 0), share = 0.62, relief = 0.66, grow = 1.05 }, -- grow: the sight alone is drawn that much bigger, on its mount (Jan 2 2027: all sights as big as the scope)
	RDS = { rect = Vector2.new(512, 0), share = 0.10, relief = 0.60, grow = 1.35, deep = 0.42 }, -- deep: a shorter tube, so you see more through it
	IRON = { rect = Vector2.new(512, 0), relief = 0 },
	SCOPE = { rect = Vector2.new(512, 0), relief = 0.62 }, -- (Jan 2 2027) the glass itself is ScopeView's picture; here is the gun it sits on
}
-- the view through a scope is narrow: the gun would look flat and huge. It is laid out as an eye with a field of SCOPE_FOV sees it, then stretched away
-- from the camera until this camera sees the same. DIP: the barrel points a little under the glass, so nothing of it stands in the picture
local SCOPE_FOV, DIP = math.tan(math.rad(50) / 2), math.rad(10.6) -- (every sight is laid out that way: the zoom changes the street, never the gun)
local GLASS = { Optic = true, Lens = true, SCOPE = true, SCOPELens = true, LPVO = true, LPVOLens = true, Text = true, Rubber = true }
-- where the eye is behind the iron sights: height over the Handle, how far back (studs). The WAR's guns; WeaponController asks for this list too
local IRON = {
	AK12 = { 0.784, 0.36, 1.23 }, AK12M = { 0.776, 0.36 }, Type20 = { 0.797, 0.38 }, M4 = { 0.821, 0.39, 0.54 }, QBZ191 = { 0.793, 0.38 }, STV215 = { 0.801, 0.34, 1.22 },
	M249 = { 0.737, 0.40 }, PKP = { 0.875, 0.9, 1.24 }, PP19 = { 0.632, 0.35 }, SMG = { 0.725, 0.8 }, USP = { 0.575, 1.2 }, Handgun = { 0.602, 1.2 },
	Shotgun = { 0.29, 1.0 }, Judge = { 0.42, 1.15 }, Magnum44 = { 0.80, 1.2 }, ASVAL = { 0.80, 0.4 }, VSS = { 0.80, 0.4 }, SIG552 = { 0.762, 0.40 }, M16 = { 0.860, 0.36 },
}
_G.TLN_IRON = IRON
local old = pg:FindFirstChild("SightGui")
if old then old:Destroy() end
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset, gui.DisplayOrder, gui.Enabled = "SightGui", false, true, 4, false
local mark = Instance.new("ImageLabel")
mark.Name, mark.BackgroundTransparency, mark.AnchorPoint, mark.Position = "Mark", 1, Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
mark.Image, mark.ImageRectSize, mark.ImageColor3 = SHEET, Vector2.new(512, 512), RED
mark.Parent = gui
gui.Parent = pg

local HANDS = { RightHand = true, RightLowerArm = true, LeftHand = true, LeftLowerArm = true, ["Right Arm"] = true, ["Left Arm"] = true }
local FORE = { RightLowerArm = { hand = "RightHand", elbow = Vector3.new(0.62, -1.15, 0.30) }, LeftLowerArm = { hand = "LeftHand", elbow = Vector3.new(-0.85, -1.25, -0.25) } } -- elbows, seen from the eye
local KEEP = { SurfaceAppearance = true, SpecialMesh = true, BlockMesh = true, Decal = true, Texture = true }
local vm
local function drop()
	if vm then vm.model:Destroy() vm = nil end
end
local function heldGun(c, iron, any)
	for _, m in ipairs(c:GetChildren()) do
		if m:IsA("Model") and m:GetAttribute("_TLNWeaponModel") and m:GetAttribute("Stowed") ~= true and m:FindFirstChild("Handle") and (any or iron and IRON[m:GetAttribute("WeaponId") or ""] or not iron and m:FindFirstChild("AttEye")) then return m end
	end
end
local function copy(src, parent)
	local p = src:Clone()
	for _, x in ipairs(p:GetChildren()) do if not KEEP[x.ClassName] then x:Destroy() end end
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.LocalTransparencyModifier = true, false, false, false, false, 0
	p.Parent = parent
	return p
end
-- blocky hands are as wide as a gun is high: next to your eye they are drawn at two thirds, held at the same place on the gun
local SLIM = 0.64
local LOW = { Judge = 0.08 } -- this one has its grip right under the eye: the hand sits a little lower
local BEHIND = { Shotgun = true } -- cheek on the stock: the hand at the trigger is under the receiver, you never see it
local function slim(p, name)
	local k = name:find("Hand") and Vector3.new(SLIM, SLIM, SLIM) or Vector3.new(SLIM, 1, SLIM)
	p.Size *= k
	local m = p:FindFirstChildWhichIsA("DataModelMesh")
	if m then
		if m:IsA("SpecialMesh") and m.MeshType == Enum.MeshType.FileMesh then m.Scale *= k end
		m.Offset *= k
	end
	return k
end
local function build(c, gun, kind)
	drop()
	local model = Instance.new("Model")
	model.Name = "SightGun"
	local list = {}
	local lens
	for _, d in ipairs(gun:GetDescendants()) do
		local rocket = d.Name == "Shell" and gun:GetAttribute("GunKit") == "RPG7" -- comes and goes
		if d:IsA("BasePart") and (d.Transparency < 1 or rocket) and (kind == "IRON" or d.Name ~= "Sights") and not (kind == "SCOPE" and GLASS[d.Name]) then -- (under another sight the iron ones are folded down)
			local p = copy(d, model)
			if rocket then p.Transparency = 0 end
			if d.Name == "Sights" then p.Transparency = 0.34 end -- so close to the eye it is only a blur
			if d.Name:find("Lens") then -- you look through it
				p.Material, p.Transparency, p.Reflectance, p.Color = Enum.Material.SmoothPlastic, 0.93, 0, Color3.fromRGB(120, 140, 150)
				if d.Name == kind .. "Lens" then lens = d end
			end
			list[#list + 1] = { d, p, rocket = rocket }
		end
	end
	-- the hands: a body of their own, so that sleeves and gloves show on them
	local arms = Instance.new("Model")
	arms.Name = "SightHands"
	local hum = Instance.new("Humanoid")
	hum.DisplayDistanceType, hum.HealthDisplayType, hum.RequiresNeck, hum.EvaluateStateMachine = Enum.HumanoidDisplayDistanceType.None, Enum.HumanoidHealthDisplayType.AlwaysOff, false, false
	hum.Parent = arms
	for _, n in ipairs({ "Shirt", "BodyColors" }) do local s = c:FindFirstChildOfClass(n) if s then s:Clone().Parent = arms end end
	-- the hands stay on the gun as you hold it; the forearms are laid again from the wrist down to an elbow out of view (FORE): copied as they
	-- are, a forearm of the shotgun hold lay across the eye, and that was the "black screen" when you aimed one
	local lay = {}
	local under = kind == "IRON" and BEHIND[gun:GetAttribute("WeaponId") or ""]
	for _, d in ipairs(c:GetChildren()) do
		if d:IsA("BasePart") and HANDS[d.Name] and not (under and d.Name:find("Right")) then
			lay[d.Name] = d
			if d.Transparency < 1 then local p = copy(d, arms) slim(p, d.Name) list[#list + 1] = { d, p, d.Name, CFrame.identity } end
		end
	end
	for _, d in ipairs(c:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 1 and not d:IsDescendantOf(gun) and d.Parent ~= c and d.Size.Magnitude < 4 then
			for _, w in ipairs(d:GetChildren()) do
				if w:IsA("WeldConstraint") or w:IsA("Weld") or w:IsA("Motor6D") then
					local o = w.Part0 == d and w.Part1 or w.Part0
					if o and o.Parent == c and lay[o.Name] then
						local p, rel = copy(d, model), o.CFrame:ToObjectSpace(d.CFrame)
						local k = slim(p, o.Name)
						list[#list + 1] = { d, p, o.Name, CFrame.new(rel.Position * k) * rel.Rotation }
						break
					end
				end
			end
		end
	end
	arms.Parent = model
	model.Parent = workspace.CurrentCamera
	local handle = gun.Handle
	vm = { gun = gun, kind = kind, model = model, list = list, handle = handle, eye = nil, lens = lens, lay = lay }
	if kind == "IRON" then
		local e, m = IRON[gun:GetAttribute("WeaponId")], gun:FindFirstChild("AtSight") or gun:FindFirstChild("End")
		vm.eye, vm.pitch = Vector3.new(m and handle.CFrame:PointToObjectSpace(m.Position).X or 0, e[1], e[2]), math.rad(e[3] or 0)
	elseif gun:FindFirstChild("AttEye") then vm.eye = handle.CFrame:PointToObjectSpace(gun.AttEye.Position)
	else -- a scope of its own: the middle of the tube, at its back end
		local o, l = gun:FindFirstChild("Optic"), gun:FindFirstChild("Lens")
		local at = l and handle.CFrame:PointToObjectSpace(l.Position) or Vector3.new(0, 0.8, 0)
		local z = 0.2
		if o then
			local r, h = handle.CFrame:ToObjectSpace(o.CFrame), o.Size * 0.5
			z = r.Z + math.abs(r.RightVector.Z) * h.X + math.abs(r.UpVector.Z) * h.Y + math.abs(r.LookVector.Z) * h.Z
		end
		vm.eye = Vector3.new(at.X, at.Y, z)
	end
	local S, mount = SIGHT[kind], gun:FindFirstChild("AttMount")
	local grow, pv = S and S.grow or 1, mount and handle.CFrame:PointToObjectSpace(mount.Position)
	for _, e in ipairs(list) do
		e.size = e[2].Size
		if grow ~= 1 and pv and (e[1].Name == kind or e[1].Name == kind .. "Lens") then
			local d = S.deep or grow
			e.grow, e.pv, e.size = Vector3.new(grow, grow, d), pv, e.size * Vector3.new(grow, grow, d)
		end
	end
	if grow ~= 1 and pv then vm.grow, vm.pv = Vector3.new(grow, grow, S.deep or grow), pv vm.eye = pv + (vm.eye - pv) * vm.grow end
	vm.lensRel = lens and handle.CFrame:PointToObjectSpace(lens.Position) or vm.eye
	vm.lensH = lens and math.min(lens.Size.X, lens.Size.Y) or 0.22
	if vm.grow and lens then vm.lensRel, vm.lensH = vm.pv + (vm.lensRel - vm.pv) * vm.grow, vm.lensH * vm.grow.X end
end

local function spr() return { x = 0, v = 0 } end
local back, climb, tilt, side, high, land = spr(), spr(), spr(), spr(), spr(), spr()
local ALL = { back, climb, tilt, side, high, land }
local function run(s, k, c, dt)
	s.v += (-k * s.x - c * s.v) * dt
	s.x += s.v * dt
	return s.x
end
-- the shot: straight back into the shoulder, the muzzle climbs about the butt, the gun rolls a little (power: 1 = a rifle)
_G.SIGHT_KICK = function(power)
	power = tonumber(power) or 1
	back.v += 2.3 * power
	climb.v += 0.9 * power
	tilt.v += (math.random() - 0.5) * 1.7 * power
	side.v += (math.random() - 0.5) * 0.35 * power
end
local blur
local function focus(on)
	if on and not blur then
		blur = Instance.new("DepthOfFieldEffect")
		blur.Name, blur.FarIntensity, blur.InFocusRadius, blur.FocusDistance, blur.NearIntensity = "SightFocus", 0, 30, 34, 0
		blur.Parent = game:GetService("Lighting")
	end
	if blur then blur.Enabled = on end
end
local SHOULDER = CFrame.new(0.05, -0.38, 1.15) -- the butt of the gun, seen from the eye: a kick turns the gun about it
local lastYaw, lastPitch, lastVy = nil, nil, 0
local function off()
	_G.SIGHT_VIEW, _G.SIGHT_AIM = nil, nil
	if gui.Enabled then gui.Enabled = false end
	if vm then drop() focus(false) end
	lastYaw = nil
end
RunService:BindToRenderStep("SightView", Enum.RenderPriority.Camera.Value + 6, function(dt)
	dt = math.min(dt, 1 / 20)
	local kind = _G.WEAPON_SCOPE == true and "SCOPE" or _G.WEAPON_SIGHT or vm and vm.kind
	local S = kind and SIGHT[kind]
	local a = tonumber(_G.EYE_ALPHA) or 0 -- how far the camera is in your eye (RECameraController), on the way up and on the way down
	local c = player.Character
	local on = S ~= nil and c ~= nil and a > 0.42 and (kind == "SCOPE" and _G.CURSOR_UNLOCKED ~= true or _G.WEAPON_SCOPE ~= true) and _G.FORCE_MOUSE_DEFAULT ~= true and _G.INVENTORY_OPEN ~= true
	local gun = on and heldGun(c, kind == "IRON", kind == "SCOPE")
	if not gun then off() return end
	if not vm or vm.gun ~= gun or vm.kind ~= kind or not vm.model.Parent then
		build(c, gun, kind)
		for _, s in ipairs(ALL) do s.x, s.v = 0, 0 end
		lastYaw = nil
	end
	_G.SIGHT_VIEW = a > 0.8 or nil
	local feel = _G.GUN_FEEL
	local heft = feel and feel.heft or 1
	local u = math.clamp((a - 0.42) / 0.58, 0, 1)
	u = 1 - (1 - u) * (1 - u) * (1 - u)
	local low = 1 - u
	focus(true)
	blur.NearIntensity = 0.16 * u
	local cam = workspace.CurrentCamera
	-- weight: the gun arrives after your eyes do, and swings past a little before it settles
	local look = cam.CFrame.LookVector
	local yaw, pitch = math.atan2(-look.X, -look.Z), math.asin(math.clamp(look.Y, -1, 1))
	if lastYaw then
		side.v += math.clamp(((yaw - lastYaw + math.pi) % (math.pi * 2) - math.pi) / dt * 0.011, -0.16, 0.16) * heft
		high.v += math.clamp((pitch - lastPitch) / dt * -0.011, -0.16, 0.16) * heft
	end
	lastYaw, lastPitch = yaw, pitch
	local r = c:FindFirstChild("HumanoidRootPart")
	local v = r and r.AssemblyLinearVelocity or Vector3.zero
	-- a landing, a step down: the gun sinks and comes back
	land.v += math.clamp((v.Y - lastVy) * 0.02, -0.9, 0.9) * -heft * (math.abs(v.Y - lastVy) > 3 and 1 or 0)
	lastVy = v.Y
	local stiff = 1 / math.sqrt(heft)
	for _ = 1, 2 do
		local h = dt / 2
		run(back, 260, 23, h) run(climb, 210 * stiff, 19, h) run(tilt, 190, 17, h)
		run(side, 125 * stiff, 14, h) run(high, 125 * stiff, 14, h) run(land, 110, 13, h)
	end
	-- steps: over one foot, then over the other, lowest when a foot takes the weight (the phase of the legs, AnimationController)
	local walk = math.clamp(Vector3.new(v.X, 0, v.Z).Magnitude / 9, 0, 1.1)
	local p = (_G.STRIDE_PHASE or os.clock() * 1.1) * math.pi * 2
	local t = os.clock()
	local hold = _G.HOLDING_BREATH and 0.25 or 1
	local bx = math.sin(t * 0.9) * 0.0016 * hold + math.sin(p) * 0.0065 * walk * heft
	local by = math.sin(t * 1.35) * 0.0019 * hold - math.cos((p / (math.pi * 2) - 0.25) * math.pi * 4) * 0.0048 * walk * heft
	local kick = CFrame.new(0, 0, math.clamp(back.x, -0.04, 0.17)) * SHOULDER * CFrame.Angles(math.clamp(climb.x, -0.03, 0.11), math.clamp(side.x, -0.05, 0.05) * 0.4, 0) * SHOULDER:Inverse()
	local at = cam.CFrame
		* CFrame.new(math.clamp(side.x, -0.06, 0.06) + bx + 0.30 * low, math.clamp(high.x, -0.06, 0.06) + math.clamp(land.x, -0.09, 0.05) + by - 0.46 * low, -S.relief + 0.22 * low)
		* CFrame.Angles(-0.20 * low + math.clamp(high.x, -0.05, 0.05) * 0.5, 0.16 * low - math.clamp(side.x, -0.05, 0.05) * 0.8, math.clamp(tilt.x, -0.06, 0.06) - 0.30 * low + math.sin(p) * 0.004 * walk * heft)
		* kick
	if kind == "SCOPE" then -- it hangs on the glass: where the ring goes, the gun goes
		local pose = _G.SCOPE_POSE or Vector3.zero
		at = cam.CFrame
			* CFrame.new(pose.X * 2 * SCOPE_FOV * S.relief + 0.30 * low, pose.Y * 2 * SCOPE_FOV * S.relief + math.clamp(land.x, -0.05, 0.03) - 0.46 * low, -S.relief + 0.22 * low + math.clamp(back.x, -0.03, 0.10) * 0.7)
			* CFrame.Angles(-DIP * u - 0.20 * low, 0.16 * low, math.clamp(tilt.x, -0.06, 0.06) * 0.5 - 0.30 * low)
	end
	local T = at * CFrame.Angles(vm.pitch or 0, 0, 0) * CFrame.new(-vm.eye) * vm.handle.CFrame:Inverse()
	local eyeAt = cam.CFrame.Position
	local fore = {}
	for name, f in pairs(FORE) do
		local hand, arm = vm.lay[f.hand], vm.lay[name]
		if hand and arm then
			local g = f.hand == "RightHand" and hand.CFrame:PointToObjectSpace(vm.handle.Position) or Vector3.new(0, -hand.Size.Y * 0.5, 0) -- where it touches the gun
			local h = T * hand.CFrame * CFrame.new(g * (1 - SLIM))
			if f.hand == "RightHand" then h -= at.UpVector * (LOW[vm.gun:GetAttribute("WeaponId") or ""] or 0) end
			fore[f.hand] = h
			local wrist = h * Vector3.new(0, hand.Size.Y * 0.42 * SLIM, 0)
			local up = (cam.CFrame * f.elbow - wrist).Unit
			local right = h.RightVector - up * h.RightVector:Dot(up)
			if right.Magnitude < 0.15 then right = cam.CFrame.RightVector - up * cam.CFrame.RightVector:Dot(up) end
			fore[name] = CFrame.fromMatrix(wrist + up * (arm.Size.Y * 0.5 - 0.04), right.Unit, up)
		end
	end
	local parts, cfs = {}, {}
	local far = SCOPE_FOV / math.tan(math.rad(cam.FieldOfView) / 2)
	local base = at * CFrame.new(-vm.eye)
	for _, e in ipairs(vm.list) do
		if e[1].Parent then
			local cf = fore[e[3] or ""] and fore[e[3]] * e[4] or T * e[1].CFrame
			if e.grow then
				local rel = vm.handle.CFrame:ToObjectSpace(e[1].CFrame)
				cf = base * CFrame.new(e.pv + (rel.Position - e.pv) * e.grow) * rel.Rotation
			end
			parts[#parts + 1], cfs[#cfs + 1] = e[2], cf
			if e.rocket then e[2].LocalTransparencyModifier = e[1].Transparency >= 1 and 1 or 0 end
			if e[3] then -- never a hand or a sleeve over the eye
				local q, h = cf:PointToObjectSpace(eyeAt), e.size * 0.5
				local over = math.abs(q.X) < h.X + 0.1 and math.abs(q.Y) < h.Y + 0.1 and math.abs(q.Z) < h.Z + 0.1
				e[2].LocalTransparencyModifier = over and 1 or 0
			end
			if far then
				local q = cam.CFrame:ToObjectSpace(cf)
				local function pull(w) return Vector3.new(w.X, w.Y, w.Z * far) end
				local x, y, z = pull(q.RightVector), pull(q.UpVector), pull(-q.LookVector)
				local size = e.size * Vector3.new(x.Magnitude, y.Magnitude, z.Magnitude)
				local p0 = pull(q.Position)
				-- the longest side keeps its direction
				if size.Z >= size.X and size.Z >= size.Y then
					local b_ = z.Unit
					cfs[#cfs] = cam.CFrame * CFrame.fromMatrix(p0, (y - b_ * y:Dot(b_)).Unit:Cross(b_), (y - b_ * y:Dot(b_)).Unit, b_)
				elseif size.Y >= size.X then
					local u_ = y.Unit
					local r_ = (x - u_ * x:Dot(u_)).Unit
					cfs[#cfs] = cam.CFrame * CFrame.fromMatrix(p0, r_, u_, r_:Cross(u_))
				else
					local r_ = x.Unit
					local u_ = (y - r_ * y:Dot(r_)).Unit
					cfs[#cfs] = cam.CFrame * CFrame.fromMatrix(p0, r_, u_, r_:Cross(u_))
				end
				if (e[2].Size - size).Magnitude > 0.004 then e[2].Size = size end
			end
		end
	end
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	if kind == "SCOPE" then -- (the cross and where the round goes: ScopeView)
		_G.SIGHT_AIM = nil
		if gui.Enabled then gui.Enabled = false end
		return
	end
	-- the mark, as big as this glass lets you see it
	local lensAt = (at * CFrame.new(-vm.eye) * CFrame.new(vm.lensRel)).Position
	local depth = math.max(0.3, (lensAt - cam.CFrame.Position):Dot(look))
	local px = cam.ViewportSize.Y * vm.lensH / (2 * depth * SCOPE_FOV) * (S.share or 0)
	if kind == "IRON" then px = 7 end -- the tip of the front sight
	-- (Jan 1 2027) the mark shows where the barrel points: it jumps with the kick and comes back with it, and the round goes where the mark is
	-- (_G.SIGHT_AIM, WeaponController). The sway of walking and turning moves it only a little
	local half = math.tan(math.rad(cam.FieldOfView) / 2)
	local H = cam.ViewportSize.Y / 2
	local up = math.clamp(climb.x, -0.03, 0.11) + math.clamp(high.x, -0.05, 0.05) * 0.12
	local left = math.clamp(side.x, -0.05, 0.05) * 0.2
	if kind == "IRON" then up, left = up * 1.2, left * 1.2 end
	local mx, my = -math.tan(left) / SCOPE_FOV * H, -math.tan(up) / SCOPE_FOV * H -- where the picture of the gun points
	if vm.lens then -- never beside the glass
		local q = cam.CFrame:PointToObjectSpace(lensAt)
		local lx, ly = q.X / math.max(0.2, -q.Z) / SCOPE_FOV * H, -q.Y / math.max(0.2, -q.Z) / SCOPE_FOV * H
		local room = H * vm.lensH / (2 * depth * SCOPE_FOV) * 0.72
		mx, my = math.clamp(mx, lx - room, lx + room), math.clamp(my, ly - room, ly + room)
	end
	mark.Position = UDim2.new(0.5, mx, 0.5, my)
	_G.SIGHT_AIM = Vector2.new(math.atan(-my / H * half), math.atan(-mx / H * half))
	mark.ImageRectOffset = S.rect
	mark.ImageColor3 = kind == "IRON" and BONE or RED
	mark.Size = UDim2.fromOffset(px, px)
	mark.ImageTransparency = (kind == "IRON" and 0.25 or 0.08) + math.clamp(low * 5, 0, 0.92)
	gui.Enabled = u > 0.6
end)
player.CharacterRemoving:Connect(off)

-- (recoil 1) Jan 1 2027

-- (exclusive 1) Jan 1 2027

-- (scope 1) Jan 2 2027

-- (size 1) Jan 2 2027

-- (guns 5) Jan 2 2027

-- (guns 5b) Jan 2 2027

-- (ak12m 1) Jan 2 2027

-- (iron 2) Jan 2 2027
