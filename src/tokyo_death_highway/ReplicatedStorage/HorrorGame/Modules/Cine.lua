--!nocheck
-- Cine (ReplicatedStorage.HorrorGame.Modules, client) - Dec 24 2026
-- One owner for the camera. Everything that takes the view away from you, or pulls the zoom, goes through here.
--   Cine.take(name, { keep = {gui, ...}, body = true })   a scene has the camera: the game camera (RECameraController) stops, the
--                                                        HUD, the spell bar and your own body (unless body = true) are out of the shot
--   Cine.release(name)                                   the last scene to let go gives everything back
--   _G.CINE_CAM                                          the name of the scene, or nil
--   Cine.pull(key, degrees, tin, hold, tout)             a short push of the zoom (+ wider, - tighter): always from and back to the
--                                                        same place, however many run at once
--   Cine.zoom(key, factor or nil)                        a held zoom (mounted gun, gunship)
--   Cine.rest() / Cine.fov()                             the field of view set in Settings / with all pushes on it
local Players, RunService = game:GetService("Players"), game:GetService("RunService")
local player = Players.LocalPlayer
local Cine = {}

---------------------------------------------------------------------------- zoom
local pulls, zooms = {}, {}
function Cine.rest() return (type(_G.CAM_CFG) == "table" and tonumber(_G.CAM_CFG.FOV)) or 70 end
function Cine.pull(key, degrees, tin, hold, tout)
	pulls[key] = { d = degrees, t0 = os.clock(), a = math.max(0.02, tin or 0.12), h = hold or 0, z = math.max(0.02, tout or 0.3) }
end
function Cine.zoom(key, factor)
	local z = zooms[key]
	if factor then
		if z then z.to = factor else zooms[key] = { to = factor, v = 1 } end
	elseif z then z.to = 1 end
end
local lastAt = os.clock()
function Cine.fov()
	local now = os.clock()
	local dt = math.min(0.1, now - lastAt)
	lastAt = now
	local f = Cine.rest()
	for k, p in pairs(pulls) do
		local t = now - p.t0
		local w
		if t < p.a then local x = t / p.a w = 1 - (1 - x) * (1 - x)
		elseif t < p.a + p.h then w = 1
		elseif t < p.a + p.h + p.z then local x = (t - p.a - p.h) / p.z w = 1 - x * x * (3 - 2 * x)
		else pulls[k] = nil w = 0 end
		f += p.d * w
	end
	for k, z in pairs(zooms) do
		z.v += (z.to - z.v) * (1 - math.exp(-dt * 16))
		if z.to == 1 and math.abs(z.v - 1) < 0.004 then zooms[k] = nil else f /= math.max(1, z.v) end
	end
	return math.clamp(f, 8, 110)
end

---------------------------------------------------------------------------- scenes
local owners, count = {}, 0
local hidden, watchers = {}, {}
local stepper
local ABOVE = 180 -- loading screens, menus and the like stay
local function hide(g)
	if not g:IsA("ScreenGui") or g.DisplayOrder >= ABOVE or g.Name == "LoadingScreen" then return end
	for _, o in pairs(owners) do for _, k in ipairs(o.keep or {}) do if k == g then return end end end
	if hidden[g] ~= nil then return end
	hidden[g] = g.Enabled
	g.Enabled = false
	-- some of the HUD switches itself on again every frame: remember that it wanted to, and keep it off
	watchers[#watchers + 1] = g:GetPropertyChangedSignal("Enabled"):Connect(function()
		if g.Enabled and count > 0 and hidden[g] ~= nil then hidden[g] = true g.Enabled = false end
	end)
end
local function ghost(a)
	for _, d in ipairs(player.Character and player.Character:GetDescendants() or {}) do
		if d:IsA("BasePart") then d.LocalTransparencyModifier = a end
	end
end
local function showBody() for _, o in pairs(owners) do if o.body then return true end end return false end

function Cine.take(name, o)
	local first = count == 0
	if not owners[name] then count += 1 end
	owners[name] = o or {}
	_G.CINE_CAM = name
	pcall(function() if _G.CancelWeaponActions then _G.CancelWeaponActions() end end)
	_G.IS_ADS, _G.IS_AIMING = false, false
	workspace.CurrentCamera.CameraType = Enum.CameraType.Scriptable
	for _, g in ipairs(owners[name].keep or {}) do if hidden[g] ~= nil then hidden[g] = nil g.Enabled = true end end
	if not first then return end
	table.clear(pulls)
	table.clear(zooms)
	local pg = player:WaitForChild("PlayerGui")
	for _, g in ipairs(pg:GetChildren()) do hide(g) end
	watchers[#watchers + 1] = pg.ChildAdded:Connect(function(g) if count > 0 then hide(g) end end)
	local off = false
	stepper = RunService.PreRender:Connect(function()
		local want = not showBody()
		if want then ghost(1) elseif off then ghost(0) end
		off = want
	end)
end
function Cine.release(name)
	if not owners[name] then return end
	owners[name] = nil
	count -= 1
	if count > 0 then _G.CINE_CAM = next(owners) return end
	_G.CINE_CAM = nil
	if stepper then stepper:Disconnect() stepper = nil end
	for _, c in ipairs(watchers) do c:Disconnect() end
	table.clear(watchers)
	for g, was in pairs(hidden) do if g.Parent and was then g.Enabled = true end end
	table.clear(hidden)
	ghost(0)
	local cam = workspace.CurrentCamera
	cam.FieldOfView = Cine.rest()
	local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	-- alive: the game camera takes it from here; dead: Roblox's own
	cam.CameraType = h and h.Health > 0 and Enum.CameraType.Scriptable or Enum.CameraType.Custom
	if h then cam.CameraSubject = h end
	if type(_G.ApplyMouseMode) == "function" then pcall(_G.ApplyMouseMode) end
end
function Cine.active() return count > 0 end
return Cine
