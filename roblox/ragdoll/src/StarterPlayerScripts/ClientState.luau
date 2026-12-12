--!strict
-- What this client knows about its own player: the record the server sends (level, XP, cash, weapons, daily
-- streak, quests, playtime gifts), and the toasts it sends. Every LocalScript that requires this shares it.
--   State.data                          -- the last record (nil until the server has loaded it)
--   State.changed:Connect(fn(data))     -- each time it changes
--   State.notify:Connect(fn(kind, info)) -- "gain", "level", "unlock", "questDone", "quests", "toast"
--   State.request("buy", "sledge")      -- the menus; returns the server's answer
local RS = game:GetService("ReplicatedStorage")
local Net = RS:WaitForChild("Net")

local State = {}
State.data = nil :: any
State.receivedAt = os.clock()

local changed = Instance.new("BindableEvent")
State.changed = changed.Event
local notify = Instance.new("BindableEvent")
State.notify = notify.Event

function State.set(data: any)
	if type(data) ~= "table" then
		return
	end
	State.data = data
	State.receivedAt = os.clock()
	changed:Fire(data)
end

function State.request(action: string, arg: any?): any
	local remote = Net:WaitForChild("Request") :: RemoteFunction
	local ok, res = pcall(function()
		return remote:InvokeServer(action, arg)
	end)
	if ok and type(res) == "table" then
		if res.state then
			State.set(res.state)
		end
		return res
	end
	return { ok = false, why = "network" }
end

-- minutes in this session, counting since the record arrived
function State.minutes(): number
	local d = State.data
	if not d then
		return 0
	end
	return (d.minutes or 0) + (os.clock() - State.receivedAt) / 60
end

function State.fire(kind: string, info: any)
	notify:Fire(kind, info)
end

-- camera shake (Fx.client does the shaking): State.shake(0.4) for a gunshot, 2 for a blast next to you
local shake = Instance.new("BindableEvent")
State.shook = shake.Event
function State.shake(amount: number)
	shake:Fire(amount)
end

-- the dummy you're working on (the HUD shows its bones); the weapons script sets it when you tap or grab one
local focused = Instance.new("BindableEvent")
State.focused = focused.Event
State.focus = nil :: Model?
function State.setFocus(model: Model?)
	State.focus = model
	focused:Fire(model)
end

(Net:WaitForChild("State") :: RemoteEvent).OnClientEvent:Connect(State.set);
(Net:WaitForChild("Notify") :: RemoteEvent).OnClientEvent:Connect(function(kind, info)
	notify:Fire(kind, info)
end)

task.spawn(function()
	while not State.data do
		State.request("state")
		if not State.data then
			task.wait(2)
		end
	end
end)

return State
