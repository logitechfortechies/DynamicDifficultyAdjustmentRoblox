-- LobbyService
--
-- Where a player is and how they move between places (see PlaceConfig):
--
-- LOBBY place (the Sanctuary / Zen Garden)
--   Mode = "Lobby". Everyone spawns at Workspace.Lobby.LobbySpawn. Squads leave
--   for a match from the queue pads (QueueService).
--
-- MATCH place (one per map, PUBLIC servers of PlaceConfig.MATCH_SERVER_SIZE)
--   Anyone who arrives is deployed, at any time: a squad from the lobby's
--   convoy, a friend joining through Roblox, someone Roblox adds to fill the
--   server. Mode = "Survival", InGame = true: zombies hunt you, weapons deal
--   damage, gear you carry is at risk. Arrivals land side by side at
--   SurvivalSpawn, in whichever landing spots are free.
--   Ways out, both back to the lobby by teleport (Travel):
--     * extracting (ExtractionService -> GameHooks.ReturnToLobby): Mode becomes
--       "Extracted" (your gear is saved), then the teleport
--     * pressing [L] on the death screen (LobbyRequest "return_lobby")
--   In Studio playtests, where teleports don't work, an extracted player is
--   dropped back in at the spawn after a few seconds instead.
--
-- Both: a character that falls out of the world is respawned.

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage     = game:GetService("ServerStorage")
local RunService        = game:GetService("RunService")

local HG          = ReplicatedStorage:WaitForChild("HorrorGame")
local PlaceConfig = require(HG:WaitForChild("Modules"):WaitForChild("PlaceConfig"))
local Travel      = require(ServerStorage:WaitForChild("Travel"))
local remotes     = HG:WaitForChild("Remotes")
local lobbyRequest = remotes:WaitForChild("LobbyRequest")
local queueEvent   = remotes:WaitForChild("QueueEvent")
local gameHint     = remotes:WaitForChild("GameHint")
local hooks        = ServerStorage:WaitForChild("GameHooks")

local ROLE, MATCH_MODE = PlaceConfig.role()
local REQUEST_COOLDOWN = 0.4
local lastRequest = {}

local function setMode(player, mode)
	player:SetAttribute("Mode", mode)
	player:SetAttribute("InGame", mode == "Survival")
end

local function hint(player, text, kind)
	gameHint:FireClient(player, text, kind)
end

---------------------------------------------------------------------------
-- Lobby place
---------------------------------------------------------------------------
if ROLE == "Lobby" then
	-- squads coming back from a match climb out where the convoy waits
	local arrivals = 0
	local function arrivalCFrame()
		local pads = workspace.Lobby:FindFirstChild("QueuePads")
		for _, pad in ipairs(pads and pads:GetChildren() or {}) do
			local a = pad:FindFirstChild("Arrival")
			if a then
				arrivals += 1
				return a.CFrame * CFrame.new(((arrivals - 1) % 4 - 1.5) * 3, 0, 0)
			end
		end
		return nil
	end

	local function placeAtConvoy(player, char)
		local root = char:WaitForChild("HumanoidRootPart", 10)
		local cf = root and arrivalCFrame()
		if not cf then return end
		task.wait() -- after the SpawnLocation has placed them
		pcall(function() player:RequestStreamAroundAsync(cf.Position, 6) end)
		if root.Parent and player.Character == char then
			char:PivotTo(cf)
			root.AssemblyLinearVelocity = Vector3.zero
		end
	end

	local function onPlayerAdded(player)
		setMode(player, "Lobby")
		-- coming back from a match: how they left (the client shows the card)
		local data = Travel.arrival(player)
		if data and data.from == "Match" then
			player:SetAttribute("LastExit", type(data.exit) == "string" and data.exit or nil)
			if player.Character then
				task.spawn(placeAtConvoy, player, player.Character)
			else
				player.CharacterAdded:Once(function(char) placeAtConvoy(player, char) end)
			end
		end
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, p in ipairs(Players:GetPlayers()) do task.spawn(onPlayerAdded, p) end
end

---------------------------------------------------------------------------
-- Match place
---------------------------------------------------------------------------
if ROLE == "Match" then
	local def = PlaceConfig.MODES[MATCH_MODE] or {}
	-- The server's mode. Several modes share the ward place; the first arrival's
	-- teleport data decides (a Campaign squad lands in its own reserved server),
	-- otherwise it's the place's default. Scripts read it live from Workspace.
	if workspace:GetAttribute(PlaceConfig.MODE_ATTRIBUTE) == nil then
		workspace:SetAttribute(PlaceConfig.MODE_ATTRIBUTE, MATCH_MODE)
	end
	local modeLocked = false -- set once the first arrival has chosen
	local function chooseServerMode(data)
		if modeLocked then return end
		modeLocked = true
		local m = data and data.mode
		if type(m) == "string" and PlaceConfig.MODES[m] and PlaceConfig.MODES[m].placeId == game.PlaceId
			and PlaceConfig.MODES[m].private and game.PrivateServerId ~= "" then
			workspace:SetAttribute(PlaceConfig.MODE_ATTRIBUTE, m)
			MATCH_MODE = m
			print("[LobbyService] Server mode: " .. m)
		end
		if MATCH_MODE == "Campaign" then
			local ch = tonumber(data and data.chapter) or (RunService:IsStudio() and tonumber(workspace:GetAttribute("QA_CampaignChapter"))) or 1
			local _, clamped = PlaceConfig.getChapter(ch)
			workspace:SetAttribute("Campaign_Chapter", clamped)
			print("[LobbyService] Campaign chapter: " .. tostring(clamped))
		end
	end
	local survivalSpawn = workspace:FindFirstChild("SurvivalSpawn") or workspace:WaitForChild("MainSpawn")
	local slots = {}   -- player -> landing slot (1..SLOTS), given out each time they are placed
	local leaving = {} -- player -> true while their teleport to the lobby is under way
	local SLOTS = 12
	local SLOT_CLEAR = 3.2 -- studs: a slot is taken while a character stands this close to it

	-- a 3x4 grid, 4 studs apart, so a squad lands side by side. Slots 1-6 are the
	-- two rows at and just ahead of the spawn (the drop-off Humvee is parked ahead
	-- of those); 7-12 are two more rows behind it.
	local function slotOffset(slot)
		if not slot then return Vector3.new(math.random(-5, 5), 0, math.random(2, 10)) end
		local i = (slot - 1) % SLOTS
		local row = math.floor(i / 3)
		return Vector3.new((i % 3 - 1) * 4, 0, row < 2 and -row * 4 or (row - 1) * 4)
	end

	local function slotPosition(slot)
		return (survivalSpawn.CFrame * CFrame.new(slotOffset(slot))).Position
	end

	local function placeCharacter(player)
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not root then return end
		local pos = slotPosition(slots[player]) + Vector3.new(0, 3.5, 0)
		local cf = CFrame.lookAt(pos, pos + survivalSpawn.CFrame.LookVector * Vector3.new(1, 0, 1))
		-- (Dec 22) the Highway: whoever comes back (or joins late) stands beside the truck, not kilometres behind it
		if workspace:GetAttribute("PlaceMode") == "Endless" then
			local vs = workspace:FindFirstChild("Vehicles")
			for _, m in ipairs(vs and vs:GetChildren() or {}) do
				local ch = m:FindFirstChild("Chassis")
				local t = ch and ch:GetAttribute("ChToVeh")
				if t and (ch.Position - survivalSpawn.Position).Magnitude > 160 then
					local ok, spot = pcall(function()
						return (require(game:GetService("ServerStorage").VehicleSafety).exitCFrame(m, ch.CFrame * t, m.Seats.DriveSeat, char,
							{ L = Vector3.new(-9, 0, 1), R = Vector3.new(9, 0, 1), Rear = Vector3.new(0, 0, 15), Front = Vector3.new(0, 0, -15) }, "Rear"))
					end)
					if ok and spot then cf = spot end
					break
				end
			end
		end
		-- StreamingEnabled: make sure the ground is there before we stand on it
		pcall(function() player:RequestStreamAroundAsync(cf.Position, 6) end)
		if not root.Parent or player.Character ~= char then return end
		char:PivotTo(cf)
		root.AssemblyLinearVelocity = Vector3.zero
	end

	-- The first landing spot nobody is standing on. Survivors walk off into the
	-- ward, so spots free up again for whoever arrives next; a spot also stays
	-- taken for a few seconds after it's handed out (the squad that arrives
	-- together is placed one after another).
	local handedOut = {} -- slot -> os.clock()
	local function nextSlot(player)
		local roots = {}
		for _, p in ipairs(Players:GetPlayers()) do
			local r = p ~= player and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if r then table.insert(roots, r.Position) end
		end
		local now = os.clock()
		for i = 1, SLOTS do
			local free = now - (handedOut[i] or -100) > 4
			if free then
				local pos = slotPosition(i)
				for _, rp in ipairs(roots) do
					if (Vector3.new(rp.X, pos.Y, rp.Z) - pos).Magnitude < SLOT_CLEAR and math.abs(rp.Y - pos.Y) < 12 then free = false; break end
				end
			end
			if free then
				handedOut[i] = now
				return i
			end
		end
		return nil
	end

	-- Is any deployed survivor (other than `except`) within `range` of the spawn?
	local function someoneAtSpawn(except, range)
		for _, p in ipairs(Players:GetPlayers()) do
			local r = p ~= except and p:GetAttribute("InGame") == true and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if r and (r.Position - survivalSpawn.Position).Magnitude < range then return true end
		end
		return false
	end

	-- The Humvee that "brought" the arrivals idles for 10s, then drives off
	-- (TravelClient drives it from DepartAt). On a public server squads keep
	-- arriving: it's shown again for a new arrival once the last one has gone,
	-- but only while nobody is standing around the drop point to see it appear.
	local HUMVEE_IDLE, HUMVEE_AWAY = 10, 30
	local function dropOff(player)
		local drop = workspace:FindFirstChild("DropConvoy")
		if not drop then return end
		-- In Campaign mode the squad arrives via Kestrel 2 assault helicopter (HeliDeployClient),
		-- so remove the ground drop-off Humvee so both vehicles never overlap.
		if MATCH_MODE == "Campaign" then
			drop:Destroy()
			return
		end
		local last = drop:GetAttribute("DepartAt")
		local t = workspace:GetServerTimeNow()
		if last == nil or (t - last > HUMVEE_AWAY and not someoneAtSpawn(player, 80)) then
			drop:SetAttribute("DepartAt", t + HUMVEE_IDLE)
		end
	end

	local function sendToLobby(player, exit)
		if leaving[player] or not player.Parent then return end
		leaving[player] = true
		queueEvent:FireClient(player, { kind = "leaving", exit = exit })
		task.wait(1.2) -- the client fades to its loading screen
		local ok, message = false, nil
		for attempt = 1, 3 do
			if not player.Parent then return end
			ok, message = Travel.toLobby(player, exit)
			if ok or RunService:IsStudio() then break end
			task.wait(3)
		end
		if ok then return end
		leaving[player] = nil
		queueEvent:FireClient(player, { kind = "failed", message = message })
		if RunService:IsStudio() then
			-- Studio test: stay in the ward (a dead player respawns there as usual)
			hint(player, "Teleports only work in the published game - staying in the ward (Studio test).")
			if exit == "extract" then
				task.wait(2)
				if not player.Parent then return end
				setMode(player, "Survival")
				task.spawn(placeCharacter, player)
			end
		else
			player:Kick("Couldn't get you back to the Sanctuary. Your gear is saved - rejoin to continue.")
		end
	end

	local function onCharacterAdded(player, char)
		char:WaitForChild("HumanoidRootPart", 10)
		if player:GetAttribute("Mode") == "Survival" then
			slots[player] = nextSlot(player)
			task.defer(placeCharacter, player)
		end
	end

	local function onPlayerAdded(player)
		-- Match servers are public: everyone who arrives is deployed, whether
		-- they came with a squad from the lobby, joined a friend through Roblox
		-- or were added by Roblox to fill the server.
		local data = Travel.arrival(player)
		chooseServerMode(data)
		local how = (data and data.from == "Lobby") and "convoy" or (player.FollowUserId ~= 0 and "joined a friend" or "direct")
		player:SetAttribute("ArrivedBy", how)
		dropOff(player)
		setMode(player, "Survival")
		player.CharacterAdded:Connect(function(char) onCharacterAdded(player, char) end)
		if player.Character then onCharacterAdded(player, player.Character) end
		print(("[LobbyService] %s arrived for %s (%s, %d in the ward)"):format(player.Name, tostring(MATCH_MODE), how, #Players:GetPlayers()))
	end

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, p in ipairs(Players:GetPlayers()) do task.spawn(onPlayerAdded, p) end
	Players.PlayerRemoving:Connect(function(p)
		slots[p] = nil
		leaving[p] = nil
		lastRequest[p] = nil
	end)

	-- the death screen's [L]: back to the Sanctuary (the gear is already lost)
	lobbyRequest.OnServerEvent:Connect(function(player, action)
		if type(action) ~= "string" then return end
		local now = os.clock()
		if now - (lastRequest[player] or 0) < REQUEST_COOLDOWN then return end
		lastRequest[player] = now
		if action == "leave_run" then -- the menu's way home (LeaveRun): what they carry is lost, like closing the game
			local mode = player:GetAttribute("Mode")
			if (mode ~= "Survival" and mode ~= "War") or player:GetAttribute("Boarded") == true or leaving[player] then return end
			player:SetAttribute("LastExit", "leave")
			print(("[LobbyService] %s goes back to the lobby"):format(player.Name))
			task.spawn(sendToLobby, player, "leave")
			return
		end
		if action ~= "return_lobby" or player:GetAttribute("Mode") ~= "Survival" then return end
		-- alive players leave the ward by extracting
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 and player:GetAttribute("IsDead") ~= true then return end
		player:SetAttribute("LastExit", "death")
		task.spawn(sendToLobby, player, "death")
	end)

	-- extraction (ExtractionService): save the gear, then go home
	hooks:WaitForChild("ReturnToLobby").OnInvoke = function(player, reason)
		if not player or not player.Parent or player:GetAttribute("Mode") ~= "Survival" then return false end
		if _G.TLN_BeforeExtract then pcall(_G.TLN_BeforeExtract, player) end -- loans go back before the bag is saved
		setMode(player, "Extracted") -- InventoryService saves what they carry on this change
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 then hum.Health = hum.MaxHealth end
		print(("[LobbyService] %s extracted (%s)"):format(player.Name, tostring(reason)))
		task.delay(4, sendToLobby, player, "extract")
		return true
	end

	-- a teleport that failed after it started
	Travel.onFailed(function(player)
		if leaving[player] then
			leaving[player] = nil
			task.wait(2)
			if player.Parent then sendToLobby(player, player:GetAttribute("LastExit") or "leave") end
		end
	end)

	if def.map then print(("[LobbyService] Match place: %s (%s)"):format(def.map, tostring(MATCH_MODE))) end
end

---------------------------------------------------------------------------
-- Safety net (both): a character that falls out of the world (or loses its
-- root part) never fires Humanoid.Died with this game's death settings, so it
-- would be stuck forever. Check once a second and respawn anyone like that.
---------------------------------------------------------------------------
Players.PlayerRemoving:Connect(function(p) lastRequest[p] = nil end)

local KILL_Y = -60
task.spawn(function()
	while true do
		task.wait(1)
		for _, player in ipairs(Players:GetPlayers()) do
			local char = player.Character
			if char and char.Parent and player:GetAttribute("IsDead") ~= true then
				local root = char:FindFirstChild("HumanoidRootPart")
				local hum = char:FindFirstChildOfClass("Humanoid")
				if not root then
					warn(("[LobbyService] %s lost their root part - respawning"):format(player.Name))
					player:LoadCharacter()
				elseif root.Position.Y < KILL_Y and hum and hum.Health > 0 then
					warn(("[LobbyService] %s fell out of the world - respawning"):format(player.Name))
					player:LoadCharacter()
				end
			end
		end
	end
end)

print(("[LobbyService] Active (%s place)."):format(ROLE))

-- (store 1) Dec 24 2026: new passes, emblems

-- (leave 1) Dec 26 2026
