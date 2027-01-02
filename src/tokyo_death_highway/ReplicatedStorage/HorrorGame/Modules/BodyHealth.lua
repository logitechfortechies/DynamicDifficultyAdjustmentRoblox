--!nocheck
-- BodyHealth (HorrorGame.Modules, Dec 25 2026, Alex's numbers): health by body part, one rule for everybody.
--
--              HEAD   BODY   EACH ARM / LEG
--   a person     50    150    100        players, soldiers, allies
--   an anomaly  110    300    110        an ordinary one; bigger ones and later rounds have more (EnemyConfig MaxHealth 100 = these numbers)
--
-- A gun takes its damage off the part it hits: sonic 35-48, subsonic 50-80 (the table is WeaponRealism.DAMAGE, the WAR numbers WarConfig.GUNS).
--   head or body empty = dead. A limb empty = broken: a leg makes you slow, an arm shakes the gun and slows the reload; an anomaly loses the arm.
--   A hit on the head or a limb also takes a third of itself off the body; a limb that is already broken passes everything on.
-- Humanoid.Health stays what it was for every other script: it is the BODY, as a share of MaxHealth (a person: 100 Health = 150 points).
-- So claws, blasts, spells, melee and healing need no change. The other parts are attributes of the model while they are hurt:
--   Hp_Head, Hp_ArmL, Hp_ArmR, Hp_LegL, Hp_LegR (points left; no attribute = whole). Healing closes all of them together.
--   Bad_ArmL ... = broken; it holds again once 40% of the limb is back.
local B = {}
B.MAN  = { Head = 50,  Torso = 150, Limb = 100 }
B.DEAD = { Head = 110, Torso = 300, Limb = 110 }
B.THROUGH = 1 / 3                    -- what a head or limb hit takes off the body
B.BOSS, B.BOSS_HEAD = 5.5, 1.5       -- bosses have no parts: their long health bars were made for the old, small numbers
B.LEG = { [0] = 1, 0.72, 0.5 }       -- speed with one and with two broken legs
B.ARM = { [0] = 1, 0.7, 0.5 }        -- how well a soldier still aims
B.NPC = { player = 0.22, human = 0.4, ally = 0.35, dead = 1.3 } -- how much of a round counts when a soldier shoots (a fair fight)
B.PARTS = { "Head", "Torso", "ArmL", "ArmR", "LegL", "LegR" }

local isServer = game:GetService("RunService"):IsServer()

local NAME = { head = "Head", torso = "Torso", uppertorso = "Torso", lowertorso = "Torso", humanoidrootpart = "Torso" }
-- which part of the body a hit part is; clothes and gear count as what they hang on
function B.partOf(part, model)
	if typeof(part) ~= "Instance" then return "Torso" end
	for _ = 1, 3 do
		local n = part.Name:lower()
		if NAME[n] then return NAME[n] end
		local side = n:find("left") and "L" or n:find("right") and "R" or nil
		if side and (n:find("arm") or n:find("hand")) then return "Arm" .. side end
		if side and (n:find("leg") or n:find("foot")) then return "Leg" .. side end
		local on
		for _, j in ipairs(part:GetChildren()) do
			if j:IsA("WeldConstraint") or j:IsA("JointInstance") then
				local o = j.Part0 == part and j.Part1 or j.Part1 == part and j.Part0 or nil
				if o and o ~= part and (not model or o:IsDescendantOf(model)) then on = o break end
			end
		end
		if not on then break end
		part = on
	end
	return "Torso"
end
-- "head", "torso", "arm", "leg": the names the older scripts use
function B.zone(key) return key == "Head" and "head" or key == "Torso" and "torso" or key:sub(1, 3):lower() end

function B.kind(model)
	if model.Name:find("^Boss_") then return "boss" end
	if model:GetAttribute("Anomaly") ~= nil or model.Name:find("^Anom_") then return "dead" end
	if model:HasTag("NpcGun") or model.Name:find("^Soldier_") then return "man" end -- (soldiers live in workspace.Enemies too)
	local e = workspace:FindFirstChild("Enemies")
	return e and model:IsDescendantOf(e) and "dead" or "man"
end
-- the points of every part of this body right now: { Head, Torso, Limb }, or nil (a boss, somebody who cannot be hurt)
function B.max(model, hum)
	local mh = math.max(hum.MaxHealth, 1)
	local kind = B.kind(model)
	if kind == "boss" or mh > 5000 or mh ~= mh then return nil, kind end
	local k = mh / 100
	if kind == "dead" then
		local s = k ^ 0.6
		return { Head = B.DEAD.Head * s, Torso = B.DEAD.Torso * k, Limb = B.DEAD.Limb * s }, kind
	end
	return { Head = B.MAN.Head, Torso = B.MAN.Torso * k, Limb = B.MAN.Limb }, kind
end
function B.left(model, hum, key)
	local max = B.max(model, hum)
	if not max then return 0, 0 end
	if key == "Torso" then return hum.Health / math.max(hum.MaxHealth, 1) * max.Torso, max.Torso end
	local cap = key == "Head" and max.Head or max.Limb
	return math.min(tonumber(model:GetAttribute("Hp_" .. key)) or cap, cap), cap
end
local function broken(model, a, b)
	return (model:GetAttribute(a) and 1 or 0) + (model:GetAttribute(b) and 1 or 0)
end
function B.legs(model) return B.LEG[broken(model, "Bad_LegL", "Bad_LegR")] end
function B.arms(model) return B.ARM[broken(model, "Bad_ArmL", "Bad_ArmR")] end

-- healing: whatever share of the missing body comes back, comes back everywhere
local watched = setmetatable({}, { __mode = "k" })
local function watch(model, hum)
	if watched[hum] then return end
	watched[hum] = true
	local last, lostAt = hum.Health, 0
	hum.HealthChanged:Connect(function(h)
		local was = last
		last = h
		if h < was then lostAt = os.clock() end
		if h <= was or h <= 0 or os.clock() - lostAt < 0.08 then return end -- (what a nation's perk gives back at once is no healing)
		local gap = hum.MaxHealth - was
		local share = gap > 0.01 and math.clamp((h - was) / gap, 0, 1) or 1
		local max = B.max(model, hum)
		if not max then return end
		for _, key in ipairs(B.PARTS) do
			local v = key ~= "Torso" and tonumber(model:GetAttribute("Hp_" .. key))
			if v then
				local cap = key == "Head" and max.Head or max.Limb
				v += (cap - v) * share
				if v >= cap * 0.4 and model:GetAttribute("Bad_" .. key) then model:SetAttribute("Bad_" .. key, nil) end
				model:SetAttribute("Hp_" .. key, v < cap - 0.5 and math.floor(v * 10 + 0.5) / 10 or nil)
			end
		end
	end)
end

-- SERVER. A round of `dmg` points lands on `key` ("Head" ... or the part that was hit).
-- Returns what to take off Humanoid.Health (use TakeDamage), the part, and true if a limb broke just now.
function B.hit(model, hum, key, dmg)
	if type(key) ~= "string" then key = B.partOf(key, model) end
	dmg = math.max(tonumber(dmg) or 0, 0)
	local max, kind = B.max(model, hum)
	if not max then return dmg / B.BOSS * (key == "Head" and B.BOSS_HEAD or 1), key, false end
	local unit = hum.MaxHealth / max.Torso
	if key == "Torso" then return dmg * unit, key, false end
	local cap, at = key == "Head" and max.Head or max.Limb, "Hp_" .. key
	local had = math.min(tonumber(model:GetAttribute(at)) or cap, cap)
	local left = math.max(0, had - dmg)
	watch(model, hum)
	model:SetAttribute(at, math.floor(left * 10 + 0.5) / 10)
	if key == "Head" then
		if left <= 0 then return math.max(hum.Health, 0) + hum.MaxHealth * 0.01 + 1, key, false end
		return dmg * unit * B.THROUGH, key, false
	end
	local on = math.min(dmg, had)
	local broke = left <= 0 and not model:GetAttribute("Bad_" .. key)
	if broke then model:SetAttribute("Bad_" .. key, true) end
	model:SetAttribute("LastHitShare", dmg / cap * 0.3) -- (EnemyBrain:limbHit)
	if broke and kind == "dead" and _G.TLN_LimbBroke then task.defer(_G.TLN_LimbBroke, model, key) end
	return (on * B.THROUGH + (dmg - on)) * unit, key, broke
end
-- Health taken off -> points of the body, for the damage numbers of melee and the like
function B.points(model, hum, health)
	local max = B.max(model, hum)
	return max and health / hum.MaxHealth * max.Torso or health
end

-- where a soldier's round lands, and how much of it counts
function B.somewhere(head)
	local r = math.random()
	if r < (head or 0.08) then return "Head" end
	if r < 0.68 then return "Torso" end
	return ({ "ArmL", "ArmR", "LegL", "LegR" })[math.random(1, 4)]
end
function B.npc(kind, spec)
	local d = tonumber(spec and spec.damage) or 45
	local n = tonumber(spec and spec.pellets) or 1
	if n > 1 then d *= n * 0.35 end
	if d > 60 then d = 60 + (d - 60) * 0.3 end
	return d * (B.NPC[kind] or 0.4)
end
-- how a round feels (screen kick, dust, holes in walls): those scripts were made for the old numbers, 8 for a rifle
function B.feel(dmg, pellets) return (tonumber(dmg) or 45) / 4.5 * ((tonumber(pellets) or 1) > 1 and 3 or 1) end

---------------------------------------------------------------------------------------------- an anomaly loses an arm
local Debris = game:GetService("Debris")
function B.dropArm(model, key)
	if not isServer then return end
	local limb = model:FindFirstChild(key == "ArmL" and "Left Arm" or "Right Arm")
	local torso = model:FindFirstChild("Torso")
	if not limb or not torso or limb:GetAttribute("Gone") then return end
	limb:SetAttribute("Gone", true)
	local bag = workspace:FindFirstChild("DestructionFX") or workspace
	local m = Instance.new("Model")
	m.Name = "LostArm"
	local c = limb:Clone()
	c:ClearAllChildren()
	for _, x in ipairs(limb:GetChildren()) do if x:IsA("DataModelMesh") then x:Clone().Parent = c end end
	c.Name, c.Anchored, c.CanCollide, c.CanQuery, c.CanTouch, c.Massless = "Arm", false, true, false, false, false
	pcall(function() c.CollisionGroup = "RagdollLimb" end)
	c.CFrame, c.Parent = limb.CFrame, m
	limb.Transparency, limb.CanQuery = 1, false
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d ~= limb then
			for _, w in ipairs(d:GetChildren()) do
				if (w:IsA("WeldConstraint") or w:IsA("Weld")) and (w.Part0 == limb or w.Part1 == limb) then
					local p = d:Clone()
					for _, x in ipairs(p:GetDescendants()) do if x:IsA("Constraint") or x:IsA("JointInstance") or x:IsA("WeldConstraint") or x:IsA("LuaSourceContainer") then x:Destroy() end end
					p.Anchored, p.CanCollide, p.CanQuery, p.Massless, p.CFrame = false, false, false, true, d.CFrame
					local nw = Instance.new("WeldConstraint")
					nw.Part0, nw.Part1, nw.Parent = c, p, p
					p.Parent = m
					task.defer(function() d:Destroy() end)
					break
				end
			end
		end
	end
	m.PrimaryPart = c
	m.Parent = bag
	local out = (limb.Position - torso.Position).Unit
	c.AssemblyLinearVelocity = out * 9 + Vector3.new(0, 11, 0) + torso.AssemblyLinearVelocity * 0.4
	c.AssemblyAngularVelocity = Vector3.new(math.random(-7, 7), math.random(-5, 5), math.random(-7, 7))
	Debris:AddItem(m, 14)
	-- what is left: a torn end, and the black water that comes out of it
	local kit = game:GetService("ServerStorage"):FindFirstChild("PaleKit")
	local s = kit and kit:FindFirstChild("PK_Stump")
	if s then
		s = s:Clone()
		local side = key == "ArmL" and -1 or 1
		for _, p in ipairs(s:GetChildren()) do
			if p:IsA("BasePart") then
				p.CFrame = torso.CFrame * CFrame.new(side * torso.Size.X * 0.5, torso.Size.Y * 0.28, 0) * CFrame.Angles(0, side < 0 and math.pi or 0, 0) * CFrame.new(p.Position) * p.CFrame.Rotation
				p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, false, true
				local w = Instance.new("WeldConstraint")
				w.Part0, w.Part1, w.Parent = torso, p, p
				p.Parent = model:FindFirstChild("AnomalyVisual") or model
			end
		end
		s:Destroy()
	end
	local a = Instance.new("Attachment")
	a.Position = torso.CFrame:PointToObjectSpace(limb.CFrame * Vector3.new(0, limb.Size.Y * 0.4, 0))
	a.Parent = torso
	local pe = Instance.new("ParticleEmitter")
	pe.Texture, pe.Color = "rbxasset://textures/particles/smoke_main.dds", ColorSequence.new(Color3.fromRGB(9, 7, 10))
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0.05) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	pe.Lifetime, pe.Speed, pe.SpreadAngle, pe.Acceleration = NumberRange.new(0.4, 0.8), NumberRange.new(5, 11), Vector2.new(35, 35), Vector3.new(0, -40, 0)
	pe.LightInfluence, pe.LightEmission, pe.Rate = 1, 0, 16
	pe.Parent = a
	pe:Emit(26)
	task.delay(5, function() pe.Enabled = false end)
	Debris:AddItem(a, 7)
end
return B

-- (numbers 1) Jan 1 2027
