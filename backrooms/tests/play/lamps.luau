-- how many lamps are lit at once, and how many walls are up, all over the place
local e = require("./world")(require("@lune/process").env.PLACE or "game.rbxl")
for i = 1, 30 do e:frame(1/60) end
local L = e:require(e.client.Lamps, "client")
local H = e:require(e.client.Halls, "client")
local P = e:require(e.game:GetService("ReplicatedStorage").Shared.Place, "client")
local V = require("@lune/roblox").Vector3
math.randomseed(4)
local t, m, w, wm, b, bm, now = 0, 0, 0, 0, 0, 0, 1000
local n = 40
for _ = 1, n do
	local s = P.spot(math.random(0, P.squares - 1), math.random(0, P.squares - 1))
	now += 20
	H.step(now, s[1], s[2], 0, 0, true)
	for k = 1, 30 do L.step(now + k / 60, 1/60, V.new(s[1], 4, s[2]), k == 1) end
	t += L.lit m = math.max(m, L.lit) w += H.parts wm = math.max(wm, H.parts) b += H.up bm = math.max(bm, H.up)
end
print(string.format("lamps lit: %.0f usually, %d at most; walls up: %.0f usually, %d at most; blocks %.0f usually, %d at most", t / n, m, w / n, wm, b / n, bm))
