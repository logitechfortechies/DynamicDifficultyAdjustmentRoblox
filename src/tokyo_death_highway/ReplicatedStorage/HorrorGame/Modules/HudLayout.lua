--!nocheck
-- HudLayout (client, both places) - Nov 28 2026
-- One canvas for every always-on HUD card, so they line up, share one scale and never overlap.
-- Roblox owns the top-left corner (its menu button, the chat button and the chat window), so the
-- HUD stays out of it: everything starts below Roblox's top bar.
--   Right       Sanctuary: ops card (LobbyHub)  ·  Ward: campaign / extraction, air support
--               then the objective / field orders and the daily contracts (ProgressHud)
--   BottomLeft  controls (ControlsHud), and under them the rank bar (ProgressHud)
--   Left        free (kept for later cards; starts below the chat window)
-- Roblox's own health bar is switched off here: the RE health display is the only one.
-- Cards are added to a column with a LayoutOrder; the column's UIListLayout stacks them, so a card
-- that hides or grows pushes the rest instead of sliding under them. The whole canvas hides while
-- a menu, the title screen, an overlay, the death screen or the convoy cinematic is up.
-- Look: the RE UI kit (MenuKit palette, Oswald kickers and titles, Gotham body text, square
-- PANEL boxes with a thin LINE stroke, KeyCapUI keys).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local StarterGui = game:GetService("StarterGui")

local Modules = script.Parent
local MK = require(Modules:WaitForChild("MenuKit"))
local KeyCapUI = require(Modules:WaitForChild("KeyCapUI"))
local C = MK.C
local player = Players.LocalPlayer

local H = {}
H.C = C
H.MARGIN = 24
H.TOP = 20
H.WIDTH = 300
H.GAP = 10
H.PANEL_T = 0.2      -- card background transparency
H.STROKE_T = 0.78    -- card outline transparency

function H.oswald(w) return MK.oswald(w or Enum.FontWeight.Medium) end
function H.gotham(w) return MK.gotham(w or Enum.FontWeight.Medium) end

-- thin spaces between letters: the tracked caps used by every kicker in the kit
function H.track(s)
	local out = {}
	for _, cp in utf8.codes(s) do table.insert(out, utf8.char(cp)) end
	return table.concat(out, "\u{2009}")
end

-- true while the always-on HUD should get out of the way
function H.hidden()
	if _G.MENU_OPEN == true or _G.FIELD_MENU_OPEN == true or _G.INVENTORY_OPEN == true or _G.OVERLAY_OPEN == true then return true end
	if _G.IsLobbyHubOpen and _G.IsLobbyHubOpen() == true then return true end
	if player:GetAttribute("IsDead") == true or player:GetAttribute("Boarded") == true or player:GetAttribute("Extracting") ~= nil then return true end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.Health <= 0
end

-- rookies (first raids) get the guidance cards; everyone else gets a quieter screen
function H.isRookie()
	if player:GetAttribute("Rookie") == true then return true end
	local raids = player:GetAttribute("Stat_Raids")
	return type(raids) == "number" and raids < 2
end

local gui, canvas, scale
local cols = {}

-- height of Roblox's top bar in screen pixels (menu / chat buttons live there)
local function topInset()
	local ok, a = pcall(function() return GuiService:GetGuiInset() end)
	return math.max(ok and a and a.Y or 0, 58)
end

-- only the RE health display: Roblox's own bar stays off (other scripts used to switch it back on)
function H.hideCoreHealth()
	pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false) end)
end

local function column(name, anchor, pos, halign, valign)
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.AnchorPoint = anchor
	f.Position = pos
	f.Size = UDim2.fromOffset(H.WIDTH, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	local l = Instance.new("UIListLayout")
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, H.GAP)
	l.HorizontalAlignment = halign
	l.VerticalAlignment = valign
	l.Parent = f
	f.Parent = canvas
	cols[name] = f
	return f
end

local function build()
	if gui and gui.Parent then return end
	local pg = player:WaitForChild("PlayerGui")
	gui = pg:FindFirstChild("TLN_Hud")
	if gui then gui:Destroy() end
	gui = Instance.new("ScreenGui")
	gui.Name = "TLN_Hud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 6
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = pg
	canvas = Instance.new("Frame")
	canvas.Name = "Canvas"
	canvas.BackgroundTransparency = 1
	canvas.Size = UDim2.fromScale(1, 1)
	canvas.Parent = gui
	scale = Instance.new("UIScale")
	scale.Parent = canvas
	column("Left", Vector2.new(0, 0), UDim2.fromOffset(H.MARGIN, 330), Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)
	column("Right", Vector2.new(1, 0), UDim2.new(1, -H.MARGIN, 0, 70), Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Top)
	column("BottomLeft", Vector2.new(0, 1), UDim2.new(0, H.MARGIN, 1, -H.MARGIN), Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Bottom)
	local cam = workspace.CurrentCamera
	local function rescale()
		local s = math.clamp(cam.ViewportSize.Y / 1080, 0.6, 1.3)
		scale.Scale = s
		canvas.Size = UDim2.fromScale(1 / s, 1 / s) -- UIScale shrinks the frame too: keep it full-screen
		-- below Roblox's top bar (screen pixels -> canvas pixels)
		local top = topInset() / s + 12
		cols.Right.Position = UDim2.new(1, -H.MARGIN, 0, top)
		-- below the chat window, which keeps roughly its screen size at any resolution
		cols.Left.Position = UDim2.fromOffset(H.MARGIN, (topInset() + 280) / s)
	end
	rescale()
	cam:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	-- Roblox's health bar off, and kept off
	H.hideCoreHealth()
	task.delay(1, H.hideCoreHealth)
	task.delay(3, H.hideCoreHealth)
	-- one check for the whole HUD (10 Hz is plenty for show / hide)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.1 then return end
		acc = 0
		local show = not H.hidden()
		if canvas.Visible ~= show then canvas.Visible = show end
	end)
end

function H.column(name)
	build()
	return cols[name]
end
function H.canvas()
	build()
	return canvas
end

-- a HUD card: PANEL box, LINE outline, 12 / 10 px padding; height follows its content unless h is given
function H.card(parent, order, h, name)
	local f = Instance.new("Frame")
	f.Name = name or "Card"
	f.LayoutOrder = order or 0
	f.BackgroundColor3 = C.PANEL
	f.BackgroundTransparency = H.PANEL_T
	f.BorderSizePixel = 0
	if h then
		f.Size = UDim2.fromOffset(H.WIDTH, h)
	else
		f.Size = UDim2.fromOffset(H.WIDTH, 0)
		f.AutomaticSize = Enum.AutomaticSize.Y
	end
	local s = Instance.new("UIStroke")
	s.Name = "Outline"
	s.Color = C.LINE
	s.Transparency = H.STROKE_T
	s.Thickness = 1
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = f
	local p = Instance.new("UIPadding")
	p.PaddingLeft, p.PaddingRight = UDim.new(0, 12), UDim.new(0, 12)
	p.PaddingTop, p.PaddingBottom = UDim.new(0, 9), UDim.new(0, 10)
	p.Parent = f
	f.Parent = parent
	return f, s
end

-- a vertical stack inside a card
function H.stack(parent, gap)
	local l = Instance.new("UIListLayout")
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, gap or 4)
	l.Parent = parent
	return l
end

-- text: { size, color, font, weight, order, h, align, wrap, name }
function H.text(parent, t, o)
	o = o or {}
	local l = Instance.new("TextLabel")
	l.Name = o.name or "Text"
	l.BackgroundTransparency = 1
	l.Text = t or ""
	l.TextSize = o.size or 14
	l.TextColor3 = o.color or C.BONE
	l.FontFace = o.font or H.gotham(o.weight)
	l.TextXAlignment = o.align or Enum.TextXAlignment.Left
	l.TextYAlignment = Enum.TextYAlignment.Center
	l.LayoutOrder = o.order or 0
	l.TextWrapped = o.wrap == true
	l.RichText = o.rich == true
	if o.wrap then
		l.Size = UDim2.new(1, 0, 0, 0)
		l.AutomaticSize = Enum.AutomaticSize.Y
	else
		l.Size = UDim2.new(1, 0, 0, o.h or ((o.size or 14) + 6))
		l.TextTruncate = Enum.TextTruncate.AtEnd
	end
	l.Parent = parent
	return l
end

-- the header line at the top of every card ("CONTRACTS · DAILY"): bone caps behind a red tick,
-- the same header the full-screen menus use
function H.kicker(parent, t, order, color)
	local l = H.text(parent, H.track(t), { size = 15, color = color or C.BONE, font = H.oswald(Enum.FontWeight.Bold), order = order or 0, h = 18, name = "Kicker" })
	local p = Instance.new("UIPadding")
	p.PaddingLeft = UDim.new(0, 12)
	p.Parent = l
	local tick = Instance.new("Frame")
	tick.Name = "Tick"
	tick.BorderSizePixel = 0
	tick.BackgroundColor3 = C.ACCENT
	tick.Size = UDim2.fromOffset(3, 14)
	tick.Position = UDim2.fromOffset(-12, 2)
	tick.Parent = l
	return l
end

-- a thin progress bar (track + amber fill); returns the track and the fill
function H.bar(parent, order, h)
	local b = Instance.new("Frame")
	b.Name = "Bar"
	b.LayoutOrder = order or 0
	b.Size = UDim2.new(1, 0, 0, h or 3)
	b.BackgroundColor3 = C.FAINT
	b.BorderSizePixel = 0
	b.Parent = parent
	local f = Instance.new("Frame")
	f.Name = "Fill"
	f.Size = UDim2.fromScale(0, 1)
	f.BackgroundColor3 = C.AMBER
	f.BorderSizePixel = 0
	f.Parent = b
	return b, f
end

-- [cap] ACTION hint (KeyCapUI) as a row item
function H.keyHint(parent, key, action, px, order)
	local row, cap, t = KeyCapUI.hint(parent, key, action, px or 18)
	row.LayoutOrder = order or 0
	return row, cap, t
end

return H
