-- DirectionalHitIndicator (client, both places):
-- Displays sleek 360-degree curved crimson arcs around the center crosshair pointing toward any anomaly
-- that damages you (front, flanks, diagonals, and behind), tracking live as you rotate your camera.

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService        = game:GetService("RunService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local remotes = ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Remotes")
local dmgDirRemote = remotes:WaitForChild("DamageDirection", 20)

local ARC_IMAGE   = "rbxassetid://118211746372511"
local MAX_ARCS    = 6
local BASE_RING   = 216 -- px diameter hugging the crosshair ring (radius ~88px)
local FADE_TIME   = 0.95
local BOSS_FADE   = 1.25
local MERGE_DEG   = 24  -- refresh existing arc if another hit arrives within 24 degrees

local COLOR_BY_KIND = {
	melee = Color3.fromRGB(235, 36, 32),
	grab  = Color3.fromRGB(245, 28, 38),
	boss  = Color3.fromRGB(255, 62, 34),
	spit  = Color3.fromRGB(220, 44, 118),
	acid  = Color3.fromRGB(205, 42, 128),
}

local gui = Instance.new("ScreenGui")
gui.Name = "DirectionalHitGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 11 -- directly above CrosshairGui (10), below PromptUI (15) & Inventory (25)
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")

local container = Instance.new("Frame")
container.Name = "RingCenter"
container.AnchorPoint = Vector2.new(0.5, 0.5)
container.Position = UDim2.fromScale(0.5, 0.5)
container.Size = UDim2.fromOffset(BASE_RING, BASE_RING)
container.BackgroundTransparency = 1
container.Parent = gui

local scaleObj = Instance.new("UIScale")
scaleObj.Parent = container
local function rescale()
	local h = camera and camera.ViewportSize.Y or 1080
	scaleObj.Scale = math.clamp(h / 1080, 0.72, 1.25)
end
rescale()
if camera then camera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale) end

-- Pool of rotating crescent arc ImageLabels
local pool = {}
for i = 1, MAX_ARCS do
	local img = Instance.new("ImageLabel")
	img.Name = "HitArc_" .. i
	img.AnchorPoint = Vector2.new(0.5, 0.5)
	img.Position = UDim2.fromScale(0.5, 0.5)
	img.Size = UDim2.fromScale(1, 1)
	img.BackgroundTransparency = 1
	img.Image = ARC_IMAGE
	img.ImageTransparency = 1
	img.ScaleType = Enum.ScaleType.Fit
	img.Visible = false
	img.Parent = container
	pool[i] = {
		img = img,
		active = false,
		worldPos = Vector3.zero,
		startedAt = 0,
		duration = FADE_TIME,
		peakAlpha = 0.82,
		baseScale = 1.0,
		color = COLOR_BY_KIND.melee,
	}
end

local function computeAngleDeg(worldPos)
	local cam = workspace.CurrentCamera
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not cam or not hrp then return 180 end
	local flatTo = Vector3.new(worldPos.X - hrp.Position.X, 0, worldPos.Z - hrp.Position.Z)
	if flatTo.Magnitude < 0.05 then return 180 end
	local dir = flatTo.Unit
	local cf = cam.CFrame
	local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	local right = Vector3.new(cf.RightVector.X, 0, cf.RightVector.Z)
	if look.Magnitude < 0.001 or right.Magnitude < 0.001 then return 180 end
	look = look.Unit; right = right.Unit
	-- 0° = straight ahead (top), +90° = right, ±180° = directly behind (bottom), -90° = left
	return math.deg(math.atan2(right:Dot(dir), look:Dot(dir)))
end

local function angleDiff(a, b)
	local d = (a - b + 180) % 360 - 180
	return math.abs(d)
end

local lastServerEventAt = 0

local function pushHit(worldPos, dmg, kind)
	if typeof(worldPos) ~= "Vector3" then return end
	local now = os.clock()
	local deg = computeAngleDeg(worldPos)
	local dmgNum = math.clamp(tonumber(dmg) or 14, 4, 80)
	local isBoss = kind == "boss" or dmgNum >= 30
	local isBehind = math.abs(deg) >= 115

	-- Reuse an active arc in the same direction slice so rapid hits pulse cleanly without clutter
	local chosen = nil
	local oldest = pool[1]
	for _, slot in ipairs(pool) do
		if slot.active then
			local slotDeg = computeAngleDeg(slot.worldPos)
			if angleDiff(slotDeg, deg) <= MERGE_DEG then
				chosen = slot
				break
			end
			if slot.startedAt < oldest.startedAt then oldest = slot end
		elseif not chosen then
			chosen = slot
		end
	end
	chosen = chosen or oldest

	chosen.active = true
	chosen.worldPos = worldPos
	chosen.startedAt = now
	chosen.duration = isBoss and BOSS_FADE or FADE_TIME
	-- Subtle opacity that reads cleanly in dark night rain without blinding the player
	local strength = math.clamp((dmgNum - 6) / 36, 0, 1)
	chosen.peakAlpha = math.clamp(0.58 + strength * 0.28 + (isBehind and 0.10 or 0), 0.55, 0.94)
	chosen.baseScale = (isBoss and 1.14 or 1.0) + (isBehind and 0.06 or 0)
	chosen.color = COLOR_BY_KIND[kind] or COLOR_BY_KIND.melee
	chosen.img.ImageColor3 = chosen.color
	chosen.img.Visible = true
end

if dmgDirRemote then
	dmgDirRemote.OnClientEvent:Connect(function(srcPos, dmg, kind)
		lastServerEventAt = os.clock()
		pushHit(srcPos, dmg, kind)
	end)
end

-- Fallback: catch any untagged damage (explosions, hazards, future enemies) via HealthChanged
local function bindChar(char)
	local hum = char:WaitForChild("Humanoid", 10)
	local hrp = char:WaitForChild("HumanoidRootPart", 10)
	if not hum or not hrp then return end
	local lastHp = hum.Health
	hum.HealthChanged:Connect(function(hp)
		local loss = lastHp - hp
		lastHp = hp
		if loss < 2 or hp <= 0 then return end
		-- Wait a tiny tick so an authoritative DamageDirection packet from the server takes priority
		task.delay(0.06, function()
			if os.clock() - lastServerEventAt < 0.14 then return end
			if not hrp.Parent then return end
			local enemies = workspace:FindFirstChild("Enemies")
			local bestPos, bestDist = nil, 45
			if enemies then
				for _, e in ipairs(enemies:GetChildren()) do
					local eh = e:FindFirstChildOfClass("Humanoid")
					local er = e:FindFirstChild("HumanoidRootPart")
					if eh and er and eh.Health > 0 then
						local d = (er.Position - hrp.Position).Magnitude
						if d < bestDist then bestDist = d; bestPos = er.Position end
					end
				end
			end
			if bestPos then pushHit(bestPos, loss, "melee") end
		end)
	end)
	hum.Died:Connect(function()
		for _, slot in ipairs(pool) do slot.active = false; slot.img.Visible = false end
	end)
end
if player.Character then task.spawn(bindChar, player.Character) end
player.CharacterAdded:Connect(bindChar)

-- Live 360-degree RenderStepped update: arcs orbit smoothly as you turn your camera!
RunService.RenderStepped:Connect(function()
	local hide = _G.MENU_OPEN == true or _G.HUB_OPEN == true or player:GetAttribute("IsDead") == true
	container.Visible = not hide
	if hide then return end

	local now = os.clock()
	for _, slot in ipairs(pool) do
		if slot.active then
			local age = now - slot.startedAt
			if age >= slot.duration then
				slot.active = false
				slot.img.Visible = false
			else
				local t = age / slot.duration
				-- Quick impact snap-in (0..0.08s), smooth horror fade-out (0.08..1.0)
				local alpha
				if t < 0.04 then
					alpha = slot.peakAlpha * (0.35 + 0.65 * (t / 0.04))
				else
					local f = (t - 0.04) / 0.96
					alpha = slot.peakAlpha * ((1 - f) ^ 1.75)
				end
				-- Subtle outward punch on impact that settles snugly onto the crosshair ring
				local punch = 1 + 0.14 * math.max(0, 1 - t * 6)
				local sc = slot.baseScale * punch
				slot.img.Rotation = computeAngleDeg(slot.worldPos)
				slot.img.Size = UDim2.fromScale(sc, sc)
				slot.img.ImageTransparency = math.clamp(1 - alpha, 0.05, 1)
			end
		end
	end
end)
