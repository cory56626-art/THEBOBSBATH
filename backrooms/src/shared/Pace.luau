--!strict
-- how fast you go, in studs a second.  He gets his speed from his own strides (tools/pace.py)
local Pace = {
	walk = 12,
	run = 23,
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
return Pace
