local LocalAnimations = require(script.Parent.LocalAnimations)

local EnemyAnimator = {}
EnemyAnimator.__index = EnemyAnimator

local VALID_EMPTY = {
	[""] = true,
	["0"] = true,
	["rbxassetid://0"] = true,
	["rbxassetid://"] = true,
}

local function normalizeId(id)
	if not id or VALID_EMPTY[tostring(id)] then return nil end
	local value = tostring(id)
	if value:match("^%d+$") then
		return "rbxassetid://" .. value
	end
	return value
end

function EnemyAnimator.new(model, config)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if humanoid and not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end

	local self = setmetatable({
		model = model,
		humanoid = humanoid,
		animator = animator,
		tracks = {},
		current = nil,
	}, EnemyAnimator)

	local NON_LOOPED = {
		attack=true, attack2=true, attack3=true, stagger=true, death=true,
		hit1=true, hit2=true, hit3=true, getUp=true,
		grabStart=true, grabEnd=true,
	}
	local LOOPED = { grabLoop=true }

	local anims = config.Animations or {}
	for name, id in pairs(anims) do
		local looped = LOOPED[name] == true or (NON_LOOPED[name] ~= true)
		self:load(name, id, looped)
	end

	return self
end

function EnemyAnimator:load(name, id, looped)
	id = normalizeId(id)
	if not self.animator or not id then return nil end

	local anim = Instance.new("Animation")
	anim.AnimationId = LocalAnimations.resolve(id)
	local track = self.animator:LoadAnimation(anim)
	track.Looped = looped == true
	track.Priority = (name == "idle") and Enum.AnimationPriority.Idle or Enum.AnimationPriority.Movement
	if name == "attack" or name == "attack2" or name == "attack3" or name == "stagger" or name == "death"
			or name == "hit1" or name == "hit2" or name == "hit3" or name == "getUp"
			or name == "grabStart" or name == "grabLoop" or name == "grabEnd" then
		track.Priority = Enum.AnimationPriority.Action3
	end
	self.tracks[name] = track
	return track
end

function EnemyAnimator:play(name, fade, speed)
	local track = self.tracks[name]
	if not track then return nil end
	if self.current == track and track.IsPlaying then
		if speed then track:AdjustSpeed(speed) end
		return track
	end

	local previous = self.current
	self.current = track
	if previous and previous ~= track and previous.IsPlaying then
		previous:Stop(fade or 0.18)
	end

	if not track.IsPlaying then
		track:Play(fade or 0.18, 1, speed or 1)
	elseif speed then
		track:AdjustSpeed(speed)
	end
	return track
end

function EnemyAnimator:playAction(name, fade)
	if name == "attack" and self.tracks.attack2 then -- (blocks 1) never twice the same blow
		local n
		repeat n = ({ "attack", "attack2", "attack3" })[math.random(3)] until self.tracks[n] and n ~= self._blow
		self._blow = n name = n
	end
	local track = self.tracks[name]
	if not track then return nil end
	local actionTracks = {
		"attack", "attack2", "attack3", "stagger", "death", "hit1", "hit2", "hit3",
		"getUp", "grabStart", "grabLoop", "grabEnd",
	}
	for _, actionName in ipairs(actionTracks) do
		local other = self.tracks[actionName]
		if other and other ~= track and other.IsPlaying then
			other:Stop(fade or 0.08)
		end
	end
	if track.IsPlaying then track:Stop(0.03) end
	track.TimePosition = 0
	track:Play(fade or 0.08, 1, 1)
	return track
end

function EnemyAnimator:updateDirectional(rootPart, moveDirection, running, walkSpeed, baseWalk, baseRun)
	if not rootPart or moveDirection.Magnitude < 0.05 then
		self:play("idle")
		return
	end

	if running and self.tracks.run then
		local speed = (baseRun and baseRun > 0) and (walkSpeed / baseRun) or 1
		self:play("run", 0.18, speed)
		return
	end

	local localDir = rootPart.CFrame:VectorToObjectSpace(moveDirection.Unit)
	local absX = math.abs(localDir.X)
	local absZ = math.abs(localDir.Z)
	local name
	if absZ >= absX then
		name = (localDir.Z < 0) and "walkFwd" or "walkBack"
	else
		name = (localDir.X < 0) and "strafeL" or "strafeR"
	end

	local speed = (baseWalk and baseWalk > 0) and (walkSpeed / baseWalk) or 1
	self:play(name, 0.18, speed)
end

function EnemyAnimator:playHit(fade)
	local now = os.clock()
	if (self._lastHitAt or 0) + 0.25 > now then return end

	local options = {}
	for _, name in ipairs({"hit1", "hit2", "hit3"}) do
		if self.tracks[name] and name ~= self._lastHitName then
			table.insert(options, name)
		end
	end
	if #options == 0 then
		for _, name in ipairs({"hit1", "hit2", "hit3"}) do
			if self.tracks[name] then table.insert(options, name) end
		end
	end
	if #options == 0 then return end

	local chosen = options[math.random(#options)]
	self._lastHitName = chosen
	self._lastHitAt   = now

	local track = self.tracks[chosen]
	if track.IsPlaying then track:Stop(0.04) end
	track.TimePosition = 0
	track:Play(fade or 0.06, 1, 1)
end

function EnemyAnimator:stopAll()
	for _, track in pairs(self.tracks) do
		if track.IsPlaying then track:Stop(0.1) end
	end
end

return EnemyAnimator

-- (blocks 1) Jan 2 2027
