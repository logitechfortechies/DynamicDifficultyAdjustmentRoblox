--!nocheck
-- RoadMap (client, Tokoyo Death Highway) - Dec 22 2026: the MAP page of the field menu on the Highway.
-- The ward's street map means nothing out here, so this draws the road: this stretch (large, with how
-- far to the next rest stop), the whole way to Tokoyo, and the three rules of the run.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local Modules = RS:WaitForChild("HorrorGame"):WaitForChild("Modules")
local K = require(Modules:WaitForChild("MenuKit"))
local Cfg = require(Modules:WaitForChild("HighwayConfig"))
local C, text, frame = K.C, K.text, K.frame
local X = Enum.TextXAlignment

local M = {}
local function num(a) return tonumber(workspace:GetAttribute(a)) or 0 end
local NAMES = { ShimokawaPass = "YOMIKAWA PASS", AsahikawaIndustrial = "FREIGHT YARDS", TohokuAutumnGorge = "AUTUMN GORGE", SendaiStormViaduct = "STORM BRIDGE",
	KantoDeadSuburbs = "DEAD SUBURBS", ShutoBloodMoonRing = "BLOOD MOON RING", TokyoBayBarrierZero = "TOKOYO" }

function M.build(page)
	local S = {}
	local L, W = 150, 1620
	local box = frame(page, { Name = "Road", Position = UDim2.fromOffset(L, 136), Size = UDim2.fromOffset(W, 826), BackgroundColor3 = C.INK, BackgroundTransparency = 0.35, ZIndex = 2 })
	K.stroke(box, C.LINE, 0.8)
	local function kicker(t, y)
		frame(box, { Size = UDim2.fromOffset(4, 18), Position = UDim2.fromOffset(50, y + 3), BackgroundColor3 = C.ACCENT, ZIndex = 3 })
		return text(box, K.track(t), { font = K.oswald(Enum.FontWeight.Bold), size = 18, sz = UDim2.fromOffset(600, 24), pos = UDim2.fromOffset(66, y), z = 3 })
	end
	-- this stretch
	kicker("THIS STRETCH", 40)
	local x0, len = 90, W - 180
	local y1 = 200
	local toGo = text(box, "", { font = K.oswald(Enum.FontWeight.Bold), size = 46, x = X.Right, sz = UDim2.fromOffset(700, 56), pos = UDim2.fromOffset(W - 50, 30), anchor = Vector2.new(1, 0), z = 3 })
	local t1 = frame(box, { Size = UDim2.fromOffset(len, 10), Position = UDim2.fromOffset(x0, y1), BackgroundColor3 = C.FAINT, ZIndex = 3 })
	local f1 = frame(t1, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.BONE, ZIndex = 4 })
	local function stop(px)
		local s = frame(box, { Size = UDim2.fromOffset(18, 18), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(px, y1 + 5), Rotation = 45, BackgroundColor3 = C.PANEL, ZIndex = 5 })
		K.stroke(s, C.BONE, 0.1, 2)
		return s
	end
	stop(x0) stop(x0 + len)
	local aL = text(box, "", { font = K.oswald(), size = 20, color = C.SOFT, sz = UDim2.fromOffset(300, 26), pos = UDim2.fromOffset(x0 - 12, y1 + 26), z = 3 })
	local bL = text(box, "", { font = K.oswald(), size = 20, x = X.Right, sz = UDim2.fromOffset(300, 26), pos = UDim2.fromOffset(x0 + len + 12, y1 + 26), anchor = Vector2.new(1, 0), z = 3 })
	local me1 = frame(box, { Size = UDim2.fromOffset(6, 44), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x0, y1 + 5), BackgroundColor3 = C.ACCENT_HI, ZIndex = 6 })
	local me1L = text(me1, "YOU", { font = K.oswald(Enum.FontWeight.Bold), size = 18, x = X.Center, sz = UDim2.fromOffset(80, 22), pos = UDim2.new(0.5, 0, 0, -26), anchor = Vector2.new(0.5, 0), z = 6 })
	-- the whole road
	kicker("THE WHOLE ROAD", 320)
	local y2 = 430
	local goal = Cfg.BARRIER_ZERO_KM
	local t2 = frame(box, { Size = UDim2.fromOffset(len, 4), Position = UDim2.fromOffset(x0, y2), BackgroundColor3 = C.FAINT, ZIndex = 3 })
	local f2 = frame(t2, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.BONE, ZIndex = 4 })
	local from = 0
	for i, b in ipairs(Cfg.BIOMES) do
		local to = math.min(b.maxKm or goal, goal)
		if from < goal then
			local px = x0 + len * from / goal
			local w = len * (to - from) / goal
			frame(box, { Size = UDim2.fromOffset(2, 22), Position = UDim2.fromOffset(px, y2 - 9), BackgroundColor3 = C.LINE, BackgroundTransparency = 0.4, ZIndex = 3 })
			text(box, NAMES[b.id] or b.name, { font = K.oswald(), size = 15, color = C.SOFT, sz = UDim2.fromOffset(w - 6, 20), pos = UDim2.fromOffset(px + 4, y2 + 16), z = 3 })
			text(box, tostring(from), { size = 14, color = C.DIM, sz = UDim2.fromOffset(80, 18), pos = UDim2.fromOffset(px + 4, y2 - 28), z = 3 })
			from = to
		end
	end
	text(box, goal .. " KM", { size = 14, color = C.DIM, x = X.Right, sz = UDim2.fromOffset(80, 18), pos = UDim2.fromOffset(x0 + len, y2 - 28), anchor = Vector2.new(1, 0), z = 3 })
	local best = frame(box, { Size = UDim2.fromOffset(4, 22), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x0, y2 + 2), BackgroundColor3 = C.AMBER, ZIndex = 5 })
	local me2 = frame(box, { Size = UDim2.fromOffset(5, 32), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x0, y2 + 2), BackgroundColor3 = C.ACCENT_HI, ZIndex = 6 })
	-- numbers
	local function tile(i, name)
		local t = frame(box, { Size = UDim2.fromOffset(490, 104), Position = UDim2.fromOffset(50 + (i - 1) * 515, 520), BackgroundColor3 = C.PANEL, BackgroundTransparency = 0.3, ZIndex = 3 })
		K.stroke(t, C.LINE, 0.85)
		text(t, name, { size = 17, color = C.SOFT, sz = UDim2.fromOffset(260, 104), pos = UDim2.fromOffset(24, 0), z = 4 })
		return text(t, "", { font = K.oswald(Enum.FontWeight.Bold), size = 40, x = X.Right, sz = UDim2.fromOffset(260, 104), pos = UDim2.fromOffset(466, 0), anchor = Vector2.new(1, 0), z = 4 })
	end
	local worth, bestT, nightT = tile(1, "Loot is worth"), tile(2, "Your best run"), tile(3, "Night falls in")
	local nightName = nightT.Parent:FindFirstChildOfClass("TextLabel")
	-- the rules, for someone who opened this page to find out what to do
	for i, r in ipairs({ { "1", "Drive to Tokoyo", "The farther you get, the more it pays." }, { "2", "Stop and search", "You need fuel. They need you to stop." }, { "3", "Fly home", "Press P at a rest stop. Die, and you lose what you carry." } }) do
		local px = 50 + (i - 1) * 515
		text(box, r[1], { font = K.oswald(Enum.FontWeight.Bold), size = 54, color = C.ACCENT_HI, sz = UDim2.fromOffset(40, 60), pos = UDim2.fromOffset(px + 6, 672), z = 3 })
		text(box, r[2], { font = K.oswald(Enum.FontWeight.Bold), size = 26, sz = UDim2.fromOffset(420, 32), pos = UDim2.fromOffset(px + 56, 672), z = 3 })
		text(box, r[3], { size = 18, color = C.SOFT, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(410, 50), pos = UDim2.fromOffset(px + 56, 710), z = 3 })
	end
	function S.step()
		local km, leg = num("Highway_CurrentKm"), Cfg.WAYSTATION_KM
		local a = math.floor(km / leg) * leg
		local r = (km - a) / leg
		local inStop = workspace:GetAttribute("Highway_InWaystation") == true
		f1.Size = UDim2.fromScale(r, 1)
		me1.Position = UDim2.fromOffset(x0 + len * r, y1 + 5)
		aL.Text = a == 0 and "START" or ("REST STOP  \u{00B7}  %d KM"):format(a)
		bL.Text = (a + leg >= goal and "TOKOYO BRIDGE  \u{00B7}  %d KM" or "REST STOP  \u{00B7}  %d KM"):format(a + leg)
		toGo.Text = inStop and "YOU ARE AT A REST STOP" or ("%.1f KM TO GO"):format(a + leg - km)
		local whole = math.clamp(km / goal, 0, 1)
		f2.Size = UDim2.fromScale(whole, 1)
		me2.Position = UDim2.fromOffset(x0 + len * whole, y2 + 2)
		local b = math.max(tonumber(player:GetAttribute("BestHighwayKm")) or 0, km)
		best.Position = UDim2.fromOffset(x0 + len * math.clamp(b / goal, 0, 1), y2 + 2)
		worth.Text = ("\u{00D7}%.2f"):format(Cfg.lootMultiplier(km))
		bestT.Text = ("%.1f KM"):format(b)
		local phase, left = tostring(workspace:GetAttribute("Highway_TimePhase") or "Day"), math.max(0, math.floor(num("Highway_PhaseTimeLeft")))
		nightName.Text = phase == "Day" and "Night falls in" or (phase == "BloodMoon" and "Blood moon ends in" or "Sunrise in")
		nightT.Text = ("%d:%02d"):format(left // 60, left % 60)
		nightT.TextColor3 = phase == "BloodMoon" and C.RED or C.BONE
	end
	return S
end
return M
