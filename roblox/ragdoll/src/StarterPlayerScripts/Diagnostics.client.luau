-- This client's side of the flight recorder (see Telemetry on the server):
--   * the device: touch / keyboard / gamepad, screen size, graphics quality
--   * every minute: fps (average and worst second), ping, memory, and the status of each client system
--   * counters: what taps hit, menus opened, weapons used ...  (_G.ClientCount("tap.dummy"))
--   * lines: script errors and warnings, folded; anything a script reports with _G.ClientLog(msg)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LogService = game:GetService("LogService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local Stats = game:GetService("Stats")

local remote = ReplicatedStorage:WaitForChild("ClientDiag") :: RemoteEvent
local player = Players.LocalPlayer

local sent = 0
local seen: { [string]: number } = {}
local function send(msg: string, always: boolean?, c: { [string]: number }?)
	local n = (seen[msg] or 0) + 1
	seen[msg] = n
	if not always and n > 2 then
		if n == 10 or n == 100 or n == 1000 then
			remote:FireServer(("(x%d) %s"):format(n, msg))
		end
		return
	end
	sent += 1
	if sent <= 200 then
		remote:FireServer(msg, c)
	end
end
_G.ClientLog = function(msg: string)
	send(tostring(msg))
end

local counts: { [string]: number } = {}
_G.ClientCount = function(key: string, n: number?)
	counts[key] = (counts[key] or 0) + (n or 1)
end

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

LogService.MessageOut:Connect(function(message, kind)
	message = condense(message)
	if kind == Enum.MessageType.MessageError or kind == Enum.MessageType.MessageWarning then
		if not string.find(message, "CoreGui") and not string.find(message, "CorePackages") then
			if kind == Enum.MessageType.MessageError then
				counts.errors = (counts.errors or 0) + 1
			end
			send((if kind == Enum.MessageType.MessageError then "ERROR " else "WARN ") .. message)
		end
	end
end)

-------------------------------------------------------------------------------- the device
local function device(): (string, { [string]: number })
	local cam = workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.zero
	local touch, keys, pad = UserInputService.TouchEnabled, UserInputService.KeyboardEnabled,
		UserInputService.GamepadEnabled
	local kind = if GuiService:IsTenFootInterface() then "console"
		elseif touch and not keys then (if math.min(vp.X, vp.Y) >= 600 then "tablet" else "phone")
		elseif touch then "touch laptop / tablet with keyboard"
		else "computer"
	local quality = -1
	pcall(function()
		quality = (UserSettings():GetService("UserGameSettings") :: any).SavedQualityLevel.Value
	end)
	return ("%s, screen %dx%d, touch=%s keyboard=%s gamepad=%s, graphics %s"):format(kind, vp.X, vp.Y, tostring(touch),
		tostring(keys), tostring(pad), if quality <= 0 then "auto" else tostring(quality)),
		{ w = math.floor(vp.X), h = math.floor(vp.Y), touch = if touch then 1 else 0, quality = quality }
end

task.defer(function()
	task.wait(2)
	local text, c = device()
	send("device: " .. text, true, c)
end)

-------------------------------------------------------------------------------- frame rate
local frames, worst, secFrames, secStart = 0, math.huge, 0, os.clock()
local minuteStart = os.clock()
RunService.RenderStepped:Connect(function()
	frames += 1
	secFrames += 1
	local now = os.clock()
	if now - secStart >= 1 then
		worst = math.min(worst, secFrames / (now - secStart))
		secFrames, secStart = 0, now
	end
end)

local function status(name: string): string
	local f = _G[name]
	if type(f) ~= "function" then
		return name .. ": not running"
	end
	local _ok, s = pcall(f)
	return tostring(s)
end

task.spawn(function()
	task.wait(8)
	while true do
		local now = os.clock()
		local fps = frames / math.max(now - minuteStart, 1e-3)
		local ping = 0
		pcall(function()
			ping = player:GetNetworkPing() * 1000
		end)
		local c = {
			fps = math.floor(fps + 0.5),
			fpsLow = math.floor((if worst == math.huge then fps else worst) + 0.5),
			ping = math.floor(ping + 0.5),
			mem = math.floor(Stats:GetTotalMemoryUsageMb()),
		}
		send(("perf: fps %d (worst second %d) | ping %dms | %dMB | %s | %s | %s"):format(c.fps, c.fpsLow, c.ping, c.mem,
			status("DummyAnimStatus"), status("FxStatus"), status("HudStatus")), true, c)
		frames, worst, minuteStart = 0, math.huge, now
		if next(counts) then
			local batch = counts
			counts = {}
			remote:FireServer("count:", batch)
		end
		task.wait(60)
	end
end)
