-- HolsterKit (ReplicatedStorage.HorrorGame.Modules) - Dec 25 2026
-- Weapons that are carried, not only held: the long gun on the back, the pistol on the back of the hip, the knife on the belt.
-- They change place with a move of the arm (four clips), and only when the hand is there. Soldiers (SoldierBrain),
-- allies (AllyService) and players (WeaponDisplayService) all use this.
--   local c = Kit.new(model, hand, clip)              clip(key) -> AnimationTrack or nil
--   c:add("gun", { model, motor, home, kind = "back" | "hip" | "belt", inHand = bool, mark = function(inHand) end })
--   c:to("pistol", speed, done) -> seconds until it is ready
local TweenService = game:GetService("TweenService")
local Kit = {}
Kit.R6_GRIP = CFrame.new(0, -1, 0) * CFrame.Angles(math.rad(-90), 0, 0)

-- the clips, when the weapon changes hands in them, and when the next move may start
local STOW = {
	back = { clip = "Weapon/Sling Rifle", swap = 0.42, go = 0.47, len = 0.62 },
	hip = { clip = "Weapon/Holster Hip", swap = 0.21, go = 0.26, len = 0.42 },
}
local DRAW = {
	back = { clip = "Weapon/Unsling Rifle", swap = 0.20, len = 0.58 },
	hip = { clip = "Weapon/Draw Hip", swap = 0.16, len = 0.40 },
}
STOW.belt, DRAW.belt = STOW.hip, DRAW.hip
Kit.STOW, Kit.DRAW = STOW, DRAW
-- how fast people do it (Alex, Dec 25: not instant, 1 to 2 seconds): 1 = the clip as it was made
Kit.PACE = { back = 0.6, hip = 0.42, belt = 0.8 } -- one gun away and the next one out: about 1.7 s; only one of the two: about 1 s
Kit.NPC = 0.7

-- the grip of a weapon in the right hand (its numbers are from the R6 arm)
function Kit.grip(spec, hand)
	local c0 = CFrame.new(tonumber(spec.gripPosX) or 0, tonumber(spec.gripPosY) or -1, tonumber(spec.gripPosZ) or 0.1)
		* CFrame.Angles(math.rad(tonumber(spec.gripRotX) or -81), math.rad(tonumber(spec.gripRotY) or -4), math.rad(tonumber(spec.gripRotZ) or 0))
	if hand.Name ~= "RightHand" then return c0 end
	local att = hand:FindFirstChild("RightGripAttachment")
	return (att and att.CFrame or CFrame.new(0, -0.15, 0) * CFrame.Angles(math.rad(-90), 0, 0)) * Kit.R6_GRIP:Inverse() * c0
end
-- a knife: the wrist is cocked, the blade runs on along the forearm (the same as MeleeServer)
function Kit.bladeGrip(hand, tilt)
	local att = hand:FindFirstChild("RightGripAttachment")
	return CFrame.new(0, (hand.Name == "RightHand" and (att and att.Position.Y or -0.14) - 0.05 or -1), -0.15) * CFrame.Angles(math.rad(tilt or -60), 0, 0)
end
local function thick(m, name, base) -- how far the clothes, the vest and the pack stand out behind the body
	local b, u = m:FindFirstChild(name), m:FindFirstChild("U_" .. name)
	local z = math.max(b and b.Size.Z / 2 or 0.5, u and u:IsA("BasePart") and u.Size.Z / 2 or 0)
	for _, a in ipairs(b and name == "UpperTorso" and m:GetChildren() or {}) do
		local h = a:IsA("Accessory") and a:FindFirstChild("Handle")
		if h and h.Transparency < 1 then
			local r = b.CFrame:ToObjectSpace(h.CFrame)
			if math.abs(r.X) < 0.8 and math.abs(r.Y) < 1.1 and r.Z > -0.35 and h.Size.X > 0.7 and h.Size.Y > 0.7 then
				local half = math.abs(r.RightVector.Z) * h.Size.X / 2 + math.abs(r.UpVector.Z) * h.Size.Y / 2 + math.abs(r.LookVector.Z) * h.Size.Z / 2
				z = math.max(z, math.min(r.Z + half * 0.92, 1.7))
			end
		end
	end
	return z + base
end
-- the long gun: barrel down to the left, the grip behind the right shoulder, its thin side flat on the back
function Kit.backSpot(m, gun, handle, muzzle, lift)
	local b = handle.CFrame:VectorToObjectSpace(muzzle.Position - handle.Position)
	b = b.Magnitude > 0.05 and b.Unit or -Vector3.zAxis
	local lo, hi = Vector3.one * 1e4, Vector3.one * -1e4
	for _, d in ipairs(gun:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 1 then local q = handle.CFrame:PointToObjectSpace(d.Position) local h = d.Size.Magnitude * 0.25 lo, hi = lo:Min(q - Vector3.one * h), hi:Max(q + Vector3.one * h) end
	end
	if lo.X > hi.X then lo, hi = Vector3.zero, Vector3.zero end
	local size, mid = hi - lo, (hi + lo) / 2
	local t, ts
	for _, ax in ipairs({ Vector3.xAxis, Vector3.yAxis, Vector3.zAxis }) do
		if math.abs(ax:Dot(b)) < 0.7 then local s = math.abs(size:Dot(ax)) if not ts or s < ts then t, ts = ax, s end end
	end
	t = (t - b * t:Dot(b)).Unit
	local src = CFrame.fromMatrix(Vector3.zero, b, t)
	local dst = CFrame.fromMatrix(Vector3.zero, Vector3.new(-0.62, -0.78, 0).Unit, Vector3.zAxis)
	return CFrame.new(0.05, 0.1, thick(m, "UpperTorso", 0.26) + (lift or 0)) * (dst * src:Inverse()) * CFrame.new(-mid)
end
function Kit.hipSpot(m) return CFrame.fromMatrix(Vector3.new(0.80, 0.10, thick(m, "LowerTorso", 0.12)), Vector3.new(0, 0, -1), Vector3.new(-1, 0, 0), Vector3.new(0, 1, 0)) end
function Kit.beltSpot(m) local z = Vector3.new(0.97, 0.24, 0).Unit return CFrame.fromMatrix(Vector3.new(0.22, 0.24, thick(m, "LowerTorso", 0.10)), Vector3.zAxis, z:Cross(Vector3.zAxis), z) end
local PLACE = { back = "UpperTorso", hip = "LowerTorso", belt = "LowerTorso" }

-- another body part takes the weapon: it keeps its place in the world and glides the last bit
function Kit.glide(motor, part, c0, secs)
	if not motor.Parent or not motor.Part1 or not part.Parent then return end
	local rel = part.CFrame:ToObjectSpace(motor.Part1.CFrame * motor.C1)
	motor.Part0, motor.C0 = part, rel
	if (rel.Position - c0.Position).Magnitude > 4 then motor.C0 = c0 return end
	TweenService:Create(motor, TweenInfo.new(secs or 0.12, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { C0 = c0 }):Play()
end

local C = {}
C.__index = C
function Kit.new(m, hand, clip) return setmetatable({ m = m, hand = hand, clip = clip, W = {}, id = 0, tracks = {} }, C) end
function C:add(name, w)
	w.part = self.m:FindFirstChild(PLACE[w.kind])
	if not w.part or not w.motor then return false end
	w.spot = w.spot or (w.kind == "back" and Kit.backSpot(self.m, w.model, w.motor.Part1, w.muzzle or w.motor.Part1, w.lift)) or (w.kind == "hip" and Kit.hipSpot(self.m)) or Kit.beltSpot(self.m)
	self.W[name] = w
	if w.inHand then self.held = name else w.motor.Part0, w.motor.C0 = w.part, w.spot self:flag(w, false) end
	return true
end
function C:flag(w, on) -- "Stowed": nobody's left hand reaches for it, nobody takes it for the gun in the hands
	w.model:SetAttribute("Stowed", not on and true or nil)
	if w.mark then w.mark(on) end
end
function C:play(key, k)
	if self.now then self.now:Stop(0.09) self.now = nil end
	local t = self.tracks[key]
	if t == nil then t = self.clip(key) or false self.tracks[key] = t end
	if t then t.Looped = false t:Play(0.07, 1, k) self.now = t end
end
function C:cut() -- something more urgent: the arms are free again, whatever was on its way arrives at once
	self.id += 1
	if self.now then self.now:Stop(0.06) self.now = nil end
	for n, w in pairs(self.W) do
		if n == self.held and not w.inHand then self:take(n, 0.05) elseif n ~= self.held and w.inHand then self:stow(n, 0.05) end
	end
end
function C:stow(name, secs)
	local w = self.W[name]
	if not w or not w.inHand then return end
	w.inHand = false
	self:flag(w, false)
	Kit.glide(w.motor, w.part, w.spot, secs or 0.12)
end
function C:take(name, secs)
	local w = self.W[name]
	if not w or w.inHand then return end
	w.inHand = true
	Kit.glide(w.motor, self.hand, w.home, secs or 0.12)
	self:flag(w, true)
end
function C:to(what, k, done)
	if self.held == what then return 0 end
	k = k or Kit.NPC
	local from = self.held
	self.held = what
	self.id += 1
	local id, a, b, t = self.id, self.W[from or ""], self.W[what or ""], 0
	for n, w in pairs(self.W) do if n ~= what and n ~= from then self:stow(n, 0.1) end end
	if b and b.inHand then if self.now then self.now:Stop(0.1) self.now = nil end if done then done() end return 0 end -- it never left the hand
	if a and a.inHand then
		local c = STOW[a.kind]
		self:flag(a, false)
		self:play(c.clip, k)
		task.delay(c.swap / k, function() if self.held ~= from and self.m.Parent then self:stow(from, 0.13 / k) end end)
		t = (b and c.go or c.len) / k
	end
	if b then
		local c = DRAW[b.kind]
		local function go() if self.id == id and self.m.Parent then self:play(c.clip, k) end end
		if t > 0 then task.delay(t, go) else go() end
		task.delay(t + c.swap / k, function() if self.id == id and self.m.Parent then self:take(what, 0.12 / k) end end)
		t += c.len / k
	end
	if done then task.delay(t - 0.08, function() if self.id == id and self.m.Parent then done() end end) end
	return t
end
return Kit
