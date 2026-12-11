-- The Pacer's body: a point with a heading that follows a path. It speeds up and slows down at a limited rate and
-- can only turn so hard at speed (LAT_ACCEL), so at 30+ mph a sharp corner makes it brake, or slam into the wall.
--   body:moveTo(x, z) / body:direct(x, z) / body:halt()
--   body:step(dt) -> slammed speed (or 0)
-- look is a Roblox yaw: facing (-sin look, -cos look). Pure Luau.

local Body = {}
Body.__index = Body

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

local function yawTo(dx: number, dz: number): number
	return math.atan2(-dx, -dz)
end
Body.yawTo = yawTo

function Body.new(grid: any, nav: any, C: any, x: number, z: number)
	return setmetatable({
		grid = grid, nav = nav, C = C, x = x, z = z, look = 0, speed = 0, want = 0, path = nil :: any, pi = 1,
		arrived = true, stuck = false, progressT = 0, lastX = x, lastZ = z, vx = 0, vz = 0, faceYaw = nil :: number?,
		pathGoal = nil :: any,
	}, Body)
end

function Body.moveTo(self: any, x: number, z: number, opts: any?): boolean
	local path = self.nav:path(self.x, self.z, x, z, opts or { radius = self.C.RADIUS })
	if not path then
		self.path = nil
		self.arrived = true
		return false
	end
	self.path, self.pi, self.arrived, self.stuck = path, 1, false, false
	self.pathGoal = { x, z }
	self.progressT = 0
	return true
end

function Body.direct(self: any, x: number, z: number)
	self.path, self.pi, self.arrived = { { x, z } }, 1, false
	self.pathGoal = { x, z }
end

function Body.halt(self: any)
	self.path = nil
	self.arrived = true
	self.want = 0
end

function Body.face(self: any, yaw: number?)
	self.faceYaw = yaw
end

function Body.goalDist(self: any): number
	if not self.pathGoal then
		return 0
	end
	return math.sqrt((self.pathGoal[1] - self.x) ^ 2 + (self.pathGoal[2] - self.z) ^ 2)
end

function Body.step(self: any, dt: number): number
	local C, g = self.C, self.grid
	local want = self.want
	local tx, tz
	local cornerSpeed = math.huge
	if self.path and not self.arrived then
		local path = self.path
		-- skip ahead to any later waypoint it can already run straight at
		while self.pi < #path and g:clearPath(self.x, self.z, path[self.pi + 1][1], path[self.pi + 1][2], C.RADIUS) do
			self.pi += 1
		end
		local wp = path[self.pi]
		local d = math.sqrt((wp[1] - self.x) ^ 2 + (wp[2] - self.z) ^ 2)
		local reach = 1.2 + self.speed * 0.06
		if d < reach then
			if self.pi >= #path then
				self.arrived = true
			else
				self.pi += 1
				wp = path[self.pi]
				d = math.sqrt((wp[1] - self.x) ^ 2 + (wp[2] - self.z) ^ 2)
			end
		end
		if not self.arrived then
			tx, tz = wp[1], wp[2]
			-- the turn it will have to make at this waypoint: brake in time for it
			local nxt = path[self.pi + 1]
			if nxt then
				local a1 = yawTo(wp[1] - self.x, wp[2] - self.z)
				local a2 = yawTo(nxt[1] - wp[1], nxt[2] - wp[2])
				local turn = math.abs(wrap(a2 - a1))
				if turn > 0.35 then
					local vc = math.sqrt(C.LAT_ACCEL * 2.2) * math.clamp(1.25 - turn / math.pi, 0.35, 1)
					cornerSpeed = math.sqrt(vc * vc + 2 * C.BRAKE * math.max(0, d - 1.5))
				end
			else
				-- the end of the path: arrive, don't overshoot
				cornerSpeed = math.sqrt(2 * C.BRAKE * 0.6 * math.max(0, d - 0.5)) + 2
			end
		end
	end

	local target = 0
	if tx then
		local desired = yawTo(tx - self.x, tz - self.z)
		local err = wrap(desired - self.look)
		-- how fast it can swing round at this speed
		local maxTurn = math.min(9, C.LAT_ACCEL / math.max(self.speed, 1))
		if self.speed < 6 then
			maxTurn = 9
		end
		self.look = wrap(self.look + math.clamp(err, -maxTurn * dt, maxTurn * dt))
		-- facing the wrong way: slow down until it can turn
		local aim = math.clamp(1.2 - math.abs(err) / 1.6, 0.15, 1)
		target = math.min(want, cornerSpeed) * aim
	elseif self.faceYaw then
		local err = wrap(self.faceYaw - self.look)
		self.look = wrap(self.look + math.clamp(err, -6 * dt, 6 * dt))
	end
	if self.speed < target then
		self.speed = math.min(target, self.speed + C.ACCEL * dt)
	else
		self.speed = math.max(target, self.speed - C.BRAKE * dt)
	end

	local fx, fz = -math.sin(self.look), -math.cos(self.look)
	local ox, oz = self.x, self.z
	local nx, nz = ox + fx * self.speed * dt, oz + fz * self.speed * dt
	local cx, cz, hit = g:collide(nx, nz, C.RADIUS)
	local slam = 0
	if hit then
		-- scraping along a wall costs speed; hitting one head-on stops it dead
		local moved = math.sqrt((cx - ox) ^ 2 + (cz - oz) ^ 2)
		local intended = self.speed * dt
		if intended > 1e-3 then
			local keep = math.clamp(moved / intended, 0, 1)
			if keep < 0.55 and self.speed > 26 then
				slam = self.speed
			end
			self.speed *= 0.35 + 0.65 * keep
		end
	end
	self.vx, self.vz = (cx - ox) / dt, (cz - oz) / dt
	self.x, self.z = cx, cz

	-- stuck: wants to move but isn't getting anywhere
	if want > 1 and self.path and not self.arrived then
		self.progressT += dt
		if self.progressT > 1.2 then
			local d = math.sqrt((self.x - self.lastX) ^ 2 + (self.z - self.lastZ) ^ 2)
			self.stuck = d < 1.5
			self.progressT = 0
			self.lastX, self.lastZ = self.x, self.z
		end
	else
		self.stuck = false
		self.progressT = 0
		self.lastX, self.lastZ = self.x, self.z
	end
	return slam
end

return Body
