--!strict
-- Ragdoll Crash Site 7 server. It builds Test Site 7, keeps a yard full of dummies and connects everything to the players:
--   Use      client -> server   a weapon was used: { w = weapon id, target = Vector3, part = Instance?, a = "drop"? }
--   Hold     client -> server   (unreliable) where the Grabber is pulling the dummy it holds
--   Request  client -> server   the menus: state, buy, daily, playtime, quest
--   Fx       server -> all      something happened that clients show and play (blood, cracks, booms, get-ups)
--   State    server -> client   the player's record (level, cash, weapons, quests ...)
--   Notify   server -> client   a toast: XP and cash gained, a level, an unlock, a finished quest
--   Shove    server -> client   a push on your own character (an angry dummy, a blast); your client owns its
--                               physics, so it applies it
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local DataStoreService = game:GetService("DataStoreService")
local PhysicsService = game:GetService("PhysicsService")
local StarterPlayer = game:GetService("StarterPlayer")
local RS = game:GetService("ReplicatedStorage")

local Weapons = require(RS:WaitForChild("Weapons"))
local WeaponModels = require(RS:WaitForChild("WeaponModels"))
local Assets = require(RS:WaitForChild("Assets"))
local SSS = script.Parent
local MapBuild = require(SSS:WaitForChild("MapBuild"))
local Dummies = require(SSS:WaitForChild("Dummies"))
local Combat = require(SSS:WaitForChild("Combat"))
local Traps = require(SSS:WaitForChild("Traps"))
local Data = require(SSS:WaitForChild("Data"))
local SelfTest = require(SSS:WaitForChild("SelfTest"))
local T = require(SSS:WaitForChild("Telemetry"))

workspace.Gravity = require(game:GetService("ReplicatedStorage"):WaitForChild("Physics")).GRAVITY
StarterPlayer.CharacterUseJumpPower = true
StarterPlayer.CharacterJumpPower = 33

pcall(function()
	PhysicsService:RegisterCollisionGroup("Players")
end)

-------------------------------------------------------------------------------- remotes
local Net = Instance.new("Folder")
Net.Name = "Net"
local function remote(cls: string, name: string): any
	local r = Instance.new(cls)
	r.Name = name
	r.Parent = Net
	return r
end
local Use = remote("RemoteEvent", "Use")
local Hold = remote("UnreliableRemoteEvent", "Hold")
local Request = remote("RemoteFunction", "Request")
local Fx = remote("RemoteEvent", "Fx")
local State = remote("RemoteEvent", "State")
local Notify = remote("RemoteEvent", "Notify")
local Shove = remote("RemoteEvent", "Shove")
local Drive = remote("RemoteEvent", "Drive")
local Build = remote("RemoteEvent", "Sandbox")
Net.Parent = RS

local fxFolder = Instance.new("Folder")
fxFolder.Name = "Fx"
fxFolder.Parent = workspace
local dummyFolder = Instance.new("Folder")
dummyFolder.Name = "Dummies"
dummyFolder.Parent = workspace

-------------------------------------------------------------------------------- the pieces
local map = MapBuild.build()

-- every effect is also a counter, and the ones that tell a story are sampled into the timeline
local function fx(kind: string, info: any)
	T.count("fx." .. kind)
	if kind == "hit" then
		T.count("dmg." .. tostring(info.kind), math.floor(info.amount or 0))
	elseif kind == "bone" then
		T.count("bone." .. tostring(info.bone))
		T.sample("bone", "body", ("%s: %s broke"):format(info.model.Name, tostring(info.bone)))
	elseif kind == "vital" then
		T.count("vital." .. tostring(info.id))
		T.sample("vital", "body", ("%s: %s, %s%s"):format(info.model.Name, tostring(info.label), tostring(info.sub),
			if info.died then " (killed it)" else ""))
	elseif kind == "ko" then
		T.sample("ko", "body", ("%s is dead: %s (injuries: %s)"):format(info.model.Name, tostring(info.cause),
			tostring(info.model:GetAttribute("Injuries")):gsub("|", ", ")))
	elseif kind == "getup" then
		T.sample("getup", "body", ("%s gets up (%s)"):format(info.model.Name, if info.prone then "from its front" else "from its back"))
	end
	Fx:FireAllClients(kind, info)
end

local data: any
local function reward(player: Player, event: string, tags: { string }?, n: number?)
	if data and player and player.Parent then
		data:event(player, event, tags, n)
	end
end

local function notify(player: Player, text: string)
	Notify:FireClient(player, "toast", { text = text })
end

local function rootOf(player: Player): BasePart?
	local c = player.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if not c or not hum or hum.Health <= 0 then
		return nil
	end
	return c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- an angry dummy pushes the player who hurt it
local function shove(player: Player, _d: any, dir: Vector3)
	if not rootOf(player) then
		return
	end
	local flat = Vector3.new(dir.X, 0, dir.Z)
	if flat.Magnitude < 1e-3 then
		return
	end
	Shove:FireClient(player, flat.Unit * 46 + Vector3.new(0, 22, 0), "shove")
end

-- a blast throws players around too (no damage: the dummies are the ones who get hurt)
local PhysicsK = require(game:GetService("ReplicatedStorage"):WaitForChild("Physics")).K
local function knockPlayers(pos: Vector3, radius: number, knock: number)
	for _, p in Players:GetPlayers() do
		local hrp = rootOf(p)
		if hrp then
			local off = hrp.Position - pos
			local dist = off.Magnitude
			if dist < radius * 1.3 then
				local f = 1 - dist / (radius * 1.3)
				local dir = if dist > 0.1 then off.Unit else Vector3.yAxis
				Shove:FireClient(p, (dir * 0.8 + Vector3.new(0, 0.55, 0)) * knock * 0.75 * f * PhysicsK, "blast")
			end
		end
	end
end

local dummies = Dummies.new({
	folder = dummyFolder,
	spawns = map.spawns,
	zones = map.zones,
	stock = 10,
	crew = true,
	fx = fx,
	reward = reward,
	shove = shove,
	markerDecal = if Assets.marker ~= "" then Assets.marker else nil,
	notify = notify,
})

local SiteControl = require(SSS:WaitForChild("SiteControl"))
local Destruction = require(SSS:WaitForChild("Destruction"))
SiteControl.wire(map.facility, notify, fx)
Destruction.wire(map.facility, fx, dummies)
local fleet = require(SSS:WaitForChild("Fleet")).new(Drive,fx,dummies,notify,T)

require(SSS:WaitForChild("Disasters")).new(map,fleet,dummies,fx,T)
require(SSS:WaitForChild("Sandbox")).new(Build,map.props,fleet,dummies,notify)

local combat = Combat.new({
	dummies = dummies,
	fx = fx,
	reward = reward,
	owns = function(player: Player, id: string): boolean
		return data ~= nil and data:owns(player, id)
	end,
	props = map.props,
	fxFolder = fxFolder,
	dummyFolder = dummyFolder,
	knockPlayers = knockPlayers,
})

Traps.wire(map, { dummies = dummies, fx = fx, reward = reward, notify = notify })

-- the weapons a player owns, as Tools in their backpack (the order the hotbar shows them in is Weapons.LIST's)
local function giveTools(player: Player)
	local bp = player:FindFirstChildOfClass("Backpack")
	if not bp or not data then
		return
	end
	local have: { [string]: boolean } = {}
	local function scan(where: Instance?)
		if where then
			for _, t in where:GetChildren() do
				if t:IsA("Tool") then
					local id = t:GetAttribute("WeaponId")
					if type(id) == "string" then
						have[id] = true
					end
				end
			end
		end
	end
	scan(bp)
	scan(player.Character)
	for _, w in Weapons.LIST do
		if not have[w.id] and data:owns(player, w.id) then
			local tool = WeaponModels.tool(w.id)
			tool.Parent = bp
		end
	end
end

-- what Data tells players, logged on the way: levels, unlocks, quests, the XP and cash handed out
local notifyLog = {
	FireClient = function(_, player: Player, kind: string, info: any)
		local who = T.tag(player)
		if kind == "level" then
			T.count("econ.levelup")
			T.log("econ", ("%s reached level %d"):format(who, info.level))
		elseif kind == "unlock" then
			T.log("econ", ("%s can now buy %s"):format(who, tostring(info.name)))
		elseif kind == "questDone" then
			T.count("econ.quest")
			T.log("econ", ("%s finished a quest: %s"):format(who, tostring(info.text)))
		elseif kind == "gain" then
			T.count("econ.xp", info.xp or 0)
			T.count("econ.cash", info.cash or 0)
		end
		Notify:FireClient(player, kind, info)
	end,
}
data = Data.new({ remotes = { State = State, Notify = notifyLog }, giveTools = giveTools })

-------------------------------------------------------------------------------- remotes in
local budget: { [Player]: { t: number, n: number } } = {}
local function allowed(player: Player, per: number): boolean
	local now = os.clock()
	local b = budget[player]
	if not b or now - b.t > 1 then
		b = { t = now, n = 0 }
		budget[player] = b
	end
	b.n += 1
	return b.n <= per
end

Use.OnServerEvent:Connect(function(player: Player, msg: any)
	if type(msg) ~= "table" or not allowed(player, 24) then
		return
	end
	combat:use(player, msg)
end)

Hold.OnServerEvent:Connect(function(player: Player, pos: any)
	if typeof(pos) == "Vector3" then
		combat:hold(player, pos)
	end
end)

Request.OnServerInvoke = function(player: Player, action: any, arg: any): any
	if not allowed(player, 12) then
		return { ok = false, why = "slow down" }
	end
	local res = data:request(player, action, arg)
	if action ~= "state" then
		T.count("req." .. tostring(action))
		T.log("econ", ("%s %s%s: %s"):format(T.tag(player), tostring(action), if arg ~= nil then " " .. tostring(arg) else "",
			if type(res) == "table" and res.ok then "ok" else "refused, " .. tostring(type(res) == "table" and res.why)))
	end
	return res
end

-------------------------------------------------------------------------------- players
local function onCharacter(player: Player, char: Model)
	local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
	if hum then
		hum.UseJumpPower = true
		hum.JumpPower = 33
		hum.BreakJointsOnDeath = false
	end
	for _, p in char:GetDescendants() do
		if p:IsA("BasePart") then
			p.CollisionGroup = "Players"
		end
	end
	char.DescendantAdded:Connect(function(p)
		if p:IsA("BasePart") and not p:FindFirstAncestorOfClass("Tool") then
			p.CollisionGroup = "Players"
		end
	end)
	task.defer(giveTools, player)
end

local function onPlayer(player: Player)
	player.CharacterAdded:Connect(function(char)
		onCharacter(player, char)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
	task.spawn(data.load, data, player)
end

Players.PlayerAdded:Connect(onPlayer)
for _, p in Players:GetPlayers() do
	task.spawn(onPlayer, p)
end

Players.PlayerRemoving:Connect(function(player)
	combat:release(player)
	budget[player] = nil
	data:save(player, true)
end)

game:BindToClose(function()
	if RunService:IsStudio() then
		return
	end
	local left = 0
	for _, p in Players:GetPlayers() do
		left += 1
		task.spawn(function()
			data:save(p, true)
			left -= 1
		end)
	end
	local t0 = os.clock()
	while left > 0 and os.clock() - t0 < 25 do
		task.wait(0.1)
	end
end)

-------------------------------------------------------------------------------- the loop
local sinceTick = 0
local frameMs = 0
RunService.Heartbeat:Connect(function(dt)
	local t0 = os.clock()
	dummies:update(dt)
	combat:update(dt)
	sinceTick += dt
	if sinceTick >= 1 then
		sinceTick = 0
		data:tick()
	end
	frameMs = frameMs * 0.95 + (os.clock() - t0) * 1000 * 0.05
end)

-- numbers for the perf log: are the dummies actually walking about?
_G.GameStats = function(): { [string]: number }
	local s = { dummies = #dummies.list, walking = 0, still = 0, down = 0, dead = 0, clientOwned = 0, held = 0,
		shots = #combat.shots, stepMs = math.floor(frameMs * 100) / 100 }
	for _, d in dummies.list do
		if d.state == "dead" then
			s.dead += 1
		elseif d.rig.ragdolled then
			s.down += 1
		else
			local v = d.hrp.AssemblyLinearVelocity
			if Vector3.new(v.X, 0, v.Z).Magnitude > 1.5 then
				s.walking += 1
			else
				s.still += 1
			end
		end
		if d.heldBy then
			s.held += 1
		end
		local ok, owner = pcall(function()
			return d.hrp:GetNetworkOwner()
		end)
		if ok and owner ~= nil then
			s.clientOwned += 1
		end
	end
	return s
end

_G.GameStatus = function(): string
	local alive, down, total = 0, 0, #dummies.list
	for _, d in dummies.list do
		if d.state ~= "dead" then
			alive += 1
			if d.rig.ragdolled then
				down += 1
			end
		end
	end
	return string.format("players=%d dummies=%d alive=%d down=%d shots=%d step=%.2fms", #Players:GetPlayers(), total,
		alive, down, #combat.shots, frameMs)
end

-------------------------------------------------------------------------------- the physics self-test
-- Once per published version, the first server with a player in it runs the self-test (far from the map, so
-- nobody sees it) and logs what it measures.
if not RunService:IsStudio() then
	task.spawn(function()
		while #Players:GetPlayers() == 0 do
			task.wait(1)
		end
		task.wait(6)
		local claimed = false
		pcall(function()
			local store = DataStoreService:GetDataStore("BonebreakDiag")
			store:UpdateAsync("selftest", function(old)
				if old == game.PlaceVersion then
					return nil
				end
				claimed = true
				return game.PlaceVersion
			end)
		end)
		if claimed then
			local ok, err = pcall(SelfTest.run, if Assets.marker ~= "" then Assets.marker else nil)
			if not ok then
				local add = _G.DiagAdd
				if type(add) == "function" then
					add("selftest", "CRASHED " .. tostring(err))
				end
			end
			local flush = _G.DiagFlush
			if type(flush) == "function" then
				flush()
			end
		end
	end)
end
