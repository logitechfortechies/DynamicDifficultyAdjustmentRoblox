--!nocheck
-- WheelKit (ReplicatedStorage.HorrorGame.Modules, client, Dec 25 2026): one ring for every choice wheel (weapons [Q], shouts [V]).
--   local w = WheelKit.new("WeaponWheel", 46, { kicker = "WEAPONS", idle = "Move onto a weapon" })
--   w.set({ { name, sub, note, key, now = in your hands, dim = not possible, draw = function(holder, big) end, ... } })     up to 12
--   w.show({ { "Q", "Let go to take it" }, ... })   w.hide()   w.pick() -> the entry under the mouse or nil   w.hover(entry)   w.gui
-- The one style: dark, the chosen one red, what you hold brass, everything else bone. The ring pieces are pictures (Assets/UI/Wheel).
local RS, UIS = game:GetService("ReplicatedStorage"), game:GetService("UserInputService")
local MK = require(script.Parent:WaitForChild("MenuKit"))
local KeyCapUI = require(script.Parent:WaitForChild("KeyCapUI"))
local C, OSW, W = MK.C, MK.oswald, Enum.FontWeight
local K = {}
local FILL = { 116022321947497, 76548717183149, 73111108754211 }
local LINE = { 101127600986173, 130664728576800, 83507829639086 }
K.GESTURES = "rbxassetid://125716462570620" -- 3 x 3, 256 each
-- how many pieces -> { page, x, y, w, h in the picture, width, height on the screen, distance of its middle from the centre }
local CUT = { [4] = { 1, 0, 0, 837, 387, 558.0, 258.0, 264.3 }, [5] = { 1, 0, 391, 697, 357, 464.7, 238.0, 274.3 }, [6] = { 2, 0, 0, 594, 340, 396.0, 226.7, 279.9 }, [7] = { 2, 0, 344, 517, 330, 344.7, 220.0, 283.3 },
	[8] = { 2, 521, 344, 457, 323, 304.7, 215.3, 285.5 }, [9] = { 2, 0, 678, 410, 318, 273.3, 212.0, 287.1 }, [10] = { 2, 414, 678, 371, 315, 247.3, 210.0, 288.2 }, [11] = { 3, 0, 0, 339, 312, 226.0, 208.0, 289.0 }, [12] = { 3, 343, 0, 312, 311, 208.0, 207.3, 289.7 } }
local OUT, IN, MID = 390, 196, 294 -- the ring
local SIZE, CX, CY = 0.88, 960, 500
local HALF, MIDX, MIDY = Vector2.new(0.5, 0.5), Enum.TextXAlignment.Center, Enum.TextYAlignment.Center

K.GESTURES2 = "rbxassetid://105875197069911" -- (Dec 25) 10 quiet, 11 fall back, 12 get in: a row of three
K.ORDERS = "rbxassetid://130962728358516" -- (Jan 1 2027) 13 attack, 14 defend, 15 cover fire, 16 grenade, 17 smoke, 18 tank, 19 spread, 20 out, 21 gun, 22 drive, 23 regroup: four in a row
function K.gesture(holder, index, color) -- one of the drawn pictures
	if index > 12 then
		local i = index - 13
		return MK.new("ImageLabel", { Name = "Gesture", BackgroundTransparency = 1, Image = K.ORDERS, ImageRectSize = Vector2.new(256, 256), ImageRectOffset = Vector2.new(i % 4 * 256, i // 4 * 256),
			ImageColor3 = color or C.BONE, AnchorPoint = HALF, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Fit, ZIndex = holder.ZIndex + 1, Parent = holder })
	end
	local two = index > 9
	return MK.new("ImageLabel", { Name = "Gesture", BackgroundTransparency = 1, Image = two and K.GESTURES2 or K.GESTURES, ImageRectSize = Vector2.new(256, 256), ImageRectOffset = Vector2.new((index - 1) % 3 * 256, two and 0 or (index - 1) // 3 * 256),
		ImageColor3 = color or C.BONE, AnchorPoint = HALF, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Fit, ZIndex = holder.ZIndex + 1, Parent = holder })
end

function K.new(name, order, o)
	o = o or {}
	local w = { on = false }
	local gui, root, scale = MK.screen(name, order)
	w.gui = gui
	gui.DisplayOrder = 120 + order % 10 -- over the notices
	local veil = MK.frame(gui, { Name = "Veil", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.INK, BackgroundTransparency = 0.45, ZIndex = 1 })
	local ring = MK.frame(root, { Name = "Ring", Size = UDim2.fromOffset(0, 0), Position = UDim2.fromOffset(CX, CY), BackgroundTransparency = 1, ZIndex = 2 })
	local size = MK.new("UIScale", { Scale = SIZE, Parent = ring })
	-- the middle: what you are pointing at
	local hub = MK.frame(ring, { Name = "Hub", Size = UDim2.fromOffset(IN * 2 - 18, IN * 2 - 18), AnchorPoint = HALF, BackgroundColor3 = C.INK, BackgroundTransparency = 0.12, ZIndex = 3 })
	MK.corner(hub)
	MK.stroke(hub, C.BONE, 0.82, 1.5)
	local function line(y, h, p)
		p.x, p.anchor, p.sz, p.pos, p.z = MIDX, HALF, UDim2.new(1, -56, 0, h), UDim2.new(0.5, 0, 0.5, y), 5
		return MK.text(hub, "", p)
	end
	local kick = line(-132, 22, { font = OSW(W.Bold), size = 17, color = C.AMBER })
	local big = MK.frame(hub, { Name = "Big", AnchorPoint = HALF, Position = UDim2.new(0.5, 0, 0.5, -58), Size = UDim2.fromOffset(270, 104), BackgroundTransparency = 1, ZIndex = 4 })
	local title = line(30, 44, { font = OSW(W.Bold), size = 34, color = C.BONE })
	local sub = line(66, 28, { font = OSW(W.Medium), size = 22, color = C.AMBER })
	local note = line(104, 44, { font = MK.typewriter(), size = 20, color = C.SOFT, wrap = true })
	local needle = MK.frame(ring, { Name = "Needle", Size = UDim2.fromOffset(34, 5), AnchorPoint = HALF, BackgroundColor3 = C.ACCENT, ZIndex = 6, Visible = false })
	local foot = MK.frame(root, { Name = "Keys", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(CX, CY + OUT * SIZE + 26), Size = UDim2.fromOffset(1100, 34), BackgroundTransparency = 1, ZIndex = 4 })
	MK.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 34), SortOrder = Enum.SortOrder.LayoutOrder, Parent = foot })
	local slots, hot = {}, nil

	local function paint(s)
		local on = s == hot
		s.fill.ImageColor3 = on and C.ACCENT_DEEP or C.INK
		s.fill.ImageTransparency = on and 0.04 or 0.2
		s.line.ImageColor3 = on and C.ACCENT_HI or (s.e and s.e.now) and C.AMBER or C.BONE
		s.line.ImageTransparency = on and 0 or (s.e and s.e.now) and 0.15 or 0.84
		if s.nameT then
			local dim = s.e.dim and 0.55 or 0
			s.nameT.TextTransparency, s.subT.TextTransparency = dim, dim
			s.nameT.TextColor3 = (on or s.e.now) and C.BONE or C.SOFT
			s.subT.TextColor3 = on and C.BONE or C.SOFT
			if s.drawn then s.drawn.ImageColor3 = on and C.BONE or s.ink end
		end
	end
	function w.set(list)
		for _, s in ipairs(slots) do s.f:Destroy() end
		slots, hot = {}, nil
		local n = math.clamp(#list, 4, 12)
		local cut = CUT[n]
		local room = math.min(168, 2 * MID * math.sin(math.pi / n) - 26)
		for i = 1, n do
			local a = (i - 1) / n * math.pi * 2
			local e = list[i]
			local f = MK.frame(ring, { Name = "Piece" .. i, Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1, ZIndex = 2 })
			local function piece(pages, z)
				return MK.new("ImageLabel", { BackgroundTransparency = 1, Image = "rbxassetid://" .. pages[cut[1]], ImageRectOffset = Vector2.new(cut[2], cut[3]), ImageRectSize = Vector2.new(cut[4], cut[5]),
					AnchorPoint = HALF, Position = UDim2.fromOffset(math.sin(a) * cut[8], -math.cos(a) * cut[8]), Size = UDim2.fromOffset(cut[6], cut[7]), Rotation = math.deg(a), ZIndex = z, Parent = f })
			end
			local s = { f = f, a = a, e = e, fill = piece(FILL, 2), line = piece(LINE, 3) }
			if e then
				local box = MK.frame(f, { Name = "Text", AnchorPoint = HALF, Position = UDim2.fromOffset(math.sin(a) * MID, -math.cos(a) * MID), Size = UDim2.fromOffset(room, 124), BackgroundTransparency = 1, ZIndex = 4 })
				local pic = MK.frame(box, { Name = "Picture", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(room - 26, 66), BackgroundTransparency = 1, ZIndex = 4 })
				if e.draw then e.draw(pic, false) end
				s.drawn = pic:FindFirstChild("Gesture")
				s.ink = s.drawn and s.drawn.ImageColor3
				s.nameT = MK.text(box, e.name, { font = OSW(W.Bold), size = n > 9 and 19 or 24, x = MIDX, anchor = Vector2.new(0.5, 0), sz = UDim2.fromOffset(room + 20, 30), pos = UDim2.new(0.5, 0, 0, 69), z = 5 })
				s.nameT.TextTruncate = Enum.TextTruncate.AtEnd
				s.subT = MK.text(box, e.sub or "", { font = OSW(W.Medium), size = n > 9 and 16 or 19, color = C.DIM, x = MIDX, anchor = Vector2.new(0.5, 0), sz = UDim2.fromOffset(room + 20, 24), pos = UDim2.new(0.5, 0, 0, 98), z = 5 })
				if e.key then -- the number key, on the inner edge
					local r = IN + 20
					local cap = KeyCapUI.make(f, tostring(e.key), 24)
					cap.AnchorPoint, cap.Position = HALF, UDim2.fromOffset(math.sin(a) * r, -math.cos(a) * r)
					cap.ZIndex = 5
					for _, d in ipairs(cap:GetDescendants()) do if d:IsA("GuiObject") then d.ZIndex = 6 end end
				end
			end
			slots[i] = s
			paint(s)
		end
	end
	local function middle(e)
		for _, c in ipairs(big:GetChildren()) do c:Destroy() end
		kick.Text = MK.track(e and (e.kind or o.kicker) or o.kicker or "")
		title.Text = e and e.name or ""
		title.TextSize = #title.Text > 13 and 26 or 34
		sub.Text = e and e.sub or ""
		note.Text = e and (e.note or "") or (w.idle or o.idle or "")
		note.Position = UDim2.new(0.5, 0, 0.5, e and 104 or 0)
		if e and e.draw then e.draw(big, true) end
	end
	function w.hover(e)
		local s = nil
		for _, x in ipairs(slots) do if x.e == e and e ~= nil then s = x end end
		if s == hot then return end
		local old = hot
		hot = s
		if old then paint(old) end
		if s then paint(s) MK.sound(MK.SND.hover, 0.12) end
		middle(s and s.e or nil)
	end
	function w.pick()
		local m = UIS:GetMouseLocation()
		local v = workspace.CurrentCamera.ViewportSize
		local k = scale.Scale > 0 and scale.Scale or 1
		local dx, dy = (m.X - v.X / 2) / k, (m.Y - v.Y / 2) / k - (CY - 540)
		local far = math.sqrt(dx * dx + dy * dy) > 70
		needle.Visible = far
		if not far then return nil end
		local a = math.atan2(dx, -dy)
		needle.Position, needle.Rotation = UDim2.fromOffset(math.sin(a) * (IN - 14), -math.cos(a) * (IN - 14)), math.deg(a)
		local s = slots[math.floor(a / (math.pi * 2) * #slots + 0.5) % math.max(1, #slots) + 1]
		return s and s.e or nil
	end
	function w.show(keys)
		for _, c in ipairs(foot:GetChildren()) do if c:IsA("GuiObject") then c:Destroy() end end
		for i, h in ipairs(keys or {}) do
			local r = KeyCapUI.hint(foot, h[1], h[2], 28)
			r.LayoutOrder = i
		end
		w.on, hot = true, nil
		middle(nil)
		gui.Enabled = true
		veil.BackgroundTransparency, size.Scale = 1, SIZE * 0.86
		MK.tween(veil, 0.15, { BackgroundTransparency = 0.45 })
		MK.tween(size, 0.18, { Scale = SIZE }, Enum.EasingStyle.Quint)
		MK.sound(MK.SND.click, 0.2, 1.2)
	end
	function w.hide()
		w.on, hot = false, nil
		gui.Enabled, needle.Visible = false, false
	end
	return w
end
return K

-- (orders 2) Jan 1 2027
