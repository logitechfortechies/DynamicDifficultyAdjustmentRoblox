--!nocheck
-- DestructionClient (client, match place) - Nov 23 2026
-- Draws what DestructionService decides (remote DestructionFx):
--   explode  : flash, fireball, smoke column, sparks, thrown chunks, scorch mark, boom, camera shake
--   collapse : the building shudders, then drops and leans into its own dust cloud while chunks rain
--              off it; animated locally (BulkMoveTo) from server time, then hidden until the server
--              swaps it for the ruin. Nothing here replicates.

local RS = game:GetService("ReplicatedStorage")
local HG = RS:WaitForChild("HorrorGame")
if not require(HG:WaitForChild("Modules"):WaitForChild("PlaceConfig")).isMatch() then return end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local fxRemote = HG:WaitForChild("Remotes"):WaitForChild("DestructionFx", 60)
if not fxRemote then return end

local SND = {
	blast = "rbxassetid://138533090376585",
	big = "rbxassetid://9114224721",
	collapse = "rbxassetid://9125486602",
	creak = "rbxassetid://9120823488",
}

local folder = Instance.new("Folder")
folder.Name = "DestructionFX"
folder.Parent = workspace

local function now() return workspace:GetServerTimeNow() end
local rnd = Random.new()

---------------------------------------------------------------------------- helpers
local function anchorPart(pos)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(0.5, 0.5, 0.5)
	p.CFrame = CFrame.new(pos)
	p.Parent = folder
	return p
end

local function sound(id, pos, vol, maxDist, life, pitch)
	local a = anchorPart(pos)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = vol
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 30
	s.RollOffMaxDistance = maxDist or 700
	s.PlaybackSpeed = pitch or 1
	s.Parent = a
	s:Play()
	Debris:AddItem(a, life or 8)
	return s
end

local function burst(pos, kind, n, scale)
	local fxm = require(HG.Modules.BlastFx)
	if fxm.burst and kind ~= "spark" then return fxm.burst(pos, kind, n, scale) end
	local a = anchorPart(pos)
	local e = Instance.new("ParticleEmitter")
	e.Rate = 0
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-60, 60)
	e.SpreadAngle = Vector2.new(180, 180)
	if kind == "fire" then
		e.Texture = "rbxasset://textures/particles/fire_main.dds"
		e.Color = ColorSequence.new(Color3.fromRGB(255, 230, 160), Color3.fromRGB(255, 80, 20))
		e.LightEmission = 1
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 5 * scale), NumberSequenceKeypoint.new(1, 10 * scale) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(0.35, 0.8)
		e.Speed = NumberRange.new(8 * scale, 22 * scale)
		e.Drag = 4
	elseif kind == "smoke" then
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Color = ColorSequence.new(Color3.fromRGB(60, 56, 52), Color3.fromRGB(28, 26, 24))
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 6 * scale), NumberSequenceKeypoint.new(1, 20 * scale) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(3, 6)
		e.Speed = NumberRange.new(3 * scale, 10 * scale)
		e.Drag = 1.5
		e.Acceleration = Vector3.new(0, 3, 0)
	elseif kind == "dust" then
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Color = ColorSequence.new(Color3.fromRGB(120, 112, 100), Color3.fromRGB(80, 76, 70))
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 8 * scale), NumberSequenceKeypoint.new(1, 26 * scale) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(4, 8)
		e.Speed = NumberRange.new(6 * scale, 18 * scale)
		e.SpreadAngle = Vector2.new(90, 20)
		e.Drag = 1.2
		e.Acceleration = Vector3.new(0, 1.5, 0)
	else -- sparks
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(Color3.fromRGB(255, 220, 120), Color3.fromRGB(255, 120, 40))
		e.LightEmission = 1
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
		e.Lifetime = NumberRange.new(0.4, 1.2)
		e.Speed = NumberRange.new(30 * scale, 60 * scale)
		e.Acceleration = Vector3.new(0, -60, 0)
	end
	e.Parent = a
	e:Emit(n)
	Debris:AddItem(a, 10)
end

local function chunks(pos, n, color, speed, size) -- (town 1) real broken pieces
	local kit = HG:FindFirstChild("TownFx")
	kit = kit and kit:FindFirstChild("TK_Chunks")
	if not kit then return end
	local list = {}
	for _, d in ipairs(kit:GetDescendants()) do if d:IsA("MeshPart") then table.insert(list, d) end end
	for _ = 1, n do
		local p = list[rnd:NextInteger(1, #list)]:Clone()
		p.Size *= rnd:NextNumber(0.4, 1.1) * (size or 1)
		if p.Name == "Skin" and color then p.Color = color end
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, true, false, false, false
		p.CFrame = CFrame.new(pos + Vector3.new(rnd:NextNumber(-1, 1), rnd:NextNumber(0, 1.5), rnd:NextNumber(-1, 1)) * 1.5) * CFrame.Angles(rnd:NextNumber(0, 6), rnd:NextNumber(0, 6), 0)
		p.Parent = folder
		p.AssemblyLinearVelocity = Vector3.new(rnd:NextNumber(-1, 1), rnd:NextNumber(0.6, 1.4), rnd:NextNumber(-1, 1)) * (speed or 40)
		p.AssemblyAngularVelocity = Vector3.new(rnd:NextNumber(-10, 10), rnd:NextNumber(-10, 10), rnd:NextNumber(-10, 10))
		Debris:AddItem(p, rnd:NextNumber(4, 7))
	end
end

---------------------------------------------------------------------------- camera shake
local shake = 0
RunService:BindToRenderStep("DestructionShake", Enum.RenderPriority.Camera.Value + 5, function(dt)
	if shake <= 0.001 then return end
	local a = shake
	camera.CFrame = camera.CFrame * CFrame.Angles(rnd:NextNumber(-a, a) * 0.02, rnd:NextNumber(-a, a) * 0.02, rnd:NextNumber(-a, a) * 0.012)
	shake = math.max(0, shake - dt * 2.2)
end)
local function addShake(pos, power, reach)
	local d = (camera.CFrame.Position - pos).Magnitude
	if d < reach then shake = math.max(shake, power * (1 - d / reach)) end
end

---------------------------------------------------------------------------- explosions
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude

local BlastFx = require(HG:WaitForChild("Modules"):WaitForChild("BlastFx"))
local function explosion(d) BlastFx.play(d, sound, addShake) end
local function oldExplosion(d) -- not used any more
	local pos, r = d.pos, d.radius or 12
	local style = d.style or "grenade"
	local s = math.clamp(r / 12, 0.6, 1.8)
	-- flash
	local ball = Instance.new("Part")
	ball.Shape = Enum.PartType.Ball
	ball.Anchored, ball.CanCollide, ball.CanQuery, ball.CanTouch, ball.CastShadow = true, false, false, false, false
	ball.Material = Enum.Material.Neon
	ball.Color = Color3.fromRGB(255, 170, 70)
	ball.Size = Vector3.one * r * 0.4
	ball.CFrame = CFrame.new(pos)
	ball.Parent = folder
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 150, 70)
	light.Range = math.min(r * 4, 60)
	light.Brightness = 7
	light.Shadows = false
	light.Parent = ball
	TweenService:Create(ball, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.one * r * 1.7, Transparency = 1 }):Play()
	TweenService:Create(light, TweenInfo.new(0.9), { Brightness = 0 }):Play()
	Debris:AddItem(ball, 1)
	burst(pos, "fire", math.floor(26 * s), s)
	burst(pos, "smoke", math.floor(18 * s), s)
	burst(pos, "spark", math.floor(30 * s), s)
	chunks(pos, style == "grenade" and 6 or 12, nil, 35 * s, s)
	-- scorch
	groundParams.FilterDescendantsInstances = { folder, player.Character, workspace:FindFirstChild("Enemies") }
	local hit = workspace:Raycast(pos + Vector3.new(0, 2, 0), Vector3.new(0, -r, 0), groundParams)
	if hit then
		local sc = Instance.new("Part")
		sc.Shape = Enum.PartType.Cylinder
		sc.Anchored, sc.CanCollide, sc.CanQuery, sc.CanTouch, sc.CastShadow = true, false, false, false, false
		sc.Size = Vector3.new(0.1, r * 1.4, r * 1.4)
		sc.CFrame = CFrame.new(hit.Position + hit.Normal * 0.06, hit.Position + hit.Normal) * CFrame.Angles(0, math.pi / 2, 0)
		sc.Color = Color3.fromRGB(20, 16, 14)
		sc.Material = Enum.Material.Slate
		sc.Transparency = 0.2
		sc.Parent = folder
		task.delay(25, function() if sc.Parent then TweenService:Create(sc, TweenInfo.new(5), { Transparency = 1 }):Play() end end)
		Debris:AddItem(sc, 31)
	end
	local big = style == "missile" or style == "barrel"
	sound(big and SND.big or SND.blast, pos, big and 2.2 or 1.6, 900, 8, rnd:NextNumber(0.92, 1.08))
	addShake(pos, big and 1.6 or 1.0, r * 9)
end

---------------------------------------------------------------------------- collapse
local function collapse(d)
	local m, cf, size = d.model, d.cf, d.size
	if typeof(cf) ~= "CFrame" then return end
	local base = cf * CFrame.new(0, -size.Y / 2, 0)
	local parts, orig = {}, {}
	if m then
		for _, p in ipairs(m:GetDescendants()) do
			if p:IsA("BasePart") then
				table.insert(parts, p)
				table.insert(orig, base:ToObjectSpace(p.CFrame))
			end
		end
	end
	local t0, dur = d.t0, d.dur or 4.2
	local lean = rnd:NextNumber(0, math.pi * 2)
	local axis = Vector3.new(math.cos(lean), 0, math.sin(lean))
	local tilt = math.rad(rnd:NextNumber(5, 10))
	local fall = size.Y * 0.95
	sound(SND.creak, base.Position + Vector3.new(0, size.Y * 0.4, 0), 2, 500, 6)
	local col = d.color or Color3.fromRGB(120, 116, 108)
	-- dust bursts round the foot, and again when it hits the ground
	local function ring(scale, n)
		for i = 1, 8 do
			local a = i / 8 * math.pi * 2
			local p = base * CFrame.new(math.cos(a) * size.X * 0.5, 3, math.sin(a) * size.Z * 0.5)
			burst(p.Position, "dust", n, scale)
		end
	end
	require(HG.Modules.BlastFx).foot(base, size, sound, addShake)
	local crashed, rained = false, 0
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = now() - t0
		if t > dur + 0.4 then
			conn:Disconnect()
			for _, p in ipairs(parts) do if p.Parent then p.LocalTransparencyModifier = 1 end end
			return
		end
		local f = math.clamp((t - 0.9) / (dur - 0.9), 0, 1)
		local j = t < 0.9 and 0.18 or 0.45 * (1 - f)
		local off = CFrame.new(rnd:NextNumber(-j, j), -fall * f * f, rnd:NextNumber(-j, j)) * CFrame.fromAxisAngle(axis, tilt * f)
		if #parts > 0 then
			local cfs = table.create(#parts)
			for i = 1, #parts do cfs[i] = base * off * orig[i] end
			workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end
		-- chunks rain off the top edge while it falls
		if f > 0 and f < 0.8 and t > rained then
			rained = t + 0.25
			local top = base * off * CFrame.new(rnd:NextNumber(-0.5, 0.5) * size.X, size.Y * (1 - f) * 0.9, rnd:NextNumber(-0.5, 0.5) * size.Z)
			chunks(top.Position, 3, col, 18, 1.6)
		end
		if not crashed and f > 0.55 then
			crashed = true
			sound(SND.collapse, base.Position, 2.4, 1000, 9)
			ring(1.2, 7)
			require(HG.Modules.BlastFx).crash(base, size)
			addShake(base.Position, 2.2, 420)
		end
	end)
	addShake(base.Position, 0.6, 300)
end

fxRemote.OnClientEvent:Connect(function(d)
	if type(d) ~= "table" then return end
	if d.kind == "explode" and typeof(d.pos) == "Vector3" then
		explosion(d)
	elseif d.kind == "collapse" then
		collapse(d)
	end
end)

-- (real weapons 7) Dec 24 2026

-- (crew 1) Dec 26 2026
