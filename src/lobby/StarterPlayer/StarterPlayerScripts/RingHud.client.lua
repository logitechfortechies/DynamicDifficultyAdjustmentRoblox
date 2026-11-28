-- RingHud (client): the Sanctuary's sparring ring (BoxingService / RingEvent).
-- A small status line while you're in the ring, FIGHT! when a partner steps in,
-- K.O.! with your tally, and the breather notice.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RS = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local ringEvent = RS:WaitForChild("HorrorGame"):WaitForChild("Remotes"):WaitForChild("RingEvent", 20)
if not ringEvent then return end

local OSWALD = "rbxasset://fonts/families/Oswald.json"
local BONE, DIM, RED, GOLD, BLUE = Color3.fromRGB(232, 224, 210), Color3.fromRGB(170, 162, 150), Color3.fromRGB(225, 50, 40), Color3.fromRGB(240, 196, 90), Color3.fromRGB(110, 190, 255)

local gui = Instance.new("ScreenGui")
gui.Name = "RingHud"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = 6
gui.Parent = player:WaitForChild("PlayerGui")

local status = Instance.new("TextLabel")
status.AnchorPoint = Vector2.new(0.5, 0); status.Position = UDim2.new(0.5, 0, 0, 64); status.Size = UDim2.fromOffset(520, 24)
status.BackgroundTransparency = 1; status.FontFace = Font.new(OSWALD, Enum.FontWeight.Medium); status.TextSize = 18
status.TextColor3 = BONE; status.TextStrokeTransparency = 0.45; status.Visible = false; status.Parent = gui
local hint = Instance.new("TextLabel")
hint.AnchorPoint = Vector2.new(0.5, 0); hint.Position = UDim2.new(0.5, 0, 0, 88); hint.Size = UDim2.fromOffset(620, 20)
hint.BackgroundTransparency = 1; hint.FontFace = Font.new(OSWALD, Enum.FontWeight.Regular); hint.TextSize = 14
hint.TextColor3 = DIM; hint.TextStrokeTransparency = 0.6; hint.Visible = false; hint.Parent = gui

local big = Instance.new("TextLabel")
big.AnchorPoint = Vector2.new(0.5, 0.5); big.Position = UDim2.fromScale(0.5, 0.36); big.Size = UDim2.new(0.8, 0, 0, 90)
big.BackgroundTransparency = 1; big.FontFace = Font.new(OSWALD, Enum.FontWeight.Bold); big.TextScaled = true
big.TextTransparency = 1; big.TextStrokeTransparency = 1; big.Parent = gui
local bigScale = Instance.new("UIScale"); bigScale.Parent = big
local sub = Instance.new("TextLabel")
sub.AnchorPoint = Vector2.new(0.5, 0); sub.Position = UDim2.new(0.5, 0, 0.36, 50); sub.Size = UDim2.new(0.6, 0, 0, 26)
sub.BackgroundTransparency = 1; sub.FontFace = Font.new(OSWALD, Enum.FontWeight.Medium); sub.TextScaled = true
sub.TextColor3 = BONE; sub.TextTransparency = 1; sub.TextStrokeTransparency = 1; sub.Parent = gui

local kos = 0
local token = 0
local function shout(text, color, subText, hold)
	token += 1
	local my = token
	big.Text = text; big.TextColor3 = color
	sub.Text = subText or ""
	big.TextTransparency, big.TextStrokeTransparency = 0, 0.2
	sub.TextTransparency, sub.TextStrokeTransparency = 0, 0.4
	bigScale.Scale = 1.6
	TweenService:Create(bigScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(hold or 1.2, function()
		if my ~= token then return end
		local ti = TweenInfo.new(0.4)
		TweenService:Create(big, ti, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		TweenService:Create(sub, ti, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end)
end

local NAMES = { SparShambler = "SHAMBLER", SparRunner = "RUNNER", SparBrute = "BRUTE" }
local function refresh(inRing)
	status.Visible = inRing
	hint.Visible = inRing
	status.Text = ("SPARRING RING   \u{00B7}   K.O.s  %d"):format(kos)
	hint.Text = "Pick a partner at the console  \u{00B7}  LMB combo  \u{00B7}  hold LMB heavy  \u{00B7}  RMB shove  \u{00B7}  F parry  \u{00B7}  G grab  \u{00B7}  T Heat"
end

ringEvent.OnClientEvent:Connect(function(e)
	if type(e) ~= "table" then return end
	if e.kind == "stats" then
		kos = tonumber(e.kos) or kos
		refresh(e.inRing == true)
	elseif e.kind == "ko" then
		kos = tonumber(e.kos) or (kos + 1)
		refresh(player:GetAttribute("InRing") == true)
		shout("K.O.!", RED, ("%s DOWN   \u{00B7}   %d K.O.%s"):format(NAMES[e.partner] or "PARTNER", kos, kos == 1 and "" or "s"), 1.6)
	elseif e.kind == "breather" then
		shout("BREATHER", BLUE, "Health restored  \u{00B7}  your partner staggers", 1.3)
	elseif e.kind == "spawn" then
		shout("FIGHT!", GOLD, NAMES[e.partner] or "", 0.8)
	end
end)
