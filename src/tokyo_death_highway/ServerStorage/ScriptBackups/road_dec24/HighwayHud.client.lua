--!nocheck
-- HighwayHud (StarterPlayerScripts) - rebuilt Dec 22 2026 on the shared kit (MenuKit + HudLayout), so the
-- Highway looks and works like the Sanctuary and the Ward.
--   top centre   trip strip: distance, how far to the next rest stop, time to nightfall
--   right        TRUCK (fuel, body, roof gun, cargo) and CALL (the AIR SUPPORT key: gunship, [P]: helicopter home;
--                H and V are heal and shout, so those two stay free)
--   centre       one big countdown while the helicopter is coming, or the bridge is under siege
--   full screen  one shop for the mechanic's bench and the trader ([W/S] choose, [Enter] buy, [Tab] back)
-- Server side: WaystationAction, HighwaySupportAction, ConvoyDropCargo; numbers come from workspace attributes.
local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local UIS               = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HG      = ReplicatedStorage:WaitForChild("HorrorGame", 10)
local Modules = HG and HG:WaitForChild("Modules", 8)
local PlaceConfig = Modules and require(Modules:WaitForChild("PlaceConfig", 8))
if PlaceConfig and PlaceConfig.matchMode() ~= "Endless" and workspace:GetAttribute("PlaceMode") ~= "Endless" then return end

local Cfg        = require(Modules:WaitForChild("HighwayConfig"))
local MK         = require(Modules:WaitForChild("MenuKit"))
local H          = require(Modules:WaitForChild("HudLayout"))
local KeyCapUI   = require(Modules:WaitForChild("KeyCapUI"))
local ItemStage  = require(Modules:WaitForChild("ItemStage"))
local ItemRegistry = require(Modules:WaitForChild("ItemRegistry"))
local Keybinds   = require(Modules:WaitForChild("Keybinds")) -- Settings > CONTROLS
local okThumb, WeaponThumb = pcall(require, Modules:WaitForChild("WeaponThumb", 5))
local Remotes    = HG:WaitForChild("Remotes")
local shopRem    = Remotes:WaitForChild("WaystationAction", 15)
local dropRem    = Remotes:WaitForChild("ConvoyDropCargo", 15)
local supportRem = Remotes:WaitForChild("HighwaySupportAction", 15)
local player     = Players.LocalPlayer
local C, new, frame, text = MK.C, MK.new, MK.frame, MK.text
local X = Enum.TextXAlignment
local SYM = "\u{00A5}"

local function attr(n, d) local v = workspace:GetAttribute(n) if v == nil then return d end return v end
local function num(n, d) return tonumber(workspace:GetAttribute(n)) or d or 0 end
local function fmt(n)
	local s = tostring(math.floor((tonumber(n) or 0) + 0.5))
	local k repeat s, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2") until k == 0
	return s
end
local function mmss(s) s = math.max(0, math.floor(s)) return ("%d:%02d"):format(s // 60, s % 60) end
local function busyMenu() return _G.MENU_OPEN or _G.INVENTORY_OPEN or _G.FIELD_MENU_OPEN or _G.OVERLAY_OPEN end
local canvas = H.canvas()

---------------------------------------------------------------------------
-- 1. Trip strip
---------------------------------------------------------------------------
local strip = frame(canvas, { Name = "TripStrip", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(640, 46),
	BackgroundColor3 = C.PANEL, BackgroundTransparency = H.PANEL_T })
MK.stroke(strip, C.LINE, H.STROKE_T)
frame(strip, { Name = "Tick", Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = C.ACCENT })
local kmL = text(strip, "0.0", { font = MK.oswald(Enum.FontWeight.Bold), size = 30, x = X.Right, sz = UDim2.fromOffset(84, 46), pos = UDim2.fromOffset(8, 0) })
local kmU = text(strip, "KM", { font = MK.oswald(), size = 15, color = C.DIM, sz = UDim2.fromOffset(30, 18), pos = UDim2.fromOffset(98, 20) })
local stopL = text(strip, "", { font = MK.oswald(), size = 16, color = C.SOFT, sz = UDim2.fromOffset(220, 20), pos = UDim2.fromOffset(148, 6) })
local stopR = text(strip, "", { font = MK.oswald(Enum.FontWeight.Bold), size = 16, x = X.Right, sz = UDim2.fromOffset(120, 20), pos = UDim2.fromOffset(348, 6) })
local track = frame(strip, { Size = UDim2.fromOffset(320, 4), Position = UDim2.fromOffset(148, 32), BackgroundColor3 = C.FAINT })
local legFill = frame(track, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.BONE })
frame(track, { Size = UDim2.fromOffset(3, 12), Position = UDim2.new(1, -1, 0, -4), BackgroundColor3 = C.ACCENT })
local phaseL = text(strip, "", { font = MK.oswald(), size = 13, color = C.DIM, x = X.Right, sz = UDim2.fromOffset(130, 16), pos = UDim2.new(1, -142, 0, 5) })
local phaseR = text(strip, "", { font = MK.oswald(Enum.FontWeight.Bold), size = 20, x = X.Right, sz = UDim2.fromOffset(130, 22), pos = UDim2.new(1, -142, 0, 19) })

---------------------------------------------------------------------------
-- 2. Truck card and call card (right column)
---------------------------------------------------------------------------
local right = H.column("Right")
local truck = H.card(right, 1, 112, "Truck")
H.kicker(truck, "TRUCK", 1)
local speedL = text(truck, "", { font = MK.oswald(Enum.FontWeight.Medium), size = 15, color = C.SOFT, x = X.Right, sz = UDim2.fromOffset(120, 18), pos = UDim2.new(1, -120, 0, 0) })
local function meter(y, name)
	text(truck, name, { font = MK.oswald(), size = 15, color = C.SOFT, sz = UDim2.fromOffset(48, 18), pos = UDim2.fromOffset(0, y) })
	local b = frame(truck, { Position = UDim2.fromOffset(52, y + 6), Size = UDim2.new(1, -104, 0, 6), BackgroundColor3 = C.FAINT })
	local f = frame(b, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.BONE })
	local v = text(truck, "", { font = MK.oswald(Enum.FontWeight.Bold), size = 15, x = X.Right, sz = UDim2.fromOffset(46, 18), pos = UDim2.new(1, -46, 0, y) })
	return function(r, label, color)
		r = math.clamp(r, 0, 1)
		f.Size = UDim2.fromScale(r, 1)
		f.BackgroundColor3 = color or (r < 0.25 and C.RED or C.BONE)
		v.Text = label or (math.ceil(r * 100) .. "%")
		v.TextColor3 = r < 0.25 and C.RED or C.BONE
	end
end
local setFuel, setBody = meter(24, "FUEL"), meter(46, "BODY")
local loadL = text(truck, "", { font = MK.oswald(), size = 15, color = C.SOFT, sz = UDim2.new(1, 0, 0, 18), pos = UDim2.fromOffset(0, 72) })

local call = H.card(right, 2, 96, "Call")
H.kicker(call, "CALL", 1)
local function callRow(y, key, name, action)
	local row = new("TextButton", { Name = name, Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 26), Position = UDim2.fromOffset(0, y), Parent = call })
	local cap = KeyCapUI.make(row, key, 22)
	cap.AnchorPoint = Vector2.new(0, 0.5)
	cap.Position = UDim2.new(0, 0, 0.5, 0)
	local n = text(row, name, { font = MK.oswald(), size = 16, sz = UDim2.new(1, -140, 1, 0), pos = UDim2.fromOffset(34, 0) })
	local s = text(row, "", { font = MK.oswald(Enum.FontWeight.Bold), size = 15, x = X.Right, sz = UDim2.fromOffset(150, 26), pos = UDim2.new(1, -150, 0, 0) })
	row.Activated:Connect(function() if supportRem then supportRem:FireServer(action) end end)
	return function(status, color, on)
		s.Text, s.TextColor3 = status, color or C.BONE
		n.TextColor3 = on and C.BONE or C.DIM
		cap.BackgroundTransparency = on and 0.1 or 0.6
	end, cap
end
local setGunship, gunCap = callRow(22, Keybinds.keyName("AirSupport"), "Gunship", "CallGunship")
Keybinds.Changed:Connect(function() KeyCapUI.relabel(gunCap, Keybinds.keyName("AirSupport")) end)
local setHeli = callRow(50, "P", "Fly home", "CallFlareEvac")

-- carrying something heavy: how to put it down
local carry = frame(canvas, { Name = "Carry", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -196), Size = UDim2.fromOffset(420, 40), BackgroundTransparency = 1, Visible = false })
local carryHint = KeyCapUI.hint(carry, "G", "Drop", 26)
carryHint.AnchorPoint = Vector2.new(0.5, 0.5)
carryHint.Position = UDim2.fromScale(0.5, 0.5)

---------------------------------------------------------------------------
-- 3. The big countdown
---------------------------------------------------------------------------
local alert = frame(canvas, { Name = "Alert", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 116), Size = UDim2.fromOffset(560, 86),
	BackgroundColor3 = C.PANEL, BackgroundTransparency = 0.12, Visible = false })
MK.stroke(alert, C.LINE, 0.7)
local alertTick = frame(alert, { Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = C.ACCENT })
local alertN = text(alert, "", { font = MK.oswald(Enum.FontWeight.Bold), size = 52, x = Enum.TextXAlignment.Center, sz = UDim2.fromOffset(120, 86), pos = UDim2.fromOffset(6, 0) })
local alertT = text(alert, "", { font = MK.oswald(Enum.FontWeight.Bold), size = 26, sz = UDim2.fromOffset(420, 34), pos = UDim2.fromOffset(132, 12) })
local alertS = text(alert, "", { font = MK.typewriter(), size = 17, color = C.SOFT, sz = UDim2.fromOffset(420, 24), pos = UDim2.fromOffset(132, 48) })
local lastTick = nil
local function setAlert(n, title, sub, hot)
	alert.Visible = title ~= nil
	if not title then lastTick = nil return end
	alertN.Text, alertT.Text, alertS.Text = tostring(n or ""), MK.track(title), sub or ""
	alertN.TextColor3 = hot and C.RED or C.BONE
	alertTick.BackgroundTransparency = hot and (math.sin(os.clock() * 8) + 1) * 0.3 or 0
	if hot and n ~= lastTick then lastTick = n MK.sound(MK.SND.click, 0.25, 1.3) end
end

---------------------------------------------------------------------------
-- 4. Shop screen (mechanic + trader)
---------------------------------------------------------------------------
local gui, root = MK.screen("HighwayShop", 38)
frame(gui, { Name = "Backdrop", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.INK, BackgroundTransparency = 0.12, ZIndex = 1 })
local titleL, capL = MK.title(root, "MECHANIC", "", { capW = 760 })
local yenBig = text(root, "", { font = MK.oswald(Enum.FontWeight.Medium), size = 40, color = C.AMBER, sz = UDim2.fromOffset(500, 48), pos = UDim2.fromOffset(1770, 70), anchor = Vector2.new(1, 0), x = X.Right, z = 3 })
text(root, "YOUR YEN", { font = MK.gotham(Enum.FontWeight.Bold), size = 14, color = C.DIM, sz = UDim2.fromOffset(500, 16), pos = UDim2.fromOffset(1770, 122), anchor = Vector2.new(1, 0), x = X.Right, z = 3 })
local listBox = frame(root, { Position = UDim2.fromOffset(150, 170), Size = UDim2.fromOffset(860, 780), BackgroundColor3 = C.INK, BackgroundTransparency = 0.35, ZIndex = 2 })
MK.stroke(listBox, C.LINE, 0.8)
local list = new("ScrollingFrame", { Position = UDim2.fromOffset(12, 12), Size = UDim2.new(1, -24, 1, -24), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4,
	ScrollBarImageColor3 = C.LINE, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 3, Parent = listBox })
new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
local side = frame(root, { Position = UDim2.fromOffset(1070, 170), Size = UDim2.fromOffset(700, 780), BackgroundTransparency = 1, ZIndex = 2 })
local stage = ItemStage.new(side, 700, 380, 3)
-- the truck itself on the plate, for everything that goes on it
local tv = new("ViewportFrame", { Name = "TruckView", Size = UDim2.fromOffset(700, 380), BackgroundTransparency = 1, Ambient = Color3.fromRGB(150, 148, 144), LightColor = Color3.fromRGB(255, 246, 230),
	LightDirection = Vector3.new(-0.6, -0.8, -0.5), ZIndex = 4, Visible = false, Parent = side })
local tcam = new("Camera", { FieldOfView = 30, Parent = tv })
tv.CurrentCamera = tcam
local truckModel, truckR, truckSpin = nil, 14, 0.6
local function showTruck()
	tv.Visible = true
	if truckModel then return end
	local v = workspace:FindFirstChild("Vehicles") and workspace.Vehicles:FindFirstChild("TLN_HMV")
	if not v then return end
	local was = v.Archivable v.Archivable = true
	local m = v:Clone() v.Archivable = was
	if not m then return end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then d.Anchored = true elseif not (d:IsA("Model") or d:IsA("Folder") or d:IsA("SurfaceAppearance") or d:IsA("SpecialMesh") or d:IsA("Decal") or d:IsA("Texture")) then pcall(function() d:Destroy() end) end
	end
	local cf, sz = m:GetBoundingBox()
	m:PivotTo(m:GetPivot() - cf.Position)
	truckR = math.max(sz.X, sz.Z) * 0.62
	m.Parent = tv
	truckModel = m
end
local dTag = text(side, "", { font = MK.gotham(Enum.FontWeight.Bold), size = 14, color = C.DIM, sz = UDim2.fromOffset(500, 18), pos = UDim2.fromOffset(0, 402), z = 3 })
local dName = text(side, "", { font = MK.oswald(Enum.FontWeight.Bold), size = 38, sz = UDim2.fromOffset(700, 46), pos = UDim2.fromOffset(0, 424), z = 3 })
local dDesc = text(side, "", { size = 20, color = C.SOFT, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(680, 84), pos = UDim2.fromOffset(0, 480), z = 3 })
local dPrice = text(side, "", { font = MK.oswald(Enum.FontWeight.Medium), size = 42, color = C.AMBER, sz = UDim2.fromOffset(280, 52), pos = UDim2.fromOffset(0, 600), z = 3 })
local dNote = text(side, "", { size = 18, color = C.DIM, sz = UDim2.fromOffset(700, 26), pos = UDim2.fromOffset(0, 744), z = 3 })
local buyBtn = MK.primary(side, "BUY", { key = "Enter", sz = UDim2.fromOffset(700, 78), pos = UDim2.fromOffset(0, 660), z = 4 })

local open, state = nil, { yen = 0 }
local rows, selected = {}, 1
local pendingAt = nil
local act, closeShop
local setHints = MK.footer(root, {}, function() closeShop() end)
setHints({ { "W/S", "Choose" }, { "Enter", "Buy", function() act() end } })

-- plain words for the bench; an upgrade line shows the next step only
local FIX = {
	{ key = "RefuelFull", name = "Fill the tank", desc = "Full tank. No fuel, no drive.", full = function() return num("HMV_Fuel") >= num("HMV_FuelMax", 100) - 0.5 end },
	{ key = "RepairHull", name = "Fix the truck", desc = "Body back to full.", full = function() return num("HMV_HullHP") >= num("HMV_HullMax", 1) - 1 end },
	{ key = "TurretAmmo", name = "Load the roof gun" },
}
local LINES = {
	{ stat = "armorTier", name = "Armor", tag = "UPGRADE", keys = { "ArmorTier1", "ArmorTier2", "ArmorTier3" } },
	{ stat = "engineTier", name = "Engine", tag = "UPGRADE", keys = { "EngineTier1", "EngineTier2" } },
	{ stat = "fuelTankTier", name = "Fuel tank", tag = "UPGRADE", keys = { "FuelTank1", "FuelTank2" } },
	{ stat = "plowTier", name = "Ram plow", tag = "UPGRADE", keys = { "PlowTier1", "PlowTier2" } },
}
local TAG = { CARGO = "FOR THE TRUCK", MEDICAL = "HEALING", AMMO = "AMMO", WEAPON = "GUN", SUPPORT = "CALL FOR HELP" }

local function entries()
	local out = {}
	if open == "bench" then
		for _, f in ipairs(FIX) do
			local u = Cfg.UPGRADES[f.key]
			if u then table.insert(out, { tag = "REPAIR", name = f.name, desc = f.desc or u.desc, cost = u.cost, truck = true, done = f.full and f.full() and "FULL" or nil,
				buy = function() shopRem:FireServer("BuyUpgrade", f.key) end }) end
		end
		for _, l in ipairs(LINES) do
			local have = tonumber(state[l.stat]) or 0
			local key = l.keys[have + 1]
			local u = key and Cfg.UPGRADES[key]
			table.insert(out, { tag = l.tag, name = l.name, pips = { have, #l.keys }, truck = true, desc = u and u.desc or "Nothing left to add.", cost = u and u.cost or 0,
				done = not u and "MAX" or nil, buy = function() shopRem:FireServer("BuyUpgrade", key) end })
		end
	else
		local n = tonumber(state.weldedCount) or 0
		local worth = math.floor((tonumber(state.weldedValue) or 0) * (tonumber(state.mult) or 1))
		table.insert(out, { sell = true, tag = "SELL", name = "Sell your cargo", truck = true, cost = worth, done = n == 0 and "EMPTY" or nil,
			desc = n > 0 and ("%d on the truck. The farther out you are, the more they pay: \u{00D7}%.2f here."):format(n, tonumber(state.mult) or 1) or "Nothing on the truck yet. Load relics on the back and bring them here.",
			buy = function() shopRem:FireServer("SellRelics") end })
		for _, e in ipairs(Cfg.TRADER_STOCK or {}) do
			local id = e.id or e.item or e.itemId
			table.insert(out, { tag = TAG[e.cat] or e.cat, name = e.name, desc = e.desc, cost = e.cost, id = id and ItemRegistry.get(id) and id or nil, truck = not (id and ItemRegistry.get(id)),
				buy = function() shopRem:FireServer("BuyTraderItem", e.key) end })
		end
	end
	return out
end

local function yenNow() return tonumber(player:GetAttribute("Yen")) or tonumber(state.yen) or 0 end
local function refresh()
	yenBig.Text = SYM .. " " .. fmt(yenNow())
	for i, r in ipairs(rows) do
		MK.row(r.btn, r.stroke, i == selected)
		local e = r.entry
		r.price.Text = e.done or ((e.sell and "+" or "") .. SYM .. " " .. fmt(e.cost))
		r.price.TextColor3 = e.done and C.DIM or (e.sell and C.GREEN) or (yenNow() >= e.cost and C.BONE or C.BAD)
	end
	local e = rows[selected] and rows[selected].entry
	if not e then return end
	if e.id then tv.Visible = false stage.show(e.id) else stage.show(nil) showTruck() end
	dTag.Text, dName.Text, dDesc.Text = e.tag or "", e.name, e.desc or ""
	local can = not e.done and (e.sell or yenNow() >= e.cost)
	dPrice.Text = e.done or ((e.sell and "+" or "") .. SYM .. " " .. fmt(e.cost))
	dPrice.TextColor3 = e.done and C.DIM or (e.sell and C.GREEN) or (can and C.AMBER or C.BAD)
	MK.setLabel(buyBtn, e.done and (e.sell and "NOTHING TO SELL" or "DONE") or (e.sell and "SELL ALL" or (can and "BUY" or "NOT ENOUGH YEN")))
	MK.setEnabled(buyBtn, can)
	if pendingAt and os.clock() - pendingAt > 2.5 then pendingAt = nil dNote.Text = "" end
end
local function build()
	for _, r in ipairs(rows) do r.btn:Destroy() end
	table.clear(rows)
	for i, e in ipairs(entries()) do
		local b = MK.button(list, "", { bg = C.PANEL, bgT = 0.35, sz = UDim2.new(1, -10, 0, 66), z = 3 })
		b.LayoutOrder = i
		local st = MK.stroke(b, C.BONE, 0.9)
		local x = 24
		if e.id then
			local ib = frame(b, { Size = UDim2.fromOffset(50, 50), Position = UDim2.fromOffset(14, 8), BackgroundColor3 = Color3.fromRGB(20, 21, 23), ZIndex = 4 })
			local ic = new("ImageLabel", { Size = UDim2.fromScale(0.88, 0.88), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 5, Parent = ib })
			if not (okThumb and WeaponThumb and WeaponThumb.apply(ic, e.id, { aspect = 1 })) then MK.setIcon(ic, ItemRegistry.get(e.id).icon) end
			x = 80
		end
		text(b, e.name, { font = MK.oswald(), size = 23, sz = UDim2.fromOffset(460, 30), pos = UDim2.fromOffset(x, 8), z = 4 })
		text(b, e.tag or "", { size = 14, color = C.DIM, sz = UDim2.fromOffset(300, 18), pos = UDim2.fromOffset(x, 39), z = 4 })
		if e.pips then for p = 1, e.pips[2] do frame(b, { Size = UDim2.fromOffset(26, 6), Position = UDim2.fromOffset(470 + (p - 1) * 32, 30), BackgroundColor3 = p <= e.pips[1] and C.BONE or C.FAINT, ZIndex = 4 }) end end
		local price = text(b, "", { font = MK.oswald(Enum.FontWeight.Medium), size = 25, sz = UDim2.fromOffset(220, 30), pos = UDim2.new(1, -20, 0.5, 0), anchor = Vector2.new(1, 0.5), x = X.Right, z = 4 })
		b.MouseEnter:Connect(function() MK.sound(MK.SND.hover, 0.12) end)
		b.Activated:Connect(function() if selected ~= i then MK.sound(MK.SND.click, 0.25) end selected = i refresh() end)
		rows[i] = { btn = b, stroke = st, price = price, entry = e }
	end
	selected = math.clamp(selected, 1, math.max(1, #rows))
	refresh()
end
local function move(d)
	if #rows == 0 then return end
	selected = (selected - 1 + d) % #rows + 1
	MK.sound(MK.SND.hover, 0.18)
	refresh()
	local r = rows[selected].btn
	local top, bottom = r.AbsolutePosition.Y, r.AbsolutePosition.Y + r.AbsoluteSize.Y
	local vt, vb = list.AbsolutePosition.Y, list.AbsolutePosition.Y + list.AbsoluteWindowSize.Y
	if top < vt then list.CanvasPosition -= Vector2.new(0, vt - top + 6) elseif bottom > vb then list.CanvasPosition += Vector2.new(0, bottom - vb + 6) end
end
function act()
	local e = rows[selected] and rows[selected].entry
	if not e or e.done or (not e.sell and yenNow() < e.cost) or not shopRem then MK.sound(MK.SND.click, 0.3, 0.6) return end
	MK.sound(MK.SND.click, 0.4)
	pendingAt = os.clock()
	dNote.Text = e.sell and "Sold." or ("Bought: " .. e.name .. (e.truck and open ~= "bench" and ". It is on the ground beside you." or "."))
	e.buy()
end
local function openShop(kind)
	if not open then MK.pushFocus("HighwayShop") MK.blur("HighwayShop", true) end
	if open ~= kind then selected = 1 end
	open = kind
	titleL.Text = MK.track(kind == "bench" and "MECHANIC" or "TRADER")
	capL.Text = kind == "bench" and "Daichi keeps the truck alive." or "Sell what you hauled. Buy what you need."
	dNote.Text = ""
	list.CanvasPosition = Vector2.zero
	build()
	gui.Enabled = true
end
function closeShop()
	if not open then return end
	open = nil
	gui.Enabled = false
	MK.blur("HighwayShop", false)
	MK.popFocus("HighwayShop")
	MK.sound(MK.SND.click, 0.3)
end
buyBtn.Activated:Connect(function() act() end)
if shopRem then
	shopRem.OnClientEvent:Connect(function(action, payload)
		payload = type(payload) == "table" and payload or {}
		local bench = action == "OpenShop" or action == "RefreshShop"
		if bench then
			state = type(payload.state) == "table" and table.clone(payload.state) or {}
		elseif action == "OpenTrader" or action == "RefreshTrader" then
			state = table.clone(payload)
		else return end
		state.yen = payload.yen
		if action:sub(1, 4) == "Open" then openShop(bench and "bench" or "trader")
		elseif open == (bench and "bench" or "trader") then build() end
	end)
end

---------------------------------------------------------------------------
-- 5. Keys
---------------------------------------------------------------------------
UIS.InputBegan:Connect(function(i, gp)
	local k = i.KeyCode
	if open then
		if MK.isBack(k) then closeShop()
		elseif k == Enum.KeyCode.W or k == Enum.KeyCode.Up or k == Enum.KeyCode.DPadUp then move(-1)
		elseif k == Enum.KeyCode.S or k == Enum.KeyCode.Down or k == Enum.KeyCode.DPadDown then move(1)
		elseif k == Enum.KeyCode.Return or k == Enum.KeyCode.ButtonA then act() end
		return
	end
	if gp or busyMenu() then return end
	if k == Enum.KeyCode.G and player:GetAttribute("CarryingCargo") then if dropRem then dropRem:FireServer() end
	elseif Keybinds.is(i, "AirSupport") then if supportRem then supportRem:FireServer("CallGunship") end
	elseif k == Enum.KeyCode.P then if supportRem then supportRem:FireServer("CallFlareEvac") end end
end)

---------------------------------------------------------------------------
-- 6. Live numbers (5 times a second is plenty; the shop's truck turns every frame)
---------------------------------------------------------------------------
local function hasFlare()
	for _, s in pairs(_G.INVENTORY or {}) do if type(s) == "table" and s.id == "FlareGun" then return true end end
	return false
end
local lastBiome = nil
local acc = 1
RunService.RenderStepped:Connect(function(dt)
	if open then
		stage.step(dt)
		if tv.Visible and truckModel then
			truckSpin += dt * 0.3
			local d = truckR / math.tan(math.rad(15)) * 0.62
			tcam.CFrame = CFrame.lookAt(Vector3.new(math.sin(truckSpin) * d, d * 0.28, math.cos(truckSpin) * d), Vector3.new(0, -0.6, 0))
		end
		if player:GetAttribute("IsDead") == true or player:GetAttribute("Downed") == true then closeShop() end
	end
	acc += dt
	if acc < 0.2 then return end
	acc = 0
	if open then refresh() end
	local t = workspace:GetServerTimeNow()
	local km = num("Highway_CurrentKm")
	kmL.Text = ("%.1f"):format(km)
	local leg = Cfg.WAYSTATION_KM
	local inStop = attr("Highway_InWaystation") == true
	if inStop then
		stopL.Text, stopR.Text = "REST STOP", "SAFE"
		stopR.TextColor3 = C.GREEN
		legFill.Size = UDim2.fromScale(1, 1)
	else
		local left = leg - (km % leg)
		if left < 0.05 then left = leg end
		stopL.Text, stopR.Text = "NEXT REST STOP", ("%.1f KM"):format(left)
		stopR.TextColor3 = C.BONE
		legFill.Size = UDim2.fromScale(1 - left / leg, 1)
	end
	local loopN = tonumber(attr("Loop_N"))
	if loopN then
		if loopN > 1 then kmL.Text, kmU.Text = tostring(loopN), "LOOP" else kmL.Text, kmU.Text = ("%.0f"):format(math.max(0, num("Loop_Len") - num("Loop_Left"))), "KM" end
		local left = num("Loop_Left")
		stopL.Text, stopR.Text = "THE TUNNEL", ("%.1f KM"):format(left)
		stopR.TextColor3 = C.BONE
		legFill.Size = UDim2.fromScale(math.clamp(1 - left / math.max(1, num("Loop_Len")), 0, 1), 1)
	end
	local phase = tostring(attr("Highway_TimePhase", "Day"))
	local pl = num("Highway_PhaseTimeLeft")
	phaseL.Text = phase == "BloodMoon" and "BLOOD MOON" or (phase == "Night" and "SUNRISE IN" or "NIGHT IN")
	phaseR.Text = mmss(pl)
	phaseR.TextColor3 = phase == "BloodMoon" and C.RED or ((phase ~= "Night" and pl < 30) and C.RED or C.BONE)
	phaseL.TextColor3 = phase == "BloodMoon" and C.RED or C.DIM

	if loopN and pl > 9000 then -- time does not move here
		phaseL.Text, phaseR.Text = "TIME", phase == "BloodMoon" and "RED MOON" or string.upper(phase)
		phaseL.TextColor3, phaseR.TextColor3 = C.DIM, phase == "BloodMoon" and C.RED or C.BONE
	end

	local fuel, fuelMax = num("HMV_Fuel"), math.max(1, num("HMV_FuelMax", Cfg.VEHICLE.MaxFuel))
	local spirit = num("HMV_SpiritFuel")
	if attr("HMV_SpiritActive") == true and spirit > 0 then setFuel(spirit / 100, nil, C.ACCENT_HI) else setFuel(fuel / fuelMax, attr("HMV_Stalled") == true and "EMPTY" or nil) end
	setBody(num("HMV_HullHP") / math.max(1, num("HMV_HullMax", Cfg.VEHICLE.BaseHullHP)))
	speedL.Text = ("%d KM/H"):format(num("HMV_Speed") < 2 and 0 or math.floor(num("HMV_Speed") * 1.15))
	loadL.Text = ("ROOF GUN %d   \u{00B7}   CARGO %d/%d"):format(num("HMV_TurretAmmo"), num("HMV_WeldedCount"), Cfg.MAX_WELDED_CARGO or 16)

	local item = player:GetAttribute("CarryingCargo")
	carry.Visible = item ~= nil and item ~= false
	if carry.Visible then
		local spec = Cfg.CARGO_ITEMS[item]
		local a = carryHint:FindFirstChild("Action", true)
		if a then a.Text = "Drop  \u{00B7}  " .. tostring(spec and spec.label or item) end
	end

	-- gunship
	local ready = num("Highway_GunshipReadyAt")
	local cost = player:GetAttribute("Pass_Gunship") == true and 0 or (Cfg.AIR_SUPPORT.GunshipCostYen or 1200)
	if attr("GunshipBusy") == true then setGunship("OVERHEAD", C.BONE, false)
	elseif t < ready then setGunship(math.ceil(ready - t) .. "s", C.DIM, false)
	else setGunship(cost == 0 and "FREE" or (SYM .. " " .. fmt(cost)), (cost == 0 or yenNow() >= cost) and C.BONE or C.BAD, true) end

	-- the way home
	local eta = math.max(0, math.ceil(num("Highway_ExtractEndsAt", t) - t))
	if attr("Highway_Extracting") == true then
		local hs = tostring(attr("Highway_HeliState", "Inbound"))
		if hs == "Boarding" then
			local left = math.max(0, math.ceil(num("Highway_ExtractEndsAt", t) + (Cfg.AIR_SUPPORT.HeliBoardDuration or 9) - t))
			setHeli("GET ON", C.RED, true)
			setAlert(left, "GET ON THE HELICOPTER", "Stand on the pad. It will not wait.", true)
		elseif hs == "Departing" then
			setHeli("GONE", C.DIM, false)
			setAlert("", "THE HELICOPTER IS GONE", "The next one is at the next rest stop.", false)
		else
			setHeli(eta .. "s", C.BONE, true)
			setAlert(eta, "HELICOPTER ON THE WAY", "Stay by the red smoke. Hold them off.", eta <= 10)
		end
	else
		if attr("Highway_BarrierZeroActive") == true then
			local s = math.max(0, math.ceil(num("Highway_SiegeEndsAt", t) - t))
			setAlert(s, "HOLD THE BRIDGE", "They are all coming at once.", s <= 10)
		else setAlert(nil) end
		if inStop then setHeli("FREE HERE", C.GREEN, true)
		elseif hasFlare() then setHeli("USE FLARE", C.BONE, true)
		else setHeli("AT A REST STOP", C.DIM, false) end
	end

	-- a new stretch of road gets the same location card as everywhere else
	local biome = attr("Highway_BiomeName")
	if type(biome) == "string" and biome ~= lastBiome then
		if lastBiome ~= nil and not busyMenu() then
			local lg = player.PlayerGui:FindFirstChild("LobbyGui")
			local show = lg and lg:FindFirstChild("ShowLocation")
			if show then show:Fire(biome, (loopN and loopN > 1 and ("Loop %d"):format(loopN) or ("%d km out"):format(math.floor(km)))) end
		end
		lastBiome = biome
	end
end)

-- (loop 8) Dec 24 2026
