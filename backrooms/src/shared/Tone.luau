--!strict
-- What colour a picture is when you look at all of it at once, and somebody may have painted it (tint).
-- A picture stuck on a part lies exactly as high as the part itself.  Far from the middle of the map an iPad can't always tell which of the two is in front, and then the part shows
-- through, in squares.  Whatever has a picture on it is that picture's colour underneath, so there is nothing to see when it does.
local AVERAGE: { [string]: { number } } = {
	carpet = { 127, 113, 80 }, mustard = { 188, 164, 86 }, beige = { 156, 131, 98 }, asphalt = { 83, 82, 80 }, concrete = { 139, 129, 117 }, turf = { 57, 70, 38 },
	ceiling = { 227, 221, 200 }, wall = { 197, 180, 121 }, olive = { 156, 150, 70 }, plaster = { 197, 186, 164 }, boards = { 172, 159, 139 }, wood = { 231, 227, 222 },
	cloth = { 225, 225, 225 }, felt = { 215, 215, 215 }, enamel = { 214, 211, 196 }, tile = { 216, 220, 216 }, mosaic = { 134, 189, 193 },
}
return function(picture: string, tint: Color3?): Color3
	local a = AVERAGE[picture]
	local c = Color3.fromRGB(a[1], a[2], a[3])
	return tint and Color3.new(c.R * tint.R, c.G * tint.G, c.B * tint.B) or c
end
