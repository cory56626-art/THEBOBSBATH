-- somebody walks right through the pool rooms: is there a floor under them everywhere, are the walls up, do their feet sound like water, does the light change, what does it cost?
-- PART=1 to 4: which of the four
local e = require("./world")(require("@lune/process").env.PLACE or "game.rbxl")
local roblox = require("@lune/roblox")
local V, CF = roblox.Vector3, roblox.CFrame
local RS = e.game:GetService("ReplicatedStorage").Shared
local function client(n) return e:require(e.client[n], "client") end
local Halls, Lamps, Mood, Ears = client("Halls"), client("Lamps"), client("Mood"), client("Ears")
local P, Pools = e:require(RS.Place, "client"), e:require(RS.Pools, "client")
local part = tonumber(require("@lune/process").env.PART or "1")
math.randomseed(part * 3)
-- not today: this is about the rooms
e:require(e.game:GetService("ServerScriptService").Server.Brain, "server").sees = function() return false end
for _ = 1, 200 do e:frame(1 / 60) end
local plan = Pools.plans[part]
local area = Pools.areas[part]
local heard = {}
e.heard = function(id, i) local n = i.Name heard[n] = (heard[n] or 0) + 1 end
local ways = {}
for _, w in Pools.ways do if w[1] >= area[1] and w[1] <= area[3] and w[2] >= area[2] and w[2] <= area[4] then table.insert(ways, w) end end
local w0 = ways[math.random(#ways)]
local c = e.player.Character
local root = c:FindFirstChild("HumanoidRootPart")
root.CFrame = CF.new(w0[1] + w0[3] * 24, 3, w0[2] + w0[4] * 24)
-- through a few places inside, and out by another way
local stops = {}
for _ = 1, 5 do table.insert(stops, { math.random() * (area[3] - area[1]) + area[1], math.random() * (area[4] - area[2]) + area[2] }) end
local w1 = ways[math.random(#ways)]
table.insert(stops, { w1[1] + w1[3] * 24, w1[2] + w1[4] * 24 })
local frames, lit, litMost, parts, partsMost, off, gone, wetMost, depth, walked, slow, holes, near = 0, 0, 0, 0, 0, 0, 0, 0, {}, 0, 0, 0, 999
local mood = {}
for _, s in stops do
	if Pools.wet(s[1], s[2]) and not Pools.floor(s[1], s[2]) then s[1], s[2] = P.push(s[1], s[2], 2) end
	local way = P.way(root.Position.X, root.Position.Z, s[1], s[2], true) or {}
	for _, g in way do
		for _ = 1, 60 * 30 do
			local p = root.Position
			local d = V.new(g[1] - p.X, 0, g[2] - p.Z)
			if d.Magnitude < 0.8 then break end
			d = d.Unit
			local want = Ears.drag(p.X, p.Z) * 12
			root.CFrame = CF.new(p.X + d.X * want / 60, 3 + (Pools.floor(p.X, p.Z) or 0), p.Z + d.Z * want / 60)
			root.AssemblyLinearVelocity = d * want
			walked += want / 60
			e.me.yaw = math.atan2(-d.X, -d.Z)
			e:frame(1 / 60)
			frames += 1
			lit += Lamps.lit litMost = math.max(litMost, Lamps.lit) parts += Halls.parts partsMost = math.max(partsMost, Halls.parts)
			local fl = Pools.floor(p.X, p.Z)
			depth[tostring(fl)] = (depth[tostring(fl)] or 0) + 1
			if not Halls.there(p.X, p.Z) then gone += 1 end
			-- (the walker doesn't bump into the walls round the wells)
			if frames % 10 == 0 and not (fl == nil and Pools.wet(p.X, p.Z)) then
				for i = 0, 23 do
					local a = i * math.pi / 12 + frames
					local r = P.reach(p.X, p.Z, math.cos(a), math.sin(a), 520) + 0.3
					local x, z = p.X + math.cos(a) * r, p.Z + math.sin(a) * r
					if x > 0 and z > 0 and x < P.width and z < P.depth and not Halls.there(x, z) then holes += 1 near = math.min(near, r) end
				end
				-- the floor under the feet, as somebody's own device has it
				local hits = e:cast(V.new(p.X, 2.4 + (fl or 0), p.Z), V.new(0, -9, 0), nil)
				if not hits then off += 1 if off < 4 then print("no floor at", p.X, p.Z, fl) end
				else
					local y = hits.Position.Y
					if math.abs(y - (fl or 0)) > 2.75 then off += 1 if off < 6 then print(string.format("floor at %.2f, should be %.2f, at %.1f %.1f %s", y, fl or 0, p.X, p.Z, hits.Instance:GetFullName())) end end
				end
			end
			mood[math.round(Mood.wet)] = (mood[math.round(Mood.wet)] or 0) + 1
		end
	end
end
local L = e.game:GetService("Lighting")
print(string.format("%s: walked %.0f studs in %d frames. lamps lit %.0f usually, %d at most; pieces up %.0f usually, %d at most; no floor under the feet %d times, not up under the feet %d; walls not up yet %d looks (nearest %.0f)", plan.name, walked, frames, lit / frames, litMost, parts / frames, partsMost, off, gone, holes, near))
local s = "" for k, v in depth do s ..= string.format(" %s: %d", k, v) end print("floors", s)
s = "" for k, v in heard do s ..= string.format(" %s %d", k, v) end print("heard", s)
print("outside again: wet", Mood.wet, "ambient", L.Ambient, "bloom", Mood.state().bloom.Intensity, "hum", Ears.state().hum and Ears.state().hum.Volume)
local n = 0 for _ in e.faults do n += 1 end print("faults", n)
