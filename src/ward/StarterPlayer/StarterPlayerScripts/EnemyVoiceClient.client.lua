-- EnemyVoiceClient (LocalScript, StarterPlayerScripts)
-- Plays spatial EnemyLine vocals fired by EnemyBrain, routed through TLN_Master
-- and skipped if the anomaly's AnomalyVoices Head.Voice is already speaking
-- (prevents double-voicing).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService      = game:GetService("SoundService")
local Debris            = game:GetService("Debris")

local remotes = ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Remotes")
local enemyLineRE = remotes:WaitForChild("EnemyLine", 10)
if not enemyLineRE then return end

local lastPlayedAt = setmetatable({}, { __mode = "k" })

local function playVoiceLine(enemyModel, soundId)
	if not enemyModel or not enemyModel.Parent then return end
	if not soundId or soundId == "" or soundId == "rbxassetid://" then return end

	local now = os.clock()
	if (lastPlayedAt[enemyModel] or 0) + 3.0 > now then return end

	local head = enemyModel:FindFirstChild("Head")
	local existingVoice = head and head:FindFirstChild("Voice")
	if existingVoice and existingVoice:IsA("Sound") and existingVoice.IsPlaying then
		return
	end

	local root = head or enemyModel:FindFirstChild("HumanoidRootPart") or enemyModel.PrimaryPart
	if not root then return end

	lastPlayedAt[enemyModel] = now

	local s = Instance.new("Sound")
	s.Name = "EnemyLineVoice"
	s.SoundId = soundId
	s.Volume = 0.82
	local tv = enemyModel:FindFirstChild("Type")
	local tName = tv and tv:IsA("StringValue") and tv.Value or ""
	if tName == "Tank" or enemyModel.Name:lower():find("brute") then
		s.PlaybackSpeed = 0.78 + math.random() * 0.12
		s.RollOffMaxDistance = 120
	elseif tName == "Screamer" then
		s.PlaybackSpeed = 1.04 + math.random() * 0.16
		s.RollOffMaxDistance = 115
	else
		s.PlaybackSpeed = 0.90 + math.random() * 0.18
		s.RollOffMaxDistance = 85
	end
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 7
	local master = SoundService:FindFirstChild("TLN_Master")
	if master and master:IsA("SoundGroup") then
		s.SoundGroup = master
	end
	s.Parent = root

	if not s.IsLoaded then
		local t0 = os.clock()
		while not s.IsLoaded and os.clock() - t0 < 2.5 do
			task.wait(0.05)
		end
	end
	if not s.Parent or s.TimeLength <= 0 then
		if s.Parent then s:Destroy() end
		return
	end

	s:Play()
	Debris:AddItem(s, math.max(6, s.TimeLength / math.max(0.5, s.PlaybackSpeed) + 1))
end

enemyLineRE.OnClientEvent:Connect(function(enemyModel, soundId)
	task.spawn(playVoiceLine, enemyModel, soundId)
end)
