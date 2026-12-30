-- a second person in the same place: joins in the middle, gets caught too, leaves in the middle
local e = require("./world")(require("@lune/process").env.PLACE or "game.rbxl")
math.randomseed(3)
local V = require("@lune/roblox").Vector3
local Him = e:require(e.client.Him, "client")
local P = e:require(e.game:GetService("ReplicatedStorage").Shared.Place, "client")
local got = {}
e.toMate = function(n) got[n] = (got[n] or 0) + 1 end
local net = e.game:GetService("ReplicatedStorage").Net
local mateCaught, last, lives = 0, "", 0
local t = 0
for i = 1, 60 * 170 do
	t += 1 / 60
	if i == 60 * 5 then e:join2("Friend") end
	if i == 60 * 100 then e:leave2() print("friend left while he was", Him.now.mode) end
	-- the friend stands right by him all the time
	if e.mate and e.mate.Character and i % 6 == 0 then
		local r = e.mate.Character:FindFirstChild("HumanoidRootPart")
		if r and not r.Anchored and Him.now.mode ~= "catch" and Him.now.mode ~= "stand" then local h = Him.root.Position local x, z = P.push(h.X + 12, h.Z, 1) r.CFrame = require("@lune/roblox").CFrame.new(x, 3, z) end
	end
	local m = Him.now.mode
	if m ~= last then last = m if m == "catch" then print(string.format("%.0f s caught %s", t, Him.now.who == 1 and "you" or "somebody else")) end end
	e:frame(1 / 60)
end
for k, v in got do print("friend was told", k, v) end
local n = 0 for _ in e.faults do n += 1 end print("faults", n)
