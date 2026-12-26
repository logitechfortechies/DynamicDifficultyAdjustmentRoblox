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
					gameHint:FireClient(player, "TACTICAL STARTER KIT ISSUED — USP / 9mm / Injector / Grenade", "info")
				end
			end
		end)
	end
end

local function checkPasses(player)
	for _, pass in ipairs(Config.PASSES) do
		local owned = false
		if player.UserId > 0 then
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
		gameHint:FireClient(player, ("UNLOCKED: %s"):format(pass.name), "info")
	end
end)

airSupportRemote.OnServerEvent:Connect(function(player)
	if not IS_MATCH then return end
	if player:GetAttribute("Pass_Gunship") ~= true then return end
	if airSupportUsed[player] then
		if gameHint then gameHint:FireClient(player, "Raijin 1-1 priority strike already expended this raid.", "locked") end
		return
	end
	if workspace:GetAttribute("GunshipBusy") == true then
		if gameHint then gameHint:FireClient(player, "Raijin 1-1 is already on station — wait for airspace to clear.", "locked") end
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
		gameHint:FireClient(player, "RAIJIN 1-1: \"Priority smoke spotted. Inbound hot on your mark!\"", "info")
	end
end)

Players.PlayerAdded:Connect(function(player)
	task.spawn(checkPasses, player)
end)
for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(checkPasses, p)
end
Players.PlayerRemoving:Connect(function(player)
	kitGrantedThisRaid[player] = nil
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
	else
		p:SetAttribute("AirSupportReady", false)
	end
	applyPerks(p)
	local invChanged = hooks:FindFirstChild("InventoryChanged")
	if invChanged then invChanged:Fire(p) end
	return true, (on and ("All 5 Game Passes enabled for testing on " .. p.Name .. " (23 slots, VIP, Onmyodo, TacticalKit, Raijin)") or ("Game Pass test overrides cleared for " .. p.Name))
end

print("[GamepassService] Active - 5 passes wired (VIP, ExtraSlots, TacticalKit, Onmyodo, Gunship)")
