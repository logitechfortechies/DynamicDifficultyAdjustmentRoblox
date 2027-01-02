-- RangeService (ServerScriptService)
--
-- The Sanctuary's shooting range (workspace.Lobby.Range, built by
-- ServerStorage.RangeBuilder). The Sanctuary stays a safe zone everywhere else.
--   * Standing in Range.FiringLine sets the player attribute InRange: guns fire
--     there (WeaponServer, range targets only) and reload for free
--     (WeaponController puts the magazines back on the way out).
--   * Paper targets (Range.Targets) are Humanoid models: a hit knocks the
--     board back for a moment and counts for the shooter.
--   * The console spawns practice anomalies (Range.NPCs): real anomaly models
--     with no brain. They shamble to the stop fence and claw at it; they can't
--     hurt anyone and pay no yen (they're not in workspace.Enemies).
--   * NEXT TYPE / SPAWN UNIQUE: one of the ward's unique anomalies
--     (ServerStorage.RangeAnomalies) with its real HP and its own fence
--     behaviour (the screamer shrieks, the crawler lunges, the gaki spits).

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService      = game:GetService("TweenService")

local lobby = workspace:FindFirstChild("Lobby")
local range = lobby and lobby:WaitForChild("Range", 10)
if not range then return end

local zone     = range:WaitForChild("FiringLine")
local targets  = range:WaitForChild("Targets")
local npcs     = range:WaitForChild("NPCs")
local console  = range:WaitForChild("Console")
local fence    = range:WaitForChild("StopFence")

local okIds, AnimIds = pcall(require, ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("AnimIds", 10))
if not okIds or type(AnimIds) ~= "table" then AnimIds = {} end
local function animId(name)
	local e = AnimIds["Zombie/" .. name]
	if type(e) == "table" then e = e.id end
	return e
end

local MAX_NPCS     = 12
local BUTTON_CD    = 0.6
-- Dec 14 2026: Walker / Runner / Wave use Neon's UGC catalog anomalies (the old generic Anom_* and kit
-- zombies were removed from the lobby)
local BASIC        = { "Anom_Worker", "Anom_Doctor", "Anom_Maid", "Anom_Elder", "Anom_Soldier" }
local RUNNERS      = { "Anom_Runner" }

-- Unique anomalies (copied from the ward's templates). HP matches the ward's
-- EnemyConfig types; at the fence they loop a clip, or repeat a one-shot.
local UNIQUES = {
	{ id = "Anom_Soldier",  name = "Infected soldier",   hp = 170, speed = 6,   walk = "Zombie Walk 2" },
	{ id = "Anom_Brute",    name = "Kegare-oni (brute)", hp = 420, speed = 4,   walk = "Zombie Walk 3", attackSpeed = 0.55 },
	{ id = "Anom_Screamer", name = "Onryo (screamer)",   hp = 70,  speed = 5,   walk = "Zombie Walk 4", oneShot = "Screamer Shriek", every = 5 },
	{ id = "Anom_Crawler",  name = "Haiyori (crawler)",  hp = 70,  speed = 3.5, walk = "Crawler Crawl", idle = "Crawler Idle", oneShot = "Crawler Lunge", every = 3, hit = "Crawler Hit" },
	{ id = "Anom_Gaki",     name = "Gaki (spitter)",     hp = 130, speed = 4.5, walk = "Claw Walk", oneShot = "Gaki Spit", every = 3.5, spit = true },
	{ id = "Anom_Runner",   name = "Track runner",       hp = 100, speed = 14,  walk = "Swarm Run" },
	{ id = "Anom_Mukuro1",  name = "Mukuro (husk)",      hp = 110, speed = 8,   walk = "Claw Walk" },
	{ id = "Anom_Mukuro3",  name = "Mukuro (all fours)", hp = 75,  speed = 11,  walk = "Mukuro Gallop", idle = "Mukuro Crouch", attack = "Mukuro Pounce" },
	{ id = "Anom_Worker",   name = "Tobi worker",        hp = 100, speed = 4.5 },
	{ id = "Anom_Doctor",   name = "Doctor",             hp = 100, speed = 4.5 },
	{ id = "Anom_Maid",     name = "Housekeeper",        hp = 100, speed = 4.5 },
	{ id = "Anom_Elder",    name = "Obaa-san",           hp = 100, speed = 3.5 },
}
local uniqueFolder = game:GetService("ServerStorage"):FindFirstChild("RangeAnomalies")
local available = {}
for _, u in ipairs(UNIQUES) do
	if uniqueFolder and uniqueFolder:FindFirstChild(u.id) then table.insert(available, u) end
end
local selected = 1

local stats = {}   -- player -> { hits, kills, bestDrill }
local drill = { active = false, player = nil, endsAt = 0, hits = 0, heads = 0, bestName = nil, bestScore = 0 }
local drillRewardCd = {}
local ServerStorage = game:GetService("ServerStorage")
local gameHint = ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Remotes"):WaitForChild("GameHint")

---------------------------------------------------------------------------
-- Firing line zone
---------------------------------------------------------------------------
local function inZone(pos)
	local rel = zone.CFrame:PointToObjectSpace(pos)
	local h = zone.Size / 2
	return math.abs(rel.X) <= h.X and math.abs(rel.Y) <= h.Y and math.abs(rel.Z) <= h.Z
end

task.spawn(function()
	while true do
		for _, p in ipairs(Players:GetPlayers()) do
			local char = p.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local inside = root ~= nil and hum ~= nil and hum.Health > 0 and p:GetAttribute("InGame") ~= true and inZone(root.Position)
			if (p:GetAttribute("InRange") == true) ~= inside then
				p:SetAttribute("InRange", inside or nil)
			end
		end
		task.wait(0.2)
	end
end)

Players.PlayerRemoving:Connect(function(p) stats[p] = nil end)

local function credit(model, field)
	local uid = model:GetAttribute("LastHitBy")
	local p = type(uid) == "number" and Players:GetPlayerByUserId(uid)
	if not p then return end
	stats[p] = stats[p] or { hits = 0, kills = 0 }
	stats[p][field] += 1
end

---------------------------------------------------------------------------
-- Paper targets: a hit knocks the board back for a moment. While practice
-- anomalies are on the range every board folds down (and stops taking hits),
-- so the boards don't soak up shots meant for them.
---------------------------------------------------------------------------
local DOWN       = CFrame.Angles(math.rad(85), 0, 0) -- falls away from the shooter
local TWEEN_DOWN = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TWEEN_UP   = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local lowered = false
local boards = {}

local function settle(st)
	local wantDown = lowered or st.hit
	if wantDown == st.isDown then return end
	st.isDown = wantDown
	TweenService:Create(st.hinge, wantDown and TWEEN_DOWN or TWEEN_UP, { CFrame = wantDown and st.upCF * DOWN or st.upCF }):Play()
	for _, p in ipairs(st.parts) do p.CanQuery = not wantDown end
end

local function setupTarget(m)
	local hum = m:FindFirstChildOfClass("Humanoid")
	local hinge = m:FindFirstChild("Hinge")
	if not hum or not hinge or boards[m] then return end
	local st = { hinge = hinge, upCF = hinge.CFrame, hit = false, isDown = false, parts = {} }
	for _, p in ipairs(m:GetChildren()) do
		if p:IsA("BasePart") and p:GetAttribute("RangeTarget") then table.insert(st.parts, p) end
	end
	boards[m] = st
	local last = hum.Health
	hum.HealthChanged:Connect(function(h)
		if h >= last then last = h return end
		last = hum.MaxHealth
		hum.Health = hum.MaxHealth
		if st.hit or st.isDown then return end
		credit(m, "hits")
		if drill.active and drill.player then
			local uid = m:GetAttribute("LastHitBy")
			if uid == drill.player.UserId then
				drill.hits += 1
				if m:GetAttribute("LastHitZone") == "Head" then drill.heads += 1 end
			end
		end
		st.hit = true
		settle(st)
		task.delay(drill.active and 0.55 or 1.6, function()
			st.hit = false
			settle(st)
		end)
	end)
	m.AncestryChanged:Connect(function() if not m.Parent then boards[m] = nil end end)
	settle(st)
end
for _, m in ipairs(targets:GetChildren()) do setupTarget(m) end
targets.ChildAdded:Connect(setupTarget)

local function updateLowered()
	local want = #npcs:GetChildren() > 0
	if want == lowered then return end
	lowered = want
	for _, st in pairs(boards) do settle(st) end
end
npcs.ChildAdded:Connect(updateLowered)
npcs.ChildRemoved:Connect(function() task.defer(updateLowered) end)

---------------------------------------------------------------------------
-- Practice anomalies
---------------------------------------------------------------------------
local G = (zone.Position.Y - zone.Size.Y / 2)
local mesh = fence:FindFirstChild("Mesh")
local fenceZ = mesh and mesh.Position.Z or (zone.Position.Z + 16)
local spawnZ = range:GetAttribute("SpawnZ") or (fenceZ + 25)
local minX = mesh and (mesh.Position.X - mesh.Size.X / 2 + 3) or (zone.Position.X - zone.Size.X / 2)
local maxX = mesh and (mesh.Position.X + mesh.Size.X / 2 - 3) or (zone.Position.X + zone.Size.X / 2)

local function basicSpec(runner)
	local list = {}
	for _, n in ipairs(runner and RUNNERS or BASIC) do
		local t = uniqueFolder and uniqueFolder:FindFirstChild(n)
		if t then table.insert(list, t) end
	end
	if #list == 0 and runner then
		for _, n in ipairs(BASIC) do
			local t = uniqueFolder and uniqueFolder:FindFirstChild(n)
			if t then table.insert(list, t) end
		end
	end
	if #list == 0 then return nil end
	return {
		template = list[math.random(1, #list)],
		hp = runner and 70 or 100,
		speed = runner and 13 or 4.5,
		walk = runner and "Swarm Run" or "Claw Walk",
	}
end

local function uniqueSpec()
	local u = available[selected]
	if not u then return nil end
	return {
		template = uniqueFolder[u.id], hp = u.hp, speed = u.speed,
		walk = u.walk or "Claw Walk",
		oneShot = u.oneShot, every = u.every, idle = u.idle, hit = u.hit,
		attackSpeed = u.attackSpeed, attack = u.attack, spit = u.spit,
	}
end

local function play(animator, name, looped, priority, speed)
	local id = animId(name)
	if not id then return nil end
	local a = Instance.new("Animation")
	a.AnimationId = id
	local ok, tr = pcall(animator.LoadAnimation, animator, a)
	if not ok or not tr then return nil end
	tr.Looped = looped
	tr.Priority = priority or Enum.AnimationPriority.Movement
	tr:Play(0.2, 1, speed or 1)
	return tr
end

-- the gaki's spit: a glob of Kegare ichor that splats on the stop fence
local function spitGlob(m)
	local head = m:FindFirstChild("Head")
	if not head then return end
	local glob = Instance.new("Part")
	glob.Name = "Ichor"
	glob.Shape = Enum.PartType.Ball
	glob.Size = Vector3.new(0.7, 0.7, 0.7)
	glob.Material = Enum.Material.Glass
	glob.Color = Color3.fromRGB(26, 10, 18)
	glob.Anchored = true
	glob.CanCollide = false
	glob.CanQuery = false
	glob.CanTouch = false
	glob.CFrame = head.CFrame
	glob.Parent = range
	local hitAt = Vector3.new(head.Position.X + (math.random() - 0.5) * 2, head.Position.Y + 0.3, fenceZ - 0.15)
	TweenService:Create(glob, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = hitAt }):Play()
	task.delay(0.3, function()
		glob.Shape = Enum.PartType.Cylinder
		glob.Size = Vector3.new(0.08, 1.8, 1.8)
		glob.CFrame = CFrame.new(hitAt) * CFrame.Angles(0, math.rad(90), 0)
		TweenService:Create(glob, TweenInfo.new(2.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 1), { Transparency = 1, Size = Vector3.new(0.08, 2.4, 2.4) }):Play()
		task.delay(3.6, function() glob:Destroy() end)
	end)
end

local function spawnNpc(spec)
	if not spec or #npcs:GetChildren() >= MAX_NPCS then return false end
	local m = spec.template:Clone()
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("ProximityPrompt") or d:IsA("BillboardGui") then d:Destroy() end
	end
	local hum = m:FindFirstChildOfClass("Humanoid")
	local root = m:FindFirstChild("HumanoidRootPart")
	if not hum or not root then m:Destroy() return false end
	m.Name = "Practice_" .. m.Name
	hum.MaxHealth = spec.hp
	hum.Health = spec.hp
	hum.WalkSpeed = spec.speed
	hum.BreakJointsOnDeath = false
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	local x = minX + math.random() * (maxX - minX)
	local cf, size = m:GetBoundingBox()
	local lift = root.Position.Y - (cf.Position.Y - size.Y / 2)
	m:PivotTo(CFrame.lookAt(Vector3.new(x, G + lift, spawnZ), Vector3.new(x, G + lift, fenceZ)))
	m.Parent = npcs
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") and p:CanSetNetworkOwnership() then p:SetNetworkOwner(nil) end
	end
	local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)
	local walk = play(animator, spec.walk, true, Enum.AnimationPriority.Movement)
	local goal = Vector3.new(x + (math.random() - 0.5) * 2, G, fenceZ + 2.2)
	hum:MoveTo(goal)
	local alive = true
	local lastH = hum.Health
	hum.HealthChanged:Connect(function(h)
		if h < lastH and h > 0 and alive then
			play(animator, spec.hit or ("Zombie Hit " .. math.random(1, 3)), false, Enum.AnimationPriority.Action)
		end
		lastH = h
	end)
	-- walk to the fence (MoveTo gives up after 8s, so keep nudging), then act there
	task.spawn(function()
		local t0 = os.clock()
		while alive and m.Parent and (Vector3.new(root.Position.X, G, root.Position.Z) - goal).Magnitude > 2.5 and os.clock() - t0 < 40 do
			hum:MoveTo(goal)
			task.wait(1)
		end
		if not (alive and m.Parent) then return end
		if walk then walk:Stop(0.3) end
		if spec.oneShot then
			-- an idle loop under the one-shots, so they never stand in the bind pose
			play(animator, spec.idle or "Claw Idle", true, Enum.AnimationPriority.Idle)
			while alive and m.Parent do
				play(animator, spec.oneShot, false, Enum.AnimationPriority.Action)
				if spec.spit then
					task.delay(0.45, function() if alive and m.Parent then spitGlob(m) end end)
				end
				task.wait(spec.every + math.random())
			end
		else
			play(animator, spec.attack or spec.attackSpeed and "Zombie Attack" or ({ "Claw Slash R", "Claw Slash L", "Claw Slam" })[math.random(3)], true, Enum.AnimationPriority.Action, spec.attackSpeed or 0.8)
		end
	end)
	hum.Died:Once(function()
		alive = false
		credit(m, "kills")
		for _, tr in ipairs(animator:GetPlayingAnimationTracks()) do tr:Stop(0.1) end
		hum:ChangeState(Enum.HumanoidStateType.Physics)
		hum.PlatformStand = true
		local away = Vector3.new(0, 0.4, 1).Unit
		root:ApplyImpulse(away * root.AssemblyMass * 24)
		task.delay(4, function()
			for _, d in ipairs(m:GetDescendants()) do
				if (d:IsA("BasePart") or d:IsA("Decal")) and d.Transparency < 1 then
					TweenService:Create(d, TweenInfo.new(1), { Transparency = 1 }):Play()
				end
			end
			task.wait(1.1)
			m:Destroy()
		end)
	end)
	return true
end

-- the SPAWN UNIQUE prompt names the anomaly it will send
local uniquePrompt = console:FindFirstChild("SpawnUnique") and console.SpawnUnique:FindFirstChildOfClass("ProximityPrompt")
local function showSelected()
	local u = available[selected]
	if uniquePrompt then
		uniquePrompt.ObjectText = u and ("%s \u{00B7} %d HP"):format(u.name, u.hp) or "no unique anomalies"
		uniquePrompt.Enabled = u ~= nil
	end
end
showSelected()

local lastPress = {}
local function press(player, kind)
	local now = os.clock()
	if now - (lastPress[player] or 0) < BUTTON_CD then return end
	lastPress[player] = now
	if kind == "SpawnWalker" then spawnNpc(basicSpec(false))
	elseif kind == "SpawnRunner" then spawnNpc(basicSpec(true))
	elseif kind == "SpawnWave" then
		task.spawn(function()
			for i = 1, 5 do
				if not spawnNpc(basicSpec(i == 5)) then break end
				task.wait(0.6)
			end
		end)
	elseif kind == "NextUnique" then
		if #available > 0 then selected = selected % #available + 1 end
		showSelected()
	elseif kind == "SpawnUnique" then
		spawnNpc(uniqueSpec())
	elseif kind == "Clear" then
		for _, m in ipairs(npcs:GetChildren()) do m:Destroy() end
	elseif kind == "TimedDrill" then
		if drill.active then
			gameHint:FireClient(player, "A 30s Timed Drill is already running!", "info")
			return
		end
		for _, m in ipairs(npcs:GetChildren()) do m:Destroy() end
		lowered = false
		for _, st in pairs(boards) do st.hit = false; settle(st) end
		drill.active = true
		drill.player = player
		drill.hits = 0
		drill.heads = 0
		drill.endsAt = os.clock() + 30
		gameHint:FireClient(player, "TIMED DRILL STARTED (30s) — Hit as many paper targets as you can!", "info")
		task.spawn(function()
			while drill.active and os.clock() < drill.endsAt do task.wait(0.2) end
			if not drill.active then return end
			drill.active = false
			local p = drill.player
			local score = drill.hits * 10 + drill.heads * 5
			if p and p.Parent then
				stats[p] = stats[p] or { hits = 0, kills = 0, bestDrill = 0 }
				local isPB = score > (stats[p].bestDrill or 0)
				if isPB then stats[p].bestDrill = score end
				if score > drill.bestScore then drill.bestScore = score; drill.bestName = p.DisplayName end
				local msg = ("DRILL COMPLETE: %d hits (%d headshots) · Score %d%s"):format(drill.hits, drill.heads, score, isPB and " · NEW BEST!" or "")
				if score >= 80 and os.clock() - (drillRewardCd[p] or 0) >= 180 then
					drillRewardCd[p] = os.clock()
					local hooks = ServerStorage:FindFirstChild("GameHooks")
					if hooks then
						local ay = hooks:FindFirstChild("AddYen"); if ay then ay:Fire(p, 150) end
						local ax = hooks:FindFirstChild("AddXP"); if ax then ax:Fire(p, 50, "RANGE DRILL") end
					end
					msg = msg .. " (+150 ¥, +50 XP)"
				end
				gameHint:FireClient(p, msg, "info")
			end
			drill.player = nil
		end)
	end
end
Players.PlayerRemoving:Connect(function(p) lastPress[p] = nil end)

for _, d in ipairs(console:GetDescendants()) do
	if d:IsA("ProximityPrompt") then
		local kind = d.Parent:GetAttribute("RangeButton")
		d.Triggered:Connect(function(player) press(player, kind) end)
	end
end

---------------------------------------------------------------------------
-- Scoreboard
---------------------------------------------------------------------------
local board = console:FindFirstChild("Board")
local text = board and board:FindFirstChild("ScoreText", true)
if text then
	task.spawn(function()
		while true do
			local u = available[selected]
			local drillLine = drill.active and ("TIMED DRILL: %ds LEFT · %d HITS"):format(math.max(0, math.ceil(drill.endsAt - os.clock())), drill.hits)
				or (drill.bestName and ("DRILL RECORD: %s (%d pts)"):format(drill.bestName, drill.bestScore) or "TIMED DRILL: PRESS AMBER BUTTON")
			local lines = {
				"SANCTUARY RANGE",
				drillLine,
				("anomalies: %d / %d  |  unique: %s"):format(#npcs:GetChildren(), MAX_NPCS, u and u.name or "none"),
				"",
			}
			local list = {}
			for p, s in pairs(stats) do
				if p.Parent then table.insert(list, { p.DisplayName, s.hits, s.kills }) end
			end
			table.sort(list, function(a, b) return a[2] + a[3] * 5 > b[2] + b[3] * 5 end)
			for i = 1, math.min(5, #list) do
				local e = list[i]
				table.insert(lines, ("%-14s %4d hits  %3d kills"):format(e[1]:sub(1, 14), e[2], e[3]))
			end
			if #list == 0 then table.insert(lines, "step onto the line to shoot") end
			text.Text = table.concat(lines, "\n")
			task.wait(0.5)
		end
	end)
end

print("[RangeService] Active.")
