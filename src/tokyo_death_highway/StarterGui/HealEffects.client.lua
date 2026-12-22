-- this script re-runs on every respawn but its HealGui survives (ResetOnSpawn = false): drop the old copy, whose script is gone
do local pg = game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui"); local old = pg and pg:FindFirstChild("HealGui"); if old then old:Destroy() end end
local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService      = game:GetService("TweenService")

local player   = Players.LocalPlayer
local healEvent = ReplicatedStorage:WaitForChild("HorrorGame", 10):WaitForChild("Remotes", 10):WaitForChild("HealPlayer", 10)

local HEAL_SOUND_ID = "rbxassetid://115050828857230"
local HEAL_SOUND_VOLUME = 0.85

local function playOneShotSound(soundId, volume)
    if not soundId or soundId == "" or soundId == "rbxassetid://0" then return end

    local sound = Instance.new("Sound")
    sound.SoundId = soundId
    sound.Volume = volume or 1
    sound.Parent = player:WaitForChild("PlayerGui", 10)
    sound:Play()
    sound.Ended:Once(function()
        sound:Destroy()
    end)
    task.delay(8, function()
        if sound.Parent then sound:Destroy() end
    end)
end

local gui = Instance.new("ScreenGui")
gui.Name = "HealGui"; gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true; gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player.PlayerGui

local vignette = Instance.new("ImageLabel")
vignette.Name               = "HealVignette"
vignette.Size               = UDim2.new(1, 0, 1, 0)
vignette.Position           = UDim2.new(0, 0, 0, 0)
vignette.BackgroundTransparency = 1
vignette.Image              = "rbxthumb://type=Asset&id=1393780235&w=420&h=420"
vignette.ImageColor3        = Color3.fromRGB(30, 180, 60)
vignette.ImageTransparency  = 1
vignette.ZIndex             = 20
vignette.Parent             = gui

local flash = Instance.new("Frame")
flash.Name                   = "HealFlash"
flash.Size                   = UDim2.new(1, 0, 1, 0)
flash.BackgroundColor3       = Color3.fromRGB(20, 160, 50)
flash.BackgroundTransparency = 1
flash.BorderSizePixel        = 0
flash.ZIndex                 = 19
flash.Parent                 = gui

local Players2    = game:GetService("Players")
local RunService  = game:GetService("RunService")

local function playHealAnimation()
    local character = player.Character; if not character then return end
    local humanoid  = character:FindFirstChildOfClass("Humanoid"); if not humanoid then return end
    local animator  = humanoid:FindFirstChildOfClass("Animator"); if not animator then return end

    local anim = Instance.new("Animation")
    anim.AnimationId = "rbxassetid://507766388"
    local track = animator:LoadAnimation(anim)
    track.Priority = Enum.AnimationPriority.Action2
    track:Play(0.1)
    task.delay(track.Length + 0.1, function()
        track:Stop(0.2)
    end)
end

local function playHealEffect(amount)
    vignette.ImageTransparency  = 1
    flash.BackgroundTransparency = 1

    TweenService:Create(flash, TweenInfo.new(0.08), {
        BackgroundTransparency = 0.75
    }):Play()
    task.delay(0.08, function()
        TweenService:Create(flash, TweenInfo.new(0.4), {
            BackgroundTransparency = 1
        }):Play()
    end)

    TweenService:Create(vignette, TweenInfo.new(0.15), {
        ImageTransparency = 0.25
    }):Play()
    task.delay(0.15, function()
        task.delay(0.3, function()
            TweenService:Create(vignette, TweenInfo.new(0.8, Enum.EasingStyle.Sine), {
                ImageTransparency = 1
            }):Play()
        end)
    end)

    playOneShotSound(HEAL_SOUND_ID, HEAL_SOUND_VOLUME)

    if _G.PlayHealAnim then
        _G.PlayHealAnim()
    else
        playHealAnimation()
    end
    print("[HealEffects] +"..tostring(math.floor(amount)).." HP")
end

healEvent.OnClientEvent:Connect(playHealEffect)
