local ProximityPromptService = game:GetService("ProximityPromptService")
local Players = game:GetService("Players")
local player = Players.LocalPlayer

ProximityPromptService.PromptShown:Connect(function(promptInstance: ProximityPrompt)
	if promptInstance.Style == Enum.ProximityPromptStyle.Default then return end
	local CustomProximity = game.ReplicatedStorage:WaitForChild("CustomProximity", 10):Clone()
	CustomProximity.Parent = promptInstance.Parent

	local hiddenConn
	hiddenConn = promptInstance.PromptHidden:Connect(function()
		hiddenConn:Disconnect()
		if CustomProximity and CustomProximity.Parent then
			CustomProximity:Destroy()
		end
	end)

	local charConn
	charConn = player.CharacterRemoving:Connect(function()
		charConn:Disconnect()
		if hiddenConn then hiddenConn:Disconnect() end
		if CustomProximity and CustomProximity.Parent then
			CustomProximity:Destroy()
		end
	end)
end)