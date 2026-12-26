--!nocheck
-- BodyHud (StarterPlayerScripts, Dec 25 2026; Dec 26: lower LEFT corner, on top of the other cards there - the right one belongs to
-- the health and the weapon, or to the vehicle): the little figure that shows which part of you is hurt (BodyHealth),
-- and what a broken arm or leg does to you. It is always there: faint while you are whole, bright when something is hurt.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Modules = game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules")
local Body = require(Modules:WaitForChild("BodyHealth"))
local MK = require(Modules:WaitForChild("MenuKit"))
local player = Players.LocalPlayer
local C = MK.C
local SHEET = "rbxassetid://82962109891017"
local CELL = Vector2.new(256, 384)
local RECT = { Head = { 0, 0 }, Torso = { 1, 0 }, ArmL = { 2, 0 }, ArmR = { 0, 1 }, LegL = { 1, 1 }, LegR = { 2, 1 } }

local H = require(Modules:WaitForChild("HudLayout"))
local holder = Instance.new("Frame") -- keeps its place in the column; the figure inside fades
holder.Name, holder.BackgroundTransparency, holder.Size, holder.LayoutOrder, holder.Visible = "Body", 1, UDim2.fromOffset(260, 146), -60, false
local root = Instance.new("CanvasGroup")
root.Name, root.BackgroundTransparency = "Figure", 1
root.Size, root.GroupTransparency, root.Visible = UDim2.fromScale(1, 1), 1, false
root.Parent = holder
local pics = {}
for key, r in pairs(RECT) do
	local p = Instance.new("ImageLabel")
	p.Name, p.BackgroundTransparency = key, 1
	p.Position, p.Size = UDim2.fromOffset(0, 4), UDim2.fromOffset(92, 138)
	p.Image, p.ImageRectOffset, p.ImageRectSize = SHEET, Vector2.new(r[1] * CELL.X, r[2] * CELL.Y), CELL
	p.ImageColor3 = C.BONE
	p.Parent = root
	pics[key] = p
end
local text = Instance.new("TextLabel")
text.Name, text.BackgroundTransparency, text.AnchorPoint = "Text", 1, Vector2.new(0, 1)
text.Position, text.Size = UDim2.new(0, 100, 1, -8), UDim2.fromOffset(150, 60)
text.FontFace, text.TextSize, text.TextColor3 = MK.oswald(Enum.FontWeight.Medium), 15, C.ACCENT
text.TextXAlignment, text.TextYAlignment, text.TextWrapped, text.Text = Enum.TextXAlignment.Left, Enum.TextYAlignment.Bottom, true, ""
text.Parent = root
holder.Parent = H.column("BottomLeft")

local shown, last = 0, {}
-- 0 = gone, 1 = quiet: you are whole, 2 = something is hurt
local function show(level)
	if level == shown then return end
	shown = level
	if level > 0 then root.Visible, holder.Visible = true, true end
	local t = TweenService:Create(root, TweenInfo.new(level == 2 and 0.2 or 0.9), { GroupTransparency = ({ [0] = 1, 0.45, 0 })[level] })
	t:Play()
	if level == 0 then t.Completed:Once(function() if shown == 0 then root.Visible, holder.Visible = false, false end end) end
end
local OK, HURT, BAD = C.BONE, C.AMBER or Color3.fromRGB(196, 150, 78), C.ACCENT
local conns = {}
local function refresh(ch, hum)
	if not ch.Parent or hum.Health <= 0 or ch:GetAttribute("Downed") == true then
		_G.LEG_HURT, _G.ARM_HURT = nil, nil
		show(0)
		return
	end
	local any = false
	for key, p in pairs(pics) do
		local left, max = Body.left(ch, hum, key)
		local f = max > 0 and math.clamp(left / max, 0, 1) or 1
		if ch:GetAttribute("Bad_" .. key) then f = 0 end
		if f < 0.985 then any = true end
		local col = f <= 0 and BAD or f < 0.5 and HURT:Lerp(BAD, 1 - f * 2) or OK:Lerp(HURT, (1 - f) * 2)
		if f >= 0.985 then col = OK end
		if last[key] and f < last[key] - 0.01 then -- it jumps red for a moment
			p.ImageColor3 = BAD
			TweenService:Create(p, TweenInfo.new(0.45), { ImageColor3 = col }):Play()
		else p.ImageColor3 = col end
		p.ImageTransparency = f <= 0 and 0 or 0.12
		last[key] = f
	end
	local legs, arms = Body.legs(ch), Body.arms(ch)
	_G.LEG_HURT = legs < 1 and legs or nil
	_G.ARM_HURT = arms < 1 and arms or nil
	text.Text = legs < 1 and arms < 1 and "ARM + LEG\nBROKEN" or legs < 1 and "LEG BROKEN\nHEAL TO RUN" or arms < 1 and "ARM BROKEN\nHEAL TO AIM" or ""
	show(any and 2 or 1) -- (Alex, Dec 26) it stands there all the time, in the lobby, on the Highway, in the Ward and in the war
end
local function hook(ch)
	for _, c in ipairs(conns) do c:Disconnect() end
	table.clear(conns)
	table.clear(last)
	_G.LEG_HURT, _G.ARM_HURT = nil, nil
	show(0)
	local hum = ch:WaitForChild("Humanoid", 10)
	if not hum then return end
	table.insert(conns, hum.HealthChanged:Connect(function() refresh(ch, hum) end))
	table.insert(conns, ch.AttributeChanged:Connect(function(n) if n:sub(1, 3) == "Hp_" or n:sub(1, 4) == "Bad_" or n == "Downed" then refresh(ch, hum) end end))
	refresh(ch, hum)
end
player.CharacterAdded:Connect(hook)
if player.Character then task.spawn(hook, player.Character) end
task.spawn(function() -- not over a sight (the rest of the HUD is hidden by HudLayout)
	while true do
		task.wait(0.2)
		holder.Visible = shown > 0 and _G.SCOPE_VIEW ~= true
	end
end)
