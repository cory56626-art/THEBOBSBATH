local Fleet=require("../src/ReplicatedStorage/FleetRules")
local R=require("../src/ReplicatedStorage/StormRules")
assert(Fleet.inputValid(0.6,-1) and not Fleet.inputValid(0/0,1))
assert(not Fleet.inputValid(1,1.01) and not Fleet.inputValid("1",0))
assert(Fleet.spring(1.8,0,120)==120 and Fleet.spring(2.9,5,120)==0)
assert(Fleet.impact(21)==0 and Fleet.impact(87)>45 and Fleet.impact(160)==60)
for _,fps in {20,30,60,120} do
	local speed=0
	for _=1,2*fps do speed+=Fleet.drive(speed,1,0,1/fps,78) end
	assert(math.abs(speed-78)<0.2)
	local _,forward=Fleet.drive(speed,1,1,1/fps,78)
	local _,backward=Fleet.drive(-32,-1,1,1/fps,78)
	assert(forward<0 and backward>0)
	for _=1,4*fps do speed+=Fleet.drive(speed,0,0,1/fps,78) end
	assert(math.abs(speed)<0.01)
end
assert(R.tide(-1)==0 and R.tide(13)==7.7 and R.tide(R.length.Flood)==0)
local x,z=R.funnel(16)
assert(math.abs(x)<2 and z>100)
for i=0,17 do
	local a,b,t=R.landing(i,2)
	local x2,y2,at=R.landing(i,2)
	assert(a==x2 and b==y2 and t==at and math.abs(a)<180 and math.abs(b)<180)
	assert(t>2 and t<R.length.Meteor)
end
for _,kind in R.cycle do assert(R.hints[kind] and R.names[kind] and R.length[kind]) end
for _,screen in {{568,320},{667,375},{844,390},{1180,820},{1920,1080}} do
	local w,h=table.unpack(screen)
	local base=math.clamp(math.min(w/850,h/390),0.8,1.55)
	local fit=math.min(base,(w-32*base)/500,(h-76)/292)
	assert(500*fit<w and 292*fit<=h-75)
	assert(36*base>=28 and 44*fit>=34)
end
print("Fleet, weather and sandbox layout ALL PASSED")
