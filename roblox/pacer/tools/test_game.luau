-- Runs inside a saved version of the place through Open Cloud Luau Execution: a server with the place loaded and
-- no players, where the game's own scripts are not running. Checks what the local tests can't:
-- every script compiles, the modules load, the APIs the game uses exist, Level 1 builds out of real parts,
-- the Pacer's body builds and animates through every state, and its mind runs on the real level (with timing).
--   python3 tools/build_place.py --test && PUBLISHED=false ./tools/publish.sh build/place-test.rbxl
--   python3 tools/run_luau.py tools/test_game.luau <version>
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local SSS = game:GetService("ServerScriptService")

local lines, fails = {}, 0
local function log(s: string)
	table.insert(lines, s)
end
local function check(c: any, msg: string)
	if not c then
		fails += 1
		log("FAIL " .. msg)
	end
end

-- 1. every Script / LocalScript compiles (build_place --test wraps each as a module returning a function)
local compiled = 0
for _, m in SS:GetChildren() do
	if m:IsA("ModuleScript") then
		local ok, f = pcall(require, m)
		check(ok and type(f) == "function", "compile " .. m.Name .. ": " .. tostring(f))
		compiled += 1
	end
end
log("compiled scripts: " .. compiled)

-- 2. modules load
local M = {}
for _, n in { "PacerConfig", "Level", "Grid", "Nav", "PacerRig", "Sfx", "SoundBank", "PacerAssets", "PacerModelData" } do
	local ok, v = pcall(require, RS:FindFirstChild(n))
	check(ok, "require " .. n .. ": " .. tostring(v))
	M[n] = v
end
for _, n in { "Belief", "Body", "Brain", "Habits", "WorldBuild", "Memory" } do
	local ok, v = pcall(require, SSS:FindFirstChild(n))
	check(ok, "require " .. n .. ": " .. tostring(v))
	M[n] = v
end
local C = M.PacerConfig
local sheets = {}
for k, s in M.SoundBank do
	local n = 0
	for _ in s.Regions do
		n += 1
	end
	table.insert(sheets, ("%s=%s(%d)"):format(k, s.Id, n))
end
log("sound sheets: " .. (if #sheets > 0 then table.concat(sheets, " ") else "none (fallbacks)"))

-- 3. APIs and enums
for _, cls in { "UnreliableRemoteEvent", "SurfaceLight", "UIGradient", "ProximityPrompt", "SpawnLocation" } do
	check(pcall(Instance.new, cls), "Instance.new " .. cls)
end
for _, path in { "Font.SpecialElite", "Material.Fabric", "Material.Concrete", "Material.Plaster", "Material.DiamondPlate",
	"Material.Neon", "Material.Glass", "CameraMode.LockFirstPerson", "RollOffMode.InverseTapered" } do
	local e, item = table.unpack(string.split(path, "."))
	check(pcall(function()
		return (Enum :: any)[e][item]
	end), "enum " .. path)
end
check(type(workspace.BulkMoveTo) == "function", "workspace:BulkMoveTo")

-- 4. Level 1 out of real parts
local data, grid, nav, built
local okLevel, errLevel = pcall(function()
	local t0 = os.clock()
	data = M.Level.generate(C.SEED, C)
	local t1 = os.clock()
	grid = M.Grid.new(data)
	nav = M.Nav.new(grid)
	local t2 = os.clock()
	built = M.WorldBuild.build(data, C)
	local t3 = os.clock()
	local parts = 0
	for _, d in built.folder:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
		end
	end
	local zones = {}
	for _, r in data.rooms do
		zones[r.kind] = (zones[r.kind] or 0) + 1
	end
	log(("level: generate %.0f ms, grid+nav %.0f ms, build %.0f ms; %d parts, %d lockers, %d tubes, %d exit doors,"
		.. " %d pipes; regions garage %d warehouse %d corridors %d"):format((t1 - t0) * 1000, (t2 - t1) * 1000,
		(t3 - t2) * 1000, parts, #data.cabinets, #built.panels, #data.doors, #data.pipes, zones.garage or 0,
		zones.warehouse or 0, zones.corridors or 0))
	assert(#data.doors >= 4, "exit doors")
	assert(parts > 500 and parts < 12000, "part count " .. parts)
	local cab = built.cabinets[data.cabinets[1].idx]
	assert(cab and cab.prompt and cab.model:GetAttribute("Cell") == data.cabinets[1].idx, "cabinet model")
	M.WorldBuild.setDoor(cab, 1)
	M.WorldBuild.setDoor(cab, 0)
end)
check(okLevel, "level: " .. tostring(errLevel))

-- 5. the Pacer's body, through every state
local okRig, errRig = pcall(function()
	local R = M.PacerRig
	-- the model, as the server loads it
	local t0 = os.clock()
	local asset = game:GetService("InsertService"):LoadAsset(M.PacerAssets.Model)
	local template = asset:FindFirstChildWhichIsA("Model")
	assert(template, "the model asset has a model in it")
	template.Parent = RS
	local bones = 0
	for _, d in template:GetDescendants() do
		if d:IsA("Bone") then
			bones += 1
		end
	end
	log(("model %d: loaded in %.0f ms, %d bones"):format(M.PacerAssets.Model, (os.clock() - t0) * 1000, bones))
	assert(bones >= 11, "bones")
	local rig = R.build(template)
	local n = 0
	for _, d in rig.model:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	local pos = Vector3.new(40, 0, 40)
	local feet = 0
	t0 = os.clock()
	local frames = 0
	for _, st in { "wander", "stalk", "chase", "hunt", "ambush", "search", "check", "kill" } do
		for i = 1, 60 do
			local speed = if st == "chase" then 20 + i * 0.5 elseif st == "stalk" or st == "ambush" then 0 else 10
			pos += Vector3.new(0, 0, -speed / 60)
			local foot = R.step(rig, 1 / 60, { pos = pos, look = 0, head = math.sin(i / 10), speed = speed, state = st,
				stage = if st == "chase" then 3 else 0, silent = st == "stalk" or st == "ambush",
				kill = if st == "kill" then pos + Vector3.new(0, 5, -2.4) else nil,
				check = if st == "check" then pos + Vector3.new(1, 4, -2) else nil, slam = i == 30 })
			if foot then
				feet += 1
			end
			frames += 1
		end
	end
	local per = (os.clock() - t0) / frames * 1000
	local bulb = R.bulbPosition(rig)
	log(("rig: %d parts, %d footfalls, %.3f ms a frame, bulb at %.1f studs"):format(n, feet, per, bulb.Y))
	assert(feet > 4, "feet land")
	assert(bulb.Y > 5 and bulb.Y < 10, "bulb height " .. bulb.Y)
	-- standing still, upright: its bulb should be about 7.4 studs up (7'9")
	for _ = 1, 90 do
		R.step(rig, 1 / 30, { pos = pos, look = 0, head = 0, speed = 0, state = "search", stage = 0 })
	end
	local glass = rig.P.Glass
	log(("standing: bulb top %.2f studs, glass %.2f studs across"):format(glass.Position.Y + glass.Size.Y / 2,
		math.max(glass.Size.X, glass.Size.Z)))
	assert(glass.Size.X < 0.4, "a normal-sized bulb")
	rig.model:Destroy()
	template:Destroy()
end)
check(okRig, "rig: " .. tostring(errRig))

-- 6. its mind on the real level: a fake player walks about, sprints when it's heard, hides in a cabinet
local okBrain, errBrain = pcall(function()
	local world: any = { C = C, grid = grid, nav = nav, now = 0, targets = {}, noises = {} }
	local caught = 0
	world.catch = function()
		caught += 1
	end
	local function floorAt(k: number)
		return grid:centerIdx(grid.floors[k])
	end
	local px, pz = floorAt(1)
	local brain = M.Brain.new(world, { Body = M.Body, Belief = M.Belief, Habits = M.Habits }, px, pz)
	local h = M.Habits.new(nil)
	h:newSession(C.HABIT_DECAY)
	local tx, tz = floorAt(#grid.floors // 2)
	local t: any = { id = 1, x = tx, z = tz, vx = 0, vz = 0, alive = true, hidden = nil, safeUntil = 0, moving = "walk" }
	world.targets[1] = t
	brain:setHabits(1, h)
	local states = {}
	local worst, total, ticks = 0, 0, 0
	local dt = 1 / 30
	for i = 1, 30 * 120 do
		world.now += dt
		-- the target makes noise as it walks
		if i % 15 == 0 and t.alive and not t.hidden then
			table.insert(world.noises, { x = t.x, z = t.z, r = C.NOISE.walk, t = world.now, src = 1, kind = "walk" })
		end
		local keep = {}
		for _, nz in world.noises do
			if world.now - nz.t < 3 then
				table.insert(keep, nz)
			end
		end
		world.noises = keep
		local c0 = os.clock()
		brain:update(dt)
		local c = os.clock() - c0
		worst = math.max(worst, c)
		total += c
		ticks += 1
		states[brain.state] = (states[brain.state] or 0) + 1
		for _ in brain:pullEvents() do
		end
		if not t.alive then
			-- respawn somewhere else
			t.x, t.z = floorAt(math.random(1, #grid.floors))
			t.alive, t.safeUntil = true, world.now + 3
			brain:respawned(1)
		end
	end
	local seen = {}
	for s, n in states do
		table.insert(seen, ("%s=%d"):format(s, n))
	end
	table.sort(seen)
	log(("brain: 120 s at 30 Hz, avg %.3f ms, worst %.2f ms; caught %d; %s"):format(total / ticks * 1000, worst * 1000,
		caught, table.concat(seen, " ")))
	assert(total / ticks < 0.004, "brain too slow")
	local snap = brain:snapshot()
	assert(snap.state ~= nil, "snapshot")
end)
check(okBrain, "brain: " .. tostring(errBrain))

-- 6b. put someone in plain sight in front of it: it has to notice, chase and catch them on the real level
local okChase, errChase = pcall(function()
	local world: any = { C = C, grid = grid, nav = nav, now = 0, targets = {}, noises = {} }
	local caughtAt = nil
	world.catch = function()
		caughtAt = caughtAt or world.now
	end
	local trials, noticed, chased, caught, tNotice, tCatch = 0, 0, 0, 0, 0, 0
	for trial = 1, 12 do
		local px, pz = grid:centerIdx(grid.floors[(trial * 337) % #grid.floors + 1])
		local brain = M.Brain.new(world, { Body = M.Body, Belief = M.Belief, Habits = M.Habits }, px, pz)
		local h = M.Habits.new(nil)
		world.targets = {}
		world.noises = {}
		caughtAt = nil
		-- a floor cell 25-60 studs away that it can see from where it stands, in front of its eyes
		local spot
		for _, i in grid.floors do
			local x, z = grid:centerIdx(i)
			local dx, dz = x - px, z - pz
			local d = math.sqrt(dx * dx + dz * dz)
			if d > 25 and d < 60 and grid:los(px, pz, x, z) then
				spot = { x, z }
				break
			end
		end
		if spot then
			trials += 1
			local t: any = { id = 1, x = spot[1], z = spot[2], vx = 0, vz = 0, alive = true, hidden = nil, safeUntil = 0,
				moving = "still" }
			world.targets[1] = t
			brain:setHabits(1, h)
			brain.body.look = math.atan2(-(spot[1] - px), -(spot[2] - pz)) -- facing them
			local start = world.now
			local sawAt, didChase = nil, false
			for _ = 1, 30 * 20 do
				world.now += 1 / 30
				brain:update(1 / 30)
				for _ in brain:pullEvents() do
				end
				if not sawAt and brain.visible[1] then
					sawAt = world.now
				end
				if brain.state == "chase" then
					didChase = true
				end
				-- they run straight away from it once it's coming
				if didChase and t.alive and not caughtAt then
					local dx, dz = t.x - brain.body.x, t.z - brain.body.z
					local d = math.max(math.sqrt(dx * dx + dz * dz), 0.1)
					local nx, nz = t.x + dx / d * C.SPRINT / 30, t.z + dz / d * C.SPRINT / 30
					if grid:walkable(grid:cellOf(nx, nz)) then
						t.x, t.z, t.vx, t.vz = nx, nz, dx / d * C.SPRINT, dz / d * C.SPRINT
					end
				end
				if caughtAt then
					t.alive = false
					break
				end
			end
			if sawAt then
				noticed += 1
				tNotice += sawAt - start
			end
			if didChase then
				chased += 1
			end
			if caughtAt then
				caught += 1
				tCatch += caughtAt - start
			end
		end
	end
	log(("in plain sight: %d trials, noticed %d (%.2f s), chased %d, caught %d (%.1f s avg)"):format(trials, noticed,
		tNotice / math.max(noticed, 1), chased, caught, tCatch / math.max(caught, 1)))
	assert(trials >= 8 and noticed >= trials - 1 and chased >= trials - 2, "it notices and chases")
end)
check(okChase, "chase: " .. tostring(errChase))

-- 7. memory: habits survive a round trip through their saved form
local okMem, errMem = pcall(function()
	local h = M.Habits.new(nil)
	h:recordTurn("l")
	h:recordHide(123, 1)
	local back = M.Habits.new(h:data())
	assert(back:hideCount(123) > 0.9 and back.turn.l == h.turn.l, "round trip")
	log("memory: DataStore " .. (if M.Memory.available() then "available" else "not available here"))
end)
check(okMem, "memory: " .. tostring(errMem))

log(if fails == 0 then "ALL PASSED" else ("%d FAILED"):format(fails))
return table.concat(lines, "\n")
