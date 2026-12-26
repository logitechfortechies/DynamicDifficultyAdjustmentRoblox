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
local creditsPanel  = gui:WaitForChild("CreditsPanel")
local titleBlock    = content:WaitForChild("TitleBlock")
local menu          = content:WaitForChild("Menu")
local pressAny      = content:WaitForChild("PressAny")
local desc          = content:WaitForChild("Description")
local caption       = content:WaitForChild("Caption")

local BAR = 0.1  -- letterbox bar height (fraction of screen)

-- camera changes fade behind the title and the menu, so the text never dims
local shotFade = Instance.new("Frame")
shotFade.Name = "ShotFade"
shotFade.Size = UDim2.fromScale(1, 1)
shotFade.BackgroundColor3 = Color3.new(0, 0, 0)
shotFade.BackgroundTransparency = 1
shotFade.BorderSizePixel = 0
shotFade.ZIndex = 4
shotFade.Parent = gui

-- the corner the words stand in is darker (as on the loading screens)
local shade = Instance.new("Frame")
shade.Name, shade.Size, shade.BackgroundColor3, shade.BorderSizePixel, shade.ZIndex = "Shade", UDim2.fromScale(0.55, 1), Color3.fromRGB(6, 7, 8), 0, 3
local shadeG = Instance.new("UIGradient")
shadeG.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(0.55, 0.55), NumberSequenceKeypoint.new(1, 1) })
shadeG.Parent = shade
shade.Parent = gui

---------------------------------------------------------------------------
-- Camera shots (fictional location captions)
---------------------------------------------------------------------------
local SHOTS = {
	-- Dec 24 2026: the Sanctuary at war, at dusk (the same light as the loading pictures)
	{ place = "THE SANCTUARY", time = "17:20   \u{00B7}   THE LAST SAFE PLACE IN THE NORTH",
	  from = Vector3.new(-56, 32, 150), to = Vector3.new(-50, 30, 160),
	  lookFrom = Vector3.new(-72, 21, 270), lookTo = Vector3.new(-70, 21, 272), dur = 11 },
	{ place = "NORTHERN COMMAND", time = "17:31   \u{00B7}   TWO FLAGS, ONE LINE",
	  from = Vector3.new(-22, 31, 62), to = Vector3.new(-28, 32, 70),
	  lookFrom = Vector3.new(-75, 15, 220), lookTo = Vector3.new(-75, 17, 220), dur = 10 },
	{ place = "THE CONVOY", time = "17:44   \u{00B7}   EVERY TRUCK THAT STILL RUNS",
	  from = Vector3.new(-84, 5, 186), to = Vector3.new(-80, 5.2, 182),
	  lookFrom = Vector3.new(-112, 9, 140), lookTo = Vector3.new(-112, 9.5, 138), dur = 10 },
	{ place = "HEADQUARTERS", time = "17:52   \u{00B7}   HOLD THE NORTH",
	  from = Vector3.new(-84, 5.4, 150), to = Vector3.new(-81, 5.6, 144),
	  lookFrom = Vector3.new(-52, 13, 105), lookTo = Vector3.new(-52, 14, 105), dur = 9 },
	{ place = "THE TORII GATE", time = "18:03   \u{00B7}   NOTHING CROSSES IT",
	  from = Vector3.new(-98, 30, 205), to = Vector3.new(-90, 25, 211),
	  lookFrom = Vector3.new(-52, 14, 272), lookTo = Vector3.new(-50, 14, 272), dur = 10 },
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
local FIRST_NIGHT_DESC = "Your first run. Straight onto the convoy and out to the highway."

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
			title, subtitle = def.map or "YOMIKAWA WARD", "Stay quiet   \u{00B7}   Extract at the LZ or the convoy"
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
grade.Saturation = -0.22
grade.Contrast = 0.2
grade.Brightness = -0.02
grade.TintColor = Color3.fromRGB(244, 232, 222)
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
Lighting.ClockTime = 17.4 -- dusk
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
			tween(shotFade, 0.9, { BackgroundTransparency = 0 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		end
		task.wait(0.9)
		if not menuCameraActive then break end
		shotIndex, shotStart = nextIndex, os.clock()
		showCaption(SHOTS[shotIndex])
		if not transitioning then
			tween(shotFade, 1.2, { BackgroundTransparency = 1 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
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
	for i, h in ipairs({ { "W/S", "Navigate" }, { "Enter", "Select" }, { "Tab", "Back" } }) do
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

local function showPlayTransition(firstNight) -- the same screen as every other change of place (ReplicatedFirst.ScreenKit)
	local Kit = require(game:GetService("ReplicatedFirst"):WaitForChild("ScreenKit"))
	local h = Kit.open({ to = firstNight and "road" or "home", where = firstNight and "THE FIRST NIGHT   \u{00B7}   THE CONVOY IS LEAVING" or "THE SANCTUARY   \u{00B7}   SAFE ZONE", name = "PlayTransitionScreen", order = 210, p = 0.12, fade = 0.5,
		tips = firstNight and { "Loot what you find. Get out alive, and it is yours." } or { "Press [P] to go back out.", "Press [Tab] for your bag.", "What you carry is lost if you die. What you leave in the stash is safe.", "Nothing crosses the torii." } })
	return function(v, msg) h:set(v, msg) end, function()
		h:set(1, "READY")
		task.wait(0.5)
		h:close()
	end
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
	setProg(0.4, "LOADING")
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
		setProg(0.72, "ALMOST THERE")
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
			if deploy then deploy:FireServer("Endless") end
		end)
		if showLocation then
			showLocation:Fire("THE FIRST NIGHT", "Hold on. The convoy is leaving.")
		end
	elseif showLocation then
		showLocation:Fire("THE SANCTUARY", "You are safe here.   Press [P] when you want to go back out.")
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
	elseif name == "LORE" then
		if _G.OpenLore then
			playClick()
			state = "lore"
			_G.OpenLore(function() task.defer(function() state = "menu" end) end)
		end
	elseif name == "CONTROLS" and _G.OpenKeybinds then
		playClick()
		state = "settings"
		_G.OpenKeybinds(function() state = "menu" end)
	elseif name == "CONTROLS" then
		playClick()
		state = "controls"
		relabelControls()
		showPanel(controlsPanel)
	elseif name == "CREDITS" then
		playClick()
		state = "credits"
		showPanel(creditsPanel)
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
creditsPanel.Inner.Back.Activated:Connect(function()
	if state ~= "credits" then return end
	playClick(); hidePanel(creditsPanel); state = "menu"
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
local BACK = { [Enum.KeyCode.Tab] = true, [Enum.KeyCode.Escape] = true, [Enum.KeyCode.Backspace] = true, [Enum.KeyCode.ButtonB] = true }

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
	elseif state == "credits" and BACK[k] then
		playClick(); hidePanel(creditsPanel); state = "menu"
	elseif state == "quit" and BACK[k] then
		playClick(); hidePanel(quitConfirm); state = "menu"
	end
end)

-- (lore 1) Dec 25 2026

-- (menu 2) Dec 25 2026
