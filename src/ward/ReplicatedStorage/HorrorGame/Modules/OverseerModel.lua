--!nocheck
-- OverseerModel (shared ModuleScript)
-- Procedural R6-proportioned 3D model for "SIGNAL 121.5 — THE BROADCASTER"
-- Pure 3D BasePart geometry (zero SurfaceGui dependency) so the glowing CRT Hannya mask,
-- megaphone devil horns, crimson shimenawa rope, ofuda talismans, tattered cloak, cables,
-- and orbiting chochin lanterns render identically in BOTH the 3D Ward and HUD ViewportFrame!

local M = {}

local C_IRON    = Color3.fromRGB(36, 38, 44)
local C_BEZEL   = Color3.fromRGB(24, 25, 30)
local C_GLASS   = Color3.fromRGB(14, 11, 14)
local C_RUST    = Color3.fromRGB(76, 52, 46)
local C_ROPE    = Color3.fromRGB(168, 26, 28)
local C_CRIMSON = Color3.fromRGB(235, 38, 34)
local C_GLOW    = Color3.fromRGB(255, 58, 44)
local C_IVORY   = Color3.fromRGB(236, 228, 212)
local C_IVORY2  = Color3.fromRGB(205, 194, 178)
local C_COPPER  = Color3.fromRGB(172, 98, 56)
local C_CLOAK   = Color3.fromRGB(14, 12, 16)

local function makePart(parent, name, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = props.CanQuery == true
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = props.Material or Enum.Material.Metal
	p.Color = props.Color or C_IRON
	p.Size = props.Size or Vector3.new(1, 1, 1)
	if props.Shape then p.Shape = props.Shape end
	if props.Transparency then p.Transparency = props.Transparency end
	p.CFrame = props.CFrame or CFrame.new()
	if props.TargetTag then p:SetAttribute("OverseerTarget", props.TargetTag) end
	p.Parent = parent
	return p
end

local function makeWedge(parent, name, props)
	local p = Instance.new("WedgePart")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = props.CanQuery == true
	p.CastShadow = false
	p.Material = props.Material or Enum.Material.SmoothPlastic
	p.Color = props.Color or C_CLOAK
	p.Size = props.Size or Vector3.new(1, 1, 1)
	if props.Transparency then p.Transparency = props.Transparency end
	p.CFrame = props.CFrame or CFrame.new()
	if props.TargetTag then p:SetAttribute("OverseerTarget", props.TargetTag) end
	p.Parent = parent
	return p
end

function M.build(opts)
	opts = opts or {}
	local S = opts.scale or 1
	local forViewport = opts.forViewport == true
	local shootable = opts.shootable == true
	local tag = shootable and "drone" or nil

	local model = Instance.new("Model")
	model.Name = forViewport and "BroadcasterPortrait" or "BroadcasterDrone"

	local root = makePart(model, "Root", {
		Size = Vector3.new(0.5, 0.5, 0.5) * S,
		Transparency = 1,
		CanQuery = false,
		CFrame = CFrame.new(0, 0, 0),
	})
	model.PrimaryPart = root

	local crt = makePart(model, "CRTChassis", {
		Size = Vector3.new(2.55, 2.25, 2.05) * S,
		Color = C_IRON,
		Material = Enum.Material.Metal,
		CanQuery = shootable,
		TargetTag = tag,
		CFrame = CFrame.new(0, 1.55 * S, 0),
	})
	makePart(model, "CRTBezel", {
		Size = Vector3.new(2.38, 2.04, 0.16) * S,
		Color = C_BEZEL,
		Material = Enum.Material.Metal,
		CanQuery = shootable,
		TargetTag = tag,
		CFrame = CFrame.new(0, 1.58 * S, -1.00 * S),
	})
	local screen = makePart(model, "CRTScreen", {
		Size = Vector3.new(2.08, 1.72, 0.12) * S,
		Color = C_GLASS,
		Material = Enum.Material.Glass,
		CanQuery = shootable,
		TargetTag = tag,
		CFrame = CFrame.new(0, 1.60 * S, -1.07 * S),
	})
	for i = 0, 2 do
		makePart(model, "Knob" .. i, {
			Size = Vector3.new(0.14, 0.10, 0.12) * S,
			Color = (i == 2) and C_GLOW or C_COPPER,
			Material = (i == 2) and Enum.Material.SmoothPlastic or Enum.Material.Metal,
			CFrame = CFrame.new((0.52 + i * 0.22) * S, 0.64 * S, -1.09 * S),
		})
	end

	local halo = makePart(model, "MaskHalo", {
		Size = Vector3.new(1.38, 1.50, 0.06) * S,
		Color = C_CRIMSON,
		Material = Enum.Material.SmoothPlastic,
		Transparency = 0.42,
		CFrame = CFrame.new(0, 1.60 * S, -1.12 * S),
	})
	makePart(model, "MaskUpper", {
		Size = Vector3.new(1.22, 0.96, 0.22) * S,
		Color = C_IVORY,
		Material = Enum.Material.SmoothPlastic,
		CanQuery = shootable,
		TargetTag = tag,
		CFrame = CFrame.new(0, 1.80 * S, -1.20 * S),
	})
	makePart(model, "MaskJaw", {
		Size = Vector3.new(0.96, 0.64, 0.20) * S,
		Color = C_IVORY2,
		Material = Enum.Material.SmoothPlastic,
		CanQuery = shootable,
		TargetTag = tag,
		CFrame = CFrame.new(0, 1.24 * S, -1.18 * S),
	})
	for _, side in ipairs({ -1, 1 }) do
		makeWedge(model, side < 0 and "CheekL" or "CheekR", {
			Size = Vector3.new(0.24, 0.42, 0.24) * S,
			Color = C_IVORY,
			CFrame = CFrame.new(side * 0.56 * S, 1.46 * S, -1.22 * S) * CFrame.Angles(0, math.rad(side * 25), math.rad(side * -14)),
		})
	end
	makeWedge(model, "MaskNose", {
		Size = Vector3.new(0.20, 0.34, 0.22) * S,
		Color = C_IVORY,
		CFrame = CFrame.new(0, 1.56 * S, -1.32 * S) * CFrame.Angles(math.rad(-16), math.rad(180), 0),
	})
	makePart(model, "MaskCrack", {
		Size = Vector3.new(0.05, 0.44, 0.06) * S,
		Color = C_BEZEL,
		Material = Enum.Material.SmoothPlastic,
		CFrame = CFrame.new(0.32 * S, 2.04 * S, -1.31 * S) * CFrame.Angles(0, 0, math.rad(22)),
	})
	makePart(model, "ForeheadMark", {
		Size = Vector3.new(0.18, 0.18, 0.06) * S,
		Color = C_CRIMSON,
		Material = Enum.Material.SmoothPlastic,
		CFrame = CFrame.new(0, 2.08 * S, -1.31 * S) * CFrame.Angles(0, 0, math.rad(45)),
	})
	local eyes = {}
	for _, side in ipairs({ -1, 1 }) do
		makePart(model, side < 0 and "SocketL" or "SocketR", {
			Size = Vector3.new(0.42, 0.22, 0.08) * S,
			Color = C_GLASS,
			Material = Enum.Material.SmoothPlastic,
			CFrame = CFrame.new(side * 0.31 * S, 1.76 * S, -1.30 * S) * CFrame.Angles(0, 0, math.rad(side * -14)),
		})
		local eye = makePart(model, side < 0 and "EyeL" or "EyeR", {
			Size = Vector3.new(0.30, 0.11, 0.09) * S,
			Color = C_GLOW,
			Material = Enum.Material.SmoothPlastic,
			CFrame = CFrame.new(side * 0.31 * S, 1.76 * S, -1.33 * S) * CFrame.Angles(0, 0, math.rad(side * -14)),
		})
		table.insert(eyes, eye)
	end
	makePart(model, "MouthCavity", {
		Size = Vector3.new(0.68, 0.24, 0.08) * S,
		Color = C_GLASS,
		Material = Enum.Material.SmoothPlastic,
		CFrame = CFrame.new(0, 1.24 * S, -1.28 * S),
	})
	local mouthBar = makePart(model, "MouthGlow", {
		Size = Vector3.new(0.56, 0.08, 0.09) * S,
		Color = C_CRIMSON,
		Material = Enum.Material.SmoothPlastic,
		CFrame = CFrame.new(0, 1.24 * S, -1.31 * S),
	})
	for _, side in ipairs({ -1, 1 }) do
		makeWedge(model, side < 0 and "OniHornL" or "OniHornR", {
			Size = Vector3.new(0.18, 0.62, 0.24) * S,
			Color = C_ROPE,
			Material = Enum.Material.SmoothPlastic,
			CFrame = CFrame.new(side * 0.42 * S, 2.48 * S, -1.16 * S) * CFrame.Angles(math.rad(-14), 0, math.rad(side * -18)),
		})
	end

	for _, side in ipairs({ -1, 1 }) do
		local baseCF = CFrame.new(side * 1.18 * S, 2.98 * S, -0.05 * S)
			* CFrame.Angles(math.rad(12), math.rad(side * -18), math.rad(side * -24))
		makePart(model, side < 0 and "MegaphoneStemL" or "MegaphoneStemR", {
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.88 * S, 0.46 * S, 0.46 * S),
			Color = C_RUST,
			Material = Enum.Material.CorrodedMetal,
			CanQuery = shootable,
			TargetTag = tag,
			CFrame = baseCF * CFrame.Angles(0, math.rad(90), 0),
		})
		makePart(model, side < 0 and "MegaphoneBellL" or "MegaphoneBellR", {
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.62 * S, 1.12 * S, 1.12 * S),
			Color = C_RUST,
			Material = Enum.Material.CorrodedMetal,
			CanQuery = shootable,
			TargetTag = tag,
			CFrame = baseCF * CFrame.new(0, 0, -0.60 * S) * CFrame.Angles(0, math.rad(90), 0),
		})
		makePart(model, side < 0 and "MegaphoneRimL" or "MegaphoneRimR", {
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.14 * S, 0.86 * S, 0.86 * S),
			Color = C_CRIMSON,
			Material = Enum.Material.SmoothPlastic,
			Transparency = 0.22,
			CFrame = baseCF * CFrame.new(0, 0, -0.88 * S) * CFrame.Angles(0, math.rad(90), 0),
		})
	end

	if not forViewport then
		local pl = Instance.new("PointLight")
		pl.Name = "CRTGlow"
		pl.Color = C_GLOW
		pl.Brightness = 0.5
		pl.Range = 26 * S
		pl.Parent = screen
	end

	makePart(model, "Torso", {
		Size = Vector3.new(2.25, 2.2, 1.28) * S,
		Color = C_IRON,
		Material = Enum.Material.Metal,
		CanQuery = shootable,
		TargetTag = tag,
		CFrame = CFrame.new(0, -0.65 * S, 0),
	})
	for _, side in ipairs({ -1, 1 }) do
		makePart(model, side < 0 and "ArmL" or "ArmR", {
			Size = Vector3.new(0.95, 2.15, 0.95) * S,
			Color = C_IRON,
			Material = Enum.Material.Metal,
			CanQuery = shootable,
			TargetTag = tag,
			CFrame = CFrame.new(side * 1.75 * S, -0.78 * S, 0) * CFrame.Angles(0, 0, math.rad(side * 10)),
		})
	end

	for _, row in ipairs({
		{ y = 0.16,  rot = 6,  w = 4.25, t = 0.42 },
		{ y = -0.34, rot = -7, w = 4.45, t = 0.46 },
		{ y = -0.82, rot = 4,  w = 3.25, t = 0.36 },
	}) do
		makePart(model, "ShimenawaRope", {
			Size = Vector3.new(row.w * S, row.t * S, 1.56 * S),
			Color = C_ROPE,
			Material = Enum.Material.Fabric,
			CFrame = CFrame.new(0, row.y * S, 0) * CFrame.Angles(0, 0, math.rad(row.rot)),
		})
	end

	for i, tSpec in ipairs({
		{ x = -0.74, y = -1.12, rot = 8 },
		{ x = 0.0,   y = -1.22, rot = 0 },
		{ x = 0.74,  y = -1.10, rot = -9 },
	}) do
		local tcf = CFrame.new(tSpec.x * S, tSpec.y * S, -0.84 * S) * CFrame.Angles(math.rad(-8), 0, math.rad(tSpec.rot))
		makePart(model, "Ofuda" .. i, {
			Size = Vector3.new(0.46, 1.22, 0.06) * S,
			Color = C_IVORY,
			Material = Enum.Material.SmoothPlastic,
			CFrame = tcf,
		})
		makePart(model, "OfudaInk" .. i, {
			Size = Vector3.new(0.22, 0.78, 0.07) * S,
			Color = C_CRIMSON,
			Material = Enum.Material.SmoothPlastic,
			Transparency = 0.25,
			CFrame = tcf * CFrame.new(0, 0, -0.015 * S),
		})
	end

	local lanterns = {}
	if not forViewport then
		for i = -2, 2 do
			makeWedge(model, "CloakFin" .. i, {
				Size = Vector3.new(0.58, 2.25 + (math.abs(i) % 2) * 0.45, 0.96) * S,
				Color = C_CLOAK,
				Material = Enum.Material.Fabric,
				CFrame = CFrame.new(i * 0.48 * S, -2.55 * S, 0.08 * S) * CFrame.Angles(math.rad(180), math.rad(i * 12), 0),
			})
		end
		for i, cx in ipairs({ -0.55, -0.18, 0.22, 0.58 }) do
			local len = (1.65 + (i % 2) * 0.65) * S
			makePart(model, "CoaxCable" .. i, {
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(len, 0.14 * S, 0.14 * S),
				Color = (i % 2 == 0) and C_COPPER or C_BEZEL,
				Material = Enum.Material.Metal,
				CFrame = CFrame.new(cx * S, -3.35 * S, (i % 2 == 0 and 0.15 or -0.15) * S)
					* CFrame.Angles(0, 0, math.rad(90 + (cx * 18))),
			})
		end
		for idx, side in ipairs({ -1, 1 }) do
			local lModel = Instance.new("Model")
			lModel.Name = "ChochinLantern" .. idx
			lModel.Parent = model

			local body = makePart(lModel, "LanternBody", {
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(1.15 * S, 0.78 * S, 0.78 * S),
				Color = C_GLOW,
				Material = Enum.Material.SmoothPlastic,
				Transparency = 0.08,
				CFrame = CFrame.new(side * 2.8 * S, -1.6 * S, -0.4 * S) * CFrame.Angles(0, 0, math.rad(90)),
			})
			makePart(lModel, "CapTop", {
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.16 * S, 0.55 * S, 0.55 * S),
				Color = C_BEZEL,
				CFrame = CFrame.new(side * 2.8 * S, -1.0 * S, -0.4 * S) * CFrame.Angles(0, 0, math.rad(90)),
			})
			makePart(lModel, "CapBot", {
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.16 * S, 0.55 * S, 0.55 * S),
				Color = C_BEZEL,
				CFrame = CFrame.new(side * 2.8 * S, -2.2 * S, -0.4 * S) * CFrame.Angles(0, 0, math.rad(90)),
			})
			local lLight = Instance.new("PointLight")
			lLight.Color = C_GLOW
			lLight.Brightness = 0.3
			lLight.Range = 18 * S
			lLight.Parent = body

			lModel.PrimaryPart = body
			table.insert(lanterns, { model = lModel, side = side })
		end

		makePart(model, "ScannerCone", {
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(26 * S, 9 * S, 9 * S),
			Color = C_CRIMSON,
			Material = Enum.Material.SmoothPlastic,
			Transparency = 1, -- (Dec 22 2026) no light column
			CFrame = CFrame.new(0, -15 * S, -1.2 * S) * CFrame.Angles(0, 0, math.rad(90)),
		})
		local sl = Instance.new("SpotLight")
		sl.Color = C_GLOW
		sl.Brightness = 0.7
		sl.Range = 55 * S
		sl.Angle = 52
		sl.Face = Enum.NormalId.Bottom
		sl.Parent = crt
	end

	local partOffsets = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d ~= root then
			if not (d.Parent and d.Parent.Name:sub(1, 14) == "ChochinLantern") then
				partOffsets[d] = root.CFrame:ToObjectSpace(d.CFrame)
			end
		end
	end

	local rig = {
		model = model,
		root = root,
		eyes = eyes,
		mouthBar = mouthBar,
		halo = halo,
		lanterns = lanterns,
		scale = S,
	}

	function rig:pivot(cf)
		root.CFrame = cf
		for p, rel in pairs(partOffsets) do
			if p.Parent then p.CFrame = cf * rel end
		end
	end

	function rig:updateLanterns(t)
		local cf = root.CFrame
		for i, l in ipairs(lanterns) do
			local ang = t * 1.4 + (i - 1) * math.pi
			local lx = math.cos(ang) * 2.9 * S
			local lz = math.sin(ang) * 1.35 * S - 0.3 * S
			local ly = (-1.6 + math.sin(t * 2.4 + i) * 0.35) * S
			l.model:PivotTo(cf * CFrame.new(lx, ly, lz) * CFrame.Angles(0, 0, math.rad(90)))
		end
	end

	function rig:setSpeaking(speaking, t)
		local pulse = speaking and (0.45 + 0.55 * math.abs(math.sin((t or os.clock()) * 14))) or 0.0
		mouthBar.Size = Vector3.new(0.56 * S, (0.07 + pulse * 0.13) * S, 0.09 * S)
		local ec = speaking and C_GLOW or C_CRIMSON
		for _, e in ipairs(eyes) do e.Color = ec end
		halo.Transparency = speaking and (0.28 + 0.18 * math.sin((t or os.clock()) * 10)) or 0.52
	end

	function rig:flashGlitch(dur)
		halo.Color = C_IVORY
		halo.Transparency = 0.05
		for _, e in ipairs(eyes) do e.Color = C_IVORY end
		task.delay(dur or 0.22, function()
			if halo and halo.Parent then
				halo.Color = C_CRIMSON
				halo.Transparency = 0.42
			end
			for _, e in ipairs(eyes) do
				if e and e.Parent then e.Color = C_GLOW end
			end
		end)
	end

	if opts.baseCFrame then
		rig:pivot(opts.baseCFrame)
		rig:updateLanterns(0)
	end

	return rig
end

-- Second Narrator: "88.8 MHz — ORACLE KAGURA" (神託 · 神楽)
-- Ethereal Sanctuary Shrine Spirit: porcelain Kitsune mask with vermilion markings,
-- twin sculpted fox ears, sacred gold Yata mirror halo ring, and orbiting spirit magatama wisps.
function M.buildOracle(opts)
	opts = opts or {}
	local S = opts.scale or 1
	local forViewport = opts.forViewport == true

	local O_IVORY      = Color3.fromRGB(246, 242, 234)
	local O_IVORY2     = Color3.fromRGB(224, 218, 208)
	local O_GOLD       = Color3.fromRGB(238, 198, 108)
	local O_GOLD_DARK  = Color3.fromRGB(168, 130, 58)
	local O_CYAN       = Color3.fromRGB(84, 232, 248)
	local O_CYAN_HI    = Color3.fromRGB(178, 254, 255)
	local O_VERMILION  = Color3.fromRGB(218, 48, 44)
	local O_ROBE       = Color3.fromRGB(24, 30, 38)
	local O_SHADOW     = Color3.fromRGB(14, 18, 24)

	local model = Instance.new("Model")
	model.Name = forViewport and "OracleKaguraPortrait" or "OracleKaguraLantern"

	local root = makePart(model, "Root", {
		Size = Vector3.new(0.5, 0.5, 0.5) * S,
		Transparency = 1,
		CanQuery = false,
		CFrame = CFrame.new(0, 0, 0),
	})
	model.PrimaryPart = root

	-- Sacred Yata Mirror Halo Ring behind the mask (12 gold arcs + inner spirit sheen)
	local haloGroup = {}
	local ringRadius = 1.95 * S
	for i = 1, 12 do
		local ang = (i / 12) * math.pi * 2
		local rx = math.cos(ang) * ringRadius
		local ry = 1.62 * S + math.sin(ang) * ringRadius
		local seg = makePart(model, "YataRing" .. i, {
			Size = Vector3.new(0.24, 0.88, 0.14) * S,
			Color = (i % 3 == 0) and O_CYAN or O_GOLD,
			Material = (i % 3 == 0) and Enum.Material.SmoothPlastic or Enum.Material.Metal,
			CFrame = CFrame.new(rx, ry, 0.42 * S) * CFrame.Angles(0, 0, ang),
		})
		table.insert(haloGroup, { part = seg, baseAng = ang })
	end

	local spiritDisc = makePart(model, "SpiritDisc", {
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.08 * S, 3.1 * S, 3.1 * S),
		Color = O_CYAN,
		Material = Enum.Material.SmoothPlastic,
		Transparency = 0.78,
		CFrame = CFrame.new(0, 1.62 * S, 0.52 * S) * CFrame.Angles(0, math.rad(90), 0),
	})

	-- Porcelain Kitsune Mask (refined upper dome + sleek tapered muzzle/chin)
	makePart(model, "KitsuneHeadBack", {
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(1.58, 1.72, 1.44) * S,
		Color = O_ROBE,
		Material = Enum.Material.SmoothPlastic,
		CFrame = CFrame.new(0, 1.66 * S, -0.15 * S),
	})
	makePart(model, "MaskBrow", {
		Size = Vector3.new(1.36, 0.92, 0.34) * S,
		Color = O_IVORY,
		Material = Enum.Material.SmoothPlastic,
		CFrame = CFrame.new(0, 1.84 * S, -0.82 * S),
	})
	makePart(model, "MaskSnout", {
		Size = Vector3.new(0.86, 0.56, 0.46) * S,
		Color = O_IVORY,
		Material = Enum.Material.SmoothPlastic,
		CFrame = CFrame.new(0, 1.28 * S, -0.98 * S),
	})
	makeWedge(model, "MaskChin", {
		Size = Vector3.new(0.54, 0.34, 0.44) * S,
		Color = O_IVORY2,
		Material = Enum.Material.SmoothPlastic,
		CFrame = CFrame.new(0, 0.96 * S, -1.04 * S) * CFrame.Angles(math.rad(180), 0, 0),
	})
	for _, side in ipairs({ -1, 1 }) do
		makeWedge(model, side < 0 and "FoxCheekL" or "FoxCheekR", {
			Size = Vector3.new(0.28, 0.56, 0.38) * S,
			Color = O_IVORY,
			Material = Enum.Material.SmoothPlastic,
			CFrame = CFrame.new(side * 0.62 * S, 1.46 * S, -0.90 * S) * CFrame.Angles(0, math.rad(side * 26), math.rad(side * -18)),
		})
		-- Traditional vermilion kitsune cheek-stripe markings
		makePart(model, side < 0 and "CheekMarkL" or "CheekMarkR", {
			Size = Vector3.new(0.32, 0.08, 0.06) * S,
			Color = O_VERMILION,
			Material = Enum.Material.SmoothPlastic,
			CFrame = CFrame.new(side * 0.48 * S, 1.42 * S, -1.06 * S) * CFrame.Angles(0, math.rad(side * 20), math.rad(side * 16)),
		})
	end

	-- Forehead Sacred Crest (vermilion + gold magatama)
	makePart(model, "CrestVermilion", {
		Size = Vector3.new(0.24, 0.34, 0.08) * S,
		Color = O_VERMILION,
		Material = Enum.Material.SmoothPlastic,
		CFrame = CFrame.new(0, 2.08 * S, -1.00 * S) * CFrame.Angles(0, 0, math.rad(45)),
	})
	makePart(model, "CrestGem", {
		Size = Vector3.new(0.12, 0.12, 0.10) * S,
		Color = O_CYAN_HI,
		Material = Enum.Material.SmoothPlastic,
		CFrame = CFrame.new(0, 2.08 * S, -1.03 * S) * CFrame.Angles(0, 0, math.rad(45)),
	})

	-- Tall Sculpted Kitsune Ears (ivory exterior, vermilion inner, gold ear cuffs)
	for _, side in ipairs({ -1, 1 }) do
		local earCF = CFrame.new(side * 0.52 * S, 2.58 * S, -0.64 * S) * CFrame.Angles(math.rad(-10), math.rad(side * -10), math.rad(side * -14))
		makeWedge(model, side < 0 and "FoxEarL" or "FoxEarR", {
			Size = Vector3.new(0.34, 0.96, 0.40) * S,
			Color = O_IVORY,
			Material = Enum.Material.SmoothPlastic,
			CFrame = earCF,
		})
		makeWedge(model, side < 0 and "FoxEarInL" or "FoxEarInR", {
			Size = Vector3.new(0.18, 0.68, 0.14) * S,
			Color = O_VERMILION,
			Material = Enum.Material.SmoothPlastic,
			CFrame = earCF * CFrame.new(0, -0.04 * S, -0.18 * S),
		})
		makePart(model, side < 0 and "EarCuffL" or "EarCuffR", {
			Size = Vector3.new(0.40, 0.12, 0.44) * S,
			Color = O_GOLD,
			Material = Enum.Material.Metal,
			CFrame = earCF * CFrame.new(0, -0.24 * S, 0),
		})
	end

	-- Serene Luminous Eyes
	local eyes = {}
	for _, side in ipairs({ -1, 1 }) do
		makePart(model, side < 0 and "EyeLinerL" or "EyeLinerR", {
			Size = Vector3.new(0.44, 0.16, 0.08) * S,
			Color = O_SHADOW,
			Material = Enum.Material.SmoothPlastic,
			CFrame = CFrame.new(side * 0.34 * S, 1.72 * S, -0.99 * S) * CFrame.Angles(0, 0, math.rad(side * 14)),
		})
		local eye = makePart(model, side < 0 and "OracleEyeL" or "OracleEyeR", {
			Size = Vector3.new(0.32, 0.09, 0.09) * S,
			Color = O_CYAN,
			Material = Enum.Material.SmoothPlastic,
			CFrame = CFrame.new(side * 0.34 * S, 1.72 * S, -1.02 * S) * CFrame.Angles(0, 0, math.rad(side * 14)),
		})
		table.insert(eyes, eye)
	end

	-- Luminous Voice Ribbon beneath the Kitsune muzzle
	local voiceBar = makePart(model, "VoiceWave", {
		Size = Vector3.new(0.60, 0.07, 0.09) * S,
		Color = O_CYAN,
		Material = Enum.Material.SmoothPlastic,
		CFrame = CFrame.new(0, 1.18 * S, -1.22 * S),
	})

	-- Miko Shrine Robe Shoulders & Gold Collar + White Shide Paper Streamers
	makePart(model, "ShrineTorso", {
		Size = Vector3.new(1.95, 1.95, 1.10) * S,
		Color = O_IVORY,
		Material = Enum.Material.Fabric,
		CFrame = CFrame.new(0, -0.42 * S, -0.10 * S),
	})
	makePart(model, "ShrineCollar", {
		Size = Vector3.new(1.48, 0.42, 1.24) * S,
		Color = O_VERMILION,
		Material = Enum.Material.Fabric,
		CFrame = CFrame.new(0, 0.42 * S, -0.16 * S),
	})
	makePart(model, "GoldSash", {
		Size = Vector3.new(2.05, 0.24, 1.18) * S,
		Color = O_GOLD,
		Material = Enum.Material.Metal,
		CFrame = CFrame.new(0, -0.18 * S, -0.12 * S),
	})
	for i, sx in ipairs({ -0.62, 0, 0.62 }) do
		makePart(model, "Shide" .. i, {
			Size = Vector3.new(0.24, 0.78, 0.06) * S,
			Color = O_IVORY,
			Material = Enum.Material.SmoothPlastic,
			CFrame = CFrame.new(sx * S, -0.68 * S, -0.74 * S) * CFrame.Angles(0, 0, math.rad((i - 2) * 14)),
		})
	end

	-- Orbiting Spirit Wisps (rendered in BOTH viewport and 3D world!)
	local wisps = {}
	local wispCount = forViewport and 2 or 4
	for i = 1, wispCount do
		local w = makePart(model, "SpiritWisp" .. i, {
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.32, 0.32, 0.32) * S,
			Color = (i % 2 == 1) and O_CYAN_HI or O_GOLD,
			Material = Enum.Material.SmoothPlastic,
			Transparency = 0.08,
			CFrame = CFrame.new(0, 1.5 * S, 0),
		})
		if not forViewport then
			local pl = Instance.new("PointLight")
			pl.Color = O_CYAN
			pl.Brightness = 0.3
			pl.Range = 20 * S
			pl.Parent = w
		end
		table.insert(wisps, w)
	end

	if not forViewport then
		local mainLight = Instance.new("PointLight")
		mainLight.Name = "OracleLight"
		mainLight.Color = O_CYAN
		mainLight.Brightness = 0.5
		mainLight.Range = 32 * S
		mainLight.Parent = spiritDisc
	end

	local partOffsets = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d ~= root and not d.Name:find("^SpiritWisp") and not d.Name:find("^YataRing") then
			partOffsets[d] = root.CFrame:ToObjectSpace(d.CFrame)
		end
	end

	local rig = {
		model = model,
		root = root,
		eyes = eyes,
		mouthBar = voiceBar,
		halo = spiritDisc,
		haloGroup = haloGroup,
		wisps = wisps,
		scale = S,
	}

	function rig:pivot(cf)
		root.CFrame = cf
		for p, rel in pairs(partOffsets) do
			if p.Parent then p.CFrame = cf * rel end
		end
		self:updateLanterns(os.clock())
	end

	function rig:updateLanterns(t)
		local cf = root.CFrame
		local spin = (t or os.clock()) * 0.45
		for _, h in ipairs(haloGroup) do
			if h.part.Parent then
				local ang = h.baseAng + spin
				local rx = math.cos(ang) * ringRadius
				local ry = 1.62 * S + math.sin(ang) * ringRadius
				h.part.CFrame = cf * CFrame.new(rx, ry, 0.42 * S) * CFrame.Angles(0, 0, ang)
			end
		end
		for i, w in ipairs(wisps) do
			if w.Parent then
				local ang = (t or os.clock()) * 1.6 + (i - 1) * (math.pi * 2 / #wisps)
				local rad = (forViewport and 1.75 or 2.45) * S
				local wx = math.cos(ang) * rad
				local wz = math.sin(ang) * (forViewport and 0.65 or 1.4) * S - 0.25 * S
				local wy = (1.55 + math.sin((t or os.clock()) * 2.2 + i) * 0.35) * S
				w.CFrame = cf * CFrame.new(wx, wy, wz)
			end
		end
	end

	function rig:setSpeaking(speaking, t)
		local now = t or os.clock()
		local pulse = speaking and (0.4 + 0.6 * math.abs(math.sin(now * 10))) or 0.0
		voiceBar.Size = Vector3.new((0.46 + pulse * 0.34) * S, (0.06 + pulse * 0.07) * S, 0.09 * S)
		local ec = speaking and O_CYAN_HI or O_CYAN
		for _, e in ipairs(eyes) do e.Color = ec end
		spiritDisc.Transparency = speaking and (0.58 + 0.16 * math.sin(now * 6)) or 0.80
	end

	function rig:flashGlitch(dur)
		spiritDisc.Color = O_GOLD
		spiritDisc.Transparency = 0.22
		for _, e in ipairs(eyes) do e.Color = O_GOLD end
		task.delay(dur or 0.28, function()
			if spiritDisc and spiritDisc.Parent then
				spiritDisc.Color = O_CYAN
				spiritDisc.Transparency = 0.76
			end
			for _, e in ipairs(eyes) do
				if e and e.Parent then e.Color = O_CYAN end
			end
		end)
	end

	if opts.baseCFrame then
		rig:pivot(opts.baseCFrame)
		rig:updateLanterns(0)
	end

	return rig
end

return M
