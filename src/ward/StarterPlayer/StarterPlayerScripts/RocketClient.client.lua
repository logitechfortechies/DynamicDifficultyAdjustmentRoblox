--!nocheck
-- RocketClient (StarterPlayerScripts, Jan 1 2027): the gunner of a rocket truck (HIMARS, Grad). [RMB] shows him the ground from above, the middle of
-- the picture is where the rockets come down. The mouse moves it, the wheel goes higher and lower, [LMB] fires. The server turns the tubes
-- (MountedGunService "lob"); the driver has to stand still.
local RS = game:GetService("ReplicatedStorage")
local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
if not require(Modules:WaitForChild("PlaceConfig")).isMatch() then return end
local Players, RunService, UIS = game:GetService("Players"), game:GetService("RunService"), game:GetService("UserInputService")
local H = require(Modules:WaitForChild("HudLayout"))
local Data = require(Modules:WaitForChild("MountedGunData"))
local KeyCapUI = require(Modules:WaitForChild("KeyCapUI"))
local Keybinds = require(Modules:WaitForChild("Keybinds"))
local C, W = H.C, Enum.FontWeight
local remote = HG:WaitForChild("Remotes"):WaitForChild("MountedGun", 60)
if not remote then return end
local player = Players.LocalPlayer
local function new(cls, p) local x = Instance.new(cls) for k, v in pairs(p) do if k ~= "Parent" then x[k] = v end end x.Parent = p.Parent return x end

local sg = new("ScreenGui", { Name = "RocketView", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 10, Enabled = false, Parent = player:WaitForChild("PlayerGui") })
new("Frame", { BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.72, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), Parent = sg })
local area = new("Frame", { Name = "Area", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(120, 120), Parent = sg })
new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = area })
local ring = new("UIStroke", { Color = C.BONE, Thickness = 2, Transparency = 0.1, Parent = area })
for _, q in ipairs({ { -1, 0, 16, 2 }, { 1, 0, 16, 2 }, { 0, -1, 2, 16 }, { 0, 1, 2, 16 } }) do
	new("Frame", { BackgroundColor3 = C.BONE, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, q[1] * 15, 0.5, q[2] * 15), Size = UDim2.fromOffset(q[3], q[4]), Parent = sg })
end
local function text(y, size, col)
	local t = new("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, y), Size = UDim2.fromOffset(420, size + 6), Text = "", TextSize = size, TextColor3 = col, FontFace = H.oswald(W.Bold), Parent = sg })
	new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.4, Parent = t })
	return t
end
local stateT, distT = text(150, 24, C.BONE), text(180, 17, C.SOFT)
local keys = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -34), Size = UDim2.fromOffset(520, 26), Parent = sg })
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 18), SortOrder = Enum.SortOrder.LayoutOrder, Parent = keys })
for i, k in ipairs({ { "MouseButton1", "Fire" }, { "MouseButton2", "Back to the truck" } }) do KeyCapUI.hint(keys, k[1], k[2], 19).LayoutOrder = i end

local open, at, high, sent, sentAt = false, nil, 190, nil, 0
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude
local function gun() -- my rocket tubes, if I have any
	local g = _G.MOUNTED_GUN
	local mt = g and g.mt
	local d = mt and mt.data
	return d and d.kind == "lob" and g.model and g.model.Parent and g or nil, mt, d
end
local function close()
	if not open then return end
	open = false
	sg.Enabled = false
	RunService:UnbindFromRenderStep("RocketView")
	_G.CINE_CAM = nil
	workspace.CurrentCamera.FieldOfView = 70
end
local function hull(m) local ch = m:FindFirstChild("Chassis") return ch and ch.CFrame or m:GetPivot() end
local function view()
	local g, _, d = gun()
	if not g then close() return end
	local cam = workspace.CurrentCamera
	local mine = hull(g.model).Position
	local delta = (UIS.MouseBehavior == Enum.MouseBehavior.Default) and Vector2.zero or UIS:GetMouseDelta()
	local scale = high / 420
	-- the top of the picture is the way the truck looks
	local look = hull(g.model).LookVector
	local f = Vector3.new(look.X, 0, look.Z)
	f = f.Magnitude > 0.1 and f.Unit or -Vector3.zAxis
	local r = f:Cross(Vector3.yAxis)
	at += r * delta.X * scale - f * delta.Y * scale
	local off = Vector3.new(at.X - mine.X, 0, at.Z - mine.Z)
	if off.Magnitude > d.max + 60 then off = off.Unit * (d.max + 60) at = Vector3.new(mine.X + off.X, at.Y, mine.Z + off.Z) end
	rp.FilterDescendantsInstances = { g.model, player.Character, table.unpack(Data.edges()) }
	local hit = workspace:Raycast(Vector3.new(at.X, mine.Y + 260, at.Z), Vector3.new(0, -520, 0), rp)
	local ground = hit and hit.Position or Vector3.new(at.X, mine.Y - 3, at.Z)
	at = Vector3.new(at.X, mine.Y, at.Z)
	cam.CameraType = Enum.CameraType.Custom
	cam.CFrame = CFrame.lookAt(Vector3.new(at.X, mine.Y + high, at.Z) - f * high * 0.16, Vector3.new(at.X, mine.Y, at.Z), f)
	cam.FieldOfView = 62
	-- how wide they fall
	local dist = off.Magnitude
	local wide = d.near * (0.5 + dist / 800) + d.splash.r * 0.5
	local a, b = cam:WorldToViewportPoint(ground), cam:WorldToViewportPoint(ground + r * wide)
	local px = math.clamp((Vector2.new(a.X, a.Y) - Vector2.new(b.X, b.Y)).Magnitude * 2, 24, 1400)
	area.Size = UDim2.fromOffset(px, px)
	local now = os.clock()
	if now - sentAt > 0.12 and (not sent or (sent - ground).Magnitude > 1) then sent, sentAt = ground, now remote:FireServer(g.model, g.mt.name, "lob", ground) end
	local st = g.model:GetAttribute("Lob_" .. g.mt.name)
	local wait_ = (g.model:GetAttribute("Ready_" .. g.mt.name) or 0) - workspace:GetServerTimeNow()
	local good = st == "READY" and wait_ <= 0
	stateT.Text = st == "READY" and (wait_ > 0.05 and d.gap < wait_ and ("LOADING  %d"):format(math.ceil(wait_)) or "READY") or st or "TURNING"
	stateT.TextColor3 = good and C.AMBER or (st == "TURNING" or st == "READY") and C.SOFT or C.RED
	ring.Color = good and C.AMBER or (st == "TOO CLOSE" or st == "TOO FAR" or st == "STAND STILL") and C.RED or C.BONE
	distT.Text = ("%d m"):format(math.floor(dist * 0.28 + 0.5))
end
local function start()
	local g = gun()
	if open or not g then return end
	open = true
	local cf = hull(g.model)
	local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	at = at and (at - cf.Position).Magnitude < 1100 and at or cf.Position + (look.Magnitude > 0.1 and look.Unit or -Vector3.zAxis) * 260
	sent = nil
	sg.Enabled = true
	_G.CINE_CAM = "rockets"
	RunService:BindToRenderStep("RocketView", Enum.RenderPriority.Camera.Value + 7, view)
end
UIS.InputBegan:Connect(function(i)
	if i.UserInputType ~= Enum.UserInputType.MouseButton2 or _G.INVENTORY_OPEN or _G.MENU_OPEN or _G.OVERLAY_OPEN or _G.CURSOR_UNLOCKED then return end
	if open then close() else start() end
end)
UIS.InputChanged:Connect(function(i) if open and i.UserInputType == Enum.UserInputType.MouseWheel then high = math.clamp(high - i.Position.Z * 22, 110, 300) end end)
local had = nil
RunService.Heartbeat:Connect(function()
	local g = gun()
	if g and not had then had = g.model elseif not g and had then -- he got out: the tubes go to rest (the server does that by itself)
		had, at = nil, nil
		close()
	end
end)
player.CharacterRemoving:Connect(close)
