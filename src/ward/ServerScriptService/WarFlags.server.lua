--!nocheck
-- WarFlags (Script, Ward, WAR only) - Jan 1 2027. A flagpole at every place of the battle and at both starts. It shows who has the place without a
-- look at the HUD: the flag of the other side comes down, yours goes up (WarService writes Owner and Value on the markers, this only reads them).
local RS, Players = game:GetService("ReplicatedStorage"), game:GetService("Players")
local Modules = RS:WaitForChild("HorrorGame"):WaitForChild("Modules")
local War = require(Modules:WaitForChild("WarConfig"))
do local t0 = os.clock() while not War.on() and os.clock() - t0 < 20 do task.wait(0.5) end end -- (the mode is set a moment after the place starts)
if not War.on() then return end
local Kit = require(Modules:WaitForChild("FlagKit"))
local map = workspace:WaitForChild("WarMap", 30)
if not map then return end
local box = Instance.new("Folder")
box.Name = "WarFlags"
box.Parent = workspace

local ray = RaycastParams.new()
ray.RespectCanCollide = true
local ov = OverlapParams.new()
ov.RespectCanCollide = true
local function others()
	local t = { box }
	for _, n in ipairs({ "Enemies", "Allies", "Neutrals", "Vehicles", "WarFx" }) do t[#t + 1] = workspace:FindFirstChild(n) end
	for _, p in ipairs(Players:GetPlayers()) do t[#t + 1] = p.Character end
	return t
end
-- beside the road, close to the middle of the place, with nothing in the way up to the top
local function spot(c, tall)
	ray.FilterDescendantsInstances, ov.FilterDescendantsInstances = others(), others()
	local best, score
	for _, r in ipairs({ 13, 16, 19, 22, 25 }) do
		for a = 0, 345, 15 do
			local d = Vector3.new(math.cos(math.rad(a)), 0, math.sin(math.rad(a)))
			local h = workspace:Raycast(c + d * r + Vector3.new(0, 7, 0), Vector3.new(0, -20, 0), ray)
			if h and math.abs(h.Position.Y - c.Y) < 2.5 and h.Normal.Y > 0.9 then
				local s = r + (h.Material == Enum.Material.Asphalt and 30 or 0) + (#workspace:GetPartBoundsInBox(CFrame.new(h.Position + Vector3.new(0, tall / 2 + 1, 0)), Vector3.new(4, tall - 1, 4), ov) > 0 and 60 or 0)
				if not score or s < score then best, score = h.Position, s end
			end
		end
	end
	return best or c
end
local poles = {} -- marker name -> model
local function pole(name, tall)
	if poles[name] then return poles[name] end
	local p = map:FindFirstChild(name)
	if not p then return nil end
	local at = spot(p.Position, tall)
	local m = Kit.pole(nil, CFrame.new(at) * CFrame.Angles(0, math.rad(90) * math.random(0, 3), 0), { height = tall, flag = tall * 0.3 })
	m.Name = "Pole_" .. name
	m.Parent = box
	poles[name] = m
	return m
end
local function army(b, side) return b.sides[side] and b.sides[side][1] end
local last
while true do
	local b = War.battle()
	if b and b.sides then
		local id = workspace:GetAttribute("War_Battle")
		if id ~= last then
			last = id
			for n, m in pairs(poles) do m:Destroy() poles[n] = nil end
		end
		for side = 1, b.kind == "swarm" and 0 or 2 do -- (SwarmMode puts up its own)
			local m = pole("Base" .. side, 26)
			if m then Kit.set(m, army(b, side)) Kit.raise(m, 1) end
		end
		local names = b.kind == "swarm" and {} or b.kind == "assault" and { "Line1", "Line2", "Line3", "Line4" } or { "A", "B", "C" }
		for _, n in ipairs(names) do
			local p, m = map:FindFirstChild(n), pole(n, 24)
			if p and m then
				local v = tonumber(p:GetAttribute("Value")) or 0
				local own = tonumber(p:GetAttribute("Owner")) or 0
				if math.abs(v) < 0.04 then
					if own == 0 then Kit.set(m, nil) end
				else Kit.set(m, army(b, v < 0 and 1 or 2)) end
				Kit.raise(m, math.abs(v))
			end
		end
	end
	task.wait(0.25)
end

-- (swarm 1) Jan 2 2027
