if workspace:GetAttribute("MatchMode") == "Endless" or workspace:GetAttribute("PlaceMode") == "Endless" or game.PlaceId == 85800212472359 then return end
-- ExtractionService
--
-- The only way out of the ward alive. Each point in Workspace.ExtractionPoints
-- has a red flare: hold E on it to call extraction. That starts a countdown and
-- draws a horde (and a second one halfway). When it ends, every standing
-- player inside the circle extracts: back to the Sanctuary with everything
-- they carry, and their gear is saved (InventoryService). Downed players in the
-- circle are left behind unless someone revives them in time.
-- After use a point cools down before it can be called again.
--
-- Nov 20 2026: extraction is now a scene, not a teleport. When the timer ends the point goes
-- to "Boarding": the squad in the circle runs to Kestrel 2's doors (EVAC LZ) or the convoy's
-- HMVs (CONVOY), climbs aboard (Boarded hides them for everyone), the vehicle leaves and the
-- teleport fires after the departure shot (ExtractionRoutes.TELEPORT_AT). ExtractionVehicles
-- draws all of it on every client. Kestrel's door gunners shoot anomalies near the LZ: a few
-- rounds while it orbits, a full gun run to clear the pad when called, cover fire while landed.
--
-- Point attributes (read by the ExtractionHud client):
--   State = "Ready" | "Calling" | "Boarding" | "Cooldown",  EndsAt / BoardAt / DepartedAt / ReadyAt = server time
-- Player attributes while extracting: Extracting = point name, ExtractStart = server time, Boarded
--
-- Nov 21 2026 (Alex): calling takes an item. EVAC LZ is the helipad on the clinic's roof and
-- Kestrel 2 only comes for a red flare (RequiresItem = "FlareGun", spent); the convoy rolls out of
-- the JGSDF base camp when someone raises it on a radio (RequiresItem = "FieldRadio", kept).
-- ExtractionSignal tells every client to draw the flare going up / play the radio exchange, the
-- caller holds the flare gun or the handset for a moment, and the pad's red smoke burns while
-- Kestrel is inbound.

-- Match places only (PlaceConfig): the lobby has no ward to run this in.
if not require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("PlaceConfig")).isMatch() then return end

local Players       = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local hooks  = ServerStorage:WaitForChild("GameHooks")
local points = workspace:WaitForChild("ExtractionPoints")
local HG = game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame")
local extractionState = HG:WaitForChild("Remotes"):WaitForChild("ExtractionState")
local Routes = require(HG:WaitForChild("Modules"):WaitForChild("ExtractionRoutes"))
local sites = workspace:WaitForChild("ExtractionSites", 20)
local lzSite = sites and sites:FindFirstChild("EvacLZ")
local ServerInventory = require(HG.Modules:WaitForChild("ServerInventory"))
local ItemRegistry = require(HG.Modules:WaitForChild("ItemRegistry"))
local gameHint = HG.Remotes:FindFirstChild("GameHint")
local signalRemote = HG.Remotes:FindFirstChild("ExtractionSignal")
if not signalRemote then
	signalRemote = Instance.new("RemoteEvent")
	signalRemote.Name = "ExtractionSignal"
	signalRemote.Parent = HG.Remotes
end
local kitTemplates = ServerStorage:FindFirstChild("WardKitTemplates")

local function hint(p, text, kind)
	if gameHint then gameHint:FireClient(p, text, kind) end
end

local CALL_TIME = 45
local COOLDOWN  = 90
local BASE_HORDE = 6

local function now() return workspace:GetServerTimeNow() end

local function standing(p)
	local char = p.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return p:GetAttribute("InGame") == true and hum ~= nil and hum.Health > 0 and char:GetAttribute("Downed") ~= true
end

local function center(point)
	return (point.PrimaryPart or point:FindFirstChildWhichIsA("BasePart")).Position
end

-- Vertical reach of the circle. EVAC LZ's landing pad stands ~12.8 studs above
-- its Center part since the x1.5 rescale, so the old 12-stud limit left anyone
-- on the pad un-extracted. A point can set its own with a HeightRange attribute.
local HEIGHT_RANGE = 20

local function inside(p, point)
	local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
	if not root then return false end
	local c = center(point)
	return (Vector2.new(root.Position.X, root.Position.Z) - Vector2.new(c.X, c.Z)).Magnitude <= (point:GetAttribute("Radius") or 16)
		and math.abs(root.Position.Y - c.Y) < (point:GetAttribute("HeightRange") or HEIGHT_RANGE)
end

local function horde(point, size)
	hooks.SpawnHorde:Fire(center(point), size)
end

local function extract(p, point)
	p:SetAttribute("LastExit", "extract")
	-- before the carried items are saved: RosterService takes back the Soldier's loaned rifle
	if _G.TLN_BeforeExtract then pcall(_G.TLN_BeforeExtract, p, point) end
	local ok = hooks.ReturnToLobby:Invoke(p, "extract")
	if ok then
		hooks.PlayerExtracted:Fire(p)
		extractionState:FireClient(p, { extracted = true, point = point:GetAttribute("Label") })
		print(("[ExtractionService] %s extracted at %s"):format(p.Name, point.Name))
	end
end

-- the squad in the circle runs to the vehicle, climbs aboard, and is teleported once the
-- vehicle has left (a failed teleport, e.g. in Studio, puts them back on their feet)
local function release(p)
	p:SetAttribute("Extracting", nil)
	p:SetAttribute("ExtractStart", nil)
	p:SetAttribute("Boarded", nil)
	local char = p.Character
	if char then
		local root = char:FindFirstChild("HumanoidRootPart")
		if root then root.Anchored = false end
		local ff = char:FindFirstChild("ExtractShield")
		if ff then ff:Destroy() end
	end
end

local function board(point)
	local t0 = now()
	point:SetAttribute("State", "Boarding")
	point:SetAttribute("BoardAt", t0)
	point:SetAttribute("DepartedAt", t0 + Routes.BOARD)
	local targets = Routes.boardTargets(point, lzSite)
	local squad = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if standing(p) and inside(p, point) then table.insert(squad, p) end
	end
	for _, p in ipairs(squad) do
		p:SetAttribute("Extracting", point.Name)
		p:SetAttribute("ExtractStart", t0)
		local char = p.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if hum and root then
			local ff = Instance.new("ForceField")
			ff.Name = "ExtractShield"
			ff.Visible = false
			ff.Parent = char
			local best, bd = nil, math.huge
			for _, tp in ipairs(targets) do
				local d = (tp - root.Position).Magnitude
				if d < bd then best, bd = tp, d end
			end
			if best then hum:MoveTo(best) end
		end
	end
	print(("[ExtractionService] %s: %d boarding"):format(point.Name, #squad))
	task.delay(Routes.HIDE_AT, function()
		for _, p in ipairs(squad) do
			if p.Parent and p:GetAttribute("Extracting") == point.Name then
				p:SetAttribute("Boarded", true)
				local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				if root then root.Anchored = true end
			end
		end
	end)
	task.delay(Routes.TELEPORT_AT, function()
		local n = 0
		for _, p in ipairs(squad) do
			if p.Parent and p:GetAttribute("Extracting") == point.Name then
				n += 1
				local ok = pcall(extract, p, point)
				-- still here a few seconds later: the teleport didn't happen
				task.delay(6, function()
					if p.Parent and p:GetAttribute("Extracting") == point.Name then release(p) end
				end)
				if not ok then release(p) end
			end
		end
		print(("[ExtractionService] %s: %d extracted"):format(point.Name, n))
	end)
	task.delay(Routes.BOARD, function()
		if point:GetAttribute("State") == "Boarding" then
			point:SetAttribute("State", "Cooldown")
			point:SetAttribute("ReadyAt", now() + COOLDOWN)
		end
	end)
end

-- the caller holds the flare gun up / the handset to the ear for a moment (everyone sees it)
local function holdProp(caller, kind)
	local char = caller.Character
	local arm = char and (char:FindFirstChild("Right Arm") or char:FindFirstChild("RightHand"))
	local src = kitTemplates and kitTemplates:FindFirstChild(kind == "flare" and "WK_FlareGun" or "WK_Radio")
	if not arm or not src then return end
	local m = Instance.new("Model")
	m.Name = "SignalProp"
	-- template parts sit in piece space (origin = the template's pivot). The flare gun's grip goes in
	-- the hand with the barrel up the arm; the radio is shrunk to a handset-sized box at the hand.
	local flare = kind == "flare"
	local s = flare and 1 or 0.42
	local grip = flare and Vector3.new(0, -0.1, 0.5) or Vector3.new(0, 0.9, 0)
	local hand = arm.CFrame * CFrame.new(0, -1.0, -0.1) * CFrame.Angles(math.rad(flare and 90 or 0), 0, 0)
	for _, p in ipairs(src.Visual:GetChildren()) do
		local c = p:Clone()
		c.Anchored = false
		c.CanCollide, c.CanQuery, c.CanTouch = false, false, false
		c.Massless = true
		c.Size = p.Size * s
		c.CFrame = hand * CFrame.new((p.Position - grip) * s) * p.CFrame.Rotation
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = arm, c
		w.Parent = c
		c.Parent = m
	end
	m.Parent = char
	task.delay(kind == "flare" and 2.2 or 6, function() if m.Parent then m:Destroy() end end)
end

-- the pad's red smoke (and the beacon light) while Kestrel is inbound
local function padSmoke(point, on)
	local flare = point:FindFirstChild("Flare")
	if not flare then return end
	for _, d in ipairs(flare:GetChildren()) do
		if d:IsA("Smoke") or d:IsA("PointLight") or d:IsA("ParticleEmitter") then d.Enabled = on end
	end
end

local function call(point, caller)
	if point:GetAttribute("State") ~= "Ready" or not standing(caller) then return end
	local need = point:GetAttribute("RequiresItem")
	if need then
		if ServerInventory.GetTotalQuantity(caller, need) < 1 then
			local def = ItemRegistry.get(need)
			hint(caller, point:GetAttribute("NeedText") or ("You need a " .. (def and def.name or need) .. "."), "locked")
			return
		end
		if point:GetAttribute("ConsumeItem") then
			if not ServerInventory.RemoveById(caller, need, 1) then return end
			hooks.InventoryChanged:Fire(caller)
		end
	end
	local kind = point:GetAttribute("CallKind") or "radio"
	local root = caller.Character and caller.Character:FindFirstChild("HumanoidRootPart")
	signalRemote:FireAllClients({ kind = kind, point = point.Name, caller = caller.DisplayName,
		userId = caller.UserId, pos = root and root.Position or center(point), label = point:GetAttribute("Label") })
	pcall(holdProp, caller, kind)
	if kind == "flare" then padSmoke(point, true) end
	-- how hard the ward is hitting right now (ZombieRoundDirector), not how
	-- many rounds this long-running public server has seen
	local round = workspace:GetAttribute("WardPressure") or 1
	point:SetAttribute("State", "Calling")
	point:SetAttribute("CalledAt", now())
	point:SetAttribute("EndsAt", now() + CALL_TIME)
	point:SetAttribute("CalledBy", caller.DisplayName)
	print(("[ExtractionService] %s called %s"):format(caller.Name, point.Name))
	horde(point, BASE_HORDE + math.min(round, 8))
	task.delay(CALL_TIME / 2, function()
		if point:GetAttribute("State") == "Calling" then horde(point, 4 + math.floor(round / 2)) end
	end)
end

-- Campaign: evac is locked until the chapter script opens it (State "Locked":
-- no prompt, no HUD marker). CampaignService sets State = "Ready" when it's time.
local function initialState()
	return workspace:GetAttribute("MatchMode") == "Campaign" and "Locked" or "Ready"
end

local function setup(point)
	local prompt = point:FindFirstChild("CallPrompt", true)
	if not prompt then return end
	point:SetAttribute("State", initialState())
	padSmoke(point, false)
	point:GetAttributeChangedSignal("State"):Connect(function()
		local s = point:GetAttribute("State")
		if s ~= "Calling" and s ~= "Boarding" then padSmoke(point, false) end
	end)
	prompt.Triggered:Connect(function(p) call(point, p) end)
end

-- LobbyService publishes the server's mode at start-up; wait for it (briefly)
-- so the points start in the right state.
do
	local t0 = os.clock()
	while workspace:GetAttribute("MatchMode") == nil and os.clock() - t0 < 10 do task.wait(0.1) end
end
for _, p in ipairs(points:GetChildren()) do setup(p) end
points.ChildAdded:Connect(setup)

-- QA (Studio only): player attribute _ExtractQA = "kit" gives a Flare Gun and a Field Radio;
-- = "EvacLZ" / "Convoy" calls that point as if the prompt was held (the item rules still apply)
if game:GetService("RunService"):IsStudio() then
	local function watch(p)
		p:GetAttributeChangedSignal("_ExtractQA"):Connect(function()
			local v = p:GetAttribute("_ExtractQA")
			if v == "kit" then
				ServerInventory.AddItem(p, "FlareGun", 1)
				ServerInventory.AddItem(p, "FieldRadio", 1)
				hooks.InventoryChanged:Fire(p)
			elseif type(v) == "string" and points:FindFirstChild(v) then
				call(points[v], p)
			end
		end)
	end
	for _, p in ipairs(Players:GetPlayers()) do watch(p) end
	Players.PlayerAdded:Connect(watch)
end

task.spawn(function()
	while true do
		task.wait(0.25)
		for _, point in ipairs(points:GetChildren()) do
			local state = point:GetAttribute("State")
			local prompt = point:FindFirstChild("CallPrompt", true)
			if prompt then prompt.Enabled = (state == "Ready") end
			if state == "Calling" and now() >= (point:GetAttribute("EndsAt") or 0) then
				board(point)
			elseif state == "Cooldown" and now() >= (point:GetAttribute("ReadyAt") or 0) then
				point:SetAttribute("State", "Ready")
			end
		end
	end
end)

-- Everyone left the ward: reset the points.
workspace:GetAttributeChangedSignal("SurvivalRound"):Connect(function()
	if (workspace:GetAttribute("SurvivalRound") or 0) == 0 then
		for _, point in ipairs(points:GetChildren()) do point:SetAttribute("State", initialState()) end
	end
end)

---------------------------------------------------------------------------
-- Kestrel 2's door gunners
---------------------------------------------------------------------------
-- rounds per tick and reach by phase; damage goes through the Humanoid like the allies'
local GUN = {
	orbit   = { every = 0.45, reach = 150, ground = 210, dmg = 30, shots = 1, sides = { "R" } },
	inbound = { every = 0.25, reach = 150, ground = 150, dmg = 32, shots = 1, sides = { "R" } },
	gunrun  = { every = 0.10, reach = 120, ground = 95, dmg = 38, shots = 2, sides = { "R" } },
	descend = { every = 0.14, reach = 110, ground = 90, dmg = 36, shots = 2, sides = { "L", "R" } },
	landed  = { every = 0.16, reach = 95, ground = 85, dmg = 36, shots = 2, sides = { "L", "R" } },
	liftoff = { every = 0.16, reach = 110, ground = 90, dmg = 34, shots = 1, sides = { "L", "R" } },
	outbound = { every = 0.35, reach = 130, ground = 160, dmg = 30, shots = 1, sides = { "R" } },
}
local MUZZLE = { L = CFrame.new(-7.84, 7.04, -17.68), R = CFrame.new(7.84, 7.04, -17.68) }
local SHOT_SOUND = "rbxassetid://123510386263285"
local shotRemote = HG.Remotes:WaitForChild("AllyShot", 30)
local lzPoint = points:FindFirstChild("EvacLZ")

local function aimPoint(e)
	local head = e:FindFirstChild("Head")
	local root = e:FindFirstChild("HumanoidRootPart") or e.PrimaryPart
	return (head and head.Position) or (root and root.Position)
end

local losParams = RaycastParams.new()
losParams.FilterType = Enum.RaycastFilterType.Exclude

local function gunTick(cf, phase, spec)
	local enemies = workspace:FindFirstChild("Enemies")
	if not enemies then return end
	local lz = Routes.landed(lzSite).Position
	local ex = { enemies }
	for _, p in ipairs(Players:GetPlayers()) do if p.Character then table.insert(ex, p.Character) end end
	losParams.FilterDescendantsInstances = ex
	local fired = 0
	for _, side in ipairs(spec.sides) do
		local muzzle = (cf * MUZZLE[side]).Position
		local outward = (cf * MUZZLE[side]).Position - (cf * CFrame.new(0, 7, -17.68)).Position
		-- candidates: alive, near the LZ, in reach, on this door's side, clear line of fire
		local cands = {}
		for _, e in ipairs(enemies:GetChildren()) do
			local h = e:FindFirstChildOfClass("Humanoid")
			if h and h.Health > 0 and not e:GetAttribute("Spar") and not e:GetAttribute("Sparring") then
				local pos = aimPoint(e)
				if pos then
					local d = (pos - muzzle).Magnitude
					local g = Vector2.new(pos.X - lz.X, pos.Z - lz.Z).Magnitude
					if d < spec.reach and g < spec.ground and (pos - muzzle):Dot(outward) > 0 then
						-- clearing the pad: the closest to the LZ first; otherwise the closest to the gun
						table.insert(cands, { e, h, pos, (phase == "gunrun" or phase == "landed" or phase == "descend") and g or d })
					end
				end
			end
		end
		table.sort(cands, function(a, b) return a[4] < b[4] end)
		local shots = 0
		for _, c in ipairs(cands) do
			if shots >= spec.shots then break end
			local dir = c[3] - muzzle
			local block = workspace:Raycast(muzzle, dir * 0.98, losParams)
			if not block then
				shots += 1
				fired += 1
				c[2]:TakeDamage(spec.dmg)
				local to = c[3] + Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 0.8
				if shotRemote then
					for _, p in ipairs(Players:GetPlayers()) do
						local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
						if r and (r.Position - muzzle).Magnitude < 650 then
							shotRemote:FireClient(p, muzzle, to, SHOT_SOUND, true, "Kestrel" .. side)
						end
					end
				end
			end
		end
	end
	return fired
end

local hasKestrelLanded = lzSite ~= nil or typeof(workspace:GetAttribute("KestrelLanded")) == "CFrame"
if lzPoint and hasKestrelLanded then
	task.spawn(function()
		local acc = 0
		while true do
			acc += task.wait(0.05)
			if #Players:GetPlayers() > 0 then
				local cf, phase = Routes.kestrel(lzPoint, lzSite, now())
				local spec = GUN[phase]
				if spec and acc >= spec.every then
					acc = 0
					pcall(gunTick, cf, phase, spec)
				end
			end
		end
	end)
end

print("[ExtractionService] Active - " .. #points:GetChildren() .. " points, Kestrel door guns " .. tostring(lzPoint ~= nil and hasKestrelLanded))
