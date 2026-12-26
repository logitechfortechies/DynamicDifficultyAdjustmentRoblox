--!nocheck
-- RoadKind (Modules, Dec 26 2026): which things on the Highway give way, and to whom. Shared by RoadWreck and RoadWreckClient.
local K = {}
local CAR = { HK_Sedan = true, HK_Hatch = true, HK_Van = true, HK_BoxTruck = true, HK_Bus = true, HK_KeiTruck = true, TLN_WreckHMV = true, TLN_WreckTruck = true }
local NAME = { HK_Lamp = "pole", WK_Pole = "pole", HK_GuardRail = "rail", HK_GuardRailBent = "rail", HK_Jersey = "block", SW_Poster = "small" }
local SMALL = { "^AK_Cone", "^AK_Trash", "^LK_", "^WR_", "^AK_Barrel", "^AK_Sign", "^HK_Sign", "^HK_Cone", "^SW_" }
local TREE = { "^Fir_", "^Cedar_", "^Birch", "^Pine", "^Maple", "^Sakura", "^Tree" }
function K.of(m)
	local n = m.Name
	if CAR[n] then return "car" end
	if NAME[n] then return NAME[n] end
	for _, p in ipairs(TREE) do if n:find(p) then return "tree" end end
	for _, p in ipairs(SMALL) do if n:find(p) then return "small" end end
	return nil
end
function K.breaks(kind, speed, heavy)
	if kind == "small" then return speed > 5 end
	if kind == "pole" then return speed > 13 or heavy end
	if kind == "car" then return speed > 7 end
	if kind == "tree" then return heavy or speed > 30 end
	return heavy and speed > 5 -- guard rails and concrete: only a tank
end
-- somebody needs this one: a prompt on it, or somebody alive and on his feet beside it
local kept = setmetatable({}, { __mode = "k" })
function K.keep(m)
	local t = kept[m]
	if t and os.clock() - t[1] < 4 then return t[2] end
	local yes = m:FindFirstChildWhichIsA("ProximityPrompt", true) ~= nil or m:GetAttribute("Keep") == true
	if not yes and K.of(m) ~= "small" then
		local p = m:GetPivot().Position
		for _, f in ipairs({ m.Parent, workspace:FindFirstChild("Allies") }) do
			for _, a in ipairs(f and f:GetChildren() or {}) do
				local h = a:IsA("Model") and a:FindFirstChildOfClass("Humanoid")
				local r = h and h.Health > 0 and a:FindFirstChild("HumanoidRootPart")
				if r and r.CFrame.UpVector.Y > 0.7 and not a:GetAttribute("Dead") and (r.Position - p).Magnitude < 14 then yes = true break end
			end
			if yes then break end
		end
	end
	kept[m] = { os.clock(), yes }
	return yes
end
-- the thing on the road this part belongs to: a direct child of a chunk
function K.model(p, root)
	local m = p
	while m.Parent and m.Parent.Parent ~= root do m = m.Parent if m == workspace or m == nil then return nil end end
	return m.Parent and m:IsA("Model") and m or nil
end
return K
