--!strict
-- The place is huge and there is only one of him.  When nobody is anywhere near him, nobody can see him and he isn't after anybody,
-- he turns up somewhere else: out of sight, a good way off from whoever has had peace the longest.  He still has to find them with his own eyes.
local Shared = script.Parent.Parent:FindFirstChild("ReplicatedStorage") or game:GetService("ReplicatedStorage")
local Place = require(Shared:WaitForChild("Shared"):WaitForChild("Place"))
local Ways = require(script.Parent:WaitForChild("Ways"))

local Roam = {}
Roam.__index = Roam
local AWAY, LONELY = 105, 74 -- studs: nobody closer than this; and when they have all had peace for a while, nobody closer than that
local PEACE = 9 -- seconds
local BORED, HURRY = 14, 3.5 -- somebody who hasn't really met him for so many seconds: he tries another spot after this many
local CALM = 14 -- seconds since he last saw anybody: a breather after every chase
local FROM, TO = 60, 86 -- how far from them he turns up
local FIRST, LAST = 72, 104 -- the same when he hasn't been here yet: you hear him coming before he has seen you
-- seconds somebody who just came in has the place to themselves.  It was 30 to 50, and people were bored and gone before anything happened
Roam.QUIETEST, Roam.QUIET = 12, 18
local WAITS = 0.35 -- how often he is simply standing there when you come round the corner.  Otherwise he comes looking for you
local QUIET: { [string]: boolean } = { walk = true, rest = true, stand = true, prowl = true }

function Roam.new(random: any)
	return setmetatable({ random = random, met = {} :: { [number]: number }, near = {} :: { [number]: number }, look = 0, alone = nil :: number?, to = nil :: any }, Roam)
end

-- somebody new: he doesn't come for them before then
function Roam:spare(id: number, till: number)
	self.met[id], self.near[id] = till, till - BORED * 0.5
end

local function hidden(x: number, z: number, people: { any }): boolean
	for _, p in people do
		if (p.x - x) ^ 2 + (p.z - z) ^ 2 < 58 * 58 or Place.clear(x, z, p.x, p.z) then return false end
	end
	return true
end

-- called all the time; time: seconds it may think this once
function Roam:step(him: any, now: number, people: { any }, time: number)
	local to = self.to
	-- he learns the rooms there before he goes, a little at a time
	local ready = false
	if him.mode ~= "run" or Ways.warm(him.lx, him.lz, time, true) then
		ready = Ways.warm(to and to.x or him.x, to and to.z or him.z, time)
	end
	if now < self.look and not (to and ready) then return end
	self.look = now + 0.5
	local nearest, who = math.huge, nil
	for _, p in people do
		local d = math.sqrt((p.x - him.x) ^ 2 + (p.z - him.z) ^ 2)
		nearest = math.min(nearest, d)
		if p.wet then continue end -- nobody is after you in there
		if not self.met[p.id] or d < 62 or him.who == p.id then self.met[p.id] = now end
		if not self.near[p.id] or him.who == p.id then self.near[p.id] = now end
		if self.met[p.id] > now then continue end -- just got here: not yet
		if not who or self.met[p.id] < self.met[who.id] then who = p end
	end
	local bored = who and now - self.near[who.id] > BORED
	if not who or not QUIET[him.mode] or now - him.clue < CALM or nearest < (who and now - self.met[who.id] > (bored and HURRY or PEACE) and LONELY or AWAY) or not hidden(him.x, him.z, people) then
		self.alone, self.to = nil, nil
		return
	end
	self.alone = self.alone or now
	if now - self.alone < 1 then return end
	if to and ready then
		self.to = nil
		local d = (who.x - to.x) ^ 2 + (who.z - to.z) ^ 2
		if d < (LAST + 24) ^ 2 and hidden(to.x, to.z, people) then
			-- he has a feeling, not a clue: up to 24 studs wrong, and then he still thinks of everything within 30 studs of that
			local a, off = self.random:NextNumber(0, 2 * math.pi), self.random:NextNumber(0, 24)
			him:elsewhere(to.x, to.z, now, who.x + (who.vx or 0) * 2 + math.cos(a) * off, who.z + (who.vz or 0) * 2 + math.sin(a) * off, not bored and self.random:NextNumber(0, 1) < WAITS)
			self.alone, self.met[who.id] = nil, now
			return
		end
	end
	if self.to then return end
	local new = him.mode == "stand" -- he only ever stands before he is here (Main)
	local list = Place.around(who.x, who.z, new and FIRST or FROM, new and LAST or TO)
	local best, pick = -math.huge, nil
	local v = math.sqrt((who.vx or 0) ^ 2 + (who.vz or 0) ^ 2)
	for _ = 1, 24 do
		local s = list[self.random:NextInteger(1, #list)]
		if s and hidden(s[1], s[2], people) then
			-- sooner where they are going than where they have been
			local ahead = v > 2 and ((s[1] - who.x) * who.vx + (s[2] - who.z) * who.vz) / v / TO or 0
			local score = ahead * 2.4 + self.random:NextNumber(0, 1.4)
			if score > best then best, pick = score, s end
		end
	end
	self.to = pick and { x = pick[1], z = pick[2] } or nil
end
return Roam
