-- Watch one round in detail: every state change, with where the Pacer is, where the wanderer really is, and
-- where it thinks they are.  luau tests/trace.luau [runner|hider] [seed]
local H = require("./Harness")
local kind = (... and select(1, ...)) or "runner"
local args = { ... }
kind = args[1] or "runner"
H.setSeed(tonumber(args[2]) or 99)
local g = H.g
local function trace(t, e, brain, a)
	if e.kind == "heard" and e.kindN then
		return
	end
	local b = brain.body
	local d = H.dist(b.x, b.z, a.x, a.z)
	local bel = brain.beliefs[a.id]
	local peak = bel and bel:peak(3)
	local pd = -1
	if peak then
		local px, pz = g:centerIdx(peak)
		pd = H.dist(px, pz, a.x, a.z)
	end
	local extra = ""
	if e.kind == "state" then
		extra = e.from .. " -> " .. e.to
	elseif e.kind == "kill" then
		extra = e.reason.code
	elseif e.kind == "heard" then
		extra = e.kind == "heard" and ("noise " .. tostring(e.kind)) or ""
	end
	print(("%6.1f  %-8s %-22s pacer-wanderer %5.0f  belief-peak error %5.0f  stage %d  speed %4.1f  wanderer %s%s")
		:format(t, e.kind, extra, d, pd, brain.stage, b.speed, a.mode, if a.hidden then " (in cabinet)" else ""))
end
local res = H.series(kind, 1, true, nil, nil, function(t, e, brain, a)
	if e.kind ~= "heard" then
		trace(t, e, brain, a)
	end
end)
H.summary(kind, res)
