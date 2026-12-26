--!nocheck
-- ClassActions (ServerStorage, Dec 25 2026): what the classes can do, server side. The WAR mode (WarService) and the nation classes of
-- the lobby (RosterService, in the Highway and the Ward) use the same functions, so a tool works the same everywhere.
--   local USE = require(ServerStorage.ClassActions)(ctx)      USE[id](player, at, root, a, b) -> nil when it worked, or why not
--   ctx = { fx = RemoteEvent, side(p), people(p) roots of your own side, foes(p) roots of the others, friend(p, model), over(),
--           ammo(p) { { id, how many } }, hint(p, text), hurt = what a shell does to a player, buildTime = seconds a wall stands }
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
		fxRE:FireAllClients("supply", pos, 45, ctx.side(p), kind == "ammo" and "AMMO" or "MEDICAL BAG")
		task.spawn(function()
			for i = 1, 45 do
				task.wait(1)
				if ctx.over() or not p.Parent then break end
				for _, r in ipairs(ctx.people(p)) do
					if (r.Position - pos).Magnitude < 14 then
						local h = r.Parent:FindFirstChildOfClass("Humanoid")
						if kind == "heal" and h and h.Health > 0 then h.Health = math.min(h.MaxHealth, h.Health + 9) end
						local q = Players:GetPlayerFromCharacter(r.Parent)
						if kind == "ammo" and q and i % 4 == 0 then
							for _, e in ipairs(ctx.ammo(q)) do
								local lack = e[2] - (ServerInventory.GetTotalQuantity(q, e[1]) or 0)
								if lack > 0 then ServerInventory.AddItem(q, e[1], math.min(lack, math.ceil(e[2] / 3))) end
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
		if #seen == 0 then return "" end
		local quick, slow = {}, {} -- the Great Nation is hard to keep an eye on
		for _, m in ipairs(seen) do
			local q = Players:GetPlayerFromCharacter(m)
			table.insert(q and Perk.of(q).mark and quick or slow, m)
		end
		for _, q in ipairs(Players:GetPlayers()) do if ctx.side(q) == ctx.side(p) then
			if #slow > 0 then fxRE:FireClient(q, "spot", slow, 8) end
			if #quick > 0 then fxRE:FireClient(q, "spot", quick, 8 * Perk.PERK.Great.mark) end
		end end
	end
	-- the engineer: barriers and walls, and what is broken
	local builds = {} -- player -> { model, ... }
	function USE.build(p, at, root, what, yaw)
		local def
		for _, b in ipairs(War.BUILD) do if b.id == what then def = b end end
		local tpl = def and showBuild(def)
		if not tpl then return "NOTHING TO BUILD WITH" end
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
		if ctx.buildTime then Debris:AddItem(m, ctx.buildTime) end
		builds[p] = builds[p] or {}
		table.insert(builds[p], m)
		for i = #builds[p], 1, -1 do if not builds[p][i].Parent then table.remove(builds[p], i) end end
		while #builds[p] > War.BUILD_MAX do table.remove(builds[p], 1):Destroy() end
	end
	function USE.repair(p, _, root, what)
		local m = typeof(what) == "Instance" and what:IsA("Model") and what
		local hp, max = m and tonumber(m:GetAttribute("WarHP")), m and tonumber(m:GetAttribute("WarMaxHP"))
		if not hp or not max or not m.Parent then return "NOTHING TO REPAIR" end
		if (m:GetPivot().Position - root.Position).Magnitude > 24 then return "TOO FAR" end
		if hp >= max then return "IT IS WHOLE" end
		m:SetAttribute("WarHP", math.min(max, hp + max * 0.28))
	end
	-- blasts hurt vehicles and what was built (DestructionService calls this)
	USE._blast = function(pos, radius, damage, attacker)
		if (damage or 0) <= 0 or ctx.over() then return end
		local list = {}
		for _, m in ipairs(fxFolder:GetChildren()) do if m:GetAttribute("WarHP") then list[#list + 1] = m end end
		if _G.TLN_BlastVehicles and _G.TLN_BlastSkip ~= true then _G.TLN_BlastVehicles(pos, radius, damage, attacker, _G.TLN_BlastSkip) end -- ArmourService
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
					if m.Name == "WarBuild" then m:Destroy()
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
	function USE.artillery(p, at)
		fxRE:FireAllClients("artillery", at, 3.2, ctx.side(p))
		task.delay(3.2, function()
			for _ = 1, 10 do
				local a, r = math.random() * math.pi * 2, math.sqrt(math.random()) * 26
				local q = floorAt(at + Vector3.new(math.cos(a) * r, 8, math.sin(a) * r))
				boom(q, 15, 170, p)
				task.wait(0.35 + math.random() * 0.45)
			end
		end)
	end
	function USE.strike(p, at, root)
		local dir = flat(at - root.Position)
		dir = dir.Magnitude > 1 and dir.Unit or flat(root.CFrame.LookVector).Unit
		dir = dir:Cross(Vector3.yAxis) * (math.random() < 0.5 and 1 or -1) -- across what you look at, never along the line to you
		fxRE:FireAllClients("strike", at, dir, 3.6, ctx.side(p))
		task.delay(3.6, function()
			for i = -3, 3 do
				boom(floorAt(at + dir * i * 13 + Vector3.new(math.random(-3, 3), 10, math.random(-3, 3))), 18, 240, p)
				task.wait(0.11)
			end
		end)
	end
	local VData = require(Modules:WaitForChild("VehicleData"))
	local function armyOf(q) local a = Perk.nation(q) return VData.PAINT[a or ""] and a or nil end
	local rides = {} -- player -> their vehicle
	USE._rides = rides
	function USE.humvee(p, at, root)
		-- where you look first, then a little to the sides: the first free place on flat ground takes it
		local face = flat(at - root.Position)
		face = face.Magnitude > 2 and face.Unit or flat(root.CFrame.LookVector).Unit
		local ov = OverlapParams.new()
		ov.FilterType, ov.FilterDescendantsInstances, ov.RespectCanCollide = Enum.RaycastFilterType.Exclude, { p.Character, workspace.Terrain, rides[p] }, true
		local pos, look
		for _, d in ipairs({ 17, 23, 30 }) do
			for _, a in ipairs({ 0, 22, -22, 45, -45, 70, -70 }) do
				local dir = CFrame.Angles(0, math.rad(a), 0):VectorToWorldSpace(face)
				local q, hit = floorAt(root.Position + dir * d)
				if hit and hit.Normal.Y > 0.9 and math.abs(q.Y - (root.Position.Y - 3)) < 3 then
					for _, turn in ipairs({ 0, 90 }) do -- nose away from you, or across
						local v = CFrame.Angles(0, math.rad(turn), 0):VectorToWorldSpace(dir)
						local free = true
						for _, x in ipairs(workspace:GetPartBoundsInBox(CFrame.lookAt(q + Vector3.new(0, 7, 0), q + Vector3.new(0, 7, 0) + v), Vector3.new(10, 8, 20), ov)) do if x.CanCollide then free = false break end end
						if free then pos, look = q, v break end
					end
				end
				if pos then break end
			end
			if pos then break end
		end
		if not pos then return "NOT ENOUGH ROOM HERE" end
		if rides[p] and rides[p].Parent then rides[p]:Destroy() end
		local m = _G.TLN_AdminSpawnVehicle and _G.TLN_AdminSpawnVehicle(pos + Vector3.new(0, 1, 0), VData.carOf(armyOf(p)), pos + look * 10, armyOf(p))
		if not m then return "NO VEHICLE HERE" end
		m:SetAttribute("WarSide", ctx.side(p))
		m:SetAttribute("WarArmy", p:GetAttribute("WarArmy"))
		local hp = War.VEHICLE_HP[m.Name] or War.VEHICLE_HP.TLN_HMV
		m:SetAttribute("WarHP", hp)
		m:SetAttribute("WarMaxHP", hp)
		rides[p] = m
	end
	USE._floor = floorAt
	return USE
end

-- (tanks 1) Dec 26 2026

-- (cars 1) Dec 26 2026
