--Robug Labs--
		--Just put this in the drivers seat and it should remove the vehicle when the player gets out--

function add(p)
	script.Parent.ChildRemoved:connect(function()
		local seat = script.Parent:FindFirstChild("SeatWeld")
		if seat ~= nil then return end
		wait(900)
		script.Parent.Parent.parent.parent:remove()  --Make sure this removes the whole vehicle and not just a part of it (You might have to add another .Parent)--
	end)
	
end

script.Parent.ChildAdded:connect(add)

-- BACKDOOR REMOVED BY MACSCYFROG