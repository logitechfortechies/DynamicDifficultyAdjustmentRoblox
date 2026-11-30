-- ItemInspect
--
-- RE-style 3D inspect view: the item turns slowly in the middle of the
-- screen, you can drag it round and zoom in, and its name and description sit
-- in a panel at the bottom right. Models come from HorrorGame.InspectModels
-- (copies of the pickup models) or the weapon viewmodels; anything without a
-- model shows its icon instead.
--
-- API: _G.InspectItem(itemId, opts)   opts.header = "KEY ITEM OBTAINED" (optional)
-- Opened from the inventory (EXAMINE / click the preview) and automatically
-- when a key item is picked up (PickupClient).
--
-- Controls: [Drag] / [A D W S] rotate, [Wheel] zoom, [R] reset, [Backspace] close.

local RunService        = game:GetService("RunService")
local UIS               = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HG           = ReplicatedStorage:WaitForChild("HorrorGame")
local Modules      = HG:WaitForChild("Modules")
local MenuKit      = require(Modules:WaitForChild("MenuKit"))
local ItemRegistry = require(Modules:WaitForChild("ItemRegistry"))

local C = MenuKit.C
local frame, text, new, tween = MenuKit.frame, MenuKit.text, MenuKit.new, MenuKit.tween

local FOV = 26
local SPIN = 0.35        -- idle spin, radians per second
local IDLE_AFTER = 1.6   -- seconds without input before the idle spin resumes

---------------------------------------------------------------------------
-- UI
---------------------------------------------------------------------------
local gui, root = MenuKit.screen("ItemInspect", 46)
local backdrop = frame(gui, { Name = "Backdrop", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.INK, BackgroundTransparency = 0.2, ZIndex = 1 })
-- soft spotlight behind the item
local glow = frame(root, { Size = UDim2.fromOffset(900, 900), Position = UDim2.fromOffset(960, 500), AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundColor3 = Color3.fromRGB(70, 74, 80), BackgroundTransparency = 0.8, ZIndex = 2 })
MenuKit.corner(glow)
new("UIGradient", { Parent = glow, Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.35, 0.65), NumberSequenceKeypoint.new(0.5, 0.45),
	NumberSequenceKeypoint.new(0.65, 0.65), NumberSequenceKeypoint.new(1, 1) }) })

local vf = new("ViewportFrame", { Name = "View", Size = UDim2.fromOffset(1400, 900), Position = UDim2.fromOffset(960, 500),
	AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Ambient = Color3.fromRGB(150, 150, 155),
	LightColor = Color3.fromRGB(255, 248, 236), LightDirection = Vector3.new(-0.6, -1, -0.8), ZIndex = 3, Parent = root })
local cam = new("Camera", { FieldOfView = FOV, Parent = vf })
vf.CurrentCamera = cam
local iconFallback = new("ImageLabel", { Size = UDim2.fromOffset(300, 300), Position = UDim2.fromOffset(960, 500),
	AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 3, Visible = false, Parent = root })

local header = text(root, "", { font = MenuKit.oswald(), size = 26, color = C.AMBER, sz = UDim2.fromOffset(900, 34),
	pos = UDim2.fromOffset(960, 70), anchor = Vector2.new(0.5, 0), x = Enum.TextXAlignment.Center, z = 4 })

local info = frame(root, { Name = "Info", Position = UDim2.fromOffset(1290, 720), Size = UDim2.fromOffset(540, 200),
	BackgroundColor3 = C.INK, BackgroundTransparency = 0.3, ZIndex = 4 })
MenuKit.stroke(info, C.LINE, 0.55)
local iName = text(info, "", { font = MenuKit.gotham(Enum.FontWeight.Medium), size = 24, sz = UDim2.new(1, -48, 0, 32),
	pos = UDim2.fromOffset(24, 18), z = 5 })
local iDesc = text(info, "", { size = 18, color = C.SOFT, wrap = true, y = Enum.TextYAlignment.Top,
	sz = UDim2.new(1, -48, 1, -66), pos = UDim2.fromOffset(24, 56), z = 5 })

text(root, "[Drag] Rotate     [Wheel] Zoom     [R] Reset     [Backspace] Close", { size = 15, color = C.DIM,
	sz = UDim2.fromOffset(1000, 22), pos = UDim2.fromOffset(960, 1030), anchor = Vector2.new(0.5, 0.5), x = Enum.TextXAlignment.Center, z = 4 })
local closeBtn = MenuKit.button(root, "\u{00D7}  CLOSE", { size = 15, color = C.SOFT, bgT = 1, sz = UDim2.fromOffset(120, 30),
	pos = UDim2.fromOffset(110, 1030), anchor = Vector2.new(0, 0.5), z = 4 })
closeBtn.TextXAlignment = Enum.TextXAlignment.Left

---------------------------------------------------------------------------
-- Model + camera
---------------------------------------------------------------------------
local model, baseRel, radius = nil, nil, 1
local yaw, pitch, zoom = 0, 0, 1
local lastInput = 0
local dragging, dragLast = false, nil
local isOpen = false

local function findModel(id)
	local reg = ItemRegistry.get(id)
	local wm = HG:FindFirstChild("WeaponModel")
	if reg and reg.isWeapon and reg.modelName and wm then
		local gun = wm:FindFirstChild(reg.modelName)
		if gun then return gun end
	end
	local f = HG:FindFirstChild("InspectModels")
	local m = f and f:FindFirstChild(id)
	if m then return m end
	return wm and wm:FindFirstChild(id)
end

local function clear()
	if model then model:Destroy() end
	model = nil
end

local function place()
	if not model then return end
	-- turn about the bounding-box center
	local rot = CFrame.Angles(pitch, 0, 0) * CFrame.Angles(0, yaw, 0)
	model:PivotTo(rot * baseRel)
	local dist = radius / math.tan(math.rad(FOV / 2)) * 1.15 / zoom
	cam.CFrame = CFrame.lookAt(Vector3.new(0, 0, dist), Vector3.zero)
end

local function load(id)
	clear()
	local src = findModel(id)
	if not src then return false end
	local c = src:Clone()
	if c:IsA("BasePart") then
		local m = Instance.new("Model")
		c.Parent = m
		m.PrimaryPart = c
		c = m
	end
	for _, d in ipairs(c:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("ProximityPrompt") or d:IsA("Light") or d:IsA("ParticleEmitter") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	local cf, size = c:GetBoundingBox()
	-- bounding box onto the world axes, longest side across the screen
	local align = CFrame.new()
	if size.Z > size.X and size.Z >= size.Y then align = CFrame.Angles(0, math.rad(90), 0) end
	baseRel = align * cf:Inverse() * c:GetPivot()
	radius = math.max(0.15, size.Magnitude / 2)
	c.Parent = vf
	model = c
	return true
end

local function reset()
	yaw, pitch, zoom = math.rad(-25), math.rad(12), 1
	place()
end

---------------------------------------------------------------------------
-- Open / close
---------------------------------------------------------------------------
local function close()
	if not isOpen then return end
	isOpen = false
	dragging = false
	gui.Enabled = false
	clear()
	MenuKit.blur("ItemInspect", false)
	MenuKit.popFocus("ItemInspect")
end

local pendingOpen = nil
local function open(itemId, opts)
	opts = type(opts) == "table" and opts or {}
	local reg = type(itemId) == "string" and ItemRegistry.get(itemId)
	if not reg or not MenuKit.canOpen() then return end
	if not isOpen and MenuKit.hasFocus() then
		-- a file, the safe dial or the shop is up: show the item once it closes
		local token = {}
		pendingOpen = token
		task.spawn(function()
			local t0 = os.clock()
			while MenuKit.hasFocus() and os.clock() - t0 < 60 do task.wait(0.1) end
			if pendingOpen == token and not MenuKit.hasFocus() then
				pendingOpen = nil
				task.wait(0.15)
				open(itemId, opts)
			end
		end)
		return
	end
	pendingOpen = nil
	iName.Text = reg.name or itemId
	iDesc.Text = reg.description or ""
	header.Text = opts.header or ""
	header.Visible = opts.header ~= nil
	local has3d = load(itemId)
	vf.Visible = has3d
	iconFallback.Visible = not has3d
	if not has3d then MenuKit.setIcon(iconFallback, reg.icon) end
	reset()
	lastInput = 0
	if not isOpen then
		isOpen = true
		MenuKit.pushFocus("ItemInspect")
		MenuKit.blur("ItemInspect", true)
		gui.Enabled = true
		backdrop.BackgroundTransparency = 1
		tween(backdrop, 0.25, { BackgroundTransparency = 0.2 })
		info.Position = UDim2.fromOffset(1320, 720)
		tween(info, 0.35, { Position = UDim2.fromOffset(1290, 720) }, Enum.EasingStyle.Quint)
		MenuKit.sound(MenuKit.SND.click, 0.3)
	end
end

_G.InspectItem = open
_G.IsInspecting = function() return isOpen end
closeBtn.Activated:Connect(close)

---------------------------------------------------------------------------
-- Input
---------------------------------------------------------------------------
local held = {}
UIS.InputBegan:Connect(function(input)
	if not isOpen then return end
	local k = input.KeyCode
	if k == Enum.KeyCode.Backspace or k == Enum.KeyCode.Escape or k == Enum.KeyCode.ButtonB then
		close()
	elseif k == Enum.KeyCode.R or k == Enum.KeyCode.ButtonY then
		reset(); lastInput = os.clock()
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragLast = input.Position
	else
		held[k] = true
	end
end)
UIS.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = false
	end
	held[input.KeyCode] = nil
end)
UIS.InputChanged:Connect(function(input)
	if not isOpen then return end
	if input.UserInputType == Enum.UserInputType.MouseWheel then
		zoom = math.clamp(zoom * (input.Position.Z > 0 and 1.15 or 1 / 1.15), 0.6, 2.6)
		lastInput = os.clock()
	elseif dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		local d = input.Position - (dragLast or input.Position)
		dragLast = input.Position
		yaw += d.X * 0.012
		pitch = math.clamp(pitch + d.Y * 0.012, -1.4, 1.4)
		lastInput = os.clock()
	end
end)

RunService.RenderStepped:Connect(function(dt)
	if not isOpen then return end
	if _G.MENU_OPEN then close() return end
	local turn = 0
	if held[Enum.KeyCode.A] or held[Enum.KeyCode.Left] then turn -= 1 end
	if held[Enum.KeyCode.D] or held[Enum.KeyCode.Right] then turn += 1 end
	local tilt = 0
	if held[Enum.KeyCode.W] or held[Enum.KeyCode.Up] then tilt -= 1 end
	if held[Enum.KeyCode.S] or held[Enum.KeyCode.Down] then tilt += 1 end
	if turn ~= 0 or tilt ~= 0 then
		yaw += turn * dt * 2.2
		pitch = math.clamp(pitch + tilt * dt * 2.2, -1.4, 1.4)
		lastInput = os.clock()
	elseif not dragging and os.clock() - lastInput > IDLE_AFTER then
		yaw += dt * SPIN
	end
	place()
end)

local died = HG:WaitForChild("Remotes"):FindFirstChild("PlayerDied")
if died then died.OnClientEvent:Connect(close) end
