-- PLACE=game.rbxl lune run tests/play/late.luau SEED : somebody joins and walks (or runs) about.  Is it really quiet until he is here, and does he never turn up in plain sight?
-- The minutes of peace (Roam.QUIETEST to QUIET) are cut down to 24 to 34 seconds; REAL=1 plays them out in full
local process = require("@lune/process")
local V = require("@lune/roblox").Vector3
local seed = tonumber(process.args[1] or "1")
math.randomseed(seed)
local Roam
local e = require("./world")(process.env.PLACE or "game.rbxl", { before = function(r)
	Roam = r
	if not process.env.REAL then Roam.QUIETEST, Roam.QUIET = 24, 34 end
end })
local Him = e:require(e.client.Him, "client")
local Place = e:require(e.game:GetService("ReplicatedStorage").Shared.Place, "client")
local HIS = { run = true, walk = true, prowl = true, slam = true, tread = true, scream = true, kill = true, drag = true, stomp = true }
local t, bad = 40 / 60, 0
local first, here, seen, hunted, near = nil, nil, nil, nil, math.huge
local function wrong(...) bad += 1 if bad < 6 then print(string.format("  WRONG at %.1f s: ", t) .. string.format(...)) end end
e.heard = function(id) if HIS[id] then first = first or t if Him.now.mode == "stand" and (not Him.time or Him.time - Him.now.since > 0.4) then wrong("his %s, and he isn't here", id) end end end
local way, step
local close = 0
local fast = seed % 2 == 0
if fast then e:key("LeftShift", true) end
while t < Roam.QUIET + 150 and not hunted do
	t += 1 / 60
	local c = e.player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart")
	if root then
		local p = root.Position
		if not way or step > #way then
			local list = Place.around(p.X, p.Z, 60, 160)
			local q = list[math.random(#list)]
			-- every third one heads straight for where he waits
			if seed % 3 == 0 and not here then local h = Him.root and Him.root.Position or p local k = math.min(1, 150 / math.max(1, math.sqrt((h.X - p.X) ^ 2 + (h.Z - p.Z) ^ 2))) local a = Place.around(p.X + (h.X - p.X) * k, p.Z + (h.Z - p.Z) * k, 0, 30) q = a[1] or q end
			way, step = Place.way(p.X, p.Z, q[1], q[2]), 1
		end
		local g = way and way[step]
		if g then
			local d = V.new(g[1] - p.X, 0, g[2] - p.Z)
			if d.Magnitude < 1.5 then step += 1 else e.me.move = d.Unit e.me.yaw = math.atan2(-d.X, -d.Z) end
		end
	end
	e:frame(1 / 60)
	local n = Him.now
	if root and Him.root then
		local p, h = root.Position, Him.root.Position
		local d = math.sqrt((p.X - h.X) ^ 2 + (p.Z - h.Z) ^ 2)
		if not here then
			-- what he does is shown a tenth of a second after where he is
			close = if n.mode == "stand" and d < 150 then close + 1 / 60 else 0
			if n.mode == "stand" and close == 0 then near = math.min(near, d) end
			if n.mode ~= "stand" and Him.time - n.since > 0.1 then
				here = t
				print(string.format("  he is here after %.1f s, %.0f studs away%s", t, d, Place.clear(p.X, p.Z, h.X, h.Z) and " IN PLAIN SIGHT" or ""))
				if Place.clear(p.X, p.Z, h.X, h.Z) then wrong("he turned up in plain sight") end
				if t < Roam.QUIETEST then wrong("too soon") end
				if t > Roam.QUIET + 25 then wrong("too late") end
			elseif close > 0.25 then wrong("got within %.0f studs of where he waits", d) end
		elseif not seen and Place.clear(p.X, p.Z, h.X, h.Z) then seen = t end
		if n.mode == "run" then hunted = t end
	end
end
if not here then wrong("he never came") end
print(string.format("seed %d (%s): here after %s s, first heard %s, in sight %s, after you %s; nearest while he waited %.0f studs; %d wrong", seed, fast and "running" or "walking", here and string.format("%.0f", here) or "-", first and string.format("%.0f", first) or "-", seen and string.format("%.0f", seen) or "-", hunted and string.format("%.0f", hunted) or "-", near, bad))
local n = 0 for _ in e.faults do n += 1 end if n > 0 then print("faults", n) end
if bad > 0 or n > 0 then process.exit(1) end
