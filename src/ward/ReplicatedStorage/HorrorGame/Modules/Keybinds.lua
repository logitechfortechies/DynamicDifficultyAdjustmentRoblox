--!nocheck
-- Keybinds (shared, Nov 28 2026): every rebindable gameplay key in one place.
-- Client scripts ask Keybinds.is(input, "Reload") instead of comparing against a hard-coded
-- Enum.KeyCode, so a key changed in Settings > CONTROLS works everywhere at once.
-- SettingsController saves the changes through SettingsService (TLN_Settings_v1), and the server
-- checks them with Keybinds.validate.
--
-- Fixed on purpose: mouse buttons (shoot, aim, attack, shove, middle-mouse ultimate), the 1-8
-- weapon slots, WASD movement and Space jump, Esc / Enter / Backspace / arrows in menus, F1
-- Settings, and gamepad buttons.
local UIS = game:GetService("UserInputService")
local KeyCapUI = require(script.Parent:WaitForChild("KeyCapUI"))

local K = {}

-- Settings order. `alt` keys also work for as long as the action keeps its default key.
K.ACTIONS = {
	{ id = "Sprint",     group = "MOVEMENT", label = "Sprint (hold)",                key = "LeftShift", alt = { "RightShift" } },
	{ id = "Crouch",     group = "MOVEMENT", label = "Crouch",               key = "C" },
	{ id = "Prone",      group = "MOVEMENT", label = "Lie down",                     key = "X" },
	{ id = "Vault",      group = "MOVEMENT", label = "Vault / climb",                key = "Space" },
	-- Ctrl like most Roblox games (Nov 30 2026); Alt was unreliable (Windows / Studio grab it). Alt still works as a spare.
	{ id = "FreeCursor", group = "MOVEMENT", label = "Free the cursor",              key = "LeftControl", alt = { "RightControl", "LeftAlt", "RightAlt" } },
	{ id = "Interact",   group = "ACTIONS",  label = "Interact · kick · revive",     key = "E" },
	-- (Dec 11 2026, Alex) Q is the weapon key now (WeaponWheel: tap = next weapon, hold = the wheel);
	-- Quick heal moved to H and Spell slot 3 from H to CapsLock
	{ id = "WeaponCycle", group = "COMBAT", label = "Weapons and gear (tap: next · hold: wheel)", key = "Q" },
	{ id = "Heal",       group = "ACTIONS",  label = "Quick heal",                   key = "H" },
	{ id = "Reload",     group = "ACTIONS",  label = "Reload",                       key = "R" },
	{ id = "Melee",      group = "COMBAT",   label = "Quick melee (hold: heavy)",    key = "T" },
	{ id = "Shove",      group = "COMBAT",   label = "Shove (hold: charge)",         key = "Z" },
	{ id = "Punch",      group = "COMBAT",   label = "Punch",                        key = "J" },
	{ id = "Parry",      group = "COMBAT",   label = "Parry",                        key = "F" },
	{ id = "Grab",       group = "COMBAT",   label = "Grab / throw",                 key = "G" },
	{ id = "Ability",    group = "COMBAT",   label = "Weapon ability",               key = "Backquote" },
	{ id = "Spell1",     group = "SPELLS",   label = "Spell slot 1",                 key = "B" },
	{ id = "Spell2",     group = "SPELLS",   label = "Spell slot 2",                 key = "N" },
	{ id = "Spell3",     group = "SPELLS",   label = "Spell slot 3",                 key = "CapsLock" },
	{ id = "Ultimate",   group = "SPELLS",   label = "Ultimate (or hold MMB)",       key = "Y" },
	{ id = "SpellBar",   group = "SPELLS",   label = "Show / hide the spell bar",    key = "O" },
	{ id = "Shouts",     group = "SQUAD",    label = "Shout wheel (hold)",           key = "V", alt = { "O" } },
	{ id = "AirSupport", group = "SQUAD",    label = "Call air support",             key = "Zero" },
	{ id = "Inventory",  group = "MENUS",    label = "Inventory",                    key = "Tab" },
	{ id = "Map",        group = "MENUS",    label = "Map",                          key = "M" },
	{ id = "OpsHub",     group = "MENUS",    label = "Ops Hub (Sanctuary)",          key = "P" },
	{ id = "Return",     group = "MENUS",    label = "Back to the Sanctuary (dead)", key = "L" },
	{ id = "Controls",   group = "MENUS",    label = "Show / hide controls card",    key = "K" },
	-- scope: only shares a list with its own kind (F is the parry on foot and the door at a vehicle)
	{ id = "VehicleEnter", group = "VEHICLES", label = "Get in (the Interact key works too)", key = "F", scope = "veh:" },
	{ id = "VehicleLeave", group = "VEHICLES", label = "Get out",                    key = "X", scope = "veh:" },
}
K.GROUPS = { "MOVEMENT", "ACTIONS", "COMBAT", "SPELLS", "SQUAD", "VEHICLES", "MENUS" }
-- shown in Settings, not changeable
K.FIXED = "LMB shoot / attack  ·  RMB aim (Q / E lean) / look round  ·  MMB ultimate  ·  1-8 weapons  ·  WASD move  ·  F1 settings  ·  TAB back"

-- gamepad buttons that always work for an action
local PAD = { Vault = { "ButtonA" }, Shouts = { "DPadDown" } }

-- keys a binding may use (movement, hotbar, menus, chat and system keys stay out)
local ALLOWED = {}
for _, n in ipairs({ "B", "C", "E", "F", "G", "H", "I", "J", "K", "L", "M", "N", "O", "P", "Q", "R", "T", "U", "V", "X", "Y", "Z",
	"Zero", "Nine", "Tab", "CapsLock", "Space", "LeftShift", "RightShift", "LeftControl", "RightControl", "LeftAlt", "RightAlt",
	"Minus", "Equals", "LeftBracket", "RightBracket", "BackSlash", "Semicolon", "Quote", "Comma", "Period", "Backquote",
	"F2", "F3", "F4", "F5", "F6", "F8", "F10", "F12", "Insert", "Delete", "Home", "End", "PageUp", "PageDown",
	"KeypadZero", "KeypadOne", "KeypadTwo", "KeypadThree", "KeypadFour", "KeypadFive", "KeypadSix", "KeypadSeven",
	"KeypadEight", "KeypadNine", "KeypadPeriod", "KeypadPlus", "KeypadMinus", "KeypadMultiply", "KeypadDivide" }) do
	ALLOWED[n] = true
end

local byId = {}
for i, a in ipairs(K.ACTIONS) do a.order = i; byId[a.id] = a end
K.byId = byId

local over = {}    -- id -> key name, only where it differs from the default
local owner = {}   -- key name -> id holding it as its main key
local active = {}  -- id -> { KeyCode, ... } that trigger it right now
local changed = Instance.new("BindableEvent")
K.Changed = changed.Event
K.capturing = false -- true while Settings waits for a new key: no action fires

local function rebuild()
	table.clear(owner)
	for _, a in ipairs(K.ACTIONS) do owner[(a.scope or "") .. (over[a.id] or a.key)] = a.id end
	for _, a in ipairs(K.ACTIONS) do
		local list = { Enum.KeyCode[over[a.id] or a.key] }
		if not over[a.id] and a.alt then
			for _, n in ipairs(a.alt) do
				if not owner[n] then table.insert(list, Enum.KeyCode[n]) end
			end
		end
		for _, n in ipairs(PAD[a.id] or {}) do table.insert(list, Enum.KeyCode[n]) end
		active[a.id] = list
	end
end
rebuild()

function K.allowed(name) return type(name) == "string" and ALLOWED[name] == true end
function K.keyName(id) local a = byId[id]; return a and (over[id] or a.key) or nil end
function K.key(id) local n = K.keyName(id); return n and Enum.KeyCode[n] or nil end
function K.labelOf(name) return KeyCapUI.label(name) end
function K.label(id) local n = K.keyName(id); return n and KeyCapUI.label(n) or "?" end
function K.isDefault(id) return over[id] == nil end
function K.keys(id) return table.clone(active[id] or {}) end

-- does this input (InputBegan / InputEnded) belong to the action?
function K.is(input, id)
	if K.capturing or not input then return false end
	local kc = input.KeyCode
	if kc == Enum.KeyCode.Unknown then return false end
	for _, k in ipairs(active[id] or {}) do
		if k == kc then return true end
	end
	return false
end

function K.isDown(id)
	if K.capturing then return false end
	for _, k in ipairs(active[id] or {}) do
		if UIS:IsKeyDown(k) then return true end
	end
	return false
end

-- give `id` the key `name`. If another action holds it, the two swap. Returns ok, swappedId.
function K.set(id, name)
	local a = byId[id]
	if not a or not K.allowed(name) then return false end
	local cur = K.keyName(id)
	if cur == name then return true end
	local other = owner[(a.scope or "") .. name]
	if other and other ~= id then
		over[other] = (cur ~= byId[other].key) and cur or nil
	end
	over[id] = (name ~= a.key) and name or nil
	rebuild()
	changed:Fire(id, other)
	return true, other
end

function K.reset(id)
	local a = byId[id]
	if a then return K.set(id, a.key) end
	return false
end

function K.resetAll()
	table.clear(over)
	rebuild()
	changed:Fire("*")
end

function K.overrides() return table.clone(over) end

-- known actions and allowed keys only, and never two actions on one key
function K.validate(tbl)
	local final = {}
	for _, a in ipairs(K.ACTIONS) do
		local v = type(tbl) == "table" and tbl[a.id] or nil
		final[a.id] = (type(v) == "string" and ALLOWED[v]) and v or a.key
	end
	local clash = true
	while clash do
		clash = false
		local seen = {}
		for _, a in ipairs(K.ACTIONS) do
			local v = (a.scope or "") .. final[a.id]
			local b = seen[v]
			if b then
				if final[a.id] ~= a.key then final[a.id] = a.key else final[b.id] = b.key end
				clash = true
				break
			end
			seen[v] = a
		end
	end
	local out = {}
	for _, a in ipairs(K.ACTIONS) do
		if final[a.id] ~= a.key then out[a.id] = final[a.id] end
	end
	return out
end

function K.load(tbl)
	table.clear(over)
	for id, name in pairs(K.validate(tbl)) do over[id] = name end
	rebuild()
	changed:Fire("*")
end

-- "[E] TO TALK" -> "[F] TO TALK" when Interact is on F. Only the default keys of rebound actions
-- change; anything else in brackets ([LMB], [Drag], [ESC]) is left as it is.
local TOKEN = {}
for _, a in ipairs(K.ACTIONS) do if not a.scope then TOKEN[string.upper(KeyCapUI.label(a.key))] = a.id end end
function K.fmt(s)
	if type(s) ~= "string" or next(over) == nil then return s end
	return (s:gsub("%[([^%]]+)%]", function(tok)
		local id = TOKEN[string.upper(tok)]
		if id and over[id] then return "[" .. K.label(id) .. "]" end
		return nil
	end))
end

return K

-- (road 1) Dec 24 2026: the Highway's notes and endings

-- (nations 1) Dec 25 2026

-- (no heat 1) Dec 26 2026

-- (gear 1) Dec 26 2026

-- (stance 1) Dec 26 2026

-- (stance 2) Dec 26 2026

-- (lean 1) Dec 26 2026

-- (door 1) Dec 26 2026
