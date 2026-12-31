-- PLACE=game.rbxl PART=1 lune run tests/play/finds.luau : the places to find, in the real game.
-- 1 walk about in all of them (PLACES=pits, green, arches, heap or court for one): is there a floor under you, are the walls up, does the light change, what does it cost?
-- 2 the owner falls into a pit, walks into the green light, and calls him with the menu.  3 the same falling and the same light for somebody who owns nothing
local process = require("@lune/process")
local e = require("./world")(process.env.PLACE or "game.rbxl")
local roblox = require("@lune/roblox")
local V, CF = roblox.Vector3, roblox.CFrame
local RS = e.game:GetService("ReplicatedStorage")
local Shared, Go = RS.Shared, RS.Net.Go
local server = e.game:GetService("ServerScriptService").Server
local function client(n) return e:require(e.client[n], "client") end
local Halls, Lamps, Mood, Ears, Him = client("Halls"), client("Lamps"), client("Mood"), client("Ears"), client("Him")
local P, Finds = e:require(Shared.Place, "client"), e:require(Shared.Finds, "client")
local Spots, Brain = e:require(server.Spots, "server"), e:require(server.Brain, "server")
local Light = e.game:GetService("Lighting")
local part = tonumber(process.env.PART or "1")
math.randomseed(part * 7)
local bad = 0
local function check(ok, ...) if not ok then bad += 1 end print((ok and "ok     " or "WRONG  ") .. string.format(...)) end
local function run(s) for _ = 1, s * 60 do e:frame(1 / 60) end end
local function at(p) return p.Character:FindFirstChild("HumanoidRootPart").Position end
local function spot(name) for i, s in Spots.list do if s.name == name then return i, s end end error(name) end
local heard = {}
e.heard = function(_, i) heard[i.Name] = (heard[i.Name] or 0) + 1 end
local camera = e.bound.RobloxCamera.f
if part ~= 1 then e.bound.RobloxCamera.f = function(...) local _, y = e.camera.CFrame:ToOrientation() e.me.yaw = y camera(...) end end
run(2)
if part == 1 then
	Brain.sees = function() return false end -- not today: this is about the rooms
	for _, f in Finds.list do
		if process.env.PLACES and process.env.PLACES ~= f.name then continue end
		local root = e.player.Character:FindFirstChild("HumanoidRootPart")
		local lit, litMost, partsMost, off, gone, holes, frames, near = 0, 0, 0, 0, 0, 0, 0, 999
		local w0, ways = Finds.ways(f)[1], Finds.ways(f)
		root.CFrame = CF.new(w0[1] + w0[3] * 10, 3, w0[2] + w0[4] * 10)
		run(1.5)
		local stops = {}
		local function over(x, z, m) m = m or 0.2 for _, q in f.pits or {} do if x > q[1] - m and x < q[3] + m and z > q[2] - m and z < q[4] + m then return true end end return false end
		for _ = 1, 5 do
			local x, z
			repeat x, z = f.x + math.random() * f.w, f.z + math.random() * f.d until P.clear(x, z, x, z, 1.5) and not over(x, z)
			table.insert(stops, { x, z })
		end
		local w1 = ways[#ways]
		table.insert(stops, { w1[1] + w1[3] * 10, w1[2] + w1[4] * 10 })
		local light
		for _, s in stops do
			for _, g in P.way(root.Position.X, root.Position.Z, s[1], s[2], true) or {} do
				for _ = 1, 60 * 20 do
					local p = root.Position
					local d = V.new(g[1] - p.X, 0, g[2] - p.Z)
					if d.Magnitude < 0.8 then break end
					d = d.Unit
					root.CFrame = CF.new(p.X + d.X * 14 / 60, 3, p.Z + d.Z * 14 / 60)
					root.AssemblyLinearVelocity = d * 14
					e.store(e.unwrap(root)).vy = 0 -- carried over the pits, not falling
					e.me.yaw = math.atan2(-d.X, -d.Z)
					e:frame(1 / 60)
					frames += 1
					lit += Lamps.lit litMost = math.max(litMost, Lamps.lit) partsMost = math.max(partsMost, Halls.parts)
					p = root.Position
					if Finds.at(p.X, p.Z) == f and Mood.find > 0.95 then light = Light.Ambient end
					if not Halls.there(p.X, p.Z) then gone += 1 end
					if frames % 10 == 0 then
						for i = 0, 23 do
							local a = i * math.pi / 12 + frames
							local r = P.reach(p.X, p.Z, math.cos(a), math.sin(a), 520) + 0.3
							local x, z = p.X + math.cos(a) * r, p.Z + math.sin(a) * r
							if x > 0 and z > 0 and x < P.width and z < P.depth and not Halls.there(x, z) then holes += 1 near = math.min(near, r) end
						end
						local hits = e:cast(V.new(p.X, 0.9, p.Z), V.new(0, -7, 0), { FilterType = "Exclude", FilterDescendantsInstances = { e.player.Character } }) -- (not your own body)
						if not over(p.X, p.Z) and (not hits or math.abs(hits.Position.Y) > 0.3) then off += 1 if off < 4 then print(string.format("   no floor at %.1f, %.1f: %s", p.X - f.x, p.Z - f.z, hits and hits.Position.Y .. " " .. hits.Instance:GetFullName() or "nothing")) end end
						if f.name == "pits" and over(p.X, p.Z, -0.05) and hits then check(false, "a floor over a pit at %.1f, %.1f: %s", p.X - f.x, p.Z - f.z, hits.Instance:GetFullName()) end
					end
				end
			end
		end
		check(off == 0 and gone < 2 and (holes == 0 or near > 100), "%-7s %d frames; lamps lit %.0f usually, %d at most; pieces up %d at most; no floor %d times, not up under you %d, walls not up yet %d (nearest %.0f); light %s", f.name, frames, lit / frames, litMost, partsMost, off, gone, holes, near, tostring(light))
	end
else
	local mine = part == 2
	local who = e.player
	local i
	if mine then i = spot("The pits") e:say(Go, i) run(1.5)
	else
		e:join2("Friend") run(6)
		who = e.mate
		local s = select(2, spot("The pits"))
		who.Character:FindFirstChild("HumanoidRootPart").CFrame = CF.new(s.x, 3, s.z)
		run(3)
	end
	local told = {}
	if not mine then e.toMate = function(name, ...) if name == "Go" then table.insert(told, { ... }) end end end
	local root = who.Character:FindFirstChild("HumanoidRootPart")
	-- down one of them, as fast as you fall
	for n = 1, 2 do
		local q = Finds.pits.pits[n * 11]
		run(2.2)
		root.CFrame = CF.new((q[1] + q[3]) / 2, 3, (q[2] + q[4]) / 2)
		local y, v, t = 3, 0, 0
		heard.Thud = 0
		while t < 3 and root.Position.Y <= y + 0.01 do
			v += 196.2 / 60 y -= v / 60 t += 1 / 60
			root.CFrame = CF.new(root.Position.X, y, root.Position.Z) root.AssemblyLinearVelocity = V.new(0, -v, 0)
			e:frame(1 / 60)
		end
		local p, u = at(who), Finds.green.under
		check(t < 1 and math.abs(p.X - u[1]) < 1 and math.abs(p.Z - u[2]) < 1 and p.Y > 2, "fell for %.2f s, and lies under the pits, at height %.1f", t, p.Y)
		if mine then
			run(0.6) local dark = Mood.state and Light.Ambient
			run(3)
			check(Mood.find > 0.9, "the light down there: %s (%s while you lie there)", tostring(Light.Ambient), tostring(dark))
			local _, yaw = e.camera.CFrame:ToOrientation()
			check(math.abs((yaw - u[3] + math.pi) % (2 * math.pi) - math.pi) < 0.1, "looking the way you should")
			local s = "" for k, c in heard do s ..= " " .. k .. " " .. c end print("       heard:" .. s)
		else check(#told == n and told[n][2] == "fell", "their own device is told") end
	end
	-- the green light, four times
	local last
	for k = 1, 4 do
		run(2.5)
		local d = Finds.pits.door
		root.CFrame = CF.new(d[1], 3, d[2] + 4) run(0.3)
		local z = d[2] + 4
		local where
		for _ = 1, 120 do
			z -= 14 / 60
			root.CFrame = CF.new(d[1], 3, z) e:frame(1 / 60)
			local p = at(who)
			if math.abs(p.X - d[1]) > 5 or math.abs(p.Z - d[2]) > 20 then
				for _, s in Spots.beyond do if math.abs(p.X - s.x) < 1 and math.abs(p.Z - s.z) < 1 then where = s.name end end
				break
			end
		end
		check(where ~= nil and where ~= last, "through the green light: %s", tostring(where))
		last = where
	end
	if mine then
		run(3)
		e:say(Go, (spot("Yellow rooms"))) run(5)
		e:say(Go, (spot("Remainder, now")))
		local t, near = 0, nil
		while t < 60 and Him.now.mode ~= "run" do run(0.25) t += 0.25 near = (at(who) - Him.root.Position).Magnitude end
		check(t < 60, "called him: he runs at you after %.1f s, from %.0f studs", t, near)
	else
		-- somebody who owns nothing can't call him
		local n = #told
		e:say2(Go, (spot("Remainder, now"))) e:say2(Go, (spot("The pile"))) run(1)
		check(#told == n, "and the menu does nothing for them")
	end
end
local n = 0 for _ in e.faults do n += 1 end
print("wrong", bad, "faults", n)
if bad + n > 0 then process.exit(1) end
