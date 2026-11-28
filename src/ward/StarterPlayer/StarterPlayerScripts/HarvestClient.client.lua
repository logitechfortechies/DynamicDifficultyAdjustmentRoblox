-- HarvestClient
--
-- What you drew out of a body (HarvestService -> HarvestFeed), in the pickup
-- feed: Kegare as a harvested crafting material, a Tainted Specimen with a
-- reminder that it only counts once you've extracted with it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HG   = ReplicatedStorage:WaitForChild("HorrorGame")
local feed = HG:WaitForChild("Remotes"):WaitForChild("HarvestFeed")

local SPECIMEN_RED = Color3.fromRGB(196, 72, 64)

feed.OnClientEvent:Connect(function(list)
	if type(list) ~= "table" or not _G.PushPickupFeed then return end
	for _, e in ipairs(list) do
		if type(e) == "table" and type(e.id) == "string" then
			local q = math.max(1, math.floor(tonumber(e.q) or 1))
			if e.id == "TaintedSpecimen" then
				pcall(_G.PushPickupFeed, e.id, q, { header = "TAINTED SPECIMEN  \u{00B7}  EXTRACT WITH IT", color = SPECIMEN_RED })
			else
				pcall(_G.PushPickupFeed, e.id, q, { header = "KEGARE HARVESTED" })
			end
		end
	end
end)

---------------------------------------------------------------------------
-- The harvest itself: while [E] is held on a body the player kneels over it
-- (PlayerAnimSaves "Harvest"), faces it, puts the gun away and stays put.
-- HarvestService draws the black stream into the right hand for everyone.
---------------------------------------------------------------------------
local Players = game:GetService("Players")
local PPS = game:GetService("ProximityPromptService")
local LocalAnimations = require(HG:WaitForChild("Modules"):WaitForChild("LocalAnimations"))
local MenuKit = require(HG.Modules:WaitForChild("MenuKit"))
local player = Players.LocalPlayer

local track, activePrompt = nil, nil

local function stop()
	if not activePrompt then return end
	activePrompt = nil
	_G.HARVESTING = nil
	_G.FACE_YAW = nil
	if track then track:Stop(0.3) end
	pcall(MenuKit.setMovement, true)
	if _G.ShowEquippedWeapon then pcall(_G.ShowEquippedWeapon) end
end

local function start(prompt)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local body = prompt.Parent
	if not (hum and root and body and body:IsA("BasePart")) then return end
	activePrompt = prompt
	-- face the body (RECameraController turns the character to _G.FACE_YAW and
	-- ignores WASD while _G.HARVESTING is set)
	local look = (body.Position - root.Position) * Vector3.new(1, 0, 1)
	if look.Magnitude > 0.5 then _G.FACE_YAW = math.atan2(-look.X, -look.Z) end
	_G.HARVESTING = true
	pcall(MenuKit.setMovement, false)
	if _G.HideEquippedWeapon then pcall(_G.HideEquippedWeapon) end
	if not track or track.Parent == nil then
		local animator = hum:FindFirstChildOfClass("Animator")
		local id = animator and LocalAnimations.get("Player/Harvest")
		if id then
			local a = Instance.new("Animation")
			a.AnimationId = id
			track = animator:LoadAnimation(a)
			track.Priority = Enum.AnimationPriority.Action4
			track.Looped = true
		end
	end
	if track then track:Play(0.25) end
end

PPS.PromptButtonHoldBegan:Connect(function(prompt, who)
	if prompt.Name == "HarvestPrompt" and (who == nil or who == player) then start(prompt) end
end)
PPS.PromptButtonHoldEnded:Connect(function(prompt, who)
	if prompt == activePrompt and (who == nil or who == player) then stop() end
end)
PPS.PromptTriggered:Connect(function(prompt, who)
	if prompt == activePrompt and (who == nil or who == player) then task.delay(0.15, stop) end
end)
PPS.PromptHidden:Connect(function(prompt)
	if prompt == activePrompt then stop() end
end)
player.CharacterAdded:Connect(function() track = nil; activePrompt = nil end)
