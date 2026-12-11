local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local remotes          = ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Remotes")
local parryRequest     = remotes:WaitForChild("ParryRequest")
local parrySuccess     = remotes:WaitForChild("ParrySuccess")
local parryFailed      = remotes:WaitForChild("ParryFailed")
local parryWindowOpen  = remotes:WaitForChild("ParryWindowOpen")
local parryWindowClose = remotes:WaitForChild("ParryWindowClose")
local WINDOW_DURATION = 0.417
local COOLDOWN        = 1.2
local MISS_LOCKOUT    = 0.35 -- a mistimed parry locks parrying briefly, so spamming the remote can't block everything
local playerState = {}
local function getState(player)
	if not playerState[player] then
		playerState[player] = {
			windowOpen     = false,
			windowEndsAt   = 0,
			onParried      = nil,
			token          = 0,
			cooldownEndsAt = 0,
		}
	end
	return playerState[player]
end
local PARRY_HUD_MAX_DISTANCE = 5
_G.OpenParryWindow = function(player, onParried, enemyModel)
	if not player then return function() end end
	if _G.GrabbedPlayers and _G.GrabbedPlayers[player] then
		return function() end
	end
	local state = getState(player)
	local now   = os.clock()
	local token = now
	state.windowOpen   = true
	state.windowEndsAt = now + WINDOW_DURATION
	state.onParried    = onParried
	state.token        = token
	-- Só mostra o HUD se o inimigo estiver perto o suficiente
	local _showHUD = true
	local _char = player.Character
	local _pRoot = _char and _char:FindFirstChild("HumanoidRootPart")
	local _eRoot = enemyModel and (enemyModel:FindFirstChild("HumanoidRootPart") or enemyModel.PrimaryPart)
	local isBoss = enemyModel and (enemyModel:GetAttribute("IsBoss") == true or string.sub(enemyModel.Name, 1, 5) == "Boss_")
	local maxDist = isBoss and 21 or PARRY_HUD_MAX_DISTANCE
	if _pRoot and _eRoot then
		if (_pRoot.Position - _eRoot.Position).Magnitude > maxDist then
			_showHUD = false
		end
	end
	if _showHUD then
		parryWindowOpen:FireClient(player, WINDOW_DURATION, enemyModel)
	end
	task.delay(WINDOW_DURATION, function()
		if state.token ~= token then return end
		state.windowOpen = false
		state.onParried  = nil
		parryWindowClose:FireClient(player)
	end)
	return function()
		if state.token ~= token then return end
		state.windowOpen = false
		state.onParried  = nil
		state.token      = -1
		parryWindowClose:FireClient(player)
	end
end
parryRequest.OnServerEvent:Connect(function(player)
	local state = getState(player)
	local now   = os.clock()
	if now < state.cooldownEndsAt then
		parryFailed:FireClient(player, "cooldown")
		return
	end
	if state.windowOpen and now <= state.windowEndsAt then
		local cb    = state.onParried
		local token = state.token
		state.windowOpen     = false
		state.onParried      = nil
		state.token          = -1
		state.cooldownEndsAt = now + COOLDOWN
		-- MeleeServer accepts a "counter" (Parry Counter riposte) shortly after this
		player:SetAttribute("ParriedAt", workspace:GetServerTimeNow())
		parrySuccess:FireClient(player)
		parryWindowClose:FireClient(player)
		if cb then task.spawn(cb) end
	else
		state.cooldownEndsAt = now + MISS_LOCKOUT
		parryFailed:FireClient(player, "mistimed")
	end
end)
Players.PlayerRemoving:Connect(function(player)
	playerState[player] = nil
end)
Players.PlayerAdded:Connect(function(player)
	player.CharacterRemoving:Connect(function()
		local state = playerState[player]
		if not state then return end
		state.token = -1
		state.windowOpen = false
		state.onParried  = nil
		parryWindowClose:FireClient(player)
	end)
end)
for _, player in ipairs(Players:GetPlayers()) do
	player.CharacterRemoving:Connect(function()
		local state = playerState[player]
		if not state then return end
		state.token = -1
		state.windowOpen = false
		state.onParried  = nil
		parryWindowClose:FireClient(player)
	end)
end