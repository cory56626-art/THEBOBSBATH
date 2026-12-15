-- One permanent pass. No purchase or placement is initiated by joining the game.
local Marketplace=game:GetService("MarketplaceService")
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local V,CF,C=Vector3.new,CFrame.new,Color3.fromRGB
local Sandbox={pass=2123966668}
Sandbox.__index=Sandbox
local footprints={Pickup=V(9,6,15),Dummy=V(4,7,4),Ball=V(6,7,6),Stack=V(11,10,5),Ramp=V(13,5,18)}
local clocks={"Site","Dawn","Noon","Dusk","Night"}
local gravity={1,0.5,0.25,1.5}
local function forceOff(s)
	if s.anchor then s.anchor:Destroy() s.anchor=nil end
end
local function updateGravity(p,s)
	local char=p.Character
	local root=char and char:FindFirstChild("HumanoidRootPart")
	local hum=char and char:FindFirstChildOfClass("Humanoid")
	local scale=gravity[s.gravity]
	if scale==1 or not root or root.Anchored or root.AssemblyMass==math.huge or not hum or hum.Health<=0
		or hum.SeatPart or root:FindFirstChild("GravityLab") or not root.AssemblyRootPart
		or not root.AssemblyRootPart:IsDescendantOf(char) then
		forceOff(s)
		return
	end
	if not s.anchor or s.anchor.Parent~=root then
		forceOff(s)
		local anchor=Instance.new("Attachment")
		anchor.Name,anchor.Parent="SandboxLift",root
		local force=Instance.new("VectorForce")
		force.Attachment0,force.RelativeTo,force.ApplyAtCenterOfMass=anchor,Enum.ActuatorRelativeTo.World,true
		force.Parent=anchor
		s.anchor,s.force=anchor,force
	end
	s.force.Force=V(0,root.AssemblyMass*workspace.Gravity*(1-scale),0)
end

-- Always choose a clear spot on level ground, facing in the owner's direction.
local function spot(p,size)
	local char=p.Character
	local root=char and char:FindFirstChild("HumanoidRootPart")
	local h=char and char:FindFirstChildOfClass("Humanoid")
	if not root or root.Anchored or not h or h.Health<=0 or h.SeatPart then return nil end
	local look=root.CFrame.LookVector*V(1,0,1)
	if look.Magnitude<0.5 then return nil end
	local dir=look.Unit
	local cast=RaycastParams.new()
	cast.FilterDescendantsInstances={char}
	cast.RespectCanCollide=true
	local clearance=OverlapParams.new()
	clearance.RespectCanCollide=true
	for _,angle in {0,0.55,-0.55,1.15,-1.15} do
		local offset=CFrame.Angles(0,angle,0):VectorToWorldSpace(dir)*(10+size.Z*0.55)
		local origin=root.Position+offset
		if math.abs(origin.X)>197 or math.abs(origin.Z)>197 or origin.Y<0 then continue end
		if workspace:Raycast(root.Position,offset,cast) then continue end
		local hit=workspace:Raycast(origin+V(0,4,0),V(0,-14,0),cast)
		if not hit or hit.Normal.Y<0.94 or hit.Position.Y< -1 or hit.Position.Y>2 then continue end
		if not hit.Instance:IsA("Terrain") and not hit.Instance.Anchored then continue end
		local cf=CFrame.lookAt(hit.Position,hit.Position+dir)
		if #workspace:GetPartBoundsInBox(cf*CF(0,size.Y/2+0.35,0),size,clearance)==0 then return cf end
	end
end
local function prop(parent,cf,size,color,kind)
	local part=Instance.new(kind=="Ramp" and "WedgePart" or "Part")
	part.Name,part.Size,part.Color,part.CFrame=kind,size,color,cf
	part.Anchored=kind=="Ramp"
	if kind=="Ball" then
		part.Material,part.Shape=Enum.Material.Rubber,Enum.PartType.Ball
		part.CustomPhysicalProperties=PhysicalProperties.new(0.32,0.28,0.91,1,100)
	elseif kind=="Stack" then
		part.Material=Enum.Material.WoodPlanks
	else
		part.Material=Enum.Material.DiamondPlate
	end
	part.Parent=parent
	if not part.Anchored and part:CanSetNetworkOwnership() then part:SetNetworkOwner(nil) end
end
local function preferences(p,s)
	p:SetAttribute("PersonalRain",s.rain)
	p:SetAttribute("PersonalTime",clocks[s.clock])
	p:SetAttribute("PersonalGravity",gravity[s.gravity])
end
local function busy(v)
	return v and v.model.Parent and (v.seat.Occupant or v.passenger.Occupant)
end
function Sandbox:reset(p,s,leaving)
	forceOff(s)
	s.gravity,s.clock,s.rain=1,1,false
	if not leaving then preferences(p,s) end
	if s.items then s.items:Destroy() s.items=nil end
	local v,d=s.v,s.d
	if v and v.model.Parent then
		if not busy(v) then
			v.model:Destroy()
			s.v=nil
		elseif leaving then
			v.seat.Disabled=true
			task.spawn(function()
				while busy(v) do task.wait(1) end
				if v.model.Parent then v.model:Destroy() end
			end)
		end
	end
	if d and d.model.Parent then
		if not d.heldBy then
			self.dummies:remove(d)
			s.d=nil
		elseif leaving then
			task.spawn(function()
				while d.model.Parent and d.heldBy do task.wait(1) end
				if d.model.Parent then self.dummies:remove(d) end
			end)
		end
	end
	if not leaving then
		if busy(s.v) or (s.d and s.d.model.Parent and s.d.heldBy) then
			self.notify(p,"Reset complete  •  In-use items kept")
		else self.notify(p,"Sandbox reset") end
	end
end
function Sandbox:spawn(p,s,key)
	local size=footprints[key]
	if not size then return end
	if key=="Pickup" and busy(s.v) then self.notify(p,"Let everyone exit your pickup first") return end
	if key=="Dummy" and s.d and s.d.model.Parent and s.d.heldBy then self.notify(p,"Your dummy is in use") return end
	local added=key=="Stack" and 6 or 1
	if key~="Pickup" and key~="Dummy" and s.items and #s.items:GetChildren()+added>18 then
		self.notify(p,"18 prop limit  •  Reset to clear your props")
		return
	end
	local cf=spot(p,size)
	if not cf then self.notify(p,"Stand in an open part of the yard and face a clear space") return end
	if key=="Pickup" then
		if s.v and s.v.model.Parent then s.v.model:Destroy() end
		s.v=self.fleet:add(cf*CF(0,2.3,0),4,p)
	elseif key=="Dummy" then
		if s.d and s.d.model.Parent then self.dummies:remove(s.d) end
		s.d=self.dummies:spawn(cf)
		if not s.d then self.notify(p,"All dummy slots are busy  •  Try again in a moment") return end
	else
		if not s.items then
			s.items=Instance.new("Folder")
			s.items.Name,s.items.Parent="TestProps_"..p.UserId,self.props
		end
		if key=="Ball" then
			prop(s.items,cf*CF(0,5,0),V(5,5,5),C(255,135,32),key)
		elseif key=="Ramp" then
			prop(s.items,cf*CFrame.Angles(0,math.pi,0)*CF(0,2.5,0),size,C(117,98,205),key)
		else
			for i=0,2 do
				for j=0,2-i do
					prop(s.items,cf*CF((j-1+i/2)*3.15,1.6+i*3.02,0),V(3,3,3),i==1 and C(31,151,168) or C(230,154,74),key)
				end
			end
		end
	end
	self.notify(p,key.." placed")
end
function Sandbox:grant(p,s)
	s.owned=true
	p:SetAttribute("SandboxAccess","Owned")
	preferences(p,s)
end
function Sandbox:check(p,s)
	if s.owned or s.checking then return end
	s.checking=true
	local ok,result=pcall(Marketplace.UserOwnsGamePassAsync,Marketplace,p.UserId,Sandbox.pass)
	s.checking=false
	if self.sessions[p]~=s or s.owned then return end
	if ok and result then self:grant(p,s)
	else p:SetAttribute("SandboxAccess",ok and "Available" or "Retry") end
end
function Sandbox:command(p,key)
	local s=self.sessions[p]
	if not s or type(key)~="string" or #key>12 or s.waitUntil>os.clock() then return end
	s.waitUntil=os.clock()+0.22
	if key=="Check" and os.clock()>s.recheck then
		s.recheck=os.clock()+7
		self:check(p,s)
		return
	end
	if not s.owned then return end
	if key=="Reset" then self:reset(p,s,false) return end
	if key=="Gravity" then s.gravity=s.gravity%#gravity+1
	elseif key=="Time" then s.clock=s.clock%#clocks+1
	elseif key=="Rain" then s.rain=not s.rain
	elseif footprints[key] then
		s.waitUntil=os.clock()+1
		self:spawn(p,s,key)
		return
	else return end
	preferences(p,s)
	updateGravity(p,s)
end
function Sandbox.new(remote,props,fleet,dummies,notify)
	local self=setmetatable({sessions={},props=props,fleet=fleet,dummies=dummies,notify=notify},Sandbox)
	remote:SetAttribute("PassId",Sandbox.pass)
	local function join(p)
		if self.sessions[p] then return end
		local s={gravity=1,clock=1,rain=false,waitUntil=0,recheck=0}
		self.sessions[p]=s
		if game.CreatorType==Enum.CreatorType.User and p.UserId==game.CreatorId then
			self:grant(p,s)
		else
			task.spawn(self.check,self,p,s)
		end
	end
	Players.PlayerAdded:Connect(join)
	for _,p in Players:GetPlayers() do join(p) end
	Players.PlayerRemoving:Connect(function(p)
		local s=self.sessions[p]
		if s then self:reset(p,s,true) self.sessions[p]=nil end
	end)
	Marketplace.PromptGamePassPurchaseFinished:Connect(function(p,id,purchased)
		local s=self.sessions[p]
		if s and id==Sandbox.pass and purchased then
			self:grant(p,s)
			notify(p,"Sandbox unlocked")
		end
	end)
	remote.OnServerEvent:Connect(function(p,key) self:command(p,key) end)
	local elapsed=0
	Run.Heartbeat:Connect(function(dt)
		elapsed+=dt
		if elapsed<0.12 then return end
		elapsed=0
		for p,s in self.sessions do
			if s.owned and (s.gravity~=1 or s.anchor) then updateGravity(p,s) end
		end
	end)
	return self
end
return Sandbox
