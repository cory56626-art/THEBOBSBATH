-- The body model: bones, health, bleeding, knock-outs, mobility, healing.
local Bones = require("../src/ReplicatedStorage/Bones")

local fails = 0
local function check(c: any, msg: string)
	if not c then
		fails += 1
		print("FAIL: " .. msg)
	end
end

-- a light jab does nothing dramatic
local b = Bones.new()
local r = Bones.hit(b, "UpperTorso", 13, "blunt")
check(not r.broke and not r.died and not r.fainted, "a jab breaks nothing")
check(Bones.mobility(b) == "walk", "still walking after a jab")

-- bat to the shin: a couple of good hits break it; then it limps
b = Bones.new()
local broke
for i = 1, 3 do
	local h = Bones.hit(b, "LeftLowerLeg", 34, "blunt")
	broke = broke or h.broke
end
check(broke == "Left Tibia", "the bat breaks the tibia: " .. tostring(broke))
check(Bones.mobility(b) == "limp", "one broken leg limps: " .. Bones.mobility(b))
Bones.hit(b, "RightUpperLeg", 90, "blunt")
check(b.bones.RightUpperLeg.broken, "femur breaks")
check(Bones.mobility(b) == "crawl" or Bones.mobility(b) == "none", "two broken legs: crawl")
for _ = 1, 200 do Bones.tick(b, 0.1) end
check(b.alive, "two broken legs don't kill")
check(Bones.mobility(b) == "crawl", "after waking up: crawl, got " .. Bones.mobility(b))

-- a broken spine stops the legs
b = Bones.new()
Bones.hit(b, "LowerTorso", 125, "impact")
for _ = 1, 300 do Bones.tick(b, 0.1) end
check(b.bones.LowerTorso.broken, "spine breaks")
check(not b.alive or Bones.mobility(b) == "crawl", "broken spine: crawl")

-- a hard knock to the head knocks them out, then they come round
b = Bones.new()
r = Bones.hit(b, "Head", 45, "blunt")
check(r.fainted and not r.died, "head knock: out cold, not dead")
check(Bones.mobility(b) == "none", "out cold can't move")
local woke = false
for _ = 1, 400 do
	if Bones.tick(b, 0.1) == "woke" then woke = true end
end
check(woke and Bones.awake(b), "they wake up again")

-- a skull fracture plus a second hit kills
b = Bones.new()
Bones.hit(b, "Head", 75, "blunt")
check(b.bones.Head.broken, "skull fractures")
r = Bones.hit(b, "Head", 40, "blunt")
check(r.died and not b.alive, "second head hit kills")

-- bullets bleed out
b = Bones.new()
for _ = 1, 3 do Bones.hit(b, "UpperTorso", 30, "bullet") end
check(b.alive, "three body shots: still alive")
check(b.bleed > 3, "bleeding: " .. b.bleed)
local died = false
for _ = 1, 600 do
	if Bones.tick(b, 0.1) == "died" then died = true break end
end
check(died, "bleeds out in under a minute")

-- two rounds to the head with no traced path (anatomy.test has the real headshots): badly hurt
b = Bones.new()
Bones.hit(b, "Head", 30, "bullet")
r = Bones.hit(b, "Head", 30, "bullet")
check(r.died or b.health < 70, "two untraced head rounds hurt: " .. b.health)

-- a grenade-like blast on the torso: big damage, knocked out
b = Bones.new()
r = Bones.hit(b, "UpperTorso", 80, "blast")
check(r.fainted or r.died, "a blast knocks out")

-- the medkit fixes everything and revives
b = Bones.new()
Bones.hit(b, "LeftUpperLeg", 100, "blunt")
Bones.hit(b, "Head", 200, "blunt")
check(not b.alive, "dead")
check(not Bones.heal(b), "can't heal the dead without revive")
check(Bones.heal(b, true) and b.alive and not b.bones.LeftUpperLeg.broken, "revive sets the bones")
for _ = 1, 50 do Bones.tick(b, 0.1) end
check(Bones.mobility(b) == "walk", "revived: walks")

-- arms
b = Bones.new()
Bones.hit(b, "RightLowerArm", 50, "blunt")
check(not Bones.armOk(b, "Right") and Bones.armOk(b, "Left"), "right forearm broken")
check(#Bones.brokenList(b) == 1 and Bones.brokenList(b)[1] == "Right Forearm", "broken list")

-- a 40-stud fall onto the legs (impact ~ 100) breaks the leg but doesn't kill
b = Bones.new()
r = Bones.hit(b, "LeftFoot", 60, "impact")
Bones.hit(b, "LeftLowerLeg", 75, "impact")
check(b.alive and b.bones.LeftLowerLeg.broken, "a big fall breaks a leg")

-- a landing is one blow: the same fall that hits all 15 parts at once doesn't do 15 times the harm
b = Bones.new()
local w = Bones.landingWindow()
local now = 0
for _, part in Bones.PARTS do
	Bones.hit(b, part, 30, "impact", nil, Bones.landingShare(w, part, 30, now))
	now += 1 / 60
end
check(b.alive and b.health > 55, "a sledge-launch landing on every part: health " .. b.health)
check(not b.bones.LeftFoot.broken and not b.bones.RightFoot.broken, "a sledge-launch landing breaks no ankle")
-- the same landing, unshared, as it used to be: far worse
local b2 = Bones.new()
for _, part in Bones.PARTS do
	Bones.hit(b2, part, 30, "impact")
end
check(b2.health < b.health - 25, "unshared is far worse: " .. b2.health .. " vs " .. b.health)
-- a sledgehammer swing to the arm, its landing, then another swing: hurt, not dead
b = Bones.new()
w = Bones.landingWindow()
Bones.hit(b, "RightUpperArm", 62, "blunt")
for i, part in Bones.PARTS do
	Bones.hit(b, part, 30, "impact", nil, Bones.landingShare(w, part, 30, i / 60))
end
Bones.hit(b, "UpperTorso", 62, "blunt")
for i, part in Bones.PARTS do
	Bones.hit(b, part, 30, "impact", nil, Bones.landingShare(w, part, 30, 5 + i / 60))
end
check(b.alive, "two sledge hits and their landings: alive, health " .. b.health)
-- a fall off the tower (about 50 studs: impact ~95 on every part): broken, maybe paralysed, not dead on the spot
local survived = 0
for trial = 1, 20 do
	b = Bones.new()
	w = Bones.landingWindow()
	for i, part in Bones.PARTS do
		Bones.hit(b, part, 95, "impact", nil, Bones.landingShare(w, part, 95, i / 60))
	end
	if b.alive then
		survived += 1
	end
end
check(survived >= 15, "a 50-stud fall: most survive the landing itself: " .. survived .. "/20")
-- a 120-stud fall (~160) kills
b = Bones.new()
w = Bones.landingWindow()
for i, part in Bones.PARTS do
	Bones.hit(b, part, 160, "impact", nil, Bones.landingShare(w, part, 160, i / 60))
end
check(not b.alive, "a 120-stud fall kills")

print(if fails == 0 then "ALL PASSED" else fails .. " FAILED")
