-- FootstepClient
--
-- One footstep per foot landing, for every R6 character this client can see
-- (players and the AI allies in workspace.Allies, which play the player clips).
-- The Blender locomotion clips (AnimIds hash "bl2-...") carry "Footstep"
-- KeyframeMarkers with value "L" or "R". On each marker this picks the surface
-- under that leg, then plays a pooled 3D one-shot from FootstepSounds at the leg.
-- Replaces the old looped CustomFoosteps sound (Dec 15 2026); CustomFoosteps
-- still owns the UpdateWalkspeed remote.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContentProvider = game:GetService("ContentProvider")
local SoundService = game:GetService("SoundService")

local Modules = ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Modules")
local FS = require(Modules:WaitForChild("FootstepSounds"))
local AnimIds = require(Modules:WaitForChild("AnimIds"))

local player = Players.LocalPlayer

local MAX_DIST = 80 -- no sound past this (camera to leg)
-- Blended directional clips fire the same foot together, and a walk->sprint
-- crossfade can repeat a foot ~0.29 s later. The fastest real same-foot gap is
-- ~0.33 s (walk 0.533 s cycle at AdjustSpeed 1.6), so 0.3 drops only doubles.
local SAME_FOOT_GAP = 0.3
local ANY_FOOT_GAP = 0.08
local MIN_SPEED = 1.5 -- a walk track fading out while standing still stays quiet
local MIN_WEIGHT = 0.3
local SELF_VOLUME = 0.75 -- your own steps sit a little under everyone else's

-- Only the Blender locomotion clips carry markers. Other tracks (zombies, melee,
-- reloads...) are skipped with one table lookup.
local stepIds = {}
for _, e in pairs(AnimIds) do
	if type(e) == "table" and type(e.id) == "string" and type(e.hash) == "string" and e.hash:match("^bl2%-") then
		local num = e.id:match("%d+")
		if num then stepIds[num] = true end
	end
end

local function masterGroup(): SoundGroup?
	local g = SoundService:FindFirstChild("TLN_Master")
	return (g and g:IsA("SoundGroup")) and g or nil
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = false
local DOWN = Vector3.new(0, -4, 0)

local hookedAnimators = setmetatable({}, { __mode = "k" })
local hookedTracks = setmetatable({}, { __mode = "k" })
local charState = setmetatable({}, { __mode = "k" })

local function legOf(char: Model, side: string): BasePart?
	local p
	if side == "R" then
		p = char:FindFirstChild("Right Leg") or char:FindFirstChild("RightFoot") or char:FindFirstChild("RightLowerLeg")
	else
		p = char:FindFirstChild("Left Leg") or char:FindFirstChild("LeftFoot") or char:FindFirstChild("LeftLowerLeg")
	end
	return (p and p:IsA("BasePart")) and p or nil
end

local function surfaceUnder(char: Model, leg: BasePart, hum: Humanoid): string?
	rayParams.FilterDescendantsInstances = { char }
	local hit = workspace:Raycast(leg.Position, DOWN, rayParams)
	if hit then return FS.setFor(hit.Material) end
	-- Nothing under the leg: trust the humanoid (Air means mid-jump: no sound).
	return FS.setFor(hum.FloorMaterial)
end

local function pickId(st, set: string): string
	local list = FS.Sets[set] or FS.Sets[FS.Default]
	st.lastPick = st.lastPick or {}
	local i = math.random(1, #list)
	if i == st.lastPick[set] and #list > 1 then i = i % #list + 1 end -- never the same take twice in a row
	st.lastPick[set] = i
	return list[i]
end

-- Two sounds per leg, alternated, so a quick step doesn't cut the previous tail.
local function soundFor(st, leg: BasePart, side: string): Sound
	st.pool = st.pool or { L = {}, R = {}, nL = 0, nR = 0 }
	local nKey = "n" .. side
	st.pool[nKey] = st.pool[nKey] % 2 + 1
	local idx = st.pool[nKey]
	local s = st.pool[side][idx]
	if not s or s.Parent ~= leg then
		if s then s:Destroy() end
		s = Instance.new("Sound")
		s.Name = "TLN_Footstep"
		s.Archivable = false
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance = 6
		s.RollOffMaxDistance = 60
		s.Parent = leg
		st.pool[side][idx] = s
	end
	local g = masterGroup()
	if s.SoundGroup ~= g then s.SoundGroup = g end
	return s
end

local function onStep(char: Model, hum: Humanoid, side: string)
	if not char.Parent or hum.Health <= 0 then return end
	local leg = legOf(char, side)
	if not leg then return end
	local cam = workspace.CurrentCamera
	if cam and (cam.CFrame.Position - leg.Position).Magnitude > MAX_DIST then return end

	local st = charState[char]
	if not st then st = {}; charState[char] = st end
	local now = os.clock()
	if (st[side] and now - st[side] < SAME_FOOT_GAP) or (st.any and now - st.any < ANY_FOOT_GAP) then return end

	local root = char:FindFirstChild("HumanoidRootPart")
	local v = (root and root:IsA("BasePart")) and root.AssemblyLinearVelocity or Vector3.zero
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	if speed < MIN_SPEED then return end

	local set = surfaceUnder(char, leg, hum)
	if not set then return end
	st[side] = now
	st.any = now

	local vol = (FS.Volume[set] or 0.6) * math.clamp(speed / 16, 0.4, 1.2)
	if char == player.Character then vol *= SELF_VOLUME end

	local s = soundFor(st, leg, side)
	s.SoundId = pickId(st, set)
	s.Volume = vol
	s.PlaybackSpeed = 0.94 + math.random() * 0.12
	s.TimePosition = 0
	s:Play()
end

local function hookTrack(track: AnimationTrack, char: Model, hum: Humanoid)
	if hookedTracks[track] then return end
	hookedTracks[track] = true -- tracks are cached and replayed: connect once
	local anim = track.Animation
	local num = anim and anim.AnimationId:match("%d+")
	if not num or not stepIds[num] then return end
	track:GetMarkerReachedSignal("Footstep"):Connect(function(value)
		if track.WeightCurrent < MIN_WEIGHT then return end
		onStep(char, hum, value == "R" and "R" or "L")
	end)
end

local function hookAnimator(animator: Animator, char: Model, hum: Humanoid)
	if hookedAnimators[animator] then return end
	hookedAnimators[animator] = true
	for _, t in ipairs(animator:GetPlayingAnimationTracks()) do
		hookTrack(t, char, hum)
	end
	animator.AnimationPlayed:Connect(function(t)
		hookTrack(t, char, hum)
	end)
end

local function watchCharacter(char: Instance?)
	if not char or not char:IsA("Model") then return end
	task.spawn(function()
		local hum = char:WaitForChild("Humanoid", 10)
		if not hum or not hum:IsA("Humanoid") then return end
		local animator = hum:WaitForChild("Animator", 10)
		if animator and animator:IsA("Animator") then
			hookAnimator(animator, char, hum)
		end
	end)
end

local function onPlayer(p: Player)
	if p.Character then watchCharacter(p.Character) end
	p.CharacterAdded:Connect(watchCharacter)
end
for _, p in ipairs(Players:GetPlayers()) do onPlayer(p) end
Players.PlayerAdded:Connect(onPlayer)

task.spawn(function()
	local allies = workspace:WaitForChild("Allies", 30)
	if not allies then return end
	for _, m in ipairs(allies:GetChildren()) do watchCharacter(m) end
	allies.ChildAdded:Connect(watchCharacter)
end)

-- Warm the cache so the first step on each surface isn't silent.
task.spawn(function()
	local list = {}
	for _, ids in pairs(FS.Sets) do
		for _, id in ipairs(ids) do
			local s = Instance.new("Sound")
			s.SoundId = id
			table.insert(list, s)
		end
	end
	pcall(function() ContentProvider:PreloadAsync(list) end)
	for _, s in ipairs(list) do s:Destroy() end
end)
