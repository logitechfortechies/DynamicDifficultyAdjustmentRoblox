local _pcOk, _pc = pcall(require, game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("PlaceConfig"))
if _pcOk and _pc.isLobby() then return end
-- ThreatHud (client)
-- Noise meter (Workspace "Threat", 0-100) at the top of the screen while
-- deployed, and the horde warning when "HordeActive" flips on. Replaces the
-- old "Wave N" counter from EndlessZombiesGui.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")

local OSWALD = "rbxasset://fonts/families/Oswald.json"
local SEGMENTS = 12

local gui = Instance.new("ScreenGui")
gui.Name = "ThreatHud"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = 6
gui.Parent = pg

local meter = Instance.new("Frame")
meter.Name = "Meter"; meter.AnchorPoint = Vector2.new(0.5, 0); meter.Position = UDim2.new(0.5, 0, 0, 58)
meter.Size = UDim2.fromOffset(260, 34); meter.BackgroundTransparency = 1; meter.Parent = gui
local label = Instance.new("TextLabel")
label.Size = UDim2.new(1, 0, 0, 16); label.BackgroundTransparency = 1; label.TextSize = 15
label.FontFace = Font.new(OSWALD, Enum.FontWeight.Medium); label.TextColor3 = Color3.fromRGB(220, 214, 200)
label.TextStrokeTransparency = 0.4; label.Text = "NOISE  -  QUIET"; label.Parent = meter
local bar = Instance.new("Frame")
bar.Position = UDim2.fromOffset(0, 20); bar.Size = UDim2.new(1, 0, 0, 8); bar.BackgroundTransparency = 1; bar.Parent = meter
local layout = Instance.new("UIListLayout"); layout.FillDirection = Enum.FillDirection.Horizontal; layout.Padding = UDim.new(0, 3); layout.Parent = bar
local segs = {}
for i = 1, SEGMENTS do
	local s = Instance.new("Frame")
	s.Size = UDim2.new(1 / SEGMENTS, -3, 1, 0); s.BorderSizePixel = 0
	s.BackgroundColor3 = Color3.fromRGB(255, 255, 255); s.BackgroundTransparency = 0.8; s.Parent = bar
	segs[i] = s
end

-- Horde warning ----------------------------------------------------------
local flash = Instance.new("Frame")
flash.Size = UDim2.fromScale(1, 1); flash.BackgroundColor3 = Color3.fromRGB(120, 0, 0)
flash.BackgroundTransparency = 1; flash.BorderSizePixel = 0; flash.ZIndex = 0; flash.Parent = gui
local warn = Instance.new("TextLabel")
warn.AnchorPoint = Vector2.new(0.5, 0.5); warn.Position = UDim2.fromScale(0.5, 0.3); warn.Size = UDim2.fromScale(0.8, 0.09)
warn.BackgroundTransparency = 1; warn.TextScaled = true; warn.FontFace = Font.new(OSWALD, Enum.FontWeight.Bold)
warn.TextColor3 = Color3.fromRGB(235, 40, 30); warn.TextStrokeTransparency = 0.2; warn.TextTransparency = 1
warn.TextStrokeTransparency = 1; warn.Text = "THE HORDE IS COMING"; warn.Parent = gui
local sub = Instance.new("TextLabel")
sub.AnchorPoint = Vector2.new(0.5, 0); sub.Position = UDim2.fromScale(0.5, 0.35); sub.Size = UDim2.fromScale(0.6, 0.035)
sub.BackgroundTransparency = 1; sub.TextScaled = true; sub.FontFace = Font.new(OSWALD, Enum.FontWeight.Medium)
sub.TextColor3 = Color3.fromRGB(230, 220, 205); sub.TextTransparency = 1; sub.TextStrokeTransparency = 1
sub.Text = "Find high ground. Hold a choke point. Or run."; sub.Parent = gui

local function deployed() return player:GetAttribute("InGame") == true end

-- "from where": the horde's first entry point relative to the way you're facing
local function hordeDirectionText()
	local from = workspace:GetAttribute("HordeFrom")
	local n = tonumber(workspace:GetAttribute("HordeDirections")) or 1
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if n >= 3 then return "They're coming from every side. Hold a choke point." end
	if typeof(from) ~= "Vector3" or not root then return "Find high ground. Hold a choke point. Or run." end
	local cam = workspace.CurrentCamera
	local look = (cam and cam.CFrame.LookVector or root.CFrame.LookVector) * Vector3.new(1, 0, 1)
	local to = (from - root.Position) * Vector3.new(1, 0, 1)
	if look.Magnitude < 0.01 or to.Magnitude < 0.01 then return "Find high ground. Hold a choke point. Or run." end
	look, to = look.Unit, to.Unit
	local fwd = look:Dot(to)
	local right = look:Cross(Vector3.new(0, 1, 0)):Dot(to) -- Cross(look, up) points right
	local where
	if fwd > 0.7 then where = "AHEAD"
	elseif fwd < -0.7 then where = "BEHIND YOU"
	elseif right > 0 then where = "TO YOUR RIGHT"
	else where = "TO YOUR LEFT" end
	if n == 2 then return ("%s and one more street. Hold a choke point."):format(where) end
	return ("%s  -  %d studs. Hold a choke point. Or run."):format(where, math.floor((from - root.Position).Magnitude))
end

local function showWarning()
	if not deployed() then return end
	sub.Text = hordeDirectionText()
	local ti = TweenInfo.new(0.35)
	TweenService:Create(warn, ti, { TextTransparency = 0, TextStrokeTransparency = 0.2 }):Play()
	TweenService:Create(sub, ti, { TextTransparency = 0.1, TextStrokeTransparency = 0.4 }):Play()
	flash.BackgroundTransparency = 0.55
	TweenService:Create(flash, TweenInfo.new(1.6), { BackgroundTransparency = 1 }):Play()
	if _G.TriggerCameraShake then pcall(_G.TriggerCameraShake, 0.6, 1.2) end
	task.delay(4, function()
		local out = TweenInfo.new(1)
		TweenService:Create(warn, out, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		TweenService:Create(sub, out, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end)
end

workspace:GetAttributeChangedSignal("HordeActive"):Connect(function()
	if workspace:GetAttribute("HordeActive") == true then showWarning() end
end)

-- Hide the old wave counter (EndlessZombiesGui) whenever it appears.
local function hideWave(g)
	if g.Name ~= "EndlessZombiesGui" then return end
	for _, d in ipairs(g:GetDescendants()) do
		if d.Name == "WaveIndicator" and d:IsA("GuiObject") then d.Visible = false end
	end
	g.DescendantAdded:Connect(function(d)
		if d.Name == "WaveIndicator" and d:IsA("GuiObject") then d.Visible = false end
	end)
end
for _, g in ipairs(pg:GetChildren()) do hideWave(g) end
pg.ChildAdded:Connect(hideWave)

local shown = 0
RunService.RenderStepped:Connect(function()
	local on = deployed()
	meter.Visible = on
	if not on then return end
	local threat = workspace:GetAttribute("Threat") or 0
	local horde = workspace:GetAttribute("HordeActive") == true
	shown += ((horde and 100 or threat) - shown) * 0.15
	local lit = math.floor(shown / 100 * SEGMENTS + 0.5)
	local color, text
	if horde then
		color, text = Color3.fromRGB(235, 40, 30), "HORDE"
	elseif threat >= 75 then
		color, text = Color3.fromRGB(225, 60, 40), "AGITATED"
	elseif threat >= 40 then
		color, text = Color3.fromRGB(235, 170, 50), "RESTLESS"
	else
		color, text = Color3.fromRGB(215, 210, 196), "QUIET"
	end
	label.Text = "NOISE  -  " .. text
	label.TextColor3 = color
	local pulse = horde and (0.25 + 0.25 * math.sin(os.clock() * 8)) or 0.1
	for i, s in ipairs(segs) do
		if i <= lit then
			s.BackgroundColor3 = color; s.BackgroundTransparency = pulse
		else
			s.BackgroundColor3 = Color3.fromRGB(255, 255, 255); s.BackgroundTransparency = 0.82
		end
	end
end)
