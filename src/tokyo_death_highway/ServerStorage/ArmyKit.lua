--!nocheck
-- ArmyKit (edit-time tool, ServerStorage; not used while playing) - Dec 24 2026
-- Builds the five armies from our own uploads (Assets\Weapons_v3\src\soldier.py): R15 bodies with catalog heads (skin, face,
-- hair, beard) and Blender uniforms, one mesh per body part, all from one 2048 atlas per army.
--   require(ServerStorage.ArmyKit:Clone()).run()            -- guns, trucks and every soldier
--   require(ServerStorage.ArmyKit:Clone()).soldiers("Union")
local IS, RS, SS = game:GetService("InsertService"), game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
local K = {}
local rgb = Color3.fromRGB
K.UNIFORM = { Sakura = 95973963701426, Union = 111570762924577, Federation = 105082897865140, Dragon = 91244393840762, Great = 118511096532929, Jade = 95973963701426 }
K.BAND = { Jade = rgb(78, 190, 172) } -- the armband of somebody else in their own colour
K.PATCH = { Jade = "rbxassetid://139531404998553" }
K.FROM = { Jade = "Sakura" } -- Jade Island wears the cut of its ally, in sea grey
K.GUNS_ID, K.TRUCKS_ID = 121987817859730, 76065450846400
-- the body under the cloth has the colour of the cloth, so no skin shows in a bent elbow
K.CLOTH = { Sakura = rgb(84, 92, 62), Union = rgb(64, 72, 52), Federation = rgb(138, 118, 90), Dragon = rgb(92, 98, 106), Great = rgb(66, 78, 46), Jade = rgb(66, 82, 86) }
K.TINT = { Dragon = rgb(176, 202, 244), Jade = rgb(150, 196, 214) } -- their cloth goes with the blue catalog vests
local MALE = { Height = 1.02, Width = 1.0, Depth = 0.98, Head = 0.96, Proportion = 0.25, BodyType = 0.25 }
local PALE, LIGHT, WARM, TAN, BROWN, DARK = rgb(240, 212, 192), rgb(236, 202, 176), rgb(228, 188, 156), rgb(206, 162, 126), rgb(146, 104, 76), rgb(98, 68, 50)
local BUZZ, SHORT = "4773873546", "128660233600965"
-- catalog heads with real faces (Dec 24 2026)
local STERN, SOLDIER, OLD, GAZE, GUY, SLEEK, BLUE = 92292869412188, 123196446076003, 102531567771751, 79760301003554, 74576647267018, 88439504266739, 94569697236110
-- Everything a soldier wears on top is real catalog UGC (picked without real flags): helmet, face, vest, belt, pack. Our own Blender cloth
-- stays on arms, hips and legs (3D folds, knee pads, armband). shirt = classic shirt for the chest under the vest, torso = its plain colour.
K.LOOKS = {
	Federation = {
		{ skin = LIGHT, head = STERN, hat = "135547834645893,6564270890", front = "104681773713622,119245625625615", waist = "134367409036946", back = "81020947732451", torso = rgb(112, 88, 62) },
		{ skin = DARK, head = SOLDIER, hat = "134322584634689", neck = "138389347588090", front = "118297163949243", waist = "134367409036946", back = "6808088932", torso = rgb(112, 88, 62) },
		{ skin = BROWN, head = OLD, hat = "12636364117,6564270890", front = "104681773713622,119245625625615", waist = "85108830951302", back = "9240215568", torso = rgb(112, 88, 62) },
	},
	Sakura = {
		{ skin = WARM, head = SLEEK, hair = BUZZ, hat = "15839601908", front = "16020702839", waist = "16281394103", shirt = 11841801652 },
		{ skin = LIGHT, head = GAZE, hair = BUZZ, hat = "15839601908", front = "15932297430,15914334760", waist = "16281394103", back = "16020869028", shirt = 11841801652 },
		{ skin = TAN, head = OLD, hair = BUZZ, hat = "15839388204,114899573944519", front = "15914327933,15914334760", waist = "16281394103", shirt = 11841801652 },
	},
	Union = {
		{ skin = PALE, head = BLUE, hat = "92377926558643", front = "15054557004", back = "17173900947", shirt = 11380988427 },
		{ skin = LIGHT, head = SOLDIER, hat = "11203818099,15676620223", front = "15676549480,97538261279935", shirt = 11380988427 },
		{ skin = PALE, head = GUY, hat = "10436686086", faceAcc = "13763549232", front = "106031581127047", back = "17173900947", shirt = 11380988427 },
	},
	Dragon = {
		{ skin = WARM, head = SLEEK, hair = BUZZ, hat = "85165567104207", front = "107880781700604,97520899987867", torso = rgb(38, 46, 62) },
		{ skin = LIGHT, head = GUY, hat = "124682169270440,97880734829060", faceAcc = "12586895741", front = "107880781700604,97520899987867", torso = rgb(38, 46, 62) },
		{ skin = TAN, head = SOLDIER, hair = BUZZ, hat = "85165567104207,97880734829060", neck = "13950662956", front = "107880781700604,97520899987867", back = "13651613898", torso = rgb(38, 46, 62) },
	},
	Great = {
		{ skin = TAN, head = GUY, hair = BUZZ, hat = "117534169790689", neck = "10228640027", front = "110891920792707", torso = rgb(52, 62, 40) },
		{ skin = WARM, head = SLEEK, hair = BUZZ, hat = "12520169181", neck = "8087418890", front = "110891920792707", back = "13651613898", torso = rgb(52, 62, 40) },
		{ skin = TAN, head = OLD, hair = BUZZ, hat = "12987821544", neck = "10228640027", front = "17344691850", torso = rgb(52, 62, 40) },
	},
}
-- the six classes of the WAR mode (Dec 25 2026): the same cloth, but you see from far away who is who. R15_<army>_<Class>, on top of the
-- first look of the army. Recon = hood or boonie hat, Heavy = thick armour, Support = medic bag, Command = beret or cap + radio, Crewman = tank helmet.
K.CLASS = {
	Union = {
		Engineer = { skin = LIGHT, head = SOLDIER, hat = "11203818099", faceAcc = "112590039680899", front = "97538261279935", waist = "14555107378", back = "125515604002417", shirt = 11380988427 },
		Assault = { skin = LIGHT, head = SOLDIER, hat = "11203818099,15676620223", front = "15676549480,97538261279935", shirt = 11380988427 },
		Recon = { skin = PALE, head = GUY, hat = "5637451858", back = "5637482725", front = "97538261279935", shirt = 11380988427 },
		Heavy = { skin = PALE, head = GUY, hat = "10436686086", front = "139483454876137", back = "17173900947", shirt = 11380988427 },
		Support = { skin = LIGHT, head = SOLDIER, hat = "11203818099", front = "15054557004", back = "15279926234", waist = "97014089649690", shirt = 11380988427 },
		Command = { skin = PALE, head = BLUE, hat = "92377926558643", front = "97538261279935", back = "13156246756", shirt = 11380988427 },
		Crewman = { skin = PALE, head = GUY, hat = "71465318337998", front = "97538261279935", shirt = 11380988427 },
	},
	Dragon = {
		Engineer = { skin = WARM, head = GAZE, hat = "124682169270440", faceAcc = "112590039680899", front = "107880781700604", waist = "14555107378", back = "125515604002417", torso = rgb(38, 46, 62) },
		Assault = { skin = WARM, head = SLEEK, hat = "85165567104207", front = "107880781700604,97520899987867", torso = rgb(38, 46, 62) },
		Recon = { skin = WARM, head = GAZE, hat = "131846634378317", neck = "13950662956", front = "107880781700604", torso = rgb(38, 46, 62) },
		Heavy = { skin = LIGHT, head = GUY, hat = "124682169270440,97880734829060", front = "91235728493476", back = "125515604002417", torso = rgb(38, 46, 62) },
		Support = { skin = WARM, head = SLEEK, hat = "85165567104207", front = "107880781700604", back = "15279926234", waist = "97014089649690", torso = rgb(38, 46, 62) },
		Command = { skin = TAN, head = OLD, hair = BUZZ, hat = "96561689482048", front = "107880781700604", back = "13156261986", torso = rgb(38, 46, 62) },
		Crewman = { skin = LIGHT, head = SOLDIER, hat = "15265628634", front = "107880781700604", torso = rgb(38, 46, 62) },
	},
	Federation = {
		Engineer = { skin = BROWN, head = OLD, hat = "12636364117", faceAcc = "112590039680899", front = "104681773713622", waist = "14555107378", back = "6808088932", torso = rgb(112, 88, 62) },
		Assault = { skin = LIGHT, head = STERN, hat = "135547834645893,6564270890", front = "104681773713622,119245625625615", waist = "134367409036946", torso = rgb(112, 88, 62) },
		Recon = { skin = DARK, head = SOLDIER, hat = "14805469320", neck = "138389347588090", front = "118297163949243", waist = "134367409036946", torso = rgb(112, 88, 62) },
		Heavy = { skin = BROWN, head = OLD, hat = "12636364117,6564270890", front = "103523064648397", back = "81020947732451", torso = rgb(112, 88, 62) },
		Support = { skin = LIGHT, head = STERN, hat = "135547834645893", front = "104681773713622", back = "15279926234", waist = "97014089649690", torso = rgb(112, 88, 62) },
		Command = { skin = BROWN, head = OLD, hat = "134322584634689", front = "118297163949243", back = "9240215568", waist = "85108830951302", torso = rgb(112, 88, 62) },
		Crewman = { skin = LIGHT, head = GUY, hat = "4794251188", front = "118297163949243", waist = "134367409036946", torso = rgb(112, 88, 62) },
	},
	Sakura = {
		Engineer = { skin = WARM, head = SLEEK, hair = BUZZ, hat = "15839601908", faceAcc = "112590039680899", front = "16020702839", waist = "14555107378", back = "16020869028", shirt = 11841801652 },
		Assault = { skin = WARM, head = SLEEK, hair = BUZZ, hat = "15839601908", front = "15932297430,15914334760", waist = "16281394103", shirt = 11841801652 },
		Recon = { skin = LIGHT, head = GAZE, hair = BUZZ, hat = "5637451858", back = "5637482725", front = "16020702839", waist = "16281394103", shirt = 11841801652 },
		Heavy = { skin = TAN, head = OLD, hair = BUZZ, hat = "15839601908", front = "15932297430,86465154221096", back = "16020869028", shirt = 11841801652 },
		Support = { skin = LIGHT, head = GAZE, hair = BUZZ, hat = "15839601908", front = "16020702839", back = "15279926234", waist = "97014089649690", shirt = 11841801652 },
		Command = { skin = TAN, head = OLD, hair = BUZZ, hat = "15839388204", front = "15914327933,15914334760", back = "13156246756", waist = "16281394103", shirt = 11841801652 },
		Crewman = { skin = WARM, head = SLEEK, hair = BUZZ, hat = "95565789251349", front = "15914327933", waist = "16281394103", shirt = 11841801652 },
	},
	Jade = { -- black gear over sea grey cloth
		Engineer = { skin = WARM, head = SLEEK, hair = BUZZ, hat = "11712919725", faceAcc = "112590039680899", front = "138865739156425", waist = "14555107378", back = "125515604002417", torso = rgb(44, 54, 58) },
		Assault = { skin = WARM, head = SLEEK, hair = BUZZ, hat = "119639273077973", front = "138865739156425", torso = rgb(44, 54, 58) },
		Recon = { skin = LIGHT, head = GAZE, hair = BUZZ, hat = "116839374752146", neck = "13950662956", front = "89985831397392", torso = rgb(44, 54, 58) },
		Heavy = { skin = TAN, head = SOLDIER, hat = "121033172398877", front = "135023123514733", back = "17069340537", torso = rgb(44, 54, 58) },
		Support = { skin = LIGHT, head = GAZE, hair = BUZZ, hat = "11712919725", front = "138865739156425", back = "15279926234", waist = "97014089649690", torso = rgb(44, 54, 58) },
		Command = { skin = TAN, head = OLD, hair = BUZZ, hat = "7084418627", front = "89985831397392", back = "13156246756", torso = rgb(44, 54, 58) },
		Crewman = { skin = WARM, head = GUY, hat = "72536673181871", front = "89985831397392", torso = rgb(44, 54, 58) },
	},
	Great = {
		Engineer = { skin = TAN, head = GUY, hair = BUZZ, hat = "12753564291", faceAcc = "112590039680899", front = "110891920792707", waist = "14555107378", back = "17173900947", torso = rgb(52, 62, 40) },
		Assault = { skin = TAN, head = GUY, hair = BUZZ, hat = "15031024187", neck = "10228640027", front = "110891920792707", torso = rgb(52, 62, 40) },
		Recon = { skin = WARM, head = SLEEK, hair = BUZZ, hat = "12520169181", neck = "8087418890", front = "110891920792707", back = "5637482725", torso = rgb(52, 62, 40) },
		Heavy = { skin = TAN, head = OLD, hair = BUZZ, hat = "12753564291", front = "10679943660", back = "17173900947", torso = rgb(52, 62, 40) },
		Support = { skin = WARM, head = GAZE, hair = BUZZ, hat = "12987821544", front = "110891920792707", back = "15279926234", waist = "97014089649690", torso = rgb(52, 62, 40) },
		Command = { skin = TAN, head = OLD, hair = BUZZ, hat = "10788217931", front = "110891920792707", back = "13651613898", torso = rgb(52, 62, 40) },
		Crewman = { skin = TAN, head = GUY, hat = "72209847242560", front = "110891920792707", torso = rgb(52, 62, 40) },
	},
}
-- where the body parts stand in the soldier's own space (feet on 0, front -Z): the size the uniforms were cut for
local REST = {
	Head = { 0, 4.586, 0 }, UpperTorso = { 0, 3.200, 0 }, LowerTorso = { 0, 2.200, 0 }, RightUpperArm = { 1.5, 3.369, 0 }, LeftUpperArm = { -1.5, 3.369, 0 }, RightLowerArm = { 1.5, 2.776, 0 }, LeftLowerArm = { -1.5, 2.776, 0 },
	RightHand = { 1.5, 2.150, 0 }, LeftHand = { -1.5, 2.150, 0 }, RightUpperLeg = { 0.5, 1.579, 0 }, LeftUpperLeg = { -0.5, 1.579, 0 }, RightLowerLeg = { 0.5, 0.799, 0 }, LeftLowerLeg = { -0.5, 0.799, 0 }, RightFoot = { 0.5, 0.150, 0 }, LeftFoot = { -0.5, 0.150, 0 },
}
local function quiet(p)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, false, true
	p.PivotOffset = CFrame.new()
end
local function meshes(id, name)
	local root, by = IS:LoadAsset(id), {}
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("MeshPart") then
			local g = d.Name:gsub("%.%d+$", ""):match("^" .. name .. "_+(.+)$")
			if g then by[g] = d end
		end
	end
	return root, by
end
local TURN = CFrame.Angles(0, math.pi, 0) -- the upload looks the other way

-- catalog heads arrive a few studs off: put the head on the neck and every catalog piece on its own attachment
function K.settle(m)
	local h, t = m:FindFirstChild("Head"), m:FindFirstChild("UpperTorso")
	local a, b = t and t:FindFirstChild("NeckRigAttachment"), h and h:FindFirstChild("NeckRigAttachment")
	if a and b then h.CFrame = t.CFrame * a.CFrame * b.CFrame:Inverse() end
	for _, acc in ipairs(m:GetChildren()) do
		local hd = acc:IsA("Accessory") and acc:FindFirstChild("Handle")
		if hd and not hd:FindFirstChildOfClass("WrapLayer") then
			for _, at in ipairs(hd:GetChildren()) do
				if at:IsA("Attachment") and not at.Name:find("Rig") then
					for _, p in ipairs(m:GetChildren()) do
						local on = p:IsA("BasePart") and p:FindFirstChild(at.Name)
						if on and on:IsA("Attachment") then hd.CFrame = p.CFrame * on.CFrame * at.CFrame:Inverse() end
					end
				end
			end
		end
	end
end

-- everybody else gets a real catalog face too: only the head's mesh and picture change, clothes and hair stay
K.FACES = {
	R15_Soldier_1 = STERN, R15_Soldier_2 = SLEEK, R15_Soldier_3 = SOLDIER, R15_Officer = OLD, R15_Medic = GAZE, R15_Marksman = GUY, R15_Hunter = OLD, R15_Police_1 = GAZE, R15_Police_2 = SLEEK, R15_Riot = SOLDIER,
	R15_Firefighter = STERN, R15_Worker_1 = OLD, R15_Worker_2 = SLEEK, R15_Mechanic = GUY, R15_Great_Mech = SLEEK, R15_Doctor_1 = SLEEK, R15_Cook = "b94334388569969",
	R15_Doctor_2 = "b22707494650736", R15_Paramedic = "b69713869657352", NPC_Aoi_R15 = "b264631990829410", NPC_Fumiko_R15 = "b168336409659740", NPC_Hana_R15 = "b22707494650736", NPC_Haruka_R15 = "b245661970336062",
	NPC_Mina_R15 = "b157227488289976", NPC_Sora_R15 = "b5755879758251", NPC_Kenji_R15 = "b41947643849331", NPC_Ono_R15 = SLEEK, NPC_Ren_R15 = GAZE, NPC_Watanabe_R15 = STERN,
}
function K.faces(only)
	local out, known = {}, {}
	for name, id in pairs(K.FACES) do
		local m = SS.AllyTemplates:FindFirstChild(name)
		local head = m and m:FindFirstChild("Head")
		if head and head:IsA("MeshPart") and (not only or only == name) then
			if type(id) == "string" then -- "b..." is a bundle: the head is one of its items
				local bundle = id
				id = known[bundle]
				if not id then
					for _, it in ipairs(game:GetService("AssetService"):GetBundleDetailsAsync(tonumber(bundle:sub(2))).Items) do if tostring(it.AssetType):find("DynamicHead") then id = it.Id end end
					known[bundle] = id
				end
			end
			local ok, msg = pcall(function()
				local d = Instance.new("HumanoidDescription")
				d.Head, d.HeadColor = id, head.Color
				local donor = game:GetService("Players"):CreateHumanoidModelFromDescription(d, Enum.HumanoidRigType.R15)
				local dh = donor.Head
				local size = head.Size
				head:ApplyMesh(dh)
				head.Size = Vector3.new(size.X, size.X * dh.Size.Y / dh.Size.X, size.X * dh.Size.Z / dh.Size.X)
				head.TextureID = dh.TextureID
				for _, x in ipairs(head:GetChildren()) do if x:IsA("Decal") or x:IsA("SurfaceAppearance") or x:IsA("FaceControls") then x:Destroy() end end
				for _, x in ipairs(dh:GetChildren()) do if x:IsA("SurfaceAppearance") or x:IsA("FaceControls") then x:Clone().Parent = head end end
				head.CastShadow = true
				donor:Destroy()
				m:SetAttribute("Face", id)
			end)
			table.insert(out, (ok and "OK " or "ERR ") .. name .. " " .. (ok and "" or tostring(msg)))
		end
	end
	return table.concat(out, "\n")
end

function K.soldiers(only, classes)
	local out = {}
	local ACB = require(SS.AllyCatalogBuilder:Clone())
	for army, id in pairs(K.UNIFORM) do
		if not only or only == army then
			local root, by = meshes(id, "Sol" .. (K.FROM[army] or army))
			for i, look in pairs(classes and K.CLASS[army] or K.LOOKS[army] or {}) do
				local name = ("R15_%s_%s"):format(army, tostring(i))
				local ok, msg = ACB.buildOne(name, { skin = look.skin, bodyParts = { Head = look.head }, hair = look.hair, hat = look.hat, faceAcc = look.faceAcc, neck = look.neck, front = look.front, back = look.back, waist = look.waist, shirt = look.shirt, scales = MALE }, Enum.HumanoidRigType.R15)
				local m = SS.AllyTemplates:FindFirstChild(name)
				if not ok or not m then table.insert(out, "ERR " .. name .. " " .. tostring(msg)) continue end
				K.settle(m)
				for _, d in ipairs(m:GetChildren()) do if d:IsA("Pants") or (d:IsA("Shirt") and not look.shirt) or d:GetAttribute("Uniform") then d:Destroy() end end
				local bc = m:FindFirstChildOfClass("BodyColors")
				if bc then
					local c = K.CLOTH[army]
					bc.TorsoColor3, bc.LeftArmColor3, bc.RightArmColor3, bc.LeftLegColor3, bc.RightLegColor3 = c, c, c, c, c
				end
				local n = 0
				for g, src in pairs(by) do
					local part, extra = g:match("^(%a+)_(%a+)$")
					part = part or g
					local wear = part ~= "Head" and part ~= "UpperTorso" and (not extra or extra == "Band") -- head and chest are catalog gear
					local body = m:FindFirstChild(part)
					if wear and body and REST[part] then
						if part ~= "Head" then body.Color = K.CLOTH[army] end
						local p = src:Clone()
						quiet(p)
						p.Name = "U_" .. g
						p.Color, p.Material = K.CLOTH[army], Enum.Material.Fabric
						p:SetAttribute("Uniform", true)
						local rest = CFrame.new(table.unpack(REST[part]))
						local c0 = rest:Inverse() * TURN * src.CFrame
						p.CFrame = body.CFrame * c0
						local w = Instance.new("Weld")
						w.Name, w.Part0, w.Part1, w.C0 = "Uniform", body, p, c0
						w.Parent = p
						p.Parent = m
						if K.BAND[army] and extra == "Band" then
							for _, x in ipairs(p:GetChildren()) do if x:IsA("SurfaceAppearance") then x.Color = K.BAND[army] end end
						end
						if K.TINT[army] and extra ~= "Band" then
							for _, x in ipairs(p:GetChildren()) do if x:IsA("SurfaceAppearance") then x.Color = K.TINT[army] end end
						end
						n += 1
					end
				end
				if K.PATCH[army] then -- the right sleeve carries the patch of the army the cloth came from: their own goes over it
					local arm, sl = m:FindFirstChild("RightUpperArm"), m:FindFirstChild("U_RightUpperArm")
					local p = Instance.new("Part")
					p.Name, p.Size, p.Color, p.Material = "U_RightUpperArm_Patch", Vector3.new(0.03, 0.44, 0.44), rgb(30, 50, 52), Enum.Material.Fabric
					quiet(p)
					p:SetAttribute("Uniform", true)
					local d = Instance.new("Decal")
					d.Texture, d.Face, d.Parent = K.PATCH[army], Enum.NormalId.Right, p
					local c0 = CFrame.new((sl and sl.Size.X / 2 or arm.Size.X / 2 + 0.04) + 0.008, 0.25, 0)
					p.CFrame = arm.CFrame * c0
					local w = Instance.new("Weld")
					w.Name, w.Part0, w.Part1, w.C0, w.Parent = "Uniform", arm, p, c0, p
					p.Parent = m
				end
				if look.torso then
					bc = m:FindFirstChildOfClass("BodyColors")
					if bc then bc.TorsoColor3 = look.torso end
					m.UpperTorso.Color, m.UpperTorso.Material = look.torso, Enum.Material.Fabric
				end
				for _, d in ipairs(m:GetDescendants()) do -- only the body itself throws a shadow (32 people = 4 million shadow triangles otherwise)
					if d:IsA("BasePart") and true then d.CastShadow = false end
					if d:IsA("MeshPart") then pcall(function() d.CollisionFidelity = Enum.CollisionFidelity.Box end) end
				end
				m:SetAttribute("Army", army)
				table.insert(out, ("OK %s %d pieces"):format(name, n))
			end
			root:Destroy()
		end
	end
	return table.concat(out, "\n")
end

function K.guns()
	local AK = require(SS.ArmsKit:Clone())
	local out = {}
	for name, spec in pairs({ QBZ191 = { out = "TLN_QBZ191", len = 4.85 }, STV215 = { out = "TLN_STV215", len = 4.4 } }) do
		local root, by = meshes(K.GUNS_ID, name)
		local m = AK.model(by, spec, name)
		local f = RS.HorrorGame.WeaponModel
		local old = f:FindFirstChild(m.Name)
		if old then old:Destroy() end
		m.Parent = f
		root:Destroy()
		table.insert(out, m.Name)
	end
	return table.concat(out, " ")
end

-- the convoy: size in studs (length), boxes you bump into { size, centre } as shares of the model's box
K.TRUCKS = {
	PactTruck = { out = "TLN_PactTruck", len = 33 }, WreckTruck = { out = "TLN_WreckTruck", len = 32 }, WreckHMV = { out = "TLN_WreckHMV", len = 21.5 },
}
function K.trucks()
	local out = {}
	local f = SS.HighwayTemplates
	for name, spec in pairs(K.TRUCKS) do
		local root, by = meshes(K.TRUCKS_ID, name)
		local m = Instance.new("Model")
		m.Name = spec.out
		local vis = Instance.new("Model")
		vis.Name, vis.Parent = "Visual", m
		local lo, hi = Vector3.one * 1e5, Vector3.one * -1e5
		for g, d in pairs(by) do
			if g ~= "Handle" and g ~= "End" and not g:match("^At") then
				local p = d:Clone()
				p.Name = g
				p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.PivotOffset = true, false, false, false, true, CFrame.new()
				p.Material = Enum.Material.Metal
				p.Parent = vis
				lo, hi = lo:Min(p.Position - p.Size / 2), hi:Max(p.Position + p.Size / 2)
			end
		end
		local s = spec.len / (hi.Z - lo.Z)
		vis.WorldPivot = CFrame.new((lo.X + hi.X) / 2, lo.Y, (lo.Z + hi.Z) / 2)
		vis:PivotTo(CFrame.new())
		vis:ScaleTo(s)
		local size = (hi - lo) * s
		local base = Instance.new("Part")
		base.Name, base.Anchored, base.CanCollide, base.CanQuery, base.CanTouch, base.Transparency, base.Size, base.CFrame = "Root", true, false, false, false, 1, Vector3.new(1, 1, 1), CFrame.new(0, 0.5, 0)
		base.PivotOffset = CFrame.new(0, -0.5, 0)
		base.Parent = m
		m.PrimaryPart = base
		local W, H, L = size.X, size.Y, size.Z
		local boxes = name == "WreckHMV" and { { W * 0.86, H * 0.42, L * 0.96, 0, H * 0.27, 0 }, { W * 0.80, H * 0.24, L * 0.52, 0, H * 0.54, L * 0.14 } }
			or { { W * 0.80, H * 0.44, L * 0.36, 0, H * 0.30, -L * 0.30 }, { W * 0.78, H * 0.30, L * 0.14, 0, H * 0.60, -L * 0.18 }, { W * 0.92, (name == "PactTruck" and 0.80 or 0.36) * H, L * 0.58, 0, (name == "PactTruck" and 0.56 or 0.36) * H, L * 0.20 } }
		for _, b in ipairs(boxes) do
			local p = Instance.new("Part")
			p.Name, p.Anchored, p.Transparency, p.CanTouch, p.Material, p.Size, p.CFrame = "Collider", true, 1, false, Enum.Material.Metal, Vector3.new(b[1], b[2], b[3]), CFrame.new(b[4], b[5], b[6])
			p.Parent = m
		end
		m:SetAttribute("HighwayKit", name)
		local old = f:FindFirstChild(m.Name)
		if old then old:Destroy() end
		m.Parent = f
		root:Destroy()
		table.insert(out, ("%s %.1f x %.1f x %.1f"):format(m.Name, W, H, L))
	end
	return table.concat(out, "\n")
end
-- Khanh, the mechanic from the Great Nation: a civilian in coveralls (all catalog)
function K.people()
	local ACB = require(SS.AllyCatalogBuilder:Clone())
	local J, P = Enum.AccessoryType.Jacket, Enum.AccessoryType.Pants
	local ok, msg = ACB.buildOne("R15_Great_Mech", { skin = TAN, face = 7074764, shirt = 111350397656110, hair = SHORT, faceAcc = "112590039680899", waist = "14555107378", layered = { { id = 91074933286144, accType = P, order = 4 } }, scales = MALE }, Enum.HumanoidRigType.R15)
	return tostring(ok) .. " " .. tostring(msg)
end
function K.run()
	return table.concat({ K.guns(), SS:FindFirstChild("HighwayTemplates") and K.trucks() or "no road here", K.soldiers(), K.people(), K.faces() }, "\n")
end
return K
