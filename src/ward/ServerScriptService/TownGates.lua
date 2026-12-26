--!nocheck
-- TownGates (ServerScriptService module, Dec 25 2026): the big shutter in the underpass, the pumps, the lift under the castle.
-- Survival: the shutter and the lift work from the start. Story: TownStory opens them. War: both stay shut.
local RS, Players, RunService = game:GetService("ReplicatedStorage"), game:GetService("Players"), game:GetService("RunService")
local Remotes = RS:WaitForChild("HorrorGame"):WaitForChild("Remotes")
local G = { open = false, lift = false }
local V3 = Vector3.new
local fade = Remotes:FindFirstChild("TownFade") or Instance.new("RemoteEvent")
fade.Name, fade.Parent = "TownFade", Remotes
local under
local function snd(part, id, vol, pitch, len)
	local s = Instance.new("Sound")
	s.SoundId, s.Volume, s.PlaybackSpeed, s.RollOffMode, s.RollOffMinDistance, s.RollOffMaxDistance, s.Parent = id, vol, pitch or 1, Enum.RollOffMode.InverseTapered, 14, 160, part
	s:Play()
	task.delay(len or 6, function() s:Destroy() end)
end
function G.prompt(part, action, object, hold, dist, name)
	local pr = Instance.new("ProximityPrompt")
	pr.Name, pr.ActionText, pr.ObjectText, pr.HoldDuration, pr.MaxActivationDistance, pr.RequiresLineOfSight = name or "TownPrompt", action, object, hold or 1.5, dist or 10, false
	pr.Parent = part
	return pr
end
-- an invisible handle part at a model's service point (or in front of it)
function G.handle(m, off)
	local h = m:FindFirstChild("Handle")
	if h then return h end
	h = Instance.new("Part")
	h.Name, h.Anchored, h.CanCollide, h.CanQuery, h.CanTouch, h.Transparency, h.Size = "Handle", true, false, false, false, 1, V3(0.4, 0.4, 0.4)
	local root = m:FindFirstChild("Root") or m.PrimaryPart
	local a
	for _, x in ipairs(root and root:GetChildren() or {}) do if x:IsA("Attachment") and x:GetAttribute("Kind") == "svc" then a = x end end
	h.CFrame = a and a.WorldCFrame or (m:GetPivot() * CFrame.new(off or V3(0, 4, 0)))
	h.Parent = m
	return h
end
function G.piece(name) under = under or workspace:WaitForChild("WardDistricts"):WaitForChild("Town"):WaitForChild("Under") return under:FindFirstChild(name) end

function G.openShutter(quiet)
	if G.open then return end
	G.open = true
	local d = G.piece("UnderDoor")
	if not d then return end
	local h = d:FindFirstChild("Handle")
	if h then h:Destroy() end
	local a = d:GetPivot()
	if quiet then d:PivotTo(a + V3(0, 10.2, 0)) return end
	local root = d:FindFirstChild("Root")
	snd(root, "rbxassetid://9120823488", 1.4, 0.7, 6)
	if _G.ReportEnemyNoise then pcall(_G.ReportEnemyNoise, a.Position, 70) end
	task.spawn(function()
		local t0 = os.clock()
		while true do
			local k = math.min((os.clock() - t0) / 4.5, 1)
			d:PivotTo(a + V3(0, 10.2 * k * k * (3 - 2 * k), 0))
			if k >= 1 then break end
			RunService.Heartbeat:Wait()
		end
	end)
end
function G.closeShutter()
	if not G.open then return end
	G.open = false
	local d = G.piece("UnderDoor")
	if d then d:PivotTo(d:GetPivot() - V3(0, 10.2, 0)) end
end

-- the lift: whoever stands on it goes along. The ride is a short black screen
local busy = false
local function ride(from, to)
	if busy then return end
	busy = true
	local a, b = from:GetPivot(), to:GetPivot()
	snd(from:FindFirstChild("Root"), "rbxassetid://9120823488", 1, 0.85, 5)
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local c = p.Character
		local r = c and c:FindFirstChild("HumanoidRootPart")
		if r then local l = a:PointToObjectSpace(r.Position) if math.abs(l.X) < 8.5 and math.abs(l.Z) < 9 and l.Y > -2 and l.Y < 9 then table.insert(list, { p, c, r }) fade:FireClient(p, 0.6, 2.2) end end
	end
	task.wait(0.8)
	for _, x in ipairs(list) do pcall(function() x[1]:RequestStreamAroundAsync(b.Position, 4) end) end
	for i, x in ipairs(list) do
		if x[2].Parent then
			local l = a:ToObjectSpace(x[2]:GetPivot())
			x[2]:PivotTo(b * CFrame.new(math.clamp(l.X, -5, 5), l.Y + 0.4, math.clamp(l.Z, -4, 4)) * l.Rotation)
			x[3].AssemblyLinearVelocity = V3()
		end
	end
	local rb = to:FindFirstChild("Root")
	if rb then snd(rb, "rbxassetid://9120823488", 1, 0.85, 4) end
	task.wait(2)
	busy = false
end
G.rode = Instance.new("BindableEvent")
function G.powerLift(on)
	G.lift = on
	local a, b = G.piece("Lift"), G.piece("LiftTop")
	if not a or not b then return end
	for i, m in ipairs({ a, b }) do
		local h = G.handle(m)
		local pr = h:FindFirstChild("LiftPrompt")
		if not pr then
			pr = G.prompt(h, i == 1 and "Ride up" or "Ride down", i == 1 and "Lift to the castle" or "Lift to the well", 0.8, 11, "LiftPrompt")
			pr.Triggered:Connect(function() if G.lift then ride(i == 1 and a or b, i == 1 and b or a) G.rode:Fire(i) end end)
		end
		pr.Enabled = on
	end
end
function G.start(mode)
	if mode == "War" then G.powerLift(false) return end
	if mode ~= "Campaign" then
		local d = G.piece("UnderDoor")
		local h = d and G.handle(d, V3(0, 4.6, -1.2))
		if h then local pr = G.prompt(h, "Open", "Army shutter", 2, 11) pr.Triggered:Once(function(p) G.openShutter() end) end
		G.powerLift(true)
	else G.powerLift(false) end
end
return G
