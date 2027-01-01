--!strict
-- What you walk on, anywhere in the building: "carpet" (wet), "dry" (the carpet of the office), "grass", "asphalt", "concrete", "tile", "ankle" or "waist" (how deep the water is)
local Pools = require(script.Parent.Pools)
local Street = require(script.Parent.Street)
local Office = require(script.Parent.Office)
local Ground = {}

-- the lawns in front of the house, from the corner of the yard (LAWN in tools/street_shapes.py)
local LAWNS: { { { number } } } = {
	{ { 0, 60 }, { 93.5, 60 }, { 92, 51 }, { 85, 42 }, { 72, 34.5 }, { 54, 29.5 }, { 34, 27 }, { 15, 26 }, { 0, 25.7 } },
	{ { 144, 0 }, { 101, 0 }, { 99.5, 8 }, { 101, 18 }, { 107, 27 }, { 118, 33.5 }, { 131, 36.5 }, { 144, 37 } },
	{ { 0, 0 }, { 46, 0 }, { 44.5, 5 }, { 37, 9.5 }, { 24, 12.3 }, { 10, 13.3 }, { 0, 13.5 } },
}
local function within(x: number, z: number, p: { { number } }): boolean
	local is = false
	local b = p[#p]
	for _, a in p do
		if (a[2] > z) ~= (b[2] > z) and x < (b[1] - a[1]) * (z - a[2]) / (b[2] - a[2]) + a[1] then is = not is end
		b = a
	end
	return is
end

function Ground.at(x: number, z: number): string
	local deep = Pools.floor(x, z)
	if deep then return deep < -2 and "waist" or deep < -1 and "ankle" or "tile" end
	local px, pz = x // 144, z // 144
	local floors = Street.floors(px, pz)
	if not floors then return Office.inside(x, z) and "dry" or "carpet" end
	local kind = "carpet"
	for _, f in floors do
		if x >= f[1] and z >= f[2] and x < f[3] and z < f[4] then kind = f[5] break end
	end
	if kind == "concrete" and Street.of(px, pz) == "yard" then
		local yard = Street.yard
		for _, lawn in LAWNS do
			if within(x - yard[1], z - yard[2], lawn) then return "grass" end
		end
	end
	return kind == "mustard" and "carpet" or kind
end
return Ground
