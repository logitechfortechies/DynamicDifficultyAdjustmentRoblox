-- WardScreens (client): animates the ward's screens (Nov 17 2026).
--   "WardScreen" SurfaceGuis (HOSHIZORA VISION big screen): emergency broadcast loop.
--     Workspace attribute WardScreenMode = "off" blanks it, "alert" forces the red alert page
--     (Campaign uses both).
--   "ArcadeScreen" SurfaceGuis (cabinets): attract mode, title / INSERT COIN / colour cycle.
-- Only screens within 260 studs of the camera are updated, at a few frames per second.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local camera = workspace.CurrentCamera

local PAGES = {
	{ "緊急速報", "EMERGENCY BROADCAST · SHIMOKAWA WARD", Color3.fromRGB(10, 10, 16), Color3.fromRGB(255, 60, 60) },
	{ "屋内に留まってください", "STAY INDOORS · LOCK YOUR DOORS", Color3.fromRGB(12, 12, 40), Color3.fromRGB(255, 255, 255) },
	{ "下川区 隔離中", "SHIMOKAWA WARD IS UNDER QUARANTINE", Color3.fromRGB(150, 16, 16), Color3.fromRGB(255, 240, 200) },
	{ "感染者に近づかないで", "DO NOT APPROACH THE INFECTED", Color3.fromRGB(10, 10, 16), Color3.fromRGB(255, 200, 40) },
	{ "救助ヘリ 救助地点へ", "RESCUE FLIGHTS: GO TO THE EVAC LZ (NORTH)", Color3.fromRGB(10, 40, 30), Color3.fromRGB(120, 255, 170) },
	{ "ネオン・ソーダ", "NEON SODA · SPARKLE TONIGHT", Color3.fromRGB(20, 10, 40), Color3.fromRGB(90, 255, 220) },
}

local function setPage(sg, page)
	local f = sg:FindFirstChildOfClass("Frame")
	if not f then return end
	local t = f:FindFirstChild("Text")
	local s = f:FindFirstChild("Sub")
	f.BackgroundColor3 = page[3]
	if t then
		t.Text = page[1]
		t.TextColor3 = page[4]
	end
	if s then
		s.Text = page[2]
		s.TextColor3 = page[4]
	end
end

local function near(sg)
	local a = sg.Adornee or sg.Parent
	return a and a:IsA("BasePart") and (a.Position - camera.CFrame.Position).Magnitude < 260
end

local t0 = os.clock()
local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 0.25 then return end
	acc = 0
	local now = os.clock() - t0
	local mode = workspace:GetAttribute("WardScreenMode")
	for _, sg in ipairs(CollectionService:GetTagged("WardScreen")) do
		if sg:IsA("SurfaceGui") and near(sg) then
			if mode == "off" then
				setPage(sg, { "", "", Color3.fromRGB(4, 4, 6), Color3.new(0, 0, 0) })
			elseif mode == "alert" then
				local blink = math.floor(now * 2) % 2 == 0
				setPage(sg, { "緊急事態", "ALERT · JGSDF RELAY ONLINE · HOLD POSITION", blink and Color3.fromRGB(170, 10, 10) or Color3.fromRGB(20, 4, 4), Color3.fromRGB(255, 255, 255) })
			else
				local i = math.floor(now / 5) % #PAGES + 1
				local glitch = (now % 5) < 0.3
				local p = PAGES[i]
				if glitch then
					setPage(sg, { "░▒▓█▓▒░", "SIGNAL LOST", Color3.fromRGB(30, 30, 34), Color3.fromRGB(200, 200, 200) })
				else
					setPage(sg, p)
				end
			end
		end
	end
	for _, sg in ipairs(CollectionService:GetTagged("ArcadeScreen")) do
		if sg:IsA("SurfaceGui") and near(sg) then
			local f = sg:FindFirstChildOfClass("Frame")
			local t = f and f:FindFirstChild("Text")
			if t then
				local seed = (sg.Parent and sg.Parent.Position.X or 0) * 0.37
				local phase = math.floor(now * 1.5 + seed) % 4
				if phase == 0 or phase == 1 then
					t.Text = sg:GetAttribute("Title") or "GAME"
				elseif phase == 2 then
					t.Text = "INSERT COIN"
				else
					t.Text = ""
				end
				f.BackgroundColor3 = Color3.fromHSV(((now * 0.05) + seed) % 1, 0.7, 0.35)
			end
		end
	end
end)
