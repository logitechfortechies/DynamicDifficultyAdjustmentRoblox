--!nocheck
-- PointServer (Script, all three places) - Dec 26 2026: passes on who points at what and who marks whom (PointClient). In a WAR only your own
-- side sees it. A mark on enemies takes its time (NEED), needs a free line of sight and lasts 15 to 10 seconds, the more at once the shorter (the Great Nation: half of it).
local RS, Players = game:GetService("ReplicatedStorage"), game:GetService("Players")
local HG = RS:WaitForChild("HorrorGame")
local Remotes = HG:WaitForChild("Remotes")
local remote = Remotes:FindFirstChild("PointAt") or Instance.new("RemoteEvent")
remote.Name, remote.Parent = "PointAt", Remotes
local okP, Perk = pcall(require, HG:WaitForChild("Modules"):WaitForChild("NationPerk", 10))
local KIND = { thing = true, place = true, friend = true }
local NEED = 2.7
local War = require(HG:WaitForChild("Modules"):WaitForChild("WarConfig")) -- markTime: 1 enemy 15 s ... 5 and more 10 s
local last, begun = {}, {}
Players.PlayerRemoving:Connect(function(p) last[p], begun[p] = nil, nil end)
local function war() return workspace:GetAttribute("MatchMode") == "War" end
local function sideOf(m)
	local p = Players:GetPlayerFromCharacter(m)
	if p then return p:GetAttribute("WarSide"), p end
	return m:GetAttribute("Side")
end
local function foe(p, m) -- a person or a vehicle that is not on p's side
	if m:FindFirstChild("Chassis") then
		for _, s in ipairs(m:FindFirstChild("Seats") and m.Seats:GetChildren() or {}) do
			local o = (s:IsA("Seat") or s:IsA("VehicleSeat")) and s.Occupant
			if o and o.Parent then return foe(p, o.Parent) end
		end
		return war() and m:GetAttribute("WarSide") ~= nil and m:GetAttribute("WarSide") ~= p:GetAttribute("WarSide")
	end
	local h = m:FindFirstChildOfClass("Humanoid")
	if not h or h.Health <= 0 then return false end
	local s, q = sideOf(m)
	if war() then return s == nil or s ~= p:GetAttribute("WarSide") end
	return q == nil and workspace:FindFirstChild("Enemies") ~= nil and m:IsDescendantOf(workspace.Enemies)
end
local rp = RaycastParams.new()
rp.FilterType, rp.RespectCanCollide = Enum.RaycastFilterType.Exclude, true
remote.OnServerEvent:Connect(function(p, kind, pos, what)
	local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
	local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then return end
	if kind == "begin" then if not begun[p] or os.clock() - begun[p] > 1 then begun[p] = os.clock() end return end
	if typeof(pos) ~= "Vector3" or pos ~= pos or (pos - root.Position).Magnitude > 700 then return end
	local send
	if kind == "enemy" then
		if type(what) ~= "table" or not begun[p] or os.clock() - begun[p] < NEED or (p:GetAttribute("MarkReady") or 0) > workspace:GetServerTimeNow() then return end
		begun[p] = nil
		local eye = (pos - root.Position).Magnitude < 60 and pos or root.Position + Vector3.new(0, 2, 0) -- the camera hangs a little behind you, or over your vehicle
		send = {}
		for i = 1, math.min(#what, 12) do
			local m = what[i]
			if typeof(m) == "Instance" and m:IsA("Model") and m:IsDescendantOf(workspace) and foe(p, m) then
				local at = m:FindFirstChild("Chassis") or m:FindFirstChild("Head") or m:FindFirstChild("HumanoidRootPart")
				if at and (at.Position - eye).Magnitude < 720 then
					rp.FilterDescendantsInstances = { p.Character, m, workspace:FindFirstChild("Enemies"), workspace:FindFirstChild("Vehicles"), workspace:FindFirstChild("WarFx"), workspace:FindFirstChild("SpellFx") }
					if not workspace:Raycast(eye, (at.Position + Vector3.new(0, 1.5, 0) - eye) * 0.98, rp) then
						local q = Players:GetPlayerFromCharacter(m)
						send[#send + 1] = { m, okP and q and war() and Perk.of(q).mark or 1 }
					end
				end
			end
		end
		if #send == 0 then return end
		for _, e in ipairs(send) do e[2] *= War.markTime(#send) end
		p:SetAttribute("MarkReady", workspace:GetServerTimeNow() + War.markRest(#send))
		p:SetAttribute("MarkRest", War.markRest(#send)) -- (PointClient shows it)
	else
		if not KIND[kind] or os.clock() - (last[p] or 0) < 0.6 then return end
		last[p] = os.clock()
		send = typeof(what) == "Instance" and what:IsDescendantOf(workspace) and what or nil
	end
	for _, q in ipairs(Players:GetPlayers()) do
		local r = q.Character and q.Character:FindFirstChild("HumanoidRootPart")
		local mine = not war() or q:GetAttribute("WarSide") == p:GetAttribute("WarSide")
		if q == p or (mine and r and (r.Position - root.Position).Magnitude < 900) then remote:FireClient(q, p, kind, pos, send) end
	end
end)
