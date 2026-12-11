-- What the Pacer has learned about one wanderer (and, merged together, about everyone). Saved between sessions.
-- Everything in here comes from things the Pacer saw or heard itself:
--   hide    where it found you again after losing you (a cabinet, a corner), and where it caught you
--   turn    which way you turn at a junction while it is chasing you (left / right / straight)
--   haunt   which rooms it keeps seeing you in
--   first   what you do when it spots you: run, or go straight for a cabinet
-- Keys are strings so the table saves to a DataStore as JSON. Pure Luau.

local Habits = {}
Habits.__index = Habits

Habits.VERSION = 1

function Habits.new(data: any?)
	local d = data
	if type(d) ~= "table" or d.v ~= Habits.VERSION then
		d = nil
	end
	return setmetatable({
		v = Habits.VERSION,
		hide = if d then d.hide or {} else {},
		turn = if d then d.turn or { l = 0, r = 0, s = 0 } else { l = 0, r = 0, s = 0 },
		haunt = if d then d.haunt or {} else {},
		first = if d then d.first or { run = 0, hide = 0 } else { run = 0, hide = 0 },
		sessions = if d then d.sessions or 0 else 0,
		caught = if d then d.caught or 0 else 0,
		escaped = if d then d.escaped or 0 else 0,
		dirty = false,
	}, Habits)
end

function Habits.data(self: any): any
	return {
		v = self.v, hide = self.hide, turn = self.turn, haunt = self.haunt, first = self.first,
		sessions = self.sessions, caught = self.caught, escaped = self.escaped,
	}
end

-- a new session: old habits count for a little less, so it keeps up when you change
function Habits.newSession(self: any, f: number)
	local function fade(t: { [string]: number })
		for k, v in t do
			local n = v * f
			t[k] = if n < 0.05 then nil else math.floor(n * 100 + 0.5) / 100
		end
	end
	fade(self.hide)
	fade(self.haunt)
	self.turn.l, self.turn.r, self.turn.s = self.turn.l * f, self.turn.r * f, self.turn.s * f
	self.first.run, self.first.hide = self.first.run * f, self.first.hide * f
	self.sessions += 1
	self.dirty = true
end

function Habits.recordHide(self: any, cell: number, w: number?)
	local k = tostring(cell)
	self.hide[k] = (self.hide[k] or 0) + (w or 1)
	self.dirty = true
end

function Habits.recordTurn(self: any, kind: string)
	self.turn[kind] = (self.turn[kind] or 0) + 1
	self.dirty = true
end

function Habits.recordHaunt(self: any, room: number, w: number)
	local k = tostring(room)
	self.haunt[k] = (self.haunt[k] or 0) + w
	self.dirty = true
end

function Habits.recordFirst(self: any, kind: string)
	self.first[kind] = (self.first[kind] or 0) + 1
	self.dirty = true
end

function Habits.hideCount(self: any, cell: number): number
	return self.hide[tostring(cell)] or 0
end

-- probabilities of turning left / right / going straight at a junction (with a little smoothing)
function Habits.turnOdds(self: any): (number, number, number)
	local l, r, s = self.turn.l + 1, self.turn.r + 1, self.turn.s + 1.5
	local t = l + r + s
	return l / t, r / t, s / t
end

-- how likely you are to go for a cabinet the moment you're seen
function Habits.hideFirstOdds(self: any): number
	return (self.first.hide + 0.5) / (self.first.hide + self.first.run + 1)
end

function Habits.favourite(self: any): (number?, number)
	local best, bv = nil, 0
	for k, v in self.hide do
		if v > bv then
			best, bv = tonumber(k), v
		end
	end
	return best, bv
end

-- adds another wanderer's habits into this one (for the shared "everyone" model)
function Habits.absorb(self: any, other: any, scale: number)
	for k, v in other.hide do
		self.hide[k] = (self.hide[k] or 0) + v * scale
	end
	for k, v in other.haunt do
		self.haunt[k] = (self.haunt[k] or 0) + v * scale
	end
	for _, k in { "l", "r", "s" } do
		self.turn[k] = (self.turn[k] or 0) + (other.turn[k] or 0) * scale
	end
	self.first.run += other.first.run * scale
	self.first.hide += other.first.hide * scale
	self.dirty = true
end

-- what was learned since `base` (a copy taken when the session started): only that goes into the shared record
function Habits.since(self: any, base: any): any
	local d = Habits.new()
	for k, v in self.hide do
		local n = v - (base.hide[k] or 0)
		if n > 0.01 then
			d.hide[k] = n
		end
	end
	for k, v in self.haunt do
		local n = v - (base.haunt[k] or 0)
		if n > 0.01 then
			d.haunt[k] = n
		end
	end
	for _, k in { "l", "r", "s" } do
		d.turn[k] = math.max(0, (self.turn[k] or 0) - (base.turn[k] or 0))
	end
	d.first.run = math.max(0, self.first.run - base.first.run)
	d.first.hide = math.max(0, self.first.hide - base.first.hide)
	return d
end

-- Where people tend to be, as a weight per cell for the belief map: favourite hiding places (and the cells
-- leading to them) and favourite rooms weigh more. `shared` is everyone's habits, counted for less.
function Habits.weights(self: any, grid: any, shared: any?): { [number]: number }
	local w: { [number]: number } = {}
	for _, i in grid.space do
		-- everyone in the Backrooms knows cabinets are where you hide
		w[i] = if grid.cabinetAt[i] then 2.5 else 1
	end
	local function addHide(h: any, scale: number)
		for k, v in h.hide do
			local c = tonumber(k)
			if c and w[c] then
				w[c] += 2.5 * v * scale
				local cx, cz = grid:xz(c)
				for dx = -2, 2 do
					for dz = -2, 2 do
						local n = grid:idx(cx + dx, cz + dz)
						if grid:inside(cx + dx, cz + dz) and w[n] and n ~= c then
							w[n] += 0.5 * v * scale / (1 + math.abs(dx) + math.abs(dz))
						end
					end
				end
			end
		end
	end
	local function addHaunt(h: any, scale: number)
		local maxv = 0
		for _, v in h.haunt do
			maxv = math.max(maxv, v)
		end
		if maxv <= 0 then
			return
		end
		for _, i in grid.space do
			local v = h.haunt[tostring(grid:roomOf(i))]
			if v then
				w[i] += 0.8 * scale * v / maxv
			end
		end
	end
	addHide(self, 1)
	addHaunt(self, 1)
	if shared then
		addHide(shared, 0.25)
		addHaunt(shared, 0.4)
	end
	return w
end

return Habits
