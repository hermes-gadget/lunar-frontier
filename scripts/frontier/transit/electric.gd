extends RefCounted
## Switchback drives draw through the two station inverters. The grid
## meters real kJ independently of the 5 Hz vehicle simulation. A small
## onboard capacitor bridges those clocks and accepts regenerative braking.
const Profile:=preload("res://scripts/frontier/transit/profile.gd")
const Interlock:=preload("res://scripts/frontier/transit/interlock.gd")
const RATES:=[1.2,3.2,6.,10.,16.]
const DEFAULT_KW:=3.2
const IDLE_KW:=.21
const CHARGER:=.94
const DRIVE:=.89
const REGEN:=.61
const G:=1.62
const ROLL:=.009
const ACCEL:=.82
const CAP_KJ:=96.
const TARE_KG:=1740.
var _limits:={}
var _costs:={}

func rebuild(lines:Dictionary)->void:
	_limits.clear()
	_costs.clear()
	for line in lines.values():
		if line.kind=="station":_limits[line.id]=_survey(line)

func _survey(line:Dictionary)->Array:
	# Lateral acceleration limit at curved signal approaches, propagated
	# backwards over braking distance. Drawbar capability limits the exit.
	var path:PackedVector3Array=line.path
	var limits:=PackedFloat32Array()
	limits.resize(path.size())
	limits.fill(Profile.SPEED.station)
	for i in range(1,path.size()-1):
		var a:=path[i]-path[i-1]
		var b:=path[i+1]-path[i]
		a.y=0.
		b.y=0.
		var bend:=a.angle_to(b)
		if bend>.005:
			var radius:=(a.length()+b.length())*.5/bend
			limits[i]=minf(limits[i],sqrt(radius*1.22))
	var out:=limits.duplicate()
	var back:=limits.duplicate()
	out[-1]=0.
	back[0]=0.
	for i in range(1,path.size()):
		var j:=path.size()-1-i
		var ds:float=line.offsets[i]-line.offsets[i-1]
		back[i]=minf(back[i],sqrt(back[i-1]*back[i-1]+2.*Interlock.BRAKE*ds))
		ds=line.offsets[j+1]-line.offsets[j]
		out[j]=minf(out[j],sqrt(out[j+1]*out[j+1]+2.*Interlock.BRAKE*ds))
	return [out,back]

func _limit(line:Dictionary,s:float,limits:PackedFloat32Array)->float:
	var offsets:PackedFloat32Array=line.offsets
	var i:=clampi(offsets.bsearch(s),1,offsets.size()-1)
	var fraction:=inverse_lerp(offsets[i-1],offsets[i],s)
	return sqrt(lerpf(limits[i-1]**2,limits[i]**2,fraction))

func drive(line:Dictionary,v:Dictionary,kg:float,distance:float,dt:float,profile:Array=[])->void:
	if distance<.0001:
		v.speed=0.
		v.wheel_kw=0.
		return
	if profile.is_empty():profile=_limits[line.id]
	var back:bool=v.mode=="return"
	var old:float=v.speed
	var sign_dir:=-1. if back else 1.
	var cap:=_limit(line,v.s,profile[int(back)])
	var brake:=Interlock.BRAKE
	# Allow for this step's travel as well as the rest of the braking curve.
	var target:=minf(old+ACCEL*dt,minf(cap,sqrt(maxf(0.,2.*brake*distance))))
	if target>old-brake*dt and old>0.:
		var safe:=sqrt(maxf(0.,(.5*brake*dt)**2+2.*brake*distance-brake*old*dt))-.5*brake*dt
		target=minf(target,maxf(0.,safe))
	var run:=minf(distance,(old+target)*.5*dt)
	var dy:float=Profile.sample(line,v.s+sign_dir*run).y-Profile.sample(line,v.s).y
	var grade:=dy/maxf(.00001,run)
	var resistance:=G*(ROLL+grade)
	var mass:=(TARE_KG+kg)/1000. # tonnes: work below is in kJ
	var stored:float=maxf(0.,v.cap_kj-IDLE_KW*dt)
	var powered:=stored*DRIVE
	var half:=.5*resistance*dt
	var reachable:=sqrt((old-half)**2+2.*powered/mass)-half
	target=clampf(reachable,0.,target)
	run=minf(distance,(old+target)*.5*dt)
	var work:=mass*(.5*(target*target-old*old)+resistance*run)
	var cost:=work/DRIVE if work>=0. else work*REGEN
	v.cap_kj=clampf(stored-cost,0.,CAP_KJ)
	v.recovered_kj=float(v.get("recovered_kj",0.))+maxf(0.,v.cap_kj-stored)
	v.wheel_kw=cost/dt
	v.speed=target
	v.s+=sign_dir*run

static func rating(stop:Dictionary)->float:
	return stop.get("rail_kw",DEFAULT_KW)

func distribute(d:Node)->void:
	# Each car retains the exact share it asked for last tick, including
	# across a save. It may have just coasted to a platform since then.
	for v:Dictionary in d.fleet.values():
		var line:Dictionary=d.lines[v.line]
		if line.kind!="station":continue
		var received:=0.
		for uid:int in v.get("feeds",{}):
			var m:Dictionary=d.w.net.machines[uid]
			var total:float=m.get("charger_kw",0.)
			if total>0.:received+=float(m.get("charger_kj",0.))*v.feeds[uid]/total
		v.cap_kj=minf(CAP_KJ,float(v.get("cap_kj",0.))+received*CHARGER)
		v.grid_kj=float(v.get("grid_kj",0.))+received
		v.feeds={}
		v.charging=v.get("draw",false)
		v.draw=false
	for stop:Dictionary in d.stops.values():
		if stop.kind=="station":d.w.net.machines[stop.id].charger_kj=0.

func request(d:Node,stop:Dictionary)->float:
	var waiting:=[]
	var rate:=rating(stop)
	for v:Dictionary in d.fleet.values():
		if not v.get("draw",false) or v.cap_kj>=24.:continue
		var line:Dictionary=d.lines[v.line]
		if stop.id in [line.a,line.b]:waiting.append(v)
	if waiting.is_empty():rate=0.
	for v in waiting:v.feeds[stop.id]=rate/waiting.size()
	d.w.net.machines[stop.id].charger_kw=rate
	return rate

func price(line:Dictionary,kg:float,kw:float,return_kg:=0.)->Dictionary:
	# Reserve-free estimate using the same curves, grades, acceleration
	# and deceleration as the train. Signals may increase the real time.
	var key:=[line.get("id",0),line.a,line.b,line.length,kg,kw,line.get("interval",0),return_kg]
	for stop in line.get("calls",[]):key.append_array([stop.at,stop.dwell])
	if key in _costs:return _costs[key]
	var table:Array=_limits[line.id] if line.has("id") else _survey(line)
	var car:={"s":0.,"speed":0.,"cap_kj":0.,"mode":"out"}
	var out:=0.
	var cycle:=0.
	var energy:=0.
	for back in [false,true]:
		car.mode="return" if back else "out"
		car.speed=0.
		car.next_call=0
		for tick in 20000:
			var left:float=car.s if back else line.length-car.s
			if left<.01:break
			if car.cap_kj<24.:
				car.cap_kj+=kw*CHARGER
				energy+=kw
			var distance:=preload("res://scripts/frontier/transit/calls.gd").distance(line,car)
			drive(line,car,return_kg if back else kg,minf(left,distance),1.,table)
			cycle+=1.
			if line.has("calls"):
				var call:=preload("res://scripts/frontier/transit/calls.gd").upcoming(line,car)
				if call and absf(call.at-car.s)<.01:
					cycle+=call.dwell
					car.s=call.at
					car.speed=0.
					car.next_call+=1
		if not back:out=cycle
	var result:={"out":out,"cycle":cycle,"energy":energy/3600.}
	_costs[key]=result
	return result
