-- HarvestClient
--
-- What you drew out of a body (HarvestService -> HarvestFeed), in the pickup
-- feed: Kegare as a harvested crafting material, a Tainted Specimen with a
-- reminder that it only counts once you've extracted with it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HG   = ReplicatedStorage:WaitForChild("HorrorGame")
local feed = HG:WaitForChild("Remotes"):WaitForChild("HarvestFeed")

local SPECIMEN_RED = Color3.fromRGB(196, 72, 64)

feed.OnClientEvent:Connect(function(list)
	if type(list) ~= "table" or not _G.PushPickupFeed then return end
	for _, e in ipairs(list) do
		if type(e) == "table" and type(e.id) == "string" then
			local q = math.max(1, math.floor(tonumber(e.q) or 1))
			if e.id == "TaintedSpecimen" then
				pcall(_G.PushPickupFeed, e.id, q, { header = "TAINTED SPECIMEN  \u{00B7}  EXTRACT WITH IT", color = SPECIMEN_RED })
			else
				pcall(_G.PushPickupFeed, e.id, q, { header = "KEGARE HARVESTED" })
			end
		end
	end
end)
