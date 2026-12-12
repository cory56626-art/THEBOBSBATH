-- Play-session diagnostics, readable later without being there:
--   * each client reports its script errors/warnings and status lines (animation, controls, bots, atmosphere)
--   * the server adds its own errors/warnings and the sim's state every 30 s
-- Entries are batched into a DataStore ("BonebreakDiag", one key per UTC day, newest 400 kept) and read back with
-- Open Cloud Luau Execution (tools/read_diag.luau). Only game state: no chat, no names.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local LogService = game:GetService("LogService")
local RunService = game:GetService("RunService")

local remote = Instance.new("RemoteEvent")
remote.Name = "ClientDiag"
remote.Parent = ReplicatedStorage

local store = nil
pcall(function()
	store = DataStoreService:GetDataStore("BonebreakDiag")
end)

local pending = {}
local serverId = string.sub(game.JobId ~= "" and game.JobId or "studio", 1, 8)
local function add(src: string, msg: string)
	if #pending > 300 then
		return
	end
	table.insert(pending, { t = os.time(), s = serverId, src = src, m = string.sub(msg, 1, 400) })
end

local slot: { [Player]: number } = {}
local nextSlot = 0
local function tag(p: Player): string
	if not slot[p] then
		nextSlot += 1
		slot[p] = nextSlot
	end
	return "client" .. slot[p]
end

local budget: { [Player]: number } = {}
remote.OnServerEvent:Connect(function(player, msg)
	if type(msg) ~= "string" then
		return
	end
	budget[player] = (budget[player] or 0) + 1
	if budget[player] > 40 then
		return
	end
	add(tag(player), msg)
end)
task.spawn(function()
	while true do
		task.wait(60)
		table.clear(budget)
	end
end)
Players.PlayerRemoving:Connect(function(p)
	budget[p] = nil
end)

LogService.MessageOut:Connect(function(message, kind)
	if kind == Enum.MessageType.MessageError or kind == Enum.MessageType.MessageWarning then
		add("server", (if kind == Enum.MessageType.MessageError then "ERROR " else "WARN ") .. message)
	end
end)

task.spawn(function()
	while true do
		task.wait(30)
		local f = _G.GameStatus
		if type(f) == "function" and #Players:GetPlayers() > 0 then
			local ok, s = pcall(f)
			add("sim", tostring(s))
		end
	end
end)

_G.DiagAdd = add

local function flush()
	if not store or #pending == 0 or RunService:IsStudio() then
		return
	end
	local batch = pending
	pending = {}
	local key = os.date("!%Y%m%d")
	pcall(function()
		store:UpdateAsync(key, function(old)
			local list = if type(old) == "table" then old else {}
			for _, e in batch do
				table.insert(list, e)
			end
			while #list > 400 do
				table.remove(list, 1)
			end
			return list
		end)
	end)
end
task.spawn(function()
	while true do
		task.wait(30)
		flush()
	end
end)
_G.DiagFlush = flush
game:BindToClose(flush)
add("server", "server started")
