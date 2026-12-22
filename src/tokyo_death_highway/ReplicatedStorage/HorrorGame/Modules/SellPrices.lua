-- SellPrices (Nov 17 2026): what the Sanctuary's machines pay for items, in yen per unit.
-- Shared by WalletShop (the SELL tab) and WardSecretsService (SellRequest), so the price
-- a player sees is the price the server pays.
--   * anything the shop sells: RATE of its per-unit shop price (so buying to resell always loses)
--   * a few things the shop doesn't sell: EXTRA
--   * key items and anything in NEVER: not for sale
local Modules = script.Parent
local WardInfo = require(Modules:WaitForChild("WardInfo"))
local ItemRegistry = require(Modules:WaitForChild("ItemRegistry"))

local S = {}

S.RATE = 0.4
S.EXTRA = {
	Handgun = 160, -- the starter Marakov
	KegareSalve = 150,
	Kegare = 12,
	TaintedSpecimen = 90, -- or purify it at the shrine instead
}
S.NEVER = { ArmoryKey = true, PoliceKey = true }

local shopUnit = {}
for _, e in ipairs(WardInfo.Shop.items) do
	local unit = e.price / math.max(1, e.qty)
	if not shopUnit[e.id] or unit < shopUnit[e.id] then shopUnit[e.id] = unit end
end

-- yen per unit, or nil if the machine won't take it
function S.unit(id)
	if type(id) ~= "string" or S.NEVER[id] then return nil end
	local reg = ItemRegistry.get(id)
	if not reg or reg.keyItem then return nil end
	if S.EXTRA[id] then return S.EXTRA[id] end
	local u = shopUnit[id]
	if not u then return nil end
	return math.max(1, math.floor(u * S.RATE))
end

return S
