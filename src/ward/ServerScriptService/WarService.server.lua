--!nocheck
-- WarService (ServerScriptService, match places, Dec 25 2026): the WAR mode. Does nothing unless Workspace.MatchMode = "War".
-- Two sides, places to hold or lines to take (WarConfig, markers in Workspace.WarMap), the dead in between. Soldiers of the
-- same armies (SoldierBrain) fill the places no player has taken. Spells are sealed. Nobody's real gear is loaded, used or
-- lost: InventoryService skips saves here, and this script hands out a fresh kit at every spawn.
--   Studio: Workspace attribute PlaceMode = "War", QA_WarBattle = "UnionSakura" | "FederationUnion" | "AssaultSakura"
local Players, RS, SS, SSS = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("ServerStorage"), game:GetService("ServerScriptService")
local RunService, Debris = game:GetService("RunService"), game:GetService("Debris")
local HG = RS:WaitForChild("HorrorGame")
local Modules, Remotes = HG:WaitForChild("Modules"), HG:WaitForChild("Remotes")
if not require(Modules:WaitForChild("PlaceConfig")).isMatch() then return end
local War = require(Modules:WaitForChild("WarConfig"))
local hooks = SS:WaitForChild("GameHooks")

local function remote(n) local r = Remotes:FindFirstChild(n) or Instance.new("RemoteEvent") r.Name = n r.Parent = Remotes return r end
local feedRE, fxRE, actRE = remote("WarFeed"), remote("WarFx"), remote("WarAction")
local function now() return workspace:GetServerTimeNow() end
local function flat(v) return Vector3.new(v.X, 0, v.Z) end

-- story things that have no place in a battle: switched off for the life of this server
local OFF = { "RunDirector", "CampaignService", "ExtractionService", "ExtractionKitService", "OverseerService", "EventDirector", "HarvestService", "BossService",
	"LootService", "GunshipService", "GunshipFlightService", "AllyService", "InteriorBreakerService", "ShelterDoorService", "OnboardingFunnel" }

local function start()
	local ServerInventory = require(Modules:WaitForChild("ServerInventory"))
	local SB = require(SS:WaitForChild("SoldierBrain"))
	local ArmyData = require(Modules:WaitForChild("ArmyData"))
	local Uniform = require(SS:WaitForChild("ArmyUniform"))
	local Perk = require(Modules:WaitForChild("NationPerk"))
	local RegData = require(Modules:WaitForChild("ItemRegistry"))
	local function Registry(id) return RegData.get(id) end
	print("[WarService] WAR mode")
	for _, n in ipairs(OFF) do
		local s = SSS:FindFirstChild(n)
		if s and s:IsA("BaseScript") then s.Enabled = false end
	end
	workspace:SetAttribute("HordeActive", false)
	for _, n in ipairs({ "Allies", "AllyPosts", "Items", "ExtractionPoints" }) do local f = workspace:FindFirstChild(n) if f then f:ClearAllChildren() end end
	-- the armies in their six uniforms, for the class screen
	local looks = RS:FindFirstChild("WarLooks") or Instance.new("Folder")
	looks.Name, looks.Parent = "WarLooks", RS
	local function showLooks(b)
		looks:ClearAllChildren()
		for _, side in ipairs(b.sides) do for _, army in ipairs(side) do for _, i in ipairs(War.CLASS_ORDER) do
			local t = Uniform.template(Uniform.army(army, War.CLASSES[i].look))
			if t then
				local m = t:Clone()
				for _, d in ipairs(m:GetDescendants()) do if d:IsA("BaseScript") or d:IsA("ProximityPrompt") or d:IsA("BillboardGui") then d:Destroy() end end
				m.Name = army .. "_" .. i
				m.Parent = looks
			end
		end end end
	end
	task.spawn(function() -- nothing to press [E] on but vehicles
		task.wait(2)
		for _, d in ipairs(workspace:GetDescendants()) do
			if d:IsA("ProximityPrompt") and not (workspace:FindFirstChild("Vehicles") and d:IsDescendantOf(workspace.Vehicles)) then d.Enabled = false end
		end
	end)

	---------------------------------------------------------------- the map
	local map = workspace:WaitForChild("WarMap", 20)
	if not map then warn("[WarService] no Workspace.WarMap in this place") return end
	local points = {} -- key -> { part, key, owner, v (-1 = side 1, 1 = side 2), active }
	local ground = RaycastParams.new()
	ground.FilterType, ground.RespectCanCollide = Enum.RaycastFilterType.Exclude, true
	local function floorAt(p)
		local ex = {}
		for _, n in ipairs({ "Enemies", "Allies", "Neutrals", "Vehicles", "WarFx" }) do local f = workspace:FindFirstChild(n) if f then ex[#ex + 1] = f end end
		for _, q in ipairs(Players:GetPlayers()) do if q.Character then ex[#ex + 1] = q.Character end end
		ground.FilterDescendantsInstances = ex
		local h = workspace:Raycast(p + Vector3.new(0, 6, 0), Vector3.new(0, -30, 0), ground)
		return h and h.Position or p, h
	end

	---------------------------------------------------------------- state
	local B, over = nil, true          -- the running battle
	local score, ticketsLeft, line = { 0, 0 }, 0, 1
	local endsAt = 0
	local squads = {}                  -- { sq, side, point }
	local lastArmy = { 0, 0 }
	local kills, given = {}, {}

	local function sideOf(x)
		if x:IsA("Player") then return x:GetAttribute("WarSide") end
		local p = Players:GetPlayerFromCharacter(x)
		if p then return p:GetAttribute("WarSide") end
		return x:GetAttribute("Side")
	end
	_G.TLN_War = {
		-- may this player hurt that model? (the dead: always)
		canHurt = function(att, model)
			local s = sideOf(model)
			if not s then return true end
			if (tonumber(model:GetAttribute("WarShield")) or 0) > now() or over then return false end
			return s ~= sideOf(att)
		end,
		gun = function(id, damage, range)
			local g = War.GUNS[id]
			if g then return g.damage or damage, g.range or range end
			return damage, range
		end,
	}
	_G.TLN_RoleMult = function(_, what) return what == "heal" and War.HEAL or 1 end -- lobby classes give nothing here

	local function publish()
		workspace:SetAttribute("War_Score1", math.floor(score[1]))
		workspace:SetAttribute("War_Score2", math.floor(score[2]))
		workspace:SetAttribute("War_Tickets", ticketsLeft)
		workspace:SetAttribute("War_Line", line)
		workspace:SetAttribute("War_EndsAt", endsAt)
	end
	local function activeList()
		local t = {}
		for _, k in ipairs(B and (B.kind == "hold" and { "A", "B", "C" } or { "Line" .. line }) or {}) do if points[k] then t[#t + 1] = points[k] end end
		return t
	end

	---------------------------------------------------------------- who is where
	local function people(side) -- roots of everyone alive on a side
		local t = {}
		for _, p in ipairs(Players:GetPlayers()) do
			if p:GetAttribute("WarSide") == side then
				local h, r = p.Character and p.Character:FindFirstChildOfClass("Humanoid"), p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				if h and r and h.Health > 0 then t[#t + 1] = r end
			end
		end
		for _, e in ipairs(squads) do
			if e.side == side and e.sq.alive then for _, s in ipairs(e.sq.men) do if not s.dead and s.root.Parent then t[#t + 1] = s.root end end end
		end
		return t
	end
	local function onSide(side) local n = 0 for _, p in ipairs(Players:GetPlayers()) do if p:GetAttribute("WarSide") == side then n += 1 end end return n end
	local function armyFor(side) -- players and soldiers of a side with two armies take turns
		local list = B.sides[side]
		lastArmy[side] = lastArmy[side] % #list + 1
		return list[lastArmy[side]]
	end
	-- where a side comes in
	local function entry(side)
		if B.kind == "hold" then return map:FindFirstChild("Base" .. side) end
		if side == 1 then return line > 1 and map:FindFirstChild("Line" .. (line - 1)) or map:FindFirstChild("Base1") end
		return map:FindFirstChild("Line" .. (line + 1)) or map:FindFirstChild("Base2")
	end
	local function spot(side, i, wide)
		local e = entry(side)
		local face = activeList()[1]
		local pos = e.Position
		local look = face and flat(face.part.Position - pos) or e.CFrame.LookVector
		look = look.Magnitude > 1 and look.Unit or Vector3.zAxis
		local cf = CFrame.lookAt(pos, pos + look) * CFrame.new(((i - 1) % 4 - 1.5) * (wide or 5), 0, math.floor((i - 1) / 4) * 5)
		local g = floorAt(cf.Position)
		return CFrame.lookAt(g, g + look), look
	end

	---------------------------------------------------------------- the feed and the score
	local function named(model)
		local p = Players:GetPlayerFromCharacter(model)
		return p and p.DisplayName or model:GetAttribute("Callsign") or model.Name
	end
	local function onKill(model, side)
		if over then return end
		local by = Players:GetPlayerByUserId(tonumber(model:GetAttribute("LastHitBy")) or 0)
		local tP, tS = tonumber(model:GetAttribute("LastHitStamp")) or -1, tonumber(model:GetAttribute("LastHitWhen")) or -1
		local killer, kSide
		if by and tP == -1 and tS == -1 then tP = os.clock() end -- a blade leaves no time stamp
		if by and tP >= tS and os.clock() - tP < 12 and by:GetAttribute("WarSide") ~= side then
			killer, kSide = by.DisplayName, by:GetAttribute("WarSide")
			by:SetAttribute("WarKills", (by:GetAttribute("WarKills") or 0) + 1)
			kills[by] = (kills[by] or 0) + 1
		elseif tS >= 0 and os.clock() - tS < 12 then killer, kSide = model:GetAttribute("LastHitName"), model:GetAttribute("LastHitSide") end
		feedRE:FireAllClients(killer or "THE DEAD", kSide or 0, named(model), side)
		if B.kind == "hold" then if kSide then score[kSide] += 1 end
		elseif side == 1 then ticketsLeft = math.max(0, ticketsLeft - 1) end
		publish()
	end

	---------------------------------------------------------------- soldiers
	local SPREAD = 10
	local function aimFor(side) -- which place this group goes to
		local list = activeList()
		if #list <= 1 then return list[1] end
		local best, bestS
		local home = entry(side).Position
		for _, pt in ipairs(list) do
			local n = 0
			for _, e in ipairs(squads) do if e.side == side and e.sq.alive and e.point == pt then n += 1 end end
			local s = n * 90 + flat(pt.part.Position - home).Magnitude * 0.45 + (pt.owner == side and (pt.contested and -40 or 110) or 0) + math.random() * 50
			if not bestS or s < bestS then best, bestS = pt, s end
		end
		return best
	end
	local function send(e)
		local pt = aimFor(e.side)
		if not pt or not e.sq.alive then return end
		e.point = pt
		e.sq:advance(pt.part.Position, SPREAD)
	end
	local function wave(side)
		local want = B.size[side] - onSide(side)
		local have = 0
		for _, e in ipairs(squads) do if e.side == side and e.sq.alive then have += e.sq.aliveN end end
		local n = math.min(3, want - have)
		if n < 1 or (B.kind == "assault" and side == 1 and ticketsLeft <= 0) then return end
		local army = armyFor(side)
		local at = {}
		for i = 1, n do local cf = spot(side, i + math.random(0, 3)) at[i] = cf + Vector3.new(0, 0.5, 0) end
		local sq = SB.squad({ army = army, at = at, stance = "hostile", leash = 46, offset = math.random(0, 17), side = side, hp = 100, march = 16, skill = 0.95, looks = { "Assault", "Support", "Heavy", "Assault", "Recon" },
			onMan = function(s) onKill(s.m, side) end })
		local e = { sq = sq, side = side }
		squads[#squads + 1] = e
		for _, s in ipairs(sq.men) do s.m:SetAttribute("WarShield", now() + 2.5) end
		send(e)
	end

	---------------------------------------------------------------- players
	local function hint(p, text, kind) fxRE:FireClient(p, "hint", text, kind == "locked") end
	local function class(p) return War.CLASSES[p:GetAttribute("WarClass") or ""] or War.CLASSES.Assault end
	local function give(p)
		local c = class(p)
		ServerInventory.ClearPlayer(p)
		for _, e in ipairs(c.gear) do
			local id = War.item(p:GetAttribute("WarArmy"), e[1], Registry)
			if id then ServerInventory.AddItem(p, id, e[2] or 1) end
		end
		hooks.InventoryChanged:Fire(p)
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if hum then hum.MaxHealth, hum.Health = c.hp or 100, c.hp or 100 end
	end
	local function dress(p)
		local ch = p.Character
		if not ch or not p:GetAttribute("WarArmy") then return end
		local want = Uniform.army(p:GetAttribute("WarArmy"), class(p).look)
		if ch:GetAttribute("Uniform") ~= want then Uniform.dress(p, ch, want) end
	end
	-- how many of a class a side can have (WarConfig max; the Assault has no limit)
	local function taken(side, id, but)
		local n = 0
		for _, q in ipairs(Players:GetPlayers()) do if q ~= but and q:GetAttribute("WarSide") == side and q:GetAttribute("WarClass") == id then n += 1 end end
		return n
	end
	local function free(p, side, id) local max = War.CLASSES[id] and War.CLASSES[id].max return max == nil or taken(side, id, p) < max end
	-- the calls of a class there is only one of belong to the side: another player on the same job does not start fresh
	local calls = { {}, {} }
	local function sameWait(p)
		local c, side = War.CLASSES[p:GetAttribute("WarClass") or ""], p:GetAttribute("WarSide")
		if not c or c.max ~= 1 or not calls[side] then return end
		for _, list in ipairs({ c.use, c.acts or {} }) do for _, u in ipairs(list) do if (calls[side][u.id] or 0) > now() then p:SetAttribute("WarReady_" .. u.id, calls[side][u.id]) end end end
	end
	local function join(p)
		if not B then return end
		if not p:GetAttribute("WarSide") or p:GetAttribute("WarBattle") ~= workspace:GetAttribute("War_Battle") then
			-- the emptier side, measured by its size; friends who came together stay together when it is fair
			local keep = p:GetAttribute("WarSide")
			local r1, r2 = onSide(1) / B.size[1], onSide(2) / B.size[2]
			local side = keep or (r1 < r2 and 1 or r2 < r1 and 2 or (RunService:IsStudio() and tonumber(workspace:GetAttribute("QA_WarSide"))) or math.random(1, 2))
			p:SetAttribute("WarSide", side)
			-- the same army as before if it fights here too
			local was = p:GetAttribute("WarArmy")
			p:SetAttribute("WarArmy", War.sideOf(B, was) == side and was or armyFor(side))
			p:SetAttribute("WarSideAt", now() - 1000)
			p:SetAttribute("WarBattle", workspace:GetAttribute("War_Battle"))
			p:SetAttribute("WarKills", 0)
			p:SetAttribute("WarDeaths", 0)
		end
		if not War.CLASSES[p:GetAttribute("WarClass") or ""] then p:SetAttribute("WarClass", "Assault") end
		if not free(p, p:GetAttribute("WarSide"), p:GetAttribute("WarClass")) then p:SetAttribute("WarClass", "Assault") end
	end
	local guns = { {}, {} } -- the howitzers behind each start (WarSet)
	local function placeIn(p, char)
		local root = char:WaitForChild("HumanoidRootPart", 10)
		local hum = char:WaitForChild("Humanoid", 10)
		if not root or not hum or not B then return end
		join(p)
		local side = p:GetAttribute("WarSide")
		char:SetAttribute("WarShield", now() + War.RESPAWN_SHIELD + 1.5)
		char:SetAttribute("SeenShare", Perk.of(p).seen)
		local cf = spot(side, math.random(1, 8))
		pcall(function() p:RequestStreamAroundAsync(cf.Position, 5) end)
		if not root.Parent then return end
		cf = spot(side, math.random(1, 8))
		char:PivotTo(cf + Vector3.new(0, 3.4, 0))
		root.AssemblyLinearVelocity = Vector3.zero
		task.spawn(dress, p)
		task.wait(0.25)
		give(p)
		p:SetAttribute("WarSpawnedAt", now())
	end
	local function hookChar(p, char)
		task.spawn(placeIn, p, char)
		local hum = char:WaitForChild("Humanoid", 10)
		if not hum then return end
		-- the perk of your nation: part of the damage comes back while your comrades stand next to you (Union)
		local last = hum.Health
		hum.HealthChanged:Connect(function(h)
			local lost = last - h
			last = h
			if lost < 0.5 or h <= 0 then return end
			char:SetAttribute("HurtAt", now())
			local g = Perk.of(p).guard
			if g and p:GetAttribute("PerkOn") == true then
				last = math.min(hum.MaxHealth, h + lost * g)
				hum.Health = last
			end
		end)
		hum.Died:Once(function()
			p:SetAttribute("WarDeaths", (p:GetAttribute("WarDeaths") or 0) + 1)
			ServerInventory.ClearPlayer(p)
			local tP, tS = tonumber(char:GetAttribute("LastHitStamp")) or -1, tonumber(char:GetAttribute("LastHitWhen")) or -1
			local by = Players:GetPlayerByUserId(tonumber(char:GetAttribute("LastHitBy")) or 0)
			p:SetAttribute("WarKiller", (by and tP >= tS and by.DisplayName) or (tS >= 0 and char:GetAttribute("LastHitName")) or "the dead")
			onKill(char, p:GetAttribute("WarSide"))
		end)
	end
	local function hookPlayer(p)
		join(p)
		p.CharacterAdded:Connect(function(c) hookChar(p, c) end)
		if p.Character then hookChar(p, p.Character) end
	end

	---------------------------------------------------------------- what the classes can call
	local fxFolder = workspace:FindFirstChild("WarFx") or Instance.new("Folder")
	fxFolder.Name, fxFolder.Parent = "WarFx", workspace
	local function anchor(pos)
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency, p.Size, p.Position = true, false, false, false, 1, Vector3.one, pos
		p.Parent = fxFolder
		return p
	end
	local USE = require(SS:WaitForChild("ClassActions"))({
		fx = fxRE, hint = hint,
		side = function(p) return p:GetAttribute("WarSide") end,
		people = function(p) return people(p:GetAttribute("WarSide")) end,
		foes = function(p) return people(3 - (p:GetAttribute("WarSide") or 1)) end,
		friend = function(p, m) return sideOf(m) == p:GetAttribute("WarSide") end,
		over = function() return not B or over end,
		guns = function(p) return guns[p:GetAttribute("WarSide") or 1] or {} end,
		home = function(p) local b = map:FindFirstChild("Base" .. (p:GetAttribute("WarSide") or 1)) return b and b.Position end,
		ammo = function(q)
			local t = {}
			for _, e in ipairs(class(q).gear) do
				local id = e[2] and e[1]:find("^ammo:") and War.item(q:GetAttribute("WarArmy"), e[1], Registry)
				if id then t[#t + 1] = { id, e[2] } end
			end
			return t
		end,
	})
	_G.TLN_War.blast = USE._blast
	local rides = USE._rides
	actRE.OnServerEvent:Connect(function(p, what, a, at, b, c)
		if what == "side" then
			-- which army you fight for: at the start and while you are down at once, in the field not at all
			local want = type(a) == "string" and War.sideOf(B, a) or nil
			local here = p:GetAttribute("WarSide")
			if not want or over then return end
			if want ~= here then
				if onSide(want) >= B.size[want] then hint(p, "THAT SIDE IS FULL", "locked") return end
				if p:GetAttribute("WarPicked") == workspace:GetAttribute("War_Battle") and now() - (p:GetAttribute("WarSideAt") or 0) < War.SWITCH then
					hint(p, ("WAIT %d S TO CHANGE SIDES AGAIN"):format(math.ceil(War.SWITCH - now() + p:GetAttribute("WarSideAt"))), "locked") return
				end
			end
			local ch = p.Character
			local r, h, e = ch and ch:FindFirstChild("HumanoidRootPart"), ch and ch:FindFirstChildOfClass("Humanoid"), entry(here or 1)
			local alive = r and h and h.Health > 0
			local home = alive and e and (r.Position - e.Position).Magnitude < 60
			if alive and not home and want ~= here then hint(p, "GO BACK TO YOUR START TO CHANGE SIDES", "locked") return end
			p:SetAttribute("WarPicked", workspace:GetAttribute("War_Battle"))
			if p:GetAttribute("WarArmy") == a then return end
			p:SetAttribute("WarArmy", a)
			if want ~= here then
				p:SetAttribute("WarSide", want)
				p:SetAttribute("WarSideAt", now())
				p:SetAttribute("WarKills", 0)
				kills[p] = nil
				for _, v in ipairs({ "PerkOn" }) do p:SetAttribute(v, nil) end
				local id = p:GetAttribute("WarClass") or "Assault"
				if not free(p, want, id) then p:SetAttribute("WarClass", "Assault") hint(p, War.CLASSES[id].name .. " IS TAKEN HERE", "locked") end
				sameWait(p)
			end
			if alive then task.spawn(placeIn, p, ch) end
		elseif what == "class" then
			if type(a) ~= "string" or not War.CLASSES[a] or War.CLASSES[a].off or p:GetAttribute("WarClass") == a then return end
			if not free(p, p:GetAttribute("WarSide") or 1, a) then
				local max = War.CLASSES[a].max
				hint(p, max == 1 and ("YOUR SIDE HAS ITS " .. War.CLASSES[a].name) or ("%s IS FULL, %d ARE ENOUGH"):format(War.CLASSES[a].name, max), "locked")
				return
			end
			p:SetAttribute("WarClass", a)
			sameWait(p)
			-- still at the start: change at once, else with the next life
			local r, e = p.Character and p.Character:FindFirstChild("HumanoidRootPart"), B and entry(p:GetAttribute("WarSide") or 1)
			local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			if r and e and hum and hum.Health > 0 and (r.Position - e.Position).Magnitude < 45 then
				give(p)
				task.spawn(dress, p)
				p:SetAttribute("WarSpawnedAt", now()) -- the new gun comes into your hands
			else hint(p, War.CLASSES[a].name .. " WITH YOUR NEXT LIFE", "info") end
		elseif what == "use" then
			local u = type(a) == "string" and War.ability(p:GetAttribute("WarClass"), a) or nil
			local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			if not u or not USE[u.id] or not root or not hum or hum.Health <= 0 or over then return end
			if (tonumber(p:GetAttribute("WarReady_" .. u.id)) or 0) > now() then return end
			if typeof(at) ~= "Vector3" or at ~= at or (at - root.Position).Magnitude > (class(p).acts and 900 or 420) then return end
			local why = USE[u.id](p, u.id == "mark" and at or floorAt(at), root, b, c)
			if why then if why ~= "" then hint(p, why, "locked") end return end
			local ready = now() + u.cd * (Perk.of(p).cool or 1)
			p:SetAttribute("WarReady_" .. u.id, ready)
			if class(p).max == 1 then calls[p:GetAttribute("WarSide") or 1][u.id] = ready end
		elseif what == "home" then
			local Travel = require(SS:WaitForChild("Travel"))
			local ok = Travel.toLobby(p, "leave")
			if not ok then hint(p, "Going home only works in the published game.", "locked") end
		end
	end)

	---------------------------------------------------------------- one battle
	local order = 0
	local function begin(id)
		B = War.BATTLES[id]
		showLooks(B)
		calls[1], calls[2] = {}, {}
		task.spawn(function() -- howitzers, parked tanks, wrecks
			local ok, list = pcall(function() return require(SS:WaitForChild("WarSet"))(B, map) end)
			if ok then guns = list else warn("[WarService] set: " .. tostring(list)) end
		end)
		for _, e in ipairs(squads) do e.sq:destroy() end
		for _, m in ipairs(fxFolder:GetChildren()) do m:Destroy() end
		squads, kills, score, line = {}, {}, { 0, 0 }, 1
		ticketsLeft = B.kind == "assault" and War.ASSAULT_TICKETS or 0
		endsAt = now() + (B.kind == "assault" and War.ASSAULT_TIME or War.HOLD_TIME)
		points = {}
		for _, k in ipairs(B.kind == "hold" and { "A", "B", "C" } or { "Line1", "Line2", "Line3", "Line4" }) do
			local part = map:FindFirstChild(k)
			if part then
				points[k] = { part = part, key = k, owner = B.kind == "assault" and 2 or 0, v = B.kind == "assault" and 1 or 0 }
				part:SetAttribute("Owner", points[k].owner)
				part:SetAttribute("Value", points[k].v)
				part:SetAttribute("Contested", false)
			end
		end
		workspace:SetAttribute("War_Winner", nil)
		workspace:SetAttribute("War_Battle", id)
		workspace:SetAttribute("War_State", "live")
		over = false
		publish()
		for _, p in ipairs(Players:GetPlayers()) do
			join(p)
			for _, k in ipairs(War.CLASS_ORDER) do for _, list in ipairs({ War.CLASSES[k].use, War.CLASSES[k].acts or {} }) do for _, u in ipairs(list) do p:SetAttribute("WarReady_" .. u.id, nil) end end end
			if p.Character then task.spawn(placeIn, p, p.Character) end
		end
		print("[WarService] battle: " .. id)
	end
	local function finish(winner)
		if over then return end
		over = true
		workspace:SetAttribute("War_Winner", winner)
		workspace:SetAttribute("War_State", "over")
		workspace:SetAttribute("War_EndsAt", now() + War.BREAK)
		local pay = hooks:FindFirstChild("AddYen")
		for _, p in ipairs(Players:GetPlayers()) do
			local loyal = now() - (p:GetAttribute("WarSideAt") or 0) >= War.LOYAL
			local y = (p:GetAttribute("WarSide") == winner and loyal and War.YEN.win or War.YEN.lose) + math.min(40, kills[p] or 0) * War.YEN.kill
			p:SetAttribute("WarPay", y)
			if pay then pay:Fire(p, y) end
		end
		task.wait(War.BREAK)
		order += 1
		begin(War.ORDER[(order - 1) % #War.ORDER + 1])
	end

	local function capture(dt)
		local one, two = people(1), people(2)
		for _, pt in ipairs(activeList()) do
			local c, n = pt.part.Position, { 0, 0 }
			for s, list in ipairs({ one, two }) do for _, r in ipairs(list) do if flat(r.Position - c).Magnitude < War.RADIUS and math.abs(r.Position.Y - c.Y) < 26 then n[s] += 1 end end end
			local net = math.clamp(n[2] - n[1], -3, 3)
			pt.contested = n[1] > 0 and n[2] > 0
			local was = pt.owner
			if net ~= 0 then
				pt.v = math.clamp(pt.v + net * War.CAPTURE * dt, -1, 1)
				if pt.v <= -1 then pt.owner = 1 elseif pt.v >= 1 then pt.owner = 2
				elseif (pt.owner == 1 and pt.v >= 0) or (pt.owner == 2 and pt.v <= 0) then pt.owner = B.kind == "assault" and pt.owner or 0 end
			end
			pt.part:SetAttribute("Value", math.floor(pt.v * 100 + 0.5) / 100)
			pt.part:SetAttribute("Contested", pt.contested)
			if pt.owner ~= was then
				pt.part:SetAttribute("Owner", pt.owner)
				if pt.owner ~= 0 then fxRE:FireAllClients("taken", pt.key, pt.owner) end
				if B.kind == "assault" and pt.owner == 1 then
					line += 1
					if line > 4 or not points["Line" .. line] then publish() task.spawn(finish, 1) return end
					endsAt = math.max(endsAt, now()) + War.ASSAULT_TIME * 0.8
					ticketsLeft += 25
				end
				for _, e in ipairs(squads) do send(e) end
				publish()
			end
		end
	end

	---------------------------------------------------------------- go
	local pickAt = workspace:GetAttribute("War_Pick") or (RunService:IsStudio() and workspace:GetAttribute("QA_WarBattle"))
	for i, id in ipairs(War.ORDER) do if id == pickAt then order = i - 1 end end
	order += 1
	begin(War.ORDER[order])
	Players.PlayerAdded:Connect(hookPlayer)
	for _, p in ipairs(Players:GetPlayers()) do task.spawn(hookPlayer, p) end
	Players.PlayerRemoving:Connect(function(p)
		kills[p] = nil
		if rides[p] and rides[p].Parent then rides[p]:Destroy() end
		rides[p] = nil
	end)

	-- the medic gets a new injector every so often, up to what he can carry (WarConfig refill)
	local since = {}
	task.spawn(function()
		while true do
			task.wait(1)
			for _, p in ipairs(Players:GetPlayers()) do
				local r = class(p).refill
				local h = r and p.Character and p.Character:FindFirstChildOfClass("Humanoid")
				if not h or h.Health <= 0 or (ServerInventory.GetTotalQuantity(p, r.id) or 0) >= r.max then since[p] = nil
				else
					since[p] = (since[p] or 0) + 1
					if since[p] >= r.every then
						since[p] = nil
						ServerInventory.AddItem(p, r.id, 1)
						hooks.InventoryChanged:Fire(p)
					end
				end
			end
		end
	end)
	-- perks that depend on where you stand
	task.spawn(function()
		while true do
			task.wait(0.5)
			for _, p in ipairs(Players:GetPlayers()) do
				local k = Perk.of(p)
				local ch = p.Character
				local h, r = ch and ch:FindFirstChildOfClass("Humanoid"), ch and ch:FindFirstChild("HumanoidRootPart")
				local on = nil
				if B and not over and h and r and h.Health > 0 and (k.heal or k.guard) then
					on = false
					local side = p:GetAttribute("WarSide")
					if k.guard then
						local n = 0
						for _, q in ipairs(people(side)) do if q ~= r and (q.Position - r.Position).Magnitude < k.near then n += 1 end end
						on = n >= k.mates
					else
						for _, pt in ipairs(activeList()) do if pt.owner == side and flat(pt.part.Position - r.Position).Magnitude < War.RADIUS * 1.25 then on = true end end
						if on and h.Health < h.MaxHealth and now() - (ch:GetAttribute("HurtAt") or 0) > 4 then h.Health = math.min(h.MaxHealth, h.Health + k.heal * 0.5) end
					end
				end
				if p:GetAttribute("PerkOn") ~= on then p:SetAttribute("PerkOn", on) end
			end
		end
	end)
	local tWave, tSend, tHold = 0, 0, 0
	while true do
		local dt = task.wait(0.5)
		if over then continue end
		local ok, err = pcall(function()
			capture(dt)
			if over then return end
			tWave += dt tSend += dt tHold += dt
			if tWave >= War.WAVE then
				tWave = 0
				for i = #squads, 1, -1 do if not squads[i].sq.alive then table.remove(squads, i) end end
				if not (RunService:IsStudio() and workspace:GetAttribute("QA_NoSoldiers")) then wave(1) wave(2) end
			end
			if tSend >= 12 then tSend = 0 for _, e in ipairs(squads) do if e.sq.alive and (not e.point or e.point.owner == e.side or B.kind == "assault") then send(e) end end end
			if B.kind == "hold" and tHold >= 4 then
				tHold = 0
				for _, pt in ipairs(activeList()) do if pt.owner ~= 0 and not pt.contested then score[pt.owner] += 1 end end
				publish()
			end
			if B.kind == "hold" then
				if score[1] >= War.HOLD_GOAL or score[2] >= War.HOLD_GOAL or now() > endsAt then task.spawn(finish, score[1] > score[2] and 1 or score[2] > score[1] and 2 or 0) end
			else
				if now() > endsAt and not (activeList()[1] and activeList()[1].contested) then task.spawn(finish, 2)
				elseif ticketsLeft <= 0 and #people(1) == 0 then task.spawn(finish, 2) end
			end
		end)
		if not ok then warn("[WarService] " .. tostring(err)) end
	end
end

local started = false
local function check()
	if started or workspace:GetAttribute("MatchMode") ~= "War" then return end
	started = true
	task.spawn(start)
end
workspace:GetAttributeChangedSignal("MatchMode"):Connect(check)
check()
