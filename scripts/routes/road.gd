extends RefCounted
## Join a side berth at D01 or the open lane of A04 to a real Kestrel
## crossing. The route carries both its supporting track and its editable pins.
const Survey:=preload("res://scripts/routes/survey.gd")
const Clearance:=preload("res://scripts/routes/clearance.gd")
const Foundation:=preload("res://scripts/sim/foundation.gd")
const KINDS:=["depot","dispatch"]
const LANE:=Vector3(-1.2,0.,0.)
const CLEAR_HALF:=3.02
const SLOT_MIN:=24.
const PAD_TOLERANCE:=.08
var _yard:WeakRef
var yard:
	get:return _yard.get_ref()
var history:Survey


func setup(data,source:Survey) -> void:
	_yard=weakref(data)
	history=source


func dock(id:int) -> Vector3:
	if not yard.units.has(id):return Vector3.INF
	var u:Dictionary=yard.units[id]
	if u.kind=="dispatch":return u.position+LANE.rotated(Vector3.UP,u.yaw)
	if u.kind=="depot":return history.stop(u.position,u.yaw)
	return Vector3.INF


static func _apron(result:Array,u:Dictionary) -> void:
	var x_axis:=Vector3.RIGHT.rotated(Vector3.UP,u.yaw)
	var p:Vector3=u.position+x_axis*LANE.x
	# The construction footprint spans the lane. Route validation uses
	# the solid jambs and rail, with 6.04 m left for truck and jacks.
	result.append({"id":u.id,"portal":true,"position":p,"size":Vector2.ZERO,"yaw":u.yaw})
	for side in [-1.,1.]:
		var outer:float=4.5-LANE.x*side
		var center:Vector3=p+x_axis*side*(outer+CLEAR_HALF)*.5
		result.append({"id":u.id,"position":center,"size":Vector2(outer-CLEAR_HALF,12.),
			"yaw":u.yaw,"berth":false})


func obstacles(a:int,b:int) -> Array:
	var result:=[]
	for area:Dictionary in yard.obstacles():
		if area.id==a or area.id==b:
			var u:Dictionary=yard.units[area.id]
			if u.kind=="dispatch":
				_apron(result,u)
				continue
			result.append(area)
		else:
			var prop:=area.duplicate()
			prop.berth=false
			result.append(prop)
	return result


static func issue(note:String,where:=Vector3.ZERO,reason:="dock") -> Dictionary:
	return {"ok":false,"code":reason,"message":note,"at":where,"id":0,
		"points":PackedVector3Array(),"distance":0.,"seconds":0.}


func berths(a:int,b:int) -> Dictionary:
	var start:=dock(a)
	var end:=dock(b)
	if a==b or not start.is_finite() or not end.is_finite():
		return issue("Select two different freight stops.")
	if yard.units[a].kind!="dispatch" and yard.units[b].kind!="dispatch":
		return issue("Build a road exchange at one end.",start)
	if start.distance_to(end)<SLOT_MIN:
		return issue("Allow 24 m between loading stops.",end)
	return {}


func plan(a:int,b:int,avoid:=false,edit:=PackedVector3Array(),prior:={}) -> Dictionary:
	var error:=berths(a,b)
	if not error.is_empty():return error
	var areas:=obstacles(a,b)
	var points:=edit
	if points.is_empty():
		points=history.trace(dock(a),dock(b),areas)
		if points.is_empty():return history.last_issue
		if not avoid or history.proposal.get("ok",false):
			var proposed:=history.proposal
			proposed.waypoints=points
			return proposed
		var first:=history.correct(points,areas)
		first.waypoints=points
		if first.ok:return first
		# The drive may include a three-point turn on arrival. Rebuild
		# only the apron approaches and recertify against the full drive.
		# Corrections can never move endpoints or cut the survey short.
		var start:=Foundation.xz(dock(a))
		var end:=Foundation.xz(dock(b))
		var trip:=history._tracks.between(start,end)
		if trip.size()<3:return first
		var proof:=Survey.Tracks.simplify(trip,.65)
		for radius:float in [27.,42.,58.]:
			var i:=0
			var j:=trip.size()-1
			while i<j and trip[i].distance_to(start)<radius:i+=1
			while j>i and trip[j].distance_to(end)<radius:j-=1
			if i>=j:break
			var line:=trip.slice(i,j+1)
			line.insert(0,start)
			line.append(end)
			for epsilon:float in [1.35,3.8,2.4]:
				var reduced:=Survey.Alignment.new().controls(line,start,end,epsilon)
				var amended:=history._plan(reduced,areas,proof,true)
				if amended.ok:return amended
		return first
	if not _anchored(a,b,points):return issue("Keep the end pins on the loading stops.")
	var chosen:=history.correct(points,areas,prior) if avoid else history.validate(points,areas,prior)
	chosen.waypoints=points
	return chosen


func _anchored(a:int,b:int,points:PackedVector3Array) -> bool:
	if points.size()<2:return false
	for i in [0,-1]:
		var id:=a if i==0 else b
		if Foundation.xz(points[i]-dock(id)).length()>PAD_TOLERANCE:return false
	return true


func restore(a:int,b:int,packed:Dictionary) -> Dictionary:
	var error:=berths(a,b)
	if not error.is_empty():return error
	var road:=history.restore_route(packed,obstacles(a,b))
	if road.ok and not _anchored(a,b,road.waypoints):
		return issue("Road no longer meets its stops.")
	return road


static func side(station:Dictionary,pose:Transform3D) -> int:
	# A bidirectional vehicle keeps the same heading on the return leg.
	var approach:=Vector3.RIGHT if station.kind=="dispatch" else Vector3.BACK
	return 1 if pose.basis.x.dot(approach.rotated(Vector3.UP,station.yaw))>0. else -1


static func limits(path:Dictionary) -> Dictionary:
	# Measure climbing work separately in each direction. Rolling losses
	# account for flex and steering. Recovery is limited on descent.
	var climb:=Vector2.ZERO
	var p:PackedVector3Array=path.points
	for i in range(1,p.size()):
		var rise:=p[i].y-p[i-1].y
		climb.x+=maxf(0.,rise)
		climb.y-=minf(0.,rise)
	var cost:Vector2=Vector2.ONE*(path.distance*.00027+path.seconds*.00018)
	var lunar_factor:=7400.*1.62/3600000.
	cost+=Vector2(climb.x-.32*climb.y,climb.y-.32*climb.x)*lunar_factor
	cost=cost.max(Vector2.ONE*.015)
	return {"climb":climb,"kwh":cost}
