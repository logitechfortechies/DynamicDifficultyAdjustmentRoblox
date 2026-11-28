-- ExtractionKitService (Nov 21 2026)
--
-- Calling an extraction takes an item (ExtractionService): a Flare Gun for Kestrel 2 on the clinic
-- roof, a Field Radio for the convoy. The JGSDF left them at its posts in the ward:
-- Workspace.ExtractionKit holds invisible spot parts with an Item attribute ("FlareGun" /
-- "FieldRadio"). Each spot gets a world pickup (clone of ServerStorage.ItemTemplates[Item], the
-- same pickups ItemPickupServer serves) at start-up and again at every new wave if it was taken.

if not require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("PlaceConfig")).isMatch() then return end

local ServerStorage = game:GetService("ServerStorage")
local templates = ServerStorage:WaitForChild("ItemTemplates")
local itemsFolder = workspace:WaitForChild("Items")
local spots = workspace:WaitForChild("ExtractionKit", 30)
if not spots then return end

local placed = {} -- spot -> pickup model

local function stock(spot)
	local id = spot:GetAttribute("Item")
	local cur = placed[spot]
	if cur and cur.Parent == itemsFolder then return end
	local template = id and templates:FindFirstChild(id)
	if not template then return end
	local m = template:Clone()
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then d.Anchored = true d.CanCollide = false end
		if d:IsA("ProximityPrompt") then d:Destroy() end
	end
	local q = m:FindFirstChild("Quantity")
	if not q then q = Instance.new("IntValue") q.Name = "Quantity" q.Parent = m end
	q.Value = 1
	local _, size = m:GetBoundingBox()
	m:PivotTo(spot.CFrame * CFrame.new(0, -spot.Size.Y / 2 + size.Y / 2 + 0.05, 0))
	m:SetAttribute("KitSpot", spot.Name)
	m.Parent = itemsFolder
	placed[spot] = m
end

local function stockAll()
	for _, s in ipairs(spots:GetChildren()) do
		if s:IsA("BasePart") then pcall(stock, s) end
	end
end

task.wait(3)
stockAll()
workspace:GetAttributeChangedSignal("SurvivalRound"):Connect(stockAll)
print("[ExtractionKitService] " .. #spots:GetChildren() .. " kit spots stocked")
