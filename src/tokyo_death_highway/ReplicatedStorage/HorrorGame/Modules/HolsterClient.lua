-- HolsterClient (ReplicatedStorage.HorrorGame.Modules, used by WeaponController) - Dec 25 2026
-- Your own gun goes onto your back or hip when you put it away, and comes from there when you take it. It takes its time (WeaponFeel,
-- quick for a pistol, slow for a machine gun): no shooting, aiming or reloading before the gun is in your hands (H.busy).
-- The server does the same for everybody else (WeaponDisplayService); what hangs on you is the server's model ("Stowed").
local Players, RunService = game:GetService("Players"), game:GetService("RunService")
local Kit = require(script.Parent:WaitForChild("HolsterKit"))
local LocalAnimations = require(script.Parent:WaitForChild("LocalAnimations"))
local Registry = require(script.Parent:WaitForChild("ItemRegistry"))
local H = {}
local Feel = require(script.Parent:WaitForChild("WeaponFeel")) -- how long it takes with this gun (melee, pistol, SMG, rifle, sniper, machine gun)
local player = Players.LocalPlayer
local readyAt = 0
local token, veilUntil, veiled, get, leaving, now_ = 0, 0, nil, nil, nil, nil
local tracks = setmetatable({}, { __mode = "k" })

function H.kind(id)
	local s = id and Registry.get(id)
	if type(s) ~= "table" or s.isWeapon ~= true then return nil end
	return tostring(s.idleAnimId or ""):find("Pistol") and "hip" or "back"
end
local function rig()
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local an = h and h:FindFirstChildOfClass("Animator")
	if not an or h.Health <= 0 or not (c:FindFirstChild("UpperTorso") and c:FindFirstChild("LowerTorso") and c:FindFirstChild("RightHand")) then return nil end
	return c, an
end
local function play(an, key, k)
	if now_ then now_:Stop(0.08) end
	tracks[an] = tracks[an] or {}
	local t = tracks[an][key]
	if t == nil then
		local id = LocalAnimations.get(key, player.Character)
		if id then local a = Instance.new("Animation") a.AnimationId = id t = an:LoadAnimation(a) t.Priority, t.Looped = Enum.AnimationPriority.Action3, false else t = false end
		tracks[an][key] = t
	end
	if t then t:Play(0.05, 1, k) now_ = t end
end
local function show(model, v)
	if not model or not model.Parent then return end
	for _, d in ipairs(model:GetDescendants()) do if d:IsA("BasePart") then d.LocalTransparencyModifier = v end end
end
local function stowedOf(c, id)
	for _, m in ipairs(c:GetChildren()) do if m:GetAttribute("Stowed") == true and m:GetAttribute("WeaponId") == id then return m end end
end
local function dropLeaving() if leaving then leaving:Destroy() leaving = nil end end

-- the gun in the hand goes away. Gives back how long until the hand is free (0: nothing to see)
function H.leave(model, id)
	token += 1
	local my = token
	dropLeaving()
	local c, an = rig()
	local kind = H.kind(id)
	if not c or not kind or not model or not model.Parent then return 0 end
	local handle = model:FindFirstChild("Handle", true)
	local hand = c.RightHand
	local grip
	for _, m in ipairs(hand:GetChildren()) do if m:IsA("Motor6D") and m.Name == "WeaponGrip" and m.Part1 == handle then grip = m end end
	if not handle or not grip then return 0 end
	local g = model:Clone()
	for n in pairs(g:GetAttributes()) do g:SetAttribute(n, nil) end
	g.Name = "Leaving"
	for _, d in ipairs(g:GetDescendants()) do if d:IsA("BasePart") then d.LocalTransparencyModifier = 0 d.CanCollide, d.CanQuery, d.CanTouch, d.Massless, d.Anchored = false, false, false, true, false end end
	local h2 = g:FindFirstChild("Handle", true)
	local mo = Instance.new("Motor6D")
	mo.Name, mo.Part0, mo.Part1, mo.C0 = "WeaponGripL", hand, h2, grip.C0
	g.Parent = c
	mo.Parent = h2
	leaving = g
	local s = Kit.STOW[kind]
	local k = Feel.pace("stow", s, id, Registry.get(id))
	play(an, s.clip, k)
	task.delay(s.swap / k, function()
		if leaving ~= g or not g.Parent then return end
		if kind == "back" then Kit.glide(mo, c.UpperTorso, Kit.backSpot(c, g, h2, g:FindFirstChild("End", true) or h2), 0.16) else Kit.glide(mo, c.LowerTorso, Kit.hipSpot(c), 0.16) end
		local t0 = os.clock()
		while g.Parent and os.clock() - t0 < 1.2 and not stowedOf(c, id) do task.wait() end -- until the server's hangs there
		if leaving == g then leaving = nil end
		g:Destroy()
	end)
	return s.go / k
end
-- the next gun: hidden until the hand has it. true when this played (then no other draw clip is needed)
function H.enter(getModel, id, after)
	local c, an = rig()
	local kind = H.kind(id)
	if not c or not kind then return false end
	token += 1
	local my = token
	local d = Kit.DRAW[kind]
	local k = Feel.pace("draw", d, id, Registry.get(id))
	get, veilUntil = getModel, os.clock() + (after or 0) + d.swap / k
	readyAt = os.clock() + (after or 0) + d.len * 0.86 / k
	show(getModel(), 1)
	local add -- the server's copy takes over in the middle of it: that one is hidden from its first frame too
	add = c.ChildAdded:Connect(function(m)
		if os.clock() >= veilUntil then add:Disconnect() return end
		if m:GetAttribute("_TLNWeaponModel") then show(m, 1) end
	end)
	task.delay(3, function() add:Disconnect() end)
	local function go() if token == my then play(an, d.clip, k) end end
	if (after or 0) > 0 then task.delay(after, go) else go() end
	return true
end
-- something more urgent
function H.cut()
	if os.clock() < veilUntil or leaving then
		token += 1
		veilUntil, readyAt = 0, 0
		dropLeaving()
	end
	if now_ and now_.IsPlaying then now_:Stop(0.06) end
end
function H.wait(secs) readyAt = math.max(readyAt, os.clock() + secs) end -- something else is in the hands for that long (ItemHands)
function H.busy() return os.clock() < readyAt end -- the hands are still at it
RunService.RenderStepped:Connect(function()
	local on = os.clock() < veilUntil
	if on then
		local m = get and get()
		if m ~= veiled then veiled = m end
		show(m, 1)
	elseif veiled ~= nil or get then
		local m = get and get()
		get = nil
		if veiled and veiled ~= m then show(veiled, 0) end
		if not (_G.WEAPON_HIDDEN and _G.WEAPON_HIDDEN()) then show(m, 0) end
		veiled = nil
		local c = player.Character
		local id = m and m:GetAttribute("WeaponId")
		local s = c and id and stowedOf(c, id)
		if s then show(s, 1) end
	end
end)
return H
