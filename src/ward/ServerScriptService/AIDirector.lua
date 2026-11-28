-- AIDirector (ModuleScript, server, match place) - Nov 28 2026
-- An adaptive pacing director in the style of Left 4 Dead's AI Director (Booth, 2009).
-- It watches how each deployed survivor is doing and shapes what ZombieRoundDirector
-- spawns, so a raid runs in waves of tension and relief instead of a flat rate.
--
-- INPUTS, per deployed survivor (sampled every 0.5 s)
--   intensity 0-100  rises with damage taken, being downed, and anomalies within CONTACT_R studs;
--                    decays once the survivor has gone CALM_AFTER seconds without damage or contact
--   condition 0-1    0.6 x health + 0.4 x ammo (reserve rounds for the guns they carry)
--   stakes    0-1    yen value of what they carry (SellPrices), lost if they die
--   time left        RaidEndsAt: in the last LATE_RAID seconds the relax phase is halved
-- SQUAD VIEW: the highest intensity, the lowest condition, the highest stakes
--   (one survivor in trouble means the squad is in trouble).
--
-- PHASES (the build-up / peak / relax cycle)
--   BuildUp  roamers scale with condition and stakes; pressure hordes keep their timer,
--            stretched for a squad in bad shape and shortened for a strong one.
--            A squad that stays calm for CALM_LIMIT s gets the next pressure horde early.
--            Squad intensity >= PEAK_AT  -> Peak
--   Peak     the fight plays out for PEAK_HOLD s (no extra pressure hordes)  -> Relax
--   Relax    half the roamers, none drawn to survivors, no pressure hordes, for at least
--            RELAX_MIN s and until intensity < RELAX_UNTIL (at most RELAX_MAX s)  -> BuildUp
--   Noise hordes (gunfire filling the threat meter), extraction hordes and the purge are
--   the players' own doing or the raid clock, so the Director never blocks them.
--
-- MODES  "Adaptive" or "Fixed". Fixed returns neutral outputs, i.e. the game exactly as it
--   was before the Director, so raids under both can be compared. Each match server picks one
--   (ADAPTIVE_SHARE) and publishes it as workspace attribute DirectorMode.
--   Studio: workspace attribute QA_DirectorMode = "Adaptive" | "Fixed" forces one.
--
-- TELEMETRY  one record per raid (one stay in the ward, deploy -> extract / death / leave),
--   sent as AnalyticsService custom events tagged with the mode and outcome:
--     "Director Raid Minutes", "Director Avg Intensity", "Director Peaks", "Director Peak Share"
--   _G.TLN_DirectorCSV() returns this server's 5-second samples as CSV (for charts), and
--   _G.TLN_DirectorRaids() the finished raid records. The same is reachable from the command
--   bar / QA tools through ServerStorage.GameHooks.DirectorReport:Invoke() -> { state, csv, raids }.

local Players          = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService       = game:GetService("RunService")
local AnalyticsService = game:GetService("AnalyticsService")

local Modules = ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Modules")
local ServerInventory = require(Modules:WaitForChild("ServerInventory"))
local ItemRegistry    = require(Modules:WaitForChild("ItemRegistry"))
local SellPrices      = require(Modules:WaitForChild("SellPrices"))

local D = {}

-- Tuning -----------------------------------------------------------------
local ADAPTIVE_SHARE = 0.5   -- share of match servers that run Adaptive (1 = all of them)
local TICK           = 0.5
local CONTACT_R      = 20    -- studs: an anomaly this close counts as contact
local HURT_GAIN      = 110   -- intensity per full health bar lost
local DOWNED_GAIN    = 35
local CONTACT_GAIN   = 1.6   -- intensity per second per anomaly in contact (max 6 counted)
local CALM_AFTER     = 4     -- seconds without damage or contact before intensity decays
local DECAY          = 6     -- intensity per second
local PEAK_AT        = 70
local PEAK_HOLD      = 8
local RELAX_MIN, RELAX_MAX, RELAX_UNTIL = 30, 60, 30
local LATE_RAID      = 300   -- last 5 minutes before the purge: shorter relax
local CALM_LIMIT     = 75    -- seconds of build-up under CALM_LEVEL -> an early pressure horde
local CALM_LEVEL     = 20
local STAKES_FULL    = 2500  -- yen carried that counts as "everything to lose"
local SAMPLE_EVERY   = 5
local MAX_SAMPLES    = 4000

local function lerp(a, b, t) return a + (b - a) * math.clamp(t, 0, 1) end

-- State ---------------------------------------------------------------------
local mode = "Adaptive"
local phase, phaseSince = "BuildUp", os.clock()
local calmSince = os.clock()
local squad = { intensity = 0, condition = 1, stakes = 0, timeLeft = math.huge, count = 0 }
local survivors = {} -- player -> per-survivor state
local samples = {}   -- { t, mode, phase, intensity, condition, stakes, survivors }
local raids = {}     -- finished raid records
local started = false
local enemies = nil

local function setPhase(p, now)
	if phase == p then return end
	phase, phaseSince = p, now
	workspace:SetAttribute("DirectorPhase", p)
	if p == "Peak" then
		for _, s in pairs(survivors) do s.peaks += 1 end
	end
	if RunService:IsStudio() then
		print(("[AIDirector] %s -> %s  (intensity %d, condition %.2f, stakes %.2f)"):format(mode, p, squad.intensity, squad.condition, squad.stakes))
	end
end

-- Per-survivor sensing ----------------------------------------------------------
local function newRaid(p, now)
	return {
		intensity = 0, lastStress = -math.huge, prevHealth = nil,
		condition = 1, stakes = 0, lastInventory = 0,
		start = now, sum = 0, n = 0, peaks = 0, peakTime = 0, damage = 0,
	}
end

local function hookCharacter(p, char)
	local hum = char:WaitForChild("Humanoid", 10)
	if not hum then return end
	local s = survivors[p]
	if s then s.prevHealth = hum.Health; s.intensity = 0 end
	hum.HealthChanged:Connect(function(h)
		local st = survivors[p]
		if not st then return end
		local prev = st.prevHealth or h
		st.prevHealth = h
		if h < prev and hum.MaxHealth > 0 then
			local lost = (prev - h) / hum.MaxHealth
			st.intensity = math.min(100, st.intensity + lost * HURT_GAIN)
			st.damage += prev - h
			st.lastStress = os.clock()
		end
	end)
end

local function readInventory(p)
	-- condition: ammo for the guns they carry; stakes: what they'd lose
	local inv = ServerInventory.GetInventory(p)
	local bestAmmo, hasGun, value = 0, false, 0
	for _, slot in pairs(inv) do
		if type(slot) == "table" and type(slot.id) == "string" then
			local reg = ItemRegistry.get(slot.id)
			if reg and reg.isWeapon and type(reg.ammoId) == "string" then
				hasGun = true
				local reserve = ServerInventory.GetTotalQuantity(p, reg.ammoId) or 0
				bestAmmo = math.max(bestAmmo, math.clamp(reserve / math.max(1, (reg.magazineSize or 10) * 3), 0, 1))
			end
			local unit = SellPrices.unit(slot.id)
			if unit then value += unit * (tonumber(slot.quantity) or 1) end
		end
	end
	return hasGun and bestAmmo or 0.5, math.clamp(value / STAKES_FULL, 0, 1)
end

local function closeEnemies(pos)
	if not enemies then return 0 end
	local n = 0
	for _, m in ipairs(enemies:GetChildren()) do
		local r = m:IsA("Model") and m.PrimaryPart
		if r and m:GetAttribute("AIState") ~= "Dead" and (r.Position - pos).Magnitude < CONTACT_R then
			n += 1
			if n >= 6 then break end
		end
	end
	return n
end

local function sendRaid(p, s, outcome)
	local minutes = (os.clock() - s.start) / 60
	if minutes < 0.25 then return end -- a blip (teleport hiccup), not a raid
	local avg = s.n > 0 and s.sum / s.n or 0
	local peakShare = s.n > 0 and s.peakTime / (s.n * TICK) or 0
	local rec = { player = p.Name, mode = mode, outcome = outcome, minutes = minutes, avgIntensity = avg,
		peaks = s.peaks, peakShare = peakShare, damage = s.damage }
	table.insert(raids, rec)
	print(("[AIDirector] raid: %s  %s  %s  %.1f min  avg intensity %.0f  peaks %d  at-peak %.0f%%"):format(
		p.Name, mode, outcome, minutes, avg, s.peaks, peakShare * 100))
	local fields = {
		[Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = mode,
		[Enum.AnalyticsCustomFieldKeys.CustomField02.Name] = outcome,
	}
	pcall(function()
		AnalyticsService:LogCustomEvent(p, "Director Raid Minutes", math.floor(minutes * 10 + 0.5) / 10, fields)
		AnalyticsService:LogCustomEvent(p, "Director Avg Intensity", math.floor(avg + 0.5), fields)
		AnalyticsService:LogCustomEvent(p, "Director Peaks", s.peaks, fields)
		AnalyticsService:LogCustomEvent(p, "Director Peak Share", math.floor(peakShare * 100 + 0.5), fields)
	end)
end

local function endRaid(p, outcome)
	local s = survivors[p]
	if not s then return end
	survivors[p] = nil
	sendRaid(p, s, outcome)
end

-- Main loop --------------------------------------------------------------------------
local function tick()
	local now = os.clock()
	local serverNow = workspace:GetServerTimeNow()
	local maxI, minC, maxS, minLeft, count = 0, 1, 0, math.huge, 0

	for _, p in ipairs(Players:GetPlayers()) do
		local deployed = p:GetAttribute("InGame") == true
		local s = survivors[p]
		if deployed and not s then
			s = newRaid(p, now)
			survivors[p] = s
			local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			s.prevHealth = hum and hum.Health or nil
		elseif not deployed and s then
			local m = p:GetAttribute("Mode")
			endRaid(p, m == "Extracted" and "Extracted" or (p:GetAttribute("IsDead") == true and "Died" or "Left"))
			s = nil
		end
		if s then
			local char = p.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if hum and root and hum.Health > 0 then
				local near = closeEnemies(root.Position)
				if near > 0 then
					s.intensity = math.min(100, s.intensity + near * CONTACT_GAIN * TICK)
					s.lastStress = now
				end
				if now - s.lastStress > CALM_AFTER then
					s.intensity = math.max(0, s.intensity - DECAY * TICK)
				end
				if now - s.lastInventory > 2 then
					s.lastInventory = now
					s.ammo, s.stakes = readInventory(p)
				end
				s.condition = 0.6 * (hum.Health / math.max(1, hum.MaxHealth)) + 0.4 * (s.ammo or 0.5)
				-- the raid record
				s.sum += s.intensity; s.n += 1
				if phase == "Peak" or s.intensity >= PEAK_AT then s.peakTime += TICK end
				count += 1
				maxI = math.max(maxI, s.intensity)
				minC = math.min(minC, s.condition)
				maxS = math.max(maxS, s.stakes)
				local ends = p:GetAttribute("RaidEndsAt")
				if type(ends) == "number" then minLeft = math.min(minLeft, ends - serverNow) end
			end
		end
	end

	squad.intensity, squad.condition, squad.stakes, squad.timeLeft, squad.count = maxI, minC, maxS, minLeft, count
	if count == 0 then
		setPhase("BuildUp", now); calmSince = now
		return
	end

	-- the phase machine
	if phase == "BuildUp" then
		if maxI >= PEAK_AT then setPhase("Peak", now) end
		if maxI >= CALM_LEVEL then calmSince = now end
	elseif phase == "Peak" then
		if now - phaseSince >= PEAK_HOLD then setPhase("Relax", now) end
	elseif phase == "Relax" then
		local late = minLeft < LATE_RAID
		local minT = late and RELAX_MIN / 2 or RELAX_MIN
		local maxT = late and RELAX_MAX / 2 or RELAX_MAX
		local held = now - phaseSince
		if (held >= minT and maxI < RELAX_UNTIL) or held >= maxT then
			setPhase("BuildUp", now); calmSince = now
		end
	end
end

local lastSample = 0
local function sample()
	local now = os.clock()
	if now - lastSample < SAMPLE_EVERY then return end
	lastSample = now
	if squad.count == 0 then return end
	table.insert(samples, { math.floor(workspace.DistributedGameTime), mode, phase, math.floor(squad.intensity + 0.5),
		math.floor(squad.condition * 100 + 0.5) / 100, math.floor(squad.stakes * 100 + 0.5) / 100, squad.count })
	if #samples > MAX_SAMPLES then table.remove(samples, 1) end
	workspace:SetAttribute("DirectorIntensity", math.floor(squad.intensity + 0.5))
end

-- Outputs for ZombieRoundDirector ----------------------------------------------------------
local function adaptive() return mode == "Adaptive" and squad.count > 0 end

-- how many roamers to keep around the survivors
function D.ambientTarget(base, cap)
	if not adaptive() then return base end
	local scale = lerp(0.75, 1.2, squad.condition) + 0.15 * squad.stakes
	if phase == "Relax" then scale *= 0.5 end
	return math.clamp(math.floor(base * scale + 0.5), 4, math.floor(cap * 1.2))
end

-- share of fresh roamers sent toward a survivor instead of patrolling
function D.drawnShare(base)
	if not adaptive() then return base end
	if phase == "Relax" then return 0 end
	if phase == "Peak" then return base end
	return math.clamp(base * lerp(0.7, 1.3, squad.condition) + 0.15 * squad.stakes, 0, 0.7)
end

-- may a pressure horde (the timed one, not a noise horde) start now?
function D.pressureHordeReady(sinceLast, gap)
	if not adaptive() then return sinceLast > gap end
	if phase ~= "BuildUp" then return false end
	if os.clock() - calmSince > CALM_LIMIT then return true end -- quiet for too long
	return sinceLast > gap * lerp(1.25, 0.8, squad.condition)
end

-- size multiplier for pressure hordes
function D.hordeScale()
	if not adaptive() then return 1 end
	return lerp(0.75, 1.15, squad.condition)
end

function D.onHorde(reason, size)
	if RunService:IsStudio() then
		print(("[AIDirector] horde (%s, %d) during %s"):format(tostring(reason), tonumber(size) or 0, phase))
	end
end

function D.state()
	return { mode = mode, phase = phase, intensity = squad.intensity, condition = squad.condition,
		stakes = squad.stakes, survivors = squad.count, phaseFor = os.clock() - phaseSince }
end

function D.start(enemiesFolder)
	if started then return end
	started = true
	enemies = enemiesFolder
	local forced = RunService:IsStudio() and workspace:GetAttribute("QA_DirectorMode")
	if forced == "Adaptive" or forced == "Fixed" then
		mode = forced
	else
		mode = Random.new():NextNumber() < ADAPTIVE_SHARE and "Adaptive" or "Fixed"
	end
	workspace:SetAttribute("DirectorMode", mode)
	workspace:SetAttribute("DirectorPhase", phase)
	if RunService:IsStudio() then
		workspace:GetAttributeChangedSignal("QA_DirectorMode"):Connect(function()
			local m = workspace:GetAttribute("QA_DirectorMode")
			if m == "Adaptive" or m == "Fixed" then mode = m; workspace:SetAttribute("DirectorMode", m) end
		end)
	end

	local function hookPlayer(p)
		if p.Character then task.spawn(hookCharacter, p, p.Character) end
		p.CharacterAdded:Connect(function(c) hookCharacter(p, c) end)
		p:GetAttributeChangedSignal("Downed"):Connect(function()
			local s = survivors[p]
			if s and p:GetAttribute("Downed") == true then
				s.intensity = math.min(100, s.intensity + DOWNED_GAIN)
				s.lastStress = os.clock()
			end
		end)
	end
	for _, p in ipairs(Players:GetPlayers()) do hookPlayer(p) end
	Players.PlayerAdded:Connect(hookPlayer)
	Players.PlayerRemoving:Connect(function(p) endRaid(p, "Left") end)
	game:BindToClose(function()
		for _, p in ipairs(Players:GetPlayers()) do endRaid(p, "Left") end
	end)

	task.spawn(function()
		while true do
			task.wait(TICK)
			local ok, err = pcall(tick)
			if not ok then warn("[AIDirector] tick error: " .. tostring(err)) end
			sample()
		end
	end)

	_G.TLN_Director = D
	_G.TLN_DirectorCSV = function()
		local lines = { "time_s,mode,phase,intensity,condition,stakes,survivors" }
		for _, r in ipairs(samples) do
			table.insert(lines, ("%d,%s,%s,%d,%.2f,%.2f,%d"):format(r[1], r[2], r[3], r[4], r[5], r[6], r[7]))
		end
		return table.concat(lines, "\n")
	end
	_G.TLN_DirectorRaids = function() return raids end
	-- the command bar has its own _G, so QA reads the Director through a BindableFunction
	local hooks = game:GetService("ServerStorage"):FindFirstChild("GameHooks")
	if hooks then
		local report = hooks:FindFirstChild("DirectorReport") or Instance.new("BindableFunction")
		report.Name = "DirectorReport"
		report.OnInvoke = function()
			return { state = D.state(), csv = _G.TLN_DirectorCSV(), raids = raids }
		end
		report.Parent = hooks
	end
	print(("[AIDirector] Active - mode %s"):format(mode))
end

return D
