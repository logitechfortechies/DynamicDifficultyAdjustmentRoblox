-- ArmsKit (edit-time tool, ServerStorage; not used while playing) - Dec 24 2026
-- Builds the weapon models from the packed uploads (Assets\Weapons_v3\src\glbpack.py: many guns / skins in one .glb, each
-- part with its four maps). Parts come in as <GUN>_<group>; skins as tiles SK__<skin id> that carry the maps only.
--   require(ServerStorage.ArmsKit).run({ guns = {assetId...}, skins = {assetId...} })
local InsertService, RS, SS = game:GetService("InsertService"), game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
local K = {}
local M = Enum.Material
K.UNDER = Color3.fromRGB(44, 44, 46)
-- pale skins are taken down a little: pure white blooms in a flashlight beam and looks like it glows
K.TINT = { WS_SFP9_Hagoromo = 0.76, WS_USP_Printstream = 0.72, WS_M1500_Okuri = 0.80, WS_Judge_SakuraBrass = 0.84, WS_PM9_Kamaitachi = 0.86, WS_Rifle_HisameFrost = 0.80, WS_Miroku_Tsuchigumo = 0.88, WS_M4_Tenku = 0.86, WS_Shotgun_Hanafubuki = 0.86, WS_ASVAL_Snow = 0.80, WS_ASVAL_Yuki = 0.80, WS_Katana_Yuki = 0.84 }
function K.tint(m)
	local t = K.TINT[m.Name]
	if not t then return end
	for _, sa in ipairs(m:GetDescendants()) do
		if sa:IsA("SurfaceAppearance") then pcall(function() sa.Color = Color3.new(t, t, t) end) end
	end
end
local GLASS = { Color = Color3.fromRGB(52, 66, 78), Material = M.Glass, Transparency = 0.22, Reflectance = 0.25 }

-- upload name -> what it is. len = studs from butt to muzzle; out = model name in HorrorGame.WeaponModel; item = item id
K.GUNS = {
	SMG          = { out = "TLN_SMG", item = "SMG", len = 2.15 },
	USP          = { out = "TLN_USP", item = "USP", len = 1.46 },
	Judge        = { out = "TLN_Judge", item = "Judge", len = 2.75 },
	HuntingRifle = { out = "TLN_HuntingRifle", item = "HuntingRifle", len = 5.6 },
	M4           = { out = "TLN_M4", item = "M4", len = 4.4 },
	Type20       = { out = "TLN_Type20", item = "Type20", len = 4.45 },
	ASVAL        = { out = "TLN_ASVAL", item = "ASVAL", len = 4.4 },
	AK12M        = { out = "TLN_AK12M", item = "AK12M", len = 5.09 },
	RPG7         = { out = "TLN_RPG7", item = "RPG7", len = 6.5, rename = { Round = "Shell" } },
	SIG552       = { out = "TLN_SIG552", item = "SIG552", len = 4.24 },
	M16          = { out = "TLN_M16", item = "M16", len = 5.3 },
	VSS          = { out = "TLN_VSS", item = "VSS", len = 4.5 },
	Magnum       = { out = "TLN_Magnum", item = "Magnum44", len = 2.3 },
	Marakov      = { out = "TLN_Marakov", item = "Handgun", len = 1.36 },
	Shotgun      = { out = "TLN_Shotgun", item = "Shotgun", len = 4.6 },
	M95          = { out = "TLN_M95", item = "M95", len = 6.1, rename = { Bipod = "Foregrip" } }, -- the left hand goes where the folded bipod is
	Gustaf       = { out = "TLN_Gustaf", item = "Gustaf", len = 5.0, rename = { Round = "Shell" } },
	-- (Dec 25 2026) player versions of the three soldier rifles: bare, with every mount
	AK12P        = { out = "TLN_AK12", item = "AK12", len = 4.85 },
	QBZ191P      = { out = "TLN_QBZ191", item = "QBZ191", len = 4.35 },
	STV215P      = { out = "TLN_STV215", item = "STV215", len = 4.12 },
	-- (Dec 25 2026) NATO and Pact
	M249         = { out = "TLN_M249", item = "M249", len = 5.55 },
	PKP          = { out = "TLN_PKP", item = "PKP", len = 5.8, rename = { Bipod = "Foregrip", Handguard = "Carry" } }, -- the left hand goes where the folded bipod is
	SVD          = { out = "TLN_SVD", item = "SVD", len = 5.9 },
	PP19         = { out = "TLN_PP19", item = "PP19", len = 3.75 },
}
K.MELEE = {
	Shovel     = { item = "Shovel", len = 3.6 },
	Bayonet89  = { item = "CombatKnife", len = 1.85 },
	BrigadeAxe = { item = "FireAxe", len = 2.9 },
	Crowbar    = { item = "Crowbar", len = 3.6 },
	Kanabo     = { item = "Kanabo", len = 4.7 },
}
K.ALIAS = { PumpShotgun = "Shotgun" }
-- skin id -> upload name of the gun it belongs to
K.SKINS = {
	WS_AK12M_Takemikazuchi = "AK12M", WS_AK12_Morozko = "AK12", WS_AK12_ZharPtitsa = "AK12", WS_QBZ191_Nian = "QBZ191", WS_QBZ191_Qinglong = "QBZ191",
	WS_SIG552_Susanoo = "SIG552", WS_M16_Amaterasu = "M16",
	WS_VSS_Tsukuyomi = "VSS",
	WS_PM9_Kamaitachi = "SMG", WS_PM9_Tanuki = "SMG", WS_SMG_Hazard = "SMG", WS_SMG_YomiCrimson = "SMG",
	WS_SFP9_Karasu = "USP", WS_SFP9_Hagoromo = "USP", WS_USP_Printstream = "USP",
	WS_Miroku_Kintsugi = "Judge", WS_Miroku_Tsuchigumo = "Judge", WS_Judge_SakuraBrass = "Judge",
	WS_M1500_Yamabiko = "HuntingRifle", WS_M1500_Okuri = "HuntingRifle", WS_Rifle_CedarStalker = "HuntingRifle", WS_Rifle_HisameFrost = "HuntingRifle",
	WS_Type20_Homeland = "Type20", WS_Type20_Shuten = "Type20", WS_Shovel_Kappa = "Shovel", WS_Shovel_Daikoku = "Shovel",
	WS_M4_KitsuneAzure = "M4", WS_M4_OniShogun = "M4", WS_M4_Futsunushi = "M4", WS_M4_Tenku = "M4",
	WS_Marakov_NightOps = "Marakov", WS_Magnum_Raijin = "Magnum", WS_Magnum_Amaterasu = "Magnum",
	WS_Shotgun_Damascus = "Shotgun", WS_Shotgun_Kagutsuchi = "Shotgun", WS_Shotgun_Hanafubuki = "Shotgun",
	WS_ASVAL_Yomotsu = "ASVAL", WS_ASVAL_Kagura = "ASVAL", WS_Minigun_Raitaro = "Minigun", WS_Minigun_Gashadokuro = "Minigun",
	WS_Katana_Muramasa = "Katana", WS_Katana_Kusanagi = "Katana",
}
local MELEE_ITEM = { Shovel = true, Katana = true }

local function quiet(p)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = true, false, false, false, true
	p.PivotOffset = CFrame.new()
end
local function isMarker(g) return g == "Handle" or g == "End" or g:sub(1, 2) == "At" end
-- all mesh parts of an upload, by gun
local function load_(assetId)
	local root = InsertService:LoadAsset(assetId)
	local by = {}
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("MeshPart") then
			local n = d.Name:gsub("%.%d+$", "")
			local gun, group = n:match("^(%w+)_+(.+)$")
			if gun and gun ~= "SK" and gun ~= "WS" then
				gun = K.ALIAS[gun] or gun
				by[gun] = by[gun] or {}
				if by[gun][group] then group ..= "B" end -- a big mesh comes in two pieces of the same name (glbpack halve)
				by[gun][group] = d
			end
		end
	end
	return root, by
end
local function look(p, group)
	quiet(p)
	if isMarker(group) or group:match("^At_") or group:match("^Eye_") or group:match("^Tip_") then
		p.Transparency, p.CastShadow = 1, false
		for _, c in ipairs(p:GetChildren()) do c:Destroy() end
	elseif group:find("Lens$") then
		for _, c in ipairs(p:GetChildren()) do c:Destroy() end
		for k, v in pairs(GLASS) do p[k] = v end
	else
		p.Color, p.Material, p.Reflectance = K.UNDER, M.SmoothPlastic, 0 -- dark under the maps, so a gun whose textures are still loading is dark metal and not bright white
	end
	if group == "MagExt" then p.Transparency = 1 end
end
local function span(handle, parts)
	local a, b = math.huge, -math.huge
	for _, p in ipairs(parts) do
		if p.Transparency < 1 then
			local z = handle.CFrame:PointToObjectSpace(p.Position).Z
			a, b = math.min(a, z - p.Size.Z / 2), math.max(b, z + p.Size.Z / 2)
		end
	end
	return b - a
end
function K.model(groups, spec, key)
	local model = Instance.new("Model")
	model.Name = spec.out or spec.item
	local handle, parts = nil, {}
	for g, d in pairs(groups) do
		g = spec.rename and spec.rename[g] or g
		local p = d:Clone()
		p.Name = g
		look(p, g)
		p.Parent = model
		if g == "Handle" then handle = p else table.insert(parts, p) end
	end
	assert(handle and model:FindFirstChild("End"), key .. ": no Handle / End")
	-- (Dec 25 2026) some packs come in the other way round: the muzzle is always at -Z of the handle
	if handle.CFrame:PointToObjectSpace(model.End.Position).Z > 0 then handle.CFrame *= CFrame.Angles(0, math.pi, 0) end
	model.PrimaryPart = handle
	local scale = spec.len / span(handle, parts)
	model:ScaleTo(scale)
	for _, p in ipairs(parts) do
		local w = Instance.new("WeldConstraint")
		w.Name, w.Part0, w.Part1, w.Parent = p.Name, handle, p, handle
	end
	for _, p in ipairs(model:GetChildren()) do if p:IsA("BasePart") then p.Anchored = false end end
	model:SetAttribute("GunKit", key)
	model:SetAttribute("Scale", scale)
	return model, scale
end
local function backup(o, tag)
	local bk = SS:FindFirstChild("WeaponBackup") or Instance.new("Folder")
	bk.Name, bk.Parent = "WeaponBackup", SS
	local n = "Dec24_" .. tag .. o.Name
	if not bk:FindFirstChild(n) then local c = o:Clone() c.Name = n c.Parent = bk end
end
local function swap(folder, model, tag)
	local old = folder:FindFirstChild(model.Name)
	if old then backup(old, tag) old:Destroy() end
	model.Parent = folder
end
-- pickup template and inspect model: the same weapon, lying where the old one lay
local function props(item, src)
	for _, row in ipairs({ { SS:FindFirstChild("ItemTemplates"), "Tpl_" }, { RS.HorrorGame:FindFirstChild("InspectModels"), "Ins_" } }) do
		local dest, tag = row[1], row[2]
		if dest then
			local old = dest:FindFirstChild(item)
			local m = src:Clone()
			m.Name = item
			local ext = m:FindFirstChild("MagExt")
			if ext then ext:Destroy() end
			local anchored = old and old.PrimaryPart and old.PrimaryPart.Anchored
			for _, p in ipairs(m:GetDescendants()) do if p:IsA("BasePart") then p.Anchored = true end end
			m:PivotTo(old and old:GetPivot() or CFrame.new(0, 10, 0))
			if old then
				for k, v in pairs(old:GetAttributes()) do if k ~= "Scale" and k ~= "GunKit" then m:SetAttribute(k, v) end end
				for _, c in ipairs(old:GetChildren()) do if not c:IsA("BasePart") and not c:IsA("WeldConstraint") then c:Clone().Parent = m end end
			end
			if tag == "Tpl_" and not m:FindFirstChild("Quantity") then
				local q = Instance.new("IntValue")
				q.Name, q.Value, q.Parent = "Quantity", 1, m
			end
			for _, p in ipairs(m:GetDescendants()) do if p:IsA("BasePart") then p.Anchored = anchored == true end end
			if old then backup(old, tag) old:Destroy() end
			m.Parent = dest
		end
	end
end
-- the attachment kit: one model per part, markers named Mount / Eye / Tip, scale 1 (WeaponAttachments scales it to the gun)
function K.attachments(groups)
	local HG = RS.HorrorGame
	local f = HG:FindFirstChild("WeaponAttachments")
	if f then f:Destroy() end
	f = Instance.new("Folder")
	f.Name, f.Parent = "WeaponAttachments", HG
	local n = 0
	for g, d in pairs(groups) do
		local part = g:match("^(%u+)$")
		if part and groups["At_" .. part] then
			local m = Instance.new("Model")
			m.Name = part
			local function add(src, name, as)
				local p = src:Clone()
				look(p, as)
				p.Name, p.Parent = name, m
				return p
			end
			m.PrimaryPart = add(groups["At_" .. part], "Mount", "At_")
			add(d, part, part)
			if groups[part .. "Lens"] then add(groups[part .. "Lens"], part .. "Lens", "Lens") end
			if groups["Eye_" .. part] then add(groups["Eye_" .. part], "Eye", "Eye_x") end
			if groups["Tip_" .. part] then add(groups["Tip_" .. part], "Tip", "Tip_x") end
			m.Parent = f
			n += 1
		end
	end
	return n
end
-- the two new kinds of ammo: 12.7mm = the rifle box, a size up; 84mm = the launcher's own shell
function K.ammo()
	local T, I = SS:FindFirstChild("ItemTemplates"), RS.HorrorGame:FindFirstChild("InspectModels")
	local n = 0
	for _, f in ipairs({ T, I }) do
		local base = f and f:FindFirstChild("Ammo308")
		if base then
			if not f:FindFirstChild("Ammo50") then
				local m = base:Clone()
				m.Name = "Ammo50"
				if m:IsA("Model") then m:ScaleTo(m:GetScale() * 1.35) end
				m.Parent = f
				n += 1
			end
			for _, kind in ipairs({ { "TLN_Gustaf", "Round84" }, { "TLN_RPG7", "RocketPG7" } }) do
			local gun = RS.HorrorGame.WeaponModel:FindFirstChild(kind[1])
			local shell = gun and gun:FindFirstChild("Shell")
			if shell and base:IsA("Model") then
				local old = f:FindFirstChild(kind[2])
				if old then old:Destroy() end
				local m = Instance.new("Model")
				m.Name = kind[2]
				local p = shell:Clone()
				for _, c in ipairs(p:GetChildren()) do if not c:IsA("SurfaceAppearance") then c:Destroy() end end
				p.Name, p.Transparency, p.CanTouch, p.CanQuery, p.CanCollide = "Part", 0, true, true, base.PrimaryPart ~= nil and base.PrimaryPart.CanCollide
				p.Parent = m
				m.PrimaryPart = p
				for a_, v in pairs(base:GetAttributes()) do m:SetAttribute(a_, v) end
				for _, c in ipairs(base:GetChildren()) do if not c:IsA("BasePart") then c:Clone().Parent = m end end
				local bp = base.PrimaryPart or base:FindFirstChildWhichIsA("BasePart", true)
				p.Anchored = bp ~= nil and bp.Anchored
				m:PivotTo(base:GetPivot())
				m.Parent = f
				n += 1
			end
			end
		end
	end
	return n
end
-- the AK-12's grenade launcher: a part of its own that hangs where a grip would (attachment GPL)
function K.launcher(groups)
	local f = RS.HorrorGame:FindFirstChild("WeaponAttachments")
	local src, at = groups.Launcher, groups.AtUnder
	groups.Launcher = nil
	if not f or not src or not at then return "no launcher" end
	local old = f:FindFirstChild("GPL")
	if old then old:Destroy() end
	local m = Instance.new("Model")
	m.Name = "GPL"
	local hc = groups.Handle.CFrame
	if hc:PointToObjectSpace(groups.End.Position).Z > 0 then hc *= CFrame.Angles(0, math.pi, 0) end
	local mount = at:Clone()
	look(mount, "At_")
	mount.CFrame = CFrame.new(at.Position) * hc.Rotation
	mount.Name, mount.Parent = "Mount", m
	m.PrimaryPart = mount
	local p = src:Clone()
	look(p, "GPL")
	p.Name, p.Parent = "GPL", m
	-- where the grenade comes out: the front of the tube
	local tip = at:Clone()
	look(tip, "Tip_")
	local rel = hc:ToObjectSpace(p.CFrame)
	tip.CFrame = hc * CFrame.new(rel.X, rel.Y, rel.Z - p.Size.Z / 2)
	tip.Name, tip.Parent = "Tip", m
	m.Parent = f
	return "launcher"
end
function K.run(a)
	local HG, out = RS.HorrorGame, {}
	for _, asset in ipairs(a.guns or {}) do
		local root, by = load_(asset)
		for gun, groups in pairs(by) do
			if gun == "Attach" then
				table.insert(out, "attachments " .. K.attachments(groups))
			elseif K.GUNS[gun] then
				local s = K.GUNS[gun]
				if groups.Launcher and gun ~= "AK12M" then table.insert(out, K.launcher(groups)) end
				local m = K.model(groups, s, gun)
				swap(HG.WeaponModel, m, "")
				props(s.item, m)
				table.insert(out, gun)
			elseif K.MELEE[gun] then
				local s = K.MELEE[gun]
				local m = K.model(groups, s, s.item)
				props(s.item, m)
				m:Destroy()
				table.insert(out, gun)
			else
				table.insert(out, "?" .. gun)
			end
			task.wait()
		end
		root:Destroy()
	end
	if RS.HorrorGame.WeaponModel:FindFirstChild("TLN_Gustaf") then table.insert(out, "ammo " .. K.ammo()) end
	for _, asset in ipairs(a.skins or {}) do
		local root = InsertService:LoadAsset(asset)
		for _, d in ipairs(root:GetDescendants()) do
			local sk = d:IsA("SurfaceAppearance") and (d.Parent.Name:match("(WS_.+)$") or d.Parent.Parent.Name:match("(WS_.+)$"))
			sk = sk and sk:gsub("%.%d+$", "")
			local gun = sk and K.SKINS[sk]
			if gun then
				local s = K.GUNS[gun]
				local base = s and HG.WeaponModel:FindFirstChild(s.out) or HG.WeaponModel:FindFirstChild("TLN_" .. gun) or SS.ItemTemplates:FindFirstChild(gun)
				if base then
					local m = base:Clone()
					m.Name = sk
					local q = m:FindFirstChild("Quantity")
					if q then q:Destroy() end
					for _, sa in ipairs(m:GetDescendants()) do
						if sa:IsA("SurfaceAppearance") then
							local p = sa.Parent
							sa:Destroy()
							d:Clone().Parent = p
						end
					end
					for _, p in ipairs(m:GetDescendants()) do if p:IsA("BasePart") then p.Anchored = false end end
					m:SetAttribute(MELEE_ITEM[gun] and "MeleeSkinOf" or "SkinOf", gun)
					K.tint(m)
					swap(HG.WeaponSkins, m, "")
					table.insert(out, sk)
				else
					table.insert(out, "no base for " .. sk)
				end
			end
		end
		root:Destroy()
		task.wait()
	end
	return table.concat(out, ", ")
end
return K

-- (exclusive 1) Jan 1 2027

-- (guns 5) Jan 2 2027

-- (ak12m 1) Jan 2 2027
