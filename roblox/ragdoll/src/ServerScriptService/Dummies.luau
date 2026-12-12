--!strict
-- The dummies: R15 bodies with real joints (Ragdoll), a body model (Bones) and a small mind.
--   local dummies = Dummies.new(ctx)   ctx = { folder, spawns = { CFrame }, zones = { {center, radius} },
--                                              fx = function(kind, data), reward = function(player, event, tags, n),
--                                              exclude = { Instance } }
--   dummies:spawn(cf?)                  -> d
--   dummies:find(part)                  -> d? (the dummy a part belongs to)
--   dummies:trace(d, origin, dir, power, thick, onlyPart?, boneCost?) -> path, entryPart?, entryPos?
--   dummies:hit(d, part, amount, kind, dir, knock, pos, player?, weaponId?, path?)
--   dummies:blast(center, radius, damage, knock, player?, weaponId?)
--   dummies:heal(d, player)
--   dummies:update(dt)                  -- every Heartbeat
-- What happens to a dummy is physical: a hard enough knock (or a broken leg, or passing out) drops it into a
-- full ragdoll; anything that stops it fast (the floor after a fall, a wall, the wrecking ball) hurts the part
-- that hit, by how hard. Awake, it braces when it falls, curls up when it's hurt, gets up when it can, limps on a
-- broken leg and drags itself along by its arms when it can't stand. Out cold, it's limp.
-- Inside, each one has a hidden anatomy (Anatomy): a bullet is followed through the body, and what it passes
-- through decides what happens (a brain, a spinal cord, the heart, an artery...).

local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local RS = game:GetService("ReplicatedStorage")
local Bones = require(RS:WaitForChild("Bones"))
local Anatomy = require(RS:WaitForChild("Anatomy"))
local Ragdoll = require(script.Parent:WaitForChild("Ragdoll"))
local DummyBody = require(script.Parent:WaitForChild("DummyBody"))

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

pcall(function()
	PhysicsService:RegisterCollisionGroup("Dummies")
end)

local LOOKS = {
	{ name = "Crash Test", body = Color3.fromRGB(240, 196, 40), joint = Color3.fromRGB(30, 30, 32), marker = true },
	{ name = "Lab Grey", body = Color3.fromRGB(196, 198, 204), joint = Color3.fromRGB(60, 62, 70), marker = true },
	{ name = "Safety Orange", body = Color3.fromRGB(236, 120, 36), joint = Color3.fromRGB(34, 34, 36), marker = true },
	{ name = "Steel Blue", body = Color3.fromRGB(96, 128, 168), joint = Color3.fromRGB(38, 40, 46), marker = true },
	{ name = "Bone White", body = Color3.fromRGB(232, 226, 210), joint = Color3.fromRGB(110, 100, 86), marker = false },
}
local PERSONAS = { "calm", "calm", "scared", "scared", "angry" }

export type Dummy = {
	id: number,
	model: Model,
	rig: any,
	body: Bones.Body,
	hum: Humanoid,
	hrp: BasePart,
	look: string,
	persona: string,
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
}

function Dummies.new(ctx: any)
	local self = setmetatable({}, Dummies)
	self.ctx = ctx
	self.list = {} :: { Dummy }
	self.byModel = {} :: { [Model]: Dummy }
	self.nextId = 0
	self.template = nil :: Model?
	self.markerId = ctx.markerDecal
	return self
end

-- one blank R15 body, made once (avatar loading is slow), cloned for every dummy
function Dummies.makeTemplate(self: any): Model
	if self.template then
		return self.template
	end
	local desc = Instance.new("HumanoidDescription")
	-- human proportions (longer legs, narrower shoulders, a smaller head), not the stocky default
	desc.BodyTypeScale = 1
	desc.ProportionScale = 1
	local model = Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	model.Name = "Dummy"
	for _, d in model:GetDescendants() do
		-- no Animator: clients animate dummies themselves (DummyAnim), and an Animator would overwrite that
		if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Animator") or (d:IsA("Decal") and d.Name == "face") then
			d:Destroy()
		end
	end
	-- Roblox now builds avatars with AnimationConstraint joints (and its own ball sockets). Dummies use classic
	-- Motor6D joints instead, with this game's own ragdoll joints and muscles (Ragdoll.setup): one Motor6D per
	-- AnimationConstraint, at the same two attachments.
	for _, j in model:GetDescendants() do
		if j:IsA("AnimationConstraint") then
			local a0, a1 = j.Attachment0, j.Attachment1
			if a0 and a1 and a0.Parent and a1.Parent and a0.Parent:IsA("BasePart") and a1.Parent:IsA("BasePart") then
				local m = Instance.new("Motor6D")
				m.Name = j.Name
				m.Part0 = a0.Parent :: BasePart
				m.Part1 = a1.Parent :: BasePart
				m.C0 = a0.CFrame
				m.C1 = a1.CFrame
				m.Parent = j.Parent
			end
			j:Destroy()
		elseif j:IsA("BallSocketConstraint") or j:IsA("NoCollisionConstraint") or j:IsA("WrapTarget")
			or j:IsA("FaceControls") then
			j:Destroy()
		end
	end
	-- the crash-test dummy's shell over the invisible R15 body (DummyBody)
	DummyBody.build(model)
	local hum = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.NameDisplayDistance = 0
	self.template = model
	return model
end

local function paint(model: Model, look: any, marker: string?)
	local bc = model:FindFirstChildOfClass("BodyColors")
	if bc then
		bc:Destroy()
	end
	DummyBody.paint(model, look, marker)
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

-- a fresh dummy at cf (or at a random spawn pad)
function Dummies.spawn(self: any, cf: CFrame?, lookIndex: number?): Dummy?
	if self:aliveCount() >= MAX_ALIVE or #self.list >= MAX_TOTAL then
		return nil
	end
	local template = self:makeTemplate()
	self.nextId += 1
	local model = template:Clone()
	local look = LOOKS[lookIndex or math.random(#LOOKS)]
	paint(model, look, self.markerId)
	model.Name = "Dummy" .. self.nextId
	local hum = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local hrp = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local at = cf or self.ctx.spawns[math.random(#self.ctx.spawns)]
	local standY = hum.HipHeight + hrp.Size.Y / 2
	model:PivotTo(CFrame.new(at.Position + Vector3.new(0, standY + 0.2, 0)) * at.Rotation)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.CollisionGroup = "Dummies"
		end
	end
	model:SetAttribute("Dummy", true)
	model:SetAttribute("Look", look.name)
	model.Parent = self.ctx.folder
	local okRig, rig = pcall(Ragdoll.setup, model)
	if not okRig then
		model:Destroy() -- no half-built shells left standing about
		error(rig, 0)
	end
	Ragdoll.serverOwn(rig)
	local persona = PERSONAS[math.random(#PERSONAS)]
	hum.WalkSpeed = if persona == "scared" then 11 else 8
	local now = os.clock()
	local d: Dummy = {
		id = self.nextId,
		model = model,
		rig = rig,
		body = Bones.new(),
		hum = hum,
		hrp = hrp,
		look = look.name,
		persona = persona,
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
		goalAt = 0,
		brainAt = now + math.random(),
		poseAt = 0,
		fleeFrom = nil,
		angryAt = nil,
		angryUntil = 0,
		shoveAt = 0,
		rollAt = 0,
		deadAt = 0,
		reported = {},
	}
	model:SetAttribute("Persona", persona)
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
		table.insert(art, ("%s:%.2f,%.2f,%.2f"):format(a.part, a.at[1], a.at[2], a.at[3]))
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
end

-- Follow a straight path through a dummy's body (Anatomy.trace): `origin` and `dir` in the world. Only the visible
-- body counts. `onlyPart` limits it to one part (a blow lands on the part it lands on). Returns the path, the part
-- it went in through and where (nil if it passed the body by).
function Dummies.trace(self: any, d: Dummy, origin: Vector3, dir: Vector3, power: number, thick: number,
	onlyPart: BasePart?, boneCost: number?): (Anatomy.Path, BasePart?, Vector3?)
	local u = if dir.Magnitude > 1e-6 then dir.Unit else Vector3.new(0, 0, -1)
	local rays = {}
	for _, name in Bones.PARTS do
		local p = d.rig.parts[name] :: BasePart?
		if p and (not onlyPart or p == onlyPart) then
			local o = p.CFrame:PointToObjectSpace(origin)
			local v = p.CFrame:VectorToObjectSpace(u)
			local inset = p:GetAttribute("SkinInset")
			local iv = if typeof(inset) == "Vector3" then inset else Vector3.zero
			table.insert(rays, {
				name = name,
				size = { p.Size.X, p.Size.Y, p.Size.Z },
				inset = { iv.X, iv.Y, iv.Z },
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
	d.model:SetAttribute("State", state)
end

-- into a full ragdoll
function Dummies.drop(self: any, d: Dummy, minDown: number?)
	if d.state == "dead" and d.rig.ragdolled then
		return
	end
	if not d.rig.ragdolled then
		d.hum:Move(Vector3.zero)
		Ragdoll.fall(d.rig)
		for _, p in d.rig.parts do
			d.vprev[p] = p.AssemblyLinearVelocity
		end
		d.peakY = d.hrp.Position.Y
	end
	if d.state ~= "dead" then
		self:setState(d, "down")
	end
	d.downMin = math.max(d.downMin, os.clock() + (minDown or 1.4))
	d.stillSince = os.clock()
end

-- shove the whole body along `dir` by `knock` studs/s, with an extra kick where it was hit
function Dummies.push(self: any, d: Dummy, dir: Vector3, knock: number, part: BasePart?, pos: Vector3?)
	if dir.Magnitude < 1e-3 or knock <= 0 then
		return
	end
	local u = dir.Unit
	d.ignoreUntil = os.clock() + 0.15
	knock *= K
	for _, p in d.rig.parts do
		p:ApplyImpulse(u * knock * 0.55 * p:GetMass())
	end
	if part and d.rig.parts[part.Name] == part then
		-- the part that was hit takes the most, at the spot it was hit: it twists the body round that point
		part:ApplyImpulseAtPosition(u * knock * 0.9 * part:GetMass(), pos or part.Position)
	end
end

local function died(self: any, d: Dummy, tags: { string })
	if d.state == "dead" then
		return
	end
	self:drop(d)
	self:setState(d, "dead")
	d.deadAt = os.clock()
	Ragdoll.pose(d.rig, nil, 0)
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
-- (dummies:trace), if anything was traced.
function Dummies.hit(self: any, d: Dummy, part: BasePart, amount: number, kind: string, dir: Vector3, knock: number,
	pos: Vector3, player: Player?, weaponId: string?, path: { Anatomy.Hit }?)
	local now = os.clock()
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
	local res = Bones.hit(d.body, partName, amount, kind, path)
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
	self.ctx.fx("hit", { model = d.model, part = part, pos = pos, dir = dir, amount = amount, kind = kind })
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
		self:push(d, dir, knock, part, pos)
		died(self, d, tags)
	elseif d.state == "dead" then
		self:push(d, dir, knock, part, pos)
	elseif d.rig.ragdolled then
		self:push(d, dir, knock, part, pos)
		d.downMin = math.max(d.downMin, now + 0.8)
	else
		d.balance -= knock
		local legGone = mob ~= "walk" and mob0 == "walk"
		if d.balance < 0 or knock >= 45 or legGone or res.fainted or mob == "none" or mob == "crawl" then
			self:drop(d, if res.fainted then 3 else 1.4)
			self:push(d, dir, knock, part, pos)
		else
			-- a stagger: the feet stay under it
			local flat = Vector3.new(dir.X, 0, dir.Z)
			if flat.Magnitude > 1e-3 then
				d.hrp.AssemblyLinearVelocity += flat.Unit * knock * 0.6 * K
			end
			d.ignoreUntil = now + 0.2
			self.ctx.fx("stagger", { model = d.model, dir = dir, part = part })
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
			self:hit(d, closest, damage * f, "blast", dir, knock * (0.35 + 0.65 * f), closest.Position, player, weaponId)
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
	self:setState(d, "getup")
	d.balance = 60
	d.hrpPrev = Vector3.zero
	d.ignoreUntil = os.clock() + 0.5
	self.ctx.fx("getup", { model = d.model, blend = blend, prone = prone })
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

function Dummies.think(self: any, d: Dummy, now: number)
	local hum = d.hum
	local mob = Bones.mobility(d.body)
	local speed = if mob == "limp" then 4 elseif d.persona == "scared" then 11 else 8
	-- angry: goes for whoever hurt it and shoves them
	if d.angryAt and now < d.angryUntil and d.angryAt.Parent then
		local c = d.angryAt.Character
		local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if r then
			hum.WalkSpeed = if mob == "limp" then 4 else 13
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
			hum.WalkSpeed = speed + 3
			hum:MoveTo(d.hrp.Position + away.Unit * 18)
			d.goal = nil
			return
		end
	end
	hum.WalkSpeed = speed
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

-- on the ground: what it does with its body
function Dummies.downMind(self: any, d: Dummy, now: number, dt: number)
	local b = d.body
	local rig = d.rig
	local lt, ut = rig.parts.LowerTorso, rig.parts.UpperTorso
	if not lt or not ut then
		return
	end
	local speed = lt.AssemblyLinearVelocity.Magnitude
	if speed > 2.5 then
		d.stillSince = now
	end
	if not Bones.awake(b) then
		Ragdoll.pose(rig, nil, 0)
		return
	end
	local mob = Bones.mobility(b)
	local t = now
	if d.heldBy then
		Ragdoll.pose(rig, Ragdoll.POSES.flail(t), 0.7)
		return
	end
	if speed > 14 then
		-- flying or tumbling: brace
		Ragdoll.pose(rig, Ragdoll.POSES.brace(t), 1.0)
		return
	end
	if mob == "crawl" then
		local prone = ut.CFrame.LookVector.Y < -0.2
		if not prone and now > d.rollAt then
			-- on its back: roll over onto its front
			d.rollAt = now + 1.4
			local axis = ut.CFrame.UpVector
			local s = if math.random() < 0.5 then 1 else -1
			ut:ApplyAngularImpulse(axis * s * ut:GetMass() * 9)
			lt:ApplyAngularImpulse(axis * s * lt:GetMass() * 9)
			Ragdoll.pose(rig, Ragdoll.POSES.curl(t), 0.5)
			return
		end
		Ragdoll.pose(rig, Ragdoll.POSES.crawl(t), 1.15)
		-- pull: while an arm is pulling, the body slides the way the head points
		local pull = math.cos(t * 2.6)
		local head = Vector3.new(ut.CFrame.UpVector.X, 0, ut.CFrame.UpVector.Z)
		if prone and head.Magnitude > 0.3 then
			local v = ut.AssemblyLinearVelocity
			local along = v:Dot(head.Unit)
			local want = 2.6 * math.abs(pull)
			if along < want then
				local m = ut:GetMass() + lt:GetMass()
				local j = head.Unit * (want - along) * m * math.min(1, dt * 8)
				ut:ApplyImpulse(j * 0.6)
				lt:ApplyImpulse(j * 0.4)
			end
		end
		return
	end
	local hurt = b.health < 55 or #Bones.brokenList(b) > 0 or b.bleed > 1
	-- getting up
	if now > d.downMin and now - d.stillSince > (if hurt then 1.8 else 0.9) and (mob == "walk" or mob == "limp") then
		if self:getUp(d) then
			return
		end
	end
	if hurt then
		Ragdoll.pose(rig, Ragdoll.POSES.curl(t), 0.55)
	else
		Ragdoll.pose(rig, Ragdoll.POSES.brace(t), 0.3)
	end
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
			local res = self:hit(d, p, dmg, "impact", Vector3.zero, 0, p.Position, nil, nil)
			if dv > 40 then
				self.ctx.fx("thud", { pos = p.Position, power = dv })
			end
			local _ = res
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
				-- landed on its feet from a height: the legs take it
				local dmg = (dv - 30) * 1.4
				for _, leg in { "Left", "Right" } do
					self:hit(d, d.rig.parts[leg .. "Foot"], dmg * (0.85 + math.random() * 0.3), "impact", Vector3.zero, 0,
						d.rig.parts[leg .. "Foot"].Position, nil, nil)
					Bones.hit(b, leg .. "LowerLeg", dmg * 0.9 * (0.8 + math.random() * 0.4), "impact")
					Bones.hit(b, leg .. "UpperLeg", dmg * 0.55, "impact")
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
	end
	if d.state == "getup" then
		if now - d.stateAt > 1.5 then
			self:setState(d, "stand")
			d.hum.WalkSpeed = 8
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
			d.poseAt = now + 0.1
			self:downMind(d, now, 0.1)
		end
	end
	-- fell off the world
	if d.hrp.Position.Y < -60 then
		self:remove(d)
	end
end

function Dummies.update(self: any, dt: number)
	local now = os.clock()
	for _, d in table.clone(self.list) do
		-- one broken dummy must not stop the others
		local ok, err = pcall(step, self, d, dt, now)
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
		local ok, err = pcall(self.spawn, self)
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
