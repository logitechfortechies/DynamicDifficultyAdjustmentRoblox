--!nocheck
-- ChatTitles (StarterPlayerScripts, Dec 24 2026, Alex): your title stands before your name in the chat, in its own colour.
--   [Federation Marine] Mambo: hello
-- The title is the one you wear (armory, LENSES & TITLES); without one it is your rank's title. VIP: name and messages are yellow.
local TCS, Players = game:GetService("TextChatService"), game:GetService("Players")
local YELLOW = Color3.fromRGB(255, 214, 74)
local RANK = { -- Progression.TITLES
	["NOOB"] = Color3.fromRGB(158, 156, 150), ["SCAVENGER"] = Color3.fromRGB(184, 160, 122), ["SURVIVOR"] = Color3.fromRGB(154, 172, 112),
	["WARD RUNNER"] = Color3.fromRGB(118, 176, 160), ["KEGARE HUNTER"] = Color3.fromRGB(166, 134, 208), ["ONI SLAYER"] = Color3.fromRGB(222, 104, 58),
	["THE LAST NOOBIAN"] = Color3.fromRGB(244, 238, 222),
}
local function nice(s) return (s:lower():gsub("(%a)([%w']*)", function(a, b) return a:upper() .. b end)) end
local function esc(s) return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")) end
local function paint(s, c) return ('<font color="#%s">%s</font>'):format(c:ToHex(), esc(s)) end

local function titleOf(p)
	local worn = tostring(p:GetAttribute("Cosmetic_TitleLabel") or "")
	if worn ~= "" then
		local c = p:GetAttribute("Cosmetic_TitleColor")
		return nice(worn), typeof(c) == "Color3" and c or RANK.SURVIVOR
	end
	local rank = tostring(p:GetAttribute("RankTitle") or "")
	if rank ~= "" then return nice(rank), RANK[rank:upper()] or RANK.SURVIVOR end
	return nil
end
_G.TLN_TitleOf = titleOf -- WarChat
local function speaker(msg)
	local src = msg.TextSource
	return src and Players:GetPlayerByUserId(src.UserId)
end

TCS.OnChatWindowAdded = function(msg)
	local p = speaker(msg)
	if not p then return nil end
	local cfg = TCS:FindFirstChildOfClass("ChatWindowConfiguration")
	local props = cfg and cfg:DeriveNewMessageProperties() or Instance.new("ChatWindowMessageProperties")
	local name = msg.PrefixText
	if p:GetAttribute("Pass_VIP") == true then
		name = paint(p.DisplayName .. ":", YELLOW)
		props.TextColor3 = YELLOW
	end
	local t, c = titleOf(p)
	props.PrefixText = (t and paint("[" .. t .. "]", c) .. " " or "") .. name
	return props
end

TCS.OnBubbleAdded = function(msg)
	local p = speaker(msg)
	if not p or p:GetAttribute("Pass_VIP") ~= true then return nil end
	local props = Instance.new("BubbleChatMessageProperties")
	props.TextColor3, props.BackgroundColor3, props.BackgroundTransparency = YELLOW, Color3.fromRGB(20, 20, 22), 0.15
	return props
end

-- (chat 1) Dec 26 2026
