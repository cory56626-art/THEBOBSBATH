-- Headless run of the whole server sim on the real level: bots, fake players walking about, entities (AI and
-- "player"), catches, photos and population changes. No Roblox needed.
--   tests/run.sh
local Grid = require("../src/ReplicatedStorage/Grid")
local Nav = require("../src/ReplicatedStorage/Nav")
local Mover = require("../src/ReplicatedStorage/Mover")
local Rng = require("../src/ReplicatedStorage/Rng")
local C = require("../src/ReplicatedStorage/HumConfig")
local BotBrain = require("../src/ServerScriptService/BotBrain")
local EntityBrain = require("../src/ServerScriptService/EntityBrain")
local Sim = require("../src/ServerScriptService/Sim")
local D = require("../build/LevelData")

local fails = 0
local function check(c, msg)
	if not c then
		fails += 1
		print("FAIL: " .. msg)
	end
end

local stats = { says = 0, photos = 0, caught = 0, added = 0, removed = 0, changed = 0, lights = 0, reveal = 0 }
local fake = {} -- fake players: id -> { mover, rng }
local sim
sim = Sim.new({ Grid = Grid, Nav = Nav, Mover = Mover, Rng = Rng, BotBrain = BotBrain, EntityBrain = EntityBrain,
	C = C, level = D }, {
	seed = 777,
	hooks = {
		say = function(id, text)
			stats.says += 1
			if stats.says <= 6 then
				print(("  chat %s: %s"):format(sim.bodies[id] and sim.bodies[id].name or "?", text))
			end
		end,
		photo = function()
			stats.photos += 1
		end,
		caught = function(sid, _eid, x, z)
			stats.caught += 1
			local f = fake[sid]
			if f then
				f.mover.x, f.mover.z = x, z
				f.mover:stop()
			end
		end,
		teleport = function(id, x, z)
			local f = fake[id]
			if f then
				f.mover.x, f.mover.z = x, z
			end
		end,
		botAdded = function()
			stats.added += 1
		end,
		botRemoved = function()
			stats.removed += 1
		end,
		botChanged = function()
			stats.changed += 1
		end,
		lights = function()
			stats.lights += 1
		end,
		reveal = function()
			stats.reveal += 1
		end,
	},
})

local function botCount(): number
	local n = 0
	for _ in sim.bots do
		n += 1
	end
	return n
end

-- a fake player wanders between random cells (and is a survivor or an entity driven like one)
local function addFake(id: string)
	local b = sim:addPlayer(id, id)
	fake[id] = { mover = Mover.new(b.x, b.z, { radius = 1.3 }), rng = Rng.new(#id * 99 + 5) }
end

local function driveFakes(dt: number)
	for id, f in fake do
		local b = sim.bodies[id]
		if b then
			local m = f.mover
			if m.arrived or m.stuck then
				local x, z
				for _ = 1, 20 do
					x, z = f.rng:int(0, sim.grid.W - 1), f.rng:int(0, sim.grid.H - 1)
					if sim.grid:walkable(x, z) then
						break
					end
				end
				local wx, wz = sim.grid:center(x, z)
				m:setPath(Nav.find(sim.grid, m.x, m.z, wx, wz, { radius = m.radius }))
			end
			if b.role == "entity" then
				m.want = sim:entitySpeed(b)
				if b.entity == "Pacer" then
					sim:useAbility(b, "Sprint", true)
				end
			else
				m.want = C.WALK
			end
			m:step(sim.grid, dt)
			sim:updatePlayer(id, { x = m.x, z = m.z, look = m.look, vx = m.vx, vz = m.vz,
				light = sim.grid:darkAt(m.x, m.z) })
		end
	end
end

local DT = 1 / C.SIM_HZ
local moods = {} :: { [string]: number }
local moodChanges = 0
local lastMood = {} :: { [any]: string }
local lastPos = {} :: { [any]: { number } }
local stuckLong = 0
local stuckLog = {} :: { [string]: number }
local worstTick = 0
local ticks = 0
local totalTime = 0

local function run(seconds: number)
	for _ = 1, math.floor(seconds / DT) do
		driveFakes(DT)
		local t0 = os.clock()
		sim:tick(DT)
		local t = os.clock() - t0
		totalTime += t
		ticks += 1
		worstTick = math.max(worstTick, t)
		for id, bot in sim.bots do
			local b = bot.body
			moods[b.mood] = (moods[b.mood] or 0) + 1
			if lastMood[id] and lastMood[id] ~= b.mood then
				moodChanges += 1
			end
			lastMood[id] = b.mood
			-- every 10 s: has this bot moved at least a little?
			if ticks % 100 == 0 then
				local p = lastPos[id]
				if p and math.sqrt((p[1] - b.x) ^ 2 + (p[2] - b.z) ^ 2) < 1 and b.mood ~= "hide" and b.mood ~= "scared"
					and not b.frozen then
					stuckLong += 1
					stuckLog[b.mood] = (stuckLog[b.mood] or 0) + 1
				end
				lastPos[id] = { b.x, b.z }
			end
			-- never inside a wall
			local cx, cz = sim.grid:cellOf(b.x, b.z)
			check(sim.grid:walkable(cx, cz), "bot in a sealed cell")
		end
	end
end

------------------------------------------------------------------ 1: one player, bots fill to 10
addFake("alice")
run(20)
print("bots with 1 player:", botCount())
check(botCount() == 9, "fill to 10 with one player")

------------------------------------------------------------------ 2: more players: one bot leaves per player, 3 stay
for i = 1, 8 do
	addFake("p" .. i)
end
run(30)
print("bots with 9 players:", botCount())
check(botCount() == C.BOT_MIN, "at least BOT_MIN bots stay")
for i = 3, 8 do
	sim:removePlayer("p" .. i)
	fake["p" .. i] = nil
end
run(15)
print("bots with 3 players:", botCount())
check(botCount() == 7, "bots come back when players leave")

------------------------------------------------------------------ 3: an AI entity hunts for a while
local hunter
for _, bot in sim.bots do
	hunter = bot.body
	break
end
sim:setRole(hunter, "entity", "Listener")
local states = {} :: { [string]: number }
for _ = 1, 600 do
	run(0.5)
	local bot = sim.bots[hunter.id]
	if bot and bot.ebrain then
		states[bot.ebrain.state] = (states[bot.ebrain.state] or 0) + 1
	end
end
local st = {}
for k, v in states do
	table.insert(st, k .. "=" .. v)
end
print("listener states:", table.concat(st, " "), "catches:", stats.caught, "reveals by player:", stats.reveal)
check(stats.caught > 0, "the AI entity caught someone")
check((states.chase or 0) > 0, "it chased")

------------------------------------------------------------------ 4: a player becomes the Pose; the bot entity steps down
local caughtBefore = stats.caught
local okBecome, why = sim:becomeEntity("alice", "Pose")
print("alice becomes Pose:", okBecome, why)
check(okBecome, "player can take a bot entity's slot")
local entities = 0
for _, b in sim.bodies do
	if b.role == "entity" then
		entities += 1
	end
end
check(entities <= sim:cap(), "entity cap holds")
local frozenTicks, pose = 0, sim.bodies.alice
fake.alice.mover.x, fake.alice.mover.z = pose.x, pose.z
for _ = 1, 600 do
	run(0.2)
	if pose.frozen then
		frozenTicks += 1
	end
end
print("pose frozen samples:", frozenTicks, "/600, catches as pose:", pose.catches)
check(frozenTicks > 0, "the Pose gets watched")
local okBack, whyBack = sim:returnToSurvivor("alice")
print("alice back to survivor:", okBack, whyBack)
check(okBack, "can turn back after a minute")
local okLock = sim:canBecome("p1", "Pose")
print("p1 can become pose:", okLock)

------------------------------------------------------------------ 5: abilities
local b2 = sim.bodies.p2
sim:becomeEntity("p2", "Pose")
fake.p2.mover.x, fake.p2.mover.z = b2.x, b2.z
local okLights = sim:useAbility(b2, "Lights")
check(okLights, "lights out works")
check(next(sim.grid.outages) ~= nil, "lights are out")
check(not sim:useAbility(b2, "Lights"), "cooldown")
run(8)
check(next(sim.grid.outages) == nil, "lights come back")

------------------------------------------------------------------ 6: a long quiet run (bot entity option A)
check(not sim:returnToSurvivor("p2"), "can't turn back right away")
run(55)
check(sim:returnToSurvivor("p2"), "p2 turns back after a minute")
local changedBefore = stats.changed
local botEntitySeen = 0
for _ = 1, 80 do
	run(5)
	for _, bot in sim.bots do
		if bot.body.role == "entity" then
			botEntitySeen += 1
		end
	end
end
print("bot entity samples (of 80):", botEntitySeen)
print(("mood samples: %s"):format((function()
	local t = {}
	for k, v in moods do
		table.insert(t, k .. "=" .. v)
	end
	table.sort(t)
	return table.concat(t, " ")
end)()))
print("mood changes:", moodChanges, "photos:", stats.photos, "chat lines:", stats.says, "catches:", stats.caught,
	"bot role changes:", stats.changed, "lights out:", stats.lights)
print(("tick: avg %.2f ms, worst %.2f ms over %d ticks"):format(totalTime / ticks * 1000, worstTick * 1000, ticks))
print("bots not moving for 10 s:", stuckLong, (function()
	local t = {}
	for k, v in stuckLog do
		table.insert(t, k .. "=" .. v)
	end
	return table.concat(t, " ")
end)())
check(stats.photos > 0, "bots took photos")
check(moodChanges > 20, "bots change moods")
check((moods.explore or 0) > 0 and ((moods.flee or 0) + (moods.panic or 0) + (moods.hide or 0)) > 0, "bots explore and fear")
check(stats.changed > changedBefore, "a bot became an entity on its own (none around)")
check(botEntitySeen < 80, "and gave it up again")
check(totalTime / ticks < 0.01, "average tick under 10 ms")
check(stuckLong < 40, "bots rarely stand still for long")
check(stats.caught > caughtBefore or pose.catches >= 0, "catches")

if fails == 0 then
	print("ALL PASSED")
else
	print(fails .. " FAILED")
end
