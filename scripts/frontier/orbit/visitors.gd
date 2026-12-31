extends Node3D
## One presentation-only Oriole per active pad. Cold restores, EVA,
## portholes and the yard camera all see the same service clock.
const Ship:=preload("res://scripts/frontier/orbit/oriole.gd")
const Ride:=preload("res://scripts/frontier/orbit/crossing_view.gd")
const Service:=preload("res://scripts/frontier/orbit/services.gd")
const AXIAL:=Basis(Vector3.RIGHT,-PI*.5)
var ships:Dictionary[int,Ship]={}
var _level:=-1


func _stow(id:int)->void:
	if is_instance_valid(ships[id]):ships[id].free()
	ships.erase(id)


func clear()->void:
	for id:int in ships.keys():_stow(id)


static func _progress(r:Dictionary,between:float)->float:
	var t:float=r.elapsed+between
	match r.phase:
		"climb":return clampf(t/Service.UP,0.,1.)
		# Freight may wait here indefinitely for receiving capacity.
		# The registered faces stay together throughout that wait.
		"approach","berth":return 1.
		"fall":return clampf(1.-t/Service.DOWN,0.,1.)
		_:return 0.


static func _relative(s:float,leaving:bool,sun:Vector3)->Transform3D:
	# Match the passenger camera's braking curve and 21 cm/s terminal
	# rate exactly. At contact the collar is the nose plane, +Y points
	# into the port, and all lateral and angular error has disappeared.
	var left:=maxf(0.,Ride.CONTACT-s)*24.
	var distance:=.21*left+.046*left*left*left
	var settle:=1.-smoothstep(Ride.FINAL,.786,s)
	var offset:=Vector3(1.38,.824,0.)*settle
	# Beyond the short final, diverging tracks let a departing shuttle
	# pass its replacement. The fourth-order term joins the near curve
	# without a speed or acceleration step and carries the hull beyond
	# the station's 3.2 km far plane before it is stowed.
	var run:=maxf(Ride.FINAL-s,0.)
	var lane:=smoothstep(0.,.094,run)*(1. if leaving else -1.)
	distance+=1220000.*run*run*run*run
	offset.x+=lane*(11.4+distance*.027)
	offset.y+=run*run*distance*.93
	# Bank the roof toward the actual orbital sun out on the free leg.
	var roll:=Basis(Vector3.BACK,-.09*settle-.49*sun.x*absf(lane))
	var yaw:=Basis(Vector3.UP,.084*settle+.046*lane)
	var axis:=roll*yaw*AXIAL
	return Transform3D(axis,offset+Vector3.BACK*distance-axis.y*Ship.NOSE)


func _move(ship:Ship,r:Dictionary,s:float,port:Transform3D,day:Vector3)->void:
	var leaving:bool=r.phase=="fall"
	var sun:=port.basis.transposed()*day
	var pose:=port*_relative(s,leaving,sun)
	var jump:=ship.position.distance_squared_to(pose.origin)>64.
	ship.transform=pose
	ship.capture(smoothstep(Ride.CONTACT,.992,s))
	var pulse:=smoothstep(.584,.608,s)-smoothstep(.621,.635,s)
	pulse-=.65*(smoothstep(.693,.705,s)-smoothstep(.716,.731,s))
	ship.trim(.82*pulse)
	ship.sample(0.,0.,Service.DOWN*(1.-s) if leaving else Service.UP*s)
	if jump:ship.reset_physics_interpolation()


func sync(o,_dt:float)->void:
	if _level!=o.w.quality:
		clear()
		_level=o.w.quality
	var fleet:Dictionary=o.routes.fleet
	for id:int in ships.keys():
		if not fleet.has(id):_stow(id)
	# Same unconsumed tenth of a second that drives the passenger view.
	# Integrating a separate dt would drift on a restore or time advance.
	var between:=clampf(o._clock,0.,.1)
	var dome=o.room.dome
	var day:Vector3=dome.day if dome else Vector3.UP
	for id:int in fleet:
		var r:Dictionary=fleet[id]
		var s:=_progress(r,between)
		if s<Ride.LIMB:
			if ships.has(id):_stow(id)
			continue
		if not ships.has(id):
			var vehicle:=Ship.new()
			vehicle.name="Oriole"+str(id)
			vehicle.riding=true
			add_child(vehicle)
			vehicle.make(_level)
			if dome:dome.isolate(vehicle)
			ships[id]=vehicle
		_move(ships[id],r,s,o.station.collar(r.dock),day)
