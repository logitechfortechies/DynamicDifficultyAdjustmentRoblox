-- CampaignHud (client)
-- Objective panel for Campaign servers (CampaignService publishes Workspace
-- Campaign_* attributes): title, sub-line with distance and direction to the
-- target, a countdown when a step is timed, a banner when the step changes and
-- a boss bar. Sits where ExtractionHud sits; that HUD steps aside in Campaign
-- until evac is open.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local RS = game:GetService("ReplicatedStorage")
local PlaceConfig = require(RS:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("PlaceConfig"))
if not PlaceConfig.isMatch() then return end

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local OSWALD = "rbxasset://fonts/families/Oswald.json"
local AMBER, RED, BONE, DIM = Color3.fromRGB(206, 174, 116), Color3.fromRGB(214, 58, 48), Color3.fromRGB(232, 224, 210), Color3.fromRGB(170, 162, 150)

local gui = Instance.new("ScreenGui")
gui.Name = "CampaignHud"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = 4
gui.Parent = player:WaitForChild("PlayerGui")

-- objective panel: a card at the top of the HUD's right column (HudLayout, Nov 28 2026), above
-- the extraction card so both can show at the end
local HudLayout = require(RS:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("HudLayout"))
local box = HudLayout.card(HudLayout.column("Right"), 0, 100, "Campaign")
box.Visible = false
local scale = Instance.new("UIScale") -- the HUD canvas scales the card now (kept for the old resize code)
local function label(y, size, weight, color)
	local t = Instance.new("TextLabel")
	t.Size = UDim2.new(1, 0, 0, size + 6); t.Position = UDim2.fromOffset(0, y); t.BackgroundTransparency = 1
	t.FontFace = Font.new(OSWALD, Enum.FontWeight.Bold); t.TextSize = size; t.TextColor3 = color or BONE
	t.TextXAlignment = Enum.TextXAlignment.Left; t.TextStrokeTransparency = 1; t.TextWrapped = true; t.Parent = box
	return t
end
local kicker = label(0, 12, Enum.FontWeight.Medium, DIM)
local title = label(14, 18, Enum.FontWeight.Bold, AMBER)
local sub = label(40, 14, Enum.FontWeight.Regular, BONE)
sub.Size = UDim2.new(1, 0, 0, 40)

-- step banner (centre)
local banner = Instance.new("TextLabel")
banner.AnchorPoint = Vector2.new(0.5, 0.5); banner.Position = UDim2.fromScale(0.5, 0.365); banner.Size = UDim2.fromScale(0.6, 0.05)
banner.BackgroundTransparency = 1; banner.TextScaled = true; banner.FontFace = Font.new(OSWALD, Enum.FontWeight.Bold)
banner.TextColor3 = AMBER; banner.TextTransparency = 1; banner.TextStrokeTransparency = 1; banner.Parent = gui
local bannerSub = Instance.new("TextLabel")
bannerSub.AnchorPoint = Vector2.new(0.5, 0); bannerSub.Position = UDim2.fromScale(0.5, 0.395); bannerSub.Size = UDim2.fromScale(0.6, 0.03)
bannerSub.BackgroundTransparency = 1; bannerSub.TextScaled = true; bannerSub.FontFace = Font.new(OSWALD, Enum.FontWeight.Bold)
bannerSub.TextColor3 = BONE; bannerSub.TextTransparency = 1; bannerSub.TextStrokeTransparency = 1; bannerSub.Parent = gui

-- boss bar (top centre, under the noise meter)
local bossFrame = Instance.new("Frame")
bossFrame.AnchorPoint = Vector2.new(0.5, 0); bossFrame.Position = UDim2.new(0.5, 0, 0, 104); bossFrame.Size = UDim2.fromOffset(440, 34)
bossFrame.BackgroundTransparency = 1; bossFrame.Visible = false; bossFrame.Parent = gui
local bossName = Instance.new("TextLabel")
bossName.Size = UDim2.new(1, 0, 0, 18); bossName.BackgroundTransparency = 1; bossName.TextSize = 16
bossName.FontFace = Font.new(OSWALD, Enum.FontWeight.Bold); bossName.TextColor3 = RED; bossName.TextStrokeTransparency = 0.3; bossName.Parent = bossFrame
local bossBack = Instance.new("Frame")
bossBack.Position = UDim2.fromOffset(0, 22); bossBack.Size = UDim2.new(1, 0, 0, 8); bossBack.BorderSizePixel = 0
bossBack.BackgroundColor3 = Color3.fromRGB(255, 255, 255); bossBack.BackgroundTransparency = 0.82; bossBack.Parent = bossFrame
local bossFill = Instance.new("Frame")
bossFill.Size = UDim2.fromScale(1, 1); bossFill.BorderSizePixel = 0; bossFill.BackgroundColor3 = RED; bossFill.Parent = bossBack

local tick = Instance.new("Sound")
tick.SoundId = "rbxasset://sounds/electronicpingshort.wav"; tick.Volume = 0.45; tick.PlaybackSpeed = 0.7; tick.Parent = game:GetService("SoundService")

-- world waypoint at the objective: an amber diamond and the distance, drawn on
-- top of everything so it can be followed through the streets
-- (drawn in screen space every frame: a BillboardGui on a Terrain attachment didn't
-- draw reliably). Off screen or behind you it pins to the edge as an arrow.
local wp = Instance.new("Frame")
wp.Name = "CampaignWaypoint"; wp.AnchorPoint = Vector2.new(0.5, 0.5); wp.Size = UDim2.fromOffset(120, 54)
wp.BackgroundTransparency = 1; wp.Visible = false; wp.Parent = gui
local wpTarget = nil -- world position; set by the Heartbeat loop, nil = hidden
local diamond = Instance.new("Frame")
diamond.AnchorPoint = Vector2.new(0.5, 0.5); diamond.Position = UDim2.new(0.5, 0, 0, 12); diamond.Size = UDim2.fromOffset(13, 13)
diamond.Rotation = 45; diamond.BackgroundColor3 = AMBER; diamond.BorderSizePixel = 0; diamond.Parent = wp
local dStroke = Instance.new("UIStroke"); dStroke.Color = Color3.new(0, 0, 0); dStroke.Thickness = 1.5; dStroke.Transparency = 0.3; dStroke.Parent = diamond
local wpDist = Instance.new("TextLabel")
wpDist.Position = UDim2.fromOffset(0, 24); wpDist.Size = UDim2.new(1, 0, 0, 18); wpDist.BackgroundTransparency = 1
wpDist.FontFace = Font.new(OSWALD, Enum.FontWeight.Bold); wpDist.TextSize = 15; wpDist.TextColor3 = BONE
wpDist.TextStrokeTransparency = 0.35; wpDist.Parent = wp
local arrow = Instance.new("TextLabel")
arrow.AnchorPoint = Vector2.new(0.5, 0.5); arrow.Position = UDim2.new(0.5, 0, 0, 12); arrow.Size = UDim2.fromOffset(28, 28)
arrow.BackgroundTransparency = 1; arrow.Text = "\u{25B2}"; arrow.TextColor3 = AMBER; arrow.TextSize = 24
arrow.TextStrokeTransparency = 0.3; arrow.Visible = false; arrow.Parent = wp
RunService.RenderStepped:Connect(function()
	if not wpTarget then wp.Visible = false return end
	local vp = camera.ViewportSize
	local p, onScreen = camera:WorldToViewportPoint(wpTarget)
	local margin = 56
	local pos = Vector2.new(p.X, p.Y)
	local behind = p.Z < 0
	if behind then pos = vp - pos end -- the projection flips behind the camera
	local inside = onScreen and not behind and pos.X > margin and pos.X < vp.X - margin and pos.Y > margin and pos.Y < vp.Y - margin
	if inside then
		arrow.Visible = false; diamond.Visible = true
	else
		local c = vp / 2
		local dir = pos - c
		if dir.Magnitude < 1e-3 then dir = Vector2.new(0, -1) end
		local k = math.min((vp.X / 2 - margin) / math.max(math.abs(dir.X), 1e-3), (vp.Y / 2 - margin) / math.max(math.abs(dir.Y), 1e-3))
		pos = c + dir * k
		arrow.Rotation = math.deg(math.atan2(dir.Y, dir.X)) + 90
		arrow.Visible = true; diamond.Visible = false
	end
	wp.Position = UDim2.fromOffset(pos.X, pos.Y)
	wp.Visible = true
end)

local function now() return workspace:GetServerTimeNow() end
local function mmss(s) s = math.max(0, math.floor(s)); return ("%d:%02d"):format(s // 60, s % 60) end
local function direction(toPos)
	local look = camera.CFrame.LookVector
	local f = Vector2.new(look.X, look.Z)
	local d = Vector2.new(toPos.X - camera.CFrame.Position.X, toPos.Z - camera.CFrame.Position.Z)
	if f.Magnitude < 1e-3 or d.Magnitude < 1e-3 then return "" end
	f, d = f.Unit, d.Unit
	local dot = f:Dot(d)
	local cross = f.X * d.Y - f.Y * d.X
	if dot > 0.7 then return "AHEAD" elseif dot < -0.7 then return "BEHIND" end
	return cross > 0 and "RIGHT" or "LEFT"
end

local bannerToken = 0
local function showBanner(text, subText)
	bannerToken += 1
	local my = bannerToken
	banner.Text = text; bannerSub.Text = subText or ""
	local ti = TweenInfo.new(0.35)
	TweenService:Create(banner, ti, { TextTransparency = 0, TextStrokeTransparency = 0.3 }):Play()
	TweenService:Create(bannerSub, ti, { TextTransparency = 0.1, TextStrokeTransparency = 0.5 }):Play()
	tick:Play()
	task.delay(4.5, function()
		if bannerToken ~= my then return end
		local out = TweenInfo.new(0.8)
		TweenService:Create(banner, out, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		TweenService:Create(bannerSub, out, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end)
end

local lastStep = workspace:GetAttribute("Campaign_Step")
workspace:GetAttributeChangedSignal("Campaign_Step"):Connect(function()
	local s = workspace:GetAttribute("Campaign_Step")
	if s == lastStep then return end
	lastStep = s
	if player:GetAttribute("InGame") ~= true then return end
	-- Suppress step-0 center banner while the Helicopter Deployment cinematic shows its own Operation Title Card
	if s == 0 and _G.HELI_CINEMATIC then return end
	local t = workspace:GetAttribute("Campaign_Title") or ""
	if s == 0 then showBanner(t, workspace:GetAttribute("Campaign_Sub"))
	elseif type(s) == "number" and s > 0 then showBanner(t, "") end
end)
workspace:GetAttributeChangedSignal("Campaign_Complete"):Connect(function()
	if workspace:GetAttribute("Campaign_Complete") == true then
		local ch = tonumber(workspace:GetAttribute("Campaign_Chapter")) or 1
		local chTitle = tostring(workspace:GetAttribute("Campaign_ChapterTitle") or "Last Light")
		showBanner("STORY COMPLETE", chTitle)
	end
end)

local accum = 0
RunService.Heartbeat:Connect(function(dt)
	accum += dt
	if accum < 0.1 then return end
	accum = 0
	local campaign = workspace:GetAttribute(PlaceConfig.MODE_ATTRIBUTE) == "Campaign"
	local inWard = campaign and player:GetAttribute("InGame") == true and not _G.MENU_OPEN and not _G.HELI_CINEMATIC
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	scale.Scale = math.clamp(camera.ViewportSize.Y / 1080, 0.6, 1.3)
	local step = workspace:GetAttribute("Campaign_Step")
	local ch = tonumber(workspace:GetAttribute("Campaign_Chapter")) or 1
	local totalSteps = math.max(1, tonumber(workspace:GetAttribute("Campaign_TotalSteps")) or 8)
	local evacOpen = false
	local pts = workspace:FindFirstChild("ExtractionPoints")
	if pts then
		for _, pt in ipairs(pts:GetChildren()) do
			local st = pt:GetAttribute("State")
			if st == "Ready" or st == "Calling" then evacOpen = true end
		end
	end
	-- once evac is open, ExtractionHud takes the corner back; the panel moves down
	box.Position = evacOpen and UDim2.new(1, -24, 0, 134) or UDim2.new(1, -24, 0, 70)
	box.Visible = inWard and root ~= nil and type(step) == "number" and step > 0
	if box.Visible then
		kicker.Text = ("STORY   \u{00B7}   %d / %d"):format(step, totalSteps)
		title.Text = workspace:GetAttribute("Campaign_Title") or ""
		local parts = {}
		local target = workspace:GetAttribute("Campaign_Target")
		if typeof(target) == "Vector3" and root then
			local d = (Vector2.new(target.X, target.Z) - Vector2.new(root.Position.X, root.Position.Z)).Magnitude
			local dy = target.Y - root.Position.Y
			table.insert(parts, ("%d STUDS %s%s"):format(d, direction(target), dy > 9 and "  UP" or (dy < -9 and "  DOWN" or "")))
		end
		local te = tonumber(workspace:GetAttribute("Campaign_TimerEnd")) or 0
		if te > now() then table.insert(parts, "HOLD  " .. mmss(te - now())) end
		local s = workspace:GetAttribute("Campaign_Sub") or ""
		sub.Text = (#parts > 0 and (table.concat(parts, "   \u{00B7}   ") .. "\n") or "") .. s
		if te > now() then title.TextColor3 = (os.clock() % 1 < 0.6) and RED or AMBER else title.TextColor3 = AMBER end
	end
	-- waypoint (hidden once you're standing on it)
	local tgt = workspace:GetAttribute("Campaign_Target")
	local showWp = box.Visible and typeof(tgt) == "Vector3" and root ~= nil
	if showWp then
		local d = (tgt - root.Position).Magnitude
		showWp = d > 9
		wpTarget = showWp and (tgt + Vector3.new(0, 3.5, 0)) or nil
		wpDist.Text = ("%d"):format(math.floor(d))
		local pulse = 0.5 + 0.5 * math.sin(os.clock() * 4)
		diamond.BackgroundColor3 = AMBER:Lerp(Color3.fromRGB(255, 236, 170), pulse * 0.5)
	end
	if not showWp then wpTarget = nil end
	-- Hide legacy Campaign boss bar when BossClient's dedicated Raid Boss HUD is active (prevents duplicate bars!)
	local raidBossHud = player.PlayerGui:FindFirstChild("BossHudGui")
	local raidBossShowing = raidBossHud and raidBossHud:FindFirstChild("BossBar") and raidBossHud.BossBar.Visible
	local bn = workspace:GetAttribute("Campaign_Boss")
	local showBoss = inWard and not raidBossShowing and type(bn) == "string" and bn ~= ""
	bossFrame.Visible = false and showBoss -- (town 1) BossHud shows it
	if showBoss then
		bossName.Text = bn
		local hp = tonumber(workspace:GetAttribute("Campaign_BossHP")) or 0
		bossFill.Size = UDim2.fromScale(math.clamp(hp, 0, 1), 1)
	end
end)
