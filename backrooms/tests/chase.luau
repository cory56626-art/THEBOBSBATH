-- lune run tests/chase.luau [sprint] [plan] [log] : plays out long games with one runner of so-so skill and says how the chases go.
-- plan: hide = runs till he can't see them, then walks off quietly; runner = keeps running a few seconds longer; loop = the good player: keeps walls between them, and stops running the moment he can't be seen
local load = require("./load")
local Place, Brain, Ways, Roam = load("shared/Place"), load("server/Brain"), load("server/Ways"), load("server/Roam")
local function rng(seed)
	local s = seed
	local function n() s = (s * 1103515245 + 12345) % 2147483648; return s / 2147483648 end
	return { NextNumber = function(_, a, b) return a + (b - a) * n() end, NextInteger = function(_, a, b) return a + math.floor(n() * (b - a + 1)) end }
end
local Pace = load("shared/Pace")
local WALK, RUN = Pace.walk, tonumber(require("@lune/process").args[1] or Pace.run)
local plan = require("@lune/process").args[2] or "hide"
local OLD = require("@lune/process").env.RUSH == "0" -- without the adrenaline
do local r = tonumber(require("@lune/process").env.R or "") if r then Pace.RUSH = r end end
local rushed = -99
local BREATH = require("@lune/process").env.BREATH ~= "0" -- or you never run out of it
local wind, empty = Pace.fresh(), 0
local again, back, calm_, spent = 0, {}, 0, {}
local touched = false
local trail, looked, silly = {}, {}, {}
local lostAt, thinkCost, thinkMost = nil, 0, 0
local moves = 0
local caught, away, first, chases, stare, bumps, long = 0, 0, {}, 0, 0, 0, {}
local minutes = 0
local D0, fresh = 0, -1
local LOGIT = require("@lune/process").args[3] ~= nil
local PART = tonumber(require("@lune/process").env.PART or "0") -- 1 to 4: a quarter of the games, to run four at once
for game_ = PART > 0 and PART * 3 - 2 or 1, PART > 0 and PART * 3 or 12 do
	local R = rng(game_ * 77 + 3)
	local s = load.dry(function() return R:NextInteger(12, Place.squares - 13) end)
	local b = Brain.new(s[1], s[2], 0, 0, R)
	local roam = Roam.new(R)
	local me = { id = 1, x = 0, z = 0, speed = 0 }
	local way, step, replan, calm, react = nil, 1, 0, 0, nil
	local function wake()
		for _ = 1, 60 do
			local near_ = Place.around(b.x, b.z, 50, 90)
			local q = near_[R:NextInteger(1, #near_)]
			if not Place.clear(q[1], q[2], b.x, b.z) then me.x, me.z = q[1], q[2] break end
		end
		way = nil
	end
	wake()
	lostAt = nil
	local mode, born, runAt, dt = b.mode, 0, 0, 1 / 30
	local dead = nil :: number?
	rushed = -99 wind = Pace.fresh()
	for i = 1, 30 * 60 * 5 do
		local now = i * dt
		local ox, oz = b.x, b.z
		me.vx, me.vz = me.dx or 0, me.dz or 0
		local c0 = os.clock()
		if b.mode == "catch" then dead = now + 1.6 end -- the blue picture
		if dead and now >= dead then dead = nil wake() born = now b.who = 0 lostAt = nil end
		b:update(now, dead and {} or { me })
		local x_, z_ = b.x, b.z
		assert(not Place.wet(b.x, b.z), "he is in a pool room")
		if roam:step(b, now, dead and {} or { me }, 0.002) then
			-- in the game he leaves you in peace now.  This is about the chases, so he comes straight back
			local f = load.away(me)
			b:gone(f[1], f[2], now)
			roam:spare(1, now)
		end
		if b.x ~= x_ or b.z ~= z_ then ox, oz = b.x, b.z moves += 1 if #trail > 0 then table.clear(trail) end end
		c0 = os.clock() - c0
		thinkCost += c0 thinkMost = math.max(thinkMost, c0)
		spent[b.mode] = (spent[b.mode] or 0) + dt
		local moved = math.sqrt((b.x - ox) ^ 2 + (b.z - oz) ^ 2)
		-- walking in little circles looks stupid: much ground covered in 4 seconds, and nowhere further
		table.insert(trail, { b.x, b.z, moved, b.mode })
		if #trail > 120 then table.remove(trail, 1) end
		if i % 30 == 0 and #trail == 120 then
			local sum, same = 0, true
			for _, q in trail do sum += q[3] same = same and q[4] == trail[1][4] end
			if same and b.mode ~= "catch" and sum > 8 then
				looked[b.mode] = (looked[b.mode] or 0) + 1
				if math.sqrt((b.x - trail[1][1]) ^ 2 + (b.z - trail[1][2]) ^ 2) < sum * 0.22 then silly[b.mode] = (silly[b.mode] or 0) + 1 end
			end
		end
		assert(b.mode == "catch" or moved < 1.1, "he jumped " .. moved)
		assert(b.x == b.x and Place.clear(b.x, b.z, b.x, b.z, 0.6) or b.mode == "catch" or b.why == "done with you" and now - b.since < 0.75, -- (tests/ends.luau)
		 string.format("inside a wall: game %d, %.0f s, %s (%s) for %.2f s, from %.2f %.2f to %.2f %.2f, you are at %.2f %.2f, piece %d,%d", game_, now, b.mode, b.why, now - b.since, ox, oz, b.x, b.z, me.x, me.z, b.x // 144, b.z // 144))
		if b.mode ~= mode then
			if LOGIT and b.mode ~= "catch" and b.mode ~= "prowl" then print(string.format("   %.0f %s (%s), %.0f studs from me", now, b.mode, b.why, math.sqrt((me.x - b.x) ^ 2 + (me.z - b.z) ^ 2))) end
			if b.mode == "run" and now - rushed > Pace.AGAIN then rushed = now end
			if b.mode == "run" then if lostAt then table.insert(back, now - lostAt) lostAt = nil end chases += 1; runAt = now; D0 = math.sqrt((me.x - b.x) ^ 2 + (me.z - b.z) ^ 2); if born then table.insert(first, now - born); born = nil end end
			if b.mode == "catch" and mode == "run" and not touched then caught += 1 end
			touched = false
			if mode == "run" then table.insert(long, now - runAt); if b.mode == "halt" then away += 1 lostAt = now end; if os.getenv or LOGIT then print(string.format("%s after %.1f s, started %.0f studs apart, me at speed %.1f", b.mode, now - runAt, D0, me.speed)) end end
			mode = b.mode
		end
		if dead then
		else
			local sees = Place.clear(me.x, me.z, b.x, b.z)
			local d = math.sqrt((me.x - b.x) ^ 2 + (me.z - b.z) ^ 2)
			local scared = (b.mode == "run" and (sees or d < 60)) or ((b.mode == "prowl" or b.mode == "halt") and (sees or plan == "loop" and lostAt and now - lostAt < 15 or plan == "runner" and now - runAt < 12 and lostAt and now - lostAt < 3))
			if scared then react = react or now + 0.45 else react = nil end
			local speed = WALK
			if scared and now > react then
				speed = (sees or d < (plan == "loop" and 17 or 45)) and RUN + (OLD and 0 or Pace.rush(now - rushed)) or WALK
				local ahead = false
				if way and way[step] then ahead = ((way[step][1] - me.x) * (b.x - me.x) + (way[step][2] - me.z) * (b.z - me.z)) / math.max(1, d) / math.max(1, math.sqrt((way[step][1] - me.x) ^ 2 + (way[step][2] - me.z) ^ 2)) > 0.35 end
				if plan == "loop" then
					-- the good player: always to the spot he can keep furthest from him, round and round a wall if that works
					if now > replan or not way then
						replan = now + 0.3
						local hc, mc = Ways.at(b.x, b.z), Ways.at(me.x, me.z)
						local best, pick = -1e9, mc
						for k_ = 0, 224 do
							local m = Ways.at(me.x + (k_ // 15 - 7) * 6, me.z + (k_ % 15 - 7) * 6)
							local e = Ways.far(mc, m)
							if e > 5 and e < 34 then
								local lead = Ways.far(hc, m) - e * (Brain.FAST or 25.2) / RUN
								local dx, dz = Ways.x[m] - me.x, Ways.z[m] - me.z
								local v = math.min(lead, 60) + (lead < 4 and -50 or 0) + 5 * (dx * (me.vx or 0) + dz * (me.vz or 0)) / math.max(1, math.sqrt(dx * dx + dz * dz) * RUN) + (Ways.sees(hc, m) and 0 or 4) + R:NextNumber(0, 3)
								if v > best then best, pick = v, m end
							end
						end
						way, step = Place.way(me.x, me.z, Ways.x[pick], Ways.z[pick]), 1
					end
				elseif not way or fresh ~= chases or (ahead and now > replan) then
					fresh = chases
					replan = now + 0.8
					local best, pick = -1e9, nil
					local near_ = Place.around(me.x, me.z, 25, 110)
					for _ = 1, 14 do
						local q = near_[R:NextInteger(1, #near_)]
						local md = math.sqrt((q[1] - me.x) ^ 2 + (q[2] - me.z) ^ 2)
						if md > 25 and md < 110 then
							local w, len = Place.way(me.x, me.z, q[1], q[2])
							if w then
								local toHim = (w[1][1] - me.x) * (b.x - me.x) + (w[1][2] - me.z) * (b.z - me.z)
								local away_ = -toHim / math.max(1, d) / math.max(1, math.sqrt((w[1][1] - me.x) ^ 2 + (w[1][2] - me.z) ^ 2))
								local score = away_ * 60 + (Place.clear(q[1], q[2], b.x, b.z) and -25 or 0) + #w * 4 + R:NextNumber(0, 15)
								local px, pz = me.x, me.z
								for k = 1, math.min(3, #w) do
									for q_ = 1, 4 do
										local ax, az = px + (w[k][1] - px) * q_ / 4, pz + (w[k][2] - pz) * q_ / 4
										if math.sqrt((ax - b.x) ^ 2 + (az - b.z) ^ 2) < d * 0.75 then score -= 25 end
									end
									px, pz = w[k][1], w[k][2]
								end
								if score > best then best, pick = score, w end
							end
						end
					end
					if pick then way, step = pick, 1 end
				end
			elseif not way then
				local near_ = Place.around(me.x, me.z, 30, 130)
				local q = near_[R:NextInteger(1, #near_)]
				way, step = Place.way(me.x, me.z, q[1], q[2]), 1
			end
			if BREATH then
				local rush = OLD and 0 or Pace.rush(now - rushed)
				if not Pace.breathe(wind, dt, speed > WALK, rush > 0) and speed > WALK then speed = Pace.jog if b.mode == "run" then empty += dt end end
			end
			me.speed, me.dx, me.dz = 0, 0, 0
			if way then
				local p = way[step]
				local dx, dz = p[1] - me.x, p[2] - me.z
				local l = math.sqrt(dx * dx + dz * dz)
				if l < 1 then step += 1; if step > #way then way = nil end
				else load.push(me, dx / l, dz / l, now) me.x += dx / l * speed * dt; me.z += dz / l * speed * dt; me.speed = speed me.dx, me.dz = dx / l * speed, dz / l * speed end
			end
			-- your screen sees him about 0.15 s late, so count the touch from where he was
			if b.mode == "run" and (me.x - b.x) ^ 2 + (me.z - b.z) ^ 2 < Brain.TOUCH ^ 2 then local fx, fz, fy = Place.face(me.x, me.z, b.x, b.z, b.yaw); b:catch(1, fx, fz, fy, now); caught += 1; touched = true; assert(Place.clear(me.x, me.z, fx, fz), "he stands behind a wall") end
		end
	end
	minutes += 5
end
table.sort(first); table.sort(long); table.sort(back)
local d = "DITHER" for k, v in looked do d ..= string.format(" %s %d/%d", k, silly[k] or 0, v) end print(d)
if LOGIT then local o = {} for _, v in back do table.insert(o, string.format("%.1f", v)) end print("BACK " .. table.concat(o, " ")) end
local all = 0 for _, v in spent do all += v end
local soon = 0 for _, v in back do if v < 30 then soon += 1 end end
print(string.format("%s, sprint %.0f, %d minutes: %d chases, %d caught, %d got away (%.0f%%). chase usually %.1f s, longest %.0f s. first chase of a life after %.0f s usually (%.0f to %.0f).", plan, RUN, minutes, chases, caught, away, away / math.max(1, chases) * 100, long[#long // 2 + 1], long[#long], first[#first // 2 + 1], first[1], first[#first]))
if BREATH then print(string.format("   out of breath for %.0f%% of the chases", empty / math.max(1, spent.run or 1) * 100)) end
print(string.format("   after losing you he found you again within 30 s %d of %d times, usually after %.0f s. he spends: run %.0f%%, prowl %.0f%%, walk %.0f%%, standing %.0f%%. thinking costs %.2f ms, most %.1f ms. turned up elsewhere %d times", soon, away, back[#back // 2 + 1] or 0, (spent.run or 0) / all * 100, (spent.prowl or 0) / all * 100, (spent.walk or 0) / all * 100, ((spent.rest or 0) + (spent.stand or 0)) / all * 100, thinkCost / (minutes * 1800) * 1000, thinkMost * 1000, moves))
