--!nocheck
-- VehicleDoor (LocalScript, StarterPlayerScripts, all places, Dec 26 2026): the door of everything you can sit in.
--   [F] gets in (Settings > CONTROLS > VEHICLES). [E] gets in too, and at a door it does nothing else: no picking up, no searching, no repairs.
--   What you look straight at keeps its own [E]; [F] gets you in all the same. With your hands full there is no door, so [E] loads and repairs.
--   [X] gets out (VehicleClient, the lobby's trucks here; the pilot of a helicopter holds it). Space does not throw you out any more.
--   _G.VEHICLE_DOOR = the prompt of the door you stand at      _G.DOOR_KEY = true while [F] belongs to the door (one of them near: it is the parry)
local Players, RunService, UIS = game:GetService("Players"), game:GetService("RunService"), game:GetService("UserInputService")
local PPS, CAS = game:GetService("ProximityPromptService"), game:GetService("ContextActionService")
local Modules = game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules")
local Keybinds = require(Modules:WaitForChild("Keybinds"))
local LOBBY = require(Modules:WaitForChild("PlaceConfig")).isLobby()
local player = Players.LocalPlayer

local DOOR = { VehiclePrompt = true, TruckPrompt = true }
local YIELD = { "pick up", "take", "grab", "search", "loot", "scaveng", "repair", "fix", "fuel", "harvest", "roll it", "lift" } -- these wait at a door
local doors, shown, muted = {}, {}, {}
local door, held, force = nil, nil, 0

local function bind(p) local k = Keybinds.key("VehicleEnter") if k and p.KeyboardKeyCode ~= k then p.KeyboardKeyCode = k end end
local function add(d) if d:IsA("ProximityPrompt") and DOOR[d.Name] then doors[d] = true bind(d) end end
workspace.DescendantAdded:Connect(add)
workspace.DescendantRemoving:Connect(function(d) if doors[d] then doors[d] = nil end end)
for _, d in ipairs(workspace:GetDescendants()) do add(d) end
Keybinds.Changed:Connect(function() for p in pairs(doors) do bind(p) end end)
PPS.PromptShown:Connect(function(p) shown[p] = true end)
PPS.PromptHidden:Connect(function(p) shown[p] = nil end)

local function placeOf(p)
	local a = p.Parent
	if not a then return nil end
	if a:IsA("Attachment") then return a.WorldPosition elseif a:IsA("BasePart") then return a.Position elseif a:IsA("Model") then return a:GetPivot().Position end
	return nil
end
local function lookedAt(p, deg)
	local at, cam = placeOf(p), workspace.CurrentCamera.CFrame
	if not at or (at - cam.Position).Magnitude < 0.1 then return false end
	return (at - cam.Position).Unit:Dot(cam.LookVector) > math.cos(math.rad(deg))
end
local function yields(p)
	local s = string.lower(p.ActionText)
	for _, w in ipairs(YIELD) do if s:find(w, 1, true) then return true end end
	return false
end
local function body()
	local c = player.Character
	local h, r = c and c:FindFirstChildOfClass("Humanoid"), c and c:FindFirstChild("HumanoidRootPart")
	return c, h, r
end
local function busy() return _G.MENU_OPEN == true or _G.INVENTORY_OPEN == true or _G.OVERLAY_OPEN == true or _G.FIELD_MENU_OPEN == true or _G.HUB_OPEN == true or _G.IS_ADS == true end
local function rideOf(h) -- the seat, when it is one of a vehicle
	local s = h and h.SeatPart
	if not s then return nil end
	local v = workspace:FindFirstChild("Vehicles")
	if v and s:IsDescendantOf(v) then return s end
	local l = LOBBY and workspace:FindFirstChild("Lobby")
	local q = l and l:FindFirstChild("QueuePads")
	return q and s:IsDescendantOf(q) and s or nil
end

local function find()
	local c, h, r = body()
	if not r or h.Health <= 0 or h.SeatPart or c:GetAttribute("Downed") == true or busy() then return nil end
	local best, bd
	for p in pairs(doors) do
		if p.Enabled then
			local at = placeOf(p)
			local d = at and (at - r.Position).Magnitude
			if d and d <= p.MaxActivationDistance and (not bd or d < bd) then best, bd = p, d end
		end
	end
	return best
end
local function step()
	door = find()
	local now = os.clock()
	if door and not shown[door] then
		for p in pairs(shown) do
			if p.Parent and not doors[p] and p.Enabled and (now < force or (yields(p) and not lookedAt(p, 11))) then
				muted[p], shown[p] = true, nil
				p.Enabled = false
			end
		end
	end
	for p in pairs(muted) do
		if not p.Parent then muted[p] = nil
		elseif not door or (now >= force and (lookedAt(p, 8) or not yields(p))) then muted[p] = nil p.Enabled = true end
	end
	_G.VEHICLE_DOOR = door
end

-- Space: the handbrake and the lever have their own use for it, everybody else just stays seated
local sunk = false
local function sink() return Enum.ContextActionResult.Sink end
local function space(on)
	if on == sunk then return end
	sunk = on
	if not on then CAS:UnbindAction("TLN_SeatSpace")
	elseif LOBBY then CAS:BindActionAtPriority("TLN_SeatSpace", sink, false, 2900, Enum.KeyCode.Space)
	else CAS:BindActionAtPriority("TLN_SeatSpace", sink, false, 2900, Enum.KeyCode.Space, Enum.KeyCode.ButtonA) end
end

local function begin(p, i)
	if held then held.p:InputHoldEnd() end
	held = { p = p, key = i.KeyCode }
	p:InputHoldBegin()
end
UIS.InputBegan:Connect(function(i, gp)
	if gp or Keybinds.capturing then return end
	if door and not busy() then
		if Keybinds.is(i, "VehicleEnter") then
			if shown[door] then return end -- the prompt hears its own key
			force = os.clock() + 0.6
			step()
			local p, t0 = door, os.clock()
			while p and not shown[p] and os.clock() - t0 < 0.4 do task.wait() end
			if p and shown[p] and UIS:IsKeyDown(i.KeyCode) then force = os.clock() + 0.6 begin(p, i) end
			return
		elseif Keybinds.is(i, "Interact") and shown[door] and door.KeyboardKeyCode ~= i.KeyCode and _G.KICK_TARGET_MODEL == nil then
			begin(door, i)
			return
		end
	end
	if LOBBY and Keybinds.is(i, "VehicleLeave") and player:GetAttribute("QueuePad") == nil then -- with a pad, the panel's own [X] does it
		local _, h = body()
		if rideOf(h) then _G.SEAT_LEFT = os.clock() h.Sit = false end
	end
end)
UIS.InputEnded:Connect(function(i)
	if held and i.KeyCode == held.key then held.p:InputHoldEnd() held = nil end
end)

local acc, slow = 0, 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 0.06 then return end
	slow += acc
	acc = 0
	step()
	if slow < 0.2 then return end
	slow = 0
	local _, h, r = body()
	local s = rideOf(h)
	space(s ~= nil and (LOBBY or (s.Name ~= "DriveSeat" and s.Name ~= "Pilot")))
	local near = false
	if door and r then
		local en = workspace:FindFirstChild("Enemies")
		for _, e in ipairs(en and en:GetChildren() or {}) do
			local q = e:FindFirstChild("HumanoidRootPart")
			if q and (q.Position - r.Position).Magnitude < 16 then near = true break end
		end
	end
	_G.DOOR_KEY = door ~= nil and not near or nil
end)
