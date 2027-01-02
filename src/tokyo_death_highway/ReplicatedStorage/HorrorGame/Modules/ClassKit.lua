--!nocheck
-- ClassKit (ReplicatedStorage.HorrorGame.Modules, Dec 25 2026): one look for every class screen. The WAR mode (WarClient), the nation
-- classes in the lobby (NationRoster) and in the Highway and the Ward (ClassClient) all draw from here:
--   Kit.card(parent, i, top)   card i of a 4 x 2 board   .count(n, max, mine)   .set{ name, line, gun, gear, bonus, use, acts, army, look, own, prop, on, locked }  .btn
--   Kit.nation(parent, top)    the last place of the board: emblem, name, perk                .set{ key, name, perk, perkLine, line }  .f
--   Kit.tools(parent)          the two tools bottom right     .update(class, label)
--   Kit.note(parent)           tell(text, bad): the short line above the tools
--   Kit.fx{ mine, tell }       what everyone sees and hears of a tool: FX[kind](...)
local RS, Players, RunService, Debris = game:GetService("ReplicatedStorage"), game:GetService("Players"), game:GetService("RunService"), game:GetService("Debris")
local player = Players.LocalPlayer
local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local MK = require(Modules:WaitForChild("MenuKit"))
local KeyCapUI = require(Modules:WaitForChild("KeyCapUI"))
local Perk = require(Modules:WaitForChild("NationPerk"))
local okE, Emblems = pcall(require, Modules:WaitForChild("Emblems", 10))
local C, OSW, W = MK.C, MK.oswald, Enum.FontWeight
local text, frame, new = MK.text, MK.frame, MK.new
local CX, RX = Enum.TextXAlignment.Center, Enum.TextXAlignment.Right
local playerGui = player:WaitForChild("PlayerGui")
local OURS, THEIRS = Color3.fromRGB(64, 156, 255), Color3.fromRGB(255, 66, 46)
local function now() return workspace:GetServerTimeNow() end
local Kit = {}

---------------------------------------------------------------------- the picture on a card
-- the person on the card: your army's uniform, the gun of the class in the hands, standing like a player stands
local LocalAnimations = require(Modules:WaitForChild("LocalAnimations"))
local R6_GRIP = CFrame.new(0, -1, 0) * CFrame.Angles(math.rad(-90), 0, 0)
local function soldierView(card)
	local vp = new("ViewportFrame", { Name = "Soldier", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -4, 1, -2), Size = UDim2.fromOffset(196, 300), ZIndex = 5,
		Ambient = Color3.fromRGB(150, 146, 140), LightColor = Color3.fromRGB(235, 226, 210), LightDirection = Vector3.new(-0.6, -0.7, 0.5), Parent = card })
	local world = new("WorldModel", { Parent = vp })
	local vcam = new("Camera", { FieldOfView = 24, Parent = vp })
	vp.CurrentCamera = vcam
	local shown
	return function(army, look, gun, own, prop)
		local key = tostring(army) .. look .. tostring(gun and gun.modelName)
		if shown == key then return end
		local looks = RS:FindFirstChild("WarLooks")
		local t = looks and looks:FindFirstChild(own and "Own_" .. player.UserId or tostring(army) .. "_" .. look) -- own = your own clothes: the people of the town
		local m = t and t:Clone()
		if not m then world:ClearAllChildren() shown = nil return end
		shown = key
		world:ClearAllChildren()
		local hrp = m:FindFirstChild("HumanoidRootPart")
		if not hrp then return end
		for _, d in ipairs(m:GetDescendants()) do if d:IsA("BasePart") then d.Anchored = false end end
		hrp.Anchored = true
		m:PivotTo(CFrame.new())
		m.Parent = world
		local hand = m:FindFirstChild("RightHand")
		local wm = HG:FindFirstChild("WeaponModel") and gun and gun.modelName and HG.WeaponModel:FindFirstChild(gun.modelName)
		if wm and hand then
			local g = wm:Clone()
			for _, d in ipairs(g:GetDescendants()) do if d:IsA("BasePart") then d.Anchored = false elseif d:IsA("BaseScript") then d:Destroy() end end
			local h = g:FindFirstChild("Handle") or g:FindFirstChildWhichIsA("BasePart", true)
			-- the same grip as in the game (SoldierBrain.gripC0)
			local at = hand:FindFirstChild("RightGripAttachment")
			local c0 = (at and at.CFrame or CFrame.new(0, -0.15, 0) * CFrame.Angles(math.rad(-90), 0, 0)) * R6_GRIP:Inverse()
				* CFrame.new(tonumber(gun.gripPosX) or 0, tonumber(gun.gripPosY) or -1, tonumber(gun.gripPosZ) or 0.1) * CFrame.Angles(math.rad(tonumber(gun.gripRotX) or -81), math.rad(tonumber(gun.gripRotY) or -4), math.rad(tonumber(gun.gripRotZ) or 0))
			g.Parent = m
			new("Motor6D", { Name = "WeaponGrip", Part0 = hand, Part1 = h, C0 = c0, Parent = hand })
		end
		if prop and hand then -- something that is not a gun: { folder, name, where it sits in the hand, size }
			local f = HG:FindFirstChild(prop[1])
			local src = f and f:FindFirstChild(prop[2])
			if src then
				local g = src:Clone()
				if g:IsA("BasePart") then local w = Instance.new("Model") g.Parent = w w.PrimaryPart = g g = w end
				if prop[4] then g:ScaleTo(g:GetScale() * prop[4]) end
				local h = g.PrimaryPart or g:FindFirstChildWhichIsA("BasePart", true)
				local pv = g:GetPivot()
				for _, d in ipairs(g:GetDescendants()) do if d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("LuaSourceContainer") or d:IsA("ParticleEmitter") or d:IsA("Light") then d:Destroy() end end
				for _, d in ipairs(g:GetDescendants()) do
					if d:IsA("BasePart") then
						d.Anchored = false
						if d ~= h then new("Weld", { Part0 = h, Part1 = d, C0 = h.CFrame:ToObjectSpace(d.CFrame), Parent = d }) end
					end
				end
				g.Parent = m
				new("Weld", { Part0 = hand, Part1 = h, C0 = prop[3] * pv:ToObjectSpace(h.CFrame), Parent = h })
			end
		end
		local hum = m:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			local an = hum:FindFirstChildOfClass("Animator") or new("Animator", { Parent = hum })
			local id = LocalAnimations.get(gun and (gun.twoHanded and "Weapon/Rifle Idle" or "Weapon/Pistol Idle") or prop and "Weapon/Pistol Idle" or "Player/Fight Stance", m)
			if id then pcall(function() local tr = an:LoadAnimation(new("Animation", { AnimationId = id })) tr.Looped = true tr:Play(0) end) end
		end
		local p = hrp.Position + Vector3.new(0, 0.75, 0)
		vcam.CFrame = CFrame.lookAt(p + CFrame.Angles(0, math.rad((gun or prop) and 24 or -28), 0):VectorToWorldSpace(Vector3.new(0, 0.5, -12.4)), p)
	end
end

Kit.soldier = soldierView -- a soldier with his gun, turned to you; the frame is card.Soldier
function Kit.card(parent, i, top)
	local x, y = 150 + ((i - 1) % 4) * 409, top + math.floor((i - 1) / 4) * 362
	local b = new("TextButton", { Name = "Card" .. i, Text = "", AutoButtonColor = false, BorderSizePixel = 0, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(393, 344), BackgroundColor3 = C.PANEL, BackgroundTransparency = 0.12, ZIndex = 4, Parent = parent })
	local st = MK.stroke(b, C.BONE, 0.85, 1.5)
	local nm = text(b, "", { font = OSW(W.Bold), size = 30, sz = UDim2.fromOffset(330, 40), pos = UDim2.fromOffset(20, 14), z = 6 })
	text(b, tostring(i), { font = OSW(W.Medium), size = 24, color = C.DIM, x = RX, sz = UDim2.fromOffset(60, 30), pos = UDim2.new(1, -22, 0, 20), anchor = Vector2.new(1, 0), z = 6 })
	local ln = text(b, "", { font = MK.typewriter(), size = 18, color = C.SOFT, sz = UDim2.fromOffset(360, 24), pos = UDim2.fromOffset(20, 54), z = 6 })
	local img = new("ImageLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 86), Size = UDim2.fromOffset(200, 82), ScaleType = Enum.ScaleType.Fit, ZIndex = 6, Parent = b })
	local who = soldierView(b)
	local gear = text(b, "", { size = 17, color = C.BONE, sz = UDim2.fromOffset(166, 44), pos = UDim2.fromOffset(20, 176), z = 7 })
	gear.TextWrapped, gear.TextYAlignment = true, Enum.TextYAlignment.Top
	local uses = text(b, "", { size = 16, color = C.SOFT, sz = UDim2.fromOffset(160, 112), pos = UDim2.fromOffset(20, 224), z = 7, rich = true })
	uses.TextYAlignment, uses.TextWrapped = Enum.TextYAlignment.Top, true
	local shade = frame(b, { Name = "Shade", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.INK, BackgroundTransparency = 1, ZIndex = 8 })
	local lock = text(b, "", { font = OSW(W.Bold), size = 20, color = C.ACCENT, x = RX, sz = UDim2.fromOffset(200, 26), pos = UDim2.new(1, -20, 0, 84), anchor = Vector2.new(1, 0), z = 9 })
	new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.35, Parent = lock })
	local function set(d)
		b.Visible = d ~= nil
		if not d then return end
		nm.Text, ln.Text = MK.track(d.name), d.line or ""
		st.Color, st.Transparency, st.Thickness = d.on and C.ACCENT or C.BONE, d.on and 0 or 0.85, d.on and 3 or 1.5
		nm.TextColor3 = d.on and C.BONE or C.SOFT
		img.Image = d.gun and d.gun.icon or ""
		-- no gun: the text moves up
		local up = d.gun and 0 or -84
		gear.Position, uses.Position, uses.Size = UDim2.fromOffset(20, 176 + up), UDim2.fromOffset(20, (d.gear or "") == "" and 176 + up or 224 + up), UDim2.fromOffset(d.gun and 160 or 178, 112 - up)
		gear.Text = d.gear or ""
		local u = {}
		for _, e in ipairs(d.bonus or {}) do u[#u + 1] = ('<font color="#DCD6CA">%s</font>'):format(e) end
		local many = #(d.use or {}) > 4 -- (Jan 2 2027) the words are on the [Q] wheel
		for _, e in ipairs(d.use or {}) do if e.quiet then continue end u[#u + 1] = ('<font color="#CEAE74">%s</font>  %s'):format(e.name, many and "" or e.line) end
		for _, e in ipairs(d.acts or {}) do if e.cd > 3 then u[#u + 1] = ('<font color="#CEAE74">%s</font>'):format(e.name) end end
		uses.Text = table.concat(u, "\n")
		shade.BackgroundTransparency = d.locked and 0.45 or 1
		lock.Text = d.locked or ""
		who(d.army, d.look or "", d.gun, d.own, d.prop)
	end
	-- how many of your side already are one (max = nil: as many as want to)
	local function count(n, max, mine)
		local full = max ~= nil and n >= max and not mine
		lock.Text = max == nil and "" or full and ("FULL   %d / %d"):format(n, max) or ("%d / %d"):format(n, max)
		lock.TextColor3 = full and C.ACCENT or mine and C.BONE or C.SOFT
		shade.BackgroundTransparency = full and 0.45 or 1
		return full
	end
	return { btn = b, set = set, count = count }
end

function Kit.nation(parent, top)
	local f = frame(parent, { Position = UDim2.fromOffset(150 + 3 * 409, top + 362), Size = UDim2.fromOffset(393, 344), BackgroundTransparency = 1, ZIndex = 4 })
	local em = new("ImageLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.fromOffset(128, 128), ScaleType = Enum.ScaleType.Fit, ZIndex = 5, Parent = f })
	local who = text(f, "", { font = OSW(W.Bold), size = 26, x = CX, sz = UDim2.new(1, 0, 0, 34), pos = UDim2.fromOffset(0, 144), z = 5 })
	local pn = text(f, "", { font = OSW(W.Bold), size = 21, color = C.AMBER, x = CX, sz = UDim2.new(1, 0, 0, 28), pos = UDim2.fromOffset(0, 188), z = 5 })
	local pl = text(f, "", { size = 18, color = C.BONE, x = CX, sz = UDim2.new(1, -40, 0, 46), pos = UDim2.fromOffset(20, 218), z = 5 })
	pl.TextWrapped, pl.TextYAlignment = true, Enum.TextYAlignment.Top
	local say = text(f, "", { font = MK.typewriter(), size = 17, color = C.SOFT, x = CX, sz = UDim2.new(1, -40, 0, 46), pos = UDim2.fromOffset(20, 268), z = 5 })
	say.TextWrapped, say.TextYAlignment = true, Enum.TextYAlignment.Top
	return { f = f, set = function(d)
		em.Image = Kit.emblem(d.key)
		who.Text, pn.Text, pl.Text, say.Text = MK.track(d.name), d.perk or "", d.perkLine or "", d.line or ""
	end }
end
function Kit.emblem(key)
	local id = okE and Emblems.ID and Emblems.ID[key or ""]
	return id and ("rbxassetid://" .. tostring(id):gsub("%D", "")) or ""
end

---------------------------------------------------------------------- bottom right: the two tools of your class
function Kit.note(root)
	-- a short line above the abilities: why something did not work
	local note = frame(root, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromOffset(1896, 580), Size = UDim2.fromOffset(280, 40), BackgroundColor3 = C.INK, BackgroundTransparency = 0.2, Visible = false })
	local noteBar = frame(note, { Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = C.ACCENT })
	local noteT = text(note, "", { font = OSW(W.Medium), size = 19, x = CX, sz = UDim2.fromScale(1, 1), z = 3 })
	local noteAt = 0
	local function tell(t, bad)
		noteAt += 1
		local me = noteAt
		noteT.Text, noteBar.BackgroundColor3 = t, bad and C.ACCENT or C.AMBER
		note.Size = UDim2.fromOffset(math.max(280, noteT.TextBounds.X + 40), 40)
		note.Visible = true
		if bad then MK.sound(MK.SND.deny or MK.SND.click, 0.25) end
		task.delay(2.6, function() if noteAt == me then note.Visible = false end end)
	end
	return tell
end
function Kit.tools(root, keys)
	keys = keys or { "U", "I" }
	-- what your class can call
	local abil = frame(root, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromOffset(1896, 760), Size = UDim2.fromOffset(300, 140), BackgroundTransparency = 1 })
	local slots = {}
	for i = 1, 2 do
		local f = frame(abil, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 0, 1, -(2 - i) * 62), Size = UDim2.fromOffset(280, 54), BackgroundColor3 = C.INK, BackgroundTransparency = 0.25, Visible = false, ClipsDescendants = true })
		local fill = frame(f, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.PANEL, BackgroundTransparency = 0.2 })
		local k = KeyCapUI.hint(f, keys[i], "", 28)
		k.Position = UDim2.fromOffset(10, 13)
		local t = text(f, "", { font = OSW(W.Bold), size = 21, sz = UDim2.fromOffset(180, 26), pos = UDim2.fromOffset(54, 14), z = 4 })
		local cd = text(f, "", { font = OSW(W.Medium), size = 20, color = C.AMBER, x = RX, sz = UDim2.fromOffset(60, 26), pos = UDim2.new(1, -12, 0, 14), anchor = Vector2.new(1, 0), z = 4 })
		slots[i] = { f = f, fill = fill, t = t, cd = cd }
	end
	local perkHint = text(abil, "", { font = OSW(W.Bold), size = 17, color = C.AMBER, x = RX, sz = UDim2.fromOffset(300, 22), pos = UDim2.new(1, 0, 0, -2), anchor = Vector2.new(1, 0) })
	local clsHint = text(abil, "", { font = OSW(W.Medium), size = 18, color = C.SOFT, x = RX, sz = UDim2.fromOffset(300, 22), pos = UDim2.new(1, 0, 0, -26), anchor = Vector2.new(1, 0) })
	local T = { frame = abil }
	function T.update(cls, label)
		for i, s in ipairs(slots) do
			local u = cls and cls.use and cls.use[i]
			s.f.Visible = u ~= nil
			if u then
				local w = math.max(0, (player:GetAttribute("WarReady_" .. u.id) or 0) - now())
				s.t.Text, s.t.TextColor3 = u.name, w > 0 and C.DIM or C.BONE
				s.cd.Text = w > 0 and tostring(math.ceil(w)) or ""
				s.fill.Size = UDim2.fromScale(u.cd > 0 and math.clamp(1 - w / u.cd, 0, 1) or 1, 1)
			end
		end
		clsHint.Text = label or ""
		local pk = Perk.of(player)
		perkHint.Text, perkHint.TextColor3 = pk.name or "", player:GetAttribute("PerkOn") ~= false and C.AMBER or C.DIM -- grey while it does nothing
	end
	return T
end

---------------------------------------------------------------------- what everyone sees and hears
local spotted = setmetatable({}, { __mode = "k" })
local function spotMark(m, dur)
	local car = m and m:FindFirstChild("Chassis")
	local r = car or m and m:FindFirstChild("HumanoidRootPart")
	if not r then return end
	if spotted[m] then spotted[m]:Destroy() end
	-- only the outline, through walls: no shape over the head (Alex)
	local line = new("Highlight", { Name = "MarkLine", Adornee = m, DepthMode = Enum.HighlightDepthMode.AlwaysOnTop, FillTransparency = 1, OutlineColor = THEIRS, OutlineTransparency = 0, Parent = playerGui })
	spotted[m] = line
	Debris:AddItem(line, dur)
	local bb = new("BillboardGui", { Name = "MarkFar", AlwaysOnTop = true, LightInfluence = 0, Size = UDim2.fromOffset(80, 20), SizeOffset = Vector2.new(0.5, 0), StudsOffset = Vector3.new(car and 8 or 2.1, car and 2 or 0.6, 0), MaxDistance = 1200, Adornee = r, Parent = playerGui })
	local far = text(bb, "", { font = OSW(W.Medium), size = 16, color = C.BONE, sz = UDim2.fromScale(1, 1) })
	new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.25, Thickness = 1.2, Parent = far })
	task.spawn(function()
		while line.Parent and r.Parent do far.Text = ("%d m"):format(math.floor((r.Position - workspace.CurrentCamera.CFrame.Position).Magnitude * 0.28 + 0.5)) task.wait(0.1) end
		bb:Destroy()
	end)
end


function Kit.fx(ctx)
	local function at(pos)
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency, p.Size, p.Position, p.Parent = true, false, false, false, 1, Vector3.one, pos, workspace.Terrain
		return p
	end
	local function sound(id, pos, vol, speed, far)
		local p = at(pos)
		local s = new("Sound", { SoundId = "rbxassetid://" .. id, Volume = vol or 1, PlaybackSpeed = speed or 1, RollOffMode = Enum.RollOffMode.InverseTapered, RollOffMinDistance = 30, RollOffMaxDistance = far or 900, Parent = p })
		s:Play()
		Debris:AddItem(p, 9)
		return p, s
	end
	local function smoke(pos, dur, col, size, rate)
		local p = at(pos)
		local e = new("ParticleEmitter", { Texture = "rbxasset://textures/particles/smoke_main.dds", Color = ColorSequence.new(col), LightInfluence = 1, Rate = rate or 26, Lifetime = NumberRange.new(4, 7), Speed = NumberRange.new(2, 6), SpreadAngle = Vector2.new(75, 75),
			Acceleration = Vector3.new(0.6, 0.7, 0), Drag = 1.4, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-14, 14), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.35), NumberSequenceKeypoint.new(0.4, size), NumberSequenceKeypoint.new(1, size * 1.3) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.15, 0.12), NumberSequenceKeypoint.new(0.75, 0.3), NumberSequenceKeypoint.new(1, 1) }), Parent = p })
		e:Emit(12)
		task.delay(dur, function() e.Enabled = false end)
		Debris:AddItem(p, dur + 8)
	end
	local FX = {}
	function FX.hint(t, bad) ctx.tell(tostring(t), bad) end
	function FX.smoke(pos, dur) sound(9114224721, pos, 0.4, 2.2, 200) smoke(pos + Vector3.new(0, 2, 0), dur - 5, Color3.fromRGB(196, 196, 192), 17, 34) end
	function FX.spot(list, dur, pos)
		for _, m in ipairs(list) do spotMark(m, dur) end
	end
	function FX.supply(pos, dur, side, what)
		if side ~= ctx.mine() then return end
		local p = at(pos)
		local bb = new("BillboardGui", { AlwaysOnTop = true, Size = UDim2.fromOffset(110, 24), StudsOffsetWorldSpace = Vector3.new(0, 4.5, 0), LightInfluence = 0, MaxDistance = 160, Adornee = p, Parent = p })
		local t = text(bb, what or "SUPPLIES", { font = OSW(W.Bold), size = 16, color = OURS, x = CX, sz = UDim2.fromScale(1, 1) })
		new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.4, Parent = t })
		Debris:AddItem(p, dur)
	end
	local function warnAt(pos, dur, what, side)
		local p = at(pos)
		local bb = new("BillboardGui", { AlwaysOnTop = true, Size = UDim2.fromOffset(170, 26), StudsOffsetWorldSpace = Vector3.new(0, 7, 0), LightInfluence = 0, MaxDistance = side == ctx.mine() and 900 or 90, Adornee = p, Parent = p })
		local t = text(bb, what, { font = OSW(W.Bold), size = 18, color = THEIRS, x = CX, sz = UDim2.fromScale(1, 1) })
		new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.3, Parent = t })
		Debris:AddItem(p, dur)
		smoke(pos, 2.5, Color3.fromRGB(104, 44, 36), 4, 11)
	end
	-- the voice on the radio: only your own side hears it. The others get a warning, if there is one
	function FX.radio(d)
		if type(d) ~= "table" then return end
		if d.side ~= ctx.mine() then if d.warn then ctx.tell(d.warn, true) end return end
		require(Modules:WaitForChild("RadioCall")).play(d)
	end
	-- one round leaves a gun: fire, smoke, dust, and the whole gun kicks back
	local SMOKE, FIRE = "rbxasset://textures/particles/smoke_main.dds", "rbxasset://textures/particles/fire_main.dds"
	local GREY = ColorSequence.new(Color3.fromRGB(168, 160, 148), Color3.fromRGB(98, 94, 88))
	local function seq(...) local t, k = { ... }, {} for i = 1, #t, 2 do k[#k + 1] = NumberSequenceKeypoint.new(t[i], t[i + 1]) end return NumberSequence.new(k) end
	local function puff(parent, n, props) local e = new("ParticleEmitter", { Rate = 0, Rotation = NumberRange.new(0, 360) }) for k, v in pairs(props) do e[k] = v end e.Parent = parent e:Emit(n) end
	local kicking = {}
	local function shotFrom(cf, gun)
		local d = (workspace.CurrentCamera.CFrame.Position - cf.Position).Magnitude
		task.delay(math.min(0.6, d / 1100), sound, 138533090376585, cf.Position, 1.5, 0.62, 1500)
		if d > 900 then return end
		local p = at(cf.Position)
		p.CFrame = cf
		Debris:AddItem(p, 8)
		puff(p, 14, { Texture = FIRE, Speed = NumberRange.new(24, 60), Lifetime = NumberRange.new(0.06, 0.14), SpreadAngle = Vector2.new(16, 16), Size = seq(0, 2, 1, 6), Transparency = seq(0, 0.2, 1, 1),
			Color = ColorSequence.new(Color3.fromRGB(255, 190, 116), Color3.fromRGB(186, 82, 36)), LightEmission = 0.3, LightInfluence = 0.2, EmissionDirection = Enum.NormalId.Front })
		puff(p, 30, { Texture = SMOKE, Speed = NumberRange.new(10, 46), Drag = 2.6, Lifetime = NumberRange.new(3, 6), SpreadAngle = Vector2.new(20, 20), RotSpeed = NumberRange.new(-14, 14), Size = seq(0, 2.4, 0.3, 9, 1, 19),
			Transparency = seq(0, 0.3, 0.4, 0.6, 1, 1), Color = GREY, LightInfluence = 1, Acceleration = Vector3.new(1, 1.2, 0.3), EmissionDirection = Enum.NormalId.Front })
		if typeof(gun) ~= "Instance" or not gun.Parent or kicking[gun] then return end
		local home = gun:GetPivot()
		local g = at((home * CFrame.new(0, 0.6, 2)).Position)
		Debris:AddItem(g, 6)
		puff(g, 22, { Texture = SMOKE, Speed = NumberRange.new(10, 26), Drag = 4, Lifetime = NumberRange.new(1.6, 3.4), SpreadAngle = Vector2.new(80, 80), Size = seq(0, 1.4, 1, 8), Transparency = seq(0, 0.5, 1, 1),
			Color = GREY, LightInfluence = 1, EmissionDirection = Enum.NormalId.Top })
		kicking[gun] = true
		local t0, c = os.clock(), nil
		c = RunService.Heartbeat:Connect(function()
			local t = os.clock() - t0
			if t > 0.75 or not gun.Parent then c:Disconnect() kicking[gun] = nil if gun.Parent then gun:PivotTo(home) end return end
			local k = t < 0.06 and t / 0.06 or (1 - (t - 0.06) / 0.69) ^ 2
			gun:PivotTo(home * CFrame.new(0, 0, 0.55 * k) * CFrame.Angles(math.rad(-0.5 * k), 0, 0))
		end)
	end
	-- and comes down: you hear it before you see it
	local function comesDown(to, from)
		sound(122942867574393, to + Vector3.new(0, 50, 0), 0.8, 0.7, 520)
		task.wait(0.75)
		local way = (to - from) * Vector3.new(1, 0, 1)
		way = way.Magnitude > 1 and way.Unit or Vector3.xAxis
		local up = to - way * 60 + Vector3.new(0, 150, 0)
		local p = new("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Size = Vector3.new(0.7, 0.7, 3.4), Material = Enum.Material.Metal, Color = Color3.fromRGB(52, 50, 44), CFrame = CFrame.lookAt(up, to), Parent = workspace.Terrain })
		Debris:AddItem(p, 1)
		game:GetService("TweenService"):Create(p, TweenInfo.new(0.32, Enum.EasingStyle.Linear), { Position = to }):Play()
	end
	-- shots = { { gun = the howitzer or nil, from = its muzzle, t = when it fires (server clock), to, flight }, ... }
	function FX.artillery(pos, side, shots)
		if type(shots) ~= "table" then return end
		local last = shots[#shots]
		warnAt(pos, last and last.t + last.flight - now() + 0.5 or 8, "ARTILLERY", side)
		for _, s in ipairs(shots) do
			task.delay(math.max(0, s.t - now()), s.rocket and require(script.Parent:WaitForChild("RocketShot")) or shotFrom, s.from, s.gun)
			task.delay(math.max(0, s.t + s.flight - 1.07 - now()), comesDown, s.to, s.from.Position)
		end
	end
	function FX.strike(pos, wait_, side) warnAt(pos, wait_, "AIR STRIKE", side) end -- the gunship itself: GunshipClient
	return FX
end
return Kit

-- (short 1) Jan 2 2027

-- (rockets 1) Jan 2 2027
