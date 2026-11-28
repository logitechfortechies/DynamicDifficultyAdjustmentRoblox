-- SpellService (server, match place): the onmyodo magic prototype (Nov 17 2026). See SpellData.
--
-- Remotes.SpellCast  client -> server  ("cast", spellId, aimPos) | ("haste", spellId)
-- Remotes.SpellFx    server -> clients (kind, data): orb, burst, vines, ward, wardHit, charge, beam,
--                    pyre, combo, haste, denied
-- Cooldowns are server-authoritative and replicated as player attributes SpellReady_<id>
-- (workspace:GetServerTimeNow() when the spell is ready). Kegare held is mirrored in the player
-- attribute Kegare. Damage goes through the Humanoid (EnemyBrain reacts as usual) and tags
-- LastHitBy for kill rewards. Ibara pins via the PinnedUntil attribute (EnemyBrain honours it).

local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Debris = game:GetService("Debris")

local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local Remotes = HG:WaitForChild("Remotes")
local PlaceConfig = require(Modules:WaitForChild("PlaceConfig"))
if not PlaceConfig.isMatch() then return end

local S = require(Modules:WaitForChild("SpellData"))
local ServerInventory = require(Modules:WaitForChild("ServerInventory"))
local Assets = HG:WaitForChild("SpellAssets")
local hooks = ServerStorage:WaitForChild("GameHooks")
local gameHint = Remotes:FindFirstChild("GameHint")
local IS_STUDIO = RunService:IsStudio()

local function remote(name)
	local r = Remotes:FindFirstChild(name)
	if not r then
		r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = Remotes
	end
	return r
end
local castRemote = remote("SpellCast")
local fx = remote("SpellFx")

local fxFolder = workspace:FindFirstChild("SpellFx") or Instance.new("Folder")
fxFolder.Name = "SpellFx"
fxFolder.Parent = workspace

local function now() return workspace:GetServerTimeNow() end
local function flat(a, b) return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude end
local function noise(pos, r)
	if _G.ReportEnemyNoise then pcall(_G.ReportEnemyNoise, pos, r or S.NOISE) end
end

---------------------------------------------------------------------------- queries
local function characters()
	local t = {}
	for _, p in ipairs(Players:GetPlayers()) do if p.Character then table.insert(t, p.Character) end end
	return t
end
local function skipList(extra)
	local t = characters()
	table.insert(t, fxFolder)
	local al = workspace:FindFirstChild("Allies")
	if al then table.insert(t, al) end
	if extra then for _, x in ipairs(extra) do table.insert(t, x) end end
	return t
end
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude
local function groundAt(pos)
	local ex = skipList({ workspace:FindFirstChild("Enemies") })
	for _ = 1, 3 do
		rp.FilterDescendantsInstances = ex
		local hit = workspace:Raycast(pos + Vector3.new(0, 4, 0), Vector3.new(0, -40, 0), rp)
		if not hit then return nil end
		if hit.Instance.Transparency < 0.9 then return hit.Position end
		table.insert(ex, hit.Instance)
	end
	return nil
end
local function enemies()
	local list = {}
	local f = workspace:FindFirstChild("Enemies")
	if not f then return list end
	for _, e in ipairs(f:GetChildren()) do
		local h = e:FindFirstChildOfClass("Humanoid")
		local r = e:FindFirstChild("HumanoidRootPart")
		if h and r and h.Health > 0 and not e:GetAttribute("Spar") then table.insert(list, { e, h, r }) end
	end
	return list
end
local function bodyPos(e)
	local p = e:FindFirstChild("Torso") or e:FindFirstChild("HumanoidRootPart")
	return p and p.Position
end

-- aim: from the caster's head toward aimPos, clamped to range, stopped by walls; plus the
-- ground under the impact
local function aimImpact(char, aimPos, range)
	local head = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
	local origin = head.Position
	local dir = aimPos - origin
	if dir.Magnitude < 1 then dir = char.HumanoidRootPart.CFrame.LookVector * 12 end
	if dir.Magnitude > range then dir = dir.Unit * range end
	rp.FilterDescendantsInstances = skipList()
	local hit = workspace:Raycast(origin, dir, rp)
	local at = hit and (hit.Position - dir.Unit * 0.5) or (origin + dir)
	local g = groundAt(at) or at
	return origin, at, g
end

---------------------------------------------------------------------------- damage + status
local function hurt(e, h, amount, player, from, force)
	if h.Health <= 0 or amount <= 0 then return end
	e:SetAttribute("LastHitBy", player.UserId)
	local p = bodyPos(e) or from
	local d = Vector3.new(p.X - from.X, 0, p.Z - from.Z)
	d = d.Magnitude > 0.05 and d.Unit or Vector3.new(0, 0, 1)
	e:SetAttribute("LastHitDirX", d.X)
	e:SetAttribute("LastHitDirY", 0.15)
	e:SetAttribute("LastHitDirZ", d.Z)
	e:SetAttribute("LastShotRagdollForce", force or 18)
	e:SetAttribute("LastHitZone", "Torso")
	h:TakeDamage(amount)
end

local burning = {} -- model -> { untilT, dps, player, fx = {...} }
local function ignite(e, player, dps, dur, color)
	local b = burning[e]
	if b then
		b.untilT = math.max(b.untilT, now() + dur)
		b.dps = math.max(b.dps, dps)
		b.player = player
		return
	end
	local tp = e:FindFirstChild("Torso") or e:FindFirstChild("HumanoidRootPart")
	if not tp then return end
	color = color or S.SPELLS.Kitsunebi.color
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "SpellBurn"
	pe.Texture = "rbxasset://textures/particles/fire_main.dds"
	pe.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	pe.LightEmission = 1
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 0.2) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	pe.Lifetime = NumberRange.new(0.45, 0.8)
	pe.Rate = 28
	pe.Speed = NumberRange.new(2, 4)
	pe.SpreadAngle = Vector2.new(25, 25)
	pe.Acceleration = Vector3.new(0, 6, 0)
	pe.Parent = tp
	local pl = Instance.new("PointLight")
	pl.Name = "SpellBurnLight"
	pl.Color = color
	pl.Range = 10
	pl.Brightness = 1.4
	pl.Parent = tp
	burning[e] = { untilT = now() + dur, dps = dps, player = player, fx = { pe, pl } }
	e:SetAttribute("Burning", true)
end
local function extinguish(e)
	local b = burning[e]
	if not b then return end
	for _, x in ipairs(b.fx) do if x.Parent then x:Destroy() end end
	burning[e] = nil
	if e.Parent then e:SetAttribute("Burning", nil) end
end
local function pin(e, untilT)
	if untilT > (e:GetAttribute("PinnedUntil") or 0) then e:SetAttribute("PinnedUntil", untilT) end
end

---------------------------------------------------------------------------- zones
local groundFires = {} -- { pos, radius, untilT, player, color, part }
local vineZones = {} -- { pos, radius, untilT, player, models = { {m, s} }, burnt }
local wards = {} -- { pos, radius, untilT, model, dome, touched = {} }

local function addGroundFire(pos, radius, dur, player, color)
	local part = Instance.new("Part")
	part.Name = "SpellGroundFire"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(radius * 2, 0.4, radius * 2)
	part.CFrame = CFrame.new(pos + Vector3.new(0, 0.3, 0))
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/fire_main.dds"
	pe.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	pe.LightEmission = 1
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.2), NumberSequenceKeypoint.new(1, 0.4) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
	pe.Lifetime = NumberRange.new(0.5, 1.1)
	pe.Rate = math.floor(radius * radius * 1.4)
	pe.Speed = NumberRange.new(1, 3)
	pe.Acceleration = Vector3.new(0, 7, 0)
	pe.EmissionDirection = Enum.NormalId.Top
	pe.Shape = Enum.ParticleEmitterShape.Box
	pe.Parent = part
	local pl = Instance.new("PointLight")
	pl.Color = color
	pl.Range = radius * 2.2
	pl.Brightness = 2
	pl.Parent = part
	part.Parent = fxFolder
	local z = { pos = pos, radius = radius, untilT = now() + dur, player = player, color = color, part = part }
	table.insert(groundFires, z)
	return z
end

local function comboBanner(player, combo, pos)
	fx:FireAllClients("combo", { caster = player, name = combo.name, a = combo.a, b = combo.b, pos = pos })
end

local function wildfire(player, z)
	if z.burnt then return end
	z.burnt = true
	local c = S.COMBOS.Wildfire
	local fire = Color3.fromRGB(255, 140, 60)
	for _, t in ipairs(enemies()) do
		if flat(t[3].Position, z.pos) <= z.radius + 1.5 then
			hurt(t[1], t[2], c.bonus, player, z.pos, 22)
			ignite(t[1], player, S.SPELLS.Kitsunebi.burnDps * 1.5, 6, fire)
		end
	end
	addGroundFire(z.pos, z.radius, 5, player, fire)
	for _, v in ipairs(z.models) do
		for _, p in ipairs(v.m:GetChildren()) do
			if p:IsA("BasePart") then
				local pe = Instance.new("ParticleEmitter")
				pe.Texture = "rbxasset://textures/particles/fire_main.dds"
				pe.Color = ColorSequence.new(Color3.fromRGB(255, 220, 140), fire)
				pe.LightEmission = 1
				pe.Size = NumberSequence.new(1.2, 0.2)
				pe.Lifetime = NumberRange.new(0.4, 0.8)
				pe.Rate = 18
				pe.Speed = NumberRange.new(1, 3)
				pe.Acceleration = Vector3.new(0, 6, 0)
				pe.Parent = p
				p.Color = Color3.fromRGB(30, 22, 18)
			end
		end
	end
	z.untilT = math.min(z.untilT, now() + 1.8)
	comboBanner(player, c, z.pos)
end

---------------------------------------------------------------------------- spells
local SPELL = {}

SPELL.Kitsunebi = function(player, char, aimPos, sp)
	sp = sp or S.stats("Kitsunebi", 1)
	local origin, at, ground = aimImpact(char, aimPos, sp.range)
	local travel = math.clamp((at - origin).Magnitude / sp.speed, 0.08, 1.4)
	fx:FireAllClients("orb", { caster = player, from = origin, to = at, t = travel, color = sp.color })
	task.delay(travel, function()
		local combo
		for _, z in ipairs(vineZones) do
			if z.untilT > now() and not z.burnt and flat(z.pos, at) <= z.radius + 3 then combo = z break end
		end
		for _, t in ipairs(enemies()) do
			local d = ((bodyPos(t[1]) or t[3].Position) - at).Magnitude
			if d <= sp.radius then
				hurt(t[1], t[2], sp.damage * (1 - 0.5 * d / sp.radius), player, at, 34)
				ignite(t[1], player, sp.burnDps, sp.burnTime, sp.color)
			end
		end
		addGroundFire(ground, sp.radius * 0.7, sp.groundTime, player, sp.color)
		fx:FireAllClients("burst", { pos = at, radius = sp.radius, color = sp.color })
		noise(at)
		if combo then wildfire(player, combo) end
	end)
end

SPELL.Ibara = function(player, char, aimPos, sp)
	sp = sp or S.stats("Ibara", 1)
	local _, _, ground = aimImpact(char, aimPos, sp.range)
	local z = { pos = ground, radius = sp.radius, untilT = now() + sp.lifetime, player = player, models = {} }
	local spots = { Vector3.zero }
	local a0 = math.random() * math.pi * 2
	for k = 1, 5 do
		local a = a0 + k * 2 * math.pi / 5 + (math.random() - 0.5) * 0.5
		table.insert(spots, Vector3.new(math.cos(a), 0, math.sin(a)) * sp.radius * (0.45 + 0.35 * math.random()))
	end
	for _, off in ipairs(spots) do
		local g = groundAt(ground + off) or (ground + off)
		local m = Assets.SK_Ibara:Clone()
		local s = 0.85 + math.random() * 0.45
		m:PivotTo(CFrame.new(g) * CFrame.Angles(0, math.random() * math.pi * 2, 0))
		m:ScaleTo(0.05)
		m.Parent = fxFolder
		table.insert(z.models, { m = m, s = s })
		task.spawn(function()
			for i = 1, 8 do
				if not m.Parent then return end
				m:ScaleTo(s * i / 8)
				task.wait(0.03)
			end
		end)
	end
	for _, t in ipairs(enemies()) do
		if flat(t[3].Position, ground) <= sp.radius then
			hurt(t[1], t[2], sp.damage, player, ground, 0)
			pin(t[1], z.untilT)
		end
	end
	table.insert(vineZones, z)
	fx:FireAllClients("vines", { pos = ground, radius = sp.radius, color = sp.color })
	noise(ground)
end

SPELL.Kekkai = function(player, char, _, sp)
	sp = sp or S.stats("Kekkai", 1)
	local root = char:FindFirstChild("HumanoidRootPart")
	local g = groundAt(root.Position) or (root.Position - Vector3.new(0, 3, 0))
	local m = Assets.SK_Shimenawa:Clone()
	m:PivotTo(CFrame.new(g))
	m:ScaleTo(sp.radius / 8)
	m.Parent = fxFolder
	local dome = Instance.new("Part")
	dome.Name = "KekkaiDome"
	dome.Shape = Enum.PartType.Ball
	dome.Size = Vector3.one * sp.radius * 2
	dome.CFrame = CFrame.new(g)
	dome.Material = Enum.Material.ForceField
	dome.Color = sp.color
	dome.Transparency = 0.15
	dome.Anchored = true
	dome.CanCollide = false
	dome.CanQuery = false
	dome.CanTouch = false
	dome.CastShadow = false
	dome.Parent = fxFolder
	local pl = Instance.new("PointLight")
	pl.Color = sp.color
	pl.Range = sp.radius * 2
	pl.Brightness = 1.2
	pl.Parent = dome
	-- eight ofuda float round the rope
	for k = 1, 8 do
		local a = 2 * math.pi * k / 8
		local o = Assets.SK_Ofuda:Clone()
		local p = g + Vector3.new(math.cos(a), 0, math.sin(a)) * (sp.radius - 0.6) + Vector3.new(0, 1.4, 0)
		o:PivotTo(CFrame.lookAt(p, Vector3.new(g.X, p.Y, g.Z)) * CFrame.Angles(0, math.pi, 0))
		o:ScaleTo(1.3)
		o.Parent = m
	end
	table.insert(wards, { pos = g, radius = sp.radius, untilT = now() + sp.lifetime, model = m, dome = dome, touched = {}, player = player })
	fx:FireAllClients("ward", { pos = g, radius = sp.radius, color = sp.color, t = sp.lifetime })
	noise(g, S.NOISE * 0.6)
end

local channeling = {} -- player -> server time the ultimate ends
SPELL.Kagutsuchi = function(player, char, aimPos, sp)
	sp = sp or S.stats("Kagutsuchi", 1)
	local head = char:FindFirstChild("Head")
	local hum = char:FindFirstChildOfClass("Humanoid")
	local d = aimPos - head.Position
	if d.Magnitude < 1 then d = char.HumanoidRootPart.CFrame.LookVector end
	d = d.Unit
	d = Vector3.new(d.X, math.clamp(d.Y, -0.35, 0.35), d.Z).Unit
	channeling[player] = now() + sp.charge + sp.duration
	player:SetAttribute("SpellChannel", channeling[player])
	fx:FireAllClients("charge", { caster = player, t = sp.charge, color = sp.color })
	task.delay(sp.charge, function()
		if not char.Parent or not hum or hum.Health <= 0 then channeling[player] = nil player:SetAttribute("SpellChannel", nil) return end
		fx:FireAllClients("beam", { caster = player, dir = d, t = sp.duration, length = sp.length, width = sp.width, color = sp.color })
		noise(head.Position, 140)
		local pyred, banner = {}, false
		local wp = RaycastParams.new()
		wp.FilterType = Enum.RaycastFilterType.Exclude
		local t0 = os.clock()
		while os.clock() - t0 < sp.duration do
			if not char.Parent or hum.Health <= 0 or char:GetAttribute("Downed") == true then break end
			local o = head.Position + d * 1.5
			wp.FilterDescendantsInstances = skipList({ workspace:FindFirstChild("Enemies") })
			local L = sp.length
			local wall = workspace:Raycast(o, d * L, wp)
			if wall then L = (wall.Position - o).Magnitude end
			for _, t in ipairs(enemies()) do
				local p = bodyPos(t[1])
				if p then
					local rel = p - o
					local along = rel:Dot(d)
					if along > 0 and along < L and (rel - d * along).Magnitude < sp.width / 2 + 1 then
						local wasBurning = burning[t[1]] ~= nil
						hurt(t[1], t[2], sp.damage, player, o, 40)
						if wasBurning and not pyred[t[1]] then
							pyred[t[1]] = true
							hurt(t[1], t[2], sp.pyre, player, o, 60)
							fx:FireAllClients("pyre", { pos = p, color = sp.color })
							if not banner then banner = true comboBanner(player, S.COMBOS.Pyre, p) end
						end
						if t[2].Health > 0 then ignite(t[1], player, S.SPELLS.Kitsunebi.burnDps, 3, sp.color) end
					end
				end
			end
			task.wait(sp.tick)
		end
		channeling[player] = nil
		player:SetAttribute("SpellChannel", nil)
	end)
end

---------------------------------------------------------------------------- the world tick
task.spawn(function()
	local burnAcc = 0
	while true do
		local dt = task.wait(0.1)
		local t = now()
		local list = enemies()
		-- burning: tick damage every 0.5 s
		burnAcc += dt
		if burnAcc >= 0.5 then
			for e, b in pairs(burning) do
				local h = e.Parent and e:FindFirstChildOfClass("Humanoid")
				if not h or h.Health <= 0 or t >= b.untilT or not b.player.Parent then
					extinguish(e)
				else
					hurt(e, h, b.dps * burnAcc, b.player, bodyPos(e) or e:GetPivot().Position, 8)
				end
			end
			burnAcc = 0
		end
		-- burning ground ignites whatever walks through
		for i = #groundFires, 1, -1 do
			local z = groundFires[i]
			if t >= z.untilT or not z.player.Parent then
				local part = z.part
				for _, pe in ipairs(part:GetDescendants()) do if pe:IsA("ParticleEmitter") then pe.Enabled = false end end
				Debris:AddItem(part, 1.2)
				table.remove(groundFires, i)
			else
				for _, e in ipairs(list) do
					if flat(e[3].Position, z.pos) <= z.radius and math.abs(e[3].Position.Y - z.pos.Y) < 6 then
						ignite(e[1], z.player, S.SPELLS.Kitsunebi.burnDps, 2, z.color)
					end
				end
			end
		end
		-- thorns hold anything inside until they wither
		for i = #vineZones, 1, -1 do
			local z = vineZones[i]
			if t >= z.untilT then
				for _, v in ipairs(z.models) do
					task.spawn(function()
						for k = 7, 0, -1 do
							if not v.m.Parent then return end
							v.m:ScaleTo(math.max(0.02, v.s * k / 8))
							task.wait(0.04)
						end
						v.m:Destroy()
					end)
				end
				table.remove(vineZones, i)
			else
				for _, e in ipairs(list) do
					if flat(e[3].Position, z.pos) <= z.radius and math.abs(e[3].Position.Y - z.pos.Y) < 7 then pin(e[1], z.untilT) end
				end
			end
		end
		-- the ward: nothing unclean crosses the rope
		for i = #wards, 1, -1 do
			local w = wards[i]
			if t >= w.untilT then
				if w.model.Parent then w.model:Destroy() end
				if w.dome.Parent then w.dome:Destroy() end
				table.remove(wards, i)
			else
				for _, e in ipairs(list) do
					local rpos = e[3].Position
					local off = Vector3.new(rpos.X - w.pos.X, 0, rpos.Z - w.pos.Z)
					if off.Magnitude < w.radius + 1 and math.abs(rpos.Y - w.pos.Y) < 8 then
						local dir = off.Magnitude > 0.1 and off.Unit or Vector3.new(1, 0, 0)
						local goal = w.pos + dir * (w.radius + 1.6)
						e[1]:PivotTo(e[1]:GetPivot() + Vector3.new(goal.X - rpos.X, 0, goal.Z - rpos.Z))
						e[3].AssemblyLinearVelocity = dir * 16 + Vector3.new(0, 3, 0)
						if not w.touched[e[1]] then
							w.touched[e[1]] = true
							if w.player.Parent then hurt(e[1], e[2], 6, w.player, w.pos, 10) end
							fx:FireAllClients("wardHit", { pos = w.pos + dir * w.radius + Vector3.new(0, 2.5, 0), color = S.SPELLS.Kekkai.color })
						end
					end
				end
			end
		end
	end
end)

---------------------------------------------------------------------------- Kegare + casting
local function refreshKegare(p)
	if p and p.Parent then p:SetAttribute("Kegare", ServerInventory.GetTotalQuantity(p, S.KEGARE_ITEM) or 0) end
end
local function spend(p, n)
	if ServerInventory.GetTotalQuantity(p, S.KEGARE_ITEM) < n then return false end
	if not ServerInventory.RemoveById(p, S.KEGARE_ITEM, n) then return false end
	hooks.InventoryChanged:Fire(p)
	refreshKegare(p)
	return true
end
hooks:WaitForChild("InventoryChanged").Event:Connect(function(p)
	if typeof(p) == "Instance" and p:IsA("Player") then task.defer(refreshKegare, p) end
end)
task.spawn(function()
	while true do
		for _, p in ipairs(Players:GetPlayers()) do refreshKegare(p) end
		task.wait(2)
	end
end)

local ready = {} -- player -> { spellId -> server time }
local lastReq = {}
local function setReady(p, id, t)
	ready[p] = ready[p] or {}
	ready[p][id] = t
	p:SetAttribute("SpellReady_" .. id, t)
end
local function canCast(p)
	local char = p.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or not char:FindFirstChild("HumanoidRootPart") or not char:FindFirstChild("Head") then return nil end
	if char:GetAttribute("Downed") == true or char:GetAttribute("IsGrabbed") == true or p:GetAttribute("IsGrabbed") == true then return nil end
	if p:GetAttribute("InGame") ~= true and not IS_STUDIO then return nil end
	if channeling[p] and now() < channeling[p] then return nil end
	return char
end
local function deny(p, why)
	fx:FireClient(p, "denied", { why = why })
end

castRemote.OnServerEvent:Connect(function(p, action, id, aimPos)
	if typeof(action) ~= "string" or typeof(id) ~= "string" then return end
	local sp = S.SPELLS[id]
	if not sp or not (id == S.ULTIMATE or table.find(S.LOADOUT, id)) then return end
	local tnow = os.clock()
	if lastReq[p] and tnow - lastReq[p] < 0.2 then return end
	lastReq[p] = tnow
	local char = canCast(p)
	if not char then return end
	ready[p] = ready[p] or {}
	local t = now()
	local r = ready[p][id] or 0
	if action == "haste" then
		if sp.ultimate or r - t < 0.5 or S.level(p, id) <= 0 then return end
		if not spend(p, S.HASTE_COST) then deny(p, ("Not enough Kegare (%d needed)."):format(S.HASTE_COST)) return end
		setReady(p, id, t + (r - t) * S.HASTE_FACTOR)
		fx:FireClient(p, "haste", { id = id })
		return
	end
	if action ~= "cast" then return end
	if t < r - 0.15 then return end
	local lv = S.level(p, id)
	if lv <= 0 then deny(p, ("%s is sealed. Unseal it at the Purify Shrine."):format(sp.name)) return end
	local st = S.stats(id, lv)
	if typeof(aimPos) ~= "Vector3" or aimPos ~= aimPos or (aimPos - char.Head.Position).Magnitude > 600 then
		aimPos = char.Head.Position + char.HumanoidRootPart.CFrame.LookVector * 30
	end
	if st.kegare then
		local need = math.max(1, math.floor(st.kegare + 0.5))
		if not spend(p, need) then deny(p, ("%s needs %d Kegare."):format(sp.name, need)) return end
	end
	setReady(p, id, t + st.cooldown)
	fx:FireAllClients("cast", { caster = p, id = id, color = sp.color })
	local ok, err = pcall(SPELL[id], p, char, aimPos, st)
	if not ok then warn("[SpellService] " .. id .. ": " .. tostring(err)) end
end)

Players.PlayerRemoving:Connect(function(p)
	ready[p], lastReq[p], channeling[p] = nil, nil, nil
end)

print("[SpellService] Active - " .. table.concat(S.LOADOUT, ", ") .. " + " .. S.ULTIMATE)
