extends "res://scripts/vehicles/plume.gd"
## Reuse the optical plume integral, binding it to Oriole's actual nozzle
## dimensions. The original Harrier manifest and its film remain independent.
const Shuttle:=preload("res://scripts/frontier/orbit/ride_hull.gd")
const Rescue:=preload("res://scripts/frontier/orbit/ride_capsule.gd")
var _bell_count:=0
var _last_power:=-1.
var _pulse:=0.
var _lip:=0.


func make(quality:int,capsule:bool,attitude:bool)->void:
	_bank=Node3D.new()
	_bank.name="Chambers"
	add_child(_bank)
	_lip=Rescue.EXIT_Y if capsule else Shuttle.EXIT_Y
	_bell_count=4 if capsule else 2
	for i in _bell_count:
		var at:=Vector3.RIGHT*Shuttle.ENGINE_X*(1. if i else -1.)
		var radius:=Shuttle.EXIT_R
		if capsule:
			at=Basis(UP,PI*.5*i).z*Rescue.THRUST_RING
			radius=Rescue.EXIT_R
		_attach(str(i),at+UP*_lip,Vector3.DOWN,Vector3.ONE*radius,14.6,.49,Kind.BELL)
		var jet:Outlet=outlets[str(i)]
		jet.lamp.omni_range=1.79 if capsule else 5.54
		jet.lamp.light_color=Color("fcd8af")
	if attitude and not capsule:
		for i in 4:
			var azimuth:float=PI/6.*[1.,11.,5.,7.][i]
			var axis:=Basis(UP,azimuth).z
			var mouth:=axis*2.931+UP*12.651
			_attach(JETS[i],mouth,axis,Vector3.ONE*.149,10.8,.64,Kind.VALVE)
	set_detail(quality)


func settle(steering:float)->void:
	_pulse=clampf(steering,-1.,1.)


func fire(t:float,thrust:float,altitude:float)->void:
	if _last_power==0. and thrust==0. and _pulse==0.:return
	var phase:=fposmod(t,TAU)
	for i in _bell_count:
		var jet:Outlet=outlets[str(i)]
		_fire(jet,thrust,phase,altitude+_lip)
		jet.lamp.light_energy*=.145 if _bell_count==4 else .77
		if detail<2 and _bell_count==4 and i%2:jet.lamp.visible=false
	if outlets.size()>_bell_count:
		for i in 4:
			var power:=maxf(0.,_pulse if i<2 else -_pulse)
			_fire(outlets[JETS[i]],power,phase)
	_last_power=thrust+absf(_pulse)
	visible=_last_power>0.
