-- FieldArmory (client module, Dec 24 2026): the ARMORY page of the Tab menu. It shows the very same armory as the operations
-- hub (Modules.ArmoryUI: weapon skins, spell loadout, spell skins, scrolls, lenses and titles), built the first time the page
-- is opened. Away from the lobby the case and trade buttons are off: those stay at the Sanctuary.
--   local a = FieldArmory.build(page, { isLobby, close })   a.setVisible(on)   a.hints()
local Mods = script.Parent
local MK = require(Mods:WaitForChild("MenuKit"))
local M = {}
function M.build(page, opt)
	local ctrl, building, visible = nil, false, false
	-- the hub's page is 1920 wide with its own margins; a little smaller so it lines up with this menu's
	local host = MK.frame(page, { Name = "Armory", Position = UDim2.fromOffset(960, 126), AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(1920, 806), BackgroundTransparency = 1 })
	local note = MK.text(page, "", { font = MK.gotham(Enum.FontWeight.Medium), size = 18, color = MK.C.SOFT, sz = UDim2.fromOffset(1000, 26), pos = UDim2.fromOffset(960, 944), anchor = Vector2.new(0.5, 0), x = Enum.TextXAlignment.Center, z = 6 })
	local noteAt = 0
	local function say(msg, color)
		note.Text, note.TextColor3 = tostring(msg or ""), color or MK.C.BONE
		noteAt = os.clock()
		local at = noteAt
		task.delay(3.5, function() if noteAt == at then note.Text = "" end end)
	end
	local function toHub(open)
		return function()
			if not opt.isLobby then return say("Cases and trades are at the Sanctuary.") end
			opt.close()
			task.defer(function() if _G[open] then _G[open]() end end)
		end
	end
	local function build()
		if ctrl or building then return end
		building = true
		say("Opening the armory...", MK.C.DIM)
		local ok, res = pcall(function()
			return require(Mods:WaitForChild("ArmoryUI", 10)).mount(host, { say = say, openCases = toHub("OpenLootbox"), openTrade = toHub("OpenTrade"), field = true, canCases = opt.isLobby == true })
		end)
		building = false
		if not ok then warn("[FieldArmory] " .. tostring(res)) say("The armory could not be opened. Try again.") return end
		note.Text = ""
		ctrl = res
	end
	local api = {}
	function api.setVisible(on)
		visible = on
		page.Visible = on
		if not on then if ctrl then ctrl.setVisible(false) end return end
		task.spawn(function()
			build()
			if ctrl and visible then
				ctrl.setVisible(true)
				ctrl.refresh()
			end
		end)
	end
	function api.hints() return { { "Drag", "Turn it around" } } end
	return api
end
return M
