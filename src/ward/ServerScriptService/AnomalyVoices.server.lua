-- AnomalyVoices (server, match places)
-- Archetype-aware spatial vocals for every anomaly in Workspace.Enemies using
-- verified ProSoundEffects horror/creature audio banks (replaces the old single
-- RE4 baseplate grunt):
--   * Standard (Ganado / Runner / Soldier): deep breathing & guttural mumbling
--     when idle, varied snarls & human-generated roars while hunting/horde,
--     snappy pain grunts on hit, death rattle on collapse
--   * Tank / Brute: booming giant-monster roars & low rumbles
--   * Screamer (Onryo): high eerie breath & chilling screeches
--   * Spitter (Gaki): wet spider belch/hiss/snarl & gurgling choke
--   * Crawler (Haiyori): raspy feral stutters & hisses
--   * Yomigaeri: low guttural cursed snarls & roars
-- Throttled cleanly (MAX_STARTS_PER_SEC = 3, per-zombie no-repeat) so hordes
-- sound layered and terrifying without clipping spam.

if not require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("PlaceConfig")).isMatch() then return end

local Players = game:GetService("Players")
local Debris  = game:GetService("Debris")

local BANKS = {
	Standard = {
		moan = {
			"rbxassetid://9113984056", -- Weird Deep Monster Breathing 1
			"rbxassetid://9113984054", -- Weird Deep Monster Breathing 2
			"rbxassetid://9113983944", -- Weird Deep Monster Breathing 3
			"rbxassetid://9114628818", -- Goliath Deep Growling Voice 22 (mumbling)
			"rbxassetid://9114628321", -- Goliath Deep Growling Voice 17
			"rbxassetid://9114628620", -- Goliath Deep Growling Voice 21
			"rbxassetid://9114628113", -- Goliath Deep Growling Voice 15
			"rbxassetid://9113971531", -- Creature Deep Quiet Breathy Rumble
		},
		snarl = {
			"rbxassetid://9116966503", -- Monster Vocals 1
			"rbxassetid://9116967303", -- Monster Vocals 2
			"rbxassetid://9116966789", -- Monster Vocals 3
			"rbxassetid://9116966808", -- Monster Vocals 5
			"rbxassetid://9116967966", -- Monster Vocals 6
			"rbxassetid://9114624345", -- Goblin Growl 1 (human-generated roar)
			"rbxassetid://9114624510", -- Goblin Growl 4
			"rbxassetid://9114624343", -- Goblin Growl 2
			"rbxassetid://9114624507", -- Goblin Growl 5
			"rbxassetid://9114624768", -- Goblin Growl 7
		},
		pain = {
			"rbxassetid://9113636490", -- Bull Monster Groan 1
			"rbxassetid://9113636491", -- Bull Monster Groan 2
			"rbxassetid://9113636681", -- Bull Monster Groan 3
			"rbxassetid://9114625192", -- Goblin Stutter 2
			"rbxassetid://9114623727", -- Goblin Croak 1
			"rbxassetid://9113635074", -- Bull Goblin Snorts 9
		},
		death = {
			"rbxassetid://9113436640", -- Deep Groaning Throaty Wheeze
			"rbxassetid://9114624133", -- Gurgly Choke Call
			"rbxassetid://9114627415", -- Goliath Deep Voice 3
			"rbxassetid://9114627550", -- Goliath Deep Voice 4
		},
		pitch = { moan = {0.86, 1.08}, snarl = {0.88, 1.12}, pain = {0.95, 1.20}, death = {0.75, 0.90} },
		maxDist = 95,
	},
	Tank = {
		moan = {
			"rbxassetid://9114630030", -- Goliath Deep Growling 42
			"rbxassetid://9114629895", -- Goliath Deep Growling 40
			"rbxassetid://9113984056", -- Weird Deep Monster Breathing
		},
		snarl = {
			"rbxassetid://9113980319", -- Giant Monster Roar Growl 1
			"rbxassetid://9113980644", -- Giant Monster Roar Growl 4
			"rbxassetid://9113987603", -- Creature Vocal Giant Monster Roars 1
			"rbxassetid://9113985604", -- Creature Roar Mix
		},
		pain = {
			"rbxassetid://9113636490",
			"rbxassetid://9113636491",
			"rbxassetid://9113636681",
		},
		death = {
			"rbxassetid://9113980644",
			"rbxassetid://9113436640",
		},
		pitch = { moan = {0.72, 0.84}, snarl = {0.76, 0.90}, pain = {0.70, 0.82}, death = {0.60, 0.72} },
		maxDist = 135,
	},
	Screamer = {
		moan = {
			"rbxassetid://9113984054",
			"rbxassetid://9113983944",
			"rbxassetid://9113436640",
		},
		snarl = {
			"rbxassetid://9125478014", -- Spider Screech Attack
			"rbxassetid://9125474863", -- Creature Screech Scream 1
			"rbxassetid://9125474505", -- Creature Screech Scream 2
			"rbxassetid://9113987655", -- Huge Groan Spider Screech
		},
		pain = {
			"rbxassetid://9125474505",
			"rbxassetid://9125474229",
		},
		death = {
			"rbxassetid://9113987655",
			"rbxassetid://9125474863",
		},
		pitch = { moan = {1.18, 1.38}, snarl = {0.96, 1.15}, pain = {1.05, 1.24}, death = {0.78, 0.90} },
		maxDist = 130,
	},
	Spitter = {
		moan = {
			"rbxassetid://9113991846", -- Spider Snarl Hiss Exhale 1
			"rbxassetid://9113991963", -- Spider Snarl Hiss Exhale 2
			"rbxassetid://9114624129", -- Goblin Croak 5
		},
		snarl = {
			"rbxassetid://9125475729", -- Spider Growl Belch Hiss Snarl 1
			"rbxassetid://9125475724", -- Spider Growl Belch Hiss Snarl 2
			"rbxassetid://9125475751", -- Spider Growl Belch Hiss Snarl 3
			"rbxassetid://9113983544", -- Spiders Hiss Snarl Whippy Spit
		},
		pain = {
			"rbxassetid://9113634952", -- Bull Goblin Snorts 7
			"rbxassetid://9113635074", -- Bull Goblin Snorts 9
			"rbxassetid://9114623727", -- Goblin Croak 1
		},
		death = {
			"rbxassetid://9114624133", -- Gurgly Choke
			"rbxassetid://9125475724",
		},
		pitch = { moan = {0.88, 1.06}, snarl = {0.90, 1.10}, pain = {0.96, 1.16}, death = {0.74, 0.86} },
		maxDist = 100,
	},
	Crawler = {
		moan = {
			"rbxassetid://9113991846",
			"rbxassetid://9113971531",
			"rbxassetid://9114625205", -- Goblin Stutter 1
		},
		snarl = {
			"rbxassetid://9114625189", -- Goblin Stutter 3
			"rbxassetid://9114625192", -- Goblin Stutter 2
			"rbxassetid://9113991080", -- Spider Hiss Squawk 1
			"rbxassetid://9113983330", -- Spiders Hiss Snarl Movement
		},
		pain = {
			"rbxassetid://9114623727",
			"rbxassetid://9114625205",
		},
		death = {
			"rbxassetid://9114624133",
			"rbxassetid://9113991846",
		},
		pitch = { moan = {1.05, 1.24}, snarl = {1.02, 1.20}, pain = {1.12, 1.30}, death = {0.84, 0.96} },
		maxDist = 85,
	},
	Yomigaeri = {
		moan = {
			"rbxassetid://9114628818",
			"rbxassetid://9114630281",
			"rbxassetid://9113984056",
		},
		snarl = {
			"rbxassetid://9116967966",
			"rbxassetid://9116967076",
			"rbxassetid://9114624343",
			"rbxassetid://9114624768",
			"rbxassetid://9120040597", -- Tiger Growls Guttural Intense
		},
		pain = {
			"rbxassetid://9113636490",
			"rbxassetid://9113636491",
			"rbxassetid://9114627415",
		},
		death = {
			"rbxassetid://9113436640",
			"rbxassetid://9114624133",
		},
		pitch = { moan = {0.76, 0.90}, snarl = {0.78, 0.94}, pain = {0.80, 0.95}, death = {0.66, 0.78} },
		maxDist = 110,
	},
}

local MAX_STARTS_PER_SEC = 3 -- clean cap so hordes sound layered instead of clipping spam
local MAX_CONCURRENT_PLAYING = 7
local HUNT_STATES = { Investigate = true, Chase = true, Attack = true, Grab = true, GrabWindup = true }

local enemies = workspace:WaitForChild("Enemies", 30)
if not enemies then return end

local voices = {}   -- model -> { sound, bank, head, hum, next, lastPain, lastHealth, lastId }
local startsThisSec, secMark = 0, 0

local function resolveBank(model)
	local tv = model:FindFirstChild("Type")
	local t = (tv and tv:IsA("StringValue") and tv.Value) or model:GetAttribute("EnemyType") or ""
	if BANKS[t] then return BANKS[t] end
	local n = model.Name:lower()
	if n:find("brute") or n:find("tank") then return BANKS.Tank end
	if n:find("scream") then return BANKS.Screamer end
	if n:find("gaki") or n:find("spit") then return BANKS.Spitter end
	if n:find("crawl") then return BANKS.Crawler end
	if n:find("yomigaeri") or model:GetAttribute("Yomigaeri") == true then return BANKS.Yomigaeri end
	return BANKS.Standard
end

local function pickNoRepeat(list, lastId)
	if #list <= 1 then return list[1] end
	for _ = 1, 4 do
		local id = list[math.random(#list)]
		if id ~= lastId then return id end
	end
	return list[math.random(#list)]
end

local function randRange(pair)
	return pair[1] + math.random() * (pair[2] - pair[1])
end

local function countPlaying()
	local n = 0
	for _, v in pairs(voices) do
		if v.sound and v.sound.Parent and v.sound.IsPlaying then
			n += 1
		end
	end
	return n
end

local function canStart(force)
	local now = os.clock()
	if now - secMark >= 1 then secMark, startsThisSec = now, 0 end
	local cap = force and (MAX_STARTS_PER_SEC + 1) or MAX_STARTS_PER_SEC
	if startsThisSec >= cap then return false end
	if not force and countPlaying() >= MAX_CONCURRENT_PLAYING then return false end
	startsThisSec += 1
	return true
end

local function say(v, kind, volume, force)
	if not v.sound or not v.sound.Parent then return end
	if v.sound.IsPlaying and not force then return end
	if not canStart(force) then return end
	local list = v.bank[kind] or v.bank.moan
	local id = pickNoRepeat(list, v.lastId)
	v.lastId = id
	v.sound.SoundId = id
	v.sound.PlaybackSpeed = randRange(v.bank.pitch[kind] or {0.9, 1.1})
	v.sound.Volume = volume
	v.sound:Play()
end

local function playDeathRattle(head, bank)
	if not head or not head.Parent then return end
	if not canStart(true) then return end
	local list = bank.death or BANKS.Standard.death
	local s = Instance.new("Sound")
	s.Name = "DeathVoice"
	s.SoundId = list[math.random(#list)]
	s.PlaybackSpeed = randRange(bank.pitch.death or {0.75, 0.9})
	s.Volume = 0.72
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 7
	s.RollOffMaxDistance = bank.maxDist or 95
	s.Parent = head
	s:Play()
	Debris:AddItem(s, 5.5)
end

local function attach(model)
	if voices[model] or not model:IsA("Model") then return end
	local hum = model:FindFirstChildOfClass("Humanoid") or model:WaitForChild("Humanoid", 5)
	local head = model:FindFirstChild("Head") or model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
	if not hum or not head or not model.Parent then return end
	local bank = resolveBank(model)
	local s = Instance.new("Sound")
	s.Name = "Voice"
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 7
	s.RollOffMaxDistance = bank.maxDist or 95
	s.Volume = 0.55
	s.Parent = head
	local v = {
		sound = s,
		bank = bank,
		head = head,
		hum = hum,
		next = os.clock() + 1.5 + math.random() * 4.5,
		lastPain = 0,
		lastHealth = hum.Health,
		lastId = nil,
	}
	voices[model] = v
	-- horde runners announce themselves as they pour in (staggered so a spawn wave layers cleanly)
	if model:GetAttribute("Horde") == true then
		v.next = os.clock() + 1.8 + math.random() * 3.0
		if math.random() < 0.45 then
			say(v, "snarl", 0.78)
		end
	end
	hum.HealthChanged:Connect(function(h)
		local now = os.clock()
		if h < v.lastHealth and h > 0 and now - v.lastPain > 0.65 then
			v.lastPain = now
			say(v, "pain", 0.68, true)
			v.next = now + 2.2 + math.random() * 2.5
		end
		v.lastHealth = h
	end)
	hum.Died:Once(function()
		if v.sound and v.sound.Parent and v.sound.IsPlaying then
			v.sound:Stop()
		end
		playDeathRattle(v.head, v.bank)
		voices[model] = nil
	end)
	model.AncestryChanged:Connect(function()
		if not model:IsDescendantOf(workspace) then voices[model] = nil end
	end)
end

for _, m in ipairs(enemies:GetChildren()) do task.spawn(attach, m) end
enemies.ChildAdded:Connect(function(m) task.spawn(attach, m) end)

local function anyoneDeployed()
	for _, p in ipairs(Players:GetPlayers()) do if p:GetAttribute("InGame") == true then return true end end
	return false
end

while true do
	task.wait(0.5)
	if not anyoneDeployed() then continue end
	local now = os.clock()
	for model, v in pairs(voices) do
		if not model.Parent or not v.hum.Parent or v.hum.Health <= 0 then
			voices[model] = nil
		elseif now >= v.next then
			local state = model:GetAttribute("AIState")
			local horde = model:GetAttribute("Horde") == true
			if state == "Dead" or state == "Ragdoll" or state == "Held" or state == "Ability" then
				v.next = now + 2.5
			elseif horde then
				say(v, "snarl", 0.78)
				v.next = now + 3.2 + math.random() * 3.2
			elseif HUNT_STATES[state] then
				say(v, "snarl", 0.75)
				v.next = now + 3.6 + math.random() * 3.6
			else
				say(v, "moan", 0.48)
				v.next = now + 7.0 + math.random() * 9.0
			end
		end
	end
end
