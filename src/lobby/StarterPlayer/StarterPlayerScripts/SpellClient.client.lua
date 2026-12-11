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
local Lighting = game:GetService("Lighting")
local Debris = game:GetService("Debris")
local player = Players.LocalPlayer

local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local PlaceConfig = require(Modules:WaitForChild("PlaceConfig"))
-- in the Sanctuary, spells only work inside the sparring ring (InRing) and cost no Kegare
local IN_LOBBY = PlaceConfig.isLobby()
if not PlaceConfig.isMatch() and not IN_LOBBY then return end
local S = require(Modules:WaitForChild("SpellData"))
local okCos, CosmeticCatalog = pcall(require, Modules:WaitForChild("CosmeticCatalog", 5))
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
local function cardAccentFor(id)
	local sp = S.SPELLS[id]
	if okCos and CosmeticCatalog and CosmeticCatalog.resolveSpellSkin then
		local sk = CosmeticCatalog.resolveSpellSkin(player, id)
		if sk and sk.primary then return sk.primary end
	end
	return sp and sp.color or C.AMBER
end
local function makeCard(order, id, keyLabel, big)
	local sp = S.SPELLS[id]
	local w = big and 70 or 58
	local holder = K.frame(row, { Size = UDim2.fromOffset(w, w + 38), BackgroundTransparency = 1, LayoutOrder = order })
	table.insert(cardHolders, holder)
	local card, stroke = panel(holder, w, cardAccentFor(id))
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
player.AttributeChanged:Connect(function(attr)
	if attr:sub(1, 10) == "SpellSkin_" then buildCards() end
end)
Keybinds.Changed:Connect(buildCards)

-- toast above the row (denied / haste)
local toast = K.text(gui, "", { font = K.gotham(Enum.FontWeight.Medium), size = 15, color = C.BONE, x = Enum.TextXAlignment.Center,
	sz = UDim2.fromOffset(560, 22), pos = UDim2.new(0.5, 0, 1, -122), anchor = Vector2.new(0.5, 1) })
toast.TextStrokeTransparency = 0.6
toast.Visible = false

-- Cinematic Spell Cast Letterbox Bars & Japanese Calligraphy Cut-In Overlay (Gacha Covert & Mythic Forbidden Spells)
local barTop = K.frame(gui, { Name = "CineBarTop", Size = UDim2.new(1, 0, 0, 0), Position = UDim2.fromScale(0, 0), BackgroundColor3 = Color3.fromRGB(4, 5, 8), BackgroundTransparency = 0.06, ZIndex = 12 })
local barBot = K.frame(gui, { Name = "CineBarBot", AnchorPoint = Vector2.new(0, 1), Size = UDim2.new(1, 0, 0, 0), Position = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(4, 5, 8), BackgroundTransparency = 0.06, ZIndex = 12 })
local cineWrap = K.frame(gui, { Name = "CineCutIn", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.24), Size = UDim2.fromOffset(660, 118), BackgroundColor3 = Color3.fromRGB(8, 10, 16), BackgroundTransparency = 1, Visible = false, ZIndex = 14 })
local cineLineT = K.frame(cineWrap, { Size = UDim2.new(1, 0, 0, 2), Position = UDim2.fromScale(0, 0), BackgroundColor3 = AMBER, BackgroundTransparency = 1, ZIndex = 15 })
local cineLineB = K.frame(cineWrap, { Size = UDim2.new(1, 0, 0, 2), Position = UDim2.new(0, 0, 1, -2), BackgroundColor3 = AMBER, BackgroundTransparency = 1, ZIndex = 15 })
local cineTagL = K.text(cineWrap, "", { font = K.gotham(Enum.FontWeight.Bold), size = 12, color = AMBER, x = Enum.TextXAlignment.Center, sz = UDim2.new(1, 0, 0, 18), pos = UDim2.fromOffset(0, 10), z = 15, transp = 1 })
local cineTitleL = K.text(cineWrap, "", { font = K.oswald(Enum.FontWeight.Bold), size = 46, color = C.BONE, x = Enum.TextXAlignment.Center, sz = UDim2.new(1, 0, 0, 54), pos = UDim2.fromOffset(0, 26), z = 15, transp = 1 })
local cineJpL = K.text(cineWrap, "", { font = K.gotham(Enum.FontWeight.Bold), size = 18, color = C.SOFT, x = Enum.TextXAlignment.Center, sz = UDim2.new(1, 0, 0, 24), pos = UDim2.fromOffset(0, 82), z = 15, transp = 1 })
local cineScale = K.new("UIScale", { Scale = 1, Parent = cineWrap })
local cineTok = 0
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
		showToast(sp.gachaOnly and ("%s is Gacha-locked  ·  unbox in Onmyo Grimoire Case"):format(sp.name) or ("%s is sealed  ·  unseal it at the Purify Shrine"):format(sp.name), DIM)
		return true
	end
	if readyIn(id) > 0.15 then return false end
	local st = S.stats(id, lv)
	if st.kegare and not IN_LOBBY and kegare() < math.floor(st.kegare + 0.5) then
		showToast(("%s needs %d Kegare  ·  you have %d"):format(sp.name, math.floor(st.kegare + 0.5), kegare()), RED)
		return true
	end
	castRemote:FireServer("cast", id, aimPoint())
	playCastPose(sp.ultimate and (st.charge + st.duration) or (sp.cinematic and 1.1 or 0.55))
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
			if left <= 0.05 and st.kegare then
				local cost = math.floor(st.kegare + 0.5)
				c.sub.Text = ("%d 穢  ·  LV %d"):format(cost, lv)
				c.sub.TextColor3 = (IN_LOBBY or k >= cost) and C.AMBER or C.RED
			else
				c.sub.Text = left > 0.05 and ("HOLD  -%d 穢"):format(S.HASTE_COST) or ("LV %d"):format(lv)
				c.sub.TextColor3 = left > 0.05 and (k >= S.HASTE_COST and C.AMBER or C.RED) or C.SOFT
			end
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
	local r = anchoredPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.15, 1, 1), CFrame = CFrame.new(pos + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.pi / 2), Material = Enum.Material.Neon, Color = color, Transparency = 0.18 })
	TweenService:Create(r, TweenInfo.new(life or 0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.15, radius * 2, radius * 2), Transparency = 1 }):Play()
	Debris:AddItem(r, (life or 0.45) + 0.1)
end
local function dualRing(pos, col1, col2, radius, life)
	ring(pos, col1, radius, life or 0.5)
	if col2 then
		task.delay(0.06, function()
			ring(pos + Vector3.new(0, 0.15, 0), col2, radius * 0.78, (life or 0.5) * 0.85)
		end)
	end
end
local function sparkBurst(pos, col1, col2, count, speedMax, size)
	local holder = anchoredPart({ Size = Vector3.one * 0.25, Transparency = 1, CFrame = CFrame.new(pos) })
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxassetid://6101261905"
	pe.Color = ColorSequence.new(col2 or Color3.new(1, 1, 1), col1)
	pe.LightEmission = 1
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size or 0.55), NumberSequenceKeypoint.new(1, 0.04) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(1, 1) })
	pe.Lifetime = NumberRange.new(0.25, 0.65)
	pe.Speed = NumberRange.new((speedMax or 24) * 0.35, speedMax or 24)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Drag = 3.5
	pe.Rate = 0
	pe.Parent = holder
	pe:Emit(count or 28)
	Debris:AddItem(holder, 1.1)
end
local function pillar(pos, col1, col2, width, height, life)
	local dur = life or 0.55
	local outer = anchoredPart({
		Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = col1, Transparency = 0.28,
		Size = Vector3.new(height, width, width),
		CFrame = CFrame.new(pos + Vector3.new(0, height * 0.5, 0)) * CFrame.Angles(0, 0, math.pi / 2),
	})
	local core = anchoredPart({
		Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = col2 or Color3.new(1, 1, 1), Transparency = 0.15,
		Size = Vector3.new(height, width * 0.36, width * 0.36),
		CFrame = CFrame.new(pos + Vector3.new(0, height * 0.5, 0)) * CFrame.Angles(0, 0, math.pi / 2),
	})
	local pl = Instance.new("PointLight")
	pl.Color = col1; pl.Range = width * 4 + 14; pl.Brightness = 3.2; pl.Parent = outer
	TweenService:Create(outer, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(height * 1.15, width * 1.8, width * 1.8), Transparency = 1 }):Play()
	TweenService:Create(core, TweenInfo.new(dur * 0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(height * 1.1, 0.1, 0.1), Transparency = 1 }):Play()
	TweenService:Create(pl, TweenInfo.new(dur), { Brightness = 0 }):Play()
	Debris:AddItem(outer, dur + 0.15)
	Debris:AddItem(core, dur + 0.15)
end
local function playSkinOr(pos, defaultId, vol, pitch, parent, sfx, key)
	if type(sfx) == "table" and sfx[key] then
		sound(sfx[key], pos, vol, (pitch or 1) * (sfx.pitch or 1), parent)
	else
		sound(defaultId, pos, vol, pitch, parent)
	end
end
local function shake(pos, mag, dur)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root or not _G.TriggerCameraShake then return end
	local d = (root.Position - pos).Magnitude
	if d < 65 then pcall(_G.TriggerCameraShake, mag * (1 - d / 65), dur) end
end
local function casterHead(p)
	local c = p and p.Character
	return c and c:FindFirstChild("Head")
end
local function casterRoot(p)
	local c = p and p.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end

local ELEMENT_CAST_SFX = {
	FIRE      = { id = S.SOUNDS.cast,      pitch = 1.15, vol = 0.80 },
	WOOD      = { id = S.SOUNDS.wind,      pitch = 1.35, vol = 0.72, sub = S.SOUNDS.chime,     subPitch = 1.15 },
	EARTH     = { id = S.SOUNDS.heavyThud, pitch = 0.88, vol = 0.82 },
	WATER     = { id = S.SOUNDS.water,     pitch = 1.35, vol = 0.72, sub = S.SOUNDS.chime,     subPitch = 1.32 },
	METAL     = { id = S.SOUNDS.steelRing, pitch = 1.38, vol = 0.78, sub = S.SOUNDS.blade,     subPitch = 1.25 },
	FORBIDDEN = { id = S.SOUNDS.voidHum,   pitch = 1.12, vol = 0.82, sub = S.SOUNDS.wind,      subPitch = 0.92 },
}

local FX = {}
FX.cast = function(d)
	local head = casterHead(d.caster)
	local root = casterRoot(d.caster)
	local col = d.color or Color3.fromRGB(255, 196, 70)
	local col2 = d.color2 or col
	local elSfx = ELEMENT_CAST_SFX[d.element or "FIRE"] or ELEMENT_CAST_SFX.FIRE
	if head then
		playSkinOr(head.Position, elSfx.id, elSfx.vol, elSfx.pitch, head, d.sfx, "cast")
		if elSfx.sub then sound(elSfx.sub, head.Position, 0.45, elSfx.subPitch or 1, head) end
	end
	if root then
		-- Arcane ground cast sigil + hand spark burst visible to the whole squad!
		ring(root.Position - Vector3.new(0, 2.7, 0), col, d.skinId and 4.8 or 3.6, 0.36)
		sparkBurst(root.Position + root.CFrame.LookVector * 1.8 + Vector3.new(0, 0.8, 0), col, col2, d.skinId and 20 or 12, 12, 0.38)
	end
end
FX.orb = function(d)
	local from, to, t, color = d.from, d.to, d.t, d.color
	local col2 = d.color2 or color
	local coreCol = d.coreColor or Color3.fromRGB(245, 250, 255)
	local orb = anchoredPart({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.95, CFrame = CFrame.new(from), Material = Enum.Material.Neon, Color = color })
	local core = anchoredPart({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.48, CFrame = CFrame.new(from), Material = Enum.Material.Neon, Color = coreCol })
	local pl = Instance.new("PointLight")
	pl.Color = color; pl.Range = 18; pl.Brightness = 3.2; pl.Parent = orb
	local pe = emitter(orb, color, { Color = ColorSequence.new(coreCol, col2), Rate = 110, Speed = NumberRange.new(1, 3), Lifetime = NumberRange.new(0.25, 0.48), SpreadAngle = Vector2.new(35, 35) })
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(0, 0.42, 0), Vector3.new(0, -0.42, 0)
	a0.Parent, a1.Parent = orb, orb
	local tr = Instance.new("Trail")
	tr.Attachment0, tr.Attachment1 = a0, a1
	tr.Color = ColorSequence.new(coreCol, col2)
	tr.LightEmission = 1; tr.Lifetime = 0.28; tr.Transparency = NumberSequence.new(0.12, 1); tr.Parent = orb
	local ofuda = Assets.SK_Ofuda:Clone()
	ofuda.Parent = localFx
	local arc = math.min(4, (to - from).Magnitude * 0.06)
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local a = math.clamp((os.clock() - t0) / t, 0, 1)
		local p = from:Lerp(to, a) + Vector3.new(0, math.sin(a * math.pi) * arc, 0)
		orb.CFrame = CFrame.new(p)
		core.CFrame = CFrame.new(p)
		ofuda:PivotTo(CFrame.new(p) * CFrame.Angles(os.clock() * 9, os.clock() * 6, 0))
		if a >= 1 then
			conn:Disconnect()
			pe.Enabled = false
			orb.Transparency = 1; core.Transparency = 1
			ofuda:Destroy()
			Debris:AddItem(orb, 0.5); Debris:AddItem(core, 0.1)
		end
	end)
end
FX.burst = function(d)
	local col, col2 = d.color, d.color2 or d.color
	flash(d.pos, col, d.radius * 1.2, 0.32)
	dualRing(d.pos - Vector3.new(0, 1.4, 0), col, col2, d.radius, 0.55)
	pillar(d.pos - Vector3.new(0, 1.5, 0), col, d.coreColor or col2, d.radius * 0.42, 12, 0.42)
	local holder = anchoredPart({ Size = Vector3.one * 0.2, Transparency = 1, CFrame = CFrame.new(d.pos) })
	local pe = emitter(holder, col, { Color = ColorSequence.new(d.coreColor or Color3.new(1, 1, 1), col2), Speed = NumberRange.new(12, 28), Lifetime = NumberRange.new(0.32, 0.78), Size = NumberSequence.new(2.4, 0.2) })
	pe:Emit(55)
	sparkBurst(d.pos, col, col2, 32, 30, 0.6)
	Debris:AddItem(holder, 1.3)
	playSkinOr(d.pos, S.SOUNDS.burst, 1.05, 0.82, nil, d.sfx, "burst")
	sound(S.SOUNDS.earthSlam, d.pos, 0.55, 1.15)
	shake(d.pos, 0.65, 0.38)
end
FX.pyre = function(d)
	local col = d.color or Color3.fromRGB(255, 170, 70)
	local col2 = d.color2 or Color3.fromRGB(255, 120, 40)
	flash(d.pos, col, 7.5, 0.34)
	pillar(d.pos - Vector3.new(0, 2, 0), col, d.coreColor or col2, 3.8, 18, 0.48)
	dualRing(d.pos - Vector3.new(0, 1.5, 0), col, col2, 9.5, 0.45)
	sparkBurst(d.pos, col, col2, 38, 34, 0.7)
	playSkinOr(d.pos, S.SOUNDS.burst, 1.05, 0.66, nil, d.sfx, "burst")
	sound(S.SOUNDS.taiko, d.pos, 0.55, 1.1)
end
FX.vines = function(d)
	local col, col2 = d.color, d.color2 or Color3.fromRGB(96, 82, 60)
	dualRing(d.pos, col, col2, d.radius, 0.65)
	local holder = anchoredPart({ Size = Vector3.new(d.radius * 1.6, 0.2, d.radius * 1.6), Transparency = 1, CFrame = CFrame.new(d.pos + Vector3.new(0, 0.3, 0)) })
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/smoke_main.dds"
	pe.Color = ColorSequence.new(d.skinId and col2 or Color3.fromRGB(96, 82, 60), col)
	pe.Size = NumberSequence.new(2.5, 5.2)
	pe.Transparency = NumberSequence.new(0.45, 1)
	pe.Lifetime = NumberRange.new(0.8, 1.4)
	pe.Speed = NumberRange.new(2.5, 6)
	pe.Shape = Enum.ParticleEmitterShape.Box
	pe.Rate = 0; pe.Parent = holder
	pe:Emit(30)
	sparkBurst(d.pos + Vector3.new(0, 1.2, 0), col, d.coreColor or col2, 24, 18, 0.5)
	Debris:AddItem(holder, 2)
	playSkinOr(d.pos, S.SOUNDS.crack, 0.85, 0.78, nil, d.sfx, "cast")
	sound(S.SOUNDS.earthSlam, d.pos, 0.65, 0.85)
	shake(d.pos, 0.42, 0.35)
end
FX.ward = function(d)
	local col, col2 = d.color, d.color2 or d.color
	dualRing(d.pos, col, col2, d.radius, 0.75)
	flash(d.pos + Vector3.new(0, 2, 0), col, d.radius * 0.85, 0.45)
	sparkBurst(d.pos + Vector3.new(0, 1.8, 0), col, d.coreColor or col2, 34, 20, 0.55)
	playSkinOr(d.pos, S.SOUNDS.ward, 0.95, 0.58, nil, d.sfx, "cast")
	sound(S.SOUNDS.chime, d.pos, 0.6, 0.92)
	task.delay(math.max(0, (d.t or 6) - 0.6), function() sound(S.SOUNDS.ward, d.pos, 0.55, 0.42) end)
end
FX.wardHit = function(d)
	local col, col2 = d.color, d.color2 or Color3.new(1, 1, 1)
	flash(d.pos, col, 3.2, 0.22)
	sparkBurst(d.pos, col, col2, 22, 18, 0.45)
	playSkinOr(d.pos, S.SOUNDS.steelRing, 0.55, 1.15, nil, d.sfx, "burst")
end
FX.charge = function(d)
	local head = casterHead(d.caster)
	local root = casterRoot(d.caster)
	local char = d.caster and d.caster.Character
	local torso = char and (char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso"))
	if not torso then return end
	local col, col2 = d.color, d.color2 or col
	local att = Instance.new("Attachment")
	att.Parent = torso
	local pe = emitter(att, col, { Color = ColorSequence.new(d.coreColor or Color3.new(1, 1, 1), col2), Rate = 150, Speed = NumberRange.new(-11, -7), Lifetime = NumberRange.new(0.35, 0.55), Size = NumberSequence.new(1.05, 0.1), SpreadAngle = Vector2.new(180, 180) })
	local pe2 = Instance.new("ParticleEmitter")
	pe2.Texture = "rbxasset://textures/particles/smoke_main.dds"
	pe2.Color = ColorSequence.new(d.style == "eclipse" and Color3.fromRGB(28, 10, 44) or Color3.fromRGB(40, 20, 50), col2)
	pe2.Size = NumberSequence.new(1.6, 3.4); pe2.Transparency = NumberSequence.new(0.35, 1)
	pe2.Lifetime = NumberRange.new(0.5, 0.9); pe2.Speed = NumberRange.new(-5, -2.5)
	pe2.SpreadAngle = Vector2.new(180, 180); pe2.Rate = 55; pe2.Parent = att
	if root then
		dualRing(root.Position - Vector3.new(0, 2.5, 0), col, col2, 9.5, d.t or 1.0)
	end
	if head then
		playSkinOr(head.Position, S.SOUNDS.beam, 0.72, 0.62, head, d.sfx, "cast")
		sound(S.SOUNDS.taiko, head.Position, 0.75, 0.82, head)
	end
	task.delay(d.t, function() pe.Enabled = false pe2.Enabled = false Debris:AddItem(att, 1) end)
end
FX.beam = function(d)
	local head = casterHead(d.caster)
	if not head then return end
	local dir, L0, W, color = d.dir, d.length, d.width, d.color
	local col2 = d.color2 or color
	local coreCol = d.coreColor or Color3.fromRGB(255, 240, 210)
	local outer = anchoredPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = col2, Transparency = 0.55, Size = Vector3.new(1, W * 1.15, W * 1.15) })
	local inner = anchoredPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = color, Transparency = 0.35, Size = Vector3.new(1, W * 0.68, W * 0.68) })
	local core = anchoredPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = coreCol, Transparency = 0.15, Size = Vector3.new(1, W * 0.28, W * 0.28) })
	local pl = Instance.new("PointLight")
	pl.Color = color; pl.Range = 42; pl.Brightness = 3.2; pl.Parent = outer
	local pe = emitter(outer, color, { Color = ColorSequence.new(coreCol, col2), Shape = Enum.ParticleEmitterShape.Cylinder, Rate = 200, Speed = NumberRange.new(2, 6), Size = NumberSequence.new(2.2, 0.2), Lifetime = NumberRange.new(0.25, 0.55), SpreadAngle = Vector2.new(35, 35) })
	playSkinOr(head.Position, S.SOUNDS.beam, 1.1, 0.85, head, d.sfx, "burst")
	sound(S.SOUNDS.thunderLow, head.Position, 0.85, 0.88, head)
	task.delay(1.15, function() if head.Parent then sound(S.SOUNDS.beam, head.Position, 1.0, 0.75, head) end end)
	-- Pulse shock rings traveling down the beam every 0.35s!
	task.spawn(function()
		local rT0 = os.clock()
		while os.clock() - rT0 < (d.t - 0.2) and head.Parent do
			local o = head.Position + dir * 4
			local bRing = anchoredPart({
				Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = col2, Transparency = 0.25,
				Size = Vector3.new(0.35, W * 1.5, W * 1.5),
				CFrame = CFrame.lookAt(o, o + dir) * CFrame.Angles(0, math.pi / 2, 0),
			})
			TweenService:Create(bRing, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.lookAt(o + dir * math.min(L0 * 0.75, 48), o + dir * math.min(L0, 60)) * CFrame.Angles(0, math.pi / 2, 0),
				Size = Vector3.new(0.25, W * 2.4, W * 2.4),
				Transparency = 1,
			}):Play()
			Debris:AddItem(bRing, 0.48)
			task.wait(0.32)
		end
	end)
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
			TweenService:Create(inner, TweenInfo.new(0.25), { Transparency = 1 }):Play()
			TweenService:Create(core, TweenInfo.new(0.25), { Transparency = 1 }):Play()
			Debris:AddItem(outer, 0.6); Debris:AddItem(inner, 0.6); Debris:AddItem(core, 0.6)
			return
		end
		local o = head.Position + dir * 3.5
		local skip = { localFx }
		for _, n in ipairs({ "SpellFx", "Allies", "Enemies" }) do local f = workspace:FindFirstChild(n) if f then table.insert(skip, f) end end
		for _, p in ipairs(Players:GetPlayers()) do if p.Character then table.insert(skip, p.Character) end end
		wp.FilterDescendantsInstances = skip
		local hit = workspace:Raycast(o, dir * L0, wp)
		local L = hit and (hit.Position - o).Magnitude or L0
		local grow = math.clamp(e / 0.14, 0.05, 1)
		local wob = 1 + math.sin(e * 44) * 0.09
		local cf = CFrame.lookAt(o + dir * (L * grow / 2), o + dir * L) * CFrame.Angles(0, math.pi / 2, 0)
		outer.Size = Vector3.new(L * grow, W * 1.15 * wob, W * 1.15 * wob)
		outer.CFrame = cf
		inner.Size = Vector3.new(L * grow, W * 0.68 * wob, W * 0.68 * wob)
		inner.CFrame = cf
		core.Size = Vector3.new(L * grow, W * 0.28 * wob, W * 0.28 * wob)
		core.CFrame = cf
	end)
	shake(head.Position, 0.65, d.t)
end
FX.wisp = function(d)
	local col, col2 = d.color, d.color2 or d.color
	flash(d.pos, col, 3.8, 0.3)
	sparkBurst(d.pos, col, col2, 24, 16, 0.45)
	playSkinOr(d.pos, S.SOUNDS.chime, 0.78, 1.35, nil, d.sfx, "cast")
	sound(S.SOUNDS.cast, d.pos, 0.55, 1.45)
end
FX.wispHit = function(d)
	local col, col2 = d.color, d.color2 or Color3.new(1, 1, 1)
	flash(d.pos, col, 4.2, 0.25)
	ring(d.pos, col, 4.2, 0.32)
	sparkBurst(d.pos, col, col2, 22, 20, 0.5)
	playSkinOr(d.pos, S.SOUNDS.burst, 0.65, 1.35, nil, d.sfx, "burst")
end
FX.kodama = function(d)
	local col, col2 = d.color, d.color2 or Color3.fromRGB(220, 255, 180)
	dualRing(d.pos, col, col2, d.radius or 12, 0.85)
	pillar(d.pos, col, d.coreColor or col2, 3.2, 14, 0.65)
	local holder = anchoredPart({ Size = Vector3.new(6, 1, 6), Transparency = 1, CFrame = CFrame.new(d.pos + Vector3.new(0, 1, 0)) })
	local pe = emitter(holder, col, { Color = ColorSequence.new(d.coreColor or Color3.new(1, 1, 1), col2), Shape = Enum.ParticleEmitterShape.Box, Speed = NumberRange.new(3, 9), Lifetime = NumberRange.new(0.7, 1.3),
		Size = NumberSequence.new(0.75, 0.1), SpreadAngle = Vector2.new(45, 45), Acceleration = Vector3.new(0, 3.5, 0) })
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pe:Emit(55)
	Debris:AddItem(holder, 1.8)
	playSkinOr(d.pos, S.SOUNDS.ward, 0.85, 0.88, nil, d.sfx, "cast")
	sound(S.SOUNDS.chime, d.pos, 0.72, 1.12)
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
	pe.Rate = 0; pe.Parent = holder
	pe:Emit(n)
	Debris:AddItem(holder, 2.5)
end
FX.wall = function(d)
	local col, col2 = d.color or Color3.fromRGB(200, 190, 170), d.color2 or Color3.fromRGB(120, 108, 92)
	dust(d.cf * CFrame.new(0, 0.6, 0), Vector3.new(14, 1, 3), 55, d.skinId and col2 or nil)
	dualRing(d.pos, col, col2, 9.5, 0.55)
	sparkBurst(d.pos + Vector3.new(0, 1.5, 0), col, col2, 26, 22, 0.55)
	playSkinOr(d.pos, S.SOUNDS.earthSlam, 1.05, 0.72, nil, d.sfx, "cast")
	sound(S.SOUNDS.heavyThud, d.pos, 0.85, 0.78)
	shake(d.pos, 0.85, 0.5)
end
FX.spikes = function(d)
	local dir = d.dir or Vector3.new(0, 0, -1)
	local col, col2 = d.color or Color3.fromRGB(210, 165, 110), d.color2 or Color3.fromRGB(120, 108, 92)
	playSkinOr(d.pos, S.SOUNDS.earthSlam, 1.05, 0.82, nil, d.sfx, "cast")
	sound(S.SOUNDS.crack, d.pos, 0.75, 0.72)
	shake(d.pos, 0.75, 0.6)
	task.spawn(function()
		local L = d.length or 28
		for k = 1, 7 do
			local p = d.pos + dir * (3 + (L - 3) * (k - 1) / 6)
			dust(CFrame.lookAt(p, p + dir), Vector3.new(4 + k, 1, 3), 12)
			ring(p, col, 3.2 + k * 0.5, 0.35)
			if k % 2 == 1 then sparkBurst(p + Vector3.new(0, 1, 0), col, col2, 10, 16, 0.45) end
			task.wait(0.07)
		end
	end)
end
FX.landslide = function(d)
	local cf, size = d.cf, d.size or Vector3.new(14, 6, 3)
	dust(cf, size, 75)
	flash(d.pos, Color3.fromRGB(230, 210, 170), 11, 0.35)
	dualRing(d.pos, Color3.fromRGB(235, 190, 130), Color3.fromRGB(160, 135, 105), 16, 0.65)
	sound(S.SOUNDS.earthSlam, d.pos, 1.2, 0.55)
	sound(S.SOUNDS.crack, d.pos, 0.9, 0.65)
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
	if d.pos then
		local col = d.color or Color3.fromRGB(255, 175, 75)
		flash(d.pos + Vector3.new(0, 1.5, 0), col, 9.5, 0.42)
		dualRing(d.pos, col, Color3.new(1, 1, 1), 11, 0.58)
		sparkBurst(d.pos + Vector3.new(0, 1.5, 0), col, Color3.new(1, 1, 1), 36, 28, 0.65)
		sound(S.SOUNDS.chime, d.pos, 0.85, 1.18)
		sound(S.SOUNDS.taiko, d.pos, 0.55, 1.05)
	end
end
FX.haste = function(d)
	local c = cards[d.id]
	if c then
		c.stroke.Color = AMBER
		c.stroke.Transparency = 0
		task.delay(0.4, function() c.stroke.Color = C.BONE end)
	end
	local head = casterHead(player)
	if head then sound(S.SOUNDS.chime, head.Position, 0.55, 1.45, head) end
	showToast(("-%d KEGARE  ·  %s hastened"):format(S.HASTE_COST, S.SPELLS[d.id].name), AMBER)
end
FX.denied = function(d)
	showToast(d.why or "Can't cast that now.", RED)
end
FX.mist = function(d)
	local col, col2 = d.color, d.color2 or Color3.fromRGB(205, 232, 248)
	local holder = anchoredPart({ Size = Vector3.new(d.radius * 1.8, 1, d.radius * 1.8), Transparency = 1, CFrame = CFrame.new(d.pos + Vector3.new(0, 1.5, 0)) })
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/smoke_main.dds"
	pe.Color = ColorSequence.new(d.skinId and col or Color3.fromRGB(205, 232, 248), col2)
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 5.2), NumberSequenceKeypoint.new(1, 9.5) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.48), NumberSequenceKeypoint.new(1, 1) })
	pe.Lifetime = NumberRange.new(1.5, 2.5); pe.Speed = NumberRange.new(1.2, 3.2)
	pe.Shape = Enum.ParticleEmitterShape.Box; pe.Rate = 55; pe.Parent = holder
	local glint = emitter(holder, col, { Shape = Enum.ParticleEmitterShape.Box, Rate = 24, Speed = NumberRange.new(1, 3), Lifetime = NumberRange.new(0.8, 1.5), Size = NumberSequence.new(0.45, 0.05) })
	glint.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	dualRing(d.pos, col, col2, d.radius, 0.78)
	playSkinOr(d.pos, S.SOUNDS.water, 0.85, 1.05, nil, d.sfx, "cast")
	sound(S.SOUNDS.wind, d.pos, 0.55, 0.88)
	task.delay(math.max(0.5, (d.t or 6) - 0.5), function() pe.Enabled = false; glint.Enabled = false; Debris:AddItem(holder, 2.8) end)
end
FX.hail = function(d)
	local col, col2 = d.color, d.color2 or Color3.new(1, 1, 1)
	dualRing(d.pos, col, col2, d.radius, 0.65)
	-- Overhead storm halo ring
	ring(d.pos + Vector3.new(0, 15.5, 0), col, d.radius * 0.9, (d.t or 3.2))
	local holder = anchoredPart({ Size = Vector3.new(d.radius * 1.6, 1, d.radius * 1.6), Transparency = 1, CFrame = CFrame.new(d.pos + Vector3.new(0, 16, 0)) })
	local pe = emitter(holder, col, { Color = ColorSequence.new(d.coreColor or Color3.new(1, 1, 1), col2), Rate = 135, Speed = NumberRange.new(30, 46), Lifetime = NumberRange.new(0.42, 0.62),
		Size = NumberSequence.new(1.0, 0.2), EmissionDirection = Enum.NormalId.Bottom, Shape = Enum.ParticleEmitterShape.Box, SpreadAngle = Vector2.new(8, 8) })
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	playSkinOr(d.pos, S.SOUNDS.crack, 0.88, 1.55, nil, d.sfx, "cast")
	sound(S.SOUNDS.steelRing, d.pos, 0.55, 1.75)
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < (d.t or 3.2) do
			local ang = math.random() * math.pi * 2
			local rr = math.random() * d.radius * 0.75
			local hitP = d.pos + Vector3.new(math.cos(ang) * rr, 0.2, math.sin(ang) * rr)
			ring(hitP, col, 2.6, 0.28)
			sparkBurst(hitP + Vector3.new(0, 0.5, 0), col, col2, 8, 12, 0.35)
			sound(S.SOUNDS.crack, hitP, 0.42, 1.5 + math.random() * 0.35)
			task.wait(0.45)
		end
	end)
	task.delay(d.t or 3.2, function() pe.Enabled = false; Debris:AddItem(holder, 1.2) end)
end
FX.mirror = function(d)
	local col, col2 = d.color, d.color2 or Color3.new(1, 1, 1)
	dualRing(d.pos, col, col2, d.radius, 0.9)
	flash(d.pos + Vector3.new(0, 0.8, 0), col, d.radius * 0.65, 0.48)
	sparkBurst(d.pos + Vector3.new(0, 0.6, 0), col, d.coreColor or col2, 28, 16, 0.48)
	playSkinOr(d.pos, S.SOUNDS.chime, 0.88, 1.22, nil, d.sfx, "cast")
	sound(S.SOUNDS.ward, d.pos, 0.65, 1.15)
end
FX.mirrorPulse = function(d)
	local col, col2 = d.color, d.color2 or Color3.new(1, 1, 1)
	dualRing(d.pos, col, col2, d.radius or 9, 0.65)
	sparkBurst(d.pos + Vector3.new(0, 0.8, 0), col, col2, 16, 14, 0.4)
	playSkinOr(d.pos, S.SOUNDS.chime, 0.45, 1.38, nil, d.sfx, "burst")
end
FX.serpent = function(d)
	local col, col2 = d.color, d.color2 or Color3.new(1, 1, 1)
	local dir = d.dir or Vector3.new(0, 0, -1)
	local L = d.length or 34
	dualRing(d.pos, col, col2, 7.5, 0.55)
	playSkinOr(d.pos, S.SOUNDS.water, 1.0, 0.95, nil, d.sfx, "cast")
	sound(S.SOUNDS.beam, d.pos, 0.85, 1.2)
	shake(d.pos, 0.68, 0.5)
	-- Surging dragon wake rings & spray bursts marching down the road!
	task.spawn(function()
		for s = 1, 8 do
			local p = d.pos + dir * (L * (s / 8))
			ring(p, col, 4.8 + s * 0.35, 0.45)
			sparkBurst(p + Vector3.new(0, 1.4, 0), col, col2, 14, 18, 0.5)
			if s == 4 or s == 8 then sound(S.SOUNDS.earthSlam, p, 0.55, 1.25) end
			task.wait(0.075)
		end
	end)
end
FX.blades = function(d)
	local from, col, col2 = d.from, d.color, d.color2 or Color3.new(1, 1, 1)
	playSkinOr(from, S.SOUNDS.blade, 0.92, 1.35, nil, d.sfx, "cast")
	sound(S.SOUNDS.steelRing, from, 0.68, 1.62)
	local src = Assets:FindFirstChild("SK_Yaiba")
	for _, dst in ipairs(d.targets or {}) do
		local dist = (dst - from).Magnitude
		local t = math.clamp(dist / 135, 0.06, 0.45)
		local p = anchoredPart({ Size = Vector3.new(0.22, 0.22, 2.6), Material = Enum.Material.Neon, Color = col, CFrame = CFrame.lookAt(from, dst) })
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Position, a1.Position = Vector3.new(0, 0.22, 0), Vector3.new(0, -0.22, 0)
		a0.Parent, a1.Parent = p, p
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = a0, a1
		tr.Color = ColorSequence.new(d.coreColor or Color3.new(1, 1, 1), col2)
		tr.LightEmission = 1; tr.Lifetime = 0.16; tr.Transparency = NumberSequence.new(0.1, 1); tr.Parent = p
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
			flash(dst, col, 2.6, 0.2)
			sparkBurst(dst, col, col2, 12, 20, 0.35)
		end)
		Debris:AddItem(p, t + 0.22)
	end
end
FX.lightning = function(d)
	local pts = d.points or {}
	if #pts < 2 then return end
	local col, col2 = d.color, d.color2 or Color3.new(1, 1, 1)
	local coreCol = d.coreColor or Color3.new(1, 1, 1)
	playSkinOr(pts[2], S.SOUNDS.thunder, 1.15, 1.05, nil, d.sfx, "cast")
	sound(S.SOUNDS.electric, pts[2], 0.85, 1.18)
	shake(pts[2], 0.95, 0.45)
	dualRing(pts[2] - Vector3.new(0, 1.2, 0), col, col2, 11, 0.52)
	pillar(pts[2] - Vector3.new(0, 1.5, 0), col, coreCol, 2.4, 28, 0.32)
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local segs = 6
		local prev = a
		for k = 1, segs do
			local frac = k / segs
			local nxt = a:Lerp(b, frac) + (k < segs and Vector3.new((math.random() - 0.5) * 2.5, (math.random() - 0.5) * 1.6, (math.random() - 0.5) * 2.5) or Vector3.zero)
			local len = math.max(0.2, (nxt - prev).Magnitude)
			local cf = CFrame.lookAt((prev + nxt) / 2, nxt)
			local boltOuter = anchoredPart({ Size = Vector3.new(0.46, 0.46, len), Material = Enum.Material.Neon, Color = col, Transparency = 0.25, CFrame = cf })
			local boltCore = anchoredPart({ Size = Vector3.new(0.16, 0.16, len), Material = Enum.Material.Neon, Color = coreCol, Transparency = 0, CFrame = cf })
			TweenService:Create(boltOuter, TweenInfo.new(0.36, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 1, Size = Vector3.new(0.05, 0.05, len) }):Play()
			TweenService:Create(boltCore, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 1 }):Play()
			Debris:AddItem(boltOuter, 0.4); Debris:AddItem(boltCore, 0.32)
			prev = nxt
		end
		flash(b, col, 6.2, 0.3)
		sparkBurst(b, col, col2, 22, 26, 0.55)
	end
end
FX.chains = function(d)
	local col, col2 = d.color, d.color2 or Color3.fromRGB(255, 220, 140)
	dualRing(d.pos, col, col2, d.radius, 0.62)
	flash(d.pos + Vector3.new(0, 1.2, 0), col, d.radius * 0.6, 0.38)
	sparkBurst(d.pos + Vector3.new(0, 1.2, 0), col, col2, 30, 22, 0.5)
	playSkinOr(d.pos, S.SOUNDS.chain, 0.95, 0.88, nil, d.sfx, "cast")
	sound(S.SOUNDS.steelRing, d.pos, 0.72, 0.78)
	shake(d.pos, 0.52, 0.35)
end
FX.greatsword = function(d)
	local col, col2 = d.color, d.color2 or Color3.fromRGB(255, 240, 180)
	pillar(d.pos, col, d.coreColor or col2, d.radius * 0.55, 36, 0.65)
	dualRing(d.pos, col, col2, d.radius * 1.25, 0.72)
	flash(d.pos + Vector3.new(0, 2.5, 0), col, d.radius * 1.05, 0.45)
	dust(CFrame.new(d.pos + Vector3.new(0, 0.6, 0)), Vector3.new(d.radius, 1.2, d.radius), 60)
	sparkBurst(d.pos + Vector3.new(0, 2.0, 0), col, d.coreColor or col2, 58, 38, 0.75)
	playSkinOr(d.pos, S.SOUNDS.celestial, 1.05, 0.92, nil, d.sfx, "cast")
	sound(S.SOUNDS.earthSlam, d.pos, 1.15, 0.62)
	shake(d.pos, 1.25, 0.7)
end
FX.yomi = function(d)
	local col, col2 = d.color, d.color2 or Color3.fromRGB(120, 32, 190)
	if d.phase == "arm" then
		dualRing(d.pos, col, col2, d.radius, 1.02)
		-- Inward pulling forbidden energy wisps during 1s arming!
		local holder = anchoredPart({ Size = Vector3.one * 0.4, Transparency = 1, CFrame = CFrame.new(d.pos + Vector3.new(0, 1.8, 0)) })
		local pe = emitter(holder, col, { Color = ColorSequence.new(d.coreColor or Color3.new(1, 1, 1), col2), Rate = 90, Speed = NumberRange.new(-14, -8), Lifetime = NumberRange.new(0.45, 0.75), Size = NumberSequence.new(1.2, 0.15) })
		Debris:AddItem(holder, 1.15)
		task.delay(0.95, function() pe.Enabled = false end)
		playSkinOr(d.pos, S.SOUNDS.voidHum, 0.95, 0.85, nil, d.sfx, "cast")
		sound(S.SOUNDS.ward, d.pos, 0.75, 0.36)
	else
		pillar(d.pos, col, d.coreColor or col2, d.radius * 0.72, 34, 0.72)
		flash(d.pos + Vector3.new(0, 2, 0), col, d.radius * 1.55, 0.5)
		dualRing(d.pos, col, col2, d.radius * 1.4, 0.78)
		task.delay(0.12, function() ring(d.pos + Vector3.new(0, 0.3, 0), d.coreColor or col, d.radius * 1.1, 0.55) end)
		local holder = anchoredPart({ Size = Vector3.one * 0.3, Transparency = 1, CFrame = CFrame.new(d.pos + Vector3.new(0, 1.5, 0)) })
		emitter(holder, col, { Color = ColorSequence.new(d.coreColor or Color3.new(1, 1, 1), col2), Speed = NumberRange.new(16, 38), Size = NumberSequence.new(3.2, 0.2), Lifetime = NumberRange.new(0.45, 0.95) }):Emit(72)
		sparkBurst(d.pos + Vector3.new(0, 2, 0), col, d.coreColor or col2, 65, 42, 0.8)
		Debris:AddItem(holder, 1.5)
		playSkinOr(d.pos, S.SOUNDS.taiko, 1.2, 0.82, nil, d.sfx, "burst")
		sound(S.SOUNDS.thunderLow, d.pos, 1.05, 0.78)
		shake(d.pos, 1.4, 0.75)
	end
end
FX.crow = function(d)
	local col, col2 = d.color, d.color2 or Color3.fromRGB(255, 160, 180)
	flash(d.pos, col, 3.6, 0.28)
	ring(d.pos, col, 4.5, 0.35)
	sparkBurst(d.pos, col, col2, 24, 22, 0.48)
	playSkinOr(d.pos, S.SOUNDS.wind, 0.88, 1.38, nil, d.sfx, "cast")
	sound(S.SOUNDS.blade, d.pos, 0.62, 1.48)
end
FX.crowHit = function(d)
	local col, col2 = d.color, d.color2 or Color3.new(1, 1, 1)
	flash(d.pos, col, 3.8, 0.22)
	sparkBurst(d.pos, col, col2, 16, 20, 0.4)
	playSkinOr(d.pos, S.SOUNDS.blade, 0.65, 1.65, nil, d.sfx, "burst")
	-- Glowing vitality siphon orb streaking back to caster!
	local cRoot = casterRoot(d.caster)
	if cRoot then
		local orb = anchoredPart({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.55, Material = Enum.Material.Neon, Color = col, CFrame = CFrame.new(d.pos) })
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Position, a1.Position = Vector3.new(0, 0.25, 0), Vector3.new(0, -0.25, 0)
		a0.Parent, a1.Parent = orb, orb
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = a0, a1
		tr.Color = ColorSequence.new(col, col2); tr.LightEmission = 1; tr.Lifetime = 0.22; tr.Transparency = NumberSequence.new(0.1, 1); tr.Parent = orb
		task.spawn(function()
			local t0 = os.clock()
			while os.clock() - t0 < 0.35 and cRoot.Parent do
				local a = math.clamp((os.clock() - t0) / 0.35, 0, 1)
				orb.CFrame = CFrame.new(d.pos:Lerp(cRoot.Position, a) + Vector3.new(0, math.sin(a * math.pi) * 2.5, 0))
				RunService.RenderStepped:Wait()
			end
			orb.Transparency = 1; Debris:AddItem(orb, 0.25)
		end)
	end
end

-- =========================================================================
-- CINEMATIC CAST ANIMATION (Levitation, R6/R15 Seal Pose, Magic Circle,
-- Letterbox Bars, Kanji Cut-In, Camera FOV Pull & Atmospheric Flash!)
-- =========================================================================
FX.cinematic = function(d)
	local caster = d.caster
	local spellId = d.spell or d.id
	local sp = S.SPELLS[spellId]
	local col = d.color or (sp and sp.color) or AMBER
	local col2 = d.color2 or col
	local coreCol = d.coreColor or Color3.new(1, 1, 1)
	local dur = math.clamp(tonumber(d.duration) or 0.95, 0.55, 1.5)
	local isMythic = (sp and sp.gachaRarity == "Mythic")

	local char = caster and caster.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local torso = char and (char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso"))

	-- 1) World-space rotating Onmyodo Magic Circle & rising elemental aura around caster (visible to whole squad!)
	if root then
		local footPos = root.Position - Vector3.new(0, 2.8, 0)
		dualRing(footPos, col, col2, isMythic and 11 or 8, dur)
		pillar(footPos, col, coreCol, isMythic and 3.6 or 2.4, isMythic and 22 or 14, dur * 0.85)
		sparkBurst(root.Position, col, coreCol, isMythic and 46 or 28, 24, dur)
		playSkinOr(root.Position, isMythic and S.SOUNDS.celestial or S.SOUNDS.ward, isMythic and 1.1 or 0.9, isMythic and 0.92 or 1.15, nil, d.sfx, "cast")

		-- Procedural caster levitation + dramatic Kuji-in / Domain arm-seal pose (restores exact rest C0!)
		local rootJoint = root:FindFirstChild("RootJoint") or (char:FindFirstChild("LowerTorso") and char.LowerTorso:FindFirstChild("Root"))
		local rSh = torso and torso:FindFirstChild("Right Shoulder")
		local lSh = torso and torso:FindFirstChild("Left Shoulder")
		local r0 = rootJoint and rootJoint:IsA("Motor6D") and rootJoint.C0 or nil
		local rs0 = rSh and rSh:IsA("Motor6D") and rSh.C0 or nil
		local ls0 = lSh and lSh:IsA("Motor6D") and lSh.C0 or nil
		if r0 or rs0 or ls0 then
			task.spawn(function()
				local t0 = os.clock()
				local liftH = isMythic and 2.5 or 1.35
				local isRaise = (spellId == "Amaterasu" or spellId == "Futsunushi")
				local isSweep = (spellId == "Mizuchi")
				while os.clock() - t0 < dur and char.Parent and root.Parent do
					local u = (os.clock() - t0) / dur
					local env = math.sin(math.clamp(u, 0, 1) * math.pi) ^ 0.7
					if rootJoint and r0 then
						-- R6 RootJoint has Y pointing forward/Z pointing up; use local Z for R6, Y for R15
						local upAxis = (rootJoint.Name == "RootJoint") and Vector3.new(0, 0, liftH * env) or Vector3.new(0, liftH * env, 0)
						rootJoint.C0 = r0 * CFrame.new(upAxis)
					end
					if rSh and rs0 and lSh and ls0 then
						if isRaise then
							rSh.C0 = rs0 * CFrame.Angles(0, 0, math.rad(138 * env))
							lSh.C0 = ls0 * CFrame.Angles(0, 0, math.rad(-138 * env))
						elseif isSweep then
							rSh.C0 = rs0 * CFrame.Angles(math.rad(30 * env), math.rad(55 * env), math.rad(88 * env))
							lSh.C0 = ls0 * CFrame.Angles(math.rad(30 * env), math.rad(-55 * env), math.rad(-88 * env))
						else
							-- Wide forbidden domain / seal arm spread
							rSh.C0 = rs0 * CFrame.Angles(math.rad(-20 * env), math.rad(-35 * env), math.rad(108 * env))
							lSh.C0 = ls0 * CFrame.Angles(math.rad(-20 * env), math.rad(35 * env), math.rad(-108 * env))
						end
					end
					RunService.RenderStepped:Wait()
				end
				if rootJoint and rootJoint.Parent and r0 then rootJoint.C0 = r0 end
				if rSh and rSh.Parent and rs0 then rSh.C0 = rs0 end
				if lSh and lSh.Parent and ls0 then lSh.C0 = ls0 end
			end)
		end
	end

	-- 2) Dramatic Local Cinema Cut-In (Caster screen only: Letterbox + Kanji Calligraphy + FOV Pull + Color Flash!)
	if caster == player and sp then
		cineTok += 1
		local tok = cineTok
		cineLineT.BackgroundColor3 = col
		cineLineB.BackgroundColor3 = col
		cineTagL.TextColor3 = col
		cineTagL.Text = isMythic and "\u{2605}  FORBIDDEN ONMYO RITE  \u{2605}" or "COVERT ONMYO ART"
		cineTitleL.Text = (sp.glyph or "") .. "   " .. sp.name
		cineJpL.Text = sp.jp or ""
		cineWrap.Visible = true
		cineWrap.BackgroundTransparency = 0.22
		cineLineT.BackgroundTransparency = 0.1
		cineLineB.BackgroundTransparency = 0.1
		cineTagL.TextTransparency = 0
		cineTitleL.TextTransparency = 0
		cineJpL.TextTransparency = 0
		cineScale.Scale = 1.28
		TweenService:Create(cineScale, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()

		local barH = isMythic and 46 or 28
		TweenService:Create(barTop, TweenInfo.new(0.22, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = UDim2.new(1, 0, 0, barH) }):Play()
		TweenService:Create(barBot, TweenInfo.new(0.22, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = UDim2.new(1, 0, 0, barH) }):Play()

		-- Atmospheric ColorCorrection tint flash
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "SpellCineCC"
		cc.TintColor = Color3.new(1, 1, 1):Lerp(col, isMythic and 0.42 or 0.24)
		cc.Contrast = isMythic and 0.24 or 0.12
		cc.Saturation = isMythic and 0.28 or 0.12
		cc.Brightness = isMythic and -0.06 or 0.02
		cc.Parent = Lighting
		Debris:AddItem(cc, dur + 0.5)

		-- Dramatic Camera FOV pull-in during charge -> snap wide on release (respects ADS!)
		local cam = workspace.CurrentCamera
		if cam and not _G.IS_ADS then
			local baseFov = cam.FieldOfView
			TweenService:Create(cam, TweenInfo.new(dur * 0.72, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FieldOfView = baseFov - (isMythic and 9.5 or 5.5) }):Play()
			task.delay(dur * 0.78, function()
				if cam and not _G.IS_ADS then
					TweenService:Create(cam, TweenInfo.new(0.14, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { FieldOfView = baseFov + (isMythic and 4.5 or 2.5) }):Play()
					task.delay(0.16, function()
						if cam and not _G.IS_ADS then
							TweenService:Create(cam, TweenInfo.new(0.32, Enum.EasingStyle.Quad), { FieldOfView = baseFov }):Play()
						end
					end)
				end
			end)
		end

		task.delay(dur * 0.78, function()
			if cc and cc.Parent then
				TweenService:Create(cc, TweenInfo.new(0.38, Enum.EasingStyle.Quad), { TintColor = Color3.new(1, 1, 1), Contrast = 0, Saturation = 0, Brightness = 0 }):Play()
			end
			if cineTok ~= tok then return end
			TweenService:Create(barTop, TweenInfo.new(0.32, Enum.EasingStyle.Quad), { Size = UDim2.new(1, 0, 0, 0) }):Play()
			TweenService:Create(barBot, TweenInfo.new(0.32, Enum.EasingStyle.Quad), { Size = UDim2.new(1, 0, 0, 0) }):Play()
			TweenService:Create(cineWrap, TweenInfo.new(0.32), { BackgroundTransparency = 1 }):Play()
			TweenService:Create(cineLineT, TweenInfo.new(0.32), { BackgroundTransparency = 1 }):Play()
			TweenService:Create(cineLineB, TweenInfo.new(0.32), { BackgroundTransparency = 1 }):Play()
			TweenService:Create(cineTagL, TweenInfo.new(0.32), { TextTransparency = 1 }):Play()
			TweenService:Create(cineTitleL, TweenInfo.new(0.32), { TextTransparency = 1 }):Play()
			TweenService:Create(cineJpL, TweenInfo.new(0.32), { TextTransparency = 1 }):Play()
			task.delay(0.36, function() if cineTok == tok then cineWrap.Visible = false end end)
		end)
	end
end

-- ★ 0.5% MYTHIC FORBIDDEN VFX: AMATERASU (Solar Eclipse Halo + Heaven-Splitting Sunfire Pillar)
FX.amaterasu = function(d)
	local col = d.color or Color3.fromRGB(255, 214, 72)
	local col2 = d.color2 or Color3.fromRGB(255, 118, 32)
	local coreCol = d.coreColor or Color3.fromRGB(255, 255, 240)
	local r = d.radius or 16
	if d.phase == "charge" then
		-- Sky Solar Halo + targeting seal + converging golden spears
		dualRing(d.pos + Vector3.new(0, 24, 0), col, coreCol, r * 1.45, 1.0)
		dualRing(d.pos, col, col2, r, 0.98)
		flash(d.pos + Vector3.new(0, 24, 0), col, 22, 0.9)
		for k = 1, 6 do
			local a = (k - 1) * (math.pi * 2 / 6)
			local skyP = d.pos + Vector3.new(math.cos(a) * r * 0.85, 26, math.sin(a) * r * 0.85)
			local ray = anchoredPart({ Size = Vector3.new(0.38, 0.38, 28), Material = Enum.Material.Neon, Color = coreCol, Transparency = 0.25, CFrame = CFrame.lookAt(skyP:Lerp(d.pos, 0.5), d.pos) })
			TweenService:Create(ray, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.lookAt(d.pos + Vector3.new(0, 12, 0), d.pos), Size = Vector3.new(0.9, 0.9, 26), Transparency = 0.85 }):Play()
			Debris:AddItem(ray, 0.96)
		end
		playSkinOr(d.pos, S.SOUNDS.celestial, 1.15, 1.12, nil, d.sfx, "cast")
		sound(S.SOUNDS.chime, d.pos, 0.9, 0.85)
	else
		-- Colossal 3-Layer Sunfire Heaven Pillar!
		pillar(d.pos, col2, col, r * 1.15, 82, 1.15)
		pillar(d.pos, col, coreCol, r * 0.62, 86, 0.95)
		flash(d.pos + Vector3.new(0, 4, 0), coreCol, r * 1.9, 0.65)
		dualRing(d.pos, col, col2, r * 1.65, 0.95)
		task.delay(0.14, function() dualRing(d.pos + Vector3.new(0, 0.5, 0), coreCol, col, r * 1.35, 0.78) end)
		local holder = anchoredPart({ Size = Vector3.new(r * 1.2, 1, r * 1.2), Transparency = 1, CFrame = CFrame.new(d.pos + Vector3.new(0, 2, 0)) })
		local pe = emitter(holder, col, { Color = ColorSequence.new(coreCol, col2), Shape = Enum.ParticleEmitterShape.Box, Speed = NumberRange.new(14, 38), Size = NumberSequence.new(2.8, 0.2), Lifetime = NumberRange.new(0.6, 1.35), Acceleration = Vector3.new(0, 22, 0) })
		pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		pe:Emit(95)
		sparkBurst(d.pos + Vector3.new(0, 3, 0), col, coreCol, 80, 46, 0.95)
		Debris:AddItem(holder, 1.8)
		playSkinOr(d.pos, S.SOUNDS.thunderLow, 1.25, 0.78, nil, d.sfx, "burst")
		sound(S.SOUNDS.earthSlam, d.pos, 1.2, 0.62)
		sound(S.SOUNDS.ward, d.pos, 0.95, 1.15)
		shake(d.pos, 1.55, 0.85)
	end
end

-- ★ 0.5% MYTHIC FORBIDDEN VFX: TSUKUYOMI (Blood-Moon Time-Stop Domain + Crescent X-Slashes + Shatter)
FX.tsukuyomi = function(d)
	local col = d.color or Color3.fromRGB(238, 42, 102)
	local col2 = d.color2 or Color3.fromRGB(108, 44, 215)
	local coreCol = d.coreColor or Color3.fromRGB(255, 224, 238)
	local r = d.radius or 22
	if d.phase == "open" then
		local dur = d.duration or 4.2
		-- Expanding crimson-indigo Blood-Moon Domain Dome!
		local dome = anchoredPart({ Shape = Enum.PartType.Ball, Size = Vector3.one * 3, Material = Enum.Material.ForceField, Color = col, Transparency = 0.25, CFrame = CFrame.new(d.pos) })
		TweenService:Create(dome, TweenInfo.new(0.45, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = Vector3.one * (r * 2) }):Play()
		local rim = anchoredPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 3, 3), Material = Enum.Material.Neon, Color = col2, Transparency = 0.25, CFrame = CFrame.new(d.pos + Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, 0, math.pi * 0.5) })
		TweenService:Create(rim, TweenInfo.new(0.45, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = Vector3.new(0.35, r * 2.02, r * 2.02) }):Play()
		dualRing(d.pos, col, col2, r * 1.15, 0.85)
		flash(d.pos + Vector3.new(0, 6, 0), col, r * 1.1, 0.55)
		playSkinOr(d.pos, S.SOUNDS.ward, 1.15, 0.42, nil, d.sfx, "cast")
		sound(S.SOUNDS.thunderLow, d.pos, 0.9, 0.65)
		shake(d.pos, 0.95, 0.55)
		task.delay(math.max(0.4, dur - 0.15), function()
			if dome.Parent then TweenService:Create(dome, TweenInfo.new(0.28), { Transparency = 1, Size = Vector3.one * (r * 2.35) }):Play() end
			if rim.Parent then TweenService:Create(rim, TweenInfo.new(0.28), { Transparency = 1 }):Play() end
			Debris:AddItem(dome, 0.35); Debris:AddItem(rim, 0.35)
		end)
	elseif d.phase == "slash" then
		local pts = d.targets or {}
		-- Always draw dramatic domain air-slashes plus direct slashes across every frozen target!
		local drawPts = {}
		for _, p in ipairs(pts) do table.insert(drawPts, p) end
		for k = 1, math.max(3, 5 - #drawPts) do
			local a = math.random() * math.pi * 2
			local rr = math.random() * r * 0.72
			table.insert(drawPts, d.pos + Vector3.new(math.cos(a) * rr, 2.5 + math.random() * 6, math.sin(a) * rr))
		end
		for idx, pt in ipairs(drawPts) do
			if idx > 10 then break end
			local yaw = math.random() * math.pi * 2
			for sgn = -1, 1, 2 do
				local slash = anchoredPart({
					Size = Vector3.new(0.24, 0.55, 11.5), Material = Enum.Material.Neon,
					Color = sgn == 1 and col or coreCol, Transparency = 0.05,
					CFrame = CFrame.new(pt) * CFrame.Angles(0, yaw, math.rad(42 * sgn)),
				})
				TweenService:Create(slash, TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Size = Vector3.new(0.05, 0.08, 17), Transparency = 1,
				}):Play()
				Debris:AddItem(slash, 0.3)
			end
			sparkBurst(pt, col, coreCol, 12, 24, 0.35)
		end
		playSkinOr(d.pos, S.SOUNDS.bladeHeavy, 0.95, 1.18 + math.random() * 0.25, nil, d.sfx, "burst")
		sound(S.SOUNDS.blade, d.pos, 0.75, 1.45)
	else
		-- Domain Shatter Finale!
		pillar(d.pos, col, coreCol, r * 0.55, 42, 0.75)
		flash(d.pos + Vector3.new(0, 3, 0), coreCol, r * 1.5, 0.5)
		dualRing(d.pos, col, col2, r * 1.45, 0.85)
		sparkBurst(d.pos + Vector3.new(0, 3, 0), col, col2, 85, 48, 0.9)
		sound(S.SOUNDS.thunderLow, d.pos, 1.2, 0.72)
		sound(S.SOUNDS.crack, d.pos, 1.05, 0.88)
		shake(d.pos, 1.45, 0.8)
	end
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

