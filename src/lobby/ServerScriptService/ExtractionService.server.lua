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
-- Point attributes (read by the ExtractionHud client):
--   State = "Ready" | "Calling" | "Cooldown",  EndsAt / ReadyAt = server time

-- Match places only (PlaceConfig): the lobby has no ward to run this in.
if not require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("PlaceConfig")).isMatch() then return end

local Players       = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local hooks  = ServerStorage:WaitForChild("GameHooks")
local points = workspace:WaitForChild("ExtractionPoints")
local extractionState = game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Remotes"):WaitForChild("ExtractionState")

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
	local ok = hooks.ReturnToLobby:Invoke(p, "extract")
	if ok then
		hooks.PlayerExtracted:Fire(p)
		extractionState:FireClient(p, { extracted = true, point = point:GetAttribute("Label") })
		print(("[ExtractionService] %s extracted at %s"):format(p.Name, point.Name))
	end
end

local function call(point, caller)
	if point:GetAttribute("State") ~= "Ready" or not standing(caller) then return end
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

task.spawn(function()
	while true do
		task.wait(0.25)
		for _, point in ipairs(points:GetChildren()) do
			local state = point:GetAttribute("State")
			local prompt = point:FindFirstChild("CallPrompt", true)
			if prompt then prompt.Enabled = (state == "Ready") end
			if state == "Calling" and now() >= (point:GetAttribute("EndsAt") or 0) then
				local n = 0
				for _, p in ipairs(Players:GetPlayers()) do
					if standing(p) and inside(p, point) then extract(p, point); n += 1 end
				end
				print(("[ExtractionService] %s: %d extracted"):format(point.Name, n))
				point:SetAttribute("DepartedAt", now()) -- vehicle leaves (ExtractionVehicles)
				point:SetAttribute("State", "Cooldown")
				point:SetAttribute("ReadyAt", now() + COOLDOWN)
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

print("[ExtractionService] Active - " .. #points:GetChildren() .. " points")
