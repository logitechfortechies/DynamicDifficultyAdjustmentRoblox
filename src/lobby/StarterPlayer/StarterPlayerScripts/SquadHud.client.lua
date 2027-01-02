-- SquadHud
local Keybinds = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Keybinds")) -- Settings > CONTROLS
--
-- Co-op awareness:
--  * A floating tag over every other player's head: name, health bar, and a
--    red "DOWN - REVIVE" marker when they need help (visible through walls).
--  * A squad list on the left of the screen with health and where they are
--    (Sanctuary / Ward / Down / Dead). Shown when 2+ players are in. Match
--    servers are public (up to 12): the list holds you and the LIST_MAX
--    survivors nearest to you, anyone who is down first.

local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local BONE  = Color3.fromRGB(232, 224, 210)
local RED   = Color3.fromRGB(205, 52, 44)
local DIM   = Color3.fromRGB(150, 145, 138)
local OSWALD = "rbxasset://fonts/families/Oswald.json"
local LIST_MAX = 5 -- other survivors in the list (plus you)

local function healthColor(f)
	if f > 0.6 then return Color3.fromRGB(120, 190, 110) end
	if f > 0.3 then return Color3.fromRGB(225, 180, 70) end
	return RED
end

local function statusOf(p)
	local char = p.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or p:GetAttribute("IsDead") == true then return "DEAD", 0, RED end
	if char:GetAttribute("Downed") == true then return "DOWN", 0, RED end
	local f = hum.MaxHealth > 0 and hum.Health / hum.MaxHealth or 0
	if p:GetAttribute("Mode") == "Survival" then return "WARD", f, BONE end
	return "SANCTUARY", f, DIM
end

---------------------------------------------------------------------------
-- Overhead tags
---------------------------------------------------------------------------
local tags = {} -- player -> { gui, name, fill, state }

local function makeTag(p, head)
	local bb = Instance.new("BillboardGui")
	bb.Name = "TeamTag"
	bb.Size = UDim2.fromOffset(170, 46)
	bb.StudsOffset = Vector3.new(0, 2.7, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 160
	bb.LightInfluence = 0
	bb.ResetOnSpawn = false
	bb.Adornee = head
	bb.Parent = player:WaitForChild("PlayerGui")

	local name = Instance.new("TextLabel")
	name.Size = UDim2.new(1, 0, 0, 20)
	name.BackgroundTransparency = 1
	name.FontFace = Font.new(OSWALD, Enum.FontWeight.Bold)
	name.TextSize = 15
	name.TextColor3 = BONE
	name.TextStrokeTransparency = 0.5
	name.Text = p.DisplayName
	name.Parent = bb

	local trackF = Instance.new("Frame")
	trackF.Size = UDim2.fromOffset(110, 4)
	trackF.Position = UDim2.new(0.5, 0, 0, 23)
	trackF.AnchorPoint = Vector2.new(0.5, 0)
	trackF.BackgroundColor3 = Color3.new(0, 0, 0)
	trackF.BackgroundTransparency = 0.4
	trackF.BorderSizePixel = 0
	trackF.Parent = bb
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BorderSizePixel = 0
	fill.Parent = trackF

	local state = Instance.new("TextLabel")
	state.Size = UDim2.new(1, 0, 0, 16)
	state.Position = UDim2.fromOffset(0, 29)
	state.BackgroundTransparency = 1
	state.FontFace = Font.new(OSWALD, Enum.FontWeight.Bold)
	state.TextSize = 13
	state.TextColor3 = RED
	state.TextStrokeTransparency = 0.4
	state.Text = ""
	state.Parent = bb

	return { gui = bb, fill = fill, state = state, head = head }
end

local function dropTag(p)
	local t = tags[p]
	if t then t.gui:Destroy(); tags[p] = nil end
end

---------------------------------------------------------------------------
-- Squad list
---------------------------------------------------------------------------
local hud = Instance.new("ScreenGui")
hud.Name = "SquadHud"
hud.ResetOnSpawn = false
hud.IgnoreGuiInset = true
hud.DisplayOrder = 3
hud.Parent = player:WaitForChild("PlayerGui")

local list = Instance.new("Frame")
list.Name = "List"
list.Size = UDim2.fromOffset(230, 300)
list.Position = UDim2.new(0, 22, 0.36, 0)
list.BackgroundTransparency = 1
list.Parent = hud
local listScale = Instance.new("UIScale"); listScale.Parent = list
local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 6)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = list

local header = Instance.new("TextLabel")
header.LayoutOrder = 0
header.Size = UDim2.fromOffset(230, 18)
header.BackgroundTransparency = 1
header.FontFace = Font.new(OSWALD, Enum.FontWeight.Bold)
header.TextSize = 13
header.TextColor3 = RED
header.TextXAlignment = Enum.TextXAlignment.Left
header.Text = "S Q U A D"
header.Parent = list

local bonusBadge = Instance.new("Frame")
bonusBadge.Name = "SquadBonusBadge"
bonusBadge.LayoutOrder = 1
bonusBadge.Size = UDim2.fromOffset(230, 22)
bonusBadge.BackgroundColor3 = Color3.fromRGB(16, 16, 18)
bonusBadge.BackgroundTransparency = 0.25
bonusBadge.BorderSizePixel = 0
bonusBadge.Visible = false
bonusBadge.Parent = list
local bStroke = Instance.new("UIStroke")
bStroke.Color = Color3.fromRGB(225, 180, 70)
bStroke.Thickness = 1
bStroke.Transparency = 0.35
bStroke.Parent = bonusBadge
local bonusText = Instance.new("TextLabel")
bonusText.Size = UDim2.new(1, -12, 1, 0)
bonusText.Position = UDim2.fromOffset(8, 0)
bonusText.BackgroundTransparency = 1
bonusText.FontFace = Font.new(OSWALD, Enum.FontWeight.Bold)
bonusText.TextSize = 12
bonusText.TextColor3 = Color3.fromRGB(235, 195, 92)
bonusText.TextXAlignment = Enum.TextXAlignment.Left
bonusText.Text = "SQUAD BONUS  +15% YEN & XP"
bonusText.Parent = bonusBadge

local rows = {} -- player -> row

local function makeRow(p)
	local row = Instance.new("Frame")
	row.Size = UDim2.fromOffset(230, 34)
	row.BackgroundColor3 = Color3.fromRGB(10, 10, 10)
	row.BackgroundTransparency = 0.45
	row.BorderSizePixel = 0
	row.Parent = list
	local accent = Instance.new("Frame")
	accent.Size = UDim2.new(0, 3, 1, 0)
	accent.BorderSizePixel = 0
	accent.BackgroundColor3 = p == player and RED or BONE
	accent.Parent = row
	local name = Instance.new("TextLabel")
	name.Name = "PlayerName"
	name.Size = UDim2.fromOffset(150, 18)
	name.Position = UDim2.fromOffset(10, 2)
	name.BackgroundTransparency = 1
	name.FontFace = Font.new(OSWALD, Enum.FontWeight.Bold)
	name.TextSize = 14
	name.TextColor3 = BONE
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.TextTruncate = Enum.TextTruncate.AtEnd
	name.Text = p.DisplayName .. (p == player and "  (you)" or "")
	name.Parent = row
	local st = Instance.new("TextLabel")
	st.Name = "Status"
	st.Size = UDim2.fromOffset(70, 18)
	st.Position = UDim2.fromOffset(152, 2)
	st.BackgroundTransparency = 1
	st.FontFace = Font.new(OSWALD, Enum.FontWeight.Bold)
	st.TextSize = 12
	st.TextXAlignment = Enum.TextXAlignment.Right
	st.Parent = row
	local tr = Instance.new("Frame")
	tr.Size = UDim2.fromOffset(210, 4)
	tr.Position = UDim2.fromOffset(10, 24)
	tr.BackgroundColor3 = Color3.new(0, 0, 0)
	tr.BackgroundTransparency = 0.3
	tr.BorderSizePixel = 0
	tr.Parent = row
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(1, 1)
	fill.Parent = tr
	return { frame = row, status = st, fill = fill }
end

---------------------------------------------------------------------------
-- Update loop
---------------------------------------------------------------------------
Players.PlayerRemoving:Connect(function(p)
	dropTag(p)
	if rows[p] then rows[p].frame:Destroy(); rows[p] = nil end
end)

local accum = 0
RunService.Heartbeat:Connect(function(dt)
	accum += dt
	if accum < 0.15 then return end
	accum = 0

	listScale.Scale = math.clamp(camera.ViewportSize.Y / 1080, 0.6, 1.3)
	local all = Players:GetPlayers()
	list.Visible = #all >= 2 and not _G.MENU_OPEN and not _G.INVENTORY_OPEN
	local sqPct = math.clamp((#all - 1) * 15, 0, 45)
	bonusBadge.Visible = sqPct > 0
	if sqPct > 0 then
		bonusText.Text = ("SQUAD BONUS  +%d%% YEN & XP"):format(sqPct)
	end
	-- who gets a row: you, then the nearest (downed survivors count as nearer)
	local myRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local rank = {}
	for _, p in ipairs(all) do
		if p ~= player then
			local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			local d = (myRoot and r) and (r.Position - myRoot.Position).Magnitude or 1e6
			if p.Character and p.Character:GetAttribute("Downed") == true then d *= 0.25 end
			table.insert(rank, { p = p, d = d })
		end
	end
	table.sort(rank, function(a, b) return a.d < b.d end)
	local listed = { [player] = 2 }
	for i = 1, math.min(LIST_MAX, #rank) do listed[rank[i].p] = i + 2 end
	local flash = (os.clock() % 0.8) < 0.5

	for i, p in ipairs(all) do
		local status, frac, color = statusOf(p)

		-- squad list row
		local row = rows[p] or makeRow(p)
		rows[p] = row
		row.frame.Visible = listed[p] ~= nil
		row.frame.LayoutOrder = listed[p] or (i + LIST_MAX + 1)
		row.status.Text = status
		row.status.TextColor3 = color
		row.fill.Size = UDim2.fromScale(math.clamp(frac, 0, 1), 1)
		row.fill.BackgroundColor3 = healthColor(frac)

		-- overhead tag (other players only)
		if p ~= player then
			local head = p.Character and p.Character:FindFirstChild("Head")
			local t = tags[p]
			if t and t.head ~= head then dropTag(p); t = nil end
			if head and not t then t = makeTag(p, head); tags[p] = t end
			if t then
				t.gui.Enabled = status ~= "DEAD" and not _G.MENU_OPEN
				t.fill.Size = UDim2.fromScale(math.clamp(frac, 0, 1), 1)
				t.fill.BackgroundColor3 = healthColor(frac)
				if status == "DOWN" then
					t.state.Text = Keybinds.fmt("DOWN  \u{00B7}  REVIVE [E]")
					t.state.TextColor3 = RED
					t.state.TextTransparency = flash and 0 or 0.5
				else
					local cTitle = tostring(p:GetAttribute("Cosmetic_TitleLabel") or "")
					if cTitle ~= "" then
						t.state.Text = cTitle:upper()
						t.state.TextColor3 = p:GetAttribute("Cosmetic_TitleColor") or Color3.fromRGB(235, 195, 92)
						t.state.TextTransparency = 0.1
					else
						t.state.Text = ""
					end
				end
			end
		end
	end
end)

-- (titles 1) Dec 24 2026: titles in the chat
