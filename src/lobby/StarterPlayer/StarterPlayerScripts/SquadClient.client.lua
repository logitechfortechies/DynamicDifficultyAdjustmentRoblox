--!nocheck
local Keybinds = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Keybinds")) -- Settings > CONTROLS
-- SquadClient (client, both places) - Nov 27 2026
-- The shout / emote wheel: hold [V] (or [O]), move the mouse onto a choice, let go. (Ctrl frees the cursor.)
--   Outer ring: the eight shouts and gestures (RoleData.SHOUTS) - salute, wave, point, cheer,
--   FOLLOW ME, HELP!, THANKS, HOLD UP. Inner ring: your squad role's actions (RoleData.ACTIONS),
--   with their cooldowns. The server (RosterService) checks everything and tells everyone near.
-- What the squad sees: speech bubbles, FOLLOW ME / HELP / HOLD markers that follow the caller,
-- POINT pings where they aimed, and the RALLIED pill while a Signaller's Rally is on you.

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local MenuKit = require(Modules:WaitForChild("MenuKit"))
local KeyCapUI = require(Modules:WaitForChild("KeyCapUI"))
local R = require(Modules:WaitForChild("RoleData"))
local okIds, AnimIds = pcall(require, Modules:WaitForChild("AnimIds", 10))
if not okIds then AnimIds = {} end
local Remotes = HG:WaitForChild("Remotes")
local shoutRemote = Remotes:WaitForChild("Shout", 30)
local shoutFx = Remotes:WaitForChild("ShoutFx", 30)
if not shoutRemote or not shoutFx then return end

local C = MenuKit.C
local frame, text, new, tween = MenuKit.frame, MenuKit.text, MenuKit.new, MenuKit.tween
local function now() return workspace:GetServerTimeNow() end

---------------------------------------------------------------------------- the wheel
local gui, root, scale = MenuKit.screen("ShoutWheel", 45)
local CX, CY = 960, 560
local OUTER_R, INNER_R = 300, 178
local veil = frame(gui, { Name = "Veil", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.INK, BackgroundTransparency = 0.55, ZIndex = 1 })

local hub = frame(root, { Name = "Hub", Size = UDim2.fromOffset(196, 196), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(CX, CY),
	BackgroundColor3 = C.INK, BackgroundTransparency = 0.25, ZIndex = 2 })
MenuKit.corner(hub)
MenuKit.stroke(hub, C.LINE, 0.6)
local hubTitle = text(hub, "SHOUTS", { font = MenuKit.oswald(), size = 30, sz = UDim2.new(1, -30, 0, 40), pos = UDim2.new(0.5, 0, 0.5, -26),
	anchor = Vector2.new(0.5, 0.5), x = Enum.TextXAlignment.Center, z = 3 })
local hubDesc = text(hub, "", { size = 14, color = C.DIM, wrap = true, sz = UDim2.new(1, -44, 0, 52), pos = UDim2.new(0.5, 0, 0.5, 22),
	anchor = Vector2.new(0.5, 0.5), x = Enum.TextXAlignment.Center, y = Enum.TextYAlignment.Top, z = 3 })
local footer = text(root, "MOVE ONTO A CHOICE  ·  RELEASE TO USE  ·  RELEASE IN THE CENTRE TO CANCEL", { font = MenuKit.gotham(Enum.FontWeight.Bold),
	size = 14, color = C.DIM, sz = UDim2.fromOffset(900, 20), pos = UDim2.fromOffset(CX, CY + OUTER_R + 90), anchor = Vector2.new(0.5, 0.5),
	x = Enum.TextXAlignment.Center, z = 3 })

local function slot(parent, label, w, h)
	local f = frame(parent, { Size = UDim2.fromOffset(w, h), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = C.PANEL,
		BackgroundTransparency = 0.2, ZIndex = 3 })
	local st = MenuKit.stroke(f, C.LINE, 0.6)
	local fill = frame(f, { Name = "Cooldown", Size = UDim2.fromScale(1, 0), AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1),
		BackgroundColor3 = C.FAINT, BackgroundTransparency = 0.25, ZIndex = 3, Visible = false })
	local t = text(f, label, { font = MenuKit.oswald(), size = 22, sz = UDim2.new(1, -16, 1, 0), pos = UDim2.fromOffset(8, 0),
		x = Enum.TextXAlignment.Center, z = 4 })
	return { frame = f, stroke = st, label = t, fill = fill }
end

local outer = {}
for i, s in ipairs(R.SHOUTS) do
	local a = (i - 1) / #R.SHOUTS * math.pi * 2
	local sl = slot(root, s.label, 178, 58)
	sl.frame.Position = UDim2.fromOffset(CX + math.sin(a) * OUTER_R, CY - math.cos(a) * OUTER_R)
	sl.angle = a
	sl.def = s
	if s.color then frame(sl.frame, { Size = UDim2.new(0, 4, 1, -16), Position = UDim2.fromOffset(6, 8), BackgroundColor3 = s.color, ZIndex = 4 }) end
	outer[i] = sl
end

local inner = {}
local innerRole
local function buildInner()
	for _, sl in ipairs(inner) do sl.frame:Destroy() end
	inner = {}
	innerRole = player:GetAttribute("Role")
	local role = R.ROLES[innerRole or ""]
	if not role then return end
	local n = #role.actions
	for i, id in ipairs(role.actions) do
		local def = R.ACTIONS[id]
		-- spread the actions across the lower half of the inner ring
		local a = math.pi + (i - (n + 1) / 2) * 0.95
		local sl = slot(root, def.label, 150, 50)
		sl.frame.Position = UDim2.fromOffset(CX + math.sin(a) * INNER_R * 1.2, CY - math.cos(a) * INNER_R)
		sl.angle = a
		sl.id = id
		sl.def = def
		sl.label.TextColor3 = role.color
		sl.label.TextSize = 20
		inner[i] = sl
	end
end

local open_, hovered = false, nil
local function setHover(sl)
	if hovered == sl then return end
	if hovered then
		hovered.stroke.Color = C.LINE
		hovered.stroke.Transparency = 0.6
		hovered.frame.BackgroundTransparency = 0.2
	end
	hovered = sl
	if sl then
		sl.stroke.Color = C.AMBER
		sl.stroke.Transparency = 0
		sl.frame.BackgroundTransparency = 0.05
		MenuKit.sound(MenuKit.SND.hover, 0.12)
		if sl.id then
			local ready = (player:GetAttribute("RoleCD_" .. sl.id) or 0) - now()
			hubTitle.Text = sl.def.label
			local wardOnly = sl.def.ward and player:GetAttribute("InGame") ~= true
			hubDesc.Text = wardOnly and "Only in the ward." or (ready > 0 and ("Ready in %ds"):format(math.ceil(ready)) or sl.def.text)
			hubDesc.TextColor3 = (wardOnly or ready > 0) and C.RED or C.SOFT
		else
			hubTitle.Text = sl.def.label
			hubDesc.Text = sl.def.say and ("\"" .. sl.def.say .. "\"") or "Gesture"
			hubDesc.TextColor3 = C.SOFT
		end
	else
		hubTitle.Text = "SHOUTS"
		local role = R.ROLES[player:GetAttribute("Role") or ""]
		hubDesc.Text = role and role.name or ""
		hubDesc.TextColor3 = role and role.color or C.DIM
	end
end

local function angleDiff(a, b)
	local d = (a - b) % (math.pi * 2)
	if d > math.pi then d -= math.pi * 2 end
	return math.abs(d)
end

local function pick()
	local m = UIS:GetMouseLocation()
	local v = workspace.CurrentCamera.ViewportSize
	local s = scale.Scale > 0 and scale.Scale or 1
	local dx, dy = (m.X - v.X / 2) / s, (m.Y - v.Y / 2) / s - (CY - 540)
	local dist = math.sqrt(dx * dx + dy * dy)
	if dist < 60 then return nil end
	local a = math.atan2(dx, -dy)
	local list = (dist < (INNER_R + OUTER_R) / 2 and #inner > 0) and inner or outer
	local best, bd
	for _, sl in ipairs(list) do
		local d = angleDiff(a, sl.angle)
		if not bd or d < bd then best, bd = sl, d end
	end
	return best
end

local function canOpen()
	if _G.MENU_OPEN or MenuKit.hasFocus() then return false end
	if player:GetAttribute("Boarded") == true then return false end
	local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return h ~= nil and h.Health > 0
end

local function openWheel()
	if open_ or not canOpen() then return end
	open_ = true
	if innerRole ~= player:GetAttribute("Role") or #inner == 0 then buildInner() end
	setHover(nil)
	MenuKit.pushFocus("ShoutWheel")
	gui.Enabled = true
	veil.BackgroundTransparency = 1
	tween(veil, 0.15, { BackgroundTransparency = 0.55 })
	for _, sl in ipairs(outer) do
		local target = sl.frame.Position
		sl.frame.Position = UDim2.fromOffset(CX + (target.X.Offset - CX) * 0.8, CY + (target.Y.Offset - CY) * 0.8)
		tween(sl.frame, 0.16, { Position = target }, Enum.EasingStyle.Quint)
	end
	MenuKit.sound(MenuKit.SND.click, 0.2, 1.2)
end

local function aimPoint()
	local cam = workspace.CurrentCamera
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = { player.Character }
	local ray = cam:ViewportPointToRay(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2)
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 400, rp)
	return hit and hit.Position or (ray.Origin + ray.Direction * 120)
end

local function closeWheel(use)
	if not open_ then return end
	open_ = false
	local sl = use and pick() or nil
	gui.Enabled = false
	MenuKit.popFocus("ShoutWheel")
	setHover(nil)
	if not sl then return end
	if sl.id then
		shoutRemote:FireServer("action", sl.id, aimPoint())
	else
		shoutRemote:FireServer("shout", sl.def.id, aimPoint())
	end
end

local function isWheelKey(input)
	return Keybinds.is(input, "Shouts")
end
UIS.InputBegan:Connect(function(input, gp)
	if isWheelKey(input) and not (gp and input.KeyCode ~= Enum.KeyCode.DPadDown) then openWheel() end
end)
UIS.InputEnded:Connect(function(input)
	if isWheelKey(input) then closeWheel(true) end
end)

RunService.RenderStepped:Connect(function()
	if not open_ then return end
	local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not h or h.Health <= 0 or player:GetAttribute("Boarded") == true or _G.MENU_OPEN then closeWheel(false) return end
	setHover(pick())
	for _, sl in ipairs(inner) do
		local ready = (player:GetAttribute("RoleCD_" .. sl.id) or 0) - now()
		local wardOnly = sl.def.ward and player:GetAttribute("InGame") ~= true
		sl.fill.Visible = ready > 0
		if ready > 0 then sl.fill.Size = UDim2.fromScale(1, math.clamp(ready / sl.def.cd, 0, 1)) end
		sl.label.TextTransparency = (wardOnly or ready > 0) and 0.5 or 0
	end
end)

---------------------------------------------------------------------------- what everyone sees
local pg = player:WaitForChild("PlayerGui")
local fxGui = new("ScreenGui", { Name = "SquadFx", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 12, Parent = pg })

local function headOf(p)
	return p and p.Character and p.Character:FindFirstChild("Head")
end

-- a speech bubble over someone's head (above their rank tag)
local bubbles = {}
local function bubble(p, msg, color)
	local head = headOf(p)
	if not head or not msg then return end
	local old = bubbles[p]
	if old and old.Parent then old:Destroy() end
	local b = new("BillboardGui", { Name = "ShoutBubble", Adornee = head, Size = UDim2.fromOffset(240, 40), StudsOffset = Vector3.new(0, 4.4, 0),
		MaxDistance = 140, LightInfluence = 0, ResetOnSpawn = false, Parent = fxGui })
	local f = frame(b, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	local panel = frame(f, { AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 32), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = C.INK, BackgroundTransparency = 0.15 })
	MenuKit.stroke(panel, color or C.LINE, color and 0.1 or 0.5)
	new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), Parent = panel })
	local t = text(panel, msg, { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 16, color = C.BONE, sz = UDim2.fromOffset(0, 32),
		x = Enum.TextXAlignment.Center })
	t.AutomaticSize = Enum.AutomaticSize.X
	bubbles[p] = b
	task.delay(2.6, function()
		if b.Parent then
			tween(panel, 0.3, { BackgroundTransparency = 1 })
			tween(t, 0.3, { TextTransparency = 1 })
			task.wait(0.32)
			b:Destroy()
		end
	end)
end

-- a squad marker: follows the caller (FOLLOW ME / HELP / HOLD) or sits where they pointed
local function marker(target, label, from, color)
	local adornee = target
	local anchor
	if typeof(target) == "Vector3" then
		anchor = new("Attachment", { Name = "PingAnchor", Position = target, Parent = workspace.Terrain })
		adornee = anchor
	end
	if not adornee then return end
	local b = new("BillboardGui", { Name = "SquadMarker", Adornee = adornee, Size = UDim2.fromOffset(170, 64), StudsOffset = Vector3.new(0, typeof(target) == "Vector3" and 1.5 or 3.2, 0),
		AlwaysOnTop = true, LightInfluence = 0, ResetOnSpawn = false, Parent = fxGui })
	local dia = frame(b, { Size = UDim2.fromOffset(16, 16), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 12), Rotation = 45,
		BackgroundColor3 = color or C.BONE })
	MenuKit.stroke(dia, C.INK, 0.2, 2)
	local l1 = text(b, label, { font = MenuKit.oswald(), size = 17, color = color or C.BONE, sz = UDim2.new(1, 0, 0, 20), pos = UDim2.fromOffset(0, 24),
		x = Enum.TextXAlignment.Center })
	l1.TextStrokeTransparency = 0.4
	local l2 = text(b, "", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 12, color = C.SOFT, sz = UDim2.new(1, 0, 0, 16), pos = UDim2.fromOffset(0, 44),
		x = Enum.TextXAlignment.Center })
	l2.TextStrokeTransparency = 0.5
	local t0 = os.clock()
	task.spawn(function()
		while b.Parent and os.clock() - t0 < R.MARK_TIME do
			local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local at = anchor and anchor.WorldPosition or (adornee.Parent and adornee.Position)
			if r and at then l2.Text = ((from and from.DisplayName .. "  ·  ") or "") .. math.floor((at - r.Position).Magnitude) .. "m" end
			dia.BackgroundTransparency = (math.floor((os.clock() - t0) * 3) % 2 == 0) and 0 or 0.35
			task.wait(0.2)
		end
		b:Destroy()
		if anchor then anchor:Destroy() end
	end)
end

-- a short line under the crosshair for your own actions (and refusals)
local toastLabel = text(fxGui, "", { font = MenuKit.oswald(Enum.FontWeight.Medium), size = 22, color = C.AMBER, sz = UDim2.fromOffset(700, 30),
	pos = UDim2.new(0.5, 0, 0.66, 0), anchor = Vector2.new(0.5, 0.5), x = Enum.TextXAlignment.Center })
toastLabel.TextStrokeTransparency = 0.5
toastLabel.TextTransparency = 1
local toastId = 0
local function toast(msg, color)
	toastId += 1
	local id = toastId
	toastLabel.Text = string.upper(msg or "")
	toastLabel.TextColor3 = color or C.AMBER
	toastLabel.TextTransparency = 0
	task.delay(2.4, function() if toastId == id then tween(toastLabel, 0.4, { TextTransparency = 1 }) end end)
end

-- gestures on your own character (they replicate through the Animator)
local tracks = {}
local function playAnim(key)
	if not key then return end
	local id = string.find(key, "rbxassetid") and key or (AnimIds[key] and AnimIds[key].id)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if not id or not animator then return end
	local tr = tracks[id]
	if not tr or tr.Parent == nil then
		local a = Instance.new("Animation")
		a.AnimationId = id
		local ok, t = pcall(function() return animator:LoadAnimation(a) end)
		if not ok then return end
		tr = t
		tr.Priority = Enum.AnimationPriority.Action
		tracks[id] = tr
	end
	tr:Play(0.15)
	task.delay(2.2, function() if tr.IsPlaying then tr:Stop(0.3) end end)
end
player.CharacterAdded:Connect(function() tracks = {} end)

shoutFx.OnClientEvent:Connect(function(m)
	if type(m) ~= "table" then return end
	if m.kind == "denied" then
		toast(m.text, C.RED)
		MenuKit.sound(MenuKit.SND.click, 0.3, 0.6)
		return
	end
	local from = Players:GetPlayerByUserId(m.uid or 0)
	if not from then return end
	if m.kind == "shout" then
		local s = R.SHOUT_BY_ID[m.id]
		if not s then return end
		bubble(from, s.say or s.label, s.color)
		if from == player then playAnim(s.anim) end
		if s.mark == "aim" and typeof(m.pos) == "Vector3" then
			marker(m.pos, s.label, from, s.color)
		elseif s.mark == "self" and from ~= player then
			local r = from.Character and from.Character:FindFirstChild("HumanoidRootPart")
			if r then marker(r, s.label, from, s.color) end
		end
	elseif m.kind == "action" then
		local def = R.ACTIONS[m.id]
		local role = R.ROLES[from:GetAttribute("Role") or ""]
		if def then bubble(from, def.label .. "!", role and role.color) end
		if from == player then
			toast(m.text, role and role.color)
			if m.id == "Rally" then playAnim("rbxassetid://129423030") elseif m.id == "Gunship" or m.id == "Humvee" then playAnim("Player/Salute") end
		end
	end
end)

---------------------------------------------------------------------------- RALLIED
local pill = frame(fxGui, { Name = "Rallied", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 30), AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 92), BackgroundColor3 = C.INK, BackgroundTransparency = 0.2, Visible = false })
MenuKit.stroke(pill, C.AMBER, 0.1)
new("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14), Parent = pill })
local pillText = text(pill, "", { font = MenuKit.oswald(Enum.FontWeight.Medium), size = 18, color = C.AMBER, sz = UDim2.fromOffset(0, 30),
	x = Enum.TextXAlignment.Center })
pillText.AutomaticSize = Enum.AutomaticSize.X
local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 0.25 then return end
	acc = 0
	local left = (player:GetAttribute("RallyUntil") or 0) - now()
	pill.Visible = left > 0
	if left > 0 then pillText.Text = ("RALLIED  ·  +%d%% DAMAGE  ·  %ds"):format(math.floor((R.RALLY.mult - 1) * 100 + 0.5), math.ceil(left)) end
end)
player:GetAttributeChangedSignal("RallyUntil"):Connect(function()
	if (player:GetAttribute("RallyUntil") or 0) > now() then
		MenuKit.sound(MenuKit.SND.craft, 0.35, 1.1)
		pill.Size = UDim2.fromOffset(0, 40)
		tween(pill, 0.3, { Size = UDim2.fromOffset(0, 30) })
	end
end)
