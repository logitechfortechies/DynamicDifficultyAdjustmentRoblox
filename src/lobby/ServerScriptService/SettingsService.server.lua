-- SettingsService (server)
-- Saves/loads each player's settings (SettingsController & Inventory Settings tab).
-- Only known keys with the right value types are stored; saves are rate-limited.

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local RS = game:GetService("ReplicatedStorage")

local remotes = RS:WaitForChild("HorrorGame"):WaitForChild("Remotes")
local remote = remotes:FindFirstChild("SettingsRemote") or Instance.new("RemoteFunction")
remote.Name = "SettingsRemote"; remote.Parent = remotes

-- key = expected type, plus numeric range
local SCHEMA = {
	MasterVolume    = { "number", 0, 100 },
	MusicVolume     = { "number", 0, 100 },
	MuteNarrator    = { "boolean" },
	NarratorMode    = { "number", 0, 2 },
	FOV             = { "number", 40, 110 },
	PullbackZ       = { "number", 2.0, 12.0 },
	ShoulderX       = { "number", 0.0, 4.0 },
	HeightY         = { "number", 0.5, 3.0 },
	Sensitivity     = { "number", 0.25, 2.0 },
	InvertY         = { "boolean" },
	CameraShake     = { "boolean" },
	AimFirst        = { "boolean" },
	HitNumbers      = { "boolean" },
	Brightness      = { "number", -50, 50 },
	ViewDistance    = { "number", 300, 1200 },
	PerformanceMode = { "boolean" },
	Shadows         = { "boolean" },
	Fog             = { "boolean" },
	Particles       = { "boolean" },
	Rain            = { "boolean" },
	PostProcessing  = { "boolean" },
	DynamicLights   = { "boolean" },
	FoliageDetail   = { "boolean" },
	LowMaterials    = { "boolean" },
	ShowFPS         = { "boolean" },
	ShowSpells      = { "boolean" },
	LandmarkPins    = { "boolean" },
	AvatarRigMode   = { "number", 0, 2 }, -- 0 = Auto (R15 + R6 fallback), 1 = R15, 2 = R6 Classic
}

local store
pcall(function() store = DataStoreService:GetDataStore("TLN_Settings_v1") end)
local lastSave = {}

-- key bindings (Settings > CONTROLS) are checked against the shared action list
local Keybinds = nil
pcall(function() Keybinds = require(RS.HorrorGame:WaitForChild("Modules"):WaitForChild("Keybinds", 10)) end)

local function clean(data)
	if type(data) ~= "table" then return nil end
	local out = {}
	for k, spec in pairs(SCHEMA) do
		local v = data[k]
		if type(v) == spec[1] then
			if spec[1] == "number" then
				if v == v then out[k] = math.clamp(v, spec[2], spec[3]) end
			else
				out[k] = v
			end
		end
	end
	if Keybinds and type(data.Keybinds) == "table" then
		local kb = Keybinds.validate(data.Keybinds)
		if next(kb) then out.Keybinds = kb end
	end
	return out
end

remote.OnServerInvoke = function(player, action, data)
	if not store then return nil end
	local key = "u_" .. player.UserId
	if action == "load" then
		local ok, saved = pcall(function() return store:GetAsync(key) end)
		return ok and clean(saved) or nil
	elseif action == "save" then
		local now = os.clock()
		if lastSave[player] and now - lastSave[player] < 6 then return false end
		lastSave[player] = now
		local c = clean(data)
		if not c then return false end
		local ok = pcall(function() store:UpdateAsync(key, function() return c end) end)
		return ok
	end
	return nil
end

Players.PlayerRemoving:Connect(function(p) lastSave[p] = nil end)
print("[SettingsService] Active (RE Unified + Performance Suite).")

-- (road 1) Dec 24 2026: the Highway's notes and endings

-- (aim 1) Dec 25 2026

-- (music 1) Jan 2 2027
