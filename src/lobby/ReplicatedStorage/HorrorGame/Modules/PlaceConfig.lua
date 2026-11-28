-- PlaceConfig (shared)
--
-- The experience is split into places that all run the same scripts:
--   * the LOBBY: the start place (the Sanctuary / Zen Garden). Stash, vending
--     machine, avatar, settings and the queue pads.
--   * one MATCH place per map. Its servers are PUBLIC: a squad that fills a
--     queue pad is teleported together into a running server with room (or a
--     new one), friends can join each other there directly, and each player
--     goes back to the lobby when they extract or die. A match server never
--     "ends": the ward keeps running while anyone is deployed in it.
-- Every script asks PlaceConfig which role its place has and turns itself on
-- or off, so a fix in one place is the same fix everywhere.
--
-- Adding a map or mode:
--   1. publish the map as a new place in this experience and put its id below
--   2. add an entry to MODES (and a queue pad in the lobby whose Mode
--      attribute is the entry's name - ServerStorage.QueuePadBuilder)
--
-- Studio: game.PlaceId is the published place's id, so roles work there too.
-- To test the match role in a file that still has both the garden and the
-- city, set the Workspace attribute PlaceRole = "Match" (Studio only).

local RunService = game:GetService("RunService")

local PlaceConfig = {}

PlaceConfig.LOBBY_PLACE_ID = 1321710640

-- Public match servers are co-op: survivors can't hurt each other. true turns
-- the ward into PvPvE (WeaponServer and MeleeServer both read this).
PlaceConfig.PVP = false

-- How many survivors a match server is meant to hold. The real limit is the
-- place's own "Maximum Players" setting (Creator Dashboard > the place >
-- Access); keep the two the same. The director's caps are tuned for this.
PlaceConfig.MATCH_SERVER_SIZE = 12

PlaceConfig.MODES = {
	Survival = {
		placeId  = 99270090228231, -- the "Shimokawa Ward" place
		enabled  = true,
		order    = 1,
		map      = "SHIMOKAWA WARD",
		kicker   = "MISSION 00   \u{00B7}   SURVIVAL",
		title    = "THE FALLEN WARD",
		blurb    = "Search the ward for supplies and stay quiet: gunfire draws the horde. Reach the LZ or the army convoy to get out. Die out there and everything you carried stays behind.",
		squadMax = 4,
		countdown = 10, -- Nov 23: a faster first deploy
	},
	-- Campaign runs in the same ward place, but in a PRIVATE (reserved) server
	-- for the squad only: CampaignService drives the objectives, extraction is
	-- locked until the chapter's end, and nobody drops in halfway.
	Campaign = {
		placeId  = 99270090228231, -- the "Shimokawa Ward" place
		enabled  = true,
		private  = true,
		order    = 2,
		map      = "SHIMOKAWA WARD",
		kicker   = "CHAPTER 01   \u{00B7}   CAMPAIGN",
		title    = "LAST LIGHT",
		blurb    = "Someone is still broadcasting from the relay tower. Reach the JGSDF ward office, re-light the relay and follow the signal to whoever is left. Private server for your squad; evac comes at the end.",
		squadMax = 4,
		countdown = 10, -- Nov 23: a faster first deploy
	},
}

-- the mode a match server is running, set server-wide by LobbyService from the
-- first arrival's teleport data ("Survival" unless a Campaign squad arrives).
-- In Studio, set the Workspace attribute PlaceMode = "Campaign" to test it.
PlaceConfig.MODE_ATTRIBUTE = "MatchMode"

function PlaceConfig.modeForPlace(placeId)
	if type(placeId) ~= "number" or placeId == 0 then return nil end
	-- several modes can share one place: the lowest `order` is the place's default
	local best, bestOrder = nil, math.huge
	for name, m in pairs(PlaceConfig.MODES) do
		if m.placeId == placeId and (m.order or 99) < bestOrder then best, bestOrder = name, m.order or 99 end
	end
	return best
end

local function runningMode(default)
	local m = workspace:GetAttribute(PlaceConfig.MODE_ATTRIBUTE)
	if type(m) == "string" and PlaceConfig.MODES[m] then return m end
	if RunService:IsStudio() then
		local forced = workspace:GetAttribute("PlaceMode")
		if type(forced) == "string" and PlaceConfig.MODES[forced] then return forced end
	end
	return default
end

-- returns "Lobby" or "Match" (plus the mode name for a match place)
function PlaceConfig.role()
	if RunService:IsStudio() then
		local forced = workspace:GetAttribute("PlaceRole")
		if forced == "Lobby" then return "Lobby", nil end
		if forced == "Match" then return "Match", runningMode("Survival") end
	end
	if game.PlaceId == PlaceConfig.LOBBY_PLACE_ID then return "Lobby", nil end
	local mode = PlaceConfig.modeForPlace(game.PlaceId)
	if mode then return "Match", runningMode(mode) end
	-- an unpublished copy: decide by what's in it
	if workspace:FindFirstChild("Lobby") then return "Lobby", nil end
	return "Match", runningMode("Survival")
end

function PlaceConfig.isLobby() return (PlaceConfig.role()) == "Lobby" end
function PlaceConfig.isMatch() return (PlaceConfig.role()) == "Match" end

-- the mode this match place runs (nil in the lobby)
function PlaceConfig.matchMode()
	local role, mode = PlaceConfig.role()
	return role == "Match" and mode or nil
end

return PlaceConfig
