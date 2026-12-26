-- ObjectiveTracker
local Keybinds = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Keybinds")) -- Settings > CONTROLS
--
-- RE-style objective: a title plus one or two steps, worked out from the game
-- state (Sanctuary / in the ward / extraction inbound / downed). Nov 28 2026: it only
-- works the objective out now; ProgressHud draws it in the HUD's left column (HudLayout)
-- and the FieldMenu map shows it, both through _G.GetObjective().

local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local OSWALD = "rbxasset://fonts/families/Oswald.json"
local GOTHAM = "rbxasset://fonts/families/RobotoCondensed.json"
local BONE = Color3.fromRGB(232, 224, 210)
local SOFT = Color3.fromRGB(190, 186, 178)
local RED  = Color3.fromRGB(226, 64, 52)

local SHOW_TIME = 7

local function now() return workspace:GetServerTimeNow() end
local function mmss(s) s = math.max(0, math.floor(s)); return ("%d:%02d"):format(s // 60, s % 60) end

local function extractionInfo()
	local points = workspace:FindFirstChild("ExtractionPoints")
	local ready, calling, total = 0, nil, 0
	for _, p in ipairs(points and points:GetChildren() or {}) do
		total += 1
		local st = p:GetAttribute("State")
		if st == "Ready" then ready += 1 elseif st == "Calling" then calling = p end
	end
	return ready, calling, total
end

local function cachesLeft()
	local f = workspace:FindFirstChild("LootContainers")
	local left, total = 0, 0
	for _, m in ipairs(f and f:GetChildren() or {}) do
		total += 1
		if not m:GetAttribute("Searched") then left += 1 end
	end
	return left, total
end

-- { key = string (changes only when the objective really changes),
--   title = string, urgent = bool, steps = { { text = string, optional = bool } } }
local MODE = require(game:GetService("ReplicatedStorage").HorrorGame.Modules.PlaceConfig).matchMode()

-- Tokoyo Death Highway: the truck, the next rest stop, the way home
local function road()
	local function n(a) return tonumber(workspace:GetAttribute(a)) or 0 end
	if workspace:GetAttribute("Highway_Extracting") == true then
		local boarding = workspace:GetAttribute("Highway_HeliState") == "Boarding"
		return { key = boarding and "heliboard" or "heli", title = boarding and "Get on the helicopter" or "Hold out", urgent = true, steps = {
			{ text = boarding and "Stand on the pad" or "Stay by the red smoke until it lands" } } }
	end
	if workspace:GetAttribute("HMV_Stalled") == true then
		return { key = "stalled", title = "Find fuel", urgent = true, steps = { { text = "Look for a red jerrycan and carry it to the truck" } } }
	end
	if n("HMV_HullMax") > 0 and n("HMV_HullHP") <= 0 then
		return { key = "wreck", title = "Fix the truck", urgent = true, steps = { { text = "Carry a repair kit to the truck" } } }
	end
	if workspace:GetAttribute("Loop_N") then return nil end -- the loop has its own card at the top
	if workspace:GetAttribute("Highway_InWaystation") == true and n("Highway_CurrentKm") > 1 then
		return { key = "stop", title = "You made it to a rest stop", steps = {
			{ text = "Fix the truck, trade, eat" }, { text = Keybinds.fmt("Fly home with your loot [P], or keep going"), optional = true } } }
	end
	local left = 10 - (n("Highway_CurrentKm") % 10)
	return { key = "drive:" .. math.floor(n("Highway_CurrentKm") / 10), title = "Reach the next rest stop", steps = {
		{ text = ("%.1f km to go"):format(left) }, { text = "Search buildings on the way", optional = true } } }
end

-- { key = string (changes only when the objective really changes),
--   title = string, urgent = bool, steps = { { text = string, optional = bool } } }
local function compute()
	if _G.MENU_OPEN then return nil end
	local char = player.Character
	if player:GetAttribute("InGame") ~= true and (player:GetAttribute("QueuePad") or player:GetAttribute("Boarded")) then
		return { key = "convoy", title = "Leaving soon", steps = {
			{ text = "Stay in the box. Step out to cancel." },
		} }
	end
	if player:GetAttribute("InGame") ~= true then
		return { key = "sanctuary", title = Keybinds.fmt("Press P to go out"), steps = {
			{ text = "Your saved gear is in the stash", optional = true },
		} }
	end
	if char and char:GetAttribute("Downed") then
		local left = (char:GetAttribute("BleedOutAt") or 0) - now()
		return { key = "downed", title = "You are down", urgent = true, steps = {
			{ text = "A teammate can still pick you up" .. (left > 0 and ("  (" .. mmss(left) .. ")") or "") },
		} }
	end
	if MODE == "Endless" then return road() end
	local ready, calling = extractionInfo()
	if calling then
		local label = calling:GetAttribute("Label") or "the exit"
		local left = (calling:GetAttribute("EndsAt") or 0) - now()
		return { key = "hold:" .. calling.Name, title = "Hold out", urgent = true, steps = {
			{ text = ("Stay in the circle at %s. Help lands in %s"):format(label, mmss(left)) },
		} }
	end
	local steps = {}
	local stepKey
	if ready > 0 then
		steps[1] = { text = Keybinds.fmt(("Go to an exit and call for help  (%d open - see map [M])"):format(ready)) }
		stepKey = "ready"
	else
		steps[1] = { text = "No exit is open yet. Stay alive" }
		stepKey = "cooldown"
	end
	local left, total = cachesLeft()
	if total > 0 then
		steps[2] = { text = ("Search for loot  (%d of %d left)"):format(left, total), optional = true }
	end
	return { key = "escape:" .. stepKey, title = "Get out alive", steps = steps }
end
_G.GetObjective = compute


-- (loop 8) Dec 24 2026
