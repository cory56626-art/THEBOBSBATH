-- Draws the bots. The server only sends where they are (BotNet: a few bytes each, often when near, rarely when
-- far); this client builds each one's body (BotLook for explorers, EntityRig for a bot that became an entity),
-- plays them back a moment in the past so movement is smooth between updates, animates them, and shows what
-- they say. Far bots are animated less often and hidden past the fog.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local BotLook = require(ReplicatedStorage:WaitForChild("BotLook"))
local EntityRig = require(ReplicatedStorage:WaitForChild("EntityRig"))
local Poser = require(ReplicatedStorage:WaitForChild("Poser"))
local BotNet = require(ReplicatedStorage:WaitForChild("BotNet"))
local NameTag = require(ReplicatedStorage:WaitForChild("NameTag"))
local Sfx = require(ReplicatedStorage:WaitForChild("Sfx"))
local Net = ReplicatedStorage:WaitForChild("Net")
local BotSnap = Net:WaitForChild("BotSnap") :: UnreliableRemoteEvent
local Event = Net:WaitForChild("Event") :: RemoteEvent
local BotsFolder = ReplicatedStorage:WaitForChild("Bots")

local F = BotNet.F
local container = Instance.new("Folder")
container.Name = "BotBodies"
container.Parent = workspace

type Snap = BotNet.Snap & { t: number }
type Bot = {
	id: number, cfg: Instance, name: string, role: string, entity: string, model: Model?, rig: any, er: any,
	snaps: { Snap }, gap: number, x: number, z: number, yaw: number, look: number, speed: number, flags: number,
	frame: number, shown: boolean, head: BasePart?, light: SpotLight?, errored: boolean?,
}
local bots: { [number]: Bot } = {}

-------------------------------------------------------------------------------- server clock
-- offset = local clock - server time, tracked from the earliest-arriving packets
local offset: number? = nil
local function serverNow(): number
	return os.clock() - (offset or 0)
end

-------------------------------------------------------------------------------- bodies
local function build(b: Bot)
	if b.model then
		b.model:Destroy()
	end
	b.rig, b.er, b.head, b.light = nil, nil, nil, nil
	if b.role == "entity" and EntityRig.SPECS[b.entity] then
		local er = EntityRig.build(b.entity, false)
		er.model.Name = "Entity" .. b.id
		b.er = er
		b.model = er.model
		b.head = er.head
	else
		local seed = b.cfg:GetAttribute("Seed") or b.id
		local m = BotLook.build(seed, b.name)
		b.model = m
		local root = m:FindFirstChild("HumanoidRootPart") :: BasePart
		b.rig = Poser.attachRig(m, root)
		b.head = m:FindFirstChild("Head") :: BasePart
		local l = b.head and b.head:FindFirstChild("Flashlight")
		b.light = if l and l:IsA("SpotLight") then l else nil
	end
	b.shown = false
end

local function add(cfg: Instance)
	local id = tonumber(cfg.Name)
	if not id then
		return
	end
	local b: Bot = {
		id = id, cfg = cfg, name = cfg:GetAttribute("Name") or "?", role = cfg:GetAttribute("Role") or "survivor",
		entity = cfg:GetAttribute("Entity") or "", model = nil, rig = nil, er = nil, snaps = {}, gap = 0.1,
		x = 0, z = 0, yaw = 0, look = 0, speed = 0, flags = 0, frame = math.random(0, 7), shown = false,
		head = nil, light = nil,
	}
	bots[id] = b
	build(b)
	cfg.AttributeChanged:Connect(function(attr)
		if attr == "Role" or attr == "Entity" then
			b.role = cfg:GetAttribute("Role") or "survivor"
			b.entity = cfg:GetAttribute("Entity") or ""
			build(b)
		end
	end)
end

local function remove(cfg: Instance)
	local id = tonumber(cfg.Name)
	local b = id and bots[id]
	if b then
		if b.model then
			b.model:Destroy()
		end
		bots[id :: number] = nil
	end
end

BotsFolder.ChildAdded:Connect(add)
BotsFolder.ChildRemoved:Connect(remove)
for _, c in BotsFolder:GetChildren() do
	add(c)
end

-------------------------------------------------------------------------------- snapshots
BotSnap.OnClientEvent:Connect(function(buf: buffer)
	local ok, t, list = pcall(BotNet.unpack, buf)
	if not ok then
		return
	end
	local off = os.clock() - t
	if offset == nil or off < offset then
		offset = off
	else
		offset += (off - offset) * 0.01 -- drift slowly upwards (in case the server clock runs slow)
	end
	for _, s in list do
		local b = bots[s.id]
		if b then
			local snaps = b.snaps
			local last = snaps[#snaps]
			if last and t <= last.t then
				continue -- out of order (unreliable)
			end
			if last then
				b.gap += (math.min(t - last.t, 1.5) - b.gap) * 0.3
			end
			local snap = s :: any
			snap.t = t
			table.insert(snaps, snap)
			if #snaps > 8 then
				table.remove(snaps, 1)
			end
		end
	end
end)

local function lerpAngle(a: number, b: number, t: number): number
	local d = (b - a + math.pi) % (2 * math.pi) - math.pi
	return a + d * t
end

-- where a bot is at a server time (between two snapshots, or a short guess past the last)
local function sample(b: Bot, t: number)
	local s = b.snaps
	if #s == 0 then
		return
	end
	if t <= s[1].t then
		local a = s[1]
		b.x, b.z, b.yaw, b.look, b.speed, b.flags = a.x, a.z, a.yaw, a.look, a.speed, a.flags
		return
	end
	for i = #s - 1, 1, -1 do
		local a, c = s[i], s[i + 1]
		if t >= a.t and t <= c.t then
			local k = (t - a.t) / math.max(1e-3, c.t - a.t)
			-- a long jump (teleported after a catch, a blink) snaps instead of sliding
			if (c.x - a.x) ^ 2 + (c.z - a.z) ^ 2 > 30 ^ 2 then
				k = if k < 0.5 then 0 else 1
			end
			b.x = a.x + (c.x - a.x) * k
			b.z = a.z + (c.z - a.z) * k
			b.yaw = lerpAngle(a.yaw, c.yaw, k)
			b.look = lerpAngle(a.look, c.look, k)
			b.speed = a.speed + (c.speed - a.speed) * k
			b.flags = if k < 0.5 then a.flags else c.flags
			return
		end
	end
	-- past the newest: keep going a little the way it was heading
	local a = s[#s]
	local ahead = math.min(t - a.t, 0.25)
	b.x = a.x - math.sin(a.yaw) * a.speed * ahead
	b.z = a.z - math.cos(a.yaw) * a.speed * ahead
	b.yaw, b.look, b.speed, b.flags = a.yaw, a.look, a.speed, a.flags
end

-------------------------------------------------------------------------------- chat
local NAME_COLORS = { "#FD2943", "#01A2FF", "#02B857", "#A75EB8", "#F58225", "#F5CD30", "#E8BAC8", "#D7C59A" }
local function nameColor(name: string): string
	local h = 0
	for i = 1, #name do
		h = (h * 31 + string.byte(name, i)) % 2 ^ 20
	end
	return NAME_COLORS[h % #NAME_COLORS + 1]
end

local function escape(s: string): string
	return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

Event.OnClientEvent:Connect(function(what: string, id: any, msg: any)
	if what ~= "say" then
		return
	end
	local b = bots[id]
	if not b or type(msg) ~= "string" then
		return
	end
	if b.head and b.role == "survivor" then
		NameTag.bubble(b.head, msg)
	end
	pcall(function()
		local channels = TextChatService:FindFirstChild("TextChannels")
		local general = channels and channels:FindFirstChild("RBXGeneral")
		if general and general:IsA("TextChannel") then
			general:DisplaySystemMessage(('<font color="%s">%s:</font> %s'):format(nameColor(b.name), escape(b.name),
				escape(msg)))
		end
	end)
end)

-------------------------------------------------------------------------------- per frame
local STEPS = { walk = { "Walk1", "Walk2", "Walk3", "Walk4" }, run = { "Run1", "Run2", "Run3", "Run4" },
	crouch = { "Crouch1", "Crouch2" } }
local frameN = 0

local function stepBot(b: Bot, dt: number, now: number, camPos: Vector3)
	-- play back a little in the past: further for bots we hear from less often
	local delay = math.clamp(b.gap * 1.25 + 0.05, 0.12, 1.4)
	sample(b, now - delay)
	local d = (Vector3.new(b.x, 3, b.z) - camPos).Magnitude
	local show = d < 175
	if show ~= b.shown then
		b.shown = show
		b.model.Parent = if show then container else nil
	end
	if not show then
		return
	end
	-- far away: animate every few frames
	local every = if d < 70 then 1 elseif d < 120 then 3 else 6
	if (frameN + b.frame) % every ~= 0 then
		return
	end
	local adt = dt * every
	local f = b.flags
	local function has(bit: number): boolean
		return bit32.band(f, bit) ~= 0
	end
	if b.er then
		b.er.root.CFrame = CFrame.new(b.x, 0, b.z) * CFrame.Angles(0, b.yaw, 0)
		local kind = b.entity
		local landed = EntityRig.step(b.er, adt, {
			speed = b.speed, sprint = has(F.SPRINT), frozen = has(F.FROZEN), exhausted = has(F.EXHAUSTED),
			hush = has(F.CROUCH), lunge = kind == "Listener" and has(F.SPRINT),
			attack = if has(F.ACTION) and kind ~= "Listener" then 0.1 else nil,
			click = if has(F.ACTION) and kind == "Listener" then 0.05 else nil,
			headYaw = b.look - b.yaw,
		})
		if landed and d < 80 then
			if kind == "Pacer" then
				Sfx.any("Entity", { "Thump1", "Thump2" }, b.er.root, { volume = if b.speed > 20 then 0.9 else 0.5, range = 90 })
			elseif kind == "Listener" and not has(F.CROUCH) then
				Sfx.any("Entity", { "SoftStep1", "SoftStep2" }, b.er.root, { volume = 0.35, range = 40 })
			end
		end
	elseif b.rig then
		local root = b.rig.root :: BasePart
		root.CFrame = CFrame.new(b.x, 3, b.z) * CFrame.Angles(0, b.yaw, 0)
		local foot, gait = Poser.step(b.rig, adt, {
			speed = b.speed, crouch = has(F.CROUCH), aim = has(F.AIM), scared = has(F.SCARED),
			headYaw = math.clamp((b.look - b.yaw + math.pi) % (2 * math.pi) - math.pi, -1.1, 1.1),
		})
		if foot and gait and d < 70 then
			Sfx.any("Steps", STEPS[gait], foot, {
				volume = if gait == "crouch" then 0.2 elseif gait == "run" then 0.8 else 0.5,
				pitch = 0.92 + math.random() * 0.16,
				range = if gait == "crouch" then 20 elseif gait == "run" then 85 else 55,
			})
		end
		if b.light then
			b.light.Enabled = has(F.LIGHT)
		end
	end
end

RunService.PreSimulation:Connect(function(dt)
	dt = math.min(dt, 0.1)
	frameN += 1
	local cam = workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else Vector3.zero
	local now = serverNow()
	for _, b in bots do
		if not b.model or #b.snaps == 0 then
			continue
		end
		local ok, err = pcall(stepBot, b, dt, now, camPos)
		if not ok and not b.errored then
			b.errored = true
			warn("[Bots] " .. tostring(err))
		end
	end
end)

_G.BotsStatus = function(): string
	local n, shown, lag = 0, 0, 0
	for _, b in bots do
		n += 1
		if b.shown then
			shown += 1
		end
		lag = math.max(lag, b.gap)
	end
	return ("bots=%d shown=%d worstGap=%.2fs"):format(n, shown, lag)
end

