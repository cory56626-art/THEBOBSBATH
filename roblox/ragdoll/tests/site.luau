-- Run with Lune 0.11 after building the place. Real packed scripts and Roblox instance layout,
-- simulated user input, frame clock and contact events. Studio is still needed for physics.
local r = require("@lune/roblox")
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local place = r.deserializePlace(fs.readFile("build/place.rbxl"))
local sss = place:GetService("ServerScriptService")
local ws = place:GetService("Workspace")
local V, CF = r.Vector3.new, r.CFrame.new
math.randomseed(7)
local rng = {}
function rng:NextNumber(a,b) return (a or 0) + math.random()*((b or 1)-(a or 0)) end
function rng:NextInteger(a,b) return math.random(a,b) end
r.implementMethod("Instance","WaitForChild",function(p,name) return assert(p:FindFirstChild(name)) end)
local holes = {}
r.implementMethod("Terrain","FillBlock",function(_,cf,size,material)
	if material == r.Enum.Material.Air and size.Y == 24 then holes[cf.X] = cf.Z end
end)
for _, op in {"FillBall","SetMaterialColor","Clear","FillCylinder"} do r.implementMethod("Terrain",op,function() end) end
r.Instance.new("Terrain").Parent = ws
local function run(s, mocks)
	local env = { game=place, workspace=ws, script=s, Random={new=function() return rng end},
		require=function(mod) return run(mod) end }
	for k,v in r do env[k] = v end
	for k,v in mocks or {} do env[k] = v end
	return luau.load(s.Source,{environment=env,injectGlobals=true,debugName=s.Name})()
end

local map = run(sss.MapBuild).build()
local site = map.facility
assert(#site.lifts == 2 and #site.switches == 3 and #site.doors == 2)
assert(#site.sets == 12 and #site.rig.supports == 4 and #site.rig.deck == 7)
assert(map.folder.Spawn:IsA("SpawnLocation") and site.counter.Text:find("0 / 3"))
for _, lift in site.lifts do
	local p = lift.floor.CFrame.Position
	assert(holes[p.X] == p.Z and lift.car.PrimaryPart == lift.floor)
	for _, part in map.folder:GetDescendants() do
		if part:IsA("BasePart") and part.CanCollide and not part:IsDescendantOf(lift.car) then
			local v, size = part.CFrame.Position-p,part.Size
			if math.abs(v.X)<size.X/2+6 and math.abs(v.Z)<size.Z/2+6 and math.abs(v.Y+11)<size.Y/2+20 then
				local localPos = part.CFrame:PointToObjectSpace(p)
				-- Avoid false positives for long sideways cylinders and rotated rafters.
				if math.abs(localPos.X) < size.X/2 and math.abs(localPos.Z) < size.Z/2
					and math.abs(part.CFrame.UpVector.Y) > 0.99 then error("Blocked shaft: "..part:GetFullName()) end
			end
		end
	end
end
print("Packed map and shaft cuts passed")

local function signal()
	local s = {}
	function s:Connect(fn) self.fire = fn end
	function s:Wait() return 0.1 end
	return s
end
local function prompt(pos)
	return { Enabled=true, Parent={ Position=pos }, Triggered=signal(), MaxActivationDistance=10 }
end
local function person(x)
	local root = { Position=V(x,3,0), CFrame=CF(x,3,0), Parent=true, Anchored=false }
	local char = {FindFirstChild=function() return root end,FindFirstChildOfClass=function() return { Health=100 } end}
	return { Character=char, root=root }
end
local a,b = person(1),person(-2)
local players = { GetPlayers=function() return {a,b} end }
local tween = {Create=function(_,wall,_,goal) return {Play=function() wall.CFrame=goal.CFrame end} end}
local services = { Players=players, RunService={ Heartbeat=signal() }, TweenService=tween }
local game = { GetService=function(_,key) return services[key] end }
local car = { cf=CF() }
function car:GetPivot() return self.cf end
function car:PivotTo(cf) self.cf = cf end
local lift = { car=car, floor={Position=V()}, ride=prompt(V()), stops={} }
for i,y in {0,-32} do
	lift.stops[i] = { prompt=prompt(V(8,y,0)), gate={Position=V(7,y,0)}, lamp={} }
end
local fake = {lifts={lift}, depth=32, switches={}, secret=prompt(V()), recall=prompt(V()),
	doors={{CFrame=CF()},{CFrame=CF()}}, counter={} }
for i=1,3 do fake.switches[i]={prompt=prompt(V()),lamp={PointLight={}}} end
local noop = function() end
run(sss.SiteControl,{game=game,TweenInfo={new=noop}}).wire(fake,noop,noop)
local top, bottom = lift.stops[1],lift.stops[2]
assert(not top.gate.CanCollide and bottom.gate.CanCollide)
b.root.CFrame = CF(7,3,0)
lift.ride.Triggered.fire(a)
assert(car.cf.Y == 0 and not a.root.Anchored)
b.root.CFrame = CF(-2,3,0)
lift.ride.Triggered.fire(a)
assert(car.cf.Y == -32 and top.gate.CanCollide and not bottom.gate.CanCollide)
assert(a.root.CFrame.Y == -29 and b.root.CFrame.Y == -29 and not a.root.Anchored and not b.root.Anchored)
a.root.Position, a.root.CFrame = V(11,3,0),CF(11,3,0)
top.prompt.Triggered.fire(a)
assert(car.cf.Y == 0 and b.root.CFrame.Y == 3 and bottom.gate.CanCollide)
a.root.Position = V(100,3,0)
fake.switches[1].prompt.Triggered.fire(a)
assert(fake.switches[1].prompt.Enabled)
a.root.Position = V(1,3,0)
for i, switch in fake.switches do
	if i == 3 then assert(fake.doors[1].CFrame.Z == 0) end
	switch.prompt.Triggered.fire(a)
	switch.prompt.Triggered.fire(a)
end
assert(fake.counter.Text == "LOW GRAVITY" and fake.doors[1].CFrame.Z > 10)
fake.secret.Triggered.fire(a)
assert(fake.doors[2].CFrame.Z > 10)
print("Lift passengers, call, obstruction and both secret rooms passed")

local now, queue, sensors, noises = 0, {}, {}, 0
local blocked = true
local function advance(t)
	now = t
	for i,job in table.clone(queue) do
		if now >= job.at then
			queue[i] = nil
			local ok, waitTime = coroutine.resume(job.thread)
			assert(ok,waitTime)
			if waitTime then
				job.at = now+waitTime
				queue[i] = job
			end
		end
	end
end
local function part(x)
	return { Position=V(x,5,0),CFrame=CF(x,5,0), Size=V(8,10,0.3), Anchored=true, Transparency=0.4,
		CanCollide=true, CanQuery=true, Touched=signal(), SetNetworkOwner=noop }
end
local pane = part(0)
local rig = {parts={},supports={},deck={},weight=part(9),prompt=prompt(V())}
for i=1,4 do
	local p = part(i)
	table.insert(rig.parts,p)
	table.insert(rig.supports,p)
end
for i=1,7 do
	local p = part(i+10)
	table.insert(rig.parts,p)
	table.insert(rig.deck,p)
end
local fixtures = {sets={{glass=true,parts={pane}},rig},run=part(20)}
services.PhysicsService = {IsCollisionGroupRegistered=function() return true end,CollisionGroupSetCollidable=noop}
local destruction = run(sss.Destruction,{
	game=game, Instance={new=function() local p = part(10) table.insert(sensors,p) return p end},
	workspace={GetPartBoundsInBox=function() return if blocked then {{Anchored=false}} else {} end},
	task={delay=function(t,fn) table.insert(queue,{at=now+t,thread=coroutine.create(fn)}) end,wait=coroutine.yield},
	OverlapParams={new=function() return {} end},os={clock=function() return now end},
})
destruction.wire(fixtures,noop,{notice=function() noises+=1 end})
local hit = {AssemblyLinearVelocity=V(0,0,16)}
sensors[1].Touched.fire(hit)
assert(pane.CanCollide)
hit.AssemblyLinearVelocity = V(0,0,50)
sensors[1].Touched.fire(hit)
sensors[1].Touched.fire(hit)
assert(not pane.CanCollide and noises == 1)
advance(12)
assert(not pane.CanCollide)
blocked = false
advance(13)
assert(pane.CanCollide and pane.Transparency == 0.4)
sensors[2].Touched.fire(hit)
assert(rig.deck[1].Anchored)
advance(32) -- second post breaks just before the original reset timer
sensors[3].Touched.fire(hit)
assert(not rig.deck[1].Anchored and not rig.prompt.Enabled)
advance(33)
assert(not rig.prompt.Enabled)
advance(36)
assert(rig.deck[1].Transparency == 1)
advance(53)
assert(rig.prompt.Enabled and rig.deck[1].Anchored and rig.deck[1].CanCollide)
rig.prompt.Triggered.fire(a)
assert(not rig.weight.Anchored)
rig.weight.Touched.fire(rig.deck[4])
assert(not rig.deck[4].Anchored)
print("Impact, occupied restoration, staged collapse and drop rig ALL PASSED")
