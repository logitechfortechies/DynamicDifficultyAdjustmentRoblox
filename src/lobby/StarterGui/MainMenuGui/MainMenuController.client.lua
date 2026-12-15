-- MainMenuController
--
-- Cinematic title screen. A letterboxed camera drifts through five shots of
-- the Sanctuary (the lobby's garden) with a dusk colour grade, the title fades in, "press any key"
-- opens the menu (mouse, keyboard W/S + Enter, or gamepad), and PLAY closes
-- the letterbox to black and drops the player into the Sanctuary (lobby).
--
-- The layout is built as real instances in StarterGui.MainMenuGui so it can
-- be edited in Studio; this script only animates it.

local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local UserInputService  = game:GetService("UserInputService")
local TweenService      = game:GetService("TweenService")
local StarterGui        = game:GetService("StarterGui")
local Lighting          = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService      = game:GetService("SoundService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local gui    = script.Parent

local content       = gui:WaitForChild("Content")
local letterbox     = gui:WaitForChild("Letterbox")
local fade          = gui:WaitForChild("Fade")
local footer        = gui:WaitForChild("Footer")
local controlsPanel = gui:WaitForChild("ControlsPanel")
local quitConfirm   = gui:WaitForChild("QuitConfirm")
local titleBlock    = content:WaitForChild("TitleBlock")
local menu          = content:WaitForChild("Menu")
local pressAny      = content:WaitForChild("PressAny")
local desc          = content:WaitForChild("Description")
local caption       = content:WaitForChild("Caption")

local BAR = 0.1  -- letterbox bar height (fraction of screen)

---------------------------------------------------------------------------
-- Camera shots (fictional location captions)
---------------------------------------------------------------------------
local SHOTS = {
	-- Nov 28 2026: the old opening shot sat inside the pagoda roof; this one looks over the temple,
	-- the torii and the footbridge from above the market stairs
	{ place = "SHIMOKAWA WARD  \u{2014}  THE SANCTUARY", time = "23:47   \u{00B7}   THE FIRST NIGHT",
	  from = Vector3.new(-2, 44, 304), to = Vector3.new(-9, 38, 296),
	  lookFrom = Vector3.new(-55, 6, 225), lookTo = Vector3.new(-52, 5, 222), dur = 10 },
	{ place = "THE TORII GATE", time = "00:12   \u{00B7}   NOTHING CROSSES IT",
	  from = Vector3.new(-62, 5.8, 247), to = Vector3.new(-55, 5.6, 239.5),
	  lookFrom = Vector3.new(-37, 8.5, 221), lookTo = Vector3.new(-37, 9, 221), dur = 9 },
	{ place = "THE KOI POND", time = "00:31   \u{00B7}   STILL WATER",
	  from = Vector3.new(-93, 4, 238), to = Vector3.new(-90, 4.4, 232),
	  lookFrom = Vector3.new(-56, 3, 238), lookTo = Vector3.new(-54, 3.5, 236), dur = 9 },
	{ place = "THE LAST SHOP", time = "01:05   \u{00B7}   THE LIGHTS STILL WORK",
	  from = Vector3.new(-50, 5.5, 214), to = Vector3.new(-55, 5, 211),
	  lookFrom = Vector3.new(-72, 5, 196), lookTo = Vector3.new(-72, 4.5, 196), dur = 9 },
	{ place = "THE CONVOY", time = "01:20   \u{00B7}   THE ROAD BACK IN",
	  from = Vector3.new(-101, 5.2, 206), to = Vector3.new(-99, 4.6, 199),
	  lookFrom = Vector3.new(-97, 3.5, 172), lookTo = Vector3.new(-97, 3.5, 169), dur = 9 },
	{ place = "THE FALLS", time = "01:40   \u{00B7}   SAFE ZONE",
	  from = Vector3.new(-60, 6.5, 258), to = Vector3.new(-54, 7.5, 266),
	  lookFrom = Vector3.new(-16, 18, 322), lookTo = Vector3.new(-17, 20, 322), dur = 10 },
}

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function tween(obj, t, props, style, dir)
	local tw = TweenService:Create(obj, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function sound(id, vol)
	pcall(function()
		local s = Instance.new("Sound")
		s.SoundId = id; s.Volume = vol
		s.Parent = SoundService
		s:Play()
		s.Ended:Once(function() s:Destroy() end)
	end)
end
local function playHover() sound("rbxassetid://119354387183704", 0.18) end
local function playClick() sound("rbxassetid://135724757332905", 0.35) end

-- First-time players (Nov 28 2026): the fastest road to the first zombie. PLAY skips the walk
-- through the Sanctuary and puts them straight in the convoy's boarding box (HubDeploy), which
-- leaves in a few seconds for a squad of first-timers (QueueService). They meet the Sanctuary
-- properly when they come back. FunnelStep feeds OnboardingFunnel (Creator Analytics).
local function funnel(step)
	local hg = ReplicatedStorage:FindFirstChild("HorrorGame")
	local r = hg and hg:FindFirstChild("Remotes") and hg.Remotes:FindFirstChild("FunnelStep")
	if r then r:FireServer(step) end
end
local function isNewPlayer(waitFor)
	local t0 = os.clock()
	while player:GetAttribute("Stat_Raids") == nil and os.clock() - t0 < (waitFor or 0) do task.wait(0.1) end
	return player:GetAttribute("Stat_Raids") == 0
end
local FIRST_NIGHT_DESC = "Your first night. Ride the army convoy straight into Shimokawa Ward."

---------------------------------------------------------------------------
-- Menu state: other HUDs, core GUI, mouse, grade
---------------------------------------------------------------------------
---------------------------------------------------------------------------
-- No title screen in a match place, or when you come back to the Sanctuary
-- from one (TravelClient's loading screen covers the teleport): straight into
-- the game, with a location card.
---------------------------------------------------------------------------
do
	local PlaceConfig = require(ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("PlaceConfig"))
	local arrived = nil
	pcall(function() arrived = game:GetService("TeleportService"):GetLocalPlayerTeleportData() end)
	local fromMatch = type(arrived) == "table" and arrived.from == "Match"
	local role, mode = PlaceConfig.role()
	if role == "Match" or fromMatch then
		_G.MENU_OPEN = false
		gui.Enabled = false
		local title, subtitle
		if role == "Match" then
			local def = PlaceConfig.MODES[mode] or {}
			title, subtitle = def.map or "SHIMOKAWA WARD", "Stay quiet   \u{00B7}   Extract at the LZ or the convoy"
		elseif arrived.exit == "extract" then
			title, subtitle = "EXTRACTED", "Loot secured   \u{00B7}   Store it at the stash chest"
		elseif arrived.exit == "death" then
			title, subtitle = "THE SANCTUARY", "You made it back - your gear didn't."
		else
			title, subtitle = "THE SANCTUARY", "Safe zone   \u{00B7}   Stash at the chest   \u{00B7}   Convoy on the road"
		end
		task.spawn(function()
			local lobbyGui = player:WaitForChild("PlayerGui"):WaitForChild("LobbyGui", 15)
			local showLocation = lobbyGui and lobbyGui:WaitForChild("ShowLocation", 5)
			local w0 = os.clock()
			while role ~= "Match" and not _G.OpenLobbyHub and os.clock() - w0 < 8 do task.wait(0.1) end
			local hgR = ReplicatedStorage:FindFirstChild("HorrorGame") and ReplicatedStorage.HorrorGame:FindFirstChild("Remotes")
			local lgr = hgR and hgR:FindFirstChild("LobbyGuiReady")
			if lgr then lgr:FireServer() end
			if not player.Character then player.CharacterAdded:Wait() end
			task.wait(2.4) -- let arrival screen fade first
			if showLocation then showLocation:Fire(title, subtitle) end
		end)
		task.defer(function() if _G.ApplyMouseMode then pcall(_G.ApplyMouseMode) end end)
		return
	end
end

_G.MENU_OPEN = true
_G.FORCE_MOUSE_DEFAULT = true

local mouseConn = RunService.Heartbeat:Connect(function()
	if _G.FORCE_MOUSE_DEFAULT then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
end)

-- Hide other ScreenGuis while the menu is up; restore exactly those after.
-- Guis tagged ManagedByLobby are left to the LobbyController.
local hidden = {}
local function hideGui(g)
	if g:IsA("ScreenGui") and g ~= gui and g.Enabled and g.Name ~= "Freecam" and not g:GetAttribute("ManagedByLobby") and not g:GetAttribute("MenuOverlay") then
		g.Enabled = false
		hidden[g] = true
	end
end
for _, g in ipairs(player.PlayerGui:GetChildren()) do hideGui(g) end
-- The Sanctuary's floating labels (STASH / SURVIVAL / CAMPAIGN) sit in the
-- menu's camera shots; hide them while the menu is up.
local hiddenSigns = {}
local function hideSign(d)
	if _G.MENU_OPEN and d:IsA("BillboardGui") and d.Enabled then
		local lobby = workspace:FindFirstChild("Lobby")
		if lobby and d:IsDescendantOf(lobby) then d.Enabled = false; hiddenSigns[d] = true end
	end
end
do
	local lobby = workspace:FindFirstChild("Lobby")
	for _, d in ipairs(lobby and lobby:GetDescendants() or {}) do hideSign(d) end
end
-- with streaming on, the gate/shrine signs arrive after the menu opens
local signAddedConn = workspace.DescendantAdded:Connect(function(d)
	if d:IsA("BillboardGui") then task.defer(hideSign, d) end
end)
local guiAddedConn = player.PlayerGui.ChildAdded:Connect(function(g)
	task.defer(function() if _G.MENU_OPEN then hideGui(g) end end)
end)

local CORE = { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Chat, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health, Enum.CoreGuiType.EmotesMenu }
local coreWas = {}
for _, t in ipairs(CORE) do
	local ok, v = pcall(function() return StarterGui:GetCoreGuiEnabled(t) end)
	coreWas[t] = ok and v
	pcall(function() StarterGui:SetCoreGuiEnabled(t, false) end)
end

-- Dec 14 2026: the cinematic intro (Raijin 1-1 over the cordon wall, then the logo) plays once per
-- join before the title. It ends on black, which is where the title's own fade starts.
do
	local okIntro, Intro = pcall(function()
		return require(ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("IntroCinematic", 10))
	end)
	if okIntro and Intro then
		gui.Enabled = false
		local okPlay, err = pcall(Intro.play)
		if not okPlay then warn("IntroCinematic failed: " .. tostring(err)) end
		gui.Enabled = true
	end
end

local grade = Instance.new("ColorCorrectionEffect")
grade.Name = "MenuGrade"
grade.Saturation = -0.35
grade.Contrast = 0.18
grade.Brightness = 0.05
grade.TintColor = Color3.fromRGB(222, 230, 240)
grade.Parent = camera

local dof = Instance.new("DepthOfFieldEffect")
dof.Name = "MenuDOF"
dof.FarIntensity = 0.4
dof.FocusDistance = 90
dof.InFocusRadius = 70
dof.NearIntensity = 0.25
dof.Parent = camera

local savedClock = Lighting.ClockTime
local savedFov = camera.FieldOfView
Lighting.ClockTime = 0.8 -- the city is set at night
camera.FieldOfView = 55

---------------------------------------------------------------------------
-- Layout scaling
---------------------------------------------------------------------------
local function rescale()
	local s = math.clamp(camera.ViewportSize.Y / 1080, 0.55, 1.35)
	for _, d in ipairs(gui:GetDescendants()) do
		if d:IsA("UIScale") and d.Name == "Scale" then d.Scale = s end
	end
	local m = math.floor(120 * s)
	titleBlock.Position = UDim2.new(0, m, 0.36, 0)
	menu.Position       = UDim2.new(0, m, 0.36, math.floor(190 * s))
	desc.Position       = UDim2.new(0, m, 1, -math.floor(150 * s))
	caption.Position    = UDim2.new(1, -m, 1, -math.floor(150 * s))
end
rescale()
camera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)

---------------------------------------------------------------------------
-- Cinematic camera
---------------------------------------------------------------------------
local menuCameraActive = true
local transitioning = false
local shotIndex, shotStart = 1, os.clock()

-- (Nov 23 2026: the old cold open and the storefront transition were removed;
-- the title goes straight to the Sanctuary and the lobby hub.)

local function smooth(a) return a * a * (3 - 2 * a) end

RunService:BindToRenderStep("MenuCamera", Enum.RenderPriority.Camera.Value + 1, function()
	if not menuCameraActive then return end
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 55 -- the gameplay camera resets FOV every frame
	local s = SHOTS[shotIndex]
	local a = smooth(math.clamp((os.clock() - shotStart) / s.dur, 0, 1))
	local t = os.clock()
	local sway = Vector3.new(math.sin(t * 0.7) * 0.18, math.sin(t * 0.93) * 0.12, math.cos(t * 0.51) * 0.1)
	camera.CFrame = CFrame.lookAt(s.from:Lerp(s.to, a) + sway, s.lookFrom:Lerp(s.lookTo, a))
end)

local function preStream(s)
	task.spawn(function()
		pcall(function() player:RequestStreamAroundAsync(s.from:Lerp(s.lookFrom, 0.35), 4) end)
	end)
end

local function showCaption(s)
	caption.Place.Text = s.place
	caption.Time.Text = s.time
	caption.Place.TextTransparency = 1
	caption.Time.TextTransparency = 1
	if _G.MENU_OPEN and not transitioning then
		tween(caption.Place, 1.4, { TextTransparency = 0.1 })
		tween(caption.Time, 1.9, { TextTransparency = 0.35 })
	end
end

task.spawn(function()
	preStream(SHOTS[1])
	shotStart = os.clock()
	showCaption(SHOTS[1])
	while menuCameraActive do
		local s = SHOTS[shotIndex]
		local nextIndex = shotIndex % #SHOTS + 1
		preStream(SHOTS[nextIndex])
		task.wait(s.dur - 0.9)
		if not menuCameraActive then break end
		if not transitioning then
			tween(caption.Place, 0.6, { TextTransparency = 1 })
			tween(caption.Time, 0.6, { TextTransparency = 1 })
			tween(fade, 0.9, { BackgroundTransparency = 0 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		end
		task.wait(0.9)
		if not menuCameraActive then break end
		shotIndex, shotStart = nextIndex, os.clock()
		showCaption(SHOTS[shotIndex])
		if not transitioning then
			tween(fade, 1.2, { BackgroundTransparency = 1 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		end
	end
end)

---------------------------------------------------------------------------
-- Menu items
---------------------------------------------------------------------------
local buttons = {}
for _, b in ipairs(menu:GetChildren()) do
	if b:IsA("TextButton") then table.insert(buttons, b) end
end
table.sort(buttons, function(a, b) return (a:GetAttribute("Order") or 0) < (b:GetAttribute("Order") or 0) end)
local basePos = {}
for _, b in ipairs(buttons) do
	basePos[b] = b.Position
	b.Label.TextTransparency = 1
	b.Index.TextTransparency = 1
	b.Visible = false
end

local state = "intro"   -- intro | press | menu | controls | quit | leaving
local selected = nil

local function deselect(b)
	tween(b.Bar, 0.2, { Size = UDim2.new(0, 0, 1, -16) })
	tween(b.Sweep, 0.3, { Size = UDim2.new(0, 0, 1, 0) })
	tween(b.Label, 0.25, { TextTransparency = 0.45, Position = UDim2.fromOffset(54, 0) })
end

local function select(i, silent)
	if selected == i then return end
	if selected then deselect(buttons[selected]) end
	selected = i
	local b = buttons[i]
	tween(b.Bar, 0.25, { Size = UDim2.new(0, 3, 1, -16) })
	tween(b.Sweep, 0.4, { Size = UDim2.new(1, 0, 1, 0) }, Enum.EasingStyle.Quart)
	tween(b.Label, 0.25, { TextTransparency = 0, Position = UDim2.fromOffset(66, 0) })
	desc.Text = b:GetAttribute("Description") or ""
	desc.TextTransparency = 1
	tween(desc, 0.5, { TextTransparency = 0.15 })
	if not silent then playHover() end
end

---------------------------------------------------------------------------
-- Intro
---------------------------------------------------------------------------
local TITLE_TEXTS = { "Kicker", "TitleTop", "TitleMain", "Tagline" }
for _, n in ipairs(TITLE_TEXTS) do titleBlock[n].TextTransparency = 1 end
titleBlock.TitleMain.UIStroke.Transparency = 1
local ruleSize = titleBlock.Rule.Size
titleBlock.Rule.Size = UDim2.fromOffset(0, 2)
pressAny.TextTransparency = 1
desc.TextTransparency = 1
footer.Version.TextTransparency = 1
footer.Hints.TextTransparency = 1

-- the footer's key hints in the RE UI kit's key caps (Nov 28 2026), in place of the text line
local capHints = Instance.new("CanvasGroup")
capHints.Name = "CapHints"
capHints.BackgroundTransparency = 1
capHints.GroupTransparency = 1
capHints.AnchorPoint = footer.Hints.AnchorPoint
capHints.Position = footer.Hints.Position
capHints.Size = UDim2.new(footer.Hints.Size.X.Scale, footer.Hints.Size.X.Offset, 0, 30)
capHints.ZIndex = footer.Hints.ZIndex
capHints.Parent = footer.Hints.Parent
do
	local KeyCapUI = require(ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("KeyCapUI"))
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Right
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 22)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = capHints
	for i, h in ipairs({ { "W/S", "Navigate" }, { "Enter", "Select" }, { "Esc", "Back" } }) do
		local row = KeyCapUI.hint(capHints, h[1], h[2], 22)
		row.LayoutOrder = i
	end
end
footer.Hints.Visible = false
fade.BackgroundTransparency = 0

local function pulsePressAny()
	task.spawn(function()
		while state == "press" do
			tween(pressAny, 1.1, { TextTransparency = 0.05 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
			task.wait(1.15)
			if state ~= "press" then break end
			tween(pressAny, 1.1, { TextTransparency = 0.45 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut) -- never fades out of sight
			task.wait(1.15)
		end
	end)
end

task.spawn(function()
	task.wait(0.3)
	tween(fade, 1.6, { BackgroundTransparency = 1 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	tween(letterbox.Top, 1.6, { Size = UDim2.fromScale(1, BAR) }, Enum.EasingStyle.Quart)
	tween(letterbox.Bottom, 1.6, { Size = UDim2.fromScale(1, BAR) }, Enum.EasingStyle.Quart)
	task.wait(1.2)
	tween(footer.Version, 1.2, { TextTransparency = 0.25 })
	tween(titleBlock.Kicker, 1.2, { TextTransparency = 0 })
	task.wait(0.45)
	tween(titleBlock.TitleTop, 1.3, { TextTransparency = 0 })
	local main = titleBlock.TitleMain
	local mainPos = main.Position
	main.Position = mainPos + UDim2.fromOffset(0, 14)
	tween(main, 1.8, { TextTransparency = 0, Position = mainPos }, Enum.EasingStyle.Quint)
	tween(main.UIStroke, 1.8, { Transparency = 0.6 })
	task.wait(1.0)
	tween(titleBlock.Rule, 1.1, { Size = ruleSize }, Enum.EasingStyle.Quart)
	task.wait(0.45)
	tween(titleBlock.Tagline, 1.5, { TextTransparency = 0.2 })
	task.wait(0.9)
	if state == "intro" then
		state = "press"
		pulsePressAny()
	end
end)

---------------------------------------------------------------------------
-- Menu open / actions
---------------------------------------------------------------------------
local function openMenu()
	state = "opening"
	playClick()
	funnel(2)
	task.spawn(function()
		-- the profile can still be loading: relabel PLAY as soon as we know
		if not isNewPlayer(10) then return end
		for i, b in ipairs(buttons) do
			if b.Name == "PLAY" then
				b:SetAttribute("Description", FIRST_NIGHT_DESC)
				if state == "menu" and selected == i then desc.Text = FIRST_NIGHT_DESC end
			end
		end
	end)
	tween(pressAny, 0.35, { TextTransparency = 1 })
	tween(footer.Hints, 0.8, { TextTransparency = 0.25 })
	tween(capHints, 0.8, { GroupTransparency = 0.15 })
	for i, b in ipairs(buttons) do
		b.Visible = true
		b.Position = basePos[b] + UDim2.fromOffset(-36, 0)
		task.delay(0.08 * (i - 1), function()
			tween(b, 0.7, { Position = basePos[b] }, Enum.EasingStyle.Quint)
			tween(b.Label, 0.6, { TextTransparency = 0.45 })
			tween(b.Index, 0.6, { TextTransparency = 0.2 })
		end)
	end
	task.delay(0.55, function()
		state = "menu"
		select(1, true)
	end)
end

local function showPanel(panel)
	panel.Visible = true
	panel.BackgroundTransparency = 1
	tween(panel, 0.35, { BackgroundTransparency = panel == quitConfirm and 0.35 or 0.25 })
	local inner = panel:FindFirstChild("Inner")
	if inner then
		local p = inner.Position
		inner.Position = p + UDim2.fromOffset(0, 16)
		tween(inner, 0.45, { Position = p }, Enum.EasingStyle.Quint)
	end
end
local function hidePanel(panel)
	tween(panel, 0.25, { BackgroundTransparency = 1 })
	task.delay(0.2, function() panel.Visible = false end)
end

local function restoreWorld()
	menuCameraActive = false
	RunService:UnbindFromRenderStep("MenuCamera")
	grade:Destroy()
	dof:Destroy()
	Lighting.ClockTime = savedClock
	camera.FieldOfView = savedFov
	_G.MENU_OPEN = false
	_G.FORCE_MOUSE_DEFAULT = false
	mouseConn:Disconnect()
	guiAddedConn:Disconnect()
	for g in pairs(hidden) do
		if g.Parent then g.Enabled = true end
	end
	hidden = {}
	signAddedConn:Disconnect()
	for s in pairs(hiddenSigns) do if s.Parent then s.Enabled = true end end
	hiddenSigns = {}
	for t, was in pairs(coreWas) do
		-- Roblox's health bar never comes back: the RE health display is the only one
		if was and t ~= Enum.CoreGuiType.Health then pcall(function() StarterGui:SetCoreGuiEnabled(t, true) end) end
	end
	if _G.ApplyMouseMode then
		_G.ApplyMouseMode()
	else
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	end
end

local function showPlayTransition(firstNight)
	local function track(s)
		local out = {}
		for _, cp in utf8.codes(s) do table.insert(out, utf8.char(cp)) end
		return table.concat(out, "\u{2009}")
	end
	local tg = Instance.new("ScreenGui")
	tg.Name = "PlayTransitionScreen"
	tg.IgnoreGuiInset = true
	tg.ResetOnSpawn = false
	tg.DisplayOrder = 210
	tg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	tg:SetAttribute("MenuOverlay", true)
	tg.Parent = player:WaitForChild("PlayerGui")

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(7, 8, 10)
	bg.BackgroundTransparency = 1
	bg.BorderSizePixel = 0
	bg.ZIndex = 1
	bg.Parent = tg
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new(Color3.fromRGB(22, 24, 28), Color3.fromRGB(6, 7, 9))
	grad.Parent = bg

	local rain = {}
	for i = 1, 40 do
		local s = Instance.new("Frame")
		s.BorderSizePixel = 0
		s.BackgroundColor3 = Color3.fromRGB(150, 160, 175)
		s.BackgroundTransparency = 1
		s.Size = UDim2.fromOffset(1, math.random(60, 150))
		s.Rotation = 14
		s.Position = UDim2.fromScale(math.random(), math.random())
		s.ZIndex = 1
		s.Parent = bg
		rain[i] = { f = s, speed = 0.25 + math.random() * 0.35, target = 0.88 + math.random() * 0.08 }
	end

	local rt = Instance.new("Frame")
	rt.Size = UDim2.fromOffset(1920, 1080)
	rt.AnchorPoint = Vector2.new(0.5, 0.5)
	rt.Position = UDim2.fromScale(0.5, 0.5)
	rt.BackgroundTransparency = 1
	rt.ZIndex = 2
	rt.Parent = tg
	local sc = Instance.new("UIScale")
	local vp = camera and camera.ViewportSize or Vector2.new(1920, 1080)
	sc.Scale = math.min(vp.X / 1920, vp.Y / 1080)
	sc.Parent = rt

	local function lbl(txt, font, sz, col, pos, size, align)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Text = txt
		l.FontFace = font
		l.TextSize = sz
		l.TextColor3 = col
		l.Position = pos
		l.Size = size
		l.AnchorPoint = align == Enum.TextXAlignment.Center and Vector2.new(0.5, 0.5) or (align == Enum.TextXAlignment.Right and Vector2.new(1, 0) or Vector2.zero)
		l.TextXAlignment = align
		l.TextTransparency = 1
		l.ZIndex = 3
		l.Parent = rt
		return l
	end
	local OSW = function(w) return Font.new("rbxasset://fonts/families/Oswald.json", w or Enum.FontWeight.Medium) end
	local GOT = function(w) return Font.new("rbxasset://fonts/families/GothamSSm.json", w or Enum.FontWeight.Regular) end
	local AMBER = Color3.fromRGB(255, 196, 70)
	local BONE = Color3.fromRGB(232, 224, 210)
	local DIM = Color3.fromRGB(116, 118, 122)

	local tTitle = lbl(track(firstNight and "THE FIRST NIGHT" or "THE SANCTUARY"), OSW(Enum.FontWeight.Bold), 92, BONE, UDim2.fromOffset(960, 445), UDim2.fromOffset(1600, 110), Enum.TextXAlignment.Center)
	local tRule = Instance.new("Frame")
	tRule.BackgroundColor3 = AMBER; tRule.BorderSizePixel = 0; tRule.AnchorPoint = Vector2.new(0.5, 0)
	tRule.Position = UDim2.fromOffset(960, 520); tRule.Size = UDim2.fromOffset(0, 3); tRule.ZIndex = 3; tRule.Parent = rt
	local tSub = lbl(track(firstNight and "THE CONVOY LEAVES FOR SHIMOKAWA WARD" or "SAFE ZONE  ·  SHIMOKAWA PERIMETER"), OSW(Enum.FontWeight.Medium), 22, DIM, UDim2.fromOffset(960, 566), UDim2.fromOffset(1000, 30), Enum.TextXAlignment.Center)
	local tTipTag = lbl("TIP", OSW(Enum.FontWeight.Medium), 18, AMBER, UDim2.fromOffset(80, 948), UDim2.fromOffset(60, 24), Enum.TextXAlignment.Left)
	local TIPS = {
		"Board the convoy on the road — or click DEPLOY in the top-right Mini-Hub — when you're ready for the ward.",
		"Press [P] anytime in the Sanctuary to open the full Operations Hub (Stash, Shop, Traders, Camp).",
		"Store valuables at the Stash Chest before deploying. Everything you carry drops if you fall.",
		"Nothing crosses the torii. Prepare your loadout and spells before heading down the hill.",
	}
	if firstNight then
		TIPS = { "Search containers, put down what comes at you, and get to an extraction point. What you carry out, you keep." }
	end
	local tTip = lbl(TIPS[math.random(1, #TIPS)], GOT(), 19, Color3.fromRGB(180, 176, 168), UDim2.fromOffset(140, 948), UDim2.fromOffset(1500, 24), Enum.TextXAlignment.Left)
	local tStatus = lbl(track("ENTERING THE SANCTUARY"), OSW(), 14, DIM, UDim2.fromOffset(80, 1004), UDim2.fromOffset(500, 18), Enum.TextXAlignment.Left)
	local tPct = lbl("15%", GOT(), 14, DIM, UDim2.fromOffset(1840, 1004), UDim2.fromOffset(200, 18), Enum.TextXAlignment.Right)
	local barTrack = Instance.new("Frame")
	barTrack.BackgroundColor3 = Color3.fromRGB(40, 42, 46); barTrack.BorderSizePixel = 0
	barTrack.Position = UDim2.fromOffset(80, 1030); barTrack.Size = UDim2.fromOffset(1760, 2); barTrack.BackgroundTransparency = 1; barTrack.ZIndex = 3; barTrack.Parent = rt
	local barFill = Instance.new("Frame")
	barFill.BackgroundColor3 = AMBER; barFill.BorderSizePixel = 0; barFill.Size = UDim2.fromScale(0.15, 1); barFill.ZIndex = 4; barFill.Parent = barTrack

	local rainConn = RunService.RenderStepped:Connect(function(dt)
		for _, r in ipairs(rain) do
			local p = r.f.Position
			local y = p.Y.Scale + r.speed * dt
			local x = p.X.Scale - r.speed * dt * 0.25
			if y > 1.1 then y = -0.15; x = math.random() * 1.2 end
			r.f.Position = UDim2.fromScale(x, y)
		end
	end)

	tween(bg, 0.45, { BackgroundTransparency = 0 })
	for _, r in ipairs(rain) do tween(r.f, 0.5, { BackgroundTransparency = r.target }) end
	tween(tTitle, 0.55, { TextTransparency = 0 })
	tween(tRule, 0.55, { Size = UDim2.fromOffset(220, 3) })
	tween(tSub, 0.55, { TextTransparency = 0.1 })
	tween(tTipTag, 0.5, { TextTransparency = 0 })
	tween(tTip, 0.5, { TextTransparency = 0 })
	tween(tStatus, 0.5, { TextTransparency = 0 })
	tween(tPct, 0.5, { TextTransparency = 0 })
	tween(barTrack, 0.5, { BackgroundTransparency = 0 })

	local function setP(v, msg)
		tween(barFill, 0.3, { Size = UDim2.fromScale(math.clamp(v, 0, 1), 1) })
		tPct.Text = math.floor(math.clamp(v, 0, 1) * 100 + 0.5) .. "%"
		if msg then tStatus.Text = track(msg) end
	end
	local function dismiss()
		setP(1, "READY")
		task.wait(0.28)
		for _, o in ipairs({ tTitle, tSub, tTipTag, tTip, tStatus, tPct }) do tween(o, 0.45, { TextTransparency = 1 }) end
		tween(tRule, 0.45, { BackgroundTransparency = 1 })
		tween(barFill, 0.45, { BackgroundTransparency = 1 })
		tween(barTrack, 0.45, { BackgroundTransparency = 1 })
		task.wait(0.22)
		tween(bg, 0.65, { BackgroundTransparency = 1 })
		for _, r in ipairs(rain) do tween(r.f, 0.65, { BackgroundTransparency = 1 }) end
		task.wait(0.7)
		rainConn:Disconnect()
		tg:Destroy()
	end
	return setP, dismiss
end

local function enterGame(openSettings)
	if state == "leaving" then return end
	state = "leaving"
	transitioning = true
	playClick()
	local firstNight = not openSettings and isNewPlayer(1.5)
	for i, b in ipairs(buttons) do
		task.delay(0.04 * (i - 1), function()
			tween(b.Label, 0.35, { TextTransparency = 1 })
			tween(b.Index, 0.35, { TextTransparency = 1 })
			tween(b.Bar, 0.2, { Size = UDim2.new(0, 0, 1, -16) })
			tween(b.Sweep, 0.3, { Size = UDim2.new(0, 0, 1, 0) })
		end)
	end
	for _, n in ipairs(TITLE_TEXTS) do tween(titleBlock[n], 0.5, { TextTransparency = 1 }) end
	tween(titleBlock.TitleMain.UIStroke, 0.5, { Transparency = 1 })
	tween(titleBlock.Rule, 0.4, { Size = UDim2.fromOffset(0, 2) })
	for _, l in ipairs({ desc, caption.Place, caption.Time, footer.Version, footer.Hints }) do
		tween(l, 0.35, { TextTransparency = 1 })
	end
	tween(capHints, 0.35, { GroupTransparency = 1 })
	-- Bring up the cohesive transitional loading screen while spawning & streaming the Sanctuary
	local setProg, dismissTransition = showPlayTransition(firstNight)
	task.wait(0.5)
	setProg(0.4, "WAKING THE SANCTUARY")
	do
		local w0 = os.clock()
		while not _G.OpenLobbyHub and os.clock() - w0 < 6 do task.wait(0.1) end
		local hgR = ReplicatedStorage:FindFirstChild("HorrorGame") and ReplicatedStorage.HorrorGame:FindFirstChild("Remotes")
		local lgr = hgR and hgR:FindFirstChild("LobbyGuiReady")
		if lgr then lgr:FireServer() end
		if not player.Character then
			local cw = os.clock()
			while not player.Character and os.clock() - cw < 5 do task.wait(0.1) end
		end
		setProg(0.72, "STREAMING SANCTUARY")
		if player.Character then
			local hrp = player.Character:WaitForChild("HumanoidRootPart", 3)
			player.Character:WaitForChild("Humanoid", 3)
			if hrp then pcall(function() player:RequestStreamAroundAsync(hrp.Position, 5) end) end
		end
	end
	restoreWorld()
	letterbox.Top.Size = UDim2.fromScale(1, 0)
	letterbox.Bottom.Size = UDim2.fromScale(1, 0)
	gui.Enabled = false
	dismissTransition()
	local lobbyGui = player.PlayerGui:FindFirstChild("LobbyGui")
	local showLocation = lobbyGui and lobbyGui:FindFirstChild("ShowLocation")
	if firstNight then
		-- straight onto the convoy
		task.delay(0.6, function()
			local hg = ReplicatedStorage:FindFirstChild("HorrorGame")
			local deploy = hg and hg:FindFirstChild("Remotes") and hg.Remotes:FindFirstChild("HubDeploy")
			if deploy then deploy:FireServer("Survival") end
		end)
		if showLocation then
			showLocation:Fire("THE FIRST NIGHT", "The convoy leaves in a few seconds   \u{00B7}   step out of the box to look around first")
		end
	elseif showLocation then
		showLocation:Fire("THE SANCTUARY", "Safe zone   \u{00B7}   Press [P] for Ops Hub   \u{00B7}   Convoy on the road")
	end
	-- Drop straight into free Sanctuary exploration (no forced full-screen LobbyHub lock)
	if openSettings and _G.OpenInventoryToSettings then
		_G.OpenInventoryToSettings()
	end
end

local function quitGame()
	local hg = ReplicatedStorage:FindFirstChild("HorrorGame")
	local remotes = hg and hg:FindFirstChild("Remotes")
	local quitEvent = remotes and remotes:FindFirstChild("QuitGame")
	if quitEvent then quitEvent:FireServer() end
end

-- The CONTROLS card follows the player's keybinds (Settings > Change keybinds).
-- A cell keeps its hand-made text while that action is on its default key.
local Keybinds
do
	local ok, mod = pcall(function()
		return require(ReplicatedStorage:WaitForChild("HorrorGame", 10):WaitForChild("Modules", 10):WaitForChild("Keybinds", 10))
	end)
	Keybinds = ok and mod or nil
end
local CARD_KEYS = {
	Key1_2 = { "Sprint" }, Key1_3 = { "Crouch" }, Key1_4 = { "FreeCursor" },
	Key2_3 = { "Reload" }, Key2_5 = { "Parry" }, Key2_6 = { "Interact" },
	Key3_1 = { "Inventory" }, Key3_2 = { "Heal" }, Key3_3 = { "Interact" },
	Key3_4 = { "Melee", "%s  /  HOLD %s" }, Key3_5 = { "Shouts" }, Key3_6 = { "Shove" },
	Key3_7 = { "Interact", "HOLD %s AT RADIO" },
}
local function relabelControls()
	local inner = Keybinds and controlsPanel:FindFirstChild("Inner")
	if not inner then return end
	for cell, spec in pairs(CARD_KEYS) do
		local lbl = inner:FindFirstChild(cell)
		if lbl and lbl:IsA("TextLabel") then
			local orig = lbl:GetAttribute("TLN_Orig")
			if not orig then orig = lbl.Text; lbl:SetAttribute("TLN_Orig", orig) end
			if Keybinds.isDefault(spec[1]) then
				lbl.Text = orig
			else
				local k = Keybinds.label(spec[1])
				lbl.Text = spec[2] and spec[2]:format(k, k) or k
			end
		end
	end
	-- action text that names another key ("Shove, then [E] kick")
	for _, c in ipairs(inner:GetChildren()) do
		if c:IsA("TextLabel") and c.Name:match("^Act%d+_%d+$") then
			local orig = c:GetAttribute("TLN_Orig")
			if not orig then orig = c.Text; c:SetAttribute("TLN_Orig", orig) end
			c.Text = Keybinds.fmt(orig)
		end
	end
end
if Keybinds then Keybinds.Changed:Connect(relabelControls) end

local function activate(i)
	if state ~= "menu" then return end
	local name = buttons[i].Name
	if name == "PLAY" then
		funnel(3)
		enterGame(false)
	elseif name == "SETTINGS" then
		if _G.OpenSettings then
			playClick()
			state = "settings"
			_G.OpenSettings(function() state = "menu" end)
		else
			enterGame(true)
		end
	elseif name == "CONTROLS" then
		playClick()
		state = "controls"
		relabelControls()
		showPanel(controlsPanel)
	elseif name == "QUIT" then
		playClick()
		state = "quit"
		showPanel(quitConfirm)
	end
end

for i, b in ipairs(buttons) do
	b.MouseEnter:Connect(function() if state == "menu" then select(i) end end)
	b.Activated:Connect(function() if state == "menu" then select(i, true); activate(i) end end)
end

controlsPanel.Inner.Back.Activated:Connect(function()
	if state ~= "controls" then return end
	playClick(); hidePanel(controlsPanel); state = "menu"
end)
quitConfirm.Inner.Stay.Activated:Connect(function()
	if state ~= "quit" then return end
	playClick(); hidePanel(quitConfirm); state = "menu"
end)
quitConfirm.Inner.Leave.Activated:Connect(function()
	if state ~= "quit" then return end
	playClick(); quitGame()
end)

---------------------------------------------------------------------------
-- Input
---------------------------------------------------------------------------
local UP   = { [Enum.KeyCode.W] = true, [Enum.KeyCode.Up] = true, [Enum.KeyCode.DPadUp] = true }
local DOWN = { [Enum.KeyCode.S] = true, [Enum.KeyCode.Down] = true, [Enum.KeyCode.DPadDown] = true }
local OK   = { [Enum.KeyCode.Return] = true, [Enum.KeyCode.KeypadEnter] = true, [Enum.KeyCode.Space] = true, [Enum.KeyCode.ButtonA] = true }
local BACK = { [Enum.KeyCode.Escape] = true, [Enum.KeyCode.Backspace] = true, [Enum.KeyCode.ButtonB] = true }

local PRESS_TYPES = {
	[Enum.UserInputType.Keyboard] = true, [Enum.UserInputType.MouseButton1] = true,
	[Enum.UserInputType.Touch] = true, [Enum.UserInputType.Gamepad1] = true,
}

UserInputService.InputBegan:Connect(function(input)
	if state == "press" then
		if PRESS_TYPES[input.UserInputType] then openMenu() end
		return
	end
	local k = input.KeyCode
	if state == "menu" then
		if UP[k] then
			select(((selected or 1) - 2) % #buttons + 1)
		elseif DOWN[k] then
			select((selected or 0) % #buttons + 1)
		elseif OK[k] and selected then
			activate(selected)
		end
	elseif state == "controls" and BACK[k] then
		playClick(); hidePanel(controlsPanel); state = "menu"
	elseif state == "quit" and BACK[k] then
		playClick(); hidePanel(quitConfirm); state = "menu"
	end
end)
