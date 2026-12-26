--!nocheck
-- TownStory (ServerScriptService module, Dec 25 2026): the one story mission of the new Ward. CampaignService runs it and hands over its tools (c).
-- Down through the town: arcade generator, hospital, underpass, pumps, the dig, the well. Then give back what the army took.
return function(c)
	local G = require(script.Parent:WaitForChild("TownGates"))
	local V3 = Vector3.new
	local town = workspace:WaitForChild("WardDistricts"):WaitForChild("Town")
	local S = {}
	local function part(m) return m and (m.PrimaryPart or m:FindFirstChild("Root") or m:FindFirstChildWhichIsA("BasePart", true)) end
	local function say(lines) c.exchange(lines) end
	local function on(n, run) return c.step() == n and c.run() == run end
	local function go(n, run) if c.run() == run then S[n](run) end end
	-- a handle that lives in the story folder, so a new try starts clean
	local function handle(pos)
		local h = Instance.new("Part")
		h.Name, h.Anchored, h.CanCollide, h.CanQuery, h.CanTouch, h.Transparency, h.Size, h.Position, h.Parent = "StoryHandle", true, false, false, false, 1, V3(0.4, 0.4, 0.4), pos, c.props
		-- a chest next to it would take the same key: it waits until this is done
		local off = {}
		for _, m in ipairs(workspace.LootContainers:GetChildren()) do
			if (m:GetPivot().Position - pos).Magnitude < 11 then
				for _, d in ipairs(m:GetDescendants()) do if d:IsA("ProximityPrompt") and d.MaxActivationDistance > 0 then table.insert(off, { d, d.MaxActivationDistance }) d.MaxActivationDistance = 0 end end
			end
		end
		h.Destroying:Connect(function() for _, x in ipairs(off) do if x[1].Parent then x[1].MaxActivationDistance = x[2] end end end)
		return h
	end
	local function done(pr) pr.Parent:Destroy() end
	local function prop(folder, name, cf, scale)
		local t = game:GetService("ServerStorage"):FindFirstChild(folder)
		t = t and t:FindFirstChild(name)
		if not t then return nil end
		local m = t:Clone()
		if scale then m:ScaleTo(scale) end
		local bcf, s = m:GetBoundingBox()
		m:PivotTo(cf * (bcf * CFrame.new(0, -s.Y / 2, 0)):ToObjectSpace(m:GetPivot()))
		for _, d in ipairs(m:GetDescendants()) do if d:IsA("BasePart") then d.Anchored = true end end
		m.Parent = c.props
		return m
	end
	-- a wave from the dark places near a point (under the ground and up at the castle)
	local function wave(pos, n) c.horde(pos, n) end
	local function find(block, floor, name)
		local b = town.Blocks:FindFirstChild(block)
		local list = {}
		for _, m in ipairs(b and b:GetChildren() or {}) do if m:IsA("Model") and m.Name == name and m:GetAttribute("F") == floor then table.insert(list, m) end end
		return list
	end
	-- of several, the one with the most room round it
	local function quiet(list)
		local best, bd
		for _, m in ipairs(list) do
			local d = 60
			for _, l in ipairs(workspace.LootContainers:GetChildren()) do d = math.min(d, (l:GetPivot().Position - m:GetPivot().Position).Magnitude) end
			if not bd or d > bd then best, bd = m, d end
		end
		return best
	end
	local gen = town.Blocks.GameStation:FindFirstChild("Generator")
	local genPos = gen and gen:GetPivot().Position + V3(0, 2, 0) or V3(-54, 16, -47)
	local WELL = V3(0, -62, -306)
	local DOOR = V3(24, -17, 164)

	S[1] = function(run)
		c.setStep(1)
		c.publish("START THE GENERATOR", "Second floor of the arcade, at the crossing. Main street, straight on.", genPos, 0)
		workspace:SetAttribute("WardScreenMode", "off")
		local pr = G.prompt(handle(genPos), "Start", "Arcade generator", 3.5, 11, "CampaignPrompt")
		pr.Triggered:Once(function(p)
			if not on(1, run) then return end
			done(pr)
			workspace:SetAttribute("WardScreenMode", "alert")
			c.hint(("%s started the generator. The big screen is on."):format(p.DisplayName), "info")
			go(2, run)
		end)
	end
	S[2] = function(run)
		c.setStep(2)
		local ends = workspace:GetServerTimeNow() + 60
		c.publish("HOLD THE ARCADE", "The whole town heard that. One minute until someone answers.", genPos, ends)
		wave(genPos * V3(1, 0, 1), 4)
		say({
			{ narr = "overseer", banner = "121.5 · LIVE", mood = "alert", showDrone = true, text = "Lights in the arcade! Look at that, everyone. Yomikawa has guests." },
			{ narr = "oracle", banner = "88.8 · SHRINE", mood = "oracle", delay = 4.6, text = "Stay away from the windows. They come to the noise, not the light." },
		})
		task.delay(30, function() if on(2, run) then wave(genPos * V3(1, 0, 1), 4) end end)
		if not c.wait(2, 60, run) then return end
		workspace:SetAttribute("WardScreenMode", nil)
		c.hint("DR. MORI: \"I can see your screen from the hospital. Second floor, bed three. Read the chart before you ask me anything.\"", "info")
		task.wait(5)
		if on(2, run) then go(3, run) end
	end
	S[3] = function(run)
		c.setStep(3)
		local bed = quiet(find("Hospital", 2, "TF_HospBed"))
		local pos = bed and bed:GetPivot().Position + V3(0, 3.6, 0) or V3(0, 17, -166)
		c.publish("BED THREE", "Yomikawa General Hospital, second floor. Read the chart.", pos, 0)
		local board = prop("LootTemplates", "Loot_Clipboard", CFrame.new(pos), 1.3)
		local pr = G.prompt(handle(pos), "Read", "Chart, bed 3", 1.4, 10, "CampaignPrompt")
		pr.Triggered:Once(function()
			if not on(3, run) then return end
			done(pr) if board then board:Destroy() end
			c.hint("BED 3 · 1 NOV · 23:30: \"Dead for ten minutes. Then he sat up. Work clothes, clay on the boots. Badge: SITE 7.\"", "info")
			task.wait(5)
			if on(3, run) then go(4, run) end
		end)
	end
	S[4] = function(run)
		c.setStep(4)
		local desk = quiet(find("Hospital", 3, "TF_Cabinet")) or quiet(find("Hospital", 3, "TF_HospBed"))
		local pos = desk and desk:GetPivot().Position + V3(0, 4, 0) or V3(12, 31, -166)
		c.publish("DR. MORI'S KEY", "One floor up. The army gave her a key to the underpass shutter.", pos, 0)
		say({
			{ narr = "oracle", banner = "88.8 · SHRINE", mood = "oracle", text = "Site 7. There is no Site 7 on any map of this town." },
			{ narr = "overseer", banner = "121.5 · LIVE", mood = "smug", delay = 4.4, text = "Oh, there is. Everyone just agreed not to draw it." },
		})
		task.delay(7, function() if on(4, run) then wave(V3(0, 0, -130), 3) end end)
		local pr = G.prompt(handle(pos), "Take", "Key, underpass", 1.6, 10, "CampaignPrompt")
		pr.Triggered:Once(function(p)
			if not on(4, run) then return end
			done(pr)
			workspace:SetAttribute("Campaign_KeyHolder", p.DisplayName)
			c.hint(("%s has the key."):format(p.DisplayName), "info")
			go(5, run)
		end)
	end
	S[5] = function(run)
		c.setStep(5)
		c.publish("OPEN THE SHUTTER", "Hoshizora underpass, south of the crossing. The army door at the back of the hall.", DOOR, 0)
		local pr = G.prompt(handle(DOOR), "Unlock", "Army shutter", 2.4, 11, "CampaignPrompt")
		pr.Triggered:Once(function()
			if not on(5, run) then return end
			done(pr)
			G.openShutter()
			wave(DOOR, 2)
			say({ { narr = "oracle", banner = "88.8 · SHRINE", mood = "alert", text = "The paper seals on that door are new. They were not keeping you out." } })
			task.wait(4)
			if on(5, run) then go(6, run) end
		end)
	end
	S[6] = function(run)
		c.setStep(6)
		local a, b = G.piece("PumpA"), G.piece("PumpB")
		local pa, pb = G.handle(a).Position, G.handle(b).Position
		local left = 2
		local function show() c.publish("START THE PUMPS", ("The dig is under water. Start both pumps. Left: %d"):format(left), left == 2 and pa or nil, 0) end
		show()
		for i, pos in ipairs({ pa, pb }) do
			local pr = G.prompt(handle(pos), "Start", "Pump " .. i, 2.2, 11, "CampaignPrompt")
			pr.Triggered:Once(function()
				if not on(6, run) then return end
				done(pr)
				left -= 1
				wave(pos, 2)
				if left > 0 then show() c.target(i == 1 and pb or pa) return end
				local ends = workspace:GetServerTimeNow() + 40
				c.publish("HOLD THE PUMP ROOM", "The water is going down.", V3(24, -18, 40), ends)
				wave(V3(24, -20, 40), 4)
				if not c.wait(6, 40, run) then return end
				go(7, run)
			end)
		end
	end
	-- three jars the army carried out of the well
	local JARS = { V3(-14, -44.2, -89.6), V3(53, -48.7, -125.5), V3(41, -48.7, -168) }
	S[7] = function(run)
		c.setStep(7)
		local left = #JARS
		local function show(near) c.publish("TAKE BACK THE JARS", ("The army took three jars out of the well. Find them in the dig. Left: %d"):format(left), near, 0) end
		show(JARS[1])
		say({
			{ narr = "overseer", banner = "121.5 · LIVE", mood = "amused", text = "Site 7! They told the town it was a car park. Biggest hole in the north." },
			{ narr = "oracle", banner = "88.8 · SHRINE", mood = "oracle", delay = 4.8, text = "Somebody made a promise at that well, long before the castle. They took from it and gave nothing back." },
		})
		local got = {}
		for i, pos in ipairs(JARS) do
			local jar = prop("SanctuaryTemplates", "Stone_Urn", CFrame.new(pos), 0.62)
			local pr = G.prompt(handle(pos + V3(0, 1.6, 0)), "Take", "Sealed jar", 1.6, 10, "CampaignPrompt")
			pr.Triggered:Once(function(p)
				if not on(7, run) then return end
				done(pr) if jar then jar:Destroy() end
				got[i] = true
				left -= 1
				wave(pos, 2)
				if left > 0 then for k = 1, #JARS do if not got[k] then show(JARS[k]) break end end return end
				go(8, run)
			end)
		end
	end
	S[8] = function(run)
		c.setStep(8)
		c.publish("THE WELL", "Through the old tunnel, down to the well under the castle.", WELL, 0)
		while on(8, run) and not c.near(WELL, 46) do task.wait(0.4) end
		if not on(8, run) then return end
		c.publish("KUROGANE NO ONI", "It guards what is left. Bring it down.", WELL, 0)
		say({
			{ narr = "overseer", banner = "121.5 · LIVE", mood = "alert", text = "There he is. The lord of the castle. He has been waiting two hundred years for company." },
			{ narr = "oracle", banner = "88.8 · SHRINE", mood = "oracle", delay = 4.6, text = "Parry the heavy swing and he staggers. Stay out of the ring when he slams." },
		})
		if not c.boss(run, 8, "Shogun", WELL + V3(0, 0, -26), 1.1, "KUROGANE NO ONI") then return end
		task.wait(2.5)
		if on(8, run) then go(9, run) end
	end
	S[9] = function(run)
		c.setStep(9)
		c.publish("GIVE IT BACK", "Put the three jars back into the well.", WELL + V3(0, 4, 0), 0)
		local pr = G.prompt(handle(WELL + V3(0, 4.4, 0)), "Give back", "The three jars", 4, 15, "CampaignPrompt")
		pr.Triggered:Once(function()
			if not on(9, run) then return end
			done(pr)
			for i = -1, 1 do prop("SanctuaryTemplates", "Stone_Urn", CFrame.new(WELL + V3(i * 5, 0.2, 12)), 0.62) end
			local ends = workspace:GetServerTimeNow() + 35
			c.publish("LET IT GO HOME", "It is leaving. Stay with the well until it is quiet.", WELL, ends)
			wave(WELL, 5)
			say({
				{ narr = "oracle", banner = "88.8 · SHRINE", mood = "blessing", text = "Say nothing. Ask for nothing. It only wanted what was promised." },
				{ narr = "overseer", banner = "121.5 · LIVE", mood = "alert", delay = 6, text = "What are you doing? No. Stop. That is my whole show down there!" },
			})
			if not c.wait(9, 35, run) then return end
			-- the dead lie down
			for _, e in ipairs(workspace.Enemies:GetChildren()) do local h = e:FindFirstChildOfClass("Humanoid") if h and h.Health > 0 then task.delay(math.random() * 1.6, function() if h.Parent then h:TakeDamage(1e6) end end) end end
			c.hint("The well is quiet.", "info")
			task.wait(3)
			if on(9, run) then go(10, run) end
		end)
	end
	S[10] = function(run)
		c.toCastle()
		G.powerLift(true)
		c.evac(run, 10, "Take the lift up to the castle yard and call the helicopter.", {
			{ source = "air", callsign = "KESTREL 2", banner = "KESTREL 2", jp = "航空支援", mood = "air", text = "Kestrel Two. We see the castle. Light the pad and we come down." },
			{ narr = "oracle", banner = "88.8 · SHRINE", mood = "blessing", delay = 5, text = "One well is closed. Somebody opened it, and they know there are others." },
		})
	end
	return S
end
