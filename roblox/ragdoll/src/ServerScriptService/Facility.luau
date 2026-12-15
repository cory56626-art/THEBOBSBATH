-- The two surface buildings and the research wing under Test Site 7.
-- Construction only. SiteControl owns the moving parts, Destruction owns the breakable sets.
local Facility = {}
local V, CF, C = Vector3.new, CFrame.new, Color3.fromRGB
local M, F = Enum.Material, Enum.NormalId
local INK, STEEL, WALL = C(26, 35, 48), C(84, 102, 115), C(176, 182, 177)
local WHITE, AMBER, ORANGE = C(239, 248, 245), C(255, 193, 39), C(236, 86, 28)
local ICE, BLUE, PINK = C(72, 248, 255), C(28, 106, 156), C(255, 94, 163)
local DEPTH = 32
local lifts = {
	{ x = -188, z = -12, label = "A  •  HANGAR" },
	{ x = -164, z = 172, label = "B  •  CONTROL" },
}

-- Rectangular cuts shared by the aprons, lab roofs and non-terrain fallback.
local function slab(part, parent, name, x1, x2, z1, z2, top, h, color, material, hole)
	local function rect(l, r, n, s)
		if r > l and s > n then
			part(parent, name, V(r-l, h, s-n), CF((r+l)/2, top-h/2, (s+n)/2), color, material)
		end
	end
	local x, z = hole.x, hole.z
	rect(x1, x2, z1, z-8)
	rect(x1, x2, z+8, z2)
	rect(x1, x-8, z-8, z+8)
	rect(x+8, x2, z-8, z+8)
end

function Facility.fallbackGround(parent, part, extent, color)
	for i, hole in lifts do
		slab(part, parent, "Ground", -extent, extent, i == 1 and -extent or 80, i == 1 and 80 or extent,
			0, 4, color, M.Ground, hole)
	end
end

local function light(p, color, range, power)
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Range, lamp.Brightness = color, range, power
	lamp.Parent = p
end

function Facility.build(root, h)
	local out = { lifts = {}, sets = {}, switches = {}, doors = {}, depth = DEPTH }
	local site = Instance.new("Folder")
	site.Name, site.Parent = "ResearchDivision", root
	local function group(name)
		local folder = Instance.new("Folder")
		folder.Name, folder.Parent = name, site
		return folder
	end
	local parent = group("GlassRun")
	local function box(name, x,y,z, sx,sy,sz, color, material)
		return h.part(parent, name, V(sx,sy,sz), CF(x,y,z), color, material or M.Metal)
	end
	local function trim(...)
		return h.deco(box(...))
	end
	local function strip(x,y,z, sx,sy,sz, color, range)
		local p = trim("LightBar", x,y,z, sx,sy,sz, color, M.Neon)
		if range then light(p, color, range, 1.6) end
		return p
	end
	local function label(name, x,y,z, sx,sy,sz, face, text, color, bg)
		local p = trim(name, x,y,z, sx,sy,sz, bg or INK, M.SmoothPlastic)
		h.sign(p, face, text, color or WHITE, bg or INK)
		return p
	end
	local function glass(x,y,z, sx,sy,sz)
		local p = box("SafetyGlass", x,y,z, sx,sy,sz, C(112, 207, 242), M.Glass)
		p.Transparency, p.Reflectance = 0.45, 0.13
		p:SetAttribute("Fracture", "glass")
		table.insert(out.sets, { parts = { p }, glass = true })
		return p
	end
	local function desk(x,y,z, text, color)
		box("Console", x,y+1.55,z, 5,3.1,2.5, STEEL)
		box("Worktop", x,y+3.18,z, 5.4,0.25,3, INK)
		box("Monitor", x,y+4.6,z+0.75, 4.4,2.6,0.3, INK)
		label("Readout", x,y+4.6,z+0.55, 4.1,2.2,0.1, F.Front, text, color)
		for i = -2, 2 do
			strip(x+i*0.75,y+3.34,z-0.6, 0.5,0.1,0.55, i == 2 and ORANGE or color)
		end
	end

	-- A first stunt right in front of spawn. Three independently resetting gates.
	label("Title", 0,11.3,108, 26,3.3,0.6, F.Back, "RAGDOLL CRASH SITE 7", AMBER)
	label("Directions", 0,8.8,108, 26,1.75,0.5, F.Back, "← LAB LIFTS     •     GLASS RUN ↑", INK, AMBER)
	for _, x in { -12.7, 12.7 } do
		box("Gantry", x,5.5,108, 0.6,11,0.6, STEEL)
	end
	for _, z in { 97, 87, 77 } do
		for _, x in { -5.4, 5.4 } do
			box("GatePost", x,5,z, 0.65,10,0.75, INK)
			strip(x,5,z+0.4, 0.25,8.4,0.1, ICE)
		end
		h.hazard(parent, "GateLintel", V(11.5,0.65,0.7), CF(0,10,z))
		glass(0,4.95,z, 10,9.5,0.25)
	end
	out.run = box("SprintStrip", 0,0.24,103, 9,0.18,5, BLUE, M.DiamondPlate)
	for i = 0, 2 do
		for _, side in { -1, 1 } do
			h.deco(h.span(parent, "Chevron", V(0,0.37,100.8+i*1.6), V(side*3.7,0.37,102+i*1.6), 0.15, ICE, M.Neon))
		end
	end
	for _, p in { V(-104,6,74), V(-104,6,-15), V(-143,6,148) } do
		box("GuidePost", p.X,3,p.Z, 0.35,6,0.35, STEEL)
		local board = box("Guide", p.X,p.Y,p.Z, 14,2.4,0.4, INK)
		h.sign(board, F.Back, p.Z > 100 and "LIFT B  ↓" or "←  LIFT A", AMBER)
		h.sign(board, F.Front, p.Z > 100 and "LIFT B  ↓" or "LIFT A", AMBER)
	end

	parent = group("Control")
	slab(h.part, parent, "BunkerApron", -178,-122,146,186, 0.2,0.6,WALL,M.Concrete,lifts[2])
	box("BunkerParapet", -150,12.6,172, 45,1.2,25, STEEL, M.Concrete)
	box("Roof", -150,11.6,172, 44,0.8,24, WALL, M.Concrete)
	box("BunkerCanopy", -150,10.3,158, 46,0.75,5, STEEL, M.Concrete)
	box("Back", -150,6,183.5, 44,12,1, WALL, M.Concrete)
	for _, x in { -171.5, -128.5 } do
		box("Side", x,6,172, 1,12,24, WALL, M.Concrete)
	end
	box("Sill", -154,1.5,160.5, 36,3,1, STEEL)
	box("Lintel", -150,10,160.5, 44,3,1, WALL)
	box("End", -129,4.3,160.5, 2,8.6,1, WALL)
	for i = 0, 4 do
		box("Mullion", -171.6+i*8.8,5.75,160.5, 0.55,5.5,0.8, INK)
		if i < 4 then glass(-167.2+i*8.8,5.75,160.5, 8.24,5.5,0.3) end
	end
	label("ControlSign", -150,10.4,155.55, 30,2.4,0.2, F.Front, "07    TEST CONTROL   /   LIFT B", AMBER)
	for i, title in { "LIFT  B", "SITE  07", "LABS  -32" } do
		local x = -157+i*7
		desk(x,0.2,180, title, i == 3 and AMBER or ICE)
		box("Stool", x,1.4,176.6, 2.2,2.6,2.2, INK, M.Fabric)
		strip(x,11,171, 0.6,0.18,8, WHITE, 15)
	end
	label("Hint", -128.95,6,171, 0.2,4,14, F.Left, "RESEARCH  /  B1\n3 relays power the violet room", BLUE, WHITE)

	-- Segmented barrel roof with an open, braced front and an overhead load test.
	parent = group("Hangar07")
	slab(h.part, parent, "HangarApron", -200,-111,-33,9, 0.2,0.6,WALL,M.Concrete,lifts[1])
	for i = 0, 11 do
		local theta = (i+0.5)*math.pi/12
		local function arc(x, width, radius, color)
			local cf = CF(x, 5+math.sin(theta)*radius, -12+math.cos(theta)*radius) * CFrame.Angles(-theta,0,0)
			return h.part(parent, "Vault", V(width,5.6,0.6), cf, color, M.Metal)
		end
		local sheet = arc(-171,56,21,WALL)
		h.texture(sheet, h.sheet, { F.Front, F.Back }, 3,5.6)
		for x = -198, -144, 9 do arc(x,0.65,20.5,STEEL) end
		-- Match each roof chord with a rectangular wall and a triangular cap.
		local a, b = i*math.pi/12, (i+1)*math.pi/12
		local za, zb = -12+21*math.cos(a), -12+21*math.cos(b)
		local ya, yb = 5+21*math.sin(a), 5+21*math.sin(b)
		local z, width, height = (za+zb)/2, za-zb, math.abs(ya-yb)
		local top = math.min(ya,yb)
		for _, x in { -198.8,-143.2 } do
			local bottom = (x > -150 and math.abs(z+12) < 10) and 14 or 0
			local panel = box("Facade",x,(top+bottom)/2,z, 0.6,top-bottom,width+0.01,WALL)
			h.texture(panel,h.sheet,{ F.Right,F.Left },2.4,14,WALL)
			local wedge = Instance.new("WedgePart")
			wedge.Name, wedge.Anchored = "Gable", true
			wedge.Size, wedge.Material, wedge.Color = V(0.6,height,width), M.Metal, WALL
			wedge.CFrame = CF(x,(ya+yb)/2,z) * CFrame.Angles(0,ya > yb and 0 or math.pi,0)
			wedge.Parent = parent
		end
	end
	for _, z in { -33,9 } do
		box("Skirt", -171,2.5,z, 56,5,0.65, STEEL, M.Concrete)
		for x = -198, -144, 9 do
			box("Post", x,2.5,z, 0.8,5,1, INK)
		end
	end
	for _, x in { -186,-170,-150 } do
		box("Truss", x,17,-12, 0.55,0.9,34, STEEL)
		strip(x,16.45,-12, 0.65,0.24,12, WHITE, 24)
	end
	h.hazard(parent, "Clearance", V(0.9,1,21), CF(-142.8,14.4,-12))
	label("HangarSign", -142.7,19,-12, 0.5,6,18, F.Right, "07", INK, WALL)
	label("LiftSign", -142.7,8,3, 0.4,5,8, F.Right, "LIFT A\nLABS ↓", INK, AMBER)
	for _, z in { -23, -1 } do
		h.hazard(parent,"Jamb",V(0.9,14,1),CF(-142.7,7,z))
		strip(-142.15,9,z, 0.2,8,0.22,AMBER)
	end
	for _, z in { -19,-5 } do
		h.paint(parent, V(61,0,0.35), V(-149,0.2,z), AMBER)
	end
	for _, x in { -135,-127,-119 } do
		for _, side in { -1,1 } do
			h.deco(h.span(parent,"LiftArrow",V(x-2,0.25,-12),V(x+1,0.25,-12+side*4),0.18,AMBER,M.SmoothPlastic))
		end
	end
	for _, x in { -181,-174,-167 } do desk(x,0.2,6,"LOAD  /  07",AMBER) end

	local rig = { parts = {}, supports = {}, deck = {} }
	table.insert(out.sets, rig)
	out.rig = rig
	for _, x in { -164,-154 } do
		for _, z in { -29,-21 } do
			local p = box("BreakawayPost", x,4.2,z, 1,8,1, ORANGE, M.Wood)
			p:SetAttribute("Fracture","support")
			table.insert(rig.parts, p)
			table.insert(rig.supports, p)
		end
	end
	for x = -165,-153,2 do
		local p = box("TestDeck", x,8.55,-25, 1.95,0.7,10, AMBER, M.WoodPlanks)
		p:SetAttribute("Fracture","deck")
		table.insert(rig.parts, p)
		table.insert(rig.deck, p)
	end
	box("Hoist", -159,18,-25, 15,1,1, INK)
	for _, x in { -165,-153 } do
		box("Suspension",x,20.2,-25, 0.45,4.6,0.45, ORANGE)
	end
	rig.weight = box("TestWeight", -159,15.6,-25, 5,3.5,5, STEEL, M.DiamondPlate)
	local control = box("DropConsole", -150,2.3,-19.5, 2.2,4.6,2.2, INK)
	strip(-150,4.65,-19.5, 2.2,0.2,2.2, ORANGE)
	rig.prompt = h.prompt(control, "Drop test weight", "Load test 07", 0.35, 9)
	label("LoadLimit", -159,11.8,-32.4, 13,2.8,0.2, F.Back, "LOAD TEST", AMBER)

	-- Both stations share a lower level. The service gallery connects their open ends.
	parent = group("ResearchB1")
	-- The desert's bottom voxels extend past the ceiling. Clear the interiors on the
	-- four-stud terrain grid while leaving the ground above the labs intact.
	local cleared, terrainError = pcall(function()
		for _, bounds in {
			{ -200,-104,-44,20 }, { -148,-124,20,152 }, { -128,-104,68,96 }, { -176,-116,152,192 },
		} do
			local x1,x2,z1,z2 = table.unpack(bounds)
			workspace.Terrain:FillBlock(CF((x1+x2)/2,-24,(z1+z2)/2),V(x2-x1,16,z2-z1),M.Air)
		end
	end)
	if not cleared then warn("Underground terrain: "..tostring(terrainError)) end
	local function room(x1,x2,z1,z2,hole)
		slab(h.part,parent,"Ceiling",x1,x2,z1,z2,-16,1,STEEL,M.Metal,hole)
		slab(h.part,parent,"LabFloor",x1,x2,z1,z2,-31.8,1,INK,M.Metal,hole)
		for _, x in { x1+0.5,x2-0.5 } do
			box("Panel",x,-24.4,(z1+z2)/2, 1,15,z2-z1,WALL)
		end
		local closed = hole == lifts[1] and z1+0.5 or z2-0.5
		local open = hole == lifts[1] and z2-0.5 or z1+0.5
		box("Panel",(x1+x2)/2,-24.4,closed, x2-x1,15,1,WALL)
		box("Panel",(x1-146)/2,-24.4,open, -146-x1,15,1,WALL)
		box("Panel",(x2-126)/2,-24.4,open, x2+126,15,1,WALL)
		for x = x1+12,x2-6,18 do
			for z = z1+10,z2-5,20 do
				if math.abs(x-hole.x) > 8 or math.abs(z-hole.z) > 12 then
					strip(x,-17.2,z, 6,0.3,1,WHITE,20)
				end
			end
		end
	end
	room(-200,-104,-44,20,lifts[1])
	room(-176,-116,152,192,lifts[2])
	box("GalleryFloor",-136,-32.3,86, 20,1,132, INK,M.DiamondPlate)
	box("GalleryRoof",-136,-16.5,86, 20,1,132, STEEL)
	box("WestWall",-145.5,-24.4,86, 1,15,132, WALL)
	box("EastWall",-126.5,-24.4,49, 1,15,58, WALL)
	box("EastWall",-126.5,-24.4,120, 1,15,64, WALL)
	for z = 22,151,16 do
		for _, x in { -144.5,-127.5 } do
			box("Frame",x,-24.5,z, 1,15,0.6, STEEL)
			strip(x,-26,z+0.4, 1,5,0.2, ICE)
		end
		strip(-136,-17.5,z, 12,0.4,0.6, ICE,19)
	end
	for _, x in { -141,-131 } do
		strip(x,-31.76,86, 0.22,0.06,152, AMBER)
		h.deco(h.span(parent,"Conduit",V(x,-18,20),V(x,-18,152),0.65,ORANGE,M.Metal,true))
	end
	for _, z in { 20,150 } do
		label("Route",-136,-19,z, 15,2.8,0.4,F.Front,"B   •   CONTROL   ↑",AMBER)
		label("Route",-136,-19,z+0.45, 15,2.8,0.4,F.Back,"A   •   GRAVITY LAB   ↑",ICE)
	end
	-- Containment tubes have slowly counter-rotating calibration targets.
	local function capsule(x,z,color)
		local center = V(x,-25,z)
		for _, y in { -31,-19 } do
			h.column(parent,"Collar",V(x,y,z),1.6,8,STEEL,M.Metal)
			h.column(parent,"Halo",V(x,y+((y == -31) and 0.9 or -0.9),z),0.18,7.6,color,M.Neon)
		end
		local tube = h.column(parent,"Tube",center,10.2,7,WALL,M.Glass)
		tube.Transparency = 0.72
		local spinner = Instance.new("Model")
		spinner.Name = "Gyroscope"
		local core = h.deco(h.part(spinner,"Core",V(2,2,2),CF(center),color,M.Neon,Enum.PartType.Ball))
		light(core,color,13,1.9)
		for i = 1, 12 do
			h.deco(h.part(spinner,"Rotor",V(1.38,0.4,0.4), CF(center)*CFrame.Angles(0,0,i*math.pi/6)*CF(0,2.5,0),
				i%3 == 0 and color or INK,M.Metal))
		end
		spinner.PrimaryPart = core
		spinner:SetAttribute("Spin", color == ICE and 1.25 or -1.25)
		spinner.Parent = parent
	end
	capsule(-161,-24,ICE)
	capsule(-161,1,AMBER)
	capsule(-127,177,ICE)
	for _, z in { -17,-7 } do
		strip(-158,-31.74,z, 42,0.06,0.2,ICE)
	end
	for _, x in { -176,-154,-132 } do
		for _, z in { -40,10 } do
			box("Beam",x,-17.6,z, 0.8,1.1,6,STEEL)
		end
	end
	for i = 0,4 do
		box("GlazingPost",-149,-25.9,-39+i*8, 0.42,11.8,0.15,STEEL)
	end
	for i = 0,3 do
		glass(-149,-26,-35+i*8, 0.3,11.6,7.9)
		box("WindowFrame",-149,-20,-35+i*8, 0.6,0.45,8,STEEL)
	end
	label("LabTitle",-162,-21,-42.9, 29,5,0.2,F.Back,"07   /   MOTION LAB",WHITE,BLUE)
	label("LabTitle",-126,-23,191, 15,5,0.2,F.Front,"B1   /   OPTICS",WHITE,BLUE)
	for _, x in { -170,-163,-156 } do desk(x,-31.8,14,"DATA  /  "..tostring(x+171),ICE) end

	-- A sealed violet jump chamber, and a tucked-away records room halfway along the gallery.
	box("Partition",-130,-24.4,-38, 1,15,12, WALL)
	box("Partition",-130,-24.4,-13, 1,15,18, WALL)
	box("Partition",-117,-24.4,-4, 26,15,1, WALL)
	box("RecordsFloor",-115,-32.3,83, 22,1,24,INK)
	box("RecordsRoof",-115,-16.5,83, 22,1,24,STEEL)
	box("RecordsWall",-104.5,-24.4,83, 1,15,24,WALL)
	for _, z in { 71.5,94.5 } do box("RecordsWall",-115,-24.4,z, 22,15,1,WALL) end
	for i, pos in { V(-130,-26.4,-27),V(-126.5,-26.4,83) } do
		box("Header",pos.X,-19,pos.Z, 1,4,10,WALL)
		out.doors[i] = box("SlidingWall",pos.X,pos.Y,pos.Z, 0.95,10.8,10,WALL)
	end
	label("RelayHint",-130.7,-19,-27, 0.3,2.4,10,F.Left,"0 / 3   •   RELAYS",PINK)
	out.counter = parent.RelayHint.SurfaceGui.TextLabel
	for i, p in { V(-187,-29,-39),V(-113,-29,6),V(-149,-29,183) } do
		local stand = box("Relay",p.X,p.Y,p.Z, 3,5.6,3,STEEL)
		h.sign(stand, F.Front,"0"..i,WHITE,INK)
		h.sign(stand, F.Back,"0"..i,WHITE,INK)
		local cap = strip(p.X,p.Y+3,p.Z, 3.1,0.5,3.1,PINK,10)
		table.insert(out.switches, { lamp = cap, prompt = h.prompt(stand, "Connect relay "..i, "Gravity lab",0.3,8) })
	end
	strip(-117,-17.6,-24, 1,0.5,22,PINK,22)
	label("Float",-105.1,-23,-24, 0.2,5,17,F.Left,"LOW GRAVITY\nJUMP!",PINK)
	for i = 1,3 do
		local ring = h.column(parent,"Target",V(-117,-31.74+i*0.02,-24),0.04,22-i*5,
			i%2 == 0 and INK or PINK,M.Neon)
		h.deco(ring)
	end
	local hidden = trim("LoosePanel",-127.15,-27,89, 0.25,1.2,1.2,ORANGE)
	out.secret = h.prompt(hidden,"Slide panel","Loose tile",0.35,5)
	strip(-115,-17.6,83, 6,0.5,1,AMBER,22)
	capsule(-112,79,PINK)
	desk(-112,-31.8,91,"FILE  00",AMBER)
	label("Records",-115,-22,94, 17,4,0.2,F.Front,"PROTOTYPE 00\nIt remembers who helped it.",AMBER)
	out.recall = h.prompt(box("Recall",-119,-29,90,2,5.5,2,AMBER,M.Neon),"Return to plaza","Records",0.5,7)

	for i, spec in lifts do
		parent = group("Lift"..i)
		local x, z = spec.x, spec.z
		local ok, err = pcall(function()
			workspace.Terrain:FillBlock(CF(x,-8,z),V(16,24,16),M.Air)
			workspace.Terrain:FillBlock(CF(x,-12,z),V(24,16,24),M.Air)
		end)
		if not ok then warn("Shaft terrain: "..tostring(err)) end
		box("Back",x-7.6,-11,z, 0.8,44,16,INK)
		for _, s in { -1,1 } do
			box("Side",x,-11,z+s*7.6, 16,44,0.8,STEEL)
			box("Jamb",x+7.6,-11,z+s*6.5, 0.8,44,3,INK)
		end
		box("Lintel",x+7.6,10,z, 0.8,2,10,INK)
		box("Shaft",x+7.6,-11.6,z, 0.8,23.6,10,INK)
		box("Cap",x,10.8,z, 16,0.4,16,STEEL)
		local lift = { stops = {}, label = spec.label }
		table.insert(out.lifts,lift)
		for stop, y in { 0,-DEPTH } do
			local gate = box("LandingDoor",x+7.6,y+4.6,z, 0.65,8.8,10,STEEL,M.DiamondPlate)
			gate.CanCollide = stop == 2
			gate.Transparency = stop == 1 and 1 or 0
			local call = box("CallButton",x+8.25,y+4,z+6, 0.6,2,1,AMBER,M.Neon)
			local lamp = strip(x+8.08,y+7,z+6, 0.25,0.45,2,stop == 1 and ICE or ORANGE)
			label("LiftLabel",x+8.1,y+10,z, 0.25,1.7,13,F.Right,spec.label,AMBER)
			local pp = h.prompt(call,"Call lift",spec.label,0.2,7)
			pp.Enabled = stop == 2
			table.insert(lift.stops,{ gate = gate, prompt = pp, lamp = lamp })
		end
		local car = Instance.new("Model")
		car.Name, car.Parent = "Cabin", parent
		parent = car
		local floor = box("Platform",x,-0.25,z, 14.4,0.9,14.4,STEEL,M.DiamondPlate)
		car.PrimaryPart = floor
		box("Ceiling",x,9.55,z,14.4,0.5,14.4,INK)
		strip(x,9.22,z, 1,0.15,9,WHITE,15)
		box("Back",x-6.95,4.7,z, 0.5,9,14,STEEL)
		for _, s in { -1,1 } do
			box("Rail",x,4.7,z+s*6.95, 14,9,0.5,INK)
			strip(x,3.4,z+s*6.66, 14,0.25,0.1,AMBER)
		end
		local panel = box("Panel",x-6.4,4,z, 0.5,3,4,AMBER)
		h.sign(panel,F.Right,"G  /  B1",INK,AMBER)
		lift.car, lift.floor = car, floor
		lift.ride = h.prompt(panel,"Descend to B1",spec.label,0.25,11)
	end
	return out
end

return Facility
