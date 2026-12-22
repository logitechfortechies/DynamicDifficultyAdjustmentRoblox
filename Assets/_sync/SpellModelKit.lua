-- SpellModelKit (ModuleScript, ServerStorage; Studio tool, Dec 22 2026): builds the spell models of
-- ReplicatedStorage.HorrorGame.SpellAssets from their uploaded FBX + baked PBR maps (ids: SpellModelIds).
--   require(game.ServerStorage.SpellModelKit:Clone()).build()             every model in SpellModelIds
--   require(game.ServerStorage.SpellModelKit:Clone()).build("SK_Kiri")    one
-- Sources: Tools\ward_kit\spell_yokai.py (five new) and spell_old20.py (the rebuilt older ones) -> Assets\Spells_Unknown.
-- Uploaded FBX comes in turned 180 degrees about Y; the turn below puts it back.
local M = {}
local function id(n) return n and n ~= "" and ("rbxassetid://" .. n) or "" end

-- models put together from one piece
local AFTER = {}
function AFTER.SK_Shimenawa(model) -- one eighth of the ward, eight times round the circle
	local seg = model:GetChildren()
	for k = 1, 7 do
		for _, p in ipairs(seg) do
			local c = p:Clone()
			c.CFrame = CFrame.Angles(0, k * math.pi / 4, 0) * p.CFrame
			c.Parent = model
		end
	end
end
function AFTER.SK_Kanashibari(model, folder) -- the straight run of chain is thrown out by the cast: its own model
	local run = Instance.new("Model")
	run.Name = "SK_Chain"
	for _, p in ipairs(model:GetChildren()) do if p.Name:match("^Run") then p.Parent = run end end
	run.WorldPivot = CFrame.new()
	local old = folder:FindFirstChild("SK_Chain")
	if old then old:Destroy() end
	run.Parent = folder
end

function M.build(only)
	local folder = game:GetService("ReplicatedStorage").HorrorGame.SpellAssets
	local ids = require(script.Parent and script.Parent:FindFirstChild("SpellModelIds") or game:GetService("ServerStorage").SpellModelIds:Clone())
	local log = {}
	for name, a in pairs(ids) do
		if not only or only == name then
			local ok, got = pcall(function() return game:GetService("InsertService"):LoadAsset(a.model) end)
			if not ok then
				table.insert(log, name .. " FAILED " .. tostring(got))
			else
				local model = Instance.new("Model")
				model.Name = name
				local n = 0
				for _, p in ipairs(got:GetDescendants()) do
					if p:IsA("MeshPart") and p.Name ~= "Handle" then
						for _, c in ipairs(p:GetChildren()) do c:Destroy() end
						p.CFrame = CFrame.Angles(0, math.pi, 0) * p.CFrame
						p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = true, false, false, false, true
						p.Material = Enum.Material.SmoothPlastic
						p.Color = Color3.fromRGB(163, 162, 165)
						p.TextureID = ""
						pcall(function() p.DoubleSided = true end)
						pcall(function() p.CollisionFidelity = Enum.CollisionFidelity.Box end)
						pcall(function() p.RenderFidelity = Enum.RenderFidelity.Automatic end)
						local base = p.Name:match("^(.-)_%d+$") or p.Name
						local g = a.groups[a.parts[base]]
						if g then
							local sa = Instance.new("SurfaceAppearance")
							sa.ColorMap, sa.NormalMap, sa.RoughnessMap, sa.MetalnessMap = id(g[1]), id(g[2]), id(g[3]), id(g[4])
							sa.Parent = p
						end
						p.Parent = model
						n += 1
					end
				end
				got:Destroy()
				if AFTER[name] then AFTER[name](model, folder) end
				model.WorldPivot = CFrame.new()
				model:SetAttribute("Dec22", true)
				local old = folder:FindFirstChild(name)
				if old then old:Destroy() end
				model.Parent = folder
				table.insert(log, ("%s: %d parts"):format(name, n))
			end
		end
	end
	table.sort(log)
	return table.concat(log, "\n")
end

return M
