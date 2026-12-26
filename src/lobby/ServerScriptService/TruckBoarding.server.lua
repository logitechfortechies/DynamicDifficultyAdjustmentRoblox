--!nocheck
-- TruckBoarding (server, lobby, Dec 24 2026): walk up to a truck, press E, climb in. That is how a squad forms now: whoever
-- sits in the truck is in (QueueService asks for the seat), X or Jump gets you out. The way in and the way out are the
-- Highway's own animation (VehicleBoarding draws them on every client; this only says who, where from and which seat).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local HG = RS:WaitForChild("HorrorGame")
if not require(HG:WaitForChild("Modules"):WaitForChild("PlaceConfig")).isLobby() then return end
local remote = HG:WaitForChild("Remotes"):FindFirstChild("VehicleBoard")
if not remote then
	remote = Instance.new("RemoteEvent")
	remote.Name = "VehicleBoard"
	remote.Parent = HG.Remotes
end
local pads = workspace:WaitForChild("Lobby"):WaitForChild("QueuePads")
local MAX = 4
local BOARD_TIME, LEAVE_TIME = 1.15, 0.85
local PROMPTS = { -- right = +X, front = -Z
	{ name = "Left", text = "Get in", pos = Vector3.new(-5.3, 4.4, 0.6), seats = { "Passenger", "RearL", "DriveSeat", "RearR" } },
	{ name = "Right", text = "Get in", pos = Vector3.new(5.3, 4.4, 0.6), seats = { "DriveSeat", "RearR", "Passenger", "RearL" } },
	{ name = "Back", text = "Get in the back", pos = Vector3.new(0, 4.2, 10.8), seats = { "BenchL1", "BenchR1", "BenchL2", "BenchR2" } },
}
local function now() return workspace:GetServerTimeNow() end
local from, last = {}, {} -- humanoid -> where it stood; seat -> who sat there

local function riders(m)
	local n = 0
	for _, s in ipairs(m.Seats:GetChildren()) do if s:IsA("Seat") and s.Occupant then n += 1 end end
	return n
end
local function ground(cf, char)
	local rp = RaycastParams.new()
	rp.FilterDescendantsInstances = { char, pads }
	local h = workspace:Raycast(cf.Position + Vector3.new(0, 4, 0), Vector3.new(0, -14, 0), rp)
	return h and h.Position.Y or cf.Position.Y - 3
end
local function sit(player, m, seats, root)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	root = root or (char and char:FindFirstChild("HumanoidRootPart") and char.HumanoidRootPart.CFrame)
	if not hum or hum.Health <= 0 or hum.SeatPart or not root then return false end
	if player:GetAttribute("Mode") ~= "Lobby" or player:GetAttribute("Boarded") then return false end
	local pad = m.Parent.Parent
	if pad:GetAttribute("State") == "Departing" or riders(m) >= MAX then return false end
	for _, n in ipairs(seats) do
		local seat = m.Seats:FindFirstChild(n)
		if seat and not seat.Occupant then
			from[hum] = m:GetPivot():ToObjectSpace(root)
			seat:Sit(hum)
			return true
		end
	end
	return false
end

local function wire(m)
	local seats, chassis = m:WaitForChild("Seats", 10), m:WaitForChild("Chassis", 10)
	if not seats or not chassis then return end
	for _, p in ipairs(PROMPTS) do
		local at = Instance.new("Attachment")
		at.Name = "Prompt_" .. p.name
		at.CFrame = chassis.CFrame:ToObjectSpace(m:GetPivot() * CFrame.new(p.pos))
		at.Parent = chassis
		local pr = Instance.new("ProximityPrompt")
		pr.Name, pr.ActionText, pr.ObjectText = "TruckPrompt", p.text, "TRUCK " .. tostring(m.Parent.Parent:GetAttribute("Truck") or "")
		pr.HoldDuration, pr.MaxActivationDistance, pr.RequiresLineOfSight, pr.KeyboardKeyCode = 0.15, 8, false, Enum.KeyCode.E
		pr.Exclusivity = Enum.ProximityPromptExclusivity.OneGlobally
		pr.Parent = at
		pr.Triggered:Connect(function(player) sit(player, m, p.seats) end)
	end
	for _, seat in ipairs(seats:GetChildren()) do
		if not seat:IsA("Seat") then continue end
		seat.CanTouch = false
		seat:GetPropertyChangedSignal("Occupant"):Connect(function()
			local hum = seat.Occupant
			local door = seat:GetAttribute("Door")
			if door then m:SetAttribute("Door_" .. door, now()) end
			if hum then
				local char = hum.Parent
				local r = char:FindFirstChild("HumanoidRootPart")
				if not r then return end
				local w = seat:FindFirstChild("SeatWeld")
				local off = w and w:IsA("Weld") and w.C0 * w.C1:Inverse() or seat.CFrame:ToObjectSpace(r.CFrame)
				last[seat] = { hum = hum, off = off }
				char:SetAttribute("InVehicle", true)
				if from[hum] then remote:FireAllClients(char, m, seat.Name, "in", from[hum], off, now()) end
				from[hum] = nil
			elseif last[seat] then
				local was = last[seat]
				last[seat] = nil
				local char = was.hum.Parent
				if not char or not char.Parent then return end
				char:SetAttribute("InVehicle", nil)
				local r = char:FindFirstChild("HumanoidRootPart")
				if not r or was.hum.Health <= 0 or not m.Parent then return end
				task.defer(function()
					if not r.Parent or (was.hum.SeatPart and was.hum.SeatPart ~= seat) then return end
					local w = seat:FindFirstChild("SeatWeld")
					if w then w:Destroy() end
					local p = m:GetPivot():PointToObjectSpace(seat.Position)
					local cf
					if seat.Name:find("Bench") then cf = m:GetPivot() * CFrame.new(math.sign(p.X) * 1.4, 3, 13.6) * CFrame.Angles(0, math.pi, 0)
					else cf = m:GetPivot() * CFrame.new(math.sign(p.X) * 7.6, 3, p.Z + 0.6) * CFrame.Angles(0, p.X > 0 and -math.pi / 2 or math.pi / 2, 0) end
					cf = CFrame.new(cf.X, ground(cf, char) + 3, cf.Z) * cf.Rotation
					char:PivotTo(cf)
					r.Anchored = true -- held where they will stand while the way out is drawn
					remote:FireAllClients(char, m, seat.Name, "out", m:GetPivot():ToObjectSpace(r.CFrame), was.off, now())
					task.delay(LEAVE_TIME - 0.1, function() if r.Parent then r.Anchored = false end end)
				end)
			end
		end)
	end
end

local wired = setmetatable({}, { __mode = "k" })
local function pad(p)
	if not p:GetAttribute("Truck") then return end
	local list = p:WaitForChild("Vehicles", 10)
	for _, m in ipairs(list and list:GetChildren() or {}) do if m:IsA("Model") and not wired[m] then wired[m] = true task.spawn(wire, m) end end
end
for _, p in ipairs(pads:GetChildren()) do pad(p) end
pads.ChildAdded:Connect(function(p) task.defer(pad, p) end)

-- DEPLOY from the menu: you are put behind the truck and climb in like everyone else
_G.TLN_BoardTruck = function(player, padModel)
	local list = padModel:FindFirstChild("Vehicles")
	local m = list and list:FindFirstChildWhichIsA("Model")
	local char = player.Character
	if not m or not char then return false end
	local h = char:FindFirstChildOfClass("Humanoid")
	if not h or h.SeatPart then return false end -- already sitting somewhere
	local cf = m:GetPivot() * CFrame.new(0, 3, 15)
	cf = CFrame.new(cf.X, ground(cf, char) + 3, cf.Z) * cf.Rotation
	char:PivotTo(cf)
	task.wait(0.35)
	return sit(player, m, PROMPTS[3].seats, cf) or sit(player, m, PROMPTS[1].seats, cf)
end
_G.TLN_LeaveTruck = function(player)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum and hum.SeatPart then hum.Sit = false return true end
	return false
end
Players.PlayerRemoving:Connect(function(p)
	local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	if hum then from[hum] = nil end
end)
print("[TruckBoarding] Active")
