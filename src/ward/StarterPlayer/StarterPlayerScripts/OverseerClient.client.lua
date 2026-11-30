--!nocheck
-- OverseerClient (standalone client script, Shimokawa Ward match place only)
-- Unified 3D-Portrait Radio Comms & Living Narrator Client:
--   1. SIGNAL 121.5 — THE BROADCASTER: live 3D CRT-Hannya portrait, Roblox AudioTextToSpeech
--      routed through PA radio EQ/Distortion/Echo, zero-touch WardScreen billboard hijacking,
--      BossEvent commentary, and [I] hotkey for live Objective & Ward Intel checks.
--   2. ALLIED NPCs & AIR SUPPORT (Zero-touch via Remotes.GameHint):
--      When Lt. Hara, Cpl. Fujita, Dr. Mori, Officer Sato, RALLY1-4, or Raijin 1-1 speak
--      over radio/callouts, they ALSO pop into the live 3D-portrait comms box with their
--      actual cloned 3D character head/gear from workspace.Allies (color-coded by unit)!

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

local CRIMSON = Color3.fromRGB(228, 42, 38)
local AMBER   = C.AMBER
local GREEN   = C.GREEN
local CYAN    = C.CYAN
local INK     = Color3.fromRGB(9, 8, 11)

-- ------------------------------------------------------------------ AUDIO PIPELINE
local ttsContainer = Instance.new("Folder")
ttsContainer.Name = "TLN_OverseerVoice"
ttsContainer.Parent = SoundService

local ttsNode = nil
local ttsReady = false

do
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

		local function wire(a, b)
			local w = Instance.new("Wire")
			w.SourceInstance = a
			w.TargetInstance = b
			w.Parent = ttsContainer
		end
		wire(tts, eq)
		wire(eq, dist)
		wire(dist, echo)
		wire(echo, out)

		ttsNode = tts
		ttsReady = true
	end)
	if not ok then ttsReady = false end
end

local function masterScale()
	local g = SoundService:FindFirstChild("TLN_Master")
	return (g and g:IsA("SoundGroup")) and g.Volume or 1
end

local function playRadioSquelch(isOverseer)
	local s = Instance.new("Sound")
	s.SoundId = MenuKit.SND.click
	s.PlaybackSpeed = isOverseer and 0.42 or 0.92
	s.Volume = (isOverseer and 0.24 or 0.15) * masterScale()
	s.Parent = SoundService
	s:Play()
	s.Ended:Once(function() s:Destroy() end)
	task.delay(2, function() if s.Parent then s:Destroy() end end)
end

local function speakVoice(text)
	if not ttsReady or not ttsNode then return end
	task.spawn(function()
		pcall(function()
			ttsNode:Pause()
			ttsNode.Volume = math.clamp(0.95 * masterScale(), 0, 2)
			ttsNode.Text = string.sub(tostring(text or ""), 1, 290)
			ttsNode:LoadAsync()
			ttsNode:Play()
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
	BackgroundTransparency = 0.14,
	Visible = false,
})
local cardStroke = MenuKit.stroke(card, CRIMSON, 0.25, 1.5)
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
local vpStroke = MenuKit.stroke(vpWrap, CRIMSON, 0.45, 1)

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
		-- Strip non-visual instances first (keep parts & spin groups intact)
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
	-- AK_* visuals are already authored facing -Z around Torso=(0,0,0), Head≈(0,1.65,0)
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

	-- Prefer live streamed-in model (preserves friend avatars / R15 models) when Head & visuals are present
	if src and src:FindFirstChild("Head") then
		local vis = src:FindFirstChild("AllyVisual")
		local isR15 = src:GetAttribute("IsR15") == true or src:GetAttribute("FriendUserId") ~= nil
		if isR15 or (vis and #vis:GetChildren() > 0) then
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
					local desiredHead = CFrame.new(0, 1.55, 0) -- faces -Z toward camera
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

	-- StreamingEnabled fallback: ally is across the map, so build their exact AK_<Kit> 3D bust from ReplicatedStorage!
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
	if raijinRig and raijinRig.model then raijinRig.model.Parent = nil end
	if activeNpcModel then activeNpcModel.Parent = nil; activeNpcModel = nil end

	vpStroke.Color = accentCol or CRIMSON
	if kind == "overseer" then
		activePortraitKind = "overseer"
		portraitRig.model.Parent = worldModel
		vp.Ambient = Color3.fromRGB(110, 82, 86)
		vp.LightColor = Color3.fromRGB(255, 195, 185)
		vp.LightDirection = Vector3.new(-0.35, -0.35, 0.85)
		vpCam.FieldOfView = 34
		vpCam.CFrame = CFrame.lookAt(Vector3.new(0.45, 1.85, -6.2), Vector3.new(0, 1.55, 0))
	elseif kind == "air" then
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
	else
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
			-- Fallback to real Raijin 1-1 gunship if the radio speaker isn't physically spawned in the ward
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

local footerLbl = MenuKit.text(card, "[I] REQUEST 121.5 WARD INTEL", {
	font = MenuKit.oswald(Enum.FontWeight.Medium),
	size = 10,
	color = C.DIM,
	x = Enum.TextXAlignment.Right,
	pos = UDim2.new(1, -190, 1, -16),
	sz = UDim2.fromOffset(180, 14),
})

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
					top.Font = Enum.Font.GothamBlack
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
	alert   = Color3.fromRGB(255, 76, 46),
	amused  = AMBER,
	annoyed = Color3.fromRGB(215, 34, 68),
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
			local isOv = item.source ~= "ally" and item.source ~= "air"
			activeItemIsOverseer = isOv

			local col = item.color or MOOD_COLOR[item.mood] or CRIMSON
			cardStroke.Color = col
			accentBar.BackgroundColor3 = col
			headerLbl.TextColor3 = col
			recDot.BackgroundColor3 = col
			for _, b in ipairs(eqBars) do b.BackgroundColor3 = col end

			headerLbl.Text = item.banner or "121.5 MHz · THE BROADCASTER"
			jpLbl.Text = item.jp or "放送主"
			footerLbl.Text = isOv and "[I] REQUEST 121.5 WARD INTEL" or "SQUAD RADIO NET · LIVE"
			bodyLbl.Text = ""

			showPortrait(isOv and "overseer" or (item.source == "air" and "air" or "npc"), item.callsign, col)
			card.Visible = true

			MenuKit.tween(card, 0.24, { Position = UDim2.new(0, 24, 0.42, 0) }, Enum.EasingStyle.Quint)
			playRadioSquelch(isOv)
			if isOv then
				portraitRig:flashGlitch(0.24)
				setBillboardHijack(true, "放送主 · 121.5 MHz", item.text)
				if item.tts ~= false then speakVoice(item.text) end
			else
				setBillboardHijack(false)
			end

			local full = tostring(item.text or "")
			local stepDelay = math.clamp(0.85 / math.max(1, #full), 0.010, 0.024)
			for i = 1, #full, 2 do
				if currentGen ~= myGen then break end
				bodyLbl.Text = string.sub(full, 1, i)
				task.wait(stepDelay)
			end
			if currentGen == myGen then bodyLbl.Text = full end

			local hold = math.max(1.5, (item.dur or (isOv and 4.6 or 3.1)) - 0.9)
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

local function enqueue(payload)
	if not payload or type(payload.text) ~= "string" or payload.text == "" then return end
	local isOv = payload.source ~= "ally" and payload.source ~= "air"
	if isOv then
		-- Signal 121.5 has priority: hijacks over lower-priority ally radio callouts cleanly!
		if activeSpeaking and not activeItemIsOverseer then
			table.clear(queue)
			table.insert(queue, payload)
			currentGen += 1 -- immediately interrupt ally card for dramatic 121.5 hijack!
			return
		end
		if #queue >= 2 then table.remove(queue, 1) end
		table.insert(queue, payload)
	else
		-- Don't cut off or queue behind an active 121.5 Overseer monologue
		if activeItemIsOverseer or #queue >= 1 then return end
		table.insert(queue, payload)
	end
	pumpQueue()
end

broadcastRem.OnClientEvent:Connect(enqueue)

-- ------------------------------------------------------------------ ALLIED NPC & AIR SUPPORT RADIO HOOK
-- Zero-touch passive listener on Remotes.GameHint: turns AllyService & GunshipService radio
-- messages into live 3D-portrait comms cards!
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
			return "ally", "下川消防", Color3.fromRGB(255, 138, 62), up .. " · FIRE BRIGADE"
		elseif kit == "police" or up:find("OFFICER") then
			return "ally", "交番無線", CYAN, up .. " · WARD NET"
		elseif kit == "worker" then
			return "ally", "星空建設", AMBER, up .. " · WORKS NET"
		else
			return "ally", "陸上自衛隊", AMBER, up .. " · JGSDF NET"
		end
	end

	hintRem.OnClientEvent:Connect(function(rawText)
		if type(rawText) ~= "string" then return end
		if player:GetAttribute("InGame") ~= true then return end
		-- Match standard AllyService / GunshipService radio quotes:
		--   `CPL. FUJITA (radio): "Horde inbound..."` or `Lt. Hara: "Contact north!"`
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
			tts      = false, -- Keep spoken TTS unique to Signal 121.5!
		})
	end)
end

-- ------------------------------------------------------------------ PASSIVE BOSS COMMENTARY
if bossRem then
	local bossLast = 0
	local bossRng = Random.new()
	local BOSS_LINES = {
		Spawn = {
			"Ah — Kurogane no Oni is awake. Go on, try pressing F when that blade drops. I dare you.",
			"The Cursed Shogun of Shimokawa has entered the broadcast! Do try not to become two halves of a survivor.",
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
	}
	local function bpick(key)
		local list = BOSS_LINES[key]
		return list[bossRng:NextInteger(1, #list)]
	end
	bossRem.OnClientEvent:Connect(function(action, data)
		if player:GetAttribute("InGame") ~= true then return end
		local now = os.clock()
		if now - bossLast < 4 then return end
		if action == "Spawn" then
			bossLast = now
			enqueue({ text = bpick("Spawn"), banner = "121.5 · SHOGUN AWAKENED", mood = "alert", dur = 5.4 })
		elseif action == "Phase" and data and data.phase == 2 then
			bossLast = now
			enqueue({ text = bpick("Phase2"), banner = "121.5 · KEGARE UNLEASHED", mood = "alert", dur = 5.0 })
		elseif action == "Parried" then
			bossLast = now
			local by = (data and data.by) or player.DisplayName
			enqueue({ text = bpick("Parried"):format(tostring(by)), banner = "121.5 · IMPRESSIVE", mood = "amused", dur = 4.8 })
		elseif action == "Defeated" then
			bossLast = now
			enqueue({ text = bpick("Defeated"), banner = "121.5 · BROADCAST INTERRUPTED", mood = "annoyed", dur = 5.4 })
		end
	end)
end

-- [I] hotkey: ask Signal 121.5 for a live Objective & Ward Status Check
UserInputService.InputBegan:Connect(function(input, gp)
	if gp or input.KeyCode ~= Enum.KeyCode.I then return end
	if player:GetAttribute("InGame") ~= true then return end
	if HudLayout.hidden() then return end
	if queryRem then queryRem:FireServer("status") end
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
		-- Subtle camera breathing & talk sway looking directly at the NPC's FRONT face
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
