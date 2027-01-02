--!nocheck
-- RosterService (server, both places) - Nov 27 2026
-- The squad layer from RoleData: squad roles (perks + role actions), the Daily Ration Drop, rank
-- nametags and the shout / emote wheel.
--   Remote RosterRequest (RemoteFunction, client -> server), Sanctuary only:
--     ("role", id)   pick a role at the Barracks duty roster        -> ok, name | message
--     ("ration")     claim today's ration at the Ration Post         -> ok, { day, text } | message
--   Remote Shout (client -> server): ("shout", shoutId, aimPos) | ("action", actionId, aimPos)
--   Remote ShoutFx (server -> clients near): { uid, id, kind = "shout" | "action" | "denied", pos, text }
--   Player attributes: Role, RationNext (ladder day a claim would be, 0 = claimed today),
--     RationStreak, RallyUntil (server time), RoleCD_<action> (server time it's ready again)
--   _G.TLN_RoleMult(player, kind): perk multiplier for gun / melee / spell / explosive / heal /
--     revive / heat / xp (MeleeServer, WeaponServer, SpellService, DestructionService, ItemUseServer,
--     DownedService, ProgressionService) = class x specialisation (RoleData.mult). Rally multiplies
--     damage on top. RoleClass attribute = the class name for the HUD.
--   _G.TLN_BeforeExtract(player): ExtractionService calls it before the carried items are saved
--     (the Soldier's loaned rifle goes back to the armoury).

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local Debris = game:GetService("Debris")

local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local PlaceConfig = require(Modules:WaitForChild("PlaceConfig"))
local R = require(Modules:WaitForChild("RoleData"))
local P = require(Modules:WaitForChild("Progression"))
local ServerInventory = require(Modules:WaitForChild("ServerInventory"))
local Perk = require(Modules:WaitForChild("NationPerk"))
local Uniform = require(SS:WaitForChild("ArmyUniform"))
local ItemReg = require(Modules:WaitForChild("ItemRegistry"))
local function getItem(id) return ItemReg.get(id) end
local wearUniform -- further down
local IS_MATCH = PlaceConfig.isMatch()

local Remotes = HG:WaitForChild("Remotes")
local function remote(name, class)
	local r = Remotes:FindFirstChild(name)
	if not r then
		r = Instance.new(class or "RemoteEvent")
		r.Name = name
		r.Parent = Remotes
	end
	return r
end
local request = remote("RosterRequest", "RemoteFunction")
local shoutRemote = remote("Shout")
local shoutFx = remote("ShoutFx")
local hintRemote = remote("GameHint")
local hooks = SS:WaitForChild("GameHooks")

local function profile(p) return _G.TLN_GetProfile and _G.TLN_GetProfile(p) end
local function dirty(p) if _G.TLN_DirtyProfile then _G.TLN_DirtyProfile(p) end end
local function now() return workspace:GetServerTimeNow() end
local function hint(p, text, kind) hintRemote:FireClient(p, text, kind or "info") end
local function root(p) return p.Character and p.Character:FindFirstChild("HumanoidRootPart") end
local function hum(p) return p.Character and p.Character:FindFirstChildOfClass("Humanoid") end
local function ext(prof)
	if type(prof.ext) ~= "table" then prof.ext = {} end
	return prof.ext
end
local function levelOf(prof) return (P.levelOf(prof and prof.prog and prof.prog.xp or 0)) end

-- items: carried in the ward, the stash in the Sanctuary
local function give(p, list)
	local got = {}
	for _, e in ipairs(list or {}) do
		local ok = false
		if not IS_MATCH then
			local sg = hooks:FindFirstChild("StashGive")
			if sg and sg:IsA("BindableFunction") then
				local s, r = pcall(function() return sg:Invoke(p, e[1], e[2]) end)
				ok = s and r ~= false
			end
		end
		if not ok then ok = ServerInventory.AddItem(p, e[1], e[2]) end
		if ok then table.insert(got, e) end
	end
	local ic = hooks:FindFirstChild("InventoryChanged")
	if ic and #got > 0 then ic:Fire(p) end
	return got
end
local function addYen(p, n)
	local h = hooks:FindFirstChild("AddYen")
	if h and n and n > 0 then h:Fire(p, n) end
end

---------------------------------------------------------------------------- nametags
local OSWALD = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
local GOTHAM_B = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold)
local GOTHAM_M = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Medium)
local TAG_DIST = IS_MATCH and 45 or 80

local function label(parent, name, font, size, color, order)
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.FontFace = font
	l.TextSize = size
	l.TextColor3 = color
	l.TextStrokeColor3 = Color3.new(0, 0, 0)
	l.TextStrokeTransparency = 0.45
	l.AutomaticSize = Enum.AutomaticSize.X
	l.Size = UDim2.fromOffset(0, size + 4)
	l.LayoutOrder = order or 0
	l.Parent = parent
	return l
end

local function tag(p)
	local char = p.Character
	local head = char and char:FindFirstChild("Head")
	if not head then return end
	local h = char:FindFirstChildOfClass("Humanoid")
	if h then h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None end
	local g = head:FindFirstChild("RankTag")
	if not g then
		g = Instance.new("BillboardGui")
		g.Name = "RankTag"
		g.Size = UDim2.fromOffset(260, 46)
		g.StudsOffset = Vector3.new(0, 2.3, 0)
		g.MaxDistance = TAG_DIST
		g.LightInfluence = 0
		g.PlayerToHideFrom = p
		g.Adornee = head
		local top = Instance.new("Frame")
		top.Name = "Top"
		top.BackgroundTransparency = 1
		top.Size = UDim2.new(1, 0, 0, 24)
		top.Parent = g
		local lay = Instance.new("UIListLayout")
		lay.FillDirection = Enum.FillDirection.Horizontal
		lay.HorizontalAlignment = Enum.HorizontalAlignment.Center
		lay.VerticalAlignment = Enum.VerticalAlignment.Center
		lay.Padding = UDim.new(0, 6)
		lay.SortOrder = Enum.SortOrder.LayoutOrder
		lay.Parent = top
		-- the level in a key cap (the UI kit's [E] look)
		local cap = Instance.new("Frame")
		cap.Name = "Cap"
		cap.BackgroundColor3 = Color3.fromRGB(18, 18, 18)
		cap.BackgroundTransparency = 0.1
		cap.AutomaticSize = Enum.AutomaticSize.X
		cap.Size = UDim2.fromOffset(22, 20)
		cap.LayoutOrder = 1
		cap.Parent = top
		local st = Instance.new("UIStroke")
		st.Color = Color3.fromRGB(160, 160, 160)
		st.Thickness = 1
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		st.Parent = cap
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 4)
		pad.PaddingRight = UDim.new(0, 4)
		pad.Parent = cap
		local lv = label(cap, "Level", OSWALD, 15, Color3.fromRGB(255, 196, 70), 1)
		lv.Size = UDim2.fromOffset(0, 20)
		lv.TextStrokeTransparency = 1
		label(top, "PlayerName", GOTHAM_B, 15, Color3.fromRGB(232, 224, 210), 2)
		local sub = label(g, "Sub", GOTHAM_M, 11, Color3.fromRGB(180, 176, 168), 0)
		sub.AutomaticSize = Enum.AutomaticSize.None
		sub.Size = UDim2.new(1, 0, 0, 16)
		sub.Position = UDim2.fromOffset(0, 26)
		sub.TextXAlignment = Enum.TextXAlignment.Center
		sub.RichText = true
		g.Parent = head
	end
	local lvn = p:GetAttribute("Rank") or 1
	local role = R.ROLES[p:GetAttribute("Role") or ""]
	g.Top.Cap.Level.Text = tostring(lvn)
	g.Top.PlayerName.Text = p.DisplayName
	local title = p:GetAttribute("RankTitle") or P.title(lvn)
	if role then
		local c = role.color
		g.Sub.Text = ("%s  ·  <font color=\"#%02x%02x%02x\">%s</font>"):format(title, math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5), role.full or role.name)
	else
		g.Sub.Text = title
	end
end

---------------------------------------------------------------------------- publish
local function publish(p)
	local prof = profile(p)
	if not prof then return end
	local e = ext(prof)
	local forceClasses = e.classesUnlocked == true or p:GetAttribute("ClassesUnlocked") == true
	p:SetAttribute("ClassesUnlocked", forceClasses)
	local role = R.resolve(e.role) or R.DEFAULT
	if not R.unlocked(role, levelOf(prof), forceClasses) then role = R.baseOf(role) end -- a locked specialisation: back to its class
	local cls = R.classOf(role)
	p:SetAttribute("RoleClass", cls and cls.name or nil)
	p:SetAttribute("Nation", R.ROLES[role].nation)
	p:SetAttribute("UniformOn", e.noUniform ~= true)
	p:SetAttribute("Role", role)
	if wearUniform then task.spawn(wearUniform, p) end
	local r = type(e.ration) == "table" and e.ration or {}
	p:SetAttribute("RationNext", R.nextStreak(r, P.today()) or 0)
	p:SetAttribute("RationStreak", tonumber(r.streak) or 0)
	if not IS_MATCH then p:SetAttribute("Rested", e.rested == true) end -- the ward sets it at deployment
	tag(p)
end

---------------------------------------------------------------------------- perks
_G.TLN_RoleMult = function(p, kind)
	if typeof(p) ~= "Instance" or not p:IsA("Player") then return 1 end
	local m = R.mult(p:GetAttribute("Role"), kind) -- class x specialisation
	if kind == "gun" or kind == "melee" or kind == "spell" or kind == "explosive" then
		local ru = p:GetAttribute("RallyUntil")
		if type(ru) == "number" and ru > now() then m *= R.RALLY.mult end
		local fu = kind == "melee" and p:GetAttribute("FocusUntil")
		if type(fu) == "number" and fu > now() then m *= 1.35 end
	end
	return m
end

_G.TLN_AdminUnlockClasses = function(p, enabled)
	if typeof(p) ~= "Instance" or not p:IsA("Player") then return false, "No player" end
	local on = (enabled ~= false)
	p:SetAttribute("ClassesUnlocked", on)
	local prof = profile(p)
	if prof then
		ext(prof).classesUnlocked = on
		dirty(p)
		publish(p)
	end
	return true, (on and ("Unlocked every class for " .. p.Name) or ("Restored rank locks on classes for " .. p.Name))
end

_G.TLN_AdminSetRole = function(p, rawId)
	if typeof(p) ~= "Instance" or not p:IsA("Player") then return false, "No player" end
	local q = tostring(rawId or ""):lower():gsub("[%s_%-]", "")
	local matchedId = nil
	if q ~= "" then
		for id, def in pairs(R.ROLES) do
			if id:lower():gsub("_", "") == q or (def.full or def.name):lower():gsub("[%s_%-]", "") == q then
				matchedId = id
				break
			end
		end
		if not matchedId then
			for al, id in pairs(R.ALIASES) do
				if al:lower() == q and R.ROLES[id] then
					matchedId = id
					break
				end
			end
		end
		if not matchedId then
			for id, def in pairs(R.ROLES) do
				if id:lower():gsub("_", ""):sub(1, #q) == q or (def.full or def.name):lower():gsub("[%s_%-]", ""):sub(1, #q) == q then
					matchedId = id
					break
				end
			end
		end
	end
	if not matchedId then
		return false, "Nation and class, like SakuraAssault, UnionRecon, JadeMedic. Yomikawa: Civilian, DevilCleanser, ShrineMaiden, MartialArtist, TalismanUser, Doctor, Exorcist"
	end
	p:SetAttribute("ClassesUnlocked", true)
	local prof = profile(p)
	if prof then
		local e = ext(prof)
		e.classesUnlocked = true
		e.role = matchedId
		dirty(p)
		publish(p)
	else
		local cls = R.classOf(matchedId)
		p:SetAttribute("RoleClass", cls and cls.name or nil)
		p:SetAttribute("Role", matchedId)
		tag(p)
	end
	local cls = R.classOf(matchedId)
	return true, ("Assigned %s -> %s (%s)"):format(p.Name, R.ROLES[matchedId].name, cls and cls.name or "")
end

---------------------------------------------------------------------------- the ration
local function claimRation(p)
	local prof = profile(p)
	if not prof then return false, "Your record isn't loaded yet." end
	local e = ext(prof)
	local today = P.today()
	local day = R.nextStreak(e.ration, today)
	if not day then return false, "Today's ration is already drawn. Come back tomorrow." end
	local rw = R.RATION[day]
	e.ration = { day = today, streak = day }
	dirty(p)
	give(p, rw.items)
	addYen(p, rw.yen)
	publish(p)
	return true, { day = day, text = rw.text }
end

---------------------------------------------------------------------------- squad helpers
local function squadNear(p, radius, includeSelf)
	local list = {}
	local r0 = root(p)
	if not r0 then return list end
	for _, q in ipairs(Players:GetPlayers()) do
		if q ~= p or includeSelf then
			local r, h = root(q), hum(q)
			if r and h and h.Health > 0 and q:GetAttribute("Boarded") ~= true and (r.Position - r0.Position).Magnitude <= radius then
				table.insert(list, q)
			end
		end
	end
	return list
end

local function heal(q, n)
	local h = hum(q)
	if not h or h.Health <= 0 or (q.Character and q.Character:GetAttribute("Downed")) then return 0 end
	local before = h.Health
	h.Health = math.min(h.MaxHealth, h.Health + n)
	return h.Health - before
end

local function broadcast(from, msg)
	local r0 = root(from)
	for _, q in ipairs(Players:GetPlayers()) do
		local r = root(q)
		if q == from or (r0 and r and (r.Position - r0.Position).Magnitude <= R.SHOUT_RANGE) then shoutFx:FireClient(q, msg) end
	end
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true
local function groundBelow(pos, exclude)
	groundParams.FilterDescendantsInstances = exclude or {}
	return workspace:Raycast(pos + Vector3.new(0, 4, 0), Vector3.new(0, -14, 0), groundParams)
end
local function charList()
	local t = {}
	for _, q in ipairs(Players:GetPlayers()) do if q.Character then table.insert(t, q.Character) end end
	local en = workspace:FindFirstChild("Enemies")
	if en then table.insert(t, en) end
	return t
end

---------------------------------------------------------------------------- the tools of a class: two keys and the binoculars
-- (Dec 25 2026) the same functions as the WAR mode (ServerStorage.ClassActions). The WAR mode has its own door (WarService).
local fxRE, actRE = remote("WarFx"), remote("WarAction")
local function inWar() return workspace:GetAttribute("MatchMode") == "War" end
local function fxHint(p, t, bad) fxRE:FireClient(p, "hint", t, bad == true) end
local function alive(m)
	local h, r = m and m:FindFirstChildOfClass("Humanoid"), m and m:FindFirstChild("HumanoidRootPart")
	return h and r and h.Health > 0 and r or nil
end
local function friends() -- everyone who is with you: players out there and the people of the Sanctuary
	local t = {}
	for _, q in ipairs(Players:GetPlayers()) do if q:GetAttribute("InGame") == true then t[#t + 1] = alive(q.Character) end end
	local f = workspace:FindFirstChild("Allies")
	for _, m in ipairs(f and f:GetChildren() or {}) do t[#t + 1] = alive(m) end
	return t
end
local function foes()
	local t = {}
	local f = workspace:FindFirstChild("Enemies")
	for _, m in ipairs(f and f:GetChildren() or {}) do t[#t + 1] = alive(m) end
	return t
end
local USE = {}
if IS_MATCH then
	USE = require(SS:WaitForChild("ClassActions"))({
		fx = fxRE, hint = fxHint, hurt = 30, buildTime = 240,
		side = function() return 1 end,
		people = friends, foes = foes,
		friend = function(_, m) return Players:GetPlayerFromCharacter(m) ~= nil or (workspace:FindFirstChild("Allies") ~= nil and m:IsDescendantOf(workspace.Allies)) end,
		over = function() return false end,
		ammo = function(q) -- bullets only, never a shell for the launcher (WarConfig.NO_REFILL)
			local t, has = {}, {}
			for _, e in ipairs(R.issueList(q:GetAttribute("Role"), getItem)) do if e[1]:find("^Ammo") and not has[e[1] ] then has[e[1] ] = true t[#t + 1] = e end end
			for _, e in ipairs({ { "AmmoRifle", 90 }, { "Ammo9mm", 60 }, { "AmmoShotgun", 16 } }) do if not has[e[1] ] then t[#t + 1] = e end end
			return t
		end,
	})
	-- the truck of the Highway counts as well: a hammer brings some of its body back (a dead engine needs a repair kit)
	local wrench = USE.repair
	USE.repair = function(p, at, r0, what)
		local hp, max = typeof(what) == "Instance" and what:GetAttribute("HullHP"), typeof(what) == "Instance" and tonumber(what:GetAttribute("HullMax"))
		if not hp then return wrench(p, at, r0, what) end
		local api = hooks:FindFirstChild("ConvoyServiceAPI")
		if not api or not max then return "NOTHING TO REPAIR" end
		if (what:GetPivot().Position - r0.Position).Magnitude > 28 then return "TOO FAR" end
		if hp <= 0 then return "THE ENGINE IS DEAD. IT NEEDS A REPAIR KIT" end
		if hp >= max then return "IT IS WHOLE" end
		pcall(function() api:Invoke("DamageHull", -math.min(max - hp, 60)) end)
	end
end
_G.TLN_ClassUse = IS_MATCH and USE or nil -- (SoldierMind: smoke by order)
local ACT = {}
function ACT.focus(p)
	p:SetAttribute("FocusUntil", now() + 12)
	return true, "FOCUSED. HIT THEM"
end
function ACT.rally(p)
	local list = squadNear(p, R.RALLY.radius, true)
	for _, q in ipairs(list) do
		q:SetAttribute("RallyUntil", now() + R.RALLY.time)
		heal(q, R.RALLY.heal)
	end
	return true, ("%d RALLIED"):format(#list)
end
function ACT.blessing(p)
	local n = 0
	for _, q in ipairs(squadNear(p, 20, true)) do if heal(q, 30) > 0 then n += 1 end end
	if n == 0 then return false, "NOBODY IS HURT" end
	return true, ("%d BLESSED"):format(n)
end
function ACT.purify(p)
	if not ServerInventory.AddItem(p, "Kegare", 20) then return false, "NO ROOM FOR THE KEGARE" end
	local ic = hooks:FindFirstChild("InventoryChanged")
	if ic then ic:Fire(p) end
	p:SetAttribute("Kegare", ServerInventory.GetTotalQuantity(p, "Kegare") or 0)
	return true, "+20 KEGARE"
end
local lastUse = {}
actRE.OnServerEvent:Connect(function(p, what, id, at, b, c)
	if what ~= "use" or type(id) ~= "string" or #id > 20 or inWar() or not IS_MATCH then return end
	if (lastUse[p] or 0) + 0.15 > os.clock() then return end
	lastUse[p] = os.clock()
	local u = R.ability(p:GetAttribute("Role"), id)
	local r0, h = root(p), hum(p)
	if not u or not r0 or not h or h.Health <= 0 or p:GetAttribute("InGame") ~= true or p.Character:GetAttribute("Downed") == true then return end
	if (tonumber(p:GetAttribute("WarReady_" .. id)) or 0) > now() then return end
	if typeof(at) ~= "Vector3" or at ~= at or (at - r0.Position).Magnitude > 900 then return end
	local why, good
	if ACT[id] then
		local ok, msg = ACT[id](p)
		if ok then good = msg else why = msg or "" end
	elseif USE[id] then why = USE[id](p, id == "mark" and at or USE._floor(at), r0, b, c)
	else return end
	if why then if why ~= "" then fxHint(p, why, true) end return end
	p:SetAttribute("WarReady_" .. id, now() + u.cd * (Perk.of(p).cool or 1))
	if good then fxHint(p, good, false) end
end)
Players.PlayerRemoving:Connect(function(p)
	lastUse[p] = nil
	local car = USE._rides and USE._rides[p]
	if car then USE._rides[p] = nil if car.Parent then car:Destroy() end end
end)

---------------------------------------------------------------------------- the uniform
-- a soldier of a nation wears it, in the lobby and out there; the townspeople and whoever switched it off keep their own clothes
wearUniform = function(p)
	if inWar() then return end
	local ch = p.Character
	if not ch then return end
	local role = R.ROLES[p:GetAttribute("Role") or ""]
	local want = role and role.army and p:GetAttribute("UniformOn") ~= false and Uniform.army(role.army, role.look) or nil
	if want and not Uniform.template(want) then want = nil end
	if ch:GetAttribute("Uniform") == want then return end
	if want then Uniform.dress(p, ch, want) else Uniform.off(ch) end
end
-- the seven people on the cards of a nation, made when somebody opens it for the first time
local shown = {}
local function showNation(key, p)
	local n = R.CLASSES[key]
	if n and not n.army then -- the townspeople: you, in your own clothes
		local looks = RS:FindFirstChild("WarLooks") or Instance.new("Folder")
		looks.Name, looks.Parent = "WarLooks", RS
		local name = "Own_" .. p.UserId
		if looks:FindFirstChild(name) then return end
		local ok, m = pcall(function() return Players:CreateHumanoidModelFromDescription(Players:GetHumanoidDescriptionFromUserId(math.max(1, p.UserId)), Enum.HumanoidRigType.R15) end)
		if not ok or not m or not p.Parent or looks:FindFirstChild(name) then return end
		for _, d in ipairs(m:GetDescendants()) do if d:IsA("BaseScript") then d:Destroy() elseif d:IsA("BasePart") then d.CastShadow = false end end
		m.Name = name
		m.Parent = looks
		p.Destroying:Once(function() m:Destroy() end)
		return
	end
	if not n or shown[key] then return end
	shown[key] = true
	local looks = RS:FindFirstChild("WarLooks") or Instance.new("Folder")
	looks.Name, looks.Parent = "WarLooks", RS
	for _, id in ipairs(n.roles) do
		local role = R.ROLES[id]
		local t = Uniform.template(Uniform.army(role.army, role.look))
		if t and not looks:FindFirstChild(role.army .. "_" .. role.look) then
			local m = t:Clone()
			for _, d in ipairs(m:GetDescendants()) do if d:IsA("BaseScript") or d:IsA("ProximityPrompt") or d:IsA("BillboardGui") then d:Destroy() end end
			m.Name = role.army .. "_" .. role.look
			m.Parent = looks
			task.wait()
		end
	end
end

---------------------------------------------------------------------------- the perk of your nation and of your class, on the body
local function hookBody(p, char)
	local h = char:WaitForChild("Humanoid", 10)
	if not h then return end
	local function eyes() -- how far away enemies notice you
		if inWar() then return end
		local role = R.ROLES[p:GetAttribute("Role") or ""]
		local k = (Perk.of(p).seen or 1) * (role and role.seen or 1)
		char:SetAttribute("SeenShare", k < 1 and k or nil)
	end
	eyes()
	local conn = p:GetAttributeChangedSignal("Role"):Connect(eyes)
	char.Destroying:Once(function() conn:Disconnect() end)
	if not IS_MATCH then return end
	local last = h.Health
	h.HealthChanged:Connect(function(v)
		local lost = last - v
		last = v
		if inWar() or lost < 0.5 or v <= 0 then return end
		char:SetAttribute("HurtAt", now())
		local role = R.ROLES[p:GetAttribute("Role") or ""]
		local g = (role and role.guard or 0) + (p:GetAttribute("PerkOn") == true and Perk.of(p).guard or 0)
		if g > 0 then
			last = math.min(h.MaxHealth, v + lost * g)
			h.Health = last
		end
	end)
end
if IS_MATCH then
	task.spawn(function()
		while true do
			task.wait(0.5)
			if inWar() then continue end
			for _, p in ipairs(Players:GetPlayers()) do
				local k, on = Perk.of(p), nil
				local h, r = hum(p), root(p)
				if (k.heal or k.guard) and h and r and h.Health > 0 and p:GetAttribute("InGame") == true and p.Character:GetAttribute("Downed") ~= true then
					on = false
					if k.guard then
						for _, q in ipairs(friends()) do if q ~= r and (q.Position - r.Position).Magnitude < k.near then on = true break end end
					elseif h.Health < h.MaxHealth * 0.6 and now() - (p.Character:GetAttribute("HurtAt") or 0) > 8 then
						on = true
						h.Health = math.min(h.MaxHealth * 0.6, h.Health + k.heal * 0.25)
					end
				end
				if p:GetAttribute("PerkOn") ~= on then p:SetAttribute("PerkOn", on) end
			end
		end
	end)
end

---------------------------------------------------------------------------- remotes
local lastShout, lastReq = {}, {}
shoutRemote.OnServerEvent:Connect(function(p, kind, id, aim)
	if type(kind) ~= "string" or type(id) ~= "string" or #id > 24 then return end
	local t = os.clock()
	if (lastShout[p] or 0) + 0.6 > t then return end
	lastShout[p] = t
	local r0, h = root(p), hum(p)
	if not r0 or not h or h.Health <= 0 or p:GetAttribute("Boarded") == true then return end
	if typeof(aim) ~= "Vector3" or aim ~= aim or (aim - r0.Position).Magnitude > 600 then aim = nil end
	if kind == "shout" then
		local s = R.SHOUT_BY_ID[id]
		if not s then return end
		local pos = (s.mark == "aim" and aim) or r0.Position
		broadcast(p, { uid = p.UserId, kind = "shout", id = id, pos = pos })
		-- allies within earshot answer (AllyService, Nov 28 2026)
		local at = (id == "Point" or id == "Ride" or s.aim) and aim or nil
		local ok, heard = false, false
		if _G.TLN_SoldierHearShout then ok, heard = pcall(_G.TLN_SoldierHearShout, p, id, at) if not ok then warn("[RosterService] soldiers: " .. tostring(heard)) end end
		if not (ok and heard == true) and _G.TLN_AllyHearShout then local ok2, err = pcall(_G.TLN_AllyHearShout, p, id, at) if not ok2 then warn("[RosterService] allies: " .. tostring(err)) end end
	end
end)

request.OnServerInvoke = function(p, what, arg)
	local t = os.clock()
	if what ~= "looks" then
		if (lastReq[p] or 0) + 0.3 > t then return false, "Slow down." end
		lastReq[p] = t
	end
	if what == "role" then
		if IS_MATCH then return false, "Pick your role at the Barracks in the Sanctuary." end
		if not R.valid(arg) then return false, "Unknown role." end
		local prof = profile(p)
		if not prof then return false, "Your record isn't loaded yet." end
		local def = R.ROLES[arg]
		local e = ext(prof)
		if not (e.classesUnlocked == true or p:GetAttribute("ClassesUnlocked") == true) and levelOf(prof) < (def.rank or 1) then
			return false, ("Reach Survivor Rank %d to serve as %s."):format(def.rank, def.name)
		end
		e.role = arg
		dirty(p)
		publish(p)
		return true, def.name
	elseif what == "looks" then
		if type(arg) == "string" then showNation(arg, p) end
		return true
	elseif what == "uniform" then
		local prof = profile(p)
		if not prof then return false, "Your record isn't loaded yet." end
		ext(prof).noUniform = arg ~= true or nil
		dirty(p)
		publish(p)
		return true
	elseif what == "ration" then
		if IS_MATCH then return false, "Rations are drawn at the Sanctuary." end
		return claimRation(p)
	end
	return false, "?"
end

---------------------------------------------------------------------------- joining
local function onJoin(p)
	for _ = 1, 120 do
		if not p.Parent then return end
		if profile(p) then break end
		task.wait(0.5)
	end
	publish(p)
	p.CharacterAdded:Connect(function(char)
		char:WaitForChild("Head", 10)
		task.spawn(hookBody, p, char)
		task.spawn(wearUniform, p)
		task.wait(0.3)
		tag(p)
	end)
	if p.Character then task.spawn(hookBody, p, p.Character) end
	for _, a in ipairs({ "Rank", "RankTitle", "Role" }) do
		p:GetAttributeChangedSignal(a):Connect(function() tag(p) end)
	end
	if p.Character then tag(p) end
	if not IS_MATCH and (p:GetAttribute("RationNext") or 0) > 0 then
		task.delay(14, function()
			if p.Parent and (p:GetAttribute("RationNext") or 0) > 0 then
				hint(p, ("DAILY RATION READY - day %d of 7 at the Ration Post"):format(p:GetAttribute("RationNext")), "info")
			end
		end)
	end
end
Players.PlayerAdded:Connect(onJoin)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(onJoin, p) end

Players.PlayerRemoving:Connect(function(p)
	lastShout[p], lastReq[p] = nil, nil
end)

if not IS_MATCH then
	-- the campfire: sit by it for a while and the next raid pays 10% more XP (ProgressionService)
	local REST_TIME = 45
	local function watchSeat(seat)
		local token = 0
		seat:GetPropertyChangedSignal("Occupant"):Connect(function()
			token += 1
			local my = token
			local occ = seat.Occupant
			local p = occ and Players:GetPlayerFromCharacter(occ.Parent)
			if not p or p:GetAttribute("Rested") == true then return end
			hint(p, ("Warm hands, quiet talk. Stay a while (%ds) to feel RESTED."):format(REST_TIME), "info")
			task.delay(REST_TIME, function()
				if token ~= my or seat.Occupant ~= occ or not p.Parent then return end
				local prof = profile(p)
				if not prof then return end
				ext(prof).rested = true
				dirty(p)
				p:SetAttribute("Rested", true)
				hint(p, "RESTED - your next raid earns +10% XP", "info")
			end)
		end)
	end
	task.spawn(function()
		local plaza = workspace:WaitForChild("Lobby"):WaitForChild("Plaza", 30)
		local fire = plaza and plaza:WaitForChild("Campfire", 10)
		for _, s in ipairs(fire and fire:GetDescendants() or {}) do
			if s:IsA("Seat") and s:GetAttribute("Campfire") then watchSeat(s) end
		end
	end)
	print("[RosterService] Active (lobby) - roles, daily ration, nametags, shouts, campfire")
	return
end

---------------------------------------------------------------------------- the ward: field issue, loans, the Doctor's aura
local loaned = {} -- player -> { { id, n } }
local issued = {} -- player -> true once this raid's issue went out
local kitOf = {} -- player -> { { id, how many he got, how many were his own } }: what he did not use goes back

local function bagReady(p) -- InventoryService says when the saved bag is in
	local t0 = os.clock()
	while p.Parent and p:GetAttribute("BagLoaded") ~= true and os.clock() - t0 < 45 do task.wait(0.25) end
end

local function onDeploy(p)
	if issued[p] then return end
	issued[p] = true
	-- rested at the campfire: this raid's XP +10% (the attribute stays for the raid; the save forgets it)
	local prof = profile(p)
	if prof and ext(prof).rested then
		ext(prof).rested = nil
		dirty(p)
		p:SetAttribute("Rested", true)
	end
	task.delay(3.2, function()
		bagReady(p)
		if not p.Parent then return end
		local id = p:GetAttribute("Role")
		local role = R.ROLES[id or ""]
		if not role then return end
		local names = {}
		for _, e in ipairs(R.loanList(id, getItem)) do
			if (ServerInventory.GetTotalQuantity(p, e[1]) or 0) == 0 and #give(p, { e }) > 0 then
				loaned[p] = loaned[p] or {}
				table.insert(loaned[p], e)
				table.insert(names, ((getItem(e[1]) or {}).name or e[1]) .. " (on loan)")
			end
		end
		local kit, order = {}, {}
		for _, e in ipairs(R.issueList(id, getItem)) do
			if not kit[e[1] ] then kit[e[1] ] = { e[1], 0, ServerInventory.GetTotalQuantity(p, e[1]) or 0 } table.insert(order, kit[e[1] ]) end
			kit[e[1] ][2] += e[2]
		end
		kitOf[p] = order
		for _, e in ipairs(give(p, R.issueList(id, getItem))) do table.insert(names, (e[2] > 1 and (e[2] .. "x ") or "") .. ((getItem(e[1]) or {}).name or e[1])) end
		if #names > 0 then hint(p, role.army and (role.full .. ": your gear is with you") or ("%s: %s"):format(role.full or role.name, table.concat(names, ", ")), "info") end
	end)
end

-- lend something for one trip (the Marine pass): nothing happens if they already carry one
_G.TLN_Lend = function(p, id, n)
	bagReady(p)
	if (ServerInventory.GetTotalQuantity(p, id) or 0) > 0 then return false end
	local e = { id, n or 1 }
	if #give(p, { e }) == 0 then return false end
	loaned[p] = loaned[p] or {}
	table.insert(loaned[p], e)
	return true
end

_G.TLN_BeforeExtract = function(p)
	local kit = kitOf[p]
	kitOf[p] = nil
	for _, k in ipairs(kit or {}) do
		local back = math.clamp((ServerInventory.GetTotalQuantity(p, k[1]) or 0) - k[3], 0, k[2])
		if back > 0 then ServerInventory.RemoveById(p, k[1], back) end
	end
	local list = loaned[p]
	loaned[p] = nil
	for _, e in ipairs(list or {}) do
		if (ServerInventory.GetTotalQuantity(p, e[1]) or 0) >= e[2] then
			ServerInventory.RemoveById(p, e[1], e[2])
			hint(p, ("%s went back to the armoury."):format((getItem(e[1]) or {}).name or e[1]), "info")
		end
	end
	local ic = hooks:FindFirstChild("InventoryChanged")
	if ic and (list or kit) then ic:Fire(p) end
end

local function watch(p)
	local function check()
		if p:GetAttribute("InGame") == true and not inWar() then
			task.spawn(onDeploy, p)
		end
	end
	p:GetAttributeChangedSignal("InGame"):Connect(check)
	p:GetAttributeChangedSignal("Mode"):Connect(check)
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
Players.PlayerRemoving:Connect(function(p) loaned[p], issued[p], kitOf[p] = nil, nil, nil end)

-- the medic gets a new injector every so often, up to what he can carry (the same as in the WAR mode)
task.spawn(function()
	local since = {}
	while true do
		task.wait(1)
		if inWar() then continue end
		for _, p in ipairs(Players:GetPlayers()) do
			local role = R.ROLES[p:GetAttribute("Role") or ""]
			local r, h = role and role.refill, hum(p)
			if not r or not issued[p] or p:GetAttribute("InGame") ~= true or not h or h.Health <= 0 or (ServerInventory.GetTotalQuantity(p, r.id) or 0) >= r.max then since[p] = nil
			else
				since[p] = (since[p] or 0) + 1
				if since[p] >= r.every then
					since[p] = nil
					if ServerInventory.AddItem(p, r.id, 1) then local ic = hooks:FindFirstChild("InventoryChanged") if ic then ic:Fire(p) end end
				end
			end
		end
	end
end)

-- the Doctor's aura: squadmates near a Doctor regenerate
task.spawn(function()
	while true do
		task.wait(1)
		for _, d in ipairs(Players:GetPlayers()) do
			local role = R.ROLES[d:GetAttribute("Role") or ""]
			if role and role.aura and d:GetAttribute("InGame") == true then
				local h = hum(d)
				if h and h.Health > 0 and not (d.Character and d.Character:GetAttribute("Downed")) then
					for _, q in ipairs(squadNear(d, role.aura.radius, false)) do heal(q, role.aura.hps) end
				end
			end
		end
	end
end)

print("[RosterService] Active (ward) - roles, perks, field issue, shouts")

-- (store 1) Dec 24 2026: new passes, emblems

-- (nations 1) Dec 25 2026

-- (bag 1) Dec 25 2026

-- (calls 1) Dec 25 2026

-- (no heat 1) Dec 26 2026

-- (kit 1) Dec 26 2026

-- (orders 2) Jan 1 2027
