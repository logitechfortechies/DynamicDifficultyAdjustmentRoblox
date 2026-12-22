--!nocheck
local Keybinds = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Keybinds")) -- Settings > CONTROLS
-- AirSupportClient (client, match place) - HUD card Nov 28 2026
-- For Raijin Priority Strike gamepass owners: press [U] in Shimokawa Ward to call Raijin 1-1 once per raid.
-- The status card sits under EXTRACTION in the HUD's right column (HudLayout), with the kit's key cap.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RS = game:GetService("ReplicatedStorage")
local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
if not require(Modules:WaitForChild("PlaceConfig")).isMatch() then return end

local H = require(Modules:WaitForChild("HudLayout"))
local KeyCapUI = require(Modules:WaitForChild("KeyCapUI"))
local C = H.C
local player = Players.LocalPlayer
local remote = HG:WaitForChild("Remotes"):WaitForChild("CallAirSupport", 30)
if not remote then return end

-- the same card as the Highway's: CALL, then a key, a name and a status
local card = H.card(H.column("Right"), 2, 68, "AirSupport")
H.kicker(card, "CALL", 0)
card.Visible = false
local cap = KeyCapUI.make(card, Keybinds.keyName("AirSupport"), 22)
Keybinds.Changed:Connect(function() KeyCapUI.relabel(cap, Keybinds.keyName("AirSupport")) end)
cap.Position = UDim2.fromOffset(0, 24)
local nameL = H.text(card, "Gunship", { size = 16, font = H.oswald(Enum.FontWeight.Medium), h = 26 })
nameL.Position = UDim2.fromOffset(34, 22)
nameL.Size = UDim2.new(1, -140, 0, 26)
local lbl = H.text(card, "READY", { size = 15, font = H.oswald(Enum.FontWeight.Bold), h = 26 })
lbl.TextXAlignment = Enum.TextXAlignment.Right
lbl.Position = UDim2.new(1, -110, 0, 22)
lbl.Size = UDim2.fromOffset(110, 26)

local function refresh()
	local owned = player:GetAttribute("Pass_Gunship") == true
	local ready = player:GetAttribute("AirSupportReady") == true
	local inGame = player:GetAttribute("InGame") == true
	card.Visible = owned and inGame and workspace:GetAttribute("PlaceMode") ~= "Endless"
	lbl.Text = ready and "READY" or "USED"
	nameL.TextColor3 = ready and C.BONE or C.DIM
	lbl.TextColor3 = ready and C.BONE or C.DIM
	cap.BackgroundTransparency = ready and 0.1 or 0.6
end

for _, a in ipairs({ "Pass_Gunship", "AirSupportReady", "InGame" }) do
	player:GetAttributeChangedSignal(a):Connect(refresh)
end
refresh()

UIS.InputBegan:Connect(function(inp, gp)
	if gp or not Keybinds.is(inp, "AirSupport") then return end
	if workspace:GetAttribute("PlaceMode") == "Endless" then return end -- HighwayHud calls it there
	if _G.MENU_OPEN or _G.INVENTORY_OPEN or _G.FIELD_MENU_OPEN or _G.OVERLAY_OPEN then return end
	if player:GetAttribute("Pass_Gunship") == true and player:GetAttribute("AirSupportReady") == true then
		remote:FireServer()
	end
end)
