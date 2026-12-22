-- ThreatHud (client, match places) - rebuilt Dec 22 2026 on the shared kit
-- Noise meter (Workspace "Threat", 0-100) at the top of the screen while deployed, and one card when
-- the horde comes ("HordeActive"): that they are coming, and from where.
local RS = game:GetService("ReplicatedStorage")
local Modules = RS:WaitForChild("HorrorGame"):WaitForChild("Modules")
if require(Modules:WaitForChild("PlaceConfig")).isLobby() then return end
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local MK = require(Modules:WaitForChild("MenuKit"))
local H = require(Modules:WaitForChild("HudLayout"))
local C = MK.C
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local canvas = H.canvas()
local SEGMENTS = 12

local meter = MK.frame(canvas, { Name = "NoiseMeter", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 64), Size = UDim2.fromOffset(300, 34), BackgroundTransparency = 1 })
local name = MK.text(meter, "NOISE", { font = MK.oswald(), size = 15, color = C.SOFT, sz = UDim2.fromOffset(140, 18) })
local state = MK.text(meter, "QUIET", { font = MK.oswald(Enum.FontWeight.Bold), size = 15, x = Enum.TextXAlignment.Right, sz = UDim2.fromOffset(160, 18), pos = UDim2.new(1, -160, 0, 0) })
name.TextStrokeTransparency, state.TextStrokeTransparency = 0.7, 0.7
local segs = {}
for i = 1, SEGMENTS do
	segs[i] = MK.frame(meter, { Size = UDim2.new(1 / SEGMENTS, -4, 0, 6), Position = UDim2.new((i - 1) / SEGMENTS, 2, 0, 22), BackgroundColor3 = C.BONE, BackgroundTransparency = 0.82 })
end

-- the horde card
local flash = MK.frame(canvas, { Name = "HordeFlash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(90, 0, 0), BackgroundTransparency = 1, ZIndex = 0 })
local card = MK.new("CanvasGroup", { Name = "HordeCard", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 214), Size = UDim2.fromOffset(560, 92), BackgroundColor3 = C.PANEL,
	BackgroundTransparency = 0.12, GroupTransparency = 1, BorderSizePixel = 0, Visible = false, Parent = canvas })
MK.frame(card, { Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = C.ACCENT })
MK.text(card, MK.track("THEY ARE COMING"), { font = MK.oswald(Enum.FontWeight.Bold), size = 34, color = C.RED, x = Enum.TextXAlignment.Center, sz = UDim2.new(1, 0, 0, 44), pos = UDim2.fromOffset(0, 8) })
local where = MK.text(card, "", { font = MK.typewriter(), size = 20, x = Enum.TextXAlignment.Center, sz = UDim2.new(1, 0, 0, 26), pos = UDim2.fromOffset(0, 54) })

local function deployed() return player:GetAttribute("InGame") == true end

-- "from where": the horde's first entry point relative to the way you're facing
local function fromWhere()
	local from = workspace:GetAttribute("HordeFrom")
	local n = tonumber(workspace:GetAttribute("HordeDirections")) or 1
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if n >= 3 then return "From every side." end
	if typeof(from) ~= "Vector3" or not root then return "Get your back to a wall." end
	local cam = workspace.CurrentCamera
	local look = (cam and cam.CFrame.LookVector or root.CFrame.LookVector) * Vector3.new(1, 0, 1)
	local to = (from - root.Position) * Vector3.new(1, 0, 1)
	if look.Magnitude < 0.01 or to.Magnitude < 0.01 then return "Get your back to a wall." end
	look, to = look.Unit, to.Unit
	local fwd = look:Dot(to)
	local right = look:Cross(Vector3.new(0, 1, 0)):Dot(to) -- Cross(look, up) points right
	local side = fwd > 0.7 and "ahead" or (fwd < -0.7 and "behind you" or (right > 0 and "your right" or "your left"))
	local s = (side == "ahead" or side == "behind you") and ("From " .. side) or ("From " .. side)
	return n == 2 and (s .. ", and one more way in.") or (s .. ".")
end

local token = 0
local function showWarning()
	if not deployed() then return end
	token += 1
	local mine = token
	where.Text = fromWhere()
	card.Visible = true
	MK.tween(card, 0.3, { GroupTransparency = 0 })
	flash.BackgroundTransparency = 0.7
	MK.tween(flash, 1.6, { BackgroundTransparency = 1 })
	if _G.TriggerCameraShake then pcall(_G.TriggerCameraShake, 0.6, 1.2) end
	task.delay(4, function()
		if token ~= mine then return end
		MK.tween(card, 0.8, { GroupTransparency = 1 })
		task.wait(0.85)
		if token == mine then card.Visible = false end
	end)
end
workspace:GetAttributeChangedSignal("HordeActive"):Connect(function()
	if workspace:GetAttribute("HordeActive") == true then showWarning() end
end)

-- Hide the old wave counter (EndlessZombiesGui) whenever it appears.
local function hideWave(g)
	if g.Name ~= "EndlessZombiesGui" then return end
	for _, d in ipairs(g:GetDescendants()) do
		if d.Name == "WaveIndicator" and d:IsA("GuiObject") then d.Visible = false end
	end
	g.DescendantAdded:Connect(function(d)
		if d.Name == "WaveIndicator" and d:IsA("GuiObject") then d.Visible = false end
	end)
end
for _, g in ipairs(pg:GetChildren()) do hideWave(g) end
pg.ChildAdded:Connect(hideWave)

local shown = 0
RunService.RenderStepped:Connect(function()
	local on = deployed()
	if meter.Visible ~= on then meter.Visible = on end
	if not on or not canvas.Visible then return end
	local t = workspace:GetAttribute("Threat") or 0
	local horde = workspace:GetAttribute("HordeActive") == true
	shown += ((horde and 100 or t) - shown) * 0.15
	local lit = math.floor(shown / 100 * SEGMENTS + 0.5)
	local color, word = C.BONE, "QUIET"
	if horde then color, word = C.RED, "THEY HEARD YOU"
	elseif t >= 75 then color, word = C.RED, "TOO LOUD"
	elseif t >= 40 then color, word = C.BONE, "LOUD" end
	state.Text, state.TextColor3 = word, color
	local pulse = horde and (0.2 + 0.2 * math.sin(os.clock() * 8)) or 0.1
	for i, s in ipairs(segs) do
		s.BackgroundColor3 = i <= lit and color or C.BONE
		s.BackgroundTransparency = i <= lit and pulse or 0.82
	end
end)
