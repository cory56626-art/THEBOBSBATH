--!strict
-- The place is huge, there is only one of him, and most of the time he isn't here at all: you have minutes to walk about and look at things.
-- Then he comes: out of sight, a good way off, with only a rough feeling for where you are.  He still has to find you with his own eyes.
-- He stays for a minute or two.  After a chase, after he has had you, or when he hasn't found anybody, he goes away again and leaves you in peace.
local Shared = script.Parent.Parent:FindFirstChild("ReplicatedStorage") or game:GetService("ReplicatedStorage")
local Place = require(Shared:WaitForChild("Shared"):WaitForChild("Place"))
local Ways = require(script.Parent:WaitForChild("Ways"))

local Roam = {}
Roam.__index = Roam
-- Seconds somebody who just came in has the place to themselves.  It was 12 to 18 for a day, and the user couldn't explore anything before he was dead
Roam.QUIETEST, Roam.QUIET = 150, 240
Roam.AFTER = { 130, 210 } -- seconds of peace after a chase, or after he has had you
Roam.NOTHING = { 70, 120 } -- and when he only walked about somewhere near
local DRY = 40 -- and that long after you have come out of the pool rooms
local STAYS = { 70, 110 } -- seconds he stays when he doesn't find anybody
local HUNTS = 17 -- seconds he goes on looking after he has lost you, before he may leave
local GIVESUP = 45 -- the same, with somebody still hiding close by
local NEAR = 130 -- studs: that near, and he was here for you too
local BORED = 26 -- seconds without getting near anybody: he tries another spot, twice at most
local FROM, TO = 92, 150 -- how far from you he turns up
local WAITS = 0.5 -- how often he is simply standing there when you come round the corner.  Otherwise he comes looking for you
local VAGUE = 42 -- studs his feeling for where you are may be wrong
local QUIET: { [string]: boolean } = { walk = true, rest = true, stand = true, prowl = true }

function Roam.new(random: any)
	return setmetatable({
		random = random,
		due = {} :: { [number]: number }, -- from when on he may come for each of them
		look = 0, alone = nil :: number?, to = nil :: any,
		before = nil :: ((any, number) -> number)?, cued = nil :: number?, -- asked once when he is about to come for somebody: how many seconds he should wait (Switch turns the lights off)
		came = nil :: number?, till = 0, tries = 0, last = 0, -- this visit: since when, until when, how many other spots he tried, when he was last near anybody
		hunted = {} :: { [number]: boolean }, close = {} :: { [number]: boolean },
	}, Roam)
end

-- he doesn't come for them before then
function Roam:spare(id: number, till: number)
	self.due[id] = till
end

local function hidden(x: number, z: number, people: { any }, off: number): boolean
	for _, p in people do
		if (p.x - x) ^ 2 + (p.z - z) ^ 2 < off * off or Place.clear(x, z, p.x, p.z) then return false end
	end
	return true
end

-- his visit is over: everybody who had to do with him gets their peace
function Roam:over(now: number)
	for id in self.close do self.due[id] = now + self.random:NextNumber(Roam.NOTHING[1], Roam.NOTHING[2]) end
	for id in self.hunted do self.due[id] = now + self.random:NextNumber(Roam.AFTER[1], Roam.AFTER[2]) end
	table.clear(self.close)
	table.clear(self.hunted)
	self.came, self.to, self.alone, self.cued = nil, nil, nil, nil
end

-- called all the time; time: seconds it may think this once.  true: he has gone away, and somebody has to put him somewhere far off (Brain:gone)
function Roam:step(him: any, now: number, people: { any }, time: number): boolean
	local to = self.to
	-- he learns the rooms there before he goes, a little at a time
	local ready = false
	if him.mode ~= "run" or Ways.warm(him.lx, him.lz, time, true) then
		ready = Ways.warm(to and to.x or him.x, to and to.z or him.z, time)
	end
	if now < self.look and not (to and ready) then return false end
	self.look = now + 0.5
	local here = him.mode ~= "stand" -- he only ever stands while he is away
	if here and not self.came then
		self.came, self.till, self.tries, self.last = now, now + self.random:NextNumber(STAYS[1], STAYS[2]), 0, now
	end
	if here and (him.mode == "run" or him.mode == "catch") and him.who ~= 0 then self.hunted[him.who] = true end
	local who = nil
	for _, p in people do
		if not self.due[p.id] then self.due[p.id] = now end
		if p.wet then self.due[p.id] = math.max(self.due[p.id], now + DRY) end
		if here then
			local d = (p.x - him.x) ^ 2 + (p.z - him.z) ^ 2
			if d < NEAR * NEAR then self.close[p.id] = true end
			if d < 75 * 75 then self.last = now end
		end
		if p.wet or self.due[p.id] > now or self.hunted[p.id] then continue end -- nobody is after you in there, and not yet
		if not who or self.due[p.id] < self.due[who.id] then who = p end
	end
	if here then
		local done = him.mode == "halt" and him.why == "done with you" and now - him.since > 0.6 -- the one he had sees nothing but blue
		if not done and not QUIET[him.mode] then self.alone, self.to = nil, nil return false end
		local calm = now - him.clue
		if (next(self.hunted) and calm > HUNTS or now > self.till and calm > HUNTS) and (hidden(him.x, him.z, people, 58) or calm > GIVESUP and hidden(him.x, him.z, people, 30)) then
			self:over(now)
			return true
		end
		-- nowhere near anybody yet: somewhere else, closer to them
		if done or not who or next(self.hunted) or self.tries >= 2 or now - self.last < BORED or not hidden(him.x, him.z, people, 74) then self.alone, self.to = nil, nil return false end
	elseif not who then
		self.alone, self.to = nil, nil
		return false
	end
	self.alone = self.alone or now
	if now - self.alone < 1 then return false end
	if to and ready and not here and self.before then
		if not self.cued then self.cued = now + self.before(who, now) end
		if now < self.cued :: number then return false end
	end
	if to and ready then
		self.to = nil
		local d = (who.x - to.x) ^ 2 + (who.z - to.z) ^ 2
		if d < (TO + 24) ^ 2 and hidden(to.x, to.z, people, 74) then
			local a, off = self.random:NextNumber(0, 2 * math.pi), self.random:NextNumber(0, VAGUE)
			him:elsewhere(to.x, to.z, now, who.x + (who.vx or 0) * 2 + math.cos(a) * off, who.z + (who.vz or 0) * 2 + math.sin(a) * off, self.random:NextNumber(0, 1) < WAITS)
			self.alone, self.last, self.cued = nil, now, nil
			if here then self.tries += 1 end
			return false
		end
	end
	if self.to then return false end
	local list = Place.around(who.x, who.z, FROM, TO)
	local best, pick = -math.huge, nil
	local v = math.sqrt((who.vx or 0) ^ 2 + (who.vz or 0) ^ 2)
	for _ = 1, 24 do
		local s = list[self.random:NextInteger(1, #list)]
		if s and hidden(s[1], s[2], people, 74) then
			-- sooner where they are going than where they have been
			local ahead = v > 2 and ((s[1] - who.x) * who.vx + (s[2] - who.z) * who.vz) / v / TO or 0
			local score = ahead * 1.6 + self.random:NextNumber(0, 1.4)
			if score > best then best, pick = score, s end
		end
	end
	self.to = pick and { x = pick[1], z = pick[2] } or nil
	return false
end
return Roam
