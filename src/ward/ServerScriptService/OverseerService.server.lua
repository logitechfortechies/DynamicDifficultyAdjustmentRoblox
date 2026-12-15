--!nocheck
-- OverseerService (standalone server script, Shimokawa Ward match place only)
-- "SIGNAL 121.5 — THE BROADCASTER" (放送主 · 121.5)
-- Zero-touch living narrator & antagonist inspired by Far Far West's Cryptic Overseer.
--
-- ZERO-TOUCH GUARANTEES:
--   - Modifies ZERO existing scripts. Only reads existing Workspace/Player attributes,
--     ServerInventory/SellPrices, and GameHooks.WorldShot.
--   - Active interventions (weather/lightning, anti-camp flanking packs, ironic solo ally drops)
--     ONLY run on Adaptive servers, keeping Fixed servers 100% pure for the FYP A/B study.

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage     = game:GetService("ServerStorage")
local RunService        = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local HG = ReplicatedStorage:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local PlaceConfig = require(Modules:WaitForChild("PlaceConfig"))
if not PlaceConfig.isMatch() then return end

local ServerInventory = require(Modules:WaitForChild("ServerInventory"))
local SellPrices      = require(Modules:WaitForChild("SellPrices"))
local OverseerModel   = require(Modules:WaitForChild("OverseerModel"))

local Remotes = HG:WaitForChild("Remotes")
local broadcastRem = Remotes:FindFirstChild("OverseerBroadcast") or Instance.new("RemoteEvent")
broadcastRem.Name = "OverseerBroadcast"
broadcastRem.Parent = Remotes

local queryRem = Remotes:FindFirstChild("OverseerQuery") or Instance.new("RemoteEvent")
queryRem.Name = "OverseerQuery"
queryRem.Parent = Remotes

-- Streaming-proof 3D Ally portrait cache (clones lightweight AK_* visual busts to ReplicatedStorage
-- so even streamed-out allies like Lt. Hara or Lt. Aoki show their real 3D front-facing model on radio!)
task.spawn(function()
	local at = ServerStorage:WaitForChild("AllyTemplates", 10)
	if not at then return end
	local cache = HG:FindFirstChild("OverseerAllyPortraits") or Instance.new("Folder")
	cache.Name = "OverseerAllyPortraits"
	cache.Parent = HG
	for _, tpl in ipairs(at:GetChildren()) do
		if tpl:IsA("Model") and tpl.Name:sub(1, 3) == "AK_" and not cache:FindFirstChild(tpl.Name) then
			local vis = tpl:FindFirstChild("Visual")
			if vis then
				local bust = Instance.new("Model")
				bust.Name = tpl.Name
				for _, p in ipairs(vis:GetChildren()) do
					if p:IsA("BasePart") then
						local cl = p:Clone()
						cl.Anchored = true
						cl.CanCollide = false
						cl.CanQuery = false
						cl.CanTouch = false
						cl.Parent = bust
					end
				end
				bust.Parent = cache
			end
		end
	end
end)

-- Tuning ---------------------------------------------------------------------
local ENABLE_ACTIVE_POWERS = true
local GLOBAL_COOLDOWN      = 22
local URGENT_COOLDOWN      = 4.5
local WEATHER_COOLDOWN     = 175
local CAMP_TIME_LIMIT      = 68
local CAMP_RADIUS          = 24
local ANTI_CAMP_COOLDOWN   = 140
local IRONIC_ALLY_COOLDOWN = 165
local IDLE_BANTER_AFTER    = 85
local DRONE_LIFETIME       = 19
local QUERY_COOLDOWN       = 10

local rng = Random.new()
local lastBroadcast = 0
local lastUrgent    = 0
local lastAnySpeech = os.clock()
local lastWeatherAt = os.clock() + 55
local lastCampAct   = 0
local lastAllyAct   = 0
local lastShotQuip  = 0
local lastHordeLine = 0

local queryAt       = {} -- player -> os.clock()
local queryCount    = {} -- player -> count this raid (progressive sass!)
local announced5Min = {} -- player -> true
local announcedRich = {} -- player -> true
local announcedKeg  = {} -- player -> true
local greeted       = {} -- player -> true
local wasDowned     = {} -- player -> true
local wasLowHp      = {} -- player -> true
local killState     = {} -- player -> { lastKills, streak, streakAt, nextMilestone }
local campTrack     = {} -- player -> { anchor, since }
local lastLines     = {} -- category -> last index
local prevSquadCnt  = 0

-- Helpers --------------------------------------------------------------------
local function isAdaptive()
	return workspace:GetAttribute("DirectorMode") == "Adaptive"
end

local function canUseActivePowers()
	if not ENABLE_ACTIVE_POWERS then return false end
	if not isAdaptive() then return false end -- Keep Fixed control servers 100% pure!
	if workspace:GetAttribute(PlaceConfig.MODE_ATTRIBUTE) == "Campaign" then return false end
	return true
end

local function pick(cat, list)
	if #list == 1 then return list[1] end
	local idx = rng:NextInteger(1, #list)
	if lastLines[cat] == idx then idx = (idx % #list) + 1 end
	lastLines[cat] = idx
	return list[idx]
end

local function deployedPlayers()
	local out = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p:GetAttribute("InGame") == true and p:GetAttribute("IsDead") ~= true then
			local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if hrp then table.insert(out, { player = p, root = hrp }) end
		end
	end
	return out
end

local function squadCentroid()
	local list = deployedPlayers()
	if #list == 0 then return nil, nil end
	local sum = Vector3.zero
	for _, e in ipairs(list) do sum += e.root.Position end
	return sum / #list, list[1]
end

local function carriedValue(p)
	local ok, inv = pcall(ServerInventory.GetInventory, p)
	if not ok or type(inv) ~= "table" then return 0 end
	local val = 0
	for _, slot in pairs(inv) do
		if type(slot) == "table" and type(slot.id) == "string" then
			local u = SellPrices.unit(slot.id)
			if u then val += u * (tonumber(slot.quantity) or 1) end
		end
	end
	return math.floor(val + 0.5)
end

local function livingEnemyCount()
	local f = workspace:FindFirstChild("Enemies")
	if not f then return 0 end
	local n = 0
	for _, m in ipairs(f:GetChildren()) do
		if m:IsA("Model") and m:GetAttribute("AIState") ~= "Dead" then n += 1 end
	end
	return n
end

local function compassDir(fromPos, toPos)
	local d = toPos - fromPos
	local deg = (math.deg(math.atan2(d.X, -d.Z)) + 360) % 360
	local dirs = { "north", "northeast", "east", "southeast", "south", "southwest", "west", "northwest" }
	return dirs[math.floor((deg + 22.5) / 45) % 8 + 1]
end

local function nearestExtraction(fromPos)
	local ep = workspace:FindFirstChild("ExtractionPoints")
	if not ep then return nil, math.huge, nil end
	local bestName, bestD, bestPos = nil, math.huge, nil
	for _, pt in ipairs(ep:GetChildren()) do
		local pos = pt:IsA("Model") and pt:GetPivot().Position or (pt:IsA("BasePart") and pt.Position or nil)
		if pos then
			local d = (pos - fromPos).Magnitude
			if d < bestD then
				bestD = d
				bestPos = pos
				bestName = pt:GetAttribute("Label") or pt.Name
			end
		end
	end
	return bestName, bestD, bestPos
end

-- Floating Broadcaster Watcher Drone -----------------------------------------
local activeDrone = nil

local function despawnDrone(sparkBurst)
	if not activeDrone then return end
	local d = activeDrone
	activeDrone = nil
	if sparkBurst and d.rig and d.rig.root and d.rig.root.Parent then
		local burst = Instance.new("Part")
		burst.Name = "OverseerSmokeBurst"
		burst.Size = Vector3.new(1, 1, 1)
		burst.Transparency = 1
		burst.Anchored = true
		burst.CanCollide = false
		burst.CanQuery = false
		burst.CFrame = d.rig.root.CFrame
		burst.Parent = workspace
		local pe = Instance.new("ParticleEmitter")
		pe.Color = ColorSequence.new(Color3.fromRGB(220, 32, 32), Color3.fromRGB(12, 10, 14))
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.5), NumberSequenceKeypoint.new(1, 7) })
		pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
		pe.Lifetime = NumberRange.new(0.6, 1.2)
		pe.Speed = NumberRange.new(8, 18)
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.Rate = 0
		pe.Parent = burst
		pe:Emit(28)
		task.delay(1.8, function() if burst.Parent then burst:Destroy() end end)
	end
	if d.rig and d.rig.model and d.rig.model.Parent then
		d.rig.model:Destroy()
	end
end

local function manifestDroneNear(targetPos, lookPos, lifetime, kind)
	if not targetPos then return end
	local isOracle = (kind == "oracle")
	local offsetDir = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1))
	if offsetDir.Magnitude < 0.1 then offsetDir = Vector3.new(1, 0, 0) end
	local hoverPos = targetPos + offsetDir.Unit * rng:NextNumber(22, 34) + Vector3.new(0, 23, 0)
	local cf = CFrame.lookAt(hoverPos, lookPos or targetPos)

	if activeDrone and activeDrone.rig and activeDrone.rig.model.Parent then
		if activeDrone.kind == (isOracle and "oracle" or "overseer") then
			activeDrone.anchor = hoverPos
			activeDrone.lookTarget = lookPos or targetPos
			activeDrone.expiresAt = os.clock() + (lifetime or DRONE_LIFETIME)
			activeDrone.rig:flashGlitch(0.25)
			return
		else
			despawnDrone(false)
		end
	end

	local buildFn = (isOracle and OverseerModel.buildOracle) or OverseerModel.build
	local rig = buildFn({
		scale = isOracle and 1.45 or 1.65,
		forViewport = false,
		shootable = not isOracle,
		baseCFrame = cf,
	})
	rig.model.Parent = workspace
	activeDrone = {
		rig = rig,
		kind = isOracle and "oracle" or "overseer",
		anchor = hoverPos,
		lookTarget = lookPos or targetPos,
		expiresAt = os.clock() + (lifetime or DRONE_LIFETIME),
		t0 = os.clock(),
	}
end

task.spawn(function()
	while true do
		task.wait(0.05)
		if activeDrone then
			local now = os.clock()
			if now >= activeDrone.expiresAt or not activeDrone.rig.model.Parent then
				despawnDrone(true)
			else
				local _, first = squadCentroid()
				local lookAt = (first and first.root.Position) or activeDrone.lookTarget
				local bobY = math.sin((now - activeDrone.t0) * 1.9) * 1.15
				local pos = activeDrone.anchor + Vector3.new(0, bobY, 0)
				activeDrone.rig:pivot(CFrame.lookAt(pos, lookAt))
				activeDrone.rig:updateLanterns(now)
				activeDrone.rig:setSpeaking((now - lastAnySpeech) < 5.5, now)
			end
		end
	end
end)

-- Broadcast Dispatcher -------------------------------------------------------
local function speak(opts)
	local now = os.clock()
	local urgent = opts.urgent == true
	local bypass = opts.bypassCooldown == true
	if not bypass and not opts.targetPlayer then
		if urgent then
			if now - lastUrgent < URGENT_COOLDOWN then return false end
			lastUrgent = now
		else
			if now - lastBroadcast < GLOBAL_COOLDOWN then return false end
			lastBroadcast = now
		end
	end
	lastAnySpeech = now

	local narr = opts.narrator or "overseer"
	local isOracle = (narr == "oracle")
	local payload = {
		narrator = narr,
		source   = opts.source,
		callsign = opts.callsign,
		force    = opts.force == true,
		text     = opts.text,
		jp       = opts.jp or (isOracle and "神託 · 神楽" or "放送主 · 121.5"),
		banner   = opts.banner or (isOracle and "88.8 MHz · ORACLE KAGURA" or "SIGNAL 121.5 · WATCHING"),
		mood     = opts.mood or (isOracle and "oracle" or "smug"),
		dur      = opts.dur or math.clamp(2.8 + #opts.text * 0.048, 3.8, 7.8),
		tts      = opts.tts ~= false,
	}

	if opts.targetPlayer then
		if opts.targetPlayer.Parent then broadcastRem:FireClient(opts.targetPlayer, payload) end
	else
		for _, e in ipairs(deployedPlayers()) do broadcastRem:FireClient(e.player, payload) end
	end

	if opts.showDrone then
		local center = opts.dronePos
		if not center then
			if opts.targetPlayer and opts.targetPlayer.Character and opts.targetPlayer.Character:FindFirstChild("HumanoidRootPart") then
				center = opts.targetPlayer.Character.HumanoidRootPart.Position
			else
				center = squadCentroid()
			end
		end
		if center then manifestDroneNear(center, center, DRONE_LIFETIME, isOracle and "oracle" or "overseer") end
	end

	if RunService:IsStudio() then
		print(("[%s] (%s) %s"):format(isOracle and "Oracle 88.8" or "Overseer 121.5", payload.mood, payload.text))
	end
	return true
end

-- Expanded Dialogue Banks (160+ Hand-Crafted Contextual Lines!) --------------
local LINES = {
	-- Class & Specialisation-aware arrivals
	arriveSoldier = {
		"Welcome to Shimokawa, %s. Standard-issue rifle, zero common sense. Let's see how long you keep it.",
		"Another uniform from Third Platoon. Careful, %s — the last batch makes lovely hallway decorations.",
		"Borrowed an M4 from the armoury, %s? Try returning it in fewer pieces than the last guy.",
		"Soldier on the street. Don't waste all sixty rounds on the first alleyway shadow, %s.",
	},
	arriveCommand = {
		"Oh, Command is here. Let me guess, %s — one zombie sneezes and you're calling in Raijin One-One?",
		"A field commander on my frequency! Go ahead, %s, call your helicopter. My ratings love explosions.",
		"Big brass walking into Shimokawa. Don't scratch the Humvee, %s — insurance doesn't cover Kegare.",
	},
	arriveOfficer = {
		"Officer on deck. Shout Rally all you want, %s — the dead don't respect the chain of command.",
		"Keeping the squad fed with ammo, %s? Generous. That means a louder show for me.",
	},
	arriveMedic = {
		"A combat medic! Lovely, %s — someone to keep my cast alive past the commercial break.",
		"Patching people up in the rain, %s? Make sure you save a bandage for yourself.",
	},
	arriveCleanser = {
		"Ah, a shrine apprentice. Cute little paper charms, %s — the ward remembers much older ones.",
		"Smells like incense on the wire. Try not to burn your sleeves, %s.",
		"Devil Cleanser stepping past the torii. Let's see if your Onmyodo beats good old-fashioned teeth, %s.",
	},
	arriveShrineMaiden = {
		"A Shrine Maiden wandering off the hill? Careful, %s — bright blessings attract the noisy ones.",
		"All that purifying light, %s. You're going to ruin the moody lighting in my ward.",
	},
	arriveTalisman = {
		"A Talisman User? Please don't burn down Market Row, %s — I just had the neon signs fixed.",
		"Drawing Kegare straight out of the ward, %s? Hey, that's theft of municipal property.",
	},
	arriveExorcist = {
		"Prayer beads and bare hands against a quarantined city. Honestly, %s, I respect the audacity.",
		"An Exorcist! Up close and personal — my rooftop cameras appreciate the choreography, %s.",
	},
	arriveCivilian = {
		"No uniform, no gunship, just pockets waiting to be filled. Honestly, %s? I'm rooting for you.",
		"A local wandering back into the quarantine zone. Bold choice, %s.",
		"Just a knife, a green herb, and sheer stubbornness. Classic Shimokawa spirit, %s.",
	},
	arriveMartial = {
		"A Martial Artist punching undead abominations in the jaw. Prime-time television, %s.",
		"Who brings fists to an anomaly outbreak? Oh — you do, %s. Carry on, this should be hilarious.",
	},
	arriveDoctor = {
		"Shimokawa General's last doctor. Patch them up nicely, %s — I hate a short episode.",
		"The doctor is in. Unfortunately, %s, half the neighborhood has already skipped their check-up.",
	},
	arriveEngineer = {
		"An Engineer! Go ahead, %s, stack your cute little sandbags. They love climbing.",
		"Extra grenades in the pack, %s? Lovely — mind the storefront windows.",
	},
	arriveReturningDead = {
		"Back again, %s? Don't worry — we still have your boots from last raid.",
		"Second verse, same as the first, %s. Let's try extracting vertical this time.",
		"Welcome back, %s. The ward kept a chalk outline warm for you.",
		"You died down here once and came right back? That's either bravery or amnesia, %s.",
	},
	arriveReturningExtract = {
		"Extracted last run and came right back for seconds, %s? Greedy.",
		"Look who survived once and got confident. Careful, %s — pride makes loud footsteps.",
		"Back from the Sanctuary already, %s? You really just can't quit this frequency.",
	},

	-- Director pacing (Peak / Relax)
	peak = {
		"Now that is good television. Keep moving — the cameras love a scramble.",
		"Heart rate's climbing down there. Don't drop your magazine.",
		"Oh, splendid — they found you. Do try to stay in frame.",
		"Signal spikes across the block! That's the energy I've been waiting for.",
		"Look at that ECG monitor go. Music to my antennas.",
		"Peak hour in Shimokawa Ward. Mind the alleys — everyone wants an autograph.",
	},
	relax = {
		"Take thirty seconds on the house. It's dull when you break too fast.",
		"Catch your breath. I like my guests awake for the next wave.",
		"Quiet on the street... enjoy it while I reload the neighborhood.",
		"Intermission! Reload, chew an herb, check behind that vending machine.",
		"You earned a breather. Don't get comfortable — the quiet never lasts down here.",
		"Commercial break on one-two-one point five. We'll be right back with more screaming.",
	},

	-- Horde start / Horde repelled
	hordeStart = {
		"Cue the crowd! Everybody smile for one-two-one point five!",
		"Oh good, the neighbors heard your gunfire. Hope you brought extra magazines.",
		"Incoming crowd from both ends of the street. Hold a corner — or try sprinting, I'm not your officer.",
		"Dinner bell rang across the ward. Let's see how well your aim holds when they don't line up politely.",
		"Horde inbound! Finally, something worth broadcasting tonight.",
	},
	hordeCleared = {
		"Horde cleared. Honestly? Better footwork than the last squad.",
		"Every last one of them down. Fine — I'll invite the louder ones next round.",
		"Clean sweep. Don't forget to harvest the Kegare before the pavement drinks it.",
		"Impressive. My producers owe me five hundred yen — I bet you'd run out of ammo.",
		"Round over. Catch your breath and reload before the street gets ideas again.",
	},

	-- EventDirector world events
	blackout = {
		"Who forgot to pay Shimokawa's power bill? Keep your flashlight up — I like seeing your face.",
		"Lights out across the ward. Mind the alleys; they see much better than you do.",
		"Power grid's dead for sixty seconds. Don't worry — my red spotlight still works just fine.",
		"Total blackout! Funny how every shadow suddenly looks like a runner, isn't it?",
	},
	fog = {
		"Visibility down to eighty studs. Plenty of room to see what's already behind you.",
		"Rolling the Kegare fog in. Try not to walk straight into a hug.",
		"Thick soup tonight. Listen closely — if it scrapes on asphalt, it isn't friendly.",
		"Fog surge across the district. Even my rooftop lenses can barely see you — try not to get jumped.",
	},
	bounty = {
		"A high-value Kegare-oni just walked into the district. Go collect — or become the scenery.",
		"Bounty target loose in the streets. Bigger teeth, bigger paycheck.",
		"Special guest star just entered the block! Put it down and keep the yen — if it doesn't put you down first.",
	},
	supply = {
		"A supply crate just dropped with a big red flare. Nothing says free lunch like a dinner bell for the dead.",
		"Red smoke on the street — free gear for whoever survives the welcome committee.",
		"Fresh crate on the asphalt. Funny how flares attract looters and anomalies at the exact same speed.",
	},
	gunship = {
		"An attack helicopter? In my quarantine zone? Somebody's overcompensating.",
		"Raijin One-One overhead — noisy little toy. Let's see what's still standing when the smoke clears.",
		"Calling in Hellfire missiles on a side street? There goes my property value.",
		"Oh sure, bring a gunship. Very subtle. The whole prefecture heard that.",
	},

	-- Extraction, Death, Downed, Revived
	extraction = {
		"Leaving already, %s? You barely touched the hors d'oeuvres.",
		"Extraction flare's up. Let's see if you make the truck before the neighbors say goodbye.",
		"Calling the ride home, %s? Don't trip on the boarding ramp — that would be embarrassing.",
		"Convoy inbound for %s! Hold the perimeter; the dead hate missing a farewell party.",
	},
	extracted = {
		"Made it out, %s — %d yen richer. Enjoy the Sanctuary; I'll leave the streetlights on for you.",
		"Clean extraction, %s. Spend that %d yen wisely — you'll need it next time you come down the hill.",
		"Escaped the broadcast, %s, with %d yen in your pockets. Ring your little shrine bell; we'll be listening.",
	},
	died = {
		"And cut! Better luck next broadcast, %s. We'll keep your gear warm.",
		"Signal lost on %s. Another pair of boots for Shimokawa.",
		"Down for the count, %s. Honestly, you lasted longer than the average newcomer.",
		"That's a wrap for %s. Don't worry — the Sanctuary always sends more.",
	},
	downed = {
		"Oh dear, %s. Pavement looks comfortable — let's see if your little soldiers care.",
		"Down goes %s. Hold E, pray, or shout for a medic. Your call.",
		"Gravity wins another round against %s. Somebody grab a medkit before the credits roll.",
		"Flat on the crosswalk, %s. Shout V if you'd like to keep what's in your pockets.",
	},
	revived = {
		"Back on your feet, %s. Fine — I'll keep counting.",
		"Refusing to stay down, %s? Good — the episode wasn't over anyway.",
		"Patched up and breathing. Try dodging the next one, %s.",
	},

	-- Combat reactivity (Kill Streaks, Milestones, Low-HP Clutch, Kegare, Squad)
	multiKill = {
		"Five down in seconds? Slow down, %s — I'm running out of extras!",
		"My casting director is going to kill me, %s — stop mowing down the background talent!",
		"Clean streak, %s! Somebody's been practicing at the Sanctuary range.",
		"Whoa — five anomalies dropped like dominoes. Keep that up and I'll have to raise the budget, %s.",
	},
	milestone20 = {
		"Twenty kills, %s. You know the ward doesn't pay overtime, right?",
		"Twenty bodies on your tab, %s. Starting to look like you own this block.",
	},
	milestone40 = {
		"Forty kills, %s?! At this point the quarantine wall is there to protect the ward from you.",
		"Forty anomalies cleared, %s. Kurogane might actually have to wake up early for this.",
	},
	lowHp = {
		"Your heartbeat monitor is playing my favorite song, %s. Try a Green Herb.",
		"Down to slivers, %s — one sneeze and you're lobby-bound.",
		"Red line on the ECG, %s! Hit Q if you actually brought medicine.",
	},
	clutchHeal = {
		"Healed right on cue, %s. Disappointing — I already queued the sad violin.",
		"Back from the brink, %s. Green herbs really do taste better when you're panicking, huh?",
	},
	highKegare = {
		"Carrying that much raw Kegare, %s? Don't be surprised when every anomaly in three blocks smells it.",
		"Pockets glowing with Kegare, %s. Either cast a spell or run for the truck before it bites back.",
	},
	soloIdle = {
		"Just you down here tonight, %s? Brave — or nobody answered your convoy invite.",
		"All alone in Shimokawa, %s. At least you've got me on one-two-one point five.",
	},
	squadJoined = {
		"Oh, company! More survivors means better camera angles.",
		"Reinforcements just rolled in. Splendid — I hate filming a one-person show.",
	},
	ambientIdle = {
		"Still wandering? Check a clinic drawer — might even find something that shoots straight.",
		"Fun fact: three vending machines down here still have power. None of them sell courage.",
		"You can hear the Sanctuary bell from the rooftops, you know. We still count every time it rings.",
		"Quiet streets make me nervous... and I'm the one running the broadcast.",
		"Tip from your favorite hijacked frequency: the Cursed Well in the castle courtyard is definitely not a trap. Probably.",
		"Press I anytime if you forget where the extraction truck parks. I don't mind repeating myself. Much.",
	},

	-- Far Far West Easter Eggs (Shooting Drone / Billboards)
	droneShot = {
		"Excuse me, %s? That lens costs more than your extraction bonus.",
		"Really, %s? Shooting the camera? Very unprofessional.",
		"Careful with the muzzle, %s — break my screen and I send double next block.",
		"Ow! Do you know how hard it is to find replacement CRT tubes in a quarantine zone, %s?!",
		"Hey! That's vintage Japanese electronics you're ventilating, %s!",
		"Shoot the hovering TV all you want, %s — I've got twelve more in the warehouse.",
	},
	screenShot = {
		"Hey! That Hoshizora billboard is municipal property, %s.",
		"Shooting the television won't raise your extraction rate, %s.",
		"Wasting perfectly good ammunition on a billboard, %s? Bold strategy.",
		"Congrats, %s, you cracked pixel four-thousand. The anomalies are terrified.",
	},

	-- Active Powers (Weather, Anti-Camp, Ironic Ally)
	weatherMist = {
		"Too clear down there. Turning up the crimson mist — neon looks better in the red.",
		"Let's paint the ward crimson. Watch the sky.",
		"Kegare mist rolling in on cue. Nothing sets the mood like red lightning.",
	},
	weatherStorm = {
		"Forecast update: heavy storm, hundred percent chance of terrible decisions.",
		"Bringing the thunder in. Try to hear footsteps over the rain.",
		"A proper Shimokawa downpour. Hope your sights are waterproof.",
	},
	weatherFog = {
		"Dropping the fog deck. Good luck guessing which shadow is a lamppost.",
		"Thickening the fog across the ward. Don't walk into a parked van — or a Brute.",
	},
	antiCamp = {
		"Standing in the same doorway for over a minute, %s? Riveting. Sending friends to move you along.",
		"You're not paying rent on that corner, %s. Eviction notice incoming.",
		"Camping in one spot kills my viewer retention, %s. Let's get those legs moving.",
		"Sixty seconds without leaving that sidewalk, %s? Sending a small welcome committee.",
	},
	ironicAlly = {
		"Ugh — dying early ruins my ratings, %s. Patching a stray JGSDF trooper onto your frequency.",
		"Fine, %s. If you bleed out now I'm stuck filming empty streets. Sending backup.",
		"Don't get used to this, %s — I'm only sending a medic because the boss fight needs a witness.",
	},

	-- Progressive [I] Intel Query Prefixes (1st, 2nd, 3rd+ time in one raid)
	querySass2 = {
		"Checking in again, %s? Alright —",
		"Short memory tonight, %s? Fine —",
	},
	querySass3 = {
		"Do I look like a GPS to you, %s? Anyway —",
		"Buy a compass at the Sanctuary, %s. Last time —",
		"Three status checks in one raid, %s? I should charge yen for this.",
	},

	-- Special Hostile NPC Appearances (like Boss intro boxes!)
	enemyTank = {
		"Oh look — a Brute just walked into frame. Aim for the head, %s; body shots just make it grumpy.",
		"Heavyweight anomaly on the street! Careful, %s, that one hits like a delivery truck.",
		"Cue the Brute! Try not to stand in a narrow alley with that thing, %s.",
	},
	enemyScreamer = {
		"A Screamer in the block! Shut it up fast, %s, or the whole district is joining your episode.",
		"Hear that? Screamer nearby. Put a round in it before it invites twenty friends.",
		"Screamer spotted on camera three. Hope you enjoy company if you let it finish that yell.",
	},
	enemySpitter = {
		"Spitter on the street — don't stand in the glowing puddles, %s. Bad for the boots.",
		"Ah, a Gaki Spitter. Keep moving sideways unless you like corrosive rain.",
	},
	enemyYomigaeri = {
		"A Yomigaeri just stood up near you, %s. Careful — those ones hate staying dead.",
		"Yomigaeri on the wire! Tougher, meaner, and worth extra yen if you survive it.",
	},
	enemyCrawler = {
		"Eyes on the pavement, %s — Crawlers love ankles.",
	},
	alliesRallied = {
		"Calling in Third Platoon? Adorable — more uniforms to light up my radar.",
		"Look at all those JGSDF soldiers rallying up. Make sure you don't let them steal all your kills, %s.",
		"Backup arrived on the street! Finally, someone around here who reloads behind cover.",
	},
}

-- Second Narrator: 88.8 MHz — ORACLE KAGURA (Sanctuary Shrine Spirit) --------
local ORACLE_LINES = {
	arrive = {
		"May the Torii's lantern guide your steps through the rain, %s. I am Kagura — tuning in on eighty-eight point eight.",
		"Welcome back to Shimokawa, %s. Pay no heed to the static on one-two-one; the Shrine watches over your path.",
		"The mist thickens tonight, %s. Keep your blade steady and harvest Kegare before the fallen rise again.",
		"Steady breathing, %s. Gather what you need, watch the alleys, and return whole to the Sanctuary.",
	},
	peak = {
		"The corruption surges around you — hold your ground and watch each flank!",
		"Darkness gathers on this street. Stay close to light, conserve your rounds, and endure.",
		"I sense heavy Kegare converging nearby. Keep moving and let no anomaly surround you.",
	},
	relax = {
		"The tide recedes for a breath. Tend your wounds, reload, and listen to the quiet rain.",
		"A brief stillness falls over the ward. Check your supplies before the mist closes in again.",
		"Peace returns to this block, if only for a moment. Use it wisely, traveler.",
	},
	hordeStart = {
		"Many footsteps approach through the fog! Brace yourself — a horde is closing in!",
		"The ward's dead are roused! Find high ground or a clean sightline and stand firm!",
		"Steel your nerve — an anomaly swarm answers the noise from every street!",
	},
	hordeCleared = {
		"The street is quiet once more. Well endured — draw their Kegare while the embers still glow.",
		"Every shadow laid to rest. The Sanctuary's bell chimes in honor of your resolve.",
		"Cleanly purified. Take a breath before pressing deeper into Shimokawa.",
	},
	blackout = {
		"The city's grid has failed. Keep your lantern beam steady — darkness cannot hide them from your blade.",
		"Power falls across Shimokawa. Stay calm; listen for scraping footsteps in the dark.",
	},
	fog = {
		"Spirit-fog drifts through the alleys. Trust your ears over your eyes until the veil lifts.",
		"A heavy mist blankets the ward. Keep your comrades within sight.",
	},
	bounty = {
		"A cursed high-grade anomaly stalks nearby. Vanquish it to earn a rich purifying bounty.",
		"I sense a powerful spirit-corrupted target on the avenue. Approach with caution — its reward is great.",
	},
	supply = {
		"An emergency supply drop touches down under crimson flare. Reach it swiftly before the dead gather.",
		"Supplies descend into the streets. Clear the perimeter before opening the crate.",
	},
	gunship = {
		"Iron thunder sweeps the heavens — Raijin One-One clears the avenues above you!",
		"The sky-chariot answers your call. Keep clear of the strike zone while the missiles fall.",
	},
	extraction = {
		"The extraction beacon burns bright for %s! Hold the perimeter until Kestrel Two descends.",
		"Hold fast, %s — the path home is opening. Defend the circle until the rotor blades arrive!",
	},
	extracted = {
		"Safe return to the Sanctuary, %s — %d yen carried out of the mist. Rest beneath the Torii.",
		"You endure yet again, %s, bringing %d yen back to the shrine grounds. Well done.",
	},
	died = {
		"Your light fades from the ward, %s... yet the Sanctuary awaits your awakening. Rise again.",
		"Rest now, %s. Even fallen lanterns are relit at the hill shrine.",
	},
	downed = {
		"Hold on, %s! Do not surrender to the mist — signal your allies and keep breathing!",
		"%s has fallen in the street! Someone reach them before the Kegare takes hold!",
	},
	revived = {
		"Welcome back to the fight, %s. Breathe deep and mend your wounds.",
		"Your pulse steadies, %s. The shrine's ward holds firm around you.",
	},
	multiKill = {
		"Swift and decisive, %s — five shadows purified in a single breath!",
		"Graceful steel, %s! The corruption recoils before your momentum!",
	},
	milestone20 = {
		"Twenty anomalies laid to rest, %s. The ward grows lighter with every step you take.",
	},
	milestone40 = {
		"Forty corrupted souls purified, %s! Even ancient spirits whisper your name tonight.",
	},
	lowHp = {
		"Your strength wanes, %s! Use a green herb or injector at once — do not fall here.",
		"Wounds run deep, %s. Step back behind cover and tend yourself with Q!",
	},
	clutchHeal = {
		"Well mended, %s. Let the herb restore your resolve.",
	},
	highKegare = {
		"Your vessel brims with raw Kegare, %s. Channel an Onmyodo spell or purify it at the Sanctuary.",
	},
	ambientIdle = {
		"Remember: pressing F right before an enemy strikes opens them to a devastating counter-kick.",
		"The Sanctuary's shrine keeper can bind Onmyodo spells and Ofuda charms from every specimen you extract.",
		"Listen carefully near Shimokawa's old shrines — ancient bells still ward off the deepest shadows.",
		"Press I at any time if you need bearings toward the nearest extraction point.",
		"Kurogane guards the castle well, while the Storm Lord sleeps above Sakura Park. Prepare well before waking either.",
	},
	enemyTank = {
		"A massive Brute treads nearby, %s! Aim high, keep room to dodge, and do not get cornered.",
	},
	enemyScreamer = {
		"Silence that Screamer quickly, %s — its wail draws anomalies across three blocks!",
	},
	enemySpitter = {
		"Watch the ground, %s — a corrosive Spitter lurks ahead. Keep moving sideways.",
	},
	enemyYomigaeri = {
		"An unharvested corpse rises as a Yomigaeri near %s! Strike hard and drain its Kegare!",
	},
	alliesRallied = {
		"Comrades answer the call! Stand shoulder to shoulder with the platoon, %s.",
	},
}

-- Live Dual-Narrator Banter Exchanges (Signal 121.5 vs Oracle Kagura!) -------
local DUAL_BANTER = {
	{
		a = { narr = "overseer", banner = "121.5 · OPEN CHANNEL", mood = "smug", text = "Honestly, this rainy street needs better lighting. Maybe a few more exploding barrels." },
		b = { narr = "oracle",   banner = "88.8 · ORACLE KAGURA", mood = "oracle", text = "Please ignore him, traveler. He has been broadcasting from a rusted rooftop box since November." },
	},
	{
		a = { narr = "oracle",   banner = "88.8 · ORACLE KAGURA", mood = "oracle", text = "Stay mindful of your footing in the alleys. Calm breath turns panic into precision." },
		b = { narr = "overseer", banner = "121.5 · FREQUENCY HIJACK", mood = "annoyed", text = "Oh great, the haunted shrine fox is on my frequency again. Nobody watches meditation, Kagura!" },
	},
	{
		a = { narr = "overseer", banner = "121.5 · RATINGS CHECK", mood = "amused", text = "Place your bets, Shimokawa — do they extract with full bags, or donate their boots to the pavement?" },
		b = { narr = "oracle",   banner = "88.8 · ORACLE KAGURA", mood = "blessing", text = "They will return to the Sanctuary intact. Unlike your cathode-ray tubes when they shoot your drone." },
	},
	{
		a = { narr = "oracle",   banner = "88.8 · ORACLE KAGURA", mood = "oracle", text = "Every fallen corpse you drain denies the ward another Yomigaeri. Hold E whenever the street is clear." },
		b = { narr = "overseer", banner = "121.5 · SPONSOR MESSAGE", mood = "smug", text = "Hey! Stop giving away my best jump-scares! Let them forget to harvest — it's funnier!" },
	},
}

local lastBanterAt = 0
local function playExchange(lines)
	if type(lines) ~= "table" or #lines == 0 then return end
	task.spawn(function()
		for i, entry in ipairs(lines) do
			if i > 1 then
				task.wait(entry.delay or 4.6)
			end
			if #deployedPlayers() == 0 and not entry.targetPlayer then break end
			speak({
				narrator       = entry.narrator or entry.narr or "overseer",
				source         = entry.source,
				callsign       = entry.callsign,
				targetPlayer   = entry.targetPlayer,
				text           = entry.text,
				banner         = entry.banner,
				jp             = entry.jp,
				mood           = entry.mood,
				dur            = entry.dur,
				tts            = entry.tts,
				urgent         = true,
				bypassCooldown = true,
				force          = entry.force == true,
				showDrone      = entry.showDrone == true,
				dronePos       = entry.dronePos,
			})
		end
	end)
end

local lastAutoNarr = "oracle"
local function pickAutoNarrator()
	lastAutoNarr = (lastAutoNarr == "overseer") and "oracle" or "overseer"
	return lastAutoNarr
end

-- Objective / Status Check Builder (Read-Only, Works on Adaptive & Fixed!) ---
local function buildObjectiveReport(p, isManualQuery)
	local char = p.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local name = p.DisplayName

	local prefix = ""
	if isManualQuery then
		queryCount[p] = (queryCount[p] or 0) + 1
		if queryCount[p] == 2 then
			prefix = (pick("qSass2", LINES.querySass2)):format(name) .. " "
		elseif queryCount[p] >= 3 then
			prefix = (pick("qSass3", LINES.querySass3)):format(name) .. " "
		end
	end

	if workspace:GetAttribute(PlaceConfig.MODE_ATTRIBUTE) == "Campaign" then
		local title = workspace:GetAttribute("Campaign_Title") or "the relay"
		local sub   = workspace:GetAttribute("Campaign_Sub") or ""
		local line  = ("%sStill lost, %s? Objective is %s. %s Don't make me draw you a map."):format(
			prefix, name, tostring(title), sub ~= "" and (tostring(sub) .. ".") or "")
		return line, "作戦状況 · OBJECTIVE CHECK"
	end

	local parts = {}
	local endsAt = p:GetAttribute("RaidEndsAt")
	local minLeft = type(endsAt) == "number" and math.max(0, math.floor((endsAt - workspace:GetServerTimeNow()) / 60 + 0.5)) or nil
	if minLeft then
		if minLeft <= 4 then
			table.insert(parts, ("%sOnly %d minutes before the purge, %s."):format(prefix, minLeft, name))
		else
			table.insert(parts, ("%s%d minutes left on the clock, %s."):format(prefix, minLeft, name))
		end
	else
		table.insert(parts, ("%sChecking in, %s?"):format(prefix, name))
	end

	local yen = carriedValue(p)
	if yen >= 2000 then
		table.insert(parts, ("You're hauling %d yen — heavy pockets make slow feet."):format(yen))
	elseif yen >= 500 then
		table.insert(parts, ("%d yen in your bag so far."):format(yen))
	else
		table.insert(parts, "Bag's practically empty — raid a clinic or shop first.")
	end

	if root then
		local exName, exDist, exPos = nearestExtraction(root.Position)
		if exName and exPos then
			table.insert(parts, ("Nearest extraction is %s, %d studs %s."):format(
				exName, math.floor(exDist + 0.5), compassDir(root.Position, exPos)))
		end
	end

	local ev = workspace:GetAttribute("WardEvent")
	local cnt = livingEnemyCount()
	if ev then
		table.insert(parts, ("Oh, and %s is active — good luck."):format(tostring(ev)))
	elseif cnt > 0 then
		table.insert(parts, ("%d anomalies still walking the ward."):format(cnt))
	end

	return table.concat(parts, " "), "作戦状況 · 121.5 INTEL"
end

local function buildOracleObjectiveReport(p)
	local char = p.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local name = p.DisplayName

	if workspace:GetAttribute(PlaceConfig.MODE_ATTRIBUTE) == "Campaign" then
		local ch = tonumber(workspace:GetAttribute("Campaign_Chapter")) or 1
		local title = workspace:GetAttribute("Campaign_Title") or "the ward relay"
		local sub   = workspace:GetAttribute("Campaign_Sub") or ""
		return ("Guidance for Chapter %d, %s: your next objective is %s. %s Walk steadily."):format(
			ch, name, tostring(title), sub ~= "" and (tostring(sub) .. ".") or ""), "88.8 · SHRINE GUIDANCE"
	end

	local parts = { ("The Shrine sees your path, %s."):format(name) }
	local endsAt = p:GetAttribute("RaidEndsAt")
	local minLeft = type(endsAt) == "number" and math.max(0, math.floor((endsAt - workspace:GetServerTimeNow()) / 60 + 0.5)) or nil
	if minLeft then
		table.insert(parts, ("%d minutes remain before the ward purge."):format(minLeft))
	end
	local yen = carriedValue(p)
	if yen >= 1500 then
		table.insert(parts, ("You carry %d yen in supplies — consider extracting soon."):format(yen))
	end
	if root then
		local exName, exDist, exPos = nearestExtraction(root.Position)
		if exName and exPos then
			table.insert(parts, ("Nearest extraction lies at %s, %d studs %s."):format(
				exName, math.floor(exDist + 0.5), compassDir(root.Position, exPos)))
		end
	end
	return table.concat(parts, " "), "88.8 · SHRINE INTEL"
end

queryRem.OnServerEvent:Connect(function(p, _kind, modePref)
	if p:GetAttribute("InGame") ~= true then return end
	local now = os.clock()
	if now - (queryAt[p] or 0) < QUERY_COOLDOWN then return end
	queryAt[p] = now
	local pref = tonumber(modePref)
	local useOracle = (pref == 2) or (pref ~= 1 and (queryCount[p] or 0) % 2 == 1)
	if useOracle then
		queryCount[p] = (queryCount[p] or 0) + 1
		local text, banner = buildOracleObjectiveReport(p)
		speak({ narrator = "oracle", targetPlayer = p, text = text, banner = banner, mood = "oracle", urgent = true, showDrone = true })
	else
		local text, banner = buildObjectiveReport(p, true)
		speak({ narrator = "overseer", targetPlayer = p, text = text, banner = banner, mood = "smug", urgent = true, showDrone = true })
	end
end)
-- Active Living-Director Powers (Adaptive Servers Only!) ---------------------
local function triggerOverseerWeather()
	if not canUseActivePowers() then return false end
	if type(_G.TLN_AdminWeather) ~= "function" then return false end
	if workspace:GetAttribute("WardEvent") ~= nil then return false end
	if workspace:GetAttribute("DirectorPhase") == "Relax" then return false end

	local choices = {
		{ cmd = "kegaremist", line = pick("wMist", LINES.weatherMist),   banner = "121.5 · KEGARE MIST", bolt = true },
		{ cmd = "heavystorm", line = pick("wStorm", LINES.weatherStorm), banner = "121.5 · STORM FRONT", bolt = true },
		{ cmd = "densefog",   line = pick("wFog", LINES.weatherFog),     banner = "121.5 · DENSE FOG",   bolt = false },
	}
	local ch = choices[rng:NextInteger(1, #choices)]
	local ok = pcall(_G.TLN_AdminWeather, ch.cmd)
	if not ok then return false end
	if ch.bolt then task.delay(1.1, function() pcall(_G.TLN_AdminWeather, "bolt") end) end
	lastWeatherAt = os.clock()
	speak({ text = ch.line, banner = ch.banner, mood = "amused", urgent = false, showDrone = true })
	return true
end

local function triggerAntiCampPack(p, root)
	if not canUseActivePowers() then return false end
	if workspace:GetAttribute("DirectorPhase") == "Relax" then return false end
	if p:GetAttribute("Downed") == true then return false end
	local spawnOne = _G.TLN_SpawnAnomaly
	local startHorde = _G.TLN_StartHorde
	local okSpawn = false
	if type(spawnOne) == "function" then
		local types = { "Anom_Gaki", "Anom_Screamer", "Anom_Runner" }
		for i = 1, 3 do
			local ang = rng:NextNumber(0, math.pi * 2)
			local pos = root.Position + Vector3.new(math.cos(ang) * 44, 2, math.sin(ang) * 44)
			local ok, spawned = pcall(spawnOne, types[((i - 1) % #types) + 1], pos)
			if ok and spawned then okSpawn = true end
		end
	end
	if not okSpawn and type(startHorde) == "function" then
		okSpawn = pcall(startHorde, root.Position, 5, "overseer")
	end
	if not okSpawn then return false end
	lastCampAct = os.clock()
	speak({
		text = (pick("antiCamp", LINES.antiCamp)):format(p.DisplayName),
		banner = "121.5 · EVICTION NOTICE",
		mood = "annoyed",
		urgent = true,
		showDrone = true,
		dronePos = root.Position,
	})
	return true
end

local function triggerIronicAlly(p, root)
	if not canUseActivePowers() then return false end
	local called = false
	if type(_G.TLN_AllySupport) == "function" then
		local ok, who = pcall(_G.TLN_AllySupport, p, "medic")
		if ok and who then called = true end
	end
	if not called and type(_G.TLN_SummonSquad) == "function" then
		local ok, placed = pcall(_G.TLN_SummonSquad, root.Position, 1, "medic")
		if ok and tonumber(placed) and placed > 0 then called = true end
	end
	if not called then return false end
	lastAllyAct = os.clock()
	speak({
		targetPlayer = p,
		text = (pick("ironicAlly", LINES.ironicAlly)):format(p.DisplayName),
		banner = "121.5 · RATINGS INTERVENTION",
		mood = "amused",
		urgent = true,
		showDrone = true,
		dronePos = root.Position,
	})
	return true
end

-- Passive Observers (Zero Edits to Existing Code!) ---------------------------

workspace:GetAttributeChangedSignal("DirectorPhase"):Connect(function()
	if #deployedPlayers() == 0 then return end
	local ph = workspace:GetAttribute("DirectorPhase")
	local narr = pickAutoNarrator()
	if ph == "Peak" and rng:NextNumber() < 0.72 then
		if narr == "oracle" then
			speak({ narrator = "oracle", text = pick("o_peak", ORACLE_LINES.peak), banner = "88.8 · SURGE DETECTED", mood = "oracle", showDrone = true })
		else
			speak({ narrator = "overseer", text = pick("peak", LINES.peak), banner = "121.5 · LIVE FEED · PEAK", mood = "alert", showDrone = true })
		end
	elseif ph == "Relax" and rng:NextNumber() < 0.65 then
		if narr == "oracle" then
			speak({ narrator = "oracle", text = pick("o_relax", ORACLE_LINES.relax), banner = "88.8 · CALM BEFORE STORM", mood = "blessing", showDrone = false })
		else
			speak({ narrator = "overseer", text = pick("relax", LINES.relax), banner = "121.5 · INTERMISSION", mood = "smug", showDrone = false })
		end
	end
end)

workspace:GetAttributeChangedSignal("HordeActive"):Connect(function()
	if #deployedPlayers() == 0 then return end
	local now = os.clock()
	if now - lastHordeLine < 12 then return end
	local narr = pickAutoNarrator()
	if workspace:GetAttribute("HordeActive") == true then
		lastHordeLine = now
		if narr == "oracle" then
			speak({ narrator = "oracle", text = pick("o_hStart", ORACLE_LINES.hordeStart), banner = "88.8 · HORDE APPROACHING", mood = "oracle", urgent = true, showDrone = true })
		else
			speak({ narrator = "overseer", text = pick("hStart", LINES.hordeStart), banner = "121.5 · HORDE INBOUND", mood = "alert", urgent = true, showDrone = true })
		end
	else
		lastHordeLine = now
		if narr == "oracle" then
			speak({ narrator = "oracle", text = pick("o_hClear", ORACLE_LINES.hordeCleared), banner = "88.8 · STREET PURIFIED", mood = "blessing", urgent = false, showDrone = false })
		else
			speak({ narrator = "overseer", text = pick("hClear", LINES.hordeCleared), banner = "121.5 · WAVE CLEARED", mood = "amused", urgent = false, showDrone = false })
		end
	end
end)

workspace:GetAttributeChangedSignal("WardEvent"):Connect(function()
	local ev = workspace:GetAttribute("WardEvent")
	if not ev or #deployedPlayers() == 0 then return end
	local key = tostring(ev):upper()
	local narr = pickAutoNarrator()
	if key == "BLACKOUT" then
		if narr == "oracle" then
			speak({ narrator = "oracle", text = pick("o_blackout", ORACLE_LINES.blackout), banner = "88.8 · WARD BLACKOUT", mood = "oracle", urgent = true, showDrone = true })
		else
			speak({ narrator = "overseer", text = pick("blackout", LINES.blackout), banner = "121.5 · BLACKOUT", mood = "amused", urgent = true, showDrone = true })
		end
	elseif key == "FOG" then
		if narr == "oracle" then
			speak({ narrator = "oracle", text = pick("o_fog", ORACLE_LINES.fog), banner = "88.8 · SPIRIT MIST", mood = "oracle", urgent = true, showDrone = true })
		else
			speak({ narrator = "overseer", text = pick("fog", LINES.fog), banner = "121.5 · KEGARE FOG", mood = "smug", urgent = true, showDrone = true })
		end
	elseif key == "BOUNTY" then
		if narr == "oracle" then
			speak({ narrator = "oracle", text = pick("o_bounty", ORACLE_LINES.bounty), banner = "88.8 · PURIFY BOUNTY", mood = "blessing", urgent = true, showDrone = true })
		else
			speak({ narrator = "overseer", text = pick("bounty", LINES.bounty), banner = "121.5 · BOUNTY", mood = "alert", urgent = true, showDrone = true })
		end
	elseif key == "SUPPLY" then
		if narr == "oracle" then
			speak({ narrator = "oracle", text = pick("o_supply", ORACLE_LINES.supply), banner = "88.8 · SUPPLY DROP", mood = "blessing", urgent = false, showDrone = false })
		else
			speak({ narrator = "overseer", text = pick("supply", LINES.supply), banner = "121.5 · SUPPLY BAIT", mood = "smug", urgent = false, showDrone = false })
		end
	end
end)

workspace:GetAttributeChangedSignal("GunshipBusy"):Connect(function()
	if workspace:GetAttribute("GunshipBusy") == true and #deployedPlayers() > 0 then
		speak({ text = pick("gunship", LINES.gunship), banner = "121.5 · AIRSPACE INTRUSION", mood = "annoyed", urgent = true, showDrone = true })
	end
end)

task.spawn(function()
	local ep = workspace:WaitForChild("ExtractionPoints", 15)
	if not ep then return end
	local function watchPoint(pt)
		pt:GetAttributeChangedSignal("State"):Connect(function()
			if pt:GetAttribute("State") == "Calling" then
				local caller = tostring(pt:GetAttribute("CalledBy") or "survivor")
				speak({
					text = (pick("extract", LINES.extraction)):format(caller),
					banner = "121.5 · EXTRACTION SIGNAL",
					mood = "alert",
					urgent = true,
					showDrone = true,
				})
			end
		end)
	end
	for _, pt in ipairs(ep:GetChildren()) do watchPoint(pt) end
	ep.ChildAdded:Connect(watchPoint)
end)

local function pickArrivalLine(p)
	local name = p.DisplayName
	local lastExit = p:GetAttribute("LastExit")
	if lastExit == "death" then
		return (pick("retDead", LINES.arriveReturningDead)):format(name)
	elseif lastExit == "extract" and rng:NextNumber() < 0.55 then
		return (pick("retExt", LINES.arriveReturningExtract)):format(name)
	end
	local role = tostring(p:GetAttribute("Role") or ""):lower()
	local cls  = tostring(p:GetAttribute("RoleClass") or ""):lower()
	if role:find("command") then return (pick("rCmd", LINES.arriveCommand)):format(name)
	elseif role:find("officer") then return (pick("rOff", LINES.arriveOfficer)):format(name)
	elseif role:find("medic") then return (pick("rMed", LINES.arriveMedic)):format(name)
	elseif role:find("shrine") or role:find("maiden") then return (pick("rMiko", LINES.arriveShrineMaiden)):format(name)
	elseif role:find("talisman") then return (pick("rTal", LINES.arriveTalisman)):format(name)
	elseif role:find("exorcist") then return (pick("rExo", LINES.arriveExorcist)):format(name)
	elseif role:find("martial") then return (pick("rMart", LINES.arriveMartial)):format(name)
	elseif role:find("doctor") then return (pick("rDoc", LINES.arriveDoctor)):format(name)
	elseif role:find("engineer") then return (pick("rEng", LINES.arriveEngineer)):format(name)
	elseif cls:find("soldier") then return (pick("arrSol", LINES.arriveSoldier)):format(name)
	elseif cls:find("devil") or cls:find("cleanser") then return (pick("arrDev", LINES.arriveCleanser)):format(name)
	else return (pick("arrCiv", LINES.arriveCivilian)):format(name) end
end

local function hookPlayer(p)
	p:GetAttributeChangedSignal("InGame"):Connect(function()
		if p:GetAttribute("InGame") == true and not greeted[p] then
			greeted[p] = true
			announced5Min[p], announcedRich[p], announcedKeg[p], wasDowned[p], wasLowHp[p] = nil, nil, nil, nil, nil
			queryCount[p] = 0
			killState[p] = { lastKills = tonumber(p:GetAttribute("Kills")) or 0, streak = 0, streakAt = 0, nextMilestone = 20 }
			task.delay(6.5, function()
				if not p.Parent or p:GetAttribute("InGame") ~= true then return end
				if workspace:GetAttribute(PlaceConfig.MODE_ATTRIBUTE) == "Campaign" then return end
				local narr = pickAutoNarrator()
				if narr == "oracle" then
					speak({
						narrator = "oracle",
						targetPlayer = p,
						text = (pick("o_arr", ORACLE_LINES.arrive)):format(p.DisplayName),
						banner = "88.8 MHz · ORACLE KAGURA",
						mood = "oracle",
						urgent = true,
						showDrone = true,
					})
				else
					speak({
						narrator = "overseer",
						targetPlayer = p,
						text = pickArrivalLine(p),
						banner = "121.5 MHz · WELCOME TO SHIMOKAWA",
						mood = "smug",
						urgent = true,
						showDrone = true,
					})
				end
			end)
		elseif p:GetAttribute("InGame") ~= true then
			greeted[p], campTrack[p], wasDowned[p], wasLowHp[p] = nil, nil, nil, nil
		end
	end)

	p:GetAttributeChangedSignal("Downed"):Connect(function()
		if p:GetAttribute("InGame") ~= true then return end
		if p:GetAttribute("Downed") == true then
			wasDowned[p] = true
			speak({ text = (pick("downed", LINES.downed)):format(p.DisplayName), banner = "121.5 · SURVIVOR DOWN", mood = "amused", urgent = true, showDrone = true })
		elseif wasDowned[p] and p:GetAttribute("IsDead") ~= true then
			wasDowned[p] = nil
			speak({ targetPlayer = p, text = (pick("revived", LINES.revived)):format(p.DisplayName), banner = "121.5 · BACK ONLINE", mood = "smug", urgent = false, showDrone = false })
		end
	end)

	p:GetAttributeChangedSignal("IsDead"):Connect(function()
		if p:GetAttribute("IsDead") == true then
			wasDowned[p] = nil
			speak({
				targetPlayer = p,
				text = (pick("died", LINES.died)):format(p.DisplayName),
				banner = "121.5 · SIGNAL LOST",
				mood = "smug",
				urgent = true,
				showDrone = false,
			})
		end
	end)

	p:GetAttributeChangedSignal("Mode"):Connect(function()
		if p:GetAttribute("Mode") == "Extracted" then
			speak({
				targetPlayer = p,
				text = (pick("extracted", LINES.extracted)):format(p.DisplayName, carriedValue(p)),
				banner = "121.5 · EXTRACTED",
				mood = "amused",
				urgent = true,
				showDrone = false,
			})
		end
	end)

	p:GetAttributeChangedSignal("Kills"):Connect(function()
		if p:GetAttribute("InGame") ~= true then return end
		local k = tonumber(p:GetAttribute("Kills")) or 0
		local st = killState[p]
		if not st then
			st = { lastKills = k, streak = 0, streakAt = 0, nextMilestone = 20 }
			killState[p] = st
			return
		end
		local diff = k - st.lastKills
		st.lastKills = k
		if diff <= 0 then return end

		local now = os.clock()
		if now - st.streakAt <= 18 then
			st.streak += diff
		else
			st.streak = diff
		end
		st.streakAt = now

		if k >= st.nextMilestone then
			local m = st.nextMilestone
			st.nextMilestone += 20
			local bank = (m >= 40) and LINES.milestone40 or LINES.milestone20
			speak({
				targetPlayer = p,
				text = (pick("ms" .. m, bank)):format(p.DisplayName),
				banner = ("121.5 · %d KILLS"):format(m),
				mood = "amused",
				urgent = false,
				showDrone = true,
			})
		elseif st.streak >= 5 then
			st.streak = 0
			speak({
				targetPlayer = p,
				text = (pick("mKill", LINES.multiKill)):format(p.DisplayName),
				banner = "121.5 · KILLING SPREE",
				mood = "amused",
				urgent = false,
				showDrone = false,
			})
		end
	end)

	p:GetAttributeChangedSignal("Kegare"):Connect(function()
		if p:GetAttribute("InGame") ~= true or announcedKeg[p] then return end
		local keg = tonumber(p:GetAttribute("Kegare")) or 0
		if keg >= 6 then
			announcedKeg[p] = true
			speak({
				targetPlayer = p,
				text = (pick("keg", LINES.highKegare)):format(p.DisplayName),
				banner = "121.5 · KEGARE SPIKE",
				mood = "smug",
				urgent = false,
				showDrone = false,
			})
		end
	end)
end

for _, p in ipairs(Players:GetPlayers()) do hookPlayer(p) end
Players.PlayerAdded:Connect(hookPlayer)
Players.PlayerRemoving:Connect(function(p)
	greeted[p], wasDowned[p], wasLowHp[p], queryAt[p], queryCount[p], campTrack[p], killState[p], announced5Min[p], announcedRich[p], announcedKeg[p] =
		nil, nil, nil, nil, nil, nil, nil, nil, nil, nil
end)

-- Special Hostile NPC & Rallied Ally NPC intro watchers (Zero-touch!)
task.spawn(function()
	local enemies = workspace:WaitForChild("Enemies", 15)
	if not enemies then return end
	local lastEnemyIntro = {} -- type -> os.clock()
	enemies.ChildAdded:Connect(function(m)
		if not m:IsA("Model") then return end
		task.delay(0.35, function()
			if not m.Parent then return end
			local isYomi = m:GetAttribute("Yomigaeri") == true
			local typeVal = m:FindFirstChild("EnemyType") or m:FindFirstChild("Type")
			local tvStr = (typeVal and typeVal:IsA("StringValue")) and typeVal.Value or ""
			local tAttr = table.concat({
				tostring(m:GetAttribute("EnemyType") or ""),
				tostring(m:GetAttribute("Type") or ""),
				tvStr,
				m.Name,
			}, " ")
			local low = tAttr:lower()
			local key, bank, banner = nil, nil, nil
			if isYomi or low:find("yomigaeri") then
				key, bank, banner = "Yomigaeri", LINES.enemyYomigaeri, "121.5 · YOMIGAERI RISING"
			elseif low:find("tank") or low:find("brute") then
				key, bank, banner = "Tank", LINES.enemyTank, "121.5 · BRUTE INBOUND"
			elseif low:find("screamer") then
				key, bank, banner = "Screamer", LINES.enemyScreamer, "121.5 · SCREAMER SPOTTED"
			elseif low:find("spitter") or low:find("gaki") then
				key, bank, banner = "Spitter", LINES.enemySpitter, "121.5 · SPITTER SPOTTED"
			elseif low:find("crawler") then
				key, bank, banner = "Crawler", LINES.enemyCrawler, "121.5 · WATCH YOUR FEET"
			end
			if not key then return end
			local now = os.clock()
			if now - (lastEnemyIntro[key] or 0) < 55 then return end

			local pos = m.PrimaryPart and m.PrimaryPart.Position or (m:FindFirstChild("HumanoidRootPart") and m.HumanoidRootPart.Position)
			if not pos then return end
			local nearP = nil
			for _, e in ipairs(deployedPlayers()) do
				if (e.root.Position - pos).Magnitude <= 125 then nearP = e.player break end
			end
			if not nearP then return end

			lastEnemyIntro[key] = now
			speak({
				targetPlayer = nearP,
				text = (pick("e_" .. key, bank)):format(nearP.DisplayName),
				banner = banner,
				mood = "alert",
				urgent = false,
				showDrone = (key == "Tank" or key == "Yomigaeri"),
				dronePos = pos,
			})
		end)
	end)
end)

task.spawn(function()
	local allies = workspace:WaitForChild("Allies", 15)
	if not allies then return end
	local lastRallyLine = 0
	allies.ChildAdded:Connect(function(m)
		if not m:IsA("Model") then return end
		task.delay(0.4, function()
			if not m.Parent then return end
			local cs = tostring(m:GetAttribute("Callsign") or m.Name):upper()
			if not cs:find("RALLY") and not m:GetAttribute("SummonedFriend") then return end
			local now = os.clock()
			if now - lastRallyLine < 45 then return end
			local list = deployedPlayers()
			if #list == 0 then return end
			lastRallyLine = now
			speak({
				text = (pick("alliesR", LINES.alliesRallied)):format(list[1].player.DisplayName),
				banner = "121.5 · SQUAD REINFORCEMENTS",
				mood = "amused",
				urgent = false,
				showDrone = false,
			})
		end)
	end)
end)

-- Far Far West Easter Egg: Shooting the Broadcaster Drone or a WardScreen billboard
task.spawn(function()
	local gh = ServerStorage:WaitForChild("GameHooks", 15)
	local ws = gh and gh:WaitForChild("WorldShot", 15)
	if not ws or not ws:IsA("BindableEvent") then return end
	ws.Event:Connect(function(shooter, hitPart)
		if not shooter or not hitPart then return end
		local now = os.clock()
		if now - lastShotQuip < 7 then return end

		if hitPart:GetAttribute("OverseerTarget") == "drone" then
			lastShotQuip = now
			if activeDrone and activeDrone.rig then activeDrone.rig:flashGlitch(0.3) end
			despawnDrone(true)
			speak({
				targetPlayer = shooter,
				text = (pick("droneShot", LINES.droneShot)):format(shooter.DisplayName),
				banner = "121.5 · SIGNAL INTERRUPTED",
				mood = "annoyed",
				urgent = true,
				showDrone = false,
			})
			return
		end

		for _, child in ipairs(hitPart:GetChildren()) do
			if child:IsA("SurfaceGui") and CollectionService:HasTag(child, "WardScreen") then
				lastShotQuip = now
				speak({
					targetPlayer = shooter,
					text = (pick("screenShot", LINES.screenShot)):format(shooter.DisplayName),
					banner = "121.5 · PROPERTY DAMAGE",
					mood = "annoyed",
					urgent = true,
					showDrone = false,
				})
				return
			end
		end
	end)
end)

-- Background Living-Director Pulse -------------------------------------------
task.spawn(function()
	while true do
		task.wait(5)
		local list = deployedPlayers()
		local cnt = #list
		if cnt == 0 then
			prevSquadCnt = 0
			continue
		end
		local now = os.clock()
		local serverNow = workspace:GetServerTimeNow()
		local phase = workspace:GetAttribute("DirectorPhase")

		if prevSquadCnt == 1 and cnt >= 2 then
			speak({ text = pick("sqJoin", LINES.squadJoined), banner = "121.5 · NEW CAST MEMBER", mood = "amused", showDrone = false })
		end
		prevSquadCnt = cnt

		for _, e in ipairs(list) do
			local p, root = e.player, e.root

			local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 and p:GetAttribute("Downed") ~= true then
				local hpFrac = hum.Health / math.max(1, hum.MaxHealth)
				if hpFrac <= 0.22 and not wasLowHp[p] then
					wasLowHp[p] = true
					speak({
						targetPlayer = p,
						text = (pick("lowHp", LINES.lowHp)):format(p.DisplayName),
						banner = "121.5 · CRITICAL VITALS",
						mood = "alert",
						urgent = false,
						showDrone = false,
					})
				elseif hpFrac >= 0.62 and wasLowHp[p] then
					wasLowHp[p] = nil
					speak({
						targetPlayer = p,
						text = (pick("clutch", LINES.clutchHeal)):format(p.DisplayName),
						banner = "121.5 · CLUTCH RECOVERY",
						mood = "amused",
						urgent = false,
						showDrone = false,
					})
				end

				if cnt == 1 and canUseActivePowers() and hpFrac < 0.30 and now - lastAllyAct >= IRONIC_ALLY_COOLDOWN then
					triggerIronicAlly(p, root)
				end
			end

			local endsAt = p:GetAttribute("RaidEndsAt")
			if type(endsAt) == "number" and not announced5Min[p] then
				local left = endsAt - serverNow
				if left > 30 and left <= 300 then
					announced5Min[p] = true
					local text, banner = buildObjectiveReport(p, false)
					speak({ targetPlayer = p, text = text, banner = banner, mood = "alert", urgent = true, showDrone = true })
				end
			end

			if not announcedRich[p] then
				local yen = carriedValue(p)
				if yen >= 2500 then
					announcedRich[p] = true
					speak({
						targetPlayer = p,
						text = ("%d yen in your pack, %s? Bold of you to assume you're making the truck."):format(yen, p.DisplayName),
						banner = "121.5 · HIGH STAKES",
						mood = "smug",
						urgent = false,
						showDrone = true,
					})
				end
			end

			if canUseActivePowers() and phase == "BuildUp" and p:GetAttribute("Downed") ~= true then
				local tr = campTrack[p]
				if not tr or (root.Position - tr.anchor).Magnitude > CAMP_RADIUS then
					campTrack[p] = { anchor = root.Position, since = now }
				elseif now - tr.since >= CAMP_TIME_LIMIT and now - lastCampAct >= ANTI_CAMP_COOLDOWN then
					campTrack[p] = { anchor = root.Position, since = now }
					triggerAntiCampPack(p, root)
				end
			end
		end

		if canUseActivePowers() and now - lastWeatherAt >= WEATHER_COOLDOWN then
			triggerOverseerWeather()
		elseif now - lastAnySpeech >= IDLE_BANTER_AFTER and (workspace:GetAttribute("DirectorIntensity") or 0) < 25 then
			if workspace:GetAttribute(PlaceConfig.MODE_ATTRIBUTE) ~= "Campaign" and now - lastBanterAt >= 180 and rng:NextNumber() < 0.35 then
				lastBanterAt = now
				local pair = DUAL_BANTER[rng:NextInteger(1, #DUAL_BANTER)]
				playExchange({
					{ narr = pair.a.narr, banner = pair.a.banner, mood = pair.a.mood, text = pair.a.text, showDrone = false },
					{ narr = pair.b.narr, banner = pair.b.banner, mood = pair.b.mood, text = pair.b.text, delay = 5.2, showDrone = false },
				})
			elseif cnt == 1 and rng:NextNumber() < 0.35 then
				speak({
					narrator = "overseer",
					targetPlayer = list[1].player,
					text = (pick("soloIdle", LINES.soloIdle)):format(list[1].player.DisplayName),
					banner = "121.5 · NIGHT WATCH",
					mood = "smug",
					showDrone = false,
				})
			else
				local narr = pickAutoNarrator()
				if narr == "oracle" then
					speak({
						narrator = "oracle",
						text = pick("o_ambIdle", ORACLE_LINES.ambientIdle),
						banner = "88.8 · SHRINE WHISPER",
						mood = "oracle",
						showDrone = false,
					})
				else
					speak({
						narrator = "overseer",
						text = pick("ambIdle", LINES.ambientIdle),
						banner = "121.5 · OPEN CHANNEL",
						mood = "smug",
						showDrone = false,
					})
				end
			end
		end
	end
end)

-- Studio QA / Admin Test Hook ------------------------------------------------
local function runQaAction(cmd, p)
	local q = tostring(cmd or "status"):lower()
	local target = p or (deployedPlayers()[1] and deployedPlayers()[1].player) or Players:GetPlayers()[1]
	local root = target and target.Character and target.Character:FindFirstChild("HumanoidRootPart")
	local name = target and target.DisplayName or "survivor"
	if q == "status" or q == "objective" then
		if not target then return false, "No player" end
		local text, banner = buildObjectiveReport(target, true)
		speak({ targetPlayer = target, text = text, banner = banner, mood = "smug", urgent = true, showDrone = true })
		return true, text
	elseif q == "weather" then
		lastWeatherAt = 0
		if not isAdaptive() then workspace:SetAttribute("DirectorMode", "Adaptive") end
		local ok = triggerOverseerWeather()
		return ok, ok and "Weather shifted by 121.5" or "Weather hook skipped"
	elseif q == "hostiles" or q == "camp" then
		if not target or not root then return false, "No target character" end
		lastCampAct = 0
		local ok = triggerAntiCampPack(target, root)
		return ok, ok and "Anti-camp pack spawned" or "Spawn skipped"
	elseif q == "ally" then
		if not target or not root then return false, "No target character" end
		lastAllyAct = 0
		local ok = triggerIronicAlly(target, root)
		return ok, ok and "Ironic ally dispatched" or "Ally dispatch skipped"
	elseif q == "drone" then
		if root then manifestDroneNear(root.Position, root.Position, 20) end
		speak({
			text = "Signal one-two-one point five online. Look up, survivor — I'm watching the whole ward.",
			banner = "121.5 MHz · THE BROADCASTER",
			mood = "alert",
			urgent = true,
			showDrone = false,
		})
		return true, "Broadcaster drone manifested"
	elseif q == "shoot" then
		despawnDrone(true)
		speak({ text = (pick("droneShot", LINES.droneShot)):format(name), banner = "121.5 · SIGNAL INTERRUPTED", mood = "annoyed", urgent = true, showDrone = false })
		return true, "Shot reaction triggered"
	elseif q == "killstreak" then
		speak({ text = (pick("mKill", LINES.multiKill)):format(name), banner = "121.5 · KILLING SPREE", mood = "amused", urgent = true, showDrone = false })
		return true, "Killstreak line fired"
	elseif q == "horde" then
		speak({ text = pick("hStart", LINES.hordeStart), banner = "121.5 · HORDE INBOUND", mood = "alert", urgent = true, showDrone = true })
		return true, "Horde line fired"
	elseif q == "idle" then
		speak({ text = pick("ambIdle", LINES.ambientIdle), banner = "121.5 · OPEN CHANNEL", mood = "smug", urgent = true, showDrone = false })
		return true, "Ambient idle line fired"
	elseif q == "arrival" then
		speak({ text = target and pickArrivalLine(target) or pick("arrCiv", LINES.arriveCivilian):format(name), banner = "121.5 MHz · WELCOME", mood = "smug", urgent = true, showDrone = true })
		return true, "Class arrival line fired"
	elseif q == "brute" or q == "tank" then
		speak({ targetPlayer = target, text = (pick("e_Tank", LINES.enemyTank)):format(name), banner = "121.5 · BRUTE INBOUND", mood = "alert", urgent = true, showDrone = true })
		return true, "Brute intro fired"
	elseif q == "screamer" then
		speak({ targetPlayer = target, text = (pick("e_Screamer", LINES.enemyScreamer)):format(name), banner = "121.5 · SCREAMER SPOTTED", mood = "alert", urgent = true, showDrone = false })
		return true, "Screamer intro fired"
	elseif q == "spitter" or q == "gaki" then
		speak({ targetPlayer = target, text = (pick("e_Spitter", LINES.enemySpitter)):format(name), banner = "121.5 · SPITTER SPOTTED", mood = "alert", urgent = true, showDrone = false })
		return true, "Spitter intro fired"
	elseif q == "yomigaeri" then
		speak({ targetPlayer = target, text = (pick("e_Yomigaeri", LINES.enemyYomigaeri)):format(name), banner = "121.5 · YOMIGAERI RISING", mood = "alert", urgent = true, showDrone = true })
		return true, "Yomigaeri intro fired"
	elseif q == "oracle" then
		if root then manifestDroneNear(root.Position, root.Position, 20, "oracle") end
		speak({
			narrator = "oracle",
			text = (pick("o_arr", ORACLE_LINES.arrive)):format(name),
			banner = "88.8 MHz · ORACLE KAGURA",
			mood = "oracle",
			urgent = true,
			bypassCooldown = true,
			showDrone = false,
		})
		return true, "Oracle Kagura manifested"
	elseif q == "banter" then
		local pair = DUAL_BANTER[rng:NextInteger(1, #DUAL_BANTER)]
		playExchange({
			{ narr = pair.a.narr, banner = pair.a.banner, mood = pair.a.mood, text = pair.a.text, force = true },
			{ narr = pair.b.narr, banner = pair.b.banner, mood = pair.b.mood, text = pair.b.text, delay = 4.6, force = true },
		})
		return true, "Dual-narrator banter triggered"
	elseif q == "rally" then
		speak({ text = (pick("alliesR", LINES.alliesRallied)):format(name), banner = "121.5 · SQUAD REINFORCEMENTS", mood = "amused", urgent = true, showDrone = false })
		return true, "Allied squad reaction fired"
	end
	return false, "Unknown cmd (status | weather | hostiles | ally | drone | oracle | banter | shoot | killstreak | horde | idle | arrival | brute | screamer | spitter | yomigaeri | rally)"
end

_G.TLN_NarratorSpeak = function(opts)
	if type(opts) ~= "table" then return false end
	opts.bypassCooldown = true
	opts.urgent = true
	return speak(opts)
end
_G.TLN_NarratorExchange = playExchange

_G.TLN_Overseer = { speak = speak, exchange = playExchange, test = runQaAction, lineCount = function()
	local n = 0
	for _, list in pairs(LINES) do n += #list end
	for _, list in pairs(ORACLE_LINES) do n += #list end
	return n
end }

task.spawn(function()
	local gh = ServerStorage:FindFirstChild("GameHooks")
	if not gh then return end
	local fn = gh:FindFirstChild("OverseerTest") or Instance.new("BindableFunction")
	fn.Name = "OverseerTest"
	fn.OnInvoke = function(cmd, p) return runQaAction(cmd, p) end
	fn.Parent = gh
end)

print("[OverseerService] SIGNAL 121.5 — THE BROADCASTER active (expanded 160+ lines, zero-touch observer + Adaptive living director)")
