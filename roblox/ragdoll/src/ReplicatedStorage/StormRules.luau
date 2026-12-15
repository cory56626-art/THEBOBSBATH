-- Server and clients share the same clock, path and landing points.
local R={}
R.cycle={"Tornado","Flood","Meteor","Quake"}
R.length={Tornado=32,Flood=36,Quake=24,Meteor=32}
R.lead=9
R.interval=1.65
R.names={Tornado="TWISTER",Flood="FLASH FLOOD",Meteor="METEOR SHOWER",Quake="EARTHQUAKE"}
R.hints={Tornado="Keep clear of the funnel",Flood="Climb the north stairs",Meteor="Avoid the orange circles",Quake="Move into open space"}
function R.funnel(t)
	local a=math.clamp(t/R.length.Tornado,0,1)
	return -157+316*a,45+63*math.sin(math.pi*a)+12*math.sin(a*math.pi*4)
end
function R.tide(t)
	return math.max(0, math.min(t/11,1,(R.length.Flood-t)/10))*7.7
end
function R.landing(i,seed)
	-- First fall visible from spawn. No random calls in the renderer.
	return (i*139+seed*73+163)%314-157, (i*97+seed*23+209)%285-129,2.4+i*R.interval
end
function R.pulse(t)
	return math.floor(t/2.8)
end
return R
