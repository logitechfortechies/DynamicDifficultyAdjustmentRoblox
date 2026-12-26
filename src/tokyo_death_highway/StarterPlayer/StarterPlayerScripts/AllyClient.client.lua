--!nocheck
-- AllyClient (LocalScript, all places: keep identical) - rebuilt Dec 24 2026
-- Gunfire of soldiers and allies (Remotes.AllyShot). The gun itself is drawn like a player's (RemoteWeaponPose: sound, smoke,
-- tracer, brass, kick), the hit like a player's hit (ImpactFx).
--   from = muzzle (nil: a reload), to = where the round went, hit = it hit something, who = the model (or a name: the helicopter)
--   info = { flesh = bool, n = normal, part = what it hit, reload = seconds }
local RS = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")
local HG = RS:WaitForChild("HorrorGame")
local remote = HG:WaitForChild("Remotes"):WaitForChild("AllyShot", 30)
if not remote then return end
local GunFx = require(HG:WaitForChild("Modules"):WaitForChild("GunFx"))
local ImpactFx = require(HG.Modules:WaitForChild("ImpactFx"))

local lastSound = {}
local function sound(id, pos, volume, speed)
	if type(id) ~= "string" or id == "" then return end
	local a = Instance.new("Attachment")
	a.WorldPosition = pos
	a.Parent = workspace.Terrain
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume or 0.55
	s.PlaybackSpeed = speed or (0.95 + math.random() * 0.1)
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 12
	s.RollOffMaxDistance = 260
	s.Parent = a
	s:Play()
	Debris:AddItem(a, 3)
end

-- the empty magazine drops, the hands put a new one in
local function reload(who, seconds)
	local gun = who:FindFirstChild("Gun")
	local mag = gun and gun:FindFirstChild("Mag")
	local cam = workspace.CurrentCamera
	if not mag or not mag:IsA("BasePart") or mag:GetAttribute("Out") or (mag.Position - cam.CFrame.Position).Magnitude > 90 then return end
	mag:SetAttribute("Out", true) -- (only here)
	task.wait(seconds * 0.24)
	if not mag.Parent then return end
	local root = who:FindFirstChild("HumanoidRootPart")
	pcall(GunFx.drop, mag, (root and root.AssemblyLinearVelocity or Vector3.zero) * 0.8 - mag.CFrame.UpVector * 4)
	mag.LocalTransparencyModifier = 1
	task.wait(seconds * 0.34)
	if mag.Parent then mag.LocalTransparencyModifier = 0 mag:SetAttribute("Out", nil) end
end

remote.OnClientEvent:Connect(function(from, to, soundId, hit, who, info)
	info = type(info) == "table" and info or nil
	local model = typeof(who) == "Instance" and who:IsA("Model") and who or nil
	if not from then
		sound(soundId, to, 0.4, 1)
		if model and info and info.reload then reload(model, info.reload) end
		return
	end
	local dir = to - from
	local len = dir.Magnitude
	if len < 0.5 then return end
	if not (model and _G.TLN_NPC_SHOT and _G.TLN_NPC_SHOT(model, to)) then
		-- a gun without a body: the helicopter, or a soldier too far to draw
		local t, key = os.clock(), who or "?"
		if not lastSound[key] or t - lastSound[key] > 0.07 then lastSound[key] = t sound(soundId, from, 0.5) end
		GunFx.tracer(from, to, nil, false)
	end
	if hit then
		if info == nil or info.flesh then ImpactFx.flesh(to, -dir.Unit, dir.Unit, 1)
		elseif info.n then ImpactFx.world(to, info.n, info.part, 1) end
	end
end)
task.spawn(function() while true do task.wait(30) local t = os.clock() for k, at in pairs(lastSound) do if t - at > 5 then lastSound[k] = nil end end end end)
