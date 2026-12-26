-- EnemyCatalogBuilder (Edit-time ModuleScript, ServerStorage)
-- Upgrades all 10 humanoid enemies in ReplicatedStorage.ZombieWaveSystemV1.Zombies (Ward)
-- and matching humanoid range targets in ServerStorage.RangeAnomalies (Lobby) with:
--   * Native R6 rigs (100% compatible with EnemyBrain, EnemyAnimator, ragdolls, grabs, headshots)
--   * Curated Roblox Avatar Catalog tattered/bloodstained Japanese outfits + UGC gear & hair
--   * Hollow horror faces + sculpted high-poly Blender PBR Kegare corruption (ServerStorage.KegareCorruption)
--     with Neon Head_Eye (wired to Yomigaeri revival in ZombieRoundDirector!)
--
-- Usage in Studio Edit mode:
--   require(game.ServerStorage.EnemyCatalogBuilder:Clone()).buildAll()

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage     = game:GetService("ServerStorage")

local M = {}

local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

-- High-poly Blender Kegare corruption pieces (ServerStorage.KegareCorruption)
--   KH_HeadIchor   -> Head      (weeping obsidian ichor cheeks + Neon Head_Eye)
--   KH_CrownGrowth -> Head      (asymmetric obsidian-amethyst crystal horns)
--   KH_BackSpines  -> Torso     (dorsal crystal spines + scorched curled ofuda)
--   KH_ClawArm     -> Right Arm / Left Arm (spiraling ichor tendrils + 5 curved bone claws)

M.VARIANTS = {
	Salaryman = {
		type = "Ganado",
		skin = rgb(154, 162, 144),
		face = 12467159,         -- Classic Zombie hollow eyes & gash mouth
		shirt = 16594749218,     -- Blood-soaked dark salaryman suit & crimson tie
		pants = 18988436342,     -- Ripped Zombie Apocalypse Suit Pants
		hair = "139952763739095",-- Wild messy black hair
		eyeColor = rgb(255, 212, 110),
		glowColor = rgb(195, 38, 65),
		kegare = {
			{ piece = "KH_HeadIchor",  limb = "Head",  scale = 1.00 },
			{ piece = "KH_BackSpines", limb = "Torso", scale = 0.82 },
		},
	},
	Worker = {
		type = "Ganado",
		skin = rgb(148, 146, 134),
		face = 12467159,
		shirt = 11708343447,     -- Construction hi-vis vest over bare infected arms
		pants = 108666310906368, -- Rugged khaki cargo work pants
		hat = "14617421935",     -- Orange Hard Hat w/ Addons
		hair = "139952763739095",
		waist = "14555107378",   -- Construction Worker Tool Belt MK2
		eyeColor = rgb(255, 196, 90),
		glowColor = rgb(225, 92, 34),
		kegare = {
			{ piece = "KH_HeadIchor", limb = "Head",      scale = 1.00 },
			{ piece = "KH_ClawArm",   limb = "Right Arm", scale = 0.96 },
		},
	},
	Clerk = {
		type = "Ganado",
		skin = rgb(162, 166, 154),
		face = 12467159,
		shirt = 12364954943,     -- Yomikawa konbini store shirt
		pants = 18988436342,     -- Ripped dark slacks
		hair = "82513768344536", -- Messy straggly black hair
		eyeColor = rgb(238, 225, 130),
		glowColor = rgb(175, 48, 210),
		kegare = {
			{ piece = "KH_HeadIchor",   limb = "Head",      scale = 1.00 },
			{ piece = "KH_CrownGrowth", limb = "Head",      scale = 0.78 },
			{ piece = "KH_ClawArm",     limb = "Right Arm", scale = 0.92 },
		},
	},
	Police = {
		type = "Ganado",
		skin = rgb(148, 158, 146),
		face = 12467159,
		shirt = 119758263151648, -- Torn bloody zombie police shirt
		pants = 92302262209981,  -- Zombie police trousers
		hat = "119541748582033", -- Japanese Prefectural Police Cover
		hair = "105034447346251",
		front = "88468253415822",-- Japanese Police stab-proof vest
		waist = "77574063841123",-- Japanese Police Duty Belt
		eyeColor = rgb(255, 204, 96),
		glowColor = rgb(210, 42, 68),
		kegare = {
			{ piece = "KH_HeadIchor",  limb = "Head",  scale = 1.00 },
			{ piece = "KH_BackSpines", limb = "Torso", scale = 0.84 },
		},
	},
	Nurse = {
		type = "Ganado",
		skin = rgb(174, 172, 162),
		face = 12467159,
		shirt = 133528336808205, -- Bloody Nurse Top
		pants = 11433903107,     -- Bloody Nurse Dress
		hat = "135045470588990", -- Silent Hill-style Horror Nurse Bloody Bandages + Cap!
		hair = "101275379316223",-- Straggly black messy hair
		eyeColor = rgb(255, 220, 140),
		glowColor = rgb(215, 36, 58),
		kegare = {
			-- Eyes peek eerily through the bloody head bandage gap; skip cheeks so bandage stays clean
			{ piece = "KH_HeadIchor",  limb = "Head",      scale = 1.00, eyesOnly = true, offset = CFrame.new(0, 0.02, -0.06) },
			{ piece = "KH_BackSpines", limb = "Torso",     scale = 0.78 },
			{ piece = "KH_ClawArm",    limb = "Right Arm", scale = 0.90 },
		},
	},
	Elder = {
		type = "Ganado",
		skin = rgb(158, 152, 140),
		face = 12467159,
		shirt = 8120102562,      -- Haunted Dark Spider Lily Kimono
		pants = 18744821190,     -- Dark Kimono Pants
		hair = "123508723291725",-- Gray Short Messy Hair
		eyeColor = rgb(235, 175, 255),
		glowColor = rgb(180, 58, 255),
		kegare = {
			{ piece = "KH_HeadIchor",   limb = "Head",  scale = 1.00 },
			{ piece = "KH_CrownGrowth", limb = "Head",  scale = 0.86 },
			{ piece = "KH_BackSpines",  limb = "Torso", scale = 0.86 },
		},
	},
	Doctor = {
		type = "Ganado",
		skin = rgb(162, 164, 156),
		face = 12467159,
		shirt = 414539191,       -- Bloody Doctor Lab Coat
		pants = 8421223803,      -- Doctor Trousers
		hair = "135583851615836",-- Gray Wolf Cut Hair
		neck = "116319435969182",-- Stethoscope Doctor 1.0
		faceAcc = "9186842626,121856497442616", -- Silver Glasses + Lowered Surgical Mask
		eyeColor = rgb(240, 218, 128),
		glowColor = rgb(205, 42, 68),
		kegare = {
			{ piece = "KH_HeadIchor", limb = "Head",      scale = 1.00 },
			{ piece = "KH_ClawArm",   limb = "Right Arm", scale = 0.95 },
		},
	},
	Maid = {
		type = "Ganado",
		skin = rgb(176, 174, 168),
		face = 12467159,
		shirt = 15238890929,     -- Black & Red Gothic/Vampire Maid Dress
		pants = 6473890080,      -- Black Maid Dress Bottoms
		hat = "100600072108788", -- Black White Maid Headband
		hair = "101275379316223",-- Messy Black Horror Hair
		eyeColor = rgb(255, 110, 145),
		glowColor = rgb(225, 42, 118),
		kegare = {
			{ piece = "KH_HeadIchor",   limb = "Head",      scale = 1.00 },
			{ piece = "KH_CrownGrowth", limb = "Head",      scale = 0.74 },
			{ piece = "KH_ClawArm",     limb = "Right Arm", scale = 0.90 },
		},
	},
	Runner = {
		type = "GanadoSprint",
		skin = rgb(126, 118, 128),
		face = 12467159,
		shirt = 72322877057667,  -- Blue Tracksuit +
		pants = 111371879066253, -- Blue Tracksuit -
		hair = "139952763739095",-- Wild Messy Black Hair
		eyeColor = rgb(255, 120, 38),
		glowColor = rgb(255, 72, 24),
		kegare = {
			{ piece = "KH_HeadIchor",  limb = "Head",      scale = 1.00 },
			{ piece = "KH_BackSpines", limb = "Torso",     scale = 0.94 },
			{ piece = "KH_ClawArm",    limb = "Right Arm", scale = 1.00 },
			{ piece = "KH_ClawArm",    limb = "Left Arm",  scale = 1.00, offset = CFrame.Angles(0, math.pi, 0) },
		},
	},
	Soldier = {
		type = "Soldier",
		skin = rgb(134, 142, 126),
		face = 12467159,
		shirt = 95063734424137,  -- Corrupted 3rd Platoon JGSDF Type 3 Combat Uniform
		pants = 138510336239399, -- JGSDF Type 3 Combat Trousers
		hat = "114771035306248", -- JSDF Type 88 Helmet
		faceAcc = "83275259239122", -- S10 Tactical Gas Mask!
		front = "102311127301763",  -- [PBR] Ranger Green DPC Plate Carrier
		waist = "18406141270",   -- Ranger Green Battle Belt
		eyeColor = rgb(255, 34, 34),
		glowColor = rgb(255, 28, 36),
		kegare = {
			-- Crimson glowing eyes positioned right inside the S10 gas mask lenses!
			{ piece = "KH_HeadIchor",  limb = "Head",      scale = 1.05, eyesOnly = true, offset = CFrame.new(0, 0.04, -0.09) },
			{ piece = "KH_BackSpines", limb = "Torso",     scale = 0.92, offset = CFrame.new(0, 0.04, 0.08) },
			{ piece = "KH_ClawArm",    limb = "Right Arm", scale = 0.98 },
		},
	},
}

-- Dec 21 2026 roster: ten more of the ward's dead. Real catalog UGC outfits + the Blender kit v2 pieces
-- (KH_DeadEyes, KH_JawRot, KH_ChestBurst, KH_ShoulderMass, KH_RiverWeed, GR_RiotShield). No glow anywhere.
local LEFT = CFrame.Angles(0, math.pi, 0) -- mirror an arm piece onto the left arm
M.VARIANTS.OfficeLady = { type = "Ganado", skin = rgb(164, 168, 158), face = 12467159,
	shirt = 130385470328685, pants = 113370147798310, hair = "75731984577214",
	kegare = { { piece = "KH_DeadEyes", limb = "Head" }, { piece = "KH_HeadIchor", limb = "Head", noEyes = true },
		{ piece = "KH_ClawArm", limb = "Right Arm", scale = 0.9 } } }
M.VARIANTS.Chef = { type = "Cook", skin = rgb(150, 152, 140), face = 12467159,
	shirt = 79838604687360, pants = 11722775839, hat = "18711027885", hair = "128660233600965",
	kegare = { { piece = "KH_DeadEyes", limb = "Head" }, { piece = "KH_JawRot", limb = "Head" },
		{ piece = "KH_ClawArm", limb = "Right Arm" } } }
M.VARIANTS.Tourist = { type = "Ganado", skin = rgb(158, 150, 136), face = 12467159,
	shirt = 80929034406603, pants = 1356713347, hair = "139952763739095", back = "17817037993",
	kegare = { { piece = "KH_DeadEyes", limb = "Head" }, { piece = "KH_JawRot", limb = "Head" },
		{ piece = "KH_ShoulderMass", limb = "Left Arm", offset = LEFT } } }
M.VARIANTS.Courier = { type = "GanadoSprint", skin = rgb(146, 150, 140), face = 12467159,
	shirt = 105777828644062, pants = 17340640230, hair = "82513768344536", front = "140040435238034",
	kegare = { { piece = "KH_DeadEyes", limb = "Head" }, { piece = "KH_HeadIchor", limb = "Head", noEyes = true },
		{ piece = "KH_ClawArm", limb = "Right Arm" }, { piece = "KH_ClawArm", limb = "Left Arm", offset = LEFT } } }
M.VARIANTS.Drowned = { type = "Drowned", skin = rgb(118, 134, 130), face = 12467159,
	shirt = 420779621, pants = 13206851097, hat = "117465320728918",
	kegare = { { piece = "KH_DeadEyes", limb = "Head" }, { piece = "KH_RiverWeed", limb = "Head" },
		{ piece = "KH_JawRot", limb = "Head" } } }
M.VARIANTS.Yakuza = { type = "Enforcer", skin = rgb(150, 142, 130), face = 12467159,
	shirt = 138577439957570, pants = 89686747871117, hair = "72356233084125", faceAcc = "91711460320813",
	kegare = { { piece = "KH_CrownGrowth", limb = "Head", scale = 0.8 }, { piece = "KH_ChestBurst", limb = "Torso" },
		{ piece = "KH_ClawArm", limb = "Right Arm" } } }
M.VARIANTS.Riot = { type = "Riot", skin = rgb(140, 146, 138), face = 12467159,
	shirt = 5115962786, pants = 11331276504, hat = "123842849047779", front = "121743019951377",
	kegare = { { piece = "KH_DeadEyes", limb = "Head" },
		{ piece = "GR_RiotShield", limb = "Left Arm", query = true, attrs = { BulletShield = true } },
		{ piece = "KH_ShoulderMass", limb = "Right Arm", scale = 0.9 } } }
M.VARIANTS.Hazmat = { type = "Bloater", skin = rgb(150, 150, 140), face = 12467159,
	shirt = 120950404214055, pants = 94745347027940, faceAcc = "86266585734894", back = "132723194831550",
	kegare = { { piece = "KH_ChestBurst", limb = "Torso", scale = 1.05 },
		{ piece = "KH_ShoulderMass", limb = "Right Arm" }, { piece = "KH_ShoulderMass", limb = "Left Arm", offset = LEFT } } }
M.VARIANTS.Firefighter = { type = "Smokeeater", skin = rgb(140, 134, 124), face = 12467159, scale = 1.1,
	shirt = 100587795486391, pants = 139893788997291, hat = "122065780413591", back = "140258742723374",
	attrs = { FireResist = 0.25 },
	kegare = { { piece = "KH_DeadEyes", limb = "Head" }, { piece = "KH_JawRot", limb = "Head" },
		{ piece = "KH_ShoulderMass", limb = "Right Arm" }, { piece = "KH_ClawArm", limb = "Left Arm", offset = LEFT } } }

M.VARIANTS.Bride = { type = "Hanayome", skin = rgb(204, 206, 208), face = 12467159,
	shirt = 121383675327368, pants = 115986060634132, hat = "127592829599373", hair = "137596356247581",
	kegare = { { piece = "KH_DeadEyes", limb = "Head" }, { piece = "KH_HeadIchor", limb = "Head", noEyes = true },
		{ piece = "KH_ClawArm", limb = "Right Arm", scale = 0.9 }, { piece = "KH_ClawArm", limb = "Left Arm", scale = 0.9, offset = LEFT } } }

-- Dec 22 2026: the Tokoyo Death Highway roster (gear: Tools\npc\npc_highway_kit.py)
M.VARIANTS.Trucker = { type = "Trucker", skin = rgb(152, 146, 130), face = 12467159, scale = 1.06,
	shirt = 88396534929400, pants = 108666310906368, hat = "80106846174119", hair = "82513768344536",
	kegare = { { piece = "KH_DeadEyes", limb = "Head" }, { piece = "KH_JawRot", limb = "Head" },
		{ piece = "KH_GlassShards", limb = "Torso" }, { piece = "GR_SteeringWheel", limb = "Right Arm" } } }
M.VARIANTS.Bosozoku = { type = "Bosozoku", skin = rgb(158, 156, 146), face = 12467159,
	shirt = 10174424949, pants = 129034484789854, hair = "72356233084125", faceAcc = "121856497442616",
	kegare = { { piece = "KH_DeadEyes", limb = "Head" }, { piece = "KH_CrownGrowth", limb = "Head", scale = 0.7 },
		{ piece = "GR_NailBat", limb = "Right Arm" }, { piece = "KH_ClawArm", limb = "Left Arm", scale = 0.9, offset = LEFT } } }
M.VARIANTS.Racer = { type = "Racer", skin = rgb(146, 142, 132), face = 12467159,
	shirt = 123157512028664, pants = 78621126189416,
	kegare = { { piece = "KH_DeadEyes", limb = "Head" }, { piece = "KH_JawRot", limb = "Head", scale = 0.94 },
		{ piece = "GR_RacerHelmet", limb = "Head", query = true, attrs = { BulletShield = true, ShieldHP = 3 } },
		{ piece = "KH_BackSpines", limb = "Torso", scale = 0.9 } } }

local function makeDescription(spec)
	local d = Instance.new("HumanoidDescription")
	local sk = spec.skin or rgb(152, 160, 142)
	d.HeadColor = sk; d.TorsoColor = sk
	d.LeftArmColor = sk; d.RightArmColor = sk
	d.LeftLegColor = sk; d.RightLegColor = sk
	if spec.face    then d.Face           = spec.face end
	if spec.shirt   then d.Shirt          = spec.shirt end
	if spec.pants   then d.Pants          = spec.pants end
	if spec.hat     then d.HatAccessory   = spec.hat end
	if spec.hair    then d.HairAccessory  = spec.hair end
	if spec.faceAcc then d.FaceAccessory  = spec.faceAcc end
	if spec.neck    then d.NeckAccessory  = spec.neck end
	if spec.front   then d.FrontAccessory = spec.front end
	if spec.back    then d.BackAccessory  = spec.back end
	if spec.waist   then d.WaistAccessory = spec.waist end
	if spec.shoulder then d.ShoulderAccessory = spec.shoulder end
	return d
end

local function attachKegare(rig, spec)
	local kit = ServerStorage:FindFirstChild("KegareCorruption")
	if not kit then return 0 end

	local vis = Instance.new("Folder")
	vis.Name = "AnomalyVisual"
	vis.Parent = rig

	local added = 0
	for _, entry in ipairs(spec.kegare or {}) do
		local src = kit:FindFirstChild(entry.piece)
		local limb = rig:FindFirstChild(entry.limb)
		if src and limb and limb:IsA("BasePart") then
			local sc = entry.scale or 1.0
			local off = entry.offset or CFrame.identity
			for _, bp in ipairs(src:GetDescendants()) do
				if bp:IsA("BasePart") and bp.Name ~= "Handle" then
					local isEye = (bp.Name == "Head_Eye")
					local isGlow = bp.Name:find("_Glow") ~= nil
					-- (Dec 21 2026) no glowing parts at all; entry.noEyes drops a piece's own eye mesh
					if not isGlow and not (entry.eyesOnly and not isEye) and not (entry.noEyes and isEye) then
						local p = bp:Clone()
						p.Anchored = false
						p.CanCollide = false
						p.CanQuery = false
						p.CanTouch = false
						p.Massless = true
						p.PivotOffset = CFrame.identity
						if sc ~= 1.0 then
							p.Size = bp.Size * sc
						end
						local localCF = CFrame.new(bp.Position * sc) * bp.CFrame.Rotation
						local c0 = off * localCF
						p.CFrame = limb.CFrame * c0
						if isEye then
							p.Name = "Head_Eye"
							if not p:FindFirstChildOfClass("SurfaceAppearance") then
								p.Material = Enum.Material.SmoothPlastic
								p.Color = rgb(34, 26, 24)
								p.Reflectance = 0.3
							end
						end
						-- gear the bullets should hit (the riot shield): queryable + tagged
						if entry.query then p.CanQuery = true end
						for k, v in pairs(entry.attrs or {}) do p:SetAttribute(k, v) end
						local w = Instance.new("WeldConstraint")
						w.Part0 = limb
						w.Part1 = p
						w.Parent = p
						p.Parent = vis
						added += 1
					end
				end
			end
		end
	end
	return added
end

local function snapAccessories(rig)
	local hrp = rig:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then rig.PrimaryPart = hrp end
	for _, acc in ipairs(rig:GetChildren()) do
		if acc:IsA("Accessory") then
			local h = acc:FindFirstChild("Handle")
			if h and h:IsA("BasePart") then
				h.Anchored = false
				h.CanCollide = false
				h.CanQuery = false
				h.CanTouch = false
				h.Massless = true
				local w = h:FindFirstChildOfClass("Weld")
				if w then
					if w.Part0 == h and w.Part1 then
						h.CFrame = w.Part1.CFrame * w.C1 * w.C0:Inverse()
					elseif w.Part1 == h and w.Part0 then
						h.CFrame = w.Part0.CFrame * w.C0 * w.C1:Inverse()
					end
				end
			end
		end
	end
end

function M.buildVariant(variantName, targetFolder)
	local spec = M.VARIANTS[variantName]
	if not spec then return false, "Unknown variant " .. tostring(variantName) end

	local desc = makeDescription(spec)
	local ok, rig = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R6)
	end)
	if not ok or not rig then
		return false, ("FAILED %s: %s"):format(variantName, tostring(rig))
	end

	rig.Name = "Anom_" .. variantName
	rig:PivotTo(CFrame.new(0, 50, 0))
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("BaseScript") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = false
		end
	end

	local hum = rig:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	end

	local tv = Instance.new("StringValue")
	tv.Name = "Type"
	tv.Value = spec.type
	tv.Parent = rig

	rig:SetAttribute("Anomaly", variantName)
	rig:SetAttribute("CatalogAnomaly", true)

	snapAccessories(rig)
	local kegCount = attachKegare(rig, spec)
	for k, v in pairs(spec.attrs or {}) do rig:SetAttribute(k, v) end
	if spec.scale and spec.scale ~= 1 then rig:ScaleTo(spec.scale) end

	local old = targetFolder:FindFirstChild(rig.Name)
	if old then old:Destroy() end
	rig.Parent = targetFolder

	local accCount = 0
	for _, c in ipairs(rig:GetChildren()) do if c:IsA("Accessory") then accCount += 1 end end
	local _, sz = rig:GetBoundingBox()
	return true, ("%s [Type=%s]: Acc=%d Kegare=%d Sz=(%.1f,%.1f,%.1f)"):format(
		rig.Name, spec.type, accCount, kegCount, sz.X, sz.Y, sz.Z)
end

function M.buildWardAll()
	local zf = ReplicatedStorage:WaitForChild("ZombieWaveSystemV1"):WaitForChild("Zombies")
	local log = {}
	for name in pairs(M.VARIANTS) do
		local ok, msg = M.buildVariant(name, zf)
		table.insert(log, (ok and "OK  " or "ERR ") .. msg)
		task.wait(0.25)
	end
	table.sort(log)
	return table.concat(log, "\n")
end

function M.buildLobbyRange()
	local rf = ServerStorage:FindFirstChild("RangeAnomalies")
	if not rf then return "No ServerStorage.RangeAnomalies" end
	local log = {}
	for name in pairs(M.VARIANTS) do
		if rf:FindFirstChild("Anom_" .. name) then
			local ok, msg = M.buildVariant(name, rf)
			table.insert(log, (ok and "OK  " or "ERR ") .. msg)
			task.wait(0.25)
		end
	end
	table.sort(log)
	return table.concat(log, "\n")
end

return M
