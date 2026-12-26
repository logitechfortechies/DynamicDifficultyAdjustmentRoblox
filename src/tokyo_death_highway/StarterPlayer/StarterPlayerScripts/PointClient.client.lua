--!nocheck
-- PointClient (LocalScript, StarterPlayerScripts, all three places) - Dec 26 2026 (Alex)
-- TAP   point at a place or a thing: your character points, your people see a mark (white = a place or a friend, brass = something to take or use)
-- HOLD  with enemies in sight: whatever you hold goes away and the binoculars come up (Alex: "to be fair" - nobody shoots and marks at once). A bar
--       fills while you see them through the glass (HOLD seconds), then every enemy and every enemy vehicle in the glass gets a red outline that shows through
--       walls (15 s for one, 10 s for five and more: WarConfig.markTime). Let go: the binoculars go away, your weapon comes back. Not from a seat (there only the tap)
-- Button: the right mouse button with bare hands (holding it also turns the body with the view, RECameraController), and the middle mouse button
-- with anything in the hands or from a seat. PointServer checks the time and the line of sight and decides who sees it: in a WAR your own side.
local RS, Players, UIS, RunService = game:GetService("ReplicatedStorage"), game:GetService("Players"), game:GetService("UserInputService"), game:GetService("RunService")
local player = Players.LocalPlayer
local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local MK = require(Modules:WaitForChild("MenuKit"))
local C, OSW, W = MK.C, MK.oswald, Enum.FontWeight
local remote = HG:WaitForChild("Remotes"):WaitForChild("PointAt", 60)
if not remote then return end
local pg = player:WaitForChild("PlayerGui")
local TAP, STILL, FAR = 0.24, 18, 650      -- a tap: this short, the mouse this still
local HOLD, SEE, LIFE = 3, 420, 10         -- seconds behind the glass, how far you can make somebody out, how long a mark lasts
local MANY = 12
local function war() return workspace:GetAttribute("MatchMode") == "War" end

local function body()
	local ch = player.Character
	local h = ch and ch:FindFirstChildOfClass("Humanoid")
	if not h or h.Health <= 0 or ch:GetAttribute("Downed") == true then return nil end
	if _G.MENU_OPEN == true or _G.INVENTORY_OPEN == true or _G.OVERLAY_OPEN == true or _G.WEAPON_WHEEL_OPEN == true or _G.CINE_CAM ~= nil or MK.hasFocus() or UIS:GetFocusedTextBox() then return nil end
	return ch, h
end
local function bare()
	local ch, h = body()
	local m = player:GetAttribute("MeleeDrawn")
	if not ch or h.SeatPart or _G.EQUIPPED_WEAPON_SLOT ~= nil or _G.ITEM_HELD ~= nil or _G.MOUNTED_GUN ~= nil or _G.GLASS_ZOOM ~= nil or (m ~= nil and m ~= "Fists") or player:GetAttribute("Holding") == true or _G.IS_WORKING == true or _G.HAND_LOCK == true then return nil end
	return ch
end

---------------------------------------------------------------------- who is who
local function sideOf(m)
	local p = Players:GetPlayerFromCharacter(m)
	if p then return p:GetAttribute("WarSide"), p end
	return m:GetAttribute("Side")
end
local function hostile(m)
	local s, p = sideOf(m)
	if war() then return s == nil or s ~= player:GetAttribute("WarSide") end
	return p == nil and workspace:FindFirstChild("Enemies") ~= nil and m:IsDescendantOf(workspace.Enemies)
end
local function hostileVehicle(v)
	if v:GetAttribute("Wreck") then return false end
	for _, s in ipairs(v:FindFirstChild("Seats") and v.Seats:GetChildren() or {}) do
		local o = (s:IsA("Seat") or s:IsA("VehicleSeat")) and s.Occupant
		if o and o.Parent then return hostile(o.Parent) end -- who sits in it counts
	end
	local s = v:GetAttribute("WarSide")
	return war() and s ~= nil and s ~= player:GetAttribute("WarSide")
end
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude
local function myRide() local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid") local s = h and h.SeatPart return s and s:FindFirstAncestorWhichIsA("Model") or nil end
local function setParams() rp.FilterDescendantsInstances = { player.Character, myRide(), workspace:FindFirstChild("WarFx"), workspace:FindFirstChild("SpellFx"), workspace:FindFirstChild("VehicleFX") } end
local function sees(from, to, m) local w = workspace:Raycast(from, (to - from) * 0.985, rp) return w == nil or w.Instance:IsDescendantOf(m) end
-- every enemy you can see right now
local function inSight()
	local cam = workspace.CurrentCamera
	local from, list, glass = cam.CFrame.Position, {}, _G.GLASS_ZOOM ~= nil
	setParams()
	local function try(m, at, far)
		if #list >= MANY or (at - from).Magnitude > far then return end
		local p, on = cam:WorldToViewportPoint(at)
		if on and glass then -- only what the two eyepieces show
			local v = cam.ViewportSize
			on = math.abs(p.X - v.X / 2) < v.Y * 0.62 and math.abs(p.Y - v.Y / 2) < v.Y * 0.43
		end
		if on and p.Z > 0 and sees(from, at, m) then list[#list + 1] = m end
	end
	local function person(m)
		local h, r = m:FindFirstChildOfClass("Humanoid"), m:FindFirstChild("HumanoidRootPart")
		if h and r and h.Health > 0 and hostile(m) and (tonumber(m:GetAttribute("SmokeUntil")) or 0) < workspace:GetServerTimeNow() then
			local head = m:FindFirstChild("Head")
			try(m, head and head.Position or r.Position + Vector3.new(0, 1.5, 0), SEE)
		end
	end
	for _, v in ipairs(workspace:FindFirstChild("Vehicles") and workspace.Vehicles:GetChildren() or {}) do
		local ch = v:FindFirstChild("Chassis")
		if ch and v ~= myRide() and hostileVehicle(v) then try(v, ch.Position + Vector3.new(0, 4, 0), 650) end
	end
	for _, m in ipairs(workspace:FindFirstChild("Enemies") and workspace.Enemies:GetChildren() or {}) do person(m) end
	if war() then for _, p in ipairs(Players:GetPlayers()) do if p ~= player and p.Character then person(p.Character) end end end
	return list
end

---------------------------------------------------------------------- the tap: a place, a thing, a friend
local USEFUL = { "Items", "LootContainers", "DroppedBags", "Vehicles" }
local function kindOf(part)
	local m = part
	while m and m ~= workspace do
		if m:IsA("Model") and m:FindFirstChildOfClass("Humanoid") then if hostile(m) then return "place", nil end return "friend", m end
		m = m.Parent
	end
	for _, n in ipairs(USEFUL) do
		local f = workspace:FindFirstChild(n)
		if f and part:IsDescendantOf(f) then
			local top = part
			while top.Parent and top.Parent ~= f do top = top.Parent end
			if n == "Vehicles" and hostileVehicle(top) then return "place", nil end
			return "thing", top
		end
	end
	local x = part
	for _ = 1, 4 do
		if not x or x == workspace then break end
		local q = x:FindFirstChildWhichIsA("ProximityPrompt", x:IsA("Model"))
		if q and q.Enabled then return "thing", x end
		x = x.Parent
	end
	return "place", nil
end
local lastAt = 0
local function point()
	if not body() or os.clock() - lastAt < 0.7 then return end
	local cam = workspace.CurrentCamera
	local at = UIS.MouseBehavior == Enum.MouseBehavior.LockCenter and cam.ViewportSize / 2 or UIS:GetMouseLocation()
	local ray = cam:ViewportPointToRay(at.X, at.Y)
	setParams()
	local hit = workspace:Raycast(ray.Origin, ray.Direction * FAR, rp)
	if not hit then return end -- the sky
	local kind, model = kindOf(hit.Instance)
	lastAt = os.clock()
	if bare() and _G.HandWork then pcall(_G.HandWork, "point", hit.Position) end
	remote:FireServer(kind, hit.Position, model)
end

---------------------------------------------------------------------- the hold: a thin bar under the crosshair, no words (Alex: a clean HUD). Red = it fills, brass = marked, grey = not ready again yet
local gui, root = MK.screen("Marking", 14) -- over the glass
gui.Enabled = false
local box = MK.frame(root, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(960, 600), Size = UDim2.fromOffset(260, 40), BackgroundTransparency = 1 })
local back = MK.frame(box, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 28), Size = UDim2.fromOffset(180, 5), BackgroundColor3 = C.INK, BackgroundTransparency = 0.3 })
local fill = MK.frame(back, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.ACCENT })
local down, moved, button -- the button that is held, since when
local share, begun, nextLook, seen, doneAt = 0, false, 0, {}, 0
local KEY = "tool:spot"
local up, tryAt = false, 0 -- the binoculars this script has put into your hands
local function rest() return math.max(0, (player:GetAttribute("MarkReady") or 0) - workspace:GetServerTimeNow()) end -- 15 seconds, 3 more for every enemy after the first (WarConfig.markRest)
local function lower() if up then up = false if _G.ITEM_HELD == KEY and _G.StowItem then _G.StowItem() end end end
local function stop() share, begun, seen = 0, false, {} lower() if os.clock() - doneAt > 1 then gui.Enabled = false end end
local function raise()
	if os.clock() < tryAt then return end
	tryAt = os.clock() + 0.4
	local _, h = body()
	if not h or h.SeatPart or not _G.HoldItem then return end
	up = _G.HoldItem({ kind = "tool", key = KEY, name = "BINOCULARS", item = "Binocular", u = { id = "spot", tool = "glass", item = "Binocular", spot = true } }) == true
end

-- the middle button only in a WAR: elsewhere holding it is the Ultimate
UIS.InputBegan:Connect(function(i, typed)
	if typed or down then return end
	local t = i.UserInputType
	if (t == Enum.UserInputType.MouseButton2 and bare()) or (t == Enum.UserInputType.MouseButton3 and war() and body()) then down, moved, button = os.clock(), 0, t stop() end
end)
UIS.InputChanged:Connect(function(i) if down and i.UserInputType == Enum.UserInputType.MouseMovement then moved += math.abs(i.Delta.X) + math.abs(i.Delta.Y) end end)
UIS.InputEnded:Connect(function(i)
	if not down or i.UserInputType ~= button then return end
	local short = os.clock() - down < TAP and moved < STILL
	down = nil
	stop()
	if short then point() end
end)
RunService.Heartbeat:Connect(function(dt)
	if not down then if gui.Enabled and os.clock() - doneAt > 1 then gui.Enabled = false end return end
	local ch, h = body()
	if not ch or h.SeatPart or (up and _G.ITEM_HELD ~= KEY) or (not up and button == Enum.UserInputType.MouseButton2 and not bare()) then up = up and _G.ITEM_HELD == KEY down = nil stop() return end
	if os.clock() - down < TAP or os.clock() - doneAt < 1.6 then return end
	if os.clock() > nextLook then nextLook, seen = os.clock() + 0.15, inSight() end
	local wait_ = rest()
	if wait_ > 0 then -- not yet: how long still
		share, begun = 0, false
		if not up and #seen == 0 then gui.Enabled = false return end
		gui.Enabled = true
		fill.BackgroundColor3 = C.DIM
		fill.Size = UDim2.fromScale(1 - math.clamp(wait_ / math.max(1, player:GetAttribute("MarkRest") or 5), 0, 1), 1)
		return
	end
	fill.BackgroundColor3 = C.ACCENT
	if _G.GLASS_ZOOM == nil then -- not behind the glass yet
		if not up and #seen > 0 then raise() end
		share = 0
		if os.clock() - doneAt > 1 then gui.Enabled = false end
		return
	end
	if #seen > 0 then
		if not begun then begun = true remote:FireServer("begin") end
		share = math.min(1, share + dt / HOLD)
	else share = math.max(0, share - dt / 0.9) end -- a moment without anybody costs you time
	if share <= 0 then begun = false gui.Enabled = false return end
	gui.Enabled = true
	fill.Size = UDim2.fromScale(share, 1)
	if share >= 1 then
		local list = inSight()
		if #list == 0 then return end
		remote:FireServer("enemy", workspace.CurrentCamera.CFrame.Position, list)
		doneAt, share, begun = os.clock(), 0, false
		fill.BackgroundColor3 = C.AMBER
		fill.Size = UDim2.fromScale(1, 1)
		MK.sound(MK.SND.confirm or MK.SND.click, 0.35)
	end
end)

---------------------------------------------------------------------- the marks
local marks = {} -- who points (a tap) or what is marked (an enemy) -> its mark
local TONE = { enemy = C.ACCENT, thing = C.AMBER, place = C.BONE, friend = C.BONE }
local function drop(key) local m = marks[key] if m then marks[key] = nil if m.bb then m.bb:Destroy() end if m.line then m.line:Destroy() end if m.hold then m.hold:Destroy() end end end
local function mark(key, kind, pos, model, name, life)
	drop(key)
	if kind == "enemy" then -- only a thin red line around him, through every wall, and how far away beside it: no shape over the head, no fill (Alex)
		local at = model and (model:FindFirstChild("Chassis") or model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("Head"))
		if not at then return end
		local line = MK.new("Highlight", { Name = "MarkLine", Adornee = model, DepthMode = Enum.HighlightDepthMode.AlwaysOnTop, FillTransparency = 1, OutlineColor = C.ACCENT, OutlineTransparency = 0, Parent = pg })
		local car = at.Name == "Chassis"
		local bb = MK.new("BillboardGui", { Name = "MarkFar", AlwaysOnTop = true, LightInfluence = 0, Size = UDim2.fromOffset(80, 20), SizeOffset = Vector2.new(0.5, 0), StudsOffset = Vector3.new(car and 8 or 2.1, car and 2 or 0.6, 0), MaxDistance = 1200, Adornee = at, ResetOnSpawn = false, Parent = pg })
		local far = MK.text(bb, "", { font = OSW(W.Medium), size = 16, color = C.BONE, sz = UDim2.fromScale(1, 1) })
		MK.new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.25, Thickness = 1.2, Parent = far })
		marks[key] = { line = line, bb = bb, far = far, at = os.clock(), life = life or LIFE, pos = pos, follow = at, model = model, foe = true }
		return
	end
	local col = TONE[kind] or C.BONE
	local follow = model and kind ~= "place" and (model:IsA("BasePart") and model or model:FindFirstChild("Head") or model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart) or nil
	local hold
	if not follow then
		hold = Instance.new("Attachment")
		hold.Name, hold.Parent, hold.WorldPosition = "PointMark", workspace.Terrain, pos
	end
	local big = 13
	local bb = MK.new("BillboardGui", { Name = "PointMark", AlwaysOnTop = true, LightInfluence = 0, Size = UDim2.fromOffset(190, 58), StudsOffsetWorldSpace = Vector3.new(0, follow and 2.6 or 1.6, 0), MaxDistance = 1000, Adornee = follow or hold, ResetOnSpawn = false, Parent = pg })
	local d = MK.frame(bb, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 16), Size = UDim2.fromOffset(big, big), BackgroundColor3 = col, Rotation = 45 })
	local ds = MK.stroke(d, Color3.new(0, 0, 0), 0.3, 1.5)
	local ring = MK.frame(bb, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 16), Size = UDim2.fromOffset(big, big), BackgroundTransparency = 1, Rotation = 45 })
	local rs = MK.stroke(ring, col, 0, 2)
	local t = MK.text(bb, "", { font = OSW(W.Bold), size = 16, color = col, x = Enum.TextXAlignment.Center, sz = UDim2.new(1, 0, 0, 20), pos = UDim2.fromOffset(0, 32) })
	MK.new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.35, Parent = t })
	marks[key] = { bb = bb, t = t, d = d, ds = ds, at = os.clock(), life = life or LIFE, pos = pos, follow = follow, hold = hold, name = name or "", model = model }
	MK.tween(ring, 0.5, { Size = UDim2.fromOffset(big * 3, big * 3) })
	MK.tween(rs, 0.5, { Transparency = 1 })
end
remote.OnClientEvent:Connect(function(who, kind, pos, what)
	if typeof(who) ~= "Instance" or typeof(pos) ~= "Vector3" then return end
	if kind == "enemy" then
		if type(what) ~= "table" then return end
		for _, e in ipairs(what) do if typeof(e[1]) == "Instance" and e[1].Parent then mark(e[1], "enemy", pos, e[1], "", e[2]) end end
		MK.sound(MK.SND.click, 0.25, 0.8)
	else
		mark(who, kind, pos, typeof(what) == "Instance" and what or nil, who == player and "" or who.DisplayName:upper())
		MK.sound(MK.SND.click, 0.2, 1.15)
	end
end)
RunService.Heartbeat:Connect(function()
	local cam = workspace.CurrentCamera.CFrame.Position
	for key, m in pairs(marks) do
		local age = os.clock() - m.at
		local h = m.foe and m.model:FindFirstChildOfClass("Humanoid")
		if age > m.life or (m.follow and not m.follow:IsDescendantOf(workspace)) or not key.Parent or (h and h.Health <= 0) or (m.foe and m.model:GetAttribute("Wreck")) then drop(key)
		else
			local a = math.clamp((age - m.life + 0.8) / 0.8, 0, 1)
			if m.line then
				m.line.OutlineTransparency, m.far.TextTransparency = a, a
				m.far.Text = ("%d m"):format(math.floor((m.follow.Position - cam).Magnitude * 0.28 + 0.5))
			else
				local p = m.follow and m.follow.Position or m.pos
				m.t.Text = (m.name ~= "" and m.name .. "   " or "") .. ("%d m"):format(math.floor((p - cam).Magnitude * 0.28 + 0.5))
				m.t.TextTransparency, m.d.BackgroundTransparency, m.ds.Transparency = a, a, 0.3 + a * 0.7
			end
		end
	end
end)
