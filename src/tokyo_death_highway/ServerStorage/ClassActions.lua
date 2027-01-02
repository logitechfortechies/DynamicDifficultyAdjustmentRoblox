--!nocheck
-- ClassActions (ServerStorage, Dec 25 2026): what the classes can do, server side. The WAR mode (WarService) and the nation classes of
-- the lobby (RosterService, in the Highway and the Ward) use the same functions, so a tool works the same everywhere.
--   local USE = require(ServerStorage.ClassActions)(ctx)      USE[id](player, at, root, a, b) -> nil when it worked, or why not
--   ctx = { fx = RemoteEvent, side(p), people(p) roots of your own side, foes(p) roots of the others, friend(p, model), over(),
--           ammo(p) { { id, how many } }, hint(p, text), hurt = what a shell does to a player, buildTime = seconds a wall stands,
--           guns(p) the howitzers of your side (or nil), home(p) where your side starts (or nil) }
local Players, RS, SS = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
local Debris = game:GetService("Debris")
local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local War = require(Modules:WaitForChild("WarConfig"))
local Perk = require(Modules:WaitForChild("NationPerk"))
local ServerInventory = require(Modules:WaitForChild("ServerInventory"))
local hooks = SS:WaitForChild("GameHooks")
local function now() return workspace:GetServerTimeNow() end
local function flat(v) return Vector3.new(v.X, 0, v.Z) end

return function(ctx)
	local fxRE, hint = ctx.fx, ctx.hint
	local ground = RaycastParams.new()
	ground.FilterType, ground.RespectCanCollide = Enum.RaycastFilterType.Exclude, true
	local function floorAt(p)
		local ex = {}
		for _, n in ipairs({ "Enemies", "Allies", "Neutrals", "Vehicles", "WarFx" }) do local f = workspace:FindFirstChild(n) if f then ex[#ex + 1] = f end end
		for _, q in ipairs(Players:GetPlayers()) do if q.Character then ex[#ex + 1] = q.Character end end
		ground.FilterDescendantsInstances = ex
		local h = workspace:Raycast(p + Vector3.new(0, 6, 0), Vector3.new(0, -30, 0), ground)
		return h and h.Position or p, h
	end
	local fxFolder = workspace:FindFirstChild("WarFx") or Instance.new("Folder")
	fxFolder.Name, fxFolder.Parent = "WarFx", workspace
	local function anchor(pos)
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency, p.Size, p.Position = true, false, false, false, 1, Vector3.one, pos
		p.Parent = fxFolder
		return p
	end
	local function boom(at, r, dmg, by)
		if _G.TLN_Explode then _G.TLN_Explode(at, { radius = r, damage = dmg, building = 520, hurtPlayers = ctx.hurt or 95, kind = "missile", player = by, noise = 260 }) end
	end
	local pieces = RS:FindFirstChild("WarBuild") or Instance.new("Folder")
	pieces.Name, pieces.Parent = "WarBuild", RS
	local function showBuild(def)
		local m = pieces:FindFirstChild(def.id)
		if m then return m end
		for _, f in ipairs({ "OwnKitTemplates", "WardKitTemplates" }) do
			local t = SS:FindFirstChild(f) and SS[f]:FindFirstChild(def.model)
			if t then m = t:Clone() m.Name = def.id m.Parent = pieces return m end
		end
		return nil
	end
	for _, b in ipairs(War.BUILD) do showBuild(b) end
	local Eng = require(SS:WaitForChild("EngineerKit"))(ctx, fxFolder) -- the turret and the mine
	local USE = {}
	-- nobody sees who stands in it (EnemyBrain and SoldierBrain read SmokeUntil)
	function USE.smoke(p, at)
		local a = anchor(at + Vector3.new(0, 2, 0))
		a.Name = "Smoke"
		fxRE:FireAllClients("smoke", at, 14)
		Debris:AddItem(a, 14)
		task.spawn(function()
			for _ = 1, 26 do
				task.wait(0.5)
				for _, list in ipairs({ ctx.people(p), ctx.foes(p) }) do for _, r in ipairs(list) do
					if r.Parent and (r.Position - at).Magnitude < 15 then r.Parent:SetAttribute("SmokeUntil", now() + 0.9) end
				end end
			end
		end)
	end
	-- a box on the ground: heals, or gives ammo, to everyone of your side who stands near it
	local function dropBox(p, root, model, kind)
		local items = HG:FindFirstChild("InspectModels")
		local tpl = items and items:FindFirstChild(model)
		local pos = floorAt(root.Position + flat(root.CFrame.LookVector).Unit * 2.4)
		local box
		if tpl then
			box = tpl:Clone()
			if box:IsA("BasePart") then local m = Instance.new("Model") box.Parent = m m.PrimaryPart = box box = m end
			box.Name = "WarBox"
			for _, d in ipairs(box:GetDescendants()) do if d:IsA("BasePart") then d.Anchored, d.CanCollide, d.CanTouch, d.CastShadow = true, false, false, false end end
			box:PivotTo(CFrame.lookAt(pos, pos + flat(root.CFrame.LookVector)))
			local ok, bcf, size = pcall(function() return box:GetBoundingBox() end)
			if ok then box:PivotTo(box:GetPivot() + Vector3.new(0, pos.Y - (bcf.Position.Y - size.Y / 2), 0)) end
			box.Parent = fxFolder
		else box = anchor(pos) end
		local last = kind == "ammo" and 45 or War.BAG.time
		fxRE:FireAllClients("supply", pos, last, ctx.side(p), kind == "ammo" and "AMMO" or "MEDICAL BAG")
		task.spawn(function()
			for i = 1, last do
				task.wait(1)
				if ctx.over() or not p.Parent then break end
				for _, r in ipairs(ctx.people(p)) do
					if (r.Position - pos).Magnitude < 14 then
						local h = r.Parent:FindFirstChildOfClass("Humanoid")
						if kind == "heal" and h and h.Health > 0 then h.Health = math.min(h.MaxHealth, h.Health + War.BAG.heal) end
						local q = Players:GetPlayerFromCharacter(r.Parent)
						if kind == "ammo" and q and i % 4 == 0 then
							for _, e in ipairs(ctx.ammo(q)) do
								local lack = e[2] - (ServerInventory.GetTotalQuantity(q, e[1]) or 0)
								if lack > 0 and not War.NO_REFILL[e[1]] and not e[1]:find("^Rocket") then ServerInventory.AddItem(q, e[1], math.min(lack, math.ceil(e[2] / 3))) end
							end
							hooks.InventoryChanged:Fire(q)
						end
					end
				end
			end
			box:Destroy()
		end)
	end
	function USE.ammobox(p, _, root) dropBox(p, root, "AmmoBox", "ammo") end
	function USE.medbag(p, _, root) dropBox(p, root, "Medkit", "heal") end
	-- the tin: some health at once, faster legs for a while (the client reads WarFast)
	function USE.ration(p)
		local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if h then h.Health = math.min(h.MaxHealth, h.Health + 30) end
		p:SetAttribute("WarFast", now() + 10)
	end
	-- hands on somebody of your own side, player or soldier
	function USE.treat(p, _, root, who)
		local h = typeof(who) == "Instance" and who:IsA("Model") and who:FindFirstChildOfClass("Humanoid")
		local r = h and who:FindFirstChild("HumanoidRootPart")
		if not r or who == p.Character or h.Health <= 0 or not ctx.friend(p, who) or (r.Position - root.Position).Magnitude > 13 then return "NOBODY TO PATCH UP" end
		if h.Health >= h.MaxHealth then return "NOT HURT" end
		h.Health = math.min(h.MaxHealth, h.Health + 70)
		local q = Players:GetPlayerFromCharacter(who)
		if q then hint(q, p.DisplayName:upper() .. " PATCHED YOU UP", "info") end
	end
	-- what you see through the glasses, everyone on your side sees
	function USE.mark(p, at, root)
		local seen = {}
		local eye = root.Position + Vector3.new(0, 1.6, 0)
		local dir = (at - eye).Magnitude > 1 and (at - eye).Unit or root.CFrame.LookVector
		ground.FilterDescendantsInstances = { p.Character, workspace:FindFirstChild("Enemies"), workspace:FindFirstChild("WarFx"), workspace:FindFirstChild("SpellFx") }
		for _, r in ipairs(ctx.foes(p)) do
			local to = r.Position - eye
			if to.Magnitude < 620 and to.Unit:Dot(dir) > 0.996 and not workspace:Raycast(eye, to * 0.97, ground) then seen[#seen + 1] = r.Parent end
		end
		for _, v in ipairs(workspace:FindFirstChild("Vehicles") and workspace.Vehicles:GetChildren() or {}) do -- and what they drive
			local ch, s = v:FindFirstChild("Chassis"), v:GetAttribute("WarSide")
			if ch and not v:GetAttribute("Wreck") then
				local other = s ~= nil and s ~= ctx.side(p)
				for _, r in ipairs(other and {} or ctx.foes(p)) do local h = r.Parent and r.Parent:FindFirstChildOfClass("Humanoid") if h and h.SeatPart and h.SeatPart:IsDescendantOf(v) then other = true break end end
				local to = ch.Position + Vector3.new(0, 4, 0) - eye
				if other and to.Magnitude < 800 and to.Unit:Dot(dir) > 0.99 then
					local w = workspace:Raycast(eye, to * 0.97, ground)
					if not w or w.Instance:IsDescendantOf(v) then seen[#seen + 1] = v end
				end
			end
		end
		if #seen == 0 then return "" end
		local quick, slow = {}, {} -- the Great Nation is hard to keep an eye on
		for _, m in ipairs(seen) do
			local q = Players:GetPlayerFromCharacter(m)
			table.insert(q and Perk.of(q).mark and quick or slow, m)
		end
		for _, q in ipairs(Players:GetPlayers()) do if ctx.side(q) == ctx.side(p) then
			if #slow > 0 then fxRE:FireClient(q, "spot", slow, War.markTime(#seen)) end
			if #quick > 0 then fxRE:FireClient(q, "spot", quick, War.markTime(#seen) * Perk.PERK.Great.mark) end
		end end
	end
	-- the engineer: barriers and walls, and what is broken
	local builds = {} -- player -> { model, ... }
	function USE.build(p, at, root, what, yaw, turret)
		local def
		for _, b in ipairs(War.BUILD) do if b.id == what then def = b end end
		local tpl = def and showBuild(def)
		if not tpl or (def.turret and turret ~= true) then return "NOTHING TO BUILD WITH" end
		local pos, hit = floorAt(at)
		if (pos - root.Position).Magnitude > 17 or not hit or hit.Normal.Y < 0.86 then return "NOT HERE" end
		local m = tpl:Clone()
		m.Name = "WarBuild"
		local cf = CFrame.new(pos) * CFrame.Angles(0, math.rad(tonumber(yaw) or 0), 0)
		m:PivotTo(cf)
		local bcf, size = m:GetBoundingBox()
		m:PivotTo(m:GetPivot() + Vector3.new(0, pos.Y - (bcf.Position.Y - size.Y / 2) - 0.05, 0))
		local ov = OverlapParams.new()
		ov.FilterType, ov.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { fxFolder }
		bcf = m:GetBoundingBox()
		for _, q in ipairs(workspace:GetPartBoundsInBox(bcf, size * 0.9, ov)) do
			local ch = q:FindFirstAncestorOfClass("Model")
			if ch and ch:FindFirstChildOfClass("Humanoid") then return "SOMEONE IS STANDING THERE" end
		end
		for _, d in ipairs(m:GetDescendants()) do if d:IsA("BasePart") then d.Anchored = true end end
		m:SetAttribute("WarHP", def.hp)
		m:SetAttribute("WarMaxHP", def.hp)
		m:SetAttribute("WarSide", ctx.side(p))
		m.Parent = fxFolder
		if def.turret then Eng.sentry(p, m, def) end
		if ctx.buildTime then Debris:AddItem(m, ctx.buildTime) end
		if def.turret then return end -- (it does not count as one of the four)
		builds[p] = builds[p] or {}
		table.insert(builds[p], m)
		for i = #builds[p], 1, -1 do if not builds[p][i].Parent then table.remove(builds[p], i) end end
		while #builds[p] > War.BUILD_MAX do table.remove(builds[p], 1):Destroy() end
	end
	-- a turret of a place (Invasion): owner = Configuration, near = the place, to = where the enemy comes from. Looks for a free spot with a clear view
	function USE._guard(owner, near, to)
		local def
		for _, b in ipairs(War.BUILD) do if b.turret then def = b end end
		local tpl = def and showBuild(def)
		if not tpl then return nil end
		local ov = OverlapParams.new()
		ov.FilterType, ov.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { fxFolder, workspace:FindFirstChild("Enemies"), workspace:FindFirstChild("Vehicles") }
		local d = (to - near) * Vector3.new(1, 0, 1)
		local base = math.deg(math.atan2(-d.X, -d.Z))
		local best, bs
		for ring = 1, 3 do for i = 0, 11 do
			local spot, hit = floorAt(near + CFrame.Angles(0, math.rad(i * 30), 0):VectorToWorldSpace(Vector3.new(0, 0, -(4 + ring * 5))))
			if hit and hit.Normal.Y > 0.9 and math.abs(spot.Y - near.Y) < 3 and #workspace:GetPartBoundsInBox(CFrame.new(spot + Vector3.new(0, 2.6, 0)), Vector3.new(4.5, 4, 4.5), ov) == 0 then
				for _, a in ipairs({ -60, -30, 0, 30, 60 }) do
					local look, free = CFrame.new(spot + Vector3.new(0, 3.4, 0)) * CFrame.Angles(0, math.rad(base + a), 0), 0
					for _, k in ipairs({ -30, -12, 0, 12, 30 }) do
						local w = workspace:Raycast(look.Position, (look * CFrame.Angles(0, math.rad(k), 0)).LookVector * 110)
						free += w and w.Distance or 110
					end
					local s = free - math.abs(a) * 1.2 - ring * 8
					if not bs or s > bs then best, bs = { spot, base + a }, s end
				end
			end
		end end
		if not best then return nil end
		local m = tpl:Clone()
		m.Name = "WarBuild"
		m:PivotTo(CFrame.new(best[1]) * CFrame.Angles(0, math.rad(best[2]), 0))
		local bcf, size = m:GetBoundingBox()
		m:PivotTo(m:GetPivot() + Vector3.new(0, best[1].Y - (bcf.Position.Y - size.Y / 2) - 0.05, 0))
		for _, x in ipairs(m:GetDescendants()) do if x:IsA("BasePart") then x.Anchored = true end end
		m:SetAttribute("WarHP", def.hp)
		m:SetAttribute("WarMaxHP", def.hp)
		m:SetAttribute("WarSide", owner:GetAttribute("WarSide"))
		m.Parent = fxFolder
		Eng.sentry(owner, m, def)
		return m
	end
	function USE.turret(p, at, root, _, yaw) return USE.build(p, at, root, "sentry", yaw, true) end
	function USE.repair(p, _, root, what)
		local m = typeof(what) == "Instance" and what:IsA("Model") and what
		local hp, max = m and tonumber(m:GetAttribute("WarHP")), m and tonumber(m:GetAttribute("WarMaxHP"))
		if not hp or not max or not m.Parent then return "NOTHING TO REPAIR" end
		if (m:GetPivot().Position - root.Position).Magnitude > 24 then return "TOO FAR" end
		local r, rm = tonumber(m:GetAttribute("Rounds")), tonumber(m:GetAttribute("MaxRounds"))
		if hp >= max and not (r and rm and r < rm) then return "IT IS WHOLE" end
		m:SetAttribute("WarHP", math.min(max, hp + max * 0.28))
		if r and rm then m:SetAttribute("Rounds", math.min(rm, r + math.ceil(rm / 3))) end -- the turret gets a new belt
	end
	function USE.mine(p, at, root)
		local pos, hit = floorAt(at)
		if (pos - root.Position).Magnitude > 12 or not hit or hit.Normal.Y < 0.8 then return "NOT HERE" end
		return Eng.mine(p, pos)
	end
	-- blasts hurt vehicles and what was built (DestructionService calls this)
	USE._blast = function(pos, radius, damage, attacker)
		if (damage or 0) <= 0 or ctx.over() then return end
		local list = {}
		for _, m in ipairs(fxFolder:GetChildren()) do if m:GetAttribute("WarHP") then list[#list + 1] = m end end
		if _G.TLN_BlastVehicles then -- ArmourService knows the steel of each machine
			if _G.TLN_BlastSkip ~= true then _G.TLN_BlastVehicles(pos, radius, damage, attacker, _G.TLN_BlastSkip) end
		else for _, m in ipairs(workspace:FindFirstChild("Vehicles") and workspace.Vehicles:GetChildren() or {}) do if m:GetAttribute("WarHP") then list[#list + 1] = m end end end
		for _, m in ipairs(list) do
			local bcf, size = m:GetBoundingBox()
			local l = bcf:PointToObjectSpace(pos)
			local near = Vector3.new(math.clamp(l.X, -size.X / 2, size.X / 2), math.clamp(l.Y, -size.Y / 2, size.Y / 2), math.clamp(l.Z, -size.Z / 2, size.Z / 2))
			local d = (l - near).Magnitude
			if d < radius and not (attacker and ctx.side(attacker) == m:GetAttribute("WarSide") and m.Name ~= "WarBuild") then
				local hp = (tonumber(m:GetAttribute("WarHP")) or 0) - damage * 1.6 * (1 - d / radius * 0.6)
				m:SetAttribute("WarHP", hp)
				if hp <= 0 then
					m:SetAttribute("WarHP", nil)
					local c = bcf.Position
					if m.Name == "WarBuild" or m.Name == "WarMine" then m:Destroy()
					else -- a vehicle goes up: whoever sits in it gets out hurt
						for _, s in ipairs(m:GetDescendants()) do
							if (s:IsA("Seat") or s:IsA("VehicleSeat")) and s.Occupant then local h = s.Occupant s:Sit(nil) h.Sit = false task.defer(function() h:TakeDamage(75) end) end
						end
						task.defer(function() boom(c, 16, 120, attacker) m:Destroy() end)
					end
				end
			end
		end
	end
	-- which army you fight for: in the WAR mode the one you picked, elsewhere the nation of your class
	local VData = require(Modules:WaitForChild("VehicleData"))
	local FreePlace = require(SS:WaitForChild("FreePlace"))
	local Path = require(Modules:WaitForChild("GunshipPath"))
	local function armyOf(q) local a = q:GetAttribute("WarArmy") or Perk.nation(q) return VData.PAINT[a or ""] and a or nil end
	-- a voice answers. Now and then Signal 121.5 is on the same line
	local function radio(p, kind, more)
		local d = { kind = kind, army = armyOf(p) or "Sakura", name = p.DisplayName, side = ctx.side(p), line = math.random(1, 6), jam = math.random() < 0.45 and math.random(1, 5) or nil }
		for k, v in pairs(more or {}) do d[k] = v end
		fxRE:FireAllClients("radio", d)
	end
	-- from the sky down: a roof takes the shell for whoever is under it
	local function fromSky(q)
		floorAt(q) -- (sets what to look through)
		local h = workspace:Raycast(q + Vector3.new(0, 170, 0), Vector3.new(0, -260, 0), ground)
		return h and h.Position or q
	end
	-- the guns behind your start (WarSet) fire ten rounds. Where there are none (the story, the Highway) they stand far away
	local MUZZLE = CFrame.new(0, 20.1, -20.2) * CFrame.Angles(math.rad(34), 0, 0)
	function USE.artillery(p, at, root)
		local guns = ctx.guns and ctx.guns(p) or {}
		local back = flat(root.Position - at)
		back = back.Magnitude > 1 and back.Unit or Vector3.xAxis
		local shots, t0 = {}, now() + 3
		for i = 1, 10 do
			local g = guns[(i - 1) % math.max(1, #guns) + 1]
			local a, r = math.random() * math.pi * 2, math.sqrt(math.random()) * 26
			local to = fromSky(at + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
			local far = at + back * 1100 + Vector3.new((i % 2) * 40, 30, 0)
			local s = { gun = g, rocket = g ~= nil and g:GetAttribute("Rocket") == true or nil, from = g and g:GetPivot() * (g:GetAttribute("Muzzle") or MUZZLE) or CFrame.lookAt(far, far - back + Vector3.new(0, 0.7, 0)), t = t0 + (i - 1) * 0.62 + math.random() * 0.2, to = to, flight = 2.8 }
			shots[i] = s
			task.delay(s.t + s.flight - now(), function() if not ctx.over() then boom(to, 15, 170, p) end end)
		end
		radio(p, "artillery")
		fxRE:FireAllClients("artillery", at, ctx.side(p), shots)
	end
	-- a real gunship: it flies in from your side, stands in the air with a clear view down the street, empties its rails along it and rakes it with the gun
	local function gunshipFx()
		local Remotes = HG:WaitForChild("Remotes")
		local r = Remotes:FindFirstChild("GunshipFx") or Instance.new("RemoteEvent")
		r.Name, r.Parent = "GunshipFx", Remotes
		return r
	end
	local shapes = {} -- where the missiles and the gun sit on each machine
	local function shapeOf(name)
		if shapes[name] then return shapes[name] end
		local t = HG:FindFirstChild("Vehicles") and HG.Vehicles:FindFirstChild(name)
		if not t then return {} end
		local base, s = t.PrimaryPart and t.PrimaryPart.CFrame or t:GetPivot(), { rails = {} }
		for i = 1, 8 do local m = t:FindFirstChild("Missile" .. i) if m then s.rails[i] = base:PointToObjectSpace(m:GetPivot().Position) end end
		if #s.rails < 8 then s.rails = nil end
		local gun = t:FindFirstChild("TurretGun")
		local mz = gun and gun:FindFirstChild("Muzzle", true)
		if mz and mz:IsA("Attachment") then s.nose = base:PointToObjectSpace(mz.WorldPosition) end
		shapes[name] = s
		return s
	end
	local flying = {} -- side -> until when
	function USE.strike(p, at, root)
		local side = ctx.side(p) or 0
		if (flying[side] or 0) > now() then return "IT IS STILL IN THE AIR" end
		local army = armyOf(p) or "Sakura"
		local name = War.CALLS.strike[War.PACT[army] and 2 or 1]
		local c = floorAt(at) + Vector3.new(0, 3.5, 0)
		-- the street: the longest clear way through the place you marked
		local way, ahead, behind = nil, 0, 0
		for i = 0, 11 do
			local d = CFrame.Angles(0, math.rad(i * 15), 0).LookVector
			local h1, h2 = workspace:Raycast(c, d * 70, ground), workspace:Raycast(c, d * -70, ground)
			local a, b = h1 and h1.Distance or 70, h2 and h2.Distance or 70
			if not way or a + b > ahead + behind + 4 then way, ahead, behind = d, a, b end
		end
		ahead, behind = math.min(ahead - 5, 48), math.min(behind - 5, 48)
		local marks = {}
		for i = 0, 5 do marks[i + 1] = floorAt(c + way * (-behind + (ahead + behind) * i / 5) + Vector3.new(math.random(-4, 4), 2, math.random(-4, 4))) end
		-- where it stands: sees as much of the street as possible, from your own side of it, with room for the rotor
		local home = ctx.home and ctx.home(p) or root.Position
		local toHome = flat(home - c)
		toHome = toHome.Magnitude > 1 and toHome.Unit or -flat(root.CFrame.LookVector).Unit
		local ov = OverlapParams.new()
		ov.FilterType, ov.FilterDescendantsInstances, ov.RespectCanCollide, ov.MaxParts = Enum.RaycastFilterType.Exclude, ground.FilterDescendantsInstances, true, 1
		local hold, best
		for _, far in ipairs({ 105, 135, 80 }) do for _, up in ipairs({ 62, 90, 125 }) do for a = 0, 330, 30 do
			local d = CFrame.Angles(0, math.rad(a), 0):VectorToWorldSpace(way)
			local h = c + d * far + Vector3.new(0, up, 0)
			local score = d:Dot(toHome) * 1.6 - up / 60 - math.abs(far - 105) / 60
			for _, q in ipairs(marks) do if not workspace:Raycast(h, (q + Vector3.new(0, 1.5, 0) - h) * 0.98, ground) then score += 1.5 end end
			if (not best or score > best) and #workspace:GetPartBoundsInRadius(h, 30, ov) == 0 then hold, best = h, score end
		end end end
		hold = hold or c + toHome * 100 + Vector3.new(0, 140, 0)
		local across = Vector3.new(-toHome.Z, 0, toHome.X) * (math.random() < 0.5 and 1 or -1)
		local shape = shapeOf(name)
		local spec = { t0 = now() + 1.6, approach = 7.5, holdDur = 11, exitDur = 8, model = name, nation = army, rails = shape.rails, nose = shape.nose,
			entry = hold + (toHome + across * 0.4).Unit * 560 + Vector3.new(0, 50, 0), hold = hold, exit = hold + (toHome - across * 0.8).Unit * 640 + Vector3.new(0, 80, 0), focus = c, id = math.random(1, 1e9) }
		local tA, _, tC = Path.times(spec)
		flying[side] = tC
		local gfx = gunshipFx()
		gfx:FireAllClients({ kind = "sortie", spec = spec })
		radio(p, "strike", { warn = "ENEMY GUNSHIP. GET INSIDE" })
		fxRE:FireAllClients("strike", c, tC - 8 - now(), side)
		if _G.ReportEnemyNoise then pcall(_G.ReportEnemyNoise, hold, 220) end
		for i, q in ipairs(marks) do -- the rails, one mark after the other
			task.delay(tA + 0.4 + (i - 1) * 0.8 - now(), function()
				if ctx.over() then return end
				local t, rail = now(), Path.FIRE_ORDER[i]
				local from, to = Path.rail(spec, t, rail), q
				local h = workspace:Raycast(from, (to - from) * 0.99, ground)
				if h then to = h.Position end
				local dur = (to - from).Magnitude / Path.MISSILE_SPEED
				gfx:FireAllClients({ kind = "missile", id = spec.id, rail = rail, from = from, to = to, t = t, dur = dur })
				task.delay(dur, function() boom(to, 16, 230, p) end)
			end)
		end
		for i, k in ipairs({ 2, 4, 5, 3 }) do -- the gun under its nose
			task.delay(tA + 5.6 + (i - 1) * 1.3 - now(), function()
				if ctx.over() then return end
				local t, q = now(), marks[k]
				local from = Path.nose(spec, t)
				for _, r in ipairs(ctx.foes(p)) do if (r.Position - marks[k]).Magnitude < 30 and not workspace:Raycast(from, (r.Position - from) * 0.96, ground) then q = r.Position break end end
				gfx:FireAllClients({ kind = "burst", id = spec.id, to = q, t = t, dur = 1.1 })
				for n = 1, 4 do task.delay(0.15 + n * 0.23, function()
					for _, r in ipairs(ctx.foes(p)) do
						local m = r.Parent
						local h = m and m:FindFirstChildOfClass("Humanoid")
						if h and h.Health > 0 and (r.Position - q).Magnitude < 8 and not workspace:Raycast(from, (r.Position - from) * 0.96, ground) and not (_G.TLN_War and _G.TLN_War.canHurt and not _G.TLN_War.canHurt(p, m)) then
							m:SetAttribute("LastHitBy", p.UserId)
							m:SetAttribute("LastHitStamp", os.clock())
							h:TakeDamage(26)
						end
					end
				end) end
			end)
		end
		task.delay(tC - 6 - now(), function() if p.Parent and not ctx.over() then radio(p, "off", { jam = false }) end end)
	end
	-- the crewman's radio: a truck, a fighting vehicle, a tank of his own army. One at a time
	local rides = {} -- player -> their vehicle
	USE._rides = rides
	local function bring(p, at, root, id)
		local army = armyOf(p)
		local name = War.vehicle(id, army)
		local d = VData.get(name) or VData.CARS[name]
		if not d then return "NO VEHICLE HERE" end
		local old = rides[p]
		old = old and old.Parent and old or nil
		if old and not old:GetAttribute("Wreck") then
			for _, s in ipairs(old:FindFirstChild("Seats") and old.Seats:GetChildren() or {}) do if (s:IsA("Seat") or s:IsA("VehicleSeat")) and s.Occupant then return "SOMEBODY SITS IN YOUR LAST ONE" end end
		end
		local pos, look = FreePlace(root.Position, flat(at - root.Position).Magnitude > 2 and at - root.Position or root.CFrame.LookVector, d.half + Vector3.new(0.4, 0, 0.6), { old })
		if not pos then return "NOT ENOUGH ROOM HERE" end
		if old and not old:GetAttribute("Wreck") then old:Destroy() end
		local m = _G.TLN_AdminSpawnVehicle and _G.TLN_AdminSpawnVehicle(pos + Vector3.new(0, 1, 0), name, pos + look * 10, army, true)
		if not m then return "NO VEHICLE HERE" end
		m:SetAttribute("WarSide", ctx.side(p))
		m:SetAttribute("WarArmy", p:GetAttribute("WarArmy"))
		if not m:GetAttribute("WarHP") then
			local hp = War.VEHICLE_HP[m.Name] or War.VEHICLE_HP.TLN_HMV
			m:SetAttribute("WarHP", hp)
			m:SetAttribute("WarMaxHP", hp)
		end
		rides[p] = m
		radio(p, "armour", { what = d.name or (name == "TLN_Tigr" and "TIGR" or "HUMVEE") })
	end
	function USE.humvee(p, at, root) return bring(p, at, root, "humvee") end
	function USE.ifv(p, at, root) return bring(p, at, root, "ifv") end
	for _, id in ipairs({ "tank", "carrier", "heavy", "rockets" }) do USE[id] = function(p, at, root) return bring(p, at, root, id) end end
	USE._floor = floorAt
	return USE
end

-- (guns 5) Jan 2 2027

-- (rockets 1) Jan 2 2027
