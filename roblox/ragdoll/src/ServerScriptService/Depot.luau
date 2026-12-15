-- West of the plaza. Walkable, open-front service station and an east-side garage.
local Depot={}
local V,CF,C=Vector3.new,CFrame.new,Color3.fromRGB
local M,F=Enum.Material,Enum.NormalId
local ink,teal,cream,red,amber=C(29,42,52),C(17,125,134),C(246,233,200),C(223,70,45),C(255,189,37)
function Depot.build(root,h)
	local folder=Instance.new("Folder")
	folder.Name,folder.Parent="PitStop",root
	local function block(name,x,y,z,a,b,c,col,mat)
		return h.part(folder,name,V(a,b,c),CF(x,y,z),col,mat or M.Metal)
	end
	local function letters(x,y,z,width,height,text,fg,bg)
		local p=h.deco(block("Sign",x,y,z,width,height,0.3,bg))
		h.sign(p,F.Back,text,fg,bg)
		h.sign(p,F.Front,text,fg,bg)
	end
	local function light(x,z)
		local p=h.deco(block("CanopyLamp",x,11.4,z,6,0.24,0.75,cream,M.Neon))
		local l=Instance.new("PointLight")
		l.Color,l.Brightness,l.Range,l.Parent=cream,1.1,17,p
	end
	-- A two-tone roadside cafe. The south and east are open to foot traffic.
	block("Slab",-98,-0.2,112,51,0.8,46,C(165,160,150),M.Concrete)
	block("Back",-101,6,91,43,12,1,cream)
	block("Wall",-122,6,103,1,12,25,teal)
	block("Canopy",-98,12,108,51,0.75,38,red)
	block("Fascia",-98,12.7,126.5,51,1.5,1.1,teal)
	letters(-98,14.7,127.1,33,4.7,"PIT STOP   07",cream,red)
	for _,x in {-121,-75} do
		for _,z in {92,124} do
			block("Post",x,6,z,1,12,1,teal)
			block("Paint",x,2,z,1.2,3,1.2,amber)
		end
	end
	for i=0,15 do
		h.deco(block("Awning",-120.5+i*3,11.3,126.9,3,1,0.45,i%2==0 and red or cream))
	end
	for _,x in {-113,-96,-81} do light(x,102) light(x,119) end
	block("Counter",-109,1.9,100,21,3.4,3,teal)
	block("Countertop",-109,3.8,100,22,0.42,3.6,cream)
	letters(-109,8.4,91.7,21,3.2,"COFFEE   /   PIE   /   GAS",cream,ink)
	for i=0,4 do
		local x=-117+i*4
		h.column(folder,"Stool",V(x,1.3,105),2.2,0.65,ink,M.Metal)
		h.column(folder,"Seat",V(x,2.5,105),0.42,2.4,red,M.Fabric)
		h.deco(h.column(folder,"Mug",V(x,4.5,100),1,0.8,cream,M.SmoothPlastic))
	end
	for _,x in {-91,-85} do
		block("Chiller",x,4.6,94,5.5,8.8,3.7,ink)
		for i=0,3 do
			for j=0,3 do
				h.deco(block("Carton",x-1.8+j*1.2,1.6+i*1.85,95.9,0.95,1.45,0.48,
					({teal,amber,red,cream})[(i+j)%4+1]))
			end
			h.deco(block("Shelf",x,0.77+i*1.85,96,5.4,0.1,0.5,cream))
		end
	end
	for _,x in {-116,-82} do
		block("Pump",x,2.7,120,3.6,5,2.7,red)
		block("Display",x,5.5,120,4,2.5,3,cream)
		letters(x,5.5,121.6,3.6,1.6,"0.07",amber,ink)
		for i=0,1 do
			h.deco(block("Hose",x+2+i,3.6,120,0.22,3.8,0.22,ink,M.Rubber))
		end
		h.deco(block("Hose",x+2.5,1.74,120,1.2,0.22,0.22,ink,M.Rubber))
	end
	-- The east garage is open on both ends for drive-through repairs.
	block("Bay",96,-0.2,121,35,0.8,35,ink,M.Asphalt)
	block("GarageRoof",96,12,121,35,0.7,35,teal)
	for _,x in {80,112} do
		for _,z in {105,137} do block("Pillar",x,6,z,1,12,1,amber) end
		for _,z in {112,130} do light(x, z) end
	end
	for _,z in {103.5,138.5} do letters(96,11,z,30,3,"07   /   AUTO REPAIR",cream,teal) end
	for _,x in {86,106} do
		h.paint(folder,V(0.5,0,33),V(x,0.2,121),amber)
	end
	block("Chest",83,2.3,121,4,4.4,8,red)
	for i=1,5 do h.deco(block("Handle",85,0.5+i*0.7,121,0.2,0.19,6,cream)) end
	-- A clear route directly from spawn onto the cross road, and from the bay to the sled road.
	for _,lane in {{28,104,14,72},{96,86,14,35},{96,160,14,43},{8,140,64,12}} do
		block("Drive",lane[1],-0.16,lane[2],lane[3],0.6,lane[4],C(65,63,63),M.Asphalt)
	end
	for _,x in {28,96} do
		for _,s in {-1,1} do
			h.paint(folder,V(0.28,0,34),V(x+s*6.3,0.14,86),cream)
		end
	end
	letters(28,8.8,112,15,2.4,"FREE   /   DRIVE",ink,amber)
	for _,x in {20,36} do block("BoardPost",x,4.4,112,0.45,8.8,0.45,ink) end
	return folder
end
return Depot
