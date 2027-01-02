--!nocheck
-- VehicleBoarding (client, Dec 22 2026): getting in and out of the truck, for everyone who is near.
-- VehicleService seats people at once (so nothing can go wrong with the seat) and tells every client who got
-- in or out, where they stood and which seat. This script then draws the way there: walk to the door, a hand on
-- the handle, a foot on the step, a hand on the roof edge, duck in, sit. The same backwards for getting out.
-- The back of the truck has its own way in (benches, roof gun): step up on the bumper, duck, sit or stand up
-- in the hatch. (Dec 26 2026) Tanks: a foot on the track, up over the side, across the deck, legs into the hatch and down; up the ramp of a
-- Bradley, bent double; or a leg up onto the engine deck, to ride outside. Whoever sits behind steel cannot be seen. Only joints are moved, so it works for R15 and R6, for players and for NPCs.
local RS = game:GetService("ReplicatedStorage")
local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
if not require(Modules:WaitForChild("PlaceConfig")).isMatch() then return end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Reach = require(Modules:WaitForChild("LimbReach"))
local VData = require(Modules:WaitForChild("VehicleData"))
local remote = HG:WaitForChild("Remotes"):WaitForChild("VehicleBoard", 60)
if not remote then return end
local player = Players.LocalPlayer
local R = math.rad

local STAND = 2.95 -- the root above the ground, standing
local running = {} -- character -> the move being drawn

local function frameOf(m)
	local ch = m:FindFirstChild("Chassis")
	local t = ch and ch:GetAttribute("ChToVeh")
	return typeof(t) == "CFrame" and ch.CFrame * t or nil
end
local function at(x, y, z, lookX, lookZ)
	local p = Vector3.new(x, y, z)
	return CFrame.lookAt(p, p + Vector3.new(lookX, 0, lookZ))
end
local function smooth(x) x = math.clamp(x, 0, 1) return x * x * (3 - 2 * x) end

---------------------------------------------------------------------------- poses (degrees; + = forward)
-- lean, head, then left / right: shoulder, shoulder out, elbow, hip, knee, ankle. "near" is the vehicle's side.
local POSE = {
	stand = { lean = 0, head = 0, L = { 4, 4, 12, 2, 4, 0 }, R = { 4, 4, 12, 2, 4, 0 } },
	reach = { lean = 9, head = -6, L = { 12, 8, 30, 14, 22, 4 }, R = { 62, 6, 34, -6, 6, 0 } },
	step  = { lean = 26, head = -14, L = { 70, 10, 40, 92, 96, 6 }, R = { 96, 12, 30, -8, 14, -14 } },
	duck  = { lean = 38, head = 6, L = { 48, 14, 60, 88, 92, 4 }, R = { 60, 14, 50, 58, 88, 8 } },
	sit   = { lean = 4, head = 0, L = { 40, 6, 40, 86, 84, 0 }, R = { 40, 6, 40, 86, 84, 0 } },
	climb = { lean = 30, head = -16, L = { 118, 16, 24, 104, 108, 8 }, R = { 132, 14, 18, 6, 28, -10 } },
	over  = { lean = 44, head = -10, L = { 78, 14, 20, 70, 92, 6 }, R = { 78, 14, 20, 24, 60, 4 } },
	legs  = { lean = 6, head = 14, L = { 34, 34, 34, 30, 40, 0 }, R = { 34, 34, 34, 10, 22, 0 } },
	drop  = { lean = 4, head = 6, L = { 128, 30, 40, 14, 26, 0 }, R = { 128, 30, 40, 10, 18, 0 } },
	stoop = { lean = 46, head = 18, L = { 22, 10, 50, 44, 62, 10 }, R = { -8, 10, 50, 8, 40, -6 } },
	land  = { lean = 16, head = -8, L = { 24, 20, 40, 38, 58, 18 }, R = { 10, 22, 34, 26, 50, 20 } },
}
local function mixSide(a, b, k)
	local o = {}
	for i = 1, 6 do o[i] = a[i] + (b[i] - a[i]) * k end
	return o
end
local function mix(a, b, k)
	return { lean = a.lean + (b.lean - a.lean) * k, head = a.head + (b.head - a.head) * k, L = mixSide(a.L, b.L, k), R = mixSide(a.R, b.R, k) }
end
local function mirror(p) return { lean = p.lean, head = p.head, L = p.R, R = p.L } end

-- the way in, in vehicle space: { time share, root frame, pose, hand points }
local function tankWay(d, seat, seatCF, from)
	local e = VData.seat(d, seat.Name)
	if not e then return nil end
	local p, X, Z = seatCF.Position, d.half.X, d.half.Z
	if e.ramp then -- up the ramp, stooping, turn and sit
		local x = math.sign(p.X) * 0.55
		return {
			{ 0.00, at(x, STAND, Z + 7.4, 0, -1), "stand" },
			{ 0.24, at(x, STAND + 0.75, Z + 3.4, 0, -1), "stand" },
			{ 0.48, at(x, 4.4, Z - 0.6, 0, -1), "stoop", { R = Vector3.new(2.6, 6.3, Z - 0.6), L = Vector3.new(-2.6, 6.3, Z - 0.6) } },
			{ 0.78, CFrame.new(p.X * 0.3, 4.7, p.Z) * seatCF.Rotation:Lerp(CFrame.identity, 0.45), "stoop" },
			{ 1.00, seatCF, "sit" },
		}, 1
	end
	if e.deck then -- a foot on the tow hook, hands on the deck, swing round and sit
		local y, x = p.Y, p.X
		return {
			{ 0.00, at(x * 0.7, STAND, Z + 2.4, 0, -1), "stand" },
			{ 0.22, at(x * 0.7, STAND + 0.1, Z + 1.7, 0, -1), "reach", { R = Vector3.new(x * 0.7 + 1, y - 1.2, Z - 1.4), L = Vector3.new(x * 0.7 - 1, y - 1.2, Z - 1.4) } },
			{ 0.52, at(x * 0.8, y - 1.0, Z + 0.7, 0, -1), "climb", { R = Vector3.new(x * 0.8 + 1, y - 1.2, Z - 1.8), L = Vector3.new(x * 0.8 - 1, y - 1.2, Z - 1.8) } },
			{ 0.78, CFrame.new(x, y + 0.9, (Z - 1 + p.Z) / 2) * seatCF.Rotation:Lerp(CFrame.identity, 0.5), "over" },
			{ 1.00, seatCF, "sit" },
		}, 1
	end
	if e.cab then -- a truck: a foot on the step, a hand on the door, in
		local s = (from and from.X or p.X) >= 0 and 1 or -1
		return {
			{ 0.00, at(s * (X + 2.0), STAND, p.Z + 0.6, -s, 0), "stand" },
			{ 0.22, at(s * (X + 1.2), STAND, p.Z + 0.5, -s, 0), "reach", { near = Vector3.new(s * (X - 0.5), 5.8, p.Z - 0.8) } },
			{ 0.54, at(s * (X + 0.2), p.Y - 0.4, p.Z + 0.2, -s, -0.2), "step", { near = Vector3.new(s * (X - 0.9), p.Y + 1.9, p.Z + 0.9), far = Vector3.new(s * (X - 1.4), p.Y + 1, p.Z - 1) } },
			{ 0.80, at(s * X * 0.5, p.Y + 0.2, p.Z + 0.05, -s * 0.35, -0.94), "duck" },
			{ 1.00, seatCF, "sit" },
		}, s
	end
	-- the crew: over the side at the height of the hatch
	local h = e.hatch or p
	local s = (from and from.X or (e.exit == "R" and 1 or -1)) >= 0 and 1 or -1
	local deck = h.Y > 7.4 and ((d.class == "IFV" or d.class == "CARRIER") and 7.6 or 5.9) or h.Y
	local z = h.Z + 1.2
	return {
		{ 0.00, at(s * (X + 2.0), STAND, z, -s, 0), "stand" },
		{ 0.12, at(s * (X + 1.3), STAND, z, -s, 0), "reach", { R = Vector3.new(s * (X - 0.5), 5.4, z - s), L = Vector3.new(s * (X - 0.5), 5.4, z + s) } },
		{ 0.34, at(s * (X + 0.7), deck - 0.2, z, -s, 0), "climb", { R = Vector3.new(s * (X - 1.7), deck + 0.1, z - s), L = Vector3.new(s * (X - 1.7), deck + 0.1, z + s) } },
		{ 0.52, at(s * (X - 1.9), deck + 2.0, z, -s, -0.15), "over", { R = Vector3.new(s * (X - 3.4), deck + 0.1, z - s), L = Vector3.new(s * (X - 3.4), deck + 0.1, z + s) } },
		{ 0.72, at(h.X + s * 1.1, h.Y + 2.7, h.Z + 0.5, -s * 0.4, -1), "legs" },
		{ 0.86, at(h.X, h.Y + 1.4, h.Z, 0, -1), "drop", { R = Vector3.new(h.X + 1.15, h.Y + 0.25, h.Z), L = Vector3.new(h.X - 1.15, h.Y + 0.25, h.Z) } },
		{ 1.00, CFrame.new(h.X, h.Y - 2.6, h.Z), "sit" },
	}, s
end
local function wayIn(seat, seatCF, from)
	local model = seat.Parent and seat.Parent.Parent
	local d = model and VData.of(model)
	if d then
		local keys, side = tankWay(d, seat, seatCF, from)
		if keys then return keys, side end
	end
	local n, p = seat.Name, seatCF.Position
	local air = model and VData.air(model)
	if air then -- a helicopter: a foot on the step, a hand on the frame, up and in
		local s = (from and from.X or p.X) >= 0 and 1 or -1
		local X, z, high = air.half.X, p.Z, p.Y > 6.4
		return {
			{ 0.00, at(s * (X + 2.2), STAND, z + 0.6, -s, 0), "stand" },
			{ 0.22, at(s * (X + 1.5), STAND, z + 0.5, -s, 0), "reach", { near = Vector3.new(s * (X - 0.3), 5.6, z + 0.7) } },
			{ 0.52, at(s * (X + 0.4), high and p.Y * 0.62 + 1.2 or 4.3, z + 0.2, -s, -0.2), high and "climb" or "step", { near = Vector3.new(s * (X - 0.9), p.Y + 1.7, z + 0.8), far = Vector3.new(s * (X - 1.4), p.Y + 0.9, z - 1) } },
			{ 0.78, at(s * X * 0.45, p.Y + (high and 0.9 or 0.2), z + 0.05, -s * 0.35, -0.94), high and "over" or "duck" },
			{ 1.00, seatCF, "sit" },
		}, s
	end
	if n == "Gunner" or n:find("Bench") then
		local x = n == "Gunner" and 0 or math.sign(p.X) * 0.5
		local keys = {
			{ 0.00, at(x, STAND, 13.0, 0, -1), "stand" },
			{ 0.24, at(x, STAND, 12.6, 0, -1), "reach", { R = Vector3.new(x + 1.5, 5.3, 10.6), L = Vector3.new(x - 1.5, 5.3, 10.6) } },
			{ 0.52, at(x, 4.5, 10.6, 0, -1), "step", { R = Vector3.new(x + 1.7, 6.6, 9.4), L = Vector3.new(x - 1.7, 6.6, 9.4) } },
		}
		if n == "Gunner" then
			table.insert(keys, { 0.76, at(0, 4.6, 3.6, 0, -1), "duck", { R = Vector3.new(1.2, 7.7, 2.4), L = Vector3.new(-1.2, 7.7, 2.4) } })
			table.insert(keys, { 1.00, seatCF, "stand" })
		else
			table.insert(keys, { 0.78, CFrame.new(p.X * 0.35, 4.7, p.Z) * seatCF.Rotation:Lerp(CFrame.identity, 0.4), "duck" })
			table.insert(keys, { 1.00, seatCF, "sit" })
		end
		return keys, 1
	end
	local s = p.X >= 0 and 1 or -1
	local z = p.Z
	return {
		{ 0.00, at(s * 6.1, STAND, z + 0.5, -s, 0), "stand" },
		{ 0.26, at(s * 5.9, STAND, z + 0.4, -s, -0.1), "reach", { near = Vector3.new(s * 4.4, 4.9, z + 0.9) } },
		{ 0.58, at(s * 4.3, 4.25, z + 0.1, -s * 0.75, -0.65), "step", { near = Vector3.new(s * 3.7, 7.1, z + 0.9), far = Vector3.new(s * 3.0, 5.4, z - 1.6) } },
		{ 0.80, at(s * 3.0, p.Y - 0.05, z + 0.05, -s * 0.35, -0.94), "duck" },
		{ 1.00, seatCF, "sit" },
	}, s
end

local function start(char, m, seatName, kind, other, seatOff, t0)
	local seats = m and m:FindFirstChild("Seats")
	local seat = seats and seats:FindFirstChild(seatName)
	local rig = char and Reach.rig(char)
	if not seat or not rig or not frameOf(m) then return end
	local mv = { char = char, m = m, seat = seat, kind = kind, other = other, off = seatOff, rig = rig, t0 = t0 or workspace:GetServerTimeNow() }
	-- walking to the door first takes as long as it is far
	local fr = frameOf(m)
	local keys, side = wayIn(seat, fr:ToObjectSpace(seat.CFrame * seatOff), other)
	local d = VData.of(m)
	mv.side = side
	mv.walk = kind == "in" and math.clamp((other.Position - keys[1][2].Position).Magnitude / 15, 0.05, 0.45) or 0
	mv.len = kind == "in" and (d and VData.boardTime(d, seatName) or 1.05) or (d and 1.4 or 0.85)
	running[char] = mv
	if char == player.Character then _G.VEHICLE_BOARDING = mv end
end
local function stop(char)
	local mv = running[char]
	running[char] = nil
	if _G.VEHICLE_BOARDING == mv then _G.VEHICLE_BOARDING = nil end
end
remote.OnClientEvent:Connect(function(char, m, seatName, kind, other, seatOff, t0)
	if typeof(char) ~= "Instance" or typeof(m) ~= "Instance" then return end
	start(char, m, seatName, kind, other, seatOff, t0)
end)

local function setLimbs(rig, p, w)
	local function put(j, cf) if j then j.Transform = j.Transform:Lerp(cf, w) end end
	if rig.r15 then
		put(rig.waist, CFrame.Angles(-R(p.lean) * 0.55, 0, 0))
		put(rig.neck, CFrame.Angles(-R(p.head), 0, 0))
		for _, s in { "Left", "Right" } do
			local q, a, l = p[s:sub(1, 1)], rig.arms[s], rig.legs[s]
			local out = s == "Left" and -1 or 1
			put(a.shoulder, CFrame.Angles(R(q[1]), 0, out * R(q[2])))
			put(a.elbow, CFrame.Angles(R(q[3]), 0, 0))
			put(a.wrist, CFrame.identity)
			put(l.hip, CFrame.Angles(R(q[4]), 0, 0))
			put(l.knee, CFrame.Angles(-R(q[5]), 0, 0))
			put(l.ankle, CFrame.Angles(R(q[6]), 0, 0))
		end
	else -- R6: one joint a limb, and its shoulders / hips turn about their own Z
		for _, s in { "Left", "Right" } do
			local q = p[s:sub(1, 1)]
			local sg = s == "Left" and -1 or 1
			put(rig.arms[s].shoulder, CFrame.Angles(0, 0, sg * R(q[1] + q[3] * 0.5)))
			put(rig.legs[s].hip, CFrame.Angles(0, 0, sg * R(math.max(q[4] - q[5] * 0.25, -20))))
		end
	end
end

RunService.Stepped:Connect(function()
	local now = workspace:GetServerTimeNow()
	for char, mv in pairs(running) do
		local rig, hrp = mv.rig, mv.rig.hrp
		local frame = mv.m.Parent and frameOf(mv.m)
		local hum = char:FindFirstChildOfClass("Humanoid")
		local e = now - mv.t0
		if not char.Parent or not hrp.Parent or not frame or not hum or hum.Health <= 0 or (e > mv.walk + mv.len and not workspace:GetAttribute("QA_BoardTime")) then stop(char) continue end
		if e < 0 then e = 0 end
		e = workspace:GetAttribute("QA_BoardTime") or e -- freeze one moment (tests only)
		local seatCF = frame:ToObjectSpace(mv.seat.CFrame * mv.off)
		local keys = wayIn(mv.seat, seatCF, mv.other)
		local P, pose, hands, hw = nil, nil, nil, 0
		if mv.kind == "in" and e < mv.walk then
			-- a few quick steps to the door
			local k = smooth(e / mv.walk)
			P = mv.other:Lerp(keys[1][2], k)
			local sw = math.sin(e * 13) * 34
			pose = { lean = 8, head = 0, L = { -sw, 4, 40, sw, 14 + math.max(0, -sw) * 0.8, 0 }, R = { sw, 4, 40, -sw, 14 + math.max(0, sw) * 0.8, 0 } }
		else
			local u = math.clamp((e - mv.walk) / mv.len, 0, 1)
			local x = mv.kind == "in" and u or 1 - u
			local i = 1
			while i < #keys - 1 and x > keys[i + 1][1] do i += 1 end
			local a, b = keys[i], keys[i + 1]
			local k = smooth((x - a[1]) / (b[1] - a[1]))
			P = a[2]:Lerp(b[2], k)
			local pa, pb = POSE[a[3]], POSE[b[3]]
			if mv.kind == "out" then -- coming down is a small drop: bend the knees on the ground
				if a[3] == "reach" then pa = POSE.land end
				if b[3] == "reach" then pb = POSE.land end
			end
			pose = mix(pa, pb, k)
			if mv.side < 0 then pose = mirror(pose) end
			if mv.kind == "in" or i >= 2 then
				-- hands: fade each point in and out around its own key
				local ha, hb = a[4], b[4]
				hands = k < 0.5 and ha or hb
				hw = k < 0.5 and (ha and 1 - k * 2 or 0) or (hb and k * 2 - 1 or 0)
			end
			if mv.kind == "out" then
				-- the last part leads to where the server put them down
				P = P:Lerp(frame:ToObjectSpace(hrp.CFrame), smooth((u - 0.55) / 0.45))
			end
		end
		local world = frame * P
		-- fade in fast, fade into the seat pose / the idle at the end
		local left = mv.walk + mv.len - e
		local w = math.min(1, e / 0.08, left / 0.22)
		local root = rig.root
		local c0, c1 = Reach.C0(root), Reach.C1(root)
		local leanCF = CFrame.Angles(-R(pose.lean) * (rig.r15 and 0.45 or 0.8) * w, 0, 0)
		local moved = c0:Inverse() * (hrp.CFrame:Inverse() * world) * leanCF * c0
		root.Transform = left < 0.22 and root.Transform:Lerp(moved, w) or moved
		setLimbs(rig, pose, w)
		if hands and hw > 0 then
			local lower = hrp.CFrame * c0 * root.Transform * c1:Inverse()
			local torso = rig.r15 and lower * Reach.C0(rig.waist) * rig.waist.Transform * Reach.C1(rig.waist):Inverse() or lower
			local near = mv.side > 0 and "Right" or "Left"
			local far = mv.side > 0 and "Left" or "Right"
			local r = hands.R or (near == "Right" and hands.near or hands.far)
			local l = hands.L or (near == "Left" and hands.near or hands.far)
			if r then Reach.arm(rig, "Right", torso, frame * r, hw * w) end
			if l then Reach.arm(rig, "Left", torso, frame * l, hw * w) end
		end
	end
end)
-- behind steel nobody sees you (your own camera stands outside)
local inside = {} -- character -> true
RunService:BindToRenderStep("ArmourHide", Enum.RenderPriority.Last.Value, function()
	local f = workspace:FindFirstChild("Vehicles")
	local seen = {}
	for _, m in ipairs(f and f:GetChildren() or {}) do
		local seats = m:GetAttribute("Tracked") and m:FindFirstChild("Seats")
		for _, s in ipairs(seats and seats:GetChildren() or {}) do
			local hum = s:IsA("Seat") and s.Occupant or s:IsA("VehicleSeat") and s.Occupant
			local char = hum and s:GetAttribute("Closed") and not s:GetAttribute("Out") and hum.Parent
			if char and not running[char] then seen[char] = true end
		end
	end
	for char in pairs(seen) do
		inside[char] = true
		for _, p in ipairs(char:GetDescendants()) do if p:IsA("BasePart") or p:IsA("Decal") then p.LocalTransparencyModifier = 1 end end
	end
	for char in pairs(inside) do
		if not seen[char] then
			inside[char] = nil
			if char.Parent then for _, p in ipairs(char:GetDescendants()) do if p:IsA("BasePart") or p:IsA("Decal") then p.LocalTransparencyModifier = 0 end end end
		end
	end
end)
Players.PlayerRemoving:Connect(function(p) if p.Character then stop(p.Character) end end)
