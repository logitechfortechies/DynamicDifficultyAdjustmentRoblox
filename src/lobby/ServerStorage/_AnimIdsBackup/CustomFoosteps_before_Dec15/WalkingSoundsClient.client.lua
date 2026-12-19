task.wait(1)
local players = game:GetService("Players")
local soundService = game:GetService("SoundService")
local replicatedStorage = game:GetService("ReplicatedStorage")

local player = players.LocalPlayer
local character = player.Character or player.CharacterAdded:Wait()
local humanoid = character:WaitForChild("Humanoid", 10)

local id
local volume
local playbackSpeed

local floorMaterial
local material

local root = character:WaitForChild("HumanoidRootPart", 10)
local serverSound = root:WaitForChild("CurrentSound", 10)

local updateWalkspeedRemote = replicatedStorage:WaitForChild("UpdateWalkspeed")

local currentSound = Instance.new("Sound", soundService)
	  currentSound.Name = "CurrentSound"

local IDList = require(script.Parent:FindFirstChildWhichIsA("ModuleScript"))

local runningAnim = character.HumanoidRootPart:FindFirstChild("Running")
if runningAnim then
	runningAnim:Destroy()
end

local function getFloorMaterial()
	floorMaterial = humanoid.FloorMaterial
	material = string.split(tostring(floorMaterial), "Enum.Material.")[2]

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
	-- Unlisted floor material (or Air) leaves id nil; skip instead of erroring.
	if not id then currentSound:Stop() return end
	currentSound.SoundId = id
	currentSound.Volume = volume
	currentSound.PlaybackSpeed = playbackSpeed
end

local function update_volume()
	if not currentSound.IsPlaying or not volume or not character or not character.Parent then
		return
	end

	local maxDistance = 100
	local minVolume = 0
	local maxVolume = volume

	local camera = game.Workspace.CurrentCamera
	if not camera then return end
	local cameraPosition = camera.CFrame.Position
	local characterPosition = character.HumanoidRootPart.Position
	local distance = (cameraPosition - characterPosition).Magnitude

	local newVolume = math.clamp(volume - (distance / maxDistance), minVolume, maxVolume)
	currentSound.Volume = newVolume
end

getFloorMaterial()
getSoundProperties()
update()

humanoid:GetPropertyChangedSignal("FloorMaterial"):Connect(function()
	getFloorMaterial()
	getSoundProperties()
	update()

	if humanoid.MoveDirection.Magnitude > 0 then
		currentSound.Playing = true
	end
end)

humanoid:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
	updateWalkspeedRemote:FireServer(humanoid.WalkSpeed)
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

serverSound.Changed:Connect(function(Volume)
	if Volume ~= 0 then
		serverSound.Volume = 0
	end
end)

player.CharacterAdded:Connect(function()
	task.wait(1)
	if currentSound.IsPlaying then
		currentSound:Stop()
	end
end)

-- Use RenderStepped instead of infinite coroutine for frame-based updates
local runService = game:GetService("RunService")
runService.RenderStepped:Connect(function()
	update_volume()
end)

print("Walking sounds loaded")