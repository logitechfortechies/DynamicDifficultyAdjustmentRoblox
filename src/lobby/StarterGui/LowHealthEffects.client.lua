-- this script re-runs on every respawn but its LowHealthGui survives (ResetOnSpawn = false): drop the old copy, whose script is gone
do local pg = game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui"); local old = pg and pg:FindFirstChild("LowHealthGui"); if old then old:Destroy() end end
local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local LOW_HP_PCT  = 0.40
local NO_SPRINT_HP_PCT = 0.20

local gui = Instance.new("ScreenGui")
gui.Name = "LowHealthGui"; gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true; gui.DisplayOrder = 50
gui.Parent = player.PlayerGui

local vigFrame = Instance.new("Frame")
vigFrame.Size = UDim2.new(1,0,1,0)
vigFrame.BackgroundColor3 = Color3.fromRGB(180,0,0)
vigFrame.BackgroundTransparency = 1
vigFrame.BorderSizePixel = 0
vigFrame.ZIndex = 15
vigFrame.Parent = gui

local vigGrad = Instance.new("UIGradient")
vigGrad.Transparency = NumberSequence.new({
    NumberSequenceKeypoint.new(0,   0.0),
    NumberSequenceKeypoint.new(0.35, 0.6),
    NumberSequenceKeypoint.new(0.6,  0.92),
    NumberSequenceKeypoint.new(1,   1.0),
})
vigGrad.Rotation = 0
vigGrad.Parent = vigFrame

local vigFrame2 = Instance.new("Frame")
vigFrame2.Size = UDim2.new(1,0,1,0)
vigFrame2.BackgroundColor3 = Color3.fromRGB(180,0,0)
vigFrame2.BackgroundTransparency = 1
vigFrame2.BorderSizePixel = 0
vigFrame2.ZIndex = 15
vigFrame2.Parent = gui

local vigGrad2 = Instance.new("UIGradient")
vigGrad2.Transparency = NumberSequence.new({
    NumberSequenceKeypoint.new(0,   0.0),
    NumberSequenceKeypoint.new(0.35, 0.6),
    NumberSequenceKeypoint.new(0.6,  0.92),
    NumberSequenceKeypoint.new(1,   1.0),
})
vigGrad2.Rotation = 90
vigGrad2.Parent = vigFrame2

local breathing = Instance.new("Sound")
breathing.SoundId = "rbxassetid://134336321560595"
breathing.Looped = true; breathing.Volume = 0
breathing.RollOffMaxDistance = 0; breathing.Parent = gui; breathing:Play()

local heartbeat = Instance.new("Sound")
heartbeat.SoundId = "rbxassetid://134529762393186"
heartbeat.Looped = true; heartbeat.Volume = 0
heartbeat.RollOffMaxDistance = 0; heartbeat.Parent = gui; heartbeat:Play()

local wasInjured = false
local pulseTime  = 0
local targetAlpha = 1 

RunService.Heartbeat:Connect(function(dt)
    local character = player.Character
    local humanoid  = character and character:FindFirstChildOfClass("Humanoid")
    if not humanoid then _G.IS_INJURED = false; return end

    local hp      = humanoid.Health
    local maxHp   = math.max(1, humanoid.MaxHealth)
    local lowHp   = maxHp * LOW_HP_PCT
    local noSprintHp = maxHp * NO_SPRINT_HP_PCT
    local injured = hp > 0 and hp <= lowHp

    _G.IS_INJURED = injured or _G.LEG_HURT ~= nil

    _G.SPRINT_BLOCKED = hp > 0 and hp <= noSprintHp

    if injured then
        local severity = 1 - math.clamp(hp / lowHp, 0, 1)
        pulseTime = pulseTime + dt * (1.5 + severity * 3)
        local pulse = (math.sin(pulseTime) * 0.5 + 0.5)
        targetAlpha = 1 - (0.35 + severity * 0.4) * pulse

        vigFrame.BackgroundTransparency  = targetAlpha
        vigFrame2.BackgroundTransparency = targetAlpha

        breathing.Volume = math.min(0.3 + severity * 0.7, breathing.Volume + dt * 2)
        local targetHeart = hp <= noSprintHp and (0.2 + severity * 0.6) or 0
        heartbeat.Volume = heartbeat.Volume + (targetHeart - heartbeat.Volume) * math.min(dt*2,1)

        wasInjured = true
    else
        wasInjured = false; pulseTime = 0
        vigFrame.BackgroundTransparency  = vigFrame.BackgroundTransparency + (1 - vigFrame.BackgroundTransparency) * math.min(dt*3,1)
        vigFrame2.BackgroundTransparency = vigFrame2.BackgroundTransparency + (1 - vigFrame2.BackgroundTransparency) * math.min(dt*3,1)
        breathing.Volume = math.max(0, breathing.Volume - dt*6)
        heartbeat.Volume = math.max(0, heartbeat.Volume - dt*4)
    end
end)

-- (body 1) Dec 25 2026
