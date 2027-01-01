-- PLACE=game.rbxl lune run tests/play/across.luau : from one end of the office to the other.  Whatever you can see of it is lit, also on a device that has given up most of its lamps
local e = require("./world")(require("@lune/process").env.PLACE or "game.rbxl")
for i = 1, 30 do e:frame(1/60) end
local L, H = e:require(e.client.Lamps, "client"), e:require(e.client.Halls, "client")
local Shared = e.game:GetService("ReplicatedStorage").Shared
local P, O, Rooms = e:require(Shared.Place, "client"), e:require(Shared.Office, "client"), e:require(Shared.Rooms, "client")
local V = require("@lune/roblox").Vector3
local wrong = 0
local function check(ok, ...) local s = string.format(...) if ok then print("ok     " .. s) else wrong += 1 print("WRONG  " .. s) end end
-- every lamp of the office that is not broken
local lamps = {}
for a = 0, O.side - 1 do for b = 0, O.side - 1 do for _, l in Rooms.at(O.px + a, O.pz + b).lamps do if l[3] > 0 then table.insert(lamps, l) end end end end
local X0, Z0 = O.area[1], O.area[2]
local now = 2000
for _, q in { { "the long hall from its south end", 252, 160 }, { "the long hall from its north end", 246, 8 }, { "the corridor from its north end", 186, 9 }, { "the corridor from its south end", 186, 281 }, { "the cross hallway from the west", 6, 126 }, { "the boss's room", 200, 190 } } do
	for ease = 1, 4, 3 do
		L.ease = ease
		now += 20
		local x, z = X0 + q[2], Z0 + q[3]
		H.step(now, x, z, 0, 0, true)
		for k = 1, 90 do H.step(now + k / 60, x, z, 0, 0, false) L.step(now + k / 60, 1/60, V.new(x, 4, z), k == 1) end
		-- which ones shine, by where they are
		local on = {}
		for _, p in e.workspace.Rooms.Walls:GetDescendants() do
			if p.Name == "Glow" and p:IsA("Light") and p.Parent:IsA("BasePart") and p.Enabled and p.Brightness > 0.02 then
				local at = p.Parent:GetAttribute("At") or p.Parent.CFrame.Position
				on[math.round(at.X) .. " " .. math.round(at.Z)] = true
			end
		end
		local see, lit, far = 0, 0, 0
		for _, l in lamps do
			local d = math.sqrt((l[1] - x) ^ 2 + (l[2] - z) ^ 2)
			if l[3] == 1 and P.clear(x, z, l[1], l[2]) then
				see += 1
				if on[math.round(l[1]) .. " " .. math.round(l[2])] then lit += 1 far = math.max(far, d) end
			end
		end
		check(see > 1 and lit == see, "%s (step %d): you see %d lights, %d are on, the furthest %.0f studs away; %d lit in all", q[1], ease, see, lit, far, L.lit)
	end
end
-- a device that gets slow gives up shadows first, and gets it all back
L.ease = 1
for i = 1, 30 * 20 do L.beat(1 / 30) end
check(L.ease == 4, "20 s at 30 frames a second: step %d", L.ease)
for i = 1, 60 * 100 do L.beat(1 / 60) end
check(L.ease == 1, "100 s at 60: step %d again", L.ease)
local changes, was = 0, L.ease
for i = 1, 600 do -- a device that can't do step 1 but can do step 2
	for _ = 1, 60 do L.beat(L.ease == 1 and 1 / 40 or 1 / 60) end
	if L.ease ~= was then changes, was = changes + 1, L.ease end
end
check(changes <= 12, "one that can't quite do it goes back and forth %d times in 10 minutes", changes)
print("wrong " .. wrong .. " faults " .. #e.faults)
if wrong > 0 or #e.faults > 0 then error("no") end
