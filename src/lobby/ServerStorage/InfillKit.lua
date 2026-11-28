--!nocheck
-- InfillKit: part-built building kit for the Shimokawa ward infill (Nov 2026).
-- The ward is scaled x1.5; an R6 character is 5.5 studs tall.
-- Conventions: each building has a local frame with origin on the ground at the footprint centre,
-- local -Z = the front (the side that faces the street), +Y up. Positions passed to the builder
-- are local; B.cf maps them to the world.
local K = {}
K.FLOOR = 13
K.GROUND = 15

local M = Enum.Material
K.M = M
local rgb = Color3.fromRGB
K.C = {
	tileBeige = rgb(196, 182, 156), tileCream = rgb(222, 214, 194), tileBrown = rgb(124, 90, 70),
	tileGrey = rgb(150, 150, 146), concrete = rgb(166, 164, 158), darkConc = rgb(104, 104, 100),
	plaster = rgb(232, 228, 216), white = rgb(236, 236, 230), offWhite = rgb(214, 212, 202),
	glass = rgb(40, 50, 60), glassLit = rgb(132, 96, 52), glassCold = rgb(92, 112, 110),
	glassShop = rgb(150, 186, 200), curtain = rgb(178, 166, 140),
	alu = rgb(176, 178, 180), rail = rgb(196, 198, 196), steel = rgb(84, 88, 92), rust = rgb(118, 74, 50),
	shutter = rgb(156, 158, 156), wood = rgb(112, 78, 52), darkWood = rgb(60, 42, 30),
	roofTile = rgb(56, 60, 66), vermilion = rgb(196, 58, 36), jgsdf = rgb(84, 94, 64),
	navy = rgb(28, 44, 72), red = rgb(186, 30, 30), tape = rgb(226, 190, 40), black = rgb(24, 24, 26),
	green = rgb(46, 110, 70), blue = rgb(40, 90, 160), orange = rgb(222, 120, 30),
}
local C = K.C

-- lighting helpers for screenshots (night values are stored on Lighting as attributes)
function K.day()
	local L = game.Lighting
	L.ClockTime = 13; L.Brightness = 2.5; L.FogEnd = 100000; L.ExposureCompensation = 0
	local a = L:FindFirstChildOfClass("Atmosphere"); if a then a.Density = 0; a.Haze = 0 end
end
function K.night()
	local L = game.Lighting
	for _, k in ipairs({ "ClockTime", "Brightness", "FogEnd", "ExposureCompensation" }) do
		local v = L:GetAttribute("Night_" .. k); if v then L[k] = v end
	end
	local a = L:FindFirstChildOfClass("Atmosphere")
	if a then a.Density = L:GetAttribute("Night_AtmDensity") or a.Density; a.Haze = L:GetAttribute("Night_AtmHaze") or a.Haze end
end

function K.root()
	local r = workspace:FindFirstChild("Infill")
	if not r then r = Instance.new("Folder"); r.Name = "Infill"; r.Parent = workspace end
	return r
end

local tp = RaycastParams.new()
tp.FilterType = Enum.RaycastFilterType.Include
tp.FilterDescendantsInstances = { workspace.Terrain }
function K.groundAt(x, z)
	local r = workspace:Raycast(Vector3.new(x, 400, z), Vector3.new(0, -800, 0), tp)
	return r and r.Position.Y or 0
end

-- text width in "glyph units" (CJK = 1, latin ~0.62, space 0.32)
local function units(s)
	local u = 0
	for _, c in utf8.codes(s) do
		if c >= 0x2E80 then u += 1 elseif c == 32 then u += 0.28 elseif c >= 65 and c <= 90 then u += 0.64 else u += 0.55 end
	end
	return math.max(u, 0.5)
end
K.units = units

-- Put text lines on a part face. lines = { {text=, h=weight, color=, font=, vertical=, align=} }
-- TextSize is computed explicitly (TextScaled caps at 100 px and mis-measures CJK fallback fonts).
function K.text(part, face, lines, o)
	o = o or {}
	local sz = part.Size
	local W, H
	if face == Enum.NormalId.Front or face == Enum.NormalId.Back then W, H = sz.X, sz.Y
	elseif face == Enum.NormalId.Left or face == Enum.NormalId.Right then W, H = sz.Z, sz.Y
	else W, H = sz.X, sz.Z end
	local pad = o.pad or 0.07
	local iw, ih = W * (1 - 2 * pad), H * (1 - 2 * pad)
	local tot = 0
	for _, l in ipairs(lines) do tot += (l.h or 1) end
	local info, maxG = {}, 0
	for i, l in ipairs(lines) do
		local lh = ih * (l.h or 1) / tot
		local g
		if l.vertical then
			local n = utf8.len(l.text) or #l.text
			g = math.min(iw * 0.88, lh / (n * 1.06))
		else
			g = math.min(lh * 0.84, iw / (units(l.text) * 1.04))
		end
		g *= (l.scale or 1)
		info[i] = { lh = lh, g = g }
		maxG = math.max(maxG, g)
	end
	local pps = math.clamp(100 / maxG, 2, 100)
	local sg = Instance.new("SurfaceGui")
	sg.Name = "Text"
	sg.Face = face
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = pps
	sg.LightInfluence = o.glow and 0 or 1
	sg.Brightness = o.glow and (o.brightness or 1.4) or 1
	sg.MaxDistance = o.maxDist or 800
	sg.ClipsDescendants = true
	if o.panel then -- lightbox background (glows with the text when o.glow)
		local f = Instance.new("Frame")
		f.Name = "Panel"
		f.Size = UDim2.fromScale(1, 1)
		f.BorderSizePixel = 0
		f.BackgroundColor3 = o.panel
		f.Parent = sg
	 end
	local y = H * pad * pps
	for i, l in ipairs(lines) do
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromOffset(iw * pps, info[i].lh * pps)
		t.Position = UDim2.fromOffset(W * pad * pps, y)
		t.Font = l.font or o.font or Enum.Font.GothamBlack
		t.TextColor3 = l.color or o.color or C.black
		t.TextXAlignment = l.align or Enum.TextXAlignment.Center
		t.TextYAlignment = Enum.TextYAlignment.Center
		if l.vertical then
			local chars = {}
			for _, cp in utf8.codes(l.text) do table.insert(chars, utf8.char(cp)) end
			t.Text = table.concat(chars, "\n")
			t.LineHeight = 1.0
		else
			t.Text = l.text
		end
		t.TextSize = math.max(1, math.floor(info[i].g * pps))
		if l.stroke then t.TextStrokeTransparency = 0; t.TextStrokeColor3 = l.stroke end
		t.Parent = sg
		y += info[i].lh * pps
	end
	sg.Parent = part
	return sg
end

local B = {}
B.__index = B
K.B = B

-- o = { center = Vector3 (x, _, z), face = Vector3 front direction, W =, D = (footprint for ground sampling), y = optional floor }
function K.new(name, o)
	local root = K.root()
	local old = root:FindFirstChild(name)
	if old then old:Destroy() end
	local fwd = Vector3.new(o.face.X, 0, o.face.Z).Unit
	local c = Vector3.new(o.center.X, 0, o.center.Z)
	local look = CFrame.lookAt(c, c + fwd)
	local gmin, gmax = math.huge, -math.huge
	for i = 0, 6 do for k = 0, 6 do
		local p = look * Vector3.new(-o.W / 2 + o.W * i / 6, 0, -o.D / 2 + o.D * k / 6)
		local g = K.groundAt(p.X, p.Z)
		gmin = math.min(gmin, g); gmax = math.max(gmax, g)
	end end
	local gy = o.y or gmax
	local self = setmetatable({}, B)
	self.model = Instance.new("Model")
	self.model.Name = name
	self.model:SetAttribute("Infill", true)
	self.name = name
	self.cf = look + Vector3.new(0, gy, 0)
	self.gy, self.gmin, self.W, self.D = gy, gmin, o.W, o.D
	self.groups = {}
	self.rng = Random.new(o.seed or (#name * 7919 + math.floor(math.abs(c.X) + math.abs(c.Z))))
	self.count = 0
	return self
end

function B:done(attrs)
	for k, v in pairs(attrs or {}) do self.model:SetAttribute(k, v) end
	self.model:SetAttribute("Parts", self.count)
	self.model.WorldPivot = self.cf
	self.model.Parent = K.root()
	return self.model
end

function B:group(n)
	local g = self.groups[n]
	if not g then
		g = Instance.new("Folder"); g.Name = n; g.Parent = self.model; self.groups[n] = g
	end
	return g
end

local function toCF(p)
	if typeof(p) == "CFrame" then return p end
	return CFrame.new(p)
end
K.toCF = toCF

-- o: class, rot, collide, query, shadow, transp, refl, shape, name, group
function B:box(size, pos, col, mat, o)
	o = o or {}
	local p = Instance.new(o.class or "Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = self.cf * toCF(pos) * (o.rot or CFrame.identity)
	p.Color = col or C.concrete
	p.Material = mat or M.Concrete
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanTouch = false
	if o.collide == false then p.CanCollide = false end
	if o.query == false then p.CanQuery = false end
	if o.shadow == false then p.CastShadow = false end
	if o.transp then p.Transparency = o.transp end
	if o.refl then p.Reflectance = o.refl end
	if o.shape then p.Shape = o.shape end
	p.Name = o.name or "Part"
	p.Parent = self:group(o.group or "Shell")
	self.count += 1
	return p
end

-- axis-aligned box from local min/max corners
function B:aabb(x0, y0, z0, x1, y1, z1, col, mat, o)
	if x1 - x0 < 0.02 or y1 - y0 < 0.02 or z1 - z0 < 0.02 then return nil end
	return self:box(Vector3.new(x1 - x0, y1 - y0, z1 - z0), Vector3.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), col, mat, o)
end

-- vertical cylinder standing on base point p (local Vector3)
function B:vcyl(h, dia, p, col, mat, o)
	o = o or {}
	o.shape = Enum.PartType.Cylinder
	return self:box(Vector3.new(h, dia, dia), CFrame.new(p + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2), col, mat, o)
end
-- horizontal cylinder along local X of cf
function B:hcyl(len, dia, cf, col, mat, o)
	o = o or {}
	o.shape = Enum.PartType.Cylinder
	return self:box(Vector3.new(len, dia, dia), cf, col, mat, o)
end

-- walkable slab whose top surface runs along the line p0 -> p1 (local), width w
function B:ramp(p0, p1, w, col, mat, o)
	o = o or {}
	local th = o.t or 0.8
	local len = (p1 - p0).Magnitude
	local cf = CFrame.lookAt((p0 + p1) / 2, p1) * CFrame.new(0, -th / 2, 0)
	o.name = o.name or "Ramp"
	return self:box(Vector3.new(w, th, len), cf, col or C.concrete, mat or M.Concrete, o)
end

-- railing from p0 to p1 (local, base points), height h. Posts stay vertical on slopes.
function B:rail(p0, p1, h, o)
	o = o or {}
	local col = o.col or C.rail
	local mat = o.mat or M.Metal
	local len = (p1 - p0).Magnitude
	local dir = CFrame.lookAt(p0, p1)
	local function along(off, t, s)
		local cf = CFrame.new(Vector3.new(0, off, 0)) * dir * CFrame.new(0, 0, -len / 2)
		self:box(Vector3.new(t, s, len), cf, col, mat, { name = "Rail", group = o.group or "Detail", shadow = false })
	end
	along(h, 0.35, 0.3)
	if o.mid ~= false then along(h * 0.5, 0.22, 0.22) end
	local n = math.max(1, math.floor(len / (o.spacing or 6) + 0.5))
	for i = 0, n do
		if not (o.skipEnds and (i == 0 or i == n)) then
			local p = p0:Lerp(p1, i / n)
			self:box(Vector3.new(0.28, h, 0.28), p + Vector3.new(0, h / 2, 0), col, mat, { name = "Post", group = o.group or "Detail", shadow = false })
		end
	end
	if o.panel then -- solid infill panel (balcony / corridor parapet look)
		local cf = CFrame.new(Vector3.new(0, h * 0.45, 0)) * dir * CFrame.new(0, 0, -len / 2)
		self:box(Vector3.new(0.25, h * 0.8, len), cf, o.panelCol or col, o.panelMat or M.SmoothPlastic, { name = "RailPanel", group = o.group or "Detail", transp = o.panelTransp })
	end
end

-- Face frame of a rect {x0, x1, z0, z1}: X along the face left->right as seen from outside, Y up, Z = outward.
function B:faceCF(face, rect)
	local x0, x1, z0, z1 = rect[1], rect[2], rect[3], rect[4]
	local up = Vector3.yAxis
	local out, corner, len
	if face == "front" then out = -Vector3.zAxis; corner = Vector3.new(x1, 0, z0); len = x1 - x0
	elseif face == "back" then out = Vector3.zAxis; corner = Vector3.new(x0, 0, z1); len = x1 - x0
	elseif face == "left" then out = -Vector3.xAxis; corner = Vector3.new(x0, 0, z0); len = z1 - z0
	else out = Vector3.xAxis; corner = Vector3.new(x1, 0, z1); len = z1 - z0 end
	return CFrame.fromMatrix(corner, up:Cross(out), up, out), len
end

-- pick a weighted random kind: weights = { win = 6, curtain = 3, lit = 1 }
function B:pick(weights)
	local tot = 0
	for _, w in pairs(weights) do tot += w end
	local r = self.rng:NextNumber() * tot
	local keys = {}
	for k in pairs(weights) do table.insert(keys, k) end
	table.sort(keys)
	for _, k in ipairs(keys) do
		r -= weights[k]
		if r <= 0 then return k end
	end
	return keys[1]
end

-- Facade with real openings. s = { face, rect, y0, y1, t, col, mat, cols = {{u0,u1},...}, rows = {{v0,v1},...},
--   cell = function(ci, ri, col, row) -> kind[, v0, v1], u0, u1 (pier extent), inset, glassCol, sill, frameCol }
-- kinds: win, lit, cold, curtain, tape, board, shop, door, shutter, halfshutter, open, vent, solid/nil
function B:facade(s)
	local fcf, len = self:faceCF(s.face, s.rect)
	local t = s.t or 1
	local col, mat = s.col or C.concrete, s.mat or M.Concrete
	local function wall(u0, u1, v0, v1, nm)
		if u1 - u0 < 0.05 or v1 - v0 < 0.05 then return end
		self:box(Vector3.new(u1 - u0, v1 - v0, t), fcf * CFrame.new((u0 + u1) / 2, (v0 + v1) / 2, -t / 2), col, mat, { name = nm })
	end
	local cols = s.cols or {}
	local prev = s.u0 or 0
	for _, c in ipairs(cols) do
		wall(prev, c[1], s.y0, s.y1, "Pier")
		prev = c[2]
	end
	wall(prev, s.u1 or len, s.y0, s.y1, "Pier")
	for ci, c in ipairs(cols) do
		local y = s.y0
		for ri, r in ipairs(s.rows or {}) do
			local kind, v0, v1 = "win", r[1], r[2]
			if s.cell then
				local k2, a, b2 = s.cell(ci, ri, c, r)
				kind = k2; v0 = a or v0; v1 = b2 or v1
			end
			if kind and kind ~= "solid" then
				wall(c[1], c[2], y, v0, "Spandrel")
				self:opening(fcf, kind, c[1], c[2], v0, v1, t, s)
				y = v1
			end
		end
		wall(c[1], c[2], y, s.y1, "Spandrel")
	end
	return fcf, len
end

-- plain wall on a face (no openings)
function B:wall(face, rect, y0, y1, t, col, mat, o)
	local fcf, len = self:faceCF(face, rect)
	o = o or {}
	local u0, u1 = o.u0 or 0, o.u1 or len
	self:box(Vector3.new(u1 - u0, y1 - y0, t), fcf * CFrame.new((u0 + u1) / 2, (y0 + y1) / 2, -t / 2), col, mat, { name = o.name or "Wall", group = o.group })
	return fcf, len
end

function B:opening(fcf, kind, u0, u1, v0, v1, t, s)
	local w, h = u1 - u0, v1 - v0
	local cu, cv = (u0 + u1) / 2, (v0 + v1) / 2
	local inset = s.inset or math.min(t * 0.75, 0.8)
	local function at(dz) return fcf * CFrame.new(cu, cv, dz) end
	local glassy = { win = true, lit = true, cold = true, curtain = true, tape = true, board = true }
	if glassy[kind] then
		local gcol, gmat, nm = s.glassCol or C.glass, M.Glass, "Glass"
		if kind == "lit" then gcol, gmat, nm = s.litCol or C.glassLit, M.Neon, "LitGlass"
		elseif kind == "cold" then gcol, gmat, nm = C.glassCold, M.Neon, "LitGlass"
		elseif kind == "curtain" then gcol, gmat, nm = s.curtainCol or C.curtain, M.Fabric, "Curtain" end
		self:box(Vector3.new(w, h, 0.2), at(-inset), gcol, gmat, { name = nm, group = "Glass", refl = gmat == M.Glass and 0.18 or nil, shadow = false })
		if w > (s.mullionOver or 6.5) then
			self:box(Vector3.new(0.3, h, 0.3), at(-inset + 0.18), s.frameCol or C.alu, M.Metal, { name = "Mullion", group = "Glass", shadow = false })
		end
		if kind == "tape" then
			local d = math.sqrt(w * w + h * h)
			local a = math.atan2(h, w)
			self:box(Vector3.new(d * 0.92, 0.45, 0.1), fcf * CFrame.new(cu, cv, -inset + 0.16) * CFrame.Angles(0, 0, a), C.tape, M.SmoothPlastic, { name = "Tape", group = "Detail", shadow = false, collide = false })
			self:box(Vector3.new(d * 0.92, 0.45, 0.1), fcf * CFrame.new(cu, cv, -inset + 0.17) * CFrame.Angles(0, 0, -a), C.tape, M.SmoothPlastic, { name = "Tape", group = "Detail", shadow = false, collide = false })
		elseif kind == "board" then
			for i = -1, 1 do
				self:box(Vector3.new(w + 1.0, 1.0, 0.35), fcf * CFrame.new(cu, cv + i * h * 0.3, 0.18) * CFrame.Angles(0, 0, math.rad(self.rng:NextNumber(-8, 8))), C.wood, M.WoodPlanks, { name = "Board", group = "Detail", shadow = false })
			end
		end
		if s.sill ~= false then
			self:box(Vector3.new(w + 0.5, 0.35, 0.8), fcf * CFrame.new(cu, v0 - 0.17, 0.15), s.sillCol or C.alu, M.Metal, { name = "Sill", group = "Detail", shadow = false })
		end
	elseif kind == "shop" then
		self:box(Vector3.new(w, h, 0.25), at(-inset), C.glassShop, M.Glass, { name = "ShopGlass", group = "Glass", transp = 0.62 })
		self:box(Vector3.new(w, 0.45, 0.45), fcf * CFrame.new(cu, v1 - 0.22, -inset), C.alu, M.Metal, { name = "Transom", group = "Glass" })
		self:box(Vector3.new(w, 0.45, 0.45), fcf * CFrame.new(cu, v0 + 0.22, -inset), C.alu, M.Metal, { name = "Transom", group = "Glass" })
		local n = math.max(1, math.floor(w / 5.5 + 0.5))
		for i = 1, n - 1 do
			self:box(Vector3.new(0.35, h, 0.45), fcf * CFrame.new(u0 + w * i / n, cv, -inset), C.alu, M.Metal, { name = "Mullion", group = "Glass" })
		end
	elseif kind == "door" then
		self:box(Vector3.new(w, h, 0.4), at(-inset), s.doorCol or C.steel, M.Metal, { name = "Door", group = "Detail" })
		self:box(Vector3.new(0.3, 1.2, 0.5), fcf * CFrame.new(u1 - 0.9, v0 + 4.2, -inset + 0.3), C.alu, M.Metal, { name = "Handle", group = "Detail", shadow = false })
	elseif kind == "shutter" or kind == "halfshutter" then
		local sh = kind == "halfshutter" and h * 0.58 or h
		local scol = s.shutterCol or C.shutter
		self:box(Vector3.new(w, sh, 0.25), fcf * CFrame.new(cu, v1 - sh / 2, -0.4), scol, M.Metal, { name = "Shutter", group = "Detail" })
		local ribs = math.min(9, math.floor(sh / 1.4))
		for i = 1, ribs do
			self:box(Vector3.new(w, 0.18, 0.12), fcf * CFrame.new(cu, v1 - sh + sh * i / (ribs + 1), -0.24), scol:Lerp(C.black, 0.25), M.Metal, { name = "Rib", group = "Detail", shadow = false, collide = false, query = false })
		end
		self:box(Vector3.new(w + 0.6, 1.3, 1.1), fcf * CFrame.new(cu, v1 + 0.65, 0.25), scol, M.Metal, { name = "ShutterBox", group = "Detail" })
	elseif kind == "vent" then
		self:box(Vector3.new(w, h, 0.3), at(-inset), C.steel, M.DiamondPlate, { name = "Vent", group = "Detail" })
	elseif kind == "glassdoor" then
		self:box(Vector3.new(w, 0.5, 0.5), fcf * CFrame.new(cu, v1 - 0.25, -inset), C.alu, M.Metal, { name = "Transom", group = "Glass" })
		self:box(Vector3.new(0.4, h, 0.5), fcf * CFrame.new(u0 + 0.2, cv, -inset), C.alu, M.Metal, { name = "Jamb", group = "Glass" })
		self:box(Vector3.new(0.4, h, 0.5), fcf * CFrame.new(u1 - 0.2, cv, -inset), C.alu, M.Metal, { name = "Jamb", group = "Glass" })
	end
	-- "open": nothing
end

-- horizontal band proud of a face (floor lines, fascias)
function B:band(face, rect, y, h, depth, col, mat, o)
	local fcf, len = self:faceCF(face, rect)
	o = o or {}
	local ext = o.ext or depth
	return self:box(Vector3.new(len + ext * 2, h, depth), fcf * CFrame.new(len / 2, y + h / 2, depth / 2), col or C.offWhite, mat or M.Concrete, { name = o.name or "Band", group = "Detail", shadow = o.shadow })
end

-- coping cap along the top of the four walls of rect
function B:coping(rect, y, col, o)
	o = o or {}
	local x0, x1, z0, z1 = rect[1], rect[2], rect[3], rect[4]
	local w, e = o.w or 1.3, o.e or 0.25
	col = col or C.alu
	local mat = o.mat or M.Metal
	self:aabb(x0 - e, y, z0 - e, x1 + e, y + 0.35, z0 - e + w, col, mat, { name = "Coping", group = "Detail" })
	self:aabb(x0 - e, y, z1 + e - w, x1 + e, y + 0.35, z1 + e, col, mat, { name = "Coping", group = "Detail" })
	self:aabb(x0 - e, y, z0 - e + w, x0 - e + w, y + 0.35, z1 + e - w, col, mat, { name = "Coping", group = "Detail" })
	self:aabb(x1 + e - w, y, z0 - e + w, x1 + e, y + 0.35, z1 + e - w, col, mat, { name = "Coping", group = "Detail" })
end

-- flat slab (floor/ceiling/roof) inside rect
function B:slab(rect, yTop, t, col, mat, o)
	return self:aabb(rect[1], yTop - (t or 1), rect[3], rect[2], yTop, rect[4], col or C.darkConc, mat or M.Concrete, o or { name = "Slab" })
end

-- plinth under the whole footprint, from below the lowest ground to y top
function B:plinth(rect, top, col)
	local bottom = (self.gmin - self.gy) - 3
	return self:aabb(rect[1], bottom, rect[3], rect[2], top or 0.5, rect[4], col or C.darkConc, M.Concrete, { name = "Plinth" })
end

-- rooftop clutter on a flat roof at y: water tank, condensers, vents, antenna
function B:rooftop(rect, y, o)
	o = o or {}
	local x0, x1, z0, z1 = rect[1] + 3, rect[2] - 3, rect[3] + 3, rect[4] - 3
	local r = self.rng
	local g = "Roof"
	if o.tank ~= false then
		local tx = o.tankX or (x0 + (x1 - x0) * r:NextNumber(0.6, 0.8))
		local tz = o.tankZ or (z0 + (z1 - z0) * r:NextNumber(0.3, 0.7))
		o.avoid = o.avoid or {}
		table.insert(o.avoid, { tx - 6, tx + 6, tz - 5.5, tz + 5.5 })
		for _, dx in ipairs({ -3, 3 }) do for _, dz in ipairs({ -2.5, 2.5 }) do
			self:box(Vector3.new(0.5, 4, 0.5), Vector3.new(tx + dx, y + 2, tz + dz), C.steel, M.Metal, { name = "TankLeg", group = g, shadow = false })
		end end
		self:box(Vector3.new(8, 0.6, 7), Vector3.new(tx, y + 4.3, tz), C.steel, M.Metal, { name = "TankDeck", group = g })
		self:box(Vector3.new(7.4, 5.5, 6.4), Vector3.new(tx, y + 7.35, tz), o.tankCol or rgb(196, 206, 212), M.SmoothPlastic, { name = "WaterTank", group = g })
		for i = -2, 2 do
			self:box(Vector3.new(0.15, 5.5, 6.5), Vector3.new(tx + i * 1.48, y + 7.35, tz), rgb(170, 180, 186), M.SmoothPlastic, { name = "TankRib", group = g, shadow = false, collide = false })
		end
	end
	local avoid = o.avoid or {}
	if o.penthouse then
		local p = o.penthouse
		table.insert(avoid, { p[1] - p[3] / 2 - 2, p[1] + p[3] / 2 + 2, p[2] - p[4] / 2 - 2, p[2] + p[4] / 2 + 2 })
	end
	local function free(x, z)
		for _, a in ipairs(avoid) do
			if x > a[1] and x < a[2] and z > a[3] and z < a[4] then return false end
		end
		return true
	end
	local n = o.ac or 3
	for i = 1, n do
		local ax, az
		for _ = 1, 12 do
			ax = x0 + (x1 - x0) * r:NextNumber(0.05, 0.95)
			az = z0 + (z1 - z0) * r:NextNumber(0.1, 0.9)
			if free(ax, az) then break end
		end
		table.insert(avoid, { ax - 2.5, ax + 2.5, az - 2.5, az + 2.5 })
		local rot = CFrame.Angles(0, (r:NextInteger(0, 3)) * math.pi / 2, 0)
		self:box(Vector3.new(3.4, 2.6, 1.4), CFrame.new(ax, y + 1.3, az) * rot, C.offWhite, M.SmoothPlastic, { name = "ACUnit", group = g })
		self:box(Vector3.new(0.1, 1.9, 1.9), CFrame.new(ax, y + 1.3, az) * rot * CFrame.new(0.5, 0, -0.71) * CFrame.Angles(0, math.pi / 2, 0), C.black, M.SmoothPlastic, { name = "Fan", group = g, shape = Enum.PartType.Cylinder, shadow = false, collide = false })
	end
	if o.antenna ~= false then
		local ax, az = x0 + 2, z1 - 2
		self:vcyl(o.antennaH or 14, 0.35, Vector3.new(ax, y, az), C.alu, M.Metal, { name = "Antenna", group = g, shadow = false })
		for i = 1, 3 do
			self:box(Vector3.new(4 - i, 0.2, 0.2), Vector3.new(ax, y + 8 + i * 1.8, az), C.alu, M.Metal, { name = "AntennaBar", group = g, shadow = false, collide = false })
		end
	end
	if o.penthouse then
		local p = o.penthouse -- {x, z, w, d, h}
		self:aabb(p[1] - p[3] / 2, y, p[2] - p[4] / 2, p[1] + p[3] / 2, y + p[5], p[2] + p[4] / 2, o.penCol or C.concrete, M.Concrete, { name = "Penthouse", group = g })
		self:aabb(p[1] - p[3] / 2 - 0.3, y + p[5], p[2] - p[4] / 2 - 0.3, p[1] + p[3] / 2 + 0.3, y + p[5] + 0.5, p[2] + p[4] / 2 + 0.3, C.alu, M.Metal, { name = "PenthouseCap", group = g })
	end
end

-- sign panel. cf is local, panel's outward normal = +Z of cf. lines as for K.text.
function B:sign(w, h, cf, lines, o)
	o = o or {}
	local p = self:box(Vector3.new(w, h, o.depth or 0.5), cf, o.bg or C.white, o.mat or M.SmoothPlastic, { name = o.name or "Sign", group = "Signs", collide = o.collide, shadow = o.shadow })
	K.text(p, Enum.NormalId.Back, lines, o)
	if o.both then K.text(p, Enum.NormalId.Front, lines, o) end
	if o.frame then
		local fc = o.frameCol or C.alu
		local f = 0.35
		self:box(Vector3.new(w + f * 2, f, (o.depth or 0.5) + 0.2), cf * CFrame.new(0, h / 2 + f / 2, 0), fc, M.Metal, { name = "SignFrame", group = "Signs", shadow = false })
		self:box(Vector3.new(w + f * 2, f, (o.depth or 0.5) + 0.2), cf * CFrame.new(0, -h / 2 - f / 2, 0), fc, M.Metal, { name = "SignFrame", group = "Signs", shadow = false })
		self:box(Vector3.new(f, h, (o.depth or 0.5) + 0.2), cf * CFrame.new(-w / 2 - f / 2, 0, 0), fc, M.Metal, { name = "SignFrame", group = "Signs", shadow = false })
		self:box(Vector3.new(f, h, (o.depth or 0.5) + 0.2), cf * CFrame.new(w / 2 + f / 2, 0, 0), fc, M.Metal, { name = "SignFrame", group = "Signs", shadow = false })
	end
	return p
end

-- sign flat on a face: u, v = centre along the face, off = gap from wall
function B:faceSign(face, rect, u, v, w, h, lines, o)
	o = o or {}
	local fcf = self:faceCF(face, rect)
	return self:sign(w, h, fcf * CFrame.new(u, v, (o.depth or 0.5) / 2 + (o.off or 0)), lines, o)
end

-- projecting vertical sign (tate-kanban) at u along the face, from v0 to v1, sticking out `out` studs
function B:bladeSign(face, rect, u, v0, v1, out, lines, o)
	o = o or {}
	local fcf = self:faceCF(face, rect)
	local h = v1 - v0
	local cf = fcf * CFrame.new(u, (v0 + v1) / 2, 0.6 + out / 2) * CFrame.Angles(0, math.pi / 2, 0)
	o.both = true
	o.depth = o.depth or 1.2
	local p = self:sign(out, h, cf, lines, o)
	for _, vy in ipairs({ v0 + h * 0.15, v1 - h * 0.15 }) do
		self:box(Vector3.new(0.3, 0.3, 0.9), fcf * CFrame.new(u, vy, 0.4), C.steel, M.Metal, { name = "Bracket", group = "Signs", shadow = false })
	end
	return p
end

-- dim interior light (PointLight on an invisible part)
function B:light(pos, o)
	o = o or {}
	local p = self:box(Vector3.new(0.4, 0.4, 0.4), pos, C.white, M.SmoothPlastic, { name = "LightPoint", group = "Lights", transp = 1, collide = false, query = false, shadow = false })
	local l = Instance.new(o.surface and "SurfaceLight" or "PointLight")
	l.Brightness = o.brightness or 0.8
	l.Range = o.range or 18
	l.Color = o.color or rgb(255, 228, 190)
	l.Shadows = false
	l.Parent = p
	return p, l
end

-- fluorescent ceiling panel that glows (Neon) + optional light
function B:ceilingLamp(pos, len, o)
	o = o or {}
	self:box(Vector3.new(len or 4, 0.25, 0.9), pos, o.col or rgb(220, 232, 236), o.off and M.SmoothPlastic or M.Neon, { name = "Lamp", group = "Lights", collide = false, shadow = false })
	if o.light then self:light(pos - Vector3.new(0, 0.6, 0), { brightness = o.brightness or 0.7, range = o.range or 20, color = o.lightCol or rgb(225, 240, 245) }) end
end

-- generic rectangular shell helper: builds the four walls of rect between y0 and y1 with the given
-- facade specs per face (spec = facade table without face/rect/y0/y1, or "plain").
-- Side faces are shortened by the wall thickness so corners don't overlap.
function B:shell(rect, y0, y1, specs, o)
	o = o or {}
	local t = o.t or 1
	local side = { rect[1], rect[2], rect[3] + t, rect[4] - t }
	for _, face in ipairs({ "front", "back", "left", "right" }) do
		local sp = specs[face] or "plain"
		local r = (face == "left" or face == "right") and side or rect
		if sp == "plain" then
			self:wall(face, r, y0, y1, t, o.col or C.concrete, o.mat or M.Concrete)
		elseif sp ~= "none" then
			sp.face, sp.rect, sp.y0, sp.y1 = face, r, sp.y0 or y0, sp.y1 or y1
			sp.t = sp.t or t
			sp.col = sp.col or o.col
			sp.mat = sp.mat or o.mat
			self:facade(sp)
		end
	end
end

-- evenly spaced columns: n openings of width w spread over length len with margin m
function K.cols(len, n, w, m)
	m = m or 0
	local out = {}
	local step = (len - 2 * m) / n
	for i = 1, n do
		local c = m + step * (i - 0.5)
		table.insert(out, { c - w / 2, c + w / 2 })
	end
	return out
end

-- rows for storeys: first floor level y1, floor height fh, n floors, sill above floor, window height
function K.rows(y1, fh, n, sill, wh)
	local out = {}
	for i = 0, n - 1 do
		local f = y1 + i * fh
		table.insert(out, { f + sill, f + sill + wh })
	end
	return out
end

-- props --------------------------------------------------------------------------------------------
-- shelf unit with products; cf local, facing -Z of cf (front)
function B:shelf(cf, w, h, d, o)
	o = o or {}
	local col = o.col or C.offWhite
	local g = o.group or "Interior"
	self:box(Vector3.new(w, h, 0.3), cf * CFrame.new(0, h / 2, d / 2 - 0.15), col, M.SmoothPlastic, { name = "ShelfBack", group = g })
	self:box(Vector3.new(0.3, h, d), cf * CFrame.new(-w / 2 + 0.15, h / 2, 0), col, M.SmoothPlastic, { name = "ShelfSide", group = g })
	self:box(Vector3.new(0.3, h, d), cf * CFrame.new(w / 2 - 0.15, h / 2, 0), col, M.SmoothPlastic, { name = "ShelfSide", group = g })
	local levels = o.levels or 4
	local palette = o.palette or { rgb(200, 60, 50), rgb(240, 200, 60), rgb(60, 130, 200), rgb(240, 240, 235), rgb(80, 160, 90), rgb(230, 130, 40), rgb(150, 90, 160) }
	for i = 0, levels - 1 do
		local y = 0.4 + i * (h - 0.6) / levels
		self:box(Vector3.new(w - 0.6, 0.25, d), cf * CFrame.new(0, y, 0), col, M.SmoothPlastic, { name = "ShelfBoard", group = g, shadow = false })
		if o.products ~= false then
			local x = -w / 2 + 0.6
			while x < w / 2 - 1 do
				local pw = self.rng:NextNumber(0.8, 1.8)
				if x + pw > w / 2 - 0.5 then break end
				if self.rng:NextNumber() > (o.empty or 0.25) then
					local ph = self.rng:NextNumber(0.7, math.min(1.7, (h - 0.6) / levels - 0.3))
					local fallen = self.rng:NextNumber() < 0.08
					local pc = cf * CFrame.new(x + pw / 2, y + 0.12 + (fallen and 0.4 or ph / 2), self.rng:NextNumber(-0.3, 0.1))
					if fallen then pc *= CFrame.Angles(0, 0, math.pi / 2) end
					self:box(Vector3.new(pw, ph, d * 0.7), pc, palette[self.rng:NextInteger(1, #palette)], M.SmoothPlastic, { name = "Product", group = g, shadow = false, collide = false })
				end
				x += pw + self.rng:NextNumber(0.1, 0.6)
			end
		end
	end
end

-- table / desk: cf local at floor centre
function B:desk(cf, w, d, h, col, o)
	o = o or {}
	local g = o.group or "Interior"
	col = col or C.wood
	self:box(Vector3.new(w, 0.3, d), cf * CFrame.new(0, h - 0.15, 0), col, o.mat or M.Wood, { name = "Top", group = g })
	if o.solid then
		self:box(Vector3.new(w - 0.4, h - 0.3, d - 0.4), cf * CFrame.new(0, (h - 0.3) / 2, 0), o.baseCol or col, o.mat or M.Wood, { name = "Base", group = g })
	else
		for _, sx in ipairs({ -1, 1 }) do for _, sz in ipairs({ -1, 1 }) do
			self:box(Vector3.new(0.3, h - 0.3, 0.3), cf * CFrame.new(sx * (w / 2 - 0.4), (h - 0.3) / 2, sz * (d / 2 - 0.4)), o.legCol or C.steel, M.Metal, { name = "Leg", group = g, shadow = false })
		end end
	end
end

-- camp cot with a blanket (evacuation shelter)
function B:cot(cf, o)
	o = o or {}
	local g = o.group or "Interior"
	self:box(Vector3.new(2.8, 0.3, 7), cf * CFrame.new(0, 1.3, 0), o.col or rgb(70, 86, 70), M.Fabric, { name = "Cot", group = g })
	for _, sz in ipairs({ -3, 3 }) do
		self:box(Vector3.new(2.6, 1.2, 0.2), cf * CFrame.new(0, 0.6, sz), C.steel, M.Metal, { name = "CotLeg", group = g, shadow = false })
	end
	if o.blanket ~= false then
		local bc = o.blanketCol or ({ rgb(150, 60, 50), rgb(60, 80, 130), rgb(170, 150, 110), rgb(90, 110, 90) })[self.rng:NextInteger(1, 4)]
		self:box(Vector3.new(2.9, 0.35, 4), cf * CFrame.new(0, 1.6, 1.2) * CFrame.Angles(0, math.rad(self.rng:NextNumber(-6, 6)), 0), bc, M.Fabric, { name = "Blanket", group = g, shadow = false, collide = false })
	end
end

-- sandbag wall along local x from cf, length len, layers
function B:sandbags(cf, len, layers, o)
	o = o or {}
	local g = o.group or "Detail"
	local n = math.max(1, math.floor(len / 2.4))
	for l = 0, (layers or 3) - 1 do
		for i = 0, n - 1 do
			local x = -len / 2 + (i + 0.5 + (l % 2) * 0.5) * (len / n)
			if x < len / 2 then
				self:box(Vector3.new(2.3, 0.95, 1.4), cf * CFrame.new(x, 0.47 + l * 0.9, 0) * CFrame.Angles(0, math.rad(self.rng:NextNumber(-4, 4)), 0), rgb(150, 136, 104), M.Fabric, { name = "Sandbag", group = g, shadow = false })
			end
		end
	end
end

-- cardboard evacuation partition (open box of low walls), cf at floor centre
function B:partition(cf, w, d, h, o)
	o = o or {}
	local g = o.group or "Interior"
	local col = rgb(176, 140, 96)
	h = h or 4.2
	self:box(Vector3.new(w, h, 0.25), cf * CFrame.new(0, h / 2, d / 2), col, M.Cardboard, { name = "Partition", group = g, shadow = false })
	self:box(Vector3.new(0.25, h, d), cf * CFrame.new(-w / 2, h / 2, 0), col, M.Cardboard, { name = "Partition", group = g, shadow = false })
	if not o.openSide then
		self:box(Vector3.new(0.25, h, d), cf * CFrame.new(w / 2, h / 2, 0), col, M.Cardboard, { name = "Partition", group = g, shadow = false })
	end
end

return K
