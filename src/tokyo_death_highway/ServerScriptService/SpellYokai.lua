-- SpellYokai (ModuleScript, ServerScriptService): five spells of Dec 22 2026. Same file in every place.
--   TENGU       WOOD       the goblin's feather fan: gales roll out in a cone, throw everything down, carry fire with them.
--   TSUCHIGUMO  EARTH      the earth spider climbs out, wraps the crowd in silk and stabs what it caught.
--   BONSHO      METAL      a temple bell falls on the strongest one near the mark, then tolls: every toll is a shockwave.
--   SUZAKU      FIRE       the vermilion bird flies down the street, burns a lane, climbs and dives on the crowd.
--   KUCHISAKE   FORBIDDEN  the lights go out; giant shears close on one anomaly after another. The badly hurt are cut in two.
-- SpellService calls attach(api) once. Helpers come from SpellUnknown.lib. Looks: Modules.SpellYokaiFx.
local Players = game:GetService("Players")

local Y = {}
local A, S, L -- api, SpellData, SpellUnknown.lib

local function v2(v) return Vector3.new(v.X, 0, v.Z) end
local function unit(v, fb) return v.Magnitude > 0.05 and v.Unit or (fb or Vector3.zAxis) end
local function key(player) return player.UserId .. ":" .. math.floor(A.now() * 10) end
local function isPlayer(e) return Players:GetPlayerFromCharacter(e) ~= nil end
local function boss(e) return e:GetAttribute("IsBoss") == true end
local function stagger(e, h)
	local b = A.EnemyBrain.getByModel(e)
	if b and h.Health > 0 and b.config.CanBeKicked ~= false and b.state ~= "Ragdoll" and b.state ~= "GettingUp" then pcall(b.enterStagger, b) end
end
local function firesNear(pos, r)
	for _, gf in ipairs(A.zones.groundFires) do if gf.untilT > A.now() and A.flat(gf.pos, pos) <= gf.radius + r then return gf end end
	return nil
end
local function push(x, vel) -- shove a body that is free to move
	if not boss(x[1]) and not x[3].Anchored and not isPlayer(x[1]) then x[3].AssemblyLinearVelocity = vel end
end

local CAST = {}

---------------------------------------------------------------------------- TENGU
CAST.Tengu = function(player, char, aimPos, sp)
	local root = char.HumanoidRootPart
	local dir = unit(v2(aimPos - root.Position), root.CFrame.LookVector)
	local foot = L.footOf(root)
	local n, gap, wind = math.floor(sp.sweeps + 0.001), 0.72, 0.5
	A.fx:FireAllClients("cinematic", A.fxPack(sp, { caster = player, spell = "Tengu", pos = root.Position, duration = 0.8 }))
	A.fx:FireAllClients("tengu", A.fxPack(sp, { phase = "fan", caster = player, pos = foot, dir = dir, range = sp.range, angle = sp.angle, sweeps = n, gap = gap, wind = wind }))
	A.noise(foot, S.NOISE)
	local storm, flock = false, false
	-- a flock of your own rides the wind: faster, harder, and it stays longer
	for _, cr in ipairs(A.zones.crows) do
		if cr.player == player and not cr.tengu and (cr.pos - foot).Magnitude < 70 then
			cr.tengu = true
			cr.sp = table.clone(cr.sp)
			cr.sp.speed, cr.sp.damage, cr.sp.hits = (cr.sp.speed or 44) * 1.5, cr.sp.damage * S.COMBOS.MountainFlock.mult, (cr.sp.hits or 6) + 3
			cr.untilT += 3
			if not flock then flock = true A.comboBanner(player, "MountainFlock", cr.pos, "Tengu", "Shikigami") end
		end
	end
	local half = math.cos(math.rad(sp.angle / 2))
	task.spawn(function()
		task.wait(wind)
		for k = 1, n do
			if not player.Parent then return end
			local hit = {}
			for i = 1, 3 do A.Kit.serverBlast(foot + dir * (sp.range * i / 3.4), 6, 70, player) end
			local front, speed = 0, 95
			while front < sp.range do
				local dt = task.wait(0.05)
				front += speed * dt
				-- wind feeds fire: burning ground inside the cone runs down the street with the gale
				for _, gf in ipairs(table.clone(A.zones.groundFires)) do
					local off = v2(gf.pos - foot)
					if not gf.carried and gf.untilT > A.now() and off.Magnitude <= front + gf.radius and unit(off, dir):Dot(dir) >= half then
						gf.carried = true
						if not storm then
							storm = true
							A.comboBanner(player, "FireStorm", gf.pos, "Tengu", "Kitsunebi")
							A.fx:FireAllClients("tengu", { phase = "firestorm", id = "Tengu", pos = gf.pos, dir = dir, length = sp.range })
						end
						for i = 1, 3 do
							local p = L.groundOr(gf.pos + dir * (7.5 * i))
							if math.abs(p.Y - gf.pos.Y) < 6 then
								local z = A.addGroundFire(p, math.min(gf.radius, 5), 5, player, S.COMBOS.FireStorm.color)
								z.carried = true
							end
						end
					end
				end
				for _, x in ipairs(L.hostiles(player)) do
					local off = v2(x[3].Position - foot)
					local d = off.Magnitude
					if not hit[x[1]] and d <= front and d <= sp.range and math.abs(x[3].Position.Y - foot.Y) < 12 and (d < 5 or unit(off, dir):Dot(dir) >= half) then
						hit[x[1]] = true
						local out = unit(off, dir):Lerp(dir, 0.6).Unit
						local far = 1 - 0.35 * d / sp.range
						A.hurt(x[1], x[2], (sp.damage + (storm and S.COMBOS.FireStorm.bonus or 0)) * far, player, foot, sp.force)
						if storm then A.ignite(x[1], player, 12, 5, S.COMBOS.FireStorm.color) end
						if x[2].Health > 0 then
							A.knock(x[1], player, sp.force)
							push(x, out * (46 * far) + Vector3.new(0, 30 * far, 0))
						end
					end
				end
			end
			task.wait(math.max(0.05, gap - sp.range / speed))
		end
	end)
end

---------------------------------------------------------------------------- TSUCHIGUMO
CAST.Tsuchigumo = function(player, char, aimPos, sp)
	local _, _, ground = A.aimImpact(char, aimPos, sp.range)
	local face = unit(v2(ground - char.HumanoidRootPart.Position), char.HumanoidRootPart.CFrame.LookVector)
	local id, rise = key(player), 0.95
	local life = rise + sp.duration
	A.fx:FireAllClients("cinematic", A.fxPack(sp, { caster = player, spell = "Tsuchigumo", pos = ground, duration = 1.0 }))
	A.fx:FireAllClients("spider", A.fxPack(sp, { phase = "rise", key = id, pos = ground, dir = face, rise = rise, life = life, radius = sp.radius, caster = player }))
	A.noise(ground, S.NOISE * 1.4)
	task.spawn(function()
		task.wait(rise * 0.25)
		if not player.Parent then return end
		-- the street heaves: nobody inside keeps their feet, so the web finds them where they stood
		for _, x in ipairs(L.hostiles(player)) do
			if not isPlayer(x[1]) and A.flat(x[3].Position, ground) <= sp.radius and math.abs(x[3].Position.Y - ground.Y) < 12 then A.pin(x[1], A.now() + rise) end
		end
		task.wait(rise * 0.30)
		if not player.Parent then return end
		L.areaHit(player, ground, 7.5, sp.damage * 0.7, 0, 0.3)
		A.Kit.serverBlast(ground, 8, 200, player)
		task.wait(rise * 0.45 + 0.25)
		-- the web: the nearest ones are wrapped; anything thorns already hold is wrapped as well
		local webbed, models, held = {}, {}, false
		local endT = A.now() + sp.duration - 0.25
		local list = L.hostiles(player)
		table.sort(list, function(a, b) return A.flat(a[3].Position, ground) < A.flat(b[3].Position, ground) end)
		local room = math.floor(sp.count + 0.001)
		for _, x in ipairs(list) do
			local p = x[3].Position
			if A.flat(p, ground) <= sp.radius + 8 and math.abs(p.Y - ground.Y) < 12 then
				local inVines = false
				for _, z in ipairs(A.zones.vineZones) do if z.untilT > A.now() and A.flat(z.pos, p) <= z.radius + 1 then inVines = true end end
				if inVines or (room > 0 and A.flat(p, ground) <= sp.radius) then
					if not inVines then room -= 1 end
					if inVines and not held then held = true A.comboBanner(player, "SilkAndThorn", p, "Tsuchigumo", "Ibara") end
					if inVines then A.hurt(x[1], x[2], S.COMBOS.SilkAndThorn.bonus, player, ground, 10) end
					A.pin(x[1], endT)
					table.insert(webbed, x)
					table.insert(models, x[1])
				end
			end
		end
		if #models > 0 then A.fx:FireAllClients("spider", { phase = "web", id = "Tsuchigumo", key = id, pos = ground, models = models, untilT = endT }) end
		local side, burnt = 1, false
		while A.now() < endT - 0.35 and player.Parent do
			-- silk burns: any fire that touches the web takes every cocoon with it
			if not burnt then
				local fire = firesNear(ground, sp.radius * 0.7) ~= nil
				for _, x in ipairs(webbed) do if x[1].Parent and x[1]:GetAttribute("Burning") then fire = true end end
				if fire and #webbed > 0 then
					burnt = true
					A.comboBanner(player, "BurningWeb", ground, "Tsuchigumo", "Kitsunebi")
					A.fx:FireAllClients("spider", { phase = "burn", id = "Tsuchigumo", key = id, pos = ground, models = models })
					for _, x in ipairs(webbed) do
						if x[1].Parent and x[2].Health > 0 then
							A.hurt(x[1], x[2], S.COMBOS.BurningWeb.bonus, player, ground, 20)
							A.ignite(x[1], player, 16, 6, S.COMBOS.BurningWeb.color)
						end
					end
				end
			end
			local best, bestD
			for _, x in ipairs(webbed) do
				if x[1].Parent and x[2].Health > 0 then
					local d = A.flat(x[3].Position, ground) + (x.stabs or 0) * 30 -- everyone gets a turn
					if not bestD or d < bestD then best, bestD = x, d end
				end
			end
			if not best then
				for _, x in ipairs(L.hostiles(player)) do
					local d = A.flat(x[3].Position, ground)
					if d <= sp.radius + 2 and math.abs(x[3].Position.Y - ground.Y) < 12 and (not bestD or d < bestD) then best, bestD = x, d end
				end
			end
			if best then
				best.stabs = (best.stabs or 0) + 1
				local p = L.groundOr(best[3].Position)
				if A.flat(p, ground) > sp.radius + 6 then p = ground + unit(v2(p - ground)) * (sp.radius + 6) end
				A.fx:FireAllClients("spider", { phase = "stab", id = "Tsuchigumo", key = id, pos = p, side = side, wind = 0.26 })
				side = -side
				task.wait(0.26)
				L.areaHit(player, p, 4.6, sp.damage, 26, 0.2)
				A.Kit.serverBlast(p, 4, 90, player)
				A.noise(p, S.NOISE * 0.8)
				task.wait(0.30)
			else
				task.wait(0.25)
			end
		end
		A.fx:FireAllClients("spider", { phase = "leave", id = "Tsuchigumo", key = id, pos = ground })
		task.wait(0.3)
		if player.Parent then
			for _, x in ipairs(webbed) do -- the silk tears off with whatever was stuck to it
				if x[1].Parent and x[2].Health > 0 then A.hurt(x[1], x[2], sp.damage * 0.6, player, ground, 18) stagger(x[1], x[2]) end
			end
		end
	end)
end

---------------------------------------------------------------------------- BONSHO
CAST.Bonsho = function(player, char, aimPos, sp)
	local _, _, ground = A.aimImpact(char, aimPos, sp.range)
	local face = unit(v2(char.HumanoidRootPart.Position - ground), Vector3.zAxis)
	local id, drop, gap = key(player), 0.95, 1.05
	local tolls = math.floor(sp.tolls + 0.001)
	local damage = sp.damage
	-- rung inside your own ward, it rings like New Year's Eve
	local eve = false
	for _, w in ipairs(A.zones.wards) do if w.untilT > A.now() and w.player == player and A.flat(w.pos, ground) <= w.radius + 6 then eve = true end end
	if eve then damage, tolls = math.max(damage, 108), tolls + 2 end
	A.fx:FireAllClients("cinematic", A.fxPack(sp, { caster = player, spell = "Bonsho", pos = ground, duration = 0.85 }))
	A.fx:FireAllClients("bell", A.fxPack(sp, { phase = "drop", key = id, pos = ground, dir = face, drop = drop, life = drop + 0.7 + tolls * gap + 0.9, radius = sp.radius, caster = player }))
	A.noise(ground, S.NOISE)
	task.spawn(function()
		task.wait(drop)
		if not player.Parent then return end
		-- the strongest one near the mark ends up underneath
		local under, best
		for _, x in ipairs(L.hostiles(player)) do
			if A.flat(x[3].Position, ground) <= 8.5 and math.abs(x[3].Position.Y - ground.Y) < 10 and not isPlayer(x[1]) and not boss(x[1]) and (not best or x[2].Health > best) then under, best = x, x[2].Health end
		end
		local holdT = A.now() + 0.7 + tolls * gap + 0.3
		if under then
			local h = under[3].Position.Y - L.groundOr(under[3].Position).Y
			under[1]:PivotTo(CFrame.new(ground + Vector3.new(0, math.clamp(h, 2, 5), 0)) * under[1]:GetPivot().Rotation)
			A.pin(under[1], holdT)
			A.hurt(under[1], under[2], sp.crush * 0.35, player, ground, 10)
		end
		for _, x in ipairs(L.hostiles(player)) do
			if x ~= under and x[1] ~= (under and under[1]) then
				local off = v2(x[3].Position - ground)
				if off.Magnitude <= 9 and math.abs(x[3].Position.Y - ground.Y) < 12 then
					A.hurt(x[1], x[2], sp.damage * 1.2, player, ground, 50)
					if x[2].Health > 0 then A.knock(x[1], player, 44) push(x, unit(off) * 34 + Vector3.new(0, 20, 0)) end
				end
			end
		end
		A.Kit.serverBlast(ground, 10, 420, player)
		A.noise(ground, S.NOISE * 1.4)
		if eve then A.comboBanner(player, "NewYearsBell", ground, "Kekkai", "Bonsho") end
		task.wait(0.7)
		local thunder = false
		for i = 1, tolls do
			if not player.Parent then return end
			A.fx:FireAllClients("bell", { phase = "toll", id = "Bonsho", key = id, pos = ground, radius = sp.radius, i = i, last = i == tolls })
			A.noise(ground, S.NOISE * 1.8) -- everything hears it
			task.wait(0.16)
			if not thunder then
				if L.castWithin(player, "Inazuma", 8) then thunder = true end
				for _, cz in ipairs(A.zones.chainZones) do if cz.struck and A.flat(cz.pos, ground) <= sp.radius then thunder = true end end
				if thunder then A.comboBanner(player, "ThunderBell", ground, "Bonsho", "Inazuma") end
			end
			local seen, r, pts = {}, 5, {}
			while r < sp.radius do
				for _, x in ipairs(L.hostiles(player)) do
					local d = A.flat(x[3].Position, ground)
					if not seen[x[1]] and d <= r and math.abs(x[3].Position.Y - ground.Y) < 14 and not (under and x[1] == under[1]) then
						seen[x[1]] = true
						A.hurt(x[1], x[2], damage * (1 - 0.35 * d / sp.radius), player, ground, 22)
						stagger(x[1], x[2])
						if thunder and #pts < 4 then
							table.insert(pts, A.bodyPos(x[1]) or x[3].Position)
							A.hurt(x[1], x[2], S.COMBOS.ThunderBell.bonus, player, ground, 26)
						end
					end
				end
				r += 5
				task.wait(0.05)
			end
			if #pts > 0 then A.fx:FireAllClients("bell", { phase = "bolts", id = "Bonsho", key = id, pos = ground, points = pts }) end
			if under and under[1].Parent and under[2].Health > 0 then
				A.hurt(under[1], under[2], i == tolls and sp.crush or sp.crush * 0.35, player, ground, 14) -- it is loudest inside
			end
			task.wait(math.max(0.05, gap - 0.16 - (sp.radius - 5) / 5 * 0.05))
		end
	end)
end

---------------------------------------------------------------------------- SUZAKU
CAST.Suzaku = function(player, char, aimPos, sp)
	local root = char.HumanoidRootPart
	local _, _, ground = A.aimImpact(char, aimPos, sp.range)
	local foot = L.footOf(root)
	local dir = unit(v2(ground - foot), root.CFrame.LookVector)
	local start = L.groundOr(foot - dir * 7)
	if math.abs(start.Y - foot.Y) > 5 then start = foot end
	local back = A.flat(start, foot)
	local length = back + L.runLength(foot, dir, math.clamp(A.flat(ground, foot) + 12, 34, sp.range))
	local id, wind = key(player), 0.8
	A.fx:FireAllClients("cinematic", A.fxPack(sp, { caster = player, spell = "Suzaku", pos = foot, duration = 0.95 }))
	A.fx:FireAllClients("suzaku", A.fxPack(sp, { phase = "fly", key = id, caster = player, pos = start, dir = dir, length = length, speed = sp.speed, wind = wind }))
	A.noise(foot, S.NOISE * 1.2)
	-- its ashes mend whoever stands close when it is reborn
	for _, pl in ipairs(Players:GetPlayers()) do
		local h = pl.Character and pl.Character:FindFirstChildOfClass("Humanoid")
		local r = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
		if h and r and h.Health > 0 and pl.Character:GetAttribute("Downed") ~= true and (pl == player or (A.flat(r.Position, foot) <= 12 and pl:GetAttribute("InPvP") ~= true)) then
			h.Health = math.min(h.MaxHealth, h.Health + sp.heal)
		end
	end
	task.spawn(function()
		task.wait(wind)
		local t0, seen, lastFire, y = A.now(), {}, 0, start.Y
		while player.Parent do
			local d = (A.now() - t0) * sp.speed
			if d > length then break end
			local p = start + dir * d
			local g = A.groundAt(Vector3.new(p.X, y + 3, p.Z))
			if g and math.abs(g.Y - y) < 6 then y = g.Y end
			p = Vector3.new(p.X, y, p.Z)
			local cf = CFrame.lookAt(p, p + dir)
			for _, x in ipairs(L.hostiles(player)) do
				if not seen[x[1]] then
					local l = cf:PointToObjectSpace(x[3].Position)
					if math.abs(l.X) < sp.width / 2 + 1 and math.abs(l.Z) < 5 and l.Y > -4 and l.Y < 14 then
						seen[x[1]] = true
						A.hurt(x[1], x[2], sp.damage, player, p - dir * 4, 36)
						A.ignite(x[1], player, sp.burnDps, sp.burnTime, sp.color)
						if x[2].Health > 0 then A.knock(x[1], player, 30) end
					end
				end
			end
			if d - lastFire > 9 and d > back + 5 then
				lastFire = d
				A.addGroundFire(p, 4, 4.5, player, sp.color)
				A.fireTouch(player, "Suzaku", p, 6)
				A.Kit.serverBlast(p, 5, 80, player)
			end
			task.wait(0.05)
		end
		if not player.Parent then return end
		-- it climbs, turns over and falls on the thickest crowd round the mark
		task.wait(0.75)
		local p = L.groundOr(L.crowd(player, ground, 26, 9) or ground)
		A.fx:FireAllClients("suzaku", { phase = "dive", id = "Suzaku", key = id, pos = p, fall = 0.5, radius = sp.radius })
		task.wait(0.5)
		if not player.Parent then return end
		local r, dmg = sp.radius, sp.finish
		if L.castWithin(player, "Mizuchi", 9) then -- vermilion bird and river dragon: the wedding pair
			r, dmg = r + 6, dmg + S.COMBOS.DragonAndPhoenix.bonus
			A.comboBanner(player, "DragonAndPhoenix", p, "Suzaku", "Mizuchi")
			A.fx:FireAllClients("suzaku", { phase = "pair", id = "Suzaku", pos = p, radius = r })
		end
		for _, x in ipairs(L.hostiles(player)) do
			if A.flat(x[3].Position, p) <= r and math.abs(x[3].Position.Y - p.Y) < 14 then A.ignite(x[1], player, sp.burnDps, sp.burnTime, sp.color) end
		end
		L.areaHit(player, p, r, dmg, 56, 0.35, 44)
		A.addGroundFire(p, r * 0.55, 6, player, sp.color)
		A.fireTouch(player, "Suzaku", p, r * 0.8)
		A.Kit.serverBlast(p, r, 520, player)
		A.noise(p, S.NOISE * 1.7)
	end)
end

---------------------------------------------------------------------------- KUCHISAKE
CAST.Kuchisake = function(player, char, aimPos, sp)
	local _, _, ground = A.aimImpact(char, aimPos, sp.range)
	local id = key(player)
	local cuts, gap = math.floor(sp.cuts + 0.001), 0.66
	local moon = false
	for _, tz in ipairs(A.zones.tsukuyomiZones) do if tz.untilT > A.now() and A.flat(tz.pos, ground) <= tz.radius + 6 then moon = true end end
	if moon then cuts, gap = cuts * 2, 0.42 end
	local thousand = L.castWithin(player, "Yaiba", 7)
	A.fx:FireAllClients("cinematic", A.fxPack(sp, { caster = player, spell = "Kuchisake", pos = ground, duration = 0.95 }))
	A.fx:FireAllClients("kuchi", A.fxPack(sp, { phase = "open", key = id, pos = ground, radius = sp.radius, life = 0.7 + cuts * gap + 0.6, caster = player }))
	A.noise(ground, S.NOISE * 0.8)
	task.spawn(function()
		task.wait(0.7)
		if moon then A.comboBanner(player, "RedMoon", ground, "Kuchisake", "Tsukuyomi") end
		if thousand then A.comboBanner(player, "ThousandCuts", ground, "Kuchisake", "Yaiba") end
		local seen, last = {}, ground
		for i = 1, cuts do
			if not player.Parent then return end
			local best, score
			for _, x in ipairs(L.hostiles(player)) do
				local p = x[3].Position
				if A.flat(p, ground) <= sp.radius and math.abs(p.Y - ground.Y) < 16 then
					local s = x[2].Health - (seen[x[1]] or 0) * 400 -- the strongest first, then on to the next
					if not score or s > score then best, score = x, s end
				end
			end
			if not best and i > 1 then break end
			local wind = math.min(0.36, gap * 0.6)
			if best then
				local e, h, r = best[1], best[2], best[3]
				seen[e] = (seen[e] or 0) + 1
				last = r.Position
				if not isPlayer(e) then A.pin(e, A.now() + wind + 0.15) end
				A.fx:FireAllClients("kuchi", { phase = "cut", id = "Kuchisake", key = id, model = e, pos = last, wind = wind, i = i, caster = player })
				task.wait(wind)
				if e.Parent and h.Health > 0 then
					last = r.Position
					local frail = not boss(e) and not isPlayer(e) and (h.Health - sp.damage) / h.MaxHealth < 0.25
					A.hurt(e, h, frail and h.Health + sp.damage or sp.damage, player, last - r.CFrame.LookVector * 3, 34)
					if frail then A.fx:FireAllClients("kuchi", { phase = "split", id = "Kuchisake", key = id, pos = last }) end
				end
				if thousand then
					L.areaHit(player, last, 8, S.COMBOS.ThousandCuts.bonus, 18, 0.2)
					A.fx:FireAllClients("kuchi", { phase = "thousand", id = "Kuchisake", key = id, pos = last })
				end
				-- those who saw it cannot move
				for _, x in ipairs(L.hostiles(player)) do
					if x[1] ~= e and not isPlayer(x[1]) and A.flat(x[3].Position, last) <= 11 then A.pin(x[1], A.now() + 0.55) end
				end
				A.noise(last, S.NOISE * 0.6)
			else
				A.fx:FireAllClients("kuchi", { phase = "cut", id = "Kuchisake", key = id, pos = ground + Vector3.new(0, 3, 0), wind = wind, i = i, caster = player })
				task.wait(wind)
			end
			task.wait(math.max(0.05, gap - wind))
		end
		A.fx:FireAllClients("kuchi", { phase = "close", id = "Kuchisake", key = id, pos = last })
	end)
end

function Y.attach(api, lib)
	A, S, L = api, api.S, lib
	for id, f in pairs(CAST) do api.SPELL[id] = f end
end

return Y
