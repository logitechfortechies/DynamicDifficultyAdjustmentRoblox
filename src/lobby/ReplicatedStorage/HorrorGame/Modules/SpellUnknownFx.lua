-- SpellUnknownFx (ModuleScript, HorrorGame.Modules, client): looks, sound and environment impact of the five ???
-- spells (Dec 22 2026). Server half: ServerScriptService.SpellUnknown. SpellClient calls attach(api) once; the
-- handlers land in its FX table (hyakki, kata, gasha, cart, typhoon).
-- Models: ReplicatedStorage.HorrorGame.SpellAssets.SK_* (Blender, Tools\ward_kit\spell_unknown.py). Every part of
-- those models sits in its own joint space, so part.CFrame in the template = the offset from the joint.
-- Elements: Hyakki FORBIDDEN, Katashiro WOOD, Gashadokuro EARTH, Oboroguruma FIRE, Susanoo WATER. No Neon anywhere.
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")

local F = {}
local X, K, SND, sound, shake, Assets, folder
local rad, sin, cos, clamp = math.rad, math.sin, math.cos, math.clamp

---------------------------------------------------------------------------- helpers
-- the effects' own clock: workspace attribute QA_FxTime (number, Studio checks) slows or freezes them for a picture
local clk = 0
local function clock() return clk end
local actors = {}
local function act(update) table.insert(actors, update) end -- update(dt) -> true to keep running
local function v2(v) return Vector3.new(v.X, 0, v.Z) end
local function unit(v, fb) return v.Magnitude > 0.05 and v.Unit or (fb or Vector3.zAxis) end
local function outCubic(u) return 1 - (1 - clamp(u, 0, 1)) ^ 3 end
local function inCubic(u) return clamp(u, 0, 1) ^ 3 end
local function outBack(u) u = clamp(u, 0, 1) - 1 return 1 + 2.4 * u ^ 3 + 1.4 * u ^ 2 end
local function nseq(...) local t = {} for _, p in ipairs({ ... }) do table.insert(t, NumberSequenceKeypoint.new(p[1], p[2])) end return NumberSequence.new(t) end

local Rig = {}
Rig.__index = Rig
local function take(name, only) -- only = { Group = true }: just those pieces
	local src = Assets:FindFirstChild(name)
	if not src then return nil end
	local m
	if only then
		m = Instance.new("Model")
		m.Name = name
		for _, p in ipairs(src:GetChildren()) do if p:IsA("BasePart") and only[p.Name:match("^(.-)_%d+$") or p.Name] then p:Clone().Parent = m end end
	else
		m = src:Clone()
	end
	local self = setmetatable({ model = m, groups = {}, parts = {}, cfs = {} }, Rig)
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") then
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
			local g = p.Name:match("^(.-)_%d+$") or p.Name
			self.groups[g] = self.groups[g] or {}
			table.insert(self.groups[g], { p = p, off = p.CFrame, size = p.Size })
		end
	end
	m.Parent = folder()
	return self
end
function Rig:copy(from, to) -- a second instance of a group (the other wheel, more debris)
	self.groups[to] = {}
	for _, e in ipairs(self.groups[from] or {}) do
		local p = e.p:Clone()
		p.Parent = self.model
		table.insert(self.groups[to], { p = p, off = e.off, size = e.size })
	end
end
function Rig:drop(name)
	for _, e in ipairs(self.groups[name] or {}) do e.p:Destroy() end
	self.groups[name] = nil
end
function Rig:set(name, cf, scale)
	for _, e in ipairs(self.groups[name] or {}) do
		if scale and scale ~= e.s then
			e.s = scale
			e.p.Size = e.size * math.max(scale, 0.02)
		end
		local off = e.off
		if scale and scale ~= 1 then off = CFrame.new(off.Position * scale) * off.Rotation end
		table.insert(self.parts, e.p)
		table.insert(self.cfs, cf * off)
	end
end
function Rig:flush()
	if #self.parts > 0 then workspace:BulkMoveTo(self.parts, self.cfs, Enum.BulkMoveMode.FireCFrameChanged) end
	table.clear(self.parts)
	table.clear(self.cfs)
end
function Rig:fade(t, only)
	for g, list in pairs(self.groups) do
		if not only or only == g then for _, e in ipairs(list) do e.p.Transparency = t end end
	end
end
function Rig:part(name) local g = self.groups[name] return g and g[1] and g[1].p end
function Rig:destroy() self.model:Destroy() end

local function puff(pos, fn, n, size, ...)
	local h = K.holder(CFrame.new(pos), typeof(size) == "Vector3" and size or Vector3.new(size or 2, 1, size or 2))
	local pe = fn(h, ...)
	pe:Emit(n)
	Debris:AddItem(h, 5)
	return pe
end
local BOX = { Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume }
local function with(t) local o = table.clone(BOX) for k, v in pairs(t) do o[k] = v end return o end
local DUST, SOIL, STONE = Color3.fromRGB(122, 112, 98), Color3.fromRGB(74, 62, 50), Color3.fromRGB(112, 106, 98)
local function rocks(pos, r, power)
	power = power or 1
	puff(pos + Vector3.new(0, 0.4, 0), K.debris, clamp(math.floor(r * 3.4), 14, 60), r * 1.1, STONE, with({ Speed = NumberRange.new(14 * power, 34 * power), Size = nseq({ 0, 0.9 }, { 1, 0.6 }) }))
	puff(pos + Vector3.new(0, 0.4, 0), K.debris, clamp(math.floor(r * 2), 8, 34), r * 0.8, SOIL, with({ Speed = NumberRange.new(9 * power, 22 * power), Size = nseq({ 0, 1.5 }, { 1, 1.0 }) }))
	puff(pos + Vector3.new(0, 0.8, 0), K.smoke, clamp(math.floor(r * 1.6), 8, 30), r * 1.3, DUST, clamp(r * 0.62, 3, 9), 0, with({ Speed = NumberRange.new(4, 11), SpreadAngle = Vector2.new(70, 70), Drag = 2.2 }))
end
-- shredded ofuda: a 4x4 sheet of torn, written scraps (Tools\spellfx\paper_shreds.py), one frame each, tumbling
local SHREDS = "rbxassetid://112019273999878"
local function shreds(pos, n, speed, size)
	size = (size or 0.5) * 1.7
	return puff(pos, K.petals, n, 2.4, Color3.new(1, 1, 1), with({ Name = "SpellShreds", Texture = SHREDS,
		FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.Random, FlipbookStartRandom = true, FlipbookFramerate = NumberRange.new(0),
		Speed = NumberRange.new(speed * 0.35, speed), Size = nseq({ 0, size }, { 1, size * 0.8 }), Lifetime = NumberRange.new(1.6, 3.4) }))
end
local function near(pos, r)
	local c = workspace.CurrentCamera
	return c and (c.CFrame.Position - pos).Magnitude < (r or 260)
end

-- two-bone reach: shoulder S, wrist W -> elbow (bent toward pole) and the clamped wrist
local function reach(S, W, L1, L2, pole)
	local d = W - S
	local dist = clamp(d.Magnitude, math.abs(L1 - L2) + 0.6, L1 + L2 - 0.05)
	local dir = unit(d, -Vector3.yAxis)
	W = S + dir * dist
	local a = (L1 * L1 - L2 * L2 + dist * dist) / (2 * dist)
	local h = math.sqrt(math.max(0, L1 * L1 - a * a))
	local p = unit(pole - dir * pole:Dot(dir), Vector3.xAxis)
	return S + dir * a + p * h, W
end
-- a bone hangs along -Y from its joint; `front` is where its -Z side should look
local function bone(pos, down, front)
	local up = -unit(down, -Vector3.yAxis)
	local f = front - up * front:Dot(up)
	local back = -unit(f, unit(up:Cross(Vector3.xAxis), Vector3.zAxis))
	return CFrame.fromMatrix(pos, up:Cross(back), up, back)
end

---------------------------------------------------------------------------- HYAKKI (FORBIDDEN)
local parades = {}
local CRIMSON, VIOLET = Color3.fromRGB(196, 34, 40), Color3.fromRGB(112, 40, 128)
local HY = {}
function HY.plant(d)
	local pos, r = d.pos, d.radius or 24
	local rig = take("SK_Hyakki")
	if not rig then return end
	local face = CFrame.lookAt(pos, pos + (d.face or Vector3.zAxis))
	local life = math.max(2, (d.untilT or 0) - workspace:GetServerTimeNow())
	local st = { rig = rig, pos = pos, face = face, beat = 0.9, kick = 0 }
	if d.key then parades[d.key] = st end
	local col = d.color or CRIMSON
	K.lights(pos, r * 3.2, life, "drain")
	sound(SND.voidHum, pos, 0.8, 0.7, nil, { maxDur = 3.2, reverb = true })
	local fog = K.holder(CFrame.new(pos + Vector3.new(0, 0.8, 0)), Vector3.new(r * 1.7, 0.6, r * 1.7))
	local mist = K.smoke(fog, Color3.fromRGB(52, 20, 28), 6, 14, with({ Transparency = nseq({ 0, 1 }, { 0.25, 0.74 }, { 0.7, 0.8 }, { 1, 1 }), Lifetime = NumberRange.new(2.4, 4), Speed = NumberRange.new(0.3, 1.2), Acceleration = Vector3.new(0, 0.4, 0) }))
	local t, landed = 0, false
	act(function(dt)
		t += dt
		local y
		if st.dying then
			st.dying += dt
			local u = st.dying / 1.5
			y = -13.5 * inCubic(u)
			rig:fade(clamp((u - 0.55) / 0.45, 0, 1))
			if u >= 1 then
				rig:destroy()
				Debris:AddItem(fog, 4)
				return false
			end
		else
			y = t < 0.3 and -15 or -15 * (1 - outBack((t - 0.3) / 0.42))
		end
		if t >= 0.66 and not landed then -- the pole punches through the road
			landed = true
			K.mark("crater", pos, 6)
			K.mark("sealForbidden", pos, r * 0.92, { life = life + 14, alpha = 0.05 })
			local ring = K.seal(pos, col:Lerp(Color3.new(), 0.3), r, life, "forbidden", 0.12) -- shows how far the command reaches: painted, not glowing
			local sg = ring and ring:FindFirstChildOfClass("SurfaceGui")
			if sg then sg.Brightness, sg.LightInfluence = 0.6, 0.35 end
			rocks(pos, 6)
			K.shockwave(pos, col, r, 0.8)
			shake(pos, 1.3, 0.4)
			sound(SND.rockImpact, pos, 1, 0.9, nil, { bass = true, maxDur = 3 })
			sound(SND.taiko, pos, 1.2, 0.8, nil, { bass = true, maxDur = 3.4, reverb = true })
		end
		if landed and not st.dying then -- the drum keeps the parade marching
			st.beat -= dt
			if st.beat <= 0 then
				st.beat = 1.15
				st.kick = 1
				sound(SND.taiko, pos + Vector3.new(0, 2, 0), 0.62, 0.95 + math.random() * 0.1, nil, { bass = true, maxDur = 1.4 })
				if near(pos) then
					K.shockwave(pos, col:Lerp(Color3.new(), 0.35), r * 0.55, 0.7)
					puff(pos + (d.face or Vector3.zAxis) * 2.4 + Vector3.new(0, 1.7, 0), K.smoke, 4, 1.4, DUST, 1.4, 0)
				end
			end
		end
		st.kick = math.max(0, st.kick - dt * 5)
		local sway = CFrame.Angles(rad(sin(t * 1.3) * 1.1 - st.kick * 1.2), rad(sin(t * 0.7) * 1.5), rad(sin(t * 0.9 + 1) * 1.3))
		local base = face * CFrame.new(0, y, 0)
		rig:set("Standard", base * sway)
		rig:set("Mask", base * sway * CFrame.new(0, 11.4, 0) * CFrame.Angles(rad(st.kick * 7 + sin(t * 2.1) * 1.5), rad(sin(t * 0.8) * 6), rad(sin(t * 1.7) * 2)) * CFrame.new(0, -11.4, 0))
		rig:set("Drum", base * CFrame.new(0, 0, -st.kick * 0.10))
		rig:flush()
		return true
	end)
	st.stop = function()
		if st.dying then return end
		st.dying = 0
		mist.Enabled = false
		local p = rig:part("Standard")
		if p then
			local h = K.holder(CFrame.new(pos + Vector3.new(0, 6, 0)), Vector3.new(3, 9, 1))
			local fl = K.fire(h, Color3.fromRGB(255, 118, 48), 2.6, 60, BOX)
			local em = K.embers(h, Color3.fromRGB(255, 140, 60), 40, BOX)
			task.delay(0.9, function() fl.Enabled = false em.Enabled = false end)
			Debris:AddItem(h, 3.2)
		end
		sound(SND.fireBlast, pos, 0.8, 0.95, nil, { bass = true, maxDur = 2.6 })
		shreds(pos + Vector3.new(0, 7, 0), 26, 12, 0.6)
		K.mark("embers", pos, 6)
	end
	task.delay(life + 1, function() st.stop() if d.key then parades[d.key] = nil end end)
end
HY["end"] = function(d)
	local st = d.key and parades[d.key]
	if st then st.stop() end
end
function HY.bind(d)
	shreds(d.pos, 9, 7, 0.34)
	puff(d.pos, K.smoke, 5, 1, Color3.fromRGB(70, 24, 34), 1.6, 0)
	sound(SND.chime, d.pos, 0.55, 0.62, nil, { maxDur = 0.8, reverb = true })
	sound(SND.whooshFast, d.pos, 0.4, 1.5, nil, { maxDur = 0.7 })
end
function HY.command(d)
	local st = d.key and parades[d.key]
	if st then st.kick, st.beat = 1.6, 1.15 end
	K.seal(d.pos, CRIMSON, 5.5, 1.5, "forbidden", 1.4)
	K.shockwave(d.pos, CRIMSON, 9, 0.6)
	puff(d.pos + Vector3.new(0, 0.6, 0), K.smoke, 8, 5, Color3.fromRGB(58, 22, 30), 3, 0, BOX)
	if st then sound(SND.taiko, st.pos, 1.1, 0.9, nil, { bass = true, maxDur = 2, reverb = true }) end
	sound(SND.ghostSting, d.pos, 0.5, 1.15, nil, { maxDur = 1.6 })
end

---------------------------------------------------------------------------- KATASHIRO (WOOD)
local soldiers = {} -- [server model] = visual
local KA = {}
local function addSoldier(model, i, color)
	local root = model:FindFirstChild("HumanoidRootPart") or model:WaitForChild("HumanoidRootPart", 3)
	if not root then return end
	local rig = take("SK_Katashiro")
	if not rig then return end
	local v = { rig = rig, cf = root.CFrame * CFrame.new(0, -3, 0), t = -0.08 * i, thrust = 9, ph = math.random() * 6, move = 0 }
	soldiers[model] = v
	local p0 = v.cf.Position
	task.delay(0.08 * i, function()
		shreds(p0 + Vector3.new(0, 2.5, 0), 22, 13, 0.55)
		K.mark("roots", p0, 3.2, { life = 14 })
		sound(SND.whooshFast, p0, 0.5, 1.25 + math.random() * 0.2, nil, { maxDur = 0.8 })
		sound(SND.woodSnap, p0, 0.34, 1.5 + math.random() * 0.2, nil, { maxDur = 0.7 })
	end)
	act(function(dt)
		v.t += dt
		if v.dying then
			v.dying += dt
			local u = v.dying / 0.32
			if u >= 1 then rig:destroy() soldiers[model] = nil return false end
			local s = 1 - inCubic(u) * 0.95
			local cf = v.cf * CFrame.Angles(rad(-35 * u), 0, rad(20 * u))
			rig:set("Body", cf, s)
			rig:set("ArmR", cf * CFrame.new(0.98 * s, 4.34 * s, 0) * CFrame.Angles(rad(50 * u), 0, 0), s)
			rig:set("ArmL", cf * CFrame.new(-0.98 * s, 4.34 * s, 0) * CFrame.Angles(rad(-40 * u), 0, 0), s)
			rig:flush()
			return true
		end
		if not model.Parent or not root.Parent then v.dying = 0 return true end
		local goal = root.CFrame * CFrame.new(0, -3, 0)
		local before = v.cf.Position
		if (goal.Position - before).Magnitude > 25 then v.cf = goal else v.cf = v.cf:Lerp(goal, 1 - math.exp(-11 * dt)) end
		local spd = v2(v.cf.Position - before).Magnitude / math.max(dt, 0.001)
		v.move += (clamp(spd / 13, 0, 1) - v.move) * clamp(dt * 9, 0, 1)
		v.ph += dt * (3 + 8 * v.move)
		v.thrust += dt
		local e, push, lean = v.thrust, 0, 0 -- the lunge: draw back, drive, recover
		if e < 0.10 then push = 0.95 * (e / 0.10)
		elseif e < 0.19 then local u = (e - 0.10) / 0.09 push = 0.95 - 4.0 * u lean = 15 * u
		elseif e < 0.55 then local u = (e - 0.19) / 0.36 push = -3.05 * (1 - outCubic(u)) lean = 15 * (1 - u) end
		local s = v.t < 0 and 0.02 or math.max(0.02, outBack(v.t / 0.45))
		local hop = math.abs(sin(v.ph)) * 0.30 * v.move
		local body = v.cf * CFrame.new(0, hop, -lean * 0.05)
			* CFrame.Angles(rad(-7 * v.move - lean), rad(sin(v.ph) * 5 * v.move + (v.t < 0.5 and (1 - clamp(v.t / 0.5, 0, 1)) * 260 or 0)), rad(cos(v.ph) * 3.5 * v.move + sin(v.t * 1.6 + v.ph * 0.1) * 0.8))
		rig:set("Body", body, s)
		local guard = CFrame.Angles(rad(sin(v.t * 1.9) * 1.2 + 3 * v.move * sin(v.ph)), 0, 0)
		rig:set("ArmR", body * CFrame.new(0.98 * s, 4.34 * s, push * s) * guard, s)
		rig:set("ArmL", body * CFrame.new(-0.98 * s, 4.34 * s, push * 0.8 * s) * guard, s)
		rig:flush()
		return true
	end)
end
function KA.spawn(d)
	K.seal(d.pos, Color3.fromRGB(150, 176, 92), 9, 1.5, "onmyo", 0.8)
	K.shockwave(d.pos, Color3.fromRGB(196, 206, 150), 12, 0.6)
	puff(d.pos + Vector3.new(0, 1, 0), K.leaves, 24, 6, nil, with({ Speed = NumberRange.new(5, 12) }))
	sound(SND.woodCracks, d.pos, 0.7, 1.2, nil, { maxDur = 1.6 })
	sound(SND.shimmer, d.pos, 0.4, 1.3, nil, { maxDur = 1.8 })
	for i, m in ipairs(d.models or {}) do task.spawn(addSoldier, m, i, d.color) end
end
function KA.thrust(d)
	local v = d.model and soldiers[d.model]
	if not v or v.dying then return end
	v.thrust = 0
	local p = v.cf.Position + Vector3.new(0, 3.2, 0)
	task.delay(0.12, function()
		sound(SND.blade, p, 0.42, 1.15 + math.random() * 0.25, nil, { maxDur = 0.7, crisp = true })
		if near(p, 120) then puff(p + v.cf.LookVector * 6.5, K.sparks, 6, 0.5, Color3.fromRGB(220, 214, 196), { Speed = NumberRange.new(6, 14), LightEmission = 0.5, Brightness = 1 }) end
	end)
end
function KA.pyre(d)
	for _, m in ipairs(d.models or {}) do
		local v = soldiers[m]
		local p = v and v.rig:part("ArmR")
		if p then
			K.fire(p, Color3.fromRGB(255, 132, 56), 1.3, 14, with({ Name = "PyreFire" }))
			K.embers(p, Color3.fromRGB(255, 150, 70), 8, BOX)
		end
	end
end
function KA.fall(d)
	local v = d.model and soldiers[d.model]
	if v and not v.dying then v.dying = 0 end
	local p = d.pos
	shreds(p + Vector3.new(0, 3, 0), 30, 17, 0.55)
	puff(p + Vector3.new(0, 2, 0), K.smoke, 6, 2, Color3.fromRGB(150, 142, 124), 2.6, 0)
	if v and v.rig.model:FindFirstChild("PyreFire", true) then
		puff(p + Vector3.new(0, 2, 0), K.fire, 12, 2, Color3.fromRGB(255, 130, 54), 2.4, 0, { Speed = NumberRange.new(3, 9) })
		K.mark("scorch", p, 3.4)
	else
		K.mark("roots", p, 3.6, { life = 18 })
	end
	sound(SND.woodSplinter, p, 0.5, 1.35, nil, { maxDur = 1.2 })
end

---------------------------------------------------------------------------- GASHADOKURO (EARTH)
local giants = {}
local U_ = 4 -- studs per sculpt unit (spell_unknown.py exports it at scale 4)
local GA = {}
local function wreck(pos, r, power)
	rocks(pos, r, power)
	K.mark("crater", pos, r * 0.86)
	K.mark("slash", pos, r * 1.05, { life = 24 })
	K.shockwave(pos, Color3.fromRGB(196, 178, 146), r * 1.5, 0.6)
	shake(pos, 1.5 * (power or 1), 0.45)
end
function GA.rise(d)
	local rig = take("SK_Gashadokuro")
	if not rig then return end
	local base = d.pos
	local face = CFrame.lookAt(base, base + unit(v2(d.aim - base)))
	local g = { rig = rig, base = base, face = face, slam = nil, grab = nil, look = d.aim }
	if d.key then giants[d.key] = g end
	local rise, life = d.rise or 1.35, d.life or 8
	-- the hands of the starved: they come up round the feet of whatever stood there and hold on until the first fist
	for i, at in ipairs(d.grips or {}) do
		local hands = take("SK_Gashadokuro", { HandR = true, HandL = true })
		if not hands then break end
		local a0, t = math.random() * math.pi, -0.05 * i
		rocks(at, 2.4, 0.5)
		act(function(dt)
			t += dt
			local up = t < 0 and 0 or outBack(t / 0.28)
			local down = clamp((t - rise - 0.75) / 0.45, 0, 1)
			if down >= 1 then hands:destroy() return false end
			for k = 0, 1 do
				local a = a0 + k * math.pi
				local out = Vector3.new(cos(a), 0, sin(a))
				local p = at + out * 1.75 + Vector3.new(0, -2.6 * (1 - up) - 3 * inCubic(down) - 0.15, 0)
				local pull = 0.10 * sin(t * 17 + k * 2 + i)
				hands:set(k == 0 and "HandR" or "HandL", bone(p, Vector3.new(0, 1, 0) - out * (0.42 + pull), -out), 0.44)
			end
			hands:flush()
			return true
		end)
	end
	if d.grips and #d.grips > 0 then sound(SND.crack, d.aim, 0.7, 0.75, nil, { maxDur = 0.7 }) end
	local function rest(side) return (face * CFrame.new(side * 10.5, 1.3, -7.5)).Position end
	g.hand = { [1] = rest(1), [-1] = rest(-1) }
	g.from = { [1] = rest(1), [-1] = rest(-1) }
	local t, nextDust, opened = 0, 0, false
	K.lights(base, 110, 1.8, "flicker")
	sound(SND.rocksMove, base, 1.1, 0.7, nil, { bass = true, maxDur = 3.2 })
	sound(SND.distantBoom, base, 1, 0.8, nil, { bass = true, maxDur = 5, maxDist = 700 })
	act(function(dt)
		t += dt
		local leave = clamp((t - (life - 1.5)) / 1.5, 0, 1)
		if leave >= 1 then
			rig:destroy()
			if d.key then giants[d.key] = nil end
			return false
		end
		if t < rise and t >= nextDust then -- the road heaves and breaks before it comes through
			nextDust = t + 0.22
			local a = math.random() * math.pi * 2
			local p = base + Vector3.new(cos(a) * 6, 0, sin(a) * 6)
			rocks(p, 6, 0.9)
			shake(base, 0.9, 0.25)
		end
		if not opened and t > rise * 0.42 then
			opened = true
			wreck(base, 13, 1.25)
			K.mark("crater", base, 15, { life = 40 })
			sound(SND.rockImpact, base, 1.2, 0.72, nil, { bass = true, maxDur = 4 })
			sound(SND.earthSlam or SND.heavyThud, base, 1.1, 0.8, nil, { bass = true, maxDur = 3 })
		end
		if leave > 0 and not g.gone then
			g.gone = true
			rocks(base, 11, 0.8)
			sound(SND.rocksMove, base, 1, 0.85, nil, { bass = true, maxDur = 3 })
			sound(SND.crack, base + Vector3.new(0, 10, 0), 0.9, 0.55, nil, { maxDur = 1.4 })
			K.lights(base, 80, 0.9, "flicker")
		end
		local up = t < rise and -27 * (1 - outCubic((t - 0.25) / (rise - 0.25))) or 0
		up -= 30 * inCubic(leave)
		-- hands first: they claw at the edge of the hole, slam, or close on the target
		local lean, twist, roar = 7, 0, 0.25 + 0.75 * math.max(0, sin(clamp((t - rise * 0.7) / 1.1, 0, 1) * math.pi))
		local down = Vector3.new(0, -1, 0)
		local fingers, palm = { [1] = face.LookVector, [-1] = face.LookVector }, { [1] = down, [-1] = down }
		for side = -1, 1, 2 do
			local want = rest(side)
			if t < rise * 0.5 then want = want + Vector3.new(0, -7 * (1 - clamp(t / (rise * 0.35), 0, 1)), 0) end
			local s = g.slam
			if s and s.side == side then
				local e = clock() - s.t0
				local u = e / s.wind
				local high = s.pos + Vector3.new(0, 18, 0) + (base - s.pos).Unit * 4
				if u < 0.62 then
					want = s.from:Lerp(high, outCubic(u / 0.62))
					lean = 7 - 13 * (u / 0.62)
				elseif u < 1 then
					want = high:Lerp(s.pos + Vector3.new(0, 0.95, 0), inCubic((u - 0.62) / 0.38))
					lean = -6 + 24 * (u - 0.62) / 0.38
				elseif e < s.wind + 0.34 then
					want, lean = s.pos + Vector3.new(0, 0.95, 0), 18
					if not s.hit then s.hit = true s.boom() end
				else
					local b = outCubic((e - s.wind - 0.34) / 0.4)
					want, lean = (s.pos + Vector3.new(0, 0.95, 0)):Lerp(rest(side), b), 18 - 11 * b
					if b >= 1 then g.slam = nil end
				end
				twist = clamp((face:PointToObjectSpace(s.pos).X) / 26, -0.6, 0.6) * -28
				fingers[side] = unit(v2(s.pos - base), face.LookVector)
				if u < 0.62 then palm[side] = unit(down + fingers[side] * 1.3) end
				g.look = s.pos
			end
			local q = g.grab
			if q and side == 1 then
				local hrp = q.model and q.model.Parent and q.model:FindFirstChild("HumanoidRootPart")
				if hrp then q.at = hrp.Position end
				local b = outCubic((clock() - q.t0) / 0.45)
				local to = q.at - face.LookVector * 1.2 + face.RightVector * 1.0 + Vector3.new(0, 2.6, 0)
				want = q.from:Lerp(to, b)
				palm[side] = unit(-face.RightVector * 0.9 + down * 0.5)
				fingers[side] = unit(face.LookVector + down * 0.35)
				g.look = q.at
				lean = 9
				if q.crushed then
					want += Vector3.new(math.random() - 0.5, math.random() - 0.5, 0) * 0.5 * clamp(1 - (clock() - q.crushed) / 0.3, 0, 1)
					if clock() - q.crushed > 0.6 then g.from[1] = want g.grab = nil g.back = { t0 = clock(), from = want } end
				end
			end
			if g.back and side == 1 and not q and not (s and s.side == 1) then
				local b = outCubic((clock() - g.back.t0) / 0.6)
				want = g.back.from:Lerp(rest(1), b)
				if b >= 1 then g.back = nil end
			end
			g.hand[side] = want + Vector3.new(0, leave > 0 and -26 * inCubic(leave * 1.1) or 0, 0)
		end
		local breathe = sin(t * 2.2)
		local B = face * CFrame.new(0, 12.8 + up + breathe * 0.25, 0) * CFrame.Angles(rad(-lean + breathe), rad(twist), rad(sin(t * 1.4) * 1.5 + leave * 14))
		rig:set("Spine", B)
		rig:set("Ribs", B)
		local neck = B * CFrame.new(0, 1.30 * U_, -0.35 * U_)
		local lookAt = neck:PointToObjectSpace(g.look or d.aim)
		local yaw = clamp(math.atan2(-lookAt.X, -lookAt.Z), -0.8, 0.8)
		local pitch = clamp(math.atan2(lookAt.Y, v2(lookAt).Magnitude), -0.75, 0.3)
		g.yaw = (g.yaw or 0) + (yaw - (g.yaw or 0)) * clamp(dt * 6, 0, 1)
		g.pitch = (g.pitch or 0) + (pitch - (g.pitch or 0)) * clamp(dt * 6, 0, 1)
		local skull = neck * CFrame.Angles(0, g.yaw, 0) * CFrame.Angles(g.pitch * 0.8, 0, rad(sin(t * 1.9) * 4))
		rig:set("Skull", skull)
		local chatter = g.slam and 10 or (g.grab and 26) or (4 + 4 * sin(t * 7))
		rig:set("Jaw", skull * CFrame.new(0, -0.18 * U_, 0.05 * U_) * CFrame.Angles(rad(-(chatter * 0.6 + roar * 26 + leave * 30)), 0, 0))
		for side = -1, 1, 2 do
			local sh = (B * CFrame.new(side * 1.66 * U_, -0.05 * U_, 0)).Position
			local pole = B.RightVector * side * 1.1 - B.LookVector * 0.7 + Vector3.new(0, 0.55, 0)
			local el, wr = reach(sh, g.hand[side], 2.30 * U_, 2.05 * U_, pole)
			local n = side == 1 and "R" or "L"
			rig:set("UpperArm" .. n, bone(sh, el - sh, B.LookVector))
			rig:set("ForeArm" .. n, bone(el, wr - el, palm[side]))
			rig:set("Hand" .. n, bone(wr, fingers[side], palm[side]))
		end
		rig:flush()
		return true
	end)
	-- both arms use the same bone meshes
	rig:copy("UpperArm", "UpperArmR") rig:copy("UpperArm", "UpperArmL") rig:drop("UpperArm")
	rig:copy("ForeArm", "ForeArmR") rig:copy("ForeArm", "ForeArmL") rig:drop("ForeArm")
	task.delay(rise * 0.8, function() sound(SND.ghostSting, base + Vector3.new(0, 16, 0), 1, 0.55, nil, { maxDur = 3.4, reverb = true, maxDist = 500 }) end)
end
function GA.slam(d)
	local g = d.key and giants[d.key]
	local r = d.radius or 9
	local function boom()
		wreck(d.pos, r, 1.15)
		K.lights(d.pos, 60, 0.8, "flicker")
		sound(SND.rockImpact, d.pos, 1.15, 0.85 + math.random() * 0.1, nil, { bass = true, maxDur = 3.4 })
		sound(SND.heavyThud, d.pos, 1, 0.8, nil, { bass = true, maxDur = 2 })
	end
	if not g then task.delay(d.wind or 0.55, boom) return end
	local side = d.hand == "L" and -1 or 1
	g.slam = { side = side, pos = d.pos, wind = d.wind or 0.55, t0 = clock(), from = g.hand[side], boom = boom }
	sound(SND.wind, g.base + Vector3.new(0, 14, 0), 0.8, 0.6, nil, { maxDur = 1 })
	sound(SND.crack, g.base + Vector3.new(0, 14, 0), 0.5, 0.6, nil, { maxDur = 0.6 })
end
function GA.quake(d)
	local r = d.radius or 14
	for k = 1, 8 do
		local a = k / 8 * math.pi * 2
		task.delay(0.03 * k, function() rocks(d.pos + Vector3.new(cos(a) * r * 0.7, 0, sin(a) * r * 0.7), 4, 1.1) end)
	end
	K.mark("crater", d.pos, r)
	sound(SND.earthSlam or SND.rockImpact, d.pos, 1.2, 0.7, nil, { bass = true, maxDur = 3.4 })
end
function GA.grab(d)
	local g = d.key and giants[d.key]
	if g then
		g.slam = nil
		g.grab = { model = d.model, at = d.pos, from = g.hand[1], t0 = clock() }
		sound(SND.chainRattle, d.pos, 0.7, 0.7, nil, { maxDur = 1.4 })
	end
end
function GA.crush(d)
	local g = d.key and giants[d.key]
	if g and g.grab then g.grab.crushed = clock() end
	puff(d.pos, K.debris, 26, 2, Color3.fromRGB(70, 40, 40), { Speed = NumberRange.new(8, 20), Size = nseq({ 0, 0.5 }, { 1, 0.35 }) })
	puff(d.pos, K.smoke, 12, 2, Color3.fromRGB(44, 26, 34), 4, 0, { Speed = NumberRange.new(3, 9), SpreadAngle = Vector2.new(180, 180) })
	sound(SND.crack, d.pos, 1.1, 0.6, nil, { bass = true, maxDur = 1.2 })
	sound(SND.woodSplinter, d.pos, 0.8, 0.7, nil, { maxDur = 1.6 })
	shake(d.pos, 0.9, 0.25)
end

---------------------------------------------------------------------------- OBOROGURUMA (FIRE)
local CA = {}
function CA.run(d)
	local rig = take("SK_Oboroguruma")
	if not rig then return end
	rig:copy("Wheel", "WheelL")
	local start, dir, speed, length, wind = d.pos, d.dir, d.speed or 62, d.length or 130, d.wind or 0.8
	local col = d.color or Color3.fromRGB(255, 128, 60)
	local ghost = Color3.fromRGB(255, 136, 62):Lerp(col, 0.4)
	local right = dir:Cross(Vector3.yAxis)
	local y = (K.ground(start, 6, 20) or start).Y
	local hw = {}
	for s = -1, 1, 2 do -- the fire rides on still holders, so the flames rise while the wheels turn
		local h = K.holder(CFrame.new(start), Vector3.new(1.4, 7.6, 7.6))
		local fl = K.fire(h, ghost, 3.2, 46, with({ LightEmission = 0.6, Brightness = 1.1 }))
		local sm = K.smoke(h, Color3.fromRGB(40, 36, 36), 4, 10, BOX)
		local em = K.embers(h, ghost, 22, BOX)
		local pl = Instance.new("PointLight")
		pl.Color, pl.Range, pl.Brightness, pl.Shadows = ghost, 18, 0.8, false
		pl.Parent = h
		hw[s] = { h = h, e = { fl, sm, em } }
	end
	local fog = K.holder(CFrame.new(start), Vector3.new(11, 5, 15))
	local mist = K.smoke(fog, Color3.fromRGB(88, 82, 92), 8, 40, with({ Transparency = nseq({ 0, 1 }, { 0.2, 0.45 }, { 1, 1 }) }))
	mist:Emit(26)
	local hum = Instance.new("Attachment")
	hum.Parent = fog
	sound(SND.ghostSting, start, 0.9, 0.7, nil, { maxDur = 2.4, reverb = true, maxDist = 400 })
	sound(SND.woodCracks, start, 0.9, 0.7, fog, { maxDur = 4 })
	sound(SND.rocksMove, start, 1, 1.15, fog, { bass = true, maxDur = 4 })
	task.delay(wind * 0.8, function() sound(SND.firePass, start, 1.1, 0.85, fog, { maxDur = 4 }) end)
	rig:fade(1)
	K.lights(start, 60, 1.4, "flicker")
	local t, last, lastFire, done = 0, -20, 0, nil
	act(function(dt)
		t += dt
		local run = math.max(0, t - wind)
		local dist = math.min(length, speed * (run < 0.25 and run * run / 0.5 or run - 0.125))
		if dist >= length and not done then
			done = 0
			local e = start + dir * length
			e = Vector3.new(e.X, y, e.Z)
			puff(e + Vector3.new(0, 3, 0), K.fire, 44, 9, ghost, 5, 0, with({ Speed = NumberRange.new(6, 18), SpreadAngle = Vector2.new(80, 80) }))
			puff(e + Vector3.new(0, 3, 0), K.smoke, 26, 10, Color3.fromRGB(56, 50, 52), 8, 0, with({ Speed = NumberRange.new(3, 10) }))
			puff(e + Vector3.new(0, 3, 0), K.embers, 60, 9, ghost, 0, with({ Speed = NumberRange.new(8, 22) }))
			puff(e + Vector3.new(0, 3, 0), K.debris, 30, 8, Color3.fromRGB(58, 40, 30), with({ Speed = NumberRange.new(12, 28), Size = nseq({ 0, 1.2 }, { 1, 0.8 }) }))
			K.mark("scorch", e, 12)
			K.mark("embers", e, 10)
			K.groundFire(e, 6, 5, ghost)
			K.shockwave(e, ghost, 16, 0.6)
			K.lights(e, 80, 1.6, "surge")
			shake(e, 1.6, 0.5)
			sound(SND.fireBlast, e, 1.2, 0.85, nil, { bass = true, maxDur = 3.6 })
			sound(SND.woodSplinter, e, 1, 0.75, nil, { maxDur = 3 })
			for _, w in pairs(hw) do for _, pe in ipairs(w.e) do pe.Enabled = false end Debris:AddItem(w.h, 2.4) end
			mist.Enabled = false
			Debris:AddItem(fog, 4)
		end
		if done then
			done += dt
			rig:fade(clamp(done / 0.32, 0, 1))
			if done > 0.34 then rig:destroy() return false end
		elseif t < wind then
			rig:fade(clamp(1 - (t - 0.12) / 0.4, 0, 1))
		elseif t - dt < wind then
			rig:fade(0)
			shake(start, 1.1, 0.4)
		end
		local p = start + dir * dist
		local gp = K.ground(Vector3.new(p.X, y + 1, p.Z), 7, 14)
		if gp and math.abs(gp.Y - y) < 7 then y += (gp.Y - y) * clamp(dt * 14, 0, 1) end
		local rough = clamp(dist / 20, 0.15, 1)
		local rev = t < wind and sin(t * 46) * 0.07 or 0
		p = Vector3.new(p.X, y, p.Z)
		local cf = CFrame.lookAt(p, p + dir) * CFrame.new(rev, math.abs(math.noise(dist * 0.21, 3)) * 0.8 * rough, 0)
			* CFrame.Angles(rad(math.noise(dist * 0.13, 7) * 5 * rough + (t < wind and 3 * (t / wind) or 0)), rad(math.noise(dist * 0.07, 1) * 4), rad(math.noise(dist * 0.17, 9) * 6 * rough))
		rig:set("Cart", cf)
		rig:set("Roof", cf) -- its mesh also holds the frame nails and shaft rings, so it never moves on its own
		rig:set("Face", cf * CFrame.new(0, 7.5, -4) * CFrame.Angles(rad(sin(t * 9) * 3), rad(sin(t * 5) * 4), 0) * CFrame.new(0, -7.5, 4 - 0.25 * math.abs(sin(t * 9))))
		local spin = CFrame.Angles(-dist / 4.15 - (t < wind and t * t * 9 or wind * wind * 9), 0, 0)
		rig:set("Wheel", cf * CFrame.new(4.62, 4.2, 0.2) * spin)
		rig:set("WheelL", cf * CFrame.new(-4.62, 4.2, 0.2) * spin)
		rig:flush()
		if not done then
			hw[1].h.CFrame = cf * CFrame.new(4.7, 4.2, 0.2)
			hw[-1].h.CFrame = cf * CFrame.new(-4.7, 4.2, 0.2)
			fog.CFrame = cf * CFrame.new(0, 3, 3)
			if dist - last > 6.4 and t > wind then -- twin burnt ruts down the road
				last = dist
				for s = -1, 1, 2 do K.mark("scorch", p + right * 4.6 * s, 3.7, { life = 24 }) end
				puff(p + Vector3.new(0, 0.5, 0), K.debris, 8, 8, STONE, with({ Speed = NumberRange.new(8, 18) }))
				shake(p, 0.55, 0.2)
				if dist - lastFire > 24 then
					lastFire = dist
					K.groundFire(p + right * 4.6 * (math.random() < 0.5 and 1 or -1), 2.6, 4.5, ghost)
					K.lights(p, 40, 0.9, "flicker")
				end
			end
		end
		return true
	end)
end
function CA.hit(d)
	puff(d.pos, K.sparks, 14, 1, Color3.fromRGB(255, 170, 96), { LightEmission = 0.7, Brightness = 1.2 })
	puff(d.pos, K.smoke, 4, 1.5, Color3.fromRGB(60, 50, 48), 2.4, 0)
	sound(SND.heavyThud, d.pos, 0.8, 1.15, nil, { maxDur = 1 })
end

---------------------------------------------------------------------------- SUSANOO (WATER)
local storms = {}
local TY = {}
local RAIN = Color3.fromRGB(150, 168, 186)
function TY.open(d)
	local walls, rig = take("SK_SusanooStorm"), take("SK_Susanoo")
	if not walls or not rig then return end
	local r = d.radius or 18
	local st = { pos = d.pos, at = d.pos, radius = r, t = 0 }
	if d.key then storms[d.key] = st end
	local life = (d.life or 9) + 0.8
	for i = 1, 6 do rig:copy("Magatama", "Mag" .. i) end
	rig:drop("Magatama")
	rig:copy("Trunk", "TrunkB") rig:copy("Slab", "SlabB") rig:copy("Slab", "SlabC") rig:copy("Rail", "RailB")
	local junk = {}
	for i, n in ipairs({ "Trunk", "Slab", "Rail", "Sign", "TrunkB", "SlabB", "RailB", "SlabC" }) do
		junk[i] = { n = n, r = r * (0.42 + 0.09 * (i % 5)), h = 5 + (i * 4.3) % 25, w = 2.5 - (i % 4) * 0.28, a = i * 2.1, ax = Vector3.new(sin(i), cos(i * 2), sin(i * 3)).Unit, sp = 1.4 + (i % 3) * 0.6 }
	end
	local low = K.holder(CFrame.new(d.pos), Vector3.new(r * 1.5, 1, r * 1.5))
	local spray = K.smoke(low, Color3.fromRGB(150, 158, 166), 8, 22, with({ Speed = NumberRange.new(4, 12), SpreadAngle = Vector2.new(80, 80), Transparency = nseq({ 0, 0.85 }, { 0.3, 0.6 }, { 1, 1 }) }))
	local grit = K.debris(low, STONE, with({ Rate = 20, Speed = NumberRange.new(10, 26), Acceleration = Vector3.new(0, -10, 0) }))
	local lv = K.leaves(low, nil, with({ Rate = 12, Speed = NumberRange.new(10, 22), Acceleration = Vector3.new(0, 7, 0) }))
	local high = K.holder(CFrame.new(d.pos + Vector3.new(0, 34, 0)), Vector3.new(r * 2.6, 1, r * 2.6))
	local rain = K.sparks(high, RAIN, with({
		Rate = 240, Lifetime = NumberRange.new(0.42, 0.55), Speed = NumberRange.new(78, 96), Acceleration = Vector3.new(0, -30, 0), Drag = 0, SpreadAngle = Vector2.new(4, 4),
		EmissionDirection = Enum.NormalId.Bottom, LightEmission = 0.1, Brightness = 1, LightInfluence = 0.8, Squash = NumberSequence.new(1.9),
		Size = nseq({ 0, 0.55 }, { 1, 0.55 }), Transparency = nseq({ 0, 0.55 }, { 1, 0.75 }), Color = ColorSequence.new(RAIN) }))
	sound(SND.wind, d.pos, 1, 0.55, low, { maxDur = 3, maxDist = 400 })
	sound(SND.waterWave, d.pos, 0.9, 0.7, low, { maxDur = 5, maxDist = 400 })
	sound(SND.thunderLow, d.pos, 1, 0.8, nil, { bass = true, maxDur = 3, maxDist = 700 })
	K.lights(d.pos, 100, life, "flicker")
	local gust, wetAt, scr = 1.6, nil, 0
	st.stopRain = function()
		for _, pe in ipairs({ spray, grit, lv, rain }) do pe.Enabled = false end
		Debris:AddItem(low, 4)
		Debris:AddItem(high, 2)
	end
	act(function(dt)
		st.t += dt
		local t = st.t
		st.at = st.at:Lerp(st.pos, 1 - math.exp(-5 * dt))
		local at = st.at
		local grow = outCubic(t / 0.9)
		local fall = st.fall and (t - st.fall) or nil
		if t > life + 5 then st.fall = st.fall or t end
		local shrink = fall and clamp(1 - (fall - 0.38) / 0.5, 0, 1) or 1
		local k = math.max(0.03, grow * shrink)
		local base = CFrame.new(at)
		for i = 1, 3 do walls:set("Wall" .. i, base * CFrame.Angles(0, -t * (2.2 + i * 1.15), 0) * CFrame.new(0, -0.5, 0), k) end
		if fall then walls:fade(clamp((fall - 0.3) / 0.5, 0, 1)) end
		walls:flush()
		-- what it tore off the highway, tumbling on the way round
		for _, j in ipairs(junk) do
			local a = j.a - t * j.w
			local rr, h = j.r * (0.35 + 0.65 * k), j.h * grow + sin(t * 1.3 + j.a) * 2
			if fall and fall > 0.38 then -- let go: thrown outward and down
				local f = fall - 0.38
				rr += f * 34
				h -= 46 * f * f
			end
			rig:set(j.n, base * CFrame.new(cos(a) * rr, math.max(h, 0.4), sin(a) * rr) * CFrame.fromAxisAngle(j.ax, t * j.sp * 2), math.min(1, 0.2 + grow * 0.8))
		end
		-- the Kusanagi stands point-down in the eye with its magatama
		local sy = 10 + 6 * outCubic(t / 1.4) + sin(t * 1.7) * 0.8
		if fall then sy = fall < 0.42 and sy + (-2.6 - sy) * inCubic(fall / 0.42) or -2.6 end
		local sword = base * CFrame.new(0, sy, 0) * CFrame.Angles(0, t * (fall and 0 or 0.9), 0)
		rig:set("Kusanagi", sword, math.max(0.1, grow))
		for i = 1, 6 do
			local a = i / 6 * math.pi * 2 + t * 1.8
			rig:set("Mag" .. i, sword * CFrame.new(cos(a) * 3.1, 11 + sin(t * 2 + i) * 0.7, sin(a) * 3.1) * CFrame.Angles(0, -a, rad(sin(t * 3 + i) * 14)))
		end
		rig:flush()
		if not st.stopped then
			low.CFrame = base * CFrame.new(0, 0.6, 0)
			high.CFrame = base * CFrame.new(0, 34, 0)
			gust -= dt
			if gust <= 0 then
				gust = 1.5
				sound(SND.wind, at, 0.85, 0.5 + math.random() * 0.2, low, { maxDur = 2.4, maxDist = 400 })
				if K.extinguish(at, r) > 0 then sound(SND.steam, at, 0.7, 1, nil, { maxDur = 2 }) end
				shake(at, 0.5, 0.6)
			end
			if not wetAt or (wetAt - at).Magnitude > 7 then wetAt = at K.mark("wet", at, r * 0.8) end
		end
		if fall then
			if fall >= 0.42 and not st.struck then
				st.struck = true
				local p = at
				K.mark("wet", p, r)
				K.mark("crater", p, r * 0.6)
				K.mark("slash", p, r * 0.75)
				rocks(p, 12, 1.2)
				K.shockwave(p, Color3.fromRGB(170, 206, 226), r * 1.4, 0.7)
				K.lightning(p + Vector3.new(0, 60, 0), p, Color3.fromRGB(176, 214, 240), 1.6, 0.4)
				puff(p + Vector3.new(0, 1, 0), K.mist, 30, r, Color3.fromRGB(206, 220, 230), 9, 0, with({ Speed = NumberRange.new(8, 22), SpreadAngle = Vector2.new(80, 80) }))
				K.lights(p, 120, 1.8, "surge")
				shake(p, 2, 0.6)
				sound(SND.splashHuge, p, 1.1, 0.8, nil, { bass = true, maxDur = 4.4 })
				sound(SND.thunder, p, 1.2, 0.8, nil, { bass = true, maxDur = 2, maxDist = 800 })
				sound(SND.bladeHeavy, p, 1, 0.7, nil, { maxDur = 1.4 })
				sound(SND.steelRing, p, 0.8, 0.6, nil, { maxDur = 1.6, reverb = true })
			end
			if fall > 1.3 then for _, j in ipairs(junk) do rig:fade(clamp((fall - 1.3) / 0.3, 0, 1), j.n) end end
			if fall > 2.6 then rig:fade(clamp((fall - 2.6) / 0.6, 0, 1), "Kusanagi") for i = 1, 6 do rig:fade(clamp((fall - 2.6) / 0.6, 0, 1), "Mag" .. i) end end
			if fall > 3.3 then
				walls:destroy()
				rig:destroy()
				if d.key then storms[d.key] = nil end
				return false
			end
		end
		return true
	end)
end
function TY.move(d) local st = d.key and storms[d.key] if st then st.pos = d.pos end end
function TY.bolt(d)
	local st = d.key and storms[d.key]
	local top = (st and st.at or d.pos) + Vector3.new(math.random(-5, 5), 40, math.random(-5, 5))
	local bolt = K.lightning(top, d.pos, Color3.fromRGB(176, 214, 240), 1.1, 0.34)
	for _, l in ipairs(bolt:GetDescendants()) do if l:IsA("PointLight") then l.Brightness = 1.4 end end -- it strikes inside the storm wall
	puff(d.pos, K.sparks, 18, 1, Color3.fromRGB(200, 226, 244), { Brightness = 1.4 })
	K.mark("scorch", d.pos, 2.8)
	puff(d.pos, K.smoke, 5, 2, Color3.fromRGB(120, 128, 134), 2.6, 0)
	sound(SND.thunder, d.pos, 0.9, 0.95 + math.random() * 0.2, nil, { bass = true, maxDur = 1.6, maxDist = 500 })
	sound(SND.electricBurst, d.pos, 0.5, 1.1, nil, { maxDur = 1 })
	shake(d.pos, 0.6, 0.2)
end
function TY.noble(d)
	local col = d.color or Color3.fromRGB(240, 214, 150)
	K.seal(d.pos, col, d.radius or 20, 2.2, "onmyo", 0.9)
	K.shockwave(d.pos, col, d.radius or 20, 0.9)
	sound(SND.celestial, d.pos, 1, 0.8, nil, { reverb = true, maxDur = 3 })
	shake(d.pos, 1.2, 0.5)
end
function TY.fall(d)
	local st = d.key and storms[d.key]
	if not st then return end
	st.pos, st.fall = d.pos, st.t
	st.stopped = true
	st.stopRain()
	sound(SND.whooshFast, d.pos + Vector3.new(0, 14, 0), 1, 0.6, nil, { maxDur = 0.9 })
end

---------------------------------------------------------------------------- wiring
-- the big models are fetched as soon as their spell is slotted, so the first cast already has its textures
local MODELS = {
	Hyakki = { "SK_Hyakki", "SK_HyakkiFuda" }, Katashiro = { "SK_Katashiro" }, Gashadokuro = { "SK_Gashadokuro" },
	Oboroguruma = { "SK_Oboroguruma" }, Susanoo = { "SK_Susanoo", "SK_SusanooStorm" },
}
local warmed = {} -- spell id -> its warm-up ScreenGui, kept while the spell is slotted
local function warm(id)
	if not MODELS[id] or warmed[id] then return end
	-- textures only stream in (and only stay in memory) for something that is drawn: a speck of a viewport off in the
	-- corner holds the pieces for as long as the spell sits in a slot
	local gui = Instance.new("ScreenGui")
	warmed[id] = gui
	task.spawn(function()
		gui.Name, gui.ResetOnSpawn, gui.DisplayOrder, gui.IgnoreGuiInset = "SpellWarmup", false, -50, true
		local list = {}
		for i, n in ipairs(MODELS[id]) do
			local m = Assets:FindFirstChild(n)
			if m then
				local vf = Instance.new("ViewportFrame")
				vf.Size, vf.Position = UDim2.fromOffset(3, 3), UDim2.fromOffset(i * 4, 0)
				vf.BackgroundTransparency, vf.BorderSizePixel, vf.ImageTransparency = 1, 0, 0.97
				local c = m:Clone()
				c.Parent = vf
				local cam = Instance.new("Camera")
				local cf, size = c:GetBoundingBox()
				cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0.4, 0.3, -1).Unit * size.Magnitude * 0.9, cf.Position)
				cam.Parent = vf
				vf.CurrentCamera = cam
				vf.Parent = gui
				for _, x in ipairs(m:GetDescendants()) do if x:IsA("MeshPart") or x:IsA("SurfaceAppearance") then table.insert(list, x) end end
			end
		end
		gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		pcall(function() game:GetService("ContentProvider"):PreloadAsync(list) end)
	end)
end
-- shared with Modules.SpellYokaiFx
F.lib = { act = act, take = take, puff = puff, with = with, rocks = rocks, near = near, reach = reach, nseq = nseq, outCubic = outCubic,
	inCubic = inCubic, outBack = outBack, unit = unit, v2 = v2, BOX = BOX, MODELS = MODELS }

function F.attach(api)
	X, K, SND, sound, shake, Assets = api, api.FxK, api.S.SOUNDS, api.sound, api.shake, api.Assets
	folder = K.root
	local me = Players.LocalPlayer
	local function warmLoadout()
		local slots = api.S.loadout(me)
		table.insert(slots, api.S.ULTIMATE) -- always at hand
		for id, gui in pairs(warmed) do
			if not table.find(slots, id) then gui:Destroy() warmed[id] = nil end
		end
		for _, id in ipairs(slots) do warm(id) end
	end
	if require(script.Parent:WaitForChild("PlaceConfig")).isLobby() then -- (Dec 24 2026) no spells in the Sanctuary: nothing to fetch until you step into the ring
		local function ring() if me:GetAttribute("InPvP") == true or me:GetAttribute("InRing") == true then warmLoadout() end end
		me:GetAttributeChangedSignal("InPvP"):Connect(ring)
		me:GetAttributeChangedSignal("InRing"):Connect(ring)
	else
		task.delay(4, warmLoadout)
		me:GetAttributeChangedSignal("SpellLoadout"):Connect(warmLoadout)
	end
	for kind, list in pairs({ hyakki = HY, kata = KA, gasha = GA, cart = CA, typhoon = TY }) do
		api.FX[kind] = function(d)
			local f = list[d.phase or ""]
			if f then f(d) end
		end
	end
	RunService.RenderStepped:Connect(function(dt)
		dt = math.min(dt, 0.1) * (tonumber(workspace:GetAttribute("QA_FxTime")) or 1)
		clk += dt
		for i = #actors, 1, -1 do
			local ok, keep = pcall(actors[i], dt)
			if not ok then warn("[SpellUnknownFx] " .. tostring(keep)) end
			if not ok or not keep then table.remove(actors, i) end
		end
	end)
end

return F
