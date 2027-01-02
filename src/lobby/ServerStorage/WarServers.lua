--!nocheck
-- WarServers (ServerStorage, lobby and Ward, Dec 26 2026): which server plays which WAR mode, so that you land in the one you chose (Alex: "choose mode
-- before you join"). The battle servers tell how full they are every few seconds (MemoryStore), the lobby picks the fullest with room for the whole truck.
--   S.find(mode, seats) -> { code = } or { job = } or nil      S.reserve(placeId) -> access code or nil      S.announce(mode)  (once, in a battle server)
local MSS, TeleportService, Players, RunService = game:GetService("MemoryStoreService"), game:GetService("TeleportService"), game:GetService("Players"), game:GetService("RunService")
local S = {}
local LIVE = 45 -- seconds an entry lives without news
local function list(mode) return MSS:GetSortedMap("WarServers1_" .. mode) end
local function codes() return MSS:GetSortedMap("WarCodes1") end

function S.find(mode, seats)
	local ok, items = pcall(function() return list(mode):GetRangeAsync(Enum.SortDirection.Descending, 60) end)
	if not ok then warn("[WarServers] " .. tostring(items)) return nil end
	table.sort(items, function(a, b) return (tonumber(a.value and a.value.n) or 0) > (tonumber(b.value and b.value.n) or 0) end)
	for _, e in ipairs(items) do
		local v = e.value
		if type(v) == "table" and (tonumber(v.free) or 0) >= seats then
			local at
			if v.private then
				local okC, code = pcall(function() return codes():GetAsync(e.key) end)
				at = okC and type(code) == "string" and { code = code } or nil
			else at = { job = e.key } end
			if at then
				pcall(function() list(mode):SetAsync(e.key, { n = v.n + seats, free = v.free - seats, private = v.private }, LIVE) end) -- the seats are taken before you are there
				return at
			end
		end
	end
	return nil
end
function S.reserve(placeId)
	local ok, code, id = pcall(TeleportService.ReserveServer, TeleportService, placeId)
	if not ok or type(code) ~= "string" then warn("[WarServers] ReserveServer failed: " .. tostring(code)) return nil end
	if type(id) == "string" then pcall(function() codes():SetAsync(id, code, 24 * 3600) end) end
	return code
end
local told = false
function S.announce(mode)
	if told or RunService:IsStudio() then return end
	told = true
	local private = game.PrivateServerId ~= ""
	if private and game.PrivateServerOwnerId ~= 0 then return end -- somebody's own server: friends only
	local key = private and game.PrivateServerId or game.JobId
	local open = true
	local function tell()
		if not open then return end
		local n = #Players:GetPlayers()
		pcall(function() list(mode):SetAsync(key, { n = n, free = math.max(0, Players.MaxPlayers - n), private = private }, LIVE) end)
	end
	task.spawn(function() while open do tell() task.wait(12) end end)
	game:BindToClose(function() open = false pcall(function() list(mode):RemoveAsync(key) end) end)
end
return S
