--!nocheck
-- HandWorkServer (Script, ServerScriptService, all places: keep identical) - Dec 23 2026
-- Passes on what a player's hands are doing to everybody near enough to see it (HandWork draws it), and lets
-- the server have an ally do the same: _G.TLN_HandWork(model, kind, position or nil, seconds, itemId or nil)
local Players = game:GetService("Players")
local remotes = game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Remotes")
local remote = remotes:FindFirstChild("HandWork") or Instance.new("RemoteEvent")
remote.Name = "HandWork"
remote.Parent = remotes

local KINDS = { shell84 = true, round40 = true, rocket7 = true, search = true, unlock = true, press = true, lever = true, revive = true, pour = true, wrench = true, load = true, take = true, heal = true,
	inject = true, eat = true, pray = true, point = true, talk = true, bag = true, bench = true, browse = true, glass = true, treat = true, setdown = true, hammer = true, hold = true, putback = true, wind = true, radio = true, rally = true }
local SEE = 160

local function near(pos, except)
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local r = p ~= except and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if r and (r.Position - pos).Magnitude < SEE then table.insert(list, p) end
	end
	return list
end

local bucket = {} -- player -> { tokens, time }
remote.OnServerEvent:Connect(function(p, what, kind, pos, dur, item)
	local now = os.clock()
	local b = bucket[p] or { 12, now }
	b[1], b[2] = math.min(12, b[1] + (now - b[2]) * 6), now
	bucket[p] = b
	if b[1] < 1 then return end
	b[1] -= 1
	local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
	if not root then return end
	if what == "stop" then
		for _, q in ipairs(near(root.Position, p)) do remote:FireClient(q, p.Character, "stop") end
		return
	end
	if what ~= "start" or type(kind) ~= "string" or not KINDS[kind] then return end
	if pos ~= nil then
		if typeof(pos) ~= "Vector3" or pos ~= pos then return end
		if (pos - root.Position).Magnitude > (kind == "point" and 600 or 25) then return end
	end
	dur = type(dur) == "number" and dur == dur and math.clamp(dur, 0.1, 8) or nil
	item = type(item) == "string" and #item < 40 and item or nil
	for _, q in ipairs(near(root.Position, p)) do remote:FireClient(q, p.Character, "start", kind, pos, dur, item) end
end)
Players.PlayerRemoving:Connect(function(p) bucket[p] = nil end)

_G.TLN_HandWork = function(model, kind, pos, dur, item)
	local r = model and model:FindFirstChild("HumanoidRootPart")
	if not r or not KINDS[kind] then return end
	for _, q in ipairs(near(r.Position)) do remote:FireClient(q, model, "start", kind, pos, dur, item) end
end
_G.TLN_HandWorkStop = function(model)
	local r = model and model:FindFirstChild("HumanoidRootPart")
	if not r then return end
	for _, q in ipairs(near(r.Position)) do remote:FireClient(q, model, "stop") end
end

-- (tools 1) Dec 25 2026

-- (gear 1) Dec 26 2026

-- (shell 1) Jan 1 2027

-- (guns 5) Jan 2 2027

-- (ak12m 1) Jan 2 2027
