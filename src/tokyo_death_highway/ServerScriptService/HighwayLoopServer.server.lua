--!nocheck
-- HighwayLoopServer (ServerScriptService, Tokoyo Death Highway only, Dec 24 2026)
-- Runs the time loop: start, tunnel, death, the last stand and the way out. What stands on the road: HighwayStage.
--   workspace.Loop_N, Loop_Helped "kenta,taka", Loop_Goal / Loop_Sub (what to do now), Loop_TimerEnds, Loop_Left (km to the tunnel)
--   Remotes.HighwayLoop: "fade" {reason}, "wake" {n, open, news, again, notes}, "helped" {id, text, n, all}, "flash", "end" {id, yen, first, have}
--   _G.TLN_RoadEnding(p, id) one player's ending (RoadEndings), _G.TLN_RoadReset(p) the Respawn button
local Players, RS, SS, RunService = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("ServerStorage"), game:GetService("RunService")
local HG = RS:WaitForChild("HorrorGame")
local Modules, Remotes = HG:WaitForChild("Modules"), HG:WaitForChild("Remotes")
local PlaceConfig = require(Modules:WaitForChild("PlaceConfig"))
if PlaceConfig.matchMode() ~= "Endless" and workspace:GetAttribute("PlaceMode") ~= "Endless" then return end
local Loop = require(Modules:WaitForChild("HighwayLoop"))
if not Loop.on() then return end
local Cfg = require(Modules:WaitForChild("HighwayConfig"))
local S = require(SS:WaitForChild("HighwayStage"))
local Ends = require(Modules:WaitForChild("RoadEndings"))
local Notes = require(SS:WaitForChild("RoadFiles"))
local rem = Remotes:FindFirstChild("HighwayLoop") or Instance.new("RemoteEvent")
rem.Name = "HighwayLoop"
rem.Parent = Remotes
S.remote = rem
S.publish()
local hooks = SS:WaitForChild("GameHooks")
local rebuild = hooks:WaitForChild("HighwayLoopRebuild", 60)
local startEv = hooks:FindFirstChild("HighwayLoopStart") or Instance.new("BindableEvent")
startEv.Name = "HighwayLoopStart"
startEv.Parent = hooks
local G = Cfg.GROUND_Y
local busy, won = false, false
local truckHome

local function truck() return S.api("GetHMV") end
local function eachPlayer(f) for _, p in ipairs(Players:GetPlayers()) do task.spawn(f, p) end end
local function body(p)
	local c = p.Character
	local h, r = c and c:FindFirstChildOfClass("Humanoid"), c and c:FindFirstChild("HumanoidRootPart")
	return c, h, r
end
local function standing(p)
	local c, h, r = body(p)
	return c and h and r and h.Health > 0 and c:GetAttribute("Downed") ~= true and p:GetAttribute("IsDead") ~= true
end

-- where everybody lies after the crash
local BEDS = { { -8, 8, 40 }, { 9, 12, -50 }, { -9, 22, 120 }, { 8, 26, 200 }, { -4, 34, 10 }, { 4, 3, 70 } }
local function bed(i)
	local b = BEDS[(i - 1) % #BEDS + 1]
	return CFrame.new(b[1], G + 3.1, b[2]) * CFrame.Angles(0, math.rad(b[3]), 0)
end
local function profile(p) local pr = _G.TLN_GetProfile and _G.TLN_GetProfile(p) if pr then pr.ext = type(pr.ext) == "table" and pr.ext or {} end return pr end
local function dirty(p) if _G.TLN_DirtyProfile then _G.TLN_DirtyProfile(p) end end
-- the furthest loop somebody has seen: FILES only shows that far, so nothing is given away
local function seen(p)
	local pr = profile(p)
	if pr and (tonumber(pr.ext.roadMax) or 0) < S.n then
		pr.ext.roadMax = S.n
		dirty(p)
		if _G.TLN_SyncFiles then pcall(_G.TLN_SyncFiles, p) end
	end
	if S.n > 1 then p:SetAttribute("BeenThroughLoop", true) end
end
local function wake(p, i, news, reason)
	local c, h, r = body(p)
	if not r then return end
	h.Sit = false
	r.Anchored = false
	r.AssemblyLinearVelocity = Vector3.zero
	pcall(function() p:RequestStreamAroundAsync(Vector3.new(0, G, 0), 6) end)
	if not c.Parent then return end
	c:PivotTo(bed(i))
	c:SetAttribute("SpawnShieldUntil", workspace:GetServerTimeNow() + 12)
	task.spawn(seen, p)
	local again = reason == "reset" and math.clamp(tonumber(p:GetAttribute("Loop_Resets")) or 1, 1, #Loop.RESETS) or nil
	rem:FireClient(p, "wake", { n = S.n, open = again and Loop.RESETS[again] or Loop.opening(S.n), news = news, again = again, skip = again ~= nil or workspace:GetAttribute("Loop_NoIntro") == true,
		notes = S.n > 1 and { tonumber(p:GetAttribute("RoadFiles")) or 0, #Notes.Files } or nil })
end

-- on the helicopter, or on the way home already
local function gone(p) return p:GetAttribute("Boarded") == true or p:GetAttribute("Mode") == "Extracted" end
local endAll -- below
local beat = 1
local function nextLoop(reason)
	if busy or won then return end
	if reason ~= "reset" then
		for _, p in ipairs(Players:GetPlayers()) do p:SetAttribute("Loop_Resets", nil) end -- a day on the road, and the knots are tied again
		if S.n >= Loop.LAST then endAll("bad") return end -- it does not ask a ninth time
	end
	-- somebody is on the helicopter: it leaves first
	if workspace:GetAttribute("Highway_HeliState") == "Departing" or workspace:GetAttribute("Highway_HeliState") == "Boarding" then
		local all, any = true, false
		for _, p in ipairs(Players:GetPlayers()) do if gone(p) then any = true else all = false end end
		if any and all then return end -- everyone goes home: no new loop
	end
	busy = true
	workspace:SetAttribute("Loop_Busy", true)
	for _, p in ipairs(Players:GetPlayers()) do if not gone(p) then rem:FireClient(p, "fade", { reason = reason }) end end
	task.wait(1.3)
	if _G.TLN_HighwayCancelEvac then _G.TLN_HighwayCancelEvac() end
	do -- a big spell that is still being cast ends first
		local t0 = os.clock()
		while os.clock() - t0 < 4 do
			local any = false
			for _, p in ipairs(Players:GetPlayers()) do if p:GetAttribute("SpellChannel") then any = true end end
			if not any then break end
			task.wait(0.2)
		end
	end
	-- everybody out of the truck, and back on their feet if they fell
	for _, p in ipairs(Players:GetPlayers()) do
		local c, h = body(p)
		local sw = h and h.SeatPart and h.SeatPart:FindFirstChild("SeatWeld")
		if sw then sw:Destroy() h.Sit = false end
		if c and c:GetAttribute("Downed") == true and _G.TLN_ReviveByAlly then pcall(_G.TLN_ReviveByAlly, p, 1) end
	end
	-- nobody may still hang on a seat: moving them would drag the truck along
	do
		local t0 = os.clock()
		while os.clock() - t0 < 2.5 do
			local any = false
			for _, p in ipairs(Players:GetPlayers()) do local _, h = body(p) if h and h.SeatPart then any = true h.Sit = false end end
			if not any then break end
			task.wait(0.1)
		end
		task.wait(1)
	end
	if reason == "death" then
		local t0 = os.clock()
		while os.clock() - t0 < 9 do
			local all = true
			for _, p in ipairs(Players:GetPlayers()) do local _, h = body(p) if not h or h.Health <= 0 or p:GetAttribute("IsDead") == true then all = false end end
			if all then break end
			task.wait(0.25)
		end
	end
	local news = S.advance(reason)
	print(("[HighwayLoop] loop %d starts (%s), %d of %d helped"):format(S.n, tostring(reason), S.count(), #Loop.PEOPLE))
	S.clearAll()
	local en = workspace:FindFirstChild("Enemies")
	if en then en:ClearAllChildren() end
	-- your bag wakes up beside you
	local bags = workspace:FindFirstChild("DroppedBags")
	local nb = 0
	for _, b in ipairs(bags and bags:GetChildren() or {}) do
		nb += 1
		if nb > 8 then b:Destroy() elseif b:IsA("PVInstance") then
			local lift = b:IsA("Model") and b:GetExtentsSize().Y / 2 or b.Size.Y / 2
			local box = b:IsA("Model") and b:GetBoundingBox().Position or b.Position
			b:PivotTo(b:GetPivot() + (Vector3.new(-13 + (nb - 1) % 4 * 2.6, G + lift + 0.05, 14 + (nb - 1) // 4 * 3) - box))
		end
	end
	S.end_ = nil
	workspace:SetAttribute("Highway_BossLock", false)
	workspace:SetAttribute("Highway_BarrierZeroActive", false)
	local hmv = truck()
	-- the road is thrown away and laid again under the start, then the truck goes back to where it was built
	local ch = hmv and hmv:FindFirstChild("Chassis")
	if ch then ch.Anchored = true end
	for _, v in ipairs(hmv and hmv.Parent and hmv.Parent:GetChildren() or {}) do if v ~= hmv then v:Destroy() end end -- tanks and helicopters do not come along
	rebuild:Invoke()
	if hmv and truckHome then
		hmv:PivotTo(truckHome)
		if ch then ch.Anchored = true ch.AssemblyLinearVelocity, ch.AssemblyAngularVelocity = Vector3.zero, Vector3.zero end
	end
	S.api("ApplyUpgrade", "RefuelFull", "loop") -- the truck is whole again, like everything else on this road
	S.api("ApplyUpgrade", "RepairHull")
	-- whoever came along wakes up here too
	local al = workspace:FindFirstChild("Allies")
	local k = 0
	for _, a in ipairs(al and al:GetChildren() or {}) do
		local r = a:FindFirstChild("HumanoidRootPart")
		if r and a.Parent and math.abs(r.Position.Z) > 200 then k += 1 a:PivotTo(CFrame.new(-12 + k * 3, G + 3.1, 16)) end
	end
	beat = 1
	startEv:Fire(S.n)
	for i, p in ipairs(Players:GetPlayers()) do if not gone(p) then task.spawn(wake, p, i, news, reason) end end
	task.wait(1.5)
	workspace:SetAttribute("Loop_Busy", nil)
	busy = false
end
S.nextLoop = nextLoop
_G.TLN_NextLoop = nextLoop -- tests

---------------------------------------------------------------------------
-- dying: one of you falls = back at the truck, all of you fall = the road starts over
---------------------------------------------------------------------------
local function check()
	if busy or won then return end
	task.wait(0.4)
	local n = 0
	for _, p in ipairs(Players:GetPlayers()) do
		if p:GetAttribute("InGame") ~= false and not gone(p) then
			n += 1
			if standing(p) then return end
		end
	end
	if n == 0 or busy then return end
	if S.helped.mori and not S.mercyUsed and S.n > 1 then
		S.mercyUsed = true
		S.hintAll("Dr. Mori pulled you out. Only once.", "locked")
		return -- they come back beside the truck, and the loop goes on
	end
	nextLoop("death")
end
local function watch(p)
	p:GetAttributeChangedSignal("IsDead"):Connect(function() if p:GetAttribute("IsDead") == true then check() end end)
	p.CharacterAdded:Connect(function(c)
		c:GetAttributeChangedSignal("Downed"):Connect(function() if c:GetAttribute("Downed") == true then check() end end)
	end)
	if p.Character then local c = p.Character c:GetAttributeChangedSignal("Downed"):Connect(function() if c:GetAttribute("Downed") == true then check() end end) end
end

---------------------------------------------------------------------------
-- the way out: all six helped
---------------------------------------------------------------------------
local function lastStand(e)
	local zc = e.zc
	local at = Vector3.new(0, G, zc - 40)
	local urn = S.tools.groundPlace("Stone_Urn", at.X, G, at.Z, 0, e.model, 1.3)
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		S.tools.groundPlace("Lantern_Kasuga", at.X + math.cos(a) * 12, G, at.Z + math.sin(a) * 12, a, e.model)
	end
	local spot = Instance.new("Part")
	spot.Name, spot.Anchored, spot.CanCollide, spot.CanQuery, spot.Transparency, spot.Size, spot.CFrame = "Hearth", true, false, false, 1, Vector3.one, CFrame.new(at + Vector3.new(0, 4, 0))
	spot.Parent = e.model
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText, pr.ObjectText, pr.HoldDuration, pr.MaxActivationDistance, pr.RequiresLineOfSight = "Light the fire", "Hearth", 2, 12, false
	pr.Parent = spot
	-- everyone you helped is here
	local T = e.model.Name
	for i, a in ipairs({
		{ Kit = "Mechanic", Callsign = "Kenta", R15Template = "R15_Mechanic", Lines = "Light it. We'll keep them off you." },
		{ Kit = "Police", Callsign = "Officer Takahashi", R15Template = "R15_Police_1", Range = 130, Lines = "I have ammo this time." },
		{ Kit = "Doctor", Callsign = "Dr. Mori", R15Template = "R15_Doctor_2", Lines = "If you fall, I'm here." },
		{ Kit = "Sakura", Callsign = "Sgt. Sato", R15Template = "R15_Sakura_1", Weapon = "Type20", Range = 140, Lines = "One last time." },
		{ Kit = S.fought and "Sakura" or "Union", Callsign = S.fought and "Pvt. Endo" or "Sgt. Petrov", R15Template = S.fought and "R15_Sakura_2" or "R15_Union_1", Weapon = S.fought and "Type20" or "ASVAL", Range = 140, Lines = "Nine loops. Let's end it." },
	}) do a.RoamRadius = 8 a.Leash = 40 S.post(T, Vector3.new(-26 + i * 9, G, zc - 22 + (i % 2) * 8), 0, a) end
	local lit = false
	pr.Triggered:Connect(function(p)
		if lit then return end
		lit = true
		pr:Destroy()
		S.fire(e.model, at + Vector3.new(0, 5.6, 0), 1.9, true)
		local secs = 120
		S.hintAll(p.DisplayName .. " lit the fire. Every one of them saw it.", "locked")
		workspace:SetAttribute("Loop_Stand", true)
		workspace:SetAttribute("Loop_TimerEnds", workspace:GetServerTimeNow() + secs)
		local boss = hooks:FindFirstChild("SpawnBoss")
		local rng = Random.new()
		local t0 = os.clock()
		local spawned = 0
		while os.clock() - t0 < secs do
			if busy then workspace:SetAttribute("Loop_Stand", nil) return end
			local en = workspace:FindFirstChild("Enemies")
			if not en or #en:GetChildren() < 26 then
				local z = zc + (rng:NextNumber() < 0.7 and 88 or 60)
				S.mob(3, Vector3.new(rng:NextNumber(-40, 40), G, z), 12, rng, true)
			end
			spawned += 1
			if spawned == 5 and boss then boss:Fire("Shogun", Vector3.new(0, G + 4, zc + 84)) S.hintAll("The Oni is coming.", "locked") end
			task.wait(7)
		end
		workspace:SetAttribute("Loop_TimerEnds", nil)
		workspace:SetAttribute("Loop_Stand", nil)
		local en = workspace:FindFirstChild("Enemies")
		for _, m in ipairs(en and en:GetChildren() or {}) do local h = m:FindFirstChildOfClass("Humanoid") if h then h.Health = 0 end end
		e.out = true
		-- daylight at the other end
		local ende = e.model:FindFirstChild("TunnelEnd")
		if ende then
			ende.Material, ende.Color = Enum.Material.SmoothPlastic, Color3.fromRGB(236, 232, 220)
			for _, x in ipairs({ -16, 0, 16 }) do
				local l = Instance.new("SpotLight")
				l.Face, l.Range, l.Brightness, l.Angle, l.Color = Enum.NormalId.Back, 60, 4, 120, Color3.fromRGB(255, 244, 220)
				l.Parent = ende
			end
		end
		S.openGate()
		S.hintAll("The tunnel is open. There is light at the end.", "info")
	end)
end
---------------------------------------------------------------------------
-- the six endings (RoadEndings). ending(p, id) is for one player, endAll(id) for everybody. It is saved, shown, and then they go home
---------------------------------------------------------------------------
local ended = {}
local function home(p, id)
	if not p.Parent then return end
	local ok, Travel = pcall(require, SS:WaitForChild("Travel"))
	if id == "bad" then -- the road keeps what you carried
		local done = ok and Travel.toLobby(p, "leave")
		if not done then S.hint(p, "You can go home from the menu.", "info") end
	else
		local h = hooks:FindFirstChild("ReturnToLobby")
		local fine, going = pcall(function() return h and h:Invoke(p, "extract") end)
		local x = hooks:FindFirstChild("PlayerExtracted")
		if x then x:Fire(p) end
		if not (fine and going == true) and ok then Travel.toLobby(p, "extract") end
	end
	if RunService:IsStudio() then task.wait(6) if p.Parent then ended[p] = nil p:SetAttribute("Boarded", nil) end end
end
local function ending(p, id, extra)
	local def = Ends.DEF[id]
	if ended[p] or not def or not p.Parent then return end
	ended[p] = id
	p:SetAttribute("Boarded", true) -- gone: nobody waits for them and nothing hurts them any more
	local c, h, r = body(p)
	if c then c:SetAttribute("SpawnShieldUntil", workspace:GetServerTimeNow() + 90) end
	if h and h.Health > 0 then h.Sit = false if r then task.delay(0.6, function() if r.Parent then r.Anchored = true end end) end end
	local first, have = true, 1
	local pr = profile(p)
	if pr then
		pr.ext.ends = type(pr.ext.ends) == "table" and pr.ext.ends or {}
		first = pr.ext.ends[id] == nil
		pr.ext.ends[id] = (tonumber(pr.ext.ends[id]) or 0) + 1
		have = 0
		local l = {}
		for _, k in ipairs(Ends.ORDER) do if pr.ext.ends[k] then have += 1 l[#l + 1] = k end end
		p:SetAttribute("Endings", table.concat(l, ","))
		dirty(p)
		if _G.TLN_SyncFiles then pcall(_G.TLN_SyncFiles, p) end
	end
	if id == "neutral" then p:SetAttribute("UnlockedTitle_Comrade", true) end -- the title Comrade, in red (CosmeticService)
	local yen = (extra or 0) + (first and def.first or math.floor(def.first * 0.1))
	local y = hooks:FindFirstChild("AddYen")
	if y then y:Fire(p, yen) end
	if _G.TLN_AddXP and first then pcall(_G.TLN_AddXP, p, id == "bad" and 100 or 500, def.kind) end
	print(("[HighwayLoop] %s: %s in loop %d"):format(p.Name, def.kind, S.n))
	rem:FireClient(p, "end", { id = id, n = S.n, yen = yen, first = first, have = have, fought = S.fought })
	task.delay(17, home, p, id)
end
_G.TLN_RoadEnding = ending
endAll = function(id, extra)
	won = true
	workspace:SetAttribute("Loop_Won", true)
	for _, p in ipairs(Players:GetPlayers()) do if not gone(p) then task.spawn(ending, p, id, extra) end end
end

-- Roblox's Respawn button (RespawnService asks here first). Alone: the loop starts over, the same one. Nine times in a row and every note read: out
_G.TLN_RoadReset = function(p)
	if busy then return true end
	if won or not Loop.canReset() or gone(p) or p:GetAttribute("IsDead") == true then return false end
	local r = (tonumber(p:GetAttribute("Loop_Resets")) or 0) + 1
	p:SetAttribute("Loop_Resets", r)
	if r >= Ends.RESETS then
		local have = tonumber(p:GetAttribute("RoadFiles")) or 0
		if have >= #Notes.Files then ending(p, "secret") return true end
		p:SetAttribute("Loop_Resets", 0)
		S.hint(p, ("The road held. There is something you have not read yet. Notes: %d of %d."):format(have, #Notes.Files), "locked")
	end
	for _, q in ipairs(Players:GetPlayers()) do if q ~= p and not gone(q) then return false end end -- somebody else is still driving: you only come back beside the truck
	task.spawn(nextLoop, "reset")
	return true
end

-- the black water is out: fifty seconds, and nothing helps
function S.onRelease(at, who)
	if busy or won then return end
	won = true
	workspace:SetAttribute("Loop_Won", true)
	workspace:SetAttribute("Loop_Nuke", true)
	workspace:SetAttribute("Loop_TimerEnds", workspace:GetServerTimeNow() + 52)
	print("[HighwayLoop] " .. who.Name .. " opened the urn")
	for i = 0, 2 do S.smoke(S.tools.mapRoot or workspace, at + Vector3.new(i * 3 - 3, 1 + i, 0)) end
	local rng = Random.new()
	local U = "SEVEROGRAD \u{00B7} FLEET NET"
	for _, step in ipairs({
		{ 0, function() S.hintAll("It is out.", "locked") S.mob(6, at, 16, rng, true) end },
		{ 7, function() S.radio("Североград, это Якорь-1. Чёрная вода на дороге.\n(Severograd, this is Anchor One. Black water on the road.)", "urgent", U, 8) S.mob(5, at, 26, rng, true) end },
		{ 11, function() S.radio("Повторите, Якорь-1.\n(Say again, Anchor One.)", "urgent", U, 5) end },
		{ 6, function() S.radio("Директива ноль.\n(Directive Zero.)", "urgent", U, 8) S.mob(6, at, 34, rng, true) end },
		{ 11, function() S.radio("Братья... простите нас.\n(Brothers... forgive us.)", "urgent", U, 7) end },
		{ 9, function() S.hintAll("You can still drive. It will not help.", "locked") end },
		{ 8, function() rem:FireAllClients("flash", {}) end },
	}) do task.wait(step[1]) step[2]() end
	workspace:SetAttribute("Loop_TimerEnds", nil)
	task.wait(2.6)
	local en = workspace:FindFirstChild("Enemies")
	if en then en:ClearAllChildren() end
	endAll("nuclear")
end

local function escape()
	if won then return end
	won = true
	workspace:SetAttribute("Loop_Won", true)
	local n = S.n
	local yen = 6000 + 1000 * math.max(0, 8 - n)
	for _, p in ipairs(Players:GetPlayers()) do
		p:SetAttribute("LoopBroken", (tonumber(p:GetAttribute("LoopBroken")) or 0) + 1)
		local best = tonumber(p:GetAttribute("BestHighwayKm")) or 0
		if best < 360 then p:SetAttribute("BestHighwayKm", 360) end
	end
	endAll("true", yen)
end

function S.onTunnelBuilt(e)
	if e.final then lastStand(e) return end
	if e.boss then
		task.spawn(function()
			while e.model.Parent do
				if S.near(Vector3.new(0, G, e.zc + 60), 130) then break end
				task.wait(0.5)
			end
			if not e.model.Parent then return end
			local b = hooks:FindFirstChild("SpawnBoss")
			workspace:SetAttribute("Highway_BossLock", true)
			if b then b:Fire(e.boss, Vector3.new(0, G + 4, e.zc + 20)) end
			S.hintAll((e.boss == "Shogun" and "The Oni" or "The Tengu") .. " is guarding the tunnel.", "locked")
			task.wait(6)
			while e.model.Parent do
				local b2 = _G.GetActiveWardBoss and _G.GetActiveWardBoss()
				if not (b2 and b2.Parent) then break end
				task.wait(1)
			end
			workspace:SetAttribute("Highway_BossLock", false)
			if e.model.Parent then S.openGate() S.hintAll("The tunnel is open.", "info") end
		end)
	end
end
if S.end_ then S.onTunnelBuilt(S.end_) end

---------------------------------------------------------------------------
-- what to do now, and the tunnel
---------------------------------------------------------------------------
Players.PlayerAdded:Connect(watch)
for _, p in ipairs(Players:GetPlayers()) do watch(p) end
-- the first time: everyone wakes up when they arrive
local greeted = {}
local function first(p)
	if greeted[p] then return end
	greeted[p] = true
	local t0 = os.clock()
	while p.Parent and os.clock() - t0 < 40 do
		local _, h, r = body(p)
		if h and r and p:GetAttribute("InGame") == true then break end
		task.wait(0.3)
	end
	task.wait(1)
	if not p.Parent or busy then return end
	if S.n == 1 and workspace:GetAttribute("Truck_Need") ~= nil then
		wake(p, #Players:GetPlayers(), {})
	else
		task.spawn(seen, p)
		rem:FireClient(p, "wake", { n = S.n, open = Loop.opening(S.n), news = {}, late = true })
	end
end
-- four people, no more (Alex, Dec 24). The lobby sends squads of four at most; whoever joins from the Roblox page goes home
local MAX = 4
Players.PlayerAdded:Connect(function(p)
	if #Players:GetPlayers() <= MAX or RunService:IsStudio() then return end
	greeted[p] = true
	print("[HighwayLoop] full: " .. p.Name .. " goes back")
	local ok, Travel = pcall(require, SS:WaitForChild("Travel"))
	local done = ok and Travel.toLobby(p, "full")
	if not done and p.Parent then p:Kick("This truck is full. Four people is the limit.") end
end)
Players.PlayerAdded:Connect(first)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(first, p) end
Players.PlayerRemoving:Connect(function(p) greeted[p] = nil ended[p] = nil task.delay(0.5, check) end)

task.spawn(function() -- the truck's place beside the wreck
	for _ = 1, 200 do
		local h = truck()
		if h and h.Parent then truckHome = h:GetPivot() break end
		task.wait(0.25)
	end
end)

local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 0.25 then return end
	acc = 0
	local e = S.end_
	local lay = S.layout()
	local lead = S.api("GetLead") or truck()
	local ch = lead and lead:FindFirstChild("Chassis")
	-- how far to the tunnel
	local z = ch and ch.Position.Z or 0
	for _, p in ipairs(Players:GetPlayers()) do local _, _, r = body(p) if r then z = math.min(z, r.Position.Z) end end
	local left = math.max(0, (lay.chunks * Cfg.CHUNK_LEN + 70 + z) / Cfg.STUDS_PER_KM)
	workspace:SetAttribute("Loop_Left", math.floor(left * 10 + 0.5) / 10)
	-- the radio in the truck
	local bt = (Loop.BEATS[S.n] or {})[beat]
	if bt and ch and not busy and not won and -ch.Position.Z / Cfg.CHUNK_LEN >= bt[1] then beat += 1 S.radio(bt[2], "info", bt[3], 7) end
	-- the nearest thing worth stopping for
	local goal, sub
	if workspace:GetAttribute("Truck_Need") == nil then
		local best, bd
		for _, ms in pairs(S.open) do
			local _, d = S.near(ms.pos, 210)
			if d and (not bd or d < bd) then best, bd = ms, d end
		end
		if workspace:GetAttribute("Loop_Nuke") then goal, sub = "DIRECTIVE ZERO", "The Union keeps its word."
		elseif best then goal, sub = best.title, best.sub
		elseif workspace:GetAttribute("Loop_Stand") then goal, sub = "KEEP THE FIRE BURNING", "Stay close to it. Shoot everything."
		elseif e and e.out then goal, sub = "GO", "Through the tunnel."
		elseif e and e.final and S.near(Vector3.new(0, G, e.zc), 200) then goal, sub = "LIGHT THE FIRE", "In front of the tunnel. Load everything first."
		elseif S.n == 1 then goal, sub = "FIND THE WAY OUT", "Drive. There is a tunnel up ahead."
		elseif S.count() >= #Loop.PEOPLE then goal, sub = "GO TO THE TUNNEL", "All six are safe. Time to end this."
		else
			local who, km = S.nextUp(ch and ch.Position.Z or z)
			goal = ("%d OF %d SAVED"):format(S.count(), #Loop.PEOPLE)
			sub = who and ("Next: %s, %.1f km up the road."):format(who.call or who.name, math.max(0, km)) or "Nobody left on this road. Drive into the tunnel."
		end
	end
	workspace:SetAttribute("Loop_Goal", goal)
	workspace:SetAttribute("Loop_Sub", sub)
	-- into the tunnel
	if e and not busy and not won and (not e.gate) then
		local function inside(p) return math.abs(p.X) < 26 and p.Z < e.zc - 112 end
		local go = ch and inside(ch.Position)
		if not go then
			local n, k = 0, 0
			for _, p in ipairs(Players:GetPlayers()) do local _, _, r = body(p) if standing(p) and not gone(p) then n += 1 if r and inside(r.Position) then k += 1 end end end
			go = n > 0 and k == n
		end
		if go then
			if e.out then task.spawn(escape) else task.spawn(nextLoop, "tunnel") end
		end
	end
end)

-- (drive 1) Dec 26 2026

-- (door 1) Dec 26 2026
