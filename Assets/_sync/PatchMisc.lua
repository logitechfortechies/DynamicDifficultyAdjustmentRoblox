-- small patches that go with the new Highway buildings (Dec 22 2026): { ScriptName = function(src) -> src, log }
local function rep(src, a, new, log, all)
	local i, j = src:find(a, 1, true)
	if not i then table.insert(log, "MISS " .. a:sub(1, 46)) return src end
	table.insert(log, "ok " .. a:sub(1, 30))
	return src:sub(1, i - 1) .. new .. src:sub(j + 1)
end
return {
	WaystationService = function(src)
		local log = {}
		src = rep(src, "		currentWS.gateBar.CanCollide = false\n		currentWS.gateBar.Transparency = 0.85", [[		currentWS.gateBar.CanCollide = false
		local shutter = currentWS.model and currentWS.model:FindFirstChild("GateShutter")
		if shutter then -- the steel shutter rolls up into the mouth of the tunnel
			game:GetService("TweenService"):Create(shutter, TweenInfo.new(4.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = shutter.CFrame + Vector3.new(0, 25, 0) }):Play()
			task.delay(4.7, function() if shutter.Parent then shutter:Destroy() end end)
		end]], log)
		src = rep(src, "	heliPost.CFrame = CFrame.new(lzPos + Vector3.new(15, 2.1, 0))", "	heliPost.Transparency = 1 -- the red box beside the pad (HK_Helipad) is what you see\n	heliPost.CFrame = CFrame.new(lzPos + Vector3.new(25.6, 2.1, -4))", log)
		src = rep(src, '"Open Highway Trader & Sell Relics", ("Aoi · Shrine Trader (x%.2f)")', '"Buy and sell", ("Aoi (pays ×%.2f)")', log)
		src = rep(src, '"Open HMV Upgrades", "Daichi · Convoy Mechanic"', '"Fix and upgrade the truck", "Daichi"', log)
		src = rep(src, '"Eat Hot Ramen (Full Heal + Boost)", "Goro · Convoy Cook"', '"Eat hot ramen (full health)", "Goro"', log)
		src = rep(src, '"Call RAIJIN 1-1 Gunship Support", "Capt. Arai · JGSDF Air Net"', '"Call the gunship", "Capt. Arai"', log)
		src = rep(src, '"Pop Red Smoke — Call Kestrel 2 Evac (FREE)", "Kestrel 2 Helipad LZ"', '"Call the helicopter and go home", "Helicopter pad"', log)
		src = rep(src, '"Ring Extraction Bell (Call Kestrel 2)", "Kestrel 2 Safe Out"', '"Call the helicopter and go home", "Bell"', log)
		src = rep(src, '("Push Deeper (Past %d km)"):format(targetKm), "Torii Fog Tunnel Barrier"', '("Open the tunnel (after %d km)"):format(targetKm), "Tunnel gate"', log)
		src = rep(src, '	workspace:SetAttribute("Highway_WaystationPadPos", nil)\nend)', [[	workspace:SetAttribute("Highway_WaystationPadPos", nil)
	local posts = workspace:FindFirstChild("AllyPosts") -- the people of the rest stop stay behind
	for _, pt in ipairs(posts and posts:GetChildren() or {}) do
		if pt:GetAttribute("HighwayWaystationPost") == true then pt:Destroy() end
	end
end)]], log)
		return src, log
	end,
	AllyService = function(src)
		local log = {}
		src = rep(src, "	while m.Parent and post.Parent do\n		local now = os.clock()", "	while m.Parent and post.Parent and root.Parent do\n		local now = os.clock()", log)
		src = rep(src, '			if not ok then warn("[AllyService] dynamic post " .. post.Name .. ": " .. tostring(err)) end', [[			if not ok and post.Parent then warn("[AllyService] dynamic post " .. post.Name .. ": " .. tostring(err)) end
			for m, e in pairs(cast) do -- fell out of the world, or the post is gone: don't leave an empty body behind
				if e.post == post and not (e.root and e.root.Parent) then
					cast[m] = nil
					m:Destroy()
				end
			end]], log)
		src = rep(src, "			if hit.Instance.Transparency < 0.9 then return hit.Position end\n			table.insert(ex, hit.Instance)",
			"			if hit.Instance.Transparency < 0.9 then return hit.Position end\n			-- floors and stairs of the highway buildings are invisible boxes under the meshes\n			local hm = hit.Instance.Name == \"Collider\" and hit.Instance.Parent\n			if hm and hm:GetAttribute(\"HighwayKit\") and hit.Normal.Y > 0.7 and hit.Position.Y < pos.Y + 2.5 then return hit.Position end\n			table.insert(ex, hit.Instance)", log)
		return src, log
	end,
	HighwayDirector = function(src)
		local log = {}
		-- a spawn point indoors: stay in the room
		src = rep(src, "				local jitter = Vector3.new(rng:NextNumber(-7, 7), 0, rng:NextNumber(-7, 7))", "				local j = anchor:GetAttribute(\"Indoors\") and 2.5 or 7\n				local jitter = Vector3.new(rng:NextNumber(-j, j), 0, rng:NextNumber(-j, j))", log)
		src = rep(src, "					local jitter = Vector3.new(rng:NextNumber(-6, 6), 0, rng:NextNumber(-6, 6))", "					local j = d:GetAttribute(\"Indoors\") and 2.5 or 6\n					local jitter = Vector3.new(rng:NextNumber(-j, j), 0, rng:NextNumber(-j, j))", log)
		return src, log
	end,
}
