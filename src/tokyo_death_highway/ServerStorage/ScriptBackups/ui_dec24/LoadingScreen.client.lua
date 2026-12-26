-- LoadingScreen (ReplicatedFirst, Ward direct-join screen)
-- Matches the Sanctuary start screen: dark gradient, slanted rain, tracked title,
-- amber rule, rotating tips, and a live progress bar that stays up until Shimokawa Ward
-- has finished loading assets, spawning the character, and streaming around spawn.
-- Yields to ArrivalScreen when arriving via teleport from the Sanctuary.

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

local rain = {}
for i = 1, 46 do
	local s = new("Frame", { Parent = bg, BorderSizePixel = 0, BackgroundColor3 = Color3.fromRGB(150, 160, 175), BackgroundTransparency = 0.88 + math.random() * 0.08,
		Size = UDim2.fromOffset(1, math.random(60, 160)), Rotation = 14, ZIndex = 1,
		Position = UDim2.fromScale(math.random(), math.random()) })
	rain[i] = { f = s, speed = 0.25 + math.random() * 0.35 }
end

local title = label(root, track("TOKOYO DEATH HIGHWAY"), { font = oswald(Enum.FontWeight.Bold), size = 104, sz = UDim2.fromOffset(1800, 120),
	pos = UDim2.fromOffset(960, 430), anchor = Vector2.new(0.5, 0.5), transp = 1 })
local rule = new("Frame", { Parent = root, BackgroundColor3 = AMBER, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(960, 530),
	Size = UDim2.fromOffset(0, 3), ZIndex = 3 })
local sub = label(root, track("360 KM TO TOKOYO"), { font = oswald(Enum.FontWeight.Medium), size = 24, color = DIM, sz = UDim2.fromOffset(900, 30),
	pos = UDim2.fromOffset(960, 566), anchor = Vector2.new(0.5, 0), transp = 1 })
local place = label(root, "死の高速道路  ·  THE LAST NOOBIAN", { font = gotham(Enum.FontWeight.Bold), size = 14, color = Color3.fromRGB(150, 60, 52), sz = UDim2.fromOffset(900, 20),
	pos = UDim2.fromOffset(960, 610), anchor = Vector2.new(0.5, 0), transp = 1 })

local TIPS = {
	"They hear you before they see you. Every shot rings a bell.",
	"Press [F] right before an anomaly swings to parry, then [G] to kick.",
	"Hold [E] over fallen bodies to drain Kegare — drained corpses stay down.",
	"Keep driving. Don't trust the signs.",
	"If you see yourself on the road, don't stop.",
	"Carry what people ask for. Put it on the truck if you can't hold it.",
	"Up to four people ride in the truck.",
	"Press [Q] to heal and [Tab] for your bag.",
}
local tipTag = label(root, "TIP", { font = oswald(Enum.FontWeight.Medium), size = 18, color = AMBER, sz = UDim2.fromOffset(60, 24), pos = UDim2.fromOffset(80, 948),
	x = Enum.TextXAlignment.Left })
local tip = label(root, TIPS[math.random(1, #TIPS)], { font = gotham(), size = 19, color = Color3.fromRGB(180, 176, 168), sz = UDim2.fromOffset(1500, 24),
	pos = UDim2.fromOffset(140, 948), x = Enum.TextXAlignment.Left })
local status = label(root, track("CONNECTING"), { font = oswald(), size = 14, color = DIM, sz = UDim2.fromOffset(500, 18), pos = UDim2.fromOffset(80, 1004),
	x = Enum.TextXAlignment.Left })
local pct = label(root, "0%", { font = gotham(), size = 14, color = DIM, sz = UDim2.fromOffset(200, 18), pos = UDim2.fromOffset(1840, 1004),
	anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right })
local track_ = new("Frame", { Parent = root, BackgroundColor3 = FAINT, BorderSizePixel = 0, Position = UDim2.fromOffset(80, 1030), Size = UDim2.fromOffset(1760, 2), ZIndex = 3 })
local fill = new("Frame", { Parent = track_, BackgroundColor3 = AMBER, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1), ZIndex = 4 })

local function tw(o, t, props) TweenService:Create(o, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play() end
tw(title, 1.4, { TextTransparency = 0 })
task.delay(0.5, function() tw(rule, 1.0, { Size = UDim2.fromOffset(220, 3) }) end)
task.delay(0.8, function() tw(sub, 1.0, { TextTransparency = 0.1 }) tw(place, 1.2, { TextTransparency = 0.2 }) end)

local rainConn = RunService.RenderStepped:Connect(function(dt)
	for _, r in ipairs(rain) do
		local p = r.f.Position
		local y = p.Y.Scale + r.speed * dt
		local x = p.X.Scale - r.speed * dt * 0.25
		if y > 1.1 then y = -0.15; x = math.random() * 1.2 end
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

local shown = 0
local function setProgress(p, text)
	shown = math.max(shown, math.clamp(p, 0, 1))
	tw(fill, 0.35, { Size = UDim2.fromScale(shown, 1) })
	pct.Text = math.floor(shown * 100 + 0.5) .. "%"
	if text then status.Text = track(text) end
end

setProgress(0.05, "CONNECTING")
if not game:IsLoaded() then game.Loaded:Wait() end
setProgress(0.32, "LOADING THE HIGHWAY")
local startQueue = math.max(1, ContentProvider.RequestQueueSize)
local t0 = os.clock()
while os.clock() - t0 < 14 do
	local q = ContentProvider.RequestQueueSize
	setProgress(0.32 + 0.48 * (1 - math.clamp(q / startQueue, 0, 1)), "LOADING THE HIGHWAY")
	if q <= 2 and os.clock() - t0 > 1.4 then break end
	task.wait(0.15)
end
setProgress(0.86, "ALMOST THERE")
local char = player.Character or player.CharacterAdded:Wait()
local hrp = char:WaitForChild("HumanoidRootPart", 15)
if hrp then pcall(function() player:RequestStreamAroundAsync(hrp.Position, 6) end) end
task.wait(0.7)
setProgress(1, "READY")
task.wait(0.45)

for _, o in ipairs({ title, sub, place, tipTag, tip, status, pct }) do tw(o, 0.55, { TextTransparency = 1 }) end
tw(rule, 0.55, { BackgroundTransparency = 1 })
tw(fill, 0.55, { BackgroundTransparency = 1 })
tw(track_, 0.55, { BackgroundTransparency = 1 })
task.wait(0.3)
tw(bg, 0.85, { BackgroundTransparency = 1 })
for _, r in ipairs(rain) do tw(r.f, 0.85, { BackgroundTransparency = 1 }) end
task.wait(0.95)
rainConn:Disconnect()
if vpConn then vpConn:Disconnect() end
gui:Destroy()
-- (loop 8) Dec 24 2026
