local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Crew=require(script.Parent:WaitForChild("Crew"))
local R=require(game:GetService("ReplicatedStorage"):WaitForChild("StormRules"))
local V=Vector3.new
local Storm={}
Storm.__index=Storm
local function shelter(d,i,kind)
	local right=d.hrp.Position.X>0
	local offset=V(i%4*2,0,i%3*2)
	if kind=="Flood" then return V(-3,13,-61)+offset end
	if kind=="Quake" then return V(right and 42 or -46,2,155)+offset end
	return (right and V(89,2,116) or V(-102,2,110))+offset
end
function Storm:begin(kind,start,seed)
	self.kind,self.start,self.seed=kind,start,seed
	self.nextRock,self.pulse=0,-1
	self.folder:SetAttribute("Seed",seed)
	self.folder:SetAttribute("Start",start)
	self.folder:SetAttribute("Kind",kind)
	self.telemetry.log("weather",kind.." warning")
end
function Storm:finish(now)
	self.kind=nil
	self.folder:SetAttribute("Kind","")
	for _,d in self.dummies.list do Crew.shelter(d,nil,nil) end
	self.nextAt=now+76
end
local function gather(self)
	local seen={}
	local function add(part,class)
		if not part or not part.Parent or part.Anchored then return end
		local root=part.AssemblyRootPart
		if not root or seen[root] or root.Anchored then return end
		local pos=root.Position
		if pos.Y< -2 or pos.Y>65 or math.abs(pos.X)>222 or math.abs(pos.Z)>222 then return end
		if root.AssemblyMass<1e5 then seen[root]=class end
	end
	for _,v in self.fleet.list do add(v.root,"auto") end
	for _,p in Players:GetPlayers() do
		local c=p.Character
		local h=c and c:FindFirstChildOfClass("Humanoid")
		if h and not h.SeatPart then add(c:FindFirstChild("HumanoidRootPart"),"person") end
	end
	for _,d in self.dummies.list do
		if not d.heldBy and d.state~="dead" then add(d.hrp,"person") end
	end
	for _,p in self.map.props:GetDescendants() do
		if p:IsA("BasePart") then add(p,"prop") end
	end
	return seen
end
local function fracture(self,center,radius,rig)
	for _,set in self.map.facility.sets do
		local part=set.parts[1]
		if not set.fracture or not part or part.Position.Y<0 then continue end
		if (set.glass or rig) and (part.Position-center).Magnitude<=radius then
			set.fracture()
		end
	end
end
local function impulse(root,delta)
	if delta.Magnitude>0 and root.AssemblyLinearVelocity.Magnitude<125 then
		root:ApplyImpulse(delta*root.AssemblyMass)
	end
end
function Storm:step(now,dt)
	local t,kind=now-self.start,self.kind
	if t>=R.length[kind] then self:finish(now) return end
	for i,d in self.dummies.list do
		if d.crew and not d.crew.alert and d.hrp.Parent then Crew.shelter(d,kind,shelter(d,i,kind)) end
	end
	if t<0 then return end
	if kind=="Meteor" then
		local x,z,at=R.landing(self.nextRock,self.seed)
		if t<at then return end
		self.nextRock+=1
		local center=V(x,1,z)
		self.fx("fall",{pos=center})
		fracture(self,center,28,true)
		for root,class in gather(self) do
			local off=root.Position-center
			local f=math.max(0,1-off.Magnitude/34)
			if f>0 then impulse(root,(off+V(0,12,0)).Unit*f*(class=="auto" and 37 or 63)) end
		end
	elseif kind=="Quake" then
		local n=R.pulse(t)
		if n==self.pulse then return end
		self.pulse=n
		local center=V(0,3,0)
		if n==2 or n==5 then fracture(self,center,245,n==5) end
		for root,class in gather(self) do
			if root.Position.Y<9 then
				impulse(root,V(14*math.cos(n*7.9),class=="auto" and 17 or 25,11*math.sin(n*5)))
			end
		end
	elseif kind=="Tornado" then
		local x,z=R.funnel(t)
		local center=V(x,0,z)
		fracture(self,center,40,false)
		for root,class in gather(self) do
			local pos=root.Position
			local off=center-V(pos.X,0,pos.Z)
			local r=off.Magnitude
			if r>=71 or r<0.001 then continue end
			local dir=off.Unit
			local pull=1-r/71
			local vel=root.AssemblyLinearVelocity
			local lift=math.max(0,math.min(286,(43-pos.Y)*16-vel.Y*3))
			local accel=dir*95+V(dir.Z,0,-dir.X)*120+V(0,lift,0)-V(vel.X,0,vel.Z)*1.8
			impulse(root,accel*dt*pull*(class=="auto" and 0.92 or 1))
		end
	elseif kind=="Flood" then
		local level=R.tide(t)
		for root,class in gather(self) do
			local y=root.Position.Y
			local depth=level-y+(class=="auto" and 0.8 or 0)
			if depth< -0.65 or level<0.2 then continue end
			local vel=root.AssemblyLinearVelocity
			local lift=math.clamp(workspace.Gravity+depth*60-vel.Y*8,0,workspace.Gravity+165)
			impulse(root,V(math.cos(t)*9-vel.X*0.35,lift,-24-vel.Z*0.5)*dt)
		end
	end
end
function Storm.new(map,fleet,dummies,fx,telemetry)
	local folder=Instance.new("Folder")
	folder.Name,folder.Parent="Weather",workspace
	local self=setmetatable({folder=folder,map=map,fleet=fleet,dummies=dummies,fx=fx,telemetry=telemetry},Storm)
	local elapsed,index=0,0
	self.connection=Run.Heartbeat:Connect(function(dt)
		elapsed+=dt
		if elapsed<0.1 then return end
		dt,elapsed=math.min(0.15,elapsed),0
		local now=workspace:GetServerTimeNow()
		if self.kind then self:step(now,dt) return end
		if #Players:GetPlayers()==0 then self.nextAt=nil return end
		self.nextAt=self.nextAt or now+8
		if now>=self.nextAt then
			local kind=R.cycle[index%#R.cycle+1]
			self:begin(kind,now+R.lead,index)
			index+=1
		end
	end)
	return self
end
return Storm
