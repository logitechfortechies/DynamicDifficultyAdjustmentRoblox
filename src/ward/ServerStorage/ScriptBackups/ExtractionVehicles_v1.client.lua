-- ExtractionVehicles (client)
-- Animates the extraction vehicles locally from the point attributes that
-- ExtractionService sets (State, CalledAt, EndsAt, DepartedAt), so motion is
-- smooth on every client and stays in sync through server time.
--   Helicopter: orbits the LZ -> called: comes in and lands as the timer ends
--               -> extraction: lifts off and climbs back to its orbit.
--   Truck:      parked -> called: engine + headlights -> extraction: drives
--               off east, back in position when the point is Ready again.
--   Tank:       turret slowly sweeps the approach.

-- Match places only (PlaceConfig): the lobby has no ward to run this in.
if not require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("PlaceConfig")).isMatch() then return end

local RunService = game:GetService("RunService")

local sites = workspace:WaitForChild("ExtractionSites", 30)
local points = workspace:WaitForChild("ExtractionPoints", 30)
if not sites or not points then return end

local function now() return workspace:GetServerTimeNow() end
local function smooth(a) a = math.clamp(a, 0, 1); return a * a * (3 - 2 * a) end

---------------------------------------------------------------------------
-- Helicopter
---------------------------------------------------------------------------
local heli = sites:WaitForChild("EvacLZ", 10) and sites.EvacLZ:FindFirstChild("Helicopter")
local lzPoint = points:WaitForChild("EvacLZ", 10)
local heliState
if heli and lzPoint then
	local landed = heli:GetPivot()
	local rotor, tail = heli:FindFirstChild("MainRotor"), heli:FindFirstChild("TailRotor")
	local rotorRel = rotor and landed:ToObjectSpace(rotor:GetPivot())
	local tailRel = tail and landed:ToObjectSpace(tail:GetPivot())
	local lzc = landed.Position
	local ORBIT_R, ORBIT_H, ORBIT_W = 150, 105, 0.11
	local hover = CFrame.new(lzc + Vector3.new(0, 42, 0)) * landed.Rotation

	local function orbit(t)
		local a = t * ORBIT_W
		local pos = lzc + Vector3.new(math.cos(a) * ORBIT_R, ORBIT_H, math.sin(a) * ORBIT_R)
		local tangent = Vector3.new(-math.sin(a), 0, math.cos(a))
		return CFrame.lookAt(pos, pos + tangent) * CFrame.Angles(math.rad(-6), 0, math.rad(14)) -- nose down, banked into the turn
	end

	local spin = 0
	heliState = function(dt)
		local t = now()
		local state = lzPoint:GetAttribute("State")
		local calledAt = lzPoint:GetAttribute("CalledAt") or 0
		local endsAt = lzPoint:GetAttribute("EndsAt") or 0
		local departed = lzPoint:GetAttribute("DepartedAt") or -math.huge
		local cf
		if state == "Calling" then
			local total = math.max(endsAt - calledAt, 20)
			local e = t - calledAt
			local approachEnd, landEnd = total - 18, total - 5
			if e < approachEnd then
				local a = smooth(e / approachEnd)
				cf = orbit(calledAt):Lerp(hover, a)
			elseif e < landEnd then
				cf = hover:Lerp(landed, smooth((e - approachEnd) / (landEnd - approachEnd)))
			else
				cf = landed
			end
		elseif t - departed < 18 then
			local d = t - departed
			if d < 4 then
				cf = landed:Lerp(hover, smooth(d / 4)) * CFrame.Angles(math.rad(-8) * smooth(d / 4), 0, 0)
			else
				cf = hover:Lerp(orbit(t), smooth((d - 4) / 14))
			end
		else
			cf = orbit(t)
		end
		heli:PivotTo(cf)
		spin = (spin + dt * 28) % (math.pi * 2)
		if rotor then rotor:PivotTo(cf * rotorRel * CFrame.Angles(0, spin, 0)) end
		if tail then tail:PivotTo(cf * tailRel * CFrame.Angles(spin * 1.6, 0, 0)) end
	end
end

---------------------------------------------------------------------------
-- Truck
---------------------------------------------------------------------------
local cp = sites:WaitForChild("ConvoyCheckpoint", 10)
local truck = cp and cp:FindFirstChild("Truck")
local cvPoint = points:WaitForChild("Convoy", 10)
local truckState
if truck and cvPoint then
	local parked = truck:GetPivot()
	local hidden = parked - Vector3.new(0, 600, 0)
	local beams, smoke = {}, nil
	for _, d in ipairs(truck:GetDescendants()) do
		if d:IsA("SpotLight") and d.Name == "Beam" then table.insert(beams, d) end
		if d:IsA("Smoke") then smoke = d end
	end
	local lastRunning
	truckState = function()
		local t = now()
		local state = cvPoint:GetAttribute("State")
		local departed = cvPoint:GetAttribute("DepartedAt") or -math.huge
		local cf, running = parked, false
		if state == "Calling" then
			running = true
		elseif state == "Cooldown" then
			local d = t - departed
			if d < 14 then
				running = true
				local dist = d < 4 and 1.5 * d * d or 24 + 12 * (d - 4) -- pulls away, then cruises
				cf = parked * CFrame.new(0, 0, -dist)
			else
				cf = hidden
			end
		end
		truck:PivotTo(cf)
		if running ~= lastRunning then
			lastRunning = running
			for _, b in ipairs(beams) do b.Enabled = running end
			if smoke then smoke.Enabled = running end
		end
	end
end

---------------------------------------------------------------------------
-- Tank turret sweep
---------------------------------------------------------------------------
local tankModel = cp and cp:FindFirstChild("Tank")
local turret = tankModel and tankModel:FindFirstChild("Turret")
local turretBase = turret and turret:GetPivot()

RunService.Heartbeat:Connect(function(dt)
	if heliState then heliState(dt) end
	if truckState then truckState() end
	if turret then
		local p = turretBase.Position -- yaw about world-up through the turret ring
		turret:PivotTo(CFrame.new(p) * CFrame.Angles(0, math.sin(now() * 0.12) * 0.7, 0) * CFrame.new(-p) * turretBase)
	end
end)
