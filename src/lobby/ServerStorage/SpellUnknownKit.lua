-- SpellUnknownKit (ModuleScript, ServerStorage; Studio tool): puts the ??? spell models into
-- ReplicatedStorage.HorrorGame.SpellAssets from their uploaded FBX + baked PBR maps (Dec 22 2026).
--   require(game.ServerStorage.SpellUnknownKit:Clone()).build()            all of them
--   require(game.ServerStorage.SpellUnknownKit:Clone()).build("SK_Hyakki") one
-- Source: Tools\ward_kit\spell_unknown.py -> Assets\Spells_Unknown. Uploaded FBX comes in turned 180 degrees about Y;
-- the turn below puts it back, so each part's CFrame in the template is its offset from its own joint (SpellUnknownFx).
local M = {}
local function id(n) return n and ("rbxassetid://" .. n) or "" end

-- group = { color, normal, rough, metal }
M.ASSETS = {
	SK_Hyakki = { model = 128826304555078, parts = { ["Standard"] = "a", ["Mask"] = "b", ["Drum"] = "c" },
		groups = { a = { "125648203614357", "116754868283939", "70997464395896", "80400091788079" }, b = { "102402853186048", "71512971989594", "77110148367530" }, c = { "131366660825862", "111680323469289", "110562386037498", "130532732186627" } } },
	SK_HyakkiFuda = { model = 135140138792308, parts = { ["Fuda"] = "a" },
		groups = { a = { "100188510124079", "107576666128247", "97112427814033" } } },
	SK_Katashiro = { model = 82868879515893, parts = { ["Body"] = "a", ["ArmR"] = "b", ["ArmL"] = "b" },
		groups = { a = { "72828355406246", "90784087581589", "71869690007490" }, b = { "80499050639049", "104064951306346", "91955028711542", "77921809478272" } } },
	SK_Gashadokuro = { model = 125437878761403, parts = { ["Skull"] = "a", ["Jaw"] = "a", ["Spine"] = "b", ["Ribs"] = "b", ["UpperArm"] = "c", ["ForeArm"] = "c", ["HandR"] = "c", ["HandL"] = "c" },
		groups = { a = { "128731057816364", "101799772671413", "130575976967134" }, b = { "125867988759108", "127410561402365", "104495804550175" }, c = { "79135652643235", "122548525112226", "139946206476346", "112321939923720" } } },
	SK_Oboroguruma = { model = 137788146872780, parts = { ["Cart"] = "a", ["Face"] = "b", ["Wheel"] = "c", ["Roof"] = "d" },
		groups = { a = { "106357537787896", "139614685091588", "134149592949538" }, b = { "73778178883934", "90670580054834", "97777078635697" }, c = { "89152750567972", "124713875515282", "86373558228948", "74259477498058" }, d = { "85180867819464", "88303877744453", "82279188263142", "86365403304658" } } },
	SK_Susanoo = { model = 132937197273861, parts = { ["Kusanagi"] = "a", ["Magatama"] = "b", ["Trunk"] = "b", ["Slab"] = "c", ["Rail"] = "c", ["Sign"] = "c" },
		groups = { a = { "106931118988234", "118280019010281", "114266644066313", "137093719501987" }, b = { "102633715059108", "82791255068930", "104746959649685" }, c = { "73875635415317", "96320351697421", "91096294136329", "122821517093616" } } },
	SK_SusanooStorm = { model = 73391931447561, cloud = true, parts = { ["*"] = "a" },
		groups = { a = { "117444354036032", "92246467578765" } } },
}

function M.build(only)
	local folder = game:GetService("ReplicatedStorage").HorrorGame.SpellAssets
	local log = {}
	for name, a in pairs(M.ASSETS) do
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
						pcall(function() p.DoubleSided = true end) -- cloth and paper are single sheets
						p.TextureID = ""
						pcall(function() p.CollisionFidelity = Enum.CollisionFidelity.Box end)
						pcall(function() p.RenderFidelity = Enum.RenderFidelity.Automatic end)
						local base = p.Name:match("^(.-)_%d+$") or p.Name
						local g = a.groups[a.parts[base] or a.parts["*"]]
						if g then
							local sa = Instance.new("SurfaceAppearance")
							sa.ColorMap, sa.NormalMap, sa.RoughnessMap, sa.MetalnessMap = id(g[1]), id(g[2]), id(g[3]), id(g[4])
							if a.cloud then
								sa.AlphaMode = Enum.AlphaMode.Transparency
								p.CastShadow = false
								p.Color = Color3.fromRGB(78, 86, 96) -- what shows for a blink before the cloud sheet has streamed in
								pcall(function() p.DoubleSided = true end)
							end
							sa.Parent = p
						end
						p.Parent = model
						n += 1
					end
				end
				got:Destroy()
				model.WorldPivot = CFrame.new()
				model:SetAttribute("Dec22", true)
				local old = folder:FindFirstChild(name)
				if old then old:Destroy() end
				model.Parent = folder
				table.insert(log, ("%s: %d parts"):format(name, n))
			end
		end
	end
	return table.concat(log, "\n")
end

return M
