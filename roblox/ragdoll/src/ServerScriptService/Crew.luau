-- A shift is a loop of short visits. Direct wandering stays cheap. Route around
-- obstacles only when an NPC actually stops making progress toward its next stop.
local Players=game:GetService("Players")
local Characters=require(game:GetService("ReplicatedStorage"):WaitForChild("Characters"))
local Paths=game:GetService("PathfindingService")
local Crew={}
local V=Vector3.new
local stops={
	plaza={-9,132,"Greeting arrivals","First shift? Coffee's on the west side."},
	glass={-10,91,"Inspecting the glass","The blue strip gives you a boost."},
	pumps={-101,122,"Checking the pumps","We ran out of diesel. Again."},
	cafe={-106,109,"On coffee break","I ordered this before the last storm."},
	counter={-111,96,"Making coffee","Who ordered six pies?"},
	stock={-90,100,"Stocking shelves","Two crates left to unpack."},
	garage={89,121,"Fixing cars","Drive between the lines for a tune-up."},
	dispatch={38,127,"Checking the fleet","You're driving. I'll call the turns."},
	yard={-31,67,"Inspecting the yard","Did you feel that rumble?"},
	hangar={-153,-13,"Testing equipment","I left my lunch in the lift."},
	apron={-125,-12,"Checking deliveries","Another delivery for Lab Seven."},
	control={-133,155,"Filing reports","Control says the radars are up."},
	crossing={20,72,"Watching traffic","Look both ways."},
}
local routes={
	{"Scout","plaza","glass","yard","pumps"},
	{"Courier","plaza","pumps","stock","dispatch"},
	{"Barista","counter","stock","cafe","counter"},
	{"Clerk","stock","cafe","pumps","control"},
	{"Mechanic","garage","dispatch","crossing","garage"},
	{"Engineer","apron","hangar","apron","cafe"},
	{"Porter","hangar","apron","pumps","cafe"},
	{"Driver","dispatch","garage","crossing","plaza"},
	{"Inspector","glass","yard","control","pumps"},
	{"Spotter","crossing","dispatch","garage","plaza"},
}
-- the jobs, in the order the crew turns up (Dummies.pick)
Crew.JOBS={}
for i,r in routes do Crew.JOBS[i]=r[1] end
local names={"Pip","Nico","Jo","Bea","Milo","Tess","Otis","Rae","Kim","Kit","Remy","Ash","Bo","Jules","Sam","Kai","Finn","Lou"}
local exchange={
	{"Do you still have my keys?","Check the pickup. Again."},
	{"Lunch at the pit stop?","Only if you're buying."},
	{"Any news from the lab?","They lost gravity again."},
	{"You hear that?","Just the garage crew."},
}
local function say(d,text,now,force)
	local c=d.crew
	if not c or not d.model.Parent or (not force and now<c.quiet) then return end
	c.quiet=now+8
	d.model:SetAttribute("Speech",text)
	d.model:SetAttribute("SpeechAt",workspace:GetServerTimeNow())
end
local function label(d,text)
	if d.model:GetAttribute("Thought")~=text then d.model:SetAttribute("Thought",text) end
end
function Crew.release(d)
	local c=d.crew
	if not c then return end
	c.guide=nil
	c.prompt.ActionText="Walk with me"
end
function Crew.attach(d)
	local who=Characters.LIST[d.character]
	-- everyone dresses for their own job; the odd ones (a skeleton, a snowman...) tag along on anyone's round
	local route=routes[table.find(Crew.JOBS,who.job or "") or math.random(#routes)]
	local job=who.job or who.title
	local name=names[(d.id-1)%#names+1]
	d.model:SetAttribute("Callsign",name)
	d.model:SetAttribute("Job",job)
	local pp=Instance.new("ProximityPrompt")
	pp.Name="Invite"
	pp.ActionText="Walk with me"
	pp.ObjectText=name.."  •  "..job
	pp.KeyboardKeyCode=Enum.KeyCode.F
	pp.MaxActivationDistance=7
	pp.HoldDuration=0.28
	pp.RequiresLineOfSight=false
	pp.Parent=d.hrp
	local c={route=route,name=name,hello=who.hello,index=2,quiet=0,ready=0,delay=0,waitUntil=0,stuck=0,
		nextTalk=os.clock()+7,blockedUntil=0,waitFor=0,started=os.clock(),prompt=pp,serial=0}
	d.crew=c
	pp.Triggered:Connect(function(p)
		local now=os.clock()
		local root=p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if not root or (root.Position-d.hrp.Position).Magnitude>9 or now<c.ready or d.state~="stand" or d.heldBy then return end
		c.ready=now+1
		if c.guide and c.guide.Parent and c.guide~=p then say(d,"I'm already walking with someone.",now,true) return end
		if c.guide==p then
			Crew.release(d)
			say(d,"See you on the next shift!",now,true)
		elseif d.attacker==p and now-d.attackerAt<45 then
			say(d,"I remember you. Give me a minute.",now,true)
		else
			c.guide=p
			pp.ActionText="Back to work"
			say(d,c.met==p.UserId and "Back for another lap?" or "I'll come with you!",now,true)
			c.met=p.UserId
		end
	end)
end
function Crew.chat(d,list,now)
	local c=d.crew
	if not c or now<c.nextTalk or now<c.quiet or d.state~="stand" or c.guide then return end
	c.nextTalk=now+4
	for _,b in list do
		local other=b.crew
		if d==b or not other or b.state~="stand" or other.guide or other.alert or now<other.quiet then continue end
		if (b.hrp.Position-d.hrp.Position).Magnitude>11 then continue end
		local lines=exchange[math.random(#exchange)]
		local pal=d.mind.friend==b.id
		say(d,(pal and other.name..", " or "")..lines[1],now)
		c.waitUntil,other.waitUntil=now+3.7,now+3.7
		other.quiet=now+9
		c.nextTalk,other.nextTalk=now+24,now+24
		task.delay(1.85,function()
			if b.model.Parent and d.model.Parent and b.state=="stand" and not other.alert
				and (d.hrp.Position-b.hrp.Position).Magnitude<14 then say(b,lines[2],os.clock(),true) end
		end)
		return
	end
end
local function walk(d,goal,now)
	local c,pos=d.crew,d.hrp.Position
	if not c.target or (c.target-goal).Magnitude>10 then
		c.target,c.points,c.last,c.stuck=goal,nil,pos,now
		c.serial+=1
	end
	if (c.last-pos).Magnitude>2.5 then c.last,c.stuck=pos,now end
	if now-c.stuck>1.6 and now>c.blockedUntil and not c.pending then
		c.blockedUntil,c.stuck,c.pending=now+5,now,true
		local serial=c.serial
		task.spawn(function()
			local ok,points=pcall(function()
				local path=Paths:CreatePath({AgentRadius=2,AgentHeight=5,WaypointSpacing=7})
				path:ComputeAsync(pos,goal)
				if path.Status==Enum.PathStatus.Success then return path:GetWaypoints() end
			end)
			if ok and serial==c.serial then c.points,c.at=points,2 end
			c.pending=false
		end)
	end
	local wp=c.points and c.points[c.at]
	if wp and (wp.Position-pos).Magnitude<4.3 then c.at+=1 wp=c.points[c.at] end
	if wp and wp.Action==Enum.PathWaypointAction.Jump then d.hum.Jump=true end
	d.hum:MoveTo(wp and wp.Position or goal)
end
function Crew.priority(d,now)
	local c=d.crew
	if not c then return false end
	if c.alert then
		label(d,"Taking shelter")
		if d.hum.WalkSpeed>4 then d.hum.WalkSpeed=11 end
		if (c.alert-d.hrp.Position).Magnitude>5 then walk(d,c.alert,now) else d.hum:Move(Vector3.zero) end
		return true
	end
	if d.hrp.Position.Y < -16 then
		label(d,"Visiting the labs")
		if now>=c.waitFor then
			c.waitFor=now+5
			d.hum:MoveTo(d.hrp.Position+V(math.random(-10,10),0,math.random(-10,10)))
		end
		return true
	end
	if c.guide then
		local root=c.guide.Character and c.guide.Character:FindFirstChild("HumanoidRootPart")
		if not root or not c.guide.Parent or (root.Position-d.hrp.Position).Magnitude>100
			or (d.attacker==c.guide and now-d.attackerAt<45) then
			Crew.release(d)
			say(d,"Heading back to work.",now)
		else
			label(d,"Walking with you")
			if d.hum.WalkSpeed>4 then d.hum.WalkSpeed=15 end
			if (root.Position-d.hrp.Position).Magnitude>6 then walk(d,root.Position,now) else d.hum:Move(Vector3.zero) end
			return true
		end
	end
	if now<c.waitUntil then label(d,"Chatting") d.hum:Move(Vector3.zero) return true end
	return false
end
function Crew.routine(d,now)
	local c=d.crew
	if not c then return false end
	local stop=stops[c.route[c.index]]
	local target=V(stop[1]+d.id%3*1.3,2.6,stop[2])
	if now<c.delay then d.hum:Move(Vector3.zero) return true end
	if (d.hrp.Position-target).Magnitude<4.2 or now-c.started>48 then
		if now-c.started<=48 then
			label(d,stop[3])
			say(d,if c.hello and math.random()<0.6 then c.hello[math.random(#c.hello)] else stop[4],now)
			c.delay=now+math.random(5,10)
		end
		c.started=now
		c.index=if c.index==#c.route then 2 else c.index+1
		d.hum:Move(Vector3.zero)
	else
		label(d,"On shift")
		walk(d,target,now)
	end
	return true
end
function Crew.shelter(d,kind,target)
	if not d.crew then return end
	d.crew.alert=target
	if target and d.state=="stand" then
		say(d,({Tornado="Twister! Get inside!",Flood="Water's rising! Get up high!",Quake="Get clear of the buildings!",Meteor="Watch the sky!"})[kind],os.clock(),true)
	end
end
return Crew
