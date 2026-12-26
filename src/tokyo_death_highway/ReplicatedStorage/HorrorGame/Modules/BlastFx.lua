-- BlastFx (client module, Dec 24 2026): one real-looking explosion for everything that blows up (grenades, the 84mm, barrels,
-- missiles). No glowing ball and no flying boxes: a very short flash on the surroundings, a dirty fireball that is eaten by
-- its own black smoke, earth thrown up in a plume, dust running outward over the ground, sparks, a scorched crater, and the
-- sound a moment later when you are far away. Drawn with SpellFxKit's own textures.
--   BlastFx.play({ pos, radius, style }, sound, shake)
local RS, Debris, TweenService = game:GetService("ReplicatedStorage"), game:GetService("Debris"), game:GetService("TweenService")
local K = require(RS:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("SpellFxKit"))
local M = {}
local rnd = Random.new()
local BLAST, BIG = "rbxassetid://138533090376585", "rbxassetid://9114224721"
local function nr(a, b) return NumberRange.new(a, b) end
local function ns(...)
	local t, k = { ... }, {}
	for i = 1, #t, 2 do table.insert(k, NumberSequenceKeypoint.new(t[i], t[i + 1])) end
	return NumberSequence.new(k)
end
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
local function host(pos, size)
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Transparency = "BlastFx", true, false, false, false, false, 1
	p.Size, p.CFrame = size, CFrame.new(pos)
	p.Parent = workspace:FindFirstChild("DestructionFX") or workspace
	Debris:AddItem(p, 11)
	return p
end

function M.play(d, sound, shake)
	local pos, r = d.pos, d.radius or 12
	local style = d.style or "grenade"
	local big = style == "missile" or style == "barrel" or style == "shell"
	local s = math.clamp(r / 12, 0.6, 1.9)
	local cam = workspace.CurrentCamera.CFrame.Position
	local dist = (cam - pos).Magnitude
	task.delay(math.min(0.9, dist / 1200), function()
		if not d.quiet then sound(big and BIG or BLAST, pos, big and 2.2 or 1.6, 900, 8, rnd:NextNumber(0.92, 1.08)) end
	end)
	shake(pos, big and 1.6 or 1.0, r * 9)
	if dist > 900 then return end

	local gp, gn = K.ground(pos + Vector3.new(0, 1, 0), 2, r + 4)
	local low = gp ~= nil and (pos - gp).Magnitude < 7 -- it went off at the ground: earth comes up with it
	local c = host(pos, Vector3.one * 0.4)

	-- the flash: gone before you can look at it
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows, light.Parent = rgb(255, 190, 130), math.min(r * 2.6, 46), 3, true, c
	TweenService:Create(light, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 }):Play()

	-- fire, dirty from the start
	K.fire(c, rgb(214, 104, 42), 6.5 * s, 0, { Speed = nr(9 * s, 26 * s), Drag = 5.5, Lifetime = nr(0.26, 0.58), SpreadAngle = Vector2.new(180, 180), LightEmission = 0.3, Brightness = 1,
		Orientation = Enum.ParticleOrientation.FacingCamera, Rotation = nr(0, 360), Acceleration = Vector3.new(0, 9, 0), Size = ns(0, 2.6 * s, 0.35, 7.5 * s, 1, 9 * s), Transparency = ns(0, 0.05, 0.55, 0.35, 1, 1) }):Emit(math.floor(15 * s))
	-- its own smoke swallows it
	K.smoke(c, rgb(38, 35, 32), 6 * s, 0, { Speed = nr(12 * s, 32 * s), Drag = 4.4, Lifetime = nr(1.6, 3.4), SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0, 3.2, 0),
		Size = ns(0, 2 * s, 0.2, 7 * s, 1, 13 * s), Transparency = ns(0, 0.55, 0.08, 0.08, 0.55, 0.5, 1, 1) }):Emit(math.floor(17 * s))
	-- the column that stays in the air
	task.delay(0.09, function()
		if not c.Parent then return end
		K.smoke(c, rgb(56, 52, 48), 8 * s, 0, { Speed = nr(5 * s, 15 * s), Drag = 1.3, Lifetime = nr(3.4, 6.4), SpreadAngle = Vector2.new(26, 26), Acceleration = Vector3.new(0.8, 3.4, 0.4), EmissionDirection = Enum.NormalId.Top,
			Size = ns(0, 4 * s, 1, 17 * s), Transparency = ns(0, 0.35, 0.5, 0.62, 1, 1) }):Emit(math.floor(10 * s))
	end)
	K.sparks(c, rgb(255, 172, 92), { Speed = nr(34 * s, 86 * s), Lifetime = nr(0.25, 0.85), LightEmission = 0.7, Brightness = 1.1, Acceleration = Vector3.new(0, -70, 0), Drag = 1.6 }):Emit(math.floor(22 * s))

	if typeof(d.n) == "Vector3" and d.n.Magnitude > 0.1 and math.abs(d.n.Unit.Y) < 0.6 then M.wall(pos, d.n.Unit, r, s) end -- out of a wall
	if low then
		local g = host(gp + Vector3.new(0, 0.3, 0), Vector3.new(r * 0.5, 0.2, r * 0.5))
		-- earth and stones, thrown up and falling back
		K.debris(g, rgb(84, 77, 68), { Speed = nr(26 * s, 64 * s), Lifetime = nr(1, 2), SpreadAngle = Vector2.new(34, 34), Size = ns(0, 0.75 * s, 1, 0.6 * s), Acceleration = Vector3.new(0, -74, 0) }):Emit(math.floor(48 * s))
		K.smoke(g, rgb(112, 101, 86), 5 * s, 0, { Speed = nr(18 * s, 48 * s), Drag = 3.4, Lifetime = nr(1.1, 2.5), SpreadAngle = Vector2.new(20, 20), EmissionDirection = Enum.NormalId.Top, Acceleration = Vector3.new(0, -7, 0),
			Size = ns(0, 1.6 * s, 1, 8 * s), Transparency = ns(0, 0.2, 0.5, 0.55, 1, 1) }):Emit(math.floor(13 * s))
		-- dust running out over the road
		local ring = K.smoke(g, rgb(136, 126, 110), 4 * s, 0, { Speed = nr(26 * s, 46 * s), Drag = 3.6, Lifetime = nr(1, 2.2), SpreadAngle = Vector2.new(5, 5), EmissionDirection = Enum.NormalId.Top, Acceleration = Vector3.new(0, 1.5, 0),
			Size = ns(0, 2 * s, 1, 8.5 * s), Transparency = ns(0, 0.45, 0.4, 0.68, 1, 1) })
		ring.Shape, ring.ShapeStyle, ring.ShapeInOut = Enum.ParticleEmitterShape.Disc, Enum.ParticleEmitterShapeStyle.Surface, Enum.ParticleEmitterShapeInOut.Outward
		ring:Emit(math.floor(26 * s))
		K.mark("scorch", gp, r * 0.62, { life = 40, normal = gn })
		if big then K.mark("crater", gp, r * 0.34, { life = 40, normal = gn }) end
	end
end
require(script.Parent:WaitForChild("BlastExtra"))(M, K, rnd, host, nr, ns, rgb)
return M

-- (crew 1) Dec 26 2026
