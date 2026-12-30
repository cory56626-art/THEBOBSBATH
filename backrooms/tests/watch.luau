-- cloud.py live tests/watch.luau VERSION : a private Roblox server with the game's own scripts running; this only watches
local RS = game:GetService("ReplicatedStorage")
local out = {}
local function say(...) table.insert(out, string.format(...)) end
local t0 = os.clock()
while not RS:FindFirstChild("Net") and os.clock() - t0 < 20 do task.wait(0.1) end
say("remotes: %d", RS:FindFirstChild("Net") and #RS.Net:GetChildren() or 0)
local rooms = workspace:FindFirstChild("Rooms")
say("rooms: %s", tostring(rooms ~= nil and #rooms:GetDescendants()))
local PS = game:GetService("PhysicsService")
say("copies of bodies go through everything: %s", tostring(PS:IsCollisionGroupRegistered("Ghost") and not PS:CollisionGroupsAreCollidable("Ghost", "Default")))
local n, t, worst = 0, 0, 0
local c = game:GetService("RunService").Heartbeat:Connect(function(dt) n += 1 t += dt worst = math.max(worst, dt) end)
task.wait(20)
c:Disconnect()
say("server: %.1f ticks a second, worst gap %.0f ms", n / t, worst * 1000)
return table.concat(out, " | ")
