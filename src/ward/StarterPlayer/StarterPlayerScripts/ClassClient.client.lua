--!nocheck
-- ClassClient (LocalScript, match places, Dec 25 2026): what the tools of the nation classes look and sound like in the Highway and the Ward. The WAR
-- mode has its own screen (WarClient). (Dec 26) The tools themselves are on the [Q] wheel (WeaponWheel, ItemHands): no cards, no keys of their own.
local RS, Players = game:GetService("ReplicatedStorage"), game:GetService("Players")
local player = Players.LocalPlayer
local HG = RS:WaitForChild("HorrorGame")
local Modules, Remotes = HG:WaitForChild("Modules"), HG:WaitForChild("Remotes")
if not require(Modules:WaitForChild("PlaceConfig")).isMatch() then return end
while workspace:GetAttribute("MatchMode") == nil do task.wait(0.5) end
if workspace:GetAttribute("MatchMode") == "War" then return end
local MK = require(Modules:WaitForChild("MenuKit"))
local Kit = require(Modules:WaitForChild("ClassKit"))
local okH, HudLayout = pcall(require, Modules:WaitForChild("HudLayout", 10))
local fxRE = Remotes:WaitForChild("WarFx", 60)
if not fxRE then return end
local cam = workspace.CurrentCamera

local hud = MK.new("ScreenGui", { Name = "ClassHud", ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 14, Enabled = false, Parent = player:WaitForChild("PlayerGui") })
local root = MK.frame(hud, { Name = "Root", Size = UDim2.fromOffset(1920, 1080), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), BackgroundTransparency = 1 })
local scale = MK.new("UIScale", { Parent = root })
local function rescale() scale.Scale = math.min(cam.ViewportSize.X / 1920, cam.ViewportSize.Y / 1080) end
rescale()
cam:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)

local tell = Kit.note(root)
local FX = Kit.fx({ mine = function() return 1 end, tell = tell })
fxRE.OnClientEvent:Connect(function(kind, ...) if FX[kind] then FX[kind](...) end end)

while true do
	local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	hud.Enabled = player:GetAttribute("InGame") == true and h ~= nil and h.Health > 0 and _G.MENU_OPEN ~= true and _G.INVENTORY_OPEN ~= true and not (okH and HudLayout.hidden and HudLayout.hidden())
	task.wait(0.25)
end
