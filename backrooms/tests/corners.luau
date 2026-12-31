-- lune run tests/corners.luau SEED : he catches people pressed against a wall (even seeds) or among the fridges (odd ones), for 45 seconds.
-- Does he go through a wall on the way back to the camera, does he fit where he stands over it, does he jump?
local load = require("./load")
local Place, Kill = load("shared/Place"), load("shared/Kill")
local seed = tonumber(require("@lune/process").args[1] or "1")
math.randomseed(seed)
local heap = seed % 2 == 1
local n, squeezed, through, over, most, t0 = 0, 0, {}, 0, 0, os.clock()
local count = 0
while os.clock() - t0 < 45 do
	local px, pz = 5 + math.random() * 1430, 5 + math.random() * 1430
	if heap then px, pz = 600 + math.random() * 96, 800 + math.random() * 60 end
	if Place.wet(px, pz) or not Place.clear(px, pz, px, pz, 1) or Place.clear(px, pz, px, pz, 2.2) then continue end
	local a, d = math.random() * 6.283, 3 + math.random() * 5
	local hx, hz = Place.push(px + math.sin(a) * d, pz + math.cos(a) * d, 1.4)
	if not Place.clear(px, pz, hx, hz) then continue end
	local x, z, yaw = Place.face(px, pz, hx, hz, 0)
	local p = Kill.plan(x, z, yaw)
	n += 1
	if p.score < -5 then squeezed += 1 end
	local ox, oz, jump, hit = nil, nil, 0, nil
	for i = 0, math.floor((p.stomp + 0.7) * 60) do
		local u = i / 60
		local X, Z, _, clip = Kill.at(p, u)
		if ox then jump = math.max(jump, math.sqrt((X - ox) ^ 2 + (Z - oz) ^ 2)) end
		ox, oz = X, Z
		if i % 2 == 0 and not hit and not Place.clear(X, Z, X, Z, 0.02) then hit = clip end
	end
	most = math.max(most, jump)
	if jump > 0.65 then over += 1 end
	if hit then through[hit] = (through[hit] or 0) + 1 count += 1 end
end
print(string.format("%s: %d kills, the camera lies where you do %d times, goes through something %d times (%.2f%%), biggest step in a frame %.2f, over .65: %d", heap and "among the fridges" or "by a wall", n, squeezed, count, count / n * 100, most, over))
for k, v in through do print("   while he does:", k, v) end
assert(count / n < 0.015, "he goes through walls")
