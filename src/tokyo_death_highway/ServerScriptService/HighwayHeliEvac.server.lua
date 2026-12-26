--!nocheck
-- HighwayHeliEvac (ServerScriptService/HighwayHeliEvac)
-- Real Animated Kestrel 2 Helicopter Extraction + On-Demand RAIJIN 1-1 Gunship Air Support
-- for TOKOYO DEATH HIGHWAY (360 km)!
--   * Kestrel 2 (TLN_Kestrel): red signal flare -> 60s inbound orbit with LIVE door-gunner
--     fire killing approaching anomalies -> smooth touchdown on Waystation Helipad OR Roadside Flare LZ ->
--     doors slide open -> 9s boarding window -> cinematic climb-out -> Travel.toLobby(p, "extract")!
--   * RAIJIN 1-1 Gunship Support: callable anytime via [V] / HUD button / SDF Officer NPC
--     (Free for Gunship pass, or ¥1,200 with 75s cooldown for any survivor!).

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

local Remotes = HG:WaitForChild("Remotes")
local gameHint = Remotes:FindFirstChild("GameHint")
local allyShot = Remotes:FindFirstChild("AllyShot")

local function ensureRemote(name, cls)
	local r = Remotes:FindFirstChild(name)
	if not r then r = Instance.new(cls); r.Name = name; r.Parent = Remotes end
	return r
end

local heliEv      = ensureRemote("HighwayHeliEvac", "RemoteEvent")
local supportRem  = ensureRemote("HighwaySupportAction", "RemoteEvent")
local sfxEvent    = ensureRemote("HighwaySfx", "RemoteEvent")
local callAirRem  = ensureRemote("CallAirSupport", "RemoteEvent")

local hooks = ServerStorage:WaitForChild("GameHooks")
local function hint(p, txt, kind)
	if gameHint then gameHint:FireClient(p, txt, kind or "info") end
end
local function hintAll(txt, kind)
	if not gameHint then return end
	for _, p in ipairs(Players:GetPlayers()) do
		gameHint:FireClient(p, txt, kind or "info")
	end
end

local function getYen(p)
	local a = tonumber(p:GetAttribute("Yen"))
	if a then return a end
	local ls = p:FindFirstChild("leaderstats")
	local y = ls and ls:FindFirstChild("Yen")
	return (y and y.Value) or 0
end

local function addYen(p, delta)
	delta = math.floor(delta)
	if delta == 0 then return end
	local addHook = hooks:FindFirstChild("AddYen")
	if addHook and addHook:IsA("BindableEvent") then
		pcall(function() addHook:Fire(p, delta) end)
	else
		local nxt = math.max(0, getYen(p) + delta)
		p:SetAttribute("Yen", nxt)
		local ls = p:FindFirstChild("leaderstats")
		local y = ls and ls:FindFirstChild("Yen")
		if y then y.Value = nxt end
	end
end

workspace:SetAttribute("Highway_GunshipReadyAt", 0)
workspace:SetAttribute("Highway_HeliState", "Idle")

---------------------------------------------------------------------------
-- 1. RAIJIN 1-1 GUNSHIP CLOSE AIR SUPPORT (Server Trigger + Cooldown)
---------------------------------------------------------------------------
local gunshipCdUntil = 0

local function requestGunshipStrike(player, customFocus)
	if workspace:GetAttribute("Loop_N") == 1 then hint(player, "Nobody answers.", "locked") return false end
	local nowT = workspace:GetServerTimeNow()
	if workspace:GetAttribute("GunshipBusy") == true then
		hint(player, "The gunship is already here.", "locked")
		return false
	end
	if nowT < gunshipCdUntil then
		hint(player, ("The gunship is back in %ds."):format(math.ceil(gunshipCdUntil - nowT)), "locked")
		return false
	end

	local hasPass = (player:GetAttribute("Pass_Gunship") == true)
	local cost = hasPass and 0 or (Cfg.AIR_SUPPORT.GunshipCostYen or 1200)
	if cost > 0 and getYen(player) < cost then
		hint(player, ("The gunship costs ¥%d."):format(cost), "locked")
		return false
	end

	local focus = customFocus
	if typeof(focus) ~= "Vector3" then
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hrp then
			focus = hrp.Position + Vector3.new(0, 0, -55)
		else
			focus = Vector3.new(0, Cfg.GROUND_Y, -55)
		end
	end

	local ok = false
	if _G.TLN_CallGunship then
		local callOk, res = pcall(_G.TLN_CallGunship, focus, "Highway CAS (" .. player.DisplayName .. ")", { highwayStrike = true, nearest = true })
		ok = callOk and res == true
	else
		local ch = hooks:FindFirstChild("CallGunship")
		if ch then ch:Fire(focus, "Highway CAS", { highwayStrike = true, nearest = true }); ok = true end
	end

	if ok then
		if cost > 0 then addYen(player, -cost) end
		gunshipCdUntil = nowT + (Cfg.AIR_SUPPORT.GunshipCooldownSec or 75)
		workspace:SetAttribute("Highway_GunshipReadyAt", gunshipCdUntil)
		hintAll(("%s called the gunship. Keep your distance from them."):format(player.DisplayName), "info")
		return true
	end
	hint(player, "The gunship has no clear shot. Try again in a moment.", "locked")
	return false
end

_G.TLN_HighwayCallGunship = requestGunshipStrike
local callGunshipHook = hooks:FindFirstChild("CallHighwayGunship") or Instance.new("BindableEvent")
callGunshipHook.Name = "CallHighwayGunship"
callGunshipHook.Parent = hooks
callGunshipHook.Event:Connect(function(player, customFocus)
	if player then requestGunshipStrike(player, customFocus) end
end)

-- Also hook existing AirSupportClient's CallAirSupport remote so [AirSupport] key works seamlessly!
callAirRem.OnServerEvent:Connect(function(player)
	requestGunshipStrike(player)
end)

---------------------------------------------------------------------------
-- 2. KESTREL 2 ANIMATED HELICOPTER EXTRACTION (Waystation Helipad OR Flare LZ!)
---------------------------------------------------------------------------
local activeEvac = nil -- { padPos, km, t0, landAt, departAt, doneAt, boarded = {}, doorGunAcc = 0 }
local SHOT_SOUND = "rbxassetid://131072992"

local function startKestrelExtraction(caller, padPos, kmReached, freeAtPad)
	if workspace:GetAttribute("Loop_N") == 1 then hint(caller, "Nobody answers.", "locked") return false end -- the first loop is lived through (Alex, Dec 24)
	if workspace:GetAttribute("Loop_Busy") or workspace:GetAttribute("Loop_Won") then return false end -- the road is being laid again
	if activeEvac then
		hint(caller, "The helicopter is already on its way.", "info")
		return false
	end

	-- If called on the open highway (not at a Waystation Helipad), require & consume a FlareGun!
	if not freeAtPad then
		local hasFlare = false
		if ServerInventory and ServerInventory.GetTotalQuantity then
			local okH, qty = pcall(ServerInventory.GetTotalQuantity, caller, "FlareGun")
			hasFlare = okH and (tonumber(qty) or 0) >= 1
		end
		if not hasFlare then
			local bp = caller:FindFirstChild("Backpack")
			local ch = caller.Character
			if (bp and bp:FindFirstChild("FlareGun")) or (ch and ch:FindFirstChild("FlareGun")) then
				hasFlare = true
			end
		end
		if not hasFlare then
			hint(caller, "No flare gun. Call from a rest stop for free, or buy a flare gun from a trader.", "locked")
			return false
		end
		if ServerInventory and ServerInventory.RemoveById then
			local okR, removed = pcall(ServerInventory.RemoveById, caller, "FlareGun", 1)
			if okR and removed then
				local invCh = hooks:FindFirstChild("InventoryChanged")
				if invCh and invCh:IsA("BindableEvent") then pcall(function() invCh:Fire(caller) end) end
			end
		end
	end

	local nowT = workspace:GetServerTimeNow()
	local inboundDur = Cfg.AIR_SUPPORT.HeliExtractDuration or 60
	local boardDur = Cfg.AIR_SUPPORT.HeliBoardDuration or 9
	local landAt = nowT + inboundDur
	local departAt = landAt + boardDur
	local doneAt = departAt + 8.5

	activeEvac = {
		id = math.random(1, 1e9),
		padPos = Vector3.new(padPos.X, Cfg.GROUND_Y, padPos.Z),
		km = math.floor((tonumber(kmReached) or tonumber(workspace:GetAttribute("Highway_CurrentKm")) or 0) * 10) / 10,
		t0 = nowT,
		landAt = landAt,
		departAt = departAt,
		doneAt = doneAt,
		boarded = {},
		caller = caller.DisplayName,
	}

	workspace:SetAttribute("Highway_Extracting", true)
	workspace:SetAttribute("Highway_ExtractEndsAt", landAt)
	workspace:SetAttribute("Highway_HeliState", "Inbound")

	sfxEvent:FireAllClients("extract_bell", activeEvac.padPos)
	heliEv:FireAllClients("start", {
		id = activeEvac.id,
		padPos = activeEvac.padPos,
		t0 = nowT,
		landAt = landAt,
		departAt = departAt,
		doneAt = doneAt,
		caller = caller.DisplayName,
		km = activeEvac.km,
	})
	hintAll(("%s called the helicopter at %.1f km. Hold out for 60 seconds."):format(caller.DisplayName, activeEvac.km), "info")

	-- Spawn 2 dramatic extraction defense waves approaching the LZ during the 60s countdown!
	local spawnHorde = hooks:FindFirstChild("SpawnHorde")
	local evacId = activeEvac.id
	task.spawn(function()
		if spawnHorde then
			spawnHorde:Fire(activeEvac.padPos + Vector3.new(0, 0, -95), 7)
		end
		task.wait(28)
		if activeEvac and activeEvac.id == evacId then
			hintAll("30 seconds. Hold on.", "locked")
			if spawnHorde then
				spawnHorde:Fire(activeEvac.padPos + Vector3.new(0, 0, 95), 9)
			end
		end
	end)

	return true
end

_G.TLN_HighwayStartHeliEvac = startKestrelExtraction
-- a new loop starts: whoever is not on board yet stays, and the helicopter is gone with the road (HighwayLoopServer)
local boardPromptPart = nil
_G.TLN_HighwayCancelEvac = function()
	local ev = activeEvac
	if not ev then return end
	activeEvac = nil
	if boardPromptPart then boardPromptPart:Destroy() boardPromptPart = nil end
	workspace:SetAttribute("Highway_Extracting", false)
	workspace:SetAttribute("Highway_HeliState", "Idle")
	for p in pairs(ev.boarded) do if p.Parent and not ev.departed then p:SetAttribute("Boarded", nil) end end
	heliEv:FireAllClients("cancel", { id = ev.id })
end
local startHeliHook = hooks:FindFirstChild("StartHighwayHeliEvac") or Instance.new("BindableEvent")
startHeliHook.Name = "StartHighwayHeliEvac"
startHeliHook.Parent = hooks
startHeliHook.Event:Connect(function(caller, padPos, kmReached, freeAtPad)
	if caller and padPos then startKestrelExtraction(caller, padPos, kmReached, freeAtPad) end
end)

-- Live Kestrel 2 Door Gunner AI + Landing Boarding Prompt + Final Extraction Teleport!
local gunAccum = 0

RunService.Heartbeat:Connect(function(dt)
	if not activeEvac then return end
	local ev = activeEvac
	local nowT = workspace:GetServerTimeNow()

	-- Phase 1: Inbound & Orbit Door-Gunner Cover Fire (active from t0+10s until departAt!)
	if nowT >= ev.t0 + 10 and nowT < ev.departAt then
		gunAccum += dt
		if gunAccum >= 0.42 then
			gunAccum = 0
			local enemiesF = workspace:FindFirstChild("Enemies")
			if enemiesF then
				local bestE, bestH, bestR, bestD = nil, nil, nil, 150
				for _, e in ipairs(enemiesF:GetChildren()) do
					local h = e:FindFirstChildOfClass("Humanoid")
					local r = e:FindFirstChild("HumanoidRootPart")
					if h and r and h.Health > 0 then
						local d = (r.Position - ev.padPos).Magnitude
						if d < bestD then bestD = d; bestE = e; bestH = h; bestR = r end
					end
				end
				if bestE and bestH and bestR then
					-- Compute approximate Kestrel 2 world position for crisp tracer origin
					local ang = (nowT - ev.t0) * 0.48
					local isLanded = nowT >= ev.landAt
					local muzzle = isLanded
						and (ev.padPos + Vector3.new(6, 7.5, 0))
						or (ev.padPos + Vector3.new(math.cos(ang) * 66, 62, math.sin(ang) * 66))
					bestE:SetAttribute("LastHitZone", "Torso")
					bestH:TakeDamage(38)
					if allyShot then
						allyShot:FireAllClients(muzzle, bestR.Position, SHOT_SOUND, true, "Kestrel2")
					end
				end
			end
		end
	end

	-- Phase 2: Landed — Spawn Boarding Prompt & Auto-Board Survivors Standing on the LZ!
	if nowT >= ev.landAt and nowT < ev.departAt then
		if workspace:GetAttribute("Highway_HeliState") ~= "Boarding" then
			workspace:SetAttribute("Highway_HeliState", "Boarding")
			hintAll("It's down. Get on.", "info")

			boardPromptPart = Instance.new("Part")
			boardPromptPart.Name = "KestrelBoardAnchor"
			boardPromptPart.Anchored = true; boardPromptPart.CanCollide = false; boardPromptPart.Transparency = 1
			boardPromptPart.Size = Vector3.new(8, 6, 8)
			boardPromptPart.CFrame = CFrame.new(ev.padPos + Vector3.new(0, 4, 0))
			boardPromptPart.Parent = workspace

			local pr = Instance.new("ProximityPrompt")
			pr.ActionText = "Get on"
			pr.ObjectText = "Helicopter"
			pr.HoldDuration = 0.4
			pr.MaxActivationDistance = 24
			pr.RequiresLineOfSight = false
			pr.Parent = boardPromptPart
			pr.Triggered:Connect(function(p)
				if not activeEvac or activeEvac.id ~= ev.id then return end
				local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
				if hum and hum.Health > 0 and p.Character:GetAttribute("Downed") ~= true then
					ev.boarded[p] = true
					p:SetAttribute("Boarded", true)
					heliEv:FireClient(p, "boarded", { id = ev.id, km = ev.km })
					hint(p, "You're on. Hold tight.", "info")
				end
			end)
		end

		-- Auto-board any standing survivor right inside the landing circle in the last 2.5 seconds!
		if nowT >= ev.departAt - 2.5 then
			for _, p in ipairs(Players:GetPlayers()) do
				if not ev.boarded[p] then
					local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
					local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
					if hrp and hum and hum.Health > 0 and p.Character:GetAttribute("Downed") ~= true then
						if (hrp.Position - ev.padPos).Magnitude <= 28 then
							ev.boarded[p] = true
							p:SetAttribute("Boarded", true)
							heliEv:FireClient(p, "boarded", { id = ev.id, km = ev.km })
						end
					end
				end
			end
		end
	end

	-- Phase 3: Liftoff & Extraction Payout + Lobby Return!
	if nowT >= ev.departAt and not ev.departed then
		ev.departed = true
		workspace:SetAttribute("Highway_HeliState", "Departing")
		if boardPromptPart and boardPromptPart.Parent then boardPromptPart:Destroy(); boardPromptPart = nil end
		hintAll("Lifting off.", "info")

		task.delay(2.2, function()
			local kmReached = ev.km
			local bonusYen = math.floor(600 * Cfg.lootMultiplier(kmReached) + kmReached * 18)
			for p in pairs(ev.boarded) do
				if p and p.Parent then
					local prevBest = tonumber(p:GetAttribute("BestHighwayKm")) or 0
					if kmReached > prevBest then p:SetAttribute("BestHighwayKm", kmReached) end
					addYen(p, bonusYen)
					p:SetAttribute("RaidKm", kmReached) -- for the results screen
					if workspace:GetAttribute("Highway_HeliTo") == "Tokoyo" and _G.TLN_RoadEnding then _G.TLN_RoadEnding(p, "good") continue end -- this one went to the capital
					-- the same way home as every other extraction: gear saved, loading screen, then the Sanctuary
					local home = hooks:FindFirstChild("ReturnToLobby")
					local okHome, going = pcall(function() return home and home:Invoke(p, "extract") end)
					going = okHome and going == true
					if not going then p:SetAttribute("Mode", "Extracted") end
					local extHook = hooks:FindFirstChild("PlayerExtracted")
					if extHook then pcall(function() extHook:Fire(p) end) end
					if going then
						-- LobbyService takes it from here
					elseif Travel then
						task.spawn(function() Travel.toLobby(p, "extract") end)
					else
						hint(p, ("You got out at %.1f km. +¥%d"):format(kmReached, bonusYen), "info")
					end
				end
			end
		end)
	end

	-- Phase 4: Sequence finished -> clean reset
	if nowT >= ev.doneAt then
		for p in pairs(ev.boarded) do
			if p and p.Parent then p:SetAttribute("Boarded", nil) end
		end
		workspace:SetAttribute("Highway_Extracting", false)
		workspace:SetAttribute("Highway_HeliState", "Idle")
		workspace:SetAttribute("Highway_HeliTo", nil)
		activeEvac = nil
	end
end)

-- Client Remote Action Router ([V] Gunship Strike & [B] Roadside Flare Heli Extraction)
supportRem.OnServerEvent:Connect(function(player, action)
	if action == "CallGunship" then
		requestGunshipStrike(player)
	elseif action == "CallFlareEvac" then
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if not hrp then return end
		-- Check if near an active Waystation Helipad for free pad extraction!
		local wsPad = workspace:GetAttribute("Highway_WaystationPadPos")
		local km = tonumber(workspace:GetAttribute("Highway_CurrentKm")) or 0
		if typeof(wsPad) == "Vector3" and (hrp.Position - wsPad).Magnitude <= 95 then
			startKestrelExtraction(player, wsPad, km, true)
		else
			-- Pop emergency flare on the highway center lane right ahead of player!
			local roadLZ = Vector3.new(0, Cfg.GROUND_Y, hrp.Position.Z - 18)
			startKestrelExtraction(player, roadLZ, km, false)
		end
	end
end)

print("[HighwayHeliEvac] Active - Kestrel 2 Animated Helicopter Extraction + RAIJIN 1-1 Gunship Support ready!")

-- (cam 1) Dec 24 2026

-- (road 1) Dec 24 2026: the Highway's notes and endings
