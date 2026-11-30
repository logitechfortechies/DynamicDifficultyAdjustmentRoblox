-- FieldMenu
local Keybinds = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Keybinds")) -- Settings > CONTROLS
--
-- RE-style full-screen menu with three pages:
--   FILES     notes, logs and letters found in the ward (WardFiles keeps the
--             collection; [Enter] or clicking a selected file opens the reader).
--   MAP       Shimokawa Ward from above (baked into Modules.MapData by the map
--             bake): you, your squad, extraction points, supply caches, dropped
--             bags and the current objective.  [M] opens it.
--   CRAFTING  recipe tree + crafting list with on-hand counts. The inventory's
--             CRAFT tab opens it. Crafting is validated by the server
--             (ItemUseServer) and mirrored into _G.INVENTORY like before.
-- ITEMS in the tab bar goes back to the inventory panel.
--
-- Map: drag to move, mouse wheel / + - to zoom, [H] current location.
-- Pages: click the tabs or use the arrow keys. Close: [M], [Backspace], [Esc].

local Players            = game:GetService("Players")
local RunService         = game:GetService("RunService")
local UIS                = game:GetService("UserInputService")
local TweenService       = game:GetService("TweenService")
local ReplicatedStorage  = game:GetService("ReplicatedStorage")
local SoundService       = game:GetService("SoundService")
local Lighting           = game:GetService("Lighting")
local ContextActionService = game:GetService("ContextActionService")

local player    = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local camera    = workspace.CurrentCamera
local HG        = ReplicatedStorage:WaitForChild("HorrorGame")
local Modules   = HG:WaitForChild("Modules")
local MapData      = require(Modules:WaitForChild("MapData"))
local ItemRegistry = require(Modules:WaitForChild("ItemRegistry"))
local ItemPayload  = require(Modules:WaitForChild("ItemPayload"))
local craftRemote  = HG:WaitForChild("Remotes"):WaitForChild("CraftItem")

local OSWALD = "rbxasset://fonts/families/Oswald.json"
local GOTHAM = "rbxasset://fonts/families/GothamSSm.json"
local function oswald(w) return Font.new(OSWALD, w or Enum.FontWeight.Medium) end
local function gotham(w) return Font.new(GOTHAM, w or Enum.FontWeight.Regular) end

local BONE   = Color3.fromRGB(232, 224, 210)
local SOFT   = Color3.fromRGB(180, 176, 168)
local DIM    = Color3.fromRGB(116, 118, 122)
local FAINT  = Color3.fromRGB(62, 64, 68)
local LINE   = Color3.fromRGB(150, 154, 158)
local INK    = Color3.fromRGB(7, 8, 10)
local PANEL  = Color3.fromRGB(13, 14, 16)
local AMBER  = Color3.fromRGB(255, 196, 70)
local RED    = Color3.fromRGB(226, 64, 52)
local GREEN  = Color3.fromRGB(120, 200, 140)
local CYAN   = Color3.fromRGB(110, 190, 220)
local ORANGE = Color3.fromRGB(232, 128, 80)

local SND_HOVER = "rbxassetid://119354387183704"
local SND_CLICK = "rbxassetid://135724757332905"
local SND_CRAFT = "rbxassetid://131598496122789"

local MAP_W, MAP_H = MapData.size.X, MapData.size.Y
local ORIGIN = MapData.origin
local MAP_BASE = Color3.fromRGB(27, 29, 32)
local MAP_COLORS = {
	[0] = Color3.fromRGB(9, 10, 12),     -- void
	[3] = Color3.fromRGB(29, 38, 31),    -- park
	[4] = Color3.fromRGB(20, 33, 44),    -- water
	[5] = Color3.fromRGB(56, 60, 64),    -- building
	[6] = Color3.fromRGB(47, 52, 46),    -- structure
	[7] = Color3.fromRGB(98, 66, 56),    -- wall
	[8] = Color3.fromRGB(172, 178, 182), -- building edge
	[9] = Color3.fromRGB(122, 136, 114), -- structure edge
}
local MAP_Z = { [0] = 1, [3] = 1, [4] = 1, [7] = 2, [5] = 3, [6] = 3, [8] = 4, [9] = 4 }

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function new(class, props)
	local o = Instance.new(class)
	local parent = props.Parent
	props.Parent = nil
	for k, v in pairs(props) do o[k] = v end
	if parent then o.Parent = parent end
	return o
end

local function frame(parent, props)
	props.Parent = parent
	if props.BorderSizePixel == nil then props.BorderSizePixel = 0 end
	return new("Frame", props)
end

local function text(parent, t, p)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = t or ""
	l.FontFace = p.font or gotham()
	l.TextSize = p.size or 16
	l.TextColor3 = p.color or BONE
	l.TextXAlignment = p.x or Enum.TextXAlignment.Left
	l.TextYAlignment = p.y or Enum.TextYAlignment.Center
	l.Size = p.sz or UDim2.fromOffset(300, 24)
	l.Position = p.pos or UDim2.new()
	l.AnchorPoint = p.anchor or Vector2.zero
	l.TextTransparency = p.transp or 0
	l.RichText = p.rich == true
	l.TextWrapped = p.wrap == true
	l.ZIndex = p.z or 1
	if p.name then l.Name = p.name end
	l.Parent = parent
	return l
end

local function stroke(parent, color, transp, thick)
	return new("UIStroke", { Color = color or LINE, Transparency = transp or 0, Thickness = thick or 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = parent })
end

local function corner(parent) return new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = parent }) end

local function button(parent, t, p)
	local b = new("TextButton", { Text = t, FontFace = p.font or gotham(Enum.FontWeight.Bold), TextSize = p.size or 18,
		TextColor3 = p.color or BONE, BackgroundColor3 = p.bg or PANEL, BackgroundTransparency = p.bgT or 0,
		AutoButtonColor = false, BorderSizePixel = 0, Size = p.sz, Position = p.pos or UDim2.new(),
		AnchorPoint = p.anchor or Vector2.zero, ZIndex = p.z or 1, Parent = parent })
	return b
end

local function tween(o, t, props, style)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function sound(id, vol)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = vol or 0.3
	s.Parent = SoundService
	s:Play()
	s.Ended:Once(function() s:Destroy() end)
	task.delay(3, function() if s.Parent then s:Destroy() end end)
end

local function setIcon(img, raw)
	raw = raw and tostring(raw) or ""
	local badge = img:FindFirstChild("IconText")
	if raw:sub(1, 5) == "text:" then
		img.Image = ""
		if not badge then
			badge = text(img, "", { font = oswald(Enum.FontWeight.Bold), sz = UDim2.fromScale(0.94, 0.45),
				pos = UDim2.fromScale(0.5, 0.5), anchor = Vector2.new(0.5, 0.5), x = Enum.TextXAlignment.Center, z = img.ZIndex + 1 })
			badge.Name = "IconText"
			badge.TextScaled = true
		end
		badge.Text = raw:sub(6)
		badge.Visible = true
		return
	end
	if badge then badge.Visible = false end
	if raw:sub(1, 11) == "rbxthumb://" then img.Image = raw return end
	local id = raw:match("(%d+)")
	if not id then img.Image = "" return end
	-- image assets load directly; anything else (decals, models) needs the thumbnail
	local direct = "rbxassetid://" .. id
	img.Image = direct
	task.delay(0.4, function()
		if img.Parent and img.Image == direct and not img.IsLoaded then
			img.Image = "rbxthumb://type=Asset&id=" .. id .. "&w=150&h=150"
		end
	end)
end

-- the plan was baked before the ward was scaled up (x1.5): world -> plan coordinates
local WORLD_SCALE = MapData.worldScale or 1
local function toMap(pos) return pos.X / WORLD_SCALE - ORIGIN.X, pos.Z / WORLD_SCALE - ORIGIN.Y end

---------------------------------------------------------------------------
-- Shell
---------------------------------------------------------------------------
local gui = new("ScreenGui", { Name = "FieldMenu", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 30,
	Enabled = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = playerGui })
local backdrop = frame(gui, { Name = "Backdrop", Size = UDim2.fromScale(1, 1), BackgroundColor3 = INK, BackgroundTransparency = 0.1 })
local root = frame(gui, { Name = "Root", Size = UDim2.fromOffset(1920, 1080), AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1 })
local rootScale = new("UIScale", { Parent = root })
local function rescale()
	local v = camera.ViewportSize
	rootScale.Scale = math.min(v.X / 1920, v.Y / 1080)
end
rescale()
camera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)

local blur = Lighting:FindFirstChild("FieldMenuBlur") or new("BlurEffect", { Name = "FieldMenuBlur", Size = 0, Enabled = false, Parent = Lighting })

-- objective, top-left
local objBox = frame(root, { Name = "Objective", Position = UDim2.fromOffset(64, 30), Size = UDim2.fromOffset(1100, 96), BackgroundTransparency = 1 })
local objIcon = frame(objBox, { Size = UDim2.fromOffset(12, 12), Position = UDim2.fromOffset(4, 16), Rotation = 45, BackgroundTransparency = 1 })
local objIconStroke = stroke(objIcon, BONE, 0, 1.5)
local objTitle = text(objBox, "", { font = oswald(), size = 26, sz = UDim2.fromOffset(1000, 34), pos = UDim2.fromOffset(28, 4) })
local objSteps = {}
for i = 1, 2 do
	objSteps[i] = text(objBox, "", { size = 17, color = SOFT, sz = UDim2.fromOffset(1000, 24), pos = UDim2.fromOffset(28, 40 + (i - 1) * 25) })
end

-- tab bar, top-right
local tabBar = frame(root, { Name = "Tabs", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(1856, 32), Size = UDim2.fromOffset(680, 70), BackgroundTransparency = 1 })
local TABS = { "map", "items", "craft", "files" }
local TAB_LABEL = { map = "MAP", items = "ITEMS", craft = "CRAFTING", files = "FILES" }
local tabButtons = {}
local prevBtn = button(tabBar, "\u{2039}", { font = gotham(Enum.FontWeight.Bold), size = 30, color = DIM, bgT = 1, sz = UDim2.fromOffset(40, 44) })
local nextBtn = button(tabBar, "\u{203A}", { font = gotham(Enum.FontWeight.Bold), size = 30, color = DIM, bgT = 1, sz = UDim2.fromOffset(40, 44), pos = UDim2.fromOffset(640, 0) })
for i, id in ipairs(TABS) do
	local b = button(tabBar, TAB_LABEL[id], { font = oswald(), size = 22, color = DIM, bgT = 1, sz = UDim2.fromOffset(150, 44), pos = UDim2.fromOffset(40 + (i - 1) * 150, 0) })
	b.Name = id
	frame(b, { Name = "Under", Size = UDim2.fromOffset(54, 2), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 2), BackgroundColor3 = BONE, Visible = false })
	tabButtons[id] = b
end
text(tabBar, "ARROW KEYS TO SWITCH", { size = 11, color = FAINT, font = gotham(Enum.FontWeight.Bold), sz = UDim2.fromOffset(680, 14), pos = UDim2.fromOffset(0, 54), x = Enum.TextXAlignment.Center })

-- footer
local footer = text(root, "", { size = 15, color = DIM, sz = UDim2.fromOffset(1400, 22), pos = UDim2.fromOffset(1856, 1038), anchor = Vector2.new(1, 0.5), x = Enum.TextXAlignment.Right })
local closeBtn = button(root, "\u{00D7}  CLOSE", { size = 15, color = SOFT, bgT = 1, sz = UDim2.fromOffset(120, 30), pos = UDim2.fromOffset(64, 1038), anchor = Vector2.new(0, 0.5) })
closeBtn.TextXAlignment = Enum.TextXAlignment.Left

local pageMap = frame(root, { Name = "MapPage", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
local pageCraft = frame(root, { Name = "CraftPage", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false })
local pageFiles = frame(root, { Name = "FilesPage", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false })

---------------------------------------------------------------------------
-- MAP page
---------------------------------------------------------------------------
local WIN = { x = 214, y = 132, w = 1480, h = 860 }
local win = frame(pageMap, { Name = "MapWindow", Position = UDim2.fromOffset(WIN.x, WIN.y), Size = UDim2.fromOffset(WIN.w, WIN.h),
	BackgroundColor3 = Color3.fromRGB(9, 10, 12), ClipsDescendants = true, Active = true })
stroke(win, LINE, 0.55)
for _, c in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
	local ox = c[1] == 0 and WIN.x - 6 or WIN.x + WIN.w + 6
	local oy = c[2] == 0 and WIN.y - 6 or WIN.y + WIN.h + 6
	frame(pageMap, { Size = UDim2.fromOffset(22, 2), Position = UDim2.fromOffset(c[1] == 0 and ox or ox - 22, c[2] == 0 and oy or oy - 2), BackgroundColor3 = BONE, BackgroundTransparency = 0.3 })
	frame(pageMap, { Size = UDim2.fromOffset(2, 22), Position = UDim2.fromOffset(c[1] == 0 and ox or ox - 2, c[2] == 0 and oy or oy - 22), BackgroundColor3 = BONE, BackgroundTransparency = 0.3 })
end

local content = frame(win, { Name = "Content", BackgroundColor3 = MAP_BASE })
local markerLayer = frame(content, { Name = "Markers", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 20 })

local mapBuilt = false
local function buildMap()
	if mapBuilt then return end
	mapBuilt = true
	local n = 0
	for x, z, w, h, c in string.gmatch(MapData.rects, "(%d+),(%d+),(%d+),(%d+),(%d+)") do
		x, z, w, h, c = tonumber(x), tonumber(z), tonumber(w), tonumber(h), tonumber(c)
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.BackgroundColor3 = MAP_COLORS[c] or MAP_BASE
		f.Position = UDim2.fromScale(x / MAP_W, z / MAP_H)
		f.Size = UDim2.new(w / MAP_W, 1, h / MAP_H, 1) -- +1px hides seams between neighbours
		f.ZIndex = MAP_Z[c] or 1
		f.Parent = content
		n += 1
		if n % 250 == 0 then task.wait() end
	end
	for gx = 50, MAP_W - 1, 50 do
		frame(content, { Size = UDim2.new(0, 1, 1, 0), Position = UDim2.fromScale(gx / MAP_W, 0), BackgroundColor3 = BONE, BackgroundTransparency = 0.94, ZIndex = 5 })
	end
	for gz = 50, MAP_H - 1, 50 do
		frame(content, { Size = UDim2.new(1, 0, 0, 1), Position = UDim2.fromScale(0, gz / MAP_H), BackgroundColor3 = BONE, BackgroundTransparency = 0.94, ZIndex = 5 })
	end
	for _, l in ipairs(MapData.labels) do
		-- district labels sit on a dark plate with a hard outline so they read over buildings
		local ts = math.floor(18 * l.size + 0.5)
		local t = text(content, l.text, { font = oswald(Enum.FontWeight.Medium), size = ts, color = BONE, transp = 0.05,
			sz = UDim2.fromOffset(0, ts + 8), pos = UDim2.fromScale((l.x - ORIGIN.X) / MAP_W, (l.z - ORIGIN.Y) / MAP_H),
			anchor = Vector2.new(0.5, 0.5), x = Enum.TextXAlignment.Center, z = 6 })
		t.AutomaticSize = Enum.AutomaticSize.X
		t.BackgroundColor3 = INK
		t.BackgroundTransparency = 0.3
		t.TextStrokeColor3 = INK
		t.TextStrokeTransparency = 0.2
		new("UIPadding", { PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 7), Parent = t })
	end
end
task.delay(4, buildMap)

-- window furniture (on its own plate: the baked map runs under this corner)
local titlePlate = frame(win, { Name = "TitlePlate", Position = UDim2.new(0, 12, 1, -78), Size = UDim2.fromOffset(300, 66), BackgroundColor3 = INK, ZIndex = 39 })
stroke(titlePlate, LINE, 0.75)
text(win, "SHIMOKAWA WARD", { font = oswald(), size = 30, transp = 0.1, sz = UDim2.fromOffset(500, 36), pos = UDim2.new(0, 22, 1, -66), z = 40 })
text(win, "AREA MAP   \u{00B7}   GRID 50 STUDS", { font = gotham(Enum.FontWeight.Bold), size = 12, color = DIM, sz = UDim2.fromOffset(500, 18), pos = UDim2.new(0, 24, 1, -30), z = 40 })

local statusBox = frame(win, { Name = "Status", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 16), Size = UDim2.fromOffset(250, 92),
	BackgroundColor3 = INK, BackgroundTransparency = 0, ZIndex = 40 })
stroke(statusBox, LINE, 0.75)
local function statusRow(i, name)
	text(statusBox, name, { size = 12, color = DIM, font = gotham(Enum.FontWeight.Bold), pos = UDim2.fromOffset(14, 10 + (i - 1) * 26), sz = UDim2.fromOffset(110, 20), z = 41 })
	return text(statusBox, "", { size = 15, font = gotham(Enum.FontWeight.Medium), pos = UDim2.fromOffset(236, 10 + (i - 1) * 26), anchor = Vector2.new(1, 0),
		sz = UDim2.fromOffset(150, 20), x = Enum.TextXAlignment.Right, z = 41 })
end
local stRound = statusRow(1, "ROUND")
local stThreat = statusRow(2, "NOISE")
local stEvac = statusRow(3, "EVAC")

-- marker glyphs (also used by the legend)
local function glyph(kind, parent, z)
	local f
	if kind == "you" then
		f = frame(parent, { Size = UDim2.fromOffset(18, 18), BackgroundColor3 = INK, ZIndex = z }); corner(f); stroke(f, AMBER, 0, 2)
	elseif kind == "squad" then
		f = frame(parent, { Size = UDim2.fromOffset(11, 11), BackgroundColor3 = CYAN, ZIndex = z }); corner(f); stroke(f, INK, 0.2, 1)
	elseif kind == "evac" then
		f = frame(parent, { Size = UDim2.fromOffset(15, 15), Rotation = 45, BackgroundColor3 = AMBER, BackgroundTransparency = 0.35, ZIndex = z }); stroke(f, AMBER, 0, 1.5)
	elseif kind == "supply" or kind == "medical" or kind == "weapon" then
		f = frame(parent, { Size = UDim2.fromOffset(9, 9), ZIndex = z,
			BackgroundColor3 = (kind == "supply" and AMBER) or (kind == "medical" and GREEN) or ORANGE }); stroke(f, INK, 0.1, 1)
	elseif kind == "searched" then
		f = frame(parent, { Size = UDim2.fromOffset(7, 7), BackgroundColor3 = FAINT, ZIndex = z })
	elseif kind == "bag" then
		f = frame(parent, { Size = UDim2.fromOffset(12, 12), BackgroundColor3 = RED, ZIndex = z }); corner(f); stroke(f, INK, 0.1, 1)
	else -- poi
		f = frame(parent, { Size = UDim2.fromOffset(9, 9), BackgroundColor3 = BONE, BackgroundTransparency = 0.15, ZIndex = z }); corner(f); stroke(f, INK, 0.2, 1)
	end
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	return f
end

local LEGEND = { { "you", "You" }, { "squad", "Squad" }, { "evac", "Extraction" }, { "supply", "Supply crate" },
	{ "medical", "Medical cabinet" }, { "weapon", "Munitions case" }, { "searched", "Searched" }, { "bag", "Dropped bag" } }
local legend = frame(win, { Name = "Legend", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -16), Size = UDim2.fromOffset(200, 16 + #LEGEND * 24),
	BackgroundColor3 = INK, BackgroundTransparency = 0, ZIndex = 40 })
stroke(legend, LINE, 0.75)
for i, e in ipairs(LEGEND) do
	local y = 8 + (i - 1) * 24
	local g = glyph(e[1], legend, 41)
	g.Position = UDim2.fromOffset(22, y + 12)
	text(legend, e[2], { size = 14, color = SOFT, pos = UDim2.fromOffset(42, y), sz = UDim2.fromOffset(150, 24), z = 41 })
end

-- zoom column
local zoomCol = frame(pageMap, { Position = UDim2.fromOffset(WIN.x + WIN.w + 30, WIN.y + 150), Size = UDim2.fromOffset(40, 430), BackgroundTransparency = 1 })
text(zoomCol, "IN", { size = 12, color = DIM, font = gotham(Enum.FontWeight.Bold), sz = UDim2.fromOffset(40, 16), x = Enum.TextXAlignment.Center })
local zoomInBtn = button(zoomCol, "+", { size = 20, sz = UDim2.fromOffset(32, 32), pos = UDim2.fromOffset(4, 22) })
stroke(zoomInBtn, LINE, 0.6)
local zoomTrack = frame(zoomCol, { Position = UDim2.fromOffset(19, 66), Size = UDim2.fromOffset(2, 290), BackgroundColor3 = FAINT })
local zoomKnob = frame(zoomTrack, { Size = UDim2.fromOffset(16, 4), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 1), BackgroundColor3 = BONE })
local zoomOutBtn = button(zoomCol, "\u{2212}", { size = 20, sz = UDim2.fromOffset(32, 32), pos = UDim2.fromOffset(4, 368) })
stroke(zoomOutBtn, LINE, 0.6)
text(zoomCol, "OUT", { size = 12, color = DIM, font = gotham(Enum.FontWeight.Bold), sz = UDim2.fromOffset(40, 16), pos = UDim2.fromOffset(0, 406), x = Enum.TextXAlignment.Center })

-- view (pan / zoom)
local view = { cx = MAP_W / 2, cz = MAP_H / 2, zoom = 1 }
local baseScale = math.min(WIN.w / MAP_W, WIN.h / MAP_H)
local ZMIN, ZMAX = 1, 7

local function applyView()
	local s = baseScale * view.zoom
	local halfW, halfH = WIN.w / 2 / s, WIN.h / 2 / s
	if MAP_W * s > WIN.w then view.cx = math.clamp(view.cx, halfW, MAP_W - halfW) else view.cx = MAP_W / 2 end
	if MAP_H * s > WIN.h then view.cz = math.clamp(view.cz, halfH, MAP_H - halfH) else view.cz = MAP_H / 2 end
	content.Size = UDim2.fromOffset(MAP_W * s, MAP_H * s)
	content.Position = UDim2.fromOffset(WIN.w / 2 - view.cx * s, WIN.h / 2 - view.cz * s)
	zoomKnob.Position = UDim2.fromScale(0.5, 1 - (view.zoom - ZMIN) / (ZMAX - ZMIN))
end

local function zoomAt(factor, screenPos)
	local s = baseScale * view.zoom
	local p = Vector2.new(WIN.w / 2, WIN.h / 2)
	if screenPos then p = (screenPos - win.AbsolutePosition) / rootScale.Scale end
	local mx = view.cx + (p.X - WIN.w / 2) / s
	local mz = view.cz + (p.Y - WIN.h / 2) / s
	view.zoom = math.clamp(view.zoom * factor, ZMIN, ZMAX)
	local s2 = baseScale * view.zoom
	view.cx = mx - (p.X - WIN.w / 2) / s2
	view.cz = mz - (p.Y - WIN.h / 2) / s2
	applyView()
end

local function myRoot()
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end

local function centerOnPlayer(zoom)
	local r = myRoot()
	if r then view.cx, view.cz = toMap(r.Position) end
	if zoom then view.zoom = math.clamp(zoom, ZMIN, ZMAX) end
	applyView()
end

-- markers
local function pin(z)
	return frame(markerLayer, { Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1, ZIndex = z or 21 })
end
local function placePin(p, mx, mz) p.Position = UDim2.fromScale(mx / MAP_W, mz / MAP_H) end

for _, poi in ipairs(MapData.pois) do
	local p = pin(22)
	placePin(p, poi.x - ORIGIN.X, poi.z - ORIGIN.Y)
	glyph("poi", p, 23)
	local t = text(p, poi.label, { size = 13, color = SOFT, font = gotham(Enum.FontWeight.Medium), pos = UDim2.fromOffset(10, -10), sz = UDim2.fromOffset(160, 20), z = 23 })
	t.TextStrokeTransparency = 0.5
end

local mePin = pin(30)
local pulse = frame(mePin, { Size = UDim2.fromOffset(30, 30), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, ZIndex = 30 })
corner(pulse)
local pulseStroke = stroke(pulse, AMBER, 0.2, 2)
local meDot = frame(mePin, { Size = UDim2.fromOffset(30, 30), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = INK, BackgroundTransparency = 0.1, ZIndex = 31 })
corner(meDot)
stroke(meDot, AMBER, 0, 2)
local arrow = frame(meDot, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 32 })
for _, s in ipairs({ { 35, -3 }, { -35, 3 } }) do
	frame(arrow, { Size = UDim2.fromOffset(3, 12), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(15 + s[2], 15), Rotation = s[1], BackgroundColor3 = AMBER, ZIndex = 33 })
end

local evacPins, lootPins, bagPins, squadPins = {}, {}, {}, {}
local LOOT_KIND = { Supply = "supply", Medical = "medical", Weapon = "weapon" }

local function posOf(model)
	local p = model:GetAttribute("MapPos")
	if typeof(p) == "Vector3" then return p end
	local b = model:IsA("Model") and (model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true))
	return b and b.Position
end

local function now() return workspace:GetServerTimeNow() end
local function mmss(s) s = math.max(0, math.floor(s)); return ("%d:%02d"):format(s // 60, s % 60) end

local function refreshMarkers()
	-- extraction points
	local points = workspace:FindFirstChild("ExtractionPoints")
	local ready, total, calling = 0, 0, nil
	for _, m in ipairs(points and points:GetChildren() or {}) do
		local pos = posOf(m)
		if pos then
			total += 1
			local e = evacPins[m]
			if not e then
				local p = pin(25)
				placePin(p, toMap(pos))
				e = { pin = p, glyph = glyph("evac", p, 26) }
				e.stroke = e.glyph:FindFirstChildOfClass("UIStroke")
				e.name = text(p, m:GetAttribute("Label") or m.Name, { font = oswald(), size = 17, color = AMBER, anchor = Vector2.new(0.5, 0), pos = UDim2.fromOffset(0, 14), sz = UDim2.fromOffset(200, 22), x = Enum.TextXAlignment.Center, z = 26 })
				e.status = text(p, "", { font = gotham(Enum.FontWeight.Medium), size = 13, color = SOFT, anchor = Vector2.new(0.5, 0), pos = UDim2.fromOffset(0, 36), sz = UDim2.fromOffset(220, 18), x = Enum.TextXAlignment.Center, z = 26 })
				e.name.TextStrokeTransparency = 0.4
				e.status.TextStrokeTransparency = 0.4
				evacPins[m] = e
			end
			local st = m:GetAttribute("State")
			local col = AMBER
			if st == "Calling" then
				calling = m
				col = (os.clock() % 0.8 < 0.45) and RED or AMBER
				e.status.Text = "INBOUND  " .. mmss((m:GetAttribute("EndsAt") or 0) - now())
			elseif st == "Cooldown" then
				col = DIM
				e.status.Text = "RECHARGING  " .. mmss((m:GetAttribute("ReadyAt") or 0) - now())
			else
				ready += 1
				e.status.Text = "READY"
			end
			e.glyph.BackgroundColor3 = col
			e.stroke.Color = col
			e.name.TextColor3 = col
		end
	end
	if player:GetAttribute("InGame") == true then
		if calling then
			stEvac.Text = "INBOUND " .. mmss((calling:GetAttribute("EndsAt") or 0) - now())
			stEvac.TextColor3 = RED
		else
			stEvac.Text = ready .. " / " .. total .. " READY"
			stEvac.TextColor3 = ready > 0 and BONE or DIM
		end
		stRound.Text = tostring(workspace:GetAttribute("SurvivalRound") or 0)
		if workspace:GetAttribute("HordeActive") then
			stThreat.Text = "HORDE"
			stThreat.TextColor3 = RED
		else
			-- same words and thresholds as the HUD's noise meter (ThreatHud)
			local th = math.clamp(tonumber(workspace:GetAttribute("Threat")) or 0, 0, 100)
			if th >= 75 then stThreat.Text, stThreat.TextColor3 = "AGITATED", RED
			elseif th >= 40 then stThreat.Text, stThreat.TextColor3 = "RESTLESS", AMBER
			else stThreat.Text, stThreat.TextColor3 = "QUIET", BONE end
		end
	else
		stRound.Text = "SANCTUARY"
		stThreat.Text = "SAFE"
		stThreat.TextColor3 = GREEN
		stEvac.Text = total .. " SITES"
		stEvac.TextColor3 = BONE
	end

	-- supply caches
	local caches = workspace:FindFirstChild("LootContainers")
	for _, m in ipairs(caches and caches:GetChildren() or {}) do
		local l = lootPins[m]
		if not l then
			local pos = posOf(m)
			if pos then
				local p = pin(22)
				placePin(p, toMap(pos))
				l = { pin = p, full = glyph(LOOT_KIND[m:GetAttribute("LootTable") or ""] or "supply", p, 23), empty = glyph("searched", p, 23) }
				lootPins[m] = l
			end
		end
		if l then
			local searched = m:GetAttribute("Searched") == true
			l.full.Visible = not searched
			l.empty.Visible = searched
		end
	end
	for m, l in pairs(lootPins) do
		if not m.Parent then l.pin:Destroy(); lootPins[m] = nil end
	end

	-- dropped bags (only those streamed in near you)
	local bags = workspace:FindFirstChild("DroppedBags")
	local seen = {}
	for _, b in ipairs(bags and bags:GetChildren() or {}) do
		local pos = posOf(b)
		if pos then
			seen[b] = true
			if not bagPins[b] then
				local p = pin(24)
				glyph("bag", p, 24)
				bagPins[b] = p
			end
			placePin(bagPins[b], toMap(pos))
		end
	end
	for b, p in pairs(bagPins) do if not seen[b] then p:Destroy(); bagPins[b] = nil end end

	-- squad
	local mine = player:GetAttribute("InGame") == true
	local seenP = {}
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player and (other:GetAttribute("InGame") == true) == mine then
			local r = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
			if r then
				seenP[other] = true
				local sp = squadPins[other]
				if not sp then
					sp = pin(28)
					glyph("squad", sp, 28)
					local t = text(sp, other.DisplayName, { size = 13, color = CYAN, font = gotham(Enum.FontWeight.Medium), pos = UDim2.fromOffset(9, -10), sz = UDim2.fromOffset(160, 20), z = 28 })
					t.TextStrokeTransparency = 0.4
					squadPins[other] = sp
				end
				placePin(sp, toMap(r.Position))
			end
		end
	end
	for o, p in pairs(squadPins) do if not seenP[o] then p:Destroy(); squadPins[o] = nil end end
end

---------------------------------------------------------------------------
-- CRAFTING page
---------------------------------------------------------------------------
local recipes = ItemRegistry.Recipes or {}
local selected, amount = 1, 1
local statusMsg, statusUntil, statusColor = nil, 0, SOFT

local function GRID() return _G.INVENTORY_SLOTS or 15 end

local function have(id)
	local t = 0
	local inv = _G.INVENTORY or {}
	for i = 1, GRID() do
		local s = inv[i]
		if s and s.id == id then t += tonumber(s.quantity) or 1 end
	end
	return t
end

local function maxTimes(r)
	local m = math.huge
	for _, ing in ipairs(r.ingredients) do m = math.min(m, math.floor(have(ing.id) / ing.quantity)) end
	return m == math.huge and 0 or m
end

local function maxStackOf(id)
	local reg = ItemRegistry.get(id)
	if not reg or not reg.stackable then return 1 end
	return math.max(1, math.floor(tonumber(reg.maxStack) or 10))
end

-- Works out the inventory after one craft (ingredients out, result stacked in
-- the same way pickups stack). Returns the new slot list, or nil + reason.
local function planCraft(r)
	local inv = _G.INVENTORY or {}
	local slots = {}
	for i = 1, GRID() do
		local s = inv[i]
		slots[i] = s and { id = s.id, q = tonumber(s.quantity) or 1, max = tonumber(s.maxStack) or maxStackOf(s.id) } or false
	end
	for _, ing in ipairs(r.ingredients) do
		local rem = ing.quantity
		for i = GRID(), 1, -1 do
			local s = slots[i]
			if s and s.id == ing.id and rem > 0 then
				local take = math.min(s.q, rem)
				s.q -= take
				rem -= take
				if s.q <= 0 then slots[i] = false end
			end
		end
		if rem > 0 then return nil, "materials" end
	end
	local id, q = r.result.id, r.result.quantity
	local max = maxStackOf(id)
	local reg = ItemRegistry.get(id)
	if reg and reg.stackable then
		for i = 1, GRID() do
			local s = slots[i]
			if q <= 0 then break end
			if s and s.id == id and s.q < s.max then
				local add = math.min(q, s.max - s.q)
				s.q += add
				q -= add
			end
		end
	end
	while q > 0 do
		local empty
		for i = 1, GRID() do if not slots[i] then empty = i break end end
		if not empty then return nil, "room" end
		local add = math.min(q, max)
		slots[empty] = { id = id, q = add, max = max, new = true }
		q -= add
	end
	return slots
end

local function applyPlan(slots)
	local inv = _G.INVENTORY
	for i = 1, GRID() do
		local s = slots[i]
		if not s then
			inv[i] = nil
		elseif s.new or not inv[i] or inv[i].id ~= s.id then
			local item = ItemPayload.build(s.id, s.q)
			if item then item.maxStack = s.max end
			inv[i] = item
		else
			inv[i].quantity = s.q
		end
	end
end

-- left: recipe tree
local recipePanel = frame(pageCraft, { Name = "Recipe", Position = UDim2.fromOffset(214, 150), Size = UDim2.fromOffset(800, 800), BackgroundColor3 = PANEL, BackgroundTransparency = 0.15 })
stroke(recipePanel, LINE, 0.6)
text(recipePanel, "RECIPE", { size = 13, color = DIM, font = gotham(Enum.FontWeight.Bold), pos = UDim2.fromOffset(18, 9), sz = UDim2.fromOffset(200, 18) })
frame(recipePanel, { Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = FAINT })
local tree = frame(recipePanel, { Name = "Tree", Position = UDim2.fromOffset(20, 52), Size = UDim2.fromOffset(760, 430), BackgroundTransparency = 1, ClipsDescendants = true })
for gx = 0, 760, 38 do frame(tree, { Size = UDim2.new(0, 1, 1, 0), Position = UDim2.fromOffset(gx, 0), BackgroundColor3 = BONE, BackgroundTransparency = 0.95 }) end
for gy = 0, 430, 38 do frame(tree, { Size = UDim2.new(1, 0, 0, 1), Position = UDim2.fromOffset(0, gy), BackgroundColor3 = BONE, BackgroundTransparency = 0.95 }) end

local function node(w, h)
	local n = frame(tree, { Size = UDim2.fromOffset(w, h), AnchorPoint = Vector2.new(0.5, 0), BackgroundColor3 = Color3.fromRGB(20, 21, 24), ZIndex = 3 })
	local s = stroke(n, LINE, 0.55)
	local img = new("ImageLabel", { Size = UDim2.fromOffset(h - 30, h - 30), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 4, Parent = n })
	local qty = text(n, "", { size = 20, font = gotham(Enum.FontWeight.Medium), anchor = Vector2.new(1, 1), pos = UDim2.new(1, -8, 1, -4), sz = UDim2.fromOffset(100, 24), x = Enum.TextXAlignment.Right, z = 5 })
	return { frame = n, stroke = s, img = img, qty = qty }
end

local resultNode = node(170, 130)
resultNode.frame.Position = UDim2.fromOffset(380, 24)
local lineDown = frame(tree, { Size = UDim2.fromOffset(2, 50), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(380, 154), BackgroundColor3 = BONE, BackgroundTransparency = 0.35, ZIndex = 2 })
local lineAcross = frame(tree, { Size = UDim2.fromOffset(2, 2), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(380, 204), BackgroundColor3 = BONE, BackgroundTransparency = 0.35, ZIndex = 2 })
local plus = text(tree, "+", { size = 22, font = gotham(Enum.FontWeight.Bold), anchor = Vector2.new(0.5, 0.5), pos = UDim2.fromOffset(380, 204), sz = UDim2.fromOffset(26, 26), x = Enum.TextXAlignment.Center, z = 3 })
plus.BackgroundTransparency = 0
plus.BackgroundColor3 = PANEL
local ingNodes = {}
for i = 1, 3 do
	local nd = node(150, 116)
	nd.drop = frame(tree, { Size = UDim2.fromOffset(2, 40), AnchorPoint = Vector2.new(0.5, 0), BackgroundColor3 = BONE, BackgroundTransparency = 0.35, ZIndex = 2 })
	nd.count = text(tree, "", { size = 24, font = gotham(Enum.FontWeight.Medium), rich = true, anchor = Vector2.new(0.5, 0), sz = UDim2.fromOffset(200, 30), x = Enum.TextXAlignment.Center, z = 3 })
	nd.name = text(tree, "", { size = 14, color = SOFT, anchor = Vector2.new(0.5, 0), sz = UDim2.fromOffset(200, 20), x = Enum.TextXAlignment.Center, z = 3 })
	ingNodes[i] = nd
end

local descBox = frame(recipePanel, { Position = UDim2.fromOffset(20, 500), Size = UDim2.fromOffset(760, 280), BackgroundColor3 = INK, BackgroundTransparency = 0.3 })
stroke(descBox, LINE, 0.75)
local dName = text(descBox, "", { font = oswald(), size = 28, pos = UDim2.fromOffset(22, 16), sz = UDim2.fromOffset(716, 36) })
local dDesc = text(descBox, "", { size = 18, color = SOFT, wrap = true, y = Enum.TextYAlignment.Top, pos = UDim2.fromOffset(22, 62), sz = UDim2.fromOffset(716, 140) })
local dInfo = text(descBox, "", { size = 15, color = DIM, pos = UDim2.fromOffset(22, 236), sz = UDim2.fromOffset(716, 24) })

-- right: crafting list
local listPanel = frame(pageCraft, { Name = "List", Position = UDim2.fromOffset(1086, 150), Size = UDim2.fromOffset(620, 630), BackgroundTransparency = 1 })
text(listPanel, "CRAFTING", { size = 13, color = DIM, font = gotham(Enum.FontWeight.Bold), pos = UDim2.fromOffset(8, 0), sz = UDim2.fromOffset(300, 30) })
text(listPanel, "ON HAND", { size = 13, color = DIM, font = gotham(Enum.FontWeight.Bold), pos = UDim2.new(1, -14, 0, 0), anchor = Vector2.new(1, 0), sz = UDim2.fromOffset(200, 30), x = Enum.TextXAlignment.Right })
frame(listPanel, { Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = LINE, BackgroundTransparency = 0.6 })
local scroll = new("ScrollingFrame", { Position = UDim2.fromOffset(0, 46), Size = UDim2.new(1, 0, 1, -46), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 4, ScrollBarImageColor3 = LINE, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = listPanel })
new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = scroll })

-- list order: recipes for the same item sit together (9mm from powder, then 9mm from Kegare),
-- in the order each item first appears. `selected` stays a Recipes index (the server's key).
local firstSeen = {}
for i, r in ipairs(recipes) do if not firstSeen[r.result.id] then firstSeen[r.result.id] = i end end
local order = {}
for i in ipairs(recipes) do order[i] = i end
table.sort(order, function(a, b)
	local fa, fb = firstSeen[recipes[a].result.id], firstSeen[recipes[b].result.id]
	if fa ~= fb then return fa < fb end
	return a < b
end)
local orderPos = {}
for p, i in ipairs(order) do orderPos[i] = p end
local function ingredientLine(r)
	local parts = {}
	for _, ing in ipairs(r.ingredients) do
		local ireg = ItemRegistry.get(ing.id)
		table.insert(parts, (ireg and ireg.name or ing.id) .. " \u{00D7}" .. ing.quantity)
	end
	return table.concat(parts, "   +   ")
end

local rows = {}
local selectRecipe -- forward
for i, r in ipairs(recipes) do
	local reg = ItemRegistry.get(r.result.id)
	local row = new("TextButton", { Name = "Recipe" .. i, Size = UDim2.new(1, -10, 0, 66), BackgroundColor3 = Color3.fromRGB(18, 19, 22),
		AutoButtonColor = false, Text = "", LayoutOrder = orderPos[i], BorderSizePixel = 0, Parent = scroll })
	local rs = stroke(row, FAINT)
	local ready = frame(row, { Name = "Ready", Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = AMBER, Visible = false }) -- craftable now
	local iconBg = frame(row, { Position = UDim2.fromOffset(8, 7), Size = UDim2.fromOffset(52, 52), BackgroundColor3 = INK })
	local img = new("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, Parent = iconBg })
	setIcon(img, reg and reg.icon)
	local label = (reg and reg.name or r.result.id) .. (r.result.quantity > 1 and ("  \u{00D7}" .. r.result.quantity) or "")
	local nm = text(row, label, { size = 20, font = gotham(Enum.FontWeight.Medium), pos = UDim2.fromOffset(74, 9), sz = UDim2.new(1, -170, 0, 26) })
	local sub = text(row, ingredientLine(r), { size = 14, color = DIM, pos = UDim2.fromOffset(74, 36), sz = UDim2.new(1, -170, 0, 20) })
	local handBox = frame(row, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(78, 50), BackgroundColor3 = INK })
	stroke(handBox, FAINT)
	local hand = text(handBox, "0", { size = 22, font = gotham(Enum.FontWeight.Medium), sz = UDim2.fromScale(1, 1), x = Enum.TextXAlignment.Center })
	rows[i] = { row = row, stroke = rs, img = img, name = nm, hand = hand, sub = sub, ready = ready }
	row.MouseEnter:Connect(function() if selected ~= i then sound(SND_HOVER, 0.15) end end)
	row.Activated:Connect(function() sound(SND_CLICK, 0.3); selectRecipe(i) end)
end

local ctl = frame(pageCraft, { Position = UDim2.fromOffset(1086, 806), Size = UDim2.fromOffset(620, 144), BackgroundTransparency = 1 })
local amtBox = frame(ctl, { Size = UDim2.fromOffset(200, 58), BackgroundColor3 = PANEL })
stroke(amtBox, LINE, 0.6)
local amtMinus = button(amtBox, "\u{2039}", { size = 28, color = SOFT, bgT = 1, sz = UDim2.fromOffset(50, 58) })
local amtText = text(amtBox, "\u{00D7}1", { size = 24, font = gotham(Enum.FontWeight.Bold), sz = UDim2.fromScale(1, 1), x = Enum.TextXAlignment.Center })
local amtPlus = button(amtBox, "\u{203A}", { size = 28, color = SOFT, bgT = 1, sz = UDim2.fromOffset(50, 58), pos = UDim2.fromOffset(150, 0) })
local craftBtn = button(ctl, "CRAFT", { font = oswald(), size = 26, bg = Color3.fromRGB(44, 46, 50), sz = UDim2.fromOffset(404, 58), pos = UDim2.fromOffset(216, 0) })
local craftStroke = stroke(craftBtn, BONE, 0.3)
local craftHint = text(ctl, "Select an item to craft.", { size = 17, color = SOFT, pos = UDim2.fromOffset(0, 72), sz = UDim2.fromOffset(620, 26), x = Enum.TextXAlignment.Right })

local function refreshCraft()
	for i, r in ipairs(recipes) do
		local row = rows[i]
		local can = maxTimes(r) > 0
		row.hand.Text = tostring(have(r.result.id))
		row.name.TextColor3 = can and BONE or Color3.fromRGB(104, 104, 108)
		row.img.ImageTransparency = can and 0 or 0.55
		row.ready.Visible = can
		row.sub.TextColor3 = can and SOFT or Color3.fromRGB(84, 86, 90)
		local sel = i == selected
		row.row.BackgroundColor3 = sel and Color3.fromRGB(40, 42, 47) or Color3.fromRGB(18, 19, 22)
		row.stroke.Color = sel and BONE or FAINT
		row.stroke.Transparency = sel and 0.15 or 0
	end
	local r = recipes[selected]
	if not r then return end
	local reg = ItemRegistry.get(r.result.id)
	setIcon(resultNode.img, reg and reg.icon)
	resultNode.qty.Text = r.result.quantity > 1 and ("\u{00D7}" .. r.result.quantity) or ""
	local n = #r.ingredients
	local minx, maxx = math.huge, -math.huge
	for i, nd in ipairs(ingNodes) do
		local ing = r.ingredients[i]
		local vis = ing ~= nil
		nd.frame.Visible = vis
		nd.drop.Visible = vis
		nd.count.Visible = vis
		nd.name.Visible = vis
		if vis then
			local x = 380 + (i - (n + 1) / 2) * 220
			minx, maxx = math.min(minx, x), math.max(maxx, x)
			nd.frame.Position = UDim2.fromOffset(x, 244)
			nd.drop.Position = UDim2.fromOffset(x, 204)
			nd.count.Position = UDim2.fromOffset(x, 366)
			nd.name.Position = UDim2.fromOffset(x, 398)
			local ireg = ItemRegistry.get(ing.id)
			setIcon(nd.img, ireg and ireg.icon)
			nd.name.Text = ireg and ireg.name or ing.id
			local h = have(ing.id)
			local ok = h >= ing.quantity
			nd.count.Text = ('<font color="%s">%d</font><font color="#74767A">  /  %d</font>'):format(ok and "#E8E0D2" or "#E24034", h, ing.quantity) -- have / need, like RE
			nd.stroke.Color = ok and LINE or RED
			nd.drop.BackgroundColor3 = ok and BONE or RED
		end
	end
	lineAcross.Size = UDim2.fromOffset(math.max(2, maxx - minx + 2), 2)
	lineAcross.Position = UDim2.fromOffset((minx + maxx) / 2, 204)
	plus.Visible = n > 1

	local times = maxTimes(r)
	dName.Text = reg and reg.name or r.result.id
	dDesc.Text = reg and reg.description or ""
	dInfo.Text = ("Makes %d   \u{00B7}   On hand %d   \u{00B7}   Enough materials for %d"):format(r.result.quantity, have(r.result.id), times)

	amount = math.clamp(amount, 1, math.max(1, times))
	amtText.Text = "\u{00D7}" .. amount
	local plan = times > 0 and planCraft(r)
	local can = plan ~= nil and plan ~= false
	resultNode.stroke.Color = can and BONE or LINE
	craftBtn.Text = can and (amount > 1 and ("CRAFT  \u{00D7}" .. amount) or "CRAFT") or (times == 0 and "MISSING MATERIALS" or "NO ROOM")
	craftBtn.TextColor3 = can and BONE or DIM
	craftBtn.BackgroundColor3 = can and Color3.fromRGB(44, 46, 50) or PANEL
	craftStroke.Color = can and BONE or FAINT
	if statusMsg and os.clock() < statusUntil then
		craftHint.Text = statusMsg
		craftHint.TextColor3 = statusColor
	else
		craftHint.TextColor3 = SOFT
		craftHint.Text = can and "Select an item to craft." or (times == 0 and "You need more materials for this." or "Make room in your inventory first.")
	end
end

selectRecipe = function(i)
	if not recipes[i] then return end
	selected = i
	amount = 1
	refreshCraft()
end

local function setStatus(msg, color)
	statusMsg, statusUntil, statusColor = msg, os.clock() + 3, color or SOFT
end

local function doCraft()
	local r = recipes[selected]
	if not r then return end
	local made, why = 0, nil
	for _ = 1, math.max(1, amount) do
		local plan, reason = planCraft(r)
		if not plan then why = reason break end
		applyPlan(plan)
		made += 1
	end
	-- one request for the whole batch (server re-checks and applies it): the server
	-- rate-limits crafts, so one request per item dropped all but the first
	if made > 0 then craftRemote:FireServer(selected, made) end
	local reg = ItemRegistry.get(r.result.id)
	if made > 0 then
		sound(SND_CRAFT, 0.45)
		if _G.RefreshInventoryUI then pcall(_G.RefreshInventoryUI) end
		if _G.PushPickupFeed then pcall(_G.PushPickupFeed, r.result.id, r.result.quantity * made, { crafted = true }) end
		setStatus(("Crafted %s \u{00D7}%d"):format(reg and reg.name or r.result.id, r.result.quantity * made), GREEN)
		resultNode.frame.BackgroundColor3 = Color3.fromRGB(64, 72, 58)
		tween(resultNode.frame, 0.6, { BackgroundColor3 = Color3.fromRGB(20, 21, 24) })
	else
		sound(SND_CLICK, 0.2)
		setStatus(why == "room" and "No room in your inventory." or "Not enough materials.", RED)
	end
	amount = 1
	refreshCraft()
end

craftBtn.Activated:Connect(doCraft)
amtMinus.Activated:Connect(function() amount = math.max(1, amount - 1); sound(SND_HOVER, 0.15); refreshCraft() end)
amtPlus.Activated:Connect(function()
	local r = recipes[selected]
	amount = math.min(math.max(1, r and maxTimes(r) or 1), amount + 1)
	sound(SND_HOVER, 0.15)
	refreshCraft()
end)

---------------------------------------------------------------------------
-- Open / close / pages
---------------------------------------------------------------------------
---------------------------------------------------------------------------
-- FILES page (the collection lives in _G.WARD_FILES, kept by WardFiles)
---------------------------------------------------------------------------
local fileListPanel = frame(pageFiles, { Name = "List", Position = UDim2.fromOffset(214, 150), Size = UDim2.fromOffset(560, 800),
	BackgroundColor3 = INK, BackgroundTransparency = 0.35 })
stroke(fileListPanel, LINE, 0.65)
local filesCount = text(fileListPanel, "", { font = oswald(), size = 24, pos = UDim2.fromOffset(24, 14), sz = UDim2.fromOffset(500, 32) })
local fileScroll = new("ScrollingFrame", { Position = UDim2.fromOffset(12, 60), Size = UDim2.new(1, -24, 1, -72), BackgroundTransparency = 1,
	BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = LINE, CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = fileListPanel })
new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, Parent = fileScroll })

local readPanel = frame(pageFiles, { Name = "Read", Position = UDim2.fromOffset(814, 150), Size = UDim2.fromOffset(892, 800),
	BackgroundColor3 = INK, BackgroundTransparency = 0.35 })
stroke(readPanel, LINE, 0.65)
local rCategory = text(readPanel, "", { font = gotham(Enum.FontWeight.Bold), size = 13, color = DIM, pos = UDim2.fromOffset(40, 34), sz = UDim2.fromOffset(812, 18) })
local rTitle = text(readPanel, "", { font = oswald(), size = 34, pos = UDim2.fromOffset(40, 56), sz = UDim2.fromOffset(812, 44) })
local rRule = frame(readPanel, { Size = UDim2.fromOffset(812, 1), Position = UDim2.fromOffset(40, 112), BackgroundColor3 = LINE, BackgroundTransparency = 0.6 })
local rScroll = new("ScrollingFrame", { Position = UDim2.fromOffset(40, 130), Size = UDim2.fromOffset(824, 560), BackgroundTransparency = 1,
	BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = LINE, CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = readPanel })
local rBody = text(rScroll, "", { size = 20, color = SOFT, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.new(1, -24, 0, 0) })
rBody.AutomaticSize = Enum.AutomaticSize.Y
rBody.LineHeight = 1.18
local viewBtn = button(readPanel, "VIEW DOCUMENT", { font = oswald(), size = 22, bg = Color3.fromRGB(44, 46, 50),
	sz = UDim2.fromOffset(300, 52), pos = UDim2.fromOffset(40, 718) })
stroke(viewBtn, BONE, 0.3)
local rEmpty = text(readPanel, "No files yet.\n\nNotes, logs and letters are scattered around the ward. Read one and it's kept here.",
	{ size = 20, color = DIM, wrap = true, x = Enum.TextXAlignment.Center, sz = UDim2.fromOffset(600, 200),
	pos = UDim2.fromScale(0.5, 0.45), anchor = Vector2.new(0.5, 0.5) })

local fileRows, fileOrder, fileSel = {}, {}, nil
local function showFile(id)
	local store = _G.WARD_FILES or {}
	local f = id and store.byId and store.byId[id]
	fileSel = f and id or nil
	local has = f ~= nil
	rEmpty.Visible = not has
	rCategory.Visible, rTitle.Visible, rRule.Visible, rScroll.Visible, viewBtn.Visible = has, has, has, has, has
	if f then
		rCategory.Text = string.upper(f.category or "")
		rTitle.Text = f.title
		rBody.Text = f.body
		rScroll.CanvasPosition = Vector2.zero
	end
	for rid, b in pairs(fileRows) do
		local on = rid == fileSel
		b.BackgroundTransparency = on and 0 or 1
		b.TextColor3 = on and BONE or SOFT
	end
end

local function openSelectedFile()
	if fileSel and _G.OpenFileReader then sound(SND_CLICK, 0.3); _G.OpenFileReader(fileSel) end
end

local function refreshFiles()
	local store = _G.WARD_FILES or { list = {}, byId = {}, total = 0, categories = {} }
	for _, c in ipairs(fileScroll:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	fileRows, fileOrder = {}, {}
	local list = store.list or {}
	filesCount.Text = ("FILES   %d / %d"):format(#list, math.max(store.total or 0, #list))
	-- grouped by category, in the order the server gives
	local cats = {}
	for _, c in ipairs(store.categories or {}) do table.insert(cats, c) end
	for _, f in ipairs(list) do
		if not table.find(cats, f.category) then table.insert(cats, f.category) end
	end
	local order = 0
	for _, cat in ipairs(cats) do
		local inCat = {}
		for _, f in ipairs(list) do
			if f.category == cat then table.insert(inCat, f) end
		end
		if #inCat > 0 then
			order += 1
			local h = text(fileScroll, string.upper(tostring(cat)), { font = gotham(Enum.FontWeight.Bold), size = 12, color = DIM,
				sz = UDim2.new(1, -8, 0, 30), y = Enum.TextYAlignment.Bottom })
			h.LayoutOrder = order
			for _, f in ipairs(inCat) do
				order += 1
				local b = button(fileScroll, "    " .. f.title, { font = gotham(Enum.FontWeight.Medium), size = 19, color = SOFT,
					bg = Color3.fromRGB(40, 42, 46), bgT = 1, sz = UDim2.new(1, -8, 0, 40) })
				b.TextXAlignment = Enum.TextXAlignment.Left
				b.LayoutOrder = order
				b.MouseEnter:Connect(function() sound(SND_HOVER, 0.12) end)
				b.Activated:Connect(function()
					if fileSel == f.id then openSelectedFile() else sound(SND_CLICK, 0.25); showFile(f.id) end
				end)
				fileRows[f.id] = b
				table.insert(fileOrder, f.id)
			end
		end
	end
	if not (fileSel and store.byId and store.byId[fileSel]) then fileSel = fileOrder[1] end
	showFile(fileSel)
end

local function stepFile(dir)
	if #fileOrder == 0 then return end
	local i = table.find(fileOrder, fileSel) or 0
	showFile(fileOrder[(i - 1 + dir) % #fileOrder + 1])
	sound(SND_HOVER, 0.15)
end
viewBtn.Activated:Connect(openSelectedFile)

local isOpen, page = false, "map"
local dragging, dragLast = false, nil
local FILES_HINT = "[Up / Down] Select     [Enter] View document     [Backspace] Close"
local MAP_HINT = "[H] Current location     [Drag] Move     [Wheel] Zoom in / out     [M] Close"
local CRAFT_HINT = "[Click / Enter] Craft     [Up / Down] Select     [\u{2039}  \u{203A}] Amount     [Backspace] Close"

local function renderObjective()
	local obj = _G.GetObjective and _G.GetObjective()
	objBox.Visible = obj ~= nil
	if not obj then return end
	objTitle.Text = obj.title
	objIconStroke.Color = obj.urgent and RED or BONE
	for i, l in ipairs(objSteps) do
		local s = obj.steps[i]
		l.Visible = s ~= nil
		if s then
			l.Text = "\u{2514}  " .. (s.text:gsub("%s*%-%s*see map %b[]", "")) -- you're already on the map
			l.TextTransparency = s.optional and 0.35 or 0
		end
	end
end

local function setPage(p)
	page = p
	pageMap.Visible = p == "map"
	pageCraft.Visible = p == "craft"
	pageFiles.Visible = p == "files"
	for id, b in pairs(tabButtons) do
		local on = id == p
		b.TextColor3 = on and BONE or DIM
		b.Under.Visible = on
	end
	footer.Text = p == "map" and MAP_HINT:gsub("%[M%]", "[" .. Keybinds.label("Map") .. "]") or (p == "files" and FILES_HINT or CRAFT_HINT)
	if p == "craft" then refreshCraft() elseif p == "files" then refreshFiles() else buildMap(); refreshMarkers() end
end

local SINK_KEYS = { Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D, Enum.KeyCode.Up, Enum.KeyCode.Down,
	Enum.KeyCode.Left, Enum.KeyCode.Right, Enum.KeyCode.Space }

local function open(p)
	if _G.MENU_OPEN or player:GetAttribute("IsDead") == true then return end
	if _G.CloseInventory then pcall(_G.CloseInventory) end
	if not isOpen then
		isOpen = true
		_G.FIELD_MENU_OPEN = true
		_G.INVENTORY_OPEN = true -- blocks weapons, melee and the camera like the inventory does
		gui.Enabled = true
		blur.Enabled = true
		tween(blur, 0.25, { Size = 14 })
		backdrop.BackgroundTransparency = 1
		tween(backdrop, 0.2, { BackgroundTransparency = 0.1 })
		root.Position = UDim2.new(0.5, 0, 0.5, 14)
		tween(root, 0.3, { Position = UDim2.fromScale(0.5, 0.5) }, Enum.EasingStyle.Quint)
		sound(SND_CLICK, 0.3)
		pcall(function()
			require(player.PlayerScripts:WaitForChild("PlayerModule")):GetControls():Disable()
		end)
		ContextActionService:BindActionAtPriority("FieldMenuSink", function() return Enum.ContextActionResult.Sink end,
			false, Enum.ContextActionPriority.High.Value + 100, table.unpack(SINK_KEYS))
		centerOnPlayer(player:GetAttribute("InGame") == true and 2.2 or 2.8)
		renderObjective()
	end
	setPage(p or "map")
end

local function close()
	if not isOpen then return end
	isOpen = false
	dragging = false
	_G.FIELD_MENU_OPEN = false
	local invOpen = _G.IsInventoryOpen and _G.IsInventoryOpen() or false
	_G.INVENTORY_OPEN = invOpen
	ContextActionService:UnbindAction("FieldMenuSink")
	if not _G.OVERLAY_OPEN then
		pcall(function() require(player.PlayerScripts:WaitForChild("PlayerModule")):GetControls():Enable() end)
	end
	gui.Enabled = false
	tween(blur, 0.15, { Size = 0 }).Completed:Connect(function() if not isOpen then blur.Enabled = false end end)
	if not invOpen then
		if _G.ApplyMouseMode then pcall(_G.ApplyMouseMode) else UIS.MouseBehavior = Enum.MouseBehavior.LockCenter end
	end
end

_G.OpenFieldMenu = open
_G.CloseFieldMenu = close

-- the WardFiles sync refreshes the FILES page if it's showing
_G.OnWardFilesChanged = function() if isOpen and page == "files" then refreshFiles() end end

-- arrow keys / chevrons cycle MAP -> CRAFTING -> FILES (ITEMS is the inventory panel)
local PAGE_ORDER = { "map", "craft", "files" }
local function otherPage(dir)
	local i = table.find(PAGE_ORDER, page) or 1
	setPage(PAGE_ORDER[(i - 1 + (dir or 1)) % #PAGE_ORDER + 1])
	sound(SND_CLICK, 0.25)
end

tabButtons.map.Activated:Connect(function() if page ~= "map" then sound(SND_CLICK, 0.3); setPage("map") end end)
tabButtons.craft.Activated:Connect(function() if page ~= "craft" then sound(SND_CLICK, 0.3); setPage("craft") end end)
tabButtons.files.Activated:Connect(function() if page ~= "files" then sound(SND_CLICK, 0.3); setPage("files") end end)
tabButtons.items.Activated:Connect(function()
	sound(SND_CLICK, 0.3)
	close()
	if _G.OpenInventory then _G.OpenInventory("items") end
end)
for _, b in pairs(tabButtons) do b.MouseEnter:Connect(function() sound(SND_HOVER, 0.15) end) end
prevBtn.Activated:Connect(function() otherPage(-1) end)
nextBtn.Activated:Connect(function() otherPage(1) end)
closeBtn.Activated:Connect(close)
zoomInBtn.Activated:Connect(function() zoomAt(1.35) end)
zoomOutBtn.Activated:Connect(function() zoomAt(1 / 1.35) end)

-- map dragging / wheel zoom
win.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragLast = UIS:GetMouseLocation()
	end
end)
UIS.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then dragging = false end
end)
UIS.InputChanged:Connect(function(input)
	if not isOpen or page ~= "map" then return end
	if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
		if not dragging then return end
		local m = UIS:GetMouseLocation()
		local d = (m - (dragLast or m)) / rootScale.Scale
		dragLast = m
		local s = baseScale * view.zoom
		view.cx -= d.X / s
		view.cz -= d.Y / s
		applyView()
	elseif input.UserInputType == Enum.UserInputType.MouseWheel then
		local m = UIS:GetMouseLocation()
		local a, s = win.AbsolutePosition, win.AbsoluteSize
		if m.X >= a.X and m.Y >= a.Y and m.X <= a.X + s.X and m.Y <= a.Y + s.Y then
			zoomAt(input.Position.Z > 0 and 1.25 or 0.8, m)
		end
	end
end)

UIS.InputBegan:Connect(function(input, gp)
	local k = input.KeyCode
	-- an overlay (file reader, inspect, safe, shop) is up or just closed on this key
	if _G.OVERLAY_OPEN or os.clock() - (_G.OVERLAY_CLOSED_AT or 0) < 0.2 then return end
	if Keybinds.is(input, "Map") then
		if gp then return end
		if isOpen and page == "map" then close() else open("map") end
		return
	end
	if not isOpen then return end
	if k == Enum.KeyCode.Escape or k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB or Keybinds.is(input, "Inventory") then
		close() -- Tab: InventoryLogic opens the inventory on the same key press
	elseif k == Enum.KeyCode.Right or k == Enum.KeyCode.Left or k == Enum.KeyCode.ButtonR1 or k == Enum.KeyCode.ButtonL1 then
		otherPage((k == Enum.KeyCode.Left or k == Enum.KeyCode.ButtonL1) and -1 or 1)
	elseif page == "files" then
		if k == Enum.KeyCode.Up or k == Enum.KeyCode.DPadUp then
			stepFile(-1)
		elseif k == Enum.KeyCode.Down or k == Enum.KeyCode.DPadDown then
			stepFile(1)
		elseif k == Enum.KeyCode.Return or k == Enum.KeyCode.KeypadEnter or k == Enum.KeyCode.ButtonA then
			openSelectedFile()
		end
	elseif page == "map" then
		if k == Enum.KeyCode.H or k == Enum.KeyCode.ButtonY then
			centerOnPlayer(math.max(view.zoom, 2.4))
			sound(SND_HOVER, 0.2)
		elseif k == Enum.KeyCode.Equals or k == Enum.KeyCode.KeypadPlus or k == Enum.KeyCode.ButtonR2 then
			zoomAt(1.35)
		elseif k == Enum.KeyCode.Minus or k == Enum.KeyCode.KeypadMinus or k == Enum.KeyCode.ButtonL2 then
			zoomAt(1 / 1.35)
		end
	elseif page == "craft" then
		if k == Enum.KeyCode.Return or k == Enum.KeyCode.KeypadEnter or k == Enum.KeyCode.ButtonA then
			doCraft()
		elseif k == Enum.KeyCode.Up or k == Enum.KeyCode.DPadUp then
			selectRecipe(order[((orderPos[selected] or 1) - 2) % #order + 1]); sound(SND_HOVER, 0.15)
		elseif k == Enum.KeyCode.Down or k == Enum.KeyCode.DPadDown then
			selectRecipe(order[(orderPos[selected] or 0) % #order + 1]); sound(SND_HOVER, 0.15)
		end
	end
end)

-- close on death / when the title menu comes back
local remotes = HG:WaitForChild("Remotes")
local died = remotes:FindFirstChild("PlayerDied")
if died then died.OnClientEvent:Connect(close) end

local acc, lastInvHash = 0, ""
RunService.RenderStepped:Connect(function(dt)
	if not isOpen then return end
	if _G.MENU_OPEN then close() return end
	UIS.MouseBehavior = Enum.MouseBehavior.Default
	UIS.MouseIconEnabled = true
	if page == "map" then
		local r = myRoot()
		mePin.Visible = r ~= nil
		if r then
			placePin(mePin, toMap(r.Position))
			local look = r.CFrame.LookVector
			arrow.Rotation = math.deg(math.atan2(look.X, -look.Z))
		end
		local t = (os.clock() % 1.6) / 1.6
		pulse.Size = UDim2.fromOffset(30 + 50 * t, 30 + 50 * t)
		pulseStroke.Transparency = 0.15 + 0.85 * t
	end
	acc += dt
	if acc < 0.25 then return end
	acc = 0
	renderObjective()
	if page == "map" then
		refreshMarkers()
	elseif page == "craft" then
		-- refresh if the inventory changed (pickups while the menu is open)
		local parts = {}
		local inv = _G.INVENTORY or {}
		for i = 1, GRID() do local s = inv[i]; parts[i] = s and (s.id .. "=" .. tostring(s.quantity)) or "-" end
		local h = table.concat(parts, ",")
		if h ~= lastInvHash or (statusMsg and os.clock() > statusUntil) then
			lastInvHash = h
			if statusMsg and os.clock() > statusUntil then statusMsg = nil end
			refreshCraft()
		end
	end
end)

applyView()
