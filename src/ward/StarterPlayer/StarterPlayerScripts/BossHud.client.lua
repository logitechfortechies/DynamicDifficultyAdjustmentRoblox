-- BossHud (client, Shimokawa Ward)
local Keybinds = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Keybinds")) -- Settings > CONTROLS
-- Stark Resident Evil monochrome/crimson boss HP bar, telegraph alerts & screen-shake feedback.
local Players      = game:GetService("Players")
local RS           = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local remotes = RS:WaitForChild("HorrorGame"):WaitForChild("Remotes")
local bossRem = remotes:WaitForChild("BossEvent", 20)
if not bossRem then return end

local gui = Instance.new("ScreenGui")
gui.Name = "BossHudGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 42
gui.Enabled = false
gui.Parent = pg

-- Top-center stark RE boss health frame (clear of both top RAID timer and bottom SpellHud)
local barWrap = Instance.new("Frame")
barWrap.AnchorPoint = Vector2.new(0.5, 0)
barWrap.Position = UDim2.new(0.5, 0, 0, 110)
barWrap.Size = UDim2.fromOffset(520, 56)
barWrap.BackgroundColor3 = Color3.fromRGB(8, 8, 10)
barWrap.BackgroundTransparency = 0.14
barWrap.BorderColor3 = Color3.fromRGB(54, 54, 62)
barWrap.BorderSizePixel = 1
barWrap.Parent = gui

local nameLbl = Instance.new("TextLabel")
nameLbl.Size = UDim2.new(0.7, 0, 0, 18)
nameLbl.Position = UDim2.fromOffset(12, 6)
nameLbl.BackgroundTransparency = 1
nameLbl.Font = Enum.Font.GothamBold
nameLbl.TextSize = 13
nameLbl.TextColor3 = Color3.fromRGB(238, 234, 232)
nameLbl.TextXAlignment = Enum.TextXAlignment.Left
nameLbl.Text = "KUROGANE NO ONI"
nameLbl.Parent = barWrap

local subLbl = Instance.new("TextLabel")
subLbl.Size = UDim2.new(0.3, -12, 0, 18)
subLbl.Position = UDim2.new(0.7, 0, 0, 6)
subLbl.BackgroundTransparency = 1
subLbl.Font = Enum.Font.Code
subLbl.TextSize = 11
subLbl.TextColor3 = Color3.fromRGB(210, 62, 54)
subLbl.TextXAlignment = Enum.TextXAlignment.Right
subLbl.Text = "PHASE I"
subLbl.Parent = barWrap

local track = Instance.new("Frame")
track.Size = UDim2.new(1, -24, 0, 10)
track.Position = UDim2.fromOffset(12, 28)
track.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
track.BorderColor3 = Color3.fromRGB(48, 48, 56)
track.BorderSizePixel = 1
track.Parent = track.Parent or barWrap

local fill = Instance.new("Frame")
fill.Size = UDim2.fromScale(1, 1)
fill.BackgroundColor3 = Color3.fromRGB(194, 34, 28)
fill.BorderSizePixel = 0
fill.Parent = track

local hpLbl = Instance.new("TextLabel")
hpLbl.Size = UDim2.new(1, -24, 0, 12)
hpLbl.Position = UDim2.fromOffset(12, 41)
hpLbl.BackgroundTransparency = 1
hpLbl.Font = Enum.Font.Code
hpLbl.TextSize = 10
hpLbl.TextColor3 = Color3.fromRGB(145, 145, 152)
hpLbl.TextXAlignment = Enum.TextXAlignment.Right
hpLbl.Text = "2600 / 2600"
hpLbl.Parent = barWrap

-- Urgent Telegraph Banner directly below boss bar
local teleLbl = Instance.new("TextLabel")
teleLbl.AnchorPoint = Vector2.new(0.5, 0)
teleLbl.Position = UDim2.new(0.5, 0, 0, 174)
teleLbl.Size = UDim2.fromOffset(420, 26)
teleLbl.BackgroundColor3 = Color3.fromRGB(14, 8, 8)
teleLbl.BackgroundTransparency = 0.12
teleLbl.BorderColor3 = Color3.fromRGB(210, 42, 34)
teleLbl.BorderSizePixel = 1
teleLbl.Font = Enum.Font.Code
teleLbl.TextSize = 12
teleLbl.TextColor3 = Color3.fromRGB(255, 224, 218)
teleLbl.Text = ""
teleLbl.Visible = false
teleLbl.Parent = gui

local activeTheme = {
	p1 = Color3.fromRGB(184, 32, 26),
	p2 = Color3.fromRGB(232, 44, 32),
	sub = Color3.fromRGB(210, 62, 54),
	phaseText = "PHASE II — KEGARE UNLEASHED!",
}

local function applyTheme(themeKey)
	if themeKey == "Tengu" then
		activeTheme = {
			p1 = Color3.fromRGB(48, 178, 226),
			p2 = Color3.fromRGB(115, 232, 255),
			sub = Color3.fromRGB(110, 228, 255),
			phaseText = "PHASE II — TEMPEST OF YOMI UNLEASHED!",
		}
	else
		activeTheme = {
			p1 = Color3.fromRGB(184, 32, 26),
			p2 = Color3.fromRGB(232, 44, 32),
			sub = Color3.fromRGB(210, 62, 54),
			phaseText = "PHASE II — KEGARE UNLEASHED!",
		}
	end
	subLbl.TextColor3 = activeTheme.sub
end

local function updateHP(hp, maxHp, phase)
	local frac = math.clamp(hp / math.max(1, maxHp), 0, 1)
	TweenService:Create(fill, TweenInfo.new(0.18, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(frac, 1) }):Play()
	hpLbl.Text = string.format("%d / %d", math.ceil(hp), math.ceil(maxHp))
	subLbl.Text = (phase == 2) and "PHASE II · ENRAGED" or "PHASE I"
	fill.BackgroundColor3 = (phase == 2) and activeTheme.p2 or activeTheme.p1
end

bossRem.OnClientEvent:Connect(function(action, data)
	data = data or {}
	if action == "Spawn" then
		_G.BOSS_ACTIVE = true
		applyTheme(data.bossId)
		nameLbl.Text = (data.name or "KUROGANE NO ONI") .. "  —  " .. (data.title or "RAID BOSS")
		updateHP(data.hp or 2600, data.maxHp or 2600, data.phase or 1)
		gui.Enabled = true
		if _G.TriggerCameraShake then pcall(_G.TriggerCameraShake, 0.85, 0.9) end
	elseif action == "Health" then
		_G.BOSS_ACTIVE = true
		gui.Enabled = true
		updateHP(data.hp or 0, data.maxHp or 2600, data.phase or 1)
	elseif action == "Phase" then
		if data.bossId then applyTheme(data.bossId) end
		updateHP(data.hp or 1, data.maxHp or 2600, 2)
		if _G.TriggerCameraShake then pcall(_G.TriggerCameraShake, 1.1, 1.0) end
		teleLbl.Text = data.text or activeTheme.phaseText
		teleLbl.BorderColor3 = activeTheme.p2
		teleLbl.TextColor3 = Color3.fromRGB(245, 248, 255)
		teleLbl.Visible = true
		task.delay(2.5, function() teleLbl.Visible = false end)
	elseif action == "Telegraph" then
		teleLbl.Text = Keybinds.fmt(data.text or "INCOMING ATTACK!")
		if data.kind == "parry" then
			teleLbl.BorderColor3 = Color3.fromRGB(240, 210, 120)
			teleLbl.TextColor3 = Color3.fromRGB(255, 240, 190)
		elseif data.kind == "lightning" or data.kind == "gale" then
			teleLbl.BorderColor3 = Color3.fromRGB(92, 228, 255)
			teleLbl.TextColor3 = Color3.fromRGB(215, 248, 255)
		else
			teleLbl.BorderColor3 = Color3.fromRGB(225, 42, 34)
			teleLbl.TextColor3 = Color3.fromRGB(255, 210, 204)
		end
		teleLbl.Visible = true
		task.delay((data.duration or 0.8) + 0.15, function() teleLbl.Visible = false end)
	elseif action == "Parried" then
		teleLbl.Text = "PARRY STAGGER! (" .. tostring(data.by or "SURVIVOR") .. ")"
		teleLbl.BorderColor3 = Color3.fromRGB(220, 220, 225)
		teleLbl.TextColor3 = Color3.fromRGB(245, 245, 248)
		teleLbl.Visible = true
		task.delay(2.0, function() teleLbl.Visible = false end)
	elseif action == "Impact" then
		if _G.TriggerCameraShake then pcall(_G.TriggerCameraShake, 0.7, 0.45) end
	elseif action == "Defeated" then
		_G.BOSS_ACTIVE = false
		updateHP(0, 1, 2)
		local yenStr = tostring(data.yen or 3500)
		teleLbl.Text = (data.name or "RAID BOSS") .. " VANQUISHED  ·  +¥" .. yenStr
		teleLbl.BorderColor3 = Color3.fromRGB(220, 220, 225)
		teleLbl.TextColor3 = Color3.fromRGB(240, 240, 245)
		teleLbl.Visible = true
		if _G.TriggerCameraShake then pcall(_G.TriggerCameraShake, 0.9, 0.8) end
		task.delay(4.0, function()
			teleLbl.Visible = false
			gui.Enabled = false
		end)
	end
end)
