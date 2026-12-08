-- Player characters: everyone is R6 wearing their own avatar (built here from their HumanoidDescription, since a
-- place file can't set the universe's avatar type), spawned where no entity can see them, with the same overhead
-- name tag the bots get, a flashlight in the head, and no bumping into each other.
-- Becoming an entity hides the avatar and welds the entity's body onto the character (EntityRig, animated by
-- every client); turning back undoes it.
local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EntityRig = require(ReplicatedStorage:WaitForChild("EntityRig"))
local NameTag = require(ReplicatedStorage:WaitForChild("NameTag"))
local C = require(ReplicatedStorage:WaitForChild("HumConfig"))

local Characters = {}

local GROUP = "Characters"
pcall(function()
	PhysicsService:RegisterCollisionGroup(GROUP)
	PhysicsService:CollisionGroupSetCollidable(GROUP, GROUP, false)
end)

local descriptions: { [Player]: HumanoidDescription } = {}
local spawning: { [Player]: boolean } = {}
local spawnAt: (Player) -> (number, number) = function()
	return 0, 0
end
local onSpawned: ((Player, Model) -> ())? = nil

local function build(player: Player): Model?
	local desc = descriptions[player]
	if not desc then
		local ok, d = pcall(function()
			return Players:GetHumanoidDescriptionFromUserIdAsync(player.UserId)
		end)
		desc = if ok and d then d else Instance.new("HumanoidDescription")
		descriptions[player] = desc :: HumanoidDescription
	end
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescriptionAsync(desc :: HumanoidDescription, Enum.HumanoidRigType.R6)
	end)
	if not ok or not model then
		warn("[Characters] could not build an R6 character: " .. tostring(model))
		return nil
	end
	return model
end

local function setGroup(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = GROUP
		end
	end
	model.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") then
			d.CollisionGroup = GROUP
		end
	end)
end

local function dress(player: Player, model: Model)
	model.Name = player.Name
	local animate = model:FindFirstChild("Animate")
	if animate then
		animate:Destroy() -- our animator drives the joints
	end
	local scs = StarterPlayer:FindFirstChild("StarterCharacterScripts")
	if scs then
		for _, s in scs:GetChildren() do
			if not model:FindFirstChild(s.Name) then
				s:Clone().Parent = model
			end
		end
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.NameDisplayDistance = 0
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		hum.BreakJointsOnDeath = false
		hum.WalkSpeed = C.WALK
		hum.UseJumpPower = true
		hum.JumpPower = 32
	end
	local head = model:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		NameTag.attach(model, head, player.DisplayName)
		local light = Instance.new("SpotLight")
		light.Name = "Flashlight"
		light.Face = Enum.NormalId.Front
		light.Angle = 48
		light.Range = 55
		light.Brightness = 2.6
		light.Color = Color3.fromRGB(255, 244, 220)
		light.Shadows = false
		light.Enabled = false
		light.Parent = head
	end
	setGroup(model)
end

local function spawnCharacter(player: Player)
	if spawning[player] or not player.Parent then
		return
	end
	spawning[player] = true
	local model = build(player)
	if not model then
		spawning[player] = false
		local ok = pcall(function()
			player:LoadCharacterAsync() -- the default spawn, so nobody is stuck without a body
		end)
		local fallback = player.Character
		if ok and fallback and onSpawned then
			task.spawn(onSpawned, player, fallback)
		end
		return
	end
	dress(player, model)
	local x, z = spawnAt(player)
	model:PivotTo(CFrame.new(x, 3.2, z) * CFrame.Angles(0, math.random() * math.pi * 2, 0))
	player.Character = model
	model.Parent = workspace
	local root = model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		pcall(function()
			root:SetNetworkOwner(player)
		end)
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Died:Connect(function()
			task.delay(3, function()
				if player.Parent and player.Character == model then
					spawnCharacter(player)
				end
			end)
		end)
	end
	spawning[player] = false
	if onSpawned then
		task.spawn(onSpawned, player, model)
	end
end

-- spawnFn picks where a player appears; spawned(player, model) runs after each spawn
function Characters.start(spawnFn: (Player) -> (number, number), spawned: (Player, Model) -> ())
	spawnAt = spawnFn
	onSpawned = spawned
	Players.CharacterAutoLoads = false
	Players.PlayerAdded:Connect(spawnCharacter)
	for _, p in Players:GetPlayers() do
		task.spawn(spawnCharacter, p)
	end
	Players.PlayerRemoving:Connect(function(p)
		descriptions[p] = nil
		spawning[p] = nil
	end)
end

function Characters.root(player: Player): BasePart?
	local c = player.Character
	local r = c and c:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

function Characters.teleport(player: Player, x: number, z: number)
	local c = player.Character
	local root = Characters.root(player)
	if c and root then
		local look = root.CFrame.LookVector
		c:PivotTo(CFrame.lookAt(Vector3.new(x, 3.2, z), Vector3.new(x + look.X, 3.2, z + look.Z)))
		root.AssemblyLinearVelocity = Vector3.zero
	end
end

-- hide the avatar (and remember how it was)
local function setAvatarHidden(c: Model, hidden: boolean)
	local body = c:FindFirstChild("EntityBody")
	for _, d in c:GetDescendants() do
		if body and d:IsDescendantOf(body) then
			continue
		end
		if (d:IsA("BasePart") and d.Name ~= "HumanoidRootPart") or d:IsA("Decal") then
			if hidden then
				if d:GetAttribute("OrigT") == nil then
					d:SetAttribute("OrigT", (d :: any).Transparency)
				end
				(d :: any).Transparency = 1
			else
				local t = d:GetAttribute("OrigT")
				if t ~= nil then
					(d :: any).Transparency = t
					d:SetAttribute("OrigT", nil)
				end
			end
		end
	end
	local head = c:FindFirstChild("Head")
	local tag = head and head:FindFirstChild("NameTag")
	if tag and tag:IsA("BillboardGui") then
		tag.Enabled = not hidden
	end
end

function Characters.makeEntity(player: Player, kind: string, x: number, z: number)
	local c = player.Character
	local root = Characters.root(player)
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if not c or not root or not hum then
		return
	end
	local old = c:FindFirstChild("EntityBody")
	if old then
		old:Destroy()
	end
	setAvatarHidden(c, true)
	local rig = EntityRig.build(kind, true)
	rig.root.CFrame = root.CFrame * CFrame.new(0, -3, 0)
	for _, d in rig.model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = GROUP
			d.CanCollide = false
			d.CanQuery = false
			d.Massless = true
		end
	end
	local w = Instance.new("Weld")
	w.Name = "EntityWeld"
	w.Part0 = root
	w.Part1 = rig.root
	w.C0 = CFrame.new(0, -3, 0)
	w.Parent = rig.root
	rig.model.Parent = c
	local spec = EntityRig.SPECS[kind]
	local eye = spec.legLen + spec.pelvis + spec.chest + spec.neck + spec.head.Y * 0.6
	hum.CameraOffset = Vector3.new(0, eye - 4.5, 0)
	hum.JumpPower = 0
	c:SetAttribute("EyeY", eye - 4.5) -- the owner's client keeps its camera there (Controls)
	c:SetAttribute("Entity", kind)
	Characters.teleport(player, x, z)
end

function Characters.makeSurvivor(player: Player, x: number, z: number)
	local c = player.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if not c or not hum then
		return
	end
	local body = c:FindFirstChild("EntityBody")
	if body then
		body:Destroy()
	end
	setAvatarHidden(c, false)
	hum.CameraOffset = Vector3.zero
	hum.JumpPower = 32
	c:SetAttribute("EyeY", nil)
	c:SetAttribute("Entity", nil)
	Characters.teleport(player, x, z)
end

function Characters.respawn(player: Player)
	task.spawn(spawnCharacter, player)
end

return Characters
