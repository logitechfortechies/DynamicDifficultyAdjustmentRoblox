-- WeaponThumb (client, ReplicatedStorage.HorrorGame.Modules)
-- Renders a crisp, static, uniformly framed side-profile 3D ViewportFrame of
-- the exact GunKit weapon model (ReplicatedStorage.HorrorGame.WeaponModel[reg.modelName]
-- or InspectModels[id] for GunKit melee weapons) inside any GuiObject slot.
--
-- Zero RenderStepped loops, zero per-frame allocations: rebuilds only when the
-- displayed itemId changes on a given GuiObject.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HG           = ReplicatedStorage:WaitForChild("HorrorGame")
local Modules      = HG:WaitForChild("Modules")
local ItemRegistry = require(Modules:WaitForChild("ItemRegistry"))

local WeaponThumb = {}

local VF_NAME   = "WeaponThumbVF"
local CAM_FOV   = 22
local AMBIENT   = Color3.fromRGB(235, 240, 248)
local LIGHT_COL = Color3.fromRGB(255, 255, 255)
-- Camera sits on +X looking toward origin (-X); light comes from +X/+Y/-Z
-- so the visible side of blued-steel / matte firearms reads clearly on dark HUDs.
local LIGHT_DIR = Vector3.new(-0.92, -0.34, 0.22)

local function resolveItemId(itemOrId)
	if type(itemOrId) == "string" then
		return itemOrId
	elseif type(itemOrId) == "table" then
		return itemOrId.id or itemOrId.weaponId or itemOrId.name
	end
	return nil
end

local function findSourceModel(itemId)
	if type(itemId) ~= "string" or itemId == "" then return nil end
	local reg = ItemRegistry.get(itemId)
	if not reg then return nil end

	-- Primary: Blender GunKit firearms in HorrorGame.WeaponModel (TLN_*)
	if reg.isWeapon and reg.modelName then
		local wm = HG:FindFirstChild("WeaponModel")
		local m = wm and wm:FindFirstChild(reg.modelName)
		if m and (m:IsA("Model") or m:IsA("BasePart")) then
			return m
		end
	end

	-- GunKit Blender melee weapons (FireAxe, Crowbar, CombatKnife) live in InspectModels
	if reg.isMelee then
		local im = HG:FindFirstChild("InspectModels")
		local m = im and im:FindFirstChild(itemId)
		if m and (m:IsA("Model") or m:IsA("BasePart")) then
			return m
		end
	end

	return nil
end

function WeaponThumb.hasModel(itemOrId)
	local id = resolveItemId(itemOrId)
	return id ~= nil and findSourceModel(id) ~= nil
end

local function sanitizeClone(src)
	local clone = src:Clone()
	if clone:IsA("BasePart") then
		local wrapper = Instance.new("Model")
		wrapper.Name = src.Name
		clone.Parent = wrapper
		wrapper.PrimaryPart = clone
		clone = wrapper
	end
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("LuaSourceContainer")
			or d:IsA("Sound")
			or d:IsA("ProximityPrompt")
			or d:IsA("Light")
			or d:IsA("ParticleEmitter")
			or d:IsA("Trail")
			or d:IsA("Beam")
			or d:IsA("WeldConstraint")
			or d:IsA("JointInstance")
		then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.CastShadow = false
			-- ViewportFrames have no skybox/IBL reflection cubemap, so high-Metalness
			-- SurfaceAppearances reflect black. The GunKit MeshParts carry their baked
			-- 2K diffuse map in TextureID (overridden by SurfaceAppearance in-world);
			-- removing SurfaceAppearance on this thumbnail clone reveals the diffuse
			-- TextureID cleanly under crisp ViewportFrame lighting.
			if d:IsA("MeshPart") then
				local sa = d:FindFirstChildOfClass("SurfaceAppearance")
				if sa and d.TextureID ~= "" then
					sa:Destroy()
					d.Material = Enum.Material.SmoothPlastic
				elseif d.Material == Enum.Material.Metal then
					d.Material = Enum.Material.SmoothPlastic
					d.Color = d.Color:Lerp(Color3.fromRGB(200, 206, 214), 0.25)
				end
			end
		end
	end
	return clone
end

local function inferAspect(target, opts)
	if opts and type(opts.aspect) == "number" and opts.aspect > 0.1 then
		return opts.aspect
	end
	local abs = target.AbsoluteSize
	if abs.X > 4 and abs.Y > 4 then
		return abs.X / abs.Y
	end
	local sx, sy = target.Size.X.Offset, target.Size.Y.Offset
	if sx > 4 and sy > 4 then
		return sx / sy
	end
	return 1.0
end

local function frameModel(clone, cam, aspect, opts)
	local cf, size = clone:GetBoundingBox()
	-- Center bounding box at origin and normalize orientation (all TLN_* GunKit
	-- models have muzzle/blade along -Z, top along +Y, thin width along X).
	local centered = cf.Rotation:Inverse() * CFrame.new(-cf.Position) * clone:GetPivot()

	-- In square tiles (Inventory grid, Shop square boxes), angle long guns/melee
	-- slightly (stock bottom-left, muzzle top-right) so they fill the tile cleanly.
	local lengthAxis = size.Z
	local heightAxis = size.Y
	local depthAxis  = size.X
	local isLong = lengthAxis / math.max(0.1, heightAxis) > 2.0
	local allowTilt = not (opts and opts.flat == true)
	local tiltRad = 0
	if allowTilt and isLong and aspect < 1.35 then
		tiltRad = math.rad(opts and opts.tiltDeg or 26)
	end

	-- Positive rotation around +X raises the -Z muzzle upward (+Y) when viewed from +X!
	local tiltCF = tiltRad ~= 0 and CFrame.Angles(tiltRad, 0, 0) or CFrame.new()
	clone:PivotTo(tiltCF * centered)

	local projW = lengthAxis * math.cos(tiltRad) + heightAxis * math.sin(tiltRad)
	local projH = lengthAxis * math.sin(tiltRad) + heightAxis * math.cos(tiltRad)

	local padW = (opts and opts.padW) or 1.04
	local padH = (opts and opts.padH) or 1.08
	local halfW = (projW * 0.5) * padW
	local halfH = (projH * 0.5) * padH

	local tanHalfY = math.tan(math.rad(CAM_FOV * 0.5))
	local tanHalfX = tanHalfY * math.clamp(aspect, 0.55, 3.0)
	local dist = math.max(halfH / tanHalfY, halfW / tanHalfX) + (depthAxis * 0.5) + (lengthAxis * 0.02)

	-- Subtle 3/4 hero angle from +X side so barrel points right and PBR highlights pop.
	local dir = Vector3.new(0.975, 0.11, -0.19).Unit
	cam.FieldOfView = CAM_FOV
	cam.CFrame = CFrame.lookAt(dir * dist, Vector3.zero, Vector3.yAxis)
end

function WeaponThumb.clear(target)
	if not target then return end
	local vf = target:FindFirstChild(VF_NAME)
	if vf then
		vf.Visible = false
		vf:SetAttribute("WeaponThumbId", "")
	end
end

-- Applies a 3D GunKit thumbnail to `target` (ImageLabel or Frame).
-- Returns true if a 3D weapon model was rendered (caller should skip 2D icon),
-- or false if the item has no GunKit 3D weapon model (caller renders 2D icon).
function WeaponThumb.apply(target, itemOrId, opts)
	if not target then return false end
	local itemId = resolveItemId(itemOrId)
	local src = findSourceModel(itemId)
	if not src then
		WeaponThumb.clear(target)
		return false
	end

	local aspect = inferAspect(target, opts)
	local flatFlag = (opts and opts.flat == true) and "1" or "0"
	local cacheKey = string.format("%s|%.2f|%s", itemId, math.floor(aspect * 20 + 0.5) / 20, flatFlag)

	local vf = target:FindFirstChild(VF_NAME)
	if not vf then
		vf = Instance.new("ViewportFrame")
		vf.Name = VF_NAME
		vf.Size = UDim2.fromScale(1, 1)
		vf.Position = UDim2.fromScale(0, 0)
		vf.BackgroundTransparency = 1
		vf.BorderSizePixel = 0
		vf.Active = false
		vf.Ambient = AMBIENT
		vf.LightColor = LIGHT_COL
		vf.LightDirection = LIGHT_DIR
		vf.ZIndex = target.ZIndex
		local cam = Instance.new("Camera")
		cam.Name = "ThumbCam"
		cam.FieldOfView = CAM_FOV
		cam.Parent = vf
		vf.CurrentCamera = cam
		vf.Parent = target
	end

	if vf:GetAttribute("WeaponThumbKey") ~= cacheKey then
		for _, child in ipairs(vf:GetChildren()) do
			if child:IsA("Model") or child:IsA("BasePart") then
				child:Destroy()
			end
		end
		local cam = vf.CurrentCamera or vf:FindFirstChildOfClass("Camera")
		if not cam then
			cam = Instance.new("Camera")
			cam.Name = "ThumbCam"
			cam.Parent = vf
			vf.CurrentCamera = cam
		end
		local clone = sanitizeClone(src)
		frameModel(clone, cam, aspect, opts)
		clone.Parent = vf
		vf:SetAttribute("WeaponThumbId", itemId)
		vf:SetAttribute("WeaponThumbKey", cacheKey)
	end

	vf.ZIndex = target.ZIndex
	vf.ImageTransparency = (opts and opts.transparency) or 0
	vf.ImageColor3 = (opts and opts.color) or Color3.new(1, 1, 1)
	vf.Visible = true

	-- Keep target ImageLabel visible as container, but clear its 2D image so only the 3D gun shows
	if target:IsA("ImageLabel") or target:IsA("ImageButton") then
		target.Image = ""
		target.ImageTransparency = 0
		local badge = target:FindFirstChild("IconText")
		if badge then badge.Visible = false end
	end
	target.Visible = true
	return true
end

return WeaponThumb
