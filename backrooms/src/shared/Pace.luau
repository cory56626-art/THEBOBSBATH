--!strict
-- how fast you go, in studs a second.  He gets his speed from his own strides (tools/pace.py)
local Pace = {
	walk = 12,
	run = 23,
	crouch = 6.2, -- on your knees
	jog = 16.5, -- all you have left when you have run yourself empty
	SPRINT = 12, -- seconds you can run flat out
	REST = 0.8, -- seconds until you begin to get it back
	REFILL = 8, -- and how long it takes to get all of it back
	ENOUGH = 0.3, -- once it is empty you can't run again before you have this much
	loud = 15, -- anybody faster than this is running: their own steps sound heavier
	RUSH = 5, -- adrenaline: this much faster than your run when he comes for you, which is faster than he is
	FULL = 3.5, -- for this many seconds
	FADES = 3, -- and then gone over this many
	AGAIN = 25, -- seconds until you have any again
}
-- how much of that you have, so many seconds after he saw you
function Pace.rush(since: number): number
	if since < 0 then return 0 end
	return Pace.RUSH * math.clamp(1 - (since - Pace.FULL) / Pace.FADES, 0, 1)
end
-- once a frame.  after: he is running after you.  The moment that starts, it kicks in
export type Fear = { at: number, after: boolean }
function Pace.calm(): Fear return { at = -99, after = false } end
function Pace.fear(f: Fear, now: number, after: boolean): number
	if after and not f.after and now - f.at > Pace.AGAIN then f.at = now end
	f.after = after
	return Pace.rush(now - f.at)
end
-- your breath.  left: 1 is all of it.  tired: 0 to 1, what it looks and sounds like
export type Wind = { left: number, rest: number, dry: boolean, tired: number }
function Pace.fresh(): Wind return { left = 1, rest = 0, dry = false, tired = 0 } end
-- once a frame.  running: you want to run and you are moving.  free: the adrenaline runs for you.  Says whether you can
function Pace.breathe(w: Wind, dt: number, running: boolean, free: boolean): boolean
	if running and not w.dry then
		w.rest = 0
		if not free then w.left = math.max(0, w.left - dt / Pace.SPRINT) end
		if w.left <= 0 then w.dry = true end
	elseif free and running then
		w.dry, w.rest = false, 0
		w.left = math.max(w.left, 0.05)
	else
		w.rest += dt
		if w.rest > Pace.REST then w.left = math.min(1, w.left + dt / Pace.REFILL * (running and 0.45 or 1)) end
		if w.left >= Pace.ENOUGH then w.dry = false end
	end
	local t = math.clamp((0.6 - w.left) / 0.5, 0, 1)
	local want = w.dry and 1 or t * t * (3 - 2 * t)
	w.tired += (want - w.tired) * (1 - math.exp(-dt * (want > w.tired and 1.6 or 0.4)))
	return not w.dry
end
return Pace
