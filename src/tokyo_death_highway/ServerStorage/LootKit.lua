-- LootKit (edit-time tool, Nov 20 2026)
--
-- High-poly loot containers from the Blender export (Tools\vehicles\loot_kit.py ->
-- Assets\Props\Vehicles\TLN_Loot.fbx, asset 70752717133573, one baked "Loot" texture set).
--   build()    -> ServerStorage.LootTemplates: Loot_Relief, Loot_FirstAid, Loot_RifleCase,
--                 Loot_AmmoCan, Loot_Locker, Loot_Safe, Loot_Clipboard, Loot_Duffel
--   replace()  -> swaps the old oversized crates in Workspace.LootContainers for these,
--                 at human scale, backed against the nearest wall (old ones kept in
--                 ServerStorage._Replaced.LootContainers_v1)
--
-- Template layout (what LootService expects):
--   Model Loot_<Prop>   origin = floor point under the prop, front = -Z
--     Body   MeshPart (PrimaryPart: the prompt, the collision)
--     Door / Lid  Model (optional): PrimaryPart "Hinge" + attributes Kind="hinge",
--                 Axis (Vector3), Angle (degrees); LootService swings it open when searched
--
--   require(game.ServerStorage.LootKit:Clone()).build()
--   require(game.ServerStorage.LootKit:Clone()).replace()

local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")

local LK = {}
LK.ASSET = 70752717133573
-- image ids (colour, normal, roughness, metalness); decal ids in Tools\vehicles\vehicle_asset_ids.json
LK.TEX = { 104375351647839, 82847457545222, 97762855560254, 70855434047023 }

-- from Tools\vehicles\manifest\TLN_Loot.json (studs, Roblox space, relative to MarkO)
LK.PROPS = {
	Relief    = { origin = { 0.0, 0, 0 } },
	FirstAid  = { origin = { -10.4, 0, 0 }, Door = { pivot = { -11.32, 1.12, -0.64 }, axis = { 0, 1, 0 }, angle = 105 } },
	RifleCase = { origin = { -20.8, 0, 0 }, Lid = { pivot = { -20.8, 0.3, -0.28 }, axis = { -1, 0, 0 }, angle = -100 } },
	AmmoCan   = { origin = { -31.2, 0, 0 }, Lid = { pivot = { -31.2, 0.76, -0.48 }, axis = { -1, 0, 0 }, angle = -95 } },
	Locker    = { origin = { -41.6, 0, 0 }, Door = { pivot = { -42.84, 3.64, -2.044 }, axis = { 0, 1, 0 }, angle = 110 } },
	Safe      = { origin = { -52.0, 0, 0 }, Door = { pivot = { -52.82, 1.24, -1.84 }, axis = { 0, 1, 0 }, angle = 100 } },
	Clipboard = { origin = { -62.4, 0, 0 } },
	Duffel    = { origin = { -72.8, 0, 0 } },
}
-- which prop a loot table becomes (Supply alternates between the two)
LK.FOR_TABLE = { Supply = { "Relief", "AmmoCan" }, Medical = { "FirstAid" }, Weapon = { "RifleCase" },
	Armory = { "Locker" }, Evidence = { "Locker" } }
-- a wall-mounted prop is lifted this far off the floor when it backs onto a wall
LK.WALL_HEIGHT = { FirstAid = 3.4 }

local function v3(t) return Vector3.new(t[1], t[2], t[3]) end

local function folder()
	local f = ServerStorage:FindFirstChild("LootTemplates")
	if not f then
		f = Instance.new("Folder")
		f.Name = "LootTemplates"
		f.Parent = ServerStorage
	end
	return f
end

local function aabbOf(m)
	local mn, mx = Vector3.new(1e9, 1e9, 1e9), Vector3.new(-1e9, -1e9, -1e9)
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") and p.Transparency < 1 then
			local h = p.Size / 2
			for _, x in ipairs({ -1, 1 }) do for _, y in ipairs({ -1, 1 }) do for _, z in ipairs({ -1, 1 }) do
				local v = p.CFrame * Vector3.new(h.X * x, h.Y * y, h.Z * z)
				mn = mn:Min(v); mx = mx:Max(v)
			end end end
		end
	end
	return mn, mx
end

function LK.build()
	local loaded = InsertService:LoadAsset(LK.ASSET)
	local meshes, marks = {}, {}
	for _, d in ipairs(loaded:GetDescendants()) do
		if d:IsA("MeshPart") then
			local base = d.Name:gsub("%.%d+$", "")
			local mk = base:match("_(Mark%a+)$")
			if mk then marks[mk] = d else table.insert(meshes, d) end
		end
	end
	assert(marks.MarkO and marks.MarkUp and marks.MarkFwd, "TLN_Loot: markers missing")
	local o = marks.MarkO.Position
	local up = marks.MarkUp.Position - o
	local fwd = marks.MarkFwd.Position - o
	local scale = up.Magnitude / 10
	local frame = CFrame.fromMatrix(o, up.Unit:Cross(-fwd.Unit), up.Unit, -fwd.Unit)

	local models = {}
	local out = {}
	for _, mp in ipairs(meshes) do
		local base = mp.Name:gsub("%.%d+$", "")
		local pn = base:match("^TLN_Loot_(%w+)_Loot%d*$") or base:match("^TLN_Loot_(%w+)_%a+%d*$")
		local prop, piece
		for name in pairs(LK.PROPS) do
			if pn and pn:sub(1, #name) == name then prop, piece = name, pn:sub(#name + 1) end
		end
		if prop then
			local spec = LK.PROPS[prop]
			local org = v3(spec.origin)
			local rel = frame:ToObjectSpace(mp.CFrame)
			if math.abs(scale - 1) > 1e-3 then
				mp.Size = mp.Size / scale
				rel = CFrame.new(rel.Position / scale) * rel.Rotation
			end
			mp.CFrame = CFrame.new(-org) * rel
			mp.Anchored = true
			mp.Material = Enum.Material.SmoothPlastic
			mp.Color = Color3.new(1, 1, 1)
			mp.CastShadow = true
			local sa = Instance.new("SurfaceAppearance")
			sa.ColorMap = "rbxassetid://" .. LK.TEX[1]
			sa.NormalMap = "rbxassetid://" .. LK.TEX[2]
			sa.RoughnessMap = "rbxassetid://" .. LK.TEX[3]
			sa.MetalnessMap = "rbxassetid://" .. LK.TEX[4]
			sa.Parent = mp
			local m = models[prop]
			if not m then
				m = Instance.new("Model")
				m.Name = "Loot_" .. prop
				m:SetAttribute("LootProp", prop)
				models[prop] = m
			end
			if piece == "Body" then
				mp.Name = "Body"
				mp.CanCollide = true
				mp.CanQuery = true
				mp.CanTouch = false
				mp.Parent = m
				m.PrimaryPart = mp
			else
				local hd = spec[piece]
				mp.Name = "Mesh"
				mp.CanCollide = false
				mp.CanQuery = false
				mp.CanTouch = false
				local hm = Instance.new("Model")
				hm.Name = piece -- "Door" / "Lid"
				local hinge = Instance.new("Part")
				hinge.Name = "Hinge"
				hinge.Size = Vector3.new(0.2, 0.2, 0.2)
				hinge.Transparency = 1
				hinge.Anchored = true
				hinge.CanCollide = false
				hinge.CanQuery = false
				hinge.CanTouch = false
				hinge.CFrame = CFrame.new(hd and (v3(hd.pivot) - org) or mp.Position)
				hinge.Parent = hm
				hm.PrimaryPart = hinge
				hm:SetAttribute("Kind", "hinge")
				if hd then
					hm:SetAttribute("Axis", v3(hd.axis))
					hm:SetAttribute("Angle", hd.angle)
				end
				mp.Parent = hm
				hm.Parent = m
			end
		else
			mp:Destroy()
		end
	end
	for _, mk in pairs(marks) do mk:Destroy() end
	loaded:Destroy()
	local f = folder()
	for prop, m in pairs(models) do
		local oldT = f:FindFirstChild(m.Name)
		if oldT then oldT:Destroy() end
		-- the FBX import leaves each mesh's PivotOffset at its object origin (the prop's place
		-- in the export row): the template's pivot must be its own floor point instead
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") then d.PivotOffset = CFrame.new() end
		end
		m.PrimaryPart.PivotOffset = m.PrimaryPart.CFrame:Inverse()
		for _, hm in ipairs(m:GetChildren()) do
			if hm:IsA("Model") and hm.PrimaryPart then hm.PrimaryPart.PivotOffset = CFrame.new() end
		end
		m.Parent = f
		-- how far the mesh reaches behind the origin (+Z): placement backs it off the wall by this
		local _, mx = aabbOf(m)
		m:SetAttribute("BackZ", math.max(0, mx.Z))
		local cf, size = m:GetBoundingBox()
		table.insert(out, ("%s size=(%.1f, %.1f, %.1f) centre=(%.1f, %.1f, %.1f) parts=%d"):format(m.Name, size.X, size.Y, size.Z, cf.X, cf.Y, cf.Z, #m:GetChildren()))
	end
	table.sort(out)
	return table.concat(out, "\n")
end


-- Swap the old oversized crates for the high-poly props, backed against the nearest wall.
local REPLACE = { SupplyCrate = true, MedCabinet = true, WeaponCase = true }
local SEARCH = 40 -- studs: how far to look for a wall (the old crates sat in the street)


function LK.replace()
	local templates = ServerStorage:FindFirstChild("LootTemplates")
	assert(templates, "run LK.build() first")
	local folder = workspace:WaitForChild("LootContainers")
	local stash = ServerStorage:FindFirstChild("_Replaced") or Instance.new("Folder")
	stash.Name = "_Replaced"
	stash.Parent = ServerStorage
	local old = stash:FindFirstChild("LootContainers_v1") or Instance.new("Folder")
	old.Name = "LootContainers_v1"
	old.Parent = stash

	local ignore = { folder }
	for _, n in ipairs({ "Items", "Enemies", "Allies", "Vehicles", "DroppedBags", "ExtractionPoints" }) do
		local f = workspace:FindFirstChild(n)
		if f then table.insert(ignore, f) end
	end
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.FilterDescendantsInstances = ignore
	ray.RespectCanCollide = true
	local over = OverlapParams.new()
	over.FilterType = Enum.RaycastFilterType.Exclude
	over.RespectCanCollide = true

	local rng = Random.new(20261120)
	local report = { wall = 0, open = 0, moved = 0 }
	local supplyFlip = false
	for _, m in ipairs(folder:GetChildren()) do
		if m:IsA("Model") and REPLACE[m.Name] and not m:GetAttribute("WardSecretProp") then
			local tableName = m:GetAttribute("LootTable") or "Supply"
			local choices = LK.FOR_TABLE[tableName] or { "Relief" }
			local prop = choices[1]
			if #choices > 1 then supplyFlip = not supplyFlip; prop = choices[supplyFlip and 1 or 2] end
			local tpl = templates:FindFirstChild("Loot_" .. prop)
			local pos = m:GetPivot().Position
			local down = workspace:Raycast(pos + Vector3.new(0, 4, 0), Vector3.new(0, -40, 0), ray)
			local ground = down and down.Position or pos
			local c = tpl:Clone()
			over.FilterDescendantsInstances = { c, folder, table.unpack(ignore) }
			local function fits(cf)
				c:PivotTo(cf)
				local mn, mx = aabbOf(c)
				local centre = (mn + mx) / 2
				local size = (mx - mn) * 0.86
				return #workspace:GetPartBoundsInBox(CFrame.new(centre + Vector3.new(0, 0.12, 0)), size, over) == 0
			end
			-- walls around the spot, nearest first
			local hits = {}
			for k = 0, 35 do
				local a = math.rad(k * 10)
				local dir = Vector3.new(math.cos(a), 0, math.sin(a))
				local h = workspace:Raycast(ground + Vector3.new(0, 2.5, 0), dir * SEARCH, ray)
				if h and math.abs(h.Normal.Y) < 0.2 then
					local inst = h.Instance
					local big = inst:IsA("Terrain") or math.max(inst.Size.X, inst.Size.Y, inst.Size.Z) >= 6
					if big then table.insert(hits, h) end
				end
			end
			if #hits == 0 then
				-- nothing close: look further out (these crates sat in parks and wide streets)
				for k = 0, 35 do
					local a = math.rad(k * 10)
					local dir = Vector3.new(math.cos(a), 0, math.sin(a))
					local h = workspace:Raycast(ground + Vector3.new(0, 2.5, 0), dir * 90, ray)
					if h and math.abs(h.Normal.Y) < 0.2 then
						local inst = h.Instance
						if inst:IsA("Terrain") or math.max(inst.Size.X, inst.Size.Y, inst.Size.Z) >= 6 then table.insert(hits, h) end
					end
				end
			end
			table.sort(hits, function(x, y) return x.Distance < y.Distance end)
			local placed = false
			for _, h in ipairs(hits) do
				local n = Vector3.new(h.Normal.X, 0, h.Normal.Z).Unit
				local at = h.Position + n * (0.06 + (tpl:GetAttribute("BackZ") or 0))
				local fl = workspace:Raycast(Vector3.new(at.X, ground.Y + 3, at.Z) + n * 0.5, Vector3.new(0, -8, 0), ray)
				-- (the floor by the wall may be a kerb or a step above the street)
				if fl and math.abs(fl.Position.Y - ground.Y) < 4 then
					local base = Vector3.new(at.X, fl.Position.Y + (LK.WALL_HEIGHT[prop] or 0), at.Z)
					local cf = CFrame.lookAt(base, base + n)
					if fits(cf) then placed = true; report.wall += 1; c:SetAttribute("OnWall", true); break end
				end
			end
			if not placed then
				local cf = CFrame.new(ground) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
				c:PivotTo(cf)
				report.open += 1
			end
			for k, v in pairs(m:GetAttributes()) do
				if k ~= "Reskinned" then c:SetAttribute(k, v) end
			end
			c:SetAttribute("LootProp", prop)
			c:SetAttribute("MapPos", c:GetPivot().Position)
			c:SetAttribute("ReplacedFrom", m.Name)
			report.moved += (c:GetPivot().Position - pos).Magnitude
			c.Name = "Loot_" .. prop
			m.Parent = old
			c.Parent = folder
		end
	end
	return ("%d against walls, %d in the open, average move %.1f studs"):format(report.wall, report.open, report.moved / math.max(1, report.wall + report.open))
end
return LK
