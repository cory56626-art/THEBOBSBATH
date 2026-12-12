-- Where you hit matters: paths through the hidden anatomy, and what each injury does over time.
local Anatomy = require("../src/ReplicatedStorage/Anatomy")
local Bones = require("../src/ReplicatedStorage/Bones")

local fails = 0
local function check(c: any, msg: string)
	if not c then
		fails += 1
		print("FAIL: " .. msg)
	end
end

local REF = Anatomy.REF
local INSET = {
	Head = { 0.06, 0, -0.03 }, UpperTorso = { 0.16, 0, 0 }, LowerTorso = { 0.18, 0, 0 }, UpperArm = { 0.2, 0, 0.2 },
	LowerArm = { 0.25, 0, 0.25 }, Hand = { 0.31, 0, 0.26 }, UpperLeg = { 0.1, 0, 0.09 }, LowerLeg = { 0.2, 0, 0.14 },
	Foot = { 0.13, 0, 0 },
}

-- a straight shot into one part, in that part's own space
local function shoot(part: string, o: { number }, d: { number }, power: number?, thick: number?, rng: (() -> number)?)
	local kind = Anatomy.kindOf(part)
	-- a wide path is a blow: bones don't stop it
	local cost = if (thick or 0) > 0.2 then 0 else 1
	return Anatomy.trace({ { name = part, size = REF[kind], inset = INSET[kind], o = o, d = d } }, power or 3, thick or 0, rng, cost)
end

local function has(path, id: string): boolean
	for _, h in path.hits do
		if h.def.id == id then
			return true
		end
	end
	return false
end

local function ids(path): string
	local t = {}
	for _, h in path.hits do
		table.insert(t, h.def.id)
	end
	return table.concat(t, ",")
end

local function run(b, seconds: number): string?
	local ev
	for _ = 1, math.floor(seconds * 10) do
		local e = Bones.tick(b, 0.1)
		if e == "died" then
			return "died"
		end
		ev = e or ev
	end
	return ev
end

local never = function()
	return 0
end -- bones with gaps: always hit
local always = function()
	return 1
end -- always through the gap

-- 1. pistol to the forehead: through the skull into the brain, dead at once
local p = shoot("Head", { 0, 0.15, -5 }, { 0, 0, 1 }, 3, 0, never)
check(has(p, "skull") and has(p, "brain"), "forehead: skull and brain: " .. ids(p))
local b = Bones.new()
local r = Bones.hit(b, "Head", 30, "bullet", p.hits)
check(r.died and b.cause == "Shot through the brain", "headshot kills at once: " .. tostring(b.cause))

-- 2. lower back, dead centre: the lumbar cord. Legs paralysed: it drags itself, it doesn't walk
p = shoot("LowerTorso", { 0, 0, 5 }, { 0, 0, -1 }, 3, 0, always)
check(has(p, "cordL") and has(p, "vertL"), "lower back: spine and cord: " .. ids(p))
b = Bones.new()
r = Bones.hit(b, "LowerTorso", 30, "bullet", p.hits)
check(r.paralysed == "legs" and b.paralysis == "legs", "lower spine shot paralyses the legs")
run(b, 20)
check(b.alive, "a spine shot alone doesn't kill quickly")
check(Bones.mobility(b) == "crawl", "paralysed legs: drags itself (" .. Bones.mobility(b) .. ")")

-- 3. back of the neck: the cervical cord. Nothing moves, breathing stops
p = shoot("Head", { 0, -0.45, 5 }, { 0, 0, -1 }, 3, 0, never)
check(has(p, "cordC"), "back of the neck: cervical cord: " .. ids(p))
b = Bones.new()
r = Bones.hit(b, "Head", 30, "bullet", p.hits)
check(b.paralysis == "full" and Bones.mobility(b) == "none", "neck shot: paralysed from the neck down")
check(run(b, 25) == "died" and b.cause == "Stopped breathing", "neck shot: stops breathing: " .. tostring(b.cause))

-- 4. the heart: out within seconds, dead soon after
p = shoot("UpperTorso", { -0.12, 0.12, -5 }, { 0, 0, 1 }, 3, 0, always)
check(has(p, "heart"), "chest left of centre: heart: " .. ids(p))
b = Bones.new()
Bones.hit(b, "UpperTorso", 30, "bullet", p.hits)
check(not b.heart, "heart stopped")
run(b, 10)
check(not Bones.awake(b), "heart shot: out cold within 10 s")
check(run(b, 15) == "died" or not b.alive, "heart shot: dead within 25 s: " .. tostring(b.cause))

-- 5. outer thigh: misses the femur and the artery: a flesh wound, still walking
p = shoot("RightUpperLeg", { 0.32, 0, -5 }, { 0, 0, 1 }, 3, 0, never)
check(p.entry ~= nil and #p.hits == 0, "outer thigh: flesh only: " .. ids(p))
b = Bones.new()
Bones.hit(b, "RightUpperLeg", 30, "bullet", p.hits)
check(Bones.mobility(b) == "walk", "flesh wound: still walks")

-- 6. inner thigh: the femoral artery. Spurts, and bleeds out in under a minute
p = shoot("RightUpperLeg", { -0.17, 0.3, -5 }, { 0, 0, 1 }, 3, 0, never)
check(has(p, "femoralR") and not has(p, "femurR"), "inner thigh: femoral artery, not the bone: " .. ids(p))
b = Bones.new()
Bones.hit(b, "RightUpperLeg", 30, "bullet", p.hits)
check(#b.arteries == 1 and b.arteries[1].part == "RightUpperLeg", "the artery spurts from the wound")
check(run(b, 60) == "died" or not b.alive, "femoral artery: dead within a minute: " .. tostring(b.cause))
-- the left leg is a mirror image: its inside is +X
p = shoot("LeftUpperLeg", { 0.17, 0.3, -5 }, { 0, 0, 1 }, 3, 0, never)
check(has(p, "femoralL"), "left inner thigh: left femoral artery: " .. ids(p))

-- 7. through the middle of the thigh: the femur breaks
p = shoot("LeftUpperLeg", { 0, 0, -5 }, { 0, 0, 1 }, 3, 0, never)
b = Bones.new()
r = Bones.hit(b, "LeftUpperLeg", 30, "bullet", p.hits)
check(has(p, "femurL"), "mid thigh: femur: " .. ids(p))
Bones.hit(b, "LeftUpperLeg", 30, "bullet", p.hits)
check(b.bones.LeftUpperLeg.broken, "two rounds through the femur break it")

-- 8. a shot that only passes the box, not the visible arm, misses
p = shoot("RightUpperArm", { 0.4, 0, -5 }, { 0, 0, 1 }, 3, 0, never)
check(p.entry == nil, "outside the visible arm: a miss")

-- 9. a shotgun pellet goes in but not through the chest
p = shoot("UpperTorso", { -0.12, 0.12, -5 }, { 0, 0, 1 }, 1.1, 0, never)
check(has(p, "heart") and p.stopped, "a pellet reaches the heart and stays in: " .. ids(p))

-- 10. a punch on the jaw knocks out
p = shoot("Head", { 0, -0.4, -5 }, { 0, 0, 1 }, 0.5, 0.3, never)
check(has(p, "jaw"), "jaw punch path: " .. ids(p))
b = Bones.new()
r = Bones.hit(b, "Head", 20, "blunt", p.hits)
check(r.fainted and b.alive, "a jab to the jaw: out cold")
b = Bones.new()
r = Bones.hit(b, "Head", 20, "blunt", shoot("Head", { 0, 0.3, -5 }, { 0, 0, 1 }, 0.5, 0.3, never).hits)
check(not r.fainted, "the same jab to the forehead: still up")

-- 11. bat blows to the lower back crack the lumbar spine
p = shoot("LowerTorso", { 0, 0, 5 }, { 0, 0, -1 }, 0.55, 0.3, never)
b = Bones.new()
for _ = 1, 3 do
	Bones.hit(b, "LowerTorso", 34, "blunt", p.hits)
end
check(b.spine.L.broken, "three bat blows to the lower back fracture the lumbar spine")

-- 12. shot in the mouth: the jaw, and on into the neck
p = shoot("Head", { 0, -0.45, -5 }, { 0, 0, 1 }, 3, 0, never)
check(p.hits[1] and p.hits[1].def.id == "jaw", "mouth: the jaw first: " .. ids(p))

-- 13. liver: heavy internal bleeding, no spurt
p = shoot("UpperTorso", { 0.4, -0.4, -5 }, { 0, 0, 1 }, 3, 0, always)
b = Bones.new()
Bones.hit(b, "UpperTorso", 30, "bullet", p.hits)
check(has(p, "liver") and b.fastBleed >= 1.5 and #b.arteries == 0, "liver: internal bleeding: " .. ids(p))

-- 14. both lungs: can't breathe well, passes out
b = Bones.new()
Bones.hit(b, "UpperTorso", 30, "bullet", shoot("UpperTorso", { -0.9, 0.3, 0 }, { 1, 0, 0 }, 3, 0, always).hits)
check(b.hurt.lungL and b.hurt.lungR, "side to side through the chest: both lungs")
check(Bones.breathing(b) < 0.8, "breathing is down: " .. Bones.breathing(b))

-- 15. the medkit fixes all of it
check(Bones.heal(b, true) and b.paralysis == "none" and b.heart and #b.inj == 0 and Bones.breathing(b) == 1, "heal clears injuries")

-- 16. a shot through the arm goes on into the chest
local arm = { name = "RightUpperArm", size = REF.UpperArm, inset = INSET.UpperArm, o = { 0, 0.2, 5 }, d = { -1, 0, 0 } }
local chest = { name = "UpperTorso", size = REF.UpperTorso, inset = INSET.UpperTorso, o = { 6.5, 0.25, 0 }, d = { -1, 0, 0 } }
arm.o = { 6.5 - 1.5, 0.2, 0 } -- the arm's centre is 1.5 studs right of the chest's
p = Anatomy.trace({ chest, arm }, 3, 0, always)
check(p.entry and p.entry.part == "RightUpperArm" and has(p, "lungR"), "through the arm into the right lung: " .. ids(p))

print(if fails == 0 then "ALL PASSED" else fails .. " FAILED")
