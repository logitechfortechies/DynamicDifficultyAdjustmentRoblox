--!nocheck
-- ProgressionService (server, both places) - Nov 23 2026
-- Survivor Rank (XP -> levels -> rewards), three daily contracts, the field issue at deployment and
-- the last-raid report, on top of the WardSecrets profile (prof.prog, saved and session-locked
-- with everything else). Data and numbers: ReplicatedStorage.HorrorGame.Modules.Progression.
--   XP in the ward: kills (+headshot / explosive), searches, files, buildings brought down, minutes
--   survived, extraction. Never lost on death: rank only goes up.
--   Player attributes: XP, Rank, RankXP, RankNeed, RankTitle, Contracts (encoded), RaidXP,
--   LastRaid (lobby, JSON, until seen). leaderstats: Rank, Extracts (the player list).
--   Remote ProgressFx (server -> client): { kind = "xp" | "rankup" | "contract" | "report" ... }
--   Remote ProgressAck (client -> server): the lobby report was seen.
--   Hook GameHooks.AddXP:Fire(player, amount, reason)   Hook GameHooks.ContractStat:Fire(player, stat, n)

local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local SS = game:GetService("ServerStorage")
local HttpService = game:GetService("HttpService")

local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local PlaceConfig = require(Modules:WaitForChild("PlaceConfig"))
local P = require(Modules:WaitForChild("Progression"))
local ServerInventory = require(Modules:WaitForChild("ServerInventory"))
local IS_MATCH = PlaceConfig.isMatch()

local Remotes = HG:WaitForChild("Remotes")
local function remote(name)
	local r = Remotes:FindFirstChild(name) or Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = Remotes
	return r
end
local fx = remote("ProgressFx")
local ack = remote("ProgressAck")
local hooks = SS:WaitForChild("GameHooks")
local function hook(name)
	local h = hooks:FindFirstChild(name)
	if not h then
		h = Instance.new("BindableEvent")
		h.Name = name
		h.Parent = hooks
	end
	return h
end
local addXPHook = hook("AddXP")
local statHook = hook("ContractStat")
hook("ContainerSearched")
hook("BuildingCollapsed")

local function profile(p) return _G.TLN_GetProfile and _G.TLN_GetProfile(p) end
local function dirty(p) if _G.TLN_DirtyProfile then _G.TLN_DirtyProfile(p) end end
local function yen(p, n)
	local h = hooks:FindFirstChild("AddYen")
	if h and n > 0 then h:Fire(p, n) end
end

local raid = {} -- player -> { t0, xp, kills, heads, searches, collapses, lvl0, deaths }
local ItemRegistry = require(Modules:WaitForChild("ItemRegistry"))

-- the running raid report, kept in the profile so whichever save happens last has it
local function snapshot(p, how)
	local r = raid[p]
	local prof = profile(p)
	if not r or not prof then return end
	if PlaceConfig.matchMode() == "Endless" and type(prof.ext) == "table" then
		local km = math.floor((tonumber(p:GetAttribute("RaidKm")) or tonumber(workspace:GetAttribute("Highway_CurrentKm")) or 0) * 10) / 10
		local hw = type(prof.ext.highway) == "table" and prof.ext.highway or {}
		if km > (tonumber(hw.best) or 0) then hw.best = km p:SetAttribute("BestHighwayKm", km) end
		prof.ext.highway = hw
	end
	prof.prog.last = {
		how = how or ((r.deaths or 0) > 0 and "died" or "left"), xp = r.xp, kills = r.kills, heads = r.heads,
		searches = r.searches, collapses = r.collapses, deaths = r.deaths or 0,
		minutes = math.floor((os.clock() - r.t0) / 60), lvl0 = r.lvl0, lvl1 = (P.levelOf(prof.prog.xp)), seen = false,
		map = PlaceConfig.matchMode(), yen = math.max(0, math.floor(r.yen or 0)),
		km = PlaceConfig.matchMode() == "Endless" and math.floor((tonumber(p:GetAttribute("RaidKm")) or tonumber(workspace:GetAttribute("Highway_CurrentKm")) or 0) * 10) / 10 or nil,
	}
end

---------------------------------------------------------------------------- publish
local function leaderstats(p, prof)
	local ls = p:FindFirstChild("leaderstats")
	if not ls then
		ls = Instance.new("Folder")
		ls.Name = "leaderstats"
		ls.Parent = p
	end
	local function iv(name, v)
		local x = ls:FindFirstChild(name) or Instance.new("IntValue")
		x.Name = name
		x.Value = v
		x.Parent = ls
	end
	iv("Rank", (P.levelOf(prof.prog.xp)))
	iv("Extracts", prof.stats and prof.stats.Extracts or 0)
end

local function publish(p)
	local prof = profile(p)
	if not prof then return end
	local lv, into, need = P.levelOf(prof.prog.xp)
	p:SetAttribute("XP", prof.prog.xp)
	p:SetAttribute("Rank", lv)
	p:SetAttribute("RankXP", into)
	p:SetAttribute("RankNeed", need)
	p:SetAttribute("RankTitle", P.title(lv))
	p:SetAttribute("Contracts", P.encode(prof.prog.contracts.list))
	local hw = type(prof.ext) == "table" and type(prof.ext.highway) == "table" and prof.ext.highway or nil
	p:SetAttribute("BestHighwayKm", math.max(tonumber(p:GetAttribute("BestHighwayKm")) or 0, hw and tonumber(hw.best) or 0))
	leaderstats(p, prof)
end

local function ensureContracts(p, prof)
	local today = P.today()
	if prof.prog.contracts.day ~= today or #prof.prog.contracts.list == 0 then
		prof.prog.contracts = { day = today, list = P.pick(today, p.UserId) }
		dirty(p)
	end
end

---------------------------------------------------------------------------- items
local function give(p, list)
	local got = {}
	for _, e in ipairs(list or {}) do
		local ok = false
		if IS_MATCH then
			ok = ServerInventory.AddItem(p, e[1], e[2])
		else
			local sg = hooks:FindFirstChild("StashGive")
			if sg and sg:IsA("BindableFunction") then
				local s, r = pcall(function() return sg:Invoke(p, e[1], e[2]) end)
				ok = s and r ~= false
			end
			if not ok then ok = ServerInventory.AddItem(p, e[1], e[2]) end
		end
		if ok then table.insert(got, e) end
	end
	local ic = hooks:FindFirstChild("InventoryChanged")
	if ic and #got > 0 then ic:Fire(p) end
	return got
end

---------------------------------------------------------------------------- XP
local function addXP(p, amount, reason)
	local vipXp = p:GetAttribute("Pass_VIP") == true and 1.25 or 1
	if IS_MATCH and p:GetAttribute("Rested") == true then vipXp *= 1.1 end -- the Sanctuary campfire (RosterService)
	if IS_MATCH and _G.TLN_RoleMult then vipXp *= _G.TLN_RoleMult(p, "xp") end -- Civilians learn fast (RoleData)
	if IS_MATCH then
		local squadMult = 1 + math.clamp((#Players:GetPlayers() - 1) * 0.15, 0, 0.45)
		vipXp *= squadMult
	end
	amount = math.floor((tonumber(amount) or 0) * vipXp + 0.5)
	if amount <= 0 then return end
	local prof = profile(p)
	if not prof then return end
	local before = P.levelOf(prof.prog.xp)
	prof.prog.xp += amount
	dirty(p)
	local r = raid[p]
	if r then r.xp += amount end
	p:SetAttribute("RaidXP", r and r.xp or 0)
	if r then snapshot(p) end
	fx:FireClient(p, { kind = "xp", amount = amount, reason = reason })
	local after = P.levelOf(prof.prog.xp)
	for lv = before + 1, after do
		local rw = P.reward(lv)
		yen(p, rw.yen or 0)
		if rw.items then give(p, rw.items) end
		fx:FireClient(p, { kind = "rankup", level = lv, title = P.title(lv), reward = rw.text, yen = rw.yen })
	end
	publish(p)
end
addXPHook.Event:Connect(function(p, amount, reason)
	if typeof(p) == "Instance" and p:IsA("Player") then addXP(p, amount, reason) end
end)
_G.TLN_AddXP = addXP

_G.TLN_AdminSetRank = function(p, targetLv)
	if typeof(p) ~= "Instance" or not p:IsA("Player") then return false, "No player" end
	targetLv = math.clamp(math.floor(tonumber(targetLv) or 1), 1, P.MAX_LEVEL)
	local total = 0
	for lv = 1, targetLv - 1 do
		total += P.need(lv)
	end
	local prof = profile(p)
	if prof then
		prof.prog.xp = total
		dirty(p)
		publish(p)
	else
		p:SetAttribute("Rank", targetLv)
		p:SetAttribute("XP", total)
		p:SetAttribute("RankTitle", P.title(targetLv))
	end
	return true, ("Set %s to Rank %d (%s)"):format(p.Name, targetLv, P.title(targetLv))
end

---------------------------------------------------------------------------- contracts
local function bump(p, stat, n)
	local prof = profile(p)
	if not prof then return end
	ensureContracts(p, prof)
	local changed = false
	for _, c in ipairs(prof.prog.contracts.list) do
		local def = P.BY_ID[c.id]
		if def and def.stat == stat and not c.done then
			c.n = math.min(def.goal, (c.n or 0) + (n or 1))
			changed = true
			if c.n >= def.goal then
				c.done = true
				local cMult = p:GetAttribute("Pass_VIP") == true and 2 or 1
				fx:FireClient(p, { kind = "contract", text = def.text:format(def.goal), xp = def.xp * cMult, yen = def.yen * cMult })
				yen(p, def.yen * cMult)
				task.defer(addXP, p, def.xp * cMult, "CONTRACT")
			end
		end
	end
	if changed then
		dirty(p)
		p:SetAttribute("Contracts", P.encode(prof.prog.contracts.list))
	end
end
statHook.Event:Connect(function(p, stat, n)
	if typeof(p) == "Instance" and p:IsA("Player") and type(stat) == "string" then bump(p, stat, tonumber(n) or 1) end
end)
_G.TLN_ContractStat = bump

---------------------------------------------------------------------------- the raid report
local function finishRaid(p, how)
	local r = raid[p]
	if not r then return end
	if how == "left" and (r.deaths or 0) > 0 then how = "died" end
	snapshot(p, how)
	raid[p] = nil
	dirty(p)
end

---------------------------------------------------------------------------- joining
local function onJoin(p)
	local prof
	for _ = 1, 120 do
		if not p.Parent then return end
		prof = profile(p)
		if prof then break end
		task.wait(0.5)
	end
	if not prof then return end
	ensureContracts(p, prof)
	publish(p)
	if not IS_MATCH then
		-- back in the Sanctuary: show what the last raid earned, once
		local l = prof.prog.last
		if l and not l.seen then
			local lv, into, need = P.levelOf(prof.prog.xp)
			l.rankXP, l.rankNeed, l.title = into, need, P.title(lv)
			p:SetAttribute("LastRaid", HttpService:JSONEncode(l))
		end
	end
end
Players.PlayerAdded:Connect(onJoin)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(onJoin, p) end

ack.OnServerEvent:Connect(function(p, what)
	if what == "report" then
		local prof = profile(p)
		if prof and prof.prog.last then
			prof.prog.last.seen = true
			dirty(p)
		end
		p:SetAttribute("LastRaid", nil)
	elseif type(what) == "string" and what:match("^tut_%w+$") then
		local prof = profile(p)
		if prof then prof.prog.tut[what:sub(5, 20)] = true dirty(p) end
	end
end)

Players.PlayerRemoving:Connect(function(p)
	if raid[p] then finishRaid(p, "left") end
end)

if not IS_MATCH then
	print("[ProgressionService] Active (lobby) - rank, contracts, raid report")
	return
end

---------------------------------------------------------------------------- the ward
local function hasFirearm(p)
	for _, slot in pairs(ServerInventory.GetInventory(p) or {}) do
		local id = type(slot) == "table" and slot.id
		local reg = id and ItemRegistry.get(id)
		if reg and reg.isWeapon and not reg.isMelee then return true end
	end
	return false
end

-- deployed: start the raid, issue the field kit
local function onDeploy(p)
	if raid[p] then return end
	local prof = profile(p)
	if not prof then return end
	local lv = P.levelOf(prof.prog.xp)
	raid[p] = { t0 = os.clock(), xp = 0, kills = 0, heads = 0, searches = 0, collapses = 0, lvl0 = lv, lives = 0, yen = 0 }
	-- yen picked up this raid (spending doesn't count against it)
	do
		local mine, was = raid[p], tonumber(p:GetAttribute("Yen"))
		local c
		c = p:GetAttributeChangedSignal("Yen"):Connect(function()
			local v = tonumber(p:GetAttribute("Yen"))
			if raid[p] ~= mine then c:Disconnect() return end
			if v and was and v > was then mine.yen += v - was end
			was = v or was
		end)
	end
	p:SetAttribute("RaidXP", 0)
	p:SetAttribute("RaidKills", 0)
	p:SetAttribute("RaidSearches", 0)
	if PlaceConfig.matchMode() ~= "Endless" then -- the Highway has no purge clock
	p:SetAttribute("RaidStart", workspace:GetServerTimeNow())
	p:SetAttribute("RaidEndsAt", workspace:GetServerTimeNow() + (workspace:GetAttribute("MatchMode") == "Campaign" and 35 * 60 or P.RAID_TIME))
	end
	p:SetAttribute("Rookie", (prof.stats.Raids or 0) <= P.ROOKIE_RAIDS)
	task.delay(2.5, function()
		if not p.Parent then return end
		local kit = P.issue(lv)
		if not hasFirearm(p) then
			for _, e in ipairs(P.SIDEARM) do table.insert(kit, e) end
		end
		local got = give(p, kit)
		if #got > 0 then
			local names = {}
			for _, e in ipairs(got) do table.insert(names, (e[2] > 1 and (e[2] .. "x ") or "") .. e[1]) end
			fx:FireClient(p, { kind = "issue", text = table.concat(names, ", ") })
		end
	end)
end

-- a new life in the same raid (respawn): a sidearm if you have nothing to shoot with
local function onRespawn(p)
	local r = raid[p]
	if not r then return end
	r.lives += 1
	task.delay(3, function()
		if p.Parent and raid[p] and not hasFirearm(p) then
			local got = give(p, { { "Handgun", 1 }, { "Ammo9mm", 18 } })
			if #got > 0 then fx:FireClient(p, { kind = "issue", text = "Handgun, 18x Ammo9mm" }) end
		end
	end)
end

local function watch(p)
	local function check()
		if p:GetAttribute("InGame") == true and (p:GetAttribute("Mode") == "Survival" or p:GetAttribute("Mode") == "Campaign") then
			task.spawn(onDeploy, p)
		end
	end
	p:GetAttributeChangedSignal("InGame"):Connect(check)
	p:GetAttributeChangedSignal("Mode"):Connect(function()
		if p:GetAttribute("Mode") == "Extracted" then finishRaid(p, "extracted") end
		check()
	end)
	p:GetAttributeChangedSignal("IsDead"):Connect(function()
		if p:GetAttribute("IsDead") == true and raid[p] then
			raid[p].died = true
			raid[p].deaths = (raid[p].deaths or 0) + 1
			snapshot(p, "died")
		end
	end)
	p.CharacterAdded:Connect(function() if raid[p] and raid[p].died then raid[p].died = false onRespawn(p) end end)
	local lastFiles = p:GetAttribute("FilesFound")
	p:GetAttributeChangedSignal("FilesFound"):Connect(function()
		local n = p:GetAttribute("FilesFound") or 0
		if lastFiles and n > lastFiles and raid[p] then
			addXP(p, P.XP.file * (n - lastFiles), "FILE FOUND")
			bump(p, "files", n - lastFiles)
		end
		lastFiles = n
	end)
	task.spawn(function()
		for _ = 1, 120 do
			if not p.Parent then return end
			if profile(p) then check() return end
			task.wait(0.5)
		end
	end)
end
Players.PlayerAdded:Connect(watch)
for _, p in ipairs(Players:GetPlayers()) do watch(p) end

-- kills
local enemies = workspace:WaitForChild("Enemies")
local function watchEnemy(m)
	if not m:IsA("Model") then return end
	local hum = m:FindFirstChildOfClass("Humanoid") or m:WaitForChild("Humanoid", 5)
	if not hum or not hum:IsA("Humanoid") then return end
	hum.Died:Once(function()
		local uid = m:GetAttribute("LastHitBy")
		local p = type(uid) == "number" and Players:GetPlayerByUserId(uid)
		if not p or not raid[p] then return end
		local t = m:FindFirstChild("Type")
		local kind = t and t:IsA("StringValue") and t.Value or ""
		if m:GetAttribute("Boss") or m:GetAttribute("Bounty") then kind = "Boss" end
		local xp = P.XP.byType[kind] or P.XP.kill
		local why = "KILL"
		local r = raid[p]
		r.kills += 1
		p:SetAttribute("RaidKills", r.kills)
		bump(p, "kills", 1)
		if m:GetAttribute("LastHitZone") == "Head" then
			xp += P.XP.headshot
			why = "HEADSHOT"
			r.heads += 1
			bump(p, "headshots", 1)
		end
		if m:GetAttribute("LastHitKind") == "explosive" then
			xp += P.XP.explosive
			why = "BLAST KILL"
			bump(p, "blastKills", 1)
		end
		addXP(p, xp, why)
	end)
end
for _, m in ipairs(enemies:GetChildren()) do task.spawn(watchEnemy, m) end
enemies.ChildAdded:Connect(function(m) task.spawn(watchEnemy, m) end)

-- searches
hooks.ContainerSearched.Event:Connect(function(p, model)
	if typeof(p) == "Instance" and p:IsA("Player") and raid[p] then
		raid[p].searches += 1
		p:SetAttribute("RaidSearches", raid[p].searches)
		addXP(p, P.XP.search, "SEARCHED")
		bump(p, "searches", 1)
	end
end)

-- buildings brought down
hooks.BuildingCollapsed.Event:Connect(function(model, attacker)
	local cf = model and select(1, pcall(function() return model:GetPivot() end)) and model:GetPivot()
	for _, p in ipairs(Players:GetPlayers()) do
		if raid[p] then
			if p == attacker then
				raid[p].collapses += 1
				addXP(p, P.XP.collapse, "DEMOLITION")
				bump(p, "collapses", 1)
			else
				local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				if r and cf and (r.Position - cf.Position).Magnitude < 180 then
					addXP(p, P.XP.collapseNear, "BUILDING DOWN")
					if not attacker then bump(p, "collapses", 1) end -- the gunship's count for whoever saw it
				end
			end
		end
	end
end)

-- extraction
hooks:WaitForChild("PlayerExtracted").Event:Connect(function(p)
	local r = p and raid[p]
	if not r then return end
	local mins = (os.clock() - r.t0) / 60
	addXP(p, P.XP.extract + math.min(P.XP.extractMinuteCap, math.floor(mins * P.XP.extractPerMinute)), "EXTRACTED")
	bump(p, "extracts", 1)
	finishRaid(p, "extracted")
end)

-- minutes survived
task.spawn(function()
	while true do
		task.wait(60)
		for p, r in pairs(raid) do
			if p.Parent and p:GetAttribute("InGame") == true and not r.died then
				addXP(p, P.XP.minute, "SURVIVED A MINUTE")
				bump(p, "minutes", 1)
			end
		end
	end
end)

print("[ProgressionService] Active (ward) - XP, rank, contracts, field issue")
