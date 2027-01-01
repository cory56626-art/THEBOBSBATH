--!strict
-- How much light every lamp gives.  In one place, so tests/light.luau can add them all up.
-- The lamps do nearly all of it.  The even light that comes from nowhere (ambient; for the yellow rooms it is in Mood) is only what you see by where no lamp reaches,
-- and it goes down with the lamps round you.  Until version 155 it was half of all the light there was, and the user found everything far too bright and nothing dark.
local Rooms = require(script.Parent.Rooms)

export type Glow = { y: number, power: number, range: number, color: { number }, far: number, deep: boolean?, cone: { number }?, round: boolean? }
local Glow = {
	ambient = { 0.51, 0.57, 0.57 }, -- in the pool rooms, where no lamp reaches
	tile = { 215, 219, 215 }, -- what the picture of the tiles is on average: nearly white, so a little light goes a long way
}
local function of(_: any, l: any): Glow
	if l.glow then return { y = l.y, power = l.glow.power, range = l.glow.range, color = l.glow.color, far = l.glow.far, round = l.glow.round } end -- in one of the places to find (Finds)
	if not l.y then return { y = Rooms.height, power = 0.42, range = 30, color = { 1, 0.955, 0.84 }, far = 1 } end
	if l.post then return { y = l.y, power = 1.55, range = 44, color = { 1, 0.965, 0.86 }, far = 3.4, cone = { 0.6, 0.9 } } end -- a street lamp: a round pool of light under it, and dark between them
	if l.lantern then return { y = l.y, power = 0.7, range = 15, color = { 1, 0.7, 0.36 }, far = 1.2, round = true } end
	if l.deep then return { y = l.y, power = 0.4, range = 34, color = { 96 / 255, 226 / 255, 214 / 255 }, far = 1, deep = true } end
	return { y = l.y, power = 0.23, range = l.y + 14, color = { 230 / 255, 244 / 255, 240 / 255 }, far = l.y > 20 and 1.5 or 1 }
end
return setmetatable(Glow, { __call = of }) :: any
