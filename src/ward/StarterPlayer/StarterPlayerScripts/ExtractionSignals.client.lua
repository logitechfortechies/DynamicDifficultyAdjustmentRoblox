-- ExtractionSignals (client, Nov 21 2026)
--
-- What everyone sees and hears when someone calls an extraction (ExtractionService fires
-- Remotes.ExtractionSignal):
--   flare  a red flare climbs out of the caller's hand over the clinic roof, bursts, and hangs
--          there drifting down with a smoke trail while Kestrel 2 comes in; Kestrel answers
--   radio  the radio exchange with the convoy runs as subtitles (MenuKit style)

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HG = ReplicatedStorage:WaitForChild("HorrorGame")
local MenuKit = require(HG.Modules:WaitForChild("MenuKit"))
local C = MenuKit.C
local remote = HG:WaitForChild("Remotes"):WaitForChild("ExtractionSignal", 30)
if not remote then return end
local player = Players.LocalPlayer

-- ------------------------------------------------------------------ subtitles
local gui = Instance.new("ScreenGui")
gui.Name = "ExtractionSignals"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 6
gui.Parent = player:WaitForChild("PlayerGui")

local box = MenuKit.frame(gui, {
	Name = "Radio", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.86, 0),
	Size = UDim2.fromOffset(640, 64), BackgroundColor3 = C.INK, BackgroundTransparency = 0.25, Visible = false,
})
local stroke = Instance.new("UIStroke")
stroke.Color = C.FAINT
stroke.Thickness = 1
stroke.Parent = box
local speaker = MenuKit.text(box, "", { font = MenuKit.oswald(Enum.FontWeight.Bold), size = 18, color = C.AMBER,
	pos = UDim2.fromOffset(16, 8), sz = UDim2.new(1, -32, 0, 20) })
local line = MenuKit.text(box, "", { font = MenuKit.gotham(), size = 17, color = C.BONE, wrap = true,
	pos = UDim2.fromOffset(16, 30), sz = UDim2.new(1, -32, 0, 28) })
local bar = MenuKit.frame(box, { BackgroundColor3 = C.AMBER, Size = UDim2.new(0, 3, 1, 0) })

local queue, running = {}, false
local function pump()
	if running then return end
	running = true
	task.spawn(function()
		while #queue > 0 do
			local e = table.remove(queue, 1)
			speaker.Text = e[1]
			line.Text = e[2]
			bar.BackgroundColor3 = e[3] or C.AMBER
			speaker.TextColor3 = e[3] or C.AMBER
			box.Visible = true
			task.wait(e[4] or 3.6)
		end
		box.Visible = false
		running = false
	end)
end
local function say(who, text, col, dur)
	table.insert(queue, { who, text, col, dur })
	pump()
end

-- ------------------------------------------------------------------ the flare
local function part(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.CastShadow = false
	for k, v in pairs(props) do p[k] = v end
	p.Parent = workspace
	return p
end

local function flare(pos)
	local start = pos + Vector3.new(0, 3.2, 0)
	local f = part({ Name = "SignalFlare", Shape = Enum.PartType.Ball, Size = Vector3.new(0.9, 0.9, 0.9),
		Material = Enum.Material.Neon, Color = Color3.fromRGB(255, 70, 40), CFrame = CFrame.new(start) })
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.3, 0)
	a0.Parent = f
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.3, 0)
	a1.Parent = f
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Lifetime = 1.4
	trail.LightEmission = 1
	trail.FaceCamera = true
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Color = ColorSequence.new(Color3.fromRGB(255, 220, 160), Color3.fromRGB(255, 50, 30))
	trail.Transparency = NumberSequence.new(0, 1)
	trail.Parent = f
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Rate = 30
	smoke.Lifetime = NumberRange.new(3, 5)
	smoke.Speed = NumberRange.new(0.5, 1.5)
	smoke.Size = NumberSequence.new(0.8, 5)
	smoke.Color = ColorSequence.new(Color3.fromRGB(200, 70, 60), Color3.fromRGB(120, 110, 110))
	smoke.Transparency = NumberSequence.new(0.45, 1)
	smoke.Acceleration = Vector3.new(0.6, 1.2, 0)
	smoke.Parent = f
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 70, 40)
	light.Range = 40
	light.Brightness = 3
	light.Shadows = false
	light.Parent = f
	-- up
	local apex = start + Vector3.new(math.random(-6, 6), 150, math.random(-6, 6))
	TweenService:Create(f, TweenInfo.new(1.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = CFrame.new(apex) }):Play()
	task.delay(1.9, function()
		if not f.Parent then return end
		-- burst, then hang under its chute and drift down, flickering
		f.Size = Vector3.new(1.6, 1.6, 1.6)
		light.Range = 60
		light.Brightness = 5
		local sparks = Instance.new("ParticleEmitter")
		sparks.LightEmission = 1
		sparks.Speed = NumberRange.new(14, 26)
		sparks.SpreadAngle = Vector2.new(180, 180)
		sparks.Lifetime = NumberRange.new(0.6, 1.2)
		sparks.Size = NumberSequence.new(0.5, 0)
		sparks.Color = ColorSequence.new(Color3.fromRGB(255, 220, 150), Color3.fromRGB(255, 60, 30))
		sparks.Acceleration = Vector3.new(0, -30, 0)
		sparks.Rate = 0
		sparks.Parent = f
		sparks:Emit(60)
		smoke.Rate = 14
		local fall = 30
		TweenService:Create(f, TweenInfo.new(fall, Enum.EasingStyle.Linear), { CFrame = CFrame.new(apex + Vector3.new(8, -70, 4)) }):Play()
		local t0 = os.clock()
		while f.Parent and os.clock() - t0 < fall do
			light.Brightness = 4 + math.random() * 1.6
			task.wait(0.08)
		end
		TweenService:Create(light, TweenInfo.new(1.5), { Brightness = 0 }):Play()
		TweenService:Create(f, TweenInfo.new(1.5), { Transparency = 1 }):Play()
		smoke.Enabled = false
		Debris:AddItem(f, 6)
	end)
end

-- ------------------------------------------------------------------ calls
local KESTREL = Color3.fromRGB(110, 190, 220)
local CONVOY = Color3.fromRGB(120, 200, 140)

remote.OnClientEvent:Connect(function(d)
	if type(d) ~= "table" then return end
	local me = d.userId == player.UserId
	local who = me and "YOU" or string.upper(d.caller or "SURVIVOR")
	if d.kind == "flare" then
		if typeof(d.pos) == "Vector3" then flare(d.pos) end
		task.delay(2.4, function()
			say("KESTREL 2", "Red flare on the clinic roof, I see it. Inbound. Keep that pad clear.", KESTREL, 4.2)
			say("KESTREL 2", "Door gunners are hot. Get down if you're near the edge.", KESTREL, 3.4)
		end)
	elseif d.kind == "radio" then
		say(who, "Convoy, convoy, this is the marshalling yard. Survivors need pick-up, over.", C.AMBER, 3.8)
		say("JGSDF CONVOY", "Copy, marshalling yard. Rolling out of the forward base now. Hold that yard, out.", CONVOY, 4.4)
	end
end)
