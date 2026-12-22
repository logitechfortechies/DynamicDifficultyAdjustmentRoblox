-- ItemInspect
--
-- RE-style 3D inspect view: the item turns slowly in the middle of the
-- screen, you can drag it round and zoom in, and its name and description sit
-- in a panel at the bottom right. Models come from HorrorGame.WeaponSkins (for
-- equipped 3D firearm skins), HorrorGame.WeaponModel, or HorrorGame.InspectModels;
-- anything without a model shows its icon instead.
--
-- API: _G.InspectItem(itemId, opts)   opts.header = "KEY ITEM OBTAINED" (optional)
--                                     opts.skinId = "WS_..." (optional override)
-- Opened from the inventory (EXAMINE / click the preview) and automatically
-- when a key item is picked up (PickupClient).
--
-- Controls: [Drag] / [A D W S] rotate, [Wheel] zoom, [R] reset, [Backspace] close.

local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local UIS               = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer  = Players.LocalPlayer
local HG           = ReplicatedStorage:WaitForChild("HorrorGame")
local Modules      = HG:WaitForChild("Modules")
local MenuKit      = require(Modules:WaitForChild("MenuKit"))
local ItemRegistry = require(Modules:WaitForChild("ItemRegistry"))
local okCos, CosmeticCatalog = pcall(require, Modules:WaitForChild("CosmeticCatalog", 5))
if not okCos then CosmeticCatalog = nil end

local C = MenuKit.C
local frame, text, new, tween = MenuKit.frame, MenuKit.text, MenuKit.new, MenuKit.tween

local FOV = 26
local SPIN = 0.35        -- idle spin, radians per second
local IDLE_AFTER = 1.6   -- seconds without input before the idle spin resumes

local DEFAULT_AMBIENT = Color3.fromRGB(165, 168, 174)
local DEFAULT_LIGHT   = Color3.fromRGB(255, 248, 236)
local SKIN_AMBIENT    = Color3.fromRGB(235, 240, 248)
local SKIN_LIGHT      = Color3.fromRGB(255, 252, 244)

local RARITY_COLORS = {
	MilSpec    = Color3.fromRGB(95, 140, 255),
	Restricted = Color3.fromRGB(164, 96, 255),
	Classified = Color3.fromRGB(232, 78, 224),
	Covert     = Color3.fromRGB(246, 86, 78),
	Mythic     = Color3.fromRGB(255, 206, 68),
	Sovereign  = Color3.fromRGB(115, 255, 228),
}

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
	AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Ambient = DEFAULT_AMBIENT,
	LightColor = DEFAULT_LIGHT, LightDirection = Vector3.new(-0.55, -0.85, -0.8), ZIndex = 3, Parent = root })
local cam = new("Camera", { FieldOfView = FOV, Parent = vf })
vf.CurrentCamera = cam
local iconFallback = new("ImageLabel", { Size = UDim2.fromOffset(300, 300), Position = UDim2.fromOffset(960, 500),
	AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 3, Visible = false, Parent = root })

local header = text(root, "", { font = MenuKit.oswald(), size = 26, color = C.AMBER, sz = UDim2.fromOffset(900, 34),
	pos = UDim2.fromOffset(960, 70), anchor = Vector2.new(0.5, 0), x = Enum.TextXAlignment.Center, z = 4 })

local info = frame(root, { Name = "Info", Position = UDim2.fromOffset(1290, 720), Size = UDim2.fromOffset(540, 210),
	BackgroundColor3 = C.INK, BackgroundTransparency = 0.3, ZIndex = 4 })
MenuKit.stroke(info, C.LINE, 0.55)
local iName = text(info, "", { font = MenuKit.gotham(Enum.FontWeight.Medium), size = 24, sz = UDim2.new(1, -48, 0, 32),
	pos = UDim2.fromOffset(24, 16), z = 5 })
local iSkin = text(info, "", { font = MenuKit.oswald(), size = 16, color = C.AMBER, sz = UDim2.new(1, -48, 0, 22),
	pos = UDim2.fromOffset(24, 48), z = 5 })
iSkin.Visible = false
local iDesc = text(info, "", { size = 18, color = C.SOFT, wrap = true, y = Enum.TextYAlignment.Top,
	sz = UDim2.new(1, -48, 1, -66), pos = UDim2.fromOffset(24, 56), z = 5 })

text(root, "[Drag] Rotate     [Wheel] Zoom     [R] Reset     [Backspace] Close", { size = 15, color = C.DIM,
	sz = UDim2.fromOffset(1000, 22), pos = UDim2.fromOffset(960, 1030), anchor = Vector2.new(0.5, 0.5), x = Enum.TextXAlignment.Center, z = 4 })
local closeBtn = MenuKit.button(root, "\u{00D7}  CLOSE", { size = 15, color = C.SOFT, bgT = 1, sz = UDim2.fromOffset(120, 30),
	pos = UDim2.fromOffset(110, 1030), anchor = Vector2.new(0, 0.5), z = 4 })
closeBtn.TextXAlignment = Enum.TextXAlignment.Left

---------------------------------------------------------------------------
-- Model + skin resolution + camera
---------------------------------------------------------------------------
local model, baseRel, radius = nil, nil, 1
local yaw, pitch, zoom = 0, 0, 1
local lastInput = 0
local dragging, dragLast = false, nil
local isOpen = false
local currentItemId, currentOpts = nil, nil

local function resolveEquippedWeaponSkin(id, opts)
	local reg = ItemRegistry.get(id)
	if not (reg and reg.isWeapon and CosmeticCatalog) then return nil end
	local weaponId = reg.weaponId or id
	local skinId = (opts and opts.skinId) or (LocalPlayer and tostring(LocalPlayer:GetAttribute("WeaponSkin_" .. weaponId) or "Standard")) or "Standard"
	if skinId == "" or skinId == "Standard" then return nil end
	local sk = CosmeticCatalog.get("WeaponSkins", skinId)
	if sk and (sk.weapon == weaponId or (opts and opts.skinId)) then
		return sk
	end
	return nil
end

local function findModel(id, opts)
	local reg = ItemRegistry.get(id)
	local wm = HG:FindFirstChild("WeaponModel") or HG:FindFirstChild("WeaponModels")
	if reg and reg.isWeapon then
		local sk = resolveEquippedWeaponSkin(id, opts)
		if sk and sk.model then
			local sf = HG:FindFirstChild("WeaponSkins")
			local skinModel = sf and sf:FindFirstChild(sk.model)
			if skinModel then return skinModel, sk end
		end
		if CosmeticCatalog and CosmeticCatalog.resolveWeaponSource and not (opts and opts.skinId) then
			local resolved = CosmeticCatalog.resolveWeaponSource(LocalPlayer, reg.weaponId or id, reg.modelName)
			if resolved then return resolved, sk end
		end
		if reg.modelName and wm then
			local gun = wm:FindFirstChild(reg.modelName)
			if gun then return gun, nil end
		end
	end
	local f = HG:FindFirstChild("InspectModels")
	local m = f and f:FindFirstChild(id)
	if m then return m, nil end
	local veh = HG:FindFirstChild("Vehicles")
	local vm = veh and veh:FindFirstChild("TLN_" .. id)
	if vm then return vm, nil end
	return wm and wm:FindFirstChild(id), nil
end

local function visibleBounds(m)
	local minV = Vector3.new(math.huge, math.huge, math.huge)
	local maxV = Vector3.new(-math.huge, -math.huge, -math.huge)
	local any = false
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") and p.Transparency < 0.98 then
			any = true
			local cf, h = p.CFrame, p.Size * 0.5
			for sx = -1, 1, 2 do
				for sy = -1, 1, 2 do
					for sz = -1, 1, 2 do
						local wp = cf:PointToWorldSpace(Vector3.new(h.X * sx, h.Y * sy, h.Z * sz))
						minV = minV:Min(wp)
						maxV = maxV:Max(wp)
					end
				end
			end
		end
	end
	if not any then
		local cf, sz = m:GetBoundingBox()
		return cf.Position, sz
	end
	return (minV + maxV) * 0.5, (maxV - minV)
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

local function load(id, opts)
	clear()
	local src, skin = findModel(id, opts)
	if not src then return false, nil end
	local c = src:Clone()
	if c:IsA("BasePart") then
		local m = Instance.new("Model")
		c.Parent = m
		m.PrimaryPart = c
		c = m
	end
	local keepHandle = nil
	for _, d in ipairs(c:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("ProximityPrompt") or d:IsA("Light")
			or d:IsA("ParticleEmitter") or d:IsA("JointInstance") or d:IsA("WeldConstraint")
		then
			d:Destroy()
		elseif d:IsA("BasePart") then
			local lname = d.Name:lower()
			if lname == "end" then
				d:Destroy()
			else
				d.Anchored = true
				d.CanCollide = false
				d.CanTouch = false
				d.CanQuery = false
				d.CastShadow = false
				if lname == "handle" then
					d.Transparency = 1
					keepHandle = d
				end
			end
		end
	end
	if keepHandle then
		c.PrimaryPart = keepHandle
	end

	-- Bright studio lighting for firearms & custom 3D skins so PBR SurfaceAppearances pop clearly
	local reg = ItemRegistry.get(id)
	local isGun = reg and reg.isWeapon
	if skin and skin.model then
		local fx = CosmeticCatalog and CosmeticCatalog.WEAPON_FX and CosmeticCatalog.WEAPON_FX[skin.model]
		vf.Ambient = SKIN_AMBIENT
		vf.LightColor = fx and SKIN_LIGHT:Lerp(fx.primary, fx.tier == "Mythic" and 0.24 or 0.14) or SKIN_LIGHT
		glow.BackgroundColor3 = (fx and fx.primary) or skin.swatch or Color3.fromRGB(70, 74, 80)
	elseif isGun then
		vf.Ambient = SKIN_AMBIENT
		vf.LightColor = SKIN_LIGHT
		glow.BackgroundColor3 = Color3.fromRGB(70, 74, 80)
	else
		vf.Ambient = DEFAULT_AMBIENT
		vf.LightColor = DEFAULT_LIGHT
		glow.BackgroundColor3 = Color3.fromRGB(70, 74, 80)
	end

	-- Compute tight visible bounds so invisible Handle parts never skew centering or zoom
	local ctr, size = visibleBounds(c)
	local align = CFrame.new()
	if size.Z > size.X and size.Z >= size.Y then align = CFrame.Angles(0, math.rad(90), 0) end
	baseRel = align * CFrame.new(-ctr) * c:GetPivot()
	radius = math.max(0.15, size.Magnitude / 2)
	c.Parent = vf
	model = c
	return true, skin
end

local function applyInfoPanel(itemId, reg, skin, opts)
	iName.Text = reg.name or itemId
	header.Text = (opts and opts.header) or ""
	header.Visible = (opts and opts.header) ~= nil

	if skin then
		local rarLabel = skin.rarity and string.upper(skin.rarity) or "SKIN"
		iSkin.Text = string.format("%s  ·  %s", string.upper(skin.name or skin.id), rarLabel)
		iSkin.TextColor3 = (skin.rarity and RARITY_COLORS[skin.rarity]) or skin.swatch or C.AMBER
		iSkin.Visible = true
		iDesc.Position = UDim2.fromOffset(24, 76)
		iDesc.Size = UDim2.new(1, -48, 1, -86)
		iDesc.Text = (skin.desc and skin.desc ~= "") and skin.desc or (reg.description or "")
	else
		iSkin.Visible = false
		iDesc.Position = UDim2.fromOffset(24, 56)
		iDesc.Size = UDim2.new(1, -48, 1, -66)
		iDesc.Text = reg.description or ""
	end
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
	currentItemId = nil
	currentOpts = nil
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
	currentItemId = itemId
	currentOpts = opts
	local has3d, skin = load(itemId, opts)
	applyInfoPanel(itemId, reg, skin, opts)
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

-- Live-update the 3D inspect preview if the player swaps their equipped skin for this weapon
if LocalPlayer then
	LocalPlayer.AttributeChanged:Connect(function(attr)
		if not isOpen or not currentItemId then return end
		if attr:sub(1, 11) ~= "WeaponSkin_" then return end
		local reg = ItemRegistry.get(currentItemId)
		if not (reg and reg.isWeapon) then return end
		if attr:sub(12) ~= (reg.weaponId or currentItemId) then return end
		local has3d, skin = load(currentItemId, currentOpts)
		applyInfoPanel(currentItemId, reg, skin, currentOpts)
		vf.Visible = has3d
		iconFallback.Visible = not has3d
		place()
	end)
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