--!nocheck
local Keybinds = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Keybinds")) -- Settings > CONTROLS
-- ProgressHud (client, both places) - Nov 23 2026; HUD layout Nov 28 2026. RE UI kit look (MenuKit
-- palette, Oswald, square PANEL boxes with a LINE stroke, key caps).
--   HUD (HudLayout): rank bar at the bottom-left under the controls; objective / field orders and
--   daily contracts in the right column (Roblox's chat owns the top-left)
--     * objective: shown for 8 s when it changes, kept up while it's urgent (extraction inbound,
--       downed) and for rookies; rookies in the ward see their FIELD ORDERS there instead
--     * contracts: full card in the Sanctuary; in the ward a one-line header that opens for a few
--       seconds when a contract moves (click it to pin it open)
--   own layer: raid clock (ward, under the noise meter), XP pop-ups, RANK UP and CONTRACT banners,
--   raid report (Sanctuary, once after each raid: LastRaid attribute -> ProgressAck "report")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local SoundService = game:GetService("SoundService")
local ProximityPromptService = game:GetService("ProximityPromptService")

local player = Players.LocalPlayer
local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local P = require(Modules:WaitForChild("Progression"))
local MK = require(Modules:WaitForChild("MenuKit"))
local H = require(Modules:WaitForChild("HudLayout"))
local KeyCapUI = require(Modules:WaitForChild("KeyCapUI"))
local IS_MATCH = require(Modules:WaitForChild("PlaceConfig")).isMatch()
local C = MK.C
local Remotes = HG:WaitForChild("Remotes")
local fx = Remotes:WaitForChild("ProgressFx", 60)
local ack = Remotes:WaitForChild("ProgressAck", 60)

local function font(w) return MK.oswald(w) end
local function tw(o, t, props, style) local x = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props) x:Play() return x end
local function snd(id, vol) pcall(function() local s = Instance.new("Sound") s.SoundId = id s.Volume = vol or 0.5 s.Parent = SoundService s:Play() s.Ended:Once(function() s:Destroy() end) end) end

-- own layer for the clock, pop-ups, banners and the report
local gui = Instance.new("ScreenGui")
gui.Name = "ProgressHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 60
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui:SetAttribute("MenuOverlay", true) -- the title menu leaves it alone; it hides its own parts
gui.Parent = player:WaitForChild("PlayerGui")
local root = Instance.new("Frame")
root.Size = UDim2.fromScale(1, 1)
root.BackgroundTransparency = 1
root.Parent = gui
local scale = Instance.new("UIScale")
scale.Parent = root
local function rescale()
	local s = math.clamp(workspace.CurrentCamera.ViewportSize.Y / 1080, 0.6, 1.3)
	scale.Scale = s
	root.Size = UDim2.fromScale(1 / s, 1 / s) -- UIScale shrinks the frame too: keep it full-screen
end
rescale()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)

local function panel(parent, size, pos, anchor)
	local f = Instance.new("Frame")
	f.Size, f.Position = size, pos
	f.AnchorPoint = anchor or Vector2.zero
	f.BackgroundColor3 = C.PANEL
	f.BackgroundTransparency = H.PANEL_T
	f.BorderSizePixel = 0
	local s = Instance.new("UIStroke")
	s.Color = C.LINE
	s.Transparency = H.STROKE_T
	s.Thickness = 1
	s.Parent = f
	f.Parent = parent
	return f
end
local function label(parent, text, size, pos, ts, color, w, align)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size, l.Position = size, pos
	l.Text = text
	l.TextSize = ts
	l.TextColor3 = color or C.BONE
	l.FontFace = font(w or Enum.FontWeight.Medium)
	l.TextXAlignment = align or Enum.TextXAlignment.Left
	l.TextYAlignment = Enum.TextYAlignment.Center
	l.Parent = parent
	return l
end
local function bar(parent, size, pos)
	local b = Instance.new("Frame")
	b.Size, b.Position = size, pos
	b.BackgroundColor3 = C.FAINT
	b.BorderSizePixel = 0
	b.Parent = parent
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(0, 1)
	f.BackgroundColor3 = C.AMBER
	f.BorderSizePixel = 0
	f.Parent = b
	return b, f
end

-- the small x in a card's top-right corner
local function closeButton(parent, onClick)
	local b = Instance.new("TextButton")
	b.Name = "Close"
	b.BackgroundTransparency = 1
	b.AutoButtonColor = false
	b.Text = "\u{00D7}"
	b.FontFace = font(Enum.FontWeight.Bold)
	b.TextSize = 16
	b.TextColor3 = C.DIM
	b.Size = UDim2.fromOffset(20, 20)
	b.AnchorPoint = Vector2.new(1, 0)
	b.Position = UDim2.new(1, 6, 0, -4)
	b.ZIndex = 3
	b.Parent = parent
	b.MouseEnter:Connect(function() b.TextColor3 = C.BONE end)
	b.MouseLeave:Connect(function() b.TextColor3 = C.DIM end)
	b.Activated:Connect(function()
		snd(MK.SND.click, 0.4)
		onClick()
	end)
	return b
end

local function hiddenNow() return H.hidden() end

local right = H.column("Right")
local bottomLeft = H.column("BottomLeft")

---------------------------------------------------------------------------- rank chip
local chip = H.card(bottomLeft, 2, 60, "RankChip")
local rankL = label(chip, "RANK 1", UDim2.new(1, 0, 0, 22), UDim2.fromOffset(0, 0), 20, C.BONE, Enum.FontWeight.Bold)
local titleL = label(chip, "NOOB", UDim2.new(1, 0, 0, 22), UDim2.fromOffset(0, 0), 14, C.AMBER, Enum.FontWeight.Medium, Enum.TextXAlignment.Right)
local _, xpFill = bar(chip, UDim2.new(1, 0, 0, 3), UDim2.fromOffset(0, 27))
local xpL = label(chip, "", UDim2.new(1, 0, 0, 10), UDim2.fromOffset(0, 32), 11, C.DIM, Enum.FontWeight.Regular, Enum.TextXAlignment.Right)
local function refreshRank()
	local lv = player:GetAttribute("Rank") or 1
	local into, need = player:GetAttribute("RankXP") or 0, player:GetAttribute("RankNeed") or P.need(lv)
	rankL.Text = H.track("RANK " .. lv)
	titleL.Text = H.track(player:GetAttribute("RankTitle") or P.title(lv))
	tw(xpFill, 0.4, { Size = UDim2.fromScale(math.clamp(into / math.max(1, need), 0, 1), 1) })
	xpL.Text = ("%d / %d XP"):format(into, need)
end
for _, a in ipairs({ "Rank", "RankXP", "RankNeed", "RankTitle" }) do player:GetAttributeChangedSignal(a):Connect(refreshRank) end
refreshRank()

---------------------------------------------------------------------------- objective / field orders
local objCard, objStroke = H.card(right, 3, nil, "Objective")
objCard.Visible = false
local objBody = Instance.new("Frame")
objBody.Name = "Body"
objBody.BackgroundTransparency = 1
objBody.Size = UDim2.new(1, 0, 0, 0)
objBody.AutomaticSize = Enum.AutomaticSize.Y
objBody.Parent = objCard
H.stack(objBody, 3)
local objKicker = H.kicker(objBody, "OBJECTIVE", 1)
local objTitle = H.text(objBody, "", { size = 19, font = H.oswald(Enum.FontWeight.Medium), order = 2, h = 24 })
local objSteps = {}
for i = 1, 4 do
	objSteps[i] = H.text(objBody, "", { size = 13, color = C.SOFT, order = 2 + i, wrap = true })
end
local ordersClosed = false
local objCloseBtn = closeButton(objCard, function() ordersClosed = true end)

local ORDERS = {
	{ "Search a container", function() return (player:GetAttribute("RaidSearches") or 0) >= 1 end },
	{ "Put down 5 anomalies", function() return (player:GetAttribute("RaidKills") or 0) >= 5 end },
	{ "Find a flare gun or a field radio", function() return player:GetAttribute("HasExitItem") == true end },
	{ "Extract at the EVAC LZ or the convoy", function() return player:GetAttribute("Mode") == "Extracted" end },
}

local OBJ_SHOW = 8
local lastObjKey, objShownAt = nil, 0
local function setSteps(list)
	for i, l in ipairs(objSteps) do
		local s = list[i]
		l.Visible = s ~= nil
		if s then
			l.Text = s.text
			l.TextColor3 = s.color or C.SOFT
			l.TextTransparency = s.dim and 0.35 or 0
		end
	end
end
local function renderObjective(deployed)
	local obj = _G.GetObjective and _G.GetObjective() or nil
	local rookie = H.isRookie()
	if IS_MATCH and deployed and rookie and not ordersClosed and not (obj and obj.urgent) then
		objKicker.Text = H.track("FIELD ORDERS  \u{00B7}  FIRST RAIDS")
		objKicker.TextColor3 = C.AMBER
		objStroke.Color = C.LINE
		local done, first, steps = 0, true, {}
		for i, o in ipairs(ORDERS) do
			local ok = o[2]()
			if ok then done += 1 end
			steps[i] = { text = (ok and "\u{2713}  " or (first and "\u{25B8}  " or "\u{00B7}  ")) .. o[1],
				color = ok and C.DIM or (first and C.BONE or C.SOFT) }
			if not ok then first = false end
		end
		objTitle.Text = ("Survive your first night  (%d/%d)"):format(done, #ORDERS)
		setSteps(steps)
		objCloseBtn.Visible = true
		objCard.Visible = true
		return
	end
	objCloseBtn.Visible = false
	-- Campaign servers: CampaignHud's card carries the objective
	if IS_MATCH and workspace:GetAttribute("MatchMode") == "Campaign" then obj = nil end
	if not obj then objCard.Visible = false; lastObjKey = nil; return end
	if obj.key ~= lastObjKey then
		lastObjKey = obj.key
		objShownAt = os.clock()
		objKicker.Text = H.track(obj.urgent and "OBJECTIVE UPDATED" or "NEW OBJECTIVE")
		-- a short flash of the outline when it changes
		objStroke.Transparency = 0
		tw(objStroke, 1.2, { Transparency = H.STROKE_T })
	end
	objKicker.TextColor3 = obj.urgent and C.RED or C.AMBER
	objStroke.Color = obj.urgent and C.RED or C.LINE
	objTitle.Text = obj.title
	local steps = {}
	for i, s in ipairs(obj.steps or {}) do steps[i] = { text = "\u{2514}  " .. s.text, dim = s.optional } end
	setSteps(steps)
	objCard.Visible = obj.urgent == true or rookie or (os.clock() - objShownAt) < OBJ_SHOW
end

---------------------------------------------------------------------------- contracts
local cCard = H.card(right, 4, nil, "Contracts")
local cBody = Instance.new("Frame")
cBody.Name = "Body"
cBody.BackgroundTransparency = 1
cBody.Size = UDim2.new(1, 0, 0, 0)
cBody.AutomaticSize = Enum.AutomaticSize.Y
cBody.Parent = cCard
H.stack(cBody, 4)
local cHead = Instance.new("TextButton")
cHead.Name = "Header"
cHead.BackgroundTransparency = 1
cHead.AutoButtonColor = false
cHead.Text = ""
cHead.Size = UDim2.new(1, 0, 0, 18)
cHead.LayoutOrder = 1
cHead.Parent = cBody
local cKick = H.kicker(cHead, "CONTRACTS  \u{00B7}  DAILY", 0)
cKick.Size = UDim2.new(1, -60, 1, 0)
local cCount = label(cHead, "", UDim2.fromOffset(60, 18), UDim2.new(1, -18, 0, 0), 14, C.SOFT, Enum.FontWeight.Medium, Enum.TextXAlignment.Right)
cCount.AnchorPoint = Vector2.new(1, 0)
local contractsClosed = false
closeButton(cCard, function() contractsClosed = true end)
local rows = {}
for i = 1, 3 do
	local r = {}
	r.frame = Instance.new("Frame")
	r.frame.BackgroundTransparency = 1
	r.frame.Size = UDim2.new(1, 0, 0, 24)
	r.frame.LayoutOrder = 1 + i
	r.frame.Parent = cBody
	r.text = H.text(r.frame, "", { size = 13 })
	r.text.Size = UDim2.new(1, -56, 0, 18)
	r.n = label(r.frame, "", UDim2.fromOffset(54, 18), UDim2.new(1, -54, 0, 0), 13, C.SOFT, Enum.FontWeight.Medium, Enum.TextXAlignment.Right)
	r.back, r.fill = bar(r.frame, UDim2.new(1, 0, 0, 2), UDim2.fromOffset(0, 20))
	rows[i] = r
end
local pinned = false        -- the player clicked the header in the ward
local lastContractMove = -100
cHead.Activated:Connect(function()
	snd(MK.SND.click, 0.35)
	pinned = not pinned
end)
local firstContracts = true
local function refreshContracts()
	local list = P.decode(player:GetAttribute("Contracts"))
	local done = 0
	for i, r in ipairs(rows) do
		local c = list[i]
		r.has = c ~= nil
		r.frame.Visible = r.has
		if c then
			if c.done then done += 1 end
			local text, goal = P.describe(c)
			r.text.Text = (c.done and "\u{2713}  " or "") .. text
			r.text.TextColor3 = c.done and C.DIM or C.BONE
			r.n.Text = c.done and "DONE" or ("%d/%d"):format(c.n, goal)
			r.n.TextColor3 = c.done and C.GREEN or C.SOFT
			tw(r.fill, 0.3, { Size = UDim2.fromScale(math.clamp(c.n / goal, 0, 1), 1) })
			r.fill.BackgroundColor3 = c.done and C.GREEN or C.AMBER
		end
	end
	cCount.Text = #list > 0 and ("%d/%d"):format(done, #list) or ""
	if not firstContracts then lastContractMove = os.clock() end
	firstContracts = false
end
player:GetAttributeChangedSignal("Contracts"):Connect(refreshContracts)
refreshContracts()

local function contractsTick()
	local list = P.decode(player:GetAttribute("Contracts"))
	cCard.Visible = #list > 0 and not contractsClosed
	if not cCard.Visible then return end
	-- the ward keeps it to the header unless something just moved (or it's pinned open)
	local open = (not IS_MATCH) or pinned or (os.clock() - lastContractMove) < 6
	for _, r in ipairs(rows) do
		r.frame.Visible = open and r.has == true
	end
end

---------------------------------------------------------------------------- raid clock (ward)
local clock = label(root, "", UDim2.fromOffset(260, 22), UDim2.new(0.5, -130, 0, 104), 17, C.SOFT, Enum.FontWeight.Medium, Enum.TextXAlignment.Center)
clock.Visible = false

local function mmss(s) s = math.max(0, math.floor(s)) return ("%d:%02d"):format(s // 60, s % 60) end
local acc = 0
RunService.Heartbeat:Connect(function(dt)
	local hide = hiddenNow()
	local deployed = false
	local ends = player:GetAttribute("RaidEndsAt")
	if IS_MATCH then
		deployed = player:GetAttribute("InGame") == true and type(ends) == "number"
		clock.Visible = deployed and not hide
		if clock.Visible then
			local leftT = ends - workspace:GetServerTimeNow()
			if leftT > 0 then
				clock.Text = H.track("RAID  " .. mmss(leftT))
				clock.TextColor3 = leftT < 300 and C.AMBER or C.SOFT
				clock.TextTransparency = 0
			else
				clock.Text = H.track("PURGE  \u{00B7}  GET OUT")
				clock.TextColor3 = C.RED
				clock.TextTransparency = (math.sin(os.clock() * 6) + 1) * 0.25
			end
		end
	end
	-- the cards don't need 60 updates a second
	acc += dt
	if acc < 0.25 then return end
	acc = 0
	if hide then return end
	renderObjective(deployed)
	contractsTick()
end)

---------------------------------------------------------------------------- pop-ups and banners
local popY = 0
local function xpPop(amount, reason)
	local l = label(root, ("+%d XP   %s"):format(amount, reason or ""), UDim2.fromOffset(320, 22), UDim2.new(0.58, 0, 0.56, -popY), 17, C.AMBER, Enum.FontWeight.Bold)
	l.TextStrokeTransparency = 0.6
	l.TextTransparency = 1
	popY = (popY + 24) % 120
	tw(l, 0.15, { TextTransparency = 0 })
	task.delay(1.1, function()
		tw(l, 0.6, { TextTransparency = 1, TextStrokeTransparency = 1, Position = l.Position - UDim2.fromOffset(0, 26) })
		task.delay(0.7, function() l:Destroy() end)
	end)
end

local bannerBusy = 0
local function banner(kicker, big, line, color)
	-- queue behind the previous banner and behind the location card (LobbyController)
	local wait = math.max(0, bannerBusy - os.clock(), (_G.LOCATION_CARD_UNTIL or 0) - os.clock())
	bannerBusy = os.clock() + wait + 3.4
	task.delay(wait, function()
		local f = panel(root, UDim2.fromOffset(560, 116), UDim2.new(0.5, 0, 0.24, 0), Vector2.new(0.5, 0))
		f.BackgroundTransparency = 1
		local stroke = f:FindFirstChildOfClass("UIStroke")
		stroke.Transparency = 1
		local k = label(f, kicker, UDim2.new(1, 0, 0, 22), UDim2.fromOffset(0, 10), 17, color or C.AMBER, Enum.FontWeight.Bold, Enum.TextXAlignment.Center)
		local b = label(f, big, UDim2.new(1, 0, 0, 46), UDim2.fromOffset(0, 32), 40, C.BONE, Enum.FontWeight.Bold, Enum.TextXAlignment.Center)
		local rule = Instance.new("Frame")
		rule.BackgroundColor3 = color or C.AMBER
		rule.BorderSizePixel = 0
		rule.AnchorPoint = Vector2.new(0.5, 0)
		rule.Position = UDim2.new(0.5, 0, 0, 80)
		rule.Size = UDim2.fromOffset(0, 2)
		rule.Parent = f
		local s = label(f, line or "", UDim2.new(1, -20, 0, 22), UDim2.fromOffset(10, 86), 16, C.SOFT, Enum.FontWeight.Medium, Enum.TextXAlignment.Center)
		for _, x in ipairs({ k, b, s }) do x.TextTransparency = 1 end
		tw(f, 0.3, { BackgroundTransparency = 0.15 })
		tw(stroke, 0.3, { Transparency = 0.45 })
		tw(rule, 0.6, { Size = UDim2.fromOffset(300, 2) }, Enum.EasingStyle.Quart)
		for _, x in ipairs({ k, b, s }) do tw(x, 0.35, { TextTransparency = 0 }) end
		task.delay(2.8, function()
			tw(f, 0.5, { BackgroundTransparency = 1 })
			tw(stroke, 0.5, { Transparency = 1 })
			tw(rule, 0.4, { BackgroundTransparency = 1 })
			for _, x in ipairs({ k, b, s }) do tw(x, 0.45, { TextTransparency = 1 }) end
			task.delay(0.6, function() f:Destroy() end)
		end)
	end)
end

if fx then
	fx.OnClientEvent:Connect(function(d)
		if type(d) ~= "table" then return end
		if d.kind == "xp" then
			xpPop(d.amount or 0, d.reason)
		elseif d.kind == "rankup" then
			snd(MK.SND.craft or MK.SND.click, 0.7)
			banner("RANK UP", ("RANK %d  ·  %s"):format(d.level or 0, d.title or ""), (d.reward and (d.reward .. "   ·   ") or "") .. "¥" .. tostring(d.yen or 0))
		elseif d.kind == "contract" then
			snd(MK.SND.click, 0.6)
			banner("CONTRACT COMPLETE", d.text or "", ("+%d XP   ·   ¥%d"):format(d.xp or 0, d.yen or 0), C.GREEN)
		elseif d.kind == "issue" then
			task.spawn(function()
				-- the arrival card usually lands just after the kit: let it go first
				local t0 = os.clock()
				while os.clock() - t0 < 3 and (_G.LOCATION_CARD_UNTIL or 0) < t0 do task.wait(0.1) end
				banner("FIELD ISSUE", "JGSDF KIT", d.text or "", C.CYAN)
			end)
		end
	end)
end

---------------------------------------------------------------------------- raid report (Sanctuary)
local function report(json)
	local ok, r = pcall(function() return HttpService:JSONDecode(json) end)
	if not ok or type(r) ~= "table" then return end
	while hiddenNow() and _G.MENU_OPEN == true do task.wait(0.5) end
	task.wait(1.2)
	ProximityPromptService.Enabled = false
	local backdrop = Instance.new("Frame")
	backdrop.Name = "RaidReportBackdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	backdrop.BackgroundTransparency = 0.45
	backdrop.BorderSizePixel = 0
	backdrop.ZIndex = 4
	backdrop.Parent = root
	local f = panel(root, UDim2.fromOffset(520, 340), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	f.BackgroundTransparency = 0.06
	f.ZIndex = 5
	local how = r.how == "extracted" and "EXTRACTED" or (r.how == "died" and "KILLED IN ACTION" or "LEFT THE WARD")
	label(f, "RAID REPORT", UDim2.new(1, -40, 0, 24), UDim2.fromOffset(20, 14), 16, C.AMBER, Enum.FontWeight.Bold)
	label(f, how, UDim2.new(1, -40, 0, 44), UDim2.fromOffset(20, 38), 36, r.how == "extracted" and C.BONE or C.RED, Enum.FontWeight.Bold)
	local lines = {
		{ "Time in the ward", (r.minutes or 0) .. " min" }, { "Anomalies put down", tostring(r.kills or 0) },
		{ "Headshot kills", tostring(r.heads or 0) }, { "Containers searched", tostring(r.searches or 0) },
		{ "Buildings brought down", tostring(r.collapses or 0) }, { "XP earned", "+" .. tostring(r.xp or 0) },
	}
	for i, l in ipairs(lines) do
		label(f, l[1], UDim2.new(0.6, 0, 0, 22), UDim2.fromOffset(20, 88 + (i - 1) * 26), 16, C.SOFT)
		label(f, l[2], UDim2.new(0.4, -40, 0, 22), UDim2.new(0.6, 20, 0, 88 + (i - 1) * 26), 16, i == #lines and C.AMBER or C.BONE, Enum.FontWeight.Bold, Enum.TextXAlignment.Right)
	end
	local up = (r.lvl1 or 1) > (r.lvl0 or 1)
	label(f, up and ("RANK %d → %d  ·  %s"):format(r.lvl0 or 1, r.lvl1 or 1, r.title or "") or ("RANK %d  ·  %s"):format(r.lvl1 or 1, r.title or ""), UDim2.new(1, -40, 0, 22), UDim2.fromOffset(20, 252), 17, up and C.AMBER or C.BONE, Enum.FontWeight.Bold)
	local _, fill = bar(f, UDim2.new(1, -40, 0, 4), UDim2.fromOffset(20, 278))
	tw(fill, 1.2, { Size = UDim2.fromScale(math.clamp((r.rankXP or 0) / math.max(1, r.rankNeed or 1), 0, 1), 1) }, Enum.EasingStyle.Quart)
	local hint = KeyCapUI.hint(f, Keybinds.keyName("Interact"), "Continue", 20)
	hint.AnchorPoint = Vector2.new(1, 0)
	hint.Position = UDim2.new(1, -20, 0, 302)
	hint.ZIndex = 6
	local btn = Instance.new("TextButton")
	btn.BackgroundTransparency = 1
	btn.Text = ""
	btn.Size = UDim2.fromScale(1, 1)
	btn.ZIndex = 10
	btn.Parent = f
	local closed = false
	local conn
	local function close()
		if closed then return end
		closed = true
		if conn then conn:Disconnect() end
		if ack then ack:FireServer("report") end
		snd(MK.SND.click, 0.5)
		backdrop:Destroy()
		f:Destroy()
		task.defer(function()
			if not (_G.IsLobbyHubOpen and _G.IsLobbyHubOpen()) then
				ProximityPromptService.Enabled = true
			end
		end)
	end
	btn.Activated:Connect(close)
	conn = UIS.InputBegan:Connect(function(i, gp) if Keybinds.is(i, "Interact") or i.KeyCode == Enum.KeyCode.Return or i.KeyCode == Enum.KeyCode.ButtonA then close() end end)
	task.delay(20, close)
end
if not IS_MATCH then
	local function check()
		local j = player:GetAttribute("LastRaid")
		if type(j) == "string" and #j > 2 then task.spawn(report, j) end
	end
	player:GetAttributeChangedSignal("LastRaid"):Connect(check)
	check()
end
