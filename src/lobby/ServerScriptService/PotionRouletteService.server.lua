-- PotionRouletteService (ServerScriptService)
-- Lobby-only server-authoritative Shrine Keeper Potion Roulette ("Kegare Cup").
-- Hidden glass potencies never leave the server until revealed or drunk.
-- Victory grants a genuine Reliquary Gacha roll via LootboxService (_G.TLN_RollReliquaryReward) + Yen & XP.

local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local DataStoreService = game:GetService("DataStoreService")
local TextChatService = game:GetService("TextChatService")
local RunService = game:GetService("RunService")

local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local PlaceConfig = require(Modules:WaitForChild("PlaceConfig"))
if not PlaceConfig.isLobby() then return end

local Data = require(Modules:WaitForChild("PotionRouletteData"))
local LootboxCatalog = require(Modules:WaitForChild("LootboxCatalog"))
local Remotes = HG:WaitForChild("Remotes")

local function ensureRemote(name, className)
	local r = Remotes:FindFirstChild(name)
	if not r then
		r = Instance.new(className)
		r.Name = name
		r.Parent = Remotes
	end
	return r
end

local event = ensureRemote("PotionRouletteEvent", "RemoteEvent")
local infoFn = ensureRemote("PotionRouletteInfo", "RemoteFunction")
local gameHint = Remotes:FindFirstChild("GameHint")

local rng = Random.new()

---------------------------------------------------------------------------
-- Swappable Shrine Keeper rig sync (supports Keeper_R15, custom UGC model, or live UserId)
---------------------------------------------------------------------------
local function syncSwappableKeeperTemplate()
	local assets = HG:FindFirstChild("PotionRouletteAssets")
	if not assets then return end
	local lobby = workspace:FindFirstChild("Lobby")
	local pubTable = lobby and lobby:FindFirstChild("PotionRouletteTable")
	if not pubTable then return end

	local uid = tonumber(pubTable:GetAttribute("KeeperUserId")) or 0
	local tplName = tostring(pubTable:GetAttribute("KeeperTemplateName") or "Keeper_R15")
	local wantR6 = tostring(pubTable:GetAttribute("KeeperRig") or ""):upper() == "R6"
	local srcModel = nil

	if uid > 0 then
		local okD, desc = pcall(function() return Players:GetHumanoidDescriptionFromUserId(uid) end)
		if okD and desc then
			local rigType = wantR6 and Enum.HumanoidRigType.R6 or Enum.HumanoidRigType.R15
			local okM, mod = pcall(function() return Players:CreateHumanoidModelFromDescription(desc, rigType) end)
			if okM and mod then srcModel = mod end
		end
	end
	if not srcModel then
		local allyTemplates = ServerStorage:FindFirstChild("AllyTemplates")
		local found = allyTemplates and allyTemplates:FindFirstChild(tplName)
		if found and found:IsA("Model") then
			local existing = assets:FindFirstChild("KeeperTemplate")
			if not existing or existing:GetAttribute("SourceTemplate") ~= tplName then
				srcModel = found:Clone()
				srcModel:SetAttribute("SourceTemplate", tplName)
			end
		end
	end
	if srcModel then
		local old = assets:FindFirstChild("KeeperTemplate")
		if old then old:Destroy() end
		srcModel.Name = "KeeperTemplate"
		for _, d in ipairs(srcModel:GetDescendants()) do
			if d:IsA("BaseScript") or d:IsA("ProximityPrompt") or d:IsA("BillboardGui") or d:IsA("TouchTransmitter") then
				d:Destroy()
			elseif d:IsA("BasePart") then
				d.Anchored = false
				d.CanCollide = false
			end
		end
		srcModel.Parent = assets
	end
end
task.spawn(syncSwappableKeeperTemplate)

---------------------------------------------------------------------------
-- Per-Player Minigame Keeper Swap (/setnpc, /setkeeper, !setnpc, UI bar!)
-- Available to ALL players (no admin required) — private to each player's booth!
---------------------------------------------------------------------------
local NPC_PRESETS = {
	aoi         = { tpl = "NPC_Aoi_R15",         display = "Aoi" },
	hana        = { tpl = "NPC_Hana_R15",        display = "Hana" },
	fumiko      = { tpl = "NPC_Fumiko_R15",      display = "Fumiko" },
	ono         = { tpl = "NPC_Ono_R15",         display = "Cpl. Ono" },
	daichi      = { tpl = "R15_Mechanic",        display = "Daichi" },
	mechanic    = { tpl = "R15_Mechanic",        display = "Daichi" },
	goro        = { tpl = "R15_Cook",            display = "Goro" },
	cook        = { tpl = "R15_Cook",            display = "Goro" },
	inoue       = { tpl = "R15_Riot",            display = "Inoue" },
	riot        = { tpl = "R15_Riot",            display = "Inoue" },
	kuroda      = { tpl = "R15_Marksman",        display = "Kuroda" },
	marksman    = { tpl = "R15_Marksman",        display = "Kuroda" },
	genzo       = { tpl = "R15_Hunter",          display = "Genzo" },
	hunter      = { tpl = "R15_Hunter",          display = "Genzo" },
	saki        = { tpl = "R15_Paramedic",       display = "Saki" },
	paramedic   = { tpl = "R15_Paramedic",       display = "Saki" },
	ishida      = { tpl = "R15_Doctor_1",        display = "Dr. Ishida" },
	mori        = { tpl = "R15_Doctor_2",        display = "Dr. Ayako Mori" },
	haruka      = { tpl = "NPC_Haruka_R15",      display = "Haruka" },
	kenji       = { tpl = "NPC_Kenji_R15",       display = "Kenji" },
	mina        = { tpl = "NPC_Mina_R15",        display = "Mina" },
	ren         = { tpl = "NPC_Ren_R15",         display = "Ren" },
	sora        = { tpl = "NPC_Sora_R15",        display = "Sora" },
	watanabe    = { tpl = "NPC_Watanabe_R15",    display = "Watanabe" },
	keeper      = { tpl = "Keeper_R15",          display = "The Keeper" },
	keeper_r6   = { tpl = "Catalog_Keeper",      display = "The Keeper" },
	soldier     = { tpl = "R15_Soldier_1",       display = "Soldier" },
	officer     = { tpl = "R15_Officer",         display = "Officer" },
	police      = { tpl = "R15_Police_1",        display = "Police Officer" },
	medic       = { tpl = "R15_Medic",           display = "Field Medic" },
	doctor      = { tpl = "R15_Doctor_1",        display = "Dr. Ishida" },
	firefighter = { tpl = "R15_Firefighter",     display = "Firefighter" },
	worker      = { tpl = "R15_Worker_1",        display = "Worker" },
}
local NPC_PRESET_NAMES = "me, Aoi, Hana, Fumiko, Ono, Daichi, Goro, Inoue, Kuroda, Genzo, Saki, Ishida, Mori, Haruka, Kenji, Mina, Ren, Sora, Watanabe, Soldier, Medic"

local customKeepersFolder = nil
local function getCustomKeepersFolder()
	if customKeepersFolder and customKeepersFolder.Parent then return customKeepersFolder end
	local assets = HG:FindFirstChild("PotionRouletteAssets")
	if not assets then return nil end
	local f = assets:FindFirstChild("CustomKeepers")
	if not f then
		f = Instance.new("Folder")
		f.Name = "CustomKeepers"
		f.Parent = assets
	end
	customKeepersFolder = f
	return f
end
task.spawn(getCustomKeepersFolder)

local playerKeeperMeta = {} -- player -> { name, rig, isCustom }
local keeperSwapCd = {}     -- player -> os.clock()

local function notifyKeeperMsg(player, text, kind, silentHint)
	if not silentHint and gameHint then
		pcall(function() gameHint:FireClient(player, text, kind or "info") end)
	end
	event:FireClient(player, "keeperStatus", { text = text, ok = (kind ~= "warn") })
end

local function sanitizeKeeperRig(model, displayName, rigStr)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BaseScript") or d:IsA("ProximityPrompt") or d:IsA("BillboardGui") or d:IsA("TouchTransmitter") or d:IsA("Tool") or d:IsA("ForceField") or d:IsA("Sound") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.Massless = true
		end
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		rigStr = (hum.RigType == Enum.HumanoidRigType.R6) and "R6" or "R15"
	end
	model:SetAttribute("KeeperDisplayName", displayName)
	model:SetAttribute("KeeperRig", rigStr or "R15")
	return rigStr or "R15"
end

local function setPlayerKeeper(player, rawQuery, rawRig, silentHint)
	if not player or not player.Parent then return false, "Invalid player." end
	local query = tostring(rawQuery or ""):match("^%s*(.-)%s*$") or ""
	local rigOpt = tostring(rawRig or ""):lower()

	-- Support 2-word syntax inside a single TextBox input, e.g. "builderman r6" or "keeper builderman"
	local parts = {}
	for w in query:gmatch("%S+") do table.insert(parts, w) end
	if #parts >= 2 then
		local p1 = parts[1]:lower()
		if p1 == "keeper" or p1 == "roulette" or p1 == "minigame" or p1 == "kegare" then
			table.remove(parts, 1)
		end
		if #parts >= 2 then
			local last = parts[#parts]:lower()
			if last == "r6" or last == "r15" then
				rigOpt = last
				table.remove(parts, #parts)
			end
		end
		query = table.concat(parts, " ")
	end

	local ql = query:lower()
	if ql == "" or ql == "help" or ql == "list" or ql == "presets" then
		local msg = "Usage: /setnpc <username|userId|preset|off> [r6|r15]  ·  Presets: " .. NPC_PRESET_NAMES
		notifyKeeperMsg(player, msg, "info", silentHint)
		return true, msg
	end

	local folder = getCustomKeepersFolder()
	if not folder then
		local msg = "Minigame assets not ready yet."
		notifyKeeperMsg(player, msg, "warn", silentHint)
		return false, msg
	end

	if ql == "off" or ql == "reset" or ql == "default" or ql == "normal" or ql == "none" then
		local old = folder:FindFirstChild(tostring(player.UserId))
		if old then old:Destroy() end
		playerKeeperMeta[player] = nil
		event:FireClient(player, "keeperSwapped", {
			name = Data.DEFAULT_KEEPER_NAME,
			isCustom = false,
			rig = "R15",
		})
		local msg = "Kegare Cup opponent reset to The Keeper."
		notifyKeeperMsg(player, msg, "info", silentHint)
		return true, msg
	end

	local now = os.clock()
	if keeperSwapCd[player] and now - keeperSwapCd[player] < 1.5 then
		local msg = "Please wait a moment before swapping opponent again."
		notifyKeeperMsg(player, msg, "warn", silentHint)
		return false, msg
	end
	keeperSwapCd[player] = now

	local wantR6 = (rigOpt == "r6")
	local srcModel = nil
	local dispName = query
	local rigStr = wantR6 and "R6" or "R15"

	-- 1. Check built-in Sanctuary NPC / Ally presets first
	local allyTemplates = ServerStorage:FindFirstChild("AllyTemplates")
	local preset = NPC_PRESETS[ql]
	if preset and allyTemplates then
		local tplName = preset.tpl
		if ql == "keeper" and wantR6 then tplName = "Catalog_Keeper" end
		local tpl = allyTemplates:FindFirstChild(tplName)
		if tpl and tpl:IsA("Model") then
			srcModel = tpl:Clone()
			dispName = preset.display
		end
	elseif allyTemplates then
		for _, ch in ipairs(allyTemplates:GetChildren()) do
			if ch:IsA("Model") and ch:FindFirstChildOfClass("Humanoid") and ch.Name:lower() == ql then
				srcModel = ch:Clone()
				dispName = ch.Name:gsub("^NPC_", ""):gsub("^Catalog_", ""):gsub("_R15$", ""):gsub("_R6$", "")
				break
			end
		end
	end

	-- 2. Otherwise resolve ANY Roblox player ("me", online player, UserId, or Username)!
	if not srcModel then
		local uid = nil
		if ql == "me" then
			uid = player.UserId
			dispName = player.DisplayName or player.Name
		elseif tonumber(query) and math.floor(tonumber(query)) > 0 then
			uid = math.floor(tonumber(query))
			local okN, uname = pcall(function() return Players:GetNameFromUserIdAsync(uid) end)
			dispName = (okN and uname and uname ~= "") and uname or ("User " .. tostring(uid))
		else
			for _, op in ipairs(Players:GetPlayers()) do
				if op.Name:lower() == ql or op.DisplayName:lower() == ql then
					uid = op.UserId
					dispName = op.DisplayName or op.Name
					break
				end
			end
			if not uid then
				local okId, foundId = pcall(function() return Players:GetUserIdFromNameAsync(query) end)
				if okId and foundId and foundId > 0 then
					uid = foundId
					local okN, uname = pcall(function() return Players:GetNameFromUserIdAsync(uid) end)
					dispName = (okN and uname and uname ~= "") and uname or query
				end
			end
		end

		if not uid then
			local msg = ('Could not find Roblox user or NPC preset "%s". Try /setnpc list'):format(query)
			notifyKeeperMsg(player, msg, "warn", silentHint)
			return false, msg
		end

		notifyKeeperMsg(player, ("Loading %s (%s) for Kegare Cup..."):format(dispName, rigStr), "info", silentHint)
		local okD, desc = pcall(function() return Players:GetHumanoidDescriptionFromUserId(uid) end)
		if not okD or not desc then
			local msg = ("Failed to load avatar for %s (UserId %d)."):format(dispName, uid)
			notifyKeeperMsg(player, msg, "warn", silentHint)
			return false, msg
		end
		local rigEnum = wantR6 and Enum.HumanoidRigType.R6 or Enum.HumanoidRigType.R15
		local okM, mod = pcall(function() return Players:CreateHumanoidModelFromDescription(desc, rigEnum) end)
		if not okM or not mod then
			local okM6, mod6 = pcall(function() return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R6) end)
			if okM6 and mod6 then
				mod = mod6
				rigStr = "R6"
			else
				local msg = ("Could not construct character rig for %s."):format(dispName)
				notifyKeeperMsg(player, msg, "warn", silentHint)
				return false, msg
			end
		end
		srcModel = mod
	end

	rigStr = sanitizeKeeperRig(srcModel, dispName, rigStr)
	srcModel.Name = tostring(player.UserId)

	local old = folder:FindFirstChild(tostring(player.UserId))
	if old then old:Destroy() end
	srcModel.Parent = folder

	playerKeeperMeta[player] = { name = dispName, rig = rigStr, isCustom = true }
	event:FireClient(player, "keeperSwapped", {
		name = dispName,
		isCustom = true,
		rig = rigStr,
	})
	local msg = ("Kegare Cup opponent swapped to %s (%s)!"):format(dispName, rigStr)
	notifyKeeperMsg(player, msg, "info", silentHint)
	return true, msg
end

_G.TLN_SetRouletteKeeper = setPlayerKeeper

-- Register modern TextChatService commands (/setnpc & /setkeeper) for ALL players!
task.spawn(function()
	local cmdsFolder = TextChatService:FindFirstChild("TextChatCommands")
	if not cmdsFolder then
		cmdsFolder = Instance.new("Folder")
		cmdsFolder.Name = "TextChatCommands"
		cmdsFolder.Parent = TextChatService
	end
	local cmd = cmdsFolder:FindFirstChild("PR_SetNpcCommand")
	if not cmd then
		cmd = Instance.new("TextChatCommand")
		cmd.Name = "PR_SetNpcCommand"
		cmd.PrimaryAlias = "/setnpc"
		cmd.SecondaryAlias = "/setkeeper"
		cmd.Enabled = true
		cmd.Parent = cmdsFolder
	end
	cmd.Triggered:Connect(function(textSource, unfilteredText)
		local player = textSource and Players:GetPlayerByUserId(textSource.UserId)
		if not player then return end
		local rest = tostring(unfilteredText or ""):gsub("^/%S+%s*", "")
		task.spawn(setPlayerKeeper, player, rest, nil, false)
	end)
end)

-- Also listen to Player.Chatted so !setnpc, !setkeeper, ;setkeeper, and non-admin ;setnpc all work!
local function handleChatSwap(player, msg)
	if type(msg) ~= "string" then return end
	if msg:sub(1, 3) == "/e " then msg = msg:sub(4) end
	local pfx = msg:sub(1, 1)
	if pfx ~= ";" and pfx ~= "!" and pfx ~= "/" then return end
	local body = msg:sub(2)
	local words = {}
	for w in body:gmatch("%S+") do table.insert(words, w) end
	if #words == 0 then return end
	local cmdWord = words[1]:lower()
	if cmdWord ~= "setnpc" and cmdWord ~= "setkeeper" then return end

	if pfx == "/" and TextChatService.ChatVersion == Enum.ChatVersion.TextChatService then return end

	local isAdminUser = RunService:IsStudio() or (player.UserId == game.CreatorId)
	if pfx == ";" and cmdWord == "setnpc" and isAdminUser and #words >= 3 then
		local tName = words[2]:lower()
		if tName ~= "keeper" and tName ~= "roulette" and tName ~= "minigame" and tName ~= "kegare" then
			return
		end
	end

	table.remove(words, 1)
	task.spawn(setPlayerKeeper, player, table.concat(words, " "), nil, false)
end

for _, p in ipairs(Players:GetPlayers()) do
	p.Chatted:Connect(function(m) handleChatSwap(p, m) end)
end
Players.PlayerAdded:Connect(function(p)
	p.Chatted:Connect(function(m) handleChatSwap(p, m) end)
end)

---------------------------------------------------------------------------
-- Economy & Progression Hooks
---------------------------------------------------------------------------
local function addYen(player, amount)
	local hooks = ServerStorage:FindFirstChild("GameHooks")
	local hook = hooks and hooks:FindFirstChild("AddYen")
	if not hook then return false end
	hook:Fire(player, amount)
	return true
end

local function addXP(player, amount, reason)
	local hooks = ServerStorage:FindFirstChild("GameHooks")
	local hook = hooks and hooks:FindFirstChild("AddXP")
	if hook then hook:Fire(player, amount, reason or "POTION ROULETTE") end
end

---------------------------------------------------------------------------
-- Player Stats & Session State
---------------------------------------------------------------------------
local sessions = {}      -- player -> match table
local freeGachaCd = {}   -- userId -> os.clock() when free Shimokawa gacha is ready again
local winStreaks = {}    -- userId -> { wins, losses, streak }
local actionRate = {}    -- player -> last action os.clock()
local playerEndings = {} -- userId -> { [endingId] = true }
local endingsDirty = {}  -- userId -> true
local endingsStore = nil
pcall(function() endingsStore = DataStoreService:GetDataStore("TLN_PR_Endings_v1") end)

local function loadPlayerEndings(player)
	local uid = player.UserId
	if playerEndings[uid] then return playerEndings[uid] end
	local map = {}
	if endingsStore and uid > 0 then
		local ok, raw = pcall(function() return endingsStore:GetAsync("u_" .. uid) end)
		if ok and type(raw) == "table" then
			for k, v in pairs(raw) do
				if v == true and Data.ENDINGS and Data.ENDINGS[k] then
					map[k] = true
				end
			end
		end
	end
	playerEndings[uid] = map
	return map
end

local function savePlayerEndings(uid)
	if not endingsDirty[uid] or not endingsStore or uid <= 0 then return end
	local map = playerEndings[uid]
	if not map then return end
	endingsDirty[uid] = nil
	local snap = table.clone(map)
	pcall(function() endingsStore:SetAsync("u_" .. uid, snap) end)
end

local function countUnlockedEndings(map)
	local n = 0
	for _, eid in ipairs(Data.ENDING_ORDER or {}) do
		if map and map[eid] then n += 1 end
	end
	return n
end

for _, p in ipairs(Players:GetPlayers()) do task.spawn(loadPlayerEndings, p) end
Players.PlayerAdded:Connect(function(p) task.spawn(loadPlayerEndings, p) end)
game:BindToClose(function()
	for _, p in ipairs(Players:GetPlayers()) do
		task.spawn(savePlayerEndings, p.UserId)
	end
	task.wait(RunService:IsStudio() and 0.6 or 3)
end)

local function getRecord(player)
	local r = winStreaks[player.UserId]
	if not r then
		r = { wins = 0, losses = 0, streak = 0 }
		winStreaks[player.UserId] = r
	end
	return r
end

local function freeCooldownLeft(player)
	local t = freeGachaCd[player.UserId] or 0
	return math.max(0, math.ceil(t - os.clock()))
end

local function drawCardId()
	local total = 0
	for _, id in ipairs(Data.CARD_ORDER) do
		total += (Data.CARDS[id].weight or 10)
	end
	local roll = rng:NextNumber(0, total)
	local acc = 0
	for _, id in ipairs(Data.CARD_ORDER) do
		acc += (Data.CARDS[id].weight or 10)
		if roll <= acc then return id end
	end
	return Data.CARD_ORDER[1]
end

local function keeperDrawCardId()
	local pool = { "IcePick", "SacredSalt", "DoublePour" }
	return pool[rng:NextInteger(1, #pool)]
end

local function giveCards(hand, count, drawFn)
	local added = {}
	for _ = 1, count do
		if #hand >= Data.MAX_HAND_SIZE then break end
		local id = drawFn()
		table.insert(hand, id)
		table.insert(added, id)
	end
	return added
end

local function remainingSlots(s)
	local out = {}
	for i = 1, Data.GLASS_COUNT do
		if not s.glasses[i].drunk then table.insert(out, i) end
	end
	return out
end

local function keeperMood(s)
	return Data.moodFor(s.keeperTox, s.keeperLimit)
end

-- Build a sanitized state snapshot — NEVER leaks hidden glass potencies!
local function snapshot(s, dialogueText)
	local clientGlasses = {}
	for i = 1, Data.GLASS_COUNT do
		local g = s.glasses[i]
		local show = g.drunk or g.revealedToPlayer
		clientGlasses[i] = {
			slot = i,
			drunk = g.drunk,
			revealed = show,
			potency = show and g.potency or nil,
			doubled = g.doubled,
			isSpiritum = show and g.isSpiritum or false,
		}
	end
	local rulesList = {}
	for _, rid in ipairs(Data.RULE_ORDER) do
		if s.rules[rid] then table.insert(rulesList, rid) end
	end
	local pRatio = s.playerTox / math.max(1, s.playerLimit)
	local kRatio = s.keeperTox / math.max(1, s.keeperLimit)
	local canPact = (s.phase == "player_turn") and (not s.busy) and (s.round >= 2) and (pRatio >= 0.70) and (kRatio >= 0.70)
	return {
		tierId = s.tier.id,
		tierName = s.tier.name,
		caseLabel = s.tier.caseLabel,
		round = s.round,
		phase = s.phase, -- "player_turn" | "keeper_turn" | "rule_offer" | "gameover"
		playerTox = s.playerTox,
		playerLimit = s.playerLimit,
		keeperTox = s.keeperTox,
		keeperLimit = s.keeperLimit,
		keeperMood = keeperMood(s),
		playerSalt = s.playerSalt,
		keeperSalt = s.keeperSalt,
		playerHand = table.clone(s.playerHand),
		keeperCardCount = #s.keeperHand,
		glasses = clientGlasses,
		rules = rulesList,
		bonusYen = s.bonusYen,
		pendingRule = s.pendingRule,
		dialogue = dialogueText or s.lastDialogue,
		busy = s.busy,
		canPact = canPact,
	}
end

local function pushState(s, dialogueText, fxPayload)
	if not s or not s.active or not s.player.Parent then return end
	if dialogueText then s.lastDialogue = dialogueText end
	event:FireClient(s.player, "state", snapshot(s, dialogueText), fxPayload)
end

---------------------------------------------------------------------------
-- Forward declarations for turn & round lifecycle
---------------------------------------------------------------------------
local runKeeperTurn

---------------------------------------------------------------------------
-- Pouring a Round (3 Cups Poured: Strictly 1 Drink Each Per Round!)
---------------------------------------------------------------------------
local function pourRound(s, isFirstRound)
	s.round += 1
	s.roundTurnsTaken = 0
	s.usedTrapThisRound = false
	s.glasses = {}
	local spiritumActive = s.rules.Spiritum == true
	local heavyActive = s.rules.HeavyCup == true
	local blindActive = s.rules.BlindPour == true

	-- Ensure interesting spread: at least one mild (1-2) and one strong (4-5 or 9 Spiritum) cup!
	local potencies = {}
	if spiritumActive and (isFirstRound or rng:NextNumber() < 0.72) then
		potencies = { rng:NextInteger(1, 3), rng:NextInteger(2, 5), 9 }
	else
		potencies = { rng:NextInteger(1, 2), rng:NextInteger(2, 4), rng:NextInteger(4, 5) }
	end
	-- Fisher-Yates shuffle
	for i = #potencies, 2, -1 do
		local j = rng:NextInteger(1, i)
		potencies[i], potencies[j] = potencies[j], potencies[i]
	end

	-- One random cup is revealed at pour time unless BlindPour rule is active
	local revealIdx = (not blindActive) and rng:NextInteger(1, Data.GLASS_COUNT) or 0
	for i = 1, Data.GLASS_COUNT do
		local baseP = potencies[i]
		local isSp = (baseP == 9)
		if heavyActive and not isSp then baseP += 1 end
		local knownK = (i == revealIdx) or (rng:NextNumber() < s.tier.aiSkill * 0.55)
		s.glasses[i] = {
			potency = baseP,
			drunk = false,
			doubled = false,
			revealedToPlayer = (i == revealIdx),
			knownByKeeper = knownK,
			isSpiritum = isSp,
		}
	end

	-- Deal Talisman cards
	local drawCount = isFirstRound and Data.START_CARDS or (Data.ROUND_DRAW + (blindActive and 1 or 0))
	giveCards(s.playerHand, drawCount, drawCardId)
	if #s.keeperHand < 2 then
		giveCards(s.keeperHand, 1, keeperDrawCardId)
	end

	s.phase = "player_turn"
	s.busy = false

	local line
	if isFirstRound then
		line = Data.pick(Data.DIALOG.matchIntro[s.tier.id] or Data.DIALOG.matchIntro.shimokawa)
	else
		line = Data.pickMood("roundPour", keeperMood(s))
	end
	pushState(s, line, { kind = "pour", round = s.round })
end

---------------------------------------------------------------------------
-- Victory / Defeat Resolution + Real Reliquary Gacha Roll!
---------------------------------------------------------------------------
local function finishMatch(s, playerWon, reasonText, forcedEndingId)
	if not s or not s.active then return end
	s.phase = "gameover"
	s.busy = false
	-- Reveal all remaining cups at match end
	for i = 1, Data.GLASS_COUNT do
		s.glasses[i].revealedToPlayer = true
	end

	local player = s.player
	local rec = getRecord(player)
	local yenReward = 0
	local xpReward = 0
	local gachaResult = nil
	local gachaCooldownMsg = nil

	-- Classify which of the 6 Kegare Cup Endings the player achieved!
	local endingId = forcedEndingId
	if not endingId then
		if not playerWon then
			endingId = "overload"
		elseif s.spiritumDrunkByPlayer or (s.tier.id == "spiritum" and (s.rulesAccepted or 0) >= 2) then
			endingId = "true_spiritum"
		elseif s.playerTox <= 5 then
			endingId = "flawless"
		elseif s.wonByTrickCard or s.usedTrapThisRound then
			endingId = "trickster"
		else
			endingId = "victor"
		end
	end

	local endingDef = Data.getEnding(endingId)
	local unlockedMap = loadPlayerEndings(player)
	local isNewEnding = not unlockedMap[endingId]
	local endingBonusYen = 0
	local endingBonusXP = 0
	if isNewEnding then
		unlockedMap[endingId] = true
		endingsDirty[player.UserId] = true
		task.spawn(savePlayerEndings, player.UserId)
		endingBonusYen = endingDef.bonusYen or 0
		endingBonusXP = endingDef.bonusXP or 0
	end

	if playerWon then
		rec.wins += 1
		rec.streak += 1
		local tier = s.tier
		local canRollGacha = true
		if tier.ante == 0 and not (endingId == "secret_pact" and isNewEnding) then
			local left = freeCooldownLeft(player)
			if left > 0 then
				canRollGacha = false
				gachaCooldownMsg = ("Free Reliquary Gacha ready again in %ds — bonus ¥%d awarded instead!"):format(left, tier.cooldownYen + s.bonusYen)
			else
				freeGachaCd[player.UserId] = os.clock() + Data.FREE_GACHA_COOLDOWN
			end
		end

		if canRollGacha and _G.TLN_RollReliquaryReward then
			gachaResult = _G.TLN_RollReliquaryReward(player, tier.caseId, "PotionRoulette")
			yenReward = tier.winYen + s.bonusYen
		else
			yenReward = tier.cooldownYen + s.bonusYen
		end
		xpReward = tier.winXP
	else
		rec.losses += 1
		rec.streak = 0
	end

	local totalYen = yenReward + endingBonusYen
	local totalXP = xpReward + endingBonusXP
	if totalYen > 0 then addYen(player, totalYen) end
	if totalXP > 0 then addXP(player, totalXP, "KEGARE CUP · " .. endingDef.title) end

	local quoteLine = endingDef.quote or Data.pick(playerWon and Data.DIALOG.playerWin or Data.DIALOG.keeperWin)
	if endingId == "overload" and s.bustedBySpiritum then
		quoteLine = "SPIRITUM COMA!! Oh my stars, Level 9 hit you all at once! Here — warm cedar tea until the lanterns stop spinning!"
	end

	pushState(s, quoteLine, {
		kind = "gameover",
		playerWon = playerWon,
		reason = reasonText,
		yenReward = totalYen,
		xpReward = totalXP,
		gacha = gachaResult,
		gachaCooldownMsg = gachaCooldownMsg,
		streak = rec.streak,
		wins = rec.wins,
		losses = rec.losses,
		ending = {
			id = endingDef.id,
			numeral = endingDef.numeral,
			title = endingDef.title,
			jp = endingDef.jp,
			tag = endingDef.tag,
			epilogue = endingDef.epilogue,
			quote = quoteLine,
			keeperAnim = endingDef.keeperAnim,
			camPreset = endingDef.camPreset,
			color = { endingDef.color.R, endingDef.color.G, endingDef.color.B },
		},
		isNewEnding = isNewEnding,
		endingBonusYen = endingBonusYen,
		endingBonusXP = endingBonusXP,
		unlockedEndings = table.clone(unlockedMap),
		unlockedCount = countUnlockedEndings(unlockedMap),
		totalEndings = #(Data.ENDING_ORDER or {}),
	})
end

---------------------------------------------------------------------------
-- Rule Change Offer or Next Round Transition
---------------------------------------------------------------------------
local advanceAfterTurn

runKeeperTurn = function(s)
	if not s or not s.active or s.phase ~= "keeper_turn" then return end

	-- 1. Decide whether Keeper plays a card first
	local toxRatio = s.keeperTox / math.max(1, s.keeperLimit)
	local playedCard = nil
	for idx, cid in ipairs(s.keeperHand) do
		if cid == "IcePick" and s.keeperTox >= 4 and toxRatio >= 0.55 then
			table.remove(s.keeperHand, idx)
			s.keeperTox = math.max(0, s.keeperTox - 3)
			playedCard = "IcePick"
			break
		elseif cid == "SacredSalt" and not s.keeperSalt and toxRatio >= 0.48 then
			table.remove(s.keeperHand, idx)
			s.keeperSalt = true
			playedCard = "SacredSalt"
			break
		elseif cid == "DoublePour" and #remainingSlots(s) >= 2 and rng:NextNumber() < s.tier.aiSkill * 0.45 then
			local slots = remainingSlots(s)
			local dSlot = slots[rng:NextInteger(1, #slots)]
			local g = s.glasses[dSlot]
			if not g.doubled then
				table.remove(s.keeperHand, idx)
				g.potency *= 2
				g.doubled = true
				g.knownByKeeper = true
				playedCard = "DoublePour"
				pushState(s, Data.pick(Data.DIALOG.keeperUsesCard.DoublePour), {
					kind = "card", actor = "keeper", cardId = "DoublePour", slot = dSlot,
				})
				break
			end
		end
	end
	if playedCard and playedCard ~= "DoublePour" then
		pushState(s, Data.pick(Data.DIALOG.keeperUsesCard[playedCard]), {
			kind = "card", actor = "keeper", cardId = playedCard,
		})
	end
	if playedCard then
		task.wait(1.2)
		if not s.active or s.phase ~= "keeper_turn" then return end
	end

	-- 2. Choose which glass Keeper drinks
	local slots = remainingSlots(s)
	if #slots == 0 then
		advanceAfterTurn(s, "player")
		return
	end

	local pickSlot = slots[rng:NextInteger(1, #slots)]
	if rng:NextNumber() < s.tier.aiSkill then
		-- Smart choice: prefer lowest known safe potency, avoid guaranteed bust
		local bestSlot, bestScore = nil, math.huge
		for _, sl in ipairs(slots) do
			local g = s.glasses[sl]
			local est = g.knownByKeeper and g.potency or 3.1
			if s.keeperSalt then est = math.floor(est / 2) end
			local wouldBust = (s.keeperTox + est > s.keeperLimit)
			local score = est + (wouldBust and 100 or 0) + rng:NextNumber(-0.35, 0.35)
			if score < bestScore then bestScore = score; bestSlot = sl end
		end
		if bestSlot then pickSlot = bestSlot end
	end

	-- 3. Execute Keeper's drink!
	local g = s.glasses[pickSlot]
	g.drunk = true
	g.revealedToPlayer = true
	s.roundTurnsTaken = (s.roundTurnsTaken or 0) + 1
	local raw = g.potency
	local eff = raw
	local halved = false
	if s.keeperSalt then
		eff = math.floor(eff / 2)
		s.keeperSalt = false
		halved = true
	end
	s.keeperTox += eff

	local m = keeperMood(s)
	local dLine
	if g.isSpiritum or raw >= 8 then
		dLine = Data.pickMood("keeperDrinkSpiritum", m)
	elseif eff >= 4 then
		dLine = Data.pickMood("keeperDrinkHigh", m)
	else
		dLine = Data.pickMood("keeperDrinkLow", m)
	end
	pushState(s, dLine, {
		kind = "drink", actor = "keeper", slot = pickSlot,
		potency = eff, rawPotency = raw, halved = halved, isSpiritum = g.isSpiritum,
	})

	task.delay(1.45, function()
		if not s.active or s.phase == "gameover" then return end
		if s.keeperTox > s.keeperLimit then
			finishMatch(s, true, ("The Keeper overloaded her spirit limit (%d / %d)!"):format(s.keeperTox, s.keeperLimit))
		else
			advanceAfterTurn(s, "player")
		end
	end)
end

advanceAfterTurn = function(s, nextActor)
	if not s or not s.active or s.phase == "gameover" then return end

	local rem = remainingSlots(s)
	-- Strictly 1 turn for Player + 1 turn for Keeper per round (3 cups poured so both have a real choice,
	-- and neither side is EVER forced to drink 2 cups in a round or swallow a zero-choice final cup!)
	if (s.roundTurnsTaken or 0) >= 2 or #rem == 0 then
		-- Round complete! Offer a Rule Change if eligible
		local availableRules = {}
		for _, rid in ipairs(Data.RULE_ORDER) do
			if not s.rules[rid] then table.insert(availableRules, rid) end
		end
		if s.round >= s.tier.ruleStartRound and #availableRules > 0 then
			-- Prioritize Spiritum first so players experience the iconic Level 9 Rule Change!
			local chosenId = (not s.rules.Spiritum) and "Spiritum" or availableRules[rng:NextInteger(1, #availableRules)]
			local rDef = Data.RULE_CHANGES[chosenId]
			s.phase = "rule_offer"
			s.pendingRule = chosenId
			s.busy = false
			local line = Data.pick(Data.DIALOG.ruleOffer[chosenId] or { rDef.desc })
			pushState(s, line, { kind = "ruleOffer", ruleId = chosenId })
			return
		end
		-- Otherwise pour 3 fresh cups for the next round directly
		s.busy = true
		task.delay(1.10, function()
			if s.active and s.phase ~= "gameover" then
				pourRound(s, false)
			end
		end)
		return
	end

	if nextActor == "player" then
		s.phase = "player_turn"
		s.busy = false
		pushState(s, nil, { kind = "turn", actor = "player" })
	else
		s.phase = "keeper_turn"
		s.busy = true
		pushState(s, nil, { kind = "turn", actor = "keeper" })

		-- Keeper AI thinks and acts with natural pacing!
		task.delay(1.15, function()
			runKeeperTurn(s)
		end)
	end
end

---------------------------------------------------------------------------
-- Start / Clean Up Session
---------------------------------------------------------------------------
local function endSession(player)
	local s = sessions[player]
	if s then
		s.active = false
		sessions[player] = nil
	end
	player:SetAttribute("InPotionRoulette", nil)
end

local function startMatch(player, tierId)
	local tier = Data.getTier(tierId)
	-- Validate Yen ante if applicable
	if tier.ante > 0 then
		local yen = tonumber(player:GetAttribute("Yen")) or 0
		if yen < tier.ante then
			event:FireClient(player, "error", ("You need ¥%d to wager on %s."):format(tier.ante, tier.name))
			return
		end
		if not addYen(player, -tier.ante) then
			event:FireClient(player, "error", "Shrine treasury unavailable.")
			return
		end
	end

	endSession(player)
	local s = {
		active = true,
		player = player,
		tier = tier,
		round = 0,
		roundTurnsTaken = 0,
		phase = "player_turn",
		busy = false,
		playerTox = 0,
		playerLimit = tier.playerLimit,
		keeperTox = 0,
		keeperLimit = tier.keeperLimit,
		playerSalt = false,
		keeperSalt = false,
		playerHand = {},
		keeperHand = {},
		glasses = {},
		rules = { Spiritum = tier.spiritumStart == true },
		bonusYen = 0,
		pendingRule = nil,
		lastDialogue = "",
		rulesAccepted = 0,
		spiritumDrunkByPlayer = false,
		wonByTrickCard = false,
		usedTrapThisRound = false,
		bustedBySpiritum = false,
	}
	sessions[player] = s
	player:SetAttribute("InPotionRoulette", true)

	event:FireClient(player, "enter", { tierId = tier.id })
	pourRound(s, true)
end

---------------------------------------------------------------------------
-- Client Actions
---------------------------------------------------------------------------
event.OnServerEvent:Connect(function(player, action, a1, a2)
	if type(action) ~= "string" then return end
	local now = os.clock()
	if action ~= "leave" and actionRate[player] and now - actionRate[player] < 0.18 then return end
	actionRate[player] = now

	if action == "leave" then
		endSession(player)
		return
	end

	if action == "start" or action == "rematch" then
		startMatch(player, tostring(a1 or "shimokawa"))
		return
	end

	if action == "setKeeper" then
		task.spawn(setPlayerKeeper, player, tostring(a1 or ""), tostring(a2 or ""), false)
		return
	end

	local s = sessions[player]
	if not s or not s.active or s.busy then return end

	if action == "drink" and s.phase == "player_turn" then
		local slot = math.floor(tonumber(a1) or 0)
		local g = s.glasses[slot]
		if not g or g.drunk then return end

		-- Immediately lock phase + busy so strictly 1 drink is allowed per turn & per round!
		s.busy = true
		s.phase = "resolving"
		s.roundTurnsTaken = (s.roundTurnsTaken or 0) + 1
		g.drunk = true
		g.revealedToPlayer = true
		local raw = g.potency
		local eff = raw
		local halved = false
		if s.playerSalt then
			eff = math.floor(eff / 2)
			s.playerSalt = false
			halved = true
		end
		s.playerTox += eff
		if g.isSpiritum or raw >= 9 then
			s.spiritumDrunkByPlayer = true
			if s.playerTox > s.playerLimit then s.bustedBySpiritum = true end
		end

		local m = keeperMood(s)
		local dLine
		if g.isSpiritum or raw >= 8 then
			dLine = Data.pickMood("playerDrinkSpiritum", m)
		elseif eff >= 4 then
			dLine = Data.pickMood("playerDrinkHigh", m)
		else
			dLine = Data.pickMood("playerDrinkLow", m)
		end
		pushState(s, dLine, {
			kind = "drink", actor = "player", slot = slot,
			potency = eff, rawPotency = raw, halved = halved, isSpiritum = g.isSpiritum,
		})

		task.delay(1.45, function()
			if not s.active or s.phase == "gameover" then return end
			if s.playerTox > s.playerLimit then
				finishMatch(s, false, ("You overloaded your spirit limit (%d / %d)!"):format(s.playerTox, s.playerLimit))
			else
				advanceAfterTurn(s, "keeper")
			end
		end)

	elseif action == "playCard" and s.phase == "player_turn" then
		local handIdx = math.floor(tonumber(a1) or 0)
		local targetSlot = math.floor(tonumber(a2) or 0)
		local cardId = s.playerHand[handIdx]
		local cardDef = cardId and Data.getCard(cardId)
		if not cardDef then return end

		local m = keeperMood(s)

		if cardId == "IcePick" then
			if s.playerTox <= 0 then
				event:FireClient(player, "toast", "Your Spirit Overload is already 0!")
				return
			end
			table.remove(s.playerHand, handIdx)
			s.playerTox = math.max(0, s.playerTox - 3)
			pushState(s, Data.pickMood("cardIcePick", m), { kind = "card", actor = "player", cardId = cardId })

		elseif cardId == "SacredSalt" then
			if s.playerSalt then
				event:FireClient(player, "toast", "Sacred Crystal Ward is already active!")
				return
			end
			table.remove(s.playerHand, handIdx)
			s.playerSalt = true
			pushState(s, Data.pickMood("cardSacredSalt", m), { kind = "card", actor = "player", cardId = cardId })

		elseif cardId == "SpiritSight" then
			local g = s.glasses[targetSlot]
			if not g or g.drunk then return end
			if g.revealedToPlayer then
				event:FireClient(player, "toast", "That glass is already revealed!")
				return
			end
			table.remove(s.playerHand, handIdx)
			g.revealedToPlayer = true
			pushState(s, Data.pickMood("cardSpiritSight", m), { kind = "card", actor = "player", cardId = cardId, slot = targetSlot, potency = g.potency })

		elseif cardId == "SleightSwap" then
			local rem = remainingSlots(s)
			if #rem < 2 then
				event:FireClient(player, "toast", "Need at least 2 glasses left to swap!")
				return
			end
			local gA = s.glasses[targetSlot]
			if not gA or gA.drunk then return end
			-- Pick another remaining glass to swap with
			local others = {}
			for _, sl in ipairs(rem) do if sl ~= targetSlot then table.insert(others, sl) end end
			local slotB = others[rng:NextInteger(1, #others)]
			s.glasses[targetSlot], s.glasses[slotB] = s.glasses[slotB], s.glasses[targetSlot]
			-- Scrambles Keeper's knowledge of all remaining cups!
			for _, sl in ipairs(rem) do s.glasses[sl].knownByKeeper = false end
			table.remove(s.playerHand, handIdx)
			s.usedTrapThisRound = true
			pushState(s, Data.pickMood("cardSleightSwap", m), { kind = "card", actor = "player", cardId = cardId, slot = targetSlot, slotB = slotB })

		elseif cardId == "DoublePour" then
			local g = s.glasses[targetSlot]
			if not g or g.drunk then return end
			table.remove(s.playerHand, handIdx)
			g.potency *= 2
			g.doubled = true
			s.usedTrapThisRound = true
			pushState(s, Data.pickMood("cardDoublePour", m), { kind = "card", actor = "player", cardId = cardId, slot = targetSlot })

		elseif cardId == "KeepersToast" then
			local g = s.glasses[targetSlot]
			if not g or g.drunk then return end
			table.remove(s.playerHand, handIdx)
			s.busy = true
			s.phase = "resolving"
			s.roundTurnsTaken = (s.roundTurnsTaken or 0) + 1
			g.drunk = true
			g.revealedToPlayer = true
			local raw = g.potency
			local eff = raw
			local halved = false
			if s.keeperSalt then
				eff = math.floor(eff / 2)
				s.keeperSalt = false
				halved = true
			end
			s.keeperTox += eff
			pushState(s, Data.pickMood("cardKeepersToast", m), {
				kind = "card", actor = "player", cardId = cardId, slot = targetSlot,
				forcedDrink = { potency = eff, rawPotency = raw, halved = halved, isSpiritum = g.isSpiritum },
			})
			task.delay(1.65, function()
				if not s.active or s.phase == "gameover" then return end
				if s.keeperTox > s.keeperLimit then
					s.wonByTrickCard = true
					finishMatch(s, true, ("Your Offering pushed The Keeper over her spirit limit (%d / %d)!"):format(s.keeperTox, s.keeperLimit))
				else
					-- Keeper drank your chosen cup INSTEAD OF YOU, so your turn is complete and now Keeper takes her own turn!
					advanceAfterTurn(s, "keeper")
				end
			end)
		end

	elseif action == "midnightPact" and s.phase == "player_turn" then
		local pRatio = s.playerTox / math.max(1, s.playerLimit)
		local kRatio = s.keeperTox / math.max(1, s.keeperLimit)
		if s.round < 2 or pRatio < 0.70 or kRatio < 0.70 then
			event:FireClient(player, "toast", "Both you and The Keeper must reach 70%+ overload (Round 2+) for a Midnight Pact!")
			return
		end
		s.busy = true
		s.phase = "resolving"
		pushState(s, "Raising your cup for peace instead of fighting...? Hehe. Under the shrine lanterns — Kanpai, traveler!", { kind = "pactToast" })
		task.delay(1.55, function()
			if s.active and s.phase ~= "gameover" then
				finishMatch(s, true, "You and The Keeper sealed a Midnight Pact under the glowing shrine lanterns!", "secret_pact")
			end
		end)

	elseif action == "ruleChoice" and s.phase == "rule_offer" then
		local accept = (a1 == true)
		local rid = s.pendingRule
		local rDef = rid and Data.RULE_CHANGES[rid]
		if not rDef then return end

		if accept then
			s.rules[rid] = true
			s.rulesAccepted = (s.rulesAccepted or 0) + 1
			s.bonusYen += (rDef.winBonusYen or 1000)
			if rid == "ThinBlood" then
				s.playerLimit = math.max(8, s.playerLimit - 2)
				s.keeperLimit = math.max(8, s.keeperLimit - 2)
			end
			s.pendingRule = nil
			s.busy = true
			pushState(s, Data.pick(Data.DIALOG.ruleAccepted), { kind = "ruleResult", accepted = true, ruleId = rid })
			task.delay(1.25, function()
				if s.active and s.phase ~= "gameover" then
					if s.playerTox > s.playerLimit then
						finishMatch(s, false, "The tightened limit pushed you over the edge!")
					elseif s.keeperTox > s.keeperLimit then
						finishMatch(s, true, "The Keeper couldn't handle her own tightened limit!")
					else
						pourRound(s, false)
					end
				end
			end)
		else
			local yen = tonumber(player:GetAttribute("Yen")) or 0
			local cost = rDef.refuseYen or 500
			if yen < cost then
				event:FireClient(player, "toast", ("Need ¥%d to refuse! You must accept the rule."):format(cost))
				return
			end
			addYen(player, -cost)
			s.pendingRule = nil
			s.busy = true
			pushState(s, Data.pick(Data.DIALOG.ruleRefused), { kind = "ruleResult", accepted = false, ruleId = rid, paid = cost })
			task.delay(1.15, function()
				if s.active and s.phase ~= "gameover" then
					pourRound(s, false)
				end
			end)
		end
	end
end)

---------------------------------------------------------------------------
-- Lobby Info RemoteFunction (for Stakes & Pre-Game Custom Dialogue)
---------------------------------------------------------------------------
infoFn.OnServerInvoke = function(player)
	local rec = getRecord(player)
	local caseOdds = {}
	for _, tid in ipairs(Data.TIER_ORDER) do
		local t = Data.TIERS[tid]
		local c = LootboxCatalog.getCase(t.caseId)
		caseOdds[tid] = c and c.odds or {}
	end
	local kMeta = playerKeeperMeta[player]
	local unlockedMap = loadPlayerEndings(player)
	return {
		yen = tonumber(player:GetAttribute("Yen")) or 0,
		freeGachaCooldown = freeCooldownLeft(player),
		wins = rec.wins,
		losses = rec.losses,
		streak = rec.streak,
		greeting = Data.pick(Data.DIALOG.lobbyGreet),
		caseOdds = caseOdds,
		keeperName = kMeta and kMeta.name or Data.DEFAULT_KEEPER_NAME,
		keeperRig = kMeta and kMeta.rig or "R15",
		keeperIsCustom = (kMeta ~= nil and kMeta.isCustom == true),
		unlockedEndings = table.clone(unlockedMap),
		unlockedCount = countUnlockedEndings(unlockedMap),
		totalEndings = #(Data.ENDING_ORDER or {}),
	}
end

---------------------------------------------------------------------------
-- Hook Public Sanctuary Table ProximityPrompt
---------------------------------------------------------------------------
task.spawn(function()
	local lobby = workspace:WaitForChild("Lobby", 20)
	local pub = lobby and lobby:WaitForChild("PotionRouletteTable", 20)
	local anchor = pub and pub:WaitForChild("PromptAnchor", 10)
	local pr = anchor and anchor:WaitForChild("PotionRoulettePrompt", 10)
	if pr then
		pr.Triggered:Connect(function(player)
			if sessions[player] then return end
			event:FireClient(player, "openLobbyDialog")
		end)
	end
end)

Players.PlayerRemoving:Connect(function(player)
	endSession(player)
	savePlayerEndings(player.UserId)
	playerEndings[player.UserId] = nil
	actionRate[player] = nil
	keeperSwapCd[player] = nil
	playerKeeperMeta[player] = nil
	local f = getCustomKeepersFolder()
	if f then
		local m = f:FindFirstChild(tostring(player.UserId))
		if m then m:Destroy() end
	end
end)

print("[PotionRouletteService] Active (Lobby-only) - Kegare Cup ready with Reliquary Gacha rewards!")