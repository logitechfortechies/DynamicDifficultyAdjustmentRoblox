--!nocheck
-- TownWreck (ServerScriptService module, Dec 25 2026): what breaks in the new Ward, piece by piece.
-- Alex: "full destructions like cold war", "props like car bus truck, trees etc can be crushed and destroyed by vehicle as well as
-- anomalies and zombies". DestructionService owns blasts and bullets and asks this module first.
--   houses you can enter  : Models in WardDistricts.Town.Blocks, every wall/floor/inside wall is a Model with BK, F, HP
--                           wall -> real hole -> gone; when enough of one floor is gone the house comes down and leaves a mound
--   props (tag TownProp)  : attribute Prop = small | tree | pole | car | heavy | furn | train
-- Reinforced houses (the hospital in the story) get holes but never fall. Nothing under the ground breaks.
-- The client draws the show (TownClient): pieces thrown, trees and poles falling over.
local RS, SS, CS, Players = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage"), game:GetService("CollectionService"), game:GetService("Players")
local RunService = game:GetService("RunService")
local W = {}
local V3 = Vector3.new
local TPL = SS:WaitForChild("TownTemplates")
local K = require(SS:WaitForChild("TownKit"))
local town, blocks, scrap
local ctx -- { fx = RemoteEvent, noise = fn, hurtBox = fn }
-- (everything breaks 1, Jan 2 2027, Alex: "undestructible props there too", "breakable glasses")
--   wreck / stump / stone : go to pieces. arch / box / train : fold up first (and what is left can be blown apart). armor : a parked vehicle, burns out first
--   glass                 : the colliders with the attribute Glass. One bullet, a blast or a fist takes the pane, then you can shoot and look through
W.HP = { wreck = 520, small = 45, tree = 150, pole = 200, car = 420, heavy = 800, furn = 60, train = 1800, arch = 260, box = 1300, armor = 1500, stump = 130, stone = 300 }
local HARD = { heavy = true, wreck = true, train = true, arch = true, box = true, armor = true, stone = true, stump = true } -- bullets and fists do nothing to these
local FOLD = { arch = 0.05, box = 0.5, train = 0.55 }
local RIM = { TK_Win = "TK_RimWin", TK_WinB = "TK_RimWinB", TK_Shop = "TK_RimShop", TK_Balcony = "TK_RimBalcony", TK_Door = "TK_RimDoor" }
local NEXT = { wall = { "TK_HoleA", "TK_HoleB" }, inner = { "TK_InHole" }, floor = { "TK_FloorHole" }, roof = { "TK_FloorHole" } }
local STAGE2 = { wall = 260, inner = 90, floor = 300, roof = 300 }
local CRUSHED = { HK_Sedan = "TD_Sedan", HK_Hatch = "TD_Hatch", HK_Van = "TD_Van", HK_BoxTruck = "TD_BoxTruck", HK_Bus = "TD_Bus" }
local rnd = Random.new()

local B = {}      -- house -> state
local pieces = {} -- piece model -> { house, kind, floor, hp, stage, orig }
local op = OverlapParams.new() -- what a blast, a tank and a horde can touch: the town, and props that stand outside of it (parked tanks)
local props = {}  -- prop model -> { hp, kind, orig, down }
local function skinParts(m, skin)
	local s = skin and K.SKIN[skin]
	if not s then return end
	for _, d in ipairs(m:GetDescendants()) do if d:IsA("MeshPart") and d.Name == "Skin" then K.dress(d, s) end end
end
local function spawnPiece(name, cf, parent, skin)
	local m = TPL[name]:Clone()
	m:PivotTo(cf)
	skinParts(m, skin)
	m.Parent = parent
	return m
end
---------------------------------------------------------------- glass
local panes = {} -- { collider, piece }
local function regGlass(m) for _, p in ipairs(m:GetChildren()) do if p:GetAttribute("Glass") then table.insert(panes, { p, m }) end end end
local function show(list) if #list > 0 then ctx.fx:FireAllClients({ kind = "glass", pos = list[1].cf.Position, list = list }) end end
-- takes the glass out of one piece of wall. dir = the way the shards fly. Returns what the client has to draw
local function smash(m, dir)
	if m:GetAttribute("GlassOut") or not RIM[m.Name] then return end
	m:SetAttribute("GlassOut", true)
	local cf, size
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			if d:GetAttribute("Glass") then d.CanCollide, d.CanQuery = false, false cf, size = d.CFrame, d.Size
			elseif d.Name == "Glass" and d.Transparency < 1 then d:SetAttribute("T0", d.Transparency) d.Transparency = 1 if not cf then cf, size = d.CFrame, d.Size end end
		end
	end
	local t = TPL:FindFirstChild(RIM[m.Name])
	if t then local r = t:Clone() r.Name = "GlassRim" r:PivotTo(m:GetPivot()) r.Parent = m end
	return cf and { cf = cf, size = size, dir = dir } or nil
end
local function mend(m)
	if not m:GetAttribute("GlassOut") then return end
	m:SetAttribute("GlassOut", nil)
	local r = m:FindFirstChild("GlassRim") if r then r:Destroy() end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			if d:GetAttribute("Glass") then d.CanCollide, d.CanQuery = true, true
			elseif d:GetAttribute("T0") then d.Transparency = d:GetAttribute("T0") d:SetAttribute("T0", nil) end
		end
	end
end
-- cars, the bus stop, the phone box, the houses that are one piece
function W.looseGlass(m, dir, all)
	if m:GetAttribute("GlassOut") then return end
	local list = {}
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("MeshPart") and (d.Name == "CarGlass" or d.Name == "Glass" and (all or not m:FindFirstChild("CarGlass", true))) and d.Transparency < 1 then
			d:SetAttribute("T0", d.Transparency) d:SetAttribute("C0", d.Color)
			if d.Name == "CarGlass" then d.Material, d.Color, d.Transparency = Enum.Material.Fabric, Color3.fromRGB(9, 9, 10), 0 else d.Transparency = 1 end
			table.insert(list, { cf = d.CFrame, size = d.Size, dir = dir })
		end
	end
	if #list > 0 then m:SetAttribute("GlassOut", true) show(list) end
end
function W.mendLoose(m)
	if not m:GetAttribute("GlassOut") then return end
	m:SetAttribute("GlassOut", nil)
	for _, d in ipairs(m:GetDescendants()) do if d:IsA("MeshPart") and d:GetAttribute("T0") then d.Transparency, d.Color = d:GetAttribute("T0"), d:GetAttribute("C0") if d.Name == "CarGlass" then d.Material = Enum.Material.Glass end d:SetAttribute("T0", nil) d:SetAttribute("C0", nil) end end
end
local function skinColor(skin) local s = K.SKIN[skin or "ash"] or K.SKIN.ash return s[2] end

---------------------------------------------------------------- houses
local function regHouse(m)
	if B[m] then return end
	local st = { model = m, pieces = {}, floors = {}, skin = m:GetAttribute("Skin"), base = m:GetAttribute("Base"), size = m:GetAttribute("Size"), resist = m:GetAttribute("Reinforced") == true }
	B[m] = st
	for _, p in ipairs(m:GetChildren()) do
		local k = p:IsA("Model") and p:GetAttribute("BK")
		if k then
			local rec = { house = st, kind = k, floor = p:GetAttribute("F") or 1, hp = p:GetAttribute("HP") or 300, stage = 0, model = p, home = p:GetPivot() }
			pieces[p] = rec
			table.insert(st.pieces, rec)
			regGlass(p)
			if k == "wall" or k == "post" then
				local f = st.floors[rec.floor] or { n = 0, lost = 0 }
				st.floors[rec.floor] = f
				f.n += k == "post" and 1.5 or 1
			end
		end
	end
end
local function pieceOf(part)
	local m = part.Parent
	while m and m ~= workspace do
		if pieces[m] then return pieces[m] end
		m = m.Parent
	end
end
local function propOf(part)
	local m = part.Parent
	while m and m ~= workspace do
		if props[m] then return m, props[m] end
		m = m.Parent
	end
end
W.pieceOf, W.propOf = pieceOf, propOf

local collapse
local function advance(rec, pos, big)
	local st = rec.house
	local old = rec.model
	if rec.stage == 0 then rec.orig = old end
	local cf = old:GetPivot()
	if RIM[old.Name] then show({ smash(old) }) end
	rec.stage += 1
	local nxt = NEXT[rec.kind]
	local new
	if rec.stage == 1 and nxt then
		new = spawnPiece(nxt[rnd:NextInteger(1, #nxt)], cf, st.model, st.skin)
		rec.hp = STAGE2[rec.kind]
	elseif rec.kind == "wall" then new = spawnPiece("TK_Gone", cf, st.model, st.skin) rec.hp = math.huge
	else rec.hp = math.huge end
	pieces[old] = nil
	if rec.stage == 1 then old.Parent = nil else old:Destroy() end
	rec.model = new
	if new then new:SetAttribute("BK", rec.kind) pieces[new] = rec end
	ctx.fx:FireAllClients({ kind = "piece", pos = pos or cf.Position + V3(0, 6, 0), color = skinColor(st.skin), n = big and 14 or 8 })
	local f = st.floors[rec.floor]
	if f and (rec.kind == "wall" or rec.kind == "post") then
		f.lost += rec.kind == "post" and 1.5 or (rec.stage == 1 and 0.55 or 0.45)
		if not st.down and not st.resist and f.lost / f.n > 0.58 then collapse(st) end
	end
end
function W.hitPiece(rec, dmg, pos, big)
	if rec.house.down or rec.kind == "stair" or rec.hp == math.huge then return end
	rec.hp -= dmg
	if rec.hp <= 0 then
		local rest = -rec.hp
		advance(rec, pos, big)
		if big and rest > (rec.hp or 0) and rec.stage == 1 then advance(rec, pos, big) end -- a tank shell takes the whole panel
	end
end

-- a mound the size of the house. Meshes are stretched, the shape stays rubble
function W.mound(cf, sx, sz, skin, h)
	local big = sx * sz > 900
	local m = TPL[big and "TK_RubbleL" or "TK_RubbleS"]:Clone()
	local k = V3(sx / (big and 48 or 26), h or 1, sz / (big and 36 or 22))
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then local p, r = d.CFrame.Position, d.CFrame.Rotation d.Size = r:VectorToObjectSpace(r:VectorToWorldSpace(d.Size)) * V3(k.X, k.Y, k.Z) d.CFrame = CFrame.new(p * k) * r end
	end
	m:PivotTo(cf)
	skinParts(m, skin)
	return m
end
collapse = function(st)
	st.down = true
	local m, t0 = st.model, workspace:GetServerTimeNow()
	local cf, sz = m:GetBoundingBox()
	ctx.fx:FireAllClients({ kind = "collapse", model = m, t0 = t0, dur = 3.4, cf = cf, size = sz, color = skinColor(st.skin) })
	ctx.noise(cf.Position, 280)
	task.delay(1.2, function() for _, p in ipairs(m:GetDescendants()) do if p:IsA("BasePart") and p.Name == "Collider" then p.CanCollide = false end end end)
	task.delay(3.4, function()
		ctx.hurtBox(cf * CFrame.new(0, -sz.Y / 2 + 9, 0), V3(sz.X + 4, 22, sz.Z + 4))
		st.home = m.Parent
		m.Parent = scrap
		-- what stood inside goes with it: chests, notes, safes
		st.inside = {}
		local sec = workspace:FindFirstChild("WardSecrets")
		for _, f in ipairs({ workspace:FindFirstChild("LootContainers"), sec and sec:FindFirstChild("Files"), sec and sec:FindFirstChild("Safes") }) do
			for _, x in ipairs(f:GetChildren()) do
				local l = cf:PointToObjectSpace(x:GetPivot().Position)
				if math.abs(l.X) < sz.X / 2 and math.abs(l.Y) < sz.Y / 2 + 2 and math.abs(l.Z) < sz.Z / 2 then table.insert(st.inside, { x, f }) x.Parent = scrap end
			end
		end
		st.ruin = W.mound(st.base * CFrame.new(0, 0.2, 0), st.size.X + 5, st.size.Z + 5, st.skin, 0.9 + st.size.Y * 0.012)
		st.ruin.Name = "Ruin_" .. m.Name
		st.ruin.Parent = workspace:FindFirstChild("Ruins") or workspace
		st.downAt = os.clock()
	end)
end
function W.restoreHouse(st)
	if st.ruin then st.ruin:Destroy() st.ruin = nil end
	for _, f in pairs(st.floors) do f.lost = 0 end
	for _, rec in ipairs(st.pieces) do
		if rec.stage > 0 then
			if rec.model then pieces[rec.model] = nil rec.model:Destroy() end
			rec.model, rec.stage, rec.hp = rec.orig, 0, rec.orig:GetAttribute("HP") or 300
			pieces[rec.model] = rec
			rec.model.Parent = st.model
		else rec.hp = rec.model:GetAttribute("HP") or 300 end
		mend(rec.model)
	end
	for _, p in ipairs(st.model:GetDescendants()) do if p:IsA("BasePart") and p.Name == "Collider" then p.CanCollide = true end end -- (the panes too: every one is whole again)
	st.model.Parent = blocks
	for _, x in ipairs(st.inside or {}) do x[1].Parent = x[2] end
	st.inside = nil
	st.down, st.downAt = false, nil
end

---------------------------------------------------------------- props
local function regProp(m)
	if props[m] or not m:IsDescendantOf(workspace) then return end
	local k = m:GetAttribute("Prop") or "small"
	if town and not m:IsDescendantOf(town) then op:AddToFilter(m) if W.rp then W.rp:AddToFilter(m) end end
	props[m] = { hp = W.HP[k] or 45, max = W.HP[k] or 45, kind = k, home = m.Parent, pivot = m:GetPivot(), left = nil, spawned = m:GetAttribute("Left") == true }
end
-- what stays behind when something breaks is a prop too: it can be blown apart, and it is gone when the real one comes back
local function leave(st, c, kind) c:SetAttribute("Left", true) c:SetAttribute("Prop", kind) CS:AddTag(c, "TownProp") st.left = c end
local function clearLeft(st) local c = st.left if c then local q = props[c] if q and q.left then clearLeft(q) end props[c] = nil c:Destroy() st.left = nil end end
-- folded up: k = how much of the height is left
local function fold(m, k)
	local c = m:Clone()
	for _, t in ipairs(c:GetTags()) do c:RemoveTag(t) end
	local base = c:GetPivot()
	for _, d in ipairs(c:GetDescendants()) do
		if d:IsA("Light") or d:IsA("SurfaceGui") or d:IsA("BillboardGui") or d:IsA("ParticleEmitter") then d:Destroy()
		elseif d:IsA("BasePart") and d.Name ~= "Root" then
			local l = base:ToObjectSpace(d.CFrame)
			local up = l.Rotation:VectorToObjectSpace(V3(0, 1, 0))
			d.Size = V3(math.max(d.Size.X * (1 - (1 - k) * math.abs(up.X)), 0.06), math.max(d.Size.Y * (1 - (1 - k) * math.abs(up.Y)), 0.06), math.max(d.Size.Z * (1 - (1 - k) * math.abs(up.Z)), 0.06))
			d.CFrame = base * CFrame.new(l.X * 1.03, l.Y * k, l.Z * 1.01) * CFrame.Angles(math.rad(rnd:NextNumber(-1.5, 1.5)), 0, math.rad(rnd:NextNumber(-3, 3))) * l.Rotation
			if k < 0.3 then d.CanCollide, d.CanQuery = false, false end
			if d:GetAttribute("T0") == nil and (d.Name == "CarGlass" or d.Name == "Glass") then d.Transparency = 1 end
		end
	end
	return c
end
local BURNT = Color3.fromRGB(38, 34, 31)
local function burnt(m)
	local c = m:Clone()
	for _, t in ipairs(c:GetTags()) do c:RemoveTag(t) end
	for _, d in ipairs(c:GetDescendants()) do
		if d:GetAttribute("Patch") then d:ClearAllChildren() d.Transparency = 1
		elseif d:IsA("SurfaceAppearance") then d:Destroy()
		elseif d:IsA("MeshPart") and d.Transparency < 1 then d.TextureID = "" d.Color = BURNT:Lerp(Color3.fromRGB(70, 48, 36), rnd:NextNumber() ^ 2) end
	end
	return c
end
local function bits(m, n, color) local cf, s = m:GetBoundingBox() for i = 1, n do ctx.fx:FireAllClients({ kind = "piece", pos = (cf * CFrame.new(s.X * (n > 1 and rnd:NextNumber(-0.4, 0.4) or 0), 0, s.Z * (n > 1 and ((i - 0.5) / n - 0.5) or 0))).Position, color = color, n = 7 }) end end
local function solid(m, on) for _, p in ipairs(m:GetDescendants()) do if p:IsA("BasePart") and (p.Name == "Collider" or p.CanCollide or p:GetAttribute("WasSolid")) then if not on then p:SetAttribute("WasSolid", p.CanCollide) p.CanCollide, p.CanQuery = false, false else p.CanCollide, p.CanQuery = p:GetAttribute("WasSolid") ~= false, true end end end end
local downList = {}
-- dir = the way it goes, how = "crush" (rolled over), "hit", "blast"
function W.breakProp(m, st, dir, how)
	if st.down then return end
	st.down = true
	dir = dir and (dir * V3(1, 0, 1)) or V3(rnd:NextNumber(-1, 1), 0, rnd:NextNumber(-1, 1))
	dir = dir.Magnitude > 0.05 and dir.Unit or V3(1, 0, 0)
	local cf = m:GetPivot()
	st.pivot = cf
	if not st.spawned then table.insert(downList, m) end
	st.downAt = os.clock()
	local crushed = st.kind == "car" and CRUSHED[m.Name]
	if st.kind == "wreck" or st.kind == "stump" or st.kind == "stone" then
		local metal = st.kind == "wreck"
		bits(m, metal and m:GetExtentsSize().Magnitude > 34 and 3 or 1, st.kind == "stump" and Color3.fromRGB(92, 66, 44) or metal and Color3.fromRGB(58, 56, 55) or Color3.fromRGB(120, 118, 110))
		if metal then ctx.fx:FireAllClients({ kind = "wreck", pos = cf.Position + V3(0, 2, 0), fire = how == "blast" }) end
		m.Parent = scrap
	elseif FOLD[st.kind] or st.kind == "armor" then
		local c = st.kind == "armor" and burnt(m) or fold(m, FOLD[st.kind])
		c.Name = m.Name .. "_Left"
		leave(st, c, "wreck")
		c.Parent = m.Parent
		m.Parent = scrap
		bits(c, st.kind == "armor" and 1 or 3, Color3.fromRGB(70, 68, 66))
		ctx.fx:FireAllClients({ kind = "wreck", pos = cf.Position + V3(0, 3, 0), fire = st.kind ~= "box" and how == "blast" })
	elseif crushed then
		local tint
		for _, d in ipairs(m:GetDescendants()) do if d.Name == "CarPaint" then tint = d.Color break end end
		local c = spawnPiece(crushed, cf, m.Parent)
		for _, d in ipairs(c:GetDescendants()) do if d.Name == "CarPaint" and tint then d.Color = tint:Lerp(Color3.new(0.1, 0.09, 0.08), 0.2) end end
		W.looseGlass(m, dir)
		leave(st, c, "wreck") -- it can still be pushed out of the way, or blown apart
		m.Parent = scrap
		ctx.fx:FireAllClients({ kind = "wreck", pos = cf.Position + V3(0, 3, 0), fire = how == "blast" })
	else
		solid(m, false)
		m:SetAttribute("Fall", dir)
		m:SetAttribute("FallAt", workspace:GetServerTimeNow())
		if st.kind == "tree" then
			local s = spawnPiece("TK_Stump", CFrame.new(cf.Position) * CFrame.Angles(0, rnd:NextNumber(0, 6), 0), m.Parent)
			leave(st, s, "stump")
		end
		task.delay(st.kind == "furn" and 6 or 26, function() if st.down and m.Parent ~= scrap then m.Parent = scrap end end)
	end
	ctx.noise(cf.Position, st.kind == "car" and 150 or 60)
end
function W.hitProp(m, st, dmg, dir, how)
	if st.down then return end
	if st.kind == "car" or st.kind == "small" and how ~= "crush" then W.looseGlass(m, dir) end
	st.hp -= dmg
	if st.hp <= 0 then W.breakProp(m, st, dir, how) end
end
function W.restoreProp(m)
	local st = props[m]
	if not st or st.spawned then return end
	W.mendLoose(m)
	st.hp = st.max
	if not st.down then return end
	clearLeft(st)
	m:SetAttribute("Fall", nil) m:SetAttribute("FallAt", nil)
	st.down, st.hp = false, st.max
	m:PivotTo(st.pivot)
	if st.kind ~= "car" then solid(m, true) end
	m.Parent = st.home
end
-- everything new: between two battles, or for the next squad
function W.rebuild()
	for _, st in pairs(B) do W.restoreHouse(st) end
	local all = {} for m in pairs(props) do table.insert(all, m) end
	for _, m in ipairs(all) do W.restoreProp(m) end
	table.clear(downList)
end
_G.TLN_RebuildTown = W.rebuild
_G.TLN_HitTown = function(part, dmg, pos, dir) -- something beats its way in (EnemyHunt), a soldier's bullet (SoldierBrain)
	if part:GetAttribute("Glass") then W.shot(part, pos, dir and -dir or V3(0, 0, 1), 1) return true end
	local rec = pieceOf(part)
	if rec and (rec.kind == "wall" or rec.kind == "inner") then W.hitPiece(rec, dmg, pos) return true end
	return false
end

---------------------------------------------------------------- what hits
op.FilterType = Enum.RaycastFilterType.Include
op.MaxParts = 220
function W.blast(pos, radius, power, attacker)
	if pos.Y < -6 then return end
	local seen, hits = {}, {}
	for _, p in ipairs(workspace:GetPartBoundsInRadius(pos, radius, op)) do
		if p.Name == "Collider" or p.CanCollide then
			local rec = pieceOf(p)
			local lp = p.CFrame:PointToObjectSpace(pos)
			local h = p.Size / 2
			local at = p.CFrame * V3(math.clamp(lp.X, -h.X, h.X), math.clamp(lp.Y, -h.Y, h.Y), math.clamp(lp.Z, -h.Z, h.Z))
			local d = (at - pos).Magnitude
			if rec then if not seen[rec] or d < seen[rec][1] then seen[rec] = { d, at } end
			else local m, st = propOf(p) if m and (not hits[m] or d < hits[m][1]) then hits[m] = { d, st } end end
		end
	end
	for rec, x in pairs(seen) do local k = math.clamp(1 - (x[1] / radius) ^ 1.6, 0.08, 1) W.hitPiece(rec, power * k, x[2], power >= 380) end
	-- the wave takes windows much further out than it takes walls
	local list, far = {}, radius * 1.7 + 4
	for _, q in ipairs(panes) do if #list < 16 and q[1].CanQuery and q[1]:IsDescendantOf(workspace) and (q[1].Position - pos).Magnitude < far then local way = q[1].Position - pos local e = smash(q[2], way.Magnitude > 0.1 and way.Unit or nil) if e then table.insert(list, e) end end end
	show(list)
	for m, x in pairs(hits) do local k = math.clamp(1 - (x[1] / radius) ^ 1.4, 0.15, 1) W.hitProp(m, x[2], power * k * 1.3, m:GetPivot().Position - pos, "blast") end
	if radius >= 14 and math.abs(pos.Y) < 5 and power >= 380 then ctx.fx:FireAllClients({ kind = "crater", pos = V3(pos.X, 0, pos.Z), r = math.clamp(radius / 26, 0.45, 0.9) }) end
end
-- true when the bullet hit something of ours
function W.shot(part, pos, normal, damage)
	if part:GetAttribute("Glass") then show({ smash(part.Parent, -normal) }) return true end
	local rec = pieceOf(part)
	if rec then W.hitPiece(rec, damage * (rec.kind == "inner" and 0.7 or 0.32), pos) return true end
	local m, st = propOf(part)
	if m then if not HARD[st.kind] then W.hitProp(m, st, damage * (st.kind == "car" and 0.25 or 0.6), -normal, "hit") end return true end
	return false
end

-- vehicles, big anomalies, hordes
local HEAVY = 2000 -- hit points from which a vehicle rolls over cars instead of pushing them
local function box(cf, size) return workspace:GetPartBoundsInBox(cf, size, op) end
local pushed = {}
local function shove(m, st, dir, amount)
	if os.clock() - (pushed[m] or 0) < 0.35 then return end
	pushed[m] = os.clock()
	local a = m:GetPivot()
	local side = a.Position:Cross(dir)
	local b = CFrame.new(a.Position + dir * amount) * (a - a.Position) * CFrame.Angles(0, math.rad(rnd:NextNumber(-16, 16)), 0)
	local t0 = os.clock()
	task.spawn(function() while m.Parent and not st.down do local k = math.min((os.clock() - t0) / 0.28, 1) m:PivotTo(a:Lerp(b, 1 - (1 - k) ^ 2)) if k >= 1 then break end RunService.Heartbeat:Wait() end end)
	ctx.fx:FireAllClients({ kind = "bump", pos = a.Position + V3(0, 2, 0) })
end
-- a tracked thing drives over a wreck: it goes flat and stops nobody
local function flatten(m)
	if m:GetAttribute("Flat") then return end
	m:SetAttribute("Flat", true)
	local base = m:GetPivot()
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") and p.Name ~= "Root" then
			if p.Name == "Collider" then p.CanCollide, p.CanQuery = false, false
			else
				local l = base:ToObjectSpace(p.CFrame)
				p.CFrame = base * CFrame.new(l.X, l.Y * 0.55, l.Z) * l.Rotation
				p.Size *= V3(1, 0.55, 1)
			end
		end
	end
	ctx.fx:FireAllClients({ kind = "wreck", pos = base.Position + V3(0, 2, 0) })
end
local function vehicles()
	local f = workspace:FindFirstChild("Vehicles")
	if not f then return end
	for _, v in ipairs(f:GetChildren()) do
		local ch = v:IsA("Model") and (v.PrimaryPart or v:FindFirstChild("Chassis"))
		if ch and ch:IsA("BasePart") and not ch.Anchored then
			local vel = ch.AssemblyLinearVelocity * V3(1, 0, 1)
			local sp = vel.Magnitude
			local seat = v:FindFirstChild("Seats") and v.Seats:FindFirstChild("DriveSeat")
			local push = sp <= 6 and seat and seat:IsA("VehicleSeat") and seat.Throttle ~= 0 -- nose against something, foot down
			if sp > 6 or push then
				local dir = push and (ch.CFrame.LookVector * V3(1, 0, 1)).Unit * seat.Throttle or vel.Unit
				if push then sp = 11 end
				local hp = v:GetAttribute("MaxHP") or v:GetAttribute("HP") or 1400
				local heavy = hp >= HEAVY or v:GetAttribute("Heavy") == true
				local size = v:GetAttribute("CrushBox") or V3(12, 9, 26)
				local at = CFrame.lookAt(ch.Position + dir * (size.Z * 0.5 + sp * 0.12), ch.Position + dir * 100) + V3(0, 2.5, 0)
				local done = {}
				for _, p in ipairs(box(at, V3(size.X, size.Y, 5 + sp * 0.28))) do
					local m, st = propOf(p)
					if m and not done[m] then
						done[m] = true
						if st.kind == "small" or st.kind == "furn" or st.kind == "pole" and sp > 14 or st.kind == "tree" and (heavy or sp > 20) then W.breakProp(m, st, dir, "crush")
						elseif st.kind == "stump" or st.kind == "stone" or st.kind == "arch" then if heavy then W.breakProp(m, st, dir, "crush") end
						elseif st.kind == "wreck" then if heavy then flatten(m) else shove(m, st, dir, math.clamp(sp * 0.2, 2, 6)) end
						elseif st.kind == "car" then if heavy then W.breakProp(m, st, dir, "crush") elseif sp > 10 then shove(m, st, dir, math.clamp(sp * 0.16, 2, 7)) W.hitProp(m, st, sp * 2.4, dir, "hit") end
						elseif st.kind == "heavy" and heavy then shove(m, st, dir, 4) W.hitProp(m, st, 160, dir, "hit")
						elseif st.kind == "heavy" and m:GetExtentsSize().Magnitude < 16 then shove(m, st, dir, push and 1.4 or 2) end -- a barrier scrapes aside, slowly
					elseif heavy and sp > 8 then
						local rec = pieceOf(p)
						if rec and not done[rec] and rec.floor == 1 and (rec.kind == "wall" or rec.kind == "inner" or rec.kind == "post") then done[rec] = true W.hitPiece(rec, 420, p.Position, false) end
					end
				end
			end
		end
	end
end
local BIG = { Tank = true, Brute = true, Boss = true }
local function anomalies(t)
	local f = workspace:FindFirstChild("Enemies")
	if not f then return end
	for i, e in ipairs(f:GetChildren()) do
		local r = e:FindFirstChild("HumanoidRootPart")
		if r and r.Position.Y > -6 then
			local ty = e:GetAttribute("EnemyType") or e:GetAttribute("Type") or (e:FindFirstChild("Type") and e.Type:IsA("ValueBase") and e.Type.Value)
			local big = BIG[ty] or e:GetAttribute("IsBoss") or e.Name:find("Boss") or e.Name:find("Brute")
			local vel = r.AssemblyLinearVelocity * V3(1, 0, 1)
			local look = r.CFrame.LookVector
			if big then
				local n = 0
				for _, p in ipairs(box(CFrame.lookAt(r.Position + look * 4, r.Position + look * 9), V3(9, 9, 8))) do
					local m, st = propOf(p)
					if p:GetAttribute("Glass") then show({ smash(p.Parent, look) })
					elseif m and not HARD[st.kind] and n < 2 then n += 1 if st.kind == "car" then shove(m, st, look, 5) W.hitProp(m, st, 150, look, "hit") else W.breakProp(m, st, look, "hit") end
					elseif not m and vel.Magnitude < 3 then local rec = pieceOf(p) if rec and n < 1 and (rec.kind == "wall" or rec.kind == "inner") then n += 1 W.hitPiece(rec, 120, p.Position) end end
				end
			elseif (i + t) % 3 == 0 and vel.Magnitude < 2.2 and e:GetAttribute("AIState") ~= "Idle" then -- stuck against something: beat on it
				local hit = workspace:Raycast(r.Position + V3(0, -0.6, 0), look * 5, W.rp)
				if hit then
					local m, st = propOf(hit.Instance)
					if hit.Instance:GetAttribute("Glass") then show({ smash(hit.Instance.Parent, look) })
					elseif m and not HARD[st.kind] then W.hitProp(m, st, st.kind == "car" and 26 or 16, look, "hit") ctx.fx:FireAllClients({ kind = "bump", pos = hit.Position, soft = true })
					else local rec = pieceOf(hit.Instance) if rec and (rec.kind == "inner" or rec.kind == "wall" and rec.stage == 0) then W.hitPiece(rec, 14, hit.Position) end end
				end
			end
		end
	end
end

function W.start(c)
	ctx = c
	local wd = workspace:WaitForChild("WardDistricts", 30)
	town = wd and wd:WaitForChild("Town", 10)
	if not town then return 0 end
	blocks = town:WaitForChild("Blocks", 10)
	scrap = SS:FindFirstChild("_TownScrap") or Instance.new("Folder")
	scrap.Name, scrap.Parent = "_TownScrap", SS
	op.FilterDescendantsInstances = { town }
	W.rp = RaycastParams.new() W.rp.FilterType, W.rp.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { town }
	for _, m in ipairs(blocks:GetChildren()) do regHouse(m) end
	for _, m in ipairs(CS:GetTagged("TownProp")) do regProp(m) end
	CS:GetInstanceAddedSignal("TownProp"):Connect(regProp)
	-- the hospital only holds in the story; in a war everything above the ground may go
	local function mode() local war = workspace:GetAttribute("MatchMode") == "War" for _, st in pairs(B) do st.resist = not war and st.model:GetAttribute("Reinforced") == true end end
	mode() workspace:GetAttributeChangedSignal("MatchMode"):Connect(mode)
	task.spawn(function() while true do task.wait(0.1) local ok, e = pcall(vehicles) if not ok then warn("[TownWreck] " .. tostring(e)) task.wait(3) end end end)
	task.spawn(function() local t = 0 while true do task.wait(0.4) t += 1 local ok, e = pcall(anomalies, t) if not ok then warn("[TownWreck] " .. tostring(e)) task.wait(3) end end end)
	-- open ward: things come back when nobody is near for a while
	task.spawn(function()
		while true do
			task.wait(20)
			if workspace:GetAttribute("MatchMode") == "War" or workspace:GetAttribute("MatchMode") == "Campaign" then continue end
			local function far(p, r) for _, q in ipairs(Players:GetPlayers()) do local x = q.Character and q.Character:FindFirstChild("HumanoidRootPart") if x and (x.Position - p).Magnitude < r then return false end end return true end
			for _, st in pairs(B) do if st.down and st.ruin and os.clock() - (st.downAt or 0) > 480 and far(st.base.Position, 170) then W.restoreHouse(st) end end
			for i = #downList, 1, -1 do local m = downList[i] local st = props[m] if not st or not st.down then table.remove(downList, i) elseif os.clock() - st.downAt > 420 and far(st.pivot.Position, 130) then W.restoreProp(m) table.remove(downList, i) end end
		end
	end)
	local n = 0
	for _ in pairs(pieces) do n += 1 end
	local q = 0
	for _ in pairs(props) do q += 1 end
	print(("[TownWreck] %d pieces, %d props can break"):format(n, q))
	return n
end
return W

-- (hunt 1) Dec 25 2026
-- (everything breaks 1) Jan 2 2027
