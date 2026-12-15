local Lighting=game:GetService("Lighting")
local Market=game:GetService("MarketplaceService")
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local player=Players.LocalPlayer
local Ui=require(script.Parent:WaitForChild("Ui"))
local Sfx=require(RS:WaitForChild("Sfx"))
local remote=RS:WaitForChild("Net"):WaitForChild("Sandbox")
local sg,scale=Ui.screen("SandboxControls",7)
local entry=player:WaitForChild("PlayerGui"):WaitForChild("Menus"):WaitForChild("SandboxEntry")
local original=Lighting.ClockTime
local times={Dawn=6.4,Noon=12,Dusk=17.9,Night=1.2}
local size,pos=UDim2.fromOffset,UDim2.fromOffset
local shade=Ui.new("TextButton",{Text="",AutoButtonColor=false,Size=UDim2.new(1,0,1,80),Position=pos(0,-40),
	Visible=false,BackgroundColor3=Ui.INK,BackgroundTransparency=0.35},sg)
local panel=Ui.panel(sg,{AnchorPoint=Vector2.new(0.5,0.5),Position=UDim2.fromScale(0.5,0.5),
	Visible=false,ZIndex=2,Size=size(500,292)},18)
local fit=Ui.new("UIScale",{},panel)
local function resize()
	local room=Ui.room(scale)
	fit.Scale=math.min(1,(room.X-32)/500,(room.Y-76/scale.Scale)/292)
end
local function hide()
	panel.Visible,shade.Visible=false,false
end
local function click()
	Sfx.play("Ui","Click",nil,{volume=0.29})
end
shade.Activated:Connect(hide)
Ui.title(panel,"Sandbox",{Position=pos(16,4),Size=size(236,41),TextSize=27,TextXAlignment=Enum.TextXAlignment.Left,TextColor3=Ui.YELLOW})
Ui.button(panel,"×",{Position=pos(444,7),Size=size(42,38),BackgroundColor3=Ui.PANEL2,TextSize=26},hide)
local mode=Ui.label(panel,"",{Size=size(221,28),Position=pos(205,12),TextXAlignment=Enum.TextXAlignment.Right,TextSize=15,TextColor3=Ui.GREY})
local tools=Ui.new("Frame",{BackgroundTransparency=1,Size=size(500,240),Position=pos(0,47)},panel)
local about=Ui.new("Frame",{BackgroundTransparency=1,Size=size(500,240),Position=pos(0,47)},panel)
local function caption(text,y)
	Ui.label(tools,text,{Position=pos(16,y),Size=size(470,20),TextColor3=Ui.GREY,TextSize=14,TextXAlignment=Enum.TextXAlignment.Left})
end
caption("Place in front of you",0)
local props={{"Pickup","Pickup",Ui.PURPLE},{"Dummy","Dummy",Ui.ORANGE},{"Ramp","Ramp",Ui.BLUE},{"Stack","Crates",Ui.ORANGE},{"Ball","Ball",Ui.GREEN}}
for i,row in props do
	Ui.button(tools,row[2],{Position=pos(16+(i-1)*95,25),Size=size(87,49),BackgroundColor3=row[3],TextSize=17},function()
		click()
		remote:FireServer(row[1])
		hide()
	end)
end
caption("Personal settings",85)
local settings={}
for i,key in {"Gravity","Time","Rain"} do
	settings[key]=Ui.button(tools,key,{Position=pos(16+(i-1)*158,110),Size=size(151,44),BackgroundColor3=Ui.PANEL2,TextSize=16},function()
		click()
		remote:FireServer(key)
	end)
end
Ui.button(tools,"Reset mine",{Position=pos(16,174),Size=size(150,46),BackgroundColor3=Ui.RED,TextSize=17},function()
	remote:FireServer("Reset")
	hide()
end)
Ui.label(tools,"1 pickup  •  1 dummy  •  18 prop pieces\nReset also restores your settings.",{
	Position=pos(182,169),Size=size(302,53),TextSize=15,TextXAlignment=Enum.TextXAlignment.Left,TextColor3=Ui.GREY})
local icon=Ui.new("ImageLabel",{Position=pos(16,6),Size=size(127,127),BackgroundColor3=Ui.PANEL,Image="rbxthumb://type=GamePass&id=2123966668&w=150&h=150"},about)
Ui.corner(icon,15)
Ui.title(about,"Your own test kit",{Position=pos(160,2),Size=size(325,28),TextXAlignment=Enum.TextXAlignment.Left,TextSize=21})
Ui.label(about,"Spawn a pickup, a dummy, ramps, crates and bouncy balls. Change your gravity, rain and time of day. Reset your own creations anytime.",{
	Position=pos(160,34),Size=size(322,104),TextWrapped=true,TextSize=16,TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Top})
Ui.label(about,"Regular cars, crew and disasters are free.",{Position=pos(12,138),Size=size(476,26),TextColor3=Ui.GREY,TextSize=16})
local buy,price,checking
local function draw()
	local access=player:GetAttribute("SandboxAccess")
	local owned=access=="Owned"
	tools.Visible,about.Visible=owned,not owned
	mode.Text=owned and "Unlocked" or "Permanent game pass"
	if owned then
		settings.Gravity.Text="Gravity   "..math.round(100*(player:GetAttribute("PersonalGravity") or 1)).."%"
		local time=player:GetAttribute("PersonalTime") or "Site"
		settings.Time.Text="Time   "..time
		settings.Rain.Text=player:GetAttribute("PersonalRain") and "Rain   On" or "Rain   Auto"
		Lighting.ClockTime=times[time] or original
	elseif buy then
		local ready=access=="Available" and price
		buy.BackgroundColor3=ready and Ui.GREEN or Ui.PANEL2
		buy.Text=if ready then ("Unlock  •  %d Robux"):format(price)
			elseif checking or not access then "Checking pass…" else "Check availability again"
	end
end
local function lookup()
	local id=remote:GetAttribute("PassId")
	if checking or not id or player:GetAttribute("SandboxAccess")=="Owned" then return end
	checking=true
	draw()
	task.spawn(function()
		local ok,info=pcall(Market.GetProductInfo,Market,id,Enum.InfoType.GamePass)
		price=ok and info and info.IsForSale and tonumber(info.PriceInRobux) or nil
		checking=false
		draw()
	end)
end
buy=Ui.button(about,"Checking pass…",{Position=pos(16,174),Size=size(468,49),TextSize=20},function()
	if checking then return end
	local access=player:GetAttribute("SandboxAccess")
	if access=="Available" and price then
		click()
		local ok=pcall(Market.PromptGamePassPurchase,Market,player,remote:GetAttribute("PassId"))
		if not ok then price=nil draw() end
	elseif access~="Owned" then
		remote:FireServer("Check")
		lookup()
	end
end)
entry.Activated:Connect(function()
	click()
	resize()
	panel.Visible,shade.Visible=true,true
	draw()
	lookup()
end)
for _,key in {"PersonalGravity","PersonalTime","PersonalRain","SandboxAccess"} do
	player:GetAttributeChangedSignal(key):Connect(draw)
end
remote:GetAttributeChangedSignal("PassId"):Connect(function() if panel.Visible then lookup() end end)
scale:GetPropertyChangedSignal("Scale"):Connect(resize)
if workspace.CurrentCamera then workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(resize) end
draw()
