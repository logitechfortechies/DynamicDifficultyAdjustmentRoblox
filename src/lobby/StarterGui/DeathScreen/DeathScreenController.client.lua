local TweenService      = game:GetService("TweenService")
local Keybinds = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Keybinds")) -- Settings > CONTROLS
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local gui     = script.Parent
local root    = gui:WaitForChild("Root", 10)
local overlay = root:WaitForChild("Overlay", 10)
local content = root:WaitForChild("Content", 10)

local remotes      = ReplicatedStorage:WaitForChild("HorrorGame", 10):WaitForChild("Remotes", 10)
local diedEvent    = remotes:WaitForChild("PlayerDied", 10)
local respawnEvent = remotes:WaitForChild("PlayerRespawned", 10)

local overlayFinal = overlay.BackgroundTransparency

local deathSound = Instance.new("Sound")
deathSound.SoundId = "rbxassetid://98297145081170"
deathSound.Volume = 0.85
deathSound.RollOffMaxDistance = 0
deathSound.Parent = gui

-- In Survival, offer a way back to the Sanctuary instead of respawning in the
-- city (LobbyController handles the L key and the request).
local Players = game:GetService("Players")
local player  = Players.LocalPlayer
local returnHint = Instance.new("TextLabel")
returnHint.Name = "ReturnHint"
returnHint.BackgroundTransparency = 1
returnHint.Size = UDim2.new(1, 0, 0, 30)
returnHint.Position = UDim2.new(0.5, 0, 1, -40)
returnHint.AnchorPoint = Vector2.new(0.5, 1)
returnHint.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Regular)
returnHint.TextSize = 18
returnHint.TextColor3 = Color3.fromRGB(232, 224, 210)
returnHint.TextTransparency = 0.2
returnHint.Text = Keybinds.fmt("PRESS  [L]  TO RETURN TO THE SANCTUARY")
returnHint.Visible = false
returnHint.ZIndex = 10
returnHint.Parent = content

-- the key as an RE-style cap like every other prompt (KeyCapUI); the label above keeps
-- the "RETURNING..." message
local KeyCapUI = require(ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("KeyCapUI"))
local keyRow = KeyCapUI.hint(content, Keybinds.keyName("Return"), "Return to the Sanctuary", 28)
keyRow.AnchorPoint = Vector2.new(0.5, 1); keyRow.Position = UDim2.new(0.5, 0, 1, -42); keyRow.Visible = false
keyRow.ZIndex = 10
for _, d in ipairs(keyRow:GetDescendants()) do if d:IsA("GuiObject") then d.ZIndex = 10 end end
local function syncKey()
    local asKey = returnHint.Visible and returnHint.Text:find("^PRESS") ~= nil
    keyRow.Visible = asKey
    returnHint.TextTransparency = asKey and 1 or 0.2
end
returnHint:GetPropertyChangedSignal("Text"):Connect(syncKey)
returnHint:GetPropertyChangedSignal("Visible"):Connect(syncKey)
Keybinds.Changed:Connect(function() KeyCapUI.relabel(keyRow:FindFirstChild("KeyCap"), Keybinds.keyName("Return")) end)

player:GetAttributeChangedSignal("Mode"):Connect(function()
    if returnHint.Visible and player:GetAttribute("Mode") == "Lobby" then
        returnHint.Text = "RETURNING TO THE SANCTUARY..."
    end
end)

-- L while this screen is up sends the player back to the Sanctuary; they
-- then respawn at the LobbySpawn instead of in the city.
local lobbyRequest = remotes:WaitForChild("LobbyRequest", 10)
game:GetService("UserInputService").InputBegan:Connect(function(input)
    if not Keybinds.is(input, "Return") then return end
    if not returnHint.Visible or player:GetAttribute("Mode") ~= "Survival" then return end
    if lobbyRequest then lobbyRequest:FireServer("return_lobby") end
    returnHint.Text = "RETURNING TO THE SANCTUARY..."
end)

local function tw(obj, t, props)
    TweenService:Create(obj, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), props):Play()
end

local function showDeathScreen()
    overlay.BackgroundTransparency = 1
    content.GroupTransparency = 1
    returnHint.Text = Keybinds.fmt("PRESS  [L]  TO RETURN TO THE SANCTUARY")
    returnHint.Visible = player:GetAttribute("Mode") == "Survival"
    root.Visible = true

    deathSound:Play()

    tw(overlay, 1.2, {BackgroundTransparency = overlayFinal})
    task.wait(0.7)
    tw(content, 0.8, {GroupTransparency = 0})
end

local function hideDeathScreen()
    returnHint.Visible = false
    tw(content, 0.4, {GroupTransparency = 1})
    tw(overlay,  0.7, {BackgroundTransparency = 1})
    task.wait(0.75)
    root.Visible = false
end

local active = false

diedEvent.OnClientEvent:Connect(function()
    if active then return end
    active = true
    showDeathScreen()
end)

respawnEvent.OnClientEvent:Connect(function()
    hideDeathScreen()
    active = false
end)
