--!nocheck
-- HighwayWrong (ServerStorage, Dec 24 2026): the first run of the Highway, where nothing is right.
-- Alex: players must feel LOTS of things are wrong the first time, very obviously. The loop number stays hidden.
-- One scene every few seconds of road. HighwayStage asks W.PLACE / W.CLEAR when it lays a chunk and calls W.build; what you
-- see of yourself (the bodies, the double, the truck that comes the other way) and what you think is drawn by
-- HighwayWrongClient on every player's own screen, so it costs the server nothing. Scenes go away with their chunk.
local Players, RS, SS, CS, TS = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("ServerStorage"), game:GetService("CollectionService"), game:GetService("TweenService")
local HG = RS:WaitForChild("HorrorGame")
local Cfg = require(HG.Modules:WaitForChild("HighwayConfig"))
local W = {}
local S, C -- HighwayStage and its tools
local G = Cfg.GROUND_Y
local EDGE = Cfg.ROAD_WIDTH * 0.5 + Cfg.SHOULDER_WIDTH
local rgb, rad = Color3.fromRGB, math.rad
W.PLATE = "03-4404"
W.CLOCK = "4:44"

function W.use(stage, tools) S, C = stage, tools end
function W.on() return S ~= nil and S.n == 1 end

-- places of their own beside the road (HighwayStage.custom), and chunks where nothing else may stand
W.PLACE = { [9] = "Graves", [25] = "Phone", [37] = "Papers", [51] = "Graves" }
W.CLEAR = { [1] = true, [3] = true, [5] = true, [7] = true, [11] = true, [15] = true, [17] = true, [19] = true, [23] = true, [27] = true, [29] = true, [31] = true, [32] = true, [33] = true, [35] = true, [39] = true, [41] = true, [43] = true, [47] = true, [49] = true, [53] = true, [55] = true, [57] = true }

-- the big signs over the road (every fourth chunk). %s = one of the players
W.SIGNS = {
	[2] = { "常世 TOKOYO   360 km", "トンネル TUNNEL   20 km" }, [6] = { "常世 TOKOYO   360 km", "トンネル TUNNEL   20 km" },
	[10] = { "常世 TOKOYO   361 km", "トンネル TUNNEL   21 km" }, [14] = { "時刻 TIME   4:44", "4:44   4:44   4:44" },
	[18] = { "常世 TOKOYO   444 km", "TURN AROUND" }, [22] = { "%s   0 km", "常世 TOKOYO   ??? km" },
	[26] = { "常世 TOKOYO   4444 km", "YOU WERE HERE" }, [30] = { "引き返せ", "TURN AROUND" }, [34] = { "常世 TOKOYO   360 km", "AGAIN" },
	[38] = { "帰れない", "THERE IS NO WAY HOME" }, [42] = { "%s   1 km", "%s   1 km" }, [46] = { "時刻 TIME   4:44", "STILL 4:44" },
	[50] = { "%s   0 km", "KEEP DRIVING" }, [54] = { "引き返せ", "TURN AROUND" }, [58] = { "トンネル TUNNEL 7", "DO NOT GO IN" }, [62] = { "おかえり", "WELCOME BACK" },
}
local function names()
	local l = {}
	for _, p in ipairs(Players:GetPlayers()) do l[#l + 1] = string.upper(p.DisplayName) end
	return l
end
function W.sign(idx)
	local s = W.SIGNS[idx]
	if not s then return end
	local l = names()
	local n = l[1 + (idx // 4) % math.max(1, #l)] or "YOU"
	return (s[1]:gsub("%%s", function() return n end)), (s[2]:gsub("%%s", function() return n end))
end

---------------------------------------------------------------------------
-- tools
---------------------------------------------------------------------------
local function spot(parent, cf, name, size)
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency, p.Size, p.CFrame = name or "Spot", true, false, false, false, 1, size or Vector3.one, cf
	p.Parent = parent
	return p
end
-- you: every player sees themselves here. pose = lie, stand, sit, back; gone = studs at which it is not there any more
local function twin(parent, cf, pose, gone, say)
	local p = spot(parent, cf, "Twin")
	p:SetAttribute("Pose", pose or "stand")
	if gone then p:SetAttribute("Gone", gone) end
	if say then p:SetAttribute("Say", say) end
	CS:AddTag(p, "LoopTwin")
	return p
end
-- a sound that hangs in the world while the chunk is there
local function sound(part, id, vol, speed, far, looped)
	local s = Instance.new("Sound")
	s.SoundId, s.Volume, s.PlaybackSpeed, s.Looped = "rbxassetid://" .. id, vol, speed or 1, looped == true
	s.RollOffMode, s.RollOffMinDistance, s.RollOffMaxDistance = Enum.RollOffMode.InverseTapered, 14, far or 260
	s.Parent = part
	return s
end
-- one word on every screen that is close: what you think, or a voice
local function think(pos, r, text, voice)
	for _, p in ipairs(Players:GetPlayers()) do
		local q = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if q and S.remote and (q.Position - pos).Magnitude < r then S.remote:FireClient(p, voice and "voice" or "think", { text = text }) end
	end
end
local function whenNear(chunk, pos, r, f)
	task.spawn(function()
		while chunk.Parent and not S.near(pos, r) do task.wait(0.25) end
		if chunk.Parent then f(S.near(pos, r)) end
	end)
end
local function radio(chunk, pos, r, text, tone)
	whenNear(chunk, pos, r, function()
		local e = HG.Remotes:FindFirstChild("OverseerBroadcast")
		if e then e:FireAllClients({ speaker = "SIGNAL 121.5 \u{00B7} DASHBOARD", text = text, tone = tone or "ominous", duration = 6 }) end
	end)
end
local function put(name, x, z, yaw, chunk, scale, y) return C.groundPlace(name, x, (y or 0) + G, z, yaw or 0, chunk, scale) end
-- your truck's number plate on a wreck
local function plate(m)
	if not m then return end
	local src = HG:FindFirstChild("Vehicles") and HG.Vehicles:FindFirstChild("TLN_HMV")
	if not src then return end
	local from = src:GetPivot()
	for _, g in ipairs(src:GetDescendants()) do
		if g:IsA("TextLabel") and g.Text == W.PLATE then
			local part = g:FindFirstAncestorWhichIsA("BasePart")
			if part then
				local c = part:Clone()
				for _, d in ipairs(c:GetDescendants()) do if d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("Constraint") then d:Destroy() end end
				c.Anchored, c.CanCollide = true, false
				local bb, sz = m:GetBoundingBox()
				local fb, fs = src:GetBoundingBox()
				local rel = fb:ToObjectSpace(part.CFrame)
				c.CFrame = bb * CFrame.new(rel.X * sz.X / fs.X, rel.Y - (fs.Y - sz.Y) / 2 * 0.2, rel.Z * sz.Z / fs.Z) * rel.Rotation
				c.Parent = m
			end
		end
	end
end
-- words on the road, painted like the real ones: long letters you read while driving over them
local function paint(chunk, z, text, w, len)
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Transparency = "RoadPaint", true, false, false, false, false, 1
	p.Size = Vector3.new(len or 46, 0.05, w or 44)
	p.CFrame = CFrame.new(0, G + 0.09, z) * CFrame.Angles(0, rad(-90), 0) -- readable for who drives towards Tokoyo
	local g = Instance.new("SurfaceGui")
	g.Face, g.SizingMode, g.CanvasSize, g.LightInfluence, g.MaxDistance = Enum.NormalId.Top, Enum.SurfaceGuiSizingMode.FixedSize, Vector2.new(640, 210), 1, 500
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency, l.Size, l.TextScaled, l.TextColor3, l.TextTransparency = 1, UDim2.fromScale(1, 1), true, rgb(196, 193, 184), 0.12
	l.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
	l.Text = text
	l.Parent = g
	g.Parent = p
	p.Parent = chunk
end
local function painted(chunk, zc, words)
	for i, w in ipairs(words) do paint(chunk, zc + 80 - (i - 1) * 62, w) end
end

---------------------------------------------------------------------------
-- the same crash, again and again: same taxi, same umbrella, same man. Every time he is a little less dead
---------------------------------------------------------------------------
local function crash(chunk, zc, k)
	local x = 21
	local car = put("HK_Sedan", x, zc, rad(34), chunk)
	C.POI.tint(car, { CarPaint = rgb(182, 128, 30) })
	put("HK_GuardRailBent", 36, zc - 9, rad(82), chunk)
	put("AK_Cone", 8, zc + 13, 0.4, chunk) put("AK_Cone", 3, zc + 8, 1.9, chunk)
	S.smoke(chunk, Vector3.new(x + 5, G + 3.6, zc - 7))
	local umb = C.POI.findTemplate("WR_Umb")
	if umb then
		umb = umb:Clone()
		umb:PivotTo(CFrame.new(k == 4 and 0 or 5, G + 2.35, zc + (k == 4 and -12 or 1)) * CFrame.Angles(rad(112), 0.5, 0))
		umb.Parent = chunk
	end
	if k <= 2 then
		S.person(chunk, "R15_Cook", CFrame.new(11, G, zc + 4) * CFrame.Angles(0, rad(k == 1 and 70 or 96), 0), true)
	elseif k == 3 then
		local m = S.person(chunk, "R15_Cook", CFrame.lookAt(Vector3.new(12, G, zc + 4), Vector3.new(6, G, zc + 60)))
		CS:AddTag(m, "LoopWatcher")
	else
		local at = Vector3.new(-3, G, zc + 2)
		local m = S.person(chunk, "R15_Cook", CFrame.lookAt(at, at + Vector3.new(0, 0, 50)))
		CS:AddTag(m, "LoopWatcher")
		whenNear(chunk, at, 62, function() m:Destroy() end)
	end
end

---------------------------------------------------------------------------
-- a car that never finished its crash. It hangs there until somebody comes
---------------------------------------------------------------------------
local function frozen(chunk, zc, falls)
	local set = {}
	local function hang(name, x, y, z, a, b, c, paint_)
		local t = C.POI.findTemplate(name)
		if not t then return end
		local m = t:Clone()
		for _, d in ipairs(m:GetDescendants()) do if d:IsA("BasePart") then d.Anchored, d.CanCollide = true, false end end
		if paint_ then C.POI.tint(m, { CarPaint = paint_ }) end
		m:PivotTo(CFrame.new(x, G + y, zc + z) * CFrame.Angles(rad(a), rad(b), rad(c)))
		m.Parent = chunk
		set[#set + 1] = m
		return m
	end
	if falls then
		hang("HK_Sedan", -4, 12, 0, -28, 24, 38, rgb(92, 34, 30))
		hang("HK_GuardRailBent", -17, 9, 5, 30, 60, 50) hang("AK_Cone", 6, 15, 9, 70, 0, 40) hang("AK_Cone", 11, 8, 2, 150, 30, 10)
		hang("Loot_Duffel", 3, 18, -5, 40, 80, 120) hang("LK_Pallet", -11, 17, -8, 60, 20, 70)
		local pos = Vector3.new(-4, G, zc)
		local hum = sound(spot(chunk, CFrame.new(pos + Vector3.new(0, 10, 0)), "Hum"), 9119588288, 0.35, 0.55, 220, true)
		whenNear(chunk, pos, 200, function() hum:Play() end)
		whenNear(chunk, pos, 78, function()
			hum:Stop()
			if S.remote then S.remote:FireAllClients("fx", { kind = "crash", pos = pos }) end
			for _, m in ipairs(set) do
				local v = Instance.new("CFrameValue")
				local cf, box, sz = m:GetPivot(), m:GetBoundingBox()
				v.Value = cf
				v.Changed:Connect(function(c) if m.Parent then m:PivotTo(c) end end)
				local big = m.Name == "HK_Sedan"
				local tpl = C.POI.findTemplate(m.Name)
				local high = tpl and tpl:GetExtentsSize().Y or 2
				local lay = CFrame.new(cf.X * 1.35, G + (big and high * 0.96 or (cf.Y - box.Position.Y) + math.min(sz.Y, sz.X, sz.Z) / 2), cf.Z - 7) * CFrame.Angles(0, select(2, cf:ToOrientation()) + 0.5, big and math.pi or 0.2)
				local tw = TS:Create(v, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Value = lay })
				tw.Completed:Once(function() for _, d in ipairs(m:GetDescendants()) do if d:IsA("BasePart") and d.Name == "Collider" then d.CanCollide = true end end v:Destroy() end)
				tw:Play()
			end
		end)
	else
		hang("HK_Sedan", -14, 16, 20, 200, 30, 14, rgb(176, 176, 170)) hang("HK_Van", 13, 21, -6, -40, 200, 60) hang("HK_Hatch", -8, 30, -34, 100, 10, 20, rgb(44, 62, 86))
		hang("HK_Hatch", 18, 12, -58, 20, 80, 160, rgb(70, 84, 66)) hang("AK_Cone", 0, 10, 0, 90, 0, 10) hang("Loot_Duffel", 5, 14, 12, 10, 30, 80)
	end
end

---------------------------------------------------------------------------
-- cars with nobody in them, all their lights on, waiting for you in the other lane
---------------------------------------------------------------------------
local function lights(chunk, zc)
	local kinds = { "HK_Sedan", "HK_Van", "HK_Hatch", "HK_Sedan", "HK_BoxTruck", "HK_Hatch" }
	local spots = {}
	for i, k in ipairs(kinds) do
		local z = zc + 78 - i * 26
		local m = put(k, -14, z, math.pi, chunk) -- nose towards you
		if m then
			local _, sz = m:GetBoundingBox()
			local lamp = spot(chunk, CFrame.lookAt(Vector3.new(-14, G + 2.6, z + sz.Z / 2), Vector3.new(-14, G + 1.6, z + sz.Z / 2 + 30)), "Head")
			local l = Instance.new("SpotLight")
			l.Face, l.Angle, l.Range, l.Brightness, l.Color, l.Shadows = Enum.NormalId.Front, 62, 34, 1.6, rgb(255, 238, 206), false
			l.Parent = lamp
			spots[#spots + 1] = { l, lamp }
		end
	end
	whenNear(chunk, Vector3.new(-14, G, zc - 40), 70, function() -- all of them at once, then dark
		for i, s in ipairs(spots) do if i % 2 == 0 then sound(s[2], 9114075901, 0.8, 0.9 + i * 0.05, 300):Play() end end
		task.wait(1.3)
		for _, s in ipairs(spots) do s[1].Enabled = false task.wait(0.12) end
	end)
end

---------------------------------------------------------------------------
-- people beside the road. They only look at you. When you have passed, they are gone
---------------------------------------------------------------------------
local FOLK = { "R15_Worker_1", "R15_Cook", "R15_Paramedic", "R15_Firefighter", "R15_Hunter", "R15_Worker_2", "R15_Mechanic", "R15_Doctor_1" }
local function crowd(chunk, zc)
	local l = {}
	for i, t in ipairs(FOLK) do
		local s = i % 2 == 0 and 1 or -1
		local at = Vector3.new(s * (27 + (i * 7) % 6), G, zc + 60 - i * 13)
		local m = S.person(chunk, t, CFrame.lookAt(at, at + Vector3.new(0, 0, 60)))
		CS:AddTag(m, "LoopWatcher")
		l[#l + 1] = m
	end
	task.spawn(function()
		while chunk.Parent do
			local past = true
			for _, p in ipairs(Players:GetPlayers()) do local q = p.Character and p.Character:FindFirstChild("HumanoidRootPart") if q and q.Position.Z > zc - 72 then past = false end end
			if past then break end
			task.wait(0.4)
		end
		if not chunk.Parent then return end
		for _, m in ipairs(l) do m:Destroy() end
		think(Vector3.new(0, G, zc - 80), 260, "I looked back. They're gone.")
	end)
end

---------------------------------------------------------------------------
-- places of their own
---------------------------------------------------------------------------
W.lot = { Graves = { depth = 26, half = 52, centre = 13 }, Phone = { depth = 18, half = 22, centre = 9 }, Papers = { depth = 20, half = 26, centre = 10 } }
W.custom = {}
local function engrave(m, text)
	local p = m and m.PrimaryPart
	if not p then return end
	local s = Instance.new("Part")
	s.Name, s.Anchored, s.CanCollide, s.CanQuery, s.Transparency, s.CastShadow = "Name", true, false, false, 1, false
	local bb, sz = m:GetBoundingBox()
	s.Size = Vector3.new(0.86, 2.3, 0.05)
	s.CFrame = p.CFrame * CFrame.new(0.63, 4.1 - sz.Y / 2, 0) * CFrame.Angles(0, rad(-90), 0)
	local g = Instance.new("SurfaceGui")
	g.Face, g.SizingMode, g.PixelsPerStud, g.LightInfluence, g.MaxDistance = Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.PixelsPerStud, 90, 1, 160
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency, l.Size, l.TextScaled, l.TextColor3 = 1, UDim2.fromScale(1, 1), true, rgb(214, 208, 192)
	l.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Medium)
	local t = {}
	for _, c in utf8.codes(text) do t[#t + 1] = utf8.char(c) if #t >= 11 then break end end
	l.Text, l.LineHeight = table.concat(t, "\n"), 0.86
	l.Parent = g
	g.Parent = s
	s.Parent = m
end
function W.custom.Graves(chunk, side, zc)
	local last = -zc / Cfg.CHUNK_LEN > 30 -- the second time one of them is open
	local yaw = side > 0 and rad(90) or rad(-90) -- the stones look at the road
	local x = side * (EDGE + 13)
	local soil = C.makePart(chunk, "GraveGround", Vector3.new(26, 2, 104), CFrame.new(x, G - 0.96, zc), Enum.Material.Ground, rgb(82, 70, 56), true)
	soil.CastShadow = false
	local l = names()
	for _, n in ipairs({ "KENTA", "TAKAHASHI", "YUKI", "MORI" }) do l[#l + 1] = n end
	local z = zc + 40
	for i = 1, math.min(#l, 7) do
		local own = i <= #Players:GetPlayers()
		if not (last and own and i == 1) then
			engrave(put("WR_Grave", x + side * 5, z, yaw + rad(90), chunk), l[i])
			put("WR_Mound", x - side * 1, z, yaw + rad(90), chunk)
		else
			engrave(put("WR_Grave", x + side * 7, z, yaw + rad(90), chunk), l[i])
			put("WR_Pit", x - side * 1, z, yaw + rad(90), chunk)
			twin(chunk, CFrame.new(x - side * 1, G + 1.5, z) * CFrame.Angles(0, side > 0 and rad(-90) or rad(90), 0), "lie")
		end
		put("WR_Stake", x + side * 9, z + 3.6, yaw, chunk)
		z -= 12.5
	end
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText, pr.ObjectText, pr.HoldDuration, pr.MaxActivationDistance, pr.RequiresLineOfSight = "Read the name", "Grave", 0.4, 12, false
	pr.Parent = spot(chunk, CFrame.new(x - side * 3, G + 3, zc + 40), "GraveSpot")
	pr.Triggered:Connect(function(p) if S.remote then S.remote:FireClient(p, "voice", { text = last and string.upper(p.DisplayName) .. ". It was dug today." or string.upper(p.DisplayName) .. ". Died at 4:44." }) end end)
end
function W.custom.Phone(chunk, side, zc)
	local yaw = side > 0 and rad(90) or rad(-90)
	local x = side * (EDGE + 7)
	local ap = C.makePart(chunk, "PullOffApron", Vector3.new(20, 2, 44), CFrame.new(side * (EDGE + 10), G - 1, zc), Enum.Material.Asphalt, rgb(64, 66, 70), true)
	C.POI.topTexture(ap, "rbxassetid://132964966555693", 48, 48)
	local box = put("WR_Phone", x, zc, yaw, chunk)
	put("LK_VendingMachine", x + side * 1, zc - 9, yaw, chunk)
	local at = spot(chunk, CFrame.new(x, G + 4, zc), "Ringer")
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = rgb(226, 236, 214), 18, 2.2, false
	l.Parent = spot(chunk, CFrame.new(x, G + 7.6, zc), "BoxLight")
	local ring = sound(at, 9120972321, 1.1, 1.75, 330)
	local answered = false
	whenNear(chunk, at.Position, 330, function()
		while chunk.Parent and not answered do
			for _ = 1, 2 do for _ = 1, 5 do ring:Play() task.wait(0.075) end task.wait(0.22) end
			task.wait(1.7)
		end
	end)
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText, pr.ObjectText, pr.HoldDuration, pr.MaxActivationDistance, pr.RequiresLineOfSight = "Answer it", "Telephone", 0.5, 12, false
	pr.Parent = at
	pr.Triggered:Connect(function(p)
		if answered then return end
		answered = true
		pr:Destroy()
		for _, t in ipairs({ "...Hello? It's me. It's you.", "Listen. You're going to reach the tunnel.", "Don't go in. I went in.", "...You never listen. I never listened." }) do
			think(at.Position, 60, t, true)
			task.wait(3.6)
		end
		l.Enabled = false
		think(at.Position, 60, "That was my voice.")
	end)
end
function W.custom.Papers(chunk, side, zc)
	local yaw = side > 0 and rad(90) or rad(-90)
	local x = side * (EDGE + 8)
	local ap = C.makePart(chunk, "PullOffApron", Vector3.new(22, 2, 52), CFrame.new(side * (EDGE + 11), G - 1, zc), Enum.Material.Asphalt, rgb(64, 66, 70), true)
	C.POI.topTexture(ap, "rbxassetid://132964966555693", 48, 48)
	C.POI.placeCar(Random.new(7), side * 31, G, zc + 14, 0.1, chunk, "HK_Van")
	put("LK_VendingMachine", x + side * 4, zc - 6, yaw, chunk) put("LK_VendingMachine", x + side * 4, zc - 10, yaw, chunk)
	for i, p in ipairs({ { 0, 0, 0.1 }, { 2.4, 1.4, 0.5 }, { 0.6, -2.6, 1.2 }, { -1.6, 3.4, 0.2 } }) do put("WR_News", x + side * p[1], zc + p[2], yaw + p[3], chunk) end
	put("WR_News", x, zc, yaw + 0.3, chunk, nil, 0.66)
	local at = spot(chunk, CFrame.new(x, G + 2.5, zc), "PaperSpot")
	S.mark(at.Position + Vector3.new(0, 1.5, 0), "Newspaper", 90, chunk)
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText, pr.ObjectText, pr.HoldDuration, pr.MaxActivationDistance, pr.RequiresLineOfSight = "Read it", "Newspaper", 0.5, 11, false
	pr.Parent = at
	local busy = {}
	pr.Triggered:Connect(function(p)
		if busy[p] or not S.remote then return end
		busy[p] = true
		S.remote:FireClient(p, "voice", { text = "CONVOY LOST. EVERYONE ON THE TRUCK IS DEAD." })
		task.wait(3.8)
		S.remote:FireClient(p, "voice", { text = "My name is in it. The paper is from tomorrow." })
		task.wait(4)
		busy[p] = nil
	end)
end

---------------------------------------------------------------------------
-- what stands where
---------------------------------------------------------------------------
local B = {}
B[1] = function(chunk, zc) radio(chunk, Vector3.new(0, G, zc), 150, "...convoy two does not answer. Convoy two is lost. All dead.") end
B[3] = function(chunk, zc) crash(chunk, zc, 1) end
B[5] = lights
B[7] = function(chunk, zc) crash(chunk, zc, 2) end
B[11] = function(chunk, zc) twin(chunk, CFrame.lookAt(Vector3.new(4, G + 3, zc), Vector3.new(4, G + 3, zc + 50)), "stand", 85) end
B[15] = function(chunk, zc) painted(chunk, zc, { "DON'T", "GO TO", "TOKOYO" }) end
B[17] = function(chunk, zc) frozen(chunk, zc, true) end
B[19] = function(chunk, zc) crash(chunk, zc, 3) end
B[21] = function(chunk, zc) local n = names() radio(chunk, Vector3.new(0, G, zc), 150, ("This is the news. The dead have been named: %s."):format(table.concat(n, ", "))) end
B[23] = crowd
B[29] = function(chunk, zc) radio(chunk, Vector3.new(0, G, zc), 150, "Help us! The truck is burning! ...Who is this? That's my voice!", "urgent") end
B[32] = function(chunk, zc) -- you never left: the place you woke up in, 7 km further on
	local m = put("TLN_WreckTruck", 22, zc + 34, rad(28), chunk)
	if m then S.fire(chunk, Vector3.new(22, G + 4.4, zc + 34), 0.9, true) end
	local h = put("TLN_WreckHMV", -21, zc + 40, rad(-40), chunk)
	plate(h)
	put("TLN_WreckHMV", 27, zc - 46, rad(160), chunk)
	for _, p in ipairs({ { "LK_Crate", 14, 44, 20 }, { "LK_Crate", 28, 18, 70 }, { "LK_Barrel", -12, 34, 0 }, { "AK_TrashBags", 30, 10, 40 }, { "LK_Pallet", -16, 50, 15 } }) do put(p[1], p[2], zc + p[3], rad(p[4]), chunk) end
	twin(chunk, CFrame.new(-12, G + 0.7, zc + 24) * CFrame.Angles(0, rad(70), 0), "lie")
	twin(chunk, CFrame.new(10, G + 0.7, zc + 22) * CFrame.Angles(0, rad(200), 0), "lie")
	C.placeLoot("Loot_AmmoCan", CFrame.new(13, G, zc + 38) * CFrame.Angles(0, rad(200), 0), chunk.Name)
	C.placeLoot("Loot_FirstAid", CFrame.new(-14, G, zc + 44) * CFrame.Angles(0, rad(120), 0), chunk.Name)
	C.spawnCargo("GasCan", Vector3.new(16, G, zc + 30))
	C.spawnCargo("RepairKit", Vector3.new(-16, G, zc + 34))
end
B[35] = function(chunk, zc) -- a tree that grew through a bus, in the middle of the lane
	local m = put("HK_Bus", 11, zc, rad(8), chunk)
	put("Cedar_Tall", 11.5, zc - 3, 1.2, chunk, 0.95, -0.6)
	put("Fern", 5, zc + 9, 0, chunk, 1.6) put("Grass_Clump", 17, zc + 11, 0, chunk, 2) put("Grass_Clump", 6, zc - 14, 1, chunk, 1.8) put("Rock_A", 18, zc - 12, 1, chunk, 1.4)
end
B[39] = function(chunk, zc) crash(chunk, zc, 4) end
B[41] = function(chunk, zc) local p = spot(chunk, CFrame.new(-12, G, zc), "Passing") CS:AddTag(p, "LoopPassing") end
B[43] = function(chunk, zc) -- how many times did we crash here
	for i = 0, 5 do
		local s = i % 2 == 0 and -1 or 1
		local m = put("TLN_WreckHMV", s * (25 + (i * 5) % 7), zc + 84 - i * 30, rad(i * 67), chunk)
		plate(m)
		if i == 1 or i == 4 then S.smoke(chunk, Vector3.new(s * 27, G + 4, zc + 84 - i * 30)) end
	end
	twin(chunk, CFrame.new(-16, G + 0.7, zc + 70) * CFrame.Angles(0, 1, 0), "lie")
	twin(chunk, CFrame.new(17, G + 0.7, zc - 20) * CFrame.Angles(0, 2.6, 0), "lie")
end
B[47] = function(chunk, zc) painted(chunk, zc, { "YOU DID", "THIS", "ALREADY" }) end
B[49] = function(chunk, zc) frozen(chunk, zc, false) end
B[55] = function(chunk, zc) S.nest(chunk, 7, Vector3.new(0, G, zc), 19, Random.new(55), 260, true) end
B[53] = function(chunk, zc) radio(chunk, Vector3.new(0, G, zc), 150, "Turn around. Please. It's me.") end
B[57] = function(chunk, zc) for i, x in ipairs({ -17, -6, 6, 17 }) do twin(chunk, CFrame.lookAt(Vector3.new(x, G + 3, zc - (i % 2) * 3), Vector3.new(x, G + 3, zc + 50)), "stand", 46) end CS:AddTag(spot(chunk, CFrame.new(0, G, zc - 40), "Scare"), "LoopScare") end
B[61] = function(chunk, zc) radio(chunk, Vector3.new(0, G, zc), 150, "See you soon.") end
W.B = B

---------------------------------------------------------------------------
-- the whole road: what the billboards say, what the trees do (Alex: "use the billboards and the trees and the environment").
-- It only turns and rewrites what the road has anyway, so it costs next to nothing
---------------------------------------------------------------------------
local PAPER, INK, REDINK, NIGHTB, WHITE = rgb(210, 196, 158), rgb(52, 40, 32), rgb(132, 22, 18), rgb(24, 24, 27), rgb(232, 228, 216)
W.ADS = { -- board, letters, big, small, face
	{ rgb(34, 74, 92), WHITE, "ほしマート  HOSHI MART", "OPEN 24 HOURS" }, { rgb(34, 74, 92), WHITE, "ほしマート  HOSHI MART", "OPEN 25 HOURS" },
	{ PAPER, INK, "おかえり  WELCOME BACK", "%s" }, { WHITE, REDINK, "行方不明  MISSING", "%s", true }, { PAPER, INK, "旅の宿  ROAD INN", "YOUR ROOM IS READY, %s" },
	{ NIGHTB, WHITE, "4:44", "IT IS ALWAYS 4:44" }, { rgb(150, 40, 34), WHITE, "運転手募集  DRIVER WANTED", "THE LAST ONE DIED. ASK FOR %s." }, { NIGHTB, REDINK, "見るな", "DON'T LOOK AT THEM" },
	{ WHITE, INK, "%s", "WE MISS YOU", true }, { PAPER, REDINK, "死亡事故多発  FATAL ACCIDENTS HERE", "ALL OF THEM WERE YOU" }, { NIGHTB, WHITE, "何回目?", "HOW MANY TIMES NOW?" },
	{ rgb(34, 74, 92), WHITE, "ほしマート  HOSHI MART", "OPEN 444 HOURS" }, { WHITE, REDINK, "起きろ  WAKE UP", "%s, WAKE UP" }, { NIGHTB, REDINK, "後ろを見るな", "DON'T LOOK BEHIND YOU" },
	{ PAPER, INK, "家に帰ろう  GO HOME", "THERE IS NO HOME" }, { WHITE, REDINK, "行方不明  MISSING", "FOUND DEAD: %s", true }, { NIGHTB, WHITE, "それは君じゃない", "THAT WAS NOT YOU" },
	{ PAPER, REDINK, "%s", "YOU PROMISED TO STOP" }, { NIGHTB, WHITE, "まだ走ってる?", "STILL DRIVING?" }, { rgb(34, 74, 92), WHITE, "ほしマート  HOSHI MART", "WE ARE ALL INSIDE" },
}
local function board(bb, ad, n)
	local p = bb:FindFirstChild("SignText", true)
	if not p then
		for _, at in ipairs(bb.PrimaryPart:GetChildren()) do if at:GetAttribute("Kind") == "sign" then p = C.POI.sign(bb.PrimaryPart, at, ad[1], ad[2], "", "") end end
		local k = bb:GetScale() -- the board was made bigger, its words too
		if p and k > 1.01 then p.Size = Vector3.new(p.Size.X * k, p.Size.Y * k, 0.05) local q = p:FindFirstChildOfClass("SurfaceGui") if q then q.PixelsPerStud /= k q.MaxDistance = 700 end end
	end
	local g = p and p:FindFirstChildOfClass("SurfaceGui")
	if not g then return end
	p.Color = ad[1]
	local t = {}
	for _, l in ipairs(g:GetChildren()) do if l:IsA("TextLabel") then t[#t + 1] = l end end
	local function word(s) return (s:gsub("%%s", function() return n end)) end
	if t[1] then t[1].Text, t[1].TextColor3 = word(ad[3]), ad[2] end
	if t[2] then t[2].Text, t[2].TextColor3 = word(ad[4]), ad[2] end
	if ad[6] and t[2] then t[1].Position, t[1].Size, t[2].Position, t[2].Size, t[2].TextColor3 = UDim2.fromScale(0.03, 0.02), UDim2.fromScale(0.94, 0.5), UDim2.fromScale(0.03, 0.5), UDim2.fromScale(0.94, 0.48), INK end -- both lines big
	if ad[5] then -- your face (every player sees their own: HighwayWrongClient)
		for _, l in ipairs(t) do l.Position, l.Size = UDim2.fromScale(0.36, l.Position.Y.Scale), UDim2.fromScale(0.61, l.Size.Y.Scale) end
		local i = Instance.new("ImageLabel")
		i.Name, i.BackgroundColor3, i.BorderSizePixel, i.Position, i.Size, i.ScaleType = "Face", rgb(148, 142, 128), 0, UDim2.fromScale(0.03, 0.06), UDim2.fromScale(0.30, 0.88), Enum.ScaleType.Crop
		i.ImageColor3 = rgb(206, 200, 186)
		i.Parent = g
		CS:AddTag(i, "LoopFace")
	end
end
local TREE = { Cedar_Tall = true, Fir_Medium = true, WK_AutumnMaple = true, WK_Sakura = true }
local function trees(chunk, f) for _, m in ipairs(chunk:GetChildren()) do if TREE[m.Name] and m:IsA("Model") then f(m) end end end
local function hero(chunk, zc, z, scale, ad) -- two giant boards, one on each side, straight at you
	local n = names()
	for _, s in ipairs({ -1, 1 }) do
		local x = s * (EDGE + 15)
		local bb = put("HK_Billboard", x, zc + z, math.pi - s * rad(14), chunk, scale, C.Land.height(x, zc + z) - G - 0.6)
		if bb then board(bb, ad, n[1 + (s > 0 and 1 or 0) % math.max(1, #n)] or "YOU") end
	end
end
function W.dress(chunk, idx, zc)
	if idx < 1 or idx > 62 then return end
	local n = names()
	local rng = Random.new(idx * 31)
	-- billboards: the first ones are what you would expect
	local k = 0
	local seen = false
	for _, m in ipairs(chunk:GetChildren()) do
		if m.Name == "HK_Billboard" then
			seen = true
			if idx > 4 then board(m, W.ADS[(idx * 3 + k * 7) % #W.ADS + 1], n[1 + idx % math.max(1, #n)] or "YOU") k += 1 end
		end
	end
	if idx == 8 or idx == 56 then
		hero(chunk, zc, idx == 8 and 34 or 60, 1.55, { WHITE, REDINK, "DEAD AHEAD", "%s", false, true })
	elseif idx > 4 and not seen and idx % 2 == 0 and idx ~= 32 then
		local s = idx % 4 == 0 and 1 or -1
		local x, z = s * (EDGE + 20), zc + rng:NextNumber(-30, 80)
		local bb = put("HK_Billboard", x, z, math.pi - s * rad(32), chunk, 1.1, C.Land.height(x, z) - G - 0.6)
		if bb then board(bb, W.ADS[(idx * 3 + 5) % #W.ADS + 1], n[1 + idx % math.max(1, #n)] or "YOU") end
	end
	-- trees
	if idx >= 16 and idx <= 18 then -- the forest stands on its head
		trees(chunk, function(m)
			local c, sz = m:GetBoundingBox()
			m:PivotTo(CFrame.new(c.Position + Vector3.new(0, rng:NextNumber(4, 12), 0)) * CFrame.Angles(math.pi, rng:NextNumber(0, 6), 0) * CFrame.new(-c.Position) * m:GetPivot())
		end)
	elseif (idx >= 29 and idx <= 31) or (idx >= 59 and idx <= 61) then -- the forest leans in to see who drives
		trees(chunk, function(m)
			local at = m:GetPivot().Position
			local ax = math.abs(at.X)
			if ax > EDGE + 130 then return end
			local s = at.X > 0 and 1 or -1
			local a = rad(rng:NextNumber(34, 46)) * (ax < EDGE + 50 and 1.12 or 0.8)
			local foot = Vector3.new(at.X, C.Land.height(at.X, at.Z), at.Z)
			m:PivotTo(CFrame.new(foot) * CFrame.Angles(0, 0, s * a) * CFrame.new(-foot) * m:GetPivot())
		end)
	end
	if idx >= 40 and idx <= 42 then -- the lamps bow
		for _, m in ipairs(chunk:GetChildren()) do
			if m.Name == "HK_Lamp" then
				local p = m:GetPivot().Position
				local foot = Vector3.new(p.X, G, p.Z)
				m:PivotTo(CFrame.new(foot) * CFrame.Angles(rad(18), 0, (p.X > 0 and 1 or -1) * rad(24)) * CFrame.new(-foot) * m:GetPivot())
			end
		end
	end
end

-- later loops use the same things again, fewer but worse (Alex: "reuse whatever assets we have for another loop").
-- A scene about every tenth chunk, never the same twice in a row, never where something of the loop stands
local MORE = {
	{ 2, function(c, z) crash(c, z, 3) end }, { 2, function(c, z) twin(c, CFrame.lookAt(Vector3.new(4, G + 3, z), Vector3.new(4, G + 3, z + 50)), "stand", 60) end },
	{ 2, lights }, { 2, function(c, z) painted(c, z, { "TURN", "AROUND" }) end }, { 3, crowd }, { 3, function(c, z) crash(c, z, 4) end }, { 3, function(c, z) frozen(c, z, true) end },
	{ 3, function(c, z) painted(c, z, { "HOW", "MANY", "TIMES" }) end }, { 4, function(c, z) frozen(c, z, false) end }, { 4, function(c, z) B[43](c, z) end }, { 4, function(c, z) B[35](c, z) end },
	{ 5, function(c, z) for i, x in ipairs({ -17, -6, 6, 17 }) do twin(c, CFrame.lookAt(Vector3.new(x, G + 3, z - (i % 2) * 3), Vector3.new(x, G + 3, z + 50)), "stand", 46) end end },
	{ 5, function(c, z) painted(c, z, { "LET", "IT", "END" }) end },
}
local function later(idx)
	local lay = S.layout()
	if S.n < 2 or idx % 10 ~= 7 or idx < 12 or idx > lay.chunks - 6 or S.eventAt(idx) then return end
	for d = -1, 1 do if lay.stops[idx + d] or idx + d == lay.ambush then return end end
	local l = {}
	for _, e in ipairs(MORE) do if S.n >= e[1] then l[#l + 1] = e[2] end end
	return l[(S.seed + S.n * 5 + (idx // 10) * 4) % #l + 1]
end
function W.busy(idx) return S ~= nil and (W.on() and (W.CLEAR[idx] or W.PLACE[idx] ~= nil) or later(idx) ~= nil) end

function W.build(chunk, idx, zc)
	if not W.on() then
		local f = later(idx)
		if f then task.spawn(function() local ok, e = pcall(f, chunk, zc) if not ok then warn("[HighwayWrong] later " .. idx .. ": " .. tostring(e)) end end) end
		if S.n >= 2 and idx > 2 then -- one board in two says something else
			local n = names()
			for _, m in ipairs(chunk:GetChildren()) do
				if m.Name == "HK_Billboard" and (idx + S.n) % 2 == 0 then pcall(board, m, W.ADS[(idx * 3 + S.n * 7) % #W.ADS + 1], n[1 + idx % math.max(1, #n)] or "YOU") end
			end
		end
		return
	end
	do local ok, e = pcall(W.dress, chunk, idx, zc) if not ok then warn("[HighwayWrong] dress " .. idx .. ": " .. tostring(e)) end end
	if not B[idx] then return end
	task.spawn(function()
		local ok, e = pcall(B[idx], chunk, zc)
		if not ok then warn("[HighwayWrong] " .. idx .. ": " .. tostring(e)) end
	end)
end
-- the wreck you wake up in: one of the trucks is yours, and one of the dead is you
function W.start(chunk, hmv)
	plate(hmv)
	twin(chunk, CFrame.new(-13, G + 0.7, 27) * CFrame.Angles(0, rad(118), 0), "lie")
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText, pr.ObjectText, pr.HoldDuration, pr.MaxActivationDistance, pr.RequiresLineOfSight = "Turn him over", "Dead soldier", 1, 10, false
	pr.Parent = spot(chunk, CFrame.new(-13, G + 2, 27), "BodySpot")
	pr.Triggered:Connect(function(p)
		pr.Enabled = false
		if S.remote then S.remote:FireClient(p, "voice", { text = "That's my face. That's ME." }) end
		task.wait(5)
		pr.Enabled = true
	end)
	S.mark(Vector3.new(-13, G + 3.5, 27), "Dead soldier", 45, chunk)
end
-- Kenta, before you have ever met him
function W.kenta(chunk, base)
	local cf = base * CFrame.new(-24, 0, -30)
	local m, say = S.person(chunk, "R15_Mechanic", CFrame.lookAt(cf.Position, cf.Position + base.LookVector * 10))
	CS:AddTag(m, "LoopWatcher")
	task.spawn(function()
		while m.Parent and not S.near(cf.Position, 62) do task.wait(0.3) end
		if not m.Parent then return end
		say("You again?", 3.4)
		task.wait(3.8)
		for _, t in ipairs({ "You were here yesterday. And the day before.", "I told you. Don't go into the tunnel." }) do if not m.Parent then return end say(t, 4.2) task.wait(4.6) end
		while m.Parent and S.near(cf.Position, 90) and not S.near(cf.Position, 13) do task.wait(0.3) end
		if not m.Parent then return end
		local near = S.near(cf.Position, 120) ~= nil
		m:Destroy()
		if S.remote then S.remote:FireAllClients("fx", { kind = "blink", pos = cf.Position }) end
		if near then think(cf.Position, 130, "Where did he go? ...And how does he know me?") end
	end)
end
-- somebody in the shop who looks at the wall
function W.shop(chunk, base) twin(chunk, (base * CFrame.new(6, 3, 8)) * CFrame.Angles(0, math.pi, 0), "stand", 15, "There was somebody in here. In my clothes.") end
return W
