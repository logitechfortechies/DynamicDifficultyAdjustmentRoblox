--!nocheck
-- WeaponAbilityServer (Script, ServerScriptService, all places: keep identical) - Dec 23 2026
-- The unique ability of the weapon in your hands (WeaponAbilities). The client only asks; this checks that you are alive
-- and free, that you own the weapon and hold it, and that it is ready. State is published as player attributes, so
-- WeaponServer, EnemyBrain and every client read the same thing:
--   GhostUntil / StormUntil   server time the ability ends        AbilityReady_<weaponId>   server time it is ready again
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HG = ReplicatedStorage:WaitForChild("HorrorGame")
local remotes, modules = HG:WaitForChild("Remotes"), HG:WaitForChild("Modules")
local Abilities = require(modules:WaitForChild("WeaponAbilities"))
local ServerInventory = require(modules:WaitForChild("ServerInventory"))

local remote = remotes:FindFirstChild("WeaponAbility")
if not remote then
	remote = Instance.new("RemoteEvent")
	remote.Name = "WeaponAbility"
	remote.Parent = remotes
end

local ready = {} -- player -> { weaponId -> server time }
local lastAsk = {}

local function holds(player, char, id, ab)
	if ab.melee then
		local d = player:GetAttribute("MeleeDrawn")
		return d == id or (d == nil and player:GetAttribute("MeleeWeapon") == id)
	end
	for _, m in ipairs(char:GetChildren()) do
		if m:GetAttribute("_TLNServerWeapon") == true and m:GetAttribute("WeaponId") == id then return true end
	end
	return false
end

local RUN = {}
function RUN.Ghost(player, _, now, ab)
	player:SetAttribute("GhostUntil", now + ab.time)
	return true
end
function RUN.Storm(player, _, now, ab)
	player:SetAttribute("StormUntil", now + ab.time)
	return true
end
function RUN.Flash(player, id, _, ab, dir)
	return _G.TLN_FlashDraw ~= nil and _G.TLN_FlashDraw(player, id, dir, ab) == true
end

remote.OnServerEvent:Connect(function(player, id, dir)
	local ab = type(id) == "string" and Abilities[id] or nil
	if not ab or not RUN[ab.id] or workspace:GetAttribute("MatchMode") == "War" then return end
	local clock = os.clock()
	if clock - (lastAsk[player] or 0) < 0.15 then return end
	lastAsk[player] = clock
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or hum.SeatPart ~= nil then return end
	if player:GetAttribute("InGame") ~= true and player:GetAttribute("InRing") ~= true and (ab.melee or player:GetAttribute("InRange") ~= true) then return end
	if char:GetAttribute("Downed") == true or char:GetAttribute("IsGrabbed") == true or player:GetAttribute("IsGrabbed") == true then return end
	if ServerInventory.GetTotalQuantity(player, id) < 1 or not holds(player, char, id, ab) then return end
	local now = workspace:GetServerTimeNow()
	ready[player] = ready[player] or {}
	if now < (ready[player][id] or 0) - 0.1 then return end
	if typeof(dir) ~= "Vector3" or dir ~= dir then dir = nil end
	local ok, done = pcall(RUN[ab.id], player, id, now, ab, dir)
	if not ok then warn("[WeaponAbility] " .. tostring(done)) return end
	if not done then return end
	ready[player][id] = now + ab.cooldown
	player:SetAttribute("AbilityReady_" .. id, now + ab.cooldown)
	remote:FireAllClients(player, id, now + ab.time)
end)

local function reset(player)
	player.CharacterAdded:Connect(function()
		player:SetAttribute("GhostUntil", nil)
		player:SetAttribute("StormUntil", nil)
	end)
end
for _, p in ipairs(Players:GetPlayers()) do reset(p) end
Players.PlayerAdded:Connect(reset)
Players.PlayerRemoving:Connect(function(p) ready[p], lastAsk[p] = nil, nil end)

-- (war 1) Dec 25 2026
