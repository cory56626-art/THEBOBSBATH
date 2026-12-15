-- Shared dimensions and tuning in studs, seconds and radians.
local R = {}
R.paint = { {241,87,38}, {25,184,197}, {255,192,35}, {141,106,245} }
R.speed = { 78, 94, 55, 78 }
R.route = { {119,77}, {111,68}, {80,68}, {70,80}, {70,168}, {83,181}, {107,181}, {119,166} }
function R.drive(speed,gas,steer,dt,limit)
	local target=gas*(if gas<0 then 32 else limit)
	local change=math.clamp(target-speed,-dt*68,dt*68)
	if gas==0 then change=math.clamp(change,-dt*24,dt*24) end
	local turn=-steer*math.clamp(speed/14,-1,1)*(2.05-0.65*math.min(1,math.abs(speed)/80))
	return change,turn
end
function R.impact(delta)
	return math.clamp(math.floor((delta-21)*0.86),0,60)
end
function R.spring(distance,vertical,gravity)
	-- At the 1.8 stud ride height each wheel carries a quarter of the car's mass.
	return math.clamp(gravity+(1.8-distance)*180-vertical*19,0,gravity*3.4)
end
function R.inputValid(throttle,steer)
	return type(throttle)=="number" and type(steer)=="number" and math.abs(throttle)<=1 and math.abs(steer)<=1
end
return R
