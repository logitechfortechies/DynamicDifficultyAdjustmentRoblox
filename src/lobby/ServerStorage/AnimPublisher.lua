-- AnimPublisher (ServerStorage, Studio-only tooling)
--
-- Publishes the game's own animation clips as Roblox Animation assets so the
-- live game can play them (RegisterAnimationClip only works in Studio).
--
-- Pipeline (run from the Studio command bar / Assistant):
--   1. AnimPublisher.export(true)
--        Serializes every clip whose hash differs from AnimIds and prints it to
--        the Output as base64 chunks (TLNXM / TLNX / TLNXEND lines). Studio can't
--        write files, but its log can be read from disk. Returns the run id.
--   2. On the PC:  python Documents\TheLastNoobian\Tools\extract_anims.py <run>
--        Documents\TheLastNoobian\Assets\Animations
--        rebuilds <Folder>__<Clip>.rbxm files from the newest Studio log.
--   3. Upload each file with Open Cloud  POST /assets/v1/assets  (assetType
--      Animation, creator = the experience owner), poll the operation.
--   4. AnimPublisher.write({ ["Player/Idle"] = "rbxassetid://...", ... })
--        merges the new ids (with the clip hashes) into AnimIds.
--
-- Clip sources:
--   Player/...  ReplicatedStorage.PlayerAnimSaves
--   Weapon/...  ReplicatedStorage.WeaponAnimSaves
--   Zombie/...  ReplicatedStorage.ZombieWaveSystemV1.AnimSaves
-- (subfolders such as Unused are skipped)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SerializationService = game:GetService("SerializationService")
local EncodingService = game:GetService("EncodingService")

local AnimPublisher = {}

local CHUNK = 700 -- Studio log lines are cut at ~1 KB

local function roots()
	return {
		{ "Player", ReplicatedStorage:FindFirstChild("PlayerAnimSaves") },
		{ "Weapon", ReplicatedStorage:FindFirstChild("WeaponAnimSaves") },
		{ "Zombie", ReplicatedStorage:FindFirstChild("ZombieWaveSystemV1")
			and ReplicatedStorage.ZombieWaveSystemV1:FindFirstChild("AnimSaves") },
	}
end

local function animIdsModule()
	return ReplicatedStorage.HorrorGame.Modules.AnimIds
end

-- current AnimIds table, read from source (the require cache may be stale)
function AnimPublisher.current()
	local fn = loadstring(animIdsModule().Source)
	local ok, t = pcall(fn)
	return ok and type(t) == "table" and t or {}
end

-- every publishable clip: { key = "Folder/Clip", clip = KeyframeSequence }
function AnimPublisher.list()
	local items = {}
	for _, r in ipairs(roots()) do
		if r[2] then
			local list = {}
			for _, c in ipairs(r[2]:GetChildren()) do
				if c:IsA("AnimationClip") then table.insert(list, c) end
			end
			table.sort(list, function(a, b) return a.Name < b.Name end)
			for _, c in ipairs(list) do
				table.insert(items, { key = r[1] .. "/" .. c.Name, clip = c })
			end
		end
	end
	return items
end

-- FNV-1a 32-bit of a buffer, as 8 hex digits
local function fnv(b)
	local h = 2166136261
	for i = 0, buffer.len(b) - 1 do
		h = bit32.bxor(h, buffer.readu8(b, i))
		h = (h * 403 + bit32.lshift(h, 24)) % 4294967296
	end
	return string.format("%08x", h)
end

function AnimPublisher.serialize(clip)
	return SerializationService:SerializeInstancesAsync({ clip })
end

function AnimPublisher.hash(clip)
	return fnv(AnimPublisher.serialize(clip))
end

-- clips that are new or changed since they were published
function AnimPublisher.pending()
	local cur = AnimPublisher.current()
	local out = {}
	for _, it in ipairs(AnimPublisher.list()) do
		local b = AnimPublisher.serialize(it.clip)
		it.bytes = b
		it.hash = fnv(b)
		local e = cur[it.key]
		if type(e) ~= "table" or e.hash ~= it.hash then table.insert(out, it) end
	end
	return out
end

-- Print clips to the log for extract_anims.py. onlyChanged: skip clips whose
-- published hash still matches. Returns run id, clip count.
function AnimPublisher.export(onlyChanged)
	local items
	if onlyChanged then
		items = AnimPublisher.pending()
	else
		items = AnimPublisher.list()
		for _, it in ipairs(items) do it.bytes = AnimPublisher.serialize(it.clip) end
	end
	local runId = tostring(os.time())
	local payloads = {}
	for i, it in ipairs(items) do
		payloads[i] = { key = it.key, len = buffer.len(it.bytes), b64 = buffer.tostring(EncodingService:Base64Encode(it.bytes)) }
	end
	task.delay(0.2, function()
		local n = 0
		for i, p in ipairs(payloads) do
			local chunks = math.ceil(#p.b64 / CHUNK)
			print(string.format("TLNXM|%s|%d|%d|%d|%s", runId, i, p.len, chunks, p.key))
			for c = 1, chunks do
				print(string.format("TLNX|%s|%d|%d|%s", runId, i, c, string.sub(p.b64, (c - 1) * CHUNK + 1, c * CHUNK)))
				n += 1
				if n % 25 == 0 then task.wait(0.05) end
			end
		end
		print(string.format("TLNXEND|%s|%d", runId, #payloads))
	end)
	return runId, #payloads
end

-- Merge uploaded ids into AnimIds. ids: { ["Folder/Clip"] = "rbxassetid://123" | "123" }
-- Stores the clip's current hash with each id. Returns the number written.
function AnimPublisher.write(ids)
	local cur = AnimPublisher.current()
	local byKey = {}
	for _, it in ipairs(AnimPublisher.list()) do byKey[it.key] = it.clip end
	local n = 0
	for key, id in pairs(ids) do
		local num = tostring(id):match("(%d+)%s*$")
		local clip = byKey[key]
		if num and clip then
			cur[key] = { id = "rbxassetid://" .. num, hash = AnimPublisher.hash(clip) }
			n += 1
		else
			warn("[AnimPublisher] skipped " .. tostring(key))
		end
	end
	local keys = {}
	for k in pairs(cur) do table.insert(keys, k) end
	table.sort(keys)
	local src = animIdsModule().Source
	local header = src:match("^(.-)\nreturn%s*{") or "-- AnimIds\n"
	local lines = { header, "return {" }
	local last = nil
	for _, k in ipairs(keys) do
		local e = cur[k]
		local folder = k:match("^(%w+)/")
		if folder ~= last then
			if last then table.insert(lines, "") end
			table.insert(lines, "\t-- " .. tostring(folder))
			last = folder
		end
		if type(e) == "table" then
			table.insert(lines, string.format("\t[%q] = { id = %q, hash = %q },", k, e.id, tostring(e.hash or "")))
		else
			table.insert(lines, string.format("\t[%q] = %q,", k, tostring(e)))
		end
	end
	table.insert(lines, "}")
	animIdsModule().Source = table.concat(lines, "\n") .. "\n"
	return n
end

return AnimPublisher
