--!nocheck
-- RoadWreckClient (StarterPlayerScripts, Highway only, Dec 26 2026): lamps, poles and trees that fall over, dust and sound for cars that are thrown
-- aside or rolled flat; and the driver's own machine opens the way at once, so the truck does not bounce off a thing that is about to give.
local RS, RunService, Players, Debris = game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("Players"), game:GetService("Debris")
local HG = RS:WaitForChild("HorrorGame")
local PlaceConfig = require(HG:WaitForChild("Modules"):WaitForChild("PlaceConfig"))
if PlaceConfig.matchMode() ~= "Endless" and workspace:GetAttribute("PlaceMode") ~= "Endless" then return end
local root = workspace:WaitForChild("HighwayChunks", 60)
local fx = HG:WaitForChild("Remotes"):WaitForChild("RoadWreckFx", 60)
if not root or not fx then return end
local Kind = require(HG.Modules:WaitForChild("RoadKind"))
local player, cam, rnd, V3 = Players.LocalPlayer, workspace.CurrentCamera, Random.new(), Vector3.new
local folder = Instance.new("Folder") folder.Name = "RoadFX" folder.Parent = workspace
local METAL, STONE = "rbxassetid://9120823488", "rbxassetid://9125486602"
local function at(pos) local p = Instance.new("Part") p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency, p.Size, p.Position, p.Parent = true, false, false, false, 1, V3(0.4, 0.4, 0.4), pos, folder return p end
local function sound(id, pos, vol, pitch, cut)
	local a = at(pos)
	local s = Instance.new("Sound") s.SoundId, s.Volume, s.PlaybackSpeed, s.RollOffMode, s.RollOffMinDistance, s.RollOffMaxDistance, s.Parent = id, vol, pitch, Enum.RollOffMode.InverseTapered, 16, 320, a
	s:Play()
	Debris:AddItem(a, cut or 3)
end
local function dust(pos, n, size, color)
	local a = at(pos)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color, e.LightInfluence = ColorSequence.new(color or Color3.fromRGB(122, 118, 110)), 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.4), NumberSequenceKeypoint.new(1, size) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime, e.Speed, e.SpreadAngle, e.Drag, e.Rotation, e.RotSpeed, e.Rate = NumberRange.new(1.2, 2.6), NumberRange.new(4, 14), Vector2.new(180, 180), 3, NumberRange.new(0, 360), NumberRange.new(-30, 30), 0
	e.Parent = a
	e:Emit(n)
	Debris:AddItem(a, 4)
end
local near = function(pos, d) return (pos - cam.CFrame.Position).Magnitude < d end
fx.OnClientEvent:Connect(function(what, pos, x)
	if typeof(pos) ~= "Vector3" or not near(pos, 300) then return end
	if what == "hit" then
		sound(METAL, pos, math.clamp((tonumber(x) or 20) / 45, 0.4, 1.3), rnd:NextNumber(0.75, 0.95), 2.4)
		dust(pos, 9, 6)
	else
		sound(METAL, pos, 1.2, rnd:NextNumber(0.55, 0.7), 3)
		dust(pos, 12, 7)
		if x then
			local a = at(pos)
			local f = Instance.new("Fire") f.Size, f.Heat, f.Color, f.SecondaryColor, f.Parent = 5, 6, Color3.fromRGB(214, 128, 52), Color3.fromRGB(60, 40, 30), a
			Debris:AddItem(a, 25)
		end
	end
end)

local falling = {}
local DUR = { tree = 1.8, pole = 1.3, rail = 0.5, small = 0.45, block = 0.6 }
local function watch(m)
	if not m:IsA("Model") or not Kind.of(m) then return end
	local function go()
		local dir = m:GetAttribute("Fall")
		if typeof(dir) ~= "Vector3" or falling[m] then return end
		local k = Kind.of(m)
		local cf = m:GetPivot()
		local box, size = m:GetBoundingBox()
		local foot = V3(cf.Position.X, box.Position.Y - size.Y / 2, cf.Position.Z)
		falling[m] = { from = cf, foot = foot, axis = V3(0, 1, 0):Cross(dir), dir = dir, kind = k, t0 = os.clock() - math.clamp(workspace:GetServerTimeNow() - (m:GetAttribute("FallAt") or 0), 0, 5) }
		if near(foot, 260) then
			sound(METAL, foot, k == "small" and 0.35 or 0.8, k == "tree" and 0.6 or rnd:NextNumber(1.1, 1.4), 2)
			if k == "small" then dust(foot + V3(0, 1, 0), 4, 3) end
		end
	end
	m:GetAttributeChangedSignal("Fall"):Connect(go)
	if m:GetAttribute("Fall") then go() end
end
local function chunk(c)
	for _, m in ipairs(c:GetChildren()) do watch(m) end
	c.ChildAdded:Connect(watch)
end
for _, c in ipairs(root:GetChildren()) do chunk(c) end
root.ChildAdded:Connect(chunk)
RunService.Heartbeat:Connect(function()
	for m, f in pairs(falling) do
		if not m.Parent then falling[m] = nil continue end
		local k = math.clamp((os.clock() - f.t0) / (DUR[f.kind] or 0.6), 0, 1)
		local a = k * k * math.rad(f.kind == "small" and 78 or 87)
		local slide = (f.kind == "small" or f.kind == "block" or f.kind == "rail") and f.dir * 5 * (1 - (1 - k) ^ 2) or V3()
		local turn = CFrame.new(f.foot + slide) * CFrame.fromAxisAngle(f.axis, a) * CFrame.new(-f.foot)
		m:PivotTo(turn * f.from)
		if k >= 1 then
			falling[m] = nil
			if (f.kind == "tree" or f.kind == "pole") and near(f.foot, 260) then dust(f.foot + f.dir * 9, 14, 8) sound(STONE, f.foot + f.dir * 9, 0.5, 1.5, 2) end
		end
	end
end)

-- the driver
local op = OverlapParams.new()
op.FilterType, op.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { root }
while true do
	RunService.Heartbeat:Wait()
	local ch = player.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	local v = seat and seat.Name == "DriveSeat" and seat.Parent and seat.Parent.Parent
	local body = v and v:FindFirstChild("Chassis")
	if body then
		local vel = body.AssemblyLinearVelocity * V3(1, 0, 1)
		local sp = vel.Magnitude
		if sp > 5 then
			local dir, size, heavy = vel.Unit, v:GetAttribute("CrushBox") or V3(11, 8, 22), v:GetAttribute("Tracked") == true
			for _, p in ipairs(workspace:GetPartBoundsInBox(CFrame.lookAt(body.Position + dir * (size.Z * 0.5 + sp * 0.1), body.Position + dir * 100) + V3(0, 2, 0), V3(size.X, size.Y, 4 + sp * 0.28), op)) do
				if p.CanCollide then
					local m = Kind.model(p, root)
					local k = m and Kind.of(m)
					if k and Kind.breaks(k, sp, heavy) and not Kind.keep(m) then
						p.CanCollide = false
						task.spawn(function() -- closed again once the vehicle is clear of it
							task.wait(1.2)
							while p.Parent and v.Parent and (p.Position - body.Position).Magnitude < 24 do task.wait(0.3) end
							if p.Parent and not m:GetAttribute("Fall") and not m:GetAttribute("Flat") then p.CanCollide = true end
						end)
					end
				end
			end
		end
	else task.wait(0.25) end
end
