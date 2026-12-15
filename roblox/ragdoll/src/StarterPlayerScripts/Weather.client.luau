-- Each effect is reconstructed from the two server timestamps, even on late join.
local RS=game:GetService("ReplicatedStorage")
local Run=game:GetService("RunService")
local Lighting=game:GetService("Lighting")
local Tween=game:GetService("TweenService")
local Debris=game:GetService("Debris")
local Ui=require(script.Parent:WaitForChild("Ui"))
local R=require(RS:WaitForChild("StormRules"))
local state=workspace:WaitForChild("Weather")
local V,CF,A,C=Vector3.new,CFrame.new,CFrame.Angles,Color3.fromRGB
local sg,scale=Ui.screen("Weather",2)
local banner=Ui.panel(sg,{Size=UDim2.fromOffset(254,49),AnchorPoint=Vector2.new(0.5,0),Position=UDim2.new(0.5,0,0,4),Visible=false},12)
local title=Ui.title(banner,"",{TextSize=18,TextColor3=Ui.YELLOW,Size=UDim2.new(1,0,0,24)})
local hint=Ui.label(banner,"",{TextSize=14,TextColor3=Ui.WHITE,Position=UDim2.fromOffset(0,23),Size=UDim2.new(1,0,0,20)})
local function fitBanner()
	local compact=Ui.room(scale).X<795
	banner.Position=UDim2.new(0.5,0,0,compact and 66 or 4)
end
scale:GetPropertyChangedSignal("Scale"):Connect(fitBanner)
fitBanner()
local world=Instance.new("Folder")
world.Name,world.Parent="LocalWeather",workspace
local grading=Instance.new("ColorCorrectionEffect")
grading.Name,grading.Enabled,grading.Parent="StormLight",false,Lighting
local kind,water,rock,disc,anchor
local swirl,foam={},{}
local rng=Random.new(47)
local function item(color,size,fade,shape,mat)
	local p=Instance.new("Part")
	p.Anchored,p.CastShadow,p.CanCollide,p.CanTouch,p.CanQuery=true,false,false,false,false
	p.Size,p.Color,p.Transparency,p.Material=size,color,fade,mat or Enum.Material.SmoothPlastic
	if shape then p.Shape=shape end
	p.Parent=world
	return p
end
local function mist(color,size,speed,rate,parent,lifetime)
	local e=Instance.new("ParticleEmitter")
	e.Texture="rbxasset://textures/particles/smoke_main.dds"
	e.Color=ColorSequence.new(color)
	e.Size=NumberSequence.new(size,size*1.6)
	e.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,0.85),NumberSequenceKeypoint.new(0.24,0.38),NumberSequenceKeypoint.new(1,1)})
	e.Lifetime,e.Rate,e.Speed=NumberRange.new(lifetime),rate,NumberRange.new(speed)
	e.Rotation,e.RotSpeed=NumberRange.new(-180,180),NumberRange.new(-140,-85)
	e.LightInfluence=0.45
	e.Parent=parent
	return e
end
local ball,cylinder=Enum.PartType.Ball,Enum.PartType.Cylinder
local function change(nextKind)
	world:ClearAllChildren()
	table.clear(swirl)
	table.clear(foam)
	kind=nextKind
	banner.Visible=kind~=""
	grading.Enabled=banner.Visible
	if kind=="" then return end
	hint.Text=R.hints[kind]
	grading.TintColor3=if kind=="Meteor" then C(255,203,170) elseif kind=="Quake" then C(255,222,179) else C(179,204,226)
	grading.Saturation,grading.Contrast=-0.2,0.08
	if kind=="Tornado" then
		anchor=item(C(0,0,0),V(1,1,1),1)
		for i=0,13 do
			local layer=Instance.new("Attachment")
			layer.Parent=anchor
			local k=i/13
			local width=14+64*k*k
			local e=mist(C(130-i*6,119-i*5,105-i*3),width,8,10,layer,0.6)
			e.Acceleration=V(0,22,0)
			e.SpreadAngle=Vector2.new(20,20)
			e.LockedToPart=true
			table.insert(swirl,{part=layer,k=k,cloud=true})
		end
		for i=1,48 do
			local p=item(i%4==0 and C(194,122,55) or C(68,57,54),V(0.45,0.52,rng:NextNumber(0.8,4)),0.09)
			table.insert(swirl,{part=p,k=rng:NextNumber(),index=i})
		end
	elseif kind=="Flood" then
		water=item(C(42,123,152),V(450,10,450),0.34,nil,Enum.Material.Glass)
		water.Reflectance=0.11
		for i=1,56 do
			table.insert(foam,{part=item(C(168,211,216),V(rng:NextNumber(3,21),0.1,rng:NextNumber(0.3,1.2)),0.43),
				x=rng:NextNumber(-214,214),z=rng:NextNumber(0,440)})
		end
	elseif kind=="Meteor" then
		rock=item(C(255,159,55),V(7,7,7),1,ball,Enum.Material.Neon)
		local fire=Instance.new("Fire")
		fire.Size,fire.Heat,fire.Parent=18,19,rock
		mist(C(93,78,71),9,2,48,rock,1.1)
		disc=item(C(255,102,31),V(0.24,45,45),1,cylinder,Enum.Material.Neon)
		disc.CFrame,rock.CFrame=CF(0,700,0),CF(0,700,0)
	elseif kind=="Quake" then
		for i=1,16 do
			local a=math.pi*i/8
			local p=item(C(0,0,0),V(8,1,8),1)
			p.Position=V(110*math.cos(a),0.35,110*math.sin(a))
			mist(C(202,164,123),9,11,6,p,1.75).SpreadAngle=Vector2.new(48,48)
		end
	end
end
RS.Net.Fx.OnClientEvent:Connect(function(name,info)
	if name~="fall" then return end
	local ring=item(C(255,190,85),V(0.6,4,4),0.12,cylinder,Enum.Material.Neon)
	ring.CFrame=CF(info.pos)*A(0,0,math.pi/2)
	Tween:Create(ring,TweenInfo.new(0.6),{Size=V(0.3,70,70),Transparency=1}):Play()
	mist(C(150,110,83),12,19,0,ring,1.7):Emit(18)
	Debris:AddItem(ring,2)
end)
local elapsed=0
Run.Heartbeat:Connect(function(dt)
	elapsed+=dt
	if elapsed<1/30 then return end
	elapsed=0
	local new=state:GetAttribute("Kind") or ""
	if kind~=new then change(new) end
	if new=="" then return end
	local t=workspace:GetServerTimeNow()-(state:GetAttribute("Start") or 0)
	local countdown=t<0 and math.ceil(-t) or math.max(0,math.ceil(R.length[kind]-t))
	title.Text=R.names[kind]..(t<0 and " IN " or "   •   ")..countdown.."s"
	local light=math.clamp(math.min((t+9)/6,(R.length[kind]-t)/3),0,1)
	grading.Brightness=light*(kind=="Quake" and -0.03 or -0.13)
	if kind=="Tornado" then
		local x,z=R.funnel(t)
		anchor.CFrame=CF(x,0,z)
		for _,s in swirl do
			if s.cloud then
				s.part.Position=V(6*s.k*math.cos(t+s.k*5),s.k*105,10*s.k*math.sin(t*1.3+s.k*4))
			else
				local k=(s.k+t*0.2)%1
				local a=t*4.8+s.index
				local r=10+k*k*43
				s.part.CFrame=CF(x+math.cos(a)*r,k*99,z+math.sin(a)*r)*A(a,-a,k*7)
			end
		end
	elseif kind=="Flood" then
		local h=R.tide(t)
		water.CFrame=CF(0,h-5,0)
		for i,f in foam do f.part.CFrame=CF(f.x,h+0.08+math.sin(i+t*2)*0.12,(f.z-t*16)%440-220)*A(0,0.14,0) end
	elseif kind=="Meteor" then
		local i=math.max(0,math.ceil((t-2.4)/R.interval))
		local x,z,at=R.landing(i,state:GetAttribute("Seed") or 0)
		local left=at-t
		if at>=R.length.Meteor or left>2.5 then
			rock.CFrame,disc.CFrame=CF(0,700,0),CF(0,700,0)
			return
		end
		disc.Transparency,rock.Transparency=0.62+math.sin(left*10)*0.17,0
		disc.CFrame=CF(x,1,z)*A(0,0,math.pi/2)
		rock.CFrame=CF(x+left*41,3+left*96,z+left*16)
	end
end)
Run:BindToRenderStep("GroundMotion",Enum.RenderPriority.Camera.Value+3,function()
	if kind~="Quake" then return end
	local t=workspace:GetServerTimeNow()-(state:GetAttribute("Start") or 0)
	local cam=workspace.CurrentCamera
	if t>=0 and cam and cam.CFrame.Y>0 and cam.CameraType~=Enum.CameraType.Scriptable then
		local k=math.exp(-2.8*(t%2.8))
		cam.CFrame*=CF(0.13*k*math.sin(t*50),0.19*k*math.cos(t*64),0)
	end
end)

-- The funnel itself emits sound in 3D. Rain follows the listener and fades below the labs.
local Sfx=require(RS:WaitForChild("Sfx"))
local player=game:GetService("Players").LocalPlayer
local loops={}
local function level(name,gain,parent,range)
	local snd=loops[name]
	if snd and not snd.Parent then snd=nil loops[name]=nil end
	if not snd and gain>0 then
		snd=Sfx.loop("Road",name,parent,{volume=0,range=range,minRange=35})
		loops[name]=snd
	end
	if snd then
		snd.Volume+=(gain-snd.Volume)*0.24
		if gain==0 and snd.Volume<0.005 then snd:Destroy() loops[name]=nil end
	end
end
local nextSound,thunderAt,rumbleAt,lastKind=0,0,0,""
local drops=item(C(0,0,0),V(68,0.2,68),1)
drops.Parent=workspace
drops.Name="LocalRain"
local rain=Instance.new("ParticleEmitter")
rain.Enabled=false
rain.Texture="rbxasset://textures/particles/sparkles_main.dds"
rain.Size=NumberSequence.new(0.19)
rain.Squash=NumberSequence.new(-2.2)
rain.Orientation=Enum.ParticleOrientation.VelocityParallel
rain.Transparency=NumberSequence.new(0.4)
rain.Color=ColorSequence.new(C(189,220,235))
rain.Lifetime=NumberRange.new(0.68)
rain.Speed=NumberRange.new(91)
rain.EmissionDirection=Enum.NormalId.Bottom
rain.Rate=340
rain.Acceleration=V(4,-25,9)
rain.Parent=drops
local cover=RaycastParams.new()
cover.RespectCanCollide=true
Run.Heartbeat:Connect(function()
	local now=workspace:GetServerTimeNow()
	if now<nextSound then return end
	nextSound=now+0.13
	local cam=workspace.CurrentCamera
	if not cam then return end
	local pos=cam.CFrame.Position
	local wet=kind=="Flood" or kind=="Tornado" or player:GetAttribute("PersonalRain")
	local underground=pos.Y< -1
	if lastKind~=kind then
		lastKind=kind
		thunderAt=now+1.4
		rumbleAt=state:GetAttribute("Start") or now
	end
	local outside=wet and not underground and not workspace:Raycast(pos,V(0,36,0),cover)
	rain.Enabled=outside==true
	if outside then drops.Position=pos+V(0,30,0) end
	level("Rain",wet and (outside and 0.16 or 0.042) or 0)
	level("Water",kind=="Flood" and not underground and 0.32*R.tide(now-(state:GetAttribute("Start") or 0))/7.7 or 0)
	level("Wind",kind=="Tornado" and 0.68 or 0,anchor,360)
	if wet and now>thunderAt and not underground then
		Sfx.at("Road","Thunder",pos+V(60,55,-92),{range=420,minRange=80,volume=0.51,pitch=rng:NextNumber(0.85,1.07)})
		thunderAt=now+rng:NextNumber(11,18)
	elseif kind=="Quake" and now>rumbleAt then
		Sfx.play("Road","Rumble",nil,{volume=0.36,pitch=rng:NextNumber(0.76,1.08)})
		rumbleAt=now+5.6
	end
end)
