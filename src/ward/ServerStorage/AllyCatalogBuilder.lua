-- AllyCatalogBuilder (Edit-time ModuleScript, ServerStorage)
-- Builds curated Roblox Avatar Catalog models directly into ServerStorage.AllyTemplates:
--   * 6 Sanctuary R15 NPCs (NPC_Mina_R15, NPC_Kenji_R15, NPC_Haruka_R15, NPC_Ren_R15, NPC_Sora_R15, NPC_Watanabe_R15)
--     with Classic Shirts/Pants, 3D Layered Clothing jackets, UGC Hair, and UGC Accessories.
--   * 8 R6 Combat/Ward Ally Kits (Catalog_Soldier, Catalog_Medic, Catalog_Officer, Catalog_Police,
--     Catalog_Firefighter, Catalog_Worker, Catalog_Doctor, Catalog_Keeper) on native R6 rigs so 100% of
--     custom R6 animations (Weapon/*, Player/*, salute, crouch, kick, parry) keep working seamlessly.
--
-- Usage in Studio Edit mode:
--   require(game.ServerStorage.AllyCatalogBuilder:Clone()).buildAll()

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local M = {}

local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

-- Skin tones (warm natural palette)
local SKIN_LIGHT = rgb(242, 208, 182)
local SKIN_WARM  = rgb(232, 192, 160)
local SKIN_TAN   = rgb(216, 174, 140)

-- =========================================================================
-- 1. SIX SANCTUARY R15 NPCs (Lobby) — R15 + Layered Clothing + UGC
-- =========================================================================
M.R15_NPCS = {
	NPC_Mina_R15 = {
		label = "Mina (Hoshi Mart)",
		skin = SKIN_LIGHT,
		face = 406001308,       -- Calm warm smile
		shirt = 12364954943,    -- Convenience store green/white polo
		pants = 117475083455188,-- Clean dark navy slacks
		hair = "75731984577214",-- Black Japanese bob hair
		layered = {
			{ id = 8648397446, accType = Enum.AccessoryType.Jacket, order = 6 }, -- Warm Brown Parka over konbini uniform
		},
		scales = { Height = 0.96, Width = 0.90, Depth = 0.90, Head = 0.95, Proportion = 0.35, BodyType = 0.25 },
	},
	NPC_Kenji_R15 = {
		label = "Kenji (Ward Scout)",
		skin = SKIN_WARM,
		face = 7074764,          -- Calm focused gaze
		shirt = 111350397656110, -- Dark Green Cargo Work Set
		pants = 108666310906368, -- Khaki Cargo Work Pants w/ boots
		hair = "9678794874",     -- Black Short Anime Hair
		back = "7169183551",     -- Survivor Backpack
		waist = "104955968275392", -- Tactical Military Belt (Green)
		layered = {
			{ id = 133552991429421, accType = Enum.AccessoryType.Jacket, order = 6 }, -- Tactical Vest Bomber Jacket (Black)
		},
		scales = { Height = 1.00, Width = 0.98, Depth = 0.96, Head = 0.96, Proportion = 0.30, BodyType = 0.25 },
	},
	NPC_Haruka_R15 = {
		label = "Nurse Haruka (Triage Nurse)",
		skin = SKIN_LIGHT,
		face = 406001308,        -- Calm warm expression
		shirt = 10110752654,     -- Nurse Scrubs (Blue)
		pants = 10110754760,     -- Nurse Scrubs Pants (Blue)
		hair = "113524098255484",-- Sleek Black Side-Parted Hair
		neck = "78441241990389", -- Stethoscope
		faceAcc = "10075012837", -- Surgical Mask
		layered = {
			{ id = 111428495474261, accType = Enum.AccessoryType.Jacket, order = 6 }, -- 3D Doctor Lab Coat
		},
		scales = { Height = 0.97, Width = 0.90, Depth = 0.90, Head = 0.95, Proportion = 0.35, BodyType = 0.25 },
	},
	NPC_Ren_R15 = {
		label = "Ren (Veteran Raider)",
		skin = SKIN_TAN,
		face = 209994929,        -- Serious weathered expression
		shirt = 111350397656110, -- Dark Green Collared Field Shirt (clean under open leather jacket)
		pants = 138510336239399, -- JGSDF Type 3 Combat Trousers
		hair = "105034447346251",-- Textured Short Black Hair
		back = "121269453930851",-- Zombie Survival Backpack
		waist = "18406141270",   -- Yastrub Battle Belt Ranger Green
		layered = {
			{ id = 83993909826158, accType = Enum.AccessoryType.Jacket, order = 6 }, -- Black Leather Bomber Jacket
		},
		scales = { Height = 1.02, Width = 1.00, Depth = 0.98, Head = 0.96, Proportion = 0.25, BodyType = 0.25 },
	},
	NPC_Sora_R15 = {
		label = "Sora (Shrine Acolyte)",
		skin = SKIN_LIGHT,
		face = 406001308,        -- Serene gentle gaze
		shirt = 15705222526,     -- Shrine Maiden (Miko) [+]
		pants = 111366781394004, -- Shrine Maiden (Miko) [-]
		hair = "105111004991942",-- Black Long Japanese Hair
		back = "14593394188",    -- Kimono Shrine Obi
		scales = { Height = 0.96, Width = 0.89, Depth = 0.89, Head = 0.95, Proportion = 0.35, BodyType = 0.25 },
	},
	NPC_Watanabe_R15 = {
		label = "Cpl. Watanabe (Quartermaster)",
		skin = SKIN_TAN,
		face = 8560971,          -- Stoic military focus
		shirt = 119144087477080, -- JGSDF Type 2 Jacket
		pants = 104415571640104, -- JGSDF Type 2 Trousers
		hair = "128660233600965",-- Short Black Hair
		hat = "114899573944519", -- JGSDF Radio Headset
		waist = "14555107378",   -- Construction/Armorer Tool Belt MK2
		layered = {
			{ id = 119557483942559, accType = Enum.AccessoryType.Jacket, order = 6 }, -- Black Tactical Techwear Bomber
		},
		scales = { Height = 1.02, Width = 1.03, Depth = 1.00, Head = 0.96, Proportion = 0.25, BodyType = 0.20 },
	},
}

-- =========================================================================
-- 2. EIGHT R6 COMBAT & WARD ALLY KITS — Native R6 + Catalog Uniforms & UGC
-- =========================================================================
M.R6_KITS = {
	Catalog_Soldier = {
		label = "JGSDF Rifleman",
		skin = SKIN_WARM,
		face = 8560971,          -- Stoic focus
		shirt = 95063734424137,  -- [+] JGSDF Type 3 Combat Uniform v1
		pants = 138510336239399, -- [-] JGSDF Type 3 Combat Trousers v1
		hat = "114771035306248", -- JSDF Type 88 Helmet - 自衛隊88式鉄帽
		hair = "128660233600965",-- Short Black Hair
		front = "102311127301763", -- [PBR] Ranger Green DPC Plate Carrier
		back = "70860585261214", -- Realistic PBR Tactical Military Backpack
		waist = "18406141270",   -- Yastrub Battle Belt Ranger Green
	},
	Catalog_Medic = {
		label = "JGSDF Combat Medic",
		skin = SKIN_WARM,
		face = 20418658,         -- Concerned/focused medic brow
		shirt = 119144087477080, -- JGSDF Type 2 Jacket
		pants = 104415571640104, -- JGSDF Type 2 Trousers
		hat = "140147409871810", -- JGSDF Type 66 Helmet, Type 1 Camo
		hair = "105034447346251",-- Short Black Hair
		front = "111155548052539", -- JGSDF Webbing Belt & Suspenders
		back = "110333067083625",-- Field Medic - Back (white trauma pack w/ red cross)
		waist = "104955968275392", -- Tactical Military Belt Green
	},
	Catalog_Officer = {
		label = "JGSDF Officer (Capt. Arai / Lt. Aoki)",
		skin = SKIN_TAN,
		face = 21311601,         -- Stern veteran officer
		shirt = 95063734424137,  -- [+] JGSDF Type 3 Combat Uniform v1
		pants = 138510336239399, -- [-] JGSDF Type 3 Combat Trousers v1
		hat = "15839388204,114899573944519", -- JSDF Jietai Field Cap + JGSDF Radio Headset
		hair = "105034447346251", -- Short Black Hair (rigid R6-compatible)
		front = "123429278766833", -- JGSDF Infantry Field Kit
		waist = "18406141270",   -- Yastrub Battle Belt Ranger Green
	},
	Catalog_Police = {
		label = "Japanese Koban Police (Officer Sato)",
		skin = SKIN_WARM,
		face = 8560971,          -- Disciplined focus
		shirt = 132375822171992, -- Japanese Metropolitan Police +
		pants = 88755506433999,  -- Japanese Metropolitan Police -
		hat = "119541748582033", -- Japanese Prefectural Police Cover
		hair = "105034447346251",-- Short Black Hair
		front = "88468253415822",-- 【NEW Ver】日本警察防刃ベストTYPE2 JPN Police Vest
		waist = "77574063841123",-- 日本の警察官用ベルト Japanese Police Duty Belt
	},
	Catalog_Firefighter = {
		label = "Shimokawa Fire Brigade (Lt. Hara)",
		skin = SKIN_TAN,
		face = 8560971,          -- Determined grit
		shirt = 11817417712,     -- BCoFD Firefighter Turnout Coat
		pants = 14115130038,     -- Firefighter Turnout Trousers
		hat = "14760836209",     -- Black Firefighter Helmet REDUX
		hair = "128660233600965",-- Short Black Hair
		back = "129531279797222",-- Realistic 3M Scott ST7 V2 SCBA Tank
		waist = "107995668893411", -- BLF Fire Dept Pouch Realistic Belt
	},
	Catalog_Worker = {
		label = "Hoshizora Tunnel Worker (Kondo / Takeda)",
		skin = SKIN_TAN,
		face = 21311601,         -- Rugged veteran worker
		shirt = 11708343447,     -- Construction Vest
		pants = 108666310906368, -- Khaki Cargo Work Pants
		hat = "14617421935",     -- Orange Hard Hat w/ Addons
		hair = "105034447346251",-- Short Black Hair
		waist = "14555107378",   -- Construction Worker Tool Belt MK2
	},
	Catalog_Doctor = {
		label = "Shimokawa Clinic Doctor (Dr. Ishida / Dr. Mori)",
		skin = SKIN_LIGHT,
		face = 20418658,         -- Serious concerned clinician
		shirt = 18310774732,     -- Doctor Lab Coat Shirt +
		pants = 9379172834,      -- [-] Lab Doctor Formals
		hair = "9678794874",     -- Black Short Anime Hair (rigid R6-compatible)
		neck = "116319435969182",-- Stethoscope Doctor 1.0
		faceAcc = "9186842626,121856497442616", -- Silver Glasses + Surgeon Mask (Down)
	},
	Catalog_Keeper = {
		label = "Kamiyama Shrine Keeper (R6)",
		skin = SKIN_LIGHT,
		face = 21311601,         -- Dignified elder gaze
		shirt = 119916653869784, -- Shinto Ceremonial Robe Top
		pants = 122496268333689, -- Shinto Ceremonial Hakama
		hat = "105832648418696", -- Traditional Bamboo Shrine Hat
		hair = "105111004991942",-- Long Dark Japanese Hair
	},
}

local function makeDescription(spec)
	local d = Instance.new("HumanoidDescription")
	local sk = spec.skin or SKIN_WARM
	d.HeadColor = sk
	d.TorsoColor = sk
	d.LeftArmColor = sk
	d.RightArmColor = sk
	d.LeftLegColor = sk
	d.RightLegColor = sk

	if spec.face  then d.Face  = spec.face end
	if spec.shirt then d.Shirt = spec.shirt end
	if spec.pants then d.Pants = spec.pants end

	if spec.hat     then d.HatAccessory       = spec.hat end
	if spec.hair    then d.HairAccessory      = spec.hair end
	if spec.faceAcc then d.FaceAccessory      = spec.faceAcc end
	if spec.neck    then d.NeckAccessory      = spec.neck end
	if spec.shoulder then d.ShouldersAccessory = spec.shoulder end
	if spec.front   then d.FrontAccessory     = spec.front end
	if spec.back    then d.BackAccessory      = spec.back end
	if spec.waist   then d.WaistAccessory     = spec.waist end

	if spec.scales then
		if spec.scales.Height     then d.HeightScale     = spec.scales.Height end
		if spec.scales.Width      then d.WidthScale      = spec.scales.Width end
		if spec.scales.Depth      then d.DepthScale      = spec.scales.Depth end
		if spec.scales.Head       then d.HeadScale       = spec.scales.Head end
		if spec.scales.Proportion then d.ProportionScale = spec.scales.Proportion end
		if spec.scales.BodyType   then d.BodyTypeScale   = spec.scales.BodyType end
	end

	-- (Dec 21 2026) real R15 body parts (Man / Woman bodies) instead of the default blocks
	if spec.bodyParts then
		for k, v in pairs(spec.bodyParts) do d[k] = v end
	end
	if spec.layered and #spec.layered > 0 then
		local accs = d:GetAccessories(true)
		for _, l in ipairs(spec.layered) do
			table.insert(accs, {
				AssetId = l.id,
				AccessoryType = l.accType,
				Order = l.order or 6,
				IsLayered = true,
			})
		end
		d:SetAccessories(accs, true)
	end
	return d
end

local function normalizeRig(rig, name, rigType)
	rig.Name = name
	rig:PivotTo(CFrame.new(0, 4, 0))
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("BaseScript") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = false
			if d:FindFirstAncestorOfClass("Accessory") then
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
				d.Massless = true
			end
		end
	end
	-- Snap every rigid accessory handle onto its exact AccessoryWeld CFrame so Edit-mode bounds & frame-1 spawns are exact
	local hrp = rig:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then rig.PrimaryPart = hrp end
	for _, acc in ipairs(rig:GetChildren()) do
		if acc:IsA("Accessory") then
			local h = acc:FindFirstChild("Handle")
			if h and h:IsA("BasePart") and not h:FindFirstChildOfClass("WrapLayer") then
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
	rig:SetAttribute("CatalogTemplate", true)
	rig:SetAttribute("RigKind", rigType == Enum.HumanoidRigType.R15 and "R15" or "R6")
	return rig
end

local function ensureFolder()
	local f = ServerStorage:FindFirstChild("AllyTemplates")
	if not f then
		f = Instance.new("Folder")
		f.Name = "AllyTemplates"
		f.Parent = ServerStorage
	end
	return f
end

function M.buildOne(name, spec, rigType)
	local desc = makeDescription(spec)
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, rigType)
	end)
	if not ok or not model then
		return false, ("FAILED %s: %s"):format(name, tostring(model))
	end
	normalizeRig(model, name, rigType)
	local f = ensureFolder()
	local old = f:FindFirstChild(name)
	if old then old:Destroy() end
	model.Parent = f

	-- Count loaded visual parts
	local accs, layered = 0, 0
	for _, c in ipairs(model:GetChildren()) do
		if c:IsA("Accessory") then
			accs += 1
			if c:FindFirstChildWhichIsA("WrapLayer", true) then layered += 1 end
		end
	end
	local hasShirt = model:FindFirstChildOfClass("Shirt") ~= nil
	local hasPants = model:FindFirstChildOfClass("Pants") ~= nil
	return true, ("%s [%s]: Shirt=%s Pants=%s Acc=%d (Layered=%d)"):format(
		name, rigType.Name, tostring(hasShirt), tostring(hasPants), accs, layered)
end

function M.buildR15All()
	local log = {}
	for name, spec in pairs(M.R15_NPCS) do
		local ok, msg = M.buildOne(name, spec, Enum.HumanoidRigType.R15)
		table.insert(log, (ok and "OK  " or "ERR ") .. msg)
		task.wait(0.25)
	end
	table.sort(log)
	return log
end

function M.buildR6All()
	local log = {}
	for name, spec in pairs(M.R6_KITS) do
		local ok, msg = M.buildOne(name, spec, Enum.HumanoidRigType.R6)
		table.insert(log, (ok and "OK  " or "ERR ") .. msg)
		task.wait(0.25)
	end
	table.sort(log)
	return log
end

function M.buildAll()
	local log = {}
	for _, line in ipairs(M.buildR15All()) do table.insert(log, line) end
	for _, line in ipairs(M.buildR6All()) do table.insert(log, line) end
	return table.concat(log, "\n")
end

return M
