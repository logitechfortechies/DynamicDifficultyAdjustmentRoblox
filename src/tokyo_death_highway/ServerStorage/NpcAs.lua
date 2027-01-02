--!nocheck
-- NpcAs (ServerStorage, Jan 1 2027): a soldier stands in where the tools of the classes, the guns of the vehicles and the blasts ask for a player.
--   local who = As.new({ name, side, army, model })      who:GetAttribute("WarSide"), who.Character, who.UserId = 0 ...
--   who:credit(model)    the kill is his (WarService reads LastHitName / LastHitSide / LastHitWhen)
local As = {}
As.__index = As
function As.new(o)
	return setmetatable({ npc = true, UserId = 0, Name = o.name or "Soldier", DisplayName = o.name or "Soldier", Character = o.model, Parent = true,
		at = { WarSide = o.side, WarArmy = o.army, WarClass = o.class, RoleClass = o.class, InGame = true } }, As)
end
function As:GetAttribute(k) return self.at[k] end
function As:SetAttribute(k, v) self.at[k] = v end
function As:IsA(c) return c == "Player" end
function As:credit(m)
	if not self.at.WarSide then return end
	m:SetAttribute("LastHitName", self.DisplayName)
	m:SetAttribute("LastHitSide", self.at.WarSide)
	m:SetAttribute("LastHitWhen", os.clock())
end
return As
