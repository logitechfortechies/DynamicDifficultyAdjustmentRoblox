local MK = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("MenuKit"))
-- SettingsController (client)
-- Unified Resident Evil monochrome survival-horror Settings UI + Performance Optimization Suite.
-- Powers BOTH:
--   1. Hub / Main Menu / F1 Settings Modal (SettingsGui)
--   2. Tab Inventory SETTINGS tab (_G.PopulateRESettings)
-- All values live in _G.TLN_SETTINGS & _G.CAM_CFG, stay two-way synced across both menus,
-- and persist per player through SettingsService.

local Players      = game:GetService("Players")
local UIS          = game:GetService("UserInputService")
local RunService   = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting     = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")
local Stats        = game:GetService("Stats")
local RS           = game:GetService("ReplicatedStorage")
local Keybinds     = require(RS:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Keybinds"))
local KeyCapUI     = require(RS:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("KeyCapUI"))

local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local IS_LOBBY = false
pcall(function()
	IS_LOBBY = require(RS:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("PlaceConfig", 5)).isLobby()
end)

---------------------------------------------------------------------------
-- Shared State & Defaults
---------------------------------------------------------------------------
local CAM_DEFAULTS = {
	FOV         = 70,
	PullbackZ   = 5.4,
	ShoulderX   = 1.6,
	HeightY     = 1.7,
	Sensitivity = 1.0,
	InvertY     = false,
	CameraShake = true,
}

local DEFAULTS = {
	MasterVolume    = 100,
	MusicVolume     = 100,
	MuteNarrator    = false,
	NarratorMode    = 0, -- 0 = Dual (121.5 + Oracle Kagura), 1 = Signal 121.5 Only, 2 = Oracle Kagura Only
	FOV             = 70,
	PullbackZ       = 5.4,
	ShoulderX       = 1.6,
	HeightY         = 1.7,
	Sensitivity     = 1.0,
	InvertY         = false,
	CameraShake     = true,
	AimFirst        = true, -- right mouse looks through the sights (SightView)
	HitNumbers      = false,
	Brightness      = 0,
	ViewDistance    = 1000,
	PerformanceMode = false,
	Shadows         = true,
	Fog             = true,
	Particles       = true,
	Rain            = true,
	PostProcessing  = true,
	DynamicLights   = true,
	FoliageDetail   = true,
	LowMaterials    = false,
	ShowSpells      = true, -- the spell bar: its key turns it on and off (SpellClient)
	ShowFPS         = false, -- a dev readout; players can switch it on in Settings
	LandmarkPins    = false, -- Sanctuary landmark pins (SHOP, SHRINE, ARMOURER... with distance); off by default
	AvatarRigMode   = 0,     -- 0 = Auto (R15 + R6 fallback), 1 = R15 Modern, 2 = R6 Classic
}

local S = table.clone(DEFAULTS)
_G.TLN_SETTINGS = S
_G.CAM_CFG = _G.CAM_CFG or {
	FOV = S.FOV, PullbackZ = S.PullbackZ, ShoulderX = S.ShoulderX, HeightY = S.HeightY,
}

-- Snapshot of user's quality choices before toggling PerformanceMode ON
local prePerfSnapshot = nil

---------------------------------------------------------------------------
-- Exact RE Monochrome Palette (matches InventoryGui PageSettings)
---------------------------------------------------------------------------
local RE = {
	PanelBg      = Color3.fromRGB(6, 6, 8),
	HeaderBg     = Color3.fromRGB(14, 14, 16),
	HeaderLine   = Color3.fromRGB(192, 44, 40),
	FooterBg     = Color3.fromRGB(8, 8, 9),
	PanelBorder  = Color3.fromRGB(45, 45, 54),
	Rule         = Color3.fromRGB(36, 36, 40),
	SectionText  = Color3.fromRGB(150, 146, 138),
	CardBg       = Color3.fromRGB(11, 11, 12),
	CardBorder   = Color3.fromRGB(34, 34, 40),
	LabelText    = Color3.fromRGB(196, 190, 180),
	HintText     = Color3.fromRGB(132, 128, 120),
	ValueText    = Color3.fromRGB(232, 224, 210),
	TrackBg      = Color3.fromRGB(22, 22, 24),
	TrackBorder  = Color3.fromRGB(38, 38, 46),
	TrackFill    = Color3.fromRGB(192, 44, 40),
	ThumbBg      = Color3.fromRGB(240, 240, 242),
	ThumbBorder  = Color3.fromRGB(150, 150, 165),
	OnBg         = Color3.fromRGB(128, 24, 24),
	OnText       = Color3.fromRGB(232, 224, 210),
	OnBorder     = Color3.fromRGB(196, 46, 40),
	OffBg        = Color3.fromRGB(18, 18, 20),
	OffText      = Color3.fromRGB(158, 158, 164),
	OffBorder    = Color3.fromRGB(56, 56, 66),
	BtnBg        = Color3.fromRGB(14, 14, 16),
	BtnHoverBg   = Color3.fromRGB(28, 28, 34),
	BtnBorder    = Color3.fromRGB(80, 80, 92),
	BtnHoverBdr  = Color3.fromRGB(165, 165, 178),
	BtnText      = Color3.fromRGB(186, 186, 192),
	BtnHoverTxt  = Color3.fromRGB(242, 242, 246),
}

local UI_CLICK_SOUND = "rbxassetid://135724757332905"
local UI_HOVER_SOUND = "rbxassetid://119354387183704"
local function playUi(id, vol)
	pcall(function()
		local snd = Instance.new("Sound")
		snd.SoundId = id
		snd.Volume = (vol or 0.25) * (S.MasterVolume / 100)
		snd.Parent = SoundService
		snd:Play()
		snd.Ended:Once(function() snd:Destroy() end)
		task.delay(1.5, function() if snd.Parent then snd:Destroy() end end)
	end)
end

---------------------------------------------------------------------------
-- Audio Hook
---------------------------------------------------------------------------
local master = SoundService:FindFirstChild("TLN_Master") or Instance.new("SoundGroup")
master.Name = "TLN_Master"; master.Parent = SoundService
local music = master:FindFirstChild("TLN_Music") or Instance.new("SoundGroup") -- (Jan 2 2027) the music alone
music.Name = "TLN_Music"; music.Parent = master
local function claimSound(d)
	if d:IsA("Sound") and d.SoundGroup == nil then d.SoundGroup = master end
end
for _, root in ipairs({ workspace, SoundService, pg, RS }) do
	for _, d in ipairs(root:GetDescendants()) do pcall(claimSound, d) end
	root.DescendantAdded:Connect(function(d) if d:IsA("Sound") then pcall(claimSound, d) end end)
end

local cc = Lighting:FindFirstChild("TLN_SettingsBrightness") or Instance.new("ColorCorrectionEffect")
cc.Name = "TLN_SettingsBrightness"; cc.Parent = Lighting

---------------------------------------------------------------------------
-- Performance Optimization Engine (safe, cached, 100% reversible!)
---------------------------------------------------------------------------
local origAtmDensity, origAtmHaze, origFogEnd
local function captureAtmosphere()
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	if atm and origAtmDensity == nil then
		origAtmDensity = atm.Density
		origAtmHaze    = atm.Haze
	end
	if origFogEnd == nil then origFogEnd = Lighting.FogEnd end
end
captureAtmosphere()

-- 1) Particles / Trails / Beams / Fire / Smoke cache
local particleOrig = setmetatable({}, { __mode = "k" })
local function isFxParticle(inst)
	if inst.Name == "Rain" or (inst.Parent and inst.Parent.Name == "RainEmitter") then return false end
	return inst:IsA("ParticleEmitter") or inst:IsA("Trail") or inst:IsA("Beam")
		or inst:IsA("Fire") or inst:IsA("Smoke") or inst:IsA("Sparkles")
end
local function applyParticles()
	local on = S.Particles
	for _, d in ipairs(workspace:GetDescendants()) do
		if isFxParticle(d) then
			if particleOrig[d] == nil then particleOrig[d] = d.Enabled end
			d.Enabled = on and particleOrig[d] or false
		end
	end
end
workspace.DescendantAdded:Connect(function(d)
	if not S.Particles and isFxParticle(d) then
		if particleOrig[d] == nil then particleOrig[d] = d.Enabled end
		d.Enabled = false
	end
end)

-- 2) Post-Processing cache (Bloom, DepthOfField, SunRays; never touches menu OverlayBlur!)
local postOrig = setmetatable({}, { __mode = "k" })
local function isPostFx(inst)
	if inst == cc or inst.Name == "OverlayBlur" or inst.Name == "TLN_SettingsBrightness" then return false end
	return inst:IsA("BloomEffect") or inst:IsA("DepthOfFieldEffect") or inst:IsA("SunRaysEffect")
end
local function applyPostProcessing()
	local on = S.PostProcessing
	for _, c in ipairs(Lighting:GetChildren()) do
		if isPostFx(c) then
			if postOrig[c] == nil then postOrig[c] = c.Enabled end
			c.Enabled = on and postOrig[c] or false
		end
	end
end

-- 3) Dynamic World Lights cache (preserves player flashlights, weapons, spells, extraction beacons!)
local lightOrig = setmetatable({}, { __mode = "k" })
local WORLD_LIGHT_ROOTS = { "WardDistricts", "WardDressing", "WardInfill", "VILLAGE", "Lobby" }
local function applyDynamicLights()
	local on = S.DynamicLights
	for _, rootName in ipairs(WORLD_LIGHT_ROOTS) do
		local folder = workspace:FindFirstChild(rootName)
		if folder then
			for _, d in ipairs(folder:GetDescendants()) do
				if d:IsA("PointLight") or d:IsA("SpotLight") or d:IsA("SurfaceLight") then
					if lightOrig[d] == nil then lightOrig[d] = d.Enabled end
					d.Enabled = on and lightOrig[d] or false
				end
			end
		end
	end
end

-- 4) Decorative Foliage & Clutter culling (client-only LocalTransparencyModifier, zero physics impact!)
local foliageHidden = false
local FOLIAGE_NAMES = {
	Grass_Clump = true, Grass_Tall = true, Fern = true, Reeds_Clump = true,
	Rock_A = true, Rock_B = true, Rock_C = true,
}
local function setModelLocalHidden(container, hidden)
	for _, d in ipairs(container:GetDescendants()) do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = hidden and 1 or 0
		end
	end
end
local function applyFoliageDetail()
	local wantHidden = not S.FoliageDetail
	if wantHidden == foliageHidden then return end
	foliageHidden = wantHidden
	task.spawn(function()
		local n = 0
		-- Outer border rocks & distant forest clutter
		local obt = workspace:FindFirstChild("OuterBorderTerrain")
		if obt then
			local br = obt:FindFirstChild("BorderRocks")
			if br then setModelLocalHidden(br, wantHidden); task.wait() end
			local bf = obt:FindFirstChild("BorderForest")
			if bf then
				local idx = 0
				for _, m in ipairs(bf:GetChildren()) do
					idx += 1
					-- Keep every 3rd border tree for silhouette, hide 2/3 when foliage is off!
					if idx % 3 ~= 0 then
						setModelLocalHidden(m, wantHidden)
						n += 1
						if n >= 60 then n = 0; task.wait() end
					end
				end
			end
		end
		-- Lobby undergrowth & Ward district clutter
		local lb = workspace:FindFirstChild("Lobby")
		local bd = lb and lb:FindFirstChild("Backdrop")
		if bd then
			local ug = bd:FindFirstChild("Undergrowth")
			if ug then setModelLocalHidden(ug, wantHidden); task.wait() end
		end
		local wd = workspace:FindFirstChild("WardDistricts")
		local cl = wd and wd:FindFirstChild("Clutter")
		if cl then setModelLocalHidden(cl, wantHidden); task.wait() end
		-- Small ground foliage models
		for _, rootName in ipairs({ "WardInfill", "Lobby" }) do
			local f = workspace:FindFirstChild(rootName)
			if f then
				for _, d in ipairs(f:GetDescendants()) do
					if d:IsA("Model") and FOLIAGE_NAMES[d.Name] then
						setModelLocalHidden(d, wantHidden)
						n += 1
						if n >= 80 then n = 0; task.wait() end
					end
				end
			end
		end
	end)
end

-- 5) Low-Detail Materials (chunked client material simplification for low-end PC / mobile GPUs)
local matOrig = setmetatable({}, { __mode = "k" })
local lowMatApplied = false
local lowMatToken = 0
local WORLD_MAT_ROOTS = { "WardDistricts", "WardInfill", "OuterBorderTerrain", "VILLAGE", "ROAD", "Perimeter", "Lobby" }
local SKIP_MATS = {
	[Enum.Material.Neon] = true, [Enum.Material.Water] = true,
	[Enum.Material.ForceField] = true, [Enum.Material.SmoothPlastic] = true,
	[Enum.Material.Air] = true,
}
local function applyLowMaterials()
	local wantLow = S.LowMaterials
	if wantLow == lowMatApplied then return end
	lowMatApplied = wantLow
	lowMatToken += 1
	local myToken = lowMatToken
	task.spawn(function()
		local n = 0
		for _, rootName in ipairs(WORLD_MAT_ROOTS) do
			local f = workspace:FindFirstChild(rootName)
			if f then
				for _, d in ipairs(f:GetDescendants()) do
					if myToken ~= lowMatToken then return end
					if d:IsA("BasePart") and d.Transparency < 0.98 then
						if wantLow then
							if not SKIP_MATS[d.Material] then
								if matOrig[d] == nil then
									matOrig[d] = { d.Material, d.CastShadow }
								end
								d.Material = Enum.Material.SmoothPlastic
								d.CastShadow = false
							end
						else
							local rec = matOrig[d]
							if rec then
								d.Material = rec[1]
								d.CastShadow = rec[2]
							end
						end
						n += 1
						if n >= 1200 then n = 0; task.wait() end
					end
				end
			end
		end
	end)
end

-- 6) Built-in Minimal RE-Style FPS & Ping Counter (shown when ShowFPS is ON)
local perfHud = pg:FindFirstChild("TLN_PerfHud")
if not perfHud then
	perfHud = Instance.new("ScreenGui")
	perfHud.Name = "TLN_PerfHud"
	perfHud.ResetOnSpawn = false
	perfHud.IgnoreGuiInset = true
	perfHud.DisplayOrder = 45
	perfHud.Parent = pg

	-- RE UI kit look (Nov 28 2026): a quiet tracked readout in the bottom-right corner, under the
	-- weapon ring, where it never covers a HUD card
	local box = Instance.new("Frame")
	box.Name = "Box"
	box.AnchorPoint = Vector2.new(1, 1)
	box.Position = UDim2.new(1, -14, 1, -6)
	box.Size = UDim2.fromOffset(150, 16)
	box.BackgroundTransparency = 1
	box.Parent = perfHud

	local lbl = Instance.new("TextLabel")
	lbl.Name = "Readout"
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
	lbl.TextSize = 13
	lbl.TextXAlignment = Enum.TextXAlignment.Right
	lbl.TextColor3 = Color3.fromRGB(180, 176, 168)
	lbl.TextStrokeTransparency = 0.6
	lbl.Text = "-- FPS  \u{00B7}  -- MS"
	lbl.Parent = box

	local frames, accum = 0, 0
	RunService.RenderStepped:Connect(function(dt)
		if not perfHud.Enabled then return end
		frames += 1
		accum += dt
		if accum >= 0.4 then
			local fps = math.floor(frames / accum + 0.5)
			local ping = 0
			pcall(function()
				ping = math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue() + 0.5)
			end)
			lbl.Text = string.format("%d FPS  \u{00B7}  %d MS", fps, ping)
			lbl.TextColor3 = fps >= 50 and Color3.fromRGB(180, 176, 168)
				or (fps >= 30 and Color3.fromRGB(228, 198, 118) or Color3.fromRGB(224, 96, 84))
			frames, accum = 0, 0
		end
	end)
end

local function applyFps()
	local foundOther = false
	for _, g in ipairs(pg:GetChildren()) do
		if g:IsA("ScreenGui") and g ~= perfHud and g.Name:lower():find("fps") then
			g.Enabled = S.ShowFPS
			foundOther = true
		end
	end
	perfHud.Enabled = S.ShowFPS and (not foundOther)
end
pg.ChildAdded:Connect(function(g)
	if g ~= perfHud and g.Name:lower():find("fps") then task.defer(applyFps) end
end)

-- 7) Master Apply Function
local function apply(changedKey)
	master.Volume = S.MasterVolume / 100
	music.Volume = (tonumber(S.MusicVolume) or 100) / 100
	player:SetAttribute("MuteNarrator", S.MuteNarrator == true)
	player:SetAttribute("NarratorMode", math.clamp(math.floor(tonumber(S.NarratorMode) or 0), 0, 2))
	if type(_G.TLN_OnNarratorSettingsChanged) == "function" then
		pcall(_G.TLN_OnNarratorSettingsChanged, S.MuteNarrator == true, S.NarratorMode)
	end

	_G.CAM_CFG = _G.CAM_CFG or {}
	_G.CAM_CFG.FOV       = S.FOV
	_G.CAM_CFG.PullbackZ = S.PullbackZ
	_G.CAM_CFG.ShoulderX = S.ShoulderX
	_G.CAM_CFG.HeightY   = S.HeightY

	cc.Brightness = S.Brightness / 250
	Lighting.GlobalShadows = S.Shadows

	-- Fog / Atmosphere + ViewDistance
	captureAtmosphere()
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	if S.Fog then
		if atm then
			local distScale = math.clamp(1000 / math.max(300, S.ViewDistance), 0.75, 1.85)
			atm.Density = math.clamp((origAtmDensity or 0.30) * distScale, 0.12, 0.62)
			atm.Haze = origAtmHaze or atm.Haze
		end
		Lighting.FogEnd = S.ViewDistance
	else
		if atm then atm.Density = 0; atm.Haze = 0 end
		Lighting.FogEnd = 100000
	end

	if changedKey == nil or changedKey == "Particles" or changedKey == "PerformanceMode" then
		applyParticles()
	end
	if changedKey == nil or changedKey == "PostProcessing" or changedKey == "PerformanceMode" then
		applyPostProcessing()
	end
	if changedKey == nil or changedKey == "DynamicLights" or changedKey == "PerformanceMode" then
		applyDynamicLights()
	end
	if changedKey == nil or changedKey == "FoliageDetail" or changedKey == "PerformanceMode" then
		applyFoliageDetail()
	end
	if changedKey == nil or changedKey == "LowMaterials" or changedKey == "PerformanceMode" then
		applyLowMaterials()
	end
	applyFps()
	if changedKey == "AvatarRigMode" then
		local rigRem = RS:WaitForChild("HorrorGame"):WaitForChild("Remotes"):FindFirstChild("AvatarRigChange")
		if rigRem and rigRem:IsA("RemoteEvent") then
			rigRem:FireServer(math.clamp(math.floor(tonumber(S.AvatarRigMode) or 0), 0, 2))
		end
	end
end

-- Toggle Performance Mode Preset cleanly (snapshots & restores user preferences)
local PERF_KEYS = { "Shadows", "Rain", "Particles", "PostProcessing", "DynamicLights", "FoliageDetail", "LowMaterials", "ViewDistance" }
local function setPerformanceMode(on)
	S.PerformanceMode = on
	if on then
		if not prePerfSnapshot then
			prePerfSnapshot = {}
			for _, k in ipairs(PERF_KEYS) do prePerfSnapshot[k] = S[k] end
		end
		S.Shadows        = false
		S.Rain           = false
		S.Particles      = false
		S.PostProcessing = false
		S.DynamicLights  = false
		S.FoliageDetail  = false
		S.LowMaterials   = true
		S.ViewDistance   = 450
		S.ShowFPS        = true
	else
		if prePerfSnapshot then
			for _, k in ipairs(PERF_KEYS) do S[k] = prePerfSnapshot[k] end
			prePerfSnapshot = nil
		else
			for _, k in ipairs(PERF_KEYS) do S[k] = DEFAULTS[k] end
		end
	end
	apply("PerformanceMode")
end

---------------------------------------------------------------------------
-- Save / Load & Unstuck Remotes
---------------------------------------------------------------------------
local remotesFolder = RS:WaitForChild("HorrorGame"):WaitForChild("Remotes")
local remote = remotesFolder:WaitForChild("SettingsRemote", 15)
local function getUnstuckRemote()
	return remotesFolder:FindFirstChild("UnstuckRequest") or remotesFolder:FindFirstChild("Unstuck")
end

local saveQueued = false
local function save()
	if saveQueued or not remote then return end
	saveQueued = true
	task.delay(6.5, function()
		saveQueued = false
		S.Keybinds = Keybinds.overrides()
		pcall(function() remote:InvokeServer("save", S) end)
	end)
end

-- Multi-view refresh registry (keeps Hub SettingsGui AND Tab Inventory PageSettings 100% synced!)
local viewRefreshers = {}
local function refreshAllViews()
	for container, list in pairs(viewRefreshers) do
		if container and container.Parent then
			for _, fn in ipairs(list) do pcall(fn) end
		else
			viewRefreshers[container] = nil
		end
	end
end
_G.__settingsRefresh = refreshAllViews
_G.TLN_SaveSettings = save
_G.SetNarratorMuted = function(muted)
	S.MuteNarrator = muted == true
	apply("MuteNarrator")
	refreshAllViews()
	save()
end
_G.SetNarratorMode = function(modeIdx)
	S.NarratorMode = math.clamp(math.floor(tonumber(modeIdx) or 0), 0, 2)
	apply("NarratorMode")
	refreshAllViews()
	save()
end

-- Settings > CONTROLS: a changed key saves with the rest (SettingsService checks it)
local bindsLoading = false
Keybinds.Changed:Connect(function()
	S.Keybinds = Keybinds.overrides()
	refreshAllViews()
	if not bindsLoading then save() end
end)

task.spawn(function()
	if remote then
		local ok, data = pcall(function() return remote:InvokeServer("load") end)
		if ok and type(data) == "table" then
			for k, v in pairs(data) do
				if DEFAULTS[k] ~= nil and type(v) == type(DEFAULTS[k]) then
					S[k] = v
				end
			end
			if type(data.Keybinds) == "table" then
				bindsLoading = true
				Keybinds.load(data.Keybinds)
				bindsLoading = false
			end
		end
	end
	apply()
	refreshAllViews()
end)
apply()

---------------------------------------------------------------------------
-- Shared RE-Style Settings Builder (used by BOTH Hub Modal & Inventory Tab!)
---------------------------------------------------------------------------
local activeDragFn = nil
UIS.InputChanged:Connect(function(inp)
	if activeDragFn and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
		activeDragFn(inp.Position.X)
	end
end)
UIS.InputEnded:Connect(function(inp)
	if activeDragFn and (inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch) then
		activeDragFn = nil
		save()
	end
end)

local captureId, captureNote = nil, {}
local startCapture, stopCapture -- defined under the modal (they check whether a settings view is open)
local showKeybinds -- the keybinds page (below populateRESettings)
local function populateRESettings(scrollContainer, compact)
	-- Clear any previous dynamic children (keep UIListLayout/UIPadding if present)
	for _, c in ipairs(scrollContainer:GetChildren()) do
		if not c:IsA("UIListLayout") and not c:IsA("UIPadding") then
			c:Destroy()
		end
	end

	local layout = scrollContainer:FindFirstChildOfClass("UIListLayout") or Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 8)
	layout.Parent = scrollContainer

	local pad = scrollContainer:FindFirstChildOfClass("UIPadding") or Instance.new("UIPadding")
	pad.PaddingLeft   = UDim.new(0, compact and 10 or 4)
	pad.PaddingRight  = UDim.new(0, compact and 14 or 10)
	pad.PaddingTop    = UDim.new(0, compact and 6 or 4)
	pad.PaddingBottom = UDim.new(0, 14)
	pad.Parent = scrollContainer

	local myRefreshers = {}
	viewRefreshers[scrollContainer] = myRefreshers

	local order = 0
	local function nextOrder() order += 1; return order end

	local function addSection(title)
		local wrap = Instance.new("Frame")
		wrap.Name = "Sec_" .. title
		wrap.Size = UDim2.new(1, 0, 0, 50)
		wrap.BackgroundTransparency = 1
		wrap.LayoutOrder = nextOrder()
		wrap.Parent = scrollContainer

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, 0, 0, 26)
		lbl.Position = UDim2.new(0, 2, 1, -32)
		lbl.BackgroundTransparency = 1
		lbl.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold)
		lbl.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
		lbl.TextSize = 20
		lbl.TextColor3 = RE.SectionText
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Text = MK.track(title)
		lbl.Parent = wrap

		local line = Instance.new("Frame")
		line.Size = UDim2.new(1, 0, 0, 1)
		line.Position = UDim2.new(0, 0, 1, -1)
		line.BackgroundColor3 = RE.Rule
		line.BorderSizePixel = 0
		line.Parent = wrap
	end

	local function addSlider(key, labelText, minVal, maxVal, step, fmt)
		local h = 60
		local card = Instance.new("Frame")
		card.Name = "Row_" .. key
		card.Size = UDim2.new(1, 0, 0, h)
		card.BackgroundColor3 = RE.CardBg
		card.BorderColor3 = RE.CardBorder
		card.BorderSizePixel = 1
		card.LayoutOrder = nextOrder()
		card.Parent = scrollContainer

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(0.4, 0, 1, 0)
		lbl.Position = UDim2.fromOffset(20, 0)
		lbl.BackgroundTransparency = 1
		lbl.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Medium)
		lbl.TextSize = 19
		lbl.TextColor3 = RE.LabelText
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Text = labelText
		lbl.Parent = card

		local val = Instance.new("TextLabel")
		val.Name = "Value"
		val.Size = UDim2.new(0.1, -20, 1, 0)
		val.Position = UDim2.new(0.9, 0, 0, 0)
		val.BackgroundTransparency = 1
		val.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Medium)
		val.TextSize = 19
		val.TextColor3 = RE.ValueText
		val.TextXAlignment = Enum.TextXAlignment.Right
		val.Text = ""
		val.Parent = card

		local track = Instance.new("Frame")
		track.Name = "Track"
		track.Size = UDim2.new(0.46, 0, 0, 6)
		track.Position = UDim2.new(0.43, 0, 0.5, -3)
		track.BackgroundColor3 = RE.TrackBg
		track.BorderColor3 = RE.TrackBorder
		track.BorderSizePixel = 1
		track.Parent = card

		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.Size = UDim2.new(0, 0, 1, 0)
		fill.BackgroundColor3 = RE.TrackFill
		fill.BorderSizePixel = 0
		fill.Parent = track

		local thumb = Instance.new("Frame")
		thumb.Name = "Thumb"
		thumb.AnchorPoint = Vector2.new(0.5, 0.5)
		thumb.Size = UDim2.fromOffset(14, 28)
		thumb.Position = UDim2.new(0, 0, 0.5, 0)
		thumb.BackgroundColor3 = RE.ThumbBg
		thumb.BorderColor3 = RE.ThumbBorder
		thumb.BorderSizePixel = 1
		thumb.ZIndex = 3
		thumb.Parent = track

		local hit = Instance.new("TextButton")
		hit.Size = UDim2.new(0.48, 0, 1, 0)
		hit.Position = UDim2.new(0.42, 0, 0, 0)
		hit.BackgroundTransparency = 1
		hit.Text = ""
		hit.ZIndex = 4
		hit.Parent = card

		local function refresh()
			local v = S[key]
			local t = math.clamp((v - minVal) / (maxVal - minVal), 0, 1)
			fill.Size = UDim2.new(t, 0, 1, 0)
			thumb.Position = UDim2.new(t, 0, 0.5, 0)
			val.Text = string.format(fmt, v)
		end

		local function setFromX(x)
			if track.AbsoluteSize.X <= 1 then return end
			local t = math.clamp((x - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
			local v = minVal + t * (maxVal - minVal)
			v = math.floor(v / step + 0.5) * step
			v = math.clamp(v, minVal, maxVal)
			if S[key] ~= v then
				S[key] = v
				if key == "ViewDistance" and S.PerformanceMode then S.PerformanceMode = false end
				apply(key)
				refreshAllViews()
			end
		end

		hit.InputBegan:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
				playUi(UI_CLICK_SOUND, 0.18)
				activeDragFn = setFromX
				setFromX(inp.Position.X)
			end
		end)

		table.insert(myRefreshers, refresh)
		refresh()
	end

	local function addToggle(key, labelText, hintText, isMasterPerf)
		local hasHint = (not compact) and hintText and hintText ~= ""
		local h = hasHint and 74 or 60
		local card = Instance.new("Frame")
		card.Name = "Toggle_" .. key
		card.Size = UDim2.new(1, 0, 0, h)
		card.BackgroundColor3 = isMasterPerf and Color3.fromRGB(16, 16, 19) or RE.CardBg
		card.BorderColor3 = isMasterPerf and Color3.fromRGB(72, 72, 84) or RE.CardBorder
		card.BorderSizePixel = 1
		card.LayoutOrder = nextOrder()
		card.Parent = scrollContainer

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -160, 0, hasHint and 28 or h)
		lbl.Position = UDim2.fromOffset(20, hasHint and 9 or 0)
		lbl.BackgroundTransparency = 1
		lbl.Font = isMasterPerf and Enum.Font.RobotoCondensed or Enum.Font.RobotoCondensed
		lbl.TextSize = 19
		lbl.TextColor3 = isMasterPerf and RE.ValueText or RE.LabelText
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Text = labelText
		lbl.Parent = card

		if hasHint then
			local hl = Instance.new("TextLabel")
			hl.Size = UDim2.new(1, -160, 0, 22)
			hl.Position = UDim2.fromOffset(20, 39)
			hl.BackgroundTransparency = 1
			hl.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Medium)
			hl.TextSize = 16
			hl.TextColor3 = RE.HintText
			hl.TextXAlignment = Enum.TextXAlignment.Left
			hl.Text = hintText
			hl.Parent = card
		end

		local btn = Instance.new("TextButton")
		btn.Name = "Btn"
		btn.AnchorPoint = Vector2.new(1, 0.5)
		btn.Position = UDim2.new(1, -16, 0.5, 0)
		btn.Size = UDim2.fromOffset(112, 38)
		btn.BorderSizePixel = 1
		btn.AutoButtonColor = false
		btn.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold)
		btn.TextSize = 17
		btn.Parent = card

		local function refresh()
			local on = S[key] == true
			btn.Text = on and "ON" or "OFF"
			btn.TextColor3 = on and RE.OnText or RE.OffText
			btn.BackgroundColor3 = on and RE.OnBg or RE.OffBg
			btn.BorderColor3 = on and RE.OnBorder or RE.OffBorder
		end

		btn.MouseEnter:Connect(function() playUi(UI_HOVER_SOUND, 0.14) end)
		btn.Activated:Connect(function()
			playUi(UI_CLICK_SOUND, 0.28)
			if isMasterPerf then
				setPerformanceMode(not S.PerformanceMode)
			else
				S[key] = not S[key]
				if S.PerformanceMode and (key == "Shadows" or key == "Rain" or key == "Particles" or key == "PostProcessing" or key == "DynamicLights" or key == "FoliageDetail" or key == "LowMaterials") then
					S.PerformanceMode = false
				end
				apply(key)
			end
			refreshAllViews()
			save()
		end)

		table.insert(myRefreshers, refresh)
		refresh()
	end

	local function addAction(text, onClick)
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, 0, 0, 54)
		btn.BackgroundColor3 = RE.BtnBg
		btn.BorderColor3 = RE.BtnBorder
		btn.BorderSizePixel = 1
		btn.AutoButtonColor = false
		btn.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Medium)
		btn.TextSize = 18
		btn.TextColor3 = RE.BtnText
		btn.Text = text
		btn.LayoutOrder = nextOrder()
		btn.Parent = scrollContainer

		btn.MouseEnter:Connect(function()
			playUi(UI_HOVER_SOUND, 0.14)
			btn.BackgroundColor3 = RE.BtnHoverBg
			btn.BorderColor3 = RE.BtnHoverBdr
			btn.TextColor3 = RE.BtnHoverTxt
		end)
		btn.MouseLeave:Connect(function()
			btn.BackgroundColor3 = RE.BtnBg
			btn.BorderColor3 = RE.BtnBorder
			btn.TextColor3 = RE.BtnText
		end)
		btn.Activated:Connect(function()
			playUi(UI_CLICK_SOUND, 0.30)
			onClick(btn)
		end)
		return btn
	end

	local function addCycle(key, labelText, hintText, options)
		local hasHint = (not compact) and hintText and hintText ~= ""
		local h = hasHint and 74 or 60
		local card = Instance.new("Frame")
		card.Name = "Cycle_" .. key
		card.Size = UDim2.new(1, 0, 0, h)
		card.BackgroundColor3 = RE.CardBg
		card.BorderColor3 = RE.CardBorder
		card.BorderSizePixel = 1
		card.LayoutOrder = nextOrder()
		card.Parent = scrollContainer

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -400, 0, hasHint and 28 or h)
		lbl.Position = UDim2.fromOffset(20, hasHint and 9 or 0)
		lbl.BackgroundTransparency = 1
		lbl.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Medium)
		lbl.TextSize = 19
		lbl.TextColor3 = RE.LabelText
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Text = labelText
		lbl.Parent = card

		if hasHint then
			local hl = Instance.new("TextLabel")
			hl.Size = UDim2.new(1, -400, 0, 22)
			hl.Position = UDim2.fromOffset(20, 39)
			hl.BackgroundTransparency = 1
			hl.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Medium)
			hl.TextSize = 16
			hl.TextColor3 = RE.HintText
			hl.TextXAlignment = Enum.TextXAlignment.Left
			hl.Text = hintText
			hl.Parent = card
		end

		local btn = Instance.new("TextButton")
		btn.Name = "Btn"
		btn.AnchorPoint = Vector2.new(1, 0.5)
		btn.Position = UDim2.new(1, -16, 0.5, 0)
		btn.Size = UDim2.fromOffset(340, 38)
		btn.BorderSizePixel = 1
		btn.AutoButtonColor = false
		btn.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold)
		btn.TextSize = 17
		btn.BackgroundColor3 = RE.BtnBg
		btn.BorderColor3 = RE.BtnBorder
		btn.TextColor3 = RE.ValueText
		btn.Parent = card

		local function refresh()
			local idx = math.clamp(math.floor(tonumber(S[key]) or 0), 0, #options - 1)
			btn.Text = "\u{2039}   " .. tostring(options[idx + 1] or "") .. "   \u{203A}"
		end

		btn.MouseEnter:Connect(function()
			playUi(UI_HOVER_SOUND, 0.14)
			btn.BackgroundColor3 = RE.BtnHoverBg
			btn.BorderColor3 = RE.BtnHoverBdr
		end)
		btn.MouseLeave:Connect(function()
			btn.BackgroundColor3 = RE.BtnBg
			btn.BorderColor3 = RE.BtnBorder
		end)
		btn.Activated:Connect(function()
			playUi(UI_CLICK_SOUND, 0.28)
			local cur = math.clamp(math.floor(tonumber(S[key]) or 0), 0, #options - 1)
			S[key] = (cur + 1) % #options
			apply(key)
			refreshAllViews()
			save()
		end)

		table.insert(myRefreshers, refresh)
		refresh()
	end

	-- === BUILD ALL SECTIONS ===
	addSection("IF THE GAME IS SLOW")
	addToggle("PerformanceMode", "Fast mode", "Turns off the heavy effects. More frames per second.", true)

	-- the keys have their own page (showKeybinds)
	addSection("CONTROLS")
	local kbBtn = addAction("CHANGE THE KEYS  \u{203A}", function()
		if showKeybinds then showKeybinds(scrollContainer, compact) end
	end)
	local function kbRefresh()
		local n = 0
		for _ in pairs(Keybinds.overrides()) do n += 1 end
		kbBtn.Text = n > 0 and ("CHANGE THE KEYS  \u{00B7}  %d CHANGED  \u{203A}"):format(n) or "CHANGE THE KEYS  \u{203A}"
	end
	table.insert(myRefreshers, kbRefresh)
	kbRefresh()

	addSection("CAMERA")
	addToggle("AimFirst",    "First person when you aim", "On: you look through your sights. Off: third person. In War it is always on.")
	addSlider("FOV",         "How wide you see",  40, 110, 1,    "%.0f")
	addSlider("PullbackZ",   "Camera distance",   2.0, 12.0, 0.1, "%.1f")
	addSlider("ShoulderX",   "Camera to the side", 0.0, 4.0,  0.1, "%.1f")
	addSlider("HeightY",     "Camera height",     0.5, 3.0,  0.1, "%.1f")
	addSlider("Sensitivity", "Mouse speed",       0.25, 2.0, 0.05, "%.2fx")
	addToggle("InvertY",     "Flip up and down",  "Mouse up looks down.")
	addToggle("CameraShake", "Camera shake",      "When you shoot or get hit.")

	addSection("SOUND")
	addSlider("MasterVolume", "Volume", 0, 100, 1, "%d%%")
	addSlider("MusicVolume", "Music", 0, 100, 1, "%d%%")
	addToggle("MuteNarrator", "Mute the radio voices", "You still see what they say.")
	addCycle("NarratorMode", "Who talks to you", "The voices you hear while you are out.", {
		"BOTH",
		"THE BROADCASTER",
		"THE ORACLE",
	})

	addSection("PICTURE")
	addSlider("Brightness",   "Brightness",     -50, 50,   1,  "%+d")
	addSlider("ViewDistance", "How far you see", 300, 1200, 50, "%d")
	addToggle("Shadows",        "Shadows",        "Turn this off first if the game is slow.")
	addToggle("Fog",            "Fog",            "")
	addToggle("Particles",      "Smoke and sparks", "")
	addToggle("Rain",           "Rain",           "")
	addToggle("PostProcessing", "Lens effects",   "Bloom, blur and sun rays.")
	addToggle("DynamicLights",  "Street lights",  "Your flashlight always works.")
	addToggle("FoliageDetail",  "Extra trees and grass", "")
	addToggle("LowMaterials",   "Simple surfaces", "Plain walls and floors. Faster.")

	addSection("ON SCREEN")
	addToggle("HitNumbers", "Damage numbers", "Numbers, combo count and flashes when you hit.")
	addToggle("ShowFPS", "Show frames per second", "In the corner, with your ping.")
	if IS_LOBBY then
		addToggle("LandmarkPins", "Signs over places", "Shows where the shop, the shrine and the workbench are.")
	end

	addSection("YOUR BODY")
	addCycle("AvatarRigMode", "Body type", IS_LOBBY and "Changes right away." or "Changes the next time you spawn.", {
		"AUTOMATIC",
		"R15 (NEW)",
		"R6 (CLASSIC)",
	})

	addSection("HELP")
	addAction("RESET THE CAMERA", function()
		for k, v in pairs(CAM_DEFAULTS) do S[k] = v end
		apply()
		refreshAllViews()
		save()
	end)
	addAction("RESET EVERYTHING", function()
		prePerfSnapshot = nil
		Keybinds.resetAll()
		for k, v in pairs(DEFAULTS) do S[k] = v end
		apply()
		refreshAllViews()
		save()
	end)
	local unstuckBusy = false
	addAction("I AM STUCK", function(btn)
		if unstuckBusy then return end
		local uRem = getUnstuckRemote()
		if not uRem then
			btn.Text = "NOT POSSIBLE HERE"
			task.delay(2, function() if btn.Parent then btn.Text = "I AM STUCK" end end)
			return
		end
		unstuckBusy = true
		uRem:FireServer()
		btn.Text = "MOVING YOU. WAIT 30 SECONDS"
		task.delay(30, function()
			unstuckBusy = false
			if btn.Parent then btn.Text = "I AM STUCK" end
		end)
	end)
end

_G.PopulateRESettings = populateRESettings

-- Settings > CONTROLS > CHANGE THE KEYS (Nov 28 2026): the key list, as its own page in the same
-- panel (F1 window or the inventory's Settings tab). Click a key, then press the new one; ESC
-- cancels. A key another action already uses swaps over.
showKeybinds = function(scrollContainer, compact, own)
	if captureId and stopCapture then stopCapture() end
	for _, c in ipairs(scrollContainer:GetChildren()) do
		if not c:IsA("UIListLayout") and not c:IsA("UIPadding") then c:Destroy() end
	end
	if scrollContainer:IsA("ScrollingFrame") then scrollContainer.CanvasPosition = Vector2.zero end
	local myRefreshers = {}
	viewRefreshers[scrollContainer] = myRefreshers
	local order = 0
	local function nextOrder() order += 1; return order end

	-- the F1 window's subtitle says where you are
	local sub = nil
	local panel = scrollContainer:FindFirstAncestor("REPanel")
	if panel then
		for _, d in ipairs(panel:GetDescendants()) do
			if d:IsA("TextLabel") and (d:GetAttribute("TLN_SubWas") or d.Text == "SYSTEM / CAMERA / PERFORMANCE") then sub = d break end
		end
	end
	if sub then
		if not sub:GetAttribute("TLN_SubWas") then sub:SetAttribute("TLN_SubWas", sub.Text) end
		sub.Text = "SYSTEM / CONTROLS / KEYBINDS"
	end

	-- same look as the Settings sections and buttons
	local function addSection(title)
		local wrap = Instance.new("Frame")
		wrap.Name = "Sec_" .. title
		wrap.Size = UDim2.new(1, 0, 0, 50)
		wrap.BackgroundTransparency = 1
		wrap.LayoutOrder = nextOrder()
		wrap.Parent = scrollContainer
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, 0, 0, 26)
		lbl.Position = UDim2.new(0, 2, 1, -32)
		lbl.BackgroundTransparency = 1
		lbl.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold)
		lbl.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
		lbl.TextSize = 20
		lbl.TextColor3 = RE.SectionText
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Text = MK.track(title)
		lbl.Parent = wrap
		local line = Instance.new("Frame")
		line.Size = UDim2.new(1, 0, 0, 1)
		line.Position = UDim2.new(0, 0, 1, -1)
		line.BackgroundColor3 = RE.Rule
		line.BorderSizePixel = 0
		line.Parent = wrap
	end

	local function addButton(text, onClick)
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, 0, 0, 54)
		btn.BackgroundColor3 = RE.BtnBg
		btn.BorderColor3 = RE.BtnBorder
		btn.BorderSizePixel = 1
		btn.AutoButtonColor = false
		btn.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Medium)
		btn.TextSize = 18
		btn.TextColor3 = RE.BtnText
		btn.Text = text
		btn.LayoutOrder = nextOrder()
		btn.Parent = scrollContainer
		btn.MouseEnter:Connect(function()
			playUi(UI_HOVER_SOUND, 0.14)
			btn.BackgroundColor3 = RE.BtnHoverBg
			btn.BorderColor3 = RE.BtnHoverBdr
			btn.TextColor3 = RE.BtnHoverTxt
		end)
		btn.MouseLeave:Connect(function()
			btn.BackgroundColor3 = RE.BtnBg
			btn.BorderColor3 = RE.BtnBorder
			btn.TextColor3 = RE.BtnText
		end)
		btn.Activated:Connect(function()
			playUi(UI_CLICK_SOUND, 0.30)
			onClick(btn)
		end)
		return btn
	end

	local function addNote(text)
		local card = Instance.new("Frame")
		card.Name = "ControlsNote"
		card.Size = UDim2.new(1, 0, 0, 0)
		card.AutomaticSize = Enum.AutomaticSize.Y
		card.BackgroundColor3 = RE.CardBg
		card.BorderColor3 = RE.CardBorder
		card.BorderSizePixel = 1
		card.LayoutOrder = nextOrder()
		card.Parent = scrollContainer
		local p = Instance.new("UIPadding")
		p.PaddingLeft, p.PaddingRight = UDim.new(0, 10), UDim.new(0, 10)
		p.PaddingTop, p.PaddingBottom = UDim.new(0, 6), UDim.new(0, 6)
		p.Parent = card
		local l = Instance.new("TextLabel")
		l.Size = UDim2.new(1, 0, 0, 0)
		l.AutomaticSize = Enum.AutomaticSize.Y
		l.BackgroundTransparency = 1
		l.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Medium)
		l.TextSize = 16
		l.TextColor3 = RE.HintText
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.TextWrapped = true
		l.Text = text
		l.Parent = card
	end

	local function addKeybind(a)
		local card = Instance.new("Frame")
		card.Name = "Key_" .. a.id
		card.Size = UDim2.new(1, 0, 0, 56)
		card.BackgroundColor3 = RE.CardBg
		card.BorderColor3 = RE.CardBorder
		card.BorderSizePixel = 1
		card.LayoutOrder = nextOrder()
		card.Parent = scrollContainer

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -420, 1, 0)
		lbl.Position = UDim2.fromOffset(20, 0)
		lbl.BackgroundTransparency = 1
		lbl.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Medium)
		lbl.TextSize = 19
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextTruncate = Enum.TextTruncate.AtEnd
		lbl.Text = a.label
		lbl.Parent = card

		-- the kit's key cap, as a button
		local cap = KeyCapUI.make(card, Keybinds.keyName(a.id), 34, { button = true })
		cap.AnchorPoint = Vector2.new(1, 0.5)
		cap.Position = UDim2.new(1, -16, 0.5, 0)
		local outline = cap:FindFirstChild("Outline")

		local note = Instance.new("TextLabel")
		note.AnchorPoint = Vector2.new(1, 0.5)
		note.Size = UDim2.fromOffset(280, 24)
		note.BackgroundTransparency = 1
		note.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Medium)
		note.TextSize = 16
		note.TextColor3 = RE.HintText
		note.TextXAlignment = Enum.TextXAlignment.Right
		note.Text = ""
		note.Parent = card

		local hover = false
		local function refresh()
			local waiting = captureId == a.id
			KeyCapUI.relabel(cap, waiting and "PRESS A KEY" or Keybinds.keyName(a.id))
			if outline then outline.Color = (waiting or hover) and RE.BtnHoverBdr or KeyCapUI.CAP_STROKE end
			lbl.TextColor3 = Keybinds.isDefault(a.id) and RE.LabelText or RE.ValueText
			note.Position = UDim2.new(1, -(cap.Size.X.Offset + 16), 0.5, 0)
			local n = captureNote[a.id]
			note.Text = (n and os.clock() < n.t) and n.text or ""
		end
		cap.MouseEnter:Connect(function() hover = true; playUi(UI_HOVER_SOUND, 0.14); refresh() end)
		cap.MouseLeave:Connect(function() hover = false; refresh() end)
		cap.Activated:Connect(function()
			playUi(UI_CLICK_SOUND, 0.28)
			if captureId == a.id then stopCapture() elseif startCapture then startCapture(a.id) end
		end)
		table.insert(myRefreshers, refresh)
		refresh()
	end

	if not own then addButton("\u{2039}  BACK TO SETTINGS", function()
		if captureId and stopCapture then stopCapture() end
		if sub then sub.Text = sub:GetAttribute("TLN_SubWas") or sub.Text end
		populateRESettings(scrollContainer, compact)
	end) end
	for i, g in ipairs(Keybinds.GROUPS) do
		addSection(g)
		if i == 1 then
			addNote("Click a key, then press the new one. BACKSPACE cancels.   Always the same: " .. Keybinds.FIXED)
		end
		for _, a in ipairs(Keybinds.ACTIONS) do
			if a.group == g then addKeybind(a) end
		end
	end
	addSection("RESET")
	addButton("RESET THE KEYS", function() Keybinds.resetAll() end)
end

---------------------------------------------------------------------------
-- Hub / F1 Modal Window (Exact RE Inventory Visual Style!)
---------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "SettingsGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 60
gui.Enabled = false
gui:SetAttribute("ManagedByLobby", true)
gui.Parent = pg


-- key capture for Settings > CONTROLS: the next key press becomes the binding
local captureConn = nil
stopCapture = function()
	captureId = nil
	if captureConn then captureConn:Disconnect(); captureConn = nil end
	-- actions stay muted until this key press has reached every other script
	task.delay(0.15, function() if not captureId then Keybinds.capturing = false end end)
	refreshAllViews()
end
startCapture = function(id)
	if captureConn then captureConn:Disconnect(); captureConn = nil end
	captureId = id
	Keybinds.capturing = true
	refreshAllViews()
	captureConn = UIS.InputBegan:Connect(function(inp)
		if inp.UserInputType ~= Enum.UserInputType.Keyboard then return end
		if not (gui.Enabled or _G.INVENTORY_OPEN == true or _G.HUB_TAB == "SETTINGS") then stopCapture() return end
		local name = inp.KeyCode.Name
		if name == "Escape" or name == "Backspace" then stopCapture() return end
		if not Keybinds.allowed(name) then
			captureNote[id] = { text = KeyCapUI.label(name) .. " IS RESERVED", t = os.clock() + 2.5 }
			refreshAllViews()
			task.delay(2.6, refreshAllViews)
			return
		end
		local ok, other = Keybinds.set(id, name)
		if ok and other then
			local b = Keybinds.byId[other]
			local short = string.upper(b.label:match("^[^·(]+") or b.label):gsub("%s+$", "")
			captureNote[id] = { text = "SWAPPED WITH " .. short, t = os.clock() + 3 }
			task.delay(3.1, refreshAllViews)
		end
		playUi(UI_CLICK_SOUND, 0.3)
		stopCapture()
	end)
end

local dim = Instance.new("Frame")
dim.Size = UDim2.fromScale(1, 1)
dim.BackgroundColor3 = Color3.fromRGB(6, 6, 8)
dim.BackgroundTransparency = 0.08
dim.BorderSizePixel = 0
dim.Active = true
dim.Parent = gui

local panel = Instance.new("Frame")
panel.Name = "REPanel"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromOffset(1920, 1080)
panel.BackgroundTransparency = 1
panel.Parent = gui

local panelScale = Instance.new("UIScale")
panelScale.Parent = panel
local function rescale()
	local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	panelScale.Scale = math.min(vp.X / 1920, vp.Y / 1080)
end
rescale()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)

local hTitle = Instance.new("TextLabel")
hTitle.Size = UDim2.fromOffset(800, 60)
hTitle.Position = UDim2.fromOffset(150, 50)
hTitle.BackgroundTransparency = 1
hTitle.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
hTitle.TextSize = 32
hTitle.TextColor3 = RE.ValueText
hTitle.TextXAlignment = Enum.TextXAlignment.Left
hTitle.Text = MK.track("SETTINGS")
hTitle.Parent = panel
local hAccent = Instance.new("Frame")
hAccent.Size = UDim2.fromOffset(150, 4)
hAccent.Position = UDim2.fromOffset(150, 108)
hAccent.BackgroundColor3 = RE.HeaderLine
hAccent.BorderSizePixel = 0
hAccent.Parent = panel
local hRule = Instance.new("Frame")
hRule.Size = UDim2.fromOffset(1620, 1)
hRule.Position = UDim2.fromOffset(150, 111)
hRule.BackgroundColor3 = RE.SectionText
hRule.BackgroundTransparency = 0.75
hRule.BorderSizePixel = 0
hRule.Parent = panel

local onClose
local function close()
	if not gui.Enabled then return end
	gui.Enabled = false
	activeDragFn = nil
	if _G.ApplyMouseMode then pcall(_G.ApplyMouseMode) end
	save()
	local cb = onClose; onClose = nil
	if cb then cb() end
end

local scroll = Instance.new("ScrollingFrame")
scroll.Name = "REScroll"
scroll.Position = UDim2.fromOffset(150, 140)
scroll.Size = UDim2.fromOffset(1620, 825)
scroll.BackgroundTransparency = 1
scroll.BorderSizePixel = 0
-- Settings scroll (Dec 19 2026, Alex): a clear vertical scrollbar; the list only scrolls up/down
scroll.ScrollBarThickness = 9
scroll.ScrollBarImageColor3 = Color3.fromRGB(205, 192, 160)
scroll.ScrollBarImageTransparency = 0.05
scroll.ScrollingDirection = Enum.ScrollingDirection.Y
scroll.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
scroll.ElasticBehavior = Enum.ElasticBehavior.Never
scroll.ScrollingEnabled = true
scroll.Active = true
do
	local track = Instance.new("Frame")
	track.Name = "REScrollTrack"
	track.Position = UDim2.fromOffset(1761, 140)
	track.Size = UDim2.fromOffset(9, 825)
	track.BackgroundColor3 = Color3.fromRGB(34, 33, 38)
	track.BackgroundTransparency = 0.15
	track.BorderSizePixel = 0
	track.ZIndex = 0
	track.Parent = panel
end
scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
scroll.CanvasSize = UDim2.new()
scroll.Parent = panel

populateRESettings(scroll, false)

-- Footer Bar (exact Inventory FooterS style!)
local fLine = Instance.new("Frame")
fLine.Size = UDim2.fromOffset(1620, 1)
fLine.Position = UDim2.fromOffset(150, 985)
fLine.BackgroundColor3 = RE.SectionText
fLine.BackgroundTransparency = 0.75
fLine.BorderSizePixel = 0
fLine.Parent = panel
local backCap = KeyCapUI.make(panel, "Tab", 34, { button = true })
backCap.Position = UDim2.fromOffset(150, 1000)
backCap.Activated:Connect(function() playUi(UI_CLICK_SOUND, 0.25); close() end)
local backText = Instance.new("TextLabel")
backText.Size = UDim2.fromOffset(200, 34)
backText.Position = UDim2.fromOffset(150 + backCap.Size.X.Offset + 12, 1000)
backText.BackgroundTransparency = 1
backText.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Medium)
backText.TextSize = 18
backText.TextColor3 = RE.LabelText
backText.TextXAlignment = Enum.TextXAlignment.Left
backText.Text = "BACK"
backText.Parent = panel

_G.OpenSettings = function(cb)
	onClose = cb
	dim.BackgroundTransparency = _G.MENU_OPEN and 0 or 0.08 -- the title screen does not shine through
	refreshAllViews()
	gui.Enabled = true
	UIS.MouseBehavior = Enum.MouseBehavior.Default
	UIS.MouseIconEnabled = true
	panel.Position = UDim2.new(0.5, 0, 0.5, 14)
	TweenService:Create(panel, TweenInfo.new(0.20, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		Position = UDim2.fromScale(0.5, 0.5),
	}):Play()
end
_G.CloseSettings = close
_G.OpenKeybinds = function(cb) -- CONTROLS in the main menu: only the keys
	_G.OpenSettings(function()
		hTitle.Text = MK.track("SETTINGS")
		populateRESettings(scroll, false)
		if cb then cb() end
	end)
	hTitle.Text = MK.track("CONTROLS")
	showKeybinds(scroll, false, true)
end

RunService:BindToRenderStep("TLN_SettingsCursor", Enum.RenderPriority.Last.Value, function()
	if gui.Enabled then
		UIS.MouseBehavior = Enum.MouseBehavior.Default
		UIS.MouseIconEnabled = true
	end
end)

UIS.InputBegan:Connect(function(i, processed)
	if gui.Enabled and not Keybinds.capturing and i.KeyCode == Enum.KeyCode.Tab then
		task.defer(close) -- after the screen underneath has seen the key
	elseif gui.Enabled and not Keybinds.capturing and (i.KeyCode == Enum.KeyCode.Escape or i.KeyCode == Enum.KeyCode.Backspace or i.KeyCode == Enum.KeyCode.ButtonB) then
		close()
	elseif not processed and i.KeyCode == Enum.KeyCode.F1 and not _G.MENU_OPEN then
		if gui.Enabled then close() elseif _G.HUB_OPEN == true and _G.OpenLobbyHub then _G.OpenLobbyHub("SETTINGS") else _G.OpenSettings() end
	end
end)

-- (road 1) Dec 24 2026: the Highway's notes and endings

-- (menu 2) Dec 25 2026

-- (menu 3) Dec 25 2026

-- (aim 1) Dec 25 2026

-- (order 1) Dec 26 2026

-- (rig 1) Jan 1 2027

-- (music 1) Jan 2 2027
