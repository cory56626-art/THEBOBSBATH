--!strict
-- Weapons, server side. Clients ask (Use: { w = weapon id, target = Vector3, part = Instance? }); the server checks
-- you hold that weapon and it's off cooldown, works out what you hit and does it.
--   local combat = Combat.new(ctx)   ctx = { dummies, fx, reward, owns = function(player, id), props = Folder? }
--   combat:use(player, msg)          combat:hold(player, pos)          combat:release(player)
--   combat:update(dt)                -- projectiles and held dummies
-- Melee hits whatever part of a dummy is nearest your swing (or the part you tapped, if it's in reach). Guns are
-- hitscan from your head toward where you tapped. The grenade is a real object on a ballistic arc; the rocket
-- flies straight. The Grabber holds a dummy by the exact point you tapped, with a strong but not infinite pull,
-- so it swings and drags like a real body; tap again to throw it.

local RS = game:GetService("ReplicatedStorage")
local T = require(script.Parent:WaitForChild("Telemetry"))
local Weapons = require(RS:WaitForChild("Weapons"))

local Combat = {}
Combat.__index = Combat

local GRAV = workspace.Gravity

type Shot = { part: BasePart, pos: Vector3, vel: Vector3, owner: Player, weapon: any, born: number, kind: string, fuse: number? }

function Combat.new(ctx: any)
	local self = setmetatable({}, Combat)
	self.ctx = ctx
	self.cool = {} :: { [Player]: { [string]: number } }
	self.held = {} :: { [Player]: any }
	self.shots = {} :: { Shot }
	return self
end

local function charOf(player: Player): (Model?, BasePart?, BasePart?)
	local c = player.Character
	if not c then
		return nil
	end
	local hrp = c:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = c:FindFirstChild("Head") :: BasePart?
	local hum = c:FindFirstChildOfClass("Humanoid")
	if not hrp or not head or not hum or hum.Health <= 0 then
		return nil
	end
	return c, hrp, head
end

local function equipped(player: Player, id: string): Tool?
	local c = player.Character
	local t = c and c:FindFirstChildOfClass("Tool")
	if t and t:GetAttribute("WeaponId") == id then
		return t
	end
	return nil
end

local function vec(v: any): Vector3?
	if typeof(v) == "Vector3" and v.X == v.X and v.Y == v.Y and v.Z == v.Z and v.Magnitude < 1e5 then
		return v
	end
	return nil
end

function Combat.ready(self: any, player: Player, w: any): boolean
	local now = os.clock()
	local c = self.cool[player]
	if not c then
		c = {}
		self.cool[player] = c
	end
	if now < (c[w.id] or 0) then
		return false
	end
	c[w.id] = now + w.cooldown * 0.9 -- a little slack for latency
	return true
end

function Combat.exclude(self: any, player: Player): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local list: { Instance } = {}
	if player.Character then
		table.insert(list, player.Character)
	end
	if self.ctx.fxFolder then
		table.insert(list, self.ctx.fxFolder)
	end
	params.FilterDescendantsInstances = list
	return params
end

-- ------------------------------------------------------------------------------------------------ melee
function Combat.melee(self: any, player: Player, w: any, target: Vector3, tapped: Instance?)
	local _, hrp, head = charOf(player)
	if not hrp or not head then
		return
	end
	local dummies = self.ctx.dummies
	local aim = target - head.Position
	local flat = Vector3.new(aim.X, 0, aim.Z)
	if flat.Magnitude < 0.1 then
		flat = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
	end
	flat = flat.Unit
	-- the part you tapped, if it's in reach
	local best: BasePart?, bd = nil, math.huge
	if tapped and tapped:IsA("BasePart") and dummies:find(tapped) then
		local dist = (tapped.Position - hrp.Position).Magnitude
		if dist <= w.range + 2.5 then
			best = tapped
		end
	end
	if not best then
		-- otherwise whatever is nearest in front of you
		local center = hrp.Position + flat * (w.range * 0.55)
		local op = OverlapParams.new()
		op.FilterType = Enum.RaycastFilterType.Include
		op.FilterDescendantsInstances = { self.ctx.dummyFolder }
		for _, p in workspace:GetPartBoundsInRadius(center, w.range * 0.75, op) do
			if p.Name ~= "HumanoidRootPart" and dummies:find(p) then
				local rel = p.Position - hrp.Position
				local ahead = rel:Dot(flat)
				local score = rel.Magnitude - ahead * 0.6
				if ahead > -0.5 and score < bd then
					best, bd = p, score
				end
			end
		end
	end
	self.ctx.fx("swing", { player = player, weapon = w.id })
	local who = T.tag(player)
	if not best then
		-- why it missed: how far the nearest dummy was, against the reach
		local near, nd = nil, math.huge
		for _, o in dummies.list do
			if o.state ~= "dead" and o.hrp then
				local dist = (o.hrp.Position - hrp.Position).Magnitude
				if dist < nd then
					near, nd = o, dist
				end
			end
		end
		local why = if not near then "no dummies at all" elseif nd > w.range + 3 then "out of reach" else "beside it"
		T.count("miss." .. w.id)
		T.sample("miss", "combat", ("%s %s swung at air: %s (nearest %s %.1f studs, reach %d%s)"):format(who, w.id, why,
			if near then near.model.Name else "-", nd, w.range,
			if tapped then ", tapped " .. tapped.Name else ""))
		return
	end
	local d = dummies:find(best)
	if not d then
		return
	end
	T.count("hit." .. w.id)
	T.sample("hit", "combat", ("%s %s -> %s %s at %.1f studs (%s, %s)"):format(who, w.id, d.model.Name, best.Name,
		(best.Position - hrp.Position).Magnitude, if best == tapped then "tapped" else "auto-aim",
		d.state))
	local up = if w.id == "sledge" then 0.55 elseif w.id == "bat" then 0.3 else 0.18
	local dir = (flat + Vector3.new(0, up, 0)).Unit
	local amount = w.damage * (0.85 + math.random() * 0.3)
	-- where the blow lands: where you tapped on that part, or else straight in from your side. A blade opens what's
	-- near the skin; a blow reaches what's under it (bones don't stop the force).
	local cut = w.hurt == "cut"
	local power = w.power or (if cut then 0.45 else 0.55)
	local thick = if cut then 0.08 else 0.3
	local cost = if cut then 1 else 0
	local path, part, at
	if tapped == best and (target - best.Position).Magnitude < best.Size.Magnitude then
		local aim = target - head.Position
		if aim.Magnitude > 0.1 then
			path, part, at = dummies:trace(d, target - aim.Unit * 3, aim.Unit, power, thick, best, cost)
		end
	end
	if not part then
		path, part, at = dummies:trace(d, best.Position - dir * 4, dir, power, thick, best, cost)
	end
	dummies:hit(d, best, amount, w.hurt, dir, w.knock, at or best.Position, player, w.id, if part and path then path.hits else nil)
end

-- ------------------------------------------------------------------------------------------------ guns
function Combat.gun(self: any, player: Player, w: any, target: Vector3)
	local _, hrp, head = charOf(player)
	if not hrp or not head then
		return
	end
	local origin = head.Position + Vector3.new(0, 0.2, 0)
	local tool = equipped(player, w.id)
	local muzzle = tool and tool:FindFirstChild("Muzzle", true) :: Attachment?
	local from = if muzzle then muzzle.WorldPosition else origin
	local aim = (target - origin)
	if aim.Magnitude < 0.5 then
		aim = hrp.CFrame.LookVector
	end
	aim = aim.Unit
	local params = self:exclude(player)
	local hits = {}
	local hitAny = false
	for i = 1, (w.pellets or 1) do
		local dir = aim
		if w.spread then
			local s = math.rad(w.spread)
			local cf = CFrame.lookAt(Vector3.zero, aim) * CFrame.Angles((math.random() - 0.5) * 2 * s, (math.random() - 0.5) * 2 * s, 0)
			dir = cf.LookVector
		end
		local r = workspace:Raycast(origin, dir * w.range, params)
		local endPos = if r then r.Position else origin + dir * w.range
		-- a dummy: follow the round into the body. If it only crossed the hidden box round a limb, not the body you
		-- can see, it carries on past.
		local d = r and self.ctx.dummies:find(r.Instance)
		local tries = 0
		local past: RaycastParams? = nil
		while r and d and tries < 3 do
			local path, part, at = self.ctx.dummies:trace(d, origin, dir, w.power or 3, 0)
			if part and at then
				hitAny = true
				endPos = at
				T.count("hit." .. w.id)
				local amount = w.damage * (0.9 + math.random() * 0.2)
				self.ctx.dummies:hit(d, part, amount, w.hurt, dir, w.knock, at, player, w.id, path.hits)
				local through = {}
				for _, h in path.hits do
					table.insert(through, h.def.name)
				end
				T.sample("hit", "combat", ("%s %s -> %s %s at %.0f studs: %s%s"):format(T.tag(player), w.id, d.model.Name,
					part.Name, (at - origin).Magnitude, if #through > 0 then table.concat(through, ", ") else "flesh",
					if path.stopped then " (stayed in)" else " (went through)"))
				break
			end
			tries += 1
			T.count("graze." .. w.id)
			local again = past or self:exclude(player)
			past = again
			again:AddToFilter(d.model)
			r = workspace:Raycast(origin, dir * w.range, again)
			endPos = if r then r.Position else origin + dir * w.range
			d = r and self.ctx.dummies:find(r.Instance)
		end
		table.insert(hits, { from = from, to = endPos })
		if r and not d then
			if r.Instance:IsA("BasePart") and not r.Instance.Anchored then
				r.Instance:ApplyImpulseAtPosition(dir * w.knock * 0.5 * r.Instance:GetMass(), r.Position)
				self.ctx.fx("spark", { pos = r.Position, normal = r.Normal, material = r.Material })
			else
				self.ctx.fx("spark", { pos = r.Position, normal = r.Normal, material = r.Material })
			end
		end
	end
	if not hitAny then
		T.count("miss." .. w.id)
	end
	self.ctx.fx("shot", { player = player, weapon = w.id, hits = hits })
end

-- ------------------------------------------------------------------------------------------------ explosives
local function explosiveBody(kind: string, cf: CFrame): BasePart
	local p = Instance.new("Part")
	p.Name = if kind == "rocket" then "Rocket" else "Grenade"
	p.CanCollide = kind ~= "rocket"
	p.CanQuery = false
	p.CanTouch = false
	if kind == "rocket" then
		p.Size = Vector3.new(0.5, 0.5, 2.2)
		p.Color = Color3.fromRGB(70, 82, 58)
		p.Material = Enum.Material.Metal
		p.Anchored = true
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, 0, 1.1)
		a0.Parent = p
		local fire = Instance.new("Fire")
		fire.Size = 2
		fire.Heat = 0
		fire.Color = Color3.fromRGB(255, 170, 60)
		fire.SecondaryColor = Color3.fromRGB(255, 80, 20)
		fire.Parent = a0
		local smoke = Instance.new("Smoke")
		smoke.Size = 0.6
		smoke.RiseVelocity = 1
		smoke.Opacity = 0.25
		smoke.Color = Color3.fromRGB(200, 200, 200)
		smoke.Parent = a0
	else
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.new(0.9, 0.9, 0.9)
		p.Color = Color3.fromRGB(58, 74, 46)
		p.Material = Enum.Material.Metal
		p.CustomPhysicalProperties = PhysicalProperties.new(2.5, 0.6, 0.25)
	end
	p.CFrame = cf
	return p
end

function Combat.throw(self: any, player: Player, w: any, target: Vector3)
	local _, hrp, head = charOf(player)
	if not hrp or not head then
		return
	end
	local from = head.Position + hrp.CFrame.LookVector * 1.5 + Vector3.new(0, 0.5, 0)
	local to = target
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local dist = flat.Magnitude
	if dist > 120 then
		to = from + flat.Unit * 120 + Vector3.new(0, to.Y - from.Y, 0)
		flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
		dist = 120
	end
	-- a ballistic arc that lands on the target
	local T = math.clamp(dist / (w.speed or 80), 0.35, 1.5)
	local vel = (to - from) / T + Vector3.new(0, 0.5 * GRAV * T, 0)
	local g = explosiveBody("grenade", CFrame.new(from))
	g.Parent = self.ctx.fxFolder
	g.AssemblyLinearVelocity = vel
	g.AssemblyAngularVelocity = Vector3.new(math.random(-8, 8), math.random(-8, 8), math.random(-8, 8))
	pcall(function()
		g:SetNetworkOwner(nil)
	end)
	table.insert(self.shots, { part = g, pos = from, vel = vel, owner = player, weapon = w, born = os.clock(), kind = "grenade",
		fuse = w.fuse })
	self.ctx.fx("throw", { player = player })
end

function Combat.rocket(self: any, player: Player, w: any, target: Vector3)
	local _, hrp, head = charOf(player)
	if not hrp or not head then
		return
	end
	local tool = equipped(player, w.id)
	local muzzle = tool and tool:FindFirstChild("Muzzle", true) :: Attachment?
	local from = if muzzle then muzzle.WorldPosition else head.Position + hrp.CFrame.LookVector * 2
	local aim = target - head.Position
	if aim.Magnitude < 1 then
		aim = hrp.CFrame.LookVector
	end
	local dir = aim.Unit
	local r = explosiveBody("rocket", CFrame.lookAt(from, from + dir))
	r.Parent = self.ctx.fxFolder
	table.insert(self.shots, { part = r, pos = from, vel = dir * (w.speed or 150), owner = player, weapon = w,
		born = os.clock(), kind = "rocket" })
	self.ctx.fx("launch", { player = player, pos = from })
end

function Combat.explode(self: any, pos: Vector3, w: any, owner: Player?)
	self.ctx.dummies:blast(pos, w.radius or 16, w.damage, w.knock, owner, w.id)
	-- loose props get thrown too
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Include
	op.FilterDescendantsInstances = { self.ctx.props }
	local seen = {}
	for _, p in workspace:GetPartBoundsInRadius(pos, w.radius or 16, op) do
		if not p.Anchored and not seen[p.AssemblyRootPart or p] then
			seen[p.AssemblyRootPart or p] = true
			local away = p.Position - pos
			local f = 1 - math.min(1, away.Magnitude / (w.radius or 16))
			local dir = (if away.Magnitude > 0.1 then away.Unit else Vector3.yAxis) + Vector3.new(0, 0.6, 0)
			p:ApplyImpulse(dir.Unit * w.knock * 0.7 * f * p.AssemblyMass)
		end
	end
	self.ctx.fx("boom", { pos = pos, radius = w.radius or 16 })
	if self.ctx.knockPlayers then
		self.ctx.knockPlayers(pos, w.radius or 16, w.knock)
	end
end

-- ------------------------------------------------------------------------------------------------ gust
function Combat.gust(self: any, player: Player, w: any, target: Vector3)
	local _, hrp, head = charOf(player)
	if not hrp or not head then
		return
	end
	local aim = target - head.Position
	if aim.Magnitude < 0.5 then
		aim = hrp.CFrame.LookVector
	end
	aim = aim.Unit
	local cosA = math.cos(math.rad(w.spread or 24))
	for _, d in table.clone(self.ctx.dummies.list) do
		local best: BasePart?, bd = nil, math.huge
		for _, p in d.rig.parts do
			local rel = p.Position - head.Position
			local dist = rel.Magnitude
			if dist < w.range and dist > 0.1 and rel.Unit:Dot(aim) > cosA and dist < bd then
				best, bd = p, dist
			end
		end
		if best then
			local f = 1 - bd / w.range * 0.6
			local dir = (aim + Vector3.new(0, 0.45, 0)).Unit
			self.ctx.dummies:hit(d, best, w.damage, w.hurt, dir, w.knock * f, best.Position, player, w.id)
		end
	end
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Include
	op.FilterDescendantsInstances = { self.ctx.props }
	for _, p in workspace:GetPartBoundsInRadius(head.Position + aim * w.range * 0.5, w.range * 0.55, op) do
		local rel = p.Position - head.Position
		if not p.Anchored and rel.Magnitude > 0.1 and rel.Unit:Dot(aim) > cosA then
			p:ApplyImpulse((aim + Vector3.new(0, 0.4, 0)).Unit * w.knock * 0.6 * p.AssemblyMass)
		end
	end
	self.ctx.fx("gust", { player = player, pos = head.Position, dir = aim })
end

-- ------------------------------------------------------------------------------------------------ medkit
function Combat.heal(self: any, player: Player, w: any, target: Vector3, tapped: Instance?)
	local _, hrp = charOf(player)
	if not hrp then
		return
	end
	local d = tapped and self.ctx.dummies:find(tapped)
	if not d then
		-- nearest dummy in reach
		local bd = w.range
		for _, dd in self.ctx.dummies.list do
			local dist = (dd.hrp.Position - hrp.Position).Magnitude
			if dist < bd then
				d, bd = dd, dist
			end
		end
	end
	if d and (d.hrp.Position - hrp.Position).Magnitude <= w.range + 4 then
		self.ctx.dummies:heal(d, player)
	end
end

-- ------------------------------------------------------------------------------------------------ grabber
local function reject(player: Player, why: string, wid: string, detail: string?)
	T.count("reject." .. why)
	T.sample("reject." .. why, "combat", ("%s %s refused: %s%s"):format(T.tag(player), wid, why,
		if detail then " (" .. detail .. ")" else ""))
end

function Combat.grab(self: any, player: Player, w: any, target: Vector3, tapped: Instance?)
	if self.held[player] then
		self:throwHeld(player, target)
		return
	end
	local _, hrp, head = charOf(player)
	if not hrp or not head then
		return
	end
	local d = tapped and self.ctx.dummies:find(tapped)
	if not d then
		-- a near miss: the dummy closest to where you tapped, if it's right there
		local best = 3.5
		for _, dd in self.ctx.dummies.list do
			for _, p in dd.rig.parts do
				local dist = (p.Position - target).Magnitude
				if dist < best then
					d, best = dd, dist
				end
			end
		end
	end
	if not d then
		return reject(player, "grab.nodummy", w.id, if tapped then tapped.Name else "nothing")
	end
	-- Whatever was tapped (the invisible root box around a standing body, a shell piece, a near miss), hold it by
	-- the body part nearest that point.
	local part = if tapped and tapped:IsA("BasePart") and d.rig.parts[tapped.Name] == tapped then tapped :: BasePart else nil
	if not part then
		local bd = math.huge
		for _, p in d.rig.parts do
			local dist = (p.Position - target).Magnitude
			if dist < bd then
				part, bd = p, dist
			end
		end
	end
	if not part then
		return reject(player, "grab.nopart", w.id)
	end
	if (part.Position - head.Position).Magnitude > w.range + 4 then
		return reject(player, "grab.far", w.id, ("%.0f studs"):format((part.Position - head.Position).Magnitude))
	end
	for _, h in self.held do
		if h.d == d then
			return reject(player, "grab.taken", w.id) -- someone else has it
		end
	end
	T.count("hit.grabber")
	self.ctx.dummies:drop(d, 1.5)
	d.heldBy = player
	local a = Instance.new("Attachment")
	a.Name = "GrabPoint"
	a.Parent = part
	a.WorldPosition = target
	if a.Position.Magnitude > part.Size.Magnitude then
		a.Position = Vector3.zero
	end
	local ap = Instance.new("AlignPosition")
	ap.Name = "Grab"
	ap.Mode = Enum.PositionAlignmentMode.OneAttachment
	ap.Attachment0 = a
	ap.Position = a.WorldPosition
	ap.MaxForce = 9000
	ap.Responsiveness = 28
	ap.MaxVelocity = 140
	ap.ApplyAtCenterOfMass = false
	ap.Parent = part
	local dist = math.clamp((target - head.Position).Magnitude, 7, 16)
	self.held[player] = { d = d, part = part, att = a, align = ap, dist = dist, goal = a.WorldPosition, since = os.clock() }
	self.ctx.fx("grab", { player = player, model = d.model, part = part })
end

function Combat.hold(self: any, player: Player, pos: any)
	local h = self.held[player]
	local p = vec(pos)
	if not h or not p then
		return
	end
	local _, hrp = charOf(player)
	if not hrp then
		self:release(player)
		return
	end
	-- not further than you could reach with the beam
	local rel = p - hrp.Position
	if rel.Magnitude > 28 then
		p = hrp.Position + rel.Unit * 28
	end
	h.goal = p
	h.align.Position = p
end

function Combat.release(self: any, player: Player): any?
	local h = self.held[player]
	if not h then
		return nil
	end
	self.held[player] = nil
	h.align:Destroy()
	h.att:Destroy()
	if h.d.heldBy == player then
		h.d.heldBy = nil
	end
	h.d.stillSince = os.clock()
	self.ctx.fx("drop", { player = player })
	return h
end

function Combat.throwHeld(self: any, player: Player, target: Vector3)
	local h = self:release(player)
	if not h then
		return
	end
	local _, _, head = charOf(player)
	if not head then
		return
	end
	local dir = target - h.part.Position
	if dir.Magnitude < 1 then
		dir = head.CFrame.LookVector
	end
	dir = (dir.Unit + Vector3.new(0, 0.25, 0)).Unit
	local w = Weapons.BY_ID.grabber
	self.ctx.dummies:push(h.d, dir, w.knock, h.part, h.part.Position)
	h.d.attacker = player
	h.d.attackerWeapon = "grabber"
	h.d.attackerAt = os.clock()
	self.ctx.reward(player, "throw", { "grabber" })
	self.ctx.fx("fling", { player = player, model = h.d.model })
end

-- ------------------------------------------------------------------------------------------------ dispatch
function Combat.use(self: any, player: Player, msg: any)
	if type(msg) ~= "table" or type(msg.w) ~= "string" then
		T.count("reject.badmsg")
		return
	end
	if msg.a == "drop" then
		self:release(player)
		return
	end
	local w = Weapons.BY_ID[msg.w]
	local target = vec(msg.target)
	if not w then
		return reject(player, "unknown", tostring(msg.w))
	elseif not target then
		return reject(player, "badtarget", w.id)
	elseif not self.ctx.owns(player, w.id) then
		return reject(player, "notowned", w.id)
	elseif not equipped(player, w.id) then
		local c = player.Character
		local t = c and c:FindFirstChildOfClass("Tool")
		return reject(player, "notequipped", w.id, if t then "holding " .. t.Name else "empty hands")
	elseif not charOf(player) then
		return reject(player, "dead", w.id)
	end
	T.count("use." .. w.id)
	local tapped = if typeof(msg.part) == "Instance" then msg.part else nil
	if w.kind == "grab" then
		-- grabbing and throwing have their own pace
		local c = self.cool[player] or {}
		self.cool[player] = c
		if os.clock() < (c.grabber or 0) then
			return
		end
		c.grabber = os.clock() + 0.25
		self:grab(player, w, target, tapped)
		return
	end
	if not self:ready(player, w) then
		T.count("reject.cooldown")
		return
	end
	if w.kind == "melee" then
		self:melee(player, w, target, tapped)
	elseif w.kind == "gun" then
		self:gun(player, w, target)
	elseif w.kind == "throw" then
		self:throw(player, w, target)
	elseif w.kind == "rocket" then
		self:rocket(player, w, target)
	elseif w.kind == "gust" then
		self:gust(player, w, target)
	elseif w.kind == "heal" then
		self:heal(player, w, target, tapped)
	end
end

function Combat.update(self: any, dt: number)
	local now = os.clock()
	-- held dummies: let go if the holder unequipped, died or walked off
	for player, h in self.held do
		if not player.Parent or not equipped(player, "grabber") or not h.d.model.Parent then
			self:release(player)
		end
	end
	for i = #self.shots, 1, -1 do
		local s = self.shots[i]
		local done = false
		if s.kind == "grenade" then
			if now - s.born > (s.fuse or 2.4) or not s.part.Parent then
				done = true
				if s.part.Parent then
					self:explode(s.part.Position, s.weapon, s.owner)
				end
			end
		else
			local step = s.vel * dt
			local params = self:exclude(s.owner)
			local r = workspace:Raycast(s.pos, step, params)
			if r then
				done = true
				self:explode(r.Position + r.Normal * 0.5, s.weapon, s.owner)
			elseif now - s.born > 4 then
				done = true
				self:explode(s.pos, s.weapon, s.owner)
			else
				s.pos += step
				s.part.CFrame = CFrame.lookAt(s.pos, s.pos + s.vel)
			end
		end
		if done then
			if s.part.Parent then
				s.part:Destroy()
			end
			table.remove(self.shots, i)
		end
	end
end

return Combat
