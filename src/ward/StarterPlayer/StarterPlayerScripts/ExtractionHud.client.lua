--!nocheck
local Keybinds = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Keybinds")) -- Settings > CONTROLS
-- ExtractionHud (client) - HUD card Nov 28 2026
--
-- In the ward: the EXTRACTION card at the top of the HUD's right column (HudLayout) - the nearest
-- extraction flare (distance, direction, status), the countdown and whether you're inside the circle
-- when evac is inbound, and what you're carrying AT RISK (the yen value of your bag: lose it if you
-- die, keep it if you extract - the extraction-shooter stake). Also drives the floating label on each
-- flare, and hides the flares' labels from players in the Sanctuary.

-- Match places only (PlaceConfig): the lobby has no ward to run this in.
local RS = game:GetService("ReplicatedStorage")
local Modules = RS:WaitForChild("HorrorGame"):WaitForChild("Modules")
if not require(Modules:WaitForChild("PlaceConfig")).isMatch() then return end

local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local points = workspace:WaitForChild("ExtractionPoints", 30)
if not points then return end

local H = require(Modules:WaitForChild("HudLayout"))
local WardInfo = require(Modules:WaitForChild("WardInfo"))
local okSell, SellPrices = pcall(require, Modules:WaitForChild("SellPrices", 5))
local C = H.C
local SYM = (WardInfo.Currency and WardInfo.Currency.symbol) or "\u{00A5}"
local AMBER, RED, BONE = C.AMBER, C.RED, C.BONE

local box = H.card(H.column("Right"), 1, nil, "Extraction")
box.Visible = false
local body = Instance.new("Frame")
body.Name = "Body"
body.BackgroundTransparency = 1
body.Size = UDim2.new(1, 0, 0, 0)
body.AutomaticSize = Enum.AutomaticSize.Y
body.Parent = box
H.stack(body, 3)
local kicker = H.kicker(body, "EXTRACTION", 1)
local line1 = H.text(body, "", { size = 18, font = H.oswald(Enum.FontWeight.Medium), order = 2, h = 22 })
local line2 = H.text(body, "", { size = 13, color = C.SOFT, order = 3 })
local riskRule = Instance.new("Frame")
riskRule.Name = "Rule"
riskRule.BackgroundColor3 = C.LINE
riskRule.BackgroundTransparency = 0.75
riskRule.BorderSizePixel = 0
riskRule.Size = UDim2.new(1, 0, 0, 1)
riskRule.LayoutOrder = 4
riskRule.Parent = body
local risk = H.text(body, "", { size = 13, color = C.SOFT, order = 5, rich = true })

local function now() return workspace:GetServerTimeNow() end
local function mmss(s) s = math.max(0, math.floor(s)); return ("%d:%02d"):format(s // 60, s % 60) end

local function center(point)
	local b = point.PrimaryPart or point:FindFirstChildWhichIsA("BasePart")
	return b and b.Position
end

local function direction(toPos)
	local look = camera.CFrame.LookVector
	local f = Vector2.new(look.X, look.Z)
	local d = Vector2.new(toPos.X - camera.CFrame.Position.X, toPos.Z - camera.CFrame.Position.Z)
	if f.Magnitude < 1e-3 or d.Magnitude < 1e-3 then return "" end
	f, d = f.Unit, d.Unit
	local dot = f:Dot(d)
	local cross = f.X * d.Y - f.Y * d.X
	if dot > 0.7 then return "AHEAD" elseif dot < -0.7 then return "BEHIND" end
	return cross > 0 and "RIGHT" or "LEFT"
end

-- yen value of everything in the bag (what the Sanctuary's machines would pay for it)
local function atRisk()
	if not (okSell and SellPrices and SellPrices.unit) then return 0 end
	local v = 0
	local inv = _G.INVENTORY or {}
	for i = 1, (_G.INVENTORY_SLOTS or 30) do
		local it = inv[i]
		if type(it) == "table" and it.id then
			local ok, u = pcall(SellPrices.unit, it.id)
			if ok and tonumber(u) then v += u * (tonumber(it.quantity) or 1) end
		end
	end
	return v
end

local accum = 0
RunService.Heartbeat:Connect(function(dt)
	accum += dt
	if accum < 0.1 then return end
	accum = 0
	local inWard = player:GetAttribute("Mode") == "Survival" and not _G.MENU_OPEN and not _G.INVENTORY_OPEN and not _G.FIELD_MENU_OPEN and not _G.OVERLAY_OPEN
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")

	local nearest, nearestDist, calling = nil, math.huge, nil
	for _, point in ipairs(points:GetChildren()) do
		local c = center(point)
		local state = point:GetAttribute("State")
		-- flare label
		local flare = point:FindFirstChild("Flare")
		local beacon = flare and flare:FindFirstChild("Beacon")
		if beacon then
			beacon.Enabled = inWard and state ~= "Locked" -- Campaign: evac is unlocked by the chapter script
			local status = beacon:FindFirstChild("Status")
			if status then
				local far = root and c and (Vector2.new(c.X, c.Z) - Vector2.new(root.Position.X, root.Position.Z)).Magnitude or 0
				if state == "Calling" then
					status.Text = "INBOUND  " .. mmss((point:GetAttribute("EndsAt") or 0) - now())
					status.TextColor3 = RED
				elseif state == "Boarding" then
					status.Text = "BOARDING"
					status.TextColor3 = AMBER
				elseif state == "Cooldown" then
					status.Text = "RECHARGING  " .. mmss((point:GetAttribute("ReadyAt") or 0) - now())
					status.TextColor3 = BONE
				elseif far > 45 then
					status.Text = ("%d STUDS"):format(far) -- the prompt only matters up close
					status.TextColor3 = BONE
				else
					status.Text = Keybinds.fmt("HOLD [E] TO CALL")
					status.TextColor3 = BONE
				end
				-- shrink the far-away label so it doesn't crowd the screen
				beacon.Size = far > 120 and UDim2.fromOffset(150, 30) or UDim2.fromOffset(240, 46)
			end
		end
		if c and root then
			local d = (Vector2.new(c.X, c.Z) - Vector2.new(root.Position.X, root.Position.Z)).Magnitude
			if state == "Calling" and (not calling or d < calling.dist) then calling = { point = point, dist = d, c = c } end
			if state ~= "Cooldown" and state ~= "Locked" and d < nearestDist then nearest, nearestDist = point, d end
		end
	end

	-- Campaign: the objective HUD (CampaignHud) owns the screen until evac opens
	local campaign = workspace:GetAttribute("MatchMode") == "Campaign"
	box.Visible = inWard and root ~= nil and not (campaign and not calling and not nearest)
	if not box.Visible then return end
	if calling then
		local r = calling.point:GetAttribute("Radius") or 16
		local left = (calling.point:GetAttribute("EndsAt") or 0) - now()
		kicker.Text = H.track("EXTRACTION INBOUND")
		kicker.TextColor3 = RED
		line1.Text = H.track(mmss(left))
		line1.TextColor3 = (os.clock() % 1 < 0.6) and RED or AMBER
		if calling.dist <= r then
			line2.Text = "You're in the circle - hold on"
		else
			line2.Text = ("Get to %s  \u{00B7}  %d studs %s"):format(calling.point:GetAttribute("Label") or "the extraction", calling.dist, direction(calling.c):lower())
		end
	elseif nearest then
		kicker.Text = H.track("EXTRACTION")
		kicker.TextColor3 = AMBER
		line1.Text = nearest:GetAttribute("Label") or "Extraction"
		line1.TextColor3 = BONE
		line2.Text = Keybinds.fmt(("%d studs %s  \u{00B7}  hold [E] there to call evac"):format(nearestDist, direction(center(nearest)):lower()))
	else
		kicker.Text = H.track("EXTRACTION")
		kicker.TextColor3 = C.DIM
		line1.Text = "Evac unavailable - stand by"
		line1.TextColor3 = BONE
		line2.Text = "Extraction is recharging"
	end
	local v = atRisk()
	riskRule.Visible = v > 0
	risk.Visible = v > 0
	if v > 0 then
		risk.Text = ('CARRYING  <font color="#FFC446">%s%s</font>  \u{00B7}  lost if you die'):format(SYM, WardInfo.formatYen(v))
	end
end)
