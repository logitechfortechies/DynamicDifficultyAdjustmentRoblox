--!nocheck
-- WeaponJuice (LocalScript, StarterPlayerScripts, both places) - Nov 16 2026
-- The "feel" layer for guns, on top of WeaponController's muzzle flash + camera recoil:
--   * the gun itself kicks back and up on the grip and springs home (per class)
--   * moving parts: pistol Slide / SMG + rifle Bolt blow back, revolver Cylinder indexes,
--     the Hammer drops; WeldConstraints are swapped for Welds on the local copy so they can move
--   * brass ejected from the port, spinning, that lands and fades (not for revolvers)
--   * a hot tracer streak leaving the muzzle
--   * tiny FOV punch on kills (reads HitConfirm)
-- Hooks: wraps _G.OnWeaponShot (CrosshairController sets it) and never touches the controller.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

-- class -> { kick back (studs), kick up (deg), slide travel (fraction of part length), shells, bolt }
local CLASS = {
	pistol   = { back = 0.16, up = 10, roll = 2.5, travel = 0.28, shell = true,  settle = 14, snap = 60 },
	revolver = { back = 0.26, up = 16, roll = 4.0, travel = 0,    shell = false, settle = 11, snap = 50 },
	-- (Dec 11 2026) autos kick the gun a little harder: the camera now takes much less of the recoil
	smg      = { back = 0.09, up = 5.0, roll = 1.2, travel = 0.35, shell = true, settle = 20, snap = 90 },
	rifle    = { back = 0.11, up = 6.0, roll = 1.4, travel = 0.30, shell = true, settle = 18, snap = 80 },
	shotgun  = { back = 0.34, up = 13, roll = 3.0, travel = 0,    shell = false, settle = 10, snap = 45 },
	bolt     = { back = 0.30, up = 11, roll = 2.0, travel = 0,    shell = false, settle = 10, snap = 45 },
}
-- by weapon id first (Dec 11 2026): skin models are named after the skin (WS_Rifle_CedarStalker is
-- the bolt-action hunting rifle, not an assault rifle)
local CLASS_BY_ID = { Magnum44 = "revolver", Judge = "revolver", Shotgun = "shotgun", HuntingRifle = "bolt",
	SMG = "smg", M4 = "rifle", Handgun = "pistol", USP = "pistol" }
local function classOf(model, item)
	local id = item and (item.weaponId or item.id)
	if id and CLASS_BY_ID[id] then return CLASS_BY_ID[id] end
	local n = (model and model.Name or ""):lower()
	if n:find("magnum") or n:find("judge") or n:find("revolver") then return "revolver" end
	if n:find("shotgun") then return "shotgun" end
	if n:find("hunting") or n:find("bolt") then return "bolt" end
	if n:find("smg") then return "smg" end
	if n:find("m4") or n:find("rifle") or n:find("carbine") then return "rifle" end
	if item and item.pumpAction then return "shotgun" end
	return "pistol"
end

-- current weapon -------------------------------------------------------------
-- (Dec 11 2026) the grip lives in the hand (WeaponController / WeaponDisplayService); this used to
-- walk every descendant of the character (accessories, attachments...) every frame to find it
local function gripMotor()
	local char = player.Character
	if not char then return nil end
	local hand = char:FindFirstChild("Right Arm") or char:FindFirstChild("RightHand")
	local d = hand and hand:FindFirstChild("WeaponGrip")
	if d and d:IsA("Motor6D") and d.Part1 then return d end
	return nil
end
local function equippedItem()
	local slot = _G.EQUIPPED_WEAPON_SLOT
	local inv = _G.INVENTORY
	return slot and inv and inv[slot] or nil
end

-- moving parts: replace WeldConstraints with Welds we can drive (local copy only) ----------
-- (Dec 11 2026) a plain table, pruned below. As a weak table keyed by the model it forgot a gun
-- whenever Luau collected the model's wrapper object, and prepare() then ran again on the live gun:
-- a second set of Juice welds fought the first, so the slide / bolt stuttered.
local prepared = {}
local function prepare(model, handle)
	if prepared[model] then return prepared[model] end
	for m in pairs(prepared) do
		if not m.Parent then prepared[m] = nil end
	end
	local info = { welds = {} }
	for _, part in ipairs({ "Slide", "Bolt", "Cylinder", "Hammer", "Pump" }) do
		local p = model:FindFirstChild(part)
		if p and p:IsA("BasePart") and p ~= handle then
			for _, wc in ipairs(handle:GetChildren()) do
				if wc:IsA("WeldConstraint") and (wc.Part1 == p or wc.Part0 == p) then wc:Destroy() end
			end
			for _, wc in ipairs(p:GetChildren()) do
				if wc:IsA("WeldConstraint") then wc:Destroy() end
			end
			local w = Instance.new("Weld")
			w.Name = "Juice_" .. part
			w.Part0 = handle
			w.Part1 = p
			w.C0 = handle.CFrame:ToObjectSpace(p.CFrame)
			w.C1 = CFrame.new()
			w.Parent = handle
			info.welds[part] = { weld = w, rest = w.C0, size = p.Size }
		end
	end
	local port = model:FindFirstChild("Port") or model:FindFirstChild("Slide") or model:FindFirstChild("Bolt")
	info.portOffset = port and handle.CFrame:PointToObjectSpace(port.Position) + Vector3.new(-0.1, 0.12, 0) or Vector3.new(-0.12, 0.35, -0.2)
	local endPart = model:FindFirstChild("End")
	info.muzzle = endPart and handle.CFrame:PointToObjectSpace(endPart.Position) or Vector3.new(0, 0.4, -1)
	prepared[model] = info
	return info
end

-- spring state ---------------------------------------------------------------
local kickBack, kickUp, kickRoll = 0, 0, 0          -- current
local velBack, velUp, velRoll = 0, 0, 0
local slideT, cylT, hammerT = 0, 0, 0               -- 0..1 animations
local cylAngle, cylTarget = 0, 0
local pending = nil                                 -- one-frame token for shots
local activeMotor, activeInfo, activeClass

local function spring(x, v, k, c, dt)
	-- damped spring toward 0
	local a = -k * x - c * v
	v += a * dt
	x += v * dt
	return x, v
end

RunService.RenderStepped:Connect(function(dt)
	dt = math.min(dt, 1 / 30)
	local motor = gripMotor()
	if not motor then activeMotor = nil return end
	local handle = motor.Part1
	local model = handle.Parent
	if motor ~= activeMotor then
		activeMotor = motor
		activeInfo = prepare(model, handle)
		activeClass = CLASS[classOf(model, equippedItem())]
		kickBack, kickUp, kickRoll, velBack, velUp, velRoll = 0, 0, 0, 0, 0, 0
		slideT, hammerT, cylT = 0, 0, 0
	end
	local cls = activeClass
	kickBack, velBack = spring(kickBack, velBack, cls.snap * 6, cls.settle, dt)
	kickUp, velUp = spring(kickUp, velUp, cls.snap * 6, cls.settle, dt)
	kickRoll, velRoll = spring(kickRoll, velRoll, cls.snap * 6, cls.settle, dt)
	local t = CFrame.new(0, 0, kickBack) * CFrame.Angles(math.rad(kickUp), 0, math.rad(kickRoll))
	motor.C1 = t:Inverse()
	-- slide / bolt: snaps back fast, returns slower
	if slideT > 0 then
		slideT = math.max(0, slideT - dt / 0.11)
		local w = activeInfo.welds.Slide or activeInfo.welds.Bolt
		if w then
			local f = math.sin(slideT * math.pi)  -- 0 -> 1 -> 0
			w.weld.C0 = w.rest * CFrame.new(0, 0, w.size.Z * cls.travel * f)
		end
	end
	if hammerT > 0 then
		hammerT = math.max(0, hammerT - dt / 0.09)
		local w = activeInfo.welds.Hammer
		if w then
			local f = math.sin(hammerT * math.pi)
			w.weld.C0 = w.rest * CFrame.Angles(math.rad(-28 * f), 0, 0)
		end
	end
	local cw = activeInfo.welds.Cylinder
	if cw then
		cylAngle += (cylTarget - cylAngle) * math.min(1, dt * 18)
		cw.weld.C0 = cw.rest * CFrame.Angles(0, 0, math.rad(cylAngle))
	end
end)

-- brass ------------------------------------------------------------------------
local function ejectShell(handle, info, cls)
	local shell = Instance.new("Part")
	shell.Name = "Brass"
	shell.Size = cls == CLASS.shotgun and Vector3.new(0.12, 0.12, 0.28) or Vector3.new(0.06, 0.06, 0.16)
	shell.Shape = Enum.PartType.Cylinder
	shell.Material = Enum.Material.Metal
	shell.Color = cls == CLASS.shotgun and Color3.fromRGB(170, 40, 40) or Color3.fromRGB(200, 160, 80)
	shell.CanCollide = true
	shell.CanQuery = false
	shell.CanTouch = false
	shell.Massless = true
	shell.CastShadow = false
	local wp = handle.CFrame:PointToWorldSpace(info.portOffset)
	shell.CFrame = CFrame.new(wp) * CFrame.Angles(0, 0, math.rad(90)) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
	local right = -handle.CFrame.RightVector  -- the port is on the shooter's right (-X)
	shell.AssemblyLinearVelocity = right * (7 + math.random() * 4) + Vector3.new(0, 5 + math.random() * 3, 0) + handle.CFrame.LookVector * -2
	shell.AssemblyAngularVelocity = Vector3.new(math.random() * 40 - 20, math.random() * 40 - 20, math.random() * 40 - 20)
	shell.Parent = workspace
	Debris:AddItem(shell, 2.5)
	task.delay(1.9, function()
		if shell.Parent then TweenService:Create(shell, TweenInfo.new(0.5), { Transparency = 1 }):Play() end
	end)
end

-- tracer ----------------------------------------------------------------------
local function tracer(handle, info)
	local origin = handle.CFrame:PointToWorldSpace(info.muzzle)
	-- (Dec 11 2026) toward where the round landed (WeaponController: LAST_SHOT_END), not along the
	-- camera: the muzzle sits off to the side of the view, so the old streak never met the hit
	local target = _G.LAST_SHOT_END
	local toTarget = typeof(target) == "Vector3" and (target - origin) or nil
	local dir = (toTarget and toTarget.Magnitude > 1) and toTarget.Unit or camera.CFrame.LookVector
	local maxTravel = toTarget and math.min(55, toTarget.Magnitude - 10) or 55
	local streak = Instance.new("Part")
	streak.Anchored = true; streak.CanCollide = false; streak.CanQuery = false; streak.CanTouch = false
	streak.Material = Enum.Material.Neon
	streak.Color = Color3.fromRGB(255, 220, 150)
	streak.Transparency = 0.15
	streak.CastShadow = false
	streak.Size = Vector3.new(0.05, 0.05, 5)
	streak.Parent = workspace
	local travelled = 0
	local conn
	conn = RunService.Heartbeat:Connect(function(dt)
		travelled += 420 * dt
		streak.CFrame = CFrame.lookAt(origin + dir * (travelled + 2.5), origin + dir * (travelled + 10))
		streak.Transparency = math.min(1, 0.15 + travelled / 60)
		if travelled > maxTravel then conn:Disconnect(); streak:Destroy() end
	end)
end

-- the shot hook ----------------------------------------------------------------
local function onShot()
	local motor = gripMotor()
	if not motor then return end
	local handle = motor.Part1
	local info = prepared[handle.Parent] or prepare(handle.Parent, handle)
	local cls = activeClass or CLASS.pistol
	velBack += cls.back * 30
	velUp += cls.up * 30
	velRoll += (math.random() - 0.5) * cls.roll * 80
	if cls.travel > 0 then slideT = 1 end
	if info.welds.Hammer then hammerT = 1 end
	if info.welds.Cylinder then
		local chambers = (handle.Parent.Name:lower():find("judge")) and 5 or 6
		cylTarget += 360 / chambers
	end
	if cls.shell then ejectShell(handle, info, cls) end
	tracer(handle, info)
end

local ours
local function install()
	local prev = _G.OnWeaponShot
	if prev == ours then return end
	local chain = prev
	ours = function(...)
		if chain then pcall(chain, ...) end
		onShot()
	end
	_G.OnWeaponShot = ours
end
install()
task.spawn(function()
	while true do
		task.wait(1)
		install()   -- re-wrap if CrosshairController replaced it
	end
end)

-- pump / shotgun shells: eject on the pump sound instead of on the shot
player.CharacterAdded:Connect(function() activeMotor = nil end)

-- kill punch: HitConfirm kill -> a short FOV squeeze
local remotes = ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Remotes")
local hitConfirm = remotes:WaitForChild("HitConfirm", 30)
if hitConfirm then
	hitConfirm.OnClientEvent:Connect(function(data)
		if type(data) == "table" and data.kill and not _G.IS_ADS then   -- RECameraController owns the FOV while zoomed
			local base = camera.FieldOfView
			TweenService:Create(camera, TweenInfo.new(0.05, Enum.EasingStyle.Quad), { FieldOfView = base - 2.5 }):Play()
			task.delay(0.06, function()
				TweenService:Create(camera, TweenInfo.new(0.16, Enum.EasingStyle.Quad), { FieldOfView = base }):Play()
			end)
		end
	end)
end
