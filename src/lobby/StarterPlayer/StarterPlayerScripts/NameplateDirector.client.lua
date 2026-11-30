--!nocheck
-- NameplateDirector (client, both places) - Nov 28 2026
-- Floating name tags (ally NPCs' AllyTag, other survivors' RankTag) are BillboardGuis with a fixed
-- pixel size, so a crowd of them stacks into an unreadable pile over the signs. This keeps only the
-- few that matter on screen: the nearest ones you're actually looking at, inside a short range.
-- Everything is hidden while the title menu, the Ops Hub or a full-screen overlay is up, and your
-- own rank tag is never drawn for you. Runs at 5 Hz; client-only (Enabled is set locally).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local IS_MATCH = require(RS:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("PlaceConfig")).isMatch()

-- the Sanctuary is crowded with people next to signs: fewer, closer tags there
local ALLY = { range = IS_MATCH and 40 or 20, max = IS_MATCH and 4 or 2 }
local PEER = { range = 45, max = 4 }
local LOOK_DOT = 0.45 -- roughly within the middle of the view

local tags = {} -- [BillboardGui] = "ally" | "peer" | "callout"

-- ally lines (AllyCallout, toggled by the server) stay up over the Ops Hub on purpose,
-- but not over the title menu, the field menu or a full-screen overlay
local function calloutHidden()
	return _G.MENU_OPEN == true or _G.FIELD_MENU_OPEN == true or _G.OVERLAY_OPEN == true
end

local function classify(d)
	if not d:IsA("BillboardGui") then return nil end
	if d.Name == "AllyTag" then return "ally" end
	if d.Name == "RankTag" then return "peer" end
	if d.Name == "AllyCallout" then return "callout" end
	return nil
end
local function track(d)
	local k = classify(d)
	if not k then return end
	tags[d] = k
	if k == "callout" then
		-- sit above the name tag by a fixed pixel gap: both are pixel-sized, so the old
		-- 1.3-stud gap shrank to nothing at range and the line covered the name
		d.StudsOffset = Vector3.new(0, 2.6, 0)
		d.SizeOffset = Vector2.new(0, 1.45)
		d:GetPropertyChangedSignal("Enabled"):Connect(function()
			if d.Enabled and calloutHidden() then d.Enabled = false end
		end)
	end
end

-- allies live in workspace.Allies; survivors' tags sit on their characters
local function scan(root)
	if not root then return end
	for _, d in ipairs(root:GetDescendants()) do track(d) end
end
scan(workspace:FindFirstChild("Allies"))
for _, p in ipairs(Players:GetPlayers()) do scan(p.Character) end
workspace.DescendantAdded:Connect(function(d)
	if d.ClassName == "BillboardGui" then track(d) end
end)

local function overlayUp()
	return _G.MENU_OPEN == true or _G.FIELD_MENU_OPEN == true or _G.OVERLAY_OPEN == true
		or (_G.IsLobbyHubOpen and _G.IsLobbyHubOpen() == true)
end

local function ownerAlive(bb)
	local model = bb:FindFirstAncestorOfClass("Model")
	local hum = model and model:FindFirstChildOfClass("Humanoid")
	return hum == nil or hum.Health > 0
end

local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 0.2 then return end
	acc = 0
	local hideAll = overlayUp()
	local camCF = camera.CFrame
	local camPos, look = camCF.Position, camCF.LookVector
	local myChar = player.Character
	local cands = { ally = {}, peer = {} }
	for bb, kind in pairs(tags) do
		if not bb.Parent then
			tags[bb] = nil
		elseif kind == "callout" then
			if bb.Enabled and calloutHidden() then bb.Enabled = false end
		elseif hideAll or (myChar and bb:IsDescendantOf(myChar)) then
			if bb.Enabled then bb.Enabled = false end
		else
			local part = bb.Adornee or bb.Parent
			if part and part:IsA("BasePart") then
				local off = part.Position - camPos
				local d = off.Magnitude
				local rule = kind == "ally" and ALLY or PEER
				if d <= rule.range and d > 0.1 and look:Dot(off / d) >= LOOK_DOT and ownerAlive(bb) then
					table.insert(cands[kind], { bb = bb, d = d })
				elseif bb.Enabled then
					bb.Enabled = false
				end
			end
		end
	end
	for kind, list in pairs(cands) do
		table.sort(list, function(a, b) return a.d < b.d end)
		local max = kind == "ally" and ALLY.max or PEER.max
		for i, e in ipairs(list) do
			local on = i <= max
			if e.bb.Enabled ~= on then e.bb.Enabled = on end
		end
	end
end)
