-- Runs inside a saved version of the place through Open Cloud Luau Execution: a server with the place loaded, no
-- players, no physics, and the game's own scripts not running. Checks what can't be checked outside Roblox:
-- every script compiles, the modules load, the APIs the game uses exist, every weapon model builds, the whole
-- server starts (map, remotes, traps), and a dummy can be built, hit, broken, knocked down, stood up and healed.
--   python3 tools/build_place.py --test && PUBLISHED=false ./tools/publish.sh build/place-test.rbxl
--   python3 tools/run_luau.py tools/test_game.luau <version>
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local SSS = game:GetService("ServerScriptService")
local RunService = game:GetService("RunService")
local DataStoreService = game:GetService("DataStoreService")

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

-- 2. modules load
local mods: { [string]: any } = {}
for _, n in { "Bones", "Anatomy", "Weapons", "Progress", "StormRules", "FleetRules", "WeaponModels", "Sfx", "SoundBank", "Assets",
	"Characters", "Skin", "SkinData", "Gait" } do
	local ok, v = pcall(require, RS:FindFirstChild(n))
	check(ok, "require " .. n .. ": " .. tostring(v))
	mods[n] = v
end
for _, n in { "Ragdoll", "Dummies", "Combat", "MapBuild", "Facility", "SiteControl", "Destruction", "SocialMind", "Traps", "Data", "SelfTest", "Crew", "Fleet", "Disasters", "Sandbox" } do
	local ok, v = pcall(require, SSS:FindFirstChild(n))
	check(ok, "require " .. n .. ": " .. tostring(v))
	mods[n] = v
end

-- 3. APIs, classes and enums the game relies on
for _, cls in { "UnreliableRemoteEvent", "AlignOrientation", "AlignPosition", "BallSocketConstraint", "HingeConstraint",
	"NoCollisionConstraint", "RodConstraint", "UIStroke", "SurfaceGui", "BillboardGui", "ViewportFrame", "Atmosphere",
	"Beam", "Trail", "Explosion", "ProximityPrompt" } do
	check(pcall(Instance.new, cls), "Instance.new " .. cls)
end
check(pcall(function()
	return Enum.ScreenInsets.CoreUISafeInsets
end), "Enum.ScreenInsets.CoreUISafeInsets")
check(pcall(function()
	return Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
end), "BuilderSans ExtraBold")
check(pcall(function()
	return RunService.PreSimulation
end), "RunService.PreSimulation")
check(pcall(function()
	return Enum.HumanoidStateType.FallingDown, Enum.SurfaceGuiSizingMode.PixelsPerStud
end), "enums")
check(type(workspace.BulkMoveTo) == "function", "workspace:BulkMoveTo")
check(pcall(function()
	local u = Instance.new("UnreliableRemoteEvent")
	return u.OnServerEvent
end), "UnreliableRemoteEvent.OnServerEvent")

-- 3b. the interface kit builds every kind of widget the HUD and menus use
local uiMod = game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts")
uiMod = uiMod and uiMod:FindFirstChild("Ui")
local okUi, UiKit = pcall(require, uiMod)
check(okUi, "require Ui: " .. tostring(UiKit))
if okUi then
	local okBuild, errBuild = pcall(function()
		local g = Instance.new("ScreenGui")
		local p = UiKit.panel(g, { Size = UDim2.fromOffset(300, 200), ZIndex = 2 })
		local c = UiKit.card(p, { Size = UDim2.fromOffset(100, 100) })
		local b = UiKit.button(c, "Buy $250", { BackgroundColor3 = UiKit.PANEL2, TextColor3 = UiKit.INK })
		assert(b.TextStrokeTransparency == 1, "dark text has no shadow")
		b.TextColor3 = UiKit.WHITE
		assert(b.TextStrokeTransparency < 1, "light text gets a shadow")
		UiKit.shine(b)
		UiKit.pop(c)
		UiKit.chip(p, "Crawling", UiKit.ORANGE, { LayoutOrder = 2 })
		local t = UiKit.title(p, "Level 2!", { StrokeThickness = 3, TextSize = 40 })
		assert(t:FindFirstChildOfClass("UIStroke").Thickness == 3, "title outline")
		UiKit.gradient(t, UiKit.YELLOW, UiKit.ORANGE)
		UiKit.glyph(p, "🎁")
		UiKit.bar(p, UiKit.GREEN, { Size = UDim2.fromOffset(100, 10) })
		UiKit.icon("pistol", c)
		UiKit.stroke(b, 3, UiKit.INK)
		local strokes = 0
		for _, x in b:GetChildren() do
			if x:IsA("UIStroke") then
				strokes += 1
			end
		end
		assert(strokes == 1, "a button keeps one outline, got " .. strokes)
		assert(UiKit.hex(UiKit.GREEN) == "#54D65C", "hex " .. UiKit.hex(UiKit.GREEN))
		assert(UiKit.money(1234567) == "$1,234,567", UiKit.money(1234567))
		g:Destroy()
	end)
	check(okBuild, "interface kit builds: " .. tostring(errBuild))
end

-- 4. every weapon builds, as a Tool and as a picture
local W = mods.Weapons
local WM = mods.WeaponModels
if W and WM then
	for _, w in W.LIST do
		local ok, tool = pcall(WM.tool, w.id)
		check(ok and tool and tool:FindFirstChild("Handle"), "tool " .. w.id .. ": " .. tostring(tool))
		if ok and tool then
			if w.kind == "gun" or w.kind == "rocket" then
				check(tool:FindFirstChild("Muzzle", true), "muzzle on " .. w.id)
			end
			check(tool:GetAttribute("WeaponId") == w.id, "WeaponId on " .. w.id)
		end
		local ok2, model = pcall(WM.model, w.id)
		check(ok2 and model, "model " .. w.id .. ": " .. tostring(model))
		if ok2 and model then
			local _, size = model:GetBoundingBox()
			check(size.Magnitude > 0.3 and size.Magnitude < 12, ("model %s size %.1f"):format(w.id, size.Magnitude))
		end
	end
end

-- 5. a dummy, on its own, through the things that don't need physics
local function dummyChecks()
	local D, Rag = mods.Dummies, mods.Ragdoll
	local events: { [string]: number } = {}
	local rewards: { [string]: number } = {}
	local folder = Instance.new("Folder")
	folder.Name = "TestDummies"
	folder.Parent = workspace
	local base = Vector3.new(800, 50, 800)
	local floor = Instance.new("Part")
	floor.Anchored = true
	floor.Size = Vector3.new(60, 2, 60)
	floor.Position = base - Vector3.new(0, 1, 0)
	floor.Parent = folder
	local dm = D.new({
		folder = folder,
		spawns = { CFrame.new(base) },
		zones = { { center = base, radius = 10 } },
		stock = 0,
		fx = function(k)
			events[k] = (events[k] or 0) + 1
		end,
		reward = function(_, e)
			rewards[e] = (rewards[e] or 0) + 1
		end,
		shove = function() end,
		notify = function() end,
	})
	local t0 = os.clock()
	local d = dm:spawn(nil, "crash")
	log(("dummy built in %.2fs"):format(os.clock() - t0))
	check(d, "spawn a dummy")
	if not d then
		return
	end
	local m = d.model
	local counts: { [string]: number } = {}
	for _, x in m:GetDescendants() do
		counts[x.ClassName] = (counts[x.ClassName] or 0) + 1
	end
	log(("rig: parts=%d motors=%d ballsockets=%d hinges=%d muscles=%d nocollide=%d animators=%d"):format(
		counts.MeshPart or counts.Part or 0, counts.Motor6D or 0, counts.BallSocketConstraint or 0,
		counts.HingeConstraint or 0, counts.AlignOrientation or 0, counts.NoCollisionConstraint or 0, counts.Animator or 0))
	check((counts.BallSocketConstraint or 0) + (counts.HingeConstraint or 0) == 14, "14 joints (sockets + hinges)")
	check((counts.HingeConstraint or 0) == 4, "4 hinges (elbows, knees)")
	check((counts.Animator or 0) == 0, "no Animator on a dummy")
	-- every character, as it stands: a skinned body in 15 parts with a person's weight, arms and legs that pass through
	-- things until it falls, and Skin and Anatomy that agree with where its body really is
	local C, Skin, Anat = mods.Characters, mods.Skin, mods.Anatomy
	local weights = {}
	for _, key in C.ORDER do
		local one = dm:spawn(CFrame.new(base + Vector3.new(0, 0, 20)), key)
		check(one, "character " .. key)
		if one then
			local skinned, total, solid, bones, off, bad = 0, 0, {}, 0, 0, {}
			for _, p in one.model:GetChildren() do
				if p:IsA("MeshPart") then
					skinned += if p.HasSkinnedMesh then 1 else 0
					total += p.Mass
					if p.CanCollide then
						table.insert(solid, p.Name)
					end
					local f = one.flesh[p.Name]
					local s, c = p.Size, f and f.cf.Position
					if not f or math.abs(c.X) > s.X / 2 or math.abs(c.Y) > s.Y / 2 or math.abs(c.Z) > s.Z / 2 then
						table.insert(bad, p.Name)
					end
					-- a point on the skin is on the part, and what a shot from any side marks is too
					local spots = Skin.spots(key, p.Name)
					for i = 1, 6 do
						local a = i * math.pi / 3
						local from = Vector3.new(math.cos(a) * 3, 0.1 * i, math.sin(a) * 3)
						local at, n = Skin.snap(key, p.Name, s, from * 0.2, -from.Unit)
						if not spots or math.abs(n.Magnitude - 1) > 0.01 or math.abs(at.X) > s.X / 2 + 0.05 or math.abs(at.Y) > s.Y / 2 + 0.05
							or math.abs(at.Z) > s.Z / 2 + 0.05 then
							off += 1
						end
					end
				end
			end
			for _, x in one.model:GetDescendants() do
				bones += if x:IsA("Bone") then 1 else 0
			end
			table.sort(solid)
			local want = 14 * one.stuff.mass
			table.insert(weights, ("%s %.1f"):format(key, total))
			check(skinned == 15, ("%s has %d skinned parts"):format(key, skinned))
			check(math.abs(total - want) < 0.05 * want, ("%s weighs %.2f, meant %.2f"):format(key, total, want))
			check(table.concat(solid, ",") == "Head,LowerTorso,UpperTorso", key .. " solid while standing: " .. table.concat(solid, ","))
			check(bones >= 5, ("%s has %d face bones"):format(key, bones))
			check(#bad == 0, key .. ": flesh outside the part: " .. table.concat(bad, ","))
			check(off == 0, ("%s: %d marks off the skin"):format(key, off))
			dm:remove(one)
		end
	end
	log("weights: " .. table.concat(weights, ", "))
	local seen, odd = {}, 0
	for _ = 1, 40 do
		local k = dm:pick()
		seen[k] = (seen[k] or 0) + 1
		odd += if C.LIST[k].job then 0 else 1
	end
	check(odd == 16, ("16 of 40 are the odd ones: %d"):format(odd))
	for _, k in C.ORDER do
		check(seen[k], "everyone gets a turn: " .. k)
	end
	check(m:GetAttribute("State") == "stand", "starts standing: " .. tostring(m:GetAttribute("State")))
	check(#tostring(m:GetAttribute("Bones")) == 15, "Bones attribute: " .. tostring(m:GetAttribute("Bones")))
	-- break a femur with a bat
	local thigh = d.rig.parts.LeftUpperLeg
	for _ = 1, 4 do
		dm:hit(d, thigh, 40, "blunt", Vector3.new(1, 0, 0), 50, thigh.Position, nil, "bat")
	end
	log("after 4 bat hits: Broken=" .. tostring(m:GetAttribute("Broken")) .. " Bones=" .. tostring(m:GetAttribute("Bones"))
		.. " State=" .. tostring(m:GetAttribute("State")) .. " Mobility=" .. tostring(m:GetAttribute("Mobility")))
	check(tostring(m:GetAttribute("Broken")):find("Left Femur"), "the femur broke")
	check(d.rig.ragdolled, "it went down")
	check((events.hit or 0) >= 4 and (events.bone or 0) >= 1, "hit and bone fx")
	-- the body's joints are physical now
	local motorsOn, consOn = 0, 0
	for _, j in d.rig.joints do
		if j.motor.Enabled then
			motorsOn += 1
		end
		if j.con.Enabled then
			consOn += 1
		end
	end
	check(motorsOn == 0 and consOn == 14, ("ragdoll joints: motors on %d, constraints on %d"):format(motorsOn, consOn))
	-- a few ticks of its mind and body
	local ok, err = pcall(function()
		for _ = 1, 20 do
			dm:update(0.1)
		end
	end)
	check(ok, "update: " .. tostring(err))
	-- standing it up gives the get-up blend for every joint and the root
	local blend = Rag.stand(d.rig, CFrame.new(base + Vector3.new(0, 3, 0)))
	local n = 0
	for _ in blend do
		n += 1
	end
	check(blend.Root and blend.LeftHip and blend.Neck, "get-up blend has Root, LeftHip, Neck")
	log("get-up blend joints: " .. n)
	-- a blast, then the medkit
	ok, err = pcall(function()
		dm:blast(d.hrp.Position, 16, 90, 130, nil, "grenade")
		dm:heal(d, nil)
	end)
	check(ok, "blast + heal: " .. tostring(err))
	log("after blast + heal: Broken=" .. tostring(m:GetAttribute("Broken")) .. " Health=" .. tostring(m:GetAttribute("Health"))
		.. " State=" .. tostring(m:GetAttribute("State")))
	-- the hidden anatomy, on a real rig: shots traced from outside the body, in the part's own frame
	local function shoot(dd: any, partName: string, from: Vector3, aim: Vector3, power: number?)
		-- (Anatomy's own frame: the middle of the flesh, not of the part with its clothes on)
		local cf = dd.rig.parts[partName].CFrame * dd.flesh[partName].cf
		local o = cf:PointToWorldSpace(from)
		local dir = (cf:PointToWorldSpace(aim) - o).Unit
		local path, part, at = dm:trace(dd, o, dir, power or 3.2, 0)
		if part and at then
			dm:hit(dd, part, 30, "bullet", dir, 22, at, nil, "pistol", path.hits)
		end
		local names = {}
		for _, h in path.hits do
			table.insert(names, h.def.id)
		end
		return part, table.concat(names, ",")
	end
	ok, err = pcall(function()
		local d2 = dm:spawn(nil, "crash")
		local part, through = shoot(d2, "Head", Vector3.new(0, 0.15, -6), Vector3.new(0, 0.15, 0))
		log(("forehead shot: in through %s, hit %s; state=%s cause=%s"):format(part and part.Name or "-", through,
			d2.state, tostring(d2.model:GetAttribute("Cause"))))
		check(part and part.Name == "Head" and through:find("brain"), "forehead shot reaches the brain")
		check(d2.state == "dead" and d2.model:GetAttribute("Cause") == "Shot through the brain", "a headshot kills")
		local d3 = dm:spawn(nil, "crash")
		part, through = shoot(d3, "LowerTorso", Vector3.new(0, 0, 6), Vector3.new(0, 0, 0))
		log(("lower back shot: in through %s, hit %s; paralysis=%s mobility=%s state=%s"):format(part and part.Name or "-",
			through, tostring(d3.model:GetAttribute("Paralysis")), tostring(d3.model:GetAttribute("Mobility")), d3.state))
		check(through:find("cordL"), "lower back shot reaches the spinal cord")
		check(d3.model:GetAttribute("Paralysis") == "legs" and d3.model:GetAttribute("Mobility") == "crawl",
			"a lower spine shot paralyses the legs")
		check(d3.rig.limp.LeftHip and d3.rig.limp.RightKnee and not d3.rig.limp.LeftShoulder, "paralysed legs go limp, arms don't")
		check(d3.state == "down", "and it goes down: " .. d3.state)
		for _ = 1, 6 do
			dm:update(0.1)
		end
		local awake = mods.Bones.awake(d3.body)
		log(("after 0.6s down: crawling=%s awake=%s"):format(tostring(d3.crawl ~= nil), tostring(awake)))
		check(d3.crawl ~= nil or not awake, "a dummy with paralysed legs drags itself along")
		local d4 = dm:spawn(nil, "crash")
		part = shoot(d4, "RightUpperArm", Vector3.new(0.42, 0, -6), Vector3.new(0.42, 0, 0))
		check(part == nil, "a shot past the visible arm misses: " .. tostring(part and part.Name))
		check((events.vital or 0) >= 2, "vital fx fired: " .. tostring(events.vital))
	end)
	check(ok, "anatomy on a rig: " .. tostring(err))
	local ev = {}
	for k, v in events do
		table.insert(ev, k .. "=" .. v)
	end
	table.sort(ev)
	log("fx: " .. table.concat(ev, " "))
	folder:Destroy()
end
local ok, err = pcall(dummyChecks)
check(ok, "dummy checks crashed: " .. tostring(err))

-- 6. the whole server starts: map, remotes, traps, data
local hb = 0
local conn = RunService.Heartbeat:Connect(function()
	hb += 1
end)
local mainOk, mainErr = pcall(function()
	require(SSS:FindFirstChild("MainRun"))()
end)
check(mainOk, "server start: " .. tostring(mainErr))
local net = RS:FindFirstChild("Net")
check(net, "Net remotes")
if net then
	for _, n in { "Use", "Hold", "Request", "Fx", "State", "Notify", "Shove", "Drive", "Sandbox" } do
		check(net:FindFirstChild(n), "remote " .. n)
	end
end
local map = workspace:FindFirstChild("TestSite7") or workspace:FindFirstChild("Map")
local facility = map and map:FindFirstChild("ResearchDivision")
check(facility, "research wing")
local fleet=workspace:FindFirstChild("Fleet")
check(fleet and #fleet:GetChildren()==4, "four civilian vehicles")
if fleet then
	local van=false
	for _,v in fleet:GetChildren() do
		check(v.PrimaryPart and v.PrimaryPart.Name=="Chassis" and not v.PrimaryPart.Anchored,"free chassis")
		check(v:FindFirstChildOfClass("VehicleSeat") and v:FindFirstChildOfClass("Seat"),"driver and passenger")
		check(v:FindFirstChild("Spoke4") and v:GetAttribute("Condition")==100,"ready for a drive")
		if v:GetAttribute("Driver")=="Lou" then van=true end
	end
	check(van,"delivery driver")
end
check(map and map:FindFirstChild("PitStop"), "pit stop")
check(workspace:FindFirstChild("Weather"),"weather replication")
if facility then
	local panes, sensors, cabins = 0,0,0
	for _, item in facility:GetDescendants() do
		if item.Name == "Cabin" and item:IsA("Model") and item.PrimaryPart then cabins += 1 end
		if item.Name == "ImpactSensor" then sensors += 1 end
		if item:GetAttribute("Fracture") == "glass" then panes += 1 end
	end
	check(panes == 11 and sensors == 15 and cabins == 2, "glass, contacts and lifts")
end
local parts = 0
for _, x in workspace:GetDescendants() do
	if x:IsA("BasePart") then
		parts += 1
	end
end
log(("workspace parts after start: %d; map folder: %s"):format(parts, tostring(map and map.Name)))
local prompts = 0
for _, x in workspace:GetDescendants() do
	if x:IsA("ProximityPrompt") then
		prompts += 1
	end
end
log("prompts: " .. prompts)
check(prompts >= 9, "trap prompts (dispenser, lifts, sled, ...)")
local spawnFound = false
for _, x in workspace:GetDescendants() do
	if x:IsA("SpawnLocation") then
		spawnFound = true
	end
end
check(spawnFound, "spawn location")
local sled = map and map:FindFirstChild("Sled", true)
check(sled and sled:FindFirstChildWhichIsA("PrismaticConstraint", true), "crash sled on its slide")
task.wait(6)
-- the desert: the ground meets the pads (y = 0) and the mesas stand up out of it
local tparams = RaycastParams.new()
tparams.FilterType = Enum.RaycastFilterType.Include
tparams.FilterDescendantsInstances = { workspace.Terrain }
local groundHit = workspace:Raycast(Vector3.new(60, 80, 100), Vector3.new(0, -160, 0), tparams)
log("terrain inside the fence at y=" .. (groundHit and string.format("%.2f", groundHit.Position.Y) or "nothing"))
check(groundHit and math.abs(groundHit.Position.Y) < 0.6, "terrain floor at y=0")
for _, xz in { {-188,-12}, {-164,172}, {-136,83} } do
	local rock = workspace:Raycast(Vector3.new(xz[1], xz[2]==83 and -21 or 1, xz[2]), Vector3.new(0,-31,0), tparams)
	check(not rock, "terrain blocks the lab or lift at "..tostring(xz[1]))
end
local highest = -100
for a = 0, 359, 3 do
	for d = 780, 1350, 60 do
		local r = workspace:Raycast(Vector3.new(math.cos(math.rad(a)) * d, 400, math.sin(math.rad(a)) * d),
			Vector3.new(0, -500, 0), tparams)
		if r and r.Position.Y > highest then
			highest = r.Position.Y
		end
	end
end
log(("tallest terrain out in the desert: %.0f studs"):format(highest))
check(highest > 60, "mesas")
conn:Disconnect()
log(("heartbeats in ~6s: %d"):format(hb))
local folder = workspace:FindFirstChild("Dummies")
log("dummies stocked: " .. (folder and #folder:GetChildren() or -1))
if folder then
	local npc=folder:GetChildren()[1]
	check(npc and npc:GetAttribute("Job") and npc:GetAttribute("Callsign") and npc:FindFirstChild("Invite",true),"NPC jobs and invitations")
end
local status = _G.GameStatus
if type(status) == "function" then
	log("status: " .. tostring(status()))
end
check(math.abs(workspace.Gravity - require(RS.Physics).GRAVITY) < 0.01, "gravity matches Physics.GRAVITY")

-- Instantiate the new systems against a separate scene. No live player or purchase is needed.
local integration,reason=pcall(function()
	local storms=require(SSS.Disasters)
	local SM=require(SSS.Sandbox)
	local sound=require(RS.Sfx)
	local R=require(RS.StormRules)
	check(net.Sandbox:GetAttribute("PassId")==2123966668 and SM.pass==2123966668,"sandbox pass binding")
	local emitter=Instance.new("ParticleEmitter")
	emitter.Squash=NumberSequence.new(-2.2)
	emitter.Orientation=Enum.ParticleOrientation.VelocityParallel
	emitter:Destroy()
	local scene=Instance.new("Folder")
	scene.Parent=workspace
	local char=Instance.new("Model")
	char.Parent=scene
	local root=Instance.new("Part")
	root.Name,root.Position,root.Parent="HumanoidRootPart",Vector3.new(45,3,164),char
	local hum=Instance.new("Humanoid")
	hum.Parent=char
	local s={owned=false,recheck=0,waitUntil=0,clock=1,gravity=1,rain=false}
	local p={Character=char, UserId=-1, SetAttribute=function(t,k,v) t[k]=v end}
	local function noop() end
	local kit=setmetatable({sessions={[p]=s},props=scene,notify=noop},SM)
	kit:command(p,"Gravity")
	check(s.gravity==1 and not s.anchor,"unowned sandbox request ignored")
	kit:grant(p,s)
	s.waitUntil=0
	kit:command(p,"Gravity")
	check(s.gravity==2 and p.PersonalGravity==0.5 and workspace.Gravity==120,"personal gravity")
	s.waitUntil=0
	kit:command(p,"Time")
	check(p.PersonalTime=="Dawn","personal time")
	s.waitUntil=0
	kit:command(p,"Rain")
	check(p.PersonalRain==true,"personal weather")
	kit:spawn(p,s,"Stack")
	check(s.items and #s.items:GetChildren()==6,"sandbox six test crates")
	local other=Instance.new("Folder")
	other.Parent=scene
	local held=Instance.new("Model")
	held.Parent=other
	s.d={heldBy=true,model=held}
	s.v={seat={Occupant=true},passenger={},model=other}
	kit:reset(p,s,false)
	check(other.Parent==scene and held.Parent==other,"occupied pickup and held NPC protected")
	s.v,s.d=nil,nil
	other:Destroy()
	check(s.items==nil and p.PersonalTime=="Site" and not p.PersonalRain and not s.anchor and s.gravity==1,"reset controls and props")
	local v=mods.Fleet.build(scene,CFrame.new(28,2,180),4)
	check(v.model.Name=="SandboxPickup" and v.seat and v.passenger,"private pickup construction")
	local testSound=sound.loop("Road","Engine",root,{volume=0})
	check(testSound and testSound.Looped and testSound.PlaybackRegion==testSound.LoopRegion,"loop region")
	local rock,fractures=0,0
	local mirror=Instance.new("Folder")
	mirror.Parent=scene
	local pane=Instance.new("Part")
	pane.Anchored,pane.Position,pane.Parent=true,Vector3.new(0,1,110),scene
	local set={glass=true,parts={pane},fracture=function() fractures+=1 end}
	local storm=setmetatable({map={props=scene,facility={sets={set}}},fleet={list={v}},dummies={list={}},folder=mirror,
		telemetry={log=noop},fx=function(key) if key=="fall" then rock+=1 end end},storms)
	for _,name in R.cycle do
		storm:begin(name,100,0)
		storm:step(91,0.1)
		check(mirror:GetAttribute("Kind")==name,"storm warning "..name)
		for i=0,R.length[name]*10 do storm:step(100+i/10,0.1) end
		check(mirror:GetAttribute("Kind")=="" and not storm.kind,"storm ended "..name)
	end
	log("Checked non-owner denial, five personal settings and placement/reset, held objects, storm cycles and "..rock.." meteor impacts")
	check(rock==18 and fractures>=2,"impacts and damage "..rock.."/"..fractures)
	scene:Destroy()
end)
check(integration,"road, sandbox and weather integration "..tostring(reason))

-- 7. the save store answers
local dsOk, dsErr = pcall(function()
	return DataStoreService:GetDataStore("BonebreakData_v1"):GetAsync("u1")
end)
check(dsOk, "DataStore read: " .. tostring(dsErr))

log(if fails == 0 then "ALL PASSED" else fails .. " FAILED")
return table.concat(lines, "\n")
