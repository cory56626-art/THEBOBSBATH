--!strict
-- Turns the electricity off and on (shared Power).  Every now and then it fails where somebody is, and very rarely everywhere at once.  It comes back by itself after a minute or so,
-- or as soon as somebody throws the breaker.  More often than not it fails just before Remainder comes, but it also fails without him.
-- People who are together share one clock.  Until version 188 everybody had their own, so two of them walking about together had nearly twice as many: 28 in 43 minutes, and they said so.
-- No Roblox objects in here, so a test can play hours of it.
local Shared = script.Parent.Parent:FindFirstChild("ReplicatedStorage") or game:GetService("ReplicatedStorage")
local Power = require(Shared:WaitForChild("Shared"):WaitForChild("Power"))
local Rooms = require(Shared:WaitForChild("Shared"):WaitForChild("Rooms"))

local Switch = {}
Switch.__index = Switch
Switch.FIRST = { 150, 260 } -- seconds after somebody came in until the first time
Switch.NEXT = { 250, 400 } -- and from one to the next
Switch.AFTER = { 140, 250 } -- that long after he has brought the dark with him
Switch.NEAR = 260 -- studs: this near to each other, and it is the same dark for both of them
Switch.LONG = { 45, 80 } -- how long it stays off if nobody does anything
Switch.MOST = 120 -- and never longer than this
Switch.ALL = { 1500, 2400 } -- the whole building
Switch.ALLONG = { 50, 75 }
Switch.SAFE = 75 -- a breaker somebody has thrown holds this long at least
Switch.VISITS = 0.6 -- how often Remainder brings the dark with him
local P = Rooms.pieces

export type Person = { id: number, x: number, z: number, vx: number?, vz: number?, wet: boolean?, office: boolean? } -- office: Remainder stays out of there too, but the lights do fail

function Switch.new(random: any, now: number)
	return setmetatable({
		random = random, look = 0,
		till = {} :: { [number]: number }, -- the pieces that are off, and when they come back by themselves
		since = {} :: { [number]: number },
		safe = {} :: { [number]: number },
		due = {} :: { [number]: number },
		last = {} :: { [number]: number }, -- when it was last dark round them
		people = {} :: { Person },
		after = nil :: { id: number, till: number }?, -- the dark he brings goes where this person goes
		all = now + random:NextNumber(Switch.ALL[1], Switch.ALL[2]),
		news = {} :: { string }, -- for the notes
	}, Switch)
end
local function range(self: any, r: { number }): number return self.random:NextNumber(r[1], r[2]) end

function Switch:off(k: number, now: number, till: number): boolean
	if Power.always(k) or Power.never(k) or (self.safe[k] or 0) > now then return false end
	self.since[k] = self.since[k] or now
	self.till[k] = math.min(math.max(self.till[k] or 0, till), self.since[k] + Switch.MOST)
	Power.set(k, false, now)
	return true
end
function Switch:on(k: number, now: number)
	self.till[k], self.since[k] = nil, nil
	Power.set(k, true, now)
end

-- where somebody is, and one to four pieces next to it
function Switch:area(x: number, z: number, now: number, long: number): boolean
	local k = Power.at(x, z)
	local i, j = (k - 1) // P, (k - 1) % P
	local did = self:off(k, now, now + long)
	local round = {}
	for di = -1, 1 do
		for dj = -1, 1 do
			local a, b = i + di, j + dj
			if (di ~= 0 or dj ~= 0) and a >= 0 and b >= 0 and a < P and b < P then
				-- the ones on the side you are nearer to come first
				local d = ((a + 0.5) * Rooms.piece - x) ^ 2 + ((b + 0.5) * Rooms.piece - z) ^ 2
				table.insert(round, { k = a * P + b + 1, d = math.sqrt(d) + self.random:NextNumber(0, 60) })
			end
		end
	end
	table.sort(round, function(p, q) return p.d < q.d end)
	for n = 1, math.min(#round, self.random:NextInteger(1, 4)) do did = self:off(round[n].k, now, now + long + self.random:NextNumber(-4, 8)) or did end
	return did
end
function Switch:everywhere(now: number)
	local long = range(self, Switch.ALLONG)
	for k = 1, Power.count do self:off(k, now, now + long + self.random:NextNumber(0, 3)) end
	self.all = now + range(self, Switch.ALL)
	for _, p in self.people do self.due[p.id] = math.max(self.due[p.id] or 0, now + range(self, Switch.AFTER)) end
	table.insert(self.news, "the power is off everywhere")
end

-- somebody has thrown the breaker of a piece
function Switch:fix(k: number, now: number): boolean
	if not Power.out(k) then return false end
	self:on(k, now)
	self.safe[k] = now + Switch.SAFE
	return true
end

-- it has just been dark where this one is: everybody who is with them has had it too
function Switch:had(p: Person, till: number)
	self.due[p.id] = till
	for _, q in self.people do
		if q.id ~= p.id and (q.x - p.x) ^ 2 + (q.z - p.z) ^ 2 < Switch.NEAR * Switch.NEAR then self.due[q.id] = math.max(self.due[q.id] or 0, till) end
	end
end
-- Remainder is about to come for somebody.  Seconds he should wait first
function Switch:before(p: Person, now: number): number
	-- not one of them right after the other, with him or without
	if self.random:NextNumber(0, 1) >= Switch.VISITS or now - (self.last[p.id] or -math.huge) < Switch.AFTER[1] then return 0 end
	self:had(p, math.max(self.due[p.id] or 0, now + range(self, Switch.AFTER)))
	local long = self.random:NextNumber(75, 115)
	self.after = { id = p.id, till = now + long }
	if self:area(p.x, p.z, now, long) then table.insert(self.news, "the power is off round somebody, and he comes") end
	return self.random:NextNumber(4, 16)
end

function Switch:step(now: number, people: { Person })
	if now < self.look then return end
	self.look = now + 0.25
	self.people = people
	for _, p in people do if Power.out(Power.at(p.x, p.z)) then self.last[p.id] = now end end
	for k, t in self.till do
		-- and then it holds for a moment: it used to fail again in the same instant now and then, and was off for longer than it ever should be
		if now > t then self:on(k, now) self.safe[k] = math.max(self.safe[k] or 0, now + 12) end
	end
	local after = self.after
	if after and now > after.till then self.after, after = nil, nil end
	for _, p in people do
		if after and p.id == after.id and not p.wet then
			-- where they are, and where they will be in two seconds
			for _, t in { 0, 2 } do
				local k = Power.at(p.x + (p.vx or 0) * t, p.z + (p.vz or 0) * t)
				if not Power.out(k) then self:off(k, now, after.till + self.random:NextNumber(0, 6)) end
			end
		end
		local due = self.due[p.id]
		if not due then
			self.due[p.id] = now + range(self, Switch.FIRST)
		elseif now > due then
			if p.wet and not p.office or Power.out(Power.at(p.x, p.z)) then
				self.due[p.id] = now + 15 -- it can't fail in there, or it has already
			else
				self:had(p, now + range(self, Switch.NEXT))
				-- now and then it is only somewhere near
				local near = self.random:NextNumber(0, 1) < 0.25
				local a = self.random:NextNumber(0, 2 * math.pi)
				if self:area(p.x + (near and math.cos(a) * Rooms.piece or 0), p.z + (near and math.sin(a) * Rooms.piece or 0), now, range(self, Switch.LONG)) then table.insert(self.news, "the power is off somewhere") end
			end
		end
	end
	if now > self.all then
		if #people > 0 then self:everywhere(now) else self.all = now + 60 end
	end
end
-- he has gone away again: no more of it
function Switch:over() self.after = nil end
function Switch:forget(id: number) self.due[id], self.last[id] = nil, nil end
return Switch
