--!nocheck
-- FreePlace (ServerStorage, Dec 26 2026): where a vehicle fits. Called by the Crewman's radio (ClassActions) and by the vehicle commands (ChatCommands).
--   local at, look = FreePlace(from, face, half, ignore)     from = the person, face = where they look, half = half its width and length (X, Z)
-- In front first, then to the sides, then further away and behind. Flat ground, nothing over it, nothing solid in it. nil = no room at all.
local V3 = Vector3.new
local function flat(v) return V3(v.X, 0, v.Z) end
return function(from, face, half, ignore, high)
	high = high or 9
	face = flat(face).Magnitude > 0.05 and flat(face).Unit or V3(0, 0, -1)
	local ex = { workspace.Terrain }
	for _, n in ipairs({ "Enemies", "Allies", "Neutrals", "WarFx", "SpellFx", "VehicleSpawns", "AircraftSpawns", "WarMap" }) do local f = workspace:FindFirstChild(n) if f then ex[#ex + 1] = f end end
	for _, q in ipairs(game:GetService("Players"):GetPlayers()) do if q.Character then ex[#ex + 1] = q.Character end end
	for _, x in ipairs(ignore or {}) do ex[#ex + 1] = x end
	local ov = OverlapParams.new()
	ov.FilterType, ov.FilterDescendantsInstances, ov.RespectCanCollide, ov.MaxParts = Enum.RaycastFilterType.Exclude, ex, true, 12
	local rp = RaycastParams.new()
	rp.FilterType, rp.RespectCanCollide = Enum.RaycastFilterType.Exclude, true
	local no = table.clone(ex)
	table.remove(no, 1) -- the ground may be terrain
	rp.FilterDescendantsInstances = no
	local function ground(p) return workspace:Raycast(p + V3(0, 7, 0), V3(0, -26, 0), rp) end
	local g0 = ground(from)
	-- the invisible walls round the map: nothing may stand behind one, or through it
	local walls = {}
	pcall(function() walls = require(game:GetService("ReplicatedStorage").HorrorGame.Modules.MountedGunData).edges() end)
	local thick = math.min(half.X, half.Z) + 2
	local function shut(p)
		for _, w in ipairs(walls) do
			local a, b, h = w.CFrame:PointToObjectSpace(from), w.CFrame:PointToObjectSpace(p), w.Size / 2
			a, b = V3(a.X, 0, a.Z), V3(b.X, 0, b.Z)
			local hx, hz = h.X + (h.X < h.Z and thick or 0), h.Z + (h.X < h.Z and 0 or thick)
			for i = 0, 24 do local q = a:Lerp(b, i / 24) if i > 0 and math.abs(q.X) < hx and math.abs(q.Z) < hz then return true end end
		end
		return false
	end
	local y0 = g0 and g0.Position.Y or from.Y - 3
	local reach = math.max(half.X, half.Z)
	for pass = 1, 2 do -- first only what you can see from where you stand
		for _, more in ipairs({ 7, 14, 24, 36, 52, 70 }) do
			for _, a in ipairs({ 0, 22, -22, 45, -45, 70, -70, 100, -100, 135, -135, 180 }) do
				local dir = CFrame.Angles(0, math.rad(a), 0):VectorToWorldSpace(face)
				local g = ground(V3(from.X, y0 + 3, from.Z) + dir * (reach + more))
				if g and g.Normal.Y > 0.93 and math.abs(g.Position.Y - y0) < 5 and not shut(g.Position) then
					local p = g.Position
					local seen = pass == 2 or workspace:Raycast(V3(from.X, y0 + 6, from.Z), p + V3(0, 6, 0) - V3(from.X, y0 + 6, from.Z), rp) == nil
					if seen and workspace:Raycast(p + V3(0, 2, 0), V3(0, 60, 0), rp) == nil then
						for _, turn in ipairs({ 0, 90, 45, -45 }) do -- nose away from you, across, or between the two
							local look = CFrame.Angles(0, math.rad(turn), 0):VectorToWorldSpace(dir)
							local cf = CFrame.lookAt(p, p + look)
							local ok = true
							for _, c in ipairs({ { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } }) do
								local q = ground((cf * CFrame.new(half.X * c[1], 0, half.Z * c[2])).Position + V3(0, 1, 0))
								if not q or math.abs(q.Position.Y - p.Y) > 1.6 then ok = false break end
							end
							if ok then
								for _, x in ipairs(workspace:GetPartBoundsInBox(cf * CFrame.new(0, 1.8 + high / 2, 0), V3(half.X * 2 + 1, high, half.Z * 2 + 1), ov)) do
									if x.CanCollide and x.Size.Magnitude > 3 then ok = false break end
								end
							end
							if ok then return p, look end
						end
					end
				end
			end
		end
	end
	return nil
end
