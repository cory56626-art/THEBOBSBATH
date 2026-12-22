--!strict
-- The dummies: whole characters (Characters, ServerStorage.Characters) with real joints (Ragdoll), a body model (Bones)
-- and a small mind.
--   local dummies = Dummies.new(ctx)   ctx = { folder, spawns = { CFrame }, zones = { {center, radius} },
--                                              fx = function(kind, data), reward = function(player, event, tags, n),
--                                              exclude = { Instance } }
--   dummies:spawn(cf?, character?, colour?) -> d   (without a character: whoever is next, Dummies.pick)
--   dummies:find(part)                  -> d? (the dummy a part belongs to)
--   dummies:trace(d, origin, dir, power, thick, onlyPart?, boneCost?) -> path, entryPart?, entryPos?
--   dummies:hit(d, part, amount, kind, dir, knock, pos, player?, weaponId?, path?)
--   dummies:blast(center, radius, damage, knock, player?, weaponId?)
--   dummies:heal(d, player)
--   dummies:update(dt)                  -- every Heartbeat
-- What happens to a dummy is physical. On its feet it moves by Moves, here and on every client alike: a blow bends the
-- body where it lands, a shove sends it stepping after its own weight, and sometimes its feet don't keep up. A hard enough
-- knock (or a broken leg, or passing out) drops it into a full ragdoll, from the pose it was in and still moving the way
-- it was; anything that stops it fast (the floor after a fall, a wall, the wrecking ball) hurts the part that hit, by how
-- hard. Awake, it throws its hands out toward the ground, lies there winded, curls up when it's hurt, gets up when it can,
-- limps on a broken leg and drags itself along by its arms when it can't stand. Passing out, its knees fold; out, it's limp.
-- Inside, each one has a hidden anatomy (Anatomy): a bullet is followed through the body, and what it passes
-- through decides what happens (a brain, a spinal cord, the heart, an artery...).

local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local RS = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Bones = require(RS:WaitForChild("Bones"))
local Anatomy = require(RS:WaitForChild("Anatomy"))
local Ragdoll = require(script.Parent:WaitForChild("Ragdoll"))
local Characters = require(RS:WaitForChild("Characters"))
local Moves = require(RS:WaitForChild("Moves"))

local Crew = require(script.Parent:WaitForChild("Crew"))
local Mind = require(script.Parent:WaitForChild("SocialMind"))
local Dummies = {}
Dummies.__index = Dummies

local MAX_ALIVE = 14
local MAX_TOTAL = 18
local DEAD_FOR = 18
-- gravity is heavier than the 75 these were tuned at: a fall from the same height lands K times faster, so the
-- thresholds scale with it and the same fall hurts the same
local K = require(game:GetService("ReplicatedStorage"):WaitForChild("Physics")).K
local IMPACT_MIN = 24 * K -- studs/s of sudden stop before it hurts
local IMPACT_SCALE = 1.5 / K
-- Shoved but still up: it steps after its weight and stops this quickly (a body this tall tips at 5.6 a second, and its
-- feet are a little slower than that); how much of a blow goes into that, by its kind.
local CATCH = 4.4
local STEP = { bullet = 0.2, cut = 0.22, shrapnel = 0.2 }
-- what a blow gives the whole body, and what it gives the part it lands on on top of that
local TAKE = { Head = { 0.4, 1.2 }, Torso = { 0.55, 0.9 }, Arm = { 0.36, 1.2 }, Leg = { 0.3, 1.3 } }
local function region(part: string): string
	return if part == "Head" then "Head" elseif part:find("Torso") then "Torso" elseif part:find("Arm") or part:find("Hand") then "Arm"
		else "Leg"
end

pcall(function()
	PhysicsService:RegisterCollisionGroup("Dummies")
end)

local PERSONAS = { "calm", "calm", "scared", "scared", "angry" }

export type Dummy = {
	id: number,
	model: Model,
	rig: any,
	body: Bones.Body,
	hum: Humanoid,
	hrp: BasePart,
	character: string, -- a key of Characters.LIST
	stuff: Characters.Stuff, -- what it's made of
	flesh: { [string]: { cf: CFrame, size: Vector3 } }, -- where the body is inside each part (Anatomy.FLESH)
	persona: string,
	mind: Mind.Memory,
	crew: any?,
	state: string, -- "stand" | "down" | "getup" | "dead"
	stateAt: number,
	downMin: number,
	stillSince: number,
	balance: number,
	vprev: { [BasePart]: Vector3 },
	hrpPrev: Vector3,
	lastVY: number,
	ignoreUntil: number,
	peakY: number,
	attacker: Player?,
	attackerWeapon: string?,
	attackerAt: number,
	heldBy: Player?,
	goal: Vector3?,
	goalAt: number,
	brainAt: number,
	poseAt: number,
	fleeFrom: Player?,
	angryAt: Player?,
	angryUntil: number,
	shoveAt: number,
	rollAt: number,
	deadAt: number,
	reported: { [string]: boolean },
	landing: Bones.Landing, -- the landing in progress (one blow, however many parts hit the ground)
	getupFor: number?, -- how long this get-up takes
	crawl: any?, -- the crawl in progress (Dummies.crawl)
	move: Moves.Mover, -- how it moves on its feet
	strideAt: number, -- when to tell the clients which foot is in front again
	stumble: { dir: Vector3, v: number, t0: number, trips: number? }?, -- stepping after a shove
	fallAt: number, -- when it last went down
	landed: number?, -- when it hit the ground (nil: still falling)
	flinch: number, -- hurt while it's down: curled up tight until then
	fade: { t0: number, dur: number, pose: any }?, -- dying: what's left in its muscles
}

-- a blast throws every part away from its middle, the near ones hardest
type Burst = { center: Vector3, radius: number, knock: number }

function Dummies.new(ctx: any)
	local self = setmetatable({}, Dummies)
	self.ctx = ctx
	self.list = {} :: { Dummy }
	self.byModel = {} :: { [Model]: Dummy }
	self.nextId = 0
	self.templates = {} :: { [string]: Model }
	self.turn = 0 -- whose turn it is (pick)
	self.shift = 0
	self.bag = {} :: { string }
	self.ground = RaycastParams.new() -- the world without the dummies
	self.ground.FilterType = Enum.RaycastFilterType.Exclude
	self.ground.FilterDescendantsInstances = { ctx.folder }
	return self
end

-- one body of each character, ready to clone (they're baked into the place file: tools/bake_characters.py)
function Dummies.makeTemplate(self: any, key: string): Model
	local made = self.templates[key]
	if made then
		return made
	end
	local folder = ServerStorage:WaitForChild("Characters")
	local source = folder:FindFirstChild(key)
	if not source then
		error("no character called " .. key)
	end
	local model = source:Clone()
	local hum = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.NameDisplayDistance = 0
	Ragdoll.weigh(model, Characters.stuff(key))
	self.templates[key] = model
	return model
end

-- Who comes next: the crew takes turns, and twice in every five it's one of the odd ones (a skeleton, a robot, a
-- gummy...). They come out of a shuffled bag, so all of them show up before any comes round again; the winter ones go in
-- twice in December.
function Dummies.pick(self: any): string
	self.turn += 1
	local slot = self.turn % 5
	if slot ~= 2 and slot ~= 4 then
		self.shift = self.shift % #Crew.JOBS + 1
		return Characters.BY_JOB[Crew.JOBS[self.shift]] or "crash"
	end
	if #self.bag == 0 then
		local december = os.date("!*t").month == 12
		for _, key in Characters.SPECIALS do
			for _ = 1, if december and Characters.LIST[key].festive then 2 else 1 do
				table.insert(self.bag, math.random(#self.bag + 1), key)
			end
		end
	end
	-- not one that's already walking about, if there's another
	for i = #self.bag, 1, -1 do
		local about = false
		for _, d in self.list do
			about = about or d.character == self.bag[i]
		end
		if not about then
			return table.remove(self.bag, i) :: string
		end
	end
	return table.remove(self.bag) :: string
end

-- where the body is inside each part's clothes, in the part's own space
local function fleshOf(rig: any, scale: number): { [string]: { cf: CFrame, size: Vector3 } }
	local out = {}
	local function add(name: string, motor: Motor6D)
		local c, s = Anatomy.flesh(name)
		out[name] = { cf = motor.C1 * CFrame.new(c[1] * scale, c[2] * scale, c[3] * scale),
			size = Vector3.new(s[1], s[2], s[3]) * scale }
	end
	for joint, part in Ragdoll.CHILD do
		if rig.joints[joint] then
			add(part, rig.joints[joint].motor)
		end
	end
	if rig.root then
		add("LowerTorso", rig.root)
	end
	return out
end

function Dummies.aliveCount(self: any): number
	local n = 0
	for _, d in self.list do
		if d.state ~= "dead" then
			n += 1
		end
	end
	return n
end

-- a fresh dummy at cf (or at a random spawn pad): `character` is a key of Characters.LIST, `colour` a "#rrggbb" for its
-- plastic (one of the character's own without it)
function Dummies.spawn(self: any, cf: CFrame?, character: string?, colour: string?): Dummy?
	if self:aliveCount() >= MAX_ALIVE or #self.list >= MAX_TOTAL then
		return nil
	end
	local key = if character and Characters.LIST[character] then character else self:pick()
	local who = Characters.LIST[key]
	local stuff = Characters.stuff(key)
	local template = self:makeTemplate(key)
	self.nextId += 1
	local model = template:Clone()
	-- the texture is see-through where the plastic (or skin) shows: the part's own colour fills it
	local tint = Color3.fromHex(colour or who.tints[math.random(#who.tints)])
	for _, p in model:GetChildren() do
		if p:IsA("MeshPart") then
			p.Color = tint
		end
	end
	model.Name = "Dummy" .. self.nextId
	local hum = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local hrp = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local at = cf or self.ctx.spawns[math.random(#self.ctx.spawns)]
	local standY = hum.HipHeight + hrp.Size.Y / 2
	model:PivotTo(CFrame.new(at.Position + Vector3.new(0, standY + 0.2, 0)) * at.Rotation)
	model:SetAttribute("Dummy", true)
	model:SetAttribute("Character", key)
	model:SetAttribute("Look", who.title)
	model:SetAttribute("Stuff", who.stuff)
	model.Parent = self.ctx.folder
	local okRig, rig = pcall(Ragdoll.setup, model, stuff)
	if not okRig then
		model:Destroy() -- no half-built bodies left standing about
		error(rig, 0)
	end
	Ragdoll.serverOwn(rig)
	local motors = { Root = rig.root }
	for joint, j in rig.joints do
		motors[joint] = j.motor
	end
	local persona = who.persona or PERSONAS[math.random(#PERSONAS)]
	hum.WalkSpeed = if persona == "scared" then 6.5 else 5.5
	local now = os.clock()
	local d: Dummy = {
		id = self.nextId,
		model = model,
		rig = rig,
		body = Bones.new(),
		hum = hum,
		hrp = hrp,
		character = key,
		stuff = stuff,
		flesh = fleshOf(rig, 1),
		persona = persona,
		mind = Mind.new(self.nextId),
		state = "stand",
		stateAt = now,
		downMin = 0,
		stillSince = now,
		balance = 60,
		vprev = {},
		hrpPrev = Vector3.zero,
		lastVY = 0,
		ignoreUntil = now + 1,
		peakY = hrp.Position.Y,
		attacker = nil,
		attackerWeapon = nil,
		attackerAt = 0,
		heldBy = nil,
		goal = nil,
		-- The first two pairs have a moment to meet before exploring.
		goalAt = if self.nextId <= 4 and self.ctx.stock > 0 then now+6.5 else 0,
		brainAt = now + math.random(),
		poseAt = 0,
		fleeFrom = nil,
		angryAt = nil,
		angryUntil = 0,
		shoveAt = 0,
		rollAt = 0,
		deadAt = 0,
		reported = {},
		landing = Bones.landingWindow(),
		move = Moves.new(hrp, motors, rig.parts, Moves.seedOf(model.Name)),
		strideAt = 0,
		stumble = nil,
		fallAt = 0,
		landed = nil,
		flinch = 0,
		fade = nil,
	}
	model:SetAttribute("Persona", persona)
	model:SetAttribute("Trait", d.mind.trait)
	model:SetAttribute("Thought", "Exploring")
	if self.ctx.crew then Crew.attach(d) end
	self:publish(d)
	table.insert(self.list, d)
	self.byModel[model] = d
	return d
end

function Dummies.find(self: any, inst: Instance?): Dummy?
	local m = inst
	while m and m ~= workspace do
		if m:IsA("Model") and self.byModel[m :: Model] then
			return self.byModel[m :: Model]
		end
		m = m.Parent
	end
	return nil
end

-- what clients need to animate and label it
function Dummies.publish(self: any, d: Dummy)
	local b = d.body
	local m = d.model
	m:SetAttribute("State", d.state)
	m:SetAttribute("Mobility", Bones.mobility(b))
	m:SetAttribute("Health", math.floor(b.health + 0.5))
	m:SetAttribute("Blood", math.floor(b.blood + 0.5))
	m:SetAttribute("Awake", Bones.awake(b))
	m:SetAttribute("Bleeding", b.bleed > 0.3)
	m:SetAttribute("Broken", table.concat(Bones.brokenList(b), ","))
	m:SetAttribute("Injuries", table.concat(b.inj, "|"))
	m:SetAttribute("Paralysis", b.paralysis)
	m:SetAttribute("Cause", b.cause or "")
	m:SetAttribute("Pulse", b.alive and b.heart)
	m:SetAttribute("Oxygen", math.floor(b.oxygen + 0.5))
	m:SetAttribute("Breath", math.floor(Bones.breathing(b) * 100 + 0.5))
	-- open arteries near the skin, for the client to spurt: "Part:x,y,z;..." (part-local studs)
	local art = table.create(#b.arteries)
	for _, a in b.arteries do
		-- (Anatomy's points are in the flesh's own box)
		local at = d.flesh[a.part].cf * Vector3.new(a.at[1], a.at[2], a.at[3])
		table.insert(art, ("%s:%.2f,%.2f,%.2f"):format(a.part, at.X, at.Y, at.Z))
	end
	m:SetAttribute("Arteries", table.concat(art, ";"))
	-- one character per bone, in Bones.PARTS order: "X" broken, else 0-9 how hurt it is
	local code = table.create(#Bones.PARTS)
	for i, part in Bones.PARTS do
		local bone = b.bones[part]
		code[i] = if bone.broken then "X" else tostring(math.clamp(math.floor((1 - bone.hp / bone.max) * 10), 0, 9))
	end
	m:SetAttribute("Bones", table.concat(code))
	m:SetAttribute("LeftLeg", Bones.legOk(b, "Left"))
	m:SetAttribute("RightLeg", Bones.legOk(b, "Right"))
	m:SetAttribute("LeftArm", Bones.armOk(b, "Left"))
	m:SetAttribute("RightArm", Bones.armOk(b, "Right"))
	-- broken limbs go limp in the ragdoll
	local limp = d.rig.limp
	table.clear(limp)
	for joint, part in Ragdoll.CHILD do
		if b.bones[part] and b.bones[part].broken then
			limp[joint] = true
		end
	end
	-- a cut spinal cord: nothing below it answers
	if b.paralysis == "full" then
		for joint in Ragdoll.CHILD do
			limp[joint] = true
		end
	elseif b.paralysis == "legs" then
		for _, j in { "LeftHip", "RightHip", "LeftKnee", "RightKnee", "LeftAnkle", "RightAnkle" } do
			limp[j] = true
		end
	end
	Moves.read(d.move.facts, m)
end

-- Follow a straight path through a dummy's body (Anatomy.trace): `origin` and `dir` in the world. Only the body counts,
-- not what it wears. `onlyPart` limits it to one part (a blow lands on the part it lands on). Returns the path, the part
-- it went in through and where (nil if it passed the body by).
function Dummies.trace(self: any, d: Dummy, origin: Vector3, dir: Vector3, power: number, thick: number,
	onlyPart: BasePart?, boneCost: number?): (Anatomy.Path, BasePart?, Vector3?)
	local u = if dir.Magnitude > 1e-6 then dir.Unit else Vector3.new(0, 0, -1)
	local rays = {}
	for _, name in Bones.PARTS do
		local p = d.rig.parts[name] :: BasePart?
		if p and (not onlyPart or p == onlyPart) then
			local flesh = d.flesh[name]
			local cf = p.CFrame * flesh.cf
			local o = cf:PointToObjectSpace(origin)
			local v = cf:VectorToObjectSpace(u)
			table.insert(rays, {
				name = name,
				size = { flesh.size.X, flesh.size.Y, flesh.size.Z },
				o = { o.X, o.Y, o.Z },
				d = { v.X, v.Y, v.Z },
			})
		end
	end
	local path = Anatomy.trace(rays, power, thick, nil, boneCost)
	if not path.entry then
		return path, nil, nil
	end
	return path, d.rig.parts[path.entry.part], origin + u * path.entry.t
end

local function credit(self: any, d: Dummy, event: string, tags: { string }, n: number?)
	if d.attacker and d.attacker.Parent and os.clock() - d.attackerAt < 12 then
		self.ctx.reward(d.attacker, event, tags, n)
	end
end

function Dummies.setState(self: any, d: Dummy, state: string)
	d.state = state
	d.stateAt = os.clock()
	d.move.facts.state = state
	d.model:SetAttribute("State", state)
	if d.crew then d.crew.prompt.Enabled=state=="stand" end
end

-- into a full ragdoll, from the pose it's in
function Dummies.drop(self: any, d: Dummy, minDown: number?)
	if d.state == "dead" and d.rig.ragdolled then
		return
	end
	local now = os.clock()
	if not d.rig.ragdolled then
		d.stumble = nil
		d.hum:Move(Vector3.zero)
		local pose = d.move.pose
		Ragdoll.fall(d.rig, Moves.motion(d.move))
		-- it's still holding itself up as it goes; the muscles let go from there (downMind)
		Ragdoll.pose(d.rig, pose, { arms = 0.7, legs = 0.8, trunk = 0.8, head = 0.8 })
		for _, p in d.rig.parts do
			d.vprev[p] = p.AssemblyLinearVelocity
		end
		d.peakY = d.hrp.Position.Y
		d.fallAt = now
		d.landed = nil
		d.fade = nil
		d.poseAt = now + 0.06
	end
	if d.state ~= "dead" then
		self:setState(d, "down")
	end
	d.downMin = math.max(d.downMin, now + (minDown or 1.4))
	d.stillSince = now
end

-- Shove a body that's down along `dir` by `knock` studs/s, with an extra kick where it was hit. One that was on its feet a
-- moment ago topples: hit high, the feet stay behind; hit low, the legs go out from under it.
function Dummies.push(self: any, d: Dummy, dir: Vector3, knock: number, part: BasePart?, pos: Vector3?, burst: Burst?)
	if dir.Magnitude < 1e-3 or knock <= 0 then
		return
	end
	local now = os.clock()
	local u = dir.Unit
	local parts = d.rig.parts
	d.ignoreUntil = now + 0.15
	-- the same blow moves a straw man further than a robot
	local k = K / math.sqrt(d.stuff.mass)
	if burst then
		for _, p in parts do
			local to = p.Position - burst.center
			local f = math.clamp(1 - to.Magnitude / burst.radius, 0, 1) ^ 0.8
			local away = (if to.Magnitude > 0.1 then to.Unit else u) + Vector3.new(0, 0.55, 0)
			p.AssemblyLinearVelocity += away.Unit * (burst.knock * k * 0.6 * (0.25 + 0.75 * f) * (0.85 + 0.3 * math.random()))
		end
		return
	end
	knock *= k
	local where = if part and parts[part.Name] == part then region(part.Name) else "Torso"
	local take = TAKE[where]
	local standing = now - d.fallAt < 0.05
	local feet = d.hrp.Position.Y - d.hum.HipHeight - 1
	for _, p in parts do
		local w = 1
		if standing then
			local h = math.clamp((p.Position.Y - feet) / 4.6, 0, 1.25)
			w = if where == "Leg" then 1.5 - h else 0.4 + 0.95 * h
		end
		p:ApplyImpulse(u * knock * take[1] * w * p:GetMass())
	end
	if part and parts[part.Name] == part then
		-- the part that was hit takes the most, at the spot it was hit: it twists the body round that point
		local kick = math.min(knock * take[2], 95)
		part:ApplyImpulseAtPosition(u * kick * part:GetMass(), pos or part.Position)
		if where == "Leg" then
			local side = if part.Name:sub(1, 4) == "Left" then "Left" else "Right"
			for _, n in { "UpperLeg", "LowerLeg", "Foot" } do
				local p = parts[side .. n]
				if p and p ~= part then
					p:ApplyImpulse(u * kick * 0.6 * p:GetMass())
				end
			end
		end
	end
end

-- Shoved, and still on its feet: it steps after its weight. `power` is how close it came to going over (0…1); past
-- three quarters its feet may not keep up, and it falls a step later.
function Dummies.totter(self: any, d: Dummy, dir: Vector3, speed: number, power: number)
	local flat = Vector3.new(dir.X, 0, dir.Z)
	if flat.Magnitude < 1e-3 then
		return
	end
	local now = os.clock()
	local v = flat.Unit * speed
	local s = d.stumble
	if s then
		v += s.dir * (s.v * math.exp(-(now - s.t0) * CATCH))
	end
	local fast = math.min(v.Magnitude, 26)
	if fast < 1 then
		return
	end
	local trips = power > 0.7 and math.random() < (power - 0.55) * 1.2
	d.stumble = { dir = v.Unit, v = fast, t0 = now, trips = if trips then now + 0.18 + math.random() * 0.22 else nil }
	d.hum.AutoRotate = false
	d.hum.WalkSpeed = fast
	d.hum:Move(v.Unit)
	d.hrp.AssemblyLinearVelocity = v.Unit * fast + Vector3.new(0, d.hrp.AssemblyLinearVelocity.Y, 0)
	d.brainAt = math.max(d.brainAt, now + 0.9)
end

local function died(self: any, d: Dummy, tags: { string })
	if d.state == "dead" then
		return
	end
	self:drop(d)
	self:setState(d, "dead")
	d.deadAt = os.clock()
	-- the lights go out: at once for a brain or a neck, else the knees fold and what was left in the muscles goes
	if d.body.paralysis == "full" or tostring(d.body.cause):lower():find("brain") then
		d.fade = nil
		Ragdoll.pose(d.rig, nil, 0)
	else
		d.fade = { t0 = d.deadAt, dur = 0.55 + math.random() * 0.4, pose = Ragdoll.POSES.crumple(d.id) }
	end
	if not d.body.cause then
		d.body.cause = "Trauma"
	end
	d.model:SetAttribute("Cause", d.body.cause)
	self.ctx.fx("ko", { model = d.model, pos = d.hrp.Position, cause = d.body.cause })
	credit(self, d, "ko", tags)
	self:publish(d)
end

-- what a new injury is called on screen
local VITAL_LABEL: { [string]: { string } } = {
	brain = { "HEADSHOT", "brain destroyed" },
	stem = { "HEADSHOT", "brainstem destroyed" },
	heart = { "HEART SHOT", "cardiac arrest" },
	lung = { "LUNG", "punctured" },
	airway = { "THROAT", "windpipe torn" },
	organ = { "INTERNAL BLEEDING", "" },
	gut = { "GUT SHOT", "" },
	jaw = { "JAW", "broken" },
}
local function vitalLabel(def: Anatomy.Def, paralysed: string?): (string, string)
	if def.kind == "cord" then
		if paralysed == "full" or def.level == "C" then
			return "NECK SHOT", "paralysed from the neck down"
		end
		return "SPINE SHOT", "legs paralysed"
	elseif def.kind == "artery" then
		return if def.id == "aorta" then "AORTA" else "ARTERY", def.name:lower()
	end
	local l = VITAL_LABEL[def.kind]
	if not l then
		return def.name:upper(), ""
	end
	local sub = if l[2] == "" then def.name:lower() else l[2]
	return l[1], sub
end

-- One hit. `dir` and `knock` shove it; `kind` is the kind of hurt (Bones.KINDS); `path` is what it went through
-- (dummies:trace), if anything was traced; `share` is how much reaches health (Bones.hit); `burst`: it was a blast.
function Dummies.hit(self: any, d: Dummy, part: BasePart, amount: number, kind: string, dir: Vector3, knock: number,
	pos: Vector3, player: Player?, weaponId: string?, path: { Anatomy.Hit }?, share: number?, burst: Burst?)
	local now = os.clock()
	local clock = workspace:GetServerTimeNow()
	if player then
		d.attacker = player
		d.attackerWeapon = weaponId
		d.attackerAt = now
		if d.persona == "angry" and d.state ~= "dead" then
			d.angryAt = player
			d.angryUntil = now + 14
		elseif d.persona == "scared" then
			d.fleeFrom = player
		end
	end
	local partName = part.Name
	if not d.body.bones[partName] then
		partName = "UpperTorso"
	end
	local wasAlive = d.body.alive
	local mob0 = Bones.mobility(d.body)
	-- metal shrugs off what a biscuit doesn't
	local res = Bones.hit(d.body, partName, amount * (d.stuff.tough or 1), kind, path, share)
	local tags = { weaponId or "trap", kind }
	local worst = Anatomy.worst(res.new)
	if player and wasAlive then
		self.ctx.reward(player, "hit", tags)
		if worst and (worst.kind == "brain" or worst.kind == "stem") then
			self.ctx.reward(player, "headshot", tags)
		end
		if worst and worst.kind ~= "gut" and worst.kind ~= "jaw" then
			self.ctx.reward(player, "vital", { worst.name, weaponId or "trap" })
		end
	end
	-- heavy bodies are hard to shift, and the light ones go over like nothing
	local shove = knock / math.sqrt(d.stuff.mass)
	local power = math.clamp(shove * 0.3 + amount * 0.05, 2, 18)
	self.ctx.fx("hit", { model = d.model, part = part, pos = pos, dir = dir, amount = amount, kind = kind, power = power })
	if worst then
		local label, sub = vitalLabel(worst, res.paralysed)
		self.ctx.fx("vital", { model = d.model, part = part, pos = pos, label = label, sub = sub, kind = worst.kind,
			id = worst.id, died = res.died })
	end
	if res.broke then
		self.ctx.fx("bone", { model = d.model, part = part, pos = part.Position, bone = res.broke })
		local btags = { res.broke, weaponId or "trap", kind }
		if player then
			self.ctx.reward(player, "break", btags)
		else
			credit(self, d, "break", btags)
		end
	end
	local mob = Bones.mobility(d.body)
	if mob == "crawl" and mob0 ~= "crawl" and d.body.alive then
		credit(self, d, "crawl", tags)
	end
	-- stay up, or go down?
	if not d.body.alive and wasAlive then
		died(self, d, tags)
		self:push(d, dir, knock, part, pos, burst)
	elseif d.state == "dead" then
		self:push(d, dir, knock, part, pos, burst)
	elseif d.rig.ragdolled then
		self:push(d, dir, knock, part, pos, burst)
		d.downMin = math.max(d.downMin, now + 0.8)
		if amount > 5 then
			d.flinch = math.max(d.flinch, now + math.clamp(0.3 + amount / 60, 0.4, 1))
		end
	else
		Moves.struck(d.move, part, pos, dir, power, amount, clock)
		d.balance -= shove
		local legGone = mob ~= "walk" and mob0 == "walk"
		if d.balance < 0 or shove >= 45 or legGone or res.fainted or mob == "none" or mob == "crawl" then
			self:drop(d, if res.fainted then 3 else 1.4)
			self:push(d, dir, knock, part, pos, burst)
		elseif shove > 0 and dir.Magnitude > 1e-3 then
			-- it stays on its feet: it steps after its weight, and a leg that's hit gives way for a moment
			local close = math.clamp(0.55 * shove / 45 + 0.5 * (1 - d.balance / 60), 0.15, 1)
			local side = if amount > 5 and region(partName) == "Leg" then partName:match("^Left") or partName:match("^Right") else nil
			d.ignoreUntil = now + 0.25
			Moves.thrown(d.move, dir, close, side, clock)
			self:totter(d, dir, shove * K * (STEP[kind] or 0.36), close)
			self.ctx.fx("stagger", { model = d.model, dir = dir, part = part, power = close, side = side })
		end
	end
	self:publish(d)
	return res
end

-- an explosion: everything in range is thrown away from it and hurt by how close it was
function Dummies.blast(self: any, center: Vector3, radius: number, damage: number, knock: number, player: Player?,
	weaponId: string?)
	for _, d in table.clone(self.list) do
		local closest, cd = nil :: BasePart?, math.huge
		for _, p in d.rig.parts do
			local dist = (p.Position - center).Magnitude
			if dist < cd then
				closest, cd = p, dist
			end
		end
		if closest and cd < radius then
			local f = (1 - cd / radius) ^ 0.8
			local away = (d.hrp.Position - center)
			away = if away.Magnitude < 0.1 then Vector3.new(0, 1, 0) else away.Unit
			local dir = (away + Vector3.new(0, 0.7, 0)).Unit
			self:hit(d, closest, damage * f, "blast", dir, knock * (0.35 + 0.65 * f), closest.Position, player, weaponId, nil, nil,
				{ center = center, radius = radius, knock = knock })
			-- the blast hurts every part a little, not just the closest
			for _, p in d.rig.parts do
				if p ~= closest and math.random() < 0.25 * f then
					Bones.hit(d.body, p.Name, damage * f * 0.3, "blast")
				end
			end
			-- fragments: each one is followed into the body from the blast (an arm in the way shields the chest)
			local injured = {}
			local shown = 0
			for _ = 1, math.floor(9 * f + 0.5) do
				if not d.body.alive then
					break
				end
				local p = d.rig.parts[Bones.PARTS[math.random(#Bones.PARTS)]] :: BasePart?
				if p then
					local aim = p.CFrame * Vector3.new((math.random() - 0.5) * p.Size.X * 0.6,
						(math.random() - 0.5) * p.Size.Y * 0.6, (math.random() - 0.5) * p.Size.Z * 0.6)
					local path, ep, epos = self:trace(d, center, aim - center, 1.0, 0)
					if ep and epos then
						local r = Bones.hit(d.body, ep.Name, 9 + 6 * f, "shrapnel", path.hits)
						for _, def in r.new do
							table.insert(injured, def)
						end
						if shown < 3 then
							shown += 1
							self.ctx.fx("hit", { model = d.model, part = ep, pos = epos, dir = (aim - center).Unit, amount = 9,
								kind = "bullet" })
						end
					end
				end
			end
			local worst = Anatomy.worst(injured)
			if worst then
				local label, sub = vitalLabel(worst, if d.body.paralysis ~= "none" then d.body.paralysis else nil)
				self.ctx.fx("vital", { model = d.model, part = closest, pos = closest.Position, label = label, sub = sub,
					kind = worst.kind, id = worst.id, died = not d.body.alive })
				if player then
					self.ctx.reward(player, "vital", { worst.name, weaponId or "trap" })
				end
			end
			if not d.body.alive and d.state ~= "dead" then
				died(self, d, { weaponId or "trap", "blast" })
			end
			self:publish(d)
		end
	end
end

function Dummies.heal(self: any, d: Dummy, player: Player?): boolean
	local wasDead = not d.body.alive
	if not Bones.heal(d.body, true) then
		return false
	end
	if wasDead then
		self:setState(d, "down")
		d.downMin = os.clock() + 2.5
	end
	d.balance = 60
	self.ctx.fx("heal", { model = d.model, pos = d.hrp.Position })
	if player then
		Mind.helped(d.mind,player.UserId,os.clock())
		self.ctx.reward(player, "heal", { "medkit" })
	end
	self:publish(d)
	return true
end

-- a place to stand up at: under the body, facing the way it'll rise
local function standFrame(self: any, d: Dummy): CFrame?
	local lt = d.rig.parts.LowerTorso
	local ut = d.rig.parts.UpperTorso
	if not lt or not ut then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { self.ctx.folder }
	local hit = workspace:Raycast(lt.Position + Vector3.new(0, 2, 0), Vector3.new(0, -12, 0), params)
	if not hit then
		return nil
	end
	local headDir = Vector3.new(ut.CFrame.UpVector.X, 0, ut.CFrame.UpVector.Z)
	local prone = ut.CFrame.LookVector.Y < 0
	local face = if prone then headDir else -headDir
	if face.Magnitude < 0.2 then
		face = Vector3.new(ut.CFrame.LookVector.X, 0, ut.CFrame.LookVector.Z)
	end
	if face.Magnitude < 0.05 then
		face = Vector3.new(0, 0, -1)
	end
	local y = hit.Position.Y + d.hum.HipHeight + d.hrp.Size.Y / 2
	local p = Vector3.new(lt.Position.X, y, lt.Position.Z)
	return CFrame.lookAt(p, p + face.Unit), prone
end

function Dummies.getUp(self: any, d: Dummy): boolean
	local cf, prone = standFrame(self, d)
	if not cf then
		return false
	end
	local blend = Ragdoll.stand(d.rig, cf)
	d.hum.WalkSpeed = 0
	-- hurt bodies get up slowly; on a broken leg, slower still
	local b = d.body
	local hurt = b.health < 55 or b.blood < 70 or #Bones.brokenList(b) > 0
	d.getupFor = if Bones.mobility(b) == "limp" then 2.9 elseif hurt then 2.4 else 1.7
	self:setState(d, "getup")
	d.balance = 60
	d.hrpPrev = Vector3.zero
	d.ignoreUntil = os.clock() + 0.5
	-- it starts from exactly how it was lying
	Moves.rise(d.move, blend, prone == true, d.getupFor or 1.7, workspace:GetServerTimeNow())
	Moves.apply(d.move, blend, 0)
	self.ctx.fx("getup", { model = d.model, blend = blend, prone = prone, dur = d.getupFor })
	return true
end

-- ------------------------------------------------------------------------------------------------ the mind
local function nearestPlayer(pos: Vector3, within: number): (Player?, number)
	local best, bd = nil, within
	for _, p in Players:GetPlayers() do
		local c = p.Character
		local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if r then
			local dist = (r.Position - pos).Magnitude
			if dist < bd then
				best, bd = p, dist
			end
		end
	end
	return best, bd
end

local function holdsWeapon(p: Player): boolean
	local c = p.Character
	local tool = c and c:FindFirstChildOfClass("Tool")
	return tool ~= nil and tool.Name ~= "Medkit"
end

function Dummies.randomGoal(self: any, d: Dummy): Vector3
	local zones = self.ctx.zones
	local z = zones[math.random(#zones)]
	-- most of the time, somewhere near where it is
	local base = if math.random() < 0.7 then d.hrp.Position else z.center
	for _ = 1, 6 do
		local a = math.random() * math.pi * 2
		local r = 6 + math.random() * 22
		local p = base + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		for _, zz in zones do
			if (Vector3.new(p.X, zz.center.Y, p.Z) - zz.center).Magnitude < zz.radius then
				return Vector3.new(p.X, zz.center.Y, p.Z)
			end
		end
	end
	return z.center
end

-- Keep pair selection outside the 4 Hz walking loop. Match the closest available neighbors first.
function Dummies.socialTick(self: any, now: number)
	local candidates = {}
	for i, a in self.list do
		if a.crew and not a.crew.alert then Crew.chat(a,self.list,now) end
		for j = i+1, #self.list do
			local b = self.list[j]
			local dist = (a.hrp.Position-b.hrp.Position).Magnitude
			if a.mind.friend == b.id then
				if not a.body.alive or not b.body.alive or now-a.mind.lastSeen > 65 then
					Mind.forget(a.mind)
					Mind.forget(b.mind)
					a.model:SetAttribute("Friend",nil)
					b.model:SetAttribute("Friend",nil)
				elseif dist < 35 then
					a.mind.lastSeen, b.mind.lastSeen = now, now
				end
			elseif not a.mind.friend and not b.mind.friend and a.state == "stand" and b.state == "stand" and dist < 15 then
				table.insert(candidates, { a = a, b = b, dist = dist })
			end
		end
	end
	table.sort(candidates, function(a,b) return a.dist < b.dist end)
	local paired = {}
	for _, pair in candidates do
		local a, b = pair.a, pair.b
		if paired[a] or paired[b] then continue end
		paired[a], paired[b] = true, true
		if Mind.meet(a.mind,b.mind,now) then
			a.model:SetAttribute("Friend",b.id)
			b.model:SetAttribute("Friend",a.id)
		end
	end
end

function Dummies.notice(self: any, pos: Vector3, kind: string)
	local now = os.clock()
	for _, d in self.list do
		local delta = d.hrp.Position-pos
		if math.abs(delta.Y) < 17 and delta.Magnitude < (if kind == "glass" then 42 else 60) then
			Mind.notice(d.mind,pos,now)
		end
	end
end

local function thought(d: Dummy, text: string)
	if d.model:GetAttribute("Thought") ~= text then d.model:SetAttribute("Thought",text) end
end

local function socialWalk(self: any, d: Dummy, now: number): boolean
	local m, pos, hum = d.mind, d.hrp.Position, d.hum
	local buddy, helper
	if m.friend then
		for _, other in self.list do
			if other.id == m.friend then buddy = other break end
		end
	end
	if m.helper and m.gratefulUntil > now then
		local p = Players:GetPlayerByUserId(m.helper)
		helper = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	end
	local function distance(p: Vector3?): number
		if not p or math.abs(p.Y-pos.Y) > 16 then return math.huge end
		return (pos-p).Magnitude
	end
	if distance(m.event) == math.huge then m.event = nil end
	local action = Mind.choose(m,now,distance(m.event),distance(buddy and buddy.hrp.Position),
		buddy ~= nil and buddy.state == "down",distance(helper and helper.Position))
	local target, radius = nil, 7
	if action == "Checking in" or action == "Catching up" then
		target, radius = buddy.hrp.Position, if action == "Checking in" then 4.5 else 8
		-- Take turns leading instead of both stopping at the same distance.
		if action == "Catching up" and d.id < buddy.id then
			return false
		end
		thought(d,action.." #"..buddy.id)
	elseif action == "Grateful" then
		target = helper.Position
		thought(d,"Thanks, "..helper.Parent.Name.."!")
	elseif action == "Exploring" then
		if not d.crew then thought(d,"Exploring") end
		return false
	else
		target = m.event
		radius = if action == "Startled" then 24 elseif action == "Watching" then 15 else 9
		thought(d,action)
	end
	d.goal, d.goalAt = nil, 0
	local away = Vector3.new(pos.X-target.X,0,pos.Z-target.Z)
	local unit = if away.Magnitude < 0.1 then Vector3.xAxis else away.Unit
	if action == "Startled" then hum.WalkSpeed = math.min(10,hum.WalkSpeed*1.6) end
	if (action == "Watching" and away.Magnitude > radius) or math.abs(away.Magnitude-radius) < 1.7 then
		hum:Move(Vector3.zero)
	else
		hum:MoveTo(Vector3.new(target.X,pos.Y,target.Z)+unit*radius)
	end
	return true
end

function Dummies.think(self: any, d: Dummy, now: number)
	local hum = d.hum
	local mob = Bones.mobility(d.body)
	-- a brisk walk for a body this size; the scared walk faster and run when they flee; a broken leg hobbles
	local speed = if mob == "limp" then 2.8 elseif d.persona == "scared" then 6.5 else 5.5
	-- angry: goes for whoever hurt it and shoves them
	if d.angryAt and now < d.angryUntil and d.angryAt.Parent then
		local c = d.angryAt.Character
		local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if r then
			thought(d,"Annoyed")
			hum.WalkSpeed = if mob == "limp" then 2.8 else 12.5
			hum:MoveTo(r.Position)
			if (r.Position - d.hrp.Position).Magnitude < 4.2 and now > d.shoveAt then
				d.shoveAt = now + 1.6
				self.ctx.shove(d.angryAt, d, (r.Position - d.hrp.Position))
			end
			return
		end
	end
	d.angryAt = nil
	-- scared: keeps away from anyone armed who comes close, or from whoever hurt it
	local threat, td = nearestPlayer(d.hrp.Position, 16)
	if d.persona == "scared" and threat and (holdsWeapon(threat) or threat == d.fleeFrom) then
		local away = d.hrp.Position - (threat.Character :: Model):GetPivot().Position
		away = Vector3.new(away.X, 0, away.Z)
		if away.Magnitude > 0.1 then
			thought(d,"Backing away")
			hum.WalkSpeed = if mob == "limp" then 3.2 else 12
			hum:MoveTo(d.hrp.Position + away.Unit * 18)
			d.goal = nil
			return
		end
	end
	hum.WalkSpeed = speed
	if Crew.priority(d,now) then return end
	if socialWalk(self,d,now) then return end
	if not d.goal and now < d.goalAt then hum:Move(Vector3.zero) return end
	if Crew.routine(d,now) then return end
	if not d.goal or now > d.goalAt then
		if d.goal and math.random() < 0.4 then
			-- stand about for a bit
			d.goal = nil
			d.goalAt = now + 2 + math.random() * 4
			hum:Move(Vector3.zero)
			return
		end
		d.goal = self:randomGoal(d)
		d.goalAt = now + 8 + math.random() * 6
	end
	if d.goal then
		hum:MoveTo(d.goal)
		if (Vector3.new(d.goal.X, d.hrp.Position.Y, d.goal.Z) - d.hrp.Position).Magnitude < 3 then
			d.goal = nil
			d.goalAt = now + 1.5 + math.random() * 5
			hum:Move(Vector3.zero)
		end
	end
	local _ = td
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- On the way down and on the ground: what it does with its body.
function Dummies.downMind(self: any, d: Dummy, now: number, dt: number)
	local b = d.body
	local rig = d.rig
	local POSES = Ragdoll.POSES
	local lt, ut = rig.parts.LowerTorso, rig.parts.UpperTorso
	if not lt or not ut then
		return
	end
	local v = lt.AssemblyLinearVelocity
	local speed = v.Magnitude
	if speed > 2.5 then
		d.stillSince = now
	end
	local age = now - d.fallAt
	if not Bones.awake(b) then
		-- passing out on its feet: the knees fold
		local k = 1 - age / 0.5
		Ragdoll.pose(rig, if k > 0 then POSES.crumple(d.id) else nil, if k > 0 then { arms = 0, legs = 0.3 * k, trunk = 0.3 * k, head = 0.2 * k } else 0)
		return
	end
	if d.heldBy then
		Ragdoll.pose(rig, POSES.flail(now), 0.7)
		d.landed = nil
		return
	end
	local under = workspace:Raycast(ut.Position, Vector3.new(0, -70, 0), self.ground)
	local height = if under then ut.Position.Y - under.Position.Y else 70
	if d.landed and (speed > 16 or height > 5.5) then
		d.landed = nil -- thrown again
	end
	if not d.landed then
		if height < 2.2 and v.Y > -8 and speed < 11 and age > 0.3 then
			d.landed = now
		else
			-- how long until it gets there
			local down, g = math.max(-v.Y, 0), workspace.Gravity
			local left = (math.sqrt(down * down + 2 * g * math.max(height - 1.2, 0)) - down) / g
			if left > 0.4 and age > 0.12 then
				-- a long way: arms and legs everywhere
				Ragdoll.pose(rig, POSES.flail(now * 0.95 + d.id), { arms = 0.8, legs = 0.5, trunk = 0.35, head = 0.4 })
			else
				-- hands out toward the ground, wherever it's going (or leaning)
				local way = flat(v) + (if speed < 9 then flat(ut.CFrame.UpVector) * 9 else Vector3.zero)
				local to = (if way.Magnitude > 0.5 then way.Unit * 0.6 else Vector3.zero) - Vector3.yAxis
				Ragdoll.pose(rig, POSES.catch(ut.CFrame:VectorToObjectSpace(to.Unit), d.id),
					{ arms = 1, legs = math.clamp(0.7 - age * 0.8, 0.3, 0.7), trunk = 0.6, head = 1 })
			end
			return
		end
	end
	local lain = now - (d.landed or now)
	local mob = Bones.mobility(b)
	local hurt = b.health < 55 or #Bones.brokenList(b) > 0 or b.bleed > 1
	if now < d.flinch then
		Ragdoll.pose(rig, POSES.curl(now), 0.9)
		return
	end
	-- the wind's knocked out of it: everything it was holding gives
	if lain < 0.45 then
		local k = 1 - lain / 0.45
		Ragdoll.pose(rig, POSES.lie(now, d.id), { arms = 0.1 + 0.25 * k, legs = 0.05 + 0.15 * k, trunk = 0.1 + 0.2 * k, head = 0.25 + 0.4 * k })
		return
	end
	if mob == "crawl" then
		self:crawl(d, now, dt)
		return
	end
	d.crawl = nil
	-- getting up
	if now > d.downMin and now - d.stillSince > (if hurt then 1.8 else 0.9) and (mob == "walk" or mob == "limp") then
		if self:getUp(d) then
			return
		end
	end
	if hurt then
		Ragdoll.pose(rig, POSES.curl(now), 0.15 + 0.4 * math.clamp((lain - 0.45) / 0.9, 0, 1))
	else
		Ragdoll.pose(rig, POSES.lie(now, d.id), 0.16)
	end
end

-- Crawling, when it can't stand but can still use an arm. On its front it drags itself along by its arms, turning its
-- body toward where it's going: away from whoever hurt it (the angry ones come for you), or just somewhere else. It goes
-- in bursts and stops to get its breath, more often the more blood it's lost. One good arm: a slower one-armed drag.
-- On its back it rolls over; if that keeps failing it pushes itself along on its back. Someone close who didn't hurt
-- it: it stops and reaches out to them.
function Dummies.crawl(self: any, d: Dummy, now: number, dt: number)
	local rig = d.rig
	local b = d.body
	local ut, lt = rig.parts.UpperTorso, rig.parts.LowerTorso
	local c = d.crawl
	if not c then
		c = { goal = nil, goalAt = 0, restUntil = 0, burstUntil = now + 2.5 + math.random() * 3, t = 0, rollAt = 0,
			rolls = 0, pleadUntil = 0, pleadTo = nil, pleadSide = "Right", strainAt = 0 }
		d.crawl = c
	end
	local lOk, rOk = Bones.armOk(b, "Left"), Bones.armOk(b, "Right")
	local weak = math.clamp((100 - b.blood) / 60 + (60 - b.health) / 90 + (100 - b.oxygen) / 80, 0, 1)
	local head = flat(ut.CFrame.UpVector) -- lying down, the way the head points
	local prone = ut.CFrame.LookVector.Y < -0.2

	-- where to: away from trouble, or toward it if it's angry
	if now > c.goalAt then
		c.goalAt = now + 2 + math.random() * 1.5
		local foe = if d.attacker and d.attacker.Parent and now - d.attackerAt < 20 then d.attacker else nil
		local foeRoot = foe and foe.Character and foe.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if foeRoot then
			local away = flat(ut.Position - foeRoot.Position)
			if d.persona == "angry" then
				c.goal = foeRoot.Position
			elseif away.Magnitude > 0.1 then
				c.goal = ut.Position + away.Unit * 20
			end
		elseif not c.goal or (flat(c.goal - ut.Position)).Magnitude < 3 then
			c.goal = self:randomGoal(d)
		end
		-- someone close who didn't hurt it: reach out
		local near, nd = nearestPlayer(ut.Position, 9)
		if near and near ~= foe and nd > 2 and (lOk or rOk) and prone and math.random() < 0.45 then
			c.pleadTo = near
			c.pleadUntil = now + 2.2 + math.random() * 1.5
			c.pleadSide = if rOk then "Right" else "Left"
		end
	end
	local goal = c.goal or (ut.Position + head * 10)
	local want = flat(goal - ut.Position)
	if c.pleadTo and now < c.pleadUntil then
		local pr = c.pleadTo.Character and c.pleadTo.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if pr then
			want = flat(pr.Position - ut.Position)
		end
	end
	local mass = ut:GetMass() + lt:GetMass()
	-- turn toward it (about the vertical, through the chest)
	local function steer(rate: number)
		if want.Magnitude < 0.5 or head.Magnitude < 0.3 then
			return
		end
		local h, g = head.Unit, want.Unit
		local ang = math.atan2(h:Cross(g).Y, h:Dot(g))
		local spin = ut.AssemblyAngularVelocity.Y
		local target = math.clamp(ang * 1.6, -1.4, 1.4) * rate
		ut:ApplyAngularImpulse(Vector3.new(0, (target - spin) * mass * 0.35 * math.min(1, dt * 8), 0))
	end

	if not prone then
		-- on its back: roll over (a few tries), else scoot along on its back
		if c.rolls < 3 then
			if now > c.rollAt then
				c.rollAt = now + 1.5
				c.rolls += 1
				local axis = ut.CFrame.UpVector
				local side = if math.random() < 0.5 then "Left" else "Right"
				local s = if side == "Left" then 1 else -1
				ut:ApplyAngularImpulse(axis * s * ut:GetMass() * 9)
				lt:ApplyAngularImpulse(axis * s * lt:GetMass() * 9)
				c.rollSide = side
			end
			Ragdoll.pose(rig, Ragdoll.POSES.roll(now, c.rollSide or "Left"), 0.9)
			return
		end
		c.t += dt * (1 - 0.4 * weak)
		Ragdoll.pose(rig, Ragdoll.POSES.scoot(c.t), 1.0)
		local push = math.max(0, math.cos(c.t * 2.4))
		if head.Magnitude > 0.3 then
			local along = ut.AssemblyLinearVelocity:Dot(head.Unit)
			local wantV = 1.3 * push * (1 - 0.5 * weak)
			if along < wantV then
				local j = head.Unit * (wantV - along) * mass * math.min(1, dt * 8)
				ut:ApplyImpulse(j * 0.6)
				lt:ApplyImpulse(j * 0.4)
			end
		end
		steer(0.35)
		return
	end
	c.rolls = 0

	-- reaching out
	if c.pleadTo and now < c.pleadUntil then
		Ragdoll.pose(rig, Ragdoll.POSES.plead(now, c.pleadSide), 1.0)
		steer(0.6)
		return
	end
	c.pleadTo = nil
	-- getting its breath back
	if now < c.restUntil then
		Ragdoll.pose(rig, Ragdoll.POSES.crawlRest(now), 0.7)
		return
	end
	if now > c.burstUntil then
		c.restUntil = now + 0.7 + 2.2 * weak + math.random() * 0.8
		c.burstUntil = c.restUntil + 2.5 + 4 * (1 - weak) + math.random() * 2.5
		return
	end
	if now > c.strainAt then
		c.strainAt = now + 2.5 + math.random() * 3
		self.ctx.fx("strain", { model = d.model, pos = ut.Position, weak = weak })
	end

	-- pull: one arm or both
	local both = lOk and rOk
	local rate = (if both then 1 else 0.75) * (1 - 0.45 * weak)
	c.t += dt * rate
	local side = if lOk then "Left" else "Right"
	if both then
		Ragdoll.pose(rig, Ragdoll.POSES.crawl(c.t), 1.15)
	else
		Ragdoll.pose(rig, Ragdoll.POSES.crawlOne(c.t, side), 1.15)
	end
	-- while an arm is pulling the body slides the way the head points
	local pull = if both then math.abs(math.cos(c.t * 2.6)) else math.max(0, -math.cos(c.t * 2.2))
	if head.Magnitude > 0.3 then
		local v = ut.AssemblyLinearVelocity
		local along = v:Dot(head.Unit)
		local wantV = (if both then 2.7 else 2.4) * pull * (1 - 0.4 * weak)
		if along < wantV then
			local j = head.Unit * (wantV - along) * mass * math.min(1, dt * 8)
			ut:ApplyImpulse(j * 0.6)
			lt:ApplyImpulse(j * 0.4)
		end
	end
	steer(if both then 0.5 else 0.35)
end

-- sudden stops hurt (falls, walls, the wrecking ball); also notices long falls
function Dummies.impacts(self: any, d: Dummy, now: number)
	local rig = d.rig
	local ignore = now < d.ignoreUntil
	local lt = rig.parts.LowerTorso
	if lt then
		d.peakY = math.max(d.peakY, lt.Position.Y)
	end
	for _, p in rig.parts do
		local v = p.AssemblyLinearVelocity
		local v0 = d.vprev[p] or v
		d.vprev[p] = v
		if ignore then
			continue
		end
		local dv = (v0 - v).Magnitude
		if dv > IMPACT_MIN and v.Magnitude < v0.Magnitude - 8 then
			local dmg = (dv - IMPACT_MIN) * IMPACT_SCALE
			if lt and d.peakY - lt.Position.Y > 50 and not d.reported.fall then
				d.reported.fall = true
				credit(self, d, "fall", { "fall" })
			end
			if lt then
				d.peakY = lt.Position.Y
			end
			-- one landing is one blow: the part that hit hardest counts in full, the rest much less
			local share = Bones.landingShare(d.landing, p.Name, dmg, now)
			self:hit(d, p, dmg, "impact", Vector3.zero, 0, p.Position, nil, nil, nil, share)
			if dv > 40 then
				self.ctx.fx("thud", { pos = p.Position, power = dv })
			end
		end
	end
	if d.reported.fall and lt and lt.AssemblyLinearVelocity.Magnitude < 3 then
		d.reported.fall = nil
	end
end

function Dummies.remove(self: any, d: Dummy)
	local i = table.find(self.list, d)
	if i then
		table.remove(self.list, i)
	end
	for _, other in self.list do
		if other.mind.friend == d.id then
			Mind.forget(other.mind)
			other.model:SetAttribute("Friend",nil)
		end
	end
	self.byModel[d.model] = nil
	d.model:Destroy()
end

-- one dummy's frame
local function step(self: any, d: Dummy, dt: number, now: number)
	local b = d.body
	if not d.model.Parent then
		self:remove(d)
		return
	end
	-- the body's own clock: bleeding, waking up
	local ev = Bones.tick(b, dt)
	if ev == "died" then
		died(self, d, { d.attackerWeapon or "trap", "bleed" })
	elseif ev == "fainted" then
		self:drop(d, 3)
		self:publish(d)
	elseif ev == "woke" then
		self:publish(d)
	end
	d.balance = math.min(60, d.balance + dt * 45)
	if d.state == "dead" then
		if d.rig.ragdolled then
			self:impacts(d, now)
		end
		local fade = d.fade
		if fade and now >= d.poseAt then
			d.poseAt = now + 0.05
			local k = 1 - (now - fade.t0) / fade.dur
			if k <= 0 then
				d.fade = nil
				Ragdoll.pose(d.rig, nil, 0)
			else
				Ragdoll.pose(d.rig, fade.pose, { arms = 0.12 * k, legs = 0.32 * k, trunk = 0.35 * k, head = 0.3 * k })
			end
		end
		if now - d.deadAt > DEAD_FOR and not d.heldBy then
			self:remove(d)
		end
		return
	end
	if d.rig.ragdolled then
		self:impacts(d, now)
	else
		-- standing: a big sudden change (a car, the sweeper, the wrecking ball) knocks it over
		local v = d.hrp.AssemblyLinearVelocity
		local dv = (v - d.hrpPrev).Magnitude
		if now > d.ignoreUntil and dv > 38 then
			local fell = d.lastVY < -25 and v.Y > d.lastVY + 25
			self:drop(d, 1.5)
			if fell then
				-- landed on its feet from a height: the legs take it (a short drop jars them; a long one breaks them)
				local dmg = math.max(0, dv - 34 * K) * 1.25
				for _, leg in { "Left", "Right" } do
					local foot = d.rig.parts[leg .. "Foot"]
					self:hit(d, foot, dmg * (0.85 + math.random() * 0.3), "impact", Vector3.zero, 0, foot.Position, nil, nil,
						nil, 0.25)
					Bones.hit(b, leg .. "LowerLeg", dmg * 0.9 * (0.8 + math.random() * 0.4), "impact", nil, 0.1)
					Bones.hit(b, leg .. "UpperLeg", dmg * 0.55, "impact", nil, 0.1)
				end
			else
				self:hit(d, d.rig.parts.UpperTorso, (dv - 38) * 0.8, "impact", Vector3.zero, 0, d.hrp.Position, nil, nil)
			end
			self:publish(d)
		end
		d.lastVY = v.Y
		d.hrpPrev = v
		if d.hrp.Position.Y < -40 then
			self:drop(d)
		end
		local s = d.stumble
		if s and not d.rig.ragdolled then
			local left = s.v * math.exp(-(now - s.t0) * CATCH)
			if s.trips and now > s.trips then
				-- its feet didn't keep up: they stop, the rest of it doesn't
				self:drop(d, 1.1)
				d.ignoreUntil = now + 0.12
				local feet = d.hrp.Position.Y - d.hum.HipHeight - 1
				for _, p in d.rig.parts do
					local h = math.clamp((p.Position.Y - feet) / 4.6, 0, 1.25)
					p.AssemblyLinearVelocity = s.dir * (left * 0.5 + 9) * 1.5 * h + Vector3.new(0, math.min(v.Y, 0), 0)
				end
			elseif left < 1.3 or d.state ~= "stand" then
				d.stumble = nil
				d.hum.AutoRotate = true
				d.hum.WalkSpeed = 5.5
				d.hum:Move(Vector3.zero)
			else
				d.hum:Move(s.dir * (left / s.v))
			end
		end
	end
	if d.state == "getup" then
		if now - d.stateAt > (d.getupFor or 1.7) then
			self:setState(d, "stand")
			d.hum.WalkSpeed = 5.5
		end
	elseif d.state == "stand" then
		if Bones.mobility(b) ~= "walk" and Bones.mobility(b) ~= "limp" then
			self:drop(d)
		elseif now > d.brainAt then
			d.brainAt = now + 0.2 + math.random() * 0.1
			self:think(d, now)
		end
	elseif d.state == "down" then
		if now > d.poseAt then
			local every = if d.landed then 0.1 else 0.05
			d.poseAt = now + every
			self:downMind(d, now, every)
		end
	end
	-- fell off the world
	if d.hrp.Position.Y < -60 then
		self:remove(d)
	end
end

-- its body on its feet, posed here the way every client poses it
local function animate(d: Dummy, dt: number, now: number, clock: number)
	if d.rig.ragdolled or not d.model.Parent or (d.state ~= "stand" and d.state ~= "getup" and d.state ~= "ride") then
		return
	end
	local m = d.move
	Moves.apply(m, Moves.pose(m, clock, dt), dt)
	-- which foot is in front, now and then: the clients count their own steps from there
	if now > d.strideAt and m.gait.move > 0.5 then
		d.strideAt = now + 1
		d.model:SetAttribute("Stride", math.round(m.gait.phase * 500) / 500)
	end
end

function Dummies.update(self: any, dt: number)
	local now = os.clock()
	local clock = workspace:GetServerTimeNow()
	if now >= (self.nextSocial or 0) then
		self.nextSocial = now + 0.5
		local ok, err = pcall(self.socialTick,self,now)
		if not ok then warn("Dummy friendships: "..tostring(err)) end
	end
	for _, d in table.clone(self.list) do
		-- one broken dummy must not stop the others
		local ok, err = pcall(step, self, d, dt, now)
		if ok then
			ok, err = pcall(animate, d, dt, now, clock)
		end
		if not ok then
			d.fails = (d.fails or 0) + 1
			warn(("dummy %s update failed: %s"):format(d.model.Name, tostring(err)))
			if d.fails > 30 then
				self:remove(d)
			end
		end
	end
	-- keep the yard stocked
	if self:aliveCount() < self.ctx.stock and now > (self.restockAt or 0) then
		self.restockAt = now + 2.5
		local start = if self.nextId < self.ctx.stock then self.ctx.spawns[self.nextId+1] else nil
		local ok, err = pcall(self.spawn, self, start)
		if not ok then
			-- back off, and say why (a live server once refused a property every single time)
			self.spawnFails = (self.spawnFails or 0) + 1
			self.restockAt = now + math.min(30, 2.5 * self.spawnFails)
			warn("dummy spawn failed: " .. tostring(err))
		else
			self.spawnFails = 0
		end
	end
end

return Dummies
