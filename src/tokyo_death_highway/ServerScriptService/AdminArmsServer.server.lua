--!nocheck
-- AdminArmsServer (Script, ServerScriptService, all places: keep identical) - Dec 23 2026
-- The three admin weapons (ItemRegistryData, admin = true) are given to one account only, by the server. They are never in
-- loot, shops, crates or crafting. The owner can trade them away in the Sanctuary (TradeService): whoever gets one keeps
-- it. The owner's own set is filled up again on the next visit.
local OWNER = 487656533
local GIVE = { { "ASVAL", 1 }, { "Minigun", 1 }, { "Katana", 1 }, { "Ammo9x39", 200 }, { "AmmoBelt", 600 } }

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local modules = ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Modules")
local PlaceConfig = require(modules:WaitForChild("PlaceConfig"))
local ServerInventory = require(modules:WaitForChild("ServerInventory"))
local hooks = game:GetService("ServerStorage"):WaitForChild("GameHooks")
if not PlaceConfig.isLobby() and not RunService:IsStudio() then return end

local Exclusives = require(modules:WaitForChild("Exclusives"))
local function listFor(player)
	local list = player.UserId == OWNER and table.clone(GIVE) or {}
	for gun in pairs(Exclusives.GUNS) do
		if Exclusives.may(player, gun) then
			table.insert(list, { gun, 1 })
			local reg = require(modules:WaitForChild("ItemRegistry")).get(gun)
			if player.UserId ~= OWNER and reg and reg.ammoId then table.insert(list, { reg.ammoId, 60 }) end
		end
	end
	return list
end
local function fill(player)
	local GIVE = listFor(player)
	if #GIVE == 0 then return end
	local count, give = hooks:WaitForChild("StashCount", 30), hooks:WaitForChild("StashGive", 30)
	if not count or not give then return end
	-- a stash that isn't loaded yet refuses the gift: try again
	local t0 = os.clock()
	for _, e in ipairs(GIVE) do
		while player.Parent and os.clock() - t0 < 60 do
			local have = count:Invoke(player, e[1]) + ServerInventory.GetTotalQuantity(player, e[1])
			if have >= e[2] then break end
			if give:Invoke(player, e[1], e[2] - have) then break end
			task.wait(1)
		end
	end
end
Players.PlayerAdded:Connect(function(p) task.wait(2) fill(p) end)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(function() task.wait(2) fill(p) end) end

-- (exclusive 1) Jan 1 2027
