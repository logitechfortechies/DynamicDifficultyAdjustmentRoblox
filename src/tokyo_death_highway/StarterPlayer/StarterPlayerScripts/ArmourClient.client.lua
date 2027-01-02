--!nocheck
-- ArmourClient (StarterPlayerScripts, Jan 1 2027, DIRECTIVE ZERO): what a shot did, in one word under the crosshair (PENETRATED, BLOCKED, BOUNCED
-- OFF, TRACK BROKEN ...), for guns on vehicles and for the launcher on your shoulder; a short word for the crew that was hit; and what the APS and
-- the tiles of the armour kit look like when they go off. ArmourService sends it (remote MountedGunFx).
local RS = game:GetService("ReplicatedStorage")
local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
if not require(Modules:WaitForChild("PlaceConfig")).isMatch() then return end
local Players, Debris, TweenService, RunService = game:GetService("Players"), game:GetService("Debris"), game:GetService("TweenService"), game:GetService("RunService")
local H = require(Modules:WaitForChild("HudLayout"))
local C, W = H.C, Enum.FontWeight
local fx = HG:WaitForChild("Remotes"):WaitForChild("MountedGunFx", 60)
if not fx then return end
local player = Players.LocalPlayer
local function new(cls, p) local x = Instance.new(cls) for k, v in pairs(p) do if k ~= "Parent" then x[k] = v end end x.Parent = p.Parent return x end

local sg = new("ScreenGui", { Name = "HitWord", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 12, Parent = player:WaitForChild("PlayerGui") })
local function line(y, size)
	local t = new("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, y), Size = UDim2.fromOffset(520, size + 8), Text = "", TextSize = size, TextTransparency = 1, FontFace = H.oswald(W.Bold), TextColor3 = C.BONE, Parent = sg })
	local s = new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 1, Thickness = 1.4, Parent = t })
	return { t = t, s = s, at = 0, hold = 0 }
end
local shot, crew = line(74, 22), line(-150, 20)
local function show(l, text, col, hold)
	l.t.Text, l.t.TextColor3 = text, col
	l.at, l.hold = os.clock(), hold
end
RunService.RenderStepped:Connect(function()
	for _, l in ipairs({ shot, crew }) do
		if l.t.Text ~= "" then
			local e = os.clock() - l.at
			local k = e < 0.07 and e / 0.07 or e < l.hold and 1 or 1 - (e - l.hold) / 0.45
			if k <= 0 then l.t.Text = "" k = 0 end
			l.t.TextTransparency, l.s.Transparency = 1 - k, 1 - k * 0.6
		end
	end
end)

-- fire, smoke and sparks at a point
local folder = workspace:FindFirstChild("VehicleFX") or workspace
local function burst(cf, list)
	local p = new("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Transparency = 1, Size = Vector3.one, CFrame = cf, Parent = folder })
	for _, k in ipairs(list) do -- texture, colour, size from, size to, life, speed, spread, how many, own light
		local e = new("ParticleEmitter", { Texture = "rbxasset://textures/particles/" .. k[1] .. ".dds", Color = ColorSequence.new(k[2]), LightEmission = k[9] or 0, LightInfluence = 1 - (k[9] or 0), Rate = 0,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, k[3]), NumberSequenceKeypoint.new(1, k[4]) }), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, k[9] and 0.1 or 0.4), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(k[5] * 0.5, k[5]), Speed = NumberRange.new(k[6] * 0.35, k[6]), SpreadAngle = Vector2.new(k[7], k[7]), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-50, 50), Drag = k[10] or 4,
			Acceleration = Vector3.new(0, k[1] == "sparkles_main" and -60 or 2, 0), EmissionDirection = Enum.NormalId.Front, Parent = p })
		e:Emit(k[8])
	end
	Debris:AddItem(p, 4)
	return p
end
local function flash(p, range, power)
	local l = new("PointLight", { Color = Color3.fromRGB(255, 200, 130), Range = range, Brightness = power, Shadows = false, Parent = p })
	TweenService:Create(l, TweenInfo.new(0.18), { Brightness = 0 }):Play()
end
local function bang(p, id, volume, pitch, far)
	local s = new("Sound", { SoundId = id, Volume = volume, PlaybackSpeed = pitch, RollOffMode = Enum.RollOffMode.InverseTapered, RollOffMinDistance = 20, RollOffMaxDistance = far, Parent = p })
	s:Play()
end
local WAKE = "rbxassetid://9125924586"
local beep = new("Sound", { Name = "MissileWarning", SoundId = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.5, Parent = sg })
local BLAST = "rbxassetid://9114361763"
local function near(pos, d) return (pos - workspace.CurrentCamera.CFrame.Position).Magnitude < d end

fx.OnClientEvent:Connect(function(d)
	if type(d) ~= "table" then return end
	if type(d.word) == "string" then
		if d.crew then show(crew, d.word, d.good and C.AMBER or C.RED, 1.6)
		else show(shot, d.name and d.word == "DESTROYED" and d.name:upper() .. " DESTROYED" or d.word, d.good and (d.word == "DESTROYED" and C.AMBER or C.BONE) or C.RED, d.word == "DESTROYED" and 2.2 or 1.15) end
		return
	end
	if typeof(d.missile) == "Instance" then -- somebody has sent one: the crew hears it and sees the word
		show(crew, "MISSILE", C.RED, 1.5)
		task.spawn(function() for _ = 1, 5 do if beep then beep.PlaybackSpeed = 1.9 beep:Play() end task.wait(0.16) end end)
		return
	end
	if typeof(d.apsOn) == "Instance" then -- the launchers on the turret wake up
		local ch = d.apsOn:FindFirstChild("Chassis")
		if ch and near(ch.Position, 90) then
			local s = new("Sound", { SoundId = WAKE, Volume = 0.55, PlaybackSpeed = 1.35, RollOffMode = Enum.RollOffMode.InverseTapered, RollOffMinDistance = 14, RollOffMaxDistance = 120, Parent = ch })
			s:Play()
			Debris:AddItem(s, 4)
		end
		return
	end
	if typeof(d.aps) == "Vector3" then -- a cone of shot out of the turret, the missile comes apart in the air
		if not near(d.aps, 900) then return end
		local m = d.on
		local from = typeof(m) == "Instance" and m:FindFirstChild("TurretYaw") and m.TurretYaw.PrimaryPart and m.TurretYaw.PrimaryPart.Position + Vector3.new(0, 2.6, 0) or d.aps
		local way = (d.aps - from).Magnitude > 1 and d.aps - from or Vector3.yAxis
		burst(CFrame.lookAt(from, from + way), { { "fire_main", Color3.fromRGB(255, 220, 170), 1, 2.6, 0.1, 60, 10, 6, 1 }, { "smoke_main", Color3.fromRGB(170, 166, 158), 1, 6, 1.1, 34, 16, 8 } })
		local p = burst(CFrame.lookAt(d.aps, d.aps - (typeof(d.dir) == "Vector3" and d.dir or Vector3.zAxis)), {
			{ "fire_main", Color3.fromRGB(255, 206, 140), 2, 6.5, 0.2, 26, 180, 12, 1 }, { "sparkles_main", Color3.fromRGB(255, 214, 150), 0.35, 0.05, 0.55, 70, 180, 26, 1, 2 },
			{ "smoke_main", Color3.fromRGB(70, 66, 60), 2.4, 11, 1.9, 22, 180, 14 } })
		flash(p, 36, 6)
		bang(p, BLAST, 1.6, 1.7, 600)
		if _G.TriggerCameraShake and near(d.aps, 60) then _G.TriggerCameraShake(0.9, 0.2) end
	elseif typeof(d.kit) == "Vector3" then -- the tiles throw themselves against the hit
		if not near(d.kit, 700) then return end
		local n = typeof(d.n) == "Vector3" and d.n or Vector3.yAxis
		local p = burst(CFrame.lookAt(d.kit, d.kit + n), {
			{ "fire_main", Color3.fromRGB(255, 196, 120), 2, 7, 0.16, 34, 50, 10, 1 }, { "sparkles_main", Color3.fromRGB(255, 200, 130), 0.3, 0.04, 0.6, 60, 65, 22, 1, 2 },
			{ "smoke_main", Color3.fromRGB(58, 54, 50), 2, 9.5, 1.7, 26, 55, 12 } })
		flash(p, 26, 5)
		bang(p, BLAST, 1.1, 2, 420)
	end
end)
