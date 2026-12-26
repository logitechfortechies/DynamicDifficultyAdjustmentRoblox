--!nocheck
-- BossHud (StarterPlayerScripts) (ui 3) Dec 24 2026: the big ones' health and what they are about to do, in the same style as the rest of the HUD.
-- BossService sends BossEvent: Spawn, Health, Phase, Telegraph {kind, duration}, Parried {by}, Impact, Defeated {yen}
local Players, RS = game:GetService("Players"), game:GetService("ReplicatedStorage")
local Modules = RS:WaitForChild("HorrorGame"):WaitForChild("Modules")
local Keybinds = require(Modules:WaitForChild("Keybinds"))
local MK, H = require(Modules:WaitForChild("MenuKit")), require(Modules:WaitForChild("HudLayout"))
local bossRem = RS.HorrorGame:WaitForChild("Remotes"):WaitForChild("BossEvent", 20)
if not bossRem then return end
local C, frame, text = MK.C, MK.frame, MK.text
local BOLD = MK.oswald(Enum.FontWeight.Bold)

local canvas = H.canvas()
local bar = frame(canvas, { Name = "Boss", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 192), Size = UDim2.fromOffset(640, 62), BackgroundColor3 = C.INK, BackgroundTransparency = 0.2, Visible = false })
MK.stroke(bar, C.LINE, 0.78)
frame(bar, { Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = C.ACCENT })
local nameL = text(bar, "", { font = BOLD, size = 24, sz = UDim2.fromOffset(420, 32), pos = UDim2.fromOffset(18, 5) })
local subL = text(bar, "", { font = MK.typewriter(), size = 16, color = C.SOFT, x = Enum.TextXAlignment.Right, sz = UDim2.fromOffset(260, 32), pos = UDim2.new(1, -276, 0, 6) })
local track = frame(bar, { Position = UDim2.fromOffset(18, 42), Size = UDim2.new(1, -34, 0, 7), BackgroundColor3 = C.FAINT, BackgroundTransparency = 0.45 })
local lag = frame(track, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.BONE, BackgroundTransparency = 0.35 }) -- what the last hits took
local fill = frame(track, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.ACCENT, ZIndex = 2 })

local warn = frame(canvas, { Name = "BossWarn", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 264), Size = UDim2.fromOffset(420, 58), BackgroundColor3 = C.INK, BackgroundTransparency = 0.14, Visible = false })
MK.stroke(warn, C.ACCENT, 0.35)
local wT = text(warn, "", { font = BOLD, size = 26, x = Enum.TextXAlignment.Center, sz = UDim2.new(1, 0, 0, 32), pos = UDim2.fromOffset(0, 3) })
local wS = text(warn, "", { font = MK.typewriter(), size = 17, color = C.SOFT, x = Enum.TextXAlignment.Center, sz = UDim2.new(1, 0, 0, 20), pos = UDim2.fromOffset(0, 33) })
local tok = 0
local function say(title, sub, secs, color)
	tok += 1
	local mine = tok
	wT.Text, wS.Text, wT.TextColor3, warn.Visible = MK.track(title), Keybinds.fmt(sub or ""), color or C.BONE, true
	task.delay(secs, function() if tok == mine then warn.Visible = false end end)
end
local WARN = {
	slam = { "GROUND SLAM", "Run back" },
	gale = { "WIND", "Get away from him" },
	lightning = { "LIGHTNING", "Get out of the circles" },
	parry = { "HE SWINGS", "[F]  Parry" },
}
local function shake(a, b) if _G.TriggerCameraShake then pcall(_G.TriggerCameraShake, a, b) end end
local function health(hp, max, phase)
	local f = math.clamp((hp or 0) / math.max(1, max or 1), 0, 1)
	MK.tween(fill, 0.16, { Size = UDim2.fromScale(f, 1) })
	task.delay(0.45, function() MK.tween(lag, 0.6, { Size = UDim2.fromScale(math.min(f, fill.Size.X.Scale), 1) }) end)
	fill.BackgroundColor3 = phase == 2 and C.RED or C.ACCENT
end
bossRem.OnClientEvent:Connect(function(what, d)
	d = d or {}
	if what == "Spawn" then
		_G.BOSS_ACTIVE = true
		nameL.Text, subL.Text = MK.track(d.name or ""), d.title and (d.title:sub(1, 1) .. d.title:sub(2):lower()) or ""
		lag.Size, fill.Size = UDim2.fromScale(1, 1), UDim2.fromScale(1, 1)
		health(d.hp, d.maxHp, d.phase or 1)
		bar.Visible = true
		shake(0.85, 0.9)
	elseif what == "Health" then
		_G.BOSS_ACTIVE = true
		bar.Visible = nameL.Text ~= ""
		health(d.hp, d.maxHp, d.phase or 1)
	elseif what == "Phase" then
		health(d.hp, d.maxHp, 2)
		shake(1.1, 1)
		say("IT GETS UP AGAIN", "Faster now. Stay on your feet.", 3)
	elseif what == "Telegraph" then
		local w = WARN[d.kind]
		if w then say(w[1], w[2], (d.duration or 0.8) + 0.15, d.kind == "parry" and C.AMBER or C.RED) end
	elseif what == "Parried" then
		say("PARRIED", tostring(d.by or "Somebody") .. " opened it up. Hit it.", 2, C.AMBER)
	elseif what == "Impact" then
		shake(0.7, 0.45)
	elseif what == "Defeated" then
		_G.BOSS_ACTIVE = false
		health(0, 1, 2)
		say("IT IS DEAD", ("+\u{00A5}%s"):format(tostring(d.yen or 0)), 4)
		task.delay(4, function() if not _G.BOSS_ACTIVE then bar.Visible = false end end)
	end
end)
-- the road started over, or it went somewhere else: no bar without a boss
task.spawn(function()
	local en = workspace:WaitForChild("Enemies", 60)
	while en do
		task.wait(1.5)
		if bar.Visible and not warn.Visible then
			local there = false
			for _, m in ipairs(en:GetChildren()) do if m.Name:find("^Boss_") then there = true break end end
			if not there then bar.Visible, _G.BOSS_ACTIVE = false, false end
		end
	end
end)
