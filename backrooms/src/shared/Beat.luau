--!strict
-- His feet and his sound share one clock.  Every loop starts just after a step, so the first one lands a moment after he sets off.
local Clips = require(script.Parent.Clips)
local run, walk, prowl = require(script.Parent.Clips.run), require(script.Parent.Clips.walk), require(script.Parent.Clips.prowl)
local ends = { rest = require(script.Parent.Clips.rest), halt = require(script.Parent.Clips.halt) }

local Beat = {}

-- rate: how fast the loop goes by.  He ran 25.2 studs a second as he was made; the user wanted 24.5, so all of it (where he is, his feet, their sound) goes that much slower.
-- Places in the loop (length, steps, lead, from) are counted in the loop's own time, everything else in seconds
Beat.FAST = 24.5
local RAN = run.dist[#run.dist] / Clips.runLength
Beat.run = { rate = Beat.FAST / RAN, length = Clips.runLength, steps = Clips.runSteps, last = Clips.runLast, dist = run.dist, hz = run.hz, lead = 7.75 / 8.102 * Clips.runLength, ramp = 0.4, stopFoot = 0 }
Beat.prowl = { rate = 1, length = Clips.prowlLength, steps = Clips.prowlSteps, last = Clips.runLast, dist = prowl.dist, hz = prowl.hz, lead = 7.75 / 8.102 * Clips.prowlLength, ramp = 0.45, stopFoot = 0 }
Beat.walk = { rate = 1, length = Clips.walkLength, steps = Clips.walkSteps, last = Clips.walkLast, dist = walk.dist, hz = walk.hz, lead = 7.62 / 8.558 * Clips.walkLength, ramp = 0.6, stopFoot = 1 }

-- where in the loop he is, t seconds after setting off.  from: how far round the loop he set off, if he was already running
function Beat.at(kind: string, t: number, from: number?): number
	local b = Beat[kind]
	return (t * b.rate + (from and from * b.length or b.lead)) % b.length
end

-- which step has just landed, or is about to
function Beat.landing(kind: string, t: number, from: number?): number
	local b = Beat[kind]
	local at, best, which = Beat.at(kind, t, from), math.huge, 1
	for i, s in b.steps do
		local off = math.abs((at - s + b.length / 2) % b.length - b.length / 2)
		if off < best then best, which = off, i end
	end
	return which
end

-- studs covered in one frame of time, t seconds after setting off.  pace: how fast he already was, 1 being this gait's own speed
function Beat.covers(kind: string, t: number, dt: number, from: number?, pace: number?): number
	local b = Beat[kind]
	local function far(s: number): number
		local n = #b.dist - 1
		local f = s * b.hz
		local whole = math.floor(f / n)
		f -= whole * n
		local i = math.min(math.floor(f), n - 1)
		return whole * b.dist[n + 1] + b.dist[i + 1] + (b.dist[i + 2] - b.dist[i + 1]) * (f - i)
	end
	local u = math.clamp(t / b.ramp, 0, 1)
	local lead, p = from and from * b.length or b.lead, pace or 0
	return math.max(0, far(t * b.rate + lead) - far((t - dt) * b.rate + lead)) * (p + (1 - p) * u * u * (3 - 2 * u))
end

-- the last bit he rolls forward after his final step, t seconds after it landed
function Beat.settles(kind: string, t: number, dt: number): number
	local c = ends[kind]
	local function far(s: number): number
		local f = math.clamp(s * c.hz, 0, #c.dist - 1)
		local i = math.min(math.floor(f), #c.dist - 2)
		return c.dist[i + 1] + (c.dist[i + 2] - c.dist[i + 1]) * (f - i)
	end
	return math.max(0, far(t) - far(t - dt))
end

-- the next moment (seconds after setting off) when the foot he can stop on comes down
function Beat.nextStop(kind: string, t: number, from: number?): number
	local b = Beat[kind]
	local lead = from and from * b.length or b.lead
	local now = math.floor((t * b.rate + lead) / b.length)
	for lap = now, now + 1 do
		for i, s in b.steps do
			local when = (lap * b.length + s - lead) / b.rate
			if i % 2 == b.stopFoot and when > t + 0.02 then return when end
		end
	end
	return t + 1
end

return Beat
