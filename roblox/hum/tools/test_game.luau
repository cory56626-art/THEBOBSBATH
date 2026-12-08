-- Runs inside the published (or saved) place through Open Cloud Luau Execution: a server with the place loaded
-- and no players, where the game's own scripts are not running. Checks what can't be checked outside Roblox:
-- every script compiles, the shared modules load, the APIs and enums the game uses exist, the level is there,
-- the bot and entity bodies build and animate, and the server sim runs on the real level.
--   python3 tools/build_place.py --test && PUBLISHED=false ./tools/publish.sh build/place-test.rbxl
--   python3 tools/run_luau.py tools/test_game.luau <version>
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local SSS = game:GetService("ServerScriptService")

local lines, fails = {}, 0
local function log(s: string)
	table.insert(lines, s)
end
local function check(c: any, msg: string)
	if not c then
		fails += 1
		log("FAIL " .. msg)
	end
end

-- 1. every Script / LocalScript compiles (build_place --test wraps each as a module returning a function)
local compiled = 0
for _, m in SS:GetChildren() do
	if m:IsA("ModuleScript") then
		local ok, f = pcall(require, m)
		check(ok and type(f) == "function", "compile " .. m.Name .. ": " .. tostring(f))
		compiled += 1
	end
end
log("compiled scripts: " .. compiled)

-- 2. shared modules load
local mods = {}
for _, n in { "Grid", "Nav", "Mover", "Rng", "HumConfig", "PhotoRules", "BotNet", "EntityRig", "BotLook", "Poser",
	"NameTag", "Sfx", "SoundBank", "LevelData" } do
	local m = RS:FindFirstChild(n)
	local ok, v = pcall(require, m)
	check(ok, "require " .. n .. ": " .. tostring(v))
	mods[n] = v
end
for _, n in { "BotBrain", "EntityBrain", "Sim", "Characters", "Logbook" } do
	local m = SSS:FindFirstChild(n)
	check(m ~= nil, "server module " .. n)
end

-- 3. APIs and enums the game relies on
for _, cls in { "UnreliableRemoteEvent", "WorldModel", "UIStroke", "BillboardGui", "SurfaceGui", "BlurEffect" } do
	check(pcall(Instance.new, cls), "Instance.new " .. cls)
end
for _, f in { "BuilderSans", "BuilderSansBold", "SpecialElite", "GothamBlack", "GothamBold", "GothamMedium", "Gotham", "Code" } do
	check(pcall(function()
		return (Enum.Font :: any)[f]
	end), "font " .. f)
end
local mats = {}
for _, m in { "Carpet", "Plaster", "Cardboard" } do
	local ok = pcall(function()
		return (Enum.Material :: any)[m]
	end)
	table.insert(mats, m .. "=" .. tostring(ok))
end
log("materials: " .. table.concat(mats, " "))
check(type(buffer) == "table" and buffer.create ~= nil, "buffer library")

-- 4. the level
local D = mods.LevelData
local level = workspace:FindFirstChild("Level")
check(level ~= nil, "workspace.Level")
if level then
	local panels = level:FindFirstChild("Panels")
	local places = level:FindFirstChild("Places")
	log(("panels=%d places=%d (data %d)"):format(panels and #panels:GetChildren() or -1,
		places and #places:GetChildren() or -1, #D.places))
	check(places and #places:GetChildren() >= #D.places, "every place has its model")
	local sign = places and places:FindFirstChild("exit_sign")
	check(sign and sign:FindFirstChild("ExitSign", true), "exit sign part")
end

-- 5. bodies build and animate
local EntityRig, BotLook, Poser = mods.EntityRig, mods.BotLook, mods.Poser
for _, kind in { "Pose", "Listener", "Pacer" } do
	local ok, err = pcall(function()
		local rig = EntityRig.build(kind, false)
		rig.model.Parent = workspace
		local n = 0
		for _, d in rig.model:GetDescendants() do
			if d:IsA("BasePart") then
				n += 1
			end
		end
		for i = 1, 90 do
			EntityRig.step(rig, 1 / 30, { speed = if i < 45 then 14 else 28, sprint = i > 45, frozen = i % 30 < 10,
				exhausted = i > 80, hush = i > 60, lunge = i == 70, attack = (i % 20) / 10, click = 0.1, headYaw = 0.3 })
		end
		local again = EntityRig.attach(rig.model)
		assert(again and again.joints.Neck and again.joints.LKnee, "attach finds the joints")
		log(("%s: %d parts, %d joints"):format(kind, n, #rig.model:GetDescendants()))
		rig.model:Destroy()
	end)
	check(ok, "entity rig " .. kind .. ": " .. tostring(err))
end
local okBot, errBot = pcall(function()
	for seed = 1, 25 do
		local m = BotLook.build(seed * 7919, "bot" .. seed)
		m.Parent = workspace
		local R = Poser.attachRig(m, m:FindFirstChild("HumanoidRootPart"))
		for i = 1, 30 do
			Poser.step(R, 1 / 30, { speed = 13, crouch = i > 20, aim = i > 10, scared = i > 25, headYaw = 0.4 })
		end
		assert(m:FindFirstChild("Head"):FindFirstChild("NameTag"), "name tag")
		m:Destroy()
	end
end)
check(okBot, "bot looks: " .. tostring(errBot))

-- 6. the sim on the real level (no players: bots fill to 10)
local okSim, errSim = pcall(function()
	local Sim = require(SSS:FindFirstChild("Sim"))
	local sim = Sim.new({ Grid = mods.Grid, Nav = mods.Nav, Mover = mods.Mover, Rng = mods.Rng,
		BotBrain = require(SSS:FindFirstChild("BotBrain")), EntityBrain = require(SSS:FindFirstChild("EntityBrain")),
		C = mods.HumConfig, level = D }, { seed = 99 })
	local t0 = os.clock()
	for _ = 1, 600 do
		sim:tick(0.1)
	end
	local bots = 0
	for _ in sim.bots do
		bots += 1
	end
	log(("sim: 60 s in %.0f ms, bots=%d"):format((os.clock() - t0) * 1000, bots))
	assert(bots == 10, "bots fill to 10 with nobody here")
end)
check(okSim, "sim: " .. tostring(errSim))

-- 7. player characters: a real R6 avatar body, animated by Poser, becomes each entity and turns back
local okChar, errChar = pcall(function()
	local Players = game:GetService("Players")
	local Characters = require(SSS:FindFirstChild("Characters"))
	local model = Players:CreateHumanoidModelFromDescriptionAsync(Instance.new("HumanoidDescription"),
		Enum.HumanoidRigType.R6)
	model.Parent = workspace
	model:PivotTo(CFrame.new(0, 3.2, 0))
	local R = mods.Poser.attach(model)
	assert(R, "Poser.attach on an R6 avatar")
	model:SetAttribute("Crouching", true)
	model:SetAttribute("Aiming", true)
	for _ = 1, 30 do
		mods.Poser.step(R, 1 / 30)
	end
	assert(mods.Poser.status(R):find("joints=6"), "all six R6 joints: " .. mods.Poser.status(R))
	local fake: any = { Character = model, Name = "Test", DisplayName = "Test", UserId = -1 }
	for _, kind in { "Pose", "Listener", "Pacer" } do
		Characters.makeEntity(fake, kind, 20, 30)
		local body = model:FindFirstChild("EntityBody")
		assert(body, kind .. ": entity body welded on")
		assert(model:GetAttribute("Entity") == kind, kind .. ": Entity attribute")
		assert(type(model:GetAttribute("EyeY")) == "number", kind .. ": EyeY")
		local er = EntityRig.attach(body)
		assert(er, kind .. ": the client can attach to the welded body")
		EntityRig.step(er, 1 / 30, { speed = 10 })
		assert((model:GetPivot().Position - Vector3.new(20, 3.2, 30)).Magnitude < 0.5, kind .. ": teleported")
		local head = model:FindFirstChild("Head") :: BasePart
		assert(head.Transparency == 1, kind .. ": avatar hidden")
		Characters.makeSurvivor(fake, -10, 5)
		assert(not model:FindFirstChild("EntityBody"), kind .. ": body removed")
		assert(head.Transparency == 0 and model:GetAttribute("EyeY") == nil, kind .. ": avatar back")
	end
	model:Destroy()
	log("characters: R6 avatar -> Pose/Listener/Pacer -> explorer ok")
end)
check(okChar, "characters: " .. tostring(errChar))

-- 8. the logbook (a stand-in player: guests aren't saved, so no DataStore writes)
local okBook, errBook = pcall(function()
	local Logbook = require(SSS:FindFirstChild("Logbook"))
	local attrs = {}
	local fake: any = { UserId = -1, Parent = game, SetAttribute = function(_, k, v)
		attrs[k] = v
	end }
	Logbook.load(fake)
	local d = Logbook.get(fake)
	assert(d and d.photos == 0, "blank book")
	local isNew, improved, best = Logbook.recordPlace(fake, "vending", 1)
	assert(isNew and not improved and best == 1, "first photo is new")
	isNew, improved, best = Logbook.recordPlace(fake, "vending", 3)
	assert(not isNew and improved and best == 3, "a better shot improves it")
	isNew, improved, best = Logbook.recordPlace(fake, "vending", 2)
	assert(not isNew and not improved and best == 3, "a worse shot keeps the best")
	assert(Logbook.recordEntity(fake, "Pose") == true and Logbook.recordEntity(fake, "Pose") == false, "sightings")
	Logbook.bump(fake, "caught")
	assert(d.caught == 1 and d.photos == 3, "counts")
	assert(attrs.Found == 1 and attrs.Stars == 3, "roster mirror")
	log("logbook ok")
end)
check(okBook, "logbook: " .. tostring(errBook))

-- 9. bot snapshots round-trip
local BotNet = mods.BotNet
local _, back = BotNet.unpack(BotNet.pack(5, { { id = 3, x = 10.5, z = -20.25, yaw = 1, look = 1.5, speed = 13, flags = 5 } }))
check(back[1].id == 3 and math.abs(back[1].x - 10.5) < 0.02, "botnet")

log(if fails == 0 then "ALL PASSED" else fails .. " FAILED")
return table.concat(lines, "\n")
