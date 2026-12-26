--!nocheck
-- HitEffectClient (LocalScript, StarterGui, all places: keep identical) - rebuilt Dec 23 2026
-- Draws what every shot and blow does where it lands (ImpactFx), for everyone's hits.
-- Your own hits are drawn the moment you fire (WeaponController calls _G.TLN_PredictImpact with what the
-- round meets on your screen); the server's word for the same hit, a round trip later, is then skipped.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HG = ReplicatedStorage:WaitForChild("HorrorGame")
local ImpactFx = require(HG:WaitForChild("Modules"):WaitForChild("ImpactFx"))
local hitEffect = HG:WaitForChild("Remotes"):WaitForChild("HitEffect", 30)
if not hitEffect then return end
if script:GetAttribute("Live") then return end
task.spawn(ImpactFx.warm)

local predicted = {} -- { pos, at, model of a melee hit }
_G.TLN_PredictImpact = function(d)
	if type(d) ~= "table" or typeof(d.position) ~= "Vector3" then return end
	table.insert(predicted, { d.position, os.clock(), d.melee and d.hitPart and d.hitPart.Parent or nil })
	if #predicted > 24 then table.remove(predicted, 1) end
	ImpactFx.play(d)
end

local function alreadyDrawn(d)
	local pos, body = d.position, d.melee and typeof(d.hitPart) == "Instance" and d.hitPart.Parent or nil
	local now = os.clock()
	for i = #predicted, 1, -1 do
		local p = predicted[i]
		if now - p[2] > 0.8 then
			table.remove(predicted, i)
		elseif (body and p[3] == body) or (not p[3] and not body and (p[1] - pos).Magnitude < 1.6) then
			table.remove(predicted, i)
			return true
		end
	end
	return false
end

local conn = hitEffect.OnClientEvent:Connect(function(d)
	if type(d) ~= "table" or typeof(d.position) ~= "Vector3" then return end
	if alreadyDrawn(d) then return end
	ImpactFx.play(d)
end)
script.Destroying:Connect(function() conn:Disconnect() end)
