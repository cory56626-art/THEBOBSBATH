-- THE HUM's server. Runs the Sim (bots, entities, noises: see Sim.luau) at C.SIM_HZ and connects it to Roblox:
--   players    their characters are fed into the Sim each tick (position, facing, crouch/sprint/flashlight, and
--              where their camera looks, which is what freezes the Pose)
--   bots       described by attributes under ReplicatedStorage.Bots; positions go out as small unreliable
--              buffers, often for bots near a player and rarely for far ones (BotNet)
--   photos     the client sends where its camera was; the server re-scores the shot (PhotoRules) and logs it
--   entities   become one / turn back / abilities; the Sim applies each entity's rules, this applies them to
--              the character (speed limit, freeze, teleports)
--   the building  brownouts now and then near players
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RS = ReplicatedStorage
local C = require(RS:WaitForChild("HumConfig"))
local Grid = require(RS:WaitForChild("Grid"))
local Nav = require(RS:WaitForChild("Nav"))
local Mover = require(RS:WaitForChild("Mover"))
local Rng = require(RS:WaitForChild("Rng"))
local PhotoRules = require(RS:WaitForChild("PhotoRules"))
local BotNet = require(RS:WaitForChild("BotNet"))
local LevelData = require(RS:WaitForChild("LevelData"))
local BotBrain = require(script.Parent:WaitForChild("BotBrain"))
local EntityBrain = require(script.Parent:WaitForChild("EntityBrain"))
local Sim = require(script.Parent:WaitForChild("Sim"))
local Characters = require(script.Parent:WaitForChild("Characters"))
local Logbook = require(script.Parent:WaitForChild("Logbook"))

-------------------------------------------------------------------------------- remotes
local Net = Instance.new("Folder")
Net.Name = "Net"
local function remote(cls: string, name: string): any
	local r = Instance.new(cls)
	r.Name = name
	r.Parent = Net
	return r
end
local BotSnap = remote("UnreliableRemoteEvent", "BotSnap") -- server -> client: bot positions
local CamReport = remote("UnreliableRemoteEvent", "Cam") -- client -> server: where my camera looks
local Action = remote("RemoteEvent", "Action") -- client -> server: everything a player does
local Event = remote("RemoteEvent", "Event") -- server -> client: everything that happens
Net.Parent = RS

local BotsFolder = Instance.new("Folder")
BotsFolder.Name = "Bots"
BotsFolder.Parent = RS

-------------------------------------------------------------------------------- the sim
local playerById: { [string]: Player } = {}
local function pid(p: Player): string
	return "p" .. p.UserId
end
local tickNoises: { any } = {}
local SFX_KINDS = { click = true, thump = true, creak = true, wheeze = true, shutter = true, bang = true }

local sim
sim = Sim.new({ Grid = Grid, Nav = Nav, Mover = Mover, Rng = Rng, BotBrain = BotBrain, EntityBrain = EntityBrain,
	C = C, level = LevelData }, {
	seed = math.random(1, 2 ^ 30),
	hooks = {
		say = function(id, text)
			local b = sim.bodies[id]
			if b and b.isBot then
				Event:FireAllClients("say", id, text)
			end
		end,
		photo = function(id, place)
			local b = sim.bodies[id]
			if b and b.isBot then
				local cfg = BotsFolder:FindFirstChild(tostring(id))
				if cfg and place then
					cfg:SetAttribute("Found", (cfg:GetAttribute("Found") or 0) + 1)
				end
			end
		end,
		caught = function(sid, eid, x, z)
			local victim, catcher = sim.bodies[sid], sim.bodies[eid]
			local vp, cp = playerById[sid], playerById[eid]
			local kind = catcher and catcher.entity or "?"
			if vp then
				Characters.teleport(vp, x, z)
				Logbook.bump(vp, "caught")
				Event:FireClient(vp, "caught", kind, catcher and catcher.name or "?")
			end
			if cp then
				Logbook.bump(cp, "catches")
				Event:FireClient(cp, "catch", victim and victim.name or "someone")
			end
			if catcher then
				table.insert(tickNoises, { x = catcher.x, z = catcher.z, r = 80, kind = "catch", src = eid })
			end
		end,
		teleport = function(id, x, z)
			local p = playerById[id]
			if p then
				Characters.teleport(p, x, z)
			end
		end,
		lights = function(x, z, rCells, seconds)
			Event:FireAllClients("lights", x, z, rCells, seconds)
		end,
		reveal = function(id, found)
			local p = playerById[id]
			if p then
				Event:FireClient(p, "reveal", found)
			end
		end,
		noise = function(x, z, r, kind, src)
			table.insert(tickNoises, { x = x, z = z, r = r, kind = kind, src = src })
		end,
		botAdded = function(b)
			local cfg = Instance.new("Configuration")
			cfg.Name = tostring(b.id)
			cfg:SetAttribute("Name", b.name)
			cfg:SetAttribute("Seed", b.seed)
			cfg:SetAttribute("Role", b.role)
			cfg:SetAttribute("Entity", "")
			cfg:SetAttribute("Found", math.random(0, 9)) -- as if they'd played before
			cfg.Parent = BotsFolder
		end,
		botRemoved = function(b)
			local cfg = BotsFolder:FindFirstChild(tostring(b.id))
			if cfg then
				cfg:Destroy()
			end
		end,
		botChanged = function(b)
			local cfg = BotsFolder:FindFirstChild(tostring(b.id))
			if cfg then
				cfg:SetAttribute("Role", b.role)
				cfg:SetAttribute("Entity", b.entity or "")
			end
		end,
	},
})
_G.HumSim = sim -- for diagnostics and tests

-------------------------------------------------------------------------------- players
local camState: { [Player]: any } = {}
local lastPhoto: { [Player]: number } = {}

local function bodyOf(p: Player): any
	return sim.bodies[pid(p)]
end

local function sendRole(p: Player)
	local b = bodyOf(p)
	if b then
		Event:FireClient(p, "role", b.role, b.entity, if b.role == "entity"
			then math.max(0, C.ENTITY_RETURN_AFTER - (sim.now - b.entitySince)) else 0)
	end
end

Characters.start(function(p: Player)
	return sim:farSpawn("entity")
end, function(p: Player, model: Model)
	local b = bodyOf(p)
	if not b then
		local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
		b = sim:addPlayer(pid(p), p.DisplayName, root.Position.X, root.Position.Z)
		playerById[pid(p)] = p
	elseif b.role == "entity" then
		-- respawned while an entity: back to being a survivor
		sim:setRole(b, "survivor")
	end
	b.protected, b.protectedUntil = true, sim.now + C.CATCH_PROTECT
	sendRole(p)
end)

Players.PlayerAdded:Connect(function(p)
	Logbook.load(p)
	local d = Logbook.get(p)
	if d then
		Event:FireClient(p, "logbook", d)
	end
end)
for _, p in Players:GetPlayers() do
	task.spawn(function()
		Logbook.load(p)
	end)
end
Logbook.changed = function(p, d)
	Event:FireClient(p, "logbook", d)
end

Players.PlayerRemoving:Connect(function(p)
	sim:removePlayer(pid(p))
	playerById[pid(p)] = nil
	camState[p] = nil
	lastPhoto[p] = nil
end)

-- chatting near bots: they listen (and answer)
local function hookChat(p: Player)
	p.Chatted:Connect(function(msg)
		sim:chatted(pid(p), msg)
	end)
end
Players.PlayerAdded:Connect(hookChat)
for _, p in Players:GetPlayers() do
	hookChat(p)
end

local function num(v: any): boolean
	return type(v) == "number" and v == v and math.abs(v) < 1e5
end

CamReport.OnServerEvent:Connect(function(p, x, y, z, lx, ly, lz)
	if not (num(x) and num(y) and num(z) and num(lx) and num(ly) and num(lz)) then
		return
	end
	local root = Characters.root(p)
	if not root or (root.Position - Vector3.new(x, y, z)).Magnitude > 25 then
		return
	end
	camState[p] = { x = x, y = y, z = z, lx = lx, lz = lz, t = sim.now }
end)

local function onPhoto(p: Player, cx: any, cy: any, cz: any, lx: any, ly: any, lz: any, flash: any)
	if not (num(cx) and num(cy) and num(cz) and num(lx) and num(ly) and num(lz)) then
		return
	end
	local b = bodyOf(p)
	local c = p.Character
	local head = c and c:FindFirstChild("Head")
	if not b or b.role ~= "survivor" or not head or not head:IsA("BasePart") then
		return
	end
	if os.clock() - (lastPhoto[p] or 0) < C.PHOTO_COOLDOWN * 0.8 then
		return
	end
	lastPhoto[p] = os.clock()
	if (head.Position - Vector3.new(cx, cy, cz)).Magnitude > 10 then
		return
	end
	local look = Vector3.new(lx, ly, lz)
	if look.Magnitude < 0.5 then
		return
	end
	look = look.Unit
	local cam = { x = cx, y = cy, z = cz }
	local lv = { x = look.X, y = look.Y, z = look.Z }
	local lit = flash == true and c:GetAttribute("Light") == true
	local place, stars, reason = PhotoRules.best(sim.grid, cam, lv, lit)
	sim:photo(pid(p), place)
	local result: any = { stars = stars, reason = reason }
	if place and stars > 0 then
		local isNew, improved, best = Logbook.recordPlace(p, place.id, stars)
		result.place, result.name, result.isNew, result.improved, result.best = place.id, place.name, isNew, improved, best
	else
		Logbook.bump(p, "photos")
	end
	for _, e in sim.bodies do
		if e.role == "entity" and e.id ~= b.id and PhotoRules.sees(sim.grid, cam, lv, e.x, 4, e.z, lit) then
			result.entity = e.entity
			result.entityNew = Logbook.recordEntity(p, e.entity)
			break
		end
	end
	Event:FireClient(p, "photo", result)
end

Action.OnServerEvent:Connect(function(p: Player, what: any, a: any, b2: any, c3: any, d4: any, e5: any, f6: any, g7: any)
	local c = p.Character
	local b = bodyOf(p)
	if what == "state" then
		if c then
			c:SetAttribute("Crouching", a == true)
			c:SetAttribute("Sprinting", b2 == true)
			c:SetAttribute("Light", c3 == true)
			local head = c:FindFirstChild("Head")
			local light = head and head:FindFirstChild("Flashlight")
			if light and light:IsA("SpotLight") then
				light.Enabled = c3 == true and (not b or b.role == "survivor")
			end
		end
	elseif what == "hello" then
		-- a client's scripts are ready: send what it may have missed while loading
		local d = Logbook.get(p)
		if d then
			Event:FireClient(p, "logbook", d)
		end
		sendRole(p)
	elseif what == "aim" then
		if c then
			c:SetAttribute("Aiming", a == true)
		end
	elseif what == "photo" then
		onPhoto(p, a, b2, c3, d4, e5, f6, g7)
	elseif what == "become" and type(a) == "string" then
		local ok, why, x, z = sim:becomeEntity(pid(p), a)
		if ok then
			Characters.makeEntity(p, a, x, z)
			Logbook.bump(p, "entityTurns")
			if c then
				c:SetAttribute("Aiming", false)
				c:SetAttribute("Light", false)
			end
		else
			Event:FireClient(p, "notice", why or "you can't right now")
		end
		sendRole(p)
	elseif what == "return" then
		local ok, why, x, z = sim:returnToSurvivor(pid(p))
		if ok then
			Characters.makeSurvivor(p, x, z)
		else
			Event:FireClient(p, "notice", why or "not yet")
		end
		sendRole(p)
	elseif what == "ability" and type(a) == "string" and b then
		local ok, why = sim:useAbility(b, a, if type(b2) == "boolean" then b2 else nil)
		if ok then
			Event:FireClient(p, "cooldown", a, sim:cooldownLeft(b, a))
		elseif why and why ~= "not your ability" then
			Event:FireClient(p, "notice", why)
		end
	end
end)

-------------------------------------------------------------------------------- per tick
local SCARED = { stare = true, panic = true, flee = true, hide = true }
local F = BotNet.F

local function flagsOf(b: any): number
	local now = sim.now
	local f = 0
	if b.crouch or b.hush then
		f += F.CROUCH
	end
	if b.light then
		f += F.LIGHT
	end
	if b.sprint or b.sprinting or now < b.lungeUntil then
		f += F.SPRINT
	end
	if b.frozen then
		f += F.FROZEN
	end
	if b.exhausted then
		f += F.EXHAUSTED
	end
	if b.role == "survivor" then
		if b.mood == "photo" and b.speed < 1 then
			f += F.AIM
		end
		if SCARED[b.mood] then
			f += F.SCARED
		end
	elseif now - b.attackAt < 0.7 or now - b.clickAt < 0.35 then
		f += F.ACTION
	end
	return f
end

local function syncPlayers()
	for _, p in Players:GetPlayers() do
		local b = bodyOf(p)
		local root = Characters.root(p)
		local c = p.Character
		if b and root and c then
			local pos, v, lv = root.Position, root.AssemblyLinearVelocity, root.CFrame.LookVector
			sim:updatePlayer(pid(p), {
				x = pos.X, z = pos.Z, y = pos.Y, look = math.atan2(-lv.X, -lv.Z), vx = v.X, vz = v.Z,
				crouch = c:GetAttribute("Crouching") == true, sprint = c:GetAttribute("Sprinting") == true,
				light = c:GetAttribute("Light") == true, cam = camState[p],
			})
		end
	end
end

-- what the entity rules mean for a player's character
local function applyEntities()
	for _, p in Players:GetPlayers() do
		local b = bodyOf(p)
		local c = p.Character
		if b and c then
			local function set(k: string, v: any)
				if c:GetAttribute(k) ~= v then
					c:SetAttribute(k, v)
				end
			end
			if b.role == "entity" then
				set("MaxSpeed", sim:entitySpeed(b))
				set("Frozen", b.frozen)
				set("Exhausted", b.exhausted)
				set("Hush", b.hush)
				set("Lunge", sim.now < b.lungeUntil)
				set("Action", sim.now - b.attackAt < 0.7 or sim.now - b.clickAt < 0.35)
				local def = C.ENTITIES[b.entity]
				set("Stamina", if def.stamina then math.floor(b.stamina / def.stamina * 100) / 100 else nil)
			else
				set("MaxSpeed", nil)
				set("Frozen", nil)
				set("Exhausted", nil)
				set("Hush", nil)
				set("Lunge", nil)
				set("Action", nil)
				set("Stamina", nil)
			end
			set("Protected", b.protected)
		end
	end
end

-- noises: sound effects for everyone nearby, and what a Listener player "hears" (drawn as ripples)
local function sendNoises()
	if #tickNoises == 0 then
		return
	end
	local list = tickNoises
	tickNoises = {}
	for _, p in Players:GetPlayers() do
		local b = bodyOf(p)
		if b then
			local sfx, heard = {}, {}
			for _, n in list do
				local d = math.sqrt((n.x - b.x) ^ 2 + (n.z - b.z) ^ 2)
				if (SFX_KINDS[n.kind] or n.kind == "catch") and d < 150 and n.src ~= b.id then
					local src = sim.bodies[n.src]
					table.insert(sfx, { n.kind, n.x, n.z, src and src.entity or "" })
				end
				if b.role == "entity" and b.entity == "Listener" and n.src ~= b.id then
					local reach = n.r * 1.7 * (if sim.grid:los(b.x, b.z, n.x, n.z) then 1 else C.MUFFLE)
					if d < reach then
						table.insert(heard, { n.x, n.z, n.r, n.kind })
					end
				end
			end
			if #sfx > 0 then
				Event:FireClient(p, "sfx", sfx)
			end
			if #heard > 0 then
				Event:FireClient(p, "heard", heard)
			end
		end
	end
end

local tickN = 0
local lastFlags: { [number]: number } = {}
local function sendBots()
	tickN += 1
	local snaps: { [number]: any } = {}
	local changed: { [number]: boolean } = {}
	for id, bot in sim.bots do
		local b = bot.body
		local f = flagsOf(b)
		if lastFlags[id] ~= f then
			changed[id] = true
			lastFlags[id] = f
		end
		snaps[id] = { id = id, x = b.x, z = b.z, yaw = b.yaw, look = b.look, speed = b.speed, flags = f }
	end
	for id in lastFlags do
		if not sim.bots[id] then
			lastFlags[id] = nil
		end
	end
	for _, p in Players:GetPlayers() do
		local b = bodyOf(p)
		if b then
			local list = {}
			for id, s in snaps do
				local d = math.sqrt((s.x - b.x) ^ 2 + (s.z - b.z) ^ 2)
				if changed[id] or (tickN + id) % BotNet.every(d) == 0 then
					table.insert(list, s)
				end
			end
			if #list > 0 then
				BotSnap:FireClient(p, BotNet.pack(sim.now, list))
			end
		end
	end
end

-- the building: brownouts near people now and then
local brownoutAt = 40
local function building()
	if sim.now < brownoutAt then
		return
	end
	brownoutAt = sim.now + math.random(45, 110)
	local list = Players:GetPlayers()
	if #list == 0 then
		return
	end
	local b = bodyOf(list[math.random(1, #list)])
	if b then
		local a = math.random() * math.pi * 2
		local d = math.random(8, 40)
		Event:FireAllClients("flicker", b.x + math.cos(a) * d, b.z + math.sin(a) * d, 2)
		task.delay(1.2, function()
			sim:outage(b.x + math.cos(a) * d, b.z + math.sin(a) * d, math.random(1, 3), math.random(4, 10))
		end)
	end
end

local DT = 1 / C.SIM_HZ
local acc = 0
local slowTicks = 0
RunService.Heartbeat:Connect(function(dt)
	acc += math.min(dt, 0.25)
	while acc >= DT do
		acc -= DT
		local t0 = os.clock()
		local ok, err = pcall(function()
			syncPlayers()
			sim:tick(DT)
			applyEntities()
			building()
			sendNoises()
			sendBots()
		end)
		if not ok then
			warn("[Main] tick failed: " .. tostring(err))
		end
		if os.clock() - t0 > 0.02 then
			slowTicks += 1
		end
	end
end)

_G.HumStatus = function(): string
	local bots, entities, moods = 0, {}, {}
	for _, bot in sim.bots do
		bots += 1
		local b = bot.body
		if b.role == "entity" then
			table.insert(entities, b.entity .. "(bot " .. (bot.ebrain and bot.ebrain.state or "?") .. ")")
		else
			moods[b.mood] = (moods[b.mood] or 0) + 1
		end
	end
	for _, b in sim.bodies do
		if b.role == "entity" and not b.isBot then
			table.insert(entities, b.entity .. "(player)")
		end
	end
	local m = {}
	for k, v in moods do
		table.insert(m, k .. "=" .. v)
	end
	return ("t=%d bots=%d players=%d entities=[%s] moods=[%s] slowTicks=%d"):format(sim.now, bots, sim:playerCount(),
		table.concat(entities, ","), table.concat(m, " "), slowTicks)
end
