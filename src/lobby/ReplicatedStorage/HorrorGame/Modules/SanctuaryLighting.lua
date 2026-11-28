--!nocheck
-- SanctuaryLighting (ModuleScript, ReplicatedStorage.HorrorGame.Modules): the misty temple look from
-- Alex's reference shots (Nov 13 2026), shared by the lobby and the Ward.
--   Warm sepia fog that swallows the distance, a low golden sun, god rays through the trees,
--   soft bloom, desaturated greens.
--
--   local SL = require(path.SanctuaryLighting)
--   SL.apply("Sanctuary")   -- golden-hour mist (lobby)
--   SL.apply("WardDusk")    -- same mist, dusk and darker for the Ward's horror
--   SL.restore()            -- back to whatever was there before the first apply()
-- The previous values are saved once as attributes on Lighting (Prev_*), so restore() is safe
-- to call after a Studio session or a server restart.
local Lighting = game:GetService("Lighting")

local SL = {}

local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

SL.PRESETS = {
	Sanctuary = {
		Lighting = {
			ClockTime = 16.8, Brightness = 2.2, ExposureCompensation = 0.1,
			Ambient = rgb(70, 62, 50), OutdoorAmbient = rgb(128, 112, 88),
			ColorShift_Top = rgb(255, 214, 160), ColorShift_Bottom = rgb(70, 56, 40),
			EnvironmentDiffuseScale = 0.6, EnvironmentSpecularScale = 0.5,
			GlobalShadows = true, ShadowSoftness = 0.4, GeographicLatitude = 35,
		},
		Atmosphere = { Density = 0.42, Offset = 0.25, Color = rgb(199, 172, 128), Decay = rgb(122, 98, 64), Glare = 0.6, Haze = 2.4 },
		ColorCorrection = { Brightness = 0.0, Contrast = 0.08, Saturation = -0.18, TintColor = rgb(255, 236, 205) },
		Bloom = { Intensity = 0.6, Size = 28, Threshold = 1.2 },
		SunRays = { Intensity = 0.08, Spread = 0.6 },
		DepthOfField = { FarIntensity = 0.25, FocusDistance = 60, InFocusRadius = 60, NearIntensity = 0 },
	},
	-- The lobby at night (Alex, Nov 17): foggy dark, not pitch black. Cool grey mist, moonlight,
	-- the shrine and lanterns carry the warmth. (Nov 23: Alex asked for less brightness overall.)
	SanctuaryNight = {
		Lighting = {
			ClockTime = 0.8, Brightness = 0.85, ExposureCompensation = -0.3,
			Ambient = rgb(30, 32, 40), OutdoorAmbient = rgb(50, 53, 64),
			ColorShift_Top = rgb(150, 160, 190), ColorShift_Bottom = rgb(24, 24, 30),
			EnvironmentDiffuseScale = 0.45, EnvironmentSpecularScale = 0.3,
			GlobalShadows = true, ShadowSoftness = 0.6, GeographicLatitude = 35,
		},
		Atmosphere = { Density = 0.56, Offset = 0.3, Color = rgb(58, 61, 70), Decay = rgb(30, 32, 40), Glare = 0, Haze = 3.0 },
		ColorCorrection = { Brightness = -0.04, Contrast = 0.1, Saturation = -0.3, TintColor = rgb(222, 226, 238) },
		Bloom = { Intensity = 0.35, Size = 24, Threshold = 1.5 },
		SunRays = { Intensity = 0, Spread = 0.4 },
		DepthOfField = { FarIntensity = 0.25, FocusDistance = 60, InFocusRadius = 60, NearIntensity = 0 },
	},
	-- Brighter dawn mood (Nov 26): the Sanctuary at early morning instead of deep
	-- night - warm golden sunrise light, lighter mist, more exposure. Same temple
	-- atmosphere, just friendlier for players who found the night too dark.
	SanctuaryDawn = {
		Lighting = {
			ClockTime = 6.1, Brightness = 2.0, ExposureCompensation = 0.15,
			Ambient = rgb(90, 84, 78), OutdoorAmbient = rgb(150, 140, 125),
			ColorShift_Top = rgb(255, 214, 170), ColorShift_Bottom = rgb(80, 70, 60),
			EnvironmentDiffuseScale = 0.6, EnvironmentSpecularScale = 0.5,
			GlobalShadows = true, ShadowSoftness = 0.5, GeographicLatitude = 35,
		},
		Atmosphere = { Density = 0.44, Offset = 0.25, Color = rgb(210, 180, 140), Decay = rgb(130, 105, 70), Glare = 0.5, Haze = 2.2 },
		ColorCorrection = { Brightness = 0.02, Contrast = 0.08, Saturation = -0.12, TintColor = rgb(255, 238, 210) },
		Bloom = { Intensity = 0.5, Size = 26, Threshold = 1.3 },
		SunRays = { Intensity = 0.1, Spread = 0.6 },
		DepthOfField = { FarIntensity = 0.25, FocusDistance = 60, InFocusRadius = 60, NearIntensity = 0 },
	},
	-- The Ward: the same sepia mist, at night now (ClockTime 1.2 since Nov 21). Nov 23: Alex asked
	-- for less brightness overall, so exposure, ambient, haze glow and bloom all came down.
	WardDusk = {
		Lighting = {
			ClockTime = 1.2, Brightness = 0.9, ExposureCompensation = -0.45,
			Ambient = rgb(30, 27, 25), OutdoorAmbient = rgb(58, 50, 42),
			ColorShift_Top = rgb(255, 176, 120), ColorShift_Bottom = rgb(40, 32, 28),
			EnvironmentDiffuseScale = 0.45, EnvironmentSpecularScale = 0.4,
			GlobalShadows = true, ShadowSoftness = 0.5, GeographicLatitude = 35,
		},
		Atmosphere = { Density = 0.48, Offset = 0.2, Color = rgb(110, 92, 72), Decay = rgb(58, 45, 32), Glare = 0.15, Haze = 2.6 },
		ColorCorrection = { Brightness = -0.06, Contrast = 0.12, Saturation = -0.28, TintColor = rgb(255, 228, 196) },
		Bloom = { Intensity = 0.4, Size = 26, Threshold = 1.3 },
		SunRays = { Intensity = 0.06, Spread = 0.5 },
		DepthOfField = { FarIntensity = 0.2, FocusDistance = 50, InFocusRadius = 50, NearIntensity = 0 },
	},
}

local CLASSES = { Atmosphere = "Atmosphere", ColorCorrection = "ColorCorrectionEffect", Bloom = "BloomEffect",
	SunRays = "SunRaysEffect", DepthOfField = "DepthOfFieldEffect" }

local function effect(key)
	local cls = CLASSES[key]
	local name = "Sanctuary" .. key
	local e = Lighting:FindFirstChild(name)
	if not e then
		-- reuse an existing effect of that class so we don't stack two colour grades
		for _, c in ipairs(Lighting:GetChildren()) do
			if c.ClassName == cls and not c:GetAttribute("SanctuaryOwned") then e = c break end
		end
	end
	if not e then
		e = Instance.new(cls)
		e.Name = name
		e:SetAttribute("SanctuaryOwned", true)
		e.Parent = Lighting
	end
	return e
end

local function snapshot()
	if Lighting:GetAttribute("Prev_Saved") then return end
	for k in pairs(SL.PRESETS.Sanctuary.Lighting) do
		local ok, v = pcall(function() return Lighting[k] end)
		if ok then Lighting:SetAttribute("Prev_" .. k, v) end
	end
	for key, cls in pairs(CLASSES) do
		local e
		for _, c in ipairs(Lighting:GetChildren()) do if c.ClassName == cls then e = c break end end
		if e then
			for prop in pairs(SL.PRESETS.Sanctuary[key]) do
				local ok, v = pcall(function() return e[prop] end)
				if ok then e:SetAttribute("Prev_" .. prop, v) end
			end
			if e:IsA("PostEffect") then e:SetAttribute("Prev_Enabled", e.Enabled) end
		end
	end
	Lighting:SetAttribute("Prev_Saved", true)
end

function SL.apply(name)
	local p = SL.PRESETS[name or "Sanctuary"]
	assert(p, "no preset " .. tostring(name))
	snapshot()
	pcall(function() Lighting.Technology = Enum.Technology.Future end)
	for k, v in pairs(p.Lighting) do pcall(function() Lighting[k] = v end) end
	for key in pairs(CLASSES) do
		local e = effect(key)
		for prop, v in pairs(p[key]) do pcall(function() e[prop] = v end) end
		if e:IsA("PostEffect") then e.Enabled = true end
	end
	Lighting:SetAttribute("SanctuaryPreset", name or "Sanctuary")
	return true
end

function SL.restore()
	if not Lighting:GetAttribute("Prev_Saved") then return false end
	for k in pairs(SL.PRESETS.Sanctuary.Lighting) do
		local v = Lighting:GetAttribute("Prev_" .. k)
		if v ~= nil then pcall(function() Lighting[k] = v end) end
	end
	for _, e in ipairs(Lighting:GetChildren()) do
		if e:GetAttribute("SanctuaryOwned") then
			e:Destroy()
		else
			for prop, v in pairs(e:GetAttributes()) do
				local real = prop:match("^Prev_(.+)$")
				if real then pcall(function() e[real] = v end) end
			end
		end
	end
	Lighting:SetAttribute("SanctuaryPreset", nil)
	return true
end

return SL
