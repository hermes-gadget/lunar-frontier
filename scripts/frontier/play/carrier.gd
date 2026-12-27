extends RigidBody3D
## R2 single-axle carrier. The axle is an independent, unpowered Jolt body.
## Local zero is the ground under the axle. Forward is -Z, as for Kestrel.
## The joint transmits drawbar force. Only Kestrel's motors can draw charge.
const Rover:=preload("res://scripts/vehicles/kestrel.gd")
const Bodywork:=preload("res://scripts/frontier/play/carrier_art.gd")
const Record:=preload("res://scripts/frontier/sim/carrier_record.gd")
const LENS:=Vector3(0.,1.39,1.555)
const BUMPER:=1.561
const CAPACITY:=900.
const TARE:=275.
const MOUNT:=Record.MOUNT
const ARM:=Record.ARM
const EYE:=Record.EYE
const TRACK:=1.47
const RADIUS:=Rover.RADIUS
const BED:=AABB(Vector3(-1.78,.16,-1.52),Vector3(3.56,2.04,3.04))
const DRAWBAR:=AABB(Vector3(-.45,.66,-ARM),Vector3(.9,.54,ARM-1.47))
const STOP_ANGLE:=.68 # Leave room to brake before reaching the yaw limit.
const MAX_BEND:=1.01
const COST:={"chassis":1}

var car:Rover
var art:=Bodywork.new()
var hitch:Generic6DOFJoint3D
var paid:=false
var payload:=0.
var brake:=1.
var grounded:=0
var folded:=false
var heights:=[RADIUS,RADIUS]
var spin:=[0.,0.]
var rate:=[0.,0.]
var contact_points:=[Vector3.ZERO,Vector3.ZERO]
var wheel_pressure:=[0.,0.]
var wheel_slip:=[0.,0.]
var wheel_grounded:=[false,false]
var _ray:=PhysicsRayQueryParameters3D.new()
var _tier:CollisionShape3D

static func _support(space:PhysicsDirectSpaceState3D,p:Vector3)->Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.54,p-Vector3.UP*1.55,1))

static func fit(rover:Rover)->Dictionary:
	# Use the surface that the wheels will touch. Terrain alone cannot tell
	# a bridge deck from a canyon or a tunnel floor from the mountain above.
	var space:=rover.get_world_3d().direct_space_state
	var anchor:Vector3=rover.global_transform*MOUNT
	var rear:=rover.global_basis.z.slide(Vector3.UP).normalized()
	var side:=Vector3.UP.cross(rear)
	var centre:=anchor+rear*ARM-Vector3.UP*MOUNT.y
	var left:=_support(space,centre-side*TRACK)
	var right:=_support(space,centre+side*TRACK)
	if left.is_empty() or right.is_empty() or minf(left.normal.y,right.normal.y)<.86:
		return {"error":"Both carrier wheels need a clear, level surface"}
	var rise:float=(left.position.y+right.position.y)*.5-centre.y
	var tilt:float=(right.position.y-left.position.y)/(2.*TRACK)
	if absf(rise)>.92 or absf(tilt)>.24:return {"error":"Choose a gentler slope for the carrier"}
	rear=rear*sqrt(1.-rise*rise/(ARM*ARM))+Vector3.UP*rise/ARM
	side=(side+rear.cross(side)*tilt).normalized()
	var axes:=Basis(side,rear.cross(side),rear)
	var pose:=Transform3D(axes,anchor-axes*EYE)
	for sign_x:float in [-1.,1.]:
		var wheel:=pose*Vector3(sign_x*TRACK,0,0)
		var hit:=_support(space,wheel)
		if hit.is_empty() or absf(hit.position.y-wheel.y)>.12:
			return {"error":"Uneven footing under the carrier"}
	var q:=PhysicsShapeQueryParameters3D.new()
	q.collision_mask=7
	var box:=BoxShape3D.new()
	q.shape=box
	for bounds:AABB in [BED,DRAWBAR]:
		q.transform=pose.translated_local(bounds.get_center())
		box.size=bounds.size
		if not space.intersect_shape(q,1).is_empty():return {"error":"Clear 6 m behind Kestrel and stand beside the cab"}
	return {"error":"","pose":pose}

func overlaps(bounds:AABB)->bool:
	return (global_transform*BED).intersects(bounds) or (global_transform*DRAWBAR).intersects(bounds)

func _shape(id:String,size:Vector3,offset:Vector3)->CollisionShape3D:
	var box:=BoxShape3D.new()
	box.size=size
	var shape:=CollisionShape3D.new()
	shape.name=id
	shape.shape=box
	shape.position=offset
	add_child(shape)
	return shape

func couple(rover:Rover,pose:Transform3D,was_paid:bool,quality:=0)->void:
	car=rover
	paid=was_paid
	name="OutriderR2"
	collision_layer=4
	collision_mask=1
	can_sleep=false
	continuous_cd=true
	linear_damp_mode=DAMP_MODE_REPLACE
	angular_damp_mode=DAMP_MODE_REPLACE
	linear_damp=0.
	angular_damp=0.
	center_of_mass_mode=CENTER_OF_MASS_MODE_CUSTOM
	_shape("Deck",Vector3(2.19,1.,2.93),Vector3(0,1.,0.))
	_tier=_shape("Pallets",Vector3(1.81,.68,2.38),Vector3(0,1.84,0))
	_shape("Drawbar",Vector3(.52,.25,ARM-1.32),Vector3(0,MOUNT.y,-(ARM+1.32)*.5))
	for side:float in [-1.,1.]:
		_shape("SkirtL" if side<0 else "SkirtR",Vector3(.55,1.,1.44),Vector3(side*TRACK,.93,0.))
	set_payload(0.)
	_ray.collision_mask=1
	# Construct the neutral joint first. A load restored halfway through a
	# bend must keep the same yaw stops as a newly fitted carrier.
	global_transform=rover.global_transform.translated_local(MOUNT-EYE)
	hitch=Generic6DOFJoint3D.new()
	hitch.name="DrawbarEye"
	hitch.position=EYE
	for axis in ["x","y","z"]:
		var limit:=MAX_BEND if axis=="y" else .69
		hitch.call("set_flag_"+axis,Generic6DOFJoint3D.FLAG_ENABLE_LINEAR_LIMIT,true)
		hitch.call("set_flag_"+axis,Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT,true)
		hitch.call("set_param_"+axis,Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT,-limit)
		hitch.call("set_param_"+axis,Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT,limit)
	add_child(hitch)
	hitch.node_a=hitch.get_path_to(rover)
	hitch.node_b=hitch.get_path_to(self)
	global_transform=pose
	add_child(art)
	art.make(car,quality)
	reset_physics_interpolation()

func set_payload(kg:float)->void:
	payload=clampf(kg,0.,CAPACITY)
	_tier.disabled=payload<=0.
	_tier.position.y=1.84 if payload>CAPACITY*.5 else 1.28
	if art.is_inside_tree():art.sync(self)
	mass=TARE+payload
	center_of_mass=Vector3(0,.85+.56*payload/mass,-.22)
	inertia=Vector3(1.32,1.94,1.22)*TARE+Vector3(.96,1.06,.64)*payload

func bend()->float:
	var axis:=car.global_basis.y
	return car.global_basis.z.signed_angle_to(global_basis.z.slide(axis).normalized(),axis)

func controls(throttle:float,demand:float)->Vector2:
	var angle:=absf(bend())
	var reversing:=throttle<0. or car.forward_mps<-.1 and throttle==0.
	folded=reversing and angle>STOP_ANGLE
	if folded:throttle=0.
	# A high deck and a passive axle need room to brake. Keep full torque
	# for starts, then taper traction and use the trailer's own friction brakes.
	var limit:=lerpf(2.25,.55,smoothstep(.1,.55,angle)) if reversing else 9.
	var speed:=car.speed_mps
	throttle*=1.-smoothstep(limit*.86,limit,speed)
	demand=maxf(demand,1. if folded else smoothstep(limit,limit*1.16,speed))
	brake=maxf(demand,car.assist_brake)
	if car.forward_mps*throttle<-.1 or car.obstacle_stop:brake=1.
	return Vector2(throttle,demand)

func _physics_process(_dt:float)->void:
	if not is_instance_valid(car):return
	if car.freeze and freeze:return
	art.sync(self)
	if car.freeze!=freeze:
		if car.freeze:
			linear_velocity=Vector3.ZERO
			angular_velocity=Vector3.ZERO
		freeze=car.freeze

func _integrate_forces(state:PhysicsDirectBodyState3D)->void:
	if not car or freeze:return
	var pose:=state.transform
	var space:=state.get_space_state()
	var up:=pose.basis.y
	var com:=pose*center_of_mass
	grounded=0
	for i in 2:
		var hub:=pose.origin+pose.basis.x*(TRACK if i else -TRACK)
		_ray.from=hub+up*.88
		_ray.to=hub-up*.265
		var hit:=space.intersect_ray(_ray)
		if hit.is_empty() or hit.normal.dot(up)<.42:
			heights[i]=RADIUS-.255
			wheel_grounded[i]=false
			wheel_pressure[i]=0.
			wheel_slip[i]=0.
			rate[i]=move_toward(rate[i],0.,state.step*(.21+6.*brake))
			spin[i]=wrapf(spin[i]+state.step*rate[i],-PI,PI)
			continue
		grounded+=1
		var point:Vector3=hit.position
		var normal:Vector3=hit.normal
		var offset:float=(point-hub).dot(up)
		heights[i]=RADIUS+clampf(offset,-.255,.24)
		var velocity:=state.linear_velocity+state.angular_velocity.cross(point-com)
		var pressure:=mass*.5*clampf(Rover.LUNAR_G+offset*178.-velocity.dot(normal)*19.,0.,7.)
		var along:Vector3=(-pose.basis.z).slide(normal).normalized()
		var side:=along.cross(normal)
		var speed:=velocity.dot(along)
		var pedal:=1. if car.parked else brake
		var rolling:=.068+pedal*2.15
		var hold:=pedal*(1.-smoothstep(.06,.60,absf(speed)))
		var resistance:=hold*Rover.LUNAR_G*along.y-clampf(speed*12.,-rolling,rolling)
		var cornering:=Rover.LUNAR_G*side.y-velocity.dot(side)*8.7
		var friction:=(along*resistance+side*cornering)*mass*.5
		var grip:=pressure*Rover.TREAD_GRIP
		var force:=normal*pressure+friction.limit_length(grip)
		state.apply_force(force,point-pose.origin)
		contact_points[i]=point
		wheel_grounded[i]=true
		wheel_pressure[i]=pressure
		wheel_slip[i]=clampf((friction.length()-grip)/maxf(1.,grip),0.,1.)
		rate[i]=speed/RADIUS
		spin[i]=wrapf(spin[i]+state.step*rate[i],-PI,PI)

func snapshot()->Dictionary:
	return {"paid":paid,"pose":transform,"linear":linear_velocity,"angular":angular_velocity,
		"heights":heights.duplicate(),"spin":spin.duplicate(),"rate":rate.duplicate()}
