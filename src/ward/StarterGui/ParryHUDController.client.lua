-- this script re-runs on every respawn but its ParryKeyHint survives (ResetOnSpawn = false): drop the old copy, whose script is gone
do local pg = game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui"); local old = pg and pg:FindFirstChild("ParryKeyHint"); if old then old:Destroy() end end
local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService      = game:GetService("TweenService")
local RunService        = game:GetService("RunService")
local player    = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui", 10)
local hud       = playerGui:WaitForChild("ParryHUD", 10)
local remotes          = ReplicatedStorage:WaitForChild("HorrorGame", 10):WaitForChild("Remotes", 10)
local parryWindowOpen  = remotes:WaitForChild("ParryWindowOpen", 10)
local parryWindowClose = remotes:WaitForChild("ParryWindowClose", 10)
local parrySuccess     = remotes:WaitForChild("ParrySuccess", 10)
local parryFailed      = remotes:WaitForChild("ParryFailed", 10)
local feedbackLabel = hud:WaitForChild("FeedbackLabel", 10)
local sndSuccess    = hud:WaitForChild("ParrySuccessSound", 10)
local sndFail       = hud:WaitForChild("ParryFailSound", 10)
local sndWindow     = hud:WaitForChild("ParryWindowSound", 10)
local keyGui = Instance.new("ScreenGui")
keyGui.Name = "ParryKeyHint"
keyGui.ResetOnSpawn = false
keyGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
keyGui.Parent = playerGui
local keyFrame = Instance.new("Frame")
keyFrame.Size = UDim2.new(0, 28, 0, 28)
keyFrame.Position = UDim2.new(0.5, -14, 0.72, 0)
keyFrame.BackgroundColor3 = Color3.fromRGB(18, 18, 18)
keyFrame.BackgroundTransparency = 1
keyFrame.BorderSizePixel = 0
keyFrame.Parent = keyGui
local kfStroke = Instance.new("UIStroke", keyFrame)
kfStroke.Color = Color3.fromRGB(160, 160, 160)
kfStroke.Thickness = 1
kfStroke.Transparency = 1
local keyText = Instance.new("TextLabel", keyFrame)
keyText.Size = UDim2.new(1,0,1,0)
keyText.BackgroundTransparency = 1
keyText.Text = "F"
keyText.TextColor3 = Color3.fromRGB(220, 220, 220)
keyText.TextScaled = true
keyText.Font = Enum.Font.RobotoCondensed
keyText.TextTransparency = 1
local function showKey()
    TweenService:Create(keyFrame, TweenInfo.new(0.12), {BackgroundTransparency = 0.45}):Play()
    TweenService:Create(kfStroke, TweenInfo.new(0.12), {Transparency = 0}):Play()
    TweenService:Create(keyText,  TweenInfo.new(0.12), {TextTransparency = 0}):Play()
end
local function hideKey(fast)
    local t = fast and 0.08 or 0.18
    TweenService:Create(keyFrame, TweenInfo.new(t), {BackgroundTransparency = 1}):Play()
    TweenService:Create(kfStroke, TweenInfo.new(t), {Transparency = 1}):Play()
    TweenService:Create(keyText,  TweenInfo.new(t), {TextTransparency = 1}):Play()
end
local billboard = nil
local ringBig   = nil
local ringBigStroke = nil
local glowDot   = nil
local pulseConn = nil
local shrinkConn = nil
local isOpen    = false

local RING_START_PX = 90
local RING_END_PX   = 12
local WINDOW_DUR    = 0.417
local function stopConnections()
    if pulseConn  then pulseConn:Disconnect();  pulseConn  = nil end
    if shrinkConn then shrinkConn:Disconnect(); shrinkConn = nil end
end
local function destroyBillboard()
    stopConnections()
    if billboard then billboard:Destroy(); billboard = nil end
    ringBig = nil; ringBigStroke = nil; glowDot = nil
end
local function buildBillboard(enemyModel)
    destroyBillboard()
    local anchor = enemyModel:FindFirstChild("UpperTorso")
                or enemyModel:FindFirstChild("HumanoidRootPart")
                or enemyModel.PrimaryPart
    if not anchor then return end
    billboard = Instance.new("BillboardGui")
    billboard.Name = "ParryIndicator"
    billboard.Adornee = anchor
    billboard.Size = UDim2.new(0, RING_START_PX + 20, 0, RING_START_PX + 20)
    billboard.StudsOffset = Vector3.new(0, 0.3, 0)
    billboard.AlwaysOnTop = true
    billboard.LightInfluence = 0
    billboard.ResetOnSpawn = false
    billboard.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    billboard.Parent = playerGui
    local halo = Instance.new("Frame", billboard)
    halo.Name = "Halo"
    halo.Size = UDim2.new(1, 0, 1, 0)
    halo.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    halo.BackgroundTransparency = 1
    halo.BorderSizePixel = 0
    halo.ZIndex = 1
    Instance.new("UICorner", halo).CornerRadius = UDim.new(1,0)
    ringBig = Instance.new("Frame", billboard)
    ringBig.Name = "Ring"
    ringBig.AnchorPoint = Vector2.new(0.5, 0.5)
    ringBig.Position = UDim2.new(0.5, 0, 0.5, 0)
    ringBig.Size = UDim2.new(0, RING_START_PX, 0, RING_START_PX)
    ringBig.BackgroundTransparency = 1
    ringBig.BorderSizePixel = 0
    ringBig.ZIndex = 3
    Instance.new("UICorner", ringBig).CornerRadius = UDim.new(1,0)
    ringBigStroke = Instance.new("UIStroke", ringBig)
    ringBigStroke.Color = Color3.fromRGB(230, 230, 230)
    ringBigStroke.Thickness = 2
    ringBigStroke.Transparency = 1
    glowDot = Instance.new("Frame", billboard)
    glowDot.Name = "GlowDot"
    glowDot.AnchorPoint = Vector2.new(0.5, 0.5)
    glowDot.Position = UDim2.new(0.5, 0, 0.5, 0)
    glowDot.Size = UDim2.new(0, 8, 0, 8)
    glowDot.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    glowDot.BackgroundTransparency = 1
    glowDot.BorderSizePixel = 0
    glowDot.ZIndex = 4
    Instance.new("UICorner", glowDot).CornerRadius = UDim.new(1,0)
    TweenService:Create(halo,          TweenInfo.new(0.15), {BackgroundTransparency = 0.92}):Play()
    TweenService:Create(ringBigStroke, TweenInfo.new(0.15), {Transparency = 0.1}):Play()
    TweenService:Create(glowDot,       TweenInfo.new(0.15), {BackgroundTransparency = 0.2}):Play()
end
local function startShrink(duration)
    if not ringBig then return end
    local startTime = os.clock()
    shrinkConn = RunService.RenderStepped:Connect(function()
        if not ringBig then stopConnections(); return end
        local t = math.clamp((os.clock() - startTime) / duration, 0, 1)
        local sz = RING_START_PX + (RING_END_PX - RING_START_PX) * t
        ringBig.Size = UDim2.new(0, sz, 0, sz)
        local brightness = 0.1 - t * 0.1
        ringBigStroke.Transparency = brightness
        ringBigStroke.Thickness = 2 + t * 1.5
        if t >= 1 then
            stopConnections()
        end
    end)
    local t0 = os.clock()
    pulseConn = RunService.RenderStepped:Connect(function()
        if not glowDot then stopConnections(); return end
        local p = math.abs(math.sin((os.clock() - t0) * 6)) * 0.15
        glowDot.BackgroundTransparency = 0.15 + p
    end)
end
local function openWindow(duration, enemyModel)
    isOpen = true
    if enemyModel and enemyModel.Parent then
        buildBillboard(enemyModel)
    end
    if sndWindow then sndWindow:Play() end
    showKey()
    startShrink(duration or WINDOW_DUR)
end
local function closeWindow()
    isOpen = false
    stopConnections()
    hideKey()
    if not ringBigStroke then destroyBillboard(); return end
    TweenService:Create(ringBigStroke, TweenInfo.new(0.15), {Transparency = 1}):Play()
    TweenService:Create(glowDot,       TweenInfo.new(0.15), {BackgroundTransparency = 1}):Play()
    task.delay(0.17, destroyBillboard)
end
local function spawnSparks()
    if not billboard or not billboard.Adornee then return end
    local anchor = billboard.Adornee

    local att = Instance.new("Attachment")
    att.Position = Vector3.new(0, 0, 0)
    att.Parent = anchor

    local pe = Instance.new("ParticleEmitter")
    pe.Texture        = "rbxassetid://6101261905"
    pe.Color          = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 220)),
        ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 210, 80)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(180, 140, 40)),
    })
    pe.LightEmission  = 0.9
    pe.LightInfluence = 0.1
    pe.Size           = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.12),
        NumberSequenceKeypoint.new(0.3, 0.06),
        NumberSequenceKeypoint.new(1, 0),
    })
    pe.Transparency   = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0),
        NumberSequenceKeypoint.new(0.7, 0.3),
        NumberSequenceKeypoint.new(1, 1),
    })
    pe.Speed          = NumberRange.new(8, 20)
    pe.SpreadAngle    = Vector2.new(60, 60)
    pe.Lifetime       = NumberRange.new(0.12, 0.32)
    pe.Rate           = 0
    pe.RotSpeed       = NumberRange.new(-180, 180)
    pe.Rotation       = NumberRange.new(0, 360)
    pe.Parent         = att

    pe:Emit(28)

    local pe2 = Instance.new("ParticleEmitter")
    pe2.Texture        = "rbxassetid://6101261905"
    pe2.Color          = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 200, 60)),
    })
    pe2.LightEmission  = 1
    pe2.LightInfluence = 0
    pe2.Size           = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.22),
        NumberSequenceKeypoint.new(1, 0),
    })
    pe2.Transparency   = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.1),
        NumberSequenceKeypoint.new(1, 1),
    })
    pe2.Speed          = NumberRange.new(2, 7)
    pe2.SpreadAngle    = Vector2.new(180, 180)
    pe2.Lifetime       = NumberRange.new(0.2, 0.45)
    pe2.Rate           = 0
    pe2.Parent         = att

    pe2:Emit(12)

    game:GetService("Debris"):AddItem(att, 0.6)
end

local function onSuccess()

    isOpen = false
    stopConnections()

    spawnSparks()
    if sndSuccess then sndSuccess:Play() end
    if ringBigStroke then
        TweenService:Create(ringBig, TweenInfo.new(0.18, Enum.EasingStyle.Quint), {Size = UDim2.new(0, 0, 0, 0)}):Play()
        TweenService:Create(ringBigStroke, TweenInfo.new(0.18), {Transparency = 1}):Play()
        TweenService:Create(glowDot, TweenInfo.new(0.1), {BackgroundTransparency = 0}):Play()
        task.delay(0.1, function()
            TweenService:Create(glowDot, TweenInfo.new(0.22, Enum.EasingStyle.Quint), {Size = UDim2.new(0, 40, 0, 40), BackgroundTransparency = 1}):Play()
        end)
    end
    feedbackLabel.Text = "PARRY"
    feedbackLabel.TextColor3 = Color3.fromRGB(220, 220, 220)
    feedbackLabel.TextTransparency = 0
    feedbackLabel.Visible = false
    TweenService:Create(feedbackLabel, TweenInfo.new(0.8, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {TextTransparency = 1}):Play()
    task.delay(0.85, function() feedbackLabel.Visible = false end)
    task.delay(0.5, function() hideKey(true) end)
    task.delay(0.35, destroyBillboard)
end
local function onFail()
    isOpen = false
    stopConnections()
    hideKey(true)
    if sndFail then sndFail:Play() end
    if ringBigStroke then
        ringBigStroke.Color = Color3.fromRGB(180, 60, 60)
        TweenService:Create(ringBigStroke, TweenInfo.new(0.2), {Transparency = 1}):Play()
        TweenService:Create(glowDot, TweenInfo.new(0.2), {BackgroundTransparency = 1}):Play()
    end
    feedbackLabel.Text = "MISTIMED"
    feedbackLabel.TextColor3 = Color3.fromRGB(180, 70, 70)
    feedbackLabel.TextTransparency = 0
    feedbackLabel.Visible = false
    TweenService:Create(feedbackLabel, TweenInfo.new(0.6, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {TextTransparency = 1}):Play()
    task.delay(0.65, function() feedbackLabel.Visible = false end)
    task.delay(0.22, destroyBillboard)
end
parryWindowOpen.OnClientEvent:Connect(openWindow)
parryWindowClose.OnClientEvent:Connect(closeWindow)
parrySuccess.OnClientEvent:Connect(onSuccess)
parryFailed.OnClientEvent:Connect(function(reason)
    if reason == "mistimed" then onFail()
    elseif reason == "cooldown" then hideKey(true) end
end)
local function cleanupOnDeath()
    isOpen = false
    stopConnections()
    if billboard then billboard:Destroy(); billboard = nil end
    ringBig = nil; ringBigStroke = nil; glowDot = nil
    keyFrame.BackgroundTransparency = 1
    kfStroke.Transparency = 1
    keyText.TextTransparency = 1
end

player.CharacterRemoving:Connect(cleanupOnDeath)

local function hookCharacter(char)
    local hum = char:FindFirstChildOfClass("Humanoid")
        or char:WaitForChild("Humanoid", 6)
    if hum then
        hum.Died:Connect(cleanupOnDeath)
    end
end

if player.Character then hookCharacter(player.Character) end
player.CharacterAdded:Connect(hookCharacter)
