-- PLACE=game.rbxl lune run tests/play/back.luau : looking behind you while your legs keep going, wet footprints on the carpet, and how long the tape was
local process, roblox = require("@lune/process"), require("@lune/roblox")
local e = require("./world")(process.env.PLACE or "game.rbxl", { uis = { TouchEnabled = true, KeyboardEnabled = true } })
local V = roblox.Vector3
local bad = 0
local function check(ok, ...) if not ok then bad += 1 end print((ok and "ok     " or "WRONG  ") .. string.format(...)) end
local function run(s) for _ = 1, math.ceil(s * 60) do e:frame(1 / 60) end end
local SS = e.game:GetService("ServerScriptService").Server
local Brain = e:require(SS.Brain, "server")
local sees = Brain.sees
Brain.sees = function() return false end
local body = function() return e.unwrap(e.player.Character).HumanoidRootPart end
local Place, Pools = e:require(e.game:GetService("ReplicatedStorage").Shared.Place, "client"), e:require(e.game:GetService("ReplicatedStorage").Shared.Pools, "client")
-- a long straight way north
local at for i = 14, 100 do for j = 60, 100 do local s = Place.spot(i, j) if not at and not Place.wet(s[1], s[2]) and Place.reach(s[1], s[2], 0, -1, 200) > 110 and not Place.wet(s[1], s[2] - 110) then at = s end end end
local function put(x, z) body().CFrame = roblox.CFrame.new(x, 3, z) run(0.1) end
local function look() local v = e.unwrap(e.camera).CFrame.LookVector return v.X, v.Z end
put(at[1], at[2])
e.me.yaw, e.me.pitch = 0, -0.2
-- Roblox walks you the way the camera looks at the moment it asks (Input, 100): the wrong way if the camera still looks back then
put(at[1], at[2])
e.me.move = V.new(0, 0, -1)
e.bound.Wrong = { p = 100, f = function() local _, lz = look() e.me.move = V.new(0, 0, lz < 0 and -1 or 1) end }
run(0.6)
local z0 = body().CFrame.Position.Z
e:key("Q", true) run(0.25)
local _, back = look()
local turned = body().CFrame.Position.Z
run(1.2)
local _, still = look()
check(back > 0.9 and still > 0.9, "behind you in a quarter of a second: %.2f, and it stays there: %.2f", back, still)
check(body().CFrame.Position.Z < turned - 12, "your legs keep going the same way: %.1f studs", turned - body().CFrame.Position.Z)
check(math.abs(e.unwrap(e.camera).CFrame.LookVector.Y + 0.2) < 0.06, "up and down stay as they were: %.2f", e.unwrap(e.camera).CFrame.LookVector.Y)
e:key("Q", false) run(0.3) local _, z = look() check(z < -0.9, "and ahead again: %.2f", z)
local gui = e.player:FindFirstChild("PlayerGui")
local b = gui:FindFirstChild("Back", true)
check(b and b.Visible and gui:FindFirstChild("Run", true).Visible, "there is a button for it")
-- adrenaline: he comes for you, and for a few seconds you are faster than he is
local Shared = e.game:GetService("ReplicatedStorage").Shared
local Pace, Him = e:require(Shared.Pace, "client"), e:require(e.client.Him, "client")
local human = e.unwrap(e.player.Character):FindFirstChildOfClass("Humanoid")
local function fastest(s) local m = 0 for _ = 1, s * 60 do e:frame(1 / 60) m = math.max(m, human.WalkSpeed) end return m end
local was, id = Him.now, e.player.UserId
local function chase(who) local n = table.clone(was) n.mode, n.who = who and "run" or "walk", who or 0 Him.now = n end
e:key("LeftShift", true) run(1.5)
check(math.abs(human.WalkSpeed - Pace.run) < 0.1, "running: %.1f", human.WalkSpeed)
chase(id + 1) check(fastest(2) < Pace.run + 0.1, "he is after somebody else: nothing")
chase(id) local top = fastest(3) check(math.abs(top - Pace.run - Pace.RUSH) < 0.1, "he is after you: %.1f", top)
run(4.5) check(math.abs(human.WalkSpeed - Pace.run) < 0.2, "used up: %.1f", human.WalkSpeed)
chase() run(1) chase(id) check(fastest(2) < Pace.run + 0.2, "and not again right away")
e:key("LeftShift", false) run(1) check(math.abs(human.WalkSpeed - Pace.walk) < 0.2, "walking stays walking: %.1f", human.WalkSpeed)
Him.now = was
-- wet feet
local prints = function() local n = 0 for _, p in workspace_ or e.unwrap(e.game:GetService("Workspace")):GetChildren() do if p.Name == "Wet" then n += 0.5 end end return n end
e.bound.Wrong = nil
check(prints() == 0, "no footprints yet")
local w for _, q in Pools.ways do if not w and Place.reach(q[1] + q[3] * 3, q[2] + q[4] * 3, q[3], q[4], 60) > 30 then w = q end end
local function deep() for r = 2, 60, 2 do local x, y = w[1] - w[3] * r, w[2] - w[4] * r if (Pools.floor(x, y) or 0) < -1 then return x, y end end end
local dx, dz = deep()
e.me.move = V.new(0, 0, 0)
if dx then put(dx, dz) run(0.3) put(w[1] + w[3] * 2, w[2] + w[4] * 2) else print("WRONG  no water behind that door") bad += 1 end
-- (put there, so the first step doesn't count)
e.me.move = V.new(w[3], 0, w[4]) run(0.4) put(w[1] - w[3] * 1, w[2] - w[4] * 1) run(1.8)
local n = prints()
check(n >= 3, "out of the water and onto the carpet: %d footprints", n)
e.me.move = V.new(0, 0, 0) run(45) check(prints() == 0, "dry again")
-- the end of the tape: he turns up right next to you
Brain.sees = sees
local update, close = Brain.update, true
Brain.update = function(self, now, people)
	if close and people[1] and self.mode ~= "catch" then
		close = false
		local p = people[1]
		for _, s in Place.around(p.x, p.z, 10, 30) do if Place.clear(s[1], s[2], p.x, p.z) then self:elsewhere(s[1], s[2], now, p.x, p.z) break end end
	end
	return update(self, now, people)
end
local label = nil
for _ = 1, 60 * 40 do
	e:frame(1 / 60)
	local blue = gui:FindFirstChild("Blue", true)
	if blue.Visible then for _, t in blue:GetChildren() do if t.Text:find("Tape") then label = t.Text end end end
	if label then break end
end
check(label and label:find("^Tape 1: 0:0%d:%d%d\nYour longest yet$") ~= nil, "under NO SIGNAL: %s", tostring(label):gsub("\n", " / "))
print("wrong", bad, "faults", e.faults or 0)
