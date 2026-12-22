-- SpellInstall (Studio tool, Dec 22 2026): installs the five yokai spells and the rebuilt spell models into an open place.
--   run(pack, dry): pack = the folder with SpellInstallA/B, SpellYokai, SpellYokaiFx, SpellModelKit, SpellModelIds.
-- Every edit must find its text exactly once; nothing is written unless all of them do and every script still compiles.
local M = {}
local TAG = "preYokai"

local function at(path)
	local x = game
	for part in path:gmatch("[^%.]+") do x = x and x:FindFirstChild(part) end
	return x
end
local function count(s, f)
	local n, i = 0, 1
	while true do
		local a, b = s:find(f, i, true)
		if not a then return n end
		n, i = n + 1, b + 1
	end
end
local function sub(s, f, r)
	local a, b = s:find(f, 1, true)
	return s:sub(1, a - 1) .. r .. s:sub(b + 1)
end

function M.run(pack, dry)
	local log, bad, src = {}, 0, {}
	for _, half in ipairs({ "SpellInstallA", "SpellInstallB" }) do
		for _, job in ipairs(require(pack[half])) do
			local path, edits = job[1], job[2]
			local s = at(path)
			if not s then
				bad += 1
				table.insert(log, "MISSING " .. path)
			else
				-- run again: start from the script as it was before the first run
				local B0 = game:GetService("ServerStorage"):FindFirstChild("ScriptBackups")
				local v0 = B0 and B0:FindFirstChild(s.Name .. "_" .. TAG)
				local text = src[path] or v0 and v0.Value or s.Source
				if not src[path] and not v0 and text:find("Tsuchigumo", 1, true) then -- done by hand or by an older run: leave it
					table.insert(log, "already " .. path)
					edits = {}
				end
				for i, e in ipairs(edits) do
					if e.from then
						local a = count(text, e.from)
						local x = a == 1 and text:find(e.from, 1, true)
						local y = x and text:find(e.to, x, true)
						if not y then
							bad += 1
							table.insert(log, ("NOT FOUND %s #%d from=%d"):format(path, i, a))
						else
							text = text:sub(1, x - 1) .. e.put .. text:sub(y)
						end
					else
						local n = count(text, e[1])
						if n ~= 1 then
							bad += 1
							table.insert(log, ("FOUND %d %s %s #%d: %s"):format(n, half, path, i, e[1]:sub(1, 70)))
						else
							text = sub(text, e[1], e[2])
						end
					end
				end
				src[path] = text
			end
		end
	end
	for path, text in pairs(src) do
		local f, err = loadstring(text)
		if not f then
			bad += 1
			table.insert(log, "SYNTAX " .. path .. " " .. tostring(err))
		end
	end
	if bad > 0 or dry then return ("%d problems\n"):format(bad) .. table.concat(log, "\n") end

	local SS = game:GetService("ServerStorage")
	local SES = game:GetService("ScriptEditorService")
	local B = SS:FindFirstChild("ScriptBackups") or Instance.new("Folder")
	B.Name = "ScriptBackups"
	B.Parent = SS
	for path, text in pairs(src) do
		local s = at(path)
		if text == s.Source then continue end
		local name = s.Name .. "_" .. TAG
		if not B:FindFirstChild(name) then
			local v = Instance.new("StringValue")
			v.Name, v.Value = name, s.Source
			v.Parent = B
		end
		SES:UpdateSourceAsync(s, function() return text end)
		table.insert(log, "patched " .. path .. " " .. #text)
	end
	for name, parent in pairs({
		SpellYokai = game:GetService("ServerScriptService"),
		SpellYokaiFx = game:GetService("ReplicatedStorage").HorrorGame.Modules,
		SpellModelKit = SS, SpellModelIds = SS,
	}) do
		local old = parent:FindFirstChild(name)
		if old then old:Destroy() end
		local m = Instance.new("ModuleScript")
		m.Name, m.Source = name, pack[name].Source
		m.Parent = parent
		table.insert(log, "installed " .. name)
	end
	return table.concat(log, "\n")
end

return M
