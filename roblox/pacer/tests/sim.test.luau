-- The Pacer against scripted wanderers, headless, on the real level. Checks that it hunts, that it plays fair,
-- and that it learns: a wanderer who always hides in the same cabinet should get found faster round after round.
--   LUAU=/path/to/luau tests/run.sh sim.test.luau
local H = require("./Harness")

local fails = 0
local function check(c: any, msg: string)
	if not c then
		fails += 1
		print("FAIL: " .. msg)
	end
end

local t0 = os.clock()
-- runners
local runners = H.series("runner", 6, true)
local _, _, wall1 = H.summary("runner", runners)
check(wall1 == 0, "never sees through walls")
local anyChase = 0
for _, s in runners do
	anyChase += s.chases
end
check(anyChase > 0, "it finds and chases runners")

-- the habit test: a hider who always starts in the same place and always hides in the same cabinet
local homeStart = H.data.spawns[math.floor(#H.data.spawns / 2)]
local startIdx = H.g:idx(homeStart.x, homeStart.z)
local home
do
	local field = H.nav:field(H.g:centerIdx(startIdx))
	local bd = math.huge
	for _, c in H.data.cabinets do
		local d = field[c.idx]
		if d and d > 20 and d < bd then
			home, bd = c, d
		end
	end
end
H.setSeed(4242)
local learned = H.series("hider", 8, true, home, startIdx)
H.setSeed(4242)
local fresh = H.series("hider", 8, false, home, startIdx)
local cl, tl, wall2 = H.summary("habitual hider (learning)", learned)
local cf, tf, wall3 = H.summary("habitual hider (no memory)", fresh)
check(wall2 == 0 and wall3 == 0, "never sees through walls (hiders)")
-- later rounds: learning should find them at least as often, and sooner
local lateL, lateF = 0, 0
for r = 4, 8 do
	lateL += learned[r].t
	lateF += fresh[r].t
end
print(("rounds 4-8: learning %.0fs avg vs no memory %.0fs avg"):format(lateL / 5, lateF / 5))
check(cl >= cf, "learning catches the habitual hider at least as often")
check(lateL <= lateF, "learning finds the habitual hider sooner in later rounds")
print(("sim took %.1f s"):format(os.clock() - t0))

if fails == 0 then
	print("ALL PASSED")
else
	print(fails .. " FAILED")
end
