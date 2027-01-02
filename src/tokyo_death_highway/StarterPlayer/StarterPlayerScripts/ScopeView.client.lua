-- ScopeView (client, Dec 24 2026): what you see through a real scope. Aiming with a scoped gun (_G.WEAPON_SCOPE, set by
-- WeaponController) puts your eye behind the glass: the rubber eyepiece and the tube wall round the picture, the scope's own
-- reticle, a black crescent that slides in when the gun moves or kicks (you only see a full picture when your eye is in
-- line), and marks that light up dull red in the dark. Which reticle: the gun's `reticle` field ("pso" | "mil" | "lpvo").
-- RECameraController puts the camera in your eye while a scoped gun is aimed (first person: your body and gun step out of
-- the way). CrosshairController hides its bars while _G.SCOPE_VIEW is true.
local Players, RunService, Lighting = game:GetService("Players"), game:GetService("RunService"), game:GetService("Lighting")
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local function id(n) return "rbxassetid://" .. n end
local RING, SHADOW = id(114910502268231), id(119405142421317)
local RETICLES = {
	pso = { lines = id(109753941849116), dot = id(88632673098822), size = 1 }, -- (Jan 2 2027) heavier lines: the glass is small now
	mil = { lines = id(139179818725333), dot = id(133239501382999), size = 1 },
	pgo = { lines = id(88318760162827), dot = id(100294304890394), size = 1 }, -- the rocket's ladder: 1, 2, 3 = how far, in hundreds
	lpvo = { lines = id(92114805393017), dot = id(118627574923273), size = 1 },
}
local INK, LIT = Color3.fromRGB(8, 8, 9), Color3.fromRGB(176, 44, 26)
local old = pg:FindFirstChild("ScopeViewGui")
if old then old:Destroy() end
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset, gui.DisplayOrder, gui.Enabled = "ScopeViewGui", false, true, 9, false
gui.Parent = pg
local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local MID = Vector2.new(0.5, 0.5)
-- the picture: a square a little taller than the screen's height share of the glass (the glass is 0.8 of the ring image)
local eye = new("Frame", { Name = "Eye", AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.46, 0.46), BackgroundTransparency = 1, ZIndex = 2 }, gui)
new("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height, AspectType = Enum.AspectType.ScaleWithParentSize }, eye)
local full = { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5) }
local function image(name, img, z, parent)
	local o = new("ImageLabel", full, parent or eye)
	o.Name, o.Image, o.ZIndex = name, img, z
	return o
end
local marks = image("Marks", "", 3)
local dot = image("Dot", "", 4)
local glass = new("CanvasGroup", { Name = "Glass", Size = UDim2.fromScale(0.84, 0.84), AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, ZIndex = 5 }, eye)
new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, glass)
local shade = image("Shadow", SHADOW, 5)
glass.Visible = false
local ring = image("Ring", RING, 6)
-- everything outside the eyepiece
local walls = {}
for i = 1, 4 do walls[i] = new("Frame", { Name = "Wall" .. i, BackgroundColor3 = Color3.fromRGB(6, 6, 6), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 1, Visible = false }, gui) end
local function layoutWalls()
	local v, p, s = gui.AbsoluteSize, eye.AbsolutePosition - gui.AbsolutePosition, eye.AbsoluteSize
	local x0, x1, y0, y1 = math.floor(p.X) + 1, math.ceil(p.X + s.X) - 1, math.floor(p.Y) + 1, math.ceil(p.Y + s.Y) - 1
	walls[1].Position, walls[1].Size = UDim2.fromOffset(0, 0), UDim2.fromOffset(math.max(0, x0), v.Y)
	walls[2].Position, walls[2].Size = UDim2.fromOffset(x1, 0), UDim2.fromOffset(math.max(0, v.X - x1), v.Y)
	walls[3].Position, walls[3].Size = UDim2.fromOffset(x0, 0), UDim2.fromOffset(x1 - x0, math.max(0, y0))
	walls[4].Position, walls[4].Size = UDim2.fromOffset(x0, y1), UDim2.fromOffset(x1 - x0, math.max(0, v.Y - y1))
end

task.spawn(function() pcall(function() game:GetService("ContentProvider"):PreloadAsync({ ring, shade, marks }) end) end) -- there the first time you aim
local shown, open_, kick, kickV = nil, 0, 0, 0
local offX, offY, velX, velY = 0, 0, 0, 0
local lastLook, lit = nil, 0
-- the shot: the tube jumps back at you, the picture blacks out at one side, then settles
_G.SCOPE_KICK = function(power)
	kickV += 5.5 * (tonumber(power) or 1)
	velY -= 1.7 * (tonumber(power) or 1)
	velX += (math.random() - 0.5) * 1.3
end
-- the glass is all you see: the HUD steps aside, only the ammo stays
local HIDE = { "SpellHud", "SquadHud", "CampaignHud", "MeleeHud", "TLN_Hud", "ExtractionSignals", "LobbyGui", "WeaponAbility", "ProgressHud", "WalletHud", "HighwayHud", "ParryKeyHint", "HealGui", "OverseerHudGui" }
local hidden, ammoOrder = {}, nil
local function hud(off)
	if off then
		for _, n in ipairs(HIDE) do
			local g = pg:FindFirstChild(n)
			if g and g:IsA("ScreenGui") and g.Enabled then hidden[g] = true g.Enabled = false end
		end
		local w = pg:FindFirstChild("WeaponHUD")
		if w and not ammoOrder then ammoOrder = w.DisplayOrder w.DisplayOrder = 12 end
	else
		for g in pairs(hidden) do if g.Parent then g.Enabled = true end end
		table.clear(hidden)
		local w = pg:FindFirstChild("WeaponHUD")
		if w and ammoOrder then w.DisplayOrder = ammoOrder end
		ammoOrder = nil
	end
end
local function dark()
	local t = Lighting.ClockTime
	return (t < 5.6 or t > 18.4 or Lighting.Brightness < 1) and 1 or 0
end
RunService:BindToRenderStep("ScopeView", Enum.RenderPriority.Camera.Value + 5, function(dt)
	dt = math.min(dt, 1 / 20)
	local a = tonumber(_G.EYE_ALPHA) or 0 -- the eye reaches the glass when the gun is up (WeaponFeel: a long rifle takes longer)
	local on = _G.WEAPON_SCOPE == true and a > 0.72 and _G.FORCE_MOUSE_DEFAULT ~= true and _G.INVENTORY_OPEN ~= true and _G.CURSOR_UNLOCKED ~= true
	_G.SCOPE_VIEW = on
	if not on then
		if gui.Enabled then gui.Enabled = false hud(false) end
		open_, lastLook, _G.SCOPE_AIM = 0, nil, nil
		return
	end
	local want = RETICLES[_G.WEAPON_RETICLE or "mil"] or RETICLES.mil
	if shown ~= want then
		shown = want
		marks.Image = want.lines
		dot.Image = want.dot or ""
		dot.Visible = want.dot ~= nil
	end
	gui.Enabled = true
	open_ += ((_G.IS_ADS == true and 1 or 0) - open_) * math.min(1, dt * (_G.IS_ADS == true and 9 or 16))
	local cam = workspace.CurrentCamera
	-- how fast the glass is being swung: the eye lags behind the tube
	local look = cam.CFrame.LookVector
	local yaw, pitch = math.atan2(-look.X, -look.Z), math.asin(math.clamp(look.Y, -1, 1))
	if lastLook then
		local dy = (yaw - lastLook.X + math.pi) % (math.pi * 2) - math.pi
		velX += math.clamp(dy / dt * 0.05, -0.6, 0.6)
		velY += math.clamp((pitch - lastLook.Y) / dt * 0.05, -0.6, 0.6)
	end
	lastLook = Vector2.new(yaw, pitch)
	local steps = 2
	for _ = 1, steps do
		local h = dt / steps
		velX += (-95 * offX - 13 * velX) * h; offX += velX * h
		velY += (-95 * offY - 13 * velY) * h; offY += velY * h
		kickV += (-150 * kick - 17 * kickV) * h; kick += kickV * h
	end
	local t = os.clock()
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local walk = hrp and math.clamp(Vector3.new(hrp.AssemblyLinearVelocity.X, 0, hrp.AssemblyLinearVelocity.Z).Magnitude / 9, 0, 1) or 0
	local bx = math.sin(t * 0.9) * 0.010 + math.sin(t * 7.4) * 0.026 * walk
	local by = math.sin(t * 1.35) * 0.012 + math.abs(math.sin(t * 7.4)) * 0.022 * walk
	local ox, oy = math.clamp(offX + bx, -0.34, 0.34), math.clamp(offY + by, -0.34, 0.34)
	-- coming up to the eye: the tube is far away (small hole), then opens to a full picture
	local far = (1 - open_)
	shade.Position = UDim2.fromScale(0.5 + ox * 0.14, 0.5 + oy * 0.14)
	local hole = 1 - far * 0.12 - math.clamp(kick, -0.1, 0.45) * 0.24
	shade.Size = UDim2.fromScale(hole, hole)
	local wide = 0.46 + math.clamp(kick, -0.12, 0.4) * 0.10 + far * 0.10
	eye.Size = UDim2.fromScale(wide, wide)
	-- (Jan 1 2027) the whole glass jumps with the shot, the cross with it, and the next round goes where the cross is (_G.SCOPE_AIM)
	local jump = math.clamp(kick, -0.06, 0.4) * 0.13
	eye.Position = UDim2.new(0.5, 0, 0.5 - jump, 0)
	_G.SCOPE_AIM = Vector2.new(math.atan(jump * 2 * math.tan(math.rad(cam.FieldOfView) / 2)), 0)
	_G.SCOPE_POSE = Vector3.new(-ox * 0.035 * wide, jump + oy * 0.035 * wide, kick) -- SightView: the gun hangs on the ring
	ring.Position = UDim2.fromScale(0.5 - ox * 0.035, 0.5 - oy * 0.035)
	ring.Rotation = 0
	lit += (dark() - lit) * math.min(1, dt * 3)
	marks.ImageColor3 = INK:Lerp(LIT, lit)
	marks.ImageTransparency = 0
	layoutWalls()
end)

-- (feel 1) Dec 26 2026

-- (recoil 1) Jan 1 2027

-- (small 1) Jan 1 2027

-- (round 1) Jan 1 2027

-- (ready 1) Jan 1 2027

-- (scope 1) Jan 2 2027

-- (guns 5) Jan 2 2027
