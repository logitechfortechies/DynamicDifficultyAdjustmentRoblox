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

-- (ragdoll 1) Dec 26 2026: how a body goes limp is in ServerStorage.Ragdoll, the same for every place
local Ragdoll = require(game:GetService("ServerStorage"):WaitForChild("Ragdoll"))
local function applyRagdoll(character)
    if not Ragdoll.on(character) then return end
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
    Ragdoll.living(character) -- walks through the dead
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
