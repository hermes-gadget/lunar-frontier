extends RefCounted
## Join a side berth at D01 or the open lane of A04 to a real Kestrel
## crossing. The route carries both its supporting track and its editable pins.
const Survey:=preload("res://scripts/routes/survey.gd")
const Clearance:=preload("res://scripts/routes/clearance.gd")
const Foundation:=preload("res://scripts/sim/foundation.gd")
const Crossing:=preload("res://scripts/sim/crossing.gd")
const KINDS:=["depot","dispatch"]
const LANE:=Vector3(-1.2,0.,0.)
const CLEAR_HALF:=3.02
const SLOT_MIN:=24.
const PAD_TOLERANCE:=.08
var _yard:WeakRef
var yard:
	get:return _yard.get_ref()
var history:Survey
var _spans:={}
var _preview_epoch:=-1


func setup(data,source:Survey) -> void:
	_preview_epoch=-1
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
		var station:Dictionary=yard.units.get(area.id,{})
		if station.get("kind","")=="overpass":
			result.append_array(Crossing.jambs(station))
			continue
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


# An advisory test during construction. A service still needs the real
# drive and a complete clearance, terrain and turning-radius check.
func approach(site:Dictionary) -> Dictionary:
	if site.get("kind","") not in KINDS:return {}
	var area:Clearance=yard.survey.survey
	# Placement already indexes rocks here. Reuse that index and rebuild
	# the stationary obstacles only when the installed layout changes.
	if yard.revision!=_preview_epoch:
		area.buildings(obstacles(0,0))
		_preview_epoch=yard.revision
	var portal:bool=site.kind=="dispatch"
	var axis:=Vector2(cos(site.yaw),-sin(site.yaw))
	var across:=Vector2(-axis.y,axis.x)
	var at:=Foundation.xz(site.position)+(axis*LANE.x if portal else -across*Clearance.APRON)
	if portal:axis=across
	var berth:=area.hit(at,axis,true)
	var length:=Survey.Alignment.PORTAL_STRAIGHT
	var reach:=length+Clearance.HALF_LENGTH+.51
	var sides:Array[Dictionary]=[]
	var open:=0
	for direction:Vector2 in [-axis,axis]:
		var block:=berth
		var samples:=ceili(length/.84)
		var distance:=0.
		for i in range(1,samples+1):
			if block!=null:break
			distance=length*i/samples
			block=area.hit(at+direction*distance,direction)
		if block==null:open+=1
		sides.append({"axis":direction,"label":"" if block==null else block.label,
			"id":0 if block==null else block.id,"distance":distance})
	return {"at":at,"sides":sides,"open":open,"park":berth==null,"reach":reach,
		"width":Clearance.HALF_WIDTH,"jack":Clearance.JACK_WIDTH,"body":Clearance.HALF_LENGTH}


static func _same_station(old:Dictionary,new_path:Dictionary,at:float,reverse:bool) -> float:
	# The path has identical XZ samples. Keep the same physical point in
	# the current interval, even if a crest changed the braking schedule.
	var t:=clampf(old.seconds-at if reverse else at,0.,old.seconds)
	var j:=clampi(old.clock.bsearch(t),1,old.clock.size()-1)
	var i:=j-1
	var v:=inverse_lerp(old.clock[i],old.clock[j],t)
	var a:float=old.speeds[i]
	var b:float=old.speeds[j]
	var u:=v*(2.*a+v*(b-a))/(a+b)
	a=new_path.speeds[i]
	b=new_path.speeds[j]
	var end_speed:=sqrt(lerpf(a*a,b*b,u))
	var phase:=u*(a+b)/maxf(0.0000001,a+end_speed)
	var result:=lerpf(new_path.clock[i],new_path.clock[j],clampf(phase,0.,1.))
	return new_path.seconds-result if reverse else result


func regrade() -> void:
	# Only a crossing is allowed to level an existing traffic lane. Refit
	# wheel planes on affected roads without moving surveyed pins, changing
	# the player's evidence or restarting a trip from its charging stop.
	var changed: Array[Vector3]=[]
	var active:={}
	for u:Dictionary in yard.units.values():
		if u.kind!="overpass":continue
		active[u.id]=u.position
		if not _spans.has(u.id):changed.append(u.position)
	for id:int in _spans:
		if not active.has(id):changed.append(_spans[id])
	_spans=active
	if changed.is_empty() or yard.fleet.lines.is_empty():return
	var affected:={}
	var traffic=yard.fleet.traffic
	for point in changed:
		var tile:=Vector2i((Foundation.xz(point)/traffic.TILE).floor())
		for x in range(tile.x-1,tile.x+2):
			for z in range(tile.y-1,tile.y+2):
				for box:Clearance.Box in traffic.blocks.get(Vector2i(x,z),[]):
					if box.center.distance_squared_to(Foundation.xz(point))<=32.*32.:
						affected[box.id]=true
	var refresh:=false
	for id:int in affected:
		var trip:Dictionary=yard.fleet.lines[id]
		var old:Dictionary=trip.road
		var path:=Survey._flat(old.points)
		var fitted:=Survey.Profile.build(path,yard.field)
		if not fitted.ok:
			# Match the recovery rule used when loading an invalidated road.
			trip.fallback=history.pose(old,trip.at if trip.stage=="moving" else 0.,trip.reverse)
			trip.road=fitted
			trip.status="Recover vehicle"
			trip.enabled=false
			trip.advancing=false
			refresh=true
			continue
		if trip.stage=="moving":trip.at=_same_station(old,fitted,trip.at,trip.reverse)
		old.merge(fitted,true)
		trip.limits=limits(old)
	if refresh:traffic.rebuild(yard.fleet.lines)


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
