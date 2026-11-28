-- FlashlightService
--
-- Every character gets a shoulder flashlight (a SpotLight on the torso,
-- pointing where the body faces). It's created on the server so teammates see
-- each other's beams. It's always on: the V toggle was removed on Nov 27 2026
-- (V is the shout wheel); Remotes.ToggleFlashlight still works if a future
-- control wants it.

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HG     = ReplicatedStorage:WaitForChild("HorrorGame")
local toggle = HG:WaitForChild("Remotes"):WaitForChild("ToggleFlashlight")
local okCat, CosmeticCatalog = pcall(function()
	return require(HG:WaitForChild("Modules"):WaitForChild("CosmeticCatalog", 5))
end)

local lastToggle = {}

local function addFlashlight(char)
	local torso = char:WaitForChild("Torso", 10)
	if not torso or torso:FindFirstChild("FlashlightAttachment") then return end
	local plr = Players:GetPlayerFromCharacter(char)
	local att = Instance.new("Attachment")
	att.Name = "FlashlightAttachment"
	att.Position = Vector3.new(0.6, 0.5, -2.4) -- out in front of the hands, so the beam never lights the player's own arms/hair
	att.Parent = torso
	local light = Instance.new("SpotLight")
	light.Name = "Flashlight"
	light.Face = Enum.NormalId.Front
	light.Angle = 55
	light.Range = 46
	light.Brightness = 2.6
	local beamCol = Color3.fromRGB(255, 244, 224)
	if okCat and CosmeticCatalog and plr then
		beamCol = CosmeticCatalog.flashlightColor(plr:GetAttribute("Cosmetic_Flashlight"))
	end
	light.Color = beamCol
	light.Shadows = true
	light.Enabled = true
	light.Parent = att
end

local function onPlayerAdded(player)
	player.CharacterAdded:Connect(addFlashlight)
	if player.Character then task.spawn(addFlashlight, player.Character) end
end
Players.PlayerAdded:Connect(onPlayerAdded)
for _, p in ipairs(Players:GetPlayers()) do onPlayerAdded(p) end
Players.PlayerRemoving:Connect(function(p) lastToggle[p] = nil end)

toggle.OnServerEvent:Connect(function(player)
	local now = os.clock()
	if now - (lastToggle[player] or 0) < 0.2 then return end
	lastToggle[player] = now
	local torso = player.Character and player.Character:FindFirstChild("Torso")
	local att = torso and torso:FindFirstChild("FlashlightAttachment")
	local light = att and att:FindFirstChild("Flashlight")
	if light then light.Enabled = not light.Enabled end
end)

print("[FlashlightService] Active.")
