--!nocheck
-- GunshipService (server, match & Tokyo Death Highway Endless place) - Nov 23 2026 / Dec 21 Highway Upgrade
-- "Raijin 1-1": a JGSDF armed Kestrel (stub wings, eight Hellfire-style missiles, chin gun) that
-- answers the ward's radio. A sortie: fly in, hover with a clear line of fire, put three missiles into
-- a building the dead are crowding (enough to bring it down) and one into the thickest pack in the
-- street, rake anomalies with the chin gun, then leave. Explosions go through DestructionService.
--   call:  GameHooks.CallGunship:Fire(focusPos, reason)   or   _G.TLN_CallGunship(focusPos, reason)
--   EventDirector runs it as the GUNSHIP event; RunDirector calls the first one of each raid.
--   Workspace attribute GunshipBusy while one is up. Studio QA: Workspace attribute QA_Gunship = true.
-- Clients draw it all from GunshipPath + remote GunshipFx (sortie spec, missile launches, bursts).

local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local SS = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")

local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local PlaceConfig = require(Modules:WaitForChild("PlaceConfig"))
if not PlaceConfig.isMatch() then return end
local Path = require(Modules:WaitForChild("GunshipPath"))

local Remotes = HG:WaitForChild("Remotes")
local fx = Remotes:FindFirstChild("GunshipFx") or Instance.new("RemoteEvent")
fx.Name = "GunshipFx"
fx.Parent = Remotes
local gameHint = Remotes:WaitForChild("GameHint")
local hooks = SS:WaitForChild("GameHooks")
local callHook = hooks:FindFirstChild("CallGunship") or Instance.new("BindableEvent")
callHook.Name = "CallGunship"
callHook.Parent = hooks

local APPROACH, HOLD, EXIT = 10, 15, 9
local MISSILE = { radius = 14, damage = 260, kind = "missile", hurtPlayers = 25 }
local GUN_DMG = 26

local function now() return workspace:GetServerTimeNow() end
local function flat(v) return Vector3.new(v.X, 0, v.Z) end

local function isEndless()
	return workspace:GetAttribute("PlaceMode") == "Endless" or workspace:GetAttribute("MatchMode") == "Endless" or game.PlaceId == 85800212472359
end

local function hintAll(text, kind)
	local endless = isEndless()
	for _, p in ipairs(Players:GetPlayers()) do
		if endless or p:GetAttribute("InGame") == true then gameHint:FireClient(p, text, kind or "info") end
	end
end

local function roots()
	local list = {}
	local endless = isEndless()
	for _, p in ipairs(Players:GetPlayers()) do
		local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if r and (endless or p:GetAttribute("InGame") == true) then table.insert(list, r) end
	end
	return list
end

local function enemies()
	local list = {}
	local f = workspace:FindFirstChild("Enemies")
	if not f then return list end
	for _, e in ipairs(f:GetChildren()) do
		local h = e:FindFirstChildOfClass("Humanoid")
		local r = e:FindFirstChild("HumanoidRootPart")
		if h and r and h.Health > 0 then table.insert(list, { e, h, r }) end
	end
	return list
end

local function nearestSurvivor(pos)
	local best = math.huge
	for _, r in ipairs(roots()) do best = math.min(best, (r.Position - pos).Magnitude) end
	return best
end

-- line of fire: nothing solid between a and b (apart from `ignore`)
local losParams = RaycastParams.new()
losParams.FilterType = Enum.RaycastFilterType.Exclude
local function clear(a, b, ignore)
	local ex = { workspace:FindFirstChild("Enemies"), workspace:FindFirstChild("Allies"), workspace:FindFirstChild("DestructionFX") }
	for _, r in ipairs(roots()) do table.insert(ex, r.Parent) end
	if ignore then table.insert(ex, ignore) end
	losParams.FilterDescendantsInstances = ex
	local d = b - a
	local hit = workspace:Raycast(a, d * 0.97, losParams)
	return hit == nil, hit
end

local spaceParams = OverlapParams.new()
spaceParams.FilterType = Enum.RaycastFilterType.Exclude
local function roomAt(pos)
	spaceParams.FilterDescendantsInstances = { workspace:FindFirstChild("Enemies"), workspace:FindFirstChild("Allies"), workspace.Terrain }
	for _, p in ipairs(workspace:GetPartBoundsInRadius(pos, 30, spaceParams)) do
		if p.CanCollide and p.Transparency < 1 or p.CanCollide and p.CanQuery then return false end
	end
	return true
end

-- the building to hit: dead crowding it, 50-220 studs from survivors, nobody inside it
local function pickBuilding(focus)
	local B = _G.TLN_Buildings and _G.TLN_Buildings()
	if not B then return nil end
	local list = enemies()
	local best, bestScore
	for m, st in pairs(B) do
		if not st.down and not st.resist and m:IsDescendantOf(workspace) then
			local cf, sz = m:GetBoundingBox()
			local d = flat(cf.Position - focus).Magnitude
			if d >= 50 and d <= 220 and nearestSurvivor(cf.Position) > math.max(sz.X, sz.Z) * 0.5 + 14 then
				local n = 0
				for _, x in ipairs(list) do
					if flat(x[3].Position - cf.Position).Magnitude < math.max(sz.X, sz.Z) * 0.5 + 30 then n += 1 end
				end
				local score = n * 3 + math.random() * 4 - sz.Y / 90 - math.abs(d - 120) / 60
				if not bestScore or score > bestScore then best, bestScore = m, score end
			end
		end
	end
	return best
end

-- three aim points up the facade that faces the street
local function facadePoints(m)
	local cf, sz = m:GetBoundingBox()
	local pv = m:GetPivot()
	local look = flat(pv.LookVector).Unit
	local right = flat(pv.RightVector).Unit
	local depth = math.abs(sz.Z * cf.LookVector:Dot(look)) + math.abs(sz.X * cf.RightVector:Dot(look))
	local width = math.abs(sz.Z * cf.LookVector:Dot(right)) + math.abs(sz.X * cf.RightVector:Dot(right))
	local bottom = cf.Position.Y - sz.Y / 2
	local front = Vector3.new(cf.X, bottom, cf.Z) + look * (depth / 2 + 0.6)
	local h = math.min(sz.Y, 120)
	return {
		front + Vector3.new(0, h * 0.28, 0) + right * (width * 0.2),
		front + Vector3.new(0, h * 0.55, 0) - right * (width * 0.2),
		front + Vector3.new(0, h * 0.4, 0),
	}, look, front, sz
end

-- a hover spot with a clear line of fire to the facade
local function hoverFor(m, pts, look, front, sz)
	local mid = pts[3]
	for _, ang in ipairs({ 0, 35, -35, 65, -65 }) do
		local dir = (CFrame.Angles(0, math.rad(ang), 0) * look)
		for _, dist in ipairs({ 140, 110, 170 }) do
			for _, up in ipairs({ 55, 90, 130, 175 }) do
				local hov = mid + dir * dist + Vector3.new(0, up, 0)
				if roomAt(hov) then
					local ok = true
					for _, p in ipairs(pts) do
						if not clear(hov, p, m) then ok = false break end
					end
					if ok then return hov end
				end
			end
		end
	end
	return mid + look * 150 + Vector3.new(0, 140, 0)
end

-- the thickest pack of anomalies near the survivors, not near anyone friendly
local function packTarget(focus)
	local list = enemies()
	local best, bestN
	local maxDist = isEndless() and 280 or 150
	for _, x in ipairs(list) do
		local p = x[3].Position
		local d = flat(p - focus).Magnitude
		if d > 20 and d < maxDist and nearestSurvivor(p) > 18 then
			local n = 0
			for _, y in ipairs(list) do if (y[3].Position - p).Magnitude < 10 then n += 1 end end
			if not bestN or n > bestN then best, bestN = p, n end
		end
	end
	return best, bestN or 0
end

-- the cluster of anomalies closest to the focus point: what admin strikes hunt
local function nearestPack(focus)
	local list = enemies()
	local best, bestD
	for _, x in ipairs(list) do
		local p = x[3].Position
		local d = flat(p - focus).Magnitude
		if not bestD or d < bestD then best, bestD = p, d end
	end
	if not best then return nil, 0 end
	local n = 0
	local c = Vector3.zero
	for _, y in ipairs(list) do
		if (y[3].Position - best).Magnitude < 14 then n += 1; c += y[3].Position end
	end
	if n == 0 then return nil, 0 end
	return c / n, n
end

local active = 0

-- opts.force: run even while another sortie is up (admin command - any time)
-- opts.nearest: hunt the anomaly cluster closest to the focus instead of a building
local function sortie(focus, reason, opts)
	opts = opts or {}
	if active > 0 and not opts.force then return false end
	if typeof(focus) ~= "Vector3" then
		local rs = roots()
		if #rs == 0 then return false end
		focus = rs[math.random(1, #rs)].Position
	end
	-- where pack shots aim as the sortie goes on: the thickest pack (events)
	-- or the nearest cluster (admin strikes)
	local function retarget()
		if opts.nearest then return (nearestPack(focus)) end
		return (packTarget(focus))
	end
	local target = (not opts.nearest and not opts.highwayStrike) and pickBuilding(focus) or nil
	local pts, look, front, sz
	if target then pts, look, front, sz = facadePoints(target) end
	local pack = retarget()
	if not target and not pack then
		if opts.highwayStrike or isEndless() then
			pack = Vector3.new(focus.X, math.max(3, focus.Y), focus.Z - 70)
		else
			return false
		end
	end
	active += 1
	workspace:SetAttribute("GunshipBusy", true)
	local aimAt = target and pts[3] or pack
	-- (Dec 11 2026) a building target with no pack in the street left pack nil here (error, no sortie);
	-- awayP is only used when there is no building, so an empty one is fine then
	local awayP = pack and flat(pack - focus) or Vector3.zero
	awayP = awayP.Magnitude > 1 and awayP.Unit or Vector3.new(1, 0, 0)
	local hold = target and hoverFor(target, pts, look, front, sz) or (pack + Vector3.new(0, 110, 0) + awayP * 80)
	local away = flat(hold - focus)
	away = away.Magnitude > 1 and away.Unit or Vector3.new(1, 0, 0)
	local side = Vector3.new(-away.Z, 0, away.X)
	local spec = {
		t0 = now() + 1.5, approach = APPROACH, holdDur = HOLD, exitDur = EXIT,
		entry = hold + (away * 0.6 + side * 0.8).Unit * 520 + Vector3.new(0, 60, 0),
		hold = hold,
		exit = hold + (away * 0.7 - side * 0.7).Unit * 620 + Vector3.new(0, 90, 0),
		focus = aimAt,
		id = math.random(1, 1e9),
	}
	fx:FireAllClients({ kind = "sortie", spec = spec })
	hintAll("RAIJIN 1-1: \"Gunship inbound. Danger close - get off the street!\"", "locked")
	if _G.ReportEnemyNoise then pcall(_G.ReportEnemyNoise, hold, 200) end
	local tA = spec.t0 + APPROACH
	-- shot plan: three into the building (enough to drop it), one into the pack, gun bursts between
	local shots = {}
	if target then
		for i = 1, 3 do table.insert(shots, { t = tA + 1.2 + (i - 1) * 2.1, kind = "bldg", i = i }) end
		table.insert(shots, { t = tA + 7.6, kind = "finish" }) -- finishes the building if it still stands
		table.insert(shots, { t = tA + 9.8, kind = "pack" })
	else
		-- no building to work over: straight into the pack - admin strikes saturate it
		for _, t in ipairs(opts.nearest and { 2, 4.5, 7, 9.5 } or { 2, 5 }) do
			table.insert(shots, { t = tA + t, kind = "pack" })
		end
	end
	workspace:SetAttribute("GunshipHold", hold)
	workspace:SetAttribute("GunshipAim", aimAt)
	local bursts = { tA + 2.4, tA + 5.6, tA + 10, tA + 12.4 }
	local rail = 0
	local function standing()
		return target and target:IsDescendantOf(workspace) and not target:GetAttribute("Collapsing")
	end
	local function launch(s)
		if s.kind == "finish" and not standing() then return end
		rail = rail % 8 + 1
		local tl = now()
		local from = Path.rail(spec, tl, Path.FIRE_ORDER[rail])
		local to
		if (s.kind == "bldg" or s.kind == "finish") and standing() then
			-- the aim point this rail can actually see (rails sit up to 13 studs off the hover point)
			local order = { pts[s.i or 3], pts[1], pts[2], pts[3] }
			for _, p in ipairs(order) do
				if clear(from, p, target) then to = p break end
			end
			to = to or order[1]
		else
			to = retarget() or (target and pts[3]) or pack
		end
		if not to then return end
		local ok, hit = clear(from, to, target)
		if not ok and hit then to = hit.Position end
		local dur = (to - from).Magnitude / Path.MISSILE_SPEED
		fx:FireAllClients({ kind = "missile", id = spec.id, rail = Path.FIRE_ORDER[rail], from = from, to = to, t = tl, dur = dur })
		task.delay(dur, function()
			local opts = table.clone(MISSILE)
			local B = _G.TLN_Buildings and _G.TLN_Buildings()
			local st = B and target and B[target]
			opts.building = math.max(700, st and st.max * 0.36 or 0)
			if _G.TLN_Explode then _G.TLN_Explode(to, opts) end
		end)
	end
	local function burst(t)
		local at = retarget()
		if not at then return end
		local from = Path.nose(spec, t)
		if not clear(from, at) then return end
		fx:FireAllClients({ kind = "burst", id = spec.id, to = at, t = t, dur = 1.1 })
		for k = 0, 3 do
			task.delay(0.25 + k * 0.25, function()
				for _, x in ipairs(enemies()) do
					if (x[3].Position - at).Magnitude < 7 then
						x[1]:SetAttribute("LastHitZone", "Torso")
						x[2]:TakeDamage(GUN_DMG)
					end
				end
			end)
		end
	end
	local events = {}
	for _, s in ipairs(shots) do table.insert(events, { t = s.t, f = function() launch(s) end }) end
	for _, t in ipairs(bursts) do table.insert(events, { t = t, f = function() burst(t) end }) end
	table.sort(events, function(a, b) return a.t < b.t end)
	task.spawn(function()
		for _, e in ipairs(events) do
			local w = e.t - now()
			if w > 0 then task.wait(w) end
			pcall(e.f)
		end
		local _, _, tC = Path.times(spec)
		local w = tC - now()
		if w > 0 then task.wait(w) end
		hintAll("RAIJIN 1-1: \"Winchester on Hellfires. Returning to base.\"", "info")
		active -= 1
		if active <= 0 then
			active = 0
			workspace:SetAttribute("GunshipBusy", nil)
			workspace:SetAttribute("GunshipHold", nil)
			workspace:SetAttribute("GunshipAim", nil)
		end
	end)
	return true
end

callHook.Event:Connect(function(focus, reason, opts) sortie(focus, reason, opts) end)
_G.TLN_CallGunship = sortie
-- admin strike: any time (even while another sortie is up) and it hunts the
-- anomaly cluster nearest to the focus point instead of a building
_G.TLN_AdminGunship = function(focus, reason)
	return sortie(focus, reason or "admin command", { force = true, nearest = true })
end

if RunService:IsStudio() then
	workspace:GetAttributeChangedSignal("QA_Gunship"):Connect(function()
		if workspace:GetAttribute("QA_Gunship") then
			workspace:SetAttribute("QA_Gunship", nil)
			print("[GunshipService] QA sortie: " .. tostring(sortie(nil, "qa")))
		end
	end)
end

print("[GunshipService] Active - Raijin 1-1 on call")
