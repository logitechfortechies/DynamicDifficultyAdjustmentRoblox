-- PickupFeed
--
-- RE-style pickup notifications on the right: "Handgun Ammo x3" with the item
-- icon. Crafting materials get a CRAFTING MATERIAL header, crafted items say
-- CRAFTED, and a full inventory says NO ROOM. Picking up the same item again
-- within a few seconds adds to the existing line instead of stacking new ones.
--
-- API: _G.PushPickupFeed(itemId, quantity, opts)  opts = { crafted = true } | { full = true }
--      or a custom line: opts = { header = "OBTAINED FILE", name = "...", icon = "text:FILE", color = Color3 }
--      (itemId may be nil for custom lines). Key items get a KEY ITEM header.
-- Called by PickupClient (world pickups / loot), the FieldMenu crafting page,
-- WardFiles (files), SafeDial (safe rewards) and WalletShop (purchases).

local Players           = game:GetService("Players")
local TweenService      = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local Modules = ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Modules")
local ItemRegistry = require(Modules:WaitForChild("ItemRegistry"))
local okWT, WeaponThumb = pcall(require, Modules:WaitForChild("WeaponThumb", 5))
if not okWT then WeaponThumb = nil end

local OSWALD = "rbxasset://fonts/families/Oswald.json"
local GOTHAM = "rbxasset://fonts/families/RobotoCondensed.json"
local BONE  = Color3.fromRGB(232, 224, 210)
local AMBER = Color3.fromRGB(206, 174, 116) -- MenuKit.C.AMBER
local RED   = Color3.fromRGB(226, 64, 52)
local GREEN = Color3.fromRGB(140, 210, 150)

local LIFETIME  = 4.5
local MERGE_FOR = 3
local MAX_LINES = 6

-- anything used in a recipe counts as a crafting material
local MATERIAL = {}
for _, r in ipairs(ItemRegistry.Recipes or {}) do
	for _, ing in ipairs(r.ingredients) do MATERIAL[ing.id] = true end
end

local gui = Instance.new("ScreenGui")
gui.Name = "PickupFeed"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 35 -- above the FieldMenu so crafting results show there too
gui.Parent = player:WaitForChild("PlayerGui")

local holder = Instance.new("Frame")
holder.Name = "Feed"
holder.BackgroundTransparency = 1
-- bottom-right, stacking up from just above the weapon ring (the right column above it holds
-- the HUD cards; HudLayout, Nov 28 2026)
holder.AnchorPoint = Vector2.new(1, 1)
holder.Position = UDim2.new(1, -28, 1, -250)
holder.Size = UDim2.fromOffset(420, 420)
holder.Parent = gui
local scale = Instance.new("UIScale")
scale.Parent = holder
local layout = Instance.new("UIListLayout")
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
layout.Padding = UDim.new(0, 6)
layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
layout.Parent = holder

local function setIcon(img, raw)
	raw = raw and tostring(raw) or ""
	local badge = img:FindFirstChild("IconText")
	if raw:sub(1, 5) == "text:" then
		img.Image = ""
		if not badge then
			badge = Instance.new("TextLabel")
			badge.Name = "IconText"
			badge.BackgroundTransparency = 1
			badge.Size = UDim2.fromScale(0.96, 0.5)
			badge.Position = UDim2.fromScale(0.5, 0.5)
			badge.AnchorPoint = Vector2.new(0.5, 0.5)
			badge.TextScaled = true
			badge.FontFace = Font.new(OSWALD, Enum.FontWeight.Bold)
			badge.TextColor3 = BONE
			badge.Parent = img
		end
		badge.Text = raw:sub(6)
		return
	end
	if badge then badge:Destroy() end
	if raw:sub(1, 11) == "rbxthumb://" then img.Image = raw return end
	local id = raw:match("(%d+)")
	if not id then img.Image = "" return end
	local direct = "rbxassetid://" .. id
	img.Image = direct
	task.delay(0.4, function()
		if img.Parent and img.Image == direct and not img.IsLoaded then
			img.Image = "rbxthumb://type=Asset&id=" .. id .. "&w=150&h=150"
		end
	end)
end

-- slide the feed left of the inventory panel while that is open
do
	local shifted = nil
	game:GetService("RunService").Heartbeat:Connect(function()
		local inv = _G.IsInventoryOpen and _G.IsInventoryOpen() and not _G.FIELD_MENU_OPEN
		if inv == shifted then return end
		shifted = inv
		local offset = -28
		if inv then
			local panel = player.PlayerGui:FindFirstChild("InventoryGui") and player.PlayerGui.InventoryGui:FindFirstChild("InvPanel")
			offset = -(panel and panel.AbsoluteSize.X or 340) - 24
		end
		TweenService:Create(holder, TweenInfo.new(0.25, Enum.EasingStyle.Quad), { Position = UDim2.new(1, offset, 1, -250) }):Play()
	end)
end

local lines = {} -- newest last
local order = 0

local function removeLine(line)
	for i, l in ipairs(lines) do if l == line then table.remove(lines, i) break end end
	if line.frame.Parent then
		TweenService:Create(line.group, TweenInfo.new(0.35, Enum.EasingStyle.Sine), { GroupTransparency = 1 }):Play()
		task.delay(0.36, function() line.frame:Destroy() end)
	end
end

local function bump(line)
	line.expires = os.clock() + LIFETIME
	local token = {}
	line.token = token
	task.delay(LIFETIME, function()
		if line.token == token then removeLine(line) end
	end)
end

local function makeLine(kind, name, qty, iconRaw, opts, itemId)
	order += 1
	local hasHeader = kind ~= "pickup"
	local h = hasHeader and 58 or 44
	local frame = Instance.new("Frame")
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromOffset(420, h)
	frame.LayoutOrder = order
	frame.Parent = holder
	local group = Instance.new("CanvasGroup")
	group.BackgroundTransparency = 1
	group.Size = UDim2.fromScale(1, 1)
	group.GroupTransparency = 1
	group.Parent = frame

	local shade = Instance.new("Frame")
	shade.BorderSizePixel = 0
	shade.BackgroundColor3 = Color3.new(0, 0, 0)
	shade.Size = UDim2.fromScale(1, 1)
	shade.Parent = group
	local g = Instance.new("UIGradient")
	g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.55, 0.55), NumberSequenceKeypoint.new(1, 0.35) })
	g.Parent = shade
	local edge = Instance.new("Frame")
	edge.BorderSizePixel = 0
	edge.Size = UDim2.new(0, 2, 1, -10)
	edge.Position = UDim2.new(1, -2, 0, 5)
	edge.BackgroundColor3 = (opts and opts.color) or (kind == "full" and RED or (kind == "crafted" and GREEN or (kind == "material" and AMBER or BONE)))
	edge.BackgroundTransparency = 0.2
	edge.Parent = group

	local iconBox = Instance.new("ImageLabel")
	iconBox.BackgroundColor3 = Color3.fromRGB(16, 17, 19)
	iconBox.BackgroundTransparency = 0.2
	iconBox.BorderSizePixel = 0
	iconBox.Size = UDim2.fromOffset(36, 36)
	iconBox.AnchorPoint = Vector2.new(1, 1)
	iconBox.Position = UDim2.new(1, -12, 1, -4)
	iconBox.ScaleType = Enum.ScaleType.Fit
	iconBox.Parent = group
	local shown3d = WeaponThumb and itemId and WeaponThumb.apply(iconBox, itemId, {
		aspect = 1,
		transparency = kind == "full" and 0.5 or 0,
	})
	if not shown3d then
		setIcon(iconBox, iconRaw)
		if kind == "full" then iconBox.ImageTransparency = 0.5 end
	end

	local nameLabel = Instance.new("TextLabel")
	nameLabel.BackgroundTransparency = 1
	nameLabel.FontFace = Font.new(GOTHAM, Enum.FontWeight.Medium)
	nameLabel.TextSize = 18
	nameLabel.TextColor3 = kind == "full" and Color3.fromRGB(150, 146, 140) or BONE
	nameLabel.TextXAlignment = Enum.TextXAlignment.Right
	nameLabel.RichText = true
	nameLabel.Size = UDim2.new(1, -64, 0, 26)
	nameLabel.AnchorPoint = Vector2.new(0, 1)
	nameLabel.Position = UDim2.new(0, 0, 1, -9)
	nameLabel.TextStrokeTransparency = 0.7
	nameLabel.Parent = group

	if hasHeader then
		local head = Instance.new("TextLabel")
		head.BackgroundTransparency = 1
		head.FontFace = Font.new(GOTHAM, Enum.FontWeight.Bold)
		head.TextSize = 11
		head.TextXAlignment = Enum.TextXAlignment.Right
		head.Size = UDim2.new(1, -64, 0, 14)
		head.Position = UDim2.fromOffset(0, 6)
		head.Text = (opts and opts.header) or (kind == "full" and "NO ROOM IN YOUR INVENTORY" or (kind == "crafted" and "CRAFTED" or "CRAFTING MATERIAL"))
		head.TextColor3 = (opts and opts.color) or (kind == "full" and RED or (kind == "crafted" and GREEN or AMBER))
		head.Parent = group
	end

	local line = { frame = frame, group = group, nameLabel = nameLabel, name = name, qty = qty, kind = kind }
	local function setText()
		nameLabel.Text = line.qty > 1 and (line.name .. ('  <font color="#B4B0A8">\u{00D7}' .. line.qty .. "</font>")) or line.name
	end
	line.setText = setText
	setText()

	group.Position = UDim2.fromOffset(24, 0)
	TweenService:Create(group, TweenInfo.new(0.35, Enum.EasingStyle.Quint), { GroupTransparency = 0, Position = UDim2.new() }):Play()
	return line
end

_G.PushPickupFeed = function(itemId, quantity, opts)
	if _G.MENU_OPEN then return end
	opts = opts or {}
	quantity = math.max(1, math.floor(tonumber(quantity) or 1))
	local reg = itemId and ItemRegistry.get(itemId)
	if reg and reg.keyItem and not opts.header then
		opts.header = "KEY ITEM"
		opts.color = Color3.fromRGB(110, 190, 220)
	end
	local name = opts.name or (reg and reg.name) or tostring(itemId)
	local kind = opts.header and "custom" or (opts.full and "full" or (opts.crafted and "crafted" or (MATERIAL[itemId] and "material" or "pickup")))
	scale.Scale = math.clamp(camera.ViewportSize.Y / 1080, 0.6, 1.3)

	-- merge into a recent line for the same item
	for _, l in ipairs(lines) do
		if itemId and l.id == itemId and l.kind == kind and os.clock() - l.born < MERGE_FOR + LIFETIME and l.frame.Parent then
			l.qty += quantity
			l.setText()
			l.nameLabel.TextColor3 = Color3.new(1, 1, 1)
			TweenService:Create(l.nameLabel, TweenInfo.new(0.4), { TextColor3 = kind == "full" and Color3.fromRGB(150, 146, 140) or BONE }):Play()
			bump(l)
			return
		end
	end

	local line = makeLine(kind, name, quantity, opts.icon or (reg and reg.icon) or "", opts.header and opts or nil, itemId)
	line.id = itemId
	line.born = os.clock()
	table.insert(lines, line)
	bump(line)
	while #lines > MAX_LINES do removeLine(lines[1]) end
end
