--!nocheck
-- OnboardingFunnel (server, both places) - Nov 28 2026
-- Logs the first-time-player funnel to Creator Analytics (AnalyticsService onboarding funnel), so
-- Creator Hub > Analytics shows exactly where new players drop off between joining and their first
-- extraction. Also logs raid outcomes for everyone as custom events (RaidExtracted / RaidDied).
--   1 Joined the Sanctuary        2 Title dismissed (client)     3 Pressed PLAY (client)
--   4 Boarded the convoy          5 Arrived in the ward          6 First kill
--   7 First container searched    8 Extracted                    9 Back in the Sanctuary
--  10 Deployed again
-- A player counts as new while the profile says Stat_Raids = 0 (lobby) or this is their first raid
-- (ward: Stat_Raids <= 1, no extractions or deaths yet). Each step is logged once per server per player;
-- Roblox itself only counts a player's first time through each step.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local AnalyticsService = game:GetService("AnalyticsService")

local HG = RS:WaitForChild("HorrorGame")
local PlaceConfig = require(HG:WaitForChild("Modules"):WaitForChild("PlaceConfig"))
local IS_MATCH = PlaceConfig.isMatch()
local Remotes = HG:WaitForChild("Remotes")

local STEPS = {
	"Joined Sanctuary", "Title Dismissed", "Pressed Play", "Boarded Convoy", "Arrived In Ward",
	"First Kill", "First Search", "Extracted", "Back In Sanctuary", "Deployed Again",
}
local CLIENT_STEPS = { [2] = true, [3] = true }

local remote = Remotes:FindFirstChild("FunnelStep")
if not remote then
	remote = Instance.new("RemoteEvent")
	remote.Name = "FunnelStep"
	remote.Parent = Remotes
end

local logged = {} -- [player] = { [step] = true }
local function log(p, step)
	if not p.Parent then return end
	local t = logged[p]
	if not t then t = {}; logged[p] = t end
	if t[step] then return end
	t[step] = true
	local ok, err = pcall(function() AnalyticsService:LogOnboardingFunnelStepEvent(p, step, STEPS[step]) end)
	if not ok then warn("[OnboardingFunnel] " .. tostring(err)) end
end
local function custom(p, name)
	pcall(function() AnalyticsService:LogCustomEvent(p, name, 1) end)
end

local function stat(p, k) return tonumber(p:GetAttribute("Stat_" .. k)) or 0 end
-- the profile publishes Stat_* once it has loaded
local function statsReady(p, timeout)
	local t0 = os.clock()
	while p.Parent and p:GetAttribute("Stat_Raids") == nil and os.clock() - t0 < (timeout or 45) do task.wait(0.5) end
	return p.Parent ~= nil and p:GetAttribute("Stat_Raids") ~= nil
end

local function onLobby(p)
	if not statsReady(p) then return end
	local raids = stat(p, "Raids")
	if raids == 0 then
		log(p, 1)
	elseif raids == 1 then
		log(p, 9)
	end
	p:GetAttributeChangedSignal("Boarded"):Connect(function()
		if p:GetAttribute("Boarded") ~= true then return end
		local r = stat(p, "Raids")
		if r == 0 then log(p, 4) elseif r == 1 then log(p, 10) end
	end)
end

local function onWard(p)
	-- outcomes for everyone
	local lastMode = p:GetAttribute("Mode")
	p:GetAttributeChangedSignal("Mode"):Connect(function()
		local m = p:GetAttribute("Mode")
		if m == "Extracted" and lastMode ~= "Extracted" then custom(p, "RaidExtracted") end
		lastMode = m
	end)
	p:GetAttributeChangedSignal("IsDead"):Connect(function()
		if p:GetAttribute("IsDead") == true then custom(p, "RaidDied") end
	end)
	if not statsReady(p) then return end
	local first = stat(p, "Raids") <= 1 and stat(p, "Extracts") == 0 and stat(p, "Deaths") == 0
	if not first then return end
	log(p, 5)
	local function check()
		if (tonumber(p:GetAttribute("RaidKills")) or 0) >= 1 then log(p, 6) end
		if (tonumber(p:GetAttribute("RaidSearches")) or 0) >= 1 then log(p, 7) end
		if p:GetAttribute("Mode") == "Extracted" then log(p, 8) end
	end
	for _, a in ipairs({ "RaidKills", "RaidSearches", "Mode" }) do p:GetAttributeChangedSignal(a):Connect(check) end
	check()
end

local function added(p)
	task.spawn(IS_MATCH and onWard or onLobby, p)
end
Players.PlayerAdded:Connect(added)
for _, p in ipairs(Players:GetPlayers()) do added(p) end
Players.PlayerRemoving:Connect(function(p) logged[p] = nil end)

-- the title screen's steps come from the client: only for new players, only those two steps
remote.OnServerEvent:Connect(function(p, step)
	if IS_MATCH or type(step) ~= "number" or not CLIENT_STEPS[step] then return end
	if logged[p] and logged[p][step] then return end
	-- the title screen can be faster than the profile load: wait for it
	task.spawn(function()
		if statsReady(p, 30) and stat(p, "Raids") == 0 then log(p, step) end
	end)
end)

print("[OnboardingFunnel] Active (" .. (IS_MATCH and "ward" or "lobby") .. ") - " .. #STEPS .. " steps")
