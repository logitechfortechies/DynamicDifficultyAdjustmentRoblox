--!nocheck
-- ItemHands (LocalScript, StarterPlayerScripts, match places) - Dec 26 2026
-- What you take from the [Q] wheel that is not a weapon: the tools of your class, a grenade, something to dress a wound with. The gun goes onto your
-- back first (WeaponFeel: a machine gun takes longer), then the thing comes out of the pouch into your hand, and only then it can be used.
-- Afterwards it goes back into the pouch and the weapon you had comes out again.
--   _G.HoldItem(e)      e = { key, name, item (InspectModels), u = a row of RoleData / WarConfig "use" | grenade = true | heal = item id }
--   _G.StowItem(then_)  puts it away; then_() runs when the hand is free (without it the old weapon comes back)
--   _G.ItemsAway()      at once (a spell, a grab): nothing in the hands
--   _G.ITEM_HELD        the key of what is in your hands
-- HandWork holds and shows it (everybody sees it), WarTools does the class tools. A new class item needs nothing here: a row in "use" is enough.
local RS, Players, UIS, RunService = game:GetService("ReplicatedStorage"), game:GetService("Players"), game:GetService("UserInputService"), game:GetService("RunService")
local player = Players.LocalPlayer
local HG = RS:WaitForChild("HorrorGame")
local Modules, Remotes = HG:WaitForChild("Modules"), HG:WaitForChild("Remotes")
if not require(Modules:WaitForChild("PlaceConfig")).isMatch() then return end
local MK = require(Modules:WaitForChild("MenuKit"))
local KeyCapUI = require(Modules:WaitForChild("KeyCapUI"))
local Feel = require(Modules:WaitForChild("WeaponFeel"))
local Keybinds = require(Modules:WaitForChild("Keybinds"))
local C, OSW, W = MK.C, MK.oswald, Enum.FontWeight
local actRE = Remotes:WaitForChild("WarAction", 60)
local cam = workspace.CurrentCamera
local ITEM = Feel.CLASS.item
local AWAY = 0.28 -- back into the pouch

-- the calls that are not a thing in WarTools: what the hands do for them. aim = you hold it until you press fire
local CALL = {
	smoke = { item = "Grenade", aim = true, throw = true, verb = "THROW" },
	humvee = { item = "FieldRadio", work = "radio", sec = 1.5 }, ifv = { item = "FieldRadio", work = "radio", sec = 1.5 }, tank = { item = "FieldRadio", work = "radio", sec = 1.5 },
	carrier = { item = "FieldRadio", work = "radio", sec = 1.5 }, heavy = { item = "FieldRadio", work = "radio", sec = 1.5 }, rockets = { item = "FieldRadio", work = "radio", sec = 1.5 }, heli = { item = "FieldRadio", work = "radio", sec = 1.5 }, lift = { item = "FieldRadio", work = "radio", sec = 1.5 }, jet = { item = "FieldRadio", work = "radio", sec = 1.5 },
	rally = { work = "rally", sec = 0.9 },
	purify = { work = "pray", sec = 1.5 }, focus = { work = "pray", sec = 1.5 }, blessing = { work = "pray", sec = 1.5 },
}
-- the tools that need a place or a person: they stay in your hand until you press fire, and afterwards too when keep is set
local AIM = { treat = { verb = "TREAT", keep = true }, repair = { verb = "REPAIR", keep = true }, drop = { verb = "SET DOWN" } }

local cur = nil -- { e, phase = "stow" | "draw" | "held" | "wind" | "use" | "away", back }
local token = 0
local function now() return workspace:GetServerTimeNow() end
local function rig()
	local ch = player.Character
	local h, r = ch and ch:FindFirstChildOfClass("Humanoid"), ch and ch:FindFirstChild("HumanoidRootPart")
	if h and r and h.Health > 0 and not h.SeatPart and ch:GetAttribute("Downed") ~= true then return ch, h, r end
end
local function grabbed() return player:GetAttribute("IsGrabbed") == true or _G.IS_GRABBED == true end
local function menus() return _G.MENU_OPEN == true or _G.INVENTORY_OPEN == true or _G.FIELD_MENU_OPEN == true or _G.OVERLAY_OPEN == true or _G.WEAPON_WHEEL_OPEN == true or MK.hasFocus() or UIS:GetFocusedTextBox() ~= nil end
local function deny(t) MK.sound(MK.SND.deny or MK.SND.click, 0.3) if t and _G.WheelCaption then _G.WheelCaption("NOT NOW", t, true) end end

---------------------------------------------------------------------- the line under the crosshair: what the buttons do, for a few seconds
local gui, root = MK.screen("ItemHint", 9)
gui.Enabled = false
local box = MK.frame(root, { Name = "Row", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromOffset(960, 892), Size = UDim2.fromOffset(700, 34), BackgroundTransparency = 1 })
MK.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 26), SortOrder = Enum.SortOrder.LayoutOrder, Parent = box })
local hintToken = 0
local function hints(rows)
	hintToken += 1
	local my = hintToken
	for _, c in ipairs(box:GetChildren()) do if c:IsA("GuiObject") then c:Destroy() end end
	gui.Enabled = rows ~= nil
	if not rows then return end
	for i, r in ipairs(rows) do local h = KeyCapUI.hint(box, r[1], r[2], 26) if h then h.LayoutOrder = i end end
	task.delay(4.5, function() if my == hintToken then gui.Enabled = false end end)
end

---------------------------------------------------------------------- the throw
local throwId
do
	local ok, ids = pcall(require, Modules:WaitForChild("AnimIds", 10))
	for k, v in pairs(ok and ids or {}) do if type(k) == "string" and k:find("Player") and k:find("Throw") and type(v) == "table" and v.id then throwId = v.id break end end
end
local function throwClip()
	local ch, h = rig()
	local an = h and h:FindFirstChildOfClass("Animator")
	if not an or not throwId then return end
	local a = Instance.new("Animation")
	a.AnimationId = throwId
	pcall(function() local t = an:LoadAnimation(a) t.Priority = Enum.AnimationPriority.Action2 t:Play(0.05, 1, 1.4) end)
end
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude
local function lookAt()
	rp.FilterDescendantsInstances = { player.Character, workspace:FindFirstChild("WarFx") }
	local ray = cam:ViewportPointToRay(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2)
	local h = workspace:Raycast(ray.Origin, ray.Direction * 400, rp)
	return h and h.Position or ray.Origin + ray.Direction * 200
end

---------------------------------------------------------------------- in and out of the hand
local function stopJob() if _G.HandWorkStop then _G.HandWorkStop() end end
local function holdJob(kind, again)
	local e = cur and cur.e
	if not e or not _G.HandWork then return end
	local j = _G.HandWork(kind or "hold", nil, nil, { item = e.item })
	if j and again then j.t0 -= 1 end -- it is out already
	cur.job = j
	return j
end
local function weaponNow()
	local slot = _G.EQUIPPED_WEAPON_SLOT
	local it = slot and (_G.INVENTORY or {})[slot]
	if it then return { slot = slot, id = it.weaponId or it.id, item = it } end
	local m = player:GetAttribute("MeleeDrawn")
	if m and m ~= "Fists" then return { melee = m } end
	return nil
end
local function takeBack(b) -- the weapon you had
	if not b or not rig() then return end
	if b.melee then if _G.DrawMelee and player:GetAttribute("MeleeDrawn") ~= b.melee then _G.DrawMelee(b.melee) end return end
	local it = (_G.INVENTORY or {})[b.slot]
	if it and (it.weaponId or it.id) == b.id and _G.EQUIPPED_WEAPON_SLOT == nil and _G.EquipWeaponSlot then _G.EquipWeaponSlot(b.slot) end
end
local function clear()
	token += 1
	cur = nil
	_G.ITEM_HELD = nil
	hints(nil)
end
local use
_G.ItemsAway = function()
	if not cur then return end
	if _G.TOOL_CLOSE then _G.TOOL_CLOSE() end
	clear()
	stopJob()
	_G.IS_WORKING = nil
end
_G.StowItem = function(then_)
	local c = cur
	if not c or c.phase == "away" then return end
	if _G.TOOL_CLOSE then _G.TOOL_CLOSE() end
	token += 1
	local my = token
	local shown = c.phase ~= "stow"
	c.phase = "away"
	hints(nil)
	stopJob()
	shown = shown and not c.empty
	if shown and rig() and c.e.item then holdJob("putback") end
	_G.IS_WORKING = true
	task.delay(shown and AWAY or 0, function()
		if my ~= token then return end
		clear()
		stopJob()
		_G.IS_WORKING = nil
		task.wait()
		if then_ then then_() else takeBack(c.back) end
	end)
end
local function healSlot(id)
	for i, it in pairs(_G.INVENTORY or {}) do if type(i) == "number" and type(it) == "table" and it.id == id and (it.quantity or 0) > 0 then return i end end
end
local function ready(u) return math.max(0, (player:GetAttribute("WarReady_" .. u.id) or 0) - now()) end

_G.HoldItem = function(e)
	local ch, hum = rig()
	if not ch or not e or _G.IS_VAULTING or _G.HANDS_FULL or grabbed() then return false end
	if player:GetAttribute("SpellChannel") ~= nil then return false end
	if cur then
		if cur.e.key == e.key then _G.StowItem() return true end
		local back = cur.back
		_G.StowItem(function() if _G.HoldItem(e) and cur then cur.back = back end end)
		return true
	end
	if _G.IS_WORKING == true then return false end
	if e.heal and hum.Health >= hum.MaxHealth then return false, "YOU ARE NOT HURT" end
	if e.u and e.u.tool ~= "glass" and ready(e.u) > 0 then return false, "READY IN " .. math.ceil(ready(e.u)) .. " S" end
	if e.grenade and (player:GetAttribute("Grenades") or 0) <= 0 then return false, "NONE LEFT" end
	token += 1
	local my = token
	local back = weaponNow()
	local free = 0
	if back and back.slot then
		free = Feel.of(back.id, back.item).stow
		if _G.CancelWeaponActions then pcall(_G.CancelWeaponActions) end
		if _G.UnequipWeapon then _G.UnequipWeapon() end
	elseif back then
		free = Feel.CLASS.melee.stow
		if _G.DrawMelee then _G.DrawMelee("Fists") end
	end
	local call = e.u and not e.u.tool and (CALL[e.u.id] or { work = "point", sec = 0.9 }) or nil
	e.item = e.item or call and call.item or e.u and e.u.item
	cur = { e = e, phase = "stow", back = back, call = call, aim = e.grenade and { verb = "THROW" } or call and call.aim and call or e.u and AIM[e.u.tool] or nil }
	_G.ITEM_HELD = e.key
	_G.IS_WORKING = true
	task.delay(free, function()
		if my ~= token or not cur then return end
		if not rig() then _G.ItemsAway() return end
		cur.phase = "draw"
		if cur.aim then holdJob("hold") end
		task.delay(cur.aim and ITEM.draw or 0.1, function()
			if my ~= token or not cur then return end
			cur.phase = "held"
			if cur.aim then
				hints({ { "MouseButton1", cur.aim.verb or "USE" }, { "MouseButton2", "PUT AWAY" } })
				MK.sound(MK.SND.click, 0.12)
			else use() end
		end)
	end)
	return true
end

---------------------------------------------------------------------- using it
local function whenDone(my, f) -- the hands have finished (or never started)
	task.spawn(function()
		task.wait(0.1)
		while my == token and cur and (_G.TOOL_OPEN ~= nil or (cur.job and not cur.job.dead) or _G.IS_WORKING == true) do task.wait() end
		if my == token and cur then f() end
	end)
end
function use()
	local c = cur
	if not c or c.phase ~= "held" then return end
	local my, e = token, c.e
	c.phase = "use"
	stopJob()
	_G.IS_WORKING = nil
	c.job = nil
	if e.heal then
		local slot = healSlot(e.heal)
		c.empty = true
		if slot and _G.UseSelectedItem then _G.UseSelectedItem(slot) end
		whenDone(my, function() _G.StowItem() end)
	elseif e.grenade or (c.call and c.call.throw) then
		throwClip()
		if e.grenade then
			if _G.ThrowGrenade then _G.ThrowGrenade(true) end
		else task.delay(0.22, function() actRE:FireServer("use", e.u.id, lookAt()) end) end
		_G.IS_WORKING = true
		task.delay(0.62, function()
			if my ~= token then return end
			clear()
			_G.IS_WORKING = nil
			takeBack(c.back)
		end)
	elseif c.call then
		if ready(e.u) > 0 then deny() _G.StowItem() return end
		c.job = _G.HandWork and _G.HandWork(c.call.work, nil, c.call.sec, { item = e.item })
		if c.job then c.job.done = function() if my == token then actRE:FireServer("use", e.u.id, lookAt()) end end end
		whenDone(my, function() _G.StowItem() end)
	elseif _G.WAR_TOOL then
		if e.u.tool ~= "glass" and ready(e.u) > 0 then deny("READY IN " .. math.ceil(ready(e.u)) .. " S") c.phase = "held" holdJob("hold", true) return end
		c.empty = e.u.tool == "drop" or e.u.tool == "eat"
		_G.WAR_TOOL(e.u)
		whenDone(my, function()
			if c.aim and c.aim.keep then c.phase = "held" holdJob("hold", true) else _G.StowItem() end
		end)
	else _G.StowItem() end
end

local windAt
UIS.InputBegan:Connect(function(i, typed)
	if typed or not cur or menus() then return end
	local t = i.UserInputType
	if t == Enum.UserInputType.MouseButton1 and cur.phase == "held" and cur.aim then
		if cur.e.grenade or (cur.call and cur.call.throw) then -- arm back; it leaves the hand when you let go
			cur.phase, windAt = "wind", os.clock()
			stopJob()
			holdJob("wind")
		else use() end
	elseif t == Enum.UserInputType.MouseButton2 and (cur.phase == "held" or cur.phase == "wind") and cur.aim then _G.StowItem()
	else
		local n = ({ One = 1, Two = 2, Three = 3, Four = 4, Five = 5, Six = 6, Seven = 7, Eight = 8 })[i.KeyCode.Name]
		local slot = n and (_G.WEAPON_HOTKEYS or {})[n]
		if slot and cur.phase ~= "away" then task.defer(_G.StowItem, function() if _G.EQUIPPED_WEAPON_SLOT ~= slot and _G.EquipWeaponSlot then _G.EquipWeaponSlot(slot) end end) end
	end
end)
UIS.InputEnded:Connect(function(i)
	if i.UserInputType ~= Enum.UserInputType.MouseButton1 or not cur or cur.phase ~= "wind" then return end
	local my = token
	task.delay(math.max(0, 0.3 - (os.clock() - (windAt or 0))), function() if my == token and cur and cur.phase == "wind" then cur.phase = "held" use() end end)
end)

-- what takes it out of your hands
RunService.Heartbeat:Connect(function()
	if not cur then return end
	if not rig() or grabbed() or _G.HANDS_FULL then
		local back = cur.back
		_G.ItemsAway()
		if grabbed() then task.spawn(function() while grabbed() do task.wait(0.2) end task.wait(0.4) if not cur and _G.EQUIPPED_WEAPON_SLOT == nil then takeBack(back) end end) end
		return
	end
	-- another job of the hands came between (a door, a search): it comes back out afterwards
	if cur.phase == "held" and cur.aim and (not cur.job or cur.job.dead) and _G.IS_WORKING ~= true and not menus() and not _G.IS_VAULTING then holdJob("hold", true) end
end)
for _, a in ipairs({ "WarClass", "Role" }) do player:GetAttributeChangedSignal(a):Connect(function() _G.ItemsAway() end) end
player.CharacterAdded:Connect(function() clear() end)

-- (steel 1) Jan 1 2027
