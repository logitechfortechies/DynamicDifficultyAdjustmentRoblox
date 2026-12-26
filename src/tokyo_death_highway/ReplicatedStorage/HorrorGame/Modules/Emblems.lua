--!nocheck
-- Emblems (ReplicatedStorage.HorrorGame.Modules, Dec 24 2026): one sewn emblem for each army, our own designs, no real flags.
-- Emblems.wear(rig, army) puts the patch on the left sleeve (R15 or R6). Emblems.ID[army] is the picture for menus, flags and posters.
local E = {}
E.ID = {
	Sakura = "rbxassetid://119885368172446", Union = "rbxassetid://140370197824265", Dragon = "rbxassetid://128056267560132",
	Federation = "rbxassetid://133359074980012", Great = "rbxassetid://125307234911843", Jade = "rbxassetid://139531404998553",
	Yomikawa = "rbxassetid://105047976267578", -- the shrine town: wish tablet, gate, moon on the river
}
function E.wear(rig, army)
	local id = E.ID[army]
	local arm = rig and (rig:FindFirstChild("LeftUpperArm") or rig:FindFirstChild("Left Arm"))
	if not id or not arm then return nil end
	local old = rig:FindFirstChild("ArmyEmblem") if old then old:Destroy() end
	local sleeve = rig:FindFirstChild("U_LeftUpperArm")
	local band = rig:FindFirstChild("U_LeftUpperArm_Band") ~= nil
	local s = arm.Size
	local r6 = arm.Name == "Left Arm"
	local side = band and s.Z * 0.42 or s.Z * 0.62
	local p = Instance.new("Part")
	p.Name = "ArmyEmblem"
	p.Size = Vector3.new(0.02, side, side)
	p.Transparency = 1
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Massless = false, false, false, false, false, true
	local d = Instance.new("Decal")
	d.Texture, d.Face = id, Enum.NormalId.Left
	d.Parent = p
	local out = (sleeve and sleeve.Size.X / 2 or s.X / 2 + 0.03) + 0.004
	local up = band and s.Y * 0.31 or (r6 and s.Y * 0.22 or s.Y * 0.1)
	p.CFrame = arm.CFrame * CFrame.new(-out, up, 0)
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1, w.Parent = arm, p, p
	p.Parent = rig
	return p
end
return E
