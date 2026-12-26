-- LoadingScreen (ReplicatedFirst, Nov 21 2026): the join screen. Replaces Roblox's default one with
-- the game's own: tracked title, amber rule, rain, a rotating survival tip and a progress bar,
-- in the MenuKit palette (written out here: ReplicatedStorage isn't loaded yet). A teleport
-- arrival keeps the screen TravelClient carried over (ArrivalScreen fades that one).

local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ContentProvider = game:GetService("ContentProvider")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local player = Players.LocalPlayer
local okTp, arriving = pcall(function() return TeleportService:GetArrivingTeleportGui() end)
if okTp and arriving then return end
pcall(function() ReplicatedFirst:RemoveDefaultLoadingScreen() end)

local BONE = Color3.fromRGB(232, 224, 210)
local DIM = Color3.fromRGB(116, 118, 122)
local FAINT = Color3.fromRGB(40, 42, 46)
local INK = Color3.fromRGB(7, 8, 10)
local AMBER = Color3.fromRGB(192, 44, 40) -- the title screen's red (MenuKit.C.ACCENT)
local function oswald(w) return Font.new("rbxasset://fonts/families/Oswald.json", w or Enum.FontWeight.Medium) end
local function gotham(w) return Font.new("rbxasset://fonts/families/GothamSSm.json", w or Enum.FontWeight.Regular) end
local function track(s)
	local out = {}
	for _, cp in utf8.codes(s) do table.insert(out, utf8.char(cp)) end
	return table.concat(out, "\u{2009}")
end
local function new(class, props)
	local o = Instance.new(class)
	local parent = props.Parent
	props.Parent = nil
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function label(parent, text, p)
	return new("TextLabel", { Parent = parent, BackgroundTransparency = 1, Text = text, FontFace = p.font, TextSize = p.size, TextColor3 = p.color or BONE,
		Size = p.sz, Position = p.pos, AnchorPoint = p.anchor or Vector2.zero, TextXAlignment = p.x or Enum.TextXAlignment.Center, ZIndex = p.z or 3,
		TextTransparency = p.transp or 0 })
end

local gui = new("ScreenGui", { Name = "LoadingScreen", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 200,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = player:WaitForChild("PlayerGui") })
local bg = new("Frame", { Parent = gui, Size = UDim2.fromScale(1, 1), BackgroundColor3 = INK, BorderSizePixel = 0, ZIndex = 1 })
new("UIGradient", { Parent = bg, Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(22, 24, 28), Color3.fromRGB(6, 7, 9)) })
local root = new("Frame", { Parent = gui, Size = UDim2.fromOffset(1920, 1080), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	BackgroundTransparency = 1, ZIndex = 2 })
local scale = new("UIScale", { Parent = root })
local function rescale()
	local v = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1920, 1080)
	scale.Scale = math.min(v.X / 1920, v.Y / 1080)
end
rescale()
local vpConn = workspace.CurrentCamera and workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale) or nil

-- rain: thin slanted streaks drifting down
local rain = {}
for i = 1, 46 do
	local s = new("Frame", { Parent = bg, BorderSizePixel = 0, BackgroundColor3 = Color3.fromRGB(150, 160, 175), BackgroundTransparency = 0.88 + math.random() * 0.08,
		Size = UDim2.fromOffset(1, math.random(60, 160)), Rotation = 14, ZIndex = 1,
		Position = UDim2.fromScale(math.random(), math.random()) })
	rain[i] = { f = s, speed = 0.25 + math.random() * 0.35 }
end

local title = label(root, track("THE LAST NOOBIAN"), { font = oswald(Enum.FontWeight.Bold), size = 104, sz = UDim2.fromOffset(1800, 120),
	pos = UDim2.fromOffset(960, 430), anchor = Vector2.new(0.5, 0.5), transp = 1 })
local rule = new("Frame", { Parent = root, BackgroundColor3 = AMBER, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(960, 530),
	Size = UDim2.fromOffset(0, 3), ZIndex = 3 })
local sub = label(root, track("ZOMBIE SURVIVAL HORROR"), { font = oswald(Enum.FontWeight.Medium), size = 24, color = DIM, sz = UDim2.fromOffset(900, 30),
	pos = UDim2.fromOffset(960, 566), anchor = Vector2.new(0.5, 0), transp = 1 })
local place = label(root, "下川区  ·  SHIMOKAWA WARD", { font = gotham(Enum.FontWeight.Bold), size = 14, color = Color3.fromRGB(150, 60, 52), sz = UDim2.fromOffset(900, 20),
	pos = UDim2.fromOffset(960, 610), anchor = Vector2.new(0.5, 0), transp = 1 })

local TIPS = {
	"They hear you before they see you. Every shot rings a bell.",
	"Kick a staggered one down, then finish it on the ground.",
	"Bring the Kegare you drain back up the hill. The Keeper makes it clean.",
	"Whatever you carry into the ward is at risk until you extract.",
	"Drained bodies don't get back up.",
	"Build the Sanctuary's stations with what you bring back.",
	"The convoy leaves when your squad is ready. The helicopter doesn't wait.",
	"Nothing crosses the torii.",
}
local tipTag = label(root, "TIP", { font = oswald(Enum.FontWeight.Medium), size = 18, color = AMBER, sz = UDim2.fromOffset(60, 24), pos = UDim2.fromOffset(80, 948),
	x = Enum.TextXAlignment.Left })
local tip = label(root, TIPS[math.random(1, #TIPS)], { font = gotham(), size = 19, color = Color3.fromRGB(180, 176, 168), sz = UDim2.fromOffset(1400, 24),
	pos = UDim2.fromOffset(140, 948), x = Enum.TextXAlignment.Left })
local status = label(root, track("CONNECTING"), { font = oswald(), size = 14, color = DIM, sz = UDim2.fromOffset(400, 18), pos = UDim2.fromOffset(80, 1004),
	x = Enum.TextXAlignment.Left })
local pct = label(root, "0%", { font = gotham(), size = 14, color = DIM, sz = UDim2.fromOffset(200, 18), pos = UDim2.fromOffset(1840, 1004),
	anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right })
local track_ = new("Frame", { Parent = root, BackgroundColor3 = FAINT, BorderSizePixel = 0, Position = UDim2.fromOffset(80, 1030), Size = UDim2.fromOffset(1760, 2), ZIndex = 3 })
local fill = new("Frame", { Parent = track_, BackgroundColor3 = AMBER, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1), ZIndex = 4 })

local function tw(o, t, props) TweenService:Create(o, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play() end
tw(title, 1.6, { TextTransparency = 0 })
task.delay(0.6, function() tw(rule, 1.2, { Size = UDim2.fromOffset(220, 3) }) end)
task.delay(1.0, function() tw(sub, 1.2, { TextTransparency = 0.1 }) tw(place, 1.4, { TextTransparency = 0.2 }) end)

local rainConn = RunService.RenderStepped:Connect(function(dt)
	for _, r in ipairs(rain) do
		local p = r.f.Position
		local y = p.Y.Scale + r.speed * dt
		local x = p.X.Scale - r.speed * dt * 0.25
		if y > 1.1 then y = -0.15 x = math.random() * 1.2 end
		r.f.Position = UDim2.fromScale(x, y)
	end
end)

local tipIdx = 1
task.spawn(function()
	while gui.Parent do
		task.wait(5)
		if not gui.Parent then break end
		tipIdx = tipIdx % #TIPS + 1
		tw(tip, 0.3, { TextTransparency = 1 })
		task.wait(0.32)
		tip.Text = TIPS[tipIdx]
		tw(tip, 0.4, { TextTransparency = 0 })
	end
end)

-- progress: the join itself, then the asset queue, then the title screen being ready
local shown = 0
local function setProgress(p, text)
	shown = math.max(shown, math.clamp(p, 0, 1))
	tw(fill, 0.4, { Size = UDim2.fromScale(shown, 1) })
	pct.Text = math.floor(shown * 100 + 0.5) .. "%"
	if text then status.Text = track(text) end
end
setProgress(0.04, "CONNECTING")
if not game:IsLoaded() then game.Loaded:Wait() end
setProgress(0.35, "LOADING THE WARD")
local startQueue = math.max(1, ContentProvider.RequestQueueSize)
local t0 = os.clock()
-- (Dec 24 2026) the queue never runs dry with this many models: wait for the first wave (or 5 s), the rest streams in behind the menu
local peak = startQueue
while os.clock() - t0 < 5 do
	local q = ContentProvider.RequestQueueSize
	peak = math.max(peak, q)
	setProgress(0.35 + 0.5 * (1 - math.clamp(q / startQueue, 0, 1)), "LOADING THE WARD")
	if q <= math.max(2, peak * 0.25) and os.clock() - t0 > 1.2 then break end
	task.wait(0.15)
end
setProgress(0.92, "WAKING THE SANCTUARY")
local pg = player:WaitForChild("PlayerGui")
pg:WaitForChild("MainMenuGui", 8)
task.wait(0.6)
setProgress(1, "READY")
task.wait(0.5)
for _, o in ipairs({ title, sub, place, tipTag, tip, status, pct }) do tw(o, 0.6, { TextTransparency = 1 }) end
tw(rule, 0.6, { BackgroundTransparency = 1 })
tw(fill, 0.6, { BackgroundTransparency = 1 })
tw(track_, 0.6, { BackgroundTransparency = 1 })
task.wait(0.35)
tw(bg, 0.9, { BackgroundTransparency = 1 })
for _, r in ipairs(rain) do tw(r.f, 0.9, { BackgroundTransparency = 1 }) end
task.wait(1)
rainConn:Disconnect()
if vpConn then vpConn:Disconnect() end
gui:Destroy()
