--!strict
-- The body model of a dummy: one bone per R15 part, the spine, the organs (Anatomy), plus health, blood, oxygen and
-- consciousness. Pure logic (no Roblox instances), so tests/body.test.luau and tests/anatomy.test.luau run it
-- outside Roblox. The server keeps one Body per dummy:
--   local body = Bones.new()
--   local ev = Bones.hit(body, "LeftUpperLeg", 70, "blunt", path?) -> { broke = "Left Femur"?, died, fainted, new = {...} }
--   Bones.tick(body, dt)                                     -> bleeding, breathing, waking up, dying
--   Bones.mobility(body) -> "walk" | "limp" | "crawl" | "none";   Bones.armOk(body, "Left") -> bool
-- `path` is what a bullet, fragment or blade went through (Anatomy.trace): what it hit decides what happens.
--   brain or brainstem: dead at once.         spinal cord: legs paralysed (back), or everything (neck, and they stop
--   breathing).   heart: it stops.   arteries: fast bleeding (out of the wound if near the skin).   lungs and
--   windpipe: they can't breathe well.   liver, spleen, kidneys: heavy internal bleeding.   bones: they break.
-- Without a path (a blow, a fall, a blast's shove) the part's bone, health and consciousness take it, and very
-- hard blows can still break the spine, burst an organ, or fracture the skull into the brain.
-- Death comes from the brain, from blood loss, or from the brain running out of oxygen (no heartbeat, no breath).

-- in Roblox the module next to this one; outside it (the tests), the file next to this one
local Anatomy = require((if script then (script :: any).Parent:WaitForChild("Anatomy") else "./Anatomy") :: any)

local Bones = {}

export type Bone = { part: string, name: string, hp: number, max: number, broken: boolean, side: string?, limb: string }
export type Vert = { name: string, hp: number, max: number, broken: boolean }
export type Body = {
	bones: { [string]: Bone },
	order: { string },
	spine: { [string]: Vert }, -- C (neck), T (back), L (low back)
	hurt: { [string]: boolean }, -- structures already injured (Anatomy ids)
	inj: { string }, -- what's wrong, in order, for the HUD and the logs
	arteries: { { part: string, at: { number } } }, -- open arteries near the skin: they spurt
	paralysis: string, -- "none" | "legs" | "full"
	heart: boolean, -- beating
	oxygen: number, -- 100 = fine; below 45 out cold; 0 = dead
	brain: number, -- blunt injury to the brain (skull fractures): 60 = dead
	health: number, -- 0 = dead (overall trauma)
	blood: number, -- 100 = full; below 30 they pass out, 0 = dead
	bleed: number, -- blood lost per second from wounds that clot
	fastBleed: number, -- from arteries and organs: doesn't clot, slows as the pressure drops
	conscious: number, -- 100 = awake; below 35 they're out cold
	shock: number, -- recent damage (decays); a big spike knocks them out
	alive: boolean,
	cause: string?, -- what killed it
	outFor: number, -- seconds they stay out at least
	breaks: number,
}
export type HitResult = {
	broke: string?,
	brokePart: string?,
	died: boolean,
	fainted: boolean,
	damage: number,
	new: { Anatomy.Def }, -- structures injured by this hit
	paralysed: string?, -- "legs" or "full", if this hit did it
}
export type PathHit = Anatomy.Hit

-- part, bone name, bone hp, side, limb ("head", "torso", "arm", "leg")
local DEFS = {
	{ "Head", "Skull", 70, nil, "head" },
	{ "UpperTorso", "Ribs", 95, nil, "torso" },
	{ "LowerTorso", "Pelvis", 120, nil, "torso" },
	{ "LeftUpperArm", "Left Humerus", 55, "Left", "arm" },
	{ "LeftLowerArm", "Left Forearm", 45, "Left", "arm" },
	{ "LeftHand", "Left Hand", 44, "Left", "arm" },
	{ "RightUpperArm", "Right Humerus", 55, "Right", "arm" },
	{ "RightLowerArm", "Right Forearm", 45, "Right", "arm" },
	{ "RightHand", "Right Hand", 44, "Right", "arm" },
	{ "LeftUpperLeg", "Left Femur", 85, "Left", "leg" },
	{ "LeftLowerLeg", "Left Tibia", 62, "Left", "leg" },
	{ "LeftFoot", "Left Ankle", 52, "Left", "leg" },
	{ "RightUpperLeg", "Right Femur", 85, "Right", "leg" },
	{ "RightLowerLeg", "Right Tibia", 62, "Right", "leg" },
	{ "RightFoot", "Right Ankle", 52, "Right", "leg" },
}
Bones.PARTS = {} :: { string }
for _, d in DEFS do
	table.insert(Bones.PARTS, d[1])
end

-- how much of a hit reaches health, by where it lands. Overall trauma is the slow way to die: what kills is what a
-- hit reaches (the brain, the heart, an artery, the airway), so a dummy lives long enough to limp, crawl and bleed.
local VITAL = { head = 0.8, torso = 0.7, arm = 0.15, leg = 0.2 }
Bones.VITAL = VITAL
-- by kind of hit: bone damage, health damage, bleeding opened, knock to consciousness
local KIND = {
	blunt = { bone = 1.0, health = 0.65, bleed = 0.0, daze = 1.0 },
	impact = { bone = 1.0, health = 0.7, bleed = 0.0, daze = 0.9 },
	bullet = { bone = 0.55, health = 0.9, bleed = 0.9, daze = 0.5 },
	blast = { bone = 0.9, health = 1.0, bleed = 0.35, daze = 1.2 },
	cut = { bone = 0.25, health = 0.7, bleed = 1.2, daze = 0.3 },
	shrapnel = { bone = 0.6, health = 0.6, bleed = 0.8, daze = 0.3 },
}
-- kinds that cut into the body (their path's structures are injured outright)
local PIERCE = { bullet = true, cut = true, shrapnel = true }
-- what a penetrating hit does to the bone it meets, by kind
local BONE_HIT = { bullet = 2.2, shrapnel = 1.4, cut = 0.8 }
local VERB = {
	brain = "destroyed", stem = "destroyed", cord = "severed", heart = "hit", lung = "punctured", airway = "torn",
	artery = "cut", organ = "ruptured", gut = "torn", jaw = "broken", vert = "fractured",
}
local CAUSE = { brain = "Shot through the brain", stem = "Brainstem destroyed" }
Bones.KINDS = KIND

local function spine(): { [string]: Vert }
	return {
		C = { name = "Neck vertebrae", hp = 45, max = 45, broken = false },
		T = { name = "Thoracic spine", hp = 70, max = 70, broken = false },
		L = { name = "Lumbar spine", hp = 65, max = 65, broken = false },
	}
end

function Bones.new(): Body
	local b: Body = {
		bones = {},
		order = {},
		spine = spine(),
		hurt = {},
		inj = {},
		arteries = {},
		paralysis = "none",
		heart = true,
		oxygen = 100,
		brain = 0,
		health = 100,
		blood = 100,
		bleed = 0,
		fastBleed = 0,
		conscious = 100,
		shock = 0,
		alive = true,
		cause = nil,
		outFor = 0,
		breaks = 0,
	}
	for _, d in DEFS do
		b.bones[d[1]] = { part = d[1], name = d[2], hp = d[3], max = d[3], broken = false, side = d[4], limb = d[5] }
		table.insert(b.order, d[1])
	end
	return b
end

local function knockOut(b: Body, seconds: number)
	b.conscious = math.min(b.conscious, 10)
	b.outFor = math.max(b.outFor, seconds)
end

local function kill(b: Body, cause: string)
	if not b.alive then
		return
	end
	b.alive = false
	b.health = 0
	b.conscious = 0
	b.cause = cause
end

local function note(b: Body, text: string)
	if not table.find(b.inj, text) then
		table.insert(b.inj, text)
		if #b.inj > 14 then
			table.remove(b.inj, 1)
		end
	end
end

-- one structure is injured: what that does (once per structure)
local function injure(b: Body, def: Anatomy.Def, part: string, at: { number }, res: HitResult)
	if b.hurt[def.id] then
		return
	end
	b.hurt[def.id] = true
	table.insert(res.new, def)
	note(b, def.name .. " " .. (VERB[def.kind] or "hit"))
	local k = def.kind
	if k == "brain" or k == "stem" then
		kill(b, CAUSE[k])
	elseif k == "cord" then
		if def.level == "C" then
			b.paralysis = "full"
			res.paralysed = "full"
		elseif b.paralysis ~= "full" then
			b.paralysis = "legs"
			res.paralysed = "legs"
		end
	elseif k == "heart" then
		b.heart = false
		b.fastBleed += def.bleed
		knockOut(b, 3)
	elseif k == "artery" then
		b.fastBleed += def.bleed
		if def.ext then
			table.insert(b.arteries, { part = part, at = at })
		end
	elseif k == "lung" or k == "airway" or k == "organ" then
		b.fastBleed += def.bleed
	elseif k == "gut" or k == "jaw" then
		b.bleed = math.min(b.bleed + def.bleed, 9)
		b.conscious -= 8
	end
end

-- a vertebra takes `dmg`; a fracture can reach the cord
local function hitVert(b: Body, def: Anatomy.Def, part: string, at: { number }, dmg: number, cordChance: number, res: HitResult)
	local v = b.spine[def.level or "L"]
	if not v or v.broken then
		return
	end
	v.hp -= dmg
	if v.hp <= 0 then
		v.hp = 0
		v.broken = true
		b.breaks += 1
		note(b, v.name .. " fractured")
		res.broke = res.broke or v.name
		res.brokePart = res.brokePart or part
		if math.random() < cordChance then
			for _, d in Anatomy.defs(part) do
				if d.kind == "cord" then
					injure(b, d, part, at, res)
				end
			end
		end
	end
end

local function breakBone(b: Body, bone: Bone, dmg: number, res: HitResult)
	if bone.broken or dmg <= 0 then
		return
	end
	bone.hp -= dmg
	if bone.hp <= 0 then
		bone.hp = 0
		bone.broken = true
		b.breaks += 1
		res.broke = res.broke or bone.name
		res.brokePart = res.brokePart or bone.part
	end
end

-- One hit of `amount` to `part`. `path` (from Anatomy.trace) says what it went through. `share` (default 1) is how
-- much of it reaches health and consciousness: a landing hits many parts at once but is one blow (Bones.landingShare).
-- Returns what happened.
function Bones.hit(b: Body, part: string, amount: number, kind: string?, path: { PathHit }?, share: number?): HitResult
	local res: HitResult = { broke = nil, brokePart = nil, died = false, fainted = false, damage = 0, new = {}, paralysed = nil }
	local bone = b.bones[part]
	if not bone or amount <= 0 or not b.alive then
		return res
	end
	local kindName = kind or "blunt"
	local k = KIND[kindName] or KIND.blunt
	local pierce = PIERCE[kindName] == true and path ~= nil
	local wasBroken = bone.broken
	local wasUp = b.conscious >= 35
	-- bone: a blow reaches the part's bone wherever it lands; a bullet only breaks the bones it meets
	if not pierce then
		-- hands and feet meet the ground first in every fall: they're built for it, and only a hard landing breaks them
		local distal = kindName == "impact" and (part:find("Foot") ~= nil or part:find("Hand") ~= nil)
		breakBone(b, bone, amount * k.bone * (if distal then 0.75 else 1), res)
	end
	-- what it went through
	if path then
		for _, h in path do
			if not b.alive then
				break
			end
			local def = h.def
			local hb = b.bones[h.part]
			if def.kind == "bone" then
				if pierce and hb then
					breakBone(b, hb, amount * (BONE_HIT[kindName] or 1), res)
				end
			elseif def.kind == "vert" then
				hitVert(b, def, h.part, h.at, amount * (if pierce then 2.0 else k.bone * 1.1), if pierce then 0.35 else 0.45, res)
			elseif pierce then
				injure(b, def, h.part, h.at, res)
			elseif def.kind == "organ" then
				-- a hard blow can burst the liver, spleen or a kidney
				if amount >= 30 and math.random() < 0.35 then
					injure(b, def, h.part, h.at, res)
				end
			elseif def.kind == "lung" then
				-- broken ribs, driven in
				if b.bones.UpperTorso.broken and amount >= 25 and math.random() < 0.4 then
					injure(b, def, h.part, h.at, res)
				end
			elseif def.kind == "jaw" then
				b.conscious -= amount * 2.6 -- a knock to the jaw rattles the brain: the knockout punch
			end
		end
	end
	-- the skull: a hard blow on a fractured skull hurts the brain
	if part == "Head" and not pierce then
		-- a blow on a cracked skull reaches the brain; the blow that cracks it, only past what the bone took
		local reach = if wasBroken then amount * k.bone elseif bone.broken then amount * k.bone - 50 else 0
		if reach > 0 and amount >= 28 then
			b.brain += reach
			if b.brain >= 60 then
				note(b, "Skull fractured into the brain")
				kill(b, "Fatal head injury")
			end
		end
	end
	-- a very hard blow to the torso (a fall, a crash) can break the back
	if not path and kindName == "impact" and amount >= 60 and (part == "LowerTorso" or part == "UpperTorso") then
		for _, d in Anatomy.defs(part) do
			if d.kind == "vert" then
				hitVert(b, d, part, { 0, 0, 0 }, amount * 0.7, 0.5, res)
			elseif d.kind == "organ" and math.random() < 0.15 then
				injure(b, d, part, { 0, 0, 0 }, res)
			end
		end
	end
	-- health: a broken rib cage or skull lets more through. A piercing hit's real harm is in what it hit.
	local vital = VITAL[bone.limb]
	if wasBroken and bone.limb ~= "arm" and bone.limb ~= "leg" then
		vital *= 1.3
	end
	local sh = math.clamp(share or 1, 0, 1)
	local dmg = amount * k.health * vital * (if pierce then 0.5 else 1) * sh
	res.damage = dmg
	b.health -= dmg
	-- bleeding: wounds add up, to a point
	b.bleed = math.min(b.bleed + amount * k.bleed * (if pierce then 0.03 else 0.045), 9)
	if res.broke and (bone.limb == "leg" or bone.limb == "arm") then
		b.bleed = math.min(b.bleed + 0.4, 9) -- an open fracture
	end
	-- consciousness: head knocks, and shock from a lot of damage at once
	b.shock += dmg
	if bone.limb == "head" then
		b.conscious -= amount * k.daze * 1.6 * math.max(sh, 0.5)
		if bone.broken and not wasBroken then
			knockOut(b, 14)
		elseif b.conscious < 35 then
			knockOut(b, 4 + amount * 0.1)
		end
	else
		b.conscious -= amount * k.daze * 0.12 * sh
	end
	if kindName == "blast" and amount >= 50 then
		knockOut(b, 3 + amount * 0.04) -- the blast wave: concussed
	end
	if b.shock > 70 then
		knockOut(b, 6 + math.min(b.shock - 70, 60) * 0.12)
	elseif b.conscious < 35 then
		knockOut(b, 4)
	end
	if b.health <= 0 then
		kill(b, if part == "Head" then "Head trauma" else "Trauma")
	end
	res.died = not b.alive
	res.fainted = wasUp and b.alive and b.conscious < 35
	return res
end

-- How much of a landing's part-hit reaches health: hitting the ground lands on many parts, frame after frame, but it
-- is one blow. The worst hit counts in full; what lands with it (within `window`) counts for far less.
--   local w = Bones.landingWindow()        one per body, kept by the caller
--   local share = Bones.landingShare(w, part, amount, now)   then Bones.hit(b, part, amount, "impact", nil, share)
export type Landing = { max: number, untilT: number }
function Bones.landingWindow(): Landing
	return { max = 0, untilT = -1 }
end
local CORE = { head = true, torso = true }
function Bones.landingShare(w: Landing, part: string, amount: number, now: number): number
	local def = nil
	for _, d in DEFS do
		if d[1] == part then
			def = d
			break
		end
	end
	local limb = if def then def[5] else "torso"
	local weight = amount * (VITAL[limb] or 0.5)
	if weight <= 0 then
		return 0
	end
	if now > w.untilT then
		w.max = 0
	end
	local rest = if CORE[limb] then 0.15 else 0.06
	local full = math.max(0, weight - w.max)
	local share = (full + (weight - full) * rest) / weight
	w.max = math.max(w.max, weight)
	w.untilT = now + 0.35
	return share
end

-- how well the lungs work: 1 = fine, 0 = not breathing
function Bones.breathing(b: Body): number
	if b.paralysis == "full" then
		return 0 -- the neck: the diaphragm stops
	end
	local s = 1
	if b.hurt.lungL then
		s -= 0.15
	end
	if b.hurt.lungR then
		s -= 0.15
	end
	if b.hurt.airway then
		s -= 0.5
	end
	return math.max(0, s)
end

-- Time passes: shock fades, blood runs out, oxygen runs short or comes back, the knocked-out come round.
-- Returns "died", "fainted", "woke" or nil.
function Bones.tick(b: Body, dt: number): string?
	if not b.alive then
		return nil
	end
	b.shock = math.max(0, b.shock - dt * 22)
	-- blood: arteries and organs bleed with the pressure; other wounds clot
	local pressure = if b.heart then math.clamp(b.blood / 100, 0.35, 1) else 0.12
	local loss = b.bleed + b.fastBleed * pressure
	if loss > 0 then
		b.blood -= loss * dt
		b.bleed = math.max(0, b.bleed - dt * 0.05) -- clotting
		if b.blood <= 0 then
			b.blood = 0
			kill(b, "Bled out")
			return "died"
		end
	end
	-- oxygen: the heart moves it, the lungs take it in, the blood carries it
	local delivery = if b.heart then Bones.breathing(b) * math.clamp((b.blood - 15) / 50, 0, 1) else 0
	if delivery >= 0.9 then
		b.oxygen = math.min(100, b.oxygen + 12 * dt)
	else
		b.oxygen -= (1 - delivery) * 7 * dt
	end
	if b.oxygen <= 0 then
		b.oxygen = 0
		kill(b, if not b.heart then "Heart stopped"
			elseif b.paralysis == "full" then "Stopped breathing"
			elseif b.blood < 40 then "Bled out"
			else "Suffocated")
		return "died"
	end
	local wasUp = b.conscious >= 35
	if b.outFor > 0 then
		b.outFor = math.max(0, b.outFor - dt)
	elseif b.blood >= 30 and b.oxygen >= 45 then
		b.conscious = math.min(100, b.conscious + dt * 9)
	end
	if b.blood < 30 or b.oxygen < 45 then
		b.conscious = math.min(b.conscious, 20)
	end
	local up = b.conscious >= 35
	if wasUp and not up then
		return "fainted"
	elseif up and not wasUp then
		return "woke"
	end
	return nil
end

function Bones.awake(b: Body): boolean
	return b.alive and b.conscious >= 35 and b.outFor <= 0
end

local function legOk(b: Body, side: string): boolean
	return not (b.bones[side .. "UpperLeg"].broken or b.bones[side .. "LowerLeg"].broken or b.bones[side .. "Foot"].broken)
end

function Bones.legOk(b: Body, side: string): boolean
	return legOk(b, side)
end

-- "walk": both legs fine; "limp": one leg broken; "crawl": can't stand (both legs, the pelvis, or a spinal cord
-- injury below the neck) but can drag itself by an arm; "none": out cold, dead, paralysed from the neck down, or no
-- limb left to move with
function Bones.mobility(b: Body): string
	if not Bones.awake(b) or b.paralysis == "full" then
		return "none"
	end
	local drag = Bones.armOk(b, "Left") or Bones.armOk(b, "Right")
	if b.paralysis == "legs" or b.bones.LowerTorso.broken then
		return if drag then "crawl" else "none"
	end
	local l, r = legOk(b, "Left"), legOk(b, "Right")
	if l and r then
		return "walk"
	elseif l or r then
		return "limp"
	end
	return if drag then "crawl" else "none"
end

-- the arm can still be used (not broken anywhere)
function Bones.armOk(b: Body, side: string): boolean
	return not (b.bones[side .. "UpperArm"].broken or b.bones[side .. "LowerArm"].broken or b.bones[side .. "Hand"].broken)
end

function Bones.brokenList(b: Body): { string }
	local out = {}
	for _, p in b.order do
		if b.bones[p].broken then
			table.insert(out, b.bones[p].name)
		end
	end
	for _, lv in { "C", "T", "L" } do
		if b.spine[lv].broken then
			table.insert(out, b.spine[lv].name)
		end
	end
	return out
end

-- what's wrong with it, in the order it happened
function Bones.injuries(b: Body): { string }
	return table.clone(b.inj)
end

-- Medkit: sets bones, closes wounds and arteries, restarts the heart, tops up blood and health. Revives the dead if
-- `revive` (it's a game).
function Bones.heal(b: Body, revive: boolean?): boolean
	if not b.alive and not revive then
		return false
	end
	for _, p in b.order do
		local bone = b.bones[p]
		bone.hp = bone.max
		bone.broken = false
	end
	b.spine = spine()
	table.clear(b.hurt)
	table.clear(b.inj)
	table.clear(b.arteries)
	b.paralysis = "none"
	b.heart = true
	b.oxygen = 100
	b.brain = 0
	b.cause = nil
	b.health = 100
	b.blood = 100
	b.bleed = 0
	b.fastBleed = 0
	b.shock = 0
	b.alive = true
	b.conscious = math.max(b.conscious, if revive then 40 else 60)
	b.outFor = if revive then 2 else 0
	return true
end

return Bones
