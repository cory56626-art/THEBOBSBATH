-- like trace.luau, for the habitual hider (same start, same cabinet every round); prints rounds 1-4
local H = require("./Harness")
local g = H.g
local homeStart = H.data.spawns[math.floor(#H.data.spawns / 2)]
local startIdx = g:idx(homeStart.x, homeStart.z)
local home
do
	local field = H.nav:field(g:centerIdx(startIdx))
	local bd = math.huge
	for _, c in H.data.cabinets do
		local d = field[c.idx]
		if d and d > 20 and d < bd then
			home, bd = c, d
		end
	end
end
H.setSeed(4242)
local round = 0
local res = H.series("hider", 4, true, home, startIdx, function(t, e, brain, a)
	if e.kind == "heard" and e.kind ~= "door" then
		return
	end
	local b = brain.body
	local d = H.dist(b.x, b.z, a.x, a.z)
	local bel = brain.beliefs[a.id]
	local pc = bel and bel:at(home.idx) or 0
	local extra = if e.kind == "state" then e.from .. " -> " .. e.to elseif e.kind == "kill" then e.reason.code else ""
	print(("%6.1f  %-8s %-20s dist %4.0f  p(home cab) %.3f  stage %d  wanderer %s%s"):format(t, e.kind, extra, d, pc,
		brain.stage, a.mode, if a.hidden then " (in cabinet)" else ""))
end)
H.summary("hider", res)
