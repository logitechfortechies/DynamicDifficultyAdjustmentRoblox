--!nocheck
-- RecordsService (server, both places) - Nov 27 2026
-- The Ward Records wall (global leaderboards) and the Live Ward Feed (a cross-server ticker).
--   Records: every server writes each player's Survivor XP, extractions and kills to three
--     OrderedDataStores (RoleData.RECORDS) when they change (at most every 3 minutes, and on
--     leaving). The Sanctuary reads the top 10 of each every 2 minutes and draws them on
--     Workspace.Lobby.Plaza.RecordsWall.Panel_<key> (SurfaceGui built here).
--   Feed: the ward publishes extractions, deaths, rank-ups, gunship sorties and ward events on
--     MessagingService topic RoleData.FEED_TOPIC (batched every 4 s). The Sanctuary subscribes and
--     draws the last 9 on Workspace.Lobby.Plaza.FeedScreen.Screen. Clients get the same list in
--     ReplicatedStorage.HorrorGame.WardFeed (StringValue, JSON) for the HUD ticker.

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local MessagingService = game:GetService("MessagingService")
local HttpService = game:GetService("HttpService")
local SS = game:GetService("ServerStorage")

local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local PlaceConfig = require(Modules:WaitForChild("PlaceConfig"))
local R = require(Modules:WaitForChild("RoleData"))
local P = require(Modules:WaitForChild("Progression"))
local IS_MATCH = PlaceConfig.isMatch()

local function profile(p) return _G.TLN_GetProfile and _G.TLN_GetProfile(p) end

---------------------------------------------------------------------------- records: writing
local stores = {}
for _, b in ipairs(R.RECORDS) do
	local ok, s = pcall(function() return DataStoreService:GetOrderedDataStore(b.store) end)
	if ok then stores[b.key] = s end
end
local function valuesOf(p)
	local prof = profile(p)
	if not prof then return nil end
	return {
		XP = math.floor(prof.prog and prof.prog.xp or 0),
		Extracts = math.floor(prof.stats and prof.stats.Extracts or 0),
		Kills = math.floor(prof.stats and prof.stats.Kills or 0),
	}
end
local written = {} -- player -> { key -> value }
local function writeRecords(p)
	if p.UserId <= 0 then return end
	local v = valuesOf(p)
	if not v then return end
	written[p] = written[p] or {}
	for key, value in pairs(v) do
		if value > 0 and written[p][key] ~= value and stores[key] then
			local ok = pcall(function() stores[key]:SetAsync("u_" .. p.UserId, value) end)
			if ok then written[p][key] = value end
		end
	end
end
task.spawn(function()
	while true do
		task.wait(180)
		for _, p in ipairs(Players:GetPlayers()) do task.spawn(writeRecords, p) task.wait(0.5) end
	end
end)
Players.PlayerRemoving:Connect(function(p)
	writeRecords(p)
	written[p] = nil
end)
Players.PlayerAdded:Connect(function(p)
	task.delay(40, function() if p.Parent then writeRecords(p) end end)
end)

---------------------------------------------------------------------------- feed: publishing
local outbox = {}
local function feed(kind, text)
	table.insert(outbox, { k = kind, x = string.sub(text, 1, 90), t = os.time() })
end
_G.TLN_WardFeed = feed

local DISTRICTS = {
	{ "the castle", -200, 200, -420, -205 }, { "the hospital", -60, 60, -205, -104 }, { "the north lane", -260, 270, -204, -72 },
	{ "the army gate", -260, -190, -72, 72 }, { "the harbour", 190, 270, -160, 160 }, { "the crossing", -60, 60, -72, 72 }, { "Hoshizora Street", -190, 190, -72, 72 },
	{ "the underpass", -50, 50, 72, 215 }, { "the school", -190, -90, 100, 160 }, { "the south lane", -260, 270, 72, 190 },
}
local function district(pos)
	if typeof(pos) ~= "Vector3" then return "the ward" end
	if pos.Y < -55 then return "the well" elseif pos.Y < -30 then return "Site 7" elseif pos.Y < -10 then return "the tunnels" end -- (town 1)
	for _, d in ipairs(DISTRICTS) do
		if pos.X >= d[2] and pos.X <= d[3] and pos.Z >= d[4] and pos.Z <= d[5] then return d[1] end
	end
	return "the ward"
end

if IS_MATCH then
	local hooks = SS:WaitForChild("GameHooks")
	local function watch(p)
		local lastRank = p:GetAttribute("Rank")
		p:GetAttributeChangedSignal("Rank"):Connect(function()
			local r = p:GetAttribute("Rank")
			if lastRank and r and r > lastRank then
				feed("rank", ("%s reached Rank %d · %s"):format(p.DisplayName, r, P.title(r)))
			end
			lastRank = r
		end)
		p:GetAttributeChangedSignal("IsDead"):Connect(function()
			if p:GetAttribute("IsDead") == true then
				local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				feed("death", ("%s was lost in %s"):format(p.DisplayName, district(r and r.Position)))
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in ipairs(Players:GetPlayers()) do watch(p) end
	local ex = hooks:WaitForChild("PlayerExtracted", 30)
	if ex then
		ex.Event:Connect(function(p)
			if typeof(p) ~= "Instance" then return end
			local kills = p:GetAttribute("RaidKills") or 0
			local t0 = p:GetAttribute("RaidStart")
			local mins = t0 and math.floor((workspace:GetServerTimeNow() - t0) / 60) or 0
			feed("extract", ("%s extracted · %d kills · %d min"):format(p.DisplayName, kills, mins))
		end)
	end
	workspace:GetAttributeChangedSignal("GunshipBusy"):Connect(function()
		if workspace:GetAttribute("GunshipBusy") then
			local aim = workspace:GetAttribute("GunshipAim") or workspace:GetAttribute("GunshipHold")
			feed("gunship", ("RAIJIN 1-1 strike over %s"):format(district(typeof(aim) == "Vector3" and aim or nil)))
		end
	end)
	local NAMES = { Blackout = "BLACKOUT", FogSurge = "FOG SURGE", SupplyDrop = "SUPPLY DROP", Bounty = "BOUNTY" }
	workspace:GetAttributeChangedSignal("WardEvent"):Connect(function()
		local e = workspace:GetAttribute("WardEvent")
		if type(e) == "string" and e ~= "" then
			feed("event", ("%s reported in the ward"):format(NAMES[e] or string.upper(e)))
		end
	end)
end

---------------------------------------------------------------------------- feed: the Sanctuary's list
local FEED = {} -- newest first: { k, x, t }
local feedValue = HG:FindFirstChild("WardFeed") or Instance.new("StringValue")
feedValue.Name = "WardFeed"
feedValue.Parent = HG

local C = {
	BONE = Color3.fromRGB(232, 224, 210), SOFT = Color3.fromRGB(180, 176, 168), DIM = Color3.fromRGB(116, 118, 122),
	FAINT = Color3.fromRGB(62, 64, 68), LINE = Color3.fromRGB(150, 154, 158), INK = Color3.fromRGB(7, 8, 10),
	AMBER = Color3.fromRGB(255, 196, 70), RED = Color3.fromRGB(226, 64, 52), GREEN = Color3.fromRGB(120, 200, 140),
	CYAN = Color3.fromRGB(110, 190, 220),
}
local KIND = {
	extract = { "EXTRACT", C.GREEN }, death = { "KIA", C.RED }, rank = { "RANK UP", C.AMBER },
	gunship = { "GUNSHIP", C.CYAN }, event = { "WARD", C.SOFT }, radio = { "RADIO", C.DIM },
}
local OSWALD = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
local OSWALD_M = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Medium)
local GOTHAM = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Medium)
local GOTHAM_B = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold)

local function text(parent, t, font, size, color, props)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = t
	l.FontFace = font
	l.TextSize = size
	l.TextColor3 = color
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextTruncate = Enum.TextTruncate.AtEnd
	for k, v in pairs(props or {}) do l[k] = v end
	l.Parent = parent
	return l
end
local function frame(parent, props)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	for k, v in pairs(props or {}) do f[k] = v end
	f.Parent = parent
	return f
end

-- a screen face: SurfaceGui 1000 px wide on the part's front, the kit's ink panel + hairline
local function screen(part, ppx)
	local g = part:FindFirstChild("Screen")
	if g then g:Destroy() end
	g = Instance.new("SurfaceGui")
	g.Name = "Screen"
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = ppx or 50
	g.LightInfluence = 0
	g.Brightness = 1.15
	g.ClipsDescendants = true
	g.Parent = part
	local bg = frame(g, { Name = "BG", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.INK, BackgroundTransparency = 0.04 })
	local st = Instance.new("UIStroke")
	st.Color = C.LINE
	st.Transparency = 0.55
	st.Thickness = 3
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = bg
	return g, bg
end

local function ago(t)
	local d = math.max(0, os.time() - (t or os.time()))
	if d < 60 then return "NOW" end
	if d < 3600 then return math.floor(d / 60) .. "M" end
	return math.floor(d / 3600) .. "H"
end

local feedRows
local function drawFeed()
	feedValue.Value = HttpService:JSONEncode(FEED)
	if not feedRows then return end
	for i, row in ipairs(feedRows) do
		local e = FEED[i]
		row.Visible = e ~= nil
		if e then
			local k = KIND[e.k] or KIND.radio
			row.Tag.Text = k[1]
			row.Tag.TextColor3 = k[2]
			row.Tag.Bar.BackgroundColor3 = k[2]
			row.Msg.Text = e.x
			row.Ago.Text = ago(e.t)
		end
	end
end

local function buildFeedScreen()
	local plaza = workspace:FindFirstChild("Lobby") and workspace.Lobby:FindFirstChild("Plaza")
	local fs = plaza and plaza:FindFirstChild("FeedScreen")
	local part = fs and fs:FindFirstChild("Screen")
	if not part then return end
	local g, bg = screen(part, 42)
	local W = part.Size.X * 42
	local H = part.Size.Y * 42
	text(bg, "LIVE WARD FEED", OSWALD, 64, C.BONE, { Position = UDim2.fromOffset(40, 22), Size = UDim2.fromOffset(W - 300, 70) })
	text(bg, "夜見川区  ·  SDF 通信網  ·  ALL SERVERS", GOTHAM, 24, C.DIM, { Position = UDim2.fromOffset(42, 92), Size = UDim2.fromOffset(W - 300, 30) })
	local live = text(bg, "● LIVE", OSWALD, 40, C.RED, { Name = "Live", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -40, 0, 34), Size = UDim2.fromOffset(200, 50), TextXAlignment = Enum.TextXAlignment.Right })
	frame(bg, { Size = UDim2.new(1, -80, 0, 3), Position = UDim2.fromOffset(40, 134), BackgroundColor3 = C.AMBER })
	feedRows = {}
	local top, rowH = 152, math.floor((H - 172) / 9)
	for i = 1, 9 do
		local row = frame(bg, { Name = "Row" .. i, BackgroundTransparency = i % 2 == 0 and 1 or 0.9, BackgroundColor3 = C.FAINT, Position = UDim2.fromOffset(40, top + (i - 1) * rowH), Size = UDim2.new(1, -80, 0, rowH - 6) })
		local tag = text(row, "", OSWALD, math.floor(rowH * 0.42), C.AMBER, { Name = "Tag", Position = UDim2.fromOffset(26, 0), Size = UDim2.new(0, 190, 1, 0) })
		frame(tag, { Name = "Bar", Size = UDim2.new(0, 6, 0.62, 0), Position = UDim2.new(0, -20, 0.19, 0), BackgroundColor3 = C.AMBER })
		text(row, "", GOTHAM_B, math.floor(rowH * 0.4), C.BONE, { Name = "Msg", Position = UDim2.fromOffset(230, 0), Size = UDim2.new(1, -370, 1, 0) })
		text(row, "", OSWALD_M, math.floor(rowH * 0.4), C.DIM, { Name = "Ago", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 0), Size = UDim2.new(0, 120, 1, 0), TextXAlignment = Enum.TextXAlignment.Right })
		feedRows[i] = row
	end
	task.spawn(function()
		while live.Parent do
			live.TextTransparency = live.TextTransparency < 0.5 and 0.85 or 0
			task.wait(0.8)
		end
	end)
	drawFeed()
end

local function receive(list)
	for _, e in ipairs(type(list) == "table" and list or {}) do
		if type(e) == "table" and type(e.k) == "string" and type(e.x) == "string" then
			table.insert(FEED, 1, { k = string.sub(e.k, 1, 12), x = string.sub(e.x, 1, 90), t = tonumber(e.t) or os.time() })
		end
	end
	while #FEED > 12 do table.remove(FEED) end
	drawFeed()
end

-- flush the outbox: one message per 4 s at most
task.spawn(function()
	while true do
		task.wait(4)
		if #outbox > 0 then
			local batch = {}
			for i = 1, math.min(8, #outbox) do batch[i] = table.remove(outbox, 1) end
			local ok, err = pcall(function() MessagingService:PublishAsync(R.FEED_TOPIC, { v = 1, e = batch }) end)
			if not ok then
				warn("[RecordsService] feed publish failed: " .. tostring(err))
				if not IS_MATCH then receive(batch) end -- at least show it here
			end
		end
	end
end)

if IS_MATCH then
	print("[RecordsService] Active (ward) - records, feed publisher")
	return
end

---------------------------------------------------------------------------- the Sanctuary: subscribe, read, draw
local okSub, subErr = pcall(function()
	MessagingService:SubscribeAsync(R.FEED_TOPIC, function(msg)
		local d = msg and msg.Data
		if type(d) == "table" then receive(d.e) end
	end)
end)
if not okSub then warn("[RecordsService] feed subscribe failed: " .. tostring(subErr)) end
if #FEED == 0 then
	receive({ { k = "radio", x = "SDF net open. Listening on the ward frequency...", t = os.time() } })
end

-- rank-ups in the Sanctuary go out too (contracts and rations can level you here)
local function watchLobby(p)
	local lastRank = p:GetAttribute("Rank")
	p:GetAttributeChangedSignal("Rank"):Connect(function()
		local r = p:GetAttribute("Rank")
		if lastRank and r and r > lastRank then feed("rank", ("%s reached Rank %d · %s"):format(p.DisplayName, r, P.title(r))) end
		lastRank = r
	end)
end
Players.PlayerAdded:Connect(watchLobby)
for _, p in ipairs(Players:GetPlayers()) do watchLobby(p) end

local names = {}
local function nameOf(uid)
	if names[uid] then return names[uid] end
	local pl = Players:GetPlayerByUserId(uid)
	if pl then names[uid] = pl.DisplayName return names[uid] end
	local ok, n = pcall(function() return Players:GetNameFromUserIdAsync(uid) end)
	names[uid] = ok and n or ("Survivor " .. uid)
	return names[uid]
end

local boards = {} -- key -> rows
local function buildBoards()
	local plaza = workspace:FindFirstChild("Lobby") and workspace.Lobby:FindFirstChild("Plaza")
	local wall = plaza and plaza:FindFirstChild("RecordsWall")
	if not wall then return end
	for _, b in ipairs(R.RECORDS) do
		local part = wall:FindFirstChild("Panel_" .. b.key)
		if part then
			local g, bg = screen(part, 50)
			local W, H = part.Size.X * 50, part.Size.Y * 50
			text(bg, b.title, OSWALD, 64, C.BONE, { Position = UDim2.fromOffset(36, 20), Size = UDim2.fromOffset(W - 200, 72) })
			text(bg, b.jp, GOTHAM_B, 34, C.AMBER, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -36, 0, 34), Size = UDim2.fromOffset(160, 44), TextXAlignment = Enum.TextXAlignment.Right })
			frame(bg, { Size = UDim2.new(1, -72, 0, 3), Position = UDim2.fromOffset(36, 100), BackgroundColor3 = C.AMBER })
			local rows = {}
			local top, rowH = 118, math.floor((H - 150) / 10)
			for i = 1, 10 do
				local row = frame(bg, { Name = "Row" .. i, BackgroundTransparency = i % 2 == 0 and 1 or 0.92, BackgroundColor3 = C.FAINT, Position = UDim2.fromOffset(36, top + (i - 1) * rowH), Size = UDim2.new(1, -72, 0, rowH - 4) })
				text(row, tostring(i), OSWALD, math.floor(rowH * 0.6), i <= 3 and C.AMBER or C.DIM, { Name = "Pos", Position = UDim2.fromOffset(14, 0), Size = UDim2.new(0, 64, 1, 0) })
				text(row, "—", GOTHAM_B, math.floor(rowH * 0.42), C.BONE, { Name = "Who", Position = UDim2.fromOffset(84, 0), Size = UDim2.new(1, -400, 1, 0) })
				text(row, "", OSWALD_M, math.floor(rowH * 0.5), C.SOFT, { Name = "Val", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 0), Size = UDim2.new(0, 300, 1, 0), TextXAlignment = Enum.TextXAlignment.Right })
				rows[i] = row
			end
			text(bg, "ALL SERVERS  ·  UPDATED EVERY 2 MIN", GOTHAM, 20, C.DIM, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 38, 1, -10), Size = UDim2.fromOffset(W - 80, 24) })
			boards[b.key] = rows
		end
	end
end

local function fmt(n)
	local s = tostring(math.floor(n))
	return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

local function refreshBoards()
	for _, b in ipairs(R.RECORDS) do
		local rows, store = boards[b.key], stores[b.key]
		if rows and store then
			local ok, page = pcall(function() return store:GetSortedAsync(false, 10):GetCurrentPage() end)
			if ok and page then
				for i = 1, 10 do
					local e = page[i]
					local uid = e and tonumber(string.match(e.key, "^u_(%d+)$"))
					if uid then
						rows[i].Who.Text = nameOf(uid)
						if b.key == "XP" then
							local lv = P.levelOf(e.value)
							rows[i].Val.Text = ("RANK %d · %s XP"):format(lv, fmt(e.value))
						else
							rows[i].Val.Text = fmt(e.value)
						end
					else
						rows[i].Who.Text = "—"
						rows[i].Val.Text = ""
					end
				end
			end
		end
		task.wait(1)
	end
end

task.spawn(function()
	task.wait(3)
	buildBoards()
	buildFeedScreen()
	while true do
		pcall(refreshBoards)
		for _ = 1, 8 do
			task.wait(15)
			drawFeed() -- the "ago" column
		end
	end
end)

print("[RecordsService] Active (lobby) - records wall, live ward feed")
