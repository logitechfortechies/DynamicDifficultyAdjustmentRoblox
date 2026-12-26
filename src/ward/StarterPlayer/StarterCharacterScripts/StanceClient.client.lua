--!nocheck
-- StanceClient (LocalScript, StarterCharacterScripts, all places) - Dec 26 2026
-- The legs while you crouch or lie down (clips of the module Stance; they weigh only the hips and the legs). The knee or the belly lies under everything
-- (priority Action), the steps go on top (Action2) by the way you move, blended for the diagonals, at the pace of your real speed: no sliding feet.
local RS, Players, RunService = game:GetService("ReplicatedStorage"), game:GetService("Players"), game:GetService("RunService")
local char = script.Parent
local hum, root = char:WaitForChild("Humanoid"), char:WaitForChild("HumanoidRootPart")
local animator = hum:WaitForChild("Animator")
local HG = RS:WaitForChild("HorrorGame")
local S = require(HG:WaitForChild("Modules"):WaitForChild("Stance"))
local remote = HG:WaitForChild("Remotes"):WaitForChild("Stance", 30)
if hum.RigType ~= Enum.HumanoidRigType.R15 then return end
local P = Enum.AnimationPriority
local T = {}
local function clip(name, pri, loop)
	local a = Instance.new("Animation")
	a.AnimationId = S.CLIPS["Stance/" .. name]
	local t = animator:LoadAnimation(a)
	t.Priority, t.Looped = pri, loop
	return { t = t, w = 0, s = 1 }
end
for _, n in ipairs({ "Crouch Idle", "Prone Idle" }) do T[n] = clip(n, P.Action, true) end
for _, n in ipairs({ "Crouch Forward", "Crouch Back", "Crouch Left", "Crouch Right", "Crawl Forward", "Crawl Back", "Crawl Left", "Crawl Right" }) do T[n] = clip(n, P.Action2, true) end
for _, n in ipairs({ "Get Down", "Get Up" }) do T[n] = clip(n, P.Action3, false) end
local SETS = { { "Crouch Forward", "Crouch Back", "Crouch Left", "Crouch Right" }, { "Crawl Forward", "Crawl Back", "Crawl Left", "Crawl Right" } }

local function weigh(x, w, fade)
	if w < 0.03 then
		if x.w > 0 then x.w = 0 x.t:Stop(fade or 0.16) end
	elseif x.w == 0 then
		x.w = w
		-- into step with the ones that are going already
		x.t:Play(fade or 0.16, w, x.s)
		for _, set in ipairs(SETS) do for _, n in ipairs(set) do local o = T[n] if o ~= x and o.w > 0 and o.t.Length > 0 and table.find(set, x.name) then x.t.TimePosition = o.t.TimePosition % math.max(x.t.Length, 0.1) end end end
	elseif math.abs(w - x.w) > 0.07 or (w == 1 and x.w ~= 1) then
		x.w = w
		x.t:AdjustWeight(w, fade or 0.14)
	end
end
for n, x in pairs(T) do x.name = n end
local function pace(x, s) if math.abs(s - x.s) > 0.05 then x.s = s x.t:AdjustSpeed(s) end end

-- lying down the chest and the hips are on the ground: they must not push the body up from it. The root part still stops at walls
local solid, soft = { "Head", "UpperTorso", "LowerTorso" }, nil
local softConn = RunService.Stepped:Connect(function()
	local low = (_G.STANCE == 2 or os.clock() < (_G.STANCE_LOCK or 0) + 0.15) and hum.Health > 0
	if low then
		soft = soft or {}
		for _, n in ipairs(solid) do
			local p = char:FindFirstChild(n)
			if p and p.CanCollide then soft[n] = true p.CanCollide = false end
		end
	elseif soft then
		if hum.Health > 0 and _G.IS_VAULTING ~= true then for n in pairs(soft) do local p = char:FindFirstChild(n) if p then p.CanCollide = true end end end
		soft = nil
	end
end)

local now_ = 0
local token = 0
local sentLean = 0
local function change(n)
	local was = now_
	now_ = n
	token += 1
	local my = token
	if remote then remote:FireServer(n, sentLean) end
	if n == 2 then
		T["Get Down"].t:Play(0.1, 1, T["Get Down"].t.Length > 0 and T["Get Down"].t.Length / S.DOWN or 1)
		task.delay(S.DOWN * 0.5, function() if my == token then weigh(T["Prone Idle"], 1, 0.1) weigh(T["Crouch Idle"], 0, 0.25) end end)
		task.delay(S.DOWN * 0.9, function() if my == token then T["Get Down"].t:Stop(0.18) end end)
	elseif was == 2 then
		T["Get Down"].t:Stop(0.1)
		if n == 1 then
			T["Get Up"].t:Play(0.1, 1, T["Get Up"].t.Length > 0 and T["Get Up"].t.Length / S.UP or 1)
			task.delay(S.UP * 0.45, function() if my == token then weigh(T["Crouch Idle"], 1, 0.1) weigh(T["Prone Idle"], 0, 0.2) end end)
			task.delay(S.UP * 0.9, function() if my == token then T["Get Up"].t:Stop(0.18) end end)
		else -- thrown out of it (a seat, a fall, a grab)
			weigh(T["Prone Idle"], 0, 0.2)
		end
	elseif n == 1 then
		weigh(T["Crouch Idle"], 1, 0.2)
	else
		T["Get Up"].t:Stop(0.2)
		weigh(T["Crouch Idle"], 0, 0.22)
	end
end
local conn
conn = RunService.Heartbeat:Connect(function(dt)
	if not char.Parent or hum.Health <= 0 then
		conn:Disconnect()
		softConn:Disconnect()
		for _, x in pairs(T) do x.t:Stop(0.1) end
		return
	end
	local want = _G.STANCE or 0
	if want ~= now_ then change(want) end
	local ln = _G.LEAN_KEY or 0
	if ln ~= sentLean then sentLean = ln if remote then remote:FireServer(now_, ln) end end
	-- the way you go, seen from your own body
	local v = root.CFrame:VectorToObjectSpace(root.AssemblyLinearVelocity)
	local speed = math.sqrt(v.X * v.X + v.Z * v.Z)
	local turning = _G.BODY_TURN_RATE or 0
	local busy = os.clock() < (_G.STANCE_LOCK or 0)
	for i, set in ipairs(SETS) do
		local on = now_ == i and not busy
		local f, b, l, r, rate = 0, 0, 0, 0, 1
		if on and speed > 0.5 then
			local x, z = v.X / speed, v.Z / speed
			f, b, l, r = math.max(0, -z), math.max(0, z), math.max(0, -x), math.max(0, x)
			local k = math.clamp(speed / (S.SPEED[i] * 0.35), 0, 1) / (f + b + l + r)
			f, b, l, r = f * k, b * k, l * k, r * k
			rate = math.clamp(speed / S.SPEED[i], 0.3, 1.6)
		elseif on and math.abs(turning) > 0.7 then -- turning on the spot: small steps round
			if turning > 0 then l = 0.5 else r = 0.5 end
			rate = math.clamp(math.abs(turning) / 3, 0.4, 1.2)
		end
		for j, w in ipairs({ f, b, l, r }) do
			local x = T[set[j]]
			if w > 0 then pace(x, rate) end
			weigh(x, w)
		end
	end
end)
