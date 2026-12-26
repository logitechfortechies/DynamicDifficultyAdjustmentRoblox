--!nocheck
-- WeaponWheel (LocalScript, StarterPlayerScripts, Ward + Lobby: keep them in step) - Dec 11 2026
-- [Q] (Keybinds "WeaponCycle"), GTA meets Resident Evil:
--   tap  -> the next weapon: your guns in hotkey order, then each melee weapon you carry, then bare
--           hands, and round again. A caption names it and the RE health ring shows it (melee
--           weapons too: icon + hits left). The old quick-slot cross is gone (WeaponHUDController).
--   hold -> the weapon wheel: every gun, melee weapon and bare hands around a ring. Move the mouse
--           onto one and let go of [Q] (let go in the centre to cancel). You keep moving while it's
--           open (no slow motion online); the cursor is freed, the view holds, shooting waits.
-- Guns go through WeaponController (_G.EquipWeaponSlot); melee weapons and fists through
-- MeleeController (_G.DrawMelee -> MeleeServer "draw"), which holsters the gun first.
-- Same look as the shout wheel (SquadClient) and the RE kit (MenuKit).
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local CAS = game:GetService("ContextActionService")
local RS = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local MenuKit = require(Modules:WaitForChild("MenuKit"))
local Keybinds = require(Modules:WaitForChild("Keybinds"))
local ItemRegistry = require(Modules:WaitForChild("ItemRegistry"))
local okThumb, WeaponThumb = pcall(require, Modules:WaitForChild("WeaponThumb", 10))
if not okThumb then WeaponThumb = nil end

local C = MenuKit.C
local frame, text, tween = MenuKit.frame, MenuKit.text, MenuKit.tween

local TAP_MAX = 0.22   -- held longer than this, [Q] opens the wheel
local CX, CY = 960, 540
local RADIUS = 300
local SLOT_W, SLOT_H = 216, 118

-- what you can hold, in cycle order ----------------------------------------------
local function invSlots(inv)
	local keys = {}
	for k in pairs(inv) do if type(k) == "number" then table.insert(keys, k) end end
	table.sort(keys)
	return keys
end

local function entries()
	local inv = _G.INVENTORY or {}
	local hot = _G.WEAPON_HOTKEYS or {}
	local list, seenSlot, seenMelee = {}, {}, {}
	for hk = 1, 8 do
		local slot = hot[hk]
		local it = slot and inv[slot]
		if type(it) == "table" and it.isWeapon == true and not seenSlot[slot] then
			seenSlot[slot] = true
			table.insert(list, { kind = "gun", slot = slot, hk = hk, item = it, id = it.weaponId or it.id })
		end
	end
	local order = invSlots(inv)
	for _, slot in ipairs(order) do
		local it = inv[slot]
		if type(it) == "table" and it.isWeapon == true and not seenSlot[slot] then
			seenSlot[slot] = true
			table.insert(list, { kind = "gun", slot = slot, item = it, id = it.weaponId or it.id })
		end
	end
	for _, slot in ipairs(order) do
		local it = inv[slot]
		local data = type(it) == "table" and ItemRegistry.get(it.id) or nil
		if data and data.isMelee and not seenMelee[it.id] then
			seenMelee[it.id] = true
			table.insert(list, { kind = "melee", id = it.id, item = it, data = data })
		end
	end
	table.insert(list, { kind = "fists" })
	return list
end

local function reserve(inv, ammoId)
	local n = 0
	for _, s in pairs(inv) do
		if type(s) == "table" and s.id == ammoId then n += math.max(0, tonumber(s.quantity) or 0) end
	end
	return n
end

local function describe(e)
	if e.kind == "gun" then
		local data = ItemRegistry.get(e.id) or {}
		local name = e.item.name or data.name or e.id
		local ammo = (tonumber(e.item.currentAmmo) or 0) .. " / " .. reserve(_G.INVENTORY or {}, e.item.ammoId)
		return string.upper(name), ammo, data.icon or e.item.icon
	elseif e.kind == "melee" then
		local name = e.data.name or e.id
		local sub = "MELEE"
		if player:GetAttribute("MeleeDrawn") == e.id then
			sub = (tonumber(player:GetAttribute("MeleeDurability")) or 0) .. " HITS LEFT"
		elseif e.data.durability then
			sub = "MELEE  ·  " .. e.data.durability .. " HITS"
		end
		return string.upper(name), sub, e.data.icon or e.item.icon
	end
	return "BARE HANDS", "PUNCH · SHOVE · GRAB", nil
end

local function currentIndex(list)
	local eq = _G.EQUIPPED_WEAPON_SLOT
	if eq then
		for i, e in ipairs(list) do
			if e.kind == "gun" and e.slot == eq then return i end
		end
		return 0
	end
	local d = player:GetAttribute("MeleeDrawn")
	for i, e in ipairs(list) do
		if e.kind == "melee" and e.id == d then return i end
	end
	return #list -- bare hands
end

-- caption: what you just picked, above the health ring ------------------------------
local capGui, capRoot = MenuKit.screen("WeaponCaption", 9)
capGui.Enabled = true
local capBox = frame(capRoot, { Name = "Caption", Size = UDim2.fromOffset(360, 58), AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.fromOffset(1920 - 40, 1080 - 230), BackgroundTransparency = 1, ZIndex = 2 })
local capKicker = text(capBox, "WEAPON", { font = MenuKit.oswald(Enum.FontWeight.Bold), size = 14, color = C.AMBER,
	sz = UDim2.new(1, 0, 0, 18), x = Enum.TextXAlignment.Right, z = 3 })
local capName = text(capBox, "", { font = MenuKit.oswald(), size = 28, color = C.BONE, sz = UDim2.new(1, 0, 0, 34),
	pos = UDim2.fromOffset(0, 18), x = Enum.TextXAlignment.Right, z = 3 })
capKicker.TextTransparency, capName.TextTransparency = 1, 1
local capToken = 0
local function caption(e, note)
	local name = describe(e)
	capName.Text = note or name
	capName.TextColor3 = note and C.RED or C.BONE
	capKicker.Text = e.kind == "gun" and "WEAPON" or (e.kind == "melee" and "MELEE" or "UNARMED")
	capToken += 1
	local my = capToken
	capKicker.TextTransparency, capName.TextTransparency = 0, 0
	task.delay(1.4, function()
		if my ~= capToken then return end
		tween(capKicker, 0.35, { TextTransparency = 1 })
		tween(capName, 0.35, { TextTransparency = 1 })
	end)
end

local function canUse()
	if _G.MENU_OPEN or _G.INVENTORY_OPEN or _G.OVERLAY_OPEN or MenuKit.hasFocus() then return false end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or hum.Sit or char:GetAttribute("Downed") == true then return false end
	if _G.MOUNTED_GUN ~= nil or char:GetAttribute("IsGrabbed") == true then return false end
	return true
end

local function choose(e)
	if not e then return end
	local ok = true
	if e.kind == "gun" then
		if _G.EQUIPPED_WEAPON_SLOT ~= e.slot and _G.EquipWeaponSlot then _G.EquipWeaponSlot(e.slot) end
		ok = _G.EQUIPPED_WEAPON_SLOT == e.slot
	elseif e.kind == "melee" then
		ok = _G.DrawMelee ~= nil and _G.DrawMelee(e.id) == true
	else
		if _G.EQUIPPED_WEAPON_SLOT ~= nil and _G.UnequipWeapon then _G.UnequipWeapon() end
		if _G.DrawMelee then _G.DrawMelee("Fists") end
	end
	caption(e, (not ok) and ((e.kind == "melee") and "NOT HERE" or "CAN'T SWITCH NOW") or nil)
	MenuKit.sound(MenuKit.SND and MenuKit.SND.click, 0.15, 1.1)
end

local function cycle()
	local list = entries()
	if #list == 0 then return end
	local i = currentIndex(list)
	choose(list[i % #list + 1])
end

-- the wheel -----------------------------------------------------------------------------
local gui, root, scale = MenuKit.screen("WeaponWheel", 46)
local veil = frame(gui, { Name = "Veil", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.INK, BackgroundTransparency = 0.55, ZIndex = 1 })
local hub = frame(root, { Name = "Hub", Size = UDim2.fromOffset(210, 210), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(CX, CY),
	BackgroundColor3 = C.INK, BackgroundTransparency = 0.25, ZIndex = 2 })
MenuKit.corner(hub)
MenuKit.stroke(hub, C.LINE, 0.6)
local hubKicker = text(hub, "WEAPONS", { font = MenuKit.oswald(Enum.FontWeight.Bold), size = 14, color = C.AMBER, sz = UDim2.new(1, -30, 0, 18),
	pos = UDim2.new(0.5, 0, 0.5, -46), anchor = Vector2.new(0.5, 0.5), x = Enum.TextXAlignment.Center, z = 3 })
local hubTitle = text(hub, "", { font = MenuKit.oswald(), size = 26, sz = UDim2.new(1, -30, 0, 34), pos = UDim2.new(0.5, 0, 0.5, -18),
	anchor = Vector2.new(0.5, 0.5), x = Enum.TextXAlignment.Center, z = 3 })
hubTitle.TextScaled = true
local hubDesc = text(hub, "", { size = 14, color = C.DIM, wrap = true, sz = UDim2.new(1, -44, 0, 44), pos = UDim2.new(0.5, 0, 0.5, 26),
	anchor = Vector2.new(0.5, 0.5), x = Enum.TextXAlignment.Center, y = Enum.TextYAlignment.Top, z = 3 })
local footer = text(root, "", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 14, color = C.DIM, sz = UDim2.fromOffset(900, 20),
	pos = UDim2.fromOffset(CX, CY + RADIUS + 96), anchor = Vector2.new(0.5, 0.5), x = Enum.TextXAlignment.Center, z = 3 })

local slots = {}
local open_, hovered = false, nil
local prevForce = nil

local function clearSlots()
	for _, s in ipairs(slots) do s.frame:Destroy() end
	table.clear(slots)
end

local function buildSlots()
	clearSlots()
	local list = entries()
	local cur = currentIndex(list)
	local n = #list
	local r = math.clamp(n * (SLOT_W + 18) / (math.pi * 2), RADIUS, 440) -- room for every slot
	footer.Position = UDim2.fromOffset(CX, math.min(CY + r * 0.82 + SLOT_H / 2 + 34, 1060))
	for i, e in ipairs(list) do
		local a = (i - 1) / n * math.pi * 2
		local f = frame(root, { Size = UDim2.fromOffset(SLOT_W, SLOT_H), AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(CX + math.sin(a) * r, CY - math.cos(a) * r * 0.82),
			BackgroundColor3 = C.PANEL, BackgroundTransparency = 0.2, ZIndex = 3 })
		local st = MenuKit.stroke(f, C.LINE, 0.6)
		local name, sub, icon = describe(e)
		local img = MenuKit.new("ImageLabel", { Size = UDim2.fromOffset(132, 56), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8),
			BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 4, Parent = f })
		if e.kind == "fists" then
			text(img, "拳", { font = MenuKit.oswald(Enum.FontWeight.Bold), size = 40, color = C.BONE, sz = UDim2.fromScale(1, 1),
				x = Enum.TextXAlignment.Center, z = 5 })
		else
			local shown = WeaponThumb and WeaponThumb.apply(img, e.item, { aspect = 132 / 56, flat = true })
			if not shown then MenuKit.setIcon(img, icon) end
		end
		text(f, name, { font = MenuKit.oswald(), size = 21, sz = UDim2.new(1, -16, 0, 24), pos = UDim2.new(0, 8, 1, -48),
			x = Enum.TextXAlignment.Center, z = 4 })
		text(f, sub, { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 14, color = C.DIM, sz = UDim2.new(1, -16, 0, 18),
			pos = UDim2.new(0, 8, 1, -23), x = Enum.TextXAlignment.Center, z = 4 })
		if e.hk then
			text(f, tostring(e.hk), { font = MenuKit.oswald(Enum.FontWeight.Bold), size = 16, color = C.SOFT, sz = UDim2.fromOffset(22, 20),
				pos = UDim2.fromOffset(7, 4), z = 4 })
		end
		if i == cur then
			frame(f, { Size = UDim2.new(0, 3, 1, -14), Position = UDim2.fromOffset(4, 7), BackgroundColor3 = C.AMBER, ZIndex = 5 })
		end
		table.insert(slots, { frame = f, stroke = st, angle = a, entry = e, name = name, sub = sub })
	end
end

local function setHover(s)
	if hovered == s then return end
	if hovered then
		hovered.stroke.Color = C.LINE
		hovered.stroke.Transparency = 0.6
		hovered.frame.BackgroundTransparency = 0.2
	end
	hovered = s
	if s then
		s.stroke.Color = C.AMBER
		s.stroke.Transparency = 0
		s.frame.BackgroundTransparency = 0.05
		MenuKit.sound(MenuKit.SND and MenuKit.SND.hover, 0.12)
		hubTitle.Text = s.name
		hubDesc.Text = s.sub
	else
		hubTitle.Text = ""
		hubDesc.Text = "Move onto a weapon"
	end
end

local function angleDiff(a, b)
	local d = (a - b) % (math.pi * 2)
	if d > math.pi then d -= math.pi * 2 end
	return math.abs(d)
end

local function pick()
	local m = UIS:GetMouseLocation()
	local v = workspace.CurrentCamera.ViewportSize
	local s = scale.Scale > 0 and scale.Scale or 1
	local dx, dy = (m.X - v.X / 2) / s, (m.Y - v.Y / 2) / s
	if dx * dx + dy * dy < 70 * 70 then return nil end
	local a = math.atan2(dx, -dy)
	local best, bd
	for _, sl in ipairs(slots) do
		local d = angleDiff(a, sl.angle)
		if not bd or d < bd then best, bd = sl, d end
	end
	return best
end

local function sinkMouse()
	return Enum.ContextActionResult.Sink
end

local function openWheel()
	if open_ or not canUse() then return end
	open_ = true
	_G.WEAPON_WHEEL_OPEN = true
	prevForce = _G.FORCE_MOUSE_DEFAULT
	_G.FORCE_MOUSE_DEFAULT = true
	if _G.ApplyMouseMode then pcall(_G.ApplyMouseMode) end
	-- clicks don't fire or swing while choosing (shooting already waits on FORCE_MOUSE_DEFAULT)
	CAS:BindActionAtPriority("WeaponWheelSink", sinkMouse, false, Enum.ContextActionPriority.High.Value + 100,
		Enum.UserInputType.MouseButton1, Enum.UserInputType.MouseButton2)
	buildSlots()
	setHover(nil)
	footer.Text = ("MOVE ONTO A WEAPON  ·  RELEASE [%s] TO TAKE IT  ·  RELEASE IN THE CENTRE TO CANCEL"):format(Keybinds.label("WeaponCycle"))
	gui.Enabled = true
	veil.BackgroundTransparency = 1
	tween(veil, 0.15, { BackgroundTransparency = 0.55 })
	for _, sl in ipairs(slots) do
		local target = sl.frame.Position
		sl.frame.Position = UDim2.fromOffset(CX + (target.X.Offset - CX) * 0.8, CY + (target.Y.Offset - CY) * 0.8)
		tween(sl.frame, 0.16, { Position = target }, Enum.EasingStyle.Quint)
	end
	MenuKit.sound(MenuKit.SND and MenuKit.SND.click, 0.2, 1.2)
end

local function closeWheel(take)
	if not open_ then return end
	local sl = take and pick() or nil
	open_ = false
	gui.Enabled = false
	CAS:UnbindAction("WeaponWheelSink")
	_G.WEAPON_WHEEL_OPEN = nil
	_G.FORCE_MOUSE_DEFAULT = prevForce
	if _G.ApplyMouseMode then pcall(_G.ApplyMouseMode) end
	setHover(nil)
	clearSlots()
	if sl then choose(sl.entry) end
end

-- input -----------------------------------------------------------------------------------
local downAt = nil
UIS.InputBegan:Connect(function(input, gp)
	if gp or not Keybinds.is(input, "WeaponCycle") then return end
	if not canUse() then return end
	downAt = os.clock()
end)
UIS.InputEnded:Connect(function(input)
	if not Keybinds.is(input, "WeaponCycle") then return end
	if open_ then
		closeWheel(true)
	elseif downAt and os.clock() - downAt < TAP_MAX and canUse() then
		cycle()
	end
	downAt = nil
end)
RunService.RenderStepped:Connect(function()
	if downAt and not open_ and os.clock() - downAt >= TAP_MAX then
		downAt = nil
		openWheel()
	end
	if not open_ then return end
	if not canUse() then closeWheel(false) return end -- died, downed, grabbed into a menu, got in a seat...
	setHover(pick())
end)
