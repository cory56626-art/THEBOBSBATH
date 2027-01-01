-- PLACE=game.rbxl lune run tests/play/onlooker.luau : the Still Life has somebody else, and you stand there and see it
local process, roblox = require("@lune/process"), require("@lune/roblox")
local e = require("./world")(process.env.PLACE or "game.rbxl", { uis = { TouchEnabled = true, KeyboardEnabled = true } })
local V, CF = roblox.Vector3, roblox.CFrame
local bad = 0
local function check(ok, ...) if not ok then bad += 1 end print((ok and "ok     " or "WRONG  ") .. string.format(...)) end
local function run(s, f) for _ = 1, math.ceil(s * 60) do e:frame(1 / 60) if f and f() then return true end end return false end
local RS, SS = e.game:GetService("ReplicatedStorage"), e.game:GetService("ServerScriptService").Server
local Still, Howl, Remains = e:require(e.client.Still, "client"), e:require(e.client.Howl, "client"), e:require(e.client.Remains, "client")
local Grip, Place, Body = e:require(RS.Shared.Grip, "client"), e:require(RS.Shared.Place, "client"), e:require(RS.Shared.Still, "client")
local Spots, Server = e:require(SS.Spots, "server"), e:require(SS.Still, "server")
Spots.may = function() return true end
local one local update = Server.update Server.update = function(self, ...) one = self return update(self, ...) end
run(4) e:join2("Mate") run(6)
local Go = RS.Net.Go
local pick for i, s in Spots.list do if s.name == "Still Life, comes for you" then pick = i end end
e:say2(Go, pick) run(1)
local function his() return e.unwrap(e.mate.Character).HumanoidRootPart end
local function root() return e.unwrap(e.player.Character).HumanoidRootPart end
local p = his().CFrame.Position
check(one.mode == "stand" and math.sqrt((one.x - p.X) ^ 2 + (one.z - p.Z) ^ 2) > 60, "he stands at the other end, somebody else at this one")
-- you stand beside them, out of his way, and look at them
local sx, sz = nil, nil
for a = 0, 31 do for r = 5, 15, 2 do local x, z = p.X + math.cos(a * math.pi / 16) * r, p.Z + math.sin(a * math.pi / 16) * r
	if not sx and Place.clear(p.X, p.Z, x, z) and math.abs((x - p.X) * (one.z - p.Z) - (z - p.Z) * (one.x - p.X)) / math.sqrt((one.x - p.X) ^ 2 + (one.z - p.Z) ^ 2) > 4 then sx, sz = x, z end
end end
check(sx ~= nil, "there is room beside them")
root().CFrame = CF.new(sx, 3, sz)
e.me.yaw, e.me.pitch = math.atan2(-(p.X - sx), -(p.Z - sz)), 0
local st = Still.state()
local function pose() local n = {} for i, b in st.bones do n[i] = b.Transform end return n end
local function jump(a, b) local m, at = 0, 0 for i = 1, #a do local _, q = (a[i].Rotation:Inverse() * b[i].Rotation):ToAxisAngle() local d = math.abs(q) + (a[i].Position - b[i].Position).Magnitude if d > m then m, at = d, i end end return m, at end
check(run(14, function() e.me.yaw = math.atan2(-(p.X - sx), -(p.Z - sz)) return one.mode == "catch" end), "he has them")
local t0, last, worst, where, script, hidden, low, high, apart, gone = e.now, pose(), 0, "", 0, 0, 99, 0, 0, 0
local rootAt = nil
run(Grip.DONE - 0.3, function()
	local u = e.now - t0
	if tostring(e.camera.CameraType):find("Scriptable") and e.camera.FieldOfView < 62 then script += 1 end
	local now = pose() local d, i = jump(last, now) if u > 0.3 and d > worst then worst, where = d, Body.bones[i] .. string.format(" at %.2f s", u) end last = now
	if rootAt and u > 0.2 then gone = math.max(gone, (st.root.CFrame.Position - rootAt).Magnitude) end rootAt = st.root.CFrame.Position
	local r = Remains.all[#Remains.all]
	if r then
		local head, seen, chest
		for _, q in r.limp.all do local b = e.unwrap(q) if b.Name == "Head" and b.ClassName ~= "Decal" then head, seen = b, q elseif b.Name == "Torso" then chest = b end end
		if head then
			local y = head.CFrame.Position.Y
			if u > 0.8 and u < Grip.SWING then high = math.max(high, y) hidden += seen.LocalTransparencyModifier > 0.5 and 1 or 0
				local hand = st.root.CFrame * CF.new(0, 7.2, -2) apart = math.max(apart, (hand.Position - head.CFrame.Position).Magnitude) end
			if u > Grip.SLAM + 0.3 then low = math.min(low, y) end
		end
	end
end)
check(#Remains.all == 1, "one body lies there (%d)", #Remains.all)
check(script == 0, "your own picture goes on (%d)", script)
check(hidden == 0, "you see their head (%d)", hidden)
check(high > 6 and high < 9, "he lifts them: their head is %.1f studs up", high)
check(apart < 3, "up in front of his face: %.1f studs at most", apart)
check(low > 0.2 and low < 1.5, "and then they lie on the floor: %.2f", low)
check(worst < 0.9, "nothing of him jumps: %.2f (%s)", worst, where)
check(gone < 1, "and he stays put: %.2f studs in a frame", gone)
run(4)
check(e.mate.Character ~= nil and not his().Anchored and math.sqrt((his().CFrame.Position.X - one.x) ^ 2 + (his().CFrame.Position.Z - one.z) ^ 2) > 40, "they wake up somewhere else")
run(6)
print("he:", one.mode, one.why)
-- and they leave while he has them
e:say2(Go, pick) run(3)
if run(16, function() return one.mode == "catch" end) then run(1) end
e:leave2() run(9)
check(one.mode ~= "catch", "they leave in the middle of it: he lets go (%s: %s)", one.mode, one.why)
check(Howl.state().shout < 0.1 or one.mode == "run", "and is quiet")
local f = e.faults or {} print("wrong", bad, "faults", #f) for i = 1, math.min(5, #f) do print(f[i]) end
process.exit((bad == 0 and #f == 0) and 0 or 1)
