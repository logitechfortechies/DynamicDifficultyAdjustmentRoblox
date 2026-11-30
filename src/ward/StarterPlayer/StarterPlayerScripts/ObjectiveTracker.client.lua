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
local GOTHAM = "rbxasset://fonts/families/GothamSSm.json"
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
local function compute()
	if _G.MENU_OPEN then return nil end
	local char = player.Character
	if player:GetAttribute("InGame") ~= true and (player:GetAttribute("QueuePad") or player:GetAttribute("Boarded")) then
		return { key = "convoy", title = "Deploying to Shimokawa Ward", steps = {
			{ text = "Stay in the boarding box - the convoy leaves when the countdown ends" },
			{ text = "Step out to stay in the Sanctuary", optional = true },
		} }
	end
	if player:GetAttribute("InGame") ~= true then
		return { key = "sanctuary", title = "Prepare in the Sanctuary", steps = {
			{ text = "Store or take gear at the stash chest", optional = true },
			{ text = "Board the army convoy on the road to deploy" },
		} }
	end
	if char and char:GetAttribute("Downed") then
		local left = (char:GetAttribute("BleedOutAt") or 0) - now()
		return { key = "downed", title = "You're down", urgent = true, steps = {
			{ text = "Hold on - a teammate can still revive you" .. (left > 0 and ("  (" .. mmss(left) .. ")") or "") },
		} }
	end
	local ready, calling = extractionInfo()
	if calling then
		local label = calling:GetAttribute("Label") or "the extraction point"
		local left = (calling:GetAttribute("EndsAt") or 0) - now()
		return { key = "hold:" .. calling.Name, title = "Hold the extraction zone", urgent = true, steps = {
			{ text = ("Stay inside the circle at %s until evac arrives  (%s)"):format(label, mmss(left)) },
			{ text = "Survive the horde" },
		} }
	end
	local steps = {}
	local stepKey
	if ready > 0 then
		steps[1] = { text = Keybinds.fmt(("Reach an extraction point and call evac  (%d ready - see map [M])"):format(ready)) }
		stepKey = "ready"
	else
		steps[1] = { text = "Extraction is recharging - stay alive" }
		stepKey = "cooldown"
	end
	local left, total = cachesLeft()
	if total > 0 then
		steps[2] = { text = ("Search supply caches  (%d of %d left)"):format(left, total), optional = true }
	end
	return { key = "escape:" .. stepKey, title = "Escape Shimokawa Ward", steps = steps }
end
_G.GetObjective = compute

