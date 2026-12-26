-- WardFiles
--
-- Files found in the ward (WardSecretsService) and the RE-style reader:
-- the paper copy on the left in its own handwriting / typewriter font, the
-- transcription on the right. Reading a new file also drops an
-- "OBTAINED FILE" line into the pickup feed.
--
-- API
--   _G.WARD_FILES          { list = {file...}, byId = {}, total = n, categories = {} }
--   _G.OpenFileReader(id)
--   _G.OnWardFilesChanged  set by the FieldMenu FILES page; called after every sync
--
-- Controls: [Wheel] / [W S] scroll, [Backspace] / [Esc] / [E] back.

local Players           = game:GetService("Players")
local UIS               = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HG       = ReplicatedStorage:WaitForChild("HorrorGame")
local MenuKit  = require(HG:WaitForChild("Modules"):WaitForChild("MenuKit"))
local ItemRegistry = require(HG.Modules:WaitForChild("ItemRegistry"))
local fileSync = HG:WaitForChild("Remotes"):WaitForChild("FileSync")

local C = MenuKit.C
local frame, text, new, tween = MenuKit.frame, MenuKit.text, MenuKit.new, MenuKit.tween

local SND_PAPER = "rbxassetid://9125724963" -- paper rustle (Pro Sound Effects)

_G.WARD_FILES = _G.WARD_FILES or { list = {}, byId = {}, total = 0, categories = {} }

-- paper fonts per style
local STYLE = {
	typed  = { font = MenuKit.font("SpecialElite"), title = 26, body = 19 },
	hand   = { font = MenuKit.font("IndieFlower"), title = 36, body = 25 },
	marker = { font = MenuKit.font("PermanentMarker"), title = 30, body = 44 },
}

---------------------------------------------------------------------------
-- UI
---------------------------------------------------------------------------
local gui, root = MenuKit.screen("FileReader", 34)
local backdrop = frame(gui, { Name = "Backdrop", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.INK, BackgroundTransparency = 0.3, ZIndex = 1 })

-- the paper copy
local PAPER_POS = UDim2.fromOffset(560, 545)
local paperHolder = frame(root, { Name = "Paper", Size = UDim2.fromOffset(640, 830), Position = PAPER_POS,
	AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Rotation = -1.6, ZIndex = 2 })
frame(paperHolder, { Name = "Shadow", Size = UDim2.fromScale(1, 1), Position = UDim2.fromOffset(16, 20),
	BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.5, ZIndex = 2 })
local paper = frame(paperHolder, { Name = "Sheet", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.PAPER, ZIndex = 3 })
new("UIGradient", { Rotation = 90, Parent = paper, Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(214, 206, 190)), ColorSequenceKeypoint.new(0.18, Color3.fromRGB(234, 229, 216)),
	ColorSequenceKeypoint.new(0.8, Color3.fromRGB(228, 222, 208)), ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 192, 176)) }) })
local tape = frame(paperHolder, { Name = "Tape", Size = UDim2.fromOffset(120, 46), Position = UDim2.new(0.5, 0, 0, -14),
	AnchorPoint = Vector2.new(0.5, 0), Rotation = 4, BackgroundColor3 = Color3.fromRGB(200, 200, 196), BackgroundTransparency = 0.35, ZIndex = 6 })
local pHeader = text(paper, "", { sz = UDim2.fromOffset(560, 24), pos = UDim2.fromOffset(40, 40), color = C.PENINK,
	x = Enum.TextXAlignment.Center, size = 17, z = 4 })
local pRule = frame(paper, { Size = UDim2.fromOffset(560, 2), Position = UDim2.fromOffset(40, 70), BackgroundColor3 = C.PENINK,
	BackgroundTransparency = 0.4, ZIndex = 4 })
local pTitle = text(paper, "", { sz = UDim2.fromOffset(560, 44), pos = UDim2.fromOffset(40, 86), color = C.PENINK, z = 4 })
local pBody = text(paper, "", { sz = UDim2.fromOffset(560, 640), pos = UDim2.fromOffset(40, 150), color = C.PENINK,
	wrap = true, y = Enum.TextYAlignment.Top, z = 4, transp = 0.05 })
pBody.TextScaled = true
local pBodyMax = new("UITextSizeConstraint", { MaxTextSize = 22, MinTextSize = 9, Parent = pBody })

-- transcription panel
local panel = frame(root, { Name = "Panel", Position = UDim2.fromOffset(1170, 150), Size = UDim2.fromOffset(640, 780),
	BackgroundColor3 = C.INK, BackgroundTransparency = 0.22, ZIndex = 2 })
MenuKit.stroke(panel, C.LINE, 0.65)
local glyph = frame(panel, { Size = UDim2.fromOffset(30, 38), Position = UDim2.new(0.5, 0, 0, 34), AnchorPoint = Vector2.new(0.5, 0),
	BackgroundTransparency = 1, ZIndex = 3 })
MenuKit.stroke(glyph, C.BONE, 0.1, 1.5)
for i = 1, 3 do
	frame(glyph, { Size = UDim2.fromOffset(16, 2), Position = UDim2.fromOffset(7, 9 + i * 6), BackgroundColor3 = C.BONE,
		BackgroundTransparency = 0.25, ZIndex = 3 })
end
local tCategory = text(panel, "", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 13, color = C.DIM,
	sz = UDim2.new(1, -60, 0, 18), pos = UDim2.fromOffset(30, 88), x = Enum.TextXAlignment.Center, z = 3 })
local tTitle = text(panel, "", { font = MenuKit.gotham(Enum.FontWeight.Medium), size = 30, sz = UDim2.new(1, -60, 0, 40),
	pos = UDim2.fromOffset(30, 108), x = Enum.TextXAlignment.Center, z = 3 })
frame(panel, { Size = UDim2.new(1, -60, 0, 1), Position = UDim2.fromOffset(30, 166), BackgroundColor3 = C.LINE,
	BackgroundTransparency = 0.6, ZIndex = 3 })
local scroll = new("ScrollingFrame", { Position = UDim2.fromOffset(30, 186), Size = UDim2.new(1, -44, 0, 520),
	BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = C.LINE,
	ScrollBarImageTransparency = 0.3, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollingDirection = Enum.ScrollingDirection.Y, ZIndex = 3, Parent = panel })
local tBody = text(scroll, "", { size = 20, color = C.SOFT, wrap = true, y = Enum.TextYAlignment.Top,
	sz = UDim2.new(1, -24, 0, 0), z = 3 })
tBody.AutomaticSize = Enum.AutomaticSize.Y
tBody.LineHeight = 1.18
text(panel, "\u{25CB}  BACK", { font = MenuKit.gotham(Enum.FontWeight.Bold), size = 15, color = C.SOFT,
	sz = UDim2.new(1, 0, 0, 22), pos = UDim2.new(0, 0, 1, -44), x = Enum.TextXAlignment.Center, z = 3 })

text(root, "[Wheel / W S] Scroll     [Backspace] Back", { size = 15, color = C.DIM, sz = UDim2.fromOffset(900, 22),
	pos = UDim2.fromOffset(1810, 1030), anchor = Vector2.new(1, 0.5), x = Enum.TextXAlignment.Right, z = 3 })
local closeBtn = MenuKit.button(root, "\u{00D7}  CLOSE", { size = 15, color = C.SOFT, bgT = 1, sz = UDim2.fromOffset(120, 30),
	pos = UDim2.fromOffset(110, 1030), anchor = Vector2.new(0, 0.5), z = 3 })
closeBtn.TextXAlignment = Enum.TextXAlignment.Left

---------------------------------------------------------------------------
-- Open / close
---------------------------------------------------------------------------
local isOpen = false
local openedAt = 0

local function render(f)
	local st = STYLE[f.style] or STYLE.typed
	pHeader.Visible = f.header ~= nil
	pRule.Visible = f.header ~= nil
	pHeader.Text = f.header or ""
	pHeader.FontFace = MenuKit.font("SpecialElite")
	pTitle.FontFace = st.font
	pTitle.TextSize = st.title
	pTitle.Text = f.style == "marker" and "" or f.title
	pTitle.Position = UDim2.fromOffset(40, f.header and 86 or 50)
	pBody.FontFace = st.font
	pBodyMax.MaxTextSize = st.body
	pBody.Text = f.body
	local top = f.style == "marker" and 110 or (f.header and 150 or 116)
	pBody.Position = UDim2.fromOffset(40, top)
	pBody.Size = UDim2.fromOffset(560, 790 - top)
	tape.Visible = f.style ~= "typed"
	paperHolder.Rotation = f.style == "typed" and -1.2 or (f.style == "marker" and 2.4 or -2.2)

	tCategory.Text = string.upper(f.category or "")
	tTitle.Text = f.title
	tBody.Text = f.body
	scroll.CanvasPosition = Vector2.zero
end

local function close()
	if not isOpen then return end
	isOpen = false
	gui.Enabled = false
	MenuKit.blur("FileReader", false)
	MenuKit.popFocus("FileReader")
end

local function open(id)
	local f = _G.WARD_FILES.byId[id]
	if not f or not MenuKit.canOpen() then return end
	render(f)
	openedAt = os.clock()
	if isOpen then return end
	isOpen = true
	MenuKit.pushFocus("FileReader")
	MenuKit.blur("FileReader", true)
	gui.Enabled = true
	backdrop.BackgroundTransparency = 1
	tween(backdrop, 0.25, { BackgroundTransparency = 0.3 })
	paperHolder.Position = PAPER_POS + UDim2.fromOffset(-40, 30)
	tween(paperHolder, 0.35, { Position = PAPER_POS }, Enum.EasingStyle.Quint)
	panel.Position = UDim2.fromOffset(1200, 150)
	tween(panel, 0.35, { Position = UDim2.fromOffset(1170, 150) }, Enum.EasingStyle.Quint)
	MenuKit.sound(SND_PAPER, 0.5)
end

_G.OpenFileReader = open
_G.CloseFileReader = function() if isOpen then close() end end
_G.IsFileReaderOpen = function() return isOpen end

closeBtn.Activated:Connect(close)

UIS.InputBegan:Connect(function(input)
	if not isOpen then return end
	local k = input.KeyCode
	if k == Enum.KeyCode.Backspace or k == Enum.KeyCode.Escape or k == Enum.KeyCode.ButtonB
		or (k == Enum.KeyCode.E and os.clock() - openedAt > 0.3) then
		close()
	elseif k == Enum.KeyCode.W or k == Enum.KeyCode.Up or k == Enum.KeyCode.DPadUp then
		scroll.CanvasPosition -= Vector2.new(0, 90)
	elseif k == Enum.KeyCode.S or k == Enum.KeyCode.Down or k == Enum.KeyCode.DPadDown then
		scroll.CanvasPosition += Vector2.new(0, 90)
	end
end)

---------------------------------------------------------------------------
-- Sync from the server
---------------------------------------------------------------------------
-- Files you've already read don't show their prompt any more, so a key lying
-- on a note (or a safe under one) can be reached. Re-read them in FILES.
-- The other way round, a key lying on a note you haven't read yet can't be
-- picked up until you have: both prompts use E, and one press would open the
-- reader and the key view on top of each other.
local KEY_ON_NOTE = 2.5 -- studs
local gatedKeys = setmetatable({}, { __mode = "k" }) -- key prompts this script turned off

local function hideReadPrompts()
	local ws = workspace:FindFirstChild("WardSecrets")
	local folder = ws and ws:FindFirstChild("Files")
	if not folder then return end
	local unread = {}
	for _, m in ipairs(folder:GetChildren()) do
		local id = m:GetAttribute("FileId")
		if id and _G.WARD_FILES.byId[id] then
			for _, d in ipairs(m:GetDescendants()) do
				if d:IsA("ProximityPrompt") and d.Enabled then d.Enabled = false end
			end
		elseif id and m.PrimaryPart then
			table.insert(unread, m.PrimaryPart.Position)
		end
	end
	local items = workspace:FindFirstChild("Items")
	if not items then return end
	for _, it in ipairs(items:GetChildren()) do
		local reg = ItemRegistry.get(it:GetAttribute("ItemId") or it.Name)
		if reg and reg.keyItem and it:IsA("Model") then
			local pos = it:GetPivot().Position
			local onNote = false
			for _, p in ipairs(unread) do
				if (p - pos).Magnitude <= KEY_ON_NOTE then onNote = true break end
			end
			for _, d in ipairs(it:GetDescendants()) do
				if d:IsA("ProximityPrompt") then
					if onNote and d.Enabled then
						d.Enabled = false
						gatedKeys[d] = true
					elseif not onNote and gatedKeys[d] then
						gatedKeys[d] = nil
						d.Enabled = true
					end
				end
			end
		end
	end
end
-- keys respawn on their notes while their locker is still shut
task.spawn(function()
	local items = workspace:WaitForChild("Items", 60)
	if not items then return end
	items.ChildAdded:Connect(function()
		task.delay(0.25, function() pcall(hideReadPrompts) end)
	end)
end)
task.spawn(function()
	while true do
		task.wait(2)
		pcall(hideReadPrompts) -- props stream in and out
	end
end)

local function valid(f)
	return type(f) == "table" and type(f.id) == "string" and type(f.title) == "string" and type(f.body) == "string"
end

fileSync.OnClientEvent:Connect(function(data)
	if type(data) ~= "table" then return end
	local store = _G.WARD_FILES
	store.list, store.byId = {}, {}
	for _, f in ipairs(type(data.files) == "table" and data.files or {}) do
		if valid(f) then
			table.insert(store.list, f)
			store.byId[f.id] = f
		end
	end
	store.total = tonumber(data.total) or #store.list
	store.count = tonumber(data.count)
	store.categories = type(data.categories) == "table" and data.categories or store.categories
	if _G.OnWardFilesChanged then pcall(_G.OnWardFilesChanged) end
	pcall(hideReadPrompts)

	local f = data.open and store.byId[data.open]
	if f then
		if data.isNew and _G.PushPickupFeed then
			pcall(_G.PushPickupFeed, nil, 1, { header = "OBTAINED FILE", name = f.title, icon = "text:FILE", color = C.BONE })
		end
		open(f.id)
	end
end)

-- close when the title menu comes back or the player dies
local died = HG.Remotes:FindFirstChild("PlayerDied")
if died then died.OnClientEvent:Connect(close) end
game:GetService("RunService").Heartbeat:Connect(function()
	if isOpen and _G.MENU_OPEN then close() end
end)

-- ask for our files once we're ready
task.spawn(function()
	task.wait(2)
	fileSync:FireServer()
end)

-- (road 1) Dec 24 2026: the Highway's notes and endings
