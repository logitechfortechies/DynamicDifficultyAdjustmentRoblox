--!nocheck
-- WeaponAbilityClient (LocalScript, StarterPlayerScripts, all places: keep identical) - Dec 23 2026
-- The ability of the weapon in your hands: one key (Settings > CONTROLS "Weapon ability"), one small card above the
-- weapon name. Brass = ready, red = running, grey with seconds = coming back. Weapons without an ability show nothing.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local HG = ReplicatedStorage:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local Abilities = require(Modules:WaitForChild("WeaponAbilities"))
local MenuKit = require(Modules:WaitForChild("MenuKit"))
local KeyCapUI = require(Modules:WaitForChild("KeyCapUI"))
local Keybinds = require(Modules:WaitForChild("Keybinds"))
local remote = HG:WaitForChild("Remotes"):WaitForChild("WeaponAbility", 60)
if not remote then return end
local C = MenuKit.C

local gui, root = MenuKit.screen("WeaponAbility", 8)
gui.Enabled = true
local card = Instance.new("TextButton")
card.Name = "Ability"
card.AutoButtonColor, card.Text, card.BackgroundTransparency = false, "", 1
card.AnchorPoint, card.Position, card.Size = Vector2.new(1, 1), UDim2.fromOffset(1880, 786), UDim2.fromOffset(420, 58)
card.Visible = false
card.Parent = root
local cap = KeyCapUI.make(card, Keybinds.keyName("Ability") or "Backquote", 36)
cap.AnchorPoint, cap.Position = Vector2.new(1, 0), UDim2.new(1, 0, 0, 2)
local name = MenuKit.text(card, "", { font = MenuKit.oswald(Enum.FontWeight.Medium), size = 26, color = C.AMBER, sz = UDim2.new(1, -50, 0, 32), pos = UDim2.fromOffset(0, 3), x = Enum.TextXAlignment.Right, z = 3 })
local line = MenuKit.text(card, "", { size = 16, color = C.SOFT, sz = UDim2.new(1, 0, 0, 20), pos = UDim2.fromOffset(0, 44), x = Enum.TextXAlignment.Right, z = 3 })
line.TextStrokeTransparency, name.TextStrokeTransparency = 0.6, 0.6
local bar = Instance.new("Frame")
bar.AnchorPoint, bar.Position, bar.Size = Vector2.new(1, 0), UDim2.new(1, -50, 0, 37), UDim2.fromOffset(150, 3)
bar.BackgroundColor3, bar.BackgroundTransparency, bar.BorderSizePixel = Color3.new(0, 0, 0), 0.5, 0
bar.Parent = card
local fill = Instance.new("Frame")
fill.AnchorPoint, fill.Position, fill.Size = Vector2.new(1, 0), UDim2.fromScale(1, 0), UDim2.fromScale(1, 1)
fill.BorderSizePixel = 0
fill.Parent = bar
Keybinds.Changed:Connect(function() KeyCapUI.relabel(cap, Keybinds.keyName("Ability") or "Backquote") end)

-- the weapon in the hands right now
local function inHand()
	local slot, inv = _G.EQUIPPED_WEAPON_SLOT, _G.INVENTORY
	local it = slot and inv and inv[slot]
	if it then return it.weaponId or it.id end
	local d = player:GetAttribute("MeleeDrawn")
	if d == "Fists" then return nil end
	return d or player:GetAttribute("MeleeWeapon")
end

local function sound(id, vol, speed, from, len)
	local s = Instance.new("Sound")
	s.SoundId, s.Volume, s.PlaybackSpeed = "rbxassetid://" .. id, vol, speed or 1
	if from then s.TimePosition = from end
	s.Parent = SoundService
	s:Play()
	Debris:AddItem(s, len or 3)
end

-- GHOST: the colour drains out of the world while nothing can see you
local grade
local function ghostLook(on)
	if on and not grade then
		grade = Instance.new("ColorCorrectionEffect")
		grade.Name = "GhostGrade"
		grade.Parent = Lighting
		TweenService:Create(grade, TweenInfo.new(0.35), { Saturation = -0.7, Contrast = 0.12, TintColor = Color3.fromRGB(206, 218, 226) }):Play()
	elseif not on and grade then
		local g = grade
		grade = nil
		TweenService:Create(g, TweenInfo.new(0.6), { Saturation = 0, Contrast = 0, TintColor = Color3.new(1, 1, 1) }):Play()
		Debris:AddItem(g, 0.7)
	end
end

local askedAt = 0
local function use()
	local id = inHand()
	local ab = id and Abilities[id]
	if not ab or _G.MENU_OPEN == true or _G.INVENTORY_OPEN == true or _G.OVERLAY_OPEN == true then return end
	local now = workspace:GetServerTimeNow()
	if now < (player:GetAttribute("AbilityReady_" .. id) or 0) or os.clock() - askedAt < 0.3 then return end
	if player:GetAttribute("InGame") ~= true and player:GetAttribute("InRing") ~= true and (ab.melee or player:GetAttribute("InRange") ~= true) then return end
	askedAt = os.clock()
	local dir
	if ab.id == "Flash" then
		dir = _G.TLN_FlashDrawLocal and _G.TLN_FlashDrawLocal(ab)
		if not dir then return end
	end
	remote:FireServer(id, dir)
end
card.Activated:Connect(use)
UserInputService.InputBegan:Connect(function(input, gp)
	if gp then return end
	if Keybinds.is(input, "Ability") then use() end
end)

remote.OnClientEvent:Connect(function(who, id)
	local ab = Abilities[id]
	if who ~= player or not ab then return end
	if ab.id == "Ghost" then
		sound(9120742716, 0.35, 0.55)
	elseif ab.id == "Storm" then
		sound(9114253451, 0.6, 1.1)
		if _G.TriggerCameraShake then _G.TriggerCameraShake(0.5, 0.35) end
	end
end)

local shownFor, seen, lineUntil = nil, {}, 0
RunService.Heartbeat:Connect(function()
	local id = inHand()
	local ab = id and Abilities[id]
	local now = workspace:GetServerTimeNow()
	ghostLook((player:GetAttribute("GhostUntil") or 0) > now)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local on = ab ~= nil and hum ~= nil and hum.Health > 0 and hum.SeatPart == nil and char:GetAttribute("Downed") ~= true
		and _G.MENU_OPEN ~= true and _G.INVENTORY_OPEN ~= true and _G.OVERLAY_OPEN ~= true
		and (player:GetAttribute("InGame") == true or player:GetAttribute("InRing") == true or (player:GetAttribute("InRange") == true and not ab.melee))
	card.Visible = on
	if not on then shownFor = nil return end
	if shownFor ~= id then
		shownFor = id
		seen[id] = (seen[id] or 0) + 1
		lineUntil = seen[id] <= 3 and os.clock() + 6 or 0 -- what it does, the first few times you pull it out
	end
	line.Text = ab.line
	line.Visible = os.clock() < lineUntil
	local readyAt = player:GetAttribute("AbilityReady_" .. id) or 0
	local left = readyAt - now
	local running = left - (ab.cooldown - ab.time)
	if left > 0 and running > 0 then
		name.Text, name.TextColor3 = ab.name, C.BONE
		fill.Size, fill.BackgroundColor3 = UDim2.fromScale(math.clamp(running / ab.time, 0, 1), 1), C.RED
	elseif left > 0 then
		name.Text, name.TextColor3 = ("%s  %d"):format(ab.name, math.ceil(left)), C.DIM
		fill.Size, fill.BackgroundColor3 = UDim2.fromScale(math.clamp(1 - left / (ab.cooldown - ab.time), 0, 1), 1), C.DIM
	else
		name.Text, name.TextColor3 = ab.name, C.AMBER
		fill.Size, fill.BackgroundColor3 = UDim2.fromScale(1, 1), C.AMBER
	end
	bar.Position = UDim2.new(1, -(cap.Size.X.Offset + 14), 0, 37)
	name.Size = UDim2.new(1, -(cap.Size.X.Offset + 14), 0, 32)
end)
