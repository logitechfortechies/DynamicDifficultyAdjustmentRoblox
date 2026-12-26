-- HighwaySpellProfile (server, Tokoyo Death Highway only - Dec 22 2026)
-- WardSecretsService (the owner of the TLN_Progress_v1 save) is off in Endless, so nobody published what a player had
-- learned: every spell sat at its starting level and the three slots chosen in the Armory never came along.
-- This one only READS that save and publishes the spell part: SpellLv_<id>, SpellLoadout, CombosSeen. It never writes,
-- so it can't fight the lobby over the session lock.
if game.PlaceId ~= 85800212472359 and workspace:GetAttribute("PlaceMode") ~= "Endless" then return end

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local SpellData = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("SpellData"))

local store
do
	local ok, r = pcall(function() return DataStoreService:GetDataStore("TLN_Progress_v1") end)
	if ok then store = r else warn("[HighwaySpells] DataStore unavailable: " .. tostring(r)) end
end

local function loadoutOf(t)
	local out = {}
	for i = 1, 3 do
		local id = type(t) == "table" and t[i]
		local sp = type(id) == "string" and SpellData.SPELLS[id]
		if sp and not sp.ultimate and not table.find(out, id) then table.insert(out, id) end
	end
	for _, id in ipairs(SpellData.DEFAULT_LOADOUT or {}) do
		if #out < 3 and not table.find(out, id) then table.insert(out, id) end
	end
	return out
end

local function publish(player, save)
	local spells = type(save.spells) == "table" and save.spells or {}
	for _, id in ipairs(SpellData.ORDER) do
		local n = tonumber(spells[id])
		local lv = n and n == n and math.clamp(math.floor(n), 0, SpellData.MAX_LEVEL) or 0
		local have = tonumber(player:GetAttribute("SpellLv_" .. id)) or 0 -- a game pass may have granted it already
		player:SetAttribute("SpellLv_" .. id, math.max(lv, have, SpellData.SPELLS[id].start or 0))
	end
	player:SetAttribute("SpellLoadout", table.concat(loadoutOf(save.loadout), ","))
	local seen = {}
	for k, v in pairs(type(save.combos) == "table" and save.combos or {}) do
		if v == true and type(k) == "string" and SpellData.COMBOS[k] then table.insert(seen, k) end
	end
	table.sort(seen)
	player:SetAttribute("CombosSeen", table.concat(seen, ","))
end

local function onPlayer(player)
	publish(player, {}) -- starting spells right away
	if not store or player.UserId <= 0 then return end
	local opts = Instance.new("DataStoreGetOptions")
	opts.UseCache = false
	-- the lobby lets go of the save a moment after the teleport: read again until its lock is gone
	for attempt = 1, 6 do
		local ok, save = pcall(function() return (store:GetAsync("u_" .. player.UserId, opts)) end)
		if not player.Parent then return end
		if ok and type(save) == "table" then
			publish(player, save)
			if not save.lock then return end
		elseif ok then
			return -- a new player: nothing saved yet
		else
			warn("[HighwaySpells] read " .. attempt .. " for " .. player.Name .. ": " .. tostring(save))
			if tostring(save):find("API access") or tostring(save):find("StudioAccessToApis") then return end
		end
		task.wait(attempt * 1.5)
		if not player.Parent then return end
	end
end

Players.PlayerAdded:Connect(onPlayer)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(onPlayer, p) end
print("[HighwaySpells] Active - spell levels and loadout come from the lobby save (read only)")
