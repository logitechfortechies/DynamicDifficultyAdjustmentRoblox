--!nocheck
-- SwarmHud (LocalScript, Ward, Jan 2 2027): what you see of THE LAST BOAT. One panel at the top: where you are going, the bar that fills while you hold the
-- place, both armies' flags, the lives left. SwarmMode (server) writes it all into Workspace attributes War_Swarm*.
local RS, Players, TS = game:GetService("ReplicatedStorage"), game:GetService("Players"), game:GetService("TweenService")
local player = Players.LocalPlayer
local HG = RS:WaitForChild("HorrorGame")
local Modules, Remotes = HG:WaitForChild("Modules"), HG:WaitForChild("Remotes")
if not require(Modules:WaitForChild("PlaceConfig")).isMatch() then return end
local War = require(Modules:WaitForChild("WarConfig"))
while not War.on() or workspace:GetAttribute("War_Kind") ~= "swarm" do task.wait(1) end
local MK = require(Modules:WaitForChild("MenuKit"))
local Prompt = require(Modules:WaitForChild("Prompt"))
local Emblems = require(Modules:WaitForChild("Emblems"))
local C, OSW, W = MK.C, MK.oswald, Enum.FontWeight
local text, frame, new = MK.text, MK.frame, MK.new
local CX, LX, RX = Enum.TextXAlignment.Center, Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
local RED = Prompt.TONE.bad
local cam = workspace.CurrentCamera
local gui = new("ScreenGui", { Name = "SwarmHud", ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 14, Parent = player:WaitForChild("PlayerGui") })
local root = frame(gui, { Size = UDim2.fromOffset(1920, 1080), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), BackgroundTransparency = 1 })
local sc = new("UIScale", { Parent = root })
local function fit() sc.Scale = math.min(cam.ViewportSize.X / 1920, cam.ViewportSize.Y / 1080) end
fit() cam:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

local box = frame(root, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 22), Size = UDim2.fromOffset(980, 92), BackgroundColor3 = C.INK, BackgroundTransparency = 0.25 })
local edge = frame(box, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = C.LINE, BackgroundTransparency = 0.4 })
local fill = frame(edge, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.AMBER })
for i, n in ipairs({ "Union", "Dragon", "Sakura", "Federation" }) do -- both sides, one line
	new("ImageLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16 + (i - 1) * 50 + (i > 2 and 14 or 0), 0.5, -2), Size = UDim2.fromOffset(46, 46), ScaleType = Enum.ScaleType.Fit, Image = Emblems.ID[n] or "", Parent = box })
end
frame(box, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 16 + 103, 0.5, -2), Size = UDim2.fromOffset(2, 34), BackgroundColor3 = C.BONE, BackgroundTransparency = 0.5 })
local small = text(box, "", { font = OSW(W.Medium), size = 18, color = C.SOFT, x = CX, sz = UDim2.fromOffset(480, 22), pos = UDim2.new(0.5, 0, 0, 8), anchor = Vector2.new(0.5, 0) })
local big = text(box, "", { font = OSW(W.Bold), size = 32, x = CX, sz = UDim2.fromOffset(480, 40), pos = UDim2.new(0.5, 0, 0, 28), anchor = Vector2.new(0.5, 0) })
big.TextScaled = true new("UITextSizeConstraint", { MaxTextSize = 32, Parent = big })
local dots = {}
for i = 1, #War.SWARM.stages do dots[i] = frame(box, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, (i - (#War.SWARM.stages + 1) / 2) * 26, 0, 74), Size = UDim2.fromOffset(20, 4), BackgroundColor3 = C.LINE }) end
local function count(x, label)
	text(box, label, { font = OSW(W.Medium), size = 17, color = C.DIM, x = RX, sz = UDim2.fromOffset(100, 20), pos = UDim2.new(1, x, 0, 12), anchor = Vector2.new(1, 0) })
	return text(box, "0", { font = OSW(W.Bold), size = 34, x = RX, sz = UDim2.fromOffset(110, 40), pos = UDim2.new(1, x, 0, 32), anchor = Vector2.new(1, 0) })
end
local lives, dead = count(-18, "LIVES"), count(-118, "KILLED")
local line = text(root, "", { font = MK.typewriter(), size = 20, color = C.SOFT, x = CX, sz = UDim2.fromOffset(1100, 26), pos = UDim2.new(0.5, 0, 0, 122), anchor = Vector2.new(0.5, 0) })
new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.45, Parent = line })

-- where to
local map = workspace:WaitForChild("WarMap")
local bb = new("BillboardGui", { Name = "SwarmMark", AlwaysOnTop = true, Size = UDim2.fromOffset(200, 62), StudsOffsetWorldSpace = Vector3.new(0, 13, 0), LightInfluence = 0, MaxDistance = 1200, Parent = player.PlayerGui })
local bf = frame(bb, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(30, 30), BackgroundColor3 = C.INK, BackgroundTransparency = 0.25, Rotation = 45, ClipsDescendants = false })
local bfill = frame(bf, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = C.AMBER })
MK.stroke(bf, C.AMBER, 0, 2)
local bt = text(bb, "", { font = OSW(W.Medium), size = 15, x = CX, sz = UDim2.new(1, 0, 0, 20), pos = UDim2.fromOffset(0, 40) })
new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.4, Parent = bt })
local function att(n, d) local v = workspace:GetAttribute(n) if v == nil then return d end return v end
local shown = 0
while true do
	local on = att("War_Kind") == "swarm"
	local g = player.PlayerGui
	local picking = (g:FindFirstChild("WarClasses") and g.WarClasses.Enabled) or (g:FindFirstChild("WarSides") and g.WarSides.Enabled)
	gui.Enabled = on and _G.MENU_OPEN ~= true and _G.INVENTORY_OPEN ~= true and not picking
	local p = map:FindFirstChild("SwarmPoint")
	bb.Enabled, bb.Adornee = gui.Enabled and p ~= nil, p
	if on then
		local i, phase = att("War_SwarmStage", 1), att("War_SwarmPhase", "go")
		local s = War.SWARM.stages[i] or War.SWARM.stages[1]
		local bar = math.clamp(att("War_SwarmBar", 0), 0, 1)
		shown += (bar - shown) * (math.abs(bar - shown) > 0.3 and 1 or 0.25)
		local state = att("War_SwarmState", "run")
		if phase == "go" then
			small.Text, big.Text, line.Text = "GO TO", s.name, ""
			fill.Size = UDim2.fromScale(0, 1)
		elseif phase == "hold" then
			small.Text = state == "stop" and "NOBODY IS THERE" or state == "slow" and "THE DEAD ARE IN" or "HOLD"
			big.Text, line.Text = s.name, s.job
			fill.Size, fill.BackgroundColor3 = UDim2.fromScale(shown, 1), state == "run" and C.AMBER or RED
		elseif phase == "board" then
			small.Text, big.Text, line.Text = ("IT LEAVES IN %d"):format(math.max(0, math.ceil(att("War_EndsAt", 0) - workspace:GetServerTimeNow()))), "GET ON THE BOAT", "Nobody waits for you."
			fill.Size, fill.BackgroundColor3 = UDim2.fromScale(shown, 1), RED
		else small.Text, big.Text, line.Text = "", "THE LAST BOAT", "" fill.Size = UDim2.fromScale(0, 1) end
		small.TextColor3 = (phase == "board" or phase == "hold" and state ~= "run") and RED or C.SOFT
		lives.Text, dead.Text = tostring(math.max(0, att("War_SwarmLives", 0))), tostring(att("War_SwarmKills", 0))
		lives.TextColor3 = att("War_SwarmLives", 0) <= 3 and RED or C.BONE
		for k, d in ipairs(dots) do d.BackgroundColor3, d.BackgroundTransparency = k < i and C.AMBER or k == i and C.BONE or C.LINE, k <= i and 0 or 0.5 end
		if p then
			bt.Text = ("%s   %dm"):format(phase == "board" and "THE BOAT" or s.name, math.floor((cam.CFrame.Position - p.Position).Magnitude * 0.28))
			bfill.Size = UDim2.fromScale(phase == "go" and 0.35 or shown, phase == "go" and 0.35 or shown)
		end
	end
	task.wait(0.1)
end
