--!nocheck
-- ConvoyVehicleService (ServerScriptService/ConvoyVehicleService.server.lua)
-- Extends TLN_HMV + TLN_Turret for TOKOYO DEATH HIGHWAY (常世死道):
--   * Dual Fuel Tank: Gasoline (0..100) + Kegare Spirit Oil (0..100, +28% turbo speed)
--   * Hull Integrity (HullHP / HullMaxHP), 3-Tier Armor Plates, 2-Tier Front Ram Plow
--   * Dead Rails-style Weld-to-Truck physical cargo system (hold E to carry & weld
--     GasCan, SpiritFuelCan, RepairKit, ArmorPlate, TurretAmmoBox, ShrineRelic, KegareCore
--     onto the HMV roof/bed — rides cleanly through 10 km Torii Fog Tunnel re-origins!)
--   * Publishes live dashboard telemetry attributes on Workspace & HMV for HighwayHud & Audio.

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
local Remotes = HG:WaitForChild("Remotes")
local gameHint = Remotes:FindFirstChild("GameHint")

local sfxEvent = Remotes:FindFirstChild("HighwaySfx") or Instance.new("RemoteEvent")
sfxEvent.Name = "HighwaySfx"
sfxEvent.Parent = Remotes

local dropEvent = Remotes:FindFirstChild("ConvoyDropCargo") or Instance.new("RemoteEvent")
dropEvent.Name = "ConvoyDropCargo"
dropEvent.Parent = Remotes

local cargoFolder = workspace:WaitForChild("HighwayCargo", 15) or workspace

local function hint(p, text, kind)
	if gameHint then gameHint:FireClient(p, text, kind or "info") end
end

local function hintAll(text, kind)
	if not gameHint then return end
	for _, p in ipairs(Players:GetPlayers()) do
		gameHint:FireClient(p, text, kind or "info")
	end
end

-- Carried cargo per player (player -> Model)
local carrying = {}
-- Welded cargo slots on the HMV (slotIndex 1..MAX_WELDED_CARGO -> Model)
local weldedSlots = {}

-- 16 neat roof-rack & rear-bed weld offsets in HMV Chassis space (front = -Z)
local CARGO_SLOTS = {}
for row = 0, 3 do
	for col = 0, 3 do
		local x = -3.0 + col * 2.0
		local z = 3.2 + row * 1.9
		local y = 4.55
		table.insert(CARGO_SLOTS, CFrame.new(x, y, z))
	end
end

local convHMV = nil
local convState = {
	fuel = Cfg.VEHICLE.MaxFuel,
	fuelMax = Cfg.VEHICLE.MaxFuel,
	fuelTankTier = 0,
	engineTier = 0,
	spiritFuel = 0,
	spiritActive = false,
	hullHP = Cfg.VEHICLE.BaseHullHP,
	hullMax = Cfg.VEHICLE.BaseHullHP,
	armorTier = 0,
	plowTier = 0,
	turretAmmo = Cfg.VEHICLE.TurretAmmoPerRefill,
	stalled = false,
	baseMaxSpeed = nil,
}

local function syncAttrs()
	local weldedCount = 0
	local weldedValue = 0
	for _, m in pairs(weldedSlots) do
		if m and m.Parent then
			weldedCount += 1
			weldedValue += tonumber(m:GetAttribute("SellYen")) or 0
		end
	end
	workspace:SetAttribute("HMV_Fuel", math.floor(convState.fuel * 10) / 10)
	workspace:SetAttribute("HMV_FuelMax", math.floor(convState.fuelMax))
	workspace:SetAttribute("HMV_FuelTankTier", convState.fuelTankTier)
	workspace:SetAttribute("HMV_EngineTier", convState.engineTier)
	workspace:SetAttribute("HMV_SpiritFuel", math.floor(convState.spiritFuel * 10) / 10)
	workspace:SetAttribute("HMV_SpiritActive", convState.spiritActive)
	workspace:SetAttribute("HMV_HullHP", math.floor(convState.hullHP))
	workspace:SetAttribute("HMV_HullMax", math.floor(convState.hullMax))
	workspace:SetAttribute("HMV_ArmorTier", convState.armorTier)
	workspace:SetAttribute("HMV_PlowTier", convState.plowTier)
	workspace:SetAttribute("HMV_TurretAmmo", math.floor(convState.turretAmmo))
	workspace:SetAttribute("HMV_Stalled", convState.stalled)
	workspace:SetAttribute("HMV_WeldedCount", weldedCount)
	workspace:SetAttribute("HMV_WeldedValue", weldedValue)
	if convHMV and convHMV.Parent then
		convHMV:SetAttribute("Fuel", convState.fuel)
		convHMV:SetAttribute("FuelMax", convState.fuelMax)
		convHMV:SetAttribute("FuelTankTier", convState.fuelTankTier)
		convHMV:SetAttribute("EngineTier", convState.engineTier)
		convHMV:SetAttribute("SpiritFuel", convState.spiritFuel)
		convHMV:SetAttribute("HullHP", convState.hullHP)
		convHMV:SetAttribute("HullMax", convState.hullMax)
		convHMV:SetAttribute("ArmorTier", convState.armorTier)
		convHMV:SetAttribute("PlowTier", convState.plowTier)
		convHMV:SetAttribute("TurretAmmo", convState.turretAmmo)
		convHMV:SetAttribute("EngineStalled", convState.stalled)
	end
end

---------------------------------------------------------------------------
-- Physical Carry / Drop / Weld / Refuel / Repair Actions
---------------------------------------------------------------------------
local function clearWeldsOn(model)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("WeldConstraint") and d.Name == "ConvoyCargoWeld" then
			d:Destroy()
		end
	end
end

local function dropCarried(player)
	local m = carrying[player]
	if not m then return end
	carrying[player] = nil
	player:SetAttribute("CarryingCargo", nil)
	if not m.Parent or not m.PrimaryPart then return end
	clearWeldsOn(m)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local dropCF = hrp and (hrp.CFrame * CFrame.new(0, -1.5, -3.5)) or m:GetPivot()
	m:SetAttribute("CarriedBy", nil)
	m:SetAttribute("WeldedToConvoy", false)
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CanCollide = (p == m.PrimaryPart)
			p.Massless = false
		end
	end
	-- set down on whatever is under it, upright
	local rp = RaycastParams.new()
	rp.FilterDescendantsInstances = { m, char }
	local box, size = m:GetBoundingBox()
	local from = hrp and (hrp.CFrame * CFrame.new(0, 0.6, -(1.1 + size.Z * 0.5))).Position or dropCF.Position + Vector3.new(0, 2, 0)
	local hit = workspace:Raycast(from, Vector3.new(0, -14, 0), rp)
	if hit then
		local _, yaw = (hrp and hrp.CFrame or dropCF):ToOrientation()
		dropCF = CFrame.new(hit.Position + Vector3.new(0, size.Y * 0.5 + 0.03, 0)) * CFrame.Angles(0, yaw, 0) * box:ToObjectSpace(m:GetPivot())
	end
	m:PivotTo(dropCF)
	local pr = m.PrimaryPart:FindFirstChild("CargoPrompt")
	if pr then
		pr.Enabled = true
		pr.ActionText = "Pick up"
	end
end

local function pickUpCargo(player, model)
	if carrying[player] then
		hint(player, "Your hands are full. Load it on the truck or drop it.", "locked")
		return
	end
	if model:GetAttribute("CarriedBy") then return end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp or not model.PrimaryPart then return end

	-- Unweld if it was previously welded onto the HMV
	local oldSlot = model:GetAttribute("WeldedSlot")
	if oldSlot then
		weldedSlots[oldSlot] = nil
		model:SetAttribute("WeldedSlot", nil)
		model:SetAttribute("WeldedToConvoy", false)
	end
	clearWeldsOn(model)
	-- a model of several meshes stays in one piece
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") and p ~= model.PrimaryPart and not p:FindFirstChild("CargoInner") then
			local w = Instance.new("WeldConstraint")
			w.Name = "CargoInner"
			w.Part0, w.Part1 = model.PrimaryPart, p
			w.Parent = p
		end
	end

	carrying[player] = model
	model:SetAttribute("CarriedBy", player.UserId)
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then
			p.Anchored = false
			p.CanCollide = false
			p.Massless = true
		end
	end
	-- against the belly, where two hands can hold it (HandWork puts them there)
	local box, size = model:GetBoundingBox()
	local at = hrp.CFrame * (model:GetAttribute("CarryCF") or CFrame.new(0, -0.45, -(0.72 + size.Z * 0.5)))
	model:PivotTo(at * box:ToObjectSpace(model:GetPivot()))
	local w = Instance.new("WeldConstraint")
	w.Name = "ConvoyCargoWeld"
	w.Part0 = hrp
	w.Part1 = model.PrimaryPart
	w.Parent = model.PrimaryPart

	local pr = model.PrimaryPart:FindFirstChild("CargoPrompt")
	if pr then pr.Enabled = false end

	if not model:GetAttribute("CarryCF") then hint(player, ("Take the %s to the back of the truck."):format(model:GetAttribute("CargoLabel") or "Cargo"), "info") end
	player:SetAttribute("CarryingCargo", model:GetAttribute("CargoLabel") or "Cargo")
	syncAttrs()
end

local function findFreeSlot()
	for i = 1, #CARGO_SLOTS do
		if not weldedSlots[i] or not weldedSlots[i].Parent then
			return i
		end
	end
	return nil
end

local function weldCarriedToHMV(player)
	local m = carrying[player]
	if not m or not convHMV then return false end
	local ch = convHMV:FindFirstChild("Chassis") or convHMV.PrimaryPart
	if not ch or not m.PrimaryPart or m:GetAttribute("CarryCF") then return false end -- (pieces of the truck itself go where they belong)

	local slot = findFreeSlot()
	if not slot then
		hint(player, "The truck is full. Sell at the next rest stop.", "locked")
		return false
	end

	carrying[player] = nil
	player:SetAttribute("CarryingCargo", nil)
	clearWeldsOn(m)
	m:SetAttribute("CarriedBy", nil)
	m:SetAttribute("WeldedToConvoy", true)
	m:SetAttribute("WeldedSlot", slot)
	weldedSlots[slot] = m

	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") then
			p.Anchored = false
			p.CanCollide = false
			p.Massless = true
		end
	end
	-- on the deck of the rack, not through it
	local box, size = m:GetBoundingBox()
	local at = CARGO_SLOTS[slot]
	m:PivotTo(ch.CFrame * CFrame.new(at.X * 0.95, 4.72 + size.Y * 0.5, 4.5 + (at.Z - 3.2) * 0.82) * box:ToObjectSpace(m:GetPivot()))
	local w = Instance.new("WeldConstraint")
	w.Name = "ConvoyCargoWeld"
	w.Part0 = ch
	w.Part1 = m.PrimaryPart
	w.Parent = m.PrimaryPart

	local pr = m.PrimaryPart:FindFirstChild("CargoPrompt")
	if pr then
		pr.Enabled = true
		pr.ActionText = "Take it off"
	end

	sfxEvent:FireAllClients("weld", ch.Position)
	hint(player, ("%s loaded. %d/%d on the truck."):format(m:GetAttribute("CargoLabel") or "Cargo", slot, #CARGO_SLOTS), "info")
	syncAttrs()
	return true
end

local rebuildVisualUpgrades
local function consumeCarriedOnHMV(player)
	local m = carrying[player]
	if not m or not convHMV then return false end
	local cargoType = m:GetAttribute("CargoType")
	local spec = cargoType and Cfg.CARGO_ITEMS[cargoType]
	if not spec then return false end

	local ch = convHMV:FindFirstChild("Chassis") or convHMV.PrimaryPart
	local pos = ch and ch.Position or Vector3.zero

	if spec.kind == "fuel" then
		convState.spiritFuel = math.min(Cfg.VEHICLE.MaxSpiritFuel, convState.spiritFuel + 22)
		convState.spiritActive = true
		convState.stalled = false
		sfxEvent:FireAllClients("fuel_pour", pos)
		hintAll(("%s filled it up. The truck is faster for a while."):format(player.DisplayName), "info")
	elseif spec.kind == "spirit_fuel" then
		convState.spiritFuel = math.min(Cfg.VEHICLE.MaxSpiritFuel, convState.spiritFuel + (spec.fuelAmount or 45))
		convState.spiritActive = true
		convState.stalled = false
		sfxEvent:FireAllClients("spirit_fuel", pos)
		hintAll(("%s added spirit oil. The truck is faster for a while."):format(player.DisplayName), "info")
	elseif spec.kind == "repair" then
		hint(player, "Nothing on this truck is broken. Load it on the back and sell it.", "info")
		return false
	elseif spec.kind == "armor" then
		if convState.armorTier >= 3 then hint(player, "There is no room for more armor. Load it on the back and sell it.", "info") return false end
		convState.armorTier += 1
		rebuildVisualUpgrades()
		sfxEvent:FireAllClients("weld", pos)
		hintAll(("%s put armor on the truck."):format(player.DisplayName), "info")
	elseif spec.kind == "turret_ammo" then
		convState.turretAmmo += (spec.ammoAmount or 120)
		sfxEvent:FireAllClients("weld", pos)
		hintAll(("%s loaded the roof gun. +%d rounds"):format(player.DisplayName, spec.ammoAmount or 120), "info")
	else
		-- Relics & Cores weld straight to the roof rack so players haul them to the Waystation!
		return weldCarriedToHMV(player)
	end

	carrying[player] = nil
	player:SetAttribute("CarryingCargo", nil)
	m:Destroy()
	syncAttrs()
	return true
end

---------------------------------------------------------------------------
-- Visual Zero-Neon Armor & Plow Retrofit Plates on HMV
---------------------------------------------------------------------------
function rebuildVisualUpgrades()
	if not convHMV or not convHMV.Parent then return end
	local ch = convHMV:FindFirstChild("Chassis") or convHMV.PrimaryPart
	if not ch then return end
	local old = convHMV:FindFirstChild("TDH_Upgrades")
	if old then old:Destroy() end
	local folder = Instance.new("Folder")
	folder.Name = "TDH_Upgrades"
	folder.Parent = convHMV

	local function addPlate(name, size, offsetCF, mat, col)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Material = mat
		p.Color = col
		p.CanCollide = false
		p.Massless = true
		p.CFrame = ch.CFrame * offsetCF
		p.Parent = folder
		local w = Instance.new("WeldConstraint")
		w.Part0 = ch
		w.Part1 = p
		w.Parent = p
	end

	-- (Dec 23 2026) our own meshes (Blender, see TruckKit): plain plates only if they are missing
	local kits = ServerStorage:FindFirstChild("HighwayTemplates")
	local function addKit(name, cf)
		local t = kits and kits:FindFirstChild("TK_" .. name)
		if not t then return false end
		local m = t:Clone()
		m:PivotTo(ch.CFrame * cf)
		for _, p in ipairs(m:GetDescendants()) do
			if p:IsA("BasePart") then
				p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, false, true
			end
		end
		m.Parent = folder
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = ch, m.PrimaryPart
		w.Parent = m.PrimaryPart
		return true
	end
	local L90, R90 = CFrame.Angles(0, math.rad(90), 0), CFrame.Angles(0, math.rad(-90), 0)
	local A, P, T, E = convState.armorTier, convState.plowTier, convState.fuelTankTier, convState.engineTier
	if addKit("Rack", CFrame.new(0, 4.62, 6.75)) then
		if A >= 1 then
			local n = A == 1 and "ArmorWood" or A == 2 and "ArmorSteel" or "ArmorLacquer"
			addKit(n, CFrame.new(-4.62, 1.4, 1.2) * L90)
			addKit(n, CFrame.new(4.62, 1.4, 1.2) * R90)
			addKit("Slats", CFrame.new(0, 2.95, -3.75))
		end
		if P >= 1 then addKit(P == 1 and "RamBar" or "RamSpiked", P == 1 and CFrame.new(0, 0.2, -10.95) or CFrame.new(0, 0.1, -12.1)) end
		if T >= 1 then addKit("Tank", CFrame.new(-5.1, 0.95, 6.2) * L90) end
		if T >= 2 then addKit("Tank", CFrame.new(5.1, 0.95, 6.2) * R90) end
		if E >= 1 then addKit("Snorkel", CFrame.new(4.45, 2.8, -3.2) * R90) end
		if E >= 2 then
			addKit("Exhaust", CFrame.new(-4.75, 3.2, 2.4) * L90)
			addKit("Exhaust", CFrame.new(4.75, 3.2, 2.4) * R90)
		end
		return
	end

	-- Roof cargo rail frame (always present so players clearly see where loot welds!)
	addPlate("CargoRailL", Vector3.new(0.25, 0.35, 8.2), CFrame.new(-3.8, 3.9, 5.8), Enum.Material.Metal, Color3.fromRGB(48, 52, 46))
	addPlate("CargoRailR", Vector3.new(0.25, 0.35, 8.2), CFrame.new(3.8, 3.9, 5.8), Enum.Material.Metal, Color3.fromRGB(48, 52, 46))

	-- Armor Tier Plates (Tier 1 Timber -> Tier 2 SDF Steel -> Tier 3 Dark Lacquer + Brass Ofuda)
	if convState.armorTier >= 1 then
		local mat = convState.armorTier == 1 and Enum.Material.WoodPlanks or (convState.armorTier == 2 and Enum.Material.DiamondPlate or Enum.Material.Metal)
		local col = convState.armorTier == 1 and Color3.fromRGB(118, 86, 54) or (convState.armorTier == 2 and Color3.fromRGB(66, 74, 62) or Color3.fromRGB(132, 30, 26))
		addPlate("SideArmorL", Vector3.new(0.35, 2.2, 11.5), CFrame.new(-4.55, 1.4, 1.2), mat, col)
		addPlate("SideArmorR", Vector3.new(0.35, 2.2, 11.5), CFrame.new(4.55, 1.4, 1.2), mat, col)
		addPlate("WindshieldSlats", Vector3.new(6.8, 0.28, 0.25), CFrame.new(0, 2.95, -3.6), mat, col)
	end

	-- Front Ram Plow
	if convState.plowTier >= 1 then
		local pCol = convState.plowTier == 1 and Color3.fromRGB(58, 60, 62) or Color3.fromRGB(142, 34, 28)
		addPlate("RamPlowMain", Vector3.new(8.6, 2.6, 0.65), CFrame.new(0, 0.55, -10.3) * CFrame.Angles(math.rad(-22), 0, 0), Enum.Material.DiamondPlate, pCol)
		if convState.plowTier >= 2 then
			for _, sx in ipairs({ -3.4, -1.7, 0, 1.7, 3.4 }) do
				addPlate("RamSpike", Vector3.new(0.35, 0.35, 1.6), CFrame.new(sx, 0.3, -11.1), Enum.Material.Metal, Color3.fromRGB(172, 168, 158))
			end
		end
	end

	-- Auxiliary External Fuel Tanks (Tier 1 single rear drum, Tier 2 twin long-haul drums!)
	if convState.fuelTankTier >= 1 then
		local tCol = convState.fuelTankTier == 1 and Color3.fromRGB(142, 38, 30) or Color3.fromRGB(56, 68, 50)
		addPlate("AuxTankL", Vector3.new(1.1, 1.5, 3.6), CFrame.new(-4.85, 1.15, 6.2), Enum.Material.Metal, tCol)
		if convState.fuelTankTier >= 2 then
			addPlate("AuxTankR", Vector3.new(1.1, 1.5, 3.6), CFrame.new(4.85, 1.15, 6.2), Enum.Material.Metal, tCol)
		end
	end

	-- Turbo Diesel Intake & Twin Exhaust Stacks (zero Neon!)
	if convState.engineTier >= 1 then
		local sCol = Color3.fromRGB(48, 52, 56)
		addPlate("TurboSnorkel", Vector3.new(0.55, 3.4, 0.55), CFrame.new(4.25, 2.8, -3.2), Enum.Material.Metal, sCol)
		if convState.engineTier >= 2 then
			addPlate("TwinExhaustL", Vector3.new(0.45, 3.6, 0.45), CFrame.new(-4.25, 3.0, 2.4), Enum.Material.Metal, Color3.fromRGB(78, 72, 66))
			addPlate("TwinExhaustR", Vector3.new(0.45, 3.6, 0.45), CFrame.new(4.25, 3.0, 2.4), Enum.Material.Metal, Color3.fromRGB(78, 72, 66))
		end
	end
end

---------------------------------------------------------------------------
-- Attach Convoy Survival Prompts & Hooks to TLN_HMV
---------------------------------------------------------------------------
local function attachToHMV(hmv)
	if convHMV == hmv then return end
	convHMV = hmv
	local ch = hmv:WaitForChild("Chassis", 10) or hmv.PrimaryPart
	if not ch then return end

	-- Record original VehicleSeat MaxSpeed for Spirit Fuel boost / Stall clamp
	local driveSeat = hmv:FindFirstChild("DriveSeat", true)
	if driveSeat and driveSeat:IsA("VehicleSeat") then
		convState.baseMaxSpeed = driveSeat.MaxSpeed
	end

	-- Fuel / Apply Carried Item prompt on left rear quarter
	local fuelAt = Instance.new("Attachment")
	fuelAt.Name = "TDH_FuelPort"
	fuelAt.Position = Vector3.new(-4.8, -0.2, 4.5) -- the filler neck, at belly height
	fuelAt.Parent = ch

	local fuelPrompt = Instance.new("ProximityPrompt")
	fuelPrompt.Name = "FuelApplyPrompt"
	fuelPrompt.ActionText = "Fuel or armor"
	fuelPrompt.ObjectText = "Truck"
	fuelPrompt.HoldDuration = 0.45
	fuelPrompt.MaxActivationDistance = 10
	fuelPrompt.RequiresLineOfSight = false
	fuelPrompt.Parent = fuelAt
	fuelPrompt.Triggered:Connect(function(p)
		if carrying[p] then
			consumeCarriedOnHMV(p)
		else
			hint(p, "Bring a jerrycan or spirit oil: the truck goes faster for a while. Armor plates fit here too.", "info")
		end
	end)

	-- Roof / Rear Bed Weld Rack prompt
	local rackAt = Instance.new("Attachment")
	rackAt.Name = "TDH_CargoGrid"
	rackAt.Position = Vector3.new(0, 2.2, 10.6)
	rackAt.Parent = ch

	local rackPrompt = Instance.new("ProximityPrompt")
	rackPrompt.Name = "WeldCargoPrompt"
	rackPrompt.ActionText = "Load the truck"
	rackPrompt.ObjectText = "Cargo rack"
	rackPrompt.HoldDuration = 0.35
	rackPrompt.MaxActivationDistance = 10
	rackPrompt.RequiresLineOfSight = false
	rackPrompt.Parent = rackAt
	rackPrompt.Triggered:Connect(function(p)
		if carrying[p] then
			weldCarriedToHMV(p)
		else
			hint(p, "Bring something here first: fuel, armor or a relic.", "info")
		end
	end)

	rebuildVisualUpgrades()
	syncAttrs()
end

-- Wire CargoPickup prompts dynamically as HighwayChunkStreamer spawns them
local function hookCargoModel(m)
	if not m:IsA("Model") or not m:GetAttribute("CargoType") then return end
	local body = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart")
	local pr = body and body:FindFirstChild("CargoPrompt")
	if pr then
		pr.Triggered:Connect(function(p)
			pickUpCargo(p, m)
		end)
	end
end

cargoFolder.ChildAdded:Connect(hookCargoModel)
for _, c in ipairs(cargoFolder:GetChildren()) do hookCargoModel(c) end

Players.PlayerRemoving:Connect(dropCarried)
dropEvent.OnServerEvent:Connect(dropCarried)

---------------------------------------------------------------------------
-- Server Hooks for WaystationService & HighwayDirector
---------------------------------------------------------------------------
local hooks = ServerStorage:FindFirstChild("GameHooks") or Instance.new("Folder")
hooks.Name = "GameHooks"
hooks.Parent = ServerStorage

local convoyApi = hooks:FindFirstChild("ConvoyServiceAPI") or Instance.new("BindableFunction")
convoyApi.Name = "ConvoyServiceAPI"
convoyApi.Parent = hooks
convoyApi.OnInvoke = function(action, arg1, arg2)
	if action == "GetState" then
		return convState
	elseif action == "GetHMV" then
		return convHMV
	elseif action == "GetLead" then -- the truck, or a tank / helicopter with a driver that is further up the road
		local best = convHMV
		local ch = best and best:FindFirstChild("Chassis")
		local z = ch and ch.Position.Z or 0
		local vf = workspace:FindFirstChild("Vehicles")
		for _, v in ipairs(vf and vf:GetChildren() or {}) do
			local c = v ~= convHMV and v:GetAttribute("Driver") ~= nil and v:FindFirstChild("Chassis")
			if c and c.Position.Z < z then best, z = v, c.Position.Z end
		end
		return best
	elseif action == "TakeCarried" then -- (player, cargo type): out of their hands and gone, for TruckBuildServer
		local m = carrying[arg1]
		if not m or m:GetAttribute("CargoType") ~= arg2 then return false end
		carrying[arg1] = nil
		arg1:SetAttribute("CarryingCargo", nil)
		m:Destroy()
		syncAttrs()
		return true
	elseif action == "DamageHull" then
		local rawDmg = tonumber(arg1) or 25
		local isRam = (arg2 == true)
		local red = isRam and (Cfg.VEHICLE.PlowDamageReduction[convState.plowTier + 1] or 0) or 0
		local dmg = 0 * rawDmg * (1 - red) -- nothing breaks this truck
		convState.hullHP = math.max(1, convState.hullHP - dmg)
		if convState.hullHP <= 0 then
			convState.stalled = true
			hintAll("The engine is dead. Fix the truck with a repair kit.", "locked")
		end
		syncAttrs()
		return convState.hullHP
	elseif action == "ApplyUpgrade" then
		local upgKey = tostring(arg1)
		if upgKey == "RefuelFull" then
			convState.fuel = convState.fuelMax
			convState.stalled = false
			if arg2 ~= "loop" then convState.spiritFuel = Cfg.VEHICLE.MaxSpiritFuel end
		elseif upgKey == "RepairHull" then
			convState.hullHP = convState.hullMax
			convState.stalled = false
		elseif upgKey == "TurretAmmo" then
			convState.turretAmmo += Cfg.VEHICLE.TurretAmmoPerRefill
		elseif upgKey == "FuelTank1" or upgKey == "FuelTank2" then
			local t = Cfg.UPGRADES[upgKey].tier
			if t <= convState.fuelTankTier then return false, "Already equipped or higher." end
			convState.fuelTankTier = t
			convState.fuel = convState.fuelMax
			convState.stalled = (convState.hullHP <= 0)
			rebuildVisualUpgrades()
		elseif upgKey == "EngineTier1" or upgKey == "EngineTier2" then
			local t = Cfg.UPGRADES[upgKey].tier
			if t <= convState.engineTier then return false, "Already equipped or higher." end
			convState.engineTier = t
			rebuildVisualUpgrades()
		elseif upgKey == "ArmorTier1" or upgKey == "ArmorTier2" or upgKey == "ArmorTier3" then
			local t = Cfg.UPGRADES[upgKey].tier
			if t <= convState.armorTier then return false, "Already equipped or higher." end
			convState.armorTier = t
			convState.hullMax = Cfg.VEHICLE.BaseHullHP + t * Cfg.VEHICLE.ArmorHPPerTier
			convState.hullHP = convState.hullMax
			rebuildVisualUpgrades()
		elseif upgKey == "PlowTier1" or upgKey == "PlowTier2" then
			local t = Cfg.UPGRADES[upgKey].tier
			if t <= convState.plowTier then return false, "Already equipped or higher." end
			convState.plowTier = t
			rebuildVisualUpgrades()
		else
			return false, "Unknown upgrade."
		end
		syncAttrs()
		return true
	elseif action == "SellWeldedRelics" then
		local mult = tonumber(arg1) or 1.0
		local totalYen, count = 0, 0
		for slot, m in pairs(weldedSlots) do
			if m and m.Parent then
				local cType = m:GetAttribute("CargoType")
				local spec = cType and Cfg.CARGO_ITEMS[cType]
				if spec and (spec.kind == "relic" or spec.kind == "repair" or spec.kind == "armor") then
					totalYen += math.floor((spec.sellYen or 500) * mult)
					count += 1
					weldedSlots[slot] = nil
					m:Destroy()
				end
			end
		end
		syncAttrs()
		return totalYen, count
	end
	return nil
end

---------------------------------------------------------------------------
-- Live Fuel Burn, Stall Enforcement & Auto-Discovery Loop
---------------------------------------------------------------------------
local lastPos = nil
local lowFuelWarned = false

RunService.Heartbeat:Connect(function(dt)
	if not convHMV or not convHMV.Parent then
		local vf = workspace:FindFirstChild("Vehicles")
		local found = vf and vf:FindFirstChild(Cfg.VEHICLE.TemplateName)
		if found then attachToHMV(found) end
		return
	end

	local ch = convHMV:FindFirstChild("Chassis") or convHMV.PrimaryPart
	local seat = convHMV:FindFirstChild("DriveSeat", true)
	if not ch then return end

	local pos = ch.Position
	local moved = lastPos and (pos - lastPos).Magnitude or 0
	if moved > 60 then moved = 0 end -- put somewhere else, not driven
	lastPos = pos
	local speed = ch.AssemblyLinearVelocity.Magnitude
	workspace:SetAttribute("HMV_Speed", math.floor(speed))

	local hasDriver = seat and seat:IsA("VehicleSeat") and seat.Occupant ~= nil
	if hasDriver and not convState.stalled then
		-- Burn Spirit Fuel first if loaded (gives +28% turbo boost!), otherwise Gasoline
		local burn = moved * Cfg.VEHICLE.FuelBurnPerStud + Cfg.VEHICLE.IdleFuelBurnPerSec * dt
		-- the needle drops to 96 and climbs back to 100: it moves, but it never runs dry
		convState.wave = ((convState.wave or 0) + (speed > 3 and dt or dt * 0.2) / 80 * math.pi * 2) % (math.pi * 2)
		if convState.spiritFuel > 0 then
			convState.spiritActive = true
			convState.spiritFuel = math.max(0, convState.spiritFuel - burn * Cfg.VEHICLE.SpiritFuelBurnMul / (1 + convState.fuelTankTier * 0.5))
		else
			convState.spiritActive = false
			convState.fuel = convState.fuelMax * (0.98 + 0.02 * math.cos(convState.wave))
		end

		if convState.fuel <= 0 and convState.spiritFuel <= 0 then
			convState.stalled = true
			sfxEvent:FireAllClients("engine_stall", pos)
			hintAll("Out of fuel. Find a jerrycan nearby.", "locked")
		elseif convState.fuel < (convState.fuelMax * 0.18) and convState.spiritFuel <= 0 and not lowFuelWarned then
			lowFuelWarned = true
			hintAll("Low fuel. Stop at the next gas station or shop.", "locked")
		elseif convState.fuel >= (convState.fuelMax * 0.25) then
			lowFuelWarned = false
		end
	end

	-- Apply live MaxSpeed clamp (0 if stalled/critical, Engine Tier tune + Spirit Fuel turbo!)
	if seat and seat:IsA("VehicleSeat") and convState.baseMaxSpeed then
		local engMul = 1 + convState.engineTier * (Cfg.VEHICLE.EngineSpeedPerTier or 0.14)
		if convState.stalled or convState.hullHP <= 0 then
			seat.MaxSpeed = 0
		elseif convState.spiritActive then
			seat.MaxSpeed = convState.baseMaxSpeed * engMul * Cfg.VEHICLE.SpiritSpeedBonus
		else
			seat.MaxSpeed = convState.baseMaxSpeed * engMul
		end
	end

	syncAttrs()
end)

-- (loop 8) Dec 24 2026

-- (drive 1) Dec 26 2026

-- (door 1) Dec 26 2026

-- (armour 1) Jan 1 2027
