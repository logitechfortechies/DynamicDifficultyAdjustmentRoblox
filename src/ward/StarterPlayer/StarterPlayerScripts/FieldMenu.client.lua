-- FieldMenu
local Keybinds = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Keybinds")) -- Settings > CONTROLS
--
-- RE-style full-screen menu. [Tab] opens it on your ITEMS and closes it again from any page;
-- [M] opens it on the MAP. Q / E step through the pages.
--   ITEMS     the attache case (Modules.FieldItems, Dec 22 2026)
--   SETTINGS  the same settings as the title screen
--   FILES     notes, logs and letters found in the ward (WardFiles keeps the
--             collection; [Enter] or clicking a selected file opens the reader).
--   MAP       Yomikawa Ward from above (baked into Modules.MapData by the map
--             bake): you, your squad, extraction points, supply caches, dropped
--             bags and the current objective.  [M] opens it.
--   CRAFTING  recipe tree + crafting list with on-hand counts. The inventory's
--             CRAFT tab opens it. Crafting is validated by the server
--             (ItemUseServer) and mirrored into _G.INVENTORY like before.
-- Map: drag to move, mouse wheel / + - to zoom, [H] current location.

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
local MK           = require(Modules:WaitForChild("MenuKit"))
local FieldItems   = require(Modules:WaitForChild("FieldItems"))
local FieldCraft   = require(Modules:WaitForChild("FieldCraft"))
local FieldArmory  = require(Modules:WaitForChild("FieldArmory"))
-- the map is of the ward: there is nothing on it for you while you are in the Sanctuary
local IS_LOBBY     = require(Modules:WaitForChild("PlaceConfig")).isLobby()
local IS_ROAD      = not IS_LOBBY and require(Modules.PlaceConfig).matchMode() == "Endless" -- Tokyo Death Highway: the MAP page is the road

local OSWALD = "rbxasset://fonts/families/Oswald.json"
local GOTHAM = "rbxasset://fonts/families/RobotoCondensed.json"
local function oswald(w) return Font.new(OSWALD, Enum.FontWeight.Bold) end
local function gotham(w) return Font.new(GOTHAM, w or Enum.FontWeight.Regular) end

-- the shared palette (MenuKit.C)
local BONE, SOFT, DIM, FAINT, LINE = MK.C.BONE, MK.C.SOFT, MK.C.DIM, MK.C.FAINT, MK.C.LINE
local INK, PANEL, AMBER, RED, GREEN, CYAN = MK.C.INK, MK.C.PANEL, MK.C.AMBER, MK.C.RED, MK.C.GREEN, MK.C.CYAN
local ACCENT = MK.C.ACCENT
local ORANGE = Color3.fromRGB(202, 122, 84)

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
	l.TextSize = math.max(p.size or 16, MK.MIN_TEXT)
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

-- objective: on the map, where you need it (parented to the map window below)
local objBox = frame(root, { Name = "Objective", Position = UDim2.fromOffset(16, 16), Size = UDim2.fromOffset(620, 100), BackgroundColor3 = INK, BackgroundTransparency = 0.12 })
frame(objBox, { Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = ACCENT })
local objIcon = frame(objBox, { Size = UDim2.fromOffset(12, 12), Position = UDim2.fromOffset(22, 20), Rotation = 45, BackgroundTransparency = 1 })
local objIconStroke = stroke(objIcon, BONE, 0, 1.5)
local objTitle = text(objBox, "", { font = oswald(), size = 26, sz = UDim2.fromOffset(560, 34), pos = UDim2.fromOffset(48, 8) })
objTitle.TextTruncate = Enum.TextTruncate.AtEnd
local objSteps = {}
for i = 1, 2 do
	objSteps[i] = text(objBox, "", { size = 17, color = SOFT, sz = UDim2.fromOffset(560, 24), pos = UDim2.fromOffset(48, 42 + (i - 1) * 25) })
	objSteps[i].TextTruncate = Enum.TextTruncate.AtEnd
end

-- tab bar, top: Q [ITEMS] [CRAFTING] [MAP] [FILES] [SETTINGS] E
local KeyCapUI = require(Modules:WaitForChild("KeyCapUI"))
local tabBar = frame(root, { Name = "Tabs", Position = UDim2.fromOffset(150, 50), Size = UDim2.fromOffset(1300, 60), BackgroundTransparency = 1 })
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 44), SortOrder = Enum.SortOrder.LayoutOrder, Parent = tabBar })
local TABS = IS_LOBBY and { "items", "armory", "craft", "files", "settings" } or { "items", "armory", "craft", "map", "files", "settings" }
local TAB_LABEL = { map = "MAP", items = "INVENTORY", armory = "ARMORY", craft = "CRAFTING", files = "FILES", settings = "SETTINGS" }
local tabButtons = {}
local prevBtn = KeyCapUI.make(tabBar, "Q", 32, { button = true })
prevBtn.LayoutOrder = 0
local nextBtn = KeyCapUI.make(tabBar, "E", 32, { button = true })
nextBtn.LayoutOrder = 99
for i, id in ipairs(TABS) do
	local b = button(tabBar, MK.track(TAB_LABEL[id]), { font = oswald(Enum.FontWeight.Bold), size = 32, color = DIM, bgT = 1, sz = UDim2.fromOffset(0, 60) })
	b.AutomaticSize = Enum.AutomaticSize.X
	b.LayoutOrder = i
	b.Name = id
	frame(b, { Name = "Under", Size = UDim2.new(1, 0, 0, 4), Position = UDim2.new(0, 0, 1, -2), BackgroundColor3 = ACCENT, Visible = false })
	tabButtons[id] = b
end
frame(root, { Name = "TabRule", Position = UDim2.fromOffset(150, 111), Size = UDim2.fromOffset(1620, 1), BackgroundColor3 = LINE, BackgroundTransparency = 0.8 })
-- yen, top right (the same place on every screen)
local yenBig = text(root, "", { font = oswald(), size = 40, color = AMBER, sz = UDim2.fromOffset(400, 48), pos = UDim2.fromOffset(1770, 56), anchor = Vector2.new(1, 0), x = Enum.TextXAlignment.Right })

-- footer: [TAB] BACK, then this page's keys
local setHints = MK.footer(root, {}, function() if _G.CloseFieldMenu then _G.CloseFieldMenu() end end)

local pageMap = frame(root, { Name = "MapPage", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
local pageCraft = frame(root, { Name = "CraftPage", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false })
local pageFiles = frame(root, { Name = "FilesPage", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false })
local pageItems = frame(root, { Name = "ItemsPage", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false })
local pageArmory = frame(root, { Name = "ArmoryPage", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false })
local pageSettings = frame(root, { Name = "SettingsPage", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false })
local settingsScroll = new("ScrollingFrame", { Name = "Scroll", Position = UDim2.fromOffset(150, 140), Size = UDim2.fromOffset(1620, 825), BackgroundTransparency = 1,
	BorderSizePixel = 0, ScrollBarThickness = 7, ScrollBarImageColor3 = BONE, ScrollingDirection = Enum.ScrollingDirection.Y, VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
	ElasticBehavior = Enum.ElasticBehavior.Never, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Parent = pageSettings })

---------------------------------------------------------------------------
-- MAP page
---------------------------------------------------------------------------
local WIN = { x = 150, y = 136, w = 1560, h = 826 }
local win = frame(pageMap, { Name = "MapWindow", Position = UDim2.fromOffset(WIN.x, WIN.y), Size = UDim2.fromOffset(WIN.w, WIN.h),
	BackgroundColor3 = Color3.fromRGB(9, 10, 12), ClipsDescendants = true, Active = true })
stroke(win, LINE, 0.55)
for _, c in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
	local ox = c[1] == 0 and WIN.x - 6 or WIN.x + WIN.w + 6
	local oy = c[2] == 0 and WIN.y - 6 or WIN.y + WIN.h + 6
	frame(pageMap, { Size = UDim2.fromOffset(22, 2), Position = UDim2.fromOffset(c[1] == 0 and ox or ox - 22, c[2] == 0 and oy or oy - 2), BackgroundColor3 = BONE, BackgroundTransparency = 0.3 })
	frame(pageMap, { Size = UDim2.fromOffset(2, 22), Position = UDim2.fromOffset(c[1] == 0 and ox or ox - 2, c[2] == 0 and oy or oy - 22), BackgroundColor3 = BONE, BackgroundTransparency = 0.3 })
end

objBox.Parent = win
objBox.ZIndex = 40
for _, d in ipairs(objBox:GetDescendants()) do if d:IsA("GuiObject") then d.ZIndex = 41 end end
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
if not IS_LOBBY and not IS_ROAD then task.delay(4, buildMap) end

-- window furniture (on its own plate: the baked map runs under this corner)
local titlePlate = frame(win, { Name = "TitlePlate", Position = UDim2.new(0, 12, 1, -78), Size = UDim2.fromOffset(300, 66), BackgroundColor3 = INK, ZIndex = 39 })
stroke(titlePlate, LINE, 0.75)
text(win, "YOMIKAWA WARD", { font = oswald(), size = 30, transp = 0.1, sz = UDim2.fromOffset(500, 36), pos = UDim2.new(0, 22, 1, -66), z = 40 })
text(win, "ONE SQUARE IS 12 METRES", { font = gotham(Enum.FontWeight.Bold), size = 12, color = DIM, sz = UDim2.fromOffset(500, 18), pos = UDim2.new(0, 24, 1, -30), z = 40 })

local statusBox = frame(win, { Name = "Status", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 16), Size = UDim2.fromOffset(250, 92),
	BackgroundColor3 = INK, BackgroundTransparency = 0, ZIndex = 40 })
stroke(statusBox, LINE, 0.75)
local statusNames = {}
local function statusRow(i, name)
	statusNames[i] = text(statusBox, name, { size = 12, color = DIM, font = gotham(Enum.FontWeight.Bold), pos = UDim2.fromOffset(14, 10 + (i - 1) * 26), sz = UDim2.fromOffset(110, 20), z = 41 })
	return text(statusBox, "", { size = 15, font = gotham(Enum.FontWeight.Medium), pos = UDim2.fromOffset(236, 10 + (i - 1) * 26), anchor = Vector2.new(1, 0),
		sz = UDim2.fromOffset(150, 20), x = Enum.TextXAlignment.Right, z = 41 })
end
local stRound = statusRow(1, "ROUND")
local stThreat = statusRow(2, "NOISE")
local stEvac = statusRow(3, "WAYS HOME")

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

local LEGEND = { { "you", "You" }, { "squad", "Squad" }, { "evac", "Way home" }, { "supply", "Supply crate" },
	{ "medical", "Medical cabinet" }, { "weapon", "Weapon case" }, { "searched", "Searched" }, { "bag", "Dropped bag" } }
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
local zoomCol = frame(pageMap, { Position = UDim2.fromOffset(WIN.x + WIN.w + 20, WIN.y + 150), Size = UDim2.fromOffset(40, 430), BackgroundTransparency = 1 })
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
			stEvac.Text = "COMING " .. mmss((calling:GetAttribute("EndsAt") or 0) - now())
			stEvac.TextColor3 = RED
		else
			stEvac.Text = ready .. " OPEN"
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
		stEvac.Text = total .. " PLACES"
		stEvac.TextColor3 = BONE
	end

	local war = workspace:GetAttribute("MatchMode") == "War" -- (ops 1)
	if war then
		local me = player:GetAttribute("WarSide") or 1
		local assault = workspace:GetAttribute("War_Kind") == "assault"
		local tickets = workspace:GetAttribute("War_Kind") == "invasion"
		local left = math.max(0, (workspace:GetAttribute("War_EndsAt") or 0) - now())
		statusNames[1].Text, statusNames[2].Text, statusNames[3].Text = assault and "ATTACKERS LEFT" or tickets and "YOUR TICKETS" or "YOUR ARMY", assault and "PLACE" or tickets and "THEIR TICKETS" or "THE ENEMY", "TIME LEFT"
		stRound.Text = tostring(workspace:GetAttribute(assault and "War_Tickets" or (tickets and "War_Left" or "War_Score") .. me) or 0)
		stThreat.Text = assault and ("%d OF 4"):format(workspace:GetAttribute("War_Line") or 1) or tostring(workspace:GetAttribute((tickets and "War_Left" or "War_Score") .. (3 - me)) or 0)
		stEvac.Text = mmss(left)
		stRound.TextColor3, stThreat.TextColor3, stEvac.TextColor3 = BONE, BONE, BONE
		if workspace:GetAttribute("War_Kind") == "swarm" then
			statusNames[1].Text, statusNames[2].Text, statusNames[3].Text = "LIVES", "KILLED", "PLACE"
			stRound.Text, stThreat.Text, stEvac.Text = tostring(workspace:GetAttribute("War_SwarmLives") or 0), tostring(workspace:GetAttribute("War_SwarmKills") or 0), ("%d OF 4"):format(workspace:GetAttribute("War_SwarmStage") or 1)
		end
		legend.Visible = false
		for _, e in pairs(evacPins) do e.pin.Visible = false end
		local wm = workspace:FindFirstChild("WarMap")
		for i, k in ipairs(assault and { "Line1", "Line2", "Line3", "Line4" } or workspace:GetAttribute("War_Kind") == "swarm" and {} or { "A", "B", "C" }) do
			local w = wm and wm:FindFirstChild(k)
			if w then
				local key = "war" .. k
				local e = evacPins[key]
				if not e then
					local p = pin(27)
					placePin(p, toMap(w.Position))
					local g = frame(p, { Size = UDim2.fromOffset(30, 30), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = INK, ZIndex = 27 })
					e = { pin = p, stroke = stroke(g, BONE, 0, 2), letter = text(g, assault and tostring(i) or k, { font = oswald(), size = 20, sz = UDim2.fromScale(1, 1), x = Enum.TextXAlignment.Center, z = 28 }) }
					e.stroke = g:FindFirstChildOfClass("UIStroke")
					evacPins[key] = e
				end
				e.pin.Visible = true
				local own = w:GetAttribute("Owner") or 0
				local col = own == 0 and BONE or own == me and CYAN or RED
				e.stroke.Color, e.letter.TextColor3 = col, col
			end
		end
	end
	-- supply caches
	local caches = not war and workspace:FindFirstChild("LootContainers") or nil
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
-- Open / close / pages
---------------------------------------------------------------------------
---------------------------------------------------------------------------
-- FILES page (the collection lives in _G.WARD_FILES, kept by WardFiles)
---------------------------------------------------------------------------
local fileListPanel = frame(pageFiles, { Name = "List", Position = UDim2.fromOffset(150, 150), Size = UDim2.fromOffset(560, 800),
	BackgroundColor3 = INK, BackgroundTransparency = 0.35 })
stroke(fileListPanel, LINE, 0.85)
local filesCount = text(fileListPanel, "", { font = oswald(), size = 24, pos = UDim2.fromOffset(24, 14), sz = UDim2.fromOffset(500, 32) })
local fileScroll = new("ScrollingFrame", { Position = UDim2.fromOffset(12, 60), Size = UDim2.new(1, -24, 1, -72), BackgroundTransparency = 1,
	BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = LINE, CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = fileListPanel })
new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, Parent = fileScroll })

local readPanel = frame(pageFiles, { Name = "Read", Position = UDim2.fromOffset(750, 150), Size = UDim2.fromOffset(1020, 800),
	BackgroundColor3 = INK, BackgroundTransparency = 0.35 })
stroke(readPanel, LINE, 0.85)
local rCategory = text(readPanel, "", { font = gotham(Enum.FontWeight.Bold), size = 13, color = DIM, pos = UDim2.fromOffset(40, 34), sz = UDim2.fromOffset(812, 18) })
local rTitle = text(readPanel, "", { font = oswald(), size = 34, pos = UDim2.fromOffset(40, 56), sz = UDim2.fromOffset(812, 44) })
local rRule = frame(readPanel, { Size = UDim2.fromOffset(812, 1), Position = UDim2.fromOffset(40, 112), BackgroundColor3 = LINE, BackgroundTransparency = 0.6 })
local rScroll = new("ScrollingFrame", { Position = UDim2.fromOffset(40, 130), Size = UDim2.fromOffset(824, 560), BackgroundTransparency = 1,
	BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = LINE, CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = readPanel })
local rBody = text(rScroll, "", { size = 20, color = SOFT, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.new(1, -24, 0, 0) })
rBody.AutomaticSize = Enum.AutomaticSize.Y
rBody.LineHeight = 1.18
local viewBtn = MK.primary(readPanel, "Read", { key = "Enter", sz = UDim2.fromOffset(420, 66), pos = UDim2.fromOffset(40, 706) })
local rEmpty = text(readPanel, "No files yet.\n\nNotes, logs and letters are lying around out there. Read one and you keep it.",
	{ size = 20, color = DIM, wrap = true, x = Enum.TextXAlignment.Center, sz = UDim2.fromOffset(600, 200),
	pos = UDim2.fromScale(0.5, 0.45), anchor = Vector2.new(0.5, 0.5) })

local fileRows, fileOrder, fileSel = {}, {}, nil
local function showFile(id)
	local store = _G.WARD_FILES or {}
	local f = id and store.byId and store.byId[id]
	fileSel = f and id or nil
	local has = f ~= nil
	rEmpty.Visible = not has
	rCategory.Visible, rTitle.Visible, rRule.Visible, rScroll.Visible, viewBtn.Visible = has, has, has, has, has and not f.locked
	if f then
		rCategory.Text = string.upper(f.category or "")
		rTitle.Text = f.title
		rBody.Text = f.body
		rScroll.CanvasPosition = Vector2.zero
	end
	for rid, b in pairs(fileRows) do
		local on = rid == fileSel
		b.BackgroundTransparency = on and 0 or 1
		b.TextColor3 = on and BONE or rid:sub(1, 1) == "?" and DIM or SOFT
	end
	local row = fileSel and fileRows[fileSel] -- keep the chosen one in sight
	if row and row.AbsoluteSize.Y > 0 then
		local y, win = row.AbsolutePosition.Y - fileScroll.AbsolutePosition.Y, fileScroll.AbsoluteWindowSize.Y
		local by = y < 34 and y - 34 or y + row.AbsoluteSize.Y > win - 8 and y + row.AbsoluteSize.Y - win + 8 or 0
		if by ~= 0 then fileScroll.CanvasPosition += Vector2.new(0, by) end
	end
end

local function openSelectedFile()
	if fileSel and fileSel:sub(1, 1) ~= "?" and _G.OpenFileReader then sound(SND_CLICK, 0.3); _G.OpenFileReader(fileSel) end
end

local function refreshFiles()
	local store = _G.WARD_FILES or { list = {}, byId = {}, total = 0, categories = {} }
	for _, c in ipairs(fileScroll:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	fileRows, fileOrder = {}, {}
	local list = store.list or {}
	filesCount.Text = ("FILES   %d / %d"):format(store.count or #list, math.max(store.total or 0, store.count or #list))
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

local road = nil
if IS_ROAD then
	for _, c in ipairs(pageMap:GetChildren()) do if c:IsA("GuiObject") then c.Visible = false end end
	local okRoad, RoadMap = pcall(require, Modules:WaitForChild("RoadMap", 5))
	if okRoad and RoadMap then road = RoadMap.build(pageMap) end
end
local isOpen, page = false, "map"
local dragging, dragLast = false, nil
local craft = FieldCraft.build(pageCraft)
local armory = FieldArmory.build(pageArmory, { isLobby = IS_LOBBY, close = function() if _G.CloseFieldMenu then _G.CloseFieldMenu() end end })
local setPage   -- forward
local items = FieldItems.build(pageItems, gui, {
	close = function() if _G.CloseFieldMenu then _G.CloseFieldMenu() end end,
	craft = function(id) sound(SND_CLICK, 0.3) craft.selectFor(id) craft.keep = true setPage("craft") end,
})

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

setPage = function(p)
	if not tabButtons[p] then p = "items" end
	page = p
	pageMap.Visible = p == "map"
	pageSettings.Visible = p == "settings"
	items.setVisible(p == "items")
	craft.setVisible(p == "craft")
	armory.setVisible(p == "armory")
	pageFiles.Visible = p == "files"
	for id, b in pairs(tabButtons) do
		local on = id == p
		b.TextColor3 = on and BONE or DIM
		b.Under.Visible = on
	end
	setHints(p == "items" and items.hints()
		or p == "map" and not IS_ROAD and { { "H", "Find me", function() centerOnPlayer(math.max(view.zoom, 2.4)) end }, { "Drag", "Move" }, { "Wheel", "Zoom" } }
		or p == "craft" and craft.hints()
		or p == "armory" and armory.hints()
		or p == "files" and { { "W/S", "Choose" } }
		or {})
	if p == "files" then refreshFiles() elseif p == "map" then if road then road.step() else buildMap(); refreshMarkers() end
	elseif p == "settings" and not settingsScroll:GetAttribute("Built") and _G.PopulateRESettings then
		settingsScroll:SetAttribute("Built", true)
		_G.PopulateRESettings(settingsScroll, false)
	end
end

local SINK_KEYS = { Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D, Enum.KeyCode.Up, Enum.KeyCode.Down,
	Enum.KeyCode.Left, Enum.KeyCode.Right, Enum.KeyCode.Space }

local function open(p)
	if _G.MENU_OPEN or player:GetAttribute("IsDead") == true then return end
	if not isOpen then
		pcall(function() game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.Health, false) end)
		isOpen = true
		_G.FIELD_MENU_OPEN = true
		game:GetService("ProximityPromptService").Enabled = false
		_G.INVENTORY_OPEN = true -- blocks weapons, melee and the camera like the inventory does
		gui.Enabled = true
		blur.Enabled = true
		tween(blur, 0.25, { Size = 14 })
		backdrop.BackgroundTransparency = 1
		tween(backdrop, 0.2, { BackgroundTransparency = 0.1 })
		root.Position = UDim2.new(0.5, 0, 0.5, 14)
		tween(root, 0.3, { Position = UDim2.fromScale(0.5, 0.5) }, Enum.EasingStyle.Quint)
		sound(SND_CLICK, 0.3)
		MK.setMovement(false)
		ContextActionService:BindActionAtPriority("FieldMenuSink", function() return Enum.ContextActionResult.Sink end,
			false, Enum.ContextActionPriority.High.Value + 100, table.unpack(SINK_KEYS))
		centerOnPlayer(player:GetAttribute("InGame") == true and 2.2 or 2.8)
		renderObjective()
	end
	setPage(p or "items")
end

local function close()
	if not isOpen then return end
	isOpen = false
	dragging = false
	items.setVisible(false)
	craft.setVisible(false)
	armory.setVisible(false)
	_G.FIELD_MENU_OPEN = false
	task.delay(0.1, function() if not isOpen and not _G.HUB_OPEN then game:GetService("ProximityPromptService").Enabled = true end end)
	local invOpen = false
	_G.INVENTORY_OPEN = _G.OVERLAY_OPEN == true
	ContextActionService:UnbindAction("FieldMenuSink")
	if not _G.OVERLAY_OPEN then
		MK.setMovement(true)
	end
	gui.Enabled = false
	tween(blur, 0.15, { Size = 0 }).Completed:Connect(function() if not isOpen then blur.Enabled = false end end)
	if not invOpen then
		if _G.ApplyMouseMode then pcall(_G.ApplyMouseMode) else UIS.MouseBehavior = Enum.MouseBehavior.LockCenter end
	end
end

_G.OpenFieldMenu = open
_G.CloseFieldMenu = close
-- the old side panel's hooks (InventoryLogic), now all this menu
_G.OpenInventory = function(p) open(p or "items") end
_G.CloseInventory = close
_G.IsInventoryOpen = function() return isOpen and page == "items" end
_G.OpenInventoryToSettings = function() open("settings") end
-- the camera settings' field of view (Settings > CAMERA), every frame as before
_G.CAM_CFG = _G.CAM_CFG or { FOV = 70, PullbackZ = 5.4, ShoulderX = 1.6, HeightY = 1.7 }
RunService.Heartbeat:Connect(function()
	local cam = workspace.CurrentCamera
	if cam and _G.CAM_CFG and _G.CAM_CFG.FOV then cam.FieldOfView = _G.CAM_CFG.FOV end
end)

-- the WardFiles sync refreshes the FILES page if it's showing
_G.OnWardFilesChanged = function() if isOpen and page == "files" then refreshFiles() end end

local PAGE_ORDER = TABS
local function otherPage(dir)
	local i = table.find(PAGE_ORDER, page) or 1
	setPage(PAGE_ORDER[(i - 1 + (dir or 1)) % #PAGE_ORDER + 1])
	sound(SND_CLICK, 0.25)
end

for id, b in pairs(tabButtons) do
	b.Activated:Connect(function() if page ~= id then sound(SND_CLICK, 0.3); setPage(id) end end)
end
for _, b in pairs(tabButtons) do b.MouseEnter:Connect(function() sound(SND_HOVER, 0.15) end) end
prevBtn.Activated:Connect(function() otherPage(-1) end)
nextBtn.Activated:Connect(function() otherPage(1) end)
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
		if gp or IS_LOBBY then return end
		if isOpen and page == "map" then close() else open("map") end
		return
	end
	if Keybinds.is(input, "Inventory") and not (player.PlayerGui:FindFirstChild("SettingsGui") and player.PlayerGui.SettingsGui.Enabled) then
		-- the lobby hub and the settings window have their own way out
		if isOpen then close()
		elseif not _G.IS_RELOADING and not _G.HUB_OPEN and not UIS:GetFocusedTextBox() then open("items") end
		return
	end
	if not isOpen or Keybinds.capturing then return end
	if k == Enum.KeyCode.Escape or k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB then
		close()
	elseif k == Enum.KeyCode.Q or k == Enum.KeyCode.E or k == Enum.KeyCode.ButtonR1 or k == Enum.KeyCode.ButtonL1 then
		otherPage((k == Enum.KeyCode.Q or k == Enum.KeyCode.ButtonL1) and -1 or 1)
	elseif page == "items" then
		items.key(k)
	elseif page == "files" then
		if k == Enum.KeyCode.Up or k == Enum.KeyCode.W or k == Enum.KeyCode.DPadUp then
			stepFile(-1)
		elseif k == Enum.KeyCode.Down or k == Enum.KeyCode.S or k == Enum.KeyCode.DPadDown then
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
		craft.key(k)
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
	if page == "map" and not IS_ROAD then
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
	if page == "items" then items.step(dt) elseif page == "craft" then craft.step(dt) end
	acc += dt
	if acc < 0.25 then return end
	acc = 0
	local y = tonumber(player:GetAttribute("Yen"))
	yenBig.Text = y and ("\u{00A5} " .. tostring(math.floor(y)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")) or ""
	renderObjective()
	if page == "map" then
		if road then road.step() else refreshMarkers() end
	end
end)

applyView()

-- (real weapons 4) Dec 24 2026

-- (real weapons 6) Dec 24 2026

-- (road 1) Dec 24 2026: the Highway's notes and endings

-- (menu 2) Dec 25 2026

-- (modes 1) Dec 26 2026

-- (names 1) Jan 1 2027

-- (swarm 1) Jan 2 2027
