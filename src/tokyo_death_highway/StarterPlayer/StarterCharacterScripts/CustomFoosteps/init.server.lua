-- CustomFoosteps (server)
--
-- Footstep audio moved to StarterPlayerScripts.FootstepClient on Dec 15 2026:
-- one Blender-made one-shot per foot landing, driven by the "Footstep" markers
-- in the locomotion clips. The old looped "CurrentSound" is gone (backup:
-- ServerStorage._AnimIdsBackup.CustomFoosteps_before_Dec15).
--
-- What stays here is the UpdateWalkspeed remote: the client reports its
-- WalkSpeed (sprint/crouch/hurt) and the server applies it, capped at the
-- game's sprint speed so it can't be used as a speed hack.

local players = game:GetService("Players")

local player = players:GetPlayerFromCharacter(script.Parent)
if not player then return end

local updateWalkspeedRemote = game.ReplicatedStorage:FindFirstChild("UpdateWalkspeed")
if updateWalkspeedRemote == nil then
	updateWalkspeedRemote = Instance.new("RemoteEvent")
	updateWalkspeedRemote.Name = "UpdateWalkspeed"
	updateWalkspeedRemote.Parent = game.ReplicatedStorage
end

updateWalkspeedRemote.OnServerEvent:Connect(function(plr, walkspeed)
	if plr ~= player then return end
	local char = plr.Character
	if char then
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			local top = 19
			do -- a ration, the Dragon Nation's perk
				top *= ((plr:GetAttribute("WarFast") or 0) > workspace:GetServerTimeNow() - 1 and 1.25 or 1) * (((workspace:GetAttribute("MatchMode") == "War" and plr:GetAttribute("WarArmy")) or plr:GetAttribute("Nation")) == "Dragon" and 1.08 or 1)
			end
			hum.WalkSpeed = math.clamp(tonumber(walkspeed) or 16, 0, top)
		end
	end
end)

-- (boost 1) Dec 25 2026

-- (boost 2) Dec 25 2026
