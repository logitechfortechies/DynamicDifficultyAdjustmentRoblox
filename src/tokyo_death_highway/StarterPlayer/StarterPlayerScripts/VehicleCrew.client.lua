--!nocheck
-- VehicleCrew (StarterPlayerScripts, Dec 26 2026): what everybody inside a vehicle with a crew sees and can ask for. After the way Cold War and
-- Multicrew Tank Combat do it: one card in the lower right corner with the gun and its rounds, who sits where, a view from above with the turret
-- and what is broken, and how the hull is doing. The lower left corner stays with your own body (BodyHud).
--   [Q] next gun   [1] [2] kind of round   [RMB] sight   [T] measure the distance / the commander: point at something
-- (Dec 26) the same card for everything that drives and flies: trucks (gear, handbrake, horn) and helicopters (height, fuel) too.
--   [C] next free seat   [F] hatch   [G] smoke   [T] APS   [R] repair (hold)   [L] who may get in   [X] get out
local RS = game:GetService("ReplicatedStorage")
local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
if not require(Modules:WaitForChild("PlaceConfig")).isMatch() then return end
local Players, RunService, UIS, Debris, TweenService = game:GetService("Players"), game:GetService("RunService"), game:GetService("UserInputService"), game:GetService("Debris"), game:GetService("TweenService")
local VData = require(Modules:WaitForChild("VehicleData"))
local Guns = require(Modules:WaitForChild("MountedGunData"))
local Drive = require(Modules:WaitForChild("VehicleDrive"))
local Steel = require(Modules:WaitForChild("ArmourData"))
local H = require(Modules:WaitForChild("HudLayout"))
local MK = require(Modules:WaitForChild("MenuKit"))
local Keybinds = require(Modules:WaitForChild("Keybinds"))
local KeyCapUI = require(Modules:WaitForChild("KeyCapUI"))
local C, W = H.C, Enum.FontWeight
local player = Players.LocalPlayer
local folder = workspace:WaitForChild("Vehicles", 60)
if not folder then return end
local Remotes = HG:WaitForChild("Remotes")
local input, gunRemote, fxRemote = Remotes:WaitForChild("VehicleInput", 60), Remotes:WaitForChild("MountedGun", 60), Remotes:WaitForChild("MountedGunFx", 60)
if not input or not gunRemote or not fxRemote then return end
local function now() return workspace:GetServerTimeNow() end
local KMH = 1.15

local function new(cls, p) local x = Instance.new(cls) for k, v in pairs(p) do if k ~= "Parent" then x[k] = v end end x.Parent = p.Parent return x end
local function text(parent, t, size, col, x, y, w, h, align, weight)
	return new("TextLabel", { BackgroundTransparency = 1, Text = t, TextSize = size, TextColor3 = col, FontFace = H.oswald(weight or W.Medium), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
		TextXAlignment = align or Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd, Parent = parent })
end

local function mine()
	local ch = player.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	local m = seat and seat.Parent and seat.Parent.Parent
	if not m or m.Parent ~= folder or m:GetAttribute("Wreck") then return nil end
	local d = VData.any(m)
	if not d then return nil end
	return m, seat, d
end

---------------------------------------------------------------------------- the card
local ART = VData.TOP -- pictures from above: { image, cell, [vehicle] = { hull = {x, y}, turret = {x, y}, pivot = {x, z} } }
local WIDTH = 316
local root, gunBox, crewBox, ui = nil, nil, nil, {}
local shownFor, keysUntil = nil, 0
local function clear() if root then root:Destroy() end root, ui, shownFor = nil, {}, nil end

local function box(h, order)
	local f = new("Frame", { BackgroundColor3 = C.PANEL, BackgroundTransparency = H.PANEL_T, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, h), LayoutOrder = order, Parent = root })
	new("UIStroke", { Color = C.LINE, Transparency = H.STROKE_T, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = f })
	return f
end
local function bar(parent, x, y, w, h)
	local b = new("Frame", { BackgroundColor3 = C.FAINT, BorderSizePixel = 0, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), Parent = parent })
	return new("Frame", { BackgroundColor3 = C.SOFT, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), Parent = b })
end
local function key(parent, k, label, order)
	local row = KeyCapUI.hint(parent, k, label, 17)
	row.LayoutOrder = order
	return row
end

local function build(m, seat, d)
	clear()
	shownFor = m
	keysUntil = os.clock() + 14
	root = new("Frame", { Name = "VehicleCrew", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -H.MARGIN, 1, -H.MARGIN - 16), Size = UDim2.fromOffset(WIDTH, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = H.canvas() })
	new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8), HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Bottom, Parent = root })
	-- what is wrong with it, in one red line
	ui.warn = text(root, "", 20, C.RED, 0, 0, WIDTH, 26, Enum.TextXAlignment.Right, W.Bold)
	ui.warn.LayoutOrder, ui.warn.Visible = 1, false
	new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.45, Parent = ui.warn })
	-- the gun
	gunBox = box(84, 2)
	gunBox.Visible = false
	new("Frame", { BackgroundColor3 = C.ACCENT, BorderSizePixel = 0, Size = UDim2.fromOffset(3, 15), Position = UDim2.fromOffset(12, 11), Parent = gunBox })
	ui.gun = text(gunBox, "", 17, C.BONE, 23, 8, 200, 20, nil, W.Bold)
	ui.swap = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 8), Size = UDim2.fromOffset(10, 20), AutomaticSize = Enum.AutomaticSize.X, Parent = gunBox })
	key(ui.swap, Keybinds.keyName("WeaponCycle"), "Next gun", 1)
	ui.loads = {}
	for i = 1, 2 do
		local f = new("Frame", { BackgroundColor3 = C.INK, BackgroundTransparency = 0.45, BorderSizePixel = 0, Position = UDim2.fromOffset(12 + (i - 1) * 100, 34), Size = UDim2.fromOffset(94, 26), Parent = gunBox })
		local st = new("UIStroke", { Color = C.LINE, Transparency = 0.8, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = f })
		local n = text(f, tostring(i), 12, C.DIM, 7, 0, 10, 26)
		local a = text(f, "", 16, C.SOFT, 21, 0, 30, 26, nil, W.Bold)
		local q = text(f, "", 16, C.SOFT, 44, 0, 43, 26, Enum.TextXAlignment.Right)
		ui.loads[i] = { f = f, st = st, n = n, a = a, q = q }
	end
	ui.state = text(gunBox, "", 14, C.SOFT, 212, 34, 92, 26, Enum.TextXAlignment.Right)
	ui.heat = bar(gunBox, 12, 69, WIDTH - 24, 4)
	-- the crew
	local rows = {}
	for _, e in ipairs(d.seats) do if e[2] ~= "ride" then rows[#rows + 1] = e[1] end end
	local rides = {}
	for _, e in ipairs(d.seats) do if e[2] == "ride" then rides[#rides + 1] = e[1] end end
	local plated = Steel.PLATES[m:GetAttribute("Vehicle") or m.Name] ~= nil
	crewBox = box(d.air and 166 or plated and 168 or 142, 3)
	new("Frame", { BackgroundColor3 = C.ACCENT, BorderSizePixel = 0, Size = UDim2.fromOffset(3, 15), Position = UDim2.fromOffset(12, 11), Parent = crewBox })
	text(crewBox, d.name:upper(), 17, C.BONE, 23, 8, 130, 20, nil, W.Bold)
	ui.lock = text(crewBox, "", 13, C.SOFT, 110, 8, 92, 20, Enum.TextXAlignment.Right)
	ui.rows = {}
	for i, n in ipairs(rows) do
		local y = 32 + (i - 1) * 20
		ui.rows[n] = { r = text(crewBox, VData.ROLE[n] or n, 14, C.DIM, 12, y, 84, 20), p = text(crewBox, "", 15, C.BONE, 94, y, 108, 20) }
	end
	ui.rides = rides
	ui.ride = { r = text(crewBox, rides[1] and rides[1]:find("Deck") and "ON DECK" or d.car and "SEATS" or "SOLDIERS", 14, C.DIM, 12, 32 + #rows * 20, 84, 20), p = text(crewBox, "", 15, C.SOFT, 94, 32 + #rows * 20, 108, 20) }
	ui.speed = text(crewBox, "", 15, C.SOFT, 12, 114, 110, 18, nil, W.Bold)
	ui.hp = text(crewBox, "", 13, C.SOFT, 110, 114, 92, 18, Enum.TextXAlignment.Right)
	ui.hpBar = bar(crewBox, 12, 133, 190, 4)
	if d.air then
		ui.fuel = text(crewBox, "", 13, C.SOFT, 12, 139, 90, 16)
		ui.alt = text(crewBox, "", 13, C.SOFT, 110, 139, 92, 16, Enum.TextXAlignment.Right)
		ui.fuelBar = bar(crewBox, 12, 157, 190, 4)
	end
	if plated then -- APS: how many missiles it can still stop. The kit: on which sides the tiles are whole
		new("Frame", { BackgroundColor3 = C.LINE, BackgroundTransparency = 0.85, BorderSizePixel = 0, Position = UDim2.fromOffset(12, 143), Size = UDim2.fromOffset(WIDTH - 24, 1), Parent = crewBox })
		local aps = Steel.guard(m) ~= nil -- only a few machines have one
		if aps then
			text(crewBox, "APS", 13, C.DIM, 12, 146, 30, 18)
			ui.aps = {}
			for i = 1, Steel.APS.charges do ui.aps[i] = new("Frame", { BackgroundColor3 = C.AMBER, BorderSizePixel = 0, Position = UDim2.fromOffset(42 + (i - 1) * 16, 151), Size = UDim2.fromOffset(12, 8), Parent = crewBox }) end
			ui.apsT = text(crewBox, "", 13, C.SOFT, 46 + Steel.APS.charges * 16, 146, 50, 18)
		end
		text(crewBox, "ARMOUR KIT", 13, C.DIM, aps and 136 or 12, 146, 76, 18)
		ui.kit = {}
		for i, k in ipairs(Steel.SECTORS) do ui.kit[k] = new("Frame", { BackgroundColor3 = C.SOFT, BorderSizePixel = 0, Position = UDim2.fromOffset((aps and 212 or 88) + (i - 1) * 15, 151), Size = UDim2.fromOffset(11, 8), Parent = crewBox }) end
	end
	-- from above
	local top = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(212, 5), Size = UDim2.fromOffset(98, d.air and 156 or 132), Parent = crewBox })
	local art = ART and ART[m.Name]
	local S = 186 * (art and art.zoom or 1) -- one picture is 13.5 m wide (helicopters: 21 m)
	local px = S / (art and art.span or 54) -- pixels for a stud
	if art then
		ui.hull = new("ImageLabel", { BackgroundTransparency = 1, Image = art.image or ART.image, ImageRectSize = Vector2.new(ART.cell, ART.cell), ImageRectOffset = Vector2.new(art.hull[1], art.hull[2]) * ART.cell, ImageColor3 = C.SOFT, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.53), Size = UDim2.fromOffset(S, S), Parent = top })
	end
	local function part(name, x, z, w, h)
		ui[name] = new("Frame", { BackgroundColor3 = C.RED, BackgroundTransparency = 1, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, x * px, 0.53, z * px), Size = UDim2.fromOffset(w, h), ZIndex = 3, Parent = top })
	end
	if d.air then
		part("Tail", 0, 29, 5 * px, 16 * px)
		part("Engine", 0, 1, 7 * px, 12 * px)
	elseif not d.car then
	part("TrackL", -d.half.X + 0.9, 0, 7, d.half.Z * 1.75 * px)
	part("TrackR", d.half.X - 0.9, 0, 7, d.half.Z * 1.75 * px)
	part("Engine", 0, d.half.Z * 0.66 * (d.engineFront and -1 or 1), d.half.X * 1.05 * px, d.half.Z * 0.42 * px)
	end
	if plated and art then -- the three of the hull, where they are
		local w, h = d.half.X * px + 4, d.half.Z * px + 4
		for k, e in pairs({ HF = { 0, -h, w * 1.3, 3 }, HL = { -w, 0, 3, h * 1.1 }, HR = { w, 0, 3, h * 1.1 } }) do
			ui.kit[k .. "2"] = new("Frame", { BackgroundColor3 = C.SOFT, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, e[1], 0.53, e[2]), Size = UDim2.fromOffset(e[3], e[4]), ZIndex = 3, Parent = top })
		end
	end
	if art and art.turret then
		ui.turret = new("ImageLabel", { BackgroundTransparency = 1, Image = art.image or ART.image, ImageRectSize = Vector2.new(ART.cell, ART.cell), ImageRectOffset = Vector2.new(art.turret[1], art.turret[2]) * ART.cell, ImageColor3 = C.BONE, AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, art.pivot[1] * px, 0.53, art.pivot[2] * px), Size = UDim2.fromOffset(S, S), ZIndex = 4, Parent = top })
	end
	-- the keys: there for a moment, then the corner is quiet
	ui.keys = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(WIDTH, 22), LayoutOrder = 4, Parent = root })
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 12), Parent = ui.keys })
	key(ui.keys, Keybinds.keyName("Crouch"), "Seat", 1)
	if d.lob and seat.Name ~= "Seat1" then key(ui.keys, "MouseButton2", "Aim from above", 0) end
	if d.air then
		if seat.Name == "Pilot" then key(ui.keys, "Space", "Up", 2) key(ui.keys, "LeftShift", "Down", 3) end
	elseif d.car then
		if seat.Name == "DriveSeat" then key(ui.keys, "Space", "Handbrake", 2) key(ui.keys, Keybinds.keyName("Melee"), "Horn", 3) key(ui.keys, Keybinds.keyName("Shove"), "Lights", 4) end
	else
		if VData.HATCH[seat.Name] then key(ui.keys, Keybinds.keyName("Parry"), "Hatch", 2) end
		if VData.isCrew(d, seat.Name) then
			if Steel.guard(m) then key(ui.keys, Keybinds.keyName("Melee"), "APS", 3) end
			key(ui.keys, Keybinds.keyName("Grab"), "Smoke", 4) key(ui.keys, Keybinds.keyName("Reload"), "Repair", 5)
		end
	end
	-- the way out stays there
	ui.leave = new("Frame", { Name = "Leave", BackgroundTransparency = 1, Size = UDim2.fromOffset(WIDTH, 28), LayoutOrder = 5, Parent = root })
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center, Parent = ui.leave })
	KeyCapUI.hint(ui.leave, Keybinds.keyName("VehicleLeave"), d.air and seat.Name == "Pilot" and "Get out (hold)" or "Get out", 24)
end

local seatWas
Keybinds.Changed:Connect(function() seatWas = nil end) -- drawn again with the new keys
local function name(hum)
	local p = hum and Players:GetPlayerFromCharacter(hum.Parent)
	return p and p.DisplayName or hum and (hum.Parent:GetAttribute("Callsign") or "Soldier") or nil
end
local PPS, promptsOff = game:GetService("ProximityPromptService"), false
local BROKE = { Tail = "TAIL ROTOR", Engine = "ENGINE", TrackL = "LEFT TRACK", TrackR = "RIGHT TRACK", Turret = "TURRET", Gun = "GUN" }
local function step()
	local m, seat, d = mine()
	_G.VEHICLE_CREW = m and seat.Name or nil
	local shut = m ~= nil and seat:GetAttribute("Closed") == true
	if shut ~= promptsOff then promptsOff = shut PPS.Enabled = not shut end -- nothing to pick up from behind steel
	if not m then if root then clear() end seatWas = nil return end
	if m ~= shownFor or seat ~= seatWas then build(m, seat, d) seatWas = seat end
	local seats = m:FindFirstChild("Seats")
	-- who sits where
	for n, r in pairs(ui.rows) do
		local s = seats and seats:FindFirstChild(n)
		local who = s and name(s.Occupant)
		r.p.Text = who or "-"
		r.p.TextColor3 = s == seat and C.AMBER or who and C.BONE or C.DIM
		r.r.TextColor3 = s == seat and C.AMBER or C.DIM
	end
	local k = 0
	for _, n in ipairs(ui.rides) do local s = seats and seats:FindFirstChild(n) if s and s.Occupant then k += 1 end end
	ui.ride.p.Text = ("%d / %d"):format(k, #ui.rides)
	ui.ride.r.TextColor3 = VData.isCrew(d, seat.Name) and C.DIM or C.AMBER
	ui.ride.r.Visible, ui.ride.p.Visible = #ui.rides > 0, #ui.rides > 0
	ui.lock.Visible = not d.air and not d.car
	ui.lock.Text = (seat.Name == "DriveSeat" and "[L]  " or "") .. (m:GetAttribute("Lock") or "EVERYONE")
	-- the hull
	local hp, max = m:GetAttribute("WarHP") or 0, m:GetAttribute("WarMaxHP") or 1
	local f = math.clamp(hp / max, 0, 1)
	ui.hp.Text = ("ARMOUR  %d%%"):format(math.ceil(f * 100))
	ui.hpBar.Size, ui.hpBar.BackgroundColor3 = UDim2.fromScale(f, 1), f < 0.3 and C.RED or C.SOFT
	if ui.aps then
		local n, on, at = m:GetAttribute("APS") or 0, m:GetAttribute("APSOn"), m:GetAttribute("APSNext")
		local t = now()
		local blink = on and (t * 4) % 1 < 0.5 -- awake
		for i, x in ipairs(ui.aps) do
			local full = i <= n and not at
			x.BackgroundColor3, x.BackgroundTransparency = on and i <= n and (blink and C.BONE or C.AMBER) or full and C.AMBER or C.RED, (full or on and i <= n) and 0 or 0.55
		end
		ui.apsT.Text = on and ("ON  %d"):format(math.max(0, math.ceil(on - t))) or at and ("%d s"):format(math.max(0, math.ceil(at - t))) or ""
		ui.apsT.TextColor3 = on and C.AMBER or C.SOFT
	end
	if ui.kit then
		for k, x in pairs(ui.kit) do local on = m:GetAttribute("Kit_" .. k:sub(1, 2)) == true x.BackgroundColor3, x.BackgroundTransparency = on and C.SOFT or C.RED, on and 0.1 or 0.55 end
	end
	local info = not d.air and Drive.info(m)
	local ch = m:FindFirstChild("Chassis")
	local vel = ch and ch.AssemblyLinearVelocity or Vector3.zero
	local v = d.air and Vector3.new(vel.X, 0, vel.Z).Magnitude or vel.Magnitude
	ui.speed.Text = ("%d KM/H"):format(math.floor(v * KMH + 0.5))
	if d.car and not m:GetAttribute("WarHP") then -- a truck nobody shoots at: its gear and its revs
		local mine_ = info and seat.Name == "DriveSeat"
		ui.hp.Text = not info and "" or Drive.dead(info) and "ENGINE OFF" or m:GetAttribute("Handbrake") and "HANDBRAKE" or mine_ and (info.gear == -1 and "REVERSE" or "GEAR " .. info.gear) or ""
		local q = mine_ and math.clamp((info.rpm - 500) / (info.tune.REDLINE - 500), 0, 1) or 0
		ui.hpBar.Size, ui.hpBar.BackgroundColor3 = UDim2.fromScale(q, 1), q > 0.88 and C.RED or C.SOFT
	end
	if d.air and ui.fuel then
		local fu = math.clamp((m:GetAttribute("Fuel") or 0) / math.max(1, m:GetAttribute("FuelMax") or 1), 0, 1)
		ui.fuel.Text, ui.fuel.TextColor3 = ("FUEL  %d%%"):format(math.ceil(fu * 100)), fu < 0.2 and C.RED or C.SOFT
		ui.fuelBar.Size, ui.fuelBar.BackgroundColor3 = UDim2.fromScale(fu, 1), fu < 0.2 and C.RED or C.SOFT
		ui.alt.Text = ("HEIGHT  %d m"):format(math.floor((m:GetAttribute("AGL") or 0) * 0.28 + 0.5))
	end
	-- what is broken
	local bad
	for n, label in pairs(BROKE) do
		local x = m:GetAttribute("Mod_" .. n) or 1
		if m:GetAttribute("Wheeled") and n:find("Track") then label = n == "TrackL" and "LEFT WHEELS" or "RIGHT WHEELS" end
		if ui[n] then ui[n].BackgroundTransparency = x >= 1 and 1 or x <= 0 and 0.25 or 0.62 ui[n].BackgroundColor3 = x <= 0 and C.RED or C.AMBER end
		if x <= 0 and (not bad or n:find("Track")) then bad = label .. (d.air and " HIT" or " BROKEN") end
	end
	if ui.turret then
		local x = math.min(m:GetAttribute("Mod_Turret") or 1, m:GetAttribute("Mod_Gun") or 1)
		ui.turret.ImageColor3 = x <= 0 and C.RED or x < 1 and C.AMBER or C.BONE
		local a = m:GetAttribute(d.car and "Aim_Roof" or "Aim_Main")
		ui.turret.Rotation = -(typeof(a) == "Vector2" and a.X or 0)
	end
	local at = m:GetAttribute("RepairAt")
	if at then ui.warn.Text, ui.warn.TextColor3 = ("REPAIRING  %.1f"):format(math.max(0, at - now())), C.AMBER
	elseif m:GetAttribute("Fire") then ui.warn.Text, ui.warn.TextColor3 = "FIRE!  STOP AND HOLD " .. Keybinds.keyName("Reload"), C.RED
	elseif bad and d.air then ui.warn.Text, ui.warn.TextColor3 = bad .. (m:GetAttribute("Mod_Engine") == 0 and "  ·  GLIDE DOWN, PULL UP LATE" or "  ·  LAND NOW"), C.RED
	elseif bad then ui.warn.Text, ui.warn.TextColor3 = bad .. "  ·  HOLD " .. Keybinds.keyName("Reload"), C.RED
	elseif d.air and _G.FLIGHT_WARN then ui.warn.Text, ui.warn.TextColor3 = _G.FLIGHT_WARN[1], _G.FLIGHT_WARN[2] and C.AMBER or C.RED
	elseif m:GetAttribute("Arming") then ui.warn.Text, ui.warn.TextColor3 = d.air and "FUEL AND ROUNDS COMING ABOARD" or "TAKING ON ROUNDS", C.AMBER
	else ui.warn.Text = "" end
	ui.warn.Visible = ui.warn.Text ~= ""
	ui.keys.Visible = os.clock() < keysUntil
	-- the gun in my hands (MountedGunClient knows it)
	local g = _G.MOUNTED_GUN
	local mt = g and g.mt
	gunBox.Visible = mt ~= nil and g.model == m
	if gunBox.Visible then
		local id = mt.guns[mt.pick or 1]
		local q = Guns[id]
		ui.gun.Text = q.label
		ui.swap.Visible = #mt.guns > 1
		local load = m:GetAttribute("Load_" .. mt.name) or 1
		local left = string.split(tostring(m:GetAttribute("Left_" .. mt.name) or ""), ",")
		for i, x in ipairs(ui.loads) do
			local a = q.ammo and q.ammo[i]
			local n = tonumber(left[i])
			x.f.Visible = a ~= nil or (i == 1 and n ~= nil)
			if x.f.Visible then
				local on = i == load or not a
				x.a.Text, x.q.Text = a and a.id or "", n and tostring(n) or ""
				x.n.Text = q.ammo and #q.ammo > 1 and tostring(i) or ""
				x.a.TextColor3, x.q.TextColor3 = on and C.BONE or C.DIM, n == 0 and C.RED or on and C.BONE or C.DIM
				x.st.Color, x.st.Transparency = on and C.ACCENT_HI or C.LINE, on and 0.1 or 0.85
			end
		end
		local none = tonumber(left[load]) == 0
		local ready = m:GetAttribute("Ready_" .. mt.name) or 0
		if q.mag then
			local wait_ = math.max(0, ready - now())
			ui.heat.Size, ui.heat.BackgroundColor3 = UDim2.fromScale(none and 0 or math.clamp(1 - wait_ / q.reload, 0, 1), 1), wait_ > 0 and C.SOFT or C.AMBER
			ui.state.Text, ui.state.TextColor3 = none and "EMPTY" or wait_ > 0 and ("LOADING %.1f"):format(wait_) or q.mag > 1 and ("READY  %d"):format(m:GetAttribute("Rounds_" .. mt.name) or q.mag) or "READY", none and C.RED or wait_ > 0 and C.SOFT or C.AMBER
			if q.kind == "lob" and wait_ <= 0 and not none then local l = m:GetAttribute("Lob_" .. mt.name) ui.state.Text, ui.state.TextColor3 = l == "READY" and ui.state.Text or l or "AIM", l == "READY" and C.AMBER or C.SOFT end
		else
			local heat, over = m:GetAttribute("Heat_" .. mt.name) or 0, m:GetAttribute("Overheat_" .. mt.name) == true
			ui.heat.Size, ui.heat.BackgroundColor3 = UDim2.fromScale(math.clamp(heat, 0, 1), 1), (over or heat > 0.8) and C.RED or C.AMBER
			ui.state.Text, ui.state.TextColor3 = none and "EMPTY" or over and "TOO HOT" or "READY", (none or over) and C.RED or C.AMBER
		end
	end
	-- my own weapon card would lie under this one
end
local acc = 0
RunService.RenderStepped:Connect(function(dt)
	acc += dt
	if acc < 1 / 30 then return end
	acc = 0
	step()
end)

---------------------------------------------------------------------------- keys
local function busy() return _G.INVENTORY_OPEN or _G.MENU_OPEN or _G.OVERLAY_OPEN or _G.CURSOR_UNLOCKED or _G.FIELD_MENU_OPEN or _G.VEHICLE_BOARDING end
local repairing = false
local function lookedAt() -- the enemy closest to the middle of the screen
	local cam = workspace.CurrentCamera
	local best, bd = nil, 0.995
	local function try(m, p)
		local to = p - cam.CFrame.Position
		if to.Magnitude > 700 then return end
		local k = to.Unit:Dot(cam.CFrame.LookVector)
		if k > bd then best, bd = m, k end
	end
	for _, v in ipairs(folder:GetChildren()) do if v ~= mine() and v:GetAttribute("WarHP") then try(v, v:GetPivot().Position + Vector3.new(0, 5, 0)) end end
	for _, n in ipairs({ "Enemies" }) do local f = workspace:FindFirstChild(n) for _, e in ipairs(f and f:GetChildren() or {}) do local r = e:FindFirstChild("HumanoidRootPart") if r then try(e, r.Position) end end end
	for _, p in ipairs(Players:GetPlayers()) do if p ~= player and p.Character and player:GetAttribute("WarSide") ~= nil and p:GetAttribute("WarSide") ~= player:GetAttribute("WarSide") then local r = p.Character:FindFirstChild("HumanoidRootPart") if r then try(p.Character, r.Position) end end end
	return best
end
UIS.InputBegan:Connect(function(i, gp)
	if gp or busy() then return end
	local m, seat, d = mine()
	if not m then return end
	local g = _G.MOUNTED_GUN
	local mt = g and g.mt
	if Keybinds.is(i, "Crouch") then input:FireServer("seat") MK.sound(MK.SND.click, 0.25)
	elseif not d.air and not d.car and Keybinds.is(i, "Parry") then input:FireServer("hatch")
	elseif not d.air and not d.car and Keybinds.is(i, "Grab") then input:FireServer("smoke")
	elseif not d.air and not d.car and Keybinds.is(i, "Melee") and Steel.guard(m) and VData.isCrew(d, seat.Name) then
		if not m:GetAttribute("APSOn") and not m:GetAttribute("APSNext") then input:FireServer("aps") end
		MK.sound(MK.SND.click, 0.3)
	elseif not d.air and not d.car and Keybinds.is(i, "Reload") then repairing = true input:FireServer("repair", true)
	elseif not d.air and not d.car and i.KeyCode == Enum.KeyCode.L then input:FireServer("lock") MK.sound(MK.SND.click, 0.25)
	elseif Keybinds.is(i, "WeaponCycle") and mt and #mt.guns > 1 then
		local n = (mt.pick or 1) % #mt.guns + 1
		if _G.TLN_GunSafe then _G.TLN_GunSafe() end
		gunRemote:FireServer(m, mt.name, "pick", n)
		m:SetAttribute("Pick_" .. mt.name, n) -- at once here; the server says the same a moment later
		MK.sound(MK.SND.click, 0.25)
	elseif Keybinds.is(i, "HeatAction") then
		if seat.Name == "Commander" then
			local x = lookedAt()
			if x then input:FireServer("spot", x) end
		elseif mt and _G.TLN_GunRange then _G.TLN_GunRange() end
	else
		local n = ({ [Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2 })[i.KeyCode]
		local q = n and mt and Guns[mt.guns[mt.pick or 1]]
		if q and q.ammo and q.ammo[n] and n ~= (m:GetAttribute("Load_" .. mt.name) or 1) then
			if _G.TLN_GunSafe then _G.TLN_GunSafe() end
			gunRemote:FireServer(m, mt.name, "load", n)
			MK.sound(MK.SND.click, 0.25)
		end
	end
end)
UIS.InputEnded:Connect(function(i)
	if repairing and Keybinds.is(i, "Reload") then repairing = false input:FireServer("repair", false) end
end)

---------------------------------------------------------------------------- smoke, and what the commander points at
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local function screen(d)
	for k, pos in ipairs(d.smoke) do
		task.delay(k * 0.05, function()
			local p = new("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Transparency = 1, Size = Vector3.new(5, 1, 5), Position = pos + Vector3.new(0, 1.5, 0), Parent = workspace.CurrentCamera })
			local e = new("ParticleEmitter", { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(188, 188, 184), Color3.fromRGB(160, 160, 158)), LightInfluence = 1, Rate = 11, Lifetime = NumberRange.new(5, 8), Speed = NumberRange.new(2, 6), SpreadAngle = Vector2.new(70, 70),
				Drag = 1.2, Acceleration = Vector3.new(0.8, 0.5, 0.3), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-12, 12), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 5), NumberSequenceKeypoint.new(0.35, 17), NumberSequenceKeypoint.new(1, 23) }),
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(0.12, 0.12), NumberSequenceKeypoint.new(0.7, 0.3), NumberSequenceKeypoint.new(1, 1) }), Parent = p })
			e:Emit(9)
			if k == 4 then
				local s = new("Sound", { SoundId = "rbxassetid://9114224721", Volume = 0.5, PlaybackSpeed = 2.1, RollOffMode = Enum.RollOffMode.InverseTapered, RollOffMinDistance = 20, RollOffMaxDistance = 300, Parent = p })
				s:Play()
			end
			task.delay((d.time or 14) - 5, function() e.Enabled = false end)
			Debris:AddItem(p, (d.time or 14) + 6)
		end)
	end
end
local function spot(d)
	local m = d.spot
	if typeof(m) ~= "Instance" or not m.Parent then return end
	local r = m:FindFirstChild("HumanoidRootPart") or m:FindFirstChild("Chassis") or m.PrimaryPart
	if not r then return end
	local big = m.Parent == folder
	local bb = new("BillboardGui", { Name = "CrewSpot", AlwaysOnTop = true, LightInfluence = 0, Size = UDim2.fromOffset(120, 34), StudsOffsetWorldSpace = Vector3.new(0, big and 14 or 4.4, 0), MaxDistance = 900, Adornee = r, Parent = player.PlayerGui })
	new("Frame", { BackgroundColor3 = C.RED, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromOffset(9, 9), Rotation = 45, Parent = bb })
	local t = new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 20), Text = big and (VData.any(m) and VData.any(m).name:upper() or "VEHICLE") or "ENEMY", TextSize = 15, TextColor3 = C.RED, FontFace = H.oswald(W.Bold), Parent = bb })
	new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.35, Parent = t })
	Debris:AddItem(bb, d.time or 9)
end
fxRemote.OnClientEvent:Connect(function(d)
	if type(d) ~= "table" then return end
	if type(d.smoke) == "table" then screen(d) elseif d.spot then spot(d) end
end)
