--!nocheck
-- Prompt (ReplicatedStorage.HorrorGame.Modules, client, Jan 2 2027): the big line in the middle of the screen. One look for every mode and every place
-- (Alex: "make sure that message prompts style UI design is similar to everyone"): the WAR, the SWARM, the Director of the Ward and of the Highway.
--   Prompt.say("THE PLACE IS OURS", "One line about it.", "good" | "bad" | "plain" | Color3, seconds)      a new line takes the place of the old one
--   Prompt.queue(...)   the same, but it waits until the line before it is gone
local Players, RS, TS = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("TweenService")
local MK = require(RS:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("MenuKit"))
local P = {}
P.TONE = { good = MK.C.AMBER, bad = Color3.fromRGB(255, 66, 46), plain = MK.C.BONE }
local gui, banner, under, strokes
local token, free, line = 0, 0, {}
local function build()
	if gui and gui.Parent then return end
	local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = MK.new("ScreenGui", { Name = "Prompts", ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 46, Parent = pg })
	local root = MK.frame(gui, { Size = UDim2.fromOffset(1920, 1080), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), BackgroundTransparency = 1 })
	local sc = MK.new("UIScale", { Parent = root })
	local cam = workspace.CurrentCamera
	local function fit() sc.Scale = math.min(cam.ViewportSize.X / 1920, cam.ViewportSize.Y / 1080) end
	fit() cam:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	banner = MK.text(root, "", { font = MK.oswald(Enum.FontWeight.Bold), size = 46, x = Enum.TextXAlignment.Center, sz = UDim2.fromOffset(1500, 64), pos = UDim2.new(0.5, 0, 0, 236), anchor = Vector2.new(0.5, 0.5) })
	under = MK.text(root, "", { font = MK.typewriter(), size = 24, color = MK.C.SOFT, x = Enum.TextXAlignment.Center, sz = UDim2.fromOffset(1500, 30), pos = UDim2.new(0.5, 0, 0, 286), anchor = Vector2.new(0.5, 0.5) })
	strokes = {}
	for _, t in ipairs({ banner, under }) do t.Visible = false strokes[t] = MK.new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.35, Thickness = 1.5, Parent = t }) end
end
local function fade(to, sec)
	for _, t in ipairs({ banner, under }) do
		TS:Create(t, TweenInfo.new(sec), { TextTransparency = to }):Play()
		TS:Create(strokes[t], TweenInfo.new(sec), { Transparency = to == 0 and 0.35 or 1 }):Play()
	end
end
function P.say(a, b, tone, sec)
	build()
	token += 1
	local me = token
	sec = sec or 3
	banner.Text, banner.TextColor3, banner.Visible = MK.track(tostring(a):upper()), typeof(tone) == "Color3" and tone or P.TONE[tone or "plain"] or P.TONE.plain, true
	under.Text, under.Visible = b or "", b ~= nil and b ~= ""
	banner.TextTransparency, under.TextTransparency = 1, 1
	fade(0, 0.14)
	free = os.clock() + sec
	task.delay(sec, function() if token == me then fade(1, 0.3) task.wait(0.32) if token == me then banner.Visible, under.Visible = false, false end end end)
end
function P.queue(a, b, tone, sec)
	table.insert(line, { a, b, tone, sec })
	if #line > 4 then table.remove(line, 1) end
	if P.busy then return end
	P.busy = true
	task.spawn(function()
		while #line > 0 do
			while os.clock() < free + 0.25 or _G.MENU_OPEN == true do task.wait(0.15) end
			local x = table.remove(line, 1)
			if x then P.say(x[1], x[2], x[3], x[4]) end
		end
		P.busy = nil
	end)
end
return P
