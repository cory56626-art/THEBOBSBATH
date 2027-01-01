-- lune run tests/wishes.luau : the settings.  Whatever anybody sends comes out as something that works, and no two things ever end up on one key
local load = require("./load")
local W = load("shared/Wishes")
local wrong = 0
local function check(ok, ...) local s = string.format(...) if ok then print("ok     " .. s) else wrong += 1 print("WRONG  " .. s) end end
local function clash(keys)
	for i, a in W.keys do for j = 1, i - 1 do local b = W.keys[j] if keys[a[1]] == keys[b[1]] and not W.share(a[1], b[1]) then return a[1] .. " and " .. b[1] .. " on " .. tostring(keys[a[1]]) end end end
	return nil
end
local function same(a, b) for k, v in a do if type(v) == "table" then if not same(v, b[k]) then return false end elseif b[k] ~= v then return false end end return true end
local first = W.fresh()
check(not clash(first.keys) and same(W.read(first), first) and same(W.read(nil), first), "how it starts is fine, and nothing at all gives you that")
check(first.vhs and first.buzz == 0.4 and first.loud == 1 and first.sway == 1 and first.turn == 1, "the filter and the buzz are on at first")
check(W.read({ buzz = false }).buzz == 0 and W.read({ buzz = true }).buzz == 0.4 and math.abs(W.read({ buzz = 0.7 }).buzz - 0.7) < 1e-9, "whoever had switched the buzz off still doesn't hear it")
-- rubbish
local junk = { 1, "x", true, -1e9, 1e9, 0 / 0, math.huge, {}, { keys = 3 }, { keys = { run = 5, zoom = "W", light = "Escape", nothing = "Q" } }, { vhs = "yes", sway = "1", turn = 0 / 0, size = {} }, { sway = math.huge, turn = -math.huge, size = 0 } }
local fine = true
for _, j in junk do
	local w = W.read(j)
	if clash(w.keys) then fine = false end
	for k, s in W.slides do if not (w[k] >= s[1] - 1e-9 and w[k] <= s[2] + 1e-9) then fine = false end end
	for k in W.switches do if type(w[k]) ~= "boolean" then fine = false end end
	for _, k in W.keys do if not W.allowed[w.keys[k[1]]] then fine = false end end
end
check(fine, "%d kinds of rubbish: always something that works", #junk)
check(W.read({ keys = { run = "C", crouch = "C" } }).keys.run == "LeftShift", "two things on one key: the old keys")
check(W.read({ vhs = false, turn = 1.234 }).vhs == false and math.abs(W.read({ turn = 1.234 }).turn - 1.2) < 1e-9, "a real one is kept")
-- keys: swapped, and never lost
local k = W.bind(first.keys, "run", "C")
check(k.run == "C" and k.crouch == "LeftShift", "C for running: crouching gets Shift")
k = W.bind(first.keys, "use", "C")
check(k.use == "C" and k.right == "E" and not clash(k), "C for opening: crouching gets %s", k.crouch)
k = W.bind(first.keys, "run", "E")
check(k.run == "E" and not clash(k), "E for running: opening gets %s, leaning %s", k.use, k.right)
local names = {} for n in W.allowed do table.insert(names, n) end
math.randomseed(3)
k = first.keys
local bad = nil
for _ = 1, 20000 do
	local what, name = W.keys[math.random(#W.keys)][1], names[math.random(#names)]
	k = W.bind(k, what, name)
	if k[what] ~= name then bad = "didn't take" end
	bad = bad or clash(k)
	if not same(W.read({ keys = k }).keys, k) then bad = "not kept" end
end
check(not bad, "20000 new keys one after the other: %s", bad or "never two on one, and the store keeps them")
for _, n in { "W", "A", "S", "D", "Up", "Down", "Left", "Right", "Escape", "Slash" } do if W.allowed[n] then check(false, "%s is not free", n) end end
if wrong > 0 then error("no") end
print("all right")
