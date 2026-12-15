-- VehicleSeat gives us keyboard, thumbstick and touch controls. The server owns motion.
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local Run=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local player=Players.LocalPlayer
local Ui=require(script.Parent:WaitForChild("Ui"))
local drive=RS:WaitForChild("Net"):WaitForChild("Drive")
local fleet=workspace:WaitForChild("Fleet")
local sg=Ui.screen("Dashboard",4)
local panel=Ui.panel(sg,{Size=UDim2.fromOffset(278,64),AnchorPoint=Vector2.new(0.5,1),Position=UDim2.new(0.5,0,1,-12),Visible=false},13)
local speed=Ui.title(panel,"",{TextSize=23,TextXAlignment=Enum.TextXAlignment.Left,Position=UDim2.fromOffset(12,0),Size=UDim2.fromOffset(198,33)})
local instruction=Ui.title(panel,"",{TextColor3=Ui.GREY,TextSize=14,TextXAlignment=Enum.TextXAlignment.Left,Position=UDim2.fromOffset(12,31),Size=UDim2.fromOffset(246,24)})
Ui.button(panel,"Exit",{Size=UDim2.fromOffset(66,34),Position=UDim2.fromOffset(206,1),BackgroundColor3=Ui.ORANGE,TextColor3=Ui.INK},function()
	drive:FireServer("Exit")
end)
local vehicles={}
local Sfx=require(RS:WaitForChild("Sfx"))
local function register(model)
	local root=model:WaitForChild("Chassis",8)
	if not root or not model.Parent then return end
	local owner=model:GetAttribute("OwnerId")
	if owner and owner~=player.UserId then
		local driver=model:WaitForChild("Wheel",6)
		local prompt=driver and driver:WaitForChild("ProximityPrompt",6)
		if prompt then prompt.Enabled=false end
	end
	local spokes={}
	for i=1,4 do
		local s=model:WaitForChild("Spoke"..i,6)
		if not s then return end
		local w=s:WaitForChild("Mount",5)
		if not w then return end
		table.insert(spokes,{joint=w,home=w.C0})
	end
	vehicles[model]={root=root,spokes=spokes,angle=0}
end
fleet.ChildAdded:Connect(register)
fleet.ChildRemoved:Connect(function(m) vehicles[m]=nil end)
for _,m in fleet:GetChildren() do task.spawn(register,m) end
local last,bar=0,nil
local elapsed=0
Run.Heartbeat:Connect(function(dt)
	elapsed+=dt
	if elapsed<1/30 then return end
	dt,elapsed=elapsed,0
	local cam=workspace.CurrentCamera
	for model,v in vehicles do
		if not v.root.Parent then vehicles[model]=nil continue end
		local root=v.root
		local auto=model:GetAttribute("Driver")
		local active=auto or model:GetAttribute("Running")
		local velocity=root.AssemblyLinearVelocity:Dot(root.CFrame.LookVector)
		local near=cam and (root.Position-cam.CFrame.Position).Magnitude<185
		if active and near then
			if not v.engine then
				if not auto then Sfx.play("Road","Ignition",root,{volume=0.43,range=76}) end
				v.engine=Sfx.loop("Road",auto and "Diesel" or "Engine",root,{volume=0.045,range=136,minRange=11})
			end
			local rpm=math.abs(velocity)/82
			local tone=0.71+rpm*0.96-(rpm>0.6 and 0.19 or 0)
			v.engine.PlaybackSpeed+=(math.min(1.85,tone)-v.engine.PlaybackSpeed)*math.min(dt*6,1)
			v.engine.Volume=math.min(0.41,0.14+rpm*0.27)
			if v.vertical and v.vertical< -19 and root.AssemblyLinearVelocity.Y-v.vertical>13 and os.clock()>(v.bump or 0) then
				Sfx.play("Road","Suspension",root,{volume=0.41,range=65,pitch=0.77})
				v.bump=os.clock()+0.68
			end
			v.vertical=root.AssemblyLinearVelocity.Y
		elseif v.engine then
			v.engine:Destroy()
			v.engine=nil
		end
		if not near then continue end
		if math.abs(velocity)<0.5 then continue end
		v.angle=(v.angle-dt*velocity/1.58)%(2*math.pi)
		for _,spoke in v.spokes do
			spoke.joint.C0=spoke.home*CFrame.Angles(v.angle,0,0)
		end
	end
	local h=player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local seat=h and h.SeatPart
	local model=seat and seat.Parent
	if not model or model.Parent~=fleet then
		if panel.Visible then
			panel.Visible=false
			if bar then bar.Enabled=true bar=nil end
		end
		return
	end
	if not panel.Visible then
		panel.Visible=true
		bar=player.PlayerGui:FindFirstChild("Hotbar")
		if bar then bar.Enabled=false end
	end
	if os.clock()-last<0.06 then return end
	last=os.clock()
	local driver=seat:IsA("VehicleSeat")
	if driver then
		local gas,turn=seat.ThrottleFloat,seat.SteerFloat
		if not Input:GetFocusedTextBox() then
			local K=Enum.KeyCode
			local function axis(positive,negative)
				return (Input:IsKeyDown(positive) and 1 or 0)-(Input:IsKeyDown(negative) and 1 or 0)
			end
			local vertical,horizontal=axis(K.W,K.S),axis(K.D,K.A)
			if vertical~=0 then gas=vertical end
			if horizontal~=0 then turn=horizontal end
		else
			gas,turn=0,0
		end
		drive:FireServer(gas,turn)
	end
	local condition=model:GetAttribute("Condition") or 100
	speed.Text=("%d km/h   •   %d%%"):format(math.floor(seat.AssemblyLinearVelocity.Magnitude*1.008+0.5),condition)
	speed.TextColor3=condition<50 and Ui.ORANGE or Ui.YELLOW
	instruction.Text=if not driver then (model:GetAttribute("Driver") and "Lou's delivery route" or "Passenger seat")
		elseif condition<90 then "Repair at the east garage"
		elseif Input.TouchEnabled then "Use the stick to drive and steer" else "WASD to drive  •  Space to exit"
end)
