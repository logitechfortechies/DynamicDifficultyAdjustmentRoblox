--!nocheck
-- Stance (ReplicatedStorage.HorrorGame.Modules, all places: keep identical) - Dec 26 2026
-- 0 standing, 1 crouched (on one knee), 2 lying down. The player's own client decides (RECameraController: _G.STANCE), the server keeps it on the
-- character (attribute Stance, StanceServer) and everything that cares reads it from there. The clips move only the hips and the legs, so any weapon,
-- aiming, reloading or a thing in the hands goes on above them (StanceClient plays them, BodyMotion lifts the chest and the gun).
local S = { STAND = 0, CROUCH = 1, PRONE = 2 }
S.CLIPS = {
	["Stance/Crouch Idle"] = "rbxassetid://124891735219247", ["Stance/Crouch Forward"] = "rbxassetid://82236484000377", ["Stance/Crouch Back"] = "rbxassetid://139434854742650",
	["Stance/Crouch Left"] = "rbxassetid://133377190172901", ["Stance/Crouch Right"] = "rbxassetid://134359842744629",
	["Stance/Prone Idle"] = "rbxassetid://81514646871044", ["Stance/Crawl Forward"] = "rbxassetid://125508271141135", ["Stance/Crawl Back"] = "rbxassetid://115687294339120",
	["Stance/Crawl Left"] = "rbxassetid://130922477912521", ["Stance/Crawl Right"] = "rbxassetid://86676345408504",
	["Stance/Get Down"] = "rbxassetid://90828942638822", ["Stance/Get Up"] = "rbxassetid://76796404032097",
}
S.SPEED = { [0] = 13, 6, 2.5 }
S.DOWN, S.UP = 0.62, 0.72              -- seconds from the knee to the belly and back: the hands are busy
S.SEEN = { [0] = 1, 0.7, 0.45 }        -- share of the distance from which you are noticed (not while you shoot)
S.BLAST = { [0] = 1, 1, 0.6 }          -- share of a blast that reaches you
S.SPREAD = { [0] = 1, 0.75, 0.5 }
S.KICK = { [0] = 1, 0.82, 0.55 }
S.KICK_HEAVY = { [0] = 1, 0.7, 0.35 }  -- a machine gun or a long rifle on its bipod
S.CAMERA = { [0] = 0, -1.1, -2.35 }    -- the camera behind you
S.EYE = { [0] = 0, -1.1, -3.05 }       -- your own eyes
S.AHEAD = 1.35                         -- lying: the eyes are that far in front of your middle
S.HEAD = { [0] = Vector3.new(0, 1.5, 0), Vector3.new(0, 0.55, 0), Vector3.new(0, -1.55, -1.3) }
S.LEAN, S.LEAN_DIP, S.LEAN_ROLL = 0.95, 0.16, 9     -- Q / E while aiming: head and gun come out that far (studs), sink a little; the view tilts (degrees)
S.MUZZLE = { [0] = Vector3.new(0.75, 1.25, -1), Vector3.new(0.75, 0.25, -1.1), Vector3.new(0.45, -1.8, -1.9) }
function S.lean(char) return char and math.clamp(tonumber(char:GetAttribute("Lean")) or 0, -1, 1) or 0 end
function S.of(char) return char and tonumber(char:GetAttribute("Stance")) or 0 end
function S.share(char, list) return list[S.of(char)] or 1 end
-- the root box of somebody lying down stands in the air above him: rounds must not stop on it
function S.boxes(list, except)
	for _, p in ipairs(game:GetService("Players"):GetPlayers()) do
		local c = p.Character
		if c and c ~= except and S.of(c) == 2 then
			local r = c:FindFirstChild("HumanoidRootPart")
			if r then list[#list + 1] = r end
		end
	end
	return list
end
return S
