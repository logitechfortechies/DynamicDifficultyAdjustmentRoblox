--!nocheck
-- HighwayAudioController (StarterPlayerScripts/HighwayAudioController.client.lua)
-- Adaptive Pure Traditional Japanese Wagakki OST + Diegetic HMV Cab Audio for TOKOYO DEATH HIGHWAY.
-- Priority stack:
--   Downed (20s) > Extraction (60s) > BarrierZero (16) > Boss (05/06) > Waystation (15)
--   > BloodMoon Pursuit (14) > Highway Cruise (12) > Roadside Scavenge (13)
--
-- Also drives automatic Cab Interior Low-Pass Muffling when seated inside the enclosed HMV cab
-- vs. crisp exterior sound on the roof M2 turret / rear benches / on foot, plus diegetic SFX!

local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local SoundService      = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HG      = ReplicatedStorage:WaitForChild("HorrorGame", 10)
local Modules = HG and HG:WaitForChild("Modules", 8)
local PlaceConfig = Modules and require(Modules:WaitForChild("PlaceConfig", 8))
if PlaceConfig and PlaceConfig.matchMode() ~= "Endless" and workspace:GetAttribute("PlaceMode") ~= "Endless" then
	return
end

local player  = Players.LocalPlayer
local Remotes = HG:WaitForChild("Remotes")
local sfxRem  = Remotes:WaitForChild("HighwaySfx", 15)

-- All 5 Pure Traditional Japanese Wagakki OSTs (uploaded & approved via Open Cloud!)
local HIGHWAY_OST = {
	cruise       = "rbxassetid://128376511617507", -- 12_tdh_midnight_expressway.mp3
	scavenge     = "rbxassetid://91437062775935",  -- 13_tdh_dead_konbini_scavenge.mp3
	pursuit      = "rbxassetid://78903420659552",  -- 14_tdh_bloodmoon_pursuit.mp3
	waystation   = "rbxassetid://87874885831031",  -- 15_tdh_shrine_waystation.mp3
	barrier_zero = "rbxassetid://74459890182970",  -- 16_tdh_barrier_zero_80km.mp3
	-- Already uploaded Pure Wagakki tracks (reused seamlessly!):
	explore_fb   = "rbxassetid://125545614325023",
	interior_fb  = "rbxassetid://94709873493067",
	combat_fb    = "rbxassetid://113651097168909",
	calm_fb      = "rbxassetid://93542026760987",
	boss_shogun  = "rbxassetid://132921131234017",
	boss_tengu   = "rbxassetid://128628819487897",
	extraction   = "rbxassetid://123305745766135",
	downed       = "rbxassetid://93869850303733",
}

local function pick(primary, fallback)
	return (type(primary) == "string" and primary ~= "") and primary or fallback
end

local masterGroup = SoundService:WaitForChild("TLN_Master", 10)
local musicGroup = masterGroup and masterGroup:FindFirstChild("TLN_Music") -- (Jan 2 2027) Settings > Music
if masterGroup and not musicGroup then musicGroup = Instance.new("SoundGroup") musicGroup.Name = "TLN_Music" musicGroup.Parent = masterGroup end
local Ost = require(Modules:WaitForChild("Ost"))
local radio = Ost.radio(musicGroup, 0.42, "TruckRadio") -- the radio of the truck: it hangs on the truck, you hear it when you stand beside it too
local radioOn = false
local function truckOf()
	local v = workspace:FindFirstChild("Vehicles")
	local m = v and v:FindFirstChild("TLN_HMV")
	return m and (m:FindFirstChild("Chassis") or m.PrimaryPart)
end
local cabGroup = SoundService:FindFirstChild("TLN_HighwayWorld") or Instance.new("SoundGroup")
cabGroup.Name = "TLN_HighwayWorld"
cabGroup.Parent = masterGroup or SoundService

local cabEQ = cabGroup:FindFirstChild("CabMuffle") or Instance.new("EqualizerSoundEffect")
cabEQ.Name = "CabMuffle"
cabEQ.LowGain = 0
cabEQ.MidGain = 0
cabEQ.HighGain = 0
cabEQ.Parent = cabGroup

local folder = SoundService:FindFirstChild("TLN_HighwayAudio") or Instance.new("Folder")
folder.Name = "TLN_HighwayAudio"
folder.Parent = SoundService

local DEFS = {
	cruise       = { id = pick(HIGHWAY_OST.cruise,       HIGHWAY_OST.explore_fb),  vol = 0.34, looped = true },
	scavenge     = { id = pick(HIGHWAY_OST.scavenge,     HIGHWAY_OST.interior_fb), vol = 0.32, looped = true },
	pursuit      = { id = pick(HIGHWAY_OST.pursuit,      HIGHWAY_OST.combat_fb),   vol = 0.40, looped = true, fast = true },
	waystation   = { id = pick(HIGHWAY_OST.waystation,   HIGHWAY_OST.calm_fb),     vol = 0.34, looped = true },
	barrier_zero = { id = pick(HIGHWAY_OST.barrier_zero, HIGHWAY_OST.boss_shogun), vol = 0.44, looped = true, fast = true },
	boss_shogun  = { id = HIGHWAY_OST.boss_shogun, vol = 0.42, looped = true, fast = true },
	boss_tengu   = { id = HIGHWAY_OST.boss_tengu,  vol = 0.42, looped = true, fast = true },
	extraction   = { id = HIGHWAY_OST.extraction,  vol = 0.44, looped = false, fast = true },
	downed       = { id = HIGHWAY_OST.downed,      vol = 0.46, looped = false, fast = true },
}

local tracks = {}
for k, def in pairs(DEFS) do
	local s = Instance.new("Sound")
	s.Name = "TDH_" .. k
	s.SoundId = def.id
	s.Looped = def.looped
	s.Volume = 0
	s.SoundGroup = musicGroup
	s.Parent = folder
	tracks[k] = { sound = s, base = def.vol, looped = def.looped, fast = def.fast == true }
end

-- Diegetic SFX (all 7 custom-rendered Tokoyo Death Highway SFX uploaded & approved!)
local SFX_IDS = {
	weld         = "rbxassetid://129780089049533",
	fuel_pour    = "rbxassetid://101313030822596",
	spirit_fuel  = "rbxassetid://114391272883085",
	engine_stall = "rbxassetid://120776142071428",
	bonsho_toll  = "rbxassetid://130923209371537",
	extract_bell = "rbxassetid://99156209545296",
}

-- Continuous RPM-pitched HMV Diesel Engine & Spirit Fuel Overdrive Loops!
local engineLoop = Instance.new("Sound")
engineLoop.Name = "TDH_EngineCruiseLoop"
engineLoop.SoundId = "rbxassetid://81438820552783"
engineLoop.Looped = true
engineLoop.Volume = 0
engineLoop.SoundGroup = cabGroup
engineLoop.Parent = folder
engineLoop:Play()

local spiritHumLoop = Instance.new("Sound")
spiritHumLoop.Name = "TDH_SpiritFuelHum"
spiritHumLoop.SoundId = "rbxassetid://114391272883085"
spiritHumLoop.Looped = true
spiritHumLoop.Volume = 0
spiritHumLoop.SoundGroup = cabGroup
spiritHumLoop.Parent = folder
spiritHumLoop:Play()

if sfxRem then
	sfxRem.OnClientEvent:Connect(function(kind, pos)
		local id = SFX_IDS[kind]
		if not id then return end
		local s = Instance.new("Sound")
		s.SoundId = id
		s.Volume = (kind == "bonsho_toll" or kind == "extract_bell") and 0.65 or 0.45
		s.PlaybackSpeed = (kind == "bonsho_toll") and 0.65 or ((kind == "engine_stall") and 0.72 or 1.0)
		s.SoundGroup = cabGroup
		s.Parent = folder
		s:Play()
		game:GetService("Debris"):AddItem(s, 6)
	end)
end

-- Helper: enclosed HMV seats get warm cab low-pass muffling; roof turret/benches stay crisp!
local ENCLOSED_SEATS = { DriveSeat = true, Passenger = true, RearL = true, RearR = true }

local function pickActiveTrack()
	local char = player.Character
	if char and char:GetAttribute("Downed") == true then return "downed" end
	if workspace:GetAttribute("Highway_Extracting") == true then
		local hState = tostring(workspace:GetAttribute("Highway_HeliState") or "Inbound")
		if hState ~= "Departing" then return "extraction" end
	end
	if workspace:GetAttribute("Highway_BarrierZeroActive") == true then return "barrier_zero" end

	local bossHot = (workspace:GetAttribute("WardBossActive") == true) or (tostring(workspace:GetAttribute("ActiveBoss") or "") ~= "")
	if bossHot then
		local bid = tostring(workspace:GetAttribute("WardBossId") or workspace:GetAttribute("ActiveBoss") or "")
		if bid:lower():find("tengu") then return "boss_tengu" end
		return "boss_shogun"
	end

	if workspace:GetAttribute("Highway_InWaystation") == true then return "waystation" end
	if workspace:GetAttribute("Highway_PursuitActive") == true then return "pursuit" end

	local speed = tonumber(workspace:GetAttribute("HMV_Speed")) or 0
	local stalled = workspace:GetAttribute("HMV_Stalled") == true
	if speed >= 8 and not stalled then
		return "cruise"
	end
	return "scavenge"
end

local lastKey = nil
RunService.RenderStepped:Connect(function(dt)
	local activeKey = pickActiveTrack()
	do -- the radio plays once the engine has run, and goes down when it gets serious
		local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local riding = h ~= nil and h.SeatPart ~= nil
		local dead = workspace:GetAttribute("HMV_Stalled") == true
		if (tonumber(workspace:GetAttribute("HMV_Speed")) or 0) >= 8 then radioOn = true end
		if dead then radioOn = false end
		local calm = activeKey == "cruise" or activeKey == "scavenge"
		local part = radioOn and truckOf() or nil
		local list, age = Ost.road(tonumber(workspace:GetAttribute("Loop_N")) or 1)
		radio:step(dt, part and (not calm and 0.2 or riding and 1 or 0.6) or 0, part, list, age)
		if calm and riding and part then activeKey = "radio" end
	end

	-- Reset non-looping exact-duration cues (extraction 60s, downed 20s) when freshly triggered
	if activeKey ~= lastKey then
		local t = tracks[activeKey]
		if t and not t.looped then
			t.sound.TimePosition = 0
			t.sound:Play()
		end
		lastKey = activeKey
	end

	for k, entry in pairs(tracks) do
		local want = (k == activeKey) and entry.base or 0
		if want > 0.005 and not entry.sound.IsPlaying and entry.looped then
			entry.sound:Play()
		end
		local rate = entry.fast and 3.8 or 1.35
		entry.sound.Volume += (want - entry.sound.Volume) * math.min(1, dt * rate)
		if want == 0 and entry.sound.Volume < 0.004 and entry.sound.IsPlaying then
			entry.sound:Stop()
		end
	end

	-- Smooth Cab Interior Muffling EQ when inside enclosed HMV seats
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	local insideCab = seat ~= nil and ENCLOSED_SEATS[seat.Name] == true
	local targetHi = insideCab and -14 or 0
	local targetMid = insideCab and -4 or 0
	cabEQ.HighGain += (targetHi - cabEQ.HighGain) * math.min(1, dt * 6)
	cabEQ.MidGain  += (targetMid - cabEQ.MidGain) * math.min(1, dt * 6)

	-- RPM-pitched HMV Diesel Engine & Spirit Fuel Hum loops when seated on or near HMV
	local hmvSpeed = tonumber(workspace:GetAttribute("HMV_Speed")) or 0
	local stalled = workspace:GetAttribute("HMV_Stalled") == true
	local spiritOn = workspace:GetAttribute("HMV_SpiritActive") == true
	local seatedInConvoy = (seat ~= nil)
	local targetEngVol = (seatedInConvoy and not stalled) and math.clamp(0.10 + (hmvSpeed / 70) * 0.22, 0.10, 0.34) or 0
	local truck = _G.TLN_TRUCK -- (Dec 22) VehicleClient: the real revs, 0 to 1
	local targetEngPitch = truck and 0.8 + truck.rpm * 0.7 or math.clamp(0.84 + (hmvSpeed / 85) * 0.52, 0.84, 1.42)
	engineLoop.Volume += (targetEngVol - engineLoop.Volume) * math.min(1, dt * 4)
	engineLoop.PlaybackSpeed += (targetEngPitch - engineLoop.PlaybackSpeed) * math.min(1, dt * 5)

	local targetSpiritVol = (seatedInConvoy and spiritOn and not stalled) and 0.24 or 0
	spiritHumLoop.Volume += (targetSpiritVol - spiritHumLoop.Volume) * math.min(1, dt * 4)
end)

-- (music 1) Jan 2 2027
