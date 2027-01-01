--!strict
-- What a frame costs your device, for the notes: how long the picture takes, how long everything before it takes, and how much there is to draw.  Roblox counts all that itself.
local Stats = game:GetService("Stats")
local Cost = {}
-- what Roblox calls it, what we write, and times what.  Older versions of the app don't have all of them
local WHAT: { { any } } = {
	{ "RenderGPUFrameTime", "picture %.1f ms", 1000 }, { "RenderCPUFrameTime", "before it %.1f ms", 1000 }, { "HeartbeatTime", "scripts and physics %.1f ms", 1000 },
	{ "SceneDrawcallCount", "%.0f things drawn", 1 }, { "SceneTriangleCount", "%.0fk triangles", 0.001 }, { "ShadowsDrawcallCount", "shadows %.0f", 1 }, { "ShadowsTriangleCount", "%.0fk of them triangles", 0.001 },
}
local sum, n, k = table.create(#WHAT, 0), 0, 0
function Cost.step()
	-- now and then is enough
	k += 1
	if k % 20 > 0 then return end
	n += 1
	for i, w in WHAT do
		local ok, v = pcall(function(): any return (Stats :: any)[w[1]] end)
		sum[i] += ok and type(v) == "number" and v or 0
	end
end
function Cost.note(): string
	local out = {}
	for i, w in WHAT do
		table.insert(out, string.format(w[2], sum[i] / math.max(1, n) * w[3]))
		sum[i] = 0
	end
	n = 0
	return "a frame: " .. table.concat(out, ", ")
end
return Cost
