local EnemyDirector = {}

local MAX_ATTACKERS   = 4
local MIN_ATTACK_GAP  = 0.3

local activeAttackers = {}
local surroundSet     = {}   -- model -> true, O(1) membership
local surroundList    = {}   -- ordered list for cleanup
local lastAttackStart = 0
local surroundPhase   = {}
local lastCleanup     = 0
local CLEANUP_INTERVAL = 1.0

local function isAlive(model)
	local h = model and model:FindFirstChildOfClass("Humanoid")
	return model and model.Parent and h and h.Health > 0
end

local function cleanupAttackers()
	for model in pairs(activeAttackers) do
		if not isAlive(model) then activeAttackers[model] = nil end
	end
end

local function cleanupQueue()
	local now = os.clock()
	if now - lastCleanup < CLEANUP_INTERVAL then return end
	lastCleanup = now
	local i = 1
	while i <= #surroundList do
		local m = surroundList[i]
		if not isAlive(m) then
			surroundSet[m] = nil
			surroundPhase[m] = nil
			table.remove(surroundList, i)
		else
			i += 1
		end
	end
end

local function attackerCount()
	local n = 0
	for _ in pairs(activeAttackers) do n += 1 end
	return n
end

local function inQueue(model)
	return surroundSet[model] ~= nil
end

function EnemyDirector.requestAttack(model)
	cleanupAttackers(); cleanupQueue()
	if not model then return false end
	if activeAttackers[model] then return true end

	local swarm = workspace:GetAttribute("War_Kind") == "swarm" -- a swarm does not wait its turn
	if attackerCount() >= (swarm and 14 or MAX_ATTACKERS) then
		if not inQueue(model) then
			surroundSet[model] = true
			table.insert(surroundList, model)
		end
		return false
	end

	local now = os.clock()
	if now - lastAttackStart < (swarm and 0.06 or MIN_ATTACK_GAP) then
		if not inQueue(model) then
			surroundSet[model] = true
			table.insert(surroundList, model)
		end
		return false
	end

	lastAttackStart = now
	activeAttackers[model] = true

	if inQueue(model) then
		surroundSet[model] = nil
		for i, m in ipairs(surroundList) do
			if m == model then table.remove(surroundList, i); break end
		end
	end
	return true
end

function EnemyDirector.releaseAttack(model)
	if model then
		activeAttackers[model] = nil
		surroundPhase[model]   = nil  
	end
end

local SURROUND_RADIUS   = 6.2   
local SURROUND_SPEED    = 0.45  

function EnemyDirector.getSurroundPosition(model, playerRoot)
	if not playerRoot then return nil end

	if not surroundPhase[model] then
		local hash = 0
		for c in tostring(model):gmatch(".") do
			hash = (hash * 31 + string.byte(c)) % 1000
		end
		surroundPhase[model] = (hash / 1000) * 2 * math.pi
	end

	local angle = surroundPhase[model] + os.clock() * SURROUND_SPEED

	local pos = playerRoot.Position
		+ Vector3.new(math.cos(angle), 0, math.sin(angle)) * SURROUND_RADIUS

	return pos
end

function EnemyDirector.setMaxAttackers(count)
	MAX_ATTACKERS = math.max(1, math.floor(tonumber(count) or MAX_ATTACKERS))
end

return EnemyDirector

-- (swarm 1) Jan 2 2027
