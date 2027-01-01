-- PLACE=game.rbxl lune run tests/play/shade.luau : the light of your own flashlight starts at your eyes, and your arm swings through it.  So while it is up nothing of your real body may throw a shadow
-- (the user's brother saw "my own arms keep flashing on my screen far away when im walking"), and with it off you have yours back, like everybody
local e = require("./world")(require("@lune/process").env.PLACE or "game.rbxl")
local roblox = require("@lune/roblox")
local V = roblox.Vector3
local Torch, Zoom = e:require(e.client.Torch, "client"), nil
local Brain = e:require(e.game:GetService("ServerScriptService").Server.Brain, "server") Brain.sees = function() return false end
local bad = 0
local function check(ok, ...) if not ok then bad += 1 end print((ok and "ok     " or "WRONG  ") .. string.format(...)) end
local function run(s, f) for _ = 1, s * 60 do e:frame(1 / 60) if f then f() end end end
run(2)
local function parts() local out = {} for _, d in e.unwrap(e.player.Character):GetDescendants() do if d:IsA("BasePart") then table.insert(out, d) end end return out end
local function throws() local n = 0 for _, d in parts() do if e.wrap(d).CastShadow then n += 1 end end return n end
-- what of you is in the beam now, whether it throws a shadow or not (and your head, which the light is inside of, counts for nothing)
local ws = e.unwrap(e.game:GetService("Workspace"))
local function beam()
	local hit = {}
	local lamp = nil
	for _, t in ws:GetChildren() do if t.Name == "Torch" then lamp = t.Beam end end
	if not lamp then return hit, 0 end
	local at, n = lamp.CFrame, 0
	for a = 0, 11 do for r = 1, 3 do
		local t = math.tan(math.rad(15)) * r / 3
		local d = at:VectorToWorldSpace(V.new(t * math.cos(a * math.pi / 6), t * math.sin(a * math.pi / 6), -1)).Unit
		for _, p in parts() do
			if p.Name == "Head" or p.Transparency >= 1 then continue end
			local o, q, h = p.CFrame:PointToObjectSpace(at.Position), p.CFrame:VectorToObjectSpace(d), p.Size / 2
			local t0, t1 = 0, 1e9
			for _, k in { "X", "Y", "Z" } do
				if math.abs(q[k]) < 1e-9 then if math.abs(o[k]) > h[k] then t1 = -1 end
				else local x, y = (-h[k] - o[k]) / q[k], (h[k] - o[k]) / q[k] if x > y then x, y = y, x end t0, t1 = math.max(t0, x), math.min(t1, y) end
			end
			if t0 < t1 then hit[p.Name] = true if e.wrap(p).CastShadow then n += 1 end end
		end
	end end
	return hit, n
end
local all = #parts()
check(throws() > 5, "without the flashlight %d of your %d parts throw a shadow", throws(), all)
local had = throws()
Torch.set(true) run(0.1)
check(throws() == 0, "light on: none of them")
local seen, shadows = {}, 0
for _, how in { { "standing", 0, 0, 0 }, { "walking", -1, 0, 0 }, { "walking and turning", -1, 0.03, -0.15 }, { "looking down", -1, -0.03, -0.45 } } do
	e.me.move, e.me.spin, e.me.pitch = how[2] ~= 0 and V.new(0, 0, how[2]) or nil, how[3] ~= 0 and how[3] or nil, how[4]
	run(2.5, function() local hit, n = beam() shadows += n for k in hit do seen[k] = true end end)
end
local names = {} for k in seen do table.insert(names, k) end table.sort(names)
check(#names > 0 and shadows == 0, "walking and turning, these of you go through the beam: %s.  Shadows they throw: %d", table.concat(names, ", "), shadows)
e.me.move, e.me.spin, e.me.pitch = nil, nil, 0
-- something you wear that comes in late
local hat = roblox.Instance.new("Part") hat.Name = "Handle" hat.Size = V.new(1, 1, 1) hat.CFrame = e.unwrap(e.player.Character).Head.CFrame hat.Parent = e.unwrap(e.player.Character)
run(1.5) check(throws() == 0, "a hat that comes in later: neither")
Torch.set(false) run(1) check(throws() == had + 1, "light off: all of them again (%d)", throws())
-- caught with the light on: the body you see then has its shadow
Torch.set(true) run(0.5)
Torch.shade(nil, false) check(throws() == had + 1, "and when he has you as well")
local n = 0 for _, f in e.faults do n += 1 print(f) end
print("wrong", bad, "faults", #e.faults)
if bad + n > 0 then require("@lune/process").exit(1) end
