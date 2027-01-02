-- SanctuaryWaypoints (Lobby only): minimal floating landmark compass pins.
-- Off by default: players turn them on in Settings > INTERFACE > Landmark Pins
-- (_G.TLN_SETTINGS.LandmarkPins, saved by SettingsService). No hotkey: [H] is spell slot 3.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local HG = RS:WaitForChild("HorrorGame")
local PlaceConfig = require(HG:WaitForChild("Modules"):WaitForChild("PlaceConfig"))
if not PlaceConfig.isLobby() then return end

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local lobby = workspace:WaitForChild("Lobby", 20)
if not lobby then return end

local function enabled()
	local s = _G.TLN_SETTINGS
	return s ~= nil and s.LandmarkPins == true
end
local gui = Instance.new("ScreenGui")
gui.Name = "SanctuaryWaypoints"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 8
gui.Parent = player:WaitForChild("PlayerGui")

local PINS = {
	{ name = "SHOP",     obj = function() return lobby:FindFirstChild("RequisitionTerminal") end, col = Color3.fromRGB(255, 200, 75) },
	{ name = "STASH",    obj = function() return lobby:FindFirstChild("StashChest") end,          col = Color3.fromRGB(232, 224, 210) },
	{ name = "ARMOURER", obj = function() return lobby:FindFirstChild("Workbench") end,           col = Color3.fromRGB(165, 200, 235) },
	{ name = "SHRINE",   obj = function() return lobby:FindFirstChild("ShrineAltar") end,         col = Color3.fromRGB(190, 125, 240) },
	{ name = "RANGE",    obj = function() return lobby:FindFirstChild("Range") and lobby.Range:FindFirstChild("Console") end, col = Color3.fromRGB(245, 165, 70) },
	{ name = "VEHICLES", obj = function() local b = lobby:FindFirstChild("Base") local m = b and b:FindFirstChild("Museum") return m and m:FindFirstChild("Board_Bradley") end, col = Color3.fromRGB(226, 218, 200) },
	{ name = "CONVOY",   obj = function() return lobby:FindFirstChild("QueuePads") and lobby.QueuePads:FindFirstChildWhichIsA("BasePart", true) end, col = Color3.fromRGB(120, 220, 140) },
}

local widgets = {}
for _, p in ipairs(PINS) do
	local f = Instance.new("Frame")
	f.Size = UDim2.fromOffset(110, 34)
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BackgroundColor3 = Color3.fromRGB(10, 12, 16)
	f.BackgroundTransparency = 0.35
	f.BorderSizePixel = 0
	f.Visible = false
	f.Parent = gui
	local st = Instance.new("UIStroke")
	st.Color = p.col
	st.Transparency = 0.45
	st.Parent = f
	local dot = Instance.new("Frame")
	dot.Size = UDim2.fromOffset(4, 34)
	dot.BackgroundColor3 = p.col
	dot.BorderSizePixel = 0
	dot.Parent = f
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -10, 0, 16)
	lbl.Position = UDim2.fromOffset(8, 2)
	lbl.BackgroundTransparency = 1
	lbl.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold)
	lbl.TextSize = 11
	lbl.TextColor3 = p.col
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Text = p.name
	lbl.Parent = f
	local distL = Instance.new("TextLabel")
	distL.Size = UDim2.new(1, -10, 0, 14)
	distL.Position = UDim2.fromOffset(8, 17)
	distL.BackgroundTransparency = 1
	distL.Font = Enum.Font.RobotoCondensed
	distL.TextSize = 10
	distL.TextColor3 = Color3.fromRGB(190, 186, 178)
	distL.TextXAlignment = Enum.TextXAlignment.Left
	distL.Parent = f
	table.insert(widgets, { def = p, frame = f, dist = distL })
end

local function getPos(inst)
	if not inst then return nil end
	if inst:IsA("BasePart") then return inst.Position + Vector3.new(0, 4, 0) end
	if inst:IsA("Model") then return inst:GetPivot().Position + Vector3.new(0, 5, 0) end
	return nil
end

RunService.RenderStepped:Connect(function()
	local hide = (not enabled()) or _G.HUB_OPEN or _G.MENU_OPEN or _G.OVERLAY_OPEN or _G.FIELD_MENU_OPEN or (_G.IsInventoryOpen and _G.IsInventoryOpen())
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hide or not hrp then
		for _, w in ipairs(widgets) do w.frame.Visible = false end
		return
	end
	local shown = {}
	for _, w in ipairs(widgets) do
		local pos = getPos(w.def.obj())
		w.frame.Visible = false
		if pos then
			local d = (pos - hrp.Position).Magnitude
			if d >= 12 and d <= 260 then
				local sp, onScreen = camera:WorldToViewportPoint(pos)
				if onScreen and sp.Z > 0 then
					w.x, w.y, w.d = sp.X, sp.Y, d
					w.dist.Text = ("%dm"):format(math.floor(d * 0.35 + 0.5))
					table.insert(shown, w)
				end
			end
		end
	end
	-- no stacking: the nearer pin keeps its spot, a farther one that would cover it slides
	-- below it, so ARMOURER and STASH (side by side in the market) stay readable
	table.sort(shown, function(a, b) return a.d < b.d end)
	local placed = {}
	for _, w in ipairs(shown) do
		local x, y = w.x, w.y
		for _ = 1, #placed do
			local moved = false
			for _, o in ipairs(placed) do
				if math.abs(o.x - x) < 112 and math.abs(o.y - y) < 36 then
					y = o.y + 38
					moved = true
				end
			end
			if not moved then break end
		end
		table.insert(placed, { x = x, y = y })
		w.frame.Position = UDim2.fromOffset(x, y)
		w.frame.Visible = true
	end
end)
