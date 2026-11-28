-- OwnKit (edit-time tool, Nov 21 2026): our own props and vehicles, modelled in Blender
-- (Tools\ward_kit\lobby_kit.py, which reuses ward_kit.py) and uploaded under Alex's account.
-- They replace the Toolbox models the lobby and the ward used (MapKit Humvee, T-walls, Hesco,
-- barrels, crates, pallets, plants, bollards, stepladder, camo net).
--
--   local OK = require(game.ServerStorage.OwnKit:Clone())
--   OK.buildAll()                 -- loads every piece into ServerStorage.OwnKitTemplates
--   OK.get("LK_TWall")            -- template (built on demand)
--   OK.vehicle("LK_HMV")          -- an HMV assembled for TravelClient (Root pivot on the ground,
--                                 -- Wheels.<id> parts with spinning "Parts", headlight "Beam"s)
--
-- Piece space: origin on the ground at the footprint centre, front = -Z. Visual MeshParts never
-- collide or take raycasts; invisible "Collider" boxes from the Blender manifest do. MarketBuilder
-- and QueuePadBuilder look here first and fall back to MapKit.

local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")

local OK = {}
local M = Enum.Material
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

OK.DATA = {
	LK_Barrel = { id = 121981770485846, colliders = { {p = {0, 1.55, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {2.2, 3.1, 2.2}} }, anchors = {  } },
	LK_Bollard = { id = 127681778334121, colliders = { {p = {0, 2.5, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {0.7, 5, 0.7}} }, anchors = {  } },
	LK_CamoNet = { id = 79440312957643, colliders = { {p = {0, 0.1, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {0.1, 0.1, 0.1}} }, anchors = {  } },
	LK_Crate = { id = 107409479888771, colliders = { {p = {0, 1.95, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {3.9, 3.9, 7.3}} }, anchors = {  } },
	LK_Drain = { id = 83067431558020, colliders = { {p = {0, 0.2, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {4, 0.4, 2}} }, anchors = {  } },
	LK_GuardRail = { id = 131466283604201, colliders = { {p = {0, 1.55, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {5.4, 3.1, 0.5}} }, anchors = {  } },
	LK_HMV = { id = 139149725276354, colliders = { {p = {0, 5.3, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {9.4, 8.4, 21.9}} }, anchors = { {kind = "Wheel", p = {3.85, 2.25, -6.9}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {1.7, 4.5, 4.5}, id = "FL", side = -1}, {kind = "Wheel", p = {-3.85, 2.25, -6.9}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {1.7, 4.5, 4.5}, id = "FR", side = 1}, {kind = "Wheel", p = {3.85, 2.25, 6.2}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {1.7, 4.5, 4.5}, id = "RL", side = -1}, {kind = "Wheel", p = {-3.85, 2.25, 6.2}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {1.7, 4.5, 4.5}, id = "RR", side = 1}, {kind = "Headlight", p = {3.25, 5, -11.3}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {0.5, 0.5, 0.5}, side = -1}, {kind = "Headlight", p = {-3.25, 5, -11.3}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {0.5, 0.5, 0.5}, side = 1} } },
	LK_HMV_Wheel = { id = 125834312726845, colliders = { {p = {0, 0, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {1.7, 4.5, 4.5}} }, anchors = {  } },
	LK_Hesco = { id = 89073486243444, colliders = { {p = {0, 2.5, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {5, 5, 5}} }, anchors = {  } },
	LK_LampBollard = { id = 115211300228623, colliders = { {p = {0, 1.9, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {0.6, 3.8, 0.6}} }, anchors = { {kind = "Light", p = {0, 3.55, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {0.4, 0.4, 0.4}} } },
	LK_Pallet = { id = 116170203333279, colliders = { {p = {0, 0.25, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {3.7, 0.5, 4.3}} }, anchors = {  } },
	LK_Plant = { id = 74772127787500, colliders = { {p = {0, 0.75, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {1.6, 1.5, 1.6}} }, anchors = {  } },
	LK_Stepladder = { id = 102469013741031, colliders = { {p = {0, 4.3, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {2.4, 8.6, 6}} }, anchors = {  } },
	LK_TWall = { id = 105009016804288, colliders = { {p = {0, 6.65, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {6, 13.3, 1.2}}, {p = {0, 0.75, 0}, r = {1, 0, 0, 0, 1, 0, 0, 0, 1}, s = {6, 1.5, 4.5}} }, anchors = {  } },
}

-- group -> { material, colour, transparency?, castShadow? }
OK.STYLE = {
	OD = { M.Metal, rgb(84, 94, 64) }, ODDark = { M.Metal, rgb(54, 60, 42) }, Canvas = { M.Fabric, rgb(98, 98, 74) },
	Chassis = { M.Metal, rgb(30, 30, 30) }, Tyre = { M.Rubber, rgb(22, 22, 22) }, Rim = { M.Metal, rgb(64, 72, 48) },
	Chrome = { M.Metal, rgb(165, 166, 170) }, HeadLamp = { M.Glass, rgb(250, 245, 222), 0.15 }, Amber = { M.SmoothPlastic, rgb(255, 140, 12) },
	TailLamp = { M.SmoothPlastic, rgb(190, 22, 12) }, Plate = { M.SmoothPlastic, rgb(236, 236, 230) }, Seat = { M.Fabric, rgb(28, 28, 26) },
	Strap = { M.Fabric, rgb(34, 34, 26) }, Glass = { M.Glass, rgb(70, 90, 100), 0.35, false }, Core = { M.SmoothPlastic, rgb(10, 10, 12), 0, false },
	ConcreteT = { M.Concrete, rgb(152, 150, 142) }, ConcreteDark = { M.Concrete, rgb(92, 92, 90) }, Rebar = { M.CorrodedMetal, rgb(112, 62, 36) },
	Stencil = { M.SmoothPlastic, rgb(230, 225, 205) }, DrumPaint = { M.Metal, rgb(54, 72, 86) }, Rust = { M.CorrodedMetal, rgb(104, 48, 22) },
	Steel = { M.Metal, rgb(118, 120, 124) }, WoodCrate = { M.Wood, rgb(118, 94, 58) }, WoodPale = { M.WoodPlanks, rgb(172, 142, 100) },
	Rope = { M.Fabric, rgb(142, 124, 86) }, Reflect = { M.SmoothPlastic, rgb(245, 192, 26) }, Net = { M.Fabric, rgb(44, 56, 32), 0, true },
	NetLeaf = { M.Fabric, rgb(68, 76, 40) }, Pot = { M.SmoothPlastic, rgb(142, 74, 46) }, Soil = { M.Ground, rgb(44, 30, 20) },
	Leaf = { M.Grass, rgb(46, 90, 38) }, LeafLight = { M.Grass, rgb(78, 116, 48) }, Alu = { M.Metal, rgb(186, 188, 192) },
	Sand = { M.Fabric, rgb(160, 142, 104) }, Wire = { M.Metal, rgb(72, 72, 70) }, BollardPaint = { M.Metal, rgb(34, 34, 36) },
	Rubber = { M.Rubber, rgb(14, 14, 14) }, Wood = { M.Wood, rgb(108, 74, 42) },
}

local function templates()
	local f = ServerStorage:FindFirstChild("OwnKitTemplates")
	if not f then
		f = Instance.new("Folder")
		f.Name = "OwnKitTemplates"
		f.Parent = ServerStorage
	end
	return f
end

local function cf(p, r)
	return CFrame.new(p[1], p[2], p[3], r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9])
end

function OK.build(name)
	local def = assert(OK.DATA[name], "no piece " .. tostring(name))
	local loaded = InsertService:LoadAsset(def.id)
	local meshes, marks = {}, {}
	for _, d in ipairs(loaded:GetDescendants()) do
		if d:IsA("MeshPart") then
			local base = d.Name:gsub("%.%d+$", "")
			local mk = base:match("_(Mark%a+)$")
			if mk then marks[mk] = d else table.insert(meshes, d) end
		end
	end
	assert(marks.MarkO and marks.MarkUp and marks.MarkFwd, name .. ": markers missing")
	local o = marks.MarkO.Position
	local up = marks.MarkUp.Position - o
	local fwd = marks.MarkFwd.Position - o
	local scale = up.Magnitude / 10
	local frame = CFrame.fromMatrix(o, up.Unit:Cross(-fwd.Unit), up.Unit, -fwd.Unit)

	local model = Instance.new("Model")
	model.Name = name
	model:SetAttribute("OwnKit", name)
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(0.2, 0.2, 0.2)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide, root.CanQuery, root.CanTouch = false, false, false
	root.CFrame = CFrame.new()
	root.Parent = model
	local vis = Instance.new("Folder")
	vis.Name = "Visual"
	vis.Parent = model
	local missing = {}
	for _, mp in ipairs(meshes) do
		local base = mp.Name:gsub("%.%d+$", "")
		local group = base:sub(#name + 2)
		local key = group:gsub("%d+$", "")
		local rel = frame:ToObjectSpace(mp.CFrame)
		if math.abs(scale - 1) > 1e-3 then
			mp.Size = mp.Size / scale
			rel = CFrame.new(rel.Position / scale) * rel.Rotation
		end
		mp.CFrame = rel
		mp.PivotOffset = CFrame.new()
		mp.Name = group
		mp.Anchored = true
		mp.CanCollide, mp.CanQuery, mp.CanTouch = false, false, false
		mp.Massless = true
		mp.RenderFidelity = Enum.RenderFidelity.Automatic
		mp.CollisionFidelity = Enum.CollisionFidelity.Box
		local st = OK.STYLE[key]
		if not st then missing[key] = true st = { M.SmoothPlastic, rgb(160, 160, 160) } end
		mp.Material = st[1]
		mp.Color = st[2]
		mp.Transparency = st[3] or 0
		mp.CastShadow = st[4] ~= false
		mp.Parent = vis
	end
	for i, c in ipairs(def.colliders) do
		local p = Instance.new("Part")
		p.Name = "Collider"
		p.Size = Vector3.new(c.s[1], c.s[2], c.s[3])
		p.CFrame = cf(c.p, c.r)
		p.Transparency = 1
		p.Anchored = true
		p.CanCollide = true
		p.CanQuery = true
		p.CanTouch = false
		p.Parent = model
	end
	for _, a in ipairs(def.anchors) do
		local at = Instance.new("Attachment")
		at.Name = a.kind .. (a.id and ("_" .. a.id) or "")
		at.CFrame = cf(a.p, a.r)
		at:SetAttribute("Kind", a.kind)
		at:SetAttribute("Size", Vector3.new(a.s[1], a.s[2], a.s[3]))
		if a.side then at:SetAttribute("Side", a.side) end
		at.Parent = root
	end
	for _, mk in pairs(marks) do mk:Destroy() end
	loaded:Destroy()
	model.PrimaryPart = root
	local f = templates()
	local old = f:FindFirstChild(name)
	if old then old:Destroy() end
	model.Parent = f
	local miss = {}
	for t in pairs(missing) do table.insert(miss, t) end
	return ("%s: %d meshes%s"):format(name, #meshes, #miss > 0 and (" (unstyled: " .. table.concat(miss, ", ") .. ")") or "")
end

function OK.get(name)
	local f = templates()
	local t = f:FindFirstChild(name)
	if not t and OK.DATA[name] then OK.build(name) t = f:FindFirstChild(name) end
	return t
end

function OK.buildAll()
	local out = {}
	for name in pairs(OK.DATA) do
		local ok, res = pcall(OK.build, name)
		table.insert(out, ok and res or ("ERR " .. name .. ": " .. tostring(res)))
		task.wait()
	end
	table.sort(out)
	return table.concat(out, "\n")
end

-- MapKit names the builders ask for -> our pieces
OK.ALIASES = {
	TWall = "LK_TWall", Hesco = "LK_Hesco", Barrel = "LK_Barrel", Bollard = "LK_Bollard", Crate = "LK_Crate",
	Pallet = "LK_Pallet", Plant = "LK_Plant", Stepladder = "LK_Stepladder", CamoNet = "LK_CamoNet",
	["Military/Humvee"] = "LK_HMV",
}
function OK.resolve(path) local n = OK.ALIASES[path] return n and OK.get(n) or nil end

-- an assembled vehicle (anchored, no seats): the body template plus a wheel clone at each Wheel
-- anchor, wrapped the way TravelClient drives it (Wheels.<id> BasePart with a "Parts" model
-- inside that turns; SpotLight "Beam"s on headlight attachments; PrimaryPart = Root on the ground)
function OK.vehicle(name, wheelName)
	local body = OK.get(name)
	local wheel = OK.get(wheelName or (name .. "_Wheel"))
	local m = body:Clone()
	local root = m.Root
	local wheels = Instance.new("Model")
	wheels.Name = "Wheels"
	wheels.Parent = m
	for _, at in ipairs(root:GetChildren()) do
		if at:IsA("Attachment") and at:GetAttribute("Kind") == "Wheel" then
			local hub = Instance.new("Part")
			hub.Name = at.Name:gsub("^Wheel_", "")
			hub.Size = at:GetAttribute("Size")
			hub.CFrame = root.CFrame * at.CFrame
			hub.Transparency = 1
			hub.Anchored = true
			hub.CanCollide, hub.CanQuery, hub.CanTouch = false, false, false
			hub.Parent = wheels
			local parts = Instance.new("Model")
			parts.Name = "Parts"
			parts.Parent = hub
			for _, mp in ipairs(wheel.Visual:GetChildren()) do
				local c = mp:Clone()
				c.CFrame = hub.CFrame * mp.CFrame
				c.Parent = parts
			end
		elseif at:IsA("Attachment") and at:GetAttribute("Kind") == "Headlight" then
			local s = Instance.new("SpotLight")
			s.Name = "Beam"
			s.Face = Enum.NormalId.Front
			s.Angle = 55
			s.Range = 40
			s.Brightness = 3
			s.Color = Color3.fromRGB(255, 240, 210)
			s.Shadows = true
			s.Enabled = false
			s.Parent = at
		end
	end
	m.PrimaryPart = root
	return m
end

return OK
