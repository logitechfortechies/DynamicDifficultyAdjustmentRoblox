-- SanctuaryWar (LocalScript, Dec 24 2026, lobby only): the war you can hear from the Sanctuary. The three guns in the north
-- fire at the Union line every minute and a half, the line answers far away, and smoke stands over the hills. Everyone sees
-- the same shot at the same time (server clock). Also: the map table in the command center opens the operations screen.
local Players, RS, RunService, Debris, TweenService = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("Debris"), game:GetService("TweenService")
local PPS = game:GetService("ProximityPromptService")
local HG = RS:WaitForChild("HorrorGame")
if not require(HG:WaitForChild("Modules"):WaitForChild("PlaceConfig")).isLobby() then return end
local player = Players.LocalPlayer
local lobby = workspace:WaitForChild("Lobby", 60)
if not lobby then return end

PPS.PromptTriggered:Connect(function(prompt, who)
	if prompt.Name == "MapPrompt" and (who == nil or who == player) and _G.OpenLobbyHub then _G.OpenLobbyHub("PLAY") end
end)

-- sitting in a truck: no "Get in" prompts in your face
task.spawn(function()
	local hidden = false
	while true do
		task.wait(0.25)
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local on = hum ~= nil and hum.SeatPart ~= nil
		if on ~= hidden then
			hidden = on
			local pads = lobby:FindFirstChild("QueuePads")
			for _, d in ipairs(pads and pads:GetDescendants() or {}) do if d:IsA("ProximityPrompt") and d.Name == "TruckPrompt" then d.Enabled = not on end end
		end
	end
end)

local SMOKE, FIRE = "rbxasset://textures/particles/smoke_main.dds", "rbxasset://textures/particles/fire_main.dds"
local SHOT, FAR = "rbxassetid://138533090376585", "rbxassetid://9114224721"
local function seq(...)
	local t, k = { ... }, {}
	for i = 1, #t, 2 do table.insert(k, NumberSequenceKeypoint.new(t[i], t[i + 1])) end
	return NumberSequence.new(k)
end
local function point(cf, life)
	local p = Instance.new("Part")
	p.Name, p.Size, p.Transparency, p.Anchored = "WarFx", Vector3.one * 0.2, 1, true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.CFrame, p.Parent = cf, workspace
	if life then Debris:AddItem(p, life) end
	return p
end
local function emit(parent, props, n)
	local e = Instance.new("ParticleEmitter")
	e.Rate = 0
	for k, v in pairs(props) do e[k] = v end
	e.Parent = parent
	if n then e:Emit(n) end
	return e
end
local function sound(parent, id, vol, speed, near, far)
	local s = Instance.new("Sound")
	s.SoundId, s.Volume, s.PlaybackSpeed, s.RollOffMode, s.RollOffMinDistance, s.RollOffMaxDistance = id, vol, speed, Enum.RollOffMode.InverseTapered, near, far
	s.Parent = parent
	s:Play()
end
local GREY = ColorSequence.new(Color3.fromRGB(168, 160, 148), Color3.fromRGB(98, 94, 88))

-- smoke over the front line
for _, a in ipairs({ { -190, -330, 1 }, { 30, -380, 1.3 }, { 230, -310, 0.9 } }) do
	emit(point(CFrame.new(a[1], -30, a[2])), { Texture = SMOKE, Rate = 1.6, Speed = NumberRange.new(9, 13), Lifetime = NumberRange.new(13, 17), SpreadAngle = Vector2.new(5, 5), Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-5, 5), Size = seq(0, 14 * a[3], 1, 52 * a[3]), Transparency = seq(0, 1, 0.12, 0.42, 0.7, 0.66, 1, 1), Color = ColorSequence.new(Color3.fromRGB(38, 36, 35), Color3.fromRGB(92, 88, 84)),
		LightInfluence = 1, LightEmission = 0, Acceleration = Vector3.new(1.1, 0, 0.3), EmissionDirection = Enum.NormalId.Top })
end

local function guns()
	local out = {}
	local base = lobby:FindFirstChild("Base")
	local f = base and base:FindFirstChild("Props")
	for _, m in ipairs(f and f:GetChildren() or {}) do if m.Name == "SW_Howitzer" or m:GetAttribute("Rocket") then table.insert(out, m) end end
	table.sort(out, function(a, b) return a:GetPivot().Position.X < b:GetPivot().Position.X end)
	return out
end
local up = CFrame.new(0, 20.1, -20.2) * CFrame.Angles(math.rad(34), 0, 0)
local function fire(gun)
	if gun:GetAttribute("Rocket") then -- the HIMARS (RocketKit): two rockets each
		local shot, mz = require(HG.Modules:WaitForChild("RocketShot")), gun:GetPivot() * gun:GetAttribute("Muzzle")
		shot(mz, gun) task.delay(1.9, shot, mz, gun)
		return
	end
	local cf = gun:GetPivot() * up
	local cam = workspace.CurrentCamera.CFrame.Position
	local d = (cam - cf.Position).Magnitude
	if d > 700 then return end
	local p = point(cf, 9)
	emit(p, { Texture = FIRE, Speed = NumberRange.new(24, 60), Lifetime = NumberRange.new(0.06, 0.14), SpreadAngle = Vector2.new(16, 16), Rotation = NumberRange.new(0, 360), Size = seq(0, 2, 1, 6),
		Transparency = seq(0, 0.2, 1, 1), Color = ColorSequence.new(Color3.fromRGB(255, 190, 116), Color3.fromRGB(186, 82, 36)), LightEmission = 0.3, LightInfluence = 0.2, EmissionDirection = Enum.NormalId.Front }, 14)
	emit(p, { Texture = SMOKE, Speed = NumberRange.new(10, 46), Drag = 2.6, Lifetime = NumberRange.new(3, 6.5), SpreadAngle = Vector2.new(20, 20), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-14, 14),
		Size = seq(0, 2.4, 0.3, 9, 1, 19), Transparency = seq(0, 0.3, 0.4, 0.6, 1, 1), Color = GREY, LightInfluence = 1, Acceleration = Vector3.new(1, 1.2, 0.3), EmissionDirection = Enum.NormalId.Front }, 34)
	local dust = point(gun:GetPivot() * CFrame.new(0, 0.6, 2), 6)
	emit(dust, { Texture = SMOKE, Speed = NumberRange.new(10, 26), Drag = 4, Lifetime = NumberRange.new(1.6, 3.4), SpreadAngle = Vector2.new(80, 80), Rotation = NumberRange.new(0, 360), Size = seq(0, 1.4, 1, 8),
		Transparency = seq(0, 0.5, 1, 1), Color = GREY, LightInfluence = 1, EmissionDirection = Enum.NormalId.Top }, 26)
	task.delay(math.min(0.5, d / 1100), function() sound(p, SHOT, 1.5, 0.62, 46, 900) end)
	-- the gun kicks back and settles
	local home = gun:GetPivot()
	local t0 = os.clock()
	local c
	c = RunService.Heartbeat:Connect(function()
		local t = os.clock() - t0
		if t > 0.75 or not gun.Parent then c:Disconnect() if gun.Parent then gun:PivotTo(home) end return end
		local k = t < 0.06 and t / 0.06 or (1 - (t - 0.06) / 0.69) ^ 2
		gun:PivotTo(home * CFrame.new(0, 0, 0.55 * k) * CFrame.Angles(math.rad(-0.5 * k), 0, 0))
	end)
end
local function answer(x, z, vol) -- the other side
	local p = point(CFrame.new(x, 0, z), 9)
	sound(p, FAR, vol, 0.55, 150, 1600)
end

local PERIOD = 90
local last = -1
task.spawn(function()
	while true do
		local now = workspace:GetServerTimeNow()
		local n = math.floor(now / PERIOD)
		task.wait(math.max(0.05, (n + 1) * PERIOD - now))
		n = math.floor(workspace:GetServerTimeNow() / PERIOD + 0.01)
		if n ~= last and player:GetAttribute("InGame") ~= true then
			last = n
			local r = Random.new(n)
			for i, g in ipairs(guns()) do task.delay((i - 1) * 1.7 + r:NextNumber(0, 0.5), fire, g) end
			for i = 1, 3 do task.delay(8 + i * 2.1 + r:NextNumber(0, 1.4), answer, r:NextInteger(-240, 260), -420, r:NextNumber(0.35, 0.6)) end
			for i = 1, 2 do task.delay(36 + i * 9 + r:NextNumber(0, 8), answer, r:NextInteger(-300, 300), -520, r:NextNumber(0.2, 0.4)) end
		end
	end
end)

-- (rockets 1) Jan 2 2027
