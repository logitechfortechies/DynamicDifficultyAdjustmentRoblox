-- DirectorKit (ModuleScript, ServerStorage; Studio tool, Dec 23 2026): builds ReplicatedStorage
-- .HorrorGame.DirectorModels (Signal 121.5 and Oracle Kagura) from the uploaded FBX + baked maps.
--   require(game.ServerStorage.DirectorKit:Clone()).build()          both
--   require(game.ServerStorage.DirectorKit:Clone()).build("Oracle")  one
-- Source: Tools\ward_kit\director_kit.py -> Assets\Directors_HQ. Uploaded FBX comes in turned 180
-- degrees about Y; the turn below puts it back. Run it again (.retry()) if a texture is refused:
-- SurfaceAppearance uploads are rate limited.
local M = {}
local AS, IS = game:GetService("AssetService"), game:GetService("InsertService")
local function id(n) return "rbxassetid://" .. n end

local KITS = {
	Signal = {
		model = 131489279324347,
		tex = { -- colour, normal, roughness, metal
			a = { "98275478607218", "124444801641823", "138930633163387", "91033429015399" },
			b = { "123739831553129", "118641984208584", "78047623328562", "128138352611469" },
			c = { "76946046664465", "74100197445628", "77436340361081", "124560100929513" },
			d = { "81860258003188", "131249057094863", "104188656804091", "111533664836753" },
			e = { "81184715864612", "91606373495557", "72292872090977", "113723536862023" },
		},
		group = { TV = "a", Screen = "a", Mask = "b", Jaw = "b", Rack = "c", Reel = "c", Lantern = "c", Coat = "d", Arms = "e", Ropes = "e" },
		copies = { Reel = { "ReelL", "ReelR" }, Lantern = { "Lantern1", "Lantern2" } },
		target = { TV = true, Mask = true, Coat = true, Rack = true, Arms = true },
		worldOnly = { Ropes = true },
		hull = { TV = true, Coat = true, Mask = true },
		-- borrowed catalog parts: press microphones under his chin, an old radio handset on the rack
		ugc = {
			{ "PressMics", "101444306529065", "139600612582535", 2.0, CFrame.new(0, 0.12, -0.86) },
			{ "Handset", "104418419496322", "124756531399328", 0.95, CFrame.new(-0.72, -0.95, -0.62) * CFrame.Angles(0, 0, math.rad(90)) },
		},
	},
	Oracle = {
		model = 125856307315653,
		tex = {
			a = { "118396414259311", "113402070172558", "124778440041911", "97927623803107" },
			b = { "93949648650390", "101167351895509", "128306168492212", "136176220865875" },
			c = { "76718108809381", "109534244063773", "101870892228132", "114437544547982" },
			d = { "136110403122911", "94073017364900", "126549661360314", "136176220865875" },
			e = { "93526982718520", "135421925854943", "137759461756712", "136176220865875" },
		},
		group = { Mask = "a", Crown = "a", Hair = "b", Mirror = "c", Suzu = "c", Magatama = "c", Robe = "d", Chihaya = "e" },
		copies = { Magatama = { "Magatama1", "Magatama2", "Magatama3", "Magatama4" } },
		target = {}, worldOnly = {}, hull = {},
		-- white fox tails, and a hair ornament with dark red ribbons
		ugc = {
			{ "Tails", "133160004305787", "122121404696179", 4.4, CFrame.new(0, -0.35, 1.85) * CFrame.Angles(0, math.rad(90), 0) },
			{ "Ornament", "130736743945791", "73034261785504", 2.15, CFrame.new(0, 1.78, -0.42) },
		},
	},
}

local function still(p)
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = true, false, false, false, true
	p.Material = Enum.Material.SmoothPlastic
end

function M.build(only)
	local HG = game:GetService("ReplicatedStorage").HorrorGame
	local store = HG:FindFirstChild("DirectorModels")
	if not store then
		store = Instance.new("Folder")
		store.Name = "DirectorModels"
		store.Parent = HG
	end
	local log = {}
	for name, k in KITS do
		if not only or only == name then
			local got = IS:LoadAsset(k.model)
			local m = Instance.new("Model")
			m.Name = name
			local root = Instance.new("Part")
			root.Name, root.Size, root.Transparency = "Root", Vector3.one * 0.5, 1
			still(root)
			root.CFrame = CFrame.new()
			root.Parent = m
			m.PrimaryPart = root
			for _, p in got:GetDescendants() do
				if p:IsA("MeshPart") and p.Name ~= "Handle" then
					for _, c in p:GetChildren() do c:Destroy() end
					p.CFrame = CFrame.Angles(0, math.pi, 0) * p.CFrame
					still(p)
					p.Color = Color3.fromRGB(163, 162, 165)
					p.TextureID = ""
					p.DoubleSided = true
					local base = p.Name:match("^(.-)_%d+$") or p.Name
					p.CollisionFidelity = k.hull[base] and Enum.CollisionFidelity.Hull or Enum.CollisionFidelity.Box
					p.RenderFidelity = Enum.RenderFidelity.Automatic
					if k.target[base] then p:SetAttribute("Target", true) end
					if k.worldOnly[base] then p:SetAttribute("WorldOnly", true) end
					local t = k.tex[k.group[base]]
					if t then
						local sa = Instance.new("SurfaceAppearance")
						sa.ColorMap, sa.NormalMap, sa.RoughnessMap, sa.MetalnessMap = id(t[1]), id(t[2]), id(t[3]), id(t[4])
						sa.Parent = p
					else
						table.insert(log, "no texture for " .. p.Name)
					end
					p.Parent = m
				end
			end
			got:Destroy()
			for part, names in k.copies do
				local p = m:FindFirstChild(part)
				for i, n in names do
					local q = i == #names and p or p:Clone()
					q.Name = n
					q.Parent = m
				end
			end
			if name == "Signal" then -- the lamp on the front panel: red while he is on the air
				local l = Instance.new("Part")
				l.Shape, l.Name, l.Size = Enum.PartType.Ball, "Lamp", Vector3.one * 0.10
				still(l)
				l.Color, l.CFrame = Color3.fromRGB(58, 12, 9), CFrame.new(-0.76, 0.665, -0.925)
				l.Parent = m
			end
			for _, u in k.ugc do
				local ok, p = pcall(function() return AS:CreateMeshPartAsync(Content.fromUri(id(u[2]))) end)
				if ok then
					local s = p.Size
					p.Name, p.TextureID = u[1], id(u[3])
					p.Size = s * (u[4] / math.max(s.X, s.Y, s.Z))
					still(p)
					p.CFrame = u[5]
					p.DoubleSided = true
					p.Parent = m
				else
					table.insert(log, u[1] .. " failed: " .. tostring(p))
				end
			end
			m.WorldPivot = CFrame.new()
			m:SetAttribute("Dec23", true)
			local old = store:FindFirstChild(name)
			if old then old:Destroy() end
			m.Parent = store
			table.insert(log, ("%s: %d pieces"):format(name, #m:GetChildren() - 1))
		end
	end
	return table.concat(log, "\n")
end

-- set the maps again, slowly (the texture packs are rate limited)
function M.retry()
	local n = 0
	for _, sa in game:GetService("ReplicatedStorage").HorrorGame.DirectorModels:GetDescendants() do
		if sa:IsA("SurfaceAppearance") then
			local c = sa.ColorMap
			sa.ColorMap = ""
			sa.ColorMap = c
			n += 1
			task.wait(1.6)
		end
	end
	return n
end

return M
