-- somebody sprints about and spins round: is there ever a place he can see where the walls aren't up yet?
local e = require("./world")(require("@lune/process").env.PLACE or "game.rbxl")
for i = 1, 10 do e:frame(1/60) end
local H = e:require(e.client.Halls, "client")
local P = e:require(e.game:GetService("ReplicatedStorage").Shared.Place, "client")
local part = tonumber(require("@lune/process").env.PART or "1")
math.randomseed(part * 7)
local s = P.spot(math.random(5, P.squares - 6), math.random(5, P.squares - 6))
local x, z, now = s[1], s[2], 1000
H.step(now, x, z, 0, 0, true)
local looks, holes, near, far, long, walls, frames = 0, 0, 999, 0, 0, 0, 0
local since, worst = {}, 0
for trip = 1, 7 do
	local l = P.around(x, z, 60, 200)
	local g = l[math.random(#l)]
	local way = P.way(x, z, g[1], g[2]) or {}
	local step = 1
	while way[step] do
		local dx, dz = way[step][1] - x, way[step][2] - z
		local d = math.sqrt(dx * dx + dz * dz)
		if d < 0.5 then step += 1 continue end
		x += dx / d * math.min(d, 23 / 60) z += dz / d * math.min(d, 23 / 60) now += 1 / 60
		H.step(now, x, z, dx / d * 23, dz / d * 23)
		frames += 1 walls = math.max(walls, H.parts)
		if frames % 5 == 0 then
			for i = 0, 47 do
				local a = math.rad(i * 7.5 + frames % 7)
				local ax, az = math.cos(a), math.sin(a)
				local r = P.reach(x, z, ax, az, 520) + 0.3
				long = math.max(long, r) looks += 1
				local k = (x + ax * r) // 48 * 1000 + (z + az * r) // 48
				if x + ax * r > 0 and z + az * r > 0 and x + ax * r < P.width and z + az * r < P.depth and not H.there(x + ax * r, z + az * r) then holes += 1 near = math.min(near, r) far = math.max(far, r) since[k] = since[k] or now worst = math.max(worst, now - since[k]) else since[k] = nil end
			end
		end
	end
end
print(string.format("%d frames of sprinting, %d looks: %d end on a wall that isn't up yet (%.2f%%), %.0f to %.0f studs away, for %.2f s at most. longest view %.0f studs. %d walls up at most", frames, looks, holes, holes / looks * 100, near, far, worst, long, walls))
