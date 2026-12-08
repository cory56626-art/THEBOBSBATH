-- Kinematic movement for server-run bodies (bots and AI entities): no physics, no Humanoid. Follows a path with
-- limited turning and acceleration (smooth, no jitter), slows for sharp turns and arrival, slides along walls and
-- notices when it is stuck. Pure Luau (tested outside Roblox).
-- Yaw follows Roblox: facing (-sin yaw, -cos yaw), so yaw = atan2(-dx, -dz).

local Mover = {}
Mover.__index = Mover

local TAU = math.pi * 2

local function wrap(a: number): number
	a = (a + math.pi) % TAU
	if a < 0 then
		a += TAU
	end
	return a - math.pi
end
Mover.wrap = wrap

export type Mover = typeof(setmetatable({} :: {
	x: number, z: number, yaw: number, look: number, speed: number, vx: number, vz: number,
	radius: number, accel: number, decel: number, turnRate: number, want: number,
	path: { { number } }?, i: number, faceX: number?, faceZ: number?,
	stuckTime: number, stuck: boolean, arrived: boolean, frozen: boolean,
}, Mover))

function Mover.new(x: number, z: number, opts: any?): Mover
	local o = opts or {}
	return setmetatable({
		x = x, z = z, yaw = o.yaw or 0, look = o.yaw or 0, speed = 0, vx = 0, vz = 0,
		radius = o.radius or 1.3, accel = o.accel or 28, decel = o.decel or 45, turnRate = o.turnRate or 7,
		want = 0, path = nil, i = 1, faceX = nil, faceZ = nil,
		stuckTime = 0, stuck = false, arrived = true, frozen = false,
	}, Mover) :: any
end

function Mover.setPath(self: Mover, path: { { number } }?)
	self.path = path
	self.i = 1
	self.arrived = path == nil or #path == 0
	self.stuck = false
	self.stuckTime = 0
end

function Mover.stop(self: Mover)
	self.path = nil
	self.arrived = true
	self.want = 0
end

-- keep looking at a point while moving (e.g. backing away from something), or nil
function Mover.face(self: Mover, x: number?, z: number?)
	self.faceX, self.faceZ = x, z
end

function Mover.goal(self: Mover): (number?, number?)
	local p = self.path
	if p and #p > 0 then
		return p[#p][1], p[#p][2]
	end
	return nil, nil
end

function Mover.remaining(self: Mover): number
	local p = self.path
	if not p or self.arrived then
		return 0
	end
	local len, px, pz = 0, self.x, self.z
	for k = self.i, #p do
		len += math.sqrt((p[k][1] - px) ^ 2 + (p[k][2] - pz) ^ 2)
		px, pz = p[k][1], p[k][2]
	end
	return len
end

function Mover.step(self: Mover, grid: any, dt: number)
	local path = self.path
	local tx, tz = nil, nil
	local last = false
	if path and not self.arrived then
		-- advance past reached waypoints, and skip ahead when the next one is already in clear view
		while self.i <= #path do
			local wp = path[self.i]
			local d = math.sqrt((wp[1] - self.x) ^ 2 + (wp[2] - self.z) ^ 2)
			local isLast = self.i == #path
			if d < (if isLast then 0.8 else 1.6) then
				self.i += 1
			elseif not isLast and grid:clearPath(self.x, self.z, path[self.i + 1][1], path[self.i + 1][2], self.radius) then
				self.i += 1
			else
				break
			end
		end
		if self.i > #path then
			self.arrived = true
		else
			tx, tz = path[self.i][1], path[self.i][2]
			last = self.i == #path
		end
	end

	local target = 0
	if tx and not self.frozen then
		local dx, dz = tx - self.x, tz - self.z
		local dist = math.sqrt(dx * dx + dz * dz)
		local desired = math.atan2(-dx, -dz)
		local diff = wrap(desired - self.yaw)
		local turn = self.turnRate * dt
		self.yaw = wrap(self.yaw + math.clamp(diff, -turn, turn))
		target = self.want
		local ad = math.abs(diff)
		if ad > 1.3 then
			target *= 0.25 -- sharp turn: nearly stop and turn, like a person would
		elseif ad > 0.6 then
			target *= 0.65
		end
		if last and dist < 4 then
			target = math.min(target, math.max(1.5, self.want * dist / 4))
		end
	end
	if target > self.speed then
		self.speed = math.min(target, self.speed + self.accel * dt)
	else
		self.speed = math.max(target, self.speed - self.decel * dt)
	end

	local ox, oz = self.x, self.z
	if self.speed > 0.01 then
		local nx = self.x - math.sin(self.yaw) * self.speed * dt
		local nz = self.z - math.cos(self.yaw) * self.speed * dt
		self.x, self.z = grid:collide(nx, nz, self.radius)
	end
	self.vx, self.vz = (self.x - ox) / dt, (self.z - oz) / dt

	-- where the body looks: a face target if set, otherwise where it is going
	local lookYaw = self.yaw
	if self.faceX then
		lookYaw = math.atan2(-((self.faceX :: number) - self.x), -((self.faceZ :: number) - self.z))
	end
	local ld = wrap(lookYaw - self.look)
	local lt = 9 * dt
	self.look = wrap(self.look + math.clamp(ld, -lt, lt))

	-- stuck: trying to move but barely moving
	local actual = math.sqrt(self.vx * self.vx + self.vz * self.vz)
	if target > 2 and actual < target * 0.3 then
		self.stuckTime += dt
		if self.stuckTime > 1.2 then
			self.stuck = true
		end
	else
		self.stuckTime = math.max(0, self.stuckTime - dt * 2)
		if self.stuckTime == 0 then
			self.stuck = false
		end
	end
end

-- move straight towards a point (no path), used for the final lunge of a chase in plain view
function Mover.direct(self: Mover, x: number, z: number)
	self.path = { { x, z } }
	self.i = 1
	self.arrived = false
end

function Mover.speedNow(self: Mover): number
	return math.sqrt(self.vx * self.vx + self.vz * self.vz)
end

function Mover.distTo(self: Mover, x: number, z: number): number
	return math.sqrt((x - self.x) ^ 2 + (z - self.z) ^ 2)
end

return Mover
