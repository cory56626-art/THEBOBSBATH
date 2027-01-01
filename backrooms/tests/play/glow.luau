-- PLACE=game.rbxl lune run tests/play/glow.luau : every pool room stood in once: what it costs (lights, shadows, moving pictures), and whether its light is the one it should have
local process, roblox = require("@lune/process"), require("@lune/roblox")
local e = require("./world")(process.env.PLACE or "game.rbxl")
local CF = roblox.CFrame
local RS = e.game:GetService("ReplicatedStorage")
local Pools, Glow = e:require(RS.Shared.Pools, "client"), e:require(RS.Shared.Glow, "client")
local Lighting = e.game:GetService("Lighting")
local function run(s) for _ = 1, math.ceil(s * 60) do e:frame(1 / 60) end end
run(1)
local bad, most = 0, { lights = 0, suns = 0, costs = 0, guis = 0 }
local part, of = tonumber(process.args[1]) or 1, tonumber(process.args[2]) or 1
local n_ = 0
for _, p in Pools.plans do
	for r, kind in p.kinds do
		n_ += 1
		if n_ % of ~= part % of then continue end
		-- the dry or shallow square nearest the middle of it
		local sx, sz, k, pick, best = 0, 0, 0, nil, math.huge
		for i = 0, p.n - 1 do for j = 0, p.n - 1 do if p.room[i * p.n + j + 1] == r then sx += i sz += j k += 1 end end end
		for i = 0, p.n - 1 do for j = 0, p.n - 1 do
			local x, z = (p.px * 24 + i + 0.5) * 6, (p.pz * 24 + j + 0.5) * 6
			if p.room[i * p.n + j + 1] == r and Pools.floor(x, z) and not ("oqO"):find(string.char(p.f[i * p.n + j + 1]), 1, true) then
				local d = (i - sx / k) ^ 2 + (j - sz / k) ^ 2
				if d < best then pick, best = { x, z }, d end
			end
		end end
		e.unwrap(e.player.Character).HumanoidRootPart.CFrame = CF.new(pick[1], 3, pick[2])
		run(2.2)
		local c = { lights = 0, suns = 0, costs = 0, guis = 0 }
		for _, q in e.game:GetService("Workspace"):GetDescendants() do
			local is = q.ClassName
			if (is == "PointLight" or is == "SpotLight" or is == "SurfaceLight") and q.Enabled then
				c.lights += 1
				if is == "SpotLight" and q.Parent.Name == "Lit" then c.suns += 1 end
				if q.Shadows then c.costs += is == "PointLight" and 3 or 1 end
			elseif is == "SurfaceGui" and q.Enabled and (q.Parent.Name == "Ripple" or q.Parent.Name == "Pool") then c.guis += 1 end
		end
		for w, v in c do most[w] = math.max(most[w], v) end
		local a, should = Lighting.Ambient, Glow.kinds and Glow.kinds[kind].ambient
		local fits = not should or math.abs(a.R - should[1]) + math.abs(a.G - should[2]) + math.abs(a.B - should[3]) < 0.03
		if not fits then bad += 1 end
		print(string.format("%s %-8s %-6s at %4d %4d: %2d lights, %d suns, shadows %2d, moving pictures %2d, ambient %.2f %.2f %.2f", fits and "ok    " or "WRONG ", p.name, kind, pick[1], pick[2], c.lights, c.suns, c.costs, c.guis, a.R, a.G, a.B))
	end
end
local faults = 0 for _ in e.faults or {} do faults += 1 end
print(string.format("most: %d lights, shadows %d, moving pictures %d.  wrong %d, faults %d", most.lights, most.costs, most.guis, bad, faults))
if bad + faults > 0 then process.exit(1) end
