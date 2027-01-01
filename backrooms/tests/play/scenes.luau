-- PLACE=game.rbxl lune run tests/play/scenes.luau : the rooms with something in them: can you walk past, does he get round them, and the bottles of Almond Water: who may drink, once, and your breath is back
local process, roblox = require("@lune/process"), require("@lune/roblox")
local e = require("./world")(process.env.PLACE or "game.rbxl")
local V, CF = roblox.Vector3, roblox.CFrame
local bad = 0
local function check(ok, ...) if not ok then bad += 1 end print((ok and "ok     " or "WRONG  ") .. string.format(...)) end
local function run(s) for _ = 1, math.ceil(s * 60) do e:frame(1 / 60) end end
local RS, server = e.game:GetService("ReplicatedStorage"), e.game:GetService("ServerScriptService").Server
local Shared = RS.Shared
local Brain = e:require(server.Brain, "server") Brain.sees = function() return false end
local Switch = e:require(server.Switch, "server") Switch.FIRST = { 9000, 9001 }
local Scenes, CScenes, Place, Rooms = e:require(Shared.Scenes, "server"), e:require(Shared.Scenes, "client"), e:require(Shared.Place, "server"), e:require(Shared.Rooms, "client")
local Bottles = e:require(server.Bottles, "server")
local function body() return e.unwrap(e.player.Character).HumanoidRootPart end
local function put(x, z) body().CFrame = CF.new(x, 3, z) end
run(1)
for px = 0, 9 do for pz = 0, 9 do Rooms.at(px, pz) end end
local kinds, same = {}, true
for i, s in Scenes.at do kinds[s.name] = true end
local function text(list) local t = {} for _, s in list do table.insert(t, string.format("%s %d %d %d", s.name, s.x, s.z, s.turn)) end table.sort(t) return table.concat(t, ";") end
local n = 0 for _ in kinds do n += 1 end
check(n == #Scenes.list and text(Scenes.at) == text(CScenes.at), "%d rooms with something in them, all %d kinds, and the same for everybody", #Scenes.at, n)
-- from one open side of the square to the other, and along both
local stuck, far = 0, 0
for _, s in Scenes.at do
	local function at(x, z) for _ = 1, s.turn do x, z = -z, x end return s.x + x, s.z + z end
	local ax, az = at(4.2, -3.6) local bx, bz = at(-3.6, 4.2)
	if Place.clear(ax, az, ax, az, 1.5) and Place.clear(bx, bz, bx, bz, 1.5) then
		local way, long = Place.way(ax, az, bx, bz)
		if not way then stuck += 1 print("  no way past", s.name, s.x, s.z) else far = math.max(far, long) end
	end
	-- nobody is stuck in there either: the middle of the square is somewhere you can be
	local p = Place.spot(s.x // 12, s.z // 12)
	if not Place.clear(p[1], p[2], p[1], p[2], 1.2) then stuck += 1 print("  waking up in the furniture", s.name, s.x, s.z) end
end
check(stuck == 0, "a way past every one of them, %.0f studs at most", far)
-- what stands there is there
local seen = 0
for k = 1, #Scenes.at, 9 do
	local s = Scenes.at[k]
	put(s.x, s.z) run(1.2)
	local things = 0
	for _, p in e.game:GetService("Workspace"):GetDescendants() do
		if p:IsA("MeshPart") and (p.Position - V.new(s.x, p.Position.Y, s.z)).Magnitude < 8 then things += 1 end
	end
	if things > 0 then seen += 1 else print("  nothing there", s.name) end
end
check(seen == math.ceil(#Scenes.at / 9), "furniture up in %d of them", seen)
-- the bottles
local b = Bottles.all[1]
check(#Bottles.all > 15, "%d bottles", #Bottles.all)
local wind
local Pace = e:require(Shared.Pace, "client")
local breathe = Pace.breathe Pace.breathe = function(w, ...) wind = w return breathe(w, ...) end
local prompt = e.unwrap(b.prompt)
local function press() local cx = e.cx e.cx = "server" e.signal(prompt, "Triggered"):Fire(e.player) e.cx = cx end
put(b.x + 40, b.z) run(0.5) press() run(0.3)
check(not b.gone, "from forty studs away: no")
local p = Place.spot(b.x // 12, b.z // 12)
put(p[1], p[2]) run(0.5)
wind.left, wind.dry = 0, true
press() run(0.15)
check(b.gone ~= nil and wind.left > 0.99 and not wind.dry, "drunk: all your breath is back (%.2f)", wind.left)
check(not prompt.Enabled and e.unwrap(b.model).Glass.Transparency == 1, "and the bottle is gone")
wind.left = 0.1 press() run(0.15)
check(wind.left < 0.3, "only once")
run(250) check(b.gone ~= nil, "not back while you stand there")
put(p[1] > 720 and 60 or 1380, p[2]) run(8) check(b.gone == nil and prompt.Enabled, "back when you are far away")
print("wrong", bad, "faults", e.faults)
if bad > 0 then process.exit(1) end
