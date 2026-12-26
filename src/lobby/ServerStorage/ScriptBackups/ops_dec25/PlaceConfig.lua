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
		kicker   = "3-CHAPTER STORY   \u{00B7}   CAMPAIGN",
		title    = "YOMIKAWA CAMPAIGN",
		blurb    = "Drop into Yomikawa Ward, where it started. Sakura High Command broke a 200-year-old seal to stop the Union landing. It stopped everyone. Three chapters, two bosses, and one thing under the castle that wants to go home.",
		squadMax = 4,
		countdown = 10, -- Nov 23: a faster first deploy
	},
}

PlaceConfig.CAMPAIGN_CHAPTERS = {
	[1] = {
		id = 1,
		tag = "CHAPTER 01",
		title = "LAST LIGHT",
		jp = "終灯",
		subtitle = "THE WARD WENT DARK AT 02:40 — FOLLOW THE SIGNAL TO THE CURSED WELL",
		boss = "KUROGANE NO ONI",
		weather = "rain",
		rewardYen = 12000,
		firstClearBonus = 8000,
		doneAttr = "Campaign1Done",
		image = "rbxassetid://115262813170876",
		blurb = "Insert into Hoshizora by Kestrel 2 helicopter, re-light HOSHIZORA VISION, recover Dr. Mori's notes on the unsealed 200-year-old castle well, and vanquish Kurogane no Oni at Yomikawa Castle.",
		steps = {
			"Fast-rope from Kestrel 2 and read the SDF SITREP at Hoshizora Field Post",
			"Start the Arcade Generator to broadcast on HOSHIZORA VISION",
			"Hold the arcade for 90 seconds until Dr. Mori answers",
			"Search Dr. Mori's house in Sakuragaoka for the quarantine key",
			"Unseal Yomikawa General's quarantine wing and read her notes",
			"Fight across the Old Bridge ambush into Old Town",
			"Defeat KUROGANE NO ONI at Yomikawa Castle courtyard",
			"Extract aboard Kestrel 2 at the EVAC LZ",
		},
	},
	[2] = {
		id = 2,
		tag = "CHAPTER 02",
		title = "STORM OVER SAKURA PARK",
		jp = "桜公園の嵐",
		subtitle = "A TEMPEST GATHERS ABOVE THE SHRINE — PURIFY THE STORM ALTAR",
		boss = "YOMI NO DAITENGU",
		weather = "heavystorm",
		rewardYen = 18000,
		firstClearBonus = 12000,
		doneAttr = "Campaign2Done",
		image = "rbxassetid://97556657607384",
		blurb = "The storm over Sakura Park is not weather. Find the two broken resonators, help Oracle Kagura close the seal, and bring Yomi no Daitengu down to the ground.",
		steps = {
			"Insert through the thunderstorm and inspect Sakura Park's Storm Altar",
			"Recover the North Storm Resonator along Kitamachi Road",
			"Recover the South Storm Resonator in Minamimachi Plaza",
			"Anchor the resonators and hold Sakura Park for 60 seconds while Kagura channels",
			"Defeat YOMI NO DAITENGU beneath the tempest",
			"Extract aboard Kestrel 2 as the storm breaks over the EVAC LZ",
		},
	},
	[3] = {
		id = 3,
		tag = "CHAPTER 03",
		title = "ECLIPSE OF YOMIKAWA",
		jp = "夜見川蝕",
		subtitle = "SIGNAL 121.5 LOCKS THE WARD UNDER A BLOOD MOON — BREAK THE BROADCAST",
		boss = "DAITENGU & KUROGANE",
		weather = "kegaremist",
		rewardYen = 30000,
		firstClearBonus = 20000,
		doneAttr = "Campaign3Done",
		image = "rbxassetid://120461829482020",
		blurb = "The moon is red and Signal 121.5 has locked the ward. Break its three relays, read what High Command signed, and face both bosses at Yomikawa Castle.",
		steps = {
			"Hot-drop under the Blood Moon and shatter Relay Alpha at Hospital Plaza",
			"Destroy Relay Beta (Kitamachi) and Relay Gamma (South Shrine Walk)",
			"Defend Sakura Park's Shrine Core for 75 seconds to break the Eclipse Lock",
			"March across the Old Bridge into Yomikawa Castle courtyard",
			"Conquer the Eclipse Gauntlet: Yomi no Daitengu & Kurogane no Oni",
			"Sprint to the EVAC LZ for emergency Kestrel 2 extraction",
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
