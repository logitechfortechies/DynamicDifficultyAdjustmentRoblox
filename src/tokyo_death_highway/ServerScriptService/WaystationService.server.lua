--!nocheck
-- WaystationService (ServerScriptService/WaystationService)
-- Manages fortified 10 km Safe Shrine Waystations, 360 km Barrier Zero Bridge,
-- AND all Roadside R15 NPC Services across TOKOYO DEATH HIGHWAY (Traders, Mechanics, Cooks, Officers):
--   * Spawns Blocky R15 Waystation Cast via AllyPosts contract (Daichi, Aoi, Goro, Saki, Inoue, Capt. Arai, Kuroda, Sgt. Sato)
--   * Safe-Zone Ward Bubble: pushes non-boss roamers outside the Waystation Torii perimeter
--   * Full Highway Trader Market (Cargo, Meds, Ammo, Weapons, Evac Flare Gun, RAIJIN 1-1 Strike + Sell Welded Relics!)
--   * Daichi & Roadside Mechanic Upgrade Bench (12 upgrades incl. Aux Fuel Tanks & Turbo Diesel!)
--   * Goro & Roadside Ramen Cooks (Full Heal + Stamina Speed Buff!)
--   * Kestrel 2 Animated Helicopter Extraction on the Dedicated Waystation Helipad LZ & Shrine Bell!
--   * Torii Gate Switch: unlocks the fog tunnel barrier to push deeper (+10 km seamless re-origin!)

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage     = game:GetService("ServerStorage")
local RunService        = game:GetService("RunService")

local HG      = ReplicatedStorage:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local PlaceConfig = require(Modules:WaitForChild("PlaceConfig"))
if PlaceConfig.matchMode() ~= "Endless" and workspace:GetAttribute("PlaceMode") ~= "Endless" then
	return
end

local Cfg     = require(Modules:WaitForChild("HighwayConfig"))
local Travel  = ServerStorage:FindFirstChild("Travel") and require(ServerStorage.Travel) or nil
local okInv, ServerInventory = pcall(require, Modules:WaitForChild("ServerInventory", 5))
if not okInv then ServerInventory = nil end
local okReg, ItemRegistry = pcall(require, Modules:WaitForChild("ItemRegistry", 5))
if not okReg then ItemRegistry = nil end

local Remotes = HG:WaitForChild("Remotes")
local gameHint = Remotes:FindFirstChild("GameHint")

local shopRemote = Remotes:FindFirstChild("WaystationAction") or Instance.new("RemoteEvent")
shopRemote.Name = "WaystationAction"
shopRemote.Parent = Remotes

local sfxEvent = Remotes:FindFirstChild("HighwaySfx") or Instance.new("RemoteEvent")
sfxEvent.Name = "HighwaySfx"
sfxEvent.Parent = Remotes

local hooks = ServerStorage:WaitForChild("GameHooks")
local onWaystationBuilt = hooks:WaitForChild("HighwayWaystationBuilt")
local triggerReorigin   = hooks:WaitForChild("TriggerHighwayReorigin")
local onReorigin        = hooks:WaitForChild("HighwayReorigin")
local convoyApi         = hooks:WaitForChild("ConvoyServiceAPI")
local onServicePrompt   = hooks:FindFirstChild("HighwayServicePromptTriggered")
if not onServicePrompt then
	onServicePrompt = Instance.new("BindableEvent")
	onServicePrompt.Name = "HighwayServicePromptTriggered"
	onServicePrompt.Parent = hooks
end

local TRADER_BY_KEY = {}
for _, entry in ipairs(Cfg.TRADER_STOCK or {}) do
	TRADER_BY_KEY[entry.key] = entry
end

local function hint(p, text, kind)
	if gameHint then gameHint:FireClient(p, text, kind or "info") end
end

local function hintAll(text, kind)
	if not gameHint then return end
	for _, p in ipairs(Players:GetPlayers()) do
		gameHint:FireClient(p, text, kind or "info")
	end
end

local function getYen(p)
	local a = tonumber(p:GetAttribute("Yen"))
	if a then return a end
	local ls = p:FindFirstChild("leaderstats")
	local y = ls and ls:FindFirstChild("Yen")
	return (y and y.Value) or 0
end

local function applyYenDelta(p, delta)
	if not p or not p:IsA("Player") then return end
	delta = math.floor(tonumber(delta) or 0)
	if delta == 0 then return end
	-- Dec 22 2026: the player's real yen (WardSecretsService, saved). It adds the VIP and squad bonus itself.
	if _G.TLN_GetProfile and _G.TLN_GetProfile(p) then
		local h = hooks:FindFirstChild("AddYen")
		if h then h:Fire(p, delta) return end
	end
	if delta > 0 and p:GetAttribute("Pass_VIP") == true then
		delta = math.floor(delta * 1.25 + 0.5)
	end
	local nxt = math.clamp(getYen(p) + delta, 0, 9999999)
	p:SetAttribute("Yen", nxt) -- only while the save is still loading; it is the owner's number after that
	local ls = p:FindFirstChild("leaderstats")
	local y = ls and ls:FindFirstChild("Yen")
	if y then y.Value = nxt end
end

local function addYen(p, delta)
	applyYenDelta(p, delta)
end

-- Authoritative Highway Economy: WardSecretsService is inactive in Endless mode,
-- so WaystationService initializes every survivor's starting stipend, handles AddYen hooks,
-- AND awards live Yen bounties for every anomaly killed across the 360 km highway!
local addYenHook = hooks:FindFirstChild("AddYen")
if not addYenHook then
	addYenHook = Instance.new("BindableEvent")
	addYenHook.Name = "AddYen"
	addYenHook.Parent = hooks
end
addYenHook.Event:Connect(function(p, delta)
	if _G.TLN_GetProfile and _G.TLN_GetProfile(p) then return end -- WardSecretsService has it
	applyYenDelta(p, delta)
end)

local function initPlayerHighwayYen(p)
	-- the real balance arrives with the save; the purse is only for a session that can't load one
	for _ = 1, 60 do
		if not p.Parent or (_G.TLN_GetProfile and _G.TLN_GetProfile(p)) then return end
		task.wait(1)
	end
	if p:GetAttribute("Yen") == nil then
		local stipend = (p:GetAttribute("Pass_VIP") == true) and 1500 or 1000
		p:SetAttribute("Yen", stipend)
	end
end
Players.PlayerAdded:Connect(function(p)
	task.defer(function()
		task.wait(0.8)
		if p and p.Parent then initPlayerHighwayYen(p) end
	end)
end)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(initPlayerHighwayYen, p) end

-- Award live Yen bounties on hostile kills along Tokoyo Death Highway!
local function watchEnemyBounty(e)
	if not e:IsA("Model") then return end
	local hum = e:FindFirstChildOfClass("Humanoid") or e:WaitForChild("Humanoid", 4)
	if not hum then return end
	local paid = false
	hum.Died:Connect(function()
		if paid then return end
		paid = true
		local km = tonumber(workspace:GetAttribute("Highway_CurrentKm")) or 0
		local isBoss = (e:GetAttribute("Boss") == true) or (e:GetAttribute("IsBoss") == true)
		local isHeavy = (e:GetAttribute("Heavy") == true) or (hum.MaxHealth >= 220)
		-- the ward's price for the same creature, worth more the farther out you are
		local t = e:FindFirstChild("Type")
		local KR = require(ReplicatedStorage.HorrorGame.Modules.WardInfo).KillReward
		local base = isBoss and 2000 or KR[t and t:IsA("StringValue") and t.Value or ""] or (isHeavy and KR.Tank or KR.default)
		local bounty = math.floor(base * (1 + math.min(2.5, km / 120)))
		local killerId = tonumber(e:GetAttribute("LastHitBy")) or tonumber(e:GetAttribute("LastHitByUserId"))
		local killer = killerId and Players:GetPlayerByUserId(killerId) or nil
		if killer then
			applyYenDelta(killer, bounty)
			-- Small squad assist share for teammates!
			local assist = math.max(3, math.floor(bounty * 0.35))
			for _, pl in ipairs(Players:GetPlayers()) do
				if pl ~= killer then applyYenDelta(pl, assist) end
			end
		else
			-- Turret / Ally / Ram kill -> split bounty cleanly across active squad!
			local plList = Players:GetPlayers()
			local share = math.max(3, math.floor(bounty / math.max(1, #plList)))
			for _, pl in ipairs(plList) do applyYenDelta(pl, share) end
		end
	end)
end
task.spawn(function()
	local ef = workspace:FindFirstChild("Enemies") or workspace:WaitForChild("Enemies", 20)
	if not ef then return end
	ef.ChildAdded:Connect(watchEnemyBounty)
	for _, e in ipairs(ef:GetChildren()) do watchEnemyBounty(e) end
end)

local function syncPlayerInventory(p)
	local invCh = hooks:FindFirstChild("InventoryChanged")
	if invCh and invCh:IsA("BindableEvent") then
		pcall(function() invCh:Fire(p) end)
	end
end

local function buildTraderPayload(p)
	local km = tonumber(workspace:GetAttribute("Highway_CurrentKm")) or 0
	local hasFlare = false
	if ServerInventory and ServerInventory.GetTotalQuantity then
		local ok, q = pcall(ServerInventory.GetTotalQuantity, p, "FlareGun")
		hasFlare = ok and (tonumber(q) or 0) >= 1
	end
	return {
		km = km,
		yen = getYen(p),
		mult = Cfg.lootMultiplier(km),
		weldedCount = tonumber(workspace:GetAttribute("HMV_WeldedCount")) or 0,
		weldedValue = tonumber(workspace:GetAttribute("HMV_WeldedValue")) or 0,
		hasFlare = hasFlare,
	}
end

local function buildShopPayload(p)
	local km = tonumber(workspace:GetAttribute("Highway_CurrentKm")) or 0
	return {
		km = km,
		yen = getYen(p),
		state = convoyApi:Invoke("GetState"),
	}
end

-- Active Waystation tracking
local currentWS = nil -- { model, km, center, padPos, gateBar, trigger, extracting, opened }
local cookCooldowns = {} -- player -> os.clock()

local function serveHotRamen(player, cookLabel)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return end

	local now = os.clock()
	local freeReady = (not cookCooldowns[player]) or (now >= cookCooldowns[player])
	local cost = 0
	if not freeReady then
		if getYen(player) >= 100 then
			cost = 100
		elseif hum.Health >= hum.MaxHealth * 0.95 then
			hint(player, ("You just ate. %s has another free bowl in %ds, or pay ¥100 now."):format(
				cookLabel or "Goro", math.ceil(cookCooldowns[player] - now)), "info")
			return
		end
	end

	if cost > 0 then addYen(player, -cost) end
	cookCooldowns[player] = now + 75
	hum.Health = hum.MaxHealth

	-- Gentle +2.5 WalkSpeed warmth stamina buff for 45s
	if not char:GetAttribute("RamenBuffActive") then
		char:SetAttribute("RamenBuffActive", true)
		local origSpd = hum.WalkSpeed
		hum.WalkSpeed = math.min(26, origSpd + 2.5)
		task.delay(45, function()
			if char and char.Parent then
				char:SetAttribute("RamenBuffActive", false)
				if hum and hum.Parent and hum.WalkSpeed > origSpd then
					hum.WalkSpeed = math.max(origSpd, hum.WalkSpeed - 2.5)
				end
			end
		end)
	end

	sfxEvent:FireClient(player, "fuel_pour", char:GetPivot().Position)
	hint(player, ("%s gave you hot ramen. Full health, and you can run longer."):format(cookLabel or "Goro"), "info")
end

local function makePrompt(parent, action, obj, hold)
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText = action
	pr.ObjectText = obj
	pr.HoldDuration = hold or 0.45
	pr.MaxActivationDistance = 12
	pr.RequiresLineOfSight = false
	pr.Parent = parent
	return pr
end

local function spawnWaystationCast(wsModel, centerPos)
	local posts = workspace:FindFirstChild("AllyPosts") or Instance.new("Folder")
	posts.Name = "AllyPosts"
	posts.Parent = workspace

	for _, old in ipairs(posts:GetChildren()) do
		if old:GetAttribute("HighwayWaystationPost") == true then
			old:Destroy()
		end
	end

	for _, member in ipairs(Cfg.WAYSTATION_CAST) do
		local pt = Instance.new("Part")
		pt.Name = "WS_" .. member.callsign
		pt.Anchored = true
		pt.CanCollide = false
		pt.Transparency = 1
		pt.Size = Vector3.new(2, 1, 2)
		pt.CFrame = CFrame.new(centerPos + member.offset + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, math.rad(member.yaw or 0), 0)
		pt:SetAttribute("HighwayWaystationPost", true)
		pt:SetAttribute("Kit", member.kit)
		pt:SetAttribute("Callsign", member.callsign)
		pt:SetAttribute("R15Template", member.template)
		if member.role == "Sniper" then pt:SetAttribute("Range", 140) end
		pt.Parent = posts
	end
end

local function startWaystationExtraction(caller)
	if not currentWS then return end
	if _G.TLN_HighwayStartHeliEvac then
		_G.TLN_HighwayStartHeliEvac(caller, currentWS.padPos or currentWS.center, currentWS.km, true)
		return
	end
	if currentWS.extracting then return end
	currentWS.extracting = true
	workspace:SetAttribute("Highway_Extracting", true)
	workspace:SetAttribute("Highway_ExtractEndsAt", workspace:GetServerTimeNow() + 60)
	sfxEvent:FireAllClients("extract_bell", currentWS.center)
	hintAll(("%s rang the bell. The helicopter lands in 60 seconds."):format(caller.DisplayName), "info")
end

local function unlockToriiGate(player)
	if not currentWS or currentWS.opened then return end
	if workspace:GetAttribute("Highway_BossLock") == true then
		hint(player, "The gate is sealed. Kill the boss first.", "locked")
		return
	end
	currentWS.opened = true
	workspace:SetAttribute("Highway_WaystationOpen", true)
	if currentWS.gateBar and currentWS.gateBar.Parent then
		currentWS.gateBar.CanCollide = false
		local shutter = currentWS.model and currentWS.model:FindFirstChild("GateShutter")
		if shutter then -- the steel shutter rolls up into the mouth of the tunnel
			game:GetService("TweenService"):Create(shutter, TweenInfo.new(4.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = shutter.CFrame + Vector3.new(0, 25, 0) }):Play()
			task.delay(4.7, function() if shutter.Parent then shutter:Destroy() end end)
		end
		currentWS.gateBar:SetAttribute("Locked", false)
	end
	sfxEvent:FireAllClients("bonsho_toll", currentWS.center)
	local nextMult = Cfg.lootMultiplier(currentWS.km)
	hintAll(("%s opened the %d km gate. Drive on. Loot is now worth ×%.2f."):format(
		player.DisplayName, currentWS.km, nextMult), "info")
end

onReorigin.Event:Connect(function()
	workspace:SetAttribute("Highway_WaystationPadPos", nil)
	local posts = workspace:FindFirstChild("AllyPosts") -- the people of the rest stop stay behind
	for _, pt in ipairs(posts and posts:GetChildren() or {}) do
		if pt:GetAttribute("HighwayWaystationPost") == true then pt:Destroy() end
	end
end)

-- Handle ALL Roadside POI R15 NPC Service Prompts (Traders, Mechanics, Cooks, Officers across 360 km!)
onServicePrompt.Event:Connect(function(player, svcType, anchor)
	if not player or not player:IsA("Player") then return end
	if svcType == "trader" then
		shopRemote:FireClient(player, "OpenTrader", buildTraderPayload(player))
	elseif svcType == "mechanic" then
		shopRemote:FireClient(player, "OpenShop", buildShopPayload(player))
	elseif svcType == "cook" then
		serveHotRamen(player, "Roadside Ramen Cook")
	elseif svcType == "gunship" then
		if _G.TLN_HighwayCallGunship then
			_G.TLN_HighwayCallGunship(player)
		else
			hint(player, "The gunship can't come right now.", "locked")
		end
	end
end)

-- Build interactive counters whenever HighwayChunkStreamer generates a 10 km Waystation
onWaystationBuilt.Event:Connect(function(wsModel, targetKm, centerPos, gateBar, trigger, padPos)
	local lzPos = (typeof(padPos) == "Vector3") and padPos or (centerPos + Vector3.new(-54, 0, 22))
	currentWS = {
		model = wsModel,
		km = targetKm,
		center = centerPos,
		padPos = lzPos,
		gateBar = gateBar,
		trigger = trigger,
		extracting = false,
		opened = false,
	}
	workspace:SetAttribute("Highway_WaystationPadPos", lzPos)

	spawnWaystationCast(wsModel, centerPos)

	-- 1. Aoi's Shrine Trader Market & Relic Counter (Open full Trader UI + Sell Relics!)
	local aoiAnchor = Instance.new("Part")
	aoiAnchor.Name = "AoiCounterAnchor"
	aoiAnchor.Anchored = true; aoiAnchor.CanCollide = false; aoiAnchor.Transparency = 1
	aoiAnchor.Size = Vector3.new(2, 2, 2)
	aoiAnchor.CFrame = CFrame.new(centerPos + Vector3.new(30, 3, -16))
	aoiAnchor.Parent = wsModel
	local tradePr = makePrompt(aoiAnchor, "Buy and sell", ("Aoi (pays ×%.2f)"):format(Cfg.lootMultiplier(targetKm)), 0.35)
	tradePr.Triggered:Connect(function(p)
		shopRemote:FireClient(p, "OpenTrader", buildTraderPayload(p))
	end)

	-- 2. Daichi's HMV Mechanic Bench (12-item Convoy Upgrade Shop)
	local daichiAnchor = Instance.new("Part")
	daichiAnchor.Name = "DaichiBenchAnchor"
	daichiAnchor.Anchored = true; daichiAnchor.CanCollide = false; daichiAnchor.Transparency = 1
	daichiAnchor.Size = Vector3.new(2, 2, 2)
	daichiAnchor.CFrame = CFrame.new(centerPos + Vector3.new(-30, 3, -14))
	daichiAnchor.Parent = wsModel
	local mechPr = makePrompt(daichiAnchor, "Fix and upgrade the truck", "Daichi", 0.35)
	mechPr.Triggered:Connect(function(p)
		shopRemote:FireClient(p, "OpenShop", buildShopPayload(p))
	end)

	-- 3. Goro's Waystation Hot Ramen Cart
	local goroAnchor = Instance.new("Part")
	goroAnchor.Name = "GoroRamenAnchor"
	goroAnchor.Anchored = true; goroAnchor.CanCollide = false; goroAnchor.Transparency = 1
	goroAnchor.Size = Vector3.new(2, 2, 2)
	goroAnchor.CFrame = CFrame.new(centerPos + Vector3.new(32, 3, 12))
	goroAnchor.Parent = wsModel
	local ramenPr = makePrompt(goroAnchor, "Eat hot ramen (full health)", "Goro", 0.4)
	ramenPr.Triggered:Connect(function(p)
		serveHotRamen(p, "Goro")
	end)

	-- 4. Capt. Arai's SDF Gunship Air Support Radio
	local araiAnchor = Instance.new("Part")
	araiAnchor.Name = "AraiRadioAnchor"
	araiAnchor.Anchored = true; araiAnchor.CanCollide = false; araiAnchor.Transparency = 1
	araiAnchor.Size = Vector3.new(2, 2, 2)
	araiAnchor.CFrame = CFrame.new(centerPos + Vector3.new(18, 3, 42))
	araiAnchor.Parent = wsModel
	local casPr = makePrompt(araiAnchor, "Call the gunship", "Capt. Arai", 0.45)
	casPr.Triggered:Connect(function(p)
		if _G.TLN_HighwayCallGunship then _G.TLN_HighwayCallGunship(p) end
	end)

	-- 5A. Kestrel 2 Helipad Extraction Flare Stand (Right beside painted 'H' LZ!)
	local heliPost = Instance.new("Part")
	heliPost.Name = "HelipadEvacBeacon"
	heliPost.Anchored = true; heliPost.CanCollide = true
	heliPost.Material = Enum.Material.Metal
	heliPost.Color = Color3.fromRGB(162, 38, 32)
	heliPost.Size = Vector3.new(1.4, 4.2, 1.4)
	heliPost.Transparency = 1 -- the red box beside the pad (HK_Helipad) is what you see
	heliPost.CFrame = CFrame.new(lzPos + Vector3.new(25.6, 2.1, -4))
	heliPost.Parent = wsModel
	local padPr = makePrompt(heliPost, "Call the helicopter and go home", "Helicopter pad", 1.0)
	padPr.Triggered:Connect(startWaystationExtraction)

	-- 5B. Shrine Extraction Bell (Also calls Kestrel 2 onto the Waystation Helipad!)
	local bellAnchor = Instance.new("Part")
	bellAnchor.Name = "ExtractBellAnchor"
	bellAnchor.Anchored = true; bellAnchor.CanCollide = false; bellAnchor.Transparency = 1
	bellAnchor.Size = Vector3.new(2, 2, 2)
	bellAnchor.CFrame = CFrame.new(centerPos + Vector3.new(24, 3.5, -24))
	bellAnchor.Parent = wsModel
	local bellPr = makePrompt(bellAnchor, "Call the helicopter and go home", "Bell", 1.2)
	bellPr.Triggered:Connect(startWaystationExtraction)

	-- 6. Push Deeper — Open Torii Fog Tunnel Barrier
	local gatePrompt = makePrompt(gateBar, ("Open the tunnel (after %d km)"):format(targetKm), "Tunnel gate", 1.2)
	gatePrompt.Triggered:Connect(unlockToriiGate)

	-- 7. Fog Tunnel Re-Origin Trigger
	local triggered = false
	trigger.Touched:Connect(function(hit)
		if triggered or not currentWS or not currentWS.opened then return end
		local vf = workspace:FindFirstChild("Vehicles")
		if vf and hit:IsDescendantOf(vf) then
			triggered = true
			sfxEvent:FireAllClients("bonsho_toll", trigger.Position)
			triggerReorigin:Fire()
		end
	end)
end)

-- Handle Daichi Upgrade Bench, Highway Trader Purchases & Relic Sales from HighwayHud
shopRemote.OnServerEvent:Connect(function(player, action, keyArg)
	if action == "BuyUpgrade" and type(keyArg) == "string" then
		local spec = Cfg.UPGRADES[keyArg]
		if not spec then return end
		if getYen(player) < spec.cost then
			hint(player, ("You need ¥%d for %s."):format(spec.cost, spec.name), "locked")
			return
		end
		local ok, reason = convoyApi:Invoke("ApplyUpgrade", keyArg)
		if not ok then
			hint(player, tostring(reason or "Cannot apply upgrade."), "locked")
			return
		end
		addYen(player, -spec.cost)
		sfxEvent:FireAllClients("weld", player.Character and player.Character:GetPivot().Position or Vector3.zero)
		hintAll(("%s added %s to the truck."):format(player.DisplayName, spec.name), "info")
		task.defer(function()
			if player and player.Parent then
				shopRemote:FireClient(player, "RefreshShop", buildShopPayload(player))
			end
		end)

	elseif action == "BuyTraderItem" and type(keyArg) == "string" then
		local entry = TRADER_BY_KEY[keyArg]
		if not entry then return end

		-- Special: RAIJIN 1-1 Gunship Strike (handles its own pass/cost/cooldown cleanly!)
		if entry.special == "gunship" then
			if _G.TLN_HighwayCallGunship then
				_G.TLN_HighwayCallGunship(player)
				task.defer(function()
					if player and player.Parent then
						shopRemote:FireClient(player, "RefreshTrader", buildTraderPayload(player))
					end
				end)
			end
			return
		end

		if getYen(player) < entry.cost then
			hint(player, ("You need ¥%d for %s."):format(entry.cost, entry.name), "locked")
			return
		end

		if entry.cargo then
			local spawnCargo = _G.TLN_SpawnHighwayCargo
			if not spawnCargo then
				hint(player, "The trader can't get that right now.", "locked")
				return
			end
			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			local dropPos = hrp and (hrp.Position + hrp.CFrame.LookVector * 4.2 + Vector3.new(0, 0.5, 0)) or Vector3.new(0, Cfg.GROUND_Y, 0)
			local m = spawnCargo(entry.cargo, dropPos)
			if not m then
				hint(player, "That didn't work. Try again.", "locked")
				return
			end
			addYen(player, -entry.cost)
			sfxEvent:FireClient(player, "weld", dropPos)
			hint(player, ("%s is on the ground in front of you."):format(entry.name), "info")

		elseif entry.item then
			if not ServerInventory or not ServerInventory.AddItem then
				hint(player, "Inventory service unavailable.", "locked")
				return
			end
			if ItemRegistry and not ItemRegistry.get(entry.item) then
				hint(player, ("Unknown registry item: %s"):format(tostring(entry.item)), "locked")
				return
			end
			local okAdd, reason = ServerInventory.AddItem(player, entry.item, entry.qty or 1)
			if not okAdd then
				hint(player, reason == "inventory_full" and "Your bag is full. Drop or use something first." or ("Could not add %s."):format(entry.name), "locked")
				return
			end
			addYen(player, -entry.cost)
			syncPlayerInventory(player)
			sfxEvent:FireClient(player, "weld", player.Character and player.Character:GetPivot().Position or Vector3.zero)
			hint(player, ("Bought %s ×%d. It is in your bag."):format(entry.name, entry.qty or 1), "info")
		end

		task.defer(function()
			if player and player.Parent then
				shopRemote:FireClient(player, "RefreshTrader", buildTraderPayload(player))
			end
		end)

	elseif action == "SellRelics" then
		local km = tonumber(workspace:GetAttribute("Highway_CurrentKm")) or 0
		local mult = Cfg.lootMultiplier(km)
		local totalYen, cnt = convoyApi:Invoke("SellWeldedRelics", mult)
		if cnt and cnt > 0 then
			local plList = Players:GetPlayers()
			local share = math.max(1, math.floor(totalYen / math.max(1, #plList)))
			for _, pl in ipairs(plList) do addYen(pl, share) end
			sfxEvent:FireAllClients("weld", player.Character and player.Character:GetPivot().Position or Vector3.zero)
			hintAll(("Sold %d for ¥%d. Your share is ¥%d (×%.2f)."):format(cnt, totalYen, share, mult), "info")
		else
			hint(player, "Load relics on the truck first, then sell them here.", "info")
		end
		task.defer(function()
			if player and player.Parent then
				shopRemote:FireClient(player, "RefreshTrader", buildTraderPayload(player))
			end
		end)
	end
end)

-- Safe-Zone Ward Pulse & Waystation Presence Detection
local wsTick = 0
RunService.Heartbeat:Connect(function(dt)
	wsTick += dt
	if wsTick < 0.5 then return end
	wsTick = 0

	local inSafeZone = false
	if currentWS and currentWS.model and currentWS.model.Parent then
		local hmv = convoyApi:Invoke("GetLead")
		local ch = hmv and (hmv:FindFirstChild("Chassis") or hmv.PrimaryPart)
		local pos = ch and ch.Position
		if pos and (pos - currentWS.center).Magnitude <= 85 then
			inSafeZone = true
		end
		local enemies = workspace:FindFirstChild("Enemies")
		if enemies then
			for _, e in ipairs(enemies:GetChildren()) do
				if not e:GetAttribute("Boss") and not e:GetAttribute("IsBoss") then
					local hrp = e:FindFirstChild("HumanoidRootPart")
					if hrp and (hrp.Position - currentWS.center).Magnitude < 66 then
						local push = (hrp.Position - currentWS.center)
						push = Vector3.new(push.X, 0, push.Z)
						if push.Magnitude < 1 then push = Vector3.new(0, 0, 1) end
						e:PivotTo(CFrame.new(currentWS.center + push.Unit * 74 + Vector3.new(0, 3, 0)))
					end
				end
			end
		end
	end
	workspace:SetAttribute("Highway_InWaystation", inSafeZone)
end)

-- (door 1) Dec 26 2026
