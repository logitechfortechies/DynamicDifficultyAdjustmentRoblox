local Players           = game:GetService("Players")
local Keybinds = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Keybinds")) -- Settings > CONTROLS
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService  = game:GetService("UserInputService")

local player    = Players.LocalPlayer
local character = player.Character or player.CharacterAdded:Wait()
local humanoid  = character:WaitForChild("Humanoid", 10)
local animator  = humanoid:WaitForChild("Animator", 10)
local hrp       = character:WaitForChild("HumanoidRootPart", 10)

local remotes          = ReplicatedStorage:WaitForChild("HorrorGame", 10):WaitForChild("Remotes", 10)
local parryRequest     = remotes:WaitForChild("ParryRequest", 10)
local parrySuccess     = remotes:WaitForChild("ParrySuccess", 10)
local parryFailed      = remotes:WaitForChild("ParryFailed", 10)
local parryWindowOpen  = remotes:WaitForChild("ParryWindowOpen", 10)
local parryWindowClose = remotes:WaitForChild("ParryWindowClose", 10)

local LocalAnimations = require(ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("LocalAnimations"))

local parryAnim = Instance.new("Animation")
-- Local clip (PlayerAnimSaves.Parry); the old uploaded ID is blocked.
parryAnim.AnimationId = LocalAnimations.get("Player/Parry") or "rbxassetid://139875934991845"
local parryTrack = animator:LoadAnimation(parryAnim)
parryTrack.Priority = Enum.AnimationPriority.Action4
parryTrack.Looped   = false

local ANIM_DURATION = 0.6
task.spawn(function()
    local deadline = os.clock() + 6
    repeat task.wait(0.05) until parryTrack.Length > 0.1 or os.clock() > deadline
    if parryTrack.Length > 0.1 then ANIM_DURATION = parryTrack.Length end
end)

local function makeSound(id, vol)
    local s = Instance.new("Sound")
    s.SoundId = id; s.Volume = vol
    s.RollOffMaxDistance = 40
    s.Parent = hrp
    return s
end
local sndParry   = makeSound("rbxassetid://96513227575454", 0.85)
local sndSuccess = makeSound("rbxassetid://136408311261279", 1.0)

local function isLoco(track)
    local p = track.Priority
    return p == Enum.AnimationPriority.Idle
        or p == Enum.AnimationPriority.Movement
        or p == Enum.AnimationPriority.Core
end

local function stopNonLoco()
    for _, t in ipairs(animator:GetPlayingAnimationTracks()) do
        if t ~= parryTrack and not isLoco(t) then
            t:Stop(0.05)
        end
    end
end

local isWindowOpen = false
local isOnCooldown = false
local isParrying   = false
_G.IS_PARRYING     = false

local function restoreAnims()
    isParrying     = false
    _G.IS_PARRYING = false
    if parryTrack.IsPlaying then parryTrack:Stop(0.15) end
    if _G.ShowEquippedWeapon then _G.ShowEquippedWeapon() end
    _G.WEAPON_ANIM_DIRTY = true
end

local isDead = false

local function doParry()
    if isDead                  then return end
    if not isWindowOpen        then return end
    if isOnCooldown            then return end
    if _G.IS_GRABBED           then return end
    if _G.IS_KICKING           then return end
    if isParrying              then return end
    if _G.IS_CROUCHING == true then return end

    isParrying     = true
    _G.IS_PARRYING = true

    parryRequest:FireServer()

    if _G.HideEquippedWeapon then _G.HideEquippedWeapon() end
    if _G.CancelReload       then _G.CancelReload()       end

    stopNonLoco()

    if parryTrack.IsPlaying then parryTrack:Stop(0) end
    parryTrack.TimePosition = 0
    parryTrack:Play(0.10, 1, 1.0)
    sndParry:Play()

    local restored = false
    local conn
    conn = parryTrack.Stopped:Connect(function()
        conn:Disconnect()
        if not restored then
            restored = true
            restoreAnims()
        end
    end)
    task.delay(ANIM_DURATION + 0.6, function()
        if not restored then
            restored = true
            if conn then conn:Disconnect() end
            restoreAnims()
        end
    end)
end

parryWindowOpen.OnClientEvent:Connect(function()
    isWindowOpen = true
end)

parryWindowClose.OnClientEvent:Connect(function()
    isWindowOpen = false
end)

parrySuccess.OnClientEvent:Connect(function()
    isWindowOpen = false
    isOnCooldown = true
    sndSuccess:Play()
    task.delay(1.2, function() isOnCooldown = false end)
end)

parryFailed.OnClientEvent:Connect(function(reason)
    if reason == "mistimed" then
        isWindowOpen = false
        isParrying     = false
        _G.IS_PARRYING = false
    end
end)

UserInputService.InputBegan:Connect(function(input, gpe)
    if gpe then return end
    if Keybinds.is(input, "Parry") and _G.DOOR_KEY ~= true and _G.VEHICLE_CREW == nil then doParry() end
end)

humanoid.Died:Connect(function()
    isDead = true
    isWindowOpen = false; isOnCooldown = false
    isParrying = false; _G.IS_PARRYING = false
    if parryTrack.IsPlaying then parryTrack:Stop(0) end
end)

player.CharacterAdded:Connect(function()
    isDead = false
    isWindowOpen = false
    isOnCooldown = false
    isParrying   = false
    _G.IS_PARRYING = false
end)

-- (crew 1) Dec 26 2026

-- (door 1) Dec 26 2026
