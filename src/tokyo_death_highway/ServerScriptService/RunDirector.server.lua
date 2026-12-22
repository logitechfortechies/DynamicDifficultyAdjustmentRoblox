if workspace:GetAttribute("MatchMode") == "Endless" or workspace:GetAttribute("PlaceMode") == "Endless" or game.PlaceId == 85800212472359 then return end
--!nocheck
-- RunDirector (server, match place, Survival) - Nov 23 2026
-- Paces each survivor's raid so the first 15 minutes always land (per player: public servers are
-- drop-in, so every clock starts at that player's deployment - ProgressionService sets RaidStart /
-- RaidEndsAt / Rookie):
--   0:00   Capt. Arai's radio briefing (more of it for rookies: the first Progression.ROOKIE_RAIDS raids)
--   rookie field orders (client ProgressHud): search a container, put down 5, find a flare gun or a
--          field radio (HasExitItem attribute, kept here), extract
--   ~3:30  Raijin 1-1's first strike near you (if the gunship hasn't flown in the last 2.5 minutes)
--   15:00  "purge in five minutes"
--   20:00  the purge: the gunship sweeps around you every 45 s and hordes come up, until you get out
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local SS = game:GetService("ServerStorage")

local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local PlaceConfig = require(Modules:WaitForChild("PlaceConfig"))
if not PlaceConfig.isMatch() then return end
local P = require(Modules:WaitForChild("Progression"))
local ServerInventory = require(Modules:WaitForChild("ServerInventory"))
local gameHint = HG:WaitForChild("Remotes"):WaitForChild("GameHint")
local hooks = SS:WaitForChild("GameHooks")

local function now() return workspace:GetServerTimeNow() end
local function radio(p, text, kind) gameHint:FireClient(p, text, kind or "info") end

local BRIEF_ROOKIE = {
	{ 1.5, "CAPT. ARAI (radio): \"Noobian, you're in Shimokawa. Keep it quiet - every shot carries.\"" },
	{ 9, "CAPT. ARAI: \"Search the cases and crates. Ammo, herbs, grenades - take what you can carry.\"" },
	{ 17, "CAPT. ARAI: \"No ride out without a FLARE GUN for Kestrel 2 or a FIELD RADIO for the convoy. Our posts had both.\"" },
	{ 26, "CAPT. ARAI: \"Aim for the head. Kick the staggered ones. [G] throws a grenade - and anything near it comes down.\"" },
	{ 36, "CAPT. ARAI: \"Raijin 1-1 is on station. If you hear rotors, get off the street.\"" },
}
local BRIEF_VET = {
	{ 1.5, "CAPT. ARAI (radio): \"Back in, Noobian. Contracts are posted - make them count.\"" },
}

local runs = {} -- player -> { start, ends, rookie, briefed = {}, struck, warned, purged, nextPurge }
local lastGunship = -math.huge
workspace:GetAttributeChangedSignal("GunshipBusy"):Connect(function()
	if workspace:GetAttribute("GunshipBusy") then lastGunship = now() end
end)

local function callGunship(focus)
	if workspace:GetAttribute("GunshipBusy") then return false end
	local h = hooks:FindFirstChild("CallGunship")
	if not h then return false end
	h:Fire(focus, "run")
	return true
end

local function root(p)
	return p.Character and p.Character:FindFirstChild("HumanoidRootPart")
end

local function exitItem(p)
	local ok1, f = pcall(ServerInventory.GetTotalQuantity, p, "FlareGun")
	local ok2, r = pcall(ServerInventory.GetTotalQuantity, p, "FieldRadio")
	return (ok1 and f or 0) > 0 or (ok2 and r or 0) > 0
end

task.spawn(function()
	while true do
		task.wait(1)
		local t = now()
		for _, p in ipairs(Players:GetPlayers()) do
			local start, ends = p:GetAttribute("RaidStart"), p:GetAttribute("RaidEndsAt")
			local deployed = p:GetAttribute("InGame") == true and p:GetAttribute("Mode") == "Survival"
			if deployed and type(start) == "number" then
				local r = runs[p]
				if not r or r.start ~= start then
					r = { start = start, ends = ends or (start + P.RAID_TIME), rookie = p:GetAttribute("Rookie") == true, briefed = {} }
					runs[p] = r
				end
				local age = t - r.start
				-- briefing
				for i, line in ipairs(r.rookie and BRIEF_ROOKIE or BRIEF_VET) do
					if not r.briefed[i] and age >= line[1] then
						r.briefed[i] = true
						radio(p, line[2])
					end
				end
				-- the exit item, for the field orders
				local has = exitItem(p)
				if p:GetAttribute("HasExitItem") ~= has then
					p:SetAttribute("HasExitItem", has)
					if has then radio(p, "CAPT. ARAI: \"That's your ticket out. Get to the EXIT on your map before the purge.\"") end
				end
				-- the first strike
				if not r.struck and age >= 210 then
					local rr = root(p)
					if t - lastGunship < 150 then
						r.struck = true
					elseif rr and callGunship(rr.Position) then
						r.struck = true
					end
				end
				-- the purge
				local left = r.ends - t
				if not r.warned and left <= 300 then
					r.warned = true
					radio(p, "CAPT. ARAI: \"Command is purging the ward in FIVE MINUTES. Get to an exit, Noobian.\"", "locked")
				end
				if left <= 0 then
					if not r.purged then
						r.purged = true
						r.nextPurge = t
						p:SetAttribute("Purge", true)
						radio(p, "CAPT. ARAI: \"The purge is live. Raijin is clearing the streets - GET OUT NOW.\"", "locked")
					end
					if t >= r.nextPurge then
						r.nextPurge = t + 45
						local rr = root(p)
						if rr then
							callGunship(rr.Position)
							local sh = hooks:FindFirstChild("SpawnHorde")
							if sh then sh:Fire(rr.Position + Vector3.new(math.random(-60, 60), 0, math.random(-60, 60)), 8) end
						end
					end
				end
			else
				if runs[p] then
					runs[p] = nil
					p:SetAttribute("Purge", nil)
				end
			end
		end
	end
end)

Players.PlayerRemoving:Connect(function(p) runs[p] = nil end)
print("[RunDirector] Active - briefing, field orders, first strike, raid clock")
