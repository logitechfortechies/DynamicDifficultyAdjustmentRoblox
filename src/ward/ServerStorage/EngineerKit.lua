--!nocheck
-- EngineerKit (ServerStorage, Dec 26 2026): what the Engineer leaves standing: the sentry gun and the anti-tank mine. ClassActions makes one of
-- these for the WAR mode and one for the story and the Highway.
--   K.sentry(player, model, def)   the turret works from now on (def = its line in WarConfig.BUILD)
--   (player can also be a Configuration with the attributes WarSide and Side: a turret that belongs to a place, not to a person)
--   K.mine(player, floor)          nil when it lies there, or why not
-- The sentry sees 110 studs in a cone in front of it (its back is blind), needs def.lock seconds on a target before it fires, shoots short
-- bursts and runs dry after def.rounds. Attributes the clients read (SentryClient): Yaw, Pitch in degrees, Lock = when it found somebody, Rounds.
local Players, RS, SS = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
local HG = RS:WaitForChild("HorrorGame")
local Modules, Remotes = HG:WaitForChild("Modules"), HG:WaitForChild("Remotes")
local War = require(Modules:WaitForChild("WarConfig"))
local hooks = SS:WaitForChild("GameHooks")
local GUN = "rbxassetid://9113188670" -- the M249
local function now() return workspace:GetServerTimeNow() end
local count = 0

return function(ctx, folder)
	local K = {}
	count += 1
	local mine_ = count -- which of the two this one is
	local VData = require(Modules:WaitForChild("VehicleData"))
	local shot = Remotes:WaitForChild("AllyShot", 20)
	local rays = RaycastParams.new()
	rays.FilterType = Enum.RaycastFilterType.Exclude
	local function atWar() return workspace:GetAttribute("MatchMode") == "War" end
	local function hurt(p, model, h, dmg)
		if _G.TLN_War and _G.TLN_War.canHurt and not _G.TLN_War.canHurt(p, model) then return end
		if p:IsA("Player") then
			model:SetAttribute("LastHitBy", p.UserId)
			model:SetAttribute("LastHitStamp", os.clock())
		else
			model:SetAttribute("LastHitName", "SENTRY GUN")
			model:SetAttribute("LastHitSide", p:GetAttribute("WarSide"))
			model:SetAttribute("LastHitWhen", os.clock())
		end
		h:TakeDamage(dmg)
	end
	local function small(at, r, dmg, by, skip)
		_G.TLN_BlastSkip = skip and { skip } or nil
		if _G.TLN_Explode then _G.TLN_Explode(at, { radius = r, damage = dmg, building = 180, hurtPlayers = ctx.hurt or 60, kind = "missile", player = by and by:IsA("Player") and by or nil, noise = 200 }) end
		_G.TLN_BlastSkip = nil
	end

	------------------------------------------------------------------ the sentry
	local own = {} -- player -> his turret
	local function targets(p)
		local t = ctx.foes(p)
		if atWar() then -- the dead as well
			for _, m in ipairs(workspace:FindFirstChild("Enemies") and workspace.Enemies:GetChildren() or {}) do
				if m:GetAttribute("Side") == nil then local r = m:FindFirstChild("HumanoidRootPart") if r then t[#t + 1] = r end end
			end
		end
		return t
	end
	function K.sentry(p, m, def)
		if own[p] and own[p].Parent then own[p]:Destroy() end
		own[p] = m
		for k, v in pairs({ Sentry = true, Kit = mine_, Owner = p:IsA("Player") and p.UserId or 0, Rounds = def.rounds, MaxRounds = def.rounds, Yaw = 0, Pitch = -8 }) do m:SetAttribute(k, v) end
		local B, high, long = m:GetPivot(), m:GetAttribute("PivotH") or 3, m:GetAttribute("MuzzleL") or 3
		local eye = (B * CFrame.new(0, high + 0.6, 0)).Position
		local side, dmg = ctx.side(p), atWar() and def.damage or def.damageStory or def.damage
		local cone = math.cos(math.rad(def.cone or 65))
		local function sees(r)
			local model = r.Parent
			local h = model and model:FindFirstChildOfClass("Humanoid")
			if not h or h.Health <= 0 or model:GetAttribute("Downed") == true or (tonumber(model:GetAttribute("SmokeUntil")) or 0) > now() then return nil end
			local to = r.Position - eye
			local flat = to * Vector3.new(1, 0, 1)
			if to.Magnitude > def.range or flat.Magnitude < 2 or flat.Unit:Dot(B.LookVector) < cone then return nil end
			rays.FilterDescendantsInstances = { m, workspace:FindFirstChild("Enemies"), workspace:FindFirstChild("Allies"), workspace:FindFirstChild("SpellFx") }
			local w = workspace:Raycast(eye, to * 0.97, rays)
			if w and not w.Instance:IsDescendantOf(model) then return nil end
			return to.Magnitude, h
		end
		local function aim(at)
			local l = B:PointToObjectSpace(at) - Vector3.new(0, high, 0)
			local yaw, pitch = math.atan2(-l.X, -l.Z), math.clamp(math.atan2(l.Y, math.sqrt(l.X * l.X + l.Z * l.Z)), -0.6, 0.75)
			m:SetAttribute("Yaw", math.deg(yaw))
			m:SetAttribute("Pitch", math.deg(pitch))
			return B * CFrame.new(0, high, 0) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0)
		end
		task.spawn(function()
			local target, lockAt, t0, chew = nil, 0, os.clock(), 0
			task.wait(1.2)
			while m.Parent and p.Parent and not ctx.over() and ctx.side(p) == side do
				task.wait(0.14)
				if os.clock() > chew then -- the dead tear at it when they get to it
					chew = os.clock() + 1
					local n = 0
					for _, r in ipairs(targets(p)) do if r.Parent and r.Parent:GetAttribute("Side") == nil and (r.Position - B.Position).Magnitude < 6 then n += 1 end end
					if n > 0 then
						m:SetAttribute("WarHP", (tonumber(m:GetAttribute("WarHP")) or 0) - 14 * math.min(n, 4))
						if m:GetAttribute("WarHP") <= 0 then m:Destroy() small(B.Position + Vector3.new(0, 1.5, 0), 7, 40, p) break end
					end
				end
				if (m:GetAttribute("Rounds") or 0) <= 0 then
					target = nil
					m:SetAttribute("Pitch", -16)
					continue
				end
				local best, bd = nil, nil
				if target and target.Parent and sees(target) then best = target
				else for _, r in ipairs(targets(p)) do local d = sees(r) if d and (not bd or d < bd) then best, bd = r, d end end end
				if not best then
					if target then target = nil t0 = os.clock() - math.asin(math.clamp((m:GetAttribute("Yaw") or 0) / 48, -1, 1)) / 0.5 end
					m:SetAttribute("Yaw", math.sin((os.clock() - t0) * 0.5) * 48) -- it looks from one side to the other
					m:SetAttribute("Pitch", -4)
					continue
				end
				if best ~= target then target, lockAt = best, os.clock() m:SetAttribute("Lock", now()) end
				aim(best.Position + Vector3.new(0, 0.4, 0))
				if os.clock() - lockAt < def.lock then continue end
				if _G.ReportEnemyNoise then pcall(_G.ReportEnemyNoise, B.Position, 120) end
				for _ = 1, 5 do
					local _, h = sees(best)
					if not h or not m.Parent or (m:GetAttribute("Rounds") or 0) <= 0 then break end
					m:SetAttribute("Rounds", m:GetAttribute("Rounds") - 1)
					local cf = aim(best.Position + Vector3.new(0, 0.4, 0))
					local from = (cf * CFrame.new(0, 0, -long)).Position
					local dir = (cf * CFrame.Angles(math.rad((math.random() - 0.5) * def.spread * 2), math.rad((math.random() - 0.5) * def.spread * 2), 0)).LookVector
					rays.FilterDescendantsInstances = { m }
					local w = workspace:Raycast(cf.Position, dir * (def.range + 20), rays)
					local to = w and w.Position or cf.Position + dir * (def.range + 20)
					local model = w and w.Instance:FindFirstAncestorOfClass("Model")
					while model and not model:FindFirstChildOfClass("Humanoid") and model.Parent and model.Parent:IsA("Model") do model = model.Parent end
					local wh = model and model:FindFirstChildOfClass("Humanoid")
					if shot then shot:FireAllClients(from, to, GUN, w ~= nil, m, w and { flesh = wh ~= nil, n = w.Normal, part = w.Instance } or nil) end
					if wh and wh.Health > 0 and (atWar() or not Players:GetPlayerFromCharacter(model)) and not (not atWar() and ctx.friend(p, model)) then hurt(p, model, wh, dmg) end
					task.wait(0.095)
				end
				task.wait(0.42)
			end
			if m.Parent then m:Destroy() end
			if own[p] == m then own[p] = nil end
		end)
	end
	-- bullets of the other side
	local world = hooks:FindFirstChild("WorldShot")
	if world then world.Event:Connect(function(q, part, _, _, feel)
		local b = typeof(part) == "Instance" and part:FindFirstAncestor("WarBuild")
		if not b or q == nil or b:GetAttribute("Kit") ~= mine_ or ctx.side(q) == b:GetAttribute("WarSide") then return end
		local hp = (tonumber(b:GetAttribute("WarHP")) or 0) - math.clamp((tonumber(feel) or 15) * 1.2, 5, 90)
		b:SetAttribute("WarHP", hp)
		if hp <= 0 then local at = b:GetPivot().Position b:Destroy() small(at + Vector3.new(0, 1.5, 0), 7, 25, q) end
	end) end

	------------------------------------------------------------------ the mine
	local mines = {} -- { m, p, side, at, armed }
	local function side_(v) -- who sits in it counts, then whose it is
		for _, s in ipairs(v:FindFirstChild("Seats") and v.Seats:GetChildren() or {}) do
			local o = (s:IsA("Seat") or s:IsA("VehicleSeat")) and s.Occupant
			if o and o.Parent then local q = Players:GetPlayerFromCharacter(o.Parent) return q and ctx.side(q) or o.Parent:GetAttribute("Side") end
		end
		return v:GetAttribute("WarSide")
	end
	local function off(x, at, v)
		x.m:Destroy()
		small(at + Vector3.new(0, 0.6, 0), 9, 70, x.p.Parent and x.p or nil, v)
		if not v or not _G.TLN_VehicleHurt then return end
		local max = tonumber(v:GetAttribute("WarMaxHP"))
		local ch = v:FindFirstChild("Chassis")
		if not max or not ch then return end
		local d = VData.of(v)
		local steel = d and d.armour and d.armour.missile or 1.4
		local tracked = v:GetAttribute("Tracked")
		if tracked then -- the track on that side is gone until the crew has mended it
			local t = ch:GetAttribute("ChToVeh")
			local l = (ch.CFrame * (typeof(t) == "CFrame" and t or CFrame.new())):PointToObjectSpace(at)
			v:SetAttribute(l.X < 0 and "Mod_TrackL" or "Mod_TrackR", 0)
		end
		_G.TLN_VehicleHurt(v, max * (tracked and War.LAUNCHER.side or 0.8) / steel, x.p.Parent and x.p or nil, "missile", nil, at, ch)
	end
	function K.mine(p, at, normal)
		local items = HG:FindFirstChild("InspectModels")
		local tpl = items and items:FindFirstChild("ATMine")
		if not tpl then return "NO MINE HERE" end
		for _, x in ipairs(mines) do if (x.at - at).Magnitude < 5 then return "TOO CLOSE TO ANOTHER MINE" end end
		local m = tpl:Clone()
		m.Name = "WarMine"
		for _, d in ipairs(m:GetDescendants()) do if d:IsA("BasePart") then d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery, d.CastShadow = true, false, false, false, false end end
		local _, size = m:GetBoundingBox()
		m:ScaleTo(m:GetScale() * 1.5 / math.max(size.X, size.Z))
		m:PivotTo(CFrame.new(at) * CFrame.Angles(0, math.random() * 6.28, 0))
		local bcf, s = m:GetBoundingBox()
		m:PivotTo(m:GetPivot() + Vector3.new(0, at.Y - (bcf.Position.Y - s.Y / 2) - 0.06, 0))
		m:SetAttribute("WarSide", ctx.side(p))
		m:SetAttribute("WarHP", 60) -- a blast takes it away
		m:SetAttribute("Owner", p.UserId)
		m.Parent = folder
		local mineCount = 0
		for i = #mines, 1, -1 do if mines[i].p == p and mines[i].m.Parent then mineCount += 1 if mineCount >= 2 then mines[i].m:Destroy() end end end -- two at most: the oldest goes
		table.insert(mines, { m = m, p = p, side = ctx.side(p), at = at, armed = os.clock() + 2 })
		return nil
	end
	task.spawn(function()
		while true do
			task.wait(#mines > 0 and 0.1 or 0.6)
			for i = #mines, 1, -1 do
				local x = mines[i]
				if not x.m.Parent then table.remove(mines, i) continue end
				if os.clock() < x.armed or ctx.over() then continue end
				local hit
				for _, v in ipairs(workspace:FindFirstChild("Vehicles") and workspace.Vehicles:GetChildren() or {}) do
					local ch = v:FindFirstChild("Chassis")
					if ch and not v:GetAttribute("Wreck") and not VData.air(v) and (ch.Position - x.at).Magnitude < 26 then
						local s = side_(v)
						if s ~= nil and s ~= x.side then
							local d = VData.of(v) or (VData.CARS and VData.CARS[v.Name])
							local half = d and d.half or Vector3.new(4, 3, 8)
							local t = ch:GetAttribute("ChToVeh")
							local l = (ch.CFrame * (typeof(t) == "CFrame" and t or CFrame.new())):PointToObjectSpace(x.at)
							if math.abs(l.X) < half.X + 0.4 and math.abs(l.Z) < half.Z + 0.4 and math.abs(l.Y) < half.Y + 4 then hit = v break end
						end
					end
				end
				if hit then table.remove(mines, i) off(x, x.at, hit)
				elseif not atWar() then -- out there nobody drives at you: the big plate gives way under the dead as well
					for _, r in ipairs(ctx.foes(x.p)) do
						if ((r.Position - x.at) * Vector3.new(1, 0, 1)).Magnitude < 2 and math.abs(r.Position.Y - x.at.Y) < 6 then table.remove(mines, i) x.m:Destroy() small(x.at + Vector3.new(0, 0.6, 0), 15, 260, x.p.Parent and x.p or nil) break end
					end
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		if own[p] and own[p].Parent then own[p]:Destroy() end
		own[p] = nil
		for _, x in ipairs(mines) do if x.p == p then x.m:Destroy() end end
	end)
	return K
end
