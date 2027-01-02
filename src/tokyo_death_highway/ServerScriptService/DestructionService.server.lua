--!nocheck
-- DestructionService (server, match place) - Nov 23 2026
--
-- Alex: "make sure all buildings are destructible by explosives or ammos".
--  * Buildings: every model in workspace.WardDistricts.<district>.Buildings (and its Block_ folders)
--    plus any model tagged "Destructible". HP comes from the facade (W x H x HP_PER_AREA).
--  * Bullets: WeaponServer fires GameHooks.WorldShot(player, part, pos, normal, damage) for every
--    hit that isn't a character; a building takes damage x BULLET_FACTOR, a barrel the full damage.
--  * Explosions: _G.TLN_Explode(pos, opts) or GameHooks.Explode:Fire(pos, opts)
--      opts = { radius, damage (anomalies), building (to buildings), player (who caused it),
--               kind = "missile" | "grenade" | "barrel", hurtPlayers (max to survivors), noise }
--  * At 75 / 50 / 25 % HP (and under every big blast) a breach is blown into the wall where it was
--    hit: scorched hole, broken edge, rebar, fire then smoke. At 0 the building comes down: clients
--    animate the fall (DestructionClient), anomalies inside are crushed, survivors inside get hurt,
--    and a rubble mound stays. Buildings holding an objective (RESIST, prompts, scripts, attribute
--    Reinforced) take breaches but never fall, so the campaign and extraction always work.
--  * Ruins rebuild after RESTORE_AFTER s once no survivor is within RESTORE_CLEAR studs.
--  * Explosive barrels (attribute ExplosiveBarrel or tag): BARREL_HP, chain reactions, respawn.
--  * Hand grenades (item "Grenade"): remote ThrowGrenade(aimDir) from GrenadeClient ([G] when there is
--    nothing staggered to grab). Server checks and spends the grenade, throws a physics grenade
--    (TLN_Grenade, our Blender model), fuse FUSE s. Player attribute Grenades = how many you carry.
-- Studio QA: Workspace attribute QA_Explode = "x,y,z" blows a missile-sized hole there.

local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local SS = game:GetService("ServerStorage")
local CS = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local PlaceConfig = require(Modules:WaitForChild("PlaceConfig"))
if not PlaceConfig.isMatch() then return end
local EnemyBrain = require(Modules:WaitForChild("EnemyBrain"))

local BULLET_FACTOR = 0.6 -- weapon damage is per-hit vs ~100 HP anomalies: a rifle mag chips a breach, a building needs explosives or a lot of lead
local HP_PER_AREA = 0.45
local HP_MIN, HP_MAX = 350, 2600
local MAX_BREACHES = 8
local COLLAPSE_TIME = 4.2
local RESTORE_AFTER = 540
local RESTORE_CLEAR = 180
local BARREL_HP = 40
local BARREL_RESPAWN = 240
local RESIST = { WK_Arcade = true, WK_Underpass = true, MoriHouse = true, HoshizoraVision = true }

---------------------------------------------------------------------------- plumbing
local Remotes = HG:WaitForChild("Remotes")
local fx = Remotes:FindFirstChild("DestructionFx") or Instance.new("RemoteEvent")
fx.Name = "DestructionFx"
fx.Parent = Remotes
local hooks = SS:WaitForChild("GameHooks")
local function hook(name)
	local h = hooks:FindFirstChild(name)
	if not h then
		h = Instance.new("BindableEvent")
		h.Name = name
		h.Parent = hooks
	end
	return h
end
local worldShot = hook("WorldShot")
local explodeHook = hook("Explode")
local collapsedHook = hook("BuildingCollapsed") -- (model, attacker) for rewards / director

local store = SS:FindFirstChild("_DownBuildings") or Instance.new("Folder")
store.Name = "_DownBuildings"
store.Parent = SS
local ruins = workspace:FindFirstChild("Ruins") or Instance.new("Folder")
ruins.Name = "Ruins"
ruins.Parent = workspace

local ServerInventory = require(Modules:WaitForChild("ServerInventory"))
local throwRemote = Remotes:FindFirstChild("ThrowGrenade") or Instance.new("RemoteEvent")
throwRemote.Name = "ThrowGrenade"
throwRemote.Parent = Remotes
local FUSE = 2.3

local function now() return workspace:GetServerTimeNow() end
local function noise(pos, r)
	if _G.ReportEnemyNoise then pcall(_G.ReportEnemyNoise, pos, r) end
end

---------------------------------------------------------------------------- registry
local B = {} -- model -> state
local owner = {} -- collider part -> model
local allCols = {} -- every collider (for blast queries)
local colsDirty = true
local blastParams = OverlapParams.new()
blastParams.FilterType = Enum.RaycastFilterType.Include

local function mainColor(m)
	local best, area = nil, 0
	local vis = m:FindFirstChild("Visual") or m
	for _, p in ipairs(vis:GetDescendants()) do
		if p:IsA("BasePart") and p.Transparency < 0.5 then
			local a = p.Size.X * p.Size.Y + p.Size.Y * p.Size.Z
			if a > area and p.Material ~= Enum.Material.Glass and p.Material ~= Enum.Material.Neon then best, area = p, a end
		end
	end
	return best and best.Color or Color3.fromRGB(150, 146, 138)
end

local function register(m)
	if B[m] or not m:IsA("Model") then return end
	local cols = {}
	local c = m:FindFirstChild("Collision")
	if c then
		for _, p in ipairs(c:GetDescendants()) do if p:IsA("BasePart") then table.insert(cols, p) end end
	else
		for _, p in ipairs(m:GetDescendants()) do
			if p:IsA("BasePart") and p.CanCollide and p.CanQuery then table.insert(cols, p) end
		end
	end
	if #cols == 0 then return end
	local _, sz = m:GetBoundingBox()
	local hp = math.clamp(math.max(sz.X, sz.Z) * sz.Y * HP_PER_AREA, HP_MIN, HP_MAX)
	local resist = RESIST[m.Name] or m:GetAttribute("Reinforced") == true
	if not resist then
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("ProximityPrompt") or d:IsA("BaseScript") or d:IsA("Seat") then resist = true break end
		end
	end
	B[m] = { max = hp, hp = hp, cols = cols, resist = resist, breaches = {}, color = mainColor(m), home = m.Parent }
	for _, p in ipairs(cols) do owner[p] = m end
	m:SetAttribute("BuildingHP", math.floor(hp))
	m:SetAttribute("BuildingMaxHP", math.floor(hp))
	colsDirty = true
end

local function scan()
	local wd = workspace:FindFirstChild("WardDistricts")
	if wd then
		for _, dist in ipairs(wd:GetChildren()) do
			local b = dist:FindFirstChild("Buildings")
			if b then
				for _, m in ipairs(b:GetDescendants()) do
					if m:IsA("Model") and (m.Parent == b or (m.Parent:IsA("Folder") and m.Parent.Parent == b)) then register(m) end
				end
			end
		end
	end
	for _, m in ipairs(CS:GetTagged("Destructible")) do register(m) end
end
CS:GetInstanceAddedSignal("Destructible"):Connect(register)

local function refreshCols()
	if not colsDirty then return end
	table.clear(allCols)
	for m, st in pairs(B) do
		if not st.down then for _, p in ipairs(st.cols) do table.insert(allCols, p) end end
	end
	blastParams.FilterDescendantsInstances = allCols
	colsDirty = false
end

local function ownerOf(part)
	if owner[part] then return owner[part] end
	local m = part:FindFirstAncestorWhichIsA("Model")
	while m do
		if B[m] then return m end
		m = m.Parent and m.Parent:FindFirstAncestorWhichIsA("Model")
	end
	return nil
end

---------------------------------------------------------------------------- parts helpers
local function part(parent, size, cf, color, mat, shape, collide)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = collide == true
	p.CanQuery = collide == true
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.Concrete
	if shape then p.Shape = shape end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end
local function dark(c, k) return Color3.new(c.R * k, c.G * k, c.B * k) end
local function emitter(parent, kind, rate)
	local e = Instance.new("ParticleEmitter")
	if kind == "fire" then
		e.Texture = "rbxasset://textures/particles/fire_main.dds"
		e.Color = ColorSequence.new(Color3.fromRGB(255, 200, 120), Color3.fromRGB(255, 90, 30))
		e.LightEmission = 1
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.6), NumberSequenceKeypoint.new(1, 0.6) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(0.5, 1)
		e.Speed = NumberRange.new(3, 6)
		e.SpreadAngle = Vector2.new(30, 30)
		e.Acceleration = Vector3.new(0, 7, 0)
	else
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Color = ColorSequence.new(Color3.fromRGB(70, 66, 62), Color3.fromRGB(30, 28, 26))
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 12) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(4, 7)
		e.Speed = NumberRange.new(2, 4)
		e.SpreadAngle = Vector2.new(20, 20)
		e.Acceleration = Vector3.new(0, 2.5, 0)
		e.RotSpeed = NumberRange.new(-20, 20)
		e.Rotation = NumberRange.new(0, 360)
	end
	e.Rate = rate
	e.Parent = parent
	return e
end

---------------------------------------------------------------------------- breaches
-- a hole blown into the facade at `pos` facing `normal` (outward), radius r
local function breach(m, st, pos, normal, r)
	if #st.breaches >= MAX_BREACHES then return end
	for _, b in ipairs(st.breaches) do
		if (b.pos - pos).Magnitude < r * 0.9 then return end
	end
	local dmg = m:FindFirstChild("Damage") or Instance.new("Folder")
	dmg.Name = "Damage"
	dmg.Parent = m
	local f = Instance.new("Model")
	f.Name = "Breach"
	if math.abs(normal.Y) > 0.75 then normal = Vector3.new(normal.X, 0.01, normal.Z).Magnitude > 0.05 and Vector3.new(normal.X, 0, normal.Z).Unit or Vector3.yAxis end
	local base = CFrame.lookAt(pos, pos + normal) -- -Z (LookVector) = out of the wall
	local col = st.color
	local rnd = Random.new()
	-- scorch ring, black hole, broken rim, rebar
	part(f, Vector3.new(0.12, r * 3.4, r * 3.4), base * CFrame.new(0, 0, -0.06) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(28, 22, 18), Enum.Material.Slate, Enum.PartType.Cylinder).Transparency = 0.25
	part(f, Vector3.new(0.3, r * 2, r * 2), base * CFrame.new(0, 0, -0.12) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(10, 9, 8), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	for i = 1, 11 do
		local a = (i / 11) * math.pi * 2 + rnd:NextNumber(-0.2, 0.2)
		local rr = r * rnd:NextNumber(0.85, 1.15)
		local s = Vector3.new(rnd:NextNumber(1, 2.6), rnd:NextNumber(0.8, 2.2), rnd:NextNumber(0.6, 1.8)) * math.clamp(r / 5, 0.6, 1.6)
		local c = base * CFrame.new(math.cos(a) * rr, math.sin(a) * rr, -rnd:NextNumber(0.2, 0.9))
			* CFrame.Angles(rnd:NextNumber(-1, 1), rnd:NextNumber(-1, 1), rnd:NextNumber(-1, 1))
		part(f, s, c, dark(col, rnd:NextNumber(0.55, 0.85)), Enum.Material.Concrete)
	end
	for i = 1, 3 do
		local a = rnd:NextNumber(0, math.pi * 2)
		local len = rnd:NextNumber(2.5, 4.5)
		local c = base * CFrame.new(math.cos(a) * r * 0.6, math.sin(a) * r * 0.6, -len / 2)
			* CFrame.Angles(rnd:NextNumber(-0.5, 0.5), rnd:NextNumber(-0.5, 0.5), 0) * CFrame.Angles(0, math.pi / 2, 0)
		part(f, Vector3.new(len, 0.25, 0.25), c, Color3.fromRGB(92, 52, 32), Enum.Material.Metal, Enum.PartType.Cylinder)
	end
	-- fire for a while, then smoke for good
	local src = part(f, Vector3.new(0.4, 0.4, 0.4), base * CFrame.new(0, 0, -1), Color3.new(), nil)
	src.Transparency = 1
	local fire = emitter(src, "fire", math.floor(12 + r * 3))
	local smoke = emitter(src, "smoke", 3 + r * 0.4)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 140, 60)
	light.Range = math.min(r * 3.5, 30)
	light.Brightness = 2.2
	light.Shadows = false
	light.Parent = src
	task.delay(rnd:NextNumber(18, 30), function()
		if fire.Parent then fire.Rate = 0 end
		if light.Parent then light:Destroy() end
		if smoke.Parent then smoke.Rate = 1.5 end
	end)
	f.Parent = dmg
	table.insert(st.breaches, { pos = pos, model = f })
end

---------------------------------------------------------------------------- rubble
local function rubble(m, st)
	local cf, sz = m:GetBoundingBox()
	local base = cf * CFrame.new(0, -sz.Y / 2, 0)
	local W, D = sz.X, sz.Z
	local h = math.clamp(sz.Y * 0.07 + 5, 6, 16)
	local col = st.color
	local rnd = Random.new()
	local r = Instance.new("Model")
	r.Name = "Ruin_" .. m.Name
	-- the mound: a core and four slopes you can climb
	part(r, Vector3.new(W * 0.5, h * 0.7, D * 0.5), base * CFrame.new(0, h * 0.35, 0), dark(col, 0.6), Enum.Material.Concrete, nil, true)
	for i, dir in ipairs({ Vector3.new(0, 0, -1), Vector3.new(0, 0, 1), Vector3.new(-1, 0, 0), Vector3.new(1, 0, 0) }) do
		local along = (i <= 2) and W * 0.9 or D * 0.9
		local run = (i <= 2) and D * 0.3 or W * 0.3
		local ld = base:VectorToWorldSpace(dir)
		local centre = base.Position + ld * (((i <= 2) and D or W) * 0.25 + run / 2) + Vector3.new(0, h * 0.35, 0)
		local w = Instance.new("WedgePart")
		w.Anchored = true
		w.CastShadow = false
		w.Size = Vector3.new(along, h * 0.7, run)
		w.CFrame = CFrame.lookAt(centre, centre + ld) -- a wedge is low at its front: the slope runs down and out
		w.Color = dark(col, 0.55)
		w.Material = Enum.Material.Slate
		w.Parent = r
	end
	-- chunks, slabs, rebar
	for i = 1, 18 do
		local x, z = rnd:NextNumber(-0.45, 0.45) * W, rnd:NextNumber(-0.45, 0.45) * D
		local edge = math.max(math.abs(x) / (W * 0.5), math.abs(z) / (D * 0.5))
		local y = h * (1 - edge) * 0.8
		local s = Vector3.new(rnd:NextNumber(2, 6), rnd:NextNumber(1.2, 3.5), rnd:NextNumber(2, 6))
		part(r, s, base * CFrame.new(x, y + s.Y * 0.3, z) * CFrame.Angles(rnd:NextNumber(-0.6, 0.6), rnd:NextNumber(0, 6.28), rnd:NextNumber(-0.6, 0.6)),
			rnd:NextNumber() < 0.6 and dark(col, rnd:NextNumber(0.5, 0.85)) or Color3.fromRGB(118, 116, 110), Enum.Material.Concrete)
	end
	for i = 1, 3 do
		local s = Vector3.new(W * rnd:NextNumber(0.25, 0.4), 1.2, D * rnd:NextNumber(0.2, 0.35))
		part(r, s, base * CFrame.new(rnd:NextNumber(-0.25, 0.25) * W, h * 0.75, rnd:NextNumber(-0.25, 0.25) * D)
			* CFrame.Angles(rnd:NextNumber(-0.6, 0.6), rnd:NextNumber(0, 6.28), rnd:NextNumber(-0.5, 0.5)), dark(col, 0.7), Enum.Material.Concrete, nil, true)
	end
	for i = 1, 5 do
		local len = rnd:NextNumber(4, 8)
		part(r, Vector3.new(len, 0.3, 0.3), base * CFrame.new(rnd:NextNumber(-0.3, 0.3) * W, h * 0.85, rnd:NextNumber(-0.3, 0.3) * D)
			* CFrame.Angles(rnd:NextNumber(-1.2, 1.2), rnd:NextNumber(0, 6.28), rnd:NextNumber(-1.2, 1.2)), Color3.fromRGB(92, 52, 32), Enum.Material.Metal, Enum.PartType.Cylinder)
	end
	-- it smoulders
	for i = 1, 3 do
		local src = part(r, Vector3.new(0.4, 0.4, 0.4), base * CFrame.new(rnd:NextNumber(-0.3, 0.3) * W, h, rnd:NextNumber(-0.3, 0.3) * D), Color3.new())
		src.Transparency = 1
		local sm = emitter(src, "smoke", 5)
		local fi = i == 1 and emitter(src, "fire", 18) or nil
		task.delay(rnd:NextNumber(60, 100), function()
			if sm.Parent then sm.Rate = 0.8 end
			if fi and fi.Parent then fi.Rate = 0 end
		end)
	end
	r:SetAttribute("RuinOf", m:GetFullName())
	r.Parent = ruins
	return r
end

---------------------------------------------------------------------------- damage
local function enemiesIn(cf, size)
	local list = {}
	local f = workspace:FindFirstChild("Enemies")
	if not f then return list end
	for _, e in ipairs(f:GetChildren()) do
		local h = e:FindFirstChildOfClass("Humanoid")
		local r = e:FindFirstChild("HumanoidRootPart")
		if h and r and h.Health > 0 then
			local lp = cf:PointToObjectSpace(r.Position)
			if math.abs(lp.X) <= size.X / 2 and math.abs(lp.Y) <= size.Y / 2 and math.abs(lp.Z) <= size.Z / 2 then table.insert(list, { e, h, r }) end
		end
	end
	return list
end

local collapse -- forward

local function damageBuilding(m, amount, pos, normal, attacker, kind)
	local st = B[m]
	if not st or st.down or amount <= 0 then return end
	st.hp = math.max(0, st.hp - amount)
	m:SetAttribute("BuildingHP", math.floor(st.hp))
	local frac = st.hp / st.max
	local want = frac <= 0.25 and 3 or (frac <= 0.5 and 2 or (frac <= 0.75 and 1 or 0))
	st.thresh = st.thresh or 0
	local blast = kind ~= "bullet"
	if want > st.thresh or (blast and amount >= 120) then
		st.thresh = math.max(st.thresh, want)
		local r = blast and math.clamp(3 + amount / 110, 4, 10) or 3.2
		breach(m, st, pos, normal, r)
	end
	if st.hp <= 0 then
		if st.resist then
			st.hp = st.max * 0.05
		else
			collapse(m, attacker)
		end
	end
end

collapse = function(m, attacker)
	local st = B[m]
	if not st or st.down then return end
	st.down = true
	colsDirty = true
	local cf, sz = m:GetBoundingBox()
	local t0 = now()
	m:SetAttribute("Collapsing", t0)
	fx:FireAllClients({ kind = "collapse", model = m, t0 = t0, dur = COLLAPSE_TIME, cf = cf, size = sz, color = st.color })
	noise(cf.Position, 260)
	task.delay(1.4, function()
		for _, p in ipairs(st.cols) do p.CanCollide = false end
	end)
	task.delay(COLLAPSE_TIME, function()
		-- crushed: anomalies inside the footprint die, survivors inside are hurt and thrown clear
		local box = cf * CFrame.new(0, -sz.Y / 2 + 10, 0)
		local boxSize = Vector3.new(sz.X + 4, 24, sz.Z + 4)
		for _, x in ipairs(enemiesIn(box, boxSize)) do
			if attacker then x[1]:SetAttribute("LastHitBy", attacker.UserId) end
			x[2]:TakeDamage(1e5)
		end
		for _, p in ipairs(Players:GetPlayers()) do
			local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			if r and h and h.Health > 0 then
				local lp = box:PointToObjectSpace(r.Position)
				if math.abs(lp.X) <= boxSize.X / 2 and math.abs(lp.Z) <= boxSize.Z / 2 and math.abs(lp.Y) <= 14 then
					h:TakeDamage(35)
					local out = (r.Position - cf.Position) * Vector3.new(1, 0, 1)
					out = out.Magnitude > 0.1 and out.Unit or Vector3.new(1, 0, 0)
					r.CFrame = r.CFrame + out * (math.max(sz.X, sz.Z) / 2 + 6) + Vector3.new(0, 4, 0)
				end
			end
		end
		st.ruin = rubble(m, st)
		st.downAt = os.clock()
		st.home = m.Parent
		m:SetAttribute("Collapsing", nil)
		m.Parent = store
		collapsedHook:Fire(m, attacker)
	end)
end

local function restore(m, st)
	if st.ruin then st.ruin:Destroy() end
	st.ruin = nil
	local dmg = m:FindFirstChild("Damage")
	if dmg then dmg:Destroy() end
	for _, p in ipairs(st.cols) do p.CanCollide = true end
	st.hp, st.down, st.thresh, st.breaches = st.max, false, 0, {}
	m:SetAttribute("BuildingHP", math.floor(st.max))
	m.Parent = st.home
	colsDirty = true
end

---------------------------------------------------------------------------- barrels
local barrels = {} -- inst -> { hp, home, gone }
local detonate -- forward
local function barrelOf(part)
	local x = part
	while x and x ~= workspace do
		if barrels[x] then return x end
		x = x.Parent
	end
	return nil
end
local function registerBarrel(b)
	if barrels[b] then return end
	barrels[b] = { hp = BARREL_HP, home = b.Parent }
end
CS:GetInstanceAddedSignal("ExplosiveBarrel"):Connect(registerBarrel)
local function barrelPos(b) return (b:IsA("Model") and b:GetPivot().Position or b.Position) + Vector3.new(0, 1.5, 0) end

---------------------------------------------------------------------------- explosions
local function explode(pos, opts)
	opts = opts or {}
	local radius = opts.radius or 12
	local kind = opts.kind or "grenade"
	local attacker = opts.player
	if not (type(attacker) == "table" and attacker.credit) and (typeof(attacker) ~= "Instance" or not attacker:IsA("Player")) then attacker = nil end -- (NpcAs: a soldier)
	if not opts.silent then fx:FireAllClients({ kind = "explode", pos = pos, radius = radius, style = kind, n = opts.normal }) end -- spells bring their own look (SpellFxKit.serverBlast)
	noise(pos, opts.noise or radius * 9)
	if _G.TLN_RoadBlast then task.spawn(_G.TLN_RoadBlast, pos, radius, opts.building or opts.damage or 0) end
	if _G.TLN_BlastVehicles and _G.TLN_BlastSkip ~= true then task.spawn(_G.TLN_BlastVehicles, pos, radius, opts.damage or 0, attacker, _G.TLN_BlastSkip) end
	-- anomalies
	local f = workspace:FindFirstChild("Enemies")
	if f and (opts.damage or 0) > 0 then
		for _, e in ipairs(f:GetChildren()) do
			local h = e:FindFirstChildOfClass("Humanoid")
			local tp = e:FindFirstChild("Torso") or e:FindFirstChild("HumanoidRootPart")
			if h and tp and h.Health > 0 then
				local d = (tp.Position - pos).Magnitude
				if d <= radius then
					local k = math.clamp(1 - (d / radius) ^ 1.5 * 0.7, 0.3, 1)
					local dir = (tp.Position - pos) * Vector3.new(1, 0, 1)
					dir = dir.Magnitude > 0.05 and dir.Unit or Vector3.new(0, 0, 1)
					if attacker then e:SetAttribute("LastHitBy", attacker.UserId) end
					e:SetAttribute("LastHitDirX", dir.X)
					e:SetAttribute("LastHitDirY", 0.6)
					e:SetAttribute("LastHitDirZ", dir.Z)
					e:SetAttribute("LastShotRagdollForce", 90 * k)
					e:SetAttribute("LastHitZone", "Torso")
					e:SetAttribute("LastHitKind", "explosive") -- ProgressionService: blast kills
					h:TakeDamage(opts.damage * k * (attacker and _G.TLN_RoleMult and _G.TLN_RoleMult(attacker, "explosive") or 1)) -- Engineer (RosterService)
					if h.Health > 0 and d < radius * 0.7 then
						local b = EnemyBrain.getByModel(e)
						if b and b.knockDown then pcall(b.knockDown, b, attacker, 0, 70 * k) end
					end
				end
			end
		end
	end
	-- survivors (blast and shrapnel)
	local hurt = opts.hurtPlayers or 0
	if hurt > 0 then
		for _, p in ipairs(Players:GetPlayers()) do
			local ch = p.Character
			local r = ch and ch:FindFirstChild("HumanoidRootPart")
			local h = ch and ch:FindFirstChildOfClass("Humanoid")
			if r and h and h.Health > 0 and p:GetAttribute("InGame") == true and not ch:GetAttribute("HeatInvuln") then
				local d = (r.Position - pos).Magnitude
				if d <= radius * 0.8 then h:TakeDamage(hurt * require(game:GetService("ReplicatedStorage").HorrorGame.Modules:WaitForChild("Stance")).share(h.Parent, { [0] = 1, 1, 0.6 }) * (1 - d / (radius * 0.8))) end
			end
		end
	end
	if type(attacker) == "table" then attacker = nil end
	-- buildings: the nearest point of each building's colliders inside the blast
	refreshCols()
	local per = {}
	for _, p in ipairs(workspace:GetPartBoundsInRadius(pos, radius, blastParams)) do
		local m = owner[p]
		if m then
			local lp = p.CFrame:PointToObjectSpace(pos)
			local h = p.Size / 2
			local cl = Vector3.new(math.clamp(lp.X, -h.X, h.X), math.clamp(lp.Y, -h.Y, h.Y), math.clamp(lp.Z, -h.Z, h.Z))
			local wp = p.CFrame:PointToWorldSpace(cl)
			local d = (wp - pos).Magnitude
			if d <= radius and (not per[m] or d < per[m].d) then per[m] = { d = d, at = wp } end
		end
	end
	for m, hit in pairs(per) do
		local k = math.clamp(1 - hit.d / radius, 0.3, 1)
		local n = pos - hit.at
		n = n.Magnitude > 0.1 and n.Unit or (m:GetPivot().LookVector)
		damageBuilding(m, (opts.building or 200) * k, hit.at, n, attacker, kind)
	end
	-- chain reaction
	for b, s in pairs(barrels) do
		if not s.gone and b.Parent and (barrelPos(b) - pos).Magnitude <= radius + 3 then
			task.delay(0.12 + math.random() * 0.2, detonate, b, attacker)
		end
	end
end

detonate = function(b, attacker)
	local s = barrels[b]
	if not s or s.gone or not b.Parent then return end
	s.gone = true
	local pos = barrelPos(b)
	s.home = b.Parent
	b.Parent = nil
	explode(pos, { radius = 16, damage = 170, building = 300, kind = "barrel", player = attacker, hurtPlayers = 40 })
	task.delay(BARREL_RESPAWN, function()
		s.hp, s.gone = BARREL_HP, false
		b.Parent = s.home
	end)
end

---------------------------------------------------------------------------- wiring
worldShot.Event:Connect(function(player, hitPart, pos, normal, damage)
	if typeof(hitPart) ~= "Instance" or typeof(pos) ~= "Vector3" then return end
	damage = tonumber(damage) or 10
	local b = barrelOf(hitPart)
	if b then
		local s = barrels[b]
		s.hp -= damage
		if s.hp <= 0 then detonate(b, player) end
		return
	end
	local m = ownerOf(hitPart)
	if m then
		damageBuilding(m, damage * BULLET_FACTOR, pos, typeof(normal) == "Vector3" and normal or Vector3.yAxis, player, "bullet")
	end
end)

explodeHook.Event:Connect(function(pos, opts)
	if typeof(pos) == "Vector3" then explode(pos, opts) end
end)
_G.TLN_Explode = explode
_G.TLN_DamageBuilding = damageBuilding
_G.TLN_Buildings = function() return B end

---------------------------------------------------------------------------- hand grenades
local grenades = workspace:FindFirstChild("Grenades") or Instance.new("Folder")
grenades.Name = "Grenades"
grenades.Parent = workspace
local lastThrow = {}
local function grenadePart()
	local vf = HG:FindFirstChild("Vehicles")
	local t = vf and vf:FindFirstChild("TLN_Grenade")
	local mesh
	if t then
		for _, d in ipairs(t:GetDescendants()) do
			if d:IsA("MeshPart") then mesh = d break end
		end
	end
	local p
	if mesh then
		p = mesh:Clone()
	else
		p = Instance.new("Part")
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.new(0.7, 0.7, 0.7)
		p.Color = Color3.fromRGB(70, 78, 52)
	end
	p.Name = "LiveGrenade"
	p.Anchored = false
	p.CanCollide = true
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = false
	p.CustomPhysicalProperties = PhysicalProperties.new(2.5, 0.6, 0.25, 1, 1)
	return p
end
-- GP-34 (Dec 25 2026): the AK-12 in the hands with the launcher under it. Straight, fast, goes off on the first thing it hits.
local Attach = require(Modules:WaitForChild("WeaponAttachments"))
local RunS = game:GetService("RunService")
local function launcherOf(player, ch)
	local up
	for _, m in ipairs(ch:GetChildren()) do if m:GetAttribute("_TLNServerWeapon") and (m:GetAttribute("WeaponId") == "AK12" or m:GetAttribute("WeaponId") == "AK12M") and m:GetAttribute("Hidden") ~= true then up = m break end end
	if not up then return nil end
	if up:GetAttribute("WeaponId") == "AK12M" then return 15 end
	local part, lv = Attach.fitted(Attach.setFor(player, "AK12"), "grip")
	if part ~= "GPL" then return nil end
	return Attach.PARTS.GPL.blast[lv] or 13
end
local function launch(player, ch, root, dir, radius)
	local vf = HG:FindFirstChild("Vehicles")
	local vog = vf and vf:FindFirstChild("TLN_VOG25") -- (Jan 2 2027) the round itself, not a hand grenade
	local g = vog and vog:Clone() or grenadePart()
	local turn = vog and vog:GetAttribute("Turn") or CFrame.identity
	g.Name, g.Anchored, g.CanCollide, g.CanQuery, g.CanTouch = "LiveGrenade", true, false, false, false
	local a0, a1, tr = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Trail")
	a0.Position, a1.Position, a0.Parent, a1.Parent = Vector3.new(0, 0.1, 0), Vector3.new(0, -0.1, 0), g, g
	tr.Attachment0, tr.Attachment1, tr.Lifetime, tr.Color, tr.LightInfluence, tr.FaceCamera = a0, a1, 0.3, ColorSequence.new(Color3.fromRGB(150, 146, 140)), 1, true
	tr.Transparency, tr.Parent = NumberSequence.new(0.55, 1), g
	local pos = root.Position + Vector3.new(0, 1.7, 0) + dir * 3
	local wall = RaycastParams.new()
	wall.FilterType = Enum.RaycastFilterType.Exclude
	local skip = { ch, grenades }
	wall.FilterDescendantsInstances = skip
	local vel, t0, conn = dir * 170 + Vector3.new(0, 6, 0), os.clock(), nil
	g.CFrame = CFrame.lookAt(pos, pos + dir) * turn
	g.Parent = grenades
	local function land(at)
		conn:Disconnect()
		g:Destroy()
		explode(at, { radius = radius, damage = 190, building = 340, kind = "grenade", player = player, hurtPlayers = 35 })
	end
	local first = workspace:Raycast(root.Position + Vector3.new(0, 1.7, 0), dir * 3, wall)
	conn = RunS.Heartbeat:Connect(function(dt)
		if first then land(first.Position + first.Normal * 0.5) return end
		dt = math.min(dt, 0.1)
		vel -= Vector3.new(0, 38 * dt, 0)
		local step, hit = vel * dt, nil
		for _ = 1, 6 do
			hit = workspace:Raycast(pos, step, wall)
			if not hit or hit.Instance.CanCollide or hit.Instance:FindFirstAncestorOfClass("Model") and hit.Instance:FindFirstAncestorOfClass("Model"):FindFirstChildOfClass("Humanoid") then break end
			table.insert(skip, hit.Instance)
			wall.FilterDescendantsInstances = skip
		end
		if hit then land(hit.Position + hit.Normal * 0.5) return end
		pos += step
		g.CFrame = CFrame.lookAt(pos, pos + vel) * turn
		if os.clock() - t0 > 4 then land(pos) end
	end)
end
throwRemote.OnServerEvent:Connect(function(player, dir)
	if typeof(dir) ~= "Vector3" or dir.Magnitude < 0.1 or dir.Magnitude ~= dir.Magnitude then return end
	dir = dir.Unit
	if player:GetAttribute("InGame") ~= true then return end
	local ch = player.Character
	local root = ch and ch:FindFirstChild("HumanoidRootPart")
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 or ch:GetAttribute("Downed") then return end
	if os.clock() - (lastThrow[player] or 0) < (launcherOf(player, ch) and 1.55 or 1.05) then return end
	if ServerInventory.GetTotalQuantity(player, "Grenade") < 1 then return end
	if not ServerInventory.RemoveById(player, "Grenade", 1) then return end
	lastThrow[player] = os.clock()
	local ic = hooks:FindFirstChild("InventoryChanged")
	if ic then ic:Fire(player) end
	player:SetAttribute("Grenades", ServerInventory.GetTotalQuantity(player, "Grenade"))
	local gl = launcherOf(player, ch)
	if gl then launch(player, ch, root, dir, gl) return end
	local g = grenadePart()
	local start = root.Position + Vector3.new(0, 2.2, 0) + Vector3.new(dir.X, 0, dir.Z).Unit * 1.8
	g.CFrame = CFrame.new(start) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
	g.Parent = grenades
	pcall(function() g:SetNetworkOwner(nil) end)
	g.AssemblyLinearVelocity = dir * 62 + Vector3.new(0, 24, 0) + root.AssemblyLinearVelocity * 0.5
	g.AssemblyAngularVelocity = Vector3.new(math.random(-8, 8), math.random(-8, 8), math.random(-8, 8))
	task.delay(FUSE, function()
		local pos = g.Parent and g.Position or start
		g:Destroy()
		explode(pos + Vector3.new(0, 0.6, 0), { radius = 15, damage = 190, building = 340, kind = "grenade", player = player, hurtPlayers = 35 })
	end)
end)
Players.PlayerRemoving:Connect(function(p) lastThrow[p] = nil end)
-- how many grenades each survivor carries (the [G] key and the HUD read it)
task.spawn(function()
	while true do
		task.wait(1)
		for _, p in ipairs(Players:GetPlayers()) do
			local ok, n = pcall(ServerInventory.GetTotalQuantity, p, "Grenade")
			if ok and p:GetAttribute("Grenades") ~= n then p:SetAttribute("Grenades", n) end
		end
	end
end)

scan()
for _, b in ipairs(CS:GetTagged("ExplosiveBarrel")) do registerBarrel(b) end
for _, d in ipairs(workspace:GetDescendants()) do
	if d:GetAttribute("ExplosiveBarrel") == true then registerBarrel(d) end
end

-- ruins rebuild once nobody is around to see it
task.spawn(function()
	while true do
		task.wait(15)
		for m, st in pairs(B) do
			if st.down and st.ruin and os.clock() - (st.downAt or 0) > RESTORE_AFTER then
				local cf = st.ruin:GetPivot()
				local clear = true
				for _, p in ipairs(Players:GetPlayers()) do
					local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
					if r and (r.Position - cf.Position).Magnitude < RESTORE_CLEAR then clear = false break end
				end
				if clear then restore(m, st) end
			end
		end
	end
end)

if RunService:IsStudio() then
	-- QA: player attribute _GiveGrenades = n adds n grenades
	local function qa(p)
		p:GetAttributeChangedSignal("_GiveGrenades"):Connect(function()
			local n = tonumber(p:GetAttribute("_GiveGrenades"))
			if n and n > 0 then
				ServerInventory.AddItem(p, "Grenade", n)
				local ic = hooks:FindFirstChild("InventoryChanged")
				if ic then ic:Fire(p) end
				p:SetAttribute("_GiveGrenades", nil)
			end
		end)
	end
	Players.PlayerAdded:Connect(qa)
	for _, p in ipairs(Players:GetPlayers()) do qa(p) end
	workspace:GetAttributeChangedSignal("QA_Explode"):Connect(function()
		local s = workspace:GetAttribute("QA_Explode")
		if type(s) ~= "string" then return end
		local x, y, z = s:match("([%-%d%.]+),([%-%d%.]+),([%-%d%.]+)")
		if x then explode(Vector3.new(tonumber(x), tonumber(y), tonumber(z)), { radius = 14, damage = 220, building = 700, kind = "missile" }) end
	end)
end

local n = 0
for _ in pairs(B) do n += 1 end
print("[DestructionService] " .. n .. " destructible buildings")

-- (rifles 1) Dec 25 2026

-- (crew 1) Dec 26 2026

-- (tanks 1) Dec 26 2026

-- (wreck 1) Dec 26 2026

-- (stance 1) Dec 26 2026

-- (npc blast) Jan 1 2027

-- (ak12m 1) Jan 2 2027
