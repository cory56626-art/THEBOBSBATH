-- PLACE=game.rbxl lune run tests/play/beside.luau : the test menu takes you to somebody who is here.  Wherever they are: next to them, on solid floor, and no wall in between.  And nobody else can
local e = require("./world")(require("@lune/process").env.PLACE or "game.rbxl")
local Shared = e.game:GetService("ReplicatedStorage").Shared
local server = e.game:GetService("ServerScriptService").Server
local Spots, Brain, Switch = e:require(server.Spots, "server"), e:require(server.Brain, "server"), e:require(server.Switch, "server")
local Place = e:require(Shared.Place, "client")
local Go = e.game:GetService("ReplicatedStorage").Net.Go
local CF = require("@lune/roblox").CFrame
Switch.VISITS, Switch.FIRST, Brain.sees = 0, { 9000, 9001 }, function() return false end
local bad = 0
local function check(ok, ...) if not ok then bad += 1 end print((ok and "ok     " or "WRONG  ") .. string.format(...)) end
local function run(s) for _ = 1, s * 60 do e:frame(1 / 60) end end
local function at(p) local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") return r and r.Position end
run(1)
local Deck = e.as(e:require(e.client.Deck, "client"))
local function list() return e.wrap(e.unwrap(Deck.list("test"))) end
local function tap(b) e.signal(e.unwrap(b), "Activated"):Fire() end
Deck.show(true, "test") e:frame(1 / 60) check(list():FindFirstChild("Alone") ~= nil, "alone: it says so") Deck.show(false)
e:join2("Friend") run(6)
-- to somebody who is here
Deck.show(true, "test") e:frame(1 / 60)
do
	local b for _, c in list():GetChildren() do if c.Name == "Player" then b = c end end
	check(b ~= nil and b.Text == e.unwrap(e.mate).Name and not list():FindFirstChild("Alone"), "they are in the list")
	local function put(x, z) e.mate.Character.HumanoidRootPart.CFrame = CF.new(x, 3, z) end
	local Nooks, Finds = e:require(Shared.Nooks, "server"), e:require(Shared.Finds, "server")
	local n, off, wall, hole = 0, 0, 0, 0
	local function go(what, x, z)
		put(x, z) e:say(Go, e.mate) run(2.2)
		local p = at(e.player)
		local d = math.sqrt((p.X - x) ^ 2 + (p.Z - z) ^ 2)
		n += 1
		if d > (what == "nook" and 16 or 9) then off += 1 print("   too far", what, x, z, d) end
		if what ~= "nook" and not Place.clear(x, z, p.X, p.Z) or not Place.clear(p.X, p.Z, p.X, p.Z, 1.2) then wall += 1 print("   a wall", what, x, z, p.X, p.Z) end
		if p.Y < -2.5 then hole += 1 print("   fell", what, x, z, p.Y) end
	end
	tap(b) run(1.5) check((at(e.player) - at(e.mate)).Magnitude < 9, "one press, and you stand next to them")
	for _, s in Spots.list do if s.x and s.name ~= "Yellow rooms" then go(s.name, s.x, s.z) end end
	for k = 1, #Nooks.all, 9 do go("nook", Nooks.all[k].door_[1] - Nooks.all[k].door_[3] * 2, Nooks.all[k].door_[2] - Nooks.all[k].door_[4] * 2) end
	go("a bridge over the pits", Finds.pits.x + 11.6 * 2 + 1, Finds.pits.z + 5.4 + 2 + 9 * 3)
	check(off == 0 and wall == 0 and hole == 0, "%d places they could be in: always next to them, on solid floor, no wall in between", n)
	-- and nobody else can
	local p = at(e.mate) e:say2(Go, e.player) run(1)
	check((at(e.mate) - p).Magnitude < 3, "somebody without the menu asks for it: they stay where they are")
	p = at(e.player) e:say(Go, e.player) e:say(Go, e.game:GetService("Lighting")) run(1)
	check((at(e.player) - p).Magnitude < 1, "to yourself, or to something that is nobody: nothing")
end
local n = 0 for _, f in e.faults do n += 1 print(f) end
print("wrong", bad, "faults", n)
if bad + n > 0 then require("@lune/process").exit(1) end
