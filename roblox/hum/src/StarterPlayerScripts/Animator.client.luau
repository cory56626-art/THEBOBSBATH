-- Animates every player's character on this client (so everyone sees everyone move): explorers with Poser
-- (walk, run, crouch, holding the camera up), and a player who became an entity through its EntityRig body.
-- Plays footsteps as feet land (wet carpet squelches). Runs in PreSimulation, where procedural joint
-- changes belong.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Poser = require(ReplicatedStorage:WaitForChild("Poser"))
local EntityRig = require(ReplicatedStorage:WaitForChild("EntityRig"))
local Sfx = require(ReplicatedStorage:WaitForChild("Sfx"))

type Entry = { rig: any, er: any, body: Instance?, actionAt: number, clickAt: number, wasAction: boolean }
local chars: { [Model]: Entry } = {}
local errored: { [Model]: boolean } = {}

local function attach(char: Model)
	char:WaitForChild("Humanoid", 10)
	char:WaitForChild("HumanoidRootPart", 10)
	local animate = char:FindFirstChild("Animate")
	if animate and animate:IsA("LocalScript") then
		animate.Disabled = true
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if animator then
		for _, track in animator:GetPlayingAnimationTracks() do
			track:Stop(0)
		end
	end
	local R = Poser.attach(char)
	if R then
		chars[char] = { rig = R, er = nil, body = nil, actionAt = -100, clickAt = -100, wasAction = false }
		char.AncestryChanged:Connect(function(_, parent)
			if not parent then
				chars[char] = nil
				errored[char] = nil
			end
		end)
	end
end

local function watch(p: Player)
	p.CharacterAdded:Connect(attach)
	if p.Character then
		task.spawn(attach, p.Character)
	end
end
Players.PlayerAdded:Connect(watch)
for _, p in Players:GetPlayers() do
	watch(p)
end

local STEPS = { crouch = { "Crouch1", "Crouch2" }, walk = { "Walk1", "Walk2", "Walk3", "Walk4" },
	run = { "Run1", "Run2", "Run3", "Run4" } }

local State = require(script.Parent:WaitForChild("ClientState"))
local function wetAt(p: Vector3): boolean
	return State.grid:wetAt(p.X, p.Z)
end

local function stepEntity(char: Model, e: Entry, dt: number)
	local body = char:FindFirstChild("EntityBody")
	if body ~= e.body then
		e.body = body
		e.er = if body and body:IsA("Model") then EntityRig.attach(body) else nil
	end
	local er = e.er
	if not er then
		return
	end
	local root = e.rig.root :: BasePart
	local v = root.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	local action = char:GetAttribute("Action") == true
	if action and not e.wasAction then
		if er.kind == "Listener" then
			e.clickAt = os.clock()
		else
			e.actionAt = os.clock()
		end
	end
	e.wasAction = action
	local landed = EntityRig.step(er, dt, {
		speed = speed, sprint = speed > er.spec.stride * 1.5, frozen = char:GetAttribute("Frozen") == true,
		exhausted = char:GetAttribute("Exhausted") == true, hush = char:GetAttribute("Hush") == true,
		lunge = char:GetAttribute("Lunge") == true, attack = os.clock() - e.actionAt, click = os.clock() - e.clickAt,
	})
	if landed then
		if er.kind == "Pacer" then
			Sfx.any("Entity", { "Thump1", "Thump2" }, root, { volume = if speed > 20 then 0.9 else 0.5, range = 90 })
		elseif er.kind == "Listener" and char:GetAttribute("Hush") ~= true then
			Sfx.any("Entity", { "SoftStep1", "SoftStep2" }, root, { volume = 0.35, range = 40 })
		end
	end
end

RunService.PreSimulation:Connect(function(dt)
	dt = math.min(dt, 0.1)
	for char, e in chars do
		if not char.Parent then
			continue
		end
		local ok, err = pcall(function()
			if char:GetAttribute("Entity") ~= nil or char:FindFirstChild("EntityBody") then
				stepEntity(char, e, dt)
			else
				e.body, e.er = nil, nil
				local foot, gait = Poser.step(e.rig, dt)
				if foot and gait then
					local wet = wetAt(foot.Position)
					if wet then
						Sfx.any("Steps", { "Wet1", "Wet2", "Wet3" }, foot, { volume = if gait == "crouch" then 0.25 else 0.6,
							pitch = 0.9 + math.random() * 0.2, range = if gait == "run" then 110 else 70 })
					else
						Sfx.any("Steps", STEPS[gait], foot, {
							volume = if gait == "crouch" then 0.2 elseif gait == "run" then 0.8 else 0.5,
							pitch = 0.92 + math.random() * 0.16,
							range = if gait == "crouch" then 20 elseif gait == "run" then 85 else 55,
						})
					end
				end
			end
		end)
		if not ok and not errored[char] then
			errored[char] = true
			warn("[Animator] " .. tostring(err))
		end
	end
end)

_G.AnimatorStatus = function(): string
	local me = Players.LocalPlayer.Character
	local e = me and chars[me]
	if not e then
		return "no rig for my character (hasCharacter=" .. tostring(me ~= nil) .. ")"
	end
	return Poser.status(e.rig) .. (if e.er then " entity=" .. e.er.kind else "")
end
