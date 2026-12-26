--!nocheck
-- WarChatServer (Script, ServerScriptService, match places) - Dec 26 2026, Alex: the WAR had no chat at all.
-- Two channels: ALL is Roblox's own RBXGeneral, TEAM is "WarTeam" - the server hands a message on only to people who are on the writer's side at
-- that moment (player attribute WarSide), so nobody can listen in after changing sides. Roblox filters every line. What you see: WarChat (client).
local Players, TCS, RS = game:GetService("Players"), game:GetService("TextChatService"), game:GetService("ReplicatedStorage")
local War = require(RS:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("WarConfig"))
while not War.on() do task.wait(1) end
local folder = TCS:WaitForChild("TextChannels", 20) or TCS
local team = Instance.new("TextChannel")
team.Name = "WarTeam"
local function sideOf(source)
	local p = source and Players:GetPlayerByUserId(source.UserId)
	return p and p:GetAttribute("WarSide")
end
team.ShouldDeliverCallback = function(message, to)
	if message.Text:sub(1, 1) == ";" then return false end -- a command is nobody's business
	local a, b = sideOf(message.TextSource), sideOf(to)
	return a ~= nil and a == b
end
team.Parent = folder
local function add(p)
	for _ = 1, 4 do
		if not p.Parent or pcall(function() team:AddUserAsync(p.UserId) end) then return end
		task.wait(2)
	end
end
Players.PlayerAdded:Connect(add)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(add, p) end
