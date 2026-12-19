-- AllyService (server): JGSDF soldiers who hold posts in the ward and the lobby (Nov 17 2026).
--
-- Posts are Parts in workspace.AllyPosts (same script in both places). Post attributes:
--   Weapon   "M4" | "SMG" | "Shotgun" (game loadout, model + grip + stats from ItemRegistryData)
--   Callsign  name shown on the tag and in the talk line
--   Range     engagement range in studs (default 85; 0 = never shoots, e.g. lobby guards)
--   PatrolTo  optional Vector3: walks between the post and this point when idle
--   RoamRadius  studs they wander around the post between guard spells (default 20, lobby 12; 0 = stay)
--   Leash     how far they leave the post to chase, investigate or support (default 45; 0 = never)
--   Lines     optional "|"-separated talk lines
-- The soldier is our own high-poly JGSDF model (AK_Soldier) on the Anom_Soldier R6 rig
-- (limbs only; the anomaly visuals are removed). They shoot anomalies in range with
-- line of sight; damage goes through the Humanoid, so EnemyBrain staggers and kills as usual.
-- Clients draw the tracers and play the shots (Remotes.AllyShot). Anomalies don't target
-- allies and players can't hurt them.

local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local postsFolder = workspace:WaitForChild("AllyPosts", 20)
if not postsFolder then return end

local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local Remotes = HG:WaitForChild("Remotes")
local AnimIds = require(Modules:WaitForChild("AnimIds"))
local Registry = require(Modules:WaitForChild("ItemRegistryData"))
local PlaceConfig = require(Modules:WaitForChild("PlaceConfig"))
local WeaponModels = HG:WaitForChild("WeaponModel")

local shotRemote = Remotes:FindFirstChild("AllyShot")
if not shotRemote then
	shotRemote = Instance.new("RemoteEvent")
	shotRemote.Name = "AllyShot"
	shotRemote.Parent = Remotes
end
local gameHint = Remotes:FindFirstChild("GameHint")

local IS_LOBBY = PlaceConfig.isLobby and PlaceConfig.isLobby() or false
local DAMAGE_SCALE = 0.75

local allies = workspace:FindFirstChild("Allies") or Instance.new("Folder")
allies.Name = "Allies"
allies.Parent = workspace

local DEFAULT_LINES = IS_LOBBY and {
	"Convoy rolls when your squad's ready. Not before.",
	"Nothing crosses the torii. Rest while you can.",
	"Check your gear at the stash. Out there you only have what you carry.",
	"The ward was home to forty thousand people. Bring some of them back.",
} or {
	"Stay behind me. I've got this street.",
	"3rd Platoon went dark at 02:40. You see them, you tell me.",
	"They come running when you shoot. Use the noise - or don't.",
	"We hold here until the evac flies. Fall back to us if it gets bad.",
	"Don't let them grab you. Kick, break free, keep moving.",
}

local function findTemplate()
	local z = RS:FindFirstChild("ZombieWaveSystemV1")
	z = z and z:FindFirstChild("Zombies")
	local t = z and z:FindFirstChild("Anom_Soldier")
	if not t then
		local ra = ServerStorage:FindFirstChild("RangeAnomalies")
		t = ra and ra:FindFirstChild("Anom_Soldier", true)
	end
	return t
end

-- R6 rest offsets from the Torso centre (Roblox body space) for the soldier's limb groups
local LIMB = { Head = "Head", Torso = "Torso", RArm = "Right Arm", LArm = "Left Arm", RLeg = "Right Leg", LLeg = "Left Leg" }
local REST = {
	Head = Vector3.new(0, 1.5, 0), Torso = Vector3.zero,
	RArm = Vector3.new(1.5, 0, 0), LArm = Vector3.new(-1.5, 0, 0),
	RLeg = Vector3.new(0.5, -2, 0), LLeg = Vector3.new(-0.5, -2, 0),
}

local function animId(key)
	local e = AnimIds[key]
	return e and (type(e) == "table" and e.id or e) or nil
end

local function buildSoldier(tpl, post)
	local callsign = post:GetAttribute("Callsign") or "JGSDF"
	local m = tpl:Clone()
	m.Name = "Ally_" .. callsign
	for _, c in ipairs(m:GetDescendants()) do
		if c:IsA("ValueBase") or c:IsA("BaseScript") or c:IsA("ProximityPrompt") or c:IsA("BillboardGui") then c:Destroy() end
	end
	-- the high-poly JGSDF soldier (ServerStorage.WardKitTemplates.AK_Soldier, Blender ally_kit.py):
	-- one MeshPart per <Limb>_<Group>, welded to the R6 limb it belongs to
	local oldVis = m:FindFirstChild("AnomalyVisual")
	if oldVis then oldVis:Destroy() end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("Decal") or d:IsA("Accessory") or d:IsA("Shirt") or d:IsA("Pants") then d:Destroy() end
	end
	local kitT = ServerStorage:FindFirstChild("WardKitTemplates")
	local ak = kitT and kitT:FindFirstChild("AK_Soldier")
	if ak then
		local vis = Instance.new("Folder")
		vis.Name = "AllyVisual"
		vis.Parent = m
		for _, src in ipairs(ak.Visual:GetChildren()) do
			local limbKey = src.Name:match("^(%a+)_")
			local limbName = LIMB[limbKey]
			local limb = limbName and m:FindFirstChild(limbName)
			if limb then
				local p = src:Clone()
				p.Anchored = false
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
				p.Massless = true
				p.CFrame = limb.CFrame * CFrame.new(REST[limbKey]):Inverse() * src.CFrame
				local w = Instance.new("Weld")
				w.Part0 = limb
				w.Part1 = p
				w.C0 = CFrame.new(REST[limbKey]):Inverse() * src.CFrame
				w.Parent = p
				p.Parent = vis
			end
		end
	end
	for _, n in ipairs({ "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }) do
		local l = m:FindFirstChild(n)
		if l then l.Transparency = 1 end
	end
	local hum = m:FindFirstChildOfClass("Humanoid")
	hum.MaxHealth = 1e6
	hum.Health = 1e6
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.BreakJointsOnDeath = false
	hum.WalkSpeed = 7
	hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
	m:SetAttribute("Ally", true)
	-- the gun from the game's loadouts
	local weaponId = post:GetAttribute("Weapon") or "M4"
	local spec = Registry[weaponId] or Registry.M4
	local src = WeaponModels:FindFirstChild(spec.modelName or "TLN_M4")
	local arm = m:FindFirstChild("Right Arm")
	local gun, muzzle
	if src and arm then
		gun = src:Clone()
		gun.Name = "Gun"
		local handle = gun:FindFirstChild("Handle")
		for _, d in ipairs(gun:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = false
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
				d.Massless = true
			end
		end
		gun.Parent = m
		local motor = Instance.new("Motor6D")
		motor.Name = "WeaponGrip"
		motor.Part0 = arm
		motor.Part1 = handle
		motor.C0 = CFrame.new(tonumber(spec.gripPosX) or 0, tonumber(spec.gripPosY) or -1, tonumber(spec.gripPosZ) or 0.1)
			* CFrame.Angles(math.rad(tonumber(spec.gripRotX) or -81), math.rad(tonumber(spec.gripRotY) or -4), math.rad(tonumber(spec.gripRotZ) or 0))
		motor.Parent = arm
		muzzle = gun:FindFirstChild("End", true) or handle
	end
	-- name tag + talk prompt
	local head = m:FindFirstChild("Head")
	local bb = Instance.new("BillboardGui")
	bb.Name = "AllyTag"
	bb.Size = UDim2.fromOffset(200, 40)
	bb.StudsOffset = Vector3.new(0, 2.6, 0)
	bb.MaxDistance = 45
	bb.AlwaysOnTop = false
	bb.Adornee = head
	local t1 = Instance.new("TextLabel")
	t1.BackgroundTransparency = 1
	t1.Size = UDim2.new(1, 0, 0.6, 0)
	t1.Font = Enum.Font.GothamBold
	t1.TextScaled = true
	t1.TextColor3 = Color3.fromRGB(226, 220, 196)
	t1.TextStrokeTransparency = 0.4
	t1.Text = callsign:upper()
	t1.Parent = bb
	local t2 = Instance.new("TextLabel")
	t2.BackgroundTransparency = 1
	t2.Position = UDim2.fromScale(0, 0.6)
	t2.Size = UDim2.new(1, 0, 0.4, 0)
	t2.Font = Enum.Font.Gotham
	t2.TextScaled = true
	t2.TextColor3 = Color3.fromRGB(120, 200, 150)
	t2.TextStrokeTransparency = 0.5
	t2.Text = "陸上自衛隊 · ALLY"
	t2.Parent = bb
	bb.Parent = head
	local root = m:FindFirstChild("HumanoidRootPart")
	local pr = Instance.new("ProximityPrompt")
	pr.Name = "AllyTalk"
	pr.ActionText = "Talk"
	pr.ObjectText = callsign .. " · JGSDF"
	pr.HoldDuration = 0
	pr.MaxActivationDistance = 9
	pr.RequiresLineOfSight = false
	pr.Parent = root
	local lines = DEFAULT_LINES
	if post:GetAttribute("Lines") then
		lines = string.split(post:GetAttribute("Lines"), "|")
	end
	local li = math.random(1, #lines)
	pr.Triggered:Connect(function(player)
		li = li % #lines + 1
		if gameHint then gameHint:FireClient(player, ("%s: \"%s\""):format(callsign, lines[li]), "info") end
	end)
	return m, hum, root, head, muzzle, spec, weaponId
end

local function play(animator, key, looped, speed)
	local id = animId(key)
	if not id then return nil end
	local a = Instance.new("Animation")
	a.AnimationId = id
	local ok, tr = pcall(function() return animator:LoadAnimation(a) end)
	if not ok then return nil end
	tr.Looped = looped
	return tr
end

local function nearbyPlayers(pos, radius)
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if r and (r.Position - pos).Magnitude < radius then table.insert(list, p) end
	end
	return list
end

local PathfindingService = game:GetService("PathfindingService")

-- squad radio: recent contacts every soldier on the net can react to
local contacts = {}
local function radio(pos, from)
	local now = os.clock()
	for k = #contacts, 1, -1 do if now - contacts[k].t > 8 then table.remove(contacts, k) end end
	table.insert(contacts, { pos = pos, t = now, from = from })
end

local CONTACT_LINES = { "Contact!", "Contact front!", "Hostile - engaging!", "Teki da! Contact!", "Movement - engaging!" }
local DOWN_LINES = { "Target down.", "Got it.", "One less.", "Clear." }
local CHECK_LINES = { "Heard something...", "Checking it out.", "Movement. Moving up." }
local SUPPORT_LINES = { "Moving to support!", "On my way!", "Hold on - coming to you!" }
local RELOAD_LINES = { "Reloading!", "Changing mags!", "Cover me - reloading!" }
local BACK_LINES = { "Back on post.", "Area clear. Holding here." }
local function pick(t) return t[math.random(1, #t)] end
local COMPASS = { "north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west" }
local function compass(fromPos, toPos)
	local d = toPos - fromPos
	local a = math.deg(math.atan2(d.X, -d.Z))
	return COMPASS[(math.floor((a + 22.5) / 45) % 8) + 1]
end
local function flatDist(a, b) return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude end

local function run(post, tpl)
	local m, hum, root, head, muzzle, spec, weaponId = buildSoldier(tpl, post)
	local callsign = post:GetAttribute("Callsign") or "JGSDF"
	local home = post.CFrame
	local homePos = home.Position
	local patrolTo = post:GetAttribute("PatrolTo")
	local range = post:GetAttribute("Range")
	if range == nil then range = IS_LOBBY and 0 or 85 end
	local roamR = post:GetAttribute("RoamRadius")
	if roamR == nil then roamR = IS_LOBBY and 12 or 20 end
	local leash = post:GetAttribute("Leash")
	if leash == nil then leash = (range > 0) and 45 or 0 end
	local sight = range * 1.25
	-- feet on the post: root height above the bottom of the legs
	local leg = m:FindFirstChild("Left Leg") or m:FindFirstChild("Right Leg")
	local hip = leg and (root.Position.Y - (leg.Position.Y - leg.Size.Y / 2)) or 3
	local rootGoal = CFrame.new(homePos + Vector3.new(0, hip, 0)) * home.Rotation
	m:PivotTo(rootGoal * root.CFrame:ToObjectSpace(m:GetPivot()))
	local mobile = patrolTo ~= nil or roamR > 0 or leash > 0
	root.Anchored = not mobile
	m.Parent = allies
	m:SetAttribute("AllyState", "guard")
	local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)
	local idle = play(animator, "Weapon/Rifle Idle", true)
	local aim = play(animator, "Weapon/Rifle Aim", true)
	local shoot = play(animator, "Weapon/Rifle Shoot", false)
	local reload = play(animator, "Weapon/Rifle Reload", false)
	local walk = play(animator, "Weapon/Rifle Walk Forward", true)
	if idle then idle:Play(0.3) end

	local dmg = (tonumber(spec.damage) or 8) * DAMAGE_SCALE
	local pellets = tonumber(spec.pellets) or 1
	local interval = 1 / math.min(tonumber(spec.fireRate) or 6, 7)
	local mag = tonumber(spec.magazineSize) or 30
	local ammo = mag
	local fireSound = spec.fireSoundId
	local reloadSound = spec.reloadSoundId

	-- callout bubble over the head
	local bubble = Instance.new("BillboardGui")
	bubble.Name = "AllyCallout"
	bubble.Size = UDim2.fromOffset(190, 28)
	bubble.StudsOffset = Vector3.new(0, 3.9, 0)
	bubble.MaxDistance = 90
	bubble.Enabled = false
	bubble.Adornee = head
	local bl = Instance.new("TextLabel")
	bl.Size = UDim2.fromScale(1, 1)
	bl.BackgroundColor3 = Color3.fromRGB(14, 14, 12)
	bl.BackgroundTransparency = 0.3
	bl.Font = Enum.Font.GothamBold
	bl.TextScaled = true
	bl.TextColor3 = Color3.fromRGB(240, 212, 140)
	bl.Parent = bubble
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 4), UDim.new(0, 4)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
	pad.Parent = bl
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = bl
	bubble.Parent = head
	local calloutToken, lastCallout = 0, 0
	local function callout(text, force)
		local now = os.clock()
		if not force and now - lastCallout < 3 then return end
		lastCallout = now
		calloutToken += 1
		local tok = calloutToken
		bl.Text = text
		bubble.Enabled = true
		task.delay(2.4, function() if calloutToken == tok then bubble.Enabled = false end end)
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local gp = RaycastParams.new()
	gp.FilterType = Enum.RaycastFilterType.Exclude

	local function aimPoint(e)
		local p = e:FindFirstChild("Torso") or e:FindFirstChild("UpperTorso") or e:FindFirstChild("HumanoidRootPart")
		return p and p.Position
	end
	local function canSee(e, pos)
		local ex = { allies }
		for _, p in ipairs(Players:GetPlayers()) do if p.Character then table.insert(ex, p.Character) end end
		params.FilterDescendantsInstances = ex
		local from = head.Position
		local hit = workspace:Raycast(from, pos - from, params)
		return (not hit) or hit.Instance:IsDescendantOf(e), hit
	end
	-- ground under a point, skipping invisible blockers (boundary walls)
	local function groundAt(pos)
		local ex = { allies, workspace.Enemies }
		for _, p in ipairs(Players:GetPlayers()) do if p.Character then table.insert(ex, p.Character) end end
		for _ = 1, 3 do
			gp.FilterDescendantsInstances = ex
			local hit = workspace:Raycast(pos + Vector3.new(0, 6, 0), Vector3.new(0, -20, 0), gp)
			if not hit then return nil end
			if hit.Instance.Transparency < 0.9 then return hit.Position end
			table.insert(ex, hit.Instance)
		end
		return nil
	end
	local function leashed(pos)
		if leash <= 0 then return nil end
		local d = Vector3.new(pos.X - homePos.X, 0, pos.Z - homePos.Z)
		local p = pos
		if d.Magnitude > leash then p = homePos + d.Unit * leash end
		return groundAt(Vector3.new(p.X, math.max(p.Y, homePos.Y), p.Z)) or p
	end
	local function roamPoint()
		for _ = 1, 6 do
			local a = math.random() * math.pi * 2
			local r = 5 + math.random() * math.max(1, roamR - 5)
			local p = groundAt(homePos + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
			if p and math.abs(p.Y - homePos.Y) < 4 then return p end
		end
		return nil
	end

	-- movement: PathfindingService waypoints, repath every 2.5 s, unstick
	local path = PathfindingService:CreatePath({ AgentRadius = 1.8, AgentHeight = 5.5, AgentCanJump = false, WaypointSpacing = 4 })
	local goal, wps, wi, repathAt, stuckAt, lastP, fails, maxLen = nil, nil, 0, 0, 0, root.Position, 0, nil
	local function stop()
		goal, wps = nil, nil
		if mobile then hum:MoveTo(root.Position) end
	end
	-- maxPath: give up on a goal whose walking route is longer than this (a roam point that is
	-- close as the crow flies but behind a building); nil = any length (going home)
	local function moveTo(pos, speed, maxPath)
		if not mobile or not pos then return end
		hum.WalkSpeed = speed
		if goal and flatDist(goal, pos) < 3 then return end
		goal, wps, repathAt, fails, maxLen = pos, nil, 0, 0, maxPath
	end
	local function stepMove(now)
		if not goal then return false end
		if flatDist(root.Position, goal) < 2.5 then stop() return false end
		if now >= repathAt then
			repathAt = now + 2.5
			local ok = pcall(function() path:ComputeAsync(root.Position, goal) end)
			if ok and path.Status == Enum.PathStatus.Success then
				wps = path:GetWaypoints()
				wi = math.min(2, #wps)
				if maxLen then
					local len = 0
					for k = 2, #wps do len += (wps[k].Position - wps[k - 1].Position).Magnitude end
					if len > maxLen then stop() return false end
				end
			else
				wps = nil
				fails += 1
				if fails >= 2 then stop() return false end
				hum:MoveTo(goal)
			end
		end
		if wps then
			local w = wps[wi]
			while w and flatDist(root.Position, w.Position) < 2 and wi < #wps do
				wi += 1
				w = wps[wi]
			end
			if w then hum:MoveTo(w.Position) end
		end
		if now - stuckAt > 2 then
			if (root.Position - lastP).Magnitude < 1 then
				repathAt = 0
				fails += 1
				if fails >= 4 then stop() return false end
			end
			lastP, stuckAt = root.Position, now
		end
		return true
	end

	local function face(pos, alpha)
		local flat = Vector3.new(pos.X, root.Position.Y, pos.Z)
		if (flat - root.Position).Magnitude < 0.5 then return end
		root.CFrame = root.CFrame:Lerp(CFrame.lookAt(root.Position, flat), alpha)
	end
	local function broadcast(from, to, hitSomething)
		for _, p in ipairs(nearbyPlayers(root.Position, 380)) do
			shotRemote:FireClient(p, from, to, fireSound, hitSomething, m)
		end
	end

	-- perception: a 150-degree sight cone out to `sight`, plus anything within 22 studs
	-- (heard: footsteps, groans) whatever way the soldier faces; needs line of sight to shoot
	local COS_FOV = math.cos(math.rad(75))
	local function perceive()
		local cands, heard = {}, nil
		local lv = root.CFrame.LookVector
		local fwd = Vector3.new(lv.X, 0, lv.Z)
		fwd = fwd.Magnitude > 0.01 and fwd.Unit or Vector3.new(0, 0, -1)
		for _, e in ipairs(workspace.Enemies:GetChildren()) do
			local h = e:FindFirstChildOfClass("Humanoid")
			if h and h.Health > 0 and not e:GetAttribute("Spar") and not e:GetAttribute("Sparring") then
				local pos = aimPoint(e)
				if pos then
					local d = (pos - root.Position).Magnitude
					if d < sight then
						local to = Vector3.new(pos.X - root.Position.X, 0, pos.Z - root.Position.Z)
						local inCone = to.Magnitude < 0.1 or fwd:Dot(to.Unit) > COS_FOV
						if inCone or d < 22 then table.insert(cands, { e, d, pos }) end
						if d < 22 and (not heard or d < heard[2]) then heard = { pos, d } end
					end
				end
			end
		end
		table.sort(cands, function(a, b) return a[2] < b[2] end)
		for k = 1, math.min(#cands, 3) do
			if canSee(cands[k][1], cands[k][3]) then return cands[k][1], cands[k][3], heard and heard[1] end
		end
		return nil, nil, heard and heard[1]
	end
	-- an anomaly closing on a survivor near our ground
	local function protectPos()
		for _, p in ipairs(Players:GetPlayers()) do
			local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			local ph = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			if r and ph and ph.Health > 0 and flatDist(r.Position, homePos) < leash + 15 then
				for _, e in ipairs(workspace.Enemies:GetChildren()) do
					local eh = e:FindFirstChildOfClass("Humanoid")
					local er = e:FindFirstChild("HumanoidRootPart")
					if eh and er and eh.Health > 0 and not e:GetAttribute("Spar") and not e:GetAttribute("Sparring") and (er.Position - r.Position).Magnitude < 24 then
						return er.Position
					end
				end
			end
		end
		return nil
	end

	local target, lastKnown, lastSeenAt = nil, nil, 0
	local alertPos, alertUntil, alertKind = nil, 0, nil
	local nextPerceive, nextShot, burstLeft, pauseUntil, hintAt = 0, 0, 0, 0, 0
	local mode, modeUntil = "guard", os.clock() + math.random(6, 14)
	local roamGoal, patrolLeg = nil, false
	local scanYaw, nextScan = 0, 0
	local lingerBase = home.Rotation
	local wasBusy = false

	local function setState(st)
		if m:GetAttribute("AllyState") ~= st then m:SetAttribute("AllyState", st) end
	end

	local function routine(now)
		local atHome = flatDist(root.Position, homePos) < 3
		if mode == "return" then
			if atHome or not mobile then
				stop()
				mode, modeUntil = "guard", now + math.random(10, 22)
				if wasBusy then callout(pick(BACK_LINES)) wasBusy = false end
			else
				moveTo(homePos, 7)
			end
		elseif mode == "guard" then
			if not atHome and mobile then mode = "return" return end
			if now >= nextScan then nextScan, scanYaw = now + 3 + math.random() * 3, math.random(-45, 45) end
			root.CFrame = root.CFrame:Lerp(CFrame.new(root.Position) * home.Rotation * CFrame.Angles(0, math.rad(scanYaw), 0), 0.06)
			if now >= modeUntil and mobile and (roamR > 0 or patrolTo) then
				local p
				if patrolTo then
					patrolLeg = not patrolLeg
					p = patrolLeg and patrolTo or homePos
				else
					p = roamPoint()
				end
				if p and flatDist(p, root.Position) > 3 then
					roamGoal, mode = p, "roam"
					moveTo(p, 7, patrolTo and nil or roamR * 2 + 6)
				else
					modeUntil = now + 5
				end
			end
		elseif mode == "roam" then
			if not goal or (roamGoal and flatDist(root.Position, roamGoal) < 3) then
				stop()
				local lv = root.CFrame.LookVector
				lingerBase = CFrame.lookAt(Vector3.zero, Vector3.new(lv.X, 0, lv.Z)).Rotation
				mode, modeUntil = "linger", now + 4 + math.random() * 5
			end
		elseif mode == "linger" then
			if flatDist(root.Position, homePos) > roamR + 10 then mode = "return" return end
			if now >= nextScan then nextScan, scanYaw = now + 2 + math.random() * 2, math.random(-70, 70) end
			root.CFrame = root.CFrame:Lerp(CFrame.new(root.Position) * lingerBase * CFrame.Angles(0, math.rad(scanYaw), 0), 0.06)
			if now >= modeUntil then
				if roamR > 0 and not patrolTo and math.random() < 0.4 then
					local p = roamPoint()
					if p then roamGoal, mode = p, "roam" moveTo(p, 7, roamR * 2 + 6) return end
				end
				mode = "return"
			end
		end
	end

	while m.Parent and post.Parent do
		local now = os.clock()
		-- perception (every 0.3 s)
		if range > 0 and now >= nextPerceive then
			nextPerceive = now + 0.3
			local seen, pos, heard = perceive()
			if seen then
				if not target then
					callout(pick(CONTACT_LINES), true)
					radio(pos, m)
					if gameHint and now > hintAt then
						hintAt = now + 30
						for _, p in ipairs(nearbyPlayers(root.Position, 45)) do
							gameHint:FireClient(p, ("%s: \"Contact %s!\""):format(callsign, compass(root.Position, pos)), "info")
						end
					end
				end
				target = seen
				lastKnown, lastSeenAt = pos, now
			elseif not target then
				if heard then
					if not alertPos or now > alertUntil then callout(pick(CHECK_LINES)) end
					alertPos, alertUntil, alertKind = heard, now + 8, "heard"
				elseif leash > 0 and (not alertPos or now > alertUntil) then
					for _, c in ipairs(contacts) do
						if c.from ~= m and now - c.t < 6 and flatDist(c.pos, root.Position) < 90 and flatDist(c.pos, homePos) < leash + range * 0.8 then
							callout(pick(SUPPORT_LINES))
							alertPos, alertUntil, alertKind = c.pos, now + 8, "radio"
							break
						end
					end
					if not alertPos or now > alertUntil then
						local pp = protectPos()
						if pp then alertPos, alertUntil, alertKind = pp, now + 5, "protect" end
					end
				end
			end
		end
		-- target still alive?
		if target then
			local th = target.Parent and target:FindFirstChildOfClass("Humanoid")
			if not th or th.Health <= 0 then
				callout(pick(DOWN_LINES), true)
				target, lastKnown = nil, nil
			end
		end
		local engaged = false
		if target then
			wasBusy = true
			local pos = aimPoint(target)
			local d = pos and (pos - root.Position).Magnitude or math.huge
			local visible = pos and d < range and canSee(target, pos)
			if visible then
				engaged = true
				setState("engage")
				lastKnown, lastSeenAt = pos, now
				if goal then stop() end
				if walk and walk.IsPlaying then walk:Stop(0.2) end
				if aim and not aim.IsPlaying then aim:Play(0.2) end
				face(pos, 0.35)
				if ammo <= 0 then
					if reload then reload:Play(0.1) end
					if math.random() < 0.6 then callout(pick(RELOAD_LINES), true) end
					if reloadSound then
						for _, p in ipairs(nearbyPlayers(root.Position, 120)) do shotRemote:FireClient(p, nil, root.Position, reloadSound, false, m) end
					end
					task.wait(2.2)
					ammo = mag
				elseif now >= nextShot and now >= pauseUntil then
					if burstLeft <= 0 then burstLeft = (pellets > 1) and 1 or math.random(3, 6) end
					burstLeft -= 1
					ammo -= 1
					nextShot = now + interval
					if burstLeft <= 0 then pauseUntil = now + ((pellets > 1) and 0.9 or (0.45 + math.random() * 0.7)) end
					if shoot then shoot:Play(0.05) end
					local chance = math.clamp(0.82 - d / range * 0.4, 0.35, 0.85)
					local hits = 0
					for _ = 1, pellets do if math.random() < chance then hits += 1 end end
					local th = target:FindFirstChildOfClass("Humanoid")
					if hits > 0 and th then th:TakeDamage(dmg * hits) end
					local from = muzzle and muzzle.Position or head.Position
					local to = pos + (hits > 0 and Vector3.zero or Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 4)
					broadcast(from, to, hits > 0)
				end
			elseif lastKnown and now - lastSeenAt < 5 and leash > 0 then
				-- lost sight or out of range: close in on the leash to find a firing line
				setState("pursue")
				if aim and aim.IsPlaying then aim:Stop(0.2) end
				moveTo(leashed(lastKnown), 13, leash * 2)
			else
				target = nil
			end
		end
		if not target then
			if aim and aim.IsPlaying then aim:Stop(0.3) end
			if alertPos and now < alertUntil and leash > 0 then
				wasBusy = true
				setState(alertKind == "heard" and "investigate" or "support")
				local g = leashed(alertPos)
				if g and flatDist(root.Position, g) > 3 then
					moveTo(g, alertKind == "heard" and 9 or 13, leash * 2)
				else
					if goal then stop() end
					face(alertPos, 0.2)
				end
			else
				alertPos = nil
				if mode ~= "guard" and mode ~= "return" and wasBusy then mode = "return" end
				setState(mode)
				routine(now)
			end
		end
		stepMove(now)
		-- legs: walk cycle while moving
		if walk then
			local v = root.AssemblyLinearVelocity
			local spd = Vector3.new(v.X, 0, v.Z).Magnitude
			if spd > 1.2 and not engaged then
				if not walk.IsPlaying then walk:Play(0.25) end
				walk:AdjustSpeed(math.clamp(spd / 9, 0.6, 1.6))
			elseif walk.IsPlaying then
				walk:Stop(0.25)
			end
		end
		task.wait(0.1)
	end
end

local tpl = findTemplate()
if not tpl then
	warn("[AllyService] no soldier template (Anom_Soldier) in this place")
	return
end
local n = 0
for _, post in ipairs(postsFolder:GetChildren()) do
	if post:IsA("BasePart") then
		n += 1
		task.spawn(function()
			local ok, err = pcall(run, post, tpl)
			if not ok then warn("[AllyService] post " .. post.Name .. ": " .. tostring(err)) end
		end)
	end
end
print(("[AllyService] Active - %d soldiers on post%s"):format(n, IS_LOBBY and " (lobby: guard only)" or ""))
