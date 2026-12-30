--!strict
-- Runs the place: puts the rooms up, wakes people in them, moves Remainder, and ends a tape when he touches somebody.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Place = require(Shared:WaitForChild("Place"))
local Pace = require(Shared:WaitForChild("Pace"))
local Kill = require(Shared:WaitForChild("Kill"))
local Build = require(script.Parent:WaitForChild("Build"))
local Brain = require(script.Parent:WaitForChild("Brain"))
local Tapes = require(script.Parent:WaitForChild("Tapes"))
local Roam = require(script.Parent:WaitForChild("Roam"))
local Ways = require(script.Parent:WaitForChild("Ways"))

local net = Instance.new("Folder")
net.Name = "Net"
local function remote(class: string, name: string): any
	local r = Instance.new(class) :: any
	r.Name = name
	r.Parent = net
	return r
end
local where = remote("UnreliableRemoteEvent", "Where") -- where he is, 20 times a second
local mode = remote("RemoteEvent", "Mode") -- what he has just started doing
local touch = remote("RemoteEvent", "Touch") -- your screen says he has reached you
local woke = remote("RemoteEvent", "Woke") -- a new tape begins
local hello = remote("RemoteFunction", "Hello") -- you are ready; what is going on?
local note = remote("RemoteEvent", "Note") -- how the game runs on your device

local rooms = Instance.new("Folder")
rooms.Name = "Rooms"
Build(rooms)
rooms.Parent = workspace
net.Parent = ReplicatedStorage

type Life = { tape: number, awake: boolean, since: number, moved: number }
local lives: { [Player]: Life } = {}
local random = Random.new()
local first
repeat first = Place.spot(random:NextInteger(12, Place.squares - 13), random:NextInteger(12, Place.squares - 13)) until not Place.wet(first[1], first[2])
local him = Brain.new(first[1], first[2], random:NextNumber(-3, 3), workspace:GetServerTimeNow(), random)
local roam = Roam.new(random)
repeat until Ways.warm(him.x, him.z, 0.1) -- he knows his way about where he stands before anybody is here

local function told()
	local at = him.mode == "catch" and him.at or him
	return { mode = him.mode, since = him.since, who = him.who, from = him.from, x = at.x, z = at.z, yaw = at.yaw, count = him.count, after = him.why == "done with you" or nil }
end

-- a place out of his sight and a good way from him and from everybody else
local function bed(): Vector3
	local list = Place.around(him.x, him.z, 34, 90)
	local best, at = -math.huge, list[1]
	for _ = 1, 40 do
		local s = list[random:NextInteger(1, #list)]
		local d = math.sqrt((s[1] - him.x) ^ 2 + (s[2] - him.z) ^ 2)
		local score = -math.abs(d - 58) + (Place.clear(s[1], s[2], him.x, him.z) and -100 or 0) + random:NextNumber(0, 20)
		if score > best then best, at = score, s end
	end
	return Vector3.new(at[1], 3.2, at[2])
end

local function wake(player: Player)
	local life = lives[player]
	if not life then return end
	life.awake = false
	local ok = pcall(function() player:LoadCharacterAsync() end) or pcall(function() (player :: any):LoadCharacter() end)
	if not ok or not lives[player] then return end
	local body = player.Character
	local human = body and body:FindFirstChildOfClass("Humanoid")
	if not body or not human then return end
	human.WalkSpeed = Pace.walk
	human.JumpHeight = 0
	human.UseJumpPower = false
	human.BreakJointsOnDeath = false
	human.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	human.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	local spot = bed()
	body:PivotTo(CFrame.new(spot) * CFrame.Angles(0, random:NextNumber(-3, 3), 0))
	life.tape += 1
	life.since = workspace:GetServerTimeNow()
	life.awake = true
	woke:FireClient(player, life.tape, spot)
end

local function joined(player: Player)
	if lives[player] then return end
	lives[player] = { tape = 0, awake = false, since = 0, moved = 0 }
	Tapes.open(player)
	wake(player)
end
Players.PlayerAdded:Connect(joined)
for _, p in Players:GetPlayers() do task.spawn(joined, p) end
Players.PlayerRemoving:Connect(function(p)
	lives[p] = nil
	Tapes.close(p)
end)

hello.OnServerInvoke = function(player: Player)
	local life = lives[player]
	return told(), life and life.tape or 1
end

local function rootOf(player: Player): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- the end of a tape (Kill).  Every screen shows it by itself; the server only keeps the time
local function taken(player: Player)
	local life = lives[player]
	if not life then return end
	life.awake = false
	Tapes.write(player, string.format("caught after %.0f s", workspace:GetServerTimeNow() - life.since))
	local root, body = rootOf(player), player.Character
	if root then root.Anchored = true end
	if body then
		for _, d in body:GetDescendants() do
			if d:IsA("BasePart") then d.CanCollide = false end
		end
	end
	local since = him.since
	task.spawn(function()
		local plan = Kill.plan(him.at.x, him.at.z, him.at.yaw, function() task.wait() end)
		if him.mode == "catch" and him.since == since and not him.plan_ then him.plan_ = plan end
		task.wait(math.max(0, since + plan.done - workspace:GetServerTimeNow()))
		if lives[player] then wake(player) end
	end)
end

touch.OnServerEvent:Connect(function(player: Player, x: unknown, z: unknown, yaw: unknown)
	local life, root = lives[player], rootOf(player)
	if not life or not life.awake or not root or him.mode ~= "run" then return end
	local p = root.Position
	-- believe the screen, within reason
	if Place.wet(p.X, p.Z) then return end
	if (p.X - him.x) ^ 2 + (p.Z - him.z) ^ 2 > 11 * 11 then return end
	local fx, fz, fyaw = Place.face(p.X, p.Z, him.x, him.z, him.yaw)
	if type(x) == "number" and type(z) == "number" and type(yaw) == "number" then
		local d = math.sqrt((x - p.X) ^ 2 + (z - p.Z) ^ 2)
		if d == d and d < Place.FACE + 3 and yaw == yaw and math.abs(yaw) < 100 and Place.clear(p.X, p.Z, x, z) then fx, fz, fyaw = x, z, yaw end
	end
	him:catch(player.UserId, fx, fz, fyaw, workspace:GetServerTimeNow())
end)

note.OnServerEvent:Connect(function(player: Player, text: unknown)
	if type(text) == "string" then Tapes.write(player, string.sub(text, 1, 200)) end
end)

local count, sent, studied = him.count, 0, false
local packet = buffer.create(20)
RunService.Heartbeat:Connect(function()
	local now = workspace:GetServerTimeNow()
	local people = {}
	local by = {}
	for player, life in lives do
		local root = rootOf(player)
		-- a few seconds to look around before he can find you
		if life.awake and root and now - life.since > 4 then
			local p, v = root.Position, root.AssemblyLinearVelocity
			table.insert(people, { id = player.UserId, x = p.X, z = p.Z, speed = math.sqrt(v.X * v.X + v.Z * v.Z), vx = v.X, vz = v.Z, wet = Place.wet(p.X, p.Z) })
			by[player.UserId] = player
		end
	end
	if not studied then studied = Ways.study(0.004) end
	if next(lives) == nil then
		him.last = now
		return
	end
	him:update(now, people)
	roam:step(him, now, people, 0.0015)
	if him.count ~= count then
		count = him.count
		if him.mode == "catch" and by[him.who] then taken(by[him.who]) end
		mode:FireAllClients(told())
		Tapes.all(string.format("he: %s%s", him.mode, him.why ~= "" and " (" .. him.why .. ")" or ""))
	end
	if now - sent > 0.045 then
		sent = now
		buffer.writef64(packet, 0, now)
		buffer.writef32(packet, 8, him.x)
		buffer.writef32(packet, 12, him.z)
		buffer.writef32(packet, 16, him.yaw)
		where:FireAllClients(packet)
	end
end)
