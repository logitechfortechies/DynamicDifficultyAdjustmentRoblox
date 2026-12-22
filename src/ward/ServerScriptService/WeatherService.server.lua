-- WeatherService (server, both places): Advanced dynamic Japanese horror weather controller.
-- Replicates synchronized weather presets, intensity, wind, fog/atmosphere, and synced 3D lightning strikes
-- via ReplicatedStorage.Weather so every survivor in the server experiences the exact same storm.

local RS = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local HG = RS:WaitForChild("HorrorGame")
local PlaceConfig = require(HG:WaitForChild("Modules"):WaitForChild("PlaceConfig"))
local IS_LOBBY = PlaceConfig.isLobby()

local weatherFolder = RS:FindFirstChild("Weather") or Instance.new("Folder")
weatherFolder.Name = "Weather"
weatherFolder.Parent = RS

local stateVal = weatherFolder:FindFirstChild("State") or Instance.new("StringValue")
stateVal.Name = "State"
stateVal.Parent = weatherFolder

local strikeRemote = weatherFolder:FindFirstChild("LightningStrike") or Instance.new("RemoteEvent")
strikeRemote.Name = "LightningStrike"
strikeRemote.Parent = weatherFolder

local PRESETS = IS_LOBBY and {
	{
		name = "GoldenMist", weight = 3, dur = { 95, 145 },
		rainRate = 220, wind = Vector3.new(4, 0, 2),
		clock = 17.55, bright = 1.85, exposure = -0.25,
		atmDensity = 0.38, atmHaze = 2.0, atmColor = Color3.fromRGB(145, 118, 88), atmDecay = Color3.fromRGB(48, 38, 32),
		fogEnd = 520, lightning = false, kegare = 0,
	},
	{
		name = "TwilightRain", weight = 3, dur = { 90, 140 },
		rainRate = 1150, wind = Vector3.new(10, 0, 5),
		clock = 18.25, bright = 1.45, exposure = -0.32,
		atmDensity = 0.44, atmHaze = 2.6, atmColor = Color3.fromRGB(58, 66, 86), atmDecay = Color3.fromRGB(22, 26, 36),
		fogEnd = 390, lightning = false, kegare = 0,
	},
	{
		name = "MountainStorm", weight = 2, dur = { 75, 115 },
		rainRate = 2150, wind = Vector3.new(22, 0, 11),
		clock = 19.6, bright = 1.25, exposure = -0.38,
		atmDensity = 0.50, atmHaze = 3.2, atmColor = Color3.fromRGB(36, 44, 62), atmDecay = Color3.fromRGB(14, 18, 28),
		fogEnd = 300, lightning = true, kegare = 0,
	},
	{
		name = "ShrineFog", weight = 2, dur = { 75, 115 },
		rainRate = 180, wind = Vector3.new(3, 0, 2),
		clock = 18.0, bright = 1.55, exposure = -0.30,
		atmDensity = 0.56, atmHaze = 3.6, atmColor = Color3.fromRGB(92, 96, 106), atmDecay = Color3.fromRGB(32, 34, 42),
		fogEnd = 220, lightning = false, kegare = 0,
	},
} or {
	{
		name = "NightDrizzle", weight = 3, dur = { 90, 140 },
		rainRate = 480, wind = Vector3.new(6, 0, 3),
		clock = 6.2, bright = 2.1, exposure = 0.05, -- dawn (Alex Dec 19: "brighter, like dawn")
		atmDensity = 0.34, atmHaze = 1.8, atmColor = Color3.fromRGB(176, 160, 162), atmDecay = Color3.fromRGB(104, 92, 104),
		fogEnd = 620, lightning = false, kegare = 0,
	},
	{
		name = "SteadyRain", weight = 3, dur = { 95, 145 },
		rainRate = 1350, wind = Vector3.new(12, 0, 6),
		clock = 6.35, bright = 1.95, exposure = 0.0,
		atmDensity = 0.38, atmHaze = 2.2, atmColor = Color3.fromRGB(150, 150, 164), atmDecay = Color3.fromRGB(88, 88, 102),
		fogEnd = 540, lightning = false, kegare = 0,
	},
	{
		name = "HeavyStorm", weight = 2, dur = { 75, 115 },
		rainRate = 2400, wind = Vector3.new(26, 0, 12),
		clock = 6.05, bright = 1.65, exposure = -0.08,
		atmDensity = 0.44, atmHaze = 2.8, atmColor = Color3.fromRGB(116, 120, 138), atmDecay = Color3.fromRGB(62, 66, 82),
		fogEnd = 430, lightning = true, kegare = 0,
	},
	{
		name = "DenseFog", weight = 2, dur = { 70, 110 },
		rainRate = 200, wind = Vector3.new(4, 0, 2),
		clock = 6.45, bright = 1.9, exposure = 0.0,
		atmDensity = 0.52, atmHaze = 3.4, atmColor = Color3.fromRGB(176, 172, 176), atmDecay = Color3.fromRGB(116, 110, 114),
		fogEnd = 300, lightning = false, kegare = 0,
	},
	{
		name = "KegareMist", weight = 1, dur = { 65, 95 },
		rainRate = 650, wind = Vector3.new(10, 0, -8),
		clock = 6.0, bright = 1.7, exposure = -0.05,
		atmDensity = 0.46, atmHaze = 3.0, atmColor = Color3.fromRGB(164, 104, 118), atmDecay = Color3.fromRGB(92, 50, 64),
		fogEnd = 380, lightning = true, kegare = 1,
	},
}

local rng = Random.new()
local current = PRESETS[1]

local function pickNext()
	local total = 0
	for _, p in ipairs(PRESETS) do
		if p ~= current then total += p.weight end
	end
	local roll = rng:NextNumber(0, total)
	local acc = 0
	for _, p in ipairs(PRESETS) do
		if p ~= current then
			acc += p.weight
			if roll <= acc then return p end
		end
	end
	return PRESETS[1]
end

local function applyPreset(p, transitionSec)
	current = p
	stateVal.Value = p.name
	weatherFolder:SetAttribute("WeatherName", p.name)
	weatherFolder:SetAttribute("RainRate", p.rainRate)
	weatherFolder:SetAttribute("WindX", p.wind.X)
	weatherFolder:SetAttribute("WindZ", p.wind.Z)
	weatherFolder:SetAttribute("Lightning", p.lightning)
	weatherFolder:SetAttribute("KegareTint", p.kegare)
	weatherFolder:SetAttribute("FogEnd", p.fogEnd)
	weatherFolder:SetAttribute("AtmDensity", p.atmDensity)

	-- Smoothly tween server Lighting & Atmosphere (respects EventDirector if an active fog/blackout event is running)
	local info = TweenInfo.new(transitionSec, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	if workspace:GetAttribute("WardEvent") ~= "Blackout" and workspace:GetAttribute("WardEvent") ~= "FogSurge" then
		TweenService:Create(Lighting, info, {
			ClockTime = p.clock,
			Brightness = p.bright,
			ExposureCompensation = p.exposure,
			FogEnd = p.fogEnd,
			FogColor = p.atmDecay,
		}):Play()
		local atm = Lighting:FindFirstChildOfClass("Atmosphere")
		if not atm then atm = Instance.new("Atmosphere", Lighting) end
		TweenService:Create(atm, info, {
			Density = p.atmDensity,
			Haze = p.atmHaze,
			Color = p.atmColor,
			Decay = p.atmDecay,
		}):Play()
	end
end

-- Initial weather state on server boot
applyPreset(IS_LOBBY and PRESETS[1] or PRESETS[2], 3)

-- Dynamic weather state cycle
task.spawn(function()
	while true do
		local waitSec = rng:NextNumber(current.dur[1], current.dur[2])
		task.wait(waitSec)
		applyPreset(pickNext(), 14)
	end
end)

-- Synchronized lightning strikes during storms (or rare distant flashes in steady rain)
task.spawn(function()
	while true do
		local waitT = current.lightning and rng:NextNumber(9, 19) or rng:NextNumber(32, 65)
		task.wait(waitT)
		if current.lightning or (current.rainRate >= 1000 and rng:NextNumber() < 0.45) then
			local angle = rng:NextNumber(0, math.pi * 2)
			local dist = current.lightning and rng:NextNumber(140, 340) or rng:NextNumber(320, 560)
			local intensity = current.lightning and rng:NextNumber(0.55, 1.0) or rng:NextNumber(0.22, 0.42)
			strikeRemote:FireAllClients({
				dir = Vector3.new(math.cos(angle), 0, math.sin(angle)),
				dist = dist,
				intensity = intensity,
				kegare = current.kegare > 0,
			})
		end
	end
end)

_G.TLN_AdminWeather = function(arg)
	local q = tostring(arg or ""):lower():gsub("[%s_%-]", "")
	if q == "bolt" or q == "lightning" or q == "strike" then
		local angle = rng:NextNumber(0, math.pi * 2)
		strikeRemote:FireAllClients({
			dir = Vector3.new(math.cos(angle), 0, math.sin(angle)),
			dist = 180,
			intensity = 0.9,
			kegare = current.kegare > 0,
		})
		return true, "Triggered synced 3D lightning strike."
	end
	if q ~= "" then
		local matched = nil
		for _, p in ipairs(PRESETS) do
			if p.name:lower() == q then matched = p break end
		end
		if not matched then
			for _, p in ipairs(PRESETS) do
				if p.name:lower():find(q, 1, true) then matched = p break end
			end
		end
		if matched then
			applyPreset(matched, 3)
			return true, "Weather -> " .. matched.name
		end
	end
	local names = {}
	for _, p in ipairs(PRESETS) do table.insert(names, p.name) end
	return false, ("Weather: %s | Available: %s, bolt"):format(current.name, table.concat(names, ", "))
end

print("[WeatherService] Active (" .. (IS_LOBBY and "Sanctuary" or "Shimokawa Ward") .. ") - initial: " .. current.name)
