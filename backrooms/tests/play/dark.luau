-- PLACE=game.rbxl lune run tests/play/dark.luau : the power fails round you: lamps, hum and the light all go, a red light burns on the breaker box, and throwing it brings everything back
local process, roblox = require("@lune/process"), require("@lune/roblox")
local e = require("./world")(process.env.PLACE or "game.rbxl")
local bad = 0
local function check(ok, ...) if not ok then bad += 1 end print((ok and "ok     " or "WRONG  ") .. string.format(...)) end
local function run(s) for _ = 1, math.ceil(s * 60) do e:frame(1 / 60) end end
local RS, server = e.game:GetService("ReplicatedStorage"), e.game:GetService("ServerScriptService").Server
local Shared = RS.Shared
e:require(server.Brain, "server").sees = function() return false end
local Power, Place, Rooms = e:require(Shared.Power, "client"), e:require(Shared.Place, "client"), e:require(Shared.Rooms, "client")
local Lamps, Mood, Torch, Spots = e:require(e.client.Lamps, "client"), e:require(e.client.Mood, "client"), e:require(e.client.Torch, "client"), e:require(server.Spots, "server")
local Lighting, SS = e.unwrap(e.game:GetService("Lighting")), e.unwrap(e.game:GetService("SoundService"))
local hum for _, s in SS:GetDescendants() do if s.Name == "Hum" then hum = s end end
local function body() return e.unwrap(e.player.Character).HumanoidRootPart end
-- a light room with a box in it
local box, k
for q = 35, 99 do local b = Power.box(q) if b and not box and Power.level(b.x + b.nx * 4, b.z + b.nz * 4) > 0.9 and Place.clear(b.x + b.nx * 4, b.z + b.nz * 4, b.x + b.nx * 6, b.z + b.nz * 6, 1.5) then box, k = b, q end end
body().CFrame = roblox.CFrame.new(box.x + box.nx * 4, 3, box.z + box.nz * 4)
run(3)
local function light() local a = Lighting.Ambient return a.R + a.G + a.B end
local day, lit, loud = light(), Lamps.lit, hum.Volume
check(lit > 5 and Mood.lit > 0.85 and loud > 0.03, "before: %d lamps lit, %.2f light, hum %.3f", lit, day, loud)
local function pick(name) for i, s in Spots.list do if s.name == name then e:say(RS.Net.Go, i) end end end
pick("Blackout here") run(0.35)
check(Power.out(k) and Lamps.lit > 0, "the power fails: some lamps still stutter (%d)", Lamps.lit)
run(4)
local near = 0
for _, d in workspace_ or e.unwrap(e.game:GetService("Workspace")).Rooms.Walls:GetDescendants() do if d.Name == "Glow" and d:IsA("SurfaceLight") and d.Enabled then local p = d.Parent.CFrame.Position if Power.at(p.X, p.Z) == k then near += 1 end end end
check(near == 0 and Lamps.lit < lit, "not one lamp of this piece is on, %d further off", Lamps.lit)
check(light() < day * 0.62 and Mood.lit < 0.35, "it is dark: %.2f", light())
check(hum.Volume < loud * 0.45, "the hum has died with the lamps: %.3f", hum.Volume)
-- the box
local red for _, m in e.unwrap(e.game:GetService("Workspace")).Rooms:GetChildren() do if m.Name == "Breaker" and (m.Case.CFrame.Position - body().CFrame.Position).Magnitude < 8 then red = m end end
check(red ~= nil and red.Eye.PointLight.Enabled and red.Case.ProximityPrompt.Enabled and red.Case.ProximityPrompt.HoldDuration == 3, "a red light on the box, and a button to hold for 3 seconds")
local prompt = red.Case.ProximityPrompt
local function hold(p) local cx = e.cx e.cx = "server" e.signal(prompt, "Triggered"):Fire(p) e.cx = cx run(0.2) end
-- from far away it does nothing
local was = body().CFrame
body().CFrame = roblox.CFrame.new(box.x + box.nx * 4 + 60, 3, box.z + box.nz * 4) run(0.2) hold(e.player)
check(Power.out(k), "from sixty studs away it does nothing")
body().CFrame = was run(0.2) hold(e.player)
check(not Power.out(k), "thrown: the power is back")
run(5)
check(Mood.lit > 0.85 and math.abs(light() - day) < 0.06 and Lamps.lit > 5, "light again: %.2f, %d lamps", light(), Lamps.lit)
check(not prompt.Enabled and not red.Eye.PointLight.Enabled, "and nothing left to hold")
check(hum.Volume > 0.03, "the hum is back: %.3f", hum.Volume)
pick("Blackout everywhere") run(6)
local on = 0 for q = 1, Power.count do if not Power.out(q) and not Power.never(q) and not Power.always(q) then on += 1 end end
check(on == 1 and not Power.out(k) and Lamps.lit > 5, "everywhere at once, but not where somebody has just thrown the breaker: %d still on, %d lamps lit round you", on, Lamps.lit)
run(95)
local off = 0 for q = 1, Power.count do if Power.out(q) then off += 1 end end
check(off < 12, "and back by itself: %d still off", off)
print("wrong", bad, "faults", e.faults or 0)
