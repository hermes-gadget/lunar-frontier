extends RefCounted
## Survey the three real hulls before spending a hydraulic cycle. The
## landing point is always directly below the existing ground datum.
const Vehicle:=preload("res://scripts/vehicles/kestrel.gd")
const Relief:=preload("res://scripts/frontier/geo/stream.gd")
const Arc:=preload("res://scripts/frontier/sim/jack_arc.gd")
const LEDGE:="Rock face in the way"
const BLOCKED:="Clear equipment from the swing of the cab"
const PERSON:="Step clear of the cab and cargo deck"
const UNSAFE:="No stable landing · try low range away from the edge"

var _apron:=BoxShape3D.new()
var _query:=PhysicsShapeQueryParameters3D.new()

func _init()->void:
	_apron.size=Vector3(4.,1.6,5.)

func _clear(space:PhysicsDirectSpaceState3D,rig:Vehicle,pose:Transform3D)->String:
	# A person can stand clear of the solid hull but still be under a
	# moving tyre. Include all six bogies in the exclusion zone.
	_query.collision_mask=2
	_query.shape=_apron
	_query.transform=pose.translated_local(Vector3.UP*.47)
	if not space.intersect_shape(_query,1).is_empty():return PERSON
	_query.collision_mask=7
	_query.exclude=[rig.get_rid()]
	var reason:=""
	for piece in rig.get_children():
		if not piece is CollisionShape3D:continue
		_query.shape=piece.shape
		_query.transform=pose*piece.transform
		for hit in space.intersect_shape(_query,16):
			if hit.collider is CharacterBody3D:return PERSON
			if not hit.collider.get_parent() is Relief:reason=BLOCKED
			elif reason.is_empty():reason=LEDGE
	return reason

static func _feet(space:PhysicsDirectSpaceState3D,pose:Transform3D,z:float)->bool:
	# Both tracks need firm footing within ordinary suspension travel.
	for x in [-Vehicle.HALF_TRACK,Vehicle.HALF_TRACK]:
		var p:=pose*Vector3(x,0.,z)
		var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.1,p-Vector3.UP*Vehicle.DROOP,Vehicle.ROAD_LAYER)
		var hit:=space.intersect_ray(ray)
		if hit.is_empty() or hit.normal.y<.90 or hit.position.y>p.y+Vehicle.BUMP:return false
	return true

func _at(space:PhysicsDirectSpaceState3D,rig:Vehicle,start:Transform3D,landing:Transform3D,phase:float,pivot:bool)->String:
	var pose:=Arc.pose(start,landing,phase,pivot)
	var reason:=_clear(space,rig,pose)
	# A loaded tyre can leave the skirt touching the relief inside Jolt's
	# 4 cm shape margin. Accept that existing contact only as it separates
	# vertically. Any person or equipment still stops the pump.
	if reason==LEDGE and phase<Arc.RAISE and pose.origin.y-start.origin.y<.04:reason=""
	if reason=="" and pivot and not rig.jack_support(pose):return UNSAFE
	return reason

func _swing(space:PhysicsDirectSpaceState3D,rig:Vehicle,pose:Transform3D,pivot:bool)->String:
	# Lift first, rotate through the clear arc, then lower. A mid-swing
	# obstruction matters just as much as one at the landing point.
	var start:=rig.global_transform
	var steps:=maxi(24,ceili(start.basis.get_rotation_quaternion().angle_to(pose.basis.get_rotation_quaternion())/deg_to_rad(3.)))
	for i in range(1,steps):
		var blocked:=_at(space,rig,start,pose,float(i)/steps,pivot)
		if not blocked.is_empty():return blocked
	return ""

func obstruction(rig:Vehicle,cycle:Arc,phase:float)->String:
	var space:=rig.get_world_3d().direct_space_state
	var reason:=_at(space,rig,cycle.start,cycle.landing,phase,true)
	if reason.is_empty() and not cycle.returning and not _feet(space,cycle.landing,cycle.axle*Vehicle.HALF_BASE):return UNSAFE
	return reason

func plan(rig:Vehicle)->Dictionary:
	var p:=rig.global_position
	var space:=rig.get_world_3d().direct_space_state
	var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*.2,p-Vector3.UP*3.6,Vehicle.ROAD_LAYER))
	if hit.is_empty() or hit.normal.y<.90:return {"error":UNSAFE}
	var forward:=(-rig.global_basis.z).slide(hit.normal)
	if forward.length_squared()<.01:forward=Vector3.FORWARD.slide(hit.normal)
	var base:=Transform3D(Basis.looking_at(forward.normalized(),hit.normal),hit.position+Vector3.UP*.09)
	var reason:=_clear(space,rig,base)
	if reason==BLOCKED or reason==PERSON:return {"error":reason}
	if not _feet(space,base,0.):return {"error":UNSAFE}
	if reason.is_empty():
		if not _feet(space,base,-Vehicle.HALF_BASE) or not _feet(space,base,Vehicle.HALF_BASE):return {"error":UNSAFE}
		return {"error":_swing(space,rig,base,false),"pose":base,"axle":0}
	# A ledge may foul the overhang of a level chassis. Keep a full tyre
	# pair in reach as the fulcrum. Check the runout beyond that axle,
	# then use the smallest pitch that clears the ledge. No side steps.
	if hit.normal.y<.96:return {"error":UNSAFE}
	var ends:=[]
	for end in [-1,1]:
		if _feet(space,base,Vehicle.HALF_BASE*end) and _feet(space,base,2.8*end):ends.append(end)
	for degrees in range(4,25,2):
		var pitch:=deg_to_rad(degrees)
		for end in ends:
			var tilt:=base.basis*Basis(Vector3.RIGHT,end*pitch)
			var pose:=Transform3D(tilt,base.origin+Vector3.UP*Vehicle.HALF_BASE*sin(pitch))
			if tilt.y.y<Arc.MIN_LANDING_UP or pose.origin.y>p.y+Vehicle.JACK_LIFT:continue
			if not _feet(space,pose,Vehicle.HALF_BASE*end):continue
			reason=_clear(space,rig,pose)
			if reason==LEDGE:continue
			if reason.is_empty():reason=_swing(space,rig,pose,true)
			if reason!=LEDGE:return {"error":reason,"pose":pose,"axle":end}
	return {"error":UNSAFE}
