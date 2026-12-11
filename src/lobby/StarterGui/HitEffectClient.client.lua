local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContentProvider   = game:GetService("ContentProvider")
local Debris            = game:GetService("Debris")
local TweenService      = game:GetService("TweenService")

local player  = Players.LocalPlayer
local HG      = ReplicatedStorage:WaitForChild("HorrorGame")
local remotes = HG:WaitForChild("Remotes")
local okCos, CosmeticCatalog = pcall(require, HG:WaitForChild("Modules"):WaitForChild("CosmeticCatalog", 5))
local hitEffectEvent = remotes:WaitForChild("HitEffect", 15)
if not hitEffectEvent then warn("[HitEffectClient] HitEffect não encontrado"); return end

local HIT_SOUNDS = {
	"rbxassetid://93187250058836",
	"rbxassetid://118429653763779",
	"rbxassetid://17545048936",
}

local _hitSoundPool = {}
local _hitSoundPoolParent = Instance.new("Folder")
_hitSoundPoolParent.Name = "HitSoundPool"
_hitSoundPoolParent.Parent = player.PlayerGui

local function _buildSoundPool()
	for _, id in ipairs(HIT_SOUNDS) do
		local pool = {}
		for i = 1, 3 do
			local s = Instance.new("Sound")
			s.SoundId = id
			s.Volume = 4
			s.RollOffMode = Enum.RollOffMode.InverseTapered
			s.RollOffMaxDistance = 80
			s.Parent = _hitSoundPoolParent
			table.insert(pool, s)
		end
		_hitSoundPool[id] = pool
	end
	local assets = {}
	for id, _ in pairs(_hitSoundPool) do
		local a = Instance.new("Sound"); a.SoundId = id; a.Parent = _hitSoundPoolParent
		table.insert(assets, a)
	end
	ContentProvider:PreloadAsync(assets)
	for _, a in ipairs(assets) do a:Destroy() end
end

_buildSoundPool()

local function playFleshSound(pos)
	local id = HIT_SOUNDS[math.random(#HIT_SOUNDS)]
	local pool = _hitSoundPool[id]
	local s
	if pool then
		for _, ps in ipairs(pool) do
			if not ps.IsPlaying then s = ps; break end
		end
	end
	if s then
		s:Play()
	else
		local a = Instance.new("Part")
		a.Anchored=true; a.CanCollide=false; a.Transparency=1
		a.Size=Vector3.new(0.1,0.1,0.1); a.Position=pos; a.Parent=workspace
		local fs = Instance.new("Sound")
		fs.SoundId=id; fs.Volume=4; fs.RollOffMode=Enum.RollOffMode.InverseTapered
		fs.RollOffMaxDistance=80; fs.Parent=a; fs:Play()
		fs.Ended:Connect(function() a:Destroy() end)
		Debris:AddItem(a, 5)
	end
end

local function spawnBloodBurst(position, normal)
	local safeNormal = (normal and normal.Magnitude > 0.01) and normal.Unit or Vector3.new(0,0,1)

	local anchor = Instance.new("Part")
	anchor.Size         = Vector3.new(0.1, 0.1, 0.1)
	anchor.Anchored     = true
	anchor.CanCollide   = false
	anchor.Transparency = 1
	anchor.CastShadow   = false
	anchor.CFrame       = CFrame.lookAt(position, position + safeNormal)
	anchor.Parent       = workspace

	local cloud = Instance.new("ParticleEmitter")
	cloud.Texture      = "rbxasset://textures/particles/smoke_main.dds"
	cloud.Color        = ColorSequence.new({
		ColorSequenceKeypoint.new(0,   Color3.fromRGB(180, 0, 0)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(90,  0, 0)),
		ColorSequenceKeypoint.new(1,   Color3.fromRGB(30,  0, 0)),
	})
	cloud.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0,   0.0),
		NumberSequenceKeypoint.new(0.4, 0.5),
		NumberSequenceKeypoint.new(1,   1.0),
	})
	cloud.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0,   0.08),
		NumberSequenceKeypoint.new(0.3, 0.55),
		NumberSequenceKeypoint.new(1,   0.0),
	})
	cloud.Speed         = NumberRange.new(2, 7)
	cloud.SpreadAngle   = Vector2.new(180, 180)
	cloud.Rate          = 0
	cloud.Lifetime      = NumberRange.new(0.2, 0.45)
	cloud.RotSpeed      = NumberRange.new(-300, 300)
	cloud.Rotation      = NumberRange.new(0, 360)
	cloud.LightInfluence = 0.5
	cloud.Parent        = anchor

	local splat = cloud:Clone()
	splat.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0,   0.03),
		NumberSequenceKeypoint.new(0.5, 0.18),
		NumberSequenceKeypoint.new(1,   0.0),
	})
	splat.Speed    = NumberRange.new(5, 14)
	splat.Lifetime = NumberRange.new(0.1, 0.25)
	splat.Color    = ColorSequence.new(Color3.fromRGB(140, 0, 0))
	splat.Parent   = anchor

	cloud:Emit(25)
	splat:Emit(20)

	Debris:AddItem(anchor, 1)
end

local TRAIL_COLOR = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(150,4,4)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(50,0,0)),
})
local TRAIL_TRANSP = NumberSequence.new({
	NumberSequenceKeypoint.new(0,   0),
	NumberSequenceKeypoint.new(0.4, 0.3),
	NumberSequenceKeypoint.new(1,   1),
})
local function addTrail(drop)
	local a0=Instance.new("Attachment"); a0.Position=Vector3.new(0,0.05,0);  a0.Parent=drop
	local a1=Instance.new("Attachment"); a1.Position=Vector3.new(0,-0.05,0); a1.Parent=drop
	local t=Instance.new("Trail")
	t.Attachment0=a0; t.Attachment1=a1
	t.Lifetime=0.12+math.random()*0.18
	t.MinLength=0; t.FaceCamera=true
	t.Color=TRAIL_COLOR; t.Transparency=TRAIL_TRANSP
	t.WidthScale=NumberSequence.new({
		NumberSequenceKeypoint.new(0,1); NumberSequenceKeypoint.new(1,0)
	})
	t.Parent=drop
end

local DROP_COUNT   = 40
local TRAIL_CHANCE = 0.22

local function spawnBloodDrops(position, normal)
	local safeNormal = (normal and normal.Magnitude > 0.01) and normal.Unit or Vector3.yAxis

	for i = 1, DROP_COUNT do
		local sz = 0.03 + math.random() * 0.09
		local drop = Instance.new("Part")
		drop.Shape      = Enum.PartType.Ball
		drop.Size       = Vector3.new(sz,sz,sz)
		drop.Color      = Color3.fromRGB(math.random(75,130), math.random(0,5), math.random(0,5))
		drop.Material   = Enum.Material.SmoothPlastic
		drop.CanCollide = false
		drop.Anchored   = false
		drop.CastShadow = false
		drop.Position   = position + Vector3.new(
			(math.random()-0.5)*0.4,
			(math.random()-0.5)*0.4,
			(math.random()-0.5)*0.4
		)
		drop.Parent = workspace
		if math.random() < TRAIL_CHANCE then addTrail(drop) end
		local r = math.random()
		local vel
		if r < 0.35 then
			vel = Vector3.new((math.random()-0.5)*12, 10+math.random()*16, (math.random()-0.5)*12)
		elseif r < 0.70 then
			vel = Vector3.new((math.random()-0.5)*24, 2+math.random()*8, (math.random()-0.5)*24)
		else
			vel = Vector3.new((math.random()-0.5)*30, math.random()*4, (math.random()-0.5)*30)
		end
		drop.AssemblyLinearVelocity = vel + (-safeNormal * 5)
		local lifetime = 0.4 + math.random() * 0.9
		task.delay(lifetime, function()
			if drop and drop.Parent then drop:Destroy() end
		end)
		Debris:AddItem(drop, lifetime + 1)
	end
end

local BULLET_HOLE_TEXTURES = {
	"rbxassetid://11543553259",
	"rbxassetid://70982280930836",
	"rbxassetid://4784881970",
}
local HOLE_LIVE = 20
local HOLE_FADE = 5

local function makeBulletHoleCFrame(pos, normal)
	local up    = normal.Unit
	local ref   = math.abs(up:Dot(Vector3.new(0,0,1))) < 0.99 and Vector3.new(0,0,1) or Vector3.new(1,0,0)
	local right = up:Cross(ref).Unit
	local back  = right:Cross(up).Unit
	return CFrame.fromMatrix(pos + up * 0.014, right, up, -back)
		* CFrame.Angles(0, math.random() * math.pi * 2, 0)
end

local function spawnBulletHole(hitPos, hitNormal, hitPart)
	if typeof(hitPos) ~= "Vector3" then return end
	if typeof(hitNormal) ~= "Vector3" or hitNormal.Magnitude < 0.01 then return end
	local sz = 0.20 + math.random() * 0.14
	local hole = Instance.new("Part")
	hole.Name="BulletHole"; hole.Size=Vector3.new(sz, 0.02, sz)
	hole.Anchored=true; hole.CanCollide=false; hole.CastShadow=false; hole.Transparency=1
	hole.CFrame = makeBulletHoleCFrame(hitPos, hitNormal)
	if typeof(hitPart) == "Instance" and hitPart:IsA("BasePart") and hitPart.Parent then
		local ok = pcall(function()
			hole.Parent = workspace
			local weld = Instance.new("WeldConstraint")
			weld.Part0=hole; weld.Part1=hitPart; weld.Parent=hole
			hole.Anchored = false
		end)
		if not ok then hole.Anchored=true; if not hole.Parent then hole.Parent=workspace end end
	else
		hole.Parent = workspace
	end
	local decalTop = Instance.new("Decal")
	decalTop.Texture=BULLET_HOLE_TEXTURES[math.random(#BULLET_HOLE_TEXTURES)]
	decalTop.Transparency=0.05; decalTop.Face=Enum.NormalId.Top; decalTop.Parent=hole
	local decalBot = decalTop:Clone(); decalBot.Face=Enum.NormalId.Bottom; decalBot.Parent=hole
	task.delay(HOLE_LIVE, function()
		if not hole or not hole.Parent then return end
		TweenService:Create(decalTop, TweenInfo.new(HOLE_FADE, Enum.EasingStyle.Linear), {Transparency=1}):Play()
		TweenService:Create(decalBot, TweenInfo.new(HOLE_FADE, Enum.EasingStyle.Linear), {Transparency=1}):Play()
		Debris:AddItem(hole, HOLE_FADE + 0.5)
	end)
	Debris:AddItem(hole, HOLE_LIVE + HOLE_FADE + 1)
end

local function spawnWeaponSkinImpact(pos, norm, skinId)
	if not (skinId and okCos and CosmeticCatalog and CosmeticCatalog.getWeaponFx) then return end
	local fx = CosmeticCatalog.getWeaponFx(skinId)
	if not fx then return end
	local safeNorm = (typeof(norm) == "Vector3" and norm.Magnitude > 0.01) and norm.Unit or Vector3.yAxis
	local isTop = (fx.tier == "Mythic" or fx.tier == "Covert")
	local anchor = Instance.new("Part")
	anchor.Anchored = true; anchor.CanCollide = false; anchor.CanQuery = false; anchor.CanTouch = false
	anchor.CastShadow = false; anchor.Transparency = 1
	anchor.Size = Vector3.new(0.15, 0.15, 0.15)
	anchor.CFrame = CFrame.lookAt(pos, pos + safeNorm)
	anchor.Parent = workspace

	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxassetid://6101261905"
	pe.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, fx.core or Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.45, fx.primary),
		ColorSequenceKeypoint.new(1, fx.secondary or fx.primary),
	})
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, isTop and 0.42 or 0.28), NumberSequenceKeypoint.new(1, 0) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	pe.Lifetime = NumberRange.new(0.18, isTop and 0.42 or 0.30)
	pe.Speed = NumberRange.new(7, isTop and 22 or 14)
	pe.SpreadAngle = Vector2.new(80, 80)
	pe.Drag = 3.5; pe.LightEmission = 1; pe.Rate = 0; pe.Parent = anchor
	pe:Emit(fx.tier == "Mythic" and 18 or (isTop and 14 or 9))

	if isTop then
		local flash = Instance.new("Part")
		flash.Shape = Enum.PartType.Ball
		flash.Anchored = true; flash.CanCollide = false; flash.CanQuery = false; flash.CanTouch = false; flash.CastShadow = false
		flash.Material = Enum.Material.Neon; flash.Color = fx.core or fx.primary; flash.Transparency = 0.2
		flash.Size = Vector3.one * (fx.tier == "Mythic" and 0.7 or 0.48)
		flash.Position = pos; flash.Parent = workspace
		TweenService:Create(flash, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.one * (fx.tier == "Mythic" and 2.1 or 1.4), Transparency = 1,
		}):Play()
		Debris:AddItem(flash, 0.22)

		local pl = Instance.new("PointLight")
		pl.Color = fx.primary; pl.Brightness = fx.tier == "Mythic" and 3.0 or 2.0
		pl.Range = fx.tier == "Mythic" and 11 or 8; pl.Shadows = false; pl.Parent = anchor
		TweenService:Create(pl, TweenInfo.new(0.22), { Brightness = 0 }):Play()
	end
	Debris:AddItem(anchor, 0.75)
end

hitEffectEvent.OnClientEvent:Connect(function(data)
	if type(data) ~= "table" then return end
	local pos  = data.position
	local norm = data.normal
	if typeof(pos) ~= "Vector3" then return end
	-- the Sanctuary range's paper targets are Humanoid models: no ichor on paper
	local paper = typeof(data.hitPart) == "Instance" and data.hitPart:GetAttribute("RangeTarget") == true
	if data.isHumanoid == true and not paper then
		playFleshSound(pos)
		spawnBloodBurst(pos, norm)
		spawnBloodDrops(pos, norm)
	else
		spawnBulletHole(pos, norm, data.hitPart)
	end
	if data.skinId then
		spawnWeaponSkinImpact(pos, norm, data.skinId)
	end
end)
