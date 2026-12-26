-- VaultController
local Keybinds = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Keybinds")) -- Settings > CONTROLS
--
-- [Space] while facing a low obstacle (sandbags, barricades, crates, low walls,
-- 1.3 - 5.2 studs high) vaults over it instead of jumping: hands down, legs
-- over, land on the far side with your momentum. If there's no far side within
-- 7 studs (a platform, a container, a stack of crates) you climb up onto it
-- instead. A small hint shows when a vault is possible. Refused when the drop
-- behind is more than 8 studs (rooftop parapets) or there's no room for the body.
-- Movement is client-side (the client owns its character), like MeleeController.

local Players           = game:GetService("Players")
local UserInputService  = game:GetService("UserInputService")
local RunService        = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService      = game:GetService("TweenService")

local player    = Players.LocalPlayer
local character = script.Parent
local humanoid  = character:WaitForChild("Humanoid")
local animator  = humanoid:WaitForChild("Animator")
local rootPart  = character:WaitForChild("HumanoidRootPart")
local camera    = workspace.CurrentCamera

local LocalAnimations = require(ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("LocalAnimations"))

local REACH       = 3.4   -- how far ahead an obstacle can be
local MIN_H       = 1.3   -- lower than this you just step / walk over
local MAX_H       = 5.2   -- higher than this is a wall
local MAX_DEPTH   = 7     -- thicker than this: climb onto it instead of over
local MAX_DROP    = 8     -- don't vault into a fall
local ROOT_UP     = 3     -- R6: the root sits 3 studs above the feet
local VAULT_TIME, CLIMB_TIME = 0.55, 0.5

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true
local boxParams = OverlapParams.new()
boxParams.FilterType = Enum.RaycastFilterType.Exclude
boxParams.RespectCanCollide = true

local function refreshIgnore()
	local ig = { character }
	for _, n in ipairs({ "Enemies", "Items", "DroppedBags" }) do
		local f = workspace:FindFirstChild(n)
		if f then table.insert(ig, f) end
	end
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player and p.Character then table.insert(ig, p.Character) end
	end
	rayParams.FilterDescendantsInstances = ig
	boxParams.FilterDescendantsInstances = ig
end

local function roomAt(rootPos)
	-- a body-sized box (R6: 2 wide, ~5 tall) centred on the root position
	return #workspace:GetPartBoundsInBox(CFrame.new(rootPos + Vector3.new(0, -0.2, 0)), Vector3.new(1.8, 4.6, 1.8), boxParams) == 0
end

local function blocked()
	return humanoid.Health <= 0
		or character:GetAttribute("Downed") == true
		or character:GetAttribute("IsGrabbed") == true
		or player:GetAttribute("IsGrabbed") == true
		or player:GetAttribute("Holding") == true
		or _G.IS_GRABBED == true or _G.IS_KICKING == true or _G.HEAT_ACTION == true
		or _G.MENU_OPEN == true or _G.INVENTORY_OPEN == true
		or humanoid.FloorMaterial == Enum.Material.Air
		or _G.STANCE == 2 or os.clock() < (_G.STANCE_LOCK or 0) -- first up on your feet
		or humanoid.Sit == true or humanoid.SeatPart ~= nil -- Space in a vehicle seat gets you out, never vaults (Dec 11)
end

-- what's in front: nil, or { kind = "vault" | "climb", dir, top, over, land }
local function findVault()
	refreshIgnore()
	local dir = humanoid.MoveDirection
	if dir.Magnitude < 0.1 then dir = rootPart.CFrame.LookVector end
	dir = Vector3.new(dir.X, 0, dir.Z)
	if dir.Magnitude < 0.01 then return nil end
	dir = dir.Unit
	local base = rootPart.Position
	local feet = base.Y - ROOT_UP
	local hit
	for _, h in ipairs({ 1.0, 2.0, 3.2, 4.4 }) do
		local r = workspace:Raycast(Vector3.new(base.X, feet + h, base.Z), dir * REACH, rayParams)
		if r and r.Normal.Y < 0.5 then hit = r break end
	end
	if not hit then return nil end
	-- top of the obstacle just past its face (a ray that starts inside a taller
	-- part finds nothing, which rules out walls)
	local probe = hit.Position + dir * 0.5
	local top = workspace:Raycast(Vector3.new(probe.X, feet + MAX_H + 0.6, probe.Z), Vector3.new(0, -(MAX_H + 0.6 - 0.3), 0), rayParams)
	if not top or top.Normal.Y < 0.6 then return nil end
	local h = top.Position.Y - feet
	if h < MIN_H or h > MAX_H then return nil end
	local topY = top.Position.Y
	-- room to pass over the top
	if not roomAt(Vector3.new(probe.X, topY + ROOT_UP + 0.3, probe.Z)) then return nil end
	-- far side within MAX_DEPTH?
	for d = 0.6, MAX_DEPTH, 0.6 do
		local p = probe + dir * d
		local down = workspace:Raycast(Vector3.new(p.X, topY + 1, p.Z), Vector3.new(0, -(MAX_DROP + 2), 0), rayParams)
		if not down then return nil end -- void or a long drop
		if down.Position.Y < topY - 1 then
			-- land a little beyond the far edge
			local lp = p + dir * 1.4
			local land = workspace:Raycast(Vector3.new(lp.X, topY + 1, lp.Z), Vector3.new(0, -(MAX_DROP + 2), 0), rayParams)
			if not land or land.Normal.Y < 0.6 then return nil end
			if land.Position.Y < feet - MAX_DROP then return nil end
			local landRoot = land.Position + Vector3.new(0, ROOT_UP, 0)
			if not roomAt(landRoot) then return nil end
			local over = probe + dir * (d * 0.5)
			return { kind = "vault", dir = dir, top = topY, over = Vector3.new(over.X, topY, over.Z), land = landRoot }
		end
	end
	-- deep: climb up onto it
	local cp = probe + dir * 1.2
	local landRoot = Vector3.new(cp.X, topY + ROOT_UP, cp.Z)
	if not roomAt(landRoot) then return nil end
	return { kind = "climb", dir = dir, top = topY, over = Vector3.new(probe.X, topY, probe.Z), land = landRoot }
end

---------------------------------------------------------------------------
-- hint
---------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "VaultHud"
gui.ResetOnSpawn = true
gui.IgnoreGuiInset = true
gui.DisplayOrder = 3
gui.Parent = player:WaitForChild("PlayerGui")
local hint = Instance.new("TextLabel")
hint.AnchorPoint = Vector2.new(0.5, 1)
hint.Position = UDim2.new(0.5, 0, 1, -190)
hint.Size = UDim2.fromOffset(200, 22)
hint.BackgroundTransparency = 1
hint.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Medium)
hint.TextSize = 16
hint.TextColor3 = Color3.fromRGB(232, 224, 210)
hint.TextStrokeTransparency = 0.5
hint.Text = ""
hint.Visible = false
hint.Parent = gui

---------------------------------------------------------------------------
-- the move
---------------------------------------------------------------------------
local vaulting = false
local track = nil
local function getTrack()
	if track == nil then
		local id = LocalAnimations.get("Player/Vault")
		if id then
			local a = Instance.new("Animation")
			a.AnimationId = id
			track = animator:LoadAnimation(a)
			track.Priority = Enum.AnimationPriority.Action4
		else
			track = false
		end
	end
	return track or nil
end

local collideSaved = {}
local function setBodyCollide(on)
	for _, n in ipairs({ "HumanoidRootPart", "Torso", "UpperTorso", "LowerTorso", "Head" }) do
		local p = character:FindFirstChild(n)
		if p and p:IsA("BasePart") then
			if not on then collideSaved[p] = p.CanCollide; p.CanCollide = false
			elseif collideSaved[p] ~= nil then p.CanCollide = collideSaved[p] end
		end
	end
	if on then collideSaved = {} end
end

local function doVault(v)
	vaulting = true
	hint.Visible = false
	_G.IS_VAULTING = true
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	humanoid.Jump = false
	humanoid.AutoRotate = false
	humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	setBodyCollide(false)
	local t = getTrack()
	local dur = v.kind == "vault" and VAULT_TIME or CLIMB_TIME
	if t then t:Play(0.05); t:AdjustSpeed(t.Length > 0 and (t.Length / dur) or 1) end
	local p0 = rootPart.Position
	local p2 = v.land
	local apex = v.top + ROOT_UP + 0.35
	local mid = v.over
	local p1y = 2 * apex - 0.5 * (p0.Y + p2.Y)
	local p1 = Vector3.new(mid.X, p1y, mid.Z)
	local look = v.dir
	local t0 = os.clock()
	local last = p0
	local conn
	conn = RunService.Heartbeat:Connect(function(dt)
		local a = math.clamp((os.clock() - t0) / dur, 0, 1)
		local s = a * a * (3 - 2 * a) * 0.35 + a * 0.65 -- ease a little at both ends
		local u = 1 - s
		local p = p0 * (u * u) + p1 * (2 * u * s) + p2 * (s * s)
		if rootPart.Parent then
			rootPart.CFrame = CFrame.lookAt(p, p + look)
			rootPart.AssemblyLinearVelocity = dt > 0 and (p - last) / dt or Vector3.zero
		end
		last = p
		if a >= 1 then
			conn:Disconnect()
			setBodyCollide(true)
			if rootPart.Parent then rootPart.AssemblyLinearVelocity = look * 10 end
			humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
			humanoid.AutoRotate = true
			humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
			_G.IS_VAULTING = nil
			task.delay(0.15, function() vaulting = false end)
		end
	end)
end

local function tryVault()
	if vaulting or blocked() then return false end
	local v = findVault()
	if not v then return false end
	doVault(v)
	return true
end

-- Space is bound to the default jump action (ContextActionService), so its
-- InputBegan arrives as "game processed": only skip it while typing.
UserInputService.InputBegan:Connect(function(input)
	if Keybinds.is(input, "Vault") then
		if UserInputService:GetFocusedTextBox() then return end
		tryVault()
	end
end)
-- touch jump button / anything else that asks for a jump
UserInputService.JumpRequest:Connect(function()
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then tryVault() end
end)

-- hint while walking at something vaultable
task.spawn(function()
	while character.Parent do
		if not vaulting and humanoid.MoveDirection.Magnitude > 0.1 and not blocked() then
			local v = findVault()
			if v then
				hint.Text = v.kind == "vault" and "SPACE   VAULT" or "SPACE   CLIMB"
				hint.Visible = true
			else
				hint.Visible = false
			end
		else
			hint.Visible = false
		end
		task.wait(0.15)
	end
end)

character.AncestryChanged:Connect(function()
	if not character.Parent then _G.IS_VAULTING = nil end
end)

-- (stance 1) Dec 26 2026
