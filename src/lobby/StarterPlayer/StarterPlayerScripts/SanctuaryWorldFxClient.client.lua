-- SanctuaryWorldFxClient (LocalScript, StarterPlayerScripts)
-- Lobby-only 3D world celebrations (ZERO Neon!) for:
--   * "gachaRare": golden/crimson/prismatic rising shrine sparks + warm aura burst around lucky unboxers
--   * "tradeSealed": dual golden/emerald ofuda particle bursts & spirit arc linking both traders

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService      = game:GetService("TweenService")
local SoundService      = game:GetService("SoundService")

local HG = ReplicatedStorage:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local PlaceConfig = require(Modules:WaitForChild("PlaceConfig"))
if not PlaceConfig.isLobby() then return end

local Remotes = HG:WaitForChild("Remotes")
local fxEv = Remotes:WaitForChild("SanctuaryWorldFx", 30)
if not fxEv then return end

local SFX = {
	mythic = "rbxassetid://103508770843406",
	covert = "rbxassetid://84298568395471",
	pact   = "rbxassetid://110634996543457",
}

local function playSpatialSound(parentPart, soundId, vol)
	if not parentPart then return end
	local s = Instance.new("Sound")
	s.SoundId = soundId
	s.Volume = vol or 0.45
	s.RollOffMaxDistance = 75
	s.RollOffMinDistance = 10
	s.Parent = parentPart
	s:Play()
	s.Ended:Once(function() if s.Parent then s:Destroy() end end)
	task.delay(6.5, function() if s.Parent then s:Destroy() end end)
end

local function spawnGachaBurst(targetPlayer, data)
	local char = targetPlayer and targetPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return end

	local cTbl = type(data.color) == "table" and data.color or { 1, 0.84, 0.25 }
	local col = Color3.new(cTbl[1] or 1, cTbl[2] or 0.84, cTbl[3] or 0.25)
	local isMythic = (data.rarity == "Mythic" or data.rarity == "Unknown")

	local anchor = Instance.new("Part")
	anchor.Name = "GachaWorldFx"
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Transparency = 1
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Anchored = true
	anchor.CFrame = root.CFrame
	anchor.Parent = workspace

	local light = Instance.new("PointLight")
	light.Color = col
	light.Brightness = isMythic and 3.4 or 2.4
	light.Range = isMythic and 24 or 16
	light.Parent = anchor

	local sparks = Instance.new("ParticleEmitter")
	sparks.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.25, col),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 212, 72)),
	})
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.5, 0.22),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.75, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	sparks.LightEmission = 0.85
	sparks.Lifetime = NumberRange.new(1.1, 2.2)
	sparks.Speed = NumberRange.new(7, 16)
	sparks.SpreadAngle = Vector2.new(65, 65)
	sparks.Acceleration = Vector3.new(0, 5, 0)
	sparks.Drag = 2.2
	sparks.Rate = 0
	sparks.Parent = anchor
	sparks:Emit(isMythic and 75 or 42)

	-- Floating soft banner above lucky player's head
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(280, 44)
	bb.StudsOffset = Vector3.new(0, 4.4, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 85
	bb.Parent = anchor
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
	lbl.TextScaled = true
	lbl.TextColor3 = col
	lbl.TextStrokeTransparency = 0.2
	lbl.Text = "\u{2605} " .. tostring(data.itemName or "RARE RELIC"):upper() .. " \u{2605}"
	lbl.Parent = bb

	if targetPlayer ~= Players.LocalPlayer then
		playSpatialSound(anchor, isMythic and SFX.mythic or SFX.covert, 0.4)
	end

	TweenService:Create(light, TweenInfo.new(2.4, Enum.EasingStyle.Quad), { Brightness = 0, Range = 4 }):Play()
	task.delay(2.2, function()
		if lbl.Parent then
			TweenService:Create(lbl, TweenInfo.new(0.8), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
	task.delay(3.4, function() if anchor.Parent then anchor:Destroy() end end)
end

local function spawnTradeSealedFx(data)
	local pA = data.userA and Players:GetPlayerByUserId(data.userA)
	local pB = data.userB and Players:GetPlayerByUserId(data.userB)
	local rootA = pA and pA.Character and pA.Character:FindFirstChild("HumanoidRootPart")
	local rootB = pB and pB.Character and pB.Character:FindFirstChild("HumanoidRootPart")
	if not rootA and not rootB then return end

	local cleanup = {}
	local attA, attB = nil, nil
	local function makeBurst(root, col)
		if not root then return nil end
		local holder = Instance.new("Part")
		holder.Name = "TradeSealedFx"
		holder.Size = Vector3.new(0.2, 0.2, 0.2)
		holder.Transparency = 1
		holder.CanCollide = false
		holder.CanQuery = false
		holder.Anchored = true
		holder.CFrame = root.CFrame
		holder.Parent = workspace
		table.insert(cleanup, holder)

		local att = Instance.new("Attachment")
		att.Position = Vector3.new(0, 1.2, 0)
		att.Parent = holder

		local lt = Instance.new("PointLight")
		lt.Color = col
		lt.Brightness = 2.4
		lt.Range = 16
		lt.Parent = holder
		TweenService:Create(lt, TweenInfo.new(2.0), { Brightness = 0 }):Play()

		local pe = Instance.new("ParticleEmitter")
		pe.Color = ColorSequence.new(col, Color3.fromRGB(255, 224, 110))
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.28), NumberSequenceKeypoint.new(1, 0) })
		pe.LightEmission = 0.8
		pe.Lifetime = NumberRange.new(0.9, 1.7)
		pe.Speed = NumberRange.new(5, 11)
		pe.SpreadAngle = Vector2.new(80, 80)
		pe.Acceleration = Vector3.new(0, 6, 0)
		pe.Rate = 0
		pe.Parent = holder
		pe:Emit(38)
		return att, holder
	end

	local hA
	attA, hA = makeBurst(rootA, Color3.fromRGB(255, 212, 72))
	attB = makeBurst(rootB, Color3.fromRGB(110, 232, 168))

	if attA and attB and (rootA.Position - rootB.Position).Magnitude < 120 then
		local beam = Instance.new("Beam")
		beam.Attachment0 = attA
		beam.Attachment1 = attB
		beam.CurveSize0 = 4
		beam.CurveSize1 = -4
		beam.Width0 = 0.55
		beam.Width1 = 0.55
		beam.LightEmission = 0.85
		beam.Color = ColorSequence.new(Color3.fromRGB(255, 212, 72), Color3.fromRGB(110, 232, 168))
		beam.Transparency = NumberSequence.new(0.15)
		beam.Parent = hA
		task.delay(1.2, function()
			if beam.Parent then beam:Destroy() end
		end)
	end

	if hA and pA ~= Players.LocalPlayer and pB ~= Players.LocalPlayer then
		playSpatialSound(hA, SFX.pact, 0.35)
	end

	task.delay(2.8, function()
		for _, inst in ipairs(cleanup) do
			if inst and inst.Parent then inst:Destroy() end
		end
	end)
end

fxEv.OnClientEvent:Connect(function(kind, data)
	data = data or {}
	if kind == "gachaRare" then
		local plr = data.userId and Players:GetPlayerByUserId(data.userId)
		if plr then spawnGachaBurst(plr, data) end
	elseif kind == "tradeSealed" then
		spawnTradeSealedFx(data)
	end
end)
