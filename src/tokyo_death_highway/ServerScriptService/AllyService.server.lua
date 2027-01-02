-- AllyService (server): the ally cast who hold posts in the ward and the Sanctuary.
-- Nov 17 2026 (SDF soldiers), Nov 21 2026 (the whole cast: roles, talk + services, ally-to-ally
-- behaviour, close-range melee).
--
-- Posts are Parts in workspace.AllyPosts (same script in both places). Post attributes:
--   Kit       Soldier | Medic | Officer | Police | Firefighter | Worker | Doctor | Keeper (default Soldier)
--             -> ServerStorage.AllyTemplates.AK_<Kit> (AllyKit, optimised: 6 parts per ally)
--   Weapon    gun id from ItemRegistryData, or "None"; default from the role (ROLE below)
--   Callsign  name on the tag and in the dialogue
--   Range     gun engagement range in studs (default 85, lobby 0 = never shoots)
--   PatrolTo  optional Vector3: walks between the post and this point when idle
--   RoamRadius  wander radius between guard spells (default 20, lobby 12; 0 = stay)
--   Leash     how far they leave the post to chase / investigate / support / flee (default 45)
--   Lines     optional "|"-separated talk lines (replace the role's lines)
--   Unit      optional line under the name (default: the role's unit)
--   UserId / Username  optional: wear that Roblox player's (a friend's) live avatar - R15 by default,
--             Rig = "R6" for the R6 version (plays every one of the game's own clips). Falls back to
--             the kit body if Roblox can't hand the avatar over. Live: ;setnpc <name> <user|off>,
--             ;summonfriend <user> [weapon] beside you (ward: armed), ;dismiss sends them home.
--   R15Template  optional: an R15 body from ServerStorage.AllyTemplates (the Keeper uses Keeper_R15)
--
-- Players press E (AllyTalk prompt) to talk: the ally turns to face them, gestures, and the client
-- (AllyDialog) shows the line plus the role's options; Remotes.AllyTalk carries both ways and every
-- choice is checked here (distance, cooldowns). Services: treat wounds (Medic, Doctor), spare
-- rounds (Police), supplies (Worker), orders / deployment (Officer), purification (Keeper, opens
-- the shrine), follow / hold (Soldier, Firefighter, ward only).
-- Between allies: idle pairs chat (face each other, gesture, trade lines), soldiers salute the
-- officer, medics walk over and patch soldiers up, and allies greet survivors who walk up.
-- Animations: allies play the SAME clips as players (AnimIds Player/* and Weapon/* through
-- LocalAnimations) - movement (walk / back / strafe / sprint, kneel at range), kick, parry,
-- push, light A/B, heavy, stomp, pickup, healing - so one clip set serves both.
-- Hostiles (ward): armed allies shoot what they see (backing off when one gets close); anything that gets within arm's reach is
-- parried, kicked down, butt-stroked or (Firefighter) hit with the axe; unarmed allies run for an
-- armed one. Damage goes through the Humanoid / EnemyBrain, so staggers and kills work as usual.
-- Clients draw tracers (Remotes.AllyShot). Anomalies don't target allies; players can't hurt them.

local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local PathfindingService = game:GetService("PathfindingService")

local postsFolder = workspace:WaitForChild("AllyPosts", 20)
if not postsFolder then return end

local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local Remotes = HG:WaitForChild("Remotes")
local LocalAnimations = require(Modules:WaitForChild("LocalAnimations"))
require(Modules:WaitForChild("ItemRegistry")) -- (puts the real numbers on the guns first)
local Registry = require(Modules:WaitForChild("ItemRegistryData"))
local Body = require(Modules:WaitForChild("BodyHealth"))
local PlaceConfig = require(Modules:WaitForChild("PlaceConfig"))
local LocoBlend = require(Modules:WaitForChild("LocoBlend"))
local ArmyData = require(Modules:WaitForChild("ArmyData"))
local NpcGun = require(ServerStorage:WaitForChild("NpcGun"))
local WeaponModels = HG:WaitForChild("WeaponModel")
local okNav, NavHelper = pcall(require, Modules:WaitForChild("NavHelper", 10))
if not okNav then NavHelper = nil end
local okBrain, EnemyBrain = pcall(require, Modules:WaitForChild("EnemyBrain", 10))
if not okBrain then EnemyBrain = nil end
local okInv, ServerInventory = pcall(require, Modules:WaitForChild("ServerInventory", 10))
if not okInv then ServerInventory = nil end

local function remote(name)
	local r = Remotes:FindFirstChild(name)
	if not r then
		r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = Remotes
	end
	return r
end
local shotRemote = remote("AllyShot")
local talkRemote = remote("AllyTalk")
local gameHint = Remotes:FindFirstChild("GameHint")

local IS_LOBBY = PlaceConfig.isLobby and PlaceConfig.isLobby() or false
local DAMAGE_SCALE = 0.75

local allies = workspace:FindFirstChild("Allies") or Instance.new("Folder")
allies.Name = "Allies"
allies.Parent = workspace

local function pick(t) return t[math.random(1, #t)] end
local function flatDist(a, b) return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude end

---------------------------------------------------------------------------
-- Roles
---------------------------------------------------------------------------
local ROLE = {
	Soldier     = { unit = "桜国防衛隊 · SDF", weapon = "M4", service = "follow" },
	Medic       = { unit = "桜国防衛隊 · MEDIC", weapon = "SMG", service = "treat", cooldown = 150, medic = true },
	Officer     = { unit = "陸自 第2中隊 · CAPTAIN", weapon = "Handgun", service = "orders", officer = true },
	Police      = { unit = "夜見川警察 · KOBAN", weapon = "Handgun", service = "rounds", cooldown = 180 },
	Firefighter = { unit = "夜見川消防 · FIRE BRIGADE", melee = "FireAxe", service = "follow" },
	Worker      = { unit = "星空建設 · TUNNEL WORKS", service = "supplies", cooldown = 240 },
	Doctor      = { unit = "夜見川診療所 · CLINIC", service = "treat", cooldown = 120, medic = true },
	Keeper      = { unit = "神山神社 · SHRINE KEEPER", service = "shrine" },
	Civilian    = { unit = "避難民 · SANCTUARY", service = nil },
	-- Dec 21 2026 cast
	Hunter      = { unit = "夜見川猟友会 · HUNTERS' CLUB", weapon = "Shotgun", service = "follow" },
	Marksman    = { unit = "桜国防衛隊 · MARKSMAN", weapon = "M4", service = "follow" },
	Riot        = { unit = "夜見川警察 · RIOT SQUAD", weapon = "Handgun", service = "rounds", cooldown = 180 },
	Paramedic   = { unit = "夜見川消防 · AMBULANCE 1", service = "treat", cooldown = 140, medic = true },
	Mechanic    = { unit = "陸自 輸送隊 · MOTOR POOL", service = "supplies", cooldown = 240 },
	Cook        = { unit = "避難所 · FIELD KITCHEN", service = nil },
	-- Dec 24 2026: the armies (ArmyData)
	Sakura      = { unit = "SAKURA DEFENSE FORCE", weapon = "Type20", service = "follow" },
	Union       = { unit = "THE UNION", weapon = "AK12", service = "follow" },
	Federation  = { unit = "FEDERATION MARINES", weapon = "M4", service = "follow" },
	Dragon      = { unit = "DRAGON NATION", weapon = "QBZ191", service = nil },
	Great       = { unit = "THE GREAT NATION", weapon = "STV215", service = nil },
	GreatMech   = { unit = "GREAT NATION · MECHANIC", service = nil },
}
local SALUTES_OFFICER = { Soldier = true, Medic = true, Police = true, Marksman = true, Riot = true }

local LINES = {
	Soldier = {
		lobby = {
			"Convoy rolls when your squad's ready. Not before.",
			"Nothing crosses the torii. Rest while you can.",
			"Check your gear at the stash. Out there you only have what you carry.",
			"The ward was home to forty thousand people. Bring some of them back.",
		},
		ward = {
			"Stay behind me. I've got this street.",
			"3rd Platoon went dark at 02:40. You see them, you tell me.",
			"They come running when you shoot. Use the noise - or don't.",
			"We hold here until the evac flies. Fall back to us if it gets bad.",
			"Don't let them grab you. Kick, break free, keep moving.",
		},
	},
	Medic = {
		lobby = {
			"Bites first, then scratches. Sit down if you're dizzy.",
			"Green herb slows it. Only the shrine ends it.",
			"I patch people up so they can go back down. I hate that part.",
		},
		ward = {
			"Show me the wound. Quick.",
			"Black at the edges means the shrine. Today, not tomorrow.",
			"Stay close. I can't treat what I can't reach.",
		},
	},
	Officer = {
		lobby = {
			"Captain Arai, 2nd Company. The convoy runs on my word. Bring people back and it keeps running.",
			"They respond to sound, not light. Remember that and you'll live.",
			"3rd Platoon went up to re-light the relay mast. Contact lost at 02:40. Sgt. Mori was with them.",
			"The Governor sealed the ward. My orders are to hold the line. Nobody ordered me to stop looking.",
		},
		ward = {
			"Noise discipline. Every shot rings a dinner bell.",
			"The field post holds while the relay holds. Keep it lit.",
			"If you find 3rd Platoon's tags, bring them to me.",
		},
	},
	Police = {
		lobby = {
			"Sato, Kamiyama Street koban. Still on duty. Nobody told me to stop.",
			"I left my locker key on the Humvee at the roadblock. If you're passing...",
			"Thirty years on that street. I knew every face. I still do.",
		},
		ward = {
			"Keep to the main roads. The alleys are where they wait.",
			"This is my beat. I'm not leaving it to them.",
			"Need rounds? Ask. I've more than I can fire.",
		},
	},
	Firefighter = {
		lobby = {
			"Station 2's engine is still in the bay. Ambulance 1 never came back.",
			"An axe doesn't run out of ammo.",
			"We go in when everyone else comes out. Same as always.",
		},
		ward = {
			"Stay behind the axe.",
			"Doors, locks, skulls. It opens all of them.",
			"Fire's the one thing they won't walk through.",
		},
	},
	Worker = {
		lobby = {
			"We were digging under the castle quarter. Then the water came up black.",
			"Don't ask me what we hit. I don't want to say it out loud.",
			"Take what you need. Scrap, powder. I'm not going back down there.",
		},
		ward = {
			"Hoshizora Works. We sealed the underpass with ofuda. It isn't holding.",
			"The tunnel runs under the whole castle quarter. Stay out of it.",
			"I've got scrap and powder. You've got a gun. Fair trade.",
		},
	},
	Doctor = {
		lobby = {
			"Bed three sat up at 23:30. I wrote it down because I didn't believe it.",
			"Herbs slow it. Purification ends it. Medicine still matters in between.",
			"Sit. Let me look at you before you go back down.",
		},
		ward = {
			"I locked the quarantine wing myself. Don't open it unless you have to.",
			"If they bit you, tell me now. Not later.",
			"Keep your voice down. They're still in the corridors.",
		},
	},
	Keeper = {
		lobby = {
			"Nothing crosses the torii. It has held for four hundred years. It will hold tonight.",
			"Bring the Kegare up the hill. I will make it clean.",
			"The castle was built around the well, and the shrine around the castle. A seal, not a town.",
			"Rest. The ward will still be there. So will they.",
		},
		ward = { "Even here, the old ways hold a little." },
	},
	Civilian = {
		lobby = { "Stay safe out there in the Ward.", "Check your loadout before boarding the convoy." },
		ward = { "Keep moving! Stay behind cover!" },
	},
	Hunter = {
		lobby = {
			"Forty years I hunted bear on Kamiyama. Bears had the decency to stay dead.",
			"Slugs, not buckshot. Buckshot just makes them angry.",
			"The hunters' club met every Sunday. I'm the club now.",
		},
		ward = {
			"Walk where I walk. I know these hills.",
			"Wind's in our favour. They'll smell the town before they smell us.",
			"Aim for the head. Same as anything else.",
		},
	},
	Marksman = {
		lobby = {
			"Kuroda, 3rd Platoon's marksman. I wasn't at the relay mast. I should have been.",
			"From the water tower you can see the whole ward. You don't want to.",
			"One shot, one quiet. The noise brings the rest.",
		},
		ward = {
			"I've got your back from up here. Move.",
			"Anything that crosses the street is mine.",
			"Keep the shots far apart. Spacing is everything.",
		},
	},
	Riot = {
		lobby = {
			"Inoue, riot squad. We held the Hoshizora barricade for six hours. Shields don't get tired. People do.",
			"Some of my squad are still down there. Still holding the line, in a way.",
			"If you see a shield with a number on it, it isn't one of us anymore.",
		},
		ward = {
			"Behind the shield. Now.",
			"They don't flank. You should.",
			"Rounds? I'll split what I have.",
		},
	},
	Paramedic = {
		lobby = {
			"Saki, Ambulance 1. Everyone says we never came back. We came back. Just not all of us.",
			"Pressure on the wound, count to sixty. Works on everything except Kegare.",
			"Sit down. You're grey.",
		},
		ward = {
			"Hold still, I've got you.",
			"Black veins means the shrine. I can only buy you time.",
			"Stay close. I'm not armed.",
		},
	},
	Mechanic = {
		lobby = {
			"Daichi, motor pool. The trucks run because I don't sleep.",
			"Bring me scrap. Every engine on this hill is held together with it.",
			"The HMVs are loud. Loud is fine. Loud and stopped is the problem.",
		},
		ward = {
			"Cover me, I need two minutes on this engine.",
			"Take the scrap. You'll need it more than me.",
		},
	},
	Cook = {
		lobby = {
			"Goro. I had an izakaya on Hoshizora-dori. Now I have a pot and a lot of hungry people.",
			"Eat first. The dead will still be there after.",
			"Miso, rice, pickles. Same as my mother made. Same as the end of the world.",
		},
		ward = { "Keep your strength up out there." },
	},
}
local GREET = {
	Soldier = { "Survivor.", "Keep your head down.", "You made it up the hill. Good." },
	Medic = { "Hurt? Come here.", "Let me see you." },
	Officer = { "At ease.", "Report when you're ready." },
	Police = { "Evening.", "Stay out of trouble." },
	Firefighter = { "Yo.", "Still breathing? Good." },
	Worker = { "Hey.", "...You again." },
	Doctor = { "Are you hurt?", "Sit down if you need to." },
	Keeper = { "Welcome back, child.", "Be at peace here." },
	Civilian = { "Hey there.", "Good to see you.", "Watch your six out there." },
	Hunter = { "Hm.", "Still walking? Good." },
	Marksman = { "Saw you coming a mile off.", "Survivor." },
	Riot = { "Stay behind me.", "Evening." },
	Paramedic = { "Are you hurt?", "Let me look at you." },
	Mechanic = { "Mind the oil.", "Yo." },
	Cook = { "Hungry?", "Sit, sit." },
}
-- idle chatter between two allies: { first speaker, reply }
local CHATTER = {
	{ "Quiet night.", "Don't say that." },
	{ "You eaten?", "Konbini rice balls. Again." },
	{ "Any word from the relay?", "Static. Same as yesterday." },
	{ "How many came up today?", "Not enough." },
	{ "You hear that?", "...Just the wind. I think." },
	{ "Shift change at six.", "Nobody's coming at six." },
	{ "They say the castle well is black now.", "Then stay away from the castle." },
	{ "My sister was in Sakuragaoka.", "...We'll find her." },
}
local CONTACT_LINES = { "Contact!", "Contact front!", "Hostile - engaging!", "Teki da! Contact!", "Movement - engaging!" }
local DOWN_LINES = { "Target down.", "Got it.", "One less.", "Clear." }
local CHECK_LINES = { "Heard something...", "Checking it out.", "Movement. Moving up." }
local SUPPORT_LINES = { "Moving to support!", "On my way!", "Hold on - coming to you!" }
local RELOAD_LINES = { "Reloading!", "Changing mags!", "Cover me - reloading!" }
local BACK_LINES = { "Back on post.", "Area clear. Holding here." }
local FLEE_LINES = { "Get away from me!", "Help! Over here!", "They're here - run!" }
local MELEE_LINES = { "Back off!", "Hah!", "Get down!", "Not today!" }
local COMPASS = { "north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west" }
local function compass(fromPos, toPos)
	local d = toPos - fromPos
	local a = math.deg(math.atan2(d.X, -d.Z))
	return COMPASS[(math.floor((a + 22.5) / 45) % 8) + 1]
end

---------------------------------------------------------------------------
-- Bodies
---------------------------------------------------------------------------
local function findTemplate()
	local z = RS:FindFirstChild("ZombieWaveSystemV1")
	z = z and z:FindFirstChild("Zombies")
	local t = z and z:FindFirstChild("Anom_Soldier")
	if not t then
		local ra = ServerStorage:FindFirstChild("RangeAnomalies")
		t = ra and ra:FindFirstChild("Anom_Soldier", true)
	end
	return t
end

-- R6 rest offsets from the Torso centre (Roblox body space) for the visual's limb groups
local LIMB = { Head = "Head", Torso = "Torso", RArm = "Right Arm", LArm = "Left Arm", RLeg = "Right Leg", LLeg = "Left Leg" }
local REST = {
	Head = Vector3.new(0, 1.5, 0), Torso = Vector3.zero,
	RArm = Vector3.new(1.5, 0, 0), LArm = Vector3.new(-1.5, 0, 0),
	RLeg = Vector3.new(0.5, -2, 0), LLeg = Vector3.new(-0.5, -2, 0),
}

local function visualFor(kit)
	local f = ServerStorage:FindFirstChild("AllyTemplates")
	local v = f and f:FindFirstChild("AK_" .. kit)
	if v then return v end
	local old = ServerStorage:FindFirstChild("WardKitTemplates")
	return (f and f:FindFirstChild("AK_Soldier")) or (old and old:FindFirstChild("AK_Soldier"))
end

local function strip(p)
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
end

-- Friends as allies (Nov 27 2026): a post with a UserId (number) or Username (text) attribute wears that
-- Roblox player's live avatar (R15 by default, Rig = "R6" for the R6 version, which plays every one of
-- the game's own clips). The web calls retry a few times; if the avatar still can't be had, the post
-- falls back to its normal kit body.
local userIdCache = {}  -- lower-case name -> UserId (false = no such user)
local userIdFailed = {} -- lower-case name -> os.clock() of the last failed lookup (the API was busy)
local descCache = {}
local function resolveUserId(raw)
	if raw == nil then return nil end
	local n = tonumber(raw)
	if n and n > 0 then return math.floor(n) end
	local name = (tostring(raw):gsub("^@", ""))
	if name == "" then return nil end
	local key = name:lower()
	if userIdCache[key] ~= nil then return userIdCache[key] or nil end
	if userIdFailed[key] and os.clock() - userIdFailed[key] < 30 then return nil end
	for attempt = 1, 3 do
		local ok, uid = pcall(function() return Players:GetUserIdFromNameAsync(name) end)
		if ok then
			userIdCache[key] = (uid and uid > 0) and uid or false
			return userIdCache[key] or nil
		end
		if attempt < 3 then task.wait(attempt * 0.8) end
	end
	userIdFailed[key] = os.clock()
	return nil
end

local function createRigFromUserId(uid, wantR6)
	local desc = descCache[uid]
	if not desc then
		for attempt = 1, 3 do
			local ok, d = pcall(function() return Players:GetHumanoidDescriptionFromUserId(uid) end)
			if ok and d then desc = d break end
			if attempt < 3 then task.wait(attempt * 0.8) end
		end
		if not desc then return nil end
		descCache[uid] = desc
	end
	local rigType = wantR6 and Enum.HumanoidRigType.R6 or Enum.HumanoidRigType.R15
	for attempt = 1, 2 do
		local okM, mod = pcall(function() return Players:CreateHumanoidModelFromDescription(desc, rigType) end)
		if okM and mod then return mod end
		if attempt < 2 then task.wait(1) end
	end
	return nil
end

-- R6 grips are authored on the Right Arm, relative to its grip point (1 stud down, turned -90 deg about X).
-- An R15 hand has its own RightGripAttachment; the same grip relative to it puts the gun / the axe in
-- the fist whatever the avatar's proportions
local R6_GRIP = CFrame.new(0, -1, 0) * CFrame.Angles(math.rad(-90), 0, 0)
local function r15Grip(hand, c0R6)
	local att = hand and hand:FindFirstChild("RightGripAttachment")
	local base = att and att.CFrame or (CFrame.new(0, -0.15, 0) * CFrame.Angles(math.rad(-90), 0, 0))
	return base * R6_GRIP:Inverse() * c0R6
end

-- a weapon id typed any old way ("m4", "shotgun") -> the registry's id
local function weaponIdOf(w)
	if w == nil or w == "" then return nil end
	if Registry[w] then return w end
	local lw = tostring(w):lower()
	for id, e in pairs(Registry) do
		if type(e) == "table" and e.isWeapon and tostring(id):lower() == lw then return id end
	end
	return nil
end

local function buildAlly(tpl, post, kit, role)
	local callsign = post:GetAttribute("Callsign") or kit
	local uid = resolveUserId(post:GetAttribute("UserId") or post:GetAttribute("Username"))
	local rigAttr = tostring(post:GetAttribute("Rig") or "")
	local r15TplName = post:GetAttribute("R15Template")
	-- the R15 template body: an explicit R15Template, the Keeper, or Rig = "R15" without a friend. A friend
	-- whose avatar can't be loaded falls back to the post's normal kit, not to someone else's body
	local atFolder = ServerStorage:FindFirstChild("AllyTemplates")
	local tplName = r15TplName or (kit == "Keeper" and "Keeper_R15" or nil)
	-- (Dec 21 2026) every ally is R15 by default: the kit's R15 bodies (R15_<Kit>, R15_<Kit>_2, ...), one picked
	-- per callsign so a squad isn't a row of clones. Rig = "R6" on a post keeps the old R6 kit body.
	if not tplName and rigAttr ~= "R6" and not uid and atFolder then
		local opts = {}
		for _, c in ipairs(atFolder:GetChildren()) do
			if c:IsA("Model") and (c.Name == "R15_" .. kit or c.Name:match("^R15_" .. kit .. "_%d+$")) then table.insert(opts, c.Name) end
		end
		table.sort(opts)
		if #opts > 0 then
			local h = 0
			for i = 1, #callsign do h = (h * 31 + callsign:byte(i)) % 100003 end
			tplName = opts[h % #opts + 1]
		end
	end
	if not tplName and rigAttr == "R15" and not uid then tplName = "Keeper_R15" end
	local r15Src = tplName and atFolder and (atFolder:FindFirstChild(tplName) or atFolder:FindFirstChild("Keeper_R15")) or nil

	local m = nil
	local isR15 = false
	if uid then
		local liveRig = createRigFromUserId(uid, rigAttr == "R6")
		if liveRig then
			m = liveRig
			isR15 = (rigAttr ~= "R6")
		else
			warn(("[AllyService] %s: couldn't load the avatar of UserId %d (Roblox busy?) - using the %s kit"):format(post.Name, uid, kit))
		end
	end
	if not m and r15Src and r15Src:IsA("Model") then
		m = r15Src:Clone()
		isR15 = true
	end
	-- Upgraded Avatar Catalog R6 Ally Kits (Catalog_Soldier, Catalog_Medic, ..., keeping 100% of custom R6 combat animations)
	if not m and atFolder then
		local catR6 = atFolder:FindFirstChild("Catalog_" .. kit) or atFolder:FindFirstChild("Catalog_Soldier")
		if catR6 and catR6:IsA("Model") then
			m = catR6:Clone()
			isR15 = false
		end
	end

	if m then
		m.Name = "Ally_" .. callsign
		for _, c in ipairs(m:GetDescendants()) do
			if c:IsA("ValueBase") or c:IsA("BaseScript") or c:IsA("ProximityPrompt") or c:IsA("BillboardGui") then
				c:Destroy()
			elseif c:IsA("BasePart") then
				c.Anchored = false
				if c:FindFirstAncestorOfClass("Accessory") then
					c.CanCollide = false
					c.CanQuery = false
					c.CanTouch = false
					c.Massless = true
				end
			end
		end
		m:SetAttribute("IsR15", isR15)
		if uid then m:SetAttribute("FriendUserId", uid) end
	else
		m = tpl:Clone()
		m.Name = "Ally_" .. callsign
		for _, c in ipairs(m:GetDescendants()) do
			if c:IsA("ValueBase") or c:IsA("BaseScript") or c:IsA("ProximityPrompt") or c:IsA("BillboardGui")
				or c:IsA("Decal") or c:IsA("Accessory") or c:IsA("Shirt") or c:IsA("Pants") then
				c:Destroy()
			end
		end
		local oldVis = m:FindFirstChild("AnomalyVisual")
		if oldVis then oldVis:Destroy() end
		local ak = visualFor(kit)
		if ak then
			local vis = Instance.new("Folder")
			vis.Name = "AllyVisual"
			vis.Parent = m
			for _, src in ipairs(ak.Visual:GetChildren()) do
				local limbKey = src.Name:match("^(%a+)_")
				local limb = LIMB[limbKey] and m:FindFirstChild(LIMB[limbKey])
				if limb then
					local p = src:Clone()
					strip(p)
					local c0 = CFrame.new(REST[limbKey]):Inverse() * src.CFrame
					p.CFrame = limb.CFrame * c0
					local w = Instance.new("Weld")
					w.Part0 = limb
					w.Part1 = p
					w.C0 = c0
					w.Parent = p
					p.Parent = vis
				end
			end
		end
		for _, n in ipairs({ "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }) do
			local l = m:FindFirstChild(n)
			if l then l.Transparency = 1 end
		end
	end
	local hum = m:FindFirstChildOfClass("Humanoid")
	hum.MaxHealth = 1e6
	hum.Health = 1e6
	-- (Dec 21 2026) in the ward the cast can be hurt: anomalies hunt them too (EnemyBrain targets
	-- Targetable allies). They're knocked down, never killed - a medic or a survivor gets them up.
	if not IS_LOBBY and not post:GetAttribute("Invulnerable") then
		local hp = role.hp or (role.medic and 220 or 300)
		hum.MaxHealth = hp
		hum.Health = hp
		m:SetAttribute("Targetable", true)
	end
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.BreakJointsOnDeath = false
	hum.WalkSpeed = isR15 and 6.8 or 7
	hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
	if NavHelper then NavHelper.setGroup(m, NavHelper.GROUPS.ALLY) end
	m:SetAttribute("Ally", true)
	m:SetAttribute("Kit", kit)
	m:SetAttribute("Callsign", callsign)
	-- (Dec 21 2026) the riot squad carry their duralumin shields (the same Blender mesh as the anomalies')
	if kit == "Riot" then
		local kitF = ServerStorage:FindFirstChild("KegareCorruption")
		local src = kitF and kitF:FindFirstChild("GR_RiotShield")
		local body = src and src:FindFirstChild("Shield_Body")
		local larm = m:FindFirstChild("LeftLowerArm") or m:FindFirstChild("Left Arm")
		if body and larm then
			local p = body:Clone()
			p.Name = "RiotShield"
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, false, true
			local rel = CFrame.new(body.Position) * body.CFrame.Rotation
			if larm.Name == "LeftLowerArm" then rel = CFrame.new(0, 0.45, 0) * rel end
			p.CFrame = larm.CFrame * rel
			local w = Instance.new("Weld")
			w.Part0, w.Part1, w.C0 = larm, p, rel
			w.Parent = p
			p.Parent = m
		end
	end
	m:SetAttribute("PostName", post.Name)
	if post:GetAttribute("SummonedFriend") then m:SetAttribute("SummonedFriend", true) end -- ;dismiss sends it home
	local arm = isR15 and (m:FindFirstChild("RightHand") or m:FindFirstChild("RightLowerArm")) or m:FindFirstChild("Right Arm")
	-- gun (from the game's loadouts) or the role's melee weapon
	local weaponId = post:GetAttribute("Weapon")
	if weaponId == nil then weaponId = role.weapon end
	if weaponId == "None" or weaponId == "" then weaponId = nil end
	local spec = weaponId and (Registry[weaponId] or ArmyData.GUNS[weaponId])
	if spec and not spec.isWeapon then spec = nil end
	local muzzle, meleeGrip
	if spec and arm then
		local src = WeaponModels:FindFirstChild(spec.modelName or "TLN_M4")
		if src then
			local gun = src:Clone()
			gun.Name = "Gun"
			NpcGun.dress(gun, weaponId, m)
			local handle = gun:FindFirstChild("Handle") or gun:FindFirstChildWhichIsA("BasePart", true)
			for _, d in ipairs(gun:GetDescendants()) do if d:IsA("BasePart") then strip(d) end end
			gun.Parent = m
			local motor = Instance.new("Motor6D")
			motor.Name = "WeaponGrip"
			motor.Part0 = arm
			motor.Part1 = handle
			local gripC0 = CFrame.new(tonumber(spec.gripPosX) or 0, tonumber(spec.gripPosY) or -1, tonumber(spec.gripPosZ) or 0.1)
				* CFrame.Angles(math.rad(tonumber(spec.gripRotX) or -81), math.rad(tonumber(spec.gripRotY) or -4), math.rad(tonumber(spec.gripRotZ) or 0))
			motor.C0 = isR15 and r15Grip(arm, gripC0) or gripC0
			motor.Parent = arm
			muzzle = gun:FindFirstChild("End", true) or handle
		else
			spec = nil
		end
	end
	if not spec and role.melee and arm then
		local templates = ServerStorage:FindFirstChild("ItemTemplates")
		local src = templates and templates:FindFirstChild(role.melee)
		if src then
			local w = src:Clone()
			w.Name = "MeleeWeapon"
			for _, d in ipairs(w:GetDescendants()) do
				if d:IsA("BasePart") then strip(d)
				elseif d:IsA("ProximityPrompt") or d:IsA("ValueBase") or d:IsA("BaseScript") then d:Destroy() end
			end
			local handle = w.PrimaryPart or w:FindFirstChildWhichIsA("BasePart")
			if handle then
				-- weld every part to the handle so one Motor6D carries the whole axe
				local pivot = w:GetPivot()
				for _, d in ipairs(w:GetDescendants()) do
					if d:IsA("BasePart") and d ~= handle then
						local wc = Instance.new("WeldConstraint")
						wc.Part0 = handle
						wc.Part1 = d
						wc.Parent = d
					end
				end
				w.Parent = m
				meleeGrip = Instance.new("Motor6D")
				meleeGrip.Name = "MeleeGrip"
				meleeGrip.Part0 = arm
				meleeGrip.Part1 = handle
				-- carried head-down along the leg; the swing turns it forward (SwingC0)
				local carry = CFrame.new(0, -1, -0.15) * CFrame.Angles(math.rad(-90), 0, 0) * pivot:ToObjectSpace(handle.CFrame)
				local swing = CFrame.new(0, -1, -0.15) * pivot:ToObjectSpace(handle.CFrame)
				if isR15 then carry, swing = r15Grip(arm, carry), r15Grip(arm, swing) end
				meleeGrip.C0 = carry
				meleeGrip:SetAttribute("SwingC0", swing)
				meleeGrip:SetAttribute("CarryC0", carry)
				meleeGrip.Parent = arm
			else
				w:Destroy()
			end
		end
	end
	-- name tag
	local head = m:FindFirstChild("Head")
	local bb = Instance.new("BillboardGui")
	bb.Name = "AllyTag"
	bb.Size = UDim2.fromOffset(170, 32)
	bb.StudsOffset = Vector3.new(0, 2.6, 0)
	bb.MaxDistance = 24
	bb.AlwaysOnTop = false
	bb.Adornee = head
	local t1 = Instance.new("TextLabel")
	t1.BackgroundTransparency = 1
	t1.Size = UDim2.new(1, 0, 0.6, 0)
	t1.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
	t1.TextScaled = true
	t1.TextColor3 = Color3.fromRGB(236, 230, 216)
	t1.TextStrokeTransparency = 0.6
	t1.Text = callsign:upper()
	t1.Parent = bb
	local t2 = Instance.new("TextLabel")
	t2.BackgroundTransparency = 1
	t2.Position = UDim2.fromScale(0, 0.6)
	t2.Size = UDim2.new(1, 0, 0.4, 0)
	t2.Font = Enum.Font.RobotoCondensed
	t2.TextScaled = true
	t2.TextColor3 = Color3.fromRGB(178, 170, 154)
	t2.TextStrokeTransparency = 0.7
	t2.Text = post:GetAttribute("Unit") or role.unit
	t2.Parent = bb
	bb.Parent = head
	local root = m:FindFirstChild("HumanoidRootPart")
	local pr = Instance.new("ProximityPrompt")
	pr.Name = "AllyTalk"
	pr.ActionText = "Talk"
	pr.ObjectText = callsign
	pr.HoldDuration = 0
	pr.MaxActivationDistance = 9
	pr.RequiresLineOfSight = false
	pr.Parent = root
	return m, hum, root, head, muzzle, spec, weaponId, pr, meleeGrip
end

local function play(animator, key, looped)
	local id = LocalAnimations.get(key, animator and animator.Parent)
	if not id then return nil end
	local a = Instance.new("Animation")
	a.AnimationId = id
	local ok, tr = pcall(function() return animator:LoadAnimation(a) end)
	if not ok then return nil end
	tr.Looped = looped
	return tr
end

local function nearbyPlayers(pos, radius)
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if r and (r.Position - pos).Magnitude < radius then table.insert(list, p) end
	end
	return list
end

-- squad radio: recent contacts every armed ally on the net can react to
local contacts = {}
local function radio(pos, from)
	local now = os.clock()
	for k = #contacts, 1, -1 do if now - contacts[k].t > 8 then table.remove(contacts, k) end end
	table.insert(contacts, { pos = pos, t = now, from = from })
end

---------------------------------------------------------------------------
-- The cast (for ally-to-ally behaviour and the talk remote)
---------------------------------------------------------------------------
local cast = {}        -- model -> entry
local followers = {}   -- player -> entry following them (the first of the team)
local TEAM_MAX, teams = 3, {} -- (npc brain) player -> everybody who walks with them
local TEAM_SPOT = { Vector3.new(-4.5, 0, 4), Vector3.new(4.5, 0, 5.5), Vector3.new(0, 0, 9.5) }
local TEAM_YAW = { 50, -50, 180 }
local focusOf = setmetatable({}, { __mode = "k" }) -- ally -> { enemy, until }: the one a survivor pointed at
local function teamOf(p)
	local t = teams[p] or {}
	teams[p] = t
	for i = #t, 1, -1 do if not t[i].m.Parent or t[i].following ~= p then table.remove(t, i) end end
	return t
end
local function joinTeam(p, e)
	e.following, e.stay, e.spot, e.ride, e.slot = p, nil, nil, nil, nil
	local t = teamOf(p)
	local used, there = {}, false
	for _, o in ipairs(t) do if o ~= e then used[o.slot or 1] = true else there = true end end
	for k = 1, TEAM_MAX do if not used[k] then e.slot = k break end end
	e.slot = e.slot or TEAM_MAX
	if not there then t[#t + 1] = e end
	local f = followers[p]
	if not f or not f.m.Parent or f.following ~= p then followers[p] = e end
end
local function leaveTeam(p, e)
	if e.following == p then e.following = nil end
	e.stay, e.spot, e.slot, e.ride, e.retreat = nil, nil, nil, nil, nil
	local t = teamOf(p)
	if followers[p] == e then followers[p] = t[1] end
end
local soldierBrain -- the seats and the knife live there
local function SB()
	if soldierBrain == nil then
		local ms = ServerStorage:FindFirstChild("SoldierBrain")
		local ok, r = false, nil
		if ms then ok, r = pcall(require, ms) end
		soldierBrain = ok and r or false
	end
	return soldierBrain or nil
end

-- what each ally remembers about the survivors they've met on this server
local memory = {}      -- entry -> { [userId] = { seen, helped, saved } }
local function remember(e, p, field)
	memory[e] = memory[e] or {}
	local r = memory[e][p.UserId] or { helped = 0, saved = 0 }
	memory[e][p.UserId] = r
	if field then r[field] += 1 end
	r.seen = os.clock()
	return r
end
local RETURN_LINES = { "Back again, %s?", "%s. Still breathing.", "Good to see you, %s.", "%s - you made it back." }
local SAVED_LINES = { "%s! Try not to make me drag you again.", "There's the one I picked up off the street. Careful, %s.", "%s. You owe me one." }
local function greetLine(e, p, kit)
	local mem = memory[e] and memory[e][p.UserId]
	local line
	if mem and mem.saved > 0 and math.random() < 0.5 then
		line = pick(SAVED_LINES):format(p.DisplayName)
	elseif mem then
		line = pick(RETURN_LINES):format(p.DisplayName)
	else
		line = pick(GREET[kit] or GREET.Soldier)
	end
	remember(e, p)
	return line
end

local function liveEnemy(e)
	if e:GetAttribute("Spar") or e:GetAttribute("Sparring") or e:GetAttribute("PlayDead") then return nil end
	if (e:GetAttribute("ThrallUntil") or 0) > workspace:GetServerTimeNow() then return nil end -- under a HYAKKI command ofuda: on our side
	local h = e:FindFirstChildOfClass("Humanoid")
	return h and h.Health > 0 and h or nil
end

---------------------------------------------------------------------------
-- One ally
---------------------------------------------------------------------------
local function run(post, tpl)
	local kit = post:GetAttribute("Kit") or "Soldier"
	local role = ROLE[kit] or ROLE.Soldier
	local m, hum, root, head, muzzle, spec, weaponId, prompt, meleeGrip = buildAlly(tpl, post, kit, role)
	local callsign = post:GetAttribute("Callsign") or kit
	local armedGun = spec ~= nil
	local armedMelee = meleeGrip ~= nil
	local home = post.CFrame
	local postPos = home.Position
	local homePos = postPos
	local patrolTo = post:GetAttribute("PatrolTo")
	local range = post:GetAttribute("Range")
	if range == nil then range = (IS_LOBBY or not armedGun) and 0 or 85 end
	if not armedGun then range = 0 end
	local roamR = post:GetAttribute("RoamRadius")
	if roamR == nil then roamR = IS_LOBBY and 12 or 20 end
	local leash = post:GetAttribute("Leash")
	if leash == nil then leash = IS_LOBBY and 0 or 45 end
	local combat = not IS_LOBBY
	local hunt = (combat and armedMelee) and 34 or 0           -- melee allies go looking
	local sight = math.max(range * 1.25, hunt * 1.2, (combat and not armedGun) and 40 or 0)
	local lines = LINES[kit] and (IS_LOBBY and LINES[kit].lobby or LINES[kit].ward) or LINES.Soldier.ward
	if post:GetAttribute("Lines") then lines = string.split(post:GetAttribute("Lines"), "|") end

	-- feet on the post: root height above the bottom of the legs/feet (supports both R6 & R15)
	local isR15 = m:GetAttribute("IsR15") == true
	local leg = isR15 and (m:FindFirstChild("LeftFoot") or m:FindFirstChild("RightFoot"))
		or (m:FindFirstChild("Left Leg") or m:FindFirstChild("Right Leg"))
	local hip = leg and (root.Position.Y - (leg.Position.Y - leg.Size.Y / 2)) or (hum.HipHeight + root.Size.Y * 0.5)
	local rootGoal = CFrame.new(postPos + Vector3.new(0, hip, 0)) * home.Rotation
	m:PivotTo(rootGoal * root.CFrame:ToObjectSpace(m:GetPivot()))
	local canFollow = role.service == "follow" and not IS_LOBBY
	local mobile = patrolTo ~= nil or roamR > 0 or leash > 0 or canFollow
	root.Anchored = not mobile
	m.Parent = allies
	m:SetAttribute("AllyState", "guard")

	-- animations (Dec 21 2026): every ally plays the PLAYERS' clips through LocalAnimations, which hands an R15
	-- rig the published R15 retargets (AnimIdsR15: rifle / pistol holds, aim, reload, walk set, sprint, crouch,
	-- salute, melee) and an R6 rig the R6 originals. BuiltinR15Anims = true on a post keeps Roblox's stock R15 set.
	local builtinR15 = isR15 and post:GetAttribute("BuiltinR15Anims") == true
	local slungHere = IS_LOBBY and isR15 and spec ~= nil and post:GetAttribute("GunOut") ~= true and m:FindFirstChild("Gun") ~= nil
	if slungHere then
		local hand, gun = m:FindFirstChild("RightHand"), m.Gun
		local grip = hand and hand:FindFirstChild("WeaponGrip")
		if grip and m:FindFirstChild("LowerTorso") then
			local c = require(RS.HorrorGame.Modules.HolsterKit).new(m, hand, function() end)
			c:add("gun", { model = gun, motor = grip, home = grip.C0, muzzle = muzzle, kind = tostring(spec.idleAnimId or ""):find("Pistol") and "hip" or "back", inHand = false, mark = function() gun.Name = "Slung" gun:SetAttribute("NpcGun", nil) end })
		else slungHere = false end
	end
	local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)
	local idle, aim, shoot, reload, walk, runT, walkB, walkL, walkR, crouchT, equipT
	local walkFL, walkFR, walkBL, walkBR
	local legTracks = {}
	local curLeg, pendLeg = nil, nil   -- the leg clip playing now / a different one waiting to be confirmed
	local A = {}
	if builtinR15 then
		local function playR15(animId, looped, prio)
			local a = Instance.new("Animation")
			a.AnimationId = animId
			local ok, tr = pcall(function() return animator:LoadAnimation(a) end)
			a:Destroy()
			if ok and tr then
				tr.Looped = looped == true
				tr.Priority = prio or Enum.AnimationPriority.Core
				return tr
			end
			return nil
		end
		idle = playR15("rbxassetid://507766388", true, Enum.AnimationPriority.Idle)
		walk = playR15("rbxassetid://507777826", true, Enum.AnimationPriority.Movement)
		runT = playR15("rbxassetid://507767714", true, Enum.AnimationPriority.Movement)
		if walk then table.insert(legTracks, walk) end
		if runT then table.insert(legTracks, runT) end
		-- Roblox's built-in R15 clips: wave / point for talk and salutes, the tool slash and lunge for
		-- strikes (the game's own Player/* and Weapon/* clips are R6 - Rig = "R6" on a post gets all of them)
		A = {
			talk   = playR15("rbxassetid://507770239", false, Enum.AnimationPriority.Action2),
			salute = playR15("rbxassetid://507770453", false, Enum.AnimationPriority.Action2),
			heal   = playR15("rbxassetid://507770239", false, Enum.AnimationPriority.Action2),
			light  = playR15("rbxassetid://522635514", false, Enum.AnimationPriority.Action2),
			heavy  = playR15("rbxassetid://522638767", false, Enum.AnimationPriority.Action2),
			push   = playR15("rbxassetid://522638767", false, Enum.AnimationPriority.Action2),
		}
		-- a gun or the axe in hand: the standard R15 tool hold (arm out front, the weapon pointing ahead)
		-- the whole time, so it's carried ready and aims wherever the ally turns to face
		if spec or meleeGrip then
			local hold = playR15("rbxassetid://507768375", true, Enum.AnimationPriority.Action)
			if hold then hold:Play(0.2) end
		end
	else
		local fam = spec and not slungHere and (tostring(spec.idleAnimId or ""):find("Pistol") and "Weapon/Pistol" or "Weapon/Rifle") or nil
		idle = play(animator, fam and (fam .. " Idle") or "Player/Idle", true)
		aim = fam and play(animator, fam .. " Aim", true)
		shoot = fam and play(animator, fam .. " Shoot", false)
		reload = fam and play(animator, fam .. " Reload", false)
		walk = play(animator, fam and (fam .. " Walk Forward") or "Player/Walk Forward", true)
		runT = play(animator, fam and (fam .. " Sprint") or "Player/Sprint", true)
		walkB = play(animator, fam and (fam .. " Walk Back") or "Player/Walk Back", true)
		walkL = play(animator, fam and (fam .. " Walk Left") or "Player/Walk Left", true)
		walkR = play(animator, fam and (fam .. " Walk Right") or "Player/Walk Right", true)
		crouchT = fam and play(animator, fam .. " Crouch Idle", true)
		equipT = fam and play(animator, fam .. " Equip", false)
		walkFL = not fam and play(animator, "Player/Walk Forward Left", true)
		walkFR = not fam and play(animator, "Player/Walk Forward Right", true)
		walkBL = not fam and play(animator, "Player/Walk Back Left", true)
		walkBR = not fam and play(animator, "Player/Walk Back Right", true)
		for _, tr in ipairs({ walk or false, runT or false, walkB or false, walkL or false, walkR or false,
			walkFL or false, walkFR or false, walkBL or false, walkBR or false }) do
			if tr then table.insert(legTracks, tr) end
		end
		A = {
			talk = play(animator, "Player/Talk Gesture", true),
			salute = play(animator, "Player/Salute", false),
			heal = play(animator, "Player/Healing", false),
			kick = play(animator, "Player/Kick", false),
			parry = play(animator, "Player/Parry", false),
			push = play(animator, "Player/Push", false),
			light = play(animator, "Player/Melee Light A", false),
			lightB = play(animator, "Player/Melee Light B", false),
			stomp = play(animator, "Player/Stomp", false),
			pickup = play(animator, "Player/Pickup", false),
			heavy = play(animator, "Player/Melee Heavy", false),
			jab = play(animator, "Player/Punch Jab", false),
			cross = play(animator, "Player/Punch Cross", false),
			hook = play(animator, "Player/Punch Hook", false),
			roundhouse = play(animator, "Player/Kick Roundhouse", false),
			counter = play(animator, "Player/Parry Counter", false),
			light2A = play(animator, "Player/Melee 2H Light A", false),
			light2B = play(animator, "Player/Melee 2H Light B", false),
			ready2 = play(animator, "Player/Melee 2H Ready", true),
			stance = play(animator, "Player/Fight Stance", true),
		}
	end
	local crouched = false
	local function setCrouch(on)
		if not crouchT or on == crouched then return end
		crouched = on
		if on then crouchT:Play(0.3) else crouchT:Stop(0.3) end
	end
	if idle then idle:Play(0.3) end

	local dmg = spec and (tonumber(spec.damage) or 8) * DAMAGE_SCALE or 0
	local pellets = spec and tonumber(spec.pellets) or 1
	local interval = spec and 1 / math.min(tonumber(spec.fireRate) or 6, 7) or 1
	local mag = spec and tonumber(spec.magazineSize) or 0
	local ammo = mag
	local fireSound = spec and spec.fireSoundId
	local reloadSound = spec and spec.reloadSoundId

	-- callout bubble over the head
	local bubble = Instance.new("BillboardGui")
	bubble.Name = "AllyCallout"
	bubble.Size = UDim2.fromOffset(176, 22)
	bubble.StudsOffset = Vector3.new(0, 4.1, 0)
	bubble.MaxDistance = workspace:FindFirstChild("Lobby") and 28 or 90
	bubble.Enabled = false
	bubble.Adornee = head
	local bl = Instance.new("TextLabel")
	bl.Size = UDim2.fromScale(1, 1)
	bl.BackgroundColor3 = Color3.fromRGB(14, 14, 12)
	bl.BackgroundTransparency = 0.3
	bl.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold)
	bl.TextScaled = true
	bl.TextColor3 = Color3.fromRGB(236, 230, 216)
	bl.Parent = bubble
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 4), UDim.new(0, 4)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
	pad.Parent = bl
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = bl
	bubble.Parent = head
	local calloutToken, lastCallout = 0, 0
	local function callout(text, force)
		local now = os.clock()
		if not force and now - lastCallout < 3 then return end
		lastCallout = now
		calloutToken += 1
		local tok = calloutToken
		bl.Text = text
		bubble.Enabled = true
		task.delay(math.clamp(#text * 0.06, 2.4, 4.5), function() if calloutToken == tok then bubble.Enabled = false end end)
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local gp = RaycastParams.new()
	gp.FilterType = Enum.RaycastFilterType.Exclude

	local function aimPoint(e)
		local p = e:FindFirstChild("Torso") or e:FindFirstChild("UpperTorso") or e:FindFirstChild("HumanoidRootPart")
		return p and p.Position
	end
	local function canSee(e, pos)
		local ex = { allies }
		for _, p in ipairs(Players:GetPlayers()) do if p.Character then table.insert(ex, p.Character) end end
		params.FilterDescendantsInstances = ex
		local from = head.Position
		local hit = workspace:Raycast(from, pos - from, params)
		if (not hit) or hit.Instance:IsDescendantOf(e) then return true, hit end
		-- over cover (sandbags, cars): the head is enough to shoot at
		local hd = e:FindFirstChild("Head")
		if hd then
			local h2 = workspace:Raycast(from, hd.Position - from, params)
			if (not h2) or h2.Instance:IsDescendantOf(e) then return true, h2 end
		end
		return false, hit
	end
	-- ground under a point, skipping invisible blockers (boundary walls)
	local function groundAt(pos)
		local ex = { allies }
		local en = workspace:FindFirstChild("Enemies")
		if en then table.insert(ex, en) end
		for _, p in ipairs(Players:GetPlayers()) do if p.Character then table.insert(ex, p.Character) end end
		for _ = 1, 3 do
			gp.FilterDescendantsInstances = ex
			local hit = workspace:Raycast(pos + Vector3.new(0, 3.2, 0), Vector3.new(0, -17, 0), gp) -- (from inside the room, not from the floor above)
			if not hit then return nil end
			if (hit.Instance.Transparency < 0.9 or hit.Instance.Name == "Collider") then return hit.Position end
			-- floors and stairs of the highway buildings are invisible boxes under the meshes
			local hm = hit.Instance.Name == "Collider" and hit.Instance.Parent
			if hm and hm:GetAttribute("HighwayKit") and hit.Normal.Y > 0.7 and hit.Position.Y < pos.Y + 2.5 then return hit.Position end
			table.insert(ex, hit.Instance)
		end
		return nil
	end
	local function leashed(pos)
		if leash <= 0 then return nil end
		local d = Vector3.new(pos.X - homePos.X, 0, pos.Z - homePos.Z)
		local p = pos
		if d.Magnitude > leash then p = homePos + d.Unit * leash end
		return groundAt(Vector3.new(p.X, math.max(p.Y, homePos.Y), p.Z)) or p
	end
	local function roamPoint()
		for _ = 1, 6 do
			local a = math.random() * math.pi * 2
			local r = 5 + math.random() * math.max(1, roamR - 5)
			local p = groundAt(homePos + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
			if p and math.abs(p.Y - homePos.Y) < 4 then return p end
		end
		return nil
	end

	-- movement: budgeted async PathfindingService (AgentCanJump=true), obstacle-checked direct chase,
	-- smooth repathing without dropping current waypoints, and lateral+jump unstick recovery
	local path = PathfindingService:CreatePath({ AgentRadius = 1.8, AgentHeight = 5.5, AgentCanJump = true, AgentCanClimb = false, WaypointSpacing = 4 })
	local goal, wps, wi, repathAt, stuckAt, lastP, fails, maxLen = nil, nil, 0, 0, os.clock(), root.Position, 0, nil
	local pathPending, pathToken, lastPathGoal = false, 0, nil
	local sidestepPos, sidestepUntil = nil, 0
	hum.UseJumpPower, hum.JumpHeight, hum.AutoJumpEnabled = false, 4.2, false
	local hopAt = 0
	local function hop(to, sure)
		local t = os.clock()
		if t < hopAt or not to then return end
		local d = (to - root.Position) * Vector3.new(1, 0, 1)
		if d.Magnitude < 0.3 then return end
		d = d.Unit * 3.6
		if not sure then
			local q = RaycastParams.new()
			q.FilterType, q.FilterDescendantsInstances, q.RespectCanCollide = Enum.RaycastFilterType.Exclude, { m }, true
			if not workspace:Raycast(root.Position - Vector3.new(0, 2.1, 0), d, q) or workspace:Raycast(root.Position + Vector3.new(0, 1.8, 0), d, q) then return end
		end
		hopAt = t + 1.6
		hum.Jump = true
	end
	local function stop()
		goal, wps, lastPathGoal = nil, nil, nil
		pathToken += 1
		pathPending = false
		sidestepPos, sidestepUntil = nil, 0
		fails = 0
		if mobile then hum:MoveTo(root.Position) end
	end
	local function moveTo(pos, speed, maxPath)
		if not mobile or not pos then return end
		hum.WalkSpeed = speed * Body.legs(m)
		maxLen = maxPath
		if goal and flatDist(goal, pos) < 2.2 then return end
		local hadGoal = goal ~= nil
		goal = pos
		if not hadGoal or not wps or not lastPathGoal or flatDist(lastPathGoal, pos) > 5.0 then
			repathAt = math.min(repathAt, os.clock() + (hadGoal and 0.35 or 0))
		end
	end
	local function stepMove(now, followPlr, rushRoot)
		if not goal then return false end
		local pos = root.Position
		local gDist = flatDist(pos, goal)
		if gDist < 2.6 and math.abs(pos.Y - goal.Y) < 4.5 then stop() return false end

		local isUrgent = (followPlr ~= nil) or (rushRoot ~= nil and rushRoot.Parent ~= nil)

		if now < sidestepUntil and sidestepPos then
			if flatDist(pos, sidestepPos) > 2.2 then
				hum:MoveTo(sidestepPos)
				return true
			end
			sidestepUntil = 0
			sidestepPos = nil
		end

		if now - stuckAt >= 0.9 then
			local moved = flatDist(pos, lastP)
			lastP, stuckAt = pos, now
			if moved < 0.85 and hum.WalkSpeed > 1 then
				fails += 1
				if fails <= 2 then hop(goal) end
				if isUrgent and fails >= 4 and gDist > 75 and NavHelper then
					local anchorPos = (rushRoot and rushRoot.Parent and rushRoot.Position)
						or (followPlr and followPlr.Character and followPlr.Character:FindFirstChild("HumanoidRootPart") and followPlr.Character.HumanoidRootPart.Position)
					if anchorPos then
						local catchPos = NavHelper.snapToGround(anchorPos + Vector3.new(math.random(-6, 6), 2, math.random(-6, 6)), m, 6, 18)
						if catchPos then
							m:PivotTo(CFrame.new(catchPos + Vector3.new(0, hip, 0)) * root.CFrame.Rotation)
							wps, fails, repathAt = nil, 0, 0
							return true
						end
					end
				end
				if not isUrgent and fails >= 5 then
					stop()
					return false
				end
				if NavHelper then
					sidestepPos = NavHelper.pickSidestep(pos, goal, 4.5 + math.min(fails, 3), m)
					sidestepUntil = now + 0.55
					wps = nil
					repathAt = 0
					hum:MoveTo(sidestepPos)
					return true
				else
					wps = nil
					repathAt = 0
				end
			else
				fails = 0
			end
		end

		if gDist <= 14 and NavHelper and NavHelper.hasDirectClearance(pos, goal, 1.8, 2.5, m) then
			wps = nil
			hum:MoveTo(goal)
			return true
		end

		local interval = isUrgent and 0.95 or 2.0
		if now >= repathAt and not pathPending then
			if NavHelper then
				local tok = pathToken + 1
				pathToken = tok
				pathPending = true
				repathAt = now + interval
				local targetSnap = goal
				local capLen = (not isUrgent) and maxLen or nil
				local accepted = NavHelper.computeAsync(pos, targetSnap, {
					agentRadius = 1.8,
					agentHeight = 5.5,
					canJump = true,
					exclude = m,
					allowPartial = true,
					perimeterRadius = 5.0,
				}, function(newWps, usedDest)
					pathPending = false
					if not m.Parent or pathToken ~= tok or not goal then return end
					if newWps and #newWps >= 2 then
						if capLen then
							local len = 0
							for k = 2, #newWps do len += (newWps[k].Position - newWps[k - 1].Position).Magnitude end
							if len > capLen then
								stop()
								return
							end
						end
						wps = newWps
						lastPathGoal = usedDest or targetSnap
						local _, idx = NavHelper.pickForwardWaypoint(newWps, root.Position, 2.0)
						wi = idx
						fails = 0
					else
						fails += 1
						if not isUrgent and fails >= 3 then
							stop()
						else
							repathAt = os.clock() + 0.8
						end
					end
				end)
				if not accepted then
					pathPending = false
					repathAt = now + 0.25
				end
			else
				repathAt = now + interval
				local ok = pcall(function() path:ComputeAsync(pos, goal) end)
				if ok and path.Status == Enum.PathStatus.Success then
					wps = path:GetWaypoints()
					wi = math.min(2, #wps)
				else
					wps = nil
					fails += 1
					if not isUrgent and fails >= 3 then stop() return false end
					hum:MoveTo(goal)
				end
			end
		end

		if wps then
			local w = wps[wi]
			while w and flatDist(pos, w.Position) < 2.6 and math.abs(pos.Y - w.Position.Y) < 4.5 and wi < #wps do
				wi += 1
				w = wps[wi]
			end
			if w then
				if w.Action == Enum.PathWaypointAction.Jump then hop(w.Position, true) end
				hum:MoveTo(w.Position)
				return true
			end
		end
		hum:MoveTo(goal)
		return true
	end

	local function face(pos, alpha)
		local flat = Vector3.new(pos.X, root.Position.Y, pos.Z)
		if (flat - root.Position).Magnitude < 0.5 then return end
		require(game:GetService("ServerStorage").NpcTurn).to(root, flat, alpha)
	end
	local function broadcast(from, to, hitSomething)
		for _, p in ipairs(nearbyPlayers(root.Position, 380)) do
			shotRemote:FireClient(p, from, to, fireSound, hitSomething, m)
		end
	end

	-- perception: a 150-degree sight cone out to `sight`, plus anything within 22 studs
	-- (heard) whatever way the ally faces; needs line of sight to shoot
	local COS_FOV = math.cos(math.rad(75))
	local function perceive()
		local cands, heard = {}, nil
		local lv = root.CFrame.LookVector
		local fwd = Vector3.new(lv.X, 0, lv.Z)
		fwd = fwd.Magnitude > 0.01 and fwd.Unit or Vector3.new(0, 0, -1)
		local en = workspace:FindFirstChild("Enemies")
		for _, e in ipairs(en and en:GetChildren() or {}) do
			if liveEnemy(e) then
				local pos = aimPoint(e)
				if pos then
					local d = (pos - root.Position).Magnitude
					if d < sight then
						local to = Vector3.new(pos.X - root.Position.X, 0, pos.Z - root.Position.Z)
						local inCone = to.Magnitude < 0.1 or fwd:Dot(to.Unit) > COS_FOV
						if inCone or d < 22 then
							-- (Dec 21 2026) threat priority: whatever has a survivor in its hands first, then the
							-- specials, then whatever is on a survivor; never pop a Bloater next to one; a riot
							-- shield facing us waits its turn (we go round it instead)
							local score = d
							local b = EnemyBrain and EnemyBrain.getByModel and EnemyBrain.getByModel(e)
							if b then
								local cfg = b.config or {}
								if b.state == "Grab" then score -= 80 end
								if cfg.Ability == "Shriek" or cfg.Ability == "Spit" then score -= 15 end
								if b.targetRoot and b.root and Players:GetPlayerFromCharacter(b.targetRoot.Parent)
									and (b.targetRoot.Position - b.root.Position).Magnitude < 10 then score -= 12 end
								if cfg.Ability == "Burst" and b.root then
									for _, p in ipairs(nearbyPlayers(b.root.Position, 10)) do score += 200 break end
								end
								if cfg.Shielded and b.root and b.root.CFrame.LookVector:Dot((root.Position - b.root.Position).Unit) > 0.35 then
									score += 25
								end
							end
							local fo = focusOf[m]
							if fo and fo[1] == e and os.clock() < fo[2] then score -= 300 end
							table.insert(cands, { e, d, pos, score })
						end
						if d < 22 and (not heard or d < heard[2]) then heard = { pos, d } end
					end
				end
			end
		end
		table.sort(cands, function(a, b) return (a[4] or a[2]) < (b[4] or b[2]) end)
		for k = 1, math.min(#cands, 3) do
			if canSee(cands[k][1], cands[k][3]) then return cands[k][1], cands[k][3], heard and heard[1] end
		end
		return nil, nil, heard and heard[1]
	end
	-- an anomaly closing on a survivor near our ground
	local function protectPos()
		local en = workspace:FindFirstChild("Enemies")
		if not en then return nil end
		for _, p in ipairs(Players:GetPlayers()) do
			local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			local ph = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			if r and ph and ph.Health > 0 and flatDist(r.Position, homePos) < leash + 15 then
				for _, e in ipairs(en:GetChildren()) do
					local er = e:FindFirstChild("HumanoidRootPart")
					if er and liveEnemy(e) and (er.Position - r.Position).Magnitude < 24 then
						return er.Position
					end
				end
			end
		end
		return nil
	end

	local target, lastKnown, lastSeenAt = nil, nil, 0
	local alertPos, alertUntil, alertKind = nil, 0, nil
	local nextPerceive, nextShot, burstLeft, pauseUntil, hintAt = 0, 0, 0, 0, 0
	local mode, modeUntil = "guard", os.clock() + math.random(6, 14)
	local roamGoal, patrolLeg = nil, false
	local scanYaw, nextScan = 0, 0
	local lingerBase = home.Rotation
	local wasBusy = false
	local fleeUntil = 0
	local flankUntil, calledOut, nextSpecialHint = 0, setmetatable({}, { __mode = "k" }), 0
	local nextMelee, parryReady = 0, 0
	local strikeStep, lastStrike, stanceUntil = 0, 0, 0 -- the string, and the guard after it
	local nextSocial = os.clock() + 8 + math.random() * 20
	local greeted = {}
	local actionUntil = 0          -- a scripted action (salute, patch, swing) owns the body until then

	local entry = {
		m = m, post = post, root = root, kit = kit, role = role, callsign = callsign, unit = post:GetAttribute("Unit") or role.unit,
		busyUntil = 0, faceTo = nil, talkWith = nil, talkUntil = 0, following = nil,
		engaged = false, mode = "guard", li = math.random(1, #lines), cooldowns = {},
	}
	cast[m] = entry
	if armedGun and isR15 and combat then
		local hand, gun = m:FindFirstChild("RightHand"), m:FindFirstChild("Gun")
		local grip = hand and hand:FindFirstChild("WeaponGrip")
		local src = ServerStorage:FindFirstChild("ItemTemplates") and ServerStorage.ItemTemplates:FindFirstChild("CombatKnife")
		local long = not tostring(spec.idleAnimId or ""):find("Pistol")
		if grip and gun and src and m:FindFirstChild("LowerTorso") then
			local Kit = require(RS.HorrorGame.Modules.HolsterKit)
			local c = Kit.new(m, hand, function(key) return play(animator, key, false) end)
			local was = gun:GetAttribute("NpcGun")
			local g = src:Clone()
			g.Name = "Knife"
			for _, d in ipairs(g:GetDescendants()) do
				if d:IsA("BasePart") then d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.Massless, d.CastShadow = false, false, false, false, true, false elseif d:IsA("ProximityPrompt") or d:IsA("BaseScript") or d:IsA("ValueBase") then d:Destroy() end
			end
			local handle = g:FindFirstChild("Handle") or g.PrimaryPart
			local mo = Instance.new("Motor6D")
			mo.Name, mo.Part0, mo.Part1 = "WeaponGripC", m.LowerTorso, handle
			g.Parent = m
			mo.Parent = handle
			c:add("gun", { model = gun, motor = grip, home = grip.C0, muzzle = muzzle, kind = long and "back" or "hip", inHand = true, mark = function(on) gun.Name = on and "Gun" or "Slung" gun:SetAttribute("NpcGun", on and was or nil) end })
			if c:add("knife", { model = g, motor = mo, home = Kit.bladeGrip(hand, -60), kind = "belt" }) then entry.carry = c end
		end
	end
	function entry.say(text, force) callout(text, force) end
	function entry.free(now)
		return not entry.engaged and not entry.talkWith and now >= entry.busyUntil and now >= actionUntil
			and (mode == "guard" or mode == "linger") and m.Parent ~= nil
	end
	function entry.gesture(name, secs)
		local tr = A[name]
		if not tr then return end
		tr:Play(0.2)
		if secs then task.delay(secs, function() if tr.IsPlaying then tr:Stop(0.3) end end) end
	end
	function entry.hold(secs, faceTo)
		entry.busyUntil = math.max(entry.busyUntil, os.clock() + secs)
		entry.faceTo = faceTo
		if goal then stop() end
	end
	function entry.nextLine()
		entry.li = entry.li % #lines + 1
		return lines[entry.li]
	end
	-- go and check a spot (a survivor's POINT shout): the same as answering a radio contact
	function entry.alert(pos, secs)
		alertPos, alertUntil, alertKind = pos, os.clock() + (secs or 8), "radio"
	end
	-- (Dec 21 2026) knocked down / revived (ward only): a downed ally drops, can't fight, and gets back up
	-- when a medic reaches them (2.5 s), a survivor holds E on them, or after 45 s on their own
	entry.downed = false
	local downPrompt
	function entry.revive(frac, by)
		if not entry.downed then return end
		entry.downed = false
		entry.reviveProgress = 0
		m:SetAttribute("Downed", nil)
		hum.Health = math.max(hum.MaxHealth * (frac or 0.5), 2)
		if downPrompt then downPrompt.Enabled = false end
		if A.downed and A.downed.IsPlaying then A.downed:Stop(0.3) end
		for _, o in pairs(cast) do if o.reviveTarget == m then o.reviveTarget = nil end end
		callout(by and ("Thanks, " .. by .. ". Back in it.") or pick({ "I'm up. I'm up.", "...Still here.", "Back on my feet." }), true)
	end
	if not IS_LOBBY and m:GetAttribute("Targetable") then
		downPrompt = Instance.new("ProximityPrompt")
		downPrompt.Name = "AllyRevive"
		downPrompt.ActionText = "Revive"
		downPrompt.ObjectText = callsign
		downPrompt.HoldDuration = 2.2
		downPrompt.MaxActivationDistance = 8
		downPrompt.RequiresLineOfSight = false
		downPrompt.Enabled = false
		downPrompt.Parent = root
		downPrompt.Triggered:Connect(function(p)
			if entry.downed then entry.revive(0.5, p.DisplayName) end
		end)
		hum.HealthChanged:Connect(function(h)
			if entry.downed or not m.Parent then return end
			if h <= 1 then
				entry.downed = true
				entry.downedUntil = os.clock() + 45
				entry.reviveProgress = 0
				m:SetAttribute("Downed", true)
				hum.Health = 1
				downPrompt.Enabled = true
				callout(pick({ "I'm hit - I'm down!", "Man down! Help!", "Can't... get up..." }), true)
				if gameHint then
					for _, p in ipairs(nearbyPlayers(root.Position, 70)) do
						gameHint:FireClient(p, ("%s is down! Hold E on them to revive."):format(callsign), "warn")
					end
				end
				-- the nearest free medic comes running
				local best, bd = nil, 70
				for om, o in pairs(cast) do
					if om ~= m and om.Parent and o.role.medic and not o.downed and not o.reviveTarget then
						local d = flatDist(o.root.Position, root.Position)
						if d < bd then best, bd = o, d end
					end
				end
				if best then
					best.reviveTarget = m
					best.say(pick({ "Hold on, I'm coming!", "Medic moving!", "Stay with me!" }), true)
				end
			end
		end)
	end

	local function setState(st)
		entry.mode = st
		if m:GetAttribute("AllyState") ~= st then m:SetAttribute("AllyState", st) end
	end

	-- follow (ward): the post moves with the survivor
	local function followRoot()
		local p = entry.following
		local r = p and p.Parent and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		local h = r and p.Character:FindFirstChildOfClass("Humanoid")
		if not r or not h or h.Health <= 0 or flatDist(r.Position, root.Position) > 160 then
			if p then
				leaveTeam(p, entry)
				callout("Lost you - heading back to my post.", true)
			end
			return nil
		end
		return r
	end

	local function routine(now)
		local fr = entry.following and followRoot()
		if fr then
			local mv = fr.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
			if entry.stay then homePos = entry.stay
			else
				if mv.Magnitude > 3 or not entry.spot or flatDist(entry.spot, fr.Position) > 14 or math.abs(entry.spot.Y - fr.Position.Y) > 6 then
					local _, yaw = fr.CFrame:ToOrientation()
					if mv.Magnitude > 3 then yaw = math.atan2(-mv.X, -mv.Z) end
					local want = (CFrame.new(fr.Position) * CFrame.Angles(0, yaw, 0)):PointToWorldSpace(TEAM_SPOT[entry.slot or 1])
					local g = NavHelper and NavHelper.snapToGround(want + Vector3.new(0, 1, 0), m, 3, 9)
					local flatWay = NavHelper and NavHelper.hasDirectClearance(fr.Position, want, 1, 2, m)
					entry.spot = g and flatWay and math.abs(g.Y - (fr.Position.Y - 2.9)) < 4 and g or fr.Position - Vector3.new(0, 2.5, 0) - fr.CFrame.LookVector * 3
					entry.yaw = yaw + math.rad(TEAM_YAW[entry.slot or 1] or 0)
				end
				homePos = entry.spot
			end
		else
			homePos = postPos
		end
		local atHome = flatDist(root.Position, homePos) < (fr and 3.2 or 3)
		if fr then
			if not atHome then
				local d = flatDist(root.Position, homePos)
				moveTo(homePos, d > 22 and 18 or d > 9 and 14 or 9)
			else
				if goal then stop() end
				if entry.yaw then require(game:GetService("ServerStorage").NpcTurn).look(root, CFrame.Angles(0, entry.yaw, 0).LookVector, 0.12) end
			end
			mode = "guard"
			return
		end
		if mode == "return" then
			if atHome or not mobile then
				stop()
				mode, modeUntil = "guard", now + math.random(10, 22)
				if wasBusy then callout(pick(BACK_LINES)) wasBusy = false end
			else
				moveTo(homePos, 7)
			end
		elseif mode == "guard" then
			if not atHome and mobile then mode = "return" return end
			if now >= nextScan then nextScan, scanYaw = now + 3 + math.random() * 3, math.random(-45, 45) end
			require(game:GetService("ServerStorage").NpcTurn).look(root, (home.Rotation * CFrame.Angles(0, math.rad(scanYaw), 0)).LookVector, 0.12)
			if now >= modeUntil and mobile and (roamR > 0 or patrolTo) then
				local p
				if patrolTo then
					patrolLeg = not patrolLeg
					p = patrolLeg and patrolTo or homePos
				else
					p = roamPoint()
				end
				if p and flatDist(p, root.Position) > 3 then
					roamGoal, mode = p, "roam"
					moveTo(p, 7, if patrolTo then nil else roamR * 2 + 6)
				else
					modeUntil = now + 5
				end
			end
		elseif mode == "roam" then
			if not goal or (roamGoal and flatDist(root.Position, roamGoal) < 3) then
				stop()
				local lv = root.CFrame.LookVector
				lingerBase = CFrame.lookAt(Vector3.zero, Vector3.new(lv.X, 0, lv.Z)).Rotation
				mode, modeUntil = "linger", now + 4 + math.random() * 5
			end
		elseif mode == "linger" then
			if flatDist(root.Position, homePos) > roamR + 10 then mode = "return" return end
			if now >= nextScan then nextScan, scanYaw = now + 2 + math.random() * 2, math.random(-70, 70) end
			require(game:GetService("ServerStorage").NpcTurn).look(root, (lingerBase * CFrame.Angles(0, math.rad(scanYaw), 0)).LookVector, 0.12)
			if now >= modeUntil then
				if roamR > 0 and not patrolTo and math.random() < 0.4 then
					local p = roamPoint()
					if p then roamGoal, mode = p, "roam" moveTo(p, 7, roamR * 2 + 6) return end
				end
				mode = "return"
			end
		end
	end

	-- ally-to-ally moments and greeting survivors (idle only)
	local function social(now)
		if now < nextSocial or not entry.free(now) then return end
		nextSocial = now + 18 + math.random() * 30
		-- greet a survivor who has walked up
		for _, p in ipairs(nearbyPlayers(root.Position, 10)) do
			if not greeted[p] or now - greeted[p] > 120 then
				greeted[p] = now
				local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				entry.hold(2.5, r)
				callout(greetLine(entry, p, kit), true)
				return
			end
		end
		-- the worker scavenges between conversations (the player's pickup)
		if kit == "Worker" and A.pickup and math.random() < 0.35 then
			entry.hold(2.6)
			entry.gesture("pickup")
			task.delay(1.2, function() callout(pick({ "Still usable...", "Scrap. Good scrap.", "Someone dropped this." })) end)
			return
		end
		-- a partner nearby
		local best, bestD = nil, 15
		for om, o in pairs(cast) do
			if om ~= m and om.Parent and o.free(now) then
				local d = flatDist(o.root.Position, root.Position)
				if d < bestD then best, bestD = o, d end
			end
		end
		if not best then return end
		if role.officer and SALUTES_OFFICER[best.kit] then
			best.hold(3.2, root)
			entry.hold(3.2, best.root)
			task.delay(0.35, function()
				best.gesture("salute")
				best.say("Captain!", true)
			end)
			task.delay(1.6, function() callout("As you were.", true) end)
		elseif role.medic and best.kit ~= kit and not best.role.medic and (best.role.weapon or best.role.melee) then
			-- walk over and patch them up
			best.hold(9, root)
			entry.hold(9, best.root)
			actionUntil = now + 9
			local tgt = best.root.Position + (root.Position - best.root.Position).Unit * 3
			local startPos = root.Position
			task.spawn(function()
				if mobile then
					hum.WalkSpeed = 8
					hum:MoveTo(Vector3.new(tgt.X, startPos.Y, tgt.Z))
					local t0 = os.clock()
					while os.clock() - t0 < 4 and flatDist(root.Position, tgt) > 2 do task.wait(0.1) end
				end
				callout("Hold still.", true)
				entry.gesture("heal", 3)
				task.wait(2.6)
				best.say(pick({ "Thanks, doc.", "Arigatou.", "Good as new." }), true)
			end)
		else
			best.hold(8, root)
			entry.hold(8, best.root)
			local pair = pick(CHATTER)
			entry.gesture("talk", 2.6)
			callout(pair[1], true)
			task.delay(2.8, function()
				best.gesture("talk", 2.6)
				best.say(pair[2], true)
			end)
		end
	end

	-- close quarters (ward): parry an attack, kick a staggered one down, shove / strike / swing
	local function brainOf(e) return EnemyBrain and EnemyBrain.getByModel and EnemyBrain.getByModel(e) end
	local fakeKicker = { Character = m }
	-- live anomalies on their feet within r studs
	local function crowd(r)
		local list = {}
		local en = workspace:FindFirstChild("Enemies")
		for _, e in ipairs(en and en:GetChildren() or {}) do
			local er = e:FindFirstChild("HumanoidRootPart")
			local st = e:GetAttribute("AIState")
			if er and liveEnemy(e) and st ~= "Ragdoll" and st ~= "Held" and st ~= "Dead"
				and math.abs(er.Position.Y - root.Position.Y) < 4 and flatDist(er.Position, root.Position) < r then
				table.insert(list, e)
			end
		end
		return list
	end
	-- the guard after a blow (players hold it too): fists up, or the axe at the ready
	local function holdStance(now)
		stanceUntil = now + 2.4
		local tr = armedMelee and A.ready2 or (not armedGun and A.stance) or nil
		if tr and not tr.IsPlaying then tr:Play(0.2) end
		if armedMelee and meleeGrip then meleeGrip.C0 = meleeGrip:GetAttribute("SwingC0") end
	end
	-- roundhouse: the string's kick finisher, floors up to three in the arc
	local function roundhouse(near, now)
		A.roundhouse:Play(0.05)
		task.delay(0.30, function()
			for k, e in ipairs(near) do
				if k > 3 then break end
				local h2 = liveEnemy(e)
				local r2 = e:FindFirstChild("HumanoidRootPart")
				if h2 and r2 and flatDist(r2.Position, root.Position) < 7.5 then
					local b2 = brainOf(e)
					if b2 and b2.config and b2.config.CanBeKicked ~= false then
						pcall(function() b2:knockDown(fakeKicker, 12, 26) end)
					else
						h2:TakeDamage(18 * DAMAGE_SCALE)
					end
				end
			end
		end)
		callout(pick({ "Get back!", "Clear!", "Off me!", "Back off!" }))
		nextMelee, actionUntil = now + 1.4, now + 0.8
	end
	local function closeQuarters(now)
		if not combat or now < nextMelee or now < actionUntil then return false end
		local en = workspace:FindFirstChild("Enemies")
		if not en then return false end
		local reach = armedMelee and 7 or 5.5
		local best, bestD = nil, reach
		for _, e in ipairs(en:GetChildren()) do
			local er = e:FindFirstChild("HumanoidRootPart")
			if er and liveEnemy(e) and math.abs(er.Position.Y - root.Position.Y) < 4 then
				local d = flatDist(er.Position, root.Position)
				if d < bestD then best, bestD = e, d end
			end
		end
		if not best then return false end
		local er = best.HumanoidRootPart
		local st = best:GetAttribute("AIState")
		if st == "GettingUp" or st == "Dead" or st == "Held" then return false end
		if st == "Ragdoll" then
			-- finish it on the ground (the player's stomp)
			if not (armedGun or armedMelee) or not A.stomp then return false end
			local eh0 = best:FindFirstChildOfClass("Humanoid")
			face(er.Position, 1)
			if goal then stop() end
			A.stomp:Play(0.05)
			task.delay(0.32, function() if eh0 and eh0.Parent and eh0.Health > 0 then eh0:TakeDamage(28 * DAMAGE_SCALE) end end)
			if math.random() < 0.4 then callout(pick({ "Stay down!", "Down you go.", "Not getting up." })) end
			nextMelee, actionUntil = now + 1.1, now + 0.8
			return true
		end
		if armedGun and ammo > 0 and not entry.reloadAt and not entry.knifeUntil and bestD > 4.2 and st ~= "Attack" and st ~= "Stagger" then return false end
		local brain = brainOf(best)
		local eh = best:FindFirstChildOfClass("Humanoid")
		face(er.Position, 1)
		if goal then stop() end
		if not armedGun and not armedMelee then
			-- civilians shove and run
			if A.push then A.push:Play(0.05) end
			task.delay(0.2, function() if brain and best.Parent then pcall(function() brain:enterStagger() end) end end)
			callout(pick(FLEE_LINES), true)
			fleeUntil = now + 4
			nextMelee = now + 2.2
			actionUntil = now + 0.5
			return true
		end
		if st == "Attack" and now >= parryReady then
			parryReady = now + 4
			if A.parry then A.parry:Play(0.05) end
			callout(pick(MELEE_LINES), true)
			task.delay(0.12, function()
				if brain and best.Parent then pcall(function() brain:enterStagger() end) end
			end)
			if A.counter then
				-- the riposte straight out of the parry (Parry Counter), as a player's [F] -> attack
				task.delay(0.45, function()
					if not m.Parent or not (eh and eh.Parent and eh.Health > 0) then return end
					if A.parry and A.parry.IsPlaying then A.parry:Stop(0.05) end
					A.counter:Play(0.05)
					task.delay(0.2, function()
						if not (er.Parent and eh.Health > 0) or flatDist(er.Position, root.Position) > 7 then return end
						if brain and brain.config and brain.config.CanBeKicked ~= false then
							pcall(function() brain:knockDown(fakeKicker, 26 * DAMAGE_SCALE, 22) end)
						else
							eh:TakeDamage(26 * DAMAGE_SCALE)
						end
					end)
				end)
				holdStance(now)
				nextMelee, actionUntil = now + 1.3, now + 1.1
			else
				nextMelee, actionUntil = now + 0.6, now + 0.55
			end
			return true
		end
		if st == "Stagger" and brain then
			if armedMelee and A.heavy then
				A.heavy:Play(0.05)
				holdStance(now)
				task.delay(0.42, function()
					if eh and eh.Parent then eh:TakeDamage(34 * DAMAGE_SCALE * 1.4) end
				end)
				nextMelee, actionUntil = now + 1.3, now + 0.95
			elseif A.roundhouse and #crowd(6.5) >= 2 then
				-- more than one on us: the roundhouse sweeps them all down
				roundhouse(crowd(6.5), now)
			else
				if A.kick then A.kick:Play(0.05) end
				task.delay(0.22, function()
					if best.Parent then pcall(function() brain:knockDown(fakeKicker, 10, 22) end) end
				end)
				nextMelee, actionUntil = now + 1.2, now + 0.7
			end
			return true
		end
		if entry.carry and not entry.knifeUntil then
			-- a kick for room, then the rifle goes over the shoulder and the knife comes out
			if A.kick and now > (entry.kickAt or 0) then
				entry.kickAt = now + 3
				A.kick:Play(0.05)
				task.delay(0.22, function() if best.Parent and brain and brain.config and brain.config.CanBeKicked ~= false then pcall(function() brain:knockDown(fakeKicker, 10, 22) end) elseif eh and eh.Parent then eh:TakeDamage(10 * DAMAGE_SCALE) end end)
			end
			if aim and aim.IsPlaying then aim:Stop(0.1) end
			if idle and idle.IsPlaying then idle:Stop(0.1) end
			if reload and reload.IsPlaying then reload:Stop(0.1) end
			entry.reloadAt = nil
			local wait = A.kick and A.kick.IsPlaying and 0.45 or 0
			entry.knifeUntil = now + 3
			task.delay(wait, function() if m.Parent and entry.knifeUntil and not entry.downed then entry.carry:to("knife", 1.7) end end)
			if math.random() < 0.6 then callout(pick(MELEE_LINES)) end
			nextMelee, actionUntil = now + wait + 0.55, now + wait + 0.3
			return true
		elseif entry.carry then
			strikeStep = (now - lastStrike < 2.2) and strikeStep + 1 or 1
			lastStrike = now
			entry.knifeUntil = now + 1.7
			local tr = strikeStep % 2 == 1 and A.light or A.lightB or A.light
			if tr then tr:Play(0.05) end
			task.delay(0.2, function()
				if eh and eh.Parent and eh.Health > 0 and flatDist(er.Position, root.Position) < 7.5 then
					eh:TakeDamage(22 * DAMAGE_SCALE)
					if brain and math.random() < 0.4 then pcall(function() brain:enterStagger() end) end
				end
			end)
			if math.random() < 0.35 then callout(pick(MELEE_LINES)) end
			nextMelee, actionUntil = now + 0.72, now + 0.5
			return true
		end
		-- plain strikes: the same strings as a player's. The axe: two-handed
		-- light, light, then the overhead heavy; a gun ally: jab, cross, hook
		-- (the gun stays in the hand), or the roundhouse once two are on it
		strikeStep = (now - lastStrike < 2.0) and strikeStep + 1 or 1
		lastStrike = now
		if armedMelee and A.heavy then
			holdStance(now)
			if strikeStep >= 3 then
				strikeStep = 0
				A.heavy:Play(0.05)
				task.delay(0.45, function()
					if eh and eh.Parent and eh.Health > 0 then
						eh:TakeDamage(34 * DAMAGE_SCALE)
						if brain and math.random() < 0.85 then pcall(function() brain:enterStagger() end) end
					end
				end)
				nextMelee, actionUntil = now + 1.4, now + 0.95
			else
				local lt = (strikeStep == 1 and A.light2A or A.light2B) or A.light
				if lt then lt:Play(0.05) end
				task.delay(0.18, function()
					if eh and eh.Parent and eh.Health > 0 then
						eh:TakeDamage(16 * DAMAGE_SCALE)
						if brain and math.random() < 0.35 then pcall(function() brain:enterStagger() end) end
					end
				end)
				nextMelee, actionUntil = now + 0.8, now + 0.5
			end
		else
			local near = crowd(6.5)
			if strikeStep >= 3 and #near >= 2 and A.roundhouse then
				strikeStep = 0
				roundhouse(near, now)
			else
				local seq = { { A.jab, 0.12, 8, 0.1 }, { A.cross, 0.15, 12, 0.3 }, { A.hook, 0.16, 14, 0.45 } }
				local s = seq[((strikeStep - 1) % 3) + 1]
				local tr = s[1] or A.light
				if tr then tr:Play(0.05) end
				task.delay(s[2], function()
					if eh and eh.Parent and eh.Health > 0 then
						eh:TakeDamage(s[3] * DAMAGE_SCALE)
						if brain and math.random() < s[4] then pcall(function() brain:enterStagger() end) end
					end
				end)
				nextMelee, actionUntil = now + 0.7, now + 0.45
			end
		end
		if math.random() < 0.35 then callout(pick(MELEE_LINES)) end
		return true
	end

	-- talking: stand still and face whoever is talking to us
	local function talking(now)
		local p = entry.talkWith
		if not p then return false end
		local r = p.Parent and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if not r or now > entry.talkUntil or flatDist(r.Position, root.Position) > 16 then
			entry.talkWith = nil
			if A.talk and A.talk.IsPlaying then A.talk:Stop(0.3) end
			if p.Parent then talkRemote:FireClient(p, "close", { ally = m }) end
			return false
		end
		if goal then stop() end
		face(r.Position, 0.25)
		return true
	end

	while m.Parent and post.Parent and root.Parent do
		local now = os.clock()
		if entry.downed then
			if goal then stop() end
			if aim and aim.IsPlaying then aim:Stop(0.2) end
			target, lastKnown = nil, nil
			entry.engaged = false
			setState("downed")
			if not A.downed then A.downed = play(animator, "Player/Downed", true) end
			if A.downed and not A.downed.IsPlaying then A.downed:Play(0.3) end
			for om, o in pairs(cast) do
				if om ~= m and om.Parent and o.role.medic and not o.downed and flatDist(o.root.Position, root.Position) < 6 then
					entry.reviveProgress = (entry.reviveProgress or 0) + 0.1
					break
				end
			end
			if (entry.reviveProgress or 0) >= 2.5 then
				entry.revive(0.6, "doc")
			elseif now >= (entry.downedUntil or 0) then
				entry.revive(0.3)
			end
			task.wait(0.1)
			continue
		end
		if entry.knifeUntil and now > entry.knifeUntil then
			entry.knifeUntil = nil
			entry.handsUntil = now + entry.carry:to("gun", 1.3, function() if idle then idle:Play(0.15) end end)
		end
		if entry.reloadAt and now >= entry.reloadAt then ammo, entry.reloadAt, entry.dryAt = mag, nil, nil end
		if hum.SeatPart or entry.ride then
			local p, v = entry.following, entry.ride
			local ph = p and p.Parent and p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			local ps = ph and ph.SeatPart
			local inside = v and ps and ps:IsDescendantOf(v)
			if inside then entry.rode = true end
			local over = not v or not v.Parent or (v:GetAttribute("HP") or 1) <= 0 or not p or (entry.rode and not inside) or now > (entry.rideUntil or 0) and not inside
			if hum.SeatPart then
				if over then
					local seat = hum.SeatPart
					SB().unseat(m, hum, seat.Position + seat.CFrame.RightVector * (((entry.slot or 1) % 2 == 0) and 8 or -8))
					entry.ride, entry.rode, entry.rideSeat = nil, nil, nil
				else
					setState("ride")
					target = nil
					entry.engaged = false
					for _, tr in ipairs(legTracks) do if tr.IsPlaying then tr:Stop(0.2) end end
					task.wait(0.15)
					continue
				end
			elseif over then entry.ride, entry.rode = nil, nil
			else
				local seat = entry.rideSeat and v:FindFirstChild("Seats") and v.Seats:FindFirstChild(entry.rideSeat)
				if seat and seat.Occupant then entry.rideSeat, seat = nil, nil end
				seat = seat or SB().freeSeats(v)[1]
				if not seat then
					entry.ride = nil
					callout(pick({ "It's full.", "No seat left. I'll run behind." }), true)
				elseif flatDist(root.Position, seat.Position) < 13 and math.abs(root.Position.Y - seat.Position.Y) < 9 then
					stop()
					if aim and aim.IsPlaying then aim:Stop(0.2) end
					NpcGun.aim(m, nil)
					SB().seat(m, hum, seat)
					task.wait(0.15)
					continue
				else moveTo(seat.Position, 17, 300) end
			end
		elseif entry.following and SB() then
			-- they drive off with somebody at the wheel: whoever walks with them gets in too
			local p = entry.following
			local ph = p.Parent and p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			local ps = ph and ph.SeatPart
			if ps and not entry.stay and now > (entry.rideAsk or 0) then
				entry.rideAsk = now + 2
				local v = ps:FindFirstAncestorWhichIsA("Model")
				while v and v.Parent ~= workspace:FindFirstChild("Vehicles") and v.Parent ~= workspace do v = v.Parent end
				if v and v:IsA("Model") and #SB().freeSeats(v) > 0 then entry.ride, entry.rideUntil = v, now + 25 end
			end
		end
		-- perception (every 0.3 s)
		if sight > 0 and combat and now >= nextPerceive and not entry.rush then -- (a Director run ignores contacts)
			nextPerceive = now + 0.3
			local seen, pos, heard = perceive()
			if seen then
				if not target then
					if armedGun or armedMelee then
						if equipT then equipT:Play(0.1) end
						callout(pick(CONTACT_LINES), true)
						radio(pos, m)
						if gameHint and now > hintAt then
							hintAt = now + 30
							for _, p in ipairs(nearbyPlayers(root.Position, 45)) do
								gameHint:FireClient(p, ("%s: \"Contact %s!\""):format(callsign, compass(root.Position, pos)), "info")
							end
						end
					else
						callout(pick(FLEE_LINES), true)
					end
				end
				target = seen
				lastKnown, lastSeenAt = pos, now
				-- name the dangerous ones once, so the survivors know what's coming
				if not calledOut[seen] and (armedGun or armedMelee) then
					calledOut[seen] = true
					local b = EnemyBrain and EnemyBrain.getByModel and EnemyBrain.getByModel(seen)
					local SPECIAL = {
						Screamer = "Screamer! Drop her before she calls them!", Hanayome = "The bride! Kill her before she screams!",
						Spitter = "Gaki - watch the spit!", Bloater = "Bloater! Don't pop it up close!",
						Riot = "Riot shield - get around it!", Tank = "Brute! Keep your distance!",
						Smokeeater = "Firefighter - fire won't stop that one!", Crawler = "Crawler, low! Watch your feet!",
						Enforcer = "Fast one coming!", Drowned = "Drowned! Don't let it grab you!",
					}
					local line = b and SPECIAL[b.enemyType]
					if line then
						callout(line, true)
						if gameHint and now >= nextSpecialHint then
							nextSpecialHint = now + 20
							for _, p in ipairs(nearbyPlayers(root.Position, 60)) do
								gameHint:FireClient(p, ("%s: \"%s\""):format(callsign, line), "warn")
							end
						end
					end
				end
			elseif not target then
				if heard then
					if not alertPos or now > alertUntil then callout(pick(CHECK_LINES)) end
					alertPos, alertUntil, alertKind = heard, now + 8, "heard"
				elseif leash > 0 and (armedGun or armedMelee) and (not alertPos or now > alertUntil) then
					for _, c in ipairs(contacts) do
						if c.from ~= m and now - c.t < 6 and flatDist(c.pos, root.Position) < 90 and flatDist(c.pos, homePos) < leash + math.max(range, 30) * 0.8 then
							callout(pick(SUPPORT_LINES))
							alertPos, alertUntil, alertKind = c.pos, now + 8, "radio"
							break
						end
					end
					if not alertPos or now > alertUntil then
						local pp = protectPos()
						if pp then alertPos, alertUntil, alertKind = pp, now + 5, "protect" end
					end
				end
			end
		end
		-- target still alive?
		if target and not liveEnemy(target) then
			if armedGun or armedMelee then callout(pick(DOWN_LINES), true) end
			target, lastKnown = nil, nil
		end
		local engaged = false
		local acting = now < actionUntil
		if not acting and closeQuarters(now) then
			engaged, acting = true, true
		end
		if acting then
			engaged = entry.busyUntil < now or engaged
		elseif entry.rush and entry.rush.Parent then
			-- AI Director run (TLN_AllySupport): straight to the survivor, no stopping to fight
			engaged, target = true, nil
			setState("rush")
			if aim and aim.IsPlaying then aim:Stop(0.2) end
			setCrouch(false)
			if flatDist(root.Position, entry.rush.Position) > 5 then moveTo(entry.rush.Position, 16, 400) elseif goal then stop() end
		elseif entry.retreat and entry.following and now < entry.retreat and flatDist(root.Position, homePos) > 5 then
			engaged = false
			setState("fallback")
			setCrouch(false)
			local fr = followRoot()
			if fr then homePos = fr.Position - Vector3.new(0, 2.5, 0) moveTo(homePos, 17, 300) end
		elseif target and not armedGun and not armedMelee then
			-- unarmed: run for an armed ally (or away), within the leash
			engaged = true
			setState("flee")
			local tp = aimPoint(target)
			local d = tp and flatDist(tp, root.Position) or math.huge
			if d < 30 or now < fleeUntil then
				local away = tp and (root.Position - tp) * Vector3.new(1, 0, 1) or Vector3.zero
				local dest
				for om, o in pairs(cast) do
					if om ~= m and om.Parent and (o.role.weapon or o.role.melee) and tp and flatDist(o.root.Position, tp) > d then
						if not dest or flatDist(o.root.Position, root.Position) < flatDist(dest, root.Position) then dest = o.root.Position end
					end
				end
				if not dest and away.Magnitude > 0.1 then dest = root.Position + away.Unit * 18 end
				if dest then moveTo(leashed(dest) or dest, 16, (leash > 0 and leash or 40) * 2) end
			elseif now - lastSeenAt > 6 then
				target = nil
			end
		elseif target and armedMelee and not armedGun then
			-- melee allies close in (closeQuarters swings once in reach)
			wasBusy = true
			local pos = aimPoint(target)
			if pos and flatDist(pos, homePos) < hunt + leash and now - lastSeenAt < 5 then
				engaged = true
				setState("engage")
				moveTo(leashed(pos) or pos, 14, (hunt + leash) * 2)
				face(pos, 0.2)
			else
				target = nil
			end
		elseif target then
			wasBusy = true
			local pos = aimPoint(target)
			local d = pos and (pos - root.Position).Magnitude or math.huge
			local visible = pos and d < range and canSee(target, pos)
			if visible then
				engaged = true
				setState("engage")
				lastKnown, lastSeenAt = pos, now
				-- too close: back off while shooting (leash allowing); far and planted: kneel
				local tooClose = (d < 10 or d < 16 and ammo <= 0) and mobile and leash > 0 -- (with an empty gun they give ground first)
				if tooClose then
					local away = (root.Position - pos) * Vector3.new(1, 0, 1)
					if away.Magnitude > 0.1 then moveTo(leashed(root.Position + away.Unit * 8) or root.Position, 9, 24) end
				elseif goal and now >= flankUntil then
					stop()
				end
				setCrouch(not tooClose and d > 30 and now >= flankUntil)
				if aim and not aim.IsPlaying then aim:Play(0.2) end
				face(pos, 0.35)
				NpcGun.aim(m, pos, ammo > 0)
				if entry.knifeUntil or entry.reloadAt or now < (entry.handsUntil or 0) then
					-- hands busy
				elseif ammo <= 0 then
					entry.dryAt = entry.dryAt or now
					-- never with one of them in arm's reach: a few steps back, the knife if it comes to that
					if d < 13 and mobile and now - entry.dryAt < 4 then
						if now - entry.dryAt < 0.15 then callout(pick({ "Empty! Back!", "I'm out - give me room!" }), true) end
						stepMove(now, entry.following, entry.rush)
						task.wait(0.1)
						continue
					end
					local rt = NpcGun.reloadTime(spec)
					NpcGun.reloadClip(reload, rt)
					if math.random() < 0.6 then callout(pick(RELOAD_LINES), true) end
					if reloadSound then
						for _, p in ipairs(nearbyPlayers(root.Position, 120)) do shotRemote:FireClient(p, nil, root.Position, reloadSound, false, m, { reload = rt }) end
					end
					entry.reloadAt = now + rt
				elseif entry.quietUntil and now < entry.quietUntil and d > 13 and not table.find({ "Attack", "Grab", "Chase", "Lunge" }, target:GetAttribute("AIState")) then
					-- told to stay quiet: it has not seen us
				elseif now >= nextShot and now >= pauseUntil then
					if burstLeft <= 0 then burstLeft = (pellets > 1) and 1 or math.random(3, 6) end
					burstLeft -= 1
					ammo -= 1
					nextShot = now + interval
					if burstLeft <= 0 then pauseUntil = now + ((pellets > 1) and 0.9 or (0.45 + math.random() * 0.7)) end
					if shoot then shoot:Play(0.05) end
					local chance = math.clamp(0.82 - d / range * 0.4, 0.35, 0.85) * Body.arms(m)
					local hits = 0
					for _ = 1, pellets do if math.random() < chance then hits += 1 end end
					local th = target:FindFirstChildOfClass("Humanoid")
					-- a riot shield facing us eats the rounds: go round it
					local tb = EnemyBrain and EnemyBrain.getByModel and EnemyBrain.getByModel(target)
					if tb and tb.config and tb.config.Shielded and tb.root
						and tb.root.CFrame.LookVector:Dot((root.Position - tb.root.Position).Unit) > 0.35 then
						hits = 0
						if mobile and leash > 0 and now >= flankUntil then
							flankUntil = now + 2.2
							local to = (root.Position - tb.root.Position) * Vector3.new(1, 0, 1)
							local side = to.Magnitude > 0.1 and Vector3.new(-to.Z, 0, to.X).Unit or Vector3.xAxis
							if math.random() < 0.5 then side = -side end
							local g = tb.root.Position + side * 12 + to.Unit * 4
							moveTo(leashed(g) or g, 12, leash * 2)
							callout(pick({ "Shield! Going around!", "Can't get through - flanking!", "Get round the shield!" }))
						end
					end
					if hits > 0 and th then th:TakeDamage((Body.hit(target, th, Body.somewhere(0.1), dmg * hits * (target.Name:find("^Boss_") and 0.3 or 1)))) end -- the big ones are for the players
					local from = muzzle and muzzle.Position or head.Position
					local to = pos + (hits > 0 and Vector3.zero or Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 4)
					broadcast(from, to, hits > 0)
				end
			elseif lastKnown and now - lastSeenAt < 5 and leash > 0 then
				setState("pursue")
				if aim and aim.IsPlaying then aim:Stop(0.2) end
				moveTo(leashed(lastKnown), 13, leash * 2)
			else
				target = nil
			end
		end
		entry.engaged = engaged and target ~= nil or (acting and combat and entry.busyUntil < now)
		if entry.engaged and entry.talkWith then
			local p = entry.talkWith
			entry.talkWith = nil
			if p.Parent then talkRemote:FireClient(p, "close", { ally = m }) end
		end
		if not engaged then
			if spec then NpcGun.aim(m, nil) end
			if aim and aim.IsPlaying then aim:Stop(0.3) end
			setCrouch(false)
			local rvT = entry.reviveTarget
			local rvR = rvT and rvT.Parent and rvT:GetAttribute("Downed") == true and rvT:FindFirstChild("HumanoidRootPart")
			if rvT and not rvR then entry.reviveTarget = nil end
			if rvR and role.medic then
				-- a medic on the way to a downed ally (the downed ally counts the seconds once we're close)
				setState("revive")
				if flatDist(rvR.Position, root.Position) > 3.5 then
					moveTo(rvR.Position, 14, 300)
				else
					if goal then stop() end
					face(rvR.Position, 0.3)
					if A.heal and not A.heal.IsPlaying then A.heal:Play(0.2) end
				end
			elseif talking(now) then
				setState("talk")
			elseif now < entry.busyUntil then
				if goal and now >= actionUntil then stop() end
				if entry.faceTo and entry.faceTo.Parent then face(entry.faceTo.Position, 0.2) end
			elseif alertPos and now < alertUntil and leash > 0 and (armedGun or armedMelee) then
				wasBusy = true
				setState(alertKind == "heard" and "investigate" or "support")
				local g = leashed(alertPos)
				if g and flatDist(root.Position, g) > 3 then
					moveTo(g, alertKind == "heard" and 9 or 13, leash * 2)
				else
					if goal then stop() end
					face(alertPos, 0.2)
				end
			else
				alertPos = nil
				if spec and ammo < mag * 0.6 and not entry.reloadAt and not entry.knifeUntil and now > (entry.handsUntil or 0) and not target and now - lastSeenAt > 3 and #crowd(25) == 0 then
					local rt = NpcGun.reloadTime(spec)
					NpcGun.reloadClip(reload, rt)
					entry.reloadAt = now + rt
				end
				if mode ~= "guard" and mode ~= "return" and wasBusy then mode = "return" end
				setState(entry.following and "follow" or mode)
				routine(now)
				social(now)
			end
		end
		stepMove(now, entry.following, entry.rush)
		if stanceUntil > 0 and now > stanceUntil then
			-- the guard drops: fists down, the axe back along the leg
			stanceUntil = 0
			if A.ready2 and A.ready2.IsPlaying then A.ready2:Stop(0.3) end
			if A.stance and A.stance.IsPlaying then A.stance:Stop(0.3) end
			if meleeGrip then meleeGrip.C0 = meleeGrip:GetAttribute("CarryC0") end
		end
		-- legs: the clip that matches the way we move relative to the way we face (a gun ally
		-- keeps facing the target while it backs off or sidesteps, so the humanoid mustn't turn it)
		local v = root.AssemblyLinearVelocity
		local spd = Vector3.new(v.X, 0, v.Z).Magnitude
		local aimingGun = engaged and target ~= nil and armedGun
		if hum.AutoRotate == aimingGun then hum.AutoRotate = not aimingGun end
		if (spd > 1.2 and not aimingGun) or hum.SeatPart then require(game:GetService("ServerStorage").NpcTurn).free(root) end
		local legT = nil
		if spd > 1.2 then
			setCrouch(false)
			local lv = root.CFrame:VectorToObjectSpace(v)
			local ax, az = math.abs(lv.X), math.abs(lv.Z)
			if walkFL and ax > az * 0.45 and az > ax * 0.45 and not (spd > 11 and lv.Z < 0) then
				-- diagonal (forward is -Z, right is +X)
				if lv.Z < 0 then legT = lv.X < 0 and walkFL or walkFR else legT = lv.X < 0 and walkBL or walkBR end
			elseif ax > az * 1.2 then
				legT = lv.X > 0 and walkR or walkL
			elseif lv.Z > 0 then
				legT = walkB
			elseif spd > 11 and runT and not aimingGun then
				legT = runT
			else
				legT = walk
			end
			legT = legT or walk
		end
		-- (Dec 14 2026) a different leg clip has to come up on two checks in a row (0.2 s) before
		-- the legs switch, so pathfinding wobble can't flick between walk / diagonal / strafe;
		-- starting and stopping still happen at once. The new loop starts in step with the old
		-- one (LocoBlend), so the switch doesn't scissor the legs.
		if legT and curLeg and curLeg.IsPlaying and legT ~= curLeg and legT ~= pendLeg then
			pendLeg = legT
			legT = curLeg
		else
			pendLeg = nil
		end
		local legPhase = (legT and curLeg and legT ~= curLeg) and LocoBlend.phase(curLeg) or nil
		curLeg = legT
		for _, tr in ipairs(legTracks) do
			if tr ~= legT and tr.IsPlaying then tr:Stop(0.2) end
		end
		if legT then
			if not legT.IsPlaying then LocoBlend.start(legT, legPhase, 0.2) end
			-- (Dec 15 2026) the R6 clips are authored for the player's speeds (walk 13, sprint 19 studs/s,
			-- built in Blender with the planted foot rolling at ground speed), so the same bases keep an
			-- ally's feet from sliding; Roblox's built-in R15 clips keep their old bases
			if builtinR15 then
				legT:AdjustSpeed(legT == runT and math.clamp(spd / 16, 0.7, 1.4) or math.clamp(spd / 9, 0.6, 1.6))
			else
				legT:AdjustSpeed(legT == runT and math.clamp(spd / 19, 0.5, 1.4) or math.clamp(spd / 13, 0.35, 1.6))
			end
		end
		task.wait(0.1)
	end
	cast[m] = nil
end

---------------------------------------------------------------------------
-- Talk: dialogue options and services (Remotes.AllyTalk <-> client AllyDialog)
---------------------------------------------------------------------------
local function fmtTime(s)
	s = math.max(0, math.ceil(s))
	return ("%d:%02d"):format(s // 60, s % 60)
end

local function serviceOption(entry, player)
	local role = entry.role
	local cd = entry.cooldowns[player]
	local left = cd and cd - os.clock() or 0
	local o
	if role.service == "treat" then
		o = { id = "service", label = "Treat my wounds", hint = "Restores your health" }
	elseif role.service == "rounds" then
		o = { id = "service", label = "Spare some rounds?", hint = "A magazine for a gun you carry" }
	elseif role.service == "supplies" then
		o = { id = "service", label = "Anything to spare?", hint = "Herbs, scrap or gunpowder" }
	elseif role.service == "orders" then
		if IS_LOBBY then
			o = { id = "service", label = "Request deployment", hint = "Open the raid brief" }
		else
			o = { id = "service", label = "Orders, Captain?", hint = "What the squad should do next" }
		end
	elseif role.service == "shrine" then
		if not IS_LOBBY then return nil end
		o = { id = "service", label = "Purification", hint = "Ofuda, spells and their upgrades" }
	elseif role.service == "follow" then
		if IS_LOBBY then return nil end
		if entry.following == player then
			o = { id = "service", label = "Hold here", hint = "Go back to your post" }
		else
			o = { id = "service", label = "Follow me", hint = "Walks with you and covers you" }
		end
	end
	if o and left > 0 then
		o.disabled = true
		o.hint = "Ready again in " .. fmtTime(left)
	end
	return o
end

-- "What's around here?": the nearest untouched supplies, the nearest way out and the threat
local EXIT_NAMES = { EvacLZ = "the EVAC LZ on the clinic roof", Convoy = "the convoy at the SDF base camp" }
local function intelLine(entry, player)
	local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not r then return "..." end
	local bits = {}
	local lc = workspace:FindFirstChild("LootContainers")
	local best, bestD
	for _, c in ipairs(lc and lc:GetChildren() or {}) do
		if c:IsA("Model") and not c:GetAttribute("Searched") then
			local d = flatDist(c:GetPivot().Position, r.Position)
			if d > 8 and (not best or d < bestD) then best, bestD = c, d end
		end
	end
	if best then
		table.insert(bits, ("Nobody's touched the supplies about %d metres %s of here."):format(
			math.max(5, math.floor(bestD * 0.28 / 5 + 0.5) * 5), compass(r.Position, best:GetPivot().Position)))
	else
		table.insert(bits, "This block's been picked clean.")
	end
	local ep = workspace:FindFirstChild("ExtractionPoints")
	local out, outD, outPos
	for _, pt in ipairs(ep and ep:GetChildren() or {}) do
		local part = pt:IsA("BasePart") and pt or (pt:IsA("Model") and (pt.PrimaryPart or pt:FindFirstChildWhichIsA("BasePart")))
		if part then
			local d = flatDist(part.Position, r.Position)
			if not out or d < outD then out, outD, outPos = pt, d, part.Position end
		end
	end
	if out then
		local need = out:GetAttribute("RequiresItem")
		local reg = need and Registry[need]
		table.insert(bits, ("Closest way out is %s, %s.%s"):format(EXIT_NAMES[out.Name] or out.Name, compass(r.Position, outPos),
			reg and (" Bring a " .. (reg.name or need) .. ".") or ""))
	end
	if workspace:GetAttribute("HordeActive") == true then
		table.insert(bits, "And there's a horde on the move. Don't stop.")
	elseif (tonumber(workspace:GetAttribute("Threat")) or 0) >= 60 then
		table.insert(bits, "It's getting loud out there. Something's coming.")
	else
		table.insert(bits, "Quiet, for now.")
	end
	return table.concat(bits, " ")
end

local function payload(entry, player, line)
	local opts = { { id = "talk", label = "Talk", hint = "Ask what's on their mind" } }
	local so = serviceOption(entry, player)
	if so then table.insert(opts, so) end
	if not IS_LOBBY then table.insert(opts, { id = "intel", label = "What's around here?", hint = "Supplies, the way out, the threat" }) end
	table.insert(opts, { id = "bye", label = "Leave" })
	return { ally = entry.m, name = entry.callsign, unit = entry.unit, line = line, options = opts }
end

local function carriedAmmoChoice(player)
	if not ServerInventory then return nil end
	local best, bestHeld
	for _, slot in pairs(ServerInventory.GetInventory(player) or {}) do
		local sp = slot and Registry[slot.id]
		if sp and sp.isWeapon and sp.ammoId then
			local held = ServerInventory.GetTotalQuantity(player, sp.ammoId) or 0
			if not best or held < bestHeld then best, bestHeld = sp, held end
		end
	end
	return best
end

local function giveItem(player, id, qty)
	if not ServerInventory then return false end
	local ok = ServerInventory.AddItem(player, id, qty)
	if ok then
		local hooks = ServerStorage:FindFirstChild("GameHooks")
		local ev = hooks and hooks:FindFirstChild("InventoryChanged")
		if ev then ev:Fire(player) end
	end
	return ok
end

local function doService(entry, player)
	local role = entry.role
	local cd = entry.cooldowns[player]
	if cd and cd > os.clock() then return "Not yet. Come back in " .. fmtTime(cd - os.clock()) .. "." end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if role.service == "treat" then
		if not hum or hum.Health >= hum.MaxHealth - 1 then
			return "You're not hurt. Come back when you are."
		end
		entry.gesture("heal", 2.4)
		hum.Health = hum.MaxHealth
		entry.cooldowns[player] = os.clock() + (role.cooldown or 120)
		return pick({ "Hold still... there. Clean and dressed.", "That'll hold. Don't make me do it again.", "Done. Drink some water." })
	elseif role.service == "rounds" then
		local sp = carriedAmmoChoice(player)
		if not sp then return "No gun, no rounds. See the armourer first." end
		local qty = math.clamp(tonumber(sp.magazineSize) or 12, 6, 30)
		if IS_LOBBY then qty = math.max(4, math.floor(qty / 2)) end
		if not giveItem(player, sp.ammoId, qty) then return "Your pockets are full. Make room first." end
		entry.cooldowns[player] = os.clock() + (role.cooldown or 180)
		local reg = Registry[sp.ammoId]
		return ("Here - %d %s. Make them count."):format(qty, reg and reg.name or "rounds")
	elseif role.service == "supplies" then
		local roll = math.random()
		local id, qty = "Scrap", 2
		if roll < 0.35 then id, qty = "GreenHerb", 1 elseif roll < 0.7 then id, qty = "GunPowder", 2 end
		if not giveItem(player, id, qty) then return "You've no room. Come back lighter." end
		entry.cooldowns[player] = os.clock() + (role.cooldown or 240)
		local reg = Registry[id]
		return ("Take this. %d %s. I won't need it."):format(qty, reg and reg.name or id)
	elseif role.service == "orders" then
		if IS_LOBBY then
			return "Pick your ground and your squad. The convoy goes when you're ready.", "hub"
		end
		return pick({
			"Get to the EVAC LZ or the convoy when the relay calls it. Bring everyone you find.",
			"Keep it quiet, keep moving, keep the street at your back.",
			"Find 3rd Platoon. Then get out.",
		})
	elseif role.service == "shrine" then
		return "Come. Bring what you carry, and I will make it clean.", "shrine"
	elseif role.service == "follow" then
		if entry.following == player then
			leaveTeam(player, entry)
			return "Holding here. Shout if you need me."
		end
		if entry.following then leaveTeam(entry.following, entry) end
		if #teamOf(player) >= TEAM_MAX then return "You have enough people. I'll hold here." end
		joinTeam(player, entry)
		return pick({ "On you. Lead the way.", "Moving with you.", "Right behind you." })
	end
	return "..."
end

local lastAsk = {}
talkRemote.OnServerEvent:Connect(function(player, ally, optionId)
	if typeof(ally) ~= "Instance" or type(optionId) ~= "string" then return end
	local entry = cast[ally]
	if not entry then return end
	local now = os.clock()
	if lastAsk[player] and now - lastAsk[player] < 0.25 then return end
	lastAsk[player] = now
	local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not r or flatDist(r.Position, entry.root.Position) > 14 then return end
	if optionId == "bye" then
		if entry.talkWith == player then entry.talkWith = nil end
		entry.say(pick({ "Take care.", "Stay safe.", "Come back alive." }), true)
		talkRemote:FireClient(player, "close", { ally = ally })
		return
	end
	if entry.talkWith ~= player then return end
	entry.talkUntil = now + 20
	if optionId == "talk" then
		entry.gesture("talk", 2.8)
		talkRemote:FireClient(player, "say", payload(entry, player, entry.nextLine()))
	elseif optionId == "intel" and not IS_LOBBY then
		entry.gesture("talk", 2.8)
		talkRemote:FireClient(player, "say", payload(entry, player, intelLine(entry, player)))
	elseif optionId == "service" then
		local line, action = doService(entry, player)
		local p = payload(entry, player, line)
		p.action = action
		talkRemote:FireClient(player, "say", p)
		if action then entry.talkWith = nil end
	end
end)

local function hookPrompt(m)
	local entry = cast[m]
	local root = m:FindFirstChild("HumanoidRootPart")
	local pr = root and root:FindFirstChild("AllyTalk")
	if not entry or not pr then return end
	pr.Triggered:Connect(function(player)
		if entry.engaged then
			entry.say(pick({ "Not now!", "Later - contact!" }), true)
			return
		end
		if entry.talkWith and entry.talkWith ~= player then
			entry.say("One at a time.", true)
			return
		end
		entry.talkWith = player
		entry.talkUntil = os.clock() + 20
		entry.gesture("talk", 2.8)
		talkRemote:FireClient(player, "open", payload(entry, player, entry.nextLine()))
	end)
end

Players.PlayerRemoving:Connect(function(p)
	for _, f in ipairs(table.clone(teamOf(p))) do leaveTeam(p, f) end
	followers[p], teams[p] = nil, nil
	lastAsk[p] = nil
	for _, e in pairs(cast) do
		e.cooldowns[p] = nil
		if e.talkWith == p then e.talkWith = nil end
	end
end)

---------------------------------------------------------------------------
-- Errands (Nov 28 2026): an ally goes to a survivor and does something for them.
--   cover   AI Director     runs in, then follows and fights beside them for SUPPORT_TIME s
--   medic   AI Director     a Medic / Doctor runs in and patches them up (+45% health)
--   treat   own initiative  a free Medic / Doctor sees a hurt survivor nearby (+35% health)
--   rounds  own initiative  a free Police officer sees a survivor short of ammo: a magazine
--   rescue  DownedService   a downed survivor with no player near: run in, kneel, revive
--   _G.TLN_AllySupport(player, kind)        "cover" / "medic" (AIDirector)
--   _G.TLN_AllyCanRescue(char)              is an ally able to get to this downed survivor?
--   _G.TLN_AllyRescue(player)               send one (DownedService, when they go down)
-- An ally on an errand runs straight there (the rush state) and remembers who they helped.
---------------------------------------------------------------------------
local SUPPORT_RANGE, SUPPORT_TIME = 200, 90
local RESCUE_RANGE, RESCUE_TIME = 140, 32
local ERRAND_TIME = 25
local HEAL = { medic = 0.45, treat = 0.35 }
local errands = {} -- entry -> { player, kind, untilT, kneelAt }

local function radioTo(p, e, text)
	if gameHint and p.Parent then
		gameHint:FireClient(p, ("%s (radio): \"%s\""):format(string.upper(e.callsign), text), "info")
	end
end

local function canErrand(e, kind)
	if not e.m.Parent or e.following or e.talkWith or errands[e] then return false end
	if kind == "medic" or kind == "treat" then return e.role.medic == true end
	if kind == "cover" then return e.role.service == "follow" end
	if kind == "rounds" then return e.role.service == "rounds" end
	if kind == "rescue" then return e.role.medic == true or e.role.weapon ~= nil or e.role.melee ~= nil end
	return false
end

-- the nearest ally within range that can run this errand
local function nearestFor(kind, pos, range)
	local best, bestD
	for _, e in pairs(cast) do
		if canErrand(e, kind) then
			local d = flatDist(e.root.Position, pos)
			if d < range and (not best or d < bestD) then best, bestD = e, d end
		end
	end
	return best
end

local function startErrand(e, p, kind, timeout)
	if kind == "cover" then joinTeam(p, e) else e.following = p end
	errands[e] = { player = p, kind = kind, untilT = os.clock() + timeout }
end

local function finishErrand(e, s)
	errands[e] = nil
	e.rush = nil
	local p = s.player
	leaveTeam(p, e)
	if e.m.Parent and s.kind == "cover" then e.say(pick(BACK_LINES), true) end
end

-- in reach: do the job. true = done
local function arrive(e, s, char, hum)
	local p = s.player
	if s.kind == "medic" or s.kind == "treat" then
		if char:GetAttribute("Downed") == true then return true end
		e.gesture("heal", 2.4)
		hum.Health = math.min(hum.MaxHealth, hum.Health + hum.MaxHealth * HEAL[s.kind])
		e.say(pick({ "There - that'll hold. Keep moving.", "Hold still... done.", "Patched. Don't waste it." }), true)
		if s.kind == "treat" then e.cooldowns[p] = os.clock() + (e.role.cooldown or 120) * 0.5 end
		remember(e, p, "helped")
		return true
	elseif s.kind == "rounds" then
		local sp = carriedAmmoChoice(p)
		if sp then
			local qty = math.clamp(tonumber(sp.magazineSize) or 12, 6, 30)
			if giveItem(p, sp.ammoId, qty) then
				local reg = Registry[sp.ammoId]
				e.say(("Catch - %d %s."):format(qty, reg and reg.name or "rounds"), true)
				e.cooldowns[p] = os.clock() + (e.role.cooldown or 180)
				remember(e, p, "helped")
			end
		end
		return true
	elseif s.kind == "rescue" then
		if not s.kneelAt then
			s.kneelAt = os.clock()
			e.hold(4, char:FindFirstChild("HumanoidRootPart"))
			e.gesture("heal", 3.4)
			e.say(pick({ "Stay with me!", "I've got you - hold on!", "Don't you dare die on me." }), true)
			return false
		end
		if os.clock() - s.kneelAt >= 3 then
			local ok, revived = pcall(function()
				return _G.TLN_ReviveByAlly and _G.TLN_ReviveByAlly(p, e.role.medic and 0.6 or 0.35)
			end)
			if ok and revived then
				e.say(pick({ "Up! You're up!", "On your feet, survivor.", "Back in it - move!" }), true)
				remember(e, p, "saved")
			end
			return true
		end
		return false
	end
	return false
end

_G.TLN_AllySupport = function(player, kind)
	if IS_LOBBY or (kind ~= "cover" and kind ~= "medic") then return nil end
	if followers[player] then return nil end -- someone is already with them
	local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not r then return nil end
	local e = nearestFor(kind, r.Position, SUPPORT_RANGE)
	if not e then return nil end
	startErrand(e, player, kind, SUPPORT_TIME)
	e.say(kind == "medic" and "Medic moving - hang on!" or "Moving up - covering you!", true)
	radioTo(player, e, kind == "medic" and "You're hurt - stay put, I'm coming to patch you up." or "I see you're in trouble. On my way.")
	return e.callsign
end

-- who would come for this downed survivor: whoever is already with them, else a medic, else anyone armed
local function rescuer(player, pos)
	for e, s in pairs(errands) do
		if s.player == player and e.m.Parent then return e end
	end
	local f = followers[player]
	if f and f.m.Parent and not errands[f] and (f.role.weapon or f.role.melee or f.role.medic) then return f end
	return nearestFor("treat", pos, RESCUE_RANGE * 0.6) or nearestFor("rescue", pos, RESCUE_RANGE)
end

_G.TLN_AllyCanRescue = function(char)
	if IS_LOBBY then return false end
	local p = Players:GetPlayerFromCharacter(char)
	local r = char and char:FindFirstChild("HumanoidRootPart")
	return p ~= nil and r ~= nil and rescuer(p, r.Position) ~= nil
end

_G.TLN_AllyRescue = function(player)
	if IS_LOBBY then return nil end
	local char = player.Character
	local r = char and char:FindFirstChild("HumanoidRootPart")
	if not r then return nil end
	local e = rescuer(player, r.Position)
	if not e then return nil end
	local s = errands[e]
	if s and s.player == player then
		s.kind, s.untilT, s.kneelAt = "rescue", os.clock() + RESCUE_TIME, nil
	else
		startErrand(e, player, "rescue", RESCUE_TIME)
	end
	e.say(pick({ "Man down! I'm coming!", "Survivor down - moving!", "Hold on, I'm coming to you!" }), true)
	radioTo(player, e, "You're down - stay put, I'm coming to get you up.")
	return e.callsign
end

task.spawn(function()
	while true do
		task.wait(0.5)
		local now = os.clock()
		for e, s in pairs(errands) do
			local ok, err = pcall(function()
				local p = s.player
				local char = p.Parent and p.Character
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				local r = char and char:FindFirstChild("HumanoidRootPart")
				local valid = e.m.Parent ~= nil and hum ~= nil and r ~= nil and hum.Health > 0 and e.following == p
					and now <= s.untilT and p:GetAttribute("InGame") == true
					and (s.kind ~= "rescue" or char:GetAttribute("Downed") == true)
				if not valid then finishErrand(e, s) return end
				local reach = s.kind == "cover" and 18 or 6
				local far = flatDist(e.root.Position, r.Position)
				e.rush = far > reach and r or nil
				if far <= reach and s.kind ~= "cover" and arrive(e, s, char, hum) then finishErrand(e, s) end
			end)
			if not ok then
				warn("[AllyService] errand failed: " .. tostring(err))
				errands[e] = nil
				e.rush = nil
			end
		end
	end
end)

---------------------------------------------------------------------------
-- Living cast (Nov 28 2026): allies notice what survivors do, and say so.
--   * "Behind you!" when an anomaly closes on a survivor's back (and on their screen)
--   * a word for a kill made near them; a warning when someone is badly hurt
--   * a free Medic / Doctor walks over to a hurt survivor; a Police officer brings a
--     magazine to one who is short of ammo (errands above)
--   * horde and extraction calls, and a glance at survivors walking past
---------------------------------------------------------------------------
local NICE_LINES = { "Nice shot!", "Good kill.", "Yoshi - got it!", "That's one.", "Clean." }
local BEHIND_LINES = { "Behind you!", "Six o'clock!", "On your back!", "Turn around!" }
local HURT_LINES = { "You're bleeding bad.", "You need a medic.", "You look rough. Get patched up." }
local HORDE_LINES = { "Horde! Fall back on me!", "Here they come - weapons up!", "Big group inbound!" }
local EXTRACT_LINES = { "Go! We'll hold them off!", "Get to the ride - we've got you!", "Move! Don't look back!" }

local barkAt = {}    -- entry -> next time it may bark
local warnedAt = {}  -- player -> { behind, hurt, ammo, extract } (next allowed times)
local lastKills = {}
local lastHorde = false

local function survivorRoot(p)
	local c = p.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local r = c and c:FindFirstChild("HumanoidRootPart")
	if p:GetAttribute("InGame") ~= true or not h or not r or h.Health <= 0 or c:GetAttribute("Downed") == true then return nil end
	return r, h
end

local function nearestAlly(pos, range, needArmed)
	local best, bestD
	for _, e in pairs(cast) do
		if e.m.Parent and not e.talkWith and (not needArmed or e.role.weapon or e.role.melee) then
			local d = flatDist(e.root.Position, pos)
			if d < range and (not best or d < bestD) then best, bestD = e, d end
		end
	end
	return best
end

local function bark(e, text, now, gap)
	if (barkAt[e] or 0) > now then return false end
	barkAt[e] = now + (gap or 6)
	e.say(text, true)
	return true
end

if not IS_LOBBY then
	task.spawn(function()
		local enemiesF = workspace:WaitForChild("Enemies", 60)
		while true do
			task.wait(0.5)
			local now = os.clock()
			local ok, err = pcall(function()
				local horde = workspace:GetAttribute("HordeActive") == true
				for _, p in ipairs(Players:GetPlayers()) do
					local r, h = survivorRoot(p)
					if r then
						local w = warnedAt[p] or {}
						warnedAt[p] = w
						-- the horde arrives
						if horde and not lastHorde then
							local e = nearestAlly(r.Position, 120, true)
							if e then bark(e, pick(HORDE_LINES), now, 4); radioTo(p, e, "Horde inbound - stay close to us!") end
						end
						-- a kill made near an ally
						local k = tonumber(p:GetAttribute("Kills")) or 0
						if lastKills[p] and k > lastKills[p] and math.random() < 0.6 then
							local e = nearestAlly(r.Position, 40)
							if e then bark(e, pick(NICE_LINES), now, 20) end
						end
						lastKills[p] = k
						-- something closing on their back
						if enemiesF and now > (w.behind or 0) then
							local look = r.CFrame.LookVector * Vector3.new(1, 0, 1)
							for _, m in ipairs(enemiesF:GetChildren()) do
								local er = m:IsA("Model") and m.PrimaryPart
								if er and look.Magnitude > 0.1 and m:GetAttribute("AIState") ~= "Dead" then
									local d = (er.Position - r.Position) * Vector3.new(1, 0, 1)
									local dist = d.Magnitude
									if dist < 13 and dist > 2 and d.Unit:Dot(look.Unit) < -0.35 then
										local e = nearestAlly(r.Position, 45)
										if e then
											w.behind = now + 12
											local line = pick(BEHIND_LINES)
											bark(e, line, now, 3)
											if gameHint then gameHint:FireClient(p, ("%s: \"%s\""):format(e.callsign, line), "info") end
										end
										break
									end
								end
							end
						end
						-- badly hurt: a medic close by walks over, anyone else says so
						local hp = h.Health / math.max(1, h.MaxHealth)
						if hp < 0.55 and now > (w.hurt or 0) then
							local med = nearestFor("treat", r.Position, 45)
							if med and (med.cooldowns[p] or 0) <= now and med.free(now) then
								startErrand(med, p, "treat", ERRAND_TIME)
								med.say(pick({ "You're hurt - come here.", "Hold still, I'm coming.", "Medic! Stay there." }), true)
								w.hurt = now + 45
							elseif hp < 0.35 then
								local e = nearestAlly(r.Position, 25)
								if e then bark(e, pick(HURT_LINES), now, 15); w.hurt = now + 45 end
							end
						end
						-- short of ammo near a police officer: they bring a magazine
						if now > (w.ammo or 0) then
							w.ammo = now + 6
							local cop = nearestFor("rounds", r.Position, 35)
							if cop and (cop.cooldowns[p] or 0) <= now and cop.free(now) then
								local sp = carriedAmmoChoice(p)
								local held = sp and ServerInventory and ServerInventory.GetTotalQuantity(p, sp.ammoId) or math.huge
								if sp and held < (tonumber(sp.magazineSize) or 10) then
									startErrand(cop, p, "rounds", ERRAND_TIME)
									cop.say(pick({ "Running dry? Here.", "Hold on - I've got rounds.", "You're out. Take these." }), true)
									w.ammo = now + 60
								end
							end
						end
						-- calling extraction
						if p:GetAttribute("Extracting") and now > (w.extract or 0) then
							w.extract = now + 60
							local e = nearestAlly(r.Position, 90, true)
							if e then bark(e, pick(EXTRACT_LINES), now, 5) end
						end
						-- a glance at a survivor walking past
						if math.random() < 0.08 then
							local e = nearestAlly(r.Position, 12)
							if e and e.free(now) then e.hold(1.6, r) end
						end
					end
				end
				lastHorde = horde
			end)
			if not ok then warn("[AllyService] living cast: " .. tostring(err)) end
		end
	end)
	Players.PlayerRemoving:Connect(function(p) warnedAt[p] = nil; lastKills[p] = nil end)
end

---------------------------------------------------------------------------
-- The shout wheel (Nov 28 2026): allies answer survivors' shouts (hold V; RosterService calls
-- _G.TLN_AllyHearShout(player, shoutId, aimPoint)).
--   FOLLOW ME  the nearest free soldier / firefighter within FOLLOW_R falls in behind you
--   HOLD UP    whoever is with you goes back to their post
--   HELP!      hurt: the nearest medic comes to you; otherwise a soldier runs in to cover you
--   POINT      your follower, or the nearest armed ally, goes to check the spot you point at
--   SALUTE / WAVE / CHEER / THANKS   allies close by answer in kind (by name, once they know you)
---------------------------------------------------------------------------
local FOLLOW_R, HELP_R, POINT_R, SOCIAL_R = 45, 150, 80, 30
local CHEER_BACK = { "Banzai!", "Hah! Yes!", "That's the spirit!", "Ganbare!" }
local THANKS_BACK = { "Anytime.", "Don't mention it.", "That's what we're here for.", "Just get home alive." }
local SALUTE_BACK = { "Survivor.", "Hai!", "Carry on." }

local function alliesNear(pos, range, filter)
	local list = {}
	for _, e in pairs(cast) do
		if e.m.Parent and not e.talkWith and (not filter or filter(e)) then
			local d = flatDist(e.root.Position, pos)
			if d < range then table.insert(list, { e = e, d = d }) end
		end
	end
	table.sort(list, function(a, b) return a.d < b.d end)
	return list
end
-- free enough to answer a social shout: not fighting, talking or on an errand (roaming / guarding is fine)
local function easy(e)
	return not e.engaged and not errands[e]
end

_G.TLN_AllyHearShout = function(player, id, aim)
	local char = player.Character
	local r = char and char:FindFirstChild("HumanoidRootPart")
	local h = char and char:FindFirstChildOfClass("Humanoid")
	if not r or not h or h.Health <= 0 then return end
	local now = os.clock()
	local inWard = not IS_LOBBY and player:GetAttribute("InGame") == true
	if inWard then -- (orders 2) the new orders, in the words these people know
		if id == "GetOut" then for _, e in ipairs(teamOf(player)) do e.ride, e.rode, e.rideSeat = nil, nil, nil end return end
		if id == "ManGun" or id == "Drive" then
			local s = SB()
			local v = s and (s.carOf(char) or aim and s.carNear(aim, 14) or s.carNear(r.Position, 50))
			local seats = v and v:FindFirstChild("Seats")
			local free
			for _, n in ipairs(id == "Drive" and { "DriveSeat" } or { "Gunner", "Commander" }) do local x = seats and seats:FindFirstChild(n) if x and not x.Occupant and not free then free = n end end
			local who
			for _, e in ipairs(teamOf(player)) do if not who and not e.ride then who = e end end
			if not who then for _, a in ipairs(alliesNear(r.Position, FOLLOW_R, function(e) return canErrand(e, "cover") end)) do if not who then joinTeam(player, a.e) who = a.e end end end
			if not who then return end
			if not free then who.say(v and "Somebody sits there." or "What vehicle?", true) return end
			who.ride, who.rideSeat, who.rideUntil, who.rode, who.stay = v, free, now + 600, nil, nil
			if id == "Drive" then require(game:GetService("ServerStorage"):WaitForChild("VehicleBot")).goal[v] = { follow = player, stop = 24 } end
			who.say(id == "Drive" and "I'll drive." or "I'm on the gun.", true)
			return
		end
		if id == "Smoke" then
			local e = teamOf(player)[1] or (alliesNear(r.Position, FOLLOW_R, function(a) return a.role.weapon ~= nil end)[1] or {}).e
			if not e or not aim or not _G.TLN_ClassUse then return end
			if now < (e.smokeAt or 0) then e.say("No smoke left. Give me a minute.", true) return end
			e.smokeAt = now + 45
			e.say("Smoke out!", true)
			e.gesture("talk", 1)
			task.delay(0.8, function() _G.TLN_ClassUse.smoke(player, aim) end)
			return
		end
		id = ({ Attack = "Point", Suppress = "Point", Grenade = "Point", AntiTank = "Point", Defend = "Hold", Regroup = "FollowMe", Spread = "Hold" })[id] or id
	end
	-- (npc brain) at home and on a post somewhere quiet: whoever is close turns round and answers
	if not inWard and id ~= "Salute" and id ~= "Wave" and id ~= "Cheer" and id ~= "Thanks" then
		local a = alliesNear(r.Position, SOCIAL_R, easy)[1]
		if a then
			a.e.hold(2.5, r)
			a.e.gesture("talk", 2)
			bark(a.e, pick(({
				FollowMe = { "I'm on duty here. Ask me again out there.", "Not today. My post is here." }, Hold = { "I wasn't going anywhere.", "Standing by." },
				Help = { "You're safe here. The medic is inside.", "Easy. Nothing gets through that gate." }, Point = { "I see it.", "What am I looking at?" },
				HoldFire = { "It is quiet. Let's keep it so.", "Nobody is shooting." }, FallBack = { "This is where we fall back to.", "Behind us is only the sea." },
				Ride = { "The trucks are at the gate.", "You go. I hold the wall." },
			})[id] or { "Survivor." }), now, 4)
		end
		return
	end
	if id == "FollowMe" then
		local t = teamOf(player)
		for _, e in ipairs(t) do e.stay, e.spot, e.retreat = nil, nil, nil end
		local n = #t
		for _, a in ipairs(alliesNear(r.Position, FOLLOW_R, function(e) return canErrand(e, "cover") end)) do
			if n >= TEAM_MAX then break end
			n += 1
			joinTeam(player, a.e)
			remember(a.e, player)
			if n == 1 or math.random() < 0.6 then
				local e = a.e
				task.delay((n - 1) * 0.7, function() e.say(pick({ "On you. Lead the way.", "Moving with you.", "Right behind you.", "I have your left.", "I'll watch the back." }), true) end)
			end
		end
		if n == 0 then
			local any = alliesNear(r.Position, FOLLOW_R)[1]
			if any then bark(any.e, pick({ "Can't leave my post.", "Not me - find a soldier.", "I hold here. Sorry." }), now, 4) end
		elseif n == #t and t[1] then t[1].say(pick({ "Right behind you.", "Still on you.", "Lead on." }), true) end
	elseif id == "Hold" then
		-- they stay where you stand, each looks another way, until you say FOLLOW ME again
		for i, e in ipairs(teamOf(player)) do
			if errands[e] then errands[e] = nil e.rush = nil end
			local ang = math.rad((i - 1) * 120 + 30)
			local look = CFrame.Angles(0, select(2, r.CFrame:ToOrientation()) + ang, 0).LookVector
			local want = r.Position + look * 4.5
			local g = NavHelper and NavHelper.hasDirectClearance(r.Position, want, 1, 2, e.m) and NavHelper.snapToGround(want + Vector3.new(0, 1, 0), e.m, 3, 9)
			e.stay, e.yaw, e.ride = g or (r.Position - Vector3.new(0, 2.5, 0) + look * 1.5), math.atan2(-look.X, -look.Z), nil
			if i == 1 then e.say(pick({ "Holding here. Call me when you move.", "We stay. Eyes open.", "Copy. Not one step." }), true) end
		end
	elseif id == "FallBack" then
		local list = table.clone(teamOf(player))
		for _, a in ipairs(alliesNear(r.Position, FOLLOW_R, function(e) return canErrand(e, "cover") and e.engaged end)) do
			if #list >= TEAM_MAX then break end
			joinTeam(player, a.e)
			list[#list + 1] = a.e
		end
		for i, e in ipairs(list) do
			e.stay, e.spot, e.retreat = nil, nil, now + 9
			if i == 1 then e.say(pick({ "Falling back!", "Back! Back to you!", "Moving back - cover!" }), true) end
		end
	elseif id == "HoldFire" then
		local first
		for _, a in ipairs(alliesNear(r.Position, 60, function(e) return e.role.weapon ~= nil end)) do
			first = first or a.e
			if first == a.e then first.lift = first.quietUntil ~= nil and now < first.quietUntil end
			a.e.quietUntil = not first.lift and now + 60 or nil
		end
		if first then first.say(first.lift and "Weapons free." or pick({ "Quiet. Got it.", "Going quiet.", "Not a sound." }), true) end
	elseif id == "Ride" then
		local s = SB()
		local v = s and (aim and s.vehicleNear(aim, 12) or s.vehicleNear(r.Position, 45))
		local t = teamOf(player)
		for _, a in ipairs(alliesNear(r.Position, FOLLOW_R, function(e) return canErrand(e, "cover") end)) do if v and #t < TEAM_MAX then joinTeam(player, a.e) end end
		t = teamOf(player)
		for i, e in ipairs(t) do
			if v and i <= #s.freeSeats(v) then
				e.ride, e.rideUntil, e.rode, e.stay = v, now + 40, nil, nil
				if i == 1 then e.say(pick({ "Getting in.", "On board.", "Move over." }), true) end
			elseif i == 1 then e.say(v and "It's full." or "What vehicle?", true) end
		end
	elseif id == "Help" then
		if char:GetAttribute("Downed") == true then return end -- DownedService already sent someone
		local f = followers[player]
		local hurt = h.Health < h.MaxHealth * 0.6
		-- the nearest medic who can treat this survivor now; else the nearest one who patched them recently
		local med, medD, spent, spentD
		if hurt then
			for _, e in pairs(cast) do
				if canErrand(e, "treat") then
					local d = flatDist(e.root.Position, r.Position)
					if d < HELP_R then
						if (e.cooldowns[player] or 0) <= now then
							if not med or d < medD then med, medD = e, d end
						elseif not spent or d < spentD then
							spent, spentD = e, d
						end
					end
				end
			end
		end
		if not med and spent then
			local secs = math.max(1, math.ceil(spent.cooldowns[player] - now))
			bark(spent, pick({ "I'm out of dressings - give me a minute!", "Restocking - hang on!" }), now, 4)
			radioTo(player, spent, ("I patched you already - I need %ds to restock. Get to cover!"):format(secs))
		end
		if med then
			startErrand(med, player, "treat", ERRAND_TIME * 2)
			for _, e in ipairs(teamOf(player)) do e.stay, e.spot, e.retreat = nil, nil, nil end -- the others stand round you
			if not followers[player] or followers[player] == med then local c = nearestFor("cover", r.Position, HELP_R) if c then startErrand(c, player, "cover", 45) c.say(pick({ "Covering you!", "Nobody touches them!" }), true) end end
			med.say(pick({ "Medic coming - stay put!", "Hold on, I'm coming!", "Keep your head down - on my way!" }), true)
			radioTo(player, med, "Heard you. Stay where you are, I'm coming to patch you up.")
		elseif f and f.m.Parent then
			f.say(pick({ "I'm here! I've got you!", "Right here - shoot!", "Covering you!" }), true)
		else
			local e = nearestFor("cover", r.Position, HELP_R)
			if e then
				startErrand(e, player, "cover", 60)
				e.say(pick({ "Moving to you!", "Coming - hold on!", "On my way!" }), true)
				radioTo(player, e, "Heard you. On my way - keep moving towards me.")
			end
		end
	elseif id == "Point" and typeof(aim) == "Vector3" then
		local who = {}
		for _, e in ipairs(teamOf(player)) do if not errands[e] then who[#who + 1] = e end end
		if #who == 0 then for _, a in ipairs(alliesNear(r.Position, POINT_R, function(a) return (a.role.weapon or a.role.melee) and not errands[a] end)) do if #who < 2 then who[#who + 1] = a.e end end end
		if not who[1] then return end
		-- one of them there: everybody shoots that one
		local best, bd
		for _, en in ipairs(workspace:FindFirstChild("Enemies") and workspace.Enemies:GetChildren() or {}) do
			local er = en:FindFirstChild("HumanoidRootPart")
			if er and liveEnemy(en) then local d = (er.Position - aim).Magnitude if d < 11 and (not bd or d < bd) then best, bd = en, d end end
		end
		if best then
			for _, e in ipairs(who) do focusOf[e.m] = { best, now + 14 } e.quietUntil = nil e.alert(best:GetPivot().Position, 8) end
			who[1].say(pick({ "That one!", "I see it!", "On that one!" }), true)
			return
		end
		local s = SB()
		local v = s and #teamOf(player) > 0 and s.vehicleNear(aim, 11)
		if v and #s.freeSeats(v) > 0 then
			for i, e in ipairs(who) do if i <= #s.freeSeats(v) then e.ride, e.rideUntil, e.rode, e.stay = v, now + 40, nil, nil end end
			who[1].say(pick({ "Getting in.", "On board." }), true)
			return
		end
		for i, e in ipairs(who) do e.alert(aim + (i == 1 and Vector3.zero or CFrame.Angles(0, i * 2.2, 0).LookVector * 5), 12) end
		who[1].say(pick({ "Checking it.", "Moving to look.", "On it.", "Eyes on." }), true)
	elseif id == "Salute" then
		local n = 0
		for _, a in ipairs(alliesNear(r.Position, SOCIAL_R, easy)) do
			local e = a.e
			if e.role.officer then
				e.hold(2.5, r); e.say("At ease.", true)
				n += 1
			elseif SALUTES_OFFICER[e.kit] then
				e.hold(2.8, r)
				task.delay(0.3, function() e.gesture("salute") end)
				bark(e, pick(SALUTE_BACK), now, 4)
				n += 1
			end
			if n >= 2 then break end
		end
	elseif id == "Wave" then
		local a = alliesNear(r.Position, SOCIAL_R, easy)[1]
		if a then
			a.e.hold(2.5, r)
			a.e.gesture("talk", 2)
			bark(a.e, greetLine(a.e, player, a.e.kit), now, 4)
		end
	elseif id == "Cheer" then
		local n = 0
		for _, a in ipairs(alliesNear(r.Position, SOCIAL_R)) do
			if bark(a.e, pick(CHEER_BACK), now, 4) then n += 1 end
			if n >= 2 then break end
		end
	elseif id == "Thanks" then
		-- whoever helped them last answers; otherwise whoever is closest
		local best, bestSeen
		for _, a in ipairs(alliesNear(r.Position, 60)) do
			local mem = memory[a.e] and memory[a.e][player.UserId]
			if mem and (mem.helped > 0 or mem.saved > 0) and (not bestSeen or mem.seen > bestSeen) then best, bestSeen = a.e, mem.seen end
		end
		best = best or (alliesNear(r.Position, SOCIAL_R)[1] or {}).e
		if best then
			best.hold(2, r)
			bark(best, pick(THANKS_BACK), now, 4)
		end
	end
end

---------------------------------------------------------------------------
-- Boot
---------------------------------------------------------------------------
local tpl = findTemplate()
if not tpl then
	warn("[AllyService] no R6 rig template (Anom_Soldier) in this place")
	return
end
local n, kits = 0, {}
for _, post in ipairs(postsFolder:GetChildren()) do
	if post:IsA("BasePart") then
		n += 1
		local kit = post:GetAttribute("Kit") or "Soldier"
		kits[kit] = (kits[kit] or 0) + 1
		task.spawn(function()
			local ok, err = pcall(run, post, tpl)
			if not ok then warn("[AllyService] post " .. post.Name .. ": " .. tostring(err)) end
		end)
	end
end
-- hook the talk prompts once the bodies exist (and for dynamically respawned / summoned allies!)
local hooked = {}
local function ensureHooked(m)
	if not hooked[m] and cast[m] then
		hooked[m] = true
		hookPrompt(m)
	end
end
postsFolder.ChildAdded:Connect(function(post)
	if post:IsA("BasePart") and (post:GetAttribute("HighwayWaystationPost") == true or post:GetAttribute("HighwayPost") == true) then
		task.spawn(function()
			local ok, err = pcall(run, post, tpl)
			if not ok and post.Parent then warn("[AllyService] dynamic post " .. post.Name .. ": " .. tostring(err)) end
			for m, e in pairs(cast) do -- fell out of the world, or the post is gone: don't leave an empty body behind
				if e.post == post and not (e.root and e.root.Parent) then
					cast[m] = nil
					m:Destroy()
				end
			end
		end)
	end
end)
postsFolder.ChildRemoved:Connect(function(post)
	for m, e in pairs(cast) do
		if e.post == post and not e.following then
			cast[m] = nil
			if m and m.Parent then m:Destroy() end
		end
	end
end)
allies.ChildAdded:Connect(function(m)
	task.delay(0.5, function() ensureHooked(m) end)
end)
task.spawn(function()
	for _ = 1, 60 do
		for m in pairs(cast) do ensureHooked(m) end
		task.wait(1)
	end
end)
local parts = {}
for k, c in pairs(kits) do table.insert(parts, k .. " x" .. c) end
table.sort(parts)
print(("[AllyService] Active - %d allies on post (%s)%s"):format(n, table.concat(parts, ", "), IS_LOBBY and " (lobby: no combat)" or ""))

---------------------------------------------------------------------------
-- Admin squads (ChatCommands ;squad / ;convoy / ;dismiss)
-- Rallies allied NPCs around a point on hidden posts with a long reach, so the
-- ward's combat AI has them engaging the anomalies nearest to the rally point.
-- Rallied allies carry the "Rally" callsign, which ;dismiss uses to send them home.
---------------------------------------------------------------------------
local squadParams = RaycastParams.new()
squadParams.FilterType = Enum.RaycastFilterType.Exclude
local RALLY_TAG = "Rally"

_G.TLN_SummonSquad = function(focus, count, kit)
	if typeof(focus) ~= "Vector3" then return 0 end
	if not ROLE[kit or "Soldier"] then kit = "Soldier" end
	count = math.clamp(math.floor(tonumber(count) or 4), 1, 12)
	-- the ground under the rally point (skip bodies, allies, enemies and vehicles)
	local ex = { allies }
	for _, n in ipairs({ "Enemies", "Vehicles", "DestructionFX" }) do
		local f = workspace:FindFirstChild(n) if f then table.insert(ex, f) end
	end
	for _, p in ipairs(Players:GetPlayers()) do if p.Character then table.insert(ex, p.Character) end end
	squadParams.FilterDescendantsInstances = ex
	local hit = workspace:Raycast(focus + Vector3.new(0, 10, 0), Vector3.new(0, -30, 0), squadParams)
	local groundY = hit and hit.Position.Y or focus.Y - 3
	local placed = 0
	for i = 1, count do
		local post = Instance.new("Part")
		post.Name = "AdminPost_" .. tostring(i)
		post.Anchored = true
		post.Transparency = 1
		post.CanCollide = false
		post.CanQuery = false
		post.CanTouch = false
		post.Size = Vector3.new(1, 1, 1)
		post:SetAttribute("Kit", kit)
		post:SetAttribute("Callsign", RALLY_TAG .. tostring(i))
		post:SetAttribute("Range", 180) -- far sight: they pick up the nearest anomalies
		post:SetAttribute("Leash", 150) -- and chase them well off the rally point
		post:SetAttribute("RoamRadius", 30)
		local ang = (i - 0.5) / count * math.pi * 2 -- ring around the focus, facing in
		local off = Vector3.new(math.cos(ang) * 5, 0, math.sin(ang) * 5)
		post.CFrame = CFrame.lookAt(
			Vector3.new(focus.X + off.X, groundY, focus.Z + off.Z),
			Vector3.new(focus.X, groundY, focus.Z)
		)
		post.Parent = postsFolder
		placed += 1
		task.spawn(function()
			local ok, err = pcall(run, post, tpl)
			if not ok then warn("[AllyService] admin post " .. post.Name .. ": " .. tostring(err)) end
		end)
	end
	return placed
end

_G.TLN_DismissSquad = function()
	local dismissed = 0
	for _, a in ipairs(allies:GetChildren()) do
		if string.sub(a.Name, 1, #("Ally_" .. RALLY_TAG)) == "Ally_" .. RALLY_TAG
			or a:GetAttribute("SummonedFriend") == true then
			a:Destroy()
			dismissed += 1
		end
	end
	-- and their hidden posts, so they don't pile up in AllyPosts
	for _, p in ipairs(postsFolder:GetChildren()) do
		if string.sub(p.Name, 1, 10) == "AdminPost_" or string.sub(p.Name, 1, 11) == "FriendPost_" then p:Destroy() end
	end
	return dismissed
end

-- Live-swap any existing AllyPost NPC to a Roblox player/friend's R15 avatar (works in both Lobby & Ward!)
_G.TLN_SetNpcPlayer = function(npcQuery, userOrId)
	local reset = ({ off = true, none = true, reset = true, default = true })[tostring(userOrId or ""):lower()] == true
	local uid = (not reset) and resolveUserId(userOrId) or nil
	if not reset and not uid then return false, "Could not resolve Roblox user \"" .. tostring(userOrId) .. "\" (unknown name, or Roblox is busy - try again)." end
	local q = tostring(npcQuery or ""):lower()
	local matchPost = nil
	for _, p in ipairs(postsFolder:GetChildren()) do
		if p:IsA("BasePart") then
			local cs = tostring(p:GetAttribute("Callsign") or ""):lower()
			if cs:find(q, 1, true) or p.Name:lower():find(q, 1, true) then
				matchPost = p
				break
			end
		end
	end
	if not matchPost then return false, "No AllyPost matching \"" .. tostring(npcQuery) .. "\"." end
	-- remember what the post was, so ";setnpc <name> off" can put the original back
	if matchPost:GetAttribute("OrigRig") == nil then matchPost:SetAttribute("OrigRig", matchPost:GetAttribute("Rig") or "") end
	for _, m in ipairs(allies:GetChildren()) do
		if m:GetAttribute("PostName") == matchPost.Name or m:GetAttribute("Callsign") == matchPost:GetAttribute("Callsign") then
			cast[m] = nil
			m:Destroy()
		end
	end
	if reset then
		matchPost:SetAttribute("UserId", nil)
		matchPost:SetAttribute("Username", nil)
		local orig = matchPost:GetAttribute("OrigRig")
		matchPost:SetAttribute("Rig", (orig ~= nil and orig ~= "") and orig or nil)
		task.spawn(function()
			local ok, err = pcall(run, matchPost, tpl)
			if not ok then warn("[AllyService] setNpcPlayer:", err) end
		end)
		return true, ("%s is back to their own body."):format(tostring(matchPost:GetAttribute("Callsign") or matchPost.Name))
	end
	matchPost:SetAttribute("UserId", uid)
	matchPost:SetAttribute("Rig", "R15")
	task.spawn(function()
		local ok, err = pcall(run, matchPost, tpl)
		if not ok then warn("[AllyService] setNpcPlayer:", err) end
	end)
	local friendName = tostring(userOrId)
	local okN, nm = pcall(function() return Players:GetNameFromUserIdAsync(uid) end)
	if okN and nm then friendName = nm end
	return true, ("Swapped %s to R15 player %s (UserId %d)! To make permanent in Studio, set UserId=%d on Workspace.AllyPosts.%s.")
		:format(tostring(matchPost:GetAttribute("Callsign") or matchPost.Name), friendName, uid, uid, matchPost.Name)
end

-- Summon any Roblox friend's R15 avatar right beside you (armed & fighting in Ward, hanging out in Lobby!)
_G.TLN_SummonFriend = function(focus, userOrId, weaponId)
	if typeof(focus) ~= "Vector3" then return false, "No character position." end
	local uid = resolveUserId(userOrId)
	if not uid then return false, "Could not resolve Roblox user \"" .. tostring(userOrId) .. "\"." end
	local friendName = tostring(userOrId)
	local okN, nm = pcall(function() return Players:GetNameFromUserIdAsync(uid) end)
	if okN and nm then friendName = nm end

	local ex = { allies }
	for _, n in ipairs({ "Enemies", "Vehicles", "DestructionFX" }) do
		local f = workspace:FindFirstChild(n) if f then table.insert(ex, f) end
	end
	for _, p in ipairs(Players:GetPlayers()) do if p.Character then table.insert(ex, p.Character) end end
	squadParams.FilterDescendantsInstances = ex
	local hit = workspace:Raycast(focus + Vector3.new(0, 10, 0), Vector3.new(0, -30, 0), squadParams)
	local groundY = hit and hit.Position.Y or focus.Y - 3

	local post = Instance.new("Part")
	post.Name = "FriendPost_" .. tostring(uid) .. "_" .. tostring(math.random(100, 999))
	post.Anchored = true; post.Transparency = 1
	post.CanCollide = false; post.CanQuery = false; post.CanTouch = false
	post.Size = Vector3.new(1, 1, 1)
	post:SetAttribute("Kit", IS_LOBBY and "Civilian" or "Soldier")
	post:SetAttribute("Callsign", friendName)
	post:SetAttribute("Unit", IS_LOBBY and "生還者 · FRIEND" or "味方 · SQUAD FRIEND")
	post:SetAttribute("UserId", uid)
	post:SetAttribute("Rig", "R15")
	post:SetAttribute("Weapon", IS_LOBBY and "None" or (weaponIdOf(weaponId) or "M4"))
	post:SetAttribute("Range", IS_LOBBY and 0 or 160)
	post:SetAttribute("Leash", IS_LOBBY and 0 or 140)
	post:SetAttribute("RoamRadius", IS_LOBBY and 10 or 25)
	post:SetAttribute("Lines", "Got your back!|Ready when you are.|Let's clear Yomikawa Ward together.")
	post:SetAttribute("SummonedFriend", true) -- buildAlly tags the body, so ;dismiss can send it home
	post.CFrame = CFrame.lookAt(Vector3.new(focus.X + 4, groundY, focus.Z + 4), Vector3.new(focus.X, groundY, focus.Z))
	post.Parent = postsFolder

	task.spawn(function()
		local ok, err = pcall(run, post, tpl)
		if not ok then warn("[AllyService] summonFriend:", err) end
	end)
	return true, ("Summoned R15 friend %s (UserId %d)%s!"):format(friendName, uid, IS_LOBBY and "" or " armed & ready to fight")
end

-- (loop 8) Dec 24 2026

-- (npc 1) Dec 24 2026

-- (road 1) Dec 24 2026: the Highway's notes and endings

-- (rifles 1) Dec 25 2026

-- (npc brain 1) Dec 25 2026

-- (npc brain 2) Dec 25 2026

-- (solid 1) Dec 25 2026

-- (body 1) Dec 25 2026

-- (turn 1) Jan 1 2027

-- (orders 2) Jan 1 2027
