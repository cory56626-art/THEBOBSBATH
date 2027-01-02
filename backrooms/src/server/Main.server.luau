--!strict
-- Runs the place: puts the rooms up, wakes people in them, moves Remainder, and ends a tape when he touches somebody.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PhysicsService = game:GetService("PhysicsService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Place = require(Shared:WaitForChild("Place"))
local Pace = require(Shared:WaitForChild("Pace"))
local Kill = require(Shared:WaitForChild("Kill"))
local Build = require(script.Parent:WaitForChild("Build"))
local Brain = require(script.Parent:WaitForChild("Brain"))
local Tapes = require(script.Parent:WaitForChild("Tapes"))
local Roam = require(script.Parent:WaitForChild("Roam"))
local Ways = require(script.Parent:WaitForChild("Ways"))
local Spots = require(script.Parent:WaitForChild("Spots"))
local Best = require(script.Parent:WaitForChild("Best"))
local Pools = require(Shared:WaitForChild("Pools"))
local Street = require(Shared:WaitForChild("Street"))
local Finds = require(Shared:WaitForChild("Finds"))
local Office = require(Shared:WaitForChild("Office"))
local Wet = require(Shared:WaitForChild("Wet"))
local Power = require(Shared:WaitForChild("Power"))
local Switch = require(script.Parent:WaitForChild("Switch"))
local Boxes = require(script.Parent:WaitForChild("Boxes"))
local Doors = require(Shared:WaitForChild("Doors"))
local Keeper = require(script.Parent:WaitForChild("Keeper"))
local Kept = require(script.Parent:WaitForChild("Kept"))
local Bottles = require(script.Parent:WaitForChild("Bottles"))
local Scenes = require(Shared:WaitForChild("Scenes"))
local Nooks = require(Shared:WaitForChild("Nooks"))
local Tall = require(Shared:WaitForChild("Tall"))
local Familiar = require(script.Parent:WaitForChild("Familiar"))
local Grip = require(Shared:WaitForChild("Grip"))
local Still = require(script.Parent:WaitForChild("Still"))
local Films = require(script.Parent:WaitForChild("Films"))
local Seats = require(script.Parent:WaitForChild("Seats"))
local Tapes_ = require(Shared:WaitForChild("Films"))

-- what the copies of people's bodies (client Limp) are made of: it goes through everything
PhysicsService:RegisterCollisionGroup("Ghost")
PhysicsService:CollisionGroupSetCollidable("Ghost", "Default", false)
PhysicsService:CollisionGroupSetCollidable("Ghost", "Ghost", false)
-- the wall over a crawl hole, and somebody on their knees (client Main): they don't touch
PhysicsService:RegisterCollisionGroup("Hatch")
PhysicsService:RegisterCollisionGroup("Low")
PhysicsService:CollisionGroupSetCollidable("Hatch", "Low", false)
PhysicsService:CollisionGroupSetCollidable("Ghost", "Low", false)
PhysicsService:CollisionGroupSetCollidable("Ghost", "Hatch", false)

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
local kept = remote("RemoteFunction", "Kept") -- your settings: what they were last time, or what they are from now on
local hello = remote("RemoteFunction", "Hello") -- you are ready; what is going on?
local note = remote("RemoteEvent", "Note") -- how the game runs on your device
local said = remote("RemoteEvent", "Said") -- what the owner or a tester has written in the chat (client Said).  And what they are told about it
local print_ = remote("RemoteEvent", "Print") -- somebody left a wet footprint
local go = remote("RemoteEvent", "Go") -- you are somewhere else all of a sudden.  And from the test menu: to this place.  Only the owner and who they let in are listened to (Spots)

local aim = remote("RemoteEvent", "Aim") -- your flashlight is on or off, how far up you look, how tired you are, whether you are on your knees, how far you lean: for what the others see of you, and he

local door = remote("RemoteEvent", "Door") -- you want this one open, or shut.  And what has happened to one: its number, its state, and who did it (0: him)

local news = remote("RemoteEvent", "News") -- somebody you know has come in, or so it says
local friendAt = remote("UnreliableRemoteEvent", "FriendAt") -- the Familiar: where it is, 20 times a second
local friendDid = remote("RemoteEvent", "FriendDid") -- what it has just started doing
local friendHas = remote("RemoteEvent", "FriendHas") -- your screen says it has reached you
local stillAt = remote("UnreliableRemoteEvent", "StillAt") -- the Still Life: where he is, 20 times a second while he moves
local stillDid = remote("RemoteEvent", "StillDid") -- what he has just started doing
local stillHas = remote("RemoteEvent", "StillHas") -- your screen says he has reached you
local noticed = remote("RemoteEvent", "Noticed") -- and that you are looking at him, close up
local films = remote("RemoteEvent", "Films") -- your tapes: what you have, what you put into the television of the office, and that you want to know
local sit = remote("RemoteEvent", "Sit") -- this chair, or up again
local wardrobe = Instance.new("Folder") -- who it looks like
wardrobe.Name = "Looks"
wardrobe.Parent = ReplicatedStorage

local rooms = Instance.new("Folder")
rooms.Name = "Rooms"
Build(rooms)
rooms.Parent = workspace
net:SetAttribute("Power", Power.text()) -- which pieces have electricity
net.Parent = ReplicatedStorage

type Life = { tape: number, awake: boolean, since: number, far: number, feet: Wet.Feet, ended: Vector3, moved: number, door: number, lit: number, looked: number, odd: number, came: number, holes: { [any]: boolean }, nook: number? }
local prints: { Wet.Print } = {} -- the ones that haven't dried, oldest first
local lives: { [Player]: Life } = {}
local random = Random.new()
local first
repeat first = Place.spot(random:NextInteger(12, Place.squares - 13), random:NextInteger(12, Place.squares - 13)) until not Place.wet(first[1], first[2])
local him = Brain.new(first[1], first[2], random:NextNumber(-3, 3), workspace:GetServerTimeNow(), random)
local roam = Roam.new(random)
local switch = Switch.new(random, workspace:GetServerTimeNow())
local keeper = Keeper.new()
local familiar = Familiar.new(random)
local still = Still.new(random, workspace:GetServerTimeNow())
roam.before = function(p: any, now: number): number return switch:before(p, now) end
repeat until Ways.warm(him.x, him.z, 0.1) -- he knows his way about where he stands before anybody is here

-- Most of the time he isn't here: he stands in the corner of the building farthest from everybody, without a sound, and nobody can get to him.
-- When somebody has had their minutes of peace he turns up not far from them, out of sight, and after a while he goes away again (Roam)
local away = true
local function hide(people: { { x: number, z: number } })
	local far, x, z = -1, him.x, him.z
	for _, i in { 13, Place.squares - 14 } do
		for _, j in { 13, Place.squares - 14 } do
			local s = Place.spot(i, j)
			-- one corner is the office, and he doesn't go in there: further and further round it until there is a spot
			local round = 9
			while Place.wet(s[1], s[2]) do
				s = Place.spot(random:NextInteger(math.max(0, i - round), math.min(Place.squares - 1, i + round)), random:NextInteger(math.max(0, j - round), math.min(Place.squares - 1, j + round)))
				round += 1
			end
			local d = math.huge
			for _, p in people do d = math.min(d, (p.x - s[1]) ^ 2 + (p.z - s[2]) ^ 2) end
			if d > far then far, x, z = d, s[1], s[2] end
		end
	end
	him.x, him.z = x, z
end

local function told()
	local at = him.mode == "catch" and him.at or him
	return { mode = him.mode, since = him.since, who = him.who, from = him.from, x = at.x, z = at.z, yaw = at.yaw, count = him.count }
end

-- the next tape: not far from where the last one ended, so you can go on with what you were looking at, but out of his sight and well away from him
local function bed(from: Vector3): Vector3
	local list = Place.around(from.X, from.Z, 50, 150)
	if #list < 5 then list = Place.around(from.X, from.Z, 50, 340) end -- in the far corner of the office there is nothing else for a long way
	local best, at = -math.huge, list[1] or first
	for _ = 1, 40 do
		local s = list[random:NextInteger(1, #list)]
		if not s or Place.wet(s[1], s[2]) then continue end
		local d = away and 190 or math.min(190, math.sqrt((s[1] - him.x) ^ 2 + (s[2] - him.z) ^ 2))
		local score = d + (not away and Place.clear(s[1], s[2], him.x, him.z) and -300 or 0) + random:NextNumber(0, 40)
		if score > best then best, at = score, s end
	end
	return Vector3.new(at[1], 3.2, at[2])
end

-- the first place you ever wake up: far from him, and where you can see somebody else if there is anybody (not right beside them while he is after them)
local function start(player: Player): Vector3
	local others = {}
	for p, life in lives do
		local root = p ~= player and life.awake and p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then table.insert(others, root.Position) end
	end
	local best, at = -math.huge, first
	local by = #others > 0 and others[random:NextInteger(1, #others)] or nil
	local calm = by and (away or (by.X - him.x) ^ 2 + (by.Z - him.z) ^ 2 > 150 * 150)
	local list = by and Place.around(by.X, by.Z, calm and 9 or 60, calm and 60 or 200) or nil
	for _ = 1, by and 200 or 40 do
		local s = list and list[random:NextInteger(1, #list)] or Place.spot(random:NextInteger(12, Place.squares - 13), random:NextInteger(12, Place.squares - 13))
		if Place.wet(s[1], s[2]) or Street.inside(s[1], s[2]) or Finds.at(s[1], s[2]) then continue end -- those are for finding
		local d = math.sqrt((s[1] - him.x) ^ 2 + (s[2] - him.z) ^ 2)
		local score = (away and 0 or math.min(d, 190)) + (Place.clear(s[1], s[2], him.x, him.z) and -100 or 0) + (by and calm and Place.clear(s[1], s[2], by.X, by.Z) and 60 or 0) - (by and math.sqrt((s[1] - by.X) ^ 2 + (s[2] - by.Z) ^ 2) or 0) + random:NextNumber(0, 20)
		if score > best then best, at = score, s end
	end
	if away then
		local people = { { x = at[1], z = at[2] } }
		for _, o in others do table.insert(people, { x = o.X, z = o.Z }) end
		hide(people)
	end
	return Vector3.new(at[1], 3.2, at[2])
end

-- everybody is R6 in here, whatever their avatar is: Roblox would make them R15.  What they look like is asked for once
local looks: { [Player]: HumanoidDescription } = {}
local aimed: { [Player]: number } = {} -- when they last said where they look
local spoke: { [Player]: number } = {} -- when they last wrote something that was kept
local function bodyOf(look: HumanoidDescription?, name: string): Model?
	local body: Model? = nil
	-- if their clothes won't come, plain grey is still better than nothing
	for _, d in { look or Instance.new("HumanoidDescription"), Instance.new("HumanoidDescription") } do
		pcall(function() body = Players:CreateHumanoidModelFromDescriptionAsync(d, Enum.HumanoidRigType.R6) end)
		if body then break end
	end
	if body then
		body.Name = name
		-- how everybody moves is worked out on each screen (Gait, client Others)
		local a = body:FindFirstChild("Animate")
		if a then a:Destroy() end
	end
	return body
end
local function R6(player: Player): Model?
	local look = looks[player]
	for _ = 1, 3 do
		if look then break end
		pcall(function() look = Players:GetHumanoidDescriptionFromUserIdAsync(math.max(1, player.UserId)) end)
		if not look then task.wait(0.5) end
	end
	if look then looks[player] = look end
	return bodyOf(look, player.Name)
end

local function wake(player: Player)
	local life = lives[player]
	if not life then return end
	life.awake = false
	-- whoever you were with doesn't come along to the next tape
	if life.tape > 0 and familiar.who == player.UserId then familiar:gone(workspace:GetServerTimeNow()) end
	local body = R6(player)
	if not lives[player] then
		if body then body:Destroy() end
		return
	end
	local human = body and body:FindFirstChildOfClass("Humanoid")
	if not body or not human then return end
	human.WalkSpeed = Pace.walk
	human.JumpHeight = 0
	human.UseJumpPower = false
	human.BreakJointsOnDeath = false
	human.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	human.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	local spot = if life.tape == 0 then start(player) else bed(life.ended)
	body:PivotTo(CFrame.new(spot) * CFrame.Angles(0, random:NextNumber(-3, 3), 0))
	local old = player.Character
	player.Character = body
	body.Parent = workspace
	-- your own device moves you, not the server
	pcall(function() (body.PrimaryPart :: BasePart):SetNetworkOwner(player) end)
	if old then old:Destroy() end
	life.tape += 1
	life.since = workspace:GetServerTimeNow()
	life.awake = true
	if life.tape == 1 then
		local quiet = random:NextNumber(Roam.QUIETEST, Roam.QUIET)
		roam:spare(player.UserId, life.since + quiet)
		Tapes.write(player, string.format("woke up, %s; nothing comes for %.0f s", away and "he isn't here" or string.format("he is %.0f studs away", math.sqrt((spot.X - him.x) ^ 2 + (spot.Z - him.z) ^ 2)), quiet))
	end
	life.feet = Wet.new()
	woke:FireClient(player, life.tape, spot)
end

local function joined(player: Player)
	if lives[player] then return end
	lives[player] = { tape = 0, awake = false, since = 0, far = 0, feet = Wet.new(), ended = Vector3.zero, moved = 0, door = 0, lit = 1, looked = 0, odd = 0, came = workspace:GetServerTimeNow(), holes = {} }
	Tapes.open(player)
	Best.open(player)
	Kept.open(player)
	Films.open(player)
	wake(player)
end
Players.PlayerAdded:Connect(joined)
for _, p in Players:GetPlayers() do task.spawn(joined, p) end
Players.PlayerRemoving:Connect(function(p)
	local life = lives[p]
	if life then Tapes.write(p, away and "left, he wasn't here" or string.format("left, he was %.0f studs away (%s)", life.far, him.mode)) end
	lives[p] = nil
	switch:forget(p.UserId)
	keeper:forget(p.UserId)
	looks[p] = nil
	aimed[p] = nil
	spoke[p] = nil
	Best.close(p)
	Kept.close(p)
	Films.close(p)
	Seats.up(p)
	Tapes.close(p)
end)

-- the chat of the owner and the testers, for the notes
said.OnServerEvent:Connect(function(player: Player, text: unknown)
	local now = os.clock()
	if type(text) ~= "string" or not Spots.keeps(player) or now - (spoke[player] or 0) < 0.3 then return end
	spoke[player] = now
	Tapes.write(player, "said: " .. string.sub(text, 1, 200))
end)
for word, on in { ["/nolog"] = true, ["/log"] = false } do
	local c = Instance.new("TextChatCommand")
	c.Name, c.PrimaryAlias = on and "NoLog" or "Log", word
	c.Triggered:Connect(function(from: TextSource)
		local player = Players:GetPlayerByUserId(from.UserId)
		if not player or not Spots.may(player) then return end
		said:FireClient(player, on and "Your chat isn't saved any more. /log turns it back on." or "Your chat is saved again.")
		Spots.hush(player, on)
	end)
	c.Parent = game:GetService("TextChatService")
end

-- THE FAMILIAR.  guest: who it will look like, and when the next one comes
local guest = { due = workspace:GetServerTimeNow() + Familiar.FIRST, busy = false, ready = nil :: { who: Player, name: string?, id: number, till: number }?, name = nil :: string?, soon = false, look = "", try = 0, near = 0 }
local function friendTold(): any
	return { mode = familiar.mode, since = familiar.since, who = familiar.who, count = familiar.count, look = guest.look, x = familiar.x, z = familiar.z, yaw = familiar.yaw, at = familiar.at }
end

local function stillTold(): any
	return { mode = still.mode, since = still.since, who = still.who, count = still.count, from = still.from, x = still.x, z = still.z, yaw = still.yaw, at = still.at }
end

kept.OnServerInvoke = function(player: Player, wishes: unknown): any
	if wishes == nil then return Kept.of(player) end
	Kept.set(player, wishes, os.clock())
	return nil
end
hello.OnServerInvoke = function(player: Player)
	local life = lives[player]
	local names = Spots.names(player)
	if names then
		local boss = Spots.owner(player)
		Tapes.write(player, boss and "this is the owner" or "this is a tester")
		if not boss and Spots.keeps(player) then said:FireClient(player, "You are a tester: what you write in this chat is saved with the game's notes, so the owner can read it later. Write /nolog to turn that off.") end
	end
	return told(), life and life.tape or 1, names, Best.of(player), Doors.text(), friendTold(), stillTold(), names and Spots.kinds() or nil
end

local function rootOf(player: Player): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function over(player: Player, life: Life, by: string)
	life.awake = false
	Seats.up(player)
	Films.caught(player, by, workspace:GetServerTimeNow())
	Tapes.write(player, string.format("caught after %.0f s", workspace:GetServerTimeNow() - life.since))
	Best.ended(player, workspace:GetServerTimeNow() - life.since)
	local root, body = rootOf(player), player.Character
	if root then root.Anchored, life.ended = true, root.Position end
	if body then
		for _, d in body:GetDescendants() do
			if d:IsA("BasePart") then d.CanCollide = false end
		end
	end
end
-- the end of a tape (Kill).  Every screen shows it by itself; the server only keeps the time
local function taken(player: Player)
	local life = lives[player]
	if not life then return end
	over(player, life, "him")
	local since = him.since
	task.delay(math.max(0, since + Kill.DONE - workspace:GetServerTimeNow()), function()
		if lives[player] then wake(player) end
	end)
end

-- THE FAMILIAR
-- somebody they know who isn't here: what that friend looks like, and their name.  Without one, somebody who is here (and nobody has joined)
local function friendOf(player: Player): (HumanoidDescription?, string?, number)
	local found: { any } = {}
	pcall(function()
		local pages = Players:GetFriendsAsync(math.max(1, player.UserId))
		for _ = 1, 4 do
			for _, f in pages:GetCurrentPage() do
				if not Players:GetPlayerByUserId(f.Id) then table.insert(found, f) end
			end
			if pages.IsFinished then break end
			pages:AdvanceToNextPageAsync()
		end
	end)
	for _ = 1, math.min(3, #found) do
		local f = found[random:NextInteger(1, #found)]
		local look: HumanoidDescription? = nil
		pcall(function() look = Players:GetHumanoidDescriptionFromUserIdAsync(f.Id) end)
		if look then return look, f.DisplayName, f.Id end
	end
	local others = {}
	for p in lives do if p ~= player and looks[p] then table.insert(others, p) end end
	return looks[#others > 0 and others[random:NextInteger(1, #others)] or player], nil, 0
end
-- what it finds near it to do something with: a bottle that is still there, and the breaker where there is no electricity
familiar.things = function(x: number, z: number): { Familiar.Thing }
	local out: { Familiar.Thing } = {}
	local k = Power.at(x, z)
	local box = Power.out(k) and Power.box(k) or nil
	if box then table.insert(out, { what = "breaker", x = box.x + box.nx * 2.6, z = box.z + box.nz * 2.6, yaw = math.atan2(box.nx, box.nz), pitch = 0.05, of = k }) end
	for _, b in Bottles.all do
		if b.gone or (b.x - x) ^ 2 + (b.z - z) ^ 2 > 50 * 50 then continue end
		local sx, sz, yaw, pitch = Bottles.stand(b)
		if sx then table.insert(out, { what = "drink", x = sx, z = sz, yaw = yaw, pitch = pitch, of = b }) end
	end
	return out
end
local function invite(player: Player)
	if guest.busy or guest.ready then return end
	guest.busy = true
	task.spawn(function()
		local look, name, id = friendOf(player)
		local body = bodyOf(look, "Look")
		guest.busy = false
		if not body or not lives[player] then
			if body then body:Destroy() end
			guest.due = workspace:GetServerTimeNow() + 60
			return
		end
		wardrobe:ClearAllChildren()
		guest.look = "Look" .. familiar.count
		body.Name = guest.look
		body.Parent = wardrobe
		-- their clothes get a few seconds to reach everybody
		guest.ready = { who = player, name = name, id = id, till = workspace:GetServerTimeNow() + 90 }
		guest.try = workspace:GetServerTimeNow() + 4
	end)
end
-- it has reached somebody
local function had(player: Player, life: Life, x: number, z: number, yaw: number)
	local p, now = (rootOf(player) :: BasePart).Position, workspace:GetServerTimeNow()
	familiar:catch({ id = player.UserId, x = p.X, z = p.Z }, x, z, yaw, now)
	over(player, life, "friend")
	roam:spare(player.UserId, now + Tall.DONE + random:NextNumber(Roam.AFTER[1], Roam.AFTER[2]))
	task.delay(Tall.DONE, function()
		if lives[player] then wake(player) end
	end)
end
friendHas.OnServerEvent:Connect(function(player: Player, x: unknown, z: unknown, yaw: unknown)
	local life, root = lives[player], rootOf(player)
	if not life or not life.awake or not root or familiar.mode ~= "chase" or familiar.who ~= player.UserId then return end
	local p = root.Position
	if Place.nook(p.X, p.Z) then return end -- it can't get in there
	if (p.X - familiar.x) ^ 2 + (p.Z - familiar.z) ^ 2 > 11 * 11 then return end
	local fx, fz, fyaw = Tall.spot(p.X, p.Z, familiar.x, familiar.z)
	if type(x) == "number" and type(z) == "number" and type(yaw) == "number" then
		local d = math.sqrt((x - p.X) ^ 2 + (z - p.Z) ^ 2)
		if d == d and d < Tall.STAND + 3 and yaw == yaw and math.abs(yaw) < 100 and Place.clear(p.X, p.Z, x, z) then fx, fz, fyaw = x, z, yaw end
	end
	had(player, life, fx, fz, fyaw)
end)
local friendCount, friendSent = familiar.count, 0
local friendPacket = buffer.create(25)
-- once a frame.  by: whose number that is
local function friends(now: number, dt: number, people: { any }, by: { [number]: Player })
	if familiar.mode == "none" then
		local r = guest.ready
		if r then
			if now > r.till or not lives[r.who] then
				guest.ready, guest.due = nil, now + 60
			elseif now > guest.try and away and not roam.cued then
				guest.try = now + 1
				for _, p in people do
					if p.id == r.who.UserId and familiar:come(now, p, people) then
						guest.ready, guest.name = nil, r.name
						if guest.soon then familiar.patience, guest.soon = 4, false end
						Tapes.write(r.who, "the Familiar comes, looking like " .. (r.name and "a friend" or "somebody who is here"))
						-- Roblox tells nobody but their friends
						if r.name then news:FireClient(r.who, r.name, r.id) end
					end
				end
			end
		elseif not guest.busy and now > guest.due and away and not roam.cued then
			local list = {}
			for _, p in people do
				local life = lives[by[p.id]]
				if life and now - life.came > Familiar.FIRST and not Familiar.off(p.x, p.z) then table.insert(list, by[p.id]) end
			end
			guest.due = now + 5
			if #list > 0 then invite(list[random:NextInteger(1, #list)]) end
		end
	else
		familiar:update(now, dt, people, not away and { x = him.x, z = him.z, after = him.mode == "run" and him.who or 0 } or nil)
		for _, h in familiar.used do
			if h.what == "drink" and Bottles.take(h.of, now) then
				familiar.wind = Pace.fresh()
				Tapes.all("the Familiar drank Almond Water")
			elseif h.what == "breaker" and switch:fix(h.of, now) then
				Tapes.all("the Familiar threw a breaker")
			end
		end
		table.clear(familiar.used)
		-- a screen that says nothing
		local t = familiar.mode == "chase" and by[familiar.who]
		local root = t and rootOf(t)
		local close = root and (root.Position.X - familiar.x) ^ 2 + (root.Position.Z - familiar.z) ^ 2 < 2.4 * 2.4 and not Place.nook(root.Position.X, root.Position.Z)
		guest.near = close and guest.near + dt or 0
		if t and guest.near > 0.45 and lives[t].awake then
			local p = (root :: BasePart).Position
			had(t, lives[t], Tall.spot(p.X, p.Z, familiar.x, familiar.z))
		end
	end
	-- never both of them after somebody at once.  While it only pretends he may come: then it runs with you
	roam.hold = familiar.mode ~= "none" and familiar.mode ~= "here"
	if familiar.count ~= friendCount then
		friendCount = familiar.count
		friendDid:FireAllClients(friendTold())
		Tapes.all("the Familiar: " .. familiar.mode)
		if familiar.mode == "leave" and by[familiar.who] then
			-- some peace after that
			roam:spare(familiar.who, math.max(roam.due[familiar.who] or 0, now + random:NextNumber(Roam.NOTHING[1], Roam.NOTHING[2])))
		elseif familiar.mode == "none" then
			if familiar.shut then
				-- it isn't outside your crawl space any more
				familiar.shut = nil
				Tapes.all(string.format("the Familiar is gone, %.0f s after somebody crawled in", familiar.hid))
				roam:spare(familiar.who, math.max(roam.due[familiar.who] or 0, now + random:NextNumber(Roam.AFTER[1], Roam.AFTER[2])))
			end
			guest.name, guest.due = nil, now + random:NextNumber(Familiar.AGAIN[1], Familiar.AGAIN[2])
		end
	end
	if familiar.mode ~= "none" and familiar.mode ~= "catch" and now - friendSent > 0.045 then
		friendSent = now
		buffer.writef64(friendPacket, 0, now)
		buffer.writef32(friendPacket, 8, familiar.x)
		buffer.writef32(friendPacket, 12, familiar.z)
		buffer.writef32(friendPacket, 16, familiar.yaw)
		buffer.writef32(friendPacket, 20, familiar.pitch)
		buffer.writeu8(friendPacket, 24, (familiar.low and 1 or 0) + (familiar.torch and 2 or 0) + 4 * math.round(familiar.wind.tired * 3))
		friendAt:FireAllClients(friendPacket)
	end
end

-- THE STILL LIFE has reached somebody.  x, z, yaw: where he stands for it
local function grabbed(player: Player, life: Life, x: number, z: number, yaw: number)
	local p, now = (rootOf(player) :: BasePart).Position, workspace:GetServerTimeNow()
	still:catch({ id = player.UserId, x = p.X, z = p.Z }, x, z, yaw, now)
	over(player, life, "still")
	roam:spare(player.UserId, now + Grip.DONE + random:NextNumber(Roam.AFTER[1], Roam.AFTER[2]))
	task.delay(Grip.DONE, function()
		if lives[player] then wake(player) end
	end)
end
stillHas.OnServerEvent:Connect(function(player: Player, x: unknown, z: unknown, yaw: unknown)
	local life, root = lives[player], rootOf(player)
	if not life or not life.awake or not root or still.mode ~= "run" then return end
	local p = root.Position
	-- believe the screen, within reason
	if Place.nook(p.X, p.Z) or (p.X - still.x) ^ 2 + (p.Z - still.z) ^ 2 > 12 * 12 then return end
	local sx, sz, face = Grip.spot(p.X, p.Z, still.x, still.z)
	if type(x) == "number" and type(z) == "number" and type(yaw) == "number" then
		local d = math.sqrt((x - p.X) ^ 2 + (z - p.Z) ^ 2)
		if d == d and d < Grip.STAND + 3 and yaw == yaw and math.abs(yaw) < 100 and Place.clear(p.X, p.Z, x, z) then sx, sz, face = x, z, yaw end
	end
	grabbed(player, life, sx, sz, face)
end)
local crowd: { any } = {} -- everybody who is awake, this frame
noticed.OnServerEvent:Connect(function(player: Player)
	local life = lives[player]
	if life and life.awake and still:noticed(player.UserId, workspace:GetServerTimeNow(), crowd) then Tapes.write(player, "zoomed in on the Still Life") end
end)
local stillCount, stillSent, stillNear = still.count, 0, 0
local stillPacket = buffer.create(20)
-- once a frame
local function figure(now: number, dt: number, people: { any }, by: { [number]: Player })
	crowd = people
	still:update(now, dt, people)
	-- a screen that says nothing
	local t = still.mode == "run" and by[still.who]
	local root = t and rootOf(t)
	local close = root and (root.Position.X - still.x) ^ 2 + (root.Position.Z - still.z) ^ 2 < 2.4 * 2.4 and not Place.nook(root.Position.X, root.Position.Z)
	stillNear = close and stillNear + dt or 0
	if t and stillNear > 0.45 and lives[t].awake then
		stillNear = 0
		local p = (root :: BasePart).Position
		grabbed(t, lives[t], Grip.spot(p.X, p.Z, still.x, still.z))
	end
	if still.count ~= stillCount then
		stillCount = still.count
		stillDid:FireAllClients(stillTold())
		if still.why ~= "stands somewhere else" then
			local who = by[still.who]
			if who and still.mode ~= "stand" then
				local p = (rootOf(who) :: BasePart).Position
				Tapes.write(who, string.format("the Still Life: %s (%s), %.0f studs away", still.mode, still.why, math.sqrt((p.X - still.x) ^ 2 + (p.Z - still.z) ^ 2)))
			end
		end
	end
	if still.mode ~= "stand" and still.mode ~= "catch" and now - stillSent > 0.045 then
		stillSent = now
		buffer.writef64(stillPacket, 0, now)
		buffer.writef32(stillPacket, 8, still.x)
		buffer.writef32(stillPacket, 12, still.z)
		buffer.writef32(stillPacket, 16, still.yaw)
		stillAt:FireAllClients(stillPacket)
	end
end

touch.OnServerEvent:Connect(function(player: Player, x: unknown, z: unknown, yaw: unknown)
	local life, root = lives[player], rootOf(player)
	if not life or not life.awake or not root or him.mode ~= "run" then return end
	local p = root.Position
	-- believe the screen, within reason
	if Place.wet(p.X, p.Z) or Place.nook(p.X, p.Z) then return end
	if (p.X - him.x) ^ 2 + (p.Z - him.z) ^ 2 > 11 * 11 then return end
	local fx, fz, fyaw = Place.face(p.X, p.Z, him.x, him.z, him.yaw)
	if type(x) == "number" and type(z) == "number" and type(yaw) == "number" then
		local d = math.sqrt((x - p.X) ^ 2 + (z - p.Z) ^ 2)
		if d == d and d < Place.FACE + 3 and yaw == yaw and math.abs(yaw) < 100 and Place.clear(p.X, p.Z, x, z) then fx, fz, fyaw = x, z, yaw end
	end
	him:catch(player.UserId, fx, fz, fyaw, workspace:GetServerTimeNow())
end)

Boxes.build(rooms, function(player: Player, k: number)
	local life, root, b = lives[player], rootOf(player), Power.box(k)
	if not life or not life.awake or not root or not b or (root.Position.X - b.x) ^ 2 + (root.Position.Z - b.z) ^ 2 > 14 * 14 then return end
	if not Place.clear(root.Position.X, root.Position.Z, b.x + b.nx * 0.7, b.z + b.nz * 0.7) then return end -- not through the wall
	if switch:fix(k, workspace:GetServerTimeNow()) then Tapes.write(player, "threw a breaker") end
end)

local drink = remote("RemoteEvent", "Drink") -- you have drunk a bottle of Almond Water
Bottles.build(rooms, function(player: Player, b: any): boolean
	local life, root = lives[player], rootOf(player)
	return life ~= nil and life.awake and root ~= nil and Bottles.near(b, root.Position.X, root.Position.Z)
end, function(player: Player)
	drink:FireClient(player)
	Tapes.write(player, "drank Almond Water")
end)

door.OnServerEvent:Connect(function(player: Player, id: unknown)
	local life, root = lives[player], rootOf(player)
	if not life or not life.awake or not root then return end
	local all = { { x = him.x, z = him.z } }
	for p, l in lives do
		local r = p ~= player and l.awake and rootOf(p)
		if r then table.insert(all, { x = r.Position.X, z = r.Position.Z }) end
	end
	local done, tried = keeper:ask(player.UserId, root.Position.X, root.Position.Z, id, workspace:GetServerTimeNow(), all)
	if tried then
		-- it is locked.  The others hear the handle
		for p in lives do if p ~= player then door:FireClient(p, id, Doors.TRIED, player.UserId) end end
		Tapes.write(player, "pulled at a locked door")
	elseif not done then
		-- your screen may already show it the other way
		local d = type(id) == "number" and Doors.get(id) or nil
		if d then door:FireClient(player, id, d.state, -1) end
	end
end)

-- to another place in the building, all of a sudden.  why: "fell", "door", or nothing for the test menu
local function send(player: Player, life: Life, at: Vector3, yaw: number?, why: string?)
	local body = player.Character
	if not body or not rootOf(player) then return end
	Seats.up(player, rootOf(player))
	life.moved = workspace:GetServerTimeNow()
	body:PivotTo(CFrame.new(at) * CFrame.Angles(0, yaw or 0, 0))
	go:FireClient(player, yaw, why)
end
-- the holes in the floor and the green light: where they take you
local function gone(player: Player, life: Life, p: Vector3, now: number)
	if now - life.moved < 2 then return end -- your own device may not have heard of it yet
	if Finds.fell(p.X, p.Y, p.Z) then
		local u = Finds.green.under
		send(player, life, Vector3.new(u[1], 3.2, u[2]), u[3], "fell")
		Tapes.write(player, "fell into one of the pits")
	elseif p.Y > 0 and Finds.through(p.X, p.Z) then
		-- never the same place twice in a row
		life.door = (life.door + random:NextInteger(1, #Spots.beyond - 1) - 1) % #Spots.beyond + 1
		local s = Spots.beyond[life.door]
		send(player, life, Vector3.new(s.x or 0, 3.2, s.z or 0), s.yaw, "door")
		Tapes.write(player, "through the green light: " .. s.name)
	end
end

go.OnServerEvent:Connect(function(player: Player, which: unknown)
	if not Spots.may(player) then return end
	if typeof(which) == "Instance" then
		-- to somebody else who is here
		local to, life = which :: Player, lives[player]
		local other, at = lives[to], lives[to] and to ~= player and rootOf(to)
		if not life or not life.awake or not rootOf(player) or not other or not other.awake or not at then return end
		local p = (at :: BasePart).Position
		if p.Y < -4 then return end -- they are falling into one of the pits
		local x, z, yaw = Spots.beside(p.X, p.Z)
		if not x then return end
		Tapes.write(player, "test menu: to another player")
		send(player, life, Vector3.new(x, 3.2, z), yaw)
		return
	end
	if type(which) ~= "number" then return end
	local life, spot, body = lives[player], Spots.list[which], player.Character
	if not life or not life.awake or not spot or not body or not rootOf(player) then return end
	Tapes.write(player, "test menu: " .. spot.name)
	if spot.dark then
		local now, p = workspace:GetServerTimeNow(), (rootOf(player) :: BasePart).Position
		if spot.dark == "here" then switch:area(p.X, p.Z, now, 60) else switch:everywhere(now) end
		return
	end
	if spot.odd then
		-- all sixteen of them, one after the other
		life.odd = life.odd % #Scenes.list + 1
		for _, s in Scenes.at do
			if s.name == Scenes.list[life.odd].name then
				local x, z = 5, 5
				for _ = 1, s.turn do x, z = -z, x end
				send(player, life, Vector3.new(s.x + x, 3.2, s.z + z), math.atan2(x, z))
				break
			end
		end
		return
	end
	if spot.tapes then
		Films.give(player, workspace:GetServerTimeNow())
		return
	end
	if spot.nook then
		-- the nearest one you haven't been sent to yet
		local p, best, pick = (rootOf(player) :: BasePart).Position, math.huge, nil
		for _, b in Nooks.all do
			local d = (b.door_[1] - p.X) ^ 2 + (b.door_[2] - p.Z) ^ 2
			if d < best and d > 20 * 20 and not life.holes[b] then best, pick = d, b end
		end
		if not pick then table.clear(life.holes) return end
		life.holes[pick] = true
		local d = pick.door_
		send(player, life, Vector3.new(d[1] + d[3] * 9, 3.2, d[2] + d[4] * 9), math.atan2(d[3], d[4]))
		return
	end
	if spot.friend then
		local now = workspace:GetServerTimeNow()
		if spot.turns and familiar.mode == "here" and familiar.who == player.UserId then
			familiar.patience, familiar.feared = math.min(familiar.patience, -25), -math.huge
			return
		end
		guest.soon = spot.turns == true
		if familiar.mode ~= "none" then familiar:gone(now) end
		if not away then
			away = true
			switch:over()
			roam:over(now)
			him:gone(him.x, him.z, now)
		end
		invite(player)
		return
	end
	if spot.still then
		-- he stands at the far end of a long hallway, and you at the other end of it
		local now = workspace:GetServerTimeNow()
		local x, z, yaw = still:show(now)
		send(player, life, Vector3.new(x, 3.2, z), yaw)
		if spot.comes then task.delay(2.5, function() if lives[player] and life.awake and still.mode == "stand" then still:wake(player.UserId, workspace:GetServerTimeNow(), "test menu") end end) end
		return
	end
	if spot.him then
		-- no waiting for him this once
		if familiar.mode ~= "here" then familiar:gone(workspace:GetServerTimeNow()) end
		roam:spare(player.UserId, workspace:GetServerTimeNow())
		return
	end
	send(player, life, spot.x and spot.z and Vector3.new(spot.x, 3.2, spot.z) or start(player), spot.yaw)
end)

-- YOUR TAPES
local asked_: { [Player]: number } = {} -- when they last wanted something from their tapes, or a chair
local function often(player: Player): boolean
	local t = os.clock()
	if t - (asked_[player] or 0) < 0.15 then return true end
	asked_[player] = t
	return false
end
Players.PlayerRemoving:Connect(function(p) asked_[p] = nil end)
Films.tell = function(player: Player, full: string?)
	films:FireClient(player, Films.book(player), full)
	if full then Tapes.write(player, "has a whole tape of " .. Tapes_.facts[full].name) end
end
films.OnServerEvent:Connect(function(player: Player, what: unknown, kind: unknown)
	local life, root = lives[player], rootOf(player)
	if not life or often(player) then return end
	if what == "look" then
		films:FireClient(player, Films.book(player))
	elseif what == "play" and life.awake and root then
		if Films.play(player, kind, root.Position.X, root.Position.Z, Seats.of(player) ~= nil, workspace:GetServerTimeNow() + 0.35) then Tapes.write(player, "plays the tape of " .. Tapes_.facts[kind :: string].name) end
	elseif what == "stop" and Films.on and Films.on.who == player then
		Films.stop("")
	end
end)
sit.OnServerEvent:Connect(function(player: Player, k: unknown)
	local life, root = lives[player], rootOf(player)
	if not life or not life.awake or not root or often(player) then return end
	if k == 0 then Seats.up(player, root) elseif Seats.sit(player, root, k) then Tapes.write(player, "sat down in front of the television") end
end)
-- what is here to be filmed.  The Familiar is somebody you know until it shows what it is, and nobody is told before that
local seen, seenAt, turned = {} :: { [string]: Films.Thing }, 0, false
local function filming(now: number, people: { any }, by: { [number]: Player })
	if now - seenAt < 0.2 or not Tapes_.ready then return end
	local dt = math.min(0.5, now - seenAt)
	seenAt = now
	table.clear(seen)
	if not away and him.mode ~= "catch" then seen.him = { x = him.x, z = him.z, high = 6.5, after = him.mode == "run" and him.who or nil } end
	if still.mode ~= "catch" then seen.still = { x = still.x, z = still.z, high = 5, after = still.mode == "run" and still.who or nil } end
	local m = familiar.mode
	if m == "none" then turned = false
	elseif m == "turn" or m == "chase" then
		if not turned then Films.shown("friend", now) end
		turned = true
	end
	if m ~= "none" and m ~= "catch" then seen.friend = { x = familiar.x, z = familiar.z, high = turned and 5.5 or 4, after = (m == "turn" or m == "chase") and familiar.who or nil } end
	Films.roll(people, by, seen, { friend = not turned }, dt, now)
end

note.OnServerEvent:Connect(function(player: Player, text: unknown)
	if type(text) == "string" then Tapes.write(player, string.sub(text, 1, 200)) end
end)

aim.OnServerEvent:Connect(function(player: Player, on: unknown, pitch: unknown, tired: unknown, low: unknown, lean: unknown)
	local body, t = player.Character, os.clock()
	if not body or type(on) ~= "boolean" or type(pitch) ~= "number" or type(tired) ~= "number" or pitch ~= pitch or tired ~= tired or type(lean) ~= "number" or lean ~= lean then return end
	if on == body:GetAttribute("Light") and (low == true) == body:GetAttribute("Low") and t - (aimed[player] or 0) < 0.1 then return end
	aimed[player] = t
	body:SetAttribute("Light", on)
	body:SetAttribute("Pitch", math.clamp(pitch, -1.5, 1.5))
	body:SetAttribute("Tired", math.clamp(tired, 0, 1))
	body:SetAttribute("Low", low == true)
	body:SetAttribute("Lean", math.clamp(lean, -1, 1))
end)

local count, sent, studied, powered = him.count, 0, false, Power.version
local beat = workspace:GetServerTimeNow()
local packet = buffer.create(20)
RunService.Heartbeat:Connect(function()
	local now = workspace:GetServerTimeNow()
	local people = {}
	local by = {}
	local dt = now - beat
	beat = now
	while prints[1] and Wet.shows(prints[1], now) <= 0 do table.remove(prints, 1) end
	for player, life in lives do
		local root = rootOf(player)
		if life.awake and root then
			gone(player, life, root.Position, now)
			local p = Wet.step(life.feet, now, dt, root.Position.X, root.Position.Z, Pools.floor(root.Position.X, root.Position.Z))
			if p then
				table.insert(prints, p)
				print_:FireAllClients(p)
			end
		end
		-- a few seconds to look around before he can find you
		if life.awake and root and now - life.since > 4 then
			local p, v = root.Position, root.AssemblyLinearVelocity
			if now > life.looked then life.looked, life.lit = now + 0.2, Power.level(p.X, p.Z) end
			local nook = Place.nook(p.X, p.Z)
			if nook and not life.nook then
				life.nook = now
				Tapes.write(player, "crawled into a crawl space")
			elseif not nook and life.nook then
				Tapes.write(player, string.format("out of it again after %.0f s", now - life.nook))
				life.nook = nil
			end
			table.insert(people, { lit = life.lit, torch = (player.Character :: Model):GetAttribute("Light") == true, low = (player.Character :: Model):GetAttribute("Low") == true, id = player.UserId, x = p.X, z = p.Z, speed = math.sqrt(v.X * v.X + v.Z * v.Z), vx = v.X, vz = v.Z, wet = Place.wet(p.X, p.Z), nook = nook, office = Office.inside(p.X, p.Z), yaw = math.atan2(-root.CFrame.LookVector.X, -root.CFrame.LookVector.Z), tired = (player.Character :: Model):GetAttribute("Tired") or 0, pitch = (player.Character :: Model):GetAttribute("Pitch") or 0 })
			by[player.UserId] = player
			life.far = math.sqrt((p.X - him.x) ^ 2 + (p.Z - him.z) ^ 2)
		end
	end
	if not studied then studied = Ways.study(0.004) end
	switch:step(now, people)
	if Power.version ~= powered then
		powered = Power.version
		net:SetAttribute("Power", Power.text())
		Boxes.show()
	end
	for _, line in switch.news do Tapes.all(line) end
	table.clear(switch.news)
	if next(lives) == nil then
		if not away then
			-- everybody has gone, and so has he
			local was = him.count
			him = Brain.new(him.x, him.z, him.yaw, now, random)
			him.count, away = was + 1, true
		end
		familiar:gone(now)
		friendCount, guest.ready, guest.name, guest.due, roam.hold = familiar.count, nil, nil, now + Familiar.FIRST, false
		him.last = now
		if still.mode ~= "stand" then
			local was = still.count
			still = Still.new(random, now)
			still.count, stillCount = was + 1, was + 1
		end
		return
	end
	if away then
		him.last = now
		-- he keeps away from whoever walks towards that corner
		for _, p in people do
			if (p.x - him.x) ^ 2 + (p.z - him.z) ^ 2 < 260 * 260 then hide(people) break end
		end
	else
		him.prints = prints
		him:update(now, people)
	end
	if roam:step(him, now, people, 0.0015) then
		away = true
		switch:over()
		hide(people)
		him:gone(him.x, him.z, now)
	end
	friends(now, dt, people, by)
	figure(now, dt, people, by)
	filming(now, people, by)
	for _, who in Films.step(now, dt, people, by) do
		films:FireClient(who, Films.book(who), nil, true)
		Tapes.write(who, "has watched all of it")
	end
	if net:GetAttribute("Film") ~= Films.said then net:SetAttribute("Film", Films.said) end
	if him.count ~= count then
		count = him.count
		if away and him.mode ~= "stand" then
			away = false
			for _, p in people do Tapes.write(by[p.id], string.format("he is here now, %.0f studs away", math.sqrt((p.x - him.x) ^ 2 + (p.z - him.z) ^ 2))) end
		end
		if him.mode == "catch" and by[him.who] then taken(by[him.who]) end
		mode:FireAllClients(told())
		Tapes.all(string.format("he: %s%s", him.mode, him.why ~= "" and " (" .. him.why .. ")" or ""))
	end
	for _, n in keeper:news(now) do
		door:FireAllClients(n.id, n.state, n.by)
		if n.by == 0 and math.abs(n.state) == Doors.GONE then Tapes.all("he went through a door") end
	end
	keeper:mend(now, people)
	Kept.step(os.clock())
	Bottles.step(now, people)
	if now - sent > 0.045 then
		sent = now
		buffer.writef64(packet, 0, now)
		buffer.writef32(packet, 8, him.x)
		buffer.writef32(packet, 12, him.z)
		buffer.writef32(packet, 16, him.yaw)
		where:FireAllClients(packet)
	end
end)
