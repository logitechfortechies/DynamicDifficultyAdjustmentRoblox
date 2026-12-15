-- AvatarService
--
-- Dresses the game's R6 survivor body in each player's own Roblox avatar:
-- clothing, skin colours, face and rigid accessories. The body itself stays
-- the game's R6 rig, so every animation keeps working.
--
-- Notes:
--  * Layered clothing (3D jackets etc.) is R15-only and can't show on R6.
--  * If the avatar can't be fetched (guests, Studio test players, Roblox
--    outage) the player keeps the built-in survivor gear instead.
--  * StarterPlayer.LoadCharacterAppearance doesn't apply to this custom
--    StarterCharacter, which is why this script exists.
--  * Strips heavy particles/lights/sounds and touch/collision from avatar
--    accessories so flashy third-party UGC/limiteds cannot degrade FPS.

local Players = game:GetService("Players")

local BODY_PARTS = { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }
local DEFAULT_FACE = "rbxasset://textures/face.png"

local descriptions = {} -- player -> HumanoidDescription | false

local function getDescription(player)
	local cached = descriptions[player]
	if cached ~= nil then return cached or nil end
	local desc = nil
	if player.UserId > 0 then
		local ok, result = pcall(function()
			return Players:GetHumanoidDescriptionFromUserId(player.UserId)
		end)
		if ok then desc = result else warn("[AvatarService] Could not load avatar for " .. player.Name .. ": " .. tostring(result)) end
	end
	descriptions[player] = desc or false
	return desc
end

-- Remove the survivor gear meshes welded inside the body parts.
local function stripGear(char)
	for _, name in ipairs(BODY_PARTS) do
		local part = char:FindFirstChild(name)
		if part then
			for _, child in ipairs(part:GetChildren()) do
				if child:IsA("BasePart") then child:Destroy() end
			end
		end
	end
end

-- Keep avatar accessories lightweight: strip particles/lights/sounds and disable physics touch/collision.
local function sanitizeAccessories(char)
	for _, obj in ipairs(char:GetChildren()) do
		if obj:IsA("Accoutrement") then
			for _, d in ipairs(obj:GetDescendants()) do
				if d:IsA("BasePart") then
					d.CanCollide = false
					d.CanTouch = false
					d.Massless = true
				elseif d:IsA("ParticleEmitter") or d:IsA("Fire") or d:IsA("Smoke") or d:IsA("Sparkles")
					or d:IsA("Light") or d:IsA("Sound") then
					d:Destroy()
				end
			end
		end
	end
end

local function ensureFace(char)
	local head = char:FindFirstChild("Head")
	if head and not head:FindFirstChildOfClass("Decal") then
		local face = Instance.new("Decal")
		face.Name = "face"
		face.Texture = DEFAULT_FACE
		face.Face = Enum.NormalId.Front
		face.Parent = head
	end
end

local function dress(player, char)
	local hum = char:WaitForChild("Humanoid", 10)
	if not hum then return end
	local desc = getDescription(player)
	if not desc then return end -- keep the survivor gear
	if not char:IsDescendantOf(workspace) then
		char.AncestryChanged:Wait()
		if not char:IsDescendantOf(workspace) then return end
	end
	local ok, err = pcall(function()
		hum:ApplyDescription(desc:Clone())
	end)
	if not ok then
		warn("[AvatarService] ApplyDescription failed for " .. player.Name .. ": " .. tostring(err))
		return
	end
	if char.Parent then
		stripGear(char)
		sanitizeAccessories(char)
		ensureFace(char)
	end
end

local function onPlayerAdded(player)
	player.CharacterAdded:Connect(function(char)
		task.spawn(dress, player, char)
	end)
	if player.Character then task.spawn(dress, player, player.Character) end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, p in ipairs(Players:GetPlayers()) do onPlayerAdded(p) end
Players.PlayerRemoving:Connect(function(p) descriptions[p] = nil end)

print("[AvatarService] Active.")