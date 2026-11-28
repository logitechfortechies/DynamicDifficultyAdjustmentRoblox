-- SafeDial
--
-- The combination-safe puzzle. Triggering a safe's prompt (SafePrompt with a
-- SafeId attribute, set up by WardSecretsService) opens the dial:
--   * turn the dial LEFT (A / Left / wheel up) or RIGHT (D / Right / wheel
--     down), or drag it round with the mouse
--   * CHECK (Space / Enter / E) locks in the number at the top together with
--     the direction you last turned
--   * three numbers are sent to the server (SafeTry), which knows the code
--   * Q clears, Backspace / Esc walks away
-- Codes are hidden in files (e.g. "Left to the month, right to the day...").
-- Safes you've already opened stay open for you (player attribute SafesOpened).

local Players                = game:GetService("Players")
local RunService             = game:GetService("RunService")
local UIS                    = game:GetService("UserInputService")
local ReplicatedStorage      = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")

local player   = Players.LocalPlayer
local HG       = ReplicatedStorage:WaitForChild("HorrorGame")
local Modules  = HG:WaitForChild("Modules")
local MenuKit  = require(Modules:WaitForChild("MenuKit"))
local WardInfo = require(Modules:WaitForChild("WardInfo"))
local safeTry  = HG:WaitForChild("Remotes"):WaitForChild("SafeTry")

local C = MenuKit.C
local frame, text, new, tween = MenuKit.frame, MenuKit.text, MenuKit.new, MenuKit.tween

local N = WardInfo.DialNumbers
local STEP = 360 / N
local ENTRIES = 3
local REPEAT_DELAY, REPEAT_RATE = 0.28, 0.07

local SND_TICK  = MenuKit.SND.hover  -- SOUND:TICK
local SND_CHECK = MenuKit.SND.click  -- SOUND:CHECK
local SND_OPEN  = "rbxassetid://9114881757" -- iron latch (Pro Sound Effects)
local SND_FAIL  = "rbxassetid://9114881879" -- latch rattle (Pro Sound Effects)

local STEEL      = Color3.fromRGB(58, 62, 66)
local STEEL_DARK = Color3.fromRGB(30, 32, 35)
local STEEL_LITE = Color3.fromRGB(96, 100, 104)

---------------------------------------------------------------------------
-- UI
---------------------------------------------------------------------------
local gui, root = MenuKit.screen("SafeDial", 44)
local backdrop = frame(gui, { Name = "Backdrop", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.INK, BackgroundTransparency = 0.25, ZIndex = 1 })

local title = text(root, "", { font = MenuKit.oswald(), size = 34, sz = UDim2.fromOffset(900, 42), pos = UDim2.fromOffset(960, 40),
	anchor = Vector2.new(0.5, 0), x = Enum.TextXAlignment.Center, z = 3 })
text(root, "Turn the dial and check each number. Left or right matters.", { size = 17, color = C.SOFT, sz = UDim2.fromOffset(900, 24),
	pos = UDim2.fromOffset(960, 86), anchor = Vector2.new(0.5, 0), x = Enum.TextXAlignment.Center, z = 3 })

-- the safe door
local face = frame(root, { Name = "Face", Size = UDim2.fromOffset(780, 800), Position = UDim2.fromOffset(960, 540),
	AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = STEEL, ZIndex = 2 })
new("UIGradient", { Parent = face, Rotation = 35, Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, STEEL_LITE), ColorSequenceKeypoint.new(0.45, STEEL), ColorSequenceKeypoint.new(1, STEEL_DARK) }) })
MenuKit.stroke(face, Color3.fromRGB(12, 13, 14), 0, 4)
new("UICorner", { CornerRadius = UDim.new(0, 10), Parent = face })
local inset = frame(face, { Size = UDim2.new(1, -60, 1, -60), Position = UDim2.fromOffset(30, 30), BackgroundTransparency = 1, ZIndex = 2 })
MenuKit.stroke(inset, Color3.fromRGB(20, 21, 23), 0.35, 2)
new("UICorner", { CornerRadius = UDim.new(0, 6), Parent = inset })
for _, p in ipairs({ { 52, 52 }, { 728, 52 }, { 52, 748 }, { 728, 748 } }) do
	local r = frame(face, { Size = UDim2.fromOffset(14, 14), Position = UDim2.fromOffset(p[1], p[2]), AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = STEEL_LITE, ZIndex = 3 })
	MenuKit.corner(r)
	MenuKit.stroke(r, STEEL_DARK, 0.2, 1)
end
for _, y in ipairs({ 170, 630 }) do
	frame(face, { Size = UDim2.fromOffset(16, 90), Position = UDim2.fromOffset(-8, y), BackgroundColor3 = STEEL_DARK, ZIndex = 1 })
end

-- dial
local DIAL = 470
local DC = Vector2.new(380, 330)
local dialBase = frame(face, { Name = "Dial", Size = UDim2.fromOffset(DIAL, DIAL), Position = UDim2.fromOffset(DC.X, DC.Y),
	AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(26, 27, 29), ZIndex = 3 })
MenuKit.corner(dialBase)
MenuKit.stroke(dialBase, Color3.fromRGB(150, 152, 150), 0.1, 3)
new("UIGradient", { Parent = dialBase, Rotation = 60, Color = ColorSequence.new(Color3.fromRGB(64, 66, 70), Color3.fromRGB(18, 19, 21)) })
local ticks = {}
for n = 0, N - 1 do
	local major = n % 5 == 0
	local t = frame(dialBase, { Size = UDim2.fromOffset(major and 4 or 2, major and 26 or 14), AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = C.BONE, BackgroundTransparency = major and 0 or 0.25, ZIndex = 5 })
	local lab = nil
	if major then
		lab = text(dialBase, tostring(n), { font = MenuKit.oswald(Enum.FontWeight.Medium), size = 26, color = C.BONE,
			sz = UDim2.fromOffset(44, 30), anchor = Vector2.new(0.5, 0.5), x = Enum.TextXAlignment.Center, z = 5 })
	end
	ticks[n] = { tick = t, label = lab, r = major and 206 or 211 }
end
-- center knob
local knob = frame(dialBase, { Size = UDim2.fromOffset(190, 190), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundColor3 = Color3.fromRGB(72, 74, 78), ZIndex = 6 })
MenuKit.corner(knob)
MenuKit.stroke(knob, Color3.fromRGB(16, 17, 18), 0, 3)
new("UIGradient", { Parent = knob, Rotation = -40, Color = ColorSequence.new(Color3.fromRGB(140, 142, 146), Color3.fromRGB(40, 42, 45)) })
local knobCap = frame(knob, { Size = UDim2.fromOffset(70, 70), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundColor3 = Color3.fromRGB(34, 35, 38), ZIndex = 7 })
MenuKit.corner(knobCap)
-- index mark at the top
frame(face, { Size = UDim2.fromOffset(18, 18), Position = UDim2.fromOffset(DC.X, DC.Y - DIAL / 2 - 14),
	AnchorPoint = Vector2.new(0.5, 0.5), Rotation = 45, BackgroundColor3 = C.RED, ZIndex = 4 })

-- direction hints either side of the dial
local leftHint = text(face, "\u{2039}  LEFT", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 18, color = C.DIM,
	sz = UDim2.fromOffset(120, 24), pos = UDim2.fromOffset(DC.X - 80, 610), anchor = Vector2.new(1, 0.5),
	x = Enum.TextXAlignment.Right, z = 4 })
local rightHint = text(face, "RIGHT  \u{203A}", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 18, color = C.DIM,
	sz = UDim2.fromOffset(120, 24), pos = UDim2.fromOffset(DC.X + 80, 610), anchor = Vector2.new(0, 0.5), z = 4 })

-- handle on the right
local handle = frame(face, { Size = UDim2.fromOffset(150, 34), Position = UDim2.fromOffset(690, 330), AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundColor3 = Color3.fromRGB(150, 152, 154), ZIndex = 4 })
new("UICorner", { CornerRadius = UDim.new(0, 10), Parent = handle })
new("UIGradient", { Parent = handle, Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(200, 202, 204), Color3.fromRGB(70, 72, 75)) })
local hub = frame(face, { Size = UDim2.fromOffset(64, 64), Position = UDim2.fromOffset(690, 330), AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundColor3 = Color3.fromRGB(44, 46, 49), ZIndex = 5 })
MenuKit.corner(hub)
MenuKit.stroke(hub, Color3.fromRGB(14, 15, 16), 0, 2)

-- number window + the three entries
local windowBox = frame(face, { Size = UDim2.fromOffset(120, 60), Position = UDim2.fromOffset(DC.X, 610), AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundColor3 = Color3.fromRGB(10, 10, 11), ZIndex = 3 })
MenuKit.stroke(windowBox, Color3.fromRGB(110, 112, 114), 0.3, 2)
local readout = text(windowBox, "00", { font = MenuKit.oswald(Enum.FontWeight.Medium), size = 40, color = C.AMBER, sz = UDim2.fromScale(1, 1),
	x = Enum.TextXAlignment.Center, z = 4 })
local entryBoxes = {}
for i = 1, ENTRIES do
	local b = frame(face, { Size = UDim2.fromOffset(140, 52), Position = UDim2.fromOffset(DC.X + (i - 2) * 160, 698),
		AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(16, 17, 19), BackgroundTransparency = 0.1, ZIndex = 3 })
	local s = MenuKit.stroke(b, C.LINE, 0.6, 1)
	local l = text(b, "\u{2014}", { font = MenuKit.oswald(), size = 26, color = C.DIM, sz = UDim2.fromScale(1, 1), x = Enum.TextXAlignment.Center, z = 4 })
	entryBoxes[i] = { box = b, stroke = s, label = l }
end

local status = text(root, "", { font = MenuKit.gotham(Enum.FontWeight.Medium), size = 20, color = C.SOFT, sz = UDim2.fromOffset(900, 28),
	pos = UDim2.fromOffset(960, 968), anchor = Vector2.new(0.5, 0.5), x = Enum.TextXAlignment.Center, z = 3 })
text(root, "[A / D] Rotate     [Space] Check     [Q] Clear     [Backspace] Cancel", { size = 15, color = C.DIM,
	sz = UDim2.fromOffset(1000, 22), pos = UDim2.fromOffset(960, 1032), anchor = Vector2.new(0.5, 0.5), x = Enum.TextXAlignment.Center, z = 3 })
local closeBtn = MenuKit.button(root, "\u{00D7}  CANCEL", { size = 15, color = C.SOFT, bgT = 1, sz = UDim2.fromOffset(140, 30),
	pos = UDim2.fromOffset(110, 1032), anchor = Vector2.new(0, 0.5), z = 3 })
closeBtn.TextXAlignment = Enum.TextXAlignment.Left

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------
local isOpen, busy = false, false
local safeId, safePart = nil, nil
local value, shownAngle = 0, 0
local lastDir = nil
local entries = {}
local dragAngle = nil
local dragAccum = 0
local holdDir, holdNext = 0, 0
local shake = 0

local function setStatus(msg, color)
	status.Text = msg or ""
	status.TextColor3 = color or C.SOFT
end

local function layoutDial()
	local c = DIAL / 2
	for n = 0, N - 1 do
		local t = ticks[n]
		local deg = n * STEP + shownAngle
		local a = math.rad(deg)
		local sx, sy = math.sin(a), -math.cos(a)
		t.tick.Position = UDim2.fromOffset(c + sx * t.r, c + sy * t.r)
		t.tick.Rotation = deg
		if t.label then
			t.label.Position = UDim2.fromOffset(c + sx * 170, c + sy * 170)
			t.label.Rotation = deg
		end
	end
	knob.Rotation = shownAngle
end

local function renderEntries()
	for i, e in ipairs(entryBoxes) do
		local v = entries[i]
		if v then
			e.label.Text = ("%s  %02d"):format(v[1], v[2])
			e.label.TextColor3 = C.BONE
			e.stroke.Transparency = 0.2
		else
			e.label.Text = "\u{2014}"
			e.label.TextColor3 = C.DIM
			e.stroke.Transparency = i == #entries + 1 and 0.25 or 0.6
		end
	end
	leftHint.TextColor3 = lastDir == "L" and C.AMBER or C.DIM
	rightHint.TextColor3 = lastDir == "R" and C.AMBER or C.DIM
end

local function turn(dir) -- dir: +1 = left (counter-clockwise), -1 = right
	if busy then return end
	value = (value + dir) % N
	lastDir = dir > 0 and "L" or "R"
	readout.Text = ("%02d"):format(value)
	MenuKit.sound(SND_TICK, 0.12, 1.5 + math.random() * 0.2)
	renderEntries()
end

local function clearEntries(msg)
	entries = {}
	lastDir = nil
	renderEntries()
	setStatus(msg)
end

---------------------------------------------------------------------------
-- Open / close / check
---------------------------------------------------------------------------
local function close()
	if not isOpen then return end
	isOpen = false
	gui.Enabled = false
	holdDir = 0
	dragAngle = nil
	MenuKit.blur("SafeDial", false)
	MenuKit.popFocus("SafeDial")
end

local function openedSet()
	local set = {}
	for id in string.gmatch(player:GetAttribute("SafesOpened") or "", "[^,]+") do set[id] = true end
	return set
end

local function open(id, part, label)
	if isOpen or not MenuKit.canOpen() then return end
	if openedSet()[id] then
		if _G.ShowHint then _G.ShowHint("The safe is empty.") end
		return
	end
	safeId, safePart = id, part
	title.Text = string.upper(label or "Safe")
	value, shownAngle, busy, shake = 0, 0, false, 0
	readout.Text = "00"
	handle.Rotation = 0
	face.Position = UDim2.fromOffset(960, 540)
	clearEntries("")
	layoutDial()
	isOpen = true
	MenuKit.pushFocus("SafeDial")
	MenuKit.blur("SafeDial", true)
	gui.Enabled = true
	backdrop.BackgroundTransparency = 1
	tween(backdrop, 0.25, { BackgroundTransparency = 0.25 })
	face.Size = UDim2.fromOffset(740, 760)
	tween(face, 0.3, { Size = UDim2.fromOffset(780, 800) }, Enum.EasingStyle.Back)
	MenuKit.sound(SND_CHECK, 0.35, 0.8)
end

local function check()
	if busy or #entries >= ENTRIES then return end
	if not lastDir then
		setStatus("Turn the dial first.", C.DIM)
		return
	end
	table.insert(entries, { lastDir, value })
	lastDir = nil
	MenuKit.sound(SND_CHECK, 0.4, 1.1)
	renderEntries()
	setStatus("")
	if #entries < ENTRIES then return end

	task.spawn(function()
		busy = true
		setStatus("...", C.DIM)
		local sent = {}
		for i, e in ipairs(entries) do sent[i] = { e[1], e[2] } end
		local okCall, ok, result = pcall(function() return safeTry:InvokeServer(safeId, sent) end)
		if not isOpen then busy = false return end
		if okCall and ok then
			-- clunk, the handle turns, the door swings
			MenuKit.sound(SND_OPEN, 0.55)
			setStatus("The lock gives way with a heavy clunk.", C.GREEN)
			tween(handle, 0.45, { Rotation = 90 }, Enum.EasingStyle.Back)
			task.wait(0.7)
			tween(face, 0.5, { Position = UDim2.fromOffset(960 - 140, 540) }, Enum.EasingStyle.Quad)
			task.wait(0.6)
			busy = false
			close()
			if type(result) == "table" and _G.PushPickupFeed then
				if (tonumber(result.yen) or 0) > 0 then
					pcall(_G.PushPickupFeed, nil, 1, { header = "FOUND IN THE SAFE",
						name = WardInfo.Currency.symbol .. " " .. WardInfo.formatYen(result.yen),
						icon = "text:" .. WardInfo.Currency.symbol, color = C.AMBER })
				end
				for _, it in ipairs(type(result.items) == "table" and result.items or {}) do
					if type(it) == "table" and type(it.id) == "string" then
						pcall(_G.PushPickupFeed, it.id, tonumber(it.q) or 1, it.dropped and { full = true } or nil)
					end
				end
			end
		else
			local why = okCall and result or "error"
			busy = false
			shake = 1
			MenuKit.sound(SND_FAIL, 0.5, 0.55)
			if why == "far" then
				close()
			elseif why == "empty" then
				close()
				if _G.ShowHint then _G.ShowHint("The safe is empty.") end
			else
				clearEntries(why == "busy" and "Wait a moment..." or "Nothing happens.")
				status.TextColor3 = C.RED
			end
		end
	end)
end

---------------------------------------------------------------------------
-- Prompts: open the dial; keep safes you've opened open (locally)
---------------------------------------------------------------------------
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	local id = prompt:GetAttribute("SafeId")
	if type(id) ~= "string" then return end
	open(id, prompt.Parent, prompt.ObjectText)
end)

local function refreshOpened()
	local set = openedSet()
	local folder = workspace:FindFirstChild("WardSecrets")
	folder = folder and folder:FindFirstChild("Safes")
	if not folder then return end
	for _, m in ipairs(folder:GetChildren()) do
		local id = m:GetAttribute("SafeId")
		if id and set[id] then
			for _, d in ipairs(m:GetDescendants()) do
				if d:IsA("ProximityPrompt") then d.Enabled = false end
			end
			local door = m:FindFirstChild("Door")
			if door and door:IsA("BasePart") and not door:GetAttribute("LocalOpen") then
				door:SetAttribute("LocalOpen", true)
				local hinge = door.CFrame * CFrame.new(-door.Size.X / 2, 0, 0)
				local goal = hinge * CFrame.Angles(0, math.rad(100), 0) * CFrame.new(door.Size.X / 2, 0, 0)
				tween(door, 0.8, { CFrame = goal })
			end
		end
	end
end
player:GetAttributeChangedSignal("SafesOpened"):Connect(refreshOpened)
task.spawn(function()
	while true do
		task.wait(3)
		pcall(refreshOpened)
	end
end)

---------------------------------------------------------------------------
-- Input
---------------------------------------------------------------------------
closeBtn.Activated:Connect(function() if not busy then close() end end)

local function dialCenterScreen()
	local a, s = dialBase.AbsolutePosition, dialBase.AbsoluteSize
	return a + s / 2, s.X / 2
end

UIS.InputBegan:Connect(function(input)
	if not isOpen then return end
	local k = input.KeyCode
	if k == Enum.KeyCode.Backspace or k == Enum.KeyCode.Escape or k == Enum.KeyCode.ButtonB then
		if not busy then close() end
	elseif k == Enum.KeyCode.A or k == Enum.KeyCode.Left or k == Enum.KeyCode.DPadLeft then
		turn(1); holdDir = 1; holdNext = os.clock() + REPEAT_DELAY
	elseif k == Enum.KeyCode.D or k == Enum.KeyCode.Right or k == Enum.KeyCode.DPadRight then
		turn(-1); holdDir = -1; holdNext = os.clock() + REPEAT_DELAY
	elseif k == Enum.KeyCode.Space or k == Enum.KeyCode.Return or k == Enum.KeyCode.KeypadEnter
		or k == Enum.KeyCode.E or k == Enum.KeyCode.ButtonA then
		check()
	elseif k == Enum.KeyCode.Q or k == Enum.KeyCode.ButtonX then
		if not busy then clearEntries("") end
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		local c, r = dialCenterScreen()
		local d = Vector2.new(input.Position.X, input.Position.Y) - c
		if d.Magnitude <= r * 1.05 then
			dragAngle = math.deg(math.atan2(d.X, -d.Y))
			dragAccum = 0
		end
	end
end)

UIS.InputEnded:Connect(function(input)
	local k = input.KeyCode
	if (holdDir == 1 and (k == Enum.KeyCode.A or k == Enum.KeyCode.Left or k == Enum.KeyCode.DPadLeft))
		or (holdDir == -1 and (k == Enum.KeyCode.D or k == Enum.KeyCode.Right or k == Enum.KeyCode.DPadRight)) then
		holdDir = 0
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragAngle = nil
	end
end)

UIS.InputChanged:Connect(function(input)
	if not isOpen then return end
	if input.UserInputType == Enum.UserInputType.MouseWheel then
		turn(input.Position.Z > 0 and 1 or -1)
	elseif dragAngle and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		local c = dialCenterScreen()
		local d = Vector2.new(input.Position.X, input.Position.Y) - c
		if d.Magnitude < 8 then return end
		local ang = math.deg(math.atan2(d.X, -d.Y))
		local delta = (ang - dragAngle + 540) % 360 - 180 -- clockwise positive
		dragAngle = ang
		dragAccum += delta
		while dragAccum >= STEP do dragAccum -= STEP; turn(-1) end -- clockwise = right
		while dragAccum <= -STEP do dragAccum += STEP; turn(1) end
	end
end)

RunService.RenderStepped:Connect(function(dt)
	if not isOpen then return end
	if _G.MENU_OPEN then close() return end
	if holdDir ~= 0 and os.clock() >= holdNext then
		turn(holdDir)
		holdNext = os.clock() + REPEAT_RATE
	end
	-- ease the drawn dial toward the value (shortest way round)
	local target = -value * STEP
	local diff = (target - shownAngle + 540) % 360 - 180
	shownAngle += diff * math.min(1, dt * 18)
	if math.abs(diff) < 0.05 then shownAngle = target end
	layoutDial()
	if shake > 0 then
		shake = math.max(0, shake - dt * 3)
		face.Position = UDim2.fromOffset(960 + math.sin(os.clock() * 60) * 10 * shake, 540)
	end
	if safePart and safePart.Parent then
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hrp and (hrp.Position - safePart.Position).Magnitude > 14 then close() end
	end
end)

local died = HG.Remotes:FindFirstChild("PlayerDied")
if died then died.OnClientEvent:Connect(close) end
