-- SpellYokaiFx (ModuleScript, HorrorGame.Modules, client): looks, sound and street damage of the five spells of
-- Dec 22 2026 (Tengu, Tsuchigumo, Bonsho, Suzaku, Kuchisake). Server half: ServerScriptService.SpellYokai.
-- SpellClient calls attach(api, SpellUnknownFx.lib); the handlers land in its FX table (tengu, spider, bell, suzaku, kuchi).
-- Models: HorrorGame.SpellAssets.SK_* (Blender, Tools\ward_kit\spell_yokai.py): each piece sits in its own joint space.
-- No Neon and no glowing models: light comes from fire particles and lightning only.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")

local F = {}
local X, K, SND, sound, shake
local act, take, puff, with, rocks, near, reach, nseq, outCubic, inCubic, outBack, unit, v2, BOX
local rad, sin, cos, clamp = math.rad, math.sin, math.cos, math.clamp
local V3, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles

local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
local function sayAt(id, pos, vol, pitch, dur, opts)
	opts = opts or {}
	opts.maxDur = dur
	return sound(id, pos, vol, pitch, opts.parent, opts)
end
-- the way a flying or standing piece faces: up = its +Y, front = its -Z
local function frame(pos, y, z) -- z: where +Z should point
	y = unit(y, Vector3.yAxis)
	local x = unit(y:Cross(z), Vector3.xAxis)
	return CFrame.fromMatrix(pos, x, y, x:Cross(y))
end

---------------------------------------------------------------------------- TENGU (WOOD)
local TE = {}
local WIND = rgb(214, 220, 206)
local function gale(foot, dir, range, angle, power)
	-- streaks of air, dust, leaves and torn grit racing down the street
	local h = K.holder(CFrame.lookAt(foot + V3(0, 3, 0) + dir * 3, foot + V3(0, 3, 0) + dir * 9), V3(8, 5, 1))
	local spread = Vector2.new(6, angle * 0.42)
	local life = range / 105
	local streak = K.sparks(h, WIND, with({ EmissionDirection = Enum.NormalId.Front, SpreadAngle = spread, Speed = NumberRange.new(92, 118), Lifetime = NumberRange.new(life * 0.8, life), Drag = 0, Acceleration = Vector3.zero,
		LightEmission = 0.12, LightInfluence = 0.8, Brightness = 1, Squash = NumberSequence.new(2.1), Size = nseq({ 0, 0.5 }, { 0.2, 1.5 }, { 1, 0.7 }), Transparency = nseq({ 0, 1 }, { 0.12, 0.45 }, { 0.7, 0.7 }, { 1, 1 }), Color = ColorSequence.new(WIND) }))
	streak:Emit(math.floor(90 * power))
	local dust = K.smoke(h, rgb(150, 142, 126), 7, 0, with({ EmissionDirection = Enum.NormalId.Front, SpreadAngle = spread, Speed = NumberRange.new(62, 96), Lifetime = NumberRange.new(0.5, 0.95), Drag = 1.2, Transparency = nseq({ 0, 1 }, { 0.15, 0.5 }, { 1, 1 }) }))
	dust:Emit(math.floor(34 * power))
	local lv = K.leaves(h, nil, with({ EmissionDirection = Enum.NormalId.Front, SpreadAngle = Vector2.new(14, angle * 0.42), Speed = NumberRange.new(44, 92), Drag = 1.4, Lifetime = NumberRange.new(1, 2.2), Size = NumberSequence.new(0.5) }))
	lv:Emit(math.floor(46 * power))
	local gr = K.debris(h, rgb(96, 90, 82), with({ EmissionDirection = Enum.NormalId.Front, SpreadAngle = Vector2.new(12, angle * 0.4), Speed = NumberRange.new(40, 84), Acceleration = V3(0, -26, 0) }))
	gr:Emit(math.floor(30 * power))
	Debris:AddItem(h, 3)
	local right = dir:Cross(Vector3.yAxis)
	task.spawn(function()
		for i = 1, 6 do
			local d = range * i / 6.4
			local side = right * (d * math.tan(rad(angle / 2)) * (math.random() * 1.5 - 0.75))
			local p = foot + dir * d + side
			K.mark("slash", p, 2.6 + math.random() * 2.2, { life = 20, yaw = math.random() * 6 })
			puff(p + V3(0, 0.6, 0), K.debris, 5, 3, rgb(110, 102, 92), with({ Speed = NumberRange.new(8, 20) }))
			K.lights(p, 16, 0.8, "flicker")
			task.wait(d / 105 / i)
		end
	end)
end
function TE.fan(d)
	local root = d.caster and d.caster.Character and d.caster.Character:FindFirstChild("HumanoidRootPart")
	local rig = take("SK_Tengu")
	if not rig then return end
	local foot, dir = d.pos, d.dir
	local right = dir:Cross(Vector3.yAxis)
	local n, gap, wind = d.sweeps or 2, d.gap or 0.72, d.wind or 0.5
	local life = wind + n * gap + 0.45
	local t, done = 0, 0
	rig:fade(1)
	K.shockwave(foot, rgb(164, 176, 140), 9, 0.5)
	sayAt(SND.ghostSting, foot + V3(0, 7, 0), 0.7, 0.72, 2.2, { reverb = true })
	sayAt(SND.wings, foot, 0.7, 0.8, 1.4)
	act(function(dt)
		t += dt
		local inn, out = clamp(t / 0.25, 0, 1), clamp((t - (life - 0.35)) / 0.35, 0, 1)
		if out >= 1 then rig:destroy() return false end
		rig:fade(math.max(1 - inn, out))
		local base = root and root.Parent and (root.Position - V3(0, 2.8, 0)) or foot
		-- the goblin's face hangs in the air over the caster and turns with the swing
		local e = t - wind + 0.24
		local k = math.max(0, math.floor(e / gap))
		local u = clamp((e - k * gap) / 0.34, 0, 1)
		if e < 0 then u = 0 end
		if k >= n then k, u = n - 1, 1 end
		local s = k % 2 == 0 and 1 or -1
		local sw = (u * u * (3 - 2 * u)) * 2 - 1       -- -1 .. 1 across the street
		local a = s * sw * rad(74)
		local face = base + V3(0, 10.4 + sin(t * 3) * 0.25, 0) - dir * 1.2
		rig:set("Mask", CFrame.lookAt(face, face + dir) * ANG(0, a * 1.25, 0) * ANG(rad(-6), 0, a * 0.1), 1.15 * (0.4 + 0.6 * outBack(inn)))
		-- the fan sweeps flat across the street in front of it
		local blade = (dir * cos(a) - right * sin(a)).Unit
		local tang = (dir * sin(a) + right * cos(a)).Unit * -s
		local hand = base + V3(0, 7.2, 0) + dir * 1.4 - right * s * 0.6
		rig:set("Fan", frame(hand, blade + V3(0, 0.10 - 0.22 * u, 0), tang + V3(0, 0.35, 0)) * CF(0, 1.2, 0), 1.28 * (0.3 + 0.7 * outBack(inn)))
		rig:flush()
		if done < n and t >= wind + done * gap then
			done += 1
			gale(base, dir, d.range or 46, d.angle or 70, done == 1 and 1 or 0.85)
			shake(base, 1.0, 0.35)
			sayAt(SND.wind, base + dir * 6, 1.2, 0.62, 1.8, { bass = true, maxDist = 400 })
			sayAt(SND.whooshFast, base + dir * 10, 1, 0.55, 1.3, { maxDist = 400 })
			sayAt(SND.woodSplinter, base + dir * 24, 0.5, 1.2, 1.6)
		end
		return true
	end)
end
function TE.firestorm(d)
	local col = X.S.COMBOS.FireStorm.color
	for i = 0, 4 do
		task.delay(i * 0.07, function()
			local p = d.pos + d.dir * (i * 8)
			puff(p + V3(0, 1.5, 0), K.fire, 16, 5, col, 4.4, 0, with({ Speed = NumberRange.new(18, 34), EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(60, 60) }))
			puff(p + V3(0, 1, 0), K.embers, 26, 5, col, 0, with({ Speed = NumberRange.new(14, 34) }))
			K.mark("scorch", p, 5)
			K.mark("embers", p, 4)
		end)
	end
	sayAt(SND.firePass, d.pos, 1.2, 0.8, 3, { bass = true, maxDist = 400 })
	sayAt(SND.fireBlast, d.pos + d.dir * 16, 1, 0.9, 2.6, { bass = true })
end

---------------------------------------------------------------------------- TSUCHIGUMO (EARTH)
local SP = {}
local spiders = {}
local SZ = 1.55 -- studs per sculpt unit
local SILK = rgb(206, 202, 190)
local LEG = {} -- [i] = { side, angle from the front, reach }
for _, q in ipairs({ { 26, 7.6 }, { 58, 7.4 }, { 104, 7.2 }, { 146, 7.9 } }) do
	table.insert(LEG, { 1, rad(q[1]), q[2] })
	table.insert(LEG, { -1, rad(q[1]), q[2] })
end
local function strand(a, b, w, life)
	local h = K.holder(CF(a))
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Parent, a1.Parent = h, h
	a0.WorldPosition, a1.WorldPosition = a, b
	local bm = Instance.new("Beam")
	bm.Attachment0, bm.Attachment1 = a0, a1
	bm.Texture, bm.TextureMode, bm.TextureLength = K.TEX.stream, Enum.TextureMode.Wrap, 6
	bm.FaceCamera, bm.LightEmission, bm.LightInfluence, bm.Brightness = true, 0, 1, 1
	bm.Width0, bm.Width1 = w, w * 0.5
	bm.CurveSize0, bm.CurveSize1 = 1.5, -1.2
	bm.Color = ColorSequence.new(SILK)
	bm.Transparency = NumberSequence.new(0.15)
	bm.Parent = h
	task.delay(life * 0.6, function()
		for i = 1, 6 do bm.Transparency = NumberSequence.new(0.15 + i / 6 * 0.85) task.wait(life * 0.06) end
		h:Destroy()
	end)
end
local function fluff(pos, n, size)
	puff(pos, K.smoke, n, 2.4, SILK, size or 1.6, 0, with({ Speed = NumberRange.new(4, 12), SpreadAngle = Vector2.new(180, 180), Lifetime = NumberRange.new(0.6, 1.3) }))
	puff(pos, K.petals, n, 2, SILK, with({ Size = NumberSequence.new(0.45), Speed = NumberRange.new(5, 14) }))
end
function SP.rise(d)
	local rig = take("SK_Tsuchigumo")
	if not rig then return end
	for i = 1, 8 do rig:copy("LegUpper", "U" .. i) rig:copy("LegLower", "L" .. i) end
	rig:drop("LegUpper") rig:drop("LegLower")
	local pos, rise, life = d.pos, d.rise or 0.95, d.life or 7.4
	local g = { rig = rig, pos = pos, look = d.dir or Vector3.zAxis, stab = {}, foot = {} }
	if d.key then spiders[d.key] = g end
	local t, nextDust, open = 0, 0, false
	local face = CFrame.lookAt(pos, pos + g.look)
	K.lights(pos, 70, 1.6, "flicker")
	sayAt(SND.rocksMove, pos, 1.1, 0.8, 2.6, { bass = true })
	sayAt(SND.birdCry, pos, 0.8, 0.42, 3, { bass = true, maxDist = 400 })
	act(function(dt)
		t += dt
		if g.leaving then g.leaving += dt end
		local gone = g.leaving and clamp(g.leaving / 0.85, 0, 1) or 0
		if t > life + 3 or gone >= 1 then
			rig:destroy()
			if d.key then spiders[d.key] = nil end
			return false
		end
		if t < rise and t >= nextDust then
			nextDust = t + 0.17
			local a = math.random() * 6.28
			rocks(pos + V3(cos(a) * 4, 0, sin(a) * 4), 4.5, 0.85)
			shake(pos, 0.7, 0.2)
		end
		if not open and t > rise * 0.5 then
			open = true
			rocks(pos, 11, 1.2)
			K.mark("crater", pos, 11, { life = 34 })
			K.shockwave(pos, rgb(176, 156, 126), 17, 0.6)
			shake(pos, 1.5, 0.45)
			sayAt(SND.rockImpact, pos, 1.1, 0.78, 3.2, { bass = true })
			sayAt(SND.woodCracks, pos + V3(0, 4, 0), 0.8, 0.6, 1.8)
		end
		local up = t < rise and -11 * (1 - outBack((t - rise * 0.35) / (rise * 0.65))) or 0
		up -= 12 * inCubic(gone)
		-- it turns to whatever it stabs
		local want = g.look
		local cur = face.LookVector
		face = CFrame.lookAt(pos, pos + unit(v2(cur:Lerp(want, 1 - math.exp(-6 * dt))), cur))
		local breathe = sin(t * 3.1)
		local lean = 0
		for _, s in pairs(g.stab) do local e = t - s.t0 if e < s.wind then lean = -7 * (e / s.wind) elseif e < s.wind + 0.2 then lean = 9 end end
		local body = face * CF(0, 1.9 * SZ + up + breathe * 0.12, 0.4) * ANG(rad(lean + breathe * 0.8), 0, rad(sin(t * 1.7) * 1.5))
		rig:set("Body", body * CF(0, -0.55 * SZ, 0), SZ)
		local neck = body * CF(0, 1.45 * SZ, -2.35 * SZ)
		local skull = neck * ANG(rad(8 + sin(t * 2.3) * 4), rad(sin(t * 1.3) * 9), rad(sin(t * 1.9) * 4))
		rig:set("Skull", skull, SZ)
		local bite = g.webT and t - g.webT < 0.9 and 34 or 9 + 7 * sin(t * 9)
		rig:set("Jaw", skull * ANG(rad(-bite), 0, 0), SZ)
		for i, q in ipairs(LEG) do
			local side, a, r = q[1], q[2], q[3] * SZ
			local joint = (body * CF(side * 1.02 * SZ, 1.05 * SZ, (-1.25 + (math.ceil(i / 2) - 1) * 0.55) * SZ)).Position
			local rest = (face * CF(side * sin(a) * r, 0, -cos(a) * r)).Position
			local foot = g.foot[i] or rest
			local lift = 0
			if (v2(foot - rest)).Magnitude > 2.4 or t < rise then -- step
				foot = foot:Lerp(rest, 1 - math.exp(-14 * dt))
				lift = 1.1
			end
			foot = V3(foot.X, pos.Y, foot.Z)
			g.foot[i] = foot
			local tip = foot + V3(0, lift + up * 0.55 + 0.1, 0)
			local s = g.stab[i]
			if s then
				local e = t - s.t0
				local high = joint + V3(0, 7.5, 0) + unit(v2(s.pos - pos)) * 4.5
				if e < s.wind * 0.62 then tip = tip:Lerp(high, outCubic(e / (s.wind * 0.62)))
				elseif e < s.wind then tip = high:Lerp(s.pos, inCubic((e - s.wind * 0.62) / (s.wind * 0.38)))
				elseif e < s.wind + 0.16 then
					tip = s.pos
					if not s.hit then s.hit = true s.boom() end
				else
					local b = outCubic((e - s.wind - 0.16) / 0.28)
					tip = s.pos:Lerp(tip, b)
					if b >= 1 then g.stab[i] = nil end
				end
			end
			local pole = V3(0, 1, 0) * 1.25 + unit(v2(tip - joint), face.LookVector) * 0.35
			local knee, ankle = reach(joint, tip, 4.6 * SZ, 6.45 * SZ, pole)
			rig:set("U" .. i, CFrame.lookAt(joint, knee, V3(0, 1, 0)), SZ)
			rig:set("L" .. i, CFrame.lookAt(knee, ankle, unit(v2(knee - pos), V3(0, 0, 1))), SZ)
		end
		if gone > 0 then rig:fade(clamp((gone - 0.6) / 0.4, 0, 1)) end
		rig:flush()
		g.t, g.mouth = t, (skull * CF(0, -0.9 * SZ, -1.3 * SZ)).Position
		return true
	end)
end
local function wrap(model, untilT, pos)
	local hrp = model:FindFirstChild("HumanoidRootPart")
	local rig = hrp and take("SK_Cocoon")
	if not rig then return end
	local yaw = math.random() * 6.28
	local t, cook = 0, nil
	local last = hrp.Position
	sayAt(SND.whooshFast, last, 0.5, 1.4, 0.7)
	act(function(dt)
		t += dt
		local ok = hrp.Parent and model.Parent
		if ok then last = hrp.Position end
		local hum = ok and model:FindFirstChildOfClass("Humanoid")
		local burn = rig.model:GetAttribute("Burn")
		if burn then cook = (cook or 0) + dt end
		local over = not ok or not hum or hum.Health <= 0 or workspace:GetServerTimeNow() > untilT or (cook and cook > 1.1)
		if over then
			fluff(last, 12, 2)
			sayAt(SND.woodSplinter, last, 0.45, 1.6, 0.9)
			rig:destroy()
			return false
		end
		local s = 0.12 + 0.88 * outBack(t / 0.42)
		local jerk = math.max(0, sin(t * 5 + yaw)) ^ 6
		rig:set("Cocoon", CF(last - V3(0, 2.95, 0)) * ANG(rad(jerk * 5), yaw + (1 - clamp(t / 0.42, 0, 1)) * 9, rad(sin(t * 7) * 3 * jerk)), s)
		if cook then for _, p in ipairs(rig.model:GetChildren()) do local sa = p:FindFirstChildOfClass("SurfaceAppearance") if sa then sa.Color = Color3.new(1, 1, 1):Lerp(rgb(40, 30, 26), clamp(cook, 0, 1)) end end end
		rig:flush()
		return true
	end)
	return rig
end
function SP.web(d)
	local g = d.key and spiders[d.key]
	if g then g.webT, g.wraps = g.t or 0, {} end
	local from = g and g.mouth or d.pos + V3(0, 6, 0)
	sayAt(SND.birdCry, from, 0.9, 0.5, 2.2, { bass = true, maxDist = 400 })
	sayAt(SND.steam, from, 0.7, 0.8, 1.6)
	for i = 1, 9 do -- the sheet of web round the hole
		local a = i / 9 * 6.28 + math.random() * 0.4
		strand(from, d.pos + V3(cos(a), 0, sin(a)) * (9 + math.random() * 6), 0.5, 1.3)
	end
	for i, m in ipairs(d.models or {}) do
		local h = m:FindFirstChild("HumanoidRootPart")
		if h then
			task.delay(0.05 * i, function()
				strand(from, h.Position, 0.8, 0.8)
				local r = wrap(m, d.untilT or workspace:GetServerTimeNow() + 5, d.pos)
				if g and r then table.insert(g.wraps, r) end
			end)
		end
	end
end
function SP.burn(d)
	local g = d.key and spiders[d.key]
	local col = X.S.COMBOS.BurningWeb.color
	for _, r in ipairs(g and g.wraps or {}) do
		if r.model.Parent then
			r.model:SetAttribute("Burn", true)
			local p = r.model:FindFirstChildWhichIsA("BasePart")
			if p then K.fire(p, col, 2.4, 40, BOX) K.embers(p, col, 24, BOX) end
		end
	end
	puff(d.pos + V3(0, 1, 0), K.fire, 34, 13, col, 4, 0, with({ Speed = NumberRange.new(5, 14) }))
	K.mark("embers", d.pos, 11)
	K.groundFire(d.pos, 5, 4, col)
	sayAt(SND.fireBlast, d.pos, 1.1, 0.9, 3, { bass = true })
	sayAt(SND.birdCry, d.pos, 0.9, 0.62, 2.4, { bass = true })
end
function SP.stab(d)
	local g = d.key and spiders[d.key]
	local function boom()
		rocks(d.pos, 4.4, 0.8)
		K.mark("crater", d.pos, 3.2)
		K.mark("slash", d.pos, 3.6)
		puff(d.pos + V3(0, 1.5, 0), K.sparks, 10, 1, rgb(224, 206, 176), { LightEmission = 0.4, Brightness = 1 })
		shake(d.pos, 0.7, 0.2)
		sayAt(SND.rockImpact, d.pos, 0.85, 1.25, 1.6, { bass = true })
		sayAt(SND.blade, d.pos, 0.7, 0.7, 0.7)
		sayAt(SND.crack, d.pos, 0.6, 0.8, 0.6)
	end
	if not g or not g.t then task.delay(d.wind or 0.26, boom) return end
	g.look = unit(v2(d.pos - g.pos), g.look)
	g.stab[d.side == -1 and 2 or 1] = { t0 = g.t, wind = d.wind or 0.26, pos = d.pos, boom = boom }
	sayAt(SND.woodCracks, g.pos + V3(0, 5, 0), 0.45, 1.3, 0.6)
end
function SP.leave(d)
	local g = d.key and spiders[d.key]
	if g then g.leaving = 0 end
	rocks(d.pos, 9, 0.8)
	sayAt(SND.rocksMove, d.pos, 1, 0.95, 2.2, { bass = true })
	sayAt(SND.birdCry, d.pos, 0.6, 0.38, 1.6, { bass = true })
end

---------------------------------------------------------------------------- BONSHO (METAL)
local BE = {}
local bells = {}
local BRONZE = rgb(196, 168, 118)
local BZ = 1.18
function BE.drop(d)
	local rig = take("SK_Bonsho")
	if not rig then return end
	local pos, drop, life = d.pos, d.drop or 0.95, d.life or 6
	local face = CFrame.lookAt(pos, pos + (d.dir or Vector3.zAxis))
	local g = { rig = rig, pos = pos, face = face, swing = 0, swingV = 0, hitT = -9 }
	if d.key then bells[d.key] = g end
	local t, landed = 0, false
	rig:fade(1, "Striker")
	-- a shadow grows on the street before it lands
	K.seal(pos, rgb(70, 58, 40), 7, drop + 0.2, "onmyo", 0.3)
	sayAt(SND.wind, pos + V3(0, 14, 0), 1, 0.5, drop + 0.2, { bass = true })
	act(function(dt)
		t += dt
		g.t = t
		local out = clamp((t - (life - 0.7)) / 0.7, 0, 1)
		if out >= 1 then rig:destroy() if d.key then bells[d.key] = nil end return false end
		local y = t < drop and 62 * (1 - inCubic(clamp(t / drop, 0, 1)) ^ 0.8) or 0
		if t >= drop and not landed then
			landed = true
			g.swingV = 1.4
			rocks(pos, 12, 1.2)
			K.mark("crater", pos, 8.5, { life = 36 })
			K.mark("slash", pos, 9)
			K.shockwave(pos, BRONZE, 18, 0.6)
			K.lights(pos, 80, 1.2, "flicker")
			shake(pos, 1.9, 0.5)
			sayAt(SND.rockImpact, pos, 1.2, 0.75, 3.4, { bass = true, maxDist = 500 })
			sayAt(SND.gong, pos, 0.9, 0.5, 4, { bass = true, maxDist = 600 })
			sayAt(SND.metalWarp, pos, 0.7, 0.7, 2.2)
		end
		-- the bell rocks on its rim after every stroke
		g.swingV += (-g.swing * 95 - g.swingV * 2.6) * dt
		g.swing += g.swingV * dt
		local tilt = clamp(g.swing, -0.2, 0.2)
		local base = face * CF(0, y, 0) * ANG(tilt, 0, 0) * ANG(0, rad(180), 0)
		rig:set("Bell", base, BZ)
		-- the log hangs behind it and comes in on the toll
		local e = t - g.hitT
		local pull = 1.6 + 0.35 * sin(t * 1.4)
		if e < 0.16 then pull = 1.6 + 2.6 * outCubic(e / 0.09) * (e < 0.09 and 1 or 0) + (e >= 0.09 and 4.2 * (1 - inCubic((e - 0.09) / 0.07)) - 1.6 or 0)
		elseif e < 0.9 then pull = 2.9 * outCubic((e - 0.16) / 0.5) * (1 - 0.45 * clamp((e - 0.5) / 0.4, 0, 1)) end
		local show = clamp((t - drop - 0.05) / 0.35, 0, 1)
		rig:fade(math.max(1 - show, out), "Striker")
		rig:set("Striker", face * CF(0, 1.82 * BZ + pull * pull * 0.03, (3.55 + 4.2) * BZ + math.max(pull, 0)) * ANG(rad(-pull * 1.2), 0, 0), BZ)
		if out > 0 then rig:fade(out, "Bell") end
		rig:flush()
		return true
	end)
	task.delay(life - 0.7, function()
		puff(pos + V3(0, 6, 0), K.smoke, 26, 8, rgb(110, 122, 104), 5, 0, with({ Speed = NumberRange.new(2, 6) }))
		puff(pos + V3(0, 5, 0), K.debris, 20, 7, rgb(96, 104, 82), with({ Speed = NumberRange.new(4, 10) }))
	end)
end
function BE.toll(d)
	local g = d.key and bells[d.key]
	if g then g.hitT = g.t or 0 end
	local pos, r = d.pos, d.radius or 20
	task.delay(0.16, function()
		if g then g.swingV += 2.1 end
		local p = d.last and 0.46 or 0.52
		sayAt(SND.gong, pos + V3(0, 6, 0), 1.35, p, 7, { bass = true, reverb = true, maxDist = 700, minDist = 24, noJitter = true })
		sayAt(SND.ward, pos + V3(0, 6, 0), 0.7, 0.42, 1.2, { reverb = true, maxDist = 500 })
		sayAt(SND.woodSnap, pos, 0.5, 0.7, 0.6)
		-- the sound itself: rings of dust running out along the street
		K.shockwave(pos, BRONZE, r, 0.55)
		task.delay(0.14, function() K.shockwave(pos, BRONZE:Lerp(Color3.new(), 0.35), r * 0.9, 0.6) end)
		for i = 1, 3 do
			task.delay(0.09 * i, function()
				local rr = r * i / 3.2
				local n = 6 + i * 3
				for k = 1, n do
					local a = k / n * 6.28 + i
					local q = pos + V3(cos(a) * rr, 0.4, sin(a) * rr)
					if near(q, 160) then puff(q, K.smoke, 2, 2, rgb(132, 122, 106), 2.6, 0, with({ Speed = NumberRange.new(3, 8) })) end
				end
			end)
		end
		puff(pos + V3(0, 3, 0), K.sparks, 16, 5, rgb(214, 190, 140), with({ LightEmission = 0.5, Brightness = 1 }))
		K.lights(pos, r * 2.6, 0.7, "flicker")
		shake(pos, d.last and 1.5 or 1.05, 0.4)
	end)
end
function BE.bolts(d)
	for _, p in ipairs(d.points or {}) do
		K.lightning(d.pos + V3(0, 13, 0), p, rgb(176, 214, 240), 0.9, 0.34)
		K.mark("scorch", p, 2.2)
		puff(p, K.sparks, 14, 1, rgb(200, 226, 244))
	end
	sayAt(SND.thunder, d.pos, 1, 1, 1.4, { bass = true, maxDist = 500 })
	sayAt(SND.electricBurst, d.pos, 0.6, 1.1, 1.2)
end

---------------------------------------------------------------------------- SUZAKU (FIRE)
local SU = {}
local birds = {}
local FZ = 1.12
local FLAME = rgb(255, 112, 40)
local function plumes(pos, n, speed)
	puff(pos, K.feathers, n, 3, rgb(226, 72, 30), with({ Speed = NumberRange.new(speed * 0.4, speed), Size = NumberSequence.new(0.85) }))
end
function SU.fly(d)
	local rig = take("SK_Suzaku")
	if not rig then return end
	local start, dir, length, speed, wind = d.pos, d.dir, d.length or 60, d.speed or 58, d.wind or 0.8
	local col = d.color or FLAME
	-- (Dec 23 2026) it rises in front of the caster, not through the camera; the lead melts away along the run
	local LEAD = 11
	local caster0 = start
	start += dir * LEAD
	local g = { pos = start + V3(0, 3, 0), look = dir }
	if d.key then birds[d.key] = g end
	local h = K.holder(CF(start), V3(4, 1.4, 6))
	local fire = K.fire(h, col, 3, 46, with({ LightEmission = 0.65, Brightness = 1.15, Speed = NumberRange.new(0.5, 2) }))
	local emb = K.embers(h, col, 46, BOX)
	local smo = K.smoke(h, rgb(52, 44, 42), 3.4, 12, BOX)
	local pl = Instance.new("PointLight")
	pl.Color, pl.Range, pl.Brightness, pl.Shadows = col, 22, 1.1, false
	pl.Parent = h
	-- it stands up out of its own ashes
	K.mark("scorch", start, 6)
	K.groundFire(start, 4, wind + 1.6, col)
	puff(start + V3(0, 0.6, 0), K.smoke, 16, 5, rgb(120, 112, 106), 4, 0, with({ Speed = NumberRange.new(4, 10) }))
	puff(start + V3(0, 1, 0), K.fire, 26, 5, col, 4, 0, with({ Speed = NumberRange.new(6, 16) }))
	sayAt(SND.fireBlast, start, 0.9, 1.05, 2.4, { bass = true })
	sayAt(SND.birdCry, start + V3(0, 5, 0), 1, 1.32, 2.8, { reverb = true, maxDist = 500 })
	local y = (K.ground(start, 6, 20) or start).Y
	local t, lastMark, lastFlap, passed = 0, 0, 0, false
	act(function(dt)
		t += dt
		local pos, look, flap, fold, bank = g.pos, g.look, 0, 0, 0
		local s = FZ
		if g.dive then
			local q = g.dive
			local u = clamp((t - q.t0) / q.fall, 0, 1)
			local e = u * u
			pos = q.from:Lerp(q.to + V3(0, 1.5, 0), e)
			look = unit(q.to - q.from)
			fold = outCubic(u * 2)
			if u >= 1 then
				q.boom()
				rig:destroy()
				for _, pe in ipairs({ fire, emb, smo }) do pe.Enabled = false end
				pl:Destroy()
				Debris:AddItem(h, 2.4)
				if d.key then birds[d.key] = nil end
				return false
			end
		elseif t < wind then
			local u = t / wind
			s = FZ * math.max(0.05, outBack(clamp(u * 1.25, 0, 1)))
			pos = start + V3(0, -1 + 6.5 * outCubic(u), 0)
			flap = 38 * sin(t * 8)
			look = unit(dir + V3(0, 0.35 * (1 - u), 0))
		else
			local run = t - wind
			local dist = speed * run
			if dist < length then
				local p = caster0 + dir * (dist + LEAD * (1 - dist / length))
				local gp = K.ground(V3(p.X, y + 2, p.Z), 7, 16)
				if gp and math.abs(gp.Y - y) < 7 then y += (gp.Y - y) * clamp(dt * 10, 0, 1) end
				pos = V3(p.X, y + 5.4 + sin(run * 5) * 0.5, p.Z)
				look = dir
				flap = 26 * sin(run * 13)
				bank = sin(run * 4) * 6
				if dist - lastMark > 6.5 and dist > 10 then
					lastMark = dist
					K.mark("scorch", V3(p.X, y, p.Z), 4.6, { life = 26 })
					K.mark("embers", V3(p.X, y, p.Z), 3.8)
					puff(V3(p.X, y + 1, p.Z), K.fire, 9, 6, col, 3.2, 0, with({ Speed = NumberRange.new(6, 14) }))
					K.lights(V3(p.X, y, p.Z), 26, 0.6, "surge")
					shake(pos, 0.45, 0.15)
				end
				if not passed then passed = true sayAt(SND.firePass, pos, 1.2, 1, 3.4, { parent = h, bass = true, maxDist = 400 }) end
			else -- up and over
				local u = clamp((run - length / speed) / 0.9, 0, 1.6)
				local e = V3(caster0.X, 0, caster0.Z) + V3(dir.X, 0, dir.Z) * length
				local a = u * 1.9
				pos = V3(e.X, y + 5.4, e.Z) + dir * (9 * sin(a)) + V3(0, 27 * (1 - cos(math.min(a, 2.6))) * 0.62, 0)
				look = unit(dir * cos(a) + V3(0, sin(a), 0) + dir * 0.05)
				flap = 34 * sin(run * 10)
			end
		end
		g.pos, g.look = pos, look
		if t - lastFlap > 0.42 and not g.dive then lastFlap = t sayAt(SND.wings, pos, 0.5, 0.75, 0.6) end
		local up = math.abs(look.Y) > 0.96 and -dir or V3(0, 1, 0)
		local body = CFrame.lookAt(pos, pos + look, up) * ANG(rad(-4), 0, rad(bank))
		local beat = flap * (1 - fold) - 62 * fold * 0.35
		rig:set("Body", body, s)
		rig:set("WingR", body * CF(0.75 * s, 0.42 * s, -0.65 * s) * ANG(0, rad(-58 * fold), rad(12 + beat)), s)
		rig:set("WingL", body * CF(-0.75 * s, 0.42 * s, -0.65 * s) * ANG(0, rad(58 * fold), rad(-12 - beat)), s)
		rig:set("Tail", body * CF(0, 0.05 * s, 1.55 * s) * ANG(rad(6 - flap * 0.16), rad(sin(t * 3.4) * 7), 0), s)
		rig:flush()
		h.CFrame = body * CF(0, 0.2, 2.2)
		if t > wind + length / speed + 6 then rig:destroy() h:Destroy() return false end
		return true
	end)
	g.time = function() return t end
	g.col = col
end
function SU.dive(d)
	local g = d.key and birds[d.key]
	local col, r = g and g.col or FLAME, d.radius or 13
	local function boom()
		local p = d.pos
		puff(p + V3(0, 1.5, 0), K.fire, 60, r * 0.8, col, 6, 0, with({ Speed = NumberRange.new(10, 28), SpreadAngle = Vector2.new(80, 80) }))
		puff(p + V3(0, 3, 0), K.fire, 26, r * 0.4, rgb(255, 186, 92), 7, 0, with({ Speed = NumberRange.new(14, 30), SpreadAngle = Vector2.new(24, 24) }))
		puff(p + V3(0, 2, 0), K.smoke, 30, r * 0.9, rgb(48, 42, 40), 8, 0, with({ Speed = NumberRange.new(4, 12) }))
		puff(p + V3(0, 2, 0), K.embers, 110, r * 0.7, col, 0, with({ Speed = NumberRange.new(12, 34) }))
		plumes(p + V3(0, 3, 0), 46, 26)
		rocks(p, r * 0.8, 1.1)
		K.mark("crater", p, r * 0.6)
		K.mark("scorch", p, r * 1.05, { life = 36 })
		K.mark("embers", p, r * 0.95)
		for i = 1, 6 do -- two burning wings printed on the street
			local side = i <= 3 and 1 or -1
			local k = (i - 1) % 3 + 1
			local dir = g and v2(g.look) or Vector3.zAxis
			dir = unit(dir, Vector3.zAxis)
			local q = p + dir:Cross(Vector3.yAxis) * side * r * 0.36 * k - dir * k * 1.6
			K.groundFire(q, 3.4 - k * 0.4, 5.5, col)
		end
		K.shockwave(p, col, r * 1.5, 0.7)
		K.glowBurst(p + V3(0, 3, 0), col, r * 0.7, 0.3)
		K.lights(p, 110, 1.8, "surge")
		shake(p, 1.9, 0.6)
		sayAt(SND.fireBlast, p, 1.3, 0.78, 4, { bass = true, maxDist = 600 })
		sayAt(SND.distantBoom, p, 1, 0.95, 5, { bass = true, maxDist = 700 })
		sayAt(SND.rockImpact, p, 0.9, 0.9, 2.6, { bass = true })
	end
	if not g or not g.time then task.delay(d.fall or 0.5, boom) return end
	g.dive = { t0 = g.time(), fall = d.fall or 0.5, from = g.pos, to = d.pos, boom = boom }
	sayAt(SND.birdCry2 or SND.birdCry, g.pos, 1.1, 1.15, 2.4, { reverb = true, maxDist = 600 })
	sayAt(SND.whooshFast, g.pos, 1, 0.6, 1)
end
function SU.pair(d)
	local r = d.radius or 18
	puff(d.pos + V3(0, 1, 0), K.mist, 30, r, rgb(226, 230, 234), 9, 0, with({ Speed = NumberRange.new(8, 20), SpreadAngle = Vector2.new(80, 80) }))
	K.mark("wet", d.pos, r)
	K.seal(d.pos, rgb(232, 176, 96), r, 2.2, "onmyo", 0.8)
	sayAt(SND.splashHuge, d.pos, 1, 0.9, 4, { bass = true })
	sayAt(SND.celestial, d.pos, 0.9, 0.9, 2.6, { reverb = true })
end

---------------------------------------------------------------------------- KUCHISAKE (FORBIDDEN)
local KU = {}
local DARK, BLOOD = rgb(26, 16, 20), rgb(116, 16, 22)
local women = {}
function KU.open(d)
	local pos, r, life = d.pos, d.radius or 26, d.life or 4
	local rig = take("SK_Kuchisake", { Face = true })
	K.lights(pos, r * 2.6, life + 0.4, "drain")
	K.mark("sealForbidden", pos, 8, { life = life + 12 })
	local fog = K.holder(CF(pos + V3(0, 1, 0)), V3(r * 1.5, 1, r * 1.5))
	local mist = K.smoke(fog, DARK, 8, 26, with({ Transparency = nseq({ 0, 1 }, { 0.25, 0.55 }, { 0.7, 0.68 }, { 1, 1 }), Lifetime = NumberRange.new(2, 3.6), Speed = NumberRange.new(0.4, 1.6), Acceleration = V3(0, 0.5, 0) }))
	mist:Emit(18)
	Debris:AddItem(fog, life + 4)
	sayAt(SND.voidHum, pos, 0.8, 0.6, 3, { reverb = true })
	sayAt(SND.ghostSting, pos + V3(0, 8, 0), 1, 0.62, 3.6, { reverb = true, maxDist = 400 })
	sayAt(SND.scissors, pos + V3(0, 6, 0), 0.9, 0.7, 1.4, { reverb = true })
	if not rig then return end
	-- she leans out of the dark behind whatever she is about to cut
	local g = { at = pos + V3(0, 9, 0), goal = pos + V3(0, 9, 0), seen = 0 }
	if d.key then women[d.key] = g end
	local t = 0
	rig:fade(1)
	local skins = {}
	for _, p in ipairs(rig.model:GetDescendants()) do if p:IsA("SurfaceAppearance") then table.insert(skins, p) end end
	local lamp = K.holder(CF(pos), V3(1, 1, 1))
	local pl = Instance.new("PointLight")
	pl.Color, pl.Range, pl.Brightness, pl.Shadows = rgb(206, 198, 190), 13, 0, false
	pl.Parent = lamp
	act(function(dt)
		t += dt
		if t > life + 0.5 then
			mist.Enabled = false
			lamp:Destroy()
			rig:destroy()
			if d.key then women[d.key] = nil end
			return false
		end
		g.at = g.at:Lerp(g.goal, 1 - math.exp(-9 * dt))
		local cam = workspace.CurrentCamera.CFrame.Position
		local look = unit(v2(cam - g.at), Vector3.zAxis)
		local e = t - g.seen
		local show = t < 0.75 and clamp(t / 0.35, 0, 1) or clamp(1 - math.abs(e - 0.22) / 0.34, 0, 1)
		if g.closing then show = clamp(1 - (t - g.closing) / 0.45, 0, 1) end
		local seen = show > 0.03
		if seen ~= g.shown then g.shown = seen rig:fade(seen and 0 or 1) end
		if seen then
			local c = Color3.new(show, show, show)
			for _, sa in ipairs(skins) do sa.Color = c end
		end
		pl.Brightness = 0.9 * show
		lamp.CFrame = CF(g.at + look * 5 - V3(0, 1, 0))
		local tilt = rad(14) * sin(t * 1.1) + rad(g.tilt or 0)
		rig:set("Face", CFrame.lookAt(g.at, g.at + look - V3(0, 0.22, 0)) * ANG(0, 0, tilt), 1.9 + 0.25 * show)
		rig:flush()
		g.t = t
		return true
	end)
end
function KU.cut(d)
	local g = d.key and women[d.key]
	local rig = take("SK_Kuchisake", { BladeR = true, BladeL = true })
	if not rig then return end
	local wind = d.wind or 0.36
	local hrp = d.model and d.model:FindFirstChild("HumanoidRootPart")
	local at = d.pos
	local a = (d.i or 1) * 2.4 + math.random() * 0.6
	local side = V3(cos(a), 0, sin(a))
	local roll = rad((math.random() - 0.5) * 46)
	local S = 1.12
	if g then
		g.goal = at - side * 3 + V3(0, 7.6, 0)
		if (g.at - g.goal).Magnitude > 14 then g.at = g.goal - V3(0, 3, 0) end
		g.seen, g.tilt = g.t or 0, (math.random() - 0.5) * 40
	end
	local t, snapped = 0, false
	rig:fade(1)
	sayAt(SND.steelRing, at + side * 6, 0.5, 0.55, 0.8, { reverb = true })
	act(function(dt)
		t += dt
		if hrp and hrp.Parent and not snapped then at = hrp.Position end
		local open = t < wind and 34 * (1 - inCubic(t / wind) * 0.35) or 22 * (1 - clamp((t - wind) / 0.07, 0, 1))
		local away = clamp((t - wind - 0.24) / 0.22, 0, 1)
		if away >= 1 then rig:destroy() return false end
		rig:fade(math.max(1 - clamp(t / 0.16, 0, 1), away))
		local dist = 7.4 * S + 3.5 * (1 - outCubic(t / wind))
		local hinge = at + side * dist + V3(0, 0.6, 0)
		local base = frame(hinge, -side, V3(0, 1, 0)) * ANG(0, roll, 0)
		rig:set("BladeR", base * CF(0, 0, 0.10) * ANG(0, 0, rad(-open)), S)
		rig:set("BladeL", base * CF(0, 0, -0.10) * ANG(0, 0, rad(open)), S)
		rig:flush()
		if t >= wind + 0.05 and not snapped then
			snapped = true
			puff(at, K.sparks, 26, 1.4, rgb(226, 220, 212), { LightEmission = 0.6, Brightness = 1.2 })
			puff(at, K.smoke, 12, 2, BLOOD, 2.4, 0, with({ Speed = NumberRange.new(5, 14), SpreadAngle = Vector2.new(180, 180), Lifetime = NumberRange.new(0.4, 0.9) }))
			puff(at, K.smoke, 6, 2, DARK, 3.4, 0, with({ Speed = NumberRange.new(2, 6) }))
			local gp = K.ground(at, 3, 12)
			if gp then
				K.mark("slash", gp, 5.2, { yaw = -a })
				K.mark("scorch", gp, 2.6, { color = rgb(70, 16, 18), life = 20 })
			end
			shake(at, 0.8, 0.2)
			sayAt(SND.scissors, at, 1.3, 0.62, 1.2, { crisp = true, maxDist = 320 })
			sayAt(SND.blade, at, 1, 0.7, 0.7)
			sayAt(SND.steelRing, at, 0.9, 0.82, 1.1, { reverb = true })
		end
		return true
	end)
end
function KU.split(d)
	puff(d.pos, K.smoke, 22, 3, BLOOD, 4, 0, with({ Speed = NumberRange.new(6, 18), SpreadAngle = Vector2.new(180, 180) }))
	puff(d.pos, K.debris, 18, 2, rgb(60, 24, 26), { Speed = NumberRange.new(8, 20), Size = nseq({ 0, 0.5 }, { 1, 0.35 }) })
	sayAt(SND.crack, d.pos, 1, 0.55, 0.8, { bass = true })
	sayAt(SND.woodSplinter, d.pos, 0.6, 0.8, 1.2)
end
function KU.thousand(d)
	for i = 1, 7 do
		local a = i / 7 * 6.28
		task.delay(0.02 * i, function()
			local p = d.pos + V3(cos(a) * 5, -2, sin(a) * 5)
			K.mark("slash", p, 2.6)
			puff(p + V3(0, 2, 0), K.sparks, 8, 1, rgb(214, 220, 230))
		end)
	end
	sayAt(SND.steelRing, d.pos, 0.8, 1.4, 0.8, { crisp = true })
end
function KU.close(d)
	local g = d.key and women[d.key]
	if g then
		g.goal, g.seen, g.closing = d.pos + V3(0, 8, 0), g.t or 0, (g.t or 0) + 0.35
	end
	sayAt(SND.ghostSting, d.pos + V3(0, 6, 0), 0.7, 0.95, 1.8, { reverb = true })
end

---------------------------------------------------------------------------- wiring
F.MODELS = {
	Tengu = { "SK_Tengu" }, Tsuchigumo = { "SK_Tsuchigumo", "SK_Cocoon" }, Bonsho = { "SK_Bonsho" }, Suzaku = { "SK_Suzaku" }, Kuchisake = { "SK_Kuchisake" },
	Kagutsuchi = { "SK_Kagutsuchi" }, Mizuchi = { "SK_Mizuchi" }, Futsunushi = { "SK_Futsunushi" }, Kitsunebi = { "SK_Kitsunebi" }, Tsukuyomi = { "SK_Tsukuyomi" }, Amaterasu = { "SK_Amaterasu" },
	Onibi = { "SK_Onibi" }, Ibara = { "SK_Ibara" }, Kodama = { "SK_Kodama" }, Kekkai = { "SK_Shimenawa", "SK_Ofuda" }, Ishigaki = { "SK_Ishigaki" }, Iwanami = { "SK_Iwanami" },
	Kiri = { "SK_Kiri" }, Hisame = { "SK_Hisame" }, Suikyo = { "SK_Suikyo" }, Yaiba = { "SK_Yaiba" }, Inazuma = { "SK_Inazuma" }, Kanashibari = { "SK_Kanashibari", "SK_Chain" },
	YomiBaku = { "SK_YomiBaku" }, Shikigami = { "SK_Shikigami" },
}
function F.attach(api, lib)
	X, K, SND, sound, shake = api, api.FxK, api.S.SOUNDS, api.sound, api.shake
	act, take, puff, with, rocks, near, reach = lib.act, lib.take, lib.puff, lib.with, lib.rocks, lib.near, lib.reach
	nseq, outCubic, inCubic, outBack, unit, v2, BOX = lib.nseq, lib.outCubic, lib.inCubic, lib.outBack, lib.unit, lib.v2, lib.BOX
	for id, list in pairs(F.MODELS) do lib.MODELS[id] = list end -- kept warm while slotted, so the first cast is sharp
	for kind, list in pairs({ tengu = TE, spider = SP, bell = BE, suzaku = SU, kuchi = KU }) do
		api.FX[kind] = function(d)
			local f = list[d.phase or ""]
			if f then f(d) end
		end
	end
end

return F
