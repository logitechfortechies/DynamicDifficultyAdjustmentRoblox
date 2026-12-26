--!nocheck
-- HighwayWrongClient (StarterPlayerScripts, Tokoyo Death Highway only, Dec 24 2026)
-- What only you see and think: your own body on the road, somebody who looks like you, your truck coming the other way, the
-- sun going out, and short thoughts on the screen (Alex: "remind the players that it is wrong, like you told yourself").
-- Scenes stand on the server (HighwayWrong) and leave marks: tags LoopTwin, LoopWatcher, LoopPassing, LoopThought.
local Players, RS, RunService, TS, CS, Lighting, Debris = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("TweenService"), game:GetService("CollectionService"), game:GetService("Lighting"), game:GetService("Debris")
local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local PlaceConfig = require(Modules:WaitForChild("PlaceConfig"))
if PlaceConfig.matchMode() ~= "Endless" and workspace:GetAttribute("PlaceMode") ~= "Endless" then return end
local Loop = require(Modules:WaitForChild("HighwayLoop"))
if not Loop.on() then return end
local MK = require(Modules:WaitForChild("MenuKit"))
local rem = HG:WaitForChild("Remotes"):WaitForChild("HighwayLoop", 60)
if not rem then return end
local player = Players.LocalPlayer
local rad = math.rad
local LEN = 240
local function loopN() return tonumber(workspace:GetAttribute("Loop_N")) or 1 end
local function root() local c = player.Character return c and c:FindFirstChild("HumanoidRootPart") end
local function snd(id, v, sp, at)
	local s = Instance.new("Sound")
	s.SoundId, s.Volume, s.PlaybackSpeed, s.RollOffMaxDistance = "rbxassetid://" .. id, v, sp or 1, 500
	s.Parent = at or workspace
	s:Play()
	Debris:AddItem(s, 10)
	return s
end

---------------------------------------------------------------------------
-- thoughts: one line low on the screen, typed, no box. A voice (phone, paper, a name on a stone) is red
---------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset, gui.DisplayOrder = "LoopThoughts", false, true, 60
gui.Parent = player:WaitForChild("PlayerGui")
local lab = Instance.new("TextLabel")
lab.Name, lab.AnchorPoint, lab.Position, lab.Size, lab.BackgroundTransparency = "Line", Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.73), UDim2.new(0.8, 0, 0, 44), 1
lab.FontFace, lab.TextSize, lab.TextColor3, lab.TextStrokeColor3, lab.TextWrapped = MK.typewriter(), 30, MK.C.BONE, Color3.new(0, 0, 0), true
lab.TextTransparency, lab.TextStrokeTransparency, lab.Text = 1, 1, ""
lab.Parent = gui
local function rescale() lab.TextSize = math.clamp(math.floor(workspace.CurrentCamera.ViewportSize.Y / 34), 18, 38) end
rescale()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
local queue, talking = {}, false
local function say(text, voice)
	if #queue > 2 then table.remove(queue, 1) end
	queue[#queue + 1] = { text, voice }
	if talking then return end
	talking = true
	task.spawn(function()
		while #queue > 0 do
			while _G.LOOP_WAKING do task.wait(0.2) end
			local q = table.remove(queue, 1)
			lab.TextColor3 = q[2] and MK.C.RED or MK.C.BONE
			lab.Text, lab.MaxVisibleGraphemes = q[1], 0
			lab.TextTransparency, lab.TextStrokeTransparency = 0, 0.45
			local n = utf8.len(q[1]) or #q[1]
			for i = 1, n do lab.MaxVisibleGraphemes = i task.wait(0.028) end
			local t0 = os.clock()
			local hold = 1.7 + n * 0.034
			while os.clock() - t0 < hold and not (#queue > 0 and os.clock() - t0 > hold * 0.6) do task.wait(0.05) end
			TS:Create(lab, TweenInfo.new(0.35), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			task.wait(0.4)
		end
		talking = false
	end)
end
_G.LoopThink = say

-- by place on the road: { chunk, what you think }
local ROAD = {
	[1] = {
		{ 3.12, "Poor man. ...I can't stop for him." }, { 5.05, "All the lights are on. Nobody is inside." }, { 6.05, "360 km. It said 360 before." }, { 7.05, "Wait. I just passed this." },
		{ 7.75, "...'Dead ahead'?" }, { 8.92, "Graves. ...That's MY grave." }, { 10.05, "361. The number is going UP." }, { 14.05, "4:44. My watch says 4:44 too." }, { 15.28, "Who painted that?" }, { 15.95, "The trees. They're upside down." }, { 17.3, "It was just... hanging there." },
		{ 18.96, "The same taxi. Again. And he's standing up." }, { 22.05, "Why is MY name on that sign?" }, { 22.9, "Why are they all looking at me?" }, { 24.6, "A phone is ringing. Out here?" },
		{ 27.12, "The sun went out." }, { 28.32, "...It's back. Did I blink?" }, { 29.0, "The trees are leaning in. To see me." }, { 31.78, "No. No, no. This is where I woke up." }, { 32.3, "I drove straight. I never turned." }, { 34.05, "360 km. Again. And the sky..." }, { 35.0, "That tree is a hundred years old. The bus isn't." },
		{ 36.85, "Somebody left a newspaper here." }, { 38.78, "He's in the middle of the road!" }, { 39.3, "He was dead. I saw him dead." }, { 40.1, "Even the lamps bend down to look." }, { 42.7, "These are all my truck. Every one of them." }, { 47.3, "I did this already?" },
		{ 48.1, "The ash is falling up." }, { 49.05, "Nothing else moves. Not even the cars." }, { 50.9, "An open grave. It has my name on it." }, { 53.12, "Dark again. In the middle of the day." }, { 57.75, "...All of them were me." }, { 55.75, "'Dead ahead'. Again." }, { 58.3, "I have to turn around." },
		{ 59.4, "Why can't I turn around?" }, { 62.4, "I know this tunnel. This is where I came out." },
	},
	[2] = { { 0.6, "The same smoke. The same wrecks. I've been here." }, { 3.1, "There was a taxi here last time." }, { 12.8, "The gas station. Kenta knew my name." } },
}
-- the first minutes, while you put the truck together
local START = { { 3, "My head... Where is everybody?" }, { 26, "No birds. No wind. Nothing." }, { 55, "How long was I lying there?" }, { 100, "It's too quiet." } }
local done = {}

---------------------------------------------------------------------------
-- yourself
---------------------------------------------------------------------------
local folder = Instance.new("Folder")
folder.Name, folder.Parent = "LoopTwins", workspace
local lastBlink
local function copyMe()
	local c = player.Character
	if not c or not c:FindFirstChild("HumanoidRootPart") then return end
	local was = c.Archivable
	c.Archivable = true
	local m = c:Clone()
	c.Archivable = was
	if not m then return end
	for k in pairs(m:GetAttributes()) do m:SetAttribute(k, nil) end
	for _, ch in ipairs(m:GetChildren()) do if ch:IsA("Model") or ch:IsA("Tool") or ch:IsA("Folder") then ch:Destroy() end end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("LayerCollector") or d:IsA("Sound") or d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("ForceField") or d:IsA("Highlight") or d:IsA("ProximityPrompt") or d:IsA("Trail") or d:IsA("Beam") then d:Destroy()
		elseif d:IsA("BasePart") then d.CanCollide, d.CanQuery, d.CanTouch, d.Anchored, d.LocalTransparencyModifier = false, false, false, false, 0
			if d:GetAttribute("_TLNWeaponModel") then d:Destroy() end
		end
	end
	for _, t in ipairs(CS:GetTags(m)) do CS:RemoveTag(m, t) end
	local h, r = m:FindFirstChildOfClass("Humanoid"), m:FindFirstChild("HumanoidRootPart")
	if not h or not r then m:Destroy() return end
	h.DisplayDistanceType, h.HealthDisplayType = Enum.HumanoidDisplayDistanceType.None, Enum.HumanoidHealthDisplayType.AlwaysOff
	h.EvaluateStateMachine = false
	r.Anchored = true
	m.Name = "Twin"
	m.PrimaryPart = r
	return m, r
end
local A = CFrame.Angles
local POSE = {
	lie = { LeftShoulder = A(rad(-14), 0, rad(-38)), RightShoulder = A(rad(20), 0, rad(24)), LeftElbow = A(rad(35), 0, 0), RightKnee = A(rad(-38), 0, 0), RightHip = A(rad(22), 0, rad(8)), LeftHip = A(0, 0, rad(-9)), Neck = A(0, rad(38), rad(8)) },
	stand = { Neck = A(rad(-6), 0, rad(13)), LeftShoulder = A(0, 0, rad(-4)), RightShoulder = A(0, 0, rad(4)) },
	scare = { Neck = A(rad(-16), 0, rad(62)), LeftShoulder = A(rad(70), 0, rad(-16)), RightShoulder = A(rad(84), 0, rad(14)) },
	sit = { LeftHip = A(rad(88), 0, 0), RightHip = A(rad(88), 0, 0), LeftKnee = A(rad(-80), 0, 0), RightKnee = A(rad(-80), 0, 0), LeftShoulder = A(rad(62), 0, 0), RightShoulder = A(rad(62), 0, 0), Neck = A(0, rad(-58), 0) },
}
local function pose(m, k)
	for _, j in ipairs(m:GetDescendants()) do
		local a = POSE[k] and POSE[k][j.Name]
		if a and j:IsA("Motor6D") then j.C0 = j.C0 * a elseif a and j:IsA("AnimationConstraint") then j.Transform = a end
	end
end
local twins, watchers, passing, marks = {}, {}, {}, {}
local function onTwin(p)
	if not p:IsDescendantOf(workspace) or twins[p] then return end
	twins[p] = { at = p.CFrame, pose = p:GetAttribute("Pose") or "stand", gone = p:GetAttribute("Gone"), say = p:GetAttribute("Say") }
end
local function offTwin(p) local t = twins[p] if t then if t.model then t.model:Destroy() end twins[p] = nil end end
CS:GetInstanceAddedSignal("LoopTwin"):Connect(onTwin)
CS:GetInstanceRemovedSignal("LoopTwin"):Connect(offTwin)
CS:GetInstanceAddedSignal("LoopWatcher"):Connect(function(m) watchers[m] = true end)
CS:GetInstanceRemovedSignal("LoopWatcher"):Connect(function(m) watchers[m] = nil end)
CS:GetInstanceAddedSignal("LoopPassing"):Connect(function(p) passing[p] = true end)
CS:GetInstanceRemovedSignal("LoopPassing"):Connect(function(p) passing[p] = nil end)
CS:GetInstanceAddedSignal("LoopThought"):Connect(function(p) marks[p] = true end)
CS:GetInstanceRemovedSignal("LoopThought"):Connect(function(p) marks[p] = nil end)
local function face(i) i.Image = ("rbxthumb://type=AvatarHeadShot&id=%d&w=420&h=420"):format(math.max(1, player.UserId)) end
CS:GetInstanceAddedSignal("LoopFace"):Connect(face)
for _, i in ipairs(CS:GetTagged("LoopFace")) do face(i) end
for _, p in ipairs(CS:GetTagged("LoopTwin")) do onTwin(p) end
for _, m in ipairs(CS:GetTagged("LoopWatcher")) do watchers[m] = true end
for _, p in ipairs(CS:GetTagged("LoopPassing")) do passing[p] = true end
for _, p in ipairs(CS:GetTagged("LoopThought")) do marks[p] = true end

local function blink() -- the picture is gone for a moment
	local f = Instance.new("Frame")
	f.Size, f.BackgroundColor3, f.BorderSizePixel, f.ZIndex = UDim2.fromScale(1, 1), Color3.new(0, 0, 0), 0, 0
	f.Parent = gui
	snd(9119588288, 0.4, 0.8)
	task.delay(0.09, function() f.BackgroundTransparency = 0.6 task.wait(0.05) f.BackgroundTransparency = 0 task.wait(0.07) f:Destroy() end)
end

-- your truck, in the other lane, with you behind the wheel
local function pass(mark)
	local src = HG:FindFirstChild("Vehicles") and HG.Vehicles:FindFirstChild("TLN_HMV")
	if not src then return end
	local m = src:Clone()
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("Constraint") or d:IsA("ProximityPrompt") or d:IsA("Sound") then d:Destroy()
		elseif d:IsA("BasePart") then d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch = true, false, false, false
		elseif d:IsA("SpotLight") then d.Enabled = true end
	end
	m.Name = "LoopGhostTruck"
	m.Parent = folder
	local seat = m:FindFirstChildWhichIsA("VehicleSeat", true) or m:FindFirstChildWhichIsA("Seat", true)
	local me, mr = copyMe()
	if me and seat then
		pose(me, "sit")
		me:PivotTo(seat.CFrame * CFrame.new(0, 1.55, 0))
		me.Parent = m
		mr.Anchored = false
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1, w.Parent = seat, mr, seat
	elseif me then me:Destroy() end
	local z = mark.Position.Z - 380
	local x, y = mark.Position.X, 0
	local lay = CFrame.lookAt(Vector3.new(x, 0, z), Vector3.new(x, 0, z + 10))
	m:PivotTo(lay)
	y = mark.Position.Y - 0.1
	local body = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
	local eng = snd(81438820552783, 1.2, 1.25, body)
	eng.Looped, eng.RollOffMinDistance = true, 24
	local honked = false
	local con
	con = RunService.RenderStepped:Connect(function(dt)
		local r = root()
		z += 118 * dt
		if not m.Parent or not r or z > r.Position.Z + 260 or z > mark.Position.Z + 700 then con:Disconnect() m:Destroy() return end
		m:PivotTo(CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(x, y, z + 10)))
		if not honked and r.Position.Z - z < 150 then honked = true snd(9114075901, 1.3, 0.94, body) end
		if honked and z > r.Position.Z + 14 and not done.pass then done.pass = true say("That was MY truck.") say("I was driving it. I looked at me.") end
	end)
end

---------------------------------------------------------------------------
-- the sun goes out, the sky turns red, ash rises. Only on your screen, by place on the road
---------------------------------------------------------------------------
local V3 = Color3.fromRGB
local SKY = {
	dark = { speed = 9, light = { Brightness = 0.6, Ambient = V3(26, 27, 34), OutdoorAmbient = V3(38, 40, 52), ExposureCompensation = 0, EnvironmentDiffuseScale = 0.15, EnvironmentSpecularScale = 0.2 },
		air = { Color = V3(40, 43, 54), Decay = V3(16, 17, 22), Density = 0.40, Haze = 1.6, Glare = 0 }, cloud = V3(10, 10, 13), clock = 0.3 },
	red = { speed = 0.55, light = { Brightness = 1.5, Ambient = V3(74, 30, 26), OutdoorAmbient = V3(120, 48, 40), ExposureCompensation = -0.05 },
		air = { Color = V3(126, 30, 22), Decay = V3(74, 12, 9), Density = 0.42, Haze = 2.4, Glare = 0 }, cloud = V3(96, 20, 16) },
}
local ZONES = { [1] = { { 27.0, 28.25, "dark" }, { 33.4, 37.6, "red" }, { 53.0, 58.25, "dark" } } }
local ASH = { [1] = { 47.6, 51 } }
local mode, kept, blendA, air, cloud
local function mix(a, b, t) return typeof(a) == "Color3" and a:Lerp(b, t) or a + (b - a) * t end
local function letGo()
	if not kept then return end
	for k, v in pairs(kept.light) do Lighting[k] = v end
	if air and air.Parent then for k, v in pairs(kept.air) do air[k] = v end end
	if cloud and cloud.Parent then cloud.Color = kept.cloud end
	kept, mode, blendA = nil, nil, nil
end
local function sky(k)
	if k == mode then return end
	if kept then letGo() end
	if not k then snd(79476956608476, 0.5, 1.3) return end
	local p = SKY[k]
	mode, blendA, kept = k, 0, { light = {}, air = {} }
	for q in pairs(p.light) do kept.light[q] = Lighting[q] end
	if p.clock then kept.light.ClockTime = Lighting.ClockTime end
	air = Lighting:FindFirstChildOfClass("Atmosphere")
	if air then for q in pairs(p.air) do kept.air[q] = air[q] end end
	cloud = workspace.Terrain:FindFirstChildOfClass("Clouds")
	kept.cloud = cloud and cloud.Color
	snd(79476956608476, k == "dark" and 1.1 or 0.7, k == "dark" and 0.7 or 0.5)
end
RunService:BindToRenderStep("LoopSky", Enum.RenderPriority.Last.Value, function(dt)
	if not kept or not mode then return end
	local p = SKY[mode]
	blendA = math.min(1, blendA + dt * p.speed)
	for k, v in pairs(p.light) do Lighting[k] = mix(kept.light[k], v, blendA) end
	if p.clock then Lighting.ClockTime = p.clock end
	if air and air.Parent then for k, v in pairs(p.air) do air[k] = mix(kept.air[k], v, blendA) end end
	if cloud and cloud.Parent and kept.cloud then cloud.Color = kept.cloud:Lerp(p.cloud, blendA) end
end)
-- ash that falls up, around the camera
local ashPart = Instance.new("Part")
ashPart.Name, ashPart.Anchored, ashPart.CanCollide, ashPart.CanQuery, ashPart.CanTouch, ashPart.Transparency, ashPart.Size = "LoopAsh", true, false, false, false, 1, Vector3.new(110, 1, 110)
ashPart.Parent = folder
local ash = Instance.new("ParticleEmitter")
ash.Texture, ash.Rate, ash.Lifetime, ash.Speed, ash.SpreadAngle, ash.EmissionDirection, ash.Enabled = "rbxasset://textures/particles/smoke_main.dds", 170, NumberRange.new(4, 6), NumberRange.new(7, 13), Vector2.new(7, 7), Enum.NormalId.Top, false
ash.Size, ash.Color, ash.LightInfluence = NumberSequence.new(0.22, 0.32), ColorSequence.new(V3(38, 36, 35)), 1
ash.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, 0.1), NumberSequenceKeypoint.new(0.85, 0.2), NumberSequenceKeypoint.new(1, 1) })
ash.Rotation, ash.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-90, 90)
ash.Parent = ashPart

-- once, in the dark: you, right in front of the glass
local scares = {}
CS:GetInstanceAddedSignal("LoopScare"):Connect(function(p) scares[p] = true end)
CS:GetInstanceRemovedSignal("LoopScare"):Connect(function(p) scares[p] = nil end)
for _, p in ipairs(CS:GetTagged("LoopScare")) do scares[p] = true end
local function jump()
	local m, q = copyMe()
	if not m then return end
	pose(m, "scare")
	for _, d in ipairs(m:GetDescendants()) do if d:IsA("BasePart") then d.CastShadow = false end end
	local hl = Instance.new("Highlight") -- dead: grey and dark, not a copy of the lobby avatar
	hl.FillColor, hl.FillTransparency, hl.OutlineTransparency, hl.DepthMode = Color3.fromRGB(16, 8, 10), 0.36, 1, Enum.HighlightDepthMode.Occluded
	hl.Parent = m
	m.Parent = folder
	local l = Instance.new("PointLight") -- from below
	l.Color, l.Range, l.Brightness, l.Shadows = Color3.fromRGB(214, 206, 190), 5, 2.4, false
	l.Parent = m:FindFirstChild("LowerTorso") or m:FindFirstChild("Torso") or q
	snd(9116878215, 2.2, 1.5) snd(9114617899, 1.8, 0.75) snd(9119588288, 1.2, 0.6)
	local t0 = os.clock()
	local con
	con = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		local cam = workspace.CurrentCamera
		if t > 0.62 or not m.Parent then con:Disconnect() m:Destroy() blink() return end
		local d = 4.6 - math.min(1, t / 0.13) * 2.3
		local at = cam.CFrame * CFrame.new(math.sin(t * 90) * 0.05, -1.45 + math.cos(t * 77) * 0.04, -d)
		q.CFrame = CFrame.lookAt(at.Position, at.Position - cam.CFrame.LookVector, cam.CFrame.UpVector)
	end)
end
_G.LoopJump = jump

---------------------------------------------------------------------------
rem.OnClientEvent:Connect(function(what, d)
	d = type(d) == "table" and d or {}
	if what == "think" then say(tostring(d.text))
	elseif what == "voice" then say(tostring(d.text), true)
	elseif what == "fade" or what == "end" then letGo() ash.Enabled = false table.clear(queue)
	elseif what == "wake" then
		table.clear(done)
		if d.n == 1 and not d.late then
			local t0 = os.clock()
			task.spawn(function()
				while _G.LOOP_WAKING or os.clock() - t0 < 3 do task.wait(0.2) end
				t0 = os.clock()
				for _, s in ipairs(START) do
					while os.clock() - t0 < s[1] do task.wait(0.3) end
					local r = root()
					if loopN() ~= 1 or not r or math.abs(r.Position.Z) > 170 then return end
					say(s[2])
				end
			end)
		end
	elseif what == "fx" and typeof(d.pos) == "Vector3" then
		if d.kind == "blink" then blink()
		elseif d.kind == "crash" then
			task.wait(0.36)
			local p = Instance.new("Part")
			p.Anchored, p.CanCollide, p.CanQuery, p.Transparency, p.Size, p.Position, p.Parent = true, false, false, 1, Vector3.one, d.pos + Vector3.new(0, 1, 0), workspace
			Debris:AddItem(p, 6)
			local s = snd(9116546326, 2, 0.8, p)
			s.RollOffMinDistance = 40
			snd(9114617899, 1.2, 1, p).RollOffMinDistance = 30
			local e = Instance.new("ParticleEmitter")
			e.Texture, e.Rate, e.Lifetime, e.Speed, e.SpreadAngle, e.Drag = "rbxasset://textures/particles/smoke_main.dds", 0, NumberRange.new(1, 2.4), NumberRange.new(14, 32), Vector2.new(80, 80), 3
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.5), NumberSequenceKeypoint.new(1, 11) })
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
			e.Color, e.LightInfluence, e.EmissionDirection = ColorSequence.new(Color3.fromRGB(120, 112, 100)), 1, Enum.NormalId.Top
			e.Parent = p
			e:Emit(34)
		end
	end
end)

local lastZ
local slow = 0
RunService.Heartbeat:Connect(function(dt)
	local r = root()
	if not r then return end
	local pos = r.Position
	local n = loopN()
	-- who looks at you turns with you
	for m in pairs(watchers) do
		local q = m.Parent and m:FindFirstChild("HumanoidRootPart")
		if q then
			local to = Vector3.new(pos.X - q.Position.X, 0, pos.Z - q.Position.Z)
			if to.Magnitude < 230 and to.Magnitude > 2 then q.CFrame = q.CFrame:Lerp(CFrame.lookAt(q.Position, q.Position + to), math.min(1, dt * 5)) end
		end
	end
	slow += dt
	if slow < 0.1 then return end
	slow = 0
	local i = -pos.Z / LEN
	for p, t in pairs(twins) do
		local d = (t.at.Position - pos).Magnitude
		if not t.model and not t.over and d < 380 then
			local m, q = copyMe()
			if m then
				pose(m, t.pose)
				q.CFrame = t.pose == "lie" and t.at * CFrame.Angles(rad(90), 0, 0) or t.at
				m.Parent = folder
				t.model, t.root = m, q
			end
		elseif t.model then
			if t.gone and d < t.gone then
				t.over = true
				t.model:Destroy()
				t.model = nil
				if not (lastBlink and os.clock() - lastBlink < 1) then lastBlink = os.clock() blink() end
				if t.say then say(t.say) end
			elseif t.pose == "stand" and t.gone and t.gone > 30 then
				t.root.CFrame = CFrame.lookAt(t.at.Position, Vector3.new(pos.X, t.at.Position.Y, pos.Z))
			end
		end
	end
	for p in pairs(passing) do
		if p.Parent and not done.passing and pos.Z - p.Position.Z < 60 and pos.Z - p.Position.Z > -120 then done.passing = true task.spawn(pass, p) end
	end
	for p in pairs(scares) do
		if p.Parent and not done.scare and pos.Z < p.Position.Z and pos.Z > p.Position.Z - 60 then done.scare = true task.spawn(jump) end
	end
	for p in pairs(marks) do
		if p.Parent and (p.Position - pos).Magnitude < (p:GetAttribute("Range") or 30) and not _G.LOOP_WAKING then marks[p] = nil say(p:GetAttribute("Text") or "") end
	end
	-- the road
	local want
	for _, z in ipairs(ZONES[n] or {}) do if i >= z[1] and i < z[2] then want = z[3] end end
	if workspace:GetAttribute("Loop_Busy") then want = nil end
	sky(want)
	local az = ASH[n]
	ash.Enabled = az ~= nil and i >= az[1] and i < az[2]
	if ash.Enabled then ashPart.CFrame = CFrame.new(workspace.CurrentCamera.CFrame.Position + workspace.CurrentCamera.CFrame.LookVector * 34 - Vector3.new(0, 9, 0)) end
	if lastZ and not workspace:GetAttribute("Loop_Busy") and lastZ - pos.Z < 90 then
		for k, t in ipairs(ROAD[n] or {}) do
			local z = -t[1] * LEN
			if pos.Z <= z and lastZ > z and not done[k] then done[k] = true say(t[2]) end
		end
	end
	lastZ = pos.Z
end)
