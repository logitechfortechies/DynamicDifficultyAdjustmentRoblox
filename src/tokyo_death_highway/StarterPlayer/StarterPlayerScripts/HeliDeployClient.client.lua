--!nocheck
-- HeliDeployClient (LocalScript, Yomikawa Ward match place only)
-- Cinematic Campaign Helicopter Deployment featuring the real Blender TLN_Kestrel (+ TLN_ESSS):
--   1. Low-altitude neon skyline fly-in with sweeping chase camera, letterbox bars & Operation Title Card
--   2. Flare & hover over a crimson LZ smoke flare as DoorL/DoorR slide wide open
--   3. Fast-rope insertion from the open cabin down onto Yomikawa's rain-slick street
--   4. Seamless camera handover back to player control while Kestrel 2 banks hard into the dark sky!
-- Press [SPACE] after 2.2s to skip cleanly at any time.

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService        = game:GetService("RunService")
local SoundService      = game:GetService("SoundService")
local TweenService      = game:GetService("TweenService")
local UserInputService  = game:GetService("UserInputService")

local HG = ReplicatedStorage:WaitForChild("HorrorGame", 20)
if not HG then return end
local Modules = HG:WaitForChild("Modules", 20)
local PlaceConfig = require(Modules:WaitForChild("PlaceConfig"))
if not PlaceConfig.isMatch() then return end

local MenuKit = require(Modules:WaitForChild("MenuKit"))
local Remotes = HG:WaitForChild("Remotes", 20)
local campEvent = Remotes:FindFirstChild("CampaignEvent") or Remotes:WaitForChild("CampaignEvent", 30)
local templates = HG:WaitForChild("Vehicles", 20)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local pg     = player:WaitForChild("PlayerGui")

local ROTOR_SOUND  = "rbxassetid://18630771616" -- verified from GunshipClient
local THUD_SOUND   = "rbxassetid://9114589313"  -- verified deep impact thud
local CHIME_SOUND  = "rbxassetid://131598496122789" -- verified cinematic sting

local C = MenuKit.C
local activeRun = nil

local function masterScale()
	local g = SoundService:FindFirstChild("TLN_Master")
	return (g and g:IsA("SoundGroup")) and g.Volume or 1
end

local function easeOutCubic(t)
	t = math.clamp(t, 0, 1)
	return 1 - (1 - t) ^ 3
end

local function easeInOutCubic(t)
	t = math.clamp(t, 0, 1)
	return t < 0.5 and (4 * t * t * t) or (1 - (-2 * t + 2) ^ 3 / 2)
end

local function easeInQuad(t)
	t = math.clamp(t, 0, 1)
	return t * t
end

local function trackText(s)
	local out = {}
	for _, cp in utf8.codes(tostring(s or "")) do table.insert(out, utf8.char(cp)) end
	return table.concat(out, "\u{2009}")
end

local function quietPart(p)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
end

local function groundAt(pos)
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	local excl = {}
	if player.Character then table.insert(excl, player.Character) end
	local fx = workspace:FindFirstChild("HeliDeployFX")
	if fx then table.insert(excl, fx) end
	rp.FilterDescendantsInstances = excl
	rp.RespectCanCollide = true
	local hit = workspace:Raycast(pos + Vector3.new(0, 14, 0), Vector3.new(0, -80, 0), rp)
	return hit and hit.Position or pos
end

-- Build local animated TLN_Kestrel (+ optional TLN_ESSS weapons pods for Ch3)
local function buildKestrelRig(parentFolder, armed)
	if not templates then return nil end
	local kSrc = templates:FindFirstChild("TLN_Kestrel")
	if not kSrc then return nil end
	local eSrc = nil -- the new hull has its own wings and rockets

	local m = Instance.new("Model")
	m.Name = "Kestrel2_Deploy"
	local r = {
		model = m,
		static = {}, staticRel = {},
		spin = {},
		doors = {},
		beacons = {},
		mainRotor = nil,
		disc = nil,
		searchCone = nil,
		soundPart = nil,
		rotorSound = nil,
	}

	local function addSrc(src)
		local c = src:Clone()
		local base = (c.PrimaryPart and c.PrimaryPart.CFrame) or CFrame.identity
		for _, n in ipairs({ "Chassis", "Colliders", "Seats", "Anchors" }) do
			local x = c:FindFirstChild(n)
			if x then x:Destroy() end
		end
		for _, d in ipairs(c:GetDescendants()) do
			if d:IsA("LuaSourceContainer") or d:IsA("JointInstance") or d:IsA("WeldConstraint") then
				d:Destroy()
			end
		end
		for _, child in ipairs(c:GetChildren()) do
			local kind = child:IsA("Model") and child:GetAttribute("Kind")
			if kind == "spin" then
				local pv = base:ToObjectSpace(child:GetPivot())
				local at = base * pv
				local g = {
					name = child.Name,
					parts = {}, rel = {},
					pivot = pv,
					axis = child:GetAttribute("Axis") or Vector3.yAxis,
					rate = (child.Name == "RotorTail") and 15.0 or 5.2,
				}
				for _, p in ipairs(child:GetDescendants()) do
					if p:IsA("BasePart") then
						quietPart(p)
						table.insert(g.parts, p)
						table.insert(g.rel, at:ToObjectSpace(p.CFrame))
					end
				end
				table.insert(r.spin, g)
				if child.Name == "RotorMain" then r.mainRotor = g end
			elseif kind == "slide" then
				local travel = child:GetAttribute("Travel")
				if typeof(travel) ~= "Vector3" then travel = Vector3.new(0, 0, 7.8) end
				local dg = { name = child.Name, parts = {}, rel = {}, travel = travel }
				for _, p in ipairs(child:GetDescendants()) do
					if p:IsA("BasePart") then
						quietPart(p)
						table.insert(dg.parts, p)
						table.insert(dg.rel, base:ToObjectSpace(p.CFrame))
					end
				end
				table.insert(r.doors, dg)
			else
				for _, p in ipairs(child:IsA("BasePart") and { child } or child:GetDescendants()) do
					if p:IsA("BasePart") then
						quietPart(p)
						table.insert(r.static, p)
						table.insert(r.staticRel, base:ToObjectSpace(p.CFrame))
						if p.Name == "BeaconTop" or p.Name == "BeaconLow" then
							p.Material = Enum.Material.Neon
							p.Color = Color3.fromRGB(255, 36, 32)
							table.insert(r.beacons, p)
						elseif p.Name == "Dome1" or p.Name == "Dome2" or p.Name == "Dome3" then
							p.Material = Enum.Material.Neon
							p.Color = Color3.fromRGB(255, 68, 42)
							if p.Name == "Dome2" then
								local dl = Instance.new("PointLight")
								dl.Color = Color3.fromRGB(255, 64, 40)
								dl.Brightness = 3.2
								dl.Range = 22
								dl.Parent = p
							end
						elseif p.Name == "Searchlight" then
							p.Material = Enum.Material.Neon
							p.Color = Color3.fromRGB(255, 246, 224)
							local sl = Instance.new("SpotLight")
							sl.Color = Color3.fromRGB(255, 244, 214)
							sl.Brightness = 5.5
							sl.Range = 140
							sl.Angle = 44
							sl.Face = Enum.NormalId.Front
							sl.Parent = p
						end
					end
				end
			end
		end
		c.Parent = m
	end

	addSrc(kSrc)
	if eSrc then addSrc(eSrc) end

	-- Spinning rotor blur disc
	local disc = Instance.new("Part")
	disc.Name = "RotorDisc"
	disc.Shape = Enum.PartType.Cylinder
	disc.Size = Vector3.new(0.15, 65.4, 65.4)
	quietPart(disc)
	disc.CastShadow = false
	disc.Material = Enum.Material.SmoothPlastic
	disc.Color = Color3.fromRGB(24, 26, 28)
	disc.Transparency = 0.87
	disc.Parent = m
	r.disc = disc

	-- Volumetric searchlight cone angling down-forward from the nose
	local cone = Instance.new("Part")
	cone.Name = "SearchBeam"
	cone.Shape = Enum.PartType.Cylinder
	cone.Size = Vector3.new(64, 14, 14)
	quietPart(cone)
	cone.CastShadow = false
	cone.Material = Enum.Material.Neon
	cone.Color = Color3.fromRGB(255, 244, 210)
	cone.Transparency = 0.93
	cone.Parent = m
	r.searchCone = cone

	-- Rotor audio anchor
	local sp = Instance.new("Part")
	sp.Name = "RotorAudio"
	quietPart(sp)
	sp.Transparency = 1
	sp.Size = Vector3.one
	sp.Parent = m
	local snd = Instance.new("Sound")
	snd.SoundId = ROTOR_SOUND
	snd.Looped = true
	snd.Volume = 0
	snd.PlaybackSpeed = 1.0
	snd.RollOffMode = Enum.RollOffMode.InverseTapered
	snd.RollOffMinDistance = 40
	snd.RollOffMaxDistance = 850
	snd.Parent = sp
	snd:Play()
	r.soundPart = sp
	r.rotorSound = snd

	m.Parent = parentFolder
	return r
end

local function updateKestrelRig(r, cf, spinPhase, doorOpenFrac, nowT)
	local parts, cfs = {}, {}
	for i, p in ipairs(r.static) do
		parts[#parts + 1] = p
		cfs[#cfs + 1] = cf * r.staticRel[i]
	end
	local df = math.clamp(doorOpenFrac or 0, 0, 1)
	for _, dg in ipairs(r.doors) do
		local shift = CFrame.new(dg.travel * df)
		for i, p in ipairs(dg.parts) do
			parts[#parts + 1] = p
			cfs[#cfs + 1] = cf * shift * dg.rel[i]
		end
	end
	for _, g in ipairs(r.spin) do
		local ang = ((spinPhase * g.rate) % 1) * math.pi * 2
		local rot = cf * g.pivot * CFrame.fromAxisAngle(g.axis, ang)
		for i, p in ipairs(g.parts) do
			parts[#parts + 1] = p
			cfs[#cfs + 1] = rot * g.rel[i]
		end
	end
	if r.disc and r.mainRotor then
		parts[#parts + 1] = r.disc
		cfs[#cfs + 1] = cf * r.mainRotor.pivot * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, math.rad(90))
	end
	if r.searchCone then
		parts[#parts + 1] = r.searchCone
		cfs[#cfs + 1] = cf * CFrame.new(0, -14, -44) * CFrame.Angles(math.rad(-32), math.rad(90), 0)
	end
	parts[#parts + 1] = r.soundPart
	cfs[#cfs + 1] = cf
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)

	local strobeOn = (nowT % 0.9) < 0.14
	for _, b in ipairs(r.beacons) do
		b.LocalTransparencyModifier = strobeOn and 0 or 0.88
	end
end

-- Build LZ crimson smoke flare + fast-rope + rotor downwash ring
local function buildLzEffects(parentFolder, lzPos)
	local flare = Instance.new("Part")
	flare.Name = "LZFlare"
	flare.Shape = Enum.PartType.Cylinder
	flare.Size = Vector3.new(0.8, 0.25, 0.25)
	quietPart(flare)
	flare.Material = Enum.Material.Neon
	flare.Color = Color3.fromRGB(255, 58, 44)
	flare.CFrame = CFrame.new(lzPos + Vector3.new(4.5, 0.25, -3.5)) * CFrame.Angles(0, 0, math.rad(90))
	flare.Parent = parentFolder

	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(255, 52, 42)
	pl.Brightness = 3.6
	pl.Range = 36
	pl.Parent = flare

	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(235, 52, 46), Color3.fromRGB(85, 22, 22))
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(0.45, 5.5), NumberSequenceKeypoint.new(1, 11) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.28), NumberSequenceKeypoint.new(0.7, 0.62), NumberSequenceKeypoint.new(1, 1) })
	smoke.Lifetime = NumberRange.new(2.2, 3.6)
	smoke.Speed = NumberRange.new(6, 12)
	smoke.SpreadAngle = Vector2.new(18, 18)
	smoke.Acceleration = Vector3.new(4, 2, -2)
	smoke.Rate = 28
	smoke.Parent = flare

	local dustAnchor = Instance.new("Part")
	dustAnchor.Name = "DownwashAnchor"
	quietPart(dustAnchor)
	dustAnchor.Transparency = 1
	dustAnchor.Size = Vector3.new(14, 0.5, 14)
	dustAnchor.CFrame = CFrame.new(lzPos + Vector3.new(0, 0.4, 0))
	dustAnchor.Parent = parentFolder

	local wash = Instance.new("ParticleEmitter")
	wash.Texture = "rbxasset://textures/particles/smoke_main.dds"
	wash.Color = ColorSequence.new(Color3.fromRGB(165, 170, 178), Color3.fromRGB(90, 96, 108))
	wash.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.2), NumberSequenceKeypoint.new(1, 9.5) })
	wash.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.62), NumberSequenceKeypoint.new(1, 1) })
	wash.Lifetime = NumberRange.new(0.7, 1.3)
	wash.Speed = NumberRange.new(18, 32)
	wash.SpreadAngle = Vector2.new(85, 85)
	wash.EmissionDirection = Enum.NormalId.Top
	wash.Rate = 0
	wash.Parent = dustAnchor

	local rope = Instance.new("Part")
	rope.Name = "FastRope"
	rope.Shape = Enum.PartType.Cylinder
	rope.Size = Vector3.new(0.2, 0.24, 0.24)
	quietPart(rope)
	rope.Material = Enum.Material.Fabric
	rope.Color = Color3.fromRGB(48, 46, 40)
	rope.Transparency = 1
	rope.Parent = parentFolder

	return { flare = flare, smoke = smoke, wash = wash, rope = rope }
end

-- Build Cinematic Letterbox + Operation Title Card + [SPACE] Skip UI
local function buildCinematicUi(payload)
	local g = Instance.new("ScreenGui")
	g.Name = "HeliDeployGui"
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = true
	g.DisplayOrder = 45
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.Parent = pg

	local topBar = MenuKit.frame(g, { Name = "TopBar", Size = UDim2.fromScale(1, 0), Position = UDim2.fromScale(0, 0), BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 4 })
	local botBar = MenuKit.frame(g, { Name = "BotBar", Size = UDim2.fromScale(1, 0), Position = UDim2.fromScale(0, 1), AnchorPoint = Vector2.new(0, 1), BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 4 })

	local card = MenuKit.frame(g, {
		Name = "TitleCard",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.72),
		Size = UDim2.fromOffset(920, 160),
		BackgroundColor3 = Color3.fromRGB(6, 7, 10),
		BackgroundTransparency = 1,
		ZIndex = 6,
	})
	local cardGrad = Instance.new("UIGradient")
	cardGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.18, 0.28),
		NumberSequenceKeypoint.new(0.82, 0.28),
		NumberSequenceKeypoint.new(1, 1),
	})
	cardGrad.Parent = card
	local uiScale = Instance.new("UIScale")
	local vp = camera and camera.ViewportSize or Vector2.new(1920, 1080)
	uiScale.Scale = math.clamp(math.min(vp.X / 1920, vp.Y / 1080), 0.55, 1.15)
	uiScale.Parent = card

	local accentCol = (payload.chapter == 2) and Color3.fromRGB(92, 232, 248)
		or ((payload.chapter == 3) and Color3.fromRGB(235, 52, 46) or C.AMBER)

	local kicker = MenuKit.text(card, trackText(("KESTREL 2  ·  TACTICAL INSERTION  ·  " .. tostring(payload.tag or "CHAPTER 01")):upper()), {
		font = MenuKit.gotham(Enum.FontWeight.Bold), size = 14, color = accentCol,
		sz = UDim2.fromOffset(900, 22), pos = UDim2.fromOffset(10, 6), x = Enum.TextXAlignment.Center, z = 7, transp = 1,
	})
	local title = MenuKit.text(card, trackText(tostring(payload.title or "LAST LIGHT"):upper()), {
		font = MenuKit.oswald(Enum.FontWeight.Bold), size = 66, color = C.BONE,
		sz = UDim2.fromOffset(900, 74), pos = UDim2.fromOffset(10, 28), x = Enum.TextXAlignment.Center, z = 7, transp = 1,
	})
	local rule = MenuKit.frame(card, {
		Name = "Rule", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(460, 106),
		Size = UDim2.fromOffset(0, 3), BackgroundColor3 = accentCol, BackgroundTransparency = 0.1, ZIndex = 7,
	})
	local jp = MenuKit.text(card, tostring(payload.jp or "終灯") .. "   ·   " .. tostring(payload.subtitle or ""), {
		font = MenuKit.gotham(Enum.FontWeight.Medium), size = 14, color = C.SOFT,
		sz = UDim2.fromOffset(900, 24), pos = UDim2.fromOffset(10, 118), x = Enum.TextXAlignment.Center, z = 7, transp = 1,
	})

	local skipLbl = MenuKit.text(g, "[SPACE]  SKIP INSERTION", {
		font = MenuKit.gotham(Enum.FontWeight.Bold), size = 12, color = C.DIM,
		sz = UDim2.fromOffset(260, 22), pos = UDim2.new(1, -28, 1, -26),
		anchor = Vector2.new(1, 1), x = Enum.TextXAlignment.Right, z = 8, transp = 1,
	})

	-- Fade-in letterbox & title card
	TweenService:Create(topBar, TweenInfo.new(0.65, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = UDim2.fromScale(1, 0.105) }):Play()
	TweenService:Create(botBar, TweenInfo.new(0.65, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = UDim2.fromScale(1, 0.105) }):Play()

	task.delay(0.55, function()
		if not g.Parent then return end
		TweenService:Create(card, TweenInfo.new(0.55), { BackgroundTransparency = 0.22 }):Play()
		TweenService:Create(kicker, TweenInfo.new(0.55), { TextTransparency = 0 }):Play()
		TweenService:Create(title, TweenInfo.new(0.65), { TextTransparency = 0 }):Play()
		TweenService:Create(rule, TweenInfo.new(0.75, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(260, 3) }):Play()
		TweenService:Create(jp, TweenInfo.new(0.65), { TextTransparency = 0.1 }):Play()
	end)
	task.delay(2.0, function()
		if g.Parent then TweenService:Create(skipLbl, TweenInfo.new(0.45), { TextTransparency = 0.25 }):Play() end
	end)
	task.delay(5.4, function()
		if not g.Parent then return end
		TweenService:Create(card, TweenInfo.new(0.65), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(kicker, TweenInfo.new(0.7), { TextTransparency = 1 }):Play()
		TweenService:Create(title, TweenInfo.new(0.7), { TextTransparency = 1 }):Play()
		TweenService:Create(rule, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(jp, TweenInfo.new(0.7), { TextTransparency = 1 }):Play()
	end)

	return { gui = g, topBar = topBar, botBar = botBar, skipLbl = skipLbl }
end

local function oneShot(id, vol, speed)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = (vol or 0.4) * masterScale()
	s.PlaybackSpeed = speed or 1
	s.Parent = SoundService
	s:Play()
	s.Ended:Once(function() s:Destroy() end)
	task.delay(6, function() if s.Parent then s:Destroy() end end)
end

local function stopActiveCinematic(immediate)
	if not activeRun then return end
	local r = activeRun
	activeRun = nil
	r.stopped = true

	pcall(function() RunService:UnbindFromRenderStep("HeliDeployCam") end)
	if r.skipConn then r.skipConn:Disconnect() end

	-- Restore player character cleanly onto LZ ground
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hrp and r.wasAnchored then
		hrp.Anchored = false
		hrp.AssemblyLinearVelocity = Vector3.zero
		if r.lzLandCF then
			char:PivotTo(r.lzLandCF)
		end
	end

	_G.HELI_CINEMATIC = false
	require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Cine")).release("helideploy")
	if type(_G.ApplyMouseMode) == "function" then pcall(_G.ApplyMouseMode) end

	if r.ui and r.ui.gui and r.ui.gui.Parent then
		if immediate then
			r.ui.gui:Destroy()
		else
			TweenService:Create(r.ui.topBar, TweenInfo.new(0.55, Enum.EasingStyle.Quart), { Size = UDim2.fromScale(1, 0) }):Play()
			TweenService:Create(r.ui.botBar, TweenInfo.new(0.55, Enum.EasingStyle.Quart), { Size = UDim2.fromScale(1, 0) }):Play()
			TweenService:Create(r.ui.skipLbl, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
			local guiRef = r.ui.gui
			task.delay(0.65, function() if guiRef.Parent then guiRef:Destroy() end end)
		end
	end

	if immediate and r.fxFolder and r.fxFolder.Parent then
		r.fxFolder:Destroy()
	end
end

local function playHeliDeploy(payload)
	payload = type(payload) == "table" and payload or {}
	stopActiveCinematic(true)

	-- Wait briefly for character root to exist
	local char = player.Character or player.CharacterAdded:Wait()
	local hrp = char and char:WaitForChild("HumanoidRootPart", 8)
	if not hrp then return end

	local rawLz = typeof(payload.lzPos) == "Vector3" and payload.lzPos or hrp.Position
	local lz = groundAt(rawLz)
	local lzLandCF = CFrame.lookAt(lz + Vector3.new(0, 3.2, 0), lz + Vector3.new(0, 3.2, 16))

	local fxFolder = workspace:FindFirstChild("HeliDeployFX")
	if fxFolder then fxFolder:Destroy() end
	fxFolder = Instance.new("Folder")
	fxFolder.Name = "HeliDeployFX"
	fxFolder.Parent = workspace

	local rig = buildKestrelRig(fxFolder, payload.armed == true)
	if not rig then
		fxFolder:Destroy()
		return
	end
	local lzFx = buildLzEffects(fxFolder, lz)
	local ui = buildCinematicUi(payload)

	-- Brief cinematic audio sting
	oneShot(CHIME_SOUND, 0.32, 0.88)

	local state = {
		stopped = false,
		fxFolder = fxFolder,
		rig = rig,
		ui = ui,
		lzLandCF = lzLandCF,
		wasAnchored = true,
		skipConn = nil,
	}
	activeRun = state
	_G.HELI_CINEMATIC = true

	-- Anchor character cleanly in the sky / cabin until touchdown!
	hrp.Anchored = true
	hrp.AssemblyLinearVelocity = Vector3.zero

	local t0 = os.clock()
	local spinPhase = 0
	local landed = false
	local handedOver = false

	-- Flight geometry: hover cleanly above Yomikawa's rooftops & power lines (Y+56, zero clipping!)
	local approachDir = Vector3.new(-0.55, 0, -0.83).Unit
	local departDir   = Vector3.new(0.64, 0, 0.77).Unit
	local hoverPos    = lz + Vector3.new(0, 56, 0)
	local startPos    = lz + approachDir * 290 + Vector3.new(0, 126, 0)
	local flareStart  = lz + approachDir * 44 + Vector3.new(0, 66, 0)
	local departEnd   = lz + departDir * 380 + Vector3.new(0, 156, 0)

	local forwardYaw = math.atan2(-departDir.X, -departDir.Z)
	local approachCF = CFrame.lookAt(startPos, hoverPos)
	local approachRot = approachCF - approachCF.Position
	local hoverRot = CFrame.Angles(0, forwardYaw, 0)

	-- [SPACE] skip after 2.2s
	state.skipConn = UserInputService.InputBegan:Connect(function(inp, gp)
		if gp then return end
		if inp.KeyCode == Enum.KeyCode.Space and (os.clock() - t0) >= 2.2 then
			stopActiveCinematic(false)
			-- Still fly Kestrel 2 away cleanly in the background!
			if rig and rig.model and rig.model.Parent then
				local skipT0 = os.clock()
				local startCF = rig.soundPart.CFrame
				local depConn
				depConn = RunService.RenderStepped:Connect(function(dt)
					local el = os.clock() - skipT0
					if el > 4.2 or not fxFolder.Parent then
						depConn:Disconnect()
						if fxFolder.Parent then fxFolder:Destroy() end
						return
					end
					spinPhase = (spinPhase + dt) % 1000
					local a = easeInQuad(el / 4.2)
					local p = startCF.Position:Lerp(departEnd, a)
					local cf = CFrame.lookAt(p, departEnd) * CFrame.Angles(math.rad(-14 * a), 0, math.rad(-22 * a))
					updateKestrelRig(rig, cf, spinPhase, math.max(0, 1 - el * 1.4), os.clock())
					rig.rotorSound.Volume = math.max(0, (1 - a) * 1.4 * masterScale())
				end)
			end
		end
	end)

	local TOTAL_CIN = 10.4
	local DEPART_TAIL = 5.0

	RunService:BindToRenderStep("HeliDeployCam", Enum.RenderPriority.Camera.Value + 10, function(dt)
		local el = os.clock() - t0
		spinPhase = (spinPhase + dt) % 1000

		-- Compute Helicopter CFrame, door opening, and rotor wash
		local heliCF
		local doorFrac = 0
		if el < 3.8 then
			-- Beat 1: Low-altitude city fly-in
			local a = easeOutCubic(el / 3.8)
			local pos = startPos:Lerp(flareStart, a) + Vector3.new(0, math.sin(a * math.pi) * 6, 0)
			local pitch = math.rad(-11 * (1 - a) + 4 * a)
			local roll = math.rad(9 * (1 - a))
			heliCF = CFrame.new(pos) * approachRot * CFrame.Angles(pitch, 0, roll)
			doorFrac = 0
			rig.rotorSound.Volume = (0.35 + 1.45 * a) * masterScale()
			rig.rotorSound.PlaybackSpeed = 0.96 + 0.06 * a
		elseif el < 7.0 then
			-- Beat 2: Flare nose-up to brake, settle into hover over LZ, doors slide wide open!
			local a = easeInOutCubic((el - 3.8) / 3.2)
			local pos = flareStart:Lerp(hoverPos, a) + Vector3.new(0, math.sin(el * 2.2) * 0.35, 0)
			local flarePitch = math.rad(13 * math.sin(a * math.pi) + 2)
			local baseRot = approachRot:Lerp(hoverRot, a)
			heliCF = CFrame.new(pos) * baseRot * CFrame.Angles(flarePitch, 0, math.rad(-4 * math.sin(a * math.pi)))
			doorFrac = easeOutCubic(math.clamp((el - 4.8) / 1.4, 0, 1))
			rig.rotorSound.Volume = 1.85 * masterScale()
			rig.rotorSound.PlaybackSpeed = 1.03 - 0.04 * a
			lzFx.wash.Rate = 18 + 38 * a
		elseif el < 9.5 then
			-- Beat 3: Steady hover while squad fast-ropes down!
			local sway = Vector3.new(math.sin(el * 1.9) * 0.45, math.sin(el * 2.7) * 0.4, math.cos(el * 1.5) * 0.35)
			heliCF = CFrame.new(hoverPos + sway) * hoverRot * CFrame.Angles(math.rad(2), 0, math.rad(math.sin(el * 2.1) * 1.6))
			doorFrac = 1
			rig.rotorSound.Volume = 1.8 * masterScale()
			lzFx.wash.Rate = 55
		else
			-- Beat 4 + Tail: Doors close, Kestrel 2 pitches nose-down and banks dramatically away!
			local dEl = el - 9.5
			local a = easeInQuad(math.clamp(dEl / (TOTAL_CIN - 9.5 + DEPART_TAIL), 0, 1))
			local pos = hoverPos:Lerp(departEnd, a)
			local pitch = math.rad(-16 * math.min(1, dEl / 1.6))
			local roll  = math.rad(-26 * math.sin(math.min(1, dEl / 2.2) * math.pi * 0.65))
			heliCF = CFrame.new(pos) * hoverRot * CFrame.Angles(pitch, 0, roll)
			doorFrac = math.max(0, 1 - dEl * 1.5)
			rig.rotorSound.Volume = math.max(0, (1 - a) * 1.8 * masterScale())
			rig.rotorSound.PlaybackSpeed = 1.0 + 0.14 * math.min(1, dEl / 2)
			lzFx.wash.Rate = math.max(0, 55 * (1 - dEl * 1.2))
		end

		updateKestrelRig(rig, heliCF, spinPhase, doorFrac, os.clock())

		-- Fast-Rope geometry & character fast-rope descent (t = 6.6s .. 9.0s)
		local doorWorld = (heliCF * CFrame.new(3.8, 1.5, -2.5)).Position
		if el >= 6.4 and el < 9.5 then
			local dropLen = math.max(1, (doorWorld.Y - lz.Y))
			local ext = easeOutCubic(math.clamp((el - 6.4) / 0.55, 0, 1))
			local curLen = dropLen * ext
			lzFx.rope.Transparency = 0
			lzFx.rope.Size = Vector3.new(curLen, 0.22, 0.22)
			lzFx.rope.CFrame = CFrame.new(doorWorld - Vector3.new(0, curLen * 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90))
		else
			lzFx.rope.Transparency = 1
		end

		-- Character placement: ride inside cabin -> fast-rope down -> touchdown at 8.95s!
		if not landed and hrp and hrp.Parent then
			if el < 7.1 then
				char:PivotTo(heliCF * CFrame.new(0, 2.2, -3.5))
				hrp.AssemblyLinearVelocity = Vector3.zero
			elseif el < 8.95 then
				local ra = easeInOutCubic((el - 7.1) / 1.85)
				local ropeTop = Vector3.new(doorWorld.X, doorWorld.Y - 1.2, doorWorld.Z)
				local pPos = ropeTop:Lerp(lzLandCF.Position, ra)
				char:PivotTo(CFrame.lookAt(pPos, pPos + lzLandCF.LookVector))
				hrp.AssemblyLinearVelocity = Vector3.zero
			else
				landed = true
				state.wasAnchored = false
				hrp.Anchored = false
				hrp.AssemblyLinearVelocity = Vector3.zero
				char:PivotTo(lzLandCF)
				oneShot(THUD_SOUND, 0.42, 0.85)
				lzFx.wash:Emit(28)
			end
		end

		-- Cinematic Camera Choreography (active until TOTAL_CIN, then hands back seamlessly!)
		if not handedOver then
			if _G.CINE_CAM == nil then require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Cine")).take("helideploy", { keep = { ui and ui.gui }, body = true }) end
			local shake = Vector3.new(
				math.sin(el * 28) * 0.08,
				math.cos(el * 34) * 0.08,
				0
			)
			if el < 3.8 then
				-- Beat 1: Wide aerial front-3/4 neon skyline chase shot showing the entire Kestrel 2!
				local a = easeInOutCubic(el / 3.8)
				local camOff = Vector3.new(-42 + 12 * a, 12 - 4 * a, -60 + 16 * a)
				local camPos = (heliCF * CFrame.new(camOff)).Position + shake
				local lookAt = (heliCF * CFrame.new(0, 2, -2)).Position
				camera.CFrame = CFrame.lookAt(camPos, lookAt)
				camera.FieldOfView = 58 - 4 * a
			elseif el < 7.1 then
				-- Beat 2: High aerial sweep past open sliding cabin doors framing BOTH Kestrel 2 and the crimson LZ flare below!
				local a = easeInOutCubic((el - 3.8) / 3.3)
				local startCam = (heliCF * CFrame.new(-30, 8, -44)).Position
				local bayCam   = (heliCF * CFrame.new(34, 8, -30)).Position
				local camPos   = startCam:Lerp(bayCam, a) + shake * 1.15
				local lookAt   = ((heliCF * CFrame.new(0, 1, -2)).Position):Lerp(lz + Vector3.new(0, 16, 0), a * 0.42)
				camera.CFrame = CFrame.lookAt(camPos, lookAt)
				camera.FieldOfView = 54 + 6 * a
			elseif el < 9.4 then
				-- Beat 3: Dramatic low-angle street hero shot looking UP at Kestrel 2 hovering overhead as the squad fast-ropes down!
				local a = easeOutCubic((el - 7.1) / 2.3)
				local camA = lz + Vector3.new(6, 5.2, -20)
				local camB = lz + Vector3.new(5, 4.6, -15)
				local camPos = camA:Lerp(camB, a) + shake * (1.1 - a * 0.7)
				local focusPt = (hrp and hrp.Parent) and (hrp.Position + Vector3.new(0, 4.5 * (1 - a) + 2.2, 0)) or (lz + Vector3.new(0, 14, 0))
				camera.CFrame = CFrame.lookAt(camPos, focusPt)
				camera.FieldOfView = 62 + 6 * a
			else
				-- Beat 4: Smooth handover right behind player's shoulder while Kestrel 2 banks away!
				local a = easeInOutCubic(math.clamp((el - 9.4) / (TOTAL_CIN - 9.4), 0, 1))
				local shoulderGoal = (hrp and hrp.Parent)
					and (hrp.CFrame * CFrame.new(1.6, 2.5, 6.2))
					or (lzLandCF * CFrame.new(1.6, 2.5, 6.2))
				local lookGoal = (hrp and hrp.Parent)
					and (hrp.Position + hrp.CFrame.LookVector * 18 + Vector3.new(0, 1.5, 0))
					or (lz + Vector3.new(0, 2, 18))
				local camStart = lz + Vector3.new(5, 4.6, -15)
				local camPos = camStart:Lerp(shoulderGoal.Position, a)
				local targetFov = (_G.CAM_CFG and _G.CAM_CFG.FOV) or 70
				camera.CFrame = CFrame.lookAt(camPos, lookGoal)
				camera.FieldOfView = 66 + (targetFov - 66) * a

				if el >= TOTAL_CIN then
					handedOver = true
					if state.skipConn then state.skipConn:Disconnect(); state.skipConn = nil end
					_G.HELI_CINEMATIC = false
					require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Cine")).release("helideploy")
					if type(_G.ApplyMouseMode) == "function" then pcall(_G.ApplyMouseMode) end
					if ui and ui.gui and ui.gui.Parent then
						TweenService:Create(ui.topBar, TweenInfo.new(0.55, Enum.EasingStyle.Quart), { Size = UDim2.fromScale(1, 0) }):Play()
						TweenService:Create(ui.botBar, TweenInfo.new(0.55, Enum.EasingStyle.Quart), { Size = UDim2.fromScale(1, 0) }):Play()
						TweenService:Create(ui.skipLbl, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
						task.delay(0.65, function() if ui.gui.Parent then ui.gui:Destroy() end end)
					end
					-- Fade flare smoke gently
					lzFx.smoke.Rate = 6
				end
			end
		end

		-- Final cleanup after Kestrel 2 has banked out of sight into the dark ward sky!
		if el >= TOTAL_CIN + DEPART_TAIL then
			pcall(function() RunService:UnbindFromRenderStep("HeliDeployCam") end)
			if activeRun == state then activeRun = nil end
			if fxFolder.Parent then fxFolder:Destroy() end
		end
	end)
end

if campEvent then
	campEvent.OnClientEvent:Connect(function(action, payload)
		if action == "heliDeploy" then
			task.spawn(playHeliDeploy, payload)
		end
	end)
end

-- Studio QA & global test hook (set Workspace.QA_TestHeliDeploy = 1|2|3 in Play mode!)
_G.TestHeliDeploy = function(chNum)
	local chDef, idx = PlaceConfig.getChapter(chNum or 1)
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	playHeliDeploy({
		chapter  = idx,
		tag      = chDef.tag,
		title    = chDef.title,
		jp       = chDef.jp,
		subtitle = chDef.subtitle,
		lzPos    = hrp and hrp.Position or Vector3.new(-144, 3.1, -142),
		armed    = (idx == 3),
	})
end

if RunService:IsStudio() then
	workspace:GetAttributeChangedSignal("QA_TestHeliDeploy"):Connect(function()
		local v = tonumber(workspace:GetAttribute("QA_TestHeliDeploy"))
		if v and v >= 1 then _G.TestHeliDeploy(v) end
	end)
end

print("[HeliDeployClient] Kestrel 2 Cinematic Helicopter Insertion ready.")

-- (cam 1) Dec 24 2026

-- (air 1) Dec 26 2026
