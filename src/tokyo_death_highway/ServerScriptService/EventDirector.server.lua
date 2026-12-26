if workspace:GetAttribute("MatchMode") == "Endless" or workspace:GetAttribute("PlaceMode") == "Endless" or game.PlaceId == 85800212472359 then return end
-- EventDirector (server, match place, Survival only): run events across the whole ward (Nov 17 2026).
-- Every 3.5-6 minutes while survivors are deployed, one of:
--   BLACKOUT      the ward's power dies for 60 s: street, shop and arcade lights off, the big
--                 screen dark, the night closes in
--   FOG SURGE     the fog rolls in to 80 studs for 70 s and roaming packs come out of it
--   SUPPLY DROP   a flare-marked crate lands 70-220 studs from the squad; the flare draws a horde
--   BOUNTY        a named Kegare-oni (mini-boss, x3 HP) walks a district; whoever is near when it
--                 dies gets a yen bounty
-- Event spots cover the whole map (Hoshizora, Sakuragaoka, convoy yard, hospital, city, market,
-- Sakura Park, the old bridge, the old town, the castle). Workspace attribute WardEvent = name
-- while an event runs. Studio QA: set Workspace attribute QA_WardEvent to an event name.

local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local Debris = game:GetService("Debris")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")

local PlaceConfig = require(RS:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("PlaceConfig"))
if not PlaceConfig.isMatch() then return end

local hooks = ServerStorage:WaitForChild("GameHooks")
local gameHint = RS.HorrorGame:WaitForChild("Remotes"):WaitForChild("GameHint")

do
	local t0 = os.clock()
	while workspace:GetAttribute(PlaceConfig.MODE_ATTRIBUTE) == nil and os.clock() - t0 < 10 do task.wait(0.2) end
end
if workspace:GetAttribute(PlaceConfig.MODE_ATTRIBUTE) == "Campaign" then return end

local SPOTS = {
	{ "Hoshizora crossing", Vector3.new(345, 6, -40) }, { "Hoshizora north", Vector3.new(345, 6, -140) },
	{ "Hoshizora south", Vector3.new(345, 6, 100) }, { "Sakuragaoka lane 1", Vector3.new(290, 6, 300) },
	{ "Sakuragaoka lane 2", Vector3.new(300, 6, 410) }, { "Sakuragaoka lane 3", Vector3.new(250, 6, 490) },
	{ "the convoy yard", Vector3.new(280, 6, 200) }, { "the hospital plaza", Vector3.new(90, 8, -241) },
	{ "Kamiyama Street", Vector3.new(0, 4, 6) }, { "Market Row", Vector3.new(-99, 4, 180) },
	{ "Sakura Park", Vector3.new(-196, 4, -94) }, { "the old bridge", Vector3.new(-340, 3, 279) },
	{ "the old town", Vector3.new(-560, -24, 250) }, { "the castle plaza", Vector3.new(-497, -24, 6) },
}

local function deployedRoots()
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p:GetAttribute("InGame") == true then
			local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if r then table.insert(list, r) end
		end
	end
	return list
end

local function hintAll(text, kind)
	for _, p in ipairs(Players:GetPlayers()) do
		if p:GetAttribute("InGame") == true then gameHint:FireClient(p, text, kind) end
	end
end

local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude
local function ground(pos)
	rp.FilterDescendantsInstances = { workspace.Enemies, workspace:FindFirstChild("Allies") or workspace.Enemies }
	local hit = workspace:Raycast(pos + Vector3.new(0, 30, 0), Vector3.new(0, -90, 0), rp)
	return hit and hit.Position or pos
end

-- spots between minD and maxD from the nearest survivor (fallback: the closest one)
local function pickSpot(minD, maxD)
	local roots = deployedRoots()
	if #roots == 0 then return nil end
	local ok, best, bestD = {}, nil, math.huge
	for _, s in ipairs(SPOTS) do
		local near = math.huge
		for _, r in ipairs(roots) do near = math.min(near, (r.Position - s[2]).Magnitude) end
		if near >= minD and near <= maxD then table.insert(ok, s) end
		if near < bestD and near >= minD * 0.5 then best, bestD = s, near end
	end
	if #ok > 0 then return ok[math.random(1, #ok)] end
	return best
end

local function horde(pos, n)
	local h = hooks:FindFirstChild("SpawnHorde")
	if h then h:Fire(pos, n) end
	if _G.ReportEnemyNoise then pcall(_G.ReportEnemyNoise, pos, 120) end
end

local EVENTS = {}

-- ---------------------------------------------------------------- BLACKOUT
function EVENTS.BLACKOUT()
	local saved = { Brightness = Lighting.Brightness, ExposureCompensation = Lighting.ExposureCompensation, FogEnd = Lighting.FogEnd }
	local lights = {}
	for _, root in ipairs({ workspace:FindFirstChild("WardDistricts") }) do
		for _, d in ipairs(root:GetDescendants()) do
			if (d:IsA("PointLight") or d:IsA("SpotLight") or d:IsA("SurfaceLight")) and d.Enabled then
				d.Enabled = false
				table.insert(lights, d)
			end
		end
	end
	workspace:SetAttribute("WardScreenMode", "off")
	TweenService:Create(Lighting, TweenInfo.new(2.5), { Brightness = saved.Brightness * 0.35, ExposureCompensation = saved.ExposureCompensation - 0.8, FogEnd = saved.FogEnd * 0.7 }):Play()
	hintAll("BLACKOUT - the ward's power just died. Stay tight and watch your flashlight beam.", "locked")
	task.wait(60)
	TweenService:Create(Lighting, TweenInfo.new(4), saved):Play()
	for _, l in ipairs(lights) do if l.Parent then l.Enabled = true end end
	workspace:SetAttribute("WardScreenMode", nil)
	hintAll("The power is back. For now.", "info")
end

-- ---------------------------------------------------------------- FOG SURGE
function EVENTS.FOG()
	local savedEnd, savedStart = Lighting.FogEnd, Lighting.FogStart
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	local savedDensity = atm and atm.Density
	TweenService:Create(Lighting, TweenInfo.new(6), { FogEnd = 80, FogStart = 6 }):Play()
	if atm then TweenService:Create(atm, TweenInfo.new(6), { Density = math.min(0.75, (savedDensity or 0.4) + 0.3) }):Play() end
	hintAll("FOG SURGE - the Kegare fog is rolling in. Stay close to your squad.", "locked")
	for i = 1, 3 do
		task.wait(18)
		local s = pickSpot(60, 160)
		if s then horde(ground(s[2]), 3) end
	end
	task.wait(16)
	TweenService:Create(Lighting, TweenInfo.new(8), { FogEnd = savedEnd, FogStart = savedStart }):Play()
	if atm and savedDensity then TweenService:Create(atm, TweenInfo.new(8), { Density = savedDensity }):Play() end
	hintAll("The fog is lifting.", "info")
end

-- ---------------------------------------------------------------- SUPPLY DROP
function EVENTS.SUPPLY()
	local s = pickSpot(70, 220)
	if not s then return end
	local pos = ground(s[2] + Vector3.new(math.random(-8, 8), 0, math.random(-8, 8)))
	local src
	for _, c in ipairs(workspace.LootContainers:GetChildren()) do
		if c.Name == "SupplyCrate" and c:GetAttribute("LootTable") then src = c break end
	end
	if not src then return end
	local crate = src:Clone()
	local bcf, size = crate:GetBoundingBox()
	local off = crate:GetPivot().Y - (bcf.Y - size.Y / 2)
	crate:PivotTo(CFrame.new(pos.X, pos.Y + off, pos.Z) * crate:GetPivot().Rotation)
	crate:SetAttribute("MapPos", crate:GetPivot().Position)
	crate:SetAttribute("SupplyDrop", true)
	crate.Parent = workspace.LootContainers
	-- red flare: light, smoke, beacon
	local flare = Instance.new("Part")
	flare.Name = "SupplyFlare"
	flare.Anchored = true
	flare.CanCollide = false
	flare.CanQuery = false
	flare.Material = Enum.Material.Neon
	flare.Color = Color3.fromRGB(255, 40, 30)
	flare.Size = Vector3.new(0.4, 0.4, 1.2)
	flare.CFrame = CFrame.new(pos + Vector3.new(size.X / 2 + 1.5, 0.3, 0))
	local pl = Instance.new("PointLight")
	pl.Color = flare.Color
	pl.Range = 26
	pl.Brightness = 3
	pl.Parent = flare
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(220, 50, 40))
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 9) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	smoke.Lifetime = NumberRange.new(5, 8)
	smoke.Rate = 12
	smoke.Speed = NumberRange.new(4, 7)
	smoke.Acceleration = Vector3.new(1.5, 2, 0)
	smoke.Parent = flare
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(160, 40)
	bb.StudsOffset = Vector3.new(0, 9, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 700
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
	t.TextScaled = true
	t.TextColor3 = Color3.fromRGB(255, 90, 70)
	t.TextStrokeTransparency = 0.3
	t.Text = "▼ SUPPLY DROP"
	t.Parent = bb
	bb.Parent = flare
	flare.Parent = workspace
	hintAll(("SUPPLY DROP - a SDF crate came down near %s. The flare will draw them in."):format(s[1]), "info")
	task.delay(20, function() if crate.Parent then horde(pos, 4) end end)
	task.delay(240, function()
		if flare.Parent then flare:Destroy() end
		if crate.Parent then crate:Destroy() end
	end)
	task.wait(60)
end

-- ---------------------------------------------------------------- BOUNTY (mini-boss)
local BOUNTY_NAMES = { "THE BUTCHER OF HOSHIZORA", "THE LANDLORD", "THE NIGHT CONDUCTOR", "THE WARDEN'S SON", "THE PRIEST WITHOUT A FACE" }
local BOUNTY_YEN = 600
function EVENTS.BOUNTY()
	local s = pickSpot(100, 260)
	local spawnAnomaly = hooks:FindFirstChild("SpawnAnomaly")
	if not s or not spawnAnomaly then return end
	local pos = ground(s[2]) + Vector3.new(0, 3, 0)
	local added
	local conn = workspace.Enemies.ChildAdded:Connect(function(m) if not added and m.Name == "Anom_Brute" then added = m end end)
	spawnAnomaly:Fire(CFrame.new(pos), "Anom_Brute", "Tank", true)
	local t0 = os.clock()
	while not added and os.clock() - t0 < 3 do task.wait(0.1) end
	conn:Disconnect()
	if not added then return end
	local hum = added:WaitForChild("Humanoid", 2)
	if not hum then return end
	task.wait(0.2)
	local name = BOUNTY_NAMES[math.random(1, #BOUNTY_NAMES)]
	local mh = (added:GetAttribute("MaxHealth") or hum.MaxHealth) * 3
	added:SetAttribute("MaxHealth", mh)
	added:SetAttribute("Boss", name)
	hum.MaxHealth = mh
	hum.Health = mh
	local bb = Instance.new("BillboardGui")
	bb.Name = "BountyTag"
	bb.Size = UDim2.fromOffset(260, 46)
	bb.StudsOffset = Vector3.new(0, 4.5, 0)
	bb.MaxDistance = 220
	local tl = Instance.new("TextLabel")
	tl.BackgroundTransparency = 1
	tl.Size = UDim2.fromScale(1, 0.6)
	tl.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
	tl.TextScaled = true
	tl.TextColor3 = Color3.fromRGB(255, 70, 60)
	tl.TextStrokeTransparency = 0.3
	tl.Text = name
	tl.Parent = bb
	local bar = Instance.new("Frame")
	bar.Position = UDim2.fromScale(0.1, 0.72)
	bar.Size = UDim2.fromScale(0.8, 0.14)
	bar.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
	bar.BorderSizePixel = 0
	bar.Parent = bb
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(200, 30, 30)
	fill.BorderSizePixel = 0
	fill.Parent = bar
	bb.Adornee = added:FindFirstChild("Head")
	bb.Parent = added
	hum.HealthChanged:Connect(function(h) fill.Size = UDim2.fromScale(math.clamp(h / mh, 0, 1), 1) end)
	hintAll(("BOUNTY - %s is walking %s. ¥%d to everyone near when it falls."):format(name, s[1], BOUNTY_YEN), "locked")
	hum.Died:Once(function()
		local at = added:GetPivot().Position
		local addYen = hooks:FindFirstChild("AddYen")
		for _, p in ipairs(Players:GetPlayers()) do
			local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if r and (r.Position - at).Magnitude < 140 and p:GetAttribute("InGame") == true then
				if addYen then addYen:Fire(p, BOUNTY_YEN) end
				gameHint:FireClient(p, ("BOUNTY CLAIMED - %s is down. +¥%d"):format(name, BOUNTY_YEN), "info")
			end
		end
	end)
	task.wait(60)
end

-- ---------------------------------------------------------------- GUNSHIP (Nov 23 2026)
-- Raijin 1-1 answers the radio: GunshipService picks a building the dead are crowding near the
-- squad, brings it down with Hellfires and rakes the pack with the door gun.
function EVENTS.GUNSHIP()
	local h = hooks:FindFirstChild("CallGunship")
	if not h then return end
	h:Fire(nil, "event")
	task.wait(2)
	local t0 = os.clock()
	while workspace:GetAttribute("GunshipBusy") and os.clock() - t0 < 60 do task.wait(1) end
end

local ORDER = { "SUPPLY", "GUNSHIP", "BLACKOUT", "BOUNTY", "FOG", "GUNSHIP" }
local busy = false
local function runEvent(name)
	if busy or not EVENTS[name] then return end
	busy = true
	workspace:SetAttribute("WardEvent", name)
	local ok, err = pcall(EVENTS[name])
	if not ok then warn("[EventDirector] " .. name .. ": " .. tostring(err)) end
	workspace:SetAttribute("WardEvent", nil)
	busy = false
end

if game:GetService("RunService"):IsStudio() then
	workspace:GetAttributeChangedSignal("QA_WardEvent"):Connect(function()
		local n = workspace:GetAttribute("QA_WardEvent")
		if type(n) == "string" and EVENTS[n] then task.spawn(runEvent, n) end
	end)
end

task.spawn(function()
	local idx = math.random(1, #ORDER)
	local nextAt = os.clock() + 150
	while true do
		task.wait(2)
		if #deployedRoots() == 0 then
			nextAt = os.clock() + 150
		elseif os.clock() >= nextAt and not busy then
			local candidate = ORDER[idx % #ORDER + 1]
			-- Respect AIDirector's Relax phase so harsh world events don't cancel a breather
			if workspace:GetAttribute("DirectorPhase") == "Relax" and (candidate == "BLACKOUT" or candidate == "FOG" or candidate == "BOUNTY") then
				nextAt = os.clock() + 20
			else
				idx = idx % #ORDER + 1
				task.spawn(runEvent, ORDER[idx])
				nextAt = os.clock() + math.random(210, 360)
			end
		end
	end
end)

print("[EventDirector] Active - blackout, fog surge, supply drop, bounty, gunship")
