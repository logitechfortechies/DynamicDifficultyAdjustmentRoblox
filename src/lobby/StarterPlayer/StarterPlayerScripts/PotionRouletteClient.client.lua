-- PotionRouletteClient (StarterPlayerScripts)
-- Lobby-only Shrine Keeper Elixir Trial ("Kegare Cup") client controller:
--   * Custom AllyDialog-style pre-game Stakes & Reliquary Gacha picker
--   * Private client-instanced Blender Shrine Parlor booth (multiple players never collide)
--   * Live animated Shrine Keeper (R15/R6 auto-detect, swappable via PotionRouletteAssets.KeeperTemplate)
--   * Live first-person clone of player's own Roblox avatar arm/hand playing real Blender Player_Drink (R15 & R6)
--   * Illustrated Blender 3D Talisman Tarot Cards + 10-mesh Blender VFX Pack 2 + ParticleEmitters + Dynamic Lights
--   * Diegetic 3D scoreboard + side meter tubes + Rule Change UI + Victory Reliquary Gacha reveal

local Players               = game:GetService("Players")
local RS                    = game:GetService("ReplicatedStorage")
local UIS                   = game:GetService("UserInputService")
local GuiService            = game:GetService("GuiService")
local RunService            = game:GetService("RunService")
local TweenService          = game:GetService("TweenService")
local Lighting              = game:GetService("Lighting")
local SoundService          = game:GetService("SoundService")
local AnimationClipProvider = game:GetService("AnimationClipProvider")

local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local PlaceConfig = require(Modules:WaitForChild("PlaceConfig"))
if not PlaceConfig.isLobby() then return end

local Data      = require(Modules:WaitForChild("PotionRouletteData"))
local MenuKit   = require(Modules:WaitForChild("MenuKit"))
local KeyCapUI  = require(Modules:WaitForChild("KeyCapUI"))
local WardInfo  = require(Modules:WaitForChild("WardInfo"))
local LootboxCatalog = require(Modules:WaitForChild("LootboxCatalog"))
local okAnim, LocalAnimations = pcall(require, Modules:WaitForChild("LocalAnimations", 5))
if not okAnim then LocalAnimations = nil end

local Remotes = HG:WaitForChild("Remotes")
local event   = Remotes:WaitForChild("PotionRouletteEvent", 30)
local infoFn  = Remotes:WaitForChild("PotionRouletteInfo", 30)
if not event or not infoFn then return end

local prAssets = HG:WaitForChild("PotionRouletteAssets", 30)
if not prAssets then return end

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local C = MenuKit.C
local frame, text, new, tween = MenuKit.frame, MenuKit.text, MenuKit.new, MenuKit.tween
local OSW, GOT = MenuKit.oswald, MenuKit.gotham
local SYM = WardInfo.Currency.symbol
local fmtYen = WardInfo.formatYen

---------------------------------------------------------------------------
-- Modern Roblox Audio API helper (AudioPlayer -> Wire -> AudioDeviceOutput)
---------------------------------------------------------------------------
local audioOut = SoundService:FindFirstChild("PR_AudioOut")
if not audioOut then
	local okA, out = pcall(function()
		local o = Instance.new("AudioDeviceOutput")
		o.Name = "PR_AudioOut"
		o.Parent = SoundService
		return o
	end)
	if okA then audioOut = out end
end

local function playSfx(assetId, vol, speed, maxDur)
	if not assetId then return end
	if audioOut then
		local ok = pcall(function()
			local ap = Instance.new("AudioPlayer")
			ap.Asset = assetId
			ap.Volume = vol or 0.45
			ap.PlaybackSpeed = speed or 1
			ap.Parent = audioOut
			local w = Instance.new("Wire")
			w.SourceInstance = ap
			w.TargetInstance = audioOut
			w.Parent = ap
			ap:Play()
			ap.Ended:Once(function() if ap.Parent then ap:Destroy() end end)
			if maxDur and maxDur > 0.15 then
				task.delay(maxDur - 0.14, function()
					if ap and ap.Parent then
						pcall(function() tween(ap, 0.14, { Volume = 0 }) end)
					end
				end)
				task.delay(maxDur + 0.04, function()
					if ap and ap.Parent then ap:Destroy() end
				end)
			else
				task.delay(5, function() if ap.Parent then ap:Destroy() end end)
			end
		end)
		if ok then return end
	end
	local s = MenuKit.sound(assetId, vol or 0.4, speed or 1)
	if s and maxDur and maxDur > 0.15 then
		task.delay(maxDur - 0.14, function()
			if s and s.Parent then pcall(function() tween(s, 0.14, { Volume = 0 }) end) end
		end)
		task.delay(maxDur + 0.04, function()
			if s and s.Parent then s:Destroy() end
		end)
	end
end

---------------------------------------------------------------------------
-- State Variables
---------------------------------------------------------------------------
local lobbyOpen = false
local inMatch   = false
local state     = nil
local activeTierId = "shimokawa"
local activeKeeperName = Data.DEFAULT_KEEPER_NAME or "The Keeper"
local hoveredSlot    = 0
local uiHoveredSlot  = 0
local rayHoveredSlot = 0
local selectedCardIdx = nil -- hand index of a glass-target card waiting for slot click
local localActionLock = false
local localLockToken  = 0
local animatingSlots  = {}
local animBusy = false

-- Booth & 3D References
local boothModel = nil
local keeperModel = nil
local keeperBaseCF = nil
local keeperTracks = {}
local keeperAnimPhase = 0
local keeperBustedHold = false
local keeperMoodState = "calm"
local localClipCache = {}
local savedBlooms = {}
local EXT = {
	neckMotor = nil, neckBaseC0 = nil, neckIsR6 = false, lookYaw = 0, lookPitch = 0,
	ostSounds = {}, ostActiveIdx = nil, ostManualIdx = nil, ostMood = "calm", ostBtn = nil,
	camFovTarget = 0, camFovCur = 0,
	camOffTarget = CFrame.new(), camOffCur = CFrame.new(),
	heartbeatSound = nil, heartbeatActive = false,
	galleryBar = nil, galleryCountL = nil, galleryHintL = nil, gallerySlots = {},
	pactBtn = nil, pactStroke = nil,
	endStampBox = nil, endStampL = nil, endStampStroke = nil, endNewBadge = nil, endEpilogueL = nil,
	cupSteam = {},
}

function EXT.stopHeartbeat()
	EXT.heartbeatActive = false
	if EXT.heartbeatSound and EXT.heartbeatSound.Parent then
		tween(EXT.heartbeatSound, 0.35, { Volume = 0 })
		task.delay(0.4, function()
			if not EXT.heartbeatActive and EXT.heartbeatSound and EXT.heartbeatSound.Parent then
				EXT.heartbeatSound:Pause()
			end
		end)
	end
end

function EXT.updateHeartbeat(st)
	if not inMatch or not st or st.phase == "gameover" then
		EXT.stopHeartbeat()
		return
	end
	local pLeft = (st.playerLimit or 15) - (st.playerTox or 0)
	local kLeft = (st.keeperLimit or 15) - (st.keeperTox or 0)
	local minLeft = math.min(pLeft, kLeft)
	if minLeft <= 3 then
		EXT.heartbeatActive = true
		if not EXT.heartbeatSound or not EXT.heartbeatSound.Parent then
			local hb = Instance.new("Sound")
			hb.Name = "PR_TensionHeartbeat"
			hb.SoundId = Data.SOUNDS.heartbeat or "rbxassetid://80696937241778"
			hb.Looped = true
			hb.Volume = 0
			hb.SoundGroup = EXT.getMasterGroup()
			hb.Parent = SoundService
			EXT.heartbeatSound = hb
		end
		if not EXT.heartbeatSound.IsPlaying then EXT.heartbeatSound:Play() end
		local vol = minLeft <= 1 and 0.44 or (minLeft == 2 and 0.34 or 0.24)
		EXT.heartbeatSound.PlaybackSpeed = minLeft <= 1 and 1.18 or 1.02
		tween(EXT.heartbeatSound, 0.4, { Volume = vol })
	else
		EXT.stopHeartbeat()
	end
end

function EXT.setCamBeat(fovDelta, cfOffset)
	EXT.camFovTarget = fovDelta or 0
	EXT.camOffTarget = cfOffset or CFrame.new()
end

function EXT.setEndingCam(preset)
	if preset == "true_spiritum" then
		EXT.setCamBeat(-8, CFrame.new(0, -0.08, -0.78) * CFrame.Angles(math.rad(3), 0, 0))
	elseif preset == "secret_pact" then
		EXT.setCamBeat(-5, CFrame.new(0, -0.04, -0.48))
	elseif preset == "overload" then
		EXT.setCamBeat(5, CFrame.new(0, -0.12, 0.25) * CFrame.Angles(0, 0, math.rad(7.5)))
	else
		EXT.setCamBeat(-4, CFrame.new(0, 0.04, -0.36))
	end
end

function EXT.getMasterGroup()
	local g = SoundService:FindFirstChild("TLN_Master")
	return (g and g:IsA("SoundGroup")) and g or nil
end

function EXT.updateOstLabel()
	if not EXT.ostBtn then return end
	local tracks = Data.OST_TRACKS or {}
	local tr = EXT.ostActiveIdx and tracks[EXT.ostActiveIdx]
	local prefix = EXT.ostManualIdx and ("♪ " .. EXT.ostManualIdx .. "/" .. #tracks .. " ") or "♪ AUTO · "
	EXT.ostBtn.Text = prefix .. (tr and tr.name or "Parlor Jazz")
end

function EXT.playOstIndex(idx)
	local tracks = Data.OST_TRACKS
	if not tracks or #tracks == 0 then return end
	idx = ((idx - 1) % #tracks) + 1
	if EXT.ostActiveIdx == idx and EXT.ostSounds[idx] and EXT.ostSounds[idx].IsPlaying then
		EXT.updateOstLabel()
		return
	end
	for i, snd in pairs(EXT.ostSounds) do
		if snd and snd.Parent then
			if i == idx then
				if not snd.IsPlaying then snd:Play() end
				tween(snd, 0.9, { Volume = (tracks[i] and tracks[i].vol) or 0.42 })
			else
				tween(snd, 0.9, { Volume = 0 })
				task.delay(1.0, function()
					if EXT.ostActiveIdx ~= i and snd and snd.Parent and snd.Volume < 0.01 then
						snd:Pause()
					end
				end)
			end
		end
	end
	if not EXT.ostSounds[idx] then
		local td = tracks[idx]
		local s = Instance.new("Sound")
		s.Name = "PR_OST_" .. td.id
		s.SoundId = td.asset
		s.Looped = true
		s.Volume = 0
		s.SoundGroup = EXT.getMasterGroup()
		s.Parent = SoundService
		s:Play()
		tween(s, 0.9, { Volume = td.vol or 0.42 })
		EXT.ostSounds[idx] = s
	end
	EXT.ostActiveIdx = idx
	EXT.updateOstLabel()
end

function EXT.updateOstForMood(mood)
	EXT.ostMood = mood or "calm"
	if not inMatch then return end
	if EXT.ostManualIdx then
		EXT.playOstIndex(EXT.ostManualIdx)
		return
	end
	local byMood = Data.OST_BY_MOOD and Data.OST_BY_MOOD[EXT.ostMood]
	if not byMood or #byMood == 0 then byMood = { 1 } end
	for _, i in ipairs(byMood) do
		if i == EXT.ostActiveIdx then
			EXT.updateOstLabel()
			return
		end
	end
	EXT.playOstIndex(byMood[math.random(1, #byMood)])
end

function EXT.stopOst()
	_G.PR_OST_ACTIVE = false
	player:SetAttribute("PR_OST_ACTIVE", false)
	EXT.ostActiveIdx = nil
	for _, snd in pairs(EXT.ostSounds) do
		if snd and snd.Parent then
			tween(snd, 0.6, { Volume = 0 })
			task.delay(0.65, function()
				if not inMatch and snd and snd.Parent then snd:Stop() end
			end)
		end
	end
end

local function getLocalFallbackClipId(rigFolderName, clipName)
	if not clipName then return nil end
	local key = rigFolderName .. "/" .. clipName
	if localClipCache[key] then return localClipCache[key] end
	local animSaves = prAssets:FindFirstChild("AnimSaves")
	local rigF = animSaves and animSaves:FindFirstChild(rigFolderName)
	local kfs = rigF and rigF:FindFirstChild(clipName)
	if kfs and kfs:IsA("KeyframeSequence") then
		local ok, hashId = pcall(function()
			return AnimationClipProvider:RegisterAnimationClip(kfs)
		end)
		if ok and hashId then
			localClipCache[key] = hashId
			return hashId
		end
	end
	return nil
end

local function loadRigTrack(animator, animId, rigFolderName, fallbackClipName, looped, prio)
	if not animator then return nil end
	local function tryId(id)
		if not id or id == "" then return nil end
		local a = Instance.new("Animation")
		a.AnimationId = id
		local okT, tr = pcall(function() return animator:LoadAnimation(a) end)
		a:Destroy()
		if okT and tr then
			tr.Looped = (looped == true)
			tr.Priority = prio or Enum.AnimationPriority.Idle
			return tr
		end
		return nil
	end
	local tr = tryId(animId)
	if not tr and fallbackClipName then
		tr = tryId(getLocalFallbackClipId(rigFolderName, fallbackClipName))
	end
	return tr
end

local function resetKeeperEndPose()
	keeperBustedHold = false
	for _, slot in ipairs({ "bust", "dance" }) do
		local tr = keeperTracks[slot]
		if tr then
			pcall(function()
				tr:AdjustSpeed(1)
				if tr.IsPlaying then tr:Stop(0.25) end
			end)
		end
	end
	if keeperTracks.idle and not keeperTracks.idle.IsPlaying then
		pcall(function() keeperTracks.idle:Play(0.25) end)
	end
end

local function updateKeeperMoodAnim(mood)
	mood = mood or "calm"
	keeperMoodState = mood
	if keeperBustedHold then return end
	if keeperTracks.dance and keeperTracks.dance.IsPlaying then return end

	if keeperTracks.idle and not keeperTracks.idle.IsPlaying then
		pcall(function() keeperTracks.idle:Play(0.3) end)
	end
	EXT.updateOstForMood(mood)
	local tipsy = keeperTracks.tipsy
	local nervous = keeperTracks.nervous
	if mood == "unhinged" then
		if tipsy then
			pcall(function()
				if not tipsy.IsPlaying then tipsy:Play(0.35, 0.85, 1.18)
				else tipsy:AdjustWeight(0.85, 0.35); tipsy:AdjustSpeed(1.18) end
			end)
		end
		if nervous then
			pcall(function()
				if not nervous.IsPlaying then nervous:Play(0.40, 0.72, 1.05)
				else nervous:AdjustWeight(0.72, 0.40) end
			end)
		end
	elseif mood == "tipsy" then
		if tipsy then
			pcall(function()
				if not tipsy.IsPlaying then tipsy:Play(0.45, 0.80, 0.96)
				else tipsy:AdjustWeight(0.80, 0.45); tipsy:AdjustSpeed(0.96) end
			end)
		end
		if nervous and nervous.IsPlaying then
			pcall(function() nervous:Stop(0.40) end)
		end
	else
		if tipsy and tipsy.IsPlaying then pcall(function() tipsy:Stop(0.45) end) end
		if nervous and nervous.IsPlaying then pcall(function() nervous:Stop(0.45) end) end
	end
end

local function playKeeperAnim(slot, fade, holdAtEnd)
	local tr = keeperTracks[slot]
	if not tr then return end
	if slot == "talk" then
		if keeperBustedHold then return end
		for _, hi in ipairs({ "pour", "drink", "dance", "bust", "suspicious", "shock", "smug", "gavel" }) do
			if keeperTracks[hi] and keeperTracks[hi].IsPlaying then return end
		end
	end
	if slot == "pour" or slot == "drink" or slot == "suspicious" or slot == "shock" or slot == "smug" or slot == "gavel" then
		if keeperTracks.talk and keeperTracks.talk.IsPlaying then
			pcall(function() keeperTracks.talk:Stop(0.1) end)
		end
	end
	if slot == "bust" then
		keeperBustedHold = (holdAtEnd ~= false)
		for _, other in ipairs({ "talk", "pour", "drink", "dance", "tipsy", "nervous", "suspicious", "shock", "smug", "gavel" }) do
			if keeperTracks[other] and keeperTracks[other].IsPlaying then
				pcall(function() keeperTracks[other]:Stop(0.15) end)
			end
		end
		pcall(function()
			tr:Stop(0)
			tr:Play(fade or 0.18, 1.0, 1.0)
		end)
		if keeperBustedHold then
			task.spawn(function()
				local waitStart = os.clock()
				while tr.Length <= 0 and os.clock() - waitStart < 0.6 do
					task.wait(0.03)
				end
				local holdDelay = math.max(0.35, (tr.Length > 0 and tr.Length or 1.48) - 0.08)
				task.wait(holdDelay)
				if keeperBustedHold and tr.IsPlaying then
					pcall(function() tr:AdjustSpeed(0) end)
				end
			end)
		end
		return
	end
	if slot == "dance" then
		keeperBustedHold = false
		for _, other in ipairs({ "talk", "pour", "drink", "bust", "nervous", "suspicious", "shock", "smug", "gavel" }) do
			if keeperTracks[other] and keeperTracks[other].IsPlaying then
				pcall(function() keeperTracks[other]:Stop(0.15) end)
			end
		end
		pcall(function() tr:Play(fade or 0.22, 1.0, 1.0) end)
		return
	end
	pcall(function()
		if tr.IsPlaying then tr:Stop(0.08) end
		tr:Play(fade or 0.16, 1.0, 1.0)
	end)
end

local cachedPlayerAnimator = nil
local cachedPlayerDrinkTrack = nil

local function playPlayerCharDrink()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local animator = hum and (hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum))
	if not hum or not animator then return end
	if cachedPlayerAnimator ~= animator or not cachedPlayerDrinkTrack then
		cachedPlayerAnimator = animator
		local isR6 = (hum.RigType == Enum.HumanoidRigType.R6)
		local rigName = isR6 and "R6" or "R15"
		local bank = Data.PLAYER_ANIMS and Data.PLAYER_ANIMS[rigName]
		local clipName = Data.ANIM_CLIP_NAMES and Data.ANIM_CLIP_NAMES.playerDrink or "Player_Drink"
		cachedPlayerDrinkTrack = loadRigTrack(animator, bank and bank.drink, rigName, clipName, false, Enum.AnimationPriority.Action2)
	end
	if cachedPlayerDrinkTrack then
		pcall(function()
			if cachedPlayerDrinkTrack.IsPlaying then cachedPlayerDrinkTrack:Stop(0.05) end
			cachedPlayerDrinkTrack:Play(0.12, 1.0, 1.0)
		end)
	end
end
local boothPlayerModel = nil
local boothPlayerTracks = {}
local boothPlayerArmParts = {}
local boothPlayerAlpha = 0
local boothPlayerWantVis = false
local boothPlayerIsR6 = false
local boothPlayerActiveCF = nil
local boothPlayerIdleCF = nil
local boothPlayerTargetCF = nil
local handAnimOverride = false
local swapAnimBusy = false
local glassModels = {}    -- [1..3] = Model
local glassHomeCF = {}    -- [1..3] = CFrame
local glassBillboards = {}-- [1..3] = { bb, numL, subL }
local coasterRings = {}   -- [1..3] = Model
local glassHitboxes = {}  -- [1..3] = invisible Part for crisp mouse raycast
local cupLights = {}      -- [1..3] = PointLight inside each elixir cup
local cupEmitters = {}    -- [1..3] = ParticleEmitter rising bubbles inside each cup
local cupAuras = {}       -- [1..3] = { double = Model?, spiritum = Model? }
local parlorAccentLights = {} -- ambient booth lights tinted by Keeper mood
local fovPunch = 0
local bellModel, bellHomeCF = nil, nil
local gavelModel, gavelHomeCF = nil, nil
local spiritumModel = nil
local curseHaloModel = nil
local tubeKeeper, tubeKeeperBaseSz, tubeKeeperBasePos = nil, nil, nil
local tubePlayer, tubePlayerBaseSz, tubePlayerBasePos = nil, nil, nil
local scoreGui = nil
local boothCamCF = nil
local lastBoothCamCF = nil
local lastBoothFov = 56
local savedCamType, savedCamFov = nil, 70
local savedFogEnd, savedFogColor = nil, nil
local spiritCC = nil
local shakeMag = 0
local renderConn = nil
local heartbeatConn = nil
local RENDER_BIND_NAME = "PotionRouletteBoothCam"

---------------------------------------------------------------------------
-- UI 1: Pre-Game Custom Keeper Stakes & Reliquary Gacha Dialog (AllyDialog style!)
---------------------------------------------------------------------------
local lobbyGui, lobbyRoot = MenuKit.screen("PotionRouletteLobby", 42)
local lobbyShade = frame(lobbyGui, { Name = "Shade", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.INK, BackgroundTransparency = 0.25, ZIndex = 1 })

local lobbyPanel = frame(lobbyRoot, {
	Name = "Panel", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(960, 540),
	Size = UDim2.fromOffset(1320, 774), BackgroundColor3 = C.INK, BackgroundTransparency = 0.14, ZIndex = 2,
})
MenuKit.stroke(lobbyPanel, Color3.fromRGB(218, 92, 168), 0.45, 1.5)
frame(lobbyPanel, { Size = UDim2.new(0, 4, 1, -36), Position = UDim2.fromOffset(0, 18), BackgroundColor3 = C.AMBER, ZIndex = 3 })

local lobbyTitleL = text(lobbyPanel, "THE KEEPER  ·  KEGARE CUP", { font = OSW(Enum.FontWeight.Bold), size = 36, sz = UDim2.fromOffset(720, 44), pos = UDim2.fromOffset(36, 22), z = 3 })
text(lobbyPanel, Data.DEFAULT_KEEPER_UNIT .. "   ·   SHRINE ELIXIR TRIAL", { font = GOT(Enum.FontWeight.Bold), size = 13, color = Color3.fromRGB(246, 138, 212), sz = UDim2.fromOffset(700, 18), pos = UDim2.fromOffset(36, 68), z = 3 })

local lobbyWalletL = text(lobbyPanel, "¥ 0", { font = OSW(Enum.FontWeight.Medium), size = 34, color = C.AMBER, sz = UDim2.fromOffset(360, 40), pos = UDim2.new(1, -36, 0, 22), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 3 })
local lobbyRecordL = text(lobbyPanel, "WINS 0  ·  STREAK 0", { font = GOT(Enum.FontWeight.Bold), size = 12, color = C.DIM, sz = UDim2.fromOffset(360, 16), pos = UDim2.new(1, -36, 0, 68), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right, z = 3 })

frame(lobbyPanel, { Size = UDim2.new(1, -72, 0, 1), Position = UDim2.fromOffset(36, 98), BackgroundColor3 = C.LINE, BackgroundTransparency = 0.7, ZIndex = 3 })

local lobbyDialogL = text(lobbyPanel, "", { size = 21, color = C.BONE, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(1248, 66), pos = UDim2.fromOffset(36, 112), z = 3 })

local tierRow = frame(lobbyPanel, { Position = UDim2.fromOffset(36, 192), Size = UDim2.fromOffset(1248, 336), BackgroundTransparency = 1, ZIndex = 3 })

-- Quick Custom Opponent NPC Bar (for ANY player — also works via /setnpc <user|preset|off> in chat!)
local npcBar = frame(lobbyPanel, {
	Name = "NpcSwapBar", Position = UDim2.fromOffset(36, 542), Size = UDim2.fromOffset(1248, 54),
	BackgroundColor3 = Color3.fromRGB(16, 14, 22), BackgroundTransparency = 0.12, ZIndex = 3,
})
MenuKit.stroke(npcBar, Color3.fromRGB(168, 92, 186), 0.55)
text(npcBar, "OPPONENT NPC", { font = GOT(Enum.FontWeight.Bold), size = 11, color = Color3.fromRGB(246, 138, 212), sz = UDim2.fromOffset(118, 16), pos = UDim2.fromOffset(14, 8), z = 4 })
local lobbyKeeperBadgeL = text(npcBar, "THE KEEPER (R15)", { font = OSW(Enum.FontWeight.Bold), size = 18, color = C.AMBER, sz = UDim2.fromOffset(230, 24), pos = UDim2.fromOffset(14, 24), z = 4 })

local lobbyNpcBox = new("TextBox", {
	Name = "NpcInput", Position = UDim2.fromOffset(258, 9), Size = UDim2.fromOffset(510, 36),
	BackgroundColor3 = Color3.fromRGB(10, 10, 16), BackgroundTransparency = 0.05, BorderSizePixel = 0,
	FontFace = GOT(Enum.FontWeight.Medium), TextSize = 15, TextColor3 = C.BONE,
	PlaceholderText = "Roblox Username, UserId, 'me', or NPC (Haruka, Soldier, Medic...)",
	PlaceholderColor3 = C.DIM, Text = "", ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 4, Parent = npcBar,
})
MenuKit.stroke(lobbyNpcBox, C.LINE, 0.55)
new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), Parent = lobbyNpcBox })

local lobbyNpcSwapBtn = MenuKit.button(npcBar, "SWAP NPC", {
	font = OSW(Enum.FontWeight.Bold), size = 16, color = C.BONE, bg = Color3.fromRGB(58, 26, 68), bgT = 0.08,
	sz = UDim2.fromOffset(124, 36), pos = UDim2.fromOffset(780, 9), z = 4,
})
MenuKit.stroke(lobbyNpcSwapBtn, Color3.fromRGB(235, 92, 200), 0.3)

local lobbyNpcResetBtn = MenuKit.button(npcBar, "RESET", {
	font = OSW(Enum.FontWeight.Medium), size = 15, color = C.SOFT, bg = Color3.fromRGB(28, 26, 34), bgT = 0.18,
	sz = UDim2.fromOffset(92, 36), pos = UDim2.fromOffset(914, 9), z = 4,
})
MenuKit.stroke(lobbyNpcResetBtn, C.LINE, 0.55)

text(npcBar, "Chat: /setnpc <name|off> [r6]", { font = GOT(Enum.FontWeight.Medium), size = 12, color = C.DIM, x = Enum.TextXAlignment.Right, sz = UDim2.fromOffset(224, 36), pos = UDim2.new(1, -14, 0, 9), anchor = Vector2.new(1, 0), z = 4 })

-- Endings Gallery Strip (6 Unlockable Endings with Hover Hints & First-Clear Bonuses!)
EXT.galleryBar = frame(lobbyPanel, {
	Name = "EndingsGallery", Position = UDim2.fromOffset(36, 606), Size = UDim2.fromOffset(1248, 96),
	BackgroundColor3 = Color3.fromRGB(14, 12, 20), BackgroundTransparency = 0.12, ZIndex = 3,
})
MenuKit.stroke(EXT.galleryBar, C.AMBER, 0.55)
text(EXT.galleryBar, "KEGARE CUP ENDINGS GALLERY", { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.AMBER, sz = UDim2.fromOffset(220, 16), pos = UDim2.fromOffset(14, 7), z = 4 })
EXT.galleryCountL = text(EXT.galleryBar, "0 / 6 UNLOCKED", { font = OSW(Enum.FontWeight.Bold), size = 14, color = C.BONE, sz = UDim2.fromOffset(130, 18), pos = UDim2.fromOffset(238, 5), z = 4 })
EXT.galleryHintL = text(EXT.galleryBar, "Hover any ending badge below to view unlock hints & first-clear bonuses!", { font = GOT(Enum.FontWeight.Medium), size = 11, color = C.SOFT, x = Enum.TextXAlignment.Right, sz = UDim2.fromOffset(850, 16), pos = UDim2.new(1, -14, 0, 7), anchor = Vector2.new(1, 0), z = 4 })

for idx, eid in ipairs(Data.ENDING_ORDER or {}) do
	local ed = Data.ENDINGS[eid]
	local bw = 198
	local bx = 14 + (idx - 1) * (bw + 6)
	local slot = new("TextButton", {
		Name = "EndBadge_" .. eid, Text = "", AutoButtonColor = false, BorderSizePixel = 0,
		Position = UDim2.fromOffset(bx, 28), Size = UDim2.fromOffset(bw, 58),
		BackgroundColor3 = Color3.fromRGB(18, 17, 26), BackgroundTransparency = 0.12, ZIndex = 4, Parent = EXT.galleryBar,
	})
	local st = MenuKit.stroke(slot, C.LINE, 0.65)
	local bar = frame(slot, { Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = C.DIM, ZIndex = 5 })
	local numL = text(slot, ed.numeral, { font = GOT(Enum.FontWeight.Bold), size = 9, color = C.DIM, sz = UDim2.fromOffset(bw - 16, 12), pos = UDim2.fromOffset(10, 6), z = 5 })
	local nameL = text(slot, "??? LOCKED", { font = OSW(Enum.FontWeight.Bold), size = 14, color = C.DIM, sz = UDim2.fromOffset(bw - 16, 18), pos = UDim2.fromOffset(10, 19), z = 5 })
	local subL = text(slot, "+" .. SYM .. fmtYen(ed.bonusYen or 0) .. " 1ST CLEAR", { font = GOT(Enum.FontWeight.Bold), size = 9, color = C.FAINT, sz = UDim2.fromOffset(bw - 16, 14), pos = UDim2.fromOffset(10, 39), z = 5 })
	slot.MouseEnter:Connect(function()
		playSfx(Data.SOUNDS.hover, 0.10, 1.15)
		st.Transparency = 0.1
		if EXT.unlockedMap and EXT.unlockedMap[eid] then
			EXT.galleryHintL.TextColor3 = ed.color
			EXT.galleryHintL.Text = ("[%s · %s] %s"):format(ed.jp, ed.title, ed.epilogue)
		else
			EXT.galleryHintL.TextColor3 = C.AMBER
			EXT.galleryHintL.Text = ("HINT (%s): %s  [First-Clear: +%s%s & +%d XP]"):format(ed.numeral, ed.hint, SYM, fmtYen(ed.bonusYen or 0), ed.bonusXP or 0)
		end
	end)
	slot.MouseLeave:Connect(function()
		st.Transparency = (EXT.unlockedMap and EXT.unlockedMap[eid]) and 0.25 or 0.65
	end)
	EXT.gallerySlots[eid] = { btn = slot, stroke = st, bar = bar, numL = numL, nameL = nameL, subL = subL, def = ed }
end

function EXT.refreshGallery(unlockedMap, unlockedCount, totalEndings)
	EXT.unlockedMap = unlockedMap or {}
	local tot = totalEndings or #(Data.ENDING_ORDER or {})
	local cnt = unlockedCount or 0
	EXT.galleryCountL.Text = ("%d / %d UNLOCKED"):format(cnt, tot)
	EXT.galleryCountL.TextColor3 = cnt >= tot and C.GREEN or C.AMBER
	for eid, sl in pairs(EXT.gallerySlots) do
		local got = EXT.unlockedMap[eid] == true
		local ed = sl.def
		sl.bar.BackgroundColor3 = got and ed.color or C.FAINT
		sl.stroke.Color = got and ed.color or C.LINE
		sl.stroke.Transparency = got and 0.25 or 0.65
		sl.numL.Text = got and (ed.numeral .. "  \u{00B7}  " .. ed.jp) or ed.numeral
		sl.numL.TextColor3 = got and ed.color or C.DIM
		sl.nameL.Text = got and ed.title or "???  LOCKED"
		sl.nameL.TextColor3 = got and C.BONE or C.DIM
		sl.subL.Text = got and "\u{2713} DISCOVERED" or ("1ST CLEAR: +" .. SYM .. fmtYen(ed.bonusYen or 0))
		sl.subL.TextColor3 = got and C.GREEN or C.SOFT
	end
end

local lobbyStatusL = text(lobbyPanel, "", { font = GOT(Enum.FontWeight.Bold), size = 15, color = C.RED, sz = UDim2.fromOffset(960, 28), pos = UDim2.fromOffset(36, 720), z = 3 })
local lobbyLeaveBtn = MenuKit.button(lobbyPanel, "×  STEP BACK   [ESC]", { font = OSW(Enum.FontWeight.Medium), size = 17, color = C.SOFT, bg = Color3.fromRGB(28, 28, 34), bgT = 0.25, sz = UDim2.fromOffset(220, 40), pos = UDim2.new(1, -36, 1, -20), anchor = Vector2.new(1, 1), z = 4 })
MenuKit.stroke(lobbyLeaveBtn, C.LINE, 0.6)

local function submitNpcSwap(raw)
	playSfx(Data.SOUNDS.click, 0.28)
	lobbyStatusL.TextColor3 = C.AMBER
	lobbyStatusL.Text = "Swapping Kegare Cup opponent..."
	event:FireServer("setKeeper", tostring(raw or ""))
end
lobbyNpcSwapBtn.Activated:Connect(function() submitNpcSwap(lobbyNpcBox.Text) end)
lobbyNpcResetBtn.Activated:Connect(function()
	lobbyNpcBox.Text = ""
	submitNpcSwap("off")
end)
lobbyNpcBox.FocusLost:Connect(function(enterPressed)
	if enterPressed and lobbyNpcBox.Text ~= "" then
		submitNpcSwap(lobbyNpcBox.Text)
	end
end)

local tierCards = {}
local lobbyTypeTok = 0
local function typeLobbyLine(s)
	lobbyTypeTok += 1
	local tok = lobbyTypeTok
	lobbyDialogL.Text = '"' .. (s or "") .. '"'
	lobbyDialogL.MaxVisibleGraphemes = 0
	task.spawn(function()
		local n = utf8.len(lobbyDialogL.Text) or #lobbyDialogL.Text
		for i = 1, n, 2 do
			if lobbyTypeTok ~= tok then return end
			lobbyDialogL.MaxVisibleGraphemes = i
			task.wait(0.011)
		end
		if lobbyTypeTok == tok then lobbyDialogL.MaxVisibleGraphemes = -1 end
	end)
end

local closeLobbyDialog
local function pickTier(tid)
	local t = Data.getTier(tid)
	local yen = tonumber(player:GetAttribute("Yen")) or 0
	if t.ante > 0 and yen < t.ante then
		lobbyStatusL.Text = ("Not enough Yen — you need %s%s to wager on %s."):format(SYM, fmtYen(t.ante), t.name)
		playSfx(Data.SOUNDS.click, 0.35, 0.65)
		return
	end
	activeTierId = tid
	playSfx(Data.SOUNDS.bell, 0.45, 1.05)
	closeLobbyDialog(true)
	event:FireServer("start", tid)
end

for i, tid in ipairs(Data.TIER_ORDER) do
	local t = Data.TIERS[tid]
	local cw = 400
	local cx = (i - 1) * (cw + 24)
	local card = new("TextButton", {
		Name = "Tier_" .. tid, Text = "", AutoButtonColor = false, BorderSizePixel = 0,
		Position = UDim2.fromOffset(cx, 0), Size = UDim2.fromOffset(cw, 336),
		BackgroundColor3 = Color3.fromRGB(16, 15, 22), BackgroundTransparency = 0.06, ZIndex = 4, Parent = tierRow,
	})
	local st = MenuKit.stroke(card, t.accent, 0.55, 1.5)
	frame(card, { Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = t.accent, ZIndex = 5 })

	local cap = KeyCapUI.make(card, tostring(i), 28)
	cap.Position = UDim2.fromOffset(14, 16)
	cap.ZIndex = 6
	for _, d in ipairs(cap:GetDescendants()) do if d:IsA("GuiObject") then d.ZIndex = 7 end end

	text(card, t.jp .. "  ·  " .. t.tag, { font = GOT(Enum.FontWeight.Bold), size = 10, color = t.accent, sz = UDim2.fromOffset(cw - 64, 16), pos = UDim2.fromOffset(52, 22), z = 5 })
	text(card, t.name, { font = OSW(Enum.FontWeight.Bold), size = 28, color = C.BONE, sz = UDim2.fromOffset(cw - 28, 34), pos = UDim2.fromOffset(14, 54), z = 5 })

	local anteL = text(card, t.ante > 0 and ("OFFERING: " .. SYM .. fmtYen(t.ante)) or "FREE ENTRY", {
		font = OSW(Enum.FontWeight.Medium), size = 20, color = t.ante > 0 and C.AMBER or C.GREEN,
		sz = UDim2.fromOffset(cw - 28, 26), pos = UDim2.fromOffset(14, 92), z = 5,
	})
	text(card, ("SPIRIT LIMITS:  KEEPER %d   vs   YOU %d"):format(t.keeperLimit, t.playerLimit), {
		font = GOT(Enum.FontWeight.Bold), size = 12, color = C.SOFT, sz = UDim2.fromOffset(cw - 28, 18), pos = UDim2.fromOffset(14, 124), z = 5,
	})
	text(card, t.desc, { size = 14, color = C.SOFT, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(cw - 28, 72), pos = UDim2.fromOffset(14, 150), z = 5 })

	local prizeBox = frame(card, { Position = UDim2.fromOffset(14, 228), Size = UDim2.fromOffset(cw - 28, 52), BackgroundColor3 = Color3.fromRGB(24, 18, 30), BackgroundTransparency = 0.15, ZIndex = 5 })
	MenuKit.stroke(prizeBox, t.accent, 0.55)
	text(prizeBox, "WIN REWARD:  1× " .. t.caseLabel, { font = OSW(Enum.FontWeight.Bold), size = 16, color = t.accent, sz = UDim2.fromOffset(cw - 44, 22), pos = UDim2.fromOffset(10, 5), z = 6 })
	local subPrizeL = text(prizeBox, ("+ %s%s & %d XP"):format(SYM, fmtYen(t.winYen), t.winXP), { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.BONE, sz = UDim2.fromOffset(cw - 44, 18), pos = UDim2.fromOffset(10, 28), z = 6 })

	local playLbl = text(card, "BEGIN TRIAL", {
		font = OSW(Enum.FontWeight.Bold), size = 18, color = C.BONE, x = Enum.TextXAlignment.Center,
		sz = UDim2.fromOffset(cw - 28, 34), pos = UDim2.fromOffset(14, 290), z = 6,
	})
	local playBg = frame(card, { Position = UDim2.fromOffset(14, 290), Size = UDim2.fromOffset(cw - 28, 34), BackgroundColor3 = t.accent, BackgroundTransparency = 0.72, ZIndex = 5 })
	MenuKit.stroke(playBg, t.accent, 0.3)

	card.MouseEnter:Connect(function()
		playSfx(Data.SOUNDS.hover, 0.16)
		tween(st, 0.15, { Transparency = 0.05 })
		tween(playBg, 0.15, { BackgroundTransparency = 0.42 })
	end)
	card.MouseLeave:Connect(function()
		tween(st, 0.2, { Transparency = 0.55 })
		tween(playBg, 0.2, { BackgroundTransparency = 0.72 })
	end)
	card.Activated:Connect(function() pickTier(tid) end)
	tierCards[tid] = { card = card, anteL = anteL, subPrizeL = subPrizeL, playLbl = playLbl, playBg = playBg }
end

local function openPreGameDialog()
	if lobbyOpen or inMatch then return end
	if not MenuKit.canOpen() then return end
	lobbyOpen = true
	MenuKit.pushFocus("PotionRouletteLobby")
	MenuKit.blur("PotionRouletteLobby", true)
	lobbyGui.Enabled = true
	lobbyStatusL.Text = ""
	lobbyPanel.Position = UDim2.fromOffset(960, 580)
	tween(lobbyPanel, 0.3, { Position = UDim2.fromOffset(960, 540) }, Enum.EasingStyle.Quint)
	playSfx(Data.SOUNDS.click, 0.28)

	local yen = tonumber(player:GetAttribute("Yen")) or 0
	lobbyWalletL.Text = SYM .. " " .. fmtYen(yen)
	typeLobbyLine(Data.pick(Data.DIALOG.lobbyGreet))

	task.spawn(function()
		local ok, info = pcall(function() return infoFn:InvokeServer() end)
		if not ok or type(info) ~= "table" or not lobbyOpen then return end
		lobbyWalletL.Text = SYM .. " " .. fmtYen(info.yen or yen)
		lobbyRecordL.Text = ("WINS %d  ·  LOSSES %d  ·  STREAK %d"):format(info.wins or 0, info.losses or 0, info.streak or 0)
		if info.keeperName then
			activeKeeperName = tostring(info.keeperName)
			lobbyKeeperBadgeL.Text = ("%s (%s)"):format(activeKeeperName:upper(), tostring(info.keeperRig or "R15"))
			lobbyTitleL.Text = activeKeeperName:upper() .. "  ·  KEGARE CUP"
		end
		if info.greeting then typeLobbyLine(info.greeting) end
		if info.unlockedEndings then
			EXT.refreshGallery(info.unlockedEndings, info.unlockedCount, info.totalEndings)
		end

		for _, tid in ipairs(Data.TIER_ORDER) do
			local t = Data.TIERS[tid]
			local tc = tierCards[tid]
			if tc then
				local cd = (tid == "shimokawa") and (info.freeGachaCooldown or 0) or 0
				if cd > 0 then
					tc.subPrizeL.Text = ("Free Gacha in %ds  ·  Bonus %s%s + %d XP"):format(cd, SYM, fmtYen(t.cooldownYen), t.winXP)
				else
					tc.subPrizeL.Text = ("+ %s%s & %d XP  ·  Guaranteed Case Spin!"):format(SYM, fmtYen(t.winYen), t.winXP)
				end
				local canAfford = (info.yen or yen) >= t.ante
				tc.playLbl.Text = canAfford and "BEGIN TRIAL" or ("NEED " .. SYM .. fmtYen(t.ante))
				tc.playLbl.TextColor3 = canAfford and C.BONE or C.DIM
			end
		end
	end)
end

closeLobbyDialog = function(keepFocusForMatch)
	if not lobbyOpen then return end
	lobbyOpen = false
	lobbyTypeTok += 1
	lobbyGui.Enabled = false
	MenuKit.blur("PotionRouletteLobby", false)
	if not keepFocusForMatch then
		MenuKit.popFocus("PotionRouletteLobby")
	end
end
lobbyLeaveBtn.Activated:Connect(function()
	playSfx(Data.SOUNDS.click, 0.25)
	closeLobbyDialog(false)
end)

_G.OpenPotionRoulette = openPreGameDialog

---------------------------------------------------------------------------
-- UI 2: In-Match Tabletop HUD (Custom AllyDialog Strip, Card Hand, Rule Change, Victory Gacha)
---------------------------------------------------------------------------
local gameGui, gameRoot = MenuKit.screen("PotionRouletteHUD", 43)
gameRoot.ZIndex = 5 -- keep 2D glass potency tags (ZIndex=2) cleanly below HUD panels & modals!
gameRoot.Active = false

-- Subtle intoxication vignette around screen edges (Active=false so it never blocks 3D glass clicks!)
local vignetteFrame = frame(gameGui, { Name = "Vignette", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(165, 16, 78), BackgroundTransparency = 1, Active = false, ZIndex = 1 })
local vigStroke = MenuKit.stroke(vignetteFrame, Color3.fromRGB(220, 26, 98), 1, 24)

-- Top-left Custom AllyDialog-Style Keeper Dialogue Strip!
local dlgPanel = frame(gameRoot, {
	Name = "KeeperDialog", Position = UDim2.fromOffset(44, 28), Size = UDim2.fromOffset(740, 126),
	BackgroundColor3 = C.INK, BackgroundTransparency = 0.20, ZIndex = 4,
})
local dlgStroke = MenuKit.stroke(dlgPanel, Color3.fromRGB(218, 92, 168), 0.55)
local dlgAccent = frame(dlgPanel, { Size = UDim2.new(0, 4, 1, -24), Position = UDim2.fromOffset(0, 12), BackgroundColor3 = C.AMBER, ZIndex = 5 })
local dlgNameL = text(dlgPanel, "THE KEEPER", { font = OSW(Enum.FontWeight.Bold), size = 24, color = C.BONE, sz = UDim2.fromOffset(300, 28), pos = UDim2.fromOffset(22, 10), z = 5 })
local dlgMoodBadge = frame(dlgPanel, { Position = UDim2.fromOffset(180, 14), Size = UDim2.fromOffset(124, 22), BackgroundColor3 = Color3.fromRGB(32, 34, 46), ZIndex = 5 })
local dlgMoodStroke = MenuKit.stroke(dlgMoodBadge, C.AMBER, 0.35)
local dlgMoodL = text(dlgMoodBadge, "SERENE", { font = GOT(Enum.FontWeight.Bold), size = 11, color = C.AMBER, x = Enum.TextXAlignment.Center, sz = UDim2.fromScale(1, 1), z = 6 })
local dlgLineL = text(dlgPanel, "", { size = 18, color = C.BONE, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(696, 74), pos = UDim2.fromOffset(22, 44), z = 5 })

-- Top-right Status Pill (Round, Active Buffs, Wallet, Leave)
local topRight = frame(gameRoot, {
	Name = "TopRight", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(1876, 28),
	Size = UDim2.fromOffset(440, 74), BackgroundColor3 = C.INK, BackgroundTransparency = 0.25, ZIndex = 4,
})
MenuKit.stroke(topRight, C.LINE, 0.65)
local roundBadgeL = text(topRight, "ROUND 1  ·  YOUR TURN", { font = OSW(Enum.FontWeight.Bold), size = 22, color = C.AMBER, sz = UDim2.fromOffset(280, 30), pos = UDim2.fromOffset(16, 8), z = 5 })
local statusSubL = text(topRight, "Pick a glass [1–3] or play a Talisman", { font = GOT(Enum.FontWeight.Medium), size = 12, color = C.SOFT, sz = UDim2.fromOffset(290, 18), pos = UDim2.fromOffset(16, 44), z = 5 })
local quitMatchBtn = MenuKit.button(topRight, "LEAVE", { font = OSW(Enum.FontWeight.Bold), size = 16, color = C.SOFT, bg = Color3.fromRGB(40, 22, 28), bgT = 0.2, sz = UDim2.fromOffset(102, 42), pos = UDim2.new(1, -14, 0.5, 0), anchor = Vector2.new(1, 0.5), z = 5 })
MenuKit.stroke(quitMatchBtn, C.RED, 0.5)

EXT.ostBtn = MenuKit.button(gameRoot, "♪ AUTO · Velvet Kitsune Lounge", {
	font = GOT(Enum.FontWeight.Bold), size = 12, color = C.AMBER, bg = C.INK, bgT = 0.22,
	sz = UDim2.fromOffset(310, 30), pos = UDim2.fromOffset(1876, 108), anchor = Vector2.new(1, 0), z = 5,
})
EXT.ostBtn.Name = "PR_OstToggleBtn"
MenuKit.stroke(EXT.ostBtn, Color3.fromRGB(218, 92, 168), 0.55)
EXT.ostBtn.Activated:Connect(function()
	playSfx(Data.SOUNDS.click, 0.22, 1.15)
	local tracks = Data.OST_TRACKS or {}
	if #tracks == 0 then return end
	if EXT.ostManualIdx == nil then
		EXT.ostManualIdx = 1
		EXT.playOstIndex(1)
	elseif EXT.ostManualIdx >= #tracks then
		EXT.ostManualIdx = nil
		EXT.updateOstForMood(EXT.ostMood)
	else
		EXT.ostManualIdx += 1
		EXT.playOstIndex(EXT.ostManualIdx)
	end
end)

-- Center-top Toast / Target Mode Banner
local toastBanner = frame(gameRoot, {
	Name = "ToastBanner", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(960, 166),
	Size = UDim2.fromOffset(640, 40), BackgroundColor3 = Color3.fromRGB(22, 14, 28), BackgroundTransparency = 0.12, Visible = false, ZIndex = 8,
})
local toastStroke = MenuKit.stroke(toastBanner, C.AMBER, 0.2, 1.5)
local toastL = text(toastBanner, "", { font = OSW(Enum.FontWeight.Medium), size = 20, color = C.BONE, x = Enum.TextXAlignment.Center, sz = UDim2.fromScale(1, 1), z = 9 })

-- Bottom-left Illustrated Talisman Tarot Card Hand + Tooltip Box
local cardTooltip = frame(gameRoot, {
	Name = "CardTooltip", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromOffset(560, 828),
	Size = UDim2.fromOffset(520, 118), BackgroundColor3 = Color3.fromRGB(10, 10, 14), BackgroundTransparency = 0.10, Visible = false, ZIndex = 11,
})
local tipStroke = MenuKit.stroke(cardTooltip, C.LINE, 0.45)
local tipTagL = text(cardTooltip, "CRYSTAL PURIFICATION", { font = GOT(Enum.FontWeight.Bold), size = 12, color = C.SOFT, x = Enum.TextXAlignment.Center, sz = UDim2.new(1, -20, 0, 18), pos = UDim2.fromOffset(10, 10), z = 12 })
local tipRibbon = frame(cardTooltip, { Position = UDim2.fromOffset(36, 34), Size = UDim2.fromOffset(448, 34), BackgroundColor3 = Color3.fromRGB(72, 238, 196), ZIndex = 12 })
local tipNameL = text(tipRibbon, "Frost Prism Lotus", { font = OSW(Enum.FontWeight.Bold), size = 22, color = Color3.fromRGB(10, 14, 16), x = Enum.TextXAlignment.Center, sz = UDim2.fromScale(1, 1), z = 13 })
local tipDescL = text(cardTooltip, "Clears 3 Spirit Overload immediately.", { font = GOT(Enum.FontWeight.Medium), size = 16, color = Color3.fromRGB(142, 244, 198), x = Enum.TextXAlignment.Center, wrap = true, sz = UDim2.new(1, -24, 0, 38), pos = UDim2.fromOffset(12, 74), z = 12 })

local handContainer = frame(gameRoot, {
	Name = "HandContainer", Position = UDim2.fromOffset(44, 842), Size = UDim2.fromOffset(960, 226),
	BackgroundTransparency = 1, ZIndex = 6,
})

-- Secret Ending V Trigger Button: "TOAST TOGETHER · 乾杯" (appears when both player & Keeper reach 70%+ overload!)
EXT.pactBtn = MenuKit.button(gameRoot, "\u{4E7E}\u{676F}  TOAST TOGETHER  ·  MIDNIGHT PACT", {
	font = OSW(Enum.FontWeight.Bold), size = 20, color = Color3.fromRGB(168, 244, 255),
	bg = Color3.fromRGB(16, 44, 58), bgT = 0.06,
	sz = UDim2.fromOffset(420, 48), pos = UDim2.fromOffset(1876, 876), anchor = Vector2.new(1, 1), z = 8,
})
EXT.pactBtn.Name = "MidnightPactBtn"
EXT.pactBtn.Visible = false
EXT.pactStroke = MenuKit.stroke(EXT.pactBtn, Color3.fromRGB(108, 224, 255), 0.12, 2)
EXT.pactBtn.Activated:Connect(function()
	if not state or not state.canPact or state.busy or localActionLock then return end
	playSfx(Data.SOUNDS.clink, 0.55, 1.15)
	localActionLock = true
	EXT.pactBtn.Visible = false
	event:FireServer("midnightPact")
end)

-- Bottom-right "TAKE A SIP" primary button + cup quick buttons [1][2][3]
local actionDock = frame(gameRoot, {
	Name = "ActionDock", AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromOffset(1876, 1044),
	Size = UDim2.fromOffset(420, 160), BackgroundTransparency = 1, ZIndex = 6,
})
local saltPill = frame(actionDock, { Position = UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(420, 30), BackgroundColor3 = Color3.fromRGB(20, 48, 34), BackgroundTransparency = 0.15, Visible = false, ZIndex = 7 })
MenuKit.stroke(saltPill, C.GREEN, 0.25)
text(saltPill, "清  SACRED WARD ACTIVE — NEXT ELIXIR HALVED!", { font = GOT(Enum.FontWeight.Bold), size = 12, color = C.GREEN, x = Enum.TextXAlignment.Center, sz = UDim2.fromScale(1, 1), z = 8 })

local takeShotBtn = MenuKit.button(actionDock, "TAKE A SIP  (CLICK CUP 1–3)", {
	font = OSW(Enum.FontWeight.Bold), size = 24, color = C.BONE, bg = Color3.fromRGB(24, 18, 28), bgT = 0.08,
	sz = UDim2.fromOffset(420, 56), pos = UDim2.fromOffset(0, 38), z = 7,
})
local takeShotStroke = MenuKit.stroke(takeShotBtn, Color3.fromRGB(246, 94, 212), 0.25, 2)

local slotBtns = {}
for i = 1, 3 do
	local b = MenuKit.button(actionDock, ("CUP %d  [?]"):format(i), {
		font = OSW(Enum.FontWeight.Medium), size = 18, color = C.BONE, bg = Color3.fromRGB(18, 16, 24), bgT = 0.15,
		sz = UDim2.fromOffset(132, 46), pos = UDim2.fromOffset((i - 1) * 144, 106), z = 7,
	})
	local st = MenuKit.stroke(b, C.LINE, 0.55)
	b.MouseEnter:Connect(function()
		uiHoveredSlot = i
		hoveredSlot = i
		playSfx(Data.SOUNDS.hover, 0.14)
	end)
	b.MouseLeave:Connect(function()
		if uiHoveredSlot == i then uiHoveredSlot = 0 end
		if hoveredSlot == i then hoveredSlot = 0 end
	end)
	slotBtns[i] = { btn = b, stroke = st }
end

---------------------------------------------------------------------------
-- UI 3: Rule Change Modal (Directly inspired by Screenshot 3!)
---------------------------------------------------------------------------
local ruleOverlay = frame(gameRoot, {
	Name = "RuleOverlay", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.INK, BackgroundTransparency = 0.52, Visible = false, ZIndex = 12,
})
local ruleBox = frame(ruleOverlay, {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(960, 620),
	Size = UDim2.fromOffset(820, 210), BackgroundColor3 = Color3.fromRGB(12, 10, 16), BackgroundTransparency = 0.08, ZIndex = 13,
})
MenuKit.stroke(ruleBox, Color3.fromRGB(255, 58, 128), 0.2, 2)
text(ruleBox, "RULE CHANGE", { font = GOT(Enum.FontWeight.Bold), size = 16, color = C.SOFT, x = Enum.TextXAlignment.Center, sz = UDim2.new(1, 0, 0, 24), pos = UDim2.fromOffset(0, 18), z = 14 })
local ruleRibbon = frame(ruleBox, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(410, 50), Size = UDim2.fromOffset(580, 44), BackgroundColor3 = Color3.fromRGB(255, 42, 118), ZIndex = 14 })
local ruleTitleL = text(ruleRibbon, "I've Got Something Fun", { font = OSW(Enum.FontWeight.Bold), size = 28, color = Color3.fromRGB(255, 255, 255), x = Enum.TextXAlignment.Center, sz = UDim2.fromScale(1, 1), z = 15 })
local ruleDescL = text(ruleBox, "", { font = GOT(Enum.FontWeight.Medium), size = 20, color = Color3.fromRGB(255, 138, 182), x = Enum.TextXAlignment.Center, wrap = true, sz = UDim2.new(1, -60, 0, 52), pos = UDim2.fromOffset(30, 106), z = 14 })
local ruleBonusL = text(ruleBox, "", { font = GOT(Enum.FontWeight.Bold), size = 13, color = C.AMBER, x = Enum.TextXAlignment.Center, sz = UDim2.new(1, 0, 0, 22), pos = UDim2.fromOffset(0, 166), z = 14 })

local ruleRefuseBtn = MenuKit.button(ruleOverlay, "REFUSE  (¥500)", {
	font = OSW(Enum.FontWeight.Bold), size = 26, color = Color3.fromRGB(255, 118, 118), bg = Color3.fromRGB(26, 12, 18), bgT = 0.08,
	sz = UDim2.fromOffset(300, 68), pos = UDim2.fromOffset(420, 775), anchor = Vector2.new(0.5, 0), z = 14,
})
MenuKit.stroke(ruleRefuseBtn, C.RED, 0.25, 2)

local ruleAcceptBtn = MenuKit.button(ruleOverlay, "ACCEPT", {
	font = OSW(Enum.FontWeight.Bold), size = 26, color = C.BONE, bg = Color3.fromRGB(22, 36, 28), bgT = 0.08,
	sz = UDim2.fromOffset(300, 68), pos = UDim2.fromOffset(1500, 775), anchor = Vector2.new(0.5, 0), z = 14,
})
MenuKit.stroke(ruleAcceptBtn, C.GREEN, 0.25, 2)

ruleRefuseBtn.Activated:Connect(function()
	playSfx(Data.SOUNDS.click, 0.3)
	event:FireServer("ruleChoice", false)
end)
ruleAcceptBtn.Activated:Connect(function()
	playSfx(Data.SOUNDS.bell, 0.5, 1.15)
	event:FireServer("ruleChoice", true)
end)

---------------------------------------------------------------------------
-- UI 4: Game Over + Reliquary Gacha Drop Reveal Overlay!
---------------------------------------------------------------------------
local endOverlay = frame(gameRoot, {
	Name = "EndOverlay", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.INK, BackgroundTransparency = 0.35, Visible = false, ZIndex = 15,
})
local endBox = frame(endOverlay, {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(960, 540),
	Size = UDim2.fromOffset(940, 648), BackgroundColor3 = Color3.fromRGB(12, 11, 18), BackgroundTransparency = 0.05, ZIndex = 16,
})
local endStroke = MenuKit.stroke(endBox, C.AMBER, 0.22, 2)
EXT.endStampBox = frame(endBox, {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(470, 18),
	Size = UDim2.fromOffset(390, 34), BackgroundColor3 = Color3.fromRGB(28, 18, 26), BackgroundTransparency = 0.1, ZIndex = 17,
})
EXT.endStampStroke = MenuKit.stroke(EXT.endStampBox, C.AMBER, 0.12, 1.8)
EXT.endStampL = text(EXT.endStampBox, "ENDING I  \u{00B7}  \u{9280}\u{76C3}\u{306E}\u{52DD}\u{8005}", { font = GOT(Enum.FontWeight.Bold), size = 13, color = C.AMBER, x = Enum.TextXAlignment.Center, sz = UDim2.fromScale(1, 1), z = 18 })
local endHeaderL = text(endBox, "VICTORY", { font = OSW(Enum.FontWeight.Bold), size = 44, color = C.AMBER, x = Enum.TextXAlignment.Center, sz = UDim2.new(1, -40, 0, 52), pos = UDim2.fromOffset(20, 58), z = 17 })
EXT.endNewBadge = text(endBox, "", { font = GOT(Enum.FontWeight.Bold), size = 13, color = C.GREEN, x = Enum.TextXAlignment.Center, sz = UDim2.new(1, -40, 0, 22), pos = UDim2.fromOffset(20, 112), z = 17 })
local endReasonL = text(endBox, "", { font = GOT(Enum.FontWeight.Medium), size = 16, color = C.SOFT, x = Enum.TextXAlignment.Center, sz = UDim2.new(1, -60, 0, 24), pos = UDim2.fromOffset(30, 138), z = 17 })
local endQuoteL  = text(endBox, "", { size = 16, color = C.BONE, wrap = true, x = Enum.TextXAlignment.Center, sz = UDim2.new(1, -80, 0, 44), pos = UDim2.fromOffset(40, 166), z = 17 })
EXT.endEpilogueL = text(endBox, "", { font = GOT(Enum.FontWeight.Regular), size = 13, color = C.DIM, wrap = true, x = Enum.TextXAlignment.Center, sz = UDim2.new(1, -100, 0, 46), pos = UDim2.fromOffset(50, 214), z = 17 })

-- Gacha Reliquary Drop Reveal Card
local gachaBox = frame(endBox, {
	Position = UDim2.fromOffset(70, 272), Size = UDim2.fromOffset(800, 224),
	BackgroundColor3 = Color3.fromRGB(18, 16, 26), BackgroundTransparency = 0.08, ZIndex = 17,
})
local gachaStroke = MenuKit.stroke(gachaBox, C.AMBER, 0.35, 2)
local gachaTopBar = frame(gachaBox, { Size = UDim2.new(1, 0, 0, 5), BackgroundColor3 = C.AMBER, ZIndex = 18 })
local gachaCaseL = text(gachaBox, "RELIQUARY GACHA REWARD", { font = GOT(Enum.FontWeight.Bold), size = 12, color = C.DIM, x = Enum.TextXAlignment.Center, sz = UDim2.new(1, 0, 0, 20), pos = UDim2.fromOffset(0, 16), z = 18 })
local gachaRarityL = text(gachaBox, "", { font = OSW(Enum.FontWeight.Bold), size = 24, color = C.AMBER, x = Enum.TextXAlignment.Center, sz = UDim2.new(1, 0, 0, 30), pos = UDim2.fromOffset(0, 44), z = 18 })
local gachaItemL = text(gachaBox, "", { font = OSW(Enum.FontWeight.Bold), size = 40, color = C.BONE, x = Enum.TextXAlignment.Center, sz = UDim2.new(1, -40, 0, 50), pos = UDim2.fromOffset(20, 80), z = 18 })
local gachaMetaL = text(gachaBox, "", { font = GOT(Enum.FontWeight.Bold), size = 14, color = C.GREEN, x = Enum.TextXAlignment.Center, sz = UDim2.new(1, -40, 0, 26), pos = UDim2.fromOffset(20, 138), z = 18 })
local gachaBonusL = text(gachaBox, "", { font = OSW(Enum.FontWeight.Medium), size = 20, color = C.AMBER, x = Enum.TextXAlignment.Center, sz = UDim2.new(1, -40, 0, 28), pos = UDim2.fromOffset(20, 178), z = 18 })

local rematchBtn = MenuKit.button(endBox, "REMATCH", { font = OSW(Enum.FontWeight.Bold), size = 22, color = C.BONE, bg = Color3.fromRGB(30, 58, 42), bgT = 0.08, sz = UDim2.fromOffset(250, 54), pos = UDim2.fromOffset(70, 544), z = 18 })
MenuKit.stroke(rematchBtn, C.GREEN, 0.25, 1.5)
local changeTierBtn = MenuKit.button(endBox, "CHANGE STAKES", { font = OSW(Enum.FontWeight.Bold), size = 22, color = C.BONE, bg = Color3.fromRGB(46, 30, 54), bgT = 0.08, sz = UDim2.fromOffset(260, 54), pos = UDim2.fromOffset(340, 544), z = 18 })
MenuKit.stroke(changeTierBtn, Color3.fromRGB(235, 92, 200), 0.3, 1.5)
local leaveEndBtn = MenuKit.button(endBox, "LEAVE TO SANCTUARY", { font = OSW(Enum.FontWeight.Bold), size = 22, color = C.SOFT, bg = Color3.fromRGB(30, 26, 32), bgT = 0.12, sz = UDim2.fromOffset(250, 54), pos = UDim2.fromOffset(620, 544), z = 18 })
MenuKit.stroke(leaveEndBtn, C.LINE, 0.5)

---------------------------------------------------------------------------
-- Helper: Typewriter Dialogue + Toast
---------------------------------------------------------------------------
local dlgTok = 0
local function setKeeperDialogue(line, mood)
	if not line or line == "" then return end
	dlgTok += 1
	local tok = dlgTok
	local moodCfg = {
		calm     = { text = "SERENE",      col = C.AMBER },
		tipsy    = { text = "GIDDY",       col = Color3.fromRGB(246, 128, 224) },
		unhinged = { text = "OVERCHARGED", col = Color3.fromRGB(255, 58, 108) },
	}
	local mc = moodCfg[mood or "calm"] or moodCfg.calm
	dlgMoodL.Text = mc.text
	dlgMoodL.TextColor3 = mc.col
	dlgMoodStroke.Color = mc.col
	dlgAccent.BackgroundColor3 = mc.col
	dlgStroke.Color = mc.col

	dlgLineL.Text = '"' .. line .. '"'
	dlgLineL.MaxVisibleGraphemes = 0
	playKeeperAnim("talk", 0.18)
	task.spawn(function()
		local n = utf8.len(dlgLineL.Text) or #dlgLineL.Text
		for i = 1, n, 2 do
			if dlgTok ~= tok then return end
			dlgLineL.MaxVisibleGraphemes = i
			task.wait(0.013)
		end
		if dlgTok == tok then dlgLineL.MaxVisibleGraphemes = -1 end
	end)
end

local toastTok = 0
local function showToast(msg, col, dur)
	toastTok += 1
	local tok = toastTok
	toastL.Text = msg
	toastL.TextColor3 = col or C.BONE
	toastStroke.Color = col or C.AMBER
	toastBanner.Visible = true
	if dur and dur > 0 then
		task.delay(dur, function()
			if toastTok == tok then toastBanner.Visible = false end
		end)
	end
end

---------------------------------------------------------------------------
-- Helper: Solve Modern R15 AnimationConstraints & Welds cleanly
---------------------------------------------------------------------------
local function solveModernR15(rig, rootCF)
	local hrp = rig:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
	hrp.CFrame = rootCF
	local solved = { [hrp] = true }
	local links = {}
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1 then
			local p0, p1 = d.Attachment0.Parent, d.Attachment1.Parent
			if p0 and p1 and p0:IsA("BasePart") and p1:IsA("BasePart") then
				table.insert(links, { p0 = p0, p1 = p1, c0 = d.Attachment0.CFrame, c1 = d.Attachment1.CFrame })
			end
		elseif d:IsA("JointInstance") and d.Part0 and d.Part1 then
			table.insert(links, { p0 = d.Part0, p1 = d.Part1, c0 = d.C0, c1 = d.C1 })
		end
	end
	for _ = 1, 14 do
		local progress = false
		for _, L in ipairs(links) do
			if solved[L.p0] and not solved[L.p1] then
				L.p1.CFrame = L.p0.CFrame * L.c0 * L.c1:Inverse()
				solved[L.p1] = true
				progress = true
			elseif solved[L.p1] and not solved[L.p0] then
				L.p0.CFrame = L.p1.CFrame * L.c1 * L.c0:Inverse()
				solved[L.p0] = true
				progress = true
			end
		end
		if not progress then break end
	end
end

---------------------------------------------------------------------------
-- 3D Blender VFX Spawners + ParticleEmitters + Dynamic Parlor Lighting
---------------------------------------------------------------------------
local SPARKLE_TEX = "rbxasset://textures/particles/sparkles_main.dds"

local function spawnBlenderVFX(templateName, cf, color, startScale, endScale, duration, spinSpeed, riseY)
	if not boothModel then return end
	local src = prAssets:FindFirstChild(templateName)
	if not src then return end
	local cl = src:Clone()
	cl.Name = "_VFX_" .. templateName
	local meshes = {}
	for _, d in ipairs(cl:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CastShadow = false
			if d:IsA("MeshPart") then
				table.insert(meshes, d)
				if color then d.Color = color end
				d.Material = Enum.Material.Glass
			elseif d ~= cl.PrimaryPart and color then
				d.Color = color
			end
		end
	end
	cl.Parent = boothModel
	cl:PivotTo(cf)
	local baseScale = cl:GetScale()
	cl:ScaleTo(math.max(0.01, baseScale * (startScale or 0.5)))

	task.spawn(function()
		local t0 = os.clock()
		local dy = riseY or 0
		while cl.Parent do
			local a = math.clamp((os.clock() - t0) / duration, 0, 1)
			local ease = 1 - (1 - a) ^ 3
			cl:ScaleTo(math.max(0.01, baseScale * (startScale + (endScale - startScale) * ease)))
			local posCF = cf + Vector3.new(0, dy * ease, 0)
			if spinSpeed and spinSpeed ~= 0 then
				cl:PivotTo(posCF * CFrame.Angles(0, a * spinSpeed, 0))
			else
				cl:PivotTo(posCF)
			end
			local tr = 0.08 + 0.92 * (a ^ 1.55)
			for _, m in ipairs(meshes) do m.Transparency = tr end
			if a >= 1 then break end
			RunService.RenderStepped:Wait()
		end
		if cl.Parent then cl:Destroy() end
	end)
end

local function spawnParticleBurst(worldPos, color, count, speedMin, speedMax, sizeVal, lifeMin, lifeMax, spreadDeg, accelY)
	if not boothModel then return end
	local p = Instance.new("Part")
	p.Name = "_VFX_Particles"
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.CFrame = CFrame.new(worldPos)
	p.Parent = boothModel

	local pe = Instance.new("ParticleEmitter")
	pe.Texture = SPARKLE_TEX
	pe.Color = ColorSequence.new(color or Color3.fromRGB(255, 224, 130))
	pe.LightEmission = 1
	pe.LightInfluence = 0
	pe.Brightness = 2.6
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, (sizeVal or 0.26) * 0.4),
		NumberSequenceKeypoint.new(0.25, sizeVal or 0.26),
		NumberSequenceKeypoint.new(1, 0),
	})
	pe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.65, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	pe.Lifetime = NumberRange.new(lifeMin or 0.55, lifeMax or 1.05)
	pe.Speed = NumberRange.new(speedMin or 1.2, speedMax or 3.6)
	pe.SpreadAngle = Vector2.new(spreadDeg or 75, spreadDeg or 75)
	pe.Acceleration = Vector3.new(0, accelY or 1.4, 0)
	pe.RotSpeed = NumberRange.new(-160, 160)
	pe.Drag = 2.2
	pe.Rate = 0
	pe.Parent = p
	pe:Emit(count or 18)

	local pl = Instance.new("PointLight")
	pl.Color = color or Color3.fromRGB(255, 224, 130)
	pl.Brightness = 2.2
	pl.Range = 5.5
	pl.Parent = p
	tween(pl, 0.45, { Brightness = 0 })

	task.delay((lifeMax or 1.05) + 0.35, function()
		if p and p.Parent then p:Destroy() end
	end)
end

local function clearCupAura(slot, kind)
	local rec = cupAuras[slot]
	if not rec then return end
	if kind then
		if rec[kind] and rec[kind].Parent then rec[kind]:Destroy() end
		rec[kind] = nil
	else
		for k, m in pairs(rec) do
			if m and m.Parent then m:Destroy() end
			rec[k] = nil
		end
	end
end

local function ensureCupAura(slot, kind, templateName, color, scaleMult)
	if not boothModel or not glassHomeCF[slot] then return end
	cupAuras[slot] = cupAuras[slot] or {}
	if cupAuras[slot][kind] and cupAuras[slot][kind].Parent then return end
	local src = prAssets:FindFirstChild(templateName)
	if not src then return end
	local cl = src:Clone()
	cl.Name = ("_CupAura_%d_%s"):format(slot, kind)
	for _, d in ipairs(cl:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CastShadow = false
			if d:IsA("MeshPart") then
				d.Material = Enum.Material.Glass
				d.Transparency = 0.22
				if color then d.Color = color end
			end
		end
	end
	cl.Parent = boothModel
	cl:ScaleTo(math.max(0.01, cl:GetScale() * (scaleMult or 0.72)))
	cl:PivotTo(glassHomeCF[slot])
	cupAuras[slot][kind] = cl
end

local function updateParlorMoodLighting(mood)
	local col = Color3.fromRGB(255, 198, 128)
	local mult = 1.0
	if mood == "tipsy" then
		col = Color3.fromRGB(246, 118, 224)
		mult = 1.15
	elseif mood == "unhinged" then
		col = Color3.fromRGB(255, 54, 126)
		mult = 1.35
	end
	for _, entry in ipairs(parlorAccentLights) do
		if entry.light and entry.light.Parent then
			tween(entry.light, 0.55, {
				Color = entry.baseColor:Lerp(col, 0.48),
				Brightness = entry.baseBright * mult,
			})
		end
	end
end

local function animateGlassSwap(slotA, slotB)
	local gA, gB = glassModels[slotA], glassModels[slotB]
	local hA, hB = glassHomeCF[slotA], glassHomeCF[slotB]
	if not gA or not gB or not hA or not hB then return end
	swapAnimBusy = true
	playSfx(Data.SOUNDS.cardWhoosh, 0.55, 1.25)
	spawnBlenderVFX("PR_VFX_SwapVortex", hA, Color3.fromRGB(196, 110, 255), 0.35, 1.05, 0.85, 8.0, 0.15)
	spawnBlenderVFX("PR_VFX_SwapVortex", hB, Color3.fromRGB(255, 206, 98), 0.35, 1.05, 0.85, -8.0, 0.15)
	spawnParticleBurst(hA.Position + Vector3.new(0, 0.35, 0), Color3.fromRGB(196, 110, 255), 14, 1.0, 2.8, 0.20, 0.45, 0.85, 90, 0.8)
	spawnParticleBurst(hB.Position + Vector3.new(0, 0.35, 0), Color3.fromRGB(255, 206, 98), 14, 1.0, 2.8, 0.20, 0.45, 0.85, 90, 0.8)
	task.spawn(function()
		local dur = 0.58
		local t0 = os.clock()
		while os.clock() - t0 < dur and boothModel do
			local a = math.clamp((os.clock() - t0) / dur, 0, 1)
			local ease = a * a * (3 - 2 * a)
			local arcY = math.sin(a * math.pi) * 0.42
			local arcZ = math.sin(a * math.pi) * 0.38
			local pA = hA.Position:Lerp(hB.Position, ease) + Vector3.new(0, arcY, arcZ)
			local pB = hB.Position:Lerp(hA.Position, ease) + Vector3.new(0, arcY, -arcZ)
			gA:PivotTo(CFrame.new(pA) * hA.Rotation * CFrame.Angles(0, ease * math.pi * 2, 0))
			gB:PivotTo(CFrame.new(pB) * hB.Rotation * CFrame.Angles(0, -ease * math.pi * 2, 0))
			RunService.RenderStepped:Wait()
		end
		if gA and gA.Parent then gA:PivotTo(hA) end
		if gB and gB.Parent then gB:PivotTo(hB) end
		swapAnimBusy = false
	end)
end

local function animateBellRing()
	if not bellModel or not bellHomeCF then return end
	playSfx(Data.SOUNDS.bell, 0.5, 1.05)
	spawnParticleBurst(bellHomeCF.Position + Vector3.new(0, 0.45, 0), Color3.fromRGB(255, 224, 128), 10, 0.8, 2.2, 0.18, 0.4, 0.75, 120, 1.2)
	task.spawn(function()
		local t0 = os.clock()
		while bellModel and bellModel.Parent do
			local el = os.clock() - t0
			if el > 0.7 then break end
			local swing = math.sin(el * 36) * math.exp(-el * 4.5) * math.rad(22)
			bellModel:PivotTo(bellHomeCF * CFrame.new(0, math.abs(swing) * 0.4, 0) * CFrame.Angles(0, 0, swing))
			RunService.RenderStepped:Wait()
		end
		if bellModel and bellModel.Parent then bellModel:PivotTo(bellHomeCF) end
	end)
end

local function animateGavelSlam()
	if not gavelModel or not gavelHomeCF then return end
	playSfx(Data.SOUNDS.gavel, 0.65, 0.95)
	shakeMag = math.max(shakeMag, 0.30)
	fovPunch = math.max(fovPunch, 4.5)
	task.spawn(function()
		local shocked = false
		local t0 = os.clock()
		while gavelModel and gavelModel.Parent do
			local el = os.clock() - t0
			if el > 0.55 then break end
			local p
			if el < 0.16 then
				p = CFrame.new(0, (el / 0.16) * 0.7, 0) * CFrame.Angles(math.rad(-42 * (el / 0.16)), 0, 0)
			elseif el < 0.25 then
				local k = (el - 0.16) / 0.09
				p = CFrame.new(0, (1 - k) * 0.7, 0) * CFrame.Angles(math.rad(-42 + 54 * k), 0, 0)
				if not shocked and k >= 0.75 then
					shocked = true
					spawnBlenderVFX("PR_VFX_GavelShockwave", gavelHomeCF * CFrame.new(0, 0.04, 0), Color3.fromRGB(255, 178, 72), 0.35, 1.85, 0.72, 2.2)
					spawnParticleBurst(gavelHomeCF.Position + Vector3.new(0, 0.15, 0), Color3.fromRGB(255, 188, 86), 24, 2.0, 5.2, 0.24, 0.45, 0.85, 110, -2.5)
				end
			else
				local k = (el - 0.25) / 0.30
				p = CFrame.Angles(math.rad(12 * (1 - k)), 0, 0)
			end
			gavelModel:PivotTo(gavelHomeCF * p)
			RunService.RenderStepped:Wait()
		end
		if gavelModel and gavelModel.Parent then gavelModel:PivotTo(gavelHomeCF) end
	end)
end

---------------------------------------------------------------------------
-- 3D Glass Visual Update + Animated Drink Sequences
---------------------------------------------------------------------------
local function setGlassFill(gm, fillFraction, visColor, foamColor)
	if not gm then return end
	local core = gm:FindFirstChild("PR_LiquidCore_mesh", true)
	local foam = gm:FindFirstChild("PR_LiquidFoam_mesh", true)
	if core then
		if fillFraction <= 0.02 then
			core.Transparency = 1
		else
			core.Transparency = 0
			core.Color = visColor
		end
	end
	if foam then
		if fillFraction <= 0.02 then
			foam.Transparency = 1
		else
			foam.Transparency = 0
			foam.Color = foamColor
		end
	end
end

local function updateTableVisuals()
	if not boothModel or not state then return end

	-- 1. Update 3 cups, dynamic lights, effervescent bubbles, persistent 2x/Spiritum auras & floating labels
	ruleOverlay.Visible = (state.phase == "rule_offer")
	for i = 1, 3 do
		local gData = state.glasses[i]
		local gm = glassModels[i]
		local tag = glassBillboards[i]
		if gData and gm and tag then
			local vis = Data.potionVisual(gData.potency, gData.revealed)
			local cLight = cupLights[i]
			local cEmit  = cupEmitters[i]
			if gData.drunk then
				setGlassFill(gm, 0, vis.color, vis.foam)
				tag.holder.Visible = false
				if cLight then cLight.Enabled = false end
				if cEmit then cEmit.Enabled = false end
				if EXT.cupSteam[i] then EXT.cupSteam[i].Enabled = false end
				clearCupAura(i)
			else
				setGlassFill(gm, 1, vis.color, vis.foam)
				if cLight then
					cLight.Enabled = true
					cLight.Color = vis.color
					cLight.Brightness = (gData.isSpiritum or gData.doubled) and 2.4 or 1.35
				end
				if cEmit then
					cEmit.Enabled = true
					cEmit.Color = ColorSequence.new(vis.color, vis.foam)
					cEmit.Rate = (gData.isSpiritum or gData.doubled) and 14 or 6
				end
				if EXT.cupSteam[i] then
					EXT.cupSteam[i].Enabled = true
					EXT.cupSteam[i].Color = ColorSequence.new(vis.foam, Color3.fromRGB(255, 255, 255))
					EXT.cupSteam[i].Rate = (gData.isSpiritum or gData.doubled) and 7 or 3
				end
				if gData.doubled then
					ensureCupAura(i, "double", "PR_VFX_DoubleSpire", Color3.fromRGB(255, 92, 76), 0.48)
				else
					clearCupAura(i, "double")
				end
				if gData.isSpiritum and gData.revealed then
					ensureCupAura(i, "spiritum", "PR_VFX_SpiritumFlame", Color3.fromRGB(255, 34, 112), 0.56)
				else
					clearCupAura(i, "spiritum")
				end
				tag.holder.Visible = (not animatingSlots[i]) and (not swapAnimBusy) and (not ruleOverlay.Visible) and (not endOverlay.Visible)
				if gData.revealed then
					tag.numL.Text = tostring(gData.potency)
					tag.numL.TextColor3 = gData.potency >= 8 and Color3.fromRGB(255, 62, 108)
						or (gData.potency >= 4 and Color3.fromRGB(255, 168, 86) or Color3.fromRGB(255, 244, 198))
				else
					tag.numL.Text = "?"
					tag.numL.TextColor3 = Color3.fromRGB(255, 240, 206)
				end
				tag.subL.Text = gData.doubled and "2× DOUBLED" or (gData.isSpiritum and "SPIRITUM!" or "")
				tag.subL.TextColor3 = gData.isSpiritum and Color3.fromRGB(255, 48, 108) or Color3.fromRGB(255, 118, 118)
			end
			-- Update quick slot button text (dim cleanly when not player's active turn!)
			local sb = slotBtns[i]
			if sb then
				local canAct = (state.phase == "player_turn") and (not state.busy) and (not localActionLock)
				if gData.drunk then
					sb.btn.Text = ("CUP %d · EMPTY"):format(i)
					sb.btn.TextColor3 = C.FAINT
					sb.btn.BackgroundTransparency = 0.45
					sb.stroke.Transparency = 0.85
				else
					local tagStr = gData.revealed and tostring(gData.potency) or "?"
					if gData.doubled then tagStr = tagStr .. " 2×" end
					sb.btn.Text = ("CUP %d  [%s]"):format(i, tagStr)
					sb.btn.TextColor3 = canAct and C.BONE or C.DIM
					sb.btn.BackgroundTransparency = canAct and 0.15 or 0.40
					sb.stroke.Color = canAct and (gData.doubled and C.RED or (gData.revealed and C.AMBER or C.LINE)) or C.FAINT
					sb.stroke.Transparency = canAct and 0.35 or 0.75
				end
			end
		end
	end

	-- 2. Update Diegetic 3D Scoreboard + Neon Meter Tubes!
	if scoreGui then
		local bg = scoreGui:FindFirstChildOfClass("Frame")
		if bg then
			local vk = bg:FindFirstChild("ValKeeper")
			local vy = bg:FindFirstChild("ValYou")
			local mk = bg:FindFirstChild("MaxKeeper")
			local my = bg:FindFirstChild("MaxYou")
			local rs = bg:FindFirstChild("RuleStatus")
			if vk then vk.Text = tostring(state.keeperTox) end
			if vy then vy.Text = tostring(state.playerTox) end
			if mk then mk.Text = "/ " .. tostring(state.keeperLimit) end
			if my then my.Text = "/ " .. tostring(state.playerLimit) end
			if rs then
				local ruleTags = {}
				for _, rid in ipairs(state.rules or {}) do
					local rd = Data.RULE_CHANGES[rid]
					if rd then table.insert(ruleTags, rd.badge) end
				end
				local rulesStr = #ruleTags > 0 and table.concat(ruleTags, " · ") or "STANDARD ELIXIRS (1–5)"
				rs.Text = ("ROUND %d  ·  %s\n%s"):format(state.round, state.tierName, rulesStr)
			end
		end
	end

	local function scaleTube(tube, baseSz, basePos, ratio, dangerCol, normalCol)
		if not tube or not baseSz or not basePos then return end
		local f = math.clamp(ratio, 0.04, 1.0)
		local newH = baseSz.Y * f
		local bottomY = basePos.Y - baseSz.Y * 0.5
		tween(tube, 0.35, {
			Size = Vector3.new(baseSz.X, newH, baseSz.Z),
			Position = Vector3.new(basePos.X, bottomY + newH * 0.5, basePos.Z),
			Color = ratio >= 0.72 and dangerCol or normalCol,
		})
	end
	scaleTube(tubeKeeper, tubeKeeperBaseSz, tubeKeeperBasePos, state.keeperTox / math.max(1, state.keeperLimit), Color3.fromRGB(255, 42, 108), Color3.fromRGB(246, 92, 232))
	scaleTube(tubePlayer, tubePlayerBaseSz, tubePlayerBasePos, state.playerTox / math.max(1, state.playerLimit), Color3.fromRGB(255, 76, 62), Color3.fromRGB(82, 246, 140))

	-- 3. Update Keeper Curse Halo intensity, mood lighting & live Blender mood animation!
	if state.phase ~= "gameover" then
		updateKeeperMoodAnim(state.keeperMood)
		updateParlorMoodLighting(state.keeperMood)
	end
	if curseHaloModel then
		local m = state.keeperMood
		local alpha = (m == "unhinged") and 0.08 or ((m == "tipsy") and 0.42 or 0.85)
		local col = (m == "unhinged") and Color3.fromRGB(255, 32, 82) or Color3.fromRGB(235, 96, 212)
		for _, d in ipairs(curseHaloModel:GetDescendants()) do
			if d:IsA("MeshPart") then
				tween(d, 0.45, { Transparency = alpha, Color = col })
			end
		end
	end

	-- 4. Update HUD Header, Sacred Ward Pill, Secret Pact Button, Heartbeat & Mood Color Grading!
	saltPill.Visible = (state.playerSalt == true)
	if EXT.pactBtn then
		EXT.pactBtn.Visible = (state.canPact == true) and (not state.busy) and (not localActionLock) and (not ruleOverlay.Visible) and (not endOverlay.Visible)
	end
	EXT.updateHeartbeat(state)
	if state.phase ~= "gameover" then
		if state.phase == "rule_offer" then
			EXT.setCamBeat(-5, CFrame.new(0, 0.08, -0.45))
		elseif state.canPact or ((state.playerLimit - state.playerTox) <= 3) or ((state.keeperLimit - state.keeperTox) <= 3) then
			EXT.setCamBeat(-3, CFrame.new(0, 0, -0.26))
		else
			EXT.setCamBeat(0, CFrame.new())
		end
	end
	local pTurn = (state.phase == "player_turn") and (not state.busy) and (not localActionLock)
	if state.phase == "player_turn" and not state.busy and not localActionLock then
		roundBadgeL.Text = ("ROUND %d  ·  YOUR TURN"):format(state.round)
		roundBadgeL.TextColor3 = C.GREEN
		statusSubL.Text = selectedCardIdx and "Click a cup [1–3] to apply card (ESC cancel)" or "Click a cup directly [1–3] to sip, or play a Talisman"
		local hovValid = (hoveredSlot >= 1 and hoveredSlot <= 3 and state.glasses[hoveredSlot] and not state.glasses[hoveredSlot].drunk)
		if selectedCardIdx then
			takeShotBtn.Text = hovValid and ("USE CARD ON CUP " .. hoveredSlot) or "PICK TARGET CUP  [1–3]"
		else
			takeShotBtn.Text = hovValid and ("TAKE A SIP  ·  CUP " .. hoveredSlot) or "CLICK A CUP ON TABLE  [1–3]"
		end
		takeShotBtn.TextColor3 = C.BONE
		takeShotStroke.Color = selectedCardIdx and C.AMBER or Color3.fromRGB(246, 94, 212)
	elseif state.phase == "resolving" or (state.phase == "player_turn" and (state.busy or localActionLock)) then
		roundBadgeL.Text = ("ROUND %d  ·  TAKING A SIP"):format(state.round)
		roundBadgeL.TextColor3 = C.AMBER
		statusSubL.Text = "Resolving elixir sip — 1 drink per turn..."
		takeShotBtn.Text = "TAKING A SIP..."
		takeShotBtn.TextColor3 = C.SOFT
		takeShotStroke.Color = C.DIM
	elseif state.phase == "keeper_turn" then
		roundBadgeL.Text = ("ROUND %d  ·  KEEPER'S TURN"):format(state.round)
		roundBadgeL.TextColor3 = Color3.fromRGB(246, 122, 218)
		statusSubL.Text = "The Keeper is choosing her cup..."
		takeShotBtn.Text = "THE KEEPER IS CHOOSING..."
		takeShotBtn.TextColor3 = C.DIM
		takeShotStroke.Color = C.DIM
	elseif state.phase == "rule_offer" then
		roundBadgeL.Text = ("ROUND %d  ·  RULE CHANGE!"):format(state.round)
		roundBadgeL.TextColor3 = Color3.fromRGB(255, 68, 138)
		statusSubL.Text = "Accept her new rule, or offer yen to refuse"
		takeShotBtn.Text = "RULE CHANGE OFFERED"
		takeShotBtn.TextColor3 = C.DIM
		takeShotStroke.Color = C.DIM
	end

	local pRatio = math.clamp(state.playerTox / math.max(1, state.playerLimit), 0, 1.1)
	tween(vignetteFrame, 0.5, { BackgroundTransparency = math.clamp(1.0 - pRatio * 0.22, 0.72, 1.0) })
	tween(vigStroke, 0.5, { Transparency = math.clamp(1.0 - pRatio * 0.72, 0.25, 1.0) })
	if spiritCC then
		local moodTint = (state.keeperMood == "unhinged") and Color3.fromRGB(255, 212, 224)
			or ((state.keeperMood == "tipsy") and Color3.fromRGB(255, 236, 246) or Color3.fromRGB(255, 248, 238))
		local baseTint = Color3.fromRGB(255, math.floor(255 - pRatio * 36), math.floor(255 - pRatio * 18))
		tween(spiritCC, 0.6, {
			Saturation = pRatio * 0.24 + (state.keeperMood == "unhinged" and 0.08 or 0.02),
			Contrast = pRatio * 0.14 + (state.keeperMood == "unhinged" and 0.06 or 0.03),
			TintColor = baseTint:Lerp(moodTint, 0.45),
		})
	end
end

---------------------------------------------------------------------------
-- Card Hand UI Rebuild (Full Illustrated Shrine Tarot Deck!)
---------------------------------------------------------------------------
local cardButtons = {}
local function clearCardSelection()
	selectedCardIdx = nil
	toastBanner.Visible = false
	updateTableVisuals()
end

local function rebuildCardHand()
	for _, c in ipairs(handContainer:GetChildren()) do c:Destroy() end
	cardButtons = {}
	if not state then return end
	local hand = state.playerHand or {}
	local n = #hand
	for idx, cid in ipairs(hand) do
		local cd = Data.getCard(cid)
		if cd then
			local cw, ch = 152, 216
			local step = math.min(168, math.floor(860 / math.max(1, n)))
			local xPos = (idx - 1) * step
			local rot = (idx - (n + 1) * 0.5) * 3.5
			local isSel = (selectedCardIdx == idx)
			local hasArt = type(cd.image) == "string" and cd.image ~= ""

			local btn = new("TextButton", {
				Name = "Card_" .. idx, Text = "", AutoButtonColor = false, BorderSizePixel = 0,
				Position = UDim2.fromOffset(xPos, isSel and -30 or 10), Size = UDim2.fromOffset(cw, ch),
				Rotation = isSel and 0 or rot, BackgroundColor3 = Color3.fromRGB(236, 224, 198),
				ZIndex = 6 + idx, Parent = handContainer,
			})
			MenuKit.corner(btn, UDim.new(0, 4))
			local outerSt = MenuKit.stroke(btn, isSel and C.AMBER or Color3.fromRGB(22, 18, 26), 0, isSel and 3 or 2)
			local inner = frame(btn, {
				Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 1, -12),
				BackgroundColor3 = Color3.fromRGB(16, 12, 20), ClipsDescendants = true, ZIndex = 7 + idx,
			})
			MenuKit.stroke(inner, Color3.fromRGB(214, 174, 84), 0.25, 1.4)

			if hasArt then
				new("ImageLabel", {
					Name = "CardArt", Image = cd.image, ScaleType = Enum.ScaleType.Crop,
					BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 7 + idx, Parent = inner,
				})
				frame(inner, { Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = cd.color, ZIndex = 9 + idx })
				local badge = frame(inner, {
					AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 7),
					Size = UDim2.fromOffset(28, 28), BackgroundColor3 = Color3.fromRGB(14, 10, 18),
					BackgroundTransparency = 0.18, ZIndex = 9 + idx,
				})
				MenuKit.corner(badge, UDim.new(0, 5))
				MenuKit.stroke(badge, cd.color, 0.15, 1.3)
				text(badge, cd.glyph, { font = GOT(Enum.FontWeight.Bold), size = 16, color = cd.color, x = Enum.TextXAlignment.Center, sz = UDim2.fromScale(1, 1), z = 10 + idx })

				local bar = frame(inner, {
					AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1),
					Size = UDim2.new(1, 0, 0, 46), BackgroundColor3 = Color3.fromRGB(10, 8, 15),
					BackgroundTransparency = 0.16, ZIndex = 9 + idx,
				})
				frame(bar, { Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = cd.color, ZIndex = 10 + idx })
				text(bar, cd.short, { font = OSW(Enum.FontWeight.Bold), size = 18, color = C.BONE, x = Enum.TextXAlignment.Center, sz = UDim2.new(1, -6, 0, 22), pos = UDim2.fromOffset(3, 5), z = 10 + idx })
				text(bar, cd.target == "self" and "INSTANT" or "PICK CUP", { font = GOT(Enum.FontWeight.Bold), size = 9, color = cd.color, x = Enum.TextXAlignment.Center, sz = UDim2.new(1, -6, 0, 14), pos = UDim2.fromOffset(3, 28), z = 10 + idx })
			else
				frame(inner, { Size = UDim2.new(1, 0, 0, 5), BackgroundColor3 = cd.color, ZIndex = 8 + idx })
				local seal = frame(inner, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 20), Size = UDim2.fromOffset(76, 76), BackgroundColor3 = cd.color, BackgroundTransparency = 0.14, ZIndex = 8 + idx })
				MenuKit.corner(seal, UDim.new(0, 10))
				text(seal, cd.glyph, { font = GOT(Enum.FontWeight.Bold), size = 44, color = Color3.fromRGB(16, 12, 18), x = Enum.TextXAlignment.Center, sz = UDim2.fromScale(1, 1), z = 9 + idx })
				text(inner, cd.short, { font = OSW(Enum.FontWeight.Bold), size = 20, color = C.BONE, x = Enum.TextXAlignment.Center, sz = UDim2.new(1, -8, 0, 26), pos = UDim2.fromOffset(4, 108), z = 8 + idx })
				text(inner, cd.target == "self" and "INSTANT" or "PICK CUP", { font = GOT(Enum.FontWeight.Bold), size = 10, color = cd.color, x = Enum.TextXAlignment.Center, sz = UDim2.new(1, -8, 0, 16), pos = UDim2.fromOffset(4, 138), z = 8 + idx })
				text(inner, cd.tag, { font = GOT(Enum.FontWeight.Regular), size = 9, color = C.DIM, x = Enum.TextXAlignment.Center, sz = UDim2.new(1, -8, 0, 14), pos = UDim2.fromOffset(4, 164), z = 8 + idx })
			end

			btn.MouseEnter:Connect(function()
				playSfx(Data.SOUNDS.hover, 0.14, 1.1)
				tween(btn, 0.14, { Position = UDim2.fromOffset(xPos, -34), Rotation = 0 })
				tween(outerSt, 0.14, { Color = cd.color, Thickness = 3 })
				tipTagL.Text = cd.tag
				tipRibbon.BackgroundColor3 = cd.color
				tipNameL.Text = cd.name
				tipDescL.Text = cd.desc
				tipDescL.TextColor3 = cd.color
				tipStroke.Color = cd.color
				cardTooltip.Visible = true
			end)
			btn.MouseLeave:Connect(function()
				if selectedCardIdx ~= idx then
					tween(btn, 0.18, { Position = UDim2.fromOffset(xPos, 10), Rotation = rot })
					tween(outerSt, 0.18, { Color = Color3.fromRGB(22, 18, 26), Thickness = 2 })
				end
				cardTooltip.Visible = false
			end)
			btn.Activated:Connect(function()
				if not state or state.phase ~= "player_turn" or state.busy or localActionLock then return end
				playSfx(Data.SOUNDS.click, 0.25)
				if cd.target == "self" then
					selectedCardIdx = nil
					cardTooltip.Visible = false
					localActionLock = true
					localLockToken += 1
					local tok = localLockToken
					task.delay(2.5, function()
						if localLockToken == tok then localActionLock = false end
					end)
					event:FireServer("playCard", idx, 0)
				else
					if selectedCardIdx == idx then
						clearCardSelection()
						rebuildCardHand()
					else
						selectedCardIdx = idx
						showToast("CLICK A CUP [1–3] TO USE " .. cd.short .. "  (RIGHT-CLICK / ESC CANCEL)", cd.color, 0)
						rebuildCardHand()
						updateTableVisuals()
					end
				end
			end)
			cardButtons[idx] = btn
		end
	end
end

---------------------------------------------------------------------------
-- Live First-Person Roblox Avatar Arm/Hand Helper (Real R15 / R6 Player_Drink!)
---------------------------------------------------------------------------
local function getBoothPlayerRightGripCF()
	if boothPlayerModel and boothPlayerModel.Parent then
		local rh = boothPlayerModel:FindFirstChild("RightHand")
		if rh and rh:IsA("BasePart") then
			local att = rh:FindFirstChild("RightGripAttachment")
			if att and att:IsA("Attachment") then
				return rh.CFrame * att.CFrame
			end
			return rh.CFrame * CFrame.new(0, -0.14, -0.12)
		end
		local ra = boothPlayerModel:FindFirstChild("Right Arm")
		if ra and ra:IsA("BasePart") then
			return ra.CFrame * CFrame.new(0, -0.92, -0.18)
		end
	end
	if boothCamCF then
		return boothCamCF * CFrame.new(0.42, -0.32, -1.65)
	end
	return CFrame.new()
end

local function setBoothPlayerVisible(visible)
	boothPlayerWantVis = (visible == true)
	if not boothPlayerModel or not boothPlayerModel.Parent then return end
	boothPlayerTargetCF = visible and boothPlayerActiveCF or boothPlayerIdleCF
end

local function getKeeperRightGripCF()
	if keeperModel and keeperModel.Parent then
		local rh = keeperModel:FindFirstChild("RightHand")
		if rh and rh:IsA("BasePart") then
			local att = rh:FindFirstChild("RightGripAttachment")
			if att and att:IsA("Attachment") then
				return rh.CFrame * att.CFrame
			end
			return rh.CFrame * CFrame.new(0, -0.14, -0.10)
		end
		local ra = keeperModel:FindFirstChild("Right Arm")
		if ra and ra:IsA("BasePart") then
			return ra.CFrame * CFrame.new(0, -0.88, -0.14)
		end
	end
	return nil
end

local function playBoothPlayerTrack(slot, fade)
	local tr = boothPlayerTracks[slot]
	if not tr then return end
	pcall(function()
		if tr.IsPlaying then tr:Stop(0.06) end
		tr:Play(fade or 0.10, 1.0, 1.0)
	end)
end

---------------------------------------------------------------------------
-- 3D Drink (Player's Actual Roblox Avatar Hand!) & 3D Textured Talisman Card Toss
---------------------------------------------------------------------------
local function playCardFlickAnimation(cardDef, targetSlot)
	if not boothModel or not boothCamCF then return end
	local cardColor = cardDef and cardDef.color or C.AMBER
	local cardImage = cardDef and cardDef.image or ""
	local cardTpl = prAssets:FindFirstChild("PR_TalismanCard_3D") or prAssets:FindFirstChild("PR_TalismanCard")
	local targetPos = (targetSlot and glassHomeCF[targetSlot])
		and (glassHomeCF[targetSlot].Position + Vector3.new(0, 0.85, 0))
		or (glassHomeCF[2] and (glassHomeCF[2].Position + Vector3.new(0, 0.72, 0.72)) or (boothCamCF * CFrame.new(0, -0.35, -3.1)).Position)

	-- Brief real Roblox arm toss gesture on player's own avatar
	setBoothPlayerVisible(true)
	playBoothPlayerTrack("card", 0.08)

	task.spawn(function()
		local cardModel = nil
		if cardTpl then
			cardModel = cardTpl:Clone()
			cardModel.Name = "_VFX_PlayedCard"
			for _, d in ipairs(cardModel:GetDescendants()) do
				if d:IsA("BasePart") then
					d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CastShadow = false
					local nl = d.Name:lower()
					if cardColor and (nl:find("accent") or d.Name == "PR_TalismanCard_mesh3") then
						d.Color = cardColor
						d.Material = Enum.Material.Glass
					elseif d:IsA("MeshPart") and nl:find("artface") and cardImage ~= "" then
						-- Apply TextureID AND crisp Front SurfaceGui (-Z face) so Tarot artwork always pops vividly in 3D flight!
						pcall(function() d.TextureID = cardImage end)
						local sg = Instance.new("SurfaceGui")
						sg.Name = "CardArtFaceGui"
						sg.Face = Enum.NormalId.Front
						sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
						sg.PixelsPerStud = 360
						sg.LightInfluence = 0.20
						sg.AlwaysOnTop = false
						sg.Parent = d
						local img = Instance.new("ImageLabel")
						img.BackgroundTransparency = 1
						img.Size = UDim2.fromScale(1, 1)
						img.Image = cardImage
						img.ScaleType = Enum.ScaleType.Crop
						img.Parent = sg
					end
				end
			end
			cardModel.Parent = boothModel
		end

		-- ArtFace sits on local -Z (LookVector), so CFrame.lookAt(pos, boothCamCF.Position) points the Tarot artwork squarely at camera!
		local camPos = boothCamCF.Position
		local windupPos = (boothCamCF * CFrame.new(0.55, -0.22, -2.25)).Position
		local endFaceCF = CFrame.lookAt(targetPos, camPos) * CFrame.Angles(math.rad(-10), 0, 0)

		-- Phase 1 (0.20s): Showcase card clearly face-on to camera beside player's hand
		local t0 = os.clock()
		while os.clock() - t0 < 0.20 do
			local a = math.clamp((os.clock() - t0) / 0.20, 0, 1)
			local ease = 1 - (1 - a) ^ 3
			if cardModel and cardModel.Parent then
				local p = (boothCamCF * CFrame.new(0.75, -0.58, -1.95)).Position:Lerp(windupPos, ease)
				cardModel:PivotTo(CFrame.lookAt(p, camPos) * CFrame.Angles(0, 0, math.rad(10 * (1 - ease))))
			end
			RunService.RenderStepped:Wait()
		end

		-- Phase 2 (0.40s): Arc smoothly to target with clean 360-degree flourish, landing ArtFace squarely facing camera!
		local releasePos = cardModel and cardModel:GetPivot().Position or windupPos
		t0 = os.clock()
		while os.clock() - t0 < 0.40 do
			local a = math.clamp((os.clock() - t0) / 0.40, 0, 1)
			local ease = 1 - (1 - a) ^ 3
			if cardModel and cardModel.Parent then
				local arc = math.sin(a * math.pi) * 0.44
				local p = releasePos:Lerp(targetPos, ease) + Vector3.new(0, arc, 0)
				local faceCF = CFrame.lookAt(p, camPos)
				local flourishY = ease * math.pi * 2 -- full 360° so it lands cleanly front-facing!
				cardModel:PivotTo(faceCF * CFrame.Angles(math.rad(-10 * ease), flourishY, 0))
			end
			RunService.RenderStepped:Wait()
		end

		-- Phase 3 (0.18s): Dramatic showcase pause face-on above target, then burst into Blender VFX & dissolve!
		if cardModel and cardModel.Parent then
			cardModel:PivotTo(endFaceCF)
		end
		if not handAnimOverride then setBoothPlayerVisible(false) end
		task.wait(0.18)

		if cardModel and cardModel.Parent then
			spawnBlenderVFX("PR_VFX_LiquidVortex", CFrame.new(targetPos), cardColor, 0.22, 0.62, 0.48, 7.0, 0.10)
			spawnParticleBurst(targetPos, cardColor, 16, 1.4, 3.6, 0.20, 0.45, 0.85, 95, 1.2)
			local tFade = os.clock()
			while cardModel.Parent and os.clock() - tFade < 0.24 do
				local fa = math.clamp((os.clock() - tFade) / 0.24, 0, 1)
				for _, d in ipairs(cardModel:GetDescendants()) do
					if d:IsA("BasePart") then
						d.Transparency = math.min(1, 0.1 + fa * 0.9)
					elseif d:IsA("ImageLabel") then
						d.ImageTransparency = math.min(1, fa)
					end
				end
				RunService.RenderStepped:Wait()
			end
			if cardModel.Parent then cardModel:Destroy() end
		end
	end)
end

local function playDrinkAnimation(actor, slot, potency, isSpiritum)
	local gm = glassModels[slot]
	local home = glassHomeCF[slot]
	if not gm or not home then return end
	animatingSlots[slot] = true
	if glassBillboards[slot] and glassBillboards[slot].holder then
		glassBillboards[slot].holder.Visible = false
	end
	local vis = Data.potionVisual(potency, true)
	setGlassFill(gm, 1, vis.color, vis.foam)
	playSfx(Data.SOUNDS.clink, 0.42, isSpiritum and 0.8 or 1.05)

	task.spawn(function()
		if actor == "player" and boothCamCF then
			handAnimOverride = true
			setBoothPlayerVisible(true)
			if boothPlayerModel and boothPlayerActiveCF then
				local hrp = boothPlayerModel:FindFirstChild("HumanoidRootPart")
				if hrp then hrp.CFrame = boothPlayerActiveCF end
			end
			playBoothPlayerTrack("drink", 0.08)
			playPlayerCharDrink()

			local flatLook = Vector3.new(boothCamCF.LookVector.X, 0, boothCamCF.LookVector.Z)
			if flatLook.Magnitude < 0.01 then flatLook = Vector3.new(0, 0, -1) end
			local baseCupRot = CFrame.lookAt(Vector3.zero, flatLook.Unit).Rotation

			local t0 = os.clock()
			while os.clock() - t0 < 0.42 do
				local a = math.clamp((os.clock() - t0) / 0.42, 0, 1)
				local ease = 1 - (1 - a) ^ 3
				local gripPos = getBoothPlayerRightGripCF().Position + Vector3.new(0, 0.06, 0)
				local goalCF = CFrame.new(gripPos) * baseCupRot * CFrame.Angles(math.rad(10), math.rad(-10), 0)
				gm:PivotTo(home:Lerp(goalCF, ease))
				RunService.RenderStepped:Wait()
			end

			playSfx(Data.SOUNDS.sip or Data.SOUNDS.pour, 0.36, isSpiritum and 0.88 or 1.06, 0.95)
			local burstPos = getBoothPlayerRightGripCF().Position + Vector3.new(0, 0.18, 0)
			spawnParticleBurst(burstPos, vis.color, isSpiritum and 28 or 14, 1.0, 3.2, 0.20, 0.45, 0.90, 85, 1.3)
			if isSpiritum or potency >= 4 then
				shakeMag = math.max(shakeMag, isSpiritum and 0.30 or 0.14)
				fovPunch = math.max(fovPunch, isSpiritum and 4.4 or 2.0)
				spawnBlenderVFX("PR_VFX_SplashCrown", CFrame.new(burstPos), vis.color, 0.25, 0.85, 0.65, 3.2, 0.14)
			end
			if isSpiritum then
				spawnBlenderVFX("PR_VFX_SpiritumFlame", CFrame.new(burstPos), Color3.fromRGB(255, 34, 112), 0.30, 0.95, 0.90, 4.2, 0.22)
			end

			t0 = os.clock()
			while os.clock() - t0 < 0.62 do
				local a = math.clamp((os.clock() - t0) / 0.62, 0, 1)
				local sipTilt = math.sin(a * math.pi) * math.rad(50)
				local gripPos = getBoothPlayerRightGripCF().Position + Vector3.new(0, 0.08, 0)
				local goalCF = CFrame.new(gripPos) * baseCupRot * CFrame.Angles(sipTilt, math.rad(-12), math.rad(8) * math.sin(a * math.pi))
				gm:PivotTo(goalCF)
				if a > 0.46 then setGlassFill(gm, 0, vis.color, vis.foam) end
				RunService.RenderStepped:Wait()
			end

			local releaseCF = gm:GetPivot()
			t0 = os.clock()
			while os.clock() - t0 < 0.36 do
				local a = math.clamp((os.clock() - t0) / 0.36, 0, 1)
				local ease = a * a * (3 - 2 * a)
				gm:PivotTo(releaseCF:Lerp(home, ease))
				RunService.RenderStepped:Wait()
			end
			gm:PivotTo(home)
			playSfx(Data.SOUNDS.clink, 0.24, 0.92)
			setBoothPlayerVisible(false)
			handAnimOverride = false
		else
			-- Keeper physically grasps the cup with her animated RightHand during Keeper_Drink!
			local head = keeperModel and keeperModel:FindFirstChild("Head")
			local fallbackMouthPos = head and (head.Position + Vector3.new(0, -0.20, 0.55)) or (home.Position + Vector3.new(0, 1.5, -1.9))
			local function keeperCupGoalCF(tiltRad)
				local gripCF = getKeeperRightGripCF()
				if gripCF then
					return CFrame.new(gripCF.Position + Vector3.new(0, 0.04, 0)) * home.Rotation * CFrame.Angles(tiltRad, 0, 0)
				end
				return CFrame.new(fallbackMouthPos) * home.Rotation * CFrame.Angles(tiltRad, 0, 0)
			end

			local t0 = os.clock()
			while os.clock() - t0 < 0.42 do
				local a = math.clamp((os.clock() - t0) / 0.42, 0, 1)
				local ease = 1 - (1 - a) ^ 3
				gm:PivotTo(home:Lerp(keeperCupGoalCF(math.rad(-14) * ease), ease))
				RunService.RenderStepped:Wait()
			end

			playSfx(Data.SOUNDS.sip or Data.SOUNDS.pour, 0.32, isSpiritum and 0.88 or 1.12, 0.95)
			local fxPos = (getKeeperRightGripCF() and getKeeperRightGripCF().Position or fallbackMouthPos) + Vector3.new(0, 0.15, 0)
			spawnBlenderVFX("PR_VFX_SplashCrown", CFrame.new(fxPos), vis.color, 0.24, 0.82, 0.62, -3.0, 0.14)
			spawnParticleBurst(fxPos, vis.color, isSpiritum and 26 or 14, 1.1, 3.2, 0.20, 0.45, 0.9, 95, 1.2)
			if isSpiritum then
				spawnBlenderVFX("PR_VFX_SpiritumFlame", CFrame.new(fxPos), Color3.fromRGB(255, 34, 112), 0.28, 0.95, 0.90, -4.2, 0.20)
			end
			if isSpiritum or potency >= 4 then
				shakeMag = math.max(shakeMag, isSpiritum and 0.24 or 0.11)
			end

			t0 = os.clock()
			while os.clock() - t0 < 0.58 do
				local a = math.clamp((os.clock() - t0) / 0.58, 0, 1)
				local tilt = math.rad(-14) - math.sin(a * math.pi) * math.rad(34)
				gm:PivotTo(keeperCupGoalCF(tilt))
				if a > 0.48 then setGlassFill(gm, 0, vis.color, vis.foam) end
				RunService.RenderStepped:Wait()
			end

			local releaseCF = gm:GetPivot()
			t0 = os.clock()
			while os.clock() - t0 < 0.34 do
				local a = math.clamp((os.clock() - t0) / 0.34, 0, 1)
				local ease = a * a * (3 - 2 * a)
				gm:PivotTo(releaseCF:Lerp(home, ease))
				RunService.RenderStepped:Wait()
			end
			gm:PivotTo(home)
			playSfx(Data.SOUNDS.clink, 0.22, 0.94)
		end
		animatingSlots[slot] = nil
	end)
end

local function handleFX(fx)
	if type(fx) ~= "table" then return end
	if fx.kind == "pour" then
		resetKeeperEndPose()
		playSfx(Data.SOUNDS.taiko, 0.42, 1.08)
		playKeeperAnim("pour", 0.14)
		animateBellRing()
		for i = 1, 3 do
			task.delay((i - 1) * 0.26, function()
				if not boothModel or not glassHomeCF[i] then return end
				playSfx(Data.SOUNDS.pour, 0.34, 0.96 + i * 0.06, 0.92)
				playSfx(Data.SOUNDS.clink, 0.22, 0.95 + i * 0.10)
				local gData = state and state.glasses[i]
				local vis = gData and Data.potionVisual(gData.potency, gData.revealed) or Data.potionVisual(1, false)
				spawnBlenderVFX("PR_VFX_ElixirPourStream", glassHomeCF[i] * CFrame.new(0, 0.12, 0), vis.color, 0.22, 0.48, 0.74, 2.0)
				spawnBlenderVFX("PR_VFX_LiquidVortex", glassHomeCF[i], vis.color, 0.20, 0.54, 0.80, 4.8, 0.06)
				spawnParticleBurst(glassHomeCF[i].Position + Vector3.new(0, 0.42, 0), vis.color, 12, 0.8, 2.3, 0.17, 0.45, 0.85, 70, 1.4)
			end)
		end
	elseif fx.kind == "drink" then
		if fx.actor == "keeper" then
			playKeeperAnim("drink", 0.12)
			if (fx.potency or 0) >= 4 or fx.isSpiritum then
				task.delay(0.95, function()
					if inMatch and not keeperBustedHold then playKeeperAnim("shock", 0.12) end
				end)
			end
		elseif (fx.potency or 0) >= 4 or fx.isSpiritum then
			task.delay(0.45, function()
				if inMatch and not keeperBustedHold then playKeeperAnim("smug", 0.14) end
			end)
		end
		playDrinkAnimation(fx.actor, fx.slot, fx.potency or 1, fx.isSpiritum)
		local tag = fx.halved and ("+" .. tostring(fx.potency) .. " (WARD HALVED!)") or ("+" .. tostring(fx.potency) .. " SPIRIT OVERLOAD")
		showToast((fx.actor == "player" and "YOU SIPPED: " or "THE KEEPER SIPPED: ") .. tag,
			fx.isSpiritum and Color3.fromRGB(255, 42, 104) or (fx.potency >= 4 and C.RED or C.AMBER), 1.6)
	elseif fx.kind == "card" then
		playSfx(Data.SOUNDS.cardWhoosh, 0.44, 1.1)
		local cd = Data.getCard(fx.cardId)
		local col = cd and cd.color or C.AMBER
		if fx.actor == "player" then
			playCardFlickAnimation(cd, fx.slot)
		else
			playKeeperAnim("talk", 0.14)
		end
		-- Anchor self-card VFX cleanly on the ritual mat (never blowing up right in front of the camera lens!)
		local keeperMatPos = glassHomeCF[2] and (glassHomeCF[2].Position + Vector3.new(0, 0.28, -1.05))
			or (keeperBaseCF and (keeperBaseCF.Position + Vector3.new(0, 1.2, 0.9)))
		local playerMatPos = glassHomeCF[2] and (glassHomeCF[2].Position + Vector3.new(0, 0.12, 0.86))
			or (boothCamCF and (boothCamCF * CFrame.new(0, -0.65, -3.4)).Position)

		if fx.cardId == "IcePick" then
			playSfx(Data.SOUNDS.clink, 0.50, 1.42)
			playSfx(Data.SOUNDS.chime, 0.36, 1.38)
			local burstP = (fx.actor == "player") and playerMatPos or keeperMatPos
			if burstP then
				spawnBlenderVFX("PR_VFX_FrostLotus", CFrame.new(burstP), Color3.fromRGB(86, 244, 212), 0.20, 0.56, 1.00, 2.8, 0.18)
				spawnParticleBurst(burstP + Vector3.new(0, 0.2, 0), Color3.fromRGB(132, 255, 232), 24, 1.1, 3.2, 0.22, 0.55, 1.05, 105, 0.6)
			end
			showToast((fx.actor == "player" and "FROST PRISM: " or "KEEPER USED FROST PRISM: ") .. "-3 SPIRIT OVERLOAD!", col, 1.8)
		elseif fx.cardId == "SacredSalt" then
			playSfx(Data.SOUNDS.chime, 0.46, 1.28)
			local wardP = (fx.actor == "player") and playerMatPos or keeperMatPos
			if wardP then
				spawnBlenderVFX("PR_VFX_SaltWard", CFrame.new(wardP), Color3.fromRGB(98, 246, 174), 0.22, 0.60, 1.10, 2.4, 0.20)
				spawnParticleBurst(wardP + Vector3.new(0, 0.2, 0), Color3.fromRGB(118, 255, 186), 22, 1.0, 3.0, 0.20, 0.55, 1.05, 100, 1.5)
			end
			showToast((fx.actor == "player" and "SACRED WARD: " or "KEEPER RAISED SACRED WARD: ") .. "NEXT ELIXIR HALVED!", col, 1.8)
		elseif fx.cardId == "SpiritSight" and fx.slot and glassHomeCF[fx.slot] then
			if fx.actor == "player" then playKeeperAnim("suspicious", 0.14) end
			playSfx(Data.SOUNDS.chime, 0.48, 1.22)
			local eyePos = glassHomeCF[fx.slot].Position + Vector3.new(0, 0.92, 0)
			-- Face PR_VFX_SpiritEye squarely toward the player's camera with zero edge-on spin!
			local eyeCF = boothCamCF and CFrame.lookAt(eyePos, boothCamCF.Position) or CFrame.new(eyePos)
			spawnBlenderVFX("PR_VFX_SpiritEye", eyeCF, Color3.fromRGB(255, 212, 88), 0.22, 0.62, 1.25, 0, 0.14)
			spawnBlenderVFX("PR_VFX_LiquidVortex", glassHomeCF[fx.slot], col, 0.22, 0.62, 0.90, 5.5)
			spawnParticleBurst(eyePos, Color3.fromRGB(255, 224, 108), 20, 1.0, 2.8, 0.20, 0.5, 0.95, 90, -1.6)
			showToast(("SPIRIT SIGHT: CUP %d IS POTENCY %d!"):format(fx.slot, fx.potency or 0), col, 2.0)
		elseif fx.cardId == "SleightSwap" and fx.slot and fx.slotB then
			if fx.actor == "player" then playKeeperAnim("suspicious", 0.14) end
			animateGlassSwap(fx.slot, fx.slotB)
			showToast(("SLEIGHT OF HAND: SWAPPED CUPS %d ↔ %d!"):format(fx.slot, fx.slotB), col, 1.8)
		elseif fx.cardId == "DoublePour" and fx.slot and glassHomeCF[fx.slot] then
			if fx.actor == "player" then playKeeperAnim("suspicious", 0.14) end
			playSfx(Data.SOUNDS.rulePulse, 0.50, 1.25)
			shakeMag = math.max(shakeMag, 0.14)
			spawnBlenderVFX("PR_VFX_DoubleSpire", glassHomeCF[fx.slot], Color3.fromRGB(255, 92, 76), 0.24, 0.72, 1.05, 7.0, 0.16)
			spawnParticleBurst(glassHomeCF[fx.slot].Position + Vector3.new(0, 0.38, 0), Color3.fromRGB(255, 118, 72), 22, 1.3, 3.6, 0.22, 0.5, 0.95, 80, 2.0)
			showToast(("DOUBLE POUR: CUP %d POTENCY DOUBLED (2×)!"):format(fx.slot), Color3.fromRGB(255, 92, 76), 2.0)
		elseif fx.cardId == "KeepersToast" and fx.slot and fx.forcedDrink then
			playSfx(Data.SOUNDS.chime, 0.44, 1.15)
			if glassHomeCF[fx.slot] then
				spawnBlenderVFX("PR_VFX_SakuraOffering", glassHomeCF[fx.slot] * CFrame.new(0, 0.15, 0), Color3.fromRGB(255, 118, 214), 0.24, 0.72, 1.10, 4.8, 0.45)
				spawnParticleBurst(glassHomeCF[fx.slot].Position + Vector3.new(0, 0.45, 0), Color3.fromRGB(255, 138, 224), 24, 1.2, 3.4, 0.22, 0.55, 1.15, 95, 1.6)
			end
			showToast(("KEEPER'S OFFERING! FORCED CUP %d (+%d)!"):format(fx.slot, fx.forcedDrink.potency), col, 2.0)
			playKeeperAnim("shock", 0.08)
			task.delay(0.45, function()
				if inMatch and not keeperBustedHold then playKeeperAnim("drink", 0.12) end
			end)
			playDrinkAnimation("keeper", fx.slot, fx.forcedDrink.potency, fx.forcedDrink.isSpiritum)
		end
	elseif fx.kind == "ruleOffer" then
		animateBellRing()
		playKeeperAnim("gavel", 0.10)
		task.delay(0.18, animateGavelSlam)
		playSfx(Data.SOUNDS.rulePulse, 0.55, 0.92)
		if glassHomeCF[2] then
			spawnBlenderVFX("PR_VFX_GavelShockwave", glassHomeCF[2] * CFrame.new(0, 0.04, 0), Color3.fromRGB(255, 68, 138), 0.30, 1.75, 0.85, 2.0)
		end
		local rDef = Data.RULE_CHANGES[fx.ruleId]
		if rDef then
			ruleTitleL.Text = rDef.title
			ruleRibbon.BackgroundColor3 = rDef.accent
			ruleDescL.Text = rDef.desc
			ruleDescL.TextColor3 = rDef.accent
			ruleBonusL.Text = ("ACCEPT BONUS: +%s%s ON WIN   ·   REFUSE OFFERING: %s%s"):format(SYM, fmtYen(rDef.winBonusYen), SYM, fmtYen(rDef.refuseYen))
			local yen = tonumber(player:GetAttribute("Yen")) or 0
			local canRefuse = yen >= (rDef.refuseYen or 500)
			ruleRefuseBtn.Text = ("REFUSE  (%s%s)"):format(SYM, fmtYen(rDef.refuseYen))
			ruleRefuseBtn.TextColor3 = canRefuse and Color3.fromRGB(255, 124, 124) or C.DIM
			ruleOverlay.Visible = true
		end
	elseif fx.kind == "ruleResult" then
		ruleOverlay.Visible = false
		if fx.accepted then
			animateBellRing()
			playKeeperAnim("gavel", 0.10)
			task.delay(0.16, animateGavelSlam)
			fovPunch = math.max(fovPunch, 3.2)
			if spiritumModel and fx.ruleId == "Spiritum" then
				spawnBlenderVFX("PR_VFX_SpiritumFlame", spiritumModel:GetPivot(), Color3.fromRGB(255, 34, 112), 0.5, 1.8, 1.35, 6.0, 0.22)
				spawnParticleBurst(spiritumModel:GetPivot().Position + Vector3.new(0, 0.5, 0), Color3.fromRGB(255, 42, 118), 28, 1.6, 4.4, 0.26, 0.55, 1.1, 100, 2.0)
			elseif glassHomeCF[2] then
				spawnBlenderVFX("PR_VFX_GavelShockwave", glassHomeCF[2], Color3.fromRGB(255, 168, 72), 0.4, 1.9, 0.9, 3.5)
			end
			showToast("NEW RULE ACTIVE: " .. (Data.RULE_CHANGES[fx.ruleId] and Data.RULE_CHANGES[fx.ruleId].badge or ""), Color3.fromRGB(255, 68, 138), 2.2)
		else
			showToast(("RULE REFUSED (-%s%s)"):format(SYM, fmtYen(fx.paid or 0)), C.SOFT, 1.8)
		end
	elseif fx.kind == "pactToast" then
		EXT.setCamBeat(-6, CFrame.new(0, -0.02, -0.55))
		playKeeperAnim("smug", 0.14)
		animateBellRing()
		playSfx(Data.SOUNDS.clink, 0.62, 1.15)
		playSfx(Data.SOUNDS.chime, 0.55, 1.05)
		for i = 1, 3 do
			if glassHomeCF[i] then
				spawnBlenderVFX("PR_VFX_SakuraOffering", glassHomeCF[i] * CFrame.new(0, 0.2, 0), Color3.fromRGB(108, 224, 255), 0.24, 0.85, 1.35, 3.6, 0.5)
				spawnParticleBurst(glassHomeCF[i].Position + Vector3.new(0, 0.45, 0), Color3.fromRGB(255, 224, 128), 20, 1.2, 3.4, 0.22, 0.65, 1.25, 110, 1.8)
			end
		end
		showToast("\u{4E7E}\u{676F}  MIDNIGHT PACT — RAISING CUPS IN TRUCE!", Color3.fromRGB(108, 224, 255), 2.4)
	elseif fx.kind == "gameover" then
		ruleOverlay.Visible = false
		if EXT.pactBtn then EXT.pactBtn.Visible = false end
		EXT.stopHeartbeat()

		local ed = fx.ending or {}
		local edCol = type(ed.color) == "table" and Color3.new(ed.color[1], ed.color[2], ed.color[3]) or (fx.playerWon and C.AMBER or C.RED)
		local edId = ed.id or (fx.playerWon and "victor" or "overload")

		EXT.setEndingCam(ed.camPreset or edId)
		if edId ~= "secret_pact" then animateGavelSlam() end

		local endAnim = ed.keeperAnim or (fx.playerWon and "bust" or "dance")
		playKeeperAnim(endAnim, 0.18, endAnim == "bust")

		if edId == "overload" then
			playSfx(Data.SOUNDS.endingCursed, 0.72, 1.0, 6.5)
		elseif edId == "true_spiritum" or edId == "secret_pact" or edId == "flawless" or edId == "trickster" then
			playSfx(Data.SOUNDS.endingTrue, 0.74, 1.0, 7.0)
		else
			playSfx(Data.SOUNDS.endingTrue, 0.52, 1.05, 6.5)
		end

		if EXT.endStampL then
			EXT.endStampL.Text = ("%s  \u{00B7}  \u{3010}%s\u{3011}"):format(tostring(ed.numeral or "ENDING"), tostring(ed.jp or ""))
			EXT.endStampL.TextColor3 = edCol
			EXT.endStampStroke.Color = edCol
		end
		endHeaderL.Text = tostring(ed.title or (fx.playerWon and "VICTORY" or "SPIRIT OVERLOAD"))
		endHeaderL.TextColor3 = edCol
		endStroke.Color = edCol
		if EXT.endNewBadge then
			local uCnt = fx.unlockedCount or 1
			local uTot = fx.totalEndings or 6
			if fx.isNewEnding then
				EXT.endNewBadge.Text = ("\u{2605} NEW ENDING UNLOCKED!  (+%s%s & +%d XP)  \u{00B7}  GALLERY: %d / %d"):format(SYM, fmtYen(fx.endingBonusYen or 0), fx.endingBonusXP or 0, uCnt, uTot)
				EXT.endNewBadge.TextColor3 = Color3.fromRGB(255, 224, 92)
			else
				EXT.endNewBadge.Text = ("%s  \u{00B7}  ENDINGS GALLERY: %d / %d"):format(tostring(ed.tag or "ENDING"), uCnt, uTot)
				EXT.endNewBadge.TextColor3 = C.SOFT
			end
		end
		endReasonL.Text = fx.reason or ""
		endQuoteL.Text = '"' .. (ed.quote or (state and state.dialogue) or "") .. '"'
		if EXT.endEpilogueL then EXT.endEpilogueL.Text = tostring(ed.epilogue or "") end
		if fx.unlockedEndings then EXT.refreshGallery(fx.unlockedEndings, fx.unlockedCount, fx.totalEndings) end

		if fx.playerWon then
			local g = fx.gacha
			if g and g.ok and g.winner then
				local w = g.winner
				local rc = w.rarityColor and Color3.new(w.rarityColor[1], w.rarityColor[2], w.rarityColor[3]) or C.AMBER
				gachaBox.Visible = true
				gachaCaseL.Text = "UNSEALING " .. tostring(g.caseName or "RELIQUARY CASE") .. "..."
				gachaRarityL.Text = "ROLLING..."
				gachaRarityL.TextColor3 = C.SOFT
				gachaItemL.Text = "???"
				gachaMetaL.Text = ""
				gachaBonusL.Text = ("+ %s%s YEN   ·   + %d XP   ·   WIN STREAK: %d"):format(SYM, fmtYen(fx.yenReward or 0), fx.xpReward or 0, fx.streak or 1)
				endOverlay.Visible = true
				task.spawn(function()
					local previewNames = { "Night Ops", "Kitsune Azure", "Blood Mist", "Raijin", "Sakura Brass", "Oni Shogun" }
					for step = 1, 9 do
						if not endOverlay.Visible then return end
						gachaItemL.Text = previewNames[(step % #previewNames) + 1]
						playSfx(Data.SOUNDS.hover, 0.25, 0.9 + step * 0.06)
						task.wait(0.06 + step * 0.018)
					end
					if not endOverlay.Visible then return end
					gachaStroke.Color = rc
					gachaTopBar.BackgroundColor3 = rc
					gachaCaseL.Text = tostring(g.caseName or "RELIQUARY CASE") .. "  ·  UNSEALED!"
					gachaRarityL.Text = tostring(w.rarityShort or w.rarity)
					gachaRarityL.TextColor3 = rc
					gachaItemL.Text = tostring(w.name or w.skinId)
					gachaItemL.TextColor3 = C.BONE
					local statusTag = g.isNew and "★ NEW UNLOCK ADDED TO YOUR ARMORY!"
						or (g.storedAsScroll and ("DUPLICATE STORED AS TRADABLE SPELL SCROLL (×" .. tostring(g.stackCount or 1) .. ")")
						or ("ADDED TO STACK (×" .. tostring(g.stackCount or 1) .. ") · SALVAGEABLE IN ARMORY"))
					gachaMetaL.Text = ("%s   ·   PITY %d/%d"):format(statusTag, g.pity or 0, g.pityLimit or 20)
					gachaMetaL.TextColor3 = rc
					local isHigh = (w.rarity == "Covert" or w.rarity == "Mythic" or w.rarity == "Unknown")
					playSfx(isHigh and Data.SOUNDS.celestial or Data.SOUNDS.chime, isHigh and 0.7 or 0.55, 1.0)
					if glassHomeCF[2] then
						local starCF = glassHomeCF[2] * CFrame.new(0, 1.1, -0.4)
						spawnBlenderVFX("PR_VFX_ReliquaryStarburst", starCF, rc, 0.30, isHigh and 2.35 or 1.75, 1.65, 2.8, 0.35)
						spawnParticleBurst(starCF.Position, rc, isHigh and 48 or 28, 2.2, 6.2, 0.30, 0.85, 1.6, 130, 1.8)
					end
				end)
			else
				gachaBox.Visible = true
				gachaStroke.Color = edCol
				gachaTopBar.BackgroundColor3 = edCol
				gachaCaseL.Text = "VICTORY PAYOUT"
				gachaRarityL.Text = tostring(ed.tag or "SHRINE OFFERING")
				gachaRarityL.TextColor3 = edCol
				gachaItemL.Text = SYM .. " " .. fmtYen(fx.yenReward or 0)
				gachaMetaL.Text = fx.gachaCooldownMsg or "Bonus Yen & XP added!"
				gachaMetaL.TextColor3 = C.SOFT
				gachaBonusL.Text = ("+ %d XP   ·   WINS %d  ·  STREAK %d"):format(fx.xpReward or 0, fx.wins or 1, fx.streak or 1)
				if glassHomeCF[2] then
					spawnBlenderVFX("PR_VFX_ReliquaryStarburst", glassHomeCF[2] * CFrame.new(0, 1.0, -0.3), edCol, 0.3, 1.5, 1.3, 2.4, 0.25)
				end
				endOverlay.Visible = true
			end
		else
			gachaBox.Visible = true
			gachaStroke.Color = edCol
			gachaTopBar.BackgroundColor3 = edCol
			gachaCaseL.Text = "SHIMOKAWA SANCTUARY"
			gachaRarityL.Text = "THE KEEPER WINS"
			gachaRarityL.TextColor3 = edCol
			gachaItemL.Text = fx.isNewEnding and ("+" .. SYM .. fmtYen(fx.endingBonusYen or 500) .. " PITY TEA BONUS") or "NO RELIQUARY THIS ROUND"
			gachaMetaL.Text = "Use Frost Prism, Spirit Sight & Keeper's Offering — or reach 70%+ both for a Midnight Pact!"
			gachaMetaL.TextColor3 = C.SOFT
			gachaBonusL.Text = ("RECORD: %dW – %dL"):format(fx.wins or 0, fx.losses or 0)
			endOverlay.Visible = true
		end
	end
end

---------------------------------------------------------------------------
-- Glass Click Action (Strictly 1 Drink Per Turn — Instant Client Lock!)
---------------------------------------------------------------------------
local function lockClientAction(statusLabel)
	localActionLock = true
	localLockToken += 1
	local tok = localLockToken
	if statusLabel then
		takeShotBtn.Text = statusLabel
		takeShotBtn.TextColor3 = C.SOFT
		takeShotStroke.Color = C.DIM
	end
	task.delay(2.5, function()
		if localLockToken == tok then
			localActionLock = false
		end
	end)
end

local function onSlotClicked(slot)
	if not state or state.phase ~= "player_turn" or state.busy or localActionLock then return end
	local g = state.glasses[slot]
	if not g or g.drunk then return end

	if selectedCardIdx then
		local idx = selectedCardIdx
		clearCardSelection()
		rebuildCardHand()
		lockClientAction("PLAYING TALISMAN...")
		event:FireServer("playCard", idx, slot)
	else
		lockClientAction("TAKING A SIP...")
		updateTableVisuals()
		event:FireServer("drink", slot)
	end
end

for i = 1, 3 do
	slotBtns[i].btn.Activated:Connect(function() onSlotClicked(i) end)
end
takeShotBtn.Activated:Connect(function()
	if not state or state.phase ~= "player_turn" or state.busy or localActionLock then return end
	if hoveredSlot >= 1 and hoveredSlot <= 3 and state.glasses[hoveredSlot] and not state.glasses[hoveredSlot].drunk then
		onSlotClicked(hoveredSlot)
		return
	end
	for i = 1, 3 do
		if state.glasses[i] and not state.glasses[i].drunk then
			onSlotClicked(i)
			return
		end
	end
end)

---------------------------------------------------------------------------
-- Private Shrine Parlor Booth Lifecycle (Spawn & Destroy)
---------------------------------------------------------------------------
local function destroyBooth()
	pcall(function() RunService:UnbindFromRenderStep(RENDER_BIND_NAME) end)
	if renderConn then renderConn:Disconnect(); renderConn = nil end
	if heartbeatConn then heartbeatConn:Disconnect(); heartbeatConn = nil end
	lastBoothCamCF = nil
	lastBoothFov = 56
	rayHoveredSlot = 0
	keeperBustedHold = false
	keeperMoodState = "calm"
	swapAnimBusy = false
	handAnimOverride = false
	localActionLock = false
	boothPlayerAlpha = 0
	boothPlayerWantVis = false
	table.clear(animatingSlots)
	table.clear(boothPlayerArmParts)
	fovPunch = 0
	for _, tr in pairs(keeperTracks) do pcall(function() tr:AdjustSpeed(1); tr:Stop() end) end
	table.clear(keeperTracks)
	for _, tr in pairs(boothPlayerTracks) do pcall(function() tr:AdjustSpeed(1); tr:Stop() end) end
	table.clear(boothPlayerTracks)
	for _, rec in pairs(glassBillboards) do
		if rec and rec.holder and rec.holder.Parent then rec.holder:Destroy() end
	end
	for i = 1, 3 do clearCupAura(i) end
	if boothModel and boothModel.Parent then boothModel:Destroy() end
	boothModel = nil
	keeperModel = nil
	boothPlayerModel = nil
	boothPlayerActiveCF = nil
	boothPlayerIdleCF = nil
	boothPlayerTargetCF = nil
	table.clear(glassModels)
	table.clear(glassHomeCF)
	table.clear(glassBillboards)
	table.clear(coasterRings)
	table.clear(glassHitboxes)
	table.clear(cupLights)
	table.clear(cupEmitters)
	table.clear(EXT.cupSteam)
	table.clear(cupAuras)
	table.clear(parlorAccentLights)
	EXT.setCamBeat(0, CFrame.new())
	EXT.camFovCur = 0
	EXT.camOffCur = CFrame.new()
	EXT.stopHeartbeat()
	scoreGui = nil

	if spiritCC and spiritCC.Parent then spiritCC:Destroy() end
	spiritCC = nil
	for bl, prev in pairs(savedBlooms) do
		if bl and bl.Parent then
			bl.Intensity = prev.intensity
			bl.Threshold = prev.threshold
		end
	end
	table.clear(savedBlooms)
	if savedCamType then
		camera.CameraType = savedCamType
		camera.FieldOfView = savedCamFov or 70
		savedCamType = nil
	end
	if savedFogEnd then
		Lighting.FogEnd = savedFogEnd
		Lighting.FogColor = savedFogColor
		savedFogEnd = nil
	end
end

local function resolveKeeperTemplate()
	local customF = prAssets:FindFirstChild("CustomKeepers")
	local custom = customF and customF:FindFirstChild(tostring(player.UserId))
	if custom and custom:IsA("Model") then
		return custom, tostring(custom:GetAttribute("KeeperDisplayName") or activeKeeperName or Data.DEFAULT_KEEPER_NAME)
	end
	return prAssets:FindFirstChild("KeeperTemplate"), Data.DEFAULT_KEEPER_NAME or "The Keeper"
end

local function spawnBoothKeeper(withSwapFx)
	if not boothModel then return end
	local kAnchor = boothModel:FindFirstChild("KeeperAnchor")
	if not kAnchor then return end

	for _, tr in pairs(keeperTracks) do pcall(function() tr:AdjustSpeed(1); tr:Stop() end) end
	table.clear(keeperTracks)
	if keeperModel and keeperModel.Parent then keeperModel:Destroy() end
	keeperModel = nil

	local kTpl, kName = resolveKeeperTemplate()
	activeKeeperName = kName or Data.DEFAULT_KEEPER_NAME or "The Keeper"
	dlgNameL.Text = activeKeeperName:upper()
	if scoreGui then
		local bg = scoreGui:FindFirstChildOfClass("Frame")
		local lk = bg and (bg:FindFirstChild("LabelKeeper") or bg:FindFirstChild("HdrKeeper"))
		if lk and lk:IsA("TextLabel") then lk.Text = activeKeeperName:upper():sub(1, 10) end
	end

	if not kTpl then return end
	keeperModel = kTpl:Clone()
	keeperModel.Name = "LiveBoothKeeper"
	for _, d in ipairs(keeperModel:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = (d.Name == "HumanoidRootPart")
			d.CanCollide = false
		end
	end
	keeperModel.Parent = boothModel
	keeperBaseCF = kAnchor.CFrame
	solveModernR15(keeperModel, keeperBaseCF)

	local hum = keeperModel:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)
		local isR6 = (hum.RigType == Enum.HumanoidRigType.R6)
		local rigName = isR6 and "R6" or "R15"
		local bank = Data.KEEPER_ANIMS and Data.KEEPER_ANIMS[rigName] or {}
		local clips = Data.ANIM_CLIP_NAMES or {}
		local idleId = bank.idle or (isR6 and (LocalAnimations and LocalAnimations.get("Player/Idle", "R6") or "rbxassetid://180435571") or "rbxassetid://507766388")
		local talkId = bank.talk or (isR6 and (LocalAnimations and LocalAnimations.get("Player/Talk Gesture", "R6") or nil) or "rbxassetid://507770239")

		keeperTracks.idle  = loadRigTrack(animator, idleId,     rigName, clips.idle,  true,  Enum.AnimationPriority.Idle)
		keeperTracks.tipsy = loadRigTrack(animator, bank.tipsy, rigName, clips.tipsy, true,  Enum.AnimationPriority.Movement)
		keeperTracks.talk  = loadRigTrack(animator, talkId,     rigName, clips.talk,  false, Enum.AnimationPriority.Action)
		keeperTracks.pour  = loadRigTrack(animator, bank.pour,  rigName, clips.pour,  false, Enum.AnimationPriority.Action2)
		keeperTracks.drink = loadRigTrack(animator, bank.drink, rigName, clips.drink, false, Enum.AnimationPriority.Action3)
		keeperTracks.dance      = loadRigTrack(animator, bank.dance,      rigName, clips.dance,      true,  Enum.AnimationPriority.Action3)
		keeperTracks.bust       = loadRigTrack(animator, bank.bust,       rigName, clips.bust,       false, Enum.AnimationPriority.Action4)
		keeperTracks.nervous    = loadRigTrack(animator, bank.nervous,    rigName, clips.nervous,    true,  Enum.AnimationPriority.Movement)
		keeperTracks.suspicious = loadRigTrack(animator, bank.suspicious, rigName, clips.suspicious, false, Enum.AnimationPriority.Action2)
		keeperTracks.shock      = loadRigTrack(animator, bank.shock,      rigName, clips.shock,      false, Enum.AnimationPriority.Action2)
		keeperTracks.smug       = loadRigTrack(animator, bank.smug,       rigName, clips.smug,       false, Enum.AnimationPriority.Action2)
		keeperTracks.gavel      = loadRigTrack(animator, bank.gavel,      rigName, clips.gavel,      false, Enum.AnimationPriority.Action3)
		keeperBustedHold = false
		EXT.neckMotor = nil
		EXT.neckBaseC0 = nil
		EXT.neckIsR6 = isR6
		local headPart = keeperModel:FindFirstChild("Head")
		local torsoPart = keeperModel:FindFirstChild("Torso")
		local nk = (headPart and headPart:FindFirstChild("Neck")) or (torsoPart and torsoPart:FindFirstChild("Neck"))
		if nk and nk:IsA("Motor6D") then
			EXT.neckMotor = nk
			EXT.neckBaseC0 = nk.C0
		end
		if keeperTracks.idle then keeperTracks.idle:Play(0.2) end
		if keeperMoodState and keeperMoodState ~= "calm" then
			updateKeeperMoodAnim(keeperMoodState)
		end
	end

	if withSwapFx and keeperBaseCF then
		playSfx(Data.SOUNDS.chime, 0.45, 1.18)
		spawnParticleBurst(keeperBaseCF.Position + Vector3.new(0, 1.4, 0.2), Color3.fromRGB(255, 212, 128), 24, 1.4, 3.8, 0.22, 0.55, 1.1, 110, 1.2)
	end
end

local function spawnBooth()
	destroyBooth()
	local tpl = prAssets:FindFirstChild("ParlorBoothTemplate")
	if not tpl then warn("[PotionRouletteClient] Missing ParlorBoothTemplate") return end

	boothModel = tpl:Clone()
	boothModel.Name = "_LocalPotionBooth"
	boothModel.Parent = workspace

	local camAnchor = boothModel:FindFirstChild("CameraAnchor")
	boothCamCF = camAnchor and camAnchor.CFrame or CFrame.lookAt(Vector3.new(-48, -134.75, 284.75), Vector3.new(-48, -135.55, 278.2))

	-- Spawn live swappable Shrine Keeper (supports per-player /setnpc custom models, R6 & R15 automatically!)
	spawnBoothKeeper(false)

	-- Spawn Live First-Person Clone of Player's OWN Roblox Avatar (R15 or Classic R6 — NO skull/detached hand!)
	local liveChar = player.Character
	if liveChar then
		local prevArch = liveChar.Archivable
		liveChar.Archivable = true
		local okC, pcl = pcall(function() return liveChar:Clone() end)
		liveChar.Archivable = prevArch
		if okC and pcl then
			pcl.Name = "LiveBoothPlayer"
			for _, d in ipairs(pcl:GetDescendants()) do
				if d:IsA("BaseScript") or d:IsA("Tool") or d:IsA("ProximityPrompt") or d:IsA("BillboardGui") or d:IsA("Sound") or d:IsA("TouchTransmitter") then
					d:Destroy()
				elseif d:IsA("BasePart") then
					d.Anchored = (d.Name == "HumanoidRootPart")
					d.CanCollide = false
					d.CanQuery = false
					d.Massless = true
				end
			end
			-- First-person viewmodel visibility: keep ONLY the player's actual Roblox Right Arm & Hand!
			local RIGHT_ARM_PARTS = {
				RightUpperArm = true, RightLowerArm = true, RightHand = true,
				["Right Arm"] = true,
			}
			for _, acc in ipairs(pcl:GetChildren()) do
				if acc:IsA("Accessory") then
					local isRightArmAcc = false
					if not acc:FindFirstChildWhichIsA("WrapLayer", true) then
						for _, w in ipairs(acc:GetDescendants()) do
							if (w:IsA("Weld") or w:IsA("WeldConstraint")) then
								local p0n = w.Part0 and w.Part0.Name or ""
								local p1n = w.Part1 and w.Part1.Name or ""
								if RIGHT_ARM_PARTS[p0n] or RIGHT_ARM_PARTS[p1n] then
									isRightArmAcc = true; break
								end
							end
						end
					end
					if not isRightArmAcc then acc:Destroy() end
				end
			end
			table.clear(boothPlayerArmParts)
			for _, d in ipairs(pcl:GetDescendants()) do
				if d:IsA("BasePart") then
					local keepVisible = RIGHT_ARM_PARTS[d.Name] or (d.Parent and d.Parent:IsA("Accessory"))
					if keepVisible then
						-- Start completely faded out at idle (zero black corner peek!), smoothly revealed during drink/card!
						d.LocalTransparencyModifier = 1
						table.insert(boothPlayerArmParts, d)
					else
						d.Transparency = 1
						d.LocalTransparencyModifier = 1
					end
				elseif d:IsA("Decal") then
					d.Transparency = 1
				end
			end
			boothPlayerAlpha = 0
			boothPlayerWantVis = false

			local flatLook = Vector3.new(boothCamCF.LookVector.X, 0, boothCamCF.LookVector.Z)
			if flatLook.Magnitude < 0.01 then flatLook = Vector3.new(0, 0, -1) end
			flatLook = flatLook.Unit
			local rightVec = flatLook:Cross(Vector3.new(0, 1, 0)).Unit
			local activePos = boothCamCF.Position - Vector3.new(0, 1.88, 0) + flatLook * 1.72 + rightVec * 0.24
			boothPlayerActiveCF = CFrame.lookAt(activePos, activePos + flatLook)
			boothPlayerIdleCF   = boothPlayerActiveCF * CFrame.new(0.32, -0.95, 0.42)
			boothPlayerTargetCF = boothPlayerIdleCF

			pcl.Parent = boothModel
			pcall(function() pcl:ScaleTo(0.66) end)
			solveModernR15(pcl, boothPlayerIdleCF)
			boothPlayerModel = pcl

			local pHum = pcl:FindFirstChildOfClass("Humanoid")
			if pHum then
				pHum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
				local pAnim = pHum:FindFirstChildOfClass("Animator") or Instance.new("Animator", pHum)
				boothPlayerIsR6 = (pHum.RigType == Enum.HumanoidRigType.R6)
				local pRig = boothPlayerIsR6 and "R6" or "R15"
				local pBank = Data.PLAYER_ANIMS and Data.PLAYER_ANIMS[pRig] or {}
				local clips = Data.ANIM_CLIP_NAMES or {}
				local pIdleId = LocalAnimations and LocalAnimations.get("Player/Idle", pRig) or (boothPlayerIsR6 and "rbxassetid://180435571" or "rbxassetid://507766388")
				local pCardId = LocalAnimations and LocalAnimations.get("Player/Pickup", pRig) or pBank.drink

				boothPlayerTracks.idle  = loadRigTrack(pAnim, pIdleId,     pRig, nil,               true,  Enum.AnimationPriority.Idle)
				boothPlayerTracks.drink = loadRigTrack(pAnim, pBank.drink, pRig, clips.playerDrink, false, Enum.AnimationPriority.Action3)
				boothPlayerTracks.card  = loadRigTrack(pAnim, pCardId,     pRig, nil,               false, Enum.AnimationPriority.Action2)
				if boothPlayerTracks.idle then boothPlayerTracks.idle:Play(0.15) end
			end
		end
	end

	-- Collect ambient parlor lights for mood-reactive color shifts + spawn subtle floating shrine dust motes!
	for _, d in ipairs(boothModel:GetDescendants()) do
		if d:IsA("PointLight") or d:IsA("SpotLight") then
			table.insert(parlorAccentLights, { light = d, baseColor = d.Color, baseBright = d.Brightness })
		end
	end
	local dustPart = Instance.new("Part")
	dustPart.Name = "_ParlorAmbientMotes"
	dustPart.Anchored = true; dustPart.CanCollide = false; dustPart.CanQuery = false; dustPart.Transparency = 1
	dustPart.Size = Vector3.new(6.5, 3.2, 4.5)
	dustPart.CFrame = boothCamCF * CFrame.new(0, 0.2, -4.4)
	dustPart.Parent = boothModel
	local dustPE = Instance.new("ParticleEmitter")
	dustPE.Texture = SPARKLE_TEX
	dustPE.Color = ColorSequence.new(Color3.fromRGB(255, 206, 138), Color3.fromRGB(246, 128, 224))
	dustPE.LightEmission = 1; dustPE.LightInfluence = 0; dustPE.Brightness = 1.6
	dustPE.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.4, 0.08), NumberSequenceKeypoint.new(1, 0) })
	dustPE.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 0.45), NumberSequenceKeypoint.new(1, 1) })
	dustPE.Lifetime = NumberRange.new(3.2, 5.5)
	dustPE.Speed = NumberRange.new(0.12, 0.35)
	dustPE.SpreadAngle = Vector2.new(180, 180)
	dustPE.Acceleration = Vector3.new(0, 0.14, 0)
	dustPE.Rate = 9
	dustPE.Parent = dustPart

	-- Hook up 3 glasses, per-cup dynamic PointLights + fizzy bubble ParticleEmitters, hitboxes, labels & coaster rings
	local gFolder = boothModel:FindFirstChild("Glasses")
	for i = 1, 3 do
		local gm = gFolder and gFolder:FindFirstChild("Glass_" .. i)
		local cr = gFolder and gFolder:FindFirstChild("CoasterRing_" .. i)
		glassModels[i] = gm
		coasterRings[i] = cr
		if gm then
			glassHomeCF[i] = gm:GetPivot()
			local corePart = gm:FindFirstChild("PR_LiquidCore_mesh", true) or gm:FindFirstChildWhichIsA("BasePart", true)
			if corePart then
				local cl = Instance.new("PointLight")
				cl.Name = "ElixirLight"
				cl.Color = Color3.fromRGB(252, 128, 198)
				cl.Brightness = 1.35
				cl.Range = 3.8
				cl.Parent = corePart
				cupLights[i] = cl

				local pe = Instance.new("ParticleEmitter")
				pe.Name = "ElixirBubbles"
				pe.Texture = SPARKLE_TEX
				pe.Color = ColorSequence.new(Color3.fromRGB(252, 128, 198), Color3.fromRGB(255, 232, 246))
				pe.LightEmission = 1; pe.LightInfluence = 0; pe.Brightness = 1.8
				pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.04), NumberSequenceKeypoint.new(0.45, 0.085), NumberSequenceKeypoint.new(1, 0) })
				pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(0.7, 0.35), NumberSequenceKeypoint.new(1, 1) })
				pe.Lifetime = NumberRange.new(0.65, 1.25)
				pe.Speed = NumberRange.new(0.35, 0.85)
				pe.EmissionDirection = Enum.NormalId.Top
				pe.SpreadAngle = Vector2.new(26, 26)
				pe.Acceleration = Vector3.new(0, 0.45, 0)
				pe.Rate = 6
				pe.Parent = corePart
				cupEmitters[i] = pe

				-- Delicate translucent elixir vapor/steam wisp rising softly from each filled cup (Zero Neon!)
				local stEm = Instance.new("ParticleEmitter")
				stEm.Texture = "rbxasset://textures/particles/smoke_main.dds"
				stEm.Color = ColorSequence.new(Color3.fromRGB(255, 232, 246), Color3.fromRGB(255, 255, 255))
				stEm.LightEmission = 0.25
				stEm.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.14), NumberSequenceKeypoint.new(0.6, 0.34), NumberSequenceKeypoint.new(1, 0.55) })
				stEm.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.94), NumberSequenceKeypoint.new(0.35, 0.78), NumberSequenceKeypoint.new(1, 1) })
				stEm.Lifetime = NumberRange.new(1.1, 2.0)
				stEm.Speed = NumberRange.new(0.18, 0.42)
				stEm.EmissionDirection = Enum.NormalId.Top
				stEm.SpreadAngle = Vector2.new(18, 18)
				stEm.Acceleration = Vector3.new(0, 0.18, 0)
				stEm.RotSpeed = NumberRange.new(-35, 35)
				stEm.Rate = 3
				stEm.Parent = corePart
				EXT.cupSteam[i] = stEm
			end
			local bbCF, bbSz = gm:GetBoundingBox()
			local hb = Instance.new("Part")
			hb.Name = "GlassHitbox_" .. i
			hb.Anchored = true; hb.CanCollide = false; hb.CanQuery = true; hb.Transparency = 1
			hb.Size = Vector3.new(1.12, 1.45, 1.12)
			hb.CFrame = CFrame.new(bbCF.Position + Vector3.new(0, 0.12, 0))
			hb:SetAttribute("GlassSlot", i)
			hb.Parent = boothModel
			glassHitboxes[i] = hb

			-- Crisp 2D screen-projected floating potency label above each glass (Active=false so it never eats clicks!)
			local holder = Instance.new("Frame")
			holder.Name = "PotencyTag_" .. i
			holder.AnchorPoint = Vector2.new(0.5, 1)
			holder.Size = UDim2.fromOffset(110, 82)
			holder.BackgroundTransparency = 1
			holder.Active = false
			holder.ZIndex = 2
			holder:SetAttribute("GlassSlot", i)
			holder.Parent = gameGui
			local numL = Instance.new("TextLabel")
			numL.Name = "Num"; numL.BackgroundTransparency = 1; numL.Active = false
			numL.Size = UDim2.new(1, 0, 0.72, 0)
			numL.Font = Enum.Font.Oswald; numL.TextScaled = true
			numL.TextXAlignment = Enum.TextXAlignment.Center
			numL.TextColor3 = Color3.fromRGB(255, 244, 206)
			numL.TextStrokeTransparency = 0.05; numL.TextStrokeColor3 = Color3.fromRGB(16, 10, 18)
			numL.Text = "?"; numL.ZIndex = 2; numL.Parent = holder
			local subL = Instance.new("TextLabel")
			subL.Name = "Sub"; subL.BackgroundTransparency = 1; subL.Active = false
			subL.Position = UDim2.fromScale(0, 0.72); subL.Size = UDim2.new(1, 0, 0.28, 0)
			subL.Font = Enum.Font.GothamBold; subL.TextScaled = true
			subL.TextXAlignment = Enum.TextXAlignment.Center
			subL.TextColor3 = Color3.fromRGB(255, 108, 128)
			subL.TextStrokeTransparency = 0.12; subL.TextStrokeColor3 = Color3.fromRGB(14, 8, 16)
			subL.Text = ""; subL.ZIndex = 2; subL.Parent = holder
			glassBillboards[i] = { holder = holder, numL = numL, subL = subL }
		end
	end

	bellModel = boothModel:FindFirstChild("ShrineBell")
	bellHomeCF = bellModel and bellModel:GetPivot()
	gavelModel = boothModel:FindFirstChild("JudgeGavel")
	gavelHomeCF = gavelModel and gavelModel:GetPivot()
	spiritumModel = boothModel:FindFirstChild("SpiritumBottle")
	curseHaloModel = boothModel:FindFirstChild("KeeperCurseHalo")

	local sb = boothModel:FindFirstChild("Scoreboard")
	if sb then
		local sdp = sb:FindFirstChild("ScoreDisplayPart")
		scoreGui = sdp and sdp:FindFirstChild("ScoreboardGui")
		tubeKeeper = sb:FindFirstChild("PR_TubeKeeper_mesh", true)
		tubePlayer = sb:FindFirstChild("PR_TubePlayer_mesh", true)
		if tubeKeeper then tubeKeeperBaseSz, tubeKeeperBasePos = tubeKeeper.Size, tubeKeeper.Position end
		if tubePlayer then tubePlayerBaseSz, tubePlayerBasePos = tubePlayer.Size, tubePlayer.Position end
	end

	for _, ef in ipairs(Lighting:GetChildren()) do
		if ef:IsA("BloomEffect") then
			savedBlooms[ef] = { intensity = ef.Intensity, threshold = ef.Threshold }
			ef.Intensity = math.min(ef.Intensity, 0.20)
			ef.Threshold = math.max(ef.Threshold, 1.45)
		end
	end

	savedCamType = camera.CameraType
	savedCamFov  = camera.FieldOfView
	savedFogEnd  = Lighting.FogEnd
	savedFogColor = Lighting.FogColor
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 56
	camera.CFrame = boothCamCF
	Lighting.FogEnd = 80
	Lighting.FogColor = Color3.fromRGB(14, 8, 18)

	spiritCC = Instance.new("ColorCorrectionEffect")
	spiritCC.Name = "PR_SpiritFX"
	spiritCC.Parent = Lighting

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Include
	rayParams.FilterDescendantsInstances = glassHitboxes

	lastBoothFov = 56
	lastBoothCamCF = boothCamCF

	-- Guard Heartbeat too so InventoryLogic's Heartbeat FOV sync never shifts camera FOV between frames!
	heartbeatConn = RunService.Heartbeat:Connect(function()
		if inMatch and boothModel and lastBoothCamCF then
			camera.CameraType = Enum.CameraType.Scriptable
			camera.FieldOfView = lastBoothFov
			camera.CFrame = lastBoothCamCF
		end
	end)

	RunService:BindToRenderStep(RENDER_BIND_NAME, Enum.RenderPriority.Last.Value, function(dt)
		if not boothModel or not boothCamCF then return end
		keeperAnimPhase += dt

		local pRatio = state and math.clamp(state.playerTox / math.max(1, state.playerLimit), 0, 1.2) or 0
		local swayX = math.sin(keeperAnimPhase * 1.1) * (0.02 + pRatio * 0.12)
		local swayY = math.cos(keeperAnimPhase * 0.85) * (0.015 + pRatio * 0.07)
		local roll  = math.sin(keeperAnimPhase * 0.95) * math.rad(0.4 + pRatio * 2.8)
		local shX, shY = 0, 0
		if shakeMag > 0.002 then
			shX = (math.random() - 0.5) * shakeMag
			shY = (math.random() - 0.5) * shakeMag
			shakeMag = math.max(0, shakeMag - dt * 0.9)
		end
		if fovPunch > 0.02 then
			fovPunch = math.max(0, fovPunch - dt * 11.0)
		else
			fovPunch = 0
		end
		-- Smooth dynamic camera framing & FOV beats (Rule Offers, High Tension, 6 Endings!)
		local camAlpha = math.min(1, dt * 3.8)
		EXT.camFovCur += (EXT.camFovTarget - EXT.camFovCur) * camAlpha
		EXT.camOffCur = EXT.camOffCur:Lerp(EXT.camOffTarget, camAlpha)

		lastBoothFov = 56 + fovPunch + EXT.camFovCur
		lastBoothCamCF = boothCamCF * EXT.camOffCur * CFrame.new(swayX + shX, swayY + shY, 0) * CFrame.Angles(0, 0, roll)
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = lastBoothFov
		camera.CFrame = lastBoothCamCF

		-- Organic warm Japanese lantern candlelight flicker + Midnight Pact button pulse
		for li, entry in ipairs(parlorAccentLights) do
			if entry.light and entry.light.Parent then
				local flk = 1 + math.sin(keeperAnimPhase * 6.8 + li * 2.1) * 0.048 + math.sin(keeperAnimPhase * 13.4 + li * 1.3) * 0.025
				local moodMult = (keeperMoodState == "unhinged") and 1.32 or ((keeperMoodState == "tipsy") and 1.14 or 1.0)
				entry.light.Brightness = entry.baseBright * moodMult * flk
			end
		end
		if EXT.pactBtn and EXT.pactBtn.Visible and EXT.pactStroke then
			local pulse = 0.5 + 0.5 * math.sin(keeperAnimPhase * 5.2)
			EXT.pactStroke.Transparency = 0.04 + pulse * 0.34
		end

		-- 2. Mouse 3D raycast against the 3 glass hitboxes (clears cleanly when leaving glasses & UI buttons!)
		local mLoc = UIS:GetMouseLocation()
		local ray = camera:ViewportPointToRay(mLoc.X, mLoc.Y)
		local hit = workspace:Raycast(ray.Origin, ray.Direction * 30, rayParams)
		local raySlot = (hit and hit.Instance) and tonumber(hit.Instance:GetAttribute("GlassSlot")) or 0
		rayHoveredSlot = (raySlot >= 1 and raySlot <= 3) and raySlot or 0
		local prevHover = hoveredSlot
		hoveredSlot = (rayHoveredSlot >= 1) and rayHoveredSlot or uiHoveredSlot

		-- 3. Animate Coaster Rings (spin & brighten under hovered glass!)
		local canPick = state and state.phase == "player_turn" and not state.busy and not localActionLock
		if canPick and hoveredSlot ~= prevHover then
			local hovValid = (hoveredSlot >= 1 and hoveredSlot <= 3 and state.glasses[hoveredSlot] and not state.glasses[hoveredSlot].drunk)
			if selectedCardIdx then
				takeShotBtn.Text = hovValid and ("USE CARD ON CUP " .. hoveredSlot) or "PICK TARGET CUP  [1–3]"
			else
				takeShotBtn.Text = hovValid and ("TAKE A SIP  ·  CUP " .. hoveredSlot) or "CLICK A CUP ON TABLE  [1–3]"
			end
		end
		for i = 1, 3 do
			local cr = coasterRings[i]
			local gm = glassModels[i]
			local gData = state and state.glasses[i]
			if cr and glassHomeCF[i] then
				local isHot = canPick and (hoveredSlot == i) and gData and not gData.drunk
				local spd = isHot and 2.4 or 0.45
				cr:PivotTo(glassHomeCF[i] * CFrame.new(0, -0.01, 0) * CFrame.Angles(0, keeperAnimPhase * spd, 0))
				local mp = cr:FindFirstChildWhichIsA("MeshPart", true)
				if mp then
					mp.Transparency = isHot and 0.05 or ((gData and gData.drunk) and 0.92 or 0.68)
					mp.Color = (isHot and selectedCardIdx) and Color3.fromRGB(255, 86, 178) or Color3.fromRGB(255, 224, 120)
				end
				if gm and not animatingSlots[i] and not swapAnimBusy and gData and not gData.drunk then
					local lift = isHot and 0.14 or 0
					local curP = gm:GetPivot()
					local goalP = glassHomeCF[i] * CFrame.new(0, lift, 0)
					gm:PivotTo(curP:Lerp(goalP, math.min(1, dt * 12)))
				end
				local aRec = cupAuras[i]
				if aRec and gm then
					local basePos = gm:GetPivot().Position
					if aRec.double and aRec.double.Parent then
						aRec.double:PivotTo(CFrame.new(basePos) * CFrame.Angles(0, keeperAnimPhase * 2.4, 0))
					end
					if aRec.spiritum and aRec.spiritum.Parent then
						aRec.spiritum:PivotTo(CFrame.new(basePos) * CFrame.Angles(0, -keeperAnimPhase * 1.9, 0))
					end
				end
				local tag = glassBillboards[i]
				if tag and tag.holder and gm then
					local showTag = (gData ~= nil) and (not gData.drunk) and (not animatingSlots[i]) and (not swapAnimBusy) and (not ruleOverlay.Visible) and (not endOverlay.Visible)
					if showTag then
						local bbCF, bbSz = gm:GetBoundingBox()
						local topPos = bbCF.Position + Vector3.new(0, bbSz.Y * 0.5 + 0.16, 0)
						local vp, onScr = camera:WorldToViewportPoint(topPos)
						tag.holder.Visible = onScr
						if onScr then
							local uiScale = math.clamp(camera.ViewportSize.Y / 1080, 0.55, 1.4)
							tag.holder.Size = UDim2.fromOffset(math.floor(114 * uiScale), math.floor(82 * uiScale))
							tag.holder.Position = UDim2.fromOffset(vp.X, vp.Y)
						end
					else
						tag.holder.Visible = false
					end
				end
			end
		end

		-- 4. Smoothly glide & fade Player's real Roblox Right Arm viewmodel (100% invisible at idle!)
		local goalAlpha = boothPlayerWantVis and 1 or 0
		if math.abs(boothPlayerAlpha - goalAlpha) > 0.005 then
			boothPlayerAlpha = boothPlayerAlpha + (goalAlpha - boothPlayerAlpha) * math.min(1, dt * 11)
			local ltm = math.clamp(1 - boothPlayerAlpha, 0, 1)
			for _, ap in ipairs(boothPlayerArmParts) do
				if ap and ap.Parent then ap.LocalTransparencyModifier = ltm end
			end
		elseif goalAlpha == 0 and boothPlayerAlpha ~= 0 then
			boothPlayerAlpha = 0
			for _, ap in ipairs(boothPlayerArmParts) do
				if ap and ap.Parent then ap.LocalTransparencyModifier = 1 end
			end
		end
		if boothPlayerModel and boothPlayerTargetCF then
			local pHrp = boothPlayerModel:FindFirstChild("HumanoidRootPart")
			if pHrp then
				pHrp.CFrame = pHrp.CFrame:Lerp(boothPlayerTargetCF, math.min(1, dt * 10))
			end
		end

		if keeperModel and keeperBaseCF then
			local hrp = keeperModel:FindFirstChild("HumanoidRootPart")
			if hrp then
				if keeperBustedHold then
					hrp.CFrame = keeperBaseCF
				else
					local kRatio = state and math.clamp(state.keeperTox / math.max(1, state.keeperLimit), 0, 1.2) or 0
					local kRoll = math.sin(keeperAnimPhase * (1.0 + kRatio * 0.8)) * math.rad(0.4 + kRatio * 2.4)
					local kYaw  = math.sin(keeperAnimPhase * 0.65) * math.rad(1.2 + kRatio * 2.5)
					hrp.CFrame = keeperBaseCF * CFrame.Angles(0, kYaw, kRoll)
				end
			end
			if EXT.neckMotor and EXT.neckMotor.Parent and EXT.neckBaseC0 then
				local busyAnim = keeperBustedHold or (keeperTracks.drink and keeperTracks.drink.IsPlaying) or (keeperTracks.gavel and keeperTracks.gavel.IsPlaying)
				local goalYaw, goalPitch = 0, 0
				if not busyAnim and hoveredSlot >= 1 and hoveredSlot <= 3 and glassHomeCF[hoveredSlot] then
					-- Subtle look toward hovered glass (1 = right of keeper, 2 = center, 3 = left of keeper)
					local offsetX = (2 - hoveredSlot)
					goalYaw = math.rad(offsetX * 14)
					goalPitch = math.rad(-10)
				end
				local alpha = math.min(1, dt * 7.5)
				EXT.lookYaw = EXT.lookYaw + (goalYaw - EXT.lookYaw) * alpha
				EXT.lookPitch = EXT.lookPitch + (goalPitch - EXT.lookPitch) * alpha
				if EXT.neckIsR6 then
					EXT.neckMotor.C0 = EXT.neckBaseC0 * CFrame.Angles(EXT.lookPitch, 0, -EXT.lookYaw)
				else
					EXT.neckMotor.C0 = EXT.neckBaseC0 * CFrame.Angles(EXT.lookPitch, EXT.lookYaw, 0)
				end
			end
		end

		if curseHaloModel then
			local cur = curseHaloModel:GetPivot()
			curseHaloModel:PivotTo(CFrame.new(cur.Position) * CFrame.Angles(0, 0, keeperAnimPhase * 0.45))
		end
	end)
end

---------------------------------------------------------------------------
-- Enter / Leave Match Lifecycle
---------------------------------------------------------------------------
local function leaveMatch(notifyServer)
	if not inMatch then return end
	inMatch = false
	state = nil
	selectedCardIdx = nil
	hoveredSlot = 0
	uiHoveredSlot = 0
	localActionLock = false
	ruleOverlay.Visible = false
	endOverlay.Visible = false
	cardTooltip.Visible = false
	toastBanner.Visible = false
	gameGui.Enabled = false
	if EXT.pactBtn then EXT.pactBtn.Visible = false end
	EXT.stopHeartbeat()
	EXT.stopOst()
	destroyBooth()
	MenuKit.popFocus("PotionRouletteMatch")
	MenuKit.popFocus("PotionRouletteLobby")
	if notifyServer then
		event:FireServer("leave")
	end
end

local function enterMatch()
	if inMatch then return end
	inMatch = true
	closeLobbyDialog(true)
	MenuKit.pushFocus("PotionRouletteMatch")
	gameGui.Enabled = true
	ruleOverlay.Visible = false
	endOverlay.Visible = false
	cardTooltip.Visible = false
	spawnBooth()
	_G.PR_OST_ACTIVE = true
	player:SetAttribute("PR_OST_ACTIVE", true)
	EXT.updateOstForMood("calm")
end

quitMatchBtn.Activated:Connect(function()
	playSfx(Data.SOUNDS.click, 0.25)
	leaveMatch(true)
end)
leaveEndBtn.Activated:Connect(function()
	playSfx(Data.SOUNDS.click, 0.25)
	leaveMatch(true)
end)
rematchBtn.Activated:Connect(function()
	playSfx(Data.SOUNDS.bell, 0.45)
	endOverlay.Visible = false
	EXT.setCamBeat(0, CFrame.new())
	resetKeeperEndPose()
	event:FireServer("rematch", activeTierId)
end)
changeTierBtn.Activated:Connect(function()
	playSfx(Data.SOUNDS.click, 0.28)
	leaveMatch(true)
	task.delay(0.12, openPreGameDialog)
end)

---------------------------------------------------------------------------
-- Server Events
---------------------------------------------------------------------------
event.OnClientEvent:Connect(function(kind, payload, fx)
	if kind == "openLobbyDialog" then
		openPreGameDialog()
	elseif kind == "error" then
		localActionLock = false
		if lobbyOpen then
			lobbyStatusL.Text = tostring(payload or "Could not start match.")
			playSfx(Data.SOUNDS.click, 0.35, 0.65)
		elseif inMatch then
			showToast(tostring(payload or ""), C.RED, 2.5)
			updateTableVisuals()
		end
	elseif kind == "toast" then
		localActionLock = false
		if inMatch then
			showToast(tostring(payload or ""), C.AMBER, 2.2)
			updateTableVisuals()
		end
	elseif kind == "keeperSwapped" then
		if type(payload) == "table" then
			activeKeeperName = tostring(payload.name or Data.DEFAULT_KEEPER_NAME or "The Keeper")
			local rigTag = tostring(payload.rig or "R15")
			lobbyKeeperBadgeL.Text = ("%s (%s)"):format(activeKeeperName:upper(), rigTag)
			lobbyTitleL.Text = activeKeeperName:upper() .. "  ·  KEGARE CUP"
			dlgNameL.Text = activeKeeperName:upper()
			if inMatch and boothModel then
				task.spawn(function()
					if payload.isCustom then
						local cf = prAssets:WaitForChild("CustomKeepers", 3)
						if cf then cf:WaitForChild(tostring(player.UserId), 3) end
					end
					if inMatch and boothModel then
						spawnBoothKeeper(true)
						showToast("OPPONENT SWAPPED TO " .. activeKeeperName:upper() .. " (" .. rigTag .. ")!", C.AMBER, 2.2)
					end
				end)
			end
		end
	elseif kind == "keeperStatus" then
		if type(payload) == "table" and payload.text then
			if lobbyOpen then
				lobbyStatusL.TextColor3 = payload.ok and C.GREEN or C.RED
				lobbyStatusL.Text = tostring(payload.text)
			elseif inMatch then
				showToast(tostring(payload.text), payload.ok and C.GREEN or C.RED, 2.5)
			end
		end
	elseif kind == "enter" then
		if type(payload) == "table" and payload.tierId then activeTierId = payload.tierId end
		enterMatch()
	elseif kind == "state" then
		if not inMatch then enterMatch() end
		localActionLock = false
		state = payload
		if state and state.dialogue then
			setKeeperDialogue(state.dialogue, state.keeperMood)
		end
		if state and state.phase ~= "player_turn" then
			selectedCardIdx = nil
			cardTooltip.Visible = false
		end
		rebuildCardHand()
		updateTableVisuals()
		if fx then handleFX(fx) end
	end
end)

---------------------------------------------------------------------------
-- Mouse & Keyboard Shortcuts (3D Glass Click, [1][2][3], Right-Click/ESC Cancel)
---------------------------------------------------------------------------
local NUM_KEYS = {
	[Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.KeypadOne] = 1, [Enum.KeyCode.KeypadTwo] = 2, [Enum.KeyCode.KeypadThree] = 3,
}

UIS.InputBegan:Connect(function(input, gp)
	-- Never steal typing keys while focused in Chat or the NPC swap TextBox!
	if UIS:GetFocusedTextBox() then return end

	if lobbyOpen then
		local k = input.KeyCode
		if NUM_KEYS[k] and Data.TIER_ORDER[NUM_KEYS[k]] then
			pickTier(Data.TIER_ORDER[NUM_KEYS[k]])
		elseif k == Enum.KeyCode.Escape or k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB then
			closeLobbyDialog(false)
		end
		return
	end

	if not inMatch then return end

	if input.UserInputType == Enum.UserInputType.MouseButton2 and selectedCardIdx then
		clearCardSelection()
		rebuildCardHand()
		return
	end
	if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.Backspace then
		if selectedCardIdx then
			clearCardSelection()
			rebuildCardHand()
		else
			leaveMatch(true)
		end
		return
	end

	-- 3D click directly on a potion glass (or its floating ?/number potency tag!)
	-- NOTE: Do NOT bail blindly on `gp` — other lobby HUDs/controllers may flag `gp=true` on MouseButton1!
	-- Instead only skip if the click is genuinely over a visible interactive GuiButton!
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		if state and state.phase == "player_turn" and not state.busy and not localActionLock and not ruleOverlay.Visible and not endOverlay.Visible then
			local pGui = player:FindFirstChildOfClass("PlayerGui")
			local overButton = false
			local tagSlotHit = 0
			if pGui then
				local guiHits = pGui:GetGuiObjectsAtPosition(input.Position.X, input.Position.Y)
				for _, obj in ipairs(guiHits) do
					if obj:IsA("GuiButton") and obj.Visible and obj:IsDescendantOf(gameGui) then
						overButton = true
						break
					end
					if tagSlotHit == 0 then
						local attr = obj:GetAttribute("GlassSlot") or (obj.Parent and obj.Parent:GetAttribute("GlassSlot"))
						local n = tonumber(attr)
						if n and n >= 1 and n <= 3 then
							tagSlotHit = n
						end
					end
				end
			end
			if not overButton then
				-- CRITICAL: InventoryLogic.Heartbeat overwrites camera.FieldOfView between frames!
				-- Restore exact rendered booth FOV & CFrame synchronously BEFORE ViewportPointToRay so 3D clicks hit 100%!
				camera.CameraType = Enum.CameraType.Scriptable
				camera.FieldOfView = lastBoothFov
				if lastBoothCamCF then camera.CFrame = lastBoothCamCF end

				local mLoc = UIS:GetMouseLocation()
				local ray = camera:ViewportPointToRay(mLoc.X, mLoc.Y)
				local rp = RaycastParams.new()
				rp.FilterType = Enum.RaycastFilterType.Include
				rp.FilterDescendantsInstances = glassHitboxes
				local hit = workspace:Raycast(ray.Origin, ray.Direction * 30, rp)
				local sl = (hit and hit.Instance) and tonumber(hit.Instance:GetAttribute("GlassSlot")) or 0
				if sl == 0 and tagSlotHit >= 1 and tagSlotHit <= 3 then
					sl = tagSlotHit
				end
				if sl == 0 and rayHoveredSlot >= 1 and rayHoveredSlot <= 3 then
					sl = rayHoveredSlot
				end
				if sl >= 1 and sl <= 3 then
					onSlotClicked(sl)
				end
			end
		end
		return
	end

	-- Keyboard [1][2][3] quick glass pick (only ignore if typing in a TextBox!)
	if not UIS:GetFocusedTextBox() and NUM_KEYS[input.KeyCode] and state and state.phase == "player_turn" and not state.busy and not localActionLock and not ruleOverlay.Visible and not endOverlay.Visible then
		onSlotClicked(NUM_KEYS[input.KeyCode])
	end
end)

player.CharacterRemoving:Connect(function()
	closeLobbyDialog(false)
	leaveMatch(true)
end)

print("[PotionRouletteClient] Ready (Lobby-only) - Kegare Cup UI & Private Parlor Booth active!")