-- CombatFeedback (client)
-- The "juice" layer the other zombie games have and we didn't:
--   * hit marker at the crosshair (white = hit, amber = crit, red = kill) with a tick
--   * floating damage numbers at the hit point, a combo count and a flash on what you hit: OFF unless the player
--     turns on Settings > ON SCREEN > Damage numbers (Dec 23 2026: bodies and sounds say it now)
--   * HORDE REPELLED report card when a horde breaks (ZombieRoundDirector -> HordeReport)
-- Reads HorrorGame.Remotes.HitConfirm (WeaponServer, shooter only) and HordeReport.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Remotes")
local hitConfirm = remotes:WaitForChild("HitConfirm", 30)
local hordeReport = remotes:WaitForChild("HordeReport", 30)

local OSWALD = "rbxasset://fonts/families/Oswald.json"
local C = {
	HIT = Color3.fromRGB(240, 236, 226),
	CRIT = Color3.fromRGB(240, 180, 60),
	KILL = Color3.fromRGB(225, 45, 35),
	BONE = Color3.fromRGB(230, 222, 206),
	DIM = Color3.fromRGB(170, 162, 150),
}

local gui = Instance.new("ScreenGui")
gui.Name = "CombatFeedback"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = 7
gui.Parent = pg

-- Hit marker ---------------------------------------------------------------
local marker = Instance.new("Frame")
marker.AnchorPoint = Vector2.new(0.5, 0.5); marker.Position = UDim2.fromScale(0.5, 0.5)
marker.Size = UDim2.fromOffset(28, 28); marker.BackgroundTransparency = 1; marker.Parent = gui
local ticks = {}
for i, rot in ipairs({ 45, -45, 45, -45 }) do
	local t = Instance.new("Frame")
	t.AnchorPoint = Vector2.new(0.5, 0.5); t.Size = UDim2.fromOffset(9, 2); t.BorderSizePixel = 0
	t.BackgroundColor3 = C.HIT; t.BackgroundTransparency = 1; t.Rotation = rot
	local dx = (i == 1 or i == 3) and -1 or 1
	local dy = (i <= 2) and -1 or 1
	t.Position = UDim2.new(0.5, dx * 8, 0.5, dy * 8); t.Parent = marker
	ticks[i] = t
end

local tick = Instance.new("Sound")
tick.Name = "HitTick"; tick.SoundId = "rbxasset://sounds/electronicpingshort.wav"; tick.Volume = 0.2; tick.Parent = SoundService

local markerToken = 0
local function flashMarker(kind)
	markerToken += 1
	local my = markerToken
	local color = kind == "kill" and C.KILL or kind == "crit" and C.CRIT or C.HIT
	local size = kind == "kill" and 40 or kind == "crit" and 34 or 28
	marker.Size = UDim2.fromOffset(size, size)
	for _, t in ipairs(ticks) do
		t.BackgroundColor3 = color; t.BackgroundTransparency = kind == "hit" and 0.35 or 0.1
		t.Size = UDim2.fromOffset(kind == "kill" and 12 or 9, 2)
	end
	tick.PlaybackSpeed = kind == "kill" and 0.8 or kind == "crit" and 1.35 or 1.1
	tick.Volume = kind == "kill" and 0.3 or 0.14
	tick:Play()
	task.delay(kind == "kill" and 0.28 or 0.12, function()
		if markerToken ~= my then return end
		local ti = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		for _, t in ipairs(ticks) do TweenService:Create(t, ti, { BackgroundTransparency = 1 }):Play() end
	end)
end

-- Damage numbers -----------------------------------------------------------
local numbersFolder = Instance.new("Folder")
numbersFolder.Name = "DamageNumbers"; numbersFolder.Parent = workspace.CurrentCamera

local function damageNumber(pos, amount, kind)
	if typeof(pos) ~= "Vector3" then return end
	local part = Instance.new("Part")
	part.Anchored = true; part.CanCollide = false; part.CanQuery = false; part.CanTouch = false
	part.Transparency = 1; part.Size = Vector3.new(0.1, 0.1, 0.1)
	part.CFrame = CFrame.new(pos + Vector3.new(math.random(-6, 6) * 0.1, 0.6, math.random(-6, 6) * 0.1))
	part.Parent = numbersFolder
	local bb = Instance.new("BillboardGui")
	bb.AlwaysOnTop = true; bb.LightInfluence = 0; bb.MaxDistance = 140
	bb.Size = UDim2.fromOffset(120, 40); bb.StudsOffset = Vector3.new(0, 0, 0); bb.Parent = part
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1); lbl.BackgroundTransparency = 1
	lbl.FontFace = Font.new(OSWALD, kind == "hit" and Enum.FontWeight.Medium or Enum.FontWeight.Bold)
	lbl.TextSize = kind == "kill" and 30 or kind == "crit" and 26 or 20
	lbl.TextColor3 = kind == "kill" and C.KILL or kind == "crit" and C.CRIT or C.HIT
	lbl.TextStrokeTransparency = 0.35; lbl.TextStrokeColor3 = Color3.new(0, 0, 0)
	lbl.Text = kind == "kill" and ("KILL  " .. tostring(amount)) or tostring(amount)
	lbl.Parent = bb
	local life = kind == "kill" and 1.0 or 0.75
	TweenService:Create(bb, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { StudsOffset = Vector3.new(0, 2.4, 0) }):Play()
	TweenService:Create(lbl, TweenInfo.new(life * 0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, life * 0.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(part, life + 0.1)
end

-- Melee: a white flash on what you hit, and a combo counter -------------------
local function flashModel(model, strong)
	if typeof(model) ~= "Instance" or not model.Parent then return end
	local h = Instance.new("Highlight")
	h.FillColor = Color3.fromRGB(255, 250, 240); h.OutlineTransparency = 1
	h.FillTransparency = strong and 0.15 or 0.4
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Adornee = model; h.Parent = model
	TweenService:Create(h, TweenInfo.new(strong and 0.22 or 0.12), { FillTransparency = 1 }):Play()
	Debris:AddItem(h, 0.3)
end

local comboFrame = Instance.new("Frame")
comboFrame.AnchorPoint = Vector2.new(0.5, 0.5); comboFrame.Position = UDim2.new(0.5, 230, 0.56, 0)
comboFrame.Size = UDim2.fromOffset(160, 90); comboFrame.BackgroundTransparency = 1; comboFrame.Parent = gui
local comboScale = Instance.new("UIScale"); comboScale.Parent = comboFrame
local comboNum = Instance.new("TextLabel")
comboNum.Size = UDim2.new(1, 0, 0, 56); comboNum.BackgroundTransparency = 1; comboNum.TextScaled = true
comboNum.FontFace = Font.new(OSWALD, Enum.FontWeight.Bold); comboNum.TextColor3 = C.BONE
comboNum.TextStrokeTransparency = 0.25; comboNum.TextTransparency = 1; comboNum.TextStrokeTransparency = 1; comboNum.Parent = comboFrame
local comboWord = Instance.new("TextLabel")
comboWord.Position = UDim2.fromOffset(0, 54); comboWord.Size = UDim2.new(1, 0, 0, 22); comboWord.BackgroundTransparency = 1
comboWord.TextScaled = true; comboWord.FontFace = Font.new(OSWALD, Enum.FontWeight.Medium); comboWord.TextColor3 = C.CRIT
comboWord.TextStrokeTransparency = 1; comboWord.TextTransparency = 1; comboWord.Text = "COMBO"; comboWord.Parent = comboFrame

local combo, comboLast, comboToken = 0, 0, 0
local COMBO_GAP = 1.6
local function comboHit(info)
	local now = os.clock()
	combo = (now - comboLast <= COMBO_GAP) and combo + 1 or 1
	comboLast = now
	comboToken += 1
	local my = comboToken
	if combo >= 2 or info.finisher or info.kill then
		comboNum.Text = "x" .. combo
		comboWord.Text = info.kill and "K.O." or (info.finisher and "KNOCKDOWN" or "COMBO")
		comboWord.TextColor3 = info.kill and C.KILL or (info.finisher and C.CRIT or C.DIM)
		comboNum.TextColor3 = combo >= 8 and C.CRIT or C.BONE
		comboNum.TextTransparency, comboNum.TextStrokeTransparency = 0, 0.25
		comboWord.TextTransparency, comboWord.TextStrokeTransparency = 0, 0.4
		comboScale.Scale = (info.finisher or info.kill) and 1.5 or 1.22
		TweenService:Create(comboScale, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
	task.delay(COMBO_GAP, function()
		if my ~= comboToken then return end
		local out = TweenInfo.new(0.35)
		TweenService:Create(comboNum, out, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		TweenService:Create(comboWord, out, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end)
end

if hitConfirm then
	hitConfirm.OnClientEvent:Connect(function(info)
		if type(info) ~= "table" then return end
		local kind = info.kill and "kill" or info.crit and "crit" or "hit"
		local numbers = _G.TLN_SETTINGS ~= nil and _G.TLN_SETTINGS.HitNumbers == true
		-- a small tick for a gun hit you may not see land; fists and blades speak for themselves
		if (not info.extra or info.kill) and (numbers or not info.melee or info.kill) then flashMarker(kind) end
		if not numbers then return end
		damageNumber(info.position, info.damage, kind)
		if info.melee then
			flashModel(info.model, info.finisher or info.kill)
			comboHit(info)
		end
	end)
end

-- Horde report card --------------------------------------------------------
local card = Instance.new("Frame")
card.AnchorPoint = Vector2.new(0.5, 0.5); card.Position = UDim2.fromScale(0.5, 0.3)
card.Size = UDim2.fromOffset(560, 120); card.BackgroundTransparency = 1; card.Visible = false; card.Parent = gui
local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0, 56); title.BackgroundTransparency = 1; title.TextScaled = true
title.FontFace = Font.new(OSWALD, Enum.FontWeight.Bold); title.TextColor3 = C.BONE
title.TextStrokeTransparency = 0.3; title.Text = "HORDE REPELLED"; title.Parent = card
local line = Instance.new("Frame")
line.AnchorPoint = Vector2.new(0.5, 0); line.Position = UDim2.new(0.5, 0, 0, 60); line.Size = UDim2.new(0.6, 0, 0, 2)
line.BorderSizePixel = 0; line.BackgroundColor3 = C.CRIT; line.Parent = card
local detail = Instance.new("TextLabel")
detail.Position = UDim2.new(0, 0, 0, 66); detail.Size = UDim2.new(1, 0, 0, 26); detail.BackgroundTransparency = 1; detail.TextScaled = true
detail.FontFace = Font.new(OSWALD, Enum.FontWeight.Medium); detail.TextColor3 = C.DIM; detail.TextStrokeTransparency = 0.5; detail.Parent = card
local bonusLbl = Instance.new("TextLabel")
bonusLbl.Position = UDim2.new(0, 0, 0, 92); bonusLbl.Size = UDim2.new(1, 0, 0, 28); bonusLbl.BackgroundTransparency = 1; bonusLbl.TextScaled = true
bonusLbl.FontFace = Font.new(OSWALD, Enum.FontWeight.Bold); bonusLbl.TextColor3 = C.CRIT; bonusLbl.TextStrokeTransparency = 0.4; bonusLbl.Parent = card

local cardToken = 0
local function showCard(r)
	cardToken += 1
	local my = cardToken
	title.Text = ("HORDE REPELLED  \u{2014}  ROUND %d"):format(tonumber(r.round) or 0)
	detail.Text = ("YOU  %d KILLS     SQUAD  %d     WARD PRESSURE  %d"):format(tonumber(r.kills) or 0, tonumber(r.squadKills) or 0, tonumber(r.pressure) or 1)
	bonusLbl.Text = ("+ \u{00A5} %s   SURVIVAL BONUS"):format(tostring(tonumber(r.bonus) or 0))
	card.Visible = true
	for _, l in ipairs({ title, detail, bonusLbl }) do l.TextTransparency = 1; l.TextStrokeTransparency = 1 end
	line.Size = UDim2.new(0, 0, 0, 2)
	local ti = TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(title, ti, { TextTransparency = 0, TextStrokeTransparency = 0.3 }):Play()
	TweenService:Create(line, TweenInfo.new(0.6, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = UDim2.new(0.6, 0, 0, 2) }):Play()
	task.delay(0.25, function()
		if cardToken ~= my then return end
		TweenService:Create(detail, ti, { TextTransparency = 0, TextStrokeTransparency = 0.5 }):Play()
	end)
	task.delay(0.5, function()
		if cardToken ~= my then return end
		TweenService:Create(bonusLbl, ti, { TextTransparency = 0, TextStrokeTransparency = 0.4 }):Play()
	end)
	tick.PlaybackSpeed = 0.6; tick.Volume = 0.5; tick:Play()
	task.delay(5, function()
		if cardToken ~= my then return end
		local out = TweenInfo.new(0.8)
		for _, l in ipairs({ title, detail, bonusLbl }) do TweenService:Create(l, out, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play() end
		TweenService:Create(line, out, { Size = UDim2.new(0, 0, 0, 2) }):Play()
		task.delay(0.85, function() if cardToken == my then card.Visible = false end end)
	end)
end

if hordeReport then
	hordeReport.OnClientEvent:Connect(function(r)
		if type(r) == "table" then showCard(r) end
	end)
end
