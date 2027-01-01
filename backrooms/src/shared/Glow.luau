--!strict
-- How much light every lamp gives.  In one place, so tests/light.luau can add them all up.
-- The lamps do nearly all of it.  The even light that comes from nowhere (ambient; for the yellow rooms it is in Mood) is only what you see by where no lamp reaches,
-- and it goes down with the lamps round you.  Until version 155 it was half of all the light there was, and the user found everything far too bright and nothing dark.
local Rooms = require(script.Parent.Rooms)
local Pools = require(script.Parent.Pools)

export type Glow = { y: number, power: number, range: number, color: { number }, far: number, deep: boolean?, cone: { number }?, round: boolean?, aim: { number }?, off: { number }? }
local Glow = {
	tile = { 215, 219, 215 }, -- what the picture of the tiles is on average: nearly white, so a little light goes a long way
}
-- The pool rooms: what each kind of light (Pools) is like where no lamp reaches.  Until version 165 there was one for all of them, so bright that nothing threw a shadow and every room
-- looked the same.  mirror: how much the water mirrors the lamps of a ceiling (Mood), ripple: how clear the light off the water is on walls and ceilings, 0 all of it, 1 none
export type Kind = { ambient: { number }, fog: { number }, gone: number, mirror: number, contrast: number, ripple: number, tint: { number } }
Glow.kinds = {
	day = { ambient = { 0.215, 0.25, 0.27 }, fog = { 0.1, 0.13, 0.145 }, gone = 520, mirror = 0.16, contrast = 0.06, ripple = 0.72, tint = { 0.92, 1, 1 } },
	glow = { ambient = { 0.095, 0.185, 0.19 }, fog = { 0.012, 0.05, 0.055 }, gone = 300, mirror = 0.03, contrast = 0.08, ripple = 0.5, tint = { 0.5, 1, 0.94 } },
	amber = { ambient = { 0.2, 0.14, 0.085 }, fog = { 0.055, 0.03, 0.01 }, gone = 300, mirror = 0.03, contrast = 0.08, ripple = 0.5, tint = { 1, 0.68, 0.3 } },
	dim = { ambient = { 0.2, 0.205, 0.19 }, fog = { 0.07, 0.078, 0.072 }, gone = 360, mirror = 0.1, contrast = 0.07, ripple = 0.84, tint = { 1, 0.97, 0.88 } },
	dark = { ambient = { 0.085, 0.125, 0.13 }, fog = { 0.012, 0.03, 0.033 }, gone = 260, mirror = 0.02, contrast = 0.08, ripple = 0.7, tint = { 0.5, 1, 0.94 } },
} :: { [string]: Kind }
local SUN = Pools.sun
local LONG = math.sqrt(SUN[1] ^ 2 + SUN[2] ^ 2 + SUN[3] ^ 2)
Glow.water = { glow = { 0.3, 0.93, 0.86 }, amber = { 1, 0.56, 0.16 } } -- the lamps in the bottom of the pools
local function of(_: any, l: any): Glow
	if l.glow then return { y = l.y, power = l.glow.power, range = l.glow.range, color = l.glow.color, far = l.glow.far, round = l.glow.round } end -- in one of the places to find (Finds)
	if not l.y then return { y = Rooms.height, power = 0.42, range = 30, color = { 1, 0.955, 0.84 }, far = 1 } end
	if l.post then return { y = l.y, power = 1.55, range = 44, color = { 1, 0.965, 0.86 }, far = 3.4, cone = { 0.6, 0.9 } } end -- a street lamp: a round pool of light under it, and dark between them
	if l.lantern then return { y = l.y, power = 0.7, range = 15, color = { 1, 0.7, 0.36 }, far = 1.2, round = true } end
	if l.pool == "sun" then -- a hard edge: it shines past the rim of a hole, from above the ceiling
		return { y = l.y - SUN[2], power = 1.3, range = 60, color = { 1, 0.965, 0.89 }, far = 2, cone = { 0.9, 0.915 }, aim = { SUN[1] / LONG, SUN[2] / LONG, SUN[3] / LONG }, off = { -SUN[1], -SUN[3] } }
	elseif l.pool == "sky" then return { y = l.y, power = 0.2, range = l.y + 22, color = { 1, 0.97, 0.9 }, far = 1.5, round = true }
	elseif l.pool == "well" then return { y = l.y, power = 0.5, range = 34, color = Glow.water.glow, far = 1, round = true }
	elseif l.pool == "glow" or l.pool == "amber" then return { y = l.y + 0.3, power = 0.55, range = 33, color = Glow.water[l.pool], far = 1.2, round = true }
	elseif l.pool == "lamp" then return { y = l.y, power = 0.62, range = l.y + 22, color = { 1, 0.94, 0.82 }, far = l.y > 20 and 1.5 or 1 } end
	if l.deep then return { y = l.y, power = 0.4, range = 34, color = { 96 / 255, 226 / 255, 214 / 255 }, far = 1, deep = true } end
	error("a lamp nobody knows")
end
return setmetatable(Glow, { __call = of }) :: any
