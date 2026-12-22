-- SpellUnknown (ModuleScript, ServerScriptService): the five ??? spells (0.5%, Dec 22 2026).
-- The same file runs in every place: Sanctuary (combat sim), Shimokawa Ward and Tokyo Death Highway.
--   HYAKKI       FORBIDDEN  plant the night-parade standard: anomalies around it get a command ofuda and fight for
--                           you. Press the spell again while it stands to send them where you aim.
--   KATASHIRO    WOOD       fold a squad of ofuda spearmen that march with you, fight, and draw the dead onto themselves.
--   GASHADOKURO  EARTH      the starving giant climbs out of the ground, slams what you aimed at, crushes the biggest one.
--   OBOROGURUMA  FIRE       a demon-faced ox-cart charges down your line of sight and runs everything over.
--   SUSANOO      WATER      a walking typhoon around the Kusanagi: pulls, soaks, strikes, then the sword falls.
-- SpellService calls attach(api) once and command(...) before its cooldown check. Looks: Modules.SpellUnknownFx.
local Players = game:GetService("Players")
local Debris = game:GetService("Debris")

local U = {}
local A -- api from SpellService
local S

local parades = {}  -- [player] = { pos, radius, untilT, thralls = { [model] = fuda }, sp, goal }
local squads = {}   -- { player, sp, untilT, men = { {m, root, hum, pos, look, nextHit, slot} } }

local function v2(v) return Vector3.new(v.X, 0, v.Z) end
local function unit(v, fallback) return v.Magnitude > 0.05 and v.Unit or (fallback or Vector3.zAxis) end
local function alive(e)
	local h = e and e.Parent and e:FindFirstChildOfClass("Humanoid")
	return h ~= nil and h.Health > 0
end
local function isThrall(e) return (e:GetAttribute("ThrallUntil") or 0) > A.now() end
-- when a combo partner was last cast (attach wraps those casts)
local lastCast = setmetatable({}, { __mode = "k" })
local PARTNERS = { "Iwanami", "Inazuma", "Amaterasu", "Tsukuyomi", "Mizuchi", "Yaiba" }
local function castWithin(player, id, sec)
	local t = lastCast[player] and lastCast[player][id]
	return t ~= nil and A.now() - t <= sec
end
-- everything the player is fighting: anomalies that are not under a command ofuda
-- (in the lobby's combat simulation A.enemies() also lists the players in it: never the caster)
local function hostiles(owner)
	local out, me = {}, owner and owner.Character
	for _, t in ipairs(A.enemies()) do if t[1] ~= me and not isThrall(t[1]) then table.insert(out, t) end end
	return out
end
local function areaHit(player, pos, radius, dmg, force, falloff, knock)
	local n = 0
	for _, t in ipairs(hostiles(player)) do
		local d = A.flat(t[3].Position, pos)
		if d <= radius and math.abs(t[3].Position.Y - pos.Y) < 16 then
			n += 1
			A.hurt(t[1], t[2], dmg * (1 - (falloff or 0.3) * d / radius), player, pos, force)
			if knock and t[2].Health > 0 then A.knock(t[1], player, knock) end
		end
	end
	return n
end
-- the anomaly inside `radius` of `around` with the most others near it
local function crowd(owner, around, radius, grip)
	local best, bestN
	local list = hostiles(owner)
	for _, t in ipairs(list) do
		local p = t[3].Position
		if A.flat(p, around) <= radius and math.abs(p.Y - around.Y) < 16 then
			local n = 0
			for _, o in ipairs(list) do if A.flat(o[3].Position, p) <= (grip or 8) then n += 1 end end
			if not bestN or n > bestN then best, bestN = p, n end
		end
	end
	return best
end
local function groundOr(pos) return A.groundAt(pos + Vector3.new(0, 6, 0)) or A.groundAt(pos) or pos end
local function footOf(root) return groundOr(root.Position - Vector3.new(0, 2.6, 0)) end

---------------------------------------------------------------------------- HYAKKI
local THRALL_ATTRS = { "ThrallUntil", "ThrallOwner", "ThrallGoal", "ThrallGoalUntil", "ThrallHome" }
local function unbind(parade, e, burst)
	local fuda = parade.thralls[e]
	parade.thralls[e] = nil
	if typeof(fuda) == "Instance" and fuda.Parent then fuda:Destroy() end
	if not e.Parent then return end
	for _, a in ipairs(THRALL_ATTRS) do e:SetAttribute(a, nil) end
	if burst and alive(e) and parade.player.Parent then -- the ofuda burns off its face
		A.hurt(e, e:FindFirstChildOfClass("Humanoid"), parade.sp.damage, parade.player, parade.pos, 14)
		A.ignite(e, parade.player, 9, 4, Color3.fromRGB(255, 132, 60))
	end
end
local function endParade(player, parade)
	if parade.done then return end
	parade.done = true
	if parades[player] == parade then parades[player] = nil end
	if player.Parent then player:SetAttribute("HyakkiUntil", nil) end
	for e in pairs(table.clone(parade.thralls)) do unbind(parade, e, true) end
	A.fx:FireAllClients("hyakki", { phase = "end", id = "Hyakki", key = parade.key, pos = parade.pos })
end
local function bind(parade, e, h)
	local head = e:FindFirstChild("Head")
	if not head then return end
	e:SetAttribute("ThrallOwner", parade.player.UserId)
	e:SetAttribute("ThrallHome", parade.pos)
	if parade.goal then
		e:SetAttribute("ThrallGoal", parade.goal)
		e:SetAttribute("ThrallGoalUntil", parade.goalUntil)
	end
	e:SetAttribute("ThrallUntil", parade.untilT)
	local fuda
	local src = A.Assets:FindFirstChild("SK_HyakkiFuda")
	local part = src and src:FindFirstChild("Fuda")
	if part then
		fuda = part:Clone()
		fuda.Name = "CommandOfuda"
		fuda.Anchored, fuda.CanCollide, fuda.CanQuery, fuda.CanTouch, fuda.Massless = false, false, false, false, true
		local rel = CFrame.new(0, 0.46, -0.66) * CFrame.Angles(math.rad(-4), 0, math.rad(math.random(-7, 7))) * part.CFrame
		fuda.CFrame = head.CFrame * rel
		local w = Instance.new("Weld")
		w.Part0, w.Part1, w.C0 = head, fuda, rel
		w.Parent = fuda
		fuda.Parent = e
	end
	parade.thralls[e] = fuda or true
	h.Health = math.min(h.MaxHealth, h.Health + h.MaxHealth * 0.35) -- the ofuda holds it together
	A.fx:FireAllClients("hyakki", { phase = "bind", id = "Hyakki", pos = head.Position })
end

---------------------------------------------------------------------------- KATASHIRO
local function makeSoldier(squad, i, pos, look)
	local m = Instance.new("Model")
	m.Name = "Katashiro"
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1)
	root.Transparency = 1
	root.Anchored, root.CanCollide, root.CanTouch, root.CanQuery = true, false, false, false
	root.CFrame = CFrame.lookAt(pos + Vector3.new(0, 3, 0), pos + Vector3.new(0, 3, 0) + look)
	root.Parent = m
	local hum = Instance.new("Humanoid")
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.RequiresNeck = false
	hum.BreakJointsOnDeath = false
	pcall(function() hum.EvaluateStateMachine = false end)
	hum.MaxHealth = squad.sp.hp
	hum.Health = squad.sp.hp
	hum.Parent = m
	m.PrimaryPart = root
	m:SetAttribute("Targetable", true) -- EnemyBrain goes for them like for the allies
	m:SetAttribute("Katashiro", true)
	m:SetAttribute("Owner", squad.player.UserId)
	m.Parent = workspace:FindFirstChild("Allies") or A.folder
	return { m = m, root = root, hum = hum, pos = pos, look = look, slot = i, nextHit = A.now() + 0.7 + i * 0.12 }
end
local function dropSoldier(squad, man, why)
	if man.gone then return end
	man.gone = true
	if man.m.Parent then man.m:SetAttribute("Targetable", nil) end
	A.fx:FireAllClients("kata", { phase = "fall", id = "Katashiro", model = man.m, pos = man.pos, why = why })
	if squad.player.Parent then areaHit(squad.player, man.pos, 7, squad.sp.damage * 0.9, 20, 0.4, 14) end
	Debris:AddItem(man.m, 0.6)
end
-- keep the walk off walls: slide the step along them
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude
local function step(man, dir, dist)
	rp.FilterDescendantsInstances = A.skipList({ workspace:FindFirstChild("Enemies") })
	local from = man.pos + Vector3.new(0, 2.6, 0)
	local hit = workspace:Raycast(from, dir * (dist + 1.6), rp)
	if hit and hit.Instance.CanCollide then
		local slide = v2(dir - hit.Normal * dir:Dot(hit.Normal))
		if slide.Magnitude < 0.1 then return end
		dir = slide.Unit
		if workspace:Raycast(from, dir * (dist + 1.4), rp) then return end
	end
	local p = man.pos + dir * dist
	local g = A.groundAt(p)
	if g and math.abs(g.Y - man.pos.Y) < 5 then man.pos = Vector3.new(p.X, g.Y, p.Z) end
end

---------------------------------------------------------------------------- casts
local CAST = {}

CAST.Hyakki = function(player, char, aimPos, sp)
	if parades[player] then endParade(player, parades[player]) end
	local _, _, ground = A.aimImpact(char, aimPos, sp.range)
	A.fx:FireAllClients("cinematic", A.fxPack(sp, { caster = player, spell = "Hyakki", pos = ground, duration = 0.95 }))
	local parade = {
		player = player, sp = sp, pos = ground, radius = sp.radius, untilT = A.now() + 0.75 + sp.duration, thralls = {},
		key = player.UserId .. ":" .. math.floor(A.now() * 10), nextBind = A.now() + 0.85,
	}
	parades[player] = parade
	player:SetAttribute("HyakkiUntil", parade.untilT)
	local face = unit(v2(char.HumanoidRootPart.Position - ground), Vector3.zAxis)
	A.fx:FireAllClients("hyakki", A.fxPack(sp, { phase = "plant", key = parade.key, caster = player, pos = ground, face = face, radius = sp.radius, untilT = parade.untilT }))
	A.noise(ground, S.NOISE * 1.2)
	for _, sq in ipairs(squads) do
		if sq.player == player then sq.boost = 1.5 A.comboBanner(player, "DemonArmy", ground, "Hyakki", "Katashiro") break end
	end
	task.delay(0.72, function()
		if parade.done then return end
		areaHit(player, ground, 7, sp.damage * 0.7, 30, 0.3, 24)
		A.Kit.serverBlast(ground, 6, 90, player)
	end)
end

CAST.Katashiro = function(player, char, aimPos, sp)
	local root = char.HumanoidRootPart
	local look = unit(v2(aimPos - root.Position), root.CFrame.LookVector)
	local right = look:Cross(Vector3.yAxis)
	local foot = footOf(root)
	A.fx:FireAllClients("cinematic", A.fxPack(sp, { caster = player, spell = "Katashiro", pos = root.Position, duration = 0.85 }))
	for _, sq in ipairs(squads) do if sq.player == player then sq.untilT = 0 end end -- one squad at a time
	local n = math.floor(sp.count + 0.001)
	local squad = { player = player, sp = sp, untilT = A.now() + sp.life, men = {} }
	local models = {}
	for i = 1, n do
		local k = i - (n + 1) / 2
		local p = groundOr(foot + look * (6.5 - math.abs(k) * 0.9) + right * k * 3.6)
		if math.abs(p.Y - foot.Y) > 6 then p = Vector3.new(p.X, foot.Y, p.Z) end
		local man = makeSoldier(squad, i, p, look)
		table.insert(squad.men, man)
		table.insert(models, man.m)
	end
	table.insert(squads, squad)
	A.fx:FireAllClients("kata", A.fxPack(sp, { phase = "spawn", caster = player, models = models, pos = foot, untilT = squad.untilT }))
	A.noise(foot, S.NOISE)
	if parades[player] then squad.boost = 1.5 A.comboBanner(player, "DemonArmy", foot, "Hyakki", "Katashiro") end
end

CAST.Gashadokuro = function(player, char, aimPos, sp)
	local _, _, ground = A.aimImpact(char, aimPos, sp.range)
	local dir = unit(v2(ground - char.HumanoidRootPart.Position), char.HumanoidRootPart.CFrame.LookVector)
	local base = groundOr(ground + dir * 15)
	if math.abs(base.Y - ground.Y) > 8 then base = Vector3.new(base.X, ground.Y, base.Z) end
	local slams = math.floor(sp.slams + 0.001)
	local rise, gap = 1.35, 1.15
	local key = player.UserId .. ":" .. math.floor(A.now() * 10)
	A.fx:FireAllClients("cinematic", A.fxPack(sp, { caster = player, spell = "Gashadokuro", pos = ground, duration = 1.1 }))
	-- small hands come up first and hold whatever stands where you aimed, so the first fist finds it there
	local grips = {}
	for _, t in ipairs(hostiles(player)) do
		if A.flat(t[3].Position, ground) <= 14 and math.abs(t[3].Position.Y - ground.Y) < 10 and not Players:GetPlayerFromCharacter(t[1]) then
			A.pin(t[1], A.now() + rise + 0.8)
			if #grips < 6 then table.insert(grips, footOf(t[3])) end
		end
	end
	A.fx:FireAllClients("gasha", A.fxPack(sp, { phase = "rise", key = key, pos = base, aim = ground, rise = rise, life = rise + slams * gap + 2.7, grips = grips, caster = player }))
	A.noise(ground, S.NOISE * 1.7)
	task.delay(rise * 0.45, function()
		areaHit(player, base, 11, sp.damage * 0.5, 40, 0.3, 34)
		A.Kit.serverBlast(base, 9, 220, player)
	end)
	task.spawn(function()
		task.wait(rise)
		local last, quake = ground, false
		for i = 1, slams do
			if not player.Parent then return end
			local p = (i == 1 and (crowd(player, ground, 9) or ground)) or crowd(player, base, 25, 8) or last
			if A.flat(p, base) < 6 then p = base + unit(v2(p - base), unit(v2(ground - base))) * 7 end
			p = groundOr(p)
			last = p
			A.fx:FireAllClients("gasha", { phase = "slam", id = "Gashadokuro", key = key, pos = p, wind = 0.55, hand = (i % 2 == 1) and "R" or "L", radius = sp.radius })
			task.wait(0.55)
			areaHit(player, p, sp.radius, sp.damage, 46, 0.3, 34)
			A.Kit.serverBlast(p, sp.radius, 260, player)
			A.noise(p, S.NOISE * 1.4)
			if not quake then -- Iwanami's stone or an Ishigaki wall under the fist: it bursts
				if castWithin(player, "Iwanami", 9) then
					quake = true
					areaHit(player, p, sp.radius + 5, S.COMBOS.BoneQuake.bonus, 40, 0.2, 30)
					A.fx:FireAllClients("gasha", { phase = "quake", id = "Gashadokuro", pos = p, radius = sp.radius + 5 })
					A.comboBanner(player, "BoneQuake", p, "Gashadokuro", "Iwanami")
				end
			end
			task.wait(gap - 0.55)
		end
		-- the crush: the healthiest anomaly in reach is picked up and closed in the fist
		local target, best
		for _, t in ipairs(hostiles(player)) do
			if A.flat(t[3].Position, base) <= 26 and not Players:GetPlayerFromCharacter(t[1]) and t[1]:GetAttribute("IsBoss") ~= true and (not best or t[2].Health > best) then target, best = t, t[2].Health end
		end
		if target and player.Parent then
			local e, h, r = target[1], target[2], target[3]
			A.pin(e, A.now() + 2.4)
			A.fx:FireAllClients("gasha", { phase = "grab", id = "Gashadokuro", key = key, model = e, pos = r.Position })
			task.wait(0.5)
			if not e.Parent then return end
			local was = r.Anchored
			r.Anchored = true
			local from = r.CFrame
			local up = base + unit(v2(ground - base)) * 9 + Vector3.new(0, 13, 0)
			for k = 1, 14 do
				if not e.Parent then return end
				r.CFrame = CFrame.new(from.Position:Lerp(up, 1 - (1 - k / 14) ^ 2)) * from.Rotation * CFrame.Angles(0, 0, math.sin(k) * 0.25)
				task.wait(0.05)
			end
			task.wait(0.15)
			if e.Parent then
				r.Anchored = was
				A.hurt(e, h, sp.crush, player, up, 30)
			end
			A.fx:FireAllClients("gasha", { phase = "crush", id = "Gashadokuro", key = key, pos = up })
		end
	end)
end

-- how far the cart can run: it goes through people, props and cars, and dies against a building
local function runLength(from, dir, want)
	local ex = A.skipList({ workspace:FindFirstChild("Enemies"), workspace:FindFirstChild("Vehicles") })
	local best = want
	for _, h in ipairs({ 4, 8 }) do
		rp.FilterDescendantsInstances = ex
		local at, left = from + Vector3.new(0, h, 0), want
		for _ = 1, 8 do
			local hit = workspace:Raycast(at, dir * left, rp)
			if not hit then break end
			local q = hit.Instance
			local wall = q.CanCollide and q.Transparency < 0.9 and math.abs(hit.Normal.Y) < 0.5
				and (q:IsA("Terrain") or (q.Anchored and math.max(q.Size.X, q.Size.Y, q.Size.Z) > 14 and q.Position.Y + q.Size.Y / 2 > from.Y + 5))
			if wall then
				best = math.min(best, A.flat(hit.Position, from) - 5)
				break
			end
			local gone = (hit.Position - at).Magnitude + 0.2
			at, left = at + dir * gone, left - gone
			if left <= 1 then break end
		end
	end
	return math.max(best, 18)
end
CAST.Oboroguruma = function(player, char, aimPos, sp)
	local root = char.HumanoidRootPart
	local dir = unit(v2(aimPos - root.Position), root.CFrame.LookVector)
	local foot = footOf(root)
	local start = groundOr(foot - dir * 16)
	if math.abs(start.Y - foot.Y) > 6 then start = Vector3.new(start.X, foot.Y, start.Z) end
	local wind = 0.8
	local back = A.flat(start, foot)
	local length = back + runLength(foot, dir, sp.length - back)
	A.fx:FireAllClients("cinematic", A.fxPack(sp, { caster = player, spell = "Oboroguruma", pos = start, duration = 0.95 }))
	A.fx:FireAllClients("cart", A.fxPack(sp, { phase = "run", pos = start, dir = dir, speed = sp.speed, length = length, wind = wind, caster = player }))
	A.noise(start, S.NOISE)
	task.spawn(function()
		task.wait(wind)
		local t0 = A.now()
		local seen, lastBlast, lastTouch, burning = {}, 0, 0, false
		local y = start.Y
		while player.Parent do
			local d = (A.now() - t0) * sp.speed
			if d > length then break end
			local p = start + dir * d
			local g = A.groundAt(Vector3.new(p.X, y + 3, p.Z))
			if g and math.abs(g.Y - y) < 6 then y = g.Y end
			p = Vector3.new(p.X, y, p.Z)
			local cf = CFrame.lookAt(p, p + dir)
			for _, t in ipairs(hostiles(player)) do
				if not seen[t[1]] then
					local l = cf:PointToObjectSpace(t[3].Position)
					if math.abs(l.X) < sp.width / 2 and math.abs(l.Z) < 9.5 and l.Y > -4 and l.Y < 12 then
						seen[t[1]] = true
						A.hurt(t[1], t[2], sp.damage, player, p - dir * 6 - cf.RightVector * l.X * 0.5, sp.force)
						A.ignite(t[1], player, sp.burnDps, sp.burnTime, sp.color)
						if t[2].Health > 0 then A.knock(t[1], player, sp.force) end
						A.fx:FireAllClients("cart", { phase = "hit", id = "Oboroguruma", pos = t[3].Position, dir = dir })
					end
				end
			end
			if not burning then -- driving through burning ground sets the wheels alight for good
				for _, gf in ipairs(A.zones.groundFires) do
					if gf.untilT > A.now() and A.flat(gf.pos, p) < gf.radius + 6 then
						burning = true
						A.comboBanner(player, "WheelsOfFire", p, "Oboroguruma", "Kitsunebi")
						break
					end
				end
			end
			if d - lastTouch > 9 then -- its own ghost fire sets off every "any fire" combo on the way
				lastTouch = d
				A.fireTouch(player, "Oboroguruma", p, 6)
			end
			if d - lastBlast > 14 then
				lastBlast = d
				A.Kit.serverBlast(p + dir * 6, 7, 170, player)
				if burning then A.addGroundFire(p, 5, 5, player, S.COMBOS.WheelsOfFire.color) end
				A.noise(p, S.NOISE)
			end
			task.wait(0.05)
		end
		if not player.Parent then return end
		local e = start + dir * length
		e = groundOr(Vector3.new(e.X, y, e.Z))
		areaHit(player, e, 13, sp.damage * 0.6, 48, 0.4, 30)
		A.addGroundFire(e, 6, 4, player, sp.color)
		A.Kit.serverBlast(e, 11, 260, player)
	end)
end

CAST.Susanoo = function(player, char, aimPos, sp)
	local _, _, ground = A.aimImpact(char, aimPos, sp.range)
	local dir = unit(v2(ground - char.HumanoidRootPart.Position), char.HumanoidRootPart.CFrame.LookVector)
	local key = player.UserId .. ":" .. math.floor(A.now() * 10)
	A.fx:FireAllClients("cinematic", A.fxPack(sp, { caster = player, spell = "Susanoo", pos = ground, duration = 1.05 }))
	A.fx:FireAllClients("typhoon", A.fxPack(sp, { phase = "open", key = key, pos = ground, radius = sp.radius, life = sp.duration, caster = player }))
	A.noise(ground, S.NOISE * 1.6)
	task.spawn(function()
		task.wait(0.8)
		local pos = ground
		local t0 = A.now()
		local nextBolt, nextTick, nextMove, wrath, noble = t0 + 0.5, t0, 0, false, false
		while A.now() - t0 < sp.duration and player.Parent do
			local dt = task.wait(0.1)
			-- drifts toward the thickest crowd, otherwise straight on
			local c = crowd(player, pos, sp.radius * 2.2, 10)
			if not c or A.flat(c, pos) > 3 then
				local go = c and unit(v2(c - pos), dir) or dir
				local p = pos + go * (sp.speed * dt)
				local g = A.groundAt(p + Vector3.new(0, 2, 0))
				if g and math.abs(g.Y - pos.Y) < 6 then pos = Vector3.new(p.X, g.Y, p.Z) end
			end
			local t = A.now()
			if t >= nextMove then
				nextMove = t + 0.2
				A.fx:FireAllClients("typhoon", { phase = "move", key = key, pos = pos })
			end
			local hit = t >= nextTick
			if hit then nextTick = t + 0.5 end
			local near = {}
			for _, x in ipairs(hostiles(player)) do
				local off = v2(pos - x[3].Position)
				local d = off.Magnitude
				if d <= sp.radius * 1.35 and math.abs(x[3].Position.Y - pos.Y) < 24 then
					table.insert(near, x)
					A.soak(x[1], 4)
					if x[1]:GetAttribute("IsBoss") ~= true and not x[3].Anchored then
						local inn = unit(off)
						local tang = Vector3.new(-inn.Z, 0, inn.X)
						local k = 1 - math.clamp(d / (sp.radius * 1.35), 0, 1)
						x[3].AssemblyLinearVelocity = inn * (d > 4 and 13 + 20 * k or -4) + tang * (16 + 22 * k) + Vector3.new(0, d < 9 and 9 or 3, 0)
					end
					if hit then A.hurt(x[1], x[2], sp.damage, player, pos, 16) end
				end
			end
			if not noble then
				for _, sib in ipairs({ "Amaterasu", "Tsukuyomi" }) do
					if castWithin(player, sib, 7) then
						noble = true
						A.comboBanner(player, "NobleChildren", pos, "Susanoo", sib)
						areaHit(player, pos, sp.radius * 1.3, S.COMBOS.NobleChildren.bonus, 50, 0.2, 40)
						A.fx:FireAllClients("typhoon", { phase = "noble", id = "Susanoo", key = key, pos = pos, radius = sp.radius * 1.3, color = S.COMBOS.NobleChildren.color })
						break
					end
				end
			end
			-- fires go out in the rain
			for _, gf in ipairs(A.zones.groundFires) do if A.flat(gf.pos, pos) < sp.radius then gf.untilT = 0 end end
			if t >= nextBolt then
				nextBolt = t + (wrath and 0.42 or 0.85)
				local x = #near > 0 and near[math.random(1, #near)] or nil
				local at = x and A.bodyPos(x[1]) or (pos + Vector3.new(math.random(-12, 12), 0, math.random(-12, 12)))
				A.fx:FireAllClients("typhoon", { phase = "bolt", id = "Susanoo", key = key, pos = at })
				if x then areaHit(player, at, 5, sp.bolt, 26, 0.3, 18) end
				if not wrath then -- iron chains or a fresh thunder talisman in the storm: the sky answers twice as fast
					local rod
					for _, cz in ipairs(A.zones.chainZones) do if cz.untilT > t and A.flat(cz.pos, pos) < sp.radius + cz.radius then rod = "Kanashibari" end end
					if castWithin(player, "Inazuma", 8) then rod = "Inazuma" end
					if rod then
						wrath = true
						A.comboBanner(player, "HeavensWrath", pos, "Susanoo", rod)
					end
				end
			end
		end
		A.fx:FireAllClients("typhoon", { phase = "fall", id = "Susanoo", key = key, pos = pos, radius = sp.radius })
		task.wait(0.42)
		if player.Parent then
			areaHit(player, pos, sp.radius, sp.finish, 60, 0.35, 44)
			A.Kit.serverBlast(pos, sp.radius * 0.8, 600, player)
			A.noise(pos, S.NOISE * 1.7)
		end
	end)
end

---------------------------------------------------------------------------- the tick: parades and paper squads
local function thrust(sq, man)
	A.fx:FireAllClients("kata", { phase = "thrust", id = "Katashiro", model = man.m })
	local origin, look = man.pos, man.look
	task.delay(0.16, function()
		if man.gone or not sq.player.Parent then return end
		for _, x in ipairs(hostiles(sq.player)) do
			local o = v2(x[3].Position - origin)
			local f = o:Dot(look)
			if f > 0 and f < 8.6 and (o - look * f).Magnitude < 1.9 and math.abs(x[3].Position.Y - origin.Y) < 7 then
				A.hurt(x[1], x[2], sq.sp.damage * (sq.boost or 1), sq.player, origin, 16)
				if sq.pyre then A.ignite(x[1], sq.player, 12, 4, S.COMBOS.PaperPyre.color) end
				local b = A.EnemyBrain.getByModel(x[1])
				if b and x[2].Health > 0 and math.random() < 0.3 and b.config.CanBeKicked ~= false and b.state ~= "Ragdoll" and b.state ~= "GettingUp" then pcall(b.enterStagger, b) end
			end
		end
	end)
end
local function tickSquad(sq, t, foes)
	local pl = sq.player
	local char = pl.Parent and pl.Character
	local croot = char and char:FindFirstChild("HumanoidRootPart")
	local left, taken = 0, {}
	for _, man in ipairs(sq.men) do
		if not man.gone then
			if t >= sq.untilT or not pl.Parent then
				dropSoldier(sq, man, "time")
			elseif man.hum.Health <= 0 or not man.m.Parent then
				dropSoldier(sq, man, "torn")
			else
				left += 1
				local best, bestD
				for _, x in ipairs(foes) do
					local d = A.flat(x[3].Position, man.pos)
					if croot and A.flat(x[3].Position, croot.Position) > 58 then d += 60 end
					d += (taken[x[1]] or 0) * 7 -- spread out over the crowd
					if d < 46 and math.abs(x[3].Position.Y - man.pos.Y) < 9 and (not bestD or d < bestD) then best, bestD = x, d end
				end
				if best then
					taken[best[1]] = (taken[best[1]] or 0) + 1
					local off = v2(best[3].Position - man.pos)
					man.look = unit(off, man.look)
					if off.Magnitude > 6.2 then
						step(man, man.look, math.min(off.Magnitude - 5.6, sq.sp.speed * 0.1))
					elseif off.Magnitude < 3.4 then
						step(man, -man.look, sq.sp.speed * 0.05)
					end
					if off.Magnitude <= 7.6 and t >= man.nextHit then
						man.nextHit = t + 0.95 + math.random() * 0.2
						thrust(sq, man)
					end
				elseif croot then -- no one to fight: march in two files around the caster
					local fwd = unit(v2(croot.CFrame.LookVector))
					local cf = CFrame.lookAt(croot.Position, croot.Position + fwd)
					local side = (man.slot % 2 == 0) and 1 or -1
					local want = (cf * CFrame.new(side * 4.4, 0, 1.5 + (math.ceil(man.slot / 2) - 1) * 4.6)).Position
					local off = v2(want - man.pos)
					if off.Magnitude > 60 or (off.Magnitude > 14 and math.abs(want.Y - 3 - man.pos.Y) > 9) then
						man.pos = groundOr(want - Vector3.new(0, 2.6, 0)) -- riding off in the Humvee: they fold and unfold beside you
					elseif off.Magnitude > 1.6 then
						man.look = unit(off, man.look)
						step(man, man.look, math.min(off.Magnitude, (off.Magnitude > 12 and 26 or sq.sp.speed) * 0.1))
					else
						man.look = unit(man.look:Lerp(fwd, 0.25), man.look)
					end
				end
				if not sq.pyre then
					for _, gf in ipairs(A.zones.groundFires) do
						if gf.untilT > t and A.flat(gf.pos, man.pos) < gf.radius + 1 then
							sq.pyre = true
							A.comboBanner(pl, "PaperPyre", man.pos, "Katashiro", "Kitsunebi")
							A.fx:FireAllClients("kata", { phase = "pyre", id = "Katashiro", models = (function() local l = {} for _, o in ipairs(sq.men) do if not o.gone then table.insert(l, o.m) end end return l end)() })
							break
						end
					end
				end
				local at = man.pos + Vector3.new(0, 3, 0)
				local goal = CFrame.lookAt(at, at + man.look)
				if (goal.Position - man.root.Position).Magnitude > 0.01 or goal.LookVector:Dot(man.root.CFrame.LookVector) < 0.9995 then man.root.CFrame = goal end
			end
		end
	end
	return left
end
local function tick10()
	local t = A.now()
	for player, pr in pairs(parades) do
		if t >= pr.untilT or not player.Parent then
			endParade(player, pr)
		else
			local n = 0
			for e, f in pairs(pr.thralls) do
				if alive(e) then
					n += 1
				else
					pr.thralls[e] = nil
					if typeof(f) == "Instance" and f.Parent then f:Destroy() end
				end
			end
			if t >= pr.nextBind and n < math.floor(pr.sp.count + 0.001) then
				pr.nextBind = t + 0.25
				local best, bestD
				for _, x in ipairs(hostiles(player)) do
					local d = A.flat(x[3].Position, pr.pos)
					if d <= pr.radius and math.abs(x[3].Position.Y - pr.pos.Y) < 14 and x[1]:GetAttribute("IsBoss") ~= true
						and A.EnemyBrain.getByModel(x[1]) and (not bestD or d < bestD) then best, bestD = x, d end
				end
				if best then bind(pr, best[1], best[2]) end
			end
		end
	end
	if #squads > 0 then
		for i = #squads, 1, -1 do
			if tickSquad(squads[i], t, hostiles(squads[i].player)) == 0 then table.remove(squads, i) end
		end
	end
end

---------------------------------------------------------------------------- public
-- shared with ServerScriptService.SpellYokai
U.lib = { hostiles = hostiles, areaHit = areaHit, crowd = crowd, groundOr = groundOr, footOf = footOf, castWithin = castWithin, runLength = runLength }

function U.attach(api)
	A = api
	S = api.S
	for id, f in pairs(CAST) do api.SPELL[id] = f end
	for _, id in ipairs(PARTNERS) do
		local f = api.SPELL[id]
		if f then
			api.SPELL[id] = function(player, ...)
				lastCast[player] = lastCast[player] or {}
				lastCast[player][id] = A.now()
				return f(player, ...)
			end
		end
	end
	task.spawn(function()
		while true do
			task.wait(0.1)
			local ok, err = pcall(tick10)
			if not ok then warn("[SpellUnknown] " .. tostring(err)) end
		end
	end)
	Players.PlayerRemoving:Connect(function(p) if parades[p] then endParade(p, parades[p]) end end)
end

-- pressed again while the standard stands: order the parade to the aimed spot (no cooldown, no cost)
local lastOrder = {}
function U.command(player, id, char, aimPos)
	local pr = id == "Hyakki" and parades[player]
	if not pr or pr.done or typeof(aimPos) ~= "Vector3" or aimPos ~= aimPos then return false end
	if A.now() < (lastOrder[player] or 0) + 0.35 then return true end
	lastOrder[player] = A.now()
	-- the spot itself, not the first body in the way: the parade usually stands between you and it
	local from = char.HumanoidRootPart.Position
	local off = v2(aimPos - from)
	if off.Magnitude > 140 then off = off.Unit * 140 end
	local ground = groundOr(Vector3.new(from.X + off.X, math.clamp(aimPos.Y, from.Y - 40, from.Y + 40) + 1, from.Z + off.Z))
	pr.goal, pr.goalUntil = ground, A.now() + 7
	local n = 0
	for e in pairs(pr.thralls) do
		if e.Parent then
			e:SetAttribute("ThrallGoal", ground)
			e:SetAttribute("ThrallGoalUntil", pr.goalUntil)
			n += 1
		end
	end
	A.fx:FireAllClients("hyakki", { phase = "command", id = "Hyakki", key = pr.key, pos = ground, count = n, caster = player })
	return true
end

return U
