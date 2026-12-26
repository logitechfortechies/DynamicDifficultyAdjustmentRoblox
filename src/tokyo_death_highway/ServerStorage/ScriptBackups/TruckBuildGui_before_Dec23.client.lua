--!nocheck
-- TruckBuildGui (StarterPlayerScripts, Tokyo Death Highway only, Dec 23 2026)
-- "BUILD THE TRUCK 0/5": a card under the trip strip, a small label over every loose piece, and once you carry one,
-- a label where it goes. Same kit as the rest of the HUD (MenuKit, HudLayout). Reads workspace.Truck_Need.
local Players, RS, RunService = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("RunService")
local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local PlaceConfig = require(Modules:WaitForChild("PlaceConfig"))
if PlaceConfig.matchMode() ~= "Endless" and workspace:GetAttribute("PlaceMode") ~= "Endless" then return end
local MK, H = require(Modules:WaitForChild("MenuKit")), require(Modules:WaitForChild("HudLayout"))
local C, frame, text = MK.C, MK.frame, MK.text
local X = Enum.TextXAlignment
local player = Players.LocalPlayer
local ORDER = { { "WheelFL", "FRONT WHEEL" }, { "WheelRR", "REAR WHEEL" }, { "DoorFR", "DOOR" }, { "Battery", "BATTERY" }, { "RoofGun", "ROOF GUN" } }

local card, count, cells, doneAt
local function build()
	card = frame(H.canvas(), { Name = "BuildTruck", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 104), Size = UDim2.fromOffset(640, 74),
		BackgroundColor3 = C.PANEL, BackgroundTransparency = H.PANEL_T })
	MK.stroke(card, C.LINE, H.STROKE_T)
	frame(card, { Name = "Tick", Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = C.ACCENT })
	text(card, MK.track("BUILD THE TRUCK"), { font = MK.oswald(Enum.FontWeight.Bold), size = 24, sz = UDim2.fromOffset(420, 30), pos = UDim2.fromOffset(18, 6) })
	count = text(card, "", { font = MK.oswald(Enum.FontWeight.Bold), size = 28, x = X.Right, sz = UDim2.fromOffset(120, 32), pos = UDim2.new(1, -136, 0, 5) })
	cells = {}
	for i, o in ipairs(ORDER) do
		local w = 604 / #ORDER
		local cell = frame(card, { Position = UDim2.fromOffset(18 + (i - 1) * w, 42), Size = UDim2.fromOffset(w - 8, 24), BackgroundTransparency = 1 })
		local bar = frame(cell, { Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = C.FAINT })
		local t = text(cell, o[2], { font = MK.oswald(Enum.FontWeight.Medium), size = 15, color = C.SOFT, sz = UDim2.new(1, 0, 0, 18), pos = UDim2.fromOffset(0, 6) })
		cells[o[1]] = { bar, t }
	end
end

local tags = {}
local function tag(part, label)
	local g = tags[part]
	if g then return g end
	g = Instance.new("BillboardGui")
	g.Name, g.Adornee, g.AlwaysOnTop, g.LightInfluence = "PieceTag", part, true, 0
	g.Size, g.MaxDistance = UDim2.fromOffset(150, 40), 160
	g.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
	g.Parent = player.PlayerGui
	local box = Instance.new("Frame")
	box.AutomaticSize, box.Size = Enum.AutomaticSize.X, UDim2.fromOffset(0, 24)
	box.AnchorPoint, box.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	box.BackgroundColor3, box.BackgroundTransparency, box.BorderSizePixel = C.PANEL, 0.12, 0
	box.Parent = g
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 10), UDim.new(0, 10)
	pad.Parent = box
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency, l.AutomaticSize, l.Size = 1, Enum.AutomaticSize.X, UDim2.new(0, 0, 1, 0)
	l.FontFace, l.TextSize, l.TextColor3, l.Text = MK.oswald(Enum.FontWeight.Bold), 16, C.BONE, string.upper(label)
	l.Parent = box
	local red = Instance.new("Frame")
	red.Size, red.Position, red.BorderSizePixel, red.BackgroundColor3 = UDim2.new(1, 20, 0, 2), UDim2.new(0, -10, 1, 0), 0, C.ACCENT
	red.Parent = box
	tags[part] = g
	return g
end
local function sweep(keep)
	for part, g in pairs(tags) do
		if not keep[part] or not part.Parent then g:Destroy() tags[part] = nil end
	end
end

while true do
	task.wait(0.2)
	local need = workspace:GetAttribute("Truck_Need")
	if need == "?" then continue end
	if need == nil and not card then
		if workspace:GetAttribute("Truck_Total") or time() > 60 then break end
		continue
	end
	if not card then build() end
	local total, left, set = workspace:GetAttribute("Truck_Total") or #ORDER, 0, {}
	for id in string.gmatch(need or "", "[^,]+") do set[id] = true left += 1 end
	count.Text = ("%d/%d"):format(total - left, total)
	for id, c in pairs(cells) do
		local done = not set[id]
		c[1].BackgroundColor3 = done and C.BONE or C.FAINT
		c[2].TextColor3 = done and C.DIM or C.BONE
	end
	card.Visible = not (_G.MENU_OPEN or _G.INVENTORY_OPEN or _G.OVERLAY_OPEN)
	-- what to walk to
	local keep, cargo = {}, workspace:FindFirstChild("HighwayCargo")
	local mine
	for _, m in ipairs(cargo and cargo:GetChildren() or {}) do
		if m:GetAttribute("CarriedBy") == player.UserId then mine = tostring(m:GetAttribute("CargoType")):match("^Part_(.+)") end
	end
	if card.Visible then
		if mine then
			local veh = workspace:FindFirstChild("Vehicles")
			for _, v in ipairs(veh and veh:GetChildren() or {}) do
				local at = v:FindFirstChild("Chassis") and v.Chassis:FindFirstChild("Fit_" .. mine)
				if at then keep[at] = true tag(at, "Put it here") end
			end
		else
			for _, m in ipairs(cargo and cargo:GetChildren() or {}) do
				local id = tostring(m:GetAttribute("CargoType")):match("^Part_(.+)")
				if id and set[id] and m.PrimaryPart and not m:GetAttribute("CarriedBy") then
					keep[m.PrimaryPart] = true
					tag(m.PrimaryPart, m:GetAttribute("CargoLabel") or id)
				end
			end
		end
	end
	sweep(keep)
	if left == 0 then
		doneAt = doneAt or os.clock()
		if os.clock() - doneAt > 4 then card:Destroy() sweep({}) break end
	end
end
