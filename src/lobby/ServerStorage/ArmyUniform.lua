--!nocheck
-- ArmyUniform (ServerStorage, Dec 25 2026): puts the clothes of a soldier (or any other person in ServerStorage.AllyTemplates)
-- on a player. Your own head stays: face, hair, hats, masks (Alex, Dec 25). Bags, jackets and clothes make room.
-- The helmet of the army is only for a head with nothing on it. Every piece is cut to the size of your body.
--   local Uniform = require(ServerStorage.ArmyUniform)
--   Uniform.wear(character, "R15_Union_2")     -- takes the old one off first
--   Uniform.off(character)                     -- your own clothes come back
--   Uniform.army("Union", 2) -> "R15_Union_2"
-- Used by the WAR mode (WarService) and by the classes of the lobby. R15 only (an R6 body gets the shirt colour and the helmet).
local SS, Players = game:GetService("ServerStorage"), game:GetService("Players")
local U = {}
local LIMBS = { "UpperTorso", "LowerTorso", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot" }
local AT = Enum.AccessoryType
local KEEP = { [AT.Face] = true, [AT.Eyebrow] = true, [AT.Eyelash] = true, [AT.Hat] = true, [AT.Hair] = true }
local BODY = { [AT.Neck] = true, [AT.Shoulder] = true, [AT.Front] = true, [AT.Back] = true, [AT.Waist] = true }
local HEADS = { "HatAttachment", "HairAttachment", "FaceFrontAttachment", "FaceCenterAttachment" }
local stash = setmetatable({}, { __mode = "k" }) -- character -> what we took off, and how to put it back

-- look = a class of the WAR mode ("Recon") or 1, 2, 3
function U.army(army, look)
	local n = ("R15_%s_%s"):format(army, tostring(look or 1))
	return SS:FindFirstChild("AllyTemplates") and SS.AllyTemplates:FindFirstChild(n) and n or ("R15_%s_1"):format(army)
end
function U.template(name)
	local f = SS:FindFirstChild("AllyTemplates")
	return f and f:FindFirstChild(name or "")
end

local function quiet(p)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Massless, p.CastShadow = false, false, false, false, true, false
end
-- how much bigger or smaller a piece gets, for a piece that may stand turned on its body part
local function fit(size, rot, s)
	local function k(v)
		local d = rot:VectorToWorldSpace(v)
		return math.abs(d.X) * s.X + math.abs(d.Y) * s.Y + math.abs(d.Z) * s.Z
	end
	return Vector3.new(size.X * k(Vector3.xAxis), size.Y * k(Vector3.yAxis), size.Z * k(Vector3.zAxis))
end
local function resize(p, size)
	if p:IsA("MeshPart") then p.Size = size return end
	local m = p:FindFirstChildOfClass("SpecialMesh")
	if m then m.Scale = m.Scale * (size / p.Size) end
	p.Size = size
end
local function weldTo(body, p, c0, folder)
	p.CFrame = body.CFrame * c0
	local w = Instance.new("Weld")
	w.Name, w.Part0, w.Part1, w.C0 = "Uniform", body, p, c0
	w.Parent = p
	p.Parent = folder
end
local function layered(acc) local h = acc:FindFirstChild("Handle") return h ~= nil and h:FindFirstChildOfClass("WrapLayer") ~= nil end
-- the body part an accessory hangs on, and the attachment there
local function anchorOf(m, handle)
	for _, a in ipairs(handle:GetChildren()) do
		if a:IsA("Attachment") then
			for _, p in ipairs(m:GetChildren()) do
				local on = p:IsA("BasePart") and p:FindFirstChild(a.Name)
				if on and on:IsA("Attachment") then return p, on end
			end
		end
	end
	return nil
end

-- is this worn on the head? (old items have no type: their attachment says it)
local function onHead(acc)
	if KEEP[acc.AccessoryType] then return true end
	if BODY[acc.AccessoryType] then return false end
	local h = acc:FindFirstChild("Handle")
	for _, n in ipairs(HEADS) do if h and h:FindFirstChild(n) then return true end end
	return false
end
local function covered(char) -- a hat or hair of your own
	for _, x in ipairs(char:GetChildren()) do
		if x:IsA("Accessory") and onHead(x) and x.AccessoryType ~= AT.Eyebrow and x.AccessoryType ~= AT.Eyelash then
			local h = x:FindFirstChild("Handle")
			if x.AccessoryType ~= AT.Face or (h and h:FindFirstChild("HatAttachment")) then return true end
		end
	end
	return false
end

function U.off(char)
	local s = stash[char]
	stash[char] = nil
	local f = char:FindFirstChild("Uniform")
	if f then f:Destroy() end
	if not s then return end
	if s.conn then s.conn:Disconnect() end
	for _, c in ipairs(char:GetChildren()) do if c:GetAttribute("UniformCloth") then c:Destroy() end end
	for _, b in ipairs(s.body) do
		if b.p.Parent then
			b.p.Color, b.p.Material = b.color, b.material
			if b.p:IsA("MeshPart") then pcall(function() b.p.TextureID = b.tex end) end
			for _, x in ipairs(b.sa) do x.Parent = b.p end
		end
	end
	if s.colors then local bc = char:FindFirstChildOfClass("BodyColors") if bc then for k, v in pairs(s.colors) do bc[k] = v end end end
	local hum = char:FindFirstChildOfClass("Humanoid")
	for _, x in ipairs(s.took) do
		if x:IsA("Accessory") and hum then pcall(function() hum:AddAccessory(x) end) else x.Parent = char end
	end
	char:SetAttribute("Uniform", nil)
end

function U.wear(char, name)
	local tpl = U.template(name)
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not tpl or not hum then return false end
	U.off(char)
	local s = { took = {}, body = {}, colors = nil }
	stash[char] = s
	local function takeOff(x)
		if x:GetAttribute("UniformCloth") then return end
		if (x:IsA("Accessory") and not onHead(x)) or x:IsA("Shirt") or x:IsA("Pants") or x:IsA("ShirtGraphic") then
			table.insert(s.took, x)
			x.Parent = nil
		end
	end
	for _, x in ipairs(char:GetChildren()) do takeOff(x) end
	-- things that load late come off as well
	s.conn = char.ChildAdded:Connect(function(x) task.defer(function() if stash[char] == s and x.Parent == char then takeOff(x) end end) end)

	local folder = Instance.new("Folder")
	folder.Name = "Uniform"
	folder.Parent = char
	-- the body under the cloth has the colour of the cloth
	local tb, bc = tpl:FindFirstChildOfClass("BodyColors"), char:FindFirstChildOfClass("BodyColors")
	local own = {}
	for _, x in ipairs(tpl:GetChildren()) do if x:GetAttribute("Uniform") then own[x.Name:gsub("^U_", ""):gsub("_.*$", "")] = true end end
	local clad = next(own) ~= nil -- a soldier with our own cloth; everyone else wears classic clothes over bare skin
	if clad then
		if bc and tb then
			s.colors = {}
			for _, k in ipairs({ "TorsoColor3", "LeftArmColor3", "RightArmColor3", "LeftLegColor3", "RightLegColor3" }) do s.colors[k] = bc[k] bc[k] = tb[k] end
		end
		for _, n in ipairs(LIMBS) do
			local p, t = char:FindFirstChild(n), tpl:FindFirstChild(n)
			if p and t and p:IsA("BasePart") then
				local e = { p = p, color = p.Color, material = p.Material, tex = p:IsA("MeshPart") and p.TextureID or "", sa = {} }
				for _, x in ipairs(p:GetChildren()) do if x:IsA("SurfaceAppearance") then table.insert(e.sa, x) x.Parent = nil end end
				if p:IsA("MeshPart") then pcall(function() p.TextureID = "" end) end
				p.Color, p.Material = t.Color, t.Material
				table.insert(s.body, e)
			end
		end
	end
	for _, c in ipairs(tpl:GetChildren()) do
		if c:IsA("Shirt") or c:IsA("Pants") then
			local x = c:Clone()
			x:SetAttribute("UniformCloth", true)
			x.Parent = char
		end
	end
	-- the cloth: one piece per body part
	for _, src in ipairs(tpl:GetChildren()) do
		if src:IsA("BasePart") and src:GetAttribute("Uniform") then
			local w = src:FindFirstChild("Uniform")
			local tp = w and w:IsA("Weld") and w.Part0
			local body = tp and char:FindFirstChild(tp.Name)
			if body and body:IsA("BasePart") then
				local k = body.Size / tp.Size
				local p = src:Clone()
				for _, x in ipairs(p:GetChildren()) do if x:IsA("JointInstance") then x:Destroy() end end
				quiet(p)
				resize(p, fit(p.Size, w.C0.Rotation, k))
				weldTo(body, p, CFrame.new(w.C0.Position * k) * w.C0.Rotation, folder)
			end
		end
	end
	-- helmet (only on a bare head), vest, belt, bag
	local bare = not covered(char)
	for _, acc in ipairs(tpl:GetChildren()) do
		local h = acc:IsA("Accessory") and acc:FindFirstChild("Handle")
		if h and not layered(acc) then
			local tp, ta = anchorOf(tpl, h)
			local body = tp and char:FindFirstChild(tp.Name)
			local pa = body and body:FindFirstChild(ta.Name)
			if body and (bare or tp.Name ~= "Head") then
				local rel = tp.CFrame:ToObjectSpace(h.CFrame)
				local k = body.Size / tp.Size
				if tp.Name == "Head" then
					local a = math.clamp((k.X + k.Y + k.Z) / 3, 0.85, 1.3)
					k = Vector3.one * a
				else k = Vector3.new(math.clamp(k.X, 0.6, 1.5), math.clamp(k.Y, 0.6, 1.5), math.clamp(k.Z, 0.7, 1.5)) end
				local at = pa and (pa.Position + (rel.Position - ta.Position) * k) or rel.Position * k
				local p = h:Clone()
				for _, x in ipairs(p:GetChildren()) do if x:IsA("JointInstance") or x:IsA("Attachment") or x:IsA("ValueBase") then x:Destroy() end end
				p.Name = "U_" .. acc.AccessoryType.Name
				quiet(p)
				resize(p, fit(p.Size, rel.Rotation, k))
				weldTo(body, p, CFrame.new(at) * rel.Rotation, folder)
			end
		elseif h then -- a jacket or a pair of trousers with real cloth
			local x = acc:Clone()
			x:SetAttribute("UniformCloth", true)
			for _, d in ipairs(x:GetDescendants()) do if d:IsA("BasePart") then quiet(d) end end
			pcall(function() hum:AddAccessory(x) end)
		end
	end
	char:SetAttribute("Uniform", name)
	return true
end

-- wait for the player's own things to load, then dress
function U.dress(player, char, name)
	local t0 = os.clock()
	while player.Parent and char.Parent and not player:HasAppearanceLoaded() and os.clock() - t0 < 5 do task.wait(0.1) end
	if not char.Parent or player.Character ~= char then return false end
	local ok, res = pcall(U.wear, char, name)
	if not ok then warn("[ArmyUniform] " .. tostring(res)) end
	return ok and res
end
return U
