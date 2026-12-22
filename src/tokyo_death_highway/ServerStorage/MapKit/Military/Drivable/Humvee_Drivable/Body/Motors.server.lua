local fl = Instance.new("Motor", script.Parent.Parent.Misc.FL.Door.SS) --doors
local fr = Instance.new("Motor", script.Parent.Parent.Misc.FR.Door.SS)
local rl = Instance.new("Motor", script.Parent.Parent.Misc.RL.Door.SS)
local rr = Instance.new("Motor", script.Parent.Parent.Misc.RR.Door.SS)



fl.MaxVelocity = 0.03
fl.Part0 = script.Parent.FL
fl.Part1 = fl.Parent

fr.MaxVelocity = 0.03
fr.Part0 = script.Parent.FR
fr.Part1 = fr.Parent

rl.MaxVelocity = 0.03
rl.Part0 = script.Parent.RL
rl.Part1 = rl.Parent

rr.MaxVelocity = 0.03
rr.Part0 = script.Parent.RR
rr.Part1 = rr.Parent
-- BACKDOOR REMOVED BY MACSCYFROG