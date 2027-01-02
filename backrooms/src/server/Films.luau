--!strict
-- Who has filmed what (shared Films): how many seconds of each of them everybody has on tape, what they have watched, and what is on in the office just now.
-- It is all worked out here, from where everybody is and which way they look.  A device is never asked what it has seen, so there is nothing to make up.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Facts = require(Shared:WaitForChild("Films"))
local Place = require(Shared:WaitForChild("Place"))
local Power = require(Shared:WaitForChild("Power"))
local Telly = require(Shared:WaitForChild("Telly"))
local Films = {}

type Book = { [string]: { sec: number, tape: boolean, known: boolean, caught: number } }
type One = { book: Book, read: boolean, due: number?, ready: boolean, hidden: { [string]: number }, saw: number }
export type Thing = { x: number, z: number, high: number, after: number? } -- one of them, where it is now: how high its chest is, and who it is after
local all: { [Player]: One } = {}
local store: any = nil
pcall(function() store = game:GetService("DataStoreService"):GetDataStore("BackroomsFilms") end)
local LATER = 20 -- seconds from something new to writing it down
-- how far off you still get one on tape
Films.FAR = { him = 170, still = 260, friend = 110 } :: { [string]: number }
Films.tell = function(_: Player, _: string?) end -- this one has something new to know.  And which tape is full now

local function blank(): Book
	local b: Book = {}
	for _, k in Facts.list do b[k] = { sec = 0, tape = false, known = false, caught = 0 } end
	return b
end
-- what was kept and what is new, put together: never less than either of them
local function both(a: Book, b: any): Book
	local out = blank()
	for _, k in Facts.list do
		local p, q = a[k], type(b) == "table" and type(b[k]) == "table" and b[k] or {}
		local function n(v: unknown): number return type(v) == "number" and v == v and math.clamp(v, 0, 99999) or 0 end
		out[k] = { sec = math.max(p.sec, n(q.sec)), tape = p.tape or q.tape == true, known = p.known or q.known == true, caught = math.max(p.caught, n(q.caught)) }
	end
	return out
end
function Films.open(p: Player)
	local one: One = { book = blank(), read = store == nil, due = nil, ready = false, hidden = {}, saw = 0 }
	all[p] = one
	if not store then return end
	task.spawn(function()
		for i = 1, 4 do
			local ok, kept = pcall(function() return store:GetAsync(tostring(p.UserId)) end)
			if all[p] ~= one then return end
			if ok then
				-- (the seconds since they came in go on top)
				local new = one.book
				one.book = both(blank(), kept)
				for _, k in Facts.list do
					one.book[k].sec += new[k].sec
					one.book[k].caught += new[k].caught
					one.book[k].tape = one.book[k].tape or new[k].tape
				end
				one.read = true
				Films.tell(p)
				return
			end
			task.wait(3 * i)
		end
	end)
end
-- only once what was there has been read: otherwise an hour without DataStore would wipe out everything they have
local function write(p: Player, one: One)
	one.due = nil
	if not store or not one.read then return end
	local id, book = tostring(p.UserId), one.book
	task.spawn(function()
		pcall(function()
			store:UpdateAsync(id, function(was) return both(book, was) end)
		end)
	end)
end
function Films.close(p: Player)
	local one = all[p]
	all[p] = nil
	if one and one.due then write(p, one) end
end
function Films.book(p: Player): Book?
	local one = all[p]
	return one and one.book
end
local function new(one: One, now: number) one.due = one.due or now + LATER end

-- so many seconds more of it.  hush: it isn't what it looks like, and nobody may find that out here.  It counts all the same, once it has shown itself (Films.shown)
function Films.add(p: Player, kind: string, dt: number, now: number, hush: boolean?)
	local one = all[p]
	if not one then return end
	if hush then
		one.hidden[kind] = (one.hidden[kind] or 0) + dt
		return
	end
	local b = one.book[kind]
	b.sec += dt
	new(one, now)
	if b.sec >= Facts.NEED and not b.tape then
		b.tape = true
		Films.tell(p, kind)
	end
end
function Films.shown(kind: string, now: number)
	for p, one in all do
		local s = one.hidden[kind]
		if s then
			one.hidden[kind] = nil
			Films.add(p, kind, s, now)
		end
	end
end
function Films.caught(p: Player, kind: string, now: number)
	local one = all[p]
	if not one then return end
	one.book[kind].caught += 1
	new(one, now)
end
-- the test menu: all of them at once
function Films.give(p: Player, now: number)
	local one = all[p]
	if not one then return end
	for _, k in Facts.list do
		local b = one.book[k]
		b.sec, b.tape = math.max(b.sec, Facts.NEED), true
	end
	new(one, now)
	Films.tell(p)
end

-- is it in this one's picture?  p: one of the people, as the server has them (Main)
local WIDE, CLOSE = math.rad(40), math.rad(58) -- how far from the middle of the picture, and close up
function Films.sees(p: any, t: Thing, far: number): boolean
	local dx, dz = t.x - p.x, t.z - p.z
	local d = math.sqrt(dx * dx + dz * dz)
	if d > far then return false end
	if d > 1.5 then
		local off = (math.atan2(-dx, -dz) - p.yaw + math.pi) % (2 * math.pi) - math.pi
		if math.abs(off) > (d < 9 and CLOSE or WIDE) then return false end
		if math.abs((p.pitch or 0) - math.atan2(t.high - 4.5, d)) > math.rad(38) then return false end
	end
	-- in the dark there is only what your flashlight reaches, or what is right in front of you
	if d > 12 and not (p.torch and d < 75) and Power.level(t.x, t.z) < 0.12 then return false end
	return Place.over(p.x, p.z, p.low and 2.8 or 4.5, t.x, t.z, t.high)
end
-- a few times a second.  things: the ones that are here just now, by their kind
function Films.roll(people: { any }, by: { [number]: Player }, things: { [string]: Thing }, hush: { [string]: boolean }, dt: number, now: number)
	for kind, t in things do
		for _, p in people do
			if t.after == p.id or Films.sees(p, t, Films.FAR[kind]) then Films.add(by[p.id], kind, dt, now, hush[kind]) end
		end
	end
end

-- THE TELEVISION.  What is on: which film, whose tape it is, and when it began
Films.on = nil :: { kind: string, who: Player, since: number, missed: { [Player]: number } }?
Films.said = "" -- the same, for every screen (an attribute of Net)
local function near(x: number, z: number): boolean
	local s = Telly.slot.Position
	return (s.X - x) ^ 2 + (s.Z - z) ^ 2 < (Telly.NEAR + 3) ^ 2
end
-- somebody puts a tape in.  seat: they sit in front of it, and somebody hands it to the recorder for them
function Films.play(p: Player, kind: unknown, x: number, z: number, seat: boolean, now: number): boolean
	local one = all[p]
	if not one or Films.on or type(kind) ~= "string" or not one.book[kind] or not one.book[kind].tape or not (seat or near(x, z)) or Power.out(Power.at(Telly.glass.Position.X, Telly.glass.Position.Z)) then return false end
	Films.on = { kind = kind, who = p, since = now, missed = {} }
	return true
end
function Films.stop(why: string)
	Films.on = nil
	Films.said = why
end
-- once a frame.  Says who has just seen all of one, and knows it from now on
function Films.step(now: number, dt: number, people: { any }, by: { [number]: Player }): { Player }
	for p, one in all do if one.due and now > one.due then write(p, one) end end
	local on = Films.on
	if not on then return {} end
	Films.said = string.format("%s|%.3f|%d", on.kind, on.since, on.who.UserId)
	local owner = false
	for _, p in people do
		local who = by[p.id]
		local watches = Telly.sees(p.x, p.z, p.yaw)
		if not watches then on.missed[who] = (on.missed[who] or math.max(0, now - dt - on.since)) + dt elseif not on.missed[who] then on.missed[who] = math.max(0, now - dt - on.since) end
		if who == on.who then
			local g = Telly.glass.Position
			owner = (p.x - g.X) ^ 2 + (p.z - g.Z) ^ 2 < (Telly.FAR + 12) ^ 2
		end
	end
	if not owner or Power.out(Power.at(Telly.glass.Position.X, Telly.glass.Position.Z)) then
		-- they have gone, or something has them, or the power has
		Films.stop("")
		return {}
	end
	if now - on.since < Facts.long(on.kind) then return {} end
	-- everybody who has this tape and has watched all of it
	local out = {}
	for _, p in people do
		local who = by[p.id]
		local one = all[who]
		local b = one and one.book[on.kind]
		if b and b.tape and not b.known and (on.missed[who] or math.huge) <= Facts.SLACK then
			b.known = true
			write(who, one)
			table.insert(out, who)
		end
	end
	Films.stop("")
	return out
end
return Films
