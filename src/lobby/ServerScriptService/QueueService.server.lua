-- QueueService (lobby place only)
--
-- Queue pads in Workspace.Lobby.QueuePads (built by ServerStorage.QueuePadBuilder).
-- Each has a Mode attribute (a key of PlaceConfig.MODES) and an area to stand
-- in: a Zone part (box) or a Center part + Radius (circle).
--   * Survival is an army CONVOY: stand in the painted box behind the rear
--     Humvee to join the squad, step away to leave.
--   * The first player in starts the countdown; a full squad shortens it.
--   * At zero the squad "boards": their characters are hidden for everyone
--     (player attribute Boarded), their clients play the departure, the convoy
--     drives off (every client animates it from the pad's DepartedAt), and the
--     squad is teleported together into a public server of the mode's place
--     (Travel.toMatch): one with room for all of them, or a new one. If that
--     fails, everyone's put back.
--
-- Pad attributes (for the sign, the queue panel and the convoy, TravelClient):
--   State   "Idle" | "Counting" | "Departing" | "Locked" (mode not open)
--   Count, Max, EndsAt / DepartedAt (workspace:GetServerTimeNow() time), Names
-- Player attributes: QueuePad = the pad's name while standing in one,
-- Boarded = true from departure until the teleport (or until it fails).

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage     = game:GetService("ServerStorage")

local HG          = ReplicatedStorage:WaitForChild("HorrorGame")
local PlaceConfig = require(HG:WaitForChild("Modules"):WaitForChild("PlaceConfig"))
if not PlaceConfig.isLobby() then return end

local Travel     = require(ServerStorage:WaitForChild("Travel"))
local queueEvent = HG:WaitForChild("Remotes"):WaitForChild("QueueEvent")
local padsFolder = workspace:WaitForChild("Lobby"):WaitForChild("QueuePads")

local FULL_COUNTDOWN = 5    -- seconds left once the squad is full
local DEPART_DELAY   = 1.6  -- a circle pad: clients fade to their loading screen
local CONVOY_ROLL    = 2.9  -- a convoy: seconds after boarding before it pulls away
local CONVOY_DELAY   = 7.0  -- ...and before the teleport (clients watch it leave)
local RETRY_COOLDOWN = 6    -- after a failed departure
local HEIGHT         = 7    -- how far above a circle pad you still count as standing on it
local ROOKIE_COUNTDOWN = 8  -- seconds, when everyone in the squad has never raided

local function now() return workspace:GetServerTimeNow() end

local pads = {} -- model -> state

local function padState(model)
	local mode = model:GetAttribute("Mode")
	local def = PlaceConfig.MODES[mode or ""]
	local zone = model:FindFirstChild("Zone")
	local center = model:FindFirstChild("Center")
	if not def or not (zone or center) then
		warn("[QueueService] " .. model:GetFullName() .. " needs a Mode attribute from PlaceConfig.MODES and a Zone or Center part")
		return nil
	end
	return {
		model = model, mode = mode, base = mode, def = def, zone = zone, center = center,
		radius = model:GetAttribute("Radius") or 6,
		convoy = model:FindFirstChild("Vehicles") ~= nil,
		truck = model:GetAttribute("Truck") ~= nil, -- you are in when you sit in it (TruckBoarding)
		members = {}, endsAt = nil, state = "Idle", cooldownUntil = 0,
		sign = model:FindFirstChild("Status", true), -- TextLabel on the pad's sign
	}
end

local function standingIn(player, pad)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 or player:GetAttribute("IsDead") == true then return false end
	if player:GetAttribute("Mode") ~= "Lobby" or player:GetAttribute("Boarded") == true then return false end
	if pad.truck then return hum.SeatPart ~= nil and hum.SeatPart:IsDescendantOf(pad.model) end
	if pad.zone then
		local rel = pad.zone.CFrame:PointToObjectSpace(root.Position)
		local half = pad.zone.Size / 2
		return math.abs(rel.X) <= half.X and math.abs(rel.Z) <= half.Z and rel.Y > -half.Y - 1 and rel.Y < half.Y + 3
	end
	local d = root.Position - pad.center.Position
	return Vector2.new(d.X, d.Z).Magnitude <= pad.radius and d.Y > -2 and d.Y < HEIGHT
end

local function names(list)
	local t = {}
	for _, p in ipairs(list) do table.insert(t, p.DisplayName) end
	return table.concat(t, "\n")
end

local function publish(pad)
	local m = pad.model
	m:SetAttribute("State", pad.state)
	m:SetAttribute("Count", #pad.members)
	m:SetAttribute("Max", pad.def.squadMax)
	m:SetAttribute("EndsAt", pad.endsAt)
	m:SetAttribute("Names", names(pad.members))
	if pad.sign then
		local text
		if pad.state == "Locked" then
			text = "IN DEVELOPMENT"
		elseif pad.state == "Departing" then
			text = "DEPARTING..."
		elseif pad.endsAt then
			text = ("SQUAD %d/%d   \u{00B7}   DEPARTING IN %d"):format(#pad.members, pad.def.squadMax, math.max(0, math.ceil(pad.endsAt - now())))
		else
			text = ("SQUAD 0/%d   \u{00B7}   %s"):format(pad.def.squadMax, m:GetAttribute("IdleText") or "STEP INTO THE CIRCLE")
		end
		pad.sign.Text = text
	end
end

-- (ops 1) a truck is a Highway truck until somebody deploys to the WAR with it; empty again, it is a Highway truck again
local War = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("WarConfig"))
local function setPadMode(pad, mode, war) -- war = the mode of the war (WarConfig.MODES)
	local def = PlaceConfig.MODES[mode]
	if not def or (pad.mode == mode and pad.war == war) then return end
	pad.mode, pad.def, pad.war = mode, def, war
	pad.model:SetAttribute("War", war)
	pad.model:SetAttribute("Mode", mode)
	local sub = pad.model:FindFirstChild("Sub", true)
	if sub and sub:IsA("TextLabel") then
		pad.sub = pad.sub or sub.Text
		sub.Text = mode == pad.base and pad.sub or ("War  \u{00B7}  %s  \u{00B7}  four seats"):format((War.mode(war) or War.MODES[1]).name:lower():gsub("^%l", string.upper))
	end
end

local function setMember(player, padName)
	if player.Parent and player:GetAttribute("QueuePad") ~= padName then player:SetAttribute("QueuePad", padName) end
end

local function setBoarded(players, on)
	for _, p in ipairs(players) do
		if p.Parent then p:SetAttribute("Boarded", on or nil) end
	end
end

local function depart(pad)
	pad.state = "Departing"
	local squad = table.clone(pad.members)
	local rollAt = pad.convoy and now() + CONVOY_ROLL or nil
	pad.model:SetAttribute("DepartedAt", rollAt)
	if pad.convoy then setBoarded(squad, true) end
	publish(pad)
	local ch = pad.mode == "Campaign" and (pad.chapter or (squad[1] and tonumber(squad[1]:GetAttribute("SelectedChapter"))) or 1) or nil
	for _, p in ipairs(squad) do
		queueEvent:FireClient(p, { kind = "depart", mode = pad.mode, chapter = ch, pad = pad.model.Name, rollAt = rollAt })
	end
	task.wait(pad.convoy and CONVOY_DELAY or DEPART_DELAY)
	local still = {}
	for _, p in ipairs(squad) do
		if p.Parent and p:GetAttribute("Mode") == "Lobby" then table.insert(still, p) end
	end
	local ok, message = false, "Nobody is left in the squad."
	if #still > 0 then ok, message = Travel.toMatch(still, pad.mode, ch and { chapter = ch } or pad.war and { war = pad.war } or nil) end
	if ok then
		print(("[QueueService] %d player(s) left for %s"):format(#still, pad.mode))
		-- they're on their way; the convoy is out of sight by now
		task.wait(8)
		setBoarded(still, false) -- anyone still here didn't make it
	else
		warn("[QueueService] Departure failed: " .. tostring(message))
		setBoarded(still, false)
		for _, p in ipairs(still) do
			queueEvent:FireClient(p, { kind = "failed", message = message })
		end
	end
	pad.state = "Idle"
	pad.endsAt = nil
	pad.ready = nil
	pad.counted = nil
	pad.model:SetAttribute("DepartedAt", nil) -- the convoy is back at the kerb
	pad.cooldownUntil = os.clock() + RETRY_COOLDOWN
	publish(pad)
end

local ALONE_TIME, FRIEND_TIME, PARTY_TIME, FULL_TIME = 10, 30, 45, 30
-- a friend is still walking around in here: they get the time to climb in too
local friends = {} -- "a:b" -> bool
local function friendHere(player)
	if not player then return false end
	local any = false
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player and p:GetAttribute("Mode") == "Lobby" and p:GetAttribute("QueuePad") == nil then
			local key = player.UserId .. ":" .. p.UserId
			if friends[key] == nil then
				friends[key] = false
				local ok, yes = pcall(player.IsFriendsWith, player, p.UserId)
				friends[key] = ok and yes == true
			end
			any = any or friends[key]
		end
	end
	return any
end
local function tick(pad)
	if pad.state == "Departing" then return end
	if pad.mode ~= pad.base and #pad.members == 0 and os.clock() > (pad.holdMode or 0) then setPadMode(pad, pad.base) end
	local open = pad.def.enabled == true

	-- who's standing in it
	local kept = {}
	for _, p in ipairs(pad.members) do
		if p.Parent and standingIn(p, pad) then table.insert(kept, p) else setMember(p, nil) end
	end
	pad.members = kept
	for _, p in ipairs(Players:GetPlayers()) do
		if not table.find(pad.members, p) and p:GetAttribute("QueuePad") == nil and standingIn(p, pad) then
			if not open then
				setMember(p, pad.model.Name) -- shown the "in development" card, never queued
			elseif #pad.members < pad.def.squadMax then
				table.insert(pad.members, p)
				setMember(p, pad.model.Name)
			end
		elseif not open and p:GetAttribute("QueuePad") == pad.model.Name and not standingIn(p, pad) then
			setMember(p, nil)
		end
	end
	if not open then
		pad.members = {}
		pad.state = "Locked"
		publish(pad)
		return
	end

	-- countdown
	if #pad.members == 0 then
		pad.endsAt = nil
		pad.ready = nil
		pad.counted = nil
	elseif os.clock() >= pad.cooldownUntil and (not pad.endsAt or pad.counted ~= #pad.members) then
		-- Alex, Dec 24: 10 seconds when you are alone, 30 to 60 with a party. ENTER from everyone leaves at once.
		local n, more = #pad.members, #pad.members > (pad.counted or 0)
		local secs = n >= pad.def.squadMax and FULL_TIME or n > 1 and PARTY_TIME or friendHere(pad.members[1]) and FRIEND_TIME or ALONE_TIME
		local ends = now() + secs
		if not pad.endsAt then pad.endsAt = ends
		elseif more and n < pad.def.squadMax then pad.endsAt = math.max(pad.endsAt, ends) -- one more got in: time for the next
		else pad.endsAt = math.max(math.min(pad.endsAt, ends), now() + 8) end
		pad.counted = n
	end
	pad.state = pad.endsAt and "Counting" or "Idle"
	publish(pad)
	if pad.endsAt and now() >= pad.endsAt then task.spawn(depart, pad) end
end

local function addPad(model)
	if pads[model] or not model:IsA("Model") then return end
	local s = padState(model)
	if s then
		pads[model] = s
		model:SetAttribute("DepartedAt", nil)
		publish(s)
	end
end
for _, m in ipairs(padsFolder:GetChildren()) do addPad(m) end
padsFolder.ChildAdded:Connect(addPad)
padsFolder.ChildRemoved:Connect(function(m) pads[m] = nil end)

-- a teleport that fails after it started: they're free to queue again
Travel.onFailed(function(player)
	if player.Parent then
		player:SetAttribute("QueuePad", nil)
		player:SetAttribute("Boarded", nil)
		queueEvent:FireClient(player, { kind = "failed", message = "The teleport failed. Try again in a moment." })
	end
end)

Players.PlayerRemoving:Connect(function(p)
	for _, pad in pairs(pads) do
		local i = table.find(pad.members, p)
		if i then table.remove(pad.members, i) end
	end
end)

task.spawn(function()
	while true do
		task.wait(0.2)
		for _, pad in pairs(pads) do
			local ok, err = pcall(tick, pad)
			if not ok then warn("[QueueService] " .. tostring(err)) end
		end
	end
end)

-- DEPLOY from the lobby hub (Nov 21 2026): puts you in the boarding box of the mode's convoy,
-- so joining works exactly like walking there (the countdown, the squad, stepping out to leave)
local hubDeploy = HG.Remotes:FindFirstChild("HubDeploy")
if not hubDeploy then
	hubDeploy = Instance.new("RemoteEvent")
	hubDeploy.Name = "HubDeploy"
	hubDeploy.Parent = HG.Remotes
end
local lastDeploy = {}
-- three trucks: a friend's truck first, then one that is already filling up, then the first empty one
local function pickPad(player, mode, war)
	local best, score
	for _, pad in pairs(pads) do
		local fits = pad.mode == mode and (mode ~= "War" or pad.war == war or #pad.members == 0) or (mode == "War" and pad.truck and pad.mode == pad.base and #pad.members == 0) -- any empty truck can go to the war
		if fits and pad.state ~= "Departing" and pad.state ~= "Locked" and #pad.members < pad.def.squadMax then
			local s = (#pad.members > 0 and 10 or 0) - (tonumber(pad.model:GetAttribute("Truck")) or 1)
			for _, p in ipairs(pad.members) do
				local ok, friend = pcall(player.IsFriendsWith, player, p.UserId)
				if ok and friend then s += 100 end
			end
			if not best or s > score then best, score = pad, s end
		end
	end
	return best
end
hubDeploy.OnServerEvent:Connect(function(player, mode, chapterNum, war)
	if type(mode) ~= "string" then return end
	-- while you wait in the box: "__go" leaves as soon as everyone in it has said so, "__leave" steps out
	if mode == "__go" or mode == "__leave" then
		for _, pad in pairs(pads) do
			if table.find(pad.members, player) and pad.state == "Counting" and pad.endsAt then
				if mode == "__go" then
					pad.ready = pad.ready or {}
					pad.ready[player] = true
					for _, p in ipairs(pad.members) do if not pad.ready[p] then return end end
					pad.endsAt = math.min(pad.endsAt, now() + 1.2)
				else
					local char = player.Character
					local a = pad.model:FindFirstChild("Arrival")
					if not char then return end
					local out = a and a.CFrame or (pad.zone or pad.center).CFrame * CFrame.new(0, 3.2, 14)
					if pad.truck then if _G.TLN_LeaveTruck then _G.TLN_LeaveTruck(player) end
					elseif standingIn(player, pad) then char:PivotTo(out) end
				end
				return
			end
		end
		return
	end
	if os.clock() - (lastDeploy[player] or 0) < 2 then return end
	lastDeploy[player] = os.clock()
	mode = PlaceConfig.resolveMode(mode)
	if player:GetAttribute("Mode") ~= "Lobby" or player:GetAttribute("Boarded") or player:GetAttribute("QueuePad") then return end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then return end
	local ch = math.clamp(math.floor(tonumber(chapterNum) or 1), 1, 3)
	if mode == "Campaign" then
		player:SetAttribute("SelectedChapter", ch)
	end
	war = mode == "War" and (War.mode(war) or War.mode(War.DEFAULT)).id or nil
	local chosen = pickPad(player, mode, war)
	for _, pad in ipairs(chosen and { chosen } or {}) do
		if pad.mode ~= mode or pad.war ~= war then pad.holdMode = os.clock() + 8 setPadMode(pad, mode, war) end
		if pad.truck and _G.TLN_BoardTruck then
			_G.TLN_BoardTruck(player, pad.model)
			return
		end
		if player.Parent then
			if mode == "Campaign" then
				pad.chapter = ch
				pad.model:SetAttribute("Chapter", ch)
			end
			local spot
			if pad.zone then
				local z = pad.zone
				local off = Vector3.new((math.random() - 0.5) * z.Size.X * 0.5, 0, (math.random() - 0.5) * z.Size.Z * 0.5)
				spot = z.CFrame * CFrame.new(off.X, -z.Size.Y / 2 + 3.2, off.Z)
			else
				spot = pad.center.CFrame * CFrame.new(0, 3.2, 0)
			end
			char:PivotTo(CFrame.new(spot.Position) * (pad.zone or pad.center).CFrame.Rotation)
			return
		end
	end
end)
Players.PlayerRemoving:Connect(function(p) lastDeploy[p] = nil end)

print("[QueueService] Active - " .. #padsFolder:GetChildren() .. " pads")

-- (trucks 1) Dec 24 2026

-- (engine 1) Dec 26 2026

-- (modes 1) Dec 26 2026
