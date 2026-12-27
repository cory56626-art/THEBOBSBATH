local e = require("./world")(require("@lune/process").env.PLACE or "game.rbxl")
for i = 1, 30 do e:frame(1/60) end
local L = e:require(e.client.Lamps, "client")
local P = e:require(e.game:GetService("ReplicatedStorage").Shared.Place, "client")
local V = require("@lune/roblox").Vector3
for ease = 1, 4 do L.ease = ease
local t, n, m, c = 0, 0, 0, os.clock()
for _, s in P.spots do L.step(1000, 1/60, V.new(s[1], 4, s[2]), true) t += L.lit n += 1 m = math.max(m, L.lit) end
print("step", ease, string.format("lamps lit: %.0f usually, %d at most; full look %.1f ms", t / n, m, (os.clock() - c) / n * 1000)) end
