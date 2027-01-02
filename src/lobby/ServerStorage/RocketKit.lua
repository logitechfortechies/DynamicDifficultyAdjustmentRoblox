--!nocheck
-- RocketKit (ServerStorage, Jan 2 2027, Alex: "replace the artillery model with our current new artillery truck, for both sides too"): the HIMARS of the
-- Coalition and the Grad of the Pact are the guns of the Command. They stand still with their tubes up; RocketShot (client) draws the rockets.
--   R.truck(template, nation, up) -> Model with the attributes Rocket = true and Muzzle = where a rocket leaves (CFrame, seen from the pivot)
--   R.of(nation) -> "TLN_HIMARS" | "TLN_Grad"
-- Two shapes of a truck: the one to drive (HorrorGame.Vehicles: a Model per moving part) and the one in the museum of the lobby (everything in Visual).
local RS = game:GetService("ReplicatedStorage")
local VData = require(RS:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("VehicleData"))
local Emblems
pcall(function() Emblems = require(RS.HorrorGame.Modules:WaitForChild("Emblems", 5)) end)
local R = {}
local PACT = { Union = true, Dragon = true, Great = true }
function R.of(nation) return PACT[nation or ""] and "TLN_Grad" or "TLN_HIMARS" end
-- the hinge of the tubes and the end of them, seen from the truck
R.HINGE = { TLN_HIMARS = Vector3.new(0, 7.92, 11.12), TLN_Grad = nil }
R.END = { TLN_HIMARS = Vector3.new(0, 8.4, -2.8), TLN_Grad = nil }
function R.truck(src, nation, up, name)
	if not src then return nil end
	name = name or src.Name
	local m = src:Clone()
	m.Name = "Rockets_" .. tostring(nation)
	local base = m:GetPivot()
	local gun = m:FindFirstChild("TurretGun")
	local mz = gun and gun:FindFirstChild("Muzzle", true)
	local pivot = gun and gun:GetPivot() or R.HINGE[name] and base * CFrame.new(R.HINGE[name])
	local tip = mz and mz.WorldPosition or R.END[name] and base * R.END[name] or pivot and (pivot * CFrame.new(0, 0.5, -13)).Position
	if pivot then
		local lift = pivot * CFrame.Angles(math.rad(up or 38), 0, 0) * pivot:Inverse()
		if gun then for _, d in ipairs(gun:GetDescendants()) do if d:IsA("BasePart") then d.CFrame = lift * d.CFrame end end
		else for _, d in ipairs(m:GetDescendants()) do if d:IsA("BasePart") and d.Name:find("^TurretGun") then d.CFrame = lift * d.CFrame end end end
		for _, d in ipairs(m:GetDescendants()) do -- the hard shell of the tubes goes up with them
			if d:IsA("BasePart") and (d:GetAttribute("WeldTo") == "TurretYaw" or not gun and d.Name == "Collider" and math.abs(base:PointToObjectSpace(d.Position).Z - 5.4) < 0.3) then d.CFrame = lift * d.CFrame end
		end
		m:SetAttribute("Muzzle", base:ToObjectSpace((lift * pivot).Rotation + lift * tip))
	end
	for _, n in ipairs({ "Seats", "Mounts", "Chassis", "Lights", "Anchors" }) do local x = m:FindFirstChild(n) if x then x:Destroy() end end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			local shell = d:FindFirstAncestor("Colliders") ~= nil or d.Name == "Collider"
			d.Anchored, d.CanTouch, d.CanCollide, d.CanQuery, d.Massless, d.CollisionGroup = true, false, shell, shell, false, "Default"
			if shell then d.Transparency = 1 elseif VData.PAINT[nation] and (d:GetAttribute("Paint") or not gun and d:IsA("MeshPart")) then d.Color = VData.PAINT[nation] end
		elseif d:IsA("Decal") and d.Name == "Flag" and Emblems and Emblems.ID[nation] then d.Texture = Emblems.ID[nation]
		elseif d:IsA("LuaSourceContainer") or d:IsA("ProximityPrompt") or d:IsA("JointInstance") or d:IsA("Constraint") or d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("Sound") then d:Destroy() end
	end
	for _, a in ipairs({ "Vehicle", "WarHP", "WarMaxHP", "HP" }) do m:SetAttribute(a, nil) end
	m:SetAttribute("Rocket", true)
	return m
end
return R
