-- LootboxUI (client, ReplicatedStorage.HorrorGame.Modules)
-- Next-gen CS2-style Reliquary Case Opening UI:
--   * Interactive 3D PBR Reliquary Chest showcase + full-screen 3D hinged unboxing cinematic
--   * Upgraded CS2 suspense reel with lacquer-brass ticks, needle sparks & near-miss heartbeat
--   * x3 MULTI-UNSEAL batch roll with dramatic 3-card flip showcase & batch dupe sell
--   * Sunburst rays, celebration particle fireworks, screen-shake, hot-pity badge & 3D Inspector

local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService      = game:GetService("SoundService")
local UserInputService  = game:GetService("UserInputService")

local player = Players.LocalPlayer
local HG     = ReplicatedStorage:WaitForChild("HorrorGame")
local Mods   = HG:WaitForChild("Modules")
local Remotes = HG:WaitForChild("Remotes")

local MenuKit         = require(Mods:WaitForChild("MenuKit"))
local WardInfo        = require(Mods:WaitForChild("WardInfo"))
local CosmeticCatalog = require(Mods:WaitForChild("CosmeticCatalog"))
local LootboxCatalog  = require(Mods:WaitForChild("LootboxCatalog"))
local SpellData       = require(Mods:WaitForChild("SpellData"))
local WeaponViewport  = require(Mods:WaitForChild("WeaponSkinViewport"))
local SpellViewport   = require(Mods:WaitForChild("SpellDemoViewport"))

local C = table.clone(MenuKit.C)
C.AMBER = Color3.fromRGB(192, 44, 40)
local GOLD = Color3.fromRGB(206, 174, 116)
local frame, text, new, tween = MenuKit.frame, MenuKit.text, MenuKit.new, MenuKit.tween
local OSW, GOT = MenuKit.oswald, MenuKit.gotham
local SYM = WardInfo.Currency.symbol
local fmtYen = WardInfo.formatYen

local GACHA_SFX = {
	tick      = "rbxassetid://86547422221098",
	rattle    = "rbxassetid://116799425334409",
	sealBreak = "rbxassetid://114663340954004",
	rare      = "rbxassetid://104499221170407",
	covert    = "rbxassetid://84298568395471",
	mythic    = "rbxassetid://103508770843406",
	heartbeat = "rbxassetid://80696937241778",
}

local function playSfx(id, vol, speed, life)
	if not id or id == "" then return nil end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = vol or 0.45
	s.PlaybackSpeed = speed or 1
	local grp = SoundService:FindFirstChild("TLN_Master")
	if grp and grp:IsA("SoundGroup") then s.SoundGroup = grp end
	s.Parent = SoundService
	s:Play()
	s.Ended:Once(function() if s.Parent then s:Destroy() end end)
	task.delay(life or 6.5, function() if s.Parent then s:Destroy() end end)
	return s
end

local function rarityFanfare(rarityKey)
	if rarityKey == "Mythic" or rarityKey == "Unknown" then
		playSfx(GACHA_SFX.mythic, 0.78, 1.0, 7.5)
	elseif rarityKey == "Covert" then
		playSfx(GACHA_SFX.covert, 0.68, 1.0, 6.5)
	elseif rarityKey == "Classified" then
		playSfx(GACHA_SFX.rare, 0.62, 1.08, 5.5)
	else
		playSfx(GACHA_SFX.rare, 0.48, 0.96, 5.0)
	end
end

local function track(s)
	local out = {}
	for _, cp in utf8.codes(s) do table.insert(out, utf8.char(cp)) end
	return table.concat(out, "\u{2009}")
end

-- Build a clean, zero-Neon articulated 3D PBR Reliquary Chest rig inside a ViewportFrame
local function createChestRig(parentVP, caseId)
	local assets = HG:FindFirstChild("LootboxAssets")
	local tpl = assets and (assets:FindFirstChild(caseId) or assets:FindFirstChild("ShimokawaCase"))
	if not tpl then return nil end

	local wm = parentVP:FindFirstChild("ChestWorld")
	if wm then wm:Destroy() end
	wm = Instance.new("WorldModel")
	wm.Name = "ChestWorld"
	wm.Parent = parentVP

	local model = tpl:Clone()
	model.Name = "ChestModel"
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			if d.Material == Enum.Material.Neon then d.Material = Enum.Material.SmoothPlastic end
		end
	end
	model.Parent = wm

	local base = model:FindFirstChild("BoxBase")
	local lid = model:FindFirstChild("BoxLid")
	local clasp = model:FindFirstChild("BoxClasp")
	if not base or not lid then
		wm:Destroy()
		return nil
	end

	local rootCF = CFrame.new(0, 0, 0)
	local baseRel = rootCF:ToObjectSpace(base.CFrame)
	-- Rear hinge of BoxLid along +Z bottom edge (front face is -Z)
	local lidHingeLocal = Vector3.new(
		lid.Position.X,
		lid.Position.Y - lid.Size.Y * 0.5 + 0.02,
		lid.Position.Z + lid.Size.Z * 0.5
	)
	local lidRelToHinge = CFrame.new(lidHingeLocal):ToObjectSpace(lid.CFrame)

	local claspHingeLocal, claspRelToHinge = nil, nil
	if clasp then
		claspHingeLocal = Vector3.new(
			clasp.Position.X,
			clasp.Position.Y + clasp.Size.Y * 0.42,
			clasp.Position.Z
		)
		claspRelToHinge = CFrame.new(claspHingeLocal):ToObjectSpace(clasp.CFrame)
	end

	local rig = { world = wm, model = model, caseId = caseId }
	function rig.pose(chestCF, lidDeg, claspDeg)
		if not model.Parent then return end
		chestCF = chestCF or CFrame.new()
		base.CFrame = chestCF * baseRel
		local wLidHinge = chestCF * CFrame.new(lidHingeLocal)
		lid.CFrame = wLidHinge * CFrame.Angles(math.rad(lidDeg or 0), 0, 0) * lidRelToHinge
		if clasp and claspHingeLocal and claspRelToHinge then
			local wClaspHinge = chestCF * CFrame.new(claspHingeLocal)
			clasp.CFrame = wClaspHinge * CFrame.Angles(math.rad(claspDeg or 0), 0, 0) * claspRelToHinge
		end
	end
	rig.pose(CFrame.new(), 0, 0)
	return rig
end

local M = {}

function M.mount(parentFrame, callbacks)
	callbacks = callbacks or {}
	local say = callbacks.say or function() end
	local onCosmeticUpdate = callbacks.onCosmeticUpdate or function() end

	local lootboxRemote = Remotes:WaitForChild("LootboxRemote", 15)
	local cosmeticRemote = Remotes:WaitForChild("CosmeticRemote", 15)
	local spellEquipRemote = Remotes:WaitForChild("SpellEquip", 15)

	local selCaseId = LootboxCatalog.CASES[1].id
	local spinning = false
	local skipRequested = false
	local fastUnboxOff = false -- true = skip 3D chest intro and go straight to reel
	local cosOwnedByCat = { WeaponSkins = {}, SpellSkins = {} }
	local cosCountsByCat = { WeaponSkins = {}, SpellSkins = {}, SpellScrolls = {} }

	local function getCount(cat, id)
		local tbl = cosCountsByCat[cat]
		return (tbl and tonumber(tbl[id])) or 0
	end
	local function isOwned(cat, id)
		if cat == "SpellUnlocks" then
			local sk = CosmeticCatalog.get("SpellUnlocks", id)
			return sk ~= nil and SpellData.level(player, sk.spell) > 0
		end
		local tbl = cosOwnedByCat[cat or "WeaponSkins"]
		return tbl and tbl[id] == true or false
	end
	local function syncOwned(cosData)
		if type(cosData) ~= "table" then return end
		if type(cosData.owned) == "table" then
			if type(cosData.owned.WeaponSkins) == "table" then cosOwnedByCat.WeaponSkins = cosData.owned.WeaponSkins end
			if type(cosData.owned.SpellSkins) == "table" then cosOwnedByCat.SpellSkins = cosData.owned.SpellSkins end
		end
		if type(cosData.counts) == "table" then
			cosCountsByCat.WeaponSkins = type(cosData.counts.WeaponSkins) == "table" and cosData.counts.WeaponSkins or {}
			cosCountsByCat.SpellSkins = type(cosData.counts.SpellSkins) == "table" and cosData.counts.SpellSkins or {}
			cosCountsByCat.SpellScrolls = type(cosData.counts.SpellScrolls) == "table" and cosData.counts.SpellScrolls or {}
		end
	end

	local function clear(f)
		for _, c in ipairs(f:GetChildren()) do
			if c:IsA("GuiObject") then c:Destroy() end
		end
	end

	local function makeBtn(parent, label, pos, sz, bg, textCol, z)
		local b = new("TextButton", {
			Text = label, AutoButtonColor = false, FontFace = OSW(Enum.FontWeight.Bold), TextSize = 18,
			TextColor3 = textCol or C.BONE, BackgroundColor3 = bg or Color3.fromRGB(47, 47, 48),
			BackgroundTransparency = 0.08, BorderSizePixel = 0, Position = pos, Size = sz, ZIndex = z or 6, Parent = parent,
		})
		local st = MenuKit.stroke(b, C.LINE, 0.55)
		b.MouseEnter:Connect(function() MenuKit.sound(MenuKit.SND.hover, 0.12); st.Transparency = 0.18 end)
		b.MouseLeave:Connect(function() st.Transparency = 0.55 end)
		return b, st
	end

	-- =====================================================================
	-- UI VFX ENGINE: Sparks, Shockwaves, Shake & Floating Toast Popups
	-- =====================================================================
	local vfx = { activeParticles = {} }

	function vfx.shake(guiObj, basePos, mag, dur)
		if not guiObj or not guiObj.Parent then return end
		local t0 = os.clock()
		task.spawn(function()
			while guiObj.Parent do
				local el = os.clock() - t0
				if el >= dur then
					guiObj.Position = basePos
					return
				end
				local decay = 1 - (el / dur)
				local dx = (math.random() * 2 - 1) * mag * decay
				local dy = (math.random() * 2 - 1) * mag * decay
				guiObj.Position = UDim2.new(basePos.X.Scale, basePos.X.Offset + dx, basePos.Y.Scale, basePos.Y.Offset + dy)
				RunService.RenderStepped:Wait()
			end
		end)
	end

	function vfx.ring(parent, cx, cy, col, startSize, endSize, dur, z)
		local r = frame(parent, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(cx, cy),
			Size = UDim2.fromOffset(startSize, startSize),
			BackgroundTransparency = 1,
			ZIndex = z or 24,
		})
		MenuKit.corner(r, UDim.new(1, 0))
		local st = MenuKit.stroke(r, col, 0.08, 3)
		tween(r, dur, { Size = UDim2.fromOffset(endSize, endSize) }, Enum.EasingStyle.Quart)
		tween(st, dur, { Transparency = 1, Thickness = 1 }, Enum.EasingStyle.Quad)
		task.delay(dur + 0.05, function() if r.Parent then r:Destroy() end end)
	end

	function vfx.burst(parent, cx, cy, col, count, spreadX, spreadY, z, gravity)
		gravity = gravity or 480
		for i = 1, count do
			local ang = math.random() * math.pi * 2
			local spd = 0.25 + math.random() * 0.85
			local vx = math.cos(ang) * spreadX * spd
			local vy = math.sin(ang) * spreadY * spd - (gravity * 0.22)
			local sz = math.random(5, 13)
			local useGold = (i % 4 == 0)
			local dot = frame(parent, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(cx, cy),
				Size = UDim2.fromOffset(sz, sz),
				Rotation = math.random(0, 89),
				BackgroundColor3 = useGold and GOLD or col,
				BackgroundTransparency = 0.05,
				ZIndex = z or 24,
			})
			if i % 3 == 0 then MenuKit.corner(dot, UDim.new(1, 0)) end
			table.insert(vfx.activeParticles, {
				obj = dot, x = cx, y = cy, vx = vx, vy = vy,
				rotSpd = (math.random() * 2 - 1) * 320,
				grav = gravity, life = 0, maxLife = 0.55 + math.random() * 0.65,
			})
		end
	end

	function vfx.floatText(parent, x, y, msg, col, z)
		local lbl = text(parent, msg, {
			font = OSW(Enum.FontWeight.Bold), size = 26, color = col or GOLD,
			x = Enum.TextXAlignment.Center, sz = UDim2.fromOffset(260, 34),
			pos = UDim2.fromOffset(x, y), anchor = Vector2.new(0.5, 0.5), z = z or 34,
		})
		tween(lbl, 0.95, { Position = UDim2.fromOffset(x, y - 64), TextTransparency = 1 }, Enum.EasingStyle.Cubic)
		task.delay(1.0, function() if lbl.Parent then lbl:Destroy() end end)
	end

	-- =====================================================================
	-- TOP BAR: CASE SELECTOR + ODDS + HOT PITY + UNSEAL / x3 MULTI (Y = 0..144)
	-- =====================================================================
	local topRow = frame(parentFrame, { Position = UDim2.fromOffset(1132, 0), Size = UDim2.fromOffset(748, 300), BackgroundColor3 = C.INK, BackgroundTransparency = 0.16, ZIndex = 2 })
	MenuKit.stroke(topRow, C.LINE, 0.7)
	frame(topRow, { Size = UDim2.fromOffset(48, 3), BackgroundColor3 = GOLD, ZIndex = 3 })

	local caseCards = {}
	local cardCount = math.max(1, #LootboxCatalog.CASES)
	local cardGap = 10
	local cardW = math.floor((868 - (cardCount - 1) * cardGap) / cardCount)
	for i, cDef in ipairs(LootboxCatalog.CASES) do
		local b = new("TextButton", {
			Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(40, (i - 1) * 104), Size = UDim2.fromOffset(420, 92),
			BackgroundColor3 = C.PANEL, BackgroundTransparency = 0.12, BorderSizePixel = 0, ZIndex = 3, Parent = parentFrame,
		})
		local st = MenuKit.stroke(b, C.BONE, 0.85)
		frame(b, { Name = "Edge", Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = C.AMBER, Visible = false, ZIndex = 4 })
		text(b, cDef.name, { font = OSW(Enum.FontWeight.Bold), size = 22, color = C.BONE, sz = UDim2.fromOffset(380, 28), pos = UDim2.fromOffset(20, 14), z = 4 })
		text(b, cDef.line or cDef.tag, { size = 16, color = C.SOFT, sz = UDim2.fromOffset(280, 22), pos = UDim2.fromOffset(20, 48), z = 4 })
		text(b, SYM .. fmtYen(cDef.price), { font = OSW(Enum.FontWeight.Bold), size = 22, color = GOLD, sz = UDim2.fromOffset(120, 26), pos = UDim2.fromOffset(402, 47), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 4 })
		caseCards[cDef.id] = { btn = b, stroke = st, def = cDef }
	end

	-- Middle: Transparent Drop Odds + Dual Pity + Hot Pity Pulse Badge
	local oddsPanel = frame(topRow, { Position = UDim2.fromOffset(896, 16), Size = UDim2.fromOffset(556, 112), BackgroundColor3 = Color3.fromRGB(14, 14, 15), BackgroundTransparency = 0.2, ZIndex = 3 })
	MenuKit.stroke(oddsPanel, C.LINE, 0.72)
	local oddsTitle = text(oddsPanel, "TRANSPARENT DROP ODDS  \u{00B7}  STACKABLE DUPES", { font = GOT(Enum.FontWeight.Bold), size = 10, color = C.DIM, sz = UDim2.fromOffset(340, 14), pos = UDim2.fromOffset(14, 6), z = 4 })
	local hotPityBadge = frame(oddsPanel, { Position = UDim2.fromOffset(358, 4), Size = UDim2.fromOffset(96, 16), BackgroundColor3 = Color3.fromRGB(82, 42, 12), Visible = false, ZIndex = 5 })
	MenuKit.stroke(hotPityBadge, GOLD, 0.15)
	text(hotPityBadge, "ALMOST THERE", { font = GOT(Enum.FontWeight.Bold), size = 9, color = GOLD, x = Enum.TextXAlignment.Center, sz = UDim2.fromScale(1, 1), z = 6 })
	local openedLabel = text(oddsPanel, "OPENED: 0", { font = GOT(Enum.FontWeight.Bold), size = 10, color = C.DIM, sz = UDim2.fromOffset(100, 14), pos = UDim2.fromOffset(542, 6), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 4 })
	local oddsRow = frame(oddsPanel, { Position = UDim2.fromOffset(14, 22), Size = UDim2.fromOffset(528, 34), BackgroundTransparency = 1, ZIndex = 4 })
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = oddsRow })

	local pityLabel = text(oddsPanel, "WEAPON COVERT PITY: 0 / 20", { font = GOT(Enum.FontWeight.Bold), size = 10, color = Color3.fromRGB(235, 95, 95), sz = UDim2.fromOffset(528, 13), pos = UDim2.fromOffset(14, 60), z = 4 })
	local pityTrack = frame(oddsPanel, { Position = UDim2.fromOffset(14, 75), Size = UDim2.fromOffset(528, 5), BackgroundColor3 = C.FAINT, ZIndex = 4 })
	local pityFill = frame(pityTrack, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(235, 75, 75), ZIndex = 5 })

	local mythicPityLabel = text(oddsPanel, "\u{2605} WEAPON MYTHIC HARD PITY: 0 / 60", { font = GOT(Enum.FontWeight.Bold), size = 10, color = GOLD, sz = UDim2.fromOffset(528, 13), pos = UDim2.fromOffset(14, 84), z = 4 })
	local mythicTrack = frame(oddsPanel, { Position = UDim2.fromOffset(14, 99), Size = UDim2.fromOffset(528, 6), BackgroundColor3 = C.FAINT, ZIndex = 4 })
	local mythicFill = frame(mythicTrack, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GOLD, ZIndex = 5 })

	-- Right CTA cluster: UNSEAL (1x) + x3 MULTI + SKIP / 3D CINEMATIC TOGGLE
	local openBtn, openStroke = makeBtn(topRow, "UNSEAL", UDim2.fromOffset(1466, 18), UDim2.fromOffset(198, 68), Color3.fromRGB(128, 24, 24), C.BONE, 5)
	openBtn.TextSize = 22
	openStroke.Color = GOLD

	local multiBtn, multiStroke = makeBtn(topRow, "\u{00D7}3 MULTI", UDim2.fromOffset(1672, 18), UDim2.fromOffset(152, 68), Color3.fromRGB(46, 46, 47), GOLD, 5)
	multiBtn.TextSize = 18
	multiBtn.TextYAlignment = Enum.TextYAlignment.Top
	new("UIPadding", { PaddingTop = UDim.new(0, 12), Parent = multiBtn })
	multiStroke.Color = GOLD
	local multiCostL = text(multiBtn, "\u{00A5}75,000", { font = GOT(Enum.FontWeight.Bold), size = 12, color = Color3.fromRGB(224, 206, 168), x = Enum.TextXAlignment.Center, sz = UDim2.new(1, 0, 0, 18), pos = UDim2.new(0, 0, 1, -24), z = 6 })

	local skipBtn = makeBtn(topRow, "SKIP ANIMATION", UDim2.fromOffset(1466, 94), UDim2.fromOffset(358, 32), Color3.fromRGB(54, 36, 40), GOLD, 5)
	skipBtn.TextSize = 14
	skipBtn.Visible = false

	local modeBtn, modeStroke = makeBtn(topRow, "Chest animation: ON", UDim2.fromOffset(1466, 94), UDim2.fromOffset(358, 32), Color3.fromRGB(28, 28, 29), C.SOFT, 5)
	modeBtn.TextSize = 12
	modeStroke.Color = C.LINE
	modeBtn.Activated:Connect(function()
		fastUnboxOff = not fastUnboxOff
		MenuKit.sound(MenuKit.SND.click, 0.22)
		modeBtn.Text = fastUnboxOff and "Chest animation: OFF" or "Chest animation: ON"
		modeBtn.TextColor3 = fastUnboxOff and GOLD or C.SOFT
	end)

	-- (ui 2) the right-hand panel, laid out
	oddsPanel.Position, oddsPanel.Size, oddsPanel.BackgroundTransparency = UDim2.fromOffset(16, 12), UDim2.fromOffset(716, 164), 1
	oddsTitle.Position, oddsTitle.Size = UDim2.fromOffset(0, 2), UDim2.fromOffset(300, 20)
	hotPityBadge.Position, hotPityBadge.Size = UDim2.fromOffset(440, 2), UDim2.fromOffset(130, 20)
	openedLabel.Position, openedLabel.Size = UDim2.fromOffset(716, 2), UDim2.fromOffset(140, 20)
	oddsRow.Position, oddsRow.Size = UDim2.fromOffset(0, 28), UDim2.fromOffset(716, 46)
	pityLabel.Position, pityLabel.Size, pityLabel.TextColor3, pityLabel.TextSize = UDim2.fromOffset(0, 84), UDim2.fromOffset(716, 20), C.SOFT, 16
	pityTrack.Position, pityTrack.Size, pityFill.BackgroundColor3 = UDim2.fromOffset(0, 108), UDim2.fromOffset(716, 4), C.AMBER
	mythicPityLabel.Position, mythicPityLabel.Size, mythicPityLabel.TextColor3, mythicPityLabel.TextSize = UDim2.fromOffset(0, 122), UDim2.fromOffset(716, 20), C.SOFT, 16
	mythicTrack.Position, mythicTrack.Size = UDim2.fromOffset(0, 146), UDim2.fromOffset(716, 4)
	openBtn.Position, openBtn.Size = UDim2.fromOffset(16, 184), UDim2.fromOffset(352, 66)
	multiBtn.Position, multiBtn.Size = UDim2.fromOffset(380, 184), UDim2.fromOffset(352, 66)
	openStroke.Color, multiStroke.Color, multiBtn.TextColor3 = C.AMBER, C.LINE, C.BONE
	openBtn.TextSize, multiBtn.TextSize, multiCostL.TextSize = 22, 22, 17
	skipBtn.Position, skipBtn.Size = UDim2.fromOffset(16, 258), UDim2.fromOffset(716, 30)
	modeBtn.Position, modeBtn.Size, modeBtn.TextSize, modeBtn.BackgroundTransparency = UDim2.fromOffset(16, 258), UDim2.fromOffset(716, 30), 15, 1
	modeStroke.Transparency = 1

	-- =====================================================================
	-- CENTER STAGE: LIVE 3D RELIQUARY CHEST (LEFT) + CS2 SUSPENSE REEL (RIGHT)
	-- =====================================================================
	local chestStage = new("TextButton", {
		Name = "Reliquary3DStage", Text = "", AutoButtonColor = false, BorderSizePixel = 0,
		Position = UDim2.fromOffset(476, 0), Size = UDim2.fromOffset(640, 300),
		BackgroundColor3 = Color3.fromRGB(14, 14, 15), BackgroundTransparency = 0.04, ClipsDescendants = true, ZIndex = 2, Parent = parentFrame,
	})
	local chestStroke = MenuKit.stroke(chestStage, GOLD, 0.42, 1.5)
	new("UIGradient", {
		Parent = chestStage, Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(24, 24, 25)),
			ColorSequenceKeypoint.new(0.65, Color3.fromRGB(13, 13, 14)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(7, 7, 8)),
		}),
	})
	local chestGlowBg = frame(chestStage, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.fromOffset(230, 150), BackgroundColor3 = GOLD, BackgroundTransparency = 0.86, ZIndex = 3,
	})
	MenuKit.corner(chestGlowBg, UDim.new(1, 0))

	local chestVP = new("ViewportFrame", {
		Name = "ShowcaseVP", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(232, 226, 240),
		LightColor = Color3.fromRGB(255, 252, 242),
		LightDirection = Vector3.new(-0.28, -0.58, 0.92),
		ZIndex = 4, Parent = chestStage,
	})
	local chestCam = Instance.new("Camera")
	chestCam.FieldOfView = 34
	chestCam.CFrame = CFrame.lookAt(Vector3.new(0.25, 1.52, -4.45), Vector3.new(0, -0.04, 0))
	chestCam.Parent = chestVP
	chestVP.CurrentCamera = chestCam

	local chestJpL = text(chestStage, "夜見川遺物箱", { font = GOT(Enum.FontWeight.Bold), size = 11, color = GOLD, sz = UDim2.fromOffset(300, 16), pos = UDim2.fromOffset(12, 8), z = 5 })
	local chestHintL = text(chestStage, "Click to open. Drag to turn.", { font = GOT(Enum.FontWeight.Bold), size = 10, color = C.SOFT, x = Enum.TextXAlignment.Center, sz = UDim2.fromOffset(304, 16), pos = UDim2.fromOffset(10, 224), z = 5 })

	chestHintL.Position, chestHintL.Size, chestHintL.TextSize = UDim2.new(0, 10, 1, -30), UDim2.new(1, -20, 0, 20), 16
	chestJpL.Position = UDim2.fromOffset(18, 12)
	local chest3D = { rig = nil, hover = false, dragging = false, yaw = 0, lidPeek = 0, lastDragX = 0, dragMoved = false }
	local function loadShowcaseChest(caseId)
		local cDef = LootboxCatalog.getCase(caseId)
		if cDef then
			chestStroke.Color = cDef.accent
			chestGlowBg.BackgroundColor3 = cDef.accent
			chestJpL.Text = cDef.jp
			chestJpL.TextColor3 = cDef.accent
		end
		chest3D.rig = createChestRig(chestVP, caseId)
		chest3D.yaw = 0
	end
	chestStage.MouseEnter:Connect(function()
		chest3D.hover = true
		chestStroke.Transparency = 0.08
		MenuKit.sound(MenuKit.SND.hover, 0.14, 1.1)
	end)
	chestStage.MouseLeave:Connect(function()
		chest3D.hover = false
		chest3D.dragging = false
		chestStroke.Transparency = 0.42
	end)
	chestStage.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 then
			chest3D.dragging = true
			chest3D.dragMoved = false
			chest3D.lastDragX = inp.Position.X
		end
	end)
	UserInputService.InputChanged:Connect(function(inp)
		if chest3D.dragging and inp.UserInputType == Enum.UserInputType.MouseMovement then
			local dx = inp.Position.X - chest3D.lastDragX
			chest3D.lastDragX = inp.Position.X
			if math.abs(dx) > 2 then chest3D.dragMoved = true end
			chest3D.yaw += dx * 0.012
		end
	end)
	UserInputService.InputEnded:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 then
			chest3D.dragging = false
		end
	end)

	-- Right: Upgraded CS2 Suspense Reel (X = 376..1880, width = 1504)
	local REEL_W = 1840
	local reelBasePos = UDim2.fromOffset(40, 314)
	local reelFrame = frame(parentFrame, { Name = "CS2ReelBox", Position = reelBasePos, Size = UDim2.fromOffset(REEL_W, 226), BackgroundColor3 = Color3.fromRGB(12, 12, 13), BackgroundTransparency = 0.04, ClipsDescendants = true, ZIndex = 2 })
	local reelStroke = MenuKit.stroke(reelFrame, GOLD, 0.5, 1.5)
	frame(reelFrame, { Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = GOLD, BackgroundTransparency = 0.3, ZIndex = 6 })
	frame(reelFrame, { Size = UDim2.new(1, 0, 0, 2), Position = UDim2.new(0, 0, 1, -2), BackgroundColor3 = GOLD, BackgroundTransparency = 0.3, ZIndex = 6 })

	local tape = frame(reelFrame, { Name = "ReelTape", Position = UDim2.fromOffset(0, 28), Size = UDim2.fromOffset(14000, 194), BackgroundTransparency = 1, ZIndex = 3 })

	local vigL = frame(reelFrame, { Size = UDim2.fromOffset(190, 248), BackgroundColor3 = Color3.fromRGB(7, 7, 8), ZIndex = 7 })
	new("UIGradient", { Parent = vigL, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.02), NumberSequenceKeypoint.new(1, 1) }) })
	local vigR = frame(reelFrame, { Size = UDim2.fromOffset(190, 248), Position = UDim2.new(1, -190, 0, 0), BackgroundColor3 = Color3.fromRGB(7, 7, 8), ZIndex = 7 })
	new("UIGradient", { Parent = vigR, Rotation = 180, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.02), NumberSequenceKeypoint.new(1, 1) }) })

	local needle = frame(reelFrame, { Name = "CenterNeedle", Position = UDim2.new(0.5, -2, 0, 0), Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = GOLD, ZIndex = 9 })
	local needleTop = frame(reelFrame, { Position = UDim2.new(0.5, -15, 0, 2), Size = UDim2.fromOffset(30, 12), BackgroundColor3 = GOLD, ZIndex = 10 })
	local needleBot = frame(reelFrame, { Position = UDim2.new(0.5, -15, 1, -14), Size = UDim2.fromOffset(30, 12), BackgroundColor3 = GOLD, ZIndex = 10 })
	local reelStatus = text(reelFrame, "", {
		font = OSW(Enum.FontWeight.Medium), size = 14, color = C.DIM,
		sz = UDim2.fromOffset(720, 20), pos = UDim2.fromOffset(20, 4), x = Enum.TextXAlignment.Left, z = 8,
	})
	local reelTensionL = text(reelFrame, "", {
		font = GOT(Enum.FontWeight.Bold), size = 11, color = GOLD,
		sz = UDim2.fromOffset(320, 20), pos = UDim2.new(1, -20, 0, 4), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 8,
	})
	local reelFlash = frame(reelFrame, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = GOLD, BackgroundTransparency = 1, ZIndex = 11 })

	-- =====================================================================
	-- BOTTOM GRID: CASE CONTENTS (Y = 420..806)
	-- =====================================================================
	local gridPanel = frame(parentFrame, { Position = UDim2.fromOffset(40, 554), Size = UDim2.fromOffset(1840, 252), BackgroundColor3 = C.INK, BackgroundTransparency = 0.16, ZIndex = 2 })
	MenuKit.stroke(gridPanel, C.LINE, 0.7)
	frame(gridPanel, { Size = UDim2.fromOffset(44, 2), BackgroundColor3 = C.AMBER, ZIndex = 3 })
	text(gridPanel, track("WHAT IS INSIDE"), { font = OSW(Enum.FontWeight.Medium), size = 18, color = C.BONE, sz = UDim2.fromOffset(900, 24), pos = UDim2.fromOffset(20, 12), z = 3 })

	local gridScroll = new("ScrollingFrame", {
		Position = UDim2.fromOffset(16, 44), Size = UDim2.fromOffset(1808, 198), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 5, ScrollBarImageColor3 = GOLD, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 3, Parent = gridPanel,
	})
	new("UIGridLayout", {
		CellSize = UDim2.fromOffset(244, 152), CellPadding = UDim2.fromOffset(12, 12),
		SortOrder = Enum.SortOrder.LayoutOrder, Parent = gridScroll,
	})
	new("UIPadding", { PaddingBottom = UDim.new(0, 12), Parent = gridScroll })

	-- =====================================================================
	-- FULL-SCREEN 3D PHYSICAL CHEST UNBOXING OVERLAY (ZIndex 20)
	-- =====================================================================
	local unboxOverlay = frame(parentFrame, {
		Name = "ChestUnboxOverlay", Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(7, 7, 8), BackgroundTransparency = 0.08, Visible = false, ZIndex = 20,
	})
	frame(unboxOverlay, { Size = UDim2.new(1, 0, 0, 56), BackgroundColor3 = Color3.fromRGB(7, 7, 8), BackgroundTransparency = 0.02, ZIndex = 21 })
	frame(unboxOverlay, { Position = UDim2.new(0, 0, 1, -56), Size = UDim2.new(1, 0, 0, 56), BackgroundColor3 = Color3.fromRGB(7, 7, 8), BackgroundTransparency = 0.02, ZIndex = 21 })

	local unboxStage = frame(unboxOverlay, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(960, 410),
		Size = UDim2.fromOffset(920, 540), BackgroundTransparency = 1, ClipsDescendants = false, ZIndex = 21,
	})
	local unboxAura = frame(unboxStage, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.54),
		Size = UDim2.fromOffset(320, 210), BackgroundColor3 = GOLD, BackgroundTransparency = 0.88, ZIndex = 21,
	})
	MenuKit.corner(unboxAura, UDim.new(1, 0))

	local unboxVP = new("ViewportFrame", {
		Name = "UnboxChestVP", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(238, 232, 245),
		LightColor = Color3.fromRGB(255, 252, 242),
		LightDirection = Vector3.new(-0.28, -0.58, 0.92),
		ZIndex = 22, Parent = unboxStage,
	})
	local unboxCam = Instance.new("Camera")
	unboxCam.FieldOfView = 32
	unboxCam.CFrame = CFrame.lookAt(Vector3.new(0, 1.38, -3.75), Vector3.new(0, 0.16, 0))
	unboxCam.Parent = unboxVP
	unboxVP.CurrentCamera = unboxCam

	local unboxJpL = text(unboxOverlay, "夜見川遺物箱", { font = GOT(Enum.FontWeight.Bold), size = 15, color = GOLD, x = Enum.TextXAlignment.Center, sz = UDim2.fromOffset(900, 22), pos = UDim2.fromOffset(510, 74), z = 23 })
	local unboxTitleL = text(unboxOverlay, "OPENING", { font = OSW(Enum.FontWeight.Bold), size = 38, color = C.BONE, x = Enum.TextXAlignment.Center, sz = UDim2.fromOffset(900, 44), pos = UDim2.fromOffset(510, 96), z = 23 })
	local unboxSubL = text(unboxOverlay, "", { font = GOT(Enum.FontWeight.Bold), size = 14, color = C.SOFT, x = Enum.TextXAlignment.Center, sz = UDim2.fromOffset(900, 22), pos = UDim2.fromOffset(510, 690), z = 23 })
	local unboxFlash = frame(unboxOverlay, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, ZIndex = 25 })
	local unboxSkipBtn = makeBtn(unboxOverlay, "SKIP  [CLICK]", UDim2.fromOffset(1710, 728), UDim2.fromOffset(170, 40), Color3.fromRGB(38, 38, 39), GOLD, 26)
	unboxSkipBtn.TextSize = 15
	unboxSkipBtn.Activated:Connect(function()
		skipRequested = true
		MenuKit.sound(MenuKit.SND.click, 0.2)
	end)

	local function play3DChestUnboxing(caseId, teaseRarity, multiCount, onComplete)
		local cDef = LootboxCatalog.getCase(caseId) or LootboxCatalog.CASES[1]
		local rMeta = LootboxCatalog.getRarity(teaseRarity or "MilSpec")
		local isHighTease = (teaseRarity == "Covert" or teaseRarity == "Mythic" or teaseRarity == "Unknown")
		local glowCol = isHighTease and rMeta.color or cDef.accent

		local rig = createChestRig(unboxVP, caseId)
		if not rig or fastUnboxOff or skipRequested then
			unboxOverlay.Visible = false
			onComplete()
			return
		end

		unboxOverlay.Visible = true
		unboxJpL.Text = cDef.jp .. (multiCount and multiCount > 1 and ("  \u{00B7}  \u{00D7}" .. multiCount .. "") or "")
		unboxJpL.TextColor3 = cDef.accent
		unboxTitleL.Text = multiCount and multiCount > 1 and (cDef.name .. "  \u{00D7}" .. multiCount) or cDef.name
		unboxSubL.Text = ""
		unboxSubL.TextColor3 = C.SOFT
		unboxAura.BackgroundColor3 = cDef.accent
		unboxAura.BackgroundTransparency = 0.88
		unboxAura.Size = UDim2.fromOffset(260, 170)
		unboxFlash.BackgroundTransparency = 1

		playSfx(GACHA_SFX.rattle, 0.62, 1.0, 3.0)

		local t0 = os.clock()
		local totalDur = 1.68
		local sealBroken = false
		local claspPopped = false
		local conn
		conn = RunService.RenderStepped:Connect(function()
			local el = os.clock() - t0
			if skipRequested or el >= totalDur then
				conn:Disconnect()
				unboxOverlay.Visible = false
				if rig.world and rig.world.Parent then rig.world:Destroy() end
				onComplete()
				return
			end

			local lidDeg = 0
			local claspDeg = 0
			local chestCF = CFrame.new()

			if el < 0.52 then
				-- Phase 1: Swoop in + escalating rattle tension
				local u = el / 0.52
				local swoop = 1 - (1 - u) ^ 3
				local shake = u * 0.085
				local sx = math.sin(el * 56) * shake
				local sy = math.abs(math.cos(el * 42)) * (u * 0.08)
				local rz = math.sin(el * 48) * math.rad(u * 5.2)
				chestCF = CFrame.new(sx, sy - (1 - swoop) * 0.45, (1 - swoop) * 1.4)
					* CFrame.Angles(0, math.rad((1 - swoop) * -28 + math.sin(el * 22) * 3), rz)
				unboxCam.CFrame = CFrame.lookAt(Vector3.new(0, 1.38, -4.1 + swoop * 0.52), Vector3.new(0, 0.14, 0))
				unboxAura.BackgroundTransparency = 0.88 - u * 0.25
				unboxAura.Size = UDim2.fromOffset(260 + u * 120, 170 + u * 80)
			elseif el < 0.82 then
				-- Phase 2: Brass clasp SNAPS UP + inner rarity energy pulse!
				local u = (el - 0.52) / 0.30
				if not claspPopped then
					claspPopped = true
					playSfx(GACHA_SFX.tick, 0.55, 0.72, 1.2)
					unboxSubL.Text = isHighTease and "Something is awake in there." or ""
					unboxSubL.TextColor3 = glowCol
					unboxAura.BackgroundColor3 = glowCol
					vfx.ring(unboxOverlay, 960, 425, glowCol, 60, 320, 0.35, 24)
				end
				claspDeg = math.min(1, u * 1.35) * 118
				lidDeg = u * 11 + math.sin(el * 65) * 2.5
				local rattle = (1 - u * 0.3) * 0.07
				chestCF = CFrame.new(math.sin(el * 72) * rattle, u * 0.06, 0) * CFrame.Angles(0, 0, math.sin(el * 64) * math.rad(3.5))
				unboxCam.CFrame = CFrame.lookAt(Vector3.new(0, 1.32, -3.58 + u * 0.34), Vector3.new(0, 0.22, 0))
				unboxAura.BackgroundTransparency = 0.62 - u * 0.34
				unboxAura.Size = UDim2.fromOffset(380 + u * 200, 250 + u * 120)
			else
				-- Phase 3: SEAL SHATTERS — Lid FLINGS OPEN 114 deg + particle explosion!
				local u = math.clamp((el - 0.82) / (totalDur - 0.82), 0, 1)
				if not sealBroken then
					sealBroken = true
					playSfx(GACHA_SFX.sealBreak, 0.78, isHighTease and 1.05 or 1.0, 3.5)
					unboxSubL.Text = ""
					unboxSubL.TextColor3 = GOLD
					unboxFlash.BackgroundColor3 = glowCol
					unboxFlash.BackgroundTransparency = isHighTease and 0.32 or 0.52
					tween(unboxFlash, 0.55, { BackgroundTransparency = 1 })
					vfx.ring(unboxOverlay, 960, 400, glowCol, 70, 740, 0.65, 24)
					vfx.ring(unboxOverlay, 960, 400, GOLD, 40, 520, 0.50, 24)
					vfx.burst(unboxOverlay, 960, 400, glowCol, isHighTease and 48 or 30, 520, 440, 24, 340)
				end
				-- Elastic lid fling open to 114 deg
				local openEase = 1 - (1 - math.min(1, u * 2.1)) ^ 3
				local bounce = math.sin(u * math.pi * 2.5) * math.exp(-u * 4.5) * 14
				lidDeg = openEase * 114 + bounce
				claspDeg = 118
				local recoil = math.exp(-u * 7.5) * 0.14
				chestCF = CFrame.new(0, recoil * 0.6, recoil) * CFrame.Angles(math.rad(-recoil * 35), 0, 0)
				local camShake = math.exp(-u * 8) * 0.12
				unboxCam.CFrame = CFrame.lookAt(
					Vector3.new((math.random() - 0.5) * camShake, 1.48 + u * 0.18 + (math.random() - 0.5) * camShake, -3.24 - u * 0.35),
					Vector3.new(0, 0.34, 0)
				)
				unboxAura.BackgroundTransparency = 0.25 + u * 0.65
				unboxAura.Size = UDim2.fromOffset(580 + u * 240, 380 + u * 160)
			end

			rig.pose(chestCF, lidDeg, claspDeg)
		end)
	end

	-- =====================================================================
	-- UPGRADED 3D REVEAL / INSPECT MODAL (SUNBURST RAYS + PARTICLES + SHAKE)
	-- =====================================================================
	local modal = frame(parentFrame, { Name = "RevealModal", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(7, 7, 8), BackgroundTransparency = 0.12, ZIndex = 25, Visible = false })
	local modalBasePos = UDim2.fromScale(0.5, 0.49)
	local modalBox = frame(modal, { AnchorPoint = Vector2.new(0.5, 0.5), Position = modalBasePos, Size = UDim2.fromOffset(1080, 694), BackgroundColor3 = Color3.fromRGB(17, 17, 18), BackgroundTransparency = 0.03, ZIndex = 26 })
	local modalScale = new("UIScale", { Scale = 1, Parent = modalBox })
	local modalStroke = MenuKit.stroke(modalBox, GOLD, 0.12, 2)
	local modalBar = frame(modalBox, { Size = UDim2.new(1, 0, 0, 5), BackgroundColor3 = GOLD, ZIndex = 27 })
	local modalRarL = text(modalBox, "", { font = GOT(Enum.FontWeight.Bold), size = 14, color = GOLD, sz = UDim2.fromOffset(900, 22), pos = UDim2.fromOffset(36, 20), z = 27 })
	local modalTitleL = text(modalBox, "", { font = OSW(Enum.FontWeight.Bold), size = 44, color = C.BONE, sz = UDim2.fromOffset(820, 50), pos = UDim2.fromOffset(36, 42), z = 27 })
	local modalBadge = text(modalBox, "", { font = OSW(Enum.FontWeight.Bold), size = 20, color = C.GREEN, sz = UDim2.fromOffset(360, 34), pos = UDim2.fromOffset(1044, 48), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 27 })

	local vpFrame = frame(modalBox, { Position = UDim2.fromOffset(36, 104), Size = UDim2.fromOffset(1008, 424), BackgroundColor3 = Color3.fromRGB(13, 13, 14), BackgroundTransparency = 0.06, ClipsDescendants = true, ZIndex = 27 })
	local vpStroke = MenuKit.stroke(vpFrame, C.LINE, 0.5)

	-- Rotating Sunburst Rays behind the 3D weapon/spell viewport for Covert / Mythic / ???
	local sunburstHolder = frame(vpFrame, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(1100, 1100), BackgroundTransparency = 1, Visible = false, ZIndex = 27,
	})
	local sunburstBeams = {}
	for i = 1, 8 do
		local beam = frame(sunburstHolder, {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(96, 1080), Rotation = (i - 1) * 22.5,
			BackgroundColor3 = GOLD, BackgroundTransparency = 0.84, ZIndex = 27,
		})
		new("UIGradient", {
			Parent = beam, Rotation = 90,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.45, 0.25),
				NumberSequenceKeypoint.new(0.55, 0.25),
				NumberSequenceKeypoint.new(1, 1),
			}),
		})
		table.insert(sunburstBeams, beam)
	end

	local revealVP = WeaponViewport.create(vpFrame)
	local spellVP = SpellViewport.create(vpFrame)
	spellVP:setActive(false)
	-- Ensure 3D viewports sit ABOVE sunburst beams cleanly
	for _, ch in ipairs(vpFrame:GetChildren()) do
		if ch:IsA("ViewportFrame") then ch.ZIndex = 29 end
	end

	local vpHintL = text(vpFrame, "Drag to turn it.", { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.DIM, sz = UDim2.fromOffset(520, 18), pos = UDim2.fromOffset(14, 398), z = 31 })
	local modalSfxBtn = makeBtn(vpFrame, "HEAR IT", UDim2.fromOffset(836, 384), UDim2.fromOffset(158, 30), Color3.fromRGB(46, 46, 47), GOLD, 32)
	modalSfxBtn.TextSize = 13
	modalSfxBtn.Visible = false

	local modalDescL = text(modalBox, "", { size = 16, color = C.SOFT, wrap = true, sz = UDim2.fromOffset(1008, 44), pos = UDim2.fromOffset(36, 540), z = 27 })
	local modalEquipBtn = makeBtn(modalBox, "EQUIP", UDim2.fromOffset(36, 602), UDim2.fromOffset(242, 58), Color3.fromRGB(128, 24, 24), C.BONE, 28)
	local modalSellBtn = makeBtn(modalBox, "SELL ONE", UDim2.fromOffset(290, 602), UDim2.fromOffset(242, 58), Color3.fromRGB(46, 46, 47), GOLD, 28)
	local modalAgainBtn = makeBtn(modalBox, "OPEN ANOTHER", UDim2.fromOffset(544, 602), UDim2.fromOffset(242, 58), Color3.fromRGB(128, 24, 24), C.BONE, 28)
	local modalCloseBtn = makeBtn(modalBox, "CLOSE", UDim2.fromOffset(798, 602), UDim2.fromOffset(246, 58), Color3.fromRGB(43, 43, 44), C.BONE, 28)
	modalEquipBtn.TextSize = 16
	modalSellBtn.TextSize = 15
	modalAgainBtn.TextSize = 16
	modalCloseBtn.TextSize = 16
	modalSellBtn.Visible = false

	local modalItem = nil
	local modalCat = "WeaponSkins"
	local modalPrimaryAction = "equip"
	local modalSellCat = nil
	local refreshCaseUI -- forward

	local function closeModal()
		modal.Visible = false
		sunburstHolder.Visible = false
		revealVP:setActive(false)
		spellVP:setActive(false)
		modalItem = nil
	end
	modalCloseBtn.Activated:Connect(function() MenuKit.sound(MenuKit.SND.click, 0.25); closeModal() end)

	local function playModalSfx()
		if not modalItem then return end
		if modalCat == "SpellSkins" or modalCat == "SpellUnlocks" then
			local sp = modalItem.soundPack
			local sid = (sp and sp.cast) or (SpellData.SOUNDS and SpellData.SOUNDS.cast) or "rbxassetid://186311262"
			MenuKit.sound(sid, 0.5, (sp and sp.pitch) or 1)
			spellVP:replay()
			if sp and sp.burst and sp.burst ~= sid then
				task.delay(0.32, function()
					if modal.Visible and modalItem then MenuKit.sound(sp.burst, 0.42, (sp.pitch or 1) * 0.96) end
				end)
			end
		else
			local wfx = CosmeticCatalog.getWeaponFx and CosmeticCatalog.getWeaponFx(modalItem.id) or nil
			if wfx and wfx.shotSound then
				MenuKit.sound(wfx.shotSound, 0.48, wfx.shotPitch or 1.35)
				if wfx.killSound then
					task.delay(0.28, function()
						if modal.Visible and modalItem then MenuKit.sound(wfx.killSound, 0.45, wfx.killPitch or 1.15) end
					end)
				end
			end
		end
	end
	modalSfxBtn.Activated:Connect(playModalSfx)

	local function openRevealModal(skinId, rarityKey, isUnbox, isNew, dupeYen, cat, extra)
		local category = LootboxCatalog.resolveCategory(skinId, cat or "WeaponSkins")
		local sk = CosmeticCatalog.get(category, skinId)
		local rMeta = LootboxCatalog.getRarity(rarityKey or (sk and sk.rarity) or "MilSpec")
		if not sk then return end
		extra = extra or {}
		modalItem = sk
		modalCat = category
		modalPrimaryAction = "equip"
		modalSellCat = nil
		modalSellBtn.Visible = false
		modalStroke.Color = rMeta.color
		modalBar.BackgroundColor3 = rMeta.color
		vpStroke.Color = rMeta.color
		modalTitleL.Text = track(sk.name:upper())
		modalDescL.Text = sk.desc or ""
		local salVal = extra.salvageYen or LootboxCatalog.salvageValue(rarityKey or sk.rarity)
		local scrollCnt = (category == "SpellUnlocks") and getCount("SpellScrolls", sk.id) or 0
		local skinCnt = (category == "WeaponSkins" or category == "SpellSkins") and getCount(category, sk.id) or 0
		local pitySuffix = extra.hitMythicPity and "  \u{00B7}  \u{2605} HARD PITY!" or ""

		if isUnbox then
			if category == "SpellUnlocks" then
				if isNew then
					modalBadge.Text = (rarityKey == "Mythic" and "\u{2605} FORBIDDEN SPELL UNLOCKED! (LV 1)" or "STRONG SPELL UNLOCKED! (LV 1)") .. pitySuffix
					modalBadge.TextColor3 = rarityKey == "Mythic" and GOLD or C.GREEN
				else
					local cnt = math.max(1, extra.stackCount or scrollCnt)
					modalBadge.Text = ("\u{2605} SPELL SCROLL STORED (\u{00D7}%d) \u{00B7} TRADABLE"):format(cnt) .. pitySuffix
					modalBadge.TextColor3 = GOLD
				end
			elseif isNew then
				modalBadge.Text = "NEW" .. pitySuffix
				modalBadge.TextColor3 = C.GREEN
			else
				local cnt = math.max(2, extra.stackCount or skinCnt)
				modalBadge.Text = ("YOU HAVE %d. TRADE OR SELL."):format(cnt) .. pitySuffix
				modalBadge.TextColor3 = GOLD
			end
			modalAgainBtn.Visible = true
		else
			local owned = isOwned(category, sk.id)
			if category == "SpellUnlocks" then
				local lv = SpellData.level(player, sk.spell)
				if lv > 0 and scrollCnt > 0 then
					modalBadge.Text = ("\u{2713} LV %d  \u{00B7}  %d TRADABLE SCROLL%s"):format(lv, scrollCnt, scrollCnt > 1 and "S" or "")
					modalBadge.TextColor3 = GOLD
				elseif lv > 0 then
					modalBadge.Text = "\u{2713} UNLOCKED \u{00B7} LV " .. lv
					modalBadge.TextColor3 = C.GREEN
				elseif scrollCnt > 0 then
					modalBadge.Text = ("\u{2605} %d SCROLL%s IN VAULT"):format(scrollCnt, scrollCnt > 1 and "S" or "")
					modalBadge.TextColor3 = GOLD
				else
					modalBadge.Text = "LOCKED \u{00B7} UNBOX OR TRADE"
					modalBadge.TextColor3 = C.DIM
				end
			else
				if owned and skinCnt >= 2 then
					modalBadge.Text = ("\u{2713} OWNED (\u{00D7}%d) \u{00B7} TRADABLE"):format(skinCnt)
					modalBadge.TextColor3 = GOLD
				else
					modalBadge.Text = owned and "\u{2713} OWNED IN ARMORY" or "LOCKED \u{00B7} UNBOX OR TRADE"
					modalBadge.TextColor3 = owned and C.GREEN or C.DIM
				end
			end
			modalAgainBtn.Visible = false
		end

		-- Sunburst rays & celebration fireworks!
		local isEpic = (rarityKey == "Covert" or rarityKey == "Mythic" or rarityKey == "Unknown")
		sunburstHolder.Visible = isEpic or (isUnbox and rarityKey == "Classified")
		for _, bm in ipairs(sunburstBeams) do
			bm.BackgroundColor3 = rMeta.color
			bm.BackgroundTransparency = (rarityKey == "Mythic" or rarityKey == "Unknown") and 0.74 or 0.84
		end

		modal.Visible = true
		modalScale.Scale = isUnbox and 0.84 or 0.94
		tween(modalScale, isUnbox and 0.36 or 0.22, { Scale = 1.0 }, Enum.EasingStyle.Back)

		if isUnbox then
			local pCount = (rarityKey == "Mythic" or rarityKey == "Unknown") and 64 or (rarityKey == "Covert" and 46 or (rarityKey == "Classified" and 34 or 22))
			vfx.burst(modal, 960, 400, rMeta.color, pCount, 680, 480, 33, 380)
			vfx.ring(modal, 960, 400, rMeta.color, 90, isEpic and 920 or 620, 0.72, 33)
			if isEpic then
				vfx.ring(modal, 960, 400, GOLD, 50, 700, 0.58, 33)
				vfx.shake(modalBox, modalBasePos, (rarityKey == "Mythic" or rarityKey == "Unknown") and 14 or 8, 0.42)
			end
			rarityFanfare(rarityKey)
		end

		if category == "SpellUnlocks" then
			local sp = SpellData.SPELLS[sk.spell]
			local lv = SpellData.level(player, sk.spell)
			local spLabel = sp and (sp.name .. " \u{00B7} " .. sp.element) or sk.spell
			modalRarL.Text = track((rMeta.name or rarityKey) .. "   \u{00B7}   " .. spLabel:upper() .. " SPELL UNLOCK")
			modalRarL.TextColor3 = rMeta.color
			if scrollCnt >= 1 and lv < SpellData.MAX_LEVEL then
				modalPrimaryAction = "consumeScroll"
				modalEquipBtn.Text = lv <= 0 and "UNSEAL SCROLL (LV 1)" or ("USE SCROLL (\u{2192} LV " .. (lv + 1) .. ")")
				modalEquipBtn.Visible = true
			elseif lv > 0 then
				modalPrimaryAction = "equip"
				modalEquipBtn.Text = "EQUIP TO SLOT 3 [H]"
				modalEquipBtn.Visible = true
			else
				modalEquipBtn.Visible = false
			end
			if scrollCnt >= 1 then
				modalSellCat = "SpellScrolls"
				modalSellBtn.Text = ("SELL SCROLL (+%s%s)"):format(SYM, fmtYen(salVal))
				modalSellBtn.Visible = true
			end
			vpHintL.Text = "Drag to turn it."
			modalSfxBtn.Visible = true
			revealVP:setActive(false)
			spellVP:setSpell(sk.spell, "Default")
			spellVP:setActive(true)
			spellVP:replay()
			if not isUnbox and sk.soundPack and sk.soundPack.cast then
				MenuKit.sound(sk.soundPack.cast, 0.45, sk.soundPack.pitch or 1)
			end
		elseif category == "SpellSkins" then
			local sp = SpellData.SPELLS[sk.spell]
			local spLabel = sp and (sp.name .. " \u{00B7} " .. sp.element) or sk.spell
			modalRarL.Text = track((rMeta.name or rarityKey) .. "   \u{00B7}   " .. spLabel:upper() .. " SPELL SKIN")
			modalRarL.TextColor3 = rMeta.color
			modalEquipBtn.Text = ("EQUIP ON %s"):format((sp and sp.name or sk.spell):upper())
			modalEquipBtn.Visible = isUnbox or isOwned(category, sk.id)
			if skinCnt >= 2 or (isUnbox and not isNew) then
				modalSellCat = "SpellSkins"
				modalSellBtn.Text = ("SELL ONE (+%s%s)"):format(SYM, fmtYen(salVal))
				modalSellBtn.Visible = true
			end
			vpHintL.Text = "Drag to turn it."
			modalSfxBtn.Visible = true
			revealVP:setActive(false)
			spellVP:setSpell(sk.spell, sk.id)
			spellVP:setActive(true)
			spellVP:replay()
			if not isUnbox and sk.soundPack and sk.soundPack.cast then
				MenuKit.sound(sk.soundPack.cast, 0.42, sk.soundPack.pitch or 1)
			end
		else
			local wMeta = CosmeticCatalog.getWeapon(sk.weapon)
			modalRarL.Text = track((rMeta.name or rarityKey) .. "   \u{00B7}   " .. (wMeta and wMeta.name:upper() or sk.weapon:upper()))
			modalRarL.TextColor3 = rMeta.color
			modalEquipBtn.Text = ("EQUIP ON %s"):format((wMeta and wMeta.name or sk.weapon):upper())
			modalEquipBtn.Visible = isUnbox or isOwned(category, sk.id)
			if skinCnt >= 2 or (isUnbox and not isNew) then
				modalSellCat = "WeaponSkins"
				modalSellBtn.Text = ("SELL ONE (+%s%s)"):format(SYM, fmtYen(salVal))
				modalSellBtn.Visible = true
			end
			vpHintL.Text = "Drag to turn it."
			local wfx = CosmeticCatalog.getWeaponFx and CosmeticCatalog.getWeaponFx(sk.id) or nil
			modalSfxBtn.Visible = (wfx ~= nil and wfx.shotSound ~= nil)
			spellVP:setActive(false)
			revealVP:show(sk.weapon, sk.model, rMeta.color)
			revealVP:setActive(true)
		end
	end

	modalEquipBtn.Activated:Connect(function()
		if not modalItem then return end
		MenuKit.sound(MenuKit.SND.craft, 0.4)
		if modalPrimaryAction == "consumeScroll" then
			if not cosmeticRemote then return end
			local ok, res = pcall(function() return cosmeticRemote:InvokeServer("consumeScroll", "SpellScrolls", modalItem.id) end)
			if ok and type(res) == "table" and res.ok then
				say(res.msg or "Scroll channeled!", GOLD)
				if res.data then syncOwned(res.data); onCosmeticUpdate(res.data) end
				modalEquipBtn.Text = "\u{2713} LEVEL UP (LV " .. tostring(res.level or 1) .. ")!"
				modalPrimaryAction = "equip"
				if (res.remaining or 0) <= 0 then modalSellBtn.Visible = false end
				if refreshCaseUI then refreshCaseUI(true) end
			else
				say(ok and tostring(res and res.msg) or "Failed to use scroll.", C.RED)
			end
			return
		end
		if modalCat == "SpellUnlocks" then
			if not spellEquipRemote then return end
			local ok, eqOk, msg = pcall(function() return spellEquipRemote:InvokeServer(modalItem.spell, 3) end)
			if ok and eqOk then
				say("Equipped " .. modalItem.name .. " to Slot 3 [H]!", C.GREEN)
				modalEquipBtn.Text = "\u{2713} EQUIPPED IN SLOT 3!"
			else
				say(ok and tostring(msg) or "Failed to equip spell.", C.RED)
			end
			return
		end
		if not cosmeticRemote then return end
		local ok, res
		if modalCat == "SpellSkins" then
			ok, res = pcall(function() return cosmeticRemote:InvokeServer("equipSpellSkin", modalItem.spell, modalItem.id) end)
		else
			ok, res = pcall(function() return cosmeticRemote:InvokeServer("equipWeaponSkin", modalItem.weapon, modalItem.id) end)
		end
		if ok and type(res) == "table" and res.ok then
			local targetName = modalCat == "SpellSkins" and modalItem.spell or modalItem.weapon
			say("Equipped " .. modalItem.name .. " on " .. tostring(targetName) .. "!", C.GREEN)
			if res.data then syncOwned(res.data); onCosmeticUpdate(res.data) end
			modalEquipBtn.Text = "\u{2713} EQUIPPED!"
		else
			say(ok and tostring(res and res.msg) or "Failed to equip.", C.RED)
		end
	end)

	modalSellBtn.Activated:Connect(function()
		if not modalItem or not modalSellCat or not cosmeticRemote then return end
		MenuKit.sound(MenuKit.SND.click, 0.35)
		local sellAmt = LootboxCatalog.salvageValue(modalItem.rarity)
		local ok, res = pcall(function() return cosmeticRemote:InvokeServer("salvage", modalSellCat, modalItem.id) end)
		if ok and type(res) == "table" and res.ok then
			playSfx(GACHA_SFX.rare, 0.35, 1.25, 2.5)
			vfx.floatText(modalBox, 410, 588, ("+%s%s"):format(SYM, fmtYen(res.yen or sellAmt)), GOLD, 35)
			say(res.msg or "Sold duplicate!", GOLD)
			if res.data then syncOwned(res.data); onCosmeticUpdate(res.data) end
			local minMore = (modalSellCat == "SpellScrolls") and 1 or 2
			if (res.remaining or 0) < minMore then
				modalSellBtn.Visible = false
				if modalPrimaryAction == "consumeScroll" then
					modalPrimaryAction = "equip"
					modalEquipBtn.Text = "EQUIP TO SLOT 3 [H]"
				end
			else
				modalBadge.Text = ("REMAINING IN VAULT: \u{00D7}%d"):format(res.remaining)
			end
			if refreshCaseUI then refreshCaseUI(true) end
		else
			say(ok and tostring(res and res.msg) or "Could not sell duplicate.", C.RED)
		end
	end)

	-- =====================================================================
	-- x3 MULTI-UNSEAL 3-CARD FLIP SHOWCASE MODAL (ZIndex 26)
	-- =====================================================================
	local multiUI = { results = {}, dupes = {} }
	local multiModal = frame(parentFrame, { Name = "MultiRevealModal", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(8, 8, 9), BackgroundTransparency = 0.08, Visible = false, ZIndex = 24 })
	local multiBoxPos = UDim2.fromScale(0.5, 0.49)
	local multiBox = frame(multiModal, { AnchorPoint = Vector2.new(0.5, 0.5), Position = multiBoxPos, Size = UDim2.fromOffset(1180, 680), BackgroundColor3 = Color3.fromRGB(16, 16, 17), BackgroundTransparency = 0.03, ZIndex = 24 })
	MenuKit.stroke(multiBox, GOLD, 0.2, 2)
	frame(multiBox, { Size = UDim2.new(1, 0, 0, 5), BackgroundColor3 = GOLD, ZIndex = 25 })
	local multiTitleL = text(multiBox, track("\u{00D7}3 RELIQUARY RITUAL UNSEALED"), { font = OSW(Enum.FontWeight.Bold), size = 34, color = GOLD, sz = UDim2.fromOffset(800, 42), pos = UDim2.fromOffset(36, 18), z = 25 })
	local multiSubL = text(multiBox, "Click a card to look at it.", { font = GOT(Enum.FontWeight.Bold), size = 12, color = C.SOFT, sz = UDim2.fromOffset(800, 18), pos = UDim2.fromOffset(38, 62), z = 25 })
	local multiRow = frame(multiBox, { Position = UDim2.fromOffset(36, 98), Size = UDim2.fromOffset(1108, 476), BackgroundTransparency = 1, ZIndex = 25 })

	local multiSellAllBtn = makeBtn(multiBox, "SELL DUPES", UDim2.fromOffset(36, 596), UDim2.fromOffset(340, 58), Color3.fromRGB(46, 46, 47), GOLD, 26)
	local multiAgainBtn = makeBtn(multiBox, "OPEN 3 MORE", UDim2.fromOffset(420, 596), UDim2.fromOffset(340, 58), Color3.fromRGB(128, 24, 24), C.BONE, 26)
	local multiCloseBtn = makeBtn(multiBox, "CLOSE", UDim2.fromOffset(804, 596), UDim2.fromOffset(340, 58), Color3.fromRGB(43, 43, 44), C.BONE, 26)
	multiSellAllBtn.TextSize = 18; multiAgainBtn.TextSize = 19; multiCloseBtn.TextSize = 18
	multiCloseBtn.Activated:Connect(function() MenuKit.sound(MenuKit.SND.click, 0.25); multiModal.Visible = false end)

	-- =====================================================================
	-- ROULETTE CARD BUILDER + UPGRADED CS2 SPIN PHYSICS
	-- =====================================================================
	local CARD_W, CARD_H, CARD_GAP = 196, 186, 10
	local STRIDE = CARD_W + CARD_GAP

	local function buildSpellArt(parent, sk, pos, sz, z, category)
		local sp = sk and SpellData.SPELLS[sk.spell] or nil
		local pCol = (sk and sk.primary) or (sp and sp.color) or GOLD
		local sCol = (sk and sk.secondary) or Color3.fromRGB(28, 28, 29)
		local art = frame(parent, { Position = pos, Size = sz, BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.08, ZIndex = z })
		MenuKit.stroke(art, pCol, 0.3)
		new("UIGradient", {
			Parent = art, Rotation = 135,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, sCol:Lerp(Color3.fromRGB(13, 13, 14), 0.35)),
				ColorSequenceKeypoint.new(0.55, pCol:Lerp(Color3.fromRGB(16, 16, 17), 0.25)),
				ColorSequenceKeypoint.new(1, sCol:Lerp(Color3.fromRGB(10, 10, 11), 0.55)),
			}),
		})
		text(art, (sp and sp.glyph) or "\u{970A}", { font = GOT(Enum.FontWeight.Bold), size = sz.Y.Offset > 100 and 58 or 48, color = (sk and sk.core) or Color3.new(1, 1, 1), sz = UDim2.fromScale(1, 1), x = Enum.TextXAlignment.Center, z = z + 1 })
		local isSpellUnlock = (category == "SpellUnlocks")
		local isMythicUnlock = isSpellUnlock and sk and sk.rarity == "Mythic"
		local tagW = isSpellUnlock and 92 or 58
		local tagCol = isMythicUnlock and GOLD or pCol
		local tag = frame(art, { Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(tagW, 16), BackgroundColor3 = Color3.fromRGB(13, 13, 14), BackgroundTransparency = 0.2, ZIndex = z + 2 })
		MenuKit.stroke(tag, tagCol, 0.25)
		text(tag, isMythicUnlock and "\u{2605} FORBIDDEN" or (isSpellUnlock and "STRONG SPELL" or "VFX \u{00B7} SFX"), { font = GOT(Enum.FontWeight.Bold), size = 8, color = tagCol, sz = UDim2.fromScale(1, 1), x = Enum.TextXAlignment.Center, z = z + 3 })
		return art
	end

	local function buildReelTile(idx, entry, concealMythic, fallbackCat)
		local category = LootboxCatalog.resolveCategory(entry.skinId, entry.category or fallbackCat or "WeaponSkins")
		local sk = CosmeticCatalog.get(category, entry.skinId)
		local rMeta = LootboxCatalog.getRarity(entry.rarity)
		local isSecretUnknown = concealMythic and entry.rarity == "Unknown"
		local isSecretMythic = concealMythic and (entry.rarity == "Mythic" or isSecretUnknown)
		local card = frame(tape, {
			Name = "Tile_" .. idx,
			Position = UDim2.fromOffset((idx - 1) * STRIDE, 4),
			Size = UDim2.fromOffset(CARD_W, CARD_H),
			BackgroundColor3 = isSecretUnknown and rMeta.bg or (isSecretMythic and Color3.fromRGB(48, 38, 10) or rMeta.bg),
			BackgroundTransparency = 0.08, ZIndex = 4,
		})
		MenuKit.stroke(card, rMeta.color, isSecretMythic and 0.05 or 0.42)
		frame(card, { Position = UDim2.new(0, 0, 1, -6), Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = rMeta.color, ZIndex = 6 })

		if isSecretUnknown then
			text(card, "???", { font = OSW(Enum.FontWeight.Bold), size = 64, color = rMeta.color, sz = UDim2.fromOffset(CARD_W, 88), pos = UDim2.fromOffset(0, 14), x = Enum.TextXAlignment.Center, z = 5 })
			text(card, "NOBODY KNOWS", { font = OSW(Enum.FontWeight.Bold), size = 15, color = rMeta.color, sz = UDim2.fromOffset(CARD_W - 12, 24), pos = UDim2.fromOffset(6, 118), x = Enum.TextXAlignment.Center, z = 5 })
			text(card, "??? \u{00B7} 0.5%", { font = GOT(Enum.FontWeight.Bold), size = 10, color = Color3.fromRGB(200, 206, 230), sz = UDim2.fromOffset(CARD_W - 12, 16), pos = UDim2.fromOffset(6, 146), x = Enum.TextXAlignment.Center, z = 5 })
		elseif isSecretMythic then
			text(card, "\u{2605}", { font = OSW(Enum.FontWeight.Bold), size = 68, color = GOLD, sz = UDim2.fromOffset(CARD_W, 88), pos = UDim2.fromOffset(0, 14), x = Enum.TextXAlignment.Center, z = 5 })
			text(card, (category == "SpellUnlocks" and "\u{2605} FORBIDDEN SPELL") or (category == "SpellSkins" and "MYTHIC / FORBIDDEN") or "ONI", { font = OSW(Enum.FontWeight.Bold), size = 15, color = GOLD, sz = UDim2.fromOffset(CARD_W - 12, 24), pos = UDim2.fromOffset(6, 118), x = Enum.TextXAlignment.Center, z = 5 })
			text(card, "0.5%", { font = GOT(Enum.FontWeight.Bold), size = 10, color = Color3.fromRGB(224, 206, 168), sz = UDim2.fromOffset(CARD_W - 12, 16), pos = UDim2.fromOffset(6, 146), x = Enum.TextXAlignment.Center, z = 5 })
		elseif category == "SpellSkins" or category == "SpellUnlocks" then
			buildSpellArt(card, sk, UDim2.fromOffset(10, 10), UDim2.fromOffset(CARD_W - 20, 110), 5, category)
			local sp = sk and SpellData.SPELLS[sk.spell] or nil
			local spLbl = sp and (sp.name .. " \u{00B7} " .. sp.element) or (sk and sk.spell or "SPELL")
			text(card, spLbl:upper() .. (category == "SpellUnlocks" and " \u{00B7} SPELL" or ""), { font = GOT(Enum.FontWeight.Bold), size = 10, color = rMeta.color, sz = UDim2.fromOffset(CARD_W - 16, 14), pos = UDim2.fromOffset(8, 128), z = 5 })
			text(card, sk and sk.name:upper() or entry.skinId, { font = OSW(Enum.FontWeight.Medium), size = 16, color = C.BONE, sz = UDim2.fromOffset(CARD_W - 16, 22), pos = UDim2.fromOffset(8, 144), z = 5 })
		else
			local img = new("ImageLabel", {
				Position = UDim2.fromOffset(8, 8), Size = UDim2.fromOffset(CARD_W - 16, 114),
				BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 5, Parent = card,
			})
			if sk and sk.icon and sk.icon ~= "" then MenuKit.setIcon(img, sk.icon) end
			local wMeta = sk and CosmeticCatalog.getWeapon(sk.weapon)
			text(card, (wMeta and wMeta.name or (sk and sk.weapon or "")):upper(), { font = GOT(Enum.FontWeight.Bold), size = 10, color = rMeta.color, sz = UDim2.fromOffset(CARD_W - 16, 14), pos = UDim2.fromOffset(8, 128), z = 5 })
			text(card, sk and sk.name:upper() or entry.skinId, { font = OSW(Enum.FontWeight.Medium), size = 16, color = C.BONE, sz = UDim2.fromOffset(CARD_W - 16, 22), pos = UDim2.fromOffset(8, 144), z = 5 })
		end
		return card
	end

	local function populateIdleTape()
		clear(tape)
		local cDef = LootboxCatalog.getCase(selCaseId)
		if not cDef then return end
		local items = LootboxCatalog.allItemsInCase(cDef)
		if #items == 0 then return end
		for i = 1, 12 do
			local pick = items[((i - 1) % #items) + 1]
			buildReelTile(i, pick, false, cDef.category)
		end
		tape.Position = UDim2.fromOffset(14, 28)
	end

	refreshCaseUI = function(keepTape)
		local cDef = LootboxCatalog.getCase(selCaseId)
		if not cDef then return end
		for id, cc in pairs(caseCards) do
			local on = id == selCaseId
			cc.stroke.Transparency = on and 0.5 or 0.85
			cc.btn.BackgroundColor3 = on and C.ROW_ON or C.PANEL
			cc.btn.BackgroundTransparency = on and 0 or 0.12
			cc.btn.Edge.Visible = on
		end
		if not chest3D.rig or chest3D.rig.caseId ~= selCaseId then
			loadShowcaseChest(selCaseId)
		end

		clear(oddsRow)
		local pillW = math.floor((716 - (#cDef.odds - 1) * 8) / math.max(1, #cDef.odds))
		for idx, o in ipairs(cDef.odds) do
			local rm = LootboxCatalog.getRarity(o.rarity)
			local pill = frame(oddsRow, { Size = UDim2.fromOffset(pillW, 46), BackgroundColor3 = rm.bg, BackgroundTransparency = 0.1, LayoutOrder = idx, ZIndex = 5 })
			MenuKit.stroke(pill, rm.color, 0.35)
			text(pill, rm.short, { font = GOT(Enum.FontWeight.Bold), size = 9, color = rm.color, sz = UDim2.fromOffset(pillW - 6, 18), pos = UDim2.fromOffset(3, 4), x = Enum.TextXAlignment.Center, z = 6 })
			text(pill, string.format("%.1f%%", o.weight), { font = OSW(Enum.FontWeight.Bold), size = 17, color = C.BONE, sz = UDim2.fromOffset(pillW - 6, 20), pos = UDim2.fromOffset(3, 22), x = Enum.TextXAlignment.Center, z = 6 })
		end

		local isSpellTrack = (cDef.pityTrack == "Spell") or (cDef.category == "SpellSkins")
		local covLimit = LootboxCatalog.COVERT_PITY_LIMIT or 20
		local mytLimit = LootboxCatalog.MYTHIC_PITY_LIMIT or 60
		local covPity = tonumber(player:GetAttribute(isSpellTrack and "Lootbox_SpellPity" or "Lootbox_WeaponPity")) or 0
		local mytPity = tonumber(player:GetAttribute(isSpellTrack and "Lootbox_SpellMythicPity" or "Lootbox_WeaponMythicPity")) or 0
		local trackOpened = tonumber(player:GetAttribute(isSpellTrack and "Lootbox_SpellOpened" or "Lootbox_WeaponOpened")) or 0

		oddsTitle.Text = "CHANCES"
		pityLabel.Text = ("%s or better within %d more"):format(LootboxCatalog.getRarity("Covert").short, math.max(1, covLimit - covPity))
		mythicPityLabel.Text = ("%s guaranteed within %d more"):format(LootboxCatalog.getRarity("Mythic").short, math.max(1, mytLimit - mytPity))
		openedLabel.Text = ("OPENED  %d"):format(trackOpened)
		pityFill.Size = UDim2.fromScale(math.clamp(covPity / covLimit, 0, 1), 1)
		mythicFill.Size = UDim2.fromScale(math.clamp(mytPity / mytLimit, 0, 1), 1)
		hotPityBadge.Visible = (covPity >= covLimit - 4) or (mytPity >= mytLimit - 10)

		local yen = tonumber(player:GetAttribute("Yen")) or 0
		openBtn.Text = spinning and "OPENING" or ("OPEN    %s%s"):format(SYM, fmtYen(cDef.price))
		openBtn.BackgroundColor3 = (not spinning and yen >= cDef.price) and Color3.fromRGB(128, 24, 24) or Color3.fromRGB(48, 50, 56)

		local multiCost = cDef.price * 3
		multiBtn.Text = spinning and "..." or "OPEN 3"
		multiCostL.Text = SYM .. fmtYen(multiCost)
		multiBtn.BackgroundColor3 = (not spinning and yen >= multiCost) and Color3.fromRGB(46, 46, 47) or Color3.fromRGB(45, 45, 46)

		clear(gridScroll)
		local cat = cDef.category or "WeaponSkins"
		local items = LootboxCatalog.allItemsInCase(cDef)
		for idx, entry in ipairs(items) do
			local entryCat = entry.category or LootboxCatalog.resolveCategory(entry.skinId, cat)
			local sk = CosmeticCatalog.get(entryCat, entry.skinId)
			local rm = LootboxCatalog.getRarity(entry.rarity)
			if sk then
				local owned = isOwned(entryCat, sk.id)
				local stackCnt = (entryCat == "SpellUnlocks") and getCount("SpellScrolls", sk.id) or getCount(entryCat, sk.id)
				local card = new("TextButton", {
					Text = "", AutoButtonColor = false, LayoutOrder = idx,
					BackgroundColor3 = rm.bg, BackgroundTransparency = 0.25, BorderSizePixel = 0, ZIndex = 4, Parent = gridScroll,
				})
				local cst = MenuKit.stroke(card, rm.color, 0.45)
				frame(card, { Position = UDim2.new(0, 0, 1, -5), Size = UDim2.new(1, 0, 0, 5), BackgroundColor3 = rm.color, ZIndex = 6 })
				if entryCat == "SpellSkins" or entryCat == "SpellUnlocks" then
					buildSpellArt(card, sk, UDim2.fromOffset(10, 8), UDim2.fromOffset(224, 90), 5, entryCat)
					local sp = SpellData.SPELLS[sk.spell]
					local spLabel = sp and (sp.name .. " \u{00B7} " .. sp.element) or sk.spell
					text(card, spLabel:upper() .. "  \u{00B7}  " .. rm.short, { font = GOT(Enum.FontWeight.Bold), size = 9, color = rm.color, sz = UDim2.fromOffset(224, 14), pos = UDim2.fromOffset(10, 102), z = 5 })
				else
					local img = new("ImageLabel", {
						Position = UDim2.fromOffset(10, 8), Size = UDim2.fromOffset(224, 92),
						BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 5, Parent = card,
					})
					if sk.icon and sk.icon ~= "" then MenuKit.setIcon(img, sk.icon) end
					local wMeta = CosmeticCatalog.getWeapon(sk.weapon)
					text(card, (wMeta and wMeta.name or sk.weapon):upper() .. "  \u{00B7}  " .. rm.short, { font = GOT(Enum.FontWeight.Bold), size = 10, color = rm.color, sz = UDim2.fromOffset(224, 14), pos = UDim2.fromOffset(10, 102), z = 5 })
				end
				text(card, sk.name:upper(), { font = OSW(Enum.FontWeight.Medium), size = 17, color = C.BONE, sz = UDim2.fromOffset(224, 22), pos = UDim2.fromOffset(10, 118), z = 5 })
				if owned or stackCnt > 0 then
					local ownedTxt, pillCol, pillW = "OWNED", C.GREEN, 62
					if entryCat == "SpellUnlocks" then
						local lv = SpellData.level(player, sk.spell)
						if lv > 0 and stackCnt > 0 then
							ownedTxt = ("LV %d \u{00B7} +%d"):format(lv, stackCnt)
							pillCol, pillW = GOLD, 78
						elseif lv > 0 then
							ownedTxt = "LV " .. lv
						else
							ownedTxt = "SCROLL \u{00D7}" .. stackCnt
							pillCol, pillW = GOLD, 78
						end
					elseif stackCnt >= 2 then
						ownedTxt = "OWNED  \u{00D7}" .. stackCnt
						pillCol, pillW = GOLD, 78
					end
					local tag = frame(card, { Position = UDim2.new(1, -8, 0, 8), AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromOffset(pillW, 18), BackgroundColor3 = Color3.fromRGB(31, 31, 32), ZIndex = 8 })
					MenuKit.stroke(tag, pillCol, 0.2)
					text(tag, ownedTxt, { font = GOT(Enum.FontWeight.Bold), size = 9, color = pillCol, sz = UDim2.fromScale(1, 1), x = Enum.TextXAlignment.Center, z = 9 })
				end
				card.MouseEnter:Connect(function() MenuKit.sound(MenuKit.SND.hover, 0.1); cst.Transparency = 0.08 end)
				card.MouseLeave:Connect(function() cst.Transparency = 0.45 end)
				card.Activated:Connect(function()
					if spinning then return end
					MenuKit.sound(MenuKit.SND.click, 0.25)
					openRevealModal(sk.id, entry.rarity, false, false, 0, entryCat)
				end)
			end
		end
		if not spinning and not keepTape then populateIdleTape() end
	end

	for id, cc in pairs(caseCards) do
		cc.btn.Activated:Connect(function()
			if spinning or selCaseId == id then return end
			playSfx(GACHA_SFX.tick, 0.35, 1.15, 1.0)
			selCaseId = id
			refreshCaseUI()
		end)
	end

	-- =====================================================================
	-- SINGLE UNSEAL FLOW (3D CHEST UNBOXING -> CS2 SUSPENSE REEL -> 3D REVEAL)
	-- =====================================================================
	local function startSpin()
		if spinning or not lootboxRemote then return end
		local cDef = LootboxCatalog.getCase(selCaseId)
		if not cDef then return end
		local yen = tonumber(player:GetAttribute("Yen")) or 0
		if yen < cDef.price then
			say(("Need %s%s Yen to unseal %s."):format(SYM, fmtYen(cDef.price), cDef.name), C.RED)
			MenuKit.sound(MenuKit.SND.click, 0.3, 0.6)
			return
		end

		closeModal()
		multiModal.Visible = false
		spinning = true
		skipRequested = false
		skipBtn.Visible = true
		modeBtn.Visible = false
		openBtn.Text = "OPENING"
		reelStatus.Text = ""
		reelStatus.TextColor3 = GOLD
		reelTensionL.Text = ""

		local okCall, res = pcall(function() return lootboxRemote:InvokeServer("open", selCaseId) end)
		if not okCall or type(res) ~= "table" or not res.ok then
			spinning = false
			skipBtn.Visible = false
			modeBtn.Visible = true
			say(okCall and tostring(res and res.msg) or "Reliquary unavailable.", C.RED)
			refreshCaseUI()
			return
		end

		if res.cosmetics then
			syncOwned(res.cosmetics)
			onCosmeticUpdate(res.cosmetics)
		end

		local spinCat = res.category or cDef.category or "WeaponSkins"
		local winIdx = res.winIndex or LootboxCatalog.WIN_INDEX
		local reel = res.reel or {}

		-- Check if high rarity is on or adjacent to winIdx for near-miss heartbeat!
		local nearHigh = false
		for d = -1, 1 do
			local ent = reel[winIdx + d]
			if ent and (ent.rarity == "Covert" or ent.rarity == "Mythic" or ent.rarity == "Unknown") then
				nearHigh = true
			end
		end

		local function launchReel()
			clear(tape)
			local tileRefs = {}
			for i, entry in ipairs(reel) do
				tileRefs[i] = buildReelTile(i, entry, true, spinCat)
			end

			local subOff = tonumber(res.subOffset) or 0
			local viewCenterX = REEL_W * 0.5
			local targetCardCenter = (winIdx - 1) * STRIDE + CARD_W * 0.5 + subOff * CARD_W
			local startX = viewCenterX - (2.5 * STRIDE)
			local endX = viewCenterX - targetCardCenter
			local totalDist = endX - startX

			local duration = 5.4
			local t0 = os.clock()
			local lastSlot = -1
			local heartbeatPlayed = false

			local conn
			conn = RunService.RenderStepped:Connect(function()
				local u = skipRequested and 1 or math.clamp((os.clock() - t0) / duration, 0, 1)
				local ease = 1 - (1 - u) ^ 4.35
				local curX = startX + totalDist * ease
				tape.Position = UDim2.fromOffset(curX, 28)

				local centerWorldX = viewCenterX - curX
				local curSlot = math.floor(centerWorldX / STRIDE)
				if curSlot ~= lastSlot and not skipRequested then
					lastSlot = curSlot
					local pitch = 1.36 - ease * 0.56
					playSfx(GACHA_SFX.tick, 0.42, pitch, 0.8)
					needle.BackgroundColor3 = Color3.new(1, 1, 1)
					needleTop.Position = UDim2.new(0.5, -15, 0, 5)
					needleBot.Position = UDim2.new(0.5, -15, 1, -17)
					vfx.burst(reelFrame, viewCenterX, 18, GOLD, 2, 70, 55, 12, 220)
					task.delay(0.035, function()
						if needle.Parent then
							needle.BackgroundColor3 = GOLD
							needleTop.Position = UDim2.new(0.5, -15, 0, 2)
							needleBot.Position = UDim2.new(0.5, -15, 1, -14)
						end
					end)
				end

				-- Near-miss heartbeat + tension pulse during final slowdown
				if nearHigh and u >= 0.64 and u < 0.99 and not skipRequested then
					if not heartbeatPlayed then
						heartbeatPlayed = true
						playSfx(GACHA_SFX.heartbeat, 0.52, 1.08, 2.5)
						reelTensionL.Text = "SOMETHING RARE IS CLOSE"
						reelTensionL.TextColor3 = Color3.fromRGB(255, 92, 92)
					end
					local pulse = 0.5 + 0.5 * math.sin(os.clock() * 14)
					reelStroke.Color = GOLD:Lerp(Color3.fromRGB(235, 65, 65), pulse)
					reelStroke.Transparency = 0.1 + pulse * 0.25
				end

				if u >= 1 then
					conn:Disconnect()
					spinning = false
					skipBtn.Visible = false
					modeBtn.Visible = true
					reelStroke.Color = GOLD
					reelStroke.Transparency = 0.5
					reelTensionL.Text = ""

					local win = res.winner
					local winCat = LootboxCatalog.resolveCategory(win.skinId, win.category or spinCat)
					local rMeta = LootboxCatalog.getRarity(win.rarity)
					local isHigh = (win.rarity == "Covert" or win.rarity == "Mythic" or win.rarity == "Unknown")

					-- Winning tile spring pop + shockwave + flash
					local winCard = tileRefs[winIdx]
					if winCard and winCard.Parent then
						local sc = new("UIScale", { Scale = 1, Parent = winCard })
						tween(sc, 0.24, { Scale = 1.07 }, Enum.EasingStyle.Back)
					end
					reelFlash.BackgroundColor3 = rMeta.color
					reelFlash.BackgroundTransparency = isHigh and 0.16 or 0.34
					tween(reelFlash, 0.85, { BackgroundTransparency = 1 })
					vfx.ring(reelFrame, viewCenterX, 124, rMeta.color, 36, isHigh and 420 or 260, 0.55, 12)
					vfx.burst(reelFrame, viewCenterX, 124, rMeta.color, isHigh and 24 or 12, 260, 180, 12, 260)
					if isHigh then vfx.shake(reelFrame, reelBasePos, 8, 0.35) end
					playSfx(GACHA_SFX.sealBreak, 0.45, 1.15, 2.0)

					local winMeta = CosmeticCatalog.get(winCat, win.skinId)
					reelStatus.Text = "UNSEALED: " .. (winMeta and winMeta.name:upper() or win.skinId)
					reelStatus.TextColor3 = rMeta.color

					task.delay(skipRequested and 0.12 or 0.55, function()
						refreshCaseUI(true)
						openRevealModal(win.skinId, win.rarity, true, res.isNew, res.dupeYen, winCat, {
							spellLevel = res.spellLevel,
							storedAsScroll = res.storedAsScroll,
							stackCount = res.stackCount,
							salvageYen = res.salvageYen,
							hitMythicPity = res.hitMythicPity,
						})
					end)
				end
			end)
		end

		play3DChestUnboxing(selCaseId, res.winner and res.winner.rarity, 1, launchReel)
	end

	-- =====================================================================
	-- x3 MULTI-UNSEAL FLOW (3D CHEST UNBOX -> 3-CARD FLIP SHOWCASE!)
	-- =====================================================================
	local function startMultiSpin()
		if spinning or not lootboxRemote then return end
		local cDef = LootboxCatalog.getCase(selCaseId)
		if not cDef then return end
		local totalCost = cDef.price * 3
		local yen = tonumber(player:GetAttribute("Yen")) or 0
		if yen < totalCost then
			say(("Need %s%s Yen to unseal \u{00D7}3 %s."):format(SYM, fmtYen(totalCost), cDef.name), C.RED)
			MenuKit.sound(MenuKit.SND.click, 0.3, 0.6)
			return
		end

		closeModal()
		multiModal.Visible = false
		spinning = true
		skipRequested = false
		skipBtn.Visible = true
		modeBtn.Visible = false
		openBtn.Text = "OPENING"
		reelStatus.Text = ""
		reelStatus.TextColor3 = GOLD

		local okCall, res = pcall(function() return lootboxRemote:InvokeServer("openMulti", selCaseId) end)
		if not okCall or type(res) ~= "table" or not res.ok or not res.results or #res.results == 0 then
			spinning = false
			skipBtn.Visible = false
			modeBtn.Visible = true
			say(okCall and tostring(res and res.msg) or "Multi-unseal unavailable.", C.RED)
			refreshCaseUI()
			return
		end

		if res.cosmetics then
			syncOwned(res.cosmetics)
			onCosmeticUpdate(res.cosmetics)
		end

		-- Determine highest rarity among the 3 rolls for the center spotlight & chest tease!
		local bestIdx, bestOrder, bestRar = 1, 0, "MilSpec"
		for i, r in ipairs(res.results) do
			local rm = LootboxCatalog.getRarity(r.winner and r.winner.rarity or "MilSpec")
			if rm.order > bestOrder then
				bestOrder = rm.order
				bestIdx = i
				bestRar = rm.id
			end
		end

		-- Arrange slots so the highest rarity roll lands in the CENTER (slot 2) and flips LAST!
		local ordered = {}
		local others = {}
		for i, r in ipairs(res.results) do
			if i ~= bestIdx then table.insert(others, r) end
		end
		ordered[1] = others[1] or res.results[1]
		ordered[2] = res.results[bestIdx]
		ordered[3] = others[2] or res.results[#res.results]

		local function showMultiCards()
			clear(multiRow)
			multiUI.results = ordered
			multiUI.dupes = {}
			local totalDupeYen = 0
			for _, r in ipairs(ordered) do
				if not r.isNew then
					local win = r.winner
					local wCat = LootboxCatalog.resolveCategory(win.skinId, win.category or r.category)
					local sellCat = (wCat == "SpellUnlocks") and "SpellScrolls" or wCat
					table.insert(multiUI.dupes, { cat = sellCat, id = win.skinId, yen = r.salvageYen or LootboxCatalog.salvageValue(win.rarity) })
					totalDupeYen += (r.salvageYen or LootboxCatalog.salvageValue(win.rarity))
				end
			end

			multiTitleL.Text = track(cDef.name:upper() .. "  \u{00D7}3")
			multiSellAllBtn.Visible = (#multiUI.dupes > 0)
			multiSellAllBtn.Text = ("SELL %d DUPE%s (+%s%s)"):format(#multiUI.dupes, #multiUI.dupes == 1 and "" or "S", SYM, fmtYen(totalDupeYen))
			multiModal.Visible = true

			local cardSlots = {}
			for slotIdx = 1, #ordered do
				local r = ordered[slotIdx]
				local cx = (slotIdx - 1) * 378
				local holder = frame(multiRow, { Position = UDim2.fromOffset(cx, 0), Size = UDim2.fromOffset(352, 470), BackgroundTransparency = 1, ZIndex = 25 })
				local card = new("TextButton", {
					Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = Color3.fromRGB(24, 24, 25), BorderSizePixel = 0, ZIndex = 26, Parent = holder,
				})
				local st = MenuKit.stroke(card, GOLD, 0.25, 2)
				-- Sealed back face initially
				text(card, cDef.jp, { font = GOT(Enum.FontWeight.Bold), size = 18, color = cDef.accent, x = Enum.TextXAlignment.Center, sz = UDim2.new(1, 0, 0, 28), pos = UDim2.fromOffset(0, 150), z = 27 })
				text(card, "\u{5370}", { font = OSW(Enum.FontWeight.Bold), size = 86, color = GOLD, x = Enum.TextXAlignment.Center, sz = UDim2.new(1, 0, 0, 100), pos = UDim2.fromOffset(0, 188), z = 27 })
				text(card, "OPENING", { font = GOT(Enum.FontWeight.Bold), size = 12, color = C.SOFT, x = Enum.TextXAlignment.Center, sz = UDim2.new(1, 0, 0, 20), pos = UDim2.fromOffset(0, 310), z = 27 })
				cardSlots[slotIdx] = { holder = holder, card = card, stroke = st, res = r, cx = 36 + cx + 176 }
			end

			-- Flip order: Left (1) -> Right (3) -> CENTER FINALE (2)!
			local flipOrder = #ordered >= 3 and { 1, 3, 2 } or { 1, 2 }
			task.spawn(function()
				for stepIdx, sIdx in ipairs(flipOrder) do
					local slot = cardSlots[sIdx]
					if not slot or not multiModal.Visible then break end
					local r = slot.res
					local win = r.winner
					local winCat = LootboxCatalog.resolveCategory(win.skinId, win.category or r.category)
					local sk = CosmeticCatalog.get(winCat, win.skinId)
					local rm = LootboxCatalog.getRarity(win.rarity)
					local isHigh = (win.rarity == "Covert" or win.rarity == "Mythic" or win.rarity == "Unknown")

					if not skipRequested then
						task.wait(stepIdx == 1 and 0.18 or (isHigh and 0.55 or 0.34))
					end
					if not multiModal.Visible then break end

					-- Flip half 1: squeeze X to 0
					playSfx(GACHA_SFX.tick, 0.5, 0.85 + stepIdx * 0.14, 1.0)
					tween(slot.card, 0.11, { Size = UDim2.new(0.02, 0, 1, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
					task.wait(0.11)
					if not multiModal.Visible then break end

					-- Swap contents to revealed item!
					clear(slot.card)
					slot.card.BackgroundColor3 = rm.bg
					slot.stroke.Color = rm.color
					slot.stroke.Transparency = 0.05
					frame(slot.card, { Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = rm.color, ZIndex = 27 })
					frame(slot.card, { Position = UDim2.new(0, 0, 1, -6), Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = rm.color, ZIndex = 27 })
					text(slot.card, rm.name, { font = GOT(Enum.FontWeight.Bold), size = 12, color = rm.color, x = Enum.TextXAlignment.Center, sz = UDim2.new(1, -20, 0, 18), pos = UDim2.fromOffset(10, 18), z = 27 })

					if winCat == "SpellSkins" or winCat == "SpellUnlocks" then
						buildSpellArt(slot.card, sk, UDim2.fromOffset(22, 48), UDim2.fromOffset(308, 224), 27, winCat)
					else
						local img = new("ImageLabel", {
							Position = UDim2.fromOffset(18, 48), Size = UDim2.fromOffset(316, 224),
							BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 27, Parent = slot.card,
						})
						if sk and sk.icon and sk.icon ~= "" then MenuKit.setIcon(img, sk.icon) end
					end

					text(slot.card, (sk and sk.name or win.skinId):upper(), { font = OSW(Enum.FontWeight.Bold), size = 24, color = C.BONE, x = Enum.TextXAlignment.Center, wrap = true, sz = UDim2.fromOffset(320, 56), pos = UDim2.fromOffset(16, 286), z = 27 })
					local bdg = r.isNew and "NEW UNLOCK!" or (r.storedAsScroll and ("SCROLL \u{00D7}" .. (r.stackCount or 1)) or ("DUPE \u{00D7}" .. (r.stackCount or 2)))
					text(slot.card, bdg, { font = GOT(Enum.FontWeight.Bold), size = 13, color = r.isNew and C.GREEN or GOLD, x = Enum.TextXAlignment.Center, sz = UDim2.fromOffset(320, 22), pos = UDim2.fromOffset(16, 354), z = 27 })
					text(slot.card, "LOOK AT IT", { font = GOT(Enum.FontWeight.Bold), size = 10, color = C.SOFT, x = Enum.TextXAlignment.Center, sz = UDim2.fromOffset(320, 16), pos = UDim2.fromOffset(16, 424), z = 27 })

					slot.card.Activated:Connect(function()
						MenuKit.sound(MenuKit.SND.click, 0.25)
						openRevealModal(win.skinId, win.rarity, false, r.isNew, 0, winCat, {
							salvageYen = r.salvageYen, stackCount = r.stackCount,
						})
					end)

					-- Flip half 2: snap open + sparks & fanfare!
					tween(slot.card, 0.18, { Size = UDim2.fromScale(1, 1) }, Enum.EasingStyle.Back)
					vfx.burst(multiBox, slot.cx, 310, rm.color, isHigh and 34 or 14, 240, 240, 30, 320)
					if isHigh or stepIdx == #flipOrder then
						vfx.ring(multiBox, slot.cx, 310, rm.color, 40, isHigh and 420 or 260, 0.5, 30)
						rarityFanfare(win.rarity)
						if isHigh then vfx.shake(multiBox, multiBoxPos, 11, 0.36) end
					end
				end

				spinning = false
				skipBtn.Visible = false
				modeBtn.Visible = true
				refreshCaseUI(true)
			end)
		end

		play3DChestUnboxing(selCaseId, bestRar, 3, showMultiCards)
	end

	multiSellAllBtn.Activated:Connect(function()
		if not cosmeticRemote or #multiUI.dupes == 0 then return end
		local toSell = multiUI.dupes
		multiUI.dupes = {}
		multiSellAllBtn.Visible = false
		local earned = 0
		local lastSnap = nil
		for _, d in ipairs(toSell) do
			local ok, r = pcall(function() return cosmeticRemote:InvokeServer("salvage", d.cat, d.id) end)
			if ok and type(r) == "table" and r.ok then
				earned += (r.yen or d.yen or 0)
				if r.data then lastSnap = r.data end
			end
		end
		if lastSnap then syncOwned(lastSnap); onCosmeticUpdate(lastSnap) end
		if earned > 0 then
			playSfx(GACHA_SFX.rare, 0.55, 1.2, 3.0)
			vfx.floatText(multiBox, 206, 580, ("+%s%s"):format(SYM, fmtYen(earned)), GOLD, 34)
			say(("Sold duplicates for +%s%s!"):format(SYM, fmtYen(earned)), GOLD)
			refreshCaseUI(true)
		end
	end)

	openBtn.Activated:Connect(startSpin)
	multiBtn.Activated:Connect(startMultiSpin)
	modalAgainBtn.Activated:Connect(startSpin)
	multiAgainBtn.Activated:Connect(startMultiSpin)
	chestStage.Activated:Connect(function()
		if not spinning and not chest3D.dragMoved then
			startSpin()
		end
	end)
	skipBtn.Activated:Connect(function()
		if spinning then
			skipRequested = true
			MenuKit.sound(MenuKit.SND.click, 0.22)
		end
	end)

	-- =====================================================================
	-- UNIFIED 60FPS ANIMATION LOOP (3D Showcase Chest + Sunburst + Particles + Hot Pity)
	-- =====================================================================
	RunService.RenderStepped:Connect(function(dt)
		-- Update active UI celebration particles
		if #vfx.activeParticles > 0 then
			for i = #vfx.activeParticles, 1, -1 do
				local p = vfx.activeParticles[i]
				p.life += dt
				if p.life >= p.maxLife or not p.obj or not p.obj.Parent then
					if p.obj and p.obj.Parent then p.obj:Destroy() end
					table.remove(vfx.activeParticles, i)
				else
					p.vy += p.grav * dt
					p.x += p.vx * dt
					p.y += p.vy * dt
					p.obj.Position = UDim2.fromOffset(p.x, p.y)
					p.obj.Rotation += p.rotSpd * dt
					local u = p.life / p.maxLife
					p.obj.BackgroundTransparency = math.clamp(0.05 + u * u * 0.95, 0, 1)
				end
			end
		end

		if not parentFrame.Visible then return end
		local t = os.clock()

		-- Rotate reveal sunburst beams smoothly
		if modal.Visible and sunburstHolder.Visible then
			sunburstHolder.Rotation = (t * 18) % 360
		end

		-- Hot pity badge pulse
		if hotPityBadge.Visible then
			local pulse = 0.5 + 0.5 * math.sin(t * 6.5)
			hotPityBadge.BackgroundColor3 = Color3.fromRGB(72 + math.floor(pulse * 55), 34 + math.floor(pulse * 28), 10)
		end

		-- Animate 3D Showcase Reliquary Chest (gentle bob + showcase turn + hover peek!)
		if chest3D.rig and not unboxOverlay.Visible then
			local targetPeek = chest3D.hover and (9 + math.sin(t * 10) * 2.2) or 0
			chest3D.lidPeek += (targetPeek - chest3D.lidPeek) * math.min(1, dt * 10)
			local yaw = chest3D.dragging and chest3D.yaw or (chest3D.yaw + math.sin(t * 0.85) * 0.42)
			local bob = math.sin(t * 2.1) * 0.055
			local pitch = chest3D.hover and math.rad(4) or 0
			chest3D.rig.pose(CFrame.new(0, bob, 0) * CFrame.Angles(pitch, yaw, 0), chest3D.lidPeek, chest3D.hover and 28 or 0)
			chestGlowBg.BackgroundTransparency = chest3D.hover and 0.72 or (0.86 + math.sin(t * 2.4) * 0.05)
		end
	end)

	local controller = {}
	function controller.refresh(cosData)
		syncOwned(cosData)
		refreshCaseUI()
	end
	function controller.onHide()
		closeModal()
		multiModal.Visible = false
		unboxOverlay.Visible = false
	end
	function controller.isSpinning()
		return spinning
	end

	refreshCaseUI()
	return controller
end

return M

-- (ui 2) Dec 24 2026
