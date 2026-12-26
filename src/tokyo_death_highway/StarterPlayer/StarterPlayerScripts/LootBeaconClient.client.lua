-- LootBeaconClient (Yomikawa Ward)
-- Adds clean, atmospheric vertical rarity beacons & subtle pulsing light glints onto high-value dropped items
-- in Workspace.Items (TaintedSpecimen, Kegare, rare weapons, Medkits) so boss & interior drops stand out in fog/rain.

local RunService = game:GetService("RunService")

local itemsFolder = workspace:WaitForChild("Items", 20)
if not itemsFolder then return end

local TIER_COLORS = {
	-- Crimson / Gold boss & rare specimens
	TaintedSpecimen = { col = Color3.fromRGB(235, 58, 52),  height = 10.0, width = 0.28 },
	Kegare          = { col = Color3.fromRGB(185, 72, 230), height = 8.0,  width = 0.22 },
	-- Rare medical & survival supplies
	Medkit          = { col = Color3.fromRGB(95, 220, 130), height = 6.5,  width = 0.18 },
	FirstAidSpray   = { col = Color3.fromRGB(95, 220, 130), height = 6.5,  width = 0.18 },
	FlareGun        = { col = Color3.fromRGB(255, 195, 72), height = 9.0,  width = 0.24 },
	FieldRadio      = { col = Color3.fromRGB(255, 195, 72), height = 9.0,  width = 0.24 },
	-- Firearms & heavy melee
	M4              = { col = Color3.fromRGB(240, 185, 78), height = 7.5,  width = 0.20 },
	Shotgun         = { col = Color3.fromRGB(240, 185, 78), height = 7.5,  width = 0.20 },
	SMG             = { col = Color3.fromRGB(240, 185, 78), height = 7.5,  width = 0.20 },
	Sniper          = { col = Color3.fromRGB(245, 196, 86), height = 8.5,  width = 0.22 },
	FireAxe         = { col = Color3.fromRGB(235, 140, 68), height = 6.5,  width = 0.18 },
}

local function attachBeacon(item)
	if not item or not item.Parent then return end
	if item:FindFirstChild("TLN_LootBeacon", true) then return end
	local id = tostring(item:GetAttribute("ItemId") or item.Name)
	local cfg = TIER_COLORS[id]
	if not cfg then return end

	local host = item:IsA("BasePart") and item or (item:IsA("Model") and (item.PrimaryPart or item:FindFirstChildWhichIsA("BasePart", true)))
	if not host then return end

	local a0 = Instance.new("Attachment")
	a0.Name = "TLN_LootBeacon"
	a0.Position = Vector3.new(0, 0.2, 0)
	a0.Parent = host

	local a1 = Instance.new("Attachment")
	a1.Name = "TLN_LootBeaconTop"
	a1.Position = Vector3.new(0, cfg.height, 0)
	a1.Parent = host

	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 214, 160) -- (Dec 24) no light pillars: a faint glint is enough
	glow.Brightness = 0.35
	glow.Range = 5
	glow.Shadows = false
	glow.Parent = a0
end

for _, child in ipairs(itemsFolder:GetChildren()) do
	task.defer(attachBeacon, child)
end
itemsFolder.ChildAdded:Connect(function(child)
	task.delay(0.15, attachBeacon, child)
end)
