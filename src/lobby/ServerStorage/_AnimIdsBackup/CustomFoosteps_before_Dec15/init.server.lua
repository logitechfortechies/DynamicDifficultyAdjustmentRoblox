task.wait(1)
local players = game:GetService("Players")
local replicatedStorage = game:GetService("ReplicatedStorage")

local player = players:GetPlayerFromCharacter(script.Parent)
local character = player.Character or player.CharacterAdded:Wait()
local humanoid = character:WaitForChild("Humanoid", 10)

local id
local volume
local playbackSpeed

local floorMaterial
local material

local updateWalkspeedRemote = game.ReplicatedStorage:FindFirstChild('UpdateWalkspeed')
if updateWalkspeedRemote == nil then
	updateWalkspeedRemote = Instance.new("RemoteEvent", game.ReplicatedStorage)
	updateWalkspeedRemote.Name = "UpdateWalkspeed"
end

local rootPart = character:WaitForChild("HumanoidRootPart", 10)
local currentSound = Instance.new("Sound", rootPart)
	  currentSound.Name = "CurrentSound"
	  currentSound.RollOffMode = Enum.RollOffMode.Linear 
	  currentSound.RollOffMinDistance = 10 
	  currentSound.RollOffMaxDistance = 75 
	  

local IDList = require(script:FindFirstChildWhichIsA("ModuleScript"))

local function getFloorMaterial()
	floorMaterial = humanoid.FloorMaterial
	local matStr = tostring(floorMaterial)
	local split = string.split(matStr, "Enum.Material.")
	material = split[2] or matStr

	return material
end

local function getSoundProperties()
	for name, data in pairs(IDList) do
		if name == material then
			id = data.id
			volume = data.volume

			playbackSpeed = (humanoid.WalkSpeed / 16) * data.speed
			break
		end
	end
end

local function update()
	-- Floor materials missing from IDList (or Air while jumping) leave id nil;
	-- assigning nil to SoundId throws, so just go quiet instead.
	if not id then currentSound:Stop() return end
	currentSound.SoundId = id
	currentSound.Volume = volume
	currentSound.PlaybackSpeed = playbackSpeed
end

updateWalkspeedRemote.OnServerEvent:Connect(function(plr, walkspeed)
	if plr ~= player then return end
	local char = plr.Character
	if char then
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			-- Client-sent value: cap it at the game's sprint speed (19) so this
			-- remote can't be used as a speed hack.
			hum.WalkSpeed = math.clamp(tonumber(walkspeed) or 16, 0, 19)
		end
	end
end)

humanoid.Running:Connect(function(speed)
	if humanoid.MoveDirection.Magnitude > 0 and speed > 0 and humanoid:GetState() ~= Enum.HumanoidStateType.Climbing then
		getSoundProperties()
		update()
		currentSound.Playing = true
		currentSound.Looped = true
	else
		currentSound:Stop()
	end
end)

-- Event-driven floor material detection (replaces infinite coroutine loop)
humanoid:GetPropertyChangedSignal("FloorMaterial"):Connect(function()
	getFloorMaterial()
	getSoundProperties()
	update()
end)

print("Walking sounds successfully loaded!")