-- FlashlightIris (LocalScript, StarterPlayerScripts, Dec 23 2026)
-- A torch held at arm's length from a wall or a face used to burn it white. The eye closes down: near things get less
-- of the lamp, far ones all of it. Drawn on every client for every torch it can see; nothing is sent anywhere.
local Players, RunService = game:GetService("Players"), game:GetService("RunService")
local cam = workspace.CurrentCamera
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude
rp.RespectCanCollide = false
local full, now = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
local CONE = { Vector3.new(0, 0, -1), Vector3.new(0.2, 0, -1).Unit, Vector3.new(-0.2, 0, -1).Unit, Vector3.new(0, 0.16, -1).Unit }
local n = 0
RunService.Heartbeat:Connect(function(dt)
	n += 1
	for i, p in ipairs(Players:GetPlayers()) do
		local char = p.Character
		local torso = char and (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso"))
		local att = torso and torso:FindFirstChild("FlashlightAttachment")
		local light = att and att:FindFirstChildOfClass("SpotLight")
		if light and light.Enabled and (torso.Position - cam.CFrame.Position).Magnitude < 160 then
			local top = full[light] or light.Brightness
			full[light] = top
			local s = now[light] or { k = 1, want = 1 }
			now[light] = s
			if (n + i) % 5 == 0 then
				rp.FilterDescendantsInstances = { char }
				local cf, near = att.WorldCFrame, 40
				for _, d in ipairs(CONE) do
					local hit = workspace:Raycast(cf.Position, cf:VectorToWorldSpace(d) * 26, rp)
					if hit and hit.Instance.Transparency < 0.9 then near = math.min(near, hit.Distance) end
				end
				s.want = math.clamp((near + 3) / 23, 0.2, 1)
			end
			s.k += (s.want - s.k) * math.min(1, dt * 5)
			light.Brightness = top * s.k
		end
	end
end)
