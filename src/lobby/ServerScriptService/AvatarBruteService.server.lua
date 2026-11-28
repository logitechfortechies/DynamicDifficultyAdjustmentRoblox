-- AvatarBruteService (Sanctuary only): the AVATAR BRUTE console button in the
-- sparring ring. Spawns a Tank-type sparring partner whose body is the SHRINE
-- KEEPER NPC's design - the AK_Keeper ally kit visual from
-- ServerStorage.AllyTemplates, welded onto the invisible R6 zombie limbs the
-- same way AllyService builds its allies, so every R6 animation, the ragdoll,
-- headshots (limb hitboxes), parries and EnemyBrain AI keep working on the
-- custom body. The real Shrine Keeper at his post keeps his own design and
-- behaviour; the button only clones his template's look onto the brute.
-- Pressing it again replaces the previous brute.

local RS = game:GetService("ReplicatedStorage")
local PlaceConfig = require(RS:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("PlaceConfig"))
if not PlaceConfig.isLobby() then return end

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local ring = workspace:WaitForChild("Lobby"):FindFirstChild("Ring")
local buttons = ring and ring:FindFirstChild("Console") and ring.Console:FindFirstChild("Buttons")
local avatarBtn = buttons and buttons:FindFirstChild("Avatar")
local prompt = avatarBtn and avatarBtn:FindFirstChildOfClass("ProximityPrompt")
if not prompt then
	warn("[AvatarBrute] no Avatar button on the ring console")
	return
end

local modules = RS.HorrorGame.Modules
local EnemyBrain = require(modules:WaitForChild("EnemyBrain"))
local EnemyConfig = require(modules:WaitForChild("EnemyConfig"))

local enemies = workspace:FindFirstChild("Enemies")
if not enemies then
	enemies = Instance.new("Folder")
	enemies.Name = "Enemies"
	enemies.Parent = workspace
end

local LIMBS = { "Torso", "Head", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }

-- BoxingService registers the SparBrute sparring config (600 hp, readable
-- swings, no grabs) at lobby start; wait for it, fall back to the ward's Tank.
local deadline = os.clock() + 15
while os.clock() < deadline and not EnemyConfig.Types.SparBrute do task.wait(0.5) end
local typeName = EnemyConfig.Types.SparBrute and "SparBrute" or "Tank"

---------------------------------------------------------------------------
-- Dress the R6 rig with the Shrine Keeper NPC's design (AK_Keeper kit visual)
---------------------------------------------------------------------------
-- R6 rest offsets from the Torso centre (Roblox body space) for the kit's limbs
local LIMB = { Head = "Head", Torso = "Torso", RArm = "Right Arm", LArm = "Left Arm", RLeg = "Right Leg", LLeg = "Left Leg" }
local REST = {
	Head = Vector3.new(0, 1.5, 0), Torso = Vector3.zero,
	RArm = Vector3.new(1.5, 0, 0), LArm = Vector3.new(-1.5, 0, 0),
	RLeg = Vector3.new(0.5, -2, 0), LLeg = Vector3.new(-0.5, -2, 0),
}

local function dressWithKeeper(rig)
	-- strip the anomaly body (welded MeshParts) and any classic clothing
	local vis = rig:FindFirstChild("AnomalyVisual")
	if vis then vis:Destroy() end
	for _, d in ipairs(rig:GetChildren()) do
		if d:IsA("Accessory") or d:IsA("Shirt") or d:IsA("Pants")
			or d:IsA("ShirtGraphic") or d:IsA("BodyColors") or d:IsA("Tool") then
			d:Destroy()
		end
	end
	-- the R6 limbs stay invisible: they are the hitboxes and the animation rig
	for _, name in ipairs(LIMBS) do
		local limb = rig:FindFirstChild(name)
		if limb then
			limb.Transparency = 1
			for _, c in ipairs(limb:GetChildren()) do
				if c:IsA("Decal") or c:IsA("SpecialMesh") or c:IsA("CharacterMesh") then c:Destroy() end
			end
		end
	end

	-- the Shrine Keeper's look: clone the AK_Keeper kit visual and weld each
	-- part to its R6 limb with a rest-pose relative C0 (the trick AllyService
	-- uses), scaled to the rig so the design fills the brute's 1.15x body
	local tpl = ServerStorage:FindFirstChild("AllyTemplates")
	local keeper = tpl and tpl:FindFirstChild("AK_Keeper")
	local kv = keeper and keeper:FindFirstChild("Visual")
	if not kv then
		warn("[AvatarBrute] no AK_Keeper visual in ServerStorage.AllyTemplates")
		return false
	end
	local s = rig:GetScale()
	local folder = Instance.new("Folder")
	folder.Name = "KeeperVisual"
	folder.Parent = rig
	for _, src in ipairs(kv:GetChildren()) do
		local limbKey = src.Name:match("^(%a+)_")
		local limb = LIMB[limbKey] and rig:FindFirstChild(LIMB[limbKey])
		if src:IsA("BasePart") and limb then
			local p = src:Clone()
			p.Anchored = false
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Massless = true
			if s ~= 1 then p.Size = src.Size * s end
			local srcC = src.CFrame
			local c0 = CFrame.new(REST[limbKey] * s):Inverse() * CFrame.new(srcC.Position * s) * srcC.Rotation
			p.CFrame = limb.CFrame * c0
			local w = Instance.new("Weld")
			w.Part0 = limb
			w.Part1 = p
			w.C0 = c0
			w.Parent = p
			p.Parent = folder
		end
	end
	return true
end

---------------------------------------------------------------------------
-- Spawn
---------------------------------------------------------------------------
local spawnPart = ring:FindFirstChild("Spawn")
local zone = ring:FindFirstChild("RingZone")
local current = nil -- the live avatar brute (replaced on each press)

local function spawnAvatarBrute()
	local templates = ServerStorage:FindFirstChild("RangeAnomalies")
	local t = templates and templates:FindFirstChild("Anom_Brute")
	if not t then warn("[AvatarBrute] no Anom_Brute template") return end

	if current and current.Parent then current:Destroy() end
	current = nil

	local m = t:Clone()
	-- dress before parenting so the enemy never appears half-built
	if not dressWithKeeper(m) then m:Destroy() return end

	local typeVal = m:FindFirstChild("Type") or Instance.new("StringValue")
	typeVal.Name = "Type"
	typeVal.Value = typeName
	typeVal.Parent = m

	local cfg = EnemyConfig.Types[typeName]
	m:SetAttribute("MaxHealth", cfg and cfg.MaxHealth or 600)
	m:SetAttribute("Sparring", true)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then d.CollisionGroup = "SparPartner" end
		if d:IsA("Script") and d.Name == "ZombieAI" then d:Destroy() end
	end

	if spawnPart and zone then
		local pos = spawnPart.Position + Vector3.new(0, 3, 0)
		m:PivotTo(CFrame.lookAt(pos, Vector3.new(zone.Position.X, pos.Y, zone.Position.Z - 30)))
	end
	m.Parent = enemies

	local root = m:FindFirstChild("HumanoidRootPart")
	if root then pcall(function() root:SetNetworkOwner(nil) end) end

	local brainOk, brain = pcall(EnemyBrain.new, m)
	if not brainOk or not brain then m:Destroy() return end
	current = m

	local hum = m:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Died:Once(function()
			if current == m then current = nil end
			task.delay(3, function() if m.Parent then m:Destroy() end end)
		end)
	end

	prompt.ObjectText = "Sparring partner: Shrine Keeper"
	print("[AvatarBrute] spawned the Shrine Keeper brute")
end

local pressed = {}
prompt.Triggered:Connect(function(player)
	if os.clock() - (pressed[player] or 0) < 0.8 then return end
	pressed[player] = os.clock()
	spawnAvatarBrute()
end)
