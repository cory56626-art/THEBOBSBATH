--!strict
--!native
-- How it ends when he has you, second by second.  Everybody works the same thing out from where he stood when he touched somebody, so it needs no sending:
-- his hand over your face, up to his own, two pulls, and the third one takes your head off.  You are still looking out of it.  It looks down at the rest of you,
-- that falls over, he turns you to his face, and that is all.
local Place = require(script.Parent.Place)
local Clips = require(script.Parent.Clips)
local Clip = require(script.Parent:WaitForChild("Clips"):WaitForChild("kill") :: ModuleScript) :: any

local Kill = {}
local K = Clips.kill
Kill.PULL, Kill.AGAIN, Kill.RIP, Kill.LET, Kill.FACE, Kill.OFF, Kill.OVER = K.pull, K.again, K.rip, K.let, K.face, K.off, K.over
Kill.DONE = Kill.OFF + 2.1 -- and then you wake up: that long you see NO SIGNAL
Kill.HEAD = 3.3 -- studs in front of him, where your head is while he holds you
local REST = 0.5 -- the middle of a body that lies on its back
local DROP = 52 -- studs a second, every second: how it falls
local TIP = 0.66 -- seconds from standing to lying
local SEAT = Kill.RIP - 0.09 -- up to here the head is still on

export type Plan = { x: number, z: number, yaw: number, fall: number, room: number, rx: number, rz: number }

local function ss(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- where your eyes are, u seconds after the touch (level, looking the way he looks)
local way = Clip.lens
function Kill.lens(p: Plan, u: number): CFrame
	local f = math.clamp(u * 60, 0, #way / 3 - 1.001)
	local i = math.floor(f)
	f -= i
	local function k(n: number): number return way[i * 3 + n] + (way[i * 3 + 3 + n] - way[i * 3 + n]) * f end
	return CFrame.new(p.x, 0, p.z) * CFrame.Angles(0, p.yaw, 0) * CFrame.new(-k(2), k(3), -k(1))
end

-- the rest of you: the middle of your chest, facing him.  It hangs on your head until that comes off, on his other hand for a moment, and then on nothing.
-- And how far over it is: 0 upright, 1 on its back
function Kill.body(p: Plan, u: number): (CFrame, number)
	local held = Kill.lens(p, math.min(u, SEAT)) * CFrame.Angles(0, math.pi, 0) * CFrame.new(0, -2.1, -0.18)
	if u <= SEAT then
		-- your feet are on the floor until he has lifted you off it
		if held.Y < 3 then held += Vector3.new(0, 3 - held.Y, 0) end
		return held, 0
	end
	if u <= Kill.LET then return held * CFrame.new(0, -0.35 * ss((u - SEAT) / 0.1), 0), 0 end
	held *= CFrame.new(0, -0.35, 0)
	local t = u - Kill.LET
	local high = held.Y - 3
	local lands = math.sqrt(2 * math.max(0, high) / DROP)
	-- its feet hit the floor, and there is nobody in it to stand on them
	local over = math.clamp((t - lands + 0.08) / TIP, 0, 1) ^ 2.1
	local since = t - lands + 0.08 - TIP
	if since > 0 then over -= 0.07 * math.exp(-since * 7) * math.abs(math.sin(since * 13)) end
	local back = Vector3.new(-math.sin(p.fall), 0, -math.cos(p.fall))
	local own = Vector3.new(-math.sin(p.yaw), 0, -math.cos(p.yaw))
	local a = over * math.pi / 2
	local fold = math.sin(math.min(1, over * 1.6) * math.pi) * 0.55 -- the knees give first
	local foot = Vector3.new(held.X, 0, held.Z)
	local up = back * math.sin(a) + Vector3.yAxis * math.cos(a)
	local y = math.max(3 - fold, 3 + high - 0.5 * DROP * t * t)
	if t > lands then y = 3 - fold end
	local at = foot + back * (math.sin(a) * 2.6 * math.min(1, p.room / 5)) + Vector3.new(0, y * math.cos(a) + REST * math.sin(a), 0)
	-- facing him; the more it has fallen, the more it faces the way it fell from
	local w = ss(over * 2)
	local face = -(own * (1 - w) + back * w)
	face = (face - up * face:Dot(up))
	if over > 0.97 then face = Vector3.yAxis - up * up.Y end
	face = face.Unit
	return CFrame.fromMatrix(at, face:Cross(up), up), over
end

-- x, z, yaw: where he stands when he has you.  And which way the rest of you falls: on its back, away from him, unless there is a wall
function Kill.plan(x: number, z: number, yaw: number): Plan
	local bx, bz = x - math.sin(yaw) * Kill.HEAD, z - math.cos(yaw) * Kill.HEAD
	local fall, room = yaw, 0
	for _, deg in { 0, 25, -25, 50, -50, 75, -75, 100, -100 } do
		local a = yaw + math.rad(deg)
		local free = 0
		for _, far in { 5.2, 3.8, 2.4 } do
			if Place.clear(bx, bz, bx - math.sin(a) * far, bz - math.cos(a) * far, 0.7) then free = far break end
		end
		if free > room then fall, room = a, free end
		if room > 5 then break end
	end
	-- and your head, which he drops afterwards: next to your legs, on the side where there is room
	local p = { x = x, z = z, yaw = yaw, fall = fall, room = room, rx = bx, rz = bz }
	local lies = Kill.body(p, Kill.LET + 3)
	for _, way in { { 2.1, -1.6 }, { -2.1, -1.6 }, { 1.7, -3.1 }, { -1.7, -3.1 }, { 0, -4 } } do
		local q = lies * Vector3.new(way[1], way[2], 0)
		p.rx, p.rz = q.X, q.Z
		if (q.X - x) ^ 2 + (q.Z - z) ^ 2 > 1.5 ^ 2 and Place.clear(bx, bz, q.X, q.Z, 0.6) then break end
	end
	return p
end

-- where he is, which clip he plays, how far into it
function Kill.at(p: Plan, u: number): (number, number, number, string, number)
	return p.x, p.z, p.yaw, "kill", math.min(u, Kill.OVER)
end

return Kill
