-- DownedService
--
-- Co-op "downed" state for Survival.
--  * At 0 HP a deployed player goes DOWN instead of dying, as long as another
--    survivor is standing within RESCUE_RANGE (match servers are public and
--    the ward is big: someone at the far end of it is no help). Downed players
--    can only crawl, can't shoot, and zombies ignore them.
--  * Any survivor holds E on them (RevivePrompt) to revive them at 35% HP.
--  * After BLEED_OUT seconds, or once nobody standing is left in range, the
--    downed player dies normally and DeathSystemServer takes over.
--  * Players with nobody near, and players in the lobby, simply die as before.
--  * Nov 28 2026: allies count as rescuers too. If an ally (AllyService) can get to you, you go
--    down instead of dying, and the nearest one runs over, kneels and revives you
--    (_G.TLN_AllyRescue -> _G.TLN_ReviveByAlly): a medic brings you back at 60%, anyone else at 35%.
--
-- Player deaths are decided on the client that owns the character, so
-- DownedClient disables the Dead humanoid state and only re-enables it when
-- this script sets the AllowDeath attribute on the character.

local Players = game:GetService("Players")

local BLEED_OUT = 30
local REVIVE_HOLD = 3
local REVIVE_RANGE = 12
local REVIVE_HEALTH_FRACTION = 0.35
local RESCUE_RANGE = 220 -- studs: a standing survivor this close could still reach you

local function now() return workspace:GetServerTimeNow() end

-- Dev switch: set the Workspace attribute DebugSoloDowned = true to test the
-- downed state alone (no teammate needed, no instant squad wipe). Off by default.
local function soloDebug() return workspace:GetAttribute("DebugSoloDowned") == true end

local function isStanding(p)
	local char = p.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return p:GetAttribute("InGame") == true
		and hum ~= nil and hum.Health > 0
		and char:GetAttribute("Downed") ~= true
		and char:GetAttribute("AllowDeath") ~= true
end

-- Is a survivor (other than `except`) standing within RESCUE_RANGE of `char`?
local function anyoneStanding(except, char)
	local root = char and char:FindFirstChild("HumanoidRootPart")
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= except and isStanding(p) then
			local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if not root or (r and (r.Position - root.Position).Magnitude <= RESCUE_RANGE) then return true end
		end
	end
	return false
end

-- an ally who could reach this downed survivor (AllyService)
local function allyCanRescue(char)
	local f = _G.TLN_AllyCanRescue
	if not f then return false end
	local ok, yes = pcall(f, char)
	return ok and yes == true
end

local function removePrompt(char)
	local root = char:FindFirstChild("HumanoidRootPart")
	local prompt = root and root:FindFirstChild("RevivePrompt")
	if prompt then prompt:Destroy() end
end

-- Let the character die for real (DeathSystemServer handles the rest).
local function allowDeath(player, char)
	if not char or not char.Parent or char:GetAttribute("AllowDeath") then return end
	char:SetAttribute("AllowDeath", true)
	char:SetAttribute("Downed", false)
	char:SetAttribute("BleedOutAt", nil)
	player:SetAttribute("Downed", false)
	removePrompt(char)
	local hum = char:FindFirstChildOfClass("Humanoid")
	-- The Dead state is disabled on BOTH the server and the client while the
	-- player can be downed; re-enable it here or the server never registers
	-- the death (and DeathSystemServer never respawns them).
	if hum then pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Dead, true) end) end
	-- Give the client a moment to re-enable its side first.
	task.delay(0.25, function()
		if hum and hum.Parent then
			hum.Health = 0
			pcall(function() hum:ChangeState(Enum.HumanoidStateType.Dead) end)
		end
	end)
end

local function checkWipe()
	if soloDebug() then return end
	for _, p in ipairs(Players:GetPlayers()) do
		local c = p.Character
		if c and c:GetAttribute("Downed") == true and c:GetAttribute("AdminDowned") ~= true and not anyoneStanding(p, c) and not allyCanRescue(c) then
			print(("[DownedService] Nobody standing in range - %s bleeds out"):format(p.Name))
			allowDeath(p, c)
		end
	end
end

local function revive(player, char, reviver)
	if reviver == player or not char.Parent or char:GetAttribute("Downed") ~= true then return end
	if not isStanding(reviver) then return end
	local root = char:FindFirstChild("HumanoidRootPart")
	local rroot = reviver.Character and reviver.Character:FindFirstChild("HumanoidRootPart")
	if not root or not rroot or (root.Position - rroot.Position).Magnitude > REVIVE_RANGE then return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	char:SetAttribute("Downed", false)
	char:SetAttribute("BleedOutAt", nil)
	player:SetAttribute("Downed", false)
	removePrompt(char)
	-- a Doctor brings them back at 70% (RosterService, "revive" = x2)
	local frac = math.min(0.9, REVIVE_HEALTH_FRACTION * (_G.TLN_RoleMult and _G.TLN_RoleMult(reviver, "revive") or 1))
	if hum then hum.Health = math.max(1, math.floor(hum.MaxHealth * frac)) end
	print(("[DownedService] %s revived %s"):format(reviver.Name, player.Name))
end

-- an ally finished reviving (AllyService checked range and time itself)
_G.TLN_ReviveByAlly = function(player, frac)
	local char = player and player.Character
	if not char or char:GetAttribute("Downed") ~= true then return false end
	local hum = char:FindFirstChildOfClass("Humanoid")
	char:SetAttribute("Downed", false)
	char:SetAttribute("BleedOutAt", nil)
	player:SetAttribute("Downed", false)
	removePrompt(char)
	if hum then hum.Health = math.max(1, math.floor(hum.MaxHealth * math.clamp(tonumber(frac) or REVIVE_HEALTH_FRACTION, 0.1, 0.9))) end
	print(("[DownedService] an ally revived %s"):format(player.Name))
	return true
end

local function goDown(player, char, hum)
	char:SetAttribute("Downed", true)
	player:SetAttribute("Downed", true)
	local bleedAt = now() + BLEED_OUT
	char:SetAttribute("BleedOutAt", bleedAt)
	hum.Health = 1

	local root = char:FindFirstChild("HumanoidRootPart")
	if root then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "RevivePrompt"
		prompt.ActionText = "Revive"
		prompt.ObjectText = player.DisplayName
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.HoldDuration = REVIVE_HOLD
		prompt.MaxActivationDistance = 9
		prompt.RequiresLineOfSight = false
		prompt.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
		prompt.Parent = root
		prompt.Triggered:Connect(function(reviver) revive(player, char, reviver) end)
	end
	print(("[DownedService] %s is down (bleeds out in %ds)"):format(player.Name, BLEED_OUT))
	if _G.TLN_AllyRescue then task.defer(function() pcall(_G.TLN_AllyRescue, player) end) end

	task.spawn(function()
		while char.Parent and char:GetAttribute("Downed") == true do
			if now() >= bleedAt then
				allowDeath(player, char)
				break
			end
			task.wait(0.25)
		end
	end)
	checkWipe()
end

local function onCharacterAdded(player, char)
	player:SetAttribute("Downed", false)
	local hum = char:WaitForChild("Humanoid", 10)
	if not hum then return end
	pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false) end)
	hum.HealthChanged:Connect(function(h)
		if h > 0 or char:GetAttribute("AllowDeath") then return end
		if char:GetAttribute("Downed") == true then
			hum.Health = 1 -- already down: stay down until revive or bleed-out
			return
		end
		if player:GetAttribute("InGame") == true and player:GetAttribute("Mode") ~= "War" and (anyoneStanding(player, char) or allyCanRescue(char) or soloDebug()) then
			goDown(player, char, hum)
		else
			allowDeath(player, char)
		end
	end)
	hum.Died:Connect(checkWipe)
end

local function onPlayerAdded(player)
	player.CharacterAdded:Connect(function(char) onCharacterAdded(player, char) end)
	if player.Character then onCharacterAdded(player, player.Character) end
	player:GetAttributeChangedSignal("InGame"):Connect(checkWipe)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, p in ipairs(Players:GetPlayers()) do onPlayerAdded(p) end
Players.PlayerRemoving:Connect(function() task.defer(checkWipe) end)
-- rescuers walk away too: look again every couple of seconds
task.spawn(function()
	while true do
		task.wait(2)
		checkWipe()
	end
end)

_G.TLN_AdminDown = function(p)
	local char = p and p.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not hum or hum.Health <= 0 then return false, (p and p.Name or "Player") .. " has no living character" end
	if char:GetAttribute("Downed") == true then return false, p.Name .. " is already downed" end
	char:SetAttribute("AdminDowned", true)
	goDown(p, char, hum)
	return true, p.Name .. " knocked into downed state"
end

_G.TLN_AdminRevive = function(p)
	local char = p and p.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not hum then return false, (p and p.Name or "Player") .. " has no character" end
	local wasDown = char:GetAttribute("Downed") == true
	char:SetAttribute("Downed", false)
	char:SetAttribute("BleedOutAt", nil)
	char:SetAttribute("AdminDowned", nil)
	p:SetAttribute("Downed", false)
	removePrompt(char)
	hum.Health = hum.MaxHealth
	return true, p.Name .. (wasDown and " revived & healed to full" or " healed to full")
end

_G.TLN_LetDie = allowDeath -- (RespawnService: the Respawn button in the menu)
print("[DownedService] Active.")

-- (war 1) Dec 25 2026
