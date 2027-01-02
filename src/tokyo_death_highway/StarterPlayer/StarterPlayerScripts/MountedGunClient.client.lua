--!nocheck
-- MountedGunClient (client, match place) - Dec 11 2026
-- The client half of MountedGunService:
--   * poses every mounted gun near you: yaw / pitch motors follow the model's Aim_<mount>
--     attribute (smoothed), or, for your own gun, your aim straight away;
--   * when you sit in a mount's seat: the gun follows your crosshair at its traverse speed (sent to
--     the server 15 times a second), LMB fires, RMB zooms, your own weapon is put away
--     (_G.MOUNTED_GUN blocks it) and a gunner card shows heat and keys (RE UI kit, HudLayout);
--   * draws the shots for everyone from remote MountedGunFx: tracers, muzzle flash, sound, impacts.
-- (Dec 26 2026) turrets: several weapons on one mount (keys 1 2 3), a gunner's sight on RMB with the distance in it, a ring that shows where the
-- gun really points while the turret is still turning, loading times, the kick of a big gun, and roof guns that ride on a turret.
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
local Drive = require(Modules:WaitForChild("VehicleDrive"))
local VData = require(Modules:WaitForChild("VehicleData"))
local Cine = require(Modules:WaitForChild("Cine"))
local MK = require(Modules:WaitForChild("MenuKit"))
local function now() return workspace:GetServerTimeNow() end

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
local since = setmetatable({}, { __mode = "k" }) -- model -> when we first looked for its guns
-- (Dec 26 2026) parts can still be on their way (streaming): a gun that is not all here is looked for again, and one whose parts left and
-- came back is put together again. Before, one look too early left that gun dead for good.
local function mountsOf(m)
	local c = cache[m]
	if c ~= nil then
		local whole = true
		if not m:GetAttribute("Wreck") then
			for _, mt in pairs(c) do if not mt.yawMotor.Parent or not mt.yawMotor.Part1 or not mt.pitchMotor.Part1 or not mt.gun:IsDescendantOf(workspace) then whole = false break end end
		end
		if whole then return c end
		cache[m] = nil
	end
	since[m] = since[m] or os.clock()
	local late = os.clock() - since[m] > 25 -- by now it is not coming any more: use what there is
	local folder = m:FindFirstChild("Mounts")
	local ch = m:FindFirstChild("Chassis")
	local toVeh = ch and ch:GetAttribute("ChToVeh")
	if not folder or not ch or typeof(toVeh) ~= "CFrame" then return nil end -- not built yet: try again later
	c = {}
	for _, cfg in ipairs(folder:GetChildren()) do
		local guns = {}
		for _, id in ipairs(string.split(cfg:GetAttribute("Guns") or cfg:GetAttribute("Gun") or "", ",")) do if Data[id] then table.insert(guns, id) end end
		local d = Data[guns[1] or ""]
		local yawName = cfg:GetAttribute("Yaw")
		local pitchName = cfg:GetAttribute("Pitch") or yawName
		local ym = ch:FindFirstChild("Motor_" .. tostring(yawName))
		local pm = ch:FindFirstChild("Motor_" .. tostring(pitchName))
		if d and ym and pm and ym.Part1 and pm.Part1 then
			local split = pitchName ~= yawName
			local gun = pm.Part1
			local spinName = cfg:GetAttribute("Spin")
			local on = ym.Part1.Parent:GetAttribute("ParentPart")
			local mz = {}
			for _, id in ipairs(guns) do local n = Data[id].muzzle or "Muzzle" mz[id] = gun:FindFirstChild(n) or ym.Part1:FindFirstChild(n) end
			c[cfg.Name] = { cfg = cfg, name = cfg.Name, data = d, guns = guns, gun_ = guns[1], yawMotor = ym, pitchMotor = pm, split = split, gun = gun, on = on, yawName = yawName,
				centre = cfg:GetAttribute("YawCentre") or d.yawCentre or 0, model = m,
				traverse = cfg:GetAttribute("Traverse") or d.traverse or 90, elevate = cfg:GetAttribute("Elevate") or d.elevate or 60,
				low = cfg:GetAttribute("Low") or d.pitchMin or -10, high = cfg:GetAttribute("High") or d.pitchMax or 30,
				eye = ym.Part1:FindFirstChild("Eye_" .. cfg.Name),
				spinMotor = spinName and ch:FindFirstChild("Motor_" .. spinName), spinAngle = 0, spinRate = 0, recoil = 0,
				muzzles = mz, muzzle = mz[guns[1]], seatName = cfg:GetAttribute("Seat"), altName = cfg:GetAttribute("AltSeat"),
				yawPivot = on and ym.C0.Position or (toVeh:Inverse() * ym.C0).Position, pitchOff = split and pm.C0.Position or Vector3.zero,
				yaw = 0, pitch = 0 }
		end
	end
	for _, cfg in ipairs(folder:GetChildren()) do -- a part of it is not here yet: look again next frame
		local x = c[cfg.Name]
		local id1 = string.split(cfg:GetAttribute("Guns") or cfg:GetAttribute("Gun") or "", ",")[1]
		if not late then
			if not x and Data[id1] then return nil end
			if m:GetAttribute("Tracked") and (not x or not x.eye) then return nil end
			if x then for _, id in ipairs(x.guns) do if not x.muzzles[id] then return nil end end end
		end
	end
	for _, mt in pairs(c) do if mt.on then for _, o in pairs(c) do if o.yawName == mt.on then mt.parent = o end end end end
	cache[m] = c
	return c
end
-- which weapon it has out
local function weapon(mt)
	local n = mt.model:GetAttribute("Pick_" .. mt.name) or 1
	local id = mt.guns[n] or mt.guns[1]
	mt.gun_, mt.data, mt.muzzle, mt.pick = id, Data.round(id, mt.model:GetAttribute("Load_" .. mt.name) or 1), mt.muzzles[id], n
	mt.low, mt.high = mt.cfg:GetAttribute("Low") or mt.data.pitchMin or -10, mt.cfg:GetAttribute("High") or mt.data.pitchMax or 30
	return mt.data
end
local function baseFrame(mt)
	local f = vehFrame(mt.model)
	local p = mt.on and mt.parent
	if p then f = f * CFrame.new(p.yawPivot) * CFrame.Angles(0, R(p.yaw + p.centre), 0) end
	return f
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
		mt.recoil *= math.exp(-(dt or 0) * 5)
		mt.yawMotor.Transform = CFrame.Angles(0, yaw, 0)
		mt.pitchMotor.Transform = CFrame.Angles(R(mt.pitch), 0, 0) * CFrame.new(0, 0, mt.recoil > 0.004 and mt.recoil or 0)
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
local card, heatFill, heatText, rows

local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude

---------------------------------------------------------------------------- the gunner's sight, and the ring of the gun
local pg = player:WaitForChild("PlayerGui")
local function new(cls, p) local x = Instance.new(cls) for k, v in pairs(p) do if k ~= "Parent" then x[k] = v end end x.Parent = p.Parent return x end
local sg = new("ScreenGui", { Name = "TurretSight", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 11, Enabled = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = pg })
local INK, LINE = Color3.fromRGB(6, 6, 6), Color3.fromRGB(16, 18, 16)
local glassF = new("Frame", { Name = "Glass", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, Parent = sg })
local ringIm = new("ImageLabel", { BackgroundTransparency = 1, Image = "rbxassetid://123192354372903", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 2, Parent = glassF })
local wallL = new("Frame", { BackgroundColor3 = INK, BorderSizePixel = 0, ZIndex = 2, Parent = glassF })
local wallR = new("Frame", { BackgroundColor3 = INK, BorderSizePixel = 0, ZIndex = 2, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Parent = glassF })
local cross = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(10, 10), ZIndex = 3, Parent = glassF })
local function line(x, y, w, h) return new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, x, 0.5, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = LINE, BackgroundTransparency = 0.15, BorderSizePixel = 0, ZIndex = 3, Parent = cross }) end
local plain = {} -- the simple cross: for guns whose side has no picture
for _, q in ipairs({ { -150, 0, 220, 2 }, { 150, 0, 220, 2 }, { 0, 60, 2, 84 } }) do plain[#plain + 1] = line(q[1], q[2], q[3], q[4]) end
for i = 1, 5 do plain[#plain + 1] = line(-i * 44, 0, 2, i % 2 == 0 and 18 or 10) plain[#plain + 1] = line(i * 44, 0, 2, i % 2 == 0 and 18 or 10) end
local ret = new("ImageLabel", { Name = "Reticle", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), SizeConstraint = Enum.SizeConstraint.RelativeYY, ZIndex = 3, Parent = glassF })
local distT = H.text(glassF, "", { size = 24, color = Color3.fromRGB(226, 220, 202), font = H.oswald(Enum.FontWeight.Medium), h = 28 })
distT.AnchorPoint, distT.Position, distT.Size, distT.TextXAlignment, distT.ZIndex = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0.5, 118), UDim2.fromOffset(300, 28), Enum.TextXAlignment.Center, 4
new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.4, Parent = distT })
-- the ring: four short arcs made of corners
local ring = new("Frame", { Name = "Ring", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(30, 30), ZIndex = 5, Parent = sg })
new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = ring })
local ringS = new("UIStroke", { Color = C.BONE or C.TEXT, Thickness = 2, Transparency = 0.15, Parent = ring })
local dot = new("Frame", { BackgroundColor3 = C.BONE or C.TEXT, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(4, 4), ZIndex = 5, Parent = sg })
new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = dot })
new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.5, Parent = dot })
local function layoutGlass()
	local v = sg.AbsoluteSize
	local d = v.Y * 1.22
	ringIm.Size = UDim2.fromOffset(d, d)
	local w = math.max(0, (v.X - d) / 2 + 1)
	wallL.Size, wallR.Size = UDim2.new(0, w, 1, 0), UDim2.new(0, w, 1, 0)
end
layoutGlass()
sg:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutGlass)

local lookDist = nil
local ZOOMS = { 2.2, 4, 7 } -- [wheel] while looking through it
local zoomAt = 2
local hiddenParts = {}
local function hideOwn(m, on)
	for _, p in ipairs(hiddenParts) do if p.Parent then p.LocalTransparencyModifier = 0 end end
	table.clear(hiddenParts)
	if not on then return end
	for _, n in ipairs({ "TurretYaw", "TurretGun", "RoofYaw", "RoofGun" }) do
		local t = m:FindFirstChild(n)
		for _, p in ipairs(t and t:GetDescendants() or {}) do if p:IsA("MeshPart") then hiddenParts[#hiddenParts + 1] = p end end
	end
end
-- [T]: how far away is what you look at. The gun then holds high enough for the round to come down on it.
local ZERO = 110
local zero, measured = ZERO, nil
local function lift(d, dist) -- degrees above the line of sight
	if d.kind ~= "shell" and d.kind ~= "cannon" then return 0 end
	return D(math.asin(math.clamp(Data.DROP * dist / (d.speed * d.speed), 0, 0.5)) / 2)
end
_G.TLN_GunRange = function()
	if not lookDist then zero, measured = ZERO, nil return end
	zero, measured = math.clamp(lookDist, 30, 1200), os.clock()
	MK.sound(MK.SND.click, 0.35)
end
local function setZoom(on)
	if not mine then on = false end
	if on == zoomed then return end
	zoomed = on
	local eye = mine and mine.mt.eye
	if on and eye then
		glassF.Visible = true
		local vd = VData.any(mine.model)
		local pic = vd and VData.SIGHT and VData.SIGHT[vd.side]
		ret.Image, ret.Visible = pic or "", pic ~= nil
		for _, q in ipairs(plain) do q.Visible = pic == nil end
		hideOwn(mine.model, true)
		RunService:BindToRenderStep("TurretSight", Enum.RenderPriority.Camera.Value + 6, function()
			if not mine or not eye.Parent then return end
			local cam = workspace.CurrentCamera
			local dir = cam.CFrame.LookVector
			local from = eye.WorldPosition
			for _, p in ipairs(hiddenParts) do p.LocalTransparencyModifier = 1 end
			local z = VData.any(mine.model) and ZOOMS[zoomAt] or mine.mt.data.zoom or 4
			_G.GLASS_ZOOM, _G.SCOPE_VIEW = z, true
			cam.CFrame = CFrame.lookAt(from, from + dir)
			cam.FieldOfView = 70 / z
		end)
	else
		if glassF.Visible then
			glassF.Visible = false
			hideOwn(nil, false)
			RunService:UnbindFromRenderStep("TurretSight")
			_G.GLASS_ZOOM, _G.SCOPE_VIEW = nil, nil
			workspace.CurrentCamera.FieldOfView = Cine.fov()
		end
		Cine.zoom("mount", on and mine.mt.data.zoom or nil)
	end
end

local function setFiring(on)
	if not mine then on = false end
	if on == firing then return end
	firing = on
	if mine then remote:FireServer(mine.model, mine.mt.name, "fire", on) end
end

_G.TLN_GunSafe = function() setFiring(false) end
local Keybinds = require(Modules:WaitForChild("Keybinds"))
local Steel = require(Modules:WaitForChild("ArmourData"))
local THROUGH, MAYBE = Color3.fromRGB(122, 196, 92), C.AMBER -- the ring over an enemy: goes through, may go through, red = it will not
local function buildCard(mt)
	if card then card:Destroy() card = nil end
	if VData.any(mt.model) then return end -- VehicleCrew shows it
	local col = H.column("BottomLeft")
	card = H.card(col, -20, nil, "MountedGunCard")
	H.stack(card, 5)
	local many = #mt.guns > 1
	H.kicker(card, many and "GUNS" or (mt.data.label .. "  \u{00B7}  " .. (mt.data.yawLimit and "DOOR GUN" or "ROOF GUN")), 1)
	rows = {}
	if many then
		for i, id in ipairs(mt.guns) do
			local f = Instance.new("Frame")
			f.BackgroundTransparency, f.Size, f.LayoutOrder, f.Parent = 1, UDim2.new(1, 0, 0, 22), 1 + i, card
			local a = H.text(f, tostring(i) .. "   " .. Data[id].label, { size = 16, color = C.SOFT, font = H.oswald(Enum.FontWeight.Medium), h = 22 })
			local b_ = H.text(f, "", { size = 14, color = C.DIM, font = H.oswald(Enum.FontWeight.Medium), h = 22 })
			b_.TextXAlignment = Enum.TextXAlignment.Right
			rows[i] = { a = a, b = b_ }
		end
	end
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 16)
	row.LayoutOrder = 6
	row.Parent = card
	heatText = H.text(row, H.track("HEAT"), { size = 12, color = C.SOFT, font = H.oswald(Enum.FontWeight.Medium), h = 16 })
	local bar
	bar, heatFill = H.bar(card, 7, 4)
	local keys = Instance.new("Frame")
	keys.BackgroundTransparency = 1
	keys.Size = UDim2.new(1, 0, 0, 22)
	keys.LayoutOrder = 8
	keys.Parent = card
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Horizontal
	l.Padding = UDim.new(0, 12)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = keys
	H.keyHint(keys, "MouseButton1", "Fire", 18, 1)
	H.keyHint(keys, "MouseButton2", mt.eye and "Sight" or "Zoom", 18, 2)
	if not (mine and mine.seat.Name == "DriveSeat") then H.keyHint(keys, Keybinds.keyName("VehicleLeave"), "Get out", 18, 3) end -- the driver's card says it already
end

local function enter(model, mt, seat)
	mine = { model = model, mt = mt, seat = seat }
	_G.MOUNTED_GUN = mine
	if _G.EQUIPPED_WEAPON_SLOT and _G.UnequipWeapon then pcall(_G.UnequipWeapon) end
	local a = model:GetAttribute("Aim_" .. mt.name)
	aimYaw, aimPitch = typeof(a) == "Vector2" and a.X or 0, typeof(a) == "Vector2" and a.Y or 0
	mt.yaw, mt.pitch = aimYaw, aimPitch
	weapon(mt)
	buildCard(mt)
	sg.Enabled = mt.eye ~= nil or mt.name == "Wings"
end

local function leave()
	setFiring(false)
	setZoom(false)
	mine = nil
	sg.Enabled = false
	_G.MOUNTED_GUN = nil
	if card then card:Destroy() card = nil end
end

UIS.InputBegan:Connect(function(input, gp)
	if not mine then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		if _G.INVENTORY_OPEN or _G.MENU_OPEN or _G.OVERLAY_OPEN or _G.CURSOR_UNLOCKED then return end
		setFiring(true)
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		if _G.INVENTORY_OPEN or _G.MENU_OPEN or _G.OVERLAY_OPEN or _G.CURSOR_UNLOCKED or mine.mt.data.kind == "lob" then return end -- (rockets: RocketClient)
		setZoom(true)
	elseif not gp and not VData.any(mine.model) then -- (VehicleCrew has the keys of a vehicle with a crew)
		local n = ({ [Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3 })[input.KeyCode]
		if n and mine.mt.guns[n] and n ~= mine.mt.pick then
			setFiring(false)
			remote:FireServer(mine.model, mine.mt.name, "pick", n)
			mine.model:SetAttribute("Pick_" .. mine.mt.name, n) -- at once here; the server says the same a moment later
			MK.sound(MK.SND.click, 0.25)
		end
	end
end)
UIS.InputChanged:Connect(function(input)
	if zoomed and glassF.Visible and input.UserInputType == Enum.UserInputType.MouseWheel then zoomAt = math.clamp(zoomAt + (input.Position.Z > 0 and 1 or -1), 1, #ZOOMS) end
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
	for _, p in ipairs(Data.edges()) do ex[#ex + 1] = p end
	rp.FilterDescendantsInstances = ex
	local hit = workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * 900, rp)
	local target = hit and hit.Position or cam.CFrame.Position + cam.CFrame.LookVector * 900
	lookDist = hit and (hit.Position - cam.CFrame.Position).Magnitude or nil
	local frame = baseFrame(mt)
	local yawNow = R(mt.yaw + mt.centre)
	local origin = frame * (mt.yawPivot + CFrame.Angles(0, yawNow, 0):VectorToWorldSpace(mt.pitchOff))
	local v = frame:VectorToObjectSpace(target - origin)
	local yaw = D(math.atan2(-v.X, -v.Z)) - mt.centre
	local pitch = D(math.atan2(v.Y, math.sqrt(v.X * v.X + v.Z * v.Z)))
	yaw = wrap(yaw)
	pitch += lift(mt.data, zero) -- held high for the distance
	if mt.data.yawLimit then yaw = math.clamp(yaw, -mt.data.yawLimit, mt.data.yawLimit) end
	return yaw, math.clamp(pitch, mt.low, mt.high)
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
			if mt and seat.Name ~= mt.seatName then -- the driver shoots only while he is all alone in there (in a war too)
				for _, o in ipairs(mt and seat.Parent:GetChildren() or {}) do if o ~= seat and o.Occupant and VData.isCrew(VData.of(m), o.Name) then mt = nil break end end
			end
			if mt and not m:GetAttribute("Wreck") then want, wantMt, wantModel = seat, mt, m end
		end
	end
	if char and (char:GetAttribute("Downed") == true or (wantMt and wantMt.eye and _G.VEHICLE_BOARDING)) then want = nil end -- still climbing in
	-- a driver, or anybody else behind steel without a gun of his own: his hands are busy (the same flag as a gunner, marked "crew")
	local g = _G.MOUNTED_GUN
	if not want and seat and seat:GetAttribute("Closed") and seat.Parent and VData.of(seat.Parent.Parent) then
		if g == nil then
			_G.MOUNTED_GUN = { crew = true, model = seat.Parent.Parent }
			if _G.EQUIPPED_WEAPON_SLOT and _G.UnequipWeapon then pcall(_G.UnequipWeapon) end
		end
	elseif g and g.crew then _G.MOUNTED_GUN = nil end
	if want ~= (mine and mine.seat) then
		if mine then leave() end
		if want then enter(wantModel, wantMt, want) end
	elseif mine and wantMt and mine.mt ~= wantMt then
		wantMt.yaw, wantMt.pitch = mine.mt.yaw, mine.mt.pitch
		mine.mt = wantMt -- the same gun, its parts came back
	end
	if not mine then return end
	local mt, d = mine.mt, weapon(mine.mt)
	if d.kind == "lob" then ring.Visible, dot.Visible = false, false return end -- the server turns the tubes to the place you chose
	local ty, tp = desiredAim(mine.model, mt)
	local dy = wrap(ty - aimYaw)
	-- a turret is heavy: it gathers way and comes to rest, it does not snap
	local stiff = mine.model:GetAttribute("Mod_Turret") == 0 and 0.16 or 1 -- a hit in the ring: by hand from now on
	local trav = mt.traverse * stiff
	local maxY, maxP = trav * dt, mt.elevate * stiff * dt
	if mt.eye and mt.traverse < 100 then
		local want_ = math.clamp(dy * 5, -trav, trav)
		mt.rate = (mt.rate or 0) + math.clamp(want_ - (mt.rate or 0), -trav * 2.6 * dt, trav * 2.6 * dt)
		maxY = math.abs(mt.rate) * dt
		if mt.rate * dy < 0 then maxY = 0 end
	end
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
	local t_ = now()
	local ready = mine.model:GetAttribute("Ready_" .. mt.name) or 0
	if card then
		local heat = mine.model:GetAttribute("Heat_" .. mt.name) or 0
		local over = mine.model:GetAttribute("Overheat_" .. mt.name) == true
		if d.mag then
			local left = math.max(0, ready - t_)
			heatFill.Size = UDim2.fromScale(math.clamp(1 - left / d.reload, 0, 1), 1)
			heatFill.BackgroundColor3 = left > 0 and C.SOFT or C.AMBER
			heatText.Text = H.track(left > 0 and ("LOADING  %.1f"):format(left) or d.mag > 1 and ("READY  %d"):format(mine.model:GetAttribute("Rounds_" .. mt.name) or d.mag) or "READY")
			heatText.TextColor3 = left > 0 and C.SOFT or C.AMBER
		else
			heatFill.Size = UDim2.fromScale(math.clamp(heat, 0, 1), 1)
			heatFill.BackgroundColor3 = over and C.RED or (heat > 0.75 and C.RED:Lerp(C.AMBER, 0.4) or C.AMBER)
			heatText.Text = H.track(over and "TOO HOT. WAIT" or "HEAT")
			heatText.TextColor3 = over and C.RED or C.SOFT
			if over and firing then setFiring(false) end
		end
		for i, q in ipairs(rows or {}) do q.a.TextColor3 = i == mt.pick and (C.BONE or C.TEXT) or C.DIM end
	end
	-- the ring: where a round would land now
	if sg.Enabled then
		local cam = workspace.CurrentCamera
		local hidden = _G.INVENTORY_OPEN == true or _G.MENU_OPEN == true or _G.OVERLAY_OPEN == true or _G.CINE_CAM ~= nil
		ring.Visible, dot.Visible = not hidden, not hidden and not zoomed
		local mz = mt.muzzle
		if mz and not hidden then
			local f = baseFrame(mt) * CFrame.new(mt.yawPivot) * CFrame.Angles(0, R(mt.yaw + mt.centre), 0) * CFrame.new(mt.pitchOff) * CFrame.Angles(R(mt.pitch), 0, 0)
			local from = mz.WorldPosition
			local hit, at
			local way = f.LookVector
			if d.kind == "shell" or d.kind == "cannon" then -- along the way the round will really take
				local p, v = from, f.LookVector * d.speed
				for _ = 1, 26 do
					local nv = v - Vector3.new(0, Data.DROP * 0.05, 0)
					local go = (v + nv) / 2 * 0.05
					hit = workspace:Raycast(p, go, rp)
					if hit then at, way = hit.Position, go.Unit break end
					p, v = p + go, nv
				end
				at = at or p
			else
				hit = workspace:Raycast(from, f.LookVector * 1000, rp)
				at = hit and hit.Position or from + f.LookVector * 1000
			end
			local p, on = cam:WorldToViewportPoint(at)
			ring.Visible = on
			ring.Position = UDim2.fromOffset(p.X, p.Y)
			local off = (Vector2.new(p.X, p.Y) - cam.ViewportSize / 2).Magnitude
			local loaded = not d.mag or t_ >= ready
			local col
			local box = hit and hit.Instance.Parent
			local foe = box and box.Name == "Colliders" and box.Parent
			if foe and foe.Parent == vehicles and (d.pen or d.heat) and Steel.has(foe) and not foe:GetAttribute("Wreck") and (foe:GetAttribute("WarSide") == nil or foe:GetAttribute("WarSide") ~= player:GetAttribute("WarSide")) then
				local r = Steel.look(foe, hit.Instance, hit.Position, hit.Normal, way, d)
				local k = r and Steel.chance(r, d, foe)
				col = k == 1 and THROUGH or k == 0 and MAYBE or k == -1 and C.RED or nil
			end
			dot.BackgroundColor3 = col or C.BONE or C.TEXT
			ringS.Color = not loaded and C.DIM or col or off < 14 and C.AMBER or (C.BONE or C.TEXT)
			ring.Size = UDim2.fromOffset(loaded and 30 or 22, loaded and 30 or 22)
		end
		if measured and os.clock() - measured > 25 then zero, measured = ZERO, nil end
		if zoomed then
			distT.Text = (d.load and d.load .. "   " or "") .. (measured and ("%d m"):format(math.floor(zero * 0.28 + 0.5)) or d.kind and "[T] RANGE" or "")
			distT.TextColor3 = measured and C.AMBER or Color3.fromRGB(226, 220, 202)
		end
	end
end

---------------------------------------------------------------------------- posing everyone's guns
RunService.RenderStepped:Connect(function(dt)
	stepMine(dt)
	local cam = workspace.CurrentCamera.CFrame.Position
	for _, m in ipairs(vehicles:GetChildren()) do
		local ms = m:FindFirstChild("Mounts") and mountsOf(m)
		if ms and not m:GetAttribute("Wreck") and (vehFrame(m).Position - cam).Magnitude < 600 then
			for name, mt in pairs(ms) do
				weapon(mt)
				if not (mine and mine.mt == mt) or mt.data.kind == "lob" then
					local a = m:GetAttribute("Aim_" .. name)
					if typeof(a) == "Vector2" then
						local k = math.min(1, dt * 12)
						mt.yaw = wrap(mt.yaw + wrap(a.X - mt.yaw) * k)
						mt.pitch = mt.pitch + (a.Y - mt.pitch) * k
					end
				end
				pose(mt, dt)
				-- the turret motor
				if mt.eye and mt.traverse < 100 then
					local w = math.abs(wrap(mt.yaw - (mt.lastYaw or mt.yaw))) / math.max(dt, 1e-3)
					mt.lastYaw = mt.yaw
					mt.hum = (mt.hum or 0) + (math.clamp(w / mt.traverse, 0, 1) - (mt.hum or 0)) * math.min(1, dt * 8)
					if mt.hum > 0.06 and not mt.servo then
						local s = Instance.new("Sound")
						s.Name, s.SoundId, s.Looped, s.Volume = "TurretMotor", "rbxassetid://9125924586", true, 0
						s.RollOffMode, s.RollOffMinDistance, s.RollOffMaxDistance = Enum.RollOffMode.InverseTapered, 8, 90
						s.Parent = mt.yawMotor.Part1
						mt.servo = s
					end
					if mt.servo then
						if mt.hum > 0.06 then if not mt.servo.IsPlaying then mt.servo:Play() end mt.servo.Volume, mt.servo.PlaybackSpeed = mt.hum * 0.22, 0.42 + mt.hum * 0.14
						elseif mt.servo.IsPlaying then mt.servo:Stop() end
					end
				end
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
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, math.min(mt.data.flash, 6) * 0.5), NumberSequenceKeypoint.new(1, 0) })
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

local function tracer(from, to, speed, size)
	local tr = Instance.new("Part")
	quiet(tr)
	tr.Material = Enum.Material.Neon
	tr.Color = Color3.fromRGB(255, 196, 110)
	tr.Size = size or Vector3.new(0.18, 0.18, 6)
	local dir = (to - from)
	if dir.Magnitude < 1 then return end
	local z = tr.Size.Z / 2
	tr.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -z)
	tr.Parent = fxFolder
	local dur = math.clamp(dir.Magnitude / (speed or 900), 0.04, 1.4)
	TweenService:Create(tr, TweenInfo.new(dur, Enum.EasingStyle.Linear), { CFrame = CFrame.lookAt(to, to + dir.Unit) * CFrame.new(0, 0, z) }):Play()
	Debris:AddItem(tr, dur + 0.02)
end

-- a puff at a point: { texture, colour, size from -> to, life, speed, spread, count, light, drag }
local function puff(cf, tex, col, a, b_, life, sp, spread, n, light, drag, face)
	local p = Instance.new("Part")
	quiet(p)
	p.Transparency, p.Size, p.CFrame, p.Parent = 1, Vector3.one, cf, fxFolder
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/" .. tex .. ".dds"
	e.Color = ColorSequence.new(col)
	e.LightEmission, e.LightInfluence = light or 0, light and 0 or 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b_) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, light and 0.1 or 0.45), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime, e.Speed, e.SpreadAngle = NumberRange.new(life * 0.6, life), NumberRange.new(sp * 0.4, sp), Vector2.new(spread, spread)
	e.Rotation, e.RotSpeed, e.Drag, e.Rate = NumberRange.new(0, 360), NumberRange.new(-40, 40), drag or 4, 0
	e.EmissionDirection = face or Enum.NormalId.Front
	e.Parent = p
	e:Emit(n)
	Debris:AddItem(p, life + 0.5)
end
-- a big gun goes off: fire out of the muzzle, a cloud that rolls on, dust off the road under it, the barrel jumps back and the hull rocks
local function bigShot(mt, d, dir)
	local mz = mt.muzzles[mt.gun_] or mt.muzzle
	if not mz then return end
	local at = CFrame.lookAt(mz.WorldPosition, mz.WorldPosition + dir)
	puff(at, "fire_main", Color3.fromRGB(255, 214, 150), 3.4, 7.5, 0.16, 70, 9, 14, 1, 6)
	puff(at, "fire_main", Color3.fromRGB(255, 170, 90), 2, 4.5, 0.12, 36, 60, 8, 1, 6)
	puff(at, "smoke_main", Color3.fromRGB(150, 146, 138), 2.4, 13, 2.4, 60, 12, 16, nil, 5)
	puff(at, "smoke_main", Color3.fromRGB(120, 116, 110), 2, 9, 1.8, 26, 70, 10, nil, 5)
	local g = workspace:Raycast(at.Position, Vector3.new(0, -12, 0), rp)
	if g then puff(CFrame.new(g.Position + Vector3.new(0, 0.4, 0)), "smoke_main", Color3.fromRGB(150, 138, 118), 3, 15, 2.2, 34, 80, 16, nil, 5, Enum.NormalId.Top) end
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows, l.Parent = Color3.fromRGB(255, 190, 110), 46, 7, false, mz
	TweenService:Create(l, TweenInfo.new(0.22), { Brightness = 0 }):Play()
	Debris:AddItem(l, 0.3)
	mt.recoil = 1.15
	local inside = mt.model == (mine and mine.model)
	local far = (at.Position - workspace.CurrentCamera.CFrame.Position).Magnitude
	if _G.TriggerCameraShake and far < 160 then _G.TriggerCameraShake((inside and 1.5 or 1.2) * (1 - far / 180), 0.32) end
	if mt.model:GetAttribute("Driver") == player.UserId then Drive.kick(Drive.info(mt.model), dir, d.kick or 4) end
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
	if type(d) ~= "table" or typeof(d.v) ~= "Instance" or d.smoke or d.spot then return end
	local ms = mountsOf(d.v)
	local mt = ms and ms[d.m]
	if not mt then return end
	local W = Data[d.g or mt.gun_] or mt.data
	local cam = workspace.CurrentCamera.CFrame.Position
	if (vehFrame(d.v).Position - cam).Magnitude > 1200 then return end
	local mz = mt.muzzles[d.g or mt.gun_] or mt.muzzle
	if d.land then -- it hit something
		if d.k == 0 then return end
		local big = W.kind ~= "cannon" or W.rocket
		if not big then
			local cf = CFrame.lookAt(d.land, d.land + d.n)
			puff(cf, "fire_main", Color3.fromRGB(255, 196, 120), 1.6, 3.8, 0.13, 16, 70, 5, 0.6)
			puff(cf, "smoke_main", Color3.fromRGB(96, 90, 82), 1.8, 7.5, 1.3, 18, 60, 8)
			puff(cf, "smoke_main", Color3.fromRGB(150, 140, 124), 1.2, 5, 0.9, 30, 24, 7)
			impact(d.land, d.k == 2 and 2 or 1)
		end
		return
	end
	if d.fly then
		if not mz then return end
		W = Data.round(d.g, d.l or 1)
		local was = mt.data
		mt.gun_, mt.data = d.g or mt.gun_, W
		shotSound(mt, mz.WorldPosition)
		if W.kind == "shell" or W.kind == "lob" and not W.rocket then bigShot(mt, W, d.fly.Unit)
		else
			local kit = flashKit(mt)
			local fl, sm, li = mz:FindFirstChild("Flash"), mz:FindFirstChild("Smoke"), mz:FindFirstChild("FlashLight")
			if kit then fl:Emit(4) sm:Emit(3) li.Brightness = 5 task.delay(0.04, function() if li.Parent then li.Brightness = 0 end end) end
			mt.recoil = math.max(mt.recoil, 0.32)
			if d.v:GetAttribute("Driver") == player.UserId then Drive.kick(Drive.info(d.v), d.fly.Unit, W.kick or 0.3) end
			if mine and mine.mt == mt and _G.TriggerCameraShake then _G.TriggerCameraShake(0.4, 0.05) end
		end
		mt.data = was
		-- the round itself, drawn along the same curve the server flies it
		local tr = Instance.new("Part")
		quiet(tr)
		tr.Material, tr.Color, tr.Size = Enum.Material.Neon, W.kind == "shell" and Color3.fromRGB(255, 176, 96) or Color3.fromRGB(255, 196, 110), W.kind == "shell" and Vector3.new(0.3, 0.3, 9) or Vector3.new(0.16, 0.16, 6)
		if W.rocket or d.drop then
			tr.Material, tr.Color, tr.Size = Enum.Material.Metal, Color3.fromRGB(62, 64, 54), d.drop and not W.rocket and Vector3.new(0.75, 0.75, 9) or Vector3.new(0.32, 0.32, 5)
			local a = Instance.new("Attachment")
			a.Position, a.Orientation, a.Parent = Vector3.new(0, 0, tr.Size.Z / 2 + 0.1), Vector3.new(0, 180, 0), tr
			for _, k in ipairs({ { "fire_main", Color3.fromRGB(255, 208, 140), 0.9, 0.09, 0.8, 120 }, { "smoke_main", Color3.fromRGB(196, 194, 188), 1.1, 0.9, 0, 70 } }) do
				local e = Instance.new("ParticleEmitter")
				e.Texture, e.Color, e.LightEmission, e.LightInfluence = "rbxasset://textures/particles/" .. k[1] .. ".dds", ColorSequence.new(k[2]), k[5], 1 - k[5]
				e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, k[3]), NumberSequenceKeypoint.new(1, k[3] * 2.6) })
				e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
				e.Lifetime, e.Rate, e.Speed, e.Rotation = NumberRange.new(k[4] * 0.7, k[4]), k[6], NumberRange.new(0, 2), NumberRange.new(0, 360)
				e.EmissionDirection, e.Parent = Enum.NormalId.Front, a
			end
		end
		tr.Parent = fxFolder
		local p, v, t0 = d.from or mz.WorldPosition, d.fly, os.clock()
		local ex = RaycastParams.new()
		ex.FilterType, ex.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { d.v, fxFolder, player.Character, table.unpack(Data.edges()) }
		local con
		con = RunService.RenderStepped:Connect(function(dt)
			dt = math.min(dt, 0.1)
			local nv = v - Vector3.new(0, (d.drop or Data.DROP) * dt, 0)
			local go = (v + nv) / 2 * dt
			local hit = workspace:Raycast(p, go, ex)
			tr.CFrame = CFrame.lookAt(p, p + go) * CFrame.new(0, 0, -tr.Size.Z / 2)
			p, v = p + go, nv
			if hit or os.clock() - t0 > (d.life or W.rocket and 3 or 2.2) or not tr.Parent then
				con:Disconnect()
				if (W.rocket or d.drop) and tr.Parent then -- the smoke stays in the air
					tr.Transparency, tr.Anchored = 1, true
					for _, e in ipairs(tr:GetDescendants()) do if e:IsA("ParticleEmitter") then e.Enabled = false end end
					Debris:AddItem(tr, 1)
				else tr:Destroy() end
			end
		end)
		Debris:AddItem(tr, d.life and d.life + 1.4 or W.rocket and 4.2 or 2.4)
		return
	end
	if d.shell or d.launch then
		if not mz then return end
		local was = mt.data
		mt.gun_, mt.data = d.g or mt.gun_, W
		shotSound(mt, mz.WorldPosition)
		if d.shell then
			bigShot(mt, W, d.dir)
			tracer(mz.WorldPosition, d.shell, W.speed, Vector3.new(0.34, 0.34, 10))
		else -- the missile itself is a part of the server; here the flash and the smoke behind the launcher
			local at = CFrame.lookAt(d.from or mz.WorldPosition, (d.from or mz.WorldPosition) + d.dir)
			puff(at, "smoke_main", Color3.fromRGB(196, 194, 188), 2, 9, 1.8, 24, 30, 14)
			puff(at * CFrame.new(0, 0, 9) * CFrame.Angles(0, math.pi, 0), "smoke_main", Color3.fromRGB(196, 194, 188), 2, 11, 2, 40, 22, 16)
			puff(at * CFrame.new(0, 0, 9) * CFrame.Angles(0, math.pi, 0), "fire_main", Color3.fromRGB(255, 200, 130), 1.4, 3, 0.2, 34, 16, 8, 1)
			if mine and mine.mt == mt and _G.TriggerCameraShake then _G.TriggerCameraShake(0.5, 0.2) end
		end
		mt.data = was
		return
	end
	if type(d.h) ~= "table" then return end
	mt.data = W
	mt.muzzle = mz
	local kit = flashKit(mt)
	local gap = 1 / W.rate
	for i, pos in ipairs(d.h) do
		task.delay((i - 1) * gap, function()
			if not mz or not mz.Parent then return end
			local from = mz.WorldPosition
			if kit then
				local fl, sm, li = mz:FindFirstChild("Flash"), mz:FindFirstChild("Smoke"), mz:FindFirstChild("FlashLight")
				if fl then fl:Emit(W.kind == "cannon" and 4 or 2) end
				if sm and (W.kind == "cannon" or math.random() < 0.5) then sm:Emit(W.kind == "cannon" and 3 or 1) end
				if li then
					li.Brightness = 5
					task.delay(0.04, function() if li.Parent then li.Brightness = 0 end end)
				end
			end
			if i % (W.tracerEvery or 2) == 1 or W.tracerEvery == 1 then tracer(from, pos, W.kind == "cannon" and 700 or 900) end
			if W.rate <= 12 or i % 3 == 1 then local was = mt.data mt.data = W shotSound(mt, from) mt.data = was end
			local k = d.k and d.k[i] or 0
			if k ~= 0 and (W.rate <= 12 or i % 2 == 1) then impact(pos, k == 3 and 1 or k) end
			if W.kind == "cannon" then
				mt.recoil = math.max(mt.recoil, 0.32)
				if k ~= 0 then
					puff(CFrame.new(pos), "fire_main", Color3.fromRGB(255, 200, 120), 1.4, 3.4, 0.14, 14, 180, 5, 1)
					puff(CFrame.new(pos), "smoke_main", Color3.fromRGB(104, 98, 90), 1.6, 6, 1.1, 12, 180, 6)
				end
				if d.v:GetAttribute("Driver") == player.UserId then Drive.kick(Drive.info(d.v), (pos - from).Unit, W.kick or 0.3) end
			end
			if mine and mine.mt == mt and _G.TriggerCameraShake then _G.TriggerCameraShake(W.kind == "cannon" and 0.4 or 0.25, 0.05) end
		end)
	end
end)

player.CharacterRemoving:Connect(function() if mine then leave() end end)

-- (cam 1) Dec 24 2026 (tanks 1) Dec 26 2026
