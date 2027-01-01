--!strict
-- Turns the electricity off and on (shared Power).  Every now and then it fails where somebody is, and very rarely everywhere at once.  It comes back by itself after a minute or so,
-- or as soon as somebody throws the breaker.  Most of the times Remainder comes it fails first, but it fails far more often without him.
-- No Roblox objects in here, so a test can play hours of it.
local Shared = script.Parent.Parent:FindFirstChild("ReplicatedStorage") or game:GetService("ReplicatedStorage")
local Power = require(Shared:WaitForChild("Shared"):WaitForChild("Power"))
local Rooms = require(Shared:WaitForChild("Shared"):WaitForChild("Rooms"))

local Switch = {}
Switch.__index = Switch
Switch.FIRST = { 80, 140 } -- seconds after somebody came in until the first time
Switch.NEXT = { 130, 260 } -- and from one to the next
Switch.LONG = { 45, 80 } -- how long it stays off if nobody does anything
Switch.MOST = 120 -- and never longer than this
Switch.ALL = { 840, 1500 } -- the whole building
Switch.ALLONG = { 50, 75 }
Switch.SAFE = 75 -- a breaker somebody has thrown holds this long at least
Switch.VISITS = 0.75 -- how often Remainder brings the dark with him
local P = Rooms.pieces

export type Person = { id: number, x: number, z: number, vx: number?, vz: number?, wet: boolean?, office: boolean? } -- office: Remainder stays out of there too, but the lights do fail

function Switch.new(random: any, now: number)
	return setmetatable({
		random = random, look = 0,
		till = {} :: { [number]: number }, -- the pieces that are off, and when they come back by themselves
		since = {} :: { [number]: number },
		safe = {} :: { [number]: number },
		due = {} :: { [number]: number },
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
	table.insert(self.news, "the power is off everywhere")
end

-- somebody has thrown the breaker of a piece
function Switch:fix(k: number, now: number): boolean
	if not Power.out(k) then return false end
	self:on(k, now)
	self.safe[k] = now + Switch.SAFE
	return true
end

-- Remainder is about to come for somebody.  Seconds he should wait first
function Switch:before(p: Person, now: number): number
	self.due[p.id] = now + range(self, Switch.NEXT) -- not another one right after it
	if self.random:NextNumber(0, 1) >= Switch.VISITS then return 0 end
	local long = self.random:NextNumber(75, 115)
	self.after = { id = p.id, till = now + long }
	if self:area(p.x, p.z, now, long) then table.insert(self.news, "the power is off round somebody, and he comes") end
	return self.random:NextNumber(4, 16)
end

function Switch:step(now: number, people: { Person })
	if now < self.look then return end
	self.look = now + 0.25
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
				self.due[p.id] = now + range(self, Switch.NEXT)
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
function Switch:forget(id: number) self.due[id] = nil end
return Switch
