-- Only simulate nearby fragments. The server replicates the open panes and the falling deck.
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Sfx = require(RS:WaitForChild("Sfx"))
local net = RS:WaitForChild("Net")
local rng, V = Random.new(), Vector3.new
local count = 0
local folder = Instance.new("Folder")
folder.Name, folder.Parent = "Fragments", workspace

net:WaitForChild("Fx").OnClientEvent:Connect(function(kind,info)
	if kind == "facility" then
		Sfx.at("Ui","Click",info.pos,{ pitch = 0.8, range = 35 })
		return
	end
	if kind ~= "fracture" then return end
	local camera = workspace.CurrentCamera
	local center = info.cf.Position
	if not camera or (camera.CFrame.Position-center).Magnitude > 140 then return end
	local glass = info.kind == "glass"
	Sfx.at("Hits",glass and "Crack2" or "Thud2",center,{ pitch = glass and 1.45 or 0.8, range = 100 })
	local amount = (camera.CFrame.Position-center).Magnitude > 70 and 6 or 19
	for _ = 1,math.min(amount,60-count) do
		local p = Instance.new(glass and "WedgePart" or "Part")
		p.CollisionGroup = "SiteFragments"
		p.CanTouch, p.CanQuery, p.CastShadow = false, false, false
		p.Material = glass and Enum.Material.Glass or Enum.Material.Wood
		p.Color = info.color
		p.Transparency = glass and 0.24 or 0
		local scale = rng:NextNumber(0.4,1.1)
		p.Size = glass and V(0.12,scale,scale*1.4) or V(0.3,0.34,scale*2)
		local offset = V(rng:NextNumber(-0.45,0.45),rng:NextNumber(-0.4,0.4),rng:NextNumber(-0.45,0.45))*info.size
		p.CFrame = (info.cf+offset)*CFrame.Angles(rng:NextNumber(-3,3),rng:NextNumber(-3,3),0)
		p.Parent = folder
		p.AssemblyLinearVelocity = offset*2+V(rng:NextNumber(-12,12),rng:NextNumber(4,19),rng:NextNumber(-15,15))
		p.AssemblyAngularVelocity = V(8,rng:NextNumber(-20,20),16)
		count += 1
		p.Destroying:Once(function() count -= 1 end)
		TweenService:Create(p,TweenInfo.new(0.45,Enum.EasingStyle.Linear,Enum.EasingDirection.In,0,false,1.1),
			{ Transparency = 1 }):Play()
		Debris:AddItem(p,1.6)
	end
end)

-- Short reactions are readable without opening the dummy card. Never draw through a wall.
local cast = workspace:WaitForChild("Dummies")
local function listen(model)
	if not model:IsA("Model") then return end
	local nextBubble = 0
	local function say(text)
		local head = model:FindFirstChild("Head")
		local camera = workspace.CurrentCamera
		if not head or not camera or os.clock() < nextBubble or model:GetAttribute("State") ~= "stand"
			or (camera.CFrame.Position-head.Position).Magnitude > 48 then return end
		nextBubble = os.clock()+6
		local bubble = Instance.new("BillboardGui")
		bubble.Name, bubble.Adornee = "Reaction", head
		bubble.StudsOffsetWorldSpace = V(0,2.15,0)
		bubble.Size, bubble.MaxDistance = UDim2.fromOffset(132,27), 48
		bubble.LightInfluence = 0
		local label = Instance.new("TextLabel")
		label.Size, label.Font, label.TextSize = UDim2.fromScale(1,1), Enum.Font.GothamBold, 13
		label.TextColor3, label.BackgroundColor3 = Color3.fromRGB(255,219,95),Color3.fromRGB(23,31,40)
		label.Text = text
		label.Parent = bubble
		local corner = Instance.new("UICorner")
		corner.CornerRadius, corner.Parent = UDim.new(0,8), label
		bubble.Parent = head
		local fade = TweenInfo.new(0.28,Enum.EasingStyle.Linear,Enum.EasingDirection.In,0,false,1.8)
		TweenService:Create(label,fade,{TextTransparency=1, BackgroundTransparency=1}):Play()
		Debris:AddItem(bubble,2.1)
	end
	model:GetAttributeChangedSignal("Friend"):Connect(function()
		local id = model:GetAttribute("Friend")
		if id then say("Hey, #"..id.."!") end
	end)
	model:GetAttributeChangedSignal("Thought"):Connect(function()
		local action = tostring(model:GetAttribute("Thought"))
		if action == "Investigating" then say("What was that?")
		elseif action == "Startled" then say("Whoa!")
		elseif action:find("^Checking in") then say("You okay?")
		elseif action:find("^Thanks") then say("Thanks!")
		elseif action:find("^Catching up") then say("Wait up!") end
	end)
end
for _, model in cast:GetChildren() do listen(model) end
cast.ChildAdded:Connect(listen)
