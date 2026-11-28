-- AnomalyVoices (server, match places)
-- Anomalies were silent apart from the kick grunt. This gives every one in
-- Workspace.Enemies a voice so a horde is heard before it's seen:
--   * low moans while idle / patrolling (long gaps)
--   * snarls while investigating, chasing or attacking (short gaps)
--   * a pain grunt when hit
--   * horde runners groan as they pour in, so the chorus tells you which
--     street they're coming down
-- Everything reuses one grunt asset already used by the kick (EnemyConfig
-- KickSounds.zombieGrunt) at different pitches, so no new uploads are needed.
-- Replace VOICE_IDS with real moan/snarl sets when they're recorded.

if not require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("PlaceConfig")).isMatch() then return end

local Players = game:GetService("Players")

local VOICE_IDS = {
	moan  = { "rbxassetid://107248587053922" },
	snarl = { "rbxassetid://107248587053922" },
	pain  = { "rbxassetid://107248587053922" },
}
local MAX_STARTS_PER_SEC = 8     -- cap on voices starting each second (50 anomalies would be a wall of noise)
local HUNT_STATES = { Investigate = true, Chase = true, Attack = true, Grab = true, GrabWindup = true }

local enemies = workspace:WaitForChild("Enemies", 30)
if not enemies then return end

local voices = {}   -- model -> { sound, next, lastPain, hum }
local startsThisSec, secMark = 0, 0

local function pick(list) return list[math.random(#list)] end

local function canStart()
	local now = os.clock()
	if now - secMark >= 1 then secMark, startsThisSec = now, 0 end
	if startsThisSec >= MAX_STARTS_PER_SEC then return false end
	startsThisSec += 1
	return true
end

local function say(v, kind, speed, volume, force)
	if not v.sound or not v.sound.Parent then return end
	if v.sound.IsPlaying and not force then return end
	if not canStart() then return end
	v.sound.SoundId = pick(VOICE_IDS[kind] or VOICE_IDS.moan)
	v.sound.PlaybackSpeed = speed
	v.sound.Volume = volume
	v.sound:Play()
end

local function attach(model)
	if voices[model] or not model:IsA("Model") then return end
	local hum = model:FindFirstChildOfClass("Humanoid") or model:WaitForChild("Humanoid", 5)
	local head = model:FindFirstChild("Head") or model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
	if not hum or not head or not model.Parent then return end
	local s = Instance.new("Sound")
	s.Name = "Voice"
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 8
	s.RollOffMaxDistance = 110
	s.Volume = 0.5
	s.Parent = head
	local v = { sound = s, hum = hum, next = os.clock() + math.random() * 4, lastPain = 0, lastHealth = hum.Health }
	voices[model] = v
	-- horde runners announce themselves as they pour in
	if model:GetAttribute("Horde") == true then
		v.next = os.clock() + math.random() * 1.2
		say(v, "snarl", 0.75 + math.random() * 0.25, 0.9)
	end
	hum.HealthChanged:Connect(function(h)
		local now = os.clock()
		if h < v.lastHealth and h > 0 and now - v.lastPain > 0.35 then
			v.lastPain = now
			say(v, "pain", 1.15 + math.random() * 0.35, 0.7, true)
			v.next = now + 0.6 + math.random() * 0.8 -- a hurt anomaly snarls back soon after
		end
		v.lastHealth = h
	end)
	hum.Died:Once(function() voices[model] = nil end)
	model.AncestryChanged:Connect(function() if not model:IsDescendantOf(workspace) then voices[model] = nil end end)
end

for _, m in ipairs(enemies:GetChildren()) do task.spawn(attach, m) end
enemies.ChildAdded:Connect(function(m) task.spawn(attach, m) end)

local function anyoneDeployed()
	for _, p in ipairs(Players:GetPlayers()) do if p:GetAttribute("InGame") == true then return true end end
	return false
end

while true do
	task.wait(0.4)
	if not anyoneDeployed() then continue end
	local now = os.clock()
	for model, v in pairs(voices) do
		if not model.Parent or not v.hum.Parent or v.hum.Health <= 0 then
			voices[model] = nil
		elseif now >= v.next then
			local state = model:GetAttribute("AIState")
			local horde = model:GetAttribute("Horde") == true
			if state == "Dead" or state == "Ragdoll" or state == "Held" then
				v.next = now + 2
			elseif horde then
				say(v, "snarl", 0.8 + math.random() * 0.35, 0.85)
				v.next = now + 1.2 + math.random() * 2.0
			elseif HUNT_STATES[state] then
				say(v, "snarl", 0.85 + math.random() * 0.3, 0.8)
				v.next = now + 1.6 + math.random() * 2.6
			else
				say(v, "moan", 0.55 + math.random() * 0.25, 0.45)
				v.next = now + 6 + math.random() * 10
			end
		end
	end
end
