--!nocheck
-- AimLine (ModuleScript, ReplicatedStorage.HorrorGame.Modules, Ward + Lobby: keep them in step) - Dec 11 2026
-- Where a round really goes. Rounds used to leave from the CAMERA, so a player crouched behind a low
-- wall shot over it (and the tracer went through it). Now, like any over-the-shoulder shooter:
--   1. the crosshair picks the aim point: the camera's ray (spread included), started level with the
--      gun so a post between the camera and the player is never "aimed at"
--   2. the round flies from the gun line (in front of the right shoulder, chest high: steady, unlike
--      the animated muzzle) to that point; whatever it meets first is what it hits
--   3. if that is clearly short of the aim point, the gun is blocked (CrosshairController marks it)
-- Used by WeaponController (each shot) and CrosshairController (each frame).
local AimLine = {}

local Stance = require(script.Parent:WaitForChild("Stance"))
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

local BLOCK_SLACK = 1.5 -- studs short of the aim point before the gun counts as blocked

-- where rounds leave from
function AimLine.origin(char)
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return nil end
	return root.CFrame * ((Stance.MUZZLE[_G.STANCE or 0] or Stance.MUZZLE[0]) + Vector3.new((_G.LEAN or 0) * Stance.LEAN, -math.abs(_G.LEAN or 0) * Stance.LEAN_DIP, 0))
end

-- returns origin, shotDir, hit (RaycastResult or nil), aimPoint, blocked (RaycastResult or nil)
function AimLine.solve(char, camCF, dir, range)
	local camPos = camCF.Position
	local origin = AimLine.origin(char) or camPos
	params.FilterDescendantsInstances = Stance.boxes({ char }, char)
	local start = camPos + dir * math.max(0, (origin - camPos):Dot(dir))
	local camHit = workspace:Raycast(start, dir * range, params)
	local aimPoint = camHit and camHit.Position or (start + dir * range)
	local toAim = aimPoint - origin
	local shotDir = toAim.Magnitude > 0.5 and toAim.Unit or dir
	local reach = math.min(range, toAim.Magnitude + 2)
	local gunHit = workspace:Raycast(origin, shotDir * reach, params)
	local blocked = nil
	if gunHit and camHit and (gunHit.Position - aimPoint).Magnitude > BLOCK_SLACK
		and (gunHit.Position - origin).Magnitude < toAim.Magnitude - BLOCK_SLACK then
		blocked = gunHit
	elseif gunHit and not camHit and (gunHit.Position - origin).Magnitude < reach - 3 then
		blocked = gunHit -- aiming at the sky past a ledge the gun can't clear
	end
	return origin, shotDir, gunHit, aimPoint, blocked
end

return AimLine

-- (stance 1) Dec 26 2026

-- (lean 1) Dec 26 2026
