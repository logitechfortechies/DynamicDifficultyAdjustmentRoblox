-- Travel (server)
--
-- Teleports between the lobby and the match places (see PlaceConfig).
--   Travel.toMatch(players, mode)   -> ok, message   the squad joins a PUBLIC match server together
--   Travel.toLobby(player, exit)    -> ok, message   exit = "extract" | "death" | "leave"
--   Travel.arrival(player)          -> table | nil   teleport data, only if it came from one of our places
--   Travel.onFailed(fn)             fn(player, message) when a started teleport fails
--
-- Saving across a teleport: every data service saves and releases its session
-- lock when the player leaves (PlayerRemoving); the server they arrive on waits
-- for that release before it loads. So a teleport never loads an old save.
--
-- Teleports don't work in Studio playtests: toMatch / toLobby return false with
-- a message there, and the callers fall back to something testable.

local TeleportService   = game:GetService("TeleportService")
local RunService        = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlaceConfig = require(ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("PlaceConfig"))

local Travel = {}

local failedHandlers = {}
function Travel.onFailed(fn)
	table.insert(failedHandlers, fn)
end

local function teleport(placeId, players, options)
	local lastErr = nil
	for attempt = 1, 3 do
		local ok, err = pcall(function()
			return TeleportService:TeleportAsync(placeId, players, options)
		end)
		if ok then return true end
		lastErr = err
		warn(("[Travel] Teleport to %d failed (attempt %d): %s"):format(placeId, attempt, tostring(err)))
		task.wait(attempt * 1.5)
	end
	return false, lastErr
end

function Travel.toMatch(players, mode, extra)
	local def = PlaceConfig.MODES[mode]
	if not def or not def.enabled then return false, "That mode isn't open yet." end
	if def.placeId == 0 then
		return false, ("%s hasn't been published as its own place yet."):format(def.map)
	end
	if RunService:IsStudio() then
		return false, "Teleports only work in the published game. To test the map, open its place in Studio and press Play."
	end
	local ids = {}
	for _, p in ipairs(players) do table.insert(ids, p.UserId) end
	-- No reserved server: Roblox places the whole group in a public server of
	-- the match place that has room for all of them (or starts a new one), so
	-- squads share the ward with other squads and friends can join directly.
	local options = Instance.new("TeleportOptions")
	local tpData = { from = "Lobby", mode = mode, squad = ids }
	if type(extra) == "table" and extra.chapter ~= nil then
		tpData.chapter = math.clamp(math.floor(tonumber(extra.chapter) or 1), 1, 3)
	end
	if mode == "War" then -- (Dec 26) to a server that plays the mode you chose; none with room = a new one
		local War = require(ReplicatedStorage.HorrorGame.Modules:WaitForChild("WarConfig"))
		local Servers = require(game:GetService("ServerStorage"):WaitForChild("WarServers"))
		local want = War.mode(type(extra) == "table" and extra.war or nil) or War.mode(War.DEFAULT)
		tpData.war = want.id
		options:SetTeleportData(tpData)
		local at = Servers.find(want.id, #players)
		if at then
			options.ReservedServerAccessCode = at.code or ""
			options.ServerInstanceId = at.job or ""
			if teleport(def.placeId, players, options) then return true end
			options = Instance.new("TeleportOptions")
			options:SetTeleportData(tpData)
		end
		local code = Servers.reserve(def.placeId)
		if not code then return false, "Couldn't open a battle. Try again in a moment." end
		options.ReservedServerAccessCode = code
		if not teleport(def.placeId, players, options) then return false, "Couldn't reach the ward. Try again in a moment." end
		return true
	end
	options:SetTeleportData(tpData)
	if def.private then
		-- a reserved server for this squad only (Campaign): nobody else drops in
		local okR, code = pcall(TeleportService.ReserveServer, TeleportService, def.placeId)
		if not okR or type(code) ~= "string" then
			warn("[Travel] ReserveServer failed: " .. tostring(code))
			return false, "Couldn't open a private server. Try again in a moment."
		end
		options.ReservedServerAccessCode = code
	end
	local ok = teleport(def.placeId, players, options)
	if not ok then return false, "Couldn't reach the ward. Try again in a moment." end
	return true
end

function Travel.toLobby(player, exit)
	if RunService:IsStudio() then
		return false, "Teleports only work in the published game."
	end
	local options = Instance.new("TeleportOptions")
	options:SetTeleportData({ from = "Match", mode = PlaceConfig.matchMode(), exit = exit })
	local ok = teleport(PlaceConfig.LOBBY_PLACE_ID, { player }, options)
	if not ok then return false, "Couldn't reach the Sanctuary." end
	return true
end

-- Teleport data is only trusted (for cosmetic things like the arrival card)
-- when the player came from one of this experience's own places.
function Travel.arrival(player)
	local ok, jd = pcall(function() return player:GetJoinData() end)
	if not ok or type(jd) ~= "table" then return nil end
	local src = jd.SourcePlaceId
	if src ~= PlaceConfig.LOBBY_PLACE_ID and not PlaceConfig.modeForPlace(src) then return nil end
	return type(jd.TeleportData) == "table" and jd.TeleportData or nil
end

-- true on a reserved server (matches used to run in these; kept for tools)
function Travel.isReservedServer()
	return game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0
end

-- A teleport can still fail after TeleportAsync returned (server full, the
-- player's connection...). Let the callers put things back.
TeleportService.TeleportInitFailed:Connect(function(player, result, message)
	warn(("[Travel] Teleport failed for %s: %s %s"):format(player.Name, tostring(result), tostring(message)))
	for _, fn in ipairs(failedHandlers) do
		task.spawn(fn, player, "The teleport failed. Try again in a moment.")
	end
end)

return Travel

-- (modes 1) Dec 26 2026
