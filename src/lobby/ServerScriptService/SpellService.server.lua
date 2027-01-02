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
local Kit = require(Modules:WaitForChild("SpellFxKit")) -- flipbook fire / smoke / embers + building hits (Dec 19 2026)
-- the ward, plus the Sanctuary's sparring ring (BoxingService): there spells are practice -
-- only inside Lobby.Ring.RingZone (player attribute InRing), aimed inside the ring, no Kegare spent
local IN_LOBBY = PlaceConfig.isLobby()
if not PlaceConfig.isMatch() and not IN_LOBBY then return end
local ringZone = nil
local function getRingZone()
	if ringZone and ringZone.Parent then return ringZone end
	local lobby = workspace:FindFirstChild("Lobby")
	local ring = lobby and lobby:FindFirstChild("Ring")
	ringZone = ring and ring:FindFirstChild("RingZone")
	return ringZone
end
local pvpZone = nil
local function getPvPZone()
	if pvpZone and pvpZone.Parent then return pvpZone end
	local lobby = workspace:FindFirstChild("Lobby")
	local arena = lobby and lobby:FindFirstChild("PvPArena")
	pvpZone = arena and arena:FindFirstChild("ArenaZone")
	return pvpZone
end

local S = require(Modules:WaitForChild("SpellData"))
local okCos, CosmeticCatalog = pcall(require, Modules:WaitForChild("CosmeticCatalog", 5))
local ServerInventory = require(Modules:WaitForChild("ServerInventory"))
local Assets = HG:WaitForChild("SpellAssets")
local hooks = ServerStorage:WaitForChild("GameHooks")
local gameHint = Remotes:FindFirstChild("GameHint")
local IS_STUDIO = RunService:IsStudio()
local EnemyBrain = require(Modules:WaitForChild("EnemyBrain"))
local function hook(name)
	local h = hooks:FindFirstChild(name)
	if not h then
		h = Instance.new("BindableEvent")
		h.Name = name
		h.Parent = hooks
	end
	return h
end
local spellShot = hook("SpellShot") -- WeaponServer: a bullet hit a SpellShootable part
local comboSeen = hook("ComboSeen") -- WardSecretsService remembers which combos a player has found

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

-- Resolve player's equipped Spell Skin (VFX palette + SFX pack) and apply glowing accents to 3D spell models
local function attachSpellSkinToStats(player, id, st)
	if not st then return st end
	st.spellId = id
	st.color2 = st.color
	st.coreColor = Color3.fromRGB(245, 248, 255)
	st.skinId = nil
	st.style = nil
	st.sfx = nil
	if okCos and CosmeticCatalog and CosmeticCatalog.resolveSpellSkin then
		local sk = CosmeticCatalog.resolveSpellSkin(player, id)
		if sk then
			st.color = sk.primary or st.color
			st.color2 = sk.secondary or st.color
			st.coreColor = sk.core or st.coreColor
			st.skinId = sk.id
			st.style = sk.style
			st.sfx = sk.soundPack
		end
	end
	return st
end

local function fxPack(sp, extra)
	local t = extra or {}
	if sp then
		if t.color == nil then t.color = sp.color end
		if t.color2 == nil then t.color2 = sp.color2 or sp.color end
		if t.coreColor == nil then t.coreColor = sp.coreColor end
		if t.skinId == nil then t.skinId = sp.skinId end
		if t.style == nil then t.style = sp.style end
		if t.sfx == nil then t.sfx = sp.sfx end
		if t.id == nil then t.id = sp.spellId end
	end
	return t
end

local function styleSpellModel(model, sp, rate)
	if not model or not sp then return end
	local col = sp.color
	local col2 = sp.color2 or col
	local host = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if sp.skinId then
		local isDark = sp.style == "obsidian" or sp.style == "eclipse" or sp.style == "blood" or sp.style == "hellfire"
		for _, p in ipairs(model:GetDescendants()) do
			if p:IsA("BasePart") then
				local sa = p:FindFirstChildOfClass("SurfaceAppearance")
				local ln = p.Name:lower()
				local hasEmissive = sa ~= nil and tostring(sa.EmissiveMaskContent.Uri or "") ~= ""
				local isGlow = hasEmissive or ln:find("glow") or ln:find("core") or ln:find("eye") or ln:find("corona") or ln:find("flame") or ln:find("mist") or ln:find("lightning") or ln:find("rune") or ln:find("vein") or ln:find("fissure") or ln:find("spirit")
				if sa then
					if isGlow then
						sa.EmissiveTint = col
						sa.Color = Color3.new(1, 1, 1):Lerp(col, 0.72)
					else
						sa.Color = Color3.new(1, 1, 1):Lerp(isDark and col2 or col, isDark and 0.45 or 0.28)
					end
				elseif isGlow then
					p.Color = col
				else
					p.Color = p.Color:Lerp(isDark and col2 or col, isDark and 0.55 or 0.35)
				end
			end
		end
	end
	if host then
		if not host:FindFirstChild("SpellSkinLight") then
			local pl = Instance.new("PointLight")
			pl.Name = "SpellSkinLight"
			pl.Color = col
			pl.Range = sp.skinId and 10 or 7
			pl.Brightness = sp.skinId and 0.85 or 0.55
			pl.Parent = host
		end
		if rate and rate > 0 and not host:FindFirstChild("SpellSkinAura") then
			local pe = Instance.new("ParticleEmitter")
			pe.Name = "SpellSkinAura"
			pe.Texture = (sp.style == "sakura" or sp.style == "celestial" or sp.style == "autumn" or sp.style == "imperial" or sp.style == "solarnova")
				and "rbxasset://textures/particles/sparkles_main.dds" or "rbxasset://textures/particles/fire_main.dds"
			pe.Color = ColorSequence.new(sp.coreColor or Color3.new(1, 1, 1), col)
			pe.LightEmission = 0.65
			pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.38), NumberSequenceKeypoint.new(1, 0.05) })
			pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
			pe.Lifetime = NumberRange.new(0.4, 0.8)
			pe.Rate = math.max(2, math.floor(rate * (sp.skinId and 0.45 or 0.35)))
			pe.Speed = NumberRange.new(0.8, 2.2)
			pe.SpreadAngle = Vector2.new(50, 50)
			pe.Acceleration = Vector3.new(0, 1.6, 0)
			pe.Parent = host
		end
	end
end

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
		if (hit.Instance.Transparency < 0.9 or hit.Instance.Name == "Collider") then return hit.Position end
		table.insert(ex, hit.Instance)
	end
	return nil
end
local function enemies()
	local list = {}
	local f = workspace:FindFirstChild("Enemies")
	if f then
		for _, e in ipairs(f:GetChildren()) do
			local h = e:FindFirstChildOfClass("Humanoid")
			local r = e:FindFirstChild("HumanoidRootPart")
			if h and r and h.Health > 0 and not e:GetAttribute("Spar") then table.insert(list, { e, h, r }) end
		end
	end
	if IN_LOBBY then
		for _, pl in ipairs(Players:GetPlayers()) do
			if pl:GetAttribute("InPvP") == true and pl.Character then
				local h = pl.Character:FindFirstChildOfClass("Humanoid")
				local r = pl.Character:FindFirstChild("HumanoidRootPart")
				if h and r and h.Health > 0 then table.insert(list, { pl.Character, h, r }) end
			end
		end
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
	local vp = Players:GetPlayerFromCharacter(e)
	if vp then
		if vp == player then return end
		if IN_LOBBY and player and player:GetAttribute("InPvP") == true and _G.TLN_PvPDamage then
			_G.TLN_PvPDamage(player, e, amount, "Onmyo Spell", from, false, "spell")
		end
		return
	end
	if IN_LOBBY and e:GetAttribute("PvPBot") == true and player and player:GetAttribute("InPvP") == true and _G.TLN_PvPDamage then
		_G.TLN_PvPDamage(player, e, amount, "Onmyo Spell", from, false, "spell")
		return
	end
	e:SetAttribute("LastHitBy", player.UserId)
	local p = bodyPos(e) or from
	local d = Vector3.new(p.X - from.X, 0, p.Z - from.Z)
	d = d.Magnitude > 0.05 and d.Unit or Vector3.new(0, 0, 1)
	e:SetAttribute("LastHitDirX", d.X)
	e:SetAttribute("LastHitDirY", 0.15)
	e:SetAttribute("LastHitDirZ", d.Z)
	e:SetAttribute("LastShotRagdollForce", force or 18)
	e:SetAttribute("LastHitZone", "Torso")
	h:TakeDamage(amount * (_G.TLN_RoleMult and _G.TLN_RoleMult(player, "spell") or 1)) -- Devil Cleanser (RosterService)
end

local burning = {} -- model -> { untilT, dps, player, fx = {...} }
local function ignite(e, player, dps, dur, color)
	local vp = Players:GetPlayerFromCharacter(e)
	if vp then
		if vp == player or not (IN_LOBBY and _G.TLN_PvPCanHit and _G.TLN_PvPCanHit(player, e, "spell")) then return end
		dur = math.min(dur or 3, 3.0)
	end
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
	local pe = Kit.fire(tp, color, 2, 24, { Name = "SpellBurn", Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume })
	local sm = Kit.smoke(tp, Color3.fromRGB(40, 36, 34), 2, 4, { Name = "SpellBurnSmoke" })
	local pl = Instance.new("PointLight")
	pl.Name = "SpellBurnLight"
	pl.Color = color
	pl.Range = 10
	pl.Brightness = 1.4
	pl.Parent = tp
	burning[e] = { untilT = now() + dur, dps = dps, player = player, fx = { pe, pl, sm } }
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
local function knock(e, player, force)
	local b = EnemyBrain.getByModel(e)
	if b and b.knockDown then pcall(b.knockDown, b, player, 0, force) end
end

---------------------------------------------------------------------------- zones
local groundFires = {} -- { pos, radius, untilT, player, color, part }
local vineZones = {} -- { pos, radius, untilT, player, models = { {m, s} }, burnt }
local wards = {} -- { pos, radius, untilT, model, dome, touched = {}, flame, sanct }
local walls = {} -- { cf, size, untilT, model, collider, player, molten, shattered }
local lures = {} -- { pos, untilT, model, player, sp, lantern, sanct }
local wisps = {} -- { m, root, ap, untilT, hits, sp, player, target, nextHit, home }
local mistZones = {} -- { pos, radius, untilT, model, player, sp, scalded }
local mirrorZones = {} -- { pos, radius, untilT, model, player, sp, nextPulse }
local chainZones = {} -- { pos, radius, untilT, model, player, sp, struck }
local fallenSwords = {} -- { pos, radius, untilT, model, player, molten }
local crows = {} -- { m, pos, untilT, hits, sp, player, nextHit, fiery, vel }
local tsukuyomiZones = {} -- { pos, radius, untilT, model, player, sp, slashesLeft, nextSlash, frozen }

local function soak(e, dur)
	local untilT = now() + (dur or 6)
	if untilT > (e:GetAttribute("SoakedUntil") or 0) then e:SetAttribute("SoakedUntil", untilT) end
end
local function isSoaked(e)
	return (e:GetAttribute("SoakedUntil") or 0) > now()
end
local function chill(e, h, dur, slowPct)
	soak(e, dur or 5)
	local untilT = now() + (dur or 4)
	if untilT > (e:GetAttribute("ChilledUntil") or 0) then e:SetAttribute("ChilledUntil", untilT) end
	if h and h.Health > 0 then
		if e:GetAttribute("_OrigWS") == nil then e:SetAttribute("_OrigWS", h.WalkSpeed) end
		local base = tonumber(e:GetAttribute("_OrigWS")) or h.WalkSpeed
		local want = math.max(3, base * (1 - (slowPct or 45) / 100))
		if h.WalkSpeed > want then h.WalkSpeed = want end
	end
end
local function distToWall(w, pos)
	local p = w.cf:PointToObjectSpace(pos)
	local h = w.size / 2
	return Vector3.new(math.max(math.abs(p.X) - h.X, 0), math.max(math.abs(p.Y) - h.Y, 0), math.max(math.abs(p.Z) - h.Z, 0)).Magnitude
end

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
	Kit.fire(part, color, math.clamp(radius * 0.45, 1.4, 3.4), math.floor(math.clamp(radius * radius * 0.8, 10, 70)), { Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume })
	Kit.smoke(part, Color3.fromRGB(44, 40, 38), math.clamp(radius * 0.7, 2, 6), math.clamp(radius * 0.5, 2, 8), { Shape = Enum.ParticleEmitterShape.Box })
	Kit.embers(part, color, math.clamp(radius * 2, 4, 20), { Shape = Enum.ParticleEmitterShape.Box })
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

local function comboBanner(player, key, pos, a, b)
	local c = S.COMBOS[key]
	if not c then return end
	fx:FireAllClients("combo", { caster = player, key = key, name = c.name, a = a or c.a, b = b or c.b, color = c.color, pos = pos })
	comboSeen:Fire(player, key)
end
local function fireEmitter(parent, color, rate, shape)
	return Kit.fire(parent, color, 1.8, rate or 30, shape and { Shape = shape, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface } or nil)
end

local function wildfire(player, z, src)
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
				Kit.fire(p, fire, 1.4, 18, { Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface })
				Kit.smoke(p, Color3.fromRGB(40, 36, 34), 2, 3)
				local sa = p:FindFirstChildOfClass("SurfaceAppearance")
				if sa then sa.Color = Color3.fromRGB(70, 56, 50) end
				p.Color = Color3.fromRGB(30, 22, 18)
			end
		end
	end
	z.untilT = math.min(z.untilT, now() + 1.8)
	comboBanner(player, "Wildfire", z.pos, "Ibara", src)
end

-- fire makes earth: the wall runs molten
local function magma(player, w, src)
	if w.molten or w.shattered then return end
	w.molten = true
	w.player = player
	w.untilT += 2
	for _, p in ipairs(w.model:GetChildren()) do
		if p:IsA("BasePart") then
			local sa = p:FindFirstChildOfClass("SurfaceAppearance")
			if sa then
				sa.Color = p.Name:find("Moss") and Color3.fromRGB(60, 40, 30) or Color3.fromRGB(255, 150, 110)
			else
				p.Material = Enum.Material.Basalt
				p.Color = Color3.fromRGB(70, 34, 22)
			end
			if p.Size.Magnitude > 4 then Kit.embers(p, Color3.fromRGB(255, 110, 40), 6, { Shape = Enum.ParticleEmitterShape.Box }) end
		end
	end
	if w.collider and w.collider.Parent then
		fireEmitter(w.collider, Color3.fromRGB(255, 90, 30), 60, Enum.ParticleEmitterShape.Box)
		local pl = Instance.new("PointLight")
		pl.Color = Color3.fromRGB(255, 110, 40)
		pl.Range = 22
		pl.Brightness = 2.5
		pl.Parent = w.collider
	end
	comboBanner(player, "Magma", w.cf.Position, "Ishigaki", src)
end

-- the rope burns
local function sacredFlame(player, w, src)
	if w.flame then return end
	w.flame = true
	for _, p in ipairs(w.model:GetDescendants()) do
		if p:IsA("BasePart") and p.Name:find("Rope") then
			local sa = p:FindFirstChildOfClass("SurfaceAppearance")
			if sa then sa.Color = Color3.fromRGB(150, 96, 70) else p.Color = Color3.fromRGB(70, 44, 30) end
			Kit.fire(p, Color3.fromRGB(255, 160, 70), 1.4, 26, { Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface })
		end
	end
	if w.dome.Parent then fireEmitter(w.dome, Color3.fromRGB(255, 170, 70), 90, Enum.ParticleEmitterShape.Sphere) end
	comboBanner(player, "SacredFlame", w.pos, "Kekkai", src)
end

-- the spirit carries the flame
local function lantern(player, l, src)
	if l.lantern then return end
	l.lantern = true
	local holder = l.model:FindFirstChildWhichIsA("BasePart")
	if holder then
		fireEmitter(holder, S.SPELLS.Onibi.color, 40, Enum.ParticleEmitterShape.Box)
		local pl = Instance.new("PointLight")
		pl.Color = S.SPELLS.Onibi.color
		pl.Range = 16
		pl.Brightness = 2
		pl.Parent = holder
	end
	comboBanner(player, "Lantern", l.pos, "Kodama", src)
end

-- Kodama inside a Kekkai
local function sanctuary(player, w, l)
	if w.sanct or l.sanct then return end
	w.sanct, l.sanct = true, true
	w.untilT += 3
	l.untilT = math.max(l.untilT, w.untilT)
	comboBanner(player, "Sanctuary", w.pos)
end

-- any fire touching a spell zone
local function fireTouch(player, src, pos, r)
	local t = now()
	for _, z in ipairs(vineZones) do
		if z.untilT > t and not z.burnt and flat(z.pos, pos) <= z.radius + r and math.abs(pos.Y - z.pos.Y) < 9 then wildfire(player, z, src) end
	end
	for _, w in ipairs(walls) do
		if w.untilT > t and not w.molten and not w.shattered and distToWall(w, pos) <= r + 1 then magma(player, w, src) end
	end
	for _, w in ipairs(wards) do
		if w.untilT > t and not w.flame and flat(w.pos, pos) <= w.radius + r * 0.5 and math.abs(pos.Y - w.pos.Y) < 10 then sacredFlame(player, w, src) end
	end
	for _, l in ipairs(lures) do
		if l.untilT > t and not l.lantern and (l.pos - pos).Magnitude <= r + 4 then lantern(player, l, src) end
	end
	-- NEW COMBOS: Scald (Water + Fire), MoltenSteel (Futsunushi + Fire), CursedFlock (Shikigami + Fire)
	for _, mz in ipairs(mistZones) do
		if mz.untilT > t and not mz.scalded and flat(mz.pos, pos) <= mz.radius + r then
			mz.scalded = true
			local c = S.COMBOS.Scald
			for _, e in ipairs(enemies()) do
				if flat(e[3].Position, mz.pos) <= mz.radius + 2 then
					hurt(e[1], e[2], c.bonus, player, mz.pos, 24)
				end
			end
			fx:FireAllClients("burst", { pos = mz.pos + Vector3.new(0, 2, 0), radius = mz.radius, color = c.color })
			comboBanner(player, "Scald", mz.pos, "Kiri", src)
		end
	end
	for _, sw in ipairs(fallenSwords) do
		if sw.untilT > t and not sw.molten and flat(sw.pos, pos) <= sw.radius + r then
			sw.molten = true
			local c = S.COMBOS.MoltenSteel
			for _, e in ipairs(enemies()) do
				if flat(e[3].Position, sw.pos) <= sw.radius + 4 then
					hurt(e[1], e[2], c.bonus, player, sw.pos, 32)
					ignite(e[1], player, 12, 5, c.color)
				end
			end
			addGroundFire(sw.pos, sw.radius * 0.85, 5, player, c.color)
			fx:FireAllClients("burst", { pos = sw.pos + Vector3.new(0, 2, 0), radius = sw.radius + 3, color = c.color })
			comboBanner(player, "MoltenSteel", sw.pos, "Futsunushi", src)
		end
	end
	for _, cr in ipairs(crows) do
		if cr.untilT > t and not cr.fiery and (cr.pos - pos).Magnitude <= r + 8 then
			cr.fiery = true
			comboBanner(player, "CursedFlock", cr.pos, "Shikigami", src)
		end
	end
	local scaldedAny = false
	for _, e in ipairs(enemies()) do
		if isSoaked(e[1]) and flat(e[3].Position, pos) <= r + 2 then
			e[1]:SetAttribute("SoakedUntil", nil)
			hurt(e[1], e[2], S.COMBOS.Scald.bonus, player, pos, 20)
			if not scaldedAny then
				scaldedAny = true
				comboBanner(player, "Scald", e[3].Position, "Mizuchi", src)
			end
		end
	end
end

-- stone spikes rising out of the ground
local function spike(pos, sc, life)
	local m = Assets.SK_Iwanami:Clone()
	local base = CFrame.new(pos) * CFrame.Angles(0, math.random() * math.pi * 2, 0)
	m:ScaleTo(sc)
	m:PivotTo(base * CFrame.new(0, -4.2 * sc, 0))
	m.Parent = fxFolder
	task.spawn(function()
		for k = 1, 4 do
			if not m.Parent then return end
			m:PivotTo(base * CFrame.new(0, -4.2 * sc * (1 - k / 4), 0))
			task.wait(0.03)
		end
		task.wait(life or 1.2)
		for k = 1, 6 do
			if not m.Parent then return end
			m:PivotTo(base * CFrame.new(0, -4.2 * sc * k / 6, 0))
			task.wait(0.05)
		end
		m:Destroy()
	end)
end

-- the spike wave meets your wall: it blows apart
local function landslide(player, w)
	if w.shattered then return end
	w.shattered = true
	w.untilT = 0
	local c = w.cf.Position
	for _, t in ipairs(enemies()) do
		local d = ((bodyPos(t[1]) or t[3].Position) - c).Magnitude
		if d <= 16 then
			hurt(t[1], t[2], 60 * (1 - 0.4 * d / 16), player, c, 45)
			knock(t[1], player, 40)
		end
	end
	if w.model.Parent then w.model:Destroy() end
	if w.collider and w.collider.Parent then w.collider:Destroy() end
	fx:FireAllClients("landslide", { pos = c, cf = w.cf, size = w.size })
	Kit.serverBlast(c, 16, 300, player)
	noise(c, 110)
	comboBanner(player, "Landslide", c)
end

-- secret: shoot your Onibi
local function ghostRound(shooter, w)
	if w.popped then return end
	w.popped = true
	local pos = w.root.Position
	local c = S.COMBOS.GhostRound
	for _, t in ipairs(enemies()) do
		local d = ((bodyPos(t[1]) or t[3].Position) - pos).Magnitude
		if d <= 12 then
			hurt(t[1], t[2], 70 * (1 - 0.4 * d / 12), shooter, pos, 45)
			if t[2].Health > 0 then
				ignite(t[1], shooter, 12, 5, c.color)
				knock(t[1], shooter, 26)
			end
		end
	end
	addGroundFire(groundAt(pos) or pos, 7, 4, shooter, S.SPELLS.Onibi.color)
	fireTouch(shooter, "Onibi", pos, 8)
	fx:FireAllClients("burst", { pos = pos, radius = 12, color = c.color })
	noise(pos, 110)
	comboBanner(shooter, "GhostRound", pos, "Onibi", "GUN")
	w.untilT = 0
end
spellShot.Event:Connect(function(player, part, pos)
	if typeof(part) ~= "Instance" then return end
	for _, w in ipairs(wisps) do
		if not w.popped and w.m.Parent and (part == w.root or part:IsDescendantOf(w.m)) then
			ghostRound(player, w)
			return
		end
	end
end)

---------------------------------------------------------------------------- spells
local SPELL = {}

SPELL.Kitsunebi = function(player, char, aimPos, sp)
	sp = sp or S.stats("Kitsunebi", 1)
	local origin, at, ground = aimImpact(char, aimPos, sp.range)
	local travel = math.clamp((at - origin).Magnitude / sp.speed, 0.08, 1.4)
	fx:FireAllClients("orb", fxPack(sp, { caster = player, from = origin, to = at, t = travel }))
	task.delay(travel, function()
		for _, t in ipairs(enemies()) do
			local d = ((bodyPos(t[1]) or t[3].Position) - at).Magnitude
			if d <= sp.radius then
				hurt(t[1], t[2], sp.damage * (1 - 0.5 * d / sp.radius), player, at, 34)
				ignite(t[1], player, sp.burnDps, sp.burnTime, sp.color)
			end
		end
		addGroundFire(ground, sp.radius * 0.7, sp.groundTime, player, sp.color)
		fx:FireAllClients("burst", fxPack(sp, { pos = at, radius = sp.radius }))
		noise(at)
		fireTouch(player, "Kitsunebi", at, sp.radius)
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
		styleSpellModel(m, sp, 6)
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
	fx:FireAllClients("vines", fxPack(sp, { pos = ground, radius = sp.radius }))
	noise(ground)
end

SPELL.Kekkai = function(player, char, _, sp)
	sp = sp or S.stats("Kekkai", 1)
	local root = char:FindFirstChild("HumanoidRootPart")
	local g = groundAt(root.Position) or (root.Position - Vector3.new(0, 3, 0))
	local m = Assets.SK_Shimenawa:Clone()
	m:PivotTo(CFrame.new(g))
	m:ScaleTo(sp.radius / 8)
	styleSpellModel(m, sp, 10)
	m.Parent = fxFolder
	local dome = Instance.new("Part")
	dome.Name = "KekkaiDome"
	dome.Shape = Enum.PartType.Ball
	dome.Size = Vector3.one * sp.radius * 2
	dome.CFrame = CFrame.new(g)
	dome.Material = Enum.Material.ForceField
	dome.Color = sp.color
	dome.Transparency = 0.82 -- a breath of light, not a bubble
	dome.Anchored = true
	dome.CanCollide = false
	dome.CanQuery = false
	dome.CanTouch = false
	dome.CastShadow = false
	dome.Parent = fxFolder
	local pl = Instance.new("PointLight")
	pl.Color = sp.color
	pl.Range = sp.radius * 2
	pl.Brightness = 0.6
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
	local w = { pos = g, radius = sp.radius, untilT = now() + sp.lifetime, model = m, dome = dome, touched = {}, player = player, sp = sp }
	table.insert(wards, w)
	fx:FireAllClients("ward", fxPack(sp, { pos = g, radius = sp.radius, t = sp.lifetime }))
	noise(g, S.NOISE * 0.6)
	for _, l in ipairs(lures) do
		if l.untilT > now() and flat(l.pos, g) <= sp.radius then sanctuary(player, w, l) break end
	end
end

SPELL.Onibi = function(player, char, aimPos, sp)
	sp = sp or S.stats("Onibi", 1)
	local head = char:FindFirstChild("Head")
	local start = head.Position + char.HumanoidRootPart.CFrame.LookVector * 2.5 + Vector3.new(0, 1, 0)
	local _, at = aimImpact(char, aimPos, sp.range)
	local m = Assets.SK_Onibi:Clone()
	m:PivotTo(CFrame.new(start - Vector3.new(0, 0.6, 0)))
	local root = Instance.new("Part")
	root.Name = "WispRoot"
	root.Shape = Enum.PartType.Ball
	root.Size = Vector3.one * 2.6
	root.Transparency = 1
	root.CanCollide = false
	root.CanTouch = false
	root.CanQuery = true -- bullets can hit it (GHOST ROUND)
	root.CFrame = CFrame.new(start)
	root:SetAttribute("SpellShootable", true)
	root.Parent = m
	for _, p in ipairs(m:GetChildren()) do
		if p:IsA("BasePart") and p ~= root then
			local wc = Instance.new("WeldConstraint")
			wc.Part0, wc.Part1 = root, p
			wc.Parent = p
			p.Anchored = false
			p.Massless = true
		end
	end
	m.PrimaryPart = root
	local att = Instance.new("Attachment")
	att.Parent = root
	local ap = Instance.new("AlignPosition")
	ap.Mode = Enum.PositionAlignmentMode.OneAttachment
	ap.Attachment0 = att
	ap.MaxForce = 1e6
	ap.MaxVelocity = sp.speed
	ap.Responsiveness = 30
	ap.Position = at + Vector3.new(0, 3, 0)
	ap.Parent = root
	local ao = Instance.new("AlignOrientation")
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.Attachment0 = att
	ao.MaxTorque = 1e6
	ao.Responsiveness = 20
	ao.CFrame = CFrame.new()
	ao.Parent = root
	fireEmitter(root, sp.color, 45)
	styleSpellModel(m, sp, 14)
	local pl = Instance.new("PointLight")
	pl.Color = sp.color
	pl.Range = 14
	pl.Brightness = 2
	pl.Parent = root
	root.Anchored = false
	m.Parent = fxFolder
	pcall(function() root:SetNetworkOwner(nil) end)
	table.insert(wisps, { m = m, root = root, ap = ap, untilT = now() + sp.life, hits = 0, sp = sp, player = player, nextHit = 0, home = at })
	fx:FireAllClients("wisp", fxPack(sp, { pos = start }))
	noise(start, S.NOISE * 0.7)
end

SPELL.Kodama = function(player, char, aimPos, sp)
	sp = sp or S.stats("Kodama", 1)
	local _, _, ground = aimImpact(char, aimPos, sp.range)
	local root = char:FindFirstChild("HumanoidRootPart")
	local face = Vector3.new(root.Position.X, ground.Y, root.Position.Z)
	local base = CFrame.lookAt(ground, (face - ground).Magnitude > 0.5 and face or ground + Vector3.new(0, 0, -1))
	local m = Assets.SK_Kodama:Clone()
	m:PivotTo(base * CFrame.new(0, -3.6, 0))
	styleSpellModel(m, sp, 16)
	m.Parent = fxFolder
	task.spawn(function()
		for k = 1, 8 do
			if not m.Parent then return end
			m:PivotTo(base * CFrame.new(0, -3.6 * (1 - k / 8), 0))
			task.wait(0.04)
		end
	end)
	local l = { pos = ground, untilT = now() + sp.lifetime, model = m, player = player, sp = sp }
	table.insert(lures, l)
	fx:FireAllClients("kodama", fxPack(sp, { pos = ground, radius = sp.healRadius }))
	noise(ground, S.NOISE * 0.5)
	for _, w in ipairs(wards) do
		if w.untilT > now() and flat(w.pos, ground) <= w.radius then sanctuary(player, w, l) break end
	end
end

local wallTpl
SPELL.Ishigaki = function(player, char, aimPos, sp)
	sp = sp or S.stats("Ishigaki", 1)
	local root = char:FindFirstChild("HumanoidRootPart")
	local _, _, ground = aimImpact(char, aimPos, sp.range)
	local fwd = Vector3.new(ground.X - root.Position.X, 0, ground.Z - root.Position.Z)
	if fwd.Magnitude < 0.5 then fwd = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z) end
	fwd = fwd.Unit
	if flat(ground, root.Position) < 7 then ground = groundAt(root.Position + fwd * 7) or (ground + fwd * 4) end
	local cf = CFrame.lookAt(ground, ground + fwd)
	if not wallTpl then
		local tcf, tsize = Assets.SK_Ishigaki:GetBoundingBox()
		wallTpl = { off = tcf, size = tsize }
	end
	local ccf = cf * wallTpl.off
	local csize = wallTpl.size - Vector3.new(0.3, 0.4, 0.8)
	local m = Assets.SK_Ishigaki:Clone()
	m:PivotTo(cf * CFrame.new(0, -6.8, 0))
	styleSpellModel(m, sp, 10)
	m.Parent = fxFolder
	local w = { cf = ccf, size = csize, untilT = now() + sp.lifetime, model = m, player = player }
	table.insert(walls, w)
	-- anything standing where the wall comes up is thrown clear, to the far side
	for _, t in ipairs(enemies()) do
		if distToWall(w, t[3].Position) <= 1.5 then
			t[1]:PivotTo(t[1]:GetPivot() + fwd * (csize.Z + 3))
		end
	end
	task.spawn(function()
		for k = 1, 8 do
			if not m.Parent then return end
			m:PivotTo(cf * CFrame.new(0, -6.8 * (1 - k / 8), 0))
			task.wait(0.04)
		end
		if w.shattered then return end
		local col = Instance.new("Part")
		col.Name = "IshigakiCollider"
		col.Anchored = true
		col.CanCollide = true
		col.CanQuery = true
		col.CanTouch = false
		col.Transparency = 1
		col.Size = csize
		col.CFrame = ccf
		col.Parent = fxFolder
		w.collider = col
	end)
	fx:FireAllClients("wall", fxPack(sp, { pos = ground, cf = cf }))
	noise(ground, S.NOISE)
end

SPELL.Iwanami = function(player, char, aimPos, sp)
	sp = sp or S.stats("Iwanami", 1)
	local root = char:FindFirstChild("HumanoidRootPart")
	local fwd = Vector3.new(aimPos.X - root.Position.X, 0, aimPos.Z - root.Position.Z)
	if fwd.Magnitude < 0.5 then fwd = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z) end
	fwd = fwd.Unit
	local side = Vector3.new(-fwd.Z, 0, fwd.X)
	local base = groundAt(root.Position) or (root.Position - Vector3.new(0, 3, 0))
	local hitSet, impaled = {}, false
	local function strike(center, radius, mult)
		for _, t in ipairs(enemies()) do
			if not hitSet[t[1]] and flat(t[3].Position, center) <= radius and math.abs(t[3].Position.Y - center.Y) < 7 then
				hitSet[t[1]] = true
				local pinned = (t[1]:GetAttribute("PinnedUntil") or 0) > now()
				local dmg = sp.damage * (mult or 1) * (pinned and 2 or 1)
				if pinned and not impaled then
					impaled = true
					comboBanner(player, "Impale", t[3].Position)
				end
				hurt(t[1], t[2], dmg, player, base, 30)
				if t[2].Health > 0 and not pinned then knock(t[1], player, sp.force) end
			end
		end
	end
	fx:FireAllClients("spikes", fxPack(sp, { pos = base, dir = fwd, length = sp.length }))
	for k = 1, 3 do Kit.serverBlast(base + fwd * (sp.length * k / 3), 7, 140, player) end
	noise(base, S.NOISE)
	-- STONE CIRCLE: cast from inside your Kekkai
	for _, w in ipairs(wards) do
		if w.untilT > now() and flat(w.pos, root.Position) <= w.radius then
			for k = 1, 14 do
				local a = 2 * math.pi * k / 14
				local p = w.pos + Vector3.new(math.cos(a), 0, math.sin(a)) * (w.radius + 1.6)
				spike(groundAt(p) or p, 0.9 + math.random() * 0.3, 1.6)
			end
			for _, t in ipairs(enemies()) do
				local d = flat(t[3].Position, w.pos)
				if not hitSet[t[1]] and d >= w.radius - 1 and d <= w.radius + 6 then
					hitSet[t[1]] = true
					hurt(t[1], t[2], sp.damage * 1.3, player, w.pos, 30)
					if t[2].Health > 0 then knock(t[1], player, sp.force * 1.2) end
				end
			end
			comboBanner(player, "StoneCircle", w.pos)
			break
		end
	end
	-- the wave
	task.spawn(function()
		for row = 1, sp.rows do
			local f = (row - 1) / math.max(1, sp.rows - 1)
			local d = 3 + (sp.length - 3) * f
			local wid = 3 + (sp.width - 3) * f
			local c = base + fwd * d
			c = groundAt(c) or c
			local n = math.max(1, math.floor(wid / 3.2))
			for i = 1, n do
				local o = (n == 1) and 0 or (-wid / 2 + wid * (i - 1) / (n - 1))
				local p = c + side * o
				spike(groundAt(p) or p, 0.65 + 0.35 * f + math.random() * 0.2, 1.1)
			end
			strike(c, wid / 2 + 1.2)
			for _, wl in ipairs(walls) do
				if not wl.shattered and wl.untilT > now() and distToWall(wl, c) <= wid / 2 + 1.5 then landslide(player, wl) end
			end
			task.wait(0.07)
		end
	end)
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
	fx:FireAllClients("charge", fxPack(sp, { caster = player, t = sp.charge }))
	task.delay(sp.charge, function()
		if not char.Parent or not hum or hum.Health <= 0 then channeling[player] = nil player:SetAttribute("SpellChannel", nil) return end
		fx:FireAllClients("beam", fxPack(sp, { caster = player, dir = d, t = sp.duration, length = sp.length, width = sp.width }))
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
			for sx = 0, L, 4 do fireTouch(player, "Kagutsuchi", o + d * sx, 2.5) end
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
							fx:FireAllClients("pyre", fxPack(sp, { pos = p }))
							Kit.serverBlast(p, 6, 90, player)
							if not banner then banner = true comboBanner(player, "Pyre", p) end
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

---------------------------------------------------------------------------- NEW 10 GOGYO & FORBIDDEN SPELLS
SPELL.Kiri = function(player, char, aimPos, sp)
	sp = sp or S.stats("Kiri", 1)
	local _, _, ground = aimImpact(char, aimPos, sp.range)
	local m = Assets:FindFirstChild("SK_Kiri") and Assets.SK_Kiri:Clone()
	if m then
		m:PivotTo(CFrame.new(ground))
		styleSpellModel(m, sp, 14)
		m.Parent = fxFolder
	end
	local mz = { pos = ground, radius = sp.radius, untilT = now() + sp.lifetime, model = m, player = player, sp = sp }
	table.insert(mistZones, mz)
	for _, t in ipairs(enemies()) do
		if flat(t[3].Position, ground) <= sp.radius then
			hurt(t[1], t[2], sp.damage, player, ground, 6)
			chill(t[1], t[2], sp.lifetime, sp.slow)
		end
	end
	fx:FireAllClients("mist", fxPack(sp, { pos = ground, radius = sp.radius, t = sp.lifetime }))
	noise(ground, S.NOISE * 0.5)
end

SPELL.Hisame = function(player, char, aimPos, sp)
	sp = sp or S.stats("Hisame", 1)
	local _, _, ground = aimImpact(char, aimPos, sp.range)
	fx:FireAllClients("hail", fxPack(sp, { pos = ground, radius = sp.radius, t = sp.duration }))
	noise(ground, S.NOISE * 0.8)
	local frozeVines = false
	for _, z in ipairs(vineZones) do
		if z.untilT > now() and flat(z.pos, ground) <= z.radius + sp.radius then
			frozeVines = true
			z.untilT += 2.5
			for _, e in ipairs(enemies()) do
				if flat(e[3].Position, z.pos) <= z.radius + 2 then
					hurt(e[1], e[2], S.COMBOS.Frostbind.bonus, player, z.pos, 22)
					pin(e[1], z.untilT)
				end
			end
			comboBanner(player, "Frostbind", z.pos, "Hisame", "Ibara")
			break
		end
	end
	task.spawn(function()
		local waves = math.max(3, math.floor(sp.duration / 0.55))
		for w = 1, waves do
			local icSrc = Assets:FindFirstChild("SK_Hisame")
			if icSrc then
				for k = 1, 2 do
					local ang = math.random() * math.pi * 2
					local rr = math.random() * sp.radius * 0.85
					local p = ground + Vector3.new(math.cos(ang) * rr, 0, math.sin(ang) * rr)
					local m = icSrc:Clone()
					m:ScaleTo(0.45 + math.random() * 0.25)
					styleSpellModel(m, sp, 0)
					m:PivotTo(CFrame.new(p + Vector3.new(0, 14, 0)) * CFrame.Angles(math.rad(180), ang, 0))
					m.Parent = fxFolder
					task.spawn(function()
						for s = 1, 5 do
							if not m.Parent then return end
							m:PivotTo(CFrame.new(p + Vector3.new(0, 14 * (1 - s / 5), 0)) * CFrame.Angles(math.rad(180), ang, 0))
							task.wait(0.03)
						end
						task.wait(0.5)
						if m.Parent then m:Destroy() end
					end)
				end
			end
			for _, t in ipairs(enemies()) do
				if flat(t[3].Position, ground) <= sp.radius and math.abs(t[3].Position.Y - ground.Y) < 10 then
					hurt(t[1], t[2], sp.damage * 0.55, player, ground, 10)
					chill(t[1], t[2], 3.5, sp.slow)
				end
			end
			task.wait(0.55)
		end
	end)
end

SPELL.Suikyo = function(player, char, aimPos, sp)
	sp = sp or S.stats("Suikyo", 1)
	local _, _, ground = aimImpact(char, aimPos, sp.range)
	local m = Assets:FindFirstChild("SK_Suikyo") and Assets.SK_Suikyo:Clone()
	if m then
		m:PivotTo(CFrame.new(ground + Vector3.new(0, 0.1, 0)))
		styleSpellModel(m, sp, 16)
		m.Parent = fxFolder
	end
	local mz = { pos = ground, radius = sp.radius, untilT = now() + sp.lifetime, model = m, player = player, sp = sp, nextPulse = 0 }
	table.insert(mirrorZones, mz)
	fx:FireAllClients("mirror", fxPack(sp, { pos = ground, radius = sp.radius, t = sp.lifetime }))
	noise(ground, S.NOISE * 0.5)
end

SPELL.Mizuchi = function(player, char, aimPos, sp)
	sp = sp or S.stats("Mizuchi", 1)
	local root = char:FindFirstChild("HumanoidRootPart")
	local fwd = Vector3.new(aimPos.X - root.Position.X, 0, aimPos.Z - root.Position.Z)
	if fwd.Magnitude < 0.5 then fwd = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z) end
	fwd = fwd.Unit
	local start = groundAt(root.Position + fwd * 3) or (root.Position + fwd * 3 - Vector3.new(0, 2.5, 0))
	fx:FireAllClients("cinematic", fxPack(sp, { caster = player, spell = "Mizuchi", duration = 0.72 }))
	local m = Assets:FindFirstChild("SK_Mizuchi") and Assets.SK_Mizuchi:Clone()
	if m then
		m:PivotTo(CFrame.lookAt(start, start + fwd))
		styleSpellModel(m, sp, 26)
		m.Parent = fxFolder
	end
	fx:FireAllClients("serpent", fxPack(sp, { pos = start, dir = fwd, length = sp.length }))
	noise(start, S.NOISE)
	task.spawn(function()
		local hitSet = {}
		local steps = 14
		for s = 1, steps do
			local frac = s / steps
			local p = start + fwd * (sp.length * frac)
			p = groundAt(p) or p
			if m and m.Parent then
				m:PivotTo(CFrame.lookAt(p + Vector3.new(0, math.sin(frac * math.pi) * 1.4, 0), p + fwd * 4))
			end
			for _, t in ipairs(enemies()) do
				if not hitSet[t[1]] and flat(t[3].Position, p) <= sp.width * 0.65 and math.abs(t[3].Position.Y - p.Y) < 8 then
					hitSet[t[1]] = true
					hurt(t[1], t[2], sp.damage, player, start, sp.force)
					chill(t[1], t[2], 5, 35)
					if t[2].Health > 0 then knock(t[1], player, sp.force) end
				end
			end
			task.wait(0.045)
		end
		if m and m.Parent then m:Destroy() end
	end)
end

SPELL.Yaiba = function(player, char, aimPos, sp)
	sp = sp or S.stats("Yaiba", 1)
	local head = char:FindFirstChild("Head")
	local origin = head.Position + char.HumanoidRootPart.CFrame.LookVector * 1.6
	local dir = (aimPos - origin)
	if dir.Magnitude < 1 then dir = char.HumanoidRootPart.CFrame.LookVector end
	dir = dir.Unit
	local count = math.max(3, math.floor(sp.blades or 5))
	local spread = math.rad(28)
	local targets = {}
	local hitCount = {}
	for i = 1, count do
		local frac = count > 1 and ((i - 1) / (count - 1) - 0.5) or 0
		local bDir = (CFrame.lookAt(Vector3.zero, dir) * CFrame.Angles(0, frac * spread, 0)).LookVector
		local dest = origin + bDir * sp.range
		rp.FilterDescendantsInstances = skipList({ workspace:FindFirstChild("Enemies") })
		local wall = workspace:Raycast(origin, bDir * sp.range, rp)
		if wall then dest = wall.Position end
		table.insert(targets, dest)
		local seg = dest - origin
		local L = seg.Magnitude
		local u = L > 0.1 and seg.Unit or bDir
		for _, t in ipairs(enemies()) do
			local bp = bodyPos(t[1])
			if bp then
				local rel = bp - origin
				local along = rel:Dot(u)
				if along > 0 and along < L and (rel - u * along).Magnitude <= 3.0 then
					hitCount[t[1]] = (hitCount[t[1]] or 0) + 1
					local mult = hitCount[t[1]] == 1 and 1.0 or 0.45
					hurt(t[1], t[2], sp.damage * mult, player, origin, 22)
				end
			end
		end
	end
	-- BLADE STORM combo: cast Yaiba from inside Kekkai
	for _, w in ipairs(wards) do
		if w.untilT > now() and flat(w.pos, char.HumanoidRootPart.Position) <= w.radius then
			for _, t in ipairs(enemies()) do
				local d = flat(t[3].Position, w.pos)
				if d <= w.radius + 7 then
					hurt(t[1], t[2], S.COMBOS.BladeStorm.bonus, player, w.pos, 28)
				end
			end
			comboBanner(player, "BladeStorm", w.pos, "Kekkai", "Yaiba")
			break
		end
	end
	fx:FireAllClients("blades", fxPack(sp, { from = origin, targets = targets }))
	noise(origin, S.NOISE * 0.7)
end

SPELL.Inazuma = function(player, char, aimPos, sp)
	sp = sp or S.stats("Inazuma", 1)
	local _, _, ground = aimImpact(char, aimPos, sp.range)
	local m = Assets:FindFirstChild("SK_Inazuma") and Assets.SK_Inazuma:Clone()
	if m then
		m:PivotTo(CFrame.new(ground))
		styleSpellModel(m, sp, 18)
		m.Parent = fxFolder
		Debris:AddItem(m, 2.2)
	end
	local bonusRange, bonusDmg = 1.0, 1.0
	-- Check combos: Electrolysis (Water) and LightningRod (Kanashibari)
	local electro = false
	for _, mz in ipairs(mistZones) do
		if mz.untilT > now() and flat(mz.pos, ground) <= mz.radius + 8 then
			electro = true; bonusRange = 1.6; bonusDmg = 1.45
			comboBanner(player, "Electrolysis", ground, "Inazuma", "Kiri")
			break
		end
	end
	for _, cz in ipairs(chainZones) do
		if cz.untilT > now() and flat(cz.pos, ground) <= cz.radius + 6 then
			bonusDmg = math.max(bonusDmg, 1.85)
			comboBanner(player, "LightningRod", cz.pos, "Kanashibari", "Inazuma")
			break
		end
	end
	local pts = { ground + Vector3.new(0, 26, 0), ground + Vector3.new(0, 1.5, 0) }
	local hitSet = {}
	local curPos = ground
	local maxHits = math.max(2, math.floor(sp.hits or 4))
	for h = 1, maxHits do
		local best, bestD = nil, sp.radius * bonusRange
		for _, t in ipairs(enemies()) do
			if not hitSet[t[1]] then
				local d = flat(t[3].Position, curPos)
				if d <= bestD then bestD = d; best = t end
			end
		end
		if not best then break end
		hitSet[best[1]] = true
		if isSoaked(best[1]) and not electro then
			electro = true; bonusRange = 1.6; bonusDmg = math.max(bonusDmg, 1.45)
			comboBanner(player, "Electrolysis", best[3].Position, "Inazuma", "Hisame")
		end
		local dmg = sp.damage * bonusDmg * (1 - (h - 1) * 0.12)
		hurt(best[1], best[2], dmg, player, curPos, 28)
		if best[2].Health > 0 then knock(best[1], player, 18) end
		curPos = bodyPos(best[1]) or best[3].Position
		table.insert(pts, curPos)
	end
	fx:FireAllClients("lightning", fxPack(sp, { points = pts }))
	if pts[2] then Kit.serverBlast(pts[2], 6, 120, player) end
	noise(ground, S.NOISE * 1.2)
end

SPELL.Kanashibari = function(player, char, aimPos, sp)
	sp = sp or S.stats("Kanashibari", 1)
	local _, _, ground = aimImpact(char, aimPos, sp.range)
	local m = Assets:FindFirstChild("SK_Kanashibari") and Assets.SK_Kanashibari:Clone()
	if m then
		m:PivotTo(CFrame.new(ground))
		styleSpellModel(m, sp, 14)
		m.Parent = fxFolder
	end
	local cz = { pos = ground, radius = sp.radius, untilT = now() + sp.lifetime, model = m, player = player, sp = sp }
	table.insert(chainZones, cz)
	for _, t in ipairs(enemies()) do
		if flat(t[3].Position, ground) <= sp.radius then
			hurt(t[1], t[2], sp.damage, player, ground, 0)
			pin(t[1], cz.untilT)
			t[1]:SetAttribute("ChainedUntil", cz.untilT)
		end
	end
	fx:FireAllClients("chains", fxPack(sp, { pos = ground, radius = sp.radius }))
	noise(ground, S.NOISE * 0.85)
end

SPELL.Futsunushi = function(player, char, aimPos, sp)
	sp = sp or S.stats("Futsunushi", 1)
	local _, _, ground = aimImpact(char, aimPos, sp.range)
	fx:FireAllClients("cinematic", fxPack(sp, { caster = player, spell = "Futsunushi", duration = 0.88 }))
	local m = Assets:FindFirstChild("SK_Futsunushi") and Assets.SK_Futsunushi:Clone()
	local base = CFrame.new(ground) * CFrame.Angles(0, math.random() * math.pi * 2, 0)
	if m then
		m:PivotTo(base * CFrame.new(0, 28, 0))
		styleSpellModel(m, sp, 26)
		m.Parent = fxFolder
	end
	local sw = { pos = ground, radius = sp.radius, untilT = now() + 5.5, model = m, player = player }
	table.insert(fallenSwords, sw)
	task.spawn(function()
		task.wait(0.28)
		for k = 1, 6 do
			if m and m.Parent then m:PivotTo(base * CFrame.new(0, 28 * (1 - (k / 6) ^ 2), 0)) end
			task.wait(0.032)
		end
		for _, t in ipairs(enemies()) do
			local d = flat(t[3].Position, ground)
			if d <= sp.radius then
				hurt(t[1], t[2], sp.damage * (1 - 0.35 * d / sp.radius), player, ground, sp.force)
				if t[2].Health > 0 then knock(t[1], player, sp.force) end
			end
		end
		-- Check if dropped into existing groundFire -> MoltenSteel!
		for _, gf in ipairs(groundFires) do
			if gf.untilT > now() and flat(gf.pos, ground) <= gf.radius + sp.radius * 0.6 then
				sw.molten = true
				for _, t in ipairs(enemies()) do
					if flat(t[3].Position, ground) <= sp.radius + 3 then
						hurt(t[1], t[2], S.COMBOS.MoltenSteel.bonus, player, ground, 34)
						ignite(t[1], player, 12, 5, S.COMBOS.MoltenSteel.color)
					end
				end
				comboBanner(player, "MoltenSteel", ground, "Futsunushi", "Kitsunebi")
				break
			end
		end
		fx:FireAllClients("greatsword", fxPack(sp, { pos = ground, radius = sp.radius }))
		Kit.serverBlast(ground, sp.radius, 420, player)
		noise(ground, S.NOISE * 1.35)
	end)
end

SPELL.YomiBaku = function(player, char, aimPos, sp)
	sp = sp or S.stats("YomiBaku", 1)
	local _, _, ground = aimImpact(char, aimPos, sp.range)
	fx:FireAllClients("cinematic", fxPack(sp, { caster = player, spell = "YomiBaku", duration = 1.05 }))
	local m = Assets:FindFirstChild("SK_YomiBaku") and Assets.SK_YomiBaku:Clone()
	if m then
		m:PivotTo(CFrame.new(ground + Vector3.new(0, 0.1, 0)))
		styleSpellModel(m, sp, 26)
		m.Parent = fxFolder
	end
	fx:FireAllClients("yomi", fxPack(sp, { pos = ground, radius = sp.radius, phase = "arm" }))
	noise(ground, S.NOISE * 0.8)
	-- Gravity singularity pull during 1s arming phase (drags anomalies toward center!)
	task.spawn(function()
		for _ = 1, 6 do
			task.wait(0.15)
			for _, t in ipairs(enemies()) do
				local pos = t[3].Position
				local off = Vector3.new(ground.X - pos.X, 0, ground.Z - pos.Z)
				local d = off.Magnitude
				if d > 2.2 and d <= sp.radius * 1.25 and math.abs(pos.Y - ground.Y) < 10 then
					local isBoss = t[1]:GetAttribute("IsBoss") == true or (t[2].MaxHealth >= 900)
					if not isBoss then
						local pull = off.Unit * math.min(d - 1.8, 3.2)
						t[1]:PivotTo(t[1]:GetPivot() + pull)
					end
				end
			end
		end
	end)
	task.delay(1.05, function()
		local soulBonus = false
		for _, t in ipairs(enemies()) do
			local d = flat(t[3].Position, ground)
			if d <= sp.radius then
				local pinned = (t[1]:GetAttribute("PinnedUntil") or 0) > now() or (t[1]:GetAttribute("ChainedUntil") or 0) > now()
				local dmg = sp.damage * (1 - 0.35 * d / sp.radius)
				if pinned then
					dmg += S.COMBOS.SoulEruption.bonus
					soulBonus = true
				end
				hurt(t[1], t[2], dmg, player, ground, sp.force)
				if t[2].Health > 0 then knock(t[1], player, sp.force) end
			end
		end
		if soulBonus then comboBanner(player, "SoulEruption", ground, "YomiBaku", "Kanashibari") end
		fx:FireAllClients("yomi", fxPack(sp, { pos = ground, radius = sp.radius, phase = "blast" }))
		Kit.serverBlast(ground, sp.radius, 520, player)
		noise(ground, S.NOISE * 1.5)
		if m and m.Parent then Debris:AddItem(m, 0.6) end
	end)
end

SPELL.Shikigami = function(player, char, aimPos, sp)
	sp = sp or S.stats("Shikigami", 1)
	local head = char:FindFirstChild("Head")
	local look = char.HumanoidRootPart.CFrame.LookVector
	local right = char.HumanoidRootPart.CFrame.RightVector
	local baseStart = head.Position + look * 2.5 + Vector3.new(0, 2.2, 0)
	fx:FireAllClients("cinematic", fxPack(sp, { caster = player, spell = "Shikigami", duration = 0.82 }))
	local count = math.max(1, math.floor(sp.flock or 3))
	local baseDir = (aimPos - baseStart).Magnitude > 1 and (aimPos - baseStart).Unit or look
	for k = 1, count do
		local frac = count > 1 and ((k - 1) / (count - 1) - 0.5) or 0
		local start = baseStart + right * (frac * 4.4) + Vector3.new(0, math.abs(frac) * 1.4, 0)
		local dir = (CFrame.lookAt(Vector3.zero, baseDir) * CFrame.Angles(0, frac * math.rad(28), 0)).LookVector
		local m = Assets:FindFirstChild("SK_Shikigami") and Assets.SK_Shikigami:Clone()
		if m then
			m:PivotTo(CFrame.lookAt(start, start + dir * 10))
			styleSpellModel(m, sp, 18)
			m.Parent = fxFolder
		end
		table.insert(crows, {
			m = m, pos = start, untilT = now() + sp.life, hits = 0, sp = sp, player = player, nextHit = 0, fiery = false,
			dir = dir,
		})
	end
	fx:FireAllClients("crow", fxPack(sp, { pos = baseStart }))
	noise(baseStart, S.NOISE * 0.6)
end

-- ★ 0.5% MYTHIC FORBIDDEN SPELL: AMATERASU (Heaven-Splitting Solar Judgment Pillar + Ally Heal)
SPELL.Amaterasu = function(player, char, aimPos, sp)
	sp = sp or S.stats("Amaterasu", 1)
	local _, _, ground = aimImpact(char, aimPos, sp.range)
	fx:FireAllClients("cinematic", fxPack(sp, { caster = player, spell = "Amaterasu", duration = 1.1 }))
	fx:FireAllClients("amaterasu", fxPack(sp, { pos = ground, radius = sp.radius, phase = "charge" }))
	noise(ground, S.NOISE * 1.1)
	local mirror = Assets:FindFirstChild("SK_Amaterasu") and Assets.SK_Amaterasu:Clone()
	if mirror then
		mirror:ScaleTo(2.4)
		mirror:PivotTo(CFrame.new(ground + Vector3.new(0, 24, 0)) * CFrame.Angles(math.rad(90), 0, 0))
		styleSpellModel(mirror, sp, 26)
		mirror.Parent = fxFolder
		task.spawn(function()
			local t0 = os.clock()
			while os.clock() - t0 < 2.2 and mirror.Parent do
				mirror:PivotTo(CFrame.new(ground + Vector3.new(0, 24, 0)) * CFrame.Angles(math.rad(90), (os.clock() - t0) * 3.2, 0))
				task.wait(0.03)
			end
			if mirror.Parent then mirror:Destroy() end
		end)
	end
	task.delay(0.95, function()
		-- Check combos: SolarEclipse (inside Tsukuyomi domain) & DivineJudgment (near fallen Futsunushi)
		local eclipseBonus, divineBonus = 0, 0
		for _, tz in ipairs(tsukuyomiZones) do
			if tz.untilT > now() and flat(tz.pos, ground) <= tz.radius + sp.radius * 0.7 then
				eclipseBonus = S.COMBOS.SolarEclipse.bonus
				comboBanner(player, "SolarEclipse", ground, "Amaterasu", "Tsukuyomi")
				break
			end
		end
		for _, sw in ipairs(fallenSwords) do
			if sw.untilT > now() and flat(sw.pos, ground) <= sw.radius + sp.radius * 0.7 then
				divineBonus = S.COMBOS.DivineJudgment.bonus
				comboBanner(player, "DivineJudgment", ground, "Amaterasu", "Futsunushi")
				break
			end
		end
		for _, t in ipairs(enemies()) do
			local d = flat(t[3].Position, ground)
			if d <= sp.radius then
				local dmg = sp.damage * (1 - 0.25 * d / sp.radius) + eclipseBonus + divineBonus
				hurt(t[1], t[2], dmg, player, ground, sp.force or 65)
				if t[2].Health > 0 then
					ignite(t[1], player, sp.burnDps or 22, sp.burnTime or 6, sp.color)
					knock(t[1], player, sp.force or 65)
				end
			end
		end
		-- Solar Radiance heals caster and allies within pillar radius!
		local healAmt = sp.heal or 35
		for _, pl in ipairs(Players:GetPlayers()) do
			local ch = pl.Character
			local hm = ch and ch:FindFirstChildOfClass("Humanoid")
			local rt = ch and ch:FindFirstChild("HumanoidRootPart")
			if hm and rt and hm.Health > 0 and (pl == player or flat(rt.Position, ground) <= sp.radius + 4) then
				hm.Health = math.min(hm.MaxHealth, hm.Health + healAmt)
			end
		end
		addGroundFire(ground, sp.radius * 0.65, 5.5, player, sp.color)
		fireTouch(player, "Amaterasu", ground, sp.radius)
		fx:FireAllClients("amaterasu", fxPack(sp, { pos = ground, radius = sp.radius, phase = "strike" }))
		Kit.serverBlast(ground, sp.radius, 800, player)
		noise(ground, S.NOISE * 1.8)
	end)
end

-- ★ 0.5% MYTHIC FORBIDDEN SPELL: TSUKUYOMI (Blood-Moon Time-Stop Domain + 5 Crimson Slashes + Shatter)
SPELL.Tsukuyomi = function(player, char, aimPos, sp)
	sp = sp or S.stats("Tsukuyomi", 1)
	local _, _, ground = aimImpact(char, aimPos, sp.range)
	fx:FireAllClients("cinematic", fxPack(sp, { caster = player, spell = "Tsukuyomi", duration = 1.1 }))
	local moon = Assets:FindFirstChild("SK_Tsukuyomi") and Assets.SK_Tsukuyomi:Clone()
	if moon then
		moon:ScaleTo(2.2)
		moon:PivotTo(CFrame.new(ground + Vector3.new(0, 14, 0)))
		styleSpellModel(moon, sp, 26)
		moon.Parent = fxFolder
	end
	local dur = sp.duration or 4.2
	local slashes = math.max(3, math.floor(sp.slashes or 5))
	local tz = {
		pos = ground, radius = sp.radius, untilT = now() + dur,
		model = moon, player = player, sp = sp,
		slashesLeft = slashes, nextSlash = now() + 0.55,
		slashGap = math.max(0.45, (dur - 0.85) / slashes),
		frozen = {},
	}
	table.insert(tsukuyomiZones, tz)
	fx:FireAllClients("tsukuyomi", fxPack(sp, { pos = ground, radius = sp.radius, duration = dur, phase = "open" }))
	noise(ground, S.NOISE * 1.4)
end

---------------------------------------------------------------------------- the ??? spells (Dec 22 2026)
local Unknown = nil
do
	local m = script.Parent:FindFirstChild("SpellUnknown")
	local ok, U = pcall(function() return m and require(m) end)
	if ok and U then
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
		Unknown = U
	else
		warn("[SpellService] SpellUnknown: " .. tostring(U))
	end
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
							fx:FireAllClients("wardHit", fxPack(w.sp, { pos = w.pos + dir * w.radius + Vector3.new(0, 2.5, 0), color = (w.sp and w.sp.color) or S.SPELLS.Kekkai.color }))
						end
					end
				end
			end
		end
		-- Ishigaki walls crumble back into the street when their time is up (or when shattered)
		for i = #walls, 1, -1 do
			local w = walls[i]
			if t >= w.untilT or w.shattered then
				if w.collider and w.collider.Parent then w.collider:Destroy() end
				local m = w.model
				if m and m.Parent then
					task.spawn(function()
						local base = m:GetPivot()
						for k = 1, 10 do
							if not m.Parent then return end
							m:PivotTo(base * CFrame.new(0, -0.7 * k, 0))
							task.wait(0.04)
						end
						m:Destroy()
					end)
				end
				table.remove(walls, i)
			end
		end
		-- Kodama: anomalies nearby forget you and claw at the spirit (EnemyBrain LurePos/LureUntil),
		-- survivors standing close mend; the tree sinks away when its time is up
		for i = #lures, 1, -1 do
			local l = lures[i]
			if t >= l.untilT or not l.model.Parent then
				for _, e in ipairs(list) do
					if e[1]:GetAttribute("LurePos") == l.pos then
						e[1]:SetAttribute("LurePos", nil)
						e[1]:SetAttribute("LureUntil", nil)
					end
				end
				local m = l.model
				if m.Parent then
					task.spawn(function()
						local base = m:GetPivot()
						for k = 1, 8 do
							if not m.Parent then return end
							m:PivotTo(base * CFrame.new(0, -0.45 * k, 0))
							task.wait(0.04)
						end
						m:Destroy()
					end)
				end
				table.remove(lures, i)
			else
				local lsp = l.sp or S.stats("Kodama", 1)
				for _, e in ipairs(list) do
					if flat(e[3].Position, l.pos) <= (lsp.lure or 30) and math.abs(e[3].Position.Y - l.pos.Y) < 12 then
						e[1]:SetAttribute("LurePos", l.pos)
						e[1]:SetAttribute("LureUntil", l.untilT)
					end
				end
				local heal = (lsp.heal or 4) * dt
				for _, pl in ipairs(Players:GetPlayers()) do
					local ch = pl.Character
					local hm = ch and ch:FindFirstChildOfClass("Humanoid")
					local rt = ch and ch:FindFirstChild("HumanoidRootPart")
					if hm and rt and hm.Health > 0 and hm.Health < hm.MaxHealth and flat(rt.Position, l.pos) <= (lsp.healRadius or 14) then
						hm.Health = math.min(hm.MaxHealth, hm.Health + heal)
					end
				end
			end
		end
		-- Restore chilled enemy walkspeed once chill expires
		for _, e in ipairs(list) do
			local cu = e[1]:GetAttribute("ChilledUntil")
			if cu and t >= cu then
				e[1]:SetAttribute("ChilledUntil", nil)
				local orig = tonumber(e[1]:GetAttribute("_OrigWS"))
				if orig and e[2].Health > 0 then e[2].WalkSpeed = orig end
			end
		end
		-- Onibi wisps: seek nearest enemy and burn/leap
		for i = #wisps, 1, -1 do
			local w = wisps[i]
			if t >= w.untilT or not w.m.Parent or w.hits >= (w.sp.hits or 4) then
				if w.m.Parent then w.m:Destroy() end
				table.remove(wisps, i)
			else
				local best, bestD = nil, w.sp.seek or 45
				for _, e in ipairs(list) do
					local d = (e[3].Position - w.root.Position).Magnitude
					if d < bestD then bestD = d; best = e end
				end
				if best then
					w.ap.Position = (bodyPos(best[1]) or best[3].Position) + Vector3.new(0, 1.2, 0)
					if bestD <= 4.2 and t >= w.nextHit then
						w.nextHit = t + 0.65
						w.hits += 1
						hurt(best[1], best[2], w.sp.damage, w.player, w.root.Position, 16)
						ignite(best[1], w.player, w.sp.burnDps or 8, w.sp.burnTime or 3, w.sp.color)
						fx:FireAllClients("wispHit", fxPack(w.sp, { pos = w.root.Position }))
						fireTouch(w.player, "Onibi", w.root.Position, 5)
					end
				end
			end
		end
		-- Kiri mist zones
		for i = #mistZones, 1, -1 do
			local mz = mistZones[i]
			if t >= mz.untilT then
				if mz.model and mz.model.Parent then mz.model:Destroy() end
				table.remove(mistZones, i)
			else
				for _, e in ipairs(list) do
					if flat(e[3].Position, mz.pos) <= mz.radius and math.abs(e[3].Position.Y - mz.pos.Y) < 8 then
						chill(e[1], e[2], 1.5, mz.sp.slow or 45)
					end
				end
			end
		end
		-- Suikyo water mirror zones
		for i = #mirrorZones, 1, -1 do
			local mz = mirrorZones[i]
			if t >= mz.untilT then
				if mz.model and mz.model.Parent then mz.model:Destroy() end
				table.remove(mirrorZones, i)
			elseif t >= mz.nextPulse then
				mz.nextPulse = t + 1.4
				fx:FireAllClients("mirrorPulse", fxPack(mz.sp, { pos = mz.pos, radius = mz.radius }))
				for _, pl in ipairs(Players:GetPlayers()) do
					local ch = pl.Character
					local hm = ch and ch:FindFirstChildOfClass("Humanoid")
					local rt = ch and ch:FindFirstChild("HumanoidRootPart")
					if hm and rt and hm.Health > 0 and flat(rt.Position, mz.pos) <= mz.radius then
						hm.Health = math.min(hm.MaxHealth, hm.Health + (mz.sp.heal or 16) * 0.35)
					end
				end
				for _, e in ipairs(list) do
					if flat(e[3].Position, mz.pos) <= mz.radius and math.abs(e[3].Position.Y - mz.pos.Y) < 8 then
						hurt(e[1], e[2], mz.sp.damage * 0.45, mz.player, mz.pos, mz.sp.force or 24)
						soak(e[1], 5)
						if e[2].Health > 0 then knock(e[1], mz.player, 18) end
					end
				end
			end
		end
		-- Kanashibari iron chain zones
		for i = #chainZones, 1, -1 do
			local cz = chainZones[i]
			if t >= cz.untilT then
				if cz.model and cz.model.Parent then cz.model:Destroy() end
				table.remove(chainZones, i)
			else
				for _, e in ipairs(list) do
					if flat(e[3].Position, cz.pos) <= cz.radius and math.abs(e[3].Position.Y - cz.pos.Y) < 7 then
						pin(e[1], cz.untilT)
						e[1]:SetAttribute("ChainedUntil", cz.untilT)
					end
				end
			end
		end
		-- Futsunushi fallen greatswords
		for i = #fallenSwords, 1, -1 do
			local sw = fallenSwords[i]
			if t >= sw.untilT then
				if sw.model and sw.model.Parent then sw.model:Destroy() end
				table.remove(fallenSwords, i)
			end
		end
		-- Shikigami origami crows
		for i = #crows, 1, -1 do
			local cr = crows[i]
			if t >= cr.untilT or cr.hits >= (cr.sp.hits or 6) or not cr.player.Parent then
				if cr.m and cr.m.Parent then cr.m:Destroy() end
				table.remove(crows, i)
			else
				local best, bestD = nil, cr.sp.seek or 55
				for _, e in ipairs(list) do
					local d = (e[3].Position - cr.pos).Magnitude
					if d < bestD then bestD = d; best = e end
				end
				local goal = best and ((bodyPos(best[1]) or best[3].Position) + Vector3.new(0, 1.4, 0))
					or (cr.pos + cr.dir * 8 + Vector3.new(0, math.sin(t * 4) * 0.4, 0))
				local delta = goal - cr.pos
				local step = math.min(delta.Magnitude, (cr.sp.speed or 44) * dt)
				if delta.Magnitude > 0.1 then
					cr.dir = delta.Unit
					cr.pos = cr.pos + cr.dir * step
					if cr.m and cr.m.Parent then
						cr.m:PivotTo(CFrame.lookAt(cr.pos, cr.pos + cr.dir) * CFrame.Angles(0, 0, math.sin(t * 7) * 0.25))
					end
				end
				if best and (best[3].Position - cr.pos).Magnitude <= 4.5 and t >= cr.nextHit then
					cr.nextHit = t + 0.55
					cr.hits += 1
					hurt(best[1], best[2], cr.sp.damage, cr.player, cr.pos, 18)
					if cr.fiery then ignite(best[1], cr.player, 12, 4, S.COMBOS.CursedFlock.color) end
					-- Siphon small heal back to caster
					local ch = cr.player.Character
					local hm = ch and ch:FindFirstChildOfClass("Humanoid")
					if hm and hm.Health > 0 then hm.Health = math.min(hm.MaxHealth, hm.Health + (cr.sp.heal or 6)) end
					fx:FireAllClients("crowHit", fxPack(cr.sp, { pos = cr.pos, caster = cr.player, color = cr.fiery and S.COMBOS.CursedFlock.color or cr.sp.color }))
				end
			end
		end
		-- Tsukuyomi Blood-Moon Time-Stop Domains
		for i = #tsukuyomiZones, 1, -1 do
			local tz = tsukuyomiZones[i]
			if tz.model and tz.model.Parent then
				tz.model:PivotTo(CFrame.new(tz.pos + Vector3.new(0, 14 + math.sin(t * 2.2) * 0.7, 0)) * CFrame.Angles(0, t * 1.4, 0))
			end
			if t >= tz.untilT or not tz.player.Parent then
				-- Restore frozen enemies & detonate domain shatter finale!
				for m, origWs in pairs(tz.frozen) do
					if m and m.Parent then
						local h = m:FindFirstChildOfClass("Humanoid")
						if h and h.Health > 0 then h.WalkSpeed = origWs end
					end
				end
				for _, e in ipairs(list) do
					if flat(e[3].Position, tz.pos) <= tz.radius and math.abs(e[3].Position.Y - tz.pos.Y) < 14 then
						hurt(e[1], e[2], (tz.sp.damage or 44) * 1.5, tz.player, tz.pos, tz.sp.force or 50)
						if e[2].Health > 0 then knock(e[1], tz.player, tz.sp.force or 50) end
					end
				end
				fx:FireAllClients("tsukuyomi", fxPack(tz.sp, { pos = tz.pos, radius = tz.radius, phase = "shatter" }))
				if tz.model and tz.model.Parent then tz.model:Destroy() end
				table.remove(tsukuyomiZones, i)
			else
				local inside = {}
				for _, e in ipairs(list) do
					if flat(e[3].Position, tz.pos) <= tz.radius and math.abs(e[3].Position.Y - tz.pos.Y) < 14 then
						local vp = Players:GetPlayerFromCharacter(e[1])
						if vp and (vp == tz.player or not (_G.TLN_PvPCanHit and _G.TLN_PvPCanHit(tz.player, e[1], "spell"))) then
							continue
						end
						table.insert(inside, e)
						if tz.frozen[e[1]] == nil then
							tz.frozen[e[1]] = tonumber(e[1]:GetAttribute("_OrigWS")) or e[2].WalkSpeed
						end
						local isBoss = vp ~= nil or e[1]:GetAttribute("IsBoss") == true or (e[2].MaxHealth >= 900)
						if isBoss then
							e[2].WalkSpeed = math.max(5, tz.frozen[e[1]] * 0.45)
						else
							e[2].WalkSpeed = 0
							pin(e[1], tz.untilT)
						end
					end
				end
				if tz.slashesLeft > 0 and t >= tz.nextSlash then
					tz.slashesLeft -= 1
					tz.nextSlash = t + tz.slashGap
					local pts = {}
					for _, e in ipairs(inside) do
						hurt(e[1], e[2], tz.sp.damage or 44, tz.player, tz.pos, 14)
						table.insert(pts, bodyPos(e[1]) or e[3].Position)
					end
					fx:FireAllClients("tsukuyomi", fxPack(tz.sp, { pos = tz.pos, radius = tz.radius, phase = "slash", targets = pts }))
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
	if IN_LOBBY then
		local inPvP = p:GetAttribute("InPvP") == true
		if p:GetAttribute("InRing") ~= true and not inPvP then return nil end
		if inPvP and _G.TLN_PvPAllowKind and not _G.TLN_PvPAllowKind(p, "spell") then return nil end
	elseif p:GetAttribute("InGame") ~= true and not IS_STUDIO then
		return nil
	end
	if channeling[p] and now() < channeling[p] then return nil end
	return char
end
local function deny(p, why)
	fx:FireClient(p, "denied", { why = why })
end

castRemote.OnServerEvent:Connect(function(p, action, id, aimPos)
	if typeof(action) ~= "string" or typeof(id) ~= "string" then return end
	local sp = S.SPELLS[id]
	if not sp or not (id == S.ULTIMATE or table.find(S.loadout(p), id)) then return end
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
		if not IN_LOBBY and not spend(p, S.HASTE_COST) then deny(p, ("Not enough Kegare (%d needed)."):format(S.HASTE_COST)) return end
		setReady(p, id, t + (r - t) * S.HASTE_FACTOR)
		fx:FireClient(p, "haste", { id = id })
		return
	end
	if action ~= "cast" then return end
	if Unknown and Unknown.command(p, id, char, aimPos) then return end -- HYAKKI while its standard stands: send the parade
	if t < r - 0.15 then return end
	local lv = S.level(p, id)
	if lv <= 0 then
		deny(p, sp.admin and (sp.name .. " is an admin spell.") or sp.gachaOnly and ("%s is Gacha-locked! Unbox it in the Onmyo Grimoire Case."):format(sp.name) or ("%s is sealed. Unseal it at the Purify Shrine."):format(sp.name))
		return
	end
	local st = attachSpellSkinToStats(p, id, S.stats(id, lv))
	if typeof(aimPos) ~= "Vector3" or aimPos ~= aimPos or (aimPos - char.Head.Position).Magnitude > 600 then
		aimPos = char.Head.Position + char.HumanoidRootPart.CFrame.LookVector * 30
	end
	local zone = IN_LOBBY and (p:GetAttribute("InPvP") == true and getPvPZone() or getRingZone())
	if zone then -- keep walls, vines and wards inside the ring
		local rel = zone.CFrame:PointToObjectSpace(aimPos)
		local h = zone.Size / 2
		aimPos = zone.CFrame:PointToWorldSpace(Vector3.new(math.clamp(rel.X, -h.X + 1.5, h.X - 1.5), rel.Y, math.clamp(rel.Z, -h.Z + 1.5, h.Z - 1.5)))
	end
	if st.kegare then
		local need = math.max(1, math.floor(st.kegare + 0.5))
		if not IN_LOBBY and not spend(p, need) then deny(p, ("%s needs %d Kegare."):format(sp.name, need)) return end
	end
	local cdMult = p:GetAttribute("Pass_Onmyodo") == true and 0.85 or 1
	setReady(p, id, t + st.cooldown * cdMult)
	fx:FireAllClients("cast", fxPack(st, { caster = p, id = id, element = sp.element }))
	-- (Dec 23 2026) the spell leaves with the hand, not with the key: it waits for the arm to come through
	local hold = S.castHold(id) - math.clamp(p:GetNetworkPing(), 0, 0.15)
	local function go()
		local ok, err = pcall(SPELL[id], p, char, aimPos, st)
		if not ok then warn("[SpellService] " .. id .. ": " .. tostring(err)) end
	end
	if hold <= 0.03 then go() return end
	task.delay(hold, function()
		if p.Parent and canCast(p) == char then go() return end
		if st.kegare and not IN_LOBBY then -- grabbed or knocked down in the middle of it: the talisman is not lost
			ServerInventory.AddItem(p, S.KEGARE_ITEM, math.max(1, math.floor(st.kegare + 0.5)))
			hooks.InventoryChanged:Fire(p)
			refreshKegare(p)
		end
		setReady(p, id, now() + 1.5)
	end)
end)

Players.PlayerRemoving:Connect(function(p)
	ready[p], lastReq[p], channeling[p] = nil, nil, nil
end)

print("[SpellService] Active - " .. #S.ORDER .. " spells (" .. table.concat(S.ORDER, ", ") .. "), loadout per player" .. (IN_LOBBY and ", sparring ring & PvP Arena" or ""))

-- (solid 1) Dec 25 2026

-- (admin spells 1) Jan 2 2027
