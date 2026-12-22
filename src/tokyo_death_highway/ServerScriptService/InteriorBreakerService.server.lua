if workspace:GetAttribute("MatchMode") == "Endless" or workspace:GetAttribute("PlaceMode") == "Endless" or game.PlaceId == 85800212472359 then return end
-- InteriorBreakerService (server, Shimokawa Ward)
-- Resident Evil-style interactive emergency power breakers inside Hospital ER Wing & Flooded B1 Emergency Shelter.
-- Restoring power stabilizes the interior's flickering emergency lights, plays a verified generator power-up sound,
-- grants a +¥450 & +120 XP squad bonus, and unlocks an Emergency Supply Cache drop!

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage     = game:GetService("ServerStorage")
local CollectionService = game:GetService("CollectionService")

local HG       = ReplicatedStorage:WaitForChild("HorrorGame")
local Remotes  = HG:WaitForChild("Remotes")
local gameHint = Remotes:FindFirstChild("GameHint")
local hooks    = ServerStorage:FindFirstChild("GameHooks")
local wi       = workspace:WaitForChild("WardInteriors", 20)
if not wi then return end

local BREAKERS = {
	{
		interior = "HospitalERWing",
		name     = "ER_EmergencyBreaker",
		label    = "Hospital ER Backup Breaker",
		pos      = Vector3.new(103.5, 7.2, -261.8),
		dropPos  = Vector3.new(107.0, 5.2, -258.5),
		drops    = { { id = "Medkit", qty = 1 }, { id = "TaintedSpecimen", qty = 1 } },
	},
	{
		interior = "FloodedUnderpassShelter",
		name     = "Shelter_EmergencyBreaker",
		label    = "B1 Shelter Sump & Emergency Breaker",
		pos      = Vector3.new(327.6, -18.2, 24.0),
		dropPos  = Vector3.new(324.0, -20.2, 24.0),
		drops    = { { id = "Kegare", qty = 2 }, { id = "TaintedSpecimen", qty = 1 } },
	},
}

local function spawnDrops(pos, list)
	local itemsFolder = workspace:FindFirstChild("Items")
	local itemTpls = ServerStorage:FindFirstChild("ItemTemplates")
	if not itemsFolder or not itemTpls then return end
	for i, d in ipairs(list) do
		local tpl = itemTpls:FindFirstChild(d.id)
		if tpl then
			local m = tpl:Clone()
			local off = Vector3.new((i - 1) * 1.8 - 0.9, 1.0, 0)
			if m:IsA("Model") then m:PivotTo(CFrame.new(pos + off))
			elseif m:IsA("BasePart") then m.CFrame = CFrame.new(pos + off) end
			m:SetAttribute("ItemId", d.id)
			m:SetAttribute("Quantity", d.qty)
			m.Parent = itemsFolder
		end
	end
end

local triggerAllFns = {}

for _, cfg in ipairs(BREAKERS) do
	local model = wi:FindFirstChild(cfg.interior)
	if not model then continue end
	local old = model:FindFirstChild(cfg.name)
	if old then old:Destroy() end

	local box = Instance.new("Part")
	box.Name = cfg.name
	box.Size = Vector3.new(1.6, 2.2, 0.55)
	box.CFrame = CFrame.new(cfg.pos)
	box.Color = Color3.fromRGB(48, 52, 56)
	box.Material = Enum.Material.Metal
	box.Anchored = true
	box.Parent = model

	local led = Instance.new("Part")
	led.Name = "StatusLED"
	led.Size = Vector3.new(0.32, 0.32, 0.14)
	led.CFrame = box.CFrame * CFrame.new(0, 0.65, 0.28)
	led.Color = Color3.fromRGB(225, 42, 36)
	led.Material = Enum.Material.Neon
	led.Anchored = true
	led.CanCollide = false
	led.Parent = box

	local ledLight = Instance.new("PointLight")
	ledLight.Color = Color3.fromRGB(225, 48, 42)
	ledLight.Brightness = 1.1
	ledLight.Range = 10
	ledLight.Shadows = false
	ledLight.Parent = led

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "BreakerPrompt"
	prompt.ActionText = "Restore Emergency Power"
	prompt.ObjectText = cfg.label
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 1.6
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = box

	local activated = false
	local function activateBreaker(plr)
		if activated then return false end
		activated = true
		prompt.Enabled = false

		led.Color = Color3.fromRGB(72, 235, 118)
		ledLight.Color = Color3.fromRGB(85, 240, 128)

		-- Verified ProSoundEffects motor/power-up sound
		local s = Instance.new("Sound")
		s.SoundId = "rbxassetid://9116978711"
		s.Volume = 1.0
		s.PlaybackSpeed = 1.15
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMaxDistance = 90
		s.Parent = box
		s:Play()
		task.delay(6, function() if s.Parent then s:Destroy() end end)

		-- Stabilize interior lights (remove flicker & boost brightness slightly)
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("PointLight") and d ~= ledLight then
				if CollectionService:HasTag(d, "FireLight") then
					CollectionService:RemoveTag(d, "FireLight")
				end
				d.Brightness = math.min(d.Brightness * 1.45, 2.3)
				d.Range = math.min(d.Range + 8, 38)
			end
		end

		-- Award squad bonus Yen & XP + drop emergency cache!
		local addYen = hooks and hooks:FindFirstChild("AddYen")
		local addXP  = hooks and hooks:FindFirstChild("AddXP")
		for _, p in ipairs(Players:GetPlayers()) do
			if addYen then addYen:Fire(p, 450) end
			if addXP  then addXP:Fire(p, 120, "POWER RESTORED") end
		end
		spawnDrops(cfg.dropPos, cfg.drops)

		if gameHint then
			local who = plr and plr.DisplayName or "Admin"
			gameHint:FireAllClients(who .. " restored " .. cfg.label .. "! (+¥450 & Supply Cache unlocked)", "info")
		end
		return true
	end
	prompt.Triggered:Connect(activateBreaker)
	table.insert(triggerAllFns, activateBreaker)
end

_G.TLN_TriggerAllBreakers = function(plr)
	local n = 0
	for _, fn in ipairs(triggerAllFns) do
		if fn(plr) then n += 1 end
	end
	return n
end

print("[InteriorBreakerService] Active — 2 interactive emergency breakers wired.")
