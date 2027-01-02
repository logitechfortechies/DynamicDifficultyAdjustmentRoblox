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
-- (Dec 25 2026) drawn by WheelKit, the same ring as the weapon wheel. The tools of your class have their own keys now (ClassClient, U and I).
local WheelKit = require(Modules:WaitForChild("WheelKit"))
local PICTURE = { FollowMe = 1, Salute = 2, Point = 3, Cheer = 4, Help = 5, Wave = 6, Thanks = 7, Hold = 8, HoldFire = 10, FallBack = 11, Ride = 12, Attack = 13, Defend = 14, Suppress = 15, Grenade = 16, Smoke = 17, AntiTank = 18, Spread = 19, GetOut = 20, ManGun = 21, Drive = 22, Regroup = 23 }
local NOTE = { FollowMe = "Soldiers close by come with you.", Salute = "For the ones who earned it.", Point = "Shoot that one, or go and look there.", Cheer = "Everybody near hears it.", Help = "A medic comes, the others cover you.", Wave = "Everybody near hears it.", Thanks = "Everybody near hears it.", Hold = "Whoever is with you stays here.", HoldFire = "No shots until something comes for you. Say it again to lift it.", FallBack = "Everybody back, away from them.", Ride = "Into the vehicle next to you.",
	Attack = "They take the place you look at.", Defend = "They hold the place you look at.", Suppress = "They shoot at the place you look at.", Grenade = "One of them throws it where you look.", Smoke = "One of them throws it where you look.",
	AntiTank = "Whoever has a launcher uses it.", Spread = "More room between them. Say it again to close up.", Regroup = "Everybody close to you.", GetOut = "Everybody out of the vehicle.", ManGun = "One of them takes the gun of your vehicle.", Drive = "One of them takes the wheel. Point at a place to go there." }
local wheel = WheelKit.new("ShoutWheel", 45, { kicker = "SIGNAL" })
local pages, page = {}, 1
for k, ids in ipairs(R.SHOUT_PAGES) do
	local list = {}
	pages[k] = list
	for i, id in ipairs(ids) do
		local s = R.SHOUT_BY_ID[id]
		list[i] = { kind = ids.name, name = s.label, sub = s.say and ("\u{201C}" .. s.say .. "\u{201D}") or "", note = NOTE[s.id], shout = s,
			draw = function(holder, big) if PICTURE[s.id] then WheelKit.gesture(holder, PICTURE[s.id], s.id == "Help" and C.RED or C.BONE) end end }
	end
end
wheel.set(pages[1])
local open_ = false
local function canOpen()
	if _G.MENU_OPEN or MenuKit.hasFocus() then return false end
	if player:GetAttribute("Boarded") == true then return false end
	local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return h ~= nil and h.Health > 0
end
local function openWheel()
	if open_ or not canOpen() then return end
	open_ = true
	MenuKit.pushFocus("ShoutWheel")
	wheel.idle = "Tell your squad something."
	if page ~= 1 then page = 1 wheel.set(pages[1]) end
	wheel.show({ { Keybinds.label("Shouts"), "Let go to use it" }, { "Scroll", "Vehicles and signs" }, { "Middle", "Cancel" } })
end
-- the other page: the mouse wheel, or the right button
local function turnPage()
	page = page % #pages + 1
	wheel.set(pages[page])
	wheel.show({ { Keybinds.label("Shouts"), "Let go to use it" }, { "Scroll", page == 1 and "Vehicles and signs" or "Orders" }, { "Middle", "Cancel" } })
end
local turned = 0
UIS.InputChanged:Connect(function(input)
	if open_ and input.UserInputType == Enum.UserInputType.MouseWheel and os.clock() - turned > 0.22 then turned = os.clock() turnPage() end
end)
UIS.InputBegan:Connect(function(input)
	if open_ and (input.UserInputType == Enum.UserInputType.MouseButton2 or input.KeyCode == Enum.KeyCode.ButtonR1) then turnPage() end
end)
local function aimPoint()
	local cam = workspace.CurrentCamera
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	local own = { player.Character }
	local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local vs = workspace:FindFirstChild("Vehicles")
	for _, v in ipairs(h and h.SeatPart and vs and vs:GetChildren() or {}) do if h.SeatPart:IsDescendantOf(v) then own[2] = v end end -- (from inside a vehicle: not its own steel)
	rp.FilterDescendantsInstances = own
	local ray = cam:ViewportPointToRay(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2)
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 560, rp)
	return hit and hit.Position or (ray.Origin + ray.Direction * 120)
end
local function closeWheel(use)
	if not open_ then return end
	open_ = false
	local e = use and wheel.pick() or nil
	wheel.hide()
	MenuKit.popFocus("ShoutWheel")
	if e then shoutRemote:FireServer("shout", e.shout.id, aimPoint()) end
end
local function isWheelKey(input) return Keybinds.is(input, "Shouts") end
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
	wheel.hover(wheel.pick())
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
	Position = UDim2.new(0.5, 0, 0, 176), BackgroundColor3 = C.INK, BackgroundTransparency = 0.2, Visible = false })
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

-- (pill 1) Dec 25 2026

-- (wheel 1) Dec 25 2026

-- (calls 1) Dec 25 2026

-- (orders 2) Jan 1 2027
