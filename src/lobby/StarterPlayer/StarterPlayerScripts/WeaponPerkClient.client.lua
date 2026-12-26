-- WeaponPerkClient (LocalScript, Dec 24 2026): the parts of weapon perks and attachments that happen on your own screen.
--   PAYBACK (Makarov): a kill puts rounds back in the gun you are holding (HitConfirm.refund, decided by WeaponServer)
--   LEVER (steel bar): crates and trunks open twice as fast while you carry one
--   attachments: the gun in your hands is rebuilt when its parts change at the crafting table
local Players, RS, PPS = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("ProximityPromptService")
local player = Players.LocalPlayer
local HG = RS:WaitForChild("HorrorGame")
local Realism = require(HG:WaitForChild("Modules"):WaitForChild("WeaponRealism"))
local confirm = HG:WaitForChild("Remotes"):WaitForChild("HitConfirm", 30)

if confirm then
	confirm.OnClientEvent:Connect(function(h)
		local n = type(h) == "table" and tonumber(h.refund)
		if not n or h.kill ~= true then return end
		local it = (_G.INVENTORY or {})[_G.EQUIPPED_WEAPON_SLOT or -1]
		if type(it) ~= "table" or type(it.currentAmmo) ~= "number" then return end
		it.currentAmmo = math.min(it.currentAmmo + n, (tonumber(it.magazineSize) or 1) + 1)
		if _G.UpdateWeaponHUD then _G.UpdateWeaponHUD(it) end
	end)
end

local function carries(id)
	for _, s in pairs(_G.INVENTORY or {}) do
		if type(s) == "table" and s.id == id then return true end
	end
	return false
end
local held = setmetatable({}, { __mode = "k" })
PPS.PromptShown:Connect(function(prompt)
	if prompt.Name ~= "SearchPrompt" then return end
	local p = Realism.perk("Crowbar")
	if carries("Crowbar") and prompt.HoldDuration > 0.5 then
		held[prompt] = prompt.HoldDuration
		prompt.HoldDuration = held[prompt] * (p and p.open or 0.5)
	end
end)
PPS.PromptHidden:Connect(function(prompt)
	if held[prompt] then prompt.HoldDuration, held[prompt] = held[prompt], nil end
end)

player.AttributeChanged:Connect(function(name)
	local wid = name:match("^Att_(.+)$")
	if wid and _G.RefreshEquippedWeaponSkin then _G.RefreshEquippedWeaponSkin(wid) end
end)
