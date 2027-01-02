--!nocheck
-- NpcGun (ServerStorage, Dec 24 2026): soldiers and allies use the players' guns the way players do.
-- The server only says which gun, where it points and when it is reloaded; the clients draw the rest with the players' own
-- scripts (RemoteWeaponPose: aim and kick, TwoHandGrip: left hand, BodyMotion: chest, head and feet, GunFx: smoke, brass).
--   NpcGun.dress(gun, weaponId, model)   a fresh clone of the gun: bare, tagged, with its id
--   NpcGun.aim(model, pos or nil, up)    where the gun points, and whether the arms are up on it
--   NpcGun.reloadTime(spec)              seconds, from the gun itself
--   NpcGun.reloadClip(track, seconds)    the players' reload clip, as long as this gun takes
local CS = game:GetService("CollectionService")
local Modules = game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules")
local okA, Attach = pcall(require, Modules:WaitForChild("WeaponAttachments", 10))
local N = {}
-- (Alex, Dec 24 and 25) no attachments on NPC guns, for no army: the bare gun. What is built into the gun stays (the AS VAL's silencer and scope).
function N.dress(gun, weaponId, model)
	gun:SetAttribute("NpcGun", weaponId)
	gun:SetAttribute("WeaponId", weaponId)
	if okA and Attach then
		local ok, err = pcall(Attach.dress, gun, weaponId, Attach.GUNS[weaponId] and Attach.GUNS[weaponId].start and (Attach.GUNS[weaponId].start.SUPR or Attach.GUNS[weaponId].start.SUPP) and Attach.parse(weaponId, nil) or {}) -- bare, but (Jan 1 2027) a gun with subsonic rounds has its silencer (also takes out the hidden long magazine)
		if not ok then warn("[NpcGun] " .. tostring(weaponId) .. ": " .. tostring(err)) end
	end
	CS:AddTag(model, "NpcGun")
end

function N.aim(model, pos, up)
	local pitch = 0
	if pos then
		local root = model:FindFirstChild("HumanoidRootPart")
		if root then
			local d = pos - (root.Position + Vector3.new(0, 1.4, 0))
			pitch = math.clamp(math.atan2(d.Y, math.sqrt(d.X * d.X + d.Z * d.Z)), -1.1, 1.1)
		end
	end
	if math.abs((model:GetAttribute("AimPitch") or 0) - pitch) > 0.03 or (pitch == 0 and model:GetAttribute("AimPitch") ~= 0) then model:SetAttribute("AimPitch", pitch) end
	up = pos ~= nil and up == true
	if (model:GetAttribute("AimArms") == true) ~= up then model:SetAttribute("AimArms", up) end
end

function N.reloadTime(spec)
	if spec and spec.shellReload then return 2.6 end
	return math.clamp(tonumber(spec and spec.reloadTime) or 2.4, 1.8, 3.6)
end
function N.reloadClip(track, seconds)
	if not track then return end
	track:Play(0.15)
	if track.Length > 0.1 then track:AdjustSpeed(math.clamp(track.Length / seconds, 0.5, 2)) end
end
return N

-- (silencer 1) Jan 1 2027
