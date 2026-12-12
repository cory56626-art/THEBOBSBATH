--!strict
-- The body model of a dummy: one bone per R15 part, plus health, blood and consciousness. Pure logic (no Roblox
-- instances), so tests/body.test.luau runs it outside Roblox. The server keeps one Body per dummy:
--   local body = Bones.new()
--   local ev = Bones.hit(body, "LeftUpperLeg", 70, "blunt")  -> { broke = "Left Femur"?, died = bool, fainted = bool }
--   Bones.tick(body, dt)                                     -> blood loss, waking up, dying of blood loss
--   Bones.mobility(body) -> "walk" | "limp" | "crawl" | "none";   Bones.armOk(body, "Left") -> bool
-- Hits to the head and torso hurt health most; limb hits mostly break bones. Bullets and blasts open wounds that
-- bleed. A hard knock to the head, or a lot of damage at once, knocks a dummy out for a while.

local Bones = {}

export type Bone = { part: string, name: string, hp: number, max: number, broken: boolean, side: string?, limb: string }
export type Body = {
	bones: { [string]: Bone },
	order: { string },
	health: number, -- 0 = dead
	blood: number, -- 100 = full; below 30 they pass out, 0 = dead
	bleed: number, -- blood lost per second
	conscious: number, -- 100 = awake; below 35 they're out cold
	shock: number, -- recent damage (decays); a big spike knocks them out
	alive: boolean,
	outFor: number, -- seconds they stay out at least
	breaks: number,
}
export type HitResult = { broke: string?, brokePart: string?, died: boolean, fainted: boolean, damage: number }

-- part, bone name, bone hp, side, limb ("head", "torso", "arm", "leg")
local DEFS = {
	{ "Head", "Skull", 70, nil, "head" },
	{ "UpperTorso", "Ribs", 95, nil, "torso" },
	{ "LowerTorso", "Spine", 120, nil, "torso" },
	{ "LeftUpperArm", "Left Humerus", 55, "Left", "arm" },
	{ "LeftLowerArm", "Left Forearm", 45, "Left", "arm" },
	{ "LeftHand", "Left Hand", 32, "Left", "arm" },
	{ "RightUpperArm", "Right Humerus", 55, "Right", "arm" },
	{ "RightLowerArm", "Right Forearm", 45, "Right", "arm" },
	{ "RightHand", "Right Hand", 32, "Right", "arm" },
	{ "LeftUpperLeg", "Left Femur", 85, "Left", "leg" },
	{ "LeftLowerLeg", "Left Tibia", 62, "Left", "leg" },
	{ "LeftFoot", "Left Ankle", 38, "Left", "leg" },
	{ "RightUpperLeg", "Right Femur", 85, "Right", "leg" },
	{ "RightLowerLeg", "Right Tibia", 62, "Right", "leg" },
	{ "RightFoot", "Right Ankle", 38, "Right", "leg" },
}
Bones.PARTS = {} :: { string }
for _, d in DEFS do
	table.insert(Bones.PARTS, d[1])
end

-- how much of a hit reaches health, by where it lands
local VITAL = { head = 1.6, torso = 1.0, arm = 0.3, leg = 0.38 }
-- by kind of hit: bone damage, health damage, bleeding opened, knock to consciousness
local KIND = {
	blunt = { bone = 1.0, health = 0.8, bleed = 0.0, daze = 1.0 },
	impact = { bone = 1.0, health = 0.75, bleed = 0.0, daze = 0.9 },
	bullet = { bone = 0.55, health = 0.9, bleed = 0.9, daze = 0.5 },
	blast = { bone = 0.9, health = 1.0, bleed = 0.35, daze = 1.2 },
	cut = { bone = 0.25, health = 0.7, bleed = 1.2, daze = 0.3 },
}
Bones.KINDS = KIND

function Bones.new(): Body
	local b: Body = {
		bones = {},
		order = {},
		health = 100,
		blood = 100,
		bleed = 0,
		conscious = 100,
		shock = 0,
		alive = true,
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

-- One hit of `amount` to `part`. Returns what happened.
function Bones.hit(b: Body, part: string, amount: number, kind: string?): HitResult
	local res: HitResult = { broke = nil, brokePart = nil, died = false, fainted = false, damage = 0 }
	local bone = b.bones[part]
	if not bone or amount <= 0 or not b.alive then
		return res
	end
	local k = KIND[kind or "blunt"] or KIND.blunt
	local wasBroken = bone.broken
	local wasUp = b.conscious >= 35
	-- bone
	if not bone.broken then
		bone.hp -= amount * k.bone
		if bone.hp <= 0 then
			bone.hp = 0
			bone.broken = true
			b.breaks += 1
			res.broke = bone.name
			res.brokePart = part
		end
	end
	-- health: a broken rib cage or skull lets more through
	local vital = VITAL[bone.limb]
	if wasBroken and bone.limb ~= "arm" and bone.limb ~= "leg" then
		vital *= 1.3
	end
	local dmg = amount * k.health * vital
	res.damage = dmg
	b.health -= dmg
	-- bleeding: wounds add up, to a point
	b.bleed = math.min(b.bleed + amount * k.bleed * 0.045, 9)
	if res.broke and (bone.limb == "leg" or bone.limb == "arm") then
		b.bleed = math.min(b.bleed + 0.4, 9) -- an open fracture
	end
	-- consciousness: head knocks, and shock from a lot of damage at once
	b.shock += dmg
	if bone.limb == "head" then
		b.conscious -= amount * k.daze * 1.6
		if res.broke then
			knockOut(b, 14)
		elseif b.conscious < 35 then
			knockOut(b, 4 + amount * 0.1)
		end
	else
		b.conscious -= amount * k.daze * 0.12
	end
	if b.shock > 70 then
		knockOut(b, 6 + math.min(b.shock - 70, 60) * 0.12)
	elseif b.conscious < 35 then
		knockOut(b, 4)
	end
	if b.health <= 0 then
		b.health = 0
		b.alive = false
		b.conscious = 0
		res.died = true
	end
	res.fainted = wasUp and b.alive and b.conscious < 35
	return res
end

-- Time passes: shock fades, blood runs out of open wounds, the knocked-out come round. Returns "died", "fainted",
-- "woke" or nil.
function Bones.tick(b: Body, dt: number): string?
	if not b.alive then
		return nil
	end
	b.shock = math.max(0, b.shock - dt * 22)
	if b.bleed > 0 then
		b.blood -= b.bleed * dt
		b.bleed = math.max(0, b.bleed - dt * 0.05) -- clotting
		if b.blood <= 0 then
			b.blood = 0
			b.alive = false
			b.health = 0
			b.conscious = 0
			return "died"
		end
	end
	local wasUp = b.conscious >= 35
	if b.outFor > 0 then
		b.outFor = math.max(0, b.outFor - dt)
	elseif b.blood >= 30 then
		b.conscious = math.min(100, b.conscious + dt * 9)
	end
	if b.blood < 30 then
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

-- "walk": both legs fine; "limp": one leg broken; "crawl": can't stand (both legs, or the spine), but can drag
-- itself; "none": out cold or dead
function Bones.mobility(b: Body): string
	if not Bones.awake(b) then
		return "none"
	end
	if b.bones.LowerTorso.broken then
		return "crawl"
	end
	local l, r = legOk(b, "Left"), legOk(b, "Right")
	if l and r then
		return "walk"
	elseif l or r then
		return "limp"
	end
	return "crawl"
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
	return out
end

-- Medkit: sets bones, stops bleeding, tops up blood and health. Revives the dead if `revive`.
function Bones.heal(b: Body, revive: boolean?): boolean
	if not b.alive and not revive then
		return false
	end
	for _, p in b.order do
		local bone = b.bones[p]
		bone.hp = bone.max
		bone.broken = false
	end
	b.health = 100
	b.blood = 100
	b.bleed = 0
	b.shock = 0
	b.alive = true
	b.conscious = math.max(b.conscious, if revive then 40 else 60)
	b.outFor = if revive then 2 else 0
	return true
end

return Bones
