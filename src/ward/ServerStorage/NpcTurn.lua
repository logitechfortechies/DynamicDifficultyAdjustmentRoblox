-- NpcTurn (ServerStorage, Jan 1 2027): how a soldier or an ally turns on the spot. Before, the scripts wrote root.CFrame ten times a second: every write
-- stops the Humanoid for a moment, so people shivered, slid and turned in little jumps. Now a constraint turns them and the physics stay whole.
--   Turn.to(root, where, share)   look at a point; share = how much of the turn is done in a tenth of a second (1 = at once)
--   Turn.look(root, dir, share)   the same with a direction
--   Turn.free(root)               let go: he looks where he walks again
local RunService = game:GetService("RunService")
local T = {}
local all = setmetatable({}, { __mode = "k" }) -- root -> { align, when }
local function flat(v) return Vector3.new(v.X, 0, v.Z) end

function T.look(root, dir, share)
	dir = flat(dir)
	if dir.Magnitude < 0.01 or not root.Parent then return end
	if root.Anchored then
		root.CFrame = root.CFrame:Lerp(CFrame.lookAt(root.Position, root.Position + dir), share or 0.35)
		return
	end
	local e = all[root]
	if not e or not e[1].Parent then
		local at = Instance.new("Attachment")
		at.Name, at.Parent = "TurnAtt", root
		local a = Instance.new("AlignOrientation")
		a.Name, a.Mode, a.Attachment0 = "NpcTurn", Enum.OrientationAlignmentMode.OneAttachment, at
		a.MaxTorque, a.Parent = 200000, root
		e = { a, 0 }
		all[root] = e
	end
	e[1].Responsiveness = math.clamp(-math.log(1 - math.min(share or 0.35, 0.98)) * 10, 1.2, 40)
	e[1].CFrame = CFrame.lookAt(Vector3.zero, dir)
	e[1].Enabled = true
	e[2] = os.clock()
end
function T.to(root, where, share)
	local to = flat(where - root.Position)
	if to.Magnitude >= 0.5 then T.look(root, to, share) end
end
function T.free(root)
	local e = all[root]
	if e then e[1].Enabled = false end
end
-- nobody asked for it any more (sitting, down, gone to do something else): let go by itself
task.spawn(function()
	while true do
		task.wait(0.2)
		local now = os.clock()
		for root, e in pairs(all) do
			if not root.Parent then all[root] = nil
			elseif e[1].Enabled and now - e[2] > 0.6 then e[1].Enabled = false end
		end
	end
end)
return T
