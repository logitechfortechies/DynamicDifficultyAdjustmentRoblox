-- ArrivalScreen (ReplicatedFirst)
-- Keeps the cohesive transitional loading screen (from TravelClient) up until
-- Shimokawa Ward's assets, character, and surrounding district have finished loading,
-- continuing the rain and live progress bar cleanly all the way to 100% READY.

local Players         = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ContentProvider = game:GetService("ContentProvider")
local TweenService    = game:GetService("TweenService")
local RunService      = game:GetService("RunService")

local okTp, gui = pcall(function() return TeleportService:GetArrivingTeleportGui() end)
if not okTp or not gui then return end

local player = Players.LocalPlayer
gui.Parent = player:WaitForChild("PlayerGui")
pcall(function() ReplicatedFirst:RemoveDefaultLoadingScreen() end)

local function track(s)
	local out = {}
	for _, cp in utf8.codes(s) do table.insert(out, utf8.char(cp)) end
	return table.concat(out, "\u{2009}")
end
local function tw(o, t, props)
	TweenService:Create(o, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
end

local black = gui:FindFirstChild("Black")
local rt = black and black:FindFirstChild("Root")
local sc = rt and rt:FindFirstChildOfClass("UIScale")
if sc then
	local function rescale()
		local v = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1920, 1080)
		sc.Scale = math.min(v.X / 1920, v.Y / 1080)
	end
	rescale()
	if workspace.CurrentCamera then workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale) end
end

local statusL = rt and rt:FindFirstChild("Status")
local pctL = rt and rt:FindFirstChild("Pct")
local trackBar = rt and rt:FindFirstChild("Track")
local fill = trackBar and trackBar:FindFirstChild("Fill")
local rainFolder = black and black:FindFirstChild("Rain")
local rainConn
if rainFolder then
	local drops = {}
	for _, d in ipairs(rainFolder:GetChildren()) do
		if d:IsA("Frame") then
			table.insert(drops, { f = d, speed = tonumber(d:GetAttribute("Speed")) or (0.25 + math.random() * 0.35) })
		end
	end
	rainConn = RunService.RenderStepped:Connect(function(dt)
		for _, r in ipairs(drops) do
			local p = r.f.Position
			local y = p.Y.Scale + r.speed * dt
			local x = p.X.Scale - r.speed * dt * 0.25
			if y > 1.1 then y = -0.15; x = math.random() * 1.2 end
			r.f.Position = UDim2.fromScale(x, y)
		end
	end)
end

local shown = 0.38
local function setProgress(p, msg)
	shown = math.max(shown, math.clamp(p, 0, 1))
	if fill then tw(fill, 0.35, { Size = UDim2.fromScale(shown, 1) }) end
	if pctL then pctL.Text = math.floor(shown * 100 + 0.5) .. "%" end
	if statusL and msg then statusL.Text = track(msg) end
end

local shownAt = os.clock()
local WHERE = "LOADING " .. (workspace:GetAttribute("PlaceMode") == "Endless" and "THE HIGHWAY" or (workspace:GetAttribute("PlaceRole") == "Match" and "SHIMOKAWA WARD" or "THE SANCTUARY"))
setProgress(0.42, WHERE)
if not game:IsLoaded() then game.Loaded:Wait() end

setProgress(0.55, WHERE)
local startQueue = math.max(1, ContentProvider.RequestQueueSize)
local t0 = os.clock()
while os.clock() - t0 < 12 do
	local q = ContentProvider.RequestQueueSize
	setProgress(0.55 + 0.30 * (1 - math.clamp(q / startQueue, 0, 1)), WHERE)
	if q <= 2 and os.clock() - t0 > 1.2 then break end
	task.wait(0.15)
end

setProgress(0.88, "ALMOST THERE")
local char = player.Character or player.CharacterAdded:Wait()
local hrp = char:WaitForChild("HumanoidRootPart", 15)
if hrp then
	pcall(function() player:RequestStreamAroundAsync(hrp.Position, 6) end)
end
-- Wait for server spawn placement & settle
task.wait(1.0)
while os.clock() - shownAt < 2.2 do task.wait(0.1) end

setProgress(1.0, "READY")
task.wait(0.4)
if workspace:GetAttribute("PlaceMode") == "Endless" and workspace:GetAttribute("Loop_N") then -- black until you wake up in the wreck
	local t1 = os.clock()
	while not _G.LOOP_WAKING and os.clock() - t1 < 8 do task.wait(0.1) end
end

if black then
	for _, d in ipairs(black:GetDescendants()) do
		if d:IsA("TextLabel") then tw(d, 0.5, { TextTransparency = 1 })
		elseif d:IsA("ImageLabel") then tw(d, 0.65, { ImageTransparency = 1 })
		elseif d:IsA("Frame") and d ~= rt and d ~= rainFolder then tw(d, 0.5, { BackgroundTransparency = 1 }) end
	end
	task.wait(0.3)
	TweenService:Create(black, TweenInfo.new(0.85, Enum.EasingStyle.Sine), { BackgroundTransparency = 1 }):Play()
	task.wait(0.9)
end
if rainConn then rainConn:Disconnect() end
gui:Destroy()

-- (loop 8) Dec 24 2026
