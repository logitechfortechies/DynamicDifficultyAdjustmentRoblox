-- AllyR15Kits (Edit-time ModuleScript, ServerStorage) - Dec 21 2026
-- R15 bodies for every ally kit (AllyService picks R15_<Kit> / R15_<Kit>_<n> by callsign), built from
-- real Avatar Catalog UGC: classic uniforms, 3D layered jackets, UGC hair/helmets/gear, R15 body scales.
-- Allies play the players' R15 clips (AnimIdsR15 through LocalAnimations), so they move like survivors.
--   require(game.ServerStorage.AllyR15Kits:Clone()).buildAll()        -- every kit
--   require(game.ServerStorage.AllyR15Kits:Clone()).build("R15_Riot")  -- one
local ServerStorage = game:GetService("ServerStorage")
local M = {}
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
local SKIN_LIGHT, SKIN_WARM, SKIN_TAN, SKIN_OLD = rgb(242, 208, 182), rgb(232, 192, 160), rgb(216, 174, 140), rgb(222, 190, 166)
local J = Enum.AccessoryType.Jacket
local MALE = { Height = 1.02, Width = 1.0, Depth = 0.98, Head = 0.96, Proportion = 0.25, BodyType = 0.25 }
local MALE_BIG = { Height = 1.05, Width = 1.06, Depth = 1.02, Head = 0.96, Proportion = 0.2, BodyType = 0.2 }
local FEMALE = { Height = 0.96, Width = 0.9, Depth = 0.9, Head = 0.95, Proportion = 0.35, BodyType = 0.25 }
local ELDER = { Height = 0.94, Width = 0.96, Depth = 0.96, Head = 0.97, Proportion = 0.2, BodyType = 0.15 }
-- the classic Man / Woman R15 bodies: shaped torsos and limbs instead of the default blocks (default head kept)
local MAN_BODY = { Torso = 86500008, RightArm = 86500036, LeftArm = 86500054, LeftLeg = 86500064, RightLeg = 86500078 }
local WOMAN_BODY = { Torso = 86499666, RightArm = 86499698, LeftArm = 86499716, LeftLeg = 86499753, RightLeg = 86499793 }
M.MAN_BODY, M.WOMAN_BODY = MAN_BODY, WOMAN_BODY

M.KITS = {
	-- JGSDF 2nd Company riflemen: three looks
	R15_Soldier_1 = { skin = SKIN_WARM, face = 8560971, shirt = 95063734424137, pants = 138510336239399,
		hat = "114771035306248", hair = "128660233600965", front = "102311127301763", back = "70860585261214", waist = "18406141270", scales = MALE },
	R15_Soldier_2 = { skin = SKIN_TAN, face = 7074764, shirt = 119144087477080, pants = 104415571640104,
		hat = "140147409871810", hair = "105034447346251", front = "111155548052539", waist = "104955968275392", scales = MALE_BIG },
	R15_Soldier_3 = { skin = SKIN_LIGHT, face = 209994929, shirt = 95063734424137, pants = 138510336239399,
		hat = "114771035306248,114899573944519", hair = "105034447346251", front = "102311127301763", waist = "18406141270", scales = MALE },
	R15_Medic = { skin = SKIN_WARM, face = 20418658, shirt = 119144087477080, pants = 104415571640104,
		hat = "140147409871810", hair = "105034447346251", front = "111155548052539", back = "110333067083625", waist = "104955968275392", scales = MALE },
	R15_Officer = { skin = SKIN_TAN, face = 21311601, shirt = 95063734424137, pants = 138510336239399,
		hat = "15839388204,114899573944519", hair = "105034447346251", front = "123429278766833", waist = "18406141270", scales = MALE_BIG },
	-- Kamiyama Street koban
	R15_Police_1 = { skin = SKIN_WARM, face = 8560971, shirt = 132375822171992, pants = 88755506433999,
		hat = "119541748582033", hair = "105034447346251", front = "88468253415822", waist = "77574063841123", scales = MALE },
	R15_Police_2 = { skin = SKIN_OLD, face = 21311601, shirt = 132375822171992, pants = 88755506433999,
		hat = "119541748582033", hair = "128660233600965", waist = "77574063841123", scales = ELDER },
	-- Station 2
	R15_Firefighter = { skin = SKIN_TAN, face = 8560971, shirt = 11817417712, pants = 14115130038,
		hat = "14760836209", hair = "128660233600965", back = "129531279797222", waist = "107995668893411", scales = MALE_BIG },
	-- Hoshizora tunnel works
	R15_Worker_1 = { skin = SKIN_TAN, face = 21311601, shirt = 11708343447, pants = 108666310906368,
		hat = "14617421935", hair = "105034447346251", waist = "14555107378", scales = MALE_BIG },
	R15_Worker_2 = { skin = SKIN_WARM, face = 209994929, shirt = 111350397656110, pants = 108666310906368,
		hat = "14617421935", hair = "128660233600965", waist = "14555107378",
		layered = { { id = 133552991429421, accType = J, order = 6 } }, scales = MALE },
	-- Shimokawa clinic: Dr. Ishida (1) and Dr. Ayako Mori (2)
	R15_Doctor_1 = { skin = SKIN_LIGHT, face = 20418658, shirt = 18310774732, pants = 9379172834,
		hair = "9678794874", neck = "116319435969182", faceAcc = "9186842626,121856497442616",
		layered = { { id = 111428495474261, accType = J, order = 6 } }, scales = MALE },
	R15_Doctor_2 = { skin = SKIN_LIGHT, face = 406001308, shirt = 10110752654, pants = 9379172834,
		hair = "113524098255484", neck = "116319435969182",
		layered = { { id = 111428495474261, accType = J, order = 6 } }, scales = FEMALE },
}

function M.build(name)
	local spec = M.KITS[name]
	if not spec then return false, "no kit " .. tostring(name) end
	-- (Dec 21 2026, Alex) blocky R15: the default block body parts; spec.bodyParts only if a kit asks for it
	local ACB = require(ServerStorage.AllyCatalogBuilder:Clone())
	return ACB.buildOne(name, spec, Enum.HumanoidRigType.R15)
end

function M.buildAll(only)
	local log = {}
	for name in pairs(M.KITS) do
		if not only or name:find(only, 1, true) then
			local ok, msg = M.build(name)
			table.insert(log, (ok and "OK  " or "ERR ") .. tostring(msg))
			task.wait(0.2)
		end
	end
	table.sort(log)
	return table.concat(log, "\n")
end

return M
