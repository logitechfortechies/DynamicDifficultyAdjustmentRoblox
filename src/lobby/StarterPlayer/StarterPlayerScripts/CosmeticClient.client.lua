-- CosmeticClient
-- Applies the player's equipped Weapon Skin live onto any equipped firearm model mounted on their R6 character.
-- Preserves original colors & materials in part attributes so switching back to Standard restores factory look cleanly.

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player  = Players.LocalPlayer
local HG      = ReplicatedStorage:WaitForChild("HorrorGame")
local Catalog = require(HG:WaitForChild("Modules"):WaitForChild("CosmeticCatalog"))

local function isWeaponModel(inst)
	if not inst:IsA("Model") then return false end
	if inst:FindFirstChild("Handle", true) then return true end
	if inst.Name == "WeaponModel" then return true end
	return false
end

local function isAccentPart(p)
	local n = p.Name:lower()
	return n:find("grip") or n:find("handle") or n:find("stock") or n:find("mag") or n:find("sight") or n:find("trigger")
end

local function applySkinToModel(model, skinId)
	-- High-poly PBR models (with SurfaceAppearance) use dedicated 3D models from HorrorGame.WeaponSkins
	-- swapped directly by WeaponDisplayService & WeaponController, so never overwrite PBR SurfaceAppearances!
	if model:GetAttribute("_TLNHighPolySkin") == true or model:FindFirstChildWhichIsA("SurfaceAppearance", true) then
		return
	end
	local skin = Catalog.get("WeaponSkins", skinId)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 0.95 then
			-- Save original appearance once
			if d:GetAttribute("TLN_OrigMat") == nil then
				d:SetAttribute("TLN_OrigCol", d.Color)
				d:SetAttribute("TLN_OrigMat", d.Material.Name)
				d:SetAttribute("TLN_OrigRef", d.Reflectance)
			end
			-- Never tint glowing neon sights or glass lenses
			local origMatName = tostring(d:GetAttribute("TLN_OrigMat") or "")
			if origMatName == "Neon" or origMatName == "Glass" then continue end

			if not skin or not skin.primary then
				local oc = d:GetAttribute("TLN_OrigCol")
				if typeof(oc) == "Color3" then d.Color = oc end
				local okMat, matEnum = pcall(function() return Enum.Material[origMatName] end)
				if okMat and matEnum then d.Material = matEnum end
				d.Reflectance = tonumber(d:GetAttribute("TLN_OrigRef")) or 0
			else
				d.Color = isAccentPart(d) and (skin.secondary or skin.primary) or skin.primary
				if skin.material then d.Material = skin.material end
				d.Reflectance = skin.reflectance or 0
			end
		end
	end
end

local function refreshCharacterWeapons(char)
	if not char then return end
	local skinId = tostring(player:GetAttribute("Cosmetic_WeaponSkin") or "Standard")
	for _, child in ipairs(char:GetChildren()) do
		if isWeaponModel(child) then
			applySkinToModel(child, skinId)
		end
	end
end

local function hookCharacter(char)
	if not char then return end
	char.ChildAdded:Connect(function(child)
		if isWeaponModel(child) then
			task.defer(function()
				if child.Parent then
					applySkinToModel(child, tostring(player:GetAttribute("Cosmetic_WeaponSkin") or "Standard"))
				end
			end)
		end
	end)
	task.defer(refreshCharacterWeapons, char)
end

player.CharacterAdded:Connect(hookCharacter)
if player.Character then hookCharacter(player.Character) end

player:GetAttributeChangedSignal("Cosmetic_WeaponSkin"):Connect(function()
	refreshCharacterWeapons(player.Character)
end)

-- Live-refresh currently equipped firearm when any per-weapon high-poly 3D skin changes
player.AttributeChanged:Connect(function(attr)
	if attr:sub(1, 11) == "WeaponSkin_" then
		if _G.RefreshEquippedWeaponSkin then
			pcall(_G.RefreshEquippedWeaponSkin, attr:sub(12))
		end
	end
end)
