--!nocheck
-- ControlsHud (client, both places) - unified Nov 28 2026
-- The controls card in the HUD's bottom-left corner (HudLayout), drawn with the RE UI kit's key caps
-- (KeyCapUI). It follows what you're doing - gun out, bare-handed / melee, or in the Sanctuary - and
-- lists the general keys underneath. Rookies (first raids) see it open; everyone else gets a one-line
-- "CONTROLS [K]" header until they open it. [K] toggles it.
-- Bindings (keep in step with the scripts that own them):
--   WeaponController LMB shoot, RMB aim, R reload, 1-8 weapons
--   MeleeController  LMB / X attack, hold heavy, RMB shove (hold: charge), G grab, T Heat Action
--   ParryController F   KickPromptGui E   PickupClient Q heal, E use   InventoryLogic Tab
--   SquadClient V shouts   RECameraController Alt camera lock / cursor, Shift sprint, C crouch
--   FieldMenu M map   SettingsController F1   VaultController Space (facing a ledge)   LobbyHub P

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer

local Modules = RS:WaitForChild("HorrorGame"):WaitForChild("Modules")
local KeyCapUI = require(Modules:WaitForChild("KeyCapUI"))
local H = require(Modules:WaitForChild("HudLayout"))
local IS_MATCH = require(Modules:WaitForChild("PlaceConfig")).isMatch()
local C = H.C

local SETS = {
	gun = { title = "GUN", rows = {
		{ "LMB", "Shoot" }, { "RMB", "Aim" }, { "R", "Reload" }, { "1-8", "Switch weapon" },
		{ "X", "Quick melee" }, { "F", "Parry" },
	} },
	melee = { title = "MELEE", rows = {
		{ "LMB", "Combo  \u{00B7}  hold: heavy" }, { "RMB", "Shove  \u{00B7}  hold: charge" }, { "F", "Parry, then counter" },
		{ "G", "Grab / throw" }, { "T", "Heat Action" }, { "E", "Kick a staggered anomaly" },
	} },
	lobby = { title = "SANCTUARY", rows = {
		{ "P", "Ops Hub  \u{00B7}  deploy, stash, shop" }, { "E", "Talk / interact" }, { "Alt", "Free the cursor" }, { "1-8", "Draw a weapon (range)" },
	} },
}
local GENERAL_WARD = { { "Shift", "Sprint" }, { "C", "Crouch (quiet)" }, { "Space", "Vault / climb" }, { "Q", "Heal" },
	{ "Tab", "Inventory" }, { "M", "Map  \u{00B7}  extraction points" }, { "V", "Shouts (hold)" }, { "F1", "Settings" } }
local GENERAL_LOBBY = { { "Shift", "Sprint" }, { "Tab", "Inventory" }, { "F1", "Settings" } }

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
local current = nil

local function build(ctx)
	clear()
	local set = SETS[ctx]
	local head = Instance.new("Frame")
	head.Name = "Header"
	head.BackgroundTransparency = 1
	head.Size = UDim2.new(1, 0, 0, 18)
	head.LayoutOrder = 0
	head.Parent = body
	local k = H.kicker(head, collapsed and "CONTROLS" or set.title, 0)
	k.Size = UDim2.new(1, -70, 1, 0)
	local hint = KeyCapUI.hint(head, "K", collapsed and "Show" or "Hide", 16)
	hint.AnchorPoint = Vector2.new(1, 0.5)
	hint.Position = UDim2.new(1, 0, 0.5, 0)
	if collapsed then return end
	local o = 1
	for _, r in ipairs(set.rows) do row(o, r[1], r[2]); o += 1 end
	local rule = Instance.new("Frame")
	rule.Name = "Rule"
	rule.BackgroundColor3 = C.LINE
	rule.BackgroundTransparency = 0.75
	rule.BorderSizePixel = 0
	rule.Size = UDim2.new(1, 0, 0, 1)
	rule.LayoutOrder = o
	rule.Parent = body
	o += 1
	for _, r in ipairs(ctx == "lobby" and GENERAL_LOBBY or GENERAL_WARD) do row(o, r[1], r[2]); o += 1 end
end

local function context()
	if _G.EQUIPPED_WEAPON_SLOT ~= nil then return "gun" end
	if IS_MATCH or player:GetAttribute("InGame") == true or player:GetAttribute("InRing") == true then return "melee" end
	return "lobby"
end

UIS.InputBegan:Connect(function(input, gp)
	if gp then return end
	if input.KeyCode == Enum.KeyCode.K then
		collapsed = not collapsed
		userSet = true
		current = nil
	end
end)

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
