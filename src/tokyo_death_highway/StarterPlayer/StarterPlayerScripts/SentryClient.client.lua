--!nocheck
-- SentryClient (LocalScript, match places, Dec 26 2026): turns the Engineer's sentry guns. The server says where they look (Yaw, Pitch: EngineerKit),
-- this moves the head and the gun, with the weight of a real motor, and gives the sounds and the light of the shots.
local RS, RunService, Debris = game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("Debris")
local HG = RS:WaitForChild("HorrorGame")
if not require(HG:WaitForChild("Modules"):WaitForChild("PlaceConfig")).isMatch() then return end
local MK = require(HG.Modules:WaitForChild("MenuKit"))
local list = {} -- model -> its parts
local function snd(part, id, vol, speed, far)
	local s = Instance.new("Sound")
	s.SoundId, s.Volume, s.PlaybackSpeed, s.RollOffMode, s.RollOffMinDistance, s.RollOffMaxDistance, s.Parent = id, vol, speed, Enum.RollOffMode.InverseTapered, 8, far or 90, part
	return s
end
local function add(m)
	if list[m] or not m:IsA("Model") or not m:GetAttribute("Sentry") then return end
	local head, gun, base, cam = m:WaitForChild("Head", 5), m:WaitForChild("Gun", 5), m:WaitForChild("Base", 5), m:WaitForChild("Cam", 5)
	if not head or not gun or not base or not cam or not m.Parent then return end
	local B = m:GetPivot()
	local e = { B = B, head = head, gun = gun, rh = B:ToObjectSpace(head.CFrame), rg = B:ToObjectSpace(gun.CFrame), cam = cam, rc = B:ToObjectSpace(cam.CFrame), yaw = 0, pitch = 0, vy = 0, kick = 0, high = m:GetAttribute("PivotH") or 3, long = m:GetAttribute("MuzzleL") or 3 }
	list[m] = e
	m:GetAttributeChangedSignal("Lock"):Connect(function() local s = snd(head, MK.SND.click, 0.5, 1.7, 110) for i = 0, 2 do task.delay(i * 0.2, function() if s.Parent then s:Play() end end) end Debris:AddItem(s, 2) end)
	m:GetAttributeChangedSignal("Rounds"):Connect(function()
		local n = m:GetAttribute("Rounds") or 0
		if n < (e.rounds or 1e9) then e.kick = 1 end
		if n == 0 then local s = snd(head, "rbxassetid://9120094547", 0.7, 1, 80) s:Play() Debris:AddItem(s, 2) end
		e.rounds = n
	end)
	-- for its own side, close by: how whole it is (bone) and what is left of the belt (brass). No words
	local lp = game:GetService("Players").LocalPlayer
	if workspace:GetAttribute("MatchMode") ~= "War" or m:GetAttribute("WarSide") == lp:GetAttribute("WarSide") then
		local g = Instance.new("BillboardGui")
		g.Name, g.Size, g.StudsOffsetWorldSpace, g.MaxDistance, g.LightInfluence, g.AlwaysOnTop = "State", UDim2.fromOffset(74, 11), Vector3.new(0, 1.7, 0), 18, 0, true
		local function line(y, color, a, b)
			local back = Instance.new("Frame")
			back.BorderSizePixel, back.BackgroundColor3, back.BackgroundTransparency, back.Position, back.Size, back.Parent = 0, Color3.fromRGB(12, 12, 13), 0.35, UDim2.fromOffset(0, y), UDim2.new(1, 0, 0, 4), g
			local f = Instance.new("Frame")
			f.BorderSizePixel, f.BackgroundColor3, f.Size, f.Parent = 0, color, UDim2.fromScale(1, 1), back
			local function set() f.Size = UDim2.fromScale(math.clamp((m:GetAttribute(a) or 0) / math.max(1, m:GetAttribute(b) or 1), 0, 1), 1) end
			m:GetAttributeChangedSignal(a):Connect(set)
			set()
		end
		line(0, Color3.fromRGB(226, 220, 204), "WarHP", "WarMaxHP")
		line(7, Color3.fromRGB(196, 158, 88), "Rounds", "MaxRounds")
		g.Adornee, g.Parent = head, head
	end
	m.AncestryChanged:Connect(function(_, p) if not p then list[m] = nil end end)
end
local folder = workspace:WaitForChild("WarFx", 120)
if not folder then return end
folder.ChildAdded:Connect(function(m) task.wait(0.1) add(m) end)
for _, m in ipairs(folder:GetChildren()) do task.spawn(add, m) end
RunService.RenderStepped:Connect(function(dt)
	for m, e in pairs(list) do
		local ty, tp = math.rad(m:GetAttribute("Yaw") or 0), math.rad(m:GetAttribute("Pitch") or 0)
		local step = math.clamp((ty - e.yaw) * 9, -3.2, 3.2) -- radians a second
		e.vy += (step - e.vy) * math.min(1, dt * 14)
		e.yaw += e.vy * dt
		e.pitch += (tp - e.pitch) * math.min(1, dt * 9)
		e.kick = math.max(0, e.kick - dt * 14)
		local turn = e.B * CFrame.Angles(0, e.yaw, 0)
		e.head.CFrame = turn * e.rh
		local up = turn * CFrame.new(0, e.high, 0) * CFrame.Angles(e.pitch, 0, 0) * CFrame.new(0, -e.high, e.kick * 0.07)
		e.gun.CFrame, e.cam.CFrame = up * e.rg, up * e.rc -- the camera sits on the gun
	end
end)
