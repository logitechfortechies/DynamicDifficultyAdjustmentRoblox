-- TradeService (ServerScriptService, Sanctuary Lobby)
-- Server-authoritative, anti-scam, anti-dupe Player-to-Player trading for:
--   WeaponSkins, SpellSkins, Tradable Gacha SpellScrolls, and Yen.
-- Uses 2-step Lock -> 4s Anti-Scam Countdown -> Dual Confirm -> Atomic Commit.

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage     = game:GetService("ServerStorage")

local HG             = ReplicatedStorage:WaitForChild("HorrorGame")
local Modules        = HG:WaitForChild("Modules")
local Remotes        = HG:WaitForChild("Remotes")
local PlaceConfig    = require(Modules:WaitForChild("PlaceConfig"))
if not PlaceConfig.isLobby() then return end

local CosmeticCatalog = require(Modules:WaitForChild("CosmeticCatalog"))
local WardInfo        = require(Modules:WaitForChild("WardInfo"))

local tradeRemote = Remotes:FindFirstChild("TradeRemote")
if not tradeRemote then
	tradeRemote = Instance.new("RemoteFunction")
	tradeRemote.Name = "TradeRemote"
	tradeRemote.Parent = Remotes
end
local tradeEvent = Remotes:FindFirstChild("TradeEvent")
if not tradeEvent then
	tradeEvent = Instance.new("RemoteEvent")
	tradeEvent.Name = "TradeEvent"
	tradeEvent.Parent = Remotes
end
local worldFxEvent = Remotes:FindFirstChild("SanctuaryWorldFx")
if not worldFxEvent then
	worldFxEvent = Instance.new("RemoteEvent")
	worldFxEvent.Name = "SanctuaryWorldFx"
	worldFxEvent.Parent = Remotes
end

local MAX_SLOTS      = 6
local COUNTDOWN_SECS = 4.0
local INVITE_TTL     = 45

-- (Dec 23 2026) ArmsTrade: admin weapons change hands here. Category "Weapons", kept in the stash or the bag, not in the
-- cosmetics profile. Taken from the giver first and only then given, all in one go.
local ItemRegistry    = require(Modules:WaitForChild("ItemRegistry"))
local ServerInventory = require(Modules:WaitForChild("ServerInventory"))
local ArmsTrade = {}
function ArmsTrade.ok(id)
	local reg = type(id) == "string" and ItemRegistry.get(id)
	return type(reg) == "table" and reg.admin == true and reg.exclusive ~= true and (reg.isWeapon == true or reg.isMelee == true)
end
local function hook(name)
	local h = ServerStorage:FindFirstChild("GameHooks")
	return h and h:FindFirstChild(name)
end
function ArmsTrade.count(player, id)
	local h = hook("StashCount")
	return (h and h:Invoke(player, id) or 0) + (ServerInventory.GetTotalQuantity(player, id) or 0)
end
function ArmsTrade.counts(player)
	local out = {}
	for id, reg in pairs(ItemRegistry) do
		if type(reg) == "table" and reg.admin == true and ArmsTrade.ok(id) then
			local n = ArmsTrade.count(player, id)
			if n > 0 then out[id] = n end
		end
	end
	return out
end
function ArmsTrade.split(items)
	local arms, rest = {}, {}
	for _, it in ipairs(items) do table.insert(it.category == "Weapons" and arms or rest, it) end
	return arms, rest
end
function ArmsTrade.has(player, arms)
	for _, it in ipairs(arms) do
		if not ArmsTrade.ok(it.id) or ArmsTrade.count(player, it.id) < it.qty then return false end
	end
	return true
end
function ArmsTrade.move(from, to, arms)
	local take, give, changed = hook("StashTake"), hook("StashGive"), hook("InventoryChanged")
	if not take or not give then return end
	for _, it in ipairs(arms) do
		for _ = 1, it.qty do
			local got = take:Invoke(from, it.id, 1) == true
			if not got and (ServerInventory.GetTotalQuantity(from, it.id) or 0) > 0 then
				ServerInventory.RemoveById(from, it.id, 1)
				if changed then changed:Fire(from) end
				got = true
			end
			if got and give:Invoke(to, it.id, 1) ~= true then give:Invoke(from, it.id, 1) end
		end
	end
end
local function snapshotOf(player, snap)
	snap = snap or (_G.TLN_GetCosmeticSnapshot and _G.TLN_GetCosmeticSnapshot(player)) or nil
	if type(snap) ~= "table" then return snap end
	snap = table.clone(snap)
	snap.counts = type(snap.counts) == "table" and table.clone(snap.counts) or {}
	snap.counts.Weapons = ArmsTrade.counts(player)
	return snap
end

local sessions = {} -- player -> session
local invites  = {} -- targetPlayer -> { [fromPlayer] = expiresAt }
local cooldown = {} -- player -> lastActionClock

local function now() return workspace:GetServerTimeNow() end

local function addYen(player, amount)
	if amount == 0 then return true end
	local hooks = ServerStorage:FindFirstChild("GameHooks")
	local hook = hooks and hooks:FindFirstChild("AddYen")
	if not hook then return false end
	hook:Fire(player, amount)
	return true
end

local function isEligible(p)
	if not p or not p.Parent then return false end
	if p:GetAttribute("Mode") ~= "Lobby" then return false end
	if p:GetAttribute("Boarded") == true then return false end
	return true
end

local function cloneItems(items)
	local out = {}
	for _, it in ipairs(items or {}) do
		table.insert(out, { category = it.category, id = it.id, qty = it.qty })
	end
	return out
end

local function getPendingInvitesList(target)
	local out = {}
	local map = invites[target]
	if not map then return out end
	local t = os.clock()
	for fromP, exp in pairs(map) do
		if not fromP.Parent or t >= exp then
			map[fromP] = nil
		else
			table.insert(out, {
				fromId = fromP.UserId,
				fromName = fromP.Name,
				fromDisplay = fromP.DisplayName or fromP.Name,
			})
		end
	end
	return out
end

local function getOnlinePlayersList(forPlayer)
	local out = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= forPlayer and isEligible(p) then
			table.insert(out, {
				userId = p.UserId,
				name = p.Name,
				displayName = p.DisplayName or p.Name,
				inTrade = sessions[p] ~= nil,
			})
		end
	end
	table.sort(out, function(a, b) return a.displayName < b.displayName end)
	return out
end

local function serializeSessionFor(sess, viewer)
	if not sess then return nil end
	local isA = (sess.pA == viewer)
	local me = isA and sess.a or sess.b
	local them = isA and sess.b or sess.a
	local partner = isA and sess.pB or sess.pA
	return {
		id = sess.id,
		status = sess.status,
		countdownEnd = sess.countdownEnd,
		serverNow = now(),
		partner = {
			userId = partner.UserId,
			name = partner.Name,
			displayName = partner.DisplayName or partner.Name,
		},
		myOffer = {
			items = cloneItems(me.items),
			yen = me.yen,
			locked = me.locked,
			confirmed = me.confirmed,
		},
		theirOffer = {
			items = cloneItems(them.items),
			yen = them.yen,
			locked = them.locked,
			confirmed = them.confirmed,
		},
	}
end

local function pushSession(sess)
	if not sess then return end
	if sess.pA.Parent then
		tradeEvent:FireClient(sess.pA, "update", serializeSessionFor(sess, sess.pA))
	end
	if sess.pB.Parent then
		tradeEvent:FireClient(sess.pB, "update", serializeSessionFor(sess, sess.pB))
	end
end

local function resetLocks(sess)
	sess.a.locked = false
	sess.b.locked = false
	sess.a.confirmed = false
	sess.b.confirmed = false
	sess.status = "negotiating"
	sess.countdownEnd = 0
	sess.countdownTok = (sess.countdownTok or 0) + 1
end

local function closeSession(sess, reason)
	if not sess or sess.closed then return end
	sess.closed = true
	sess.countdownTok = (sess.countdownTok or 0) + 1
	sessions[sess.pA] = nil
	sessions[sess.pB] = nil
	if sess.pA.Parent then
		tradeEvent:FireClient(sess.pA, "closed", { reason = reason or "Trade cancelled." })
	end
	if sess.pB.Parent then
		tradeEvent:FireClient(sess.pB, "closed", { reason = reason or "Trade cancelled." })
	end
end

local function ownedCountOf(player, category, id)
	if category == "Weapons" then return ArmsTrade.ok(id) and ArmsTrade.count(player, id) or 0 end
	if not _G.TLN_GetCosmeticSnapshot then return 0 end
	local snap = _G.TLN_GetCosmeticSnapshot(player)
	if not snap or not snap.counts or not snap.counts[category] then return 0 end
	return tonumber(snap.counts[category][id]) or 0
end

local function offeredCountOf(side, category, id)
	for _, it in ipairs(side.items) do
		if it.category == category and it.id == id then return it.qty end
	end
	return 0
end

local function hasAnythingOffered(side)
	return #side.items > 0 or (side.yen or 0) > 0
end

local function commitTrade(sess)
	if sess.committing or sess.closed then return false, "Trade already finishing." end
	local pA, pB = sess.pA, sess.pB
	if not isEligible(pA) or not isEligible(pB) then
		closeSession(sess, "A trader left the Sanctuary.")
		return false, "A trader left the Sanctuary."
	end
	if not hasAnythingOffered(sess.a) and not hasAnythingOffered(sess.b) then
		resetLocks(sess)
		pushSession(sess)
		return false, "Add at least one item or Yen to trade."
	end

	sess.committing = true
	local yenA = math.max(0, math.floor(tonumber(sess.a.yen) or 0))
	local yenB = math.max(0, math.floor(tonumber(sess.b.yen) or 0))
	local haveYenA = tonumber(pA:GetAttribute("Yen")) or 0
	local haveYenB = tonumber(pB:GetAttribute("Yen")) or 0
	if haveYenA < yenA then
		sess.committing = nil
		resetLocks(sess)
		pushSession(sess)
		return false, pA.DisplayName .. " does not have enough Yen."
	end
	if haveYenB < yenB then
		sess.committing = nil
		resetLocks(sess)
		pushSession(sess)
		return false, pB.DisplayName .. " does not have enough Yen."
	end

	if not _G.TLN_CommitTradeCosmetics then
		sess.committing = nil
		closeSession(sess, "Cosmetic service unavailable.")
		return false, "Cosmetic service unavailable."
	end

	local armsA, restA = ArmsTrade.split(sess.a.items)
	local armsB, restB = ArmsTrade.split(sess.b.items)
	if not ArmsTrade.has(pA, armsA) or not ArmsTrade.has(pB, armsB) then
		sess.committing = nil
		resetLocks(sess)
		pushSession(sess)
		return false, "One of the weapons is not there any more."
	end
	local okC, snapA, snapB = _G.TLN_CommitTradeCosmetics(pA, pB, restA, restB)
	if okC then
		ArmsTrade.move(pA, pB, armsA)
		ArmsTrade.move(pB, pA, armsB)
		snapA, snapB = snapshotOf(pA, snapA), snapshotOf(pB, snapB)
	end
	if not okC then
		sess.committing = nil
		resetLocks(sess)
		pushSession(sess)
		return false, tostring(snapA or "Trade validation failed.")
	end

	-- Atomic Yen transfer after cosmetic transfer succeeded
	local netA = yenB - yenA
	local netB = yenA - yenB
	if netA ~= 0 then addYen(pA, netA) end
	if netB ~= 0 then addYen(pB, netB) end

	local itemsForA = cloneItems(sess.b.items)
	local itemsForB = cloneItems(sess.a.items)

	sess.closed = true
	sessions[pA] = nil
	sessions[pB] = nil

	print(("[TradeService] Completed trade: %s (%d items, ¥%d) <-> %s (%d items, ¥%d)"):format(
		pA.Name, #sess.a.items, yenA, pB.Name, #sess.b.items, yenB
	))

	pcall(function()
		worldFxEvent:FireAllClients("tradeSealed", {
			userA = pA.UserId,
			userB = pB.UserId,
		})
	end)

	if pA.Parent then
		tradeEvent:FireClient(pA, "completed", {
			msg = "Trade with " .. (pB.DisplayName or pB.Name) .. " completed!",
			partnerName = pB.DisplayName or pB.Name,
			cosmetics = snapA,
			yenDelta = netA,
			receivedItems = itemsForA,
			receivedYen = yenB,
			givenYen = yenA,
		})
	end
	if pB.Parent then
		tradeEvent:FireClient(pB, "completed", {
			msg = "Trade with " .. (pA.DisplayName or pA.Name) .. " completed!",
			partnerName = pA.DisplayName or pA.Name,
			cosmetics = snapB,
			yenDelta = netB,
			receivedItems = itemsForB,
			receivedYen = yenA,
			givenYen = yenB,
		})
	end
	return true, "Trade completed!"
end

local nextSessionId = 0

tradeRemote.OnServerInvoke = function(player, action, arg1, arg2)
	local tClock = os.clock()
	if action ~= "state" and cooldown[player] and (tClock - cooldown[player]) < 0.12 then
		return { ok = false, msg = "Slow down." }
	end
	cooldown[player] = tClock

	if action == "state" then
		return {
			ok = true,
			session = serializeSessionFor(sessions[player], player),
			invites = getPendingInvitesList(player),
			players = getOnlinePlayersList(player),
			cosmetics = snapshotOf(player),
		}
	end

	if not isEligible(player) then
		return { ok = false, msg = "Trading is only available in the Sanctuary." }
	end

	if action == "request" then
		if sessions[player] then return { ok = false, msg = "You are already in a trade." } end
		local targetId = tonumber(arg1)
		local target = targetId and Players:GetPlayerByUserId(targetId) or nil
		if not target or target == player or not isEligible(target) then
			return { ok = false, msg = "Player is not available in the Sanctuary." }
		end
		if sessions[target] then
			return { ok = false, msg = (target.DisplayName or target.Name) .. " is already trading." }
		end
		invites[target] = invites[target] or {}
		invites[target][player] = os.clock() + INVITE_TTL
		tradeEvent:FireClient(target, "invite", {
			fromId = player.UserId,
			fromName = player.Name,
			fromDisplay = player.DisplayName or player.Name,
		})
		return { ok = true, msg = "Trade request sent to " .. (target.DisplayName or target.Name) .. "!" }
	end

	if action == "accept" then
		if sessions[player] then return { ok = false, msg = "Finish your current trade first." } end
		local fromId = tonumber(arg1)
		local fromP = fromId and Players:GetPlayerByUserId(fromId) or nil
		local invMap = invites[player]
		if not fromP or not invMap or not invMap[fromP] or os.clock() >= invMap[fromP] then
			if invMap and fromP then invMap[fromP] = nil end
			return { ok = false, msg = "Trade request expired." }
		end
		invMap[fromP] = nil
		if not isEligible(fromP) or sessions[fromP] then
			return { ok = false, msg = (fromP.DisplayName or fromP.Name) .. " is no longer available." }
		end
		nextSessionId += 1
		local sess = {
			id = nextSessionId,
			pA = fromP,
			pB = player,
			a = { items = {}, yen = 0, locked = false, confirmed = false },
			b = { items = {}, yen = 0, locked = false, confirmed = false },
			status = "negotiating",
			countdownEnd = 0,
			countdownTok = 0,
		}
		sessions[fromP] = sess
		sessions[player] = sess
		pushSession(sess)
		return { ok = true, session = serializeSessionFor(sess, player) }
	end

	if action == "decline" then
		local fromId = tonumber(arg1)
		local fromP = fromId and Players:GetPlayerByUserId(fromId) or nil
		if invites[player] and fromP then
			invites[player][fromP] = nil
			if fromP.Parent then
				tradeEvent:FireClient(fromP, "notice", { msg = (player.DisplayName or player.Name) .. " declined your trade request." })
			end
		end
		return { ok = true, invites = getPendingInvitesList(player) }
	end

	local sess = sessions[player]
	if not sess or sess.closed then
		return { ok = false, msg = "No active trade session." }
	end
	if sess.committing then
		return { ok = false, msg = "Trade is finalizing..." }
	end
	local side = (sess.pA == player) and sess.a or sess.b

	if action == "cancel" then
		closeSession(sess, (player.DisplayName or player.Name) .. " cancelled the trade.")
		return { ok = true }
	end

	if action == "addItem" then
		local cat = tostring(arg1 or "")
		local id = tostring(arg2 or "")
		if cat ~= "WeaponSkins" and cat ~= "SpellSkins" and cat ~= "SpellScrolls" and not (cat == "Weapons" and ArmsTrade.ok(id)) then
			return { ok = false, msg = "That item cannot be traded." }
		end
		if id == "Standard" or id == "Default" then
			return { ok = false, msg = "Default finishes cannot be traded." }
		end
		local lookupCat = (cat == "SpellScrolls") and "SpellUnlocks" or cat
		if cat == "SpellScrolls" and (CosmeticCatalog.get(lookupCat, id) or {}).rarity == "Admin" then return { ok = false, msg = "Admin spells can't be traded." } end
		if cat ~= "Weapons" and not CosmeticCatalog.get(lookupCat, id) then
			return { ok = false, msg = "Unknown item." }
		end
		local owned = ownedCountOf(player, cat, id)
		local inOffer = offeredCountOf(side, cat, id)
		if inOffer + 1 > owned then
			return { ok = false, msg = "You don't have any more copies of that item." }
		end
		local found = nil
		for _, it in ipairs(side.items) do
			if it.category == cat and it.id == id then found = it break end
		end
		if found then
			found.qty += 1
		else
			if #side.items >= MAX_SLOTS then
				return { ok = false, msg = ("Maximum %d item slots per trade."):format(MAX_SLOTS) }
			end
			table.insert(side.items, { category = cat, id = id, qty = 1 })
		end
		resetLocks(sess)
		pushSession(sess)
		return { ok = true, session = serializeSessionFor(sess, player) }
	end

	if action == "removeItem" then
		local cat = tostring(arg1 or "")
		local id = tostring(arg2 or "")
		for i, it in ipairs(side.items) do
			if it.category == cat and it.id == id then
				it.qty -= 1
				if it.qty <= 0 then table.remove(side.items, i) end
				resetLocks(sess)
				pushSession(sess)
				return { ok = true, session = serializeSessionFor(sess, player) }
			end
		end
		return { ok = false, msg = "Item not in offer." }
	end

	if action == "setYen" then
		local raw = math.floor(tonumber(arg1) or 0)
		local have = tonumber(player:GetAttribute("Yen")) or 0
		local clamped = math.clamp(raw, 0, math.min(have, WardInfo.MaxYen))
		if side.yen ~= clamped then
			side.yen = clamped
			resetLocks(sess)
			pushSession(sess)
		end
		return { ok = true, yen = clamped, session = serializeSessionFor(sess, player) }
	end

	if action == "toggleLock" then
		if side.locked then
			resetLocks(sess)
			pushSession(sess)
			return { ok = true, session = serializeSessionFor(sess, player) }
		end
		if not hasAnythingOffered(sess.a) and not hasAnythingOffered(sess.b) then
			return { ok = false, msg = "Add at least one item or Yen before locking." }
		end
		side.locked = true
		if sess.a.locked and sess.b.locked then
			sess.status = "countdown"
			sess.countdownEnd = now() + COUNTDOWN_SECS
			sess.countdownTok += 1
			local tok = sess.countdownTok
			pushSession(sess)
			task.delay(COUNTDOWN_SECS, function()
				if not sess.closed and sess.countdownTok == tok and sess.a.locked and sess.b.locked then
					sess.status = "ready"
					sess.countdownEnd = 0
					pushSession(sess)
				end
			end)
		else
			pushSession(sess)
		end
		return { ok = true, session = serializeSessionFor(sess, player) }
	end

	if action == "confirm" then
		if sess.status ~= "ready" or not (sess.a.locked and sess.b.locked) then
			return { ok = false, msg = "Wait for both offers to lock and countdown to finish." }
		end
		side.confirmed = true
		if sess.a.confirmed and sess.b.confirmed then
			local okCommit, msgCommit = commitTrade(sess)
			return { ok = okCommit, msg = msgCommit }
		end
		pushSession(sess)
		return { ok = true, session = serializeSessionFor(sess, player) }
	end

	return { ok = false, msg = "Unknown trade action." }
end

Players.PlayerRemoving:Connect(function(player)
	cooldown[player] = nil
	invites[player] = nil
	for target, map in pairs(invites) do
		if map[player] then map[player] = nil end
	end
	local sess = sessions[player]
	if sess then
		closeSession(sess, (player.DisplayName or player.Name) .. " left the Sanctuary.")
	end
end)

print("[TradeService] Active - Sanctuary Player-to-Player Skin, Spell Scroll & Yen Trading ready.")
-- (exclusive 1) Jan 1 2027

-- (admin spells 1) Jan 2 2027
