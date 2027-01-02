--!nocheck
-- SwarmMode (ServerStorage, Ward, Jan 2 2027): THE LAST BOAT (Alex: a swarm like in the films, both armies together, no aircraft, "defend this objective with a
-- time bar", "the objective is to get out of the place", "by boat"). WarService runs it as a battle of the kind "swarm" and asks it instead of its own rules.
--   local S = SwarmMode(ctx)   S.begin()   S.tick(dt)   S.points()   S.entry()   S.fell(player)   S.stop()
--   ctx = { map, fx, people(side), floor(pos), finish(side), over(), refill(player), tools }
-- War_Swarm* attributes of Workspace are what SwarmHud shows. Numbers and places: WarConfig.SWARM.
local Players, RS, SS, RunService, Debris, TS = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("ServerStorage"), game:GetService("RunService"), game:GetService("Debris"), game:GetService("TweenService")
local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local War = require(Modules:WaitForChild("WarConfig"))
local V3 = Vector3.new
local function flat(v) return V3(v.X, 0, v.Z) end
local function now() return workspace:GetServerTimeNow() end

return function(ctx)
	local C, S = War.SWARM, {}
	local map, people = ctx.map, ctx.people
	local st, box, boat                 -- the run, what stands around, the boat
	local herd = {}                     -- model -> { brain, root, hum, fall }
	local running = false
	local bodies = {} -- who fell, oldest first: never more than BODIES of them lie around
	local BODIES = 16
	local enemies = workspace:WaitForChild("Enemies")
	local function set(k, v) k = "War_Swarm" .. k if workspace:GetAttribute(k) ~= v then workspace:SetAttribute(k, v) end end
	local function say(a, b, tone, sec) ctx.fx:FireAllClients("say", a, b, tone, sec) end
	local function sound(id, at, vol, far, speed)
		local p = Instance.new("Attachment")
		p.Position = at p.Parent = workspace.Terrain
		local s = Instance.new("Sound")
		s.SoundId, s.Volume, s.RollOffMaxDistance, s.RollOffMinDistance, s.PlaybackSpeed, s.Parent = "rbxassetid://" .. id, vol or 1, far or 400, 30, speed or 1, p
		s:Play() Debris:AddItem(p, 14)
	end

	---------------------------------------------------------------- what stands around: two gunships, a transport, things to hold on to
	local BURNT = Color3.fromRGB(30, 27, 25)
	local PAINT = { A = Color3.fromRGB(62, 66, 54), H = Color3.fromRGB(66, 72, 60) }
	local SRC = { A = "TLN_Apache", H = "TLN_Hind" }
	local function piece(name, cf, parent)
		local t = SS:FindFirstChild("TownTemplates") and SS.TownTemplates:FindFirstChild(name)
		if not t then warn("[SwarmMode] no " .. name) return nil end
		local m = t:Clone()
		m:PivotTo(cf)
		m.Parent = parent or box
		return m
	end
	local function skins(m, key) -- the wrecks carry the steel of our own gunships (same maps, burnt)
		local src = HG.Vehicles:FindFirstChild(SRC[key])
		if not src then return end
		local sa = {}
		for _, d in ipairs(src:GetDescendants()) do local a = d:IsA("MeshPart") and d:FindFirstChildOfClass("SurfaceAppearance") if a and not sa[d.Name] then sa[d.Name] = a end end
		for _, d in ipairs(m:GetDescendants()) do
			local g = d:IsA("MeshPart") and d.Name:match("^(%a+)" .. key .. "$")
			if g and sa[g] then
				local a = d:FindFirstChildOfClass("SurfaceAppearance") or sa[g]:Clone()
				a.Color = Color3.fromRGB(96, 88, 82) -- the bare steel burns black too, not only the paint
				a.Parent = d
				d.Color, d.Material = PAINT[key]:Lerp(BURNT, g == "Rotor" and 0.9 or g == "Hull" and 0.3 or 0.55), Enum.Material.Metal
			elseif d:IsA("MeshPart") then d.Color = d.Color:Lerp(BURNT, 0.8) end -- torn edges, pipes: soot on all of it
		end
	end
	local function burns(m, big)
		for _, a in ipairs(m:GetDescendants()) do
			local k = a:IsA("Attachment") and a:GetAttribute("Kind")
			if k == "smoke" then
				local e = Instance.new("ParticleEmitter")
				e.Texture, e.Rate, e.Lifetime, e.Speed, e.SpreadAngle = "rbxasset://textures/particles/smoke_main.dds", 5, NumberRange.new(6, 10), NumberRange.new(5, 9), Vector2.new(10, 10)
				e.Color, e.LightInfluence, e.Rotation, e.RotSpeed, e.Acceleration = ColorSequence.new(Color3.fromRGB(30, 28, 27), Color3.fromRGB(80, 76, 72)), 1, NumberRange.new(0, 360), NumberRange.new(-8, 8), V3(0.9, 0.5, 0.3)
				e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, big and 24 or 17) })
				e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, 0.35), NumberSequenceKeypoint.new(0.7, 0.7), NumberSequenceKeypoint.new(1, 1) })
				e.Parent = a
			elseif k == "fire" then
				local e = Instance.new("ParticleEmitter")
				e.Texture, e.Rate, e.Lifetime, e.Speed, e.SpreadAngle = "rbxasset://textures/particles/fire_main.dds", 16, NumberRange.new(0.5, 1), NumberRange.new(3, 6), Vector2.new(14, 14)
				e.Color, e.LightEmission, e.Rotation = ColorSequence.new(Color3.fromRGB(255, 170, 80), Color3.fromRGB(150, 50, 20)), 0.6, NumberRange.new(0, 360)
				e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(0.4, 2.6), NumberSequenceKeypoint.new(1, 0) })
				e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
				e.Parent = a
				local l = Instance.new("PointLight") l.Color, l.Brightness, l.Range, l.Parent = Color3.fromRGB(255, 150, 80), 1.4, 26, a
			end
		end
	end
	local function lamp(m, on) -- a work light: dark until somebody gets the power back
		for _, a in ipairs(m and m:GetDescendants() or {}) do
			if a:IsA("Attachment") and a:GetAttribute("Kind") == "light" then
				local l = a:FindFirstChildOfClass("SpotLight") or Instance.new("SpotLight")
				l.Face, l.Angle, l.Range, l.Brightness, l.Color, l.Shadows = Enum.NormalId.Front, 80, 60, 3, Color3.fromRGB(255, 236, 200), true
				l.Enabled, l.Parent = on, a
			end
		end
	end
	local function build()
		if box then box:Destroy() end
		box = Instance.new("Folder")
		box.Name = "Swarm"
		box.Parent = map
		for _, w in ipairs(C.wrecks) do
			local m = piece(w[1], CFrame.new(w[2]) * CFrame.Angles(0, math.rad(w[3]), 0))
			if m then
				local key = w[1]:match("^TK_Wreck(%a)$")
				if key then skins(m, key) end
				burns(m, not key)
			end
		end
		for i, s in ipairs(C.stages) do
			s.things = {}
			for _, t in ipairs(s.props or {}) do
				local m = piece(t[1], CFrame.new(s.at + t[2]) * CFrame.Angles(0, math.rad(t[3] or 0), 0))
				if m then m.Name = "Stage" .. i .. "_" .. m.Name table.insert(s.things, m) lamp(m, false) end
			end
			-- bullets for everybody who holds the place
			local tpl = HG:FindFirstChild("InspectModels") and HG.InspectModels:FindFirstChild("AmmoBox")
			if tpl then
				for k = -1, 1, 2 do
					local b = tpl:Clone()
					if b:IsA("BasePart") then local m = Instance.new("Model") b.Parent = m m.PrimaryPart = b b = m end
					for _, d in ipairs(b:GetDescendants()) do if d:IsA("BasePart") then d.Anchored, d.CanCollide, d.CanTouch = true, false, false end end
					b:ScaleTo(1.6)
					local at = ctx.floor(s.at + (s.box or V3(0, 0, 9)) + V3(k * 1.3, 2, 0))
					b:PivotTo(CFrame.new(at) * CFrame.Angles(0, k * 0.3, 0))
					local cf, size = b:GetBoundingBox()
					b:PivotTo(b:GetPivot() + V3(0, at.Y - (cf.Position.Y - size.Y / 2), 0))
					b.Name = "SwarmAmmo" b.Parent = box
				end
			end
		end
	end

	---------------------------------------------------------------- the boat. A real body: you stand on its deck while it leaves
	local WATER = -7.6
	local DOCK = CFrame.new(C.boat.dock) * CFrame.Angles(0, math.pi, 0)
	local function curve(list, u) -- a bezier through four points, looking where it goes
		local a, b, c, d = list[1], list[2], list[3], list[4]
		local v = 1 - u
		local p = a * v ^ 3 + b * (3 * v * v * u) + c * (3 * v * u * u) + d * u ^ 3
		local t = (b - a) * (3 * v * v) + (c - b) * (6 * v * u) + (d - c) * (3 * u * u)
		t = flat(t)
		return CFrame.lookAt(V3(p.X, WATER, p.Z), V3(p.X, WATER, p.Z) + (t.Magnitude > 0.1 and t.Unit or Vector3.zAxis))
	end
	local function makeBoat()
		if boat then boat.m:Destroy() boat = nil end
		local m = piece("TK_Boat", curve(C.boat.come, 0), box)
		if not m then return end
		m.Name = "LastBoat"
		m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		local r = m.PrimaryPart
		r.Size, r.Anchored, r.CustomPhysicalProperties = V3(14, 2, 50), true, PhysicalProperties.new(4, 0.3, 0)
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") and d ~= r then
				local w = Instance.new("WeldConstraint") w.Part0, w.Part1, w.Parent = r, d, d
				d.Massless, d.Anchored = true, false
				if d.CanCollide then d.CustomPhysicalProperties = PhysicalProperties.new(0.5, 1.2, 0) end
			elseif d:IsA("Attachment") and d:GetAttribute("Kind") == "beam" then
				local l = Instance.new("SpotLight") l.Face, l.Angle, l.Range, l.Brightness, l.Color, l.Shadows, l.Parent = Enum.NormalId.Front, 26, 60, 8, Color3.fromRGB(255, 244, 220), true, d
			elseif d:IsA("Attachment") and d:GetAttribute("Kind") == "light" then
				local l = Instance.new("PointLight") l.Range, l.Brightness, l.Color, l.Parent = 34, 1.6, Color3.fromRGB(255, 220, 170), d
			elseif d:IsA("Attachment") and d:GetAttribute("Kind") == "name" then
				local p = Instance.new("Part")
				p.Name, p.Size, p.Transparency, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = "Name", V3(11, 1.9, 0.05), 1, false, false, false, true
				p.CFrame = d.WorldCFrame * CFrame.Angles(0, math.pi, 0)
				local w = Instance.new("WeldConstraint") w.Part0, w.Part1, w.Parent = r, p, p
				local g = Instance.new("SurfaceGui") g.Face, g.SizingMode, g.PixelsPerStud, g.LightInfluence, g.Parent = Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.PixelsPerStud, 40, 1, p
				local t = Instance.new("TextLabel") t.Size, t.BackgroundTransparency, t.Text, t.TextScaled, t.TextColor3, t.Parent = UDim2.fromScale(1, 1), 1, "第三夜見丸", true, Color3.fromRGB(196, 190, 176), g
				t.FontFace = Font.new("rbxasset://fonts/families/NotoSerifJP.json", Enum.FontWeight.Bold)
				p.Parent = m
			end
		end
		local a = Instance.new("Attachment") a.Name, a.Parent = "Drive", r
		local ap = Instance.new("AlignPosition") ap.Mode, ap.Attachment0, ap.MaxForce, ap.Responsiveness, ap.MaxVelocity = Enum.PositionAlignmentMode.OneAttachment, a, math.huge, 14, 60
		local ao = Instance.new("AlignOrientation") ao.Mode, ao.Attachment0, ao.MaxTorque, ao.Responsiveness, ao.MaxAngularVelocity = Enum.OrientationAlignmentMode.OneAttachment, a, math.huge, 14, 3
		ap.Position, ao.CFrame = r.Position, r.CFrame.Rotation
		ap.Parent, ao.Parent = r, r
		r.Anchored = false
		pcall(function() r:SetNetworkOwner(nil) end)
		local eng = Instance.new("Sound") eng.SoundId, eng.Looped, eng.Volume, eng.RollOffMaxDistance, eng.RollOffMinDistance, eng.PlaybackSpeed, eng.Parent = "rbxassetid://" .. C.boat.engine, true, 0.7, 320, 24, 0.55, r
		eng:Play()
		boat = { m = m, r = r, ap = ap, ao = ao, u = 0, want = 0, path = C.boat.come }
	end
	local function sail(dt)
		if not boat or not boat.r.Parent then return end
		if boat.leave then boat.u = math.min(1, boat.u + dt / C.boat.leaveTime * math.clamp((os.clock() - boat.leave) / 7, 0.04, 1)) else boat.u += math.clamp(boat.want - boat.u, 0, dt * 0.09) end
		local cf = curve(boat.path, boat.u)
		if not boat.leave and boat.u > 0.995 then cf = DOCK end
		local t = os.clock()
		boat.ap.Position = cf.Position + V3(0, math.sin(t * 0.9) * 0.1, 0)
		boat.ao.CFrame = cf.Rotation * CFrame.Angles(math.sin(t * 0.7) * 0.004, 0, math.sin(t * 0.53) * 0.007)
	end
	local function aboard(root)
		if not boat or not boat.r.Parent then return false end
		local l = boat.r.CFrame:PointToObjectSpace(root.Position)
		return math.abs(l.X) < 12.6 and l.Z > -47 and l.Z < 41.6 and l.Y > 7.4 and l.Y < 34
	end

	---------------------------------------------------------------- the dead: where they come from
	local rp = RaycastParams.new()
	rp.FilterType, rp.RespectCanCollide = Enum.RaycastFilterType.Exclude, true
	local function filter()
		local ex = { enemies }
		for _, n in ipairs({ "Vehicles", "WarFx", "Allies" }) do local f = workspace:FindFirstChild(n) if f then ex[#ex + 1] = f end end
		for _, q in ipairs(Players:GetPlayers()) do if q.Character then ex[#ex + 1] = q.Character end end
		rp.FilterDescendantsInstances = ex
	end
	local function ground(x, z, roof)
		if x < -242 or x > 254 or z < -198 or z > 168 then return nil end
		local h = workspace:Raycast(V3(x, 90, z), V3(0, -140, 0), rp)
		if not h or h.Normal.Y < 0.7 then return nil end
		local y = h.Position.Y
		if roof then return y > 11 and y < 46 and h.Position or nil end
		if y < -4 or y > 7 then return nil end
		return h.Position
	end
	local function ways(center, n) -- some places out of sight, in different directions
		filter()
		local near = people(1)
		local found, tries = {}, 0
		while #found < n and tries < 70 do
			tries += 1
			local roof = st.i >= 2 and #found == 0 and tries < 24 and math.random() < 0.5
			local a, r = math.random() * math.pi * 2, roof and math.random(28, 84) or math.random(78, 138)
			local p = ground(center.X + math.cos(a) * r, center.Z + math.sin(a) * r, roof)
			if p then
				local ok = true
				for _, f in ipairs(found) do if (flat(f.p - center).Unit):Dot(flat(p - center).Unit) > 0.6 then ok = false end end
				for _, q in ipairs(near) do
					local d = (q.Position - p).Magnitude
					if d < (roof and 26 or 52) then ok = false break end
					if ok and tries < 46 and d < 120 and not roof and not workspace:Raycast(q.Position + V3(0, 1.5, 0), (p + V3(0, 3, 0)) - (q.Position + V3(0, 1.5, 0)), rp) then ok = false break end
				end
				if ok then found[#found + 1] = { p = p, roof = roof } end
			end
		end
		return found
	end
	local function spawnOne(at, special)
		local spawn = _G.TLN_SpawnZombie
		if not spawn then return nil end
		local name = special or _G.TLN_HordeTemplate()
		local m, b = spawn(at + V3(math.random(-50, 50) / 10, 3.2, math.random(-50, 50) / 10), 2 + st.i, { horde = special == nil, template = name })
		if not m then return nil end
		m:SetAttribute("Horde", true) -- it knows where you are
		local hum, root = m:FindFirstChildOfClass("Humanoid"), m.PrimaryPart or m:FindFirstChild("HumanoidRootPart")
		herd[m] = { b = b, hum = hum, root = root }
		hum.Died:Once(function()
			herd[m] = nil
			bodies[#bodies + 1] = m
			while #bodies > BODIES do local x = table.remove(bodies, 1) if x.Parent then x:Destroy() end end
			if not st or ctx.over() then return end
			st.kills += 1
			local p = Players:GetPlayerByUserId(tonumber(m:GetAttribute("LastHitBy")) or 0)
			if p and p:GetAttribute("WarSide") == 1 and os.clock() - (tonumber(m:GetAttribute("LastHitStamp")) or os.clock()) < 12 then
				p:SetAttribute("WarKills", (p:GetAttribute("WarKills") or 0) + 1)
			end
		end)
		return m
	end

	---------------------------------------------------------------- they climb (EnemyHunt: in a swarm every one of them can, up any wall) and they drop from the roofs
	local function falling()
		for m, h in pairs(herd) do
			local root, hum = h.root, h.hum
			if not m.Parent or not root.Parent or hum.Health <= 0 then herd[m] = nil continue end
			local air = hum.FloorMaterial == Enum.Material.Air and not hum.PlatformStand
			if air and root.AssemblyLinearVelocity.Y < -16 and not h.fall then
				local t = h.b and h.b.animator and h.b.animator.tracks and h.b.animator.tracks.fall
				if t then t.Priority = Enum.AnimationPriority.Action4 t:Play(0.12) h.fall = t end
			elseif h.fall and not air then h.fall:Stop(0.12) h.fall = nil end
		end
	end
	-- they tear at steel too: every one on or beside a vehicle costs it a little
	local function claws()
		local v = workspace:FindFirstChild("Vehicles")
		for _, m in ipairs(v and v:GetChildren() or {}) do
			local hp, max = tonumber(m:GetAttribute("WarHP")), tonumber(m:GetAttribute("WarMaxHP"))
			if hp and max and hp > 0 and not m:GetAttribute("Wreck") then
				local cf, size = m:GetBoundingBox()
				local n = 0
				for _, h in pairs(herd) do
					local l = cf:PointToObjectSpace(h.root.Position)
					if math.abs(l.X) < size.X / 2 + 2.5 and math.abs(l.Z) < size.Z / 2 + 2.5 and math.abs(l.Y) < size.Y / 2 + 4 then n += 1 end
				end
				if n > 0 then
					local hit = max * C.claw * math.min(n, 12)
					if hp > hit then m:SetAttribute("WarHP", hp - hit) else if _G.TLN_BlastVehicles then _G.TLN_BlastVehicles(cf.Position, 6, max, nil) end end
				end
			end
		end
	end

	---------------------------------------------------------------- the run
	local point, home
	local function place()
		local s = C.stages[st.i]
		local p = s.at
		if st.phase == "board" and boat then p = V3(C.boat.dock.X - 14, s.at.Y, C.boat.dock.Z - 9) end
		point.Position = p
		local prev = C.stages[st.i - 1]
		home.Position = st.phase == "go" and (prev and prev.back or C.start) or s.back
	end
	function S.points() return { { part = point, key = "Swarm", owner = 1, v = -1, contested = st ~= nil and st.phase ~= "go" } } end
	function S.entry() return home end
	local function total() local n = 0 for _ in pairs(herd) do n += 1 end return n end
	local function phase(name)
		st.phase, st.at = name, os.clock()
		set("Phase", name)
		place()
		if ctx.moved then ctx.moved(name == "go") end -- a new place: old orders are over
	end
	local function stage(i)
		st.i, st.bar, st.ways, st.surge, st.sent = i, 0, nil, 0, {}
		set("Stage", i) set("Bar", 0) set("State", "run")
		phase("go")
		local s = C.stages[i]
		say(s.go, i == 1 and "Both armies go together. Nobody is coming from the sky." or nil, "plain", 4)
		for k = 0, 1 do -- both flags go up where you have to hold
			local ok, Kit = pcall(function() return require(Modules:FindFirstChild("FlagKit") or SS:FindFirstChild("FlagKit")) end)
			if ok and Kit and Kit.pole then
				pcall(function()
					local m = Kit.pole(nil, CFrame.new(ctx.floor(s.at + (s.flags or V3(14, 2, 14)) + V3(k * 7, 0, 0))), { height = 22, flag = 6.4 })
					m.Parent = box Kit.set(m, k == 0 and "Union" or "Sakura") Kit.raise(m, 1)
				end)
			end
		end
	end
	local function done()
		local s = C.stages[st.i]
		for _, m in ipairs(s.things) do
			if s.clears then -- what was in the way is gone
				sound(C.sound.metal, m:GetPivot().Position, 1.2)
				m:Destroy()
			else lamp(m, true) end
		end
		for _, p in ipairs(Players:GetPlayers()) do ctx.refill(p, 1) end
		-- who is far away goes somewhere else
		local near = people(1)
		for m, h in pairs(herd) do
			local close = false
			for _, r in ipairs(near) do if (r.Position - h.root.Position).Magnitude < 90 then close = true break end end
			if not close then m:Destroy() herd[m] = nil end
		end
		say(s.done, "Ammunition for everybody. Move.", "good", 4)
		sound(C.sound.done, s.at, 1, 900)
		task.delay(4.3, function() if running and st and not ctx.over() then stage(st.i + 1) end end)
		st.phase = "wait"
	end
	function S.fell(p)
		if not st or ctx.over() then return end
		st.lives -= 1
		set("Lives", st.lives)
		if st.lives == 3 then say("THREE LIVES LEFT", "For all of you together.", "bad", 3)
		elseif st.lives == 0 then say("NO LIVES LEFT", "If one more falls, it is over.", "bad", 4)
		elseif st.lives < 0 then ctx.finish(2) end
	end
	local function share() -- every new pair of hands brings lives
		for _, p in ipairs(Players:GetPlayers()) do if not st.seen[p.UserId] then st.seen[p.UserId] = true st.lives += C.lives.each set("Lives", st.lives) end end
	end
	function S.begin()
		S.stop()
		running = true
		build()
		point, home = map:FindFirstChild("SwarmPoint") or Instance.new("Part"), map:FindFirstChild("SwarmStart") or Instance.new("Part")
		for n, p in pairs({ SwarmPoint = point, SwarmStart = home }) do
			p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency, p.Size, p.Parent = n, true, false, false, false, 1, Vector3.one, map
		end
		st = { i = 1, bar = 0, kills = 0, lives = C.lives.base, seen = {}, phase = "go", at = os.clock(), nextWay = 0 }
		set("Kills", 0) set("Lives", st.lives)
		makeBoat()
		st.i = 1 st.sent = {} set("Stage", 1) set("Bar", 0) phase("go")
		task.delay(9, function() if running and st and st.i == 1 and st.phase == "go" then stage(1) end end)
	end
	function S.stop()
		running = false
		for m in pairs(herd) do m:Destroy() end
		table.clear(herd) table.clear(bodies)
		for _, m in ipairs(enemies:GetChildren()) do if m:GetAttribute("Human") ~= true then m:Destroy() end end
		if boat then boat.m:Destroy() boat = nil end
		if box then box:Destroy() box = nil end
		st = nil
	end

	local tSpawn, tClaw, tAmmo = 0, 0, 0
	function S.tick(dt)
		if not st or ctx.over() then return end
		share()
		local s = C.stages[st.i]
		local all = people(1)
		local here, dead = 0, 0
		local R = s.radius or C.radius
		for _, r in ipairs(all) do if flat(r.Position - point.Position).Magnitude < R and math.abs(r.Position.Y - point.Position.Y) < 26 then here += 1 end end
		for _, h in pairs(herd) do if flat(h.root.Position - point.Position).Magnitude < R * 0.75 and math.abs(h.root.Position.Y - point.Position.Y) < 14 then dead += 1 end end
		local players = math.max(1, #Players:GetPlayers())
		local want = 0
		if st.phase == "go" then
			want = math.min(C.cap, 8 + st.i * 3 + players * 2)
			for _, p in ipairs(Players:GetPlayers()) do -- the first of the players who is there starts it
				local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
				if r and h and h.Health > 0 and flat(r.Position - point.Position).Magnitude < R * 0.8 and math.abs(r.Position.Y - point.Position.Y) < 26 and os.clock() - st.at > 2 then
					phase("hold")
					say("HOLD " .. s.name, s.job, "plain", 4)
					sound(C.sound.siren, s.at, 1.1, 1200)
					if s.boat then for _, m in ipairs(s.things) do lamp(m, true) end end
					st.ways = nil
					break
				end
			end
		elseif st.phase == "hold" then
			local state = here == 0 and "stop" or dead > math.max(7, here * 3) and "slow" or "run"
			set("State", state)
			st.bar = math.min(1, st.bar + dt / s.time * (state == "run" and 1 or state == "slow" and 0.35 or 0))
			set("Bar", math.floor(st.bar * 500) / 500)
			want = 14 + st.i * 4 + players * 4
			for k, at in ipairs({ 0.3, 0.62, 0.85 }) do -- now and then all of them at once
				if st.bar >= at and not st.sent[k] then
					st.sent[k] = true
					st.surge, st.ways = os.clock() + 13, nil
					if k == 2 then say("THEY COME OVER THE WALLS", "Watch the roofs.", "bad", 3) sound(C.sound.scream, s.at, 1, 900) end
					for _ = 1, k == 1 and 1 or math.min(3, st.i) do
						local w = ways(point.Position, 1)[1]
						local list = C.special[st.i] or C.special[#C.special]
						if w then spawnOne(w.roof and ctx.floor(w.p) or w.p, list[math.random(#list)]) end
					end
				end
			end
			if (st.surge or 0) > os.clock() then want += 14 end
			want = math.min(C.cap, want)
			if s.boat and boat then
				boat.want = 1 - (1 - st.bar) ^ 1.5
				if st.bar > 0.12 and not st.horn then st.horn = true sound(C.sound.horn, boat.r.Position, 2, 2600) say("A LIGHT ON THE WATER", "It has seen the lamp.", "good", 3.5) end
			end
			if st.bar >= 1 then
				if s.boat then
					phase("board")
					st.leaves = now() + C.boat.wait
					workspace:SetAttribute("War_EndsAt", st.leaves)
					if boat then boat.want = 1 sound(C.sound.horn, boat.r.Position, 2, 2600) end
					say("GET ON THE BOAT", "It does not wait.", "good", 5)
				else done() end
			end
		elseif st.phase == "board" then
			want = C.cap
			local left = st.leaves - now()
			set("Bar", math.clamp(left / C.boat.wait, 0, 1))
			local on, alive = 0, 0
			for _, p in ipairs(Players:GetPlayers()) do
				local r, h = p.Character and p.Character:FindFirstChild("HumanoidRootPart"), p.Character and p.Character:FindFirstChildOfClass("Humanoid")
				if r and h and h.Health > 0 then alive += 1 if aboard(r) then on += 1 end end
			end
			if left <= 0 or (on > 0 and on == alive and alive == #Players:GetPlayers() and os.clock() - st.at > 8) then
				st.phase = "gone" set("Phase", "gone")
				for _, p in ipairs(Players:GetPlayers()) do
					local r, h = p.Character and p.Character:FindFirstChild("HumanoidRootPart"), p.Character and p.Character:FindFirstChildOfClass("Humanoid")
					p:SetAttribute("SwarmOut", r ~= nil and h ~= nil and h.Health > 0 and aboard(r))
				end
				if boat then
					sound(C.sound.horn, boat.r.Position, 2, 2600)
					boat.leave, boat.u, boat.path = os.clock(), 0, C.boat.go
				end
				if on == 0 then say("THE BOAT IS GONE", "Nobody was on it.", "bad", 5) end
				task.delay(on > 0 and 7 or 4, function() if running and not ctx.over() then ctx.finish(on > 0 and 1 or 2) end end)
			end
		end
		-- the dead come
		tSpawn += dt
		if want > 0 then
			if not st.ways or os.clock() > st.nextWay then
				st.ways = ways(point.Position, math.random(2, 3))
				st.nextWay = os.clock() + 9 + math.random() * 5
			end
			local n = total()
			local k = math.min(st.phase == "go" and 1 or 3, want - n)
			for _ = 1, k do local w = st.ways[math.random(math.max(1, #st.ways))] if w then spawnOne(w.p) end end
		end
		tClaw += dt if tClaw >= 1 then tClaw = 0 claws() end
		tAmmo += dt
		if tAmmo >= 5 then
			tAmmo = 0
			for _, b in ipairs(box:GetChildren()) do
				if b.Name == "SwarmAmmo" then for _, p in ipairs(Players:GetPlayers()) do local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") if r and (r.Position - b:GetPivot().Position).Magnitude < 11 then ctx.refill(p, 1 / 3) end end end
			end
		end
		set("Kills", st.kills)
	end
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		if not running then return end
		sail(dt)
		acc += dt
		if acc >= 0.1 then acc = 0 local ok, err = pcall(falling) if not ok and not S.said then S.said = true warn("[SwarmMode] fall: " .. tostring(err)) end end
	end)
	S.herd, S.state = herd, function() return st, boat end
	return S
end
