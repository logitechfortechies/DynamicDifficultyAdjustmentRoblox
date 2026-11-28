-- AllyKit (edit-time tool, Nov 20 2026)
--
-- The ally cast, high-poly R6 (Tools\ward_kit\ally_r6.py + ally_cast.py, headless Blender):
--   AK_Soldier     JGSDF rifleman
--   AK_Medic       JGSDF medic (treats wounds)
--   AK_Officer     Capt. H. Arai, 2nd Company (gives orders)
--   AK_Police      Officer Sato, Kamiyama Street koban (spare rounds)
--   AK_Firefighter Shimokawa fire brigade
--   AK_Worker      Hoshizora tunnel worker (shares supplies)
--   AK_Doctor      Dr. Ayako Mori, clinic quarantine wing (treats wounds, unarmed)
--   AK_Keeper      the shrine keeper of Kamiyama (blessing, unarmed)
-- build(name) / buildAll() load the uploads into ServerStorage.AllyTemplates.<name>, each a
-- Model with a Visual folder of MeshParts named "<Limb>_<Tail>" in R6 body space (torso centre
-- at the origin, front -Z), styled from STYLE below. AllyService welds them onto an R6 rig.
-- Same module in the ward and the lobby.
--
-- Nov 21 2026: build() uses the LITE uploads by default (Tools\ward_kit\ally_lite.py): one MeshPart per
-- limb ("<Limb>_Body") whose faces sample a shared palette through a SurfaceAppearance (colour /
-- roughness / metalness), plus a Neon "<Limb>_Lamp" where there is one. 6-7 parts and <= ~11k
-- triangles per ally instead of 23-52 parts. build(name, false) still loads the old per-colour uploads.
--
--   require(game.ServerStorage.AllyKit:Clone()).buildAll()

local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")

local AK = {}
AK.ASSETS = {
	AK_Soldier = 74748768609688,
	AK_Police = 102582180678371,
	AK_Medic = 106096176358123,
	AK_Officer = 115965166375679,
	AK_Firefighter = 99059579232462,
	AK_Worker = 91010529374390,
	AK_Doctor = 73386969433635,
	AK_Keeper = 134972683993337,
}

-- optimised uploads (ally_lite.py) and the shared palette images
AK.LITE = {
	AK_Soldier = 138232379366720,
	AK_Police = 110831671817065,
	AK_Medic = 108549908301518,
	AK_Officer = 112442577873563,
	AK_Firefighter = 73548066298669,
	AK_Worker = 124918553214137,
	AK_Doctor = 123197134459014,
	AK_Keeper = 135504906935335,
}
AK.PALETTE = {
	Color = "rbxassetid://126872559637736",
	Rough = "rbxassetid://128054471509394",
	Metal = "rbxassetid://90308939991453",
}

local M = Enum.Material
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
-- { material, colour, transparency?, castShadow? }
AK.STYLE = {
	-- JGSDF
	Uniform = { M.Fabric, rgb(112, 118, 82) }, CamoG = { M.Fabric, rgb(52, 72, 42) }, CamoB = { M.Fabric, rgb(96, 72, 48) },
	Gear = { M.Fabric, rgb(78, 86, 58) }, Strap = { M.Fabric, rgb(62, 60, 48) }, Pack = { M.Fabric, rgb(92, 86, 64) },
	Pad = { M.Rubber, rgb(52, 54, 48) }, Mag = { M.Metal, rgb(30, 30, 32) }, Helmet = { M.Fabric, rgb(84, 92, 62) },
	Glove = { M.Leather, rgb(22, 22, 22) }, Boot = { M.Leather, rgb(34, 28, 24) },
	-- shared
	Skin = { M.SmoothPlastic, rgb(234, 184, 146) }, Face = { M.SmoothPlastic, rgb(24, 20, 20) },
	Glint = { M.SmoothPlastic, rgb(250, 250, 250) }, Brow = { M.SmoothPlastic, rgb(36, 30, 28) },
	Grey = { M.SmoothPlastic, rgb(176, 174, 170) }, Hair = { M.SmoothPlastic, rgb(30, 24, 26) },
	Patch = { M.Fabric, rgb(236, 236, 230) }, Sun = { M.Fabric, rgb(196, 24, 32) },
	Metal = { M.Metal, rgb(98, 100, 104) }, Rubber = { M.Rubber, rgb(18, 18, 18) },
	Lens = { M.Glass, rgb(40, 70, 70), 0.05 }, Yellow = { M.SmoothPlastic, rgb(240, 186, 24) },
	Black = { M.SmoothPlastic, rgb(22, 22, 24) }, White = { M.SmoothPlastic, rgb(236, 236, 232) },
	Orange = { M.Fabric, rgb(250, 110, 20) }, Red = { M.SmoothPlastic, rgb(190, 30, 30) },
	Paper = { M.SmoothPlastic, rgb(226, 220, 198) }, Wood = { M.Wood, rgb(150, 110, 70) },
	Gold = { M.Metal, rgb(214, 170, 64) }, Leather = { M.Leather, rgb(84, 54, 34) },
	ShoeBlack = { M.Leather, rgb(20, 20, 22) }, Reflect = { M.Foil, rgb(205, 205, 205) },
	Green = { M.SmoothPlastic, rgb(40, 140, 72) }, Lamp = { M.Neon, rgb(255, 240, 200), 0, false },
	-- police / fire / works
	Navy = { M.Fabric, rgb(32, 40, 66) }, Hiviz = { M.Fabric, rgb(196, 222, 46) },
	Turnout = { M.Fabric, rgb(38, 44, 62) }, Work = { M.Fabric, rgb(52, 56, 66) },
	Khaki = { M.Fabric, rgb(150, 134, 98) }, Tabi = { M.Fabric, rgb(34, 36, 52) },
	Cotton = { M.Fabric, rgb(228, 226, 214) }, RubberRed = { M.Rubber, rgb(168, 40, 32) },
	-- clinic
	Coat = { M.Fabric, rgb(242, 242, 238) }, Scrub = { M.Fabric, rgb(64, 138, 140) },
	Latex = { M.SmoothPlastic, rgb(120, 170, 220) }, SurgMask = { M.Fabric, rgb(176, 204, 224) },
	Lanyard = { M.Fabric, rgb(40, 70, 150) },
	-- shrine
	Silk = { M.Fabric, rgb(244, 242, 234) }, Hakama = { M.Fabric, rgb(98, 60, 112) },
	HakamaDark = { M.Fabric, rgb(74, 44, 88) }, Lacquer = { M.SmoothPlastic, rgb(14, 14, 16) },
}

local function folder()
	local f = ServerStorage:FindFirstChild("AllyTemplates")
	if not f then
		f = Instance.new("Folder")
		f.Name = "AllyTemplates"
		f.Parent = ServerStorage
	end
	return f
end

local function paletteLook(mp)
	mp.Material = Enum.Material.SmoothPlastic
	mp.Color = Color3.new(1, 1, 1)
	local sa = Instance.new("SurfaceAppearance")
	sa.Name = "Palette"
	sa.ColorMap = AK.PALETTE.Color
	sa.RoughnessMap = AK.PALETTE.Rough
	sa.MetalnessMap = AK.PALETTE.Metal
	sa.Parent = mp
end

function AK.build(name, lite)
	if lite == nil then lite = true end
	local id = assert((lite and AK.LITE or AK.ASSETS)[name], "no ally " .. tostring(name))
	local prefix = lite and name:gsub("^AK_", "AKL_") or name
	local loaded = InsertService:LoadAsset(id)
	local meshes, marks = {}, {}
	for _, d in ipairs(loaded:GetDescendants()) do
		if d:IsA("MeshPart") then
			local base = d.Name:gsub("%.%d+$", "")
			local mk = base:match("_(Mark%a+)$")
			if mk then marks[mk] = d else table.insert(meshes, d) end
		end
	end
	assert(marks.MarkO and marks.MarkUp and marks.MarkFwd, name .. ": markers missing")
	local o = marks.MarkO.Position
	local up = marks.MarkUp.Position - o
	local fwd = marks.MarkFwd.Position - o
	local scale = up.Magnitude / 10
	local frame = CFrame.fromMatrix(o, up.Unit:Cross(-fwd.Unit), up.Unit, -fwd.Unit)

	local model = Instance.new("Model")
	model.Name = name
	model:SetAttribute("Piece", name)
	model:SetAttribute("Lite", lite)
	local vis = Instance.new("Folder")
	vis.Name = "Visual"
	vis.Parent = model
	local missing, count = {}, 0
	for _, mp in ipairs(meshes) do
		local base = mp.Name:gsub("%.%d+$", "")
		local group = base:sub(#prefix + 2) -- "<Limb>_<Tail>"
		local tail = group:match("_(%w+)$") or group
		local rel = frame:ToObjectSpace(mp.CFrame)
		if math.abs(scale - 1) > 1e-3 then
			mp.Size = mp.Size / scale
			rel = CFrame.new(rel.Position / scale) * rel.Rotation
		end
		mp.CFrame = rel
		mp.PivotOffset = CFrame.new()
		mp.Name = group
		mp.Anchored = true
		mp.CanCollide = false
		mp.CanQuery = false
		mp.CanTouch = false
		mp.Massless = true
		mp.RenderFidelity = Enum.RenderFidelity.Automatic
		if tail == "Body" then
			paletteLook(mp)
			mp.CastShadow = true
		else
			local st = AK.STYLE[tail]
			if not st then
				missing[tail] = true
				st = { M.SmoothPlastic, rgb(160, 160, 160) }
			end
			mp.Material = st[1]
			mp.Color = st[2]
			mp.Transparency = st[3] or 0
			mp.CastShadow = st[4] ~= false
		end
		mp.Parent = vis
		count += 1
	end
	for _, mk in pairs(marks) do mk:Destroy() end
	loaded:Destroy()
	local f = folder()
	local old = f:FindFirstChild(name)
	if old then old:Destroy() end
	model.Parent = f
	local miss = {}
	for t in pairs(missing) do table.insert(miss, t) end
	return ("%s: %d parts%s"):format(name, count, #miss > 0 and (" (unstyled: " .. table.concat(miss, ", ") .. ")") or "")
end

function AK.buildAll()
	local out = {}
	for name in pairs(AK.ASSETS) do table.insert(out, AK.build(name)) end
	table.sort(out)
	return table.concat(out, "\n")
end

return AK
