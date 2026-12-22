-- SpellInstallB (Studio tool, Dec 22 2026): the code half of the spell patch (see SpellInstallA for the format).
return {
	{ "ServerScriptService.SpellUnknown", {
		{ 'local PARTNERS = { "Iwanami", "Inazuma", "Amaterasu", "Tsukuyomi" }', 'local PARTNERS = { "Iwanami", "Inazuma", "Amaterasu", "Tsukuyomi", "Mizuchi", "Yaiba" }' },
		{ "function U.attach(api)\n", [==[
-- shared with ServerScriptService.SpellYokai
U.lib = { hostiles = hostiles, areaHit = areaHit, crowd = crowd, groundOr = groundOr, footOf = footOf, castWithin = castWithin, runLength = runLength }

function U.attach(api)
]==] },
	} },
	{ "ReplicatedStorage.HorrorGame.Modules.SpellUnknownFx", {
		{ "function F.attach(api)\n", [==[
-- shared with Modules.SpellYokaiFx
F.lib = { act = act, take = take, puff = puff, with = with, rocks = rocks, near = near, reach = reach, nseq = nseq, outCubic = outCubic,
	inCubic = inCubic, outBack = outBack, unit = unit, v2 = v2, BOX = BOX, MODELS = MODELS }

function F.attach(api)
]==] },
		{ "\t\tlocal slots = api.S.loadout(me)\n", "\t\tlocal slots = api.S.loadout(me)\n\t\ttable.insert(slots, api.S.ULTIMATE) -- always at hand\n" },
	} },
	{ "ServerScriptService.SpellService", {
		{ "\tdome.Color = sp.color\n\tdome.Transparency = 0.15\n", "\tdome.Color = sp.color\n\tdome.Transparency = 0.82 -- a breath of light, not a bubble\n" },
		{ "\tpl.Range = sp.radius * 2\n\tpl.Brightness = 1.2\n", "\tpl.Range = sp.radius * 2\n\tpl.Brightness = 0.6\n" },
		{ from = "\t\tU.attach({\n", to = "\t\tUnknown = U\n", put = [==[
		local api = {
			SPELL = SPELL, S = S, fx = fx, fxPack = fxPack, Assets = Assets, folder = fxFolder, now = now, flat = flat, noise = noise,
			enemies = enemies, bodyPos = bodyPos, aimImpact = aimImpact, groundAt = groundAt, skipList = skipList, hurt = hurt,
			ignite = ignite, soak = soak, pin = pin, knock = knock, comboBanner = comboBanner, fireTouch = fireTouch,
			addGroundFire = addGroundFire, Kit = Kit, EnemyBrain = EnemyBrain,
			zones = { groundFires = groundFires, chainZones = chainZones, vineZones = vineZones, wards = wards, crows = crows, tsukuyomiZones = tsukuyomiZones },
		}
		-- the yokai and sacred beasts (Dec 22 2026): Tengu, Tsuchigumo, Bonsho, Suzaku, Kuchisake
		local ym = script.Parent:FindFirstChild("SpellYokai")
		local yok, Y = pcall(function() return ym and require(ym) end)
		if yok and Y then Y.attach(api, U.lib) else warn("[SpellService] SpellYokai: " .. tostring(Y)) end
		U.attach(api)
]==] },
	} },
	{ "StarterPlayer.StarterPlayerScripts.SpellClient", {
		-- Kitsunebi: the fox mask itself flies inside the flames
		{ 'local ofuda = make3DSpellCard(d.id or "Kitsunebi", color, col2) or Assets.SK_Ofuda:Clone()\n\tofuda.Parent = localFx\n\tlocal arc', [==[
local foxSrc = d.id == "Kitsunebi" and Assets:FindFirstChild("SK_Kitsunebi") -- the fox itself flies, face first (Dec 22 2026)
	local ofuda = foxSrc and foxSrc:Clone() or make3DSpellCard(d.id or "Kitsunebi", color, col2) or Assets.SK_Ofuda:Clone()
	if foxSrc then ofuda:ScaleTo(0.62) end
	ofuda.Parent = localFx
	local arc]==] },
		{ "\t\tofuda:PivotTo(CFrame.new(p) * CFrame.Angles(os.clock() * 10, os.clock() * 7, 0))\n", [==[
		if foxSrc then
			local look = (to - from) + Vector3.new(0, math.cos(a * math.pi) * arc * math.pi, 0)
			if look.Magnitude > 0.1 then ofuda:PivotTo(CFrame.lookAt(p, p + look) * CFrame.Angles(0, 0, math.sin(os.clock() * 9) * 0.2)) end
		else
			ofuda:PivotTo(CFrame.new(p) * CFrame.Angles(os.clock() * 10, os.clock() * 7, 0))
		end
]==] },
		-- Kagutsuchi: the fire god's head hangs over the caster and breathes the river
		{ "FX.charge = function(d)\n", [==[
local gods = {} -- caster -> { m, untilT, dir, mouth }
local function fireGod(caster, dur)
	local src, head = Assets:FindFirstChild("SK_Kagutsuchi"), casterHead(caster)
	if not src or not head then return nil end
	local g = gods[caster]
	if g and g.m.Parent then
		g.untilT = os.clock() + dur
		return g
	end
	local m, parts = src:Clone(), {}
	m:ScaleTo(0.9)
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") then
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency = true, false, false, false, 1
			table.insert(parts, p)
		end
	end
	m.Parent = localFx
	g = { m = m, t0 = os.clock(), untilT = os.clock() + dur }
	gods[caster] = g
	g.conn = RunService.RenderStepped:Connect(function()
		local t, h, r = os.clock(), casterHead(caster), casterRoot(caster)
		if not h or t >= g.untilT then
			g.conn:Disconnect()
			m:Destroy()
			if gods[caster] == g then gods[caster] = nil end
			return
		end
		local tr = 1 - math.min(math.clamp((t - g.t0) / 0.55, 0, 1), math.clamp((g.untilT - t) / 0.35, 0, 1))
		if tr ~= g.tr then g.tr = tr for _, p in ipairs(parts) do p.Transparency = tr end end
		local dir = g.dir or (r or h).CFrame.LookVector
		local flat = Vector3.new(dir.X, 0, dir.Z)
		flat = flat.Magnitude > 0.05 and flat.Unit or Vector3.zAxis
		local at = h.Position + flat * 3.6 + flat:Cross(Vector3.yAxis) * 6.4 + Vector3.new(0, 3.4 + math.sin(t * 3) * 0.12, 0) -- beside the caster, clear of the aim
		local cf = CFrame.lookAt(at, at + dir) * CFrame.Angles(0, 0, math.sin(t * 2.1) * 0.04)
		m:PivotTo(cf)
		g.mouth = (cf * CFrame.new(0, -0.9, -2.5)).Position
	end)
	return g
end

FX.charge = function(d)
]==] },
		{ "\tlocal col, col2 = d.color, d.color2 or col\n\tlocal coreCol = d.coreColor or Color3.new(1, 1, 1)\n\tlocal att = Instance.new(\"Attachment\")\n\tatt.Parent = torso\n", [==[
	local col, col2 = d.color, d.color2 or col
	local coreCol = d.coreColor or Color3.new(1, 1, 1)
	fireGod(d.caster, (d.t or 1) + 0.6)
	local att = Instance.new("Attachment")
	att.Parent = torso
]==] },
		{ from = "\tlocal helixHost = anchoredPart({ Size = Vector3.one * 0.2, Transparency = 1 })\n", to = "\tlocal impactPt = anchoredPart({ Size = Vector3.one * 0.5, Transparency = 1 })\n", put = "\tlocal god = fireGod(d.caster, d.t + 0.3)\n" },
		{ from = "\ttask.spawn(function()\n\t\tlocal rT0 = os.clock()\n", to = "\tlocal wp = RaycastParams.new()\n\twp.FilterType = Enum.RaycastFilterType.Exclude\n\tlocal t0 = os.clock()\n", put = "" },
		{ "\t\t\tfor _, b in ipairs(hBeams) do b.Enabled = false end\n", "" },
		{ "\t\t\tDebris:AddItem(helixHost, 0.3); Debris:AddItem(impactPt, 0.7)\n", "\t\t\tDebris:AddItem(impactPt, 0.7)\n" },
		{ "\t\tlocal grow = math.clamp(e / 0.14, 0.06, 1)\n", [==[
		local vo, vd = o, dir -- seen: out of the god's mouth, to the same spot the damage reaches
		if god and god.mouth then
			local far = o + dir * L - god.mouth
			vo, vd, L = god.mouth, far.Unit, far.Magnitude
			god.dir = vd
		end
		local grow = math.clamp(e / 0.14, 0.06, 1)
]==] },
		{ "local cf = CFrame.lookAt(o + dir * (curL * 0.5), o + dir * (curL + 1)) * CFrame.Angles(0, math.pi / 2, 0)", "local cf = CFrame.lookAt(vo + vd * (curL * 0.5), vo + vd * (curL + 1)) * CFrame.Angles(0, math.pi / 2, 0)" },
		{ from = "\t\timpactPt.CFrame = CFrame.new(o + dir * curL)\n", to = "\tend)\n\tshake(head.Position, 0.75, d.t)\n", put = "\t\timpactPt.CFrame = CFrame.new(vo + vd * curL)\n" },
		-- Mizuchi: lit water, not light ribbons
		{ from = "\t\t\t\tlocal b = Instance.new(\"Beam\")\n\t\t\t\tb.Attachment0, b.Attachment1 = prev, att\n\t\t\t\tb.FaceCamera = true; b.LightEmission = 1; b.LightInfluence = 0; b.Brightness = 2.6\n\t\t\t\tb.Width0 = 1.65", to = "\t\t\t\ttable.insert(rBeams, b)\n",
			put = "\t\t\t\tlocal b = FxK.stream(prev, att, Color3.fromRGB(188, 214, 220):Lerp(col, 0.25), 1.7, { LightEmission = 0.1, LightInfluence = 0.85, Brightness = 1, TextureSpeed = 2.4 })\n" },
		{ "for _, b in ipairs(rBeams) do b.Transparency = NumberSequence.new(0.14 + u * 0.86) end", "for _, b in ipairs(rBeams) do b.Transparency = NumberSequence.new(0.3 + u * 0.7) end" },
		{ "bModel:ScaleTo(0.48); bModel:PivotTo", "bModel:ScaleTo(0.4); bModel:PivotTo" },
		-- Kanashibari: real iron instead of light beams
		{ from = "\tlocal host = anchoredPart({ Size = Vector3.one * 0.2, Transparency = 1, CFrame = CFrame.new(d.pos + Vector3.new(0, 1.6, 0)) })\n\tlocal centerAtt", to = "\tsparkBurst(d.pos + Vector3.new(0, 1.2, 0), col, coreCol, 36, 26, 0.52)\n", put = [==[
	-- six runs of real chain whip out of the stake, snap taut and sink into the street (Dec 22 2026)
	local src = Assets:FindFirstChild("SK_Chain")
	if src then
		local top, runs = d.pos + Vector3.new(0, 2.1, 0), {}
		for i = 1, 6 do
			local a = (i / 6) * math.pi * 2 + 0.3
			local out = d.pos + Vector3.new(math.cos(a) * rad * 1.1, 0.15, math.sin(a) * rad * 1.1)
			local len = (out - top).Magnitude
			local n = math.max(1, math.round(len / 5))
			local segs = {}
			for _ = 1, n do
				local c = src:Clone()
				c:ScaleTo(len / n / 6)
				c.Parent = localFx
				table.insert(segs, c)
			end
			table.insert(runs, { out = out, segs = segs, n = n, w = i * 1.7 })
		end
		task.spawn(function()
			local t0 = os.clock()
			while true do
				local e = os.clock() - t0
				if e > 1.6 then break end
				local throw = 1 - (1 - math.clamp(e / 0.2, 0.02, 1)) ^ 3
				local sink = math.clamp((e - 1.1) / 0.5, 0, 1) ^ 2 * 2.6
				for _, run in ipairs(runs) do
					local tip = top:Lerp(run.out, throw) + Vector3.new(0, math.sin((1 - throw) * math.pi) * 2.2 - sink, 0)
					local from = top - Vector3.new(0, sink, 0)
					local quiver = math.sin(e * 62 + run.w) * 0.22 * math.exp(-e * 5)
					local prev = from
					for k, c in ipairs(run.segs) do
						local p = from:Lerp(tip, k / run.n) + Vector3.new(0, k < run.n and quiver - 0.12 or 0, 0)
						if (p - prev).Magnitude > 0.05 then c:PivotTo(CFrame.lookAt(prev, p)) end
						prev = p
					end
				end
				RunService.RenderStepped:Wait()
			end
			for _, run in ipairs(runs) do for _, c in ipairs(run.segs) do c:Destroy() end end
		end)
	end
]==] },
		{ 'spellId == "Gashadokuro" or spellId == "Susanoo")', 'spellId == "Gashadokuro" or spellId == "Susanoo" or spellId == "Suzaku" or spellId == "Bonsho")' },
		{ 'spellId == "Oboroguruma")', 'spellId == "Oboroguruma" or spellId == "Tengu")' },
		{ 'or isMythic and "\\u{2605}  FORBIDDEN ONMYO RITE  \\u{2605}" or "COVERT ONMYO ART"', 'or isMythic and (sp.element == "FORBIDDEN" and "\\u{2605}  FORBIDDEN ONMYO RITE  \\u{2605}" or "\\u{2605}  MYTHIC ONMYO RITE  \\u{2605}") or "COVERT ONMYO ART"' },
		{ "\tif not isUnknown then pillar(footPos,", "\tif not isUnknown and not S.YOKAI[spellId] then pillar(footPos," },
		{ "\t\tF.attach({ FX = FX, FxK = FxK, S = S, Assets = Assets, sound = sound, shake = shake })\n", [==[
		local api = { FX = FX, FxK = FxK, S = S, Assets = Assets, sound = sound, shake = shake }
		-- the yokai and sacred beasts (Dec 22 2026) come first: they add their models to the warm-up list
		local ym = Modules:FindFirstChild("SpellYokaiFx")
		local yok, Y = pcall(function() return ym and require(ym) end)
		if yok and Y then Y.attach(api, F.lib) else warn("[SpellClient] SpellYokaiFx: " .. tostring(Y)) end
		F.attach(api)
]==] },
	} },
	{ "ReplicatedStorage.HorrorGame.Modules.SpellData", {
		{ from = "S.CARD_IMAGES = {\n", to = "\tHyakki      = \"rbxassetid://", put = [==[
S.CARD_IMAGES = { -- drawn from the game's own models: Tools\build_all_cards.py (Dec 22 2026)
	Kitsunebi   = "rbxassetid://102228606581955",
	Onibi       = "rbxassetid://70666092643049",
	Kagutsuchi  = "rbxassetid://139059670775977",
	Ibara       = "rbxassetid://101747996099426",
	Kodama      = "rbxassetid://78061394633493",
	Kekkai      = "rbxassetid://104360122522815",
	Ishigaki    = "rbxassetid://139760970695928",
	Iwanami     = "rbxassetid://111297694840525",
	Kiri        = "rbxassetid://87128194179207",
	Hisame      = "rbxassetid://117789480002372",
	Suikyo      = "rbxassetid://99445901647768",
	Mizuchi     = "rbxassetid://84451571820893",
	Yaiba       = "rbxassetid://92952990503240",
	Inazuma     = "rbxassetid://90379153847504",
	Kanashibari = "rbxassetid://128215657725412",
	Futsunushi  = "rbxassetid://74897255915962",
	YomiBaku    = "rbxassetid://97482189361770",
	Shikigami   = "rbxassetid://103886905965290",
	Amaterasu   = "rbxassetid://108486744947078",
	Tsukuyomi   = "rbxassetid://127056574066600",
	Tengu       = "rbxassetid://127898255061461",
	Bonsho      = "rbxassetid://137941814810684",
	Tsuchigumo  = "rbxassetid://109886212378909",
	Suzaku      = "rbxassetid://82294968924407",
	Kuchisake   = "rbxassetid://140620448761662",
]==] },
		{ "S.GUN = { name", "S.YOKAI = { Tengu = true, Bonsho = true, Tsuchigumo = true, Suzaku = true, Kuchisake = true } -- SpellYokai / SpellYokaiFx draw these\nS.GUN = { name" },
	} },
	{ "ReplicatedStorage.HorrorGame.Modules.SpellDemoViewport", {
		{ "\tposeOf.Gashadokuro = g\n", [==[
	poseOf.Gashadokuro = g
	-- yokai and sacred beasts
	poseOf.Tengu = { Mask = { R * CF(0, 5.4, -1.0) * CFrame.Angles(rad(-4), 0, 0) }, Fan = { R * CF(0, 6.2, 2.0) * CFrame.Angles(rad(6), 0, rad(-14)) } }
	poseOf.Bonsho = { Bell = { R * CFrame.Angles(0, math.pi, 0) }, Striker = { R * CF(0, 1.82, 7.9) } }
	poseOf.Suzaku = { Body = { R * CFrame.Angles(rad(14), 0, 0) }, WingR = { R * CFrame.Angles(rad(14), 0, 0) * CF(0.75, 0.42, -0.65) * CFrame.Angles(0, 0, rad(30)) },
		WingL = { R * CFrame.Angles(rad(14), 0, 0) * CF(-0.75, 0.42, -0.65) * CFrame.Angles(0, 0, rad(-30)) }, Tail = { R * CFrame.Angles(rad(14), 0, 0) * CF(0, 0.05, 1.55) * CFrame.Angles(rad(8), 0, 0) } }
	poseOf.Kuchisake = { Face = { R * CF(0, 8.6, -0.4) * CFrame.Angles(rad(-4), 0, rad(9)) * CFrame.new(0, 0, 0) },
		BladeR = { R * CF(0, 0.4, 1.4) * CFrame.Angles(0, 0, rad(-24)) }, BladeL = { R * CF(0, 0.4, 1.15) * CFrame.Angles(0, 0, rad(24)) } }
	local fan = {}
	for i = -2, 2 do fan[i + 3] = R * CFrame.Angles(rad(68), 0, 0) * CFrame.Angles(0, rad(-19 * i), 0) * CF(0, 0, -3.6) end
	poseOf.Yaiba = { Kunai = fan }
	do -- the spider stands on eight bent legs (same joints as SpellYokaiFx)
		local b = CF(0, 2.3, 0.4) * CFrame.Angles(rad(-5), 0, 0)
		local skull = b * CF(0, 1.45, -2.35) * CFrame.Angles(rad(8), 0, 0)
		local sp = { Body = { R * b * CF(0, -0.55, 0) }, Skull = { R * skull }, Jaw = { R * skull * CFrame.Angles(rad(-20), 0, 0) }, LegUpper = {}, LegLower = {} }
		for k, q in ipairs({ { 26, 7.6 }, { 58, 7.4 }, { 104, 7.2 }, { 146, 7.9 } }) do
			for side = -1, 1, 2 do
				local a, r = rad(q[1]), q[2]
				local joint = (b * CF(side * 1.02, 1.05, -1.25 + (k - 1) * 0.55)).Position
				local tip = Vector3.new(side * math.sin(a) * r, 0.05, -math.cos(a) * r)
				local d = tip - joint
				local L1, L2, dist, dir = 4.6, 6.45, math.min(d.Magnitude, 11), d.Unit
				local along = (L1 * L1 - L2 * L2 + dist * dist) / (2 * dist)
				local pole = Vector3.yAxis - dir * dir.Y
				local knee = joint + dir * along + pole.Unit * math.sqrt(math.max(0, L1 * L1 - along * along))
				table.insert(sp.LegUpper, R * CFrame.lookAt(joint, knee))
				table.insert(sp.LegLower, R * CFrame.lookAt(knee, joint + dir * dist, Vector3.new(knee.X, 0, knee.Z).Unit))
			end
		end
		poseOf.Tsuchigumo = sp
	end
]==] },
		{ 'Kitsunebi   = { asset = "SK_Ofuda", ', 'Kitsunebi   = { asset = "SK_Kitsunebi", ' },
		{ 'Kagutsuchi  = { asset = "SK_Ofuda",       anim = "breath",    pitch = 18, dist = 1.20, yOff = 0.0 },', 'Kagutsuchi  = { asset = "SK_Kagutsuchi",  anim = "float",     pitch = 8,  dist = 1.12, yOff = 0.0 },' },
		{ 'Yaiba       = { asset = "SK_Yaiba",       anim = "volley",    pitch = 18, dist = 1.22, yOff = 0.0 },', 'Yaiba       = { asset = "SK_Yaiba",       anim = "volley",    pitch = 10, dist = 1.16, yOff = 0.0, pose = poseOf.Yaiba },' },
		{ '\tHyakki      = { asset = "SK_Hyakki",', [==[
	Tengu       = { asset = "SK_Tengu",       anim = "float",     pitch = 4,  dist = 1.10, yOff = 0.0,  pose = poseOf.Tengu },
	Bonsho      = { asset = "SK_Bonsho",      anim = "plunge",    pitch = 8,  dist = 1.10, yOff = 0.0,  pose = poseOf.Bonsho },
	Tsuchigumo  = { asset = "SK_Tsuchigumo",  anim = "erupt",     pitch = 14, dist = 1.06, yOff = 0.0,  pose = poseOf.Tsuchigumo },
	Suzaku      = { asset = "SK_Suzaku",      anim = "glide",     pitch = 12, dist = 1.06, yOff = 0.0,  pose = poseOf.Suzaku },
	Kuchisake   = { asset = "SK_Kuchisake",   anim = "pulse",     pitch = 2,  dist = 1.10, yOff = 0.0,  pose = poseOf.Kuchisake },
	Hyakki      = { asset = "SK_Hyakki",]==] },
		{ from = "\t\t\t-- Kitsunebi: blazing foxfire core orb", to = '\t\telseif cfg.anim == "ward" then\n', put = [==[
			-- Kitsunebi: the fox mask with two ofuda circling it
			local mask = prepareClone(src)
			mask:PivotTo(CFrame.new(0, 2.6, 0) * CFrame.Angles(0, math.pi, 0))
			mask.Parent = hero
			local ofudaSrc = SpellAssets:FindFirstChild("SK_Ofuda")
			for k = 1, ofudaSrc and 2 or 0 do
				local ofuda = prepareClone(ofudaSrc)
				ofuda.Name = "OrbitOfuda" .. k
				ofuda:PivotTo(CFrame.new(k == 1 and 2.3 or -2.3, 2.2, 0))
				ofuda.Parent = hero
				table.insert(self.animParts, { kind = "orbit", model = ofuda, phase = (k - 1) * math.pi, radius = 2.3, y = 2.2 })
			end
			hero.Parent = world
]==] },
		{ "\t\t\tcl:PivotTo(CFrame.identity)\n", "\t\t\tcl:PivotTo(cfg.pose and CFrame.identity or CFrame.Angles(0, math.pi, 0)) -- the models face -Z, the camera looks from +Z\n" },
		{ "\t\t\tMaterial = Enum.Material.Neon, Color = col, Transparency = 0.78,\n", "\t\t\tMaterial = Enum.Material.SmoothPlastic, Color = col, Transparency = 0.78,\n" },
	} },
}
