--!strict
-- The end when the Still Life has you, and the times of it, so every screen and the server agree on them.  His hand closes over your head and takes you up to his face;
-- he screams at you from a hand's breadth away; then he turns round with you and puts you into the floor
local Place = require(script.Parent.Place)
local Grip = {
	STAND = 4.6, -- studs from you, where he stands when he has you
	TOUCH = 4.2, -- and so near the hand is enough
	LIFT = 0.12, -- seconds: his hand is shut, and you leave the floor
	FACE = 0.62, -- you are up there
	SWING = 2.55, -- and round
	SLAM = 2.92, -- the floor
	OFF = 4.1, -- no signal
	DONE = 6.2, -- the next tape
}
-- where he stands for it: on the side he came from
function Grip.spot(px: number, pz: number, x: number, z: number): (number, number, number)
	local dx, dz = x - px, z - pz
	local d = math.sqrt(dx * dx + dz * dz)
	if d < 0.01 then dx, dz, d = 0, 1, 1 end
	local a = math.atan2(dx, dz)
	for _, turn in { 0, 0.35, -0.35, 0.75, -0.75, 1.3, -1.3, 2, -2, 2.8 } do
		for _, far in { Grip.STAND, Grip.STAND - 0.9 } do
			local sx, sz = px + math.sin(a + turn) * far, pz + math.cos(a + turn) * far
			if Place.clear(px, pz, sx, sz, 1.1) then return sx, sz, math.atan2(sx - px, sz - pz) end
		end
	end
	return x, z, a
end
-- how far round he turns with you (radians, to his left is more): where there is room to put you down
function Grip.round(x: number, z: number, yaw: number): number
	local best, pick = -1, 2.4
	for _, t in { 2.4, -2.4, 1.9, -1.9, 1.4, -1.4, 2.9, 0.9, -0.9 } do
		local a = yaw + t
		local free = 0
		for _, far in { 6.4, 5.4, 4.4 } do
			if Place.clear(x, z, x - math.sin(a) * far, z - math.cos(a) * far, 0.9) then free = far break end
		end
		if free > best then best, pick = free, t end
		if free > 6 then break end
	end
	return pick
end
return Grip
