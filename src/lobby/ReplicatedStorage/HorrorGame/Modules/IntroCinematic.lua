--!nocheck
-- IntroCinematic (ModuleScript, client, lobby only) - Dec 14 2026
--
-- The cold open a player sees once per join, between the loading screen and the title menu
-- (MainMenuController calls Intro.play() and waits for it):
--   1  street level inside the horde: runners overtake the lens, the T-wall ahead
--   2  up on the wall: the dead piled against it like a ramp (World War Z), climbing over each
--      other, the first ones coming over the top
--      A lone survivor, the Noobian (a classic noob with a Makarov), holds the wall top and shoots
--      down at them; they come over the top and walk the wall after him
--   3  Raijin 1-1 (our TLN_KestrelG gunship + ESSS wings) roars in low over the army side and flares
--      over the wall; the rope goes out
--   4  along the wall top: he runs, jumps for the rope, it winches him up into the cabin
--   5  in front of the door: the Noobian takes the left M134
--   6  over the gun: it rakes the pile, bodies peel off it
--   7  from the street: it pedal-turns, two Hellfires into the horde, the pile collapses, then it
--      comes over the wall and over the camera
--   8  it flies off down the street into the fog: THE LAST NOOBIAN, by luiisfance
-- Hold SPACE / ENTER / left click / A to skip. Workspace attribute SkipIntro = true turns it off
-- (Studio testing). Everything is local to this client: the stage is cloned from
-- ReplicatedStorage.HorrorGame.Intro (built by ServerStorage.IntroSetBuilder from our Blender kits),
-- sits far outside the Sanctuary, and is destroyed afterwards; lighting and the mouse are restored.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local ContentProvider = game:GetService("ContentProvider")

local Intro = {}
Intro.TOTAL = 30.4
local played = false

local rnd = Random.new()
local function rr(a, b) return rnd:NextNumber(a, b) end
local function clamp01(a) return math.clamp(a, 0, 1) end
local function smooth(a) a = clamp01(a) return a * a * (3 - 2 * a) end
local function lerp(a, b, t) return a + (b - a) * t end
local function tw(o, t, props, style, dir)
	local x = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	x:Play()
	return x
end
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

-- sounds (all already used elsewhere in the game)
local SND = {
	rotor = "rbxassetid://18630771616", -- GunshipFlightClient
	gun = "rbxassetid://115357684629977", -- MountedGunData M134 (pitch 1.25)
	rifle = "rbxassetid://9113188670", -- ItemRegistryData M4A1 single shot
	launch = "rbxassetid://122942867574393", -- GunshipClient Hellfire launch
	boom = "rbxassetid://9114224721", -- DestructionClient big
	blast = "rbxassetid://138533090376585", -- DestructionClient blast
	ambience = "rbxassetid://9112775175", -- Eerie Ambience 1
	taiko = "rbxassetid://1846266639", -- Sacred Taiko War Drum
	impact = "rbxassetid://79476956608476", -- Deep Quake Impact
	wind = "rbxassetid://9114625552", -- Eerie Wind (rotor wash pass)
}
local VOICES = { -- AnomalyVoices
	"rbxassetid://9114628818", "rbxassetid://9114628321", "rbxassetid://9114628620", "rbxassetid://9114628113",
	"rbxassetid://9116966503", "rbxassetid://9116967303", "rbxassetid://9116966789", "rbxassetid://9116966808",
	"rbxassetid://9116967966", "rbxassetid://9114624345", "rbxassetid://9114624510", "rbxassetid://9114624343",
	"rbxassetid://9114624507", "rbxassetid://9114624768", "rbxassetid://9113636490", "rbxassetid://9113636491",
	"rbxassetid://9113636681", "rbxassetid://9113984056", "rbxassetid://9113436640",
}

-- our anomaly clips (AnimIds)
local CLIPS = {
	run = "Zombie/Runner Run",
	walk1 = "Zombie/Zombie Walk 1", walk2 = "Zombie/Zombie Walk 2", walk3 = "Zombie/Zombie Walk 3", walk4 = "Zombie/Zombie Walk 4",
	grab = "Zombie/Zombie Grab Loop",
	attack = "Zombie/Zombie Attack",
	idle = "Zombie/Zombie Idle 2",
	crawl = "Zombie/Crawler Crawl",
	hit1 = "Zombie/Zombie Hit 1", hit2 = "Zombie/Zombie Hit 2", hit3 = "Zombie/Zombie Hit 3",
	-- the survivor (R6 JGSDF soldier with TLN_M4 — uses the new Dec 17 Blender R6 rifle hold & movement clips)
	rIdle = "Weapon/Rifle Idle", rAim = "Weapon/Rifle Aim", rBack = "Weapon/Rifle Walk Back",
	rShoot = "Weapon/Rifle Shoot", rSprint = "Weapon/Rifle Sprint",
	sprint = "Player/Sprint", jump = "Player/Jump", fall = "Player/Fall", vault = "Player/Vault", gunner = "Player/Gunner",
}
local WALKS = { "walk1", "walk2", "walk3", "walk4" }
local HITS = { "hit1", "hit2", "hit3" }

-- stage geometry, local to the set's origin: the wall runs along X at z = 0 (face at z = 0.6),
-- the horde is on +Z, the army on -Z. The pile is a ramp against the wall face.
local WALL_FACE = 0.6
local WALL_TOP = 13.3
local RUN_RATIO = 0.98 -- pile depth per stud of height
local H_START, H_FULL, H_LOW = 7.6, 13.4, 5.4
local H_OVER = 12.0 -- from this height the climbers go over the top
local function halfW(v) return 12.5 - 6 * v end

-- Raijin 1-1's flight (stage-local positions, seconds)
-- (Dec 14 2026 v2: with the rescue - it hovers over the wall for the Noobian, lifts him in on the rope,
-- he takes the left M134, then the missiles and the fly-off)
local HK = {
	{ 2.5, Vector3.new(-52, 98, -520) }, -- far off, lights only, coming in
	{ 8.4, Vector3.new(-34, 74, -300) },
	{ 10.0, Vector3.new(-20, 52, -150) },
	{ 11.3, Vector3.new(-8, 33, -40) },
	{ 12.2, Vector3.new(-4.5, 29.5, -10) },
	{ 13.2, Vector3.new(-3.5, 28, -7.0) },
	{ 14.3, Vector3.new(-3.5, 28.1, -7.0) },
	{ 15.9, Vector3.new(-5.5, 31.5, -9.0) },
	{ 18.0, Vector3.new(-9, 30.5, -9.5) },
	{ 19.4, Vector3.new(-8, 31.5, -12) },
	{ 20.8, Vector3.new(-6, 33, -9) },
	{ 21.9, Vector3.new(-1, 34, 22) },
	{ 22.9, Vector3.new(4, 36, 62) },
	{ 24.5, Vector3.new(8, 42, 185) },
	{ 26.8, Vector3.new(12, 52, 340) },
	{ 30.8, Vector3.new(18, 66, 600) },
}
-- heading: nose +Z on the way in, left door to the wall for the pickup and the gun, nose back to the
-- street for the missiles
local YK = { { 0, math.pi }, { 11.2, math.pi }, { 12.5, math.pi / 2 }, { 18.7, math.pi / 2 }, { 19.7, math.pi }, { 99, math.pi } }
local GUN_ON, GUN_OFF = 16.9, 19.0
local MISSILES = { { at = 19.85, name = "Missile1", target = Vector3.new(-4, 1.2, 30) }, { at = 20.2, name = "Missile5", target = Vector3.new(4, 3.5, 17) } }
-- the rescue (stage-local): where the Noobian holds, backs off to and jumps from on the wall top
local NOOB_A = Vector3.new(-9.5, 13.3 + 3, -0.05)
local NOOB_B = Vector3.new(-12.0, 13.3 + 3, -0.05)
local NOOB_J = Vector3.new(-15.6, 13.3 + 3, -0.05)
local ROPE_ANCHOR = Vector3.new(-4.9, 9.4, -15.2) -- hoist over the left door (Kestrel frame)
local GUNNER = CFrame.new(-2.3, 6.1, -17.7) * CFrame.Angles(0, math.pi / 2, 0) -- behind the left M134, facing out
local ROPE_LEN = 15 -- hover anchor at ~37.4, so the rope ends ~9 studs over the wall top: he has to jump for it
local T_ROPE, T_RUN, T_JUMP, T_HANG, T_CLIMB, T_GUN = 12.4, 13.0, 13.85, 14.3, 15.9, 16.4

local function catmull(p0, p1, p2, p3, s)
	local s2, s3 = s * s, s * s * s
	return 0.5 * ((2 * p1) + (p2 - p0) * s + (2 * p0 - 5 * p1 + 4 * p2 - p3) * s2 + (3 * p1 - p0 - 3 * p2 + p3) * s3)
end
local function heliPos(t)
	if t <= HK[1][1] then return HK[1][2] end
	if t >= HK[#HK][1] then return HK[#HK][2] end
	for i = 1, #HK - 1 do
		local a, b = HK[i], HK[i + 1]
		if t <= b[1] then
			local s = (t - a[1]) / (b[1] - a[1])
			return catmull((HK[i - 1] or a)[2], a[2], b[2], (HK[i + 2] or b)[2], s)
		end
	end
	return HK[#HK][2]
end
local function keyYaw(t)
	for i = 1, #YK - 1 do
		local a, b = YK[i], YK[i + 1]
		if t <= b[1] then return lerp(a[2], b[2], smooth((t - a[1]) / (b[1] - a[1]))) end
	end
	return YK[#YK][2]
end

-- the pile surface at (u across -1..1, v up 0..1) for height H; normal and up-slope
local function pileRun(H) return H * RUN_RATIO end
local function surface(u, v, H)
	local R = pileRun(H)
	return Vector3.new(u * halfW(v), H * v * (1 - 0.28 * u * u), WALL_FACE + 0.4 + R * (1 - v))
end
local function pileFrame(H)
	local R = pileRun(H)
	return Vector3.new(0, R, H).Unit, Vector3.new(0, H, -R).Unit
end
local function pileY(x, z, H)
	local R = pileRun(H)
	local d = z - WALL_FACE - 0.4
	if d < -0.4 or d > R then return 0 end
	local v = clamp01(1 - d / R)
	local hw = halfW(v)
	if math.abs(x) > hw then return 0 end
	local u = x / hw
	return H * v * (1 - 0.28 * u * u)
end
local function pileBase(H) return WALL_FACE + 0.4 + pileRun(H) end

------------------------------------------------------------------------------------------------
function Intro.play()
	if played then return end
	played = true
	if workspace:GetAttribute("SkipIntro") then return end
	local HG = ReplicatedStorage:FindFirstChild("HorrorGame")
	local root = HG and HG:FindFirstChild("Intro")
	if not (root and root:FindFirstChild("Set") and root:FindFirstChild("Cast") and root:FindFirstChild("Gunship")) then return end
	do
		local ok, PC = pcall(function() return require(HG.Modules.PlaceConfig) end)
		if ok and PC and PC.role and PC.role() ~= "Lobby" then return end
	end
	local S = { conns = {}, sounds = {}, done = false }
	local ok, err = xpcall(function() Intro._run(S, root) end, debug.traceback)
	if not ok then warn("IntroCinematic: " .. tostring(err)) end
	if S.cleanup then pcall(S.cleanup) end
end

function Intro._run(S, root)
	local player = Players.LocalPlayer
	local camera = workspace.CurrentCamera
	local pg = player:WaitForChild("PlayerGui")
	local Modules = ReplicatedStorage.HorrorGame.Modules
	_G.INTRO_PLAYING = true

	-------------------------------------------------------------------------- screen (black first)
	local gui = Instance.new("ScreenGui")
	gui.Name = "IntroCinematic"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 199 -- under the loading screen (200), over the title menu
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui:SetAttribute("MenuOverlay", true)
	local function frame(props)
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		for k, v in pairs(props) do f[k] = v end
		return f
	end
	local black = frame({ Name = "Black", Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(4, 4, 5), ZIndex = 60, Parent = gui })
	local BAR = 0.1
	frame({ Name = "BarTop", Size = UDim2.fromScale(1, BAR), BackgroundColor3 = rgb(0, 0, 0), ZIndex = 40, Parent = gui })
	frame({ Name = "BarBottom", Size = UDim2.fromScale(1, BAR), Position = UDim2.fromScale(0, 1 - BAR), BackgroundColor3 = rgb(0, 0, 0), ZIndex = 40, Parent = gui })
	-- soft vignette
	for i, rot in ipairs({ 0, 90 }) do
		local v = frame({ Name = "Vignette" .. i, Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(0, 0, 0), ZIndex = 4, Parent = gui })
		local g = Instance.new("UIGradient")
		g.Rotation = rot
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(0.22, 1), NumberSequenceKeypoint.new(0.78, 1), NumberSequenceKeypoint.new(1, 0.25) })
		g.Parent = v
	end
	-- logo dimmer (behind the logo)
	local dim = frame({ Name = "Dim", Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(0, 0, 0), BackgroundTransparency = 1, ZIndex = 6, Parent = gui })
	local rootUI = frame({ Name = "Root", Size = UDim2.fromOffset(1920, 1080), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1, ZIndex = 20, Parent = gui })
	local uiScale = Instance.new("UIScale")
	uiScale.Parent = rootUI
	local function rescale()
		local v = camera.ViewportSize
		uiScale.Scale = math.min(v.X / 1920, v.Y / 1080)
	end
	rescale()
	table.insert(S.conns, camera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale))
	gui.Parent = pg
	S.gui = gui

	local function oswald(w) return Font.new("rbxasset://fonts/families/Oswald.json", w or Enum.FontWeight.Medium) end
	local ELITE = Font.new("rbxasset://fonts/families/SpecialElite.json")
	local BONE, DIMC, RED = rgb(232, 224, 210), rgb(150, 145, 138), rgb(178, 34, 34)
	local function label(parent, props)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.TextTransparency = 1
		l.ZIndex = 22
		for k, v in pairs(props) do l[k] = v end
		l.Parent = parent
		return l
	end

	-- location caption (the title menu's caption style)
	local capPlace = label(rootUI, { Text = "SHIMOKAWA WARD  \u{2014}  THE NORTH CORDON", FontFace = oswald(), TextSize = 22, TextColor3 = BONE,
		Size = UDim2.fromOffset(700, 28), Position = UDim2.fromOffset(120, 852), TextXAlignment = Enum.TextXAlignment.Left })
	local capTime = label(rootUI, { Text = "NOV 2   \u{00B7}   23:20   \u{00B7}   THE FIRST NIGHT", FontFace = ELITE, TextSize = 17, TextColor3 = DIMC,
		Size = UDim2.fromOffset(700, 22), Position = UDim2.fromOffset(122, 884), TextXAlignment = Enum.TextXAlignment.Left })
	-- radio subtitles, in the bottom bar
	local radioTag = label(rootUI, { Text = "", FontFace = oswald(Enum.FontWeight.Bold), TextSize = 18, TextColor3 = RED, ZIndex = 45,
		Size = UDim2.fromOffset(300, 26), AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(944, 1003), TextXAlignment = Enum.TextXAlignment.Right })
	local radioLine = label(rootUI, { Text = "", FontFace = ELITE, TextSize = 22, TextColor3 = BONE, ZIndex = 45,
		Size = UDim2.fromOffset(900, 26), Position = UDim2.fromOffset(962, 1002), TextXAlignment = Enum.TextXAlignment.Left })

	-- the logo (the title menu's TitleBlock, centred)
	local logo = Instance.new("CanvasGroup")
	logo.Name = "Logo"
	logo.BackgroundTransparency = 1
	logo.GroupTransparency = 1
	logo.Size = UDim2.fromOffset(1200, 400)
	logo.AnchorPoint = Vector2.new(0.5, 0.5)
	logo.Position = UDim2.fromOffset(960, 500)
	logo.ZIndex = 30
	logo.Parent = rootUI
	local logoScale = Instance.new("UIScale")
	logoScale.Scale = 1.1
	logoScale.Parent = logo
	-- TextSize stops at 100, so the big lines are drawn at 100 and scaled up (UIScale)
	local function big(parent, text, font, size, scale, centreY, color)
		local l = label(parent, { Text = text, FontFace = font, TextSize = size, TextColor3 = color, TextTransparency = 0, ZIndex = 31,
			Size = UDim2.fromOffset(1200 / scale, (size * 1.25)), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(600, centreY) })
		local s = Instance.new("UIScale")
		s.Scale = scale
		s.Parent = l
		return l
	end
	local lTop = big(logo, "T H E    L A S T", oswald(), 50, 1.25, 50, BONE)
	local lMain = big(logo, "NOOBIAN", oswald(Enum.FontWeight.Bold), 100, 2.15, 178, rgb(255, 255, 255))
	do
		local g = Instance.new("UIGradient")
		g.Rotation = 90
		g.Color = ColorSequence.new(rgb(245, 240, 232), rgb(176, 166, 150))
		local src = pg:FindFirstChild("MainMenuGui")
		src = src and src:FindFirstChild("Content")
		src = src and src:FindFirstChild("TitleBlock")
		src = src and src:FindFirstChild("TitleMain")
		src = src and src:FindFirstChildOfClass("UIGradient")
		if src then g.Color = src.Color g.Rotation = src.Rotation end
		g.Parent = lMain
		local st = Instance.new("UIStroke")
		st.Color = rgb(0, 0, 0)
		st.Thickness = 1.5
		st.Transparency = 0.55
		st.Parent = lMain
	end
	local lRule = frame({ Name = "Rule", BackgroundColor3 = RED, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(600, 290), Size = UDim2.fromOffset(0, 3), ZIndex = 31, Parent = logo })
	local lCredit = label(logo, { Text = "by luiisfance", FontFace = ELITE, TextSize = 34, TextColor3 = BONE, ZIndex = 31,
		Size = UDim2.fromOffset(1200, 44), Position = UDim2.fromOffset(0, 308) })

	-- skip hint: the RE kit's key cap, its ring closes while you hold
	local skipRow, skipCap, skipRing, skipStroke
	local skipGroup = Instance.new("CanvasGroup")
	skipGroup.Name = "Skip"
	skipGroup.BackgroundTransparency = 1
	skipGroup.GroupTransparency = 1
	skipGroup.AnchorPoint = Vector2.new(1, 0.5)
	skipGroup.Position = UDim2.fromOffset(1820, 1026)
	skipGroup.Size = UDim2.fromOffset(320, 60)
	skipGroup.ZIndex = 46
	skipGroup.Parent = rootUI
	do
		local ok, KeyCapUI = pcall(function() return require(Modules:WaitForChild("KeyCapUI", 5)) end)
		if ok and KeyCapUI then
			local list = Instance.new("UIListLayout")
			list.FillDirection = Enum.FillDirection.Horizontal
			list.HorizontalAlignment = Enum.HorizontalAlignment.Right
			list.VerticalAlignment = Enum.VerticalAlignment.Center
			list.Parent = skipGroup
			skipRow, skipCap = KeyCapUI.hint(skipGroup, "Space", "Hold to skip", 26)
			skipRing, skipStroke = KeyCapUI.ring(skipCap, 60)
			skipStroke.Transparency = 1
		end
	end

	-------------------------------------------------------------------------- world
	local folder = Instance.new("Folder")
	folder.Name = "TLN_Intro"
	S.folder = folder
	local set = root.Set:Clone()
	local O = set:GetAttribute("Origin") or set:GetPivot().Position
	local function L(x, y, z) return O + Vector3.new(x, y, z) end
	set.Parent = folder
	local core = set:FindFirstChild("PileCore")
	local core2
	if core then
		core2 = core:Clone()
		core2.Name = "PileCoreTop"
		core2.Parent = set
	end
	local flickers = {}
	for _, d in ipairs(set:GetDescendants()) do
		if d:IsA("BasePart") and d:GetAttribute("Flicker") then
			local l = d:FindFirstChildWhichIsA("Light")
			if l then table.insert(flickers, { l = l, b = l.Brightness, seed = rr(0, 100) }) end
		end
	end
	local castF = Instance.new("Folder")
	castF.Name = "Cast"
	castF.Parent = folder
	local fxF = Instance.new("Folder")
	fxF.Name = "FX"
	fxF.Parent = folder

	local function fxPart(props)
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		for k, v in pairs(props) do p[k] = v end
		if not p.Parent then p.Parent = fxF end
		return p
	end
	local function emitter(parent, kind)
		local e = Instance.new("ParticleEmitter")
		e.Rate = 0
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-80, 80)
		e.SpreadAngle = Vector2.new(180, 180)
		if kind == "ichor" then
			e.Texture = "rbxasset://textures/particles/smoke_main.dds"
			e.Color = ColorSequence.new(rgb(36, 8, 10), rgb(10, 6, 6))
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1.8) })
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(1, 1) })
			e.Lifetime = NumberRange.new(0.35, 0.7)
			e.Speed = NumberRange.new(6, 16)
			e.Acceleration = Vector3.new(0, -40, 0)
			e.Drag = 2
		elseif kind == "spark" then
			e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			e.Color = ColorSequence.new(rgb(255, 224, 140), rgb(255, 130, 40))
			e.LightEmission = 1
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
			e.Lifetime = NumberRange.new(0.15, 0.45)
			e.Speed = NumberRange.new(25, 55)
			e.Acceleration = Vector3.new(0, -60, 0)
		elseif kind == "dust" then
			e.Texture = "rbxasset://textures/particles/smoke_main.dds"
			e.Color = ColorSequence.new(rgb(90, 84, 78), rgb(50, 48, 46))
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 4) })
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) })
			e.Lifetime = NumberRange.new(0.6, 1.4)
			e.Speed = NumberRange.new(3, 9)
			e.Drag = 2
		elseif kind == "fire" then
			e.Texture = "rbxasset://textures/particles/fire_main.dds"
			e.Color = ColorSequence.new(rgb(255, 230, 160), rgb(255, 80, 20))
			e.LightEmission = 1
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 6), NumberSequenceKeypoint.new(1, 13) })
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
			e.Lifetime = NumberRange.new(0.4, 0.9)
			e.Speed = NumberRange.new(12, 30)
			e.Drag = 4
		elseif kind == "smoke" then
			e.Texture = "rbxasset://textures/particles/smoke_main.dds"
			e.Color = ColorSequence.new(rgb(58, 54, 50), rgb(24, 22, 20))
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 7), NumberSequenceKeypoint.new(1, 24) })
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
			e.Lifetime = NumberRange.new(3.5, 6.5)
			e.Speed = NumberRange.new(4, 12)
			e.Drag = 1.4
			e.Acceleration = Vector3.new(0, 3.5, 0)
		elseif kind == "trail" then
			e.Texture = "rbxasset://textures/particles/smoke_main.dds"
			e.Color = ColorSequence.new(rgb(200, 196, 188), rgb(110, 108, 104))
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 4.5) })
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
			e.Lifetime = NumberRange.new(1.0, 1.8)
			e.Speed = NumberRange.new(0.5, 2)
			e.SpreadAngle = Vector2.new(10, 10)
			e.Rate = 220
		end
		e.Parent = parent
		return e
	end
	local fxHost = {}
	for _, k in ipairs({ "ichor", "spark", "dust" }) do
		local h = fxPart({ Name = "Host_" .. k, Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1 })
		fxHost[k] = { part = h, e = emitter(h, k) }
	end
	local function emitAt(kind, pos, n)
		local h = fxHost[kind]
		h.part.CFrame = CFrame.new(pos)
		h.e:Emit(n)
	end

	-------------------------------------------------------------------------- the gunship
	local heli = root.Gunship:Clone()
	heli.Parent = folder
	local H = { items = {}, parts = {}, cfs = {}, groups = {}, pivots = {} }
	for _, c in ipairs(heli:GetChildren()) do
		if c:IsA("Model") and c.PrimaryPart then H.pivots[c.Name] = c.PrimaryPart.CFrame end
	end
	local function groupOf(p)
		local a = p
		while a.Parent and a.Parent ~= heli do a = a.Parent end
		return a.Name
	end
	local MOVING = { RotorMain = true, RotorTail = true, DoorGunL = true, DoorGunR = true, SpinL = true, SpinR = true }
	for _, p in ipairs(heli:GetDescendants()) do
		if p:IsA("BasePart") then
			local g = groupOf(p)
			local kind = "static"
			if MOVING[g] or g:match("^Missile%d$") then kind = g end
			local rel = p.CFrame
			if kind ~= "static" and H.pivots[g] then rel = H.pivots[g]:ToObjectSpace(p.CFrame) end
			table.insert(H.items, { kind = kind })
			table.insert(H.parts, p)
			table.insert(H.cfs, rel)
		end
	end
	H.rel = table.clone(H.cfs)
	local blinkers = {}
	local lightsF = heli:FindFirstChild("Lights")
	if lightsF then
		for _, p in ipairs(lightsF:GetChildren()) do
			if p:GetAttribute("Blink") then table.insert(blinkers, p) end
		end
	end
	local GUNP = { L = (H.pivots.DoorGunL or CFrame.new(-4, 6.64, -17.68)).Position, R = (H.pivots.DoorGunR or CFrame.new(4, 6.64, -17.68)).Position }
	local SPINP = { L = (H.pivots.SpinL or CFrame.new(-4, 7.12, -17.68)).Position, R = (H.pivots.SpinR or CFrame.new(4, 7.12, -17.68)).Position }
	local MUZZLE_OFF = Vector3.new(0, 0.48, -3.52) -- muzzle in the gun's own frame
	local missileState = {} -- name -> { cf, done }
	-- muzzle flash
	local flash = fxPart({ Name = "MuzzleFlash", Size = Vector3.new(0.9, 0.9, 2.2), Material = Enum.Material.Neon, Color = rgb(255, 206, 130), Transparency = 1 })
	local flashLight = Instance.new("PointLight")
	flashLight.Color = rgb(255, 190, 110)
	flashLight.Range = 26
	flashLight.Brightness = 0
	flashLight.Shadows = false
	flashLight.Parent = flash

	-------------------------------------------------------------------------- the horde
	local ANIM = {}
	do
		local okA, AnimIds = pcall(function() return require(Modules:WaitForChild("AnimIds", 5)) end)
		if okA and AnimIds then
			for k, name in pairs(CLIPS) do
				local e = AnimIds[name]
				local id = type(e) == "table" and e.id or e
				if type(id) == "string" and id ~= "" then
					local a = Instance.new("Animation")
					a.Name = k
					a.AnimationId = id
					ANIM[k] = a
				end
			end
		end
	end
	local templates = {}
	for _, c in ipairs(root.Cast:GetChildren()) do
		if c:IsA("Model") and c:FindFirstChild("HumanoidRootPart") and c:FindFirstChildOfClass("Humanoid") then table.insert(templates, c) end
	end
	local function pickTemplate()
		local t = templates[rnd:NextInteger(1, #templates)]
		if t:GetAttribute("Heavy") and rnd:NextNumber() < 0.7 then t = templates[rnd:NextInteger(1, #templates)] end
		return t
	end
	local HIDE = CFrame.new(O + Vector3.new(0, -400, 0))
	local rigs = {}
	local function newRig(tpl, private)
		local m = (tpl or pickTemplate()):Clone()
		local hrp = m.HumanoidRootPart
		local hum = m:FindFirstChildOfClass("Humanoid")
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = d == hrp
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
				d.Massless = true
			end
		end
		hrp.Transparency = 1
		pcall(function() hum.EvaluateStateMachine = false end)
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		hum.BreakJointsOnDeath = false
		local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator")
		animator.Parent = hum
		hrp.CFrame = HIDE
		m.Parent = castF
		local z = { m = m, hrp = hrp, animator = animator, tracks = {}, state = "hidden", heavy = m:GetAttribute("Heavy") }
		if not private then table.insert(rigs, z) end
		return z
	end
	local function play(z, clip, speed, fade, fromStart)
		if z.curName == clip then
			if speed and z.cur then z.cur:AdjustSpeed(speed) end
			return
		end
		local a = ANIM[clip]
		if not a then return end
		local tr = z.tracks[clip]
		if not tr then
			local ok, t = pcall(function() return z.animator:LoadAnimation(a) end)
			if not ok then return end
			tr = t
			tr.Looped = true
			z.tracks[clip] = tr
		end
		if z.cur then z.cur:Stop(fade or 0.2) end
		tr:Play(fade or 0.2, 1, speed or 1)
		if tr.Length > 0 and not fromStart then tr.TimePosition = rr(0, tr.Length) end
		z.cur, z.curName = tr, clip
	end
	local function stopAnim(z, fade)
		if z.cur then z.cur:Stop(fade or 0.3) end
		z.cur, z.curName = nil, nil
	end

	-- the pile's bodies: rows up the ramp, a second layer on the lower half
	local slots = {}
	do
		local r = Random.new(14)
		local rows = { 0.06, 0.19, 0.32, 0.45, 0.58, 0.71, 0.84, 0.96 }
		for _, v in ipairs(rows) do
			local c = math.max(3, math.floor(7.4 - 3.6 * v + 0.5))
			for j = 1, c do
				local u = -1 + (2 * j - 1) / c + r:NextNumber(-0.07, 0.07)
				table.insert(slots, { u = u * 0.92, v = math.clamp(v + r:NextNumber(-0.03, 0.03), 0.02, 0.98), off = 0.9,
					yaw = r:NextNumber(-0.5, 0.5), roll = r:NextNumber(-0.5, 0.5), back = r:NextNumber() < 0.25 })
			end
		end
		for i = 1, 8 do
			table.insert(slots, { u = r:NextNumber(-0.75, 0.75), v = r:NextNumber(0.1, 0.6), off = 2.3,
				yaw = r:NextNumber(-0.8, 0.8), roll = r:NextNumber(-0.6, 0.6), back = r:NextNumber() < 0.35 })
		end
	end
	local extras = {}
	local MAX_EXTRA, MAX_CLIMB = 14, 10
	local nClimb = 0

	local function bodyCF(pos, n, up, yaw, roll, back, off)
		local vY = CFrame.fromAxisAngle(n, yaw):VectorToWorldSpace(up)
		local vZ = back and -n or n
		local vX = vY:Cross(vZ)
		return CFrame.fromMatrix(O + pos + n * off, vX, vY, vZ) * CFrame.Angles(0, roll, 0)
	end

	local function setRunner(z, initial)
		z.state = "run"
		local x0, z0
		if initial == "close" then
			x0 = rr(-3, 14)
			if math.abs(x0 - 6) < 2.2 then x0 = x0 < 6 and 3.6 or 8.6 end
			z0 = rr(70, 98)
		elseif initial then
			x0, z0 = rr(-19, 19), rr(95, 190)
		else
			x0, z0 = rr(-19, 19), rr(165, 215)
		end
		z.pos = Vector3.new(x0, 3, z0)
		z.target = Vector3.new(rr(-14, 14), 3, rr(4, 13))
		z.speed = rr(15, 21) * (z.heavy and 0.7 or 1)
		play(z, "run", rr(1.0, 1.25))
	end
	local function setCrowd(z, pos)
		z.state = "crowd"
		z.pos = pos
		z.speed = rr(1.6, 3.0)
		z.wob = rr(0, 10)
		z.waitZ = rr(0.3, 4.5)
		play(z, WALKS[rnd:NextInteger(1, 4)], rr(0.9, 1.3))
	end
	local function setClimber(z, u)
		z.state = "climb"
		z.u = math.clamp(u, -0.9, 0.9)
		z.v = 0
		z.goalV = rr(0.5, 0.96)
		z.speed = rr(6, 8.5)
		z.yaw = rr(-0.35, 0.35)
		nClimb += 1
		play(z, "run", rr(1.2, 1.5))
	end
	local function setSlotBody(z, s)
		s.z = z
		z.slot = s
		z.state = "slot"
		if s.back then play(z, "grab", rr(0.5, 0.85)) else play(z, rnd:NextNumber() < 0.6 and "grab" or "attack", rr(0.45, 0.8)) end
	end

	-- build the pool, a few at a time so the join never hitches
	local function buildPool()
		local made = 0
		local function step()
			made += 1
			if made % 10 == 0 then task.wait() end
		end
		for _, s in ipairs(slots) do
			setSlotBody(newRig(), s)
			step()
		end
		for i = 1, 4 do
			local z = newRig()
			local e = { u = rr(-0.6, 0.6), v = rr(0.5, 0.88), off = 2.2, yaw = rr(-0.6, 0.6), roll = rr(-0.5, 0.5), back = false, z = z }
			table.insert(extras, e)
			z.slot = e
			z.state = "extra"
			play(z, "grab", rr(0.6, 1.0))
			step()
		end
		for i = 1, 5 do
			local z = newRig()
			setClimber(z, rr(-0.8, 0.8))
			z.v = rr(0, 0.5)
			step()
		end
		for i = 1, 22 do
			local z = newRig()
			setCrowd(z, Vector3.new(rr(-15, 15), 3, pileBase(H_START) + rr(0.5, 16)))
			step()
		end
		for i = 1, 11 do
			local z = newRig()
			setRunner(z, i <= 5 and "close" or true)
			step()
		end
	end

	-- the rescue: the Noobian (a classic noob: yellow, blue, green) holding the wall with a Makarov,
	-- three of the dead that come over the top after him, and Raijin's rope
	local noob, rope, pflash = nil, nil, nil
	local function buildRescue()
		-- the survivor is one of our JGSDF soldiers (Intro.Survivor = AllyTemplates.Catalog_Soldier);
		-- a classic noob is the fallback if that copy is missing
		local surv = root:FindFirstChild("Survivor")
		if surv then
			noob = newRig(surv, true)
			noob.m.Name = "Survivor"
		else
		local src = root.Cast:FindFirstChild("Anom_Worker") or templates[1]
		local m = src:Clone()
		local junk = {}
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("Accessory") or d:IsA("Clothing") or d:IsA("ShirtGraphic") or d:IsA("BodyColors") or d:IsA("CharacterMesh")
				or (d:IsA("Folder") and d.Name == "AnomalyVisual") or (d:IsA("Decal") and d.Parent and d.Parent.Name == "Head") then
				table.insert(junk, d)
			end
		end
		for _, d in ipairs(junk) do d:Destroy() end
		local YEL, BLU, GRN = rgb(245, 205, 48), rgb(13, 105, 172), rgb(164, 189, 71)
		local bc = Instance.new("BodyColors")
		bc.HeadColor3, bc.LeftArmColor3, bc.RightArmColor3 = YEL, YEL, YEL
		bc.TorsoColor3 = BLU
		bc.LeftLegColor3, bc.RightLegColor3 = GRN, GRN
		bc.Parent = m
		for n, c in pairs({ Head = YEL, ["Left Arm"] = YEL, ["Right Arm"] = YEL, Torso = BLU, ["Left Leg"] = GRN, ["Right Leg"] = GRN }) do
			local p = m:FindFirstChild(n)
			if p then p.Color = c p.Transparency = 0 p.Material = Enum.Material.SmoothPlastic end
		end
		local face = Instance.new("Decal")
		face.Name = "face"
		face.Texture = "rbxasset://textures/face.png"
		face.Parent = m.Head
		m:SetAttribute("Anomaly", nil)
		m:SetAttribute("Heavy", nil)
		m.Name = "Noobian"
		noob = newRig(m, true)
		m:Destroy()
		noob.m.Name = "Noobian"
		end
		-- his M4 (GunKit long-gun grip)
		local wm = ReplicatedStorage.HorrorGame:FindFirstChild("WeaponModel")
		local gt = wm and wm:FindFirstChild("TLN_M4")
		if gt and gt:FindFirstChild("Handle") then
			local g = gt:Clone()
			for _, p in ipairs(g:GetDescendants()) do
				if p:IsA("BasePart") then p.Anchored = false p.CanCollide = false p.CanQuery = false p.CanTouch = false p.Massless = true end
			end
			local arm = noob.m:FindFirstChild("Right Arm")
			local w = Instance.new("Motor6D")
			w.Name = "IntroGrip"
			w.Part0 = arm
			w.Part1 = g.Handle
			w.C0 = CFrame.new(0, -1.0, 0.1) * CFrame.Angles(math.rad(-81), math.rad(-4), 0)
			w.Parent = arm
			g:SetAttribute("GunKit", "TLN_M4")
			g:SetAttribute("WeaponId", "M4")
			g.Parent = noob.m
			noob.gun = g
			noob.muzzle = g:FindFirstChild("End")
			noob.foregrip = g:FindFirstChild("Foregrip") or g:FindFirstChild("Handguard") or g:FindFirstChild("Handle")
			noob.gripMotor = w
		end
		-- three of the dead that come over the top after him (in the horde list: they can be knocked)
		for i = 1, 3 do
			local z = newRig()
			z.state = "wallwait"
			z.wi = i
			z.wallAt = 10.4 + i * 0.55
			z.wx = -4.5 - i * 1.7
		end
		rope = fxPart({ Name = "Rope", Size = Vector3.new(0.36, 0.36, 1), Material = Enum.Material.Fabric, Color = rgb(176, 156, 112), Transparency = 1, CastShadow = true })
		pflash = fxPart({ Name = "PistolFlash", Size = Vector3.new(0.35, 0.35, 0.8), Material = Enum.Material.Neon, Color = rgb(255, 214, 150), Transparency = 1 })
		local pl = Instance.new("PointLight")
		pl.Color = rgb(255, 196, 120)
		pl.Range = 14
		pl.Brightness = 0
		pl.Shadows = false
		pl.Parent = pflash
	end

	-------------------------------------------------------------------------- lighting
	local saved = {}
	local LPROPS = { "ClockTime", "Brightness", "ExposureCompensation", "Ambient", "OutdoorAmbient", "EnvironmentDiffuseScale", "EnvironmentSpecularScale" }
	for _, k in ipairs(LPROPS) do pcall(function() saved[k] = Lighting[k] end) end
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	local atmSaved = atm and { Density = atm.Density, Offset = atm.Offset, Color = atm.Color, Decay = atm.Decay, Glare = atm.Glare, Haze = atm.Haze }
	local fxSaved = {}
	for _, e in ipairs(Lighting:GetChildren()) do
		if e:IsA("DepthOfFieldEffect") or e:IsA("SunRaysEffect") then
			fxSaved[e] = e.Enabled
			e.Enabled = false
		end
	end
	local function applyNight()
		Lighting.ClockTime = 0.35
		Lighting.Brightness = 1.0
		Lighting.ExposureCompensation = -0.05
		Lighting.Ambient = rgb(34, 34, 40)
		Lighting.OutdoorAmbient = rgb(78, 80, 94)
		pcall(function() Lighting.EnvironmentDiffuseScale = 0.25 Lighting.EnvironmentSpecularScale = 0.4 end)
		if atm then
			atm.Density = 0.36
			atm.Offset = 0.12
			atm.Color = rgb(54, 58, 68)
			atm.Decay = rgb(28, 28, 34)
			atm.Glare = 0
			atm.Haze = 1.3
		end
	end
	applyNight()
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "IntroGrade"
	grade.Saturation = -0.28
	grade.Contrast = 0.2
	grade.Brightness = 0.02
	grade.TintColor = rgb(226, 232, 244)
	grade.Parent = camera
	local savedFov = camera.FieldOfView
	UserInputService.MouseIconEnabled = false -- kept off every frame (CrosshairController sets it on mode changes)

	-------------------------------------------------------------------------- sound
	local function newSound(id, vol, looped, speed)
		local s = Instance.new("Sound")
		s.SoundId = id
		s.Volume = vol or 1
		s.Looped = looped or false
		s.PlaybackSpeed = speed or 1
		s.Parent = SoundService
		table.insert(S.sounds, s)
		return s
	end
	local function oneShot(id, vol, speed)
		local s = newSound(id, vol, false, speed)
		s:Play()
		s.Ended:Once(function() s:Destroy() end)
		task.delay(12, function() if s.Parent then s:Destroy() end end)
		return s
	end
	local ambience = newSound(SND.ambience, 0, true)
	local rotor = newSound(SND.rotor, 0, true)
	local gunPool = {}
	for i = 1, 8 do gunPool[i] = newSound(SND.gun, 1.2, false, 1.25) end
	local gunIdx = 0

	-------------------------------------------------------------------------- cleanup
	S.cleanup = function()
		if S.cleaned then return end
		S.cleaned = true
		pcall(function() RunService:UnbindFromRenderStep("TLN_IntroCamera") end)
		for _, c in ipairs(S.conns) do pcall(function() c:Disconnect() end) end
		for _, s in ipairs(S.sounds) do pcall(function() s:Stop() s:Destroy() end) end
		for k, v in pairs(saved) do pcall(function() Lighting[k] = v end) end
		if atm and atmSaved then for k, v in pairs(atmSaved) do pcall(function() atm[k] = v end) end end
		for e, en in pairs(fxSaved) do if e.Parent then e.Enabled = en end end
		pcall(function() grade:Destroy() end)
		camera.FieldOfView = savedFov
		UserInputService.MouseIconEnabled = true -- the title menu is a mouse menu
		pcall(function() folder:Destroy() end)
		_G.INTRO_PLAYING = false
		-- the title menu fades up from its own black; ours goes a moment later
		local g = S.gui
		if g then
			black.BackgroundTransparency = 0
			task.delay(0.45, function() if g.Parent then g:Destroy() end end)
		end
	end

	-------------------------------------------------------------------------- build while the loading screen is up
	buildPool()
	buildRescue()
	folder.Parent = workspace
	do -- preload meshes, textures, clips and sounds (bounded)
		local list = { folder }
		for _, a in pairs(ANIM) do table.insert(list, a) end
		for _, s in ipairs(S.sounds) do table.insert(list, s) end
		local fin = false
		task.spawn(function()
			pcall(function() ContentProvider:PreloadAsync(list) end)
			fin = true
		end)
		local t0 = os.clock()
		while not fin and os.clock() - t0 < 6 do task.wait(0.1) end
	end
	do -- wait for the loading screen to go
		local t0 = os.clock()
		while pg:FindFirstChild("LoadingScreen") and os.clock() - t0 < 25 do task.wait(0.05) end
	end

	-------------------------------------------------------------------------- state
	local t = 0
	local finished = false
	local skipping = false
	local holdSet, holdT = {}, 0
	local shake, shakeHold = 0, 0
	local pitch, roll = 0, 0
	local rotorAng, tailAng, spinAng, spinVel = 0, 0, 0, 0
	local collapseAt = math.huge
	local lastH = -1
	local heliCF = CFrame.new(O + HK[1][2])
	local heliP = HK[1][2]
	local camLook = nil
	local gunFire = false
	local gunAimW = 0
	local nextRound, nextVoice, nextBlink = 0, 0, 0
	local knockCd = 0
	local tracers = {}
	local tracerPool = {}
	local blinkOn = true

	local function pileH(tt)
		if tt >= collapseAt then return lerp(H_FULL, H_LOW, smooth((tt - collapseAt) / 1.3)) end
		if tt < 9 then return lerp(H_START, H_FULL, smooth(tt / 9)) end
		return H_FULL + math.sin(tt * 2.3) * 0.06
	end
	local function gunAim(tt)
		local s = tt - GUN_ON
		local Hc = pileH(tt)
		return Vector3.new(math.sin(s * 1.25) * 8, Hc * (0.55 + math.sin(s * 0.8 + 1) * 0.25), pileBase(Hc) * (0.45 + math.cos(s * 1.05) * 0.2))
	end

	-- knock a body off the pile (or the crowd) into a tumble
	local function release(z)
		if z.state == "climb" then nClimb -= 1 end
		if z.slot then
			z.slot.z = nil
			for i, e in ipairs(extras) do if e == z.slot then table.remove(extras, i) break end end
			z.slot = nil
		end
	end
	local function knock(z, vel)
		if z.state == "fall" or z.state == "hidden" or z.state == "over" then return end
		release(z)
		z.state = "fall"
		z.cf = z.hrp.CFrame
		z.vel = vel
		z.spin = Vector3.new(rr(-1, 1), rr(-1, 1), rr(-1, 1)).Unit * rr(4, 10)
		z.bounced = false
		play(z, HITS[rnd:NextInteger(1, 3)], rr(1.1, 1.5), 0.05)
	end
	local function bodyPos(z) return z.hrp.Position - O end

	-- tracers
	local function tracer(from, to)
		local p = table.remove(tracerPool)
		if not p then
			p = fxPart({ Name = "Tracer", Size = Vector3.new(0.16, 0.16, 7), Material = Enum.Material.Neon, Color = rgb(255, 200, 120) })
		end
		p.Transparency = 0.05
		local d = (to - from)
		table.insert(tracers, { p = p, from = from, dir = d.Unit, len = d.Magnitude, s = 0, to = to })
	end

	-- explosions
	local function explosion(pos, power)
		local ball = fxPart({ Name = "Fireball", Shape = Enum.PartType.Ball, Size = Vector3.one * 5, CFrame = CFrame.new(pos), Material = Enum.Material.Neon, Color = rgb(255, 176, 80) })
		local light = Instance.new("PointLight")
		light.Color = rgb(255, 150, 70)
		light.Range = 70
		light.Brightness = 9
		light.Shadows = true
		light.Parent = ball
		tw(ball, 0.45, { Size = Vector3.one * 22 * power, Transparency = 1 })
		tw(light, 1.6, { Brightness = 0 })
		local host = fxPart({ Name = "Blast", Size = Vector3.new(0.5, 0.5, 0.5), CFrame = CFrame.new(pos), Transparency = 1 })
		emitter(host, "fire"):Emit(math.floor(34 * power))
		emitter(host, "smoke"):Emit(math.floor(26 * power))
		local sp = emitter(host, "spark")
		sp.Speed = NumberRange.new(40, 90)
		sp:Emit(math.floor(50 * power))
		emitter(host, "ichor"):Emit(40)
		-- what keeps burning afterwards
		local burn = fxPart({ Name = "Burn", Size = Vector3.new(0.5, 0.5, 0.5), CFrame = CFrame.new(pos.X, O.Y + 1, pos.Z), Transparency = 1 })
		local f = emitter(burn, "fire")
		f.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3.5), NumberSequenceKeypoint.new(1, 0.6) })
		f.Speed = NumberRange.new(3, 7)
		f.SpreadAngle = Vector2.new(25, 25)
		f.Lifetime = NumberRange.new(0.6, 1.3)
		f.Acceleration = Vector3.new(0, 8, 0)
		f.Rate = 50
		local sm = emitter(burn, "smoke")
		sm.Rate = 7
		local bl = Instance.new("PointLight")
		bl.Color = rgb(255, 130, 50)
		bl.Range = 34
		bl.Brightness = 3
		bl.Parent = burn
		table.insert(flickers, { l = bl, b = 3, seed = rr(0, 100) })
		-- scorch
		fxPart({ Name = "Scorch", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.1, 16 * power, 16 * power),
			CFrame = CFrame.new(pos.X, O.Y + 0.05, pos.Z) * CFrame.Angles(0, 0, math.rad(90)), Color = rgb(14, 12, 11), Material = Enum.Material.Slate, Transparency = 0.15 })
		oneShot(SND.boom, 2.6, rr(0.92, 1.04))
		oneShot(SND.blast, 1.8, rr(0.9, 1.05))
		shake = math.max(shake, 1.6 * power)
		-- fling what's near
		for _, z in ipairs(rigs) do
			if z.state ~= "hidden" and z.state ~= "over" then
				local d = z.hrp.Position - pos
				local dist = d.Magnitude
				if dist < 16 * power then
					local k = 1 - dist / (16 * power)
					local flat = Vector3.new(d.X, 0, d.Z)
					flat = flat.Magnitude > 0.1 and flat.Unit or Vector3.new(rr(-1, 1), 0, 1).Unit
					local v = flat * rr(22, 42) * (0.5 + k) + Vector3.new(0, rr(26, 46) * (0.4 + k), 0)
					if z.state == "corpse" then z.state = "crowd" end
					knock(z, v)
				end
			end
		end
	end

	-- one-shot events
	local EVENTS = {
		{ 0.15, function()
			tw(black, 1.6, { BackgroundTransparency = 1 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
			ambience.Volume = 0
			ambience:Play()
			tw(ambience, 2.5, { Volume = 0.55 })
		end },
		{ 1.2, function() tw(skipGroup, 0.6, { GroupTransparency = 0.15 }) end },
		{ 5.3, function()
			tw(capPlace, 1.4, { TextTransparency = 0.05 })
			tw(capTime, 1.9, { TextTransparency = 0.25 })
		end },
		{ 7.0, function() rotor.Volume = 0 rotor:Play() end },
		{ 8.2, function()
			tw(capPlace, 0.6, { TextTransparency = 1 })
			tw(capTime, 0.6, { TextTransparency = 1 })
		end },
		{ 9.9, function() S.say("HQ", "Raijin 1-1, survivor on the north wall. Get him out.", 1.9) end },
		{ 12.5, function() S.say("RAIJIN 1-1", "Rope's out. Jump!", 1.3) end },
		{ 16.6, function() S.say("RAIJIN 1-1", "Survivor aboard. He's on the gun.", 1.5) end },
		{ 19.3, function() S.say("RAIJIN 1-1", "Rifle. Rifle.", 1.3) end },
		{ 22.4, function() oneShot(SND.wind, 1.2, 0.8) end },
		{ 24.9, function() S.logo() end },
		{ 29.2, function()
			tw(logo, 0.8, { GroupTransparency = 1 })
			tw(black, 1.0, { BackgroundTransparency = 0 }, Enum.EasingStyle.Sine, Enum.EasingDirection.In)
			tw(skipGroup, 0.5, { GroupTransparency = 1 })
			for _, s in ipairs({ ambience, rotor }) do tw(s, 1.1, { Volume = 0 }) end
		end },
	}
	for _, m in ipairs(MISSILES) do
		table.insert(EVENTS, { m.at, function()
			missileState[m.name] = { t0 = t, from = nil, target = O + m.target }
			oneShot(SND.launch, 1.6, rr(0.95, 1.05))
		end })
	end
	table.sort(EVENTS, function(a, b) return a[1] < b[1] end)
	local nextEvent = 1

	S.say = function(tag, line, hold)
		radioTag.Text = tag
		radioLine.Text = line
		radioLine.MaxVisibleGraphemes = 0
		radioTag.TextTransparency = 1
		radioLine.TextTransparency = 0.05
		tw(radioTag, 0.25, { TextTransparency = 0.05 })
		local n = utf8.len(line) or #line
		task.spawn(function()
			for i = 1, n do
				if S.cleaned then return end
				radioLine.MaxVisibleGraphemes = i
				task.wait(0.028)
			end
			task.wait(hold or 1.6)
			if S.cleaned or radioLine.Text ~= line then return end
			tw(radioTag, 0.4, { TextTransparency = 1 })
			tw(radioLine, 0.4, { TextTransparency = 1 })
		end)
	end
	S.logo = function()
		oneShot(SND.taiko, 1.3)
		oneShot(SND.impact, 1.1, 0.9)
		shake = math.max(shake, 0.5)
		tw(dim, 1.6, { BackgroundTransparency = 0.42 })
		tw(grade, 2.0, { Brightness = -0.12, Saturation = -0.55 })
		logo.GroupTransparency = 1
		logoScale.Scale = 1.12
		tw(logo, 1.1, { GroupTransparency = 0 }, Enum.EasingStyle.Quad)
		tw(logoScale, 2.2, { Scale = 1.0 }, Enum.EasingStyle.Quint)
		task.delay(0.55, function() if not S.cleaned then tw(lRule, 1.0, { Size = UDim2.fromOffset(520, 3) }, Enum.EasingStyle.Quart) end end)
		task.delay(1.1, function() if not S.cleaned then tw(lCredit, 1.2, { TextTransparency = 0.12 }) end end)
	end

	-------------------------------------------------------------------------- input (skip)
	local SKIP_KEYS = { [Enum.KeyCode.Space] = true, [Enum.KeyCode.Return] = true, [Enum.KeyCode.KeypadEnter] = true, [Enum.KeyCode.ButtonA] = true }
	local function skipKey(inp)
		if SKIP_KEYS[inp.KeyCode] then return inp.KeyCode end
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then return inp.UserInputType end
		return nil
	end
	table.insert(S.conns, UserInputService.InputBegan:Connect(function(inp)
		local k = skipKey(inp)
		if k then holdSet[k] = true end
	end))
	table.insert(S.conns, UserInputService.InputEnded:Connect(function(inp)
		local k = skipKey(inp)
		if k then holdSet[k] = nil end
	end))
	local function skip()
		if skipping then return end
		skipping = true
		tw(black, 0.45, { BackgroundTransparency = 0 }, Enum.EasingStyle.Sine)
		for _, s in ipairs({ ambience, rotor }) do tw(s, 0.45, { Volume = 0 }) end
		task.delay(0.5, function() finished = true end)
	end

	-------------------------------------------------------------------------- per frame: the horde
	local GRAV = Vector3.new(0, -72, 0)
	local function updateHorde(dt, Hc)
		local n, up = pileFrame(Hc)
		local Hmoved = math.abs(Hc - lastH) > 0.002
		local base = pileBase(Hc)
		local R = pileRun(Hc)
		local slopeLen = math.sqrt(Hc * Hc + R * R)
		for _, z in ipairs(rigs) do
			local st = z.state
			if st == "slot" or st == "extra" then
				if Hmoved or not z.placed then
					local s = z.slot
					z.hrp.CFrame = bodyCF(surface(s.u, s.v, Hc), n, up, s.yaw, s.roll, s.back, s.off)
					z.placed = true
				end
			elseif st == "wallwait" then
				if t >= z.wallAt then
					z.state = "wall"
					z.wt = 0
					play(z, "grab", rr(0.9, 1.2))
				end
			elseif st == "wall" then
				-- over the crest, then along the wall top after the Noobian (they face -X)
				z.wt += dt
				if z.wt < 0.5 then
					local a = smooth(z.wt / 0.5)
					z.hrp.CFrame = CFrame.new(O + Vector3.new(z.wx, WALL_TOP + 1 + a * 2, 1.4 - a * 1.45)) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(-0.7 * (1 - a), 0, 0)
				else
					local goal = math.max((S.noobX or -14.5) + 2.0 + z.wi * 1.9, -17)
					z.wx += math.clamp(goal - z.wx, -2.3 * dt, 0)
					z.hrp.CFrame = CFrame.new(O + Vector3.new(z.wx, WALL_TOP + 3, -0.05)) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(-0.12, 0, math.sin(t * 5 + z.wi) * 0.07)
				end
				if t >= 14.5 + z.wi * 0.14 then knock(z, Vector3.new(rr(-4, 2), rr(5, 10), rr(7, 13))) end
			elseif st == "run" then
				local tgt = Vector3.new(z.target.X, 3, math.max(z.target.Z, base + 3))
				local d = tgt - z.pos
				local dist = d.Magnitude
				if dist < 1.2 then
					setCrowd(z, z.pos)
				else
					local step = d.Unit * math.min(dist, z.speed * dt)
					z.pos += step
					z.hrp.CFrame = CFrame.lookAt(O + z.pos, O + z.pos + Vector3.new(step.X, 0, step.Z)) * CFrame.Angles(-0.22, 0, 0)
				end
			elseif st == "crowd" then
				z.wob += dt
				local tgt = Vector3.new(math.clamp(z.pos.X * 0.98, -halfW(0) * 0.85, halfW(0) * 0.85), 3, base + 0.3)
				local d = tgt - z.pos
				local dist = Vector3.new(d.X, 0, d.Z).Magnitude
				if dist < 1.0 then
					if nClimb < MAX_CLIMB and (Hc >= H_OVER or #extras < MAX_EXTRA) and t < collapseAt then
						setClimber(z, z.pos.X / halfW(0))
					else
						if z.curName ~= "attack" then play(z, "attack", rr(0.7, 1.0)) end
						z.hrp.CFrame = CFrame.new(O + Vector3.new(z.pos.X, 3, base + 0.6 + z.waitZ)) * CFrame.Angles(-0.35, 0, 0)
					end
				else
					local dir = Vector3.new(d.X + math.sin(z.wob * 1.7) * 0.6, 0, d.Z).Unit
					z.pos += dir * z.speed * dt
					z.pos = Vector3.new(z.pos.X, 3, z.pos.Z)
					z.hrp.CFrame = CFrame.lookAt(O + z.pos, O + z.pos + dir) * CFrame.Angles(-0.12, 0, 0)
				end
			elseif st == "climb" then
				z.v += (z.speed / math.max(slopeLen, 1)) * dt
				z.u = math.clamp(z.u + math.sin(t * 2 + z.speed) * 0.05 * dt, -0.9, 0.9)
				if Hc < H_OVER and z.v >= z.goalV and #extras < MAX_EXTRA then
					nClimb -= 1
					local e = { u = z.u, v = z.goalV, off = 2.2, yaw = z.yaw, roll = rr(-0.4, 0.4), back = false, z = z }
					table.insert(extras, e)
					z.slot = e
					z.state = "extra"
					z.placed = false
					play(z, "grab", rr(0.6, 1.0))
				elseif z.v >= 1 then
					if Hc >= H_OVER then
						nClimb -= 1
						z.state = "over"
						z.ot = 0
						z.p0 = z.hrp.CFrame
						z.x = z.hrp.Position.X - O.X
					else
						z.v = 1
					end
				else
					local bob = math.abs(math.sin(t * 9 + z.speed)) * 0.25
					z.hrp.CFrame = bodyCF(surface(z.u, math.min(z.v, 1), Hc), n, up, z.yaw, 0, false, 2.0 + bob) * CFrame.Angles(0.55, 0, 0)
				end
			elseif st == "over" then
				-- over the crest, then drop down the army side out of sight
				z.ot += dt
				local crest = CFrame.new(O + Vector3.new(z.x, WALL_TOP + 2.8, 0.3)) * CFrame.Angles(-1.1, 0, 0)
				if z.ot < 0.35 then
					z.hrp.CFrame = z.p0:Lerp(crest, smooth(z.ot / 0.35))
				elseif z.ot < 1.1 then
					local a = (z.ot - 0.35) / 0.75
					z.hrp.CFrame = crest * CFrame.new(0, -a * a * 14, -a * 3) * CFrame.Angles(-a * 2.2, 0, a * 0.6)
				else
					setRunner(z, false)
				end
			elseif st == "fall" then
				z.vel += GRAV * dt
				local p = z.cf.Position - O + z.vel * dt
				if p.Z < WALL_FACE + 0.9 and p.Y < WALL_TOP and z.vel.Z < 0 then
					p = Vector3.new(p.X, p.Y, WALL_FACE + 0.9)
					z.vel = Vector3.new(z.vel.X, z.vel.Y, -z.vel.Z * 0.3)
				end
				local rot = z.cf.Rotation
				if z.spin.Magnitude > 0.01 then rot = CFrame.fromAxisAngle(z.spin.Unit, z.spin.Magnitude * dt) * rot end
				local g = math.max(0, pileY(p.X, p.Z, Hc))
				if p.Y - 0.9 <= g and z.vel.Y < 0 then
					if not z.bounced and z.vel.Magnitude > 22 then
						z.bounced = true
						z.vel = Vector3.new(z.vel.X * 0.45, -z.vel.Y * 0.28, z.vel.Z * 0.45)
						z.spin *= 0.5
						p = Vector3.new(p.X, g + 0.9, p.Z)
						emitAt("dust", O + p, 3)
					else
						-- settle flat on the road (or the pile)
						local look = rot.UpVector
						look = Vector3.new(look.X, 0, look.Z)
						if look.Magnitude < 0.1 then look = Vector3.new(0, 0, 1) end
						look = look.Unit
						local vZ = rnd:NextNumber() < 0.5 and Vector3.yAxis or -Vector3.yAxis
						local vX = look:Cross(vZ)
						z.hrp.CFrame = CFrame.fromMatrix(O + Vector3.new(p.X, g + 0.75, p.Z), vX, look, vZ)
						z.state = "corpse"
						stopAnim(z, 0.4)
						emitAt("dust", O + Vector3.new(p.X, g + 0.3, p.Z), 4)
						z.cf = nil
					end
				end
				if z.state == "fall" then
					z.cf = CFrame.new(O + p) * rot
					z.hrp.CFrame = z.cf
				end
			end
		end
		lastH = Hc
	end

	-------------------------------------------------------------------------- per frame: the gunship
	local function updateHeli(dt)
		local h = 1 / 30
		local p = heliPos(t)
		local pa, pb = heliPos(t + h), heliPos(t - h)
		local v = (pa - pb) / (2 * h)
		local acc = (pa - 2 * p + pb) / (h * h)
		local yaw = keyYaw(t)
		local spd = Vector3.new(v.X, 0, v.Z).Magnitude
		if spd > 18 and (t < 11.2 or t > 20.9) then
			local ty = math.atan2(-v.X, -v.Z)
			if ty < 0 then ty += 2 * math.pi end
			yaw = lerp(yaw, ty, clamp01((spd - 18) / 20))
		end
		local fwd = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
		local right = Vector3.new(math.cos(yaw), 0, -math.sin(yaw))
		local pT = math.clamp(-acc:Dot(fwd) * 0.011, -0.3, 0.26) + math.clamp(-v:Dot(fwd) * 0.0032, -0.2, 0.08)
		local rT = math.clamp(-acc:Dot(right) * 0.011, -0.42, 0.42)
		pitch = lerp(pitch, pT, clamp01(dt * 2.5))
		roll = lerp(roll, rT, clamp01(dt * 2.5))
		local bob = Vector3.new(math.sin(t * 0.9) * 0.25, math.sin(t * 1.7) * 0.35, 0)
		heliP = p
		heliCF = CFrame.new(O + p + bob) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, roll)
		S.heliVel = v

		rotorAng = (rotorAng + dt * 13) % (2 * math.pi)
		tailAng = (tailAng + dt * 42) % (2 * math.pi)
		spinVel = lerp(spinVel, gunFire and 70 or 0, clamp01(dt * (gunFire and 3 or 1.2)))
		spinAng = (spinAng + spinVel * dt) % (2 * math.pi)

		-- door guns: stowed forward, swung out onto the pile while firing
		local want = (t >= GUN_ON - 0.45 and t < GUN_OFF + 0.4) and 1 or 0
		gunAimW = lerp(gunAimW, want, clamp01(dt * 4))
		local aimWorld = O + gunAim(t)
		local function gunRot(side, pivot)
			local pw = heliCF * pivot
			local dirL = heliCF:VectorToObjectSpace((aimWorld - pw).Unit)
			if side == "R" then dirL = Vector3.new(math.abs(dirL.X) * 0.3 + 0.7, -0.25, -0.4).Unit end
			local rest = Vector3.new(side == "L" and -0.15 or 0.15, -0.05, -1).Unit
			local d = rest:Lerp(dirL, gunAimW)
			if d.Magnitude < 0.05 then d = rest end
			return CFrame.new(pivot) * CFrame.lookAt(Vector3.zero, d.Unit, Vector3.yAxis)
		end
		local gunL = heliCF * gunRot("L", GUNP.L)
		local gunR = heliCF * gunRot("R", GUNP.R)
		S.gunL = gunL
		local G = {
			static = heliCF,
			RotorMain = heliCF * (H.pivots.RotorMain or CFrame.new()) * CFrame.Angles(0, rotorAng, 0),
			RotorTail = heliCF * (H.pivots.RotorTail or CFrame.new()) * CFrame.fromAxisAngle(Vector3.new(0.93969, 0.34202, 0), tailAng),
			DoorGunL = gunL,
			DoorGunR = gunR,
			SpinL = gunL * CFrame.new(SPINP.L - GUNP.L) * CFrame.fromAxisAngle(Vector3.new(0, 0, -1), spinAng),
			SpinR = gunR * CFrame.new(SPINP.R - GUNP.R) * CFrame.fromAxisAngle(Vector3.new(0, 0, -1), spinAng * 0.2),
		}
		-- missiles: on the rails, in flight, or gone
		for name, pv in pairs(H.pivots) do
			if name:match("^Missile%d$") then
				local ms = missileState[name]
				if not ms then
					G[name] = heliCF * pv
				elseif ms.done then
					G[name] = HIDE
				else
					if not ms.from then
						ms.from = heliCF * pv
						local mp = heli:FindFirstChild(name)
						if mp and mp.PrimaryPart then
							ms.trail = emitter(mp.PrimaryPart, "trail")
							local ml = Instance.new("PointLight")
							ml.Color = rgb(255, 170, 90)
							ml.Range = 14
							ml.Brightness = 4
							ml.Parent = mp.PrimaryPart
							ms.light = ml
						end
					end
					local a = (t - ms.t0)
					local DUR = 0.6
					local s = clamp01(a / DUR)
					local p0 = ms.from.Position + Vector3.new(0, -0.8 * clamp01(a / 0.12), 0)
					local ctrl = p0 + ms.from.LookVector * 14
					local e = s * s
					local pos = (1 - e) * (1 - e) * p0 + 2 * (1 - e) * e * ctrl + e * e * ms.target
					local ahead = (1 - e) * ctrl + e * ms.target - pos
					if ahead.Magnitude < 0.01 then ahead = ms.from.LookVector end
					G[name] = CFrame.lookAt(pos, pos + ahead)
					if s >= 1 then
						ms.done = true
						if ms.trail then ms.trail.Enabled = false end
						if ms.light then ms.light.Enabled = false end
						if collapseAt == math.huge then collapseAt = t end
						explosion(ms.target, name == "Missile1" and 1.0 or 1.15)
						G[name] = HIDE
					end
				end
			end
		end
		for i, it in ipairs(H.items) do
			H.cfs[i] = (G[it.kind] or heliCF) * H.rel[i]
		end
		workspace:BulkMoveTo(H.parts, H.cfs, Enum.BulkMoveMode.FireCFrameChanged)
		-- blinking beacons
		if t >= nextBlink then
			nextBlink = t + 0.55
			blinkOn = not blinkOn
			for _, b in ipairs(blinkers) do
				b.Transparency = blinkOn and 0 or 1
				local l = b:FindFirstChildWhichIsA("Light")
				if l then l.Enabled = blinkOn end
			end
		end
	end

	-------------------------------------------------------------------------- per frame: the minigun
	local function updateGun(dt, Hc)
		gunFire = (t >= GUN_ON and t < GUN_OFF) and not skipping
		local muzzle = S.gunL and (S.gunL * MUZZLE_OFF) or nil
		if gunFire and muzzle then
			local on = rnd:NextNumber() < 0.65
			flash.CFrame = S.gunL * CFrame.new(MUZZLE_OFF + Vector3.new(0, 0, -1.1)) * CFrame.Angles(0, 0, rr(0, 6.28))
			flash.Transparency = on and 0.1 or 1
			flash.Size = Vector3.new(rr(0.6, 1.1), rr(0.6, 1.1), rr(1.4, 2.8))
			flashLight.Brightness = on and 3.5 or 1
			while t >= nextRound do
				nextRound = math.max(nextRound + 1 / 30, t - 0.1)
				local aim = gunAim(t)
				local ix = aim.X + rr(-3.4, 3.4)
				local iz = aim.Z + rr(-3.2, 3.2)
				local iy = math.max(pileY(ix, iz, Hc), 0) + 0.7
				local hit = Vector3.new(ix, iy, iz)
				tracer(muzzle, O + hit)
			end
			if t >= (S.nextGunSnd or 0) then
				S.nextGunSnd = t + 1 / 20
				gunIdx = gunIdx % #gunPool + 1
				local s = gunPool[gunIdx]
				local near = (camera.CFrame.Position - muzzle).Magnitude
				s.Volume = math.clamp(1.9 * 30 / (near + 20), 0.25, 1.6)
				s.PlaybackSpeed = 1.25 * rr(0.97, 1.03)
				s.TimePosition = 0
				s:Play()
			end
		else
			flash.Transparency = 1
			flashLight.Brightness = 0
			nextRound = t
		end
		-- tracers in flight
		knockCd -= dt
		for i = #tracers, 1, -1 do
			local tr = tracers[i]
			tr.s += 820 * dt
			if tr.s >= tr.len then
				tr.p.Transparency = 1
				tr.p.CFrame = HIDE
				table.insert(tracerPool, tr.p)
				table.remove(tracers, i)
				-- impact: ichor and sparks, and maybe a body off the pile
				if rnd:NextNumber() < 0.55 then emitAt("ichor", tr.to, 5) else emitAt("spark", tr.to, 4) end
				if rnd:NextNumber() < 0.25 then emitAt("dust", tr.to, 1) end
				if knockCd <= 0 then
					local best, bd = nil, 3.0
					for _, z in ipairs(rigs) do
						local st = z.state
						if st == "slot" or st == "extra" or st == "climb" or st == "crowd" then
							local d = (z.hrp.Position - tr.to).Magnitude
							if d < bd then best, bd = z, d end
						end
					end
					if best and rnd:NextNumber() < 0.45 then
						knockCd = 0.09
						knock(best, tr.dir * rr(8, 16) + Vector3.new(rr(-5, 5), rr(9, 18), rr(9, 17)))
						emitAt("ichor", best.hrp.Position, 10)
					end
				end
			else
				local head = tr.from + tr.dir * tr.s
				local len = math.min(7, tr.s)
				tr.p.Size = Vector3.new(0.16, 0.16, math.max(0.5, len))
				tr.p.CFrame = CFrame.lookAt(head - tr.dir * len * 0.5, head)
			end
		end
	end

	-------------------------------------------------------------------------- per frame: camera
	local function smoothLook(target, rate, dt)
		if not camLook then camLook = target end
		camLook = camLook:Lerp(target, clamp01(dt * rate))
		return camLook
	end
	-------------------------------------------------------------------------- per frame: the Noobian and the rope
	local climbFrom = nil
	-- turn an R6 shoulder so the arm points at a world position (overrides the clip this frame)
	local function pointArm(torso, jointName, target)
		local j = torso:FindFirstChild(jointName)
		if not (j and j:IsA("Motor6D")) then return end
		local J = torso.CFrame * j.C0
		local d = target - J.Position
		if d.Magnitude < 0.05 then return end
		local dj = J:VectorToObjectSpace(d.Unit)
		local d0 = j.C1.Rotation:Inverse() * Vector3.new(0, -1, 0)
		local axis = d0:Cross(dj)
		local ang = math.acos(math.clamp(d0:Dot(dj), -1, 1))
		if axis.Magnitude < 1e-4 then
			j.Transform = ang > 1 and CFrame.Angles(0, 0, math.pi) or CFrame.new()
		else
			j.Transform = CFrame.fromAxisAngle(axis.Unit, ang)
		end
	end
	local function ropeLen()
		if t < T_ROPE then return 0 end
		if t < T_HANG + 0.1 then return math.min(ROPE_LEN, (t - T_ROPE) * 34) end
		if t < T_CLIMB then return lerp(ROPE_LEN, 2.2, smooth((t - T_HANG - 0.1) / (T_CLIMB - T_HANG - 0.1))) end
		return math.max(0, 2.2 - (t - T_CLIMB) * 4)
	end
	-- R6 base joint frames (matching RemoteWeaponPose / BodyIKController) for gentle rifle aim pitch
	local NECK_BASE = CFrame.new(0, 1, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0)
	local RS_BASE   = CFrame.new(1, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0)
	local LS_BASE   = CFrame.new(-1, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0)
	local noobPitch = 0
	-- Left-hand support lock onto the M4 foregrip (matching TwoHandGrip.solve) so the new R6 rifle animations stay locked two-handed while aiming/shooting!
	local function lockLeftForegrip(torso, gun, foregrip)
		local sh = torso:FindFirstChild("Left Shoulder")
		if not (sh and sh:IsA("Motor6D")) then return end
		local handle = gun and gun:FindFirstChild("Handle")
		if not handle then return end
		local target = (foregrip and foregrip ~= handle) and foregrip.Position or (handle.CFrame * CFrame.new(0, 0.05, -1.2)).Position
		local J = torso.CFrame * sh.C0
		local REACH = 2.0
		if (target - J.Position).Magnitude > REACH then
			local near = (handle.CFrame * CFrame.new(0, 0.05, -0.45)).Position
			for i = 1, 8 do
				local p = target:Lerp(near, i / 8)
				if (p - J.Position).Magnitude <= REACH then target = p break end
				if i == 8 then target = p end
			end
		end
		local hand0 = sh.C1:Inverse() * Vector3.new(0, -1, 0)
		local want = J:PointToObjectSpace(target)
		if want.Magnitude < 0.2 then return end
		local a, b = hand0.Unit, want.Unit
		local axis = a:Cross(b)
		local angle = math.acos(math.clamp(a:Dot(b), -1, 1))
		local rot = axis.Magnitude > 1e-4 and CFrame.fromAxisAngle(axis.Unit, angle) or CFrame.identity
		local stretch = math.clamp(want.Magnitude - hand0.Magnitude, 0, 0.45)
		sh.Transform = CFrame.new(b * stretch) * rot
	end
	local function playShotOverlay(z)
		local a = ANIM.rShoot
		if not a then return end
		local tr = z.tracks.rShoot
		if not tr then
			local ok, tTrack = pcall(function() return z.animator:LoadAnimation(a) end)
			if not ok or not tTrack then return end
			tr = tTrack
			tr.Looped = false
			tr.Priority = Enum.AnimationPriority.Action2
			z.tracks.rShoot = tr
		end
		tr:Play(0.04, 1, 1.15)
	end
	local function updateNoob(dt)
		if not noob then return end
		local anchorW = (heliCF * CFrame.new(ROPE_ANCHOR)).Position
		local Lr = ropeLen()
		local swing = (t > T_HANG and t < T_CLIMB) and 0.9 or 0.35
		local bottom = anchorW - Vector3.new(0, Lr, 0) + Vector3.new(math.sin(t * 2.1) * swing, 0, math.cos(t * 1.7) * swing * 0.7)
		if Lr > 0.05 then
			rope.Transparency = 0
			rope.Size = Vector3.new(0.36, 0.36, Lr)
			rope.CFrame = CFrame.lookAt(anchorW, bottom) * CFrame.new(0, 0, -Lr / 2)
		else
			rope.Transparency = 1
		end
		local cf, clip, speed, fromStart = nil, "rAim", 1, false
		local p, face
		if t < 4.8 then
			p = O + NOOB_A
			face = O + Vector3.new(1, 0, 10)
			clip = "rIdle" -- new Dec 17 Blender R6 two-handed rifle hold!
		elseif t < 8.3 then
			p = O + NOOB_A
			face = S.aimAt or (O + Vector3.new(1, 0, 10))
			clip = "rAim"
		elseif t < 9.6 then
			p = O + NOOB_A:Lerp(NOOB_B, smooth((t - 8.3) / 1.3))
			face = S.aimAt or (O + Vector3.new(-1, 0, 8))
			clip = "rBack" -- new Dec 17 Blender R6 rifle walk-back!
		elseif t < T_RUN then
			p = O + NOOB_B
			face = (S.nearWalker and S.nearWalker.state == "wall") and S.nearWalker.hrp.Position or (S.aimAt or (O + Vector3.new(-4, 0, 3)))
			clip = "rAim"
		elseif t < T_JUMP then
			p = O + NOOB_B:Lerp(NOOB_J, (t - T_RUN) / (T_JUMP - T_RUN))
			face = p + Vector3.new(-1, 0, -0.25)
			clip, speed = "rSprint", 1.15 -- new R6 rifle sprint with M4!
		elseif t < T_HANG then
			local a = (t - T_JUMP) / (T_HANG - T_JUMP)
			local hang = bottom - Vector3.new(0, 3.4, 0)
			p = (O + NOOB_J):Lerp(hang, a) + Vector3.new(0, math.sin(a * math.pi) * 2.4, 0)
			face = p + Vector3.new(-0.3, 0, -1)
			clip, fromStart = "jump", true
		elseif t < T_CLIMB then
			p = bottom - Vector3.new(0, 3.4, 0)
			local toHeli = Vector3.new(heliCF.Position.X - p.X, 0, heliCF.Position.Z - p.Z)
			face = p + (toHeli.Magnitude > 0.1 and toHeli.Unit or Vector3.new(0, 0, -1))
			clip = "fall"
		elseif t < T_GUN then
			if not climbFrom then climbFrom = noob.hrp.CFrame end
			cf = climbFrom:Lerp(heliCF * GUNNER, smooth((t - T_CLIMB) / (T_GUN - T_CLIMB)))
			clip, fromStart = "vault", true
		else
			cf = heliCF * GUNNER
			clip = "gunner"
		end
		if not cf then cf = CFrame.lookAt(p, Vector3.new(face.X, p.Y, face.Z)) end
		noob.hrp.CFrame = cf
		S.noobX = noob.hrp.Position.X - O.X
		play(noob, clip, speed, 0.15, fromStart)
		-- Let the new R6 rifle hold/walk/sprint animations drive his arms cleanly!
		-- Apply gentle vertical aim pitch on C0 while engaging targets on the wall, and lock left hand to M4 foregrip
		-- during aiming/shooting; keep pointArm only for rope-grabbing and M134 door-gun spade grips.
		local torso = noob.m:FindFirstChild("Torso")
		if torso then
			local neck = torso:FindFirstChild("Neck")
			local rs = torso:FindFirstChild("Right Shoulder")
			local ls = torso:FindFirstChild("Left Shoulder")
			local wantPitch = 0
			if t >= 4.8 and t < T_RUN then
				local aim = S.aimAt or (O + Vector3.new(0, 6, 9))
				local shPos = (torso.CFrame * CFrame.new(0, 0.6, 0)).Position
				local dv = aim - shPos
				local horiz = math.max(0.5, Vector3.new(dv.X, 0, dv.Z).Magnitude)
				wantPitch = math.clamp(math.atan2(dv.Y, horiz), math.rad(-34), math.rad(16))
			end
			noobPitch += (wantPitch - noobPitch) * math.min(1, dt * 10)
			if neck and neck:IsA("Motor6D") then
				neck.C0 = NECK_BASE * CFrame.Angles(-math.clamp(noobPitch, math.rad(-22), math.rad(24)), 0, 0)
			end
			if rs and rs:IsA("Motor6D") then
				rs.C0 = RS_BASE * CFrame.Angles(0, 0, noobPitch)
			end
			if ls and ls:IsA("Motor6D") then
				ls.C0 = LS_BASE * CFrame.Angles(0, 0, -noobPitch)
			end
			local rT, lT
			if t >= T_JUMP and t < T_CLIMB then
				rT = bottom + Vector3.new(0, 2, 0)
				lT = rT
				S.arms = { mode = "point", torso = torso, r = rT, l = lT }
			elseif t >= T_GUN and S.gunL then
				local a, b = S.gunL * Vector3.new(-0.272, 0.48, 0.48), S.gunL * Vector3.new(0.272, 0.48, 0.48)
				if (a - torso.Position):Dot(torso.CFrame.RightVector) > (b - torso.Position):Dot(torso.CFrame.RightVector) then rT, lT = a, b else rT, lT = b, a end
				S.arms = { mode = "point", torso = torso, r = rT, l = lT }
			elseif t < T_RUN and clip == "rAim" and noob.gun and not noob.gunHidden then
				-- Two-hand rifle aim lock onto the M4 foregrip on top of Weapon/Rifle Aim & Rifle Shoot
				S.arms = { mode = "foregrip", torso = torso, gun = noob.gun, foregrip = noob.foregrip }
			else
				-- Pure Blender R6 hold-dec17 animation (rIdle, rBack, rSprint) with zero override!
				S.arms = nil
			end
		end
		-- M4 Carbine: fire bursts down at the climbing horde, stow when jumping for the rope
		if noob.gun and t >= T_JUMP and not noob.gunHidden then
			noob.gunHidden = true
			for _, gp in ipairs(noob.gun:GetDescendants()) do if gp:IsA("BasePart") then gp.Transparency = 1 end end
		end
		pflash.Transparency = 1
		pflash.PointLight.Brightness = 0
		if t > 4.9 and t < T_RUN and t >= (S.nextPistol or 0) and not skipping then
			S.nextPistol = t + rr(0.32, 0.55)
			playShotOverlay(noob)
			local best, bd = nil, math.huge
			for _, z in ipairs(rigs) do
				local st = z.state
				if st == "climb" or st == "wall" or (st == "extra" and z.slot and z.slot.v > 0.6) then
					local d = (z.hrp.Position - noob.hrp.Position).Magnitude - (st == "wall" and 10 or 0)
					if d < bd then best, bd = z, d end
				end
			end
			local muzzle = noob.muzzle and noob.muzzle.Position or (noob.hrp.Position + noob.hrp.CFrame.LookVector * 2 + Vector3.new(0, 1, 0))
			local to = best and (best.hrp.Position + Vector3.new(rr(-0.5, 0.5), rr(0, 1.2), rr(-0.5, 0.5))) or (O + Vector3.new(0, 7, 9))
			tracer(muzzle, to)
			pflash.CFrame = CFrame.lookAt(muzzle, to) * CFrame.new(0, 0, -0.4)
			pflash.Transparency = 0.1
			pflash.PointLight.Brightness = 3
			local dd = (camera.CFrame.Position - muzzle).Magnitude
			oneShot(SND.rifle, math.clamp(1.4 * 25 / (dd + 12), 0.15, 1.1), rr(0.97, 1.05))
			S.aimAt = to
			if best and best.state == "wall" then
				S.nearWalker = best
				if t > 12.4 and not S.shotWalker then
					S.shotWalker = true
					knock(best, (to - muzzle).Unit * 10 + Vector3.new(0, 8, 10))
				end
			end
		end
	end

	local lastShot = 0
	local function cameraFor(dt)
		local pos, look, fov, sh = nil, nil, 60, 0
		-- cuts: 1 horde street, 2 the Noobian on the wall, 3 the army side / arrival, 4 along the wall: the
		-- jump, 5 the Noobian on the gun, 6 over the gun at the pile, 7 the street: Hellfires, 8 the title
		local CUTS = { 4.6, 9.6, 13.2, 16.3, 17.9, 19.6, 24.2, math.huge }
		local shot = 1
		while t >= CUTS[shot] do shot += 1 end
		if shot ~= lastShot then
			lastShot = shot
			camLook = nil
		end
		local function span(i) local t0 = i > 1 and CUTS[i - 1] or 0 return smooth((t - t0) / (CUTS[i] - t0)) end
		local hp = O + heliP
		if shot == 1 then
			local a = span(1)
			pos = L(lerp(6.5, 5.2, a), lerp(2.1, 2.7, a), lerp(68, 57, a)) + Vector3.new(math.sin(t * 1.9) * 0.12, math.abs(math.sin(t * 3.8)) * 0.1, 0)
			look = L(lerp(-1, 0, a), lerp(6.5, 8, a), 3)
			fov = 64
		elseif shot == 2 then
			-- over the Noobian's shoulder, the pile below him
			local a = span(2)
			pos = L(lerp(-18.5, -17, a), lerp(19.6, 19.0, a), lerp(-6.4, -5.6, a))
			look = L(lerp(1.5, -0.5, a), lerp(5.5, 8, a), lerp(11, 9.5, a))
			fov = 58
		elseif shot == 3 then
			local a = span(3)
			pos = L(lerp(3.5, 2.5, a), lerp(2.6, 3.2, a), lerp(-58, -56, a))
			local wallLook = L(-10, 20, -2)
			local w = smooth((heliP.Z - (-57) + 30) / 40)
			look = smoothLook(wallLook:Lerp(hp + Vector3.new(0, -4, 0), w * 0.8), 5, dt)
			fov = 60
		elseif shot == 4 then
			-- along the wall top: the dead walking after him, the jump, the rope going up
			local a = span(4)
			pos = L(lerp(-8.5, -10.5, a), lerp(19.5, 22.5, a), lerp(-15.5, -16.8, a))
			local np = noob and noob.hrp.Position or L(-15, 16, 0)
			look = smoothLook(np + Vector3.new(0, 1.2, 0):Lerp(Vector3.new(0, 4, 0), clamp01((t - T_HANG) / 1.2)), 4, dt)
			fov = 62
		elseif shot == 5 then
			-- in front of the door, looking back at the Noobian on the M134
			pos = (heliCF * CFrame.new(-9.0, 5.0, -12.5)).Position -- under the stub wing, looking up into the door
			look = smoothLook((heliCF * CFrame.new(-2.6, 7.8, -17.6)).Position, 8, dt)
			fov = 56
			sh = gunFire and 0.25 or 0.08
		elseif shot == 6 then
			pos = (heliCF * CFrame.new(-6.3, 10.8, -20.2)).Position -- outboard of the left door, ahead of the stub wing
			look = smoothLook(O + gunAim(t) + Vector3.new(0, 1.5, 0), 6, dt)
			fov = 68
			sh = 0.32
		elseif shot == 7 then
			local a = span(7)
			pos = L(lerp(15.5, 12.5, a), lerp(8.4, 9.6, a), lerp(66, 61, a))
			local follow = smooth((t - 20.9) / 1.2)
			local tgt = L(-2, 11, 6):Lerp(hp, 0.45):Lerp(hp, follow)
			look = smoothLook(tgt, 4.5, dt)
			fov = 58
		else
			local a = smooth((t - 24.2) / 6.2)
			pos = L(lerp(-7, -5.5, a), lerp(3.2, 4.4, a), lerp(74, 79, a))
			local tgt = L(lerp(-1, 2, a), lerp(17, 24, a), 230)
			look = smoothLook(tgt, 3, dt)
			fov = 52
		end
		look = look or pos + Vector3.new(0, 0, -1)
		local cf = CFrame.lookAt(pos, look)
		local amp = math.max(shake, sh)
		if amp > 0.001 then
			cf = cf * CFrame.Angles(rr(-amp, amp) * 0.02, rr(-amp, amp) * 0.02, rr(-amp, amp) * 0.012)
		end
		shake = math.max(0, shake - dt * 1.8)
		return cf, fov
	end

	-------------------------------------------------------------------------- per frame: audio
	local function updateAudio(dt)
		local camPos = camera.CFrame.Position
		local d = (camPos - (O + heliP)).Magnitude
		if rotor.IsPlaying then
			local target = math.clamp(2.8 * 40 / (d + 15), 0, 2.8)
			if t > 26 or skipping then target = 0 end
			rotor.Volume = lerp(rotor.Volume, target, clamp01(dt * 3))
			local radial = S.heliVel and S.heliVel:Dot(((camPos - (O + heliP)).Magnitude > 0.1 and (camPos - (O + heliP)).Unit) or Vector3.zero) or 0
			rotor.PlaybackSpeed = lerp(rotor.PlaybackSpeed, math.clamp(1 + radial / 900, 0.9, 1.12), clamp01(dt * 2))
		end
		if t >= nextVoice and t < 25 and not skipping then
			local dense = (t < 9) and 0.13 or ((t < 17) and 0.22 or 0.4)
			nextVoice = t + rr(dense * 0.6, dense * 1.4)
			local vol = (t < 9) and rr(0.25, 0.6) or rr(0.12, 0.35)
			oneShot(VOICES[rnd:NextInteger(1, #VOICES)], vol, rr(0.85, 1.12))
		end
	end

	-------------------------------------------------------------------------- main loop
	local function step(dt)
		dt = math.min(dt, 1 / 20)
		t += dt
		while nextEvent <= #EVENTS and t >= EVENTS[nextEvent][1] do
			local ev = EVENTS[nextEvent]
			nextEvent += 1
			if not skipping then ev[2]() end
		end
		local Hc = pileH(t)
		if core then
			local R = pileRun(Hc)
			core.Size = Vector3.new(26, Hc * 0.6, R)
			core.CFrame = CFrame.new(O + Vector3.new(0, Hc * 0.3, WALL_FACE + R / 2)) * CFrame.Angles(0, math.pi, 0)
			core2.Size = Vector3.new(15, Hc, R)
			core2.CFrame = CFrame.new(O + Vector3.new(0, Hc / 2, WALL_FACE + R / 2)) * CFrame.Angles(0, math.pi, 0)
		end
		updateHeli(dt)
		updateNoob(dt)
		updateHorde(dt, Hc)
		updateGun(dt, Hc)
		for _, f in ipairs(flickers) do
			f.l.Brightness = f.b * (0.75 + 0.35 * math.noise(t * 6, f.seed))
		end
		local cf, fov = cameraFor(dt)
		UserInputService.MouseIconEnabled = false
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = cf
		camera.FieldOfView = fov
		updateAudio(dt)
		-- hold to skip
		if next(holdSet) and t > 0.8 and not skipping then
			holdT += dt
		else
			holdT = math.max(0, holdT - dt * 2)
		end
		if skipRing then
			local p = clamp01(holdT / 0.75)
			local capH = skipCap and skipCap.AbsoluteSize.Y / math.max(uiScale.Scale, 0.01) or 26
			skipRing.Size = UDim2.fromOffset(lerp(60, capH + 8, p), lerp(60, capH + 8, p))
			skipStroke.Transparency = p > 0.01 and (1 - p * 0.9) or 1
		end
		if holdT >= 0.75 then skip() end
		if t >= Intro.TOTAL then finished = true end
	end
	-- the survivor's arms, after the Animator has posed him this frame
	table.insert(S.conns, RunService.PreSimulation:Connect(function()
		local a = S.arms
		if not a or finished then return end
		pcall(function()
			if a.mode == "foregrip" then
				lockLeftForegrip(a.torso, a.gun, a.foregrip)
			elseif a.mode == "point" then
				pointArm(a.torso, "Right Shoulder", a.r)
				pointArm(a.torso, "Left Shoulder", a.l)
			end
		end)
	end))
	local broken = false
	RunService:BindToRenderStep("TLN_IntroCamera", Enum.RenderPriority.Camera.Value + 3, function(dt)
		if finished or broken then return end
		local ok, e = pcall(step, dt)
		if not ok then
			broken = true
			warn("IntroCinematic: " .. tostring(e))
			skip()
			task.delay(0.6, function() finished = true end)
		end
	end)
	local t0 = os.clock()
	while not finished and os.clock() - t0 < Intro.TOTAL + 12 do task.wait() end
end

return Intro
