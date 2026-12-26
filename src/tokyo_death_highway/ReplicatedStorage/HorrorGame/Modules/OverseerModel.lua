--!nocheck
-- OverseerModel (shared ModuleScript, Ward + Highway: keep identical) - rebuilt Dec 23 2026
-- The two directors: SIGNAL 121.5 (the Broadcaster) and 88.8 MHz ORACLE KAGURA.
-- They used to be ~46 plain parts each, put together here. Now they are sculpted, baked models
-- (Blender: Tools\ward_kit\director_kit.py, Assets\Directors_HQ) in ReplicatedStorage.HorrorGame
-- .DirectorModels, and this module only builds a copy and says where every piece is at time t.
--   M.build(opts) / M.buildOracle(opts)   opts: scale, forViewport, shootable, baseCFrame
--   rig:pivot(cf)  rig:updateLanterns(t)  rig:setSpeaking(speaking, t)  rig:flashGlitch(dur)
-- HUD portrait (ViewportFrame): the pieces are placed directly, every frame.
-- In the world: the server moves only the Root and writes the attributes Speaking / Glitch; every
-- client moves the jaw, reels, bells and lanterns itself (StarterPlayerScripts.DirectorMotion), so
-- the drone costs one moving part on the network instead of 46, and glides instead of stepping.
local M = {}

local HG = game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame")
local rad, sin, cos, abs, noise = math.rad, math.sin, math.cos, math.abs, math.noise

-- a turn about a point
local function about(p, r) return CFrame.new(p) * r * CFrame.new(-p) end

local HINGE = Vector3.new(0, 1.608, -0.794)   -- the jaw
local NECK = Vector3.new(0, 0.50, 0.05)
local WAIST = Vector3.new(0, -1.55, 0.05)
local REEL_Y, REEL_Z = -0.42, -0.53

-- chatter: how far the mouth is open while talking, 0..1 (syllables, with short stops)
local function talk(t)
	local gate = noise(t * 1.7, 4.2) > -0.28 and 1 or 0.12
	return gate * (0.25 + 0.75 * abs(sin(t * 9.5) * cos(t * 5.3 + 1)))
end

-- name of the piece -> where it is, from its place in the model (scale 1)
local POSE = {}
function POSE.Signal(t, speaking, glitch)
	local out = {}
	local jerk = glitch and CFrame.Angles(rad(9) * noise(t * 31, 2), rad(16) * noise(t * 27, 5), rad(13) * noise(t * 35, 9)) or CFrame.identity
	local tilt = CFrame.Angles(rad(speaking and 3.2 * sin(t * 4.1) or 1.2 * sin(t * 0.8)), rad(5 * noise(t * 0.45, 1.7)), rad(4 * noise(t * 0.6, 7.7)))
	-- now and then the whole set twitches, like a picture losing its hold
	local tw = noise(t * 0.9, 31.4)
	if tw > 0.42 then tilt *= CFrame.Angles(0, 0, rad(7) * sin(t * 60)) end
	local head = about(NECK, tilt * jerk)
	out.TV, out.Screen, out.Mask, out.Lamp = head, head, head, head
	local open = speaking and (4 + 15 * talk(t)) or (1.5 + 1.2 * sin(t * 1.1))
	out.Jaw = head * about(HINGE, CFrame.Angles(-rad(open), 0, 0))
	local spin = t * (speaking and 5.5 or 0.7)
	out.ReelL = CFrame.new(-0.36, REEL_Y, REEL_Z) * CFrame.Angles(0, 0, spin)
	out.ReelR = CFrame.new(0.36, REEL_Y, REEL_Z) * CFrame.Angles(0, 0, spin * 0.82 + 0.7)
	local sway = CFrame.Angles(rad(3.4 * sin(t * 1.3)), 0, rad(3 * sin(t * 0.9 + 1)))
	out.Ropes = about(WAIST, sway)
	out.Arms = about(Vector3.new(0, 0, 0), CFrame.Angles(rad(speaking and 3.5 * sin(t * 3.2) or 1.3 * sin(t * 1.1)), 0, 0))
	for i = 0, 1 do
		local a = t * 0.8 + i * math.pi
		out["Lantern" .. (i + 1)] = CFrame.new(cos(a) * 2.75, -1.35 + 0.28 * sin(t * 1.7 + i * 2), sin(a) * 1.55 - 0.15)
			* CFrame.Angles(rad(7) * sin(t * 1.9 + i), rad(24) * sin(t * 0.5 + i * 2.6), rad(8) * sin(t * 1.5 + i * 2)) -- the writing stays in front
	end
	return out
end
function POSE.Oracle(t, speaking, glitch)
	local out = {}
	local nod = CFrame.Angles(rad(speaking and 3 * sin(t * 2.2) or 1.4 * sin(t * 0.7)), rad(5 * sin(t * 0.43)), rad(3.2 * sin(t * 0.6 + 1)))
	if glitch then nod *= CFrame.Angles(0, rad(8) * sin(t * 19), 0) end
	local head = about(Vector3.new(0, 0.85, 0.2), nod)
	out.Mask, out.Crown, out.Ornament = head, head, head
	out.Hair = about(Vector3.new(0, 2.2, 0.3), CFrame.Angles(rad(1.6 * sin(t * 0.9)), 0, rad(1.8 * sin(t * 0.7)))) * about(Vector3.new(0, 0.85, 0.2), CFrame.identity:Lerp(nod, 0.6))
	out.Mirror = CFrame.new(0, 1.66, 0.72) * CFrame.Angles(0, 0, t * 0.22)
	-- the bells: a slow lift, then a burst of shaking
	local burst = speaking and math.max(0, sin(t * 1.9)) or math.max(0, sin(t * 0.35)) ^ 8
	out.Suzu = CFrame.new(1.80, -0.50 + 0.10 * burst, -0.86) * CFrame.Angles(rad(-18 + 7 * burst * sin(t * 26)), rad(9) * burst * sin(t * 31), rad(-10 + 9 * burst * sin(t * 23)))
	out.Tails = about(Vector3.new(0, -0.35, 0.8), CFrame.Angles(rad(4 * sin(t * 0.8)), rad(5 * sin(t * 0.55 + 1)), 0))
	for i = 1, 4 do
		local a = t * (speaking and 0.9 or 0.45) + i * math.pi / 2
		out["Magatama" .. i] = CFrame.new(cos(a) * 2.45, 1.15 + 0.35 * sin(t * 1.2 + i * 1.9), sin(a) * 1.7 - 0.1)
			* CFrame.Angles(0, -a + math.pi / 2, rad(12) * sin(t * 1.6 + i))
	end
	return out
end

local function groupOf(name)
	return name:match("^(.-)_%d+$") or name
end

-- where every part of a rig belongs, relative to the root, at time t
function M.pose(kind, t, speaking, glitch)
	return POSE[kind](t, speaking, glitch)
end
local function scaled(cf, s)
	return CFrame.new(cf.Position * s) * cf.Rotation
end

local LAMP_ON, LAMP_OFF = Color3.fromRGB(196, 34, 22), Color3.fromRGB(58, 12, 9)

local function make(kind, opts, names)
	opts = opts or {}
	local S = opts.scale or 1
	local forViewport = opts.forViewport == true
	local store = HG:FindFirstChild("DirectorModels") or HG:WaitForChild("DirectorModels", 10)
	local src = store and store:FindFirstChild(kind)
	local model
	if src then
		model = src:Clone()
	else
		warn("[OverseerModel] ReplicatedStorage.HorrorGame.DirectorModels." .. kind .. " is missing")
		model = Instance.new("Model")
		local r = Instance.new("Part")
		r.Name, r.Size, r.Transparency = "Root", Vector3.one * 0.5, 1
		r.Parent = model
	end
	model.Name = forViewport and names[1] or names[2]
	local root = model:FindFirstChild("Root")
	root.Anchored, root.CanCollide, root.CanQuery, root.CanTouch, root.Transparency = true, false, false, false, 1
	model.PrimaryPart = root

	local pieces = {}  -- { part, group, rest (from the root, scale 1) }
	for _, p in ipairs(model:GetChildren()) do
		if p:IsA("BasePart") and p ~= root then
			if forViewport and p:GetAttribute("WorldOnly") then
				p:Destroy()
			else
				table.insert(pieces, { part = p, group = groupOf(p.Name), rest = root.CFrame:ToObjectSpace(p.CFrame) })
			end
		end
	end
	if S ~= 1 then model:ScaleTo(S) end

	local rig = { model = model, root = root, kind = kind, scale = S, pieces = pieces, cf = CFrame.identity, glitchUntil = 0, talking = false }

	if forViewport then
		local parts, cfs = {}, {}
		for i, e in ipairs(pieces) do e.part.Anchored = true; parts[i] = e.part end
		local lamp = model:FindFirstChild("Lamp")
		local function place(t)
			local pose = POSE[kind](t, rig.talking, os.clock() < rig.glitchUntil)
			for i, e in ipairs(pieces) do
				local g = pose[e.group]
				cfs[i] = rig.cf * scaled(g and g * e.rest or e.rest, S)
			end
			root.CFrame = rig.cf
			if model.Parent then workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged) end
			for i, p in ipairs(parts) do if p.CFrame ~= cfs[i] then p.CFrame = cfs[i] end end
		end
		function rig:pivot(cf) self.cf = cf end
		function rig:updateLanterns() end
		function rig:setSpeaking(speaking, t)
			self.talking = speaking == true
			if lamp then lamp.Color = self.talking and LAMP_ON or LAMP_OFF end
			place(t or os.clock())
		end
		function rig:flashGlitch(dur) self.glitchUntil = os.clock() + (dur or 0.22) end
		if opts.baseCFrame then rig.cf = opts.baseCFrame end
		place(0)
	else
		local pose0 = POSE[kind](0, false, false)
		for _, e in ipairs(pieces) do
			local p = e.part
			local g = pose0[e.group]
			local c0 = scaled(g and g * e.rest or e.rest, S)
			p.CFrame = root.CFrame * c0
			p.Anchored, p.CanCollide, p.CanTouch, p.Massless = false, false, false, true
			local target = opts.shootable == true and p:GetAttribute("Target") == true
			p.CanQuery = target
			if target then p:SetAttribute("OverseerTarget", "drone") end
			local j = Instance.new("Motor6D")
			j.Name = "DirectorJoint"
			j.Part0, j.Part1, j.C0 = root, p, c0
			j.Parent = p
		end
		model:SetAttribute("Director", kind)
		model:SetAttribute("Speaking", false)
		local glitches = 0
		function rig:pivot(cf) self.cf = cf; root.CFrame = cf end
		function rig:updateLanterns() end      -- the clients do this
		function rig:setSpeaking(speaking)
			speaking = speaking == true
			if speaking ~= self.talking then
				self.talking = speaking
				model:SetAttribute("Speaking", speaking)
			end
		end
		function rig:flashGlitch(dur)
			glitches += 1
			model:SetAttribute("Glitch", glitches + math.clamp(dur or 0.22, 0.05, 0.9)) -- count . seconds
		end
		if opts.baseCFrame then rig:pivot(opts.baseCFrame) end
	end
	return rig
end

function M.build(opts) return make("Signal", opts, { "BroadcasterPortrait", "BroadcasterDrone" }) end
function M.buildOracle(opts) return make("Oracle", opts, { "OracleKaguraPortrait", "OracleKaguraLantern" }) end

-- client side of the world model: call every frame ------------------------------
-- returns an object with step(dt), or nil if it isn't a director
function M.animator(model)
	local kind = model:GetAttribute("Director")
	local root = model:FindFirstChild("Root")
	if not kind or not POSE[kind] or not root then return nil end
	local S = model:GetScale()
	local joints = {}
	local function add(p)
		local j = p:IsA("BasePart") and p:FindFirstChild("DirectorJoint")
		if j then
			local g0 = POSE[kind](0, false, false)[groupOf(p.Name)]
			local un = CFrame.new(j.C0.Position / S) * j.C0.Rotation
			table.insert(joints, { j = j, inv = j.C0:Inverse(), group = groupOf(p.Name), rest = g0 and g0:Inverse() * un or un })
		end
	end
	for _, p in ipairs(model:GetChildren()) do add(p) end
	local conn = model.ChildAdded:Connect(function(p) task.defer(add, p) end)
	local lamp = model:FindFirstChild("Lamp")
	local glitchUntil, blend, t = 0, 0, os.clock()
	local gConn = model:GetAttributeChangedSignal("Glitch"):Connect(function()
		glitchUntil = os.clock() + (tonumber(model:GetAttribute("Glitch")) or 0) % 1
	end)
	local goal, shown, wrote = root.CFrame, root.CFrame, nil
	local A = {}
	-- the server moves the root 20 times a second: glide between its positions
	function A.glide(dt)
		if not root.Parent then return end
		local now = root.CFrame
		if now ~= wrote then goal = now end
		if (goal.Position - shown.Position).Magnitude > 25 then shown = goal end
		shown = shown:Lerp(goal, 1 - math.exp(-dt * 9))
		root.CFrame = shown
		wrote = root.CFrame
	end
	function A.step(dt)
		t += dt
		local speaking = model:GetAttribute("Speaking") == true
		blend += ((speaking and 1 or 0) - blend) * math.min(1, dt * 6)
		local pose = POSE[kind](t, blend > 0.5, os.clock() < glitchUntil)
		for _, e in ipairs(joints) do
			local g = pose[e.group]
			if g and e.j.Parent then e.j.Transform = e.inv * scaled(g * e.rest, S) end
		end
		if lamp then lamp.Color = speaking and LAMP_ON or LAMP_OFF end
	end
	function A.destroy() conn:Disconnect(); gConn:Disconnect() end
	return A
end

return M
