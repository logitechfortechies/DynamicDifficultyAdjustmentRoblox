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
	HOLO = { rect = Vector2.new(0, 0), share = 0.80, relief = 0.82 },
	RDS = { rect = Vector2.new(512, 0), share = 0.13, relief = 0.74 },
	IRON = { rect = Vector2.new(512, 0), relief = 0 },
}
-- where the eye is behind the iron sights: height over the Handle, how far back (studs). The WAR's guns; WeaponController asks for this list too
local IRON = {
	AK12 = { 0.776, 0.36 }, Type20 = { 0.797, 0.38 }, M4 = { 0.817, 0.39 }, QBZ191 = { 0.793, 0.38 }, STV215 = { 0.793, 0.34 },
	M249 = { 0.737, 0.40 }, PKP = { 0.822, 0.9 }, PP19 = { 0.632, 0.35 }, SMG = { 0.725, 0.8 }, USP = { 0.575, 1.2 }, Handgun = { 0.602, 1.2 },
	Shotgun = { 0.29, 1.0 }, Judge = { 0.42, 1.15 }, Magnum44 = { 0.80, 1.2 }, ASVAL = { 0.80, 0.4 },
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
local function heldGun(c, iron)
	for _, m in ipairs(c:GetChildren()) do
		if m:IsA("Model") and m:GetAttribute("_TLNWeaponModel") and m:GetAttribute("Stowed") ~= true and m:FindFirstChild("Handle") and (iron and IRON[m:GetAttribute("WeaponId") or ""] or not iron and m:FindFirstChild("AttEye")) then return m end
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
		if d:IsA("BasePart") and d.Transparency < 1 and (kind == "IRON" or d.Name ~= "Sights") then -- (under another sight the iron ones are folded down)
			local p = copy(d, model)
			if d.Name == "Sights" then p.Transparency = 0.34 end -- so close to the eye it is only a blur
			if d.Name:find("Lens") then -- you look through it
				p.Material, p.Transparency, p.Reflectance, p.Color = Enum.Material.SmoothPlastic, 0.93, 0, Color3.fromRGB(120, 140, 150)
				if d.Name == kind .. "Lens" then lens = d end
			end
			list[#list + 1] = { d, p }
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
		vm.eye = Vector3.new(m and handle.CFrame:PointToObjectSpace(m.Position).X or 0, e[1], e[2])
	else vm.eye = handle.CFrame:PointToObjectSpace(gun.AttEye.Position) end
	vm.lensRel = lens and handle.CFrame:PointToObjectSpace(lens.Position) or vm.eye
	vm.lensH = lens and math.min(lens.Size.X, lens.Size.Y) or 0.22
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
	climb.v += 1.05 * power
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
	_G.SIGHT_VIEW = nil
	if gui.Enabled then gui.Enabled = false end
	if vm then drop() focus(false) end
	lastYaw = nil
end
RunService:BindToRenderStep("SightView", Enum.RenderPriority.Camera.Value + 6, function(dt)
	dt = math.min(dt, 1 / 20)
	local kind = _G.WEAPON_SIGHT or vm and vm.kind
	local S = kind and SIGHT[kind]
	local a = tonumber(_G.EYE_ALPHA) or 0 -- how far the camera is in your eye (RECameraController), on the way up and on the way down
	local c = player.Character
	local on = S ~= nil and c ~= nil and a > 0.42 and _G.WEAPON_SCOPE ~= true and _G.FORCE_MOUSE_DEFAULT ~= true and _G.INVENTORY_OPEN ~= true
	local gun = on and heldGun(c, kind == "IRON")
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
	local T = at * CFrame.new(-vm.eye) * vm.handle.CFrame:Inverse()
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
	for _, e in ipairs(vm.list) do
		if e[1].Parent then
			local cf = fore[e[3] or ""] and fore[e[3]] * e[4] or T * e[1].CFrame
			parts[#parts + 1], cfs[#cfs + 1] = e[2], cf
			if e[3] then -- never a hand or a sleeve over the eye
				local q, h = cf:PointToObjectSpace(eyeAt), e[2].Size * 0.5
				local over = math.abs(q.X) < h.X + 0.1 and math.abs(q.Y) < h.Y + 0.1 and math.abs(q.Z) < h.Z + 0.1
				e[2].LocalTransparencyModifier = over and 1 or 0
			end
		end
	end
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	-- the mark, as big as this glass lets you see it
	local lensAt = (at * CFrame.new(-vm.eye) * CFrame.new(vm.lensRel)).Position
	local depth = math.max(0.3, (lensAt - cam.CFrame.Position):Dot(look))
	local px = cam.ViewportSize.Y * vm.lensH / (2 * depth * math.tan(math.rad(cam.FieldOfView) / 2)) * (S.share or 0)
	if kind == "IRON" then px = 7 end -- the tip of the front sight
	mark.ImageRectOffset = S.rect
	mark.ImageColor3 = kind == "IRON" and BONE or RED
	mark.Size = UDim2.fromOffset(px, px)
	mark.ImageTransparency = (kind == "IRON" and 0.25 or 0.08) + math.clamp(low * 5, 0, 0.92)
	gui.Enabled = u > 0.6
end)
player.CharacterRemoving:Connect(off)
