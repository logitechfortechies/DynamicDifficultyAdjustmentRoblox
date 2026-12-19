-- SpellDemoViewport (client, ReplicatedStorage.HorrorGame.Modules)
-- Interactive live 3D ViewportFrame showcase + animated cast demo for Onmyodo spells
-- inside the Sanctuary Purify Shrine (ShrineMenu SPELLS tab).
-- Supports auto-turntable, drag-to-orbit 360°, per-spell live cast animations, and
-- ViewportFrame-safe PBR material conversion (prevents dark black metal without IBL).

local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local UIS               = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HG          = ReplicatedStorage:WaitForChild("HorrorGame")
local SpellAssets = HG:WaitForChild("SpellAssets")
local Modules     = HG:WaitForChild("Modules")
local SpellData   = require(Modules:WaitForChild("SpellData"))
local okCos, CosmeticCatalog = pcall(require, Modules:WaitForChild("CosmeticCatalog", 5))
local localPlayer = Players.LocalPlayer

local M = {}

-- Maps every spell ID (current 8 + 10 new Gogyo/Forbidden spells) to its SpellAssets model & animation style
M.CONFIG = {
	Kitsunebi   = { asset = "SK_Ofuda",       anim = "foxfire",   pitch = 16, dist = 1.18, yOff = 0.05 },
	Onibi       = { asset = "SK_Onibi",       anim = "float",     pitch = 16, dist = 1.25, yOff = 0.05 },
	Ibara       = { asset = "SK_Ibara",       anim = "erupt",     pitch = 24, dist = 1.22, yOff = 0.0 },
	Kodama      = { asset = "SK_Kodama",      anim = "pulse",     pitch = 18, dist = 1.18, yOff = 0.0 },
	Kekkai      = { asset = "SK_Shimenawa",   anim = "ward",      pitch = 38, dist = 1.08, yOff = -0.05 },
	Ishigaki    = { asset = "SK_Ishigaki",    anim = "erupt",     pitch = 16, dist = 1.12, yOff = 0.0 },
	Iwanami     = { asset = "SK_Iwanami",     anim = "wave",      pitch = 24, dist = 1.25, yOff = 0.0 },
	Kagutsuchi  = { asset = "SK_Ofuda",       anim = "breath",    pitch = 18, dist = 1.20, yOff = 0.0 },
	-- 10 New Gogyo & Forbidden Spells (ready immediately when added to SpellData)
	Kiri        = { asset = "SK_Kiri",        anim = "float",     pitch = 22, dist = 1.22, yOff = 0.0 },
	Hisame      = { asset = "SK_Hisame",      anim = "volley",    pitch = 16, dist = 1.18, yOff = 0.0 },
	Suikyo      = { asset = "SK_Suikyo",      anim = "pulse",     pitch = 28, dist = 1.18, yOff = 0.0 },
	Mizuchi     = { asset = "SK_Mizuchi",     anim = "float",     pitch = 16, dist = 1.16, yOff = 0.0 },
	Yaiba       = { asset = "SK_Yaiba",       anim = "volley",    pitch = 18, dist = 1.22, yOff = 0.0 },
	Inazuma     = { asset = "SK_Inazuma",     anim = "pulse",     pitch = 18, dist = 1.18, yOff = 0.0 },
	Kanashibari = { asset = "SK_Kanashibari", anim = "spinfast",  pitch = 18, dist = 1.22, yOff = 0.0 },
	Futsunushi  = { asset = "SK_Futsunushi",  anim = "plunge",    pitch = 16, dist = 1.15, yOff = 0.0 },
	YomiBaku    = { asset = "SK_YomiBaku",    anim = "pulse",     pitch = 24, dist = 1.18, yOff = 0.0 },
	Shikigami   = { asset = "SK_Shikigami",   anim = "glide",     pitch = 26, dist = 1.20, yOff = 0.0 },
	Amaterasu   = { asset = "SK_Amaterasu",   anim = "spinfast",  pitch = 12, dist = 1.22, yOff = 0.0 },
	Tsukuyomi   = { asset = "SK_Tsukuyomi",   anim = "spinfast",  pitch = 16, dist = 1.22, yOff = 0.0 },
}

-- Make a clean ViewportFrame-ready clone (converts metallic SurfaceAppearances to TextureID so they never render pitch-black)
local function prepareClone(src)
	local clone = src:Clone()
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("ProximityPrompt") or d:IsA("Light") then
			d:Destroy()
		elseif d:IsA("SurfaceGui") then
			-- ViewportFrames do not render SurfaceGui; SealDecal renders instead
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.CastShadow = false
			if d:IsA("MeshPart") then
				local sa = d:FindFirstChildOfClass("SurfaceAppearance")
				local sealMap = d:GetAttribute("SealMap")
				if sealMap and sealMap ~= "" then
					-- Ensure Decal exists on Top face so ritual circles show crisp inside ViewportFrame
					d.Transparency = 1
					if sa then sa:Destroy() end
					if not d:FindFirstChild("SealDecal") then
						local dec = Instance.new("Decal")
						dec.Name = "SealDecal"
						dec.Face = Enum.NormalId.Top
						dec.Texture = sealMap
						dec.Parent = d
					end
				end
				-- Keep SurfaceAppearance intact so full-color PBR ColorMap + NormalMap + RoughnessMap render live!
			end
		end
	end
	return clone
end

local function makePart(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	for k, v in pairs(props) do p[k] = v end
	return p
end

-- Create a live interactive 3D spell showcase controller inside `parentFrame`.
function M.create(parentFrame, opts)
	opts = opts or {}
	local self = {
		active = false,
		spellId = nil,
		yaw = math.rad(-28),
		pitch = math.rad(20),
		basePitch = math.rad(20),
		dist = 8,
		targetY = 0,
		t = 0,
		dragging = false,
		lastMouse = Vector2.zero,
		autoSpinDelay = 0,
		stage = nil,
		cache = {},
		animKind = "float",
		animParts = {},
		hero = nil,
		heroRestCF = CFrame.identity,
		heroHeight = 2,
		ringPart = nil,
		ringBaseR = 2,
		accentColor = Color3.fromRGB(255, 196, 70),
	}

	local vf = Instance.new("ViewportFrame")
	vf.Name = "SpellDemoViewport"
	vf.Size = UDim2.fromScale(1, 1)
	vf.Position = UDim2.fromScale(0, 0)
	vf.BackgroundTransparency = 1
	vf.BorderSizePixel = 0
	vf.Ambient = Color3.fromRGB(240, 244, 255)
	vf.LightColor = Color3.fromRGB(255, 250, 240)
	vf.LightDirection = Vector3.new(-0.45, -0.68, 0.52)
	vf.ZIndex = (parentFrame.ZIndex or 3) + 1
	vf.Parent = parentFrame
	self.vf = vf

	local world = Instance.new("WorldModel")
	world.Name = "SpellStage"
	world.Parent = vf
	self.world = world

	local cam = Instance.new("Camera")
	cam.Name = "DemoCam"
	cam.FieldOfView = 34
	cam.Parent = vf
	vf.CurrentCamera = cam
	self.cam = cam

	-- Invisible input sink so user can click-drag anywhere inside the 3D viewport to orbit 360°
	local dragBtn = Instance.new("TextButton")
	dragBtn.Name = "OrbitDrag"
	dragBtn.Size = UDim2.fromScale(1, 1)
	dragBtn.BackgroundTransparency = 1
	dragBtn.Text = ""
	dragBtn.AutoButtonColor = false
	dragBtn.ZIndex = vf.ZIndex + 1
	dragBtn.Parent = parentFrame

	dragBtn.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			self.dragging = true
			self.lastMouse = Vector2.new(inp.Position.X, inp.Position.Y)
			self.autoSpinDelay = 2.0
		end
	end)
	UIS.InputChanged:Connect(function(inp)
		if not self.dragging or not self.active then return end
		if inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch then
			local cur = Vector2.new(inp.Position.X, inp.Position.Y)
			local delta = cur - self.lastMouse
			self.lastMouse = cur
			self.yaw -= delta.X * 0.011
			self.pitch = math.clamp(self.pitch + delta.Y * 0.008, math.rad(-8), math.rad(62))
			self.autoSpinDelay = 2.5
		end
	end)
	UIS.InputEnded:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			self.dragging = false
		end
	end)

	local function clearStage()
		for _, c in ipairs(world:GetChildren()) do
			c.Parent = nil
		end
		table.clear(self.animParts)
		self.hero = nil
		self.ringPart = nil
	end

	function self:replay()
		self.t = 0
	end

	function self:setSpell(id, skinOverride)
		local sk = nil
		if okCos and CosmeticCatalog then
			if skinOverride ~= nil then
				if skinOverride ~= "" and skinOverride ~= "Default" then
					sk = CosmeticCatalog.getSpellSkin and CosmeticCatalog.getSpellSkin(skinOverride) or CosmeticCatalog.get("SpellSkins", skinOverride)
				end
			elseif localPlayer and id and CosmeticCatalog.resolveSpellSkin then
				sk = CosmeticCatalog.resolveSpellSkin(localPlayer, id)
			end
		end
		local skinKey = (sk and sk.id) or "Default"
		local cacheKey = tostring(id or "") .. ":" .. skinKey
		if self.curKey == cacheKey and self.hero then return end
		self.curKey = cacheKey
		self.spellId = id
		self.skinId = skinKey
		clearStage()
		self.t = 0
		if not id then return end

		local sp = SpellData.SPELLS[id]
		local cfg = M.CONFIG[id] or { asset = "SK_Ofuda", anim = "float", pitch = 20, dist = 1.2, yOff = 0 }
		local col = (sk and sk.primary) or (sp and sp.color) or Color3.fromRGB(255, 196, 70)
		local col2 = (sk and sk.secondary) or col
		local coreCol = (sk and sk.core) or Color3.fromRGB(225, 246, 255)
		self.accentColor = col
		self.ringBaseT = sk and 0.48 or 0.76
		vf.LightColor = sk and Color3.fromRGB(255, 250, 240):Lerp(col, 0.34) or Color3.fromRGB(255, 250, 240)
		self.animKind = cfg.anim
		self.basePitch = math.rad(cfg.pitch or 20)
		self.pitch = self.basePitch
		self.yaw = math.rad(-28)
		self.autoSpinDelay = 0

		local cached = self.cache[cacheKey]
		if cached then
			cached.hero.Parent = world
			cached.ped.Parent = world
			cached.ring.Parent = world
			self.hero = cached.hero
			self.heroRestCF = cached.heroRestCF
			self.heroHeight = cached.heroHeight
			self.ringPart = cached.ring
			self.ringBaseR = cached.ringBaseR
			self.dist = cached.dist
			self.targetY = cached.targetY
			for _, ap in ipairs(cached.animParts) do table.insert(self.animParts, ap) end
			return
		end

		local src = SpellAssets:FindFirstChild(cfg.asset) or SpellAssets:FindFirstChild("SK_Ofuda")
		if not src then return end

		local hero = Instance.new("Model")
		hero.Name = "HeroSpell"

		if cfg.anim == "foxfire" then
			-- Kitsunebi: blazing foxfire core orb + 2 orbiting SK_Ofuda talismans!
			local orb = makePart({
				Name = "FoxfireOrb", Shape = Enum.PartType.Ball, Size = Vector3.one * 1.15,
				Material = Enum.Material.Neon, Color = col, CFrame = CFrame.new(0, 1.35, 0),
			})
			orb.Parent = hero
			local inner = makePart({
				Name = "FoxfireCore", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.65,
				Material = Enum.Material.Neon, Color = coreCol, CFrame = CFrame.new(0, 1.35, 0),
			})
			inner.Parent = hero
			for k = 1, 2 do
				local ofuda = prepareClone(src)
				ofuda.Name = "OrbitOfuda" .. k
				ofuda:PivotTo(CFrame.new(k == 1 and 1.25 or -1.25, 1.35, 0))
				ofuda.Parent = hero
				table.insert(self.animParts, { kind = "orbit", model = ofuda, phase = (k - 1) * math.pi, radius = 1.22, y = 1.35 })
			end
			table.insert(self.animParts, { kind = "orb", part = orb, baseSize = 1.15 })
			hero.Parent = world
		elseif cfg.anim == "breath" then
			-- Kagutsuchi Ultimate: 3 orbiting sacred ofuda focusing a blazing flame river beam!
			local core = makePart({
				Name = "FlameCore", Shape = Enum.PartType.Ball, Size = Vector3.one * 1.1,
				Material = Enum.Material.Neon, Color = sk and coreCol or Color3.fromRGB(255, 210, 120), CFrame = CFrame.new(0, 1.5, 0.9),
			})
			core.Parent = hero
			local beam = makePart({
				Name = "FlameBeam", Shape = Enum.PartType.Cylinder, Size = Vector3.new(4.2, 0.72, 0.72),
				Material = Enum.Material.Neon, Color = col, Transparency = 0.12,
				CFrame = CFrame.new(0, 1.5, -1.2) * CFrame.Angles(0, math.pi * 0.5, 0),
			})
			beam.Parent = hero
			local outer = makePart({
				Name = "FlameSheath", Shape = Enum.PartType.Cylinder, Size = Vector3.new(4.4, 1.18, 1.18),
				Material = Enum.Material.Neon, Color = sk and col2 or Color3.fromRGB(255, 96, 32), Transparency = 0.58,
				CFrame = CFrame.new(0, 1.5, -1.2) * CFrame.Angles(0, math.pi * 0.5, 0),
			})
			outer.Parent = hero
			for k = 1, 3 do
				local ofuda = prepareClone(src)
				ofuda.Name = "UltOfuda" .. k
				ofuda:PivotTo(CFrame.new(0, 1.5, 0.9))
				ofuda.Parent = hero
				table.insert(self.animParts, { kind = "orbitZ", model = ofuda, phase = (k - 1) * (math.pi * 2 / 3), radius = 1.05, z = 0.85, y = 1.5 })
			end
			table.insert(self.animParts, { kind = "beam", inner = beam, outer = outer, core = core })
			hero.Parent = world
		elseif cfg.anim == "ward" then
			-- Kekkai: braided SK_Shimenawa + 4 floating orbiting SK_Ofuda around the rope!
			local ward = prepareClone(src)
			ward:PivotTo(CFrame.identity)
			ward.Parent = hero
			local ofudaSrc = SpellAssets:FindFirstChild("SK_Ofuda")
			if ofudaSrc then
				for k = 1, 4 do
					local o = prepareClone(ofudaSrc)
					o:ScaleTo(1.35)
					o.Parent = hero
					table.insert(self.animParts, { kind = "wardOfuda", model = o, phase = (k - 1) * math.pi * 0.5, radius = 8.0, y = 2.6 })
				end
			end
			hero.Parent = world
		elseif cfg.anim == "wave" then
			-- Iwanami: 3 staggered basalt spike clusters erupting in sequence!
			for k = 1, 3 do
				local spk = prepareClone(src)
				local sc = k == 2 and 1.0 or (k == 1 and 0.68 or 0.84)
				spk:ScaleTo(sc)
				local zOff = (k - 2) * 2.15
				local rest = CFrame.new(0, 0, zOff) * CFrame.Angles(0, k * 1.1, 0)
				spk:PivotTo(rest)
				spk.Parent = hero
				table.insert(self.animParts, { kind = "waveSpike", model = spk, rest = rest, delay = (k - 1) * 0.24, drop = 2.6 * sc })
			end
			hero.Parent = world
		else
			local cl = prepareClone(src)
			cl:PivotTo(CFrame.identity)
			cl.Parent = hero
			hero.Parent = world
		end

		-- Apply Spell Skin colorway to 3D spell model emissive SurfaceAppearances, Neon accents, seals & untextured surfaces
		if sk then
			for _, d in ipairs(hero:GetDescendants()) do
				if d:IsA("BasePart") then
					local sa = d:FindFirstChildOfClass("SurfaceAppearance")
					if sa then
						if tostring(sa.EmissiveMaskContent.Uri or "") ~= "" then
							sa.EmissiveTint = col
							sa.Color = Color3.new(1, 1, 1):Lerp(col, 0.72)
						else
							sa.Color = Color3.new(1, 1, 1):Lerp(col2, 0.30)
						end
					elseif d.Material == Enum.Material.Neon and d.Name ~= "FoxfireCore" and d.Name ~= "FlameCore" and d.Name ~= "FlameSheath" then
						d.Color = col
					elseif d:IsA("MeshPart") and d.Transparency < 0.95 then
						d.Color = d.Color:Lerp(col2, 0.45)
					end
				elseif d:IsA("Decal") then
					d.Color3 = col
				end
			end
		end

		-- Frame camera tightly to hero's bounding box
		local cf, sz = hero:GetBoundingBox()
		local centerOffset = Vector3.new(-cf.Position.X, -cf.Position.Y + sz.Y * 0.5, -cf.Position.Z)
		-- Place bottom of hero cleanly at Y = 0
		local minY = cf.Position.Y - sz.Y * 0.5
		hero:PivotTo(hero:GetPivot() + Vector3.new(-cf.Position.X, -minY, -cf.Position.Z))
		local cf2, sz2 = hero:GetBoundingBox()
		self.hero = hero
		self.heroRestCF = hero:GetPivot()
		self.heroHeight = math.max(0.5, sz2.Y)

		-- Sleek dark shrine pedestal + elemental floor ring beneath the spell
		local radius = math.max(sz2.X, sz2.Z) * 0.62
		local ped = makePart({
			Name = "Pedestal", Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.14 * math.max(1, radius * 0.25), radius * 2.15, radius * 2.15),
			Material = Enum.Material.Slate, Color = Color3.fromRGB(26, 28, 34),
			CFrame = CFrame.new(0, -0.07 * math.max(1, radius * 0.25), 0) * CFrame.Angles(0, 0, math.pi * 0.5),
		})
		ped.Parent = world

		local ring = makePart({
			Name = "PulseRing", Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.03, radius * 1.8, radius * 1.8),
			Material = Enum.Material.Neon, Color = col, Transparency = 0.78,
			CFrame = CFrame.new(0, 0.02, 0) * CFrame.Angles(0, 0, math.pi * 0.5),
		})
		ring.Parent = world
		self.ringPart = ring
		self.ringBaseR = radius

		-- Compute framing distance using bounding sphere so wide & tall spells both fill nicely
		local maxDim = math.max(sz2.X, sz2.Y * 1.12, sz2.Z)
		local fovRad = math.rad(cam.FieldOfView)
		local aspect = math.max(0.55, (parentFrame.AbsoluteSize.X > 4 and parentFrame.AbsoluteSize.Y > 4)
			and (parentFrame.AbsoluteSize.X / parentFrame.AbsoluteSize.Y) or 0.68)
		local fitTan = math.tan(fovRad * 0.5) * math.min(1.0, aspect)
		self.dist = (maxDim * 0.64 / fitTan) * (cfg.dist or 1.2)
		self.targetY = sz2.Y * (0.48 + (cfg.yOff or 0))

		local savedAnim = {}
		for _, ap in ipairs(self.animParts) do table.insert(savedAnim, ap) end
		self.cache[cacheKey] = {
			hero = hero, ped = ped, ring = ring,
			heroRestCF = self.heroRestCF, heroHeight = self.heroHeight,
			ringBaseR = self.ringBaseR, dist = self.dist, targetY = self.targetY,
			animParts = savedAnim,
		}
	end

	function self:setActive(on)
		self.active = on
		vf.Visible = on
		dragBtn.Visible = on
	end

	local conn = RunService.RenderStepped:Connect(function(dt)
		if not self.active or not self.hero then return end
		dt = math.min(dt, 0.05)
		self.t += dt

		if not self.dragging then
			if self.autoSpinDelay > 0 then
				self.autoSpinDelay -= dt
			else
				self.yaw += dt * 0.42
				self.pitch += (self.basePitch - self.pitch) * math.min(1, dt * 2.5)
			end
		end

		local t = self.t
		-- Per-spell live cast animation loop (3.2s cycle for dramatic replay!)
		local cyc = t % 3.2
		if self.animKind == "erupt" then
			local rise = math.clamp(cyc / 0.55, 0, 1)
			local ease = 1 - (1 - rise) ^ 3
			local drop = (1 - ease) * math.min(self.heroHeight * 0.85, 4.5)
			self.hero:PivotTo(self.heroRestCF * CFrame.new(0, -drop, 0))
		elseif self.animKind == "plunge" then
			local slam = math.clamp(cyc / 0.35, 0, 1)
			local ease = slam * slam * slam
			local lift = (1 - ease) * self.heroHeight * 0.65
			self.hero:PivotTo(self.heroRestCF * CFrame.new(0, lift, 0))
		elseif self.animKind == "float" or self.animKind == "volley" then
			local bob = math.sin(t * 2.4) * (self.heroHeight * 0.05)
			self.hero:PivotTo(self.heroRestCF * CFrame.new(0, bob, 0))
		elseif self.animKind == "glide" then
			local bob = math.sin(t * 2.6) * 0.22
			local bank = math.sin(t * 1.4) * math.rad(11)
			self.hero:PivotTo(self.heroRestCF * CFrame.new(0, bob, 0) * CFrame.Angles(0, 0, bank))
		elseif self.animKind == "spinfast" then
			self.hero:PivotTo(self.heroRestCF * CFrame.Angles(0, t * 0.85, 0))
		end

		-- Secondary animated elements (orbiting ofuda, foxfire pulse, wave spikes, flame breath)
		for _, ap in ipairs(self.animParts) do
			if ap.kind == "orbit" then
				local a = t * 2.4 + ap.phase
				ap.model:PivotTo(CFrame.new(math.cos(a) * ap.radius, ap.y + math.sin(t * 3 + ap.phase) * 0.16, math.sin(a) * ap.radius) * CFrame.Angles(t * 2.2, -a, 0.3))
			elseif ap.kind == "orb" then
				local s = ap.baseSize * (1 + 0.10 * math.sin(t * 6.5))
				ap.part.Size = Vector3.one * s
			elseif ap.kind == "orbitZ" then
				local a = t * 3.8 + ap.phase
				ap.model:PivotTo(CFrame.new(math.cos(a) * ap.radius, ap.y + math.sin(a) * ap.radius, ap.z) * CFrame.Angles(0, 0, a))
			elseif ap.kind == "beam" then
				local pulse = 0.85 + 0.25 * math.sin(t * 14)
				ap.inner.Size = Vector3.new(4.2, 0.68 * pulse, 0.68 * pulse)
				ap.outer.Size = Vector3.new(4.4, 1.18 * pulse, 1.18 * pulse)
				ap.core.Size = Vector3.one * (1.05 * pulse)
			elseif ap.kind == "wardOfuda" then
				local a = t * 0.9 + ap.phase
				ap.model:PivotTo(CFrame.new(math.cos(a) * ap.radius, ap.y + math.sin(t * 2.5 + ap.phase) * 0.35, math.sin(a) * ap.radius) * CFrame.Angles(0, -a + math.pi * 0.5, 0))
			elseif ap.kind == "waveSpike" then
				local k = math.clamp((cyc - ap.delay) / 0.38, 0, 1)
				local e = 1 - (1 - k) ^ 3
				ap.model:PivotTo(ap.rest * CFrame.new(0, -(1 - e) * ap.drop, 0))
			end
		end

		-- Subtle expanding elemental floor pulse ring
		if self.ringPart then
			local pFrac = (t % 2.4) / 2.4
			local rr = self.ringBaseR * (0.78 + pFrac * 0.45)
			self.ringPart.Size = Vector3.new(0.03, rr * 2, rr * 2)
			local baseT = self.ringBaseT or 0.76
			self.ringPart.Transparency = baseT + pFrac * (1 - baseT)
		end

		-- Position orbiting camera cleanly around target center
		local cp = math.cos(self.pitch)
		local camOffset = Vector3.new(math.sin(self.yaw) * cp, math.sin(self.pitch), math.cos(self.yaw) * cp) * self.dist
		local target = Vector3.new(0, self.targetY, 0)
		cam.CFrame = CFrame.lookAt(target + camOffset, target, Vector3.yAxis)
	end)

	function self:destroy()
		conn:Disconnect()
		clearStage()
		vf:Destroy()
		dragBtn:Destroy()
	end

	return self
end

return M
