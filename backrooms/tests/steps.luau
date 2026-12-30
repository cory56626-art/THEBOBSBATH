-- cloud.py run tests/steps.luau VERSION : wet footprints and the longest tape on Roblox's own machines
local RS, SP, SSS = game:GetService("ReplicatedStorage"), game:GetService("StarterPlayer"), game:GetService("ServerScriptService")
local Wet = require(RS.Shared.Wet)
local Prints = require(SP.StarterPlayerScripts.Client.Prints)
local out, bad = {}, 0
local function check(ok, ...) if not ok then bad += 1 end table.insert(out, (ok and "ok " or "WRONG ") .. string.format(...)) end
local feet, n = Wet.new(), 0
Wet.step(feet, 0, 1 / 60, 0, 0, -2)
for i = 1, 300 do
	local p = Wet.step(feet, i / 60, 1 / 60, i * 0.2, 0, nil)
	if p then n += 1 Prints.add(p) end
end
Prints.step(5)
local marks = {}
for _, p in workspace:GetChildren() do if p.Name == "Wet" then table.insert(marks, p) end end
check(n > 10 and #marks == n * 2, "%d footprints, %d shapes", n, #marks)
local flat, seen, solid = 0, 0, 0
for _, p in marks do
	if math.abs(p.ExtentsSize.Y - p.Size.X) < 0.001 or math.abs(p.CFrame.RightVector.Y) > 0.999 then flat += 1 end
	if p.Transparency < 0.95 then seen += 1 end
	if p.CanCollide or p.CanQuery or p.CanTouch then solid += 1 end
end
check(flat == #marks and seen > 10 and solid == 0, "%d lie flat, %d can be seen, %d are in the way", flat, seen, solid)
Prints.step(60)
local left = 0 for _, p in workspace:GetChildren() do if p.Name == "Wet" then left += 1 end end
check(left == 0, "%d left once dry", left)
local ok, why = pcall(function() local Best = require(SSS.Server.Best) return Best.of end)
check(ok, "the longest tape loads %s", ok and "" or tostring(why))
return (bad == 0 and "all right | " or "WRONG | ") .. table.concat(out, " | ")
