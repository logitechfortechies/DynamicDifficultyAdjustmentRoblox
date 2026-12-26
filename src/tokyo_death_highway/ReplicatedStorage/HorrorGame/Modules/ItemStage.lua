--!nocheck
-- ItemStage (client) - Dec 22 2026: one item, large, turning slowly on a dark plate. Used by the
-- bag (FieldItems) and the crafting table (FieldCraft). Shows the real 3D model (the equipped skin
-- for guns, HorrorGame.InspectModels for the rest) and falls back to the item's icon.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local K = require(Modules:WaitForChild("MenuKit"))
local ItemRegistry = require(Modules:WaitForChild("ItemRegistry"))
local okCos, CosmeticCatalog = pcall(require, Modules:WaitForChild("CosmeticCatalog", 5))

local Stage = {}

local function source(id, reg)
	if reg.isWeapon then
		if okCos and CosmeticCatalog and CosmeticCatalog.resolveWeaponSource then
			local ok, m = pcall(CosmeticCatalog.resolveWeaponSource, player, reg.weaponId or id, reg.modelName)
			if ok and m then return m end
		end
		local wm = HG:FindFirstChild("WeaponModel") or HG:FindFirstChild("WeaponModels")
		local m = reg.modelName and wm and wm:FindFirstChild(reg.modelName)
		if m then return m end
	end
	local f = HG:FindFirstChild("InspectModels")
	return f and f:FindFirstChild(id)
end

function Stage.new(parent, w, h, z)
	local S = {}
	z = z or 2
	local box = K.frame(parent, { Name = "Stage", Size = UDim2.fromOffset(w, h), BackgroundColor3 = K.C.INK, BackgroundTransparency = 0.35, ZIndex = z })
	K.stroke(box, K.C.LINE, 0.85)
	-- a soft pool of light behind the item; nothing on it glows
	local pool = K.frame(box, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(74, 70, 64), ZIndex = z })
	K.new("UIGradient", { Parent = pool, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.72), NumberSequenceKeypoint.new(1, 1) }) })
	local vf = K.new("ViewportFrame", { Name = "View", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Ambient = Color3.fromRGB(196, 194, 188),
		LightColor = Color3.fromRGB(255, 246, 230), LightDirection = Vector3.new(-0.6, -0.8, -0.5), ZIndex = z + 1, Parent = box })
	local cam = K.new("Camera", { FieldOfView = 28, Parent = vf })
	vf.CurrentCamera = cam
	local flat = K.new("ImageLabel", { Name = "Flat", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(h * 0.78, h * 0.78),
		BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = z + 1, Parent = box })
	local model, radius, half, spin, shown = nil, 1, 1, 0, nil
	S.frame = box
	function S.show(id)
		local reg = id and ItemRegistry.get(id)
		local key = reg and (id .. "|" .. tostring(player:GetAttribute("WeaponSkin_" .. (reg.weaponId or id)))) or nil
		if key == shown then return end
		shown = key
		if model then model:Destroy() model = nil end
		flat.Visible, vf.Visible = false, false
		if not reg then return end
		local function icon() flat.Visible = true K.setIcon(flat, reg.icon) end
		local src = source(id, reg)
		-- a stand-in made of plain blocks: the painted icon looks better large
		local real = false
		for _, d in ipairs(src and src:GetDescendants() or {}) do
			if d:IsA("MeshPart") or d:IsA("SpecialMesh") then real = true break end
		end
		if not src or not (real or src:IsA("MeshPart")) then icon() return end
		local c = src:Clone()
		if c:IsA("BasePart") then local m = Instance.new("Model") c.Parent = m c = m end
		for _, d in ipairs(c:GetDescendants()) do
			if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("ProximityPrompt") or d:IsA("Light") or d:IsA("ParticleEmitter")
				or d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("Constraint") or d:IsA("BillboardGui") then d:Destroy()
			elseif d:IsA("BasePart") then
				d.Anchored = true
				local n = d.Name:lower()
				if n == "end" or (n == "handle" and not d:IsA("MeshPart")) then d.Transparency = 1 end
			end
		end
		local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
		for _, p in ipairs(c:GetDescendants()) do
			if p:IsA("BasePart") and p.Transparency < 0.98 then
				local e = p.Size / 2
				for sx = -1, 1, 2 do for sy = -1, 1, 2 do for sz = -1, 1, 2 do
					local v = p.CFrame * Vector3.new(e.X * sx, e.Y * sy, e.Z * sz)
					lo, hi = lo:Min(v), hi:Max(v)
				end end end
			end
		end
		if lo.X == math.huge then c:Destroy() icon() return end
		local mid, size = (lo + hi) / 2, hi - lo
		c:PivotTo(c:GetPivot() - mid)
		half = math.max(size.X, size.Z) / 2
		-- frame it by what the lens sees: the long side across, the height up and down
		radius = math.max(half / (w / h), size.Y / 2) * 1.14
		spin = size.Z > size.X and math.rad(90) or 0 -- side-on first
		c.Parent = vf
		model = c
		vf.Visible = true
		S.step(0)
	end
	function S.step(dt)
		if not model then return end
		spin += dt * 0.35
		local reach = radius / math.tan(math.rad(cam.FieldOfView / 2)) + half * 0.35
		cam.CFrame = CFrame.lookAt(Vector3.new(math.sin(spin) * reach, reach * 0.16, math.cos(spin) * reach), Vector3.zero)
	end
	return S
end

return Stage

-- (real weapons 5) Dec 24 2026
