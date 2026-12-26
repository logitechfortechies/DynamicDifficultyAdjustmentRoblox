-- InventoryService
--
-- Server-authoritative inventory and the permanent stash (extraction loop).
--  * Each player's STASH is saved in a DataStore, plus the gear they carry
--    while they're in the Sanctuary. Gear carried into the ward is at risk:
--    it's only saved again once you extract. Leave mid-raid and it's gone.
--    (Studio needs Game Settings > Security > "Enable Studio Access to API
--    Services" for saving to work there; without it the game runs, the stash
--    just isn't saved.)
--  * New players get a starter kit plus a few items in their stash. A player
--    with nothing at all gets the starter kit again so nobody gets stuck.
--  * The client reports what it holds (InventoryReport). The server keeps the
--    LOWER count per item: spending ammo and discarding are respected, but the
--    client can never create items.
--  * After a server-side change (loading, stash moves, a melee weapon breaking,
--    dying) the full inventory is pushed to the client (InventorySync).
--  * Dying in the ward drops everything you carry in a searchable bag
--    (LootService builds it, GameHooks.DropBag).
--  * Stash moves only work in the Sanctuary: at the stash chest, or anywhere there through
--    the lobby hub's CHARACTER tab (Nov 21 2026).
--  * GameHooks StashCount / StashTake / StashGive (BindableFunctions) let the Sanctuary
--    camp (WardSecretsService) pay build and craft costs from the stash and store results.
--  * Saves are session-locked (UpdateAsync): one server owns a player's save
--    at a time. A teleport between the lobby and a match place hands it over -
--    the old server releases it when the player leaves, the new one waits for
--    that before it loads - so a teleport can't load an old save or dupe items.

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage     = game:GetService("ServerStorage")
local DataStoreService  = game:GetService("DataStoreService")

local modules         = ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Modules")
local ItemRegistry    = require(modules:WaitForChild("ItemRegistry"))
local ServerInventory = require(modules:WaitForChild("ServerInventory"))
local ItemPayload     = require(modules:WaitForChild("ItemPayload"))

local remotes      = ReplicatedStorage.HorrorGame:WaitForChild("Remotes")
local syncEvent    = remotes:WaitForChild("InventorySync")
local reportEvent  = remotes:WaitForChild("InventoryReport")
local stashRequest = remotes:WaitForChild("StashRequest")
local stashSync    = remotes:WaitForChild("StashSync")
local clientReady  = remotes:WaitForChild("ClientReady")
local hooks        = ServerStorage:WaitForChild("GameHooks")

local STORE_NAME = "TLN_PlayerData_v1"
local STARTER_KIT = {
	{ id = "Handgun", q = 1 }, { id = "Ammo9mm", q = 24 }, { id = "GreenHerb", q = 1 }, { id = "Crowbar", q = 1 },
}
local WELCOME_STASH = { Shotgun = 1, AmmoShotgun = 12, HealthInjector = 1, Scrap = 3, GunPowder = 3 }
local STASH_RANGE = 16
local MAX_SLOTS = ServerInventory.Config.MaxSlots

local store = nil
do
	local ok, result = pcall(function() return DataStoreService:GetDataStore(STORE_NAME) end)
	if ok then store = result else warn("[InventoryService] DataStore unavailable - stash won't be saved: " .. tostring(result)) end
end

-- player -> { stash = {id = count}, loaded = bool (safe to save), synced = bool,
--             lastPush = clock, lastSave = clock, saveQueued = bool }
local profiles = {}

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function itemList(player)
	local list, inv = {}, ServerInventory.GetInventory(player)
	for i = 1, ServerInventory.GetMaxSlots(player) do
		local s = inv[i]
		if s and s.quantity > 0 then table.insert(list, { id = s.id, q = s.quantity }) end
	end
	return list
end

-- admin weapons (registry admin = true) never leave you: not with the bag when you die, and they stay in the save while you
-- are deployed. Returns them, and the rest of the list.
local function keepers(list)
	local keep, rest = {}, {}
	for _, e in ipairs(list) do
		local reg = ItemRegistry.get(e.id)
		table.insert((reg and reg.admin == true) and keep or rest, e)
	end
	return keep, rest
end

local function freeSlots(player)
	local n, inv = 0, ServerInventory.GetInventory(player)
	for i = 1, ServerInventory.GetMaxSlots(player) do if not inv[i] then n += 1 end end
	return n
end

local function setInventory(player, list)
	ServerInventory.ClearPlayer(player)
	for _, e in ipairs(list) do
		if type(e) == "table" and ItemRegistry.get(e.id) then
			ServerInventory.AddItem(player, e.id, math.max(1, math.floor(tonumber(e.q) or 1)))
		end
	end
end

local function pushSync(player)
	local prof = profiles[player]
	local slots, inv = {}, ServerInventory.GetInventory(player)
	for i = 1, ServerInventory.GetMaxSlots(player) do
		local s = inv[i]
		if s and s.quantity > 0 then
			local p = ItemPayload.build(s.id, s.quantity)
			if p then table.insert(slots, { slot = i, item = p }) end
		end
	end
	syncEvent:FireClient(player, { slots = slots })
	if prof then
		prof.synced = true
		prof.lastPush = os.clock()
	end
end

local function pushStash(player, message)
	local prof = profiles[player]
	if not prof then return end
	local list = {}
	for id, n in pairs(prof.stash) do
		if n > 0 then
			local d = ItemRegistry.get(id)
			table.insert(list, { id = id, count = n, name = d and d.name or id, stackable = d and d.stackable or false })
		end
	end
	table.sort(list, function(a, b) return a.name < b.name end)
	stashSync:FireClient(player, { stash = list, message = message, saving = store ~= nil and prof.loaded })
end

---------------------------------------------------------------------------
-- Save / load
---------------------------------------------------------------------------
local LOCK_STALE = 240 -- a crashed server's lock expires after this
local LOCK_WAIT  = 30  -- how long a joining server waits for the last one to let go
local AUTOSAVE   = 60  -- also keeps the lock fresh

local function keyFor(player) return "u_" .. player.UserId end

local function lockIsForeign(lock)
	if type(lock) ~= "table" or lock.job == game.JobId then return false end
	-- a Studio playtest (JobId "") never holds up a live server
	if lock.job == "" then return false end
	return (os.time() - (tonumber(lock.t) or 0)) < LOCK_STALE
end

-- release = true on the last save (leaving / shutdown): drops our lock so the
-- server the player goes to next can load
local function save(player, why, release)
	local prof = profiles[player]
	if not prof or not prof.loaded or not store or player.UserId <= 0 then return end
	if prof.leaving and not release then return end
	-- gear out in the ward is at risk: only saved once you're back
	local carried = (player:GetAttribute("Mode") == "Survival") and keepers(itemList(player)) or itemList(player)
	local stash = prof.stash
	-- Studio QA (Workspace attribute QA_NoSave): a test session writes back the
	-- inventory and stash it loaded with, so playtesting the ward doesn't wipe
	-- the tester's real gear. Locks are still claimed and released as normal.
	if prof.qaSnapshot and workspace:GetAttribute("QA_NoSave") == true and game:GetService("RunService"):IsStudio() then
		carried, stash = prof.qaSnapshot.inventory, prof.qaSnapshot.stash
	end
	local snap = { v = 1, stash = table.clone(stash), inventory = carried }
	prof.lastSave = os.clock()
	for attempt = 1, 3 do
		local lost = false
		local ok, err = pcall(function()
			store:UpdateAsync(keyFor(player), function(old)
				if type(old) == "table" and lockIsForeign(old.lock) then
					lost = true
					return nil -- another server owns this save now: don't write
				end
				snap.lock = (not release) and { job = game.JobId, t = os.time() } or nil
				return snap
			end)
		end)
		if ok then
			if lost then
				prof.loaded = false
				warn(("[InventoryService] Another server took over %s's save - stopped saving here"):format(player.Name))
			end
			return
		end
		warn(("[InventoryService] Save attempt %d failed for %s (%s): %s"):format(attempt, player.Name, why, tostring(err)))
		task.wait(attempt)
	end
end

local function queueSave(player)
	local prof = profiles[player]
	if not prof or prof.saveQueued then return end
	prof.saveQueued = true
	task.delay(math.max(0, 6 - (os.clock() - (prof.lastSave or 0))), function()
		prof.saveQueued = false
		if player.Parent then save(player, "queued") end
	end)
end

local function inWar(player)
	if workspace:GetAttribute("MatchMode") == "War" then return true end
	if game.PrivateServerId == "" then return false end
	local ok, jd = pcall(function() return player:GetJoinData() end)
	local td = ok and type(jd) == "table" and jd.TeleportData
	return type(td) == "table" and td.mode == "War"
end
local function load(player)
	if inWar(player) then
		profiles[player] = { stash = {}, loaded = false, synced = false, lastPush = 0, lastSave = 0, war = true }
		ServerInventory.ClearPlayer(player)
		return
	end
	local data, readOk, claimed = nil, (store == nil), false -- no store: nothing to protect
	if store and player.UserId > 0 then
		local t0, errors = os.clock(), 0
		while player.Parent do
			local foreign = false
			local ok, err = pcall(function()
				store:UpdateAsync(keyFor(player), function(old)
					old = type(old) == "table" and old or nil
					data = old
					if old and lockIsForeign(old.lock) then
						foreign = true
						return nil -- still owned by another server: don't write
					end
					local d = old and table.clone(old) or { v = 1 }
					d.lock = { job = game.JobId, t = os.time() }
					return d
				end)
			end)
			if ok and not foreign then
				readOk, claimed = true, true
				break
			elseif ok then
				-- the server the player just teleported from still has it: it lets
				-- go when they leave it, so wait for that
				readOk = true
				if os.clock() - t0 > LOCK_WAIT then break end
				task.wait(1.5)
			else
				errors += 1
				warn(("[InventoryService] Load attempt %d failed for %s: %s"):format(errors, player.Name, tostring(err)))
				-- Studio without "Enable Studio Access to API Services": retrying won't help
				local msg = tostring(err)
				if errors >= 3 or msg:find("API access") or msg:find("StudioAccessToApis") then break end
				task.wait(1.5 * errors)
			end
		end
	end
	if not player.Parent then return end

	local prof = { stash = {}, loaded = false, synced = false, lastPush = 0, lastSave = 0 }
	profiles[player] = prof
	local list
	local hasSave = type(data) == "table" and (data.stash ~= nil or data.inventory ~= nil)
	if hasSave then
		for id, n in pairs(data.stash or {}) do
			if ItemRegistry.get(id) and tonumber(n) and n > 0 then prof.stash[id] = math.floor(n) end
		end
		list = data.inventory or {}
		if #list == 0 and next(prof.stash) == nil then list = STARTER_KIT end
	else
		list = STARTER_KIT
		if readOk then -- a genuinely new player (not a failed read)
			for id, n in pairs(WELCOME_STASH) do prof.stash[id] = n end
		end
	end
	setInventory(player, list)
	if game:GetService("RunService"):IsStudio() then
		prof.qaSnapshot = { inventory = itemList(player), stash = table.clone(prof.stash) } -- QA_NoSave (see save)
	end
	-- never save over data we failed to read or don't own
	prof.loaded = claimed and store ~= nil
	if store and not prof.loaded then
		warn("[InventoryService] Could not claim " .. player.Name .. "'s save - playing without saving this session.")
	end
end

---------------------------------------------------------------------------
-- Join / leave
---------------------------------------------------------------------------
local function onCharacterAdded(player, char)
	local hum = char:WaitForChild("Humanoid", 10)
	if not hum then return end
	hum.Died:Connect(function()
		if player:GetAttribute("Mode") ~= "Survival" or not profiles[player] then return end
		local list = itemList(player)
		local root = char:FindFirstChild("HumanoidRootPart")
		local pos = root and root.Position or char:GetPivot().Position
		if pos.Y < -50 then
			local sp = workspace:FindFirstChild("SurvivalSpawn")
			pos = sp and sp.Position + Vector3.new(0, 1, 0) or pos
		end
		local kept
		kept, list = keepers(list)
		setInventory(player, kept)
		pushSync(player)
		if #list > 0 then hooks.DropBag:Fire(pos, list, player.DisplayName) end
		print(("[InventoryService] %s died in the ward and dropped %d item stacks"):format(player.Name, #list))
	end)
end

local function onPlayerAdded(player)
	local ready = false
	local conn
	conn = clientReady.OnServerEvent:Connect(function(p)
		if p == player then ready = true; conn:Disconnect() end
	end)
	player.CharacterAdded:Connect(function(c) onCharacterAdded(player, c) end)
	if player.Character then task.spawn(onCharacterAdded, player, player.Character) end
	player:GetAttributeChangedSignal("Mode"):Connect(function()
		task.spawn(save, player, "mode " .. tostring(player:GetAttribute("Mode")))
	end)

	load(player)
	-- arrived in a match: what you carry is at risk from now on
	if player:GetAttribute("Mode") == "Survival" then task.spawn(save, player, "deployed") end
	player:SetAttribute("BagLoaded", true)
	local t0 = os.clock()
	while player.Parent and not ready and os.clock() - t0 < 8 do task.wait(0.2) end
	if conn.Connected then conn:Disconnect() end
	if not player.Parent then return end
	task.wait(0.5)
	pushSync(player)
	pushStash(player)
	print(("[InventoryService] %s loaded (%s)"):format(player.Name, profiles[player] and profiles[player].loaded and "saving on" or "saving off"))
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(onPlayerAdded, p) end

Players.PlayerRemoving:Connect(function(player)
	local prof = profiles[player]
	if prof then prof.leaving = true end
	save(player, "leave", true)
	profiles[player] = nil
	ServerInventory.ClearPlayer(player)
end)

game:BindToClose(function()
	local pending = 0
	for _, p in ipairs(Players:GetPlayers()) do
		pending += 1
		task.spawn(function()
			save(p, "shutdown", true)
			pending -= 1
		end)
	end
	local t0 = os.clock()
	local limit = game:GetService("RunService"):IsStudio() and 3 or 25
	while pending > 0 and os.clock() - t0 < limit do task.wait(0.1) end
end)

task.spawn(function()
	while true do
		task.wait(AUTOSAVE)
		for player, prof in pairs(profiles) do
			if prof.loaded and not prof.leaving and player.Parent then task.spawn(save, player, "autosave") end
		end
	end
end)

---------------------------------------------------------------------------
-- Client reports: keep the lower count
---------------------------------------------------------------------------
reportEvent.OnServerEvent:Connect(function(player, counts)
	local prof = profiles[player]
	if not prof or not prof.synced or type(counts) ~= "table" then return end
	if os.clock() - prof.lastPush < 2 then return end -- a sync may still be in flight
	local ids, inv = {}, ServerInventory.GetInventory(player)
	for i = 1, ServerInventory.GetMaxSlots(player) do local s = inv[i]; if s then ids[s.id] = true end end
	for id in pairs(ids) do
		local serverQ = ServerInventory.GetTotalQuantity(player, id)
		local clientQ = tonumber(counts[id]) or 0
		if clientQ < serverQ then ServerInventory.RemoveById(player, id, serverQ - clientQ) end
	end
end)

---------------------------------------------------------------------------
-- Stash moves (Sanctuary only, at the stash chest)
---------------------------------------------------------------------------
local lastStashOp = {}
local function nearStash(player)
	-- the lobby hub (CHARACTER tab) reaches the stash from anywhere in the Sanctuary; the
	-- chest only exists in the lobby, so being there with a live character is enough
	local chest = workspace:FindFirstChild("Lobby") and workspace.Lobby:FindFirstChild("StashChest")
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return chest ~= nil and hum ~= nil and hum.Health > 0
end

stashRequest.OnServerEvent:Connect(function(player, req)
	local prof = profiles[player]
	if not prof or type(req) ~= "table" then return end
	if req.action == "refresh" then pushStash(player) return end
	if player:GetAttribute("Mode") ~= "Lobby" or not nearStash(player) then return end
	if os.clock() - (lastStashOp[player] or 0) < 0.15 then return end
	lastStashOp[player] = os.clock()

	local message = nil
	if req.action == "deposit" then
		local slot = tonumber(req.slot)
		local s = slot and ServerInventory.GetInventory(player)[slot]
		if not s then return end
		prof.stash[s.id] = (prof.stash[s.id] or 0) + s.quantity
		ServerInventory.RemoveItem(player, slot, s.quantity)
	elseif req.action == "withdraw" then
		local id = req.id
		local have = type(id) == "string" and prof.stash[id] or 0
		local d = have > 0 and ItemRegistry.get(id)
		if not d then return end
		local amount = d.stackable and math.min(have, d.maxStack or 100) or 1
		local needsSlot = (not d.stackable) or ServerInventory.GetTotalQuantity(player, id) == 0
		if needsSlot and freeSlots(player) <= 0 then
			message = "YOUR INVENTORY IS FULL"
		else
			local ok = ServerInventory.AddItem(player, id, amount)
			if ok then
				prof.stash[id] = have - amount
				if prof.stash[id] <= 0 then prof.stash[id] = nil end
			end
		end
	else
		return
	end
	pushSync(player)
	pushStash(player, message)
	queueSave(player)
end)

---------------------------------------------------------------------------
-- Hooks from other systems
---------------------------------------------------------------------------
hooks:WaitForChild("InventoryChanged").Event:Connect(function(player)
	if player and player.Parent then pushSync(player) end
end)

-- stash access for the Sanctuary camp (WardSecretsService CampRequest)
local function hookFn(name, fn)
	local h = hooks:FindFirstChild(name)
	if not h then
		h = Instance.new("BindableFunction")
		h.Name = name
		h.Parent = hooks
	end
	h.OnInvoke = fn
end
hookFn("StashCount", function(player, id)
	local prof = profiles[player]
	return prof and type(id) == "string" and (prof.stash[id] or 0) or 0
end)
hookFn("StashTake", function(player, id, qty)
	local prof = profiles[player]
	qty = math.floor(tonumber(qty) or 0)
	if not prof or type(id) ~= "string" or qty <= 0 or (prof.stash[id] or 0) < qty then return false end
	prof.stash[id] -= qty
	if prof.stash[id] <= 0 then prof.stash[id] = nil end
	pushStash(player)
	queueSave(player)
	return true
end)
hookFn("StashGive", function(player, id, qty)
	local prof = profiles[player]
	qty = math.floor(tonumber(qty) or 0)
	if not prof or type(id) ~= "string" or qty <= 0 or not ItemRegistry.get(id) then return false end
	prof.stash[id] = (prof.stash[id] or 0) + qty
	pushStash(player)
	queueSave(player)
	return true
end)
-- Extracting changes Mode to "Extracted" (LobbyService), which already saves
-- what the player carries; the teleport home then saves and releases.

print("[InventoryService] Active (" .. (store and "DataStore ready" or "no DataStore") .. ")")

-- (war 1) Dec 25 2026

-- (bag 1) Dec 25 2026
