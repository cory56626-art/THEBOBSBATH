--!strict
-- How much light every lamp gives.  In one place, so tests/light.luau can add them all up.
-- Measured from a recording on an iPad (30 December): inside its range a lamp hardly fades with distance, it lights a surface whichever way
-- that faces, and all but the nearest few shine straight through walls.  So a tall room does not need stronger lamps, only ones that reach the floor.
local Rooms = require(script.Parent.Rooms)

export type Glow = { y: number, power: number, range: number, color: { number }, far: number, deep: boolean? }
local Glow = {
	ambient = { 0.36, 0.42, 0.42 }, -- in the pool rooms, where no lamp reaches
	tile = { 215, 219, 215 }, -- what the picture of the tiles is on average: nearly white, so a little light goes a long way
}
local function of(_: any, l: any): Glow
	if not l.y then return { y = Rooms.height, power = 0.6, range = 30, color = { 1, 229 / 255, 146 / 255 }, far = 1 } end
	if l.deep then return { y = l.y, power = 0.35, range = 34, color = { 96 / 255, 226 / 255, 214 / 255 }, far = 1, deep = true } end
	return { y = l.y, power = 0.36, range = l.y + 12, color = { 230 / 255, 244 / 255, 240 / 255 }, far = l.y > 20 and 1.5 or 1 }
end
return setmetatable(Glow, { __call = of }) :: any
