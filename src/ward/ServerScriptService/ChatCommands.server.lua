--!nocheck
-- ChatCommands (server) - native chat admin commands for "Lobby and the Ward"
-- Replaces the HD Admin custom commands with the game's own chat system.
--   Say ";help" in the chat bar for the full list.
--   Commands start with ";" and are hidden from everyone except the sender.
--   Admins: the game's creator, anyone listed in ADMIN_IDS below, and everyone
--   during Studio playtests (so you can test the commands locally).
-- All game systems are looked up lazily inside the command runs, so nothing
-- here breaks if a service isn't running.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TextChatService = game:GetService("TextChatService")
local Lighting = game:GetService("Lighting")

local PREFIX = ";"
local _gameHint = ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Remotes"):FindFirstChild("GameHint")

-- Extra admins beyond the game creator: add Roblox user ids here, e.g. {12345678}
local ADMIN_IDS: {[number]: boolean} = {}

-- LOCAL FUNCTIONS
local function getHook(name)
	local hooks = ServerStorage:FindFirstChild("GameHooks")
	return hooks and hooks:FindFirstChild(name)
end

local _activeSender = nil
local function reply(text)
	print("[ChatCommands] " .. text)
	if _gameHint and _activeSender and _activeSender.Parent then
		_gameHint:FireClient(_activeSender, text, "info")
	end
end

local function isAdmin(player)
	if RunService:IsStudio() then return true end -- free while testing
	if ADMIN_IDS[player.UserId] then return true end
	if game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId then return true end
	if game.CreatorType == Enum.CreatorType.Group then
		local ok, rank = pcall(player.GetRankInGroup, player, game.CreatorId)
		if ok and rank >= 255 then return true end -- group owner rank
	end
	return false
end

local function characterRoot(player)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	return hrp and hrp:IsA("BasePart") and hrp or nil
end

local function findPlayer(name)
	if not name or name == "" then return nil end
	local lower = string.lower(name)
	for _, p in ipairs(Players:GetPlayers()) do
		if string.lower(p.Name) == lower then return p end
	end
	for _, p in ipairs(Players:GetPlayers()) do
		if string.sub(string.lower(p.Name), 1, #lower) == lower then return p end
	end
	return nil
end

local function strikeModule()
	local assets = ServerStorage:FindFirstChild("ZeusAssets")
	local m = assets and assets:FindFirstChild("LightningStrike")
	return m and m:IsA("ModuleScript") and m or nil
end

-- ZEUS GOD MODE (thunder staff, invincibility, clear skies)
local ATMOSPHERE_PROPS = {"ClockTime", "Brightness", "Ambient", "OutdoorAmbient", "FogColor", "FogStart", "FogEnd", "GlobalShadows"}
local activeZeus = {}
local zeusRespawnHooks = {}

local function atmosphereBackup()
	local assets = ServerStorage:FindFirstChild("ZeusAssets")
	local backup = assets and assets:FindFirstChild("AtmosphereBackup")
	return backup and backup:IsA("Folder") and backup or nil
end

local function saveAtmosphere()
	local assets = ServerStorage:FindFirstChild("ZeusAssets")
	if not assets or atmosphereBackup() then return end
	local backup = Instance.new("Folder")
	backup.Name = "AtmosphereBackup"
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if sky then
		local clone = sky:Clone() clone.Name = "OriginalSky" clone.Parent = backup
	end
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		local clone = atmosphere:Clone() clone.Name = "OriginalAtmosphere" clone.Parent = backup
	end
	for _, prop in ipairs(ATMOSPHERE_PROPS) do backup:SetAttribute(prop, Lighting[prop]) end
	backup.Parent = assets
end

local function applyClearSky()
	saveAtmosphere()
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if sky then sky:Destroy() end
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		atmosphere.Density = 0.3 atmosphere.Color = Color3.fromRGB(199, 199, 255)
		atmosphere.Haze = 0 atmosphere.Glare = 0
	end
	Lighting.ClockTime = 14 Lighting.Brightness = 3
	Lighting.Ambient = Color3.fromRGB(128, 128, 128) Lighting.OutdoorAmbient = Color3.fromRGB(128, 128, 128)
	Lighting.FogColor = Color3.fromRGB(193, 205, 255) Lighting.FogStart = 0 Lighting.FogEnd = 100000
	Lighting.GlobalShadows = true
end

local function restoreAtmosphere()
	local backup = atmosphereBackup()
	if not backup then return end
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if sky then sky:Destroy() end
	local originalSky = backup:FindFirstChild("OriginalSky")
	if originalSky then
		local clone = originalSky:Clone() clone.Name = "Sky" clone.Parent = Lighting
	end
	local originalAtmosphere = backup:FindFirstChild("OriginalAtmosphere")
	if originalAtmosphere then
		local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
		if atmosphere then atmosphere:Destroy() end
		local clone = originalAtmosphere:Clone() clone.Name = "Atmosphere" clone.Parent = Lighting
	end
	for _, prop in ipairs(ATMOSPHERE_PROPS) do
		local value = backup:GetAttribute(prop)
		if value ~= nil then Lighting[prop] = value end
	end
	backup:Destroy()
end

local function disableZeus(player)
	activeZeus[player] = nil
	local hook = zeusRespawnHooks[player]
	if hook then hook:Disconnect() zeusRespawnHooks[player] = nil end
	local backpack = player:FindFirstChild("Backpack")
	local tool = backpack and backpack:FindFirstChild("Thunderbolt")
	if tool then tool:Destroy() end
	local character = player.Character
	if character then
		local held = character:FindFirstChild("Thunderbolt")
		if held then held:Destroy() end
		local aura = character:FindFirstChild("ZeusAura")
		if aura then aura:Destroy() end
	end
end

local function enableZeus(player, toolTemplate)
	activeZeus[player] = true
	local function outfit(character)
		if not character:FindFirstChild("ZeusAura") then
			local aura = Instance.new("ForceField")
			aura.Name = "ZeusAura" aura.Parent = character
		end
		local backpack = player:FindFirstChild("Backpack")
		if backpack and not backpack:FindFirstChild("Thunderbolt") and not character:FindFirstChild("Thunderbolt") then
			local tool = toolTemplate:Clone() tool.Parent = backpack
		end
	end
	if player.Character then outfit(player.Character) end
	zeusRespawnHooks[player] = player.CharacterAdded:Connect(outfit)
end

Players.PlayerRemoving:Connect(function(player)
	if activeZeus[player] then
		disableZeus(player)
		if next(activeZeus) == nil then restoreAtmosphere() end
	end
end)

-- anomaly helpers
local function livingEnemies()
	local list = {}
	local folder = workspace:FindFirstChild("Enemies")
	if folder then
		for _, e in ipairs(folder:GetChildren()) do
			local h = e:FindFirstChildOfClass("Humanoid")
			local r = e:FindFirstChild("HumanoidRootPart")
			if h and r and r:IsA("BasePart") and h.Health > 0 then table.insert(list, { e, h, r }) end
		end
	end
	return list
end

local function nearestEnemy(pos)
	local best, bestD
	for _, x in ipairs(livingEnemies()) do
		local d = (x[3].Position - pos).Magnitude
		if not bestD or d < bestD then best, bestD = x, d end
	end
	return best
end

-- COMMANDS: name -> { aliases, usage, run(player, args) }
local commands = {}
local primaryCommands = {}
local function define(name, aliases, usage, run)
	local rec = { aliases = aliases or {}, usage = usage, run = run }
	commands[string.lower(name)] = rec
	table.insert(primaryCommands, rec)
	for _, al in ipairs(rec.aliases) do
		commands[string.lower(al)] = rec
	end
end

define("Gunship", {"airstrike", "strike"}, ";gunship - Raijin 1-1 comes any time and hunts the anomalies nearest to you", function(player)
	local adminGunship = _G.TLN_AdminGunship
	if type(adminGunship) ~= "function" then reply("No gunship service is running on this server") return end
	local root = characterRoot(player)
	if not root then reply("You have no character to focus the strike on") return end
	if not adminGunship(root.Position, "admin command") then
		reply("No anomalies left for Raijin 1-1 to hunt")
	end
end)

define("SmiteNearest", {"smitezombie", "boltnearest"}, ";smitenearest - lightning on the anomaly nearest to you", function(player)
	local root = characterRoot(player)
	if not root then reply("You have no character to strike from") return end
	local target = nearestEnemy(root.Position)
	if not target then reply("No anomalies walking the ward right now") return end
	local m = strikeModule()
	if not m then reply("The Zeus kit is missing from ServerStorage") return end
	require(m).strikeAt(target[3].Position)
	if target[2].Health > 0 then target[2]:TakeDamage(target[2].Health + 100) end
end)

define("Smite", {"lightning", "bolt"}, ";smite <player> - lightning on a player", function(player, args)
	local target = findPlayer(args[1]) or player
	local root = characterRoot(target)
	if not root then reply(target.Name .. " has no character to strike") return end
	local m = strikeModule()
	if not m then reply("The Zeus kit is missing from ServerStorage") return end
	require(m).strikeAt(root.Position)
end)

define("Boom", {"explode", "detonate"}, ";boom <player> - missile explosion on a player", function(player, args)
	local target = findPlayer(args[1]) or player
	local root = characterRoot(target)
	if not root then reply(target.Name .. " has no character to detonate") return end
	local explode = _G.TLN_Explode
	if type(explode) ~= "function" then reply("No destruction service is running on this server") return end
	explode(root.Position, { radius = 14, damage = 260, kind = "missile", hurtPlayers = 25 })
end)

define("Horde", {}, ";horde <size> - sends a zombie horde in centred on you (default 25)", function(player, args)
	local startHorde = _G.TLN_StartHorde
	if type(startHorde) ~= "function" then reply("No zombie director is running on this server") return end
	local root = characterRoot(player)
	if not root then reply("You have no character to centre the horde on") return end
	local size = tonumber(args[1]) or 25
	size = math.clamp(math.floor(size), 1, 100)
	startHorde(root.Position, size, "admin command")
end)

define("Extract", {"sendhome"}, ";extract <player> - sends a player back to the Sanctuary", function(player, args)
	local target = findPlayer(args[1]) or player
	local hook = getHook("ReturnToLobby")
	if not hook then reply("No lobby service is running on this server") return end
	if not hook:Invoke(target, "admin") then reply(target.Name .. " isn't in the ward right now") end
end)

define("Deploy", {"toward"}, ";deploy <player> - sends a player into the ward", function(player, args)
	local target = findPlayer(args[1]) or player
	local travel = ServerStorage:FindFirstChild("Travel")
	if not travel then reply("No travel service is running on this server") return end
	local ok, message = require(travel).toMatch({target}, "Survival")
	if not ok then reply(tostring(message)) end
end)

-- (Dec 26 2026) vehicles: every way to say it. ;tank t80   ;tanks abrams union   ;helicopter hind   ;t14   ;black hawk
local MACHINES = {
	{ "TLN_Abrams", "tank", "abrams", "abram", "m1a2", "m1" }, { "TLN_Bradley", "ifv", "bradley", "brad", "m2a4", "m2", "ifv", "apc" },
	{ "TLN_T80", "tank", "t80bvm", "t80vbm", "t80", "bvm" }, { "TLN_T14", "tank", "t14armata", "armata", "t14" },
	{ "TLN_Leopard", "tank", "leopard2a8", "leopard2", "leopard", "leo" }, { "TLN_T90", "tank", "t90m", "t90" }, { "TLN_BMPT", "tank", "bmptterminator", "terminator", "bmpt" },
	{ "TLN_AAV7", "tank", "aav7", "aav" }, { "TLN_LAV25", "ifv", "lav25", "lav" }, { "TLN_BTR80", "tank", "btr80a", "btr80", "btr" }, { "TLN_HIMARS", "tank", "himars", "rockets" }, { "TLN_Grad", "tank", "grad", "bm21" },
	{ "TLN_Viper", "air", "viper", "ah1z", "cobra" }, { "TLN_Ka52", "air", "ka52", "alligator" },
	{ "TLN_HMV", "car", "humvees", "humvee", "hummer", "hmv" }, { "TLN_Tigr", "car", "tigr", "tiger", "gaz" },
	{ "TLN_Apache", "air", "apache", "ah64" }, { "TLN_Hind", "air", "hind", "mi24", "krokodil" }, { "TLN_Blackhawk", "air", "blackhawk", "uh60", "hawk" }, { "TLN_Hip", "air", "hip", "mi8" },
}
local NATIONS = { "Federation", "Sakura", "Jade", "Union", "Dragon", "Great" }
local PACT = { Union = true, Dragon = true, Great = true }
local PACT_MADE = { TLN_T80 = true, TLN_T14 = true, TLN_Tigr = true, TLN_Hind = true, TLN_Hip = true, TLN_T90 = true, TLN_BMPT = true, TLN_BTR80 = true, TLN_Grad = true, TLN_Ka52 = true }
local PACT_NAME = { tank = "TLN_T80", car = "TLN_Tigr", air = "TLN_Hind", ifv = "TLN_BMPT" }
local HALF = { tank = Vector3.new(8.4, 0, 18), ifv = Vector3.new(7.4, 0, 14.4), car = Vector3.new(5.2, 0, 11) }
local function bringVehicle(player, args, name, kind, list, exact)
	local root = characterRoot(player)
	if not root then reply("You have no character to summon beside") return end
	local nation, words = nil, {}
	for _, w in ipairs(args or {}) do
		local x = string.lower(tostring(w)):gsub("[^%w]", "")
		local hit
		for _, n in ipairs(NATIONS) do if #x >= 4 and string.lower(n):sub(1, #x) == x then hit = n end end
		if hit then nation = nation or hit elseif x ~= "" and x ~= "nation" and x ~= "island" then words[#words + 1] = x end
	end
	local own = nation == nil and player:GetAttribute("WarArmy") or nil -- in a war: a machine of your own army, unless you name another one
	nation = nation or own
	local said = table.concat(words) -- "black hawk", "t 80" and "T-80" are all one word now
	if said ~= "" then
		local best
		for _, m in ipairs(MACHINES) do for i = 3, #m do
			if said:sub(1, #m[i]) == m[i] and (not best or #m[i] > best) then best, name, kind = #m[i], m[1], m[2] end
		end end
		if not best then reply("Say one of: " .. list) return end
	elseif nation and PACT[nation] and not exact then name = PACT_NAME[kind] or name end
	if own and (PACT_MADE[name] ~= nil) ~= (PACT[own] ~= nil) then nation = nil end -- no T-80 in Sakura's paint
	local make = kind == "air" and _G.TLN_AdminSpawnAircraft or kind ~= "air" and _G.TLN_AdminSpawnVehicle
	if type(make) ~= "function" then reply("No vehicle service is running on this server") return end
	local look = root.CFrame.LookVector
	local face = Vector3.new(look.X, 0, look.Z)
	face = face.Magnitude > 0.1 and face.Unit or Vector3.new(0, 0, -1)
	local fp = ServerStorage:FindFirstChild("FreePlace")
	local at, way
	if fp then
		fp = require(fp)
		if kind == "air" then
			at, way = fp(root.Position, face, Vector3.new(29, 0, 29), nil, 20) -- room for the rotor
			if not at then at, way = fp(root.Position, face, Vector3.new(12, 0, 24), nil, 14) end
		else at, way = fp(root.Position, face, HALF[kind]) end
	end
	at, way = at or root.Position + face * (kind == "air" and 44 or 30), way or face
	if not make(at + Vector3.new(0, 1, 0), name, at + way * 60, nation, true) then reply("That one is missing from the game") end
end
define("Humvee", { "hmv", "vehicle", "humvees", "hummer" }, ";humvee <tigr> <nation> - an armoured truck with a roof gun in front of you", function(player, args)
	bringVehicle(player, args, "TLN_HMV", "car", "humvee, tigr")
end)
define("Tank", { "tanks", "armour", "armor" }, ";tank <abrams|bradley|t80|t14> <nation> - a tank or fighting vehicle in front of you", function(player, args)
	bringVehicle(player, args, "TLN_Abrams", "tank", "abrams, leopard, bradley, t80, t90, t14, bmpt, aav7, lav, btr, himars, grad")
end)
define("Ifv", { "ifvs", "apc" }, ";ifv <nation> - a Bradley in front of you, six soldiers fit in the back", function(player, args)
	bringVehicle(player, args, "TLN_Bradley", "ifv", "bradley, t80, t14, abrams")
end)
define("Heli", { "helicopter", "helicopters", "helis", "chopper", "choppers" }, ";helicopter <apache|hind|blackhawk|hip> <nation> - a helicopter in front of you", function(player, args)
	bringVehicle(player, args, "TLN_Apache", "air", "apache, viper, hind, ka52, blackhawk, hip")
end)
for _, m in ipairs({ { "Abrams", { "abram", "m1a2" }, 1 }, { "Bradley", { "brad" }, 2 }, { "T80", { "t-80", "t80bvm" }, 3 }, { "T14", { "t-14", "armata" }, 4 },
	{ "Leopard", { "leo", "leopard2" }, 5 }, { "T90", { "t-90", "t90m" }, 6 }, { "Bmpt", { "terminator" }, 7 }, { "Aav7", { "aav" }, 8 }, { "Lav25", { "lav" }, 9 }, { "Btr80", { "btr", "btr-80" }, 10 }, { "Himars", {}, 11 }, { "Grad", { "bm21" }, 12 }, { "Viper", { "ah1z", "cobra" }, 13 }, { "Ka52", { "ka-52", "alligator" }, 14 },
	{ "Tigr", { "tiger", "gaz" }, 16 }, { "Apache", {}, 17 }, { "Hind", {}, 18 }, { "Blackhawk", { "hawk", "black" }, 19 }, { "Hip", {}, 20 } }) do
	define(m[1], m[2], ";" .. string.lower(m[1]) .. " <nation> - brings one, in front of you", function(player, args)
		if args[1] == "hawk" then args = { args[2] } end
		bringVehicle(player, args, MACHINES[m[3]][1], MACHINES[m[3]][2], "a nation: federation, sakura, jade, union, dragon, great", true)
	end)
end

define("Squad", {"soldiers", "backup", "allies"}, ";squad <count> <kit> - allied NPCs rally around you and hunt the nearest anomalies (kits: soldier, medic, officer, police, firefighter)", function(player, args)
	local summonSquad = _G.TLN_SummonSquad
	if type(summonSquad) ~= "function" then reply("No ally service is running on this server") return end
	local root = characterRoot(player)
	if not root then reply("You have no character to rally the squad at") return end
	local placed = summonSquad(root.Position, tonumber(args[1]) or 4, args[2])
	reply(placed .. (placed == 1 and " ally rallied" or " allies rallied") .. " - engaging the nearest anomalies")
end)

define("Convoy", {"cavalry", "humveesquad"}, ";convoy - an HMV rolls up in front of you with a squad of soldiers rallied at your side", function(player)
	local spawnVehicle = _G.TLN_AdminSpawnVehicle
	local summonSquad = _G.TLN_SummonSquad
	if type(spawnVehicle) ~= "function" then reply("No vehicle service is running on this server") return end
	if type(summonSquad) ~= "function" then reply("No ally service is running on this server") return end
	local root = characterRoot(player)
	if not root then reply("You have no character to summon at") return end
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	flat = flat.Magnitude > 0.1 and flat.Unit or Vector3.new(0, 0, -1)
	if not spawnVehicle(root.Position + flat * 20, "TLN_HMV", root.Position) then
		reply("The HMV template is missing from the game")
		return
	end
	local placed = summonSquad(root.Position, 4, "Soldier")
	reply("HMV on station with " .. placed .. " soldiers rallied - engaging the nearest anomalies")
end)

define("Dismiss", {"dismissallies", "retreat"}, ";dismiss - sends your rallied allied squads home", function()
	local dismissSquad = _G.TLN_DismissSquad
	if type(dismissSquad) ~= "function" then reply("No ally service is running on this server") return end
	local dismissed = dismissSquad()
	reply(dismissed .. (dismissed == 1 and " ally sent" or " allies sent") .. " home")
end)

define("AddXP", {"xp"}, ";addxp <player> <amount> - grants XP", function(player, args)
	local target = findPlayer(args[1]) or player
	local amount = math.clamp(math.floor(tonumber(args[2]) or 100), 1, 100000)
	local hook = getHook("AddXP")
	if hook then hook:Fire(target, amount, "admin command")
	elseif type(_G.TLN_AddXP) == "function" then _G.TLN_AddXP(target, amount, "admin command")
	else reply("No progression service is running on this server") end
end)

define("AddYen", {"yen"}, ";addyen <player> <amount> - grants Yen", function(player, args)
	local target = findPlayer(args[1]) or player
	local amount = math.clamp(math.floor(tonumber(args[2]) or 100), 1, 1000000)
	local hook = getHook("AddYen")
	if hook then hook:Fire(target, amount)
	else reply("No economy service is running on this server") end
end)

define("Zeus", {"thundergod", "godmode"}, ";zeus <player> - thunder god mode: lightning staff, invincibility, clear skies", function(player, args)
	local target = findPlayer(args[1]) or player
	local assets = ServerStorage:FindFirstChild("ZeusAssets")
	local toolTemplate = assets and assets:FindFirstChild("Thunderbolt")
	if not toolTemplate or not toolTemplate:IsA("Tool") then reply("The Zeus kit is missing from ServerStorage") return end
	if activeZeus[target] then
		disableZeus(target)
		reply(target.Name .. " lays down the thunder god mantle")
		if next(activeZeus) == nil then restoreAtmosphere() end
	else
		enableZeus(target, toolTemplate)
		applyClearSky()
		reply(target.Name .. " takes up the thunder god mantle")
	end
end)

define("Purge", {"clearzombies"}, ";purge - puts down every anomaly walking the ward", function()
	local count = 0
	for _, x in ipairs(livingEnemies()) do
		count += 1
		x[2]:TakeDamage(x[2].Health + 100)
	end
	reply(count .. " anomalies put down")
end)

define("Zombies", {"countzombies"}, ";zombies - counts the anomalies walking the ward", function()
	local count = #livingEnemies()
	reply(count .. (count == 1 and " anomaly is" or " anomalies are") .. " walking the ward")
end)

define("Daylight", {"dawn", "sunrise"}, ";daylight - turns the ward's night into bright day", function()
	Lighting.ClockTime = 14
end)

define("Nightfall", {"dusk", "midnight"}, ";nightfall - drops the ward back into the night", function()
	Lighting.ClockTime = 0.8
end)

-- THE END: 15 gunship sorties at once, spread across every living anomaly
-- cluster in the ward, saturating the streets with missiles and gun fire.
define("TheEnd", {"apocalypse", "endtimes"}, ";theend - 15 gunships darken the sky and rain fire on every anomaly in the ward", function(player)
	local adminGunship = _G.TLN_AdminGunship
	if type(adminGunship) ~= "function" then reply("No gunship service is running on this server") return end
	local list = livingEnemies()
	if #list == 0 then reply("Nothing living left to end") return end
	-- spread the 15 focus points across every anomaly walking the ward
	local focuses = {}
	local step = math.max(1, math.floor(#list / 15))
	for i = 1, #list, step do table.insert(focuses, list[i][3].Position) end
	while #focuses < 15 do table.insert(focuses, list[math.random(1, #list)][3].Position) end
	task.spawn(function()
		for i = 1, 15 do
			pcall(adminGunship, focuses[i], "the end")
			task.wait(0.8)
		end
	end)
	reply("THE END: 15 gunships inbound - the sky opens over the ward")
end)

-- UFO: an abductor saucer built on the spot. It hangs over the ward, spins,
-- drifts in a slow sweep and tractor-beams every anomaly it passes over:
-- they rise into the beam and disintegrate up top. After 90s it climbs away.
local function buildUfoModel(center)
	local model = Instance.new("Model")
	model.Name = "AbductorUFO"
	local vertical = CFrame.Angles(0, 0, math.rad(90)) -- cylinder axis -> vertical
	local function part(name, shape, size, color, material, cf, transparency)
		local p = Instance.new("Part")
		p.Name = name p.Shape = shape p.Size = size p.Color = color p.Material = material
		p.Anchored = true p.CanCollide = false p.CanQuery = false p.CanTouch = false p.CastShadow = false
		p.Transparency = transparency or 0 p.CFrame = cf p.Parent = model
		return p
	end
	local disc = part("Saucer", Enum.PartType.Cylinder, Vector3.new(5, 46, 46),
		Color3.fromRGB(40, 44, 52), Enum.Material.Metal, CFrame.new(center) * vertical)
	part("Rim", Enum.PartType.Cylinder, Vector3.new(2, 50, 50),
		Color3.fromRGB(24, 26, 32), Enum.Material.DiamondPlate, CFrame.new(center + Vector3.new(0, -2, 0)) * vertical)
	part("Dome", Enum.PartType.Ball, Vector3.new(15, 15, 15),
		Color3.fromRGB(120, 255, 170), Enum.Material.Neon, CFrame.new(center + Vector3.new(0, 4.5, 0)), 0.35)
	part("TractorBeam", Enum.PartType.Cylinder, Vector3.new(120, 18, 18),
		Color3.fromRGB(90, 255, 150), Enum.Material.Neon, CFrame.new(center - Vector3.new(0, 60, 0)) * vertical, 0.82)
	for i = 1, 8 do
		local a = math.rad(i * 45)
		part("Light" .. i, Enum.PartType.Ball, Vector3.new(2.4, 2.4, 2.4),
			(i % 2 == 0 and Color3.fromRGB(255, 60, 60) or Color3.fromRGB(90, 255, 150)),
			Enum.Material.Neon, CFrame.new(center + Vector3.new(math.cos(a) * 23, 1.5, math.sin(a) * 23)))
	end
	model.PrimaryPart = disc
	model.Parent = workspace
	return model
end

define("UFO", {"saucer", "abductor"}, ";ufo - an abductor saucer hangs over the ward and tractor-beams every anomaly it drifts across", function(player)
	local root = characterRoot(player)
	if not root then reply("You have no character to summon the saucer over") return end
	if workspace:FindFirstChild("AbductorUFO") then reply("A saucer is already over the ward - one is enough") return end
	local model = buildUfoModel(root.Position + Vector3.new(0, 120, 0))
	reply("Unidentified craft inbound - keep your feet on the ground")
	task.spawn(function()
		local base = root.Position + Vector3.new(0, 120, 0)
		local spin, t, driftA = 0, 0, math.random() * math.pi * 2
		local lifted = {} -- humanoid -> true while caught in the beam
		while model.Parent do
			t += 0.06 spin += 0.13 driftA += 0.012
			-- slow wandering sweep over the ward
			local pos = base + Vector3.new(math.cos(driftA) * 55, math.sin(t * 0.35) * 6, math.sin(driftA) * 55)
			model:PivotTo(CFrame.new(pos) * CFrame.Angles(0, spin, 0))
			-- tractor beam: lift the anomalies beneath the saucer, end them up top
			for _, x in ipairs(livingEnemies()) do
				local p = x[3].Position
				local flatD = Vector3.new(p.X - pos.X, 0, p.Z - pos.Z).Magnitude
				if flatD < 16 and p.Y < pos.Y - 10 then
					x[3].AssemblyLinearVelocity = Vector3.new(0, 38, 0)
					if not x[2].PlatformStand then x[2].PlatformStand = true end
					lifted[x[2]] = true
					if pos.Y - p.Y < 28 then
						x[2]:TakeDamage(x[2].Health + 100)
						lifted[x[2]] = nil
					end
				elseif lifted[x[2]] then
					x[2].PlatformStand = false
					lifted[x[2]] = nil
				end
			end
			-- after 90 seconds the craft climbs away and leaves
			if t > 90 then
				base += Vector3.new(0, 2.4, 0)
				if base.Y - (root.Position.Y + 120) > 400 then model:Destroy() break end
			end
			task.wait(0.06)
		end
		for h in pairs(lifted) do pcall(function() h.PlatformStand = false end) end
	end)
end)

-- FINAL BOSS: the ward's worst rises in a ring around you - 10 brutes,
-- 10 spitters (Gaki) and 10 screamers, all through the normal AI pipeline.
define("FinalBoss", {"finalwave"}, ";finalboss - 10 brutes, 10 spitters and 10 screamers rise around you", function(player)
	local spawnAnomaly = _G.TLN_SpawnAnomaly
	if type(spawnAnomaly) ~= "function" then reply("No zombie director is running on this server") return end
	local root = characterRoot(player)
	if not root then reply("You have no character to raise the anomalies around") return end
	local centre = root.Position
	local roster = { { "Anom_Brute", 10 }, { "Anom_Gaki", 10 }, { "Anom_Screamer", 10 } }
	reply("THE FINAL BOSSES RISE - brutes, spitters and screamers claw up around you")
	task.spawn(function()
		local placed = 0
		for _, entry in ipairs(roster) do
			for i = 1, entry[2] do
				local a = math.rad((i / entry[2]) * 360 + math.random(-12, 12))
				local r = 26 + math.random(0, 14)
				if spawnAnomaly(entry[1], centre + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r), 8) then placed += 1 end
				task.wait(0.25)
			end
		end
		reply(placed .. (placed == 1 and " anomaly risen" or " anomalies risen") .. " - the ward's worst is out")
	end)
end)

-- extra admin commands

define("Nuke", {"firestorm"}, ";nuke - one massive warhead detonation centred on you (everything nearby goes)", function(player)
	local root = characterRoot(player)
	if not root then reply("You have no character to centre the blast on") return end
	local explode = _G.TLN_Explode
	if type(explode) ~= "function" then reply("No destruction service is running on this server") return end
	explode(root.Position, { radius = 60, damage = 5000, kind = "missile", hurtPlayers = 60 })
	reply("Warhead away - you may want to run")
end)

local blackoutOn = false
local blackoutBackup = nil
define("Blackout", {"lightsout", "eclipse"}, ";blackout - toggles a total ward blackout: no lights, heavy fog", function()
	if not blackoutOn then
		blackoutBackup = {
			ClockTime = Lighting.ClockTime, Brightness = Lighting.Brightness,
			Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient,
			FogColor = Lighting.FogColor, FogStart = Lighting.FogStart, FogEnd = Lighting.FogEnd,
		}
		Lighting.ClockTime = 0 Lighting.Brightness = 0
		Lighting.Ambient = Color3.new(0, 0, 0) Lighting.OutdoorAmbient = Color3.new(0, 0, 0)
		Lighting.FogColor = Color3.fromRGB(10, 10, 14) Lighting.FogStart = 10 Lighting.FogEnd = 90
		blackoutOn = true
		reply("The ward goes dark - total blackout")
	else
		if blackoutBackup then
			for k, v in pairs(blackoutBackup) do Lighting[k] = v end
			end
		blackoutOn = false
		reply("Power restored - the lights come back")
	end
end)

define("HealAll", {"heal", "mend"}, ";heal - every survivor in the ward is patched back to full health", function()
	local count = 0
	for _, p in ipairs(Players:GetPlayers()) do
		local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if h and h.MaxHealth > 0 and h.Health < h.MaxHealth then h.Health = h.MaxHealth count += 1 end
	end
	reply(count .. (count == 1 and " survivor patched" or " survivors patched"))
end)

-- NEW FEATURE ADMIN COMMANDS (Dual R6 Raid Bosses, 3 Horror Interiors, Breakers, Armory Cosmetics, Squad Bonus)
define("Boss", {"spawnboss", "oni", "shogun"}, ";boss [shogun|tengu|random] [well|altar] - awakens Kurogane no Oni or Yomi no Daitengu near you or at their shrine", function(player, args)
	if type(_G.SpawnWardBoss) ~= "function" then reply("BossService is not active") return end
	local root = characterRoot(player)
	local bossId = "Shogun"
	local useLandmark = nil
	for _, a in ipairs(args) do
		local al = string.lower(a)
		if al == "tengu" or al == "daitengu" or al == "storm" then
			bossId = "Tengu"
		elseif al == "shogun" or al == "oni" or al == "kurogane" then
			bossId = "Shogun"
		elseif al == "random" then
			bossId = "Random"
		elseif al == "well" or al == "altar" or al == "shrine" then
			useLandmark = al
		end
	end
	local pos
	if useLandmark == "well" then
		pos = Vector3.new(0, -59, -332)
	elseif useLandmark == "altar" or useLandmark == "shrine" then
		pos = Vector3.new(0, 3, -118)
	elseif root then
		pos = root.Position + root.CFrame.LookVector * 28
	else
		pos = (bossId == "Tengu") and Vector3.new(0, 3, -118) or Vector3.new(0, -59, -332)
	end
	local ok, spawnedName = _G.SpawnWardBoss(pos, player.Name, bossId)
	if ok == false then
		reply("A Raid Boss is already awakened! Use ;killboss first.")
	else
		reply((spawnedName or bossId) .. " has awakened!")
	end
end)

define("Tengu", {"daitengu", "stormboss"}, ";tengu [altar] - awakens Yomi no Daitengu (Storm Lord Raid Boss) near you or at Sakura Park Storm Altar", function(player, args)
	if type(_G.SpawnWardBoss) ~= "function" then reply("BossService is not active") return end
	local root = characterRoot(player)
	local pos = Vector3.new(0, 3, -118)
	if args[1] ~= "altar" and root then
		pos = root.Position + root.CFrame.LookVector * 28
	end
	local ok, spawnedName = _G.SpawnWardBoss(pos, player.Name, "Tengu")
	reply(ok == false and "A Raid Boss is already awakened!" or ((spawnedName or "YOMI NO DAITENGU") .. " descends in thunder!"))
end)

define("KillBoss", {"slayboss", "defeatboss"}, ";killboss - defeats any active Raid Boss (triggers drops, Yen/XP & Slayer title)", function()
	local boss = type(_G.GetActiveWardBoss) == "function" and _G.GetActiveWardBoss() or nil
	if not (boss and boss.Parent) then
		local enemies = workspace:FindFirstChild("Enemies")
		if enemies then
			for _, m in ipairs(enemies:GetChildren()) do
				if m:GetAttribute("IsBoss") == true or m.Name == "Boss_KuroganeNoOni" or m.Name == "Boss_YomiTengu" then
					boss = m
					break
				end
			end
		end
	end
	local hum = boss and boss:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then reply("No Raid Boss is active right now") return end
	hum:TakeDamage(hum.MaxHealth + 9999)
	reply((boss.Name or "Raid Boss") .. " vanquished!")
end)

define("TpTengu", {"tpaltar", "stormaltar"}, ";tptengu - teleport to the Tengu Storm Altar in Kamikawa Sakura Park", function(player)
	local char = player.Character
	if not char then return end
	local dest = Vector3.new(0, 4, -110)
	pcall(function() player:RequestStreamAroundAsync(dest, 2.5) end)
	char:PivotTo(CFrame.lookAt(dest, Vector3.new(0, 5, -140)))
	reply("Teleported to the hospital square.")
end)

define("TpWell", {"well"}, ";tpwell - teleport to the Cursed Well in CastleCourtyard", function(player)
	local char = player.Character
	if not char then return end
	local dest = Vector3.new(0, -58, -280)
	pcall(function() player:RequestStreamAroundAsync(dest, 2.5) end)
	char:PivotTo(CFrame.lookAt(dest, Vector3.new(0, -58, -306)))
	reply("Teleported to the well.")
end)

define("TpVault", {"vault"}, ";tpvault - teleport to Castle Keep Vault interior", function(player)
	local char = player.Character
	if not char then return end
	local dest = Vector3.new(90, 48, -280)
	pcall(function() player:RequestStreamAroundAsync(dest, 2.5) end)
	char:PivotTo(CFrame.lookAt(dest, Vector3.new(0, 80, -306)))
	reply("Teleported to the castle yard.")
end)

define("TpER", {"er", "hospitaler"}, ";tper - teleport to Hospital ER Wing interior", function(player)
	local char = player.Character
	if not char then return end
	local dest = Vector3.new(0, 5, -150)
	pcall(function() player:RequestStreamAroundAsync(dest, 2.5) end)
	char:PivotTo(CFrame.lookAt(dest, Vector3.new(0, 5, -180)))
	reply("Teleported to the hospital.")
end)

define("TpShelter", {"shelter", "b1"}, ";tpshelter - teleport inside Flooded B1 Emergency Shelter under Yomikawa Underground", function(player)
	local char = player.Character
	if not char then return end
	local dest = Vector3.new(0, -17, 170)
	pcall(function() player:RequestStreamAroundAsync(dest, 2.5) end)
	char:PivotTo(CFrame.lookAt(dest, Vector3.new(0, -17, 200)))
	reply("Teleported to the underpass.")
end)

define("Breakers", {"power", "restorepower"}, ";breakers - activates all Interior Emergency Power Breakers (ER & B1 Shelter)", function(player)
	if type(_G.TLN_TriggerAllBreakers) ~= "function" then reply("This map has no breakers") return end
	local n = _G.TLN_TriggerAllBreakers(player)
	reply(n > 0 and ("Restored " .. n .. " interior emergency breaker(s)!") or "All emergency breakers are already active.")
end)

define("Cosmetics", {"unlockcosmetics"}, ";cosmetics [player] - unlocks all Armory Weapon Skins, Spell Skins, Flashlight Lenses & Titles", function(player, args)
	if type(_G.TLN_AdminCosmetic) ~= "function" then reply("CosmeticService not loaded") return end
	local target = findPlayer(args[1]) or player
	local _, msg = _G.TLN_AdminCosmetic(target, "unlockall")
	reply(msg)
end)

define("Skin", {"weaponskin"}, ";skin <id> - equips a Weapon Skin (e.g. WS_M4_Futsunushi, WS_Magnum_Amaterasu, WS_M4_OniShogun)", function(player, args)
	if type(_G.TLN_AdminCosmetic) ~= "function" then reply("CosmeticService not loaded") return end
	local _, msg = _G.TLN_AdminCosmetic(player, "set", "WeaponSkins", args[1] or "")
	reply(msg)
end)

define("SpellSkin", {"sskin"}, ";spellskin <id> - equips a Spell VFX/SFX Skin (e.g. SS_Kagutsuchi_VoidEclipse, SS_Futsunushi_Celestial, SS_YomiBaku_SolarNova, SS_Shikigami_AstralCrow)", function(player, args)
	if type(_G.TLN_AdminCosmetic) ~= "function" then reply("CosmeticService not loaded") return end
	local _, msg = _G.TLN_AdminCosmetic(player, "set", "SpellSkins", args[1] or "")
	reply(msg)
end)

define("UnlockSpells", {"allspells", "spells"}, ";unlockspells [level] - unlocks all 20 Onmyodo spells including 0.5% Forbidden Gacha spells (Amaterasu, Tsukuyomi, YomiBaku, Shikigami)", function(player, args)
	if type(_G.TLN_AdminUnlockAllSpells) ~= "function" then reply("WardSecretsService not loaded") return end
	local _, msg = _G.TLN_AdminUnlockAllSpells(player, tonumber(args[1]) or 3)
	reply(msg)
end)

define("Lens", {"flashlight"}, ";lens <id> - equips a Flashlight Lens (White, Tungsten, CrimsonNV, JadeOnmyo, Ultraviolet)", function(player, args)
	if type(_G.TLN_AdminCosmetic) ~= "function" then reply("CosmeticService not loaded") return end
	local _, msg = _G.TLN_AdminCosmetic(player, "set", "FlashlightLenses", args[1] or "")
	reply(msg)
end)

define("Title", {"survivortitle"}, ";title <id> - equips a Survivor Title (Default, WardWalker, ShrineGuardian, DemonParrier, ShogunSlayer, TenguSlayer, LastNoobian)", function(player, args)
	if type(_G.TLN_AdminCosmetic) ~= "function" then reply("CosmeticService not loaded") return end
	local _, msg = _G.TLN_AdminCosmetic(player, "set", "SurvivorTitles", args[1] or "")
	reply(msg)
end)

define("SetNpc", {"swapnpc", "friendnpc"}, ";setnpc <name|nearest|all|enemies> <username|off> - an NPC or soldier gets the face of a Roblox player (off = his own again)", function(player, args)
	if not args[1] then reply("Say it like this: ;setnpc nearest Builderman  (or a name, all, enemies; off = his own face again)") return end
	if not args[2] then args = { "nearest", args[1] } end
	-- the people of the story first, then the soldiers
	if workspace:GetAttribute("MatchMode") ~= "War" and type(_G.TLN_SetNpcPlayer) == "function" and not ({ nearest = 1, near = 1, all = 1, enemies = 1 })[args[1]:lower()] then
		local ok, msg = _G.TLN_SetNpcPlayer(args[1], args[2])
		if ok or not _G.TLN_SetSoldier then reply(msg) return end
	end
	if type(_G.TLN_SetSoldier) ~= "function" then reply("No soldiers here") return end
	local _, msg = _G.TLN_SetSoldier(player, args[1], args[2])
	reply(msg)
end)

define("SummonFriend", {"friend", "callfriend"}, ";summonfriend <usernameOrUserId> [weapon] - summons a Roblox friend's R15 avatar armed & fighting beside you", function(player, args)
	if type(_G.TLN_SummonFriend) ~= "function" then reply("AllyService not loaded") return end
	if not args[1] then reply("Usage: ;summonfriend <usernameOrUserId> [M4|Shotgun|SMG|Handgun]") return end
	local root = characterRoot(player)
	if not root then reply("You have no character") return end
	local _, msg = _G.TLN_SummonFriend(root.Position, args[1], args[2])
	reply(msg)
end)

define("SquadBonus", {"sqbonus"}, ";squadbonus <0|15|30|45> - sets your SquadBonusPct override for testing", function(player, args)
	local pct = math.clamp(math.floor(tonumber(args[1]) or 45), 0, 45)
	player:SetAttribute("SquadBonusPct", pct)
	reply(("SquadBonusPct set to +%d%% Yen & XP"):format(pct))
end)

define("Help", {"commands"}, ";help - lists every command", function()
	local list = {}
	for _, entry in ipairs(primaryCommands) do table.insert(list, entry.usage) end
	table.sort(list)
	reply("Admin commands (" .. #list .. "): " .. table.concat(list, " | "))
end)

-- CHAT HOOKS
local function onChatted(player, message)
	if string.sub(message, 1, #PREFIX) ~= PREFIX then return end
	if not isAdmin(player) then return end
	local parts = {}
	for word in string.gmatch(string.sub(message, #PREFIX + 1), "%S+") do table.insert(parts, string.lower(word)) end
	if #parts == 0 then return end
	_activeSender = player
	local entry = commands[parts[1]]
	if not entry then
		reply("Unknown command: " .. parts[1] .. " - say ;help for the list")
		return
	end
	local cmdArgs = { table.unpack(parts, 2) }
	local ok, err = pcall(entry.run, player, cmdArgs)
	if not ok then reply("Command failed: " .. tostring(err)) end
end

local function onPlayerAdded(player)
	player.Chatted:Connect(function(message) onChatted(player, message) end)
end
Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do onPlayerAdded(player) end

-- hide ";" command messages from everyone except the sender
local function bindDeliveryFilter()
	local channels = TextChatService:WaitForChild("TextChannels", 30)
	if not channels then return end
	local general = channels:WaitForChild("RBXGeneral", 30)
	if not general then return end
	general.ShouldDeliverCallback = function(message)
		if string.sub(message.Text, 1, #PREFIX) == PREFIX then return false end
		return true
	end
end
task.spawn(bindDeliveryFilter)

print("[ChatCommands] Active - say ;help in chat for the admin command list")
-- (tanks 1) Dec 26 2026

-- (air 1) Dec 26 2026

-- (door 1) Dec 26 2026

-- (rides 1) Dec 26 2026

-- (face 1) Dec 26 2026

-- (steel 1) Jan 1 2027
