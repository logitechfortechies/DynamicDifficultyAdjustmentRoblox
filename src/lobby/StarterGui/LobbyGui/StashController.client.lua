-- StashController
--
-- The stash screen at the chest in the Sanctuary. Left: what's in your stash
-- (saved between sessions). Right: what you're carrying. TAKE / STORE move a
-- whole stack; InventoryService does the actual move and saves.

local Players                = game:GetService("Players")
local ReplicatedStorage      = game:GetService("ReplicatedStorage")
local UserInputService       = game:GetService("UserInputService")
local RunService             = game:GetService("RunService")
local ProximityPromptService = game:GetService("ProximityPromptService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local gui    = script.Parent

local remotes      = ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Remotes")
local stashRequest = remotes:WaitForChild("StashRequest")
local stashSync    = remotes:WaitForChild("StashSync")

local BONE, RED, DIM = Color3.fromRGB(232, 224, 210), Color3.fromRGB(178, 34, 34), Color3.fromRGB(150, 145, 138)
local OSWALD = "rbxasset://fonts/families/Oswald.json"
local ELITE  = "rbxasset://fonts/families/SpecialElite.json"

---------------------------------------------------------------------------
-- UI
---------------------------------------------------------------------------
local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function text(parent, props)
	local t = new("TextLabel", { BackgroundTransparency = 1, TextColor3 = BONE, TextXAlignment = Enum.TextXAlignment.Left,
		FontFace = Font.new(OSWALD, Enum.FontWeight.Medium), TextSize = 16, ZIndex = 42 }, parent)
	for k, v in pairs(props) do t[k] = v end
	return t
end

local screen = new("Frame", { Name = "Stash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 0.45, BorderSizePixel = 0, Visible = false, ZIndex = 40 }, gui)
local card = new("Frame", { Size = UDim2.fromOffset(880, 520), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundColor3 = Color3.fromRGB(10, 10, 10), BackgroundTransparency = 0.08, BorderSizePixel = 0, ZIndex = 41 }, screen)
local scale = new("UIScale", {}, card)
new("UIStroke", { Color = RED, Transparency = 0.55 }, card)
new("Frame", { Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = RED, BorderSizePixel = 0, ZIndex = 42 }, card)
text(card, { Text = "STASH", FontFace = Font.new(OSWALD, Enum.FontWeight.Bold), TextSize = 46, Size = UDim2.fromOffset(400, 54), Position = UDim2.fromOffset(36, 20) })
local sub = text(card, { Text = "", FontFace = Font.new(ELITE), TextSize = 15, TextColor3 = DIM, Size = UDim2.fromOffset(800, 22), Position = UDim2.fromOffset(38, 74) })

local function column(x, title)
	text(card, { Text = title, TextSize = 15, TextColor3 = RED, Size = UDim2.fromOffset(400, 20), Position = UDim2.fromOffset(x, 110) })
	local list = new("ScrollingFrame", { Size = UDim2.fromOffset(400, 320), Position = UDim2.fromOffset(x, 136), BackgroundTransparency = 1,
		BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = DIM, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 42 }, card)
	new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	return list
end
local stashList   = column(36, "IN YOUR STASH")
local carriedList = column(456, "YOU'RE CARRYING")

local message = text(card, { Text = "", TextColor3 = RED, TextSize = 15, Size = UDim2.fromOffset(500, 24), Position = UDim2.fromOffset(38, 470) })
local closeBtn = new("TextButton", { Text = "CLOSE", FontFace = Font.new(OSWALD, Enum.FontWeight.Medium), TextSize = 18, TextColor3 = BONE,
	BackgroundColor3 = Color3.fromRGB(24, 24, 24), BackgroundTransparency = 0.1, BorderSizePixel = 0, AutoButtonColor = false,
	Size = UDim2.fromOffset(140, 38), Position = UDim2.fromOffset(704, 464), ZIndex = 42 }, card)
new("UIStroke", { Color = BONE, Transparency = 0.7, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, closeBtn)

local function row(list, order, name, count, buttonText, onClick)
	local r = new("Frame", { Size = UDim2.new(1, -8, 0, 34), BackgroundColor3 = Color3.fromRGB(26, 26, 26), BackgroundTransparency = 0.2,
		BorderSizePixel = 0, LayoutOrder = order, ZIndex = 42 }, list)
	text(r, { Text = name, Size = UDim2.fromOffset(230, 34), Position = UDim2.fromOffset(12, 0), TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 43 })
	text(r, { Text = count > 1 and ("\u{00D7} " .. count) or "", TextColor3 = DIM, Size = UDim2.fromOffset(60, 34), Position = UDim2.fromOffset(244, 0), ZIndex = 43 })
	local b = new("TextButton", { Text = buttonText, FontFace = Font.new(OSWALD, Enum.FontWeight.Medium), TextSize = 14, TextColor3 = BONE,
		BackgroundColor3 = RED, BackgroundTransparency = 0.15, BorderSizePixel = 0, AutoButtonColor = true,
		Size = UDim2.fromOffset(76, 26), Position = UDim2.new(1, -82, 0.5, -13), ZIndex = 43 }, r)
	b.Activated:Connect(onClick)
end

---------------------------------------------------------------------------
-- Data + render
---------------------------------------------------------------------------
local stash = {}
local saving = false
local lastSig = ""

local function inventorySig()
	local parts = {}
	for i = 1, (_G.INVENTORY_SLOTS or 15) do
		local it = (_G.INVENTORY or {})[i]
		if it then table.insert(parts, i .. it.id .. (it.quantity or 1)) end
	end
	return table.concat(parts, "|")
end

local function render()
	for _, list in ipairs({ stashList, carriedList }) do
		for _, c in ipairs(list:GetChildren()) do if c:IsA("GuiObject") then c:Destroy() end end
	end
	if #stash == 0 then
		text(stashList, { Text = "Empty. Extract with loot and store it here.", FontFace = Font.new(ELITE), TextSize = 14, TextColor3 = DIM, Size = UDim2.new(1, 0, 0, 30), ZIndex = 42 })
	end
	for i, e in ipairs(stash) do
		row(stashList, i, e.name, e.count, "TAKE", function()
			stashRequest:FireServer({ action = "withdraw", id = e.id })
		end)
	end
	local any = false
	for i = 1, (_G.INVENTORY_SLOTS or 15) do
		local it = (_G.INVENTORY or {})[i]
		if it then
			any = true
			row(carriedList, i, it.name or it.id, tonumber(it.quantity) or 1, "STORE", function()
				stashRequest:FireServer({ action = "deposit", slot = i })
			end)
		end
	end
	if not any then
		text(carriedList, { Text = "Nothing. Take something from your stash.", FontFace = Font.new(ELITE), TextSize = 14, TextColor3 = DIM, Size = UDim2.new(1, 0, 0, 30), ZIndex = 42 })
	end
	sub.Text = saving and "Saved between sessions. Anything you carry into the ward is at risk until you extract."
		or "Not saving this session (in Studio, turn on API access in Game Settings > Security)."
	lastSig = inventorySig()
end

stashSync.OnClientEvent:Connect(function(data)
	if type(data) ~= "table" then return end
	stash = data.stash or {}
	saving = data.saving == true
	message.Text = data.message or ""
	if screen.Visible then render() end
end)

---------------------------------------------------------------------------
-- Open / close
---------------------------------------------------------------------------
local cursorConn
local function open()
	-- Nov 21 2026: the lobby hub's CHARACTER tab (LobbyHub) is the stash screen now
	if _G.OpenLobbyHub then return end
	if screen.Visible or _G.MENU_OPEN or player:GetAttribute("Mode") ~= "Lobby" then return end
	scale.Scale = math.clamp(camera.ViewportSize.Y / 1080, 0.6, 1.3)
	message.Text = ""
	screen.Visible = true
	_G.FORCE_MOUSE_DEFAULT = true
	cursorConn = RunService.Heartbeat:Connect(function()
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		if inventorySig() ~= lastSig then render() end
		-- walked away / deployed
		if player:GetAttribute("Mode") ~= "Lobby" then screen.Visible = false end
	end)
	render()
	stashRequest:FireServer({ action = "refresh" })
end
local function close()
	if not screen.Visible then return end
	screen.Visible = false
	if cursorConn then cursorConn:Disconnect(); cursorConn = nil end
	_G.FORCE_MOUSE_DEFAULT = false
	if _G.ApplyMouseMode then _G.ApplyMouseMode() end
end

screen:GetPropertyChangedSignal("Visible"):Connect(function()
	if not screen.Visible and cursorConn then close() end
end)
closeBtn.Activated:Connect(close)
UserInputService.InputBegan:Connect(function(input)
	if not screen.Visible then return end
	local k = input.KeyCode
	if k == Enum.KeyCode.Escape or k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB then close() end
end)
ProximityPromptService.PromptTriggered:Connect(function(prompt, who)
	if who == player and prompt:GetAttribute("LobbyStash") then open() end
end)
