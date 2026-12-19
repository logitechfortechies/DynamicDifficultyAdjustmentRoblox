-- LobbyPvPClient (Sanctuary / Lobby only): 007-Style COMBAT SIMULATION Dossier UI & Minimal HUD
-- Zero floating clutter in the Sanctuary! Opens cleanly from the War Gong / Field Terminal [E].

local RS           = game:GetService("ReplicatedStorage")
local Players      = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UIS          = game:GetService("UserInputService")

local player = Players.LocalPlayer
local HG      = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local Remotes = HG:WaitForChild("Remotes")
local PlaceConfig = require(Modules:WaitForChild("PlaceConfig"))
if not PlaceConfig.isLobby() then return end

local Terrains  = require(Modules:WaitForChild("CombatSimTerrains"))
local pvpRemote = Remotes:WaitForChild("LobbyPvPEvent", 20)
if not pvpRemote then return end

local playerGui = player:WaitForChild("PlayerGui")

-- Sleek Tactical / Dark-Shrine Dossier Palette (Zero bulky cartoon borders!)
local C = {
	BG        = Color3.fromRGB(11, 12, 14),
	PANEL     = Color3.fromRGB(18, 20, 23),
	CARD      = Color3.fromRGB(24, 26, 30),
	CARD_HI   = Color3.fromRGB(34, 36, 42),
	LINE      = Color3.fromRGB(58, 60, 66),
	GOLD      = Color3.fromRGB(228, 186, 94),
	GOLD_DIM  = Color3.fromRGB(132, 108, 58),
	CRIMSON   = Color3.fromRGB(186, 48, 42),
	CRIMSON_D = Color3.fromRGB(92, 26, 24),
	GREEN     = Color3.fromRGB(72, 178, 112),
	TEXT      = Color3.fromRGB(236, 234, 228),
	MUTED     = Color3.fromRGB(142, 144, 150),
}

local RULES = {
	{ id = "ALL",    label = "ALL OUT" },
	{ id = "GUNS",   label = "GUNS ONLY" },
	{ id = "SPELLS", label = "SPELLS" },
	{ id = "MELEE",  label = "MELEE" },
}
local Z_MODES = {
	{ id = "MIXED",    label = "MIXED" },
	{ id = "SHAMBLER", label = "SHAMBLER" },
	{ id = "RUNNER",   label = "RUNNER" },
	{ id = "BRUTE",    label = "BRUTE" },
}
local H_MODES = {
	{ id = "JGSDF",  label = "JGSDF" },
	{ id = "KOBAN",  label = "POLICE/FIRE" },
	{ id = "SHRINE", label = "SANCTUARY" },
	{ id = "ALL",    label = "ALL ALLIES" },
}

local curState = {
	inPvP = false,
	rule = "ALL",
	stats = { kos = 0, deaths = 0, streak = 0, duelWins = 0 },
	cfg = { terrain = "SHRINE", zombieCount = 0, zombieMode = "MIXED", humanCount = 0, humanMode = "JGSDF", vehicleCount = 2, autoRespawn = true, pvpPlayers = true },
	liveZombies = 0, liveHumans = 0, liveVehicles = 2,
	leaderboard = {},
}
local selectedRule = "ALL"
local consoleOpen = false

-- Root ScreenGui
local gui = Instance.new("ScreenGui")
gui.Name = "LobbyPvPHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 18
gui.Parent = playerGui

local function corner(p, r) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 3); c.Parent = p end
local function stroke(p, col, th, tr) local s = Instance.new("UIStroke"); s.Color = col; s.Thickness = th or 1; s.Transparency = tr or 0; s.Parent = p; return s end

---------------------------------------------------------------------------
-- 1. Minimal Tactical Telemetry Strip (ONLY visible INSIDE Combat Simulation!)
---------------------------------------------------------------------------
local simBar = Instance.new("Frame")
simBar.Name = "SimTelemetryBar"
simBar.AnchorPoint = Vector2.new(0.5, 0)
simBar.Position = UDim2.new(0.5, 0, 0, 10)
simBar.Size = UDim2.fromOffset(600, 42)
simBar.BackgroundColor3 = C.BG
simBar.BackgroundTransparency = 0.22
simBar.Visible = false
simBar.Parent = gui
corner(simBar, 4); stroke(simBar, C.LINE, 1, 0.25)

-- Thin amber top accent line (clean RE / 007 tactical aesthetic)
local topAccent = Instance.new("Frame")
topAccent.Size = UDim2.new(1, 0, 0, 2)
topAccent.BackgroundColor3 = C.GOLD
topAccent.BorderSizePixel = 0
topAccent.Parent = simBar

local barMain = Instance.new("TextLabel")
barMain.Size = UDim2.new(1, -186, 0, 18)
barMain.Position = UDim2.fromOffset(12, 4)
barMain.BackgroundTransparency = 1
barMain.Font = Enum.Font.GothamBlack
barMain.TextXAlignment = Enum.TextXAlignment.Left
barMain.Text = "COMBAT SIMULATION  //  SHIMOKAWA TEMPLE"
barMain.TextColor3 = C.GOLD
barMain.TextSize = 12
barMain.Parent = simBar

local barSub = Instance.new("TextLabel")
barSub.Size = UDim2.new(1, -186, 0, 16)
barSub.Position = UDim2.fromOffset(12, 22)
barSub.BackgroundTransparency = 1
barSub.Font = Enum.Font.Code
barSub.TextXAlignment = Enum.TextXAlignment.Left
barSub.Text = "KOs: 0  STRK: 0  |  ZOM: 0  SQD: 0  HUMVEE: 2  |  FREE AMMO"
barSub.TextColor3 = C.TEXT
barSub.TextSize = 11
barSub.Parent = simBar

local btnBarSetup = Instance.new("TextButton")
btnBarSetup.Size = UDim2.fromOffset(88, 26)
btnBarSetup.Position = UDim2.new(1, -166, 0.5, -12)
btnBarSetup.BackgroundColor3 = C.CARD_HI
btnBarSetup.Font = Enum.Font.GothamBold
btnBarSetup.Text = "SIM SETUP"
btnBarSetup.TextColor3 = C.GOLD
btnBarSetup.TextSize = 11
btnBarSetup.Parent = simBar
corner(btnBarSetup, 3); stroke(btnBarSetup, C.GOLD_DIM, 1)

local btnBarExit = Instance.new("TextButton")
btnBarExit.Size = UDim2.fromOffset(66, 26)
btnBarExit.Position = UDim2.new(1, -72, 0.5, -12)
btnBarExit.BackgroundColor3 = C.CRIMSON_D
btnBarExit.Font = Enum.Font.GothamBold
btnBarExit.Text = "EXIT SIM"
btnBarExit.TextColor3 = C.TEXT
btnBarExit.TextSize = 11
btnBarExit.Parent = simBar
corner(btnBarExit, 3); stroke(btnBarExit, C.CRIMSON, 1, 0.3)

-- 1v1 Duel Opponent Bar (only shown during active 1v1 Honor Duel!)
local oppWrap = Instance.new("Frame")
oppWrap.Name = "DuelOpponentBar"
oppWrap.AnchorPoint = Vector2.new(0.5, 0)
oppWrap.Position = UDim2.new(0.5, 0, 0, 56)
oppWrap.Size = UDim2.fromOffset(310, 24)
oppWrap.BackgroundColor3 = C.BG
oppWrap.BackgroundTransparency = 0.2
oppWrap.Visible = false
oppWrap.Parent = gui
corner(oppWrap, 3); stroke(oppWrap, C.LINE, 1)

local oppFill = Instance.new("Frame")
oppFill.Size = UDim2.new(1, -4, 1, -4)
oppFill.Position = UDim2.fromOffset(2, 2)
oppFill.BackgroundColor3 = C.CRIMSON
oppFill.BorderSizePixel = 0
oppFill.Parent = oppWrap
corner(oppFill, 2)

local oppLbl = Instance.new("TextLabel")
oppLbl.Size = UDim2.fromScale(1, 1)
oppLbl.BackgroundTransparency = 1
oppLbl.Font = Enum.Font.GothamBold
oppLbl.Text = "OPPONENT 100 / 100"
oppLbl.TextColor3 = C.TEXT
oppLbl.TextSize = 11
oppLbl.ZIndex = 2
oppLbl.Parent = oppWrap

---------------------------------------------------------------------------
-- 2. Center Banner & Subtle Right-Side Kill Feed
---------------------------------------------------------------------------
local bannerLbl = Instance.new("TextLabel")
bannerLbl.Name = "SimBanner"
bannerLbl.AnchorPoint = Vector2.new(0.5, 0.5)
bannerLbl.Position = UDim2.new(0.5, 0, 0.26, 0)
bannerLbl.Size = UDim2.fromOffset(620, 56)
bannerLbl.BackgroundTransparency = 1
bannerLbl.Font = Enum.Font.GothamBlack
bannerLbl.Text = ""
bannerLbl.TextColor3 = C.GOLD
bannerLbl.TextStrokeTransparency = 0.25
bannerLbl.TextStrokeColor3 = Color3.new(0, 0, 0)
bannerLbl.TextSize = 32
bannerLbl.Visible = false
bannerLbl.Parent = gui

local bannerTok = 0
local function showBanner(txt, col, dur, sz)
	bannerTok += 1
	local tok = bannerTok
	bannerLbl.Text = txt
	bannerLbl.TextColor3 = col or C.GOLD
	bannerLbl.TextSize = sz or 28
	bannerLbl.TextTransparency = 0
	bannerLbl.TextStrokeTransparency = 0.2
	bannerLbl.Visible = true
	task.delay(dur or 2.0, function()
		if bannerTok ~= tok then return end
		local tw = TweenService:Create(bannerLbl, TweenInfo.new(0.45), { TextTransparency = 1, TextStrokeTransparency = 1 })
		tw:Play()
		tw.Completed:Wait()
		if bannerTok == tok then bannerLbl.Visible = false end
	end)
end

local feedFrame = Instance.new("Frame")
feedFrame.Name = "KillFeed"
feedFrame.AnchorPoint = Vector2.new(1, 0)
feedFrame.Position = UDim2.new(1, -16, 0, 62)
feedFrame.Size = UDim2.fromOffset(290, 140)
feedFrame.BackgroundTransparency = 1
feedFrame.Parent = gui
local feedLayout = Instance.new("UIListLayout")
feedLayout.SortOrder = Enum.SortOrder.LayoutOrder
feedLayout.Padding = UDim.new(0, 4)
feedLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
feedLayout.Parent = feedFrame

local feedSeq = 0
local function pushKillFeed(attacker, weapon, victim, streak)
	if not curState.inPvP then return end
	feedSeq += 1
	local row = Instance.new("TextLabel")
	row.LayoutOrder = -feedSeq
	row.Size = UDim2.fromOffset(286, 22)
	row.BackgroundColor3 = C.BG
	row.BackgroundTransparency = 0.28
	row.Font = Enum.Font.Code
	local stTxt = (streak and streak >= 2) and (" [" .. streak .. "x]") or ""
	row.Text = string.format(" %s [%s] %s%s ", attacker, weapon, victim, stTxt)
	row.TextColor3 = C.TEXT
	row.TextSize = 11
	row.TextXAlignment = Enum.TextXAlignment.Right
	row.Parent = feedFrame
	corner(row, 3); stroke(row, C.LINE, 1, 0.35)
	while #feedFrame:GetChildren() > 5 do
		local oldest
		for _, ch in ipairs(feedFrame:GetChildren()) do
			if ch:IsA("TextLabel") and (not oldest or ch.LayoutOrder > oldest.LayoutOrder) then oldest = ch end
		end
		if oldest then oldest:Destroy() else break end
	end
	task.delay(4.8, function()
		if not row.Parent then return end
		local tw = TweenService:Create(row, TweenInfo.new(0.4), { TextTransparency = 1, BackgroundTransparency = 1 })
		tw:Play()
		tw.Completed:Wait()
		if row.Parent then row:Destroy() end
	end)
end

---------------------------------------------------------------------------
-- 3. 1v1 Honor Duel Invite Toast
---------------------------------------------------------------------------
local inviteBox = Instance.new("Frame")
inviteBox.Name = "DuelInvite"
inviteBox.AnchorPoint = Vector2.new(0.5, 1)
inviteBox.Position = UDim2.new(0.5, 0, 1, -126)
inviteBox.Size = UDim2.fromOffset(390, 88)
inviteBox.BackgroundColor3 = C.BG
inviteBox.BackgroundTransparency = 0.08
inviteBox.Visible = false
inviteBox.Parent = gui
corner(inviteBox, 5); stroke(inviteBox, C.GOLD, 1.5)

local invTitle = Instance.new("TextLabel")
invTitle.Size = UDim2.new(1, -20, 0, 22); invTitle.Position = UDim2.fromOffset(10, 8)
invTitle.BackgroundTransparency = 1; invTitle.Font = Enum.Font.GothamBlack; invTitle.Text = "COMBAT SIMULATION // 1v1 DUEL INVITE"
invTitle.TextColor3 = C.GOLD; invTitle.TextSize = 13; invTitle.Parent = inviteBox

local invSub = Instance.new("TextLabel")
invSub.Size = UDim2.new(1, -20, 0, 18); invSub.Position = UDim2.fromOffset(10, 30)
invSub.BackgroundTransparency = 1; invSub.Font = Enum.Font.GothamMedium; invSub.Text = ""
invSub.TextColor3 = C.TEXT; invSub.TextSize = 12; invSub.Parent = inviteBox

local invAccept = Instance.new("TextButton")
invAccept.Size = UDim2.fromOffset(165, 26); invAccept.Position = UDim2.fromOffset(18, 54)
invAccept.BackgroundColor3 = Color3.fromRGB(36, 108, 64); invAccept.Font = Enum.Font.GothamBold; invAccept.Text = "ACCEPT DUEL"; invAccept.TextColor3 = C.TEXT; invAccept.TextSize = 12; invAccept.Parent = inviteBox
corner(invAccept, 3)

local invDecline = Instance.new("TextButton")
invDecline.Size = UDim2.fromOffset(165, 26); invDecline.Position = UDim2.new(1, -183, 0, 54)
invDecline.BackgroundColor3 = C.CRIMSON_D; invDecline.Font = Enum.Font.GothamBold; invDecline.Text = "DECLINE"; invDecline.TextColor3 = C.TEXT; invDecline.TextSize = 12; invDecline.Parent = inviteBox
corner(invDecline, 3)

invAccept.MouseButton1Click:Connect(function() inviteBox.Visible = false; pvpRemote:FireServer({ action = "respondInvite", accept = true }) end)
invDecline.MouseButton1Click:Connect(function() inviteBox.Visible = false; pvpRemote:FireServer({ action = "respondInvite", accept = false }) end)

---------------------------------------------------------------------------
-- 4. 007 COMBAT SIMULATOR DOSSIER MODAL (760x530, clean 2-column briefing)
---------------------------------------------------------------------------
local modal = Instance.new("Frame")
modal.Name = "CombatSimModal"
modal.AnchorPoint = Vector2.new(0.5, 0.5)
modal.Position = UDim2.fromScale(0.5, 0.5)
modal.Size = UDim2.fromOffset(760, 535)
modal.BackgroundColor3 = C.BG
modal.BackgroundTransparency = 0.04
modal.Visible = false
modal.Parent = gui
corner(modal, 6); stroke(modal, C.GOLD_DIM, 1.5)

local mHead = Instance.new("Frame")
mHead.Size = UDim2.new(1, 0, 0, 48)
mHead.BackgroundColor3 = C.PANEL
mHead.BorderSizePixel = 0
mHead.Parent = modal
corner(mHead, 6)

local mAccent = Instance.new("Frame")
mAccent.Size = UDim2.new(1, 0, 0, 2)
mAccent.BackgroundColor3 = C.GOLD
mAccent.BorderSizePixel = 0
mAccent.Parent = mHead

local mTitle = Instance.new("TextLabel")
mTitle.Size = UDim2.new(1, -110, 0, 24); mTitle.Position = UDim2.fromOffset(16, 6)
mTitle.BackgroundTransparency = 1; mTitle.Font = Enum.Font.GothamBlack; mTitle.TextXAlignment = Enum.TextXAlignment.Left
mTitle.Text = "COMBAT SIMULATION  //  TACTICAL PROVING COMPLEX"
mTitle.TextColor3 = C.GOLD; mTitle.TextSize = 15; mTitle.Parent = mHead

local mSub = Instance.new("TextLabel")
mSub.Size = UDim2.new(1, -110, 0, 16); mSub.Position = UDim2.fromOffset(16, 28)
mSub.BackgroundTransparency = 1; mSub.Font = Enum.Font.Code; mSub.TextXAlignment = Enum.TextXAlignment.Left
mSub.Text = "280x280 MULTI-TERRAIN ARENA  •  ZERO AMMO / ITEM LOSS"
mSub.TextColor3 = C.MUTED; mSub.TextSize = 11; mSub.Parent = mHead

local mClose = Instance.new("TextButton")
mClose.Size = UDim2.fromOffset(30, 30); mClose.Position = UDim2.new(1, -40, 0, 9)
mClose.BackgroundColor3 = C.CARD; mClose.Font = Enum.Font.GothamBlack; mClose.Text = "X"; mClose.TextColor3 = C.TEXT; mClose.TextSize = 14; mClose.Parent = mHead
corner(mClose, 3); stroke(mClose, C.LINE, 1)

local function sectionLabel(parent, txt, y)
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(1, -16, 0, 18); l.Position = UDim2.fromOffset(8, y)
	l.BackgroundTransparency = 1; l.Font = Enum.Font.GothamBlack; l.TextXAlignment = Enum.TextXAlignment.Left
	l.Text = txt; l.TextColor3 = C.GOLD; l.TextSize = 11; l.Parent = parent
	return l
end

-- LEFT COLUMN: TERRAIN SELECTOR (5 Maps) + VEHICLE POOL (HUMVEES)
local leftCol = Instance.new("Frame")
leftCol.Size = UDim2.new(0.46, -18, 1, -114)
leftCol.Position = UDim2.fromOffset(14, 58)
leftCol.BackgroundColor3 = C.PANEL
leftCol.Parent = modal
corner(leftCol, 5); stroke(leftCol, C.LINE, 1, 0.35)

sectionLabel(leftCol, "01 // SELECT ARENA TERRAIN (280x280)", 8)

local terrainBtns = {}
for idx, tid in ipairs(Terrains.ORDER) do
	local meta = Terrains.META[tid]
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, -16, 0, 52)
	b.Position = UDim2.fromOffset(8, 30 + (idx - 1) * 57)
	b.BackgroundColor3 = C.CARD
	b.Text = ""
	b.Parent = leftCol
	corner(b, 4)
	local st = stroke(b, C.LINE, 1, 0.25)

	local tName = Instance.new("TextLabel")
	tName.Size = UDim2.new(1, -16, 0, 18); tName.Position = UDim2.fromOffset(10, 6)
	tName.BackgroundTransparency = 1; tName.Font = Enum.Font.GothamBlack; tName.TextXAlignment = Enum.TextXAlignment.Left
	tName.Text = string.format("0%d  %s", idx, meta.name); tName.TextColor3 = C.TEXT; tName.TextSize = 12; tName.Parent = b

	local tTag = Instance.new("TextLabel")
	tTag.Size = UDim2.fromOffset(108, 16); tTag.Position = UDim2.new(1, -116, 0, 6)
	tTag.BackgroundTransparency = 1; tTag.Font = Enum.Font.Code; tTag.TextXAlignment = Enum.TextXAlignment.Right
	tTag.Text = meta.tag; tTag.TextColor3 = C.GOLD; tTag.TextSize = 10; tTag.Parent = b

	local tDesc = Instance.new("TextLabel")
	tDesc.Size = UDim2.new(1, -20, 0, 22); tDesc.Position = UDim2.fromOffset(10, 25)
	tDesc.BackgroundTransparency = 1; tDesc.Font = Enum.Font.Gotham; tDesc.TextXAlignment = Enum.TextXAlignment.Left
	tDesc.TextWrapped = true; tDesc.Text = meta.desc; tDesc.TextColor3 = C.MUTED; tDesc.TextSize = 10; tDesc.Parent = b

	terrainBtns[tid] = { btn = b, stroke = st, title = tName }
	b.MouseButton1Click:Connect(function()
		pvpRemote:FireServer({ action = "setTerrain", terrain = tid })
	end)
end

-- Vehicles sub-section inside Left Column bottom
sectionLabel(leftCol, "02 // VEHICLES — DRIVEABLE JGSDF HUMVEES", 322)
local vehBtns = {}
for i, cnt in ipairs({ 0, 1, 2, 4 }) do
	local vb = Instance.new("TextButton")
	vb.Size = UDim2.new(0.24, -6, 0, 30)
	vb.Position = UDim2.new((i - 1) * 0.245, 8, 0, 344)
	vb.BackgroundColor3 = C.CARD; vb.Font = Enum.Font.GothamBold
	vb.Text = cnt == 0 and "NONE" or (cnt .. "x HUMVEE")
	vb.TextColor3 = C.TEXT; vb.TextSize = 11; vb.Parent = leftCol
	corner(vb, 4); local st = stroke(vb, C.LINE, 1)
	vehBtns[cnt] = { btn = vb, stroke = st }
	vb.MouseButton1Click:Connect(function()
		pvpRemote:FireServer({ action = "configureSim", vehicleCount = cnt })
	end)
end
local btnRespawnVeh = Instance.new("TextButton")
btnRespawnVeh.Size = UDim2.new(1, -16, 0, 28); btnRespawnVeh.Position = UDim2.fromOffset(8, 382)
btnRespawnVeh.BackgroundColor3 = C.CARD_HI; btnRespawnVeh.Font = Enum.Font.GothamBold
btnRespawnVeh.Text = "RESET / RESPAWN ALL HUMVEES"; btnRespawnVeh.TextColor3 = C.GOLD; btnRespawnVeh.TextSize = 11; btnRespawnVeh.Parent = leftCol
corner(btnRespawnVeh, 4); stroke(btnRespawnVeh, C.GOLD_DIM, 1)
btnRespawnVeh.MouseButton1Click:Connect(function() pvpRemote:FireServer({ action = "respawnVehicles" }) end)

-- RIGHT COLUMN: HOSTILE ZOMBIES, ALLY-BASED HOSTILE HUMANS, RULES & OPERATORS
local rightCol = Instance.new("Frame")
rightCol.Size = UDim2.new(0.54, -18, 1, -114)
rightCol.Position = UDim2.new(0.46, 4, 0, 58)
rightCol.BackgroundColor3 = C.PANEL
rightCol.Parent = modal
corner(rightCol, 5); stroke(rightCol, C.LINE, 1, 0.35)

local function makeChipRow(parent, y, items, onPick)
	local map = {}
	local n = #items
	for i, it in ipairs(items) do
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(1 / n, -6, 0, 26)
		b.Position = UDim2.new((i - 1) / n, 8 - ((i - 1) * 4 / n), 0, y)
		b.BackgroundColor3 = C.CARD; b.Font = Enum.Font.GothamBold
		b.Text = it.label; b.TextColor3 = C.TEXT; b.TextSize = 10; b.Parent = parent
		corner(b, 3); local st = stroke(b, C.LINE, 1)
		map[it.id] = { btn = b, stroke = st }
		b.MouseButton1Click:Connect(function() onPick(it.id) end)
	end
	return map
end

-- 03 // Hostile Zombies (EnemyBrain)
sectionLabel(rightCol, "03 // HOSTILE ZOMBIES (ANOMALY AI)", 8)
local zModeBtns = makeChipRow(rightCol, 28, Z_MODES, function(id)
	pvpRemote:FireServer({ action = "configureSim", zombieMode = id })
end)
local zCountBtns = makeChipRow(rightCol, 58, {
	{ id = 0, label = "0 ZOM" }, { id = 2, label = "2" }, { id = 4, label = "4" }, { id = 6, label = "6" }, { id = 8, label = "8 HORDE" },
}, function(cnt)
	pvpRemote:FireServer({ action = "configureSim", zombieCount = cnt })
end)

-- 04 // Hostile Humans (AllyService Templates & Guns!)
sectionLabel(rightCol, "04 // HOSTILE HUMANS (ALLY SERVICE SQUADS)", 94)
local hModeBtns = makeChipRow(rightCol, 114, H_MODES, function(id)
	pvpRemote:FireServer({ action = "configureSim", humanMode = id })
end)
local hCountBtns = makeChipRow(rightCol, 144, {
	{ id = 0, label = "0 SQD" }, { id = 2, label = "2" }, { id = 4, label = "4" }, { id = 6, label = "6" }, { id = 8, label = "8 SQUAD" },
}, function(cnt)
	pvpRemote:FireServer({ action = "configureSim", humanCount = cnt })
end)

-- 05 // Rules & Combat Mode Toggles
sectionLabel(rightCol, "05 // SIMULATION RULES & WEAPON FILTER", 180)
local ruleBtns = makeChipRow(rightCol, 200, RULES, function(id)
	selectedRule = id
	pvpRemote:FireServer({ action = "setRule", rule = id })
end)

local btnTogglePvP = Instance.new("TextButton")
btnTogglePvP.Size = UDim2.new(0.35, -8, 0, 28); btnTogglePvP.Position = UDim2.fromOffset(8, 234)
btnTogglePvP.BackgroundColor3 = C.CARD_HI; btnTogglePvP.Font = Enum.Font.GothamBold
btnTogglePvP.Text = "PLAYERS: FFA PVP"; btnTogglePvP.TextColor3 = C.TEXT; btnTogglePvP.TextSize = 10; btnTogglePvP.Parent = rightCol
corner(btnTogglePvP, 3); local stPvP = stroke(btnTogglePvP, C.GOLD_DIM, 1)

local btnToggleResp = Instance.new("TextButton")
btnToggleResp.Size = UDim2.new(0.34, -6, 0, 28); btnToggleResp.Position = UDim2.new(0.35, 4, 0, 234)
btnToggleResp.BackgroundColor3 = C.CARD_HI; btnToggleResp.Font = Enum.Font.GothamBold
btnToggleResp.Text = "AUTO-RESPAWN: ON"; btnToggleResp.TextColor3 = C.GREEN; btnToggleResp.TextSize = 10; btnToggleResp.Parent = rightCol
corner(btnToggleResp, 3); local stResp = stroke(btnToggleResp, C.LINE, 1)

local btnClearBots = Instance.new("TextButton")
btnClearBots.Size = UDim2.new(0.31, -8, 0, 28); btnClearBots.Position = UDim2.new(0.69, 2, 0, 234)
btnClearBots.BackgroundColor3 = C.CRIMSON_D; btnClearBots.Font = Enum.Font.GothamBold
btnClearBots.Text = "CLEAR HOSTILES"; btnClearBots.TextColor3 = C.TEXT; btnClearBots.TextSize = 10; btnClearBots.Parent = rightCol
corner(btnClearBots, 3); stroke(btnClearBots, C.CRIMSON, 1, 0.35)

btnTogglePvP.MouseButton1Click:Connect(function()
	pvpRemote:FireServer({ action = "configureSim", pvpPlayers = not (curState.cfg and curState.cfg.pvpPlayers == true) })
end)
btnToggleResp.MouseButton1Click:Connect(function()
	pvpRemote:FireServer({ action = "configureSim", autoRespawn = not (curState.cfg and curState.cfg.autoRespawn == true) })
end)
btnClearBots.MouseButton1Click:Connect(function()
	pvpRemote:FireServer({ action = "clearHostiles" })
end)

-- 06 // Lobby Operators (1v1 Challenges & Live Simulation Scoreboard)
sectionLabel(rightCol, "06 // OPERATORS & 1v1 DUELS", 272)
local opScroll = Instance.new("ScrollingFrame")
opScroll.Size = UDim2.new(1, -16, 1, -300)
opScroll.Position = UDim2.fromOffset(8, 294)
opScroll.BackgroundColor3 = C.BG
opScroll.BackgroundTransparency = 0.25
opScroll.ScrollBarThickness = 4
opScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
opScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
opScroll.Parent = rightCol
corner(opScroll, 4); stroke(opScroll, C.LINE, 1, 0.4)
local opLayout = Instance.new("UIListLayout"); opLayout.Padding = UDim.new(0, 4); opLayout.Parent = opScroll

-- BOTTOM FOOTER ACTIONS (Deploy / Exit)
local btnDeploy = Instance.new("TextButton")
btnDeploy.Size = UDim2.new(0.62, -16, 0, 38)
btnDeploy.Position = UDim2.new(0, 14, 1, -48)
btnDeploy.BackgroundColor3 = C.CRIMSON
btnDeploy.Font = Enum.Font.GothamBlack
btnDeploy.Text = "DEPLOY INTO COMBAT SIMULATION"
btnDeploy.TextColor3 = C.TEXT
btnDeploy.TextSize = 14
btnDeploy.Parent = modal
corner(btnDeploy, 4); stroke(btnDeploy, C.GOLD, 1.3)

local btnReturn = Instance.new("TextButton")
btnReturn.Size = UDim2.new(0.38, -16, 0, 38)
btnReturn.Position = UDim2.new(0.62, 4, 1, -48)
btnReturn.BackgroundColor3 = C.CARD
btnReturn.Font = Enum.Font.GothamBold
btnReturn.Text = "CLOSE TERMINAL"
btnReturn.TextColor3 = C.TEXT
btnReturn.TextSize = 13
btnReturn.Parent = modal
corner(btnReturn, 4); stroke(btnReturn, C.LINE, 1)

---------------------------------------------------------------------------
-- Sync & Refresh UI
---------------------------------------------------------------------------
local function isUiBlocked()
	local mg = playerGui:FindFirstChild("MainMenuGui")
	if mg and mg:IsA("ScreenGui") and mg.Enabled then return true end
	return _G.MENU_OPEN == true or _G.HUB_OPEN == true
		or player:GetAttribute("InRoulette") == true
		or player:GetAttribute("InGame") == true
end

local function setConsoleOpen(open)
	if open and isUiBlocked() then return end
	consoleOpen = open
	if open then gui.Enabled = true end
	modal.Visible = open
	_G.FORCE_MOUSE_DEFAULT = open and true or nil
	if open then
		UIS.MouseBehavior = Enum.MouseBehavior.Default
		UIS.MouseIconEnabled = true
	end
end

local function highlightMap(map, activeKey, activeBg)
	for id, pair in pairs(map) do
		local on = (id == activeKey)
		pair.btn.BackgroundColor3 = on and (activeBg or C.CRIMSON_D) or C.CARD
		pair.stroke.Color = on and C.GOLD or C.LINE
	end
end

local function refreshConsole()
	local cfg = curState.cfg or {}
	highlightMap(terrainBtns, cfg.terrain or "SHRINE", C.CARD_HI)
	highlightMap(vehBtns, cfg.vehicleCount or 0, C.CRIMSON_D)
	highlightMap(zModeBtns, cfg.zombieMode or "MIXED", C.CRIMSON_D)
	highlightMap(zCountBtns, cfg.zombieCount or 0, C.CRIMSON_D)
	highlightMap(hModeBtns, cfg.humanMode or "JGSDF", C.CRIMSON_D)
	highlightMap(hCountBtns, cfg.humanCount or 0, C.CRIMSON_D)
	highlightMap(ruleBtns, selectedRule, C.CRIMSON_D)

	local isPvP = (cfg.pvpPlayers ~= false)
	btnTogglePvP.Text = isPvP and "PLAYERS: FFA PVP" or "PLAYERS: CO-OP"
	btnTogglePvP.TextColor3 = isPvP and C.GOLD or C.GREEN
	stPvP.Color = isPvP and C.GOLD_DIM or C.GREEN

	local isAuto = (cfg.autoRespawn ~= false)
	btnToggleResp.Text = isAuto and "AUTO-RESPAWN: ON" or "AUTO-RESPAWN: OFF"
	btnToggleResp.TextColor3 = isAuto and C.GREEN or C.MUTED

	btnDeploy.Text = curState.inPvP and "RESUME SIMULATION" or "DEPLOY INTO COMBAT SIMULATION"
	btnReturn.Text = curState.inPvP and "RETURN TO SANCTUARY" or "CLOSE TERMINAL"

	for _, ch in ipairs(opScroll:GetChildren()) do if not ch:IsA("UIListLayout") then ch:Destroy() end end
	for i, r in ipairs(curState.leaderboard or {}) do
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -6, 0, 28)
		row.BackgroundColor3 = (r.userId == player.UserId) and C.CARD_HI or C.CARD
		row.Parent = opScroll
		corner(row, 3)
		local nm = Instance.new("TextLabel")
		nm.Size = UDim2.new(1, -92, 1, 0); nm.Position = UDim2.fromOffset(8, 0)
		nm.BackgroundTransparency = 1; nm.Font = Enum.Font.Code; nm.TextXAlignment = Enum.TextXAlignment.Left
		nm.Text = string.format("#%d %-12s KO:%-2d STRK:%d%s", i, string.sub(r.name, 1, 12), r.kos, r.bestStreak, r.inPvP and " [SIM]" or "")
		nm.TextColor3 = (r.userId == player.UserId) and C.GOLD or C.TEXT; nm.TextSize = 11; nm.Parent = row
		if r.userId ~= player.UserId then
			local dBtn = Instance.new("TextButton")
			dBtn.Size = UDim2.fromOffset(78, 22); dBtn.Position = UDim2.new(1, -82, 0.5, -11)
			dBtn.BackgroundColor3 = C.CRIMSON; dBtn.Font = Enum.Font.GothamBold; dBtn.Text = "1v1 DUEL"
			dBtn.TextColor3 = C.TEXT; dBtn.TextSize = 10; dBtn.Parent = row
			corner(dBtn, 3)
			dBtn.MouseButton1Click:Connect(function()
				pvpRemote:FireServer({ action = "challenge", targetUserId = r.userId, rule = selectedRule })
				setConsoleOpen(false)
			end)
		end
	end
end

local function refreshHud()
	local blocked = isUiBlocked()
	gui.Enabled = not blocked
	if blocked and consoleOpen then
		consoleOpen = false
		modal.Visible = false
		_G.FORCE_MOUSE_DEFAULT = nil
	end
	local inSim = curState.inPvP == true
	simBar.Visible = inSim and not blocked

	if inSim then
		local cfg = curState.cfg or {}
		local tMeta = Terrains.META[cfg.terrain or "SHRINE"] or Terrains.META.SHRINE
		if curState.duel then
			barMain.Text = string.format("1v1 HONOR DUEL (%d - %d)  //  %s", curState.duel.myScore or 0, curState.duel.oppScore or 0, tMeta.name)
		else
			barMain.Text = string.format("COMBAT SIMULATION  //  %s  (%s)", tMeta.name, cfg.pvpPlayers ~= false and "PVP" or "CO-OP")
		end
		local s = curState.stats or {}
		barSub.Text = string.format("KOs:%d  STRK:%d  |  ZOM:%d  SQD:%d  HUMVEE:%d  |  FREE AMMO",
			s.kos or 0, s.streak or 0, curState.liveZombies or 0, curState.liveHumans or 0, curState.liveVehicles or 0)
	end

	if inSim and curState.duel and not blocked then
		oppWrap.Visible = true
		local pct = math.clamp((curState.duel.hp or 0) / math.max(1, curState.duel.maxHp or 100), 0, 1)
		oppFill.Size = UDim2.new(pct, -4, 1, -4)
		oppLbl.Text = string.format("%s   %d / %d HP", curState.duel.name or "OPPONENT", curState.duel.hp or 0, curState.duel.maxHp or 100)
	else
		oppWrap.Visible = false
	end

	if consoleOpen then refreshConsole() end
end

-- Controls
mClose.MouseButton1Click:Connect(function() setConsoleOpen(false) end)
btnBarSetup.MouseButton1Click:Connect(function() pvpRemote:FireServer({ action = "openConsole" }) end)
btnBarExit.MouseButton1Click:Connect(function() setConsoleOpen(false); pvpRemote:FireServer({ action = "leaveArena" }) end)
btnDeploy.MouseButton1Click:Connect(function()
	setConsoleOpen(false)
	if not curState.inPvP then pvpRemote:FireServer({ action = "enterArena" }) end
end)
btnReturn.MouseButton1Click:Connect(function()
	setConsoleOpen(false)
	if curState.inPvP then pvpRemote:FireServer({ action = "leaveArena" }) end
end)

UIS.InputBegan:Connect(function(input, gp)
	if gp then return end
	if consoleOpen and input.KeyCode == Enum.KeyCode.Escape then
		setConsoleOpen(false)
	elseif input.KeyCode == Enum.KeyCode.M and curState.inPvP and not isUiBlocked() then
		if consoleOpen then
			setConsoleOpen(false)
		else
			pvpRemote:FireServer({ action = "openConsole" })
		end
	end
end)

-- Server Messages
pvpRemote.OnClientEvent:Connect(function(msg)
	if type(msg) ~= "table" then return end
	if msg.kind == "state" then
		curState = msg
		if msg.rule then selectedRule = msg.rule end
		refreshHud()
	elseif msg.kind == "openConsole" then
		curState = msg
		if msg.rule then selectedRule = msg.rule end
		setConsoleOpen(true)
		refreshConsole()
	elseif msg.kind == "killFeed" then
		pushKillFeed(msg.attacker, msg.weapon, msg.victim, msg.streak)
	elseif msg.kind == "koBanner" then
		showBanner(msg.text, msg.win and C.GOLD or C.CRIMSON, 2.2, 26)
	elseif msg.kind == "countdown" then
		if msg.count and msg.count > 0 then
			showBanner(string.format("ROUND %d  —  %d", msg.round or 1, msg.count), C.GOLD, 0.9, 44)
		else
			showBanner("ENGAGE!", C.CRIMSON, 1.1, 48)
		end
	elseif msg.kind == "duelEnd" then
		showBanner("CHAMPION: " .. tostring(msg.winnerName), C.GOLD, 3.2, 32)
	elseif msg.kind == "toast" then
		showBanner(tostring(msg.text or ""), C.GOLD, 2.2, 22)
	elseif msg.kind == "invite" then
		invSub.Text = string.format("%s challenges you to %s (First to 3)", tostring(msg.fromName), tostring(msg.ruleLabel or "ALL OUT"))
		inviteBox.Visible = true
		local exp = os.clock() + (msg.timeout or 20)
		task.delay(msg.timeout or 20, function()
			if inviteBox.Visible and os.clock() >= exp - 0.1 then inviteBox.Visible = false end
		end)
	end
end)

player:GetAttributeChangedSignal("InRoulette"):Connect(function()
	if player:GetAttribute("InRoulette") == true and consoleOpen then setConsoleOpen(false) end
	refreshHud()
end)
player:GetAttributeChangedSignal("InPvP"):Connect(function()
	curState.inPvP = player:GetAttribute("InPvP") == true
	refreshHud()
end)
task.spawn(function()
	while true do
		task.wait(0.35)
		refreshHud()
	end
end)

