-- How good is a photo? Shared by the client's viewfinder (live preview) and the server (which re-checks and saves).
-- Pure Luau: positions are numbers. look is the camera's unit look vector.
--   PhotoRules.rate(grid, place, cam, look, lit) -> stars 0..3, and a short reason
-- 1 star: in frame and in sight. 2: also at a good distance and fairly centred. 3: also well centred and lit.

local Rules = {}

local FRAME = math.rad(33) -- inside the frame
local GOOD = math.rad(20)
local CENTRED = math.rad(11)

export type Vec = { x: number, y: number, z: number }

function Rules.angle(cam: Vec, look: Vec, tx: number, ty: number, tz: number): (number, number)
	local dx, dy, dz = tx - cam.x, ty - cam.y, tz - cam.z
	local d = math.sqrt(dx * dx + dy * dy + dz * dz)
	if d < 1e-3 then
		return 0, 0
	end
	local cosA = (dx * look.x + dy * look.y + dz * look.z) / d
	return math.acos(math.clamp(cosA, -1, 1)), d
end

-- places that light themselves (or sit in a pool of their own light)
local SELF_LIT = { last_light = true, window = true, exit_sign = true, vending = true, cooler = true }

function Rules.rate(grid: any, place: any, cam: Vec, look: Vec, flashlight: boolean): (number, string)
	local ang, d = Rules.angle(cam, look, place.x, place.y, place.z)
	if ang > FRAME then
		return 0, "not in frame"
	end
	if d > place.maxD + 6 then
		return 0, "too far"
	end
	if not grid:los(cam.x, cam.z, place.x, place.z) then
		return 0, "something's in the way"
	end
	local stars = 1
	local reason = "in frame"
	local goodDist = d >= place.minD and d <= place.maxD
	if goodDist and ang <= GOOD then
		stars = 2
		reason = "nice shot"
		local lit = SELF_LIT[place.id] or not grid:darkAt(place.x, place.z) or (flashlight and d < 40)
		if ang <= CENTRED and (lit or not place.needLight) then
			stars = 3
			reason = "perfect"
		elseif ang <= CENTRED then
			reason = "too dark"
		else
			reason = "centre it"
		end
	elseif not goodDist then
		reason = if d < place.minD then "too close" else "get closer"
	else
		reason = "centre it"
	end
	return stars, reason
end

-- the best place a photo would capture, if any
function Rules.best(grid: any, cam: Vec, look: Vec, flashlight: boolean): (any?, number, string)
	local best, bestStars, bestReason, bestAng = nil, 0, "nothing interesting", math.huge
	for _, p in grid.places do
		local dx, dz = p.x - cam.x, p.z - cam.z
		if dx * dx + dz * dz < (p.maxD + 10) ^ 2 then
			local stars, reason = Rules.rate(grid, p, cam, look, flashlight)
			local ang = Rules.angle(cam, look, p.x, p.y, p.z)
			if stars > bestStars or (stars == bestStars and stars > 0 and ang < bestAng) then
				best, bestStars, bestReason, bestAng = p, stars, reason, ang
			end
		end
	end
	return best, bestStars, bestReason
end

-- is a body at (x, y, z) visible in this photo? (for entity sightings)
function Rules.sees(grid: any, cam: Vec, look: Vec, x: number, y: number, z: number, flashlight: boolean): boolean
	local ang, d = Rules.angle(cam, look, x, y, z)
	if ang > FRAME or d > 70 then
		return false
	end
	if grid:darkAt(x, z) and not (flashlight and d < 40) and d > 12 then
		return false
	end
	return grid:los(cam.x, cam.z, x, z)
end

return Rules
