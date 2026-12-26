--!nocheck
-- LeaveRun (StarterPlayerScripts, Ward and Highway, Dec 26 2026): the way back to the Lobby, whenever you want it.
-- Alex: the truck broke down half way and there was no way to go on or to go home.
-- [Tab] opens the menu; "GO TO THE LOBBY" stands next to BACK on every page ([L], the same key as on the death screen). It asks once.
-- LobbyService does the rest (LobbyRequest "leave_run"): what you carry is lost, the same as closing the game.
local Players, RS, UIS = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("UserInputService")
local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
if not require(Modules:WaitForChild("PlaceConfig")).isMatch() then return end
local MK, KeyCapUI, Keybinds = require(Modules:WaitForChild("MenuKit")), require(Modules:WaitForChild("KeyCapUI")), require(Modules:WaitForChild("Keybinds"))
local remote = HG:WaitForChild("Remotes"):WaitForChild("LobbyRequest", 60)
if not remote then return end
local C = MK.C
local player = Players.LocalPlayer

local gui, root = MK.screen("LeaveRun", 60)
MK.frame(gui, { Name = "Backdrop", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.INK, BackgroundTransparency = 0.25, ZIndex = 1, Active = true })
local box = MK.frame(root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(760, 330), BackgroundColor3 = C.PANEL, BackgroundTransparency = 0.04, ZIndex = 3 })
MK.stroke(box, C.LINE, 0.7)
MK.frame(box, { Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = C.ACCENT, ZIndex = 4 })
MK.text(box, MK.track("GO TO THE LOBBY?"), { font = MK.oswald(Enum.FontWeight.Bold), size = 42, sz = UDim2.fromOffset(680, 52), pos = UDim2.fromOffset(40, 30), z = 4 })
local note = MK.text(box, "", { font = MK.typewriter(), size = 20, color = C.SOFT, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(680, 80), pos = UDim2.fromOffset(40, 98), z = 4 })
local go = MK.primary(box, "GO", { key = "Enter", sz = UDim2.fromOffset(330, 72), pos = UDim2.fromOffset(40, 218), z = 4, name = "Go" })
local stay = MK.primary(box, "STAY", { key = "Tab", sz = UDim2.fromOffset(330, 72), pos = UDim2.fromOffset(390, 218), z = 4, name = "Stay", plain = true })

local open, sent = false, false
local function close()
	if not open then return end
	open = false
	gui.Enabled = false
	MK.popFocus("LeaveRun")
	MK.sound(MK.SND.click, 0.3)
end
local function ask()
	if open or sent or player:GetAttribute("IsDead") == true then return end
	open = true
	note.Text = workspace:GetAttribute("MatchMode") == "War" and "The battle goes on without you."
		or "What you carry is lost. Your stash, your yen, your skins and your notes are safe."
	gui.Enabled = true
	MK.pushFocus("LeaveRun")
	MK.sound(MK.SND.click, 0.3)
end
local function leave()
	if not open or sent then return end
	sent = true
	MK.setEnabled(go, false)
	MK.setLabel(go, "GOING HOME")
	remote:FireServer("leave_run")
	task.delay(12, function() sent = false MK.setEnabled(go, true) MK.setLabel(go, "GO") close() end) -- the teleport failed (or a test in Studio)
	task.delay(1.2, function() if _G.CloseFieldMenu then _G.CloseFieldMenu() end close() end)
end
go.Activated:Connect(leave)
stay.Activated:Connect(close)

-- the button in the menu: beside BACK, on every page
task.spawn(function()
	local menu = player:WaitForChild("PlayerGui"):WaitForChild("FieldMenu", 120)
	local bar = menu and menu:WaitForChild("Root"):WaitForChild("Footer", 30)
	local left = bar and bar:WaitForChild("Back", 10)
	if not left then return end
	local row, cap = KeyCapUI.hint(left, Keybinds.keyName("Return"), "Go to the Lobby", 30)
	row.LayoutOrder = 2
	for _, d in ipairs(row:GetDescendants()) do
		if d:IsA("GuiObject") then d.ZIndex = 7 end
		if d:IsA("TextLabel") and d.Name == "Action" then d.TextColor3 = C.SOFT d.TextStrokeTransparency = 1 end
	end
	for _, d in ipairs(row:GetChildren()) do
		if d:IsA("GuiObject") then
			local hit = MK.new("TextButton", { Name = "Hit", Text = "", BackgroundTransparency = 1, Size = UDim2.new(1, 8, 1, 12), Position = UDim2.fromOffset(-4, -6), ZIndex = 9, Parent = d })
			hit.Activated:Connect(ask)
			hit.MouseEnter:Connect(function() row.Action.TextColor3 = C.BONE end)
			hit.MouseLeave:Connect(function() row.Action.TextColor3 = C.SOFT end)
		end
	end
	Keybinds.Changed:Connect(function() KeyCapUI.relabel(cap, Keybinds.keyName("Return")) end)
	menu:GetPropertyChangedSignal("Enabled"):Connect(function() if not menu.Enabled and not sent then close() end end)
end)

UIS.InputBegan:Connect(function(i)
	if Keybinds.capturing or UIS:GetFocusedTextBox() then return end
	if open then
		if i.KeyCode == Enum.KeyCode.Return or i.KeyCode == Enum.KeyCode.KeypadEnter or i.KeyCode == Enum.KeyCode.ButtonA then leave()
		elseif MK.isBack(i.KeyCode) or Keybinds.is(i, "Return") then close() end
	elseif Keybinds.is(i, "Return") and _G.FIELD_MENU_OPEN == true and not _G.OVERLAY_OPEN and os.clock() - (_G.OVERLAY_CLOSED_AT or 0) > 0.2 then ask() end
end)
