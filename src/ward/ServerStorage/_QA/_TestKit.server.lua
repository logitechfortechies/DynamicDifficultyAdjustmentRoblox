-- _TestKit (Studio QA only; lives disabled in ServerStorage._QA)
-- In Play, clone into ServerScriptService and enable. Then invoke
-- ServerStorage._TestCmd:Invoke(name, ...) from the command bar / Assistant.
if not game:GetService("RunService"):IsStudio() then return end
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local ServerInventory = require(RS.HorrorGame.Modules.ServerInventory)
local hooks = SS:WaitForChild("GameHooks")
local cmd = SS:FindFirstChild("_TestCmd") or Instance.new("BindableFunction")
cmd.Name = "_TestCmd"
cmd.Parent = SS

local function player() return Players:GetPlayers()[1] end

local function log(model, hum)
	local last = hum.Health
	model:SetAttribute("HitLog", "")
	model:SetAttribute("Dmg", 0)
	hum.HealthChanged:Connect(function(h)
		local d = last - h
		last = h
		if d > 0 then
			model:SetAttribute("Dmg", (model:GetAttribute("Dmg") or 0) + d)
			local s = (model:GetAttribute("HitLog") or "") .. string.format("%.0f@%s,", d, tostring(model:GetAttribute("LastHitZone")))
			model:SetAttribute("HitLog", s:sub(-400))
		end
	end)
end

local H = {}
function H.give(list)
	local p = player()
	local out = {}
	for _, e in ipairs(list) do
		local ok, r = pcall(ServerInventory.AddItem, p, e[1], e[2] or 1)
		table.insert(out, e[1] .. "=" .. tostring(ok and r))
	end
	hooks.InventoryChanged:Fire(p)
	return table.concat(out, " ")
end
function H.clearInv()
	local p = player()
	ServerInventory.ClearPlayer(p)
	hooks.InventoryChanged:Fire(p)
	return "cleared"
end
function H.inv()
	local out = {}
	for i, s in pairs(ServerInventory.GetInventory(player())) do
		if s then table.insert(out, i .. ":" .. s.id .. "x" .. tostring(s.quantity)) end
	end
	return table.concat(out, " ")
end
function H.god()
	local p = player()
	local function hook(char)
		local hum = char:WaitForChild("Humanoid")
		hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
		hum.HealthChanged:Connect(function(h)
			if h < hum.MaxHealth then hum.Health = hum.MaxHealth end
		end)
	end
	if p.Character then hook(p.Character) end
	p.CharacterAdded:Connect(hook)
	return "god on"
end
function H.probe()
	local p = player()
	local pg = p:WaitForChild("PlayerGui")
	local old = pg:FindFirstChild("_Probe")
	if old then old:Destroy() end
	local s = script.Parent:FindFirstChild("_Probe") or SS._QA._Probe
	s = s:Clone()
	s.Enabled = true
	s.Parent = pg
	return "probe sent"
end
-- static target with a big torso; at dist studs along look (x,z) from pos
function H.target(dist, look)
	local p = player()
	local root = p.Character.HumanoidRootPart
	local old = workspace:FindFirstChild("_Target")
	if old then old:Destroy() end
	local m = Instance.new("Model")
	m.Name = "_Target"
	local torso = Instance.new("Part")
	torso.Name = "Torso"; torso.Size = Vector3.new(6, 7, 1); torso.Anchored = true
	torso.Color = Color3.fromRGB(150, 60, 60); torso.Parent = m
	local head = Instance.new("Part")
	head.Name = "Head"; head.Size = Vector3.new(2, 2, 1); head.Anchored = true; head.Parent = m
	local hrp = Instance.new("Part")
	hrp.Name = "HumanoidRootPart"; hrp.Size = Vector3.new(1, 1, 1); hrp.Anchored = true; hrp.Transparency = 1; hrp.CanCollide = false; hrp.CanQuery = false; hrp.Parent = m
	local lv = look or root.CFrame.LookVector
	lv = Vector3.new(lv.X, 0, lv.Z).Unit
	local base = root.Position + lv * (dist or 18)
	local cf = CFrame.lookAt(base, base - lv)
	torso.CFrame = cf * CFrame.new(0, 1.5, 0)
	head.CFrame = cf * CFrame.new(0, 6, 0)
	hrp.CFrame = cf
	m.PrimaryPart = hrp
	local hum = Instance.new("Humanoid")
	hum.MaxHealth = 1e6; hum.Health = 1e6
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.Parent = m
	m.Parent = workspace
	log(m, hum)
	return "target at " .. tostring(base)
end
-- the target plus see-through walls and a roof around the player, all part of
-- the target: every shot lands whatever the camera does
function H.cage(radius)
	H.target(14)
	local m = workspace._Target
	local c = player().Character.HumanoidRootPart.Position
	local R, Ht = radius or 14, 26
	local function wall(size, pos)
		local p = Instance.new("Part")
		p.Name = "Torso"; p.Size = size; p.Anchored = true
		p.Transparency = 0.7; p.Color = Color3.fromRGB(150, 60, 60)
		p.CFrame = CFrame.new(pos)
		p.Parent = m
	end
	wall(Vector3.new(2*R+2, Ht, 1), c + Vector3.new(0, Ht/2 - 4, R))
	wall(Vector3.new(2*R+2, Ht, 1), c + Vector3.new(0, Ht/2 - 4, -R))
	wall(Vector3.new(1, Ht, 2*R+2), c + Vector3.new(R, Ht/2 - 4, 0))
	wall(Vector3.new(1, Ht, 2*R+2), c + Vector3.new(-R, Ht/2 - 4, 0))
	wall(Vector3.new(2*R+2, 1, 2*R+2), c + Vector3.new(0, Ht - 4, 0))
	return "cage around " .. tostring(c)
end
function H.clearEnemies(keepTest)
	local n = 0
	local f = workspace:FindFirstChild("Enemies")
	for _, e in ipairs(f and f:GetChildren() or {}) do
		if not (keepTest and e:GetAttribute("_Test")) then e:Destroy(); n += 1 end
	end
	return "removed " .. n
end
-- real anomaly in front of the player (the director's spawn hook)
function H.enemy(template, typeName, dist)
	local p = player()
	local root = p.Character.HumanoidRootPart
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit
	local pos = root.Position + look * (dist or 6)
	local f = workspace:FindFirstChild("Enemies")
	local before = {}
	for _, e in ipairs(f and f:GetChildren() or {}) do before[e] = true end
	hooks.SpawnAnomaly:Fire(CFrame.lookAt(pos, Vector3.new(root.Position.X, pos.Y, root.Position.Z)), template, typeName, false)
	for _ = 1, 20 do
		task.wait(0.1)
		for _, e in ipairs(f and f:GetChildren() or {}) do
			if not before[e] then
				e:SetAttribute("_Test", true)
				local hum = e:FindFirstChildOfClass("Humanoid")
				if hum then log(e, hum) end
				return "spawned " .. e.Name .. " hp=" .. tostring(hum and hum.Health)
			end
		end
	end
	return "no enemy spawned"
end
local function find(name)
	local m = name and workspace:FindFirstChild(name)
	if m then return m end
	local f = workspace:FindFirstChild("Enemies")
	for _, e in ipairs(f and f:GetChildren() or {}) do if e:GetAttribute("_Test") then return e end end
	return workspace:FindFirstChild("_Target")
end
function H.read(name)
	local m = find(name)
	if not m then return "none" end
	local hum = m:FindFirstChildOfClass("Humanoid")
	local brain = nil
	pcall(function() brain = require(RS.HorrorGame.Modules.EnemyBrain).getByModel(m) end)
	return string.format("%s dmg=%s hp=%s state=%s log=%s", m.Name, tostring(m:GetAttribute("Dmg")), tostring(hum and math.floor(hum.Health)), tostring(brain and brain.state), tostring(m:GetAttribute("HitLog")))
end
function H.reset(name)
	local m = find(name)
	if m then m:SetAttribute("Dmg", 0); m:SetAttribute("HitLog", "") end
	return "reset"
end
-- freeze / unfreeze a test enemy's brain (anchor its root)
function H.anchor(on)
	local m = find()
	local r = m and m:FindFirstChild("HumanoidRootPart")
	if r then r.Anchored = on and true or false end
	return "anchored=" .. tostring(on)
end
cmd.OnInvoke = function(name, ...)
	local h = H[name]
	if not h then return "unknown " .. tostring(name) end
	local ok, r = pcall(h, ...)
	return ok and r or ("ERR " .. tostring(r))
end
