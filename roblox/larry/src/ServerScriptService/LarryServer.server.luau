-- Wires Raise a Larry to the world: remotes, players and saves, the game loops, day and night.

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local G = require(script.Parent:WaitForChild("LarryGame"))

local remotes = Instance.new("Folder")
remotes.Name = "LarryRemotes"
local function remote(name: string): RemoteEvent
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = remotes
	return r
end
local Click = remote("Click")
local Pet = remote("Pet")
local Feed = remote("Feed")
local Buy = remote("Buy")
local Clean = remote("Clean")
local Scoop = remote("Scoop")
local Door = remote("Door")
local ReadNote = remote("ReadNote")
local Notify = remote("Notify")
local Fx = remote("Fx")
local Tell = remote("Tell") -- one player's UI moments (a secret found, the basement, the ledger)
local Act = remote("Act") -- (name, ...) everything else: bills, stove, plant, mice, Gerald, door, couch, basement

G.notify = function(player, text, sound)
	if G.isPlayer(player) then
		Notify:FireClient(player, text, sound)
	end
end
G.fx = function(kind, ...)
	Fx:FireAllClients(kind, ...)
end
G.tell = function(player, kind, ...)
	if G.isPlayer(player) then
		Tell:FireClient(player, kind, ...)
	end
end
G.night = function()
	local h = Lighting.ClockTime
	return h < 5.5 or h > 19.5
end

remotes.Parent = ReplicatedStorage
G.init()

Players.PlayerAdded:Connect(function(player)
	G.addPlayer(player)
end)
for _, p in Players:GetPlayers() do
	task.spawn(G.addPlayer, p)
end
Players.PlayerRemoving:Connect(function(player)
	G.removePlayer(player)
end)

local last: { [Player]: { [string]: number } } = {}
local function throttle(player: Player, what: string, gap: number): boolean
	local t = os.clock()
	local l = last[player] or {}
	last[player] = l
	if t - (l[what] or -100) < gap then
		return false
	end
	l[what] = t
	return true
end
Players.PlayerRemoving:Connect(function(p)
	last[p] = nil
end)

Click.OnServerEvent:Connect(function(player)
	G.click(player)
end)
Pet.OnServerEvent:Connect(function(player)
	if throttle(player, "pet", 0.5) then
		G.pet(player)
	end
end)
Feed.OnServerEvent:Connect(function(player, name)
	if type(name) == "string" and throttle(player, "feed", 0.3) then
		G.feed(player, name)
	end
end)
Buy.OnServerEvent:Connect(function(player, name)
	if type(name) == "string" and throttle(player, "buy", 0.25) then
		G.buy(player, name)
	end
end)
Clean.OnServerEvent:Connect(function(player, mess)
	if typeof(mess) == "Instance" and throttle(player, "clean", 0.15) then
		G.cleanMess(player, mess)
	end
end)
Scoop.OnServerEvent:Connect(function(player)
	if throttle(player, "scoop", 0.5) then
		G.scoop(player)
	end
end)
Door.OnServerEvent:Connect(function(player)
	G.tryDoor(player)
end)
ReadNote.OnServerEvent:Connect(function(player)
	if throttle(player, "note", 1) then
		G.readNote(player)
	end
end)

local acts = {
	bill = function(player, part)
		return G.tapBill(player, part)
	end,
	cook = function(player, list)
		return type(list) == "table" and G.cook(player, list)
	end,
	water = function(player)
		return G.water(player)
	end,
	fertilize = function(player)
		return G.fertilize(player)
	end,
	mouse = function(player, m)
		return typeof(m) == "Instance" and G.catchMouse(player, m)
	end,
	shoo = function(player)
		return G.shoo(player)
	end,
	letIn = function(player)
		return G.letIn(player)
	end,
	package = function(player)
		return G.openPackage(player)
	end,
	search = function(player)
		return G.search(player)
	end,
	upstairs = function(player)
		return G.leaveBasement(player)
	end,
	ledger = function(player)
		return G.readLedger(player)
	end,
	collar = function(player)
		return G.takeCollar(player)
	end,
	take = function(player, name)
		return type(name) == "string" and G.take(player, name)
	end,
	putBack = function(player)
		return G.putBack(player)
	end,
	addPot = function(player)
		return G.addToPot(player)
	end,
	cookPot = function(player)
		return G.cookPot(player)
	end,
	adopt = function(player)
		return G.adopt(player)
	end,
	cake = function(player)
		return G.giveCake(player)
	end,
	gift = function(player, gift)
		return G.openGift(player, gift)
	end,
}
local GAPS = { bill = 0.03, mouse = 0.05, shoo = 0.1, take = 0.2, putBack = 0.2 }
Act.OnServerEvent:Connect(function(player, name, a)
	local f = type(name) == "string" and acts[name]
	if f and throttle(player, name, GAPS[name] or 0.4) then
		local ok, err = pcall(f, player, a)
		if not ok then
			warn("[RaiseALarry] act " .. name .. ": " .. tostring(err))
		end
	end
end)

local reported: { [string]: boolean } = {}
local function report(where: string, err: any)
	local msg = where .. ": " .. tostring(err)
	if not reported[msg] then
		reported[msg] = true
		warn("[RaiseALarry] " .. msg)
	end
end

RunService.Heartbeat:Connect(function(dt)
	local ok, err = pcall(G.step, math.min(dt, 0.1))
	if not ok then
		report("step", err)
	end
end)

-- a full day every 12 minutes (it starts in the afternoon)
Lighting.ClockTime = 14
task.spawn(function()
	local tick = 0
	while true do
		local dt = task.wait(1)
		tick += 1
		Lighting.ClockTime = (Lighting.ClockTime + dt * 24 / 720) % 24
		local ok, err = pcall(G.second, math.min(dt, 3))
		if not ok then
			report("second", err)
		end
		if tick % 30 == 0 then
			for player in G.players do
				task.spawn(G.saveProfile, player)
			end
		end
	end
end)

game:BindToClose(function()
	for player in G.players do
		G.saveProfile(player)
	end
end)
