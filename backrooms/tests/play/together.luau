-- PLACE=game.rbxl lune run tests/play/together.luau : somebody who joins while you are here wakes up where you can see each other
local process = require("@lune/process")
local bad = 0
for seed = tonumber(process.env.FROM or "1"), tonumber(process.env.TO or "6") do
	math.randomseed(seed)
	local e = require("./world")(require("@lune/process").env.PLACE or "game.rbxl")
	local Place = e:require(e.game:GetService("ReplicatedStorage").Shared.Place, "client")
	local function at(p) local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") return r and r.Position end
	for _ = 1, 60 * 2 do e:frame(1 / 60) end
	e:join2("Friend")
	for _ = 1, 60 * 2 do e:frame(1 / 60) end
	local a, b = at(e.player), at(e.mate)
	local d = math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2)
	local ok = d > 7 and (d < 25 or d < 75 and Place.clear(a.X, a.Z, b.X, b.Z)) and not Place.wet(b.X, b.Z)
	if not ok then bad += 1 end
	print(ok and "ok    " or "WRONG ", string.format("%.0f studs apart, %s", d, Place.clear(a.X, a.Z, b.X, b.Z) and "in sight" or "a wall between"))
end
print("wrong", bad)
if bad > 0 then require("@lune/process").exit(1) end
