--!nocheck
-- WeaponWheel (LocalScript, StarterPlayerScripts, Ward + Lobby: keep them in step) - Dec 11 2026
-- [Q] (Keybinds "WeaponCycle"), GTA meets Resident Evil:
--   tap  -> the next weapon: your guns in hotkey order, then each melee weapon you carry, then bare
--           hands, and round again. A caption names it and the RE health ring shows it (melee
--           weapons too: icon + hits left). The old quick-slot cross is gone (WeaponHUDController).
--   hold -> the weapon wheel: every gun, melee weapon and bare hands around a ring. Move the mouse
--           onto one and let go of [Q] (let go in the centre to cancel). You keep moving while it's
--           open (no slow motion online); the cursor is freed, the view holds, shooting waits.
-- (Dec 26 2026) Everything of your class is on it too: its tools (binoculars, medkit, ammo box, build kit, radio...), grenades and what heals you.
-- The list comes from the class itself (RoleData / WarConfig "use"), so a new class item shows up by itself. ItemHands takes it into your hands.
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

local War = require(Modules:WaitForChild("WarConfig"))
local Roles = require(Modules:WaitForChild("RoleData"))
local PlaceConfig = require(Modules:WaitForChild("PlaceConfig"))
local MAX = 12 -- places on the ring
local function myClass()
	if workspace:GetAttribute("MatchMode") == "War" then return War.classFor(player:GetAttribute("WarClass"), player:GetAttribute("WarArmy")) end
	return Roles.ROLES[player:GetAttribute("Role") or ""]
end
local function wait_(u) return math.max(0, (player:GetAttribute("WarReady_" .. u.id) or 0) - workspace:GetServerTimeNow()) end
-- what is not a weapon: class tools, grenades, things that heal
local function gear()
	local list = {}
	if not PlaceConfig.isMatch() or player:GetAttribute("InGame") ~= true then return list end
	local cls = myClass()
	for _, u in ipairs(cls and cls.use or {}) do list[#list + 1] = { kind = "tool", key = "tool:" .. u.id, name = u.name, item = u.item, u = u } end
	local n = tonumber(player:GetAttribute("Grenades")) or 0
	if n > 0 then list[#list + 1] = { kind = "grenade", key = "grenade", name = "GRENADE", item = "Grenade", grenade = true, count = n } end
	local seen = {}
	for _, slot in ipairs(invSlots(_G.INVENTORY or {})) do
		local it = _G.INVENTORY[slot]
		if type(it) == "table" and it.canHeal and it.id then
			local e = seen[it.id]
			if not e then
				e = { kind = "heal", key = "heal:" .. it.id, name = string.upper(it.name or it.id), item = it.id, heal = it.id, count = 0, icon = it.icon }
				seen[it.id] = e
				list[#list + 1] = e
			end
			e.count += tonumber(it.quantity) or 1
		end
	end
	return list
end

local function entries(all)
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
	if not all then return list end
	-- the wheel: gear always has its place; too many guns: the second one of a kind goes first, then the last ones without a number
	local more = gear()
	local room = MAX - #more
	local function drop(test)
		for i = #list, 1, -1 do
			if #list <= room then return end
			if list[i].kind ~= "fists" and test(list[i], i) then table.remove(list, i) end
		end
	end
	drop(function(e, i) for j = 1, i - 1 do if list[j].id == e.id and e.kind == "gun" and _G.EQUIPPED_WEAPON_SLOT ~= e.slot then return true end end end)
	drop(function(e) return e.kind == "gun" and not e.hk and _G.EQUIPPED_WEAPON_SLOT ~= e.slot end)
	drop(function(e) return _G.EQUIPPED_WEAPON_SLOT ~= e.slot end)
	for _, e in ipairs(more) do list[#list + 1] = e end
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
	if e.kind == "tool" then
		local w = wait_(e.u)
		return e.name, w > 0 and e.u.cd > 3 and math.ceil(w) .. " S" or "READY", nil
	elseif e.count then return e.name, "\u{00D7} " .. e.count, e.icon end
	return "BARE HANDS", "PUNCH · SHOVE · GRAB · POINT", nil
end

local function currentIndex(list)
	if _G.ITEM_HELD then
		for i, e in ipairs(list) do if e.key == _G.ITEM_HELD then return i end end
		return 0
	end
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
	for i, e in ipairs(list) do if e.kind == "fists" then return i end end
	return 0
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
	capKicker.Text = ({ gun = "WEAPON", melee = "MELEE", tool = "CLASS", grenade = "GEAR", heal = "GEAR" })[e.kind] or e.kicker or "UNARMED"
	capToken += 1
	local my = capToken
	capKicker.TextTransparency, capName.TextTransparency = 0, 0
	task.delay(1.4, function()
		if my ~= capToken then return end
		tween(capKicker, 0.35, { TextTransparency = 1 })
		tween(capName, 0.35, { TextTransparency = 1 })
	end)
end

_G.WheelCaption = function(kicker, words) caption({ kind = "note", kicker = kicker }, words) end

local function canUse()
	if _G.MENU_OPEN or _G.INVENTORY_OPEN or _G.OVERLAY_OPEN or MenuKit.hasFocus() then return false end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or hum.Sit or char:GetAttribute("Downed") == true then return false end
	if _G.MOUNTED_GUN ~= nil or char:GetAttribute("IsGrabbed") == true then return false end
	return true
end

local function choose(e, free)
	if not e then return end
	if e.key then -- something for the hands that is no weapon
		local ok, why = false, nil
		if _G.HoldItem then ok, why = _G.HoldItem({ key = e.key, name = e.name, item = e.item, u = e.u, grenade = e.grenade, heal = e.heal }) end
		caption(e, not ok and (why or "CAN'T DO THAT NOW") or nil)
		MenuKit.sound(MenuKit.SND and MenuKit.SND.click, 0.15, 1.1)
		return
	end
	if _G.ITEM_HELD and not free then _G.StowItem(function() choose(e, true) end) return end -- the hand has to be free first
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
	if _G.ITEM_HELD then _G.StowItem() return end -- back to the weapon you had
	local list = entries()
	if #list == 0 then return end
	local i = currentIndex(list)
	choose(list[i % #list + 1])
end

-- the wheel -----------------------------------------------------------------------------
-- (Dec 25 2026) drawn by WheelKit: one ring, the chosen weapon red, the one in your hands brass
local WheelKit = require(Modules:WaitForChild("WheelKit"))
local wheel = WheelKit.new("WeaponWheel", 46, { kicker = "WEAPONS", idle = "Move onto one." })
local open_ = false
local prevForce = nil
local KIND = { gun = "WEAPON", melee = "MELEE", fists = "UNARMED", tool = "CLASS", grenade = "GEAR", heal = "GEAR" }
-- a small standing picture of a thing (InspectModels), for what has no drawn icon
local GESTURE = { focus = 9, rally = 1 }
local FLAT = { ATMine = true }
local function thing(holder, id)
	local m
	if id == "SK_Ofuda" then m = RS:FindFirstChild("SpellAssets") or HG:FindFirstChild("SpellAssets") else m = HG:FindFirstChild("InspectModels") end
	m = m and m:FindFirstChild(id or "")
	if not m then return false end
	local vf = MenuKit.new("ViewportFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Ambient = Color3.fromRGB(190, 188, 182), LightColor = Color3.fromRGB(255, 247, 232), LightDirection = Vector3.new(-0.6, -0.7, -0.5), ZIndex = holder.ZIndex + 1, Parent = holder })
	local c = m:Clone()
	if c:IsA("BasePart") then local w = Instance.new("Model") c.Parent = w c = w end
	for _, d in ipairs(c:GetDescendants()) do if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("ProximityPrompt") then d:Destroy() elseif d:IsA("BasePart") then d.Anchored = true end end
	c.Parent = vf
	local cf, size = c:GetBoundingBox()
	local cam = MenuKit.new("Camera", { FieldOfView = 20, Parent = vf })
	-- its broad side, a little from above
	local side = size.X >= size.Z and Vector3.new(0.35, 0.45, 1) or Vector3.new(1, 0.45, 0.35)
	local s = holder.Size
	local aspect = s.Y.Offset > 0 and s.X.Offset / s.Y.Offset or 2
	local wide = math.max(size.X, size.Z) * 1.05
	local half = math.max(size.Y * 1.25, wide / math.max(aspect, 0.5)) * 0.5
	if FLAT[id] then side, half = Vector3.new(0.3, 0.85, 1), wide * 0.4 end -- what lies on the ground: seen from above
	cam.CFrame = CFrame.lookAt(cf.Position + side.Unit * (half / math.tan(math.rad(10)) + size.Magnitude * 0.3), cf.Position)
	vf.CurrentCamera = cam
	return true
end
local VTOP = require(Modules:WaitForChild("VehicleData")).TOP
local THING = { treat = "Medkit", smoke = "Grenade", humvee = "FieldRadio", ifv = "FieldRadio", tank = "FieldRadio", purify = "SK_Ofuda", blessing = "SK_Ofuda" }

local function buildSlots()
	local list = entries(true)
	local cur = currentIndex(list)
	local out = {}
	for i, e in ipairs(list) do
		local name, sub, icon = describe(e)
		out[i] = { name = name, sub = sub, kind = KIND[e.kind], key = e.hk, now = i == cur, entry = e, note = i == cur and "In your hands." or e.u and e.u.line or e.heal and "Dress your wounds." or e.grenade and "Hold to aim, let go to throw." or nil,
			dim = e.u ~= nil and e.u.cd > 3 and wait_(e.u) > 0,
			draw = function(holder, big)
				if e.kind == "fists" then WheelKit.gesture(holder, 9) return end
				if e.u and GESTURE[e.u.id] then WheelKit.gesture(holder, GESTURE[e.u.id]) return end
				local top = e.u and e.u.veh and VTOP[e.u.veh]
				if top then
					local S = math.max(holder.Size.X.Offset, holder.Size.Y.Offset, 40) * 1.5 * (top.zoom and 1.25 or 1)
					for k, part in ipairs({ top.hull, top.turret or false }) do
						if part then
							local off = k == 2 and top.pivot and Vector2.new(top.pivot[2], -top.pivot[1]) * (S / (top.span or 54 / (top.zoom or 1))) or Vector2.zero
							MenuKit.new("ImageLabel", { BackgroundTransparency = 1, Image = top.image or VTOP.image, ImageRectSize = Vector2.new(VTOP.cell, VTOP.cell), ImageRectOffset = Vector2.new(part[1], part[2]) * VTOP.cell, AnchorPoint = Vector2.new(0.5, 0.5),
								Position = UDim2.new(0.5, off.X, 0.5, off.Y), Size = UDim2.fromOffset(S, S), Rotation = -90, ZIndex = holder.ZIndex + k, Parent = holder })
						end
					end
					return
				end
				if e.key and thing(holder, e.u and THING[e.u.id] or e.item) then return end
				local img = MenuKit.new("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = holder.ZIndex + 1, Parent = holder })
				local s = holder.Size
				if not (WeaponThumb and WeaponThumb.apply(img, e.item, { aspect = s.X.Offset / s.Y.Offset, flat = true })) then MenuKit.setIcon(img, icon) end
			end }
	end
	wheel.set(out)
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
	local foot = { { Keybinds.label("WeaponCycle"), "Let go to take it" }, { "Middle", "Cancel" } }
	if workspace:GetAttribute("MatchMode") == "War" then foot[3] = { "P", "Change class" } end
	wheel.show(foot)
end

local function closeWheel(take)
	if not open_ then return end
	local e = take and wheel.pick() or nil
	open_ = false
	wheel.hide()
	wheel.set({})
	CAS:UnbindAction("WeaponWheelSink")
	_G.WEAPON_WHEEL_OPEN = nil
	_G.FORCE_MOUSE_DEFAULT = prevForce
	if _G.ApplyMouseMode then pcall(_G.ApplyMouseMode) end
	if e then choose(e.entry) end
end

-- input -----------------------------------------------------------------------------------
local downAt = nil
UIS.InputBegan:Connect(function(input, gp)
	if gp or not Keybinds.is(input, "WeaponCycle") then return end
	if _G.IS_ADS == true or not canUse() then return end -- aiming: this key leans (RECameraController)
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
	wheel.hover(wheel.pick())
end)

-- (wheel 1) Dec 25 2026

-- (gear 1) Dec 26 2026

-- (lean 1) Dec 26 2026

-- (calls 1) Dec 26 2026

-- (calls 2) Dec 26 2026

-- (steel 1) Jan 1 2027
