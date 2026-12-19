--!nocheck
-- AdminCommands (server) - chat commands for the place owner only.
--   Usage: type the command in chat, e.g.  ";yen me 10000"  or  ";guns Bob"
--   Target can be "me" or part of a player name (first unique match).
--
--   ;help                 list commands
--   ;yen <t> <amount>      add yen
--   ;xp <t> <amount>       add XP (rank progression)
--   ;spells <t>           unlock every spell at max level
--   ;guns <t>             give every gun + ammo
--   ;items <t>            give every item in the registry (until slots are full)
--   ;tp <t>               teleport to the target player
--   ;bring <t>            teleport the target player to you
--   ;unstuck <t>          move the target onto the nearest open ground
--   ;reset <t>            respawn the target's character
--   ;heal <t>             fully heal the target
--   ;kick <t>             kick the target from the server
--   ;lobby <t>            send the target back to the lobby
--
-- Admins: the place owner (game.CreatorId) plus any extra UserIds in ADMIN_IDS.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local ADMIN_IDS = { -- extra admins besides the place owner
	-- [123456789] = true,
}
local PREFIX = ";"

local HG = ReplicatedStorage:WaitForChild("HorrorGame")
local Remotes = HG:WaitForChild("Remotes")
local Modules = HG:WaitForChild("Modules")
local gameHint = Remotes:FindFirstChild("GameHint")
local hooks = ServerStorage:FindFirstChild("GameHooks")

local function isAdmin(player)
	if RunService:IsStudio() then return true end
	return ADMIN_IDS[player.UserId] == true or player.UserId == game.CreatorId
end

local function reply(player, text)
	if gameHint then gameHint:FireClient(player, text, "info") end
end

-- resolve "me" or a partial player name to a Player
local function findTarget(sender, name)
	if name == "me" or name == "" then return sender end
	name = name:lower()
	local match, count = nil, 0
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Name:lower():sub(1, #name) == name then
			match, count = p, count + 1
			if count > 1 then return nil, "ambiguous name - be more specific" end
		end
	end
	if not match then return nil, "no player matching \"" .. name .. "\"" end
	return match
end

local function charRoot(player)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return char, root, hum
end

--------------------------------------------------------------------------- commands
local function cmdYen(sender, target, args)
	local amount = math.floor(tonumber(args[3]) or tonumber(args[2]) or 0)
	if amount == 0 then return reply(sender, "Usage: " .. PREFIX .. "yen [player|me] <amount>") end
	local hook = hooks and hooks:FindFirstChild("AddYen")
	if not hook then return reply(sender, "Yen system not loaded yet.") end
	hook:Fire(target, amount)
	reply(sender, ("Added %d yen to %s."):format(amount, target.Name))
end

local function cmdXP(sender, target, args)
	local amount = math.floor(tonumber(args[3]) or tonumber(args[2]) or 0)
	if amount == 0 then return reply(sender, "Usage: " .. PREFIX .. "xp [player|me] <amount>") end
	if not _G.TLN_AddXP then return reply(sender, "Progression not loaded yet.") end
	_G.TLN_AddXP(target, amount, "ADMIN")
	reply(sender, ("Added %d XP to %s."):format(amount, target.Name))
end

local function cmdSpells(sender, target)
	local ok, SD = pcall(function() return require(Modules:WaitForChild("SpellData", 5)) end)
	if not ok or type(SD) ~= "table" or not SD.ORDER then return reply(sender, "Spell data not loaded.") end
	local given = 0
	for _, id in ipairs(SD.ORDER) do
		target:SetAttribute("SpellLv_" .. id, SD.MAX_LEVEL or 5)
		given += 1
	end
	-- persist into the profile so it survives rejoining
	local prof = _G.TLN_GetProfile and _G.TLN_GetProfile(target)
	if prof then
		prof.spells = prof.spells or {}
		for _, id in ipairs(SD.ORDER) do prof.spells[id] = SD.MAX_LEVEL or 5 end
		prof.dirty = true
	end
	reply(sender, ("Unlocked all %d spells at max level for %s."):format(given, target.Name))
end

local function cmdGive(sender, target, kind)
	local ok, SI = pcall(function() return require(Modules:WaitForChild("ServerInventory", 5)) end)
	if not ok or type(SI) ~= "table" or not SI.AddItem then return reply(sender, "Inventory system not loaded.") end
	local okR, IRD = pcall(function() return require(Modules:WaitForChild("ItemRegistryData", 5)) end)
	if not okR or type(IRD) ~= "table" then return reply(sender, "Item registry not loaded.") end
	local given, skipped = {}, 0
	for id, entry in pairs(IRD) do
		local isGun = kind == "guns" and entry.isWeapon == true
		local isAmmo = kind == "guns" and id:sub(1, 4) == "Ammo"
		local isOther = kind == "items" and entry.isWeapon ~= true and id:sub(1, 4) ~= "Ammo"
		if isGun or isAmmo or isOther then
			local qty = isAmmo and 30 or (entry.stackable and 3 or 1)
			local okAdd = SI.AddItem(target, id, qty)
			if okAdd then table.insert(given, id .. (entry.stackable and (" x" .. qty) or "")) else skipped += 1 end
		end
	end
	local invHook = hooks and hooks:FindFirstChild("InventoryChanged")
	if invHook then invHook:Fire(target) end
	reply(sender, ("Gave %s %d items%s (%s)."):format(target.Name, #given, skipped > 0 and (", " .. skipped .. " didn't fit (slots full)") or "", table.concat(given, ", ")))
end

local function cmdTp(sender, target)
	local _, myRoot = charRoot(sender)
	local _, theirRoot = charRoot(target)
	if not myRoot or not theirRoot then return reply(sender, "Both characters must be alive.") end
	local char = sender.Character
	char:PivotTo(theirRoot.CFrame * CFrame.new(0, 0, -4))
	reply(sender, "Teleported to " .. target.Name .. ".")
end

local function cmdBring(sender, target)
	local _, myRoot = charRoot(sender)
	local _, theirRoot = charRoot(target)
	if not myRoot or not theirRoot then return reply(sender, "Both characters must be alive.") end
	local char = target.Character
	char:PivotTo(myRoot.CFrame * CFrame.new(0, 0, -4))
	reply(sender, "Brought " .. target.Name .. " to you.")
end

local function cmdUnstuck(sender, target)
	local char, root, hum = charRoot(target)
	if not root or not hum or hum.Health <= 0 then return reply(sender, target.Name .. " has no living character.") end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char }
	local result = workspace:Raycast(root.Position + Vector3.new(0, 200, 0), Vector3.new(0, -400, 0), params)
	local pivot = char:GetPivot()
	if result then
		char:PivotTo(CFrame.new(result.Position + Vector3.new(0, 4, 0)) * (pivot - pivot.Position))
	else
		char:PivotTo(pivot + Vector3.new(0, 8, 0))
	end
	reply(sender, "Unstuck " .. target.Name .. ".")
end

local function cmdReset(sender, target)
	if not target.Character then return reply(sender, target.Name .. " has no character.") end
	target:LoadCharacter()
	reply(sender, "Reset " .. target.Name .. "'s character.")
end

local function cmdHeal(sender, target)
	local _, _, hum = charRoot(target)
	if not hum then return reply(sender, target.Name .. " has no character.") end
	hum.Health = hum.MaxHealth
	reply(sender, "Fully healed " .. target.Name .. ".")
end

local function cmdKick(sender, target)
	if target == sender then return reply(sender, "You can't kick yourself.") end
	target:Kick("Removed by an admin")
	reply(sender, "Kicked " .. target.Name .. ".")
end

local function cmdLobby(sender, target)
	local ok, Travel = pcall(function() return require(ServerStorage:WaitForChild("Travel", 5)) end)
	if not ok or type(Travel) ~= "table" or not Travel.toLobby then return reply(sender, "Travel system not loaded.") end
	local okGo = Travel.toLobby(target, "extract")
	reply(sender, okGo and ("Sent " .. target.Name .. " to the lobby.") or ("Could not send " .. target.Name .. " to the lobby."))
end

local function cmdCosmetics(sender, target)
	if not _G.TLN_AdminCosmetic then return reply(sender, "CosmeticService not loaded.") end
	local _, msg = _G.TLN_AdminCosmetic(target, "unlockall")
	reply(sender, msg)
end

local function cmdSetCosmetic(sender, category, args)
	if not _G.TLN_AdminCosmetic then return reply(sender, "CosmeticService not loaded.") end
	local _, msg = _G.TLN_AdminCosmetic(sender, "set", category, args[2] or "")
	reply(sender, msg)
end

local function cmdSquadBonus(sender, target, args)
	local pct = math.clamp(math.floor(tonumber(args[3]) or tonumber(args[2]) or 45), 0, 45)
	target:SetAttribute("SquadBonusPct", pct)
	reply(sender, ("Set SquadBonusPct for %s to +%d%%."):format(target.Name, pct))
end

local function cmdTpNpc(sender, args)
	local allies = workspace:FindFirstChild("Allies")
	if not allies then return reply(sender, "No Allies folder found.") end
	local q = tostring(args[2] or ""):lower()
	if q == "" then
		local names = {}
		for _, m in ipairs(allies:GetChildren()) do
			local tag = m:GetAttribute("IsR15") and "[R15] " or "[R6] "
			table.insert(names, tag .. (m:GetAttribute("Callsign") or m.Name))
		end
		table.sort(names)
		return reply(sender, "Sanctuary NPCs (" .. #names .. "): " .. table.concat(names, ", "))
	end
	local char, root = charRoot(sender)
	if not root then return reply(sender, "You have no character.") end
	for _, m in ipairs(allies:GetChildren()) do
		local cs = tostring(m:GetAttribute("Callsign") or m.Name):lower()
		if cs:find(q, 1, true) or m.Name:lower():find(q, 1, true) then
			local hrp = m:FindFirstChild("HumanoidRootPart")
			if hrp then
				char:PivotTo(CFrame.lookAt(hrp.Position + hrp.CFrame.LookVector * 6 + Vector3.new(0, 1, 0), hrp.Position))
				return reply(sender, "Teleported to " .. (m:GetAttribute("Callsign") or m.Name) .. (m:GetAttribute("IsR15") and " (R15)" or " (R6)"))
			end
		end
	end
	reply(sender, "No NPC matching \"" .. q .. "\". Try ;npcs")
end

-- friend avatars on the allies (AllyService): swap a post's NPC to a Roblox user's live avatar,
-- summon one beside you, or send the summoned ones home
local function cmdSetNpc(sender, args)
	if args[2] and (args[2] == "roulette" or args[2] == "minigame" or args[2] == "kegare") then
		if _G.TLN_SetRouletteKeeper then
			local _, msg = _G.TLN_SetRouletteKeeper(sender, args[3] or "", args[4])
			return reply(sender, msg)
		end
	end
	if not _G.TLN_SetNpcPlayer then return reply(sender, "AllyService not loaded.") end
	if not args[2] or not args[3] then
		return reply(sender, "Usage: ;setnpc <npcName> <usernameOrUserId|off>  (or /setnpc <user|preset|off> for Kegare Cup!)")
	end
	reply(sender, "Loading " .. args[3] .. "'s avatar...")
	local _, msg = _G.TLN_SetNpcPlayer(args[2], args[3])
	if args[2] == "keeper" and _G.TLN_SetRouletteKeeper then
		task.spawn(_G.TLN_SetRouletteKeeper, sender, args[3], args[4], true)
	end
	reply(sender, msg)
end

local function cmdSummonFriend(sender, args)
	if not _G.TLN_SummonFriend then return reply(sender, "AllyService not loaded.") end
	if not args[2] then return reply(sender, "Usage: ;summonfriend <usernameOrUserId>") end
	local _, root = charRoot(sender)
	if not root then return reply(sender, "You have no character.") end
	reply(sender, "Loading " .. args[2] .. "'s avatar...")
	local _, msg = _G.TLN_SummonFriend(root.Position, args[2], args[3])
	reply(sender, msg)
end

local function cmdDismiss(sender)
	if not _G.TLN_DismissSquad then return reply(sender, "AllyService not loaded.") end
	local n = _G.TLN_DismissSquad()
	reply(sender, n > 0 and ("Sent " .. n .. " summoned friend(s) home.") or "No summoned friends to dismiss.")
end

local HELP = "ADMIN: help, yen, xp, spells, guns, items, cosmetics, skin <id>, lens <id>, title <id>, squadbonus <0-45>, tpkeeper, tpnpc <name>, npcs, setnpc <npc> <user|off>, summonfriend <user>, dismiss, tp, bring, unstuck, reset, heal, kick, lobby"

local SELF_ONLY = {
	help = true, skin = true, lens = true, title = true,
	tpkeeper = true, tpnpc = true, npcs = true,
	setnpc = true, summonfriend = true, friend = true, callfriend = true, dismiss = true,
}

local COMMANDS = {
	help = function(sender) reply(sender, HELP) end,
	yen = cmdYen,
	xp = cmdXP,
	spells = function(sender, target) cmdSpells(sender, target) end,
	guns = function(sender, target) cmdGive(sender, target, "guns") end,
	items = function(sender, target) cmdGive(sender, target, "items") end,
	cosmetics = cmdCosmetics,
	unlockcosmetics = cmdCosmetics,
	skin = function(sender, _, args) cmdSetCosmetic(sender, "WeaponSkins", args) end,
	lens = function(sender, _, args) cmdSetCosmetic(sender, "FlashlightLenses", args) end,
	title = function(sender, _, args) cmdSetCosmetic(sender, "SurvivorTitles", args) end,
	squadbonus = cmdSquadBonus,
	tpkeeper = function(sender) cmdTpNpc(sender, { "tpnpc", "keeper" }) end,
	tpnpc = function(sender, _, args) cmdTpNpc(sender, args) end,
	npcs = function(sender) cmdTpNpc(sender, { "npcs" }) end,
	setnpc = function(sender, _, args) cmdSetNpc(sender, args) end,
	summonfriend = function(sender, _, args) cmdSummonFriend(sender, args) end,
	friend = function(sender, _, args) cmdSummonFriend(sender, args) end,
	callfriend = function(sender, _, args) cmdSummonFriend(sender, args) end,
	dismiss = function(sender) cmdDismiss(sender) end,
	tp = cmdTp,
	bring = cmdBring,
	unstuck = cmdUnstuck,
	reset = cmdReset,
	heal = cmdHeal,
	kick = cmdKick,
	lobby = cmdLobby,
}

--------------------------------------------------------------------------- chat listener
local function onChatted(sender, message)
	if not isAdmin(sender) then return end
	-- strip the legacy chat-command escape ("/e " for whispers etc.)
	if message:sub(1, 3) == "/e " then message = message:sub(4) end
	if message:sub(1, #PREFIX) ~= PREFIX then return end
	local args = {}
	for word in message:sub(#PREFIX + 1):gmatch("%S+") do table.insert(args, word:lower()) end
	if #args == 0 then return end
	local cmd = COMMANDS[args[1]]
	if not cmd then return reply(sender, "Unknown command. " .. HELP) end
	local target = sender
	if not SELF_ONLY[args[1]] and args[2] and not tonumber(args[2]) then
		local t, err = findTarget(sender, args[2])
		if not t then return reply(sender, err) end
		target = t
	end
	local okCmd, errCmd = pcall(cmd, sender, target, args)
	if not okCmd then reply(sender, "Command failed: " .. tostring(errCmd)) end
end

for _, p in ipairs(Players:GetPlayers()) do p.Chatted:Connect(function(m) onChatted(p, m) end) end
Players.PlayerAdded:Connect(function(p) p.Chatted:Connect(function(m) onChatted(p, m) end) end)

print("[AdminCommands] Active - chat commands for the place owner (prefix \"" .. PREFIX .. "\")")