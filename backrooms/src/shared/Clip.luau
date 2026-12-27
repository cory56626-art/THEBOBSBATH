--!strict
--!native
-- Unpacks the approved movement and answers one question: how is every bone turned at this moment?
local Clips = require(script.Parent.Clips)

local Clip = {}
local N, M = #Clips.bones, #Clips.moves
local SIZE = (N * 3 + M * 3) * 2

local CODE = {}
do
	local s = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	for i = 1, 64 do CODE[string.byte(s, i)] = i - 1 end
end

local function unpackText(chunks: { string }): buffer
	local text = table.concat(chunks)
	local n = #text // 4 * 3
	local out = buffer.create(n)
	local o = 0
	for i = 1, #text, 4 do
		local a, b, c, d = string.byte(text, i, i + 3)
		local v = CODE[a] * 262144 + CODE[b] * 4096 + (CODE[c] or 0) * 64 + (CODE[d] or 0)
		buffer.writeu8(out, o, v // 65536)
		buffer.writeu8(out, o + 1, v // 256 % 256)
		buffer.writeu8(out, o + 2, v % 256)
		o += 3
	end
	return out
end

export type Loaded = { frames: { { CFrame } }, hz: number, loop: boolean, count: number, dist: { number } }
local ready: { [string]: Loaded } = {}

local function load(name: string): Loaded
	if ready[name] then return ready[name] end
	local src = require(script.Parent.Clips:FindFirstChild(name)) :: any
	local b = unpackText(src.data)
	local K = 0.70711 / 16383
	local frames = table.create(src.frames)
	for i = 0, src.frames - 1 do
		local at = i * SIZE
		local pose = table.create(N)
		local px, py, pz = table.create(N, 0), table.create(N, 0), table.create(N, 0)
		for k, bone in Clips.moves do
			local q = at + N * 6 + (k - 1) * 6
			px[bone], py[bone], pz[bone] = buffer.readi16(b, q) / 4000, buffer.readi16(b, q + 2) / 4000, buffer.readi16(b, q + 4) / 4000
		end
		for j = 1, N do
			local q = at + (j - 1) * 6
			local r0, r1, r2 = buffer.readi16(b, q), buffer.readi16(b, q + 2), buffer.readi16(b, q + 4)
			local big = r0 % 2 + (r1 % 2) * 2
			local u, v, w = (r0 // 2) * K, (r1 // 2) * K, (r2 // 2) * K
			local g = math.sqrt(math.max(0, 1 - u * u - v * v - w * w))
			if big == 0 then pose[j] = CFrame.new(px[j], py[j], pz[j], g, u, v, w)
			elseif big == 1 then pose[j] = CFrame.new(px[j], py[j], pz[j], u, g, v, w)
			elseif big == 2 then pose[j] = CFrame.new(px[j], py[j], pz[j], u, v, g, w)
			else pose[j] = CFrame.new(px[j], py[j], pz[j], u, v, w, g) end
		end
		frames[i + 1] = pose
	end
	local c = { frames = frames, hz = src.hz, loop = src.loop, count = src.frames, dist = src.dist }
	ready[name] = c
	return c
end
Clip.load = load
Clip.bones = Clips.bones

-- writes the pose of a clip t seconds in into out
function Clip.pose(name: string, t: number, out: { CFrame })
	local c = load(name)
	local f = t * c.hz
	local i, j
	if c.loop then
		f %= c.count
		i = math.min(math.floor(f), c.count - 1)
		j = (i + 1) % c.count
	else
		f = math.clamp(f, 0, c.count - 1)
		i = math.floor(f)
		j = math.min(i + 1, c.count - 1)
	end
	local w = f - i
	local a, b = c.frames[i + 1], c.frames[j + 1]
	for k = 1, N do out[k] = a[k]:Lerp(b[k], w) end
end

function Clip.travelled(name: string, t: number): number
	local c = load(name)
	local f = math.clamp(t * c.hz, 0, #c.dist - 1)
	local i = math.min(math.floor(f), #c.dist - 2)
	return c.dist[i + 1] + (c.dist[i + 2] - c.dist[i + 1]) * (f - i)
end

local tmp = table.create(N)
local SIDE = math.rad(84)

-- how he stands in each mode, t seconds into it.  turn: how far round you are when he looks at you
function Clip.mode(mode: string, t: number, turn: number, Beat: any, out: { CFrame })
	if mode == "walk" or mode == "run" then
		Clip.pose(mode, Beat.at(mode, t), out)
	elseif mode == "rest" or mode == "halt" then
		-- the swing dies out, then he just breathes
		local w = math.clamp(t - 2, 0, 1)
		w = w * w * (3 - 2 * w)
		if w < 1 then Clip.pose(mode, t, out) end
		if w > 0 then
			Clip.pose("stand", t, tmp)
			for k = 1, N do out[k] = w < 1 and out[k]:Lerp(tmp[k], w) or tmp[k] end
		end
	elseif mode == "notice" then
		local w = math.clamp(math.abs(turn) / SIDE, 0, 1)
		Clip.pose("stand", t + 1.238, out)
		if w > 0 then
			Clip.pose(turn > 0 and "left" or "right", t, tmp)
			for k = 1, N do out[k] = out[k]:Lerp(tmp[k], w) end
		end
	elseif mode == "catch" then
		Clip.pose("grab", t, out)
	else
		Clip.pose("stand", t, out)
	end
end

return Clip
