-- Play-session diagnostics, readable later without being there (stored by Telemetry):
--   * server: errors and warnings (folded, with counts), joins and leaves, a perf line every 30 s (heartbeat and
--     physics rate, memory, network, how many dummies stand, walk, lie, are owned by a client)
--   * clients: their device (input, screen, quality), fps and ping each minute, what their taps hit, their errors
-- Only game state: no chat, no names (players are p1, p2 ... per server).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LogService = game:GetService("LogService")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")

local T = require(script.Parent:WaitForChild("Telemetry"))

local remote = Instance.new("RemoteEvent")
remote.Name = "ClientDiag"
remote.Parent = ReplicatedStorage

-- the old names, still used by the self-test
_G.DiagAdd = function(src: string, msg: string)
	T.log(src, msg)
end
_G.DiagFlush = T.flush
_G.Telemetry = T

-------------------------------------------------------------------------------- clients
local budget: { [Player]: number } = {}
local function cleanCounters(c: any): { [string]: number }?
	if type(c) ~= "table" then
		return nil
	end
	local out, n = {}, 0
	for k, v in c do
		if type(k) == "string" and #k <= 40 and type(v) == "number" and v == v and math.abs(v) < 1e7 then
			out[k] = v
			n += 1
			if n >= 40 then
				break
			end
		end
	end
	return out
end

remote.OnServerEvent:Connect(function(player, msg, extra)
	budget[player] = (budget[player] or 0) + 1
	if budget[player] > 40 or type(msg) ~= "string" then
		return
	end
	local who = T.tag(player)
	if string.sub(msg, 1, 6) == "count:" then
		-- a client's counters for the last minute (taps, menus), added to the server's own
		local c = cleanCounters(extra)
		if c then
			for k, v in c do
				T.count("c." .. k, v)
			end
		end
		return
	end
	local c = cleanCounters(extra)
	if c then
		T.entry(who, msg, c)
	else
		local lvl = if string.sub(msg, 1, 5) == "ERROR" then "E" elseif string.sub(msg, 1, 4) == "WARN" then "W" else nil
		T.log(who, msg, lvl)
	end
end)
task.spawn(function()
	while true do
		task.wait(60)
		table.clear(budget)
	end
end)

local joinedAt: { [Player]: number } = {}
Players.PlayerAdded:Connect(function(p)
	joinedAt[p] = os.clock()
	T.count("players.joined")
	T.log("server", ("%s joined (%d in server)"):format(T.tag(p), #Players:GetPlayers()))
end)
Players.PlayerRemoving:Connect(function(p)
	budget[p] = nil
	local mins = (os.clock() - (joinedAt[p] or os.clock())) / 60
	joinedAt[p] = nil
	T.log("server", ("%s left after %.1f min (%d left in server)"):format(T.tag(p), mins, #Players:GetPlayers() - 1))
end)

-- "ERROR msg\nStack Begin\nScript 'ServerScriptService.Ragdoll', Line 126 - function setup\n..." ->
-- "ERROR msg  @ Ragdoll:126 setup < Dummies:197 spawn": one line, so repeats fold together
local function condense(message: string): string
	local first = string.match(message, "^[^\n]*") or message
	local where = {}
	for path, line, fn in string.gmatch(message, "Script '([^']+)', Line (%d+)[ ]*%-?[ ]*([^\n]*)") do
		local name = string.match(path, "([^%.]+)$") or path
		fn = string.gsub(fn, "^function ", "")
		table.insert(where, name .. ":" .. line .. (if fn ~= "" then " " .. fn else ""))
		if #where >= 4 then
			break
		end
	end
	if #where > 0 then
		return first .. "  @ " .. table.concat(where, " < ")
	end
	return first
end

-------------------------------------------------------------------------------- server errors
LogService.MessageOut:Connect(function(message, kind)
	message = condense(message)
	if kind == Enum.MessageType.MessageError then
		T.count("errors.server")
		T.log("server", "ERROR " .. message, "E")
	elseif kind == Enum.MessageType.MessageWarning then
		T.log("server", "WARN " .. message, "W")
	end
end)

-------------------------------------------------------------------------------- perf
local beats = 0
RunService.Heartbeat:Connect(function()
	beats += 1
end)

local function stat(name: string): number
	local ok, v = pcall(function()
		return (Stats :: any)[name]
	end)
	return if ok and type(v) == "number" then v else -1
end

task.spawn(function()
	local last = os.clock()
	while true do
		task.wait(30)
		local now = os.clock()
		local hz = beats / (now - last)
		beats, last = 0, now
		if #Players:GetPlayers() == 0 then
			continue
		end
		local c: { [string]: number } = {
			hz = math.floor(hz + 0.5),
			phys = math.floor(workspace:GetRealPhysicsFPS() + 0.5),
			mem = math.floor(Stats:GetTotalMemoryUsageMb()),
			netIn = math.floor(stat("DataReceiveKbps")),
			netOut = math.floor(stat("DataSendKbps")),
			players = #Players:GetPlayers(),
		}
		local g = _G.GameStats
		if type(g) == "function" then
			local ok, s = pcall(g)
			if ok and type(s) == "table" then
				for k, v in s do
					if type(v) == "number" then
						c[k] = v
					end
				end
			end
		end
		T.entry("perf", ("%dHz phys %d | %dMB | net %d/%d kbps | dummies %d: walking %d, standing still %d, down %d, dead %d, client-owned %d | step %.2fms"):format(
			c.hz, c.phys, c.mem, c.netIn, c.netOut, c.dummies or -1, c.walking or -1, c.still or -1, c.down or -1,
			c.dead or -1, c.clientOwned or -1, c.stepMs or -1), c)
	end
end)

T.log("server", ("server started, place version %d"):format(game.PlaceVersion))
