-- InteractMarkers
local Keybinds = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Keybinds")) -- Settings > CONTROLS
--
-- RE9-style interaction markers: a small hollow circle floats over anything
-- you can interact with (items, containers, files, safes, the stash...) once
-- you're within MARK_RANGE and can see it. Get close enough and the normal
-- prompt takes over.
--
-- Also the hint line at the bottom of the screen ("It's locked. You need the
-- Armory Key."): _G.ShowHint(text, kind) and the GameHint remote.

local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local TweenService      = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PPS               = game:GetService("ProximityPromptService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local HG = ReplicatedStorage:WaitForChild("HorrorGame")

local MARK_RANGE = 22
local MAX_MARKERS = 16
local UPDATE_EVERY = 0.12
local WATCH = { "Items", "LootContainers", "WardSecrets", "DroppedBags", "Lobby", "ExtractionPoints", "Enemies", "Allies" }

---------------------------------------------------------------------------
-- Prompt tracking
---------------------------------------------------------------------------
local prompts = {} -- prompt -> true
local function track(d)
	if d:IsA("ProximityPrompt") then prompts[d] = true end
end
local function watch(folder)
	for _, d in ipairs(folder:GetDescendants()) do track(d) end
	folder.DescendantAdded:Connect(track)
	folder.DescendantRemoving:Connect(function(d) prompts[d] = nil end)
end
for _, name in ipairs(WATCH) do
	task.spawn(function()
		local f = workspace:WaitForChild(name, 30)
		if f then watch(f) end
	end)
end

local showing = {} -- prompts whose own UI is up
PPS.PromptShown:Connect(function(p) showing[p] = true end)
PPS.PromptHidden:Connect(function(p) showing[p] = nil end)

---------------------------------------------------------------------------
-- Marker pool
---------------------------------------------------------------------------
-- markers live straight in PlayerGui with ResetOnSpawn off (a Folder there is wiped
-- on respawn, which used to take every marker with it after the first death)
local holder = player:WaitForChild("PlayerGui")

local pool = {}
for i = 1, MAX_MARKERS do
	local bb = Instance.new("BillboardGui")
	bb.Name = "InteractMarker" .. i
	bb.Size = UDim2.fromOffset(26, 26)
	bb.AlwaysOnTop = false -- AlwaysOnTop billboards don't render here; markers need line of sight anyway
	bb.LightInfluence = 0
	bb.ResetOnSpawn = false
	bb.Enabled = false
	bb.Parent = holder
	local ring = Instance.new("Frame")
	ring.Size = UDim2.fromOffset(14, 14)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.BackgroundTransparency = 1
	ring.Parent = bb
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = ring
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(240, 236, 228)
	stroke.Thickness = 2
	stroke.Transparency = 1
	stroke.Parent = ring
	pool[i] = { bb = bb, stroke = stroke, prompt = nil, alpha = 1 }
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function anchorOf(prompt)
	local p = prompt.Parent
	if p and (p:IsA("BasePart") or p:IsA("Attachment")) then return p end
	return nil
end
local function posOf(a) return a:IsA("Attachment") and a.WorldPosition or a.Position end

local function blocked()
	if _G.MENU_OPEN or _G.INVENTORY_OPEN or _G.OVERLAY_OPEN then return true end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return not hum or hum.Health <= 0 or char:GetAttribute("Downed") == true
end

local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	-- fade toward each marker's target every frame
	for _, m in ipairs(pool) do
		if m.bb.Enabled then
			m.stroke.Transparency += (m.alpha - m.stroke.Transparency) * math.min(1, dt * 10)
			if m.alpha >= 1 and m.stroke.Transparency > 0.97 then m.bb.Enabled = false; m.prompt = nil end
		end
	end
	if acc < UPDATE_EVERY then return end
	acc = 0

	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local list = {}
	if root and not blocked() then
		local from = root.Position
		for p in pairs(prompts) do
			if p.Parent and p.Enabled and not showing[p] then
				local a = anchorOf(p)
				if a then
					local pos = posOf(a)
					local d = (pos - from).Magnitude
					if d <= MARK_RANGE and d > p.MaxActivationDistance * 0.9 then
						table.insert(list, { p = p, a = a, pos = pos, d = d })
					end
				end
			end
		end
		table.sort(list, function(x, y) return x.d < y.d end)
	end

	-- line of sight from the camera, nearest first
	local want = {}
	local count = 0
	local camPos = camera.CFrame.Position
	for _, e in ipairs(list) do
		if count >= MAX_MARKERS then break end
		local model = e.a:FindFirstAncestorOfClass("Model") or e.a
		rayParams.FilterDescendantsInstances = { char, model, workspace:FindFirstChild("Items"), workspace:FindFirstChild("Enemies") }
		local dir = e.pos - camPos
		local hit = dir.Magnitude > 0.7 and workspace:Raycast(camPos, dir.Unit * (dir.Magnitude - 0.6), rayParams)
		if not hit then
			e.alpha = 0.15 + 0.6 * math.clamp((e.d - 6) / (MARK_RANGE - 6), 0, 1)
			want[e.p] = e
			count += 1
		end
	end

	-- keep markers that are still wanted, fade out the rest
	for _, m in ipairs(pool) do
		if m.prompt and want[m.prompt] then
			m.alpha = want[m.prompt].alpha
			want[m.prompt] = nil
		elseif m.prompt then
			m.alpha = 1
		end
	end
	for p, e in pairs(want) do
		for _, m in ipairs(pool) do
			if not m.bb.Enabled then
				m.prompt = p
				m.bb.Adornee = e.a
				m.stroke.Transparency = 1
				m.alpha = e.alpha
				m.bb.Enabled = true
				break
			end
		end
	end
end)

---------------------------------------------------------------------------
-- Hint line
---------------------------------------------------------------------------
local hintGui = Instance.new("ScreenGui")
hintGui.Name = "HintLine"
hintGui.ResetOnSpawn = false
hintGui.IgnoreGuiInset = true
hintGui.DisplayOrder = 37
hintGui.Parent = player.PlayerGui
local band = Instance.new("Frame")
band.AnchorPoint = Vector2.new(0.5, 0.5)
band.Position = UDim2.fromScale(0.5, 0.8)
band.Size = UDim2.fromOffset(820, 46)
band.BackgroundColor3 = Color3.new(0, 0, 0)
band.BackgroundTransparency = 1
band.BorderSizePixel = 0
band.Parent = hintGui
local grad = Instance.new("UIGradient")
grad.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.4),
	NumberSequenceKeypoint.new(0.75, 0.4), NumberSequenceKeypoint.new(1, 1) })
grad.Parent = band
local hintScale = Instance.new("UIScale")
hintScale.Parent = band
local hintText = Instance.new("TextLabel")
hintText.BackgroundTransparency = 1
hintText.Size = UDim2.fromScale(1, 1)
hintText.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Medium)
hintText.TextSize = 21
hintText.TextColor3 = Color3.fromRGB(232, 224, 210)
hintText.TextTransparency = 1
hintText.TextStrokeTransparency = 1
hintText.Parent = band

local COLORS = { locked = Color3.fromRGB(236, 140, 120), unlock = Color3.fromRGB(255, 206, 110) }
local hintToken = nil
local function showHint(msg, kind)
	if type(msg) ~= "string" or msg == "" then return end
	hintScale.Scale = math.clamp(camera.ViewportSize.Y / 1080, 0.6, 1.3)
	hintText.Text = Keybinds.fmt(msg)
	hintText.TextColor3 = COLORS[kind] or Color3.fromRGB(232, 224, 210)
	local token = {}
	hintToken = token
	TweenService:Create(hintText, TweenInfo.new(0.2), { TextTransparency = 0, TextStrokeTransparency = 0.7 }):Play()
	TweenService:Create(band, TweenInfo.new(0.2), { BackgroundTransparency = 0.35 }):Play()
	task.delay(2.8, function()
		if hintToken ~= token then return end
		TweenService:Create(hintText, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		TweenService:Create(band, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
	end)
end
_G.ShowHint = showHint

local hintRemote = HG:WaitForChild("Remotes"):WaitForChild("GameHint", 20)
if hintRemote then
	hintRemote.OnClientEvent:Connect(function(msg, kind)
		if type(msg) == "string" then showHint(msg:sub(1, 160), type(kind) == "string" and kind or nil) end
	end)
end
