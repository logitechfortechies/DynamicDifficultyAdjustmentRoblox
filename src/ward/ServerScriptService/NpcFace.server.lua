--!nocheck
-- NpcFace (ServerScriptService, Dec 26 2026): ;setnpc for soldiers (the WAR and every squad of SoldierBrain). A soldier gets the head of a Roblox
-- player: face, skin, hair, hats, and the name. The uniform and the gun stay. It lasts: a soldier who comes back under the same name keeps the face.
--   _G.TLN_SetSoldier(admin, who, user) -> ok, message      who = part of a name | "nearest" | "all" (your side) | "enemies"      user = name, id or "off"
--   _G.TLN_SoldierFace(model, side)  SoldierBrain calls it for every new soldier
local Players, SS = game:GetService("Players"), game:GetService("ServerStorage")
local AT = Enum.AccessoryType
local KEEP = { [AT.Face] = true, [AT.Eyebrow] = true, [AT.Eyelash] = true, [AT.Hat] = true, [AT.Hair] = true }
local HEADS = { "HatAttachment", "HairAttachment", "FaceFrontAttachment", "FaceCenterAttachment" }
local faces, whole, cache = {}, {}, {} -- name -> user id, side -> user id, user id -> { head, extras, name }
local plain = setmetatable({}, { __mode = "k" }) -- soldier -> { what was taken off, the old name }

local function onHead(acc)
	if KEEP[acc.AccessoryType] then return true end
	local h = acc:FindFirstChild("Handle")
	for _, n in ipairs(HEADS) do if h and h:FindFirstChild(n) then return true end end
	return false
end
local function user(q)
	q = tostring(q or "")
	if tonumber(q) then return math.floor(tonumber(q)) end
	for _, p in ipairs(Players:GetPlayers()) do if p.Name:lower() == q:lower() or p.DisplayName:lower() == q:lower() then return p.UserId end end
	local ok, id = pcall(function() return Players:GetUserIdFromNameAsync(q) end)
	return ok and tonumber(id) or nil
end
local function look(uid)
	if cache[uid] then return cache[uid] end
	local ok, m = pcall(function() return Players:CreateHumanoidModelFromUserIdAsync(uid) end)
	if not ok then ok, m = pcall(function() return Players:CreateHumanoidModelFromUserId(uid) end) end
	if not ok or typeof(m) ~= "Instance" then warn("[NpcFace] " .. tostring(m)) return nil end
	local okN, name = pcall(function() return Players:GetNameFromUserIdAsync(uid) end)
	local head = m:FindFirstChild("Head")
	if not head then m:Destroy() return nil end
	local e = { head = head, body = m, name = okN and name or tostring(uid), extras = {} }
	for _, a in ipairs(m:GetChildren()) do if a:IsA("Accessory") and onHead(a) then e.extras[#e.extras + 1] = a end end
	m.Name, m.Parent = "Face_" .. uid, nil
	cache[uid] = e
	return e
end
local function label(m, text)
	local h = m:FindFirstChild("Head")
	local t = h and h:FindFirstChild("SoldierTag")
	for _, l in ipairs(t and t:GetChildren() or {}) do if l:IsA("TextLabel") and l.Position.Y.Scale < 0.3 then l.Text = text:upper() end end
	m:SetAttribute("Callsign", text)
end
local function undress(m)
	local s = plain[m]
	if not s then return end
	plain[m] = nil
	local head = m:FindFirstChild("Head")
	local f = m:FindFirstChild("Face")
	if f then f:Destroy() end
	for _, x in ipairs(head and head:GetChildren() or {}) do if x:GetAttribute("FaceOf") then x:Destroy() end end
	if head and s.mesh then pcall(function() head:ApplyMesh(s.mesh) end) head.Size, head.Color, head.TextureID, head.Material = s.mesh.Size, s.mesh.Color, s.mesh.TextureID, s.mesh.Material end
	for _, x in ipairs(s.took) do x[1].Parent = x[2] end
	label(m, s.name)
end
local function wear(m, uid)
	local e = look(uid)
	local head = m and m.Parent and m:FindFirstChild("Head")
	if not e or not head then return false end
	undress(m)
	local s = { took = {}, name = m:GetAttribute("Callsign") or m.Name, mesh = head:IsA("MeshPart") and head:Clone() or nil }
	plain[m] = s
	local function off(x) s.took[#s.took + 1] = { x, x.Parent } x.Parent = nil end
	-- his own helmet, hair and face make room
	for _, x in ipairs(m:GetChildren()) do
		if x:IsA("Accessory") and onHead(x) then off(x)
		elseif x:IsA("BasePart") and x:GetAttribute("Uniform") then local w = x:FindFirstChildWhichIsA("JointInstance") if w and (w.Part0 == head or w.Part1 == head) then off(x) end end
	end
	for _, x in ipairs(head:GetChildren()) do if x:IsA("Decal") or x:IsA("SurfaceAppearance") or x:IsA("SpecialMesh") or x:IsA("FaceControls") then off(x) end end
	local src = e.head
	if head:IsA("MeshPart") and src:IsA("MeshPart") then
		pcall(function() head:ApplyMesh(src) end)
		head.TextureID = src.TextureID
		head.Size = src.Size
	end
	head.Color, head.Material = src.Color, src.Material
	for _, x in ipairs(src:GetChildren()) do if x:IsA("Decal") or x:IsA("SurfaceAppearance") or x:IsA("SpecialMesh") then local c = x:Clone() c:SetAttribute("FaceOf", uid) c.Parent = head end end
	local folder = Instance.new("Folder")
	folder.Name = "Face"
	folder.Parent = m
	for _, a in ipairs(e.extras) do
		local h = a:FindFirstChild("Handle")
		if h and not h:FindFirstChildWhichIsA("WrapLayer") then
			local at
			for _, x in ipairs(h:GetChildren()) do if x:IsA("Attachment") then local on = src:FindFirstChild(x.Name) if on and on:IsA("Attachment") then at = on.CFrame * x.CFrame:Inverse() break end end end
			if not at then local w = h:FindFirstChildWhichIsA("Weld") at = w and w.C1 * w.C0:Inverse() or CFrame.new(0, 0.4, 0) end
			local p = h:Clone()
			for _, x in ipairs(p:GetChildren()) do if x:IsA("JointInstance") or x:IsA("Attachment") or x:IsA("ValueBase") or x:IsA("LuaSourceContainer") then x:Destroy() end end
			p.Name, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Massless, p.CastShadow = a.Name, false, false, false, false, true, false
			p.CFrame = head.CFrame * at
			local w = Instance.new("Weld")
			w.Part0, w.Part1, w.C0, w.Parent = head, p, at, p
			p.Parent = folder
		elseif h then -- hair of real cloth
			local x = a:Clone()
			x:SetAttribute("FaceOf", uid)
			for _, d in ipairs(x:GetDescendants()) do if d:IsA("BasePart") then d.CanCollide, d.CanQuery, d.CanTouch, d.Massless, d.CastShadow = false, false, false, true, false end end
			local hum = m:FindFirstChildOfClass("Humanoid")
			pcall(function() hum:AddAccessory(x) end)
			x.Parent = m
		end
	end
	label(m, e.name)
	return true
end

_G.TLN_SoldierFace = function(m, side)
	local uid = faces[tostring(m:GetAttribute("Callsign") or ""):lower()] or whole[side or 0]
	if uid then task.spawn(function() local ok, err = pcall(wear, m, uid) if not ok then warn("[NpcFace] " .. tostring(err)) end end) end
end
local function soldiers()
	local t = {}
	for _, n in ipairs({ "Enemies", "Allies", "Neutrals" }) do
		local f = workspace:FindFirstChild(n)
		for _, m in ipairs(f and f:GetChildren() or {}) do
			local h = m:FindFirstChildOfClass("Humanoid")
			if m:GetAttribute("Army") and h and h.Health > 0 and m:FindFirstChild("HumanoidRootPart") then t[#t + 1] = m end
		end
	end
	return t
end
local ALL = { all = 1, everyone = 1, mine = 1, team = 1, squad = 1, enemies = 2, enemy = 2, them = 2 }
_G.TLN_SetSoldier = function(admin, who, name)
	who = tostring(who or "nearest"):lower()
	local reset = ({ off = true, none = true, reset = true, default = true })[tostring(name or ""):lower()] == true
	local uid = not reset and user(name) or nil
	if not reset and not uid then return false, "Nobody on Roblox is called \"" .. tostring(name) .. "\"." end
	if uid and not look(uid) then return false, "Roblox did not give out that avatar. Try again." end
	local list, me = soldiers(), admin and admin:GetAttribute("WarSide") or nil
	local n = 0
	local function put(m) if reset then undress(m) else wear(m, uid) end n += 1 end
	if ALL[who] then
		local mine = ALL[who] == 1
		if me then whole[mine and me or 3 - me] = uid end
		for _, m in ipairs(list) do local s = m:GetAttribute("Side") if not me or (s == me) == mine then put(m) end end
		if reset then table.clear(faces) end
		return true, reset and ("%d soldiers have their own faces again."):format(n) or ("%d soldiers look like %s now, and so do the ones who come after them."):format(n, cache[uid].name)
	end
	local root = admin and admin.Character and admin.Character:FindFirstChild("HumanoidRootPart")
	local best, bd
	for _, m in ipairs(list) do
		local own = plain[m] and plain[m].name or m:GetAttribute("Callsign") or m.Name
		if who == "nearest" or who == "near" or tostring(own):lower():find(who, 1, true) or tostring(m:GetAttribute("Callsign")):lower():find(who, 1, true) then
			local d = root and (m.HumanoidRootPart.Position - root.Position).Magnitude or 0
			if not bd or d < bd then best, bd = m, d end
		end
	end
	if not best then return false, "No soldier matching \"" .. who .. "\"." end
	local own = plain[best] and plain[best].name or best:GetAttribute("Callsign") or best.Name
	faces[tostring(own):lower()] = uid
	put(best)
	return true, reset and (own .. " has his own face again.") or ("%s looks like %s now."):format(own, cache[uid].name)
end
