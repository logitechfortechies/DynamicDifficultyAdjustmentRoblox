local Customization = {

	-- Wave Settings
	WaitingText = "",
	CountdownTextFormat = "Wave starting in %d",
	WaveTextFormat = "Wave %d",
	CountdownFailText = "No maps voted, restarting countdown...",
	CountdownSuccessText = "Loading %s...",
	CountdownDuration = 10,
	WaveStartSound = "rbxassetid://4398694764",
	WaveEndSound = "rbxassetid://4816965875",

	-- Map Settings
	mapVoting = false,
	defaultMapKey = "Map1",
	MapList = {
		Map1 = "Grasslands",
		Map2 = "Town",
	},

	-- Zombie Settings
	SpawnCap = 65,
	BaseZombies = 10,

	ZombieList = {
		{ name = "NormalZombie1", startWave = 1 },
		{ name = "NormalZombie2", startWave = 1 },
		{ name = "NormalZombie3", startWave = 1 },
		{ name = "NormalZombie4", startWave = 1 },
		{
			name = "RunnerZombie1",
			startWave = 3,
			perWave = 1
		},
		{
			name = "TankZombie1",
			startWave = 3,
			perWave = 1,
		},
	}

}

return Customization