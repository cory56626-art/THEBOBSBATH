-- THE PACER, server: builds Level 1, runs the Pacer's mind, and connects it to the players.
--   targets   each player's position and movement, fed to the Pacer every frame (it decides what it can see)
--   noises    footsteps (walking quiet, sprinting loud), landings and cabinet doors
--   cabinets  hide inside (the prompt), leave (the LEAVE button or jump); the Pacer can pull them open
--   death     the strings take you; you're told what it knew about you
--   memory    each player's habits load when they join and save as they go (DataStore)
-- The Pacer itself is drawn by every client from the state sent here 15 times a second.

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local C = require(RS:WaitForChild("PacerConfig"))
local Level = require(RS:WaitForChild("Level"))
local Grid = require(RS:WaitForChild("Grid"))
local Nav = require(RS:WaitForChild("Nav"))
local Body = require(script.Parent:WaitForChild("Body"))
local Belief = require(script.Parent:WaitForChild("Belief"))
local Habits = require(script.Parent:WaitForChild("Habits"))
local Brain = require(script.Parent:WaitForChild("Brain"))
local WorldBuild = require(script.Parent:WaitForChild("WorldBuild"))
local Memory = require(script.Parent:WaitForChild("Memory"))

Players.RespawnTime = C.RESPAWN

-- ------------------------------------------------------------------------------------------------ network
local net = Instance.new("Folder")
net.Name = "PacerNet"
local function remote(cls: string, name: string): any
	local r = Instance.new(cls)
	r.Name = name
	r.Parent = net
	return r
end
local StateEv = remote("UnreliableRemoteEvent", "State") -- the Pacer's body, 15 Hz
local EventEv = remote("RemoteEvent", "Event") -- clicks, slams, checks, kills
local DeathEv = remote("RemoteEvent", "Death") -- to the one who died: why
local MindEv = remote("RemoteEvent", "Mind") -- the owner's view into its head
local LeaveEv = remote("RemoteEvent", "Leave") -- get out of the cabinet

-- ------------------------------------------------------------------------------------------------ the level
local data = Level.generate(C.SEED, C)
local grid = Grid.new(data)
local nav = Nav.new(grid)
local built = WorldBuild.build(data, C)
do -- somewhere inside the level to appear (each character is then moved far from the Pacer)
	local s0 = data.spawns[1]
	local sp = Instance.new("SpawnLocation")
	sp.Name = "Spawn"
	sp.Anchored = true
	sp.CanCollide = false
	sp.Transparency = 1
	sp.Size = Vector3.new(4, 1, 4)
	sp.Neutral = true
	sp.Duration = 0
	sp.CFrame = CFrame.new((s0.x + 0.5) * C.CELL, -0.45, (s0.z + 0.5) * C.CELL)
	sp.Parent = workspace
end
RS:SetAttribute("GridW", data.W)
RS:SetAttribute("Cell", C.CELL)
net.Parent = RS

-- the Pacer's model (tools/pacer_model.py, uploaded as a Model asset): every client clones and animates it
task.spawn(function()
	local id = require(RS:WaitForChild("PacerAssets")).Model
	for attempt = 1, 6 do
		local ok, res = pcall(function()
			return game:GetService("InsertService"):LoadAsset(id)
		end)
		local inner = ok and res:FindFirstChildWhichIsA("Model")
		if inner then
			inner.Name = "PacerModel"
			inner.Parent = RS
			res:Destroy()
			return
		end
		warn(("[Pacer] model %d didn't load (try %d): %s"):format(id, attempt, tostring(res)))
		task.wait(2 * attempt)
	end
end)

local world: any = { C = C, grid = grid, nav = nav, now = os.clock(), targets = {}, noises = {} }
local stats = { kills = 0, chases = 0, checks = 0, worst = 0, total = 0, frames = 0 } -- for the play-session log
local function randomFloor(): (number, number)
	return grid:centerIdx(grid.floors[math.random(1, #grid.floors)])
end
local px, pz = randomFloor()
local brain = Brain.new(world, { Body = Body, Belief = Belief, Habits = Habits }, px, pz)
_G.PacerBrain = brain -- for the in-Roblox tests and diagnostics

task.spawn(function()
	local shared = Memory.load("everyone")
	if shared then
		brain:setShared(Habits.new(shared))
	end
end)

local STATES = { "wander", "stalk", "chase", "hunt", "ambush", "search", "check", "kill" }
local STATE_CODE = {}
for i, s in STATES do
	STATE_CODE[s] = i
end
RS:SetAttribute("PacerStates", table.concat(STATES, ","))

-- ------------------------------------------------------------------------------------------------ players
type Info = { player: Player, target: any, habits: any?, base: any?, hidden: any?, dying: boolean, mindOn: boolean,
	stepAt: number, vy: number, saveAt: number }
local infos: { [Player]: Info } = {}

local function noise(x: number, z: number, r: number, src: any, kind: string)
	table.insert(world.noises, { x = x, z = z, r = r, t = world.now, src = src, kind = kind })
end

local function isOwner(p: Player): boolean
	return p.UserId == game.CreatorId or RunService:IsStudio()
end

local function swing(cab: any, to: number, secs: number)
	local from = cab.open
	local t0 = os.clock()
	while true do
		local f = math.clamp((os.clock() - t0) / secs, 0, 1)
		WorldBuild.setDoor(cab, from + (to - from) * (1 - (1 - f) ^ 2))
		if f >= 1 then
			break
		end
		RunService.Heartbeat:Wait()
	end
end

local function hide(info: Info, cab: any)
	local char = info.player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp or cab.occupant or info.hidden or info.dying or not info.target.alive then
		return
	end
	cab.occupant = info.player
	cab.prompt.Enabled = false
	info.hidden = cab
	info.target.hidden = cab.data.idx
	char:SetAttribute("Hidden", cab.data.idx)
	local fx, fz = grid:centerIdx(cab.data.front)
	noise(fx, fz, C.NOISE.door, info.player.UserId, "door")
	task.spawn(function()
		swing(cab, 0.8, 0.15)
		hrp.Anchored = true
		char:PivotTo(cab.inside)
		swing(cab, 0, 0.25)
	end)
	EventEv:FireAllClients({ kind = "door", cab = cab.data.idx, open = false })
end

local function leave(info: Info)
	local cab = info.hidden
	if not cab or info.dying then
		return
	end
	local char = info.player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	info.hidden = nil
	info.target.hidden = nil
	if char then
		char:SetAttribute("Hidden", nil)
	end
	local fx, fz = grid:centerIdx(cab.data.front)
	noise(fx, fz, C.NOISE.door, info.player.UserId, "door")
	task.spawn(function()
		swing(cab, 0.85, 0.18)
		if char and hrp then
			char:PivotTo(cab.out)
			hrp.Anchored = false
		end
		swing(cab, 0, 0.3)
		cab.occupant = nil
		cab.prompt.Enabled = true
	end)
	EventEv:FireAllClients({ kind = "door", cab = cab.data.idx, open = true })
end

for _, cab in built.cabinets do
	cab.prompt.Triggered:Connect(function(player: Player)
		local info = infos[player]
		if info then
			hide(info, cab)
		end
	end)
end
LeaveEv.OnServerEvent:Connect(function(player: Player)
	local info = infos[player]
	if info then
		leave(info)
	end
end)

-- the Pacer pulls a cabinet open; whoever's inside is caught
world.openCabinet = function(idx: number): any
	local cab = built.cabinets[idx]
	if not cab then
		return nil
	end
	task.spawn(function()
		swing(cab, 1, 0.35)
		task.wait(1.6)
		if not cab.occupant then
			swing(cab, 0, 0.6)
		end
	end)
	EventEv:FireAllClients({ kind = "opened", cab = idx })
	return cab.occupant and cab.occupant.UserId or nil
end

-- what it knows about you, for the death screen
local function knowledge(h: any, cell: number?): any
	local k = {}
	if h then
		local pl, pr, ps = h:turnOdds()
		local fav, favN = h:favourite()
		k.caught = h.caught
		k.escaped = h.escaped
		k.sessions = h.sessions
		k.left, k.right, k.straight = math.floor(pl * 100 + 0.5), math.floor(pr * 100 + 0.5), math.floor(ps * 100 + 0.5)
		k.turns = h.turn.l + h.turn.r + h.turn.s
		k.hideFirst = math.floor(h:hideFirstOdds() * 100 + 0.5)
		k.firsts = h.first.run + h.first.hide
		k.favN = favN
		k.favHere = fav ~= nil and fav == cell
		k.hereN = if cell then h:hideCount(cell) else 0
	end
	return k
end

world.catch = function(id: any, reason: any)
	local player = Players:GetPlayerByUserId(id)
	local info = player and infos[player]
	if not info then
		return
	end
	local p = player :: Player
	info.dying = true
	info.target.alive = false
	local char = p.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local cab = info.hidden
	local cell = if cab then cab.data.idx else grid:idxAt(info.target.x, info.target.z)
	if cab then
		info.hidden = nil
		info.target.hidden = nil
		task.delay(C.KILL_TIME, function()
			cab.occupant = nil
			cab.prompt.Enabled = true
			swing(cab, 0, 0.6)
		end)
	end
	local b = brain.body
	local fx, fz = -math.sin(b.look), -math.cos(b.look)
	stats.kills += 1
	EventEv:FireAllClients({ kind = "kill", id = id, x = info.target.x, z = info.target.z, cab = cab and cab.data.idx })
	DeathEv:FireClient(p, reason, knowledge(info.habits, cell))
	if hrp and hum then
		hrp.Anchored = true
		task.spawn(function()
			-- lifted off the ground in front of it, face to face with the bulb
			local from = hrp.CFrame
			local front = Vector3.new(b.x + fx * 2.4, 0, b.z + fz * 2.4)
			local to = CFrame.lookAt(front + Vector3.new(0, 5.2, 0), Vector3.new(b.x, 6.6, b.z))
			local t0 = os.clock()
			while os.clock() - t0 < 1.3 do
				local f = (os.clock() - t0) / 1.3
				hrp.CFrame = from:Lerp(to, 1 - (1 - f) ^ 3)
				RunService.Heartbeat:Wait()
			end
			task.wait(math.max(0, C.KILL_TIME - 1.5))
			hum.Health = 0
		end)
	end
end

local function saveHabits(info: Info, final: boolean)
	local h = info.habits
	if not h then
		return
	end
	if h.dirty or final then
		h.dirty = false
		Memory.save("u" .. info.player.UserId, h:data())
	end
	if final and info.base then
		local merged = Memory.mergeShared(Habits, h:since(info.base), 1)
		if merged then
			brain:setShared(merged)
		end
	end
end

-- somewhere far from the Pacer to wake up
local function spawnPoint(): CFrame
	local field = nav:field(brain.body.x, brain.body.z)
	local best = {}
	for _, s in data.spawns do
		local d = field[grid:idx(s.x, s.z)] or 0
		if d > 110 then
			table.insert(best, s)
		end
	end
	local s = if #best > 0 then best[math.random(1, #best)] else data.spawns[math.random(1, #data.spawns)]
	local x, z = grid:center(s.x, s.z)
	return CFrame.new(x, 3.2, z) * CFrame.Angles(0, math.random() * math.pi * 2, 0)
end

local function onCharacter(info: Info, char: Model)
	local hum = char:WaitForChild("Humanoid") :: Humanoid
	local hrp = char:WaitForChild("HumanoidRootPart") :: BasePart
	hum.WalkSpeed = C.WALK
	hum.JumpPower = 38
	task.defer(function()
		char:PivotTo(spawnPoint())
	end)
	info.dying = false
	info.hidden = nil
	local t = info.target
	t.alive, t.hidden, t.safeUntil = true, nil, world.now + 3
	t.x, t.z = hrp.Position.X, hrp.Position.Z
	brain:respawned(t.id)
	hum.Died:Connect(function()
		t.alive = false
		local cab = info.hidden
		if cab then
			info.hidden = nil
			t.hidden = nil
			cab.occupant = nil
			cab.prompt.Enabled = true
		end
	end)
end

local function onPlayer(player: Player)
	local info: Info = {
		player = player, dying = false, mindOn = false, stepAt = 0, vy = 0, saveAt = os.clock() + C.SAVE_EVERY,
		target = { id = player.UserId, x = 0, z = 0, vx = 0, vz = 0, alive = false, hidden = nil, safeUntil = 0 },
	}
	infos[player] = info
	world.targets[player.UserId] = info.target
	task.spawn(function()
		local h = Habits.new(Memory.load("u" .. player.UserId))
		h:newSession(C.HABIT_DECAY)
		info.base = Habits.new(table.clone(h:data()))
		info.base.hide = table.clone(h.hide)
		info.base.haunt = table.clone(h.haunt)
		info.base.turn = table.clone(h.turn)
		info.base.first = table.clone(h.first)
		info.habits = h
		if infos[player] then
			brain:setHabits(player.UserId, h)
		end
	end)
	player.CharacterAdded:Connect(function(char)
		onCharacter(info, char)
	end)
	if player.Character then
		onCharacter(info, player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayer)
for _, p in Players:GetPlayers() do
	onPlayer(p)
end
Players.PlayerRemoving:Connect(function(player)
	local info = infos[player]
	if not info then
		return
	end
	if info.hidden then
		info.hidden.occupant = nil
		info.hidden.prompt.Enabled = true
	end
	infos[player] = nil
	world.targets[player.UserId] = nil
	brain:forget(player.UserId)
	saveHabits(info, true)
end)
game:BindToClose(function()
	for _, info in infos do
		saveHabits(info, true)
	end
end)

MindEv.OnServerEvent:Connect(function(player: Player, on: any)
	local info = infos[player]
	if info and isOwner(player) then
		info.mindOn = on == true
	end
end)

-- ------------------------------------------------------------------------------------------------ the loop
local sendAt, mindAt = 0, 0
local lastState = brain.state
RunService.Heartbeat:Connect(function(dt: number)
	dt = math.min(dt, 0.1)
	world.now = os.clock()
	local now = world.now
	for _, info in infos do
		local t = info.target
		local char = info.player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hrp and hum then
			local p = hrp.Position
			local v = hrp.AssemblyLinearVelocity
			t.x, t.z = p.X, p.Z
			t.vx, t.vz = v.X, v.Z
			t.alive = hum.Health > 0 and not info.dying
			local s = math.sqrt(v.X * v.X + v.Z * v.Z)
			if t.alive and not info.hidden then
				-- footsteps: the faster, the louder
				if s > 3 and now >= info.stepAt and hum.FloorMaterial ~= Enum.Material.Air then
					local sprint = s > (C.WALK + C.SPRINT) / 2
					info.stepAt = now + (if sprint then 0.3 else 0.48)
					noise(p.X, p.Z, if sprint then C.NOISE.sprint else C.NOISE.walk, t.id, if sprint then "sprint" else "walk")
				end
				-- a hard landing
				if info.vy < -24 and v.Y > -4 then
					noise(p.X, p.Z, C.NOISE.land, t.id, "land")
				end
				t.moving = if s > 17 then "sprint" elseif s > 3 then "walk" else "still"
			end
			info.vy = v.Y
		else
			t.alive = false
		end
		if now >= info.saveAt then
			info.saveAt = now + C.SAVE_EVERY
			task.spawn(saveHabits, info, false)
		end
	end
	-- forget old noises
	local keep = {}
	for _, n in world.noises do
		if now - n.t < 3 then
			table.insert(keep, n)
		end
	end
	world.noises = keep

	local t0 = os.clock()
	brain:update(dt)
	local took = os.clock() - t0
	stats.frames += 1
	stats.total += took
	stats.worst = math.max(stats.worst, took)

	for _, e in brain:pullEvents() do
		if e.kind == "click" or e.kind == "slam" or e.kind == "spotted" then
			EventEv:FireAllClients(e)
		elseif e.kind == "check" then
			stats.checks += 1
			EventEv:FireAllClients({ kind = "check", cab = e.cab })
		end
	end
	if brain.state ~= lastState then
		lastState = brain.state
		if lastState == "chase" then
			stats.chases += 1
		end
	end

	local b = brain.body
	if now >= sendAt then
		sendAt = now + 1 / 15
		StateEv:FireAllClients(now, b.x, b.z, b.look, brain.headYaw, b.speed, STATE_CODE[brain.state] or 1, brain.stage,
			brain.silent)
	end
	if now >= mindAt then
		mindAt = now + 0.4
		local snap = nil
		for _, info in infos do
			if info.mindOn then
				snap = snap or brain:snapshot()
				local focus = snap.focus and Players:GetPlayerByUserId(snap.focus)
				snap.focusName = focus and focus.DisplayName or nil
				MindEv:FireClient(info.player, snap)
			end
		end
	end
end)

-- ------------------------------------------------------------------------------------------------ blackouts
-- the lights go out now and then ("Flickering", on the wiki): every tube dies for a few seconds. The clients do
-- the dark; the Pacer sees in any light, so it changes nothing for it. Its bulb is the only light left.
task.spawn(function()
	while true do
		task.wait(140 + math.random() * 140)
		if #Players:GetPlayers() > 0 then
			RS:SetAttribute("Blackout", true)
			task.wait(7 + math.random() * 7)
			RS:SetAttribute("Blackout", false)
		end
	end
end)

-- one line of state for the play-session log (Diagnostics.server writes it every 30 s; tools/read_diag.luau)
_G.PacerStatus = function(): string
	local alive, hidden = 0, 0
	for _, info in infos do
		if info.target.alive then
			alive += 1
		end
		if info.hidden then
			hidden += 1
		end
	end
	local b = brain.body
	local line = ("pacer %s stage %d at (%d,%d) %.0f studs/s | players %d alive %d hidden %d | kills %d chases %d checks %d"
		.. " | brain avg %.2f ms worst %.1f ms"):format(brain.state, brain.stage or 0, b.x, b.z, b.speed, #Players:GetPlayers(),
		alive, hidden, stats.kills, stats.chases, stats.checks, stats.total / math.max(stats.frames, 1) * 1000, stats.worst * 1000)
	stats.worst = 0
	return line
end

print(("[Pacer] Level 1: %d floor cells, %d cabinets. Memory %s."):format(#grid.floors, #data.cabinets,
	if Memory.available() then "on" else "off"))
