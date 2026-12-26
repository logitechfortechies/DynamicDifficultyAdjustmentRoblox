--!nocheck
-- ControlsHud (client, both places) - unified Nov 28 2026
-- The controls card in the HUD's bottom-left corner (HudLayout), drawn with the RE UI kit's key caps
-- (KeyCapUI). It follows what you're doing - gun out, bare-handed / melee, or in the Sanctuary - and
-- lists the general keys underneath. Rookies (first raids) see the short list (Dec 22 2026: the few keys
-- you can't play without); everyone else gets a one-line "CONTROLS [K]" header. [K] opens the full list.
-- Keys come from Keybinds (Settings > CONTROLS); mouse, 1-8 and F1 are fixed. Owners:
--   WeaponController LMB shoot, RMB aim, R reload, 1-8 weapons
--   MeleeController  LMB / X attack, hold heavy, RMB shove (hold: charge), G grab
--   ParryController F   KickPromptGui E   PickupClient H heal, E use   InventoryLogic Tab
--   WeaponWheel Q (tap: next weapon, hold: the weapon wheel - guns, melee weapons, bare hands)
--   SquadClient V shouts   RECameraController Alt camera lock / cursor, Shift sprint, C crouch
--   FieldMenu M map   SettingsController F1   VaultController Space (facing a ledge)   LobbyHub P

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer

local Modules = RS:WaitForChild("HorrorGame"):WaitForChild("Modules")
local KeyCapUI = require(Modules:WaitForChild("KeyCapUI"))
local Keybinds = require(Modules:WaitForChild("Keybinds"))
local H = require(Modules:WaitForChild("HudLayout"))
local IS_MATCH = require(Modules:WaitForChild("PlaceConfig")).isMatch()
local C = H.C

-- "#Action" = that action's current key (Keybinds); anything else is a fixed key
local SETS = {
	gun = { title = "GUN", rows = {
		{ "LMB", "Shoot" }, { "RMB", "Aim  \u{00B7}  with Q / E: lean" }, { "#Reload", "Reload" }, { "#WeaponCycle", "Next weapon  \u{00B7}  hold: all your gear" },
		{ "#Melee", "Quick melee" }, { "#Parry", "Parry" },
	} },
	melee = { title = "MELEE", rows = {
		{ "LMB", "Hit  \u{00B7}  hold: hit hard" }, { "#Shove", "Shove  \u{00B7}  hold: charge" }, { "#Parry", "Parry, then counter" },
		{ "#Grab", "Grab / throw" }, { "#Interact", "Kick one that stumbles" },
		{ "#WeaponCycle", "Next weapon  \u{00B7}  hold: all your gear" },
	} },
	ride = { title = "RIDING", rows = {
		{ "1-8", "Take out a gun" }, { "LMB", "Shoot from the window" }, { "#VehicleLeave", "Get out" },
	} },
	lobby = { title = "SANCTUARY", rows = {
		{ "#OpsHub", "Ops Hub  \u{00B7}  deploy, stash, shop" }, { "#Interact", "Talk / interact" }, { "#FreeCursor", "Free the cursor" }, { "1-8", "Draw a weapon (range)" },
	} },
}
local GENERAL_WARD = { { "RMB", "Bare hands: point  \u{00B7}  hold: mark enemies" }, { "#Sprint", "Sprint" }, { "#Crouch", "Crouch" }, { "#Prone", "Lie down" }, { "#Vault", "Vault / climb" }, { "#VehicleEnter", "Get in a vehicle" }, { "#Heal", "Heal" },
	{ "#Inventory", "Inventory" }, { "#Map", "Map  \u{00B7}  the way out" }, { "#SpellBar", "Show / hide spells" }, { "#Shouts", "Shouts (hold)" }, { "F1", "Settings" } }
local GENERAL_LOBBY = { { "#Sprint", "Sprint" }, { "#Inventory", "Inventory" }, { "F1", "Settings" } }
local SHORT = {
	gun = { { "LMB", "Shoot" }, { "RMB", "Aim" }, { "#Reload", "Reload" }, { "#Interact", "Use, pick up" }, { "#VehicleEnter", "Get in a vehicle" }, { "#Heal", "Heal" }, { "#Inventory", "Bag" } },
	melee = { { "LMB", "Hit" }, { "#Parry", "Block" }, { "1-8", "Take out a gun" }, { "#Interact", "Use, pick up" }, { "#VehicleEnter", "Get in a vehicle" }, { "#Heal", "Heal" }, { "#Inventory", "Bag" } },
	ride = { { "1-8", "Take out a gun" }, { "LMB", "Shoot" }, { "#VehicleLeave", "Get out" } },
	lobby = { { "#OpsHub", "Go out, stash, shop" }, { "#Interact", "Talk, use" }, { "#Inventory", "Bag" } },
}
local function keyOf(k)
	if k:sub(1, 1) == "#" then return Keybinds.keyName(k:sub(2)) or "?" end
	return k
end

local card = H.card(H.column("BottomLeft"), 1, nil, "Controls")
card.Size = UDim2.fromOffset(H.WIDTH, 0) -- same width as the rank bar under it
local body = Instance.new("Frame")
body.Name = "Body"
body.BackgroundTransparency = 1
body.Size = UDim2.new(1, 0, 0, 0)
body.AutomaticSize = Enum.AutomaticSize.Y
body.Parent = card
H.stack(body, 4)

local function clear()
	for _, c in ipairs(body:GetChildren()) do if c:IsA("GuiObject") then c:Destroy() end end
end

local function row(order, key, action)
	local r = Instance.new("Frame")
	r.Name = "Row"
	r.BackgroundTransparency = 1
	r.Size = UDim2.new(1, 0, 0, 18)
	r.LayoutOrder = order
	r.Parent = body
	local cap = KeyCapUI.make(r, key, 18, { stroke = 1 })
	local l = H.text(r, action, { size = 12, color = KeyCapUI.TEXT, h = 18 })
	l.Position = UDim2.fromOffset(cap.Size.X.Offset + 8, 0)
	l.Size = UDim2.new(1, -(cap.Size.X.Offset + 8), 1, 0)
	return r
end

local collapsed = nil   -- nil until we know whether this player is a rookie
local userSet = false   -- once the player presses K, their choice sticks for the session
local full = false      -- every key, or the short list
local current = nil

local function build(ctx)
	clear()
	card.Visible = ctx ~= "none"
	if ctx == "none" then return end
	local set = SETS[ctx]
	local head = Instance.new("Frame")
	head.Name = "Header"
	head.BackgroundTransparency = 1
	head.Size = UDim2.new(1, 0, 0, 18)
	head.LayoutOrder = 0
	head.Parent = body
	local k = H.kicker(head, (collapsed or not full) and "CONTROLS" or set.title, 0)
	k.Size = UDim2.new(1, -70, 1, 0)
	local hint = KeyCapUI.hint(head, Keybinds.keyName("Controls"), collapsed and "Show" or (full and "Hide" or "All"), 16)
	hint.AnchorPoint = Vector2.new(1, 0.5)
	hint.Position = UDim2.new(1, 0, 0.5, 0)
	if collapsed then return end
	local o = 1
	if not full then
		for _, r in ipairs(SHORT[ctx]) do row(o, keyOf(r[1]), r[2]); o += 1 end
		return
	end
	for _, r in ipairs(set.rows) do row(o, keyOf(r[1]), r[2]); o += 1 end
	local rule = Instance.new("Frame")
	rule.Name = "Rule"
	rule.BackgroundColor3 = C.LINE
	rule.BackgroundTransparency = 0.75
	rule.BorderSizePixel = 0
	rule.Size = UDim2.new(1, 0, 0, 1)
	rule.LayoutOrder = o
	rule.Parent = body
	o += 1
	for _, r in ipairs(ctx == "lobby" and GENERAL_LOBBY or GENERAL_WARD) do row(o, keyOf(r[1]), r[2]); o += 1 end
end

local function context()
	-- (Dec 22) in a vehicle: the wheel and the roof gun have their own card; a passenger gets a short one
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	if seat and seat:GetAttribute("Role") then
		return (seat:GetAttribute("Role") == "drive" or seat:GetAttribute("Mount")) and "none" or "ride"
	end
	if _G.EQUIPPED_WEAPON_SLOT ~= nil then return "gun" end
	if IS_MATCH or player:GetAttribute("InGame") == true or player:GetAttribute("InRing") == true or player:GetAttribute("InPvP") == true then return "melee" end
	return "lobby"
end

UIS.InputBegan:Connect(function(input, gp)
	if gp then return end
	if Keybinds.is(input, "Controls") then
		if collapsed then collapsed, full = false, true
		elseif not full then full = true
		else collapsed, full = true, false end
		userSet = true
		current = nil
	end
end)

Keybinds.Changed:Connect(function() current = nil end) -- redraw with the new keys

local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 0.25 then return end
	acc = 0
	if not userSet then
		local want = not H.isRookie()
		if want ~= collapsed then collapsed = want; current = nil end
	end
	local c = context()
	if c ~= current then current = c; build(c) end
end)

-- (road 1) Dec 24 2026: the Highway's notes and endings

-- (no heat 1) Dec 26 2026

-- (gear 1) Dec 26 2026

-- (stance 2) Dec 26 2026

-- (lean 1) Dec 26 2026

-- (door 1) Dec 26 2026

-- (mark 1) Dec 26 2026

-- (mark 2) Dec 26 2026

-- (mark 3) Dec 26 2026
