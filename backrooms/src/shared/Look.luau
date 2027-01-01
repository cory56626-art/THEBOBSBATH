--!strict
-- Where his head is turned while he looks for you.  He has no ears and no nose, only eyes nobody can see, so his head is the one thing that tells you
-- what he can see: the server looks where this says, and every screen turns his head the same way.
local Look = {}
Look.SIDE = math.rad(96) -- how far to each side of his face he sees
Look.STANDS = 0.35 -- he finishes stopping before he starts to look round

-- how long he looks at one spot, how long it takes him to turn there, and how far round he goes (from, to), in degrees
local HOW: { [string]: { number } } = {
	done = { 1.3, 0.7, 40, 88 }, halt = { 0.82, 0.42, 58, 96 }, rest = { 1.15, 0.6, 50, 92 }, stand = { 1.5, 0.8, 30, 80 },
	prowl = { 0.74, 0.44, 18, 62 }, walk = { 1.55, 0.95, 16, 66 },
}

local function chance(a: number, b: number): number
	local s = math.sin(a * 127.1 + b * 311.7) * 43758.5453
	return s - math.floor(s)
end

-- radians to his left, t seconds into what he does.  count: which of his decisions this is, so no two looks round are the same
function Look.at(mode: string, t: number, count: number): number
	local h = HOW[mode]
	if not h then return 0 end
	if mode == "halt" or mode == "rest" or mode == "done" then t -= Look.STANDS end
	if t <= 0 then return 0 end
	local n = math.floor(t / h[1])
	local first = chance(count, 7) < 0.5 and 1 or -1
	local function spot(k: number): number
		if k < 0 then return 0 end
		-- one side, then the other; now and then the same side again, a little further
		local side = (k % 2 == 0 and first or -first) * (chance(count, k + 50) < 0.16 and -1 or 1)
		return side * math.rad(h[3] + (h[4] - h[3]) * chance(count, k + 20))
	end
	local w = math.clamp((t - n * h[1]) / h[2], 0, 1)
	w = w * w * w * (w * (w * 6 - 15) + 10)
	return spot(n - 1) + (spot(n) - spot(n - 1)) * w
end

return Look
