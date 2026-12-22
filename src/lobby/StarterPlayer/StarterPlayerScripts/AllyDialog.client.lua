-- AllyDialog (client, Nov 21 2026): talking to the ally cast.
-- AllyService opens it through Remotes.AllyTalk ("open" / "say" / "close") with the ally's name,
-- unit, line and options (Talk, the role's service, Leave). Options are picked with the mouse or
-- the number keys; every choice goes back to the server, which checks it and answers with the
-- next line. An "action" in the answer hands over to another menu: "hub" (the lobby hub's PLAY
-- tab) or "shrine" (the Purify Shrine). Built from MenuKit / KeyCapUI like every other overlay.

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local MenuKit = require(Modules:WaitForChild("MenuKit"))
local KeyCapUI = require(Modules:WaitForChild("KeyCapUI"))
local talkRemote = HG:WaitForChild("Remotes"):WaitForChild("AllyTalk", 60)
if not talkRemote then return end

local C = MenuKit.C
local frame, text, new, tween = MenuKit.frame, MenuKit.text, MenuKit.new, MenuKit.tween

local gui, root = MenuKit.screen("AllyDialog", 41)
local shade = frame(gui, { Name = "Shade", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.INK, BackgroundTransparency = 1, ZIndex = 1 })
new("UIGradient", { Parent = shade, Rotation = 90, Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.55, 1), NumberSequenceKeypoint.new(1, 0.15) }) })

local panel = frame(root, { Name = "Panel", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromOffset(960, 1020),
	Size = UDim2.fromOffset(1240, 250), BackgroundColor3 = C.INK, BackgroundTransparency = 0.22, ZIndex = 2 })
MenuKit.stroke(panel, C.LINE, 0.65)
frame(panel, { Size = UDim2.new(0, 3, 1, -36), Position = UDim2.fromOffset(0, 18), BackgroundColor3 = C.ACCENT, ZIndex = 3 })

local nameL = text(panel, "", { font = MenuKit.oswald(Enum.FontWeight.Medium), size = 34, sz = UDim2.fromOffset(640, 40),
	pos = UDim2.fromOffset(40, 22), z = 3 })
local unitL = text(panel, "", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 14, color = C.AMBER, sz = UDim2.fromOffset(640, 18),
	pos = UDim2.fromOffset(40, 66), z = 3 })
frame(panel, { Size = UDim2.fromOffset(660, 1), Position = UDim2.fromOffset(40, 94), BackgroundColor3 = C.LINE, BackgroundTransparency = 0.7, ZIndex = 3 })
local lineL = text(panel, "", { size = 22, color = C.BONE, wrap = true, y = Enum.TextYAlignment.Top, sz = UDim2.fromOffset(660, 130),
	pos = UDim2.fromOffset(40, 108), z = 3 })

local optBox = frame(panel, { Name = "Options", Position = UDim2.fromOffset(760, 26), Size = UDim2.fromOffset(450, 200),
	BackgroundTransparency = 1, ZIndex = 3 })
new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = optBox })

local hint = text(root, "", { size = 15, color = C.DIM, sz = UDim2.fromOffset(1240, 22), pos = UDim2.fromOffset(960, 1034),
	anchor = Vector2.new(0.5, 0), x = Enum.TextXAlignment.Center, z = 3 })
hint.Text = "1 - 3  choose     ESC  leave"

local isOpen, current, rows = false, nil, {}
local typeToken = 0
local choose

local function typeLine(s)
	typeToken += 1
	local tok = typeToken
	lineL.Text = s
	lineL.MaxVisibleGraphemes = 0
	task.spawn(function()
		local n = utf8.len(s) or #s
		for i = 1, n, 2 do
			if typeToken ~= tok then return end
			lineL.MaxVisibleGraphemes = i
			task.wait(0.012)
		end
		if typeToken == tok then lineL.MaxVisibleGraphemes = -1 end
	end)
end

local function buildOptions(opts)
	for _, r in ipairs(rows) do r.frame:Destroy() end
	rows = {}
	local compact = #(opts or {}) > 3 -- four options still fit the panel
	local rowH = compact and 46 or 56
	for i, o in ipairs(opts or {}) do
		local b = new("TextButton", { Name = "Opt" .. i, Text = "", AutoButtonColor = false, BorderSizePixel = 0, LayoutOrder = i,
			Size = UDim2.fromOffset(450, rowH), BackgroundColor3 = Color3.fromRGB(44, 46, 50), BackgroundTransparency = 0.55,
			ZIndex = 4, Parent = optBox })
		local stroke = MenuKit.stroke(b, C.BONE, 0.85)
		local cap = KeyCapUI.make(b, tostring(i), 30)
		cap.Position = UDim2.fromOffset(14, (rowH - 30) / 2)
		cap.ZIndex = 5
		for _, d in ipairs(cap:GetDescendants()) do if d:IsA("GuiObject") then d.ZIndex = 6 end end
		local lab = text(b, o.label or "", { font = MenuKit.gotham(Enum.FontWeight.Medium), size = 19,
			color = o.disabled and C.DIM or C.BONE, sz = UDim2.fromOffset(370, 24), pos = UDim2.fromOffset(62, compact and 3 or 7), z = 5 })
		local sub = text(b, o.hint or "", { size = 14, color = o.disabled and C.FAINT or C.DIM, sz = UDim2.fromOffset(370, 18),
			pos = UDim2.fromOffset(62, compact and 25 or 31), z = 5 })
		local row = { frame = b, opt = o, stroke = stroke, label = lab, sub = sub }
		b.MouseEnter:Connect(function()
			if o.disabled then return end
			MenuKit.sound(MenuKit.SND.hover, 0.15)
			tween(b, 0.15, { BackgroundTransparency = 0.25 })
			tween(stroke, 0.15, { Transparency = 0.4 })
		end)
		b.MouseLeave:Connect(function()
			tween(b, 0.2, { BackgroundTransparency = 0.55 })
			tween(stroke, 0.2, { Transparency = 0.85 })
		end)
		b.Activated:Connect(function() choose(i) end)
		rows[i] = row
	end
	hint.Text = ("1 - %d  choose     ESC  leave"):format(#rows)
end

-- the ally's own [E] prompt is hidden (on this client only) while we talk to them
local hiddenPrompt = nil
local function hidePrompt(ally)
	if hiddenPrompt and hiddenPrompt.Parent then hiddenPrompt.Enabled = true end
	hiddenPrompt = nil
	local r = ally and ally:FindFirstChild("HumanoidRootPart")
	local pr = r and r:FindFirstChild("AllyTalk")
	if pr then pr.Enabled = false; hiddenPrompt = pr end
end

local function show(p)
	if not current or current.ally ~= p.ally then hidePrompt(p.ally) end
	current = p
	nameL.Text = (p.name or ""):upper()
	unitL.Text = p.unit or ""
	typeLine(p.line or "")
	buildOptions(p.options)
	if not isOpen then
		isOpen = true
		gui.Enabled = true
		MenuKit.pushFocus("AllyDialog")
		panel.Position = UDim2.fromOffset(960, 1050)
		panel.BackgroundTransparency = 1
		tween(panel, 0.35, { Position = UDim2.fromOffset(960, 1020), BackgroundTransparency = 0.22 }, Enum.EasingStyle.Quint)
		tween(shade, 0.3, { BackgroundTransparency = 0 })
		MenuKit.sound(MenuKit.SND.click, 0.25)
	end
end

local function close()
	if not isOpen then return end
	isOpen = false
	current = nil
	typeToken += 1
	hidePrompt(nil)
	tween(shade, 0.2, { BackgroundTransparency = 1 })
	tween(panel, 0.2, { Position = UDim2.fromOffset(960, 1050), BackgroundTransparency = 1 }).Completed:Connect(function()
		if not isOpen then gui.Enabled = false end
	end)
	MenuKit.popFocus("AllyDialog")
end

local lastPick = 0
function choose(i)
	local r = rows[i]
	if not r or not current or r.opt.disabled then return end
	if os.clock() - lastPick < 0.3 then return end
	lastPick = os.clock()
	MenuKit.sound(MenuKit.SND.click, 0.3)
	talkRemote:FireServer(current.ally, r.opt.id)
	if r.opt.id == "bye" then close() end
end

talkRemote.OnClientEvent:Connect(function(kind, p)
	if kind == "close" then
		if current and p and p.ally == current.ally then close() end
		return
	end
	if type(p) ~= "table" then return end
	if kind == "open" then
		if _G.MENU_OPEN then return end
		show(p)
	elseif kind == "say" then
		if not isOpen then return end
		show(p)
		if p.action then
			-- the ally hands us over to another menu after the line has been read
			task.delay(1.4, function()
				close()
				task.wait(0.25)
				if p.action == "hub" and _G.OpenLobbyHub then
					_G.OpenLobbyHub("PLAY")
				elseif p.action == "shrine" and _G.OpenShrine then
					_G.OpenShrine()
				elseif p.action == "roulette" and _G.OpenPotionRoulette then
					_G.OpenPotionRoulette()
				end
			end)
		end
	end
end)

local KEYS = { [Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3, [Enum.KeyCode.Four] = 4,
	[Enum.KeyCode.KeypadOne] = 1, [Enum.KeyCode.KeypadTwo] = 2, [Enum.KeyCode.KeypadThree] = 3, [Enum.KeyCode.KeypadFour] = 4 }
UIS.InputBegan:Connect(function(input)
	if not isOpen then return end
	local k = input.KeyCode
	if KEYS[k] then
		choose(KEYS[k])
	elseif k == Enum.KeyCode.Escape or k == Enum.KeyCode.ButtonB or k == Enum.KeyCode.Backspace then
		if current then talkRemote:FireServer(current.ally, "bye") end
		close()
	end
end)

-- walking away (or the ally disappearing) ends the conversation
RunService.Heartbeat:Connect(function()
	if not isOpen or not current then return end
	local ally = current.ally
	local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local ar = ally and ally.Parent and ally:FindFirstChild("HumanoidRootPart")
	if not r or not ar or (r.Position - ar.Position).Magnitude > 16 then close() end
end)
player.CharacterRemoving:Connect(close)
