-- _QA.Boot (Studio QA only): start the test kit in a running Play session.
--   require(game.ServerStorage._QA.Boot:Clone()).run(true)  -- from the Server side
local Boot = {}
Boot.LOADOUT = {
	{"M4", 1}, {"Shotgun", 1}, {"Magnum44", 1}, {"SMG", 1}, {"Judge", 1}, {"HuntingRifle", 1}, {"FireAxe", 1},
	{"Ammo9mm", 150}, {"AmmoRifle", 150}, {"AmmoShotgun", 60}, {"Ammo44", 40}, {"Ammo308", 40},
}
function Boot.run(giveLoadout)
	local SS = game:GetService("ServerStorage")
	local Players = game:GetService("Players")
	local p = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
	local t0 = os.clock()
	while (not p.Character or (game.PlaceId ~= 1321710640 and p:GetAttribute("InGame") ~= true)) and os.clock() - t0 < 25 do task.wait(0.25) end
	if not SS:FindFirstChild("_TestCmd") then
		local kit = SS._QA._TestKit:Clone()
		kit.Enabled = true
		kit.Parent = game:GetService("ServerScriptService")
	end
	local cmd = SS:WaitForChild("_TestCmd", 5)
	local r = { cmd:Invoke("god") }
	workspace:SetAttribute("QA_NoSpawns", true) -- ZombieRoundDirector: no ambient spawns / hordes
	if giveLoadout then
		table.insert(r, cmd:Invoke("clearEnemies"))
		table.insert(r, cmd:Invoke("give", Boot.LOADOUT))
	end
	table.insert(r, cmd:Invoke("probe"))
	task.wait(1.5)
	table.insert(r, cmd:Invoke("inv"))
	return table.concat(r, "\n")
end
return Boot
