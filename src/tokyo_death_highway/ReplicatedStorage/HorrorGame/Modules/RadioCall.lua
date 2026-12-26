--!nocheck
-- RadioCall (ReplicatedStorage.HorrorGame.Modules, client, Dec 26 2026): somebody answers on the radio when you call for something: the guns, the
-- gunship, the motor pool. The same card as Signal 121.5, with a voice (AudioTextToSpeech through a radio), and now and then 121.5 breaks in.
--   Radio.play{ kind = "artillery" | "strike" | "off" | "armour", army = "Sakura", name = the caller, what = "ABRAMS", line = n, jam = n or nil }
local RS, Players, SoundService, TweenService = game:GetService("ReplicatedStorage"), game:GetService("Players"), game:GetService("SoundService"), game:GetService("TweenService")
local player = Players.LocalPlayer
local Modules = RS:WaitForChild("HorrorGame"):WaitForChild("Modules")
local MK = require(Modules:WaitForChild("MenuKit"))
local War = require(Modules:WaitForChild("WarConfig"))
local okE, Emblems = pcall(require, Modules:WaitForChild("Emblems", 10))
local C, OSW, W = MK.C, MK.oswald, Enum.FontWeight
local R = {}
R.LINES = {
	artillery = { "Fire mission received. Ten rounds, your mark. Shot, over.", "Mark confirmed. Keep your people back. Shot, over.", "Copy, {name}. The guns are up. Get your heads down." },
	strike = { "{name}, I have your mark. One pass down the street. Get inside.", "Mark confirmed. Coming in low. Danger close.", "I see the street. Stay out of it. Ten seconds." },
	off = { "Rails are empty. Going home.", "Street is quiet. I am off station." },
	armour = { "One {what}, fuelled and loaded. It is in front of you.", "Your {what} is there, {name}. Bring it back in one piece.", "{what} delivered. There is no second one right now." },
}
R.JAM = {
	"You are on my frequency, {name}.",
	"{name}. Every shell wakes somebody up down there.",
	"I counted the people in that street, {name}. You did not ask.",
	"That was not {who}, {name}. They stopped answering an hour ago.",
	"The guns answer you, {name}. So do the others.",
}
-- voice: { VoiceId, pitch, speed }
local VOICE = { Sakura = { "3", -1, 1.06 }, Federation = { "5", -1, 1.08 }, Jade = { "7", 0, 1.06 }, Union = { "1", -1.4, 1.02 }, Dragon = { "3", -2.2, 1.04 }, Great = { "5", 0.6, 1.1 } }

local function muted() return (_G.TLN_SETTINGS and _G.TLN_SETTINGS.MuteNarrator == true) or player:GetAttribute("MuteNarrator") == true end
local function master() local g = SoundService:FindFirstChild("TLN_Master") return g and g:IsA("SoundGroup") and g.Volume or 1 end

local chain -- { [1] = the people, [2] = 121.5 }
local function voices()
	if chain then return chain end
	chain = {}
	local box = Instance.new("Folder")
	box.Name, box.Parent = "TLN_RadioCall", SoundService
	pcall(function()
		for i, q in ipairs({ { eq = { -26, 7, -12 }, grit = 0.24 }, { eq = { -18, 6, -10 }, grit = 0.34, echo = true } }) do
			local list = {}
			local function add(class, props) local x = Instance.new(class) for k, v in pairs(props) do x[k] = v end x.Parent = box list[#list + 1] = x return x end
			local tts = add("AudioTextToSpeech", { AutoLocalize = true, Volume = 1 })
			add("AudioEqualizer", { LowGain = q.eq[1], MidGain = q.eq[2], HighGain = q.eq[3] })
			add("AudioDistortion", { Level = q.grit })
			if q.echo then add("AudioEcho", { DelayTime = 0.12, Feedback = 0.2, WetLevel = -12, DryLevel = 0 }) end
			add("AudioDeviceOutput", {})
			for k = 1, #list - 1 do local w = Instance.new("Wire") w.SourceInstance, w.TargetInstance, w.Parent = list[k], list[k + 1], box end
			chain[i] = tts
		end
	end)
	return chain
end
local function speak(which, words, v)
	if muted() then return end
	local n = voices()[which]
	if not n then return end
	task.spawn(function() pcall(function()
		n:Pause()
		n.VoiceId, n.Pitch, n.Speed, n.Volume = v[1], v[2], v[3], math.clamp(1.1 * master(), 0, 2)
		n.Text = words
		n:LoadAsync()
		if not muted() then n:Play() end
	end) end)
end
local function noise(id, vol, speed, len)
	if muted() then return end
	local s = Instance.new("Sound")
	s.SoundId, s.Volume, s.PlaybackSpeed, s.Parent = "rbxassetid://" .. id, vol * master(), speed, SoundService
	s:Play()
	task.delay(len or 2.5, function() if s.Parent then TweenService:Create(s, TweenInfo.new(0.15), { Volume = 0 }):Play() task.wait(0.2) s:Destroy() end end)
end
local CLICK, STATIC = 186311262, 9119588288

local ui
local function build()
	if ui then return ui end
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset, gui.DisplayOrder, gui.Parent = "RadioCall", false, true, 19, player:WaitForChild("PlayerGui")
	local card = MK.frame(gui, { Name = "Card", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, -470, 0.42, 0), Size = UDim2.fromOffset(440, 114), BackgroundColor3 = C.PANEL, BackgroundTransparency = 0.16, Visible = false })
	MK.stroke(card, C.LINE, 0.78, 1)
	MK.frame(card, { Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = C.ACCENT })
	local pic = MK.frame(card, { Position = UDim2.fromOffset(12, 11), Size = UDim2.fromOffset(92, 92), BackgroundColor3 = Color3.fromRGB(16, 12, 12), BackgroundTransparency = 0.1, ClipsDescendants = true })
	MK.stroke(pic, C.LINE, 0.7, 1)
	local em = MK.new("ImageLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(78, 78), ScaleType = Enum.ScaleType.Fit, ZIndex = 3, Parent = pic })
	local vp = MK.new("ViewportFrame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 3, Ambient = Color3.fromRGB(130, 122, 124), LightColor = Color3.fromRGB(255, 236, 224), LightDirection = Vector3.new(-0.35, -0.35, 0.85), Parent = pic })
	local cam = MK.new("Camera", { FieldOfView = 34, CFrame = CFrame.lookAt(Vector3.new(0.45, 1.85, -6.2), Vector3.new(0, 1.55, 0)), Parent = vp })
	vp.CurrentCamera = cam
	pcall(function() -- the face of 121.5, the same as on his own card
		local rig = require(Modules:WaitForChild("OverseerModel", 5)).build({ scale = 1, forViewport = true, shootable = false, baseCFrame = CFrame.new() })
		rig.model.Parent = MK.new("WorldModel", { Parent = vp })
	end)
	local bars = {} -- the bad reception
	for i = 1, 5 do bars[i] = MK.frame(card, { BackgroundColor3 = C.BONE, BackgroundTransparency = 0.8, Size = UDim2.new(1, 0, 0, 3), Visible = false, ZIndex = 9 }) end
	local who = MK.text(card, "", { font = OSW(W.Bold), size = 21, color = C.BONE, sz = UDim2.fromOffset(240, 26), pos = UDim2.fromOffset(118, 9), z = 4 })
	local freq = MK.text(card, "", { font = OSW(W.Medium), size = 15, color = C.SOFT, x = Enum.TextXAlignment.Right, sz = UDim2.fromOffset(110, 22), pos = UDim2.new(1, -124, 0, 12), z = 4 })
	local say = MK.text(card, "", { size = 18, color = C.BONE, sz = UDim2.new(1, -132, 0, 66), pos = UDim2.fromOffset(118, 40), z = 4 })
	say.TextWrapped, say.TextYAlignment = true, Enum.TextYAlignment.Top
	ui = { gui = gui, card = card, em = em, vp = vp, who = who, freq = freq, say = say, bars = bars }
	return ui
end
local function flicker(u, sec)
	local t0 = os.clock()
	while os.clock() - t0 < sec do
		for _, b in ipairs(u.bars) do b.Visible, b.Position, b.BackgroundTransparency = math.random() < 0.7, UDim2.fromScale(0, math.random()), 0.55 + math.random() * 0.4 end
		u.say.TextTransparency = math.random() < 0.4 and 0.7 or 0
		task.wait(0.045)
	end
	for _, b in ipairs(u.bars) do b.Visible = false end
	u.say.TextTransparency = 0
end
local function write(u, words, mine)
	u.say.Text = words
	for i = 1, utf8.len(words) or #words, 2 do u.say.MaxVisibleGraphemes = i task.wait(0.017) if mine() then return end end
	u.say.MaxVisibleGraphemes = -1
end

local queue, busy = {}, false
local function run(d)
	local u = build()
	local army = War.RADIO[d.army or ""] and d.army or "Sakura"
	local names = War.RADIO[army]
	local who = (d.kind == "strike" or d.kind == "off") and names.air or d.kind == "armour" and "MOTOR POOL" or names.guns
	local list = R.LINES[d.kind] or R.LINES.artillery
	local function fill(t) return (t:gsub("{(%w+)}", { name = d.name or "Soldier", what = d.what and (d.what:sub(1, 1) .. d.what:sub(2):lower()) or "truck", who = who:sub(1, 1) .. who:sub(2):lower() })) end
	local words = fill(list[((d.line or 1) - 1) % #list + 1])
	u.card.Position = UDim2.new(0, -470, War.on() and 0.42 or 0.56, 0)
	u.vp.Visible, u.em.Visible = false, true
	u.em.Image = okE and Emblems.ID and Emblems.ID[army] and "rbxassetid://" .. tostring(Emblems.ID[army]):gsub("%D", "") or ""
	u.who.Text, u.freq.Text, u.say.Text = who, (d.kind == "artillery" and "46.15 MHz" or d.kind == "armour" and "41.70 MHz" or "48.90 MHz"), ""
	u.card.Visible = true
	MK.tween(u.card, 0.22, { Position = UDim2.new(0, 24, War.on() and 0.42 or 0.56, 0) }, Enum.EasingStyle.Quint)
	noise(CLICK, 0.2, 1.05)
	speak(1, words, VOICE[army] or VOICE.Sakura)
	write(u, words, function() return false end)
	task.wait(math.clamp(#words * 0.045, 1.8, 3.6))
	if d.jam then -- somebody else is on the line
		noise(STATIC, 0.35, 0.8, 1.1)
		noise(CLICK, 0.25, 0.42)
		task.spawn(flicker, u, 0.5)
		task.wait(0.32)
		local t = fill(R.JAM[(d.jam - 1) % #R.JAM + 1])
		u.em.Visible, u.vp.Visible = false, true
		u.who.Text, u.freq.Text = "SIGNAL", "121.5 MHz"
		speak(2, t, { "1", -2.5, 0.94 })
		write(u, t, function() return false end)
		task.wait(math.clamp(#t * 0.05, 2, 3.6))
		task.spawn(flicker, u, 0.3)
		noise(STATIC, 0.25, 1, 0.4)
		task.wait(0.25)
	end
	noise(CLICK, 0.14, 1.3)
	MK.tween(u.card, 0.22, { Position = UDim2.new(0, -470, War.on() and 0.42 or 0.56, 0) }, Enum.EasingStyle.Quad)
	task.wait(0.25)
	u.card.Visible = false
end
function R.play(d)
	if #queue >= 3 then return end
	queue[#queue + 1] = d
	if busy then return end
	busy = true
	task.spawn(function()
		while #queue > 0 do
			local ok, e = pcall(run, table.remove(queue, 1))
			if not ok then warn("[RadioCall] " .. tostring(e)) end
		end
		busy = false
	end)
end
return R
