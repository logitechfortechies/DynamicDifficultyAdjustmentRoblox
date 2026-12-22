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

-- camera changes fade behind the title and the menu, so the text never dims
local shotFade = Instance.new("Frame")
shotFade.Name = "ShotFade"
shotFade.Size = UDim2.fromScale(1, 1)
shotFade.BackgroundColor3 = Color3.new(0, 0, 0)
shotFade.BackgroundTransparency = 1
shotFade.BorderSizePixel = 0
shotFade.ZIndex = 4
shotFade.Parent = gui

---------------------------------------------------------------------------
-- Camera shots (fictional location captions)
---------------------------------------------------------------------------
local SHOTS = {
	{ place = "SHIMOKAWA WARD  \u{2014}  THE SANCTUARY", time = "23:47   \u{00B7}   THE FIRST NIGHT",
	  from = Vector3.new(-100, 38, 292), to = Vector3.new(-92, 31, 280),
	  lookFrom = Vector3.new(-42, 4, 216), lookTo = Vector3.new(-44, 5, 218), dur = 10 },
	{ place = "THE TORII GATE", time = "00:12   \u{00B7}   NOTHING CROSSES IT",
	  from = Vector3.new(-64, 5.6, 238), to = Vector3.new(-60, 5.8, 244),
	  lookFrom = Vector3.new(-47, 17, 270), lookTo = Vector3.new(-47, 15, 272), dur = 9 },
	{ place = "THE KOI POND", time = "00:31   \u{00B7}   STILL WATER",
	  from = Vector3.new(-107, 6, 243), to = Vector3.new(-102, 6.4, 246),
	  lookFrom = Vector3.new(-60, 9, 232), lookTo = Vector3.new(-58, 9, 234), dur = 9 },
	{ place = "THE LAST SHOP", time = "01:05   \u{00B7}   THE LIGHTS STILL WORK",
	  from = Vector3.new(-41, 5.4, 210), to = Vector3.new(-39.5, 5.2, 207),
	  lookFrom = Vector3.new(-36, 5.4, 194), lookTo = Vector3.new(-36.5, 5.4, 194), dur = 9 },
	{ place = "THE CONVOY", time = "01:20   \u{00B7}   THE ROAD BACK IN",
	  from = Vector3.new(-101, 5.2, 206), to = Vector3.new(-99, 4.6, 199),
	  lookFrom = Vector3.new(-97, 3.5, 172), lookTo = Vector3.new(-97, 3.5, 169), dur = 9 },
	{ place = "THE PAGODA", time = "01:40   \u{00B7}   SAFE ZONE",
	  from = Vector3.new(-72, 5.8, 248), to = Vector3.new(-75, 6.4, 252),
	  lookFrom = Vector3.new(-102, 30, 298), lookTo = Vector3.new(-102, 40, 298), dur = 10 },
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
			if not player.Character then player.CharacterAdded:Wait() end
			task.wait(3.2) -- the arrival screen fades first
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

local grade = Instance.new("ColorCorrectionEffect")
grade.Name = "MenuGrade"
grade.Saturation = -0.22
grade.Contrast = 0.16
grade.Brightness = 0.09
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

-- (Nov 23 2026: old cold open + storefront transition removed.)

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
fade.BackgroundTransparency = 0

local function pulsePressAny()
	task.spawn(function()
		while state == "press" do
			tween(pressAny, 1.1, { TextTransparency = 0.15 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
			task.wait(1.15)
			if state ~= "press" then break end
			tween(pressAny, 1.1, { TextTransparency = 0.75 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
			task.wait(1.15)
		end
	end)
end

task.spawn(function()
	task.wait(0.3)
	tween(fade, 2.4, { BackgroundTransparency = 1 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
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
	tween(pressAny, 0.35, { TextTransparency = 1 })
	tween(footer.Hints, 0.8, { TextTransparency = 0.25 })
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
		if was then pcall(function() StarterGui:SetCoreGuiEnabled(t, true) end) end
	end
	if _G.ApplyMouseMode then
		_G.ApplyMouseMode()
	else
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	end
end

local function enterGame(openSettings)
	if state == "leaving" then return end
	state = "leaving"
	transitioning = true
	playClick()
	for i, b in ipairs(buttons) do
		task.delay(0.04 * (i - 1), function()
			tween(b.Label, 0.35, { TextTransparency = 1 })
			tween(b.Index, 0.35, { TextTransparency = 1 })
			tween(b.Bar, 0.2, { Size = UDim2.new(0, 0, 1, -16) })
			tween(b.Sweep, 0.3, { Size = UDim2.new(0, 0, 1, 0) })
		end)
	end
	for _, n in ipairs(TITLE_TEXTS) do tween(titleBlock[n], 0.6, { TextTransparency = 1 }) end
	tween(titleBlock.TitleMain.UIStroke, 0.6, { Transparency = 1 })
	tween(titleBlock.Rule, 0.5, { Size = UDim2.fromOffset(0, 2) })
	for _, l in ipairs({ desc, caption.Place, caption.Time, footer.Version, footer.Hints }) do
		tween(l, 0.4, { TextTransparency = 1 })
	end
	task.wait(0.4)
	-- Close the letterbox to black...
	tween(letterbox.Bottom, 0.75, { Size = UDim2.fromScale(1, 0.51) }, Enum.EasingStyle.Quart, Enum.EasingDirection.In)
	tween(letterbox.Top, 0.75, { Size = UDim2.fromScale(1, 0.51) }, Enum.EasingStyle.Quart, Enum.EasingDirection.In).Completed:Wait()
	-- RE-style transition scene (TransitionController) while it's black
	restoreWorld()
	task.wait(0.35)
	-- ...and open on the player in the Sanctuary.
	tween(letterbox.Bottom, 1.1, { Size = UDim2.fromScale(1, 0) }, Enum.EasingStyle.Quart)
	local open = tween(letterbox.Top, 1.1, { Size = UDim2.fromScale(1, 0) }, Enum.EasingStyle.Quart)
	local lobbyGui = player.PlayerGui:FindFirstChild("LobbyGui")
	local showLocation = lobbyGui and lobbyGui:FindFirstChild("ShowLocation")
	if showLocation then
		task.delay(0.5, function() showLocation:Fire("THE SANCTUARY", "Safe zone   \u{00B7}   Stash at the chest   \u{00B7}   Convoy on the road") end)
	end
	open.Completed:Wait()
	gui.Enabled = false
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
