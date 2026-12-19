local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService      = game:GetService("TweenService")

Players.CharacterAutoLoads = false



local remotes      = ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Remotes")
local diedEvent    = remotes:WaitForChild("PlayerDied")
local respawnEvent = remotes:WaitForChild("PlayerRespawned")
local PlaceConfig = require(ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("PlaceConfig"))
local IS_LOBBY = PlaceConfig.isLobby()
local lobbyGuiReady = remotes:FindFirstChild("LobbyGuiReady") or Instance.new("RemoteEvent")
lobbyGuiReady.Name = "LobbyGuiReady"
lobbyGuiReady.Parent = remotes
local spawnedOnce = {}
lobbyGuiReady.OnServerEvent:Connect(function(p)
	if not IS_LOBBY or spawnedOnce[p] then return end
	spawnedOnce[p] = true
	if p.Parent and not p.Character then p:LoadCharacter() end
end)
Players.PlayerRemoving:Connect(function(p) spawnedOnce[p] = nil end)

local RESPAWN_TIME = 5

local function applyRagdoll(character)
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    local root     = character:FindFirstChild("HumanoidRootPart")
    if not humanoid or not root then return end

    root.CanCollide = false
    root.AssemblyLinearVelocity  = Vector3.zero
    root.AssemblyAngularVelocity = Vector3.zero

    -- The Humanoid only keeps the root collidable while alive; once it dies the
    -- limbs are all non-collidable, so the corpse would sink through the map.
    -- Give the limbs real collision so the ragdoll rests on the ground.
    for _, p in ipairs(character:GetDescendants()) do
        if p:IsA("BasePart") and p ~= root then
            p.CanCollide = true
        end
    end
    for _, motor in ipairs(character:GetDescendants()) do
        if motor:IsA("Motor6D") and motor.Part0 and motor.Part1 then
            local a0 = Instance.new("Attachment")
            local a1 = Instance.new("Attachment")
            a0.CFrame = motor.C0
            a1.CFrame = motor.C1
            a0.Parent = motor.Part0
            a1.Parent = motor.Part1

            local bsc = Instance.new("BallSocketConstraint")
            bsc.Attachment0 = a0
            bsc.Attachment1 = a1
            bsc.LimitsEnabled = true
            bsc.UpperAngle = 40
            bsc.Parent = motor.Parent
            motor.Enabled = false
        elseif motor:IsA("AnimationConstraint") and motor.Attachment0 and motor.Attachment1 then
            local bsc = Instance.new("BallSocketConstraint")
            bsc.Attachment0 = motor.Attachment0
            bsc.Attachment1 = motor.Attachment1
            bsc.LimitsEnabled = true
            bsc.UpperAngle = 40
            bsc.Parent = motor.Parent
            motor.Enabled = false
        end
    end

    -- Small upward settle so the now-collidable limbs don't clip into the
    -- floor they died on.
    root.AssemblyLinearVelocity = Vector3.new(0, 2, 0)

    task.delay(3, function()
        if not character or not character.Parent then return end
        for _, p in ipairs(character:GetDescendants()) do
            if p:IsA("BasePart") then
                TweenService:Create(p, TweenInfo.new(1.5), {Transparency = 1}):Play()
            end
        end
    end)
end

local function onCharacterAdded(character, player)
    local humanoid = character:WaitForChild("Humanoid")

    humanoid.BreakJointsOnDeath = false
    humanoid.RequiresNeck = false

    local died = false
    humanoid.Died:Connect(function()
        if died then return end
        died = true

        character:SetAttribute("IsDead", true)
        player:SetAttribute("IsDead", true)

        applyRagdoll(character)
        diedEvent:FireClient(player)

        task.wait(RESPAWN_TIME)
        respawnEvent:FireClient(player)
        task.wait(0.6)

        if player and player.Parent then
            player:SetAttribute("IsDead", false)
            player:LoadCharacter()
        end
    end)
end

local function onPlayerAdded(player)
	player.Neutral = true
	player.Team = nil
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(character, player)
	end)
	if IS_LOBBY then
		-- Wait until client Lobby GUI finishes loading (MainMenuController fires LobbyGuiReady)
		-- so the character never pops in before the Lobby GUI is ready.
		task.delay(10, function()
			if player.Parent and not spawnedOnce[player] and not player.Character then
				spawnedOnce[player] = true
				player:LoadCharacter()
			end
		end)
	else
		spawnedOnce[player] = true
		player:LoadCharacter()
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)

for _, player in ipairs(Players:GetPlayers()) do
    player.Neutral = true
    player.Team = nil
    player.CharacterAdded:Connect(function(character)
        onCharacterAdded(character, player)
    end)
    if player.Character then
        onCharacterAdded(player.Character, player)
    end
end

print("[DeathSystem] Server ativo.")
