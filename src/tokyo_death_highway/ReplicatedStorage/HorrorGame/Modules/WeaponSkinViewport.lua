-- WeaponSkinViewport (client, ReplicatedStorage.HorrorGame.Modules)
-- Interactive 360° live 3D weapon skin inspector for Armory & CS2 Reliquary Case Reveal.
-- Preserves full-color PBR SurfaceAppearance + Neon glow accents with bright studio ViewportFrame lighting.

local RunService        = game:GetService("RunService")
local UIS               = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HG           = ReplicatedStorage:WaitForChild("HorrorGame")
local WeaponModels = HG:FindFirstChild("WeaponModel") or HG:FindFirstChild("WeaponModels")
local WeaponSkins  = HG:FindFirstChild("WeaponSkins")
local ItemRegistry = require(HG:WaitForChild("Modules"):WaitForChild("ItemRegistry"))
local okCos, CosmeticCatalog = pcall(require, HG:WaitForChild("Modules"):WaitForChild("CosmeticCatalog", 5))

local M = {}

local function getSkinsFolder()
	if WeaponSkins and WeaponSkins.Parent then return WeaponSkins end
	WeaponSkins = HG:FindFirstChild("WeaponSkins")
	return WeaponSkins
end

local function prepareClone(src)
	local clone = src:Clone()
	local keepHandle = nil
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("ProximityPrompt") or d:IsA("Light") or d:IsA("JointInstance") or d:IsA("WeldConstraint") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			local n = d.Name:lower()
			if n == "end" then
				d:Destroy()
			elseif n == "handle" then
				d.Anchored = true
				d.CanCollide = false
				d.CanTouch = false
				d.CanQuery = false
				d.CastShadow = false
				d.Transparency = 1
				d.PivotOffset = CFrame.identity
				keepHandle = d
			else
				d.Anchored = true
				d.CanCollide = false
				d.CanTouch = false
				d.CanQuery = false
				d.CastShadow = false
				d.PivotOffset = CFrame.identity
			end
		end
	end
	if keepHandle then
		clone.PrimaryPart = keepHandle
		clone.WorldPivot = keepHandle.CFrame
	else
		clone.WorldPivot = CFrame.identity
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

function M.create(parentFrame, opts)
	opts = opts or {}
	local self = {
		active = false,
		curKey = nil,
		yaw = math.rad(-24),
		pitch = math.rad(11),
		basePitch = math.rad(11),
		dist = 4.2,
		targetY = 0,
		t = 0,
		dragging = false,
		lastMouse = Vector2.zero,
		autoSpinDelay = 0,
		hero = nil,
		heroRestCF = CFrame.identity,
		ringPart = nil,
		ringBaseR = 1.5,
		cache = {},
	}

	local vf = Instance.new("ViewportFrame")
	vf.Name = "WeaponSkinViewport"
	vf.Size = UDim2.fromScale(1, 1)
	vf.BackgroundTransparency = 1
	vf.BorderSizePixel = 0
	vf.Ambient = Color3.fromRGB(245, 248, 255)
	vf.LightColor = Color3.fromRGB(255, 252, 244)
	vf.LightDirection = Vector3.new(0.35, -0.55, -0.75)
	vf.ZIndex = (parentFrame.ZIndex or 4) + 1
	vf.Parent = parentFrame
	self.vf = vf

	local world = Instance.new("WorldModel")
	world.Name = "WeaponStage"
	world.Parent = vf
	self.world = world

	local cam = Instance.new("Camera")
	cam.Name = "WeaponCam"
	cam.FieldOfView = 32
	cam.Parent = vf
	vf.CurrentCamera = cam
	self.cam = cam

	local dragBtn = Instance.new("TextButton")
	dragBtn.Name = "WeaponOrbitDrag"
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
			self.autoSpinDelay = 2.2
		end
	end)
	UIS.InputChanged:Connect(function(inp)
		if not self.dragging or not self.active then return end
		if inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch then
			local cur = Vector2.new(inp.Position.X, inp.Position.Y)
			local delta = cur - self.lastMouse
			self.lastMouse = cur
			self.yaw -= delta.X * 0.012
			self.pitch = math.clamp(self.pitch + delta.Y * 0.009, math.rad(-25), math.rad(48))
			self.autoSpinDelay = 2.6
		end
	end)
	UIS.InputEnded:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			self.dragging = false
		end
	end)

	local function clearStage()
		for _, c in ipairs(world:GetChildren()) do c.Parent = nil end
		self.hero = nil
		self.ringPart = nil
	end

	-- modelName = "WS_M4_OniShogun" (from WeaponSkins) or nil to fall back to weaponId's factory model
	function self:show(weaponId, skinModelName, rarityColor)
		local key = tostring(weaponId or "") .. ":" .. tostring(skinModelName or "STD")
		if self.curKey == key and self.hero then
			if self.ringPart and rarityColor then self.ringPart.Color = rarityColor end
			return
		end
		self.curKey = key
		clearStage()
		self.t = 0
		self.yaw = math.rad(-24)
		self.pitch = self.basePitch
		self.autoSpinDelay = 0

		local col = rarityColor or Color3.fromRGB(220, 180, 90)
		local fx = skinModelName and okCos and CosmeticCatalog and CosmeticCatalog.getWeaponFx and CosmeticCatalog.getWeaponFx(skinModelName) or nil
		vf.LightColor = fx and Color3.fromRGB(255, 252, 244):Lerp(fx.primary, fx.tier == "Mythic" and 0.28 or 0.16) or Color3.fromRGB(255, 252, 244)
		self.ringBaseT = (fx and (fx.tier == "Mythic" or fx.tier == "Covert")) and 0.45 or 0.78
		local cached = self.cache[key]
		if cached then
			cached.hero.Parent = world
			cached.ring.Parent = world
			cached.ring.Color = col
			self.hero = cached.hero
			self.heroRestCF = cached.heroRestCF
			self.ringPart = cached.ring
			self.ringBaseR = cached.ringBaseR
			self.dist = cached.dist
			self.targetY = cached.targetY
			return
		end

		local src = nil
		local sf = getSkinsFolder()
		if skinModelName and sf then
			src = sf:FindFirstChild(skinModelName)
		end
		if not src and weaponId and WeaponModels then
			local spec = ItemRegistry.get(weaponId)
			if spec and spec.modelName then
				src = WeaponModels:FindFirstChild(spec.modelName)
			end
		end
		-- (Dec 19 2026) melee weapons (knife / axe / crowbar) have no WeaponModel: their default model is in InspectModels
		if not src and weaponId then
			local im = HG:FindFirstChild("InspectModels")
			src = im and im:FindFirstChild(weaponId)
		end
		if not src then return end

		local hero = prepareClone(src)
		hero.Name = "HeroWeapon"
		-- Rotate cleanly around world Y so weapon's upright side profile faces the +Z camera
		hero:PivotTo(CFrame.Angles(0, math.rad(90), 0))
		hero.Parent = world

		-- Compute true world-axis AABB of visible geometry only (excludes transparent Handle)
		local function worldBounds(model)
			local minV = Vector3.new(math.huge, math.huge, math.huge)
			local maxV = Vector3.new(-math.huge, -math.huge, -math.huge)
			local any = false
			for _, p in ipairs(model:GetDescendants()) do
				if p:IsA("BasePart") and p.Transparency < 0.98 then
					any = true
					local c, h = p.CFrame, p.Size * 0.5
					for sx = -1, 1, 2 do
						for sy = -1, 1, 2 do
							for sz = -1, 1, 2 do
								local wp = c:PointToWorldSpace(Vector3.new(h.X * sx, h.Y * sy, h.Z * sz))
								minV = minV:Min(wp)
								maxV = maxV:Max(wp)
							end
						end
					end
				end
			end
			if not any then return Vector3.zero, Vector3.one end
			return (minV + maxV) * 0.5, (maxV - minV)
		end

		local ctr1, _ = worldBounds(hero)
		hero:PivotTo(CFrame.new(-ctr1) * hero:GetPivot())
		local _, sz2 = worldBounds(hero)
		self.hero = hero
		self.heroRestCF = hero:GetPivot()

		local rad = math.max(sz2.X, sz2.Z) * 0.52
		local ring = makePart({
			Name = "RarityRing", Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.025, rad * 1.9, rad * 1.9),
			Material = Enum.Material.Neon, Color = col, Transparency = 0.78,
			CFrame = CFrame.new(0, -sz2.Y * 0.56 - 0.12, 0) * CFrame.Angles(0, 0, math.pi * 0.5),
		})
		ring.Parent = world
		self.ringPart = ring
		self.ringBaseR = rad

		local aspect = math.max(1.0, (parentFrame.AbsoluteSize.X > 4 and parentFrame.AbsoluteSize.Y > 4)
			and (parentFrame.AbsoluteSize.X / parentFrame.AbsoluteSize.Y) or 1.85)
		local fovRad = math.rad(cam.FieldOfView)
		local vSpan = math.max(sz2.Y * 1.45, (math.max(sz2.X, sz2.Z) * 1.24) / aspect)
		self.dist = (vSpan * 0.55) / math.tan(fovRad * 0.5)
		self.targetY = 0

		self.cache[key] = {
			hero = hero, ring = ring, heroRestCF = self.heroRestCF,
			ringBaseR = rad, dist = self.dist, targetY = self.targetY,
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
				self.yaw += dt * 0.45
				self.pitch += (self.basePitch - self.pitch) * math.min(1, dt * 2.5)
			end
		end

		-- Gentle prestige hover bob along world Y
		local bob = math.sin(self.t * 2.0) * 0.045
		self.hero:PivotTo(CFrame.new(0, bob, 0) * self.heroRestCF)

		if self.ringPart then
			local pFrac = (self.t % 2.6) / 2.6
			local rr = self.ringBaseR * (0.82 + pFrac * 0.35)
			self.ringPart.Size = Vector3.new(0.025, rr * 2, rr * 2)
			local baseT = self.ringBaseT or 0.78
			self.ringPart.Transparency = baseT + pFrac * (1 - baseT)
		end

		local cp = math.cos(self.pitch)
		local camOff = Vector3.new(math.sin(self.yaw) * cp, math.sin(self.pitch), math.cos(self.yaw) * cp) * self.dist
		local target = Vector3.new(0, self.targetY, 0)
		cam.CFrame = CFrame.lookAt(target + camOff, target, Vector3.yAxis)
	end)

	function self:destroy()
		conn:Disconnect()
		clearStage()
		for _, c in pairs(self.cache) do
			if c.hero then c.hero:Destroy() end
			if c.ring then c.ring:Destroy() end
		end
		table.clear(self.cache)
		vf:Destroy()
		dragBtn:Destroy()
	end

	return self
end

return M
