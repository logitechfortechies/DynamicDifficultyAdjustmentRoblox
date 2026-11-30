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

-- opts: { scale = 1, forViewport = false, shootable = false, baseCFrame = CFrame.new() }
function M.build(opts)
	opts = opts or {}
	local S = opts.scale or 1
	local forViewport = opts.forViewport == true
	local shootable = opts.shootable == true
	local tag = shootable and "drone" or nil

	local model = Instance.new("Model")
	model.Name = forViewport and "BroadcasterPortrait" or "BroadcasterDrone"

	-- Anchor root (center of head/torso junction; faces -Z forward)
	local root = makePart(model, "Root", {
		Size = Vector3.new(0.5, 0.5, 0.5) * S,
		Transparency = 1,
		CanQuery = false,
		CFrame = CFrame.new(0, 0, 0),
	})
	model.PrimaryPart = root

	-- ----------------------------------------------------------- CRT TV HEAD
	local crt = makePart(model, "CRTChassis", {
		Size = Vector3.new(2.55, 2.25, 2.05) * S,
		Color = C_IRON,
		Material = Enum.Material.Metal,
		CanQuery = shootable,
		TargetTag = tag,
		CFrame = CFrame.new(0, 1.55 * S, 0),
	})
	-- Outer bezel frame + recessed dark CRT glass facing -Z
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
	-- Little CRT tuning knobs on bottom-right bezel
	for i = 0, 2 do
		makePart(model, "Knob" .. i, {
			Size = Vector3.new(0.14, 0.10, 0.12) * S,
			Color = (i == 2) and C_GLOW or C_COPPER,
			Material = (i == 2) and Enum.Material.Neon or Enum.Material.Metal,
			CFrame = CFrame.new((0.52 + i * 0.22) * S, 0.64 * S, -1.09 * S),
		})
	end

	-- ----------------------------------------------------------- 3D HANNYA MASK ON CRT
	-- Subtle crimson halo glow plate behind mask
	local halo = makePart(model, "MaskHalo", {
		Size = Vector3.new(1.38, 1.50, 0.06) * S,
		Color = C_CRIMSON,
		Material = Enum.Material.Neon,
		Transparency = 0.42,
		CFrame = CFrame.new(0, 1.60 * S, -1.12 * S),
	})
	-- Sculpted ivory Hannya face (upper brow + lower jaw + sculpted cheeks)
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
	-- Cheekbones & nose bridge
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
	-- Crack line across right brow + crimson forehead mark
	makePart(model, "MaskCrack", {
		Size = Vector3.new(0.05, 0.44, 0.06) * S,
		Color = C_BEZEL,
		Material = Enum.Material.SmoothPlastic,
		CFrame = CFrame.new(0.32 * S, 2.04 * S, -1.31 * S) * CFrame.Angles(0, 0, math.rad(22)),
	})
	makePart(model, "ForeheadMark", {
		Size = Vector3.new(0.18, 0.18, 0.06) * S,
		Color = C_CRIMSON,
		Material = Enum.Material.Neon,
		CFrame = CFrame.new(0, 2.08 * S, -1.31 * S) * CFrame.Angles(0, 0, math.rad(45)),
	})
	-- Dark recessed eye sockets + glowing red optical scanner eyes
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
			Material = Enum.Material.Neon,
			CFrame = CFrame.new(side * 0.31 * S, 1.76 * S, -1.33 * S) * CFrame.Angles(0, 0, math.rad(side * -14)),
		})
		table.insert(eyes, eye)
	end
	-- Grinning Hannya mouth (dark cavity + glowing crimson teeth/voice bar)
	makePart(model, "MouthCavity", {
		Size = Vector3.new(0.68, 0.24, 0.08) * S,
		Color = C_GLASS,
		Material = Enum.Material.SmoothPlastic,
		CFrame = CFrame.new(0, 1.24 * S, -1.28 * S),
	})
	local mouthBar = makePart(model, "MouthGlow", {
		Size = Vector3.new(0.56, 0.08, 0.09) * S,
		Color = C_CRIMSON,
		Material = Enum.Material.Neon,
		CFrame = CFrame.new(0, 1.24 * S, -1.31 * S),
	})
	-- Twin crimson Hannya oni horns rising from mask brow
	for _, side in ipairs({ -1, 1 }) do
		makeWedge(model, side < 0 and "OniHornL" or "OniHornR", {
			Size = Vector3.new(0.18, 0.62, 0.24) * S,
			Color = C_ROPE,
			Material = Enum.Material.SmoothPlastic,
			CFrame = CFrame.new(side * 0.42 * S, 2.48 * S, -1.16 * S) * CFrame.Angles(math.rad(-14), 0, math.rad(side * -18)),
		})
	end

	-- ----------------------------------------------------------- TWIN PA MEGAPHONE HORNS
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
			Material = Enum.Material.Neon,
			Transparency = 0.22,
			CFrame = baseCF * CFrame.new(0, 0, -0.88 * S) * CFrame.Angles(0, math.rad(90), 0),
		})
	end

	if not forViewport then
		local pl = Instance.new("PointLight")
		pl.Name = "CRTGlow"
		pl.Color = C_GLOW
		pl.Brightness = 2.6
		pl.Range = 26 * S
		pl.Parent = screen
	end

	-- ----------------------------------------------------------- R6 CHASSIS, SHIMENAWA & OFUDA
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

	-- Crimson shimenawa sacred rope coils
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

	-- Paper ofuda talismans with 3D crimson seal stripes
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
			Material = Enum.Material.Neon,
			Transparency = 0.25,
			CFrame = tcf * CFrame.new(0, 0, -0.015 * S),
		})
	end

	-- World-only lower silhouette: tattered cloak, coax cables, orbiting chochin lanterns, spotlight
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
				Material = Enum.Material.Neon,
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
			lLight.Brightness = 1.9
			lLight.Range = 18 * S
			lLight.Parent = body

			lModel.PrimaryPart = body
			table.insert(lanterns, { model = lModel, side = side })
		end

		makePart(model, "ScannerCone", {
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(26 * S, 9 * S, 9 * S),
			Color = C_CRIMSON,
			Material = Enum.Material.Neon,
			Transparency = 0.90,
			CFrame = CFrame.new(0, -15 * S, -1.2 * S) * CFrame.Angles(0, 0, math.rad(90)),
		})
		local sl = Instance.new("SpotLight")
		sl.Color = C_GLOW
		sl.Brightness = 3.6
		sl.Range = 55 * S
		sl.Angle = 52
		sl.Face = Enum.NormalId.Bottom
		sl.Parent = crt
	end

	-- Cache local offsets for fast rig pivoting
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

return M
