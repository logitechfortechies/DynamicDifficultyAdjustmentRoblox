--!nocheck
-- HighwayStage (ServerStorage, Dec 24 2026): what stands and happens on the looping Highway.
-- HighwayChunkStreamer builds the road and asks this module for the special places (the wreck at the start, the Union camp,
-- the tunnel) and tells it when a stop is up; HighwayLoopServer runs the loops. State of the run lives here.
local Players, RS, SS, TS = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("ServerStorage"), game:GetService("TweenService")
local HG = RS:WaitForChild("HorrorGame")
local Modules, Remotes = HG:WaitForChild("Modules"), HG:WaitForChild("Remotes")
local Loop, Cfg, Army = require(Modules:WaitForChild("HighwayLoop")), require(Modules:WaitForChild("HighwayConfig")), require(Modules:WaitForChild("ArmyData"))
local S = { n = 1, seed = math.random(1, 9999), helped = {}, missed = {}, fought = false, open = {}, squads = {}, mobs = {}, news = {}, mercyUsed = false }
S.lot, S.custom = {}, {}
local W = require(SS:WaitForChild("HighwayWrong")) -- the first run: nothing is right
local C -- tools handed over by the streamer: groundPlace, makePart, POI, Land, spawnCargo, placeLoot, hookService, mapRoot
local G = Cfg.GROUND_Y
local EDGE = Cfg.ROAD_WIDTH * 0.5 + Cfg.SHOULDER_WIDTH
local rgb = Color3.fromRGB

function S.on() return Loop.on() end
function S.layout() return Loop.layout(S.n) end
function S.use(ctx) C, S.tools = ctx, ctx W.use(S, ctx) end
function S.count() local k = 0 for _, p in ipairs(Loop.PEOPLE) do if S.helped[p.id] then k += 1 end end return k end
function S.publish()
	workspace:SetAttribute("Loop_N", S.n)
	workspace:SetAttribute("Loop_Len", S.layout().chunks * Cfg.CHUNK_LEN / Cfg.STUDS_PER_KM)
	local l = {}
	for _, p in ipairs(Loop.PEOPLE) do if S.helped[p.id] then l[#l + 1] = p.id end end
	workspace:SetAttribute("Loop_Helped", table.concat(l, ","))
	workspace:SetAttribute("Loop_Fought", S.fought)
end

local gameHint = Remotes:WaitForChild("GameHint", 10)
local function hint(p, t, k) if gameHint then gameHint:FireClient(p, t, k or "info") end end
local function hintAll(t, k) if gameHint then gameHint:FireAllClients(t, k or "info") end end
S.hint, S.hintAll = hint, hintAll
local function hook(n) local h = SS:FindFirstChild("GameHooks") return h and h:FindFirstChild(n) end
local function pay(y) local h = hook("AddYen") for _, p in ipairs(Players:GetPlayers()) do if h then h:Fire(p, y) end end end
S.pay = pay
local function api(...) local a = hook("ConvoyServiceAPI") if a then local ok, r, r2 = pcall(a.Invoke, a, ...) return ok and r, r2 end end
S.api = api
local function give(p, id, q)
	local ok, Inv = pcall(require, Modules:WaitForChild("ServerInventory"))
	if not ok then return end
	local done = Inv.AddItem(p, id, q)
	if done then local h = hook("InventoryChanged") if h then h:Fire(p) end end
	return done
end
S.give = give
local function sfx(kind, pos) local r = Remotes:FindFirstChild("HighwaySfx") if r then r:FireAllClients(kind, pos) end end

---------------------------------------------------------------------------
-- small tools
---------------------------------------------------------------------------
local function invisible(parent, pos, name, size)
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency, p.Size, p.CFrame = name or "Spot", true, false, false, false, 1, size or Vector3.new(1, 1, 1), CFrame.new(pos)
	p.Parent = parent
	return p
end
local function prompt(parent, act, obj, hold, dist)
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText, pr.ObjectText, pr.HoldDuration, pr.MaxActivationDistance, pr.RequiresLineOfSight = act, obj, hold or 0.4, dist or 11, false
	pr.Parent = parent
	return pr
end
local marks = workspace:FindFirstChild("LoopMarks") or Instance.new("Folder")
marks.Name = "LoopMarks"
marks.Parent = workspace
local function mark(pos, label, range, chunk)
	local p = invisible(marks, pos, "Mark")
	p:SetAttribute("Label", label)
	p:SetAttribute("Range", range or 150)
	if chunk then chunk.Destroying:Connect(function() p:Destroy() end) end
	return p
end
S.mark = mark
local function fire(parent, pos, size, lit)
	local p = invisible(parent, pos, "Fire")
	local f = Instance.new("ParticleEmitter")
	f.Texture, f.Rate, f.Lifetime, f.Speed, f.SpreadAngle = "rbxasset://textures/particles/fire_main.dds", 26, NumberRange.new(0.5, 1), NumberRange.new(2 * size, 4 * size), Vector2.new(12, 12)
	f.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.3 * size), NumberSequenceKeypoint.new(1, 0.2) })
	f.Color = ColorSequence.new(rgb(255, 190, 110), rgb(180, 60, 20))
	f.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	f.LightEmission, f.Rotation, f.RotSpeed = 0.55, NumberRange.new(0, 360), NumberRange.new(-60, 60)
	f.Parent = p
	local s = Instance.new("ParticleEmitter")
	s.Texture, s.Rate, s.Lifetime, s.Speed, s.SpreadAngle = "rbxasset://textures/particles/smoke_main.dds", 7, NumberRange.new(3, 6), NumberRange.new(4, 7), Vector2.new(14, 14)
	s.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5 * size), NumberSequenceKeypoint.new(1, 8 * size) })
	s.Color = ColorSequence.new(rgb(38, 36, 34))
	s.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	s.Acceleration, s.RotSpeed = Vector3.new(1.2, 0.6, 0), NumberRange.new(-20, 20)
	s.Parent = p
	if lit then
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness, l.Shadows = rgb(255, 158, 84), 24 * size, 0.85, false
		l.Parent = p
	end
	return p
end
S.fire = fire
function S.smoke(parent, pos) local p = fire(parent, pos, 0.55, false) local f = p:FindFirstChildOfClass("ParticleEmitter") if f then f:Destroy() end return p end
-- (files 1) a note to read (RoadFiles; WardSecretsService puts the prompt on it and keeps it for good)
local Notes = require(SS:WaitForChild("RoadFiles"))
function S.file(chunk, id, pos, yaw)
	local ws = workspace:FindFirstChild("WardSecrets")
	local box = ws and ws:FindFirstChild("Files")
	local t = SS.LootTemplates:FindFirstChild("Loot_Clipboard")
	if not box or not t then return end
	local m = t:Clone()
	for _, d in ipairs(m:GetDescendants()) do if d:IsA("ProximityPrompt") or d:IsA("BaseScript") then d:Destroy() elseif d:IsA("BasePart") then d.Anchored, d.CanCollide = true, false end end
	m.Name = "File_" .. id
	m:SetAttribute("FileId", id)
	m:ScaleTo(1.5)
	m:PivotTo(CFrame.new(pos + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, yaw or 0.4, 0))
	m.Parent = box
	local k = mark(pos + Vector3.new(0, 1.7, 0), "Note", 60, chunk)
	k:SetAttribute("FileId", id)
	chunk.Destroying:Connect(function() m:Destroy() end)
	return m
end
-- the notes that belong to a place, from the loop they can be there on. spots = { { x, z, y (top of what it lies on), box } } in the place's own directions
function S.files(chunk, at, base, spots)
	local i = 0
	for _, f in ipairs(Notes.Files) do
		if f.at == at then
			i += 1
			local s = spots[i]
			if s and S.n >= f.loop then
				local p = (base * CFrame.new(s[1], 0, s[2])).Position
				if s[4] then C.groundPlace("LK_Crate", p.X, G, p.Z, (s[5] or 0.3) + select(2, base:ToOrientation()), chunk, 0.62) end
				S.file(chunk, f.id, p + Vector3.new(0, s[3], 0), (s[5] or 0.3) + math.rad(90))
			end
		end
	end
end
-- (posters 1) each side prints in its own language, English under it. S.poster(chunk, key, position, yaw in degrees, scale)
S.IMG = { hold = 94978915700714, landed = 107387560792316, together = 105651809913500, name = 72290752296345, water = 119820671210352, bitten = 71684895655740, door = 109605855689974, dead = 94535015255824, evac = 106818296692490,
	ashore = 102119032430577, home = 123840965771672, brothers = 120208256632778, zero = 82106587378810, sail = 135306635332177, great = 88317113103442, behind = 109560956889485, fix = 136911990430550, stone = 112694007060811 }
function S.poster(parent, key, pos, yaw, scale)
	local m = C.groundPlace("SW_Poster", pos.X, pos.Y, pos.Z, math.rad(yaw), parent, scale)
	local d = m and m:FindFirstChildWhichIsA("Decal", true)
	if d then d.Texture = "rbxassetid://" .. S.IMG[key] end
	return m
end
-- a board beside the road now and then, turned to the traffic. In the later loops more and more of them say the same thing
function S.board(chunk, idx, zc)
	if idx < 2 or idx % 5 ~= 2 or idx > S.layout().chunks - 3 or W.busy(idx) then return end
	local r = Random.new(S.seed * 31 + idx * 7 + S.n)
	local l = S.n == 1 and { "evac", "water", "bitten", "hold" } or S.n < 4 and { "evac", "water", "bitten", "door", "dead", "landed", "name", "together", "behind" } or { "door", "dead", "bitten", "brothers", "landed" }
	local key = S.n >= 4 and r:NextNumber() < S.n * 0.1 and "name" or l[r:NextInteger(1, #l)]
	local s = (idx // 5) % 2 == 0 and 1 or -1
	local x, z = s * (EDGE + 5), zc + 76
	S.poster(chunk, key, Vector3.new(x, C.Land.height(x, z) - 0.1, z), 180 - s * 28, 1.6)
end
local function lamp(parent, pos, range)
	local p = invisible(parent, pos, "Lamp")
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = rgb(255, 210, 150), range or 40, 1.5, false
	l.Parent = p
end
-- a person who only stands (or lies) there and talks
local function bubble(m)
	local head = m:FindFirstChild("Head")
	local bb = Instance.new("BillboardGui")
	bb.Name, bb.Size, bb.StudsOffsetWorldSpace, bb.MaxDistance, bb.Enabled, bb.Adornee = "AllyCallout", UDim2.fromOffset(240, 26), Vector3.new(0, 3.2, 0), 90, false, head
	local t = Instance.new("TextLabel")
	t.Size, t.BackgroundTransparency, t.BackgroundColor3, t.Font, t.TextScaled, t.TextColor3 = UDim2.fromScale(1, 1), 0.3, rgb(14, 14, 12), Enum.Font.GothamBold, true, rgb(236, 230, 216)
	t.Parent = bb
	local p = Instance.new("UIPadding")
	p.PaddingTop, p.PaddingBottom, p.PaddingLeft, p.PaddingRight = UDim.new(0, 4), UDim.new(0, 4), UDim.new(0, 8), UDim.new(0, 8)
	p.Parent = t
	bb.Parent = head
	local tok = 0
	return function(text, secs)
		tok += 1
		local mine = tok
		t.Text, bb.Enabled = text, true
		task.delay(secs or math.clamp(#text * 0.075, 2.5, 5.5), function() if tok == mine and bb.Parent then bb.Enabled = false end end)
	end
end
local function person(parent, template, cf, lying)
	local t = SS.AllyTemplates:FindFirstChild(template) or SS.AllyTemplates:FindFirstChild("R15_Worker_1")
	local m = t:Clone()
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BaseScript") then d:Destroy() elseif d:IsA("BasePart") then d.Anchored = false if d.Parent ~= m then d.CanCollide, d.CanQuery, d.Massless = false, false, true end end
	end
	local hum, root = m:FindFirstChildOfClass("Humanoid"), m:FindFirstChild("HumanoidRootPart")
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.MaxHealth, hum.Health = 1e6, 1e6
	m:SetAttribute("Ally", true)
	root.Anchored = true
	local up = lying and 0.75 or 3
	m:PivotTo((cf + Vector3.new(0, up, 0)) * (lying and CFrame.Angles(math.rad(-90), 0, 0) or CFrame.new()) * root.CFrame:ToObjectSpace(m:GetPivot()))
	m.Name = "Person_" .. template
	m.Parent = parent
	return m, bubble(m)
end
S.person = person
-- someone who is there for good (AllyService runs them): the same posts as everywhere else
local function post(tag, pos, yaw, a)
	local posts = workspace:FindFirstChild("AllyPosts") or Instance.new("Folder")
	posts.Name = "AllyPosts"
	posts.Parent = workspace
	local pt = Instance.new("Part")
	pt.Name = "HW_" .. tostring(a.Callsign):gsub("%W+", "_")
	pt.Anchored, pt.CanCollide, pt.CanQuery, pt.Transparency, pt.Size = true, false, false, 1, Vector3.new(2, 1, 2)
	pt.CFrame = CFrame.new(pos + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, yaw, 0)
	pt:SetAttribute("HighwayPost", true)
	pt:SetAttribute("HighwayChunkTag", tag)
	for k, v in pairs(a) do pt:SetAttribute(k, v) end
	pt.Parent = posts
	return pt
end
S.post = post
local function service(parent, pos, kind, act, obj)
	local p = invisible(parent, pos + Vector3.new(0, 2.8, 0), "HighwayService_" .. kind, Vector3.new(2.4, 3, 2.4))
	p:SetAttribute("HighwayService", kind)
	C.hookService(prompt(p, act, obj, 0.35, 12), kind, p)
	return p
end
-- the dead, for a stop: returns the models so a mission can wait until they are gone
local function mob(n, pos, r, rng, wake)
	local list = {}
	local b = Cfg.getBiome(S.layout().km - pos.Z / Cfg.STUDS_PER_KM)
	local ef = workspace:FindFirstChild("Enemies")
	if ef and #ef:GetChildren() > 44 then n = math.min(n, 2) end
	for _ = 1, n do
		local h = Cfg.pickWeighted(rng, b.hostiles)
		local at = pos + Vector3.new(rng:NextNumber(-r, r), 3, rng:NextNumber(-r, r))
		local m = _G.TLN_SpawnAnomaly and _G.TLN_SpawnAnomaly(h.tpl, at)
		if m then list[#list + 1] = m end
	end
	if wake and _G.ReportEnemyNoise then task.delay(0.6, function() pcall(_G.ReportEnemyNoise, pos, 130) end) end
	return list
end
S.mob = mob
local function alive(list)
	local k = list.waiting or 0
	for _, m in ipairs(list) do local h = m.Parent and m:FindFirstChildOfClass("Humanoid") if h and h.Health > 0 and m:GetAttribute("AIState") ~= "Dead" then k += 1 end end
	return k
end
S.alive = alive
local function near(pos, r)
	local best, bd
	for _, p in ipairs(Players:GetPlayers()) do
		local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		local q = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if h and q and h.Health > 0 then local d = (q.Position - pos).Magnitude if d < r and (not bd or d < bd) then best, bd = p, d end end
	end
	return best, bd
end
S.near = near
-- the dead only stand up when someone comes close (far from everybody the director takes them away again)
local function whenNear(chunk, pos, r, f)
	task.spawn(function()
		while chunk.Parent and not near(pos, r) do task.wait(0.4) end
		if chunk.Parent then f() end
	end)
end
local function nest(chunk, n, pos, r, rng, range, wake)
	local list = { waiting = n }
	local own = Random.new(rng:NextInteger(1, 1e6))
	whenNear(chunk, pos, range or 230, function()
		for _, m in ipairs(mob(n, pos, r, own, wake)) do list[#list + 1] = m end
		list.waiting = nil
	end)
	return list
end
S.nest = nest
local function carried(p)
	for _, m in ipairs(workspace.HighwayCargo:GetChildren()) do if m:GetAttribute("CarriedBy") == p.UserId then return m:GetAttribute("CargoType") end end
end

---------------------------------------------------------------------------
-- missions: one per stop, the same person every loop until you help them
---------------------------------------------------------------------------
-- open[id] = { id, pos, title, sub, chunk, stop() }
local function begin(id, chunk, pos, title, sub)
	local ms = { id = id, pos = pos, title = title, sub = sub, chunk = chunk, live = true, marks = {} }
	S.open[id] = ms
	function ms.set(t, s) ms.title, ms.sub = t, s end
	function ms.mark(p, label, r) local m = mark(p, label, r) ms.marks[#ms.marks + 1] = m return m end
	function ms.clear() for _, m in ipairs(ms.marks) do m:Destroy() end table.clear(ms.marks) end
	function ms.stop() ms.live = false ms.clear() workspace:SetAttribute("Loop_TimerEnds", nil) if S.open[id] == ms then S.open[id] = nil end end
	chunk.Destroying:Connect(function() if ms.live then ms.stop() end end)
	return ms
end
function S.help(id, text)
	if S.helped[id] then return end
	S.helped[id] = true
	S.news[#S.news + 1] = id
	if S.open[id] then S.open[id].stop() end
	S.publish()
	pay(400 + 150 * S.n)
	sfx("bonsho_toll", Vector3.zero)
	if S.remote then S.remote:FireAllClients("helped", { id = id, text = text, n = S.count(), all = #Loop.PEOPLE }) end
end
local function missed(id) return S.missed[id] or 0 end

local M = {}
-- KENTA is under a car. The jack is in his garage; lifting is loud
function M.kenta(chunk, base, rng)
	local W = function(x, z, y) return (base * CFrame.new(x, y or 0, z)).Position end
	if S.helped.kenta then
		post(chunk.Name, W(-26, 6), math.rad(180) + select(2, base:ToOrientation()), { Kit = "Worker", Unit = "HELPER", Callsign = "Jun", R15Template = "R15_Worker_2", RoamRadius = 6, Lines = "Kenta drove up to the wreck to wait for you.|Take the fuel. He said it is yours." })
		C.spawnCargo("GasCan", W(-8, -28)) C.spawnCargo("GasCan", W(-4, -28)) C.spawnCargo("RepairKit", W(4, -28))
		return
	end
	local yaw = select(2, base:ToOrientation())
	local at = W(-22, -50)
	local car = C.POI.placeCar(rng, at.X, G, at.Z, yaw + math.rad(90), chunk, "HK_Sedan")
	local k = missed("kenta")
	local man, say = person(chunk, "R15_Mechanic", CFrame.new(W(-22, -56.5)) * CFrame.Angles(0, yaw + math.pi, 0), true)
	local ms = begin("kenta", chunk, at, "KENTA IS UNDER THE CAR", "Get the car jack from his garage.")
	C.spawnCargo("CarJack", W(-31, 22))
	ms.mark(W(-31, 22, 2), "Car jack")
	local lines = { "Help! Get this car off me!", "You drove past me last time. I saw you.", "How many times are you going to leave me here?" }
	local spot = invisible(chunk, W(-22, -55.5, 2), "KentaSpot")
	local pr = prompt(spot, "Lift the car", "Kenta", 4, 10)
	local lifting = false
	local crowd = nest(chunk, 2 + math.min(k, 3), W(4, 14), 10, rng)
	pr.PromptButtonHoldBegan:Connect(function(p)
		if carried(p) == "CarJack" and not lifting then
			lifting = true
			say("It's loud! They're coming!", 3)
			for _, m in ipairs(mob(3 + math.min(S.n, 5), W(18, -20), 16, rng, true)) do crowd[#crowd + 1] = m end
		end
	end)
	pr.Triggered:Connect(function(p)
		if not ms.live then return end
		if not api("TakeCarried", p, "CarJack") then hint(p, "You need the car jack. It is in his garage.", "locked") return end
		pr:Destroy()
		if car then
			local up = car:GetPivot() * CFrame.new(0, 0, 0) + Vector3.new(0, 1.9, 0)
			local v = Instance.new("CFrameValue")
			v.Value = car:GetPivot()
			v.Changed:Connect(function(c) if car.Parent then car:PivotTo(c) end end)
			TS:Create(v, TweenInfo.new(1.6, Enum.EasingStyle.Sine), { Value = up }):Play()
			sfx("weld", at)
		end
		task.wait(1.8)
		if man.Parent then man:Destroy() end
		post(chunk.Name, W(-22, -60), yaw + math.pi, { Kit = "Mechanic", Unit = "MECHANIC", Callsign = "Kenta", R15Template = "R15_Mechanic", RoamRadius = 8, Lines = "I thought I was done. Thank you.|I'll drive up to where you crashed. Next time you wake up, I'll be there." })
		service(chunk, W(-22, -62), "mechanic", "Fix and upgrade the truck", "Kenta")
		api("ApplyUpgrade", S.n > 3 and "EngineTier2" or "EngineTier1")
		S.help("kenta", "He tuned the engine. He will wait at the wreck.")
	end)
	task.spawn(function()
		local i = 0
		while ms.live and man.Parent do
			local p, d = near(at, 70)
			if p then
				i += 1
				say(i == 1 and lines[math.min(k, 2) + 1] or (carried(p) == "CarJack" and "Yes! Bring it here!" or ({ "The jack is in the garage!", "I can't feel my legs.", "Please hurry!" })[i % 3 + 1]))
			end
			task.wait(p and 7 or 1.5)
		end
	end)
end

-- TAKAHASHI has no ammo left. Bring a box, then hold the police box with him
function M.taka(chunk, base, rng)
	local yaw = select(2, base:ToOrientation())
	local W = function(x, z, y) return (base * CFrame.new(x, y or 0, z)).Position end
	if S.helped.taka then
		post(chunk.Name, W(4, -34), yaw, { Kit = "Police", Unit = "POLICE", Callsign = "Officer Takahashi", R15Template = "R15_Police_1", RoamRadius = 8, Range = 110, Lines = "Still standing. Take what you need from the lockers.|I remember you. I don't know how, but I do." })
		post(chunk.Name, W(-14, -36), yaw, { Kit = "Riot", Unit = "POLICE", Callsign = "Sgt. Inoue", R15Template = "R15_Riot", RoamRadius = 8, Range = 90, Lines = "Park behind us if they are chasing you." })
		C.spawnCargo("TurretAmmoBox", W(-6, -28))
		return
	end
	local k = missed("taka")
	local at = W(4, -33)
	local pt = post(chunk.Name, at, yaw, { Kit = "Police", Unit = "POLICE", Callsign = "Officer Takahashi", R15Template = "R15_Police_1", Weapon = "None", RoamRadius = 0, Leash = 6, Lines = k > 0 and "I waited for you. All night.|One box of ammo. That is all I asked." or "I'm out of ammo. Empty.|There is ammo at the gas station and in the army trucks. Any box will do." })
	local ms = begin("taka", chunk, at, "TAKAHASHI IS OUT OF AMMO", "Bring him a box of ammo from the road.")
	ms.mark(at + Vector3.new(0, 5, 0), "Needs ammo")
	C.spawnCargo("TurretAmmoBox", W(38, -52)) -- one lies in the wreck by the road, if you look
	local spot = invisible(chunk, at + Vector3.new(0, 2.5, 0), "TakaSpot")
	local pr = prompt(spot, "Give him the ammo", "Officer Takahashi", 0.8, 11)
	pr.Triggered:Connect(function(p)
		if not ms.live then return end
		if not api("TakeCarried", p, "TurretAmmoBox") then hint(p, "You need a box of ammo. Carry one here.", "locked") return end
		pr:Destroy()
		ms.clear()
		pt:SetAttribute("Weapon", "Handgun")
		local old = pt:Clone()
		pt:Destroy()
		task.wait(0.3)
		old.Parent = workspace.AllyPosts -- the same man, with a loaded gun
		pt = old
		local secs = 45
		ms.set("HOLD THE POLICE BOX", "Stay with Takahashi. They heard you.")
		workspace:SetAttribute("Loop_TimerEnds", workspace:GetServerTimeNow() + secs)
		local crowd = {}
		for w = 1, 3 do
			local s = w % 2 == 0 and 1 or -1
			for _, m in ipairs(mob(2 + math.min(S.n, 4) + (w == 3 and 1 or 0), W(s * 46, -48), 12, rng, true)) do crowd[#crowd + 1] = m end
			for _ = 1, 15 do task.wait(1) if not ms.live then return end end
		end
		workspace:SetAttribute("Loop_TimerEnds", nil)
		if near(at, 130) then
			for _, pl in ipairs(Players:GetPlayers()) do give(pl, "AmmoRifle", 30) give(pl, "Ammo9mm", 24) end
			S.help("taka", "He gave everyone ammo. The police box will hold.")
		else
			ms.set("YOU LEFT TAKAHASHI", "Go back, or he falls.")
			hintAll("You left Takahashi alone.", "locked")
			ms.stop()
		end
	end)
end

-- YUKI locked herself in. Clear the shop, then she opens the door and the safe
function M.yuki(chunk, base, rng)
	local yaw = select(2, base:ToOrientation())
	local W = function(x, z, y) return (base * CFrame.new(x, y or 0, z)).Position end
	C.spawnCargo("Medicine", W(8, 17))
	if S.helped.yuki then
		post(chunk.Name, W(29, -7), yaw, { Kit = "Worker", Unit = "SHOP CLERK", Callsign = "Yuki", R15Template = "R15_Worker_1", RoamRadius = 5, Lines = "Welcome back. I kept the lights on.|The medicine is in the back, if the doctor needs it." })
		service(chunk, W(27, -10), "trader", "Buy and sell", "Yuki")
		return
	end
	if S.n == 1 then return end
	local k = missed("yuki")
	local at = W(29, 6)
	local man, say = person(chunk, "R15_Worker_1", CFrame.new(W(30, 8)) * CFrame.Angles(0, yaw, 0))
	local ms = begin("yuki", chunk, W(0, -30), "YUKI IS LOCKED IN", "Kill the dead in the shop, then knock.")
	ms.mark(at + Vector3.new(0, 5, 0), "Yuki")
	local crowd = nest(chunk, 3 + math.min(S.n, 4) + math.min(k, 2), W(-8, 0), 11, rng)
	local spot = invisible(chunk, W(27, 3, 2.5), "YukiSpot")
	local pr = prompt(spot, "Tell her it's safe", "Yuki", 0.8, 10)
	pr.Enabled = false
	local lines = { "Go away! They're still in here!", "You heard me last time. You just left.", "I count the days. It is always the same day." }
	task.spawn(function()
		local i = 0
		while ms.live and man.Parent do
			local left = alive(crowd)
			pr.Enabled = left == 0
			if near(at, 90) then
				ms.set("YUKI IS LOCKED IN", left > 0 and ("Kill the dead in the shop: %d left."):format(left) or "It's quiet. Go and tell her.")
				i += 1
				if i % 8 == 1 then say(left == 0 and "Is it... quiet?" or (i == 1 and lines[math.min(k, 2) + 1] or "They're by the shelves!")) end
			end
			task.wait(1)
		end
	end)
	pr.Triggered:Connect(function(p)
		if not ms.live then return end
		pr:Destroy()
		say("Take what you want. The safe too. I know the number.", 5)
		local h = hook("DropBag")
		local gun = ({ "Shotgun", "HuntingRifle", "SMG", "M4" })[rng:NextInteger(1, 4)]
		local ammo = ({ Shotgun = { "AmmoShotgun", 12 }, HuntingRifle = { "Ammo308", 10 }, SMG = { "Ammo9mm", 48 }, M4 = { "AmmoRifle", 60 } })[gun]
		if h then h:Fire(W(25, 10), { { id = gun, q = 1 }, { id = ammo[1], q = ammo[2] }, { id = "HealthInjector", q = 1 } }, "Yuki") end
		S.help("yuki", "She opened the safe. The shop is open next time.")
	end)
end

-- DR. MORI needs the medicine that lies in Yuki's shop
function M.mori(chunk, base, rng)
	local yaw = select(2, base:ToOrientation())
	local W = function(x, z, y) return (base * CFrame.new(x, y or 0, z)).Position end
	local at = W(10, -14)
	local k = missed("mori")
	local lines = S.helped.mori and "Sit down, let me see that.|If all of you fall, I will find you. Once."
		or (k > 0 and "People died here while you drove past.|The medicine is in the shop. It has been there every time." or "I have nothing left to give them.|There is a medicine case in the shop up the road. Bring it to me.")
	post(chunk.Name, at, yaw, { Kit = "Doctor", Unit = "CLINIC", Callsign = "Dr. Mori", R15Template = "R15_Doctor_2", RoamRadius = S.helped.mori and 6 or 0, Leash = 8, Lines = lines })
	if S.helped.mori then return end
	local ms = begin("mori", chunk, at, "DR. MORI NEEDS MEDICINE", "Bring the medicine case from the shop.")
	ms.mark(at + Vector3.new(0, 5, 0), "Needs medicine")
	nest(chunk, 2 + math.min(S.n, 4), W(-22, 6), 9, rng)
	local spot = invisible(chunk, at + Vector3.new(0, 2.5, 0), "MoriSpot")
	local pr = prompt(spot, "Give her the medicine", "Dr. Mori", 0.8, 11)
	pr.Triggered:Connect(function(p)
		if not ms.live then return end
		if not api("TakeCarried", p, "Medicine") then hint(p, "You need the medicine case. It is in the back of the shop.", "locked") return end
		pr:Destroy()
		for _, pl in ipairs(Players:GetPlayers()) do
			local h = pl.Character and pl.Character:FindFirstChildOfClass("Humanoid")
			if h then h.Health = h.MaxHealth end
			give(pl, "HealthInjector", 1)
		end
		S.help("mori", "She will pull you back once, if everyone falls.")
	end)
end

-- THE SHRINE: take the gold, or light the lamp and leave it
function M.shrine(chunk, base, rng)
	local yaw = select(2, base:ToOrientation())
	local W = function(x, z, y) return (base * CFrame.new(x, y or 0, z)).Position end
	local at = W(0, 9, 2.7)
	if S.helped.shrine then
		post(chunk.Name, W(-9, -13, 2.7), yaw, { Kit = "Keeper", Unit = "SHRINE KEEPER", Callsign = "Shrine Keeper", R15Template = "Keeper_R15", RoamRadius = 5, Lines = "You left it where it belongs. The road can see you now." })
		service(chunk, W(-9, -16, 2.7), "trader", "Buy and sell", "Shrine Keeper")
		fire(chunk, at + Vector3.new(0, 2.6, 0), 0.4, true)
		return
	end
	local k = missed("shrine")
	local ms = begin("shrine", chunk, at, "THE SHRINE", "Gold on the altar. Take it, or light the lamp.")
	ms.mark(at + Vector3.new(0, 5, 0), "The altar")
	nest(chunk, 2 + math.min(S.n, 4) + math.min(k, 2), W(0, -20), 14, rng)
	local relic = C.groundPlace("TDH_ShrineRelic", at.X, at.Y + 1.4, at.Z, yaw, chunk)
	local a = invisible(chunk, at + Vector3.new(0, 2.6, 0), "Altar")
	local take = prompt(a, "Take it (\u{00A5}1,250)", "Gold relic", 1.2, 10)
	take.KeyboardKeyCode, take.UIOffset = Enum.KeyCode.F, Vector2.new(0, 70)
	local light = prompt(a, "Light the lamp, leave it", "Altar", 3, 10)
	take.Exclusivity, light.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow, Enum.ProximityPromptExclusivity.AlwaysShow
	take.Triggered:Connect(function(p)
		if not ms.live then return end
		take:Destroy() light:Destroy()
		if relic then relic:Destroy() end
		C.spawnCargo("ShrineRelic", (base * CFrame.new(3, 2.8, 4)).Position)
		ms.stop()
		S.took = true
		sfx("bonsho_toll", at)
		hintAll(p.DisplayName .. " took the gold. Something woke up.", "locked")
		mob(5 + math.min(S.n, 6), W(0, -46), 18, rng, true)
	end)
	light.Triggered:Connect(function()
		if not ms.live then return end
		take:Destroy() light:Destroy()
		fire(chunk, at + Vector3.new(0, 2.6, 0), 0.4, true)
		S.help("shrine", "The lamps will show you the road. Fewer of them will find you.")
	end)
end
S.MISSION = { GasStation = M.kenta, Koban = M.taka, Konbini = M.yuki, Clinic = M.mori, Shrine = M.shrine }

---------------------------------------------------------------------------
-- the Union camp (its own place, no building)
---------------------------------------------------------------------------
local function squad(chunk, o)
	local q = require(SS:WaitForChild("SoldierBrain")).squad(o)
	S.squads[#S.squads + 1] = q
	chunk.Destroying:Connect(function() q:destroy() end)
	return q
end
S.lot.Union = { depth = 52, half = 46, centre = 24 }
for k, v in pairs(W.lot) do S.lot[k] = v end
for k, v in pairs(W.custom) do S.custom[k] = v end
function S.custom.Union(chunk, side, zc, rng)
	local yaw = side > 0 and math.rad(90) or math.rad(-90)
	local base = CFrame.new(side * (EDGE + 24), G, zc) * CFrame.Angles(0, yaw, 0)
	local W = function(x, z, y) return (base * CFrame.new(x, y or 0, z)).Position end
	local P = function(name, x, z, a, s) local p = W(x, z) return C.groundPlace(name, p.X, G, p.Z, yaw + math.rad(a or 0), chunk, s) end
	local ap = C.makePart(chunk, "PullOffApron", Vector3.new(50, 2, 70), CFrame.new(side * (EDGE + 25), G - 1, zc), Enum.Material.Asphalt, rgb(64, 66, 70), true)
	C.POI.topTexture(ap, "rbxassetid://132964966555693", 48, 48)
	P("TLN_PactTruck", -14, 10, 78)
	P("WK_Tent", 17, 13, 8)
	P("LK_Crate", 4, 14, 12) P("LK_Crate", 8, 17, 80) P("LK_Crate", 27, 4, 30) P("AK_Generator", -29, 14, 0)
	P("HK_Jersey", -10, -15, 4) P("HK_Jersey", 1, -16, -3) P("HK_Jersey", 13, -15, 6) P("WK_Radio", 9, 12, 180)
	P("LK_Barrel", 0, 1, 0)
	S.poster(chunk, "brothers", W(23, -13), math.deg(yaw))
	if S.n >= 3 then S.poster(chunk, "zero", W(27, 9), math.deg(yaw) + 14) end -- what they were told to do if the water gets out
	fire(chunk, W(0, 1, 3.4), 0.5, true)
	lamp(chunk, W(14, 6, 9), 34)
	C.placeLoot("Loot_AmmoCan", base * CFrame.new(6, 0, 10), chunk.Name)
	C.placeLoot("Loot_RifleCase", base * CFrame.new(-4, 0, 16), chunk.Name)
	C.placeLoot("Loot_FirstAid", base * CFrame.new(22, 0, 17), chunk.Name)
	S.files(chunk, "Union", base, { { 4, 14, 4 }, { 27, 4, 4 } })
	local spots = { { 1, -10 }, { -10, -9 }, { 12, -9 }, { -6, 3 }, { 20, -3 } }
	local at = {}
	for i = 1, math.min(5, 3 + math.floor(S.n / 2)) do at[i] = base * CFrame.new(spots[i][1], 0, spots[i][2]) end
	if S.helped.union and not S.fought then -- friends: they hold this place for you
		for i, cf in ipairs(at) do
			post(chunk.Name, cf.Position, yaw, { Kit = "Union", Callsign = Army.callsign("Union", i), R15Template = "R15_Union_" .. ((i - 1) % 3 + 1), Weapon = "ASVAL", Range = 120, RoamRadius = 8, Lines = "Good. You again.|We hold this place. Take ammo." })
		end
		C.spawnCargo("TurretAmmoBox", W(4, 8)) C.spawnCargo("GasCan", W(-3, 8))
		if S.n >= 3 then -- a place in their truck: the comrade ending, for whoever takes it
			local j = invisible(chunk, W(-7, 6, 3), "UnionSeat")
			mark(W(-7, 6, 5.6), "One seat left. It ends your run", 60, chunk)
			prompt(j, "Go with them", "The Union", 2.4, 10).Triggered:Connect(function(p) if _G.TLN_RoadEnding then _G.TLN_RoadEnding(p, "neutral") end end)
		end
		return
	end
	local solved = S.helped.union
	local ms = not solved and begin("union", chunk, W(0, -10), "UNION SOLDIERS", "Gun away and walk up to talk. Or shoot first.") or nil
	if ms then ms.mark(W(1, -10, 6), "The Union", 170) end
	local talking
	squad(chunk, { army = "Union", at = at, stance = (solved or S.fought) and "hostile" or "standoff", leash = 62, skill = 0.9 + S.n * 0.03,
		onTalk = function(p, sq)
			if talking then return end
			talking = true
			local L = sq.men[1]
			for _, t in ipairs({ missed("union") > 0 and "You. You drive past us every time." or "You see it too. The same road, again and again.", "We crashed here. Nine times now.", "One radio is not enough to call this off. With yours, maybe.", "Then we go together. My men are your men." }) do
				if not sq.alive or sq.stance ~= "standoff" then talking = false return end
				L:say(t, true)
				task.wait(3.2)
			end
			if not sq.alive or sq.stance ~= "standoff" then talking = false return end
			sq:toAllies(chunk.Name, { Lines = "We hold the road with you.|Ask one of us to come along." })
			for _, pl in ipairs(Players:GetPlayers()) do give(pl, "Ammo9mm", 24) give(pl, "AmmoRifle", 30) end
			S.help("union", "They shared ammo. Ask one of them to come with you.")
		end,
		onHostile = function(p)
			S.fought = true
			S.publish()
			if ms then ms.set("FIGHT THE UNION", "Use cover. They go around you.") ms.clear() end
			if p then hintAll(p.DisplayName .. " started a fight with the Union.", "locked") end
		end,
		onWiped = function()
			if ms and ms.live then S.help("union", "You took what they carried. They will remember this.") else pay(500) hintAll("The Union camp is yours.", "info") end
			S.urn(chunk, W(-24, -2))
		end })
end

-- what the Union took from the Sakura army and never opened. Breaking it is the nuclear ending: for everybody, so everybody has to stand there
function S.urn(chunk, at)
	if not chunk.Parent then return end
	C.groundPlace("Stone_Urn", at.X, G, at.Z, 0.5, chunk, 1.15)
	mark(at + Vector3.new(0, 6.5, 0), "Sealed urn", 90, chunk)
	task.delay(5, function() hintAll("There is a sealed urn beside their truck. The rope around it is wet.", "locked") end)
	local pr = prompt(invisible(chunk, at + Vector3.new(0, 3, 0), "Urn"), "Cut the rope", "Black water", 3, 10)
	local sure = 0
	pr.Triggered:Connect(function(p)
		for _, q in ipairs(Players:GetPlayers()) do
			local r = q.Character and q.Character:FindFirstChild("HumanoidRootPart")
			if q:GetAttribute("Boarded") ~= true and q:GetAttribute("IsDead") ~= true and r and (r.Position - at).Magnitude > 80 then hint(p, "All of you have to be here for this.", "locked") return end
		end
		if os.clock() - sure > 12 then sure = os.clock() hint(p, "Their orders say what happens then. Again, if you mean it.", "locked") return end
		pr:Destroy()
		if S.onRelease then S.onRelease(at, p) end
	end)
end

---------------------------------------------------------------------------
-- Dragon Nation blocks the road (from loop 4)
---------------------------------------------------------------------------
function S.ambush(chunk, zc, rng)
	for i, p in ipairs({ { -17, 6, 8 }, { -6, 0, -6 }, { 16, 2, 4 }, { -14, -26, 12 }, { 13, -24, -10 } }) do C.groundPlace("HK_Jersey", p[1], G, zc + p[2], math.rad(p[3]), chunk) end
	C.groundPlace("HK_Jersey", 27, G, zc - 9, math.rad(-6), chunk)
	C.groundPlace("LK_Crate", -27, G, zc - 12, 0.4, chunk)
	C.groundPlace("LK_Crate", 28, G, zc - 22, 1.2, chunk)
	S.poster(chunk, "sail", Vector3.new(-31, G, zc + 1), 205, 1.3)
	C.placeLoot("Loot_RifleCase", CFrame.new(29, G, zc - 14) * CFrame.Angles(0, -1.4, 0), chunk.Name)
	C.placeLoot("Loot_AmmoCan", CFrame.new(-26, G, zc - 18), chunk.Name)
	local at = {}
	local n = math.min(6, 2 + math.floor(S.n / 2))
	for i, p in ipairs({ { -15, -4 }, { 14, -8 }, { -4, -10 }, { 24, -14 }, { -24, -18 }, { 4, -30 } }) do if i <= n then at[i] = CFrame.lookAt(Vector3.new(p[1], G, zc + p[2]), Vector3.new(p[1], G, zc + 100)) end end
	local told = false
	squad(chunk, { army = "Dragon", at = at, stance = "hostile", leash = 60, skill = 0.85 + S.n * 0.03,
		onWiped = function() pay(300 + 100 * S.n) hintAll("The roadblock is gone. Search their bags.", "info") end })
	task.spawn(function()
		while chunk.Parent and not told do
			if near(Vector3.new(0, G, zc), 260) then told = true hintAll("Dragon Nation soldiers. They want the truck.", "locked") end
			task.wait(1)
		end
	end)
end

---------------------------------------------------------------------------
-- chunk 0: the convoy you woke up in. One more wreck every loop
---------------------------------------------------------------------------
S.PORTAL = 62
local WRECKS = { -- name, x, z, turn, tilt, burning
	{ "TLN_WreckTruck", 22, 34, 28, 0, true }, { "TLN_WreckHMV", -21, 40, -40, 0, false }, { "TLN_WreckHMV", 27, -46, 160, 0, false }, { "TLN_WreckTruck", -28, -62, 12, 0, true },
	{ "TLN_WreckHMV", -30, 6, 74, 0, false }, { "TLN_WreckHMV", 30, -4, -96, 0, true }, { "TLN_WreckTruck", -29, -98, 188, 0, false }, { "TLN_WreckHMV", 29, -84, 40, 0, true },
}
function S.wreck(chunk, rng)
	local n = S.n
	-- the tunnel you came out of has fallen in
	local tun = C.groundPlace("HK_Tunnel", 0, G, S.PORTAL + 50, 0, chunk)
	if tun then for _, at in ipairs(tun.PrimaryPart:GetChildren()) do if at:GetAttribute("Kind") == "sign" then C.POI.sign(tun.PrimaryPart, at, rgb(120, 118, 110), rgb(34, 32, 30), "第7隧道", "TUNNEL 7") end end end
	C.makePart(chunk, "TunnelFloor", Vector3.new(62, 2, 60), CFrame.new(0, G - 0.96, S.PORTAL + 30), Enum.Material.Asphalt, rgb(38, 40, 44), true)
	for i = 0, 26 do
		local row = i // 9
		C.groundPlace(i % 3 == 0 and "Rock_A" or "Rock_C", -26 + (i % 9) * 6.5 + rng:NextNumber(-1.5, 1.5), G + row * 3.6 - 0.6, S.PORTAL + 7 + row * 3 + rng:NextNumber(-2, 2), rng:NextNumber(0, 6.28), chunk, rng:NextNumber(1.7, 2.7))
	end
	C.makePart(chunk, "TunnelBlock", Vector3.new(62, 26, 3), CFrame.new(0, G + 12, S.PORTAL + 17), Enum.Material.Rock, rgb(16, 15, 15), true)
	-- the convoy
	for i, w in ipairs(WRECKS) do
		if i <= math.min(#WRECKS, 3 + n) then
			local m = C.groundPlace(w[1], w[2], G, w[3], math.rad(w[4]), chunk)
			if m and w[6] then fire(chunk, Vector3.new(w[2], G + 4.4, w[3]), n == 1 and 0.9 or 0.6, i == 1) end
			if m and i == 2 and n == 1 then W.start(chunk, m) end
		end
	end
	for _, p in ipairs({ { "LK_Crate", 14, 44, 20 }, { "LK_Crate", 28, 18, 70 }, { "LK_Barrel", -12, 34, 0 }, { "LK_Barrel", -30, -24, 0 }, { "AK_TrashBags", 30, 10, 40 }, { "LK_Pallet", -16, 50, 15 } }) do C.groundPlace(p[1], p[2], G, p[3], math.rad(p[4]), chunk) end
	for _, l in ipairs({ { "Loot_AmmoCan", 13, 38, 200 }, { "Loot_FirstAid", -14, 42, 120 }, { "Loot_Duffel", 26, -34, 80 }, { "Loot_RifleCase", -20, -50, 20 } }) do C.placeLoot(l[1], CFrame.new(l[2], G, l[3]) * CFrame.Angles(0, math.rad(l[4]), 0), chunk.Name) end
	C.spawnCargo("GasCan", Vector3.new(16, G, 30))
	C.spawnCargo("RepairKit", Vector3.new(-16, G, 34))
	C.spawnCargo("TurretAmmoBox", Vector3.new(22, G, -38))
	S.files(chunk, "Wreck", CFrame.new(0, G, 0), { { 14, 44, 4, false, 0.5 }, { 28, 18, 4, false, 1.4 } })
	if n > 1 then -- whose convoy is this?
		local tag = invisible(chunk, Vector3.new(-21, G + 3, 33), "NameTag")
		local pr = prompt(tag, "Read the name tag", "Wreck", 0.6, 9)
		pr.Triggered:Connect(function(p) hint(p, ("The name on it is %s."):format(string.upper(p.DisplayName)), "locked") end)
	end
	-- who waits for you here
	local T = chunk.Name
	if S.helped.kenta then
		post(T, Vector3.new(-17, G, -4), math.rad(-90), { Kit = "Mechanic", Unit = "MECHANIC", Callsign = "Kenta", R15Template = "R15_Mechanic", RoamRadius = 6, Lines = "There you are. I kept the truck warm.|Bring me yen and I'll make it faster." })
		service(chunk, Vector3.new(-14, G, -7), "mechanic", "Fix and upgrade the truck", "Kenta")
	end
	if n >= 3 then
		post(T, Vector3.new(15, G, 6), math.rad(60), { Kit = "Sakura", Callsign = "Sgt. Sato", R15Template = "R15_Sakura_1", Weapon = "Type20", Range = 110, RoamRadius = 8, Lines = "You woke up too. We were in the second truck.|Take one of us with you. Just ask." })
		post(T, Vector3.new(19, G, -14), math.rad(80), { Kit = "Sakura", Callsign = "Pvt. Endo", R15Template = "R15_Sakura_2", Weapon = "Type20", Range = 110, RoamRadius = 8, Lines = "I know how this ends. I have seen it.|Six people. If all six make it, the tunnel lets go." })
		post(T, Vector3.new(24, G, -24), math.rad(90), { Kit = "Keeper", Callsign = "Haruka", R15Template = "NPC_Haruka_R15", RoamRadius = 3, Lines = "Buy it now. The next shop is up the road." })
		service(chunk, Vector3.new(21, G, -24), "trader", "Buy and sell", "Haruka")
	end
	if S.helped.union and not S.fought then
		C.groundPlace("TLN_PactTruck", -20, G, 18, math.rad(160), chunk)
		for i = 1, 2 do post(T, Vector3.new(-13 - i * 2, G, 6 + i * 6), math.rad(-60), { Kit = "Union", Callsign = Army.callsign("Union", i), R15Template = "R15_Union_" .. i, Weapon = "ASVAL", Range = 120, RoamRadius = 6, Lines = "We drove through the night to be here.|I ride with you if you want." }) end
	end
end

---------------------------------------------------------------------------
-- the last chunk: the tunnel, and a place to rest in front of it
---------------------------------------------------------------------------
function S.tunnel(idx, zc, booted)
	local n, lay = S.n, S.layout()
	local model = Instance.new("Model")
	model.Name = ("Tunnel_%d"):format(n)
	model:SetAttribute("ChunkIndex", idx)
	model.Parent = C.mapRoot
	local rng = Random.new(S.seed * 1000 + idx)
	local biome = Cfg.getBiome(lay.km)
	local mk, gp = C.makePart, C.groundPlace
	local slab = mk(model, "PlazaSlab", Vector3.new(164, 2, 217), CFrame.new(0, G - 1, zc + 12), Enum.Material.Asphalt, rgb(70, 71, 74), true)
	C.POI.topTexture(slab, "rbxassetid://132964966555693", 48, 48)
	local road = mk(model, "ThroughRoad", Vector3.new(Cfg.ROAD_WIDTH, 0.12, 216), CFrame.new(0, G + 0.04, zc + 12), Enum.Material.Asphalt, rgb(62, 64, 68), true)
	C.POI.topTexture(road, "rbxassetid://101517837790442", Cfg.ROAD_WIDTH, 48)
	C.Land.begin(idx, zc, biome, lay.km, { [1] = { depth = 50, half = 118 }, [-1] = { depth = 50, half = 118 } }, { tunnelZ = zc - 78 })
	C.Land.begin(idx + 1, zc - Cfg.CHUNK_LEN, biome, lay.km, {}, { tunnelZ = zc - 78 })
	C.Land.write(idx, not booted)
	C.Land.write(idx + 1, not booted)
	C.Land.capTunnel(idx)
	for _, s in ipairs({ -1, 1 }) do
		for z = -90, 90, 30 do
			local x, zz = s * rng:NextNumber(100, 150), zc + z + rng:NextNumber(-8, 8)
			gp(rng:NextNumber() < 0.6 and "Cedar_Tall" or "Fir_Medium", x, C.Land.height(x, zz) - 0.6, zz, rng:NextNumber(0, 6.28), model, rng:NextNumber(0.9, 1.3))
		end
	end
	for _, z in ipairs({ -50, 10, 70 }) do for _, s in ipairs({ -1, 1 }) do gp("HK_Lamp", s * 28, G, zc + z, s > 0 and math.rad(90) or math.rad(-90), model) end end
	lamp(model, Vector3.new(0, G + 18, zc - 60), 50)
	-- right side: the Great Nation's camp (food, repairs)
	local T = model.Name
	if n >= 2 then
		for _, p in ipairs({ { "WK_Tent", 60, 14, 90 }, { "LK_CamoNet", 58, -10, 90 }, { "LK_Workbench", 62, -10, -90 }, { "LK_Crate", 50, 26, 10 }, { "LK_Crate", 66, 30, 70 }, { "AK_Generator", 68, 0, 0 }, { "LK_Barrel", 52, 4, 0 }, { "AK_FieldDesk", 48, 12, 90 } }) do gp(p[1], p[2], G, zc + p[3], math.rad(p[4]), model) end
		fire(model, Vector3.new(52, G + 3.4, zc + 4), 0.45, true)
		lamp(model, Vector3.new(56, G + 9, zc + 4), 36)
		S.poster(model, "great", Vector3.new(43, G, zc + 24), 125)
		S.poster(model, "fix", Vector3.new(43, G, zc - 17), 125)
		post(T, Vector3.new(45, G, zc + 12), math.rad(90), { Kit = "GreatMech", Callsign = "Khanh", R15Template = "R15_Great_Mech", RoamRadius = 0, Lines = "Iced coffee? The ice is real. The coffee is strong.|I can fix the truck too. My country, your country, an engine is an engine." })
		S.files(model, "Tunnel", CFrame.new(0, G, zc), { { 50, 26, 4, false, 0.4 }, { 66, 30, 4, false, 1.2 } })
		service(model, Vector3.new(46, G, zc + 9), "cook", "Drink iced coffee (full health)", "Khanh")
		service(model, Vector3.new(58, G, zc - 10), "mechanic", "Fix and upgrade the truck", "Khanh")
		for i = 1, 2 do post(T, Vector3.new(33 + i * 12, G, zc + 38 - i), math.rad(150), { Kit = "Great", Callsign = Army.callsign("Great", i), R15Template = "R15_Great_" .. i, Weapon = "STV215", Range = 130, RoamRadius = 10, Lines = "We are not in this war. We are just passing through. For nine loops now.|Nobody shoots here. That is the only rule." }) end
	end
	-- left side: the marines keep a landing zone open
	local pad
	if n >= 3 then
		pad = Vector3.new(-56, G, zc + 22)
		gp("HK_Helipad", pad.X, G, pad.Z, math.pi, model)
		lamp(model, pad + Vector3.new(0, 16, 0), 44)
		gp("LK_Crate", pad.X + 25.6, G, pad.Z - 4, 0.03, model, 1.16) -- over the plain red box of the pad
		S.poster(model, "home", Vector3.new(-33, G, zc + 54), 215)
		S.poster(model, "stone", Vector3.new(34, G, zc - 60), 150, 1.2) -- the men who built the tunnel (note 7)
		for i, p in ipairs({ { -30, 48, 180 }, { -30, -4, 0 }, { -78, 46, 200 } }) do post(T, Vector3.new(p[1], G, zc + p[2]), math.rad(p[3]), { Kit = "Federation", Callsign = Army.callsign("Federation", i), R15Template = "R15_Federation_" .. i, Weapon = "M4", Range = 140, RoamRadius = 8, Lines = "The bird lands here. Say the word and you go home.|We pull people out. We don't ask where they come from." }) end
		local hp = invisible(model, pad + Vector3.new(25.6, 2.4, -4), "HelipadEvacBeacon")
		prompt(hp, "Call the helicopter and go home", "Helicopter pad", 1, 10).Triggered:Connect(function(p) workspace:SetAttribute("Highway_HeliTo", nil) if _G.TLN_HighwayStartHeliEvac then _G.TLN_HighwayStartHeliEvac(p, pad, lay.km, true) end end)
	end
	if pad and n >= 4 then -- the good ending: the capital, by air. The pilot takes people somebody can speak for
		local cp = invisible(model, pad + Vector3.new(25.6, 2.4, 18), "TokoyoFlight")
		mark(cp.Position + Vector3.new(0, 3, 0), "Fly to Tokoyo. It ends your run", 70, model)
		prompt(cp, "Fly to Tokoyo", "Federation pilot", 2.4, 10).Triggered:Connect(function(p)
			if S.count() < 3 then hint(p, "\"Three people on this road have to know your face. Then I fly.\"", "locked") return end
			if not _G.TLN_HighwayStartHeliEvac then return end
			if _G.TLN_HighwayStartHeliEvac(p, pad, lay.km, true) then workspace:SetAttribute("Highway_HeliTo", "Tokoyo") hintAll("This one flies to Tokoyo. Whoever gets on does not come back.", "locked") end
		end)
	end
	workspace:SetAttribute("Highway_WaystationPadPos", pad)
	-- the tunnel itself
	local tz = zc - 118
	local tun = gp("HK_Tunnel", 0, G, tz, math.pi, model)
	if tun then
		for _, at in ipairs(tun.PrimaryPart:GetChildren()) do
			local k = at:GetAttribute("Kind")
			if k == "sign" then C.POI.sign(tun.PrimaryPart, at, rgb(120, 118, 110), rgb(34, 32, 30), "第7隧道", "TUNNEL 7")
			elseif k == "light" then
				local pl = Instance.new("PointLight")
				pl.Color, pl.Range, pl.Brightness, pl.Shadows = rgb(255, 190, 120), 30, 0.9, false
				pl.Parent = at
			end
		end
	end
	local tf = mk(model, "TunnelFloor", Vector3.new(Cfg.ROAD_WIDTH + 14, 2, 98), CFrame.new(0, G - 0.96, tz), Enum.Material.Asphalt, rgb(38, 40, 44), true)
	C.POI.topTexture(tf, "rbxassetid://130139425724553", Cfg.ROAD_WIDTH, 48)
	mk(model, "TunnelEnd", Vector3.new(64, 30, 2), CFrame.new(0, G + 14, tz - 47), Enum.Material.Rock, rgb(8, 8, 9), true)
	local final = S.count() >= #Loop.PEOPLE
	local gate
	if final or lay.boss then
		gate = mk(model, "TunnelGate", Vector3.new(58, 16, 2.5), CFrame.new(0, G + 7, zc - 73), Enum.Material.Metal, rgb(118, 32, 28), true, 1)
		local sh = mk(model, "GateShutter", Vector3.new(58, 25.4, 0.8), CFrame.new(0, G + 12.7, zc - 74.5), Enum.Material.DiamondPlate, rgb(112, 96, 88), false, 0, "TLN_WardShutter")
		sh.CastShadow = false
	end
	S.end_ = { model = model, zc = zc, gate = gate, final = final, boss = lay.boss, trigger = Vector3.new(0, G + 6, zc - 128), pad = pad }
	if S.onTunnelBuilt then task.spawn(S.onTunnelBuilt, S.end_) end
	return model
end
function S.openGate()
	local e = S.end_
	if not e or not e.gate then return end
	e.gate.CanCollide = false
	local sh = e.model:FindFirstChild("GateShutter")
	if sh then TS:Create(sh, TweenInfo.new(4.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = sh.CFrame + Vector3.new(0, 12.2, 0), Size = Vector3.new(58, 1, 0.8) }):Play() end
	e.gate = nil
	sfx("bonsho_toll", Vector3.new(0, G, e.zc - 70))
end

---------------------------------------------------------------------------
-- called by the streamer
---------------------------------------------------------------------------
-- how a normal stop is dressed this loop (HighwayPOIBuilder reads it)
function S.stage(key, idx)
	local id
	if S.layout().stops[idx] ~= key then -- a place like any other: whoever and whatever is there by chance, but nobody in the first loop
		return S.n == 1 and { people = false, alive = { 1, 3 }, out = 0.5, cargo = 1 } or nil
	end
	for _, p in ipairs(Loop.PEOPLE) do if p.stop == key then id = p.id end end
	return { people = false, alive = S.n == 1 and { 2, 3 } or { 0, 0 }, out = (S.n == 1 or (id and S.helped[id])) and 0 or 0.5, dark = S.n > 2 and id ~= nil and not S.helped[id] and S.n % 2 == 0, cargo = S.n == 1 and 1 or 0.7 }
end
function S.stop(chunk, idx, key, side, zc, rng)
	local f = S.layout().stops[idx] == key and S.MISSION[key]
	if not f then return end
	local lot = C.POI.lot(key)
	local base = CFrame.new(side * (EDGE + lot.centre), G, zc) * CFrame.Angles(0, side > 0 and math.rad(90) or math.rad(-90), 0)
	do local z = -(lot.centre - 5) S.files(chunk, key, base, { { lot.half - 12, z, 2.48, true }, { lot.half - 20, z, 2.48, true, -0.5 } }) end
	if S.n == 1 then
		if key == "GasStation" then W.kenta(chunk, base) return end
		if key ~= "Konbini" then return end -- nobody is here yet
		W.shop(chunk, base)
	end
	task.spawn(function()
		for _ = 1, 40 do if _G.TLN_SpawnAnomaly then break end task.wait(0.25) end
		if chunk.Parent then local ok, e = pcall(f, chunk, base, rng) if not ok then warn("[HighwayStage] " .. key .. ": " .. tostring(e)) end end
	end)
end
-- a scene of the first run stands here: no wrecks, nothing else
function S.quiet(idx) return W.busy(idx) end
function S.wrong(chunk, idx, zc) W.build(chunk, idx, zc) S.board(chunk, idx, zc) end
function S.sign(idx, kmLeft)
	if S.n == 1 then local a, b = W.sign(idx) if a then return a, b end end
	return Loop.sign(S.n, kmLeft)
end
-- a red gate beside the road with two lamps, where a path goes up into the trees (Alex: none over the road)
function S.torii(chunk, idx, zc)
	local s = (idx // 8) % 2 == 0 and 1 or -1
	local x = s * (EDGE + 13)
	local z = zc - 40
	C.groundPlace((idx // 8) % 3 == 0 and "Torii_Stone" or "Torii_Red", x, C.Land.height(x, z) - 0.5, z, math.rad(90), chunk, 0.8)
	for _, o in ipairs({ -11, 11 }) do C.groundPlace("Lantern_Kasuga", s * (EDGE + 6), C.Land.height(s * (EDGE + 6), z + o) - 0.1, z + o, 0, chunk) end
end
-- which place stands on this chunk: one of the six, or something to search
function S.place(idx, rng)
	local lay = S.layout()
	if lay.stops[idx] then return lay.stops[idx] end
	if S.n == 1 and W.PLACE[idx] then return W.PLACE[idx] end
	if W.busy(idx) then return nil end
	if idx % 2 == 0 or idx < 5 or idx > lay.chunks - 3 or idx == lay.ambush then return nil end
	for d = -2, 2 do if lay.stops[idx + d] or idx + d == lay.ambush then return nil end end
	if rng:NextNumber() > 0.68 then return nil end
	local l = {}
	for _, k in ipairs({ "Konbini", "GasStation", "ServiceArea", "Motel", "MilitaryPost", "DeadTown" }) do if k ~= S.lastPlace then l[#l + 1] = { key = k, w = Loop.PLACES[k] } end end
	S.lastPlace = Cfg.pickWeighted(rng, l).key
	return S.lastPlace
end
-- the next of the six up the road: who, and how many km
function S.nextUp(z)
	local best, bi
	for idx, key in pairs(S.layout().stops) do
		if -idx * Cfg.CHUNK_LEN < z - 40 and (not bi or idx < bi) then
			for _, p in ipairs(Loop.PEOPLE) do if p.stop == key and not S.helped[p.id] then best, bi = p, idx end end
		end
	end
	if best then return best, (z + bi * Cfg.CHUNK_LEN) / Cfg.STUDS_PER_KM end
end

---------------------------------------------------------------------------
-- between the six: something happens every half minute of road
---------------------------------------------------------------------------
local function radio(text, tone, speaker, secs)
	local r = Remotes:FindFirstChild("OverseerBroadcast")
	if r then r:FireAllClients({ source = "story", banner = speaker or "SIGNAL 121.5 \u{00B7} DASHBOARD", jp = "無線", text = text, tone = tone or "info", dur = secs or 6, tts = false }) end
end
S.radio = radio
local EV = {}
function EV.pack(chunk, zc, rng) -- the dead are standing on the road
	nest(chunk, 4 + math.min(S.n, 5), Vector3.new(0, G, zc), 20, rng, 300)
	whenNear(chunk, Vector3.new(0, G, zc), 420, function() radio("They are standing on the road. Roof gun, or drive through.", "urgent") end)
end
function EV.crossing(chunk, zc, rng) -- a lot of them, on their way somewhere
	nest(chunk, 9 + math.min(S.n, 5), Vector3.new(rng:NextNumber() < 0.5 and -26 or 26, G, zc), 16, rng, 290)
	whenNear(chunk, Vector3.new(0, G, zc), 440, function() radio("Turn the lights off or go fast. A whole street of them is crossing.", "urgent") end)
end
function EV.convoy(chunk, zc, rng) -- an army truck that did not make it
	local s = rng:NextNumber() < 0.5 and -1 or 1
	local x = s * 27
	C.groundPlace("TLN_WreckTruck", x, G, zc, rng:NextNumber(-0.4, 0.4) + (s > 0 and 0.2 or 2.9), chunk)
	if rng:NextNumber() < 0.6 then C.groundPlace("TLN_WreckHMV", s * 14, G, zc - 34, rng:NextNumber(0, 6.28), chunk) end
	fire(chunk, Vector3.new(x, G + 4.4, zc), 0.6, false)
	C.placeLoot("Loot_RifleCase", CFrame.new(x - s * 10, G, zc + 6) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), chunk.Name)
	C.placeLoot("Loot_AmmoCan", CFrame.new(x - s * 9, G, zc - 8) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), chunk.Name)
	C.spawnCargo(rng:NextNumber() < 0.5 and "TurretAmmoBox" or "GasCan", Vector3.new(x - s * 11, G, zc - 1))
	nest(chunk, 3 + math.min(S.n, 4), Vector3.new(x - s * 6, G, zc), 12, rng, 260)
end
function EV.pileup(chunk, zc, rng) -- cars across the road, one gap
	local gap = rng:NextInteger(1, 4)
	for i = 1, 4 do
		if i ~= gap then C.POI.placeCar(rng, -18 + (i - 1) * 12, G, zc + rng:NextNumber(-10, 10), math.pi / 2 + rng:NextNumber(-0.5, 0.5), chunk) end
	end
	C.POI.placeCar(rng, (gap < 3 and 1 or -1) * 28, G, zc - 26, rng:NextNumber(0, 6.28), chunk)
	C.placeLoot("Loot_Duffel", CFrame.new((gap < 3 and 1 or -1) * 22, G, zc - 16), chunk.Name)
	nest(chunk, 3 + math.min(S.n, 4), Vector3.new(0, G, zc - 12), 18, rng, 280)
end
function EV.bus(chunk, zc, rng) -- a bus on its side of the road, full of people who did not get off
	local s = rng:NextNumber() < 0.5 and -1 or 1
	local m = C.groundPlace("HK_Bus", s * 9, G, zc, math.rad(rng:NextNumber(38, 62)) * s, chunk)
	for _, at in ipairs(m and m.PrimaryPart:GetChildren() or {}) do
		if at:GetAttribute("Kind") == "loot" then C.placeLoot(at:GetAttribute("Tpl"), m.PrimaryPart.CFrame * at.CFrame, chunk.Name) end
	end
	nest(chunk, 5 + math.min(S.n, 4), Vector3.new(-s * 6, G, zc + 14), 12, rng, 270)
end
function EV.stranded(chunk, zc, rng) -- someone with a dead car
	local s = rng:NextNumber() < 0.5 and -1 or 1
	local yaw = s > 0 and 0 or math.pi
	C.POI.placeCar(rng, s * 31, G, zc, yaw + 0.15, chunk)
	fire(chunk, Vector3.new(s * 31, G + 3, zc - 6), 0.35, false)
	local tpl = ({ "R15_Worker_2", "R15_Cook", "R15_Paramedic", "R15_Firefighter", "R15_Hunter" })[rng:NextInteger(1, 5)]
	local at = Vector3.new(s * 25, G, zc + 9)
	local man, say = person(chunk, tpl, CFrame.lookAt(at, at + Vector3.new(-s, 0, 0.6)))
	local want = rng:NextNumber() < 0.5 and "GasCan" or "RepairKit"
	local word = want == "GasCan" and "gas can" or "repair kit"
	local lb = mark(at + Vector3.new(0, 5, 0), "Needs a " .. word, 130)
	chunk.Destroying:Connect(function() if lb then lb:Destroy() end end)
	local pr = prompt(invisible(chunk, at + Vector3.new(0, 2.5, 0), "HelpSpot"), "Give a " .. word, "Stranded driver", 0.8, 11)
	pr.Triggered:Connect(function(p)
		if not api("TakeCarried", p, want) then hint(p, ("They need a %s. Carry one here."):format(word), "locked") return end
		pr:Destroy()
		lb:Destroy()
		say("You're a good person. Here, take this.", 5)
		pay(300 + 100 * S.n)
		local h = hook("DropBag")
		local gift = ({ { { id = "AmmoRifle", q = 60 }, { id = "HealthInjector", q = 1 } }, { { id = "AmmoShotgun", q = 14 }, { id = "HealthInjector", q = 2 } }, { { id = "Ammo9mm", q = 60 }, { id = "FlareGun", q = 1 } } })[rng:NextInteger(1, 3)]
		if h then h:Fire(at + Vector3.new(-s * 3, 0, 2), gift, "Thank you") end
	end)
	whenNear(chunk, at, 60, function() say("Hey! Stop! Please stop!", 4) task.wait(5) if man.Parent then say(("I just need a %s."):format(word), 4) end end)
	if rng:NextNumber() < 0.6 then nest(chunk, 2 + math.min(S.n, 3), Vector3.new(s * 44, G, zc - 24), 8, rng, 90, true) end
end
function EV.trader(chunk, zc, rng) -- a van that sells things
	local s = rng:NextNumber() < 0.5 and -1 or 1
	C.POI.placeCar(rng, s * 31, G, zc, (s > 0 and 0 or math.pi) + 0.08, chunk, "HK_Van")
	lamp(chunk, Vector3.new(s * 25, G + 7, zc), 30)
	local yaw = s > 0 and math.rad(90) or math.rad(-90)
	if rng:NextNumber() < 0.5 then
		post(chunk.Name, Vector3.new(s * 25, G, zc - 3), yaw, { Kit = "Keeper", Callsign = "Mina", R15Template = "NPC_Mina_R15", RoamRadius = 0, Lines = "Ammo, bandages, fuel. I take yen.|I sell to everyone who still pays." })
		service(chunk, Vector3.new(s * 24, G, zc - 5), "trader", "Buy and sell", "Mina")
	else
		post(chunk.Name, Vector3.new(s * 25, G, zc - 3), yaw, { Kit = "Mechanic", Callsign = "Daichi", R15Template = "R15_Mechanic", RoamRadius = 0, Lines = "That truck sounds sick. Let me look.|Yen first. Then I fix it." })
		service(chunk, Vector3.new(s * 24, G, zc - 5), "mechanic", "Fix and upgrade the truck", "Daichi")
	end
	C.spawnCargo("GasCan", Vector3.new(s * 24, G, zc + 7))
end
function EV.fight(chunk, zc, rng) -- Sakura soldiers holding a car against the dead
	local s = rng:NextNumber() < 0.5 and -1 or 1
	C.groundPlace("HK_Jersey", s * 24, G, zc + 2, math.rad(80), chunk)
	S.poster(chunk, "hold", Vector3.new(s * 34, G, zc + 10), 180 - s * 40, 1.2)
	C.groundPlace("TLN_WreckHMV", s * 31, G, zc - 8, rng:NextNumber(0, 6.28), chunk)
	whenNear(chunk, Vector3.new(s * 25, G, zc), 300, function()
		for i = 1, 2 do post(chunk.Name, Vector3.new(s * (26 + i * 2), G, zc - 2 + i * 4), s > 0 and math.rad(90) or math.rad(-90), { Kit = "Sakura", Callsign = Army.callsign("Sakura", rng:NextInteger(1, 9) + i), R15Template = "R15_Sakura_" .. rng:NextInteger(1, 3), Weapon = "Type20", Range = 130, RoamRadius = 6, Lines = "Good timing. Take some of this ammo.|One of us can come with you." }) end
		mob(4 + math.min(S.n, 5), Vector3.new(-s * 14, G, zc - 6), 14, rng, true)
	end)
	C.spawnCargo("TurretAmmoBox", Vector3.new(s * 33, G, zc + 6))
end
function EV.marines(chunk, zc, rng) -- Federation marines, the same trouble
	local s = rng:NextNumber() < 0.5 and -1 or 1
	C.groundPlace("TLN_WreckHMV", s * 30, G, zc + 9, rng:NextNumber(0, 6.28), chunk)
	C.groundPlace("LK_Crate", s * 33, G, zc - 9, 0.4, chunk)
	S.poster(chunk, "ashore", Vector3.new(s * 35, G, zc + 18), 180 - s * 40, 1.2)
	C.groundPlace("HK_Jersey", s * 23, G, zc - 3, math.rad(86), chunk)
	whenNear(chunk, Vector3.new(s * 26, G, zc), 300, function()
		for i = 1, 2 do post(chunk.Name, Vector3.new(s * (25 + i * 2), G, zc + 3 - i * 5), s > 0 and math.rad(90) or math.rad(-90), { Kit = "Federation", Callsign = Army.callsign("Federation", rng:NextInteger(1, 9) + i), R15Template = "R15_Federation_" .. rng:NextInteger(1, 3), Weapon = "M4", Range = 135, RoamRadius = 6, Lines = "Our bird lands in front of the tunnel. We just have to get there.|Take the ammo. One of us can ride with you, just ask." }) end
		mob(4 + math.min(S.n, 5), Vector3.new(-s * 14, G, zc - 8), 14, rng, true)
		radio("Federation marines on the road. They're on our side.", "info")
	end)
	C.spawnCargo("TurretAmmoBox", Vector3.new(s * 32, G, zc - 4))
	C.placeLoot("Loot_AmmoCan", CFrame.new(s * 29, G, zc - 11), chunk.Name)
end
function EV.patrol(chunk, zc, rng) -- Dragon Nation, looking for the truck
	local s = rng:NextNumber() < 0.5 and -1 or 1
	for i = 0, 2 do C.groundPlace("HK_Jersey", s * (28 - i * 9), G, zc + i * 4, math.rad(8 * s), chunk) end
	C.groundPlace("TLN_WreckTruck", s * 29, G, zc - 22, s > 0 and 0.1 or 3, chunk)
	C.placeLoot("Loot_RifleCase", CFrame.new(s * 22, G, zc - 20), chunk.Name)
	S.poster(chunk, "sail", Vector3.new(s * 34, G, zc - 8), 180 - s * 35, 1.2)
	whenNear(chunk, Vector3.new(0, G, zc), 330, function()
		local at = {}
		for i = 1, math.min(4, 2 + math.floor(S.n / 3)) do local x = s * (30 - i * 7) at[i] = CFrame.lookAt(Vector3.new(x, G, zc - 5 - (i % 2) * 5), Vector3.new(x, G, zc + 100)) end
		squad(chunk, { army = "Dragon", at = at, stance = "hostile", leash = 55, skill = 0.8 + S.n * 0.03, onWiped = function() pay(200 + 80 * S.n) end })
		radio("Soldiers on the road. They are not ours.", "urgent")
	end)
end
-- which ones can come up in which loop (weight)
local EVENTS = {
	{ "pack", 1, 5 }, { "crossing", 2, 3 }, { "convoy", 1, 5 }, { "pileup", 1, 4 }, { "bus", 1, 3 }, { "stranded", 2, 4 }, { "trader", 2, 3 }, { "fight", 2, 3 }, { "marines", 2, 3 }, { "patrol", 4, 4 },
}
function S.eventAt(idx)
	local lay = S.layout()
	if idx % 8 ~= 4 or idx > lay.chunks - 5 then return false end
	for d = -1, 1 do if lay.stops[idx + d] or idx + d == lay.ambush then return false end end
	return true
end
local lastEvent
function S.event(chunk, idx, zc)
	local rng = Random.new(S.seed * 77 + idx * 13 + S.n)
	local l = {}
	for _, e in ipairs(EVENTS) do if S.n >= e[2] and e[1] ~= lastEvent then l[#l + 1] = { key = e[1], w = e[3] } end end
	local key = Cfg.pickWeighted(rng, l).key
	lastEvent = key
	chunk:SetAttribute("Event", key)
	local ok, e = pcall(EV[key], chunk, zc, rng)
	if not ok then warn("[HighwayStage] event " .. key .. ": " .. tostring(e)) end
end
S.EV = EV
-- lamps along the road once the shrine is lit
function S.lamps(chunk, zc)
	if not S.helped.shrine then return end
	for _, z in ipairs({ -80, 0, 80 }) do
		for _, s in ipairs({ -1, 1 }) do
			local m = C.groundPlace("Lantern_Kasuga", s * (EDGE + 3.5), C.Land.height(s * (EDGE + 3.5), zc + z), zc + z, 0, chunk)
			if m then lamp(chunk, Vector3.new(s * (EDGE + 3.5), G + 4.5, zc + z), 20) end
		end
	end
end
function S.clearAll()
	for _, ms in pairs(table.clone(S.open)) do ms.stop() end
	for _, q in ipairs(S.squads) do q:destroy() end
	table.clear(S.squads)
	marks:ClearAllChildren()
	lastEvent = nil
	workspace:SetAttribute("Loop_TimerEnds", nil)
end
-- a new loop: what stayed undone is counted, dying costs you someone
function S.advance(reason)
	if reason == "reset" then S.mercyUsed, S.took = false, nil S.publish() return {} end -- the same loop once more, nothing is counted
	for _, p in ipairs(Loop.PEOPLE) do
		local there = false
		for _, k in pairs(S.layout().stops) do if k == p.stop then there = true end end
		if S.n > 1 and there and not S.helped[p.id] then S.missed[p.id] = (S.missed[p.id] or 0) + 1 end
	end
	local lostOne
	if reason == "death" then
		local l = {}
		for _, p in ipairs(Loop.PEOPLE) do if S.helped[p.id] and not (p.id == "union" and S.fought) then l[#l + 1] = p end end
		if #l > 0 then lostOne = l[math.random(1, #l)] S.helped[lostOne.id] = nil S.missed[lostOne.id] = (S.missed[lostOne.id] or 0) + 1 end
	end
	S.n += 1
	S.mercyUsed, S.took = false, nil
	local news = {}
	if lostOne then news[#news + 1] = { "You died. " .. (Loop.NEWS[lostOne.id].no), false } elseif reason == "death" then news[#news + 1] = { "You died out there.", false } end
	for _, id in ipairs(S.news) do if S.helped[id] then news[#news + 1] = { id == "union" and S.fought and Loop.NEWS.union.fight or Loop.NEWS[id].yes, true } end end
	table.clear(S.news)
	if #news < 3 and S.n > 2 then
		for _, p in ipairs(Loop.PEOPLE) do if not S.helped[p.id] and p ~= lostOne and #news < 3 then news[#news + 1] = { Loop.NEWS[p.id].no, false } end end
	end
	S.publish()
	return news
end

---------------------------------------------------------------------------
-- nothing stands inside something else: a bent rail takes the place of the straight one, cars in a queue get room
---------------------------------------------------------------------------
local CARS = { HK_Sedan = true, HK_Hatch = true, HK_Van = true, HK_BoxTruck = true, HK_Bus = true, TLN_WreckHMV = true, TLN_WreckTruck = true }
local function inside(ca, sa, cb, sb) -- how deep two turned boxes are in each other, and which way out along the road
	local d, pen = cb.Position - ca.Position, math.huge
	for _, x in ipairs({ ca.XVector, ca.ZVector, cb.XVector, cb.ZVector, Vector3.yAxis }) do
		local ra = (math.abs(ca.XVector:Dot(x)) * sa.X + math.abs(ca.YVector:Dot(x)) * sa.Y + math.abs(ca.ZVector:Dot(x)) * sa.Z) / 2
		local rb = (math.abs(cb.XVector:Dot(x)) * sb.X + math.abs(cb.YVector:Dot(x)) * sb.Y + math.abs(cb.ZVector:Dot(x)) * sb.Z) / 2
		pen = math.min(pen, ra + rb - math.abs(d:Dot(x)))
	end
	return pen
end
function S.settle(chunk)
	if not chunk.Parent then return end
	local bent, rails, cars = {}, {}, {}
	for _, m in ipairs(chunk:GetDescendants()) do
		if m:IsA("Model") then
			if m.Name == "HK_GuardRailBent" then bent[#bent + 1] = m elseif m.Name == "HK_GuardRail" then rails[#rails + 1] = m
			elseif CARS[m.Name] and not m:FindFirstAncestorWhichIsA("Tool") then local cf, s = m:GetBoundingBox() if cf.UpVector.Y > 0.8 and s.Y < 24 and cf.Position.Y < 24 then cars[#cars + 1] = { m = m, cf = cf, s = s } end end
		end
	end
	for _, b in ipairs(bent) do
		local cb, sb = b:GetBoundingBox()
		if math.abs(cb.Position.Y - 4) < 4 then
			for i = #rails, 1, -1 do
				local cr = rails[i]:GetBoundingBox()
				local d = cr.Position - cb.Position
				if math.abs(d.Z) < math.max(sb.X, sb.Z) * 0.45 and math.abs(d.X) < 5 then -- the bent one stands where the straight one stood
					b:PivotTo(CFrame.new(cr.Position.X - cb.Position.X, 0, cr.Position.Z - cb.Position.Z) * b:GetPivot())
					rails[i]:Destroy() table.remove(rails, i)
					break
				end
			end
		end
	end
	table.sort(cars, function(p, q) return p.s.Magnitude > q.s.Magnitude end)
	for i = 2, #cars do
		local a = cars[i]
		for _ = 1, 3 do
			local hit
			for j = 1, i - 1 do local b = cars[j] if not b.gone and inside(b.cf, b.s * 0.94, a.cf, a.s * 0.94) > 0.5 then hit = b break end end
			if not hit then break end
			local dz = a.cf.Position.Z - hit.cf.Position.Z
			local function reach(c) return (math.abs(c.cf.XVector.Z) * c.s.X + math.abs(c.cf.ZVector.Z) * c.s.Z) / 2 end
			local go = (dz >= 0 and 1 or -1) * (reach(a) + reach(hit) + 1.2 - math.abs(dz))
			if math.abs(go) > 34 then break end
			a.m:PivotTo(CFrame.new(0, 0, go) * a.m:GetPivot())
			a.cf = CFrame.new(0, 0, go) * a.cf
		end
	end
end
return S
