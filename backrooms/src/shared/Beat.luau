--!strict
-- His feet and his sound share one clock.  Every loop starts just after a step, so the first one lands a moment after he sets off.
local Clips = require(script.Parent.Clips)
local run, walk = require(script.Parent.Clips.run), require(script.Parent.Clips.walk)
local ends = { rest = require(script.Parent.Clips.rest), halt = require(script.Parent.Clips.halt) }

local Beat = {}

Beat.run = { length = Clips.runLength, steps = Clips.runSteps, last = Clips.runLast, dist = run.dist, hz = run.hz, lead = 7.75 / 8.102 * Clips.runLength, ramp = 0.4, stopFoot = 0 }
Beat.walk = { length = Clips.walkLength, steps = Clips.walkSteps, last = Clips.walkLast, dist = walk.dist, hz = walk.hz, lead = 7.62 / 8.558 * Clips.walkLength, ramp = 0.6, stopFoot = 1 }

-- where in the loop he is, t seconds after setting off
function Beat.at(kind: string, t: number): number
	local b = Beat[kind]
	return (t + b.lead) % b.length
end

-- which step has just landed, or is about to
function Beat.landing(kind: string, t: number): number
	local b = Beat[kind]
	local at, best, which = Beat.at(kind, t), math.huge, 1
	for i, s in b.steps do
		local off = math.abs((at - s + b.length / 2) % b.length - b.length / 2)
		if off < best then best, which = off, i end
	end
	return which
end

-- studs covered in one frame of time, t seconds after setting off
function Beat.covers(kind: string, t: number, dt: number): number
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
	return math.max(0, far(t + b.lead) - far(t + b.lead - dt)) * u * u * (3 - 2 * u)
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
function Beat.nextStop(kind: string, t: number): number
	local b = Beat[kind]
	for lap = math.floor((t + b.lead) / b.length), math.floor((t + b.lead) / b.length) + 1 do
		for i, s in b.steps do
			local when = lap * b.length + s - b.lead
			if i % 2 == b.stopFoot and when > t + 0.02 then return when end
		end
	end
	return t + 1
end

return Beat
