-- (Dec 26 2026, Alex) shells and missiles look like the artillery wherever they land, and a building does not go down without a fight.
-- Added to BlastFx: M.wall (what comes out of a wall), M.burst (dust, smoke, fire for DestructionClient), M.foot (charges at the foot of a
-- building that comes down), M.crash (the cloud when it lands).
return function(M, K, rnd, host, nr, ns, rgb)
	-- out of the wall, toward you, then down into the street
	function M.wall(pos, n, r, s)
		local w = host(pos + n * 0.4, Vector3.one * 0.6)
		w.CFrame = CFrame.lookAt(pos + n * 0.4, pos + n * 1.4)
		local F = Enum.NormalId.Front
		K.debris(w, rgb(128, 118, 104), { Speed = nr(20 * s, 58 * s), Lifetime = nr(1.1, 2.2), SpreadAngle = Vector2.new(42, 42), EmissionDirection = F, Size = ns(0, 0.9 * s, 1, 0.7 * s), Acceleration = Vector3.new(0, -78, 0) }):Emit(math.floor(46 * s))
		K.debris(w, rgb(70, 64, 58), { Speed = nr(34 * s, 84 * s), Lifetime = nr(0.8, 1.7), SpreadAngle = Vector2.new(24, 24), EmissionDirection = F, Size = ns(0, 0.45 * s, 1, 0.35 * s), Acceleration = Vector3.new(0, -78, 0) }):Emit(math.floor(30 * s))
		K.smoke(w, rgb(142, 131, 114), 6 * s, 0, { Speed = nr(22 * s, 60 * s), Drag = 3.6, Lifetime = nr(1.6, 3.4), SpreadAngle = Vector2.new(28, 28), EmissionDirection = F, Acceleration = Vector3.new(0, -5, 0),
			Size = ns(0, 2.4 * s, 0.3, 7 * s, 1, 13 * s), Transparency = ns(0, 0.12, 0.45, 0.45, 1, 1) }):Emit(math.floor(17 * s))
		-- dust runs down the face of the house
		K.smoke(w, rgb(156, 146, 128), 5 * s, 0, { Speed = nr(3 * s, 12 * s), Drag = 1.2, Lifetime = nr(2.4, 4.6), SpreadAngle = Vector2.new(80, 80), EmissionDirection = F, Acceleration = Vector3.new(0, -9, 0),
			Size = ns(0, 3 * s, 1, 11 * s), Transparency = ns(0, 0.4, 0.5, 0.62, 1, 1) }):Emit(math.floor(11 * s))
	end
	local LOOK = {
		dust = { rgb(144, 139, 130), 0.2, 1.4 }, smoke = { rgb(74, 69, 63), 0.16, 3 }, fire = { rgb(214, 104, 42), 0.05, 6 },
	}
	-- the clouds of a falling building: thick, lit by the day, running out along the street
	function M.burst(pos, kind, n, scale)
		local q = LOOK[kind] or LOOK.dust
		local c = host(pos, Vector3.new(2, 1, 2) * scale)
		if kind == "fire" then
			K.fire(c, q[1], 5 * scale, 0, { Speed = nr(7 * scale, 20 * scale), Drag = 5, Lifetime = nr(0.3, 0.6), SpreadAngle = Vector2.new(180, 180), LightEmission = 0.3, Size = ns(0, 2.4 * scale, 0.4, 6.5 * scale, 1, 8 * scale), Transparency = ns(0, 0.05, 0.55, 0.4, 1, 1) }):Emit(math.floor(n * 0.6))
			return
		end
		local spread = kind == "dust" and Vector2.new(88, 88) or Vector2.new(60, 60)
		K.smoke(c, q[1], 9 * scale, 0, { Speed = nr(8 * scale, 26 * scale), Drag = 1.7, Lifetime = nr(3.4, 7), SpreadAngle = spread, EmissionDirection = Enum.NormalId.Top, Acceleration = Vector3.new(0.5, q[3], 0.3), RotSpeed = nr(-14, 14),
			Size = ns(0, 5 * scale, 0.3, 14 * scale, 1, 24 * scale), Transparency = ns(0, 0.5, 0.08, q[2], 0.5, 0.45, 1, 1) }):Emit(n)
		if kind == "dust" then K.debris(c, rgb(120, 112, 100), { Speed = nr(14 * scale, 40 * scale), Lifetime = nr(1, 2.2), SpreadAngle = Vector2.new(60, 60), Size = ns(0, 0.8 * scale, 1, 0.6 * scale), Acceleration = Vector3.new(0, -74, 0) }):Emit(math.floor(n * 1.5)) end
	end
	-- it goes at the foot first: the blasts of the artillery along the walls, one after another
	function M.foot(base, size, sound, shake)
		local spots = { { -0.42, -0.5 }, { 0.44, 0.5 }, { 0.1, -0.5 }, { -0.5, 0.3 }, { 0.5, -0.2 } }
		for i, q in ipairs(spots) do
			task.delay((i - 1) * 0.19 + rnd:NextNumber(0, 0.07), function()
				local p = (base * CFrame.new(q[1] * size.X, 2.5 + (i % 2) * 5, q[2] * size.Z)).Position
				M.play({ pos = p, radius = 13, style = "shell", n = (p - base.Position).Unit * Vector3.new(1, 0, 1), quiet = i > 3 }, sound, shake)
			end)
		end
	end
	-- and when it lands: a wall of dust in every direction
	function M.crash(base, size)
		local g = host(base.Position + Vector3.new(0, 1, 0), Vector3.new(size.X * 0.9, 0.4, size.Z * 0.9))
		g.CFrame = base * CFrame.new(0, 1, 0)
		local s = math.clamp(math.max(size.X, size.Z) / 34, 0.8, 2)
		local ring = K.smoke(g, rgb(146, 141, 132), 9 * s, 0, { Speed = nr(34 * s, 66 * s), Drag = 1.9, Lifetime = nr(3, 6.5), SpreadAngle = Vector2.new(6, 6), EmissionDirection = Enum.NormalId.Top, Acceleration = Vector3.new(0, 2, 0),
			Size = ns(0, 6 * s, 0.4, 17 * s, 1, 28 * s), Transparency = ns(0, 0.4, 0.1, 0.1, 0.55, 0.45, 1, 1) })
		ring.Shape, ring.ShapeStyle, ring.ShapeInOut = Enum.ParticleEmitterShape.Disc, Enum.ParticleEmitterShapeStyle.Surface, Enum.ParticleEmitterShapeInOut.Outward
		ring:Emit(math.floor(46 * s))
		K.smoke(g, rgb(108, 104, 98), 12 * s, 0, { Speed = nr(20 * s, 48 * s), Drag = 1.5, Lifetime = nr(4, 8), SpreadAngle = Vector2.new(22, 22), EmissionDirection = Enum.NormalId.Top, Acceleration = Vector3.new(0.8, 1.6, 0.4),
			Size = ns(0, 8 * s, 1, 30 * s), Transparency = ns(0, 0.2, 0.5, 0.5, 1, 1) }):Emit(math.floor(20 * s))
		K.debris(g, rgb(120, 111, 98), { Speed = nr(24 * s, 70 * s), Lifetime = nr(1.2, 2.6), SpreadAngle = Vector2.new(58, 58), Size = ns(0, 1.1 * s, 1, 0.8 * s), Acceleration = Vector3.new(0, -74, 0) }):Emit(math.floor(90 * s))
	end
end
