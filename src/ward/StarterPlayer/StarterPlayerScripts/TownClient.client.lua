--!nocheck
-- TownClient (client, Dec 25 2026): draws what TownWreck decides. Pieces of wall thrown, dust, trees and poles falling over, craters;
-- and lets the driver's own machine open the way at once, so a truck does not bounce off a fence that is about to break.
local RS, CS, RunService, Players, Debris = game:GetService("ReplicatedStorage"), game:GetService("CollectionService"), game:GetService("RunService"), game:GetService("Players"), game:GetService("Debris")
local HG = RS:WaitForChild("HorrorGame")
if not require(HG:WaitForChild("Modules"):WaitForChild("PlaceConfig")).isMatch() then return end
local fx = HG:WaitForChild("Remotes"):WaitForChild("DestructionFx", 60)
local kit = HG:WaitForChild("TownFx", 30)
if not fx or not kit then return end
local player, cam = Players.LocalPlayer, workspace.CurrentCamera
local folder = Instance.new("Folder") folder.Name = "TownFX" folder.Parent = workspace
local rnd, V3 = Random.new(), Vector3.new
local chunks = {}
for _, d in ipairs(kit:WaitForChild("TK_Chunks"):GetDescendants()) do if d:IsA("MeshPart") then table.insert(chunks, d) end end
local SND = { stone = "rbxassetid://9125486602", metal = "rbxassetid://9120823488", blast = "rbxassetid://138533090376585" }
local GLASS = { "rbxassetid://9114614607", "rbxassetid://9114614800", "rbxassetid://9114615010", "rbxassetid://9113850745" }
local slivers, sharp = {}, 0
for _, d in ipairs(kit:WaitForChild("TK_Shards", 20) and kit.TK_Shards:GetDescendants() or {}) do if d:IsA("MeshPart") then table.insert(slivers, d) end end
local function at(pos) local p = Instance.new("Part") p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency, p.Size, p.Position, p.Parent = true, false, false, false, 1, V3(0.4, 0.4, 0.4), pos, folder return p end
local function sound(id, pos, vol, pitch, cut)
	local a = at(pos)
	local s = Instance.new("Sound") s.SoundId, s.Volume, s.PlaybackSpeed, s.RollOffMode, s.RollOffMinDistance, s.RollOffMaxDistance, s.Parent = id, vol, pitch or 1, Enum.RollOffMode.InverseTapered, 16, 320, a
	s:Play()
	Debris:AddItem(a, cut or 4)
end
local function dust(pos, n, size, color, life)
	local a = at(pos)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color, e.LightInfluence = ColorSequence.new(color or Color3.fromRGB(126, 120, 110)), 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.4), NumberSequenceKeypoint.new(1, size) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime, e.Speed, e.SpreadAngle, e.Drag, e.Acceleration, e.Rotation, e.RotSpeed, e.Rate = NumberRange.new(life or 1.6, (life or 1.6) * 1.8), NumberRange.new(4, 15), Vector2.new(180, 180), 3, V3(0, -1.5, 0), NumberRange.new(0, 360), NumberRange.new(-30, 30), 0
	e.Parent = a
	e:Emit(n)
	Debris:AddItem(a, 5)
end
local flying = 0
local function throw(pos, n, color, power)
	n = math.min(n, 64 - flying)
	if (pos - cam.CFrame.Position).Magnitude > 260 then return end
	for _ = 1, n do
		local c = chunks[rnd:NextInteger(1, #chunks)]:Clone()
		local s = rnd:NextNumber(0.3, 1.05)
		c.Size *= s
		c.Anchored, c.CanCollide, c.CanQuery, c.CanTouch, c.CastShadow = false, true, false, false, false
		if c.Name == "Skin" and color then c.Color = color end
		pcall(function() c.CollisionGroup = "DeadBody" end)
		flying += 1
		c.Destroying:Once(function() flying -= 1 end)
		c.CFrame = CFrame.new(pos + V3(rnd:NextNumber(-2.4, 2.4), rnd:NextNumber(-2.5, 2.5), rnd:NextNumber(-2.4, 2.4))) * CFrame.Angles(rnd:NextNumber(0, 6), rnd:NextNumber(0, 6), 0)
		c.Parent = folder
		c.AssemblyLinearVelocity = V3(rnd:NextNumber(-1, 1), rnd:NextNumber(0.1, 1), rnd:NextNumber(-1, 1)) * (power or 26)
		c.AssemblyAngularVelocity = V3(rnd:NextNumber(-9, 9), rnd:NextNumber(-9, 9), rnd:NextNumber(-9, 9))
		Debris:AddItem(c, rnd:NextNumber(3.5, 7))
	end
end
-- (everything breaks 1) a pane goes: shards fall out of the whole frame, most of them the way the bullet went
local function glass(e, loud)
	local pos, s = e.cf.Position, e.size
	local away = (pos - cam.CFrame.Position).Magnitude
	if loud then sound(GLASS[rnd:NextInteger(1, #GLASS)], pos, 0.9, rnd:NextNumber(0.92, 1.12), 3.2) end
	if away > 240 or #slivers == 0 then return end
	local dir = typeof(e.dir) == "Vector3" and e.dir or e.cf.LookVector
	local n = math.clamp(math.floor(math.max(s.X, s.Z) * s.Y / 3), 6, away > 90 and 9 or 20)
	for _ = 1, n do
		if sharp > 130 then break end
		local c = slivers[rnd:NextInteger(1, #slivers)]:Clone()
		c.Size *= V3(1, 1, 1) * rnd:NextNumber(0.6, 1.5)
		c.Anchored, c.CanCollide, c.CanQuery, c.CanTouch, c.CastShadow = false, true, false, false, false
		c.CFrame = e.cf * CFrame.new(s.X * rnd:NextNumber(-0.48, 0.48), s.Y * rnd:NextNumber(-0.48, 0.48), s.Z * rnd:NextNumber(-0.48, 0.48)) * CFrame.Angles(rnd:NextNumber(-0.5, 0.5), rnd:NextNumber(-0.5, 0.5), rnd:NextNumber(0, 6))
		c.Parent = folder
		c.AssemblyLinearVelocity = dir * rnd:NextNumber(3, 17) + V3(rnd:NextNumber(-3, 3), rnd:NextNumber(-2, 3), rnd:NextNumber(-3, 3))
		c.AssemblyAngularVelocity = V3(rnd:NextNumber(-10, 10), rnd:NextNumber(-10, 10), rnd:NextNumber(-10, 10))
		sharp += 1
		pcall(function() c.CollisionGroup = "DeadBody" end)
		task.delay(rnd:NextNumber(4, 8), function() sharp -= 1 c:Destroy() end)
	end
end
fx.OnClientEvent:Connect(function(d)
	if type(d) ~= "table" or typeof(d.pos) ~= "Vector3" then return end
	if d.kind == "glass" then for i, e in ipairs(type(d.list) == "table" and d.list or {}) do glass(e, i <= 3) end
	elseif d.kind == "piece" then throw(d.pos, d.n or 8, d.color) dust(d.pos, 14, 9) sound(SND.stone, d.pos, 0.8, rnd:NextNumber(1.3, 1.7), 2.4)
	elseif d.kind == "wreck" then
		throw(d.pos, 3, Color3.fromRGB(60, 60, 62), 16) dust(d.pos, 8, 6, Color3.fromRGB(96, 92, 86)) sound(SND.metal, d.pos, 1, rnd:NextNumber(0.8, 1), 2.6)
		if d.fire then
			local a = at(d.pos)
			local f = Instance.new("Fire") f.Size, f.Heat, f.Color, f.SecondaryColor, f.Parent = 5, 6, Color3.fromRGB(214, 128, 52), Color3.fromRGB(60, 40, 30), a
			Debris:AddItem(a, 22)
		end
	elseif d.kind == "bump" then if not d.soft then dust(d.pos, 4, 4) end sound(d.soft and SND.metal or SND.metal, d.pos, d.soft and 0.25 or 0.7, d.soft and 1.8 or 1.15, 1.2)
	elseif d.kind == "crater" then
		local c = kit.TK_Crater:Clone()
		c:ScaleTo(d.r or 0.6)
		c:PivotTo(CFrame.new(d.pos + V3(0, 0.24, 0)) * CFrame.Angles(0, rnd:NextNumber(0, 6), 0))
		c.Parent = folder
		Debris:AddItem(c, 150)
	end
end)

-- the lift: a black screen while it rides
task.spawn(function()
	local ev = HG.Remotes:WaitForChild("TownFade", 60)
	if not ev then return end
	local g = Instance.new("ScreenGui") g.Name, g.IgnoreGuiInset, g.ResetOnSpawn, g.DisplayOrder, g.Parent = "TownFade", true, false, 90, player:WaitForChild("PlayerGui")
	local f = Instance.new("Frame") f.Size, f.BackgroundColor3, f.BorderSizePixel, f.BackgroundTransparency, f.Parent = UDim2.fromScale(1, 1), Color3.new(), 0, 1, g
	ev.OnClientEvent:Connect(function(inT, hold)
		game:GetService("TweenService"):Create(f, TweenInfo.new(inT or 0.6), { BackgroundTransparency = 0 }):Play()
		task.wait((inT or 0.6) + (hold or 2))
		game:GetService("TweenService"):Create(f, TweenInfo.new(1), { BackgroundTransparency = 1 }):Play()
	end)
end)

-- things that fall over
local falling = {}
local FALL = { tree = 1.7, pole = 1.3, small = 0.45, furn = 0.4, heavy = 0.6 }
local function watch(m)
	if not m:IsA("Model") then return end
	local function go()
		local dir = m:GetAttribute("Fall")
		if typeof(dir) ~= "Vector3" then falling[m] = nil return end
		local late = workspace:GetServerTimeNow() - (m:GetAttribute("FallAt") or 0)
		local k = m:GetAttribute("Prop") or "small"
		falling[m] = { from = m:GetPivot(), axis = V3(0, 1, 0):Cross(dir), dir = dir, t0 = os.clock() - math.clamp(late, 0, 5), dur = FALL[k] or 0.6, kind = k }
		local pos = m:GetPivot().Position
		if (pos - cam.CFrame.Position).Magnitude < 240 then
			sound(k == "tree" and SND.metal or SND.metal, pos, 0.6, k == "tree" and 0.7 or 1.3, 2)
			if k == "furn" or k == "small" then dust(pos + V3(0, 2, 0), 5, 4) end
		end
	end
	m:GetAttributeChangedSignal("Fall"):Connect(go)
	if m:GetAttribute("Fall") then go() end
end
for _, m in ipairs(CS:GetTagged("TownProp")) do task.spawn(watch, m) end
CS:GetInstanceAddedSignal("TownProp"):Connect(watch)
RunService.Heartbeat:Connect(function()
	for m, f in pairs(falling) do
		if not m.Parent then falling[m] = nil continue end
		local k = math.clamp((os.clock() - f.t0) / f.dur, 0, 1)
		local a = k * k * math.rad(86)
		local slide = (f.kind == "small" or f.kind == "furn") and f.dir * 4 * (1 - (1 - k) ^ 2) or V3()
		m:PivotTo(CFrame.new(f.from.Position + slide) * CFrame.fromAxisAngle(f.axis, a) * f.from.Rotation)
		if k >= 1 then falling[m] = nil if f.kind == "tree" or f.kind == "pole" then local p = f.from.Position + f.dir * 9 dust(p, 16, 8) sound(SND.stone, p, 0.5, 1.6, 2) end end
	end
end)

-- the driver: what is about to break ahead of me is already open for me
local op = OverlapParams.new() op.FilterType = Enum.RaycastFilterType.Include
task.spawn(function()
	local wd = workspace:WaitForChild("WardDistricts", 60)
	local town = wd and wd:WaitForChild("Town", 30)
	if not town then return end
	op.FilterDescendantsInstances = { town }
	while true do
		RunService.Heartbeat:Wait()
		local ch = player.Character
		local hum = ch and ch:FindFirstChildOfClass("Humanoid")
		local seat = hum and hum.SeatPart
		local v = seat and seat:FindFirstAncestorOfClass("Model")
		while v and v.Parent and v.Parent.Name ~= "Vehicles" do v = v.Parent end
		if v and v:IsA("Model") and seat.Name == "DriveSeat" then
			local root = v.PrimaryPart
			local vel = root and root.AssemblyLinearVelocity * V3(1, 0, 1)
			if vel and vel.Magnitude > 6 then
				local dir, sp, size = vel.Unit, vel.Magnitude, v:GetAttribute("CrushBox") or V3(12, 9, 26)
				for _, p in ipairs(workspace:GetPartBoundsInBox(CFrame.lookAt(root.Position + dir * (size.Z * 0.5 + sp * 0.12), root.Position + dir * 100) + V3(0, 2.5, 0), V3(size.X, size.Y, 5 + sp * 0.3), op)) do
					local m = p:FindFirstAncestorOfClass("Model")
					local k = m and m:GetAttribute("Prop")
					if (k == "small" or k == "furn" or (k == "stump" or k == "arch" or k == "stone") and (v:GetAttribute("MaxHP") or 0) >= 2000 or k == "pole" and sp > 14 or k == "tree" and sp > 20) and p.CanCollide then p.CanCollide = false task.delay(3, function() if p.Parent and not m:GetAttribute("Fall") then p.CanCollide = true end end) end
				end
			end
		else task.wait(0.3) end
	end
end)

-- (crew 1) Dec 26 2026
-- (everything breaks 1) Jan 2 2027
