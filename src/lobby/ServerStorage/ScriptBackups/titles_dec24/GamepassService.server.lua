-- GamepassService (server, both places)
-- Checks & grants Game Pass perks via MarketplaceService, replicates Pass_* attributes,
-- handles live purchase completion, and exposes Air Support (Raijin 1-1) calls in the Ward.

local Players            = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage  = game:GetService("ReplicatedStorage")
local ServerStorage      = game:GetService("ServerStorage")
local RunService         = game:GetService("RunService")

local HG      = ReplicatedStorage:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local Remotes = HG:WaitForChild("Remotes")
local Config  = require(Modules:WaitForChild("GamepassConfig"))
local PlaceConfig = require(Modules:WaitForChild("PlaceConfig"))
local ServerInventory = require(Modules:WaitForChild("ServerInventory"))
local Emblems = require(Modules:WaitForChild("Emblems"))
local hooks   = ServerStorage:WaitForChild("GameHooks")
local gameHint = Remotes:FindFirstChild("GameHint")

local IS_MATCH = PlaceConfig.isMatch()

local airSupportRemote = Remotes:FindFirstChild("CallAirSupport")
if not airSupportRemote then
	airSupportRemote = Instance.new("RemoteEvent")
	airSupportRemote.Name = "CallAirSupport"
	airSupportRemote.Parent = Remotes
end

local ALL_SPELLS = { "Kitsunebi", "Onibi", "Ibara", "Kodama", "Kekkai", "Ishigaki", "Iwanami", "Kagutsuchi" }
local kitGrantedThisRaid = {}
local marineIssued = {}
local airSupportUsed = {}

local function applyPerks(player)
	if not player or not player.Parent then return end
	local extra = player:GetAttribute("Pass_ExtraSlots") == true
	player:SetAttribute("InventorySlots", extra and 23 or 15)

	if player:GetAttribute("Pass_Onmyodo") == true then
		for _, id in ipairs(ALL_SPELLS) do
			local cur = tonumber(player:GetAttribute("SpellLv_" .. id)) or 0
			if cur < 1 then
				player:SetAttribute("SpellLv_" .. id, 1)
			end
		end
	end

	if IS_MATCH and player:GetAttribute("Pass_Gunship") == true and not airSupportUsed[player] then
		player:SetAttribute("AirSupportReady", true)
	end

	-- Federation Marine: the rifle is lent (RosterService takes it back on the way home), the rest is yours
	if player:GetAttribute("Pass_Marine") == true then
		if player.Character then task.spawn(Emblems.wear, player.Character, "Federation") end
		if IS_MATCH and not marineIssued[player] then
			marineIssued[player] = true
			task.delay(4.2, function()
				if not player.Parent then return end
				local got = {}
				if _G.TLN_Lend and _G.TLN_Lend(player, "M4", 1) then got[#got + 1] = "M4A1 (on loan)" end
				if ServerInventory.GetTotalQuantity(player, "AmmoRifle") < 60 and ServerInventory.AddItem(player, "AmmoRifle", 60) then got[#got + 1] = "60 rifle rounds" end
				if ServerInventory.GetTotalQuantity(player, "HealthInjector") < 1 and ServerInventory.AddItem(player, "HealthInjector", 1) then got[#got + 1] = "health injector" end
				if #got == 0 then return end
				local ic = hooks:FindFirstChild("InventoryChanged")
				if ic then ic:Fire(player) end
				if gameHint then gameHint:FireClient(player, "Federation Marines: " .. table.concat(got, ", "), "info") end
			end)
		end
	end

	-- Tactical Starter Kit: top up once per raid in the ward after inventory loads
	if IS_MATCH and player:GetAttribute("Pass_TacticalKit") == true and not kitGrantedThisRaid[player] then
		kitGrantedThisRaid[player] = true
		task.delay(3.5, function()
			if not player.Parent then return end
			local changed = false
			if ServerInventory.GetTotalQuantity(player, "USP") < 1 and ServerInventory.GetTotalQuantity(player, "Handgun") < 1 then
				if ServerInventory.AddItem(player, "USP", 1) then changed = true end
			end
			if ServerInventory.GetTotalQuantity(player, "Ammo9mm") < 24 then
				if ServerInventory.AddItem(player, "Ammo9mm", 24) then changed = true end
			end
			if ServerInventory.GetTotalQuantity(player, "HealthInjector") < 1 then
				if ServerInventory.AddItem(player, "HealthInjector", 1) then changed = true end
			end
			if ServerInventory.GetTotalQuantity(player, "Grenade") < 1 then
				if ServerInventory.AddItem(player, "Grenade", 1) then changed = true end
			end
			if changed then
				local invChanged = hooks:FindFirstChild("InventoryChanged")
				if invChanged then invChanged:Fire(player) end
				if gameHint then
					gameHint:FireClient(player, "Starter kit: SFP9 pistol, 9mm rounds, injector, grenade", "info")
				end
			end
		end)
	end
end

local function checkPasses(player)
	for _, pass in ipairs(Config.PASSES) do
		local owned = false
		if player.UserId > 0 and pass.id ~= 0 then
			local ok, res = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.id)
			end)
			if ok and res == true then owned = true end
		end
		player:SetAttribute(pass.attr, owned)
	end
	applyPerks(player)
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
	if not purchased then return end
	local pass = Config.BY_ID[passId]
	if not pass then return end
	player:SetAttribute(pass.attr, true)
	applyPerks(player)
	if gameHint then
		gameHint:FireClient(player, ("%s is yours. Thank you."):format(pass.name), "info")
	end
end)

airSupportRemote.OnServerEvent:Connect(function(player)
	if not IS_MATCH then return end
	if player:GetAttribute("Pass_Gunship") ~= true then return end
	if airSupportUsed[player] then
		if gameHint then gameHint:FireClient(player, "Raijin 1-1 has already flown for you on this trip.", "locked") end
		return
	end
	if workspace:GetAttribute("GunshipBusy") == true then
		if gameHint then gameHint:FireClient(player, "Raijin 1-1 is already here. Wait until it leaves.", "locked") end
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local callHook = hooks:FindFirstChild("CallGunship")
	if not callHook then return end
	airSupportUsed[player] = true
	player:SetAttribute("AirSupportReady", false)
	callHook:Fire(root.Position, "gamepass")
	if gameHint then
		gameHint:FireClient(player, "Raijin 1-1: \"I see your smoke. Coming in.\"", "info")
	end
end)

local function sleeve(player) -- the emblem goes on again with every new body
	player.CharacterAppearanceLoaded:Connect(function(char)
		if player:GetAttribute("Pass_Marine") == true then task.wait(1) if char.Parent then Emblems.wear(char, "Federation") end end
	end)
end
for _, p in ipairs(Players:GetPlayers()) do sleeve(p) end
Players.PlayerAdded:Connect(function(player)
	sleeve(player)
	task.spawn(checkPasses, player)
end)
for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(checkPasses, p)
end
Players.PlayerRemoving:Connect(function(player)
	kitGrantedThisRaid[player] = nil
	marineIssued[player] = nil
	airSupportUsed[player] = nil
end)

_G.TLN_AdminSetPasses = function(p, enabled)
	if typeof(p) ~= "Instance" or not p:IsA("Player") then return false, "No player" end
	local on = (enabled ~= false)
	for _, pass in ipairs(Config.PASSES) do
		p:SetAttribute(pass.attr, on)
	end
	if on then
		airSupportUsed[p] = nil
		kitGrantedThisRaid[p] = nil
		marineIssued[p] = nil
	else
		p:SetAttribute("AirSupportReady", false)
	end
	applyPerks(p)
	local invChanged = hooks:FindFirstChild("InventoryChanged")
	if invChanged then invChanged:Fire(p) end
	return true, (on and ("All " .. #Config.PASSES .. " passes are on for " .. p.Name .. "") or ("Game Pass test overrides cleared for " .. p.Name))
end

print("[GamepassService] " .. #Config.PASSES .. " passes")

-- (store 1) Dec 24 2026: new passes, emblems
