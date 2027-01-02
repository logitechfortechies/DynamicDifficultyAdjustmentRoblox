--!nocheck
-- OverseerClient (standalone client script, Yomikawa Ward match place only)
-- Unified 3D-Portrait Radio Comms & Living Narrator Client:
--   1. SIGNAL 121.5 — THE BROADCASTER: live 3D CRT-Hannya portrait, Roblox AudioTextToSpeech
--      routed through PA radio EQ/Distortion/Echo, zero-touch WardScreen billboard hijacking,
--      BossEvent commentary, and [I] hotkey for live Objective & Ward Intel checks.
--   2. ALLIED NPCs & AIR SUPPORT (Zero-touch via Remotes.GameHint):
--      When Lt. Hara, Cpl. Fujita, Dr. Mori, Officer Sato, Lt. Aoki, RALLY1-4, Capt. Arai,
--      or Raijin 1-1 speak over radio/callouts, they pop into the live 3D-portrait comms box:
--        - Ward Allies: their actual cloned 3D character head/gear from workspace.Allies facing the camera!
--        - Capt. Arai / Raijin 1-1 / Kestrel 2: the real Blender Raijin 1-1 gunship (TLN_Kestrel + TLN_ESSS)
--          with spinning main & tail rotors!

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService        = game:GetService("RunService")
local SoundService      = game:GetService("SoundService")
local UserInputService  = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")

local HG = ReplicatedStorage:WaitForChild("HorrorGame", 20)
if not HG then return end
local Modules = HG:WaitForChild("Modules", 20)
local PlaceConfig = require(Modules:WaitForChild("PlaceConfig"))
if not PlaceConfig.isMatch() then return end

local MenuKit       = require(Modules:WaitForChild("MenuKit"))
local HudLayout     = require(Modules:WaitForChild("HudLayout"))
local OverseerModel = require(Modules:WaitForChild("OverseerModel"))
local C             = MenuKit.C

local Remotes      = HG:WaitForChild("Remotes", 20)
local broadcastRem = Remotes:WaitForChild("OverseerBroadcast", 25)
local queryRem     = Remotes:WaitForChild("OverseerQuery", 25)
local bossRem      = Remotes:FindFirstChild("BossEvent")
local hintRem      = Remotes:FindFirstChild("GameHint")
if not broadcastRem then return end

local player = Players.LocalPlayer
local pg     = player:WaitForChild("PlayerGui")

-- Dec 22 2026: one style. Every voice on the radio gets the same card; the portrait says who it is.
local CRIMSON     = C.ACCENT
local ORACLE_CYAN = C.BONE
local ORACLE_GOLD = C.BONE
local AMBER       = C.BONE
local GREEN       = C.BONE
local CYAN        = C.BONE
local INK         = C.PANEL

-- ------------------------------------------------------------------ AUDIO PIPELINE
local ttsContainer = Instance.new("Folder")
ttsContainer.Name = "TLN_OverseerVoice"
ttsContainer.Parent = SoundService

local ttsNode = nil
local oracleTtsNode = nil
local ttsReady = false
local oracleTtsReady = false

do
	local function wire(a, b)
		local w = Instance.new("Wire")
		w.SourceInstance = a
		w.TargetInstance = b
		w.Parent = ttsContainer
	end

	-- Voice 1: SIGNAL 121.5 — THE BROADCASTER (gritty deep PA pirate radio)
	local ok = pcall(function()
		local tts = Instance.new("AudioTextToSpeech")
		tts.Name = "BroadcasterTTS"
		tts.VoiceId = "1"
		tts.Pitch = -2.5
		tts.Speed = 0.94
		tts.AutoLocalize = true
		tts.Volume = 1.0
		tts.Parent = ttsContainer

		local eq = Instance.new("AudioEqualizer")
		eq.Name = "PARadioEQ"
		eq.LowGain = -18
		eq.MidGain = 6
		eq.HighGain = -10
		eq.Parent = ttsContainer

		local dist = Instance.new("AudioDistortion")
		dist.Name = "RadioGrit"
		dist.Level = 0.14
		dist.Parent = ttsContainer

		local echo = Instance.new("AudioEcho")
		echo.Name = "StreetSlapback"
		echo.DelayTime = 0.12
		echo.Feedback = 0.16
		echo.WetLevel = -14
		echo.DryLevel = 0
		echo.Parent = ttsContainer

		local out = Instance.new("AudioDeviceOutput")
		out.Name = "BroadcasterOut"
		out.Parent = ttsContainer

		wire(tts, eq)
		wire(eq, dist)
		wire(dist, echo)
		wire(echo, out)

		ttsNode = tts
		ttsReady = true
	end)
	if not ok then ttsReady = false end

	-- Voice 2: 88.8 MHz — ORACLE KAGURA (serene, clear shrine spirit timbre)
	local okO = pcall(function()
		local oTts = Instance.new("AudioTextToSpeech")
		oTts.Name = "OracleKaguraTTS"
		oTts.VoiceId = "3"
		oTts.Pitch = 2.0
		oTts.Speed = 0.96
		oTts.AutoLocalize = true
		oTts.Volume = 1.0
		oTts.Parent = ttsContainer

		local oEq = Instance.new("AudioEqualizer")
		oEq.Name = "ShrineClarityEQ"
		oEq.LowGain = -6
		oEq.MidGain = 3
		oEq.HighGain = 4
		oEq.Parent = ttsContainer

		local oEcho = Instance.new("AudioEcho")
		oEcho.Name = "ShrineHallEcho"
		oEcho.DelayTime = 0.19
		oEcho.Feedback = 0.22
		oEcho.WetLevel = -12
		oEcho.DryLevel = 0
		oEcho.Parent = ttsContainer

		local oOut = Instance.new("AudioDeviceOutput")
		oOut.Name = "OracleOut"
		oOut.Parent = ttsContainer

		wire(oTts, oEq)
		wire(oEq, oEcho)
		wire(oEcho, oOut)

		oracleTtsNode = oTts
		oracleTtsReady = true
	end)
	if not okO then oracleTtsReady = false end
end

local function masterScale()
	local g = SoundService:FindFirstChild("TLN_Master")
	return (g and g:IsA("SoundGroup")) and g.Volume or 1
end

local function isNarratorMuted()
	if _G.TLN_SETTINGS and _G.TLN_SETTINGS.MuteNarrator == true then return true end
	return player:GetAttribute("MuteNarrator") == true
end

local function getNarratorMode()
	if _G.TLN_SETTINGS and type(_G.TLN_SETTINGS.NarratorMode) == "number" then
		return math.clamp(math.floor(_G.TLN_SETTINGS.NarratorMode), 0, 2)
	end
	return math.clamp(math.floor(tonumber(player:GetAttribute("NarratorMode")) or 0), 0, 2)
end

local function stopAllNarratorVoices()
	pcall(function() if ttsNode then ttsNode:Pause() end end)
	pcall(function() if oracleTtsNode then oracleTtsNode:Pause() end end)
end

local function playRadioSquelch(kind)
	if isNarratorMuted() and (kind == "overseer" or kind == "oracle") then return end
	local s = Instance.new("Sound")
	if kind == "oracle" then
		s.SoundId = "rbxassetid://186311262"
		s.PlaybackSpeed = 1.18
		s.Volume = 0.14 * masterScale()
	else
		s.SoundId = MenuKit.SND.click
		s.PlaybackSpeed = (kind == "overseer") and 0.42 or 0.92
		s.Volume = ((kind == "overseer") and 0.24 or 0.15) * masterScale()
	end
	s.Parent = SoundService
	s:Play()
	s.Ended:Once(function() s:Destroy() end)
	task.delay(2.5, function() if s.Parent then s:Destroy() end end)
end

local function speakVoice(text, narratorKind)
	if isNarratorMuted() then
		stopAllNarratorVoices()
		return
	end
	local useOracle = narratorKind == "oracle" and oracleTtsReady and oracleTtsNode
	local node = useOracle and oracleTtsNode or (ttsReady and ttsNode or nil)
	if not node then return end
	task.spawn(function()
		pcall(function()
			stopAllNarratorVoices()
			if isNarratorMuted() then return end
			node.Volume = math.clamp((useOracle and 1.05 or 0.95) * masterScale(), 0, 2)
			node.Text = string.sub(tostring(text or ""), 1, 290)
			node:LoadAsync()
			if isNarratorMuted() then return end
			node:Play()
		end)
	end)
end

-- ------------------------------------------------------------------ HUD CARD + DYNAMIC 3D PORTRAIT
local gui = Instance.new("ScreenGui")
gui.Name = "OverseerHudGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 18
gui.Parent = pg

local card = MenuKit.frame(gui, {
	Name = "BroadcasterCard",
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, -440, 0.42, 0),
	Size = UDim2.fromOffset(416, 114),
	BackgroundColor3 = INK,
	BackgroundTransparency = 0.2,
	Visible = false,
})
local cardStroke = MenuKit.stroke(card, C.LINE, 0.78, 1)
local accentBar = MenuKit.frame(card, {
	Name = "AccentBar",
	Size = UDim2.new(0, 4, 1, 0),
	BackgroundColor3 = CRIMSON,
})

local vpWrap = MenuKit.frame(card, {
	Name = "PortraitWrap",
	Position = UDim2.fromOffset(10, 11),
	Size = UDim2.fromOffset(92, 92),
	BackgroundColor3 = Color3.fromRGB(16, 10, 12),
	BackgroundTransparency = 0.1,
})
local vpStroke = MenuKit.stroke(vpWrap, C.LINE, 0.7, 1)

local vp = Instance.new("ViewportFrame")
vp.Size = UDim2.fromScale(1, 1)
vp.BackgroundTransparency = 1
vp.Ambient = Color3.fromRGB(130, 122, 124)
vp.LightColor = Color3.fromRGB(255, 236, 224)
vp.LightDirection = Vector3.new(-0.35, -0.35, 0.85)
vp.Parent = vpWrap

local worldModel = Instance.new("WorldModel")
worldModel.Parent = vp

local vpCam = Instance.new("Camera")
vpCam.FieldOfView = 34
vpCam.CFrame = CFrame.lookAt(Vector3.new(0.45, 1.85, -6.2), Vector3.new(0, 1.55, 0))
vpCam.Parent = vp
vp.CurrentCamera = vpCam

-- Default 3D portrait rig: SIGNAL 121.5 Broadcaster
local portraitRig = OverseerModel.build({
	scale = 1.0,
	forViewport = true,
	shootable = false,
	baseCFrame = CFrame.new(0, 0, 0),
})
portraitRig.model.Parent = worldModel

-- Second Narrator 3D portrait rig: 88.8 MHz ORACLE KAGURA (Sanctuary Shrine Spirit)
local oraclePortraitRig = OverseerModel.buildOracle and OverseerModel.buildOracle({
	scale = 1.0,
	forViewport = true,
	baseCFrame = CFrame.new(0, 0, 0),
}) or nil

-- Real Raijin 1-1 gunship portrait (cloned from ReplicatedStorage.HorrorGame.Vehicles: TLN_Kestrel + TLN_ESSS)
-- Used for Capt. Arai (Command Net), Raijin 1-1, Kestrel 2, and any off-map command radio fallback.
local raijinRig = nil -- { model, spin = { { parts, rel, pivot, axis, rate } } }
local raijinSpinPhase = 0

local function ensureRaijinPortrait()
	if raijinRig then return raijinRig end
	local vehicles = HG:FindFirstChild("Vehicles")
	local kSrc = vehicles and vehicles:FindFirstChild("TLN_Kestrel")
	local eSrc = vehicles and vehicles:FindFirstChild("TLN_ESSS")
	if not kSrc then return nil end

	local m = Instance.new("Model")
	m.Name = "Raijin11Portrait"
	local spinList = {}

	local function addVehiclePart(src)
		local c = src:Clone()
		local base = (c.PrimaryPart and c.PrimaryPart.CFrame) or CFrame.identity
		local invBase = base:Inverse()
		for _, n in ipairs({ "Chassis", "Colliders", "Seats", "Anchors" }) do
			local x = c:FindFirstChild(n)
			if x then x:Destroy() end
		end
		for _, d in ipairs(c:GetDescendants()) do
			if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("Light") or d:IsA("ParticleEmitter")
				or d:IsA("Beam") or d:IsA("Trail") or d:IsA("JointInstance") or d:IsA("WeldConstraint") then
				d:Destroy()
			end
		end
		for _, child in ipairs(c:GetChildren()) do
			if child:IsA("Model") and child:GetAttribute("Kind") == "spin" then
				local origPv = child:GetPivot()
				local pv = base:ToObjectSpace(origPv)
				local at = base * pv
				local g = {
					name = child.Name,
					parts = {},
					rel = {},
					pivot = pv,
					axis = child:GetAttribute("Axis") or Vector3.yAxis,
					rate = (child.Name == "RotorTail") and 14 or 4.5,
				}
				for _, p in ipairs(child:GetDescendants()) do
					if p:IsA("BasePart") then
						p.Anchored = true
						p.CanCollide = false
						p.CanQuery = false
						p.CanTouch = false
						table.insert(g.parts, p)
						table.insert(g.rel, at:ToObjectSpace(p.CFrame))
						p.CFrame = pv * g.rel[#g.rel]
					end
				end
				table.insert(spinList, g)
			else
				for _, p in ipairs(child:IsA("BasePart") and { child } or child:GetDescendants()) do
					if p:IsA("BasePart") then
						p.Anchored = true
						p.CanCollide = false
						p.CanQuery = false
						p.CanTouch = false
						p.CFrame = invBase * p.CFrame
					end
				end
			end
		end
		c.Parent = m
	end

	addVehiclePart(kSrc)
	if eSrc then addVehiclePart(eSrc) end

	raijinRig = { model = m, spin = spinList }
	return raijinRig
end

-- Dynamic cloned NPC bust cache (so each Ally NPC shows their REAL 3D head/helmet/uniform facing the camera!)
local npcPortraitCache = {} -- uppercase callsign -> Model
local activePortraitKind = "overseer" -- "overseer" | "npc" | "air"
local activeNpcModel = nil

local function buildKitBustPortrait(kitName)
	local cache = HG:FindFirstChild("OverseerAllyPortraits")
	if not cache then return nil end
	local norm = (kitName and kitName ~= "") and (kitName:sub(1, 1):upper() .. kitName:sub(2):lower()) or "Soldier"
	local tpl = cache:FindFirstChild("AK_" .. norm) or cache:FindFirstChild("AK_Soldier")
	if not tpl then return nil end
	local clone = tpl:Clone()
	local headPart = clone:FindFirstChild("Head_Body")
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false
		end
	end
	local headY = headPart and headPart.Position.Y or 1.65
	local dy = 1.58 - headY
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CFrame = CFrame.new(0, dy, 0) * d.CFrame
		end
	end
	clone.PrimaryPart = headPart or clone:FindFirstChildWhichIsA("BasePart")
	return clone
end

local function buildNpcPortrait(callsign)
	local key = string.upper(callsign)
	if npcPortraitCache[key] ~= nil then return npcPortraitCache[key] end

	local allies = workspace:FindFirstChild("Allies")
	local src = nil
	local kitHint = nil
	if allies then
		for _, m in ipairs(allies:GetChildren()) do
			if m:IsA("Model") then
				local cs = string.upper(tostring(m:GetAttribute("Callsign") or ""))
				local nm = string.upper(m.Name)
				if cs == key or nm == ("ALLY_" .. key) or nm:find(key, 1, true) then
					src = m
					kitHint = tostring(m:GetAttribute("Kit") or "")
					break
				end
			end
		end
	end

	if src and src:FindFirstChild("Head") then
		local vis = src:FindFirstChild("AllyVisual")
		local isR15 = src:GetAttribute("IsR15") == true or src:GetAttribute("FriendUserId") ~= nil
		local isCatalog = src:GetAttribute("CatalogTemplate") == true or src:FindFirstChildOfClass("Accessory") ~= nil
		if isR15 or isCatalog or (vis and #vis:GetChildren() > 0) then
			local ok, clone = pcall(function()
				local wasArch = src.Archivable
				src.Archivable = true
				local c = src:Clone()
				src.Archivable = wasArch
				return c
			end)
			if ok and clone then
				for _, wName in ipairs({ "Gun", "MeleeWeapon" }) do
					local w = clone:FindFirstChild(wName)
					if w then w:Destroy() end
				end
				for _, d in ipairs(clone:GetDescendants()) do
					if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("BillboardGui") or d:IsA("ProximityPrompt")
						or d:IsA("Tool") or d:IsA("Beam") or d:IsA("Trail") or d:IsA("ParticleEmitter") or d:IsA("Light")
						or d:IsA("JointInstance") or d:IsA("WeldConstraint") then
						d:Destroy()
					elseif d:IsA("BasePart") then
						d.Anchored = true
						d.CanCollide = false
						d.CanQuery = false
						d.CanTouch = false
					end
				end

				local head = clone:FindFirstChild("Head")
				local hrp = clone:FindFirstChild("HumanoidRootPart") or clone:FindFirstChild("UpperTorso") or clone:FindFirstChild("Torso") or head
				if head and hrp then
					local lv = head.CFrame.LookVector
					local flat = Vector3.new(lv.X, 0, lv.Z)
					if flat.Magnitude < 0.05 then
						local hlv = hrp.CFrame.LookVector
						flat = Vector3.new(hlv.X, 0, hlv.Z)
					end
					if flat.Magnitude < 0.05 then flat = Vector3.new(0, 0, -1) end
					local headBasis = CFrame.lookAt(head.Position, head.Position + flat.Unit)
					local desiredHead = CFrame.new(0, 1.55, 0)
					local delta = desiredHead * headBasis:Inverse()
					for _, d in ipairs(clone:GetDescendants()) do
						if d:IsA("BasePart") then
							d.CFrame = delta * d.CFrame
						end
					end
					clone.PrimaryPart = head
					npcPortraitCache[key] = clone
					return clone
				else
					clone:Destroy()
				end
			end
		end
	end

	if src or kitHint then
		local bust = buildKitBustPortrait(kitHint)
		if bust then
			npcPortraitCache[key] = bust
			return bust
		end
	end
	return nil
end

local function showPortrait(kind, callsign, accentCol)
	portraitRig.model.Parent = nil
	if oraclePortraitRig and oraclePortraitRig.model then oraclePortraitRig.model.Parent = nil end
	if raijinRig and raijinRig.model then raijinRig.model.Parent = nil end
	if activeNpcModel then activeNpcModel.Parent = nil; activeNpcModel = nil end

	vpStroke.Color = C.LINE
	if kind == "oracle" and oraclePortraitRig then
		activePortraitKind = "oracle"
		oraclePortraitRig.model.Parent = worldModel
		vpWrap.BackgroundColor3 = Color3.fromRGB(14, 14, 16)
		vp.Ambient = Color3.fromRGB(140, 138, 134)
		vp.LightColor = Color3.fromRGB(255, 246, 232)
		vp.LightDirection = Vector3.new(-0.32, -0.35, 0.85)
		vpCam.FieldOfView = 35
		vpCam.CFrame = CFrame.lookAt(Vector3.new(0.42, 1.88, -6.35), Vector3.new(0, 1.56, 0))
	elseif kind == "overseer" then
		activePortraitKind = "overseer"
		portraitRig.model.Parent = worldModel
		vpWrap.BackgroundColor3 = Color3.fromRGB(16, 10, 12)
		vp.Ambient = Color3.fromRGB(132, 126, 122)
		vp.LightColor = Color3.fromRGB(255, 240, 226)
		vp.LightDirection = Vector3.new(-0.35, -0.35, 0.85)
		vpCam.FieldOfView = 34
		vpCam.CFrame = CFrame.lookAt(Vector3.new(0.45, 1.85, -6.2), Vector3.new(0, 1.55, 0))
	elseif kind == "story" then
		activePortraitKind = "story"
		vpWrap.BackgroundColor3 = Color3.fromRGB(14, 14, 16)
		local set = npcPortraitCache["(RADIO SET)"]
		if not set then
			local faces = HG:FindFirstChild("OverseerAllyPortraits")
			set = faces and faces:FindFirstChild("RadioSet") and faces.RadioSet:Clone()
			if set then
				local cf = set:GetBoundingBox()
				set:PivotTo(cf:ToObjectSpace(set:GetPivot()))
				npcPortraitCache["(RADIO SET)"] = set
			end
		end
		if set then
			activeNpcModel = set
			set.Parent = worldModel
			vp.Ambient = Color3.fromRGB(150, 146, 140)
			vp.LightColor = Color3.fromRGB(255, 240, 220)
			vp.LightDirection = Vector3.new(-0.35, -0.45, 0.8)
			vpCam.FieldOfView = 34
			vpCam.CFrame = CFrame.lookAt(Vector3.new(1.3, -0.5, -4.7), Vector3.new(0.05, -1.25, 0))
		end
	elseif kind == "air" then
		activePortraitKind = "air"
		vpWrap.BackgroundColor3 = Color3.fromRGB(12, 16, 18)
		local rig = ensureRaijinPortrait()
		if rig and rig.model then
			rig.model.Parent = worldModel
			vp.Ambient = Color3.fromRGB(122, 134, 142)
			vp.LightColor = Color3.fromRGB(255, 244, 226)
			vp.LightDirection = Vector3.new(-0.45, -0.55, 0.7)
			vpCam.FieldOfView = 34
			vpCam.CFrame = CFrame.lookAt(Vector3.new(33, 18.5, -44), Vector3.new(0, 9.2, -5.5))
		end
	else
		vpWrap.BackgroundColor3 = Color3.fromRGB(14, 14, 16)
		local npc = callsign and buildNpcPortrait(callsign) or nil
		if npc then
			activePortraitKind = "npc"
			activeNpcModel = npc
			npc.Parent = worldModel
			vp.Ambient = Color3.fromRGB(152, 150, 152)
			vp.LightColor = Color3.fromRGB(255, 246, 232)
			vp.LightDirection = Vector3.new(-0.35, -0.35, 0.85)
			vpCam.FieldOfView = 34
			vpCam.CFrame = CFrame.lookAt(Vector3.new(0.46, 1.72, -3.45), Vector3.new(0, 1.52, 0))
		else
			activePortraitKind = "air"
			local rig = ensureRaijinPortrait()
			if rig and rig.model then
				rig.model.Parent = worldModel
				vp.Ambient = Color3.fromRGB(122, 134, 142)
				vp.LightColor = Color3.fromRGB(255, 244, 226)
				vp.LightDirection = Vector3.new(-0.45, -0.55, 0.7)
				vpCam.FieldOfView = 34
				vpCam.CFrame = CFrame.lookAt(Vector3.new(33, 18.5, -44), Vector3.new(0, 9.2, -5.5))
			end
		end
	end
end

local recDot = MenuKit.frame(vpWrap, {
	Position = UDim2.fromOffset(6, 6),
	Size = UDim2.fromOffset(6, 6),
	BackgroundColor3 = CRIMSON,
	ZIndex = 4,
})
MenuKit.corner(recDot)

local headerLbl = MenuKit.text(card, "121.5 MHz · THE BROADCASTER", {
	font = MenuKit.oswald(Enum.FontWeight.Bold),
	size = 15,
	color = CRIMSON,
	pos = UDim2.fromOffset(112, 8),
	sz = UDim2.new(1, -192, 0, 20),
})
local jpLbl = MenuKit.text(card, "放送主", {
	font = MenuKit.gotham(Enum.FontWeight.Bold),
	size = 11,
	color = C.DIM,
	x = Enum.TextXAlignment.Right,
	pos = UDim2.new(1, -86, 0, 10),
	sz = UDim2.fromOffset(76, 16),
})

local eqBars = {}
local eqWrap = MenuKit.frame(card, {
	Position = UDim2.fromOffset(112, 30),
	Size = UDim2.fromOffset(72, 10),
	BackgroundTransparency = 1,
})
for i = 1, 9 do
	local b = MenuKit.frame(eqWrap, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, (i - 1) * 7, 1, 0),
		Size = UDim2.fromOffset(4, 3),
		BackgroundColor3 = CRIMSON,
	})
	table.insert(eqBars, b)
end

local bodyLbl = MenuKit.text(card, "", {
	font = MenuKit.gotham(Enum.FontWeight.Medium),
	size = 14,
	color = C.BONE,
	wrap = true,
	y = Enum.TextYAlignment.Top,
	pos = UDim2.fromOffset(112, 43),
	sz = UDim2.new(1, -122, 0, 52),
})

local footerLbl = MenuKit.text(card, "", {
	font = MenuKit.oswald(Enum.FontWeight.Medium),
	size = 10,
	color = C.DIM,
	x = Enum.TextXAlignment.Right,
	pos = UDim2.new(1, -218, 1, -16),
	sz = UDim2.fromOffset(172, 14),
})

-- Quick one-click Voice Mute toggle right on the radio card (synced with Settings > AUDIO > Mute Narrator Voice)
local muteBtn = Instance.new("TextButton")
muteBtn.Name = "NarratorMuteBtn"
muteBtn.AnchorPoint = Vector2.new(1, 1)
muteBtn.Position = UDim2.new(1, -6, 1, -3)
muteBtn.Size = UDim2.fromOffset(36, 16)
muteBtn.BackgroundColor3 = Color3.fromRGB(22, 22, 26)
muteBtn.BackgroundTransparency = 0.15
muteBtn.BorderSizePixel = 0
muteBtn.AutoButtonColor = false
muteBtn.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold)
muteBtn.TextSize = 9
muteBtn.TextColor3 = C.SOFT
muteBtn.Text = "SFX"
muteBtn.ZIndex = 6
muteBtn.Parent = card
MenuKit.stroke(muteBtn, C.LINE, 0.55, 1)

local function refreshMuteBtn()
	local muted = isNarratorMuted()
	muteBtn.Text = muted and "MUTED" or "VOICE"
	muteBtn.TextColor3 = muted and C.DIM or C.BONE
	muteBtn.BackgroundColor3 = C.BTN
end
refreshMuteBtn()

muteBtn.Activated:Connect(function()
	local nextMuted = not isNarratorMuted()
	if nextMuted then stopAllNarratorVoices() end
	if type(_G.SetNarratorMuted) == "function" then
		pcall(_G.SetNarratorMuted, nextMuted)
	else
		player:SetAttribute("MuteNarrator", nextMuted)
		if _G.TLN_SETTINGS then _G.TLN_SETTINGS.MuteNarrator = nextMuted end
	end
	refreshMuteBtn()
end)

_G.TLN_OnNarratorSettingsChanged = function(muted, _mode)
	if muted then stopAllNarratorVoices() end
	refreshMuteBtn()
end
player:GetAttributeChangedSignal("MuteNarrator"):Connect(function()
	if isNarratorMuted() then stopAllNarratorVoices() end
	refreshMuteBtn()
end)

-- ------------------------------------------------------------------ ZERO-TOUCH BILLBOARD HIJACK
local hijackFrames = {}

local function setBillboardHijack(active, jpTitle, subText)
	if not active then
		for _, f in ipairs(hijackFrames) do
			if f and f.Parent then f.Visible = false end
		end
		return
	end
	local cam = workspace.CurrentCamera
	local camPos = cam and cam.CFrame.Position
	for _, sg in ipairs(CollectionService:GetTagged("WardScreen")) do
		if sg:IsA("SurfaceGui") then
			local adornee = sg.Adornee or sg.Parent
			if adornee and adornee:IsA("BasePart") and (not camPos or (adornee.Position - camPos).Magnitude < 320) then
				local ov = sg:FindFirstChild("OverseerHijackOverlay")
				if not ov then
					ov = Instance.new("Frame")
					ov.Name = "OverseerHijackOverlay"
					ov.Size = UDim2.fromScale(1, 1)
					ov.BackgroundColor3 = Color3.fromRGB(22, 4, 6)
					ov.BorderSizePixel = 0
					ov.ZIndex = 12
					ov.Parent = sg

					local top = Instance.new("TextLabel")
					top.Name = "BigJP"
					top.Size = UDim2.fromScale(0.94, 0.48)
					top.Position = UDim2.fromScale(0.03, 0.08)
					top.BackgroundTransparency = 1
					top.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
					top.TextColor3 = Color3.fromRGB(255, 58, 48)
					top.TextScaled = true
					top.ZIndex = 13
					top.Parent = ov

					local sub = Instance.new("TextLabel")
					sub.Name = "BigSub"
					sub.Size = UDim2.fromScale(0.92, 0.34)
					sub.Position = UDim2.fromScale(0.04, 0.58)
					sub.BackgroundTransparency = 1
					sub.Font = Enum.Font.Code
					sub.TextColor3 = C.BONE
					sub.TextWrapped = true
					sub.TextScaled = true
					sub.ZIndex = 13
					sub.Parent = ov

					table.insert(hijackFrames, ov)
				end
				ov.BigJP.Text = jpTitle or "放送主 · 121.5"
				ov.BigSub.Text = string.upper(string.sub(tostring(subText or ""), 1, 95))
				ov.Visible = true
			end
		end
	end
end

-- ------------------------------------------------------------------ PRIORITY COMMS QUEUE
local queue = {}
local activeSpeaking = false
local activeItemIsOverseer = false
local hideAt = 0
local currentGen = 0

local MOOD_COLOR = {
	smug    = CRIMSON,
	alert   = CRIMSON,
	amused  = AMBER,
	annoyed = CRIMSON,
	oracle  = ORACLE_CYAN,
	blessing = ORACLE_GOLD,
	jgsdf   = AMBER,
	medic   = GREEN,
	ward    = CYAN,
	air     = CYAN,
}

local function pumpQueue()
	if activeSpeaking then return end
	activeSpeaking = true
	task.spawn(function()
		while #queue > 0 do
			local item = table.remove(queue, 1)
			currentGen += 1
			local myGen = currentGen
			local narratorKind = (item.narrator == "oracle" or item.source == "oracle") and "oracle"
				or ((item.source == "ally" or item.source == "air" or item.source == "story") and item.source or "overseer")
			local isNarrator = (narratorKind == "overseer" or narratorKind == "oracle")
			activeItemIsOverseer = isNarrator

			local col = item.color or MOOD_COLOR[item.mood] or (narratorKind == "oracle" and ORACLE_CYAN or CRIMSON)
			col = C.BONE
			accentBar.BackgroundColor3 = C.ACCENT
			headerLbl.TextColor3 = C.BONE
			recDot.BackgroundColor3 = C.ACCENT
			for _, b in ipairs(eqBars) do b.BackgroundColor3 = col end

			headerLbl.Text = item.banner or (narratorKind == "oracle" and "88.8 MHz · ORACLE KAGURA" or "121.5 MHz · THE BROADCASTER")
			jpLbl.Text = item.jp or (narratorKind == "oracle" and "神託 · 神楽" or "放送主")
			footerLbl.Text = isNarrator and "[I] ASK FOR INTEL" or ""
			bodyLbl.Text = ""

			showPortrait(narratorKind == "ally" and "npc" or narratorKind, item.callsign, col)
			card.Visible = true
			refreshMuteBtn()

			MenuKit.tween(card, 0.24, { Position = UDim2.new(0, 24, 0.42, 0) }, Enum.EasingStyle.Quint)
			playRadioSquelch(narratorKind)
			if narratorKind == "overseer" then
				portraitRig:flashGlitch(0.24)
				setBillboardHijack(true, "放送主 · 121.5 MHz", item.text)
				if item.tts ~= false then speakVoice(item.text, "overseer") end
			elseif narratorKind == "oracle" then
				if oraclePortraitRig then oraclePortraitRig:flashGlitch(0.28) end
				setBillboardHijack(false)
				if item.tts ~= false then speakVoice(item.text, "oracle") end
			else
				setBillboardHijack(false)
			end

			local full = tostring(item.text or "")
			local stepDelay = math.clamp(0.85 / math.max(1, #full), 0.010, 0.024)
			bodyLbl.Text = full
			for i = 1, utf8.len(full) or #full, 2 do -- by letter, not by byte: some of them speak Russian
				if currentGen ~= myGen then break end
				bodyLbl.MaxVisibleGraphemes = i
				task.wait(stepDelay)
			end
			bodyLbl.MaxVisibleGraphemes = -1

			local hold = math.max(1.5, (item.dur or (#full > 90 and 4.6 or 3.1)) - 0.9)
			hideAt = os.clock() + hold
			local tEnd = os.clock() + hold
			while os.clock() < tEnd and currentGen == myGen do
				task.wait(0.08)
			end
		end

		setBillboardHijack(false)
		MenuKit.tween(card, 0.24, { Position = UDim2.new(0, -440, 0.42, 0) }, Enum.EasingStyle.Quad)
		task.wait(0.26)
		if #queue == 0 then card.Visible = false end
		activeSpeaking = false
		activeItemIsOverseer = false
	end)
end

local storyUntil = 0
local function enqueue(payload)
	if not payload or type(payload.text) ~= "string" or payload.text == "" then return end
	if payload.source == "story" then -- cuts everybody else off
		table.clear(queue)
		table.insert(queue, payload)
		storyUntil = os.clock() + (payload.dur or 6) + 1
		if activeSpeaking then currentGen += 1 else pumpQueue() end
		return
	end
	if os.clock() < storyUntil or workspace:GetAttribute("Loop_Nuke") == true or workspace:GetAttribute("Loop_Won") == true then return end
	local narratorKind = (payload.narrator == "oracle" or payload.source == "oracle") and "oracle"
		or ((payload.source == "ally" or payload.source == "air") and payload.source or "overseer")
	local isNarrator = (narratorKind == "overseer" or narratorKind == "oracle")

	-- Respect user's Narrator Channel preference (0 = Dual, 1 = Signal 121.5 Only, 2 = Oracle Kagura Only)
	-- Campaign/urgent forced lines (payload.force == true) always show so mission beats are never lost.
	if isNarrator and payload.force ~= true then
		local mode = getNarratorMode()
		if mode == 1 and narratorKind == "oracle" then return end
		if mode == 2 and narratorKind == "overseer" then return end
	end

	if isNarrator then
		if activeSpeaking and not activeItemIsOverseer then
			table.clear(queue)
			table.insert(queue, payload)
			currentGen += 1
			return
		end
		if #queue >= 3 then table.remove(queue, 1) end
		table.insert(queue, payload)
	else
		if activeItemIsOverseer or #queue >= 1 then return end
		table.insert(queue, payload)
	end
	pumpQueue()
end

broadcastRem.OnClientEvent:Connect(enqueue)

-- ------------------------------------------------------------------ ALLIED NPC & AIR SUPPORT RADIO HOOK
if hintRem then
	local lastAllyCard = 0
	local function classifyUnit(callsign)
		local up = string.upper(callsign)
		if up:find("RAIJIN") or up:find("KESTREL") then
			return "air", "航空支援", CYAN, up .. " · AIR SUPPORT"
		end
		if up:find("ARAI") or up:find("CAPT") or up:find("COMMAND") then
			return "air", "第2中隊", AMBER, up .. " · COMMAND NET"
		end
		local allies = workspace:FindFirstChild("Allies")
		local kit = ""
		if allies then
			for _, m in ipairs(allies:GetChildren()) do
				if m:IsA("Model") and string.upper(tostring(m:GetAttribute("Callsign") or "")) == up then
					kit = string.lower(tostring(m:GetAttribute("Kit") or ""))
					break
				end
			end
		end
		if kit == "medic" or kit == "doctor" or up:find("DR.") or up:find("MEDIC") then
			return "ally", "衛生班", GREEN, up .. " · MED NET"
		elseif kit == "firefighter" then
			return "ally", "夜見川消防", AMBER, up .. " · FIRE BRIGADE"
		elseif kit == "police" or up:find("OFFICER") then
			return "ally", "交番無線", CYAN, up .. " · WARD NET"
		elseif kit == "worker" then
			return "ally", "星空建設", AMBER, up .. " · WORKS NET"
		else
			return "ally", "桜国防衛隊", AMBER, up .. " · SDF NET"
		end
	end

	hintRem.OnClientEvent:Connect(function(rawText)
		if type(rawText) ~= "string" then return end
		if player:GetAttribute("InGame") ~= true then return end
		local speaker, quote = rawText:match('^([^:"]-)%s*%(radio%):%s*"(.-)"$')
		if not speaker then
			speaker, quote = rawText:match('^([^:"]-):%s*"(.-)"$')
		end
		if not speaker or not quote or #quote < 3 then return end
		speaker = speaker:gsub("^%s+", ""):gsub("%s+$", "")
		if #speaker < 2 or #speaker > 24 then return end

		local now = os.clock()
		local isUrgent = rawText:find("%(radio%)") ~= nil or speaker:upper():find("RAIJIN") ~= nil
		if not isUrgent and now - lastAllyCard < 3.2 then return end
		lastAllyCard = now

		local srcKind, jpTag, col, banner = classifyUnit(speaker)
		enqueue({
			source   = srcKind,
			callsign = speaker,
			banner   = banner,
			jp       = jpTag,
			color    = col,
			text     = quote,
			dur      = math.clamp(2.4 + #quote * 0.035, 2.8, 4.8),
			tts      = false,
		})
	end)
end

-- ------------------------------------------------------------------ PASSIVE BOSS COMMENTARY (SHOGUN + TENGU · DUAL NARRATORS)
if bossRem then
	local bossLast = 0
	local bossRng = Random.new()
	local lastBossIsTengu = false
	local SHOGUN_LINES = {
		overseer = {
			Spawn = {
				"Ah — Kurogane no Oni is awake. Go on, try pressing F when that blade drops. I dare you.",
				"The Cursed Shogun of Yomikawa has entered the broadcast! Do try not to become two halves of a survivor.",
				"Oh splendid — Kurogane's out of the well. Keep your distance when the floor glows red.",
			},
			Phase2 = {
				"Phase two. Oh, you really made him angry now — don't step in the red ring.",
				"Kegare unleashed! Faster swings, bigger slams — this is the part where my ratings double.",
				"Half health and furious. Hope your parry timing is sharper than his odachi.",
			},
			Parried = {
				"Wait — did %s just parry a twelve-foot cursed Shogun? Alright. Clip that.",
				"%s just deflected a cursed odachi! My producers are losing their minds!",
				"Clean parry, %s! Hit him while he's staggered — don't just stand there admiring it!",
			},
			Defeated = {
				"Well. There goes my star attraction. Grab his specimens before the rest of the ward notices.",
				"Kurogane no Oni, vanquished on live television. Enjoy the yen — you actually earned that one.",
				"You actually felled the Shogun?! Fine. Take his specimens and get off my street.",
			},
		},
		oracle = {
			Spawn = {
				"Steel your breath — Kurogane no Oni rises from the well. Watch his shoulder and parry on the crimson flash.",
				"The Cursed Shogun walks again. Keep moving beyond his red slam circle, and strike true when he opens.",
			},
			Phase2 = {
				"His Kegare seal has shattered! He strikes faster now — save your stamina and watch the ground beneath you.",
				"Kurogane enters his wrathful phase. Stay calm, time your parries, and let Onmyodo fire break his guard.",
			},
			Parried = {
				"Magnificent steel, %s! His stance is broken — pour everything into him now!",
				"A true counter-strike by %s! The Shogun staggers — press the advantage!",
			},
			Defeated = {
				"The Cursed Shogun returns to silence. Gather his purified Kegare and breathe easy, traveler.",
				"Well fought. The castle well quiets beneath your blade — the Sanctuary honors your victory.",
			},
		},
	}
	local TENGU_LINES = {
		overseer = {
			Spawn = {
				"Oh wonderful — somebody rang the Storm Bell. Say hello to Yomi no Daitengu, everybody!",
				"Yomi no Daitengu just dropped out of the thunderclouds! Hope your umbrella stops lightning!",
				"Black wings over Sakura Park! Don't stand still — the Storm Lord loves a slow target.",
			},
			Phase2 = {
				"Tempest unleashed! Sky's lighting up cyan — run when the ground glows beneath your boots!",
				"Phase two on the Daitengu! Gale winds, chain lightning, zero mercy — peak broadcast television!",
			},
			Parried = {
				"%s just parried a lightning-fast Tengu dash?! Okay, now you're just showing off!",
				"Deflected the Storm Lord mid-lunge, %s! Break his wings while he's dizzy!",
			},
			Defeated = {
				"You grounded Yomi no Daitengu?! Fine — the clouds are clearing, go collect your yen.",
				"Storm Lord down in Sakura Park. Honestly, I'm starting to feel bad for my anomalies.",
			},
		},
		oracle = {
			Spawn = {
				"Heed the thunder — Yomi no Daitengu descends upon Sakura Park. Watch the cyan circles before lightning falls!",
				"The Storm Lord answers the ancient bell. Brace against his gale gusts and parry his lunging slash.",
			},
			Phase2 = {
				"The tempest reaches its zenith! Keep sprinting when the sky cracks cyan, and strike between his dashes!",
				"Yomi's storm intensifies. Stay together, channel your wards, and endure the lightning!",
			},
			Parried = {
				"Brilliant timing, %s! Even the wind-blade yields to a steady hand — strike now!",
				"%s broke the Daitengu's momentum! Seize this opening before he takes flight again!",
			},
			Defeated = {
				"The thunder yields and the blossoms settle. Yomi no Daitengu is purified — well done.",
				"The storm breaks over Yomikawa. Claim the altar's relics with the Shrine's gratitude.",
			},
		},
	}
	local function pickBossNarrator()
		local mode = getNarratorMode()
		if mode == 1 then return "overseer" end
		if mode == 2 then return "oracle" end
		return (bossRng:NextInteger(1, 2) == 1) and "overseer" or "oracle"
	end
	local function bpick(isTengu, narr, key)
		local bank = isTengu and TENGU_LINES or SHOGUN_LINES
		local list = bank[narr][key]
		return list[bossRng:NextInteger(1, #list)]
	end
	bossRem.OnClientEvent:Connect(function(action, data)
		if player:GetAttribute("InGame") ~= true then return end
		local now = os.clock()
		if now - bossLast < 3.6 then return end
		if type(data) == "table" then
			local bid = tostring(data.bossId or data.name or "")
			if bid:lower():find("tengu") then lastBossIsTengu = true
			elseif bid:lower():find("shogun") or bid:lower():find("kurogane") then lastBossIsTengu = false end
		end
		local narr = pickBossNarrator()
		local isO = (narr == "oracle")
		local prefix = isO and "88.8 · " or "121.5 · "
		local mood = isO and "oracle" or "alert"
		if action == "Spawn" then
			bossLast = now
			enqueue({
				narrator = narr,
				text = bpick(lastBossIsTengu, narr, "Spawn"),
				banner = prefix .. (lastBossIsTengu and "STORM LORD DESCENDS" or "SHOGUN AWAKENED"),
				mood = mood,
				dur = 5.4,
			})
		elseif action == "Phase" and data and data.phase == 2 then
			bossLast = now
			enqueue({
				narrator = narr,
				text = bpick(lastBossIsTengu, narr, "Phase2"),
				banner = prefix .. (lastBossIsTengu and "TEMPEST UNLEASHED" or "KEGARE UNLEASHED"),
				mood = isO and "blessing" or "alert",
				dur = 5.0,
			})
		elseif action == "Parried" then
			bossLast = now
			local by = (data and data.by) or player.DisplayName
			enqueue({
				narrator = narr,
				text = bpick(lastBossIsTengu, narr, "Parried"):format(tostring(by)),
				banner = prefix .. (isO and "BLADE DEFLECTED" or "IMPRESSIVE"),
				mood = isO and "blessing" or "amused",
				dur = 4.6,
			})
		elseif action == "Defeated" then
			bossLast = now
			enqueue({
				narrator = narr,
				text = bpick(lastBossIsTengu, narr, "Defeated"),
				banner = prefix .. (isO and "CURSE PURIFIED" or "BROADCAST INTERRUPTED"),
				mood = isO and "blessing" or "annoyed",
				dur = 5.4,
			})
		end
	end)
end

-- [I] hotkey: ask Signal 121.5 / Oracle Kagura for a live Objective & Ward Status Check
UserInputService.InputBegan:Connect(function(input, gp)
	if gp or input.KeyCode ~= Enum.KeyCode.I then return end
	if player:GetAttribute("InGame") ~= true then return end
	if HudLayout.hidden() then return end
	if queryRem then queryRem:FireServer("status", getNarratorMode()) end
end)

-- ------------------------------------------------------------------ PORTRAIT & EQUALIZER ANIMATION
RunService.RenderStepped:Connect(function(dt)
	local visible = card.Visible and not HudLayout.hidden()
	gui.Enabled = not HudLayout.hidden()
	if not visible then return end

	local t = os.clock()
	local talking = activeSpeaking and t < hideAt + 0.3

	if activePortraitKind == "overseer" then
		local yaw   = math.sin(t * 1.35) * 0.22
		local pitch = math.sin(t * 2.1) * 0.08 + (talking and math.sin(t * 9) * 0.04 or 0)
		local bob   = math.sin(t * 1.8) * 0.09
		portraitRig:pivot(CFrame.new(0, bob, 0) * CFrame.Angles(pitch, yaw, 0))
		portraitRig:setSpeaking(talking, t)
	elseif activePortraitKind == "oracle" and oraclePortraitRig then
		local yaw   = math.sin(t * 0.95) * 0.18
		local pitch = math.sin(t * 1.45) * 0.05 + (talking and math.sin(t * 7) * 0.025 or 0)
		local bob   = math.sin(t * 1.35) * 0.11
		oraclePortraitRig:pivot(CFrame.new(0, bob, 0) * CFrame.Angles(pitch, yaw, 0))
		oraclePortraitRig:setSpeaking(talking, t)
	elseif activePortraitKind == "air" and raijinRig then
		raijinSpinPhase = (raijinSpinPhase + (dt or 0.016)) % 1000
		for _, g in ipairs(raijinRig.spin) do
			local ang = ((raijinSpinPhase * g.rate) % 1) * math.pi * 2
			local rot = g.pivot * CFrame.fromAxisAngle(g.axis, ang)
			for i, p in ipairs(g.parts) do
				p.CFrame = rot * g.rel[i]
			end
		end
		vpCam.CFrame = CFrame.lookAt(
			Vector3.new(33 + math.sin(t * 0.85) * 3.5, 18.5 + math.cos(t * 1.1) * 1.1, -44 + math.sin(t * 0.6) * 2.0),
			Vector3.new(0, 9.2, -5.5)
		)
	elseif activePortraitKind == "npc" and activeNpcModel then
		vpCam.CFrame = CFrame.lookAt(
			Vector3.new(0.46 + math.sin(t * 1.5) * 0.14, 1.72 + (talking and math.sin(t * 8) * 0.03 or 0), -3.45),
			Vector3.new(0, 1.52, 0)
		)
	end

	recDot.BackgroundTransparency = (math.floor(t * 2.4) % 2 == 0) and 0 or 0.75
	for i, b in ipairs(eqBars) do
		local h = talking and math.clamp(3 + math.abs(math.sin(t * 11 + i * 0.9)) * 8, 2, 10) or 2
		b.Size = UDim2.fromOffset(4, h)
	end
end)

_G.TLN_OverseerClient = {
	show = function(payload)
		table.clear(queue)
		table.insert(queue, payload)
		if activeSpeaking then currentGen += 1 else pumpQueue() end
	end,
	portraitKind = function() return activePortraitKind end,
}

print("[OverseerClient] SIGNAL 121.5 + Live 3D Allied NPC & Raijin Gunship Comms ready (TTS=" .. tostring(ttsReady) .. ", press [I] for ward intel)")

-- (road 1) Dec 24 2026: the Highway's notes and endings

-- (nations 1) Dec 25 2026

-- (gear 1) Dec 26 2026

-- (hold 1) Jan 1 2027
