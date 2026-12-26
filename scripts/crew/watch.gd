extends RefCounted
## A walk through one linked, pressurised station. Marks are authored in
## Blender. The only inferred paths run down the clear aisle to each mark.
const Art:=preload("res://scripts/crew/crew_art.gd")
const Seal:=preload("res://scripts/sim/pressure.gd")
const Works:=preload("res://scripts/structures/field_works.gd")
const PROFILES:=[&"inez",&"sam",&"noor"]
const JOBS:=["Testing the drive controller","Sampling the nursery","Aligning the optics"]
const DESK:=["Reviewing the power log","Checking the air loop","Updating the flight plan"]
const HEIGHT:=.90
const SEAT:=.467
const PACE:=1.15
const LANE:=.36
var index:int
var actor:=Art.new()
var hub:int
var cabin:int
var lab:int
var call_name:String
var activity:="On approach"
var entering:=true
var at_desk:=false
var focused:=false
var _steps:=[]
var _part:=0
var _clock:=0.
var _last:=Vector3.ZERO
var _heading:=0.
var _program:=""
var _last_activity:=&""
var _queued:={}
var _initial:=true
var _sidestep:=0.
var _side:=0.


func _init(slot:int,record:Dictionary) -> void:
	index=slot
	call_name=Art.PROFILES[PROFILES[slot]][0]
	actor.name=call_name
	_queued=record


func snapshot() -> Dictionary:
	if _steps.is_empty():return _queued.duplicate()
	return {"hub":hub,"path":_program,"leg":_part,"clock":_clock,"heading":_heading,"lab":lab}


func bind(camp:Works,wing:int,workshop:int) -> void:
	var previous:=not _steps.is_empty()
	cabin=wing
	hub=camp.yard.units[cabin].parent
	lab=workshop
	var home:Node3D=camp.rigs[hub]
	var program:="arrival" if not previous else "quarters"
	if _queued.get("hub",0)==hub:
		program=_queued.path
		if program=="lab" and lab<=0:program="quarters"
	_path(camp,program)
	if _queued.get("hub",0)==hub and program==_queued.path and _queued.leg<_steps.size():
		_part=_queued.leg
		_clock=_queued.clock
		_heading=_queued.heading
	else:_heading=PI+home.rotation.y
	_queued={}
	if not actor.player:actor.configure(PROFILES[index],not entering)
	_initial=true


func _mark(position:Vector3,heading:Vector3,action:StringName,seconds:float,duty:String,gate:="") -> void:
	var walking:=action==&"walk"
	var direction:=heading if not walking else position-_last
	var yaw:=atan2(-direction.x,-direction.z) if direction.length_squared()>.00001 else _heading
	var duration:=maxf(.001,_last.distance_to(position)/seconds) if walking else seconds
	_steps.append({"p":position,"yaw":yaw,"mode":action,"duration":duration,
		"speed":seconds if walking else 0.,"duty":duty,"gate":gate})
	_last=position


func _go(to:Vector3,duty:String,gate:="",speed:=PACE) -> void:
	_mark(to,Vector3.ZERO,&"walk",speed,duty,gate)


func _wait(at:Dictionary,mode:StringName,seconds:float,duty:String) -> void:
	_mark(at.p,at.facing,mode,seconds,duty)


func _inside(home:Node3D,z:float,x:=LANE) -> Vector3:
	return home.to_global(Vector3(x,HEIGHT,z))


func _path(camp:Works,program:String) -> void:
	_steps=[]
	_clock=0.
	_part=0
	_program=program
	entering=program=="arrival"
	var home:Node3D=camp.rigs[hub]
	var wing=camp.rigs[cabin]
	var rest:Dictionary=wing.anchor(call_name+"Rest")
	var desk:Dictionary=wing.anchor(call_name+"Work")
	var seat:Dictionary=wing.anchor(call_name+"Seat")
	seat.p-=Vector3.UP*SEAT
	var station_z:float=home.to_local(rest.p).z
	if entering:
		var front:=home.to_global(Vector3(LANE,.045,-12.4))
		_mark(front,home.global_basis.z,&"idle",1.3,"At the ramp")
		_go(home.to_global(Vector3(LANE,.75,-9.27)),"Climbing aboard","",1.21)
		_go(_inside(home,-6.60),"Entering the airlock","outer")
		_mark(_last,home.global_basis.z,&"idle",1.86,"Changing suit","seal")
		_go(_inside(home,-3.32),"Stepping through the inner hatch","inner")
		_go(_inside(home,3.87,.58),"Heading for quarters")
		_go(_inside(home,5.53),"Heading for quarters","home")
		_go(_inside(home,station_z),"Finding a berth")
		_go(rest.p,"Unpacking")
		_wait(rest,&"idle",4.4,"Unpacking")
		_wait(rest,&"inspect",3.68,"Checking in")
		return
	# Off-watch crew turn back into the aisle. Rest points at the
	# locker to unpack, which leaves the visitor behind the performer.
	var lounge:={"p":rest.p,"facing":-rest.facing}
	_wait(lounge,&"idle",4.6+float(index)*1.3,"Off duty")
	_wait(lounge,&"inspect",4.6,"Reading the shift log")
	_go(desk.p,"Heading to the desk")
	_wait(desk,&"idle",1.57,"Reviewing the shift")
	_mark(seat.p,seat.facing,&"seated",.62,"Sitting down","sit")
	_wait(seat,&"seated",18.8+float(index)*2.15,DESK[index])
	_mark(desk.p,desk.facing,&"idle",.56,"Leaving the desk","stand")
	_wait(desk,&"inspect",3.4,"Checking notices")
	if program=="lab" and lab:
		var station:Dictionary=camp.rigs[lab].anchor(call_name+"Work")
		var work_z:float=home.to_local(station.p).z
		_go(_inside(home,station_z),"Heading to the lab")
		_go(_inside(home,13.99),"Heading to the lab")
		_go(_inside(home,15.7),"Heading to the lab","wing")
		_go(_inside(home,work_z),"Checking the instruments")
		_go(station.p,"Taking station")
		_wait(station,&"idle",1.36,"Taking station")
		_wait(station,&"operate",29.+index*1.45,JOBS[index])
		_wait(station,&"inspect",4.22,"Recording results")
		_wait(station,&"operate",15.2,JOBS[index])
		_wait(station,&"idle",2.8,"Taking a break")
		_go(_inside(home,work_z,-LANE),"Returning to quarters")
		_go(_inside(home,15.87,-LANE),"Returning to quarters")
		_go(_inside(home,13.82,-LANE),"Returning to quarters","wing")
		_go(_inside(home,station_z,-LANE),"Returning to quarters")
	else:
		_wait(desk,&"idle",4.6+float(index),"On the radio")
	_go(rest.p,"Returning to berth")
	_wait(lounge,&"idle",4.65,"Off duty")


func _can_pass(camp:Works,s:Dictionary) -> bool:
	var u:Dictionary=camp.yard.units[hub]
	match s.gate:
		"outer":return u.lock.outer>=Seal.SAFE or _clock>s.duration*.67
		"seal":return u.lock.chamber>=minf(u.pressure-.012,.92) and u.lock.outer<.001 and u.pressure>.66
		"inner":return u.lock.inner>=Seal.SAFE or _clock>s.duration*.79
		"home":
			camp.crew_passage[hub]=true
			return u.lock.rear>=Seal.SAFE
		"wing":
			camp.crew_passage[cabin]=true
			return camp.yard.units[cabin].lock.rear>=Seal.SAFE
	return true


func _pose(s:Dictionary) -> Vector3:
	if not _part:return s.p
	var start:Vector3=_steps[_part-1].p
	var t:=clampf(_clock/s.duration,0.,1.)
	if s.mode==&"walk":return start.lerp(s.p,t)
	if s.gate in ["sit","stand"]:return start.lerp(s.p,smoothstep(.03,.94,t))
	return s.p


func step(camp:Works,dt:float,eye:Vector3,feet:Vector3,active_lab:int) -> void:
	var home:Node3D=camp.rigs[hub]
	var s:Dictionary=_steps[_part]
	var at:=_pose(s)
	var yaw:float=s.yaw
	var enabled:=_can_pass(camp,s)
	if entering:
		var z:float=home.to_local(at).z
		if z< -3.48:camp.inbound[hub]=z
	elif _program=="lab" and active_lab!=lab and not camp.rigs.has(lab):
		bind(camp,cabin,active_lab)
		return
	var lock:Dictionary=camp.yard.units[hub].lock
	var inside:bool=not entering or _part>3 or (_part==3 and (_clock>0. or lock.chamber>.27))
	var mode:StringName=s.mode
	activity=s.duty
	at_desk=s.mode==&"seated"
	focused=false
	var adjust:=0.
	if mode==&"walk" and enabled and _part>3 and entering:
		# Commit to one side while passing a visitor, then ease back to
		# the centre before the pressure collar narrows the aisle.
		var point:=home.to_local(at)
		var visitor:=home.to_local(feet)
		var offset:=absf(point.z-visitor.z)
		if absf(point.z)<4.25 and absf(point.y-visitor.y)<1.4 and absf(visitor.x)<1.22 and offset<2.:
			if _side==0.:_side=1. if visitor.x<.18 else -1.
			var x:=clampf(visitor.x+_side*.84,-.96,.96)
			adjust=(x-point.x)*(1.-smoothstep(.55,2.,offset))*(1.-smoothstep(3.1,4.25,absf(point.z)))
		else:_side=0.
	_sidestep=move_toward(_sidestep,adjust,dt*1.74)
	at+=home.global_basis.x*_sidestep
	if not enabled:
		mode=&"idle"
		activity="Waiting for the hatch"
	if s.gate=="seal" and not enabled:activity="Waiting for pressure"
	if mode==&"idle" and inside:
		var relative:=eye-at
		if relative.length_squared()<20. and relative.length_squared()>1. and camp.cabin in [cabin,hub,lab]:
			var target:=atan2(-relative.x,-relative.z)
			if absf(angle_difference(yaw,target))<2.45:
				focused=true
				yaw=lerp_angle(yaw,target,.75)
	if _initial:
		if _part==0:_heading=yaw
	else:_heading=rotate_toward(_heading,yaw,dt*3.15)
	actor.global_transform=Transform3D(Basis(Vector3.UP,_heading),at)
	if _initial:
		actor.reset_physics_interpolation()
		_initial=false
	var draw:=eye.distance_squared_to(at)<(120.*120. if not inside else 72.*72.)
	if actor.visible!=draw:
		actor.visible=draw
		actor.player.active=draw
		if draw:actor.reset_physics_interpolation()
	actor.set_inside(inside)
	actor.set_lamp(not inside)
	if draw:
		if focused:actor.set_look_target(eye)
		else:actor.clear_look_target()
		if mode!=_last_activity or actor.activity!=mode:
			actor.set_activity(mode,s.speed)
			_last_activity=mode
	if not enabled:return
	_clock+=dt
	if _clock>=s.duration:
		_clock=0.
		_part+=1
		if _part>=_steps.size():
			lab=active_lab
			_path(camp,"lab" if lab else "quarters")
