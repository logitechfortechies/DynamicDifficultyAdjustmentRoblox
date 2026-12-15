-- DistancePerfCuller (client, Lobby & Shimokawa Ward)
-- Streaming-safe, event-driven distance culler for decorative world Lights, overhead power-line Beams,
-- and distant ParticleEmitters. Eliminates hundreds of off-range GPU light/beam evaluations while
-- respecting SettingsController (DynamicLights, Particles, PerformanceMode, ViewDistance).

local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")

local trackedLights = {}    -- [Light] = { host = BasePart, orig = bool }
local trackedBeams  = {}    -- [Beam]  = { host = BasePart, orig = bool }
local trackedParts  = {}    -- [ParticleEmitter] = { host = BasePart, orig = bool }

local PROTECTED_FOLDERS = { "ExtractionPoints", "ExtractionSites", "Enemies", "Allies", "SpellFx", "Vehicles", "GunshipFX", "VehicleFX" }

local function isProtected(inst)
	-- Never cull character flashlights, weather under Camera, intro lights, spell/vehicle VFX, loot beacons, or extraction markers
	local cam = workspace.CurrentCamera
	if cam and inst:IsDescendantOf(cam) then return true end
	local p = inst.Parent
	if p and p.Name == "TLN_LootBeacon" then return true end
	if inst:FindFirstAncestor("TLN_Intro") then return true end
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.Character and inst:IsDescendantOf(plr.Character) then return true end
	end
	for _, fname in ipairs(PROTECTED_FOLDERS) do
		local f = workspace:FindFirstChild(fname)
		if f and inst:IsDescendantOf(f) then return true end
	end
	return false
end

local function hostPartOf(inst)
	local p = inst.Parent
	while p and p ~= workspace do
		if p:IsA("BasePart") then return p end
		p = p.Parent
	end
	return nil
end

local function track(inst)
	if isProtected(inst) then return end
	if inst:IsA("PointLight") or inst:IsA("SpotLight") then
		local h = hostPartOf(inst)
		if h then trackedLights[inst] = { host = h, orig = inst.Enabled } end
	elseif inst:IsA("Beam") then
		local h = hostPartOf(inst)
		if h then trackedBeams[inst] = { host = h, orig = inst.Enabled } end
	elseif inst:IsA("ParticleEmitter") then
		local h = hostPartOf(inst)
		if h then trackedParts[inst] = { host = h, orig = inst.Enabled } end
	end
end

local function untrack(inst)
	trackedLights[inst] = nil
	trackedBeams[inst]  = nil
	trackedParts[inst]  = nil
end

-- Initial scan chunked gently so startup never hitches
task.spawn(function()
	local all = workspace:GetDescendants()
	for i, d in ipairs(all) do
		if i % 2500 == 0 then task.wait() end
		if d:IsA("PointLight") or d:IsA("SpotLight") or d:IsA("Beam") or d:IsA("ParticleEmitter") then
			track(d)
		end
	end
end)

workspace.DescendantAdded:Connect(function(d)
	if d:IsA("PointLight") or d:IsA("SpotLight") or d:IsA("Beam") or d:IsA("ParticleEmitter") then
		track(d)
	end
end)
workspace.DescendantRemoving:Connect(untrack)

local accum = 0
RunService.Heartbeat:Connect(function(dt)
	accum += dt
	if accum < 0.4 then return end
	accum = 0

	local cam = workspace.CurrentCamera
	if not cam then return end
	local camPos = cam.CFrame.Position

	local s = _G.TLN_SETTINGS or {}
	local perfMode = s.PerformanceMode == true
	local dynLightsOn = s.DynamicLights ~= false
	local particlesOn = s.Particles ~= false
	local rdScale = math.clamp((tonumber(s.ViewDistance or s.RenderDistance) or 600) / 600, 0.55, 1.35)

	local lightMaxSq = ((perfMode and 95 or 155) * rdScale) ^ 2
	local beamMaxSq  = ((perfMode and 110 or 210) * rdScale) ^ 2
	local partMaxSq  = ((perfMode and 80 or 140) * rdScale) ^ 2

	for light, rec in pairs(trackedLights) do
		if not light.Parent or not rec.host.Parent then
			trackedLights[light] = nil
		else
			if not dynLightsOn then
				if light.Enabled then light.Enabled = false end
			elseif rec.orig then
				local d = rec.host.Position - camPos
				local want = (d.X * d.X + d.Y * d.Y + d.Z * d.Z) <= lightMaxSq
				if light.Enabled ~= want then light.Enabled = want end
			end
		end
	end

	for beam, rec in pairs(trackedBeams) do
		if not beam.Parent or not rec.host.Parent then
			trackedBeams[beam] = nil
		elseif rec.orig then
			local d = rec.host.Position - camPos
			local want = (d.X * d.X + d.Y * d.Y + d.Z * d.Z) <= beamMaxSq
			if beam.Enabled ~= want then beam.Enabled = want end
		end
	end

	for pe, rec in pairs(trackedParts) do
		if not pe.Parent or not rec.host.Parent then
			trackedParts[pe] = nil
		else
			if not particlesOn then
				if pe.Enabled then pe.Enabled = false end
			elseif rec.orig then
				local d = rec.host.Position - camPos
				local want = (d.X * d.X + d.Y * d.Y + d.Z * d.Z) <= partMaxSq
				if pe.Enabled ~= want then pe.Enabled = want end
			end
		end
	end
end)