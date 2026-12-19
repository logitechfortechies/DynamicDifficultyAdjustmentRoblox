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

local row = K.frame(gui, { Name = "Spells", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -22),
	Size = UDim2.fromOffset(10, 134), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1 })
K.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Bottom,
	Padding = UDim.new(0, 14), SortOrder = Enum.SortOrder.LayoutOrder, Parent = row })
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

local function panel(parent, w, accent, h)
	local card = K.frame(parent, { Size = UDim2.fromOffset(w, h or w), BackgroundColor3 = C.PANEL, BackgroundTransparency = 0.18, ClipsDescendants = true })
	local stroke = K.stroke(card, C.LINE, 0.45, 1.5)
	if accent then
		K.frame(card, { Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = accent, BackgroundTransparency = 0.1, ZIndex = 7 })
	end
	return card, stroke
end

-- Kegare held
local kegHolder = K.frame(row, { Size = UDim2.fromOffset(58, 114), BackgroundTransparency = 1, LayoutOrder = 0 })
local kegBox = panel(kegHolder, 58, Color3.fromRGB(150, 110, 200), 78)
K.text(kegBox, "穢", { font = K.oswald(Enum.FontWeight.Bold), size = 26, color = C.SOFT, x = Enum.TextXAlignment.Center,
	sz = UDim2.new(1, 0, 0, 32), pos = UDim2.fromOffset(0, 10) })
local kegCount = K.text(kegBox, "0", { font = K.oswald(Enum.FontWeight.Bold), size = 20, color = C.AMBER, x = Enum.TextXAlignment.Center,
	sz = UDim2.new(1, 0, 0, 24), pos = UDim2.fromOffset(0, 44) })
K.text(kegHolder, "KEGARE", { font = K.oswald(Enum.FontWeight.Medium), size = 13, color = C.BONE, x = Enum.TextXAlignment.Center,
	sz = UDim2.new(1, 20, 0, 15), pos = UDim2.fromOffset(-10, 81) })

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
	local w = big and 64 or 54
	local h = big and 94 or 78
	local accent = cardAccentFor(id)
	local cardImg = S.cardImage and S.cardImage(id) or nil
	local isMythic = S.isMythicCard and S.isMythicCard(id) or false
	local holder = K.frame(row, { Size = UDim2.fromOffset(w, h + 38), BackgroundTransparency = 1, LayoutOrder = order })
	table.insert(cardHolders, holder)
	local card, stroke = panel(holder, w, accent, h)
	local artImg = nil
	if cardImg then
		artImg = Instance.new("ImageLabel")
		artImg.Name = "TarotArt"
		artImg.Size = UDim2.fromScale(1, 1)
		artImg.BackgroundTransparency = 1
		artImg.Image = cardImg
		artImg.ScaleType = Enum.ScaleType.Crop
		artImg.ZIndex = 1
		artImg.Parent = card
	end
	local glyph = K.text(card, cardImg and "" or sp.glyph, { font = K.oswald(Enum.FontWeight.Bold), size = big and 36 or 30, color = C.BONE,
		x = Enum.TextXAlignment.Center, sz = UDim2.fromScale(1, 1), z = 2 })
	local shade = K.frame(card, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0),
		BackgroundColor3 = C.INK, BackgroundTransparency = 0.25, ZIndex = 3 })
	local cd = K.text(card, "", { font = K.oswald(Enum.FontWeight.Bold), size = big and 22 or 19, color = C.BONE,
		x = Enum.TextXAlignment.Center, sz = UDim2.fromScale(1, 1), z = 4 })
	cd.TextStrokeTransparency = 0.35
	local hold = K.frame(card, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(0, 0, 0, 3),
		BackgroundColor3 = C.AMBER, ZIndex = 6 })
	keycap(holder, keyLabel)
	K.text(holder, sp.name, { font = K.oswald(Enum.FontWeight.Medium), size = 12, color = isMythic and C.AMBER or C.BONE, x = Enum.TextXAlignment.Center,
		sz = UDim2.new(1, 24, 0, 15), pos = UDim2.new(0, -12, 0, h + 3) })
	local sub = K.text(holder, "", { font = K.gotham(), size = big and 10 or 11, color = C.DIM, x = Enum.TextXAlignment.Center,
		sz = UDim2.new(1, 24, 0, 14), pos = UDim2.new(0, -12, 0, h + 19) })
	cards[id] = { id = id, sp = sp, card = card, stroke = stroke, glyph = glyph, artImg = artImg, accent = accent, isMythic = isMythic, shade = shade, cd = cd, hold = hold, sub = sub, big = big }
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
local function hudOk()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return nil end
	if char:GetAttribute("Downed") == true or char:GetAttribute("IsGrabbed") == true or player:GetAttribute("IsGrabbed") == true then return nil end
	if not IN_LOBBY and player:GetAttribute("InGame") ~= true and not IS_STUDIO then
		return nil
	end
	return char, hum
end
local function charOk()
	local char, hum = hudOk()
	if not char then return nil end
	if IN_LOBBY then
		if player:GetAttribute("InRing") ~= true and player:GetAttribute("InPvP") ~= true then return nil end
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

-- Build a sculpted 3D Onmyodo Spell Talisman Card stamped with that spell's exact Tarot artwork!
local function make3DSpellCard(spellId, col, col2)
	local isMythic = S.isMythicCard and S.isMythicCard(spellId) or false
	local tpl = Assets:FindFirstChild(isMythic and "SpellCard_Mythic_3D" or "SpellCard_Standard_3D")
		or Assets:FindFirstChild("SpellCard_Standard_3D")
	if not tpl then return nil end
	local card = tpl:Clone()
	local artId = S.cardImage and S.cardImage(spellId) or nil
	local accent = col or (S.SPELLS[spellId] and S.SPELLS[spellId].color) or AMBER
	for _, d in ipairs(card:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
			local ln = d.Name:lower()
			if ln:find("accentstrip") then
				d.Material = Enum.Material.Neon
				d.Color = accent
			elseif ln:find("artface") and artId then
				local sg = d:FindFirstChild("CardArtGui")
				local img = sg and sg:FindFirstChild("Art")
				if img and img:IsA("ImageLabel") then
					img.Image = artId
				end
				local sa = d:FindFirstChildWhichIsA("SurfaceAppearance")
				if sa then pcall(function() sa.ColorMap = artId end) end
			end
		end
	end
	local host = card.PrimaryPart or card:FindFirstChildWhichIsA("BasePart", true)
	if host then
		local pl = Instance.new("PointLight")
		pl.Color = accent
		pl.Range = isMythic and 14 or 10
		pl.Brightness = isMythic and 2.8 or 2.0
		pl.Parent = host
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Position, a1.Position = Vector3.new(0, 0.45, 0), Vector3.new(0, -0.45, 0)
		a0.Parent, a1.Parent = host, host
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = a0, a1
		tr.Color = ColorSequence.new(Color3.new(1, 1, 1), col2 or accent)
		tr.LightEmission = 1
		tr.Lifetime = isMythic and 0.34 or 0.24
		tr.Transparency = NumberSequence.new(0.08, 1)
		tr.Parent = host
	end
	return card, host, isMythic
end

-- Throw the sculpted 3D Talisman Card from the caster's hand toward aimPos (matches Kegare Cup card throw!)
local lastLocalCardAt = 0
local function spawnThrownSpellCard(caster, spellId, targetPos, col, col2)
	local char = caster and caster.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local card, host, isMythic = make3DSpellCard(spellId, col, col2)
	if not card then return end
	card.Parent = localFx
	local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or root
	local holdDur = isMythic and 0.40 or 0.22
	local flyDur  = isMythic and 0.44 or 0.32
	local flyDist = isMythic and 18 or 14
	local startT = os.clock()
	local releasePos = nil
	local endPos = nil
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - startT
		if not card.Parent then conn:Disconnect() return end
		if elapsed < holdDur then
			if hand and hand.Parent then
				local p = elapsed / holdDur
				local lift = isMythic and Vector3.new(0, -0.35 - 0.15 * p, -0.48) or Vector3.new(0, -0.45, -0.38)
				local cf = hand.CFrame * CFrame.new(lift) * CFrame.Angles(math.rad(isMythic and 12 or 18), math.rad(180 + p * 25), 0)
				card:PivotTo(cf)
			end
		else
			if not releasePos then
				releasePos = (hand and hand.Parent and hand.Position) or (root.Position + root.CFrame.LookVector * 1.5 + Vector3.new(0, 0.8, 0))
				local dir = (targetPos and (targetPos - releasePos).Magnitude > 1) and (targetPos - releasePos).Unit or root.CFrame.LookVector
				endPos = releasePos + dir * math.min(flyDist, targetPos and (targetPos - releasePos).Magnitude or flyDist)
			end
			local a = math.clamp((elapsed - holdDur) / flyDur, 0, 1)
			local eased = 1 - (1 - a) * (1 - a)
			local pos = releasePos:Lerp(endPos, eased) + Vector3.new(0, math.sin(a * math.pi) * (isMythic and 1.4 or 0.75), 0)
			local spin = elapsed * (isMythic and 18 or 24)
			local lookCF = CFrame.lookAt(pos, endPos + Vector3.new(0, 0.001, 0))
			card:PivotTo(lookCF * CFrame.Angles(math.rad(-76), spin, math.rad(12)))
			if a >= 1 then
				conn:Disconnect()
				if host then
					local pe = Instance.new("ParticleEmitter")
					pe.Texture = "rbxassetid://6101261905"
					pe.Color = ColorSequence.new(Color3.new(1, 1, 1), col or AMBER)
					pe.LightEmission = 1
					pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, isMythic and 0.65 or 0.45), NumberSequenceKeypoint.new(1, 0) })
					pe.Transparency = NumberSequence.new(0, 1)
					pe.Lifetime = NumberRange.new(0.22, 0.45)
					pe.Speed = NumberRange.new(6, 16)
					pe.SpreadAngle = Vector2.new(180, 180)
					pe.Rate = 0
					pe.Parent = host
					pe:Emit(isMythic and 24 or 14)
				end
				for _, d in ipairs(card:GetDescendants()) do
					if d:IsA("BasePart") then d.Transparency = 1
					elseif d:IsA("SurfaceGui") then d.Enabled = false
					elseif d:IsA("PointLight") then d.Brightness = 0 end
				end
				Debris:AddItem(card, 0.55)
			end
		end
	end)
end

local throwTracks, throwChar = {}, nil
local function playCastPose(spellId, hideFor)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	local isMythic = S.isMythicCard and S.isMythicCard(spellId) or false
	local key = isMythic and "mythic" or "standard"
	if throwChar ~= char then
		throwChar, throwTracks = char, {}
		local rigKey = (hum.RigType == Enum.HumanoidRigType.R15) and "R15" or "R6"
		local animSet = S.CARD_ANIMS and S.CARD_ANIMS[rigKey]
		local animator = hum:FindFirstChildOfClass("Animator")
		if animator then
			for _, k in ipairs({ "standard", "mythic" }) do
				local id = (animSet and animSet[k]) or (AnimIds["Player/Throw"] and (type(AnimIds["Player/Throw"]) == "table" and AnimIds["Player/Throw"].id or AnimIds["Player/Throw"]))
				if id then
					local a = Instance.new("Animation")
					a.AnimationId = id
					local ok, tr = pcall(function() return animator:LoadAnimation(a) end)
					if ok and tr then
						tr.Priority = (k == "mythic") and Enum.AnimationPriority.Action3 or Enum.AnimationPriority.Action2
						tr.Looped = false
						throwTracks[k] = tr
					end
				end
			end
		end
	end
	if _G.CancelWeaponActions then pcall(_G.CancelWeaponActions) end
	if _G.HideEquippedWeapon then pcall(_G.HideEquippedWeapon) end
	local tr = throwTracks[key] or throwTracks.standard
	if tr then tr:Play(0.05) end
	task.delay(hideFor or (isMythic and 1.05 or 0.68), function()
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
	if menusOpen() then return end
	if not charOk() then
		if IN_LOBBY and hudOk() then
			showToast("Step into the Sparring Ring or PvP Arena to cast spells", AMBER)
		end
		return
	end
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
	local aim = aimPoint()
	castRemote:FireServer("cast", id, aim)
	local hideT = sp.ultimate and (st.charge + st.duration) or (sp.cinematic and 1.15 or 0.68)
	playCastPose(id, hideT)
	lastLocalCardAt = os.clock()
	spawnThrownSpellCard(player, id, aim, cardAccentFor(id), sp.color)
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
	local char = hudOk()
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
		if c.artImg then
			c.artImg.ImageColor3 = (lv <= 0 or cooling) and Color3.fromRGB(130, 130, 140) or Color3.new(1, 1, 1)
			c.artImg.ImageTransparency = (lv <= 0) and 0.45 or 0
		end
		c.stroke.Color = cooling and C.LINE or (c.isMythic and C.AMBER or (c.accent or C.BONE))
		c.stroke.Transparency = cooling and 0.6 or 0.22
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
local SoundService = game:GetService("SoundService")

local function getMasterGroup()
	local g = SoundService:FindFirstChild("TLN_Master")
	if g and g:IsA("SoundGroup") then return g end
	return nil
end

-- Spatial SFX with TLN_Master routing, micro-pitch variation, smooth fade-out & optional DSP
local function sound(id, pos, vol, pitch, parent, opts)
	if not id or id == "" then return nil end
	opts = opts or {}
	local holder = parent
	local maxDur = opts.maxDur
	local cleanupDur = maxDur and (maxDur + 0.35) or (opts.life or 6.5)
	if not holder then
		holder = Instance.new("Part")
		holder.Anchored, holder.CanCollide, holder.CanQuery, holder.CanTouch = true, false, false, false
		holder.Transparency = 1
		holder.Size = Vector3.one * 0.2
		holder.CFrame = CFrame.new(pos)
		holder.Parent = localFx
		Debris:AddItem(holder, cleanupDur)
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = vol or 0.8
	local jitter = opts.noJitter and 1 or (0.96 + math.random() * 0.08)
	s.PlaybackSpeed = math.clamp((pitch or 1) * jitter, 0.25, 3.0)
	s.RollOffMaxDistance = opts.maxDist or 280
	s.RollOffMinDistance = opts.minDist or 14
	s.SoundGroup = getMasterGroup()
	if opts.reverb then
		local rev = Instance.new("ReverbSoundEffect")
		rev.DecayTime = opts.reverbDecay or 2.2
		rev.Density = 0.82
		rev.Diffusion = 0.88
		rev.WetLevel = opts.reverbWet or -4
		rev.DryLevel = 0
		rev.Parent = s
	end
	if opts.bass then
		local eq = Instance.new("EqualizerSoundEffect")
		eq.LowGain = 5
		eq.MidGain = 1
		eq.HighGain = -1
		eq.Parent = s
	end
	if opts.crisp then
		local eq = Instance.new("EqualizerSoundEffect")
		eq.LowGain = -2
		eq.MidGain = 2
		eq.HighGain = 4
		eq.Parent = s
	end
	s.Parent = holder
	pcall(function() s:Play() end)
	if maxDur and maxDur > 0.2 then
		local fadeT = math.min(0.32, maxDur * 0.35)
		task.delay(math.max(0.05, maxDur - fadeT), function()
			if s and s.Parent then
				TweenService:Create(s, TweenInfo.new(fadeT, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Volume = 0 }):Play()
			end
		end)
	end
	Debris:AddItem(s, cleanupDur)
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
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 1) })
	pe.Lifetime = NumberRange.new(0.3, 0.6)
	pe.Rate = 0
	pe.Speed = NumberRange.new(4, 10)
	pe.SpreadAngle = Vector2.new(180, 180)
	for k, v in pairs(props or {}) do pe[k] = v end
	pe.Parent = parent
	return pe
end

-- Subtle distance-attenuated client Bloom / ColorCorrection punch for high-impact spells
local function worldBloomPulse(pos, intensity, tintCol, dur)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local d = (root.Position - pos).Magnitude
	if d > 95 then return end
	local att = math.clamp(1 - d / 95, 0.15, 1)
	local life = dur or 0.48
	local bl = Instance.new("BloomEffect")
	bl.Name = "SpellImpactBloom"
	bl.Intensity = math.clamp((intensity or 0.75) * att, 0.12, 1.25)
	bl.Size = 28
	bl.Threshold = 0.85
	bl.Parent = Lighting
	TweenService:Create(bl, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Intensity = 0, Size = 10 }):Play()
	Debris:AddItem(bl, life + 0.08)
	if tintCol then
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "SpellImpactCC"
		cc.TintColor = Color3.new(1, 1, 1):Lerp(tintCol, 0.22 * att)
		cc.Contrast = 0.12 * att
		cc.Saturation = 0.15 * att
		cc.Parent = Lighting
		TweenService:Create(cc, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			TintColor = Color3.new(1, 1, 1), Contrast = 0, Saturation = 0,
		}):Play()
		Debris:AddItem(cc, life + 0.08)
	end
end

-- Translucent energy shockwave sphere + bright core flash + PointLight
local function flash(pos, color, size, life, coreCol)
	local dur = life or 0.35
	local shell = anchoredPart({
		Shape = Enum.PartType.Ball, Size = Vector3.one * 0.9, CFrame = CFrame.new(pos),
		Material = Enum.Material.ForceField, Color = color, Transparency = 0.15,
	})
	local core = anchoredPart({
		Shape = Enum.PartType.Ball, Size = Vector3.one * 0.55, CFrame = CFrame.new(pos),
		Material = Enum.Material.Neon, Color = coreCol or Color3.new(1, 1, 1), Transparency = 0.2,
	})
	local pl = Instance.new("PointLight")
	pl.Color = color
	pl.Range = math.clamp(size * 2.4, 14, 60)
	pl.Brightness = 3.0
	pl.Parent = shell
	TweenService:Create(shell, TweenInfo.new(dur, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		Size = Vector3.one * (size * 1.15), Transparency = 1,
	}):Play()
	TweenService:Create(core, TweenInfo.new(dur * 0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.one * (size * 0.52), Transparency = 1,
	}):Play()
	TweenService:Create(pl, TweenInfo.new(dur * 1.5), { Brightness = 0 }):Play()
	Debris:AddItem(shell, dur * 1.65)
	Debris:AddItem(core, dur * 0.8)
	return shell
end

-- True HOLLOW glowing Onmyodo energy ring built from mirrored Bezier Beam arcs (no flat neon disks!)
local function ring(pos, color, radius, life, opts)
	opts = opts or {}
	local dur = life or 0.48
	local r0 = opts.startRadius or math.max(0.45, radius * 0.12)
	local r1 = math.max(r0 + 0.2, radius)
	local w0 = opts.width or math.clamp(radius * 0.13, 0.32, 1.45)
	local col2 = opts.color2 or Color3.new(1, 1, 1)
	local spinRate = opts.spin or 2.4
	local yOff = opts.yOffset or 0.28
	local tiltCF = opts.tilt or CFrame.identity

	local host = anchoredPart({
		Size = Vector3.one * 0.2, Transparency = 1,
		CFrame = CFrame.new(pos + Vector3.new(0, yOff, 0)) * tiltCF,
	})
	-- a0 at (-r, 0, 0) axis=(0,0,-1); a1 at (+r, 0, 0) axis=(0,0,+1)
	-- Cubic Bezier semicircle uses control offset k = 4/3 * r
	local a0 = Instance.new("Attachment")
	a0.CFrame = CFrame.new(-r0, 0, 0) * CFrame.Angles(0, math.rad(90), 0)
	a0.Parent = host
	local a1 = Instance.new("Attachment")
	a1.CFrame = CFrame.new(r0, 0, 0) * CFrame.Angles(0, math.rad(-90), 0)
	a1.Parent = host

	local k0 = r0 * 1.333
	local beams = {}
	for _, sign in ipairs({ 1, -1 }) do
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = a0, a1
		b.CurveSize0 = sign * k0
		b.CurveSize1 = sign * k0
		b.Segments = 20
		b.FaceCamera = true
		b.LightEmission = 1
		b.LightInfluence = 0
		b.Brightness = opts.brightness or 2.4
		b.Width0 = w0
		b.Width1 = w0
		b.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, color),
			ColorSequenceKeypoint.new(0.5, col2),
			ColorSequenceKeypoint.new(1, color),
		})
		b.Transparency = NumberSequence.new(0.08)
		b.Parent = host
		table.insert(beams, { beam = b, sign = sign })
	end

	local t0 = os.clock()
	local baseCF = host.CFrame
	local moveDelta = opts.moveDelta
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local u = math.clamp((os.clock() - t0) / dur, 0, 1)
		if not host.Parent or u >= 1 then
			conn:Disconnect()
			if host.Parent then host:Destroy() end
			return
		end
		local ease = 1 - (1 - u) ^ 3
		local curR = r0 + (r1 - r0) * ease
		local curK = curR * 1.333
		local curW = w0 * (1 - u * 0.72)
		local transp = math.clamp(0.06 + (u ^ 1.55) * 0.94, 0, 1)
		a0.Position = Vector3.new(-curR, 0, 0)
		a1.Position = Vector3.new(curR, 0, 0)
		local shifted = moveDelta and (baseCF + moveDelta * ease) or baseCF
		host.CFrame = shifted * CFrame.Angles(0, spinRate * (os.clock() - t0), 0)
		for _, item in ipairs(beams) do
			item.beam.CurveSize0 = item.sign * curK
			item.beam.CurveSize1 = item.sign * curK
			item.beam.Width0 = curW
			item.beam.Width1 = curW
			item.beam.Transparency = NumberSequence.new(transp)
		end
	end)
	Debris:AddItem(host, dur + 0.15)
	return host
end

local function dualRing(pos, col1, col2, radius, life)
	local dur = life or 0.55
	ring(pos, col1, radius, dur, { color2 = col2 or Color3.new(1, 1, 1), spin = 2.6 })
	task.delay(0.055, function()
		ring(pos + Vector3.new(0, 0.22, 0), col2 or col1, radius * 0.76, dur * 0.88, {
			color2 = Color3.new(1, 1, 1), spin = -3.6, width = math.clamp(radius * 0.08, 0.22, 0.9),
		})
	end)
end

-- Rotating Onmyodo Star-Seal (outer ring + counter-rotating inner ring + glowing star spokes)
local function magicSeal(pos, col1, col2, radius, life, spokes)
	local dur = life or 0.95
	local n = spokes or 6
	local host = anchoredPart({ Size = Vector3.one * 0.2, Transparency = 1, CFrame = CFrame.new(pos + Vector3.new(0, 0.24, 0)) })
	ring(pos, col1, radius, dur, { startRadius = radius * 0.72, color2 = col2 or Color3.new(1, 1, 1), spin = 1.6, width = math.clamp(radius * 0.09, 0.28, 0.95) })
	ring(pos + Vector3.new(0, 0.12, 0), col2 or col1, radius * 0.64, dur * 0.95, { startRadius = radius * 0.45, color2 = Color3.new(1, 1, 1), spin = -2.4, width = math.clamp(radius * 0.06, 0.2, 0.65) })

	local atts = {}
	for i = 1, n do
		local a = (i - 1) * (math.pi * 2 / n)
		local att = Instance.new("Attachment")
		att.Position = Vector3.new(math.cos(a) * radius * 0.88, 0, math.sin(a) * radius * 0.88)
		att.Parent = host
		atts[i] = att
	end
	local lineBeams = {}
	local step = (n >= 6) and 2 or math.max(1, math.floor(n / 2))
	for i = 1, n do
		local j = ((i - 1 + step) % n) + 1
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = atts[i], atts[j]
		b.FaceCamera = true
		b.LightEmission = 1
		b.LightInfluence = 0
		b.Brightness = 2.2
		b.Width0 = math.clamp(radius * 0.045, 0.14, 0.42)
		b.Width1 = b.Width0
		b.Color = ColorSequence.new(col1, col2 or Color3.new(1, 1, 1))
		b.Transparency = NumberSequence.new(0.15)
		b.Parent = host
		table.insert(lineBeams, b)
	end
	local t0 = os.clock()
	local baseCF = host.CFrame
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local u = math.clamp((os.clock() - t0) / dur, 0, 1)
		if not host.Parent or u >= 1 then
			conn:Disconnect()
			if host.Parent then host:Destroy() end
			return
		end
		host.CFrame = baseCF * CFrame.Angles(0, (os.clock() - t0) * 1.4, 0)
		local tr = u < 0.7 and 0.15 or math.clamp(0.15 + ((u - 0.7) / 0.3) * 0.85, 0, 1)
		for _, b in ipairs(lineBeams) do b.Transparency = NumberSequence.new(tr) end
	end)
	Debris:AddItem(host, dur + 0.15)
	return host
end

-- Velocity-aligned stretched energy sparks & streaks (anime/AAA motion-blurred feel!)
local function sparkBurst(pos, col1, col2, count, speedMax, size, opts)
	opts = opts or {}
	local holder = anchoredPart({ Size = Vector3.one * 0.25, Transparency = 1, CFrame = CFrame.new(pos) })
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = opts.texture or "rbxassetid://6101261905"
	pe.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, opts.coreColor or Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.35, col1),
		ColorSequenceKeypoint.new(1, col2 or col1),
	})
	pe.LightEmission = 1
	pe.Orientation = Enum.ParticleOrientation.VelocityParallel
	pe.Squash = NumberSequence.new(opts.squash or 0.72)
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size or 0.55),
		NumberSequenceKeypoint.new(0.6, (size or 0.55) * 0.45),
		NumberSequenceKeypoint.new(1, 0.03),
	})
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.02), NumberSequenceKeypoint.new(0.75, 0.35), NumberSequenceKeypoint.new(1, 1) })
	pe.Lifetime = opts.lifetime or NumberRange.new(0.24, 0.62)
	pe.Speed = NumberRange.new((speedMax or 26) * 0.38, speedMax or 26)
	pe.SpreadAngle = opts.spread or Vector2.new(180, 180)
	pe.Acceleration = opts.accel or Vector3.new(0, -10, 0)
	pe.Drag = opts.drag or 3.2
	pe.Rate = 0
	pe.Parent = holder
	pe:Emit(count or 30)
	Debris:AddItem(holder, 1.35)
	return holder
end

-- Curved razor crescent slash arc built from paired tapered Beams (thick glowing crest, needle tips)
local function slashArc(pos, col, coreCol, radius, yaw, tiltDeg, life)
	local dur = life or 0.30
	local r = radius or 7.5
	local host = anchoredPart({
		Size = Vector3.one * 0.2, Transparency = 1,
		CFrame = CFrame.new(pos) * CFrame.Angles(0, yaw or (math.random() * math.pi * 2), math.rad(tiltDeg or 32)),
	})
	local aL = Instance.new("Attachment")
	aL.Position = Vector3.new(-r, 0, r * 0.32)
	aL.Parent = host
	local aMid = Instance.new("Attachment")
	aMid.Position = Vector3.new(0, 0, -r * 0.48)
	aMid.Parent = host
	local aR = Instance.new("Attachment")
	aR.Position = Vector3.new(r, 0, r * 0.32)
	aR.Parent = host

	local maxW = math.clamp(r * 0.24, 0.75, 2.4)
	local b1 = Instance.new("Beam")
	b1.Attachment0, b1.Attachment1 = aL, aMid
	b1.CurveSize0 = r * 0.32; b1.CurveSize1 = -r * 0.24
	b1.Segments = 12; b1.FaceCamera = true; b1.LightEmission = 1; b1.LightInfluence = 0; b1.Brightness = 3.2
	b1.Width0 = 0.05; b1.Width1 = maxW
	b1.Color = ColorSequence.new(col, coreCol or Color3.new(1, 1, 1))
	b1.Parent = host

	local b2 = Instance.new("Beam")
	b2.Attachment0, b2.Attachment1 = aMid, aR
	b2.CurveSize0 = r * 0.24; b2.CurveSize1 = -r * 0.32
	b2.Segments = 12; b2.FaceCamera = true; b2.LightEmission = 1; b2.LightInfluence = 0; b2.Brightness = 3.2
	b2.Width0 = maxW; b2.Width1 = 0.05
	b2.Color = ColorSequence.new(coreCol or Color3.new(1, 1, 1), col)
	b2.Parent = host

	local t0 = os.clock()
	local baseCF = host.CFrame
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local u = math.clamp((os.clock() - t0) / dur, 0, 1)
		if not host.Parent or u >= 1 then
			conn:Disconnect()
			if host.Parent then host:Destroy() end
			return
		end
		local ease = 1 - (1 - u) ^ 3
		local sc = 0.78 + 0.58 * ease
		aL.Position = Vector3.new(-r * sc, 0, r * 0.32 * sc)
		aMid.Position = Vector3.new(0, 0, -r * 0.48 * sc)
		aR.Position = Vector3.new(r * sc, 0, r * 0.32 * sc)
		host.CFrame = baseCF * CFrame.Angles(0, math.rad(-26 + 56 * ease), 0)
		local w = maxW * (1 - u * 0.85)
		local tr = NumberSequence.new(math.clamp(u ^ 1.35, 0, 1))
		b1.Width1 = w; b2.Width0 = w
		b1.Transparency = tr; b2.Transparency = tr
	end)
	Debris:AddItem(host, dur + 0.12)
end

-- Radial glowing ground fissure cracks for heavy slams / swords / solar strikes
local function groundCracks(pos, col, radius, count, life)
	local dur = life or 1.4
	local n = count or 6
	for i = 1, n do
		local ang = (i / n) * math.pi * 2 + (math.random() - 0.5) * 0.45
		local len = radius * (0.55 + math.random() * 0.52)
		local dir = Vector3.new(math.cos(ang), 0, math.sin(ang))
		local crack = anchoredPart({
			Size = Vector3.new(0.22 + math.random() * 0.18, 0.08, 0.4),
			Material = Enum.Material.Neon, Color = col, Transparency = 0.12,
			CFrame = CFrame.lookAt(pos + Vector3.new(0, 0.08, 0) + dir * 0.6, pos + Vector3.new(0, 0.08, 0) + dir * (len + 1)),
		})
		TweenService:Create(crack, TweenInfo.new(0.16, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
			Size = Vector3.new(crack.Size.X, 0.08, len),
			CFrame = CFrame.lookAt(pos + Vector3.new(0, 0.08, 0) + dir * (len * 0.5 + 0.5), pos + Vector3.new(0, 0.08, 0) + dir * (len + 2)),
		}):Play()
		task.delay(dur * 0.55, function()
			if crack.Parent then
				TweenService:Create(crack, TweenInfo.new(dur * 0.45), { Transparency = 1 }):Play()
			end
		end)
		Debris:AddItem(crack, dur + 0.1)
	end
end

-- Forked jagged lightning bolt (main bolt + glowing halo + crackling sub-branches!)
local function lightningFork(a, b, col, coreCol, width, branches, life)
	local dur = life or 0.34
	local w = width or 0.48
	local segs = math.clamp(math.floor((b - a).Magnitude / 4.5), 5, 10)
	local prev = a
	local midPoints = {}
	for k = 1, segs do
		local frac = k / segs
		local jitter = (k < segs) and Vector3.new((math.random() - 0.5) * 2.8, (math.random() - 0.5) * 1.8, (math.random() - 0.5) * 2.8) or Vector3.zero
		local nxt = a:Lerp(b, frac) + jitter
		if k > 1 and k < segs then table.insert(midPoints, nxt) end
		local len = math.max(0.2, (nxt - prev).Magnitude)
		local cf = CFrame.lookAt((prev + nxt) * 0.5, nxt)
		local outer = anchoredPart({ Size = Vector3.new(w, w, len), Material = Enum.Material.Neon, Color = col, Transparency = 0.2, CFrame = cf })
		local core = anchoredPart({ Size = Vector3.new(w * 0.34, w * 0.34, len), Material = Enum.Material.Neon, Color = coreCol or Color3.new(1, 1, 1), Transparency = 0, CFrame = cf })
		TweenService:Create(outer, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 1, Size = Vector3.new(0.04, 0.04, len) }):Play()
		TweenService:Create(core, TweenInfo.new(dur * 0.78, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 1 }):Play()
		Debris:AddItem(outer, dur + 0.06); Debris:AddItem(core, dur * 0.85)
		prev = nxt
	end
	if (branches or 0) > 0 and #midPoints > 0 then
		for _ = 1, branches do
			local startP = midPoints[math.random(1, #midPoints)]
			local dir = (b - a).Unit
			local side = Vector3.new((math.random() - 0.5) * 2, (math.random() - 0.5) * 1.2, (math.random() - 0.5) * 2).Unit
			local endP = startP + (dir * 0.55 + side * 0.85).Unit * (4 + math.random() * 5.5)
			lightningFork(startP, endP, col, coreCol, w * 0.48, 0, dur * 0.75)
		end
	end
end

-- Spiraling twin energy helix ribbons around a vertical pillar (Amaterasu / Futsunushi / YomiBaku)
local function pillarHelix(pos, col, col2, radius, height, life)
	local dur = life or 0.85
	local host = anchoredPart({ Size = Vector3.one * 0.2, Transparency = 1, CFrame = CFrame.new(pos) })
	local ribbonBeams = {}
	local steps = 6
	for strand = 0, 1 do
		local prevAtt = nil
		for i = 0, steps do
			local frac = i / steps
			local ang = strand * math.pi + frac * math.pi * 2.6
			local att = Instance.new("Attachment")
			att.Position = Vector3.new(math.cos(ang) * radius, frac * height, math.sin(ang) * radius)
			att.Parent = host
			if prevAtt then
				local b = Instance.new("Beam")
				b.Attachment0, b.Attachment1 = prevAtt, att
				b.FaceCamera = true; b.LightEmission = 1; b.LightInfluence = 0; b.Brightness = 2.8
				b.Width0 = math.clamp(radius * 0.24, 0.35, 1.35)
				b.Width1 = b.Width0 * 0.92
				b.CurveSize0 = radius * 0.45; b.CurveSize1 = -radius * 0.45
				b.Color = ColorSequence.new(col, col2 or Color3.new(1, 1, 1))
				b.Transparency = NumberSequence.new(0.12)
				b.Parent = host
				table.insert(ribbonBeams, b)
			end
			prevAtt = att
		end
	end
	local t0 = os.clock()
	local baseCF = host.CFrame
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local u = math.clamp((os.clock() - t0) / dur, 0, 1)
		if not host.Parent or u >= 1 then
			conn:Disconnect()
			if host.Parent then host:Destroy() end
			return
		end
		host.CFrame = baseCF * CFrame.new(0, u * 4.5, 0) * CFrame.Angles(0, (os.clock() - t0) * 6.5, 0)
		local tr = NumberSequence.new(math.clamp(0.12 + (u ^ 1.5) * 0.88, 0, 1))
		for _, b in ipairs(ribbonBeams) do b.Transparency = tr end
	end)
	Debris:AddItem(host, dur + 0.15)
end

local function pillar(pos, col1, col2, width, height, life, withHelix)
	local dur = life or 0.55
	local outer = anchoredPart({
		Shape = Enum.PartType.Cylinder, Material = Enum.Material.ForceField, Color = col1, Transparency = 0.22,
		Size = Vector3.new(height, width * 1.12, width * 1.12),
		CFrame = CFrame.new(pos + Vector3.new(0, height * 0.5, 0)) * CFrame.Angles(0, 0, math.pi / 2),
	})
	local mid = anchoredPart({
		Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = col1, Transparency = 0.36,
		Size = Vector3.new(height, width * 0.72, width * 0.72),
		CFrame = CFrame.new(pos + Vector3.new(0, height * 0.5, 0)) * CFrame.Angles(0, 0, math.pi / 2),
	})
	local core = anchoredPart({
		Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = col2 or Color3.new(1, 1, 1), Transparency = 0.12,
		Size = Vector3.new(height, width * 0.34, width * 0.34),
		CFrame = CFrame.new(pos + Vector3.new(0, height * 0.5, 0)) * CFrame.Angles(0, 0, math.pi / 2),
	})
	local pl = Instance.new("PointLight")
	pl.Color = col1; pl.Range = math.clamp(width * 4.2 + 16, 18, 60); pl.Brightness = 3.6; pl.Parent = mid
	TweenService:Create(outer, TweenInfo.new(dur, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = Vector3.new(height * 1.15, width * 2.1, width * 2.1), Transparency = 1 }):Play()
	TweenService:Create(mid, TweenInfo.new(dur * 0.92, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(height * 1.12, width * 1.35, width * 1.35), Transparency = 1 }):Play()
	TweenService:Create(core, TweenInfo.new(dur * 0.78, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(height * 1.08, 0.08, 0.08), Transparency = 1 }):Play()
	TweenService:Create(pl, TweenInfo.new(dur), { Brightness = 0 }):Play()
	if withHelix then
		pillarHelix(pos, col1, col2, width * 0.9, math.min(height, 44), dur * 0.95)
	end
	Debris:AddItem(outer, dur + 0.15)
	Debris:AddItem(mid, dur + 0.15)
	Debris:AddItem(core, dur + 0.15)
end

local function playSkinOr(pos, defaultId, vol, pitch, parent, sfx, key, opts)
	if type(sfx) == "table" and sfx[key] then
		sound(sfx[key], pos, vol, (pitch or 1) * (sfx.pitch or 1), parent, opts)
	else
		sound(defaultId, pos, vol, pitch, parent, opts)
	end
end

local function shake(pos, mag, dur)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root or not _G.TriggerCameraShake then return end
	local d = (root.Position - pos).Magnitude
	if d < 75 then pcall(_G.TriggerCameraShake, mag * (1 - d / 75), dur) end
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
	FIRE      = { id = S.SOUNDS.cast,      pitch = 1.14, vol = 0.85, sub = S.SOUNDS.firePass,   subVol = 0.40, subPitch = 1.35, maxDur = 1.4 },
	WOOD      = { id = S.SOUNDS.whooshFast or S.SOUNDS.wind, pitch = 1.18, vol = 0.78, sub = S.SOUNDS.chime,      subVol = 0.48, subPitch = 1.15, maxDur = 1.6 },
	EARTH     = { id = S.SOUNDS.heavyThud, pitch = 0.88, vol = 0.86, sub = S.SOUNDS.crack,      subVol = 0.45, subPitch = 0.78, bass = true },
	WATER     = { id = S.SOUNDS.waterSplash or S.SOUNDS.water, pitch = 1.18, vol = 0.78, sub = S.SOUNDS.chime, subVol = 0.50, subPitch = 1.32, maxDur = 1.8 },
	METAL     = { id = S.SOUNDS.steelRing, pitch = 1.34, vol = 0.82, sub = S.SOUNDS.blade,      subVol = 0.58, subPitch = 1.24, crisp = true },
	FORBIDDEN = { id = S.SOUNDS.voidHum,   pitch = 1.05, vol = 0.82, sub = S.SOUNDS.metalWarp or S.SOUNDS.wind, subVol = 0.55, subPitch = 0.92, reverb = true, maxDur = 2.4 },
}

local FX = {}
FX.cast = function(d)
	local head = casterHead(d.caster)
	local root = casterRoot(d.caster)
	local col = d.color or Color3.fromRGB(255, 196, 70)
	local col2 = d.color2 or col
	local elSfx = ELEMENT_CAST_SFX[d.element or "FIRE"] or ELEMENT_CAST_SFX.FIRE
	if head then
		playSkinOr(head.Position, elSfx.id, elSfx.vol, elSfx.pitch, head, d.sfx, "cast", {
			reverb = elSfx.reverb, bass = elSfx.bass, crisp = elSfx.crisp, maxDur = elSfx.maxDur,
		})
		if elSfx.sub then
			sound(elSfx.sub, head.Position, elSfx.subVol or 0.45, elSfx.subPitch or 1, head, { maxDur = 1.5 })
		end
	end
	if root then
		local footPos = root.Position - Vector3.new(0, 2.75, 0)
		if d.skinId or d.element == "FORBIDDEN" then
			magicSeal(footPos, col, col2, 4.8, 0.55, 6)
		else
			ring(footPos, col, 3.9, 0.42, { color2 = col2, spin = 3.2 })
		end
		sparkBurst(root.Position + root.CFrame.LookVector * 1.8 + Vector3.new(0, 0.8, 0), col, col2, d.skinId and 24 or 16, 15, 0.42, { accel = Vector3.new(0, 6, 0) })
		if d.caster and d.id and (d.caster ~= player or (os.clock() - lastLocalCardAt > 0.35)) then
			spawnThrownSpellCard(d.caster, d.id, d.pos, col, col2)
		end
	end
end

FX.orb = function(d)
	local from, to, t, color = d.from, d.to, d.t, d.color
	local col2 = d.color2 or color
	local coreCol = d.coreColor or Color3.fromRGB(245, 250, 255)
	local orb = anchoredPart({ Shape = Enum.PartType.Ball, Size = Vector3.one * 1.08, CFrame = CFrame.new(from), Material = Enum.Material.ForceField, Color = color, Transparency = 0.1 })
	local core = anchoredPart({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.56, CFrame = CFrame.new(from), Material = Enum.Material.Neon, Color = coreCol })
	local pl = Instance.new("PointLight")
	pl.Color = color; pl.Range = 22; pl.Brightness = 3.6; pl.Parent = orb
	local pe = emitter(orb, color, {
		Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, coreCol), ColorSequenceKeypoint.new(0.45, color), ColorSequenceKeypoint.new(1, col2) }),
		Rate = 140, Speed = NumberRange.new(2, 5), Lifetime = NumberRange.new(0.24, 0.48), SpreadAngle = Vector2.new(40, 40),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.35), NumberSequenceKeypoint.new(1, 0.08) }),
	})
	local sparks = emitter(orb, col2, {
		Texture = "rbxassetid://6101261905", Orientation = Enum.ParticleOrientation.VelocityParallel, Squash = NumberSequence.new(0.75),
		Rate = 65, Speed = NumberRange.new(5, 11), Lifetime = NumberRange.new(0.18, 0.35), Size = NumberSequence.new(0.42, 0.04),
	})
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(0, 0.52, 0), Vector3.new(0, -0.52, 0)
	a0.Parent, a1.Parent = orb, orb
	local tr = Instance.new("Trail")
	tr.Attachment0, tr.Attachment1 = a0, a1
	tr.Color = ColorSequence.new(coreCol, col2)
	tr.LightEmission = 1; tr.Lifetime = 0.32; tr.Transparency = NumberSequence.new(0.06, 1); tr.Parent = orb
	local ofuda = make3DSpellCard(d.id or "Kitsunebi", color, col2) or Assets.SK_Ofuda:Clone()
	ofuda.Parent = localFx
	local arc = math.min(4, (to - from).Magnitude * 0.06)
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local a = math.clamp((os.clock() - t0) / t, 0, 1)
		local p = from:Lerp(to, a) + Vector3.new(0, math.sin(a * math.pi) * arc, 0)
		orb.CFrame = CFrame.new(p)
		core.CFrame = CFrame.new(p)
		ofuda:PivotTo(CFrame.new(p) * CFrame.Angles(os.clock() * 10, os.clock() * 7, 0))
		if a >= 1 then
			conn:Disconnect()
			pe.Enabled = false; sparks.Enabled = false
			orb.Transparency = 1; core.Transparency = 1
			ofuda:Destroy()
			Debris:AddItem(orb, 0.55); Debris:AddItem(core, 0.1)
		end
	end)
end

FX.burst = function(d)
	local col, col2 = d.color, d.color2 or d.color
	local coreCol = d.coreColor or Color3.new(1, 1, 1)
	flash(d.pos, col, d.radius * 1.25, 0.36, coreCol)
	magicSeal(d.pos - Vector3.new(0, 1.4, 0), col, col2, d.radius, 0.65, 5)
	dualRing(d.pos - Vector3.new(0, 1.2, 0), col, col2, d.radius * 1.15, 0.58)
	pillar(d.pos - Vector3.new(0, 1.5, 0), col, coreCol, d.radius * 0.45, 15, 0.48, true)
	local holder = anchoredPart({ Size = Vector3.one * 0.2, Transparency = 1, CFrame = CFrame.new(d.pos) })
	local pe = emitter(holder, col, {
		Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, coreCol), ColorSequenceKeypoint.new(0.4, col), ColorSequenceKeypoint.new(1, col2) }),
		Speed = NumberRange.new(14, 32), Lifetime = NumberRange.new(0.32, 0.82), Size = NumberSequence.new(2.6, 0.2), Drag = 2.5,
	})
	pe:Emit(65)
	sparkBurst(d.pos, col, col2, 42, 34, 0.65, { coreColor = coreCol, accel = Vector3.new(0, 6, 0) })
	Debris:AddItem(holder, 1.35)
	playSkinOr(d.pos, S.SOUNDS.burst, 1.05, 0.84, nil, d.sfx, "burst", { bass = true })
	sound(S.SOUNDS.firePass or S.SOUNDS.cast, d.pos, 0.65, 1.15, nil, { maxDur = 1.8 })
	sound(S.SOUNDS.earthSlam, d.pos, 0.62, 1.12, nil, { bass = true, maxDur = 1.6 })
	shake(d.pos, 0.70, 0.40)
end

FX.pyre = function(d)
	local col = d.color or Color3.fromRGB(255, 170, 70)
	local col2 = d.color2 or Color3.fromRGB(255, 110, 32)
	local coreCol = d.coreColor or Color3.fromRGB(255, 248, 220)
	flash(d.pos, col, 8.5, 0.38, coreCol)
	pillar(d.pos - Vector3.new(0, 2, 0), col, coreCol, 4.4, 24, 0.56, true)
	dualRing(d.pos - Vector3.new(0, 1.5, 0), col, col2, 11, 0.52)
	groundCracks(d.pos - Vector3.new(0, 1.5, 0), col2, 8.5, 5, 1.1)
	sparkBurst(d.pos, col, col2, 48, 38, 0.78, { coreColor = coreCol, accel = Vector3.new(0, 14, 0) })
	worldBloomPulse(d.pos, 0.55, col, 0.38)
	playSkinOr(d.pos, S.SOUNDS.burst, 1.10, 0.68, nil, d.sfx, "burst", { bass = true })
	sound(S.SOUNDS.taiko, d.pos, 0.85, 1.08, nil, { bass = true, maxDur = 2.6 })
	shake(d.pos, 0.90, 0.45)
end

FX.vines = function(d)
	local col, col2 = d.color, d.color2 or Color3.fromRGB(96, 82, 60)
	magicSeal(d.pos, col, col2, d.radius, 0.72, 5)
	dualRing(d.pos, col, col2, d.radius * 1.08, 0.68)
	local holder = anchoredPart({ Size = Vector3.new(d.radius * 1.6, 0.2, d.radius * 1.6), Transparency = 1, CFrame = CFrame.new(d.pos + Vector3.new(0, 0.3, 0)) })
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/smoke_main.dds"
	pe.Color = ColorSequence.new(d.skinId and col2 or Color3.fromRGB(82, 74, 56), col)
	pe.Size = NumberSequence.new(2.4, 5.6)
	pe.Transparency = NumberSequence.new(0.42, 1)
	pe.Lifetime = NumberRange.new(0.85, 1.45)
	pe.Speed = NumberRange.new(2.8, 6.5)
	pe.Shape = Enum.ParticleEmitterShape.Box
	pe.Rate = 0; pe.Parent = holder
	pe:Emit(36)
	sparkBurst(d.pos + Vector3.new(0, 1.2, 0), col, d.coreColor or col2, 32, 22, 0.52, { accel = Vector3.new(0, 10, 0) })
	Debris:AddItem(holder, 2)
	playSkinOr(d.pos, S.SOUNDS.woodSnap or S.SOUNDS.crack, 0.95, 0.95, nil, d.sfx, "cast")
	sound(S.SOUNDS.earthSlam, d.pos, 0.70, 0.88, nil, { bass = true, maxDur = 1.8 })
	sound(S.SOUNDS.whooshFast or S.SOUNDS.wind, d.pos, 0.55, 1.15, nil, { maxDur = 1.4 })
	shake(d.pos, 0.48, 0.36)
end

FX.ward = function(d)
	local col, col2 = d.color, d.color2 or d.color
	local coreCol = d.coreColor or Color3.new(1, 1, 1)
	local rad = d.radius or 8
	magicSeal(d.pos, col, col2, rad, 1.05, 6)
	dualRing(d.pos, col, col2, rad * 1.12, 0.82)
	flash(d.pos + Vector3.new(0, 2, 0), col, rad * 0.95, 0.52, coreCol)
	-- Shimmering sacred energy dome flash
	local dome = anchoredPart({
		Shape = Enum.PartType.Ball, Material = Enum.Material.ForceField, Color = col, Transparency = 0.25,
		Size = Vector3.one * 2, CFrame = CFrame.new(d.pos + Vector3.new(0, 0.5, 0)),
	})
	TweenService:Create(dome, TweenInfo.new(0.55, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		Size = Vector3.one * (rad * 2), Transparency = 0.72,
	}):Play()
	task.delay(0.75, function()
		if dome.Parent then TweenService:Create(dome, TweenInfo.new(0.65), { Transparency = 1 }):Play() end
	end)
	Debris:AddItem(dome, 1.5)
	sparkBurst(d.pos + Vector3.new(0, 1.8, 0), col, coreCol, 42, 22, 0.58, { accel = Vector3.new(0, 12, 0) })
	playSkinOr(d.pos, S.SOUNDS.ward, 0.98, 0.62, nil, d.sfx, "cast", { reverb = true })
	sound(S.SOUNDS.shimmer or S.SOUNDS.chime, d.pos, 0.58, 1.0, nil, { maxDur = 2.6, reverb = true })
	task.delay(math.max(0, (d.t or 6) - 0.6), function() sound(S.SOUNDS.ward, d.pos, 0.55, 0.44, nil, { reverb = true }) end)
end

FX.wardHit = function(d)
	local col, col2 = d.color, d.color2 or Color3.new(1, 1, 1)
	flash(d.pos, col, 3.6, 0.24, col2)
	ring(d.pos, col, 3.4, 0.30, { color2 = col2, spin = 4.5 })
	sparkBurst(d.pos, col, col2, 26, 22, 0.48)
	playSkinOr(d.pos, S.SOUNDS.steelRing, 0.62, 1.18, nil, d.sfx, "burst", { crisp = true })
	sound(S.SOUNDS.chime, d.pos, 0.40, 1.38)
end

FX.charge = function(d)
	local head = casterHead(d.caster)
	local root = casterRoot(d.caster)
	local char = d.caster and d.caster.Character
	local torso = char and (char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso"))
	if not torso then return end
	local col, col2 = d.color, d.color2 or col
	local coreCol = d.coreColor or Color3.new(1, 1, 1)
	local att = Instance.new("Attachment")
	att.Parent = torso
	local pe = emitter(att, col, {
		Color = ColorSequence.new(coreCol, col2), Rate = 180, Speed = NumberRange.new(-14, -8),
		Lifetime = NumberRange.new(0.32, 0.55), Size = NumberSequence.new(1.15, 0.08), SpreadAngle = Vector2.new(180, 180),
	})
	local pe2 = Instance.new("ParticleEmitter")
	pe2.Texture = "rbxasset://textures/particles/smoke_main.dds"
	pe2.Color = ColorSequence.new(d.style == "eclipse" and Color3.fromRGB(28, 10, 44) or Color3.fromRGB(48, 18, 10), col2)
	pe2.Size = NumberSequence.new(1.6, 3.6); pe2.Transparency = NumberSequence.new(0.35, 1)
	pe2.Lifetime = NumberRange.new(0.5, 0.9); pe2.Speed = NumberRange.new(-6, -2.5)
	pe2.SpreadAngle = Vector2.new(180, 180); pe2.Rate = 60; pe2.Parent = att
	if root then
		magicSeal(root.Position - Vector3.new(0, 2.6, 0), col, col2, 10.5, d.t or 1.0, 6)
		dualRing(root.Position - Vector3.new(0, 2.5, 0), col, col2, 11.0, d.t or 1.0)
	end
	if head then
		playSkinOr(head.Position, S.SOUNDS.beam, 0.78, 0.65, head, d.sfx, "cast", { bass = true })
		sound(S.SOUNDS.taiko, head.Position, 0.85, 0.88, head, { bass = true, maxDur = 2.4 })
		sound(S.SOUNDS.voidHum, head.Position, 0.55, 1.25, head, { maxDur = d.t or 1.0 })
	end
	task.delay(d.t, function() pe.Enabled = false pe2.Enabled = false Debris:AddItem(att, 1) end)
end

FX.beam = function(d)
	local head = casterHead(d.caster)
	if not head then return end
	local dir, L0, W, color = d.dir, d.length, d.width, d.color
	local col2 = d.color2 or color
	local coreCol = d.coreColor or Color3.fromRGB(255, 245, 220)
	local outer = anchoredPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.ForceField, Color = col2, Transparency = 0.25, Size = Vector3.new(1, W * 1.38, W * 1.38) })
	local inner = anchoredPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = color, Transparency = 0.30, Size = Vector3.new(1, W * 0.76, W * 0.76) })
	local core = anchoredPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = coreCol, Transparency = 0.08, Size = Vector3.new(1, W * 0.32, W * 0.32) })
	local pl = Instance.new("PointLight")
	pl.Color = color; pl.Range = 48; pl.Brightness = 4.0; pl.Parent = inner
	local pe = emitter(inner, color, {
		Color = ColorSequence.new(coreCol, col2), Shape = Enum.ParticleEmitterShape.Cylinder,
		Rate = 240, Speed = NumberRange.new(4, 11), Size = NumberSequence.new(2.4, 0.2), Lifetime = NumberRange.new(0.24, 0.55), SpreadAngle = Vector2.new(45, 45),
	})
	-- Twin spiraling flame helix Beams wrapping around the beam!
	local helixHost = anchoredPart({ Size = Vector3.one * 0.2, Transparency = 1 })
	local hAtts0, hAtts1, hBeams = {}, {}, {}
	local hSegs = 6
	for s = 0, 1 do
		local prev = nil
		for i = 0, hSegs do
			local a = Instance.new("Attachment")
			a.Parent = helixHost
			if s == 0 then hAtts0[i] = a else hAtts1[i] = a end
			if prev then
				local b = Instance.new("Beam")
				b.Attachment0, b.Attachment1 = prev, a
				b.FaceCamera = true; b.LightEmission = 1; b.LightInfluence = 0; b.Brightness = 3.0
				b.Width0 = W * 0.28; b.Width1 = W * 0.28
				b.Color = ColorSequence.new(coreCol, col2)
				b.Transparency = NumberSequence.new(0.1)
				b.Parent = helixHost
				table.insert(hBeams, b)
			end
			prev = a
		end
	end
	-- Scorching impact spark emitter at beam termination point!
	local impactPt = anchoredPart({ Size = Vector3.one * 0.5, Transparency = 1 })
	local impactPe = emitter(impactPt, color, {
		Texture = "rbxassetid://6101261905", Orientation = Enum.ParticleOrientation.VelocityParallel, Squash = NumberSequence.new(0.75),
		Color = ColorSequence.new(coreCol, col2), Rate = 130, Speed = NumberRange.new(14, 34), Lifetime = NumberRange.new(0.22, 0.5), Size = NumberSequence.new(0.85, 0.05),
	})
	local impactPl = Instance.new("PointLight")
	impactPl.Color = color; impactPl.Range = 28; impactPl.Brightness = 3.5; impactPl.Parent = impactPt

	worldBloomPulse(head.Position, 0.72, color, 0.55)
	playSkinOr(head.Position, S.SOUNDS.beam, 1.15, 0.85, head, d.sfx, "burst", { bass = true, reverb = true })
	sound(S.SOUNDS.firePass or S.SOUNDS.burst, head.Position, 0.92, 0.85, head, { maxDur = d.t })
	sound(S.SOUNDS.thunderLow, head.Position, 0.92, 0.82, head, { bass = true })
	task.delay(1.15, function() if head.Parent then sound(S.SOUNDS.beam, head.Position, 1.05, 0.76, head, { bass = true }) end end)

	-- Hollow glowing shock rings racing down the flame beam!
	task.spawn(function()
		local rT0 = os.clock()
		while os.clock() - rT0 < (d.t - 0.18) and head.Parent do
			local o = head.Position + dir * 4.2
			local lookCF = CFrame.lookAt(o, o + dir) * CFrame.Angles(math.pi / 2, 0, 0)
			ring(o, col2, W * 1.45, 0.44, {
				startRadius = W * 0.6, color2 = coreCol, tilt = lookCF - lookCF.Position, yOffset = 0,
				spin = 5.5, width = 0.45, moveDelta = dir * math.min(L0 * 0.75, 52),
			})
			task.wait(0.28)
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
			pe.Enabled = false; impactPe.Enabled = false
			TweenService:Create(outer, TweenInfo.new(0.28), { Transparency = 1 }):Play()
			TweenService:Create(inner, TweenInfo.new(0.28), { Transparency = 1 }):Play()
			TweenService:Create(core, TweenInfo.new(0.28), { Transparency = 1 }):Play()
			TweenService:Create(pl, TweenInfo.new(0.28), { Brightness = 0 }):Play()
			TweenService:Create(impactPl, TweenInfo.new(0.28), { Brightness = 0 }):Play()
			for _, b in ipairs(hBeams) do b.Enabled = false end
			Debris:AddItem(outer, 0.6); Debris:AddItem(inner, 0.6); Debris:AddItem(core, 0.6)
			Debris:AddItem(helixHost, 0.3); Debris:AddItem(impactPt, 0.7)
			return
		end
		local o = head.Position + dir * 3.5
		local skip = { localFx }
		for _, n in ipairs({ "SpellFx", "Allies", "Enemies" }) do local f = workspace:FindFirstChild(n) if f then table.insert(skip, f) end end
		for _, p in ipairs(Players:GetPlayers()) do if p.Character then table.insert(skip, p.Character) end end
		wp.FilterDescendantsInstances = skip
		local hit = workspace:Raycast(o, dir * L0, wp)
		local L = hit and (hit.Position - o).Magnitude or L0
		local grow = math.clamp(e / 0.14, 0.06, 1)
		local curL = L * grow
		local wob = 1 + math.sin(e * 48) * 0.10
		local cf = CFrame.lookAt(o + dir * (curL * 0.5), o + dir * (curL + 1)) * CFrame.Angles(0, math.pi / 2, 0)
		outer.Size = Vector3.new(curL, W * 1.38 * wob, W * 1.38 * wob); outer.CFrame = cf
		inner.Size = Vector3.new(curL, W * 0.76 * wob, W * 0.76 * wob); inner.CFrame = cf
		core.Size = Vector3.new(curL, W * 0.32 * wob, W * 0.32 * wob); core.CFrame = cf
		impactPt.CFrame = CFrame.new(o + dir * curL)
		-- Update spiraling flame helix positions
		local beamCF = CFrame.lookAt(o, o + dir)
		helixHost.CFrame = beamCF
		local hRad = W * 0.78
		for i = 0, hSegs do
			local f = i / hSegs
			local ang = f * math.pi * 4.0 - e * 16
			local z = -f * curL
			hAtts0[i].Position = Vector3.new(math.cos(ang) * hRad, math.sin(ang) * hRad, z)
			hAtts1[i].Position = Vector3.new(math.cos(ang + math.pi) * hRad, math.sin(ang + math.pi) * hRad, z)
		end
	end)
	shake(head.Position, 0.75, d.t)
end

FX.wisp = function(d)
	local col, col2 = d.color, d.color2 or d.color
	flash(d.pos, col, 4.2, 0.32, d.coreColor)
	ring(d.pos, col, 4.0, 0.42, { color2 = col2, spin = 4.2 })
	sparkBurst(d.pos, col, col2, 28, 18, 0.48, { accel = Vector3.new(0, 8, 0) })
	playSkinOr(d.pos, S.SOUNDS.chime, 0.80, 1.35, nil, d.sfx, "cast", { reverb = true })
	sound(S.SOUNDS.cast, d.pos, 0.58, 1.48)
end

FX.wispHit = function(d)
	local col, col2 = d.color, d.color2 or Color3.new(1, 1, 1)
	flash(d.pos, col, 4.8, 0.28, col2)
	ring(d.pos, col, 4.6, 0.34, { color2 = col2, spin = 5 })
	sparkBurst(d.pos, col, col2, 28, 24, 0.52)
	playSkinOr(d.pos, S.SOUNDS.burst, 0.72, 1.35, nil, d.sfx, "burst")
	sound(S.SOUNDS.chime, d.pos, 0.42, 1.55)
end

FX.kodama = function(d)
	local col, col2 = d.color, d.color2 or Color3.fromRGB(220, 255, 180)
	local coreCol = d.coreColor or Color3.new(1, 1, 1)
	magicSeal(d.pos, col, col2, d.radius or 12, 1.05, 6)
	dualRing(d.pos, col, col2, (d.radius or 12) * 1.08, 0.92)
	pillar(d.pos, col, coreCol, 3.6, 16, 0.72, true)
	local holder = anchoredPart({ Size = Vector3.new(7, 1, 7), Transparency = 1, CFrame = CFrame.new(d.pos + Vector3.new(0, 1, 0)) })
	local pe = emitter(holder, col, {
		Color = ColorSequence.new(coreCol, col2), Shape = Enum.ParticleEmitterShape.Box,
		Speed = NumberRange.new(3.5, 10), Lifetime = NumberRange.new(0.8, 1.5),
		Size = NumberSequence.new(0.85, 0.08), SpreadAngle = Vector2.new(50, 50), Acceleration = Vector3.new(0, 4.5, 0),
	})
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pe:Emit(70)
	Debris:AddItem(holder, 2.0)
	playSkinOr(d.pos, S.SOUNDS.ward, 0.88, 0.92, nil, d.sfx, "cast", { reverb = true })
	sound(S.SOUNDS.shimmer or S.SOUNDS.chime, d.pos, 0.65, 1.05, nil, { maxDur = 2.8, reverb = true })
	sound(S.SOUNDS.woodSnap or S.SOUNDS.chime, d.pos, 0.45, 0.85)
end

local function dust(cf, size, n, color)
	local holder = anchoredPart({ Size = size, Transparency = 1, CFrame = cf })
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/smoke_main.dds"
	pe.Color = ColorSequence.new(color or Color3.fromRGB(120, 108, 92))
	pe.Size = NumberSequence.new(2.6, 6.6)
	pe.Transparency = NumberSequence.new(0.32, 1)
	pe.Lifetime = NumberRange.new(0.95, 1.65)
	pe.Speed = NumberRange.new(3.5, 9)
	pe.SpreadAngle = Vector2.new(65, 65)
	pe.Shape = Enum.ParticleEmitterShape.Box
	pe.EmissionDirection = Enum.NormalId.Top
	pe.Rate = 0; pe.Parent = holder
	pe:Emit(n)
	Debris:AddItem(holder, 2.6)
end

FX.wall = function(d)
	local col, col2 = d.color or Color3.fromRGB(200, 190, 170), d.color2 or Color3.fromRGB(120, 108, 92)
	dust(d.cf * CFrame.new(0, 0.6, 0), Vector3.new(14, 1, 3), 65, d.skinId and col2 or nil)
	dualRing(d.pos, col, col2, 10.5, 0.60)
	groundCracks(d.pos, col, 9.5, 5, 1.35)
	sparkBurst(d.pos + Vector3.new(0, 1.5, 0), col, col2, 34, 24, 0.58)
	playSkinOr(d.pos, S.SOUNDS.earthSlam, 1.10, 0.72, nil, d.sfx, "cast", { bass = true })
	sound(S.SOUNDS.heavyThud, d.pos, 0.90, 0.76, nil, { bass = true })
	sound(S.SOUNDS.crack, d.pos, 0.62, 0.72)
	shake(d.pos, 0.92, 0.52)
end

FX.spikes = function(d)
	local dir = d.dir or Vector3.new(0, 0, -1)
	local col, col2 = d.color or Color3.fromRGB(210, 165, 110), d.color2 or Color3.fromRGB(120, 108, 92)
	playSkinOr(d.pos, S.SOUNDS.earthSlam, 1.08, 0.82, nil, d.sfx, "cast", { bass = true })
	sound(S.SOUNDS.crack, d.pos, 0.80, 0.72)
	shake(d.pos, 0.80, 0.62)
	task.spawn(function()
		local L = d.length or 28
		for k = 1, 7 do
			local p = d.pos + dir * (3 + (L - 3) * (k - 1) / 6)
			dust(CFrame.lookAt(p, p + dir), Vector3.new(4 + k, 1, 3), 14)
			ring(p, col, 3.6 + k * 0.55, 0.40, { color2 = col2, spin = 3.5 })
			if k % 2 == 1 then
				groundCracks(p, col, 4.2 + k * 0.35, 3, 0.95)
				sparkBurst(p + Vector3.new(0, 1, 0), col, col2, 14, 18, 0.48)
				sound(S.SOUNDS.crack, p, 0.48, 0.78 + k * 0.06)
			end
			task.wait(0.065)
		end
	end)
end

FX.landslide = function(d)
	local cf, size = d.cf, d.size or Vector3.new(14, 6, 3)
	dust(cf, size, 85)
	flash(d.pos, Color3.fromRGB(235, 210, 165), 12, 0.40)
	dualRing(d.pos, Color3.fromRGB(235, 190, 130), Color3.fromRGB(160, 135, 105), 17, 0.70)
	groundCracks(d.pos, Color3.fromRGB(255, 188, 108), 14, 7, 1.6)
	sound(S.SOUNDS.earthSlam, d.pos, 1.25, 0.55, nil, { bass = true })
	sound(S.SOUNDS.taiko, d.pos, 0.95, 0.75, nil, { bass = true, maxDur = 2.6 })
	sound(S.SOUNDS.crack, d.pos, 0.95, 0.65)
	shake(d.pos, 1.35, 0.85)
	local rock = Assets:FindFirstChild("SK_Iwanami")
	for k = 1, 12 do
		local p = cf * Vector3.new((math.random() - 0.5) * size.X, (math.random() - 0.2) * size.Y, (math.random() - 0.5) * size.Z)
		if rock then
			local chunk = rock:Clone()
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
		flash(d.pos + Vector3.new(0, 1.5, 0), col, 11, 0.48, Color3.new(1, 1, 1))
		magicSeal(d.pos, col, Color3.new(1, 1, 1), 12.5, 0.85, 6)
		dualRing(d.pos, col, Color3.new(1, 1, 1), 13.5, 0.65)
		pillar(d.pos, col, Color3.new(1, 1, 1), 4.5, 22, 0.55, true)
		sparkBurst(d.pos + Vector3.new(0, 1.5, 0), col, Color3.new(1, 1, 1), 48, 34, 0.72)
		worldBloomPulse(d.pos, 0.65, col, 0.45)
		sound(S.SOUNDS.shimmer or S.SOUNDS.chime, d.pos, 0.82, 1.15, nil, { maxDur = 2.4, reverb = true })
		sound(S.SOUNDS.taiko, d.pos, 0.88, 1.05, nil, { bass = true, maxDur = 2.4 })
		sound(S.SOUNDS.chime, d.pos, 0.72, 1.25)
		shake(d.pos, 0.85, 0.45)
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
	if head then
		sound(S.SOUNDS.chime, head.Position, 0.58, 1.48, head, { crisp = true })
		sound(S.SOUNDS.whooshFast or S.SOUNDS.wind, head.Position, 0.32, 1.55, head, { maxDur = 0.7 })
	end
	showToast(("-%d KEGARE  ·  %s hastened"):format(S.HASTE_COST, S.SPELLS[d.id].name), AMBER)
end

FX.denied = function(d)
	showToast(d.why or "Can't cast that now.", RED)
end

FX.mist = function(d)
	local col, col2 = d.color, d.color2 or Color3.fromRGB(205, 232, 248)
	local holder = anchoredPart({ Size = Vector3.new(d.radius * 1.85, 1.2, d.radius * 1.85), Transparency = 1, CFrame = CFrame.new(d.pos + Vector3.new(0, 1.5, 0)) })
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/smoke_main.dds"
	pe.Color = ColorSequence.new(d.skinId and col or Color3.fromRGB(205, 235, 250), col2)
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 5.5), NumberSequenceKeypoint.new(1, 10.5) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.44), NumberSequenceKeypoint.new(1, 1) })
	pe.Lifetime = NumberRange.new(1.6, 2.6); pe.Speed = NumberRange.new(1.2, 3.6)
	pe.Shape = Enum.ParticleEmitterShape.Box; pe.Rate = 62; pe.Parent = holder
	local glint = emitter(holder, col, {
		Shape = Enum.ParticleEmitterShape.Box, Rate = 32, Speed = NumberRange.new(1.5, 4),
		Lifetime = NumberRange.new(0.85, 1.55), Size = NumberSequence.new(0.55, 0.05), Acceleration = Vector3.new(0, 2, 0),
	})
	glint.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	magicSeal(d.pos, col, col2, d.radius, 0.95, 5)
	dualRing(d.pos, col, col2, d.radius * 1.05, 0.85)
	playSkinOr(d.pos, S.SOUNDS.water, 0.88, 1.02, nil, d.sfx, "cast", { maxDur = 2.6 })
	sound(S.SOUNDS.whooshFast or S.SOUNDS.wind, d.pos, 0.62, 0.85, nil, { maxDur = 2.0, reverb = true })
	sound(S.SOUNDS.chime, d.pos, 0.42, 1.28)
	task.delay(math.max(0.5, (d.t or 6) - 0.5), function() pe.Enabled = false; glint.Enabled = false; Debris:AddItem(holder, 2.8) end)
end

FX.hail = function(d)
	local col, col2 = d.color, d.color2 or Color3.new(1, 1, 1)
	local coreCol = d.coreColor or Color3.new(1, 1, 1)
	local dur = d.t or 3.2
	dualRing(d.pos, col, col2, d.radius, 0.72)
	-- Overhead rotating frost magic circle
	magicSeal(d.pos + Vector3.new(0, 15.5, 0), col, coreCol, d.radius * 0.92, dur, 6)
	local holder = anchoredPart({ Size = Vector3.new(d.radius * 1.65, 1, d.radius * 1.65), Transparency = 1, CFrame = CFrame.new(d.pos + Vector3.new(0, 16, 0)) })
	-- Velocity-stretched razor ice lances!
	local pe = emitter(holder, col, {
		Texture = "rbxassetid://6101261905", Orientation = Enum.ParticleOrientation.VelocityParallel, Squash = NumberSequence.new(1.35),
		Color = ColorSequence.new(coreCol, col2), Rate = 165, Speed = NumberRange.new(38, 54), Lifetime = NumberRange.new(0.34, 0.52),
		Size = NumberSequence.new(0.95, 0.25), EmissionDirection = Enum.NormalId.Bottom, Shape = Enum.ParticleEmitterShape.Box, SpreadAngle = Vector2.new(6, 6),
	})
	playSkinOr(d.pos, S.SOUNDS.iceFreeze or S.SOUNDS.crack, 0.92, 1.12, nil, d.sfx, "cast", { maxDur = dur + 0.4, crisp = true })
	sound(S.SOUNDS.glassStress or S.SOUNDS.steelRing, d.pos, 0.68, 1.25, nil, { crisp = true })
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < dur do
			local ang = math.random() * math.pi * 2
			local rr = math.random() * d.radius * 0.78
			local hitP = d.pos + Vector3.new(math.cos(ang) * rr, 0.2, math.sin(ang) * rr)
			ring(hitP, col, 2.8, 0.30, { color2 = coreCol, width = 0.28 })
			sparkBurst(hitP + Vector3.new(0, 0.5, 0), col, coreCol, 12, 18, 0.38, { squash = 0.85 })
			sound(S.SOUNDS.crack, hitP, 0.48, 1.45 + math.random() * 0.38, nil, { crisp = true })
			task.wait(0.38)
		end
	end)
	task.delay(dur, function() pe.Enabled = false; Debris:AddItem(holder, 1.2) end)
end

FX.mirror = function(d)
	local col, col2 = d.color, d.color2 or Color3.new(1, 1, 1)
	local coreCol = d.coreColor or Color3.new(1, 1, 1)
	magicSeal(d.pos, col, coreCol, d.radius, 1.05, 6)
	dualRing(d.pos, col, col2, d.radius * 1.1, 0.95)
	flash(d.pos + Vector3.new(0, 0.8, 0), col, d.radius * 0.72, 0.52, coreCol)
	sparkBurst(d.pos + Vector3.new(0, 0.6, 0), col, coreCol, 34, 18, 0.52, { accel = Vector3.new(0, 10, 0) })
	playSkinOr(d.pos, S.SOUNDS.shimmer or S.SOUNDS.chime, 0.82, 1.12, nil, d.sfx, "cast", { maxDur = 2.6, reverb = true })
	sound(S.SOUNDS.waterSplash or S.SOUNDS.water, d.pos, 0.65, 1.22, nil, { maxDur = 1.8 })
	sound(S.SOUNDS.ward, d.pos, 0.62, 1.18)
end

FX.mirrorPulse = function(d)
	local col, col2 = d.color, d.color2 or Color3.new(1, 1, 1)
	dualRing(d.pos, col, col2, d.radius or 9, 0.68)
	sparkBurst(d.pos + Vector3.new(0, 0.8, 0), col, col2, 20, 16, 0.42, { accel = Vector3.new(0, 8, 0) })
	playSkinOr(d.pos, S.SOUNDS.chime, 0.48, 1.38, nil, d.sfx, "burst", { reverb = true })
	sound(S.SOUNDS.glassStress or S.SOUNDS.chime, d.pos, 0.25, 1.5, nil, { maxDur = 0.8 })
end

FX.serpent = function(d)
	local col, col2 = d.color, d.color2 or Color3.new(1, 1, 1)
	local coreCol = d.coreColor or Color3.new(1, 1, 1)
	local dir = d.dir or Vector3.new(0, 0, -1)
	local L = d.length or 36
	magicSeal(d.pos, col, coreCol, 8.5, 0.72, 6)
	dualRing(d.pos, col, col2, 8.5, 0.62)
	playSkinOr(d.pos, S.SOUNDS.waterWave or S.SOUNDS.water, 1.05, 0.96, nil, d.sfx, "cast", { bass = true, maxDur = 3.2 })
	sound(S.SOUNDS.voidHum, d.pos, 0.78, 1.25, nil, { maxDur = 1.9, reverb = true })
	sound(S.SOUNDS.waterBurst or S.SOUNDS.water, d.pos, 0.85, 0.95)
	shake(d.pos, 0.78, 0.58)
	-- Twin surging water-dragon Beam ribbons racing down the street!
	local ribbonHost = anchoredPart({ Size = Vector3.one * 0.2, Transparency = 1, CFrame = CFrame.lookAt(d.pos + Vector3.new(0, 2.2, 0), d.pos + Vector3.new(0, 2.2, 0) + dir) })
	local rBeams = {}
	for strand = -1, 1, 2 do
		local prev = nil
		for s = 0, 8 do
			local frac = s / 8
			local att = Instance.new("Attachment")
			att.Position = Vector3.new(math.sin(frac * math.pi * 3) * 2.8 * strand, math.cos(frac * math.pi * 2) * 1.4, -frac * L)
			att.Parent = ribbonHost
			if prev then
				local b = Instance.new("Beam")
				b.Attachment0, b.Attachment1 = prev, att
				b.FaceCamera = true; b.LightEmission = 1; b.LightInfluence = 0; b.Brightness = 2.6
				b.Width0 = 1.65; b.Width1 = 1.35
				b.Color = ColorSequence.new(coreCol, col)
				b.Transparency = NumberSequence.new(0.14)
				b.Parent = ribbonHost
				table.insert(rBeams, b)
			end
			prev = att
		end
	end
	task.delay(0.62, function()
		local t0 = os.clock()
		while os.clock() - t0 < 0.45 and ribbonHost.Parent do
			local u = (os.clock() - t0) / 0.45
			for _, b in ipairs(rBeams) do b.Transparency = NumberSequence.new(0.14 + u * 0.86) end
			RunService.RenderStepped:Wait()
		end
		if ribbonHost.Parent then ribbonHost:Destroy() end
	end)
	Debris:AddItem(ribbonHost, 1.2)
	-- Surging dragon wake rings & crashing foam sprays
	task.spawn(function()
		for s = 1, 8 do
			local p = d.pos + dir * (L * (s / 8))
			ring(p, col, 5.2 + s * 0.42, 0.48, { color2 = coreCol, spin = 4.2 })
			sparkBurst(p + Vector3.new(0, 1.4, 0), col, coreCol, 18, 24, 0.58, { accel = Vector3.new(0, -14, 0) })
			if s == 3 or s == 6 or s == 8 then
				sound(S.SOUNDS.waterSplash or S.SOUNDS.earthSlam, p, 0.65, 1.0 + s * 0.04, nil, { maxDur = 1.5 })
			end
			task.wait(0.07)
		end
	end)
end

FX.blades = function(d)
	local from, col, col2 = d.from, d.color, d.color2 or Color3.new(1, 1, 1)
	local coreCol = d.coreColor or Color3.new(1, 1, 1)
	playSkinOr(from, S.SOUNDS.blade, 0.96, 1.32, nil, d.sfx, "cast", { crisp = true })
	sound(S.SOUNDS.steelRing, from, 0.72, 1.58, nil, { crisp = true })
	sound(S.SOUNDS.whooshFast or S.SOUNDS.wind, from, 0.48, 1.45, nil, { maxDur = 0.9 })
	local src = Assets:FindFirstChild("SK_Yaiba")
	for _, dst in ipairs(d.targets or {}) do
		local dist = (dst - from).Magnitude
		local t = math.clamp(dist / 138, 0.06, 0.42)
		local p = anchoredPart({ Size = Vector3.new(0.24, 0.24, 2.8), Material = Enum.Material.Neon, Color = col, CFrame = CFrame.lookAt(from, dst) })
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Position, a1.Position = Vector3.new(0, 0.30, 0), Vector3.new(0, -0.30, 0)
		a0.Parent, a1.Parent = p, p
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = a0, a1
		tr.Color = ColorSequence.new(coreCol, col2)
		tr.LightEmission = 1; tr.Lifetime = 0.20; tr.Transparency = NumberSequence.new(0.06, 1); tr.Parent = p
		local bModel = src and src:Clone()
		if bModel then bModel:ScaleTo(0.48); bModel:PivotTo(CFrame.lookAt(from, dst)); bModel.Parent = localFx end
		TweenService:Create(p, TweenInfo.new(t, Enum.EasingStyle.Linear), { CFrame = CFrame.lookAt(dst, dst + (dst - from)) }):Play()
		task.spawn(function()
			local t0 = os.clock()
			while os.clock() - t0 < t do
				local a = math.clamp((os.clock() - t0) / t, 0, 1)
				if bModel and bModel.Parent then bModel:PivotTo(CFrame.lookAt(from:Lerp(dst, a), dst)) end
				RunService.RenderStepped:Wait()
			end
			if bModel and bModel.Parent then bModel:Destroy() end
			flash(dst, col, 3.0, 0.22, coreCol)
			slashArc(dst, col, coreCol, 3.8, math.random() * math.pi * 2, (math.random() - 0.5) * 60, 0.22)
			sparkBurst(dst, col, coreCol, 16, 26, 0.40)
			sound(S.SOUNDS.steelRing, dst, 0.42, 1.7 + math.random() * 0.25, nil, { crisp = true })
		end)
		Debris:AddItem(p, t + 0.25)
	end
end

FX.lightning = function(d)
	local pts = d.points or {}
	if #pts < 2 then return end
	local col, col2 = d.color, d.color2 or Color3.new(1, 1, 1)
	local coreCol = d.coreColor or Color3.new(1, 1, 1)
	playSkinOr(pts[2], S.SOUNDS.thunder, 1.2, 1.02, nil, d.sfx, "cast", { bass = true, reverb = true })
	sound(S.SOUNDS.electric, pts[2], 0.95, 1.08, nil, { crisp = true, maxDur = 1.5 })
	sound(S.SOUNDS.thunderLow, pts[2], 0.85, 0.92, nil, { bass = true })
	shake(pts[2], 1.05, 0.48)
	worldBloomPulse(pts[2], 0.65, col, 0.34)
	dualRing(pts[2] - Vector3.new(0, 1.2, 0), col, coreCol, 12.5, 0.56)
	groundCracks(pts[2] - Vector3.new(0, 1.3, 0), col, 8.5, 5, 1.0)
	pillar(pts[2] - Vector3.new(0, 1.5, 0), col, coreCol, 2.8, 36, 0.34, false)
	-- Heaven-to-earth primary sky bolt + forked chain arcs between every hit target!
	lightningFork(pts[2] + Vector3.new((math.random() - 0.5) * 8, 48, (math.random() - 0.5) * 8), pts[2], col, coreCol, 0.72, 3, 0.38)
	for i = 1, #pts - 1 do
		lightningFork(pts[i], pts[i + 1], col, coreCol, 0.52, 2, 0.36)
		flash(pts[i + 1], col, 7.0, 0.32, coreCol)
		sparkBurst(pts[i + 1], col, coreCol, 28, 32, 0.60, { squash = 1.1 })
	end
end

FX.chains = function(d)
	local col, col2 = d.color, d.color2 or Color3.fromRGB(255, 220, 140)
	local coreCol = d.coreColor or Color3.new(1, 1, 1)
	local rad = d.radius or 8
	magicSeal(d.pos, col, col2, rad, 0.95, 6)
	dualRing(d.pos, col, col2, rad * 1.08, 0.65)
	flash(d.pos + Vector3.new(0, 1.2, 0), col, rad * 0.65, 0.40, coreCol)
	-- 6 glowing iron-gold binding chains snapping taut inward toward center!
	local host = anchoredPart({ Size = Vector3.one * 0.2, Transparency = 1, CFrame = CFrame.new(d.pos + Vector3.new(0, 1.6, 0)) })
	local centerAtt = Instance.new("Attachment"); centerAtt.Parent = host
	local chainBeams = {}
	for i = 1, 6 do
		local a = (i / 6) * math.pi * 2
		local outAtt = Instance.new("Attachment")
		outAtt.Position = Vector3.new(math.cos(a) * rad * 1.15, -1.2, math.sin(a) * rad * 1.15)
		outAtt.Parent = host
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = outAtt, centerAtt
		b.FaceCamera = true; b.LightEmission = 1; b.LightInfluence = 0; b.Brightness = 2.6
		b.Width0 = 0.42; b.Width1 = 0.26
		b.Color = ColorSequence.new(col, coreCol)
		b.Parent = host
		table.insert(chainBeams, { att = outAtt, beam = b, a = a })
	end
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < 0.75 and host.Parent do
			local u = (os.clock() - t0) / 0.75
			local pull = 1 - math.clamp(u / 0.22, 0, 1) * 0.22
			local tr = u > 0.55 and ((u - 0.55) / 0.45) or 0.08
			for _, item in ipairs(chainBeams) do
				item.att.Position = Vector3.new(math.cos(item.a) * rad * 1.15 * pull, -1.2 + u * 0.8, math.sin(item.a) * rad * 1.15 * pull)
				item.beam.Transparency = NumberSequence.new(math.clamp(tr, 0, 1))
			end
			RunService.RenderStepped:Wait()
		end
		if host.Parent then host:Destroy() end
	end)
	Debris:AddItem(host, 0.9)
	sparkBurst(d.pos + Vector3.new(0, 1.2, 0), col, coreCol, 36, 26, 0.52)
	playSkinOr(d.pos, S.SOUNDS.chain, 1.0, 0.88, nil, d.sfx, "cast", { crisp = true })
	sound(S.SOUNDS.metalWarp or S.SOUNDS.steelRing, d.pos, 0.75, 0.95, nil, { maxDur = 1.8, reverb = true })
	sound(S.SOUNDS.steelRing, d.pos, 0.75, 0.78)
	shake(d.pos, 0.58, 0.38)
end

FX.greatsword = function(d)
	local col, col2 = d.color, d.color2 or Color3.fromRGB(255, 240, 180)
	local coreCol = d.coreColor or Color3.new(1, 1, 1)
	local rad = d.radius or 14
	-- Overhead golden Heaven Portal seal + colossal Odachi shockwave + ground fissures!
	magicSeal(d.pos + Vector3.new(0, 26, 0), col, coreCol, rad * 0.95, 0.95, 6)
	magicSeal(d.pos, col, col2, rad * 1.18, 0.88, 6)
	pillar(d.pos, col, coreCol, rad * 0.62, 42, 0.75, true)
	dualRing(d.pos, col, col2, rad * 1.38, 0.78)
	slashArc(d.pos + Vector3.new(0, 3.2, 0), col, coreCol, rad * 0.85, math.random() * math.pi * 2, 18, 0.42)
	groundCracks(d.pos, col, rad * 1.15, 8, 1.8)
	flash(d.pos + Vector3.new(0, 2.5, 0), col, rad * 1.15, 0.50, coreCol)
	dust(CFrame.new(d.pos + Vector3.new(0, 0.6, 0)), Vector3.new(rad, 1.2, rad), 68)
	sparkBurst(d.pos + Vector3.new(0, 2.0, 0), col, coreCol, 72, 42, 0.82)
	worldBloomPulse(d.pos, 0.82, col, 0.55)
	playSkinOr(d.pos, S.SOUNDS.celestial, 1.12, 0.92, nil, d.sfx, "cast", { reverb = true })
	sound(S.SOUNDS.taiko, d.pos, 1.05, 0.84, nil, { bass = true, maxDur = 3.0 })
	sound(S.SOUNDS.earthSlam, d.pos, 1.18, 0.62, nil, { bass = true })
	sound(S.SOUNDS.steelRing, d.pos, 0.85, 0.72, nil, { reverb = true })
	shake(d.pos, 1.35, 0.75)
end

FX.yomi = function(d)
	local col, col2 = d.color, d.color2 or Color3.fromRGB(120, 32, 190)
	local coreCol = d.coreColor or Color3.new(1, 1, 1)
	local rad = d.radius or 15
	if d.phase == "arm" then
		magicSeal(d.pos, col, col2, rad, 1.05, 6)
		dualRing(d.pos, col, col2, rad * 1.12, 1.02)
		-- Pitch-black Event Horizon singularity orb + accretion ring + 8 inward gravity Beams!
		local core = anchoredPart({
			Shape = Enum.PartType.Ball, Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(4, 2, 10),
			Size = Vector3.one * 0.6, CFrame = CFrame.new(d.pos + Vector3.new(0, 3.0, 0)),
		})
		local halo = anchoredPart({
			Shape = Enum.PartType.Ball, Material = Enum.Material.ForceField, Color = col, Transparency = 0.15,
			Size = Vector3.one * 1.2, CFrame = core.CFrame,
		})
		TweenService:Create(core, TweenInfo.new(0.92, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = Vector3.one * 4.4 }):Play()
		TweenService:Create(halo, TweenInfo.new(0.92, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = Vector3.one * 5.8 }):Play()
		local cAtt = Instance.new("Attachment"); cAtt.Parent = core
		for i = 1, 8 do
			local a = (i / 8) * math.pi * 2
			local oAtt = Instance.new("Attachment")
			oAtt.Position = Vector3.new(math.cos(a) * rad * 0.9, (math.random() - 0.5) * 6, math.sin(a) * rad * 0.9)
			oAtt.Parent = core
			local b = Instance.new("Beam")
			b.Attachment0, b.Attachment1 = oAtt, cAtt
			b.CurveSize0 = 4; b.CurveSize1 = -4
			b.FaceCamera = true; b.LightEmission = 1; b.LightInfluence = 0; b.Brightness = 2.4
			b.Width0 = 0.55; b.Width1 = 0.12
			b.Color = ColorSequence.new(col2, coreCol)
			b.Parent = core
		end
		local pe = emitter(core, col, {
			Color = ColorSequence.new(coreCol, col2), Rate = 120, Speed = NumberRange.new(-16, -9),
			Lifetime = NumberRange.new(0.45, 0.78), Size = NumberSequence.new(1.3, 0.12),
		})
		task.delay(0.94, function()
			pe.Enabled = false
			if core.Parent then TweenService:Create(core, TweenInfo.new(0.08), { Size = Vector3.one * 0.2, Transparency = 1 }):Play() end
			if halo.Parent then TweenService:Create(halo, TweenInfo.new(0.08), { Size = Vector3.one * 0.3, Transparency = 1 }):Play() end
		end)
		Debris:AddItem(core, 1.15); Debris:AddItem(halo, 1.15)
		playSkinOr(d.pos, S.SOUNDS.voidHum, 1.0, 0.92, nil, d.sfx, "cast", { maxDur = 1.25, reverb = true })
		sound(S.SOUNDS.metalWarp or S.SOUNDS.ward, d.pos, 0.85, 0.75, nil, { maxDur = 1.2, reverb = true })
	else
		pillar(d.pos, col, coreCol, rad * 0.78, 44, 0.82, true)
		flash(d.pos + Vector3.new(0, 2.5, 0), col, rad * 1.72, 0.56, coreCol)
		dualRing(d.pos, col, col2, rad * 1.55, 0.86)
		groundCracks(d.pos, col, rad * 1.25, 8, 1.9)
		task.delay(0.12, function() ring(d.pos + Vector3.new(0, 0.4, 0), coreCol, rad * 1.25, 0.62, { color2 = col, spin = -4.5 }) end)
		local holder = anchoredPart({ Size = Vector3.one * 0.3, Transparency = 1, CFrame = CFrame.new(d.pos + Vector3.new(0, 1.5, 0)) })
		emitter(holder, col, { Color = ColorSequence.new(coreCol, col2), Speed = NumberRange.new(18, 42), Size = NumberSequence.new(3.4, 0.2), Lifetime = NumberRange.new(0.48, 0.98) }):Emit(84)
		sparkBurst(d.pos + Vector3.new(0, 2, 0), col, coreCol, 85, 48, 0.88)
		worldBloomPulse(d.pos, 1.05, col, 0.68)
		Debris:AddItem(holder, 1.6)
		playSkinOr(d.pos, S.SOUNDS.taiko, 1.25, 0.78, nil, d.sfx, "burst", { bass = true, reverb = true, maxDur = 3.8 })
		sound(S.SOUNDS.thunderLow, d.pos, 1.15, 0.74, nil, { bass = true })
		sound(S.SOUNDS.electric, d.pos, 0.82, 0.82, nil, { maxDur = 1.4 })
		shake(d.pos, 1.5, 0.82)
	end
end

FX.crow = function(d)
	local col, col2 = d.color, d.color2 or Color3.fromRGB(255, 160, 180)
	local coreCol = d.coreColor or Color3.new(1, 1, 1)
	flash(d.pos, col, 4.2, 0.32, coreCol)
	magicSeal(d.pos, col, col2, 5.2, 0.55, 5)
	ring(d.pos, col, 5.2, 0.42, { color2 = col2, spin = 4.8 })
	sparkBurst(d.pos, col, col2, 32, 26, 0.52, { squash = 0.95 })
	playSkinOr(d.pos, S.SOUNDS.whooshFast or S.SOUNDS.wind, 0.92, 1.25, nil, d.sfx, "cast", { maxDur = 1.5 })
	sound(S.SOUNDS.blade, d.pos, 0.68, 1.48, nil, { crisp = true })
	sound(S.SOUNDS.ghostSting or S.SOUNDS.chime, d.pos, 0.48, 1.35, nil, { maxDur = 1.6, reverb = true })
end

FX.crowHit = function(d)
	local col, col2 = d.color, d.color2 or Color3.new(1, 1, 1)
	flash(d.pos, col, 4.2, 0.26, col2)
	slashArc(d.pos, col, col2, 4.6, math.random() * math.pi * 2, 35, 0.24)
	sparkBurst(d.pos, col, col2, 22, 24, 0.44)
	playSkinOr(d.pos, S.SOUNDS.blade, 0.70, 1.62, nil, d.sfx, "burst", { crisp = true })
	-- Glowing crimson vitality siphon Beam + streaking orb back to caster!
	local cRoot = casterRoot(d.caster)
	if cRoot then
		local srcP = anchoredPart({ Size = Vector3.one * 0.2, Transparency = 1, CFrame = CFrame.new(d.pos) })
		local aStart = Instance.new("Attachment"); aStart.Parent = srcP
		local aEnd = Instance.new("Attachment"); aEnd.Parent = cRoot
		local tether = Instance.new("Beam")
		tether.Attachment0, tether.Attachment1 = aStart, aEnd
		tether.FaceCamera = true; tether.LightEmission = 1; tether.LightInfluence = 0; tether.Brightness = 2.6
		tether.Width0 = 0.36; tether.Width1 = 0.14
		tether.CurveSize0 = 2.5; tether.CurveSize1 = -2.5
		tether.Color = ColorSequence.new(col, col2)
		tether.Parent = srcP
		Debris:AddItem(srcP, 0.42); Debris:AddItem(aEnd, 0.42)

		local orb = anchoredPart({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.62, Material = Enum.Material.Neon, Color = col, CFrame = CFrame.new(d.pos) })
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Position, a1.Position = Vector3.new(0, 0.28, 0), Vector3.new(0, -0.28, 0)
		a0.Parent, a1.Parent = orb, orb
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = a0, a1
		tr.Color = ColorSequence.new(col, col2); tr.LightEmission = 1; tr.Lifetime = 0.24; tr.Transparency = NumberSequence.new(0.08, 1); tr.Parent = orb
		task.spawn(function()
			local t0 = os.clock()
			while os.clock() - t0 < 0.36 and cRoot.Parent do
				local a = math.clamp((os.clock() - t0) / 0.36, 0, 1)
				orb.CFrame = CFrame.new(d.pos:Lerp(cRoot.Position, a) + Vector3.new(0, math.sin(a * math.pi) * 2.8, 0))
				tether.Transparency = NumberSequence.new(math.clamp(a * 0.95, 0, 1))
				RunService.RenderStepped:Wait()
			end
			orb.Transparency = 1; Debris:AddItem(orb, 0.26)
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

	if root then
		local footPos = root.Position - Vector3.new(0, 2.8, 0)
		magicSeal(footPos, col, col2, isMythic and 11.5 or 8.2, dur + 0.15, 6)
		dualRing(footPos, col, coreCol, isMythic and 12.5 or 8.8, dur)
		pillar(footPos, col, coreCol, isMythic and 3.8 or 2.5, isMythic and 26 or 15, dur * 0.88, isMythic)
		sparkBurst(root.Position, col, coreCol, isMythic and 54 or 32, 28, 0.65, { accel = Vector3.new(0, 14, 0) })
		playSkinOr(root.Position, isMythic and S.SOUNDS.celestial or S.SOUNDS.ward, isMythic and 1.15 or 0.92, isMythic and 0.92 or 1.15, nil, d.sfx, "cast", { reverb = true })
		if isMythic then
			sound(S.SOUNDS.voidHum, root.Position, 0.72, 1.05, nil, { maxDur = dur + 0.3, reverb = true })
		end

		local rootJoint = root:FindFirstChild("RootJoint") or (char:FindFirstChild("LowerTorso") and char.LowerTorso:FindFirstChild("Root"))
		local rUA, lUA = char:FindFirstChild("RightUpperArm"), char:FindFirstChild("LeftUpperArm")
		local isR15Cast = (rUA ~= nil and lUA ~= nil)
		local rSh = isR15Cast and rUA:FindFirstChild("RightShoulder") or (torso and torso:FindFirstChild("Right Shoulder"))
		local lSh = isR15Cast and lUA:FindFirstChild("LeftShoulder") or (torso and torso:FindFirstChild("Left Shoulder"))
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
						local upAxis = (rootJoint.Name == "RootJoint") and Vector3.new(0, 0, liftH * env) or Vector3.new(0, liftH * env, 0)
						rootJoint.C0 = r0 * CFrame.new(upAxis)
					end
					if rSh and rs0 and lSh and ls0 then
						if isR15Cast then
							if isRaise then
								rSh.C0 = rs0 * CFrame.Angles(math.rad(138 * env), 0, math.rad(18 * env))
								lSh.C0 = ls0 * CFrame.Angles(math.rad(138 * env), 0, math.rad(-18 * env))
							elseif isSweep then
								rSh.C0 = rs0 * CFrame.Angles(math.rad(88 * env), math.rad(-45 * env), math.rad(30 * env))
								lSh.C0 = ls0 * CFrame.Angles(math.rad(88 * env), math.rad(45 * env), math.rad(-30 * env))
							else
								rSh.C0 = rs0 * CFrame.Angles(math.rad(108 * env), math.rad(28 * env), math.rad(-18 * env))
								lSh.C0 = ls0 * CFrame.Angles(math.rad(108 * env), math.rad(-28 * env), math.rad(18 * env))
							end
						else
							if isRaise then
								rSh.C0 = rs0 * CFrame.Angles(0, 0, math.rad(138 * env))
								lSh.C0 = ls0 * CFrame.Angles(0, 0, math.rad(-138 * env))
							elseif isSweep then
								rSh.C0 = rs0 * CFrame.Angles(math.rad(30 * env), math.rad(55 * env), math.rad(88 * env))
								lSh.C0 = ls0 * CFrame.Angles(math.rad(30 * env), math.rad(-55 * env), math.rad(-88 * env))
							else
								rSh.C0 = rs0 * CFrame.Angles(math.rad(-20 * env), math.rad(-35 * env), math.rad(108 * env))
								lSh.C0 = ls0 * CFrame.Angles(math.rad(-20 * env), math.rad(35 * env), math.rad(-108 * env))
							end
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

		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "SpellCineCC"
		cc.TintColor = Color3.new(1, 1, 1):Lerp(col, isMythic and 0.42 or 0.24)
		cc.Contrast = isMythic and 0.24 or 0.12
		cc.Saturation = isMythic and 0.28 or 0.12
		cc.Brightness = isMythic and -0.06 or 0.02
		cc.Parent = Lighting
		Debris:AddItem(cc, dur + 0.5)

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

-- ★ 0.5% MYTHIC FORBIDDEN VFX: AMATERASU (Solar Eclipse Corona + Heaven-Splitting Sunfire Pillar)
FX.amaterasu = function(d)
	local col = d.color or Color3.fromRGB(255, 214, 72)
	local col2 = d.color2 or Color3.fromRGB(255, 118, 32)
	local coreCol = d.coreColor or Color3.fromRGB(255, 255, 240)
	local r = d.radius or 16
	if d.phase == "charge" then
		-- Overhead Solar Eclipse Orb + Golden Corona + Ground Hexagram Seal + 8 converging sunfire beams!
		local skyCenter = d.pos + Vector3.new(0, 26, 0)
		local eclipse = anchoredPart({
			Shape = Enum.PartType.Ball, Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(10, 6, 12),
			Size = Vector3.one * 2, CFrame = CFrame.new(skyCenter),
		})
		local corona = anchoredPart({
			Shape = Enum.PartType.Ball, Material = Enum.Material.ForceField, Color = col, Transparency = 0.1,
			Size = Vector3.one * 3.5, CFrame = CFrame.new(skyCenter),
		})
		TweenService:Create(eclipse, TweenInfo.new(0.88, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = Vector3.one * 9.5 }):Play()
		TweenService:Create(corona, TweenInfo.new(0.88, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = Vector3.one * 12.2 }):Play()
		Debris:AddItem(eclipse, 1.05); Debris:AddItem(corona, 1.05)

		magicSeal(skyCenter, col, coreCol, r * 1.35, 1.05, 6)
		magicSeal(d.pos, col, col2, r, 1.02, 6)
		dualRing(d.pos, col, col2, r * 1.12, 0.98)
		flash(skyCenter, col, 24, 0.92, coreCol)
		for k = 1, 8 do
			local a = (k - 1) * (math.pi * 2 / 8)
			local skyP = d.pos + Vector3.new(math.cos(a) * r * 0.92, 28, math.sin(a) * r * 0.92)
			local ray = anchoredPart({ Size = Vector3.new(0.36, 0.36, 30), Material = Enum.Material.Neon, Color = coreCol, Transparency = 0.2, CFrame = CFrame.lookAt(skyP:Lerp(d.pos, 0.5), d.pos) })
			TweenService:Create(ray, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.lookAt(d.pos + Vector3.new(0, 13, 0), d.pos), Size = Vector3.new(0.95, 0.95, 28), Transparency = 0.85 }):Play()
			Debris:AddItem(ray, 0.96)
		end
		playSkinOr(d.pos, S.SOUNDS.celestial, 1.18, 1.08, nil, d.sfx, "cast", { reverb = true })
		sound(S.SOUNDS.shimmer or S.SOUNDS.chime, d.pos, 0.95, 0.92, nil, { maxDur = 2.2, reverb = true })
	else
		-- Colossal 3-Tier Heaven-Splitting Sunfire Pillar + Spiraling Solar Helix + Blinding Bloom!
		pillar(d.pos, col2, col, r * 1.18, 90, 1.25, true)
		pillar(d.pos, col, coreCol, r * 0.62, 94, 1.0, false)
		flash(d.pos + Vector3.new(0, 4, 0), coreCol, r * 2.1, 0.72, coreCol)
		dualRing(d.pos, col, col2, r * 1.75, 1.02)
		groundCracks(d.pos, col, r * 1.45, 9, 2.2)
		task.delay(0.14, function() dualRing(d.pos + Vector3.new(0, 0.5, 0), coreCol, col, r * 1.45, 0.85) end)
		local holder = anchoredPart({ Size = Vector3.new(r * 1.25, 1, r * 1.25), Transparency = 1, CFrame = CFrame.new(d.pos + Vector3.new(0, 2, 0)) })
		local pe = emitter(holder, col, {
			Color = ColorSequence.new(coreCol, col2), Shape = Enum.ParticleEmitterShape.Box,
			Speed = NumberRange.new(16, 44), Size = NumberSequence.new(3.0, 0.2), Lifetime = NumberRange.new(0.65, 1.45), Acceleration = Vector3.new(0, 26, 0),
		})
		pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		pe:Emit(110)
		sparkBurst(d.pos + Vector3.new(0, 3, 0), col, coreCol, 95, 52, 1.0, { accel = Vector3.new(0, 18, 0) })
		worldBloomPulse(d.pos, 1.20, col, 0.80)
		Debris:AddItem(holder, 1.9)
		playSkinOr(d.pos, S.SOUNDS.taiko, 1.30, 0.82, nil, d.sfx, "burst", { bass = true, reverb = true, maxDur = 4.2 })
		sound(S.SOUNDS.thunderLow, d.pos, 1.25, 0.76, nil, { bass = true })
		sound(S.SOUNDS.electric, d.pos, 0.95, 0.90, nil, { maxDur = 1.6 })
		sound(S.SOUNDS.firePass or S.SOUNDS.burst, d.pos, 0.90, 0.72, nil, { maxDur = 2.6 })
		shake(d.pos, 1.65, 0.92)
	end
end

-- ★ 0.5% MYTHIC FORBIDDEN VFX: TSUKUYOMI (Blood-Moon Time-Stop Domain + Curved Crescent Slashes + Glass Shatter)
FX.tsukuyomi = function(d)
	local col = d.color or Color3.fromRGB(238, 42, 102)
	local col2 = d.color2 or Color3.fromRGB(108, 44, 215)
	local coreCol = d.coreColor or Color3.fromRGB(255, 224, 238)
	local r = d.radius or 22
	if d.phase == "open" then
		local dur = d.duration or 4.2
		-- Expanding Crimson-Indigo Blood-Moon Domain + Hovering Blood-Moon Orb at zenith!
		local dome = anchoredPart({ Shape = Enum.PartType.Ball, Size = Vector3.one * 3, Material = Enum.Material.ForceField, Color = col, Transparency = 0.22, CFrame = CFrame.new(d.pos) })
		TweenService:Create(dome, TweenInfo.new(0.45, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = Vector3.one * (r * 2) }):Play()
		local moon = anchoredPart({
			Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = col, Transparency = 0.05,
			Size = Vector3.one * 1.2, CFrame = CFrame.new(d.pos + Vector3.new(0, r * 0.62, 0)),
		})
		local moonLight = Instance.new("PointLight")
		moonLight.Color = col; moonLight.Range = r * 2.2; moonLight.Brightness = 3.2; moonLight.Parent = moon
		TweenService:Create(moon, TweenInfo.new(0.55, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = Vector3.one * 6.4 }):Play()

		magicSeal(d.pos, col, col2, r, dur, 6)
		dualRing(d.pos, col, col2, r * 1.18, 0.95)
		flash(d.pos + Vector3.new(0, 6, 0), col, r * 1.15, 0.58, coreCol)
		-- Ambient floating crimson motes inside the frozen domain
		local mistHolder = anchoredPart({ Size = Vector3.new(r * 1.4, 8, r * 1.4), Transparency = 1, CFrame = CFrame.new(d.pos + Vector3.new(0, 5, 0)) })
		local mPe = emitter(mistHolder, col, {
			Texture = "rbxasset://textures/particles/sparkles_main.dds", Shape = Enum.ParticleEmitterShape.Box,
			Color = ColorSequence.new(coreCol, col2), Rate = 55, Speed = NumberRange.new(0.4, 1.6),
			Lifetime = NumberRange.new(1.2, 2.2), Size = NumberSequence.new(0.65, 0.08),
		})
		-- Local inverted Blood-Moon tint for players standing inside or right beside the domain!
		local myRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local domCC = nil
		if myRoot and (myRoot.Position - d.pos).Magnitude <= r + 14 then
			domCC = Instance.new("ColorCorrectionEffect")
			domCC.Name = "TsukuyomiDomainCC"
			domCC.TintColor = Color3.new(1, 1, 1):Lerp(col, 0.32)
			domCC.Saturation = -0.35
			domCC.Contrast = 0.22
			domCC.Brightness = -0.05
			domCC.Parent = Lighting
		end
		playSkinOr(d.pos, S.SOUNDS.voidHum, 1.12, 0.78, nil, d.sfx, "cast", { maxDur = 2.6, reverb = true })
		sound(S.SOUNDS.metalWarp or S.SOUNDS.ward, d.pos, 0.95, 0.65, nil, { maxDur = 2.4, reverb = true })
		sound(S.SOUNDS.taiko, d.pos, 0.95, 0.72, nil, { bass = true, maxDur = 2.8 })
		shake(d.pos, 1.0, 0.58)
		task.delay(math.max(0.4, dur - 0.15), function()
			mPe.Enabled = false
			if dome.Parent then TweenService:Create(dome, TweenInfo.new(0.28), { Transparency = 1, Size = Vector3.one * (r * 2.4) }):Play() end
			if moon.Parent then TweenService:Create(moon, TweenInfo.new(0.28), { Transparency = 1, Size = Vector3.one * 0.4 }):Play() end
			if domCC and domCC.Parent then
				TweenService:Create(domCC, TweenInfo.new(0.4), { TintColor = Color3.new(1, 1, 1), Saturation = 0, Contrast = 0, Brightness = 0 }):Play()
				Debris:AddItem(domCC, 0.45)
			end
			Debris:AddItem(dome, 0.35); Debris:AddItem(moon, 0.35); Debris:AddItem(mistHolder, 1.5)
		end)
	elseif d.phase == "slash" then
		local pts = d.targets or {}
		local drawPts = {}
		for _, p in ipairs(pts) do table.insert(drawPts, p) end
		for k = 1, math.max(4, 6 - #drawPts) do
			local a = math.random() * math.pi * 2
			local rr = math.random() * r * 0.75
			table.insert(drawPts, d.pos + Vector3.new(math.cos(a) * rr, 2.5 + math.random() * 6.5, math.sin(a) * rr))
		end
		for idx, pt in ipairs(drawPts) do
			if idx > 10 then break end
			local yaw = math.random() * math.pi * 2
			-- Curved crimson crescent moon-blade X-slashes!
			slashArc(pt, col, coreCol, 7.8, yaw, 38, 0.28)
			slashArc(pt, col2, coreCol, 7.2, yaw + 0.55, -38, 0.26)
			sparkBurst(pt, col, coreCol, 16, 28, 0.42)
		end
		playSkinOr(d.pos, S.SOUNDS.bladeHeavy, 1.0, 1.18 + math.random() * 0.22, nil, d.sfx, "burst", { crisp = true })
		sound(S.SOUNDS.steelRing, d.pos, 0.72, 1.38 + math.random() * 0.2, nil, { crisp = true })
		sound(S.SOUNDS.blade, d.pos, 0.78, 1.48)
	else
		-- Domain Glass-Shatter Finale!
		pillar(d.pos, col, coreCol, r * 0.58, 48, 0.82, true)
		flash(d.pos + Vector3.new(0, 3, 0), coreCol, r * 1.65, 0.55, coreCol)
		dualRing(d.pos, col, col2, r * 1.58, 0.90)
		groundCracks(d.pos, col, r * 1.3, 8, 1.9)
		sparkBurst(d.pos + Vector3.new(0, 3, 0), col, coreCol, 95, 52, 0.95)
		-- Spinning crimson-glass shatter diamonds bursting outward!
		for k = 1, 14 do
			local ang = (k / 14) * math.pi * 2 + math.random() * 0.3
			local dir = Vector3.new(math.cos(ang), 0.25 + math.random() * 0.55, math.sin(ang)).Unit
			local shard = anchoredPart({
				Size = Vector3.new(0.18, 1.6 + math.random() * 1.4, 0.8 + math.random() * 0.6),
				Material = Enum.Material.Neon, Color = (k % 2 == 0) and col or coreCol, Transparency = 0.08,
				CFrame = CFrame.new(d.pos + Vector3.new(0, 3 + math.random() * 4, 0)) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6),
			})
			TweenService:Create(shard, TweenInfo.new(0.62, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
				CFrame = shard.CFrame * CFrame.Angles(2.8, 3.4, 2.2) + dir * (r * 1.1),
				Transparency = 1, Size = Vector3.one * 0.08,
			}):Play()
			Debris:AddItem(shard, 0.68)
		end
		worldBloomPulse(d.pos, 1.12, col, 0.72)
		sound(S.SOUNDS.glassStress or S.SOUNDS.crack, d.pos, 1.15, 0.88, nil, { crisp = true, reverb = true })
		sound(S.SOUNDS.crack, d.pos, 1.10, 0.82)
		sound(S.SOUNDS.taiko, d.pos, 1.25, 0.72, nil, { bass = true, reverb = true, maxDur = 3.8 })
		sound(S.SOUNDS.thunderLow, d.pos, 1.18, 0.72, nil, { bass = true })
		shake(d.pos, 1.55, 0.86)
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
