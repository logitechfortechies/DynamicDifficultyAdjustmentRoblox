--!nocheck
-- WarTools (LocalScript, match places, Dec 25 2026): what a class holds in its hands (WAR mode: WarConfig.CLASSES, elsewhere the nation
-- classes of RoleData; use.tool).
--   glass   binoculars: your eyes behind the glass. Command calls the big guns with the mouse buttons, Recon marks whoever is in view
--   eat     the ration        drop   an ammo box or a medical bag set down in front of you
--   treat   somebody else     build  a ghost of the piece, turn it, put it up      repair  vehicles and what was built
-- The hands, sounds and models are HandWork's. You take them from the [Q] wheel: ItemHands calls _G.WAR_TOOL(ability).
local RS, Players, UIS, RunService = game:GetService("ReplicatedStorage"), game:GetService("Players"), game:GetService("UserInputService"), game:GetService("RunService")
local player = Players.LocalPlayer
local HG = RS:WaitForChild("HorrorGame")
local Modules, Remotes = HG:WaitForChild("Modules"), HG:WaitForChild("Remotes")
if not require(Modules:WaitForChild("PlaceConfig")).isMatch() then return end
local War = require(Modules:WaitForChild("WarConfig"))
local Perk = require(Modules:WaitForChild("NationPerk"))
while workspace:GetAttribute("MatchMode") == nil do task.wait(0.5) end
local Roles = require(Modules:WaitForChild("RoleData"))
-- your class: of the WAR mode, or the nation class you picked in the lobby. Both have use and acts.
local function mine()
	if War.on() then return War.classFor(player:GetAttribute("WarClass"), player:GetAttribute("WarArmy")) end
	return Roles.ROLES[player:GetAttribute("Role") or ""]
end
local MK = require(Modules:WaitForChild("MenuKit"))
local KeyCapUI = require(Modules:WaitForChild("KeyCapUI"))
local C, OSW, W = MK.C, MK.oswald, Enum.FontWeight
local text, frame, new = MK.text, MK.frame, MK.new
local CX, LX, RX = Enum.TextXAlignment.Center, Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
local actRE = Remotes:WaitForChild("WarAction", 60)
local cam = workspace.CurrentCamera
local pg = player:WaitForChild("PlayerGui")
local function now() return workspace:GetServerTimeNow() end
local function rig()
	local ch = player.Character
	local h, r = ch and ch:FindFirstChildOfClass("Humanoid"), ch and ch:FindFirstChild("HumanoidRootPart")
	if h and r and h.Health > 0 then return ch, h, r end
end
local function wait_(id) return math.max(0, (player:GetAttribute("WarReady_" .. id) or 0) - now()) end
local function act(id, at, a, b) actRE:FireServer("use", id, at, a, b) end
local function hint(t) local r = Remotes:FindFirstChild("GameHint") if _G.TLN_HINT then _G.TLN_HINT(t) else MK.sound(MK.SND.deny or MK.SND.click, 0.3) end end

local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude
local function look(far, skipPeople)
	local ex = { player.Character, workspace:FindFirstChild("WarFx") and nil, workspace:FindFirstChild("SpellFx"), cam }
	local list = { player.Character }
	for _, n in ipairs({ "SpellFx", "WarGhost" }) do local f = workspace:FindFirstChild(n) if f then list[#list + 1] = f end end
	if skipPeople then for _, n in ipairs({ "Enemies", "Allies" }) do local f = workspace:FindFirstChild(n) if f then list[#list + 1] = f end end end
	rp.FilterDescendantsInstances = list
	local h = workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * far, rp)
	return h and h.Position or cam.CFrame.Position + cam.CFrame.LookVector * far, h
end

---------------------------------------------------------------------- the binoculars
local gui = new("ScreenGui", { Name = "WarGlass", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 12, Enabled = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = pg })
local INK = Color3.fromRGB(6, 6, 6)
-- two eyepieces side by side: the scope's own ring, each half cut where they meet
local RING, SHADOW = "rbxassetid://123192354372903", "rbxassetid://125103032308656"
local walls, halves = {}, {}
for i = 1, 4 do walls[i] = frame(gui, { BackgroundColor3 = INK, BackgroundTransparency = 0, ZIndex = 1 }) end
for i = 1, 2 do
	local f = frame(gui, { BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 3 })
	local im = new("ImageLabel", { BackgroundTransparency = 1, Image = RING, AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 3, Parent = f })
	halves[i] = { f = f, im = im }
end
local function layout()
	local v = gui.AbsoluteSize
	local d = v.Y * 1.10 -- the ring picture; its glass is 0.8 of it
	local off = d * 0.8 * 0.27 -- how far the two centres stand from the middle
	local w, h = off + d / 2, d
	local cx, cy = v.X / 2, v.Y / 2
	for i, x in ipairs(halves) do
		x.f.Position = UDim2.fromOffset(i == 1 and math.floor(cx - w) or math.floor(cx), math.floor(cy - h / 2))
		x.f.Size = UDim2.fromOffset(math.ceil(w), math.ceil(h))
		x.im.Size = UDim2.fromOffset(d, d)
		x.im.Position = UDim2.new(0, i == 1 and d / 2 or off, 0.5, 0)
	end
	walls[1].Position, walls[1].Size = UDim2.new(), UDim2.fromOffset(math.max(0, cx - w + 1), v.Y)
	walls[2].Position, walls[2].Size = UDim2.fromOffset(cx + w - 1, 0), UDim2.fromOffset(math.max(0, v.X - cx - w + 2), v.Y)
	walls[3].Visible, walls[4].Visible = false, false
end
layout()
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
-- fine marks: a cross with ticks, and the distance
local marks = frame(gui, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(700, 400), BackgroundTransparency = 1, ZIndex = 5 })
local function line(x, y, w, h) return frame(marks, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, x, 0.5, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = Color3.fromRGB(12, 12, 12), BackgroundTransparency = 0.25, ZIndex = 5 }) end
line(-150, 0, 260, 1) line(150, 0, 260, 1) line(0, 110, 1, 180) line(0, -70, 1, 100)
for i = 1, 5 do line(-i * 50, 0, 1, i % 2 == 0 and 16 or 9) line(i * 50, 0, 1, i % 2 == 0 and 16 or 9) if i < 5 then line(0, i * 44, i % 2 == 0 and 16 or 9, 1) end end
local info = frame(gui, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -40), Size = UDim2.fromOffset(620, 118), BackgroundTransparency = 1, ZIndex = 8 })
local dist = text(info, "", { font = OSW(W.Bold), size = 26, x = CX, sz = UDim2.new(1, 0, 0, 32), z = 9 })
new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.4, Parent = dist })
local rows = {}
for i = 1, 2 do
	local r = frame(info, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 40), Size = UDim2.fromOffset(292, 48), BackgroundColor3 = C.INK, BackgroundTransparency = 0.2, ZIndex = 8 })
	local k = text(r, "", { font = OSW(W.Bold), size = 18, color = C.AMBER, sz = UDim2.fromOffset(60, 24), pos = UDim2.fromOffset(14, 12), z = 9 })
	local n = text(r, "", { font = OSW(W.Bold), size = 21, sz = UDim2.fromOffset(160, 26), pos = UDim2.fromOffset(74, 11), z = 9 })
	local t = text(r, "", { font = OSW(W.Medium), size = 20, color = C.AMBER, x = RX, sz = UDim2.fromOffset(60, 26), pos = UDim2.new(1, -12, 0, 11), anchor = Vector2.new(1, 0), z = 9 })
	rows[i] = { r = r, k = k, n = n, t = t }
end

local glass, zoom, job = false, 6, nil
local spot = false -- the binoculars everybody has, to mark who is in sight (PointClient holds the button); no fire missions through them
local restore
local function closeGlass()
	if not glass then return end
	glass = false
	_G.TOOL_OPEN = nil
	RunService:UnbindFromRenderStep("WarGlass")
	gui.Enabled = false
	_G.GLASS_ZOOM, _G.SCOPE_VIEW = nil, nil
	cam.FieldOfView = restore or 70
	if _G.HandWorkStop then pcall(_G.HandWorkStop) end
end
local function openGlass(u)
	local ch, hum = rig()
	if not ch or hum.SeatPart then return end
	spot = u ~= nil and u.spot == true
	zoom = spot and 3 or 6
	job = _G.HandWork and _G.HandWork("glass", nil, 60, { item = "Binocular" })
	if not job then return end
	glass, restore = true, cam.FieldOfView
	_G.TOOL_OPEN = "glass" -- ItemHands waits for it
	MK.sound(MK.SND.click, 0.25)
	local cls = mine()
	local acts = not spot and cls and cls.acts or {}
	for i, r in ipairs(rows) do
		local a = acts[i]
		r.r.Visible = a ~= nil and a.id ~= "mark" -- marking needs no words
		if a then
			r.r.Position = UDim2.new(0.5, #acts == 1 and 0 or (i == 1 and -152 or 152), 0, 40)
			r.k.Text, r.n.Text = "[" .. a.button .. "]", a.name
		end
	end
	local t0 = os.clock()
	local nextMark, looked = 0, 0
	RunService:BindToRenderStep("WarGlass", Enum.RenderPriority.Camera.Value + 6, function()
		local c, h = rig()
		if not c or h.SeatPart or job.dead or _G.MENU_OPEN == true or _G.INVENTORY_OPEN == true or _G.OVERLAY_OPEN == true then closeGlass() return end
		if os.clock() - t0 < 0.28 then return end -- the arms come up first
		gui.Enabled = true
		_G.GLASS_ZOOM, _G.SCOPE_VIEW = zoom, true
		local head = c:FindFirstChild("Head")
		local dir = cam.CFrame.LookVector
		local eye = (head and head.Position or c:GetPivot().Position + Vector3.new(0, 1.6, 0)) + Vector3.new(0, 0.1, 0)
		-- a breath of movement, more when you walk
		local v = c.HumanoidRootPart.AssemblyLinearVelocity.Magnitude
		local t = os.clock()
		local s = 0.0016 + v * 0.00035
		dir = (CFrame.lookAt(Vector3.zero, dir) * CFrame.Angles(math.sin(t * 1.3) * s, math.cos(t * 0.9) * s, 0)).LookVector
		eye += dir * 1.9
		cam.CFrame = CFrame.lookAt(eye, eye + dir)
		cam.FieldOfView = 70 / zoom
		local _, hit = look(900)
		dist.Text = hit and ("%d m"):format(math.floor((hit.Position - eye).Magnitude * 0.28 + 0.5)) or "- - -"
		for i, a in ipairs(acts) do
			local w_ = wait_(a.id)
			if a.id ~= "mark" then rows[i].t.Text, rows[i].n.TextColor3 = (w_ > 0 and a.cd > 3) and tostring(math.ceil(w_)) or "", (w_ > 0 and a.cd > 3) and C.DIM or C.BONE end
		end
		-- recon: whoever stands in the middle of the glass gets marked by himself
		if acts[1] and acts[1].id == "mark" and t > nextMark then
			nextMark = t + 0.4
			local en = workspace:FindFirstChild("Enemies")
			local me = player:GetAttribute("WarSide")
			local function see(m, side)
				local r = m and m:FindFirstChild("HumanoidRootPart")
				local hm = m and m:FindFirstChildOfClass("Humanoid")
				if not r or not hm or hm.Health <= 0 or (War.on() and (side == nil or side == me)) then return false end
				local to = r.Position - eye
				return to.Magnitude < 620 and to.Unit:Dot(dir) > 0.9975
			end
			local any = false
			for _, v in ipairs(workspace:FindFirstChild("Vehicles") and workspace.Vehicles:GetChildren() or {}) do -- what they drive
				local ch, s = v:FindFirstChild("Chassis"), v:GetAttribute("WarSide")
				if ch and s ~= nil and s ~= me and not v:GetAttribute("Wreck") then local to = ch.Position + Vector3.new(0, 4, 0) - eye if to.Magnitude < 800 and to.Unit:Dot(dir) > 0.992 then any = true break end end
			end
			if not any then for _, m in ipairs(en and en:GetChildren() or {}) do if see(m, m:GetAttribute("Side")) then any = true break end end end
			if not any and War.on() then for _, p in ipairs(Players:GetPlayers()) do if p ~= player and see(p.Character, p:GetAttribute("WarSide")) then any = true break end end end
			looked = any and looked + 0.4 or 0 -- a trained eye: 1.5 seconds are enough
			if any and looked >= 1.5 and wait_("mark") <= 0 then act("mark", eye + dir * 300) looked, nextMark = 0, t + 1.3 end
		end
	end)
end

---------------------------------------------------------------------- building
local ghost, ghostI, yaw, building = nil, 1, 0, nil
local ghostF = Instance.new("Folder")
ghostF.Name, ghostF.Parent = "WarGhost", workspace
local bar = new("ScreenGui", { Name = "WarBuildBar", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 15, Enabled = false, Parent = pg })
local bf = frame(bar, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -260), Size = UDim2.fromOffset(620, 62), BackgroundColor3 = C.INK, BackgroundTransparency = 0.2 })
local bn = text(bf, "", { font = OSW(W.Bold), size = 24, x = CX, sz = UDim2.new(1, 0, 0, 30), pos = UDim2.fromOffset(0, 5) })
local bk = text(bf, "[LMB]  PUT UP     \u{00B7}     [R]  TURN     \u{00B7}     [WHEEL]  OTHER PIECE     \u{00B7}     [RMB]  STOP", { font = OSW(W.Medium), size = 16, color = C.SOFT, x = CX, sz = UDim2.new(1, 0, 0, 20), pos = UDim2.fromOffset(0, 36) })
local OK, NO = Color3.fromRGB(206, 200, 186), Color3.fromRGB(190, 58, 46)
local canPut, putAt = false, nil
local function makeGhost()
	ghostF:ClearAllChildren()
	ghost = nil
	local def = War.BUILD[ghostI]
	local f = RS:FindFirstChild("WarBuild")
	local t = def and f and f:FindFirstChild(def.id)
	if not t then return end
	ghost = t:Clone()
	for _, d in ipairs(ghost:GetDescendants()) do
		if d:IsA("BasePart") then d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.CastShadow = true, false, false, false, false if d.Transparency < 1 then d.Transparency = 0.45 end
		elseif d:IsA("SurfaceAppearance") or d:IsA("Decal") or d:IsA("Texture") then d:Destroy() end
	end
	ghost.Parent = ghostF
	bn.Text = MK.track(def.name)
end
local function stopBuild()
	if not building then return end
	building = nil
	_G.TOOL_OPEN = nil
	RunService:UnbindFromRenderStep("WarBuildGhost")
	ghostF:ClearAllChildren()
	bar.Enabled, ghost = false, nil
	for _, x in ipairs(player.Character and player.Character:GetDescendants() or {}) do if x:IsA("BasePart") then x.LocalTransparencyModifier = 0 end end
	_G.IS_WORKING = nil
	if _G.ShowEquippedWeapon then pcall(_G.ShowEquippedWeapon) end
end
local function startBuild(u)
	local ch, hum, root = rig()
	if not ch or hum.SeatPart then return end
	building = u
	local first
	for i, b in ipairs(War.BUILD) do
		if u.piece and b.id == u.piece then ghostI = i elseif not b.turret then first = first or i end
	end
	if not u.piece and War.BUILD[ghostI].turret then ghostI = first end
	bk.Text = "[LMB]  PUT UP     \u{00B7}     [R]  TURN     \u{00B7}     " .. (u.piece and "" or "[WHEEL]  OTHER PIECE     \u{00B7}     ") .. "[RMB]  STOP"
	_G.TOOL_OPEN = "build"
	if _G.CancelWeaponActions then pcall(_G.CancelWeaponActions) end
	if _G.HideEquippedWeapon then pcall(_G.HideEquippedWeapon) end
	makeGhost()
	bar.Enabled = true
	local _, y = root.CFrame:ToOrientation()
	yaw = math.deg(y)
	RunService:BindToRenderStep("WarBuildGhost", Enum.RenderPriority.Camera.Value + 7, function()
		local c, h, r = rig()
		if not c or h.SeatPart or _G.MENU_OPEN == true or _G.INVENTORY_OPEN == true then stopBuild() return end
		if building.busy then return end
		_G.IS_WORKING = true
		if not ghost then return end
		local dir = cam.CFrame.LookVector
		local flat = (dir * Vector3.new(1, 0, 1)).Unit
		-- where the eye meets the ground around your feet, 4.5 to 12 studs ahead
		local drop = cam.CFrame.Position.Y - (r.Position.Y - 3)
		local far = dir.Y < -0.05 and drop / -dir.Y * math.sqrt(math.max(0, 1 - dir.Y * dir.Y)) - (r.Position - cam.CFrame.Position):Dot(flat) or 12
		local d = math.clamp(far, 4.5, 12)
		local at = r.Position + flat * d
		rp.FilterDescendantsInstances = { c, ghostF, workspace:FindFirstChild("Enemies") }
		local g = workspace:Raycast(at + Vector3.new(0, 4, 0), Vector3.new(0, -12, 0), rp)
		canPut = g ~= nil and g.Normal.Y > 0.86 and wait_(building.id) <= 0 and not g.Instance:FindFirstAncestor("WarFx") and not g.Instance:FindFirstAncestor("Vehicles")
		putAt = g and g.Position or at
		ghost:PivotTo(CFrame.new(putAt) * CFrame.Angles(0, math.rad(yaw), 0))
		local bcf, size = ghost:GetBoundingBox()
		ghost:PivotTo(ghost:GetPivot() + Vector3.new(0, putAt.Y - (bcf.Position.Y - size.Y / 2), 0))
		for _, x in ipairs(ghost:GetDescendants()) do if x:IsA("BasePart") then x.Color, x.Material = canPut and OK or NO, Enum.Material.SmoothPlastic end end
		for _, x in ipairs(c:GetDescendants()) do if x:IsA("BasePart") then x.LocalTransparencyModifier = math.max(x.LocalTransparencyModifier, 0.72) end end -- you step out of your own way
	end)
end
local function put()
	if not building or building.busy or not canPut or not putAt then MK.sound(MK.SND.deny or MK.SND.click, 0.25) return end
	local u, at, turn, def = building, putAt, yaw, War.BUILD[ghostI]
	u.busy = true
	_G.IS_WORKING = nil
	local j = _G.HandWork and _G.HandWork("hammer", at + Vector3.new(0, 1.2, 0), u.sec or 1.4, { item = "Hammer" })
	if not j then u.busy = nil return end
	j.done = function() act(u.id, at, def.id, turn) u.busy = nil task.wait(0.15) stopBuild() end
	task.delay((u.sec or 1.4) + 1.5, function() u.busy = nil end)
end

---------------------------------------------------------------------- who or what is in front of you
local function mateAhead()
	local ch, _, root = rig()
	if not ch then return end
	local best, bs
	local me = player:GetAttribute("WarSide")
	local function try(m, side)
		local r, h = m and m:FindFirstChild("HumanoidRootPart"), m and m:FindFirstChildOfClass("Humanoid")
		if not r or not h or h.Health <= 0 or (War.on() and side ~= me) or m == ch then return end
		local to = r.Position - root.Position
		if to.Magnitude > 10 then return end
		local s = to.Magnitude - cam.CFrame.LookVector:Dot(to.Unit) * 6 + (h.Health >= h.MaxHealth and 20 or 0)
		if not bs or s < bs then best, bs = m, s end
	end
	local others = workspace:FindFirstChild(War.on() and "Enemies" or "Allies")
	for _, m in ipairs(others and others:GetChildren() or {}) do try(m, m:GetAttribute("Side")) end
	for _, p in ipairs(Players:GetPlayers()) do try(p.Character, p:GetAttribute("WarSide")) end
	return best
end
local function brokenAhead()
	local ch, _, root = rig()
	if not ch then return end
	local best, bs
	for _, f in ipairs({ workspace:FindFirstChild("Vehicles"), workspace:FindFirstChild("WarFx") }) do
		for _, m in ipairs(f and f:GetChildren() or {}) do
			local hp, max = m:GetAttribute("WarHP") or m:GetAttribute("HullHP"), m:GetAttribute("WarMaxHP") or m:GetAttribute("HullMax")
			local rounds, belt = m:GetAttribute("Rounds"), m:GetAttribute("MaxRounds")
			if hp and max and (hp < max or (rounds and belt and rounds < belt * 0.8)) then -- (the turret gets a new belt)
				local d = (m:GetPivot().Position - root.Position).Magnitude
				if d < 18 and (not bs or d < bs) then best, bs = m, d end
			end
		end
	end
	return best
end

-- the medkit in your hands: whose wounds it is for, and how bad it is
local tgui = new("ScreenGui", { Name = "TreatWho", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 9, Enabled = false, Parent = pg })
local tl = text(tgui, "", { font = OSW(W.Bold), size = 22, x = CX, sz = UDim2.fromOffset(500, 28), pos = UDim2.new(0.5, 0, 0.5, 54), anchor = Vector2.new(0.5, 0), rich = true })
new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.35, Thickness = 1.3, Parent = tl })
task.spawn(function()
	while true do
		task.wait(0.12)
		local on = _G.ITEM_HELD == "tool:treat"
		tgui.Enabled = on
		if on then
			local m = mateAhead()
			local h = m and m:FindFirstChildOfClass("Humanoid")
			if h then
				local p = Players:GetPlayerFromCharacter(m)
				local who = (p and p.DisplayName or m:GetAttribute("Callsign") or m.Name):upper():gsub("[<>&]", "")
				local whole = h.Health >= h.MaxHealth
				tl.Text = whole and ('<font color="#8C887E">%s IS NOT HURT</font>'):format(who) or ('%s   <font color="#CEAE74">%d / %d</font>'):format(who, math.ceil(h.Health), math.ceil(h.MaxHealth))
			else tl.Text = '<font color="#8C887E">STAND BESIDE SOMEONE WHO IS HURT</font>' end
		end
	end
end)

---------------------------------------------------------------------- one door for all of them
local TOOL = {}
function TOOL.glass(u) if glass then closeGlass() else openGlass(u) end end
function TOOL.eat(u)
	if _G.HandHeal then _G.HandHeal({ id = u.item, sec = u.sec }, function() local _, _, r = rig() if r then act(u.id, r.Position) end end) end
end
function TOOL.drop(u)
	local ch, _, r = rig()
	if not ch then return end
	local at = r.Position + (r.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit * 2.2 - Vector3.new(0, 2.7, 0)
	if _G.HandWork and _G.HandWork("setdown", at, 0.95, { item = u.item }) then task.delay(0.6, function() if rig() then act(u.id, at) end end) end
end
function TOOL.treat(u)
	local m = mateAhead()
	local h = m and m:FindFirstChildOfClass("Humanoid")
	if not m or h.Health >= h.MaxHealth then act(u.id, player.Character:GetPivot().Position, m) return end -- the server says why not
	local part = m:FindFirstChild("UpperTorso") or m:FindFirstChild("Torso") or m.HumanoidRootPart
	local j = _G.HandWork and _G.HandWork("treat", part, u.sec, { item = u.item })
	if j then j.done = function() act(u.id, part.Position, m) end end
end
function TOOL.repair(u)
	local m = brokenAhead()
	if not m then act(u.id, player.Character:GetPivot().Position) return end
	local part = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
	local _, _, r = rig()
	local near = part
	local bd
	for _, d in ipairs(m:GetDescendants()) do if d:IsA("BasePart") and d.Transparency < 1 then local x = (d.Position - r.Position).Magnitude if not bd or x < bd then near, bd = d, x end end end
	local j = _G.HandWork and _G.HandWork("hammer", near, u.sec, { item = u.item })
	if j then j.done = function() act(u.id, near.Position, m) end end
end
function TOOL.build(u)
	local same = building and building.id == u.id
	if building then stopBuild() end
	if not same then startBuild(u) end
end
_G.TOOL_CLOSE = function() closeGlass() stopBuild() end
_G.WAR_TOOL = function(u)
	if not u.tool then return false end
	if glass and u.tool ~= "glass" then closeGlass() end
	if building and u.tool ~= "build" then stopBuild() end
	if u.tool ~= "glass" and u.tool ~= "build" and (wait_(u.id) > 0 or _G.IS_WORKING == true) then return true end
	TOOL[u.tool](u)
	return true
end

UIS.InputBegan:Connect(function(i, typed)
	if typed and not glass and not building then return end
	local lmb, rmb = i.UserInputType == Enum.UserInputType.MouseButton1, i.UserInputType == Enum.UserInputType.MouseButton2
	if glass then
		local cls = mine()
		local a = not spot and cls and cls.acts and cls.acts[lmb and 1 or rmb and 2 or 0]
		if a then
			if wait_(a.id) > 0 then MK.sound(MK.SND.deny or MK.SND.click, 0.25) return end
			local at, hit = look(900)
			if a.id == "mark" then return elseif hit then act(a.id, at) MK.sound(MK.SND.confirm or MK.SND.click, 0.35) end
		elseif i.KeyCode == Enum.KeyCode.LeftShift or i.KeyCode == Enum.KeyCode.Space or i.KeyCode.Name == "One" or i.KeyCode.Name == "Two" then closeGlass() end
	elseif building and not building.busy then
		if lmb then put()
		elseif i.KeyCode == Enum.KeyCode.R then yaw += 45
		elseif rmb or i.KeyCode.Name == "One" or i.KeyCode.Name == "Two" then stopBuild() end
	end
end)
UIS.InputChanged:Connect(function(i)
	if i.UserInputType ~= Enum.UserInputType.MouseWheel then return end
	local up = i.Position.Z > 0
	if glass then zoom = math.clamp(zoom * (up and 1.35 or 1 / 1.35), spot and 2.5 or 4, 11)
	elseif building and not building.busy and not building.piece then
		repeat ghostI = (ghostI - 1 + (up and 1 or -1)) % #War.BUILD + 1 until not War.BUILD[ghostI].turret
		makeGhost()
	end
end)
for _, a in ipairs({ "WarClass", "Role" }) do player:GetAttributeChangedSignal(a):Connect(function() closeGlass() stopBuild() end) end
player.CharacterRemoving:Connect(function() closeGlass() stopBuild() end)

-- the legs: heavy gear slows you a little, the ration makes you fast
task.spawn(function()
	while true do
		task.wait(0.12)
		local cls = mine()
		_G.SPEED_BOOST = (cls and cls.slow or 1) * ((player:GetAttribute("WarFast") or 0) > now() and 1.25 or 1)
			* (_G.IS_SPRINTING == true and Perk.of(player).sprint or 1)
		_G.RELOAD_SHARE = Perk.of(player).reload
	end
end)

-- (swarm 1) Jan 2 2027
