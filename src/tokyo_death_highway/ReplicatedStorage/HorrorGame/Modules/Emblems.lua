--!nocheck
-- Emblems (ReplicatedStorage.HorrorGame.Modules, Dec 24 2026): one sewn emblem for each army, our own designs, no real flags.
-- Emblems.wear(rig, army) puts the patch on the left sleeve (R15 or R6). Emblems.ID[army] is the picture for menus, flags and posters.
local E = {}
E.ID = {
	Sakura = "rbxassetid://119885368172446", Union = "rbxassetid://140370197824265", Dragon = "rbxassetid://128056267560132",
	Federation = "rbxassetid://133359074980012", Great = "rbxassetid://125307234911843", Jade = "rbxassetid://139531404998553",
	Yomikawa = "rbxassetid://105047976267578", -- the shrine town: wish tablet, gate, moon on the river
}
-- (Jan 1 2027) the branches of each nation, and its flag as a flat picture (the cloth itself: FlagKit)
E.ORDER = { { "Army", "ARMY" }, { "Marines", "MARINES" }, { "Air", "AIR FORCE" }, { "Special", "SPECIAL FORCES" } }
E.BRANCH = {
	Sakura = { Army = E.ID.Sakura, Marines = "rbxassetid://100610561171574", Air = "rbxassetid://92322703553847", Special = "rbxassetid://110796280830981" },
	Federation = { Army = "rbxassetid://107684194190211", Marines = E.ID.Federation, Air = "rbxassetid://115103226557136", Special = "rbxassetid://78132730709466" },
	Jade = { Army = "rbxassetid://97345895939042", Marines = "rbxassetid://73445949188200", Air = E.ID.Jade, Special = "rbxassetid://113767142911134" },
	Union = { Army = "rbxassetid://99846085234959", Marines = E.ID.Union, Air = "rbxassetid://105283870760262", Special = "rbxassetid://124596632732564" },
	Dragon = { Army = E.ID.Dragon, Marines = "rbxassetid://127887646542694", Air = "rbxassetid://110982830629287", Special = "rbxassetid://83358404853614" },
	Great = { Army = "rbxassetid://135703247291721", Marines = "rbxassetid://112198615217049", Air = "rbxassetid://120647719967575", Special = E.ID.Great },
}
E.FLAG = { Sakura = "rbxassetid://96774833556337", Federation = "rbxassetid://115547603390484", Jade = "rbxassetid://94711490584828", Union = "rbxassetid://112502134401873", Dragon = "rbxassetid://99342916792456", Great = "rbxassetid://140376032661795" } -- the Noobians have none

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

-- (branches 1) Jan 1 2027

-- (flags 2) Jan 1 2027
