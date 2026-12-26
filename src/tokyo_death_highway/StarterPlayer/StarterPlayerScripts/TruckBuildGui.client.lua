--!nocheck
-- TruckBuildGui (StarterPlayerScripts, Tokyo Death Highway only, Dec 23 2026)
-- "BUILD THE TRUCK 0/11": a card under the trip strip, a small label over every loose piece, and once you carry one,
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
local ORDER = { { "Wheels", "WHEELS", { "WheelFL", "WheelFR", "WheelRL", "WheelRR" } }, { "Doors", "DOORS", { "DoorFL", "DoorFR", "DoorRL", "DoorRR" } }, { "Battery", "BATTERY", { "Battery" } },
	{ "Hood", "BONNET", { "Hood" } }, { "RoofGun", "ROOF GUN", { "RoofGun" } } }
local ALL = 11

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
		local n, bars = #o[3], {} -- one bar for each piece of a kind
		for k = 1, n do bars[k] = frame(cell, { Position = UDim2.new((k - 1) / n, k > 1 and 2 or 0, 0, 0), Size = UDim2.new(1 / n, k > 1 and -2 or 0, 0, 4), BackgroundColor3 = C.FAINT }) end
		local t = text(cell, o[2], { font = MK.oswald(Enum.FontWeight.Medium), size = 15, color = C.SOFT, sz = UDim2.new(1, 0, 0, 18), pos = UDim2.fromOffset(0, 6) })
		cells[o[1]] = { bars, t, o[2], o[3] }
	end
end

local tags = {}
local function tag(part, label)
	local g = tags[part]
	if g and g.Parent then return g end
	label = string.upper(label)
	local font = MK.oswald(Enum.FontWeight.Bold)
	local w = #label * 9 + 24
	pcall(function()
		local p = Instance.new("GetTextBoundsParams")
		p.Text, p.Font, p.Size, p.Width = label, font, 17, 400
		w = math.ceil(game:GetService("TextService"):GetTextBoundsAsync(p).X) + 24
	end)
	g = Instance.new("BillboardGui")
	g.Name, g.Adornee, g.AlwaysOnTop, g.LightInfluence = "PieceTag", part, true, 0
	g.Size, g.MaxDistance = UDim2.fromOffset(w, 30), 160
	g.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
	local l = Instance.new("TextLabel")
	l.Size, l.BorderSizePixel = UDim2.fromScale(1, 1), 0
	l.BackgroundColor3, l.BackgroundTransparency = C.PANEL, 0.12
	l.FontFace, l.TextSize, l.TextColor3, l.Text = font, 17, C.BONE, label
	l.Parent = g
	local red = Instance.new("Frame")
	red.Size, red.Position, red.BorderSizePixel, red.BackgroundColor3 = UDim2.new(1, 0, 0, 2), UDim2.new(0, 0, 1, -2), 0, C.ACCENT
	red.Parent = l
	g.Parent = part -- on the thing itself (in PlayerGui it never drew)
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
	local total, left, set = workspace:GetAttribute("Truck_Total") or ALL, 0, {}
	for id in string.gmatch(need or "", "[^,]+") do set[id] = true left += 1 end
	count.Text = ("%d/%d"):format(total - left, total)
	for _, c in pairs(cells) do
		local have = 0
		for _, id in ipairs(c[4]) do if not set[id] then have += 1 end end
		for k, bar in ipairs(c[1]) do bar.BackgroundColor3 = k <= have and C.BONE or C.FAINT end
		c[2].TextColor3 = have == #c[4] and C.DIM or C.BONE
		c[2].Text = #c[4] > 1 and ("%s %d/%d"):format(c[3], have, #c[4]) or c[3]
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
