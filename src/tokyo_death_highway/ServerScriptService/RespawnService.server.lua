--!nocheck
-- RespawnService (ServerScriptService, Dec 24 2026): the Respawn button in Roblox's own menu.
-- It used to do nothing: the button only sets your health to 0 on your side, and dying is switched off there so
-- friends can revive you (DownedService). RespawnButton (StarterPlayerScripts) sends the click here instead.
--   Sanctuary: a new body at once.   Out in the field (or in a duel): a real death, so nobody uses it to get out of one.
local Players, RS = game:GetService("Players"), game:GetService("ReplicatedStorage")
local remotes = RS:WaitForChild("HorrorGame"):WaitForChild("Remotes")
local remote = remotes:FindFirstChild("RespawnRequest") or Instance.new("RemoteEvent")
remote.Name, remote.Parent = "RespawnRequest", remotes
local WAIT = 4
local function allowed()
	local PC = require(RS.HorrorGame.Modules:WaitForChild("PlaceConfig"))
	local m = RS.HorrorGame.Modules:FindFirstChild("HighwayLoop")
	if not m or (PC.matchMode() ~= "Endless" and workspace:GetAttribute("PlaceMode") ~= "Endless") then return true end
	local ok, L = pcall(require, m)
	return not ok or L.canReset == nil or L.canReset()
end
local last = {}
Players.PlayerRemoving:Connect(function(p) last[p] = nil end)
remote.OnServerEvent:Connect(function(p)
	local t = os.clock()
	if last[p] and t - last[p] < WAIT then return end
	last[p] = t
	if not allowed() then -- (Alex, Dec 24) the first loop on the Highway has to be lived through: HighwayLoop.RESET_FROM
		local hint = remotes:FindFirstChild("GameHint")
		if hint then hint:FireClient(p, "Not this time. Find the way out.", "locked") end
		return
	end
	if p:GetAttribute("IsDead") == true then return end -- the death screen brings them back by itself
	local c = p.Character
	local h = c and c.Parent and c:FindFirstChildOfClass("Humanoid")
	local field = p:GetAttribute("InGame") == true or p:GetAttribute("PvPDuelId") ~= nil
	if _G.TLN_RoadReset and _G.TLN_RoadReset(p) then -- the looping Highway: starting over by hand (HighwayLoopServer)
		print("[Respawn] " .. p.Name .. " started the road over")
		return
	end
	if field and h and c:FindFirstChild("HumanoidRootPart") and _G.TLN_LetDie then
		_G.TLN_LetDie(p, c)
	else
		p:LoadCharacter()
	end
	print(("[Respawn] %s used the menu button (%s)"):format(p.Name, field and "field" or "lobby"))
end)
