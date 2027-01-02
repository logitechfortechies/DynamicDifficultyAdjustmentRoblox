--!nocheck
-- Ost (ReplicatedStorage.HorrorGame.Modules, all three places: keep identical) - Jan 2 2027, Alex
-- The music: which pieces play where, and the two things that play them.
--   lobby = Japanese jazz, gacha = festival, war = every nation its own, road = the radio of the truck (slow songs of around 1960 and night jazz)
--   Neon's own pieces stay: the title screen, the fights, bosses, downed, extraction, and one turn in each list.
-- { asset id, seconds, loudness in dB (measured) }. The loudness makes all of them equally loud; Neon's pieces are at about -11.
--   O.player(parent, group, base) -> p    p:set(list, now)  p:step(dt, want 0..1)  p:skip()        one after the other, in a new order every time
--   O.radio(group, base) -> r             r:step(dt, want 0..1, part, list, age)                    the same song at the same second for everybody
local O = {}
local REF = -11
O.LIST = {
	lobby = {
		{ 133006689607530, 91, -15.3 }, { 139558968780351, 140, -17.1 }, { 109427995696357, 156, -15.2 },
		{ 99015844637384, 208, -16.8 }, { 91917605339719, 164, -17.2 }, { 126465003837660, 138, -16.7 },
	},
	gacha = {
		{ 1845945266, 157, -19.7 }, { 92400946117176, 170, -17.9 }, { 78672540729847, 141, -17.4 }, { 133780776754641, 99, -16.3 },
		{ 108963703169785, 0, -11 }, -- Neon: the shrine of the cases
	},
	ward = { -- walking through the town, nothing near
		{ 125545614325023, 0, -11 }, -- Neon: night patrol
		{ 75393540406869, 229, -15.1 }, { 132801504449216, 157, -16.4 }, { 84614727409655, 200, -18.6 },
	},
}
O.WAR = { -- WarConfig.ARMY
	Sakura = { { 9046674561, 147, -16.1 }, { 9038214603, 139, -12.6 }, { 81047137733428, 177, -17.3 } },
	Union = { { 1841118108, 129, -18.5 }, { 1837289567, 159, -15.4 }, { 104124987495928, 168, -12.4 } },
	Dragon = { { 1845927296, 134, -14.2 }, { 1845926852, 158, -16.6 }, { 100134140772956, 239, -13.5 } },
	Federation = { { 9046997298, 120, -19.1 }, { 1845441129, 81, -15.6 }, { 1836564256, 199, -14.5 }, { 9043080338, 102, -19.6 } },
	Great = { { 1845920446, 120, -13.5 }, { 1840705696, 110, -22.2 }, { 1845902410, 95, -15.1 } },
	Jade = { { 91572314653289, 99, -16.6 }, { 80989694195996, 154, -16 }, { 106292972227095, 204, -14 } },
}
local SONG = { -- slow songs
	a = { 88424426256367, 227, -16 }, b = { 75505557829927, 319, -16.9 }, c = { 136627867981928, 176, -15.2 }, d = { 89948195943156, 226, -14.4 },
	e = { 98859056645072, 177, -16.5 }, f = { 128207404202707, 178, -17.9 }, g = { 124204184931079, 116, -18.1 }, h = { 121330047719858, 232, -16.3 },
	-- night jazz
	j = { 93026235220380, 189, -16 }, k = { 78229821976463, 230, -15.5 }, l = { 126304984398218, 173, -15.3 }, m = { 77044053733901, 180, -15 },
	n = { 128376511617507, 187, -11 }, -- Neon: cruise
	-- and what is on later
	x = { 80525171164141, 179, -13.1 }, y = { 120378991400178, 327, -16.5 }, z = { 87415127236854, 194, -17.2 },
}
local function songs(order) local t = {} for c in order:gmatch("%a") do t[#t + 1] = SONG[c] end return t end
O.ROAD = { songs("ajcfnkdlgmebh"), songs("xcajnykhdzlbm"), songs("zaxhyc") }
function O.road(n) return n <= 1 and O.ROAD[1] or n <= 3 and O.ROAD[2] or O.ROAD[3], n <= 1 and 0 or n <= 3 and 1 or 2 end -- list, how worn the record is
function O.volume(db, base) return math.min(2, base * 10 ^ ((REF - db) / 20)) end

local P = {}
P.__index = P
function O.player(parent, group, base, name)
	local s = Instance.new("Sound")
	s.Name, s.Looped, s.Volume, s.SoundGroup, s.Parent = name or "Playlist", false, 0, group, parent
	local p = setmetatable({ sound = s, base = base, level = 0, list = nil, bag = {}, at = nil, rest = 0, k = 0 }, P)
	s.Ended:Connect(function() p.at, p.rest = nil, 2.5 end)
	return p
end
function P:set(list, now) -- now = true: cut to it, else the old piece fades first
	if self.list == list then return end
	self.list, self.bag, self.swap = list, {}, not now and self.at ~= nil
	if not self.swap then self.at, self.rest = nil, 0 end
end
function P:skip() if self.at then self.swap = true end end
function P:pick()
	if #self.bag == 0 then
		for _, e in ipairs(self.list) do table.insert(self.bag, math.random(1, #self.bag + 1), e) end
		if #self.bag > 1 and self.bag[1] == self.last then table.insert(self.bag, table.remove(self.bag, 1)) end -- never the same one twice in a row
	end
	local e = table.remove(self.bag, 1)
	self.last, self.at, self.k, self.since = e, e, 0, os.clock()
	self.sound:Stop()
	self.sound.SoundId = "rbxassetid://" .. e[1]
	self.sound.TimePosition = 0
	self.sound.Volume = 0
end
function P:step(dt, want)
	if not self.list or #self.list == 0 then return end
	self.level += (want - self.level) * math.clamp(dt * (self.rate or 1.6), 0, 1)
	local s = self.sound
	if self.swap then
		self.k = math.max(0, self.k - dt / 1.2)
		if self.k <= 0 or self.level < 0.01 then self.swap, self.at, self.rest = nil, nil, 0.2 end
	else self.k = math.min(1, self.k + dt / 1.5) end
	if want <= 0.004 and self.level < 0.01 then
		if s.IsPlaying then s:Pause() self.held = true end
		return
	end
	if not self.at then
		self.rest -= dt
		if self.rest > 0 then return end
		self:pick()
		self.held = nil
		s:Play()
	elseif not s.IsPlaying and not self.swap then
		if self.held then self.held = nil s:Resume() else s:Play() end
	end
	if not s.IsLoaded and os.clock() - self.since > 15 then self.at, self.rest = nil, 0 return end -- a piece that does not come: the next one
	if s.IsLoaded then self.since = os.clock() end
	s.Volume = O.volume(self.at[3], self.base) * self.level * self.k
end

local R = {}
R.__index = R
function O.radio(group, base, name)
	local s = Instance.new("Sound")
	s.Name, s.Looped, s.Volume, s.SoundGroup = name or "Radio", false, 0, group
	s.RollOffMode, s.RollOffMinDistance, s.RollOffMaxDistance = Enum.RollOffMode.InverseTapered, 22, 90
	local eq = Instance.new("EqualizerSoundEffect") -- a small speaker in a steel cab
	eq.LowGain, eq.MidGain, eq.HighGain, eq.Parent = -7, 2, -5, s
	return setmetatable({ sound = s, base = base, level = 0 }, R)
end
function R:step(dt, want, part, list, age)
	local s = self.sound
	self.level += (want - self.level) * math.clamp(dt * 1.6, 0, 1)
	if part ~= s.Parent then s.Parent = part self.cur = nil end
	if not part or (want <= 0.004 and self.level < 0.01) then
		if s.IsPlaying then s:Stop() end
		s.Volume, self.cur = 0, nil
		return
	end
	local speed = ({ [0] = 1, 0.97, 0.91 })[age] or 1 -- an old record turns slower
	local total = 0
	for _, e in ipairs(list) do total += e[2] / speed + 3 end
	local t, cur, pos = workspace:GetServerTimeNow() % total, nil, 0
	for _, e in ipairs(list) do
		local long = e[2] / speed + 3
		if t < long then cur, pos = e, t * speed break end
		t -= long
	end
	if self.cur ~= cur then
		self.cur, self.set = cur, false
		s:Stop()
		s.SoundId = "rbxassetid://" .. cur[1]
	end
	if not self.set then
		if s.IsLoaded then
			self.set = true
			if pos < s.TimeLength - 1 then s.TimePosition = pos s:Play() s.TimePosition = pos end
		end
		return
	end
	if s.IsPlaying and math.abs(s.TimePosition - pos) > 4 and pos < s.TimeLength - 1 then s.TimePosition = pos end
	local wow = ({ [0] = 0, 0.005, 0.014 })[age] or 0
	s.PlaybackSpeed = speed * (1 + math.sin(os.clock() * 3.1) * wow + math.sin(os.clock() * 0.7) * wow)
	s.Volume = O.volume(cur[3], self.base) * self.level
end
return O
