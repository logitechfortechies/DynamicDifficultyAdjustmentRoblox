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

-- What DEPLOY and a new player's PLAY send you to. The open ward raid ("Survival") was replaced by
-- the highway; anything that still asks for a mode that isn't in MODES gets this one, so a stale
-- name can never leave a player standing in the lobby waiting for a convoy (Dec 22 2026).
PlaceConfig.DEFAULT_MODE = "Endless"
function PlaceConfig.resolveMode(name)
	if type(name) == "string" and PlaceConfig.MODES[name] then return name end
	return PlaceConfig.DEFAULT_MODE
end

PlaceConfig.MODES = {
	War = {
		placeId  = 99270090228231, -- the Ward. Its public servers are all War servers (LobbyService); the story runs in private ones
		enabled  = true,
		order    = 9,
		map      = "YOMIKAWA WARD",
		kicker   = "TWO ARMIES   \u{00B7}   THE DEAD IN BETWEEN",
		title    = "WAR",
		blurb    = "Pick a class and fight for the streets of Yomikawa. Soldiers fill the empty places. Spells are sealed. You cannot lose your own gear here.",
		squadMax = 4, -- a truck
		countdown = 20,
	},
	Endless = {
		placeId  = 85800212472359, -- the "Tokoyo Death Highway" place
		enabled  = true,
		private  = true,
		order    = 1,
		map      = "TOKOYO DEATH HIGHWAY",
		kicker   = "ENDLESS CONVOY   \u{00B7}   0 – 360 KM+",
		title    = "TOKOYO DEATH HIGHWAY",
		blurb    = "You wake up in a destroyed convoy. Build the truck, drive south and find a way out. Save whoever is still alive on the road, talk to the Union soldiers or fight them, and keep the engine running at night.",
		squadMax = 4,
		countdown = 10,
	},
	-- Campaign runs in the same ward place, but in a PRIVATE (reserved) server
	-- for the squad only: CampaignService drives the objectives, extraction is
	-- locked until the chapter's end, and nobody drops in halfway.
	Campaign = {
		placeId  = 99270090228231, -- the "Yomikawa Ward" place
		enabled  = true,
		private  = true,
		order    = 2,
		map      = "YOMIKAWA WARD",
		kicker   = "STORY   \u{00B7}   1 TO 4 PLAYERS",
		title    = "YOMIKAWA CAMPAIGN",
		blurb    = "Drop into Yomikawa Ward, where it started. Sakura High Command broke a 200-year-old seal to stop the Union landing. It stopped everyone. Three chapters, two bosses, and one thing under the castle that wants to go home.",
		squadMax = 4,
		countdown = 10, -- Nov 23: a faster first deploy
	},
}

PlaceConfig.CAMPAIGN_CHAPTERS = {
	-- one mission since Dec 25 2026 (new Ward map, TownStory)
	[1] = {
		id = 1,
		tag = "STORY",
		title = "LAST LIGHT",
		jp = "終灯",
		subtitle = "ONE TOWN. THE ONLY WAY IS DOWN.",
		boss = "KUROGANE NO ONI",
		weather = "rain",
		rewardYen = 30000,
		firstClearBonus = 20000,
		doneAttr = "Campaign1Done",
		image = "rbxassetid://136516168899277",
		blurb = "Yomikawa went dark at 02:40. Light the arcade, find the doctor's key, open the underpass and follow the army's dig down to the well under the castle.",
		steps = {
			"Start the generator in the arcade",
			"Hold the arcade for one minute",
			"Read the chart at bed 3 in the hospital",
			"Take Dr. Mori's key",
			"Open the shutter in the underpass",
			"Start both pumps",
			"Find the three jars in the dig",
			"Beat KUROGANE NO ONI at the well",
			"Give back what was taken",
			"Take the lift and call the helicopter",
		},
	},
}

function PlaceConfig.getChapter(n)
	local idx = math.clamp(math.floor(tonumber(n) or 1), 1, #PlaceConfig.CAMPAIGN_CHAPTERS)
	return PlaceConfig.CAMPAIGN_CHAPTERS[idx], idx
end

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
