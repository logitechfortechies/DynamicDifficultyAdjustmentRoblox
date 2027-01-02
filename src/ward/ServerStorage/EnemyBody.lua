--!nocheck
-- EnemyBody (ServerStorage, Jan 2 2027, Alex: "zombie very different than human, effect of Kegare", "still they should look blocky, like roblox",
-- "maybe their eyes are glowing with red too", "make sure they all look Japanese", "take a look at their old UGC clothing").
-- The bodies of the infected: block heads, arms, backs and legs from Blender over the same R6 rig. The six limbs stay (hits, grabs, ragdoll, clips), they only go
-- invisible where a new piece covers them. Clothes, hair and gear of the catalog stay on the rest.
--   B.loadKit()            the three packs -> ServerStorage.KegareCorruption.KB_*
--   B.dress(rig, spec)     on a rig of EnemyCatalogBuilder       B.SPEC[variant]
--   B.buildAll(folder)     every template in the folder (the old ones go to ServerStorage.ZombiesBefore_blocks first)
local IS, SS = game:GetService("InsertService"), game:GetService("ServerStorage")
local V3, CF = Vector3.new, CFrame.new
local B = {}
B.RED = Color3.fromRGB(255, 26, 18)
B.PACKS = { -- what sits where in the file: 8 studs apart
	KBH = { id = 133928364669916, at = { head_kuchi = 0, head_rokuro = 8, head_hyaku = 16, head_wareta = 24 } },
	KBA = { id = 111628922067995, at = { arm_full = 0, arm_ext = 8, blade_ext = 16, leg_r = 24, leg_l = 32 } },
	KBB = { id = 129472616508293, at = { back_hump = 0, torso_husk = 8 } },
}
function B.loadKit()
	local kit = SS:FindFirstChild("KegareCorruption") or Instance.new("Folder") kit.Name, kit.Parent = "KegareCorruption", SS
	local log = {}
	for _, m in ipairs(kit:GetChildren()) do if m.Name:find("^KB_") then m:Destroy() end end
	for pk, def in pairs(B.PACKS) do
		local m = IS:LoadAssetVersion(IS:GetLatestAssetVersionAsync(def.id))
		local marks, parts = {}, {}
		for _, d in ipairs(m:GetDescendants()) do if d:IsA("MeshPart") then local n = d.Parent.Name:find("^KB") and d.Parent.Name or d.Name local k = n:match("_(Mark%a+)") if k then marks[k] = d else parts[#parts + 1] = { d, (n:gsub("%.%d+$", "")) } end end end
		assert(marks.MarkO and marks.MarkUp and marks.MarkFwd, pk .. ": no marks")
		local o = marks.MarkO.Position
		local up, fwd = marks.MarkUp.Position - o, marks.MarkFwd.Position - o
		local k = up.Magnitude / 10
		local frame = CFrame.fromMatrix(o, fwd.Unit:Cross(up.Unit), up.Unit, -fwd.Unit)
		for piece, x in pairs(def.at) do
			local old = kit:FindFirstChild("KB_" .. piece) if old then old:Destroy() end
			local g = Instance.new("Model") g.Name = "KB_" .. piece
			for _, q in ipairs(parts) do
				local d, n = q[1], q[2]
				local eye = n:match("__eye_(.+)$")
				if (eye or n:match("__(.+)$")) == piece then
					local p = d:Clone()
					local rel = frame:ToObjectSpace(d.CFrame)
					p.Size = d.Size / k
					p.CFrame = CF(rel.Position / k - V3(x, 0, 0)) * rel.Rotation
					p.Name = eye and "Head_Eye" or "KB_" .. piece
					p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = true, false, false, false, true
					p.PivotOffset = CFrame.identity
					p.RenderFidelity, p.CollisionFidelity = Enum.RenderFidelity.Automatic, Enum.CollisionFidelity.Box
					if eye then for _, c in ipairs(p:GetChildren()) do c:Destroy() end p.Material, p.Color, p.CastShadow = Enum.Material.Neon, B.RED, false end
					p.Parent = g
				end
			end
			g.Parent = kit
			log[#log + 1] = g.Name .. " " .. #g:GetChildren()
		end
		m:Destroy()
	end
	table.sort(log)
	return table.concat(log, ", ")
end

local LIMB = { head = "Head", torso = "Torso", hump = "Torso", armR = "Right Arm", armL = "Left Arm", legR = "Right Leg", legL = "Left Leg" }
-- arms (Alex: "match those so it looks like roblox arms, but like longer and claws"): claw / blade = the Roblox arm stays, with its sleeve, and goes on below it;
-- full = the whole arm is new (no clothes left)
local PIECE = { claw = { armR = "arm_ext", armL = "arm_ext" }, blade = { armR = "blade_ext", armL = "blade_ext" }, full = { armR = "arm_full", armL = "arm_full" }, thin = { legR = "leg_r", legL = "leg_l" } }
-- pivot = where the neck turns (on the torso), at = the middle of the head seen from there
B.HEAD = {
	kuchi = { pivot = V3(0, 1, 0), at = V3(0, 0.80, -0.20) },
	hyaku = { pivot = V3(0, 1, 0), at = V3(0, 0.55, -0.04) },
	wareta = { pivot = V3(0, 1, 0), at = V3(0, 0.62, -0.10) },
	rokuro = { pivot = V3(0, 1, 0.22), at = V3(0, 0.74, -1.72) }, -- the neck swings with it
}
B.SPEC = {
	Salaryman = { head = "kuchi", armR = "claw", hump = true },
	OfficeLady = { head = "kuchi", armR = "claw", armL = "claw" },
	Worker = { head = "wareta", armL = "claw", armR = "blade", bare = true },
	Clerk = { head = "hyaku", armR = "blade", legL = "thin" },
	Police = { head = "rokuro", armR = "claw", hump = true },
	Nurse = { head = "kuchi", armR = "claw", legL = "thin", drop = { "Hat" } },
	Elder = { head = "rokuro", armL = "claw", armR = "claw" },
	Doctor = { head = "wareta", armR = "claw", hump = true, bare = true },
	Maid = { head = "hyaku", armL = "claw", armR = "blade" },
	Runner = { head = "wareta", armR = "claw", armL = "claw", legR = "thin", legL = "thin", bare = true },
	Soldier = { armR = "claw", legR = "thin" }, -- the gas mask stays, red behind the glass
	Chef = { head = "hyaku", armR = "blade", hump = true },
	Tourist = { head = "wareta", armL = "claw", bare = true, shirt = 12557324723, pants = 12557348926 }, -- from the festival: yukata
	Courier = { head = "rokuro", armR = "claw", armL = "blade", legR = "thin", shirt = 93812444543895 }, -- the temple gardener: samue
	Drowned = { head = "kuchi", armR = "claw", armL = "claw" },
	Yakuza = { head = "kuchi", armL = "claw", legR = "thin" },
	Riot = { armR = "claw", legR = "thin" },
	Hazmat = { armL = "claw", shirt = 11799934038, pants = 11800220096 },
	Firefighter = { head = "kuchi", armR = "claw", hump = true },
	Bride = { head = "rokuro", armR = "claw", armL = "claw" },
	Miko = { from = "OfficeLady", head = "kuchi", armR = "claw", armL = "claw", shirt = 78903872115573, pants = 95556383372675 },
	Monk = { from = "Salaryman", head = "wareta", armR = "blade", armL = "claw", hump = true, bare = true, shirt = 4812142326, pants = 14542703336 },
	Screamer = { armR = "claw", armL = "claw" }, -- keeps her mask
	Gaki = { husk = true, head = "rokuro", armR = "full", armL = "full", hump = true }, -- the hungry ghost: thin neck, empty belly
	-- only on the Highway
	Trucker = { head = "kuchi", armR = "claw", armL = "blade" },
	Bosozoku = { head = "wareta", armR = "claw", armL = "claw", bare = true },
	Racer = { armR = "claw", armL = "claw", legR = "thin" },
	-- those who have been infected the longest: nothing of a person left (mukuro = the empty shell)
	Mukuro1 = { husk = true, head = "kuchi", armR = "full", armL = "full", type = "Ganado" },
	Mukuro2 = { husk = true, head = "wareta", armR = "full", armL = "full", type = "Ganado" },
	Mukuro3 = { husk = true, head = "hyaku", armR = "full", armL = "full", type = "GanadoSprint" },
	Mukuro4 = { husk = true, head = "rokuro", armR = "full", armL = "full", hump = true, type = "GanadoSprint" },
}
local function weld(rig, limb, model, vis)
	local k = rig:GetScale()
	for _, s in ipairs(model:GetChildren()) do
		local p = s:Clone()
		p.Anchored = false
		p.Size = s.Size * k
		p.CFrame = limb.CFrame * (CF(s.Position * k) * s.CFrame.Rotation)
		local w = Instance.new("WeldConstraint") w.Part0, w.Part1, w.Parent = limb, p, p
		p.Parent = vis
	end
end
local function partOf(p) local w = p:FindFirstChildOfClass("WeldConstraint") return w and (w.Part0 ~= p and w.Part0 or w.Part1) end
local wear = {}
local function clothes(rig, spec) -- shirt and trousers of the catalog by their number
	if not (spec.shirt or spec.pants) then return end
	local key = tostring(spec.shirt) .. "/" .. tostring(spec.pants)
	local r = wear[key]
	if not r then
		local d = Instance.new("HumanoidDescription") d.Shirt, d.Pants = spec.shirt or 0, spec.pants or 0
		local ok, m = pcall(function() return game:GetService("Players"):CreateHumanoidModelFromDescription(d, Enum.HumanoidRigType.R6) end)
		if not ok then warn("[EnemyBody] " .. tostring(m)) return end
		r = { m:FindFirstChildOfClass("Shirt") and m:FindFirstChildOfClass("Shirt").ShirtTemplate, m:FindFirstChildOfClass("Pants") and m:FindFirstChildOfClass("Pants").PantsTemplate }
		wear[key] = r m:Destroy()
	end
	if spec.shirt and r[1] then local c = rig:FindFirstChildOfClass("Shirt") or Instance.new("Shirt") c.ShirtTemplate, c.Parent = r[1], rig end
	if spec.pants and r[2] then local c = rig:FindFirstChildOfClass("Pants") or Instance.new("Pants") c.PantsTemplate, c.Parent = r[2], rig end
end
local function hide(limb) limb.Transparency = 1 for _, d in ipairs(limb:GetChildren()) do if d:IsA("Decal") then d:Destroy() end end end
function B.dress(rig, spec)
	local kit = SS.KegareCorruption
	local vis = rig:FindFirstChild("AnomalyVisual") or Instance.new("Folder") vis.Name, vis.Parent = "AnomalyVisual", rig
	local function clear(limb, all) for _, p in ipairs(vis:GetChildren()) do if p:IsA("BasePart") and partOf(p) == limb and (all or p.Name:find("^KH_") or p.Name == "Head_Eye") and not p:GetAttribute("BulletShield") then p:Destroy() end end end
	local function gear(limb, want) -- catalog pieces on that limb
		for _, a in ipairs(rig:GetChildren()) do
			local h = a:IsA("Accessory") and a:FindFirstChild("Handle")
			local w = h and h:FindFirstChildOfClass("Weld")
			if w and (w.Part0 == limb or w.Part1 == limb) and want(a) then a:Destroy() end
		end
	end
	clothes(rig, spec)
	if spec.husk then
		for _, c in ipairs(rig:GetChildren()) do if c:IsA("Accessory") or c:IsA("Shirt") or c:IsA("Pants") or c:IsA("ShirtGraphic") then c:Destroy() end end
		vis:ClearAllChildren()
		for _, n in ipairs({ "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }) do if rig:FindFirstChild(n) then hide(rig[n]) end end
		weld(rig, rig.Torso, kit.KB_torso_husk, vis)
		for _, s in ipairs({ "legR", "legL" }) do if rig:FindFirstChild(LIMB[s]) then weld(rig, rig[LIMB[s]], kit["KB_" .. PIECE.thin[s]], vis) end end
	end
	if spec.head then
		local head, torso = rig.Head, rig.Torso
		clear(head) hide(head)
		if spec.bare then gear(head, function() return true end) end
		for _, t in ipairs(spec.drop or {}) do gear(head, function(a) return a.AccessoryType == Enum.AccessoryType[t] end) end
		local H, k = B.HEAD[spec.head], rig:GetScale()
		local neck = torso:FindFirstChild("Neck")
		local old = head.CFrame
		if neck then
			neck.C0 = CF(H.pivot * k) * neck.C0.Rotation
			neck.C1 = CF(-H.at * k) * neck.C1.Rotation
			head.CFrame = torso.CFrame * neck.C0 * neck.C1:Inverse()
		end
		local moved = head.CFrame * old:Inverse() -- hair and caps go with it
		for _, a in ipairs(rig:GetChildren()) do
			local h = a:IsA("Accessory") and a:FindFirstChild("Handle")
			local w = h and h:FindFirstChildOfClass("Weld")
			if w and (w.Part0 == head or w.Part1 == head) then h.CFrame = moved * h.CFrame end
		end
		weld(rig, head, kit["KB_head_" .. spec.head], vis)
	end
	for _, s in ipairs({ "armR", "armL", "legR", "legL" }) do
		local limb = rig:FindFirstChild(LIMB[s])
		if limb and spec[s] and not (spec.husk and s:find("leg")) then
			clear(limb)
			if spec[s] == "full" or s:find("leg") then hide(limb) end
			if s:find("leg") or spec[s] == "full" then gear(limb, function() return true end) end
			weld(rig, limb, kit["KB_" .. PIECE[spec[s]][s]], vis)
		end
	end
	if spec.hump then clear(rig.Torso) weld(rig, rig.Torso, kit.KB_back_hump, vis) end
	for _, p in ipairs(vis:GetChildren()) do -- the eyes of everybody
		if p.Name == "Head_Eye" then for _, c in ipairs(p:GetChildren()) do if c:IsA("SurfaceAppearance") then c:Destroy() end end p.Material, p.Color, p.Reflectance = Enum.Material.Neon, B.RED, 0 if p:IsA("MeshPart") then p.TextureID = "" end end
	end
	rig:SetAttribute("Body", spec.head or "masked")
	return rig
end
function B.buildAll(folder)
	local keep = SS:FindFirstChild("ZombiesBefore_blocks")
	if not keep then keep = Instance.new("Folder") keep.Name = "ZombiesBefore_blocks" for _, m in ipairs(folder:GetChildren()) do m:Clone().Parent = keep end keep.Parent = SS end
	local log = {}
	for name, spec in pairs(B.SPEC) do
		local src = keep:FindFirstChild("Anom_" .. (spec.from or spec.husk and name:find("^Mukuro") and "Salaryman" or name))
		if src then
			local rig = src:Clone()
			rig.Name = "Anom_" .. name
			if spec.type then rig.Type.Value = spec.type end
			rig:SetAttribute("Anomaly", name)
			B.dress(rig, spec)
			local old = folder:FindFirstChild(rig.Name) if old then old:Destroy() end
			rig.Parent = folder
			log[#log + 1] = name
		else log[#log + 1] = "-- no " .. name end
	end
	for _, n in ipairs({ "Brute" }) do -- these keep their shape, only the eyes change
		local m = folder:FindFirstChild("Anom_" .. n) if m then B.dress(m, {}) log[#log + 1] = n .. " (eyes)" end
	end
	local c, src = folder:FindFirstChild("Anom_Crawler"), keep:FindFirstChild("Anom_Crawler")
	if c and src then local rig = src:Clone() B.dress(rig, { husk = true, head = "kuchi", armR = "full", armL = "full" }) c:Destroy() rig.Parent = folder log[#log + 1] = "Crawler" end
	table.sort(log)
	return table.concat(log, ", ")
end
return B
