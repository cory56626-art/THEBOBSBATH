-- Reports this client's script errors/warnings and a status line a minute (the Pacer's body, controls, lights)
-- to the server (see Diagnostics.server).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LogService = game:GetService("LogService")
local UserInputService = game:GetService("UserInputService")
local Stats = game:GetService("Stats")

local remote = ReplicatedStorage:WaitForChild("ClientDiag") :: RemoteEvent
local sent = 0
local seen: { [string]: number } = {}
local function send(msg: string, always: boolean?)
	local n = (seen[msg] or 0) + 1
	seen[msg] = n
	if not always and n > 2 then
		if n == 10 or n == 100 then
			remote:FireServer(("(x%d) %s"):format(n, msg))
		end
		return
	end
	sent += 1
	if sent <= 120 then
		remote:FireServer(msg)
	end
end

LogService.MessageOut:Connect(function(message, kind)
	if kind == Enum.MessageType.MessageError or kind == Enum.MessageType.MessageWarning then
		if not string.find(message, "CoreGui") and not string.find(message, "CorePackages") then
			send((if kind == Enum.MessageType.MessageError then "ERROR " else "WARN ") .. message)
		end
	end
end)

send(("joined: touch=%s keyboard=%s"):format(tostring(UserInputService.TouchEnabled),
	tostring(UserInputService.KeyboardEnabled)))

local function status(name: string): string
	local f = _G[name]
	if type(f) ~= "function" then
		return name .. ": not running"
	end
	local ok, s = pcall(f)
	return tostring(s)
end

task.spawn(function()
	task.wait(6)
	while true do
		local fps = math.floor(1 / math.max(Stats.FrameTime, 1e-3))
		send(("status: %s | %s | %s | %s | fps=%d"):format(status("PacerViewStatus"), status("ControlsStatus"),
			status("AtmosStatus"), status("FlashlightStatus"), fps), true)
		task.wait(60)
	end
end)
