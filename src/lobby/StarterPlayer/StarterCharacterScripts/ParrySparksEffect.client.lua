
local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService      = game:GetService("TweenService")
local Debris            = game:GetService("Debris")

local player    = Players.LocalPlayer
local character = player.Character or player.CharacterAdded:Wait()
local humanoid  = character:WaitForChild("Humanoid", 10)

local remotes      = ReplicatedStorage:WaitForChild("HorrorGame", 10):WaitForChild("Remotes", 10)
local parrySuccess = remotes:WaitForChild("ParrySuccess", 10)

local function getSpawnPart()
    return character:FindFirstChild("Right Arm")
        or character:FindFirstChild("RightHand")
        or character:WaitForChild("HumanoidRootPart", 10)
end

local function spawnSparks()
    local anchor = getSpawnPart()
    if not anchor then return end

    local origin = Instance.new("Part")
    origin.Name        = "ParrySparkOrigin"
    origin.Size        = Vector3.new(0.1, 0.1, 0.1)
    origin.Anchored    = true
    origin.CanCollide  = false
    origin.Transparency = 1
    origin.CFrame = anchor.CFrame * CFrame.new(0, 0, -0.6)
    origin.Parent  = workspace

    local light = Instance.new("PointLight")
    light.Brightness = 5
    light.Range      = 7
    light.Color      = Color3.fromRGB(255, 200, 80)
    light.Parent     = origin

    local sparks = Instance.new("ParticleEmitter")
    sparks.Name            = "ParrySparks"
    sparks.Texture         = "rbxassetid://6101261905"
    sparks.Color           = ColorSequence.new({
        ColorSequenceKeypoint.new(0,   Color3.fromRGB(255, 255, 200)),
        ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 160, 30)),
        ColorSequenceKeypoint.new(1,   Color3.fromRGB(255, 60,  0)),
    })
    sparks.LightEmission   = 1
    sparks.LightInfluence  = 0
    sparks.Size            = NumberSequence.new({
        NumberSequenceKeypoint.new(0,   0.22),
        NumberSequenceKeypoint.new(0.3, 0.10),
        NumberSequenceKeypoint.new(1,   0),
    })
    sparks.Transparency    = NumberSequence.new({
        NumberSequenceKeypoint.new(0,   0),
        NumberSequenceKeypoint.new(0.8, 0.4),
        NumberSequenceKeypoint.new(1,   1),
    })
    sparks.Speed           = NumberRange.new(6, 18)
    sparks.SpreadAngle     = Vector2.new(90, 90)
    sparks.RotSpeed        = NumberRange.new(-180, 180)
    sparks.Rotation        = NumberRange.new(0, 360)
    sparks.Lifetime        = NumberRange.new(0.25, 0.55)
    sparks.Rate            = 0
    sparks.Parent          = origin

    local debris2 = Instance.new("ParticleEmitter")
    debris2.Name            = "ParryDebris"
    debris2.Texture         = "rbxassetid://6101261905"
    debris2.Color           = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 120, 0)),
    })
    debris2.LightEmission   = 1
    debris2.LightInfluence  = 0
    debris2.Size            = NumberSequence.new({
        NumberSequenceKeypoint.new(0,   0.08),
        NumberSequenceKeypoint.new(1,   0),
    })
    debris2.Transparency    = NumberSequence.new({
        NumberSequenceKeypoint.new(0,   0),
        NumberSequenceKeypoint.new(1,   1),
    })
    debris2.Speed           = NumberRange.new(10, 28)
    debris2.SpreadAngle     = Vector2.new(180, 180)
    debris2.Lifetime        = NumberRange.new(0.15, 0.40)
    debris2.Rate            = 0
    debris2.Parent          = origin

    sparks:Emit(40)
    debris2:Emit(22)

    local tweenInfo = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    local tween = TweenService:Create(light, tweenInfo, {Brightness = 0, Range = 0})
    tween:Play()

    Debris:AddItem(origin, 1.2)
end

parrySuccess.OnClientEvent:Connect(function()
    spawnSparks()
end)
