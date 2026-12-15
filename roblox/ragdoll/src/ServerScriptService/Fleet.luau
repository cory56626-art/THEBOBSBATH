-- Each truck is a single low-centred rigid body with four spring contact patches.
-- The server drives the assembly. Wheels rotate cosmetically on each client.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local RS=game:GetService("ReplicatedStorage")
local R=require(RS:WaitForChild("FleetRules"))
local V,CF,A,C=Vector3.new,CFrame.new,CFrame.Angles,Color3.fromRGB
local M=Enum.Material
local tire,ink,steel,white,red=C(24,26,31),C(43,53,62),C(159,171,183),C(255,245,204),C(239,45,33)
local wheels={V(-3,0,-4),V(3,0,-4),V(-3,0,4),V(3,0,4)}
local Fleet={}
Fleet.__index=Fleet

function Fleet.build(parent,spawn,kind)
	local model=Instance.new("Model")
	local color=C(table.unpack(R.paint[kind]))
	model.Name=({"DustRunner","Roadster","ParcelVan","SandboxPickup"})[kind]
	model:SetAttribute("Fleet",kind)
	local base=Instance.new("Part")
	base.Name,base.Anchored,base.Size="Chassis",true,V(6.55,1.35,12.4)
	base.CFrame,base.Color,base.Material=spawn,ink,M.Metal
	base.CustomPhysicalProperties=PhysicalProperties.new(1.3,0.24,0.06)
	base.RootPriority=100
	base.Parent=model
	model.PrimaryPart=base
	local function add(name,cf,size,col,mat,solid,class)
		local p=Instance.new(class or "Part")
		p.Name,p.Size,p.Color,p.Material=name,size,col,mat or M.Metal
		p.CFrame,p.Massless=base.CFrame*cf,true
		p.CanCollide=solid==true
		p.CanTouch=false
		p.CanQuery=solid==true
		p.Parent=model
		local w=Instance.new("Weld")
		w.Name,w.Part0,w.Part1,w.C0,w.Parent="Mount",base,p,cf,p
		return p
	end
	local function box(name,x,y,z,a,b,c,col,mat,solid)
		return add(name,CF(x,y,z),V(a,b,c),col,mat,solid)
	end
	local function cylinder(name,cf,size,col,mat)
		local p=add(name,cf,size,col,mat)
		p.Shape=Enum.PartType.Cylinder
		return p
	end
	local function seat(x,driver)
		local p=add(driver and "Wheel" or "Passenger",CF(x,1.12,0.22),V(2.3,0.45,2.2),ink,M.Fabric,false,
			driver and "VehicleSeat" or "Seat")
		if driver then
			p.HeadsUpDisplay=false
			p.Torque,p.TurnSpeed=0,0
		end
		box("SeatBack",x,1.94,1.22,2.45,2.3,0.45,ink,M.Fabric)
		box("Headrest",x,3.18,1.22,1.5,0.8,0.38,ink,M.Fabric)
		return p
	end
	local driver=seat(-1.55,true)
	local passenger=seat(1.55,false)
	box("Sill",0,0.69,0,6.8,0.58,12.7,color)
	box("Hood",0,1.25,-4.33,6.85,1.12,4.15,color,M.Metal,true)
	box("Grille",0,1.16,-6.45,3.55,1,0.2,ink)
	for i=1,3 do box("Slat",0,0.6+i*0.27,-6.58,3.1,0.09,0.13,steel) end
	box("Rear",0,0.5,6.42,7.05,0.58,0.34,steel)
	local bumper=box("Bumper",0,0.12,-6.54,7,0.68,0.52,steel,M.Metal,true)
	local glass=add("Windshield",CF(0,3.12,-2.08)*A(-0.22,0,0),V(6.14,2.65,0.16),C(85,166,191),M.Glass)
	glass.Transparency=0.53
	box("Dash",0,1.6,-1.89,6.1,0.7,0.95,ink)
	if kind~=2 then
		box("Roof",0,4.61,0,7.18,0.34,4.8,color,M.Metal,true)
		for _,z in {-1.1,1.1} do box("Rack",0,4.95,z,6.8,0.25,0.24,ink) end
		for i=-1,1 do box("Spot",i*1.35,5.24,-1.16,0.82,0.51,0.49,white,M.Neon) end
	end
	box("Tailgate",0,1.45,6.11,6.84,1.32,0.4,color,M.Metal,true)
	box("Bed",0,1.04,3.85,6.14,0.18,4.4,ink,M.DiamondPlate)
	if kind==3 then
		box("Cargo",0,3.11,3.98,6.5,4.2,4.6,white,M.Metal,true)
		box("Stripe",0,2.9,3.98,6.6,1,4.66,color)
	elseif kind==2 then
		box("Trunk",0,1.64,4,6.65,1,4.7,color,M.Metal,true)
		box("Spoiler",0,2.96,5.7,7,0.24,1.4,ink)
	end
	local brakes={}
	for _,side in {-1,1} do
		box("Lamp",side*2.56,1.3,-6.44,1.42,0.65,0.22,white,M.Neon)
		local back=box("Brake",side*2.67,1.44,6.44,1.04,0.67,0.26,red,M.Neon)
		table.insert(brakes,back)
		box("Door",side*3.25,1.53,0,0.43,1.7,4.34,color,M.Metal,true)
		box("Handle",side*3.51,2,0.78,0.18,0.19,0.9,ink)
		box("Mirror",side*3.76,2.86,-1.54,0.94,0.65,0.45,ink)
		box("BedWall",side*3.2,1.62,4.02,0.49,1.2,4.3,color)
		box("RunningBoard",side*3.48,-0.15,0,0.82,0.34,4.1,steel,M.DiamondPlate)
		add("Pillar",CF(side*3.18,3.14,-2.09)*A(-0.22,0,0),V(0.26,2.88,0.3),ink)
		box("RearPost",side*3.2,3.2,1.87,0.4,2.7,0.35,ink)
		if kind==2 then
			box("SpoilerPost",side*2.3,2.46,5.7,0.25,0.86,0.25,ink)
			box("Stripe",side,1.84,-4.33,0.72,0.05,4,white)
		end
	end
	for i,pos in wheels do
		local side=math.sign(pos.X)
		box("Fender",side*3.22,1.46,pos.Z,1.5,0.42,3.85,ink)
		cylinder("Tyre"..i,CF(side*3.42,-0.25,pos.Z),V(1.22,3.16,3.16),tire,M.Rubber)
		cylinder("Rim"..i,CF(side*4.045,-0.25,pos.Z),V(0.14,2.07,2.07),steel,M.Metal)
		cylinder("Hub"..i,CF(side*4.13,-0.25,pos.Z),V(0.17,1.64,1.64),ink,M.Metal)
		box("Spoke"..i,side*4.245,-0.25,pos.Z,0.12,0.42,1.5,color)
	end
	if kind==3 then
		local body=C(250,177,34)
		box("PilotVest",-1.55,2.32,0.2,1.9,1.86,1.09,body)
		local head=box("PilotHead",-1.55,3.73,0.15,1.26,1.26,1.26,body)
		head.Shape=Enum.PartType.Ball
		box("Visor",-1.55,3.8,-0.31,1.2,0.41,0.52,ink)
		for _,side in {-1,1} do
			local x=-1.55+side*0.87
			box("Hand",x,2.57,-1.1,0.55,0.65,0.61,body)
			box("Arm",x,2.57,-0.45,0.51,0.6,1.32,ink)
		end
	end
	model.Parent=parent
	return {model=model,root=base,home=spawn,kind=kind,seat=driver,passenger=passenger,bumper=bumper,
		glass=glass,brakes=brakes,condition=100,travel=0,lastSpeed=0,throttle=0,steer=0,deadline=0,
		point=1,progress=os.clock(),idle=os.clock(),impactAt=0}
end

local function pilot(v)
	return v.seat.Occupant and Players:GetPlayerFromCharacter(v.seat.Occupant.Parent)
end
local function empty(v)
	return not v.seat.Occupant and not v.passenger.Occupant
end
local function wheelVisible(v,show)
	for _,key in {"Tyre","Rim","Hub","Spoke"} do
		v.model[key..v.lost].Transparency=if show then 0 else 1
	end
end
local function loseWheel(v)
	v.lost=math.random(1,2)
	local loose=v.model["Tyre"..v.lost]:Clone()
	loose:ClearAllChildren()
	loose.Massless,loose.CanCollide,loose.Name=false,true,"LooseWheel"
	loose.CollisionGroup="SiteFragments"
	loose.Parent=workspace
	loose.AssemblyLinearVelocity=v.root.AssemblyLinearVelocity+V(0,14,0)+v.root.CFrame.RightVector*(v.lost==1 and -16 or 16)
	loose.AssemblyAngularVelocity=v.root.CFrame.RightVector*15
	game:GetService("Debris"):AddItem(loose,6)
	wheelVisible(v,false)
end
local function service(v)
	if v.lost then wheelVisible(v,true) v.lost=nil end
	v.condition=100
	v.model:SetAttribute("Condition",100)
	v.glass.Transparency=0.53
	v.bumper.Mount.C0=CF(0,0.12,-6.54)
	v.root.Exhaust.Steam.Enabled=false
end
local function place(v,cf)
	v.model:PivotTo(cf)
	v.root.AssemblyLinearVelocity=Vector3.zero
	v.root.AssemblyAngularVelocity=Vector3.zero
	v.progress,v.idle,v.lastSpeed,v.point=os.clock(),os.clock(),0,1
	service(v)
end
local function exitSeat(v,seat,hum)
	local char=hum.Parent
	local root=char and char:FindFirstChild("HumanoidRootPart")
	if not root or not v.root.Parent or hum.Health<=0 or hum.SeatPart then return end
	if (root.Position-v.root.Position).Magnitude>12 or root.Anchored then return end
	local cast=RaycastParams.new()
	cast.FilterDescendantsInstances={v.model,char}
	cast.RespectCanCollide=true
	local side=seat==v.seat and -1 or 1
	local cf=v.root.CFrame
	local right=cf.RightVector*V(1,0,1)
	if right.Magnitude<0.2 then return end
	right=right.Unit
	local start=cf.Position+V(0,2,0)
	for _,shift in {right*side*7,right*(-side)*7,V(0,6,0)} do
		if not workspace:Blockcast(CF(start),V(3,4.5,3),shift,cast) then
			root.CFrame=CF(start+shift)*root.CFrame.Rotation
			root.AssemblyLinearVelocity=V(0,6,0)
			break
		end
	end
end
local function offerSeat(v,seat,title)
	local pp=Instance.new("ProximityPrompt")
	pp.ActionText,pp.ObjectText,pp.RequiresLineOfSight=title,v.model.Name,false
	pp.HoldDuration,pp.MaxActivationDistance=0.15,10
	pp.KeyboardKeyCode=seat==v.seat and Enum.KeyCode.E or Enum.KeyCode.R
	pp.UIOffset=Vector2.new(0,seat==v.seat and -28 or 30)
	pp.Parent=seat
	local lastRider
	pp.Triggered:Connect(function(p)
		local c=p.Character
		local hum=c and c:FindFirstChildOfClass("Humanoid")
		local root=c and c:FindFirstChild("HumanoidRootPart")
		if not root or root.Anchored or not hum or hum.Health<=0 or hum.SeatPart or seat.Occupant then return end
		if (root.Position-seat.Position).Magnitude>12 then return end
		if v.owner and seat==v.seat and p~=v.owner then return end
		if seat==v.seat then v.throttle,v.steer,v.deadline=0,0,0 end
		seat:Sit(hum)
	end)
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		local previous=lastRider
		lastRider=seat.Occupant
		if previous and not lastRider then task.defer(exitSeat,v,seat,previous) end
		pp.Enabled=seat.Occupant==nil
		v.idle=os.clock()
		if seat==v.seat then
			v.throttle,v.steer,v.deadline=0,0,0
			local p=pilot(v)
			v.model:SetAttribute("Running",p~=nil)
			if p and v.owner and v.owner~=p then seat.Occupant.Sit=false return end
			if p then v.telemetry.log("drive",v.telemetry.tag(p).." driving "..v.model.Name) end
		end
		task.defer(function()
			if v.root.Parent and v.root:CanSetNetworkOwnership() then v.root:SetNetworkOwner(nil) end
		end)
	end)
end

function Fleet:add(spawn,kind,owner)
	local v=Fleet.build(self.folder,spawn,kind)
	v.owner,v.telemetry=owner,self.telemetry
	if owner then v.model:SetAttribute("OwnerId",owner.UserId) end
	local a=Instance.new("Attachment")
	a.Name,a.Position,a.Parent="Exhaust",V(1,1.4,-5),v.model.Chassis
	local smoke=Instance.new("Smoke")
	smoke.Name,smoke.Enabled,smoke.Size,smoke.Opacity,smoke.RiseVelocity="Steam",false,4,0.4,7
	smoke.Parent=a
	local filter=RaycastParams.new()
	filter.FilterType=Enum.RaycastFilterType.Exclude
	filter.FilterDescendantsInstances={v.model,workspace:FindFirstChild("Dummies")}
	filter.RespectCanCollide=true
	v.filter=filter
	if kind==3 then
		v.seat.Disabled=true
		v.model:SetAttribute("Driver","Lou")
	else
		offerSeat(v,v.seat,"Drive")
	end
	offerSeat(v,v.passenger,kind==3 and "Ride with Lou" or "Ride")
	v.root.Anchored=false
	if v.root:CanSetNetworkOwnership() then v.root:SetNetworkOwner(nil) end
	service(v)
	table.insert(self.list,v)
	return v
end

local function autopilot(v,now)
	local cf=v.root.CFrame
	local goal=R.route[v.point]
	local offset=cf:PointToObjectSpace(V(goal[1],cf.Y,goal[2]))
	if offset.Magnitude<9 then
		v.point=v.point%#R.route+1
		v.progress=now
		if v.point==1 or v.point==5 then v.waitUntil=now+3 end
	end
	if now<(v.waitUntil or 0) then return 0,0 end
	if now-v.progress>16 then
		if empty(v) then place(v,v.home) end
		v.progress=now
	end
	local steer=math.clamp(math.atan2(offset.X,-offset.Z)*1.9,-1,1)
	local gas=if math.abs(steer)>0.6 then 0.24 else 0.41
	if now-v.progress>10 and now-v.progress<12 then return -0.45,-steer end
	return gas,steer
end
local function physics(self,v,dt,now)
	local root=v.root
	local cf,pos=root.CFrame,root.Position
	if root.Anchored or root.AssemblyMass==math.huge then return end
	local vel,spin,mass=root.AssemblyLinearVelocity,root.AssemblyAngularVelocity,root.AssemblyMass
	local forward=cf.LookVector
	local speed=vel:Dot(forward)
	local gas,steer=0,0
	local auto=v.kind==3
	if auto then
		gas,steer=autopilot(v,now)
	elseif v.seat.Occupant and v.deadline>now then
		gas,steer=v.throttle,v.steer
	end
	if not empty(v) then v.idle=now end
	if pos.Y < -50 or (pos-V(0,pos.Y,0)).Magnitude>950 then
		place(v,v.home)
		return
	end
	local tipped=cf.UpVector.Y<0.3
	if not tipped then v.upright=now end
	if tipped and now-(v.upright or v.idle)>3.5 then
		local _,yaw=cf:ToOrientation()
		v.model:PivotTo(CF(pos+V(0,4,0))*A(0,yaw,0))
		root.AssemblyAngularVelocity=Vector3.zero
		v.upright=now
		return
	end
	if not auto and not v.owner and empty(v) and now-v.idle>40 and (pos-v.home.Position).Magnitude>14 then
		local clear=true
		for _,other in self.list do
			if other~=v and (other.root.Position-v.home.Position).Magnitude<13 then clear=false end
		end
		if clear then place(v,v.home) return end
	end
	local wheelsDown=0
	if not tipped then
		for i,pt in wheels do
			local spot=cf:PointToWorldSpace(pt)
			local hit=workspace:Raycast(spot+V(0,0.6,0),V(0,-3.05,0),v.filter)
			if hit and hit.Normal.Y>0.48 then
				wheelsDown+=1
				local spring=R.spring(hit.Distance-0.6+(i==v.lost and 0.84 or 0),root:GetVelocityAtPosition(spot).Y,workspace.Gravity)
				root:ApplyImpulseAtPosition(V(0,mass*dt*spring/4,0),spot)
			end
		end
	end
	if wheelsDown>=2 then
		local change,yaw=R.drive(speed,gas,steer,dt,R.speed[v.kind]*(v.lost and 0.36 or 0.5+v.condition/200))
		if v.lost then yaw+=(v.lost==1 and 0.16 or -0.16)*math.clamp(speed/16,-1,1) end
		local sideways=math.clamp(vel:Dot(cf.RightVector),-dt*80,dt*80)
		local impulse=forward*change-cf.RightVector*sideways
		root:ApplyImpulse(V(impulse.X,0,impulse.Z)*mass)
		local tilt=cf.UpVector:Cross(Vector3.yAxis)
		root.AssemblyAngularVelocity=V(spin.X*(1-5*dt)+tilt.X*10*dt,
			spin.Y+(yaw-spin.Y)*math.min(1,dt*12),spin.Z*(1-5*dt)+tilt.Z*10*dt)
	end
	local delta=math.abs(v.lastSpeed)-math.abs(speed)
	v.lastSpeed=speed
	if delta>23 and now>v.impactAt then
		v.impactAt=now+0.8
		v.condition=math.max(0,v.condition-R.impact(delta))
		v.model:SetAttribute("Condition",v.condition)
		v.bumper.Mount.C0=CF(0,0.12,-6.54+0.009*(100-v.condition))*A(0,0,(100-v.condition)*0.0027)
		v.root.Exhaust.Steam.Enabled=v.condition<40
		if v.condition<33 and not v.lost and not auto then loseWheel(v) end
		self.fx("road",{cue="Crash",pos=pos})
		if v.condition<72 and v.glass.Transparency<1 then
			v.glass.Transparency=1
			self.fx("fracture",{kind="glass",size=v.glass.Size,cf=v.glass.CFrame,color=v.glass.Color})
		end
		self.dummies:notice(pos,"wood")
	end
	if math.abs(pos.X-96)<10 and math.abs(pos.Z-121)<15 and math.abs(pos.Y)<6 and v.condition<100 then
		service(v)
		self.fx("road",{cue="Bell",pos=pos})
		local p=pilot(v)
		if p then self.notify(p,"Garage  •  Fully repaired") end
	end
	if wheelsDown>=2 and now>(v.squealAt or 0) and math.abs(speed)>42 and (math.abs(steer)>0.8 or gas*speed<0) then
		self.fx("road",{cue="Skid",pos=pos})
		v.squealAt=now+2.6
	end
	if now>(v.net or 0) then
		v.net=now+0.12
		v.model:SetAttribute("Turn",math.round(steer*10)/10)
		local on=gas*speed<0 or (gas==0 and math.abs(speed)>3)
		if on~=v.braking then
			for _,p in v.brakes do p.Color=on and C(255,75,42) or C(114,19,17) end
			v.braking=on
		end
	end
end
function Fleet.new(remote,fx,dummies,notify,telemetry)
	local self=setmetatable({list={},fx=fx,dummies=dummies,notify=notify,telemetry=telemetry},Fleet)
	local folder=Instance.new("Folder")
	folder.Name,folder.Parent="Fleet",workspace
	self.folder=folder
	self:add(CF(28,2.2,125),1)
	self:add(CF(-49,2.2,140)*A(0,math.pi/2,0),2)
	self:add(CF(119,2.2,152),3)
	self:add(CF(0,2.2,174),1)
	local inputAt={}
	remote.OnServerEvent:Connect(function(p,throttle,steer)
		if throttle=="Exit" then
			local h=p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			local seat=h and h.SeatPart
			if seat and seat:IsDescendantOf(folder) then h.Sit=false end
			return
		end
		if not R.inputValid(throttle,steer) then return end
		local now=os.clock()
		if now<(inputAt[p] or 0) then return end
		inputAt[p]=now+0.033
		for _,v in self.list do
			if pilot(v)==p then
				v.throttle,v.steer,v.deadline=throttle,steer,now+0.55
				return
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p) inputAt[p]=nil end)
	Run.Heartbeat:Connect(function(dt)
		local now=os.clock()
		for i=#self.list,1,-1 do
			local v=self.list[i]
			if not v.model.Parent or not v.root.Parent then
				if v.model.Parent then v.model:Destroy() end
				table.remove(self.list,i)
				if not v.owner then self:add(v.home,v.kind) end
			else
				physics(self,v,math.min(dt,0.055),now)
			end
		end
	end)
	return self
end
return Fleet
