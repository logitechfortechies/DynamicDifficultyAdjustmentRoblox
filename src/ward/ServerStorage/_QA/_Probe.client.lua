-- _Probe (Studio QA only): read client state / drive the controllers.
-- _TestKit's probe() copies this into PlayerGui; invoke
-- PlayerGui._Probe._ClientCmd:Invoke(name, ...) from the client.
if not game:GetService("RunService"):IsStudio() then return end
local Players = game:GetService("Players")
local lp = Players.LocalPlayer
local cmd = Instance.new("BindableFunction")
cmd.Name = "_ClientCmd"
cmd.Parent = script
local H = {}
function H.state()
	local inv = _G.INVENTORY or {}
	local slot = _G.EQUIPPED_WEAPON_SLOT
	local it = slot and inv[slot]
	local cam = workspace.CurrentCamera
	return string.format("slot=%s item=%s ammo=%s mag=%s reloading=%s aiming=%s ads=%s spread=%.2f zoom=%s scope=%s fov=%.1f adsA=%.2f melee=%s kicking=%s pitch=%.1f",
		tostring(slot), tostring(it and it.id), tostring(it and it.currentAmmo), tostring(it and it.magazineSize), tostring(_G.IS_RELOADING), tostring(_G.IS_AIMING), tostring(_G.IS_ADS),
		tonumber(_G.WEAPON_SPREAD_DEG) or -1, tostring(_G.ADS_ZOOM), tostring(_G.WEAPON_SCOPE), cam.FieldOfView, tonumber(_G.ADS_ALPHA) or -1, tostring(_G.IS_MELEE), tostring(_G.IS_KICKING),
		math.deg(math.asin(cam.CFrame.LookVector.Y)))
end
function H.hotkeys()
	local inv = _G.INVENTORY or {}
	local hk = {}
	for k, v in pairs(_G.WEAPON_HOTKEYS or {}) do table.insert(hk, k .. "->" .. tostring(v) .. ":" .. tostring(inv[v] and inv[v].id)) end
	table.sort(hk)
	return table.concat(hk, " ")
end
function H.inv()
	local out = {}
	for i, it in pairs(_G.INVENTORY or {}) do
		if type(it) == "table" then table.insert(out, i .. ":" .. tostring(it.id) .. "x" .. tostring(it.quantity) .. (it.currentAmmo and ("[" .. it.currentAmmo .. "]") or "")) end
	end
	table.sort(out)
	return table.concat(out, " ")
end
function H.unequip() if _G.UnequipWeapon then _G.UnequipWeapon() end return "unequipped" end
-- where the crosshair ray lands
function H.aim()
	local cam = workspace.CurrentCamera
	local ray = cam:ViewportPointToRay(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { lp.Character }
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 300, params)
	return hit and (hit.Instance:GetFullName() .. string.format(" @%.1f", (hit.Position - ray.Origin).Magnitude)) or "nil"
end
-- camera look (flat) so the server can place a target on the crosshair
function H.look()
	local lv = workspace.CurrentCamera.CFrame.LookVector
	return Vector3.new(lv.X, 0, lv.Z).Unit
end
function H.tracks()
	local char = lp.Character
	local animator = char and char:FindFirstChild("Humanoid") and char.Humanoid:FindFirstChildOfClass("Animator")
	local ids = require(game:GetService("ReplicatedStorage").HorrorGame.Modules.AnimIds)
	local byId = {}
	for k, e in pairs(ids) do byId[type(e) == "table" and e.id or e] = k end
	local out = {}
	for _, t in ipairs(animator and animator:GetPlayingAnimationTracks() or {}) do
		local id = t.Animation.AnimationId
		table.insert(out, byId[id] or id)
	end
	return table.concat(out, ", ")
end
-- equip an inventory slot through WeaponController and report what is in the hand
local function grip()
	local char = lp.Character
	for _, d in ipairs(char and char:GetDescendants() or {}) do
		if d:IsA("Motor6D") and d.Name == "WeaponGrip" then return d end
	end
end
function H.equip(slot)
	if _G.EquipWeaponSlot then _G.EquipWeaponSlot(tonumber(slot)) end
	task.wait(0.6)
	local m = grip()
	if not m then return "no weapon in hand" end
	local model = m.Part1.Parent
	local _, size = model:GetBoundingBox()
	return string.format("%s size=(%.2f,%.2f,%.2f) C0=%s", model.Name, size.X, size.Y, size.Z, tostring(m.C0))
end
-- fire the gun-feel hook n times (WeaponJuice) and report what moved
function H.juice(n)
	local m = grip()
	if not m then return "no weapon" end
	if not _G.OnWeaponShot then return "no OnWeaponShot hook" end
	local maxBack, brass = 0, 0
	local conn = workspace.ChildAdded:Connect(function(c) if c.Name == "Brass" then brass += 1 end end)
	for i = 1, tonumber(n) or 3 do
		_G.OnWeaponShot()
		for f = 1, 4 do task.wait(); maxBack = math.max(maxBack, (m.C1.Position).Magnitude) end
		task.wait(0.1)
	end
	conn:Disconnect()
	local welds = {}
	for _, w in ipairs(m.Part1:GetChildren()) do if w:IsA("Weld") then table.insert(welds, w.Name) end end
	task.wait(0.6)
	return string.format("maxKick=%.3f settled=%.4f brass=%d welds=%s", maxBack, m.C1.Position.Magnitude, brass, table.concat(welds, ","))
end
function H.g(...)
	local o = {}
	for _, k in ipairs({ ... }) do
		local v = _G
		for w in tostring(k):gmatch("[^%.]+") do v = type(v) == "table" and v[w] or nil end
		o[#o + 1] = k .. "=" .. (type(v) == "number" and string.format("%.3f", v) or tostring(v))
	end
	return table.concat(o, " ")
end
function H.call(k, ...) local r = _G[k](...) return tostring(r) end
-- how a value moves: read every frame for some seconds
function H.watch(k, secs)
	local o, t0, last = {}, os.clock(), nil
	while os.clock() - t0 < secs do
		local v = tostring(H.g(k))
		if v ~= last then o[#o + 1] = string.format("%.3f:%s", os.clock() - t0, v:match("=(.*)")) last = v end
		game:GetService("RunService").RenderStepped:Wait()
	end
	return table.concat(o, " ")
end
cmd.OnInvoke = function(name, ...)
	local h = H[name]
	if not h then return "unknown" end
	local ok, r = pcall(h, ...)
	return ok and r or ("ERR " .. tostring(r))
end
