

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")
local remotes = ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Remotes")
local enemyLineRE = remotes:WaitForChild("EnemyLine", 10)

if not enemyLineRE then
	return
end

local function playVoiceLine(enemyModel, soundId)
	if not enemyModel or not enemyModel.Parent then return end
	if not soundId or soundId == "" or soundId == "rbxassetid://" then return end

	local root = enemyModel:FindFirstChild("HumanoidRootPart") or enemyModel.PrimaryPart
	if not root then return end

	local s = Instance.new("Sound")
	s.SoundId = soundId
	s.Volume = 1.2
	s.RollOffMode = Enum.RollOffMode.Inverse
	s.RollOffMaxDistance = 55
	s.RollOffMinDistance = 4
	s.Parent = root

	if not s.IsLoaded then
		s.Loaded:Wait()
	end
	if s.TimeLength <= 0 then
		s:Destroy()
		return
	end

	s:Play()
	Debris:AddItem(s, math.max(8, s.TimeLength + 1))
end

enemyLineRE.OnClientEvent:Connect(function(enemyModel, soundId)
	playVoiceLine(enemyModel, soundId)
end)
