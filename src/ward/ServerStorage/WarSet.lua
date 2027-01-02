--!nocheck
-- WarSet (ServerStorage, Dec 26 2026): what stands around in a WAR and is not there in the story. Built by WarService when a battle begins.
--   require(ServerStorage.WarSet)(battle, map) -> { [1] = { howitzers of side 1 }, [2] = { howitzers of side 2 } }
-- Two howitzers behind each start: the Command class fires them (ClassActions.artillery). Parked and burnt out tanks of both armies.
-- Nothing here can be driven; the tanks somebody can use come from the Crewman.
local RS, SS = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
local HG = RS:WaitForChild("HorrorGame")
local War = require(HG.Modules:WaitForChild("WarConfig"))
local VData = require(HG.Modules:WaitForChild("VehicleData"))
local V3 = Vector3.new
local BURNT, RUST = Color3.fromRGB(28, 25, 23), Color3.fromRGB(58, 42, 33)

-- where things stand: { x, y, z, which way the nose looks (degrees, 0 = north, 90 = west) }
local PLACES = {
	guns = { { { 300, 0.28, -13, 88 }, { 300, 0.28, 13, 93 } }, { { -286, 0, -13, -92 }, { -286, 0, 13, -87 } } },
	pier = { x = { 276, 290, 304, 318 }, z = { -48, -24, 0, 24, 48 } }, -- the Union comes from the sea: its guns stand on a mole
	parked = { -- "ifv" / "tank" of the army on that side
		{ side = 1, what = "ifv", 288, 0.28, 40, 76, few = true }, { side = 1, what = "tank", 289, 0.28, -41, 98, few = true }, { side = 1, what = "ifv", 250, 0.25, 2, 4 },
		{ side = 2, what = "ifv", -240, 0.25, -92, -178 }, { side = 2, what = "tank", -240, 0.25, 96, -4 }, { side = 2, what = "ifv", -282, 0, 40, -80, few = true },
	},
	burnt = { { side = 1, what = "ifv", 24, 0.25, -56, 24, open = true, few = true }, { side = 2, what = "ifv", -52, 0, 140, 70, few = true }, { side = 2, what = "tank", -112, 0.25, -82, 112 } },
}
local function turned(q) return CFrame.new(q[1], q[2], q[3]) * CFrame.Angles(0, math.rad(q[4] or 0), 0) end

-- a tank that only stands there: the pictures and the hard shell of the real one, nothing that moves or can be used
local function still(name, nation)
	local t = HG:FindFirstChild("Vehicles") and HG.Vehicles:FindFirstChild(name)
	if not t then return nil end
	local m = t:Clone()
	m.Name = "Parked_" .. name:sub(5)
	for _, n in ipairs({ "Seats", "Mounts", "Chassis", "Lights", "Anchors" }) do local x = m:FindFirstChild(n) if x then x:Destroy() end end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			local shell = d:FindFirstAncestor("Colliders") ~= nil
			d.Anchored, d.CanTouch, d.CanCollide, d.CanQuery, d.Massless = true, false, shell, shell, false
			if shell then d.Transparency = 1 end
			d.CollisionGroup = "Default"
		elseif d:IsA("LuaSourceContainer") or d:IsA("ProximityPrompt") or d:IsA("JointInstance") or d:IsA("Constraint") or d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("Sound") then d:Destroy() end
	end
	m:SetAttribute("Vehicle", nil)
	return m, nation
end
local function smokeOn(m, up)
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency, p.Size = "Smoke", true, false, false, false, 1, Vector3.one
	p.CFrame = m:GetPivot() * CFrame.new(0, up, 1)
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Rate, e.Lifetime, e.Speed, e.SpreadAngle = "rbxasset://textures/particles/smoke_main.dds", 3, NumberRange.new(5, 8), NumberRange.new(4, 7), Vector2.new(9, 9)
	e.Color, e.LightInfluence, e.Rotation, e.RotSpeed, e.Acceleration = ColorSequence.new(Color3.fromRGB(34, 32, 31), Color3.fromRGB(84, 80, 76)), 1, NumberRange.new(0, 360), NumberRange.new(-8, 8), V3(0.7, 0.4, 0.2)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.5), NumberSequenceKeypoint.new(1, 13) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, 0.45), NumberSequenceKeypoint.new(0.7, 0.75), NumberSequenceKeypoint.new(1, 1) })
	e.Parent, p.Parent = p, m
end
local function burn(m, open)
	for _, d in ipairs(m:GetDescendants()) do
		if d:GetAttribute("Patch") then d:ClearAllChildren() d.Transparency = 1
		elseif d:IsA("MeshPart") and d.Transparency < 1 then d.Color = BURNT:Lerp(RUST, math.random() ^ 2) end
	end
	if not open then return end -- the turret of a T-80 does not stay on
	local base = m:GetPivot()
	local yaw = m:FindFirstChild("TurretYaw")
	if not yaw then return end
	local from = yaw:GetPivot()
	local to = base * CFrame.new(13.5, 2.1, 7) * CFrame.Angles(math.rad(168), math.rad(38), math.rad(9))
	for _, n in ipairs({ "TurretYaw", "TurretGun", "RoofYaw", "RoofGun" }) do
		local g = m:FindFirstChild(n)
		for _, d in ipairs(g and g:GetDescendants() or {}) do if d:IsA("BasePart") then d.CFrame = to * from:ToObjectSpace(d.CFrame) end end
	end
	for _, d in ipairs(m:FindFirstChild("Colliders") and m.Colliders:GetChildren() or {}) do if d:GetAttribute("WeldTo") == "TurretYaw" then d.CFrame = to * from:ToObjectSpace(d.CFrame) end end
end

return function(battle, map)
	local old = map:FindFirstChild("Set")
	local key = battle.sides[1][1] .. ">" .. battle.sides[2][1] 
	if old and old:GetAttribute("Key") == key then -- the same two armies: it all stands there already
		local guns = { {}, {} }
		for _, m in ipairs(old:GetChildren()) do local s = m:GetAttribute("GunSide") if s then table.insert(guns[s], m) end end
		return guns
	end
	if old then old:Destroy() end
	local f = Instance.new("Folder")
	f.Name = "Set"
	f:SetAttribute("Key", key)
	local guns = { {}, {} }
	local town = SS:FindFirstChild("TownTemplates")
	local quay = town and town:FindFirstChild("TK_Quay")
	if quay then
		for i, x in ipairs(PLACES.pier.x) do for _, z in ipairs(PLACES.pier.z) do
			local q = quay:Clone()
			q.Name = "Mole"
			local edge = i == #PLACES.pier.x
			q:PivotTo(CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(edge and -90 or 90), 0))
			for _, d in ipairs(q:GetDescendants()) do
				if d:IsA("BasePart") then d.Anchored = true end
				if not edge and d:IsA("BasePart") and d.Name ~= "Concrete" and not (d.Name == "Collider" and d.Size.Y > 10) and d ~= q.PrimaryPart then d:Destroy() end -- bollards and tyres only at the water
			end
			q.Parent = f
		end end
	end
	-- (Jan 2 2027) the rocket trucks of each side: HIMARS for the Coalition, Grad for the Pact
	local Rockets = require(SS:WaitForChild("RocketKit"))
	for side, list in ipairs(PLACES.guns) do for _, q in ipairs(list) do
		local nation = battle.sides[side][1]
		local m = Rockets.truck(HG.Vehicles:FindFirstChild(Rockets.of(nation)), nation)
		if not m then continue end
		if _G.TLN_PaintVehicle then pcall(_G.TLN_PaintVehicle, m, nation) end
		m:PivotTo(turned(q))
		m:SetAttribute("GunSide", side)
		m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		m.Parent = f
		table.insert(guns[side], m)
		local shells = town:FindFirstChild("SW_Shells")
		if false then local s = shells:Clone() s:PivotTo(turned(q) * CFrame.new(11, 0, 9)) s.Parent = f end
	end end
	local function put(q, burnt)
		local nation = battle.sides[q.side][1]
		local name = War.vehicle(q.what, nation)
		local m = still(name)
		if m then m:SetAttribute("Prop", "armor") game:GetService("CollectionService"):AddTag(m, "TownProp") end
		if not m then return end
		m:PivotTo(turned(q))
		m.Parent = f
		if burnt then burn(m, q.open and War.PACT[nation]) smokeOn(m, 6)
		elseif _G.TLN_PaintVehicle then pcall(_G.TLN_PaintVehicle, m, nation) end
	end
	for _, q in ipairs(PLACES.parked) do if q.few or not War.CLEAN then put(q, false) end end -- few = also with clean streets: nothing of it stands in a road
	for _, q in ipairs(PLACES.burnt) do if q.few or not War.CLEAN then put(q, true) end end
	f.Parent = map
	return guns
end

-- (steel 1) Jan 1 2027

-- (everything breaks 1) Jan 2 2027

-- (rockets 1) Jan 2 2027
