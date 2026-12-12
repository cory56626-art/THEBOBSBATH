--!strict
-- The flight recorder: what live servers saw, kept so it can be read later without being there.
--   log(src, msg, lvl)   a timeline line; the same line again within a flush just bumps its count (x12)
--   count(key, n)        a counter ("use.bat", "hit.bat", "bone.Left Femur", "miss.bat.nothing" ...); every
--                        minute the deltas are written as one "stats" entry, so totals can be summed per hour
--   sample(key, msg)     detail lines (each hit, each miss with why), the first few per minute per key
--   tag(player)          "p1", "p2" ...: players are numbered per server, never named
-- Entries go to the DataStore "BonebreakDiag", one key per UTC hour ("20261212-18"), newest MAX kept, flushed every
-- 30 s and on shutdown. tools/read_diag.luau reads them back; tools/diag_report.py turns them into a report.
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")

local T = {}

local MAX = 1500
local SAMPLES_PER_MIN = 8

local store: DataStore? = nil
pcall(function()
	store = DataStoreService:GetDataStore("BonebreakDiag")
end)

T.server = string.sub(game.JobId ~= "" and game.JobId or "studio", 1, 6)
T.started = os.time()
T.version = game.PlaceVersion

type Entry = { t: number, s: string, src: string, m: string, l: string?, n: number?, c: { [string]: number }? }
local pending: { Entry } = {}
local index: { [string]: Entry } = {} -- src|msg -> its entry in pending, to fold repeats
local counters: { [string]: number } = {}
local sampled: { [string]: number } = {}
local dropped = 0

function T.log(src: string, msg: string, lvl: string?)
	msg = string.sub(msg, 1, 500)
	local k = src .. "|" .. msg
	local e = index[k]
	if e then
		e.n = (e.n or 1) + 1
		return
	end
	if #pending >= 400 then
		dropped += 1
		return
	end
	e = { t = os.time(), s = T.server, src = src, m = msg, l = lvl }
	table.insert(pending, e)
	index[k] = e
end

-- a line with numbers attached (perf, a client's device), never folded
function T.entry(src: string, msg: string, c: { [string]: number }?)
	if #pending >= 400 then
		dropped += 1
		return
	end
	table.insert(pending, { t = os.time(), s = T.server, src = src, m = string.sub(msg, 1, 500), c = c })
end

function T.count(key: string, n: number?)
	counters[key] = (counters[key] or 0) + (n or 1)
end

function T.sample(key: string, src: string, msg: string)
	local n = (sampled[key] or 0) + 1
	sampled[key] = n
	if n <= SAMPLES_PER_MIN then
		T.log(src, msg)
	end
end

local slots: { [Player]: number } = {}
local nextSlot = 0
function T.tag(p: Player?): string
	if not p then
		return "world"
	end
	if not slots[p] then
		nextSlot += 1
		slots[p] = nextSlot
	end
	return "p" .. slots[p]
end

-- one "stats" entry with the counters gathered since the last one
local function rollStats()
	table.clear(sampled)
	if next(counters) == nil and dropped == 0 then
		return
	end
	if dropped > 0 then
		counters["diag.dropped"] = dropped
		dropped = 0
	end
	local c = counters
	counters = {}
	-- the biggest few, readable at a glance
	local keys = {}
	for k in c do
		table.insert(keys, k)
	end
	table.sort(keys, function(a, b)
		return c[a] > c[b]
	end)
	local parts = {}
	for i = 1, math.min(10, #keys) do
		table.insert(parts, ("%s=%d"):format(keys[i], c[keys[i]]))
	end
	table.insert(pending, { t = os.time(), s = T.server, src = "stats", m = table.concat(parts, " "), c = c })
end

function T.flush(final: boolean?)
	if final then
		rollStats()
	end
	if not store or #pending == 0 or RunService:IsStudio() then
		return
	end
	local batch = pending
	pending = {}
	table.clear(index)
	local key = os.date("!%Y%m%d-%H")
	local ok, err = pcall(function()
		(store :: DataStore):UpdateAsync(key, function(old)
			local list = if type(old) == "table" then old else {}
			for _, e in batch do
				table.insert(list, e)
			end
			local extra = #list - MAX
			if extra > 0 then
				table.move(list, extra + 1, #list, 1)
				for i = #list - extra + 1, #list do
					list[i] = nil
				end
			end
			return list
		end)
	end)
	if not ok then
		-- keep the newest of them for the next try
		for i = math.max(1, #batch - 150), #batch do
			table.insert(pending, batch[i])
		end
		T.log("server", "diag flush failed: " .. tostring(err), "W")
	end
end

task.spawn(function()
	local n = 0
	while true do
		task.wait(30)
		n += 1
		if n % 2 == 0 then
			rollStats()
		end
		T.flush()
	end
end)
-- a server nobody joined (a cloud test run) doesn't log its shutdown, so the report isn't full of empty servers
local hadPlayers = false
game:GetService("Players").PlayerAdded:Connect(function()
	hadPlayers = true
end)
game:BindToClose(function()
	if hadPlayers then
		T.log("server", ("shutting down after %d min"):format(math.floor((os.time() - T.started) / 60)))
	end
	T.flush(true)
end)

return T
