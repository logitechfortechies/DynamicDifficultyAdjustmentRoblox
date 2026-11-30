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

local card = H.card(H.column("Right"), 2, 44, "AirSupport")
card.Visible = false
local cap = KeyCapUI.make(card, Keybinds.keyName("AirSupport"), 24)
Keybinds.Changed:Connect(function() KeyCapUI.relabel(cap, Keybinds.keyName("AirSupport")) end)
cap.AnchorPoint = Vector2.new(0, 0.5)
cap.Position = UDim2.new(0, 0, 0.5, 0)
local kick = H.kicker(card, "AIR SUPPORT", 0)
kick.Position = UDim2.fromOffset(34, -2)
kick.Size = UDim2.new(1, -34, 0, 14)
kick.TextSize = 12
local lbl = H.text(card, "RAIJIN 1-1 READY", { size = 15, font = H.oswald(Enum.FontWeight.Medium), h = 16 })
lbl.Position = UDim2.fromOffset(34, 12)
lbl.Size = UDim2.new(1, -34, 0, 16)

local function refresh()
	local owned = player:GetAttribute("Pass_Gunship") == true
	local ready = player:GetAttribute("AirSupportReady") == true
	local inGame = player:GetAttribute("InGame") == true
	card.Visible = owned and inGame
	lbl.Text = H.track(ready and "RAIJIN 1-1 READY" or "RAIJIN EXPENDED")
	lbl.TextColor3 = ready and C.BONE or C.DIM
	cap.BackgroundTransparency = ready and 0.1 or 0.6
end

for _, a in ipairs({ "Pass_Gunship", "AirSupportReady", "InGame" }) do
	player:GetAttributeChangedSignal(a):Connect(refresh)
end
refresh()

UIS.InputBegan:Connect(function(inp, gp)
	if gp or not Keybinds.is(inp, "AirSupport") then return end
	if _G.MENU_OPEN or _G.INVENTORY_OPEN or _G.FIELD_MENU_OPEN or _G.OVERLAY_OPEN then return end
	if player:GetAttribute("Pass_Gunship") == true and player:GetAttribute("AirSupportReady") == true then
		remote:FireServer()
	end
end)
