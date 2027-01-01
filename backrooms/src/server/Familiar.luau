--!strict
-- The Familiar: now and then somebody you know joins.  They find you, duck up and down and flick their light the way people do when they mean well, and then they play:
-- they go along with you for a bit, stop to look at something, wander off on their own, and come running after you.  They have two thumbs like anybody on a phone: one
-- turns the picture in swipes, the other holds the stick (eyes, go).  Neither is steady: they never walk in a straight line, and what they look at is hardly ever in the
-- middle of their picture.  They answer when you duck or flick your light, drink what they find, throw a breaker, and when Remainder comes they run with you.
-- You can stand as near as you like.  After a minute or so it walks up to you, its light goes out, and it only stands there and looks at you (stare).
-- Stand still and it goes on looking.  Walk or run away and it stops pretending that very moment (Tall): far too tall, and as fast as you.
-- It runs the way Remainder does, with its head (Hunt): where you will be, not where you are.  The only place it can't get into is a crawl space (Nooks).  It folds itself up in front of
-- the hole, looks in, feels about for you, walks up and down outside; and if you stay in there long enough it isn't there any more, from one moment to the next.
-- It gives up after a while, is your friend again, and walks away as if nothing had happened.  There is never more than one, and it never turns on you while Remainder is here (Main).
local Storage = script.Parent.Parent:FindFirstChild("ReplicatedStorage") or game:GetService("ReplicatedStorage")
local Shared = Storage:WaitForChild("Shared")
local Place = require(Shared:WaitForChild("Place"))
local Pace = require(Shared:WaitForChild("Pace"))
local Doors = require(Shared:WaitForChild("Doors"))
local Finds = require(Shared:WaitForChild("Finds"))
local Power = require(Shared:WaitForChild("Power"))
local Tall = require(Shared:WaitForChild("Tall"))
local Ways = require(script.Parent:WaitForChild("Ways"))
local Mind = require(script.Parent:WaitForChild("Mind"))
local Hunt = require(script.Parent:WaitForChild("Hunt"))
local Antics = require(script.Parent:WaitForChild("Antics"))

local Familiar = {}
Familiar.__index = Familiar
Familiar.FIRST = 300 -- seconds somebody has to have been here before it comes for them
Familiar.AGAIN = { 330, 560 } -- and from one visit to the next
Familiar.PATIENCE = { 40, 90 } -- seconds near you until it has had enough
local FROM, TO = 58, 118 -- how far from you it comes in, out of everybody's sight
local NEAR, LAG = { 4, 9 }, { 10, 21 } -- how near it comes when it goes along with you, and how far you get before it bothers to follow
local ROOM = 3.1 -- two people can't stand in the same place
local WORST, LESS = 2.3, 45 -- how bad your moment has to be (chance).  Every second it asks for less, and after so many of them it takes any
local HOLDS = { 11, 19 } -- seconds it can stand and look at you, as long as you stay where you are
local SEEN = 0.75 -- and so long at least, or you would never know what you did wrong
local AFTER = 14 -- seconds after Remainder has gone before it may turn on you
local CHASE = 25 -- seconds
local HIDE = { 13, 19 } -- seconds in a crawl space until it has gone
local STAYS = 6 -- and so long at least you hear it outside
local SOONER = 0.5 -- it goes round another way if that gets it to you this many seconds earlier
local SURE = 3.6 -- and only if it has you within so many seconds then: it is no faster than you are
local THINKS = 7.5 -- seconds without seeing you until it gives up
local KNOWS = 1.8 -- it still knows where you are, so long after it has lost sight of you
local LOOKS = 0.62 -- radians off the middle of your picture: it is in it
local USES = { 30, 75 } -- seconds from one thing it does with its hands to the next
local DIM = 0.5 -- darker than this nobody walks about without a light
local TWICE = 2.4 -- seconds: three times in that time, and it was meant for somebody
local ALONE = 12 -- seconds you are somewhere it doesn't go, and it leaves
-- it has nothing to do in these, and the pool rooms
local NOT: { [string]: boolean } = { pits = true, green = true, court = true }
-- yaw: which way they look.  torch, low: what they do with their hands and knees
export type Person = { id: number, x: number, z: number, speed: number, yaw: number, torch: boolean, low: boolean, wet: boolean, tired: number?, lit: number?, vx: number?, vz: number?, nook: any? }
-- something you can do something with.  what: "drink" or "breaker".  x, z: where you stand for it, and which way you look then.  of: what it is (Main)
export type Thing = { what: string, x: number, z: number, yaw: number, pitch: number, of: any }
export type Threat = { x: number, z: number, after: number } -- Remainder, and who he runs after (0: nobody)

local function wrap(a: number): number return (a + math.pi) % (2 * math.pi) - math.pi end
local function toward(dx: number, dz: number): number return math.atan2(-dx, -dz) end
local function off(x: number, z: number): boolean
	if Place.wet(x, z) then return true end
	local f = Finds.at(x, z)
	return f ~= nil and NOT[f.name] == true
end
Familiar.off = off

function Familiar.new(random: any)
	return setmetatable({
		random = random, mode = "none", since = 0, count = 0, who = 0, x = 0, z = 0, yaw = 0, pitch = 0, speed = 0, low = false, torch = false, late = -math.huge, -- late: when the last one went
		way = nil :: { { number } }?, step = 1, goal = 0, stuck = 0,
		dir = 0, -- which way it goes; yaw is which way it looks
		patience = 0, away = 0, met = nil :: number?, seen = 0, calm = 0,
		-- what it is up to, since when, until when, and what it did before that
		plan = "stay", from = 0, till = 0, last = "", going = false, near = 6, lag = 14, role = "behind", side = 1, glance = 0, glances = false, hurry = false,
		swipe = nil :: any, rest = 0, twitch = 0, -- the thumb that looks
		wind = Pace.fresh(),
		fled = nil :: number?, threat = nil :: Threat?, feared = -math.huge, scared = 0, cheer = 0,
		gaze = 0, tip = 0, look = 0, you = false, stroll = 0, queue = {} :: { any }, hers = { low = false, torch = false, lows = {} :: { number }, torches = {} :: { number }, since = 0 },
		dark = 0, lit = 1, gloom = 0, bulb = true, flip = 0, slow = 1, -- its light: does it want it on, and until when
		close = 0, leaves = 0, holds = 15, -- while it stares
		-- how far off the middle it looks just now, how it holds its phone, until when, and how its thumb wanders on the stick
		offy = 0, offp = 0, habit = -0.06, sloppy = 0, seed = 0, lift = 0, lets = 0, sway = 0,
		things = nil :: ((number, number) -> { Thing })?, used = {} :: { Thing }, hand = nil :: Thing?, busy = nil :: number?, uses = 0, behind = nil :: number?, -- what there is to use, and what it has used (Main asks)
		px = 0, pz = 0, round = 1, ax = 0, az = 0, shoved = 0, jammed = -math.huge, -- where you stand, when you stand in its way
		kx = 0, kz = 0, vx = 0, vz = 0, saw = 0, chases = 0, at = nil :: any,
		cut = 0, mind = nil :: any, blank = false, muse = 0, think = 0, ran = 0, rises = 0, -- how it runs after you
		shut = nil :: any, hid = 0, waits = 0, act = "", acts = 0, came = nil :: number?, side_ = 1, -- and what it does outside the crawl space you are in
	}, Familiar)
end

Antics(Familiar, off, function(a: any, b: any): boolean return Place.clear(a.x, a.z, b.x, b.z) end)
function Familiar:enter(mode: string, now: number)
	self.mode, self.since = mode, now
	self.count += 1
	self.way, self.goal = nil, 0
end

local function sight(a: any, b: any): boolean return Place.clear(a.x, a.z, b.x, b.z) end
local function hidden(x: number, z: number, people: { any }, near: number): boolean
	for _, p in people do
		if (p.x - x) ^ 2 + (p.z - z) ^ 2 < near * near or Place.clear(x, z, p.x, p.z) then return false end
	end
	return true
end

-- it comes in, somewhere behind a few walls.  false: there is nowhere to come from just now
function Familiar:come(now: number, t: Person, people: { Person }): boolean
	if off(t.x, t.z) then return false end
	local list = Place.around(t.x, t.z, FROM, TO)
	for _ = 1, 30 do
		local s = list[self.random:NextInteger(1, math.max(1, #list))]
		if not s or off(s[1], s[2]) or not hidden(s[1], s[2], people, FROM - 6) then continue end
		local way, long = Place.way(s[1], s[2], t.x, t.z)
		if not way or long > 260 then continue end
		self.x, self.z = s[1], s[2]
		self:enter("here", now)
		self.way, self.step, self.goal = way, 1, now + 2
		self.who, self.yaw, self.pitch, self.speed = t.id, toward(way[1][1] - s[1], way[1][2] - s[2]), 0, 0
		self.dir = self.yaw
		local r = self.random
		self.low, self.patience, self.away, self.met = false, r:NextNumber(Familiar.PATIENCE[1], Familiar.PATIENCE[2]), 0, nil
		self.seen, self.chases, self.look, self.stroll, self.gloom, self.dark, self.stuck, self.at = 0, 0, 0, 0, 0, 0, 0, nil
		self.scared, self.cheer, self.calm, self.feared = 0, now + 30, 0, -math.huge
		self.queue, self.hers = {}, { low = t.low, torch = t.torch, lows = {}, torches = {}, since = now }
		self.swipe, self.rest, self.twitch, self.wind = nil, 0, now + 2, Pace.fresh()
		self.habit, self.seed, self.sloppy, self.lift, self.lets, self.sway = r:NextNumber(-0.17, 0.05), r:NextNumber(0, 900), 0, now + r:NextNumber(3, 8), 0, 0
		self.hand, self.busy, self.behind, self.uses = nil, nil, nil, now + r:NextNumber(18, 45)
		-- almost everybody has their light on in here
		self.bulb, self.flip = true, now + r:NextNumber(20, 45)
		self.torch = self.bulb
		self:fresh(now)
		-- it has just come in and doesn't know where it is
		self:set("stay", now, r:NextNumber(1, 2.6))
		return true
	end
	return false
end
-- not here any more
function Familiar:gone(now: number)
	if self.mode == "none" then return end
	self.hand, self.busy, self.behind = nil, nil, nil
	table.clear(self.used)
	self:enter("none", now)
	self.late = now
end

-- THE THUMBS.  A thumb on glass is anything but smooth.  It pushes, unevenly, and now and then it hesitates halfway; as often as not it leaves the glass while it still
-- moves, and then the picture stops dead.  It only reaches so far: to turn right round it has to be put down again twice.  It goes too far or not far enough, and comes back.
-- It draws an arc, so the picture goes up or down a little as well.  In between nothing moves at all, and then there is a nudge, for no reason.
local function stroke(r: any): { number }
	local n, sum = r:NextInteger(4, 8), 0
	local out = { 0 }
	local flick, waits = r:NextNumber(0, 1) < 0.55, r:NextNumber(0, 1) < 0.3 and r:NextInteger(2, n - 1) or 0
	for i = 1, n do
		sum += r:NextNumber(0.45, 1.55) * (i == 1 and 0.5 or i == waits and 0.05 or i == n and not flick and 0.25 or 1)
		table.insert(out, sum)
	end
	for i, v in out do out[i] = v / sum end
	return out
end
function Familiar:push_(now: number, dy: number, dp: number, long: number)
	local r = self.random
	self.swipe = { at = now, long = long, yaw = self.yaw, pitch = self.pitch, dy = dy, dp = dp, how = stroke(r), bow = r:NextNumber(-0.13, 0.05) * math.abs(dy) }
end
-- look there.  slack: how far off it may be
function Familiar:eyes(now: number, yaw: number, pitch: number, slack: number)
	local r, s = self.random, self.swipe
	if s then
		local u = math.clamp((now - s.at) / s.long, 0, 1)
		local f = u * (#s.how - 1)
		local i = math.min(math.floor(f), #s.how - 2)
		local k = s.how[i + 1] + (s.how[i + 2] - s.how[i + 1]) * (f - i)
		self.yaw, self.pitch = wrap(s.yaw + s.dy * k), math.clamp(s.pitch + s.dp * k + s.bow * math.sin(k * 2.2), -1.2, 1.2)
		-- lifted and put down again, or it waits to see whether that will do
		if u >= 1 then self.swipe, self.rest = nil, now + (s.pause or s.more and r:NextNumber(0.05, 0.15) or r:NextNumber(0.06, 0.42)) end
		return
	end
	-- nobody gets it into the middle of the picture, and nobody tries: somewhere near is good enough, and a moment later it is somewhere else
	if now > self.sloppy then
		self.sloppy = now + r:NextNumber(0.9, 4.2)
		local a = r:NextNumber(-1, 1)
		self.offy, self.offp = a * math.abs(a) * 0.3, self.habit + r:NextNumber(-0.08, 0.08)
	end
	if now < self.rest then return end
	local dy, dp = wrap(yaw + self.offy - self.yaw), pitch + self.offp - self.pitch
	if math.abs(dy) < slack and math.abs(dp) < slack * 1.5 then
		if now < self.twitch then return end
		self.twitch = now + r:NextNumber(0.7, 4.5)
		local side = r:NextNumber(0, 1) < 0.5 and -1 or 1
		if r:NextNumber(0, 1) < 0.24 then self:push_(now, side * r:NextNumber(0.45, 1.15), r:NextNumber(-0.14, 0.1), r:NextNumber(0.1, 0.2)) -- what was that
		else self:push_(now, side * r:NextNumber(0.03, 0.17), r:NextNumber(-0.06, 0.06), r:NextNumber(0.05, 0.13)) end
		return
	end
	local reach = r:NextNumber(0.75, 1.5)
	local go = math.clamp(dy * r:NextNumber(0.82, 1.17), -reach, reach)
	-- the further it has to go, the more often it goes too far, and has to come back a bit
	local past = math.abs(dy) > 0.55 and math.abs(dy) <= reach and r:NextNumber(0, 1) < 0.5
	if past then go = dy * r:NextNumber(1.1, 1.3) end
	-- most of them are quick; some take their time
	self:push_(now, go, dp * r:NextNumber(0.45, 1.05), r:NextNumber(0, 1) < 0.72 and 0.08 + 0.11 * math.abs(go) + r:NextNumber(0, 0.07) or 0.2 + 0.3 * math.abs(go) + r:NextNumber(0, 0.25))
	self.swipe.more = math.abs(dy) > reach
	if past then self.swipe.pause = r:NextNumber(0.03, 0.13) end
end
-- and the stick is all the way over or not at all.  run: it wants to run.  look: what it looks at meanwhile, if not where it goes.  false: it is there
function Familiar:go(now: number, dt: number, run: boolean, look: number?): boolean
	local r = self.random
	local way = self.way
	local p = way and way[self.step]
	while p and self.step < #(way :: any) and (p[1] - self.x) ^ 2 + (p[2] - self.z) ^ 2 < 1.7 * 1.7 do
		self.step += 1
		p = (way :: any)[self.step]
		-- now and then it turns too late, and runs into the wall
		if now > self.bumped and self.speed > 8 and p and math.abs(wrap(toward(p[1] - self.x, p[2] - self.z) - self.dir)) > 0.7 and r:NextNumber(0, 1) < 0.55 then
			self.ahead, self.bumped = now + r:NextNumber(0.25, 0.65), now + r:NextNumber(11, 32)
		end
	end
	if now < self.ahead then
		self:eyes(now, self.dir, 0, 0.5)
		self.speed += ((self.low and Pace.crouch or run and Pace.run or Pace.walk) - self.speed) * (1 - math.exp(-dt * 13))
		self.goal = math.max(self.goal, self.ahead + 0.1)
		return self:move(dt)
	end
	if not p or (p[1] - self.x) ^ 2 + (p[2] - self.z) ^ 2 < 1 then
		self:stand(dt)
		return false
	end
	-- you look where you are about to go, not at the next corner of some plan
	local left, lx, lz, i = 9, self.x, self.z, self.step
	while i <= #(way :: any) do
		local q = (way :: any)[i]
		local d = math.sqrt((q[1] - lx) ^ 2 + (q[2] - lz) ^ 2)
		if d >= left then
			lx, lz = lx + (q[1] - lx) / d * left, lz + (q[2] - lz) / d * left
			break
		end
		left, lx, lz, i = left - d, q[1], q[2], i + 1
	end
	if (lx - self.x) ^ 2 + (lz - self.z) ^ 2 < 9 then lx, lz = p[1], p[2] end
	self:eyes(now, look or toward(lx - self.x, lz - self.z), look and 0 or -0.02, look and 0.16 or 0.2)
	-- the thumb comes off the stick now and then, to get a better hold
	if now > self.lift then
		self.lift, self.lets = now + r:NextNumber(3.5, 13), now + r:NextNumber(0.1, run and 0.24 or 0.55)
	end
	if now < self.lets then
		self:stand(dt)
		return true
	end
	-- and it wanders about on it: a bit to the left, a bit to the right, more where there is room, hardly at all in front of a door
	local d = math.sqrt((p[1] - self.x) ^ 2 + (p[2] - self.z) ^ 2)
	local loose = math.clamp((d - 2) / 7, 0, 1)
	local stray = (0.62 * math.noise(now * 0.42, self.seed) + 0.3 * math.noise(now * 1.7, self.seed + 31)) * loose
	local want = toward(p[1] - self.x, p[2] - self.z) + stray
	-- you stand in its way: round you
	local ex, ez = self.px - self.x, self.pz - self.z
	local e = math.sqrt(ex * ex + ez * ez)
	if e < 7 and d > 2 then
		local a = wrap(toward(ex, ez) - want)
		if math.abs(a) < 1.1 then
			if math.abs(a) > 0.25 then self.round = a > 0 and -1 or 1 end
			want += self.round * (1.25 - math.abs(a) * 0.6) * math.clamp((7 - e) / 2.5, 0, 1)
		end
	end
	-- it isn't getting anywhere.  Past you on the other side then; and if there is no room there either, it stands there and looks at you until you move
	if (self.x - self.ax) ^ 2 + (self.z - self.az) ^ 2 > 1.2 * 1.2 then self.ax, self.az, self.shoved = self.x, self.z, 0 end
	self.shoved += self.speed > 3 and dt or 0
	if self.shoved > 0.55 then
		self.shoved = 0
		if e < 8 and now - self.jammed > 3 then
			self.jammed, self.round = now, -self.round
		else
			self.jammed = now
			self:set("stay", now, r:NextNumber(1.2, 3.2))
			self.you, self.look = e < 9, now + 1.4
			return true
		end
	end
	local err = wrap(want - self.dir)
	if self.speed < 1.5 then self.dir, err = self.dir + err, 0 end
	self.dir = wrap(self.dir + math.clamp(err, -11 * dt, 11 * dt))
	-- nobody runs sideways for long, and not without breath
	run = run and not self.low and math.abs(wrap(self.dir - self.yaw)) < 1.2
	local can = Pace.breathe(self.wind, dt, run, false)
	local speed = self.low and Pace.crouch or run and (can and Pace.run or Pace.jog) or Pace.walk * math.clamp(1.02 + 0.5 * math.noise(now * 0.5, self.seed + 77), 0.72, 1) -- not always all the way over
	self.speed += (speed * math.clamp(1.15 - math.abs(err) * 0.5, 0.35, 1) - self.speed) * (1 - math.exp(-dt * 13))
	return self:move(dt)
end
-- what it is going to do next
function Familiar:set(plan: string, now: number, long: number)
	if plan ~= self.plan then self.last = self.plan end
	self.plan, self.from, self.till = plan, now, now + long
	if plan ~= "use" then self.hand, self.busy = nil, nil end
	self.way, self.goal, self.going, self.stroll, self.look = nil, 0, false, 0, 0
	self.trip, self.tour, self.taps, self.sweep, self.tail, self.lone = "go", nil, {}, nil, 0, 0
	self.near, self.lag = self.random:NextNumber(NEAR[1], NEAR[2]), self.random:NextNumber(LAG[1], LAG[2])
end

-- a stretch of the way.  eyes: what it looks at meanwhile, if not where it goes.  now: it still has thumbs; without that its head turns like nobody's.  false: it is there
function Familiar:walk(dt: number, speed: number, rate: number, eyes: number?, now: number?): boolean
	local way = self.way
	local p = way and way[self.step]
	while p and self.step < #(way :: any) and (p[1] - self.x) ^ 2 + (p[2] - self.z) ^ 2 < 1.5 * 1.5 do
		self.step += 1
		p = (way :: any)[self.step]
	end
	local d = p and math.sqrt((p[1] - self.x) ^ 2 + (p[2] - self.z) ^ 2) or 0
	if not p or d < 0.9 then
		self:stand(dt)
		return false
	end
	local err = wrap(toward(p[1] - self.x, p[2] - self.z) - self.dir)
	if self.speed < 1.5 then self.dir, err = self.dir + err, 0 end -- from standing, off in any direction
	self.dir = wrap(self.dir + math.clamp(err * (1 - math.exp(-dt * rate * 1.3)), -rate * dt * 1.4, rate * dt * 1.4))
	local to = eyes or self.dir
	if now then
		self:eyes(now, to, -0.04, 0.14)
	else
		self.yaw = wrap(self.yaw + math.clamp(wrap(to - self.yaw) * (1 - math.exp(-dt * rate)), -rate * dt, rate * dt))
		self.pitch += (-0.04 - self.pitch) * (1 - math.exp(-dt * 3))
	end
	local want = speed * math.clamp(math.cos(err) * 1.2, 0.15, 1)
	self.speed += (want - self.speed) * (1 - math.exp(-dt * 7))
	return self:move(dt)
end
-- as fast as it goes, the way it goes.  Doors open in front of it
function Familiar:move(dt: number): boolean
	local sx, sz = -math.sin(self.dir), -math.cos(self.dir)
	local far = 2.6 + self.speed * 0.06
	local b = Place.gate(self.x, self.z, self.x + sx * far, self.z + sz * far)
	if b then
		Doors.set(b.door, (self.mode == "chase" and Doors.GONE or Doors.OPEN) * -Doors.side(b, self.x, self.z), 1)
		-- some people shut it again behind them
		if self.mode == "here" and self.scared == 0 and self.random:NextNumber(0, 1) < 0.45 then self.behind = b.door end
	end
	local ox, oz = self.x, self.z
	self.x, self.z = Place.dry(Place.push(self.x + sx * self.speed * dt, self.z + sz * self.speed * dt, Place.girth - 0.15))
	-- as far as it goes: it waits for you there
	if off(self.x, self.z) and not off(ox, oz) then
		self.x, self.z, self.speed = ox, oz, 0
		return true
	end
	-- caught on something: think again
	local moved = math.sqrt((self.x - ox) ^ 2 + (self.z - oz) ^ 2)
	self.stuck = moved < self.speed * dt * 0.3 and self.stuck + dt or 0
	if self.stuck > 0.6 then self.goal, self.stuck = 0, 0 end
	return true
end
function Familiar:stand(dt: number)
	self.speed = self.speed < 0.3 and 0 or self.speed * math.exp(-dt * 15)
	if self.speed > 0 then
		self.x, self.z = Place.dry(Place.push(self.x - math.sin(self.dir) * self.speed * dt, self.z - math.cos(self.dir) * self.speed * dt, Place.girth - 0.15))
	end
end
-- its head, turning there as if nothing held it: only once it has stopped pretending
function Familiar:face(dt: number, yaw: number, pitch: number, rate: number)
	self.yaw = wrap(self.yaw + wrap(yaw - self.yaw) * (1 - math.exp(-dt * rate)))
	self.pitch += (pitch - self.pitch) * (1 - math.exp(-dt * rate * 0.7))
end
function Familiar:to(x: number, z: number, now: number, every: number)
	if now < self.goal then return end
	self.goal = now + every
	local way = Place.way(self.x, self.z, x, z)
	self.way, self.step = way, 1
end

local function find(people: { Person }, id: number): Person?
	for _, p in people do if p.id == id then return p end end
	return nil
end
function Familiar:turn(p: Person, now: number)
	self.who, self.low, self.torch = p.id, false, false
	self.kx, self.kz, self.saw = p.x, p.z, now
	self.cut, self.blank, self.think, self.ran, self.rises, self.shut = 0, false, 0, 0, 0, nil
	Hunt.fresh(p.id)
	self.chases += 1
	self:enter("turn", now)
end

-- I come in peace: up and down, or the light on and off, as fast as a thumb can do it
-- or a few quick steps from one side to the other
function Familiar:wave(now: number, what: string)
	local r = self.random
	if #self.queue > 0 then return end
	local t, n = now, r:NextInteger(2, 5)
	local lit = self.torch
	if what == "low" or what == "both" then
		for i = 1, 2 * n do
			table.insert(self.queue, { at = t, low = i % 2 == 1 })
			t += r:NextNumber(0.11, 0.24)
		end
	end
	if what == "sway" then
		local side = r:NextNumber(0, 1) < 0.5 and -1 or 1
		for i = 1, n + 1 do
			table.insert(self.queue, { at = t, sway = i % 2 == 1 and side or -side })
			t += r:NextNumber(0.16, 0.34)
		end
		table.insert(self.queue, { at = t, sway = 0 })
	end
	if what == "torch" or what == "both" then
		for i = 1, 2 * r:NextInteger(2, 5) do
			table.insert(self.queue, { at = t, torch = (i % 2 == 1) ~= lit })
			t += r:NextNumber(0.09, 0.15)
		end
	end
	self.cheer = t + r:NextNumber(14, 34)
end
-- what you do with your knees and your light, and its answer
function Familiar:answer(now: number, t: Person, sees: boolean)
	local h, r = self.hers, self.random
	local function often(list: { number }): boolean
		table.insert(list, now)
		while list[1] and now - list[1] > TWICE do table.remove(list, 1) end
		return #list >= 3
	end
	-- nearly always the same back; now and then something else, and sometimes it only looks at you
	local function back(what: string)
		table.clear(self.queue)
		self.sway = 0
		local n = r:NextNumber(0, 1)
		if n < 0.84 then self:wave(now + r:NextNumber(0.3, 0.95), what)
		elseif n < 0.95 then self:wave(now + r:NextNumber(0.3, 0.95), ({ "both", "sway", what == "low" and "torch" or "low" })[r:NextInteger(1, 3)])
		else self.look, self.you, self.tip, self.cheer = now + 2.5, true, 0, now + 6 end
	end
	if t.low ~= h.low then
		h.low, h.since = t.low, now
		if often(h.lows) and sees then
			table.clear(h.lows)
			back("low")
		end
	end
	if t.torch ~= h.torch then
		h.torch = t.torch
		if often(h.torches) and sees then
			table.clear(h.torches)
			back("torch")
		elseif sees and #self.queue == 0 and self.lit >= DIM and r:NextNumber(0, 1) < 0.5 then
			self.bulb, self.flip = t.torch, now + r:NextNumber(12, 30)
		end
	end
	-- you stay down: so does it
	if #self.queue == 0 and self.met and now - h.since > 1 and t.low ~= self.low and (sees or not t.low) and self.trip ~= "see" then self.low = t.low end
	while self.queue[1] and now >= self.queue[1].at do
		local q = table.remove(self.queue, 1)
		if q.low ~= nil then self.low = q.low end
		if q.sway then self.sway = q.sway end
		if q.torch ~= nil then self.torch, self.gloom = q.torch, 0 end
	end
end

-- how bad this moment is for you: out of breath, alone, in the dark, with nowhere to go, and it right there
function Familiar:chance(t: Person, people: { Person }, d: number): number
	local alone, ways = 1, 0
	for _, p in people do
		if p.id ~= t.id and (p.x - t.x) ^ 2 + (p.z - t.z) ^ 2 < 80 * 80 then alone = 0 end
	end
	for i = 0, 7 do
		local a = i * math.pi / 4
		if Place.reach(t.x, t.z, math.sin(a), math.cos(a), 16) > 15 then ways += 1 end
	end
	return 1.2 * (t.tired or 0) + 0.7 * alone + ((t.lit or 1) < 0.3 and 0.5 or 0) + 0.8 * math.clamp((5 - ways) / 4, 0, 1) + 0.6 * math.clamp((26 - d) / 18, 0, 1) + (self.seen > 0.5 and 0.35 or 0)
end

-- still your friend
function Familiar:here(now: number, dt: number, people: { Person })
	local t = find(people, self.who)
	self.away = (not t or off(t.x, t.z)) and self.away + dt or 0
	if self.away > ALONE or not t and self.away > 3 then self:enter("leave", now) return end
	if not t then self:stand(dt) return end
	local r, he = self.random, self.threat
	self.px, self.pz = t.x, t.z
	local dx, dz = t.x - self.x, t.z - self.z
	local d = math.max(0.01, math.sqrt(dx * dx + dz * dz))
	local sees = d < 90 and sight(self, t)
	local watched = sees and math.abs(wrap(toward(-dx, -dz) - t.yaw)) < LOOKS
	self.seen = watched and self.seen + dt or 0
	local at = toward(dx, dz)

	-- Remainder.  He takes no notice of it at all, and that is the only thing it can't do anything about
	if he then
		self.feared = now
		local hx, hz = he.x - self.x, he.z - self.z
		local near = hx * hx + hz * hz < 75 * 75 and sight(self, he)
		if near or he.after == t.id then
			if self.scared == 0 then
				self.hand, self.busy, self.behind, self.sway = nil, nil, nil, 0
				self:set("with", now, 30)
				self.swipe = nil
			end
			self.scared, self.fled = self.scared + dt, now
		elseif now - (self.fled or 0) > 2.5 then
			self.scared = 0
		end
		if self.scared > 0 then
			table.clear(self.queue)
			self.low = t.low and he.after == 0 and self.scared > 1
			if self.scared < 0.22 then
				-- what is that
				self:stand(dt)
				self:eyes(now, toward(hx, hz), 0.1, 0.1)
				return
			end
			-- and now and then a look over its shoulder
			if now > self.glance then self.glance, self.glances = now + (self.glances and r:NextNumber(1.3, 2.6) or 0.45), not self.glances end
			local eyes = self.glances and near and toward(hx, hz) or nil
			self.wind.left, self.wind.dry = math.max(self.wind.left, 0.2), false
			if t.speed > 6 or he.after == t.id and d > 9 then
				-- with you, half a step to the side
				local v = math.max(0.01, t.speed)
				local ux, uz = (t.vx or 0) / v, (t.vz or 0) / v
				local x, z = t.x + ux * 5 - uz * 4 * self.side, t.z + uz * 5 + ux * 4 * self.side
				if t.speed < 6 or not Place.walks(t.x, t.z, x, z) then x, z = t.x, t.z end
				self.goal, self.stroll = math.min(self.goal, now + 0.25), 0
				self:to(x, z, now, 0.25)
				self:walk(dt, math.clamp(t.speed + (d - 5) * 0.7, d > 9 and Pace.run or Pace.walk, Pace.run + Pace.RUSH), 9, eyes, now)
			else
				-- you just stand there: away from him, and it wants you to come
				if now > self.stroll then
					local best, pick = -math.huge, nil
					local list = Place.around(t.x, t.z, 6, 40)
					for _ = 1, 16 do
						local s = list[r:NextInteger(1, math.max(1, #list))]
						if not s or off(s[1], s[2]) then continue end
						local score = math.sqrt((s[1] - he.x) ^ 2 + (s[2] - he.z) ^ 2) + (Place.clear(s[1], s[2], he.x, he.z) and 0 or 30)
						if score > best then best, pick = score, s end
					end
					if pick then
						self.goal, self.stroll = 0, now + 3
						self:to(pick[1], pick[2], now, 99)
					end
				end
				if not self:go(now, dt, true, eyes) then
					self:eyes(now, at, 0, 0.1)
					if sees and now > self.cheer - 12 then self:wave(now, "torch") end
					self:answer(now, t, sees)
				end
			end
			return
		end
	else
		self.scared = 0
	end

	if self.met and d < 80 then self.patience -= dt end
	if self.patience < -120 then self:enter("leave", now) return end
	-- it has had enough, and this is a bad moment for you: it comes up to you
	if self.plan ~= "come" and not t.nook and not he and now - self.feared > AFTER and sees and d < 34 and self.patience < 0 and #self.queue == 0 and now > self.calm then
		self.calm = now + 0.4
		if self:chance(t, people, d) > WORST * (1 + self.patience / LESS) then
			self:set("come", now, 15)
			self.near = math.clamp(d * 0.6, 5, r:NextNumber(8, 12))
		end
	end

	if self:afk(now, dt, self.met and not he and #self.queue == 0 and self.plan ~= "come" and self.plan ~= "use" and d < 60) then return end
	self:answer(now, t, sees)
	self:lamp(now, dt)
	if self:startled(now, dt) then return end
	if self.met and self.plan ~= "come" and #self.queue == 0 and self:dazzled(now, dt, t, at, d, watched) then return end

	-- hello
	if not self.met and sees and d < 22 then
		self.met = now
		self:set("stay", now, r:NextNumber(2.4, 3.6))
		self:wave(now + 0.5, "both")
	end
	-- two people can't stand in the same place: it makes room
	if d < ROOM then
		local x, z = Place.dry(Place.push(t.x - dx / d * ROOM, t.z - dz / d * ROOM, Place.girth - 0.15))
		local far = math.sqrt((x - self.x) ^ 2 + (z - self.z) ^ 2)
		local k = math.min(1, 15 * dt / math.max(0.01, far))
		self.x, self.z = self.x + (x - self.x) * k, self.z + (z - self.z) * k
	end
	if #self.queue > 0 then
		-- this is for you
		if self.sway ~= 0 then
			self.dir = wrap(self.yaw - self.sway * math.pi / 2)
			self.speed += (Pace.walk - self.speed) * (1 - math.exp(-dt * 13))
			self:move(dt)
		else
			self:stand(dt)
		end
		self:eyes(now, at, 0, 0.1)
		return
	end
	self.sway = 0
	-- the door behind it
	if self.behind then
		local b = Doors.get(self.behind)
		local cx, cz = 0, 0
		if b then cx, cz = Doors.at(b) end
		local far = math.sqrt((cx - self.x) ^ 2 + (cz - self.z) ^ 2)
		if not b or far > 11 or math.abs(b.state) ~= Doors.OPEN then self.behind = nil
		elseif far > 3.4 then
			local free = true
			for _, q in people do if (q.x - cx) ^ 2 + (q.z - cz) ^ 2 < 14 * 14 and q.id == t.id and not sees or (q.x - cx) ^ 2 + (q.z - cz) ^ 2 < 3 * 3 then free = false end end
			-- never in your face
			if free then Doors.set(self.behind, Doors.SHUT, 1) end
			self.behind = nil
		end
	end

	local plan = self.plan
	-- you come along while it is off on its own: then it goes on, and you are with it (Antics)
	local v_ = math.max(0.1, t.speed)
	self.tail = t.speed > 3 and self.speed > 3 and sees and d < 32 and ((t.vx or 0) * -dx + (t.vz or 0) * -dz) / (v_ * d) > 0.6 and self.tail + dt or math.max(0, self.tail - dt)
	if (plan == "roam" or plan == "look") and self.met and self.tail > 1.1 and self.way then
		local way, step, hurry = self.way, self.step, self.hurry
		self:set("lead", now, 60)
		self.way, self.step, self.hurry, self.peek = way, step, hurry, now + r:NextNumber(0.4, 1.6)
		self.tour = { x = way[#way][1], z = way[#way][2], way = way }
		plan = "lead"
	end
	if plan == "come" then
		-- up to you, and best of all so that you walk towards it: while you walk it gets ahead of you first.  Then its light goes out
		local v = math.max(0.01, t.speed)
		local ux, uz = (t.vx or 0) / v, (t.vz or 0) / v
		local away = (ux * dx + uz * dz) / d * t.speed
		local there = d <= self.near and sees
		if not sees and now - self.from > 9 or now > self.till and not there then
			self:set("with", now, 8)
			self.calm = now + 6
		elseif there and away < 1.5 and (self.seen > 0.3 or self.patience < -60) then
			self.low, self.torch = false, false
			self.close, self.leaves, self.holds = d, 0, r:NextNumber(HOLDS[1], HOLDS[2])
			self.swipe = nil
			self:enter("stare", now)
		elseif t.speed > 3 and away > -2 then
			-- past you, where there is room for it.  Until then it trots along
			local far = Place.reach(t.x, t.z, ux, uz, 22) - 2.5
			self.goal = math.min(self.goal, now + 0.3)
			if far > 11 then
				local x, z = t.x + ux * far - uz * 3.4 * self.side, t.z + uz * far + ux * 3.4 * self.side
				if not Place.walks(t.x, t.z, x, z) then x, z = t.x + ux * far, t.z + uz * far end
				self:to(x, z, now, 0.3)
				self:go(now, dt, true)
			elseif d < 6 then
				self:stand(dt)
				self:eyes(now, at, 0, 0.12)
			else
				self:to(t.x, t.z, now, 0.3)
				self:go(now, dt, d > 15)
			end
		elseif there then
			self:stand(dt)
			self:eyes(now, at, 0, 0.06)
		else
			self.goal = math.min(self.goal, now + 0.3)
			self:to(t.x, t.z, now, 0.3)
			self:go(now, dt, d > 26, at)
		end
		return
	end
	-- something to do something with
	if plan == "use" then
		local h = self.hand
		if not h or now > self.till or d > 60 then self.hand, self.busy, self.till = nil, nil, 0
		elseif self.busy then
			self:stand(dt)
			self:eyes(now, h.yaw, h.pitch, 0.12)
			if now > self.busy then
				table.insert(self.used, h)
				self.hand, self.busy = nil, nil
				self:set("stay", now, r:NextNumber(0.8, 2.5))
			end
			return
		elseif not self:go(now, dt, h.what == "breaker") then
			local near = (h.x - self.x) ^ 2 + (h.z - self.z) ^ 2 < 7 * 7
			self.busy = near and now + (h.what == "breaker" and 3.2 or r:NextNumber(0.3, 0.9)) or nil
			if not near then self.hand, self.till = nil, 0 end
			return
		else return end
	elseif self.things and self.met and now > self.uses and self.patience > 6 and d < 40 then
		self.uses = now + 2.5
		for _, h in self.things(self.x, self.z) do
			if (h.what == "drink" and r:NextNumber(0, 1) < 0.5) or off(h.x, h.z) then continue end
			local way, long = Place.way(self.x, self.z, h.x, h.z)
			if way and long < 75 then
				self:set("use", now, 16)
				self.hand, self.busy, self.way, self.step = h, nil, way, 1
				self.uses = now + r:NextNumber(USES[1], USES[2])
				return
			end
		end
	end
	local moving = t.speed > 3
	if now > self.till or plan ~= "with" and (d > 75 or not self.met and plan ~= "stay") then
		self:next(now, t, d, moving)
		plan = self.plan
	end
	if plan == "with" then self:with(now, dt, t, d, at, sees, moving)
	elseif plan == "lead" then self:lead(now, dt, t, d, at, sees, moving)
	elseif plan == "dead" then self:stray(now, dt)
	elseif plan == "stay" then self:stop(now, dt, t, at)
	elseif not self:go(now, dt, self.hurry) then
		-- it is where it wanted to be
		if plan == "circle" then self.till = 0 return end
		self:stop(now, dt, t, at)
		if self.till > now + 20 then self.till = now + (plan == "look" and r:NextNumber(1.4, 3.6) or r:NextNumber(1.2, 5)) end
	end
end

-- its light.  In the dark it has it on, like everybody; where there is light it can't make up its mind
function Familiar:lamp(now: number, dt: number)
	local r = self.random
	if now > self.dark then self.dark, self.lit = now + 0.4, Power.level(self.x, self.z) end
	if now > self.flip then
		self.bulb = not self.bulb
		self.flip = now + (self.bulb and r:NextNumber(18, 45) or r:NextNumber(5, 12))
	end
	if #self.queue > 0 then return end
	local want = self.bulb or self.lit < DIM
	if want == self.torch then
		self.gloom, self.slow = 0, r:NextNumber(0.3, 1.3)
	else
		self.gloom += dt
		if self.gloom > self.slow then self.torch = want end
	end
end

local PLANS = { "with", "roam", "look", "stay", "circle", "lead", "dead" }
-- WHAT NOW.  Nobody walks behind you all the time
function Familiar:next(now: number, t: Person, d: number, moving: boolean)
	local r = self.random
	if not self.met or d > 48 or self.plan ~= "with" and moving and d > 26 then
		self:set("with", now, r:NextNumber(7, 15))
		return
	end
	local list = (moving and { with = 3.2, roam = 1.5, look = 1.3, stay = 1.1, circle = 0, lead = 2.4, dead = 0.9 }
		or { with = 1, roam = 1.8, look = 1.8, stay = 1.6, circle = d < 15 and 0.8 or 0, lead = 2.4, dead = 1.1 }) :: { [string]: number }
	if d > 30 then list.lead = 0 end
	list[self.plan] = 0
	if self.last ~= "with" and list[self.last] then list[self.last] *= 0.4 end
	local sum = 0
	for _, n in PLANS do sum += list[n] end
	local pick, n = "with", r:NextNumber(0, sum)
	for _, k in PLANS do
		n -= list[k]
		if n <= 0 then pick = k break end
	end
	local way: { { number } }? = nil
	if pick == "roam" then
		-- off on its own, somewhere you can't see it best of all
		local spots, best = Place.around(self.x, self.z, 20, 62), -math.huge
		for _ = 1, 10 do
			local s = spots[r:NextInteger(1, math.max(1, #spots))]
			if not s or off(s[1], s[2]) then continue end
			local far = math.sqrt((s[1] - t.x) ^ 2 + (s[2] - t.z) ^ 2)
			if far > 70 then continue end
			local score = (Place.clear(s[1], s[2], t.x, t.z) and 0 or 1.2) + r:NextNumber(0, 1)
			if score > best then
				local w, long = Place.way(self.x, self.z, s[1], s[2])
				if w and long < 110 then best, way = score, w end
			end
		end
	elseif pick == "look" then
		-- a wall, a corner, whatever is there
		for _ = 1, 9 do
			local a = r:NextNumber(0, 2 * math.pi)
			local far = Place.reach(self.x, self.z, math.sin(a), math.cos(a), 24)
			local x, z = self.x + math.sin(a) * (far - 2.8), self.z + math.cos(a) * (far - 2.8)
			if far > 7 and far < 23 and not off(x, z) and Place.walks(self.x, self.z, x, z) then
				way, self.gaze, self.you = { { x, z } }, toward(math.sin(a), math.cos(a)), false
				break
			end
		end
	elseif pick == "dead" then way = self:pocket()
	elseif pick == "lead" then
		self:set("lead", now, 60)
		self.hurry = moving
		return
	elseif pick == "circle" then
		-- round you, because it can
		local a0, radius, turn = math.atan2(self.x - t.x, self.z - t.z), r:NextNumber(4.6, 6.5), r:NextNumber(0, 1) < 0.5 and -1 or 1
		local w, x, z = {}, self.x, self.z
		for i = 1, r:NextInteger(7, 13) do
			local a = a0 + turn * i * 0.75
			local nx, nz = t.x + math.sin(a) * radius, t.z + math.cos(a) * radius
			if off(nx, nz) or not Place.walks(x, z, nx, nz) then break end
			table.insert(w, { nx, nz })
			x, z = nx, nz
		end
		if #w > 5 then way = w end
	end
	if pick == "with" then
		self:set("with", now, moving and r:NextNumber(6, 16) or r:NextNumber(3, 7))
	elseif not way then
		self:set("stay", now, r:NextNumber(1.6, moving and 4 or 7))
	else
		local gaze = self.gaze
		self:set(pick, now, 32)
		self.way, self.step, self.hurry = way, 1, pick == "circle" or r:NextNumber(0, 1) < 0.35
		if pick == "look" then self.gaze, self.you, self.look, self.tip = gaze, false, now + 6, r:NextNumber(-0.2, 0.25) end
	end
end
-- along with you: behind you, next to you or a little ahead.  It lets you get away a bit, and then it runs to catch up
function Familiar:with(now: number, dt: number, t: Person, d: number, at: number, sees: boolean, moving: boolean)
	local r = self.random
	if self:lost(now, dt, t, d, sees) then return end
	local v = math.max(0.01, t.speed)
	local x, z, near = t.x, t.z, self.near
	if t.nook then
		-- in there is only room for one.  It stands at the hole and looks in
		local q = t.nook.door_
		x, z, near = q[1] + q[3] * 3.2, q[2] + q[4] * 3.2, 1.2
	elseif moving and self.role ~= "behind" and sees then
		local ux, uz = (t.vx or 0) / v, (t.vz or 0) / v
		local a, b = 3, 5.2 * self.side
		if self.role == "ahead" then a, b = 13, 1.5 * self.side end
		local px, pz = t.x + ux * a - uz * b, t.z + uz * a + ux * b
		if Place.walks(t.x, t.z, px, pz) then x, z, near = px, pz, 2.2 end
	end
	local far = math.sqrt((x - self.x) ^ 2 + (z - self.z) ^ 2)
	if self.going then
		if far < near and (sees or near < 3) then
			self.going = false
			self.near, self.lag = r:NextNumber(NEAR[1], NEAR[2]), r:NextNumber(LAG[1], LAG[2])
			local n = r:NextNumber(0, 1)
			self.role, self.side = n < 0.45 and "behind" or n < 0.8 and "beside" or "ahead", r:NextNumber(0, 1) < 0.5 and -1 or 1
		end
	elseif not sees or d > (moving and self.lag or self.near + 6) then
		self.going, self.goal, self.hurry = true, 0, false
	end
	if not self.going then
		self:stop(now, dt, t, at)
		return
	end
	if now > self.glance then
		self.glances = not self.glances
		self.glance = now + (self.glances and r:NextNumber(0.5, 1.3) or r:NextNumber(1.6, 5))
	end
	self:to(x, z, now, moving and 0.35 or 0.7)
	-- running is quicker, and nobody who plays this walks when they can run
	if far > 17 or t.speed > Pace.loud then self.hurry = true elseif far < near + 3 then self.hurry = false end
	self:go(now, dt, self.hurry, self.glances and sees and d < 26 and at or nil)
end
-- it stands there: looks at you, at what you are looking at, at anything, and now and then a step or two
function Familiar:stop(now: number, dt: number, t: Person, at: number)
	local r = self.random
	local dx, dz = t.x - self.x, t.z - self.z
	if self.met and now > self.cheer and dx * dx + dz * dz < 20 * 20 and sight(self, t) then
		self:wave(now, ({ "low", "torch", "both", "sway" })[r:NextInteger(1, 4)])
		return
	end
	if self:taps_(now, dt) then
		self:eyes(now, self.you and at or self.gaze, self.tip, 0.14)
		return
	end
	if now > self.look then
		self.look = now + r:NextNumber(0.6, 2.7)
		if self.met and not t.nook and r:NextNumber(0, 1) < 0.16 then self:wiggle(now) end
		local n = r:NextNumber(0, 1)
		self.you = n < 0.4
		self.gaze = n < 0.6 and t.yaw or self.yaw + r:NextNumber(-2, 2)
		self.tip = self.you and r:NextNumber(-0.05, 0.08) or r:NextNumber(-0.3, 0.3)
	end
	if self.stroll < 0 then
		if not self:go(now, dt, false, self.you and at or nil) then self.stroll, self.way = now + r:NextNumber(1.5, 6), nil end
		return
	end
	self:eyes(now, self.you and at or self.gaze, self.tip, 0.1)
	if self.stroll == 0 then self.stroll = now + r:NextNumber(0.8, 4) end
	if now > self.stroll and self.plan ~= "look" then
		local a, far = r:NextNumber(0, 2 * math.pi), r:NextNumber(2, 7)
		local s = { self.x + math.sin(a) * far, self.z + math.cos(a) * far }
		self.stroll = now + 0.4
		if not off(s[1], s[2]) and Place.walks(self.x, self.z, s[1], s[2]) and (s[1] - t.x) ^ 2 + (s[2] - t.z) ^ 2 > 16 then self.way, self.step, self.stroll = { s }, 1, -1 end
		return
	end
	self:stand(dt)
end

-- THE STARE.  It doesn't fidget any more, its light is out, and its face stays on you
function Familiar:stare(now: number, dt: number, people: { Person })
	local t = find(people, self.who)
	if not t or off(t.x, t.z) then self:enter("leave", now) return end
	self:stand(dt)
	local dx, dz = t.x - self.x, t.z - self.z
	local d = math.max(0.01, math.sqrt(dx * dx + dz * dz))
	self:face(dt, toward(dx, dz), 0, 9)
	if self.threat then
		-- not with him about
		self.feared, self.patience = now, 12
		self:enter("here", now)
		self:set("with", now, 10)
		return
	end
	self.close = math.min(self.close, d)
	local away = ((t.vx or 0) * dx + (t.vz or 0) * dz) / d
	self.leaves = away > 2.5 and self.leaves + dt or 0
	-- you walk away from it
	local u = now - self.since
	if u > SEEN and (self.leaves > 0.1 or d > self.close + 1.6 or not sight(self, t)) or u > self.holds then self:turn(t, now) end
end

function Familiar:chase(now: number, dt: number, people: { Person })
	local t = find(people, self.who)
	if not t or off(t.x, t.z) then self:enter("leave", now) return end
	if t.nook then
		self:outside(now, dt, t, t.nook)
		return
	elseif self.shut then
		-- you come out, and it has to get up first
		if self.low then self.rises = now + 0.35 end
		self.shut, self.low, self.saw, self.cut, self.think = nil, false, now, 0, 0
	end
	self.ran += dt
	if self.ran > CHASE then self:enter("leave", now) return end
	if now < self.rises then
		self:stand(dt)
		self:face(dt, toward(t.x - self.x, t.z - self.z), 0, 9)
		return
	end
	local sees = sight(self, t)
	if sees then
		self.saw = now
		Hunt.watch(t.id, t.x, t.z, t.vx or 0, t.vz or 0, now)
	end
	local blind = now - self.saw
	if blind > THINKS then self:enter("leave", now) return end
	if blind < KNOWS then self.kx, self.kz, self.vx, self.vz, self.blank = t.x, t.z, t.vx or 0, t.vz or 0, false end
	local here = Ways.at(self.x, self.z)
	if self.cut ~= 0 and Ways.about(here, self.cut) < 5 then self.cut, self.think = 0, 0 end
	if now >= self.think then
		self.think = now + 0.16
		if blind < KNOWS then
			-- not where you are but where you will be: a moment ahead of you, or round the other side and there before you
			local d = math.sqrt((t.x - self.x) ^ 2 + (t.z - self.z) ^ 2)
			local ahead = math.clamp(d / 34, 0, 0.9)
			local x, z = t.x + self.vx * ahead, t.z + self.vz * ahead
			if d < 7 or not Place.walks(t.x, t.z, x, z) then x, z = t.x, t.z end
			if d < 13 or sees and d < 20 then self.cut = 0
			elseif Ways.known(Ways.at(t.x, t.z)) or d < 30 then self.cut = Hunt.plan(self, t.id, t.x, t.z, self.vx, self.vz, Tall.RUN, SOONER, 1, now, self.random, SURE) end
			if self.cut ~= 0 then x, z = Ways.x[self.cut], Ways.z[self.cut] end
			-- straight there if nothing is in between
			if Place.walks(self.x, self.z, x, z) then self.way, self.step = { { x, z } }, 1
			else
				self.goal = 0
				self:to(x, z, now, 0.16)
			end
		else
			-- out of sight.  It works out where you could have got to by now, and goes and looks there, the likeliest first (Mind)
			self.mind = self.mind or Mind.new(self.random, here)
			local mind = self.mind
			if not self.blank then
				self.blank, self.cut, self.muse = true, 0, now
				mind:fix(self.kx, self.kz, self.vx, self.vz, 4, here)
				mind:think(blind, here)
			end
			mind:think(now - self.muse, here)
			self.muse, self.think = now, now + 0.25
			mind:strike(here, function(m: number): boolean return m == here or Ways.about(here, m) < 120 and Ways.sees(here, m) end)
			local to = mind:best(here)
			self.goal = 0
			self:to(Ways.x[to], Ways.z[to], now, 0.25)
		end
	end
	if not self:walk(dt, Tall.RUN, 9) and blind > KNOWS then
		-- you aren't here
		self:face(dt, self.yaw + 1.6, 0, 2)
	end
end
-- YOU ARE IN A CRAWL SPACE, and it can't get in.  It comes to the hole, folds itself up and looks in, feels about, gets up again, walks up and down.  If you are still in there then, it is gone
function Familiar:outside(now: number, dt: number, t: Person, b: any)
	local r = self.random
	local d = b.door_
	if self.shut ~= b then
		self.shut, self.hid, self.waits, self.came = b, 0, r:NextNumber(HIDE[1], HIDE[2]), nil
		-- it saw you go in, or it has to think for a moment first
		self.act, self.acts = now - self.saw < KNOWS and "run" or "seek", now + r:NextNumber(1.5, 3.5)
		self.goal = 0
	end
	self.hid += dt
	if self.came and now - self.came > STAYS and self.hid > self.waits or self.hid > self.waits + 9 then self:gone(now) return end
	local fx, fz = d[1] + d[3] * 2.7, d[2] + d[4] * 2.7
	local inward = toward(-d[3], -d[4])
	local act = self.act
	if act == "seek" and now < self.acts then
		self:stand(dt)
		self:face(dt, self.yaw + 1.3, 0, 1.6)
		return
	end
	if act == "run" or act == "seek" or act == "back" then
		self.low = false
		self:to(fx, fz, now, 0.5)
		local there = (fx - self.x) ^ 2 + (fz - self.z) ^ 2 < 1.1 * 1.1
		if not there and self:walk(dt, act == "run" and Tall.RUN or act == "seek" and 11 or 5.5, 9) then return end
		self:stand(dt)
		self:face(dt, inward, 0, 9)
		if (fx - self.x) ^ 2 + (fz - self.z) ^ 2 < 3.5 * 3.5 and math.abs(wrap(inward - self.yaw)) < 0.25 then
			self.came = self.came or now
			self.act, self.low, self.acts = "look", true, now + r:NextNumber(3.4, 5.6)
		end
		return
	end
	if act == "look" then
		-- right in front of the hole, its face in it
		self.x += (fx - self.x) * (1 - math.exp(-dt * 6))
		self.z += (fz - self.z) * (1 - math.exp(-dt * 6))
		self.speed = 0
		self:face(dt, inward, 0, 9)
		if now > self.acts then self.act, self.low, self.acts = "up", false, now + r:NextNumber(1, 2.2) end
		return
	end
	if act == "up" then
		self:stand(dt)
		if now > self.acts then
			-- up and down in front of it: all you see is its legs
			self.act, self.side_ = "pace", r:NextNumber(0, 1) < 0.5 and -1 or 1
			local way, x, z = {}, fx, fz
			for _ = 1, 3 do
				local far = r:NextNumber(3.5, 6.5) * self.side_
				local nx, nz = fx + d[4] * far + d[3] * 0.6, fz + d[3] * far + d[4] * 0.6
				self.side_ = -self.side_
				if Place.walks(x, z, nx, nz) then
					table.insert(way, { nx, nz })
					x, z = nx, nz
				end
			end
			self.way, self.step = #way > 0 and way or nil, 1
		end
		return
	end
	-- pace
	if not self.way or not self:walk(dt, 6.5, 6) then self.act, self.goal = "back", 0 end
end
-- it has reached them.  x, z, yaw: where it stands now (Tall.spot)
function Familiar:catch(t: { x: number, z: number, id: number }, x: number, z: number, yaw: number, now: number)
	self.who, self.at = t.id, { px = t.x, pz = t.z, x = x, z = z, yaw = yaw }
	self.x, self.z, self.yaw, self.speed, self.pitch = x, z, yaw, 0, 0
	self:enter("catch", now)
end

-- as if nothing had happened
function Familiar:leave(now: number, dt: number, people: { Person })
	local u = now - self.since
	if self.chases > 0 and u < Tall.BACK + 0.7 then self:stand(dt) return end
	if u > 4 and hidden(self.x, self.z, people, 30) or u > 60 then self:gone(now) return end
	if self.goal == 0 or not self.way or self.step >= #self.way and (self.way[#self.way][1] - self.x) ^ 2 + (self.way[#self.way][2] - self.z) ^ 2 < 2 then
		-- somewhere nobody can see
		local list, best, pick = Place.around(self.x, self.z, 24, 90), -math.huge, nil
		for _ = 1, 14 do
			local s = list[self.random:NextInteger(1, math.max(1, #list))]
			if not s or off(s[1], s[2]) then continue end
			local score = (hidden(s[1], s[2], people, 40) and 2 or 0) + self.random:NextNumber(0, 1)
			if score > best then best, pick = score, s end
		end
		if pick then
			self.goal = 0
			self:to(pick[1], pick[2], now, 999)
		end
	end
	self:lamp(now, dt)
	self:go(now, dt, u > 16)
end

-- once a frame.  he: Remainder, when he is anywhere
function Familiar:update(now: number, dt: number, people: { Person }, he: Threat?)
	self.threat = he
	local m = self.mode
	-- it gets to know the rooms round you before it needs them, a little at a time
	if m == "stare" or m == "turn" or m == "chase" or m == "here" and self.patience < 18 then
		local t = find(people, self.who)
		if t then Ways.warm(t.x, t.z, 0.0012, false, true) end
	end
	if m == "here" then self:here(now, dt, people)
	elseif m == "stare" then self:stare(now, dt, people)
	elseif m == "turn" then
		self:stand(dt)
		local t = find(people, self.who)
		if t then
			self:face(dt, toward(t.x - self.x, t.z - self.z), 0, 6)
			self.kx, self.kz, self.saw = t.x, t.z, now
		end
		if now - self.since > Tall.TURN then self:enter("chase", now) end
	elseif m == "chase" then self:chase(now, dt, people)
	elseif m == "catch" then
		-- it lets go of them, and then it isn't there any more
		if now - self.since > Tall.DONE then self:gone(now) end
	elseif m == "leave" then self:leave(now, dt, people)
	end
end
return Familiar
