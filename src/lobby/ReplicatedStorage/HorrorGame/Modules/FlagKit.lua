--!nocheck
-- FlagKit (shared module, all three places: keep identical) - Jan 1 2027. Real cloth flags (HorrorGame.Flags: waving meshes, one per nation) and the pole.
--   FlagKit.pole("Union", CFrame on the ground, { height = 24, flag = 7 }) -> model     the flag flies to +X, its front looks to +Z
--   FlagKit.set(model, "Sakura" or nil)   FlagKit.raise(model, 0 .. 1)
-- Our own flags: no real one, no party sign. Pictures of them for menus: Emblems.FLAG.
local RS = game:GetService("ReplicatedStorage")
local F = {}
F.KEYS = { "Sakura", "Federation", "Jade", "Union", "Dragon", "Great" } -- the Noobians have no flag
local function store() return RS:WaitForChild("HorrorGame"):WaitForChild("Flags", 20) end
local POLE = 35 -- how high the pole of the kit is
function F.flag(key, height)
	local src = store() and store():FindFirstChild(key)
	if not src then return nil end
	local p = src:Clone()
	local k = height / src:GetAttribute("Tall")
	p.Size = src.Size * k
	p.Name = "Flag"
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	return p
end
local function at(model, k) -- where the cloth hangs
	local h, f = model:GetAttribute("Height"), model:FindFirstChild("Flag")
	if not f then return end
	local s = h / POLE
	local top = h - 1.1 * s - f.Size.Y / 2
	local low = f.Size.Y / 2 + 2.6 * s
	f.CFrame = model:GetAttribute("At") * CFrame.new(f.Size.X / 2 + 0.34 * s, low + (top - low) * k, 0) * CFrame.Angles(0, math.pi, 0) -- (the side with the stripe is sewn to the pole)
end
function F.pole(key, cf, o)
	o = o or {}
	local m = Instance.new("Model")
	m.Name = "FlagPole"
	local h = o.height or 24
	m:SetAttribute("Height", h)
	m:SetAttribute("Cloth", o.flag or h * 0.3)
	m:SetAttribute("At", cf)
	local kit = store() and store():FindFirstChild("Pole")
	if kit then
		local p = kit:Clone()
		p:ScaleTo(h / POLE)
		p:PivotTo(cf)
		for _, d in ipairs(p:GetChildren()) do d.Parent = m end
		p:Destroy()
	end
	m.WorldPivot = cf
	F.set(m, key)
	return m
end
function F.set(model, key)
	if model:GetAttribute("Key") == key and model:FindFirstChild("Flag") then return end
	local old = model:FindFirstChild("Flag")
	if old then old:Destroy() end
	model:SetAttribute("Key", key)
	local f = key and F.flag(key, model:GetAttribute("Cloth"))
	if f then f.Parent = model at(model, model:GetAttribute("Up") or 1) end
end
function F.raise(model, k)
	k = math.clamp(k, 0, 1)
	if math.abs((model:GetAttribute("Up") or 1) - k) < 0.004 then return end
	model:SetAttribute("Up", k)
	at(model, k)
end
return F
