-- LauncherServer (ModuleScript, ServerScriptService, Dec 24 2026): the Carl Gustaf's 84mm shell. WeaponServer has already
-- checked the shot (owner, ammo, rate); this flies the shell on the server, blows it up where it lands (DestructionService,
-- credited to the shooter) and burns whatever stands behind the gun (perk BACKBLAST). What you see is LauncherFx, on the
-- clients: they get one message when it leaves and one when it lands.
local Players, RS, RunService = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("RunService")
local remotes = RS:WaitForChild("HorrorGame"):WaitForChild("Remotes")
local fx = remotes:FindFirstChild("LauncherFx") or Instance.new("RemoteEvent")
fx.Name, fx.Parent = "LauncherFx", remotes
local EnemyBrain = require(RS.HorrorGame.Modules:WaitForChild("EnemyBrain"))
local M = {}
local SPEED, DROP, LIFE, TUBE = 230, 20, 3.2, 2.6
local n = 0

local function burn(player, char, origin, dir, perk)
	local reach = tonumber(perk.back) or 14
	local back = origin - dir * TUBE
	local enemies = workspace:FindFirstChild("Enemies")
	for _, e in ipairs(enemies and enemies:GetChildren() or {}) do
		local h, p = e:FindFirstChildOfClass("Humanoid"), e:FindFirstChild("Torso") or e:FindFirstChild("HumanoidRootPart")
		if h and p and h.Health > 0 then
			local v = p.Position - back
			local along = v:Dot(-dir)
			if along > -1 and along < reach and (v + dir * along).Magnitude < 3 + along * 0.4 then
				local k = 1 - math.max(0, along) / reach * 0.6
				local flat = -dir * Vector3.new(1, 0, 1)
				flat = flat.Magnitude > 0.05 and flat.Unit or Vector3.zAxis
				e:SetAttribute("LastHitBy", player.UserId)
				e:SetAttribute("LastHitDirX", flat.X)
				e:SetAttribute("LastHitDirY", 0.4)
				e:SetAttribute("LastHitDirZ", flat.Z)
				e:SetAttribute("LastShotRagdollForce", 80 * k)
				e:SetAttribute("LastHitZone", "Torso")
				e:SetAttribute("LastHitKind", "explosive")
				h:TakeDamage(130 * k)
				if h.Health > 0 then
					local b = EnemyBrain.getByModel(e)
					if b and b.knockDown then pcall(b.knockDown, b, player, 0, 60 * k) end
				end
			end
		end
	end
end

function M.fire(player, char, origin, dir, stats, damage)
	n += 1
	local shot = n
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip = { char }
	for _, f in ipairs({ "SpellFx", "DroppedItems", "DroppedBags" }) do
		local o = workspace:FindFirstChild(f)
		if o then table.insert(skip, o) end
	end
	params.FilterDescendantsInstances = skip
	fx:FireAllClients("fire", shot, player, origin, dir, SPEED, DROP, char, stats.modelName)
	if player:GetAttribute("InGame") == true then burn(player, char, origin, dir, stats.perk or {}) end
	local pos, vel, t0 = origin, dir * SPEED, os.clock()
	local conn
	local function land(at, hit)
		conn:Disconnect()
		fx:FireAllClients("land", shot, at)
		if player.Parent and player:GetAttribute("InGame") ~= true then return end -- the range in the Sanctuary: a puff, no blast
		local opts = { radius = tonumber(stats.blast) or 18, damage = damage, building = 900, hurtPlayers = 60, kind = "missile", player = player, noise = 380 }
		if _G.TLN_Explode then
			_G.TLN_Explode(at + (hit and hit.Normal or Vector3.yAxis) * 0.6, opts)
		else
			local hooks = game:GetService("ServerStorage"):FindFirstChild("GameHooks")
			local ev = hooks and hooks:FindFirstChild("Explode")
			if ev then ev:Fire(at, opts) end
		end
	end
	conn = RunService.Heartbeat:Connect(function(dt)
		dt = math.min(dt, 0.1)
		vel -= Vector3.new(0, DROP * dt, 0)
		local step = vel * dt
		local hit = workspace:Raycast(pos, step, params)
		-- grass, light beams, name tags: things you can walk through don't stop it, bodies do
		local guard = 0
		local function solid(p)
			if p.CanCollide then return true end
			local m = p:FindFirstAncestorOfClass("Model")
			return m ~= nil and m:FindFirstChildOfClass("Humanoid") ~= nil
		end
		while hit and not solid(hit.Instance) and guard < 6 do
			guard += 1
			table.insert(skip, hit.Instance)
			params.FilterDescendantsInstances = skip
			hit = workspace:Raycast(pos, step, params)
		end
		if hit then return land(hit.Position, hit) end
		pos += step
		if os.clock() - t0 > LIFE then land(pos) end
	end)
end
return M

-- (guns 5) Jan 2 2027
