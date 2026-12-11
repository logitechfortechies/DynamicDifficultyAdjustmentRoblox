-- SpellClient: input, spell HUD and effects for the onmyodo magic prototype (Nov 17 2026).
local Keybinds = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Keybinds")) -- Settings > CONTROLS
-- Keys and numbers live in SpellData. Press a slot key to cast at the crosshair; hold it while
-- the spell cools down to burn Kegare and halve the wait. Hold middle mouse (or Y) to call the
-- ultimate (costs Kegare). Casting lowers the gun for a moment (both-hands rule) and plays the
-- throw. The server (SpellService) decides everything; this script only asks and draws.

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local player = Players.LocalPlayer

local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local PlaceConfig = require(Modules:WaitForChild("PlaceConfig"))
-- in the Sanctuary, spells only work inside the sparring ring (InRing) and cost no Kegare
local IN_LOBBY = PlaceConfig.isLobby()
if not PlaceConfig.isMatch() and not IN_LOBBY then return end
local S = require(Modules:WaitForChild("SpellData"))
local AnimIds = require(Modules:WaitForChild("AnimIds"))
local Remotes = HG:WaitForChild("Remotes")
local castRemote = Remotes:WaitForChild("SpellCast", 30)
local fxRemote = Remotes:WaitForChild("SpellFx", 30)
if not castRemote or not fxRemote then return end
local Assets = HG:WaitForChild("SpellAssets")
local IS_STUDIO = RunService:IsStudio()

local OSWALD = "rbxasset://fonts/families/Oswald.json"
local BONE, DIM, AMBER, RED = Color3.fromRGB(232, 224, 210), Color3.fromRGB(116, 118, 122), Color3.fromRGB(255, 196, 70), Color3.fromRGB(226, 64, 52) -- MenuKit.C
local function srvNow() return workspace:GetServerTimeNow() end

local localFx = Instance.new("Folder")
localFx.Name = "SpellFxLocal"
localFx.Parent = workspace

---------------------------------------------------------------------------- HUD
-- Built from MenuKit (the RE UI kit: FieldMenu, WardFiles, ItemInspect) so it is the same
-- look: square PANEL panels with a LINE stroke, parry-style keycaps, Oswald labels, Gotham hints.
local K = require(Modules:WaitForChild("MenuKit"))
local C = K.C
local KEYCAP_BG, KEYCAP_LINE, KEYCAP_TEXT = Color3.fromRGB(18, 18, 18), Color3.fromRGB(160, 160, 160), Color3.fromRGB(220, 220, 220)

local gui = Instance.new("ScreenGui")
gui.Name = "SpellHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 3
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")

local row = K.frame(gui, { Name = "Spells", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -24),
	Size = UDim2.fromOffset(10, 108), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1 })
K.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Bottom,
	Padding = UDim.new(0, 16), SortOrder = Enum.SortOrder.LayoutOrder, Parent = row })
local uiScale = K.new("UIScale", { Parent = row })

local function keycap(parent, key)
	local w = math.max(22, 10 + 8 * #key)
	local f = K.frame(parent, { Size = UDim2.fromOffset(w, 22), Position = UDim2.fromOffset(-5, -9), BackgroundColor3 = KEYCAP_BG,
		BackgroundTransparency = 0.45, ZIndex = 8 })
	K.stroke(f, KEYCAP_LINE, 0, 1)
	K.text(f, key, { font = K.gotham(Enum.FontWeight.Medium), size = 13, color = KEYCAP_TEXT, x = Enum.TextXAlignment.Center,
		sz = UDim2.fromScale(1, 1), z = 9 })
	return f
end

local function panel(parent, w, accent)
	local card = K.frame(parent, { Size = UDim2.fromOffset(w, w), BackgroundColor3 = C.PANEL, BackgroundTransparency = 0.25, ClipsDescendants = true })
	local stroke = K.stroke(card, C.LINE, 0.55, 1)
	if accent then
		K.frame(card, { Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = accent, BackgroundTransparency = 0.15, ZIndex = 7 })
	end
	return card, stroke
end

-- Kegare held
local kegHolder = K.frame(row, { Size = UDim2.fromOffset(58, 92), BackgroundTransparency = 1, LayoutOrder = 0 })
local kegBox = panel(kegHolder, 58, Color3.fromRGB(150, 110, 200))
K.text(kegBox, "穢", { font = K.oswald(Enum.FontWeight.Bold), size = 24, color = C.SOFT, x = Enum.TextXAlignment.Center,
	sz = UDim2.new(1, 0, 0, 30), pos = UDim2.fromOffset(0, 4) })
local kegCount = K.text(kegBox, "0", { font = K.oswald(Enum.FontWeight.Bold), size = 18, color = C.AMBER, x = Enum.TextXAlignment.Center,
	sz = UDim2.new(1, 0, 0, 20), pos = UDim2.fromOffset(0, 33) })
K.text(kegHolder, "KEGARE", { font = K.oswald(Enum.FontWeight.Medium), size = 13, color = C.BONE, x = Enum.TextXAlignment.Center,
	sz = UDim2.new(1, 20, 0, 15), pos = UDim2.fromOffset(-10, 61) })

local cards = {}
local cardHolders = {}
local function makeCard(order, id, keyLabel, big)
	local sp = S.SPELLS[id]
	local w = big and 70 or 58
	local holder = K.frame(row, { Size = UDim2.fromOffset(w, w + 38), BackgroundTransparency = 1, LayoutOrder = order })
	table.insert(cardHolders, holder)
	local card, stroke = panel(holder, w, sp.color)
	local glyph = K.text(card, sp.glyph, { font = K.oswald(Enum.FontWeight.Bold), size = big and 36 or 30, color = C.BONE,
		x = Enum.TextXAlignment.Center, sz = UDim2.fromScale(1, 1), z = 2 })
	local shade = K.frame(card, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0),
		BackgroundColor3 = C.INK, BackgroundTransparency = 0.3, ZIndex = 3 })
	local cd = K.text(card, "", { font = K.oswald(Enum.FontWeight.Bold), size = big and 22 or 19, color = C.BONE,
		x = Enum.TextXAlignment.Center, sz = UDim2.fromScale(1, 1), z = 4 })
	local hold = K.frame(card, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(0, 0, 0, 3),
		BackgroundColor3 = C.AMBER, ZIndex = 6 })
	keycap(holder, keyLabel)
	K.text(holder, sp.name, { font = K.oswald(Enum.FontWeight.Medium), size = 13, color = C.BONE, x = Enum.TextXAlignment.Center,
		sz = UDim2.new(1, 24, 0, 15), pos = UDim2.new(0, -12, 0, w + 3) })
	local sub = K.text(holder, "", { font = K.gotham(), size = big and 10 or 11, color = C.DIM, x = Enum.TextXAlignment.Center,
		sz = UDim2.new(1, 24, 0, 14), pos = UDim2.new(0, -12, 0, w + 19) })
	cards[id] = { id = id, sp = sp, card = card, stroke = stroke, glyph = glyph, shade = shade, cd = cd, hold = hold, sub = sub, big = big }
end
-- the cards follow the loadout chosen at the shrine (SpellLoadout attribute)
local function buildCards()
	for _, h in ipairs(cardHolders) do h:Destroy() end
	table.clear(cardHolders)
	table.clear(cards)
	for i, id in ipairs(S.loadout(player)) do makeCard(i, id, Keybinds.label("Spell" .. i), false) end
	makeCard(10, S.ULTIMATE, S.ULT_LABEL, true)
end
buildCards()
player:GetAttributeChangedSignal("SpellLoadout"):Connect(buildCards)
Keybinds.Changed:Connect(buildCards)

-- toast above the row (denied / haste)
local toast = K.text(gui, "", { font = K.gotham(Enum.FontWeight.Medium), size = 15, color = C.BONE, x = Enum.TextXAlignment.Center,
	sz = UDim2.fromOffset(560, 22), pos = UDim2.new(0.5, 0, 1, -122), anchor = Vector2.new(0.5, 1) })
toast.TextStrokeTransparency = 0.6
toast.Visible = false
local toastTok = 0
local function showToast(text, color)
	toastTok += 1
	local tok = toastTok
	toast.Text = text
	toast.TextColor3 = color or C.BONE
	toast.Visible = true
	task.delay(2.2, function() if toastTok == tok then toast.Visible = false end end)
end

-- combo banner (Far Far West's  A x B -> NAME, in the kit's clothes)
local banner = K.frame(gui, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 118), Size = UDim2.fromOffset(10, 72),
	AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = C.PANEL, BackgroundTransparency = 0.2, Visible = false })
K.stroke(banner, C.LINE, 0.55, 1)
K.new("UIPadding", { PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 18), Parent = banner })
K.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center,
	Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder, Parent = banner })
local bannerScale = K.new("UIScale", { Parent = banner })
local bannerTok = 0
local function icon(order, id)
	local sp = S.SPELLS[id] or (id == "GUN" and S.GUN) or { name = tostring(id), glyph = "?", color = C.LINE }
	local holder = K.frame(banner, { Size = UDim2.fromOffset(44, 60), BackgroundTransparency = 1, LayoutOrder = order })
	local box = panel(holder, 44, sp.color)
	box.Position = UDim2.fromOffset(0, 2)
	K.text(box, sp.glyph, { font = K.oswald(Enum.FontWeight.Bold), size = 24, color = C.BONE, x = Enum.TextXAlignment.Center, sz = UDim2.fromScale(1, 1) })
	K.text(holder, sp.name, { font = K.gotham(), size = 10, color = C.DIM, x = Enum.TextXAlignment.Center,
		sz = UDim2.new(1, 30, 0, 12), pos = UDim2.new(0, -15, 0, 47) })
end
local function showCombo(data)
	bannerTok += 1
	local tok = bannerTok
	for _, c in ipairs(banner:GetChildren()) do if c:IsA("GuiObject") then c:Destroy() end end
	icon(1, data.a)
	K.text(banner, "+", { font = K.oswald(Enum.FontWeight.Bold), size = 26, color = C.RED, x = Enum.TextXAlignment.Center, sz = UDim2.fromOffset(16, 44) }).LayoutOrder = 2
	icon(3, data.b)
	K.text(banner, "→", { font = K.oswald(Enum.FontWeight.Bold), size = 22, color = C.AMBER, x = Enum.TextXAlignment.Center, sz = UDim2.fromOffset(18, 44) }).LayoutOrder = 4
	local nm = K.text(banner, data.name, { font = K.oswald(Enum.FontWeight.Bold), size = 32, color = C.AMBER, sz = UDim2.fromOffset(10, 44) })
	nm.AutomaticSize = Enum.AutomaticSize.X
	nm.LayoutOrder = 5
	if data.caster == player and data.key and S.seen and not S.seen(player, data.key) then
		local tag = K.frame(banner, { Size = UDim2.fromOffset(46, 22), BackgroundColor3 = C.INK, BackgroundTransparency = 0.2, LayoutOrder = 6 })
		K.stroke(tag, C.AMBER, 0, 1)
		K.text(tag, "NEW", { font = K.oswald(Enum.FontWeight.Bold), size = 14, color = C.AMBER, x = Enum.TextXAlignment.Center, sz = UDim2.fromScale(1, 1) })
	end
	banner.Visible = true
	bannerScale.Scale = 1.2
	K.tween(bannerScale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
	task.delay(2.4, function() if bannerTok == tok then banner.Visible = false end end)
end

---------------------------------------------------------------------------- input
local function menusOpen()
	return _G.MENU_OPEN == true or _G.INVENTORY_OPEN == true or _G.OVERLAY_OPEN == true
		or (_G.IsInventoryOpen and _G.IsInventoryOpen()) or (_G.IsInspecting and _G.IsInspecting()) or (_G.IsFileReaderOpen and _G.IsFileReaderOpen())
end
local function charOk()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return nil end
	if char:GetAttribute("Downed") == true or char:GetAttribute("IsGrabbed") == true or player:GetAttribute("IsGrabbed") == true then return nil end
	if IN_LOBBY then
		if player:GetAttribute("InRing") ~= true then return nil end
	elseif player:GetAttribute("InGame") ~= true and not IS_STUDIO then
		return nil
	end
	return char, hum
end
local aimParams = RaycastParams.new()
aimParams.FilterType = Enum.RaycastFilterType.Exclude
local function aimPoint()
	local cam = workspace.CurrentCamera
	local vp = cam.ViewportSize
	local ray = cam:ViewportPointToRay(vp.X / 2, vp.Y / 2)
	local skip = { localFx }
	if player.Character then table.insert(skip, player.Character) end
	for _, n in ipairs({ "SpellFx", "Allies" }) do local f = workspace:FindFirstChild(n) if f then table.insert(skip, f) end end
	aimParams.FilterDescendantsInstances = skip
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 500, aimParams)
	return hit and hit.Position or (ray.Origin + ray.Direction * 500)
end

local throwTrack, throwChar
local function playCastPose(hideFor)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	if throwChar ~= char then
		throwChar, throwTrack = char, nil
		local e = AnimIds["Player/Throw"]
		local id = e and (type(e) == "table" and e.id or e)
		local animator = hum:FindFirstChildOfClass("Animator")
		if id and animator then
			local a = Instance.new("Animation")
			a.AnimationId = id
			local ok, tr = pcall(function() return animator:LoadAnimation(a) end)
			if ok then throwTrack = tr throwTrack.Priority = Enum.AnimationPriority.Action2 end
		end
	end
	if _G.CancelWeaponActions then pcall(_G.CancelWeaponActions) end
	if _G.HideEquippedWeapon then pcall(_G.HideEquippedWeapon) end
	if throwTrack then throwTrack:Play(0.05) end
	task.delay(hideFor or 0.55, function()
		if _G.ShowEquippedWeapon and player:GetAttribute("SpellChannel") == nil then pcall(_G.ShowEquippedWeapon) end
	end)
end

local function readyIn(id)
	local t = player:GetAttribute("SpellReady_" .. id)
	return t and math.max(0, t - srvNow()) or 0
end
local function kegare() return player:GetAttribute("Kegare") or 0 end

local held = {} -- id -> { t0, hasted }
local ultHold
local function tryCast(id)
	if not charOk() or menusOpen() then return end
	if player:GetAttribute("SpellChannel") then return end
	local sp = S.SPELLS[id]
	local lv = S.level(player, id)
	if lv <= 0 then
		showToast(("%s is sealed  ·  unseal it at the Purify Shrine"):format(sp.name), DIM)
		return true
	end
	if readyIn(id) > 0.15 then return false end
	local st = S.stats(id, lv)
	if st.kegare and not IN_LOBBY and kegare() < math.floor(st.kegare + 0.5) then
		showToast(("%s needs %d Kegare  ·  you have %d"):format(sp.name, math.floor(st.kegare + 0.5), kegare()), RED)
		return true
	end
	castRemote:FireServer("cast", id, aimPoint())
	playCastPose(sp.ultimate and (st.charge + st.duration) or 0.55)
	return true
end

UIS.InputBegan:Connect(function(input, gp)
	if gp then return end
	for i = 1, 3 do
		if Keybinds.is(input, "Spell" .. i) then
			local id = S.loadout(player)[i]
			if tryCast(id) == false then
				held[id] = { t0 = os.clock(), hasted = false } -- cooling down: hold to burn Kegare
			end
			return
		end
	end
	if input.UserInputType == S.ULT_INPUT or Keybinds.is(input, "Ultimate") then
		if readyIn(S.ULTIMATE) > 0.15 then
			showToast(("%s recovers in %ds"):format(S.SPELLS[S.ULTIMATE].name, math.ceil(readyIn(S.ULTIMATE))), DIM)
			return
		end
		ultHold = os.clock()
	end
end)
UIS.InputEnded:Connect(function(input)
	for i = 1, 3 do
		if Keybinds.is(input, "Spell" .. i) then held[S.loadout(player)[i]] = nil end
	end
	if input.UserInputType == S.ULT_INPUT or Keybinds.is(input, "Ultimate") then ultHold = nil end
end)

if IN_LOBBY then
	local told = false
	player:GetAttributeChangedSignal("InRing"):Connect(function()
		if player:GetAttribute("InRing") == true and not told then
			told = true
			task.delay(0.6, function() showToast("SPELLS UNLOCKED IN THE RING  \u{00B7}  practice is free", AMBER) end)
		end
	end)
end

---------------------------------------------------------------------------- HUD tick
local ULT_CONFIRM = 0.35 -- hold this long so a stray click never spends Kegare
-- (Nov 28 2026) the cards refresh 30 times a second, not every frame, and a spell's numbers are
-- worked out once per level instead of cloning its table for every card every frame
local HUD_STEP = 1 / 30
local hudAcc = 0
local statCache = {}
local function cachedStats(id, lv)
	local key = id .. ":" .. lv
	local st = statCache[key]
	if not st then st = S.stats(id, lv); statCache[key] = st end
	return st
end
RunService.RenderStepped:Connect(function(dt)
	hudAcc += dt
	if hudAcc < HUD_STEP then return end
	hudAcc = 0
	local char = charOk()
	gui.Enabled = char ~= nil and not menusOpen()
	if not gui.Enabled then return end
	local vp = workspace.CurrentCamera.ViewportSize
	uiScale.Scale = math.clamp(vp.Y / 1000, 0.75, 1.25)
	local k = kegare()
	kegCount.Text = tostring(k)
	for id, c in pairs(cards) do
		local sp = c.sp
		local lv = S.level(player, id)
		local st = cachedStats(id, math.max(1, lv))
		local left = lv > 0 and readyIn(id) or 0
		local frac = lv > 0 and math.clamp(left / st.cooldown, 0, 1) or 1
		c.shade.Size = UDim2.fromScale(1, frac)
		c.cd.Text = left > 0.05 and (left >= 10 and tostring(math.ceil(left)) or string.format("%.1f", left)) or ""
		local cooling = left > 0.05
		c.glyph.TextColor3 = cooling and C.DIM or C.BONE
		c.stroke.Color = cooling and C.LINE or C.BONE
		c.stroke.Transparency = cooling and 0.6 or 0.25
		if lv <= 0 then
			c.glyph.TextColor3 = C.FAINT
			c.stroke.Color = C.LINE
			c.stroke.Transparency = 0.75
			c.cd.Text = ""
			c.sub.Text = "SEALED"
			c.sub.TextColor3 = C.DIM
			c.hold.Size = UDim2.new(0, 0, 0, 3)
		elseif sp.ultimate then
			local cost = math.floor(st.kegare + 0.5)
			local enough = k >= cost
			c.sub.Text = ("%d KEGARE  ·  LV %d"):format(cost, lv)
			c.sub.TextColor3 = enough and C.AMBER or C.RED
			if not enough then c.glyph.TextColor3 = C.DIM c.stroke.Color = C.LINE c.stroke.Transparency = 0.6 end
			local hold = ultHold and math.clamp((os.clock() - ultHold) / ULT_CONFIRM, 0, 1) or 0
			c.hold.Size = UDim2.new(hold, 0, 0, 4)
			if ultHold and hold >= 1 then
				ultHold = nil
				tryCast(id)
			end
		else
			c.sub.Text = left > 0.05 and ("HOLD  -%d 穢"):format(S.HASTE_COST) or ("LV %d"):format(lv)
			c.sub.TextColor3 = left > 0.05 and (k >= S.HASTE_COST and C.AMBER or C.RED) or C.SOFT
			local h = held[id]
			local p = 0
			if h and not h.hasted and left > 0.5 then
				p = math.clamp((os.clock() - h.t0) / S.HOLD_TO_HASTE, 0, 1)
				if p >= 1 then
					h.hasted = true
					if k >= S.HASTE_COST then
						castRemote:FireServer("haste", id)
					else
						showToast(("Not enough Kegare to hasten %s"):format(sp.name), RED)
					end
				end
			end
			c.hold.Size = UDim2.new(p, 0, 0, 4)
		end
	end
end)

---------------------------------------------------------------------------- effects
local function sound(id, pos, vol, pitch, parent)
	local holder = parent
	if not holder then
		holder = Instance.new("Part")
		holder.Anchored, holder.CanCollide, holder.CanQuery, holder.CanTouch = true, false, false, false
		holder.Transparency = 1
		holder.Size = Vector3.one * 0.2
		holder.CFrame = CFrame.new(pos)
		holder.Parent = localFx
		Debris:AddItem(holder, 6)
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = vol or 0.8
	s.PlaybackSpeed = pitch or 1
	s.RollOffMaxDistance = 260
	s.RollOffMinDistance = 12
	s.Parent = holder
	s:Play()
	Debris:AddItem(s, 6)
	return s
end
local function anchoredPart(props)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	for k, v in pairs(props) do p[k] = v end
	p.Parent = localFx
	return p
end
local function emitter(parent, color, props)
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/fire_main.dds"
	pe.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	pe.LightEmission = 1
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(1, 0.1) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
	pe.Lifetime = NumberRange.new(0.3, 0.6)
	pe.Rate = 0
	pe.Speed = NumberRange.new(4, 10)
	pe.SpreadAngle = Vector2.new(180, 180)
	for k, v in pairs(props or {}) do pe[k] = v end
	pe.Parent = parent
	return pe
end
local function flash(pos, color, size, life)
	local ball = anchoredPart({ Shape = Enum.PartType.Ball, Size = Vector3.one * 1, CFrame = CFrame.new(pos), Material = Enum.Material.Neon, Color = color, Transparency = 0.5 })
	local pl = Instance.new("PointLight")
	pl.Color = color
	pl.Range = size * 2
	pl.Brightness = 2.2
	pl.Parent = ball
	TweenService:Create(ball, TweenInfo.new(life or 0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.one * size, Transparency = 1 }):Play()
	TweenService:Create(pl, TweenInfo.new((life or 0.35) * 1.6), { Brightness = 0 }):Play()
	Debris:AddItem(ball, (life or 0.35) * 1.7)
	return ball
end
local function ring(pos, color, radius, life)
	local r = anchoredPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.15, 1, 1), CFrame = CFrame.new(pos + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.pi / 2), Material = Enum.Material.Neon, Color = color, Transparency = 0.2 })
	TweenService:Create(r, TweenInfo.new(life or 0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.15, radius * 2, radius * 2), Transparency = 1 }):Play()
	Debris:AddItem(r, (life or 0.45) + 0.1)
end
local function shake(pos, mag, dur)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root or not _G.TriggerCameraShake then return end
	local d = (root.Position - pos).Magnitude
	if d < 60 then pcall(_G.TriggerCameraShake, mag * (1 - d / 60), dur) end
end
local function casterHead(p)
	local c = p and p.Character
	return c and c:FindFirstChild("Head")
end

local FX = {}
FX.cast = function(d)
	local head = casterHead(d.caster)
	if head then sound(S.SOUNDS.cast, head.Position, 0.7, 1.15, head) end
end
FX.orb = function(d)
	local from, to, t, color = d.from, d.to, d.t, d.color
	local orb = anchoredPart({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.9, CFrame = CFrame.new(from), Material = Enum.Material.Neon, Color = color })
	local pl = Instance.new("PointLight")
	pl.Color = color
	pl.Range = 14
	pl.Brightness = 3
	pl.Parent = orb
	local pe = emitter(orb, color, { Rate = 90, Speed = NumberRange.new(0.5, 2), Lifetime = NumberRange.new(0.25, 0.45), SpreadAngle = Vector2.new(30, 30) })
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(0, 0.35, 0), Vector3.new(0, -0.35, 0)
	a0.Parent, a1.Parent = orb, orb
	local tr = Instance.new("Trail")
	tr.Attachment0, tr.Attachment1 = a0, a1
	tr.Color = ColorSequence.new(color)
	tr.LightEmission = 1
	tr.Lifetime = 0.25
	tr.Transparency = NumberSequence.new(0.2, 1)
	tr.Parent = orb
	local ofuda = Assets.SK_Ofuda:Clone()
	ofuda.Parent = localFx
	local arc = math.min(4, (to - from).Magnitude * 0.06)
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local a = math.clamp((os.clock() - t0) / t, 0, 1)
		local p = from:Lerp(to, a) + Vector3.new(0, math.sin(a * math.pi) * arc, 0)
		orb.CFrame = CFrame.new(p)
		ofuda:PivotTo(CFrame.new(p) * CFrame.Angles(os.clock() * 9, os.clock() * 6, 0))
		if a >= 1 then
			conn:Disconnect()
			pe.Enabled = false
			orb.Transparency = 1
			ofuda:Destroy()
			Debris:AddItem(orb, 0.5)
		end
	end)
end
FX.burst = function(d)
	flash(d.pos, d.color, d.radius * 1.1, 0.3)
	ring(d.pos - Vector3.new(0, 1.5, 0), d.color, d.radius, 0.5)
	local holder = anchoredPart({ Size = Vector3.one * 0.2, Transparency = 1, CFrame = CFrame.new(d.pos) })
	local pe = emitter(holder, d.color, { Speed = NumberRange.new(10, 26), Lifetime = NumberRange.new(0.3, 0.7), Size = NumberSequence.new(2.2, 0.2) })
	pe:Emit(45)
	Debris:AddItem(holder, 1.2)
	sound(S.SOUNDS.burst, d.pos, 1, 0.8)
	shake(d.pos, 0.6, 0.35)
end
FX.pyre = function(d)
	flash(d.pos, Color3.fromRGB(255, 170, 70), 6, 0.3)
	local holder = anchoredPart({ Size = Vector3.one * 0.2, Transparency = 1, CFrame = CFrame.new(d.pos) })
	emitter(holder, Color3.fromRGB(255, 120, 40), { Speed = NumberRange.new(12, 30), Size = NumberSequence.new(2.5, 0.2) }):Emit(35)
	Debris:AddItem(holder, 1.2)
	sound(S.SOUNDS.burst, d.pos, 1, 0.65)
end
FX.vines = function(d)
	ring(d.pos, d.color, d.radius, 0.6)
	local holder = anchoredPart({ Size = Vector3.new(d.radius * 1.6, 0.2, d.radius * 1.6), Transparency = 1, CFrame = CFrame.new(d.pos + Vector3.new(0, 0.3, 0)) })
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/smoke_main.dds"
	pe.Color = ColorSequence.new(Color3.fromRGB(96, 82, 60))
	pe.Size = NumberSequence.new(2.5, 5)
	pe.Transparency = NumberSequence.new(0.5, 1)
	pe.Lifetime = NumberRange.new(0.8, 1.4)
	pe.Speed = NumberRange.new(2, 5)
	pe.Shape = Enum.ParticleEmitterShape.Box
	pe.Rate = 0
	pe.Parent = holder
	pe:Emit(26)
	Debris:AddItem(holder, 2)
	sound(S.SOUNDS.burst, d.pos, 0.6, 0.5)
	shake(d.pos, 0.35, 0.3)
end
FX.ward = function(d)
	ring(d.pos, d.color, d.radius, 0.7)
	flash(d.pos + Vector3.new(0, 2, 0), d.color, d.radius * 0.8, 0.4)
	sound(S.SOUNDS.ward, d.pos, 0.9, 0.55)
	task.delay(math.max(0, d.t - 0.6), function() sound(S.SOUNDS.ward, d.pos, 0.5, 0.42) end)
end
FX.wardHit = function(d)
	local holder = anchoredPart({ Size = Vector3.one * 0.2, Transparency = 1, CFrame = CFrame.new(d.pos) })
	emitter(holder, d.color, { Speed = NumberRange.new(6, 14), Size = NumberSequence.new(0.8, 0) }):Emit(18)
	Debris:AddItem(holder, 1)
	sound(S.SOUNDS.ward, d.pos, 0.35, 0.9)
end
FX.charge = function(d)
	local head = casterHead(d.caster)
	local char = d.caster and d.caster.Character
	local torso = char and (char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso"))
	if not torso then return end
	local att = Instance.new("Attachment")
	att.Parent = torso
	local pe = emitter(att, d.color, { Rate = 120, Speed = NumberRange.new(-9, -6), Lifetime = NumberRange.new(0.35, 0.5), Size = NumberSequence.new(0.9, 0.1), SpreadAngle = Vector2.new(180, 180) })
	local pe2 = Instance.new("ParticleEmitter")
	pe2.Texture = "rbxasset://textures/particles/smoke_main.dds"
	pe2.Color = ColorSequence.new(Color3.fromRGB(40, 20, 50))
	pe2.Size = NumberSequence.new(1.5, 3)
	pe2.Transparency = NumberSequence.new(0.4, 1)
	pe2.Lifetime = NumberRange.new(0.5, 0.9)
	pe2.Speed = NumberRange.new(-4, -2)
	pe2.SpreadAngle = Vector2.new(180, 180)
	pe2.Rate = 40
	pe2.Parent = att
	if head then sound(S.SOUNDS.beam, head.Position, 0.6, 0.6, head) end
	task.delay(d.t, function() pe.Enabled = false pe2.Enabled = false Debris:AddItem(att, 1) end)
end
FX.beam = function(d)
	local head = casterHead(d.caster)
	if not head then return end
	local dir, L0, W, color = d.dir, d.length, d.width, d.color
	local outer = anchoredPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = color, Transparency = 0.6, Size = Vector3.new(1, W, W) })
	local core = anchoredPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = Color3.fromRGB(255, 236, 200), Transparency = 0.3, Size = Vector3.new(1, W * 0.3, W * 0.3) })
	local pl = Instance.new("PointLight")
	pl.Color = color
	pl.Range = 36
	pl.Brightness = 2.5
	pl.Parent = outer
	local pe = emitter(outer, color, { Shape = Enum.ParticleEmitterShape.Cylinder, Rate = 160, Speed = NumberRange.new(1, 4), Size = NumberSequence.new(2, 0.2), Lifetime = NumberRange.new(0.25, 0.5), SpreadAngle = Vector2.new(30, 30) })
	local snd = sound(S.SOUNDS.beam, head.Position, 1, 0.85, head)
	task.delay(1.2, function() if head.Parent then sound(S.SOUNDS.beam, head.Position, 1, 0.75, head) end end)
	local wp = RaycastParams.new()
	wp.FilterType = Enum.RaycastFilterType.Exclude
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local e = os.clock() - t0
		if e >= d.t or not head.Parent then
			conn:Disconnect()
			pe.Enabled = false
			TweenService:Create(outer, TweenInfo.new(0.25), { Transparency = 1 }):Play()
			TweenService:Create(core, TweenInfo.new(0.25), { Transparency = 1 }):Play()
			Debris:AddItem(outer, 0.6)
			Debris:AddItem(core, 0.6)
			return
		end
		local o = head.Position + dir * 3.5
		local skip = { localFx }
		for _, n in ipairs({ "SpellFx", "Allies", "Enemies" }) do local f = workspace:FindFirstChild(n) if f then table.insert(skip, f) end end
		for _, p in ipairs(Players:GetPlayers()) do if p.Character then table.insert(skip, p.Character) end end
		wp.FilterDescendantsInstances = skip
		local hit = workspace:Raycast(o, dir * L0, wp)
		local L = hit and (hit.Position - o).Magnitude or L0
		local grow = math.clamp(e / 0.15, 0.05, 1)
		local wob = 1 + math.sin(e * 40) * 0.08
		local cf = CFrame.lookAt(o + dir * (L * grow / 2), o + dir * L) * CFrame.Angles(0, math.pi / 2, 0)
		outer.Size = Vector3.new(L * grow, W * wob, W * wob)
		outer.CFrame = cf
		core.Size = Vector3.new(L * grow, W * 0.3 * wob, W * 0.3 * wob)
		core.CFrame = cf
	end)
	shake(head.Position, 0.5, d.t)
end
FX.wisp = function(d)
	flash(d.pos, d.color, 3, 0.25)
	sound(S.SOUNDS.cast, d.pos, 0.7, 1.45)
end
FX.kodama = function(d)
	ring(d.pos, d.color, d.radius or 12, 0.8)
	local holder = anchoredPart({ Size = Vector3.new(4, 1, 4), Transparency = 1, CFrame = CFrame.new(d.pos + Vector3.new(0, 1, 0)) })
	local pe = emitter(holder, d.color, { Shape = Enum.ParticleEmitterShape.Box, Speed = NumberRange.new(3, 8), Lifetime = NumberRange.new(0.6, 1.1),
		Size = NumberSequence.new(0.6, 0.1), SpreadAngle = Vector2.new(40, 40), Acceleration = Vector3.new(0, 3, 0) })
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pe:Emit(40)
	Debris:AddItem(holder, 1.6)
	sound(S.SOUNDS.ward, d.pos, 0.7, 0.8)
end
local function dust(cf, size, n, color)
	local holder = anchoredPart({ Size = size, Transparency = 1, CFrame = cf })
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/smoke_main.dds"
	pe.Color = ColorSequence.new(color or Color3.fromRGB(120, 108, 92))
	pe.Size = NumberSequence.new(2.5, 6)
	pe.Transparency = NumberSequence.new(0.35, 1)
	pe.Lifetime = NumberRange.new(0.9, 1.6)
	pe.Speed = NumberRange.new(3, 8)
	pe.SpreadAngle = Vector2.new(60, 60)
	pe.Shape = Enum.ParticleEmitterShape.Box
	pe.EmissionDirection = Enum.NormalId.Top
	pe.Rate = 0
	pe.Parent = holder
	pe:Emit(n)
	Debris:AddItem(holder, 2.5)
end
FX.wall = function(d)
	dust(d.cf * CFrame.new(0, 0.6, 0), Vector3.new(14, 1, 3), 50)
	sound(S.SOUNDS.burst, d.pos, 1, 0.45)
	shake(d.pos, 0.8, 0.5)
end
FX.spikes = function(d)
	local dir = d.dir or Vector3.new(0, 0, -1)
	sound(S.SOUNDS.burst, d.pos, 1, 0.5)
	shake(d.pos, 0.7, 0.6)
	task.spawn(function()
		local L = d.length or 28
		for k = 1, 7 do
			local p = d.pos + dir * (3 + (L - 3) * (k - 1) / 6)
			dust(CFrame.lookAt(p, p + dir), Vector3.new(4 + k, 1, 3), 10)
			task.wait(0.07)
		end
	end)
end
FX.landslide = function(d)
	local cf, size = d.cf, d.size or Vector3.new(14, 6, 3)
	dust(cf, size, 70)
	flash(d.pos, Color3.fromRGB(230, 210, 170), 10, 0.3)
	sound(S.SOUNDS.burst, d.pos, 1, 0.32)
	shake(d.pos, 1.3, 0.8)
	local rock = Assets:FindFirstChild("SK_Iwanami")
	for k = 1, 12 do
		local p = cf * Vector3.new((math.random() - 0.5) * size.X, (math.random() - 0.2) * size.Y, (math.random() - 0.5) * size.Z)
		local chunk
		if rock then
			chunk = rock:Clone()
			chunk:ScaleTo(0.18 + math.random() * 0.12)
			chunk:PivotTo(CFrame.new(p) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6))
			for _, part in ipairs(chunk:GetDescendants()) do
				if part:IsA("BasePart") then part.Anchored = false part.CanCollide = true part.CanQuery = false part.CanTouch = false end
			end
			local first = chunk:FindFirstChildWhichIsA("BasePart")
			for _, part in ipairs(chunk:GetDescendants()) do
				if part:IsA("BasePart") and part ~= first then
					local wc = Instance.new("WeldConstraint") wc.Part0, wc.Part1 = first, part wc.Parent = part
				end
			end
			chunk.Parent = localFx
			if first then
				first.AssemblyLinearVelocity = (p - d.pos).Unit * (18 + math.random() * 18) + Vector3.new(0, 16 + math.random() * 14, 0)
				first.AssemblyAngularVelocity = Vector3.new(math.random() * 10, math.random() * 10, math.random() * 10)
			end
			Debris:AddItem(chunk, 3)
		end
	end
end
FX.combo = function(d)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if d.caster == player or (root and d.pos and (root.Position - d.pos).Magnitude < 150) then showCombo(d) end
	if d.pos then flash(d.pos + Vector3.new(0, 1.5, 0), Color3.fromRGB(255, 160, 70), 8, 0.4) end
end
FX.haste = function(d)
	local c = cards[d.id]
	if c then
		c.stroke.Color = AMBER
		c.stroke.Transparency = 0
		task.delay(0.4, function() c.stroke.Color = C.BONE end)
	end
	showToast(("-%d KEGARE  ·  %s hastened"):format(S.HASTE_COST, S.SPELLS[d.id].name), AMBER)
end
FX.denied = function(d)
	showToast(d.why or "Can't cast that now.", RED)
end
FX.mist = function(d)
	local holder = anchoredPart({ Size = Vector3.new(d.radius * 1.8, 1, d.radius * 1.8), Transparency = 1, CFrame = CFrame.new(d.pos + Vector3.new(0, 1.5, 0)) })
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/smoke_main.dds"
	pe.Color = ColorSequence.new(Color3.fromRGB(205, 232, 248), d.color)
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 5), NumberSequenceKeypoint.new(1, 9) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	pe.Lifetime = NumberRange.new(1.5, 2.5)
	pe.Speed = NumberRange.new(1, 3)
	pe.Shape = Enum.ParticleEmitterShape.Box
	pe.Rate = 48
	pe.Parent = holder
	ring(d.pos, d.color, d.radius, 0.7)
	sound(S.SOUNDS.ward, d.pos, 0.7, 0.65)
	task.delay(math.max(0.5, (d.t or 6) - 0.5), function() pe.Enabled = false; Debris:AddItem(holder, 2.8) end)
end
FX.hail = function(d)
	ring(d.pos, d.color, d.radius, 0.6)
	local holder = anchoredPart({ Size = Vector3.new(d.radius * 1.6, 1, d.radius * 1.6), Transparency = 1, CFrame = CFrame.new(d.pos + Vector3.new(0, 16, 0)) })
	local pe = emitter(holder, d.color, { Rate = 110, Speed = NumberRange.new(28, 42), Lifetime = NumberRange.new(0.45, 0.65),
		Size = NumberSequence.new(0.9, 0.2), EmissionDirection = Enum.NormalId.Bottom, Shape = Enum.ParticleEmitterShape.Box, SpreadAngle = Vector2.new(8, 8) })
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sound(S.SOUNDS.cast, d.pos, 0.8, 1.55)
	task.delay(d.t or 3.2, function() pe.Enabled = false; Debris:AddItem(holder, 1.2) end)
end
FX.mirror = function(d)
	ring(d.pos, d.color, d.radius, 0.85)
	flash(d.pos + Vector3.new(0, 0.8, 0), d.color, d.radius * 0.6, 0.45)
	sound(S.SOUNDS.ward, d.pos, 0.85, 1.1)
end
FX.serpent = function(d)
	ring(d.pos, d.color, 6, 0.5)
	sound(S.SOUNDS.beam, d.pos, 0.9, 1.15)
	shake(d.pos, 0.6, 0.45)
end
FX.blades = function(d)
	local from = d.from
	sound(S.SOUNDS.cast, from, 0.85, 1.65)
	local src = Assets:FindFirstChild("SK_Yaiba")
	for _, dst in ipairs(d.targets or {}) do
		local dist = (dst - from).Magnitude
		local t = math.clamp(dist / 130, 0.06, 0.45)
		local p = anchoredPart({ Size = Vector3.new(0.18, 0.18, 2.2), Material = Enum.Material.Neon, Color = d.color, CFrame = CFrame.lookAt(from, dst) })
		local bModel = src and src:Clone()
		if bModel then bModel:ScaleTo(0.45); bModel:PivotTo(CFrame.lookAt(from, dst)); bModel.Parent = localFx end
		TweenService:Create(p, TweenInfo.new(t, Enum.EasingStyle.Linear), { CFrame = CFrame.lookAt(dst, dst + (dst - from)) }):Play()
		task.spawn(function()
			local t0 = os.clock()
			while os.clock() - t0 < t do
				local a = math.clamp((os.clock() - t0) / t, 0, 1)
				if bModel and bModel.Parent then bModel:PivotTo(CFrame.lookAt(from:Lerp(dst, a), dst)) end
				RunService.RenderStepped:Wait()
			end
			if bModel and bModel.Parent then bModel:Destroy() end
			flash(dst, d.color, 2.2, 0.18)
		end)
		Debris:AddItem(p, t + 0.08)
	end
end
FX.lightning = function(d)
	local pts = d.points or {}
	if #pts < 2 then return end
	sound(S.SOUNDS.burst, pts[2], 1, 1.45)
	shake(pts[2], 0.85, 0.4)
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local segs = 5
		local prev = a
		for k = 1, segs do
			local frac = k / segs
			local nxt = a:Lerp(b, frac) + (k < segs and Vector3.new((math.random() - 0.5) * 2.2, (math.random() - 0.5) * 1.4, (math.random() - 0.5) * 2.2) or Vector3.zero)
			local len = (nxt - prev).Magnitude
			local bolt = anchoredPart({ Size = Vector3.new(0.28, 0.28, len), Material = Enum.Material.Neon, Color = d.color, CFrame = CFrame.lookAt((prev + nxt) / 2, nxt) })
			TweenService:Create(bolt, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 1, Size = Vector3.new(0.05, 0.05, len) }):Play()
			Debris:AddItem(bolt, 0.36)
			prev = nxt
		end
		flash(b, d.color, 5.5, 0.28)
	end
end
FX.chains = function(d)
	ring(d.pos, d.color, d.radius, 0.55)
	flash(d.pos + Vector3.new(0, 1.2, 0), d.color, d.radius * 0.55, 0.35)
	sound(S.SOUNDS.ward, d.pos, 0.9, 0.45)
	shake(d.pos, 0.45, 0.3)
end
FX.greatsword = function(d)
	ring(d.pos, d.color, d.radius * 1.15, 0.65)
	flash(d.pos + Vector3.new(0, 2.5, 0), d.color, d.radius * 0.9, 0.4)
	dust(CFrame.new(d.pos + Vector3.new(0, 0.6, 0)), Vector3.new(d.radius, 1.2, d.radius), 55)
	sound(S.SOUNDS.burst, d.pos, 1, 0.38)
	shake(d.pos, 1.2, 0.65)
end
FX.yomi = function(d)
	if d.phase == "arm" then
		ring(d.pos, d.color, d.radius, 1.0)
		sound(S.SOUNDS.ward, d.pos, 0.8, 0.36)
	else
		flash(d.pos + Vector3.new(0, 2, 0), d.color, d.radius * 1.45, 0.45)
		ring(d.pos, d.color, d.radius * 1.3, 0.7)
		local holder = anchoredPart({ Size = Vector3.one * 0.3, Transparency = 1, CFrame = CFrame.new(d.pos + Vector3.new(0, 1.5, 0)) })
		emitter(holder, d.color, { Speed = NumberRange.new(14, 34), Size = NumberSequence.new(3.0, 0.2), Lifetime = NumberRange.new(0.4, 0.9) }):Emit(60)
		Debris:AddItem(holder, 1.4)
		sound(S.SOUNDS.burst, d.pos, 1, 0.42)
		shake(d.pos, 1.35, 0.7)
	end
end
FX.crow = function(d)
	flash(d.pos, d.color, 3.2, 0.25)
	sound(S.SOUNDS.cast, d.pos, 0.8, 1.3)
end
FX.crowHit = function(d)
	flash(d.pos, d.color, 3.5, 0.2)
	sound(S.SOUNDS.cast, d.pos, 0.55, 1.65)
end

fxRemote.OnClientEvent:Connect(function(kind, data)
	local f = FX[kind]
	if f then
		local ok, err = pcall(f, data or {})
		if not ok then warn("[SpellClient] " .. tostring(kind) .. ": " .. tostring(err)) end
	end
end)

-- the gun stays down while channelling the ultimate
player:GetAttributeChangedSignal("SpellChannel"):Connect(function()
	if player:GetAttribute("SpellChannel") then
		if _G.HideEquippedWeapon then pcall(_G.HideEquippedWeapon) end
	elseif _G.ShowEquippedWeapon then
		pcall(_G.ShowEquippedWeapon)
	end
end)
