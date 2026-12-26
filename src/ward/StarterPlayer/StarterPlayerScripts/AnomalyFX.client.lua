-- AnomalyFX (client)
--
-- Screen effects for the anomalies' special attacks (server: AnomalyAbilities
-- -> HorrorGame.Remotes.AnomalyFX). Purely cosmetic.
--   "shriek" (pos, radius): camera shake + blur pulse, stronger the closer you are
--   "spithit": a splash of black Kegare across the screen
--   "burn":    a dark pulse while standing in a Kegare puddle

local Players      = game:GetService("Players")
local Lighting     = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Remotes")
local fx = remotes:WaitForChild("AnomalyFX")

local gui = Instance.new("ScreenGui")
gui.Name = "AnomalyFXGui"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 5
gui.Parent = player:WaitForChild("PlayerGui")

local function overlay(name, color)
	local f = Instance.new("Frame")
	f.Name = name
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = color
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Parent = gui
	return f
end
local splat = overlay("Splat", Color3.fromRGB(8, 5, 10))
local burn = overlay("Burn", Color3.fromRGB(40, 6, 20))
local white = overlay("Flash", Color3.fromRGB(226, 226, 220))

local blur = Lighting:FindFirstChild("AnomalyBlur") or Instance.new("BlurEffect")
blur.Name = "AnomalyBlur"
blur.Size = 0
blur.Parent = Lighting

local function myRoot()
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end

local blurTween
local function pulseBlur(size, dur)
	if blurTween then blurTween:Cancel() end
	blur.Size = size
	blurTween = TweenService:Create(blur, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = 0 })
	blurTween:Play()
end

fx.OnClientEvent:Connect(function(kind, pos, radius)
	if kind == "shriek" and typeof(pos) == "Vector3" then
		local root = myRoot()
		if not root then return end
		local d = (root.Position - pos).Magnitude
		local near = math.clamp(1 - d / math.min(tonumber(radius) or 150, 90), 0, 1)
		if near <= 0 then return end
		if _G.TriggerCameraShake then pcall(_G.TriggerCameraShake, 0.35 + 0.9 * near, 0.6 + 0.8 * near) end
		pulseBlur(6 + 14 * near, 1.4)
		if near > 0.3 and _G.ShowHint then pcall(_G.ShowHint, "A shriek. All of them heard it.", "warn") end
	elseif kind == "whistle" then
		if _G.ShowHint then pcall(_G.ShowHint, "A police whistle. They know where you are.", "warn") end
	elseif kind == "flash" then -- one soft flash, no flicker
		white.BackgroundTransparency = 0.3
		TweenService:Create(white, TweenInfo.new(1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
		pulseBlur(12, 1.6)
	elseif kind == "spithit" then
		splat.BackgroundTransparency = 0.25
		TweenService:Create(splat, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { BackgroundTransparency = 1 }):Play()
		pulseBlur(10, 1.2)
		if _G.TriggerCameraShake then pcall(_G.TriggerCameraShake, 0.3, 0.3) end
	elseif kind == "burn" then
		burn.BackgroundTransparency = 0.72
		TweenService:Create(burn, TweenInfo.new(0.45), { BackgroundTransparency = 1 }):Play()
	end
end)

-- (road 1) Dec 24 2026: the Highway's notes and endings

-- (moves 1) Dec 25 2026
