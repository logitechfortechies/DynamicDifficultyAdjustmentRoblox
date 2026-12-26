-- TradeUI (client, ReplicatedStorage.HorrorGame.Modules)
-- Sanctuary Player-to-Player Trading Post for Weapon Skins, Spell Skins, Gacha Spell Scrolls & Yen.
-- Upgraded with custom Studio Trade SFX, animated slot pop-in & shimmer, live offer fairness meter,
-- physical Japanese Hanko Wax Seal Stamps, escalating 4s countdown ticks, and ceremonial Pact Sealed celebration!

local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService      = game:GetService("SoundService")

local player = Players.LocalPlayer
local HG     = ReplicatedStorage:WaitForChild("HorrorGame")
local Mods   = HG:WaitForChild("Modules")
local Remotes = HG:WaitForChild("Remotes")

local MenuKit         = require(Mods:WaitForChild("MenuKit"))
local WardInfo        = require(Mods:WaitForChild("WardInfo"))
local CosmeticCatalog = require(Mods:WaitForChild("CosmeticCatalog"))
local LootboxCatalog  = require(Mods:WaitForChild("LootboxCatalog"))
local SpellData       = require(Mods:WaitForChild("SpellData"))

local C = table.clone(MenuKit.C)
C.AMBER = Color3.fromRGB(192, 44, 40)
local GOLD = Color3.fromRGB(206, 174, 116)
local frame, text, new, tween = MenuKit.frame, MenuKit.text, MenuKit.new, MenuKit.tween
local OSW, GOT = MenuKit.oswald, MenuKit.gotham
local SYM = WardInfo.Currency.symbol
local fmtYen = WardInfo.formatYen

local TRADE_SFX = {
	slotSnap      = "rbxassetid://126230622101574",
	sealLock      = "rbxassetid://124483618065804",
	countdownTick = "rbxassetid://110456077023812",
	pactComplete  = "rbxassetid://110634996543457",
}

local function playTradeSfx(id, vol, speed, life)
	if not id or id == "" then return end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = vol or 0.48
	s.PlaybackSpeed = speed or 1
	local grp = SoundService:FindFirstChild("TLN_Master")
	if grp and grp:IsA("SoundGroup") then s.SoundGroup = grp end
	s.Parent = SoundService
	s:Play()
	s.Ended:Once(function() if s.Parent then s:Destroy() end end)
	task.delay(life or 6.0, function() if s.Parent then s:Destroy() end end)
end

local function track(s)
	local out = {}
	for _, cp in utf8.codes(s) do table.insert(out, utf8.char(cp)) end
	return table.concat(out, "\u{2009}")
end

local function lookupMeta(cat, id)
	if cat == "Weapons" then -- an admin weapon itself (ItemRegistryData admin = true)
		local reg = require(game:GetService("ReplicatedStorage").HorrorGame.Modules.ItemRegistry).get(id)
		return reg and { name = reg.name, rarity = "Admin", desc = reg.description } or nil
	end
	if cat == "SpellScrolls" then
		return CosmeticCatalog.get("SpellUnlocks", id)
	end
	return CosmeticCatalog.get(cat, id)
end

local function computeOfferValue(offer)
	if type(offer) ~= "table" then return 0 end
	local total = tonumber(offer.yen) or 0
	for _, it in ipairs(offer.items or {}) do
		local meta = lookupMeta(it.category, it.id)
		local val = LootboxCatalog.salvageValue(meta and meta.rarity or "MilSpec")
		total += val * (tonumber(it.qty) or 1)
	end
	return total
end

local function offerSignatureMap(items)
	local m = {}
	for _, it in ipairs(items or {}) do
		m[tostring(it.category) .. ":" .. tostring(it.id)] = tonumber(it.qty) or 1
	end
	return m
end

local M = {}

function M.mount(parentFrame, callbacks)
	callbacks = callbacks or {}
	local say = callbacks.say or function() end
	local onCosmeticUpdate = callbacks.onCosmeticUpdate or function() end
	local onInviteBadge = callbacks.onInviteBadge or function() end

	local tradeRemote = Remotes:WaitForChild("TradeRemote", 15)
	local tradeEvent  = Remotes:WaitForChild("TradeEvent", 15)

	local cosState = { owned = {}, counts = { WeaponSkins = {}, SpellSkins = {}, SpellScrolls = {}, Weapons = {} } }
	local activeSession = nil
	local pendingInvites = {}
	local onlinePlayers = {}
	local vaultFilter = "ALL"
	local busy = false

	-- VFX state tracker
	local fx = {
		particles = {},
		prevMyMap = {},
		prevTheirMap = {},
		prevMyLocked = false,
		prevTheirLocked = false,
		prevStatus = "idle",
		lastCdSec = -1,
	}

	local function spawnParticles(parent, cx, cy, colA, colB, count, sx, sy, z)
		for i = 1, count do
			local ang = math.random() * math.pi * 2
			local spd = 0.25 + math.random() * 0.85
			local sz = math.random(5, 12)
			local dot = frame(parent, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(cx, cy),
				Size = UDim2.fromOffset(sz, sz),
				Rotation = math.random(0, 89),
				BackgroundColor3 = (i % 2 == 0) and colA or (colB or GOLD),
				BackgroundTransparency = 0.05,
				ZIndex = z or 24,
			})
			if i % 3 == 0 then MenuKit.corner(dot, UDim.new(1, 0)) end
			table.insert(fx.particles, {
				obj = dot, x = cx, y = cy,
				vx = math.cos(ang) * sx * spd,
				vy = math.sin(ang) * sy * spd - 90,
				rotSpd = (math.random() * 2 - 1) * 280,
				life = 0, maxLife = 0.5 + math.random() * 0.6,
			})
		end
	end

	local function spawnRing(parent, cx, cy, col, r0, r1, dur, z)
		local r = frame(parent, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(cx, cy),
			Size = UDim2.fromOffset(r0, r0),
			BackgroundTransparency = 1, ZIndex = z or 24,
		})
		MenuKit.corner(r, UDim.new(1, 0))
		local st = MenuKit.stroke(r, col, 0.08, 3)
		tween(r, dur, { Size = UDim2.fromOffset(r1, r1) }, Enum.EasingStyle.Quart)
		tween(st, dur, { Transparency = 1, Thickness = 1 })
		task.delay(dur + 0.05, function() if r.Parent then r:Destroy() end end)
	end

	local function shakeGui(obj, basePos, mag, dur)
		if not obj or not obj.Parent then return end
		local t0 = os.clock()
		task.spawn(function()
			while obj.Parent do
				local el = os.clock() - t0
				if el >= dur then obj.Position = basePos; return end
				local d = 1 - el / dur
				obj.Position = UDim2.new(basePos.X.Scale, basePos.X.Offset + (math.random() * 2 - 1) * mag * d, basePos.Y.Scale, basePos.Y.Offset + (math.random() * 2 - 1) * mag * d)
				RunService.RenderStepped:Wait()
			end
		end)
	end

	local function clear(f)
		for _, c in ipairs(f:GetChildren()) do
			if c:IsA("GuiObject") and not c:GetAttribute("KeepChild") then c:Destroy() end
		end
	end

	local function panel(parent, pos, sz, z)
		local p = frame(parent, { Position = pos, Size = sz, BackgroundColor3 = C.INK, BackgroundTransparency = 0.16, ZIndex = z or 2 })
		MenuKit.stroke(p, C.LINE, 0.72)
		return p
	end

	local function makeBtn(parent, label, pos, sz, bg, col, z)
		local b = new("TextButton", {
			Text = label, AutoButtonColor = false, FontFace = OSW(Enum.FontWeight.Bold), TextSize = 15,
			TextColor3 = col or C.BONE, BackgroundColor3 = bg or Color3.fromRGB(44, 46, 52),
			BackgroundTransparency = 0.08, BorderSizePixel = 0, Position = pos, Size = sz, ZIndex = z or 5, Parent = parent,
		})
		local st = MenuKit.stroke(b, C.LINE, 0.55)
		b.MouseEnter:Connect(function() MenuKit.sound(MenuKit.SND.hover, 0.1); st.Transparency = 0.18 end)
		b.MouseLeave:Connect(function() st.Transparency = 0.55 end)
		return b, st
	end

	-- =====================================================================
	-- TOP HEADER BAR
	-- =====================================================================
	local head = panel(parentFrame, UDim2.fromOffset(40, 0), UDim2.fromOffset(1840, 84), 2)
	frame(head, { Size = UDim2.fromOffset(48, 3), BackgroundColor3 = GOLD, ZIndex = 3 })
	text(head, track("SANCTUARY TRADING POST"), { font = OSW(Enum.FontWeight.Bold), size = 30, color = C.BONE, sz = UDim2.fromOffset(560, 36), pos = UDim2.fromOffset(26, 10), z = 3 })
	text(head, "PLAYER-TO-PLAYER EXCHANGE  \u{00B7}  WEAPON SKINS, SPELL SKINS, GACHA SPELL SCROLLS & YEN  \u{00B7}  4S ANTI-SCAM HANKO LOCK", { font = GOT(Enum.FontWeight.Bold), size = 10, color = C.DIM, sz = UDim2.fromOffset(1020, 16), pos = UDim2.fromOffset(28, 52), z = 3 })
	local headStatusL = text(head, "SANCTUARY ONLINE: 0 SURVIVORS", { font = OSW(Enum.FontWeight.Medium), size = 20, color = GOLD, sz = UDim2.fromOffset(480, 28), pos = UDim2.fromOffset(1814, 28), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 3 })

	-- =====================================================================
	-- LEFT COLUMN: INCOMING INVITES + ONLINE SANCTUARY SURVIVORS
	-- =====================================================================
	local leftCol = panel(parentFrame, UDim2.fromOffset(40, 98), UDim2.fromOffset(410, 704), 2)
	frame(leftCol, { Size = UDim2.fromOffset(40, 2), BackgroundColor3 = C.AMBER, ZIndex = 3 })
	text(leftCol, track("INCOMING REQUESTS"), { font = OSW(Enum.FontWeight.Medium), size = 19, color = GOLD, sz = UDim2.fromOffset(360, 24), pos = UDim2.fromOffset(18, 14), z = 3 })
	local invScroll = new("ScrollingFrame", {
		Position = UDim2.fromOffset(14, 46), Size = UDim2.fromOffset(382, 186), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 4, ScrollBarImageColor3 = GOLD, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 3, Parent = leftCol,
	})
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = invScroll })

	frame(leftCol, { Position = UDim2.fromOffset(14, 244), Size = UDim2.fromOffset(382, 1), BackgroundColor3 = C.LINE, BackgroundTransparency = 0.72, ZIndex = 3 })
	text(leftCol, track("SURVIVORS IN SANCTUARY"), { font = OSW(Enum.FontWeight.Medium), size = 19, color = C.BONE, sz = UDim2.fromOffset(270, 24), pos = UDim2.fromOffset(18, 258), z = 3 })
	local refreshPlayersBtn = makeBtn(leftCol, "REFRESH", UDim2.fromOffset(308, 254), UDim2.fromOffset(88, 28), Color3.fromRGB(36, 37, 41), C.SOFT, 5)
	refreshPlayersBtn.TextSize = 12
	local playersScroll = new("ScrollingFrame", {
		Position = UDim2.fromOffset(14, 294), Size = UDim2.fromOffset(382, 396), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 4, ScrollBarImageColor3 = C.LINE, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 3, Parent = leftCol,
	})
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = playersScroll })

	-- =====================================================================
	-- CENTER COLUMN: ACTIVE TRADE TABLE + VALUE FAIRNESS METER + HANKO SEALS
	-- =====================================================================
	local centerBasePos = UDim2.fromOffset(466, 98)
	local centerCol = panel(parentFrame, centerBasePos, UDim2.fromOffset(760, 704), 2)
	frame(centerCol, { Size = UDim2.fromOffset(44, 2), BackgroundColor3 = GOLD, ZIndex = 3 })

	local idleBox = frame(centerCol, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3 })
	text(idleBox, "\u{5951}\u{7D04}", { font = OSW(Enum.FontWeight.Bold), size = 54, color = Color3.fromRGB(168, 52, 46), sz = UDim2.fromOffset(680, 62), pos = UDim2.fromOffset(40, 108), x = Enum.TextXAlignment.Center, z = 4 })
	text(idleBox, track("NO ACTIVE TRADE"), { font = OSW(Enum.FontWeight.Bold), size = 34, color = C.BONE, sz = UDim2.fromOffset(680, 42), pos = UDim2.fromOffset(40, 174), x = Enum.TextXAlignment.Center, z = 4 })
	text(idleBox, "Select any survivor on the left to send a trade invite, or accept an incoming request.\n\n1. Click items in your Tradable Vault (right) to offer up to 6 Weapon Skins, Spell Skins, or Gacha Spell Scrolls plus Yen.\n2. Both players click LOCK OFFER to stamp their Hanko wax seal and start the 4-second anti-scam verification countdown.\n3. Any change to either offer immediately breaks both seals.\n4. Click CONFIRM TRADE after the countdown to execute an atomic, disconnect-safe Sanctuary Pact!", {
		size = 15, color = C.SOFT, wrap = true, y = Enum.TextYAlignment.Top,
		sz = UDim2.fromOffset(640, 220), pos = UDim2.fromOffset(60, 232), x = Enum.TextXAlignment.Center, z = 4,
	})
	local idleVaultNote = text(idleBox, "", { font = GOT(Enum.FontWeight.Bold), size = 12, color = GOLD, sz = UDim2.fromOffset(640, 24), pos = UDim2.fromOffset(60, 468), x = Enum.TextXAlignment.Center, z = 4 })

	local activeBox = frame(centerCol, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 3 })

	-- MY OFFER HALF
	local myHeadL = text(activeBox, "YOUR OFFER (CLICK SLOT TO REMOVE)", { font = OSW(Enum.FontWeight.Medium), size = 18, color = C.BONE, sz = UDim2.fromOffset(440, 24), pos = UDim2.fromOffset(18, 12), z = 4 })
	local myStateL = text(activeBox, "EDITING", { font = GOT(Enum.FontWeight.Bold), size = 12, color = C.DIM, sz = UDim2.fromOffset(220, 20), pos = UDim2.fromOffset(742, 14), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 4 })
	local myGridHolder = frame(activeBox, { Position = UDim2.fromOffset(18, 40), Size = UDim2.fromOffset(724, 174), BackgroundColor3 = Color3.fromRGB(10, 12, 16), BackgroundTransparency = 0.2, ClipsDescendants = true, ZIndex = 4 })
	local myGridStroke = MenuKit.stroke(myGridHolder, C.LINE, 0.7, 1.5)
	local myGrid = frame(myGridHolder, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 4 })
	new("UIGridLayout", { CellSize = UDim2.fromOffset(230, 77), CellPadding = UDim2.fromOffset(10, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = myGrid })
	new("UIPadding", { PaddingLeft = UDim.new(0, 7), PaddingTop = UDim.new(0, 6), Parent = myGrid })

	-- Japanese Hanko Wax Seal Stamp for MY OFFER
	local mySealBadge = frame(myGridHolder, {
		Name = "MyHankoSeal", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.84, 0, 0.5, 0),
		Size = UDim2.fromOffset(152, 54), Rotation = -8, BackgroundColor3 = Color3.fromRGB(118, 22, 24),
		BackgroundTransparency = 0.08, Visible = false, ZIndex = 12,
	})
	local mySealScale = new("UIScale", { Scale = 1, Parent = mySealBadge })
	MenuKit.stroke(mySealBadge, GOLD, 0.08, 2.5)
	text(mySealBadge, "\u{5370} \u{00B7} LOCKED", { font = OSW(Enum.FontWeight.Bold), size = 24, color = GOLD, x = Enum.TextXAlignment.Center, sz = UDim2.fromScale(1, 1), z = 13 })

	-- My Yen Row
	text(activeBox, "OFFER YEN:", { font = GOT(Enum.FontWeight.Bold), size = 12, color = GOLD, sz = UDim2.fromOffset(96, 32), pos = UDim2.fromOffset(18, 222), z = 4 })
	local yenInput = new("TextBox", {
		Text = "0", PlaceholderText = "0", ClearTextOnFocus = false, FontFace = OSW(Enum.FontWeight.Bold), TextSize = 18,
		TextColor3 = GOLD, BackgroundColor3 = Color3.fromRGB(14, 16, 22), BorderSizePixel = 0,
		Position = UDim2.fromOffset(114, 222), Size = UDim2.fromOffset(176, 32), ZIndex = 5, Parent = activeBox,
	})
	MenuKit.stroke(yenInput, GOLD, 0.5)
	local setYenBtn = makeBtn(activeBox, "SET YEN", UDim2.fromOffset(298, 222), UDim2.fromOffset(104, 32), Color3.fromRGB(44, 46, 50), GOLD, 5)
	setYenBtn.TextSize = 14
	local myYenActiveL = text(activeBox, "OFFERING: \u{00A5}0", { font = OSW(Enum.FontWeight.Medium), size = 17, color = GOLD, sz = UDim2.fromOffset(310, 32), pos = UDim2.fromOffset(742, 222), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 4 })

	-- LIVE OFFER VALUE FAIRNESS METER (Center Divider, Y = 262..292)
	local valBar = frame(activeBox, { Position = UDim2.fromOffset(18, 262), Size = UDim2.fromOffset(724, 28), BackgroundColor3 = Color3.fromRGB(14, 16, 23), BackgroundTransparency = 0.12, ZIndex = 4 })
	MenuKit.stroke(valBar, GOLD, 0.62)
	local myValL = text(valBar, "YOUR VALUE: \u{00A5}0", { font = GOT(Enum.FontWeight.Bold), size = 11, color = GOLD, sz = UDim2.fromOffset(230, 16), pos = UDim2.fromOffset(10, 2), z = 5 })
	local fairTagL = text(valBar, "EVEN EXCHANGE", { font = GOT(Enum.FontWeight.Bold), size = 10, color = C.GREEN, x = Enum.TextXAlignment.Center, sz = UDim2.fromOffset(220, 16), pos = UDim2.fromOffset(252, 2), z = 5 })
	local theirValL = text(valBar, "PARTNER VALUE: \u{00A5}0", { font = GOT(Enum.FontWeight.Bold), size = 11, color = Color3.fromRGB(138, 176, 194), x = Enum.TextXAlignment.Right, sz = UDim2.fromOffset(230, 16), pos = UDim2.new(1, -10, 0, 2), anchor = Vector2.new(1, 0), z = 5 })
	local fairTrack = frame(valBar, { Position = UDim2.fromOffset(10, 20), Size = UDim2.fromOffset(704, 4), BackgroundColor3 = Color3.fromRGB(96, 124, 138), ZIndex = 5 })
	local fairMyFill = frame(fairTrack, { Size = UDim2.fromScale(0.5, 1), BackgroundColor3 = GOLD, ZIndex = 6 })

	-- THEIR OFFER HALF
	local theirHeadL = text(activeBox, "PARTNER'S OFFER", { font = OSW(Enum.FontWeight.Medium), size = 18, color = Color3.fromRGB(138, 176, 194), sz = UDim2.fromOffset(440, 24), pos = UDim2.fromOffset(18, 298), z = 4 })
	local theirStateL = text(activeBox, "EDITING", { font = GOT(Enum.FontWeight.Bold), size = 12, color = C.DIM, sz = UDim2.fromOffset(220, 20), pos = UDim2.fromOffset(742, 300), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 4 })
	local theirGridHolder = frame(activeBox, { Position = UDim2.fromOffset(18, 326), Size = UDim2.fromOffset(724, 174), BackgroundColor3 = Color3.fromRGB(10, 12, 16), BackgroundTransparency = 0.2, ClipsDescendants = true, ZIndex = 4 })
	local theirGridStroke = MenuKit.stroke(theirGridHolder, C.LINE, 0.7, 1.5)
	local theirGrid = frame(theirGridHolder, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 4 })
	new("UIGridLayout", { CellSize = UDim2.fromOffset(230, 77), CellPadding = UDim2.fromOffset(10, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = theirGrid })
	new("UIPadding", { PaddingLeft = UDim.new(0, 7), PaddingTop = UDim.new(0, 6), Parent = theirGrid })

	-- Japanese Hanko Wax Seal Stamp for PARTNER OFFER
	local theirSealBadge = frame(theirGridHolder, {
		Name = "TheirHankoSeal", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.84, 0, 0.5, 0),
		Size = UDim2.fromOffset(152, 54), Rotation = 7, BackgroundColor3 = Color3.fromRGB(22, 74, 108),
		BackgroundTransparency = 0.08, Visible = false, ZIndex = 12,
	})
	local theirSealScale = new("UIScale", { Scale = 1, Parent = theirSealBadge })
	MenuKit.stroke(theirSealBadge, Color3.fromRGB(138, 176, 194), 0.08, 2.5)
	text(theirSealBadge, "\u{5370} \u{00B7} LOCKED", { font = OSW(Enum.FontWeight.Bold), size = 24, color = Color3.fromRGB(176, 202, 214), x = Enum.TextXAlignment.Center, sz = UDim2.fromScale(1, 1), z = 13 })

	local theirYenL = text(activeBox, "PARTNER YEN OFFER: \u{00A5}0", { font = OSW(Enum.FontWeight.Bold), size = 17, color = GOLD, sz = UDim2.fromOffset(724, 26), pos = UDim2.fromOffset(18, 504), z = 4 })

	-- ANTI-SCAM STATUS + ACTION BAR
	local statusBox = frame(activeBox, { Position = UDim2.fromOffset(18, 536), Size = UDim2.fromOffset(724, 72), BackgroundColor3 = Color3.fromRGB(14, 16, 22), BackgroundTransparency = 0.1, ZIndex = 4 })
	local statusStroke = MenuKit.stroke(statusBox, C.LINE, 0.5, 1.5)
	local tradeStatusL = text(statusBox, "ADD ITEMS FROM YOUR VAULT ON THE RIGHT, THEN LOCK YOUR OFFER.", { font = GOT(Enum.FontWeight.Bold), size = 12, color = C.SOFT, sz = UDim2.fromOffset(700, 34), pos = UDim2.fromOffset(12, 8), x = Enum.TextXAlignment.Center, wrap = true, z = 5 })
	local cdTrack = frame(statusBox, { Position = UDim2.fromOffset(18, 50), Size = UDim2.fromOffset(688, 10), BackgroundColor3 = C.FAINT, ZIndex = 5 })
	local cdFill = frame(cdTrack, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GOLD, ZIndex = 6 })

	local lockBtn, lockStroke = makeBtn(activeBox, "LOCK OFFER", UDim2.fromOffset(18, 622), UDim2.fromOffset(234, 62), Color3.fromRGB(44, 46, 50), C.BONE, 5)
	local confirmBtn, confirmStroke = makeBtn(activeBox, "CONFIRM TRADE", UDim2.fromOffset(263, 622), UDim2.fromOffset(234, 62), Color3.fromRGB(36, 42, 46), C.DIM, 5)
	local cancelBtn = makeBtn(activeBox, "CANCEL TRADE", UDim2.fromOffset(508, 622), UDim2.fromOffset(234, 62), Color3.fromRGB(122, 28, 28), C.BONE, 5)
	lockBtn.TextSize = 20; confirmBtn.TextSize = 20; cancelBtn.TextSize = 18

	-- =====================================================================
	-- RIGHT COLUMN: YOUR TRADABLE VAULT (SKINS + SPELL SCROLLS)
	-- =====================================================================
	local rightCol = panel(parentFrame, UDim2.fromOffset(1242, 98), UDim2.fromOffset(638, 704), 2)
	frame(rightCol, { Size = UDim2.fromOffset(40, 2), BackgroundColor3 = Color3.fromRGB(138, 176, 194), ZIndex = 3 })
	text(rightCol, track("YOUR TRADABLE VAULT"), { font = OSW(Enum.FontWeight.Medium), size = 19, color = C.BONE, sz = UDim2.fromOffset(360, 24), pos = UDim2.fromOffset(18, 14), z = 3 })
	local vaultHintL = text(rightCol, "CLICK ANY ITEM TO ADD TO TRADE OFFER", { font = GOT(Enum.FontWeight.Bold), size = 10, color = C.DIM, sz = UDim2.fromOffset(420, 14), pos = UDim2.fromOffset(18, 40), z = 3 })

	local filterBtns = {}
	local FILTERS = {
		{ id = "ALL", label = "ALL" },
		{ id = "WeaponSkins", label = "WEAPONS" },
		{ id = "SpellSkins", label = "SPELLS" },
		{ id = "SpellScrolls", label = "SCROLLS" },
	}
	for i, fl in ipairs(FILTERS) do
		local fb = makeBtn(rightCol, fl.label, UDim2.fromOffset(18 + (i - 1) * 152, 62), UDim2.fromOffset(144, 30), i == 1 and Color3.fromRGB(128, 24, 24) or Color3.fromRGB(34, 36, 44), C.BONE, 5)
		fb.TextSize = 13
		filterBtns[fl.id] = fb
	end

	local vaultScroll = new("ScrollingFrame", {
		Position = UDim2.fromOffset(14, 102), Size = UDim2.fromOffset(610, 588), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 4, ScrollBarImageColor3 = GOLD, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 3, Parent = rightCol,
	})
	new("UIGridLayout", { CellSize = UDim2.fromOffset(292, 86), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = vaultScroll })

	-- =====================================================================
	-- CEREMONIAL "SANCTUARY PACT SEALED" COMPLETION OVERLAY (ZIndex 28)
	-- =====================================================================
	local pactOverlay = frame(parentFrame, {
		Name = "PactSealedOverlay", Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(5, 7, 10), BackgroundTransparency = 0.14, Visible = false, ZIndex = 28,
	})
	local pactCard = frame(pactOverlay, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.49),
		Size = UDim2.fromOffset(960, 560), BackgroundColor3 = Color3.fromRGB(12, 16, 20), BackgroundTransparency = 0.03, ZIndex = 29,
	})
	local pactScale = new("UIScale", { Scale = 1, Parent = pactCard })
	MenuKit.stroke(pactCard, GOLD, 0.1, 2.5)
	frame(pactCard, { Size = UDim2.new(1, 0, 0, 5), BackgroundColor3 = GOLD, ZIndex = 30 })
	frame(pactCard, { Position = UDim2.new(0, 0, 1, -5), Size = UDim2.new(1, 0, 0, 5), BackgroundColor3 = C.GREEN, ZIndex = 30 })

	local pactSealChip = frame(pactCard, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(480, 22), Size = UDim2.fromOffset(196, 32), BackgroundColor3 = Color3.fromRGB(110, 24, 26), ZIndex = 30 })
	MenuKit.stroke(pactSealChip, GOLD, 0.1, 1.5)
	text(pactSealChip, "\u{5951}\u{7D04}\u{6210}\u{7ACB}  \u{00B7}  PACT SEALED", { font = GOT(Enum.FontWeight.Bold), size = 11, color = GOLD, x = Enum.TextXAlignment.Center, sz = UDim2.fromScale(1, 1), z = 31 })

	local pactTitleL = text(pactCard, track("SANCTUARY PACT SEALED"), { font = OSW(Enum.FontWeight.Bold), size = 40, color = GOLD, x = Enum.TextXAlignment.Center, sz = UDim2.fromOffset(900, 48), pos = UDim2.fromOffset(30, 62), z = 30 })
	local pactSubL = text(pactCard, "ATOMIC EXCHANGE COMPLETED", { font = GOT(Enum.FontWeight.Bold), size = 14, color = C.GREEN, x = Enum.TextXAlignment.Center, sz = UDim2.fromOffset(900, 22), pos = UDim2.fromOffset(30, 114), z = 30 })

	local pactGrid = frame(pactCard, { Position = UDim2.fromOffset(36, 154), Size = UDim2.fromOffset(888, 306), BackgroundColor3 = Color3.fromRGB(9, 11, 16), BackgroundTransparency = 0.25, ZIndex = 30 })
	MenuKit.stroke(pactGrid, C.LINE, 0.65)
	new("UIGridLayout", { CellSize = UDim2.fromOffset(280, 86), CellPadding = UDim2.fromOffset(12, 12), SortOrder = Enum.SortOrder.LayoutOrder, Parent = pactGrid })
	new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingTop = UDim.new(0, 12), Parent = pactGrid })

	local pactOkBtn = makeBtn(pactCard, "CONTINUE", UDim2.fromOffset(340, 480), UDim2.fromOffset(280, 54), Color3.fromRGB(128, 24, 24), C.BONE, 31)
	pactOkBtn.TextSize = 20
	pactOkBtn.Activated:Connect(function()
		MenuKit.sound(MenuKit.SND.click, 0.25)
		pactOverlay.Visible = false
	end)

	local function showPactSealedOverlay(payload)
		clear(pactGrid)
		pactTitleL.Text = track("SANCTUARY PACT SEALED")
		pactSubL.Text = ("EXCHANGE COMPLETED WITH %s"):format(tostring(payload.partnerName or "SURVIVOR"):upper())

		local items = payload.receivedItems or {}
		local recYen = tonumber(payload.receivedYen) or 0
		local shown = 0

		for _, it in ipairs(items) do
			shown += 1
			local meta = lookupMeta(it.category, it.id)
			local rm = LootboxCatalog.getRarity(meta and meta.rarity or "MilSpec")
			local c = frame(pactGrid, { BackgroundColor3 = rm.bg, BackgroundTransparency = 0.12, LayoutOrder = shown, ZIndex = 31 })
			MenuKit.stroke(c, rm.color, 0.2, 1.5)
			frame(c, { Size = UDim2.new(0, 5, 1, 0), BackgroundColor3 = rm.color, ZIndex = 32 })
			text(c, "RECEIVED  \u{00B7}  " .. rm.short, { font = GOT(Enum.FontWeight.Bold), size = 9, color = rm.color, sz = UDim2.fromOffset(220, 14), pos = UDim2.fromOffset(14, 10), z = 32 })
			text(c, (meta and meta.name or it.id):upper(), { font = OSW(Enum.FontWeight.Bold), size = 19, color = C.BONE, sz = UDim2.fromOffset(220, 26), pos = UDim2.fromOffset(14, 28), z = 32 })
			text(c, "ADDED TO YOUR VAULT  \u{00D7}" .. tostring(it.qty or 1), { font = GOT(Enum.FontWeight.Bold), size = 10, color = C.GREEN, sz = UDim2.fromOffset(220, 16), pos = UDim2.fromOffset(14, 58), z = 32 })
		end

		if recYen > 0 then
			shown += 1
			local c = frame(pactGrid, { BackgroundColor3 = Color3.fromRGB(48, 38, 12), BackgroundTransparency = 0.1, LayoutOrder = shown, ZIndex = 31 })
			MenuKit.stroke(c, GOLD, 0.15, 1.5)
			frame(c, { Size = UDim2.new(0, 5, 1, 0), BackgroundColor3 = GOLD, ZIndex = 32 })
			text(c, "RECEIVED CURRENCY", { font = GOT(Enum.FontWeight.Bold), size = 9, color = GOLD, sz = UDim2.fromOffset(240, 14), pos = UDim2.fromOffset(14, 10), z = 32 })
			text(c, "+" .. SYM .. fmtYen(recYen), { font = OSW(Enum.FontWeight.Bold), size = 28, color = GOLD, sz = UDim2.fromOffset(240, 34), pos = UDim2.fromOffset(14, 30), z = 32 })
		end

		if shown == 0 then
			text(pactGrid, "Gift pact completed — your items have been delivered to " .. tostring(payload.partnerName or "partner") .. "!", {
				font = GOT(Enum.FontWeight.Medium), size = 16, color = C.SOFT, wrap = true,
				x = Enum.TextXAlignment.Center, sz = UDim2.fromOffset(820, 60), z = 31,
			})
		end

		pactOverlay.Visible = true
		pactScale.Scale = 0.84
		tween(pactScale, 0.36, { Scale = 1.0 }, Enum.EasingStyle.Back)
		playTradeSfx(TRADE_SFX.pactComplete, 0.72, 1.0, 6.5)
		spawnParticles(pactOverlay, 960, 410, GOLD, C.GREEN, 52, 620, 440, 33)
		spawnRing(pactOverlay, 960, 410, GOLD, 70, 820, 0.68, 33)
		spawnRing(pactOverlay, 960, 410, C.GREEN, 40, 600, 0.52, 33)
	end

	-- =====================================================================
	-- RENDER HELPERS
	-- =====================================================================
	local function offeredQtyFor(cat, id)
		if not activeSession or not activeSession.myOffer then return 0 end
		for _, it in ipairs(activeSession.myOffer.items or {}) do
			if it.category == cat and it.id == id then return it.qty end
		end
		return 0
	end

	local renderAll -- forward

	local function buildOfferTile(parent, entry, removable, animatePop)
		local meta = lookupMeta(entry.category, entry.id)
		local rm = LootboxCatalog.getRarity(meta and meta.rarity or "MilSpec")
		local tile = new("TextButton", {
			Text = "", AutoButtonColor = false, BackgroundColor3 = rm.bg, BackgroundTransparency = 0.14,
			BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 5, Parent = parent,
		})
		local st = MenuKit.stroke(tile, rm.color, 0.25, 1.5)
		frame(tile, { Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = rm.color, ZIndex = 6 })
		local catTag = entry.category == "SpellScrolls" and "\u{2605} SPELL SCROLL" or (entry.category == "SpellSkins" and "SPELL SKIN" or (entry.category == "Weapons" and "WEAPON" or "WEAPON SKIN"))
		text(tile, catTag .. "  \u{00B7}  " .. rm.short, { font = GOT(Enum.FontWeight.Bold), size = 9, color = rm.color, sz = UDim2.fromOffset(180, 13), pos = UDim2.fromOffset(12, 8), z = 6 })
		text(tile, (meta and meta.name or entry.id):upper(), { font = OSW(Enum.FontWeight.Medium), size = 16, color = C.BONE, sz = UDim2.fromOffset(182, 22), pos = UDim2.fromOffset(12, 24), z = 6 })
		text(tile, removable and "CLICK TO REMOVE 1" or "OFFERED BY PARTNER", { font = GOT(Enum.FontWeight.Bold), size = 9, color = C.DIM, sz = UDim2.fromOffset(180, 14), pos = UDim2.fromOffset(12, 54), z = 6 })
		local qPill = frame(tile, { Position = UDim2.new(1, -8, 0.5, -14), AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromOffset(36, 28), BackgroundColor3 = Color3.fromRGB(16, 18, 24), ZIndex = 6 })
		MenuKit.stroke(qPill, GOLD, 0.3)
		text(qPill, "\u{00D7}" .. tostring(entry.qty or 1), { font = OSW(Enum.FontWeight.Bold), size = 15, color = GOLD, sz = UDim2.fromScale(1, 1), x = Enum.TextXAlignment.Center, z = 7 })

		if animatePop then
			local sc = new("UIScale", { Scale = 0.72, Parent = tile })
			tween(sc, 0.24, { Scale = 1.0 }, Enum.EasingStyle.Back)
			local shimmer = frame(tile, {
				Position = UDim2.fromOffset(-70, -10), Size = UDim2.fromOffset(48, 120), Rotation = 18,
				BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.62, ZIndex = 9,
			})
			tween(shimmer, 0.38, { Position = UDim2.fromOffset(260, -10), BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
			task.delay(0.42, function() if shimmer.Parent then shimmer:Destroy() end end)
		end

		if removable then
			tile.MouseEnter:Connect(function() st.Transparency = 0.05 end)
			tile.MouseLeave:Connect(function() st.Transparency = 0.25 end)
			tile.Activated:Connect(function()
				if busy or not tradeRemote then return end
				playTradeSfx(TRADE_SFX.slotSnap, 0.36, 0.86, 1.0)
				busy = true
				local ok, res = pcall(function() return tradeRemote:InvokeServer("removeItem", entry.category, entry.id) end)
				busy = false
				if ok and type(res) == "table" and res.ok and res.session then
					activeSession = res.session
					renderAll()
				elseif ok and type(res) == "table" and res.msg then
					say(res.msg, C.RED)
				end
			end)
		end
	end

	local function renderInvitesAndPlayers()
		clear(invScroll)
		onInviteBadge(#pendingInvites)
		if #pendingInvites == 0 then
			text(invScroll, "No incoming trade requests.", { size = 13, color = C.DIM, sz = UDim2.new(1, -8, 0, 28), z = 4 })
		else
			for idx, inv in ipairs(pendingInvites) do
				local row = frame(invScroll, { Size = UDim2.new(1, -6, 0, 62), BackgroundColor3 = Color3.fromRGB(26, 24, 18), BackgroundTransparency = 0.1, LayoutOrder = idx, ZIndex = 4 })
				MenuKit.stroke(row, GOLD, 0.25)
				text(row, (inv.fromDisplay or inv.fromName):upper(), { font = OSW(Enum.FontWeight.Medium), size = 18, color = GOLD, sz = UDim2.fromOffset(200, 22), pos = UDim2.fromOffset(12, 8), z = 5 })
				text(row, "WANTS TO TRADE", { font = GOT(Enum.FontWeight.Bold), size = 10, color = C.SOFT, sz = UDim2.fromOffset(200, 14), pos = UDim2.fromOffset(12, 34), z = 5 })
				local acc = makeBtn(row, "ACCEPT", UDim2.new(1, -158, 0.5, -16), UDim2.fromOffset(74, 32), Color3.fromRGB(128, 24, 24), C.BONE, 6)
				local dec = makeBtn(row, "NO", UDim2.new(1, -78, 0.5, -16), UDim2.fromOffset(66, 32), Color3.fromRGB(96, 30, 30), C.BONE, 6)
				acc.TextSize = 13; dec.TextSize = 13
				acc.Activated:Connect(function()
					if busy or not tradeRemote then return end
					busy = true
					playTradeSfx(TRADE_SFX.sealLock, 0.45, 1.15, 2.0)
					local ok, res = pcall(function() return tradeRemote:InvokeServer("accept", inv.fromId) end)
					busy = false
					if ok and type(res) == "table" and res.ok then
						activeSession = res.session
						for k = #pendingInvites, 1, -1 do if pendingInvites[k].fromId == inv.fromId then table.remove(pendingInvites, k) end end
						renderAll()
					else
						say(ok and tostring(res and res.msg) or "Trade failed.", C.RED)
					end
				end)
				dec.Activated:Connect(function()
					if busy or not tradeRemote then return end
					MenuKit.sound(MenuKit.SND.click, 0.2)
					pcall(function() tradeRemote:InvokeServer("decline", inv.fromId) end)
					for k = #pendingInvites, 1, -1 do if pendingInvites[k].fromId == inv.fromId then table.remove(pendingInvites, k) end end
					renderInvitesAndPlayers()
				end)
			end
		end

		clear(playersScroll)
		headStatusL.Text = activeSession
			and ("TRADING WITH " .. (activeSession.partner.displayName or activeSession.partner.name):upper())
			or ("SANCTUARY ONLINE: " .. #onlinePlayers .. " OTHER SURVIVOR" .. (#onlinePlayers == 1 and "" or "S"))
		if #onlinePlayers == 0 then
			text(playersScroll, "No other survivors in this Sanctuary server yet.\nInvite friends or deploy together — your Tradable Vault on the right is ready anytime!", {
				size = 13, color = C.DIM, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.new(1, -8, 0, 74), z = 4,
			})
		else
			for idx, pl in ipairs(onlinePlayers) do
				local row = frame(playersScroll, { Size = UDim2.new(1, -6, 0, 56), BackgroundColor3 = C.PANEL, BackgroundTransparency = 0.28, LayoutOrder = idx, ZIndex = 4 })
				MenuKit.stroke(row, C.LINE, 0.72)
				text(row, (pl.displayName or pl.name):upper(), { font = OSW(Enum.FontWeight.Medium), size = 18, color = C.BONE, sz = UDim2.fromOffset(230, 22), pos = UDim2.fromOffset(12, 8), z = 5 })
				text(row, pl.inTrade and "CURRENTLY IN A TRADE" or ("@" .. pl.name), { font = GOT(Enum.FontWeight.Bold), size = 10, color = pl.inTrade and GOLD or C.DIM, sz = UDim2.fromOffset(230, 14), pos = UDim2.fromOffset(12, 34), z = 5 })
				local reqBtn = makeBtn(row, pl.inTrade and "BUSY" or "TRADE", UDim2.new(1, -104, 0.5, -16), UDim2.fromOffset(92, 32), pl.inTrade and Color3.fromRGB(36, 38, 44) or Color3.fromRGB(128, 24, 24), C.BONE, 6)
				reqBtn.TextSize = 13
				if not pl.inTrade then
					reqBtn.Activated:Connect(function()
						if busy or not tradeRemote then return end
						busy = true
						playTradeSfx(TRADE_SFX.slotSnap, 0.4, 1.1, 1.2)
						local ok, res = pcall(function() return tradeRemote:InvokeServer("request", pl.userId) end)
						busy = false
						if ok and type(res) == "table" then
							say(res.msg or "Request sent!", res.ok and GOLD or C.RED)
						end
					end)
				end
			end
		end
	end

	local function renderSession()
		if not activeSession then
			idleBox.Visible = true
			activeBox.Visible = false
			fx.prevMyMap, fx.prevTheirMap = {}, {}
			fx.prevMyLocked, fx.prevTheirLocked = false, false
			fx.prevStatus = "idle"
			fx.lastCdSec = -1
			return
		end
		idleBox.Visible = false
		activeBox.Visible = true
		local my = activeSession.myOffer or { items = {}, yen = 0, locked = false, confirmed = false }
		local th = activeSession.theirOffer or { items = {}, yen = 0, locked = false, confirmed = false }
		local pName = (activeSession.partner and (activeSession.partner.displayName or activeSession.partner.name) or "PARTNER"):upper()

		myHeadL.Text = ("YOUR OFFER (%d / 6 SLOTS)"):format(#(my.items or {}))
		myStateL.Text = my.confirmed and "\u{2713} CONFIRMED" or (my.locked and "\u{5370} SEALED" or "EDITING")
		myStateL.TextColor3 = my.confirmed and C.GREEN or (my.locked and GOLD or C.DIM)
		myYenActiveL.Text = "OFFERING: " .. SYM .. fmtYen(my.yen or 0)

		theirHeadL.Text = pName .. ("'S OFFER (%d / 6 SLOTS)"):format(#(th.items or {}))
		theirStateL.Text = th.confirmed and "\u{2713} CONFIRMED" or (th.locked and "\u{5370} SEALED" or "EDITING")
		theirStateL.TextColor3 = th.confirmed and C.GREEN or (th.locked and GOLD or C.DIM)
		theirYenL.Text = pName .. " YEN OFFER:  " .. SYM .. fmtYen(th.yen or 0)

		-- Animate newly added/increased slots!
		local newMyMap = offerSignatureMap(my.items)
		local newTheirMap = offerSignatureMap(th.items)
		local partnerAdded = false

		clear(myGrid)
		for _, it in ipairs(my.items or {}) do
			local k = tostring(it.category) .. ":" .. tostring(it.id)
			local isFresh = (fx.prevMyMap[k] or 0) < (it.qty or 1)
			buildOfferTile(myGrid, it, true, isFresh)
		end
		clear(theirGrid)
		for _, it in ipairs(th.items or {}) do
			local k = tostring(it.category) .. ":" .. tostring(it.id)
			local isFresh = (fx.prevTheirMap[k] or 0) < (it.qty or 1)
			if isFresh then partnerAdded = true end
			buildOfferTile(theirGrid, it, false, isFresh)
		end
		if partnerAdded then
			playTradeSfx(TRADE_SFX.slotSnap, 0.42, 1.16, 1.2)
		end
		fx.prevMyMap = newMyMap
		fx.prevTheirMap = newTheirMap

		-- Live Offer Value Fairness Meter
		local myVal = computeOfferValue(my)
		local theirVal = computeOfferValue(th)
		myValL.Text = "YOUR VALUE: " .. SYM .. fmtYen(myVal)
		theirValL.Text = "PARTNER VALUE: " .. SYM .. fmtYen(theirVal)
		local totalVal = myVal + theirVal
		if totalVal <= 0 then
			fairMyFill.Size = UDim2.fromScale(0.5, 1)
			fairTagL.Text = "AWAITING OFFERS"
			fairTagL.TextColor3 = C.DIM
		else
			local ratio = myVal / totalVal
			tween(fairMyFill, 0.25, { Size = UDim2.fromScale(math.clamp(ratio, 0.04, 0.96), 1) })
			if ratio >= 0.38 and ratio <= 0.62 then
				fairTagL.Text = "BALANCED EXCHANGE"
				fairTagL.TextColor3 = C.GREEN
			elseif ratio > 0.62 then
				fairTagL.Text = "YOU OFFER HIGHER VALUE"
				fairTagL.TextColor3 = GOLD
			else
				fairTagL.Text = "PARTNER OFFERS HIGHER VALUE"
				fairTagL.TextColor3 = Color3.fromRGB(138, 176, 194)
			end
		end

		-- Physical Japanese Hanko Wax Seal Stamps!
		mySealBadge.Visible = (my.locked == true)
		myGridStroke.Color = my.locked and GOLD or C.LINE
		myGridStroke.Transparency = my.locked and 0.12 or 0.7
		if my.locked and not fx.prevMyLocked then
			mySealScale.Scale = 1.85
			tween(mySealScale, 0.24, { Scale = 1.0 }, Enum.EasingStyle.Back)
			playTradeSfx(TRADE_SFX.sealLock, 0.62, 1.0, 2.5)
			spawnParticles(centerCol, 610, 126, GOLD, C.AMBER, 16, 160, 110, 18)
			shakeGui(centerCol, centerBasePos, 5, 0.2)
		end

		theirSealBadge.Visible = (th.locked == true)
		theirGridStroke.Color = th.locked and Color3.fromRGB(138, 176, 194) or C.LINE
		theirGridStroke.Transparency = th.locked and 0.12 or 0.7
		if th.locked and not fx.prevTheirLocked then
			theirSealScale.Scale = 1.85
			tween(theirSealScale, 0.24, { Scale = 1.0 }, Enum.EasingStyle.Back)
			playTradeSfx(TRADE_SFX.sealLock, 0.56, 1.08, 2.5)
			spawnParticles(centerCol, 610, 412, Color3.fromRGB(138, 176, 194), GOLD, 16, 160, 110, 18)
			shakeGui(centerCol, centerBasePos, 4, 0.18)
		end
		fx.prevMyLocked = (my.locked == true)
		fx.prevTheirLocked = (th.locked == true)

		lockBtn.Text = my.locked and "BREAK SEAL (UNLOCK)" or "STAMP SEAL (LOCK)"
		lockBtn.BackgroundColor3 = my.locked and Color3.fromRGB(44, 46, 50) or Color3.fromRGB(44, 46, 50)
		lockStroke.Color = my.locked and GOLD or C.LINE

		local ready = (activeSession.status == "ready")
		confirmBtn.BackgroundColor3 = (ready and not my.confirmed) and Color3.fromRGB(128, 24, 24) or Color3.fromRGB(36, 40, 46)
		confirmBtn.TextColor3 = (ready and not my.confirmed) and C.BONE or C.DIM
		confirmStroke.Color = (ready and not my.confirmed) and C.GREEN or C.LINE
		confirmBtn.Text = my.confirmed and "WAITING PARTNER..." or "CONFIRM PACT"

		if activeSession.status == "countdown" then
			statusStroke.Color = GOLD
			tradeStatusL.TextColor3 = GOLD
			if fx.prevStatus ~= "countdown" then fx.lastCdSec = -1 end
		elseif ready then
			statusStroke.Color = C.GREEN
			tradeStatusL.TextColor3 = C.GREEN
			tradeStatusL.Text = "ANTI-SCAM SEAL VERIFIED! BOTH PLAYERS CLICK CONFIRM PACT TO EXECUTE SWAP."
			cdFill.Size = UDim2.fromScale(1, 1)
			cdFill.BackgroundColor3 = C.GREEN
			if fx.prevStatus ~= "ready" then
				playTradeSfx(TRADE_SFX.sealLock, 0.58, 1.32, 2.0)
				spawnParticles(centerCol, 380, 588, C.GREEN, GOLD, 18, 240, 90, 18)
			end
		else
			statusStroke.Color = C.LINE
			tradeStatusL.TextColor3 = C.SOFT
			tradeStatusL.Text = (my.locked and not th.locked) and ("Hanko stamped! Waiting for " .. pName .. " to lock their offer...")
				or ((th.locked and not my.locked) and (pName .. " stamped their seal! Review carefully and click STAMP SEAL (LOCK)."))
				or "Click items in your Vault (right) to offer them. Any edit breaks both seals."
			cdFill.Size = UDim2.fromScale(0, 1)
			cdFill.BackgroundColor3 = GOLD
			fx.lastCdSec = -1
		end
		fx.prevStatus = activeSession.status or "negotiating"
	end

	local function renderVault()
		clear(vaultScroll)
		for id, fb in pairs(filterBtns) do
			fb.BackgroundColor3 = (id == vaultFilter) and Color3.fromRGB(128, 24, 24) or Color3.fromRGB(34, 36, 44)
		end
		local counts = cosState.counts or {}
		local entries = {}
		local totalItems = 0
		for _, cat in ipairs({ "Weapons", "SpellScrolls", "WeaponSkins", "SpellSkins" }) do
			local map = counts[cat] or {}
			for id, cnt in pairs(map) do
				local n = tonumber(cnt) or 0
				if n >= 1 and id ~= "Standard" and id ~= "Default" then
					totalItems += n
					if vaultFilter == "ALL" or vaultFilter == cat or (cat == "Weapons" and vaultFilter == "WeaponSkins") then
						local meta = lookupMeta(cat, id)
						if meta then
							local rm = LootboxCatalog.getRarity(meta.rarity)
							table.insert(entries, { cat = cat, id = id, count = n, meta = meta, rm = rm })
						end
					end
				end
			end
		end
		table.sort(entries, function(a, b)
			if a.rm.order ~= b.rm.order then return a.rm.order > b.rm.order end
			if a.cat ~= b.cat then return a.cat < b.cat end
			return a.meta.name < b.meta.name
		end)

		idleVaultNote.Text = ("YOUR TRADABLE VAULT: %d ITEM%s READY TO TRADE"):format(totalItems, totalItems == 1 and "" or "S")
		vaultHintL.Text = activeSession and "CLICK ANY ITEM TO ADD +1 COPY TO YOUR OFFER" or "START A TRADE TO OFFER ITEMS  \u{00B7}  OR SELL DUPES IN ARMORY"

		if #entries == 0 then
			text(vaultScroll, "No tradable items in this category yet.\nUnbox Reliquary Cases to collect Weapon Skins, Spell Skins & Gacha Spell Scrolls!", {
				size = 14, color = C.DIM, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(580, 64), z = 4,
			})
			return
		end

		for idx, e in ipairs(entries) do
			local inOffer = offeredQtyFor(e.cat, e.id)
			local avail = math.max(0, e.count - inOffer)
			local card = new("TextButton", {
				Text = "", AutoButtonColor = false, LayoutOrder = idx,
				BackgroundColor3 = e.rm.bg, BackgroundTransparency = avail > 0 and 0.2 or 0.55, BorderSizePixel = 0, ZIndex = 4, Parent = vaultScroll,
			})
			local cst = MenuKit.stroke(card, e.rm.color, avail > 0 and 0.35 or 0.78)
			frame(card, { Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = e.rm.color, ZIndex = 5 })
			local catLbl = e.cat == "SpellScrolls" and "\u{2605} SPELL SCROLL" or (e.cat == "SpellSkins" and "SPELL SKIN" or (e.cat == "Weapons" and "WEAPON" or "WEAPON SKIN"))
			text(card, catLbl .. "  \u{00B7}  " .. e.rm.short, { font = GOT(Enum.FontWeight.Bold), size = 9, color = e.rm.color, sz = UDim2.fromOffset(220, 13), pos = UDim2.fromOffset(12, 8), z = 5 })
			text(card, e.meta.name:upper(), { font = OSW(Enum.FontWeight.Medium), size = 17, color = C.BONE, sz = UDim2.fromOffset(224, 22), pos = UDim2.fromOffset(12, 24), z = 5 })
			local sub = activeSession and (avail > 0 and "CLICK TO ADD TO OFFER" or "ALL COPIES IN OFFER") or (e.cat == "Weapons" and "GIVEN BY THE OWNER" or ("EST. VALUE: " .. SYM .. fmtYen(LootboxCatalog.salvageValue(e.meta.rarity))))
			text(card, sub, { font = GOT(Enum.FontWeight.Bold), size = 9, color = avail > 0 and C.SOFT or C.DIM, sz = UDim2.fromOffset(220, 14), pos = UDim2.fromOffset(12, 58), z = 5 })
			local qPill = frame(card, { Position = UDim2.new(1, -10, 0.5, -14), AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromOffset(44, 28), BackgroundColor3 = Color3.fromRGB(16, 18, 24), ZIndex = 5 })
			MenuKit.stroke(qPill, avail > 0 and GOLD or C.LINE, 0.35)
			text(qPill, "\u{00D7}" .. tostring(activeSession and avail or e.count), { font = OSW(Enum.FontWeight.Bold), size = 15, color = avail > 0 and GOLD or C.DIM, sz = UDim2.fromScale(1, 1), x = Enum.TextXAlignment.Center, z = 6 })

			card.MouseEnter:Connect(function() MenuKit.sound(MenuKit.SND.hover, 0.08); cst.Transparency = 0.08 end)
			card.MouseLeave:Connect(function() cst.Transparency = avail > 0 and 0.35 or 0.78 end)
			card.Activated:Connect(function()
				if not activeSession then
					say("Send or accept a trade request on the left to offer " .. e.meta.name .. "!", GOLD)
					return
				end
				if busy or avail <= 0 or not tradeRemote then return end
				playTradeSfx(TRADE_SFX.slotSnap, 0.44, 1.06, 1.2)
				busy = true
				local ok, res = pcall(function() return tradeRemote:InvokeServer("addItem", e.cat, e.id) end)
				busy = false
				if ok and type(res) == "table" and res.ok and res.session then
					activeSession = res.session
					renderAll()
				elseif ok and type(res) == "table" and res.msg then
					say(res.msg, C.RED)
				end
			end)
		end
	end

	renderAll = function()
		renderInvitesAndPlayers()
		renderSession()
		renderVault()
	end

	for id, fb in pairs(filterBtns) do
		fb.Activated:Connect(function()
			MenuKit.sound(MenuKit.SND.click, 0.2)
			vaultFilter = id
			renderVault()
		end)
	end

	setYenBtn.Activated:Connect(function()
		if busy or not activeSession or not tradeRemote then return end
		local amt = math.max(0, math.floor(tonumber(yenInput.Text:gsub("[^%d]", "")) or 0))
		busy = true
		playTradeSfx(TRADE_SFX.slotSnap, 0.42, 1.18, 1.2)
		local ok, res = pcall(function() return tradeRemote:InvokeServer("setYen", amt) end)
		busy = false
		if ok and type(res) == "table" and res.ok then
			yenInput.Text = tostring(res.yen or 0)
			if res.session then activeSession = res.session end
			renderAll()
		elseif ok and type(res) == "table" and res.msg then
			say(res.msg, C.RED)
		end
	end)

	lockBtn.Activated:Connect(function()
		if busy or not activeSession or not tradeRemote then return end
		busy = true
		local ok, res = pcall(function() return tradeRemote:InvokeServer("toggleLock") end)
		busy = false
		if ok and type(res) == "table" and res.ok and res.session then
			activeSession = res.session
			renderAll()
		elseif ok and type(res) == "table" and res.msg then
			say(res.msg, C.RED)
		end
	end)

	confirmBtn.Activated:Connect(function()
		if busy or not activeSession or activeSession.status ~= "ready" or not tradeRemote then return end
		busy = true
		playTradeSfx(TRADE_SFX.sealLock, 0.55, 1.22, 2.0)
		local ok, res = pcall(function() return tradeRemote:InvokeServer("confirm") end)
		busy = false
		if ok and type(res) == "table" then
			if res.session then activeSession = res.session; renderAll() end
			if not res.ok and res.msg then say(res.msg, C.RED) end
		end
	end)

	cancelBtn.Activated:Connect(function()
		if busy or not activeSession or not tradeRemote then return end
		busy = true
		MenuKit.sound(MenuKit.SND.click, 0.25)
		pcall(function() tradeRemote:InvokeServer("cancel") end)
		busy = false
		activeSession = nil
		renderAll()
	end)

	local function pullState(overrideCos)
		if overrideCos then cosState = overrideCos end
		if not tradeRemote then renderAll() return end
		local ok, res = pcall(function() return tradeRemote:InvokeServer("state") end)
		if ok and type(res) == "table" and res.ok then
			activeSession = res.session
			pendingInvites = res.invites or {}
			onlinePlayers = res.players or {}
			if res.cosmetics then cosState = res.cosmetics end
		end
		renderAll()
	end

	refreshPlayersBtn.Activated:Connect(function()
		MenuKit.sound(MenuKit.SND.click, 0.2)
		pullState()
	end)

	-- Live countdown + particle animation loop
	RunService.RenderStepped:Connect(function(dt)
		if #fx.particles > 0 then
			for i = #fx.particles, 1, -1 do
				local p = fx.particles[i]
				p.life += dt
				if p.life >= p.maxLife or not p.obj or not p.obj.Parent then
					if p.obj and p.obj.Parent then p.obj:Destroy() end
					table.remove(fx.particles, i)
				else
					p.vy += 420 * dt
					p.x += p.vx * dt
					p.y += p.vy * dt
					p.obj.Position = UDim2.fromOffset(p.x, p.y)
					p.obj.Rotation += p.rotSpd * dt
					local u = p.life / p.maxLife
					p.obj.BackgroundTransparency = math.clamp(0.05 + u * u * 0.95, 0, 1)
				end
			end
		end

		if activeSession and activeSession.status == "countdown" and activeSession.countdownEnd and activeSession.countdownEnd > 0 then
			local left = math.max(0, activeSession.countdownEnd - workspace:GetServerTimeNow())
			local prog = math.clamp(1 - left / 4.0, 0, 1)
			tradeStatusL.Text = ("ANTI-SCAM HANKO VERIFICATION: %.1fs — CHECK PARTNER'S OFFER CAREFULLY!"):format(left)
			cdFill.Size = UDim2.fromScale(prog, 1)
			local secInt = math.ceil(left)
			if secInt >= 1 and secInt <= 4 and secInt ~= fx.lastCdSec then
				fx.lastCdSec = secInt
				local pitch = 0.90 + (4 - secInt) * 0.11
				playTradeSfx(TRADE_SFX.countdownTick, 0.52, pitch, 1.2)
				spawnParticles(centerCol, 36 + prog * 688, 591, GOLD, Color3.new(1, 1, 1), 6, 95, 70, 16)
			end
		end
	end)

	-- Live server push listener
	if tradeEvent then
		tradeEvent.OnClientEvent:Connect(function(kind, payload)
			payload = payload or {}
			if kind == "invite" then
				local exists = false
				for _, inv in ipairs(pendingInvites) do if inv.fromId == payload.fromId then exists = true break end end
				if not exists then table.insert(pendingInvites, payload) end
				playTradeSfx(TRADE_SFX.sealLock, 0.45, 1.2, 2.0)
				say((payload.fromDisplay or payload.fromName or "A survivor") .. " sent you a Trade Request! Open the TRADE tab.", GOLD)
				renderInvitesAndPlayers()
			elseif kind == "update" then
				activeSession = payload
				renderAll()
			elseif kind == "closed" then
				activeSession = nil
				say(payload.reason or "Trade closed.", C.SOFT)
				pullState()
			elseif kind == "completed" then
				activeSession = nil
				if payload.cosmetics then
					cosState = payload.cosmetics
					onCosmeticUpdate(payload.cosmetics)
				end
				say(payload.msg or "Trade completed!", C.GREEN)
				showPactSealedOverlay(payload)
				pullState()
			elseif kind == "notice" then
				say(payload.msg or "", C.SOFT)
			end
		end)
	end

	local ctrl = {}
	function ctrl.refresh(overrideCos)
		pullState(overrideCos)
	end
	function ctrl.hasActiveTrade()
		return activeSession ~= nil
	end
	function ctrl.pendingCount()
		return #pendingInvites
	end

	task.defer(pullState)
	return ctrl
end

return M
