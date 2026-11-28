-- DevSync (Studio tool, not used at runtime)
--
-- Keeps the places of this experience on the same code until Rojo is set up.
-- They share the universe's DataStores, so one place writes scripts to the
-- TLN_DevSync store and the other reads them back. In the place you edited
-- (Studio needs "Enable Studio Access to API Services"):
--   require(game.ServerStorage.DevSync).push({ "ServerScriptService.HarvestService", ... }, "note")
-- then, in the other place:
--   require(game.ServerStorage.DevSync).pull()
-- pull overwrites each script's source, creating it (same class, same path)
-- if it's missing. status() shows what the last bundle holds.

local DevSync = {}
local store = game:GetService("DataStoreService"):GetDataStore("TLN_DevSync")

local function find(path)
	local o = game
	for part in string.gmatch(path, "[^%.]+") do
		o = o and o:FindFirstChild(part)
	end
	return o
end

local function hash(s)
	local a, b = 1, 0
	for i = 1, #s do a = (a + s:byte(i)) % 65521; b = (b + a) % 65521 end
	return string.format("%08x", b * 65536 + a)
end
DevSync.hash = hash

function DevSync.push(paths, note)
	local bundle = { from = game.PlaceId, t = os.time(), note = note, scripts = {} }
	for _, path in ipairs(paths) do
		local s = find(path)
		assert(s and s:IsA("LuaSourceContainer"), "not a script: " .. tostring(path))
		table.insert(bundle.scripts, { path = path, class = s.ClassName, source = s.Source, hash = hash(s.Source) })
	end
	store:SetAsync("bundle", bundle)
	local lines = {}
	for _, e in ipairs(bundle.scripts) do table.insert(lines, e.path .. " " .. e.hash) end
	return ("pushed %d scripts from %d\n%s"):format(#bundle.scripts, game.PlaceId, table.concat(lines, "\n"))
end

function DevSync.status()
	local bundle = store:GetAsync("bundle")
	if type(bundle) ~= "table" then return "no bundle" end
	local lines = { ("bundle from %s, %ds ago: %s"):format(tostring(bundle.from), os.time() - (bundle.t or 0), tostring(bundle.note)) }
	for _, e in ipairs(bundle.scripts) do
		local s = find(e.path)
		local here = s and s:IsA("LuaSourceContainer") and hash(s.Source) or "missing"
		table.insert(lines, ("%s %s (here %s)"):format(e.path, e.hash, here))
	end
	return table.concat(lines, "\n")
end

function DevSync.pull()
	local bundle = store:GetAsync("bundle")
	assert(type(bundle) == "table", "no bundle to pull")
	local lines = {}
	for _, e in ipairs(bundle.scripts) do
		local parentPath, name = e.path:match("^(.*)%.([^%.]+)$")
		local parent = parentPath and find(parentPath)
		if not parent then
			table.insert(lines, e.path .. ": parent missing")
		else
			local s = parent:FindFirstChild(name)
			if s and s.ClassName ~= e.class then
				table.insert(lines, e.path .. ": is a " .. s.ClassName .. ", not " .. e.class)
			else
				if not s then
					s = Instance.new(e.class)
					s.Name = name
					s.Parent = parent
				end
				s.Source = e.source
				table.insert(lines, ("%s %s"):format(e.path, hash(s.Source) == e.hash and "ok " .. e.hash or "HASH MISMATCH"))
			end
		end
	end
	return ("pulled %d scripts from %s (%s)\n%s"):format(#bundle.scripts, tostring(bundle.from), tostring(bundle.note), table.concat(lines, "\n"))
end

return DevSync
