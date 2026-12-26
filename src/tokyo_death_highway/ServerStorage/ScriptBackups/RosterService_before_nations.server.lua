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
		g.Sub.Text = ("%s  ·  <font color=\"#%02x%02x%02x\">%s</font>"):format(title, math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5), role.name)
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
	p:SetAttribute("Role", role)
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
	return true, (on and ("Unlocked all 3 classes & 9 specialisations for " .. p.Name) or ("Restored rank locks on classes for " .. p.Name))
end

_G.TLN_AdminSetRole = function(p, rawId)
	if typeof(p) ~= "Instance" or not p:IsA("Player") then return false, "No player" end
	local q = tostring(rawId or ""):lower():gsub("[%s_%-]", "")
	local matchedId = nil
	if q ~= "" then
		for id, def in pairs(R.ROLES) do
			if id:lower() == q or def.name:lower():gsub("[%s_%-]", "") == q then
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
				if id:lower():sub(1, #q) == q or def.name:lower():gsub("[%s_%-]", ""):sub(1, #q) == q then
					matchedId = id
					break
				end
			end
		end
	end
	if not matchedId then
		return false, "Roles: Soldier, Officer, Medic, Command, DevilCleanser, ShrineMaiden, TalismanUser, Exorcist, Civilian, MartialArtist, Doctor, Engineer"
	end
	p:SetAttribute("ClassesUnlocked", true)
	cds[p] = {}
	for actId in pairs(R.ACTIONS) do
		p:SetAttribute("RoleCD_" .. actId, nil)
	end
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

---------------------------------------------------------------------------- role actions
local cds = {} -- player -> { action -> ready at (server time) }
local barricades = {} -- player -> { models }
local summons = {} -- player -> { part, model }

local function buildBarricade(p)
	local r0 = root(p)
	if not r0 then return false end
	local look = r0.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = look.Magnitude > 0.1 and look.Unit or Vector3.new(0, 0, -1)
	local hit = groundBelow(r0.Position + look * 5, charList())
	if not hit or math.abs(hit.Position.Y - (r0.Position.Y - 3)) > 4 then return false, "No footing for sandbags there." end
	local base = CFrame.lookAt(hit.Position, hit.Position + look)
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	op.FilterDescendantsInstances = charList()
	for _, x in ipairs(workspace:GetPartBoundsInBox(base * CFrame.new(0, 2.3, 0), Vector3.new(8.6, 3.6, 1.6), op)) do
		if x.CanCollide and x.Transparency < 1 then return false, "Not enough room for a wall there." end
	end
	local m = Instance.new("Model")
	m.Name = "Barricade"
	m:SetAttribute("Owner", p.UserId)
	local rnd = Random.new()
	for row = 0, 3 do
		local n = row == 3 and 3 or 4
		for i = 1, n do
			local bag = Instance.new("Part")
			bag.Name = "Bag"
			bag.Size = Vector3.new(2.15, 1.0, 1.35)
			bag.Material = Enum.Material.Fabric
			local c = 0.92 + rnd:NextNumber() * 0.14
			bag.Color = Color3.fromRGB(122 * c, 110 * c, 82 * c)
			bag.Anchored = true
			bag.CanCollide = false
			bag.CanQuery = false
			bag.CanTouch = false
			local x = (i - (n + 1) / 2) * 2.12 + (row % 2) * 0.35
			bag.CFrame = base * CFrame.new(x, 0.5 + row * 0.98, (rnd:NextNumber() - 0.5) * 0.15) * CFrame.Angles(0, math.rad(rnd:NextNumber() * 6 - 3), math.rad(rnd:NextNumber() * 4 - 2))
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Scale = Vector3.new(1, 0.95, 1)
			mesh.Parent = bag
			bag.Parent = m
		end
	end
	local col = Instance.new("Part")
	col.Name = "Collider"
	col.Size = Vector3.new(8.6, 4.2, 1.5)
	col.CFrame = base * CFrame.new(0, 2.1, 0)
	col.Transparency = 1
	col.Anchored = true
	col.CanCollide = true
	col.Parent = m
	m.PrimaryPart = col
	m.Parent = workspace
	Debris:AddItem(m, 150)
	local list = barricades[p] or {}
	barricades[p] = list
	table.insert(list, m)
	while #list > 3 do
		local old = table.remove(list, 1)
		if old and old.Parent then old:Destroy() end
	end
	return true
end

local function humveeSpot(p)
	local r0 = root(p)
	if not r0 then return end
	local look = r0.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = look.Magnitude > 0.1 and look.Unit or Vector3.new(0, 0, -1)
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	op.FilterDescendantsInstances = charList()
	for _, ang in ipairs({ 0, 90, -90, 45, -45, 180 }) do
		local dir = CFrame.Angles(0, math.rad(ang), 0):VectorToWorldSpace(look)
		for _, dist in ipairs({ 16, 24, 32 }) do
			local hit = groundBelow(r0.Position + dir * dist + Vector3.new(0, 6, 0), charList())
			if hit and math.abs(hit.Position.Y - (r0.Position.Y - 3)) < 5 then
				local box = CFrame.lookAt(hit.Position, hit.Position + dir) * CFrame.new(0, 6.5, 0)
				local clear = true
				for _, x in ipairs(workspace:GetPartBoundsInBox(box, Vector3.new(12, 10, 24), op)) do
					if x.CanCollide then clear = false break end
				end
				if clear then return hit.Position, hit.Position + dir end
			end
		end
	end
end

local ACT = {}
ACT.Focus = function(p)
	if not _G.TLN_AddHeat then return false, "No fight in you yet." end
	_G.TLN_AddHeat(p, 100)
	return true, "FOCUS - Heat full"
end
ACT.Rally = function(p)
	local list = squadNear(p, R.RALLY.radius, true)
	local untilT = now() + R.RALLY.time
	for _, q in ipairs(list) do
		q:SetAttribute("RallyUntil", untilT)
		heal(q, R.RALLY.heal)
	end
	return true, ("RALLY - %d rallied"):format(#list)
end
ACT.Triage = function(p)
	local n = 0
	for _, q in ipairs(squadNear(p, 16, true)) do
		if heal(q, 35) > 0 then n += 1 end
	end
	return true, ("TRIAGE - %d patched up"):format(n)
end
ACT.Blessing = function(p)
	local n = 0
	for _, q in ipairs(squadNear(p, 20, true)) do
		if heal(q, 25) > 0 then n += 1 end
	end
	return true, ("BLESSING - %d blessed"):format(n)
end
ACT.Resupply = function(p)
	local got = give(p, { { "AmmoRifle", 30 }, { "Ammo9mm", 24 }, { "AmmoShotgun", 6 } })
	if #got == 0 then return false, "No room in your pack for ammo." end
	return true, "RESUPPLY - ammo from the webbing"
end
ACT.Purify = function(p)
	local ok = ServerInventory.AddItem(p, "Kegare", 20)
	if not ok then return false, "No room for the Kegare. Free up a slot." end
	local ic = hooks:FindFirstChild("InventoryChanged")
	if ic then ic:Fire(p) end
	p:SetAttribute("Kegare", ServerInventory.GetTotalQuantity(p, "Kegare") or 0)
	return true, "PURIFY - +20 Kegare"
end
ACT.Barricade = function(p)
	local ok, msg = buildBarricade(p)
	if not ok then return false, msg end
	return true, "BARRICADE - sandbags down"
end
ACT.Gunship = function(p, aim)
	if workspace:GetAttribute("GunshipBusy") then return false, "Raijin 1-1 is already on station." end
	if not _G.TLN_CallGunship then return false, "No answer on the air net." end
	local r0 = root(p)
	local focus = (typeof(aim) == "Vector3" and r0 and (aim - r0.Position).Magnitude < 260) and aim or (r0 and r0.Position)
	local ok = _G.TLN_CallGunship(focus, p.DisplayName .. " (command)", { nearest = true })
	if not ok then return false, "Raijin 1-1 can't take the tasking right now." end
	return true, "RAIJIN 1-1 inbound on your mark"
end
ACT.Humvee = function(p)
	if not _G.TLN_AdminSpawnVehicle then return false, "The motor pool isn't answering." end
	local pos, face = humveeSpot(p)
	if not pos then return false, "Find open road - no room for a Humvee here." end
	local old = summons[p]
	if old then
		if old.part and old.part.Parent then old.part:Destroy() end
		if old.model and old.model.Parent then
			local seated = false
			for _, s in ipairs(old.model:GetDescendants()) do
				if (s:IsA("Seat") or s:IsA("VehicleSeat")) and s.Occupant then seated = true break end
			end
			if not seated then old.model:Destroy() end
		end
	end
	local spawns = workspace:FindFirstChild("VehicleSpawns")
	local before = {}
	for _, c in ipairs(spawns and spawns:GetChildren() or {}) do before[c] = true end
	local ok, model = pcall(_G.TLN_AdminSpawnVehicle, pos + Vector3.new(0, 1, 0), "TLN_HMV", face)
	if not ok or not model then return false, "The motor pool couldn't send one." end
	local part
	for _, c in ipairs(spawns and spawns:GetChildren() or {}) do if not before[c] then part = c end end
	summons[p] = { part = part, model = typeof(model) == "Instance" and model or nil }
	return true, "HUMVEE on the road beside you"
end

local function doAction(p, id, aim)
	local role = R.ROLES[p:GetAttribute("Role") or ""]
	local def = R.ACTIONS[id]
	if not role or not def or not table.find(role.actions, id) then return end
	if def.ward and not IS_MATCH then
		shoutFx:FireClient(p, { kind = "denied", id = id, text = "Only in the ward." })
		return
	end
	local h = hum(p)
	if not h or h.Health <= 0 or (p.Character and p.Character:GetAttribute("Downed")) then return end
	cds[p] = cds[p] or {}
	local readyAt = cds[p][id] or 0
	if now() < readyAt then
		shoutFx:FireClient(p, { kind = "denied", id = id, text = ("%s ready in %ds"):format(def.label, math.ceil(readyAt - now())) })
		return
	end
	local ok, msg = ACT[id](p, aim)
	if not ok then
		shoutFx:FireClient(p, { kind = "denied", id = id, text = msg or "Can't do that now." })
		return
	end
	cds[p][id] = now() + def.cd
	p:SetAttribute("RoleCD_" .. id, cds[p][id])
	local r0 = root(p)
	broadcast(p, { uid = p.UserId, kind = "action", id = id, text = msg, pos = r0 and r0.Position })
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
		if _G.TLN_AllyHearShout then pcall(_G.TLN_AllyHearShout, p, id, s.mark == "aim" and aim or nil) end
	elseif kind == "action" then
		doAction(p, id, aim)
	end
end)

request.OnServerInvoke = function(p, what, arg)
	local t = os.clock()
	if (lastReq[p] or 0) + 0.4 > t then return false, "Slow down." end
	lastReq[p] = t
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
		task.wait(0.3)
		tag(p)
	end)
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
	cds[p], lastShout[p], lastReq[p] = nil, nil, nil
	for _, m in ipairs(barricades[p] or {}) do if m.Parent then m:Destroy() end end
	barricades[p] = nil
	summons[p] = nil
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
		if not p.Parent then return end
		local id = p:GetAttribute("Role")
		local role = R.ROLES[id or ""]
		if not role then return end
		local names = {}
		for _, e in ipairs(R.loanList(id)) do
			if (ServerInventory.GetTotalQuantity(p, e[1]) or 0) == 0 and #give(p, { e }) > 0 then
				loaned[p] = loaned[p] or {}
				table.insert(loaned[p], e)
				table.insert(names, e[1] .. " (loan)")
			end
		end
		for _, e in ipairs(give(p, R.issueList(id))) do table.insert(names, (e[2] > 1 and (e[2] .. "x ") or "") .. e[1]) end
		if #names > 0 then hint(p, ("%s ISSUE: %s"):format(role.name, table.concat(names, ", ")), "info") end
	end)
end

-- lend something for one trip (the Marine pass): nothing happens if they already carry one
_G.TLN_Lend = function(p, id, n)
	if (ServerInventory.GetTotalQuantity(p, id) or 0) > 0 then return false end
	local e = { id, n or 1 }
	if #give(p, { e }) == 0 then return false end
	loaned[p] = loaned[p] or {}
	table.insert(loaned[p], e)
	return true
end

_G.TLN_BeforeExtract = function(p)
	local list = loaned[p]
	loaned[p] = nil
	for _, e in ipairs(list or {}) do
		if (ServerInventory.GetTotalQuantity(p, e[1]) or 0) >= e[2] then
			ServerInventory.RemoveById(p, e[1], e[2])
			hint(p, ("Armoury: %s returned. Thanks for bringing it back."):format(e[1]), "info")
		end
	end
	local ic = hooks:FindFirstChild("InventoryChanged")
	if ic and list then ic:Fire(p) end
end

local function watch(p)
	local function check()
		if p:GetAttribute("InGame") == true and (p:GetAttribute("Mode") == "Survival" or p:GetAttribute("Mode") == "Campaign") then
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
Players.PlayerRemoving:Connect(function(p) loaned[p], issued[p] = nil, nil end)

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
