local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Handle QuitGame remote - kicks the player when they click QUIT
local horrorGame = ReplicatedStorage:FindFirstChild("HorrorGame")
if horrorGame then
    local remotes = horrorGame:FindFirstChild("Remotes")
    if remotes then
        local quitEvent = remotes:FindFirstChild("QuitGame")
        if quitEvent then
            quitEvent.OnServerEvent:Connect(function(player)
                player:Kick("Thanks for playing The Last Noobian!")
            end)
        end
    end
end